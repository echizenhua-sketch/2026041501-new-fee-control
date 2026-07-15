# CUX_PROCESS_DOC_HEC_PCK 优化分析文档（四次落地复核版）

## 1. 文档说明

| 项目 | 内容 |
|---|---|
| 分析对象 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck` |
| 二次复核日期 | 2026-05-09 |
| 分析角色 | Oracle EBS / PL/SQL 开发视角 |
| 分析目标 | 复核包优化后的当前状态，确认已修复项、最新验证结果，并补充仍可优化的问题 |
| 当前交付状态 | 已包含包体、调试脚本、运维脚本、付款计划快照/回滚辅助和本文档补充；本文档记录当前交付现状 |

## 2. 二次复核总体结论

本次复核确认：包已经针对上一版文档中的多个高风险点做了有效优化，尤其是：

1. **`FREEZE_PREPAY_APPLY_DATA` 循环内 `COMMIT` 问题已修复。** 当前提交点已移到 `CLOSE CUR_LOCK_APPLY` 后，旧版超过 200 条核销数据可能触发 `ORA-01002` 的明确风险已消除。
2. **付款计划锁定已改成分批 `FETCH BULK COLLECT LIMIT 200 + FORALL`。** 旧版一次性 `BULK COLLECT` 全量付款计划导致 PGA 压力的风险已明显降低。
3. **付款计划主入口已增加 `P_ALLOW_FULL_RUN` 全量执行保护。** 包规格和包体均已同步，默认阻止三参数全空直接调用。
4. **AP 批控制清空已收敛为 `CLEAR_AP_BATCH_CONTROL` 统一入口。** 当前会检查同批内是否存在非 HEC 来源发票，较原来直接更新 `AP_BATCHES_ALL` 更安全。
5. **状态回写已增加 `P_DO_COMMIT` 和 `COMMIT_STATUS`，提交语义比原来更显式。**
6. **应付发票会计科目动态 SQL 已增加绑定变量和列名白名单。** 旧版拼接主键条件的动态 SQL 风险已降低。
7. **付款计划标准表 DML 已增加动作日志 `LOG_PAY_SCHEDULE_DML`。** 排障可观测性有所提升。
8. **四个主入口已支持错误状态自动重跑。** 预付款发票、应付发票、预付款核销支持 `ERROR` 等可重跑状态；付款计划已补齐 `FAILED` 状态，包含无发票号更新分支，不再需要手工改回 `NEW/UNPROCESS` 后重跑。
9. **已新增四入口一键回归脚本。** `sql/debug_process_doc_hec_all_four_sqlplus.sql` 可一次生成四类测试数据，并以 `ERROR/FAILED` 初始状态调用四个主入口，验证自动重跑能力。
10. **已补充运维辅助脚本。** 当前已有索引核查、监控视图、运维核查、付款计划 DML 安全层和人工回滚辅助脚本，便于上线前检查和上线后排障。

四次落地复核后，文档中可安全实施且不改变原业务逻辑的 P0/P1 项已经补齐：

- **`AP_PAYMENT_SCHEDULES_ALL` 直接 DML 已接入前置快照。** 包体在付款计划更新、删除、插入相关动作前调用 `BACKUP_PAY_SCHEDULE_BEFORE_DML`，快照写入 `CUX_AP_PAY_SCHED_BAK`，并已增强运维核查和人工回滚参考脚本。
- **`BUILD_ERROR_CONTEXT` 已接入关键异常路径。** 覆盖预付款核销、预付款发票、应付发票、付款计划三段处理和付款计划主异常出口，异常信息包含模块、业务键、请求 ID、SQLCODE、SQLERRM 和 Backtrace。
- **`GET_SORT_DATE` 已公开并用于排序 SQL。** 原 `TRANSLATE + TO_DATE` 排序表达式已收敛为安全日期函数，非法日期会排到最后，不再直接中断锁定或主流程。
- **`P_DO_COMMIT` 调用已显式化。** 所有 `UPDATE_INVOICE_STATUS`、`UPDATE_PREPAY_INVOICE_STATUS`、`UPDATE_PREPAY_APPLY_STATUS` 调用均显式传 `P_DO_COMMIT => 'Y'`，保持原阶段提交/支持续跑语义不变。
- **`CLEAR_AP_BATCH_CONTROL` 已优先按 `BATCH_ID` 精确更新。** 预付款发票和应付发票回查 AP 发票时同步取 `AIA.BATCH_ID`，清理批控制时优先按当前 AP 批 ID 更新，批名+OU 仅作兼容兜底。

当前剩余优化点主要是 P2 类治理：字段类型统一、索引友好性改写、函数索引/组合索引执行计划验证、拆包和定时告警固化。这些需要执行计划和更大范围回归，不建议混入本次“可落地项”补丁。

### 2.1 当前是否还有未优化或待优化项

**有，但已从 P0/P1 生产风险收敛为 P2 长期治理。** 当前已经完成“高风险阻断类问题”“四入口可重跑/可回归验证”“付款计划 DML 快照”“异常上下文”“安全日期排序”“提交语义显式化”和“批控制 BATCH_ID 精确清理”；剩余的是性能、索引、字段模型和包体结构层面的长期维护项。

| 状态 | 优化项 | 当前判断 |
|---|---|---|
| 已完成 | 四入口 `ERROR/FAILED` 自动重跑 | 已通过一键脚本和数据库回查验证 |
| 已完成 | 四入口一键造单回归脚本 | 已新增 `debug_process_doc_hec_all_four_sqlplus.sql` 并跑通 |
| 已完成 | 付款计划标准表 DML 审计/回滚 | 包体 DML 前已自动写快照，运维核查和人工回滚脚本已增强 |
| 已完成 | `BUILD_ERROR_CONTEXT` 接入异常路径 | 已覆盖关键未预期异常路径 |
| 已完成 | 安全日期排序 | `GET_SORT_DATE` 已公开并替换排序表达式 |
| 已完成 | `P_DO_COMMIT` 默认提交策略 | 调用点显式传 `P_DO_COMMIT => 'Y'`，保留原阶段提交语义 |
| 已完成 | `CLEAR_AP_BATCH_CONTROL` 按 `BATCH_ID` 精确更新 | 已优先按 AP 发票回查到的 `BATCH_ID` 更新 |
| 后续优化 | 字段类型、索引友好性、拆包 | 功能可用，属于性能和维护性治理 |

## 3. 当前代码度量

| 指标 | 当前数量 | 上版数量 | 变化说明 |
|---|---:|---:|---|
| 总行数 | 约 6795 | 6606 | 四次落地后增加 DML 快照、错误上下文、安全日期排序、批控制 BATCH_ID 等逻辑 |
| `COMMIT` | 17 | 17 | 数量基本不变，状态提交已通过 `P_DO_COMMIT => 'Y'` 显式表达 |
| `ROLLBACK` | 18 | 18 | 基本不变 |
| `PRAGMA AUTONOMOUS_TRANSACTION` | 9 | 9 | 基本不变，主要用于日志/锁定/释放等独立事务 |
| `WHEN OTHERS THEN` | 约 79 | 78 | 关键异常路径已接入 `BUILD_ERROR_CONTEXT`，仍建议长期分域治理 |
| `EXECUTE IMMEDIATE` | 2 | 2 | 数量不变，动态 SQL 主要集中在安全白名单和并发参数读取 |
| `BULK COLLECT` / `FORALL` | 5 / 5 | 5 / 5 | 付款计划锁定保持分批处理 |
| `FOR UPDATE NOWAIT` | 7 | 7 | 基本不变 |
| `AP_PAYMENT_SCHEDULES_ALL` 直接 DML | 仍存在 | 仍存在 | 当前已接入 `LOG_PAY_SCHEDULE_DML` 和 `BACKUP_PAY_SCHEDULE_BEFORE_DML`，具备动作日志和前置快照 |
| `BACKUP_PAY_SCHEDULE_BEFORE_DML` 调用 | 约 9 | 0 | 付款计划标准表直接 DML 前已自动落快照 |
| `GET_SORT_DATE` 使用 | 约 8 | 仅定义未使用 | 已公开并替换排序表达式 |

## 4. 公开接口参数说明（当前版）

### 4.1 应付发票处理：`PROCESS_REIMB_INVOICE`

#### 请求报文

```json
{
  "P_COMPANY_CODE": 1001,
  "P_BATCH_NAME": "HEC_AP_20260509",
  "P_GROUP_ID": "HEC_GROUP_001",
  "P_INVOICE_NUM": "INV20260509001"
}
```

| 参数 | 类型 | 必填 | 含义 |
|---|---|---|---|
| `P_COMPANY_CODE` | `NUMBER` | 否 | 公司编码，对应 `HR_OPERATING_UNITS.SHORT_CODE`；为空表示按所有有效公司处理 |
| `P_BATCH_NAME` | `VARCHAR2` | 未导入状态必填 | AP 发票批名 |
| `P_GROUP_ID` | `VARCHAR2` | 否 | HEC 接收批/组标识 |
| `P_INVOICE_NUM` | `VARCHAR2` | 否 | AP 发票号，传入时只处理单张发票 |

#### 响应报文

```json
{
  "RETCODE": "0",
  "ERRBUF": "HEC 应付发票处理完成，处理数=10"
}
```

| 参数 | 类型 | 含义 |
|---|---|---|
| `RETCODE` | `VARCHAR2` | EBS 并发返回码；`0` 成功，`2` 错误 |
| `ERRBUF` | `VARCHAR2` | 并发程序返回信息，包含处理汇总或错误说明 |

### 4.2 预付款发票处理：`PROCESS_PREPAY_INVOICE`

#### 请求报文

```json
{
  "P_COMPANY_CODE": 1001,
  "P_BATCH_NAME": "HEC_PREPAY_20260509",
  "P_EMS_NAME": "zhangsan",
  "P_CHECK_REQUEST_NUMBER": "PAYREQ20260509001"
}
```

| 参数 | 类型 | 必填 | 含义 |
|---|---|---|---|
| `P_COMPANY_CODE` | `NUMBER` | 否 | 公司编码，对应 `HR_OPERATING_UNITS.SHORT_CODE` |
| `P_BATCH_NAME` | `VARCHAR2` | 未导入状态必填 | AP 发票批名 |
| `P_EMS_NAME` | `VARCHAR2` | 否 | EMS/HEC 用户名，代码中按 `CUX_CHECKS_REQUEST_H.ATTRIBUTE15` 过滤 |
| `P_CHECK_REQUEST_NUMBER` | `VARCHAR2` | 否 | 付款申请编号，传入时只处理单张预付款申请 |

#### 响应报文

```json
{
  "RETCODE": "0",
  "ERRBUF": "HEC 预付款发票处理完成，处理数=5"
}
```

### 4.3 预付款核销处理：`PROCESS_PREPAY_APPLY`

#### 请求报文

```json
{
  "P_COMPANY_CODE": 1001,
  "P_APPLY_NUM": "INV20260509001"
}
```

| 参数 | 类型 | 必填 | 含义 |
|---|---|---|---|
| `P_COMPANY_CODE` | `NUMBER` | 否 | 公司编码，对应 `HR_OPERATING_UNITS.SHORT_CODE` |
| `P_APPLY_NUM` | `VARCHAR2` | 否 | 标准发票号 / `APPLY_NUM`，传入时只处理该标准发票对应核销关系 |

#### 响应报文

```json
{
  "RETCODE": "0",
  "ERRBUF": "HEC 预付款核销处理完成，处理数=3"
}
```

### 4.4 付款计划处理：`PROCESS_PAYMENT_SCHEDULE`

#### 请求报文

```json
{
  "P_COMPANY_CODE": 1001,
  "P_INVOICE_NUM": "INV20260509001",
  "P_USER": "zhangsan",
  "P_ALLOW_FULL_RUN": "N"
}
```

| 参数 | 类型 | 必填 | 含义 |
|---|---|---|---|
| `P_COMPANY_CODE` | `NUMBER` | 否 | 公司编码，对应 `HR_OPERATING_UNITS.SHORT_CODE` |
| `P_INVOICE_NUM` | `VARCHAR2` | 否 | AP 发票号，传入时只处理该发票付款计划 |
| `P_USER` | `VARCHAR2` | 否 | EMS/HEC 用户标识，代码中按 `CUX_PAYMENT_SCHEDULES.ATTRIBUTE4` 过滤 |
| `P_ALLOW_FULL_RUN` | `VARCHAR2` | 否 | 是否允许三参数全空全量执行；默认 `N`，只有显式传 `Y` 才允许全量 |

#### 响应报文

```json
{
  "RETCODE": "0",
  "ERRBUF": "HEC 付款计划处理完成"
}
```

### 4.5 付款计划并发入口：`PROCESS_PAYMENT_SCHEDULE_CP`

`PROCESS_PAYMENT_SCHEDULE_CP` 仍只接收：`P_COMPANY_CODE`、`P_INVOICE_NUM`、`P_USER` 三个参数。当前设计下，并发入口三参数为空时会阻止全量执行；如果业务确实需要通过 SRS 全量执行，需要新增受控参数，而不是绕过 CP 直接调用主过程。

## 5. 已修复/已改善事项

### 5.1 `FREEZE_PREPAY_APPLY_DATA` 游标内提交问题已修复

| 项目 | 说明 |
|---|---|
| 当前位置 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:3475` - `:3552` |
| 原风险 | `FOR UPDATE` 游标循环中 `COMMIT`，批量超过 200 条时可能触发 `ORA-01002` |
| 当前状态 | 已改为循环内只 `FETCH + FORALL UPDATE`，`CLOSE CUR_LOCK_APPLY` 后统一 `COMMIT` |
| 结论 | 旧 P0 已修复 |

### 5.2 付款计划锁定已分批处理

| 项目 | 说明 |
|---|---|
| 当前位置 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:4412` - `:4496` |
| 原风险 | 一次性 `BULK COLLECT` 全部付款计划，数据量大时 PGA 压力不可控 |
| 当前状态 | 已改为 `FETCH BULK COLLECT LIMIT 200 + FORALL` |
| 结论 | 旧 P1 已修复 |

### 5.3 付款计划全量执行保护已补齐

| 项目 | 说明 |
|---|---|
| 包规格 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:100` - `:105` |
| 包体 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:6253` - `:6295` |
| 当前状态 | `PROCESS_PAYMENT_SCHEDULE` 增加 `P_ALLOW_FULL_RUN DEFAULT 'N'`，默认拒绝三参数全空 |
| 结论 | 旧 P1 已修复 |

### 5.4 AP 批控制清空已集中校验

| 项目 | 说明 |
|---|---|
| 工具入口 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:328` - `:407` |
| 调用点 | 预付款发票 `:2324`，应付发票 `:3263` |
| 当前状态 | 清空前统计批内发票数和 HEC 来源发票数，如存在非 HEC 来源发票则阻止清空 |
| 结论 | 旧 P0 已明显改善，但仍建议进一步精确到 `BATCH_ID` |

### 5.5 动态会计科目 SQL 已增强

| 项目 | 说明 |
|---|---|
| 当前位置 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2928` - `:2986` |
| 当前状态 | 段列名增加白名单 `SEGMENT1..SEGMENT30`，动态 SQL 条件改为绑定变量 `:1/:2` |
| 结论 | 旧 P1 已修复 |

### 5.6 付款计划 DML 已增加动作日志

| 项目 | 说明 |
|---|---|
| 工具入口 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:4857` - `:4871` |
| 调用点 | 更新预付款到期日、删除默认计划、插入计划、拆分计划等路径均有调用 |
| 当前状态 | 可在日志中看到 DML 动作、发票 ID、计划号、金额、上下文 |
| 结论 | 可观测性已改善，但还不是持久审计/回滚闭环 |

### 5.7 四个主入口错误状态自动重跑已补齐并验证

| 项目 | 说明 |
|---|---|
| 涉及入口 | `PROCESS_PREPAY_INVOICE`、`PROCESS_REIMB_INVOICE`、`PROCESS_PREPAY_APPLY`、`PROCESS_PAYMENT_SCHEDULE` |
| 当前状态 | 四个入口均能处理可重跑状态，不需要手工将错误状态改回初始状态 |
| 预付款发票 | 锁定和主游标均包含 `NEW/ERROR/IMPORT_SUCCESS/VALIDATE_FAILED` |
| 应付发票 | 锁定和主游标均包含 `NEW/ERROR/IMPORT_SUCCESS/VALIDATE_FAILED` |
| 预付款核销 | 锁定和处理游标包含 `NEW/ERROR/UNPROCESS/VALIDATE_FAILED/FAILED` |
| 付款计划 | 创建、有发票号更新、无发票号更新均包含 `UNPROCESS/FAILED` |
| 最新补齐点 | 无发票号更新分支 `UPDATE_PAY_SCHEDULE2` 及 `FREEZE_PAY_SCHEDULE_DATA` 已纳入 `G_PAY_STATUS_FAILED` |
| 验证结论 | `ERROR/FAILED` 初始状态四入口一键回归通过 |

### 5.8 四入口一键回归脚本已新增并通过

| 项目 | 说明 |
|---|---|
| 脚本 | `sql/debug_process_doc_hec_all_four_sqlplus.sql` |
| 用途 | 一次生成四类测试数据，并以 `ERROR/FAILED` 初始状态调用四个主入口 |
| 会话处理 | 每个 EBS 标准接口调用前执行 `DBMS_SESSION.RESET_PACKAGE`，避免同一 SQLPlus 会话中包级缓存互相影响 |
| 断言 | 每个入口调用后立即回查中间表状态；任一入口未成功时直接 `RAISE_APPLICATION_ERROR` |
| 末尾检查 | 汇总四入口状态，并检查四类中间表 `OBJECT_VERSION_NUMBER=2` 锁残留 |
| 脚本规范 | 文件名包含 `_sqlplus`，末尾包含 `EXIT;` |

本次已通过的回归证据：

| 方法 | 测试单/来源 | 初始状态 | 最终状态 | 结果 |
|---|---|---|---|---|
| `PROCESS_PREPAY_INVOICE` | `J260509094752` / `CODEX_ALL_PREPAY_20260509094752` | `ERROR` | `COMPLETE` | AP 发票 ID `1942461` |
| `PROCESS_REIMB_INVOICE` | `B260509094752` / `CODEX_ALL_REIMB_20260509094752` | `ERROR` | `COMPLETE` | AP 发票 ID `1942462` |
| `PROCESS_PREPAY_APPLY` | `B260507P0A01` / `CODEX_ALL_APPLY_20260509094752` | `ERROR` | `COMPLETE` | 核销成功 |
| `PROCESS_PAYMENT_SCHEDULE` | `B260509094752` / `CODEX_ALL_PAY_20260509094752` | `FAILED` | `SUCCESS` | AP 付款计划 `ATTRIBUTE2=248459` |
| 锁残留 | 四类中间表 | - | `0` | 无 `OBJECT_VERSION_NUMBER=2` 残留 |

### 5.9 运维和安全辅助脚本已补充

| 脚本 | 当前作用 | 说明 |
|---|---|---|
| `sql/CUX_PROCESS_DOC_HEC_PCK_索引核查与优化建议.sql` | 索引核查与建议 | 当前为核查/建议脚本，索引创建语句仍为注释，需测试环境验证后再执行 |
| `sql/CUX_PROCESS_DOC_HEC_PCK_监控视图_sqlplus.sql` | 创建监控视图 | 包含单据处理中间表监控视图和付款计划风险视图 |
| `sql/CUX_PROCESS_DOC_HEC_PCK_运维核查_sqlplus.sql` | 运维巡检 | 查询锁残留、阶段状态停留、付款计划负数、批名混入非 HEC 来源、付款计划对账 |
| `sql/CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql` | 创建备份表/序列 | 创建 `CUX_AP_PAY_SCHED_BAK` 和 `CUX_AP_PAY_SCHED_BAK_S` |
| `sql/CUX_PROCESS_DOC_HEC_PCK_付款计划DML回滚_sqlplus.sql` | 人工回滚辅助 | 查询备份快照和当前 AP 付款计划现状，默认不自动修改标准表 |

注意：这些脚本提升了上线和运维能力，但不等同于包体内部已经自动审计或自动回滚。

## 6. 剩余优化点

### 6.1 已落地：付款计划标准表直接 DML 自动快照和回滚辅助

| 项目 | 说明 |
|---|---|
| 涉及对象 | `AP_PAYMENT_SCHEDULES_ALL` |
| 当前状态 | 仍按原业务需要直接 `INSERT/UPDATE/DELETE`，但已在 DML 前接入 `BACKUP_PAY_SCHEDULE_BEFORE_DML` 快照 |
| 已有辅助 | `CUX_AP_PAY_SCHED_BAK`、`CUX_AP_PAY_SCHED_BAK_S` 建表脚本；`CUX_PROCESS_DOC_HEC_PCK_付款计划DML回滚_sqlplus.sql` 可查询快照并输出受控回滚参考 SQL |
| 剩余风险 | 回滚仍需 AP 业务确认后人工执行，不做自动修改标准表，避免误恢复已付款或已推资金计划 |
| 建议 | 上线时先执行安全层脚本，回归后用运维脚本核查最近快照和付款计划对账 |
| 验证 | 新增、拆分、有单号更新、无单号拆分四类场景跑完后，对账 `AP_INVOICES_ALL.INVOICE_AMOUNT`、`AP_PAYMENT_SCHEDULES_ALL.GROSS_AMOUNT/AMOUNT_REMAINING/INV_CURR_GROSS_AMOUNT` |

建议审计字段：

| 字段 | 含义 |
|---|---|
| `REQUEST_ID` | 当前并发请求 ID |
| `ACTION_CODE` | DML 动作，如 `INSERT_CREATE`、`UPDATE_SPLIT_SOURCE` |
| `CONTEXT_CODE` | DML 所在处理上下文，如 `CREATE_PAY_SCHEDULE`、`UPDATE_PAY_SCHEDULE2` |
| `INVOICE_ID` | AP 发票 ID |
| `PAYMENT_NUM` | 付款计划序号 |
| `OLD_GROSS_AMOUNT` / `NEW_GROSS_AMOUNT` | 修改前后计划金额 |
| `OLD_AMOUNT_REMAINING` / `NEW_AMOUNT_REMAINING` | 修改前后剩余金额 |
| `OLD_INV_CURR_GROSS_AMOUNT` / `NEW_INV_CURR_GROSS_AMOUNT` | 修改前后发票币金额 |
| `INTERFACE_ID` | HEC 付款计划中间表 ID |
| `CREATION_DATE` | 审计记录创建时间 |

### 6.2 已落地：`BUILD_ERROR_CONTEXT` 接入关键异常路径

| 项目 | 说明 |
|---|---|
| 当前位置 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:217` - `:236` |
| 当前状态 | 已在关键未预期异常路径调用 |
| 风险 | 已知业务校验文案仍保留原文案，这是为了避免改变用户可见业务语义 |
| 建议 | 后续新增异常出口时继续复用 `BUILD_ERROR_CONTEXT` |

建议优先替换位置：

| 模块 | 建议覆盖点 |
|---|---|
| `PROCESS_ONE_REIMB_INVOICE` | 未预期异常回写 `生成应付发票失败` 前 |
| `PROCESS_ONE_PREPAY_INVOICE` | 未预期异常回写 `生成预付款发票失败` 前 |
| `PROCESS_PREPAY_APPLY` | 主入口异常出口 |
| `PROCESS_PAYMENT_SCHEDULE` | 创建/更新/无单号更新三个阶段异常 |
| `FREEZE_*_DATA` | 锁定失败时保留参数和请求 ID |

### 6.3 已落地：`GET_SORT_DATE` 安全日期排序

| 项目 | 说明 |
|---|---|
| 当前位置 | `GET_SORT_DATE` 定义在 `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:303` - `:320` |
| 当前状态 | 已在包规格公开，并替换预付款/应付相关排序游标中的 `TRANSLATE + TO_DATE` 表达式 |
| 风险 | 字符日期运行期排序仍有函数调用成本；非法日期会排到最后，不再中断流程 |
| 建议 | 中长期仍建议在接收中间表时落标准 DATE 字段，如 `SOURCE_CREATE_DATE` |

当前仍需关注的排序点：

| 场景 | 当前表现 |
|---|---|
| 预付款发票单张游标 | `ATTRIBUTE8` 使用 `GET_SORT_DATE` |
| 应付发票单张游标 | `ATTRIBUTE2` 使用 `GET_SORT_DATE` |
| 预付款发票锁定游标 | `ATTRIBUTE8` 使用 `GET_SORT_DATE` |
| 应付发票锁定游标 | `ATTRIBUTE2` 使用 `GET_SORT_DATE` |
| 应付发票主游标 | `ATTRIBUTE2` 使用 `GET_SORT_DATE` |

### 6.4 已落地：状态提交开关调用显式化

| 项目 | 说明 |
|---|---|
| 当前位置 | `UPDATE_INVOICE_STATUS` `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:674` - `:724`；`UPDATE_PREPAY_INVOICE_STATUS` `:732` - `:779`；`UPDATE_PREPAY_APPLY_STATUS` `:787` - `:836` |
| 当前状态 | 三个状态回写方法均有 `P_DO_COMMIT DEFAULT 'Y'`，所有业务调用已显式传 `P_DO_COMMIT => 'Y'` |
| 剩余问题 | 当前设计明确保留阶段提交，便于 `IMPORT_SUCCESS/VALIDATE_FAILED/ERROR` 状态续跑 |
| 建议 | 如未来要收敛为主流程统一事务，需要单独立项并补四入口回归 |

建议分类：

| 场景 | 建议提交策略 |
|---|---|
| AP 导入成功后写 `IMPORT_SUCCESS` | 可以保留提交，便于续跑 |
| AP 验证失败写 `VALIDATE_FAILED` | 可以保留提交，便于续跑 |
| 业务校验失败写 `ERROR` | 可保留提交，便于人工排查 |
| 主流程内部中间状态或锁释放说明 | 尽量由主流程统一控制，减少隐式提交 |

### 6.5 已落地：`CLEAR_AP_BATCH_CONTROL` 优先按 `BATCH_ID` 精确更新

| 项目 | 说明 |
|---|---|
| 当前位置 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck:328` - `:407` |
| 当前状态 | `CLEAR_AP_BATCH_CONTROL` 已支持 `P_BATCH_ID`，预付款发票和应付发票调用点已传入 AP 发票回查到的 `BATCH_ID` |
| 剩余风险 | `BATCH_ID` 为空的历史/异常续跑场景仍会兼容回落到 `BATCH_NAME + ORG_ID` |
| 建议 | 上线后用运维脚本核查同批名多 `BATCH_ID` 场景，确认只清当前批 |

### 6.6 P2：字段类型转换和索引友好性仍需治理

当前仍大量存在：

- `TO_CHAR(HOU.SHORT_CODE) = TO_CHAR(中间表.ORG_ID)`。
- `TO_CHAR(中间表.ORG_ID) = TO_CHAR(P_COMPANY_CODE)`。
- `CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)`。
- `AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)`。

这些写法在功能上可用，但对索引不友好。建议：

1. 中长期把中间表的公司编码字段从 `ORG_ID` 语义改为 `COMPANY_CODE`，并统一数据类型。
2. 短期核查函数索引或组合索引是否存在。
3. 将 `COL = NVL(:P, COL)` 改为 `(:P IS NULL OR COL = :P)` 后对比执行计划。

### 6.7 P2：包体仍偏大，后续建议拆包

当前包体 6606 行，仍同时承担：

- 应付发票导入。
- 预付款发票导入。
- 预付款核销。
- 付款计划创建/更新/拆分。
- 锁服务。
- EBS 上下文初始化。
- 日志和状态工具。

建议后续按低风险方式拆分，不建议在本轮上线前做大重构。

## 7. 修订后的优化优先级

### 7.1 本轮已落地

| 优先级 | 优化项 | 当前状态 |
|---|---|---|
| P0 | 将 `CUX_AP_PAY_SCHED_BAK` 快照写入接入包体付款计划 DML 前置点 | 已落地 |
| P1 | 将 `BUILD_ERROR_CONTEXT` 接入关键异常路径 | 已落地 |
| P1 | 处理排序日期非法值风险 | 已落地 |
| P1 | 明确 `P_DO_COMMIT` 默认提交是设计决策还是过渡兼容 | 已显式化为 `P_DO_COMMIT => 'Y'` |
| P1 | `CLEAR_AP_BATCH_CONTROL` 改为优先按 `BATCH_ID` 更新 | 已落地 |
| P1 | 上线前执行并确认运维脚本对象状态 | 脚本已补齐，目标环境上线前执行 |

### 7.2 上线后持续优化

| 优先级 | 优化项 | 原因 |
|---|---|---|
| P2 | 字段类型统一 / 函数索引 / SQL 条件改写 | 提升批量处理性能 |
| P2 | 按业务域拆包 | 降低长期维护成本 |
| P2 | 将监控视图纳入定时巡检或告警 | 当前已有创建脚本，后续应形成日常运维动作 |

## 8. 建议新增回归测试

### 8.1 已新增并通过的回归

| 场景 | 预期 |
|---|---|
| 四入口 `ERROR/FAILED` 初始状态一键回归 | `debug_process_doc_hec_all_four_sqlplus.sql` 返回码为 0，四入口分别为 `COMPLETE/SUCCESS` |
| 预付款发票 `ERROR` 状态重跑 | 自动生成 AP 预付款发票，状态为 `COMPLETE` |
| 应付发票 `ERROR` 状态重跑 | 自动生成 AP 应付发票，状态为 `COMPLETE` |
| 预付款核销 `ERROR` 状态重跑 | 自动核销成功，状态为 `COMPLETE` |
| 付款计划 `FAILED` 状态重跑 | 自动处理付款计划，状态为 `SUCCESS` |
| 四类中间表锁残留检查 | `OBJECT_VERSION_NUMBER=2` 残留为 `0` |

### 8.2 已修复项建议继续回归

| 场景 | 预期 |
|---|---|
| 超过 200 条预付款核销数据 | `FREEZE_PREPAY_APPLY_DATA` 不报 ORA-01002，锁定数量准确 |
| 大批量付款计划待处理数据 | `FREEZE_PAY_SCHEDULE_DATA` 分批锁定成功，无明显 PGA 峰值 |
| 直接调用 `PROCESS_PAYMENT_SCHEDULE` 三参数全空 | 默认返回错误，不执行全量 |
| 显式调用 `PROCESS_PAYMENT_SCHEDULE(P_ALLOW_FULL_RUN=>'Y')` | 允许全量处理，但需人工确认场景 |
| AP 批内混入非 HEC 来源发票 | `CLEAR_AP_BATCH_CONTROL` 阻止清空批控制并返回明确错误 |
| 会计科目段列名异常 | 白名单拦截，不执行危险动态 SQL |

### 8.3 本轮新增能力回归

| 场景 | 预期 |
|---|---|
| `ATTRIBUTE2/ATTRIBUTE8` 为非法日期但格式像日期 | 不应中断整批处理，应按最大日期排序或记录错误 |
| 付款计划直接 DML 后失败回滚 | 包体 DML 前自动写入快照，回滚脚本可基于快照受控恢复 |
| 同名批多个 `BATCH_ID` | 只清理当前 AP 发票所在 `BATCH_ID` |
| 未预期异常 | 错误信息含 `MODULE/BIZ_KEY/REQUEST_ID/SQLCODE/Backtrace` |
| AP 导入成功但验证失败 | 状态保持 `VALIDATE_FAILED`，重跑不重复导入 |
| 付款计划拆分后金额校验 | 不出现负数，发票级付款计划合计正确 |
| 资金已推送付款计划 | 不允许维护，错误信息明确 |

## 9. 建议补充的运维 SQL

### 9.1 查询当前锁定记录

```sql
SELECT 'REIMB' doc_type,
       h.request_id,
       h.invoice_num doc_num,
       h.org_id company_code,
       h.int_status,
       h.last_update_date
  FROM cux_reimb_invoice_h h
 WHERE h.object_version_number = 2
UNION ALL
SELECT 'PREPAY_INV',
       h.request_id,
       h.check_request_number,
       h.org_id,
       h.int_status,
       h.last_update_date
  FROM cux_checks_request_h h
 WHERE h.object_version_number = 2
UNION ALL
SELECT 'PREPAY_APPLY',
       a.request_id,
       a.apply_num,
       a.org_id,
       a.int_status,
       a.last_update_date
  FROM cux_erp_prepay_num_apply a
 WHERE a.object_version_number = 2
UNION ALL
SELECT 'PAY_SCHEDULE',
       p.request_id,
       p.expense_doc_num,
       p.org_id,
       p.int_status,
       p.last_update_date
  FROM cux_payment_schedules p
 WHERE p.object_version_number = 2;
```

### 9.2 查询阶段状态停留数据

```sql
SELECT h.invoice_num,
       h.org_id,
       h.int_status,
       h.int_code,
       h.int_mes,
       h.last_update_date
  FROM cux_reimb_invoice_h h
 WHERE h.source = 'N_HEC'
   AND h.int_status IN ('IMPORT_SUCCESS', 'VALIDATE_FAILED')
   AND h.last_update_date < SYSDATE - 30 / 1440;
```

### 9.3 付款计划负数检查

```sql
SELECT aps.invoice_id,
       aps.payment_num,
       aps.gross_amount,
       aps.amount_remaining,
       aps.inv_curr_gross_amount
  FROM ap_payment_schedules_all aps
 WHERE NVL(aps.gross_amount, 0) < 0
    OR NVL(aps.amount_remaining, 0) < 0
    OR NVL(aps.inv_curr_gross_amount, 0) < 0;
```

### 9.4 付款计划金额汇总检查

```sql
SELECT aia.invoice_id,
       aia.invoice_num,
       aia.org_id,
       aia.invoice_amount,
       aia.amount_paid,
       SUM(NVL(aps.gross_amount, 0)) total_gross_amount,
       SUM(NVL(aps.amount_remaining, 0)) total_amount_remaining
  FROM ap_invoices_all aia,
       ap_payment_schedules_all aps
 WHERE aia.invoice_id = aps.invoice_id
   AND aia.source = 'CUX_EMS_INVOICE'
 GROUP BY aia.invoice_id,
          aia.invoice_num,
          aia.org_id,
          aia.invoice_amount,
          aia.amount_paid
HAVING SUM(NVL(aps.gross_amount, 0)) < 0
    OR SUM(NVL(aps.amount_remaining, 0)) < 0;
```

## 10. 最终建议

当前包已经完成了上一轮多项关键优化，尤其是锁定提交点、付款计划分批锁定、全量执行保护、批控制清空保护、动态 SQL 绑定、错误状态自动重跑和四入口一键回归验证。相比上一版，生产稳定性、可续跑能力和回归验证能力都有明显提升。

下一步不建议继续做大范围结构重构；当前可落地的 P0/P1 已经完成，后续建议聚焦以下几件事：

1. **执行并固化运维脚本。** 监控视图、运维核查、索引建议、DML 安全层脚本应在目标环境完成验证，并纳入上线检查清单。
2. **字段类型与索引友好性治理。** 这类改动需要执行计划验证和回归测试，建议单独立项。
3. **拆包与告警固化。** 当前包体偏大、运维视图还未纳入定时巡检，这属于长期维护优化。

综上，当前仍有待优化项，但主要集中在性能和长期维护层面；四个主流程的错误状态自动处理、一键造单回归、付款计划快照、异常上下文、安全日期排序、状态提交显式化和批控精确清理均已落地。

## 11. 已落地项实施记录

本节保留本轮 P0/P1 优化的实施记录，按“目标、改动点、验证脚本、回滚策略”组织，便于后续审计和上线复核。

### 11.1 方案一：付款计划标准表 DML 自动快照与回滚闭环

#### 11.1.1 目标

把当前“只打日志 + 人工查询备份表”的能力升级为“包体 DML 前自动写快照 + 可按请求回查 + 可人工受控回滚”。

#### 11.1.2 涉及文件

| 文件 | 操作 |
|---|---|
| `pkg/CUX_PROCESS_DOC_HEC_PCK.pck` | 新增付款计划快照过程，并在所有 `AP_PAYMENT_SCHEDULES_ALL` 直接 DML 前调用 |
| `sql/CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql` | 补充备份表字段或确认现有 `SNAPSHOT_DATA` 可满足快照需求 |
| `sql/CUX_PROCESS_DOC_HEC_PCK_付款计划DML回滚_sqlplus.sql` | 从“查询辅助”升级为“生成受控回滚语句”，仍默认不自动执行 |
| `sql/CUX_PROCESS_DOC_HEC_PCK_运维核查_sqlplus.sql` | 增加按 `REQUEST_ID` 查询本次 DML 快照和 AP 现状对账 |

#### 11.1.3 包体改法

新增过程建议放在 `LOG_PAY_SCHEDULE_DML` 附近，命名为：

```plsql
PROCEDURE BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION       IN VARCHAR2,
                                         P_CONTEXT      IN VARCHAR2,
                                         P_INVOICE_ID   IN NUMBER,
                                         P_PAYMENT_NUM  IN NUMBER DEFAULT NULL,
                                         P_INTERFACE_ID IN NUMBER DEFAULT NULL) IS
BEGIN
   INSERT INTO CUX_AP_PAY_SCHED_BAK
      (BACKUP_ID,
       BACKUP_DATE,
       REQUEST_ID,
       ACTION_CODE,
       CONTEXT_CODE,
       INVOICE_ID,
       PAYMENT_NUM,
       APS_ROWID,
       SNAPSHOT_DATA,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       LAST_UPDATE_LOGIN)
   SELECT CUX_AP_PAY_SCHED_BAK_S.NEXTVAL,
          SYSDATE,
          FND_GLOBAL.CONC_REQUEST_ID,
          P_ACTION,
          P_CONTEXT,
          APS.INVOICE_ID,
          APS.PAYMENT_NUM,
          APS.ROWID,
          SUBSTRB('DUE_DATE=' || TO_CHAR(APS.DUE_DATE, 'YYYY-MM-DD') ||
                  ';GROSS_AMOUNT=' || APS.GROSS_AMOUNT ||
                  ';AMOUNT_REMAINING=' || APS.AMOUNT_REMAINING ||
                  ';INV_CURR_GROSS_AMOUNT=' || APS.INV_CURR_GROSS_AMOUNT ||
                  ';PAYMENT_STATUS_FLAG=' || APS.PAYMENT_STATUS_FLAG ||
                  ';HOLD_FLAG=' || APS.HOLD_FLAG ||
                  ';ATTRIBUTE1=' || APS.ATTRIBUTE1 ||
                  ';ATTRIBUTE2=' || APS.ATTRIBUTE2 ||
                  ';ATTRIBUTE3=' || APS.ATTRIBUTE3 ||
                  ';ATTRIBUTE4=' || APS.ATTRIBUTE4,
                  1,
                  4000),
          FND_GLOBAL.USER_ID,
          SYSDATE,
          FND_GLOBAL.USER_ID,
          SYSDATE,
          FND_GLOBAL.LOGIN_ID
     FROM AP_PAYMENT_SCHEDULES_ALL APS
    WHERE APS.INVOICE_ID = P_INVOICE_ID
      AND (P_PAYMENT_NUM IS NULL OR APS.PAYMENT_NUM = P_PAYMENT_NUM);

   LOG_PAY_SCHEDULE('付款计划DML前快照完成，ACTION=' || P_ACTION ||
                    '，CONTEXT=' || P_CONTEXT ||
                    '，INVOICE_ID=' || P_INVOICE_ID ||
                    '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL') ||
                    '，快照行数=' || SQL%ROWCOUNT);
END BACKUP_PAY_SCHEDULE_BEFORE_DML;
```

#### 11.1.4 具体接入点

| 位置/动作 | DML 类型 | 快照调用建议 |
|---|---|---|
| `CREATE_PAY_SCHEDULE` 更新默认付款计划 | `UPDATE AP_PAYMENT_SCHEDULES_ALL` | DML 前按 `INVOICE_ID` 全量快照 |
| `CREATE_PAY_SCHEDULE` 删除默认付款计划 | `DELETE AP_PAYMENT_SCHEDULES_ALL` | DML 前按 `INVOICE_ID` 全量快照 |
| `CREATE_PAY_SCHEDULE` 插入新付款计划 | `INSERT AP_PAYMENT_SCHEDULES_ALL` | 插入后记录新增动作；如要回滚，按插入的 `PAYMENT_NUM` 删除 |
| `UPDATE_PAY_SCHEDULE` 更新 due date | `UPDATE AP_PAYMENT_SCHEDULES_ALL` | DML 前按 `INVOICE_ID + PAYMENT_NUM/ATTRIBUTE2` 快照 |
| `UPDATE_PAY_SCHEDULE` 拆分原计划 | `UPDATE/INSERT` | 更新原计划前快照原 `PAYMENT_NUM`；插入新计划后记录新增计划号 |
| `UPDATE_PAY_SCHEDULE2` 无单号拆分 | `DELETE/UPDATE/INSERT` | 删除/更新前按 `INVOICE_ID + PAYMENT_NUM` 快照；插入后记录新增计划号 |
| 预付款发票到期日更新 | `UPDATE AP_PAYMENT_SCHEDULES_ALL` | DML 前按 `INVOICE_ID` 快照 |

#### 11.1.5 验证方式

执行以下场景后检查备份表：

```sql
SELECT request_id,
       action_code,
       context_code,
       invoice_id,
       payment_num,
       COUNT(*) snapshot_count,
       MIN(backup_date) min_backup_date,
       MAX(backup_date) max_backup_date
  FROM cux_ap_pay_sched_bak
 WHERE request_id = <本次并发请求ID>
 GROUP BY request_id,
          action_code,
          context_code,
          invoice_id,
          payment_num
 ORDER BY min_backup_date;
```

验收标准：

| 场景 | 验收标准 |
|---|---|
| 新增付款计划 | 删除/更新默认计划前有快照，新插入计划可从日志定位 |
| 有发票号更新 | 被更新或拆分的原付款计划有快照 |
| 无发票号拆分 | 被删除/更新的来源付款计划有快照 |
| 预付款到期日更新 | 被更新的付款计划有快照 |

#### 11.1.6 回滚策略

- 默认仍不建议脚本自动修改 `AP_PAYMENT_SCHEDULES_ALL`。
- 回滚脚本应根据 `REQUEST_ID + INVOICE_ID + PAYMENT_NUM` 生成候选 SQL，由 AP 业务确认后执行。
- 回滚前必须确认：付款计划未付款、未推资金、未被后续请求再次拆分。

---

### 11.2 方案二：`BUILD_ERROR_CONTEXT` 接入关键异常路径

#### 11.2.1 目标

统一异常信息格式，让所有关键异常都能带上模块、业务主键、请求 ID、SQLCODE、SQLERRM 和 backtrace，减少排障时只看到泛化错误的情况。

#### 11.2.2 涉及文件

| 文件 | 操作 |
|---|---|
| `pkg/CUX_PROCESS_DOC_HEC_PCK.pck` | 在关键 `WHEN OTHERS` 中调用 `BUILD_ERROR_CONTEXT` |
| `sql/debug_process_doc_hec_all_four_sqlplus.sql` | 保持作为回归脚本，验证错误信息不影响正常成功路径 |

#### 11.2.3 优先接入点

| 优先级 | 模块 | 建议改法 |
|---|---|---|
| 1 | `PROCESS_ONE_REIMB_INVOICE` 未预期异常 | `V_ERROR_MSG := BUILD_ERROR_CONTEXT('PROCESS_ONE_REIMB_INVOICE', P_INVOICE_INTERFACE_ID, P_LOCK_REQUEST_ID, '生成应付发票失败')` |
| 2 | `PROCESS_ONE_PREPAY_INVOICE` 未预期异常 | `V_ERROR_MSG := BUILD_ERROR_CONTEXT('PROCESS_ONE_PREPAY_INVOICE', P_CHECK_REQUEST_ID, P_LOCK_REQUEST_ID, '生成预付款发票失败')` |
| 3 | `PROCESS_PREPAY_APPLY` 主异常出口 | `ERRBUF := BUILD_ERROR_CONTEXT('PROCESS_PREPAY_APPLY', P_APPLY_NUM, L_LOCK_REQUEST_ID, '预付款核销处理异常')` |
| 4 | `PROCESS_PAYMENT_SCHEDULE` 三个阶段异常 | 分别传入 `CREATE_PAY_SCHEDULE`、`UPDATE_PAY_SCHEDULE`、`UPDATE_PAY_SCHEDULE2` 阶段名 |
| 5 | `FREEZE_*_DATA` 锁定失败 | 把锁定参数拼进 `P_EXTRA_MSG` |

#### 11.2.4 示例改法

原逻辑：

```plsql
V_ERROR_MSG := '生成应付发票失败！' || SQLCODE || SQLERRM;
```

建议改为：

```plsql
V_ERROR_MSG := BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_REIMB_INVOICE',
                                   P_BIZ_KEY    => TO_CHAR(P_INVOICE_INTERFACE_ID),
                                   P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                   P_EXTRA_MSG  => '生成应付发票失败');
```

#### 11.2.5 验证方式

构造一个明确异常，例如无效供应商、关闭期间或付款计划锁冲突，检查中间表 `INT_MES` 或并发日志中包含：

- `MODULE=`
- `BIZ_KEY=`
- `REQUEST_ID=`
- `SQLCODE=`
- `SQLERRM=`
- `Backtrace=`

#### 11.2.6 风险控制

- `INT_MES` 有长度限制，写入前仍需 `SUBSTRB`。
- 不建议替换业务校验错误文案，只替换未预期异常和锁定异常；业务错误仍保留用户可读中文提示。

---

### 11.3 方案三：安全日期排序落地

#### 11.3.1 目标

消除 `ORDER BY` 中 `TRANSLATE + TO_DATE` 对非法日期值的转换异常，避免单条脏日期导致整批锁定或处理失败。

#### 11.3.2 推荐方案选择

| 方案 | 改动量 | 推荐程度 | 说明 |
|---|---:|---|---|
| A. 接收阶段新增标准日期字段 | 中 | 最高 | 从源头治理，排序直接按 DATE 字段 |
| B. 新增 SQL 可调用安全日期函数 | 小 | 高 | 可快速替换当前排序表达式 |
| C. 继续强化 SQL 内 CASE 校验 | 小 | 中 | 可避免部分非法值，但表达式复杂 |

#### 11.3.3 短期落地方案：新增 SQL 可调用安全函数

当前 `GET_SORT_DATE` 是包体私有函数，SQL 游标中不能直接稳定调用。建议二选一：

1. 将 `GET_SORT_DATE` 移到包规格中公开；或
2. 新建独立函数 `CUX_HEC_SAFE_TO_DATE(P_DATE_TEXT VARCHAR2) RETURN DATE`。

考虑影响范围，建议优先选择 **包规格公开 `GET_SORT_DATE`**。

包规格新增：

```plsql
FUNCTION GET_SORT_DATE(P_DATE_TEXT IN VARCHAR2) RETURN DATE;
```

包体函数保留现有实现，并强化为：

```plsql
FUNCTION GET_SORT_DATE(P_DATE_TEXT IN VARCHAR2) RETURN DATE IS
BEGIN
   IF P_DATE_TEXT IS NOT NULL AND LENGTH(P_DATE_TEXT) = 19 THEN
      BEGIN
         RETURN TO_DATE(P_DATE_TEXT, 'FXYYYY-MM-DD HH24:MI:SS');
      EXCEPTION
         WHEN OTHERS THEN
            RETURN DATE '4712-12-31';
      END;
   END IF;

   RETURN DATE '4712-12-31';
END GET_SORT_DATE;
```

#### 11.3.4 替换点

已把以下旧排序表达式：

```plsql
CASE
   WHEN TRANSLATE(H.ATTRIBUTE2, '0123456789', '0000000000') = '0000-00-00 00:00:00' THEN
      TO_DATE(H.ATTRIBUTE2, 'YYYY-MM-DD HH24:MI:SS')
   ELSE
      DATE '4712-12-31'
END
```

替换为当前写法：

```plsql
CUX_PROCESS_DOC_HEC_PCK.GET_SORT_DATE(H.ATTRIBUTE2)
```

已覆盖字段：

| 场景 | 字段 |
|---|---|
| 预付款发票单张游标 | `H.ATTRIBUTE8` |
| 应付发票单张游标 | `H.ATTRIBUTE2` |
| 预付款发票锁定游标 | `H.ATTRIBUTE8` |
| 应付发票锁定游标 | `H.ATTRIBUTE2` |
| 应付发票主游标 | `H.ATTRIBUTE2` |

#### 11.3.5 验证方式

构造测试数据：

| 输入值 | 预期排序结果 |
|---|---|
| `2026-05-09 10:00:00` | 正常转换 |
| `2026-13-40 99:99:99` | 不报错，返回 `4712-12-31` |
| `abc` | 不报错，返回 `4712-12-31` |
| `NULL` | 不报错，返回 `4712-12-31` |

回归脚本建议在 `debug_process_doc_hec_all_four_sqlplus.sql` 中补充一条非法日期测试数据，验证入口不会因排序报错。

---

### 11.4 方案四：明确 `P_DO_COMMIT` 状态提交策略

#### 11.4.1 目标

让状态回写提交从“默认兼容历史行为”升级为“每个调用点语义明确”，避免维护人员误以为状态回写不提交当前事务。

#### 11.4.2 推荐决策

结合当前包支持 `IMPORT_SUCCESS/VALIDATE_FAILED` 续跑的设计，建议 **保留阶段提交策略**，但在关键调用点显式传参，而不是依赖默认值。

| 状态 | 建议 `P_DO_COMMIT` | 原因 |
|---|---|---|
| `IMPORT_SUCCESS` | `Y` | AP 发票已创建，必须固化阶段状态便于续跑 |
| `VALIDATE_FAILED` | `Y` | 验证失败后下次继续验证，不应重复导入 |
| `COMPLETE` | `Y` | 单据最终成功，固化结果 |
| `ERROR` | `Y` | 业务失败需要落盘排查，支持错误状态重跑 |
| 中间锁说明 | 不通过状态回写方法提交 | 应由锁释放过程控制 |

#### 11.4.3 包体改法

把调用从：

```plsql
UPDATE_INVOICE_STATUS(...,
                      P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
```

改为：

```plsql
UPDATE_INVOICE_STATUS(...,
                      P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                      P_DO_COMMIT       => 'Y');
```

这样功能不变，但事务意图明确。

#### 11.4.4 上线说明需要写清楚

建议在上线说明中增加：

```text
CUX_PROCESS_DOC_HEC_PCK 采用单据级/阶段级提交策略：
1. AP 导入成功后回写 IMPORT_SUCCESS 并提交，用于异常后续跑。
2. AP 验证失败后回写 VALIDATE_FAILED 并提交，用于重跑继续验证。
3. 单据业务失败后回写 ERROR 并提交，用于保留错误现场并支持错误状态重跑。
4. 因此并发请求返回错误不代表所有已处理单据会整体回滚，需以中间表状态和 AP 标准表结果为准。
```

#### 11.4.5 验证方式

- AP 导入成功后人为制造验证失败，确认状态为 `VALIDATE_FAILED` 且重跑不重复导入。
- 单张失败不影响同批后续单据继续处理。
- 并发请求整体 `RETCODE=2` 时，成功单据仍保持 `COMPLETE`。

---

### 11.5 方案五：`CLEAR_AP_BATCH_CONTROL` 按 `BATCH_ID` 精确更新

#### 11.5.1 目标

从 `BATCH_NAME + ORG_ID` 更新批控制，升级为优先按 AP 发票回查到的 `BATCH_ID` 精确更新，进一步降低误影响同名批或历史批的风险。

#### 11.5.2 包体改法

1. 在预付款发票和应付发票导入成功回查 AP 发票时，同时取 `BATCH_ID`。

```plsql
SELECT AIA.INVOICE_ID,
       AIA.INVOICE_DATE,
       AIA.BATCH_ID
  INTO V_AP_INVOICE_ID,
       V_AP_INVOICE_DATE,
       V_AP_BATCH_ID
  FROM AP.AP_INVOICES_ALL AIA
 WHERE ...;
```

2. 修改 `CLEAR_AP_BATCH_CONTROL` 参数：

```plsql
PROCEDURE CLEAR_AP_BATCH_CONTROL(P_BATCH_ID      IN NUMBER DEFAULT NULL,
                                 P_BATCH_NAME    IN VARCHAR2,
                                 P_ORG_ID        IN NUMBER,
                                 P_MODULE        IN VARCHAR2,
                                 X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                 X_MSG_DATA      OUT NOCOPY VARCHAR2)
```

3. 查询和更新优先使用 `P_BATCH_ID`：

```plsql
WHERE (P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID)
   OR (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND AB.ORG_ID = P_ORG_ID)
```

#### 11.5.3 验证方式

| 场景 | 预期 |
|---|---|
| 同 OU 同批名只有 HEC 发票 | 清空当前 `BATCH_ID` 批控制 |
| 同批名存在非 HEC 来源发票 | 阻止清空 |
| 同名批多个 `BATCH_ID` | 只更新当前 AP 发票所在 `BATCH_ID` |
| `BATCH_ID` 为空的续跑场景 | 兼容回落到 `BATCH_NAME + ORG_ID` 校验 |

---

### 11.6 方案六：字段类型转换和索引友好性治理

#### 11.6.1 目标

减少 `TO_CHAR`、`NVL(col, col)`、`COL = NVL(:P, COL)` 对索引的影响，提升批量锁定和主游标性能。

#### 11.6.2 短期方案：先核查执行计划和索引

使用已有脚本：

```text
sql/CUX_PROCESS_DOC_HEC_PCK_索引核查与优化建议.sql
```

先在测试环境执行，只核查不建索引。

重点核查索引：

| 表 | 核查字段 |
|---|---|
| `CUX_REIMB_INVOICE_H` | `SOURCE, INT_STATUS, OBJECT_VERSION_NUMBER, REQUEST_ID, ORG_ID, GROUP_ID, INVOICE_NUM` |
| `CUX_CHECKS_REQUEST_H` | `SOURCE, INT_STATUS, OBJECT_VERSION_NUMBER, REQUEST_ID, ORG_ID, CHECK_REQUEST_NUMBER, ATTRIBUTE15` |
| `CUX_ERP_PREPAY_NUM_APPLY` | `INT_STATUS, OBJECT_VERSION_NUMBER, REQUEST_ID, ORG_ID, APPLY_NUM` |
| `CUX_PAYMENT_SCHEDULES` | `INT_STATUS, OBJECT_VERSION_NUMBER, REQUEST_ID, ORG_ID, EXPENSE_DOC_NUM, UPDATE_FLAG, ATTRIBUTE4` |

#### 11.6.3 中期方案：条件改写

把：

```plsql
CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)
```

改为：

```plsql
(P_INVOICE_NUM IS NULL OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)
```

把：

```plsql
AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
```

改为：

```plsql
(CPS.VENDOR_ID IS NULL OR AIA.VENDOR_ID = CPS.VENDOR_ID)
```

#### 11.6.4 长期方案：字段语义治理

当前多个中间表 `ORG_ID` 实际保存 `HR_OPERATING_UNITS.SHORT_CODE`，建议长期改为：

| 字段 | 语义 |
|---|---|
| `COMPANY_CODE` | HEC 公司编码 / `HR_OPERATING_UNITS.SHORT_CODE` |
| `ORG_ID` | EBS `HR_OPERATING_UNITS.ORGANIZATION_ID` |

如果短期不能改表，可增加虚拟列或函数索引来支撑 `TO_CHAR` 比较。

#### 11.6.5 验证方式

- 对四个主入口锁定游标执行 `EXPLAIN PLAN`。
- 对比优化前后逻辑读、执行时间、索引使用情况。
- 至少用 1 万条中间表数据做批量锁定压测。

---

### 11.7 方案七：拆包治理路线

#### 11.7.1 目标

降低 6600+ 行单包的长期维护成本，但不在当前上线前做大重构。

#### 11.7.2 推荐拆分顺序

| 阶段 | 拆分对象 | 原因 |
|---|---|---|
| 1 | 日志、错误上下文、状态校验工具 | 低耦合，最容易拆 |
| 2 | 锁服务 `FREEZE/RELEASE/STALE` | 多入口复用，边界清晰 |
| 3 | 付款计划 DML 安全层 | 风险最高，值得单独治理 |
| 4 | 应付发票、预付款发票、核销三个业务包 | 最后拆，避免影响主链路 |

#### 11.7.3 拆分原则

- 每次只拆一个低耦合模块。
- 保持原公开入口不变，避免 EBS 并发程序重配。
- 原包只保留入口编排，新包承接内部实现。
- 每拆一块都跑 `debug_process_doc_hec_all_four_sqlplus.sql` 全量回归。

## 12. 建议任务拆分清单

| 任务 | 优先级 | 预计改动 | 验收标准 |
|---|---|---|---|
| 接入付款计划 DML 自动快照 | P0 | 包体 + 安全层脚本 + 回滚脚本 | 四类付款计划 DML 前均有 `CUX_AP_PAY_SCHED_BAK` 快照 |
| 接入 `BUILD_ERROR_CONTEXT` | P1 | 包体异常路径 | 关键异常信息包含模块、主键、请求 ID、SQLCODE、Backtrace |
| 安全日期排序落地 | P1 | 包规格 + 包体排序表达式 + 回归脚本 | 非法日期不再中断锁定/处理 |
| 显式化 `P_DO_COMMIT` 调用 | P1 | 包体状态回写调用点 | 所有状态回写调用明确传 `P_DO_COMMIT => 'Y'` 或 `'N'` |
| 批控制按 `BATCH_ID` 更新 | P1 | 包体批控制过程和调用点 | 同名批多 `BATCH_ID` 只更新当前批 |
| SQL 条件索引友好改写 | P2 | 包体游标 SQL + 执行计划验证 | 执行计划稳定使用目标索引 |
| 拆包治理 | P2 | 新增工具/锁/付款计划包 | 原入口不变，四入口回归通过 |

## 13. 文件级实施蓝图

本节把第 11 节方案下钻到包体过程、典型行号、执行顺序和验证抓手，避免优化项只停留在原则层面。

### 13.1 改造位置矩阵

| 优化项 | 包体过程/区域 | 当前典型位置 | 改造动作 | 验证抓手 |
|---|---|---:|---|---|
| 付款计划 DML 自动快照 | `CREATE_PAY_SCHEDULE` | 5072、5094、5132 | `UPDATE/DELETE/INSERT AP_PAYMENT_SCHEDULES_ALL` 前调用快照过程 | 快照表按 `REQUEST_ID + ACTION_CODE` 可查到记录 |
| 付款计划 DML 自动快照 | `UPDATE_PAY_SCHEDULE` | 5463、5511、5537 | 到期日更新、拆分源行更新、拆分目标行插入前落快照 | 拆分前后金额可按快照追溯 |
| 付款计划 DML 自动快照 | `UPDATE_PAY_SCHEDULE2` | 5844、5856、5882、5970、5982、6010、6098 | 无发票号拆分/余额拆分/插入前落快照 | 每一次源行变化都有变更前快照 |
| 异常上下文 | `PROCESS_ONE_PREPAY_INVOICE` | 2106 附近及同过程异常块 | 用 `BUILD_ERROR_CONTEXT` 包装 SQL 异常 | 错误信息含模块、业务键、请求 ID |
| 异常上下文 | `PROCESS_ONE_REIMB_INVOICE` | 3210、3217、3302、3385 等异常/状态回写路径 | 统一输出业务键和 AP 发票 ID | 并发日志能直接定位单据 |
| 安全日期排序 | 各锁定游标/主游标 | 文档 11.3 列出的 `ATTRIBUTE2/ATTRIBUTE8` | 替换 `TRANSLATE + TO_DATE` 为 `GET_SORT_DATE` | 非法日期不再触发 ORA-018xx |
| 提交策略显式化 | `UPDATE_*_STATUS` 调用点 | 1232、2292、3232、3302、3385、3886、4293 等 | 显式传 `P_DO_COMMIT` | grep 不再出现依赖默认提交的调用 |
| 批控制精准更新 | `CLEAR_AP_BATCH_CONTROL` 与调用点 | 328、2324、3263 | 增加 `P_BATCH_ID` 并优先按批 ID 更新 | 同名批只影响当前批 |

### 13.2 P0：付款计划 DML 自动快照实施步骤

#### 13.2.1 前置 SQL 对象

先在测试环境执行并确认以下对象存在：

```text
sql/CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql
```

验收 SQL：

```sql
SELECT object_name, object_type, status
  FROM user_objects
 WHERE object_name IN ('CUX_AP_PAY_SCHED_BAK', 'CUX_AP_PAY_SCHED_BAK_S');
```

#### 13.2.2 包体新增私有过程

建议放在 `LOG_PAY_SCHEDULE_DML` 后面，作为标准表 DML 安全层的一部分。

```plsql
PROCEDURE BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      IN VARCHAR2,
                                         P_CONTEXT     IN VARCHAR2,
                                         P_INVOICE_ID  IN NUMBER,
                                         P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                         P_AMOUNT      IN NUMBER DEFAULT NULL) IS
BEGIN
   INSERT INTO CUX_AP_PAY_SCHED_BAK
      (BACKUP_ID,
       BACKUP_DATE,
       REQUEST_ID,
       ACTION_CODE,
       CONTEXT_CODE,
       INVOICE_ID,
       PAYMENT_NUM,
       APS_ROWID,
       SNAPSHOT_DATA,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       LAST_UPDATE_LOGIN)
   SELECT CUX_AP_PAY_SCHED_BAK_S.NEXTVAL,
          SYSDATE,
          FND_GLOBAL.CONC_REQUEST_ID,
          P_ACTION,
          P_CONTEXT,
          APS.INVOICE_ID,
          APS.PAYMENT_NUM,
          APS.ROWID,
          SUBSTRB('DUE_DATE=' || TO_CHAR(APS.DUE_DATE, 'YYYY-MM-DD') ||
                  ';GROSS_AMOUNT=' || APS.GROSS_AMOUNT ||
                  ';INV_CURR_GROSS_AMOUNT=' || APS.INV_CURR_GROSS_AMOUNT ||
                  ';AMOUNT_REMAINING=' || APS.AMOUNT_REMAINING ||
                  ';PAYMENT_STATUS_FLAG=' || APS.PAYMENT_STATUS_FLAG ||
                  ';HOLD_FLAG=' || APS.HOLD_FLAG ||
                  ';ATTRIBUTE1=' || APS.ATTRIBUTE1 ||
                  ';ATTRIBUTE2=' || APS.ATTRIBUTE2 ||
                  ';ATTRIBUTE3=' || APS.ATTRIBUTE3 ||
                  ';ATTRIBUTE4=' || APS.ATTRIBUTE4 ||
                  ';CHANGE_AMOUNT=' || P_AMOUNT,
                  1,
                  4000),
          FND_GLOBAL.USER_ID,
          SYSDATE,
          FND_GLOBAL.USER_ID,
          SYSDATE,
          FND_GLOBAL.LOGIN_ID
     FROM AP_PAYMENT_SCHEDULES_ALL APS
    WHERE APS.INVOICE_ID = P_INVOICE_ID
      AND (P_PAYMENT_NUM IS NULL OR APS.PAYMENT_NUM = P_PAYMENT_NUM);

   LOG_PAY_SCHEDULE('付款计划DML前快照完成，ACTION=' || P_ACTION ||
                    '，CONTEXT=' || P_CONTEXT ||
                    '，INVOICE_ID=' || P_INVOICE_ID ||
                    '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL') ||
                    '，快照行数=' || SQL%ROWCOUNT);
END BACKUP_PAY_SCHEDULE_BEFORE_DML;
```

#### 13.2.3 `CREATE_PAY_SCHEDULE` 接入点

在现有 `LOG_PAY_SCHEDULE_DML` 之后、标准表 DML 之前增加快照：

| 位置 | 现有动作 | 建议快照参数 |
|---:|---|---|
| 5072 | 更新已部分支付默认计划 | `UPDATE_PARTIAL_PAID_DEFAULT / CREATE_PAY_SCHEDULE / L_INVOICE_ID / NULL` |
| 5094 | 删除默认付款计划 | `DELETE_DEFAULT_FOR_CREATE / CREATE_PAY_SCHEDULE / L_INVOICE_ID / NULL` |
| 5132 | 插入新计划 | `INSERT_CREATE / CREATE_PAY_SCHEDULE / L_INVOICE_ID / L_PAYMENT_NUM` |

说明：`INSERT` 前没有旧行，快照行数可能为 0，这是合理结果；关键是日志与动作一致，便于和 `LOG_PAY_SCHEDULE_DML` 对齐。

#### 13.2.4 `UPDATE_PAY_SCHEDULE` 接入点

| 位置 | 现有动作 | 建议快照参数 |
|---:|---|---|
| 5463 | 更新到期日 | `UPDATE_DUE_DATE / UPDATE_PAY_SCHEDULE / L_INVOICE_ID / NULL` |
| 5511 | 拆分源计划行 | `UPDATE_SPLIT_SOURCE / UPDATE_PAY_SCHEDULE / DATA.INVOICE_ID / DATA.PAYMENT_NUM` |
| 5537 | 插入拆分目标行 | `INSERT_SPLIT_TARGET / UPDATE_PAY_SCHEDULE / L_INVOICE_ID / L_PAYMENT_NUM` |

`UPDATE_DUE_DATE` 如果无法直接拿到 `PAYMENT_NUM`，短期可按发票维度快照；中期建议在查询命中计划行时同步取 `PAYMENT_NUM`，缩小快照粒度。

#### 13.2.5 `UPDATE_PAY_SCHEDULE2` 接入点

| 位置 | 现有动作 | 建议快照参数 |
|---:|---|---|
| 5844 | 无单号全额拆分删除源行 | `DELETE_NO_INVOICE_SOURCE_FULL / UPDATE_PAY_SCHEDULE2 / DATA.INVOICE_ID / DATA.PAYMENT_NUM` |
| 5856 | 无单号部分拆分更新源行 | `UPDATE_NO_INVOICE_SOURCE_PART / UPDATE_PAY_SCHEDULE2 / DATA.INVOICE_ID / DATA.PAYMENT_NUM` |
| 5882 | 无单号插入目标行 | `INSERT_NO_INVOICE_TARGET / UPDATE_PAY_SCHEDULE2 / DATA.INVOICE_ID / L_PAYMENT_NUM` |
| 5970 | 无单号余额拆分删除源行 | `DELETE_NO_INVOICE_SOURCE_REMAIN / UPDATE_PAY_SCHEDULE2 / DATA.INVOICE_ID / DATA.PAYMENT_NUM` |
| 5982 | 无单号余额拆分更新源行 | `UPDATE_NO_INVOICE_SOURCE_REMAIN / UPDATE_PAY_SCHEDULE2 / DATA.INVOICE_ID / DATA.PAYMENT_NUM` |
| 6010 | 无单号余额插入目标行 | `INSERT_NO_INVOICE_REMAIN_TARGET / UPDATE_PAY_SCHEDULE2 / DATA.INVOICE_ID / L_PAYMENT_NUM` |
| 6098 | 创建无单号目标计划 | 按现有 `LOG_PAY_SCHEDULE_DML` 的 `ACTION` 和上下文保持一致 |

#### 13.2.6 P0 验收 SQL

```sql
SELECT request_id,
       action_code,
       context_code,
       invoice_id,
       payment_num,
       COUNT(1) backup_count,
       MIN(backup_date) first_backup_date,
       MAX(backup_date) last_backup_date
  FROM cux_ap_pay_sched_bak
 WHERE request_id = :request_id
 GROUP BY request_id, action_code, context_code, invoice_id, payment_num
 ORDER BY action_code, invoice_id, payment_num;
```

通过标准：本次请求涉及的每个 `AP_PAYMENT_SCHEDULES_ALL` 变更动作，都能在上面 SQL 中看到对应快照或明确的 0 行插入前日志。

### 13.3 P1：`BUILD_ERROR_CONTEXT` 接入实施步骤

#### 13.3.1 改造原则

- 不改变原有错误码和状态流转，只增强错误信息。
- 先覆盖四个主业务过程，不一次性改完 78 个 `WHEN OTHERS`。
- 业务键优先级：接口主键 > 单据号 > AP 发票 ID > 请求 ID。

#### 13.3.2 第一批接入清单

| 过程 | 典型位置 | 业务键 | `P_EXTRA_MSG` 建议 |
|---|---:|---|---|
| `PROCESS_ONE_PREPAY_INVOICE` | 2106 附近 | `CHECK_REQUEST_ID` | 写入预付款发票接口行失败 |
| `PROCESS_ONE_PREPAY_INVOICE` | 导入/验证异常块 | `CHECK_REQUEST_ID` | 预付款发票导入或验证失败 |
| `PROCESS_ONE_REIMB_INVOICE` | 3210、3217 | `INVOICE_INTERFACE_ID` | 应付发票导入后回查 AP 发票失败 |
| `PROCESS_ONE_REIMB_INVOICE` | 3302 后验证失败 | `INVOICE_INTERFACE_ID/AP_INVOICE_ID` | 应付发票验证失败 |
| `PROCESS_ONE_PREPAY_APPLY` | 核销 API 异常 | `INTERFACE_ID/APPLY_NUM` | 预付款核销失败 |
| `CREATE/UPDATE_PAY_SCHEDULE` | `L_EXCEPTION` 汇总处 | `INVOICE_ID/EXPENSE_DOC_NUM` | 付款计划处理失败 |

#### 13.3.3 替换模板

```plsql
V_ERROR_MSG := BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_REIMB_INVOICE',
                                   P_BIZ_KEY    => TO_CHAR(R_INVOICES_H.INVOICE_INTERFACE_ID),
                                   P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                   P_EXTRA_MSG  => '应付发票导入后回查 AP 发票失败：' || V_ERROR_MSG);
```

#### 13.3.4 验收方式

- 人为制造供应商地点缺失、科目缺失、AP 验证失败、付款计划金额不一致四类错误。
- 并发日志和中间表错误字段中应包含：模块名、业务键、请求 ID、`SQLCODE`/`SQLERRM`、`FORMAT_ERROR_BACKTRACE`。

### 13.4 P1：安全日期排序实施步骤

#### 13.4.1 改造原则

当前 `GET_SORT_DATE` 如果是包体私有函数，可以直接在包体内替换游标排序表达式；如果 SQL 上下文需要从 SQL 引擎调用且遇到可见性问题，则把函数声明补到包规格。

#### 13.4.2 替换清单

| 场景 | 当前字段 | 推荐表达式 |
|---|---|---|
| 预付款发票单张处理 | `H.ATTRIBUTE8` | `GET_SORT_DATE(H.ATTRIBUTE8)` |
| 预付款发票锁定 | `H.ATTRIBUTE8` | `GET_SORT_DATE(H.ATTRIBUTE8)` |
| 应付发票单张处理 | `H.ATTRIBUTE2` | `GET_SORT_DATE(H.ATTRIBUTE2)` |
| 应付发票锁定 | `H.ATTRIBUTE2` | `GET_SORT_DATE(H.ATTRIBUTE2)` |
| 应付发票主游标 | `H.ATTRIBUTE2` | `GET_SORT_DATE(H.ATTRIBUTE2)` |

#### 13.4.3 验收数据

| 字段值 | 预期 |
|---|---|
| `2026-05-09 10:00:00` | 正常排序 |
| `2026-02-30 10:00:00` | 不报错，排到最后 |
| `2026-13-01 10:00:00` | 不报错，排到最后 |
| `abc` | 不报错，排到最后 |
| `NULL` | 不报错，排到最后 |

### 13.5 P1：提交策略显式化实施步骤

#### 13.5.1 改造范围

对以下状态回写过程的所有调用点显式传入 `P_DO_COMMIT`：

- `UPDATE_INVOICE_STATUS`
- `UPDATE_PREPAY_INVOICE_STATUS`
- `UPDATE_PREPAY_APPLY_STATUS`

#### 13.5.2 推荐规则

| 调用场景 | `P_DO_COMMIT` | 原因 |
|---|---|---|
| 导入成功回写 `IMPORT_SUCCESS` | `Y` | 支持断点续跑 |
| 验证失败回写 `VALIDATE_FAILED` | `Y` | 避免下次重复导入 |
| 单据成功 `COMPLETE/SUCCESS` | `Y` | 固化处理结果 |
| 单据失败 `ERROR/FAILED` | `Y` | 保留错误现场 |
| 内部批量临时状态，如仅用于当前事务判断 | `N` | 避免提前提交，但当前包暂不建议扩大使用 |

#### 13.5.3 静态验收

使用检索确认不存在依赖默认参数的调用：

```text
UPDATE_INVOICE_STATUS(... P_LOCK_REQUEST_ID => ...);
UPDATE_PREPAY_INVOICE_STATUS(... P_LOCK_REQUEST_ID => ...);
UPDATE_PREPAY_APPLY_STATUS(... P_LOCK_REQUEST_ID => ...);
```

通过标准：上述调用均显式出现 `P_DO_COMMIT => 'Y'` 或 `P_DO_COMMIT => 'N'`。

### 13.6 P1：批控制按 `BATCH_ID` 精确更新实施步骤

#### 13.6.1 包体变量

在预付款发票、应付发票导入回查正式 AP 发票时，新增变量：

```plsql
V_AP_BATCH_ID AP_INVOICES_ALL.BATCH_ID%TYPE;
```

#### 13.6.2 回查 SQL

把只取 `INVOICE_ID` 改为同时取 `BATCH_ID`：

```plsql
SELECT AIA.INVOICE_ID,
       AIA.BATCH_ID
  INTO V_AP_INVOICE_ID,
       V_AP_BATCH_ID
  FROM AP.AP_INVOICES_ALL AIA
 WHERE ...;
```

#### 13.6.3 调用改造

```plsql
CLEAR_AP_BATCH_CONTROL(P_BATCH_ID      => V_AP_BATCH_ID,
                       P_BATCH_NAME    => P_BATCH_NAME,
                       P_ORG_ID        => P_ORG_ID,
                       P_MODULE        => 'PROCESS_ONE_REIMB_INVOICE',
                       X_RETURN_STATUS => X_RETURN_STATUS,
                       X_MSG_DATA      => X_RETURN_MSG);
```

预付款发票过程同样传入 `V_AP_BATCH_ID`。

#### 13.6.4 验收方式

| 测试场景 | 预期结果 |
|---|---|
| 同名批只有当前批 | 当前 `BATCH_ID` 被清理 |
| 同名批存在多个 `BATCH_ID` | 只清理当前 AP 发票所在 `BATCH_ID` |
| 当前批混入非 HEC 来源发票 | 不清理并输出错误 |
| `BATCH_ID` 为空 | 回落到 `BATCH_NAME + ORG_ID` 原逻辑 |

## 14. 上线、回滚与运维闭环

### 14.1 推荐上线顺序

| 顺序 | 动作 | 是否可单独上线 | 前置条件 |
|---:|---|---|---|
| 1 | 执行 `CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql` | 是 | 确认对象不存在或结构一致 |
| 2 | 包体接入付款计划 DML 快照 | 是 | 安全层对象已创建 |
| 3 | 接入 `BUILD_ERROR_CONTEXT` | 是 | 无表结构依赖 |
| 4 | 替换安全日期排序 | 是 | 回归非法日期数据 |
| 5 | 显式化 `P_DO_COMMIT` | 是 | 确认提交语义不变 |
| 6 | `CLEAR_AP_BATCH_CONTROL` 支持 `BATCH_ID` | 是 | AP 发票回查 SQL 已同步取 `BATCH_ID` |
| 7 | SQL 条件和索引治理 | 建议单独上线 | 需执行计划评估 |

### 14.2 上线前检查清单

| 检查项 | SQL/脚本 | 通过标准 |
|---|---|---|
| 包编译状态 | `USER_OBJECTS` | 包规格、包体均 `VALID` |
| 安全层对象 | `CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql` | 表和序列存在且 `VALID` |
| 四入口回归 | `debug_process_doc_hec_all_four_sqlplus.sql` | 四入口均可完成或按预期进入错误重跑 |
| 运维核查 | `CUX_PROCESS_DOC_HEC_PCK_运维核查_sqlplus.sql` | 无异常锁、无明显对账差异 |
| 付款计划快照 | 快照验收 SQL | 标准表 DML 前有快照记录 |

### 14.3 回滚策略

| 改造项 | 回滚方式 | 数据影响 |
|---|---|---|
| 安全层表/序列 | 保留对象，不建议删除 | 无业务影响，只保存快照 |
| 包体快照调用 | 回退包体上一版 | 已产生快照可保留用于审计 |
| 异常上下文 | 回退包体上一版 | 不影响业务数据 |
| 安全日期排序 | 回退包体上一版 | 非法日期可能重新触发排序异常 |
| `P_DO_COMMIT` 显式化 | 回退包体上一版 | 语义应保持一致 |
| 批控制 `BATCH_ID` | 回退包体上一版 | 回到批名维度控制 |
| SQL/索引治理 | 分别回退 SQL 或索引 | 索引回退需评估执行计划 |

### 14.4 生产问题应急抓手

| 问题 | 第一查询 | 第二动作 |
|---|---|---|
| 付款计划金额异常 | 查 `CUX_AP_PAY_SCHED_BAK` 快照 | 用回滚辅助脚本生成修复 SQL |
| 单据失败但不知道原因 | 查中间表错误字段和并发日志 | 用 `BUILD_ERROR_CONTEXT` 中业务键定位 |
| 并发长时间不处理 | 查 `OBJECT_VERSION_NUMBER/REQUEST_ID` | 对照 `FND_CONCURRENT_REQUESTS` 判断是否陈旧锁 |
| AP 批控制异常 | 查 `AP_BATCHES_ALL` 当前 `BATCH_ID` | 核对批内发票来源和控制金额 |
| 重跑重复处理 | 查中间表状态和 AP 发票号 | 确认 `IMPORT_SUCCESS/VALIDATE_FAILED` 续跑分支 |

## 15. 最小验收矩阵

| 验收编号 | 场景 | 入口 | 预期 |
|---|---|---|---|
| T01 | 预付款发票正常导入验证 | `PROCESS_PREPAY_INVOICE` | 状态 `COMPLETE`，AP 预付款发票生成 |
| T02 | 应付发票正常导入验证 | `PROCESS_REIMB_INVOICE` | 状态 `COMPLETE`，AP 标准发票生成 |
| T03 | 应付发票后置创建付款计划 | `PROCESS_REIMB_INVOICE` | 付款计划生成，快照表有记录 |
| T04 | 预付款核销正常处理 | `PROCESS_PREPAY_APPLY` | 状态 `COMPLETE`，AP 核销成功 |
| T05 | 独立付款计划创建 | `PROCESS_PAYMENT_SCHEDULE` | 状态 `SUCCESS`，标准表 DML 有快照 |
| T06 | 独立付款计划更新/拆分 | `PROCESS_PAYMENT_SCHEDULE` | 源行和目标行金额正确，快照可追溯 |
| T07 | ERROR/FAILED 重跑 | 四入口 | 可自动重跑，不需要手工改回 `NEW` |
| T08 | 非法排序日期 | 预付款/应付入口 | 不抛 ORA-018xx，记录排到最后 |
| T09 | 同名批多 `BATCH_ID` | 预付款/应付入口 | 只清理当前 `BATCH_ID` 批控制 |
| T10 | AP 验证失败 | 预付款/应付入口 | 状态为 `VALIDATE_FAILED`，重跑不重复导入 |
| T11 | 金额不一致 | 付款计划入口 | 状态失败，错误信息含模块和业务键 |
| T12 | 并发中断后重跑 | 四入口 | 陈旧锁释放后可继续处理 |

综上，本轮可安全落地的 `P0 付款计划 DML 自动快照`、`P1 错误上下文/安全日期/P_DO_COMMIT/批控制` 已完成；继续优化应聚焦在可分步上线、可验证、可回滚的 P2/P3 治理项上，优先做结构化回滚、预检、执行计划验证和告警固化。

## 16. 四次落地后仍可继续落地的优化方案

四次落地后，原 P0/P1 阻断类问题已经收敛；当前还能继续做的不是再改主业务逻辑，而是把“可观测、可回滚、可预检、可性能验证”做成标准化抓手。以下方案均可独立上线，默认不改变四个主入口的业务语义。

### 16.1 方案一：付款计划快照从文本快照升级为结构化快照

#### 16.1.1 当前状态

`BACKUP_PAY_SCHEDULE_BEFORE_DML` 已经在 `AP_PAYMENT_SCHEDULES_ALL` 直接 DML 前写入 `CUX_AP_PAY_SCHED_BAK`，但核心快照内容仍集中在 `SNAPSHOT_DATA VARCHAR2(4000)` 文本字段。人工排障可用，但如果要自动生成回滚 SQL、对账差异或结构化报表，仍需要 `REGEXP_SUBSTR` 解析文本，稳定性和可维护性一般。

#### 16.1.2 可落地目标

新增结构化快照列或新增明细表，保留原 `SNAPSHOT_DATA` 兼容现有脚本，同时把关键字段单独落列。

推荐新增列：

| 列名 | 类型 | 来源字段 |
|---|---|---|
| `DUE_DATE_BAK` | `DATE` | `APS.DUE_DATE` |
| `GROSS_AMOUNT_BAK` | `NUMBER` | `APS.GROSS_AMOUNT` |
| `AMOUNT_REMAINING_BAK` | `NUMBER` | `APS.AMOUNT_REMAINING` |
| `INV_CURR_GROSS_AMOUNT_BAK` | `NUMBER` | `APS.INV_CURR_GROSS_AMOUNT` |
| `PAYMENT_STATUS_FLAG_BAK` | `VARCHAR2(1)` | `APS.PAYMENT_STATUS_FLAG` |
| `HOLD_FLAG_BAK` | `VARCHAR2(1)` | `APS.HOLD_FLAG` |
| `ATTRIBUTE1_BAK` | `VARCHAR2(150)` | `APS.ATTRIBUTE1` |
| `ATTRIBUTE2_BAK` | `VARCHAR2(150)` | `APS.ATTRIBUTE2` |
| `ATTRIBUTE3_BAK` | `VARCHAR2(150)` | `APS.ATTRIBUTE3` |
| `ATTRIBUTE4_BAK` | `VARCHAR2(150)` | `APS.ATTRIBUTE4` |
| `CHANGE_AMOUNT` | `NUMBER` | 本次处理金额 |
| `CHANGE_PHASE` | `VARCHAR2(30)` | `BEFORE/AFTER`，用于后续扩展后置快照 |

#### 16.1.3 SQL 脚本改造

在 `sql/CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql` 中增加幂等加列逻辑：

```plsql
DECLARE
   L_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COUNT
     FROM USER_TAB_COLUMNS
    WHERE TABLE_NAME = 'CUX_AP_PAY_SCHED_BAK'
      AND COLUMN_NAME = 'GROSS_AMOUNT_BAK';

   IF L_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE CUX_AP_PAY_SCHED_BAK ADD (
         DUE_DATE_BAK DATE,
         GROSS_AMOUNT_BAK NUMBER,
         AMOUNT_REMAINING_BAK NUMBER,
         INV_CURR_GROSS_AMOUNT_BAK NUMBER,
         PAYMENT_STATUS_FLAG_BAK VARCHAR2(1),
         HOLD_FLAG_BAK VARCHAR2(1),
         ATTRIBUTE1_BAK VARCHAR2(150),
         ATTRIBUTE2_BAK VARCHAR2(150),
         ATTRIBUTE3_BAK VARCHAR2(150),
         ATTRIBUTE4_BAK VARCHAR2(150),
         CHANGE_AMOUNT NUMBER,
         CHANGE_PHASE VARCHAR2(30)
      )';
   END IF;
END;
/
```

#### 16.1.4 包体改造点

修改 `BACKUP_PAY_SCHEDULE_BEFORE_DML` 的 `INSERT INTO CUX_AP_PAY_SCHED_BAK`，在保留 `SNAPSHOT_DATA` 的同时写入结构化列。

验收标准：

```sql
SELECT action_code,
       invoice_id,
       payment_num,
       gross_amount_bak,
       amount_remaining_bak,
       inv_curr_gross_amount_bak,
       payment_status_flag_bak,
       change_amount
  FROM cux_ap_pay_sched_bak
 WHERE request_id = :request_id
 ORDER BY backup_id;
```

通过标准：不需要解析 `SNAPSHOT_DATA` 即可看清每次标准表 DML 前的关键金额和状态。

### 16.2 方案二：补充 INSERT 后置快照，闭合新增行回滚链路

#### 16.2.1 当前状态

当前 `BACKUP_PAY_SCHEDULE_BEFORE_DML` 是“DML 前快照”。对 `UPDATE/DELETE` 很有效；但对 `INSERT` 类动作，DML 前目标行尚不存在，快照行数可能为 0。现有回滚辅助脚本也明确提示 INSERT 场景需人工确认后删除。

#### 16.2.2 可落地目标

新增 `BACKUP_PAY_SCHEDULE_AFTER_DML`，只在 `INSERT INTO AP_PAYMENT_SCHEDULES_ALL` 成功后调用，记录新增行的完整关键字段，并将 `CHANGE_PHASE='AFTER'`。

#### 16.2.3 包体改造点

建议复用 `BACKUP_PAY_SCHEDULE_BEFORE_DML` 的查询主体，增加参数或独立过程：

```plsql
PROCEDURE BACKUP_PAY_SCHEDULE_AFTER_DML(P_ACTION      IN VARCHAR2,
                                        P_CONTEXT     IN VARCHAR2,
                                        P_INVOICE_ID  IN NUMBER,
                                        P_PAYMENT_NUM IN NUMBER,
                                        P_AMOUNT      IN NUMBER DEFAULT NULL) IS
BEGIN
   BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => P_ACTION || '_AFTER',
                                  P_CONTEXT     => P_CONTEXT,
                                  P_INVOICE_ID  => P_INVOICE_ID,
                                  P_PAYMENT_NUM => P_PAYMENT_NUM,
                                  P_AMOUNT      => P_AMOUNT);
END BACKUP_PAY_SCHEDULE_AFTER_DML;
```

如果执行了 16.1 的结构化列，则在内部写入 `CHANGE_PHASE='AFTER'` 更清晰。

#### 16.2.4 建议接入点

| 过程 | INSERT 动作 | 接入位置 |
|---|---|---|
| `CREATE_PAY_SCHEDULE` | `INSERT_CREATE` | `INSERT INTO AP_PAYMENT_SCHEDULES_ALL` 成功后、日志输出前 |
| `UPDATE_PAY_SCHEDULE` | `INSERT_SPLIT_TARGET` | 插入拆分目标计划成功后 |
| `UPDATE_PAY_SCHEDULE2` | `INSERT_NO_INVOICE_TARGET` / `INSERT_NO_INVOICE_TARGET_HANDLE` / `INSERT_NO_INVOICE_TARGET_REMAIN` | 每个插入成功后 |

#### 16.2.5 回滚脚本增强

在 `sql/CUX_PROCESS_DOC_HEC_PCK_付款计划DML回滚_sqlplus.sql` 中新增 INSERT 场景参考 SQL：

```sql
SELECT '/* INSERT回滚候选，BACKUP_ID=' || B.BACKUP_ID || ' */' || CHR(10) ||
       'DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS' || CHR(10) ||
       ' WHERE APS.INVOICE_ID = ' || B.INVOICE_ID || CHR(10) ||
       '   AND APS.PAYMENT_NUM = ' || B.PAYMENT_NUM || CHR(10) ||
       '   AND NVL(APS.PAYMENT_STATUS_FLAG, ''N'') <> ''Y''' || CHR(10) ||
       '   AND NVL(APS.ATTRIBUTE1, ''N'') = ''N'';' AS ROLLBACK_SQL
  FROM CUX_AP_PAY_SCHED_BAK B
 WHERE B.REQUEST_ID = TO_NUMBER('&&P_REQUEST_ID')
   AND B.ACTION_CODE LIKE 'INSERT%AFTER';
```

验收标准：新增付款计划行可以从 `AFTER` 快照反查并生成删除候选 SQL。

### 16.3 方案三：上线前预检脚本固化为“阻断式”检查

#### 16.3.1 当前状态

已有 `CUX_PROCESS_DOC_HEC_PCK_运维核查_sqlplus.sql`、索引核查脚本、四入口回归脚本，但更多是展示结果，不一定能作为上线闸门自动失败。

#### 16.3.2 可落地目标

新增 `sql/CUX_PROCESS_DOC_HEC_PCK_上线前阻断检查_sqlplus.sql`，检查失败时通过 `RAISE_APPLICATION_ERROR` 阻断上线或投产前验证。

#### 16.3.3 建议检查项

| 检查项 | 阻断条件 |
|---|---|
| 包对象状态 | 包规格/包体不是 `VALID` |
| 快照对象 | `CUX_AP_PAY_SCHED_BAK` 或序列不存在 |
| 锁字段 | 四张中间表缺少 `OBJECT_VERSION_NUMBER/REQUEST_ID` |
| 陈旧锁 | `OBJECT_VERSION_NUMBER=2` 且无运行中请求超过阈值 |
| AP 批混源 | 同一批存在 HEC 与非 HEC 来源混用且批控制不为空 |
| 付款计划负数 | `GROSS_AMOUNT/AMOUNT_REMAINING/INV_CURR_GROSS_AMOUNT < 0` |
| 索引缺失 | 核心中间表无建议组合索引 |

#### 16.3.4 脚本模板

```plsql
DECLARE
   L_CNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_CNT
     FROM USER_OBJECTS
    WHERE OBJECT_NAME IN ('CUX_PROCESS_DOC_HEC_PCK', 'CUX_AP_PAY_SCHED_BAK')
      AND STATUS <> 'VALID';

   IF L_CNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20001, '上线前检查失败：存在 INVALID 对象');
   END IF;
END;
/
```

验收标准：正常环境脚本返回成功；人为制造一条陈旧锁或 INVALID 对象时脚本返回非 0。

### 16.4 方案四：核心 SQL 条件改写与执行计划基线验证

#### 16.4.1 当前状态

包内仍存在对性能有影响的写法，例如：

| 位置 | 当前写法 | 风险 |
|---|---|---|
| `FREEZE_PAY_SCHEDULE_DATA` | `CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)` | 参数为空/非空执行计划不稳定 |
| `CREATE_PAY_SCHEDULE` | `AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)` | 可能影响 `AP_INVOICES_ALL` 索引选择 |
| 多个入口 | `TO_CHAR(HOU.SHORT_CODE) = TO_CHAR(...)` | 类型转换影响索引和基数估算 |
| 并发防重 | `NVL(FCR.ARGUMENTx, '#NULL#') = NVL(...)` | 对 FND 请求表索引不友好，但数据量可控 |

#### 16.4.2 可落地目标

先改中间表和 AP 标准表主链路查询，不优先动 `FND_CONCURRENT_REQUESTS` 防重逻辑。

推荐替换：

```plsql
CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)
```

改为：

```plsql
(P_INVOICE_NUM IS NULL OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)
```

```plsql
AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
```

改为：

```plsql
(CPS.VENDOR_ID IS NULL OR AIA.VENDOR_ID = CPS.VENDOR_ID)
```

```plsql
HOU.ORGANIZATION_ID = NVL(P_ORG_ID, HOU.ORGANIZATION_ID)
```

改为：

```plsql
(P_ORG_ID IS NULL OR HOU.ORGANIZATION_ID = P_ORG_ID)
```

#### 16.4.3 执行计划验证脚本

扩展 `sql/CUX_PROCESS_DOC_HEC_PCK_索引核查与优化建议.sql`，增加 `DBMS_XPLAN.DISPLAY_CURSOR` 或 `EXPLAIN PLAN` 对比模板：

```sql
EXPLAIN PLAN FOR
SELECT /* CUX_HEC_PAY_SCHED_FREEZE_CHECK */ CPS.INTERFACE_ID
  FROM CUX_PAYMENT_SCHEDULES CPS
 WHERE (:P_COMPANY_CODE IS NULL OR TO_CHAR(CPS.ORG_ID) = TO_CHAR(:P_COMPANY_CODE))
   AND (:P_INVOICE_NUM IS NULL OR CPS.EXPENSE_DOC_NUM = :P_INVOICE_NUM)
   AND CPS.INT_STATUS IN ('UNPROCESS', 'FAILED')
   AND CPS.UPDATE_FLAG IN ('N', 'Y');

SELECT * FROM TABLE(DBMS_XPLAN.DISPLAY);
```

验收标准：在 1 万/10 万中间表数据量下，对比优化前后逻辑读和执行时间，至少付款计划锁定与创建游标不退化。

### 16.5 方案五：函数索引或虚拟列支撑公司编码转换

#### 16.5.1 当前状态

中间表 `ORG_ID` 实际保存公司编码 `SHORT_CODE`，而 EBS 标准字段 `ORG_ID` 通常表示 `ORGANIZATION_ID`。当前代码为了兼容历史字段语义，多处使用 `TO_CHAR` 比较。

#### 16.5.2 可落地目标

短期不改字段语义，先增加函数索引或虚拟列支撑现有查询；长期再推动字段模型治理。

#### 16.5.3 函数索引建议

```sql
CREATE INDEX EMSTOERP.CUX_PAYMENT_SCHEDULES_N2
    ON EMSTOERP.CUX_PAYMENT_SCHEDULES(TO_CHAR(ORG_ID), INT_STATUS, UPDATE_FLAG, OBJECT_VERSION_NUMBER, EXPENSE_DOC_NUM, ATTRIBUTE4);

CREATE INDEX EMSTOERP.CUX_REIMB_INVOICE_H_N4
    ON EMSTOERP.CUX_REIMB_INVOICE_H(TO_CHAR(ORG_ID), SOURCE, INT_STATUS, OBJECT_VERSION_NUMBER, GROUP_ID, INVOICE_NUM);

CREATE INDEX EMSTOERP.CUX_CHECKS_REQUEST_H_N5
    ON EMSTOERP.CUX_CHECKS_REQUEST_H(TO_CHAR(ORG_ID), SOURCE, INT_STATUS, OBJECT_VERSION_NUMBER, ATTRIBUTE15, CHECK_REQUEST_NUMBER);

CREATE INDEX EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_N4
    ON EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY(TO_CHAR(ORG_ID), INT_STATUS, OBJECT_VERSION_NUMBER, APPLY_NUM);
```

注意：是否创建函数索引必须先看现有索引、数据分布和 DML 压力；建议先在 UAT 用不可见索引或测试库验证。

#### 16.5.4 验收标准

- 锁定游标执行计划能使用目标索引或逻辑读下降。
- 中间表写入性能无明显退化。
- 回归四入口脚本通过。

### 16.6 方案六：陈旧锁释放改为“预览 + 执行”双模式

#### 16.6.1 当前状态

`RELEASE_STALE_INTERFACE_LOCKS` 会在入口开始时自动释放超时锁，且使用自治事务提交。逻辑已能解决异常中断后的卡锁问题，但运维侧无法在释放前预览本次将释放哪些记录。

#### 16.6.2 可落地目标

新增参数 `P_DRY_RUN IN VARCHAR2 DEFAULT 'N'`，或新增只读过程 `REPORT_STALE_INTERFACE_LOCKS`，先输出将释放的数量和关键业务键，再决定是否释放。

#### 16.6.3 推荐改法

低风险做法：不改现有入口调用，新增只读过程和 SQL 脚本。

新增脚本：`sql/CUX_PROCESS_DOC_HEC_PCK_陈旧锁预览_sqlplus.sql`

输出字段：

| 域 | 业务键 | REQUEST_ID | LAST_UPDATE_DATE | REQUEST 状态 |
|---|---|---|---|---|
| 应付发票 | `INVOICE_NUM/INVOICE_INTERFACE_ID` | 当前锁请求 | 锁更新时间 | 是否仍在运行 |
| 预付款发票 | `CHECK_REQUEST_NUMBER` | 当前锁请求 | 锁更新时间 | 是否仍在运行 |
| 预付款核销 | `APPLY_NUM/INTERFACE_ID` | 当前锁请求 | 锁更新时间 | 是否仍在运行 |
| 付款计划 | `EXPENSE_DOC_NUM/INTERFACE_ID` | 当前锁请求 | 锁更新时间 | 是否仍在运行 |

验收标准：入口自动释放前，运维脚本可看到即将释放的候选记录；脚本不做 DML，可安全在生产执行。

### 16.7 方案七：异常和失败状态固化为监控视图 + 告警 SQL

#### 16.7.1 当前状态

已有监控视图和运维核查脚本，但尚未形成固定告警阈值，例如失败数、陈旧锁数、付款计划负数、批控制异常等。

#### 16.7.2 可落地目标

在 `sql/CUX_PROCESS_DOC_HEC_PCK_监控视图_sqlplus.sql` 基础上新增统一告警视图：

```sql
CREATE OR REPLACE VIEW CUX_PROCESS_DOC_HEC_ALERT_V AS
SELECT 'REIMB_ERROR' ALERT_TYPE,
       COUNT(1) ALERT_COUNT
  FROM CUX_REIMB_INVOICE_H
 WHERE SOURCE = 'N_HEC'
   AND INT_STATUS IN ('ERROR', 'VALIDATE_FAILED')
UNION ALL
SELECT 'PREPAY_ERROR', COUNT(1)
  FROM CUX_CHECKS_REQUEST_H
 WHERE SOURCE = 'N_HEC'
   AND INT_STATUS IN ('ERROR', 'VALIDATE_FAILED')
UNION ALL
SELECT 'APPLY_ERROR', COUNT(1)
  FROM CUX_ERP_PREPAY_NUM_APPLY
 WHERE INT_STATUS IN ('ERROR', 'FAILED')
UNION ALL
SELECT 'PAY_SCHEDULE_FAILED', COUNT(1)
  FROM CUX_PAYMENT_SCHEDULES
 WHERE INT_STATUS = 'FAILED'
UNION ALL
SELECT 'PAY_SCHEDULE_NEGATIVE', COUNT(1)
  FROM AP_PAYMENT_SCHEDULES_ALL
 WHERE NVL(GROSS_AMOUNT, 0) < 0
    OR NVL(AMOUNT_REMAINING, 0) < 0
    OR NVL(INV_CURR_GROSS_AMOUNT, 0) < 0;
```

#### 16.7.3 告警阈值

| 告警类型 | 阈值 |
|---|---:|
| `REIMB_ERROR` | > 0 |
| `PREPAY_ERROR` | > 0 |
| `APPLY_ERROR` | > 0 |
| `PAY_SCHEDULE_FAILED` | > 0 |
| `PAY_SCHEDULE_NEGATIVE` | > 0，必须立即处理 |
| `STALE_LOCK` | > 0 且超过 120 分钟 |

验收标准：运维只需查询一个视图即可知道是否有异常；后续可接入 EBS 定时请求或外部监控平台。

### 16.8 方案八：付款计划处理增加批量上限参数，降低误全量冲击

#### 16.8.1 当前状态

`PROCESS_PAYMENT_SCHEDULE` 已有 `P_ALLOW_FULL_RUN` 防止三参数全空误全量执行。但一旦显式允许全量，或者按公司维度运行，仍可能一次锁定大量付款计划。

#### 16.8.2 可落地目标

新增可选参数 `P_MAX_ROWS IN NUMBER DEFAULT NULL`，在锁定游标中限制本次最多处理行数。并发入口可以暂不暴露该参数，主过程内部调用或临时维护时使用。

#### 16.8.3 改造点

- 包规格和包体 `PROCESS_PAYMENT_SCHEDULE` 增加 `P_MAX_ROWS`。
- `FREEZE_PAY_SCHEDULE_DATA` 增加 `P_MAX_ROWS`。
- 锁定游标增加外层 `ROWNUM <= P_MAX_ROWS` 条件。

示例：

```plsql
AND (P_MAX_ROWS IS NULL OR ROWNUM <= P_MAX_ROWS)
```

更稳妥写法是外层包一层查询，避免和 `ORDER BY`/锁定顺序产生歧义。

#### 16.8.4 验收标准

- 传 `P_MAX_ROWS=10` 时只锁定最多 10 条。
- 不传参数时保持当前行为不变。
- 并发入口现有参数和行为不变。

### 16.9 方案九：拆包先从工具层开始，不动业务入口

#### 16.9.1 当前状态

包体已经约 6795 行，包含日志、错误、锁、状态回写、预付款发票、应付发票、核销、付款计划等多个职责。继续堆叠会增加回归成本。

#### 16.9.2 可落地目标

先拆低耦合工具层，不动四个公开入口，不改 EBS 并发程序配置。

#### 16.9.3 推荐第一阶段拆分

新增：`CUX_PROCESS_DOC_HEC_UTIL_PKG`

迁移内容：

| 当前对象 | 迁移到工具包后收益 |
|---|---|
| `LOG_MSG` / `OUT_MSG` | 日志统一 |
| `BUILD_ERROR_CONTEXT` | 错误上下文可复用 |
| `ASSERT_HEC_STATUS` | 状态校验集中 |
| `COMMIT_STATUS` | 提交日志集中 |
| `GET_SORT_DATE` | 安全日期函数复用 |
| `GET_ORG_ID` | 公司编码转换复用 |

#### 16.9.4 迁移原则

- 原包公开入口不变。
- 先复制工具函数到新包并让原包调用新包。
- UAT 跑四入口回归通过后，再删除原包内重复工具实现。
- 每次只迁移一类工具，不和业务 SQL 优化混在同一补丁。

## 17. 新一轮建议任务拆分

| 任务 | 优先级 | 改造对象 | 是否改变业务逻辑 | 验收标准 |
|---|---|---|---|---|
| 结构化付款计划快照 | P2 | 安全层 SQL + `BACKUP_PAY_SCHEDULE_BEFORE_DML` | 否 | 快照关键字段可直接查询，无需解析文本 |
| INSERT 后置快照与删除候选回滚 SQL | P2 | 包体 INSERT 成功后 + 回滚脚本 | 否 | 新增付款计划行可生成受控删除候选 SQL |
| 上线前阻断检查脚本 | P2 | 新增 SQLPlus 脚本 | 否 | 异常对象/陈旧锁/负数计划可阻断验证 |
| 核心 SQL 条件改写 | P2 | 付款计划锁定/创建/更新游标 | 否 | 执行计划不退化，四入口回归通过 |
| 函数索引/虚拟列验证 | P2 | 索引脚本 | 否 | UAT 逻辑读下降或计划更稳定 |
| 陈旧锁预览脚本 | P2 | 新增只读 SQLPlus 脚本 | 否 | 运维可预览自动释放候选记录 |
| 告警视图固化 | P3 | 监控视图脚本 | 否 | 单视图输出失败/锁/负数等告警计数 |
| `P_MAX_ROWS` 批量上限 | P3 | 付款计划主入口和锁定过程 | 可选增强 | 不传参数行为不变，传参可限制处理量 |
| 工具层拆包 | P3 | 新增工具包 + 原包调用替换 | 否 | 原四入口不变，回归脚本通过 |

## 18. 建议实施顺序

1. **先做 16.3 上线前阻断检查脚本和 16.7 告警视图。** 这两项不改包体，收益高、风险低，是最适合继续落地的运维抓手。
2. **再做 16.1/16.2 付款计划结构化快照和 INSERT 后置快照。** 这两项补齐回滚闭环，但涉及快照表结构和包体，建议单独补丁。
3. **然后做 16.4/16.5 SQL 与索引治理。** 必须先在 UAT 采执行计划和逻辑读，不建议直接生产上线。
4. **最后做 16.8/16.9 参数增强和拆包。** 这属于长期维护能力建设，不应混入生产风险修复补丁。

结论：五次复核后，上一轮建议的结构化快照、INSERT 后置快照、上线前阻断检查、告警视图、陈旧锁预览、执行计划基线、公司编码索引预览、`P_MAX_ROWS` 和工具层拆包第一阶段均已有落地痕迹；当前剩余优化点主要集中在脚本与包规格一致性、批量处理确定性、少量 SQL 谓词改写、快照表生命周期治理和上线脚本健壮性。

## 19. 五次复核：最新落地状态确认

用户再次优化后，当前包与脚本相比四次复核又有明显推进：

| 上轮建议 | 当前状态 | 证据位置 | 判断 |
|---|---|---|---|
| 结构化付款计划快照 | 已落地 | `sql/release/CUX_PROCESS_DOC_HEC_PCK_标准表DML安全层_sqlplus.sql` 已新增 `SNAPSHOT_STAGE`、`DUE_DATE`、`GROSS_AMOUNT`、`AMOUNT_REMAINING` 等列 | 已完成 |
| INSERT 后置快照 | 已落地 | 包体 `BACKUP_PAY_SCHEDULE_BEFORE_DML` 增加 `P_SNAPSHOT_STAGE`，INSERT 后调用 `AFTER_INSERT` | 已完成 |
| 受控 INSERT 删除候选 SQL | 已落地 | `sql/rollback/CUX_PROCESS_DOC_HEC_PCK_付款计划DML回滚_sqlplus.sql` 新增 INSERT 后置快照删除 SQL | 已完成 |
| 上线前阻断检查 | 已落地 | `sql/precheck/CUX_PROCESS_DOC_HEC_PCK_上线前阻断检查_sqlplus.sql` | 已完成，但仍可增强缺失对象检查 |
| 执行计划基线 | 已落地 | `sql/precheck/CUX_PROCESS_DOC_HEC_PCK_执行计划基线_sqlplus.sql` | 已完成 |
| 公司编码索引预览 | 已落地 | `sql/release/CUX_PROCESS_DOC_HEC_PCK_公司编码索引优化_sqlplus.sql` 默认 `P_EXECUTE_DDL=N` | 已完成 |
| 陈旧锁预览 | 已落地 | `sql/postcheck/CUX_PROCESS_DOC_HEC_PCK_陈旧锁预览_sqlplus.sql` | 已完成，但提示调用私有过程需修正 |
| 告警视图 | 已落地 | `sql/release/CUX_PROCESS_DOC_HEC_PCK_监控视图_sqlplus.sql` 新增 `CUX_HEC_PROCESS_ALERT_V` | 已完成 |
| `P_MAX_ROWS` 批量上限 | 已落地 | 包规格 `PROCESS_PAYMENT_SCHEDULE`、包体 `FREEZE_PAY_SCHEDULE_DATA` 已支持 | 已完成，但可补排序确定性 |
| 工具层拆包 | 已落地第一阶段 | 新增 `pkg/CUX_PROCESS_DOC_HEC_UTIL_PKG.pck`，主包已委托工具包 | 已完成第一阶段 |

## 20. 五次复核后仍可落地的优化项

### 20.1 方案一：公开或修正陈旧锁释放入口

#### 20.1.1 当前问题

`sql/postcheck/CUX_PROCESS_DOC_HEC_PCK_陈旧锁预览_sqlplus.sql` 提示：

```plsql
BEGIN APPS.CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS(120); END;
```

但 `RELEASE_STALE_INTERFACE_LOCKS` 当前只在包体内部定义，并未出现在包规格公开接口中。外部 SQLPlus 直接调用会报过程不存在或不可见。

#### 20.1.2 推荐落地方式

不要直接把内部过程裸暴露给所有调用方，建议新增受控公开包装入口：

```plsql
PROCEDURE RELEASE_STALE_LOCKS_CP(ERRBUF            OUT NOCOPY VARCHAR2,
                                 RETCODE           OUT NOCOPY VARCHAR2,
                                 P_TIMEOUT_MINUTES IN NUMBER DEFAULT 120);
```

包体实现：

```plsql
PROCEDURE RELEASE_STALE_LOCKS_CP(ERRBUF            OUT NOCOPY VARCHAR2,
                                 RETCODE           OUT NOCOPY VARCHAR2,
                                 P_TIMEOUT_MINUTES IN NUMBER DEFAULT 120) IS
BEGIN
   RETCODE := '0';
   ERRBUF  := NULL;

   RELEASE_STALE_INTERFACE_LOCKS(P_TIMEOUT_MINUTES => P_TIMEOUT_MINUTES);

   ERRBUF := 'HEC 陈旧锁释放完成，P_TIMEOUT_MINUTES=' || P_TIMEOUT_MINUTES;
   OUT_MSG(ERRBUF);
EXCEPTION
   WHEN OTHERS THEN
      RETCODE := '2';
      ERRBUF  := BUILD_ERROR_CONTEXT(P_MODULE    => 'RELEASE_STALE_LOCKS_CP',
                                     P_BIZ_KEY   => 'TIMEOUT=' || P_TIMEOUT_MINUTES,
                                     P_EXTRA_MSG => '手工释放陈旧锁失败');
      OUT_MSG(ERRBUF);
END RELEASE_STALE_LOCKS_CP;
```

同时把预览脚本提示改为：

```plsql
DECLARE
   L_ERRBUF  VARCHAR2(4000);
   L_RETCODE VARCHAR2(10);
BEGIN
   APPS.CUX_PROCESS_DOC_HEC_PCK.RELEASE_STALE_LOCKS_CP(L_ERRBUF, L_RETCODE, 120);
   DBMS_OUTPUT.PUT_LINE('RETCODE=' || L_RETCODE || '，ERRBUF=' || L_ERRBUF);
END;
/
```

#### 20.1.3 验收标准

- 预览脚本只查不改。
- 手工释放入口能从 SQLPlus 调用。
- 包规格中只公开受控 CP 包装，不直接公开内部过程。

### 20.2 方案二：`P_MAX_ROWS` 批量锁定增加确定性排序

#### 20.2.1 当前问题

`P_MAX_ROWS` 已能限制本次锁定数量，但 `FREEZE_PAY_SCHEDULE_DATA` 的锁定游标没有 `ORDER BY`。当按公司或全量处理且传入 `P_MAX_ROWS` 时，本次锁到哪几条数据取决于执行计划和访问路径，不利于运维解释，也可能造成部分数据长期靠后。

#### 20.2.2 推荐落地方式

在付款计划锁定游标中增加稳定排序：

```plsql
ORDER BY CPS.ORG_ID,
         CPS.EXPENSE_DOC_NUM NULLS LAST,
         CPS.UPDATE_FLAG,
         CPS.INTERFACE_ID
FOR UPDATE NOWAIT;
```

如果担心排序与 `FOR UPDATE` 组合影响执行计划，可先在 `sql/precheck/CUX_PROCESS_DOC_HEC_PCK_执行计划基线_sqlplus.sql` 中增加一条带排序版本的执行计划对比，再决定是否放入包体。

#### 20.2.3 验收标准

- 同一批数据、相同参数、相同 `P_MAX_ROWS` 下，多次锁定顺序稳定。
- 执行计划不出现不可接受的全表排序成本。
- `P_MAX_ROWS=10` 时锁定的 `INTERFACE_ID` 顺序可预测。

### 20.3 方案三：继续改写付款计划主链路剩余 `NVL` 条件

#### 20.3.1 当前问题

最新包已把部分公司编码比较改为数字等值，但付款计划主链路仍有几处 `NVL` 谓词，可能影响索引选择和基数估算：

| 位置 | 当前写法 | 建议写法 |
|---|---|---|
| `FREEZE_PAY_SCHEDULE_DATA` | `CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)` | `(P_INVOICE_NUM IS NULL OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)` |
| `CREATE_PAY_SCHEDULE` | `AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)` | `(CPS.VENDOR_ID IS NULL OR AIA.VENDOR_ID = CPS.VENDOR_ID)` |
| `CREATE_PAY_SCHEDULE` | `HOU.ORGANIZATION_ID = NVL(P_ORG_ID, HOU.ORGANIZATION_ID)` | `(P_ORG_ID IS NULL OR HOU.ORGANIZATION_ID = P_ORG_ID)` |
| `UPDATE_PAY_SCHEDULE` | `AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)` | `(CPS.VENDOR_ID IS NULL OR AIA.VENDOR_ID = CPS.VENDOR_ID)` |
| `UPDATE_PAY_SCHEDULE2` | `HOU.ORGANIZATION_ID = NVL(P_ORG_ID, HOU.ORGANIZATION_ID)` | `(P_ORG_ID IS NULL OR HOU.ORGANIZATION_ID = P_ORG_ID)` |

#### 20.3.2 推荐落地方式

只改付款计划主链路，暂不改 `FND_CONCURRENT_REQUESTS` 防重查询。原因是 FND 请求表数据量和访问模式由 EBS 控制，改动收益低、回归成本高。

#### 20.3.3 验收标准

- 四入口回归脚本通过。
- `sql/precheck/CUX_PROCESS_DOC_HEC_PCK_执行计划基线_sqlplus.sql` 对比改写前后逻辑读不退化。
- 单张发票、按公司、按用户三类参数组合均能命中预期数据。

### 20.4 方案四：上线前阻断检查补齐“对象缺失”显式阻断

#### 20.4.1 当前问题

上线前阻断脚本已经能检查对象状态、结构化列、陈旧锁、负数付款计划和批混源。但对象状态查询如果对象完全不存在，展示区可能没有返回行；虽然后续引用视图时可能报错退出，但报错信息不如显式阻断清晰。

#### 20.4.2 推荐落地方式

增加 required object 列表，对缺失对象直接计入阻断：

```sql
SELECT R.OBJECT_NAME,
       CASE WHEN O.OBJECT_NAME IS NULL THEN 'BLOCK' ELSE O.STATUS END CHECK_RESULT
  FROM (SELECT 'CUX_PROCESS_DOC_HEC_PCK' OBJECT_NAME FROM DUAL UNION ALL
        SELECT 'CUX_PROCESS_DOC_HEC_UTIL_PKG' FROM DUAL UNION ALL
        SELECT 'CUX_AP_PAY_SCHED_BAK' FROM DUAL UNION ALL
        SELECT 'CUX_AP_PAY_SCHED_BAK_S' FROM DUAL UNION ALL
        SELECT 'CUX_HEC_DOC_PROCESS_MON_V' FROM DUAL UNION ALL
        SELECT 'CUX_HEC_PAY_SCHED_RISK_V' FROM DUAL UNION ALL
        SELECT 'CUX_HEC_PROCESS_ALERT_V' FROM DUAL) R,
       ALL_OBJECTS O
 WHERE O.OWNER(+) = 'APPS'
   AND O.OBJECT_NAME(+) = R.OBJECT_NAME;
```

阻断汇总也使用同一 required list 计算缺失对象数量。

#### 20.4.3 验收标准

- 缺失任一必需包、表、序列、视图时，`P_FAIL_ON_BLOCKER=Y` 明确失败。
- 输出中能看到具体缺失对象名。

### 20.5 方案五：快照表增加保留期清理脚本

#### 20.5.1 当前问题

结构化快照和 INSERT 后置快照落地后，`CUX_AP_PAY_SCHED_BAK` 会随着付款计划处理持续增长。当前已有回滚查询脚本，但没有保留期和清理策略。

#### 20.5.2 推荐落地方式

新增 `sql/postcheck/CUX_PROCESS_DOC_HEC_PCK_快照归档清理预览_sqlplus.sql`，默认只预览，不删除：

```sql
DEFINE P_KEEP_DAYS = '180'
DEFINE P_EXECUTE_DELETE = 'N'

SELECT COUNT(1) DELETE_CANDIDATE_COUNT,
       MIN(BACKUP_DATE) MIN_BACKUP_DATE,
       MAX(BACKUP_DATE) MAX_BACKUP_DATE
  FROM CUX_AP_PAY_SCHED_BAK
 WHERE BACKUP_DATE < SYSDATE - TO_NUMBER('&&P_KEEP_DAYS');
```

如确需清理，必须显式设置：

```plsql
IF UPPER('&&P_EXECUTE_DELETE') = 'Y' THEN
   DELETE FROM CUX_AP_PAY_SCHED_BAK
    WHERE BACKUP_DATE < SYSDATE - TO_NUMBER('&&P_KEEP_DAYS');
   COMMIT;
END IF;
```

#### 20.5.3 验收标准

- 默认执行只预览，不删除。
- 显式 `P_EXECUTE_DELETE=Y` 才清理。
- 清理前保留最近 180 天或业务指定周期数据。

### 20.6 方案六：工具层拆包文档和包头说明同步

#### 20.6.1 当前问题

`CUX_PROCESS_DOC_HEC_UTIL_PKG.pck` 包头仍写着“暂不替换主业务包调用”，但当前主包已将 `LOG_MSG`、`OUT_MSG`、`BUILD_ERROR_CONTEXT`、`ASSERT_HEC_STATUS`、`COMMIT_STATUS`、`GET_ORG_ID`、安全排序调用委托给工具包。实际状态与注释不一致。

#### 20.6.2 推荐落地方式

只改注释和文档，不改业务逻辑：

- 工具包包头改为“工具层拆包第一阶段已落地，主包保留兼容代理并委托工具包”。
- `doc/CUX_PROCESS_DOC_HEC_PCK_工具层拆包落地方案.md` 增加“当前已完成项/未完成项”。
- 验证脚本 `verify_cux_process_doc_hec_split_sqlplus.sql` 继续作为拆包一致性检查。

#### 20.6.3 验收标准

- 注释不再误导后续维护人员。
- 文档明确：当前不是“只新增工具包”，而是“工具包已被主包代理调用”。

## 21. 五次复核后优先级建议

| 优先级 | 优化项 | 原因 |
|---|---|---|
| P1 | 公开受控陈旧锁释放入口或修正预览脚本提示 | 当前脚本提示的调用方式会失败，属于运维可用性问题 |
| P1 | 上线前阻断检查补齐对象缺失判断 | 上线门禁需要明确指出缺哪个对象 |
| P2 | `P_MAX_ROWS` 锁定排序确定性 | 已有限量能力，但缺少稳定处理顺序 |
| P2 | 付款计划剩余 `NVL` 谓词改写 | 性能治理项，需配合执行计划基线验证 |
| P2 | 快照表保留期清理脚本 | 快照能力稳定后需要生命周期治理 |
| P3 | 工具层拆包注释/文档同步 | 不影响运行，但影响长期维护认知 |

结论：最新一次优化已经把上一轮绝大多数可落地项完成了，当前没有新的 P0 阻断类问题；建议下一步优先做“陈旧锁释放入口可调用性”和“上线前对象缺失阻断”，这两个收益明确、改动小、风险最低。
