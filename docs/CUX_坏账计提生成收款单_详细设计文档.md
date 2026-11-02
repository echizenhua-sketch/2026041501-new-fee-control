# 《CUX_坏账计提生成收款单》详细技术设计文档

| 文档版本 | 创建日期 | 编写人 | 评审状态 | 适用项目 |
| :--- | :--- | :--- | :--- | :--- |
| **V1.1** | 2026-11-02 | echizen_hua | 已按 EBS PROD 实测取证修订（详见 §9 附录） | 新费控系统二期改造 / AR-GL 集成模块 |

---

## 1. 业务背景与系统目标

### 1.1 业务背景
在集团企业财务业务流程中，针对长期无法收回的客户应收账款，业务部门在费控系统（汇联易/HEC）中发起**单项坏账计提与核销**审批流程。
审批通过后，费控系统将该笔单据作为总账日记账凭证推送至 ERP 系统的总账日记账接口表 `APPS.CUX_HEC_GL_INTERFACE`。

- **总账凭证流向**：通过日记账导入程序生成总账分录（借：信用减值损失/坏账准备或应收总账中转，贷：应收账款相关科目）。
- **应收模块（AR）现状与脱节**：
  若仅在总账（GL）形成日记账分录，应收子模块（AR）中该客户的原发票（Transaction/Debit Memo）依然保持挂账未核销（Open）状态，导致 AR 账龄分析表与总账科目余额不符、客户明细账无法闭环核销。
- **业务改进目标**：
  根据费控推送至 `CUX_HEC_GL_INTERFACE` 的单据信息，自动在应收模块（AR）生成一张对应的收款单（Cash Receipt），借方挂在对应公司的「虚拟银行-应收总账中转科目」，后续即可在 AR 模块直接核销客户原发票，达成总账与应收子账的账实相符与业务闭环。

### 1.2 目标与交付物
1. 新增后台并发请求：**《CUX_坏账计提生成收款单》**（程序短名：`CUX_BAD_DEBT_TO_RECEIPT`）。
2. 新建处理 PL/SQL 包：**`APPS.CUX_BAD_DEBT_TO_REC_PKG`**。
3. 接口表状态扩展与全生命周期日志追踪：在 `CUX_HEC_GL_INTERFACE` 预留扩展字段记录生成状态、生成的收款单 ID、收款单号及失败原因。

---

## 2. 接口表结构与数据画像

### 2.1 源表 `CUX_HEC_GL_INTERFACE` 核心字段分析
截图中业务样例：费控单号为 `YT261100001`，同步产生 2 行分录（借方与贷方各 1 行）。

| 字段名 | 字段含义 | 字段类型 | 截图中样例值 | 字段说明与映射用途 |
| :--- | :--- | :--- | :--- | :--- |
| `INTERFACE_ID` | 接口表主键 | `NUMBER` | 18142, 18143 | 唯一物理标识 |
| `SOURCE_REFERENCE` | 费控单据号 | `VARCHAR2(100)` | `YT261100001` | **对应生成 AR 收款单号（RECEIPT_NUMBER）** |
| `ATTRIBUTE1` | 费控单据类型 | `VARCHAR2(240)` | `单项坏账计提、核销` | **单据类型过滤标识**（识别坏账核销单） |
| `ATTRIBUTE2` | 客户编码 | `VARCHAR2(240)` | `000015` | **对应 AR 客户编码（CUSTOMER_NUMBER）** |
| `OU_CODE` | 机构核算简码 | `NUMBER` | `100` | 对应 `HR_OPERATING_UNITS.SHORT_CODE`，确定账套与 ORG_ID |
| `CURRENCY_CODE` | 币种代码 | `VARCHAR2(15)` | `CNY` | **对应 AR 收款币种（CURRENCY_CODE）** |
| `ACCOUNTING_DATE` | 会计结算日期 | `DATE` | `2026-11-02` | **对应 AR 收款单日期与 GL 日期（RECEIPT_DATE / GL_DATE）** |
| `PERIOD_NAME` | 会计期间 | `VARCHAR2(15)` | `2026-11` | 会计期间，用于并发请求筛选与期间校验 |
| `ENTERED_DR` | 原币借方金额 | `NUMBER` | `111` | **对应 AR 收款单金额（AMOUNT）**（单据借方合计） |
| `ENTERED_CR` | 原币贷方金额 | `NUMBER` | 空（第2行为111）| 贷方金额（收款单生成时忽略贷方行） |
| `CONCATENATED_SEGMENTS` | 账户组合 | `VARCHAR2(255)` | `100.10062101.124101...` | 总账科目组合 |
| `DESCRIPTION` | 行摘要说明 | `VARCHAR2(240)` | - | 对应 AR 收款单备注说明（COMMENTS） |
| `PROCESS_STATUS` | 日记账导入状态 | `VARCHAR2(30)` | `NEW` | 接口表原本日记账处理状态，保持独立不干扰 |

### 2.2 接口表扩展字段（回写与防重定义）
为确保并发处理安全、支持单据追踪并避免重复生成，在 `CUX_HEC_GL_INTERFACE` 表上规范使用未占用的弹性域字段：

| 字段名 | 规划用途 | 允许取值 | 说明 |
| :--- | :--- | :--- | :--- |
| `ATTRIBUTE3` | 收款单生成状态 | `N` / `P` / `S` / `E` | `N`=未处理；`P`=处理中（认领，超过 2 小时可被重认领）；`S`=生成成功；`E`=生成失败（可重跑） |
| `ATTRIBUTE4` | AR 收款单 ID | `VARCHAR2(240)` | 成功生成后记录 `AR_CASH_RECEIPTS_ALL.CASH_RECEIPT_ID` |
| `ATTRIBUTE5` | AR 收款单编号 | `VARCHAR2(240)` | 记录实际生成的收款单号（默认等于 `SOURCE_REFERENCE`） |
| `ATTRIBUTE6` | 处理结果信息 | `VARCHAR2(240)` | 记录生成成功提示或具体错误阻断原因（截断至240字节） |
| `ATTRIBUTE7` | 收款单处理时间 | `VARCHAR2(240)` | 格式 `YYYY-MM-DD HH24:MI:SS` |
| `ATTRIBUTE8` | 并发请求 ID | `VARCHAR2(240)` | 记录当前执行的 `FND_GLOBAL.CONC_REQUEST_ID` |

---

## 3. 收款单生成业务规则与取数口径

### 3.1 规则一：收款单号（RECEIPT_NUMBER）
- **口径**：直接使用费控单号 `SOURCE_REFERENCE`（如 `YT261100001`）。
- **唯一性事实（PROD 实测）**：`AR_CASH_RECEIPTS_ALL` 只有 `CASH_RECEIPT_ID` 上的唯一索引，**不存在 (RECEIPT_NUMBER, ORG_ID) 唯一约束**；PROD 现有 3854 组重复单号，且已有 44 张 `YT%` 收款单（其中 16 张已反冲），`YT260900024` 与接口表 OU109 的坏账单号相同。因此"同 ORG 下单号全局唯一"不成立，不能作为防重依据，必须应用层兜底。
- **防重与反冲判定（已实现于 `CUX_BAD_DEBT_TO_REC_PKG.PROCESS_DOC`）**：
  1. 用聚合查询而非 `SELECT ... INTO`，避免历史重复单号触发 `TOO_MANY_ROWS`：`COUNT(*)`、`COUNT(CASE WHEN REVERSAL_DATE IS NULL THEN 1 END)`、`MAX(CASE WHEN REVERSAL_DATE IS NULL THEN CASH_RECEIPT_ID END)`。
  2. 存在**未反冲**同号收款单 → 回写 `ATTRIBUTE3='S'`、`ATTRIBUTE4=该收款单 ID`，跳过创建。
  3. 仅存在**已反冲**收款单（`REVERSAL_DATE IS NOT NULL`）→ 记告警日志后**继续创建新收款单**，否则坏账永远无法闭环。
- **并发兜底**：`ATTRIBUTE3='P'` 认领 + 并发程序 `RUN_ALONE_FLAG='Y'` 双保险，详见 §4.2。

### 3.2 规则二：收款方法与虚拟银行账户定位
- **收款方法名规范**：`[XXX]_虚拟_应收总账中转`，其中 `[XXX]` 为各账套公司简码（对应 `OU_CODE` / `SHORT_CODE`）。
- **命名变体事实（PROD 实测）**：存在 `120_虚拟应收总账中转`（少一个下划线）、`192_虚拟_应收总账中转2`、`188_虚拟_应收总账对冲` 等不符合规范的命名，硬拼字符串会对部分账套失效。
- **定位逻辑（已实现于 `GET_RECEIPT_METHOD_ID` / `GET_REMIT_BANK_ACCT_ID`）**：
  1. 由 `HR_OPERATING_UNITS.SHORT_CODE = P_OU_CODE` 取 `ORGANIZATION_ID`，带 `NVL(DATE_TO, SYSDATE+1) > SYSDATE` 有效期过滤，兼容历史失效记录。
  2. 先按规范名精确匹配 `AR_RECEIPT_METHODS.NAME`（该表为**全局表，无 ORG_ID 列**），并校验 `START_DATE` / `END_DATE` 有效期。
  3. 精确匹配失败时按 `P_OU_CODE || '_虚拟%应收总账中转%'` 兜底，并写日志提示主数据命名待治理。
  4. 银行账户定位必须**确定性排序**，禁止直接 `ROWNUM = 1`：
     - 关联链：`AR_RECEIPT_METHOD_ACCOUNTS_ALL.REMIT_BANK_ACCT_USE_ID` → `CE_BANK_ACCT_USES_ALL` → `CE_BANK_ACCOUNTS`，币种取 `CE_BANK_ACCOUNTS.CURRENCY_CODE`（`ARMA` 无币种列）；
     - 过滤 `ARMA.ORG_ID` 与 `ARMA` / `CBAU` / `CBA` 的 `START_DATE`、`END_DATE` 有效期；
     - 排序：账户名含"应收总账中转"优先 → `ARMA.PRIMARY_FLAG='Y'` 优先 → `BANK_ACCT_USE_ID DESC`。
- **实测风险**：`123_虚拟_应收总账中转`、`137_虚拟_应收总账中转` 各挂 2 个 CNY 账户（其中一个为"应付总账中转"），不排序会挂错科目；而 `100_虚拟_应收总账中转` 的 CNY 账户 `PRIMARY_FLAG='N'`，因此**不能单独用 PRIMARY_FLAG 过滤**。

### 3.3 规则三：客户编码与收单地点（BILL_TO）三级定位策略
- **客户编码**：取总账接口表 `ATTRIBUTE2`（如 `000015`）。
- **客户有效性**：校验 `HZ_CUST_ACCOUNTS.STATUS = 'A'`。
- **收单地点（`SITE_USE_ID`）精确定位策略**：
  为防止多地点客户随机匹配导致入账异常，遵循成熟的三级优选排序：
  1. **优先级 1**：有效状态（`STATUS = 'A'`）且为主地点（`PRIMARY_FLAG = 'Y'`）的 `BILL_TO` 地点；
  2. **优先级 2**：有效状态（`STATUS = 'A'`）的任意 `BILL_TO` 地点（按 `SITE_USE_ID DESC` 取最新）；
  3. **优先级 3**：无任何有效 `BILL_TO` 地点时，触发阻断错误（fail-closed），记录详细可读原因，不产生脏数据。

### 3.4 规则四：收款金额口径（借方金额合计）
- **口径**：取接口表对应单据的借方金额 `ENTERED_DR`。
- **聚合计算**：
  一张费控单据可能包含借贷双方甚至多条分录。在抽取时，按 `SOURCE_REFERENCE` 进行分组：
  $$\text{RECEIPT\_AMOUNT} = \sum \text{ENTERED\_DR} \quad (\text{WHERE } \text{ENTERED\_DR} > 0)$$
  - 校验金额必须满足：$\text{RECEIPT\_AMOUNT} > 0$。
  - 若借方金额合计为 0 或负数，则拦截报错，不调用 API。

### 3.5 规则五：收款日期与 GL 日期
- **收款日期（RECEIPT_DATE）**：取接口表 `ACCOUNTING_DATE`。
- **GL 会计日期（GL_DATE）**：取接口表 `ACCOUNTING_DATE`。
- **期间状态校验（已实现于 `CHECK_PERIOD`）**：
  调用 API 前分别校验 `GL_PERIOD_STATUSES` 中 **GL（`FND_APPLICATION.APPLICATION_SHORT_NAME='SQLGL'`）** 与 **AR（`='AR'`）** 的期间状态必须为 `O`（打开），并排除调整期（`ADJUSTMENT_PERIOD_FLAG='N'`，否则 12 月会同时命中正常期与 `2026-13` 调整期而报 `TOO_MANY_ROWS`）。
- **实测现状**：UAT 2026-11 `AR=N`（未打开）、`SQLGL=F`（未来可录入）；PROD 同期亦为 `AR=N`。因此该测试单在期间打开前会以「AR 期间 2026-11 状态为 未打开」被拦截并回写 `ATTRIBUTE3='E'`，期间打开后直接重跑即可。

---

## 4. 系统技术架构与处理流转设计

### 4.1 数据流转时序图

```text
[费控系统 (HEC)] 
       │ 坏账单据审核通过
       ▼ 
[接口表: CUX_HEC_GL_INTERFACE] (ATTRIBUTE1='单项坏账计提、核销', ATTRIBUTE2=客户编码, ENTERED_DR=金额)
       │
       │ 定时调度 / 手工提交并发请求
       ▼
[并发请求: CUX_坏账计提生成收款单 (CUX_BAD_DEBT_TO_REC_PKG.MAIN)]
       │
       ├─ 1. 初始化多组织与用户上下文 (MO_GLOBAL.SET_POLICY_CONTEXT)
       ├─ 2. 扫描待处理单据游标 (按 SOURCE_REFERENCE 分组聚合借方金额)
       │     │
       │     ▼ [单据级独立事务循环 (SAVEPOINT / ROW COMMIT)]
       ├─ 3. 基础主数据校验 (OU映射 / 收款方法 / 银行账户 / 期间状态)
       ├─ 4. 客户及 BILL_TO 收单地点解析 (三级兜底策略)
       ├─ 5. 强幂等防重检查 (AR_CASH_RECEIPTS_ALL 实物校验)
       ├─ 6. 调用标准 API: AR_RECEIPT_API_PUB.CREATE_CASH
       │     ├─ 成功: 回写接口表 (ATTRIBUTE3='S', 记录 CR_ID), COMMIT
       │     └─ 失败: 回滚单据 (ROLLBACK TO SP), 回写错误 (ATTRIBUTE3='E'), COMMIT
       │
       ▼
[生成标准收款单: AR_CASH_RECEIPTS_ALL] ──► [财务人员在 AR 界面核销应收发票]
```

### 4.2 独立事务与单据级异常隔离机制
为保障大批量单据处理的稳定性：
1. **行级隔离**：单笔单据的处理采用 `SAVEPOINT SP_DOC`。单张单据失败仅回滚该单据自身，绝不阻断后续其他正常单据的处理。
2. **状态原子回写**：处理成功或失败均立即回写接口表 `ATTRIBUTE3` ~ `ATTRIBUTE8` 并执行 `COMMIT`，避免长事务导致锁表。
3. **返回码汇总**：
   - 全部成功：并发请求返回 `NORMAL` (`RETCODE = 0`)；
   - 存在部分业务数据阻断失败：并发请求返回 `WARNING` (`RETCODE = 1`)，并在日志中列明各失败单据的具体原因；
   - 发生致命未捕获环境异常：并发请求返回 `ERROR` (`RETCODE = 2`)。

---

## 5. 并发程序与参数定义规范

### 5.1 可执行与并发程序定义

| 对象项 | 定义值 |
| :--- | :--- |
| **可执行名称 (Executable Name)** | `CUX_BAD_DEBT_TO_REC` |
| **可执行代码 (Short Name)** | `CUXBADDEBTREC` |
| **执行方法 (Execution Method)** | `PL/SQL 存储过程 (PL/SQL Stored Procedure)` |
| **执行文件名 (Execution File Name)** | `APPS.CUX_BAD_DEBT_TO_REC_PKG.MAIN` |
| **并发程序名称 (Concurrent Program Name)** | `CUX:坏账计提生成收款单` |
| **并发程序短名 (Program Short Name)** | `CUX_BAD_DEBT_TO_RECEIPT` |
| **所属应用 (Application)** | `CUX (汉得客户化应用)` |
| **挂载请求组 (Request Group)** | `All Reports` / `应收系统请求组` / `CUX_ALL` |

### 5.2 请求形参列表

| 参数序号 | 参数名 | 提示文本 | 必填 | 默认值 | 值集名称 / 格式 | 说明 |
| :---: | :--- | :--- | :---: | :---: | :--- | :--- |
| 10 | `P_OU_CODE` | 公司代码 | 否 | 空 | `CUX_OPERATING_UNITS`（ID 1020942，返回 `SHORT_CODE`） | 对应 `OU_CODE`，为空时全量处理；形参类型 **VARCHAR2** |
| 20 | `P_PERIOD_NAME` | 会计期间 | 否 | 空 | `CUX_GL_PERIOD_NAME`（ID 1014418，返回 `PERIOD_NAME` YYYY-MM） | 限定单据期间 |
| 30 | `P_DATE_FROM` | GL 日期从 | 否 | 空 | `CUX_STANDARD_DATE`（ID 1014487） | 会计日期起，代码内兼容 `YYYY-MM-DD` 与 `YYYY/MM/DD HH24:MI:SS` |
| 40 | `P_DATE_TO` | GL 日期至 | 否 | 空 | `CUX_STANDARD_DATE`（ID 1014487） | 会计日期止 |
| 50 | `P_SOURCE_REFERENCE` | 费控单据号 | 否 | 空 | 无值集（自由文本 100 字符） | 指定单号单笔重跑/调试 |

> ⚠️ **值集修订说明**：V1.0 使用的 `CUX_OU_SHORT_CODE` 与 `FND_DATE_PERIOD` 在 PROD 与 UAT 的 `FND_FLEX_VALUE_SETS` 中**均不存在**，注册并发程序会直接失败，已替换为上表实测存在的值集。

---

## 6. 核心 PL/SQL 规范与伪代码实现

遵循项目 `AGENTS.md` 规范：SQL 大写、内部功能注释覆盖率 ≥ 50%、关键日志走 `CUX_COMMON_UTL.LOG_MSG`。

> 📌 **V1.1 变更**：本节原伪代码已按 §9 附录的实测结论全面修订并落盘为真实包体 `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（Spec + Body），实现以该文件为准；下方保留结构说明，不再作为编码依据。

### 6.1 实现结构（V1.1）

真实实现见 `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（Package Spec + Body），共 11 个方法：

| 顺序 | 方法 | 类型 | 职责 |
| :--: | :--- | :--- | :--- |
| 1 | `MAIN` | PUBLIC | 并发入口：参数解析 → 结果集化取数 → 逐单认领/处理/回写 → 汇总 |
| 2 | `PROCESS_DOC` | PRIVATE | 单张单据全流程：一致性 → 期间 → 幂等/反冲 → 客户地点 → 方法/账户 → API |
| 3 | `CLAIM_DOC` | PRIVATE | 认领（置 `ATTRIBUTE3='P'`），返回认领行数；2 小时超时可重认领 |
| 4 | `MARK_DOC` | PRIVATE | 回写 `ATTRIBUTE3~8`，带 `OU_CODE` 条件 |
| 5 | `CHECK_PERIOD` | PRIVATE | GL / AR 双期间打开校验（排除调整期） |
| 6 | `GET_ORG_ID` | PRIVATE | `SHORT_CODE` → `ORGANIZATION_ID`，带有效期过滤 |
| 7 | `GET_RECEIPT_METHOD_ID` | PRIVATE | 收款方法精确匹配 + 命名变体兜底 |
| 8 | `GET_REMIT_BANK_ACCT_ID` | PRIVATE | 银行账户三级确定性排序定位 |
| 9 | `GET_BILL_TO_SITE` | PRIVATE | 客户有效性校验 + BILL_TO 三级优选 |
| 10 | `DUMP_MSG_STACK` | PRIVATE | 汇总 `FND_MSG_PUB` 消息栈 |
| 11 | `LOG_MSG` / `TO_DATE_SAFE` | PRIVATE | 统一日志；日期形参兼容解析 |

### 6.2 关键实现要点

1. **游标结果集化**：先把待处理单据读入 `T_DOC_TBL` 集合并关闭游标，再逐单提交，避免 `COMMIT` 后继续 `FETCH` 引发 `ORA-01555`。
2. **认领先于处理**：`CLAIM_DOC` 置 `P` 并立即 `COMMIT`，认领行数为 0 即跳过，杜绝并发双开；配合 `RUN_ALONE_FLAG='Y'`。
3. **单据级隔离**：`SAVEPOINT SP_DOC` + 失败 `ROLLBACK TO SP_DOC`，仅回滚当前单据。
4. **API 参数**：显式传 `P_ORG_ID`、`P_COMMIT => FND_API.G_FALSE`、`P_CALLED_FROM`；`FND_MSG_PUB.INITIALIZE` 前置，失败时 `DUMP_MSG_STACK` 汇总全部消息。
5. **代码规范落实**：方法外整体注释（Program Name / Author / Created / Purpose / Parameters / Return / Description / Update History）全覆盖；方法内编号注释（1、1.1、2…）覆盖主要逻辑；日志统一走 `CUX_COMMON_UTL.LOG_MSG`；SQL 全大写；不含 `EDITIONABLE`；文件以 `/` 结束。

---

## 7. 异常场景处置与防呆矩阵

| 序号 | 异常场景 / 边界条件 | 潜在风险 | 系统防呆与处理机制 | 报错提示示例 |
| :---: | :--- | :--- | :--- | :--- |
| **1** | `ATTRIBUTE2` 客户编码在 EBS 中不存在或已冻结 | API 抛出客户无效异常 | 前置校验 `HZ_CUST_ACCOUNTS` 状态，未通过则拦截 | `客户 000015 不存在或状态非有效` |
| **2** | 客户在对应 ORG 下无 `BILL_TO` 收单地点 | 收款单无法确定收单账户，生成报错 | 执行三级优选解析，无任何匹配地点时 fail-closed 拦截 | `客户 000015 在当前组织未维护有效的 BILL_TO 收单地点` |
| **3** | 收款方法 `XXX_虚拟_应收总账中转` 未预先配置 | 无法生成收款单 | 前置检索 `AR_RECEIPT_METHODS`，缺失时记录清晰提示并跳过 | `未找到对应的收款方法: 100_虚拟_应收总账中转` |
| **4** | 该收款方法未维护对应币种的汇款银行账户 | API 报银行账户无效 | 关联 `AR_RECEIPT_METHOD_ACCOUNTS_ALL` 严格校验 | `收款方法 100_虚拟_应收总账中转 币种 CNY 未维护匹配的汇款银行账户` |
| **5** | 费控单据多次重复推送或并发程序重跑 | 重复生成收款单导致中转科目金额虚增 | 物理校验 `AR_CASH_RECEIPTS_ALL.RECEIPT_NUMBER`，已存在则补打标并跳过 | `单据号 YT261100001 已存在收款单，更新状态为S并跳过` |
| **6** | 借方金额合计等于 0 或为负数 | 无法生成正常收款单 | 游标限制 `NVL(T.ENTERED_DR, 0) > 0`，金额 $\le 0$ 不进入处理队列 | `借方金额必须大于0` |
| **7** | `ACCOUNTING_DATE` 所在 GL/AR 会计期已关闭 | API 报错会计期已关 | 期间预校验，未打开时明确指示财务需打开当期或调整日期 | `GL/AR 期间 2026-11 处于关闭状态，无法入账` |

---

## 8. 实施部署与测试验证方案

### 8.1 部署前置条件
1. **基础主数据准备**（以实测为准，不按名称硬性假设）：
   - 确认各核算账套已维护收款方法：规范名为 `[OU_CODE]_虚拟_应收总账中转`；UAT/PROD 实测存在命名变体，包体内已有兜底，但建议逐账套核对。
   - 确认收款方法下已关联**单据币种**对应的银行账户；同一方法可能挂多个同币种账户（如 `123`、`137`），包体按「账户名含"应收总账中转" → `PRIMARY_FLAG='Y'` → `BANK_ACCT_USE_ID DESC`」确定性取值并打日志，上线后需抽查日志确认命中正确账户。
   - 确认会计科目与总账中转科目对应一致。
2. **期间条件**：单据 `ACCOUNTING_DATE` 所在 **GL 与 AR 期间必须同时为打开(O)**。UAT 实测 2026-11 为 `AR=N`/`GL=F`，需先打开期间再验证。
3. **值集条件**：`CUX_OPERATING_UNITS`、`CUX_GL_PERIOD_NAME`、`CUX_STANDARD_DATE` 必须在目标环境存在（UAT 实测均存在，ID 分别为 1020942 / 1014418 / 1014487；PROD 注册前需复核 ID 是否一致）。

### 8.2 部署执行步骤
1. 编译包规范与包体：`pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（SQLPlus 编译前须设 `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8`）。
2. 执行幂等注册脚本：`sql/release/register_cux_bad_debt_to_rec_sqlplus.sql`
   - 注册可执行：`CUX_BAD_DEBT_TO_REC` → `CUX_BAD_DEBT_TO_REC_PKG.MAIN`
   - 注册并发程序：`CUX:坏账计提生成收款单`（`RUN_ALONE_FLAG='Y'` 互斥）
   - 注册 5 个形参与翻译
   - 挂载请求组：`Receivables All`（97 / 222）
3. 回读校验：脚本尾部已内置可执行、并发程序、形参、请求组的四段回读 SQL，须全部返回预期行。

### 8.3 单元测试与回测验证矩阵

| 用例编号 | 测试场景 | 测试输入数据 | 预期结果 |
| :---: | :--- | :--- | :--- |
| **TC-01** | 标准单据正常生成收款单 | 截图中 `YT261100001`，借方 111，客户 000015，OU 100 | 收款单成功生成，单号 `YT261100001`，金额 111，状态回写 `ATTRIBUTE3='S'` |
| **TC-02** | 幂等防重重跑测试 | 对 TC-01 已成功的单据再次运行该请求 | 日志提示已存在收款单，状态保持 `S`，不产生重复收款单 |
| **TC-03** | 客户缺少收单地点异常测试 | 构造测试单据，`ATTRIBUTE2` 传入无收单地点的客户 | 请求记录 Warning，接口表回写 `ATTRIBUTE3='E'`，提示缺少收单地点 |
| **TC-04** | 借贷方多行汇总测试 | 构造 1 单 2 行借方（各 100 元）与 1 行贷方（200 元） | 收款单成功生成，金额聚合为 200 元，贷方行被正确忽略 |
| **TC-05** | 指定单号过滤执行测试 | 参数输入 `P_SOURCE_REFERENCE='YT261100001'` | 仅处理该指定单据，其他单据不受影响 |

---

## 9. 附录：实测取证与 V1.1 修订清单

### 9.1 取证环境与方式

| 项 | 内容 |
| :--- | :--- |
| 环境 | EBS PROD（`DB_NAME=PROD`，APPS 会话，只读） + EBS UAT（APPS 会话，只读） |
| 方式 | `mcp_oracle_ebs_prod_execute_sqlplus`（staging 脚本）+ `mcp_oracle_uat_mcp_query`，全部为 SELECT，无任何 DML |
| 脚本 | `sql/dev_tmp/review_bad_debt_receipt_design_sqlplus.sql`（`sql/dev_tmp` 已在 `.gitignore` 中，脚本仅本地留存，可复跑） |

### 9.2 关键实测结论

| # | 结论 | 影响 | V1.1 处置 |
| :-- | :--- | :--- | :--- |
| 1 | `CUX_HEC_GL_INTERFACE` 在 PROD 仅 17 行且 `ATTRIBUTE1/2` 全为 NULL；UAT 测试单 `YT261100001` 的 `ATTRIBUTE1='单项坏账计提、核销'`、`ATTRIBUTE2='000015'` 已正确落值 | PROD 无历史样本，口径以 UAT 报文为准 | 文档标注"以 UAT 报文验证通过"，PROD 上线前需再确认 HEC 推送 |
| 2 | `AR_RECEIPT_API_PUB.CREATE_CASH` 共 51 个参数，含 `P_ORG_ID`、`P_COMMIT`（默认 `N`）、`P_ATTRIBUTE_REC`（IN） | 可编译，但漏传上下文参数 | 显式传 `P_ORG_ID`、`P_COMMIT => FND_API.G_FALSE`、`P_CALLED_FROM` |
| 3 | `AR_RECEIPT_METHODS` **无 ORG_ID**；`AR_RECEIPT_METHOD_ACCOUNTS_ALL` 无币种列，`ORG_ID` 可空 | V1.0 的关联口径不完整 | 方法按全局表匹配，组织与币种落在 `ARMA` / `CE_BANK_ACCOUNTS` |
| 4 | `AR_CASH_RECEIPTS_ALL` 无 `(RECEIPT_NUMBER, ORG_ID)` 唯一约束，PROD 有 3854 组重复单号、44 张 `YT%` 单（16 张反冲） | 幂等不能依赖数据库 | 改聚合查询 + 反冲过滤 |
| 5 | 2026-11 期间：UAT `AR=N`/`SQLGL=F`；PROD `AR=N` | 直接调用 API 必失败 | 新增 `CHECK_PERIOD` 前置校验 |
| 6 | `CUX_OU_SHORT_CODE`、`FND_DATE_PERIOD` 值集不存在；存在 `CUX_OPERATING_UNITS`、`CUX_GL_PERIOD_NAME`、`CUX_STANDARD_DATE` | 并发程序注册会失败 | 替换值集，`P_OU_CODE` 改 VARCHAR2 |
| 7 | `100_虚拟_应收总账中转` = `RECEIPT_METHOD_ID 14019`，CNY 账户 `10580`（`PRIMARY_FLAG='N'`）；`123`/`137` 各有 2 个 CNY 账户 | 账户定位有歧义 | 三级排序 + 留痕日志 |
| 8 | `CUX_COMMON_UTL.LOG_MSG(P_MSG, P_PACKAGE_NAME, P_FUNCTION_NAME, P_LOG_ID)` 存在且 VALID | 可满足日志规范 | 包内统一走该接口 |

### 9.3 缺陷修复对照表

| 级别 | 原缺陷 | V1.1 修复 |
| :--- | :--- | :--- |
| 阻断 | 值集不存在 | 换用实测存在值集（§5.2） |
| 阻断 | 期间校验只写不实现 | `CHECK_PERIOD` 双期间校验 + 排除调整期 |
| 阻断 | 源表字段无生产样本 | 以 UAT `YT261100001` 报文为准，PROD 上线前复核 |
| 高危 | 幂等假设单号唯一 | 聚合查询 + `REVERSAL_DATE` 反冲识别 |
| 高危 | 反冲单被误判为已生成 | 仅未反冲才跳过，已反冲告警后重建 |
| 高危 | 银行账户 `ROWNUM=1` 随机 | 三级确定性排序 + 日志 |
| 高危 | 收款方法硬拼字符串 | 精确匹配 + 变体兜底 |
| 高危 | 并发双开 | `ATTRIBUTE3='P'` 认领（2 小时超时可重认领）+ `RUN_ALONE_FLAG='Y'` |
| 高危 | 漏传 `P_ORG_ID` / `P_COMMIT` | API 调用显式传参 |
| 中危 | 分组键含会计日期导致拆单 | 分组键收敛为 `SOURCE_REFERENCE + OU_CODE`，多值即拦截 |
| 中危 | 回写未带 OU 条件 | `MARK_DOC` 带 `OU_CODE` |
| 中危 | `WHEN OTHERS THEN RETURN NULL` 吞异常 | 区分 `NO_DATA_FOUND` 与其它异常并记录 |
| 中危 | `TO_DATE(...,'YYYY-MM-DD')` 与 FND 格式冲突 | `TO_DATE_SAFE` 兼容两种格式 |
| 中危 | 借贷不平衡无校验 | 新增借贷平衡校验（容差 0.005） |
| 中危 | 缺注册脚本/值集/回滚 | 交付 `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql` |

### 9.4 交付物清单

| 类别 | 文件 |
| :--- | :--- |
| 包体 | `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（Spec + Body） |
| 注册脚本 | `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql`（可执行 + 并发程序 + 5 个形参 + 请求组 `Receivables All`） |
| 设计文档 | `docs/CUX_坏账计提生成收款单_详细设计文档.md`（本文件 V1.1） |

### 9.5 测试矩阵（UAT 单据 `YT261100001`）

| 用例 | 场景 | 预期 |
| :--- | :--- | :--- |
| TC-01 | 2026-11 AR 期间未打开时执行 | `ATTRIBUTE3='E'`，`ATTRIBUTE6` 含「AR 期间 2026-11 状态为 未打开」 |
| TC-02 | 打开 AR 2026-11 后重跑 | 生成收款单 `YT261100001`，金额 111，`ATTRIBUTE3='S'`，`ATTRIBUTE4` 为 `CASH_RECEIPT_ID` |
| TC-03 | 对已成功单据重跑 | 命中幂等，回写 `S` 并记录既有 `CASH_RECEIPT_ID`，不新增收款单 |
| TC-04 | 手工反冲收款单后重跑 | 日志告警「存在 N 张已反冲的同号收款单」，并重新生成 |
| TC-05 | 并发提交两个请求 | 第二个请求因 `RUN_ALONE_FLAG` 排队；或认领失败跳过，`跳过` 计数 +1 |
| TC-06 | 客户无 BILL_TO 地点 | `ATTRIBUTE3='E'`，提示「未维护有效的 BILL_TO 收单地点」 |
| TC-07 | 借贷不平衡数据 | `ATTRIBUTE3='E'`，提示「借贷不平衡」 |
| TC-08 | 同单号跨会计日期 | `ATTRIBUTE3='E'`，提示「存在多个会计日期」 |

> ⚠️ **UAT 执行前置条件**：需先打开 AR 期间 `2026-11`（当前 `CLOSING_STATUS='N'`）与 GL 期间 `2026-11`（当前 `'F'`），否则 TC-02 及之后用例无法通过。
