# 《CUX_坏账计提生成收款单》详细技术设计文档

| 文档版本 | 创建日期 | 编写人 | 评审状态 | 适用项目 |
| :--- | :--- | :--- | :--- | :--- |
| **V2.2** | 2026-11-03 | echizen_hua | 需求变更（回写+状态门禁），UAT 已验证 | 新费控系统二期改造 / AR-GL 集成模块 |

> **V2.2 修订（相对 V2.1）**
> 1. **结果回写**：`CUX_HEC_GL_INTERFACE` 新增 `CASH_RECEIPT_ID`、`RECEIPT_NUMBER` 两列，收款单生成成功后回写（含幂等命中补齐、控制行 S 短路补写）。不占用 `ATTRIBUTE1~15`。
> 2. **GL 状态门禁**：只有整单 `PROCESS_STATUS='COMPLETE'` 才生成收款单；`NEW`/`PENDING`/`ERROR` 一律不处理。此项**取代**了 V2.0 的「不依赖凭证、不等待 GL」口径。
> 3. 其余 V2.1 口径全部保留。
>
> **V2.1 修订（相对 V2.0）**
> 1. **金额口径**：改取 `291103`（中转科目-应收总账中转）贷方合计，并校验借方含 `124101`（坏账准备），拦截方向相反的坏账单据。
> 2. **弹性域必填**：补齐 `AR_CASH_RECEIPTS` 的 `ATTRIBUTE1`（现金流量）与 `ATTRIBUTE2`（事业部），否则 `CREATE_CASH` 必失败。
> 3. **强幂等四要素**：同号收款单必须客户/金额/币种/收款方法四要素一致才认定为本单已生成；多张有效同号单直接阻断。
> 4. **部署说明**：包体纳入 `compile/code/sql/263_pkg_*.pck.sql` 自动编译；回滚脚本移出自动安装目录；SRS 参数 DFF 名与并发程序短名对齐。
>
> **V2.0 口径（部分被 V2.2 取代）**
> 1. **不修改总账凭证生成的方法和流程**：`CUX_EMS_GL_IMPORT` 及其导入链路零改动。
> 2. ~~不依赖凭证~~ → **V2.2 改为：依赖 GL 导入状态 `COMPLETE`，但仍不做凭证号追溯**。
> 3. **取数口径**：按 `CUX_HEC_GL_INTERFACE` 的 `ATTRIBUTE1`（单据类型）与 `ATTRIBUTE2`（客户编码）识别坏账单，用**独立包**生成 AR 收款单。
> 4. ~~接口表只读~~ → **V2.2 改为：仅回写新增的 `CASH_RECEIPT_ID`/`RECEIPT_NUMBER` 两列，其余字段只读**。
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
| 包体 | `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（V2.1） |
| 控制表 / 快照表 | `table/CUX_BAD_DEBT_REC_CTRL.sql`、`table/CUX_BAD_DEBT_REC_LINE.sql` |
| 查询视图 | `view/CUX_BAD_DEBT_REC_V.sql` |
| 注册脚本 | `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql` |
| 回滚脚本 | `sql/rollback/rollback_cux_bad_debt_rec_sqlplus.sql`（禁止放入 `compile/code/sql`） |
| 自动安装副本 | `compile/code/sql/259~264`（表/视图/索引/包/注册），包为 `263_pkg_CUX_BAD_DEBT_TO_REC_PKG.pck.sql` |

---

## 2. 数据来源与字段口径

### 2.1 源表 `CUX_HEC_GL_INTERFACE`（读取 + 两列回写）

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
| `PROCESS_STATUS` | **GL 处理状态门禁** | 整单必须全部 `COMPLETE` 才生成收款单（V2.2） |
| `CASH_RECEIPT_ID` | **回写目标列（V2.2 新增）** | 收款单生成成功后写入 AR 收款单 ID |
| `RECEIPT_NUMBER` | **回写目标列（V2.2 新增）** | 收款单生成成功后写入单号 |

**实测基线（UAT）**：`YT261100001` 共 2 行，`OU_CODE=100`、`CNY`、`2026-11`、`ACCOUNTING_DATE=2026-11-02`、借方 111 / 贷方 111、`ATTRIBUTE1='单项坏账计提、核销'`、`ATTRIBUTE2='000015'`、`PROCESS_STATUS='NEW'`。

> ⚠️ **上线前置**：PROD 当前 `COUNT(*)=19`，`ATTRIBUTE1`/`ATTRIBUTE2` 全为 `NULL`（`ALL_TABLES.NUM_ROWS` 为陈旧统计，不能直接引用）。新口径完全依赖这两个字段，PROD 上线前必须确认 HEC 会落值。

### 2.2 单据粒度

- 单据键：`(OU_CODE, SOURCE_REFERENCE)`，两者均不可为空。
- 同一单据内：`CURRENCY_CODE`、`ACCOUNTING_DATE`、`PERIOD_NAME`、`ATTRIBUTE2`（客户）必须各自唯一；出现多值即阻断，禁止用 `MAX()` 掩盖冲突。

---

## 3. 业务规则

### 3.1 收款单号与防重（V2.1：强幂等四要素）
- 收款单号 = `SOURCE_REFERENCE`；长度 > 30 字节或为空 → 阻断，不截断、不改号。
- `AR_CASH_RECEIPTS_ALL` 无 `(RECEIPT_NUMBER, ORG_ID)` 唯一约束（PROD 实测存在 3854 组重复单号、44 张 `YT%` 单，其中 16 张已反冲），因此防重必须应用层实现：
  1. 用聚合查询取同号单的 `COUNT(*)`、有效单数、`CASH_RECEIPT_ID`、`AMOUNT`、`CURRENCY_CODE`、`RECEIPT_METHOD_ID`、`PAY_FROM_CUSTOMER`，避免 `TOO_MANY_ROWS`；有效单判定为 `REVERSAL_DATE IS NULL AND STATUS NOT IN ('REV','VOID')`；
  2. **存在多张有效同号单** → 阻断置 `E`，禁止任取一张置成功；
  3. **存在唯一有效同号单** → 必须与当前单据在「客户（`PAY_FROM_CUSTOMER`）/ 金额（容差 0.005）/ 币种 / 收款方法」四要素上完全一致，才关联既有 ID 置 `S`；任一要素不一致或为空 → 阻断置 `E`，绝不自动关联；
  4. 仅存在**已反冲/作废**同号单 → 记录告警并继续创建（否则坏账无法闭环）。

### 3.2 收款方法与银行账户
- 收款方法规范名：`[OU_CODE]_虚拟_应收总账中转`；实测存在 `120_虚拟应收总账中转`、`192_虚拟_应收总账中转2`、`188_虚拟_应收总账对冲` 等变体，精确匹配失败后按 `[OU_CODE]_虚拟%应收总账中转%` 兜底并记日志。
- `AR_RECEIPT_METHODS` 为全局表，**无 `ORG_ID`**；组织落在 `AR_RECEIPT_METHOD_ACCOUNTS_ALL.ORG_ID`。
- 银行账户定位必须确定性排序（同一方法可能挂多个同币种账户）：
  1. 关联 `AR_RECEIPT_METHOD_ACCOUNTS_ALL` → `CE_BANK_ACCT_USES_ALL` → `CE_BANK_ACCOUNTS`，币种取 `CE_BANK_ACCOUNTS.CURRENCY_CODE`；
  2. 过滤 `ARMA.ORG_ID` 与 `ARMA` / `CBAU` / `CBA` 有效期（`CE_BANK_ACCT_USES_ALL` 只有 `END_DATE`，无 `START_DATE`）；
  3. 排序：账户名含「应收总账中转」优先 → `PRIMARY_FLAG='Y'` 优先 → `BANK_ACCT_USE_ID DESC`。
- **有效期比较必须统一按天（`TRUNC`）**：`NVL(CBA.START_DATE, SYSDATE)` 返回带时分秒的 `SYSDATE`，与 `TRUNC(SYSDATE)` 比较会恒为假，导致主数据明明有效却查不到账户。默认值必须写成 `NVL(TRUNC(...), TRUNC(SYSDATE))`。

### 3.3 客户与收单地点
- 客户编码取 `ATTRIBUTE2`；校验 `HZ_CUST_ACCOUNTS.STATUS='A'` 且账户唯一。
- 地点：当前 `ORG_ID` 下的 `BILL_TO`，有效且主地点优先，否则按 `SITE_USE_ID DESC` 取有效地点；无有效地点即阻断。

### 3.4 金额与分录方向（V2.1）
- 坏账核销的标准分录方向：**借 `124101`（坏账准备:应收帐款）/ 贷 `291103`（中转科目-应收总账中转）**。
- **收款金额 = `SUM(ENTERED_CR)` 中科目段（`CONCATENATED_SEGMENTS` 第 3 段）= `291103` 的合计**。
  - 原口径「取正借方合计」不校验科目，遇到 PROD `YT260800021` 这类反向单（借 `291103` / 贷 `124101` 3,489,264.64）会生成方向错误的收款单；改为按贷方科目取数后，反向单据的 291103 贷方合计为 0，自然被拦截。
- **方向门禁**：
  1. 贷方存在非 `291103` 科目的行（`CR_OTHER_CNT > 0`）→ 阻断，贷方方向不唯一；
  2. 借方未找到 `124101`（`SUM_DR_124101 <= 0`）→ 阻断，分录方向与坏账核销相反；
  3. `291103` 贷方合计 `<= 0` → 视为红字冲回或方向相反，阻断并提示改走 AR 贷项凭单或反冲原收款单。
- **借贷平衡门禁**：`|SUM(ENTERED_DR) - SUM(ENTERED_CR)| < 0.005`，不平衡阻断（可拦截 HEC 丢行导致的残缺单据）。
- 实测样例：
  | 单号 | 借方 | 贷方 | V2.1 结果 |
  | :--- | :--- | :--- | :--- |
  | `YT261100001`（UAT） | `124101` 111 | `291103` 111 | 通过，金额 111 |
  | `YT260900024` | `124101` 111,000 | `291103` 111,000 | 通过，金额 111,000 |
  | `YT260900021` | `124101` 0.81 + `670201` 0.81 | `291103` 1.62 | 通过，金额 1.62 |
  | `YT260800021` | `291103` 3,489,264.64 | `124101` 3,489,264.64 | **阻断**（贷方非 291103、借方无 124101） |

### 3.4.1 AR 收款单弹性域必填段（V2.1）
- `AR_CASH_RECEIPTS` 的 Global Data Elements 上下文下 `ATTRIBUTE1`（Cash）与 `ATTRIBUTE2`（Division）`REQUIRED_FLAG='Y'`。
- `AR_RECEIPT_API_PUB.CREATE_CASH` 在本包调用场景（`P_CALLED_FROM` 不在 BR/AUTORECAPI 豁免名单）必然执行 `Validate_Desc_Flexfield`，不赋值会被拒绝并返回 `AR_RAPI_DESC_FLEX_INVALID`。
- 取值口径：
  1. `ATTRIBUTE1` 固定 `'0'`（现金流量），与已验证范本 `CUX_REIMB_PAY_TO_REC_PKG` 一致；
  2. `ATTRIBUTE2` 取 `291103` 贷方行的成本中心段（`CONCATENATED_SEGMENTS` 第 2 段），反查 `CUX_BUSINESS_CASH_RELATION.BUSINESS_SUBJECT → BUSINESS_CASH`；
  3. `291103` 贷方行成本中心段必须唯一（`BIZ_CNT <= 1`）；反查不到事业部映射时阻断置 `E`，不猜测默认值。

### 3.5 日期与期间
- 收款日期与 GL 日期均取 `ACCOUNTING_DATE`。
- 调用 API 前校验该账套 **GL 与 AR 期间均为打开（`O`）**，排除调整期（`ADJUSTMENT_PERIOD_FLAG='N'`）。
  - UAT 实测 2026-11：`AR=N`（未打开）、`SQLGL=F`；PROD 同期亦为 `AR=N`。期间未打开时单据置 `E` 并给出可读原因，期间打开后重跑即可。

---

## 4. 处理流程

```text
并发请求 CUX:坏账计提生成收款单
  1. 按 ATTRIBUTE1（TRIM 后相等）+ 可选 OU/期间/日期/单号 选候选，按 (OU_CODE, SOURCE_REFERENCE) 聚合
  2. 逐单：写/锁控制行 → 单据一致性与金额方向校验 → GL/AR 期间
     → 客户/地点/收款方法/银行账户 → 强幂等四要素比对
  3. 调用 AR_RECEIPT_API_PUB.CREATE_CASH（P_COMMIT => FND_API.G_FALSE）
  4. 成功：控制行置 S + CASH_RECEIPT_ID，同一事务提交
     失败：回滚单据事务，控制行置 E + 原因，提交，不影响其他单据
```

### 4.1 事务与并发
- 控制表 `(OU_CODE, SOURCE_REFERENCE)` 为主键，作为单据级锁与状态载体。
- 逐单 `SELECT ... FOR UPDATE NOWAIT` 锁控制行；锁忙即跳过并计数，不按时间抢占。
- 单张单据失败仅回滚自身（`SAVEPOINT`），不影响批次。
- 状态机：`N`（待处理）→ `S`（成功）/ `E`（失败）；`S` 不再回退；`E` 可重跑。

### 4.2 接口表写入范围（V2.2 调整）
本方案对 `CUX_HEC_GL_INTERFACE` **只做 SELECT，加两列定向回写**：
- **新增专用列** `CASH_RECEIPT_ID`（NUMBER）、`RECEIPT_NUMBER`（VARCHAR2(30)），仅这两列可写；
- 其余字段（含 `ATTRIBUTE1~15`、`PROCESS_STATUS`、`PROCESS_MESSAGE`）**保持只读**，上游 HEC 报文占用 `ATTRIBUTE3~8` 不受影响；
- 回写时机：单据成功生成收款单后（含幂等命中补齐、控制行 S 短路补写），同一单据所有源行写相同值；
- 回写失败不回滚收款单，仅记告警日志，控制表仍保留收款单关联。

### 4.3 GL 处理状态门禁（V2.2 新增）
- **只有整单 `PROCESS_STATUS='COMPLETE'` 才允许生成收款单**；`NEW`/`PENDING`/`ERROR` 一律不处理。
- 判定放在 `PROCESS_DOC` 的 `GL_STATUS_CNT`/`GL_PROCESS_STATUS` 上：整单状态不一致时给出「各行 GL 处理状态不一致」的可读原因；单值但非 `COMPLETE` 时提示「未处理完成(COMPLETE)，本次不生成收款单」。
- 该门禁替代了 V1.x 的凭证追溯：不解析凭证号，只认 GL 导入程序回写的终态。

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
| 贷方存在非 `291103` 科目 | 阻断置 `E`，记录贷方方向不唯一（V2.1） |
| 借方无 `124101`（坏账准备） | 阻断置 `E`，提示分录方向与坏账核销相反（V2.1） |
| `291103` 贷方合计 ≤ 0（红字冲回/方向相反） | 阻断置 `E`，提示改走 AR 贷项凭单或反冲原收款单（V2.1） |
| 借贷不平衡 | 阻断置 `E`，记录借贷差额 |
| `291103` 贷方行成本中心段不唯一 | 阻断置 `E`，无法确定唯一事业部（V2.1） |
| 成本中心段在 `CUX_BUSINESS_CASH_RELATION` 无事业部映射 | 阻断置 `E`，提示主数据维护（V2.1） |
| 客户不存在 / 非有效 / 无有效 BILL_TO | 阻断置 `E`，记录具体原因 |
| 收款方法缺失 / 多候选 | 阻断置 `E`，提示主数据治理 |
| 银行账户缺失 / 多候选无法唯一 | 阻断置 `E`，记录命中的候选 |
| GL 或 AR 期间未打开 | 阻断置 `E`，提示打开期间后重跑 |
| 单号为空或超 30 字节 | 阻断置 `E`，不截断不改号 |
| 同号存在多张有效收款单 | 阻断置 `E`，禁止任取一张置成功（V2.1） |
| 同号存在唯一有效收款单且四要素一致 | 关联既有 ID，置 `S`，不重复创建（V2.1） |
| 同号存在有效收款单但四要素不一致 | 阻断置 `E`，提示人工核对（V2.1） |
| 同号仅存在已反冲/作废收款单 | 记录告警并新建 |
| API 失败 | 回滚单据事务，置 `E`，记录 `FND_MSG_PUB` 完整消息栈 |
| 锁忙 | 跳过并计数，下次重试 |

---

## 8. 部署与验收

### 8.1 部署顺序
0. **先给 `CUX_HEC_GL_INTERFACE` 加两列**：`sql/release/alter_cux_hec_gl_interface_add_receipt_cols_sqlplus.sql`（自动安装副本 `245_`）。必须早于包编译，否则包体引用 `CASH_RECEIPT_ID`/`RECEIPT_NUMBER` 会编译失败。
1. 建控制表与快照表 → 建视图 → 建 `CUX_HEC_GL_INTERFACE_N4` 索引。
2. 编译 `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（已复制为 `compile/code/sql/263_pkg_CUX_BAD_DEBT_TO_REC_PKG.pck.sql`，由 `install.cfg` 的 `data` 步骤按文件名升序自动编译；SQLPlus 前设 `NLS_LANG=SIMPLIFIED_CHINESE_CHINA.AL32UTF8`）。
3. 执行 `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql` 注册并发程序与 5 个形参（自动安装目录副本为 `264_release_register_cux_bad_debt_to_rec_sqlplus.sql`，必须在包编译之后执行）。
4. 回读 `ALL_OBJECTS` / `ALL_ERRORS` 与并发程序参数、请求组配置。

> **发布目录红线**：回滚脚本 `sql/rollback/rollback_cux_bad_debt_rec_sqlplus.sql` **禁止**放入 `compile/code/sql/`；该目录的 `*.sql` 会被 `install.cfg` 按文件名升序自动执行，回滚脚本内含 `DROP TABLE/VIEW`，误放会导致安装结束时对象被删除。
>
> **SRS 参数命名**：`FND_DESCRIPTIVE_FLEXS.DESCRIPTIVE_FLEXFIELD_NAME` 必须为 `$SRS$.` + 并发程序短名（即 `$SRS$.CUX_BAD_DEBT_TO_RECEIPT`），否则请求界面的 5 个参数不显示（PROD 实测 1652/1676 个 `$SRS$` 弹性域与并发程序名精确相等）。

### 8.2 验收矩阵

| 编号 | 场景 | 预期 |
| :--- | :--- | :--- |
| T01 | UAT `YT261100001`，GL/AR 期间均已打开 | 生成收款单 `YT261100001`，金额 111，客户 `000015`，弹性域 Cash=`0`/Division=`4020`，控制行 `S` |
| T02 | 期间未打开时执行 | 控制行 `E`，原因含「GL 期间 … 未打开」或「AR 期间 … 未打开」 |
| T03 | 对已成功单据重跑 | 四要素一致，置 `S` 并记录既有 `CASH_RECEIPT_ID`，不新增收款单 |
| T03A | 手工建一张同号但金额/客户/币种/方法不同的收款单 | 控制行 `E`，原因含「四要素与当前单据不一致」，不关联 |
| T03B | 手工建两张以上同号有效收款单 | 控制行 `E`，原因含「存在 N 张未反冲同号收款单」 |
| T04 | 手工反冲后重跑 | 因控制行为 `S` 仍会跳过（S 终态不回退）；需人工把控制行改回 `N` 后重跑，才走「仅存在已反冲单 → 新建」分支 |
| T05 | 借贷不平衡 | 置 `E`，记录借贷差额 |
| T05A | 反向坏账单（借 `291103` / 贷 `124101`，如 PROD `YT260800021`） | 置 `E`，原因含「贷方存在非应收总账中转(291103)科目」 |
| T05B | 借方无 `124101`（如纯计提分录 借信用减值损失 / 贷坏账准备） | 置 `E`，原因含「借方未找到坏账准备(124101)科目」 |
| T05C | `291103` 贷方合计 ≤ 0 | 置 `E`，提示贷项凭单/反冲 |
| T05D | 成本中心段无事业部映射 | 置 `E`，原因含「没有维护事业部映射」 |
| T06 | 单据存在多个客户/币种/日期/期间 | 置 `E`，记录冲突字段 |
| T07 | 无有效 BILL_TO | 置 `E`，提示收单地点缺失 |
| T08 | 两请求并发 | 控制行锁保证同单只被一个请求处理，另一个跳过 |
| T09 | 接口表 `ATTRIBUTE3~8` 有值 | 保持原样，本方案不读不写 |
| T11 | 单据 `PROCESS_STATUS='NEW'` | 置 `E`，原因含「GL 处理状态为 NEW，未处理完成(COMPLETE)，本次不生成收款单」（V2.2） |
| T12 | 单据 `PROCESS_STATUS='COMPLETE'`，收款单生成成功 | `CUX_HEC_GL_INTERFACE.CASH_RECEIPT_ID`/`RECEIPT_NUMBER` 已回写，同一单据所有行值相同（V2.2） |
| T13 | 控制行 `S` 但接口表两列为空（历史遗留） | 重跑时走 `BACKFILL_RECEIPT` 补齐回写，不重复建单（V2.2） |
| T10 | 编译后检查 | `ALL_OBJECTS.STATUS='VALID'`，`ALL_ERRORS` 无记录，并发程序 5 个参数可见 |

### 8.3 上线前置
1. PROD `ATTRIBUTE1`/`ATTRIBUTE2` 必须有值（当前 19 行全 NULL，UAT 仅 2 行人工测试数据）。
2. **V2.2**：`CUX_HEC_GL_INTERFACE` 必须先加 `CASH_RECEIPT_ID`/`RECEIPT_NUMBER` 两列（`245_` 脚本）。
3. **V2.2**：坏账单必须由 GL 导入程序置为 `PROCESS_STATUS='COMPLETE'` 才会被处理——需确认 GL 导入请求与坏账收款请求的执行先后（建议配置成请求集：先 GL 导入，后坏账收款）。
2. 各公司收款方法与唯一银行账户、目标中转科目（`291103`）由主数据负责人确认。
3. `CUX_BUSINESS_CASH_RELATION` 必须覆盖全部坏账单的成本中心段（PROD 现有 1,458 条，覆盖实测 6 个段值）。
4. UAT 需先打开 2026-11 的 **GL 与 AR** 期间（当前 GL=`F`、AR=`N`）。

---

## 9. 历史版本说明

| 版本 | 结论 |
| :--- | :--- |
| V1.1 | 接口表驱动 + 回写 `ATTRIBUTE3~8`；字段可能被上游占用，已废弃 |
| V1.2~V1.4 | 凭证门禁 + `PROCESS_GROUP_ID`/`REFERENCE` 追溯；需求变更为「不改 GL 导入、不依赖凭证」后整体作废 |
| V2.0 | 按 `ATTRIBUTE1`/`ATTRIBUTE2` 独立生成收款单，接口表只读 |
| **V2.1** | 修阻断缺陷：金额改取 291103 贷方合计+方向校验、补齐弹性域必填段、幂等升级四要素；发布目录与 SRS 命名修正 |
| **V2.2** | 需求变更：新增 `CASH_RECEIPT_ID`/`RECEIPT_NUMBER` 两列并回写；增加「整单 `PROCESS_STATUS='COMPLETE'` 才生成收款单」门禁 |
