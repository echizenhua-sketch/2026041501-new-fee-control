# HEC 应付发票负数 PO 匹配（V2.1 同票闭环 + V2.2 预占口径修复）

**文档版本**：V2.2
**日期**：2026-07-25（V2.2 修复 D1）
**作者**：echizen_hua
**项目**：2026041501-新费控系统项目
**涉及包**：`APPS.CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG`、`APPS.CUX_PROCESS_DOC_HEC_UTIL_PKG`
**Git 基线**：`4c9b719`（V2.2 修复 D1）
**UAT 编译**：REIMB / UTIL 两包 PACKAGE / PACKAGE BODY **VALID**（2026-07-25 16:27:19，DB=UAT/APPS，ALL_ERRORS=0）
**UAT 回归**：第一批 PASS=20 FAIL=0；第二批 PASS=25 FAIL=0 SKIP=1（详见 §7、§13.3）
**取代**：V1.9 仅看 ERP `BILLED` 的方案 A；V2.0 半成功缝与 POS 假失败已由 V2.1 修补

---

## 1. 业务目标（已确认）

| 要求 | 口径 |
|------|------|
| 负向 | **必须完整冲减**；冲不满整单失败，禁止 skip |
| AMOUNT | **暂不支持负匹配**（1046）；候选中任一 AMOUNT 即 1046 |
| 同票闭环 | 同发票同 `PO_NUMBER + ITEM_CODE` 正负可合并预检；负行可用本票正拟开量 |
| 组键 | 严格 **`PO_NUMBER + ITEM_CODE`** |
| NET=0 | 如 +100/-100 且 `POS_EFFECTIVE ≥ 100` → **通过**，可不依赖历史 BILLED |
| null 正 MATCH | 同组存在 `MATCH IS NULL` 非负行 → **全量正匹配意图**，`POS_EFF = POS_AVAIL` |
| 正行 skip | 若导致实处理负向冲不满 → **整单失败（1047）** |
| 负行无候选 | 预检阶段 **1045**；实处理阶段 **1047**（兜底），均禁止半成功 |

---

## 2. 为什么 V1.9 / V2.0 不够

### V1.9

只校验 `SUM(ERP.BILLED) >= |MATCH|`：同票无历史 billed 时，即便有足够正行可开票也会 **1045**。
且预检冲满不绑定实处理，负行可部分成功。

### V2.0 已补闭环，但仍有缝

1. 负行 `GET_PO_RECEIPT_LINES` 返回 COUNT=0 时仍 **CONTINUE** → 正成功负 skip 半成功
2. `MATCH IS NULL` 正行不计入 `POS_DECLARED` → 同票 null 正 + 负 **假 1045**
3. 候选同时含 QUANTITY+AMOUNT 时预检可过、实处理再 1046

V2.1 针对以上三点修补。

---

## 3. 合并预检公式（V2.1）

按 **同一发票 + `PO_NUMBER` + `ITEM_CODE`** 分组（`PRECHECK_NEGATIVE_PO_MATCH`）：

```text
POS_DECLARED     = Σ max(MATCH, 0)
NEG_DECLARED     = Σ abs(min(MATCH, 0))
POS_AVAIL        = Σ max(候选 RT 的 QTY_INVOICED, 0)   -- 仅 QUANTITY 匹配基
UNLIMITED_POS    = 组内是否存在 MATCH IS NULL 的行
POS_EFFECTIVE    = POS_AVAIL                         -- 若 UNLIMITED_POS
                 = min(POS_DECLARED, POS_AVAIL)      -- 否则
ERP_BILLED_SUM   = Σ max(ERP.BILLED, 0)

通过条件：NEG_DECLARED ≤ POS_EFFECTIVE + ERP_BILLED_SUM

任一候选 MATCHING_BASIS = AMOUNT → 1046（不再要求“仅 AMOUNT”）
```

`POS_AVAIL` / `ERP_BILLED_SUM` 均来自 `GET_RCV_INVOICE_QTY`（标准 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES`），
**不扣减 `CUX_HEC_PO_RCV_MATCH_QTY` 同向预占**，这是已知缺陷 D1（见 §10）。

特例：

| 场景 | 结果 |
|------|------|
| 仅负行，`POS_EFF=0`，只看 BILLED | BILLED 不足 → 1045 |
| NET=0（+100/-100）且 `POS_EFF≥100` | 通过 |
| null 正 + 负，且 `POS_AVAIL ≥ \|负\|` | 通过（V2.1） |
| 候选含 AMOUNT | 1046 |
| 信息不完整（缺 PO/ITEM/接收日期） | 1045 |
| 负行组候选 COUNT=0 | 1045（预检先拦截，见 §5.1） |

---

## 4. 实处理规则

| 步骤 | 行为 |
|------|------|
| 行排序 | 同 PO+ITEM：**先非负后负**；组内仍 `ABS(MATCH)` 小优先 |
| 正 QUANTITY 成功预占 | `SESSION_DELTA(RT) += reserved`（按 RT 记账，带符号代数相加） |
| 负 QUANTITY | `EFFECTIVE_BILLED = ERP.BILLED + SESSION_DELTA(RT)` |
| 负 AMOUNT 候选 | **1046** 整单失败 |
| 负行候选 COUNT=0 | **1047** 整单失败（兜底，正常路径已被预检 1045 拦截） |
| 负行 `VALID=0` 或 `REMAIN_MATCH_QTY < 0` | **1047** 整单失败，**禁止 skip** |
| 正数 | 仍可截断/skip；若因此负冲不满 → 1047 |

预占仍走 `CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY`，负向传入有效可用量，不改 UTIL。

### 4.1 整单失败为什么不会留下半成功（关键论证）

这是"禁止半成功"能否成立的依据，必须与代码顺序绑定看：

1. AP **行**接口 `AP_INVOICE_LINES_INTERFACE` 在行循环内逐行 INSERT，未提交。
2. AP **头**接口 `AP_INVOICES_INTERFACE` 写在行循环**之后**，`AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES` 更在其后。
3. 因此负行 1046/1047 抛 `ERROR1_EXP` 时，`V_AP_INVOICE_ID` 必为 NULL，异常分支走 ELSE：
   `ROLLBACK` 清掉已写的正数接口行 + `ERROR_PO_RCV_MATCH_QTY` 把本单 NEW 预占改 ERROR + 头状态 `ERROR`。
4. 行级错误由 `SAVE_REIMB_LINE_ERROR`（`PRAGMA AUTONOMOUS_TRANSACTION`）独立提交，回滚后仍可追溯。

结论：负行失败 → 无 AP 发票、无残留接口行、无残留预占。T7 用例即验证这条链路。

---

## 5. 错误码

| 码 | 含义 | 触发位置 |
|----|------|------|
| **1045** | 合并预检不足（**V2.2 起含在途预占占满**）/ 信息不完整 / 无 QUANTITY 候选 / **负行组无候选事务** | `PRECHECK_NEGATIVE_PO_MATCH`（写接口前） |
| **1046** | AMOUNT 暂不支持负匹配 | 预检（任一 AMOUNT）或实处理（负行遇 AMOUNT 候选） |
| **1047** | 实处理负向未冲满 / `VALID_RT_COUNT=0` / 负行候选 COUNT=0（兜底） | 行循环实处理 |
| 1041/1043 | 查询接收事务失败 / 预占失败 | 原逻辑 |
| 1025 | 未预期异常（含 AP 后置计税等下游失败） | 主异常分支 |

### 5.1 1045 与 1047 的边界（运维监控口径）

"负行无候选"在正常单线程路径下**只会出现 1045**，不会出现 1047：

- 预检与实处理调用 `GET_PO_RECEIPT_LINES` 的入参完全一致（同 PO、同 ITEM、同供应商/地点、同 OU、同币种、同接收日期窗）。
- 预检的 `L_RECEIPT_LINES.COUNT = 0` 分支先于行循环返回 1045，整单不进实处理。
- 实处理里的 COUNT=0 → 1047 是**防御性兜底**，只在候选集在同一次运行中发生变化时才可达（例如预检后 PO 被关闭、接收被更正）。

监控与运维手册按此配置：**1045 = 负向预检拦截（含无候选、含在途预占占满）**，
**1047 = 已进实处理但冲不满**。
V2.1 变更清单第 1 条的实际收益是"消除 CONTINUE 半成功"，不是新增一个常见错误码。

**V2.2 起 1047 进一步变罕见**：预检已扣在途预占，可用量不足的场景会提前以 1045 拦下。
1047 主要留给"预检与实处理之间候选集/额度发生变化"的并发或数据变更场景。
生产上出现 1047 应视为需要排查的异常信号，而非常规业务拒绝。

---

## 6. 代码落点

| 位置 | 变更 |
|------|------|
| 包头 History | V2.0 + **V2.1** |
| `PRECHECK_NEGATIVE_PO_MATCH` | 分组 + POS_EFF；V2.1：UNLIMITED_POS、任一 AMOUNT→1046、失败行 KEEP 绑定、异常兜底 FAIL_LINE_ID |
| `C_INVOICES_L` ORDER BY | 同 PO+ITEM 先非负后负，再 `MATCH IS NULL` 靠后、`ABS(MATCH)` 小优先 |
| `PROCESS_ONE_REIMB_INVOICE` | 会话账本 `L_SESSION_DELTA`；负 AMOUNT 1046；负未冲满 1047；V2.1 负行 COUNT=0→1047 |
| 11.5 调用点 | 使用预检返回错误码写头/行错误后 `RAISE ERROR1_EXP` |

文件：

- `pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck`
- `compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck`
- `compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql`

---

## 7. 回测矩阵

### 7.1 第一批（2026-07-24 14:55，脚本 `verify_reimb_v21_four_e2e_uat_sqlplus.sql`）

| ID | 场景 | 期望 | 实测 |
|----|------|------|------|
| T1 | 同票 +100/-100，可开满，billed=0 | 成功（同票闭环） | **PASS** `UAT_V21_T1_0724145521` HEAD=281587 AP=2293540 MIXED，行双 COMPLETE，AP ITEM 净数量=0 |
| T-null | null 正 MATCH + 负 100，POS_AVAIL≥100 | 预检通过并冲减 | **PARTIAL** `UAT_V21_TN_0724145521` HEAD=281588 AP=2293541，L2 COMPLETE、未 1045；但 INT_CODE=**1025**（AP 计税 ORA-20001），详见 §7.3 |
| T-cnt0 | 负行无候选（接收窗 2099-01） | 1045，无 AP | **PASS** `UAT_V21_TC0_0724145521` INT=ERROR/**1045**「未匹配到接收事务」，AP=0 |
| T2 | 同票 +4752/-3024，可开 < 负 | 1045，无 AP | **PASS** `UAT_V21_T2_0724145521` INT=ERROR/**1045**，NEG=3024，POS_EFF+BILLED=1728，AP=0 |

第一批断言结果：`SUMMARY PASS=20 FAIL=0`（含 1 条静态源码检查 + T1/T-null/T-cnt0/T2 断言）。
注意：该 20 条断言只覆盖上述 4 个场景，T-null 的 1025 未被断言拦截（当时断言只校验"非 1045"）。

### 7.2 第二批（脚本 `verify_reimb_v21_t567_e2e_uat_sqlplus.sql`）

执行时间 2026-07-25 16:11，结果 **`SUMMARY PASS=24 FAIL=0 SKIP=1`**。

| ID | 场景 | 期望 | 实测（UAT 2026-07-25 16:11） |
|----|------|------|------|
| T5-pos | 分票第一票：纯正向 +200 | COMPLETE 并开票 | **PASS** `UAT_V21B_T5P_0725161102` HEAD=281606 AP=2293546 MIXED，AP ITEM 数量=+200 |
| T5-neg | 分票第二票：纯负向 -100，用历史 BILLED 冲减（同时覆盖 T4） | 预检通过并冲减 | **PASS** `UAT_V21B_T5N_0725161102` HEAD=281607 AP=2293547 MIXED，AP ITEM 数量=**-100**，未 1045/46/47 |
| T6 | 负行组候选含 AMOUNT 匹配基 | **1046**，无 AP | **静态 PASS + e2e SKIP**（预检/实处理各一处 1046 分支已确认；UAT/PROD 无 AMOUNT 基数据，见 §7.4） |
| T7 | 预检过、正行实处理被截断致负冲不满 | **1047**，无 AP，无残留接口行/预占 | **PASS** `UAT_V21B_T7_0725161102` HEAD=281608 INT=ERROR/**1047**，`MATCH=-736 剩余=-400`，AP=0、接口行残留=0、NEW 预占残留=0 |
| T3 | 仅 -100，POS_EFF=0 且 BILLED=0 | 1045 | **PASS** `UAT_V21B_T3_0725161102` HEAD=281605 INT=ERROR/**1045**，`NEG=100 POS_EFF=0 BILLED=0`，AP=0，负行 ERROR |

T7 是"禁止半成功"的完整证据链：整单 1047 的同时，`AP_INVOICES_ALL` 无记录、
`AP_INVOICE_LINES_INTERFACE` 按 `ATTRIBUTE11=HEAD_ID` 查残留为 0、
`CUX_HEC_PO_RCV_MATCH_QTY` 无 `STATUS='NEW'` 残留，与 §4.1 的论证一致。

脚本注意事项：`SET SERVEROUTPUT ON SIZE UNLIMITED` 在 DevSuiteHome 自带的旧版 SQL*Plus 上会被拒绝
（`用法: SET SERVEROUTPUT ...`）并**静默丢弃全部断言输出**，脚本仍会跑完业务逻辑。
本脚本已改用 `SIZE 1000000`。首轮执行（16:08）即因此丢失日志，业务结果与第二轮一致。

样本 PO（第一批）：`CG2604030006` / 物料 `654112` / 公司 100（OU 152）/ 供应商 319621·16821 / 接收期 2026-05。
样本 PO（第二批 T5/T7）：`RE20260519080421` / 物料 `583824` / RT `25864110` / QTY=936 / BILLED=0 / 单价 39.271859 / 接收日 2026-05-19，同供应商地点 319621·16821，`CUX_HEC_PO_RCV_MATCH_QTY` 无历史预占。
样本 PO（T3）：`RE20260519080449` / 物料 `466009-3` / RT `25864144` / QTY=3363 / BILLED=0 / 单价 7.397523。

### 7.3 T-null 的 1025 需要单独定位（不是可忽略的括注）

实测结果：`AP_INVOICES_ALL` 2293541 生成成功，4 条 ITEM 行（+476/+576/+576/-100，行合计 16500.57），
但头 `INVOICE_AMOUNT=0`、`INT_CODE=1025`，异常来自 `AP_APPROVAL_PKG` 计税 `ORA-20001`。

根因指向**头金额与行合计不一致**，而非负匹配逻辑本身：
`MATCH IS NULL` 的正行按"全量可开票"展开为 3 条接口行（合计 1628 件），远超测试造单时头上给的 `ENTERED_AMOUNT`。
代码对该差异只记日志不报错（"方案 A"，见 `PROCESS_ONE_REIMB_INVOICE` 头行差额日志），交由 AP 验证暂挂处理。

同类证据：`UAT_V21B_NULL_0724152321`（HEAD=281597，AP=2293542）明确回写"头金额=0，行合计=-1220.26，HOLDS_COUNT=1"。

结论：null 正 MATCH + 负行是 V2.1 专门放开的场景，但**在头金额口径上与 HEC 传入值天然冲突**。
上 PROD 前需业务确认：null 全量匹配的票据，头金额是否允许由匹配结果反写，或该组合是否应禁止。
本项不属于 1045/1046/1047 判定问题，但会造成"发票已生成 + 带错误码 + 可能暂挂"的观感问题。

### 7.4 T6（AMOUNT 匹配基）当前无法在 UAT 造真实数据

已核查 UAT 与 PROD 的 `PO_LINE_LOCATIONS_ALL.MATCHING_BASIS` 分布（2026-07-25）：

| 环境 | QUANTITY | NULL | AMOUNT |
|------|---------:|-----:|-------:|
| UAT | 6,211,139 | 4,830,441 | **0** |
| PROD | 6,389,858 | 4,847,779 | **0** |

两个环境都没有 `MATCHING_BASIS='AMOUNT'` 的发运行，因此：

- 1046 分支在真实数据上**不可达**，属于纯防御性拦截。
- T6 只能做**源码静态断言**（确认预检与实处理各有一处 1046 分支），不做 e2e。
- §10 缺陷 D2（AMOUNT 收窄影响面）的实际风险因此降为**理论风险**：现网无 AMOUNT 基 PO 行，收窄不会挡住任何现有业务。

### 7.5 覆盖度汇总

| 规则 | 覆盖用例 | 状态 |
|------|------|------|
| 同票正负合并、NET=0 可通过 | T1 | PASS |
| null 正 MATCH 计入 POS_EFF（不假 1045） | T-null | PASS（但带 D3 头金额问题） |
| 合并预检不足 → 1045 | T2、T3 | PASS |
| 负行无候选 → 1045 | T-cnt0 | PASS |
| 分票、历史 BILLED 冲减 | T5-pos、T5-neg | PASS |
| 实处理负向冲不满 → 1047 且禁止半成功 | T7 | PASS |
| AMOUNT 负匹配 → 1046 | T6 | 静态 PASS，e2e 不可达 |

### 7.6 编译门禁

UAT PACKAGE / PACKAGE BODY VALID（2026-07-24 14:43:46），`USER_ERRORS=0`。
编译门禁不能替代业务回测；两批回测已完成，剩余阻断项见 §12。

---

## 8. 部署闭环

```powershell
git fetch origin main
# 改包 + 同步 compile 副本 + 更新本文档
git add pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck `
        pkg/CUX_PROCESS_DOC_HEC_UTIL_PKG.pck `
        compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck `
        compile/code/package/CUX_PROCESS_DOC_HEC_UTIL_PKG.pck `
        compile/code/sql/150_pkg_CUX_PROCESS_DOC_HEC_UTIL_PKG.pck.sql `
        compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql `
        docs/HEC应付发票_负数PO匹配_V2.2_同票闭环业务实现与回测.md
git commit -m "<变更说明>"
git push origin main

$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
# 路径含中文时先拷到 ASCII 目录再 sqlplus
# sqlplus apps/...@ebs_UAT @CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck
```

PROD 编译必须先走 `$ebs-prod-compile` skill，并按其 Git gate / Target gate / Precheck 流程执行。

**编译顺序（V2.2 起强制）**：先 `CUX_PROCESS_DOC_HEC_UTIL_PKG`，再 `CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG`。
REIMB 的预检调用了 UTIL 新增的 `GET_PO_RCV_OCCUPIED_QTY`，UTIL 未先编译会导致 REIMB 包体编译失败（PLS-00302）。

**重编译 UTIL 会级联失效依赖包，必须一并重编并复查**：UTIL 包规范变更后，以下包体会变 INVALID，
虽然 Oracle 会在首次调用时自动重编译，但上线时应显式重编，避免业务时段首调失败：

```sql
ALTER PACKAGE CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG COMPILE BODY;
ALTER PACKAGE CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG COMPILE BODY;
ALTER PACKAGE CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG COMPILE BODY;
```

UAT 已验证：重编后 HEC 链路 6 个包（UTIL / REIMB / PCK / CREDIT_ZERO / PREPAY_INVOICE / PREPAY_UNAPPLY）
包规范与包体全部 VALID（2026-07-25 16:46:59）。
上线后必须查 `ALL_OBJECTS` 确认这 6 个包无 INVALID，并查 `ALL_ERRORS` 为空。

---

## 9. 版本差异摘要

| 场景 | V1.9 | V2.0 | V2.1 |
|------|------|------|------|
| 同票正+负、无 billed，正可开 ≥ 负 | 1045 | 可成功 | 可成功 |
| null 正 + 负、可开 ≥ 负 | 1045 | **假 1045** | **通过**（但见 §7.3 头金额问题） |
| 负行候选 COUNT=0 | skip 风险 | **仍 skip** | 预检 1045 拦截；实处理 1047 兜底 |
| 候选含 AMOUNT | 旧金额冲减 | 预检或过、实处理 1046 | **预检即 1046** |
| 负行实处理未冲满 | 可能半成功 | 1047 | 1047 |

---

## 10. 已知缺陷与残留风险

### D1（已修复，V2.2 / 2026-07-25）预检不扣 CUX 同向预占，多票顺序执行即可命中

> **修复状态**：已在 V2.2 修复并通过 UAT 两批回归。以下保留问题原貌与证据，供回溯。
> 修复实现见 §13。

不是"极端并发"问题，单线程顺序跑同一 PO 的多张票就会出现：

- 预检的 `POS_AVAIL` / `ERP_BILLED_SUM` 取标准 API 净量，**不看** `CUX_HEC_PO_RCV_MATCH_QTY`。
- 实处理的 `RESERVE_PO_RCV_MATCH_QTY` 会扣减 `NEW` + 有效 `COMPLETED` 预占。
- AP Import 是异步的：第一张票 COMPLETE 后预占已置 `COMPLETED`，但 `RCV_TRANSACTIONS.QUANTITY_BILLED` 尚未更新。
  此时第二张同 PO 票预检看到未扣减的旧数 → **预检过、实处理 1047 或 1043**。

**证据一（静态口径差，RT `25705653`，2026-07-24 三张测试票之后）**：

| 口径 | 数值 |
|------|-----:|
| `RCV_TRANSACTIONS.QUANTITY` | 576 |
| `QUANTITY_BILLED`（ERP） | 276 |
| ERP 视角可开票 `POS_AVAIL` | 300 |
| CUX 同向正预占（NEW+COMPLETED） | **576** |
| CUX 同向负预占 | **300** |

预检会认为还有 300 可开，实际 CUX 侧已被占满。第一批 T2 实测 `POS_AVAIL=200`（非理论 1728）即此现象。

**证据二（T7 直接复现，2026-07-25）**：T7 用例正是靠这个缺口构造出来的，缺陷已从推断变为确证。

RT `25864110` 在 T7 执行前：`QTY=936`、`ERP_BILLED=200`、ERP 可开票 `736`，
但 CUX 正预占已达 `400`，实际可预占仅 `336`。
造单申报 `+736 / -736`：预检按 ERP 口径 `POS_EFF+BILLED = 736+200 ≥ 736` **通过**，
实处理正行只拿到 `336`，负行剩余 `-400` 冲不满 → **1047**。

即：**预检通过、实处理失败**这条路径已在 UAT 稳定复现，不需要并发。
好的一面是失败姿态正确（整单 ERROR、无 AP、无残留）；坏的一面是本该在预检阶段以 1045 拦掉，
现在浪费了一次完整的行循环与预占/释放，且用户看到的是 1047 而非更准确的"可用量不足"。

**修复方式**：见 §13。预检在累加 `POS_AVAIL` / `ERP_BILLED_SUM` 时各扣一次同 RT 同向预占，
口径与 `RESERVE_PO_RCV_MATCH_QTY` 一致。宁可预检早失败，也不要预检过后实处理 1047。

### D2（理论风险）任一 AMOUNT 即 1046 是行为收窄

同 PO+ITEM 跨多发运行时匹配基可能不同；只要组内有负行且候选含 AMOUNT，整单失败，包括本可正常匹配的正行。
按 §7.4 核查，UAT/PROD 均无 `MATCHING_BASIS='AMOUNT'` 数据，现阶段无实际影响。若未来启用金额匹配 PO，需重新评估。

### D3（缺陷，需业务确认）null 正 MATCH 与头金额口径冲突

见 §7.3。`MATCH IS NULL` 全量展开的行合计与 HEC 头金额不一致，只记日志不报错，
导致发票生成后带 1025 或 AP 暂挂。V2.1 放开了这个组合，但没有配套的头金额口径。

### 其他残留风险

1. 预检按**组池**汇总，实处理按 **RT 顺序**分配。多 RT 极端分配不齐时预检可能过、实处理 1047（宁可失败，不半成功）。
2. 会话账本 `L_SESSION_DELTA` 只在本发票处理会话内有效，不写表；跨发票不共享。
3. 正数 AMOUNT 匹配不计入会话数量账本（负向只支持 QUANTITY）。
4. 纯负票强制 MIXED 与付款计划负金额规则仍可能冲突（旁路）。
5. `CLEAN_STALE_PO_RCV_MATCH_QTY` 只释放 2 小时以上且并发请求已不在 P/R 的 NEW 预占；异常中断后 2 小时内该 RT 可用量偏低。

---

## 11. V2.1 变更清单

1. 负行 `L_RECEIPT_LINES.COUNT = 0` → **1047 + RAISE**（消除 CONTINUE 半成功；正常路径由预检 1045 先拦截）
2. 组内 `MATCH IS NULL` → `POS_EFFECTIVE = POS_AVAIL`
3. 候选 **任一 AMOUNT** → 预检 **1046**
4. `FAIL_LINE_ID/NUMBER` 用 `KEEP (DENSE_RANK FIRST …)` 绑定同行
5. 预检 `WHEN OTHERS` 兜底首个负行 ID

---

## 12. 上 PROD 前待办

| # | 事项 | 阻断级别 | 状态 |
|---|------|------|------|
| 1 | 两批 UAT 回测（T1/T-null/T-cnt0/T2 + T3/T5/T6/T7） | **CRITICAL** | **已完成** |
| 2 | 修 D1：预检扣减 CUX 同向预占 | **CRITICAL** | **已完成**（V2.2，见 §13） |
| 3 | D3 业务确认：null 正 MATCH 票的头金额口径 | HIGH | **待确认（唯一剩余阻断项）** |
| 4 | 运维监控按 §5.1 配置 1045/1047 语义 | MEDIUM | 待处理 |
| 5 | D2 记录为未来启用 AMOUNT 匹配时的复评项 | LOW | 已记录 |

---

## 13. V2.2 修复 D1（2026-07-25）

### 13.1 改动

口径分叉是 D1 的根因，所以修复的重点是**让预检和预占共用同一份占用统计**，而不是在预检里再抄一遍 SQL。

| 位置 | 变更 |
|------|------|
| `CUX_PROCESS_DOC_HEC_UTIL_PKG`（V1.3） | 新增只读函数 `GET_PO_RCV_OCCUPIED_QTY(P_RCV_TRANSACTION_ID, P_DIRECTION_FLAG)`，返回该 RT 上 `P`/`N` 方向的有效占用量绝对值 |
| 同上 `RESERVE_PO_RCV_MATCH_QTY` | 原内联的占用统计 SQL 改为调用该函数，行为不变，消除重复维护 |
| `CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG`（V2.2）预检 2.2 | `POS_AVAIL` 改为 `max(标准可开票 - 正向占用, 0)`；`ERP_BILLED_SUM` 改为 `max(标准已开票 - 负向占用, 0)`；有扣减时打印明细日志 |
| 预检失败消息 | 追加"可用量已扣除其它单据在途预占"，便于业务自查 |

函数为只读、不加锁、异常兜底返回 0；最终额度裁决仍在 `RESERVE_PO_RCV_MATCH_QTY` 内加 `DBMS_LOCK` 后重算，
预检只负责提前拦截，不改变并发安全模型。

### 13.2 行为变化

同一场景的错误码从 **1047 前移为 1045**：申报量超过"扣除在途预占后的真实可用量"时，
预检直接拦截，不再进入行循环做无谓的预占与释放。业务侧看到的是"可用量不足"而非"实处理未冲满"，
定位方向更准确。

### 13.3 验证

UAT 编译：两个包 PACKAGE / PACKAGE BODY **VALID**（2026-07-25 16:27:19），`ALL_ERRORS` 为空。

函数口径与修复前手工 SQL 逐 RT 比对一致（例：RT 25705653 返回 `P=576 / N=300`，RT 25864110 返回 `P=400 / N=200`）。

| 批次 | 结果 | 关键证据 |
|------|------|------|
| 第一批 | **PASS=20 FAIL=0 SKIP=0** | T1 正负双 COMPLETE、AP 净数量=0；T2/T-cnt0 仍 1045 |
| 第二批 | **PASS=25 FAIL=0 SKIP=1** | T7 转为 **1045**，`NEG_DECLARED=900 / POS_DECLARED=900 / POS_EFFECTIVE=700`（正确扣掉 200 在途预占）；T5 分票双票成功；SKIP 为 T6 的 AMOUNT e2e |

### 13.4 回归过程中发现的测试脚本缺陷（已修）

两批脚本原先都把样本 PO 的可用额度当作固定前提，而 T1/T5 会真实消耗额度，导致**脚本不可重复执行**：
第二次运行时正行合法 skip，断言却报 FAIL，看起来像代码回归。

已修为：执行前按 V2.2 口径（标准 API 净量 - CUX 在途预占）计算样本剩余可预占量，
不足时 **SKIP 并提示换样本**，不再产生伪 FAIL；T2 的申报量改为按实测额度动态放大，不再写死 4752/3024。
同时两批都换用未被占用的样本 PO。

排查过程中另一个教训：`RCV_TRANSACTIONS.QUANTITY_BILLED` 与
`RCV_INVOICE_MATCHING_SV.GET_QUANTITIES` 返回的 `BILLED_TXN_QTY` 口径可能不一致
（实测 RT 25705655 表字段 376、API 也是 376，但 RT 25705653 需按 API 净接收量算才对得上）。
判断可开票量必须走包内同一个标准 API，不能直接查表字段，否则前置判断会偏大。
