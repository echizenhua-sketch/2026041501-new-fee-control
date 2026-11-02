# 《CUX_坏账计提生成收款单》详细技术设计文档

| 文档版本 | 创建日期 | 编写人 | 评审状态 | 适用项目 |
| :--- | :--- | :--- | :--- | :--- |
| **V2.0** | 2026-11-02 | echizen_hua | 按最终口径重写，待实施 | 新费控系统二期改造 / AR-GL 集成模块 |

> **V2.0 口径（最终）**
> 1. **不修改总账凭证生成的方法和流程**：`CUX_EMS_GL_IMPORT` 及其导入链路零改动。
> 2. **不依赖凭证**：收款单生成不等待、不校验 GL 凭证，不做任何凭证追溯。
> 3. **取数口径**：按 `CUX_HEC_GL_INTERFACE` 的 `ATTRIBUTE1`（单据类型）与 `ATTRIBUTE2`（客户编码）识别坏账单，用**独立包**生成 AR 收款单。
> 4. **接口表只读**：本方案不写 `CUX_HEC_GL_INTERFACE` 任何字段（含 `ATTRIBUTE3~8`），处理状态与结果写入独立控制表。
>
> 历史版本 V1.1~V1.4 的凭证门禁与追溯设计已作废，保留在 Git 历史中，不再作为实施依据。

---

## 1. 业务背景与范围

### 1.1 背景
业务部门在费控系统（汇联易/HEC）发起**单项坏账计提与核销**审批，审批通过后作为日记账推送至 `APPS.CUX_HEC_GL_INTERFACE`，由既有 GL 导入程序生成总账凭证。

AR 侧该客户的原发票仍挂账未核销，账龄与总账不符。需要按接口表信息**自动生成一张 AR 收款单**，挂在对应公司的「虚拟银行-应收总账中转」上，供财务后续核销。

### 1.2 范围

| 项 | 说明 |
| :--- | :--- |
| **本期做** | 按 `ATTRIBUTE1`/`ATTRIBUTE2` 生成 AR 收款单，写控制表状态 |
| **本期不做** | 凭证追溯与门禁、GL 导入改造、发票自动核销、AR 自动 Apply |
| **收款单后续状态** | 生成为 `UNAPP`（未核销），原发票仍挂账，由财务在 AR 界面核销 |

### 1.3 交付物

| 类别 | 文件 |
| :--- | :--- |
| 包体 | `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（V2.0） |
| 控制表 / 快照表 | `table/CUX_BAD_DEBT_REC_CTRL.sql`、`table/CUX_BAD_DEBT_REC_LINE.sql` |
| 查询视图 | `view/CUX_BAD_DEBT_REC_V.sql` |
| 注册脚本 | `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql` |
| 回滚脚本 | `sql/rollback/rollback_cux_bad_debt_rec_sqlplus.sql` |

---

## 2. 数据来源与字段口径

### 2.1 源表 `CUX_HEC_GL_INTERFACE`（只读）

| 字段 | 用途 | 说明 |
| :--- | :--- | :--- |
| `ATTRIBUTE1` | **单据类型过滤** | 目标值 `单项坏账计提、核销`；比较时先 `TRIM` |
| `ATTRIBUTE2` | **客户编码** | 对应 `HZ_CUST_ACCOUNTS.ACCOUNT_NUMBER` |
| `SOURCE_REFERENCE` | 费控单号 → 收款单号 | 目标列 `AR_CASH_RECEIPTS_ALL.RECEIPT_NUMBER` 为 `VARCHAR2(30)`，超长或为空直接阻断 |
| `OU_CODE` | 公司简码 → `ORG_ID` | 对应 `HR_OPERATING_UNITS.SHORT_CODE` |
| `CURRENCY_CODE` | 收款币种 | 单据内必须唯一 |
| `ACCOUNTING_DATE` | 收款日期 + GL 日期 | 单据内必须唯一 |
| `ENTERED_DR` | 收款金额来源 | 仅取正借方行，`SUM(ENTERED_DR)` |
| `ENTERED_CR` | 借贷平衡校验 | 不参与金额，但必须参与平衡校验 |
| `DESCRIPTION` | 收款单备注 | 可空 |

**实测基线（UAT）**：`YT261100001` 共 2 行，`OU_CODE=100`、`CNY`、`2026-11`、`ACCOUNTING_DATE=2026-11-02`、借方 111 / 贷方 111、`ATTRIBUTE1='单项坏账计提、核销'`、`ATTRIBUTE2='000015'`、`PROCESS_STATUS='NEW'`。

> ⚠️ **上线前置**：PROD 当前 17 行 `ATTRIBUTE1`/`ATTRIBUTE2` 全为 `NULL`。新口径完全依赖这两个字段，PROD 上线前必须确认 HEC 会落值。

### 2.2 单据粒度

- 单据键：`(OU_CODE, SOURCE_REFERENCE)`，两者均不可为空。
- 同一单据内：`CURRENCY_CODE`、`ACCOUNTING_DATE`、`PERIOD_NAME`、`ATTRIBUTE2`（客户）必须各自唯一；出现多值即阻断，禁止用 `MAX()` 掩盖冲突。

---

## 3. 业务规则

### 3.1 收款单号与防重
- 收款单号 = `SOURCE_REFERENCE`；长度 > 30 字节或为空 → 阻断，不截断、不改号。
- `AR_CASH_RECEIPTS_ALL` 无 `(RECEIPT_NUMBER, ORG_ID)` 唯一约束（PROD 实测存在 3854 组重复单号、44 张 `YT%` 单，其中 16 张已反冲），因此防重必须应用层实现：
  1. 用聚合查询取 `COUNT(*)`、`COUNT(CASE WHEN REVERSAL_DATE IS NULL THEN 1 END)`、`MAX(CASE WHEN REVERSAL_DATE IS NULL THEN CASH_RECEIPT_ID END)`，避免 `TOO_MANY_ROWS`；
  2. 存在**未反冲**同号单 → 关联既有 ID，状态置 `S`，不重复创建；
  3. 仅存在**已反冲**同号单 → 记录告警并继续创建（否则坏账无法闭环）。

### 3.2 收款方法与银行账户
- 收款方法规范名：`[OU_CODE]_虚拟_应收总账中转`；实测存在 `120_虚拟应收总账中转`、`192_虚拟_应收总账中转2`、`188_虚拟_应收总账对冲` 等变体，精确匹配失败后按 `[OU_CODE]_虚拟%应收总账中转%` 兜底并记日志。
- `AR_RECEIPT_METHODS` 为全局表，**无 `ORG_ID`**；组织落在 `AR_RECEIPT_METHOD_ACCOUNTS_ALL.ORG_ID`。
- 银行账户定位必须确定性排序（同一方法可能挂多个同币种账户）：
  1. 关联 `AR_RECEIPT_METHOD_ACCOUNTS_ALL` → `CE_BANK_ACCT_USES_ALL` → `CE_BANK_ACCOUNTS`，币种取 `CE_BANK_ACCOUNTS.CURRENCY_CODE`；
  2. 过滤 `ARMA.ORG_ID` 与 `ARMA` / `CBAU` / `CBA` 有效期（`CE_BANK_ACCT_USES_ALL` 只有 `END_DATE`，无 `START_DATE`）；
  3. 排序：账户名含「应收总账中转」优先 → `PRIMARY_FLAG='Y'` 优先 → `BANK_ACCT_USE_ID DESC`。

### 3.3 客户与收单地点
- 客户编码取 `ATTRIBUTE2`；校验 `HZ_CUST_ACCOUNTS.STATUS='A'` 且账户唯一。
- 地点：当前 `ORG_ID` 下的 `BILL_TO`，有效且主地点优先，否则按 `SITE_USE_ID DESC` 取有效地点；无有效地点即阻断。

### 3.4 金额
- `收款金额 = SUM(ENTERED_DR)`（仅正借方行），必须 `> 0`；`≤ 0` 视为红字冲回，阻断并提示改走 AR 贷项凭单或反冲原收款单。
- **借贷平衡门禁**：`|SUM(ENTERED_DR) - SUM(ENTERED_CR)| < 0.005`，不平衡阻断（可拦截 HEC 丢行导致的残缺单据）。

### 3.5 日期与期间
- 收款日期与 GL 日期均取 `ACCOUNTING_DATE`。
- 调用 API 前校验该账套 **GL 与 AR 期间均为打开（`O`）**，排除调整期（`ADJUSTMENT_PERIOD_FLAG='N'`）。
  - UAT 实测 2026-11：`AR=N`（未打开）、`SQLGL=F`；PROD 同期亦为 `AR=N`。期间未打开时单据置 `E` 并给出可读原因，期间打开后重跑即可。

---

## 4. 处理流程

```text
并发请求 CUX:坏账计提生成收款单
  1. 按 ATTRIBUTE1（TRIM 后相等）+ 可选 OU/期间/日期/单号 选候选，按 (OU_CODE, SOURCE_REFERENCE) 聚合
  2. 逐单：写/锁控制行 → 校验 → 幂等与反冲 → 客户地点 → 收款方法/账户 → GL/AR 期间
  3. 调用 AR_RECEIPT_API_PUB.CREATE_CASH（P_COMMIT => FND_API.G_FALSE）
  4. 成功：控制行置 S + CASH_RECEIPT_ID，同一事务提交
     失败：回滚单据事务，控制行置 E + 原因，提交，不影响其他单据
```

### 4.1 事务与并发
- 控制表 `(OU_CODE, SOURCE_REFERENCE)` 为主键，作为单据级锁与状态载体。
- 逐单 `SELECT ... FOR UPDATE NOWAIT` 锁控制行；锁忙即跳过并计数，不按时间抢占。
- 单张单据失败仅回滚自身（`SAVEPOINT`），不影响批次。
- 状态机：`N`（待处理）→ `S`（成功）/ `E`（失败）；`S` 不再回退；`E` 可重跑。

### 4.2 接口表只读
本方案对 `CUX_HEC_GL_INTERFACE` **只做 SELECT**，不回写任何字段。上游 HEC 报文可能占用 `ATTRIBUTE3~8`，本方案不依赖也不修改。

---

## 5. 并发程序与参数

### 5.1 定义

| 对象项 | 定义值 |
| :--- | :--- |
| 可执行名称 | `CUX_BAD_DEBT_TO_REC` |
| 执行方法 | `PL/SQL 存储过程` |
| 执行文件名 | `CUX_BAD_DEBT_TO_REC_PKG.MAIN` |
| 并发程序名称 | `CUX:坏账计提生成收款单` |
| 并发程序短名 | `CUX_BAD_DEBT_TO_RECEIPT` |
| 所属应用 | `CUX`（`APPLICATION_ID=20003`） |
| 请求组 | `Receivables All`（`REQUEST_GROUP_ID=97`，`APPLICATION_ID=222`） |
| 互斥方式 | 控制行 `FOR UPDATE NOWAIT`；`RUN_ALONE_FLAG='N'` |

### 5.2 形参

| 序号 | 参数名 | 必填 | 值集 | 说明 |
| :---: | :--- | :---: | :--- | :--- |
| 10 | `P_OU_CODE` | 否 | `CUX_OPERATING_UNITS`（1020942） | 公司简码，空=全部；类型 `VARCHAR2` |
| 20 | `P_PERIOD_NAME` | 否 | `CUX_GL_PERIOD_NAME`（1014418） | 会计期间 YYYY-MM |
| 30 | `P_DATE_FROM` | 否 | `CUX_STANDARD_DATE`（1014487） | 会计日期起，兼容 `YYYY-MM-DD` 与 `YYYY/MM/DD HH24:MI:SS` |
| 40 | `P_DATE_TO` | 否 | `CUX_STANDARD_DATE`（1014487） | 会计日期止 |
| 50 | `P_SOURCE_REFERENCE` | 否 | 无 | 指定单号单笔重跑 |

---

## 6. 控制表与视图

| 对象 | 结构要点 |
| :--- | :--- |
| `CUX_BAD_DEBT_REC_CTRL` | 主键 `(OU_CODE, SOURCE_REFERENCE)`；`PROCESS_STATUS` 限 `N/S/E`；`ORG_ID`、`CASH_RECEIPT_ID`、`RECEIPT_NUMBER`、`PROCESS_MESSAGE`、`REQUEST_ID` |
| `CUX_BAD_DEBT_REC_LINE` | 主键 `INTERFACE_ID`；成功单据的源行快照（类型/客户/币种/日期/期间/科目/借贷金额/摘要/GL 导入状态），用于重跑时逐行比对 |
| `CUX_BAD_DEBT_REC_V` | 对外查询视图：单据键、状态中文描述、客户、金额合计、收款单 ID、消息、时间 |

---

## 7. 异常处置矩阵

| 场景 | 处理 |
| :--- | :--- |
| `ATTRIBUTE1` 不匹配 / `ATTRIBUTE2` 为空 | 不进入候选；`ATTRIBUTE2` 为空时若已被选入则置 `E` |
| 同单多客户 / 多币种 / 多会计日期 / 多期间 | 阻断置 `E`，记录冲突字段与值，禁止 `MAX()` 掩盖 |
| 借方合计 ≤ 0（红字冲回） | 阻断置 `E`，提示改走 AR 贷项凭单或反冲原收款单 |
| 借贷不平衡 | 阻断置 `E`，记录借贷差额 |
| 客户不存在 / 非有效 / 无有效 BILL_TO | 阻断置 `E`，记录具体原因 |
| 收款方法缺失 / 多候选 | 阻断置 `E`，提示主数据治理 |
| 银行账户缺失 / 多候选无法唯一 | 阻断置 `E`，记录命中的候选 |
| GL 或 AR 期间未打开 | 阻断置 `E`，提示打开期间后重跑 |
| 单号为空或超 30 字节 | 阻断置 `E`，不截断不改号 |
| 同号已有未反冲收款单 | 关联既有 ID，置 `S`，不重复创建 |
| 同号仅存在已反冲收款单 | 记录告警并新建 |
| API 失败 | 回滚单据事务，置 `E`，记录 `FND_MSG_PUB` 完整消息栈 |
| 锁忙 | 跳过并计数，下次重试 |

---

## 8. 部署与验收

### 8.1 部署顺序
1. 建控制表与快照表 → 建视图。
2. 编译 `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（SQLPlus 前设 `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8`）。
3. 执行 `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql` 注册并发程序与 5 个形参。
4. 回读 `ALL_OBJECTS` / `ALL_ERRORS` 与并发程序参数、请求组配置。

### 8.2 验收矩阵

| 编号 | 场景 | 预期 |
| :--- | :--- | :--- |
| T01 | UAT `YT261100001`，AR 期间已打开 | 生成收款单 `YT261100001`，金额 111，客户 `000015`，控制行 `S` |
| T02 | 期间未打开时执行 | 控制行 `E`，原因含「AR 期间 … 未打开」 |
| T03 | 对已成功单据重跑 | 命中幂等，置 `S` 并记录既有 `CASH_RECEIPT_ID`，不新增收款单 |
| T04 | 手工反冲后重跑 | 记录告警并新建收款单 |
| T05 | 借贷不平衡 | 置 `E`，记录借贷差额 |
| T06 | 借方合计 ≤ 0 | 置 `E`，提示贷项凭单/反冲 |
| T07 | 同单多客户 | 置 `E`，提示客户冲突 |
| T08 | 无有效 BILL_TO | 置 `E`，提示收单地点缺失 |
| T09 | 两请求并发 | 控制行锁保证同单只被一个请求处理，另一个跳过 |
| T10 | 接口表 `ATTRIBUTE3~8` 有值 | 保持原样，本方案不读不写 |

### 8.3 上线前置
1. PROD `ATTRIBUTE1`/`ATTRIBUTE2` 必须有值（当前全 NULL）。
2. 各公司收款方法与唯一银行账户、目标中转科目由主数据负责人确认。
3. UAT 需先打开 2026-11 的 AR 期间（当前 `N`）。

---

## 9. 历史版本说明

| 版本 | 结论 |
| :--- | :--- |
| V1.1 | 接口表驱动 + 回写 `ATTRIBUTE3~8`；字段可能被上游占用，已废弃 |
| V1.2~V1.4 | 凭证门禁 + `PROCESS_GROUP_ID`/`REFERENCE` 追溯；需求变更为「不改 GL 导入、不依赖凭证」后整体作废 |
| **V2.0** | 按 `ATTRIBUTE1`/`ATTRIBUTE2` 独立生成收款单，接口表只读 |
