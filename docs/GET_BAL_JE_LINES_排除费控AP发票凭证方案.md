# GET_BAL_JE_LINES 排除费控 AP 发票凭证方案

## 1. 背景与问题

`APPS.CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES` 当前取数范围包含了**费控（HEC）系统通过 AP 接口创建发票后生成的 GL 凭证**，这些凭证不应出现在给费控的余额分录数据中，需要排除。

## 2. 现状分析（已核实）

### 2.1 视图取数结构

`CUX_GL_BAL_JE_LINES_V` 由三段 UNION ALL 组成：

| 段 | 来源 | 说明 |
|----|------|------|
| 段1 | `GL_JE_HEADERS` + `GL_JE_LINES` | 排除 `JE_SOURCE IN ('Receivables','Payables')` 的普通日记账，`SOURCE_ID` / `ENTITY_CODE` 恒为 NULL |
| 段2 | 同段1 | `JE_SOURCE IN ('Receivables','Payables')` 且**不存在** SLA 关联（`GL_IMPORT_REFERENCES` ↔ `XLA_AE_LINES`），`SOURCE_ID` / `ENTITY_CODE` 恒为 NULL |
| 段3 | XLA/SLA 分支 | `TE.APPLICATION_ID IN (200,222)`，即 AP/AR 子模块产生的日记账，`ENTITY_CODE` 为 `AP_INVOICES`、`AP_PAYMENTS`、`TRANSACTIONS`、`RECEIPTS`、`ADJUSTMENTS` 等 |

**关键点**：费控 AP 发票走 AP 模块（application_id=200），其子账凭证进入段3，`ENTITY_CODE='AP_INVOICES'`，`SOURCE_ID` 即 `AP_INVOICES_ALL.INVOICE_ID`。

### 2.2 SOURCE_ID 跨实体复用（关键约束）

段3 的 `SOURCE_ID` 取自 `XLA_TRANSACTION_ENTITIES.SOURCE_ID_INT_1`，**含义随 `ENTITY_CODE` 变化，不是指向单一业务表的外键**：

| ENTITY_CODE | SOURCE_ID 含义 |
|-------------|---------------|
| `AP_INVOICES` | `AP_INVOICES_ALL.INVOICE_ID` |
| `AP_PAYMENTS` | `AP_CHECKS_ALL.CHECK_ID` |
| `TRANSACTIONS` | `RA_CUSTOMER_TRX_ALL.CUSTOMER_TRX_ID` |
| `RECEIPTS` | `AR_CASH_RECEIPTS_ALL.CASH_RECEIPT_ID` |
| `ADJUSTMENTS` | `AR_ADJUSTMENTS_ALL.ADJUSTMENT_ID` |

不同实体各自独立的 ID 序列会**撞号**。因此只要按 `AP_INVOICES_ALL.INVOICE_ID = L.SOURCE_ID` 关联，就**必须同时限定 `L.ENTITY_CODE = 'AP_INVOICES'`**，否则会把 ID 恰好相同的 AR 收款、AR 调整凭证一并误删。

UAT 实测（2026-01 起，`ENTITY_CODE <> 'AP_INVOICES'` 却被"只按 INVOICE_ID 关联"命中的行）：

| 环境 | ENTITY_CODE | 误命中行数 | 误命中凭证数 |
|------|-------------|-----------|-------------|
| UAT | `RECEIPTS` | 24 | 7 |
| UAT | `ADJUSTMENTS` | 2 | 1 |
| PROD | `RECEIPTS` | 33 | 10 |

PROD 数据量更大，撞号误命中面比 UAT 更宽（2026-08-08 经 `@TO_EBS_PROD_APPS` 只读实测，PROD 误命中全部落在 `RECEIPTS`），进一步说明"只按 INVOICE_ID 关联"的写法不能上 PROD。

典型样例：AR `ADJUSTMENT_ID = 97821` 撞上 AP `INVOICE_ID = 97821`（发票号 `LM1408250004`，`SOURCE='CUX_EMS_INVOICE'`，2014 年老单），导致 `JE_HEADER_ID=5095805`（2026-05 调整 CNY）的 2 行 AR 调整分录被误判为费控发票行。

### 2.3 费控发票识别特征（已核实）

费控系统创建 AP 发票的接口包 `CUX_EMS_AP_INTERFACE_PKG` 写入 `SOURCE = 'CUX_EMS_INVOICE'`（见接口包第 1272 行硬编码，以及 `CUX_PROCESS_DOC_HEC_UTIL_PKG.G_AP_IMPORT_SOURCE` 常量定义 = `'CUX_EMS_INVOICE'`）。该常量同时用于报销/预付两个业务包的防重校验与 `AP_INVOICE_ID` 回写口径，是稳定标识。

UAT 实测数据（2026-05 期间、`STATUS='P'`，视图 `ENTITY_CODE='AP_INVOICES'` 行通过 `SOURCE_ID` 关联 `AP_INVOICES_ALL`）：

| AP 发票来源 | 视图行数 | 涉及凭证数 |
|------------|---------|-----------|
| `AP_MATCH` | 6213 | 1 |
| `CUX_EMS_INVOICE`（费控） | 1706 | 10 |
| `Manual Invoice Entry` | 329 | 4 |
| `Receivables` | 10 | 1 |

→ 费控发票唯一稳定标识：**`AP_INVOICES_ALL.SOURCE = 'CUX_EMS_INVOICE'` + `ENTITY_CODE = 'AP_INVOICES'`**

## 3. 过滤方案（推荐方案 A）

在 `GET_BAL_JE_LINES` 的游标 `CUR_BAL_JE_LINES` 中，增加对费控发票的排除条件：

```sql
-- V1.6 排除费控系统(HEC)创建的AP发票凭证
-- SOURCE_ID 在本视图跨 ENTITY_CODE 复用（AP_PAYMENTS=CHECK_ID/RECEIPTS=CASH_RECEIPT_ID 等），
-- 必须先限定 AP_INVOICES 再关联发票表，否则会撞号误删 AR 收款、AR 调整分录
AND (L.ENTITY_CODE IS NULL
     OR L.ENTITY_CODE <> 'AP_INVOICES'
     OR NOT EXISTS (SELECT 1
                      FROM AP_INVOICES_ALL AI
                     WHERE AI.INVOICE_ID = L.SOURCE_ID
                       AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
```

- **口径**：`L.SOURCE_ID` 为 NUMBER，与 `AP_INVOICES_ALL.INVOICE_ID` 直接等值关联（无需 TO_NUMBER，走主键唯一扫描，无全表扫描风险）。
- **`ENTITY_CODE IS NULL` 分支的作用**：视图段1、段2（GL 普通日记账、无 SLA 关联的 AP/AR 日记账）`ENTITY_CODE` 与 `SOURCE_ID` 恒为 NULL，此分支显式保留这些行。
- **效果**：仅当分录行是 AP 发票子账且发票来源为 `CUX_EMS_INVOICE` 时排除；非费控发票、AR 凭证、手工凭证、GL 凭证全部保留。



UAT 实测对比（2026-05，`STATUS='P'`，含 V1.5 科目过滤 `GCC.DETAIL_BUDGETING_ALLOWED='Y'`，2026-08-08 重测）：

| 场景 | 行数 | 凭证数 |
|------|------|--------|
| 过滤前 | 10773 | 11 |
| 无 `ENTITY_CODE` 限定（错误写法） | 10456 | 9 |
| **本方案（含 `ENTITY_CODE` 限定）** | **10456** | **9** |

说明：V1.5 科目过滤上线后基线收窄，本窗口内两种写法结果相同（潜在撞号行已被科目过滤带走），但撞号风险客观存在（见 2.2），`ENTITY_CODE` 限定必须保留。本方案排除 317 行；2 个凭证整单排除（`5097802`、`5099803`），2 个凭证为费控与非费控混合（见 3.2）。PROD 同窗口实测：48282 行 / 390 凭证 → 46133 行 / 352 凭证，排除 2149 行 / 38 个费控凭证。

### 3.1 备选方案

| 方案 | SQL | 优缺点 |
|------|-----|--------|
| B. 按 `JE_SOURCE` 排除 | `AND L.JE_SOURCE <> 'Payables'` | 会**误删**所有 AP 手工发票、`AP_MATCH` 发票及全部 AP 付款凭证，不可行 |
| C. 改视图 | 在视图段3 加过滤 | `CUX_GL_BAL_JE_LINES_V` 为 2012 年遗留公共视图，被多处引用，影响面大，不推荐 |
| D. 仅按 `INVOICE_ID` 关联，不限定 `ENTITY_CODE` | 去掉方案 A 中的 `ENTITY_CODE` 判断 | 因 `SOURCE_ID` 跨实体撞号会误删 AR 凭证（见 2.2），**不可行** |




### 3.2 混合凭证会被"打散"与借贷平衡口径（V1.5 科目过滤后更新）

过滤是**行级**的。同一 `JE_HEADER_ID` 同时含费控与非费控分录时，凭证仍会返回，但只剩非费控部分。V1.5 科目过滤口径下 2026-05 实测混合凭证 2 个：

| JE_HEADER_ID | 费控行 | 非费控行 |
|--------------|-------|---------|
| 5098801 | 11 | 12 |
| 5099801 | 5 | 2 |

借贷平衡口径（重要变化）：原"过滤后借贷差额为 0"的结论在无科目过滤时成立。V1.5 科目过滤（`DETAIL_BUDGETING_ALLOWED='Y'`）上线后，科目过滤自身按科目摘除部分分录，凭证级借贷**不再保证平衡**：UAT 2026-05 实测过滤前 11 个凭证已有 10 个不平衡；本方案过滤后剩 9 个凭证、8 个不平衡，未新增不平衡类型。2 个混合凭证的不平衡额发生变化（5098801: -276,966.77 → -298,141.58；5099801: +25,734.24 → -132,743.36），原因是详预算科目上残留的费控行在该凭证内不构成借贷闭环。费控需求方需接受"仅返回详预算科目行、凭证级借贷不等"的口径。

### 3.3 费控发票的付款凭证一并排除（原待确认口径，已确认）

> 口径已于 2026-08-08 经费控需求方确认：付款凭证一并排除，混票付款单按整单排除。落地实现与实测基线见 3.4。

本方案只排除 `ENTITY_CODE='AP_INVOICES'` 的发票凭证，**未排除**这些发票付款后产生的 `ENTITY_CODE='AP_PAYMENTS'` 付款凭证。

UAT 实测（2026-01 起）：按 `AP_INVOICE_PAYMENTS_ALL.CHECK_ID` 追溯，费控发票对应的付款凭证有 **13276 行 / 240 个凭证**。这些行不会被 3 节的条件带走（直接用 `SOURCE_ID` 关联发票表命中 0 行，已验证）。

**注意**："命中 0 行"目前仅 UAT 验证；PROD 的 `CHECK_ID` 与费控 `INVOICE_ID` 撞号情况未实测。若采纳下方可选口径，须先在 PROD 复核撞号情况。（已复核：2026-08-08 UAT/PROD 实测验证脚本 Q2 `V17_EXCLUDED_COLLIDE=0`，撞号行未被误排除，见 3.4。）

该口径已确认追加（2026-08-08），采用写法如下（已实现为 V1.7，见 3.4）：

```sql
-- 可选：一并排除费控发票产生的付款凭证
AND NOT (L.ENTITY_CODE = 'AP_PAYMENTS'
         AND EXISTS (SELECT 1
                       FROM AP_INVOICE_PAYMENTS_ALL AIP,
                            AP_INVOICES_ALL         AI
                      WHERE AIP.CHECK_ID  = L.SOURCE_ID
                        AND AI.INVOICE_ID = AIP.INVOICE_ID
                        AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
```

**风险提示**：一张付款单可能同时支付费控与非费控发票，上述 `EXISTS` 会把整张付款单的分录全部排除。若需精确到"仅排除费控发票对应的付款金额行"，需按 `XLA_AE_LINES` 追溯到发票级别，复杂度显著上升。确认口径时须明确这一点。（已确认：按整单排除口径执行，见 3.4。）

### 3.4 V1.7 扩展：费控付款凭证与费控 GL 直连日记账排除（需求方已确认）

**背景**：费控需求方确认 `CUX_DOC_HEC_PCK` 等费控接口进入 EBS 的数据所产生的**全部总账凭证**都要排除。逐接口核实后，费控数据进入总账的触点及覆盖情况如下：

| 费控触点 | EBS 落点 | 总账凭证形态 | 覆盖 |
|---|---|---|---|
| 报销/预付发票导入（`CUX_EMS_AP_INTERFACE_PKG`） | AP 发票 `SOURCE='CUX_EMS_INVOICE'` | `ENTITY_CODE='AP_INVOICES'` 子账凭证 | V1.6 已排除 |
| 付款计划回传 | AP 付款单（`AP_CHECKS_ALL`） | `ENTITY_CODE='AP_PAYMENTS'` 子账凭证 | V1.7 排除 |
| 核销/取消核销 | 挂回被核销发票 | 发票实体凭证 | 随发票实体由 V1.6 覆盖 |
| GL 直连导入（`CUX_EMS_GL_IMPORT.IMPORT_HEC_GL_INTERFACE`） | GL 日记账 `USER_JE_SOURCE_NAME='费控导入'` | 普通日记账（视图段1） | V1.7 排除 |

V1.7 在游标 `CUR_BAL_JE_LINES` 的 V1.6 条件后追加两段：

```sql
-- V1.7 排除费控发票产生的AP付款凭证：SOURCE_ID 在 AP_PAYMENTS 实体下为 CHECK_ID，
-- 经 AP_INVOICE_PAYMENTS_ALL 追溯所付发票，发票 SOURCE='CUX_EMS_INVOICE' 即费控付款
AND NOT (L.ENTITY_CODE = 'AP_PAYMENTS'
         AND EXISTS (SELECT 1
                       FROM AP_INVOICE_PAYMENTS_ALL AIP,
                            AP_INVOICES_ALL         AI
                      WHERE AIP.CHECK_ID  = L.SOURCE_ID
                        AND AI.INVOICE_ID = AIP.INVOICE_ID
                        AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
-- V1.7 排除费控GL直连导入的日记账（USER_JE_SOURCE_NAME 由接口逐行传递，已核实）
AND (L.USER_JE_SOURCE_NAME IS NULL
     OR L.USER_JE_SOURCE_NAME <> '费控导入')
```

**判定依据**：

- 付款追溯链先限定 `ENTITY_CODE='AP_PAYMENTS'` 再经 `AP_INVOICE_PAYMENTS_ALL`（CHECK_ID ↔ INVOICE_ID 多对多）关联发票，防 SOURCE_ID 撞号（同 2.2 口径）。
- GL 直连标识：`IMPORT_HEC_GL_INTERFACE` 将接口表 `USER_JE_SOURCE_NAME` 逐行写入 GL 接口表并传递至 `GL_JE_HEADERS`；`'费控导入'` 为费控专用来源名。`'费用导入'`、`'EMS导入'`、`'中台导入'` 等其它导入来源**不在排除范围**（需求方已确认）。
- 混票付款单按**整单排除**执行（3.3 风险提示口径，需求方已确认接受）：只要付款单支付过任一张费控发票，该付款单全部分录排除。

**实测基线（2026-05、`STATUS='P'`，含 V1.5 科目过滤，2026-08-08 live）**：

| 环境 | Q1 BASE（行/凭证） | V1.6 后 | V1.7 后 | 新增排除 PAY/GL |
|---|---|---|---|---|
| UAT | 10773 / 11 | 10456 / 9 | **10455 / 8** | 1 行 / 0 行 |
| PROD | 48282 / 390 | 46133 / 352 | **46132 / 351** | 1 行 / 0 行 |

**边界说明**：

- PROD 自 2026 年起费控付款共 12 行分录 / 10 个凭证，涉及 12 张支票均为纯费控付款、无混票，"整单排除"当前无额外误删面。
- GL 直连两环境当前期间命中 0 行（接口表仅 2 行 NEW 未导入），条件为前瞻防御。
- 不平衡凭证不新增：UAT 10 → 8（V1.6 已述口径），V1.7 后 NEW_UNBAL=0；PROD 374 → 337，NEW_UNBAL=0。
- Q2 撞号保留检查两环境 `V17_EXCLUDED_COLLIDE=0`，非费控实体行未因 SOURCE_ID 撞号被误排除。

## 4. 影响与同步修改

### 4.1 游标 SQL 修改点

`CUX_DATABASE_HEC_PKG_V2.pck` 中 `CUR_BAL_JE_LINES` 游标的 WHERE 条件，在 `AND GCC.DETAIL_BUDGETING_ALLOWED = 'Y'`（游标末尾）追加第 3 节的过滤条件。

### 4.2 版本注释更新



```sql
-- V1.4 2026-08-07 echizen_hua 期间精确过滤：只返回指定会计期（原 >= 增量语义会跨期返回全部期间数据）。
```

版本口径说明：V1.4（期间精确过滤）在代码中已存在但 Update History 未登记，需补登；**V1.5 已被科目范围过滤占用**（commit e8c60e8，2026-08-08），因此本次费控排除改动版本号为 **V1.6**：

```sql
-- V1.6 2026-08-08 echizen_hua 排除费控AP发票凭证（ENTITY_CODE='AP_INVOICES' 且发票 SOURCE='CUX_EMS_INVOICE'）。
```

V1.7（2026-08-08 需求方确认 3.4 节后追加）：

```sql
-- V1.7 2026-08-08 echizen_hua 排除费控全触点凭证：费控发票的AP付款凭证（AP_PAYMENTS经AP_INVOICE_PAYMENTS_ALL追溯发票）与费控GL直连日记账（USER_JE_SOURCE_NAME='费控导入'）。
```

包规范（约第 391-411 行）与包体（约第 4060-4081 行）两处注释头都要同步。

同时顺带修正与 V1.4 语义变更相关的过时措辞：函数头参数说明 `P_PERIOD_NAME: 会计期间（下限过滤）` 改为 `会计期间（精确匹配）`，Description 中"按期间过滤"改为"按指定会计期（精确匹配）过滤"。

### 4.3 同步脚本（现有口径已与包脱节，需一并修正）

以下两个验证脚本的 `GET_BAL_JE_LINES` 查询段除了追加过滤条件，**既有口径本身也需修正**，否则验证不出结果：

`sql/test/verify_cux_database_hec_pkg_v2_get_info.sql`（第 485 行起）

| 问题 | 现状 | 应改为 |
|------|------|--------|
| ENTITY_CODE 条件错误 | `AND L.ENTITY_CODE IN ('109','627')` | 删除。`109`/`627` 是 OU short_code，误抄到 `ENTITY_CODE` 列；该条件在视图上返回 0 行（已实测） |
| 缺过账状态过滤 | 无 | 补 `AND L.STATUS = 'P'`（对齐包内 V1.3） |
| 期间过滤语义不一致 | `AND L.PERIOD_NAME >= '2026-05'` | 改为 `AND L.PERIOD_NAME = '2026-05'`（对齐包内 V1.4 精确匹配语义） |
| 缺科目范围过滤 | 无 | 补 `AND GCC.DETAIL_BUDGETING_ALLOWED = 'Y'`（对齐包内 V1.5 科目口径） |

`sql/postcheck/verify_cux_database_hec_pkg_v2_get_info.sql`（第 661 行起，段落注释已写"对齐 CUR_BAL_JE_LINES / I_PERIOD_NAME = '2026-05'"，但实际 SQL 未对齐）

| 问题 | 现状 | 应改为 |
|------|------|--------|
| 期间过滤语义不一致 | `AND L.PERIOD_NAME >= '2026-05'` | `AND L.PERIOD_NAME = '2026-05'`（对齐包内 V1.4） |
| 残留测试限制 | `AND ROWNUM <= 10` | 删除（包内 V1.1 已去掉 rownum 限制） |
| 缺过账状态过滤 | 无 | 补 `AND L.STATUS = 'P'` |
| 缺科目范围过滤 | 无 | 补 `AND GCC.DETAIL_BUDGETING_ALLOWED = 'Y'`（对齐包内 V1.5 科目口径） |

两处修正后再统一追加第 3 节的 V1.6 过滤条件，并追加基线核验 SQL（过滤前后行数/凭证数、费控残留=0、撞号行保留、不平衡凭证数对比），保证验证口径与包内游标一致。

### 4.4 接口入参说明

无需新增入参。`P_PERIOD_NAME`（期间）与 `P_COMPANY_CODE`（公司，可选）保持不变，过滤为无条件强制生效。

### 4.5 PROD 版本差异提醒

PROD 数据库现状已是 **V1.5**（`ALL_OBJECTS@TO_EBS_PROD_APPS` 显示 PACKAGE/PACKAGE BODY VALID，PACKAGE BODY LAST_DDL 2026-08-08 17:30:37；`ALL_SOURCE@TO_EBS_PROD_APPS` 可查到 V1.4 期间精确过滤与 V1.5 科目范围过滤 marker）。

本地 `pkg/CUX_DATABASE_HEC_PKG_V2_PROD.pck` 只是 **V1.1 之前的陈旧导出快照**（`GET_BAL_JE_LINES` 带 `AND rownum <= 10` 测试限制、无 `STATUS='P'` 过滤、无 `P_COMPANY_CODE` 参数、期间用 `>=` 语义），**不是部署基线**。

因此不存在"整体升版还是只带本次改动"的选择题：部署基线是 pushed HEAD 源码，整体编译 V1.6（含 V1.1~V1.5 累积改动）上 PROD，编译验收通过后重新导出刷新该快照文件并再次提交推送。

## 5. 验证步骤

1. 按 `CLAUDE.md` 第 8 节 Git 闭环先提交并推送 `origin/main`，再编译。
2. 编译包（Oracle MCP `execute_batch`，或 SQLPlus 前先设 `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8`）。
3. 查询 `ALL_OBJECTS` / `ALL_ERRORS` 确认 `CUX_DATABASE_HEC_PKG_V2` 状态为 `VALID` 且无编译错误。
4. 执行修正后的验证脚本，对照第 3 节实测基线核对行数与凭证数（V1.7 口径，2026-05：UAT 10773/11 → 10455/8（费控发票 317 行、费控付款 1 行、GL 直连 0 行）；PROD 同窗口 48282/390 → 46132/351（费控发票 2149 行、费控付款 1 行、GL 直连 0 行））。
5. 抽查费控凭证：取 `JE_SOURCE='Payables'`、`ENTITY_CODE='AP_INVOICES'`、`SOURCE_ID` 对应 `SOURCE='CUX_EMS_INVOICE'` 的发票行，确认不再出现在结果中。
6. 反向抽查防误删：执行验证脚本的撞号行检查，确认非 `AP_INVOICES` 行不因撞号被排除（过滤前后行数一致；UAT 当前窗口实测为 0）。注：`5095805` 凭证不在 V1.5 科目范围内，不进入基线。
7. 借贷平衡复核：按 `JE_HEADER_ID` 汇总，对比过滤前后差额 >0.005 的不平衡凭证数（UAT 2026-05 参考：10 → 8）；V1.5 科目过滤语义下凭证级借贷不保证平衡，重点确认不新增不平衡。
8. PROD 编译必须走 `$ebs-prod-compile` skill 流程。
