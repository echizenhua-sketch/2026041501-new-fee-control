# HEC 付款计划：CPS.APS_PAYMENT_NUM 单票关联落地方案

**文档版本**：V1.1

**更新日期**：2026-08-20

**作者**：echizen_hua

**涉及对象**：`EMSTOERP.CUX_PAYMENT_SCHEDULES`、`CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG`、`CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG`

> 本文保留原文件名用于评审链路追溯。V1.0 的 `CPS.ATTRIBUTE14` 方案已否决，正式实现使用系统专用字段 `CPS.APS_PAYMENT_NUM`。

## 1. 结论

在 `EMSTOERP.CUX_PAYMENT_SCHEDULES` 新增可空字段：

```sql
APS_PAYMENT_NUM NUMBER(15,0)
```

该字段保存同一 AP 发票上下文中的 `AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM`。它不是跨发票全局键，任何读取必须同时限定 `APS.INVOICE_ID`。

实施范围：

| 流程 | 是否维护 | 规则 |
| --- | --- | --- |
| `CREATE_PAY_SCHEDULE` 非冻结合并 | 是 | 同一合并组所有 CPS 回写相同 `PAYMENT_NUM` |
| `CREATE_PAY_SCHEDULE` 冻结行 | 是 | 每条 CPS 回写各自 APS `PAYMENT_NUM` |
| 普通 `UPDATE_PAY_SCHEDULE` | 是 | 解析唯一源 APS；到期日更新自愈当前 CPS |
| 普通拆分 | 是 | 当前被拆 CPS 改指新 APS，组内其他 CPS 不动 |
| 冻结转付款 | 是 | 当前 CPS 改指新生成的可付款 APS |
| `UPDATE_PAY_SCHEDULE2` | 否 | 一条无发票号 CPS 可能跨多张发票生成多条 APS，不存在可信单值 |
| `SYNC_PAYMENT_CONFIRM` | 读取 | 新字段优先，空值才回落 `APS.ATTRIBUTE2` |

## 2. 为什么不能继续使用 ATTRIBUTE14

UAT 已存在大量 `ATTRIBUTE14` 历史值并沿用 `PLANNED_PAYMENT_ID` 语义，直接改成 `PAYMENT_NUM` 会造成一列两种含义。即使 PROD 当前为空，也不能据此推断该列在所有环境和历史链路中可安全复用。

新增专用字段能同时解决三个问题：

1. 字段语义唯一，不与历史 ATTRIBUTE 扩展约定冲突。
2. 类型与 `APS.PAYMENT_NUM NUMBER(15,0)` 一致，无字符串转换和脏值风险。
3. 后续可直接建立约束、索引或数据质量检查，不依赖备用字段约定。

## 3. 写入契约

### 3.1 精确回写

所有写入统一调用私有过程 `WRITEBACK_CPS_APS_PAYMENT_NUM`：

```sql
UPDATE CUX_PAYMENT_SCHEDULES CPS
   SET CPS.APS_PAYMENT_NUM = P_PAYMENT_NUM,
       CPS.LAST_UPDATE_DATE = SYSDATE
 WHERE CPS.INTERFACE_ID = P_INTERFACE_ID
   AND CPS.SOURCE_CODE = 'N_HEC';
```

约束：

- `INTERFACE_ID`、`PAYMENT_NUM` 均不得为空。
- `SQL%ROWCOUNT` 必须等于 1；0 行或多行立即报错。
- 回写与 APS 插入处于同一事务，不单独提交。
- CREATE 重跑不预先批量清空字段。新 APS 插入后覆盖精确接口行；中途失败时 APS 与字段值整体回滚。

### 3.2 CREATE

- 非冻结多行合并为一条 APS 后，再遍历本组合并行，逐个按 `INTERFACE_ID` 回写同一 `PAYMENT_NUM`。
- 冻结行保持一对一，APS 插入并完成快照后立即回写当前 CPS。
- 所有回写必须发生在 `SUCCESS` 状态和 `COMMIT` 之前。

### 3.3 普通 UPDATE、拆分和冻结转付款

每条有发票号 UPDATE 先解析唯一源 APS，后续存在性、金额、状态、到期日和拆分操作统一使用 `(APS.INVOICE_ID, APS.PAYMENT_NUM)`。

- 仅改到期日：当前 CPS 回写解析出的源 `PAYMENT_NUM`，完成历史数据自愈。
- 普通拆分：当前 CPS 改指新目标 APS；合并组中其他 CPS 仍指源 APS。
- 冻结转付款：按解析出的源号扣减冻结 APS，当前 CPS 改指新生成的可付款 APS。

## 4. 读取与解析顺序

`RESOLVE_APS_PAYMENT_NUM` 按以下顺序处理：

1. 当前 UPDATE CPS 的 `APS_PAYMENT_NUM` 非空时，验证其在当前 `INVOICE_ID` 下唯一存在。
2. 当前字段为空且 `PLANNED_PAYMENT_ID` 非空时，按 `SOURCE_CODE='N_HEC'`、`SOURCE_ID=PLANNED_PAYMENT_ID`、同发票号/供应商/组织、`UPDATE_FLAG='N'` 反查原 CREATE CPS。
3. 仍未解析到时，通过 `MATCH_APS_SOURCE_ID(APS.ATTRIBUTE2, PLANNED_PAYMENT_ID)` 读取历史关联。
4. 历史回落唯一命中后，普通 UPDATE 流程通过到期日更新或拆分回写自愈当前 CPS。

以下情况必须终止当前发票处理，不允许 `ROWNUM=1` 静默选取：

- 原 CREATE CPS 多行命中。
- `APS.ATTRIBUTE2` 命中多个不同 `PAYMENT_NUM`。
- 新字段结果与历史 ATTR2 结果冲突。
- 解析出的 `PAYMENT_NUM` 未在当前发票内唯一存在。
- 所有路径均无命中。

## 5. UPDATE_PAY_SCHEDULE2 边界

`UPDATE_PAY_SCHEDULE2` 处理无发票号付款请求。单条 CPS 可能按供应商余额跨多张发票、多条 APS 分摊，因此不存在一个能够完整表达关系的 `PAYMENT_NUM`。

- 不写入、不覆盖、不拼接 `APS_PAYMENT_NUM`。
- 不为了满足字段而选择第一条 APS。
- 包内保留显式日志，说明该流程不维护单值。
- 如未来需要完整追踪，应新增一对多关联明细表，而不是扩展单值字段。

## 6. 付款确认双读

`SYNC_PAYMENT_CONFIRM` 改为新字段按同票 `PAYMENT_NUM` 优先关联，仅当 `CPS.APS_PAYMENT_NUM IS NULL` 时回落 `APS.ATTRIBUTE2` 分段匹配。

同时保留并强化以下约束：

- `AI.INVOICE_NUM = CPS.EXPENSE_DOC_NUM`
- `CPS.ORG_ID = HOU.SHORT_CODE`
- 待回传 `EXISTS` 同样限定发票和组织，避免相同 `PAYMENT_NUM` 跨票误命中。
- 保留 CREDIT 排除、`NEGOTIABLE`、逐条 HTTP、金额去重和 `RETCODE` 逻辑。

## 7. 数据库与发布脚本

| 文件 | 用途 |
| --- | --- |
| `sql/precheck/precheck_cux_payment_schedules_aps_payment_num_sqlplus.sql` | 字段定义、N_HEC SOURCE_ID 重复组、数据量预检 |
| `sql/release/add_cux_payment_schedules_aps_payment_num_sqlplus.sql` | 幂等新增字段和注释 |
| `sql/postcheck/postcheck_cux_payment_schedules_aps_payment_num_sqlplus.sql` | 字段、覆盖率、同票孤儿指针、UPDATE2 违规值检查 |
| `sql/test/test_cux_payment_schedules_aps_payment_num_sqlplus.sql` | UAT 只读数据契约回归 |
| `sql/rollback/rollback_cux_payment_schedules_aps_payment_num.md` | 回滚边界；默认保留可空字段 |

执行顺序：precheck → 新增字段 → 编译两个包 → `ALL_OBJECTS`/`ALL_ERRORS` → test/postcheck。数据库执行前必须先提交并推送 GitHub。本文不授权 PROD 编译或数据修复。

## 8. 索引决策

当前实现会按 `SOURCE_CODE + SOURCE_ID` 反查原 CREATE CPS。PROD 现场已确认 `N_HEC` 非空 `SOURCE_ID` 无重复组，但 CPS 当前仅有 `INTERFACE_ID` 唯一索引。

本次不把新索引与功能修复绑定上线，避免未经执行计划验证扩大 DDL 范围。上线后应采集解析 SQL 的执行计划和调用量；如出现全表扫描或明显等待，再单独评审非唯一索引：

```sql
CREATE INDEX EMSTOERP.CUX_PAYMENT_SCHEDULES_N2
    ON EMSTOERP.CUX_PAYMENT_SCHEDULES (SOURCE_CODE, SOURCE_ID);
```

## 9. 验收标准

- [ ] `APS_PAYMENT_NUM` 为 `NUMBER(15,0)` 且可空。
- [ ] CREATE 合并组全部回写同号，冻结 CREATE 各自回写。
- [ ] 普通 UPDATE 能按当前 CPS、原 CREATE CPS、历史 ATTR2 三层解析。
- [ ] 多命中、新旧冲突和同票孤儿指针均封闭失败。
- [ ] 到期日更新、普通拆分、冻结转付款均维护当前 CPS。
- [ ] `UPDATE_PAY_SCHEDULE2` 不调用单值回写过程。
- [ ] 付款确认只在新字段为空时回落 ATTR2，且保持发票与组织限定。
- [ ] 两个包在 UAT 为 `VALID`，`ALL_ERRORS` 为空。
- [ ] 静态契约测试、UAT 数据契约测试和发布后检查通过。

## 10. 变更历史

| 版本 | 日期 | 作者 | 说明 |
| --- | --- | --- | --- |
| V1.0 | 2026-08-20 | echizen_hua | 初稿，拟复用 `ATTRIBUTE14` |
| V1.1 | 2026-08-20 | echizen_hua | 否决 ATTRIBUTE14，改用专用 `APS_PAYMENT_NUM`；明确 UPDATE2 排除、付款确认双读和 fail-closed 规则 |
