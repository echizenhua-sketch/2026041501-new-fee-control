# HEC 应付发票负数 PO 匹配（V2.0 同票闭环）

**文档版本**：V2.0
**日期**：2026-07-24
**作者**：echizen_hua
**项目**：2026041501-新费控系统项目
**涉及包**：`APPS.CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG`
**Git 提交**：8a48781（已推送 origin/main）
**UAT 编译**：PACKAGE / PACKAGE BODY **VALID**（2026-07-24 13:16:50，DB=UAT/APPS，ALL_ERRORS=0）
**源码关键字**：POS_EFFECTIVE / L_SESSION_DELTA / 1047 / 同票闭环 已命中
**取代**：V1.9 仅看 ERP `BILLED` 的方案 A（`docs/HEC应付发票_负数PO匹配预检_V1.9_业务实现与回测.md`）

---

## 1. 业务目标（已确认）

| 要求 | 口径 |
|------|------|
| 负向 | **必须完整冲减**；冲不满整单失败，禁止 skip |
| AMOUNT | **暂不支持负匹配**（1046） |
| 同票闭环 | 同发票同 `PO_NUMBER + ITEM_CODE` 正负可合并预检；负行可用本票正拟开量 |
| 组键 | 严格 **`PO_NUMBER + ITEM_CODE`** |
| NET=0 | 如 +100/-100 且 `POS_EFFECTIVE ≥ 100` → **通过**，可不依赖历史 BILLED |
| 正行 skip | 若导致实处理 `POS_EFF` 变少、负向冲不满 → **整单失败（1047）** |

---

## 2. 为什么 V1.9 不够

V1.9 `PRECHECK_NEGATIVE_PO_MATCH` 只校验：

```text
SUM(ERP.BILLED of candidate RTs) >= |MATCH_QUANTITY|
```

同票无历史 billed 时，即便有足够正行可开票，预检也会 **1045**。
仅改排序「先正后负」也不够：写接口 ≠ 更新 ERP BILLED。

V2.0 必须同时具备：

1. **合并预检**（`POS_EFFECTIVE`）
2. **先正后负排序**
3. **会话拟开账本**（按 RT 累计本票正匹配成功量）
4. **负向冲满硬失败**（1047）

---

## 3. 合并预检公式

按 **同一发票 + `PO_NUMBER` + `ITEM_CODE`** 分组：

```text
POS_DECLARED   = Σ max(MATCH, 0)
NEG_DECLARED   = Σ abs(min(MATCH, 0))
POS_AVAIL      = Σ max(候选 RT 的 QTY_INVOICED, 0)   -- 仅 QUANTITY 匹配基
POS_EFFECTIVE  = min(POS_DECLARED, POS_AVAIL)        -- 必须截断，禁止用毛 MATCH
ERP_BILLED_SUM = Σ max(ERP.BILLED, 0)

通过条件：NEG_DECLARED ≤ POS_EFFECTIVE + ERP_BILLED_SUM
```

特例：

| 场景 | 结果 |
|------|------|
| 仅负行，`POS_EFF=0`，只看 BILLED | BILLED 不足 → 1045 |
| NET=0（+100/-100）且 `POS_EFF≥100` | 通过（可不查历史 BILLED） |
| 候选仅 AMOUNT | 1046 |
| 信息不完整（缺 PO/ITEM/接收日期） | 1045 |

---

## 4. 实处理规则

| 步骤 | 行为 |
|------|------|
| 行排序 | 同 PO+ITEM：**先非负后负**；组内仍 `ABS(MATCH)` 小优先 |
| 正 QUANTITY 成功预占 | `SESSION_DELTA(RT) += reserved` |
| 负 QUANTITY | `EFFECTIVE_BILLED = ERP.BILLED + SESSION_DELTA(RT)`；可冲减量 = `-EFFECTIVE_BILLED` |
| 负 AMOUNT 候选 | **1046** 整单失败 |
| 负行 `VALID=0` 或 `REMAIN_MATCH_QTY < 0` | **1047** 整单失败，**禁止 skip** |
| 正数 | 仍可截断/skip；若因此负冲不满 → 1047 |

预占仍走 `CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY`，负向传入有效可用量，不改 UTIL。

---

## 5. 错误码

| 码 | 含义 | 时机 |
|----|------|------|
| **1045** | 合并预检不足 / 信息不完整 / 无 QUANTITY 候选 | 写接口前预检 |
| **1046** | AMOUNT 暂不支持负匹配 | 预检或实处理 |
| **1047** | 实处理负向未冲满 / VALID=0 | 行循环实处理 |
| 1041/1043 | 查询/预占失败 | 原逻辑 |

---

## 6. 代码落点

| 位置 | 变更 |
|------|------|
| 包头 History | 增加 V2.0 |
| `PRECHECK_NEGATIVE_PO_MATCH` | 重写：分组 + POS_EFF + X_ERROR_CODE |
| `C_INVOICES_L` ORDER BY | 同组先非负后负 |
| `PROCESS_ONE_REIMB_INVOICE` | 会话账本；负 AMOUNT 1046；负未冲满 1047 |
| 11.5 调用点 | 使用预检返回错误码 |

文件：

- `pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck`
- `compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck`
- `compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql`

---

## 7. 回测矩阵（期望）

| ID | 场景 | 期望 |
|----|------|------|
| T1 | 同票 +3024/-3024，可开满，billed=0 | **成功**（同票闭环） |
| T2 | 同票 +4752/-3024，可开票仅 1728，billed=0 | **1045**（负 3024 冲不满） |
| T3 | 仅 -3024，billed=0 | **1045** |
| T4 | 仅 -100，历史 billed≥100 | 预检通过并冲减 |
| T5 | 分票先正后负 | 行为保持 |
| T6 | AMOUNT 负匹配 | **1046** |
| T7 | 预检过、正行 skip 致负不满 | **1047** |
| T8 | NET=0 +100/-100 且 POS_EFF≥100 | **通过** |

样本 PO（UAT 历史）：`CG2604030006` / 物料 `654112` / OU 152。

---

## 8. 部署闭环

```powershell
git fetch origin main
# 改包 + 同步 compile 副本 + 更新本文档
git add pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck `
        compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck `
        compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql `
        docs/HEC应付发票_负数PO匹配_V2.0_同票闭环业务实现与回测.md
git commit -m "feat(reimb-po-match): V2.0 same-invoice negative PO closed loop"
git push origin main

$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
# sqlplus compile package
# verify ALL_OBJECTS / ALL_ERRORS
```

---

## 9. V1.9 → V2.0 业务差异摘要

| 场景 | V1.9 | V2.0 |
|------|------|------|
| 同票正+负、无历史 billed，正可开 ≥ 负 | **1045 整单失败** | **可成功** |
| 同票正+负，正可开 < 负 | 1045 | 1045（公式含 POS_EFF） |
| 负行实处理失败 | 可能 skip → 半成功风险 | **1047 整单** |
| AMOUNT 负 | 旧路径尝试金额冲减 | **1046** |

---

## 10. 残留风险

1. 预检按 **组池** 汇总；实处理按 **RT 顺序** 分配。多 RT 极端分配不齐时预检可能过、实处理 1047（宁可失败，不半成功）。
2. 会话账本只在本发票处理会话内有效，不写表。
3. 正数 AMOUNT 匹配不计入会话数量账本（负向只支持 QUANTITY）。
