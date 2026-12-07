# 《CUX_ERP贷项发票反冲生成0金额付款》详细技术设计文档

| 文档版本 | 创建/修订日期 | 编写人 | 当前状态 | 适用项目 |
| :--- | :--- | :--- | :--- | :--- |
| **V1.2** | 2026-12-07 | echizen_hua | 全部口径已定稿（单法人唯一多币种虚拟银行方案），可直接开分支开发 | 新费控系统项目 / EBS AP 计提费用自动虚拟支付 |

> **V1.2 定稿修订说明（2026-12-07 最终确认）**
> 1. **一法人一户多币种统一命名（不加币种后缀）**：无论是境内法人还是海外法人外币发票，均严格按统一命名规则 **`<公司编码>虚拟银行-应付总账中转`** 查找与自动新建（**不拼接 `_USD` 等币种后缀**）；新建账户币种取**账套本位币**，并默认开启 `MULTI_CURRENCY_ALLOWED_FLAG='Y'`、`PAYMENT_MULTI_CURRENCY_FLAG='Y'`、`ZERO_AMOUNT_ALLOWED='Y'`（参照标杆 `100虚拟银行-应付总账中转` 实测支持 `EUR/JPY/USD` 100% 过账）。
> 2. **老非标准名账户严格新建**：不兼容 `604` 错别字、`190/269/611/614/623/624` 漏「银行」二字及合建户，未命中严格名称即自动按 `<公司编码>虚拟银行-应付总账中转` 新建标准户。
> 3. **既有标准户缺失标志自动补开（情形 D）**：实库核验有 25 个既有标准户未勾选多币种付款或 `ZERO_AMOUNT_ALLOWED='N'`（如 `103/126/128/149/168/607/609` 等），因同分行不能重建同名户，程序在满足门禁时通过官方 `CE_BANK_PUB.UPDATE_BANK_ACCT` 单向安全补开缺失标志并审计留痕。
> 4. **沿用 V1.1 已确认口径**：兼容 `MIXED`、强制 `APPROVED` + 无暂挂（不强制入账）、`PAYMENT_TYPE_FLAG='Q'`、新建 `CUX_ERP_CREDIT_ZERO_PAY_LOG` + `CUX_ERP_CREDIT_ZERO_PAY_V`。
>
> **实库取证基线**：本文档全部表结构、索引、值集、虚拟银行四层结构（`CE_BANK_ACCOUNTS` / `CE_BANK_ACCT_USES_ALL` / `CE_GL_ACCOUNTS_CCID` / `CE_PAYMENT_DOCUMENTS`）、`CE_BANK_PUB` 源码、73 个 OU 科目与 COA 配置、单据序列、会计过账及上下游联动结论，均已于 **2026-12-07** 通过只读 SQL 在 **PROD（`PROD / ebsdb / PRODCDB / APPS`）** 与 **UAT（`UAT / erpuatdb / UATCDB / APPS`）** 双库实测核验。

---

## 1. 业务背景、需求范围与设计原则

### 1.1 业务背景与实景样本

在月末/日常核算中，财务人员直接在 Oracle EBS 应付模块（AP）手工录入**计提费用应付发票**（正数发票），并在次月或业务实际结算时手工录入对应的**反冲计提费用应付发票**（负数发票）。目前两张正负发票挂在供应商往来账上，财务必须手工逐笔进入「付款工作台」创建 0 金额虚拟付款将正负两张发票对冲清账，人工操作耗时且易漏账或选错虚拟银行、付款日期。

为实现该场景的自动化清账，明确业务约定如下：

1. **正数计提发票**：财务手工在 ERP 录入应付发票（类型 `STANDARD` 或 `MIXED` 且金额 `> 0`），发票编号统一以 **`JT`** 开头（如 `JTZZT260810`）。
2. **负数反冲发票**：财务手工在 ERP 录入反冲应付发票（类型 `CREDIT` 或 `MIXED` 且金额 `< 0`），发票编号为**原正数发票编号拼接 `-1`**（如 `JTZZT260810-1`）。
3. **自动 0 金额虚拟支付**：ERP 开发并发程序 **`《CUX_ERP贷项发票反冲生成0金额付款》`**，自动识别成对的 `JT%` 正数发票与 `JT%-1` 反冲负数发票，生成一张 **0 金额付款单**将正负发票全部待付余额对冲清零：
   - **付款银行账户**：严格按规则定位当前业务实体（OU/账套）唯一的虚拟银行 **`<公司编码>虚拟银行-应付总账中转`**（**不加币种后缀**，支持本位币与外币多币种支付）；若未找到，则参照其他标杆法人（如 `100虚拟银行-应付总账中转`）同结构自动创建本位币多币种银行账户、OU 使用权限、中转科目（`291104`）与付款文档；
   - **付款日期与付款 GL 日期**：取**反冲负数发票（贷项通知单）的 GL 日期**（`AP_INVOICES_ALL.GL_DATE`）。

#### 业务实景样本（PROD 实库还原）

截图对应的历史手工对冲样本在 PROD 实库数据如下（新规则仅变更发票编号前缀与 `-1` 后缀，其余 EBS 业务形态完全一致）：

| 角色 | 业务实体 | INVOICE_ID | 实库样本号（新规示例号） | 发票类型 | 来源 (`SOURCE`) | 发票日期 | GL 日期 | 金额 (CNY) | 验证状态 | 付款状态 |
| :--- | :--- | :---: | :--- | :--- | :--- | :---: | :---: | ---: | :---: | :---: |
| 正数计提发票 | `102` 奥迪玩具 (`125`) | `2477487` | `ZZT260810`（`JTZZT260810`） | `STANDARD` | `Manual Invoice Entry` | `2026-08-31` | `2026-08-31` | `300,000.00` | `APPROVED` | `Y` |
| 负数反冲发票 | `102` 奥迪玩具 (`125`) | `2521444` | `ZZT260901`（`JTZZT260810-1`） | `CREDIT` | `Manual Invoice Entry` | `2026-09-14` | `2026-09-14` | `-300,000.00` | `APPROVED` | `Y` |

对应的 0 金额付款实库记录（`AP_CHECKS_ALL` / `AP_INVOICE_PAYMENTS_ALL`）：

| 字段 | 实库样本值（手工付款） | 本程序落库口径 |
| :--- | :--- | :--- |
| `CHECK_ID` / `CHECK_NUMBER` | `3492357` / `490` | `AP_CHECKS_S.NEXTVAL` / `CUX_AP_CHECK_NUMBER_S.NEXTVAL` |
| `PAYMENT_TYPE_FLAG` / `STATUS_LOOKUP_CODE` | `M`（人工） / `NEGOTIABLE` | **`'Q'`（快速，已确认沿用系统虚拟支付惯例）** / `'NEGOTIABLE'` |
| `AMOUNT` / `CURRENCY_CODE` | `0` / `CNY` | `0` / 发票币种 |
| `CHECK_DATE` / `AIP.ACCOUNTING_DATE` | `2026-09-14` / `2026-09-14` | 严格取反冲负数发票 `GL_DATE` |
| `CE_BANK_ACCT_USE_ID` / `BANK_ACCOUNT_NAME` | `10474` / `102虚拟银行-应付总账中转` | 严格匹配（缺失时自动生成同结构账户） |
| `PAYMENT_METHOD_CODE` / `PAYMENT_DOCUMENT_ID` | `EFT` / `190` | 沿用正数发票付款方法与虚拟银行付款文档 |
| `DOC_CATEGORY_CODE` / `DOC_SEQUENCE_VALUE` | `EFT PAY` / `2609200211` | 100% 取有效单据序列号（绝不为空） |
| 付款明细行 | `3363994` (`+300,000`) + `3363995` (`-300,000`) | 共享 `ACCOUNTING_EVENT_ID`，由标准创建会计科目过账 |

### 1.2 与既有《CUX_HEC贷项发票反冲生成0金额付款》的核心差异

仓库中已上线运行面向费控（HEC）的 `CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG`（并发程序 `CUXHECPCKCREDITZEROPAYMENT` / `CUX_HEC贷项发票反冲生成0金额付款`）。本次新程序与既有 HEC 程序职责边界严格隔离，差异如下：

| 对比维度 | 既有程序：`CUX_HEC贷项发票反冲生成0金额付款` | 本次新程序：`CUX_ERP贷项发票反冲生成0金额付款` |
| :--- | :--- | :--- |
| **业务来源** | 费控系统推送至接口表 `CUX_REIMB_INVOICE_H` (`SOURCE='N_HEC'`) | 财务手工在 ERP 发票工作台录入（`AP_INVOICES_ALL.SOURCE='Manual Invoice Entry'`） |
| **发票类型范围** | 费控 `CREDIT` / `EXPENSE REPORT` 反冲发票 | 正数 `STANDARD`/`MIXED` (`>0`) + 负数 `CREDIT`/`MIXED` (`<0`) |
| **正负关联依据** | 接口表 `CUX_REIMB_INVOICE_H.ATTRIBUTE3` 显式存放原正数发票号 | 发票编号规则推导：负数号 `JT%-1` 剥离 `-1` 后在**同 OU + 同供应商**下匹配正数号 `JT%` |
| **发票验证门禁** | 依赖费控导入链路 `INT_STATUS='COMPLETE'`（未显式复查手工暂挂） | **强制校验**正负两张发票均为 `APPROVED`（已验证）、无未解除暂挂、审批状态合法 |
| **状态回写载体** | 回写 `CUX_REIMB_INVOICE_H.CREDIT_ZERO_PAY_STATUS/MSG` | 写入独立控制日志表 `CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG` + 查询视图（不污染标准表） |
| **防重打标上下文** | `AP_CHECKS_ALL.ATTRIBUTE_CATEGORY = 'CUX_HEC_CREDIT_ZERO_PAYMENT'` | `AP_CHECKS_ALL.ATTRIBUTE_CATEGORY = 'CUX_ERP_CREDIT_ZERO_PAYMENT'`（严格隔离） |
| **虚拟银行获取** | 查找失败直接报错 | **严格匹配指定命名规则；缺失时参照标杆法人同结构自动创建四件套（并发加锁+审计留痕）** |
| **防死锁与冻结行保护** | 先锁负数再锁正数；按非冻结合计校验 | 按 **`INVOICE_ID ASC, PAYMENT_NUM ASC`** 升序加锁防死锁；阻断含冻结行发票；全量重查计划行再置头状态 `'Y'` |
| **独立包体** | `APPS.CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG`（保持不动） | 新建 `APPS.CUX_ERP_CREDIT_ZERO_PAY_PKG`（零侵入 HEC 主链路） |

### 1.3 本期范围与交付物清单

| 维度 | 明确范围 |
| :--- | :--- |
| **本期实现** | 1. 扫描 ERP 手工录入的 `JT%` 正数发票（`STANDARD`/`MIXED`）与 `JT%-1` 反冲负数发票（`CREDIT`/`MIXED`）并成对校验；<br>2. 严格按指定规则定位账套虚拟银行与付款文档；若缺失则参照标杆法人同结构自动创建银行账户、OU 使用权限、GL 科目组合（`291104`）与付款文档；<br>3. 生成单据序列号、创建 AP 0 金额付款头/历史/付款行与会计事件、更新正负发票状态并落盘独立日志表；<br>4. 支持**预检演练（Preview，零写库）**、单张补跑与全账套定时批跑。 |
| **本期不做** | 1. 不自动运行标准「创建会计科目（Create Accounting）」（由 EBS 既有定时会计请求统一过账）；<br>2. 不自动验证未验证的手工发票、不自动解除发票暂挂、不自动撤销预付款核销；<br>3. 不修改 `CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG`、`CUX_REIMB_PAY_TO_REC_PKG` 及 `CUX_AP_PAYMENT_TO_HFM_PKG` 等既有代码；<br>4. 不支持正负发票金额不等的部分核销、不支持不同供应商/跨 OU/不同汇率外币对冲、不支持一正多负（如 `-2`）；<br>5. 不自动为老 11 段 COA 架构的 `20` 法人建户（该法人无 `291104` 科目值）。 |

#### 规划交付物清单

| 类别 | 文件路径 | 说明 |
| :--- | :--- | :--- |
| 设计文档 | `docs/CUX_ERP贷项发票反冲生成0金额付款_详细设计文档.md` | 本文档（V1.2 定稿） |
| 控制日志表 DDL | `table/CUX_ERP_CREDIT_ZERO_PAY_LOG.sql` | 独立记录处理状态、错误信息、付款追踪、自动建户留痕与重试次数（含序列、索引、同义词） |
| 查询视图 DDL | `view/CUX_ERP_CREDIT_ZERO_PAY_V.sql` | 供财务/运维按公司、期间、发票号、自动建户标识查询结果与报错原因 |
| 核心 PL/SQL 包 | `pkg/CUX_ERP_CREDIT_ZERO_PAY_PKG.pck` | 独立业务包（Spec + Body，不含 `EDITIONABLE`） |
| 并发程序注册脚本 | `sql/release/register_cux_erp_credit_zero_pay_sqlplus.sql` | 幂等注册可执行、并发程序、5 个参数 DFF、请求组挂载及起始日期 Profile |
| 回滚脚本 | `sql/rollback/rollback_cux_erp_credit_zero_pay_sqlplus.sql` | 清理包、视图、并发定义与控制表（**严禁**放入 `compile/code/sql/`） |
| 自动安装副本 | `compile/code/package/` 与 `compile/code/sql/` | 按 `compile/init.md` 规范同步三副本（含 `compile/objectslist.cfg`） |

---

## 2. 总体架构与核心数据流

> **关键设计次序**：所有发票门禁（G1~G6）与 AP 会计期间校验均**前置**于虚拟银行自动建户之前——只有一对正负发票 100% 满足支付条件、即将落库付款时，才会在查无银行时触发自动建户，彻底杜绝因异常票/关期票建出垃圾银行账户。

```mermaid
flowchart TD
    A["财务手工在 ERP 录入正数计提发票<br/>(STANDARD/MIXED, AMT > 0, INVOICE_NUM LIKE 'JT%')"] --> B["财务手工在 ERP 录入反冲负数发票<br/>(CREDIT/MIXED, AMT < 0, INVOICE_NUM = 原号 || '-1')"]
    B --> C["财务完成两张发票验证 (APPROVED)<br/>且无未解除暂挂"]
    C --> D["并发程序触发:<br/>CUX_ERP贷项发票反冲生成0金额付款<br/>(定时批跑 / 单公司 / 单张 / 预览演练)"]
    D --> E["候选扫描 (走 AP_INVOICES_N6 前缀索引)<br/>筛选未付清且未取消的 Manual JT%-1 负数发票"]
    E --> F{"逐对处理<br/>(SAVEPOINT 事务隔离)"}
    F --> G["1. 解析原正数号 + 按 (ORG_ID, VENDOR_ID) 配对<br/>2. 复用 INIT_AP_RESP_CONTEXT 初始化 OU/MOAC<br/>3. 按 INVOICE_ID ASC 升序 FOR UPDATE NOWAIT 锁计划行"]
    G --> H{"4. 六大前置门禁 G1~G6 + 外币汇率<br/>+ 校验反冲 GL_DATE 对应 AP 期间='O'(排除调整期)"}
    H -- "任一不满足" --> I["ROLLBACK TO SAVEPOINT<br/>自治事务写 LOG 表 STATUS='E' + 明确原因<br/>继续下一对"]
    H -- "全部通过" --> J{"5. 严格规则查找账套虚拟银行三件套<br/>(CBA + CBAU AP启用 + CPD有效)"}
    J -- "命中唯一账户" --> M{"P_PREVIEW_ONLY = 'Y' ?"}
    J -- "同级多条冲突" --> I
    J -- "未命中或半残缺" --> K{"P_PREVIEW_ONLY = 'Y' ?"}
    K -- "是 (预览模式禁止建户)" --> L["只读预检 291104 科目/LE/序列<br/>输出 AUTO_CREATE_REQUIRED，零 DML 回滚"]
    K -- "否 (正式执行)" --> K2["6. 自治事务 + DBMS_LOCK(单OU) 串行锁 + Double-Check<br/>分级自动建户/补全:<br/>A 全套新建本位币多币种户 / B 补建 CBAU+CCID<br/>C 仅补 CPD / D 补开多币种与0金额标志<br/>记录 AUTO_CREATED_BANK_FLAG='Y'"]
    K2 -- "建户失败" --> I
    K2 -- "建户成功" --> M
    M -- "是 (预览模式)" --> L2["ROLLBACK TO SAVEPOINT<br/>输出 PASS 预览清单，不写 AP/LOG/不耗序列"]
    M -- "否 (正式执行)" --> N["7. 取有效单据序列值 DOC_SEQUENCE_VALUE<br/>8. 写 AP_CHECKS_ALL (AMOUNT=0, PAYMENT_TYPE_FLAG='Q')<br/>9. 调 INSERT_PAYMENT_HISTORY<br/>10. 写正负 AP_INVOICE_PAYMENTS_ALL<br/>11. 更新 APS + 全量重查更新 AIA 状态<br/>12. 调 UPDATE_AWT_INT_DISTS 建会计事件<br/>13. 写 LOG 表 STATUS='S' + COMMIT"]
    N --> O["并发汇总输出<br/>RETCODE: 全成=0 / 部分失败=1 / 全败=2"]
    I --> O
    L --> O
    L2 --> O
```

---

## 3. 实库取证基线（PROD & UAT 硬证据）

### 3.1 历史 0 金额付款与 XLA 会计过账验证

2026-01-01 至 2026-12-07 PROD 实库中，0 金额付款与 `CUX_HEC_CREDIT_ZERO_PAYMENT` 运行数据统计如下：

| `ATTRIBUTE_CATEGORY` | `PAYMENT_TYPE_FLAG` | `STATUS_LOOKUP_CODE` | 付款头数 | 付款行数 | `AIP.POSTED_FLAG='Y'` | `XLA.EVENT_STATUS='P'` | `XLA.EVENT_STATUS='U'` |
| :--- | :---: | :--- | :---: | :---: | :---: | :---: | :---: |
| `<NULL>`（手工/标准） | `M` | `NEGOTIABLE` | `392` | `981` | `981` | `981` | `0` |
| `<NULL>`（手工/标准） | `Q` | `NEGOTIABLE` | `351` | `909` | `909` | `909` | `0` |
| `CUX_HEC_CREDIT_ZERO_PAYMENT` | `Q` | `NEGOTIABLE` | `57` | `154` | `154` | `154` | `0` |
| `CUX_HEC_CREDIT_ZERO_PAYMENT` | `Q` | `VOIDED` | `1` | `4` | `4` | `4` | `0` |

**取证结论**：
- 现有 `CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG` 采用的 AP 底层写入 + `AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY` + `AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS` 方案，在 PROD 已跑通 **57 笔有效 + 1 笔作废**，**158/158（100%）** 付款行均已通过标准 XLA 会计引擎正常过账。
- 2026 年 PROD 全部 **28,548 笔** AP 付款中，**`DOC_SEQUENCE_VALUE IS NULL` 为 `0` 笔**，新程序必须 100% 取得有效 `DOC_SEQUENCE_VALUE`。

### 3.2 存量 `JT%` 手工发票实库分布

PROD 全库 `UPPER(INVOICE_NUM) LIKE 'JT%'` 共 **58 张**（2024 年以来 116,189 张 AP 发票中不存在小写 `jt%`）：

| `SOURCE` | 发票类型 | 付款状态 | 取消状态 | 编号形态 | 张数 | 典型样本 |
| :--- | :--- | :---: | :---: | :--- | :---: | :--- |
| `Manual Invoice Entry` | `STANDARD` | `Y` | 有效 | 非 `-1` | `22` | `JT-YX-2407` ~ `JTZRG251213` |
| `Manual Invoice Entry` | `MIXED` | `N` | 已取消 | 非 `-1` | `18` | `JT241228` ~ `JTXSF2504` |
| `Manual Invoice Entry` | `MIXED` | `Y` | 有效 | 非 `-1` | `13` | `JTADYF2503` ~ `JTYLYF2506` |
| `Manual Invoice Entry` | `STANDARD` | `N` | 有效 | 非 `-1` | `2` | `JTADYF2609`, `JTYLYF2609` |
| `Manual Invoice Entry` | `MIXED` | `N` | 有效 | 非 `-1` | `2` | `JT-ERS-28-02-26-4898`, `JTADYF2412` |
| `Manual Invoice Entry` | `MIXED` | `N` | 有效 | **`-1` 结尾** | **`1`** | **`JT-ERS-28-02-26-4898-1`** |

> [!WARNING]
> **历史存量隔离必要性**：V1.1 已确认放开兼容 `MIXED`，因此 PROD 历史遗留对 `JT-ERS-28-02-26-4898`（`1950566`，`2026-02-28`，`+119,546.74`，`MIXED`）与 `JT-ERS-28-02-26-4898-1`（`1964518`，`2026-03-31`，`-119,546.74`，`MIXED`）在形态上符合条件，但因 `2026-03` 会计期间已关闭，若无起始日期隔离会在每次定时批跑中报错。通过上线起始日期 Profile `CUX_ERP_CREDIT_ZERO_START_DATE` 隔离后即可彻底消除噪声。

### 3.3 全账套虚拟银行三件套现状盘点（73 个有效 OU）

| 现状分类 | 涉及公司编码 (`SHORT_CODE`) | 严格规则查找结果与 V1.2 自动建户/补全行为 |
| :--- | :--- | :--- |
| **已具备标准三件套（多币种+0金额均开启）** | `100, 101, 102, 104, 106, 113, 121, 123, 131, 144, 155, 157, 192` 等 | **直接命中复用**（注：`100` 实测已直接用 `100虚拟银行-应付总账中转` 支付 `EUR/JPY/USD` 且 100% 过账；`155` 破折号与 `帐/账` 由规范化兼容；`144` 仅 1 户有付款文档直接唯一命中） |
| **同名双账户（一户类别空、一户有类别）** | `120, 605` | **直接唯一命中** `PAYMENT_DOC_CATEGORY = 'CHECK PAY'` 的那一户，避免假冲突与重复建户 |
| **已有标准户但付款文档类别为 `NULL`** | `127, 147, 188, 189, 191, 193, 630`（7 个） | **直接命中复用**，单据类别按付款方法回退推导 `EFT PAY / CHECK PAY` 并取有效单据序列号 |
| **已有标准户但未开多币种或 0 金额开关** | - `MULTI_CURRENCY/PAYMENT_MULTI_CURRENCY` 为 `N`：`103, 109, 115, 124, 126, 127, 128, 137, 146~150, 167, 168, 199, 603, 605, 607~609, 635, 638`（23 个）<br>- `ZERO_AMOUNT_ALLOWED='N'`：`115, 120(172103), 149, 168, 607, 609` | **命中复用，按需自动补开标志（情形 D）**：若遇 0 金额标志为 `'N'` 或需支付外币但多币种标志为 `'N'`，经 `CE_BANK_PUB.UPDATE_BANK_ACCT` 单向补开为 `'Y'` 并审计留痕，**绝不新建重复户** |
| **仅有非标准名/错字/合建户/或完全缺失标准户** | - 漏「银行」二字：`190, 269, 611, 614, 623, 624`<br>- 错别字：`604`（`总装`）<br>- 合建户：`117, 214, 626~629, 631, 632`<br>- 无「虚拟」前缀：`138, 139, 640`<br>- 英文户：`152, 154`<br>- 完全无应付中转户：`136, 145, 151, 184, 194, 610, 616, 633, 634, 637` | 严格规则未命中时，在发票业务门禁与期间校验**全部通过后**，**自动生成唯一规范户 `<公司编码>虚拟银行-应付总账中转`**（本位币 + 多币种开启 + `ZERO_AMOUNT_ALLOWED='Y'` + `291104` 科目 + 付款文档，**不加币种后缀**） |
| **历史 11 段老架构法人** | `20`（广东奥迪动漫玩具有限公司，COA `50348` 为 11 段，无 `291104`） | 自动建户前置校验拦截（`E023`），禁止误建错误科目账户 |

### 3.4 标杆法人虚拟银行四层结构与自动建户 API 实库取证（V1.1 新增）

在 PROD 抽取 `100, 101, 102, 103, 106, 128, 192, 199, 612, 635, 638` 共 **11 个标杆法人 / 15 个虚拟银行账户**的完整四层配置，结构高度统一：

| 层级 | 实库表 / 官方 API | 15 个标杆账户实测统一取值 | 关键约束与避坑点 |
| :--- | :--- | :--- | :--- |
| **1. 银行与分行** | `CE_BANKS_V` / `CE_BANK_BRANCHES_V` | **15/15 全部挂在同一银行与分行**：`BANK_ID = 17553`（`虚拟银行`）、`BANK_BRANCH_ID = 17555`（`虚拟银行`），PROD 与 UAT ID 完全一致 | **重大避坑**：`CE_BANK_BRANCHES_V` 下存在**两个同名 `'虚拟银行'` 分行**（`17555` 挂 283 个集团虚拟户；`1533217` 挂 124 个第三方渠道户），禁止仅按 `BANK_BRANCH_NAME='虚拟银行'` 查询（必报 `TOO_MANY_ROWS`），必须按「挂在 `'虚拟银行'` 下且现有 `应付总账中转` 账户数最多」动态解析！ |
| **2. 内部银行账户** | `CE_BANK_ACCOUNTS`<br>官方 API：`CE_BANK_PUB.CREATE_BANK_ACCT` / `UPDATE_BANK_ACCT` | - `ACCOUNT_OWNER_ORG_ID = HR_OPERATING_UNITS.DEFAULT_LEGAL_CONTEXT_ID`<br>- `ACCOUNT_OWNER_PARTY_ID = XLE_ENTITY_PROFILES.PARTY_ID`（实测 73/73 有效 OU 零缺失）<br>- `ACCOUNT_CLASSIFICATION = 'INTERNAL'`<br>- `ZERO_AMOUNT_ALLOWED = 'Y'`（15/15 标杆一致）<br>- `MULTI_CURRENCY_ALLOWED_FLAG = 'Y'` & `PAYMENT_MULTI_CURRENCY_FLAG = 'Y'`（标杆 `100` 实测以 `CNY` 户直接支付 `EUR/JPY/USD`，`AP_PAYMENT_HISTORY_ALL` 10/10 笔 `POSTED_FLAG='Y'`，且 `BANK_CURRENCY_CODE / TRX_BANK_AMOUNT` 均为 `NULL`，与本位币调用签名完全一致！）<br>- `AP_USE_ALLOWED_FLAG = 'Y'`、`START_DATE = NULL`、`END_DATE = NULL`<br>- `ASSET_CODE_COMBINATION_ID` & `CASH_CLEARING_CCID` = **`<公司编码>.0.291104.0.0.0.0`**（15/15 100% 为 `291104`） | 1. 72/73 个有效 OU 为标准 7 段 COA 且 100% 启用了 `291104`（67 个已存在 CCID，5 个未建组合），且 **73/73 个 7 段 COA 均开启 `DYNAMIC_INSERTS_ALLOWED_FLAG='Y'`**，可调 `FND_FLEX_EXT.GET_COMBINATION_ID` 自动生成 CCID；<br>2. 账号 `<公司编码>291104` 实库 0 碰撞 |
| **3. OU 使用权限 & GL 科目** | `CE_BANK_ACCT_USES_ALL` + `CE_GL_ACCOUNTS_CCID`<br>官方 API：`CE_BANK_PUB.CREATE_BANK_ACCT_USE` | - `ORG_TYPE = 'OU'`（API L3004 必传）<br>- `ORG_ID = L_ORG_ID`、`ORG_PARTY_ID = NULL`、`LEGAL_ENTITY_ID = NULL`（10/10）<br>- `AP_USE_ENABLE_FLAG = 'Y'`、`AUTHORIZED_FLAG = 'Y'`、`AP_DEFAULT_SETTLEMENT_FLAG = 'N'`、`DEFAULT_ACCOUNT_FLAG = 'N'`<br>- `ASSET_CODE_COMBINATION_ID` = `AP_ASSET_CCID` = `CASH_CLEARING_CCID` = `<公司编码>.0.291104.0.0.0.0` CCID | 读 `CE_BANK_PUB` Body L3012–3181 实证：`CREATE_BANK_ACCT_USE` 会自动同步插入 `CE_GL_ACCOUNTS_CCID`；且当 `AP_USE_ENABLE_FLAG='Y'` 时**强制要求 `p_acct_use_rec.asset_code_combination_id IS NOT NULL`**，否则直接报 `CE_API_CASH_CCID_REQUIRED` |
| **4. 付款文档** | `CE_PAYMENT_DOCUMENTS`<br>序列：`CE_PAYMENT_DOCUMENTS_S` | **15/15 100% 统一结构**：<br>- `PAPER_STOCK_TYPE = 'BLANK'`<br>- `ATTACHED_REMITTANCE_STUB_FLAG = 'N'`<br>- `FORMAT_CODE = 'IBY_PAY_CHK_STANDARD_1'`<br>- `FIRST_AVAILABLE_DOCUMENT_NUM = 1`<br>- `LAST_AVAILABLE_DOCUMENT_NUMBER = NULL`<br>- `LAST_ISSUED_DOCUMENT_NUMBER = 0`<br>- `MANUAL_PAYMENTS_ONLY_FLAG = 'N'`<br>- `PAYMENT_DOC_CATEGORY = 'CHECK PAY'`（或 `'EFT PAY'`）<br>- `OBJECT_VERSION_NUMBER = 1` | EBS R12 无创建付款文档的 Public PL/SQL API，`CE_PAYMENT_DOCUMENTS` 表零触发器（`ALL_TRIGGERS` 实证 0 行），直接使用标准序列 `CE_PAYMENT_DOCUMENTS_S.NEXTVAL` 写入即可；写入前核验该账套 `FND_DOC_SEQUENCE_ASSIGNMENTS` 已配对应类别 |

### 3.5 元数据、索引、值集与职责实库核验

| 检查项 | PROD / UAT 实库核验结果 | 对设计的硬约束 |
| :--- | :--- | :--- |
| `AP_INVOICES_ALL` 索引 | 存在 `AP_INVOICES_U1(INVOICE_ID)`、`AP_INVOICES_N6(INVOICE_NUM)`、`AP_INVOICES_N18(VENDOR_ID, INVOICE_NUM)`；**无 `(ORG_ID, INVOICE_NUM)` 唯一索引** | 1. 驱动查询写 `INVOICE_NUM LIKE 'JT%-1'`（禁止包 `UPPER()`），命中前缀索引；<br>2. 正负配对必须带 **`ORG_ID + VENDOR_ID`** |
| `AP_INVOICES_ALL.INVOICE_NUM` 长度 | `VARCHAR2(50)`，`NOT NULL` | 并发参数值集采用 **`50 Characters`** |
| `AP_CHECKS_ALL` 弹性域与列长 | `AP_CHECKS` DFF 的 `ATTRIBUTE1/2` 均 `ENABLED_FLAG='N'`；`ATTRIBUTE_CATEGORY/1/2/3` 均 `VARCHAR2(150)`；`CHECKRUN_NAME` `VARCHAR2(255)`；`DESCRIPTION` `VARCHAR2(240)` | 安全写入独立上下文 `'CUX_ERP_CREDIT_ZERO_PAYMENT'`，文本做 `SUBSTRB` 截断 |
| `CE_BANK_ACCT_USES_ALL` 有效期列 | 实测**仅有 `END_DATE`，无 `START_DATE`** | 严禁引用 `CBAU.START_DATE`（必报 `ORA-00904`）；所有日期比较统一用 `TRUNC` |
| `GL_PERIOD_STATUSES` 调整期 | `SQLAP` 下存在 **1,139 条 `ADJUSTMENT_PERIOD_FLAG='Y'` 记录** | 期间查询**必须带 `AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'`** |
| `FND_DOC_SEQUENCE_ASSIGNMENTS` | `CHECK PAY` 与 `EFT PAY` 均各 76 条分配覆盖 74 账套，`METHOD_CODE` 均为 `NULL` | 兼容 `METHOD_CODE IS NULL`，强制取到非空 `DOC_SEQUENCE_VALUE` |
| `IBY_PAYMENT_PROFILES` | `PAYMENT_PROFILE_ID = 141` (`Payment_Profile`) | 沿用常量 `141` |
| AP 职责初始化 | 71/73 个有效 OU 均存在 `<SHORT_CODE>_AP_应付超级用户`（仅 `152/154` 海外英文 OU 例外） | 直接复用 `CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT` |
| 复用值集双库一致性 | PROD/UAT 一致：`CUX_HEC_DOC_COMPANY(1022283)`、`CUX_STANDARD_DATE(1014487)`、`50 Characters(1006871)`、`AP_SRS_YES_NO_MAND(50356)` | 注册脚本通过 `FND_PROGRAM.PARAMETER` 按值集**名称**绑定 |

---

## 4. 详细业务规则设计

### 4.1 发票编号规则与正负配对逻辑

1. **驱动方向（以反冲负数发票为驱动）**：
   - 批量扫描以未付清、未取消的反冲负数发票（`INVOICE_NUM LIKE 'JT%-1'` 且 `LENGTH(INVOICE_NUM) >= 5`）为驱动集，精准拦截畸形号 `'JT-1'`。
2. **原正数发票号推导**：
   ```sql
   L_POS_INVOICE_NUM := SUBSTR(L_CREDIT_INVOICE_NUM, 1, LENGTH(L_CREDIT_INVOICE_NUM) - 2);
   ```
3. **单张模式双形态入参兼容**：
   - 用户传入 `P_INVOICE_NUM` 时：以 `-1` 结尾（`JTZZT260810-1`）直接定位反冲票；以 `JT` 开头不以 `-1` 结尾（`JTZZT260810`）自动拼接 `-1` 定位反冲票；不以 `JT` 开头直接阻断（`E003`）。
4. **联合配对键（防同名跨供应商误配）**：
   - 按 **`ORG_ID = L_CREDIT_INV.ORG_ID AND VENDOR_ID = L_CREDIT_INV.VENDOR_ID AND INVOICE_NUM = L_POS_INVOICE_NUM AND CANCELLED_DATE IS NULL`** 精确查找原正数发票：
     - 命中 `0` 条 → `E004`；命中 `>1` 条 → `E005`；
     - 命中 `1` 条 → 进一步校验 `VENDOR_SITE_ID`、`INVOICE_CURRENCY_CODE`、`SET_OF_BOOKS_ID` 完全一致，否则 `E010`。

### 4.2 候选发票筛选与六大前置门禁（V1.1 确认口径）

正数发票与反冲负数发票**双方**必须全部通过以下 6 道硬门禁（均在虚拟银行自动建户**之前**执行）：

| 门禁序号 | 校验维度 | 具体校验规则（V1.1 最终确认） | 不满足时处置 |
| :---: | :--- | :--- | :--- |
| **G1** | **来源与发票类型（兼容 `MIXED`）** | 1. 双方 `SOURCE = 'Manual Invoice Entry'`；<br>2. 双方 `CANCELLED_DATE IS NULL`；<br>3. 正数发票 `INVOICE_TYPE_LOOKUP_CODE IN ('STANDARD', 'MIXED')` 且 `INVOICE_AMOUNT > 0`；<br>4. 负数反冲发票 `INVOICE_TYPE_LOOKUP_CODE IN ('CREDIT', 'MIXED')` 且 `INVOICE_AMOUNT < 0` | 不进入批量候选；单张指定时阻断置 `E`（`E006`） |
| **G2** | **已验证 + 无暂挂（不强制入账）** | 1. 双方 `AP_INVOICES_PKG.GET_APPROVAL_STATUS(INVOICE_ID, INVOICE_AMOUNT, PAYMENT_STATUS_FLAG, INVOICE_TYPE_LOOKUP_CODE) = 'APPROVED'`；<br>2. 双方在 `AP_HOLDS_ALL` 中不存在 `RELEASE_LOOKUP_CODE IS NULL` 的未解除暂挂；<br>3. 双方 `NVL(WFAPPROVAL_STATUS, 'NOT REQUIRED') IN ('NOT REQUIRED', 'WFAPPROVED', 'MANUALLY APPROVED')`；<br>4. 不强制检查 `AP_INVOICE_DISTRIBUTIONS_ALL.POSTED_FLAG = 'Y'` | 阻断置 `E`（`E007`/`E008`/`E009`） |
| **G3** | **无预付款核销分配** | 双方在 `AP_INVOICE_DISTRIBUTIONS_ALL` 中不存在 `LINE_TYPE_LOOKUP_CODE = 'PREPAY' AND NVL(REVERSAL_FLAG, 'N') = 'N'` 的有效预付核销分配 | 阻断置 `E`（`E011`） |
| **G4** | **付款计划无冻结与方向** | 1. 双方均至少存在 1 条 `NVL(AMOUNT_REMAINING, 0) <> 0` 的付款计划行；<br>2. 双方均不存在未清零且冻结的计划行（`NVL(HOLD_FLAG, 'N') = 'Y' AND NVL(AMOUNT_REMAINING, 0) <> 0`）；<br>3. 正数发票非零计划行余额合计 `> 0`，反冲发票非零计划行余额合计 `< 0` | 阻断置 `E`（`E012`/`E013`） |
| **G5** | **待付净额严格为 0** | 1. `ROUND(L_POS_TOTAL_REMAINING + L_CREDIT_TOTAL_REMAINING, 2) = 0`；<br>2. 校验双方均未发生部分付款（`NVL(AMOUNT_PAID, 0) = 0` 且 `ROUND(ABS(L_TOTAL_REMAINING) - ABS(INVOICE_AMOUNT), 2) = 0`） | 阻断置 `E`（`E014`） |
| **G6** | **防重与跨功能互斥** | 双方均不存在未作废（`STATUS_LOOKUP_CODE <> 'VOIDED'`）且未冲销（`NVL(AIP.REVERSAL_FLAG,'N')='N'`）的 `CUX_ERP_CREDIT_ZERO_PAYMENT` 或 `CUX_HEC_CREDIT_ZERO_PAYMENT` 有效 0 金额付款 | 阻断置 `E`（`E016`） |

### 4.3 多币种与汇率一致性规则

1. **本位币发票**（`INVOICE_CURRENCY_CODE = GL_SETS_OF_BOOKS.CURRENCY_CODE`）：
   - `AP_CHECKS_ALL` / `AP_INVOICE_PAYMENTS_ALL` 汇率字段与 `AP_CHECKS_ALL.BASE_AMOUNT` 保持 `NULL`，`AIP.INVOICE_BASE_AMOUNT = AIP.PAYMENT_BASE_AMOUNT = AIP.AMOUNT`。
2. **外币发票**（`INVOICE_CURRENCY_CODE <> GL_SETS_OF_BOOKS.CURRENCY_CODE`）：
   - 双方 `NVL(PAYMENT_CURRENCY_CODE, INVOICE_CURRENCY_CODE) = INVOICE_CURRENCY_CODE`（禁止跨币种付款）；
   - 双方 `EXCHANGE_RATE` 均非空且完全相等、`NVL(EXCHANGE_RATE_TYPE, '#')` 一致（确保本位币折算精确抵消为 0、无汇兑损益）；不一致阻断置 `E`（`E015`）；
   - `AP_CHECKS_ALL.BASE_AMOUNT := 0`，`AIP` 写入同汇率及 `AP_UTILITIES_PKG.AP_ROUND_CURRENCY(AMOUNT_REMAINING * L_PAY_EXCHANGE_RATE, L_BASE_CURRENCY_CODE)`。

### 4.4 虚拟银行严格查找与缺失自动创建规则（V1.2 一法人一户多币种定稿）

#### 4.4.1 阶段一：严格规则查找（一法人统一一户、不加币种后缀）

1. **规范化规则**：仅规整横杠/下划线/中文破折号/空格及繁简字 `帐→账`：
   ```sql
   -- 规范化函数 NORMALIZE_BANK_NAME(P_NAME)
   UPPER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(
      TRIM(P_NAME), '-', ''), '_', ''), UNISTR('\2014'), ''), ' ', ''), UNISTR('\3000'), ''),
      UNISTR('\5E10'), UNISTR('\8D26')))
   ```
2. **唯一严格目标名**：
   - 无论本位币还是外币发票、无论境内还是海外法人，规范化名**严格且仅等于**：**`SHORT_CODE || '虚拟银行应付总账中转'`**（**不加币种后缀**）。
   - **严格排除**：绝不匹配带 `_USD/_CNY` 后缀的分币种户、省略「银行」二字的 `XXX_虚拟_应付总账中转`、`604` 错字 `总装`、`应收应付总账中转` 合建户及 `票据/对冲/第三方` 户。
3. **三件套硬条件、币种优先级与唯一性裁决**：
   - `CBAU.ORG_ID = L_ORG_ID`、`NVL(CBAU.AP_USE_ENABLE_FLAG, 'N') = 'Y'`、`CPD.INACTIVE_DATE IS NULL`；
   - 有效期按天判断（`TRUNC`）：`NVL(TRUNC(CBA.START_DATE), TRUNC(SYSDATE)) <= TRUNC(SYSDATE)`、`NVL(TRUNC(CBA.END_DATE), TRUNC(SYSDATE) + 1) > TRUNC(SYSDATE)`、`NVL(TRUNC(CBAU.END_DATE), TRUNC(SYSDATE) + 1) > TRUNC(SYSDATE)`；
   - `CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'`；
   - **币种放行与优先级**（兼容如 `638` 同时有同名 `THB` 户与 `USD` 户的既有存量，以及 `100/106` 本位币多币种户付外币）：
     - `PRIORITY_CUR = 1`：精确同币种（`CBA.CURRENCY_CODE = L_INV_CURRENCY`）；
     - `PRIORITY_CUR = 2`：本位币账户（`CBA.CURRENCY_CODE = L_BASE_CURRENCY_CODE`）且支持多币种（`NVL(CBA.MULTI_CURRENCY_ALLOWED_FLAG,'N')='Y'` 且 `NVL(CBA.PAYMENT_MULTI_CURRENCY_FLAG,'N')='Y'`）；
     - `PRIORITY_CUR = 3`：本位币账户但尚未开启多币种付款或 `ZERO_AMOUNT_ALLOWED='N'`（转入阶段二 **情形 D** 自动单向补开标志，避免重复建同名户！）；
   - **类别优先级**：`CASE WHEN CPD.PAYMENT_DOC_CATEGORY IS NOT NULL THEN 1 ELSE 2 END`（自动消解 `120/605` 同名双账户冲突）；
   - 最高优先级组合内命中 `1` 条且标志完整（`ZERO_AMOUNT_ALLOWED='Y'` 且币种匹配或已开启多币种）→ 直接复用；命中 `>1` 条 → 阻断置 `E`（`E018`，严禁盲选 `ROWNUM=1`）；未命中或缺少标志/部件 → 进入阶段二自动创建/补全流程。

#### 4.4.2 阶段二：缺失自动创建与半残缺分级补全

进入自动建户/补全前，先检查 **`P_PREVIEW_ONLY = 'Y'`**：预览模式下**绝对不执行任何写库动作**，仅执行只读前置校验（校验标杆银行分行、LE/Party、7 段 COA + `291104` 值集、单据序列分配），并在预检报告输出 `AUTO_CREATE_REQUIRED / AUTO_ENABLE_FLAGS_REQUIRED（就绪/阻断原因）`。

正式执行模式（`P_PREVIEW_ONLY = 'N'`）下，进入 **`PRAGMA AUTONOMOUS_TRANSACTION`** 自治过程 `AUTO_CREATE_VIRTUAL_BANK`：

1. **单 OU 串行并发锁 + Double-Check**：
   - 使用 `DBMS_LOCK.ALLOCATE_UNIQUE('CUX_ERP_VPBANK_' || L_ORG_ID, L_LOCK_HANDLE)` 申请单 OU 排他锁（`DBMS_LOCK.X_MODE`，超时 30 秒，释放于 `COMMIT/ROLLBACK`）；拿锁失败返回 `E025`。
   - 拿到锁后**二次执行阶段一严格查询**（Double-Check），若并发前序请求刚建好则直接返回复用，彻底杜绝并发双建！
2. **前置主数据与标杆参照解析（全部动态查库，零硬编码 ID）**：
   - **标杆银行与分行**：动态查询银行名为 `'虚拟银行'` 且现有有效 `应付总账中转` 账户数最多的 `(BANK_ID, BANK_BRANCH_ID)`（PROD/UAT 均唯一确定解析为 `17553 / 17555`，避开同名分行 `1533217`）；
   - **法人信息**：读取 `HR_OPERATING_UNITS.DEFAULT_LEGAL_CONTEXT_ID`（`LE_ID`）与 `XLE_ENTITY_PROFILES.PARTY_ID`（`LE_PARTY_ID`）；为空阻断（`E023`）；
   - **中转科目 `291104` CCID 解析 / 动态生成**：
     - 核验当前账套 `CHART_OF_ACCOUNTS_ID` 为 **7 段启用结构**（拦截老 11 段 `20` 法人），且 `SEGMENT3` 值集存在有效 `'291104'`；
     - 拼接科目串 `L_CONCAT_SEGS := L_COMPANY_CODE || '.0.291104.0.0.0.0'`；
     - 先查 `GL_CODE_COMBINATIONS_KFV` 是否已存在有效 CCID；不存在时调用标准 `FND_FLEX_EXT.GET_COMBINATION_ID('SQLGL', 'GL#', L_COA_ID, SYSDATE, L_CONCAT_SEGS)` 动态生成；返回 `0` 或异常则阻断（`E023`）；
   - **付款文档类别与单据序列前置核验**：优先选用 `'CHECK PAY'`，核验该账套在 `FND_DOC_SEQUENCE_ASSIGNMENTS` 中对 `L_PAYMENT_DATE` 存在有效分配（若无 `'CHECK PAY'` 则检查 `'EFT PAY'`）；两者均无则阻断（`E020`）。
3. **分级自动建户与补全（A/B/C/D 四类精准处置，绝不重复建户）**：
   - **情形 D（`CBA + CBAU + CPD` 三件套均已按严格名称存在，但 `ZERO_AMOUNT_ALLOWED='N'` 或需付外币而 `MULTI_CURRENCY_ALLOWED_FLAG / PAYMENT_MULTI_CURRENCY_FLAG='N'`）**：
     - 调用官方 **`CE_BANK_PUB.UPDATE_BANK_ACCT`**（读取原账户全属性与 `OBJECT_VERSION_NUMBER`，仅单向将缺失标志开启为 `'Y'`，不改动原账号/名称/科目/币种），留痕 `AUTO_CREATED_BANK_FLAG='Y'`；
   - **情形 C（`CBA + CBAU(AP启用)` 已存在，仅缺有效 `CE_PAYMENT_DOCUMENTS`）**：
     - 不重建账户，按标杆结构为该 `BANK_ACCOUNT_ID` 补插一条 `CE_PAYMENT_DOCUMENTS`（必要时同步按情形 D 开启多币种/0 金额标志）；
   - **情形 B（同法人严格名称的 `CBA` 已存在，但当前 OU 尚未挂 `CBAU`）**：
     - 若 `CBAU` 不存在 → 调用 `CE_BANK_PUB.CREATE_BANK_ACCT_USE` 补挂 OU 使用权限与 `291104` 科目（同步生成 `CE_GL_ACCOUNTS_CCID`），再按需补插 `CE_PAYMENT_DOCUMENTS`；
     - 若 `CBAU` 已存在但 `AP_USE_ENABLE_FLAG <> 'Y'` 或 `END_DATE <= SYSDATE` → 阻断报人工核查（`E024`，避免覆盖财务手工停用配置）；
   - **情形 A（完全不存在符合严格规则的 `CBA`）**：
     - **步骤 1**：调用 **`CE_BANK_PUB.CREATE_BANK_ACCT`** 创建唯一的本位币多币种虚拟银行账户 `<公司编码>虚拟银行-应付总账中转`；
     - **步骤 2**：调用 **`CE_BANK_PUB.CREATE_BANK_ACCT_USE`** 绑定当前 OU (`ORG_TYPE='OU'`, `ORG_ID=L_ORG_ID`) 并写入 `CE_GL_ACCOUNTS_CCID`；
     - **步骤 3**：插入 **`CE_PAYMENT_DOCUMENTS`**（使用 `CE_PAYMENT_DOCUMENTS_S.NEXTVAL`）；
   - 自治事务 `COMMIT` 落库（失败则自治 `ROLLBACK` 释放锁并透出 `FND_MSG_PUB` 完整错误栈），将 `AUTO_CREATED_BANK_FLAG = 'Y'` 及新建/补全详情写入 `CUX_ERP_CREDIT_ZERO_PAY_LOG` 留痕审计！

#### 4.4.3 自动创建虚拟银行字段映射规范（100% 对齐标杆 `100虚拟银行-应付总账中转`）

| 对象 / API | 字段名 | 统一落库取值（境内与海外法人一致） | 标杆依据 |
| :--- | :--- | :--- | :--- |
| **`CE_BANK_PUB.CREATE_BANK_ACCT`** | `bank_id` / `branch_id` | 动态标杆 `(17553, 17555)` | 15/15 标杆一致 |
| | `account_owner_org_id` | `HOU.DEFAULT_LEGAL_CONTEXT_ID` | 73/73 有效 OU 非空 |
| | `account_owner_party_id` | `XLE_ENTITY_PROFILES.PARTY_ID` | 73/73 有效 OU 非空 |
| | `account_classification` | `'INTERNAL'` | 15/15 一致 |
| | `bank_account_name` | **`<公司编码>虚拟银行-应付总账中转`**（永不加币种后缀） | 严格按指定规则 |
| | `bank_account_num` | `<公司编码>291104`（如 `136291104`，防撞校验） | 实库 0 碰撞，清晰可溯源 |
| | `currency` | **账套本位币 `L_BASE_CURRENCY_CODE`**（如 `CNY/HKD/THB/USD`） | 对齐 `100/106/638` 标杆 |
| | `multi_currency_allowed_flag` | **`'Y'`** | 对齐 `100` 多币种标杆 |
| | `payment_multi_currency_flag` | **`'Y'`** | 实测 `100` 支付 `EUR/JPY/USD` 必开 |
| | `receipt_multi_currency_flag` | `'N'` | 15/15 一致 |
| | `zero_amount_allowed` | **`'Y'`** | 0 金额支付必开 |
| | `ap_use_allowed_flag` / `ar_use_allowed_flag` | `'Y'` / `'N'` | 专户专用，不误开放 AR |
| | `pay_use_allowed_flag` / `xtr_use_allowed_flag` | `'N'` / `NULL` | 15/15 一致 |
| | `pooled_flag` / `netting_acct_flag` | `'N'` / `'N'` | 15/15 一致 |
| | `start_date` / `end_date` | `NULL` / `NULL` | 10/10 标杆为 `NULL` |
| | `asset_code_combination_id` | `<公司>.0.291104.0.0.0.0` CCID | 15/15 全为 `291104` |
| | `cash_clearing_ccid` | `<公司>.0.291104.0.0.0.0` CCID | 对齐 `101/102/103/128/612` |
| | `description` | `'CUX_ERP_CREDIT_ZERO_PAY_PKG自动创建'` | 审计留痕 |
| **`CE_BANK_PUB.CREATE_BANK_ACCT_USE`** | `bank_account_id` | 上一步 `x_acct_id` | — |
| | `org_type` / `org_id` | `'OU'` / `L_ORG_ID` | API 硬要求；`legal_entity_id=NULL` |
| | `ap_use_enable_flag` / `authorized_flag` | `'Y'` / `'Y'` | 15/15 一致 |
| | `ap_default_settlement_flag` / `default_account_flag` | `'N'` / `'N'` | 10/10 一致，不抢占默认户 |
| | `asset_code_combination_id` / `ap_asset_ccid` / `cash_clearing_ccid` | 均赋 `<公司>.0.291104.0.0.0.0` CCID | API 强校验非空并自动写 `CE_GL_ACCOUNTS_CCID` |
| **`CE_PAYMENT_DOCUMENTS`** | `payment_document_id` | `CE_PAYMENT_DOCUMENTS_S.NEXTVAL` | 标准序列 |
| | `payment_document_name` | **`<公司编码>虚拟银行-应付总账中转单据`** | 对齐 `100/102` 标杆命名 |
| | `paper_stock_type` / `attached_remittance_stub_flag` | `'BLANK'` / `'N'` | 15/15 一致 |
| | `format_code` | `'IBY_PAY_CHK_STANDARD_1'` | 15/15 一致 |
| | `first_available_document_num` / `last_issued_document_number` | `1` / `0` | 新建文档初始号段 |
| | `manual_payments_only_flag` / `object_version_number` | `'N'` / `1` | 15/15 一致 |
| | `payment_doc_category` | `'CHECK PAY'`（无序列分配时用 `'EFT PAY'`） | 确保 100% 取到单据序列 |

### 4.5 付款日期、AP 期间与单据序列规则

1. **付款日期取值**：`L_PAYMENT_DATE := TRUNC(L_CREDIT_INV.GL_DATE);`。
   - **日期倒挂防御**：若 `L_PAYMENT_DATE < TRUNC(L_POS_INV.GL_DATE)`，阻断置 `E`（`E017`）。
2. **AP 会计期间校验（排除调整期）**：
   ```sql
   SELECT GPS.PERIOD_NAME
     INTO L_PERIOD_NAME
     FROM GL_PERIOD_STATUSES GPS,
          FND_APPLICATION    FA
    WHERE GPS.SET_OF_BOOKS_ID        = L_POS_INV.SET_OF_BOOKS_ID
      AND GPS.APPLICATION_ID         = FA.APPLICATION_ID
      AND FA.APPLICATION_SHORT_NAME  = 'SQLAP'
      AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
      AND GPS.CLOSING_STATUS         = 'O'
      AND L_PAYMENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
   ```
3. **单据类别与单据序列（0 空值保证）**：
   - 优先使用 `CPD.PAYMENT_DOC_CATEGORY`；若既有老账户该列为 `NULL`（如 `127/147/188/189/191/193/630`），按 `CASE WHEN L_PAYMENT_METHOD_CODE = 'EFT' THEN 'EFT PAY' ELSE 'CHECK PAY' END` 回退推导并记告警日志；
   - 查 `FND_DOC_SEQUENCE_ASSIGNMENTS` + `FND_DOCUMENT_SEQUENCES` 取 `NEXTVAL`，任一步为空直接阻断（`E020`）。

### 4.6 幂等防重、已作废重跑与历史存量隔离

1. **独立打标**：`AP_CHECKS_ALL.ATTRIBUTE_CATEGORY = 'CUX_ERP_CREDIT_ZERO_PAYMENT'`、`ATTRIBUTE1 = 负数发票号`、`ATTRIBUTE2 = 正数发票号`、`ATTRIBUTE3 = 负数ID || '/' || 正数ID`。
2. **作废（Void）可重跑**：防重查询排除 `STATUS_LOOKUP_CODE = 'VOIDED'` 与 `AIP.REVERSAL_FLAG = 'Y'`，财务在付款工作台作废后可直接重跑程序重新生成 0 金额付款。
3. **历史存量隔离**：新增站点级 Profile **`CUX_ERP_CREDIT_ZERO_START_DATE`**（格式 `YYYY-MM-DD`，上线时设为启用日如 `2026-12-01`）。批量模式未传 `P_GL_DATE_FROM` 时自动取该值；单张模式显式指定 `P_INVOICE_NUM` 时豁免起始日期下限。

---

## 5. 技术详细设计（PL/SQL 架构与核心伪代码）

### 5.1 控制日志表与视图设计

#### 1. 独立控制日志表 `CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG`

```sql
CREATE TABLE CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG (
   LOG_ID                  NUMBER         NOT NULL,
   ORG_ID                  NUMBER         NOT NULL,
   COMPANY_CODE            VARCHAR2(30)   NOT NULL,
   SET_OF_BOOKS_ID         NUMBER         NOT NULL,
   CREDIT_INVOICE_ID       NUMBER         NOT NULL,
   CREDIT_INVOICE_NUM      VARCHAR2(50)   NOT NULL,
   CREDIT_INVOICE_TYPE     VARCHAR2(25),
   CREDIT_GL_DATE          DATE,
   POS_INVOICE_ID          NUMBER,
   POS_INVOICE_NUM         VARCHAR2(50),
   POS_INVOICE_TYPE        VARCHAR2(25),
   POS_GL_DATE             DATE,
   VENDOR_ID               NUMBER,
   VENDOR_SITE_ID          NUMBER,
   CURRENCY_CODE           VARCHAR2(15),
   OFFSET_AMOUNT           NUMBER,
   PAYMENT_DATE            DATE,
   BANK_ACCOUNT_ID         NUMBER,
   BANK_ACCOUNT_NAME       VARCHAR2(240),
   AUTO_CREATED_BANK_FLAG  VARCHAR2(1)    DEFAULT 'N' NOT NULL, -- 'Y'=本次自动创建/补建了虚拟银行
   AUTO_CREATED_BANK_MSG   VARCHAR2(500),                       -- 自动建户审计详情(ID/场景/CCID)
   CHECK_ID                NUMBER,
   CHECK_NUMBER            NUMBER,
   DOC_SEQUENCE_VALUE      NUMBER,
   PROCESS_STATUS          VARCHAR2(30)   NOT NULL,             -- 'S'=成功, 'E'=失败, 'LOCK_SKIP'=锁忙跳过
   PROCESS_MESSAGE         VARCHAR2(2000),
   RETRY_COUNT             NUMBER         DEFAULT 0 NOT NULL,
   LAST_REQUEST_ID         NUMBER,
   CREATED_BY              NUMBER         NOT NULL,
   CREATION_DATE           DATE           NOT NULL,
   LAST_UPDATED_BY         NUMBER         NOT NULL,
   LAST_UPDATE_DATE        DATE           NOT NULL,
   LAST_UPDATE_LOGIN       NUMBER,
   CONSTRAINT CUX_ERP_CR_ZERO_PAY_LOG_PK PRIMARY KEY (LOG_ID),
   CONSTRAINT CUX_ERP_CR_ZERO_PAY_LOG_U1 UNIQUE (ORG_ID, CREDIT_INVOICE_ID),
   CONSTRAINT CUX_ERP_CR_ZERO_PAY_LOG_CK1 CHECK (PROCESS_STATUS IN ('S', 'E', 'LOCK_SKIP')),
   CONSTRAINT CUX_ERP_CR_ZERO_PAY_LOG_CK2 CHECK (AUTO_CREATED_BANK_FLAG IN ('Y', 'N'))
);

CREATE SEQUENCE CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG_S START WITH 1 INCREMENT BY 1 NOCACHE;
CREATE INDEX CUX.CUX_ERP_CR_ZERO_PAY_LOG_N1 ON CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG (COMPANY_CODE, PROCESS_STATUS, LAST_UPDATE_DATE);
CREATE INDEX CUX.CUX_ERP_CR_ZERO_PAY_LOG_N2 ON CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG (CREDIT_INVOICE_NUM);
CREATE INDEX CUX.CUX_ERP_CR_ZERO_PAY_LOG_N3 ON CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG (CHECK_ID);
CREATE OR REPLACE SYNONYM APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG FOR CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG;
CREATE OR REPLACE SYNONYM APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG_S FOR CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG_S;
```

#### 2. 查询视图 `APPS.CUX_ERP_CREDIT_ZERO_PAY_V`

关联 `CUX_ERP_CREDIT_ZERO_PAY_LOG`、`HR_OPERATING_UNITS`、`PO_VENDORS`、`AP_CHECKS_ALL`，对外展示公司编码/名称、供应商名称、正负发票号与类型、对冲金额、付款日期、虚拟银行名称、**是否自动建户及建户详情**、付款单号、单据序列号、付款状态（含是否已 `VOIDED`）、执行状态中文、报错原因与最后请求号。

### 5.2 包体结构 `APPS.CUX_ERP_CREDIT_ZERO_PAY_PKG`

严格遵循 `AGENTS.md`（大写 SQL、无 `EDITIONABLE`、方法外完整头注释、方法内 ≥50% 序号逻辑注释、统一调用 `CUX_COMMON_UTL.LOG_MSG`）：

| 子程序名 | 可见性 | 职责说明 |
| :--- | :---: | :--- |
| `MAIN` | `PUBLIC` | 并发入口：参数校验、MOAC 防越权检查、日期解析、单张/批量调度、预览/正式汇总输出与 `RETCODE` (`0/1/2`) |
| `PROCESS_ONE_CREDIT_INVOICE` | `PRIVATE` | 单对正负发票原子调度（`SAVEPOINT` 隔离），严格按「锁单→G1~G6 门禁→AP 期间→虚拟银行查找/自动建户→序列→写付款→建会计事件→提交」执行 |
| `LOAD_AND_LOCK_INVOICES` | `PRIVATE` | 按 `(ORG_ID, VENDOR_ID)` 配对原正数票，并按 **`INVOICE_ID ASC, PAYMENT_NUM ASC`** 升序 `FOR UPDATE NOWAIT` 锁计划行 |
| `VALIDATE_PAIR_GATES` | `PRIVATE` | 执行 G1~G6 门禁（兼容 `MIXED`、强制 `APPROVED` + 无暂挂 + 无冻结 + 无预付 + 净额 0 + 外币同汇率 + GL 防倒挂） |
| `RESOLVE_AP_PERIOD` | `PRIVATE` | 校验反冲发票 `GL_DATE` 对应 AP 期间为打开（`ADJUSTMENT_PERIOD_FLAG='N'`） |
| `ENSURE_VIRTUAL_BANK` | `PRIVATE` | 执行 §4.4.1 严格查找；未命中时在预览模式做只读可行性预检，在正式模式调用自治建户 |
| `AUTO_CREATE_VIRTUAL_BANK` | `PRIVATE` | `PRAGMA AUTONOMOUS_TRANSACTION` + 单 OU `DBMS_LOCK` + Double-Check + 分级自动建户/补全（情形 A/B/C/D） |
| `RESOLVE_TEMPLATE_BANK_BRANCH` | `PRIVATE` | 动态解析集团标杆 `'虚拟银行'` 的 `(BANK_ID, BANK_BRANCH_ID)`（唯一命中 `17553/17555`） |
| `RESOLVE_291104_CCID` | `PRIVATE` | 校验 7 段 COA 与 `291104` 值集，查询或调 `FND_FLEX_EXT.GET_COMBINATION_ID` 动态生成 `<公司>.0.291104.0.0.0.0` CCID |
| `RESOLVE_DOC_SEQUENCE` | `PRIVATE` | 推导单据类别并获取有效 `DOC_SEQUENCE_ID / DOC_SEQUENCE_VALUE`（0 空值门禁） |
| `CREATE_ZERO_PAYMENT` | `PRIVATE` | 写 `AP_CHECKS_ALL`（`PAYMENT_TYPE_FLAG='Q'`）、调 `INSERT_PAYMENT_HISTORY`、写正负 `AP_INVOICE_PAYMENTS_ALL`、更 `APS` 并全量重查更 `AIA`、建会计事件 |
| `AP_ACCOUNTING_ZERO_PAY` | `PRIVATE` | 获取/生成 `ACCOUNTING_EVENT_ID`、调 `AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS` 并回写 `AP_INVOICE_PAYMENTS_ALL` |
| `UPSERT_LOG` | `PRIVATE` | `PRAGMA AUTONOMOUS_TRANSACTION` 自治事务回写 `CUX_ERP_CREDIT_ZERO_PAY_LOG` |

### 5.3 核心逻辑与关键 SQL 伪代码

#### 1. 批量候选扫描游标（兼容 `CREDIT` 与 `MIXED` 负数，命中 `AP_INVOICES_N6`）

```sql
CURSOR C_CANDIDATES(CP_ORG_ID       IN NUMBER,
                    CP_GL_DATE_FROM IN DATE,
                    CP_GL_DATE_TO   IN DATE,
                    CP_CREDIT_NUM   IN VARCHAR2) IS
   SELECT AIA.INVOICE_ID          CREDIT_INVOICE_ID,
          AIA.ORG_ID,
          HOU.SHORT_CODE          COMPANY_CODE,
          HOU.DEFAULT_LEGAL_CONTEXT_ID LEGAL_ENTITY_ID,
          AIA.SET_OF_BOOKS_ID,
          AIA.INVOICE_NUM         CREDIT_INVOICE_NUM,
          AIA.INVOICE_TYPE_LOOKUP_CODE CREDIT_INVOICE_TYPE,
          AIA.VENDOR_ID,
          AIA.VENDOR_SITE_ID,
          AIA.GL_DATE             CREDIT_GL_DATE,
          AIA.INVOICE_CURRENCY_CODE
     FROM AP_INVOICES_ALL    AIA,
          HR_OPERATING_UNITS HOU
    WHERE AIA.ORG_ID = HOU.ORGANIZATION_ID
      AND AIA.INVOICE_NUM LIKE 'JT%-1'              -- 命中 AP_INVOICES_N6 前缀范围扫描
      AND LENGTH(AIA.INVOICE_NUM) >= 5
      AND AIA.SOURCE = 'Manual Invoice Entry'
      AND AIA.INVOICE_TYPE_LOOKUP_CODE IN ('CREDIT', 'MIXED')
      AND AIA.INVOICE_AMOUNT < 0
      AND AIA.CANCELLED_DATE IS NULL
      AND NVL(AIA.PAYMENT_STATUS_FLAG, 'N') <> 'Y'
      AND (CP_ORG_ID IS NULL OR AIA.ORG_ID = CP_ORG_ID)
      AND (CP_CREDIT_NUM IS NULL OR AIA.INVOICE_NUM = CP_CREDIT_NUM)
      AND (CP_CREDIT_NUM IS NOT NULL OR CP_GL_DATE_FROM IS NULL OR AIA.GL_DATE >= CP_GL_DATE_FROM)
      AND (CP_CREDIT_NUM IS NOT NULL OR CP_GL_DATE_TO   IS NULL OR AIA.GL_DATE <= CP_GL_DATE_TO)
      AND EXISTS (SELECT 1
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = AIA.INVOICE_ID
                     AND NVL(APS.AMOUNT_REMAINING, 0) <> 0)
    ORDER BY AIA.ORG_ID, AIA.GL_DATE, AIA.INVOICE_ID;
```

#### 2. 自治事务 + `DBMS_LOCK` 虚拟银行自动创建伪代码

```sql
PROCEDURE AUTO_CREATE_VIRTUAL_BANK(P_ORG_ID           IN NUMBER,
                                   P_COMPANY_CODE     IN VARCHAR2,
                                   P_LEGAL_ENTITY_ID  IN NUMBER,
                                   P_SET_OF_BOOKS_ID  IN NUMBER,
                                   P_CURRENCY_CODE    IN VARCHAR2,
                                   P_BASE_CURRENCY    IN VARCHAR2,
                                   P_PAYMENT_DATE     IN DATE,
                                   X_BANK_REC         OUT T_BANK_REC,
                                   X_AUTO_MSG         OUT VARCHAR2,
                                   X_ERROR_CODE       OUT VARCHAR2,
                                   X_ERROR_MSG        OUT VARCHAR2) IS
   PRAGMA AUTONOMOUS_TRANSACTION;
   L_LOCK_HANDLE   VARCHAR2(128);
   L_LOCK_RET      INTEGER;
   L_ACCT_REC      CE_BANK_PUB.BANKACCT_REC_TYPE;
   L_USE_REC       CE_BANK_PUB.BANKACCT_USE_REC_TYPE;
   L_RETURN_STATUS VARCHAR2(1);
   L_MSG_COUNT     NUMBER;
   L_MSG_DATA      VARCHAR2(4000);
BEGIN
   -- 1. 单 OU 排他锁（每法人唯一一个多币种标准虚拟银行），防止两并发请求同时为新 OU 重复建户
   DBMS_LOCK.ALLOCATE_UNIQUE(LOCKNAME   => 'CUX_ERP_VPBANK_' || P_ORG_ID,
                             LOCKHANDLE => L_LOCK_HANDLE);
   L_LOCK_RET := DBMS_LOCK.REQUEST(LOCKHANDLE        => L_LOCK_HANDLE,
                                   LOCKMODE          => DBMS_LOCK.X_MODE,
                                   TIMEOUT           => 30,
                                   RELEASE_ON_COMMIT => TRUE);
   IF L_LOCK_RET NOT IN (0, 4) THEN
      X_ERROR_CODE := 'E025';
      X_ERROR_MSG  := '获取虚拟银行自动建户互斥锁超时，ORG_ID=' || P_ORG_ID;
      ROLLBACK;
      RETURN;
   END IF;

   -- 2. 拿锁后 Double-Check：若并发前序请求已建好且标志完整则直接返回复用
   IF FIND_STRICT_VIRTUAL_BANK(P_ORG_ID, P_COMPANY_CODE, P_CURRENCY_CODE, P_BASE_CURRENCY, X_BANK_REC)
      AND X_BANK_REC.FLAGS_READY = 'Y' THEN
      X_AUTO_MSG := '并发二次复查命中已有完整账户，跳过重复创建';
      ROLLBACK;
      RETURN;
   END IF;

   -- 3. 解析标杆银行分行(17553/17555)、法人 PARTY_ID、291104 科目 CCID 及有效单据类别
   --    (若 COA 非 7 段 / 291104 未启用 / 无单据序列分配，直接置 E023/E020 并 ROLLBACK)
   -- 4. 分级建户/补全：
   --    情形 A：调用 CE_BANK_PUB.CREATE_BANK_ACCT(本位币+多币种Y+0金额Y) → CREATE_BANK_ACCT_USE → INSERT CE_PAYMENT_DOCUMENTS
   --    情形 B：复用已有 CBA → 调用 CE_BANK_PUB.CREATE_BANK_ACCT_USE → 按需补 CPD/标志
   --    情形 C：复用已有 CBA + CBAU → 仅 INSERT CE_PAYMENT_DOCUMENTS（按需补标志）
   --    情形 D：三件套均在但缺多币种或 0 金额标志 → 调用 CE_BANK_PUB.UPDATE_BANK_ACCT 单向开启为 'Y'
   -- 5. 全部成功即自治 COMMIT（自动释放 DBMS_LOCK），并回填 X_BANK_REC 与 X_AUTO_MSG
   COMMIT;
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      X_ERROR_CODE := 'E024';
      X_ERROR_MSG  := '自动创建虚拟银行异常：' || SQLERRM;
END AUTO_CREATE_VIRTUAL_BANK;
```

#### 3. 防死锁加锁、付款写入与全量重查更新发票头状态

- 锁表顺序：`SELECT ... FROM AP_PAYMENT_SCHEDULES_ALL WHERE INVOICE_ID IN (L_POS_ID, L_CR_ID) AND NVL(AMOUNT_REMAINING, 0) <> 0 ORDER BY INVOICE_ID ASC, PAYMENT_NUM ASC FOR UPDATE NOWAIT`。
- `AP_CHECKS_ALL` 关键字段：`AMOUNT = 0`、`PAYMENT_TYPE_FLAG = 'Q'`、`STATUS_LOOKUP_CODE = 'NEGOTIABLE'`、`CHECK_DATE = TRUNC(L_CREDIT_INV.GL_DATE)`、`PAYMENT_PROFILE_ID = 141`、`CHECKRUN_NAME = SUBSTRB('ERP计提反冲0付款-' || L_CREDIT_INV.INVOICE_NUM, 1, 255)`、`DESCRIPTION = SUBSTRB('ERP计提费用反冲0金额付款:' || L_POS_INV.INVOICE_NUM || '/' || L_CREDIT_INV.INVOICE_NUM, 1, 240)`、`ATTRIBUTE_CATEGORY = 'CUX_ERP_CREDIT_ZERO_PAYMENT'`、`ATTRIBUTE1 = L_CREDIT_INV.INVOICE_NUM`、`ATTRIBUTE2 = L_POS_INV.INVOICE_NUM`、`ATTRIBUTE3 = L_CREDIT_INV.INVOICE_ID || '/' || L_POS_INV.INVOICE_ID`。
- 写入 `AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY` → 循环写入正负发票全部付款计划行 `AP_INVOICE_PAYMENTS_ALL` 并清零 `AP_PAYMENT_SCHEDULES_ALL` → **全量重查整票 `AP_PAYMENT_SCHEDULES_ALL`** 确认未付行数 `= 0` 且剩余余额合计 `= 0` 后方将 `AP_INVOICES_ALL.PAYMENT_STATUS_FLAG` 置 `'Y'` → 调 `AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS` 回写 `ACCOUNTING_EVENT_ID`。

### 5.4 并发控制、事务边界与预览演练

1. **单笔隔离**：`SAVEPOINT SP_ERP_CR_ZERO_ONE`，单对失败仅回滚自身，自治事务落盘日志后继续下一对。
2. **预览模式（`P_PREVIEW_ONLY = 'Y'`）**：零 DML、不消耗单据序列号、**不触发自动建户**；输出表格化清单：`公司编码 | 正数号(类型) | 负数号(类型) | 币种 | 对冲金额 | 付款日期 | 虚拟银行状态(MATCHED/AUTO_CREATE_REQUIRED) | 校验结论(PASS/BLOCK) | 阻断/建户说明`。
3. **批量返回码**：无候选或全成功（含仅 `LOCK_SKIP`）→ `'0'`；部分成功部分失败 → `'1'`；全失败或单张失败 → `'2'`。

---

## 6. 并发程序注册与权限配置

### 6.1 并发程序基本定义

| 配置项 | 定义值 |
| :--- | :--- |
| 可执行短名 / 并发程序短名 | `CUXERPCREDITZEROPAYMENT`（所属应用 `CUX`，`APPLICATION_ID = 20003`） |
| 执行方法 / 执行文件名 | `PL/SQL Stored Procedure` / `CUX_ERP_CREDIT_ZERO_PAY_PKG.MAIN` |
| 并发程序名称（ZHS / US） | `CUX_ERP贷项发票反冲生成0金额付款` / `CUX: ERP Accrual Credit Invoice Zero Payment` |
| 独占标志 (`RUN_ALONE_FLAG`) | `'N'`（由升序行锁与 `DBMS_LOCK` 保障并发安全） |
| 挂载请求组 | `All Reports (SQLAP)`、`CUX_US_AP_All_Reports (SQLAP)`、`150_应付请求 (SQLAP)`、`CUX_US_FIN_All_Reports (CUX)`、`CUX_ALL (CUX)` |

### 6.2 并发程序参数清单

| 序号 | 参数名 | 提示名 (ZHS) | 必填 | 默认值 | 值集名称（双库核验） | 业务说明 |
| :---: | :--- | :--- | :---: | :---: | :--- | :--- |
| `10` | `P_COMPANY_CODE` | 公司编码 | 否 | 无 | `CUX_HEC_DOC_COMPANY` | 按职责 `ORG_ID` 自动过滤；开启 `CUX_HEC_COMPANY_ALL='Y'` 时支持 `ALL`/留空全账套，否则留空默认锁定当前职责 OU（MOAC 防越权） |
| `20` | `P_GL_DATE_FROM` | 贷项GL日期起 | 否 | 无 | `CUX_STANDARD_DATE` | 过滤反冲发票 `GL_DATE >= 起`，留空时批量模式自动取 Profile `CUX_ERP_CREDIT_ZERO_START_DATE` |
| `30` | `P_GL_DATE_TO` | 贷项GL日期止 | 否 | 无 | `CUX_STANDARD_DATE` | 过滤反冲发票 `GL_DATE <= 止` |
| `40` | `P_INVOICE_NUM` | 发票编号 | 否 | 无 | `50 Characters` | 单张补跑，兼容输入 `JT...` 正数号或 `JT...-1` 负数号；留空进入批量模式 |
| `50` | `P_PREVIEW_ONLY` | 仅预览演练 | 是 | `'N'` | `AP_SRS_YES_NO_MAND` | `Y`=仅校验输出预览清单（零写库不建户）；`N`=正式执行 |

---

## 7. 上下游影响与系统联动评估

| 下游系统 / 模块 | 关键对象（实库核验） | 影响分析与结论 |
| :--- | :--- | :--- |
| **AP 创建会计科目（XLA）** | `AP_ACCOUNTING_EVENTS_PKG` / `XLA_EVENTS` | 同构 57 笔 HEC 0 元付款 100% 过账；自动创建的虚拟银行与标杆结构一致（含 `CE_GL_ACCOUNTS_CCID` `291104`），过账零差异 |
| **凭证打印 & 电子档案归档** | `CUX_GL_COMMON_UTL.GET_AP_PRINT_APPROVAL_STATUS`（PROD L1147–1162） | 主判定条件为 `AC.AMOUNT = 0 AND STATUS <> 'VOIDED'` 且同 `CHECK_ID` 存在正负相反行 → **天然识别为 `'审核反冲'`，零改造无缝兼容** |
| **资金系统付款计划推送（HFM）** | `CUX_AP_PUSHSCHE_2_HFM_PKG` | 0 金额支付后两张发票 `PAYMENT_STATUS_FLAG='Y'` 自动退出未付推送；正数票未反冲前窗口期按财务现行计提习惯控制不误推资金 |
| **应付付款现金流归集** | `CUX_AP_PAYMENT_CASH_PKG` / `CUX_CM_CASH` | 实测 2026-07 以来 289 笔 0 金额付款正常运行 |
| **现金管理（CE）银行主数据** | `CE_BANK_ACCOUNTS` / `CE_BANK_ACCT_USES_ALL` / `CE_GL_ACCOUNTS_CCID` / `CE_PAYMENT_DOCUMENTS` | 自动新建的账户可通过 `CUX_ERP_CREDIT_ZERO_PAY_V` 按 `AUTO_CREATED_BANK_FLAG='Y'` 随时审计复核，命名、科目、单据均与手工建户 100% 同构 |

---

## 8. 异常处置与错误码矩阵

| 错误码 | 异常场景 | 处理方式 | 处置指引 |
| :--- | :--- | :---: | :--- |
| `E001` | 参数 `P_COMPANY_CODE` 非法或越权传 `ALL` | 终止 `RETCODE=2` | 检查公司编码或职责 `CUX_HEC_COMPANY_ALL` 授权 |
| `E002` | `P_GL_DATE_FROM > P_GL_DATE_TO` 或日期格式非法 | 终止 `RETCODE=2` | 修正起止日期参数 |
| `E003` | 单张模式传入非 `JT%` 发票号或畸形号 `JT-1` | 阻断置 `E` | 核对计提发票命名规则 |
| `E004` | 未找到配对原正数计提发票（同 OU + 同供应商） | 阻断置 `E` | 核查正数发票编号、取消状态及供应商 |
| `E005` | 同 OU + 同供应商存在多张同名有效正数发票 | 阻断置 `E` | 人工核对并取消重复票 |
| `E006` | 发票类型或金额正负不符合约定（正数需 `STANDARD/MIXED` 且 `>0`，负数需 `CREDIT/MIXED` 且 `<0`） | 阻断置 `E` | 核查发票类型与金额方向 |
| `E007` | 正数或负数发票状态非 `APPROVED`（未验证/需重验） | 阻断置 `E` | 在发票工作台执行「验证（Validate）」 |
| `E008` | 存在未解除发票暂挂（`AP_HOLDS_ALL`） | 阻断置 `E` | 解除发票暂挂后重跑 |
| `E009` | 发票审批未通过（如 `INITIATED`/`REJECTED`） | 阻断置 `E` | 完成审批后重跑 |
| `E010` | 正负发票供应商地点 / 币种 / 账套不一致 | 阻断置 `E` | 修正反冲发票属性 |
| `E011` | 存在未冲销的预付款核销分配（`PREPAY`） | 阻断置 `E` | 存在预付核销禁止 0 元虚拟支付 |
| `E012` | 付款计划存在冻结行（`HOLD_FLAG='Y'`） | 阻断置 `E` | 解除计划付款暂挂后重跑 |
| `E013` | 付款计划方向异常或无未付计划行 | 阻断置 `E` | 核查是否已付款或金额方向异常 |
| `E014` | 正负待付余额合计不为 0 或已发生部分付款 | 阻断置 `E` | 核对两张发票金额 |
| `E015` | 外币跨币种付款或正负发票汇率/汇率类型不一致 | 阻断置 `E` | 涉及汇兑损益请财务手工处理 |
| `E016` | 已存在未作废有效 0 金额付款记录（防重拦截） | 阻断置 `E` | 输出已有 `CHECK_ID / CHECK_NUMBER` |
| `E017` | 反冲发票 `GL_DATE` 早于正数发票 `GL_DATE` | 阻断置 `E` | 修正反冲发票 GL 日期防止倒挂 |
| `E018` | 严格规则命中多条同优先级虚拟银行冲突 | 阻断置 `E` | 输出冲突 `BANK_ACCOUNT_ID`，人工失效多余户 |
| `E019` | 反冲 `GL_DATE` 对应 AP 会计期间未打开（排除调整期） | 阻断置 `E` | 打开 AP 期间或调整 GL 日期后重跑 |
| `E020` | 账套未配置 `CHECK PAY / EFT PAY` 单据序列分配或取号失败 | 阻断置 `E` | 维护 `FND_DOC_SEQUENCE_ASSIGNMENTS` |
| `E021` | `INIT_AP_RESP_CONTEXT` 职责初始化失败 | 阻断置 `E` | 维护 `<公司编码>_AP_应付超级用户` 职责 |
| `E022` | 付款计划行被其他会话锁定（`ORA-00054`） | 置 `LOCK_SKIP` | 跳过本次，待下次自动重试 |
| `E023` | 自动建户前置失败（非 7 段 COA、缺失 `291104` 科目值、动态建 CCID 失败或无 LE/Party） | 阻断置 `E` | 财务核查该账套 COA 与 `291104` 科目配置（含老 11 段法人 `20`） |
| `E024` | 自动建户写库失败（`CE_BANK_PUB` 返回错误、已有停用 `CBAU` 冲突或写 `CE_PAYMENT_DOCUMENTS` 异常） | 阻断置 `E` | 自治回滚零污染，输出完整 `FND_MSG_PUB` 报错栈 |
| `E025` | 获取虚拟银行自动建户 `DBMS_LOCK` 互斥锁超时 | 置 `LOCK_SKIP` | 并发建户中，下次重试即可命中已建好账户 |

---

## 9. 测试与验收方案（UAT 必测 22 项）

| 用例编号 | 测试场景 | 构造条件 | 预期结果 |
| :---: | :--- | :--- | :--- |
| `T01` | **标准正常流程（`STANDARD + CREDIT`）** | `102` 录 `JTZZT261201` (`+300,000`) 与 `JTZZT261201-1` (`-300,000`)，已验证 | 生成 `AMOUNT=0` / `'Q'` 付款，银行 `102虚拟银行-应付总账中转`，`CHECK_DATE=反冲GL_DATE`，两票 `PAYMENT_STATUS_FLAG='Y'`，日志 `S` |
| `T02` | **XLA 标准会计过账验证** | 对 `T01` 与 `T20` 产生的付款在 UAT 跑「创建会计科目」 | `XLA_EVENTS.EVENT_STATUS_CODE='P'`、`AIP.POSTED_FLAG='Y'`、借贷平衡无错 |
| `T03` | **凭证打印与归档反冲识别** | 调 `CUX_GL_COMMON_UTL.GET_AP_PRINT_APPROVAL_STATUS` 查 `T01` 两票 | 正负两票均返回 `'审核反冲'` |
| `T04` | **预览演练模式（含正常/异常/缺银行）** | `P_PREVIEW_ONLY='Y'` 跑混合批次 | 输出完整预检表（`PASS/BLOCK/AUTO_CREATE_REQUIRED`），`AP_CHECKS_ALL`、`CE_BANK_ACCOUNTS`、`LOG` 表零新增、不耗序列 |
| `T05` | **单张入参双形态兼容** | 分别传 `JT...` 与 `JT...-1` | 均准确识别配对并完成处理 |
| `T06` | **重复提交幂等防重** | 对 `T01` 已成功单据重跑批量与单张 | 批量忽略；单张报 `E016` 不重付 |
| `T07` | **作废（Void）后重跑** | 付款工作台作废 `T01` 付款后重跑 | 成功重建新付款，两票再度付清 |
| `T08` | **同 OU 不同供应商同名隔离** | 同 OU 下供应商 A/B 均录 `JT_DUP_01`，仅 A 录 `-1` | 仅核销供应商 A，零波及 B |
| `T09` | **未验证 / 暂挂拦截** | 反冲票未验证，或正数票挂暂挂 | 阻断 `E007`/`E008`，且**不触发自动建户**；验证/解挂后重跑成功 |
| `T10` | **冻结付款计划行拦截** | 正数票拆分两行其中一行 `HOLD_FLAG='Y'` | 阻断 `E012`，绝不误置头 `PAYMENT_STATUS_FLAG='Y'` |
| `T11` | **金额不等 / 部分付款拦截** | 正数 `+300,000`、负数 `-200,000` | 阻断 `E014`，回滚零残留 |
| `T12` | **未冲销预付款核销拦截** | 正数票已核销预付款 | 阻断 `E011` |
| `T13` | **AP 期间关闭 & 12-31 调整期测试** | 关期票 + `12-31`（含调整期）对照 | 关期报 `E019`（且不触发自动建户）；`12-31` 不报 `TOO_MANY_ROWS` 正常通过 |
| `T14` | **GL 日期倒挂拦截** | 反冲 `GL_DATE` 早于正数 `GL_DATE` | 阻断 `E017` |
| `T15` | **既有规范变体与双账户消歧** | `155`（破折号）、`120`（双户消歧）、`188`（类别空兜底序列） | 均精准命中唯一账户、不重复建户并生成非空 `DOC_SEQUENCE_VALUE` |
| `T16` | **多币种外币同汇率 vs 异汇率** | `100` (`CNY` 多币种户) 与 `106` (`HKD` 多币种户) 分别测 `USD` 同汇率与异汇率发票 | 直接复用 `100虚拟银行-应付总账中转` / `106虚拟银行-应付总账中转`（不新建 `_USD` 户）；同汇率成功且 `BASE_AMOUNT=0`、XLA 过账正常；异汇率报 `E015` |
| `T17` | **历史存量隔离与单张豁免** | Profile 设 `2026-12-01`，测历史 2026-03 票 | 批量自动跳过；单张显式传号可豁免下限 |
| `T18` | **MOAC 防越权与行锁竞争** | 普通公司职责传空 `P_COMPANY_CODE`；另起事务锁计划行 | 普通职责仅限本 OU；锁忙置 `LOCK_SKIP` 跳过 |
| `T19` | **`MIXED` 类型正负计提发票（V1.1 新增）** | 录入 `MIXED` 正数 `JTMIX01` (`+10,000`) 与 `MIXED` 负数 `JTMIX01-1` (`-10,000`)；及 `STANDARD` + `MIXED` 交叉组合 | 均顺利通过 G1 门禁并完成 0 金额支付与 XLA 过账 |
| `T20` | **缺虚拟银行 OU 自动建户闭环（V1.2 定稿）** | 选 UAT 无标准应付中转户法人（如 `136` 或海外无户法人），跑本位币及外币单据 | 自动建出唯一标准户 `<公司>虚拟银行-应付总账中转`（账套本位币、多币种 `Y/Y`、`ZERO_AMOUNT_ALLOWED='Y'`、`291104` CCID、`CBAU`、`CE_GL_ACCOUNTS_CCID`、`CPD`）并一次完成本位币/外币 0 金额支付 + XLA 过账；`LOG.AUTO_CREATED_BANK_FLAG='Y'` |
| `T21` | **并发双请求防重复建户（V1.1 新增）** | 两并发请求同时处理同一无虚拟银行新 OU 的两对不同 `JT%` 发票（含一笔本位币、一笔外币） | 单 OU `DBMS_LOCK` + Double-Check 生效：全库仅建 **1** 个多币种银行账户，两对发票均复用该账户成功支付 |
| `T22` | **半残缺账户补建/情形 D 补开标志 & 非法 COA 拦截（V1.2 扩展）** | 构造情形 B（缺 `CBAU`）、情形 C（缺 `CPD`）、情形 D（既有标准户 `MULTI_CURRENCY='N'` 或 `ZERO_AMOUNT_ALLOWED='N'`，如 `128/168`），以及老 11 段 `20` 法人 | 情形 B/C/D 精准补全且绝不重建重复户；`20` 法人报 `E023` 安全拦停 |

---

## 10. 部署、回滚与上线前置清单

### 10.1 Git 工作流与部署顺序（严格遵循 `AGENTS.md` 第 8 节）

1. **分支开发**：`git fetch origin main` → `git checkout -b feature/2026-12-07-erp-credit-zero-pay origin/main`。
2. **代码与三副本同步**：编写 `table/`、`view/`、`pkg/`、`sql/release/`、`sql/rollback/`，并按 `compile/init.md` 同步 `compile/code/package/`、`compile/code/sql/`（回滚脚本严禁放入 `compile/code/sql/`）。
3. **主干合入门禁**：本地校验完成 → 推送功能分支 → 合入 `main` 并 `git push origin main` 后，方可执行数据库部署。
4. **数据库执行顺序**（Windows SQLPlus 前强制 `$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'`）：
   1. `table/CUX_ERP_CREDIT_ZERO_PAY_LOG.sql`；
   2. `view/CUX_ERP_CREDIT_ZERO_PAY_V.sql`；
   3. `pkg/CUX_ERP_CREDIT_ZERO_PAY_PKG.pck`（PROD 必须走 `$ebs-prod-compile` 规范流程）；
   4. `sql/release/register_cux_erp_credit_zero_pay_sqlplus.sql`；
   5. 回读 `ALL_OBJECTS`、`ALL_ERRORS`、并发程序 5 参数及请求组挂载。

### 10.2 回滚与应急方案

- **程序回滚**：执行 `sql/rollback/rollback_cux_erp_credit_zero_pay_sqlplus.sql` 停用/删除并发程序与包体（已创建的付款与标准虚拟银行账户均不受破坏，日志表保留供审计）。
- **单笔业务应急**：财务在「付款工作台」对误付 0 金额付款直接点 **「作废（Void）」** 即可立即恢复两张发票未付状态。

### 10.3 上线前主数据与配置清单

| 优先级 | 配置/治理项 | 涉及范围 | 说明 |
| :---: | :--- | :--- | :--- |
| **P0（上线必配）** | 配置历史隔离 Profile | 全局站点级 | 设置 `CUX_ERP_CREDIT_ZERO_START_DATE` 为上线启用日期（如 `2026-12-01`），隔离历史 `2026-03` 已关期旧票 `JT-ERS-28-02-26-4898/-1` |
| **P1（建议了解）** | 已有非标准名/错字虚拟银行的 OU | `190, 269, 611, 614, 623, 624`（缺「银行」）、`604`（错字 `总装`）、`117/214/626~632`（合建户） | V1.1 严格规则不会复用这些非标准名户，首次命中这些 OU 时将**自动新建规范命名的 `<公司>虚拟银行-应付总账中转`**（同用 `291104` 科目），财务若希望避免界面并存两个中转户，可提前将 `604` 错字更名或按需停用旧户 |
| **P2（建议整理）** | 类别为 `NULL` 与重名老户 | 类别空：`127, 147, 188, 189, 191, 193, 630`；重名：`120, 605, 144` | 程序已内置消歧与序列兜底，建议主数据团队择机补齐类别、失效多余重复户 |

---

## 11. 最终定稿口径签核表（V1.2）

| 编号 | 决策项 | 2026-12-07 最终定稿口径 |
| :---: | :--- | :--- |
| **Q1** | 发票类型范围 | **已定稿**：放开兼容 `MIXED`（正数 `STANDARD/MIXED` 且 `>0`；负数 `CREDIT/MIXED` 且 `<0`） |
| **Q2** | 虚拟银行查找与自动创建 | **已定稿**：一法人统一唯一标准户 **`<公司编码>虚拟银行-应付总账中转`**（**不加币种后缀**，不兼容老非标准名/错字/合建户）；未找到时按标杆自动新建本位币多币种户（`17553/17555` + `291104` + `MULTI_CURRENCY='Y'` + `PAYMENT_MULTI_CURRENCY='Y'` + `ZERO_AMOUNT_ALLOWED='Y'` + `CE_PAYMENT_DOCUMENTS`）；既有标准户缺多币种或 0 金额开关时自动单向补开（情形 D） |
| **Q3** | 发票入账前置要求 | **已定稿**：仅强制要求「已验证 (`APPROVED`) + 无暂挂」，不强制前置入账 |
| **Q4** | 付款类型 (`PAYMENT_TYPE_FLAG`) | **已定稿**：沿用系统自动虚拟支付惯例 `'Q'`（快速） |
| **Q5** | 控制日志表与视图 | **已定稿**：新建 `CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG`（含自动建户/补全审计留痕列）+ `APPS.CUX_ERP_CREDIT_ZERO_PAY_V` |

> **实施就绪状态**：设计文档 V1.2 已完成全量编码（含 V1.1 实测修复），已合入 `origin/main`（`19cb97a`，功能分支 `feature/2026-12-07-erp-credit-zero-pay` 保留供后续 PROD 发布）并在 **UAT 完成全链路端到端验证与 XLA 最终入账通过（7/7）**。

---

## 附录 B：UAT 部署与端到端实测验证记录（2026-12-07）

### B.1 UAT 部署结果核验（目标：`UAT / erpuatdb / UATCDB / APPS`）

| 序号 | 对象 / 配置项 | 实际状态 | 核验依据 |
| :---: | :--- | :---: | :--- |
| `1` | `CUX.CUX_ERP_CREDIT_ZERO_PAY_LOG`（表 + 4 约束 + 3 普通索引 + 2 唯一索引 + `CUX_ERP_CREDIT_ZERO_PAY_LOG_S` + 2 `APPS` 同义词） | **VALID** | `ALL_OBJECTS` 全部 `VALID`，33 列完整 |
| `2` | `APPS.CUX_ERP_CREDIT_ZERO_PAY_V`（监控查询视图） | **VALID** | `ALL_OBJECTS` `VALID`，实查返回全部 11 组测试记录 |
| `3` | `APPS.CUX_ERP_CREDIT_ZERO_PAY_PKG`（V1.1 Spec + Body） | **VALID** | `ALL_OBJECTS` 双 `VALID`，`ALL_ERRORS = 0` |
| `4` | 并发程序 `CUXERPCREDITZEROPAYMENT`（ID=`746445`，可执行 ID=`25622`） | **已注册** | ZHS=`CUX_ERP贷项发票反冲生成0金额付款` / US=`CUX: ERP Accrual Credit Invoice Zero Payment`，`RUN_ALONE_FLAG='N'`，5 个参数中英文提示与值集全部齐全 |
| `5` | 请求组挂载（5 个） | **已挂载** | `CUX_ALL(CUX)`、`CUX_US_FIN_All_Reports(CUX)`、`150_应付请求(SQLAP)`、`All Reports(SQLAP)`、`CUX_US_AP_All_Reports(SQLAP)` |
| `6` | Profile `CUX_ERP_CREDIT_ZERO_START_DATE`（ID=`13268`） | **已配置** | 站点级默认值 `2026-12-01`（ZHS/US 翻译齐全） |

### B.2 执行方式说明

- UAT 网关环境未配 SQL\*Plus 且本机旧版 DevSuiteHome SQL\*Plus 遇 `Error 46`，故表与视图经 `ebs_uat_mcp.execute_sql / execute_batch` 落地，包体与注册 PL/SQL 块经本机 Python `oracledb` 直连 `UAT(172.30.65.109:1552/ebs_UAT)`（预设 `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8` 并断言 `DB_NAME='UAT' AND USER='APPS'`）编译与校验，严格遵循先合入 `origin/main` 后落库的 Git 门禁。

### B.3 编译期与 UAT 实测修复清单

| 阶段 | 问题现象 | 根因定位 | 修复方案与提交 |
| :--- | :--- | :--- | :--- |
| 表脚本落库 | `GRANT ... TO APPS` 报 `ORA-01749` | 发布脚本以 `APPS` 会话执行，不能自授权 | 移除冗余 `GRANT ... TO APPS` 语句（`5168f02`） |
| 包体首编 | Body L1595 报 `PLS-00302: NETTING_ACCT_FLAG` | `CE_BANK_PUB.BANKACCT_REC_TYPE` 未暴露 `NETTING_ACCT_FLAG`（由 API 内部默认 `'N'`） | 移除该多余赋值（`5168f02`） |
| **UAT 真实并发实测** | 请求 `249400266` 正常完成但 `LOG.LAST_REQUEST_ID = -1` | `PROCESS_ONE_CREDIT_INVOICE` 调用 `INIT_AP_RESP_CONTEXT → FND_GLOBAL.APPS_INITIALIZE`，重置了 `FND_GLOBAL.CONC_REQUEST_ID` | `MAIN` 入口提前缓存 `G_CONC_REQUEST_ID`（V1.1，`83a3e7b`），重测请求 `249400267` 后 `LOG.LAST_REQUEST_ID` 与 `APH.REQUEST_ID` 均准确记录为 `249400267` |
| 参数提示核验 | US 语言参数提示仍为中文 | `FND_PROGRAM.PARAMETER` 动态分配列名，按 `ATTRIBUTE1..5` 硬编码未命中 | 改为按 `FND_DESCR_FLEX_COLUMN_USAGES.END_USER_COLUMN_NAME` 关联更新（`83a3e7b`），回读 5 参数 US 提示全部生效 |

### B.4 UAT 端到端功能实测记录（全部通过）

测试数据通过真实 EBS `APXIIMPT`（请求 `249400262/249400263/249400264` 全部 `C/C`）导入 23 张发票并经 `AP_APPROVAL_PKG.APPROVE` 真实校验：

| 用例编号 | 覆盖场景 | 测试发票 / 组织 | 实测关键证据 | 结果 |
| :--- | :--- | :--- | :--- | :---: |
| `TC01-Preview` | 预览模式零写库 | `100` `JTUAT0701` | `RETCODE=0`，`AP_CHECKS_ALL` 与 `LOG` 增量均为 `0` | **PASS** |
| `TC01-Std+T03+T05+T08` | 正数号入参自动拼 `-1` + 标准 CNY 0 元付款 + 打印反冲识别 + 同 OU 不同供应商隔离 | `100` `JTUAT0701` / `-1`（供应商 `20069` vs 隔离 `2988804`） | 生成 `CHECK_ID=3542788` (`AMOUNT=0/'Q'/2026-11-18/DOC_SEQ=2611200002`)；供应商 `20069` 两票 `Y` 且 `GET_AP_PRINT_APPROVAL_STATUS='审核反冲'`；供应商 `2988804` 原票 `N` 零波及 | **PASS** |
| `TC01-E016` | 已付清幂等防重 | `100` `JTUAT0701-1` | `RETCODE=2`，返回 `[E016]`，零新增付款 | **PASS** |
| `TC02-MIXED-RealCP` | `MIXED+MIXED` 兼容 + 真实并发请求 | `100` `JTUAT0702` / `-1` | 并发请求 `249400266` (`C/C`)，生成 `CHECK_ID=3542789` (`2026-11-20`/`DOC_SEQ=2611200003`) | **PASS** |
| `TC02-V11-ReqID` | 修复后真实并发请求 ID 留痕 | `100` `JTUAT0708` / `-1`（解冻后） | 并发请求 `249400267` (`C/C`)，生成 `CHECK_ID=3542795`，`LOG.LAST_REQUEST_ID = APH.REQUEST_ID = 249400267` | **PASS** |
| `TC03-USD-Reuse100` | 多币种 USD 直接复用 `100` CNY 虚拟银行（不选/不建 `_USD`） | `100` `JTUAT0703` / `-1` (`100 USD`, `7.12`) | 生成 `CHECK_ID=3542790`，命中 `BANK_ACCOUNT_ID=39051` (`100虚拟银行-应付总账中转`)，`AUTO_CREATED='N'`，`BASE_AMOUNT=0`，明细本位币和=`0` | **PASS** |
| `TC04-NegGates` | 批量 5 类负向门禁 | `100` `JTUAT0704~0708-1` | 全部拦截零付款，日志准确记录 `[E015]`（异汇率）、`[E014]`（金额不等）、`[E017]`（GL 倒挂）、`[E007]`（未验证）、`[E012]`（冻结计划行） | **PASS** |
| `TC05-VoidRerun` | 作废后重跑恢复 | `100` `JTUAT0701-1` | 作废 `3542788` 后重跑生成新 `CHECK_ID=3542791` (`DOC_SEQ=2611200005`)，`RETRY_COUNT=2` | **PASS** |
| `TC06A-AutoCreate190` | 情形 A：非标准名 `190` 严格新建多币种虚拟银行（含税票） | `190` `JTUAT0710` / `-1` (`1003.44 CNY`) | 预览零建户；正式自动新建 **`190虚拟银行-应付总账中转`**（`BANK_ACCOUNT_ID=498104`, `17553/17555`, `190291104`, `CNY`, `MC=Y`, `PMC=Y`, `ZERO=Y`, `190.0.291104.0.0.0.0`, `USE=18942`, `DOC=8719`, `CHECK PAY`）并完成付款 `3542792`，`AUTO_CREATED='Y'` | **PASS** |
| `TC06B-190-USD-Reuse` | `190` USD 票直接复用刚建好的多币种户 | `190` `JTUAT0711` / `-1` (`56.50 USD`) | 生成 `CHECK_ID=3542793`，复用 `BANK_ACCOUNT_ID=498104`，`190` 全库标准户总数=`1`（无 `_USD` 冗余） | **PASS** |
| `TC07-ScenarioD-128` | 情形 D：既有 `128` 标准户 `42076` 自动补开多币种标志 | `128` `JTUAT0712` / `-1` (`60.00 USD`) | 预览不改库；正式通过 `CE_BANK_PUB.UPDATE_BANK_ACCT` 将 `42076` 从 `('N','N','Y',6)` 升为 `('Y','Y','Y',7)`，原账号/科目全保留，`AUTO_CREATED='Y'`，付款 `3542794` 成功 | **PASS** |
| `TC08-MOAC-Prefix` | MOAC 防越权与非 `JT%` 拦截 | `102` 职责传 `ALL`/`100`/`BAD999` | 精准拦截返回 `[E001]` / `[E001]` / `[E003]` | **PASS** |
| `TC09-XLA-Final` | 真实 XLA 在线最终入账（`ACCOUNTING_PROGRAM_DOCUMENT`） | 全部 7 笔有效 0 元付款（`3542789~3542795`） | **7/7（100%）`ret=0`、`EVENT_STATUS='P'`、`PROCESS_STATUS='P'`、`AIP.POSTED_FLAG='Y'`、`NET_BAL=0`**（含自动建户 `190` CNY/USD 及情形 D `128` USD） | **PASS** |

### B.5 遗留与后续事项

1. **PROD 尚未部署**：本次仅完成开发、合入 `origin/main` 与 UAT 全量验收，功能分支 `feature/2026-12-07-erp-credit-zero-pay` 按规范保留；待您确认上线 PROD 时，再按 `$ebs-prod-compile` 规范发布并在上线后删除功能分支。
2. **UAT 样本留存说明**：上述 7 笔已通过 XLA 最终入账的 UAT 测试付款（`CHECK_ID=3542789~3542795`，单号 `2345571~2345577`）、新建的 UAT 银行 `190虚拟银行-应付总账中转`（`498104`）及升级的 `128` 银行（`42076`）均保留在 UAT 中，便于财务在 UAT 付款工作台与 `APPS.CUX_ERP_CREDIT_ZERO_PAY_V` 直观查验。
