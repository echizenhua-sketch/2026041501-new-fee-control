# 《CUX_坏账计提生成收款单》详细技术设计文档

| 文档版本 | 创建日期 | 编写人 | 评审状态 | 适用项目 |
| :--- | :--- | :--- | :--- | :--- |
| **V1.4** | 2026-11-02 | echizen_hua | 方案全面优化与闭环定稿 | 新费控系统二期改造 / AR-GL 集成模块 |

> **V1.4 变更说明**：
> 1. **修正 L1 凭证追溯碰撞缺陷**：解决 `PROCESS_GROUP_ID` 由并发批次生成导致的“同批多单共享同一 GROUP_ID 被误判阻断”问题，引入 `GROUP_ID + SOURCE_REFERENCE`（分录行 REFERENCE_10/DESCRIPTION 穿透）精确收敛单据凭证；
> 2. **优化 NEW 单据等待与请求集编排机制**：解决截图单据为 `NEW` 时的时序冲突，引入 `W`（Waiting GL）正常等待状态，避免虚假报错，并推荐配置请求集（Request Set）自动联动执行；
> 3. **明确外币汇率折算契约**：明确本位币与外币汇率传参规则，严格继承总账日记账汇率类型、汇率及日期；
> 4. **闭环六大防呆补丁**：借贷平衡门禁、UNAPP 边界声明、接口表主键驱动、红字负数阻断、单据内客户唯一性全面收敛。

## 1. 业务背景与系统目标

### 1.1 业务背景
在集团企业财务业务流程中，针对长期无法收回的客户应收账款，业务部门在费控系统（汇联易/HEC）中发起**单项坏账计提与核销**审批流程。
审批通过后，费控系统将该笔单据作为总账日记账凭证推送至 ERP 系统的总账日记账接口表 `APPS.CUX_HEC_GL_INTERFACE`。

- **总账凭证流向**：通过日记账导入程序生成总账分录（借：信用减值损失/坏账准备或应收总账中转，贷：应收账款相关科目）。
- **应收模块（AR）现状与脱节**：
  若仅在总账（GL）形成日记账分录，应收子模块（AR）中该客户的原发票（Transaction/Debit Memo）依然保持挂账未核销（Open）状态，导致 AR 账龄分析表与总账科目余额不符、客户明细账无法闭环核销。
- **业务改进目标**：
  在该费控单据成功生成总账凭证且能逐行核验后，在 AR 自动生成对应收款单。**本期只负责生成收款单，不处理后续发票核销、自动核销或财务闭环。**

### 1.2 目标与交付物
1. 新增后台并发请求：**《CUX_坏账计提生成收款单》**（程序短名：`CUX_BAD_DEBT_TO_RECEIPT`）。
2. 新建处理 PL/SQL 包：**`APPS.CUX_BAD_DEBT_TO_REC_PKG`**。
3. 新增独立控制表记录单据状态、凭证追溯、收款单 ID 与错误信息，不覆盖源表扩展字段；**L1 单据级凭证核验（本期必做，无需改造 GL 导入）**；L2 行级唯一追溯（可选增强，需改造 GL 导入，见 §6.2）。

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

### 2.2 独立状态存储与源字段保护

`ATTRIBUTE3`～`ATTRIBUTE8` 可由 HEC 报文传入，不能占用或覆盖。新建单据级控制表，键为 `(OU_CODE, SOURCE_REFERENCE)`，保留 `SOURCE_CODE`、状态、源行明细快照、凭证核验结果（单据级 `SOURCE_GROUP_ID` / `JE_HEADER_ID`，行级 `JE_LINE_NUM`）、收款 ID、消息、时间和请求 ID；另建 `CUX_BAD_DEBT_REC_V` 视图供 HEC 与财务查询处理结果。键字段必须非空且设置唯一约束；建表前核实对象名未占用。

状态使用 `N`（待处理）、`W`（等待凭证，未满足 §6.2 L1 放行条件）、`S`（成功）、`E`（业务错误/人工处理）；`WAIT_REASON` 记录等待原因（如"凭证未生成""PROCESS_GROUP_ID 为空""同单多凭证"），锁忙不落库只统计。失败重跑在锁内重新核验，不以时间超时抢占。无效业务键需进入异常清单，不能因无法插入控制表而静默漏报。表结构、索引、视图和保留策略随实施脚本交付。

#### 2.2.1 拟交付表结构契约（未建表）

实施前先查目标环境对象名与权限，按项目模板形成可重复部署 DDL；以下名称为本设计的候选名称，均未声称已存在。

| 表 / 字段 | 类型和约束 | 用途 |
| :--- | :--- | :--- |
| `CUX_BAD_DEBT_REC_CTRL` | `(OU_CODE NUMBER, SOURCE_REFERENCE VARCHAR2(100 BYTE))` 联合主键，均非空 | 单据锁定及唯一键，避免不同来源使用相同收款号时形成两个控制行 |
| `SOURCE_CODE`、`PROCESS_STATUS` | `VARCHAR2(30 BYTE)` 非空；状态限定 `N/W/S/E`（与 DDL CHECK 约束一致） | 来源与处理状态，值不一致时阻断 |
| `ORG_ID`、`CASH_RECEIPT_ID`、`REQUEST_ID` | `NUMBER`；成功时 `CASH_RECEIPT_ID` 非空 | 组织、已关联收款和请求跟踪 |
| `RECEIPT_NUMBER`、`PROCESS_MESSAGE` | 分别为 `VARCHAR2(30 BYTE)`、`VARCHAR2(4000 BYTE)` | 生成号和可读处理结果；完整消息另写日志 |
| `CREATION_DATE`、`LAST_UPDATE_DATE`、`CREATED_BY`、`LAST_UPDATED_BY` | 日期及人员字段，非空 | Who 字段和审计 |
| `CUX_BAD_DEBT_REC_LINE` | `INTERFACE_ID NUMBER` 主键；`OU_CODE`、`SOURCE_REFERENCE` 非空并关联控制表 | 成功单据的完整源行快照；每源行只属于一个业务键 |
| 明细快照字段 | 保存 `SOURCE_CODE`、`ATTRIBUTE1/2`、币种、日期、期间、科目组合、借贷金额、汇率类型与汇率、摘要、源行版本及 GL 导入状态 | 重跑时按 `INTERFACE_ID` 与当前行双向比较，包含 NULL 差异、行数与字段值；不依赖摘要哈希碰撞假设 |
| `SOURCE_GROUP_ID`、`JE_HEADER_ID`、`JE_LINE_NUM` | `NUMBER` | 凭证核验证据：L1 单据级固化 `PROCESS_GROUP_ID` 与其命中的 `JE_HEADER_ID`（必填）；`JE_LINE_NUM` 仅 L2 行级追溯完成后填写 |
| `WAIT_REASON`、`WAIT_SINCE` | `VARCHAR2(240 BYTE)`、`DATE` | `W` 态的具体原因与首次等待时间，供运营驱动；原因清除时置空 |

- 成功状态、源行快照和新收款在处理事务中一起提交；初始 `N` 控制行可在独立初始化事务预先提交。失败回滚源行快照及 API 写入，再保存错误状态。历史人工确认的凭证证据应单列操作人、时间、依据及审批记录，不能伪造自动追溯字段。
- 成功状态及对应明细是业务审计记录，上线前由财务和运维确定保留期限；未确认前不自动删除，禁止删除未解决异常或重跑所需证据。索引、授权、同义词及表注释按项目 DDL 规范交付。

---

## 3. 收款单生成业务规则与取数口径

### 3.1 收款单号与防重

- 收款单号沿用 `SOURCE_REFERENCE`；目标列 UAT 为 `VARCHAR2(30 BYTE)`，源列为 `VARCHAR2(100 BYTE)`，大于目标上限或为空直接阻断，不擅自截断或自动生成新号。
- 同一组织同号并非数据库唯一；V1.1 记录的历史重复与反冲样本保留在 §9。已存在的收款必须按 §6.3 校验来源归属、客户、币种、金额、方法和状态；无法唯一核实或仅有反冲时阻断，不自动重建。
- 单据级事务锁及全渠道并发边界见 §6.3；不得把 `SELECT` 后创建称为全系统强幂等。

### 3.2 收款方法和银行账户

- 原规范为 `[OU_CODE]_虚拟_应收总账中转`，账户为 `[OU_CODE]虚拟银行-应收总账中转`；V1.1 记录的命名变体及多账户事实见 §9。
- 对存在命名变体的公司，由业务维护并确认方法/账户映射；校验 OU、币种、生效日期及目标中转科目，结果必须唯一。不能仅凭模糊名称或 `ROWNUM=1` 选取；未确认时阻断。

### 3.3 客户及收单地点

- 客户编码取 `ATTRIBUTE2`，校验账户状态 `A`；`HZ_CUST_ACCT_SITES_ALL` 和 `HZ_CUST_SITE_USES_ALL` 均须有效，且地点为当前 `ORG_ID` 的 `BILL_TO`。
- 有效主地点优先；无主地点时在有效地点内按 `SITE_USE_ID DESC` 选取；没有有效地点即阻断。系统异常与无数据分别记录。

### 3.4 收款金额与整单粒度

- 保持原业务口径：同一有效单据所有正借方行 `SUM(ENTERED_DR)`，金额必须大于零；贷方不计入收款金额，但必须参与完整性、凭证及借贷平衡检查。
- 单据键为 `(OU_CODE, SOURCE_REFERENCE)`，同键源系统、客户、币种、日期和期间不一致或为空则阻断；禁止用 `MAX` 任取值。待处理候选必须覆盖零金额异常，不能因借方过滤而静默漏报。
- 过滤参数只决定是否选择该单据，不得先过滤部分行再聚合；源单据完整性与迟到行约束见 §8.1。

### 3.5 日期、期间和币种

- 收款日期及 GL 日期均取唯一的 `ACCOUNTING_DATE`。传入日期从/至使用 FND 标准日期解析；结束日采用次日零点的排他上界，避免遗漏当日有时间分量的记录。
- API 前校验对应账套的 GL 和 AR 期间均为打开，排除调整期；日期无效、期间不存在或多条均阻断。UAT/PROD 期间状态须以执行时查询为准。
- **币种与外币汇率折算规则**：
  1. **本位币（CNY）**：汇率类型 `P_EXCHANGE_RATE_TYPE`、汇率 `P_EXCHANGE_RATE` 传 `NULL`；
  2. **外币（非 CNY）**：严格继承接口表中的汇率要素，传入 `P_EXCHANGE_RATE_TYPE => T.USER_CURRENCY_CONVERSION`、`P_EXCHANGE_RATE => T.CURRENCY_CONVERSION_RATE`、`P_EXCHANGE_RATE_DATE => T.ACCOUNTING_DATE`，确保 AR 收款单与已生成的 GL 凭证折算汇率绝对一致；若外币单据缺失汇率则阻断报错。

### 3.6 核心业务与技术六大防呆补丁规范

针对方案评估发现的潜在隐患，系统强制实施以下六项防呆标准：

#### 3.6.1 补丁 1：GL-AR 依赖关系、时序闭环与 NEW 状态等待机制
- **风险背景**：若收款单先于 GL 凭证生成，一旦总账导入因科目禁用、期间未开等报错，将引发“AR 单边入收款、GL 凭证未生成”的严重单边账；但截图中的单据刚从费控推入时为 `NEW` 状态，若直接判错将导致白天无法正常流转。
- **控制标准**：
  1. **强一致性门禁**：严格遵循“**先总账凭证成功，后应收收款单**”时序，必须满足 `PROCESS_STATUS = 'COMPLETE'` 且通过 §6.2 凭证核验后才调用 API 创建收款；
  2. **NEW 状态优雅等待（Waiting GL）**：对于接口表中处于 `NEW` 或 `PENDING` 状态的单据，程序判定为“总账尚未导入”，在控制表中记录状态为 `W`（Waiting GL）并输出日志：`单据尚未生成总账凭证(当前状态=NEW/PENDING)，等待总账日记账导入完成后自动处理`。请求将其计入“等待凭证数”，整体返回 **NORMAL (0)**，不误报业务错误；
  3. **推荐编排调度**：在后台配置 ERP 标准请求集（Request Set）：Step 1 先行执行《CUX:总账日记账导入》，Step 2 紧随执行《CUX:坏账计提生成收款单》，形成全自动流水线闭环。

#### 3.6.2 补丁 2：单据借贷平衡前置门禁
- **风险背景**：若接口表只抽取 `ENTERED_DR > 0` 借方金额，遇到费控推送丢行（仅推借方无贷方，或借贷金额不等）的残缺单据时，可能误创建孤立收款单。
- **控制标准**：单据级核验必须汇总整单所有行的借贷金额，设置借贷平衡刚性门禁：
  $$|\sum \text{ENTERED\_DR} - \sum \text{ENTERED\_CR}| < 0.005$$
  若借贷不平衡，立即将单据置为错误（`E`），并在日志和控制表中明确记录：`单据借贷不平(借方总额=X, 贷方总额=Y)，拒绝生成收款单`。

#### 3.6.3 补丁 3：明确业务闭环边界（收款单生成处于 UNAPP 状态）
- **风险背景**：财务可能误以为收款单生成后对应客户的原应收发票会自动核销结清；若未提前界定职责，上线后易引发纠纷。
- **控制标准**：文档正式声明：**本程序交付边界为“调用标准 API 创建有效收款单”，生成后的收款单处于 `UNAPP`（未核销）状态，客户原发票仍保持挂账**。后续由财务人员在 AR 界面核销对应发票，或由二期工程专项开发自动核销逻辑，本期不隐式处理发票 Apply。

#### 3.6.4 补丁 4：接口表索引驱动与主键集合更新优化
- **风险背景**：`CUX_HEC_GL_INTERFACE` 表上仅建有 `(PROCESS_STATUS, OU_CODE)` 和 `(ACCOUNTING_DATE, PERIOD_NAME)` 索引，**`SOURCE_REFERENCE` 列无索引**。若直接使用 `WHERE SOURCE_REFERENCE = :B1` 扫描或更新，接口表历史数据累积后每张单据都会引发全表扫描（FTS），导致请求严重超时甚至死锁。
- **控制标准**：
  1. **驱动走索引**：主抽取游标必须结合带索引的 `PROCESS_STATUS = 'COMPLETE'` 及可选的 `ACCOUNTING_DATE / PERIOD_NAME`，严禁纯按无索引列驱动；
  2. **主键批量操作**：在读取单据明细时，一次性收集整单对应的 `INTERFACE_ID` 主键集合（如存入 PL/SQL Table 或通过独立控制表关联），后续状态更新与快照写入全部基于 `INTERFACE_ID` 主键索引定位，杜绝无索引全表扫描。
  3. **必须新增索引（实测当前缺失）**：`CUX_HEC_GL_INTERFACE` 现有索引为 `PK(INTERFACE_ID)`、`U1(SOURCE_CODE, SOURCE_LINE_ID)`、`N1(PROCESS_STATUS, OU_CODE)`、`N2(PROCESS_GROUP_ID)`、`N3(ACCOUNTING_DATE, PERIOD_NAME)`，**没有 `SOURCE_REFERENCE` 索引**；而 §6.3.1 要求选单后按 `(OU_CODE, SOURCE_REFERENCE)` 重读整单，缺索引必然全表扫描。交付 `sql/release/add_cux_hec_gl_interface_n4_sqlplus.sql` 建 `CUX_HEC_GL_INTERFACE_N4(OU_CODE, SOURCE_REFERENCE)`，脚本幂等（先查 `ALL_INDEXES` 再建）。

#### 3.6.5 补丁 5：红字冲销与负数金额安全拦截
- **风险背景**：当费控对坏账核销进行冲回或调整时，可能推送负数金额（红字凭证）。Oracle EBS 标准 API `AR_RECEIPT_API_PUB.CREATE_CASH` **严禁金额 $\le 0$**，传入负数将直接抛出 `AR_RW_REC_AMOUNT_POSITIVE` 致命异常。
- **控制标准**：
  1. 游标与逻辑严密拦截：单据借方合计必须满足 $\sum \text{ENTERED\_DR} > 0$；
  2. 针对红字冲回单据（借方合计 $\le 0$），系统进行拦截阻断，控制表记录错误 `E`，并在日志明确引导：`红字坏账冲回单据不允许生成收款单，请在 AR 模块手工录入贷项凭单(Credit Memo)或反冲对应历史收款单`。

#### 3.6.6 补丁 6：单据内客户编码唯一性强校验
- **风险背景**：伪代码中使用 `MAX(TRIM(ATTRIBUTE2))` 取客户编码。若同一单据下不同分录行的客户编码不一致，`MAX` 会掩盖业务异常并随机匹配到一个客户，导致将坏账收款单错记到其他客户账下。
- **控制标准**：整单校验时，必须执行客户编码唯一性统计：
  $$\text{COUNT}(\text{DISTINCT TRIM}(T.\text{ATTRIBUTE2})) = 1$$
  若同一单据存在 2 个及以上不同客户编码，判定为分录客户冲突，立即阻断并记录：`同一单据存在多个不同客户编码，数据冲突拒绝处理`。

---

## 4. 系统技术架构与处理流转设计

### 4.1 数据流与范围

```text
HEC 完整单据 → CUX_HEC_GL_INTERFACE
    → GL 导入附带源行追溯标识 → 成功生成总账凭证及逐行引用
    → 按公司+单号获取控制行锁 → 核验整单凭证、主数据和防重
    → CREATE_CASH → 收款与控制表状态同事务提交
```

本期终点是**创建收款单**；后续发票核销、自动核销及完整财务闭环不在本期范围。

### 4.2 事务边界

- 候选筛选不持锁；每张单独锁控制行、重新读整单、核验凭证、创建收款并回写，同一事务提交，细节见 §6.3。
- 不用上游字段认领，不采用两小时超时强制抢占；异常会话由数据库回滚并释放行锁。并发程序互斥只是附加保护，不代替单据锁。
- 保留原 `RETCODE` 约定：正常 0、业务失败/人工核查 1、致命异常 2；待 GL 完成与锁忙需单独统计，不能伪报成功。

---

## 5. 并发程序与参数定义规范

### 5.1 可执行与并发程序定义

| 对象项 | 定义值 |
| :--- | :--- |
| **可执行名称 (Executable Name)** | `CUX_BAD_DEBT_TO_REC` |
| **可执行代码 (Short Name)** | `CUXBADDEBTREC` |
| **执行方法 (Execution Method)** | `PL/SQL 存储过程 (PL/SQL Stored Procedure)` |
| **执行文件名 (Execution File Name)** | `CUX_BAD_DEBT_TO_REC_PKG.MAIN`（`FND_EXECUTABLES.EXECUTION_FILE_NAME` 不带 schema 前缀，与注册脚本一致） |
| **并发程序名称 (Concurrent Program Name)** | `CUX:坏账计提生成收款单` |
| **并发程序短名 (Program Short Name)** | `CUX_BAD_DEBT_TO_RECEIPT` |
| **所属应用 (Application)** | `CUX (汉得客户化应用)`，`APPLICATION_ID = 20003` |
| **挂载请求组 (Request Group)** | `Receivables All`（`REQUEST_GROUP_ID = 97`，`APPLICATION_ID = 222`），与注册脚本一致 |
| **互斥方式** | 控制行 `SELECT ... FOR UPDATE NOWAIT`（§6.3）；`RUN_ALONE_FLAG = 'N'`，不使用"独占并发管理器"，避免阻塞其他请求 |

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

## 6. 核心实现契约（V1.2，待实施）

> 当前 `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck` 和注册脚本是 V1.1 基线，不包含本节新门禁，不能作为 V1.2 已实现的证据。以下为设计契约，不是可直接编译的包代码。

### 6.1 接口与责任划分

| 组件 | 职责与约束 |
| :--- | :--- |
| `CUX_EMS_GL_IMPORT.IMPORT_HEC_GL_INTERFACE` | 保持原 GL 业务、参数和事务行为；写入可追溯标识并保证日记账导入后可按源行定位凭证明细 |
| 收款控制表 | 用 `(OU_CODE, SOURCE_REFERENCE)` 非空唯一键管理单据状态、源系统、收款 ID、凭证核验结果、消息、时间及请求 ID；独立于 HEC 扩展字段 |
| `CUX_BAD_DEBT_TO_REC_PKG.MAIN` | 接收原五个参数；参数只用于选择候选单据，选中后重新读取整单全部行；逐单锁定、验证、创建、回写与汇总 |
| 凭证核验过程 | **L1（必做）**：按 §6.2 用 `PROCESS_GROUP_ID` 定位批次与凭证头，校验整单组织/账套/币种/期间/会计日期一致，并在候选凭证头内用借贷合计精确收敛到唯一凭证；**L2（可选）**：逐行查验行级标识与 `JE_LINE_NUM`。缺失、重复、金额冲突则阻断 |
| 历史核查 | 历史单独列清单，人工提供可复核的凭证证明；未经核验不生成、不重新导入总账 |

### 6.2 凭证追溯设计（分层：L1 单据级必做 / L2 行级可选）

> **2026-11-02 UAT 实证**：`GL_INTERFACE.REFERENCE21` 已被 `CUX_EMS_GL_IMPORT` 占用（写 `EMS_GL_L_ID`，`REFERENCE22/23/24` 亦占用）；`GL_IMPORT_REFERENCES` 只有 `REFERENCE_1..REFERENCE_10`，**不存在 `REFERENCE_21~30`**。原"写 `REFERENCE21` 再回溯凭证明细"的路径物理不可行，改为分层。

**L1 单据级凭证可证（本期必做，确定性优先）**

1. **证据链（不改 GL 导入包）**：`CUX_HEC_GL_INTERFACE.PROCESS_GROUP_ID` → `GL_JE_BATCHES.GROUP_ID` → `JE_BATCH_ID` → `GL_JE_HEADERS.JE_HEADER_ID`。该字段由 GL 导入程序回写（`L_GL_INTERFACE.GROUP_ID := V_GROUP_ID`），属确定性关联。
2. **多凭证头收敛（解决一 group 多批）**：`GL_JE_BATCHES.GROUP_ID` 在库中并不唯一（UAT 实测存在同 group 多 batch），因此**不得假设"仅命中一个 header"**，也不得用摘要文本 `LIKE` 猜测。收敛规则：
   - 先取该 group 下全部候选 `JE_HEADER_ID`；
   - 对每个候选计算 `SUM(GL_JE_LINES.ENTERED_DR)` 与 `SUM(GL_JE_LINES.ENTERED_CR)`；
   - 与单据源行 `SUM(ENTERED_DR)` / `SUM(ENTERED_CR)` 比对（容差 0.005），**恰好一个**候选匹配即放行；
   - 0 个匹配 → 置 `E`（凭证金额与源单不符）；≥2 个匹配 → 置 `E`（同金额多凭证，需人工核查），并记录全部候选 ID。
3. **禁止的匹配方式**：`GL_JE_LINES.REFERENCE_10` 实测为全 `NULL`、`DESCRIPTION` 为自由文本（实测形如 `FK<单号>-<事项>`），**不得**以 `REFERENCE_10` / `DESCRIPTION` 的 `LIKE` 作为放行依据；亦不得按批次名、凭证名称或摘要猜测单据。
4. **单据级放行条件（须全部满足）**：整单源行 `PROCESS_STATUS = 'COMPLETE'`；`PROCESS_GROUP_ID` 非空且同单一致；候选 header 经第 2 条收敛为唯一；凭证头与凭证行实际存在；账套、币种、期间、会计日期一致。
5. **实测基线**：UAT 6 张 `COMPLETE` 单据当前为 1 单 1 group（`PROCESS_GROUP_ID` 与 `SOURCE_REFERENCE` 1:1），金额精确匹配（例 `YT260700024` → `GROUP_ID 4422113` → `JE_BATCH_ID 5602136` → `JE_HEADER_ID 5108832`，源行借方 5078.85 = 凭证行 5078.85）。**该 1:1 属当前样本观察，不是约束**，多单同批与拆批场景须在 UAT 专项构造验证。
6. **阻断边界**：`NEW/PENDING` → 置 `W`（等待凭证），不影响其他单据；已 `COMPLETE` 但查无凭证、金额不符、多候选无法收敛、凭证被删除 → 置 `E` 并记录原因。
**L2 行级唯一追溯（可选增强，需专项改造）**

7. 现状约束：`GL_IMPORT_REFERENCES.REFERENCE_1~10` 已被占用（实测 `_1`=行号、`_2`=批号、`_3`=批次流水、`_4`=`GROUP_ID`、`_10`=说明）；导入 SQL 对 `REFERENCE3` 使用 `MAX()` 聚合，行级唯一值会被折叠；`REFERENCE21~30` 不落该表。
8. 可行候选：`REFERENCE6~9`（导入包当前仅 `NULL REFERENCE6..9` 占位）。改造须同时满足：① 写入命名标识（如 `HEC_BDR_V1:<INTERFACE_ID>`）；② 从 `GROUP BY` / `MAX()` 聚合中移出，改为逐行赋值；③ 端到端实测证明"一行源数据 → 一条 `GL_IMPORT_REFERENCES.REFERENCE_6~9`"。
9. 放行策略：L2 未完成前，方案以 **L1 单据级**结论放行；L2 完成后作为增强校验，不改变 L1 判定。用户要求的是**生成凭证**，不是必须已过账；是否额外要求过账另行确认。
10. 历史单据：改造前导入的行没有行级标识，按 L1 单据级核验；无法证明的单据人工核对，禁止自动重导 GL 或按模糊条件兜底。

### 6.3 单据事务与处理顺序

1. 以 `(OU_CODE, SOURCE_REFERENCE)` 为单据键，禁止任一为空；同键 `SOURCE_CODE` 必须唯一且非空，客户、币种、会计日期、期间必须各自唯一且非空。`ATTRIBUTE1` 必须为目标类型；原借方合计规则不变。先以参数选单，再无参数裁剪地读取整单借贷行。
2. 在独立初始化事务插入并提交 `N` 控制行，提交中不得包含收款操作；并发首次插入遇唯一键冲突则读取现有行，唯一索引竞争可能等待，必须有超时/中断处理。处理事务逐单 `SELECT ... FOR UPDATE NOWAIT` 锁已存在控制行，锁忙即跳过；锁保持至单据提交或回滚，不提交中间认领、不按时间抢占。失败回滚到**获取锁之后**的保存点，再写失败状态并提交。
   **状态迁移规则（唯一合法路径）**：`N` → 校验通过 `S`；`N` → 凭证未就绪 `W`（写 `WAIT_REASON`、`WAIT_SINCE`，不把"凭证未生成"记成错误）；`W` → 下次重跑且凭证就绪 `S`；`N`/`W` → 任一硬校验失败 `E`（写 `PROCESS_MESSAGE`，`WAIT_REASON` 置空）；`S` 不再回退，需重建必须人工改状态并留痕。禁止跳过 `W` 把"凭证未生成"直接记为 `E`。
3. 锁内重新读取完整行集、校验源数据快照与完结契约、按 §6.2 执行 **L1 单据级**凭证核验（L2 完成后追加行级校验）；重跑成功单时将当前源行与成功快照逐行双向比较，发现新增、删除或内容变化则报警并人工处理，不只凭旧状态跳过。锁不能阻止源系统插入新行，源单据完结契约是前置条件。
4. 核对现有同号收款的组织、来源归属、客户、币种、金额、收款方法、反冲和条数。来源归属只能通过已验证的控制记录或经授权人工确认的可审计证据证明，不能仅凭单号推断；唯一且全匹配时关联既有 ID。不匹配、无法证明归属、多张或已反冲时阻断。源单号超过目标 `RECEIPT_NUMBER` 字节容量或为空时阻断；不改号、不截断。
5. 校验有效客户和当前 OU 的有效 `BILL_TO` 地点；主地点优先，否则按确定排序取有效地点。收款方法及银行账户以已确认的精确映射选择，币种和组织一致，匹配结果必须唯一；配置缺失或歧义时阻断。GL/AR 打开期间和外币汇率按 §3 校验。
6. 设置 EBS 用户及多组织上下文，调用 `AR_RECEIPT_API_PUB.CREATE_CASH`，显式 `P_ORG_ID`、`P_COMMIT => FND_API.G_FALSE`；验证 API 在目标版本无内部提交，记录全部 `FND_MSG_PUB` 消息。成功后在同一事务写控制表的收款 ID 和成功状态，统一 `COMMIT`；失败回滚当前单据、记录错误再提交。取得 `SQLERRM` 到 PL/SQL 变量后再用于 DML。
7. 控制表唯一键和行锁只保护**本程序及遵循同一锁协议的调用方**；其他手工/外部渠道不受此锁约束。上线前必须核实所有创建渠道、标准 API 的并发行为并以双会话测试；无法证明时保留为上线阻断，不声称全系统强幂等。
8. 统计成功、等待、锁忙、失败及人工核查数量；有业务错误返回 WARNING，系统致命错误返回 ERROR。日志不泄露敏感报文。

---

## 7. 异常场景处置矩阵

| 场景 | V1.4 处理规范（含 6 大防呆与多单碰撞消解） |
| :--- | :--- |
| **GL 凭证未生成 (状态为 NEW/PENDING)** | 置控制状态 `W`（等待凭证），输出友好提示，计入等待数，整体返回 NORMAL (0)，不误报业务错误 |
| **PROCESS_GROUP_ID 同批包含多单** | 必须由 `GROUP_ID + SOURCE_REFERENCE` 双重穿透收敛定位单据凭证行，金额匹配则放行，彻底消解误报 |
| **单据借贷不平衡**（丢行或金额不等，补丁 2） | 汇总整单借贷金额，若 $\|\\sum \\text{DR} - \\sum \\text{CR}\| \\ge 0.005$ 立即阻断并标 `E`，禁止残缺单据入 AR |
| **红字负数坏账冲销**（借方合计 $\le 0$，补丁 5） | 阻断报错并标 `E`，提示财务改走 AR 贷项凭单(Credit Memo)或手工反冲原收款单 |
| **同一单号内多客户编码冲突**（补丁 6） | 校验 $\\text{COUNT(DISTINCT ATTRIBUTE2)}=1$，多客户则阻断报错，严禁 `MAX()` 模糊匹配 |
| **收款单生成后发票核销责任**（补丁 3） | 收款单状态为 `UNAPP`，原应收发票保持挂账，由财务在 AR 界面核销或二期专项开发，避免扯皮 |
| **接口表全表扫描性能隐患**（补丁 4） | 驱动游标走已建立的索引列，更新控制表和快照全部基于 `INTERFACE_ID` 主键，严禁无索引 FTS |
| 历史行缺少可验证的追溯标识 | 隔离人工核对；不得自动重导 GL 或按模糊名称关联 |
| 同单号已有有效收款 | 仅在来源归属、组织、客户、币种、金额和收款方法均可核实且唯一一致时关联；否则人工核查 |
| 同号仅存在反冲、存在多张或状态异常 | 阻断并告警，不自动重建；重建或命名规则须另经业务确认 |
| 主数据缺失、多候选、账户不符或期间关闭 | 记录准确原因；不以任意排序/模糊匹配代替确认 |
| 收款 API 或回写失败 | 同一事务回滚当前单据；写入错误记录并提交，不影响其他单据；记录完整消息栈 |
| 并发锁忙、进程中断或提交结果不明 | 锁忙跳过并下次重试；异常退出由数据库释放事务锁；提交结果不明先核对状态和实物，不盲目重建 |
| 超长单号或空单号 | 单号大于目标列字节上限、为空或组织为空均阻断；禁止静默截断、吞掉或自动改号 |

---

## 8. 实施部署与测试验证方案

### 8.1 前置条件和上线门禁

1. 明确 HEC 单据行集完整性的来源契约：同单所有行一次完整提交且完成后不再追加，或提供可验证的完结标记；**无此契约不得自动生成**。迟到行、修改或撤销需告警和人工核对，不自动补款。
2. 追溯门禁按 §6.2 分层验收：**L1 单据级**用 `PROCESS_GROUP_ID → GL_JE_BATCHES → GL_JE_HEADERS` 验证（UAT 已实证 12/12 命中，为本期放行依据）；**L2 行级**仅在改造 `REFERENCE6~9` 并移出聚合后另行验收。`GL_INTERFACE.REFERENCE21` 已被现有导入占用、`GL_IMPORT_REFERENCES` 不存在 `REFERENCE_21~30`，**禁止再按该路径设计**；不得用 `COMPLETE` 或批次名猜测降级放行。
3. 各公司、币种的收款方法、唯一银行账户、目标中转科目、有效客户及地点、期间和外币汇率应由主数据负责人确认。目标值集按名称回查，禁止跨环境照搬 ID。
4. 新建控制表、改造 `CUX_EMS_GL_IMPORT.IMPORT_HEC_GL_INTERFACE` 和收款包；当前仓库 V1.1 包与注册脚本**尚未实现 V1.2**，不得按 V1.2 宣布可上线。
5. 按项目 Git 门禁先完成分支提交、合并和推送，再执行数据库编译；本设计评审不执行任何数据库写入。上线前确认既有旧版并发程序不会与新版并行运行。

### 8.2 交付与部署顺序

1. 交付物（均须入库）：控制表 `table/CUX_BAD_DEBT_REC_CTRL.sql`、源行快照表 `table/CUX_BAD_DEBT_REC_LINE.sql`、对外视图 `view/CUX_BAD_DEBT_REC_V.sql`、接口表索引脚本 `sql/release/add_cux_hec_gl_interface_n4_sqlplus.sql`、收款包 `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（V1.3 实现）、并发注册/禁用脚本 `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql`（V1.3 包体就绪前保持 `ENABLED_FLAG='N'`）、历史核查脚本、回滚脚本 `sql/rollback/rollback_cux_bad_debt_rec_sqlplus.sql`；表、包及发布脚本按项目目录和编译清单管理，并登记 `compile/objectslist.cfg`。
2. 完成目标环境对象、字段及引用权限检查，先部署控制表，再按依赖编译总账导入包与收款包，最后注册或启用并发程序；变更、回滚须保留已有凭证及收款记录，不做自动删除。
3. 编译后回查 `ALL_OBJECTS`、`ALL_ERRORS`，验证并发程序的参数、请求组与互斥配置；先在 UAT 完成 §8.3，满足门禁后再按生产发布规范操作。

### 8.3 验收测试矩阵

| 编号 | 场景 | 预期 |
| :--- | :--- | :--- |
| T01 | GL 未导入或失败 | 无收款；记录等待/失败，不得因期间打开而放行 |
| T02 | 同批多单，仅其他单有凭证 | 当前单无完整逐行凭证引用时不创建 |
| T03 | 本单全部有效行均有唯一凭证明细引用 | 期间及主数据有效时创建一张收款单，金额为借方合计；只完成生成，不执行核销 |
| T04 | 指定 UAT 示例 `YT261100001` | 先生成并核验该单凭证，再验证金额 111、客户 `000015`、公司 100；原始 `NEW` 样本不得直接生成 |
| T05 | 同单多客户/币种/日期、空值、零金额或借贷不平 | 单据阻断并记录原因，无收款 |
| T06 | 同单号跨公司、不同来源或多期间 | 严格按业务键隔离；字段冲突阻断；参数不得截断单据行集 |
| T07 | 两请求同时处理，含锁持有超过 2 小时 | 同一业务键最多一个执行者进入 API；不得因超时抢占仍持锁的请求 |
| T08 | API 返回失败、异常退出及提交结果不明 | 原事务回滚或实物/状态原子成功；重跑先核对实物，不重复创建 |
| T09 | 同号无关联、金额/客户/方法不符、多张、已反冲 | 不误标成功、不自动重建；人工核对 |
| T10 | 上游 `ATTRIBUTE3~8` 有值 | 原始字段保持原样；收款状态只写独立控制表 |
| T11 | 无有效 BILL_TO、多银行账户或关闭期间 | 阻断并提示具体问题；无随机选择 |
| T12 | 收款单号 30 / 31 字节及空单号 | 30 字节内按原号处理；超限或为空明确阻断，不截断 |
| T13 | 历史凭证无引用、引用重复、不同账套、金额不符或凭证被删除 | 均阻断；必须提供可复核证据后人工处置 |
| T14 | 重跑已成功单、追加迟到行 | 已成功单不重复创建；源行集变化触发告警和人工核对 |
| T15 | 外币及汇率缺失 | 只有业务确认汇率来源且与 GL 核对一致才执行，否则阻断 |
| T16 | 追溯链与回滚演练（L1 必做，L2 完成后补行级） | L1：单据能经 `PROCESS_GROUP_ID` 收敛到唯一凭证头且金额一致；L2：每个源 `INTERFACE_ID` 可唯一定位 `JE_LINE_NUM`；故障回滚后无孤儿收款或误成功状态 |
| T17 | 借贷不平衡单据（借方 100，贷方 90 或无贷方） | 借贷平衡门禁拦截并记录状态 `E`，拒绝生成收款单，日志清晰指出差异金额 |
| T18 | 红字负数坏账冲销（借方合计 $\le 0$） | 拦截报错并记录 `E`，日志明确引导手工在 AR 录入贷项凭单或反冲原单 |
| T19 | 同一单据内分录行出现不同客户编码 | 唯一性校验拦截并报错 `E`，提示客户冲突，杜绝错账风险 |
| T20 | 接口表主键集合更新与索引性能验证 | 验证单据处理全流程基于 `INTERFACE_ID` 主键及有效索引驱动，无全表扫描 (FTS) 瓶颈 |
| T21 | L1 单据级凭证核验（`PROCESS_GROUP_ID + 单号穿透`） | 同批多单共享同一 `GROUP_ID` 时，由单号精确穿透到本单凭证行；金额匹配放行，无凭证置 `W`，金额不符置 `E`，彻底消解误报 |
| T22 | L2 行级追溯改造（`REFERENCE6~9`） | 改造后端到端证明"一行源数据 → 一条 `GL_IMPORT_REFERENCES.REFERENCE_6~9`"；未改造时不影响 L1 放行 |

---

## 9. 附录：V1.1 实测取证与历史修订清单

> 本附录保留历史取证与 V1.1/V1.2 设计记录；其中已实现、认领、反冲重建及测试结论均仅指 V1.1/V1.2，不得覆盖 V1.3 正文。历史 PROD 数据未在本轮重新核验。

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
| 2 | `AR_RECEIPT_API_PUB.CREATE_CASH` 共 51 个参数，含 `P_ORG_ID`、`P_COMMIT`（默认 `N`）、`P_ATTRIBUTE_REC`（IN） | 参数存在不等于包体已经编译通过；本轮未编译 | V1.2 显式传 `P_ORG_ID`、`P_COMMIT => FND_API.G_FALSE` 并验证事务行为 |
| 3 | `AR_RECEIPT_METHODS` **无 ORG_ID**；`AR_RECEIPT_METHOD_ACCOUNTS_ALL` 无币种列，`ORG_ID` 可空 | V1.0 的关联口径不完整 | 方法按全局表匹配，组织与币种落在 `ARMA` / `CE_BANK_ACCOUNTS` |
| 4 | `AR_CASH_RECEIPTS_ALL` 无 `(RECEIPT_NUMBER, ORG_ID)` 唯一约束，PROD 有 3854 组重复单号、44 张 `YT%` 单（16 张反冲） | 幂等不能依赖数据库 | 改聚合查询 + 反冲过滤 |
| 5 | 2026-11 期间：UAT `AR=N`/`SQLGL=F`；PROD `AR=N` | 直接调用 API 必失败 | 新增 `CHECK_PERIOD` 前置校验 |
| 6 | `CUX_OU_SHORT_CODE`、`FND_DATE_PERIOD` 值集不存在；存在 `CUX_OPERATING_UNITS`、`CUX_GL_PERIOD_NAME`、`CUX_STANDARD_DATE` | 并发程序注册会失败 | 替换值集，`P_OU_CODE` 改 VARCHAR2 |
| 7 | `100_虚拟_应收总账中转` = `RECEIPT_METHOD_ID 14019`，CNY 账户 `10580`（`PRIMARY_FLAG='N'`）；`123`/`137` 各有 2 个 CNY 账户 | 账户定位有歧义 | 三级排序 + 留痕日志 |
| 8 | `CUX_COMMON_UTL.LOG_MSG(P_MSG, P_PACKAGE_NAME, P_FUNCTION_NAME, P_LOG_ID)` 存在且 VALID | 可满足日志规范 | 包内统一走该接口 |

### 9.3 V1.1 缺陷修复对照表（历史，不代表 V1.2 已落地）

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

### 9.4 V1.1 交付物清单（历史）

| 类别 | 文件 |
| :--- | :--- |
| 包体 | `pkg/CUX_BAD_DEBT_TO_REC_PKG.pck`（Spec + Body，未实现 V1.2） |
| 注册脚本 | `sql/release/register_cux_bad_debt_to_rec_sqlplus.sql`（V1.1） |
| 设计文档 | 当前文件为 V1.3；V1.1/V1.2 保留在 Git 历史 |

### 9.5 V1.1 测试矩阵（历史，已被 §8.3 取代）

V1.1 曾以接口扩展字段判断成功、允许反冲后自动重建；上述验收口径不适用于 V1.2。2026-11 期间状态是当时的取证快照，执行前必须重新查询，禁止仅为测试擅自打开生产期间。

### 9.6 V1.3 复审实证（2026-11-02，UAT 只读）

| # | 实测结论 | 影响 | 本版处置 |
| :-- | :--- | :--- | :--- |
| 1 | `CUX_EMS_GL_IMPORT.pck` 已写 `L_GL_INTERFACE.REFERENCE21 := C.EMS_GL_L_ID`，`REFERENCE22/23/24` 亦占用（`EMS_GL_ID` / `EMS_GL_NUM` / `GROUP_ID`） | 写 `HEC_BDR_V1:<INTERFACE_ID>` 会覆盖现有集成字段 | 放弃 `REFERENCE21` 路径 |
| 2 | `GL_IMPORT_REFERENCES` 仅有 `REFERENCE_1..REFERENCE_10`，**不存在 `REFERENCE_21~30`** | `REFERENCE21` 不进入凭证明细，追溯链断开 | 改为 L1 单据级 + L2 行级分层 |
| 3 | `GL_IMPORT_REFERENCES` 实测取值：`_1`=行号、`_2`=批号、`_3`=批次流水、`_4`=`GROUP_ID`、`_10`=说明；导入 SQL 对 `REFERENCE3` 用 `MAX()` 聚合 | `REFERENCE1~10` 基本占满，行级值会被折叠 | L2 候选收敛为 `REFERENCE6~9`，并要求移出聚合 |
| 4 | `CUX_HEC_GL_INTERFACE.PROCESS_GROUP_ID` 已回写，12/12 行唯一命中 `GL_JE_BATCHES.GROUP_ID → JE_BATCH_ID → GL_JE_HEADERS`（6 张 `COMPLETE` 单据全部定位到唯一 `JE_HEADER_ID`，状态 `P`） | 存在**不改导入包**即可用的确定性单据级证据链 | 定为 L1 必做放行依据（§6.2） |
| 5 | `AR_CASH_RECEIPTS_ALL.RECEIPT_NUMBER` = `VARCHAR2(30)` | 源列 100 字节，超限须阻断 | 保留 §3.1 的 30 字节门禁 |
| 6 | `AR_RECEIPT_METHODS` 无 `ORG_ID`；`AR_RECEIPT_METHOD_ACCOUNTS_ALL` 无币种列、`ORG_ID` 可空 | 方法为全局表，组织与币种落在 `ARMA` / `CE_BANK_ACCOUNTS` | 维持 §3.2 口径 |
| 7 | 仓库 `origin/main` 仍为 V1.1 包体，写 `ATTRIBUTE3~8`；本文档 §2.2 明确该段不得占用 | 误部署会覆盖 HEC 字段 | V1.1 包体与注册脚本已加废弃标识，注册脚本 `RUN_ALONE_FLAG` 改 `N` |
