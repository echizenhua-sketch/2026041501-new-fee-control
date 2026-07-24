# HEC 应付发票负数 PO 匹配预检（V1.9）

**文档版本**：V1.0  
**日期**：2026-07-23  
**作者**：echizen_hua  
**项目**：2026041501-新费控系统项目  
**涉及包**：`APPS.CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG`  
**Git 提交**：`e5d7bd5`（已推送 `origin/main`）  
**UAT 编译**：PACKAGE / PACKAGE BODY **VALID**（2026-07-23 22:37:17）

---

## 1. 业务场景

### 1.1 背景

新费控 HEC 应付发票支持行级 `MATCH_QUANTITY`：

| 方向 | 含义 | 核心依赖 |
|------|------|----------|
| 正数 / 空 | 按接收事务占用可开票数量 | 净接收 − 已开票 |
| 负数 | 冲减已开票接收数量，生成负数量/负金额 AP 行 | **标准 API 已开票量 `BILLED_QTY`** |

负数冲减路径在 V1.6 已支持；V1.7 同 PO+物料按 `ABS(MATCH_QUANTITY)` 从小到大处理；V1.8 有 PO 匹配成功行时发票类型强制 `MIXED`。

### 1.2 问题场景

业务需要同一 PO / SKU 同时覆盖「当月接收 + 当月退货」：

| 项 | 值（UAT 样本） |
|----|----------------|
| 账套 | 100（EBS `ORG_ID=152` 奥飞娱乐） |
| PO | `CG2604030006` |
| 物料 | `654112` |
| 供应商 / 地点 | `319621` / `16821` |
| 5 月 RECEIVE 合计 | 4752 |
| 5 月 RETURN TO VENDOR | 3024 |
| 发运行净接收 | 1728（`QUANTITY_RECEIVED`） |
| 单价 | 10.7988 |

两种常见造数方式：

1. **同一张发票两行**：行 1 `MATCH_QUANTITY=4752`（接收），行 2 `MATCH_QUANTITY=-3024`（退货）  
2. **两张独立发票**：先接收正数票，再退货负数票  

### 1.3 改造前的缺陷

同票「接收 + 退货」且**无历史已开票**时：

1. 同 PO+SKU 按绝对值排序 → **负数行先处理**
2. 负数看 `BILLED_QTY`，当时为 0 → 行被 **SKIP/ERROR**
3. 正数行仍可能成功匹配净可开票量并生成 AP
4. 结果：**半成功**（正数进 AP、负数丢失），头可能 COMPLETE，但业务数量不完整

UAT 旧样本 `UAT_MIX_0723180006`：

| 行 | MATCH_QTY | 结果 |
|----|-----------|------|
| 1 接收 | 4752 | COMPLETE（实际只匹配净可开票 1728） |
| 2 退货 | -3024 | ERROR：候选接收事务均无可冲减已开票数量金额 |
| 头 | — | COMPLETE，生成 AP `2293536` |

分票「先正后负」链路本身是正确的（`UAT_RCV_*` → `UAT_RTV_*` 已验证负数冲减可用）。

---

## 2. 解决方案

### 2.1 选型

| 方案 | 思路 | 结论 |
|------|------|------|
| **A（采用）** | 写 AP 接口前预检所有负数 PO 行；`billed` 不足则整单失败 | 实现小、行为清晰、消灭半成功 |
| B | 负行实处理失败时 hard-fail | 可能已有部分写入，回滚要求高 |
| C | 仅改排序「先正后负」 | 行循环阶段尚未 IMPORT，ERP billed 仍看不到本票正数 |
| D | 同票两阶段 + 会话内拟开数量账本 | 支持同票一次闭环，但改动大，后续专项 |

**决策**：采用 **方案 A + 严格口径**。

### 2.2 业务规则（严格口径）

对发票中每个 `MATCH_QUANTITY < 0` 的行（视为 PO 冲减意图）：

1. 必须同时具备：`PO_NUMBER`、`ITEM_CODE`、头 `RECEIVE_START_DATE` / `RECEIVE_END_DATE`
2. 用与正式匹配相同的 `GET_PO_RECEIPT_LINES` 取候选 `RECEIVE/MATCH` 事务
3. 对每个候选 RT 调 `GET_RCV_INVOICE_QTY`，汇总 `BILLED_TXN_QTY`
4. 要求：

```text
SUM(BILLED_QTY of candidate RTs) >= ABS(MATCH_QUANTITY)
```

5. 任一负行不满足 → **整单 ERROR**
6. 预检 **只读**：不调用 `RESERVE_PO_RCV_MATCH_QTY`，不写 `AP_INVOICE_*_INTERFACE`

### 2.3 错误码

| 码 | 含义 | 说明 |
|----|------|------|
| **1045** | 负数 PO 匹配预检失败 | 本方案新增 |
| 1044 | AP 已生成后确认预占失败 | **已占用**，不可复用 |
| 1042 | 所有行/PO 行均未生成接口 | 原逻辑 |
| 1041 | 查询 PO 接收事务失败 | 原逻辑 |
| 1043 | 预占失败 | 原逻辑 |

### 2.4 预期业务影响

| 场景 | 改造前 | 改造后 |
|------|--------|--------|
| 同票正+负、无历史 billed | 半成功 | **整单 1045，不生成 AP** |
| 先正票再负票 | 正常 | 不变 |
| 历史 billed 充足的负票 | 正常 | 预检通过后正常 |
| 纯正数票 | 正常 | 不变（无负行直接通过预检） |

同票「从零接收+退货一次开完」在当前 ERP 口径下会整单失败——**这是预期**，提示业务：

- 拆成两张发票（先接收后冲减），或  
- 确保冲减前已有足够历史已开票量  

若未来强制同票闭环，需单独做方案 D。

---

## 3. 代码实现

### 3.1 文件清单

| 路径 | 说明 |
|------|------|
| `pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck` | 主源码 |
| `compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck` | 编译目录副本 |
| `compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql` | SQL 清单副本 |

### 3.2 版本

包头 Update History 增加：

```text
V1.9  2026-07-23  echizen_hua
  方案A：负数PO行写接口前预检，已开票量不足则整单失败(1045)
```

### 3.3 新增过程：`PRECHECK_NEGATIVE_PO_MATCH`

位置：包体 `GET_PO_RECEIPT_LINES` 之后、`PROCESS_ONE_REIMB_INVOICE` 之前。

主要步骤：

1. 默认 `X_RETURN_STATUS = S`
2. 扫描 `CUX_REIMB_INVOICE_L` 中 `MATCH_QUANTITY < 0` 的行
3. 无负行 → 直接成功
4. 信息完整性校验（PO / ITEM / 接收日期）
5. `GET_PO_RECEIPT_LINES` 取候选
6. 循环 `GET_RCV_INVOICE_QTY` 汇总 `BILLED_SUM`
7. `BILLED_SUM < ABS(MATCH_QUANTITY)` → 失败并带回 `X_FAIL_LINE_ID`
8. 全部通过 → 记日志返回成功

失败消息模板（节选）：

```text
负数 PO 匹配预检失败：已开票数量不足，无法完整冲减，行号=...
，需已开票数量>=N，当前可冲减已开票合计=M。
请先完成对应接收的正数开票后再提交退货冲减，或拆成两张发票。
```

### 3.4 调用点：`PROCESS_ONE_REIMB_INVOICE` 步骤 11.5

在币种精度初始化之后、步骤 12 逐行写接口 **之前**：

```text
PRECHECK_NEGATIVE_PO_MATCH(...)
IF 失败 THEN
  V_ERROR_CODE := '1045'
  SAVE_REIMB_LINE_ERROR(失败行)  -- 自治事务保留行错误
  RAISE ERROR1_EXP             -- 整单失败，主事务回滚接口写入
END IF
```

局部变量：`L_NEG_PRECHECK_FAIL_LINE_ID`。

### 3.5 未改动的逻辑（边界）

- 正数可开票截断：`LEAST(可开票, MATCH_QUANTITY)`
- 预占分向统计：正占可开票池，负占可冲减池
- V1.7 小数量优先排序
- V1.8 强制 MIXED
- 正数 PO 行失败仍可 skip（其它行成功可继续），**仅负数预检失败整单拦**

### 3.6 部署闭环（本项目 Git 规范）

```text
git fetch origin main
git checkout origin/main -- <包文件>
# 修改 → 同步 compile 副本
git add <三份文件>
git commit / git push origin main
# 再 UAT 编译
$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
sqlplus apps/...@ebs_UAT @pkg\CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck
# 验证 USER_OBJECTS / USER_ERRORS / ALL_SOURCE 关键字
```

---

## 4. 场景回测

### 4.1 环境

| 项 | 值 |
|----|-----|
| DB | UAT / `ebs_UAT` / APPS |
| 编译方式 | SQLPlus + `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8` |
| 源码关键字 | `PRECHECK_NEGATIVE_PO_MATCH` 命中 8 处 |
| 对象状态 | VALID，无 USER_ERRORS |

### 4.2 用例矩阵

| ID | 场景 | 数据要点 | 期望 | 实测 |
|----|------|----------|------|------|
| T1 | 同票正+负、无 billed | +4752 / -3024 | 整单 1045，无 AP | **通过** `UAT_PRE_0723223743` |
| T2 | 先正后负（分票） | RCV +576 → RTV -100 | 两票匹配成功 | **通过**（V1.9 前已验证；预检不破坏） |
| T3 | 仅正数 | +576 | 行为不变 | 预检空过，逻辑未改 |
| T4 | 负票 billed 充足 | 历史 billed ≥ \|MATCH\| | 预检通过并冲减 | 依赖 T2 同类链路 |
| T5 | 负票 billed 不足 | billed=50，MATCH=-100 | 1045 | 与 T1 同规则 |
| T6 | 负行缺 ITEM | MATCH&lt;0 且 ITEM 空 | 1045 信息不完整 | 规则已编码 |

### 4.3 T1 详录（V1.9 回归）

| 项 | 值 |
|----|-----|
| 发票号 | `UAT_PRE_0723223743` |
| HEAD_ID | 281585 |
| 行 1 | MATCH=4752，PROCESS_STATUS 仍为 **NEW**（未进入生成） |
| 行 2 | MATCH=-3024，PROCESS_STATUS=**ERROR** |
| 头 | INT_STATUS=**ERROR**，INT_CODE=**1045** |
| AP 张数 | **0** |

头消息摘要：

```text
负数 PO 匹配预检失败：已开票数量不足，无法完整冲减，行号=2，
PO_NUMBER=CG2604030006，ITEM_CODE=654112，MATCH_QUANTITY=-3024，
需已开票数量>=3024，当前可冲减已开票合计=0。
请先完成对应接收的正数开票后再提交退货冲减，或拆成两张发票。
```

### 4.4 改造前对照（半成功，问题复现）

| 项 | 值 |
|----|-----|
| 发票号 | `UAT_MIX_0723180006` |
| HEAD | 281582 COMPLETE |
| AP | 2293536 MIXED，正数 1728 匹配 |
| 负行 | ERROR 无可冲减 |
| 结论 | 半成功，V1.9 后同场景应直接 1045 |

### 4.5 分票先正后负（负数链路可用）

| 票 | 结果 | 说明 |
|----|------|------|
| `UAT_RCV_0723181725` | AP 2293537，+576 @ RT 25705653 | 正数匹配成功 |
| `UAT_RTV_0723181725` | AP 2293538，-100 @ 同 RT | 负数冲减成功；付款计划合并金额为负报错属付款计划规则，非匹配失败 |
| 清理 | 行 DISCARD + 头取消收口；预占 STATUS→ERROR 释放 | 标准 cancel 曾被 PO CLOSE_AUTO 阻断 |

### 4.6 数量口径补充（非预检本身，但业务必知）

1. **正数写大了会按可匹配截断**，不会按接口数硬开  
   - 例：MATCH=4752，净可开票 1728 → 只开 1728  
2. **先正后负不会把净开票冲超净接收**  
   - 正：≤ 可开票；负：≤ 已开票  
3. **先负后正且无历史 billed**：负冲不了；V1.9 后若同票含负行会整单失败  

---

## 5. 可能遗留问题

### 5.1 功能 / 业务

| # | 问题 | 影响 | 建议 |
|---|------|------|------|
| L1 | 同票无法「从零一次开接收+退货」 | 业务若坚持同票一次提交会 1045 | 文档化；或立项方案 D（会话拟开账本） |
| L2 | 严格口径要求 `billed ≥ \|MATCH\|` 完整冲减 | 部分冲减被拒绝 | 若业务要「能冲多少冲多少」需改宽松口径 |
| L3 | 预检未扣「他单 NEW 负预占」 | 极端并发下预检通过、实处理预占失败 | 可二期在预检中叠加预占可用量 |
| L4 | 纯负票付款计划合并金额为负 | 匹配成功但付款计划 ERROR | 付款计划包规则，非本预检范围 |
| L5 | AP 自动税行导致 LINE VARIANCE 暂挂 | 头行金额不一致 | 标准税行为，既有提示路径 |

### 5.2 工程 / 运维

| # | 问题 | 影响 | 建议 |
|---|------|------|------|
| L6 | MCP `execute_batch` 对本地路径偶发「文件不存在」 | 编译需改 SQLPlus 直连 | 保留 SQLPlus 编译兜底 |
| L7 | 标准 `AP_CANCEL` 遇 PO CLOSE_AUTO 失败 | 测试票清理需 DISCARD+头收口 | 测试清理脚本固化 |
| L8 | 预占 STATUS 仅 `NEW/COMPLETED/ERROR` | 不能写 CANCELLED | 释放占用用 ERROR |
| L9 | 错误码 1044 历史语义 | 文档/监控若混用会误判 | 监控与手册统一 1045=负预检 |

### 5.3 测试缺口

| # | 缺口 | 建议 |
|---|------|------|
| T-Gap1 | V1.9 后未再跑「billed 充足负票」完整 e2e | 补一条：先正票 COMPLETE，再负票 1045 不触发 |
| T-Gap2 | 多负行、仅一行不足 | 造两负行，确认首个失败行 ID 与整单拦 |
| T-Gap3 | 负行 PO 存在但接收日期外 | 确认 1045「未匹配到接收事务」文案 |
| T-Gap4 | PROD 未发布 | 按 `ebs-prod-compile` skill 另走 PROD 门禁 |

---

## 6. 结论

1. **业务问题**：同票先负后正 + 无 billed → 负数丢失、正数半成功。  
2. **解决方案**：写接口前严格预检，`billed ≥ \|MATCH_QTY\|`，失败整单 **1045**。  
3. **代码**：V1.9 `PRECHECK_NEGATIVE_PO_MATCH` + 步骤 11.5 调用；Git `e5d7bd5`。  
4. **回测**：UAT 编译 VALID；同票无 billed 样例整单 ERROR、AP=0。  
5. **遗留**：同票一次闭环需方案 D；付款计划负金额、税行暂挂、PROD 发布另跟踪。

---

## 7. 参考

- 包源码：`pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck`
- 历史 PO 匹配方案：`docs/应付发票PO匹配行生成逻辑落地方案.md`
- 历史测试：`docs/应付发票PO匹配行测试报告.md`
- 负数量 e2e 脚本：`sql/test/verify_reimb_po_negative_match_e2e_uat_sqlplus.sql`
