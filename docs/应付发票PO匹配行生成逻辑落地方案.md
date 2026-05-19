# 应付发票 PO 匹配行生成逻辑落地方案

**文档版本**：V1.5
**创建日期**：2026-05-18
**修订日期**：2026-05-19
**作者**：echizen_hua
**涉及包**：`CUX_PROCESS_DOC_HEC_PCK`（方法 `PROCESS_ONE_REIMB_INVOICE`）

> **变更历史**：V1.0 初稿；V1.1–V1.4 详见 §13；V1.5 修订要点见下方。

**V1.5 修订摘要**（自审查后补充）：
1. §2.4 `GET_RCV_INVOICE_QTY` 加 OU 上下文还原（避免副作用泄漏）+ EXCEPTION 包裹（用 RAISE_APPLICATION_ERROR 抛出携带 RT_ID 的明确错误）；语义"接收非必填且无接收记录"从 NULL 改为 0，避免 `NVL(NULL,0)-0` 被误读为"已全开"。
2. §5.4 `L_VALID_RT_COUNT` 注释改为"成功 INSERT 的接口行数"，匹配实际语义；费用路径补 12.1/12.2 完整保留说明，避免开发误删原代码；INSERT 注释 emoji 替换为 `[改造点]` 文本。
3. §10 第 4 条改为引用 §3，避免两处描述漂移。
4. §6.1 增加"接收日期范围合理性"校验（START<=END）。
5. §5.3 SQL 增加 `ORDER BY ... RT.ROWID` 兜底；补寄售物料处理说明；补性能 hint 调优指引。
6. §6.2 错误码 1044/1045 预留段位说明。
7. §8 边界场景补"多 PO 同 ITEM_CODE 同接收日期范围"行为。
8. §10 新增第 11 条：并发与幂等的隐含假设说明。
9. §11.5 新增 UAT 验证 Checklist（10 项）。
10. §13 新增"变更历史"章节（折叠 V1.1–V1.4 摘要），文档头部更清爽。
11. §14 新增"上线部署清单"章节。
12. §11.2 时间锚点改为绝对日期；§2.3 `ATTRIBUTE2/3/4/13/14` 透传说明加因；`LAST_UPDATE_LOGIN=-1` 加项目惯例说明；§11.3 表头列名修正。
13. §4 方案 B 局部变量清单单独列出。
14. §11.3 样本 C 给出最小化具体示例（SEGMENT、ENTERED_AMOUNT 等）。

---

## 1. 背景与目标

### 1.1 现有逻辑

`PROCESS_ONE_REIMB_INVOICE` 处理应付发票时，行接口写入逻辑（步骤 12）是：

- 遍历 `CUX_REIMB_INVOICE_L` 的每一行
- 每行生成 **一条** `AP_INVOICE_LINES_INTERFACE` 记录
- 行类型固定 `ITEM`，金额来自 `ENTERED_AMOUNT`，科目来自 `SEGMENT1~7` 生成的 CCID
- 不传 PO / 接收相关字段，走**费用报销（EXPENSE REPORT）**路径

### 1.2 新增需求

`CUX_REIMB_INVOICE_L` 行上新增了两个字段：

| 字段          | 类型          | 说明            |
| ------------- | ------------- | --------------- |
| `PO_NUMBER` | VARCHAR2(250) | 采购订单号      |
| `ITEM_CODE` | VARCHAR2(250) | 物料编码（SKU） |

**触发条件**：当行上 `PO_NUMBER` 和 `ITEM_CODE` **同时不为空**时，该行走 **PO 接收匹配** 路径生成发票行，而不是原来的费用报销路径。

**PO 匹配路径的核心逻辑**：

1. 根据行上的 `PO_NUMBER` + `ITEM_CODE`，结合头上的 `RECEIVE_START_DATE` / `RECEIVE_END_DATE` 接收日期范围，查找对应的接收事务（`RCV_TRANSACTIONS`）
2. 每条接收事务生成 **一条** `AP_INVOICE_LINES_INTERFACE` 行（`MATCH_OPTION='R'`）
3. 原来的一条 HEC 行可能对应 **多条** 接口行（一对多）
4. 原来的 `ENTERED_AMOUNT` 不再直接用于接口行金额，改为按接收数量 × PO 单价计算

---

## 2. 数据流与字段映射

### 2.1 触发判断

```
IF R_INVOICES_L.PO_NUMBER IS NOT NULL
   AND R_INVOICES_L.ITEM_CODE IS NOT NULL
THEN
   -- 走 PO 接收匹配路径
ELSE
   -- 走原有费用报销路径（保持不变）
END IF;
```

### 2.2 接收事务查询逻辑

根据以下条件查 `RCV_TRANSACTIONS`：

| 查询条件                                                                       | 来源             |
| ------------------------------------------------------------------------------ | ---------------- |
| `PO_HEADERS_ALL.SEGMENT1 = R_INVOICES_L.PO_NUMBER`                           | 行上 PO_NUMBER   |
| `MTL_SYSTEM_ITEMS_B.SEGMENT1 = R_INVOICES_L.ITEM_CODE`                       | 行上 ITEM_CODE   |
| `MSI.ORGANIZATION_ID = MTL_PARAMETERS(SHIP_TO_ORGANIZATION_ID).MASTER_ORGANIZATION_ID` | 物料走主组织（非收货库存组织） |
| `PO_LINES_ALL.ITEM_ID = MTL_SYSTEM_ITEMS_B.INVENTORY_ITEM_ID`                | 物料关联         |
| `RT.TRANSACTION_TYPE IN ('RECEIVE','MATCH')`                                 | **AP MATCH_OPTION='R' 标准接口匹配的是 RECEIVE/MATCH，不是 DELIVER**（与 `CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA` 一致） |
| `SH.RECEIPT_SOURCE_CODE = 'VENDOR'`                                          | 仅供应商来源接收 |
| `PH.TYPE_LOOKUP_CODE = 'STANDARD'`                                           | 仅标准 PO        |
| `PS.APPROVED_FLAG = 'Y'`                                                     | 已审批的 PO 发运行 |
| `RT.VENDOR_ID = L_VENDOR_ID`                                                 | 供应商一致       |
| `PH.ORG_ID = P_ORG_ID`                                                       | OU 一致          |
| `TRUNC(RT.TRANSACTION_DATE) BETWEEN RECEIVE_START_DATE AND RECEIVE_END_DATE` | 头上接收日期范围 |
| 未被其他发票完全开票（可开票数量 > 0）                                         | 防止重复开票     |

> **DEV 库验证（2026-05-19）**：用 `TRANSACTION_TYPE='DELIVER'` 在 OU=152 / OU=1817 等查不到匹配 `MATCH_OPTION='R'` 用法的事务；改为 `IN ('RECEIVE','MATCH')` 后能稳定取到样本，且 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES` 返回的 `RECEIVED_TXN_QTY` 与 `RT.QUANTITY` 一致。

### 2.3 接口行字段映射（PO 匹配路径）

每条接收事务生成一条 `AP_INVOICE_LINES_INTERFACE`：

| 接口行字段                               | 取值                                         | 说明                                         |
| ---------------------------------------- | -------------------------------------------- | -------------------------------------------- |
| `INVOICE_ID`                           | `V_IFACE_INVOICE_ID`                       | 头接口主键，关联 `AP_INVOICES_INTERFACE.INVOICE_ID` |
| `INVOICE_LINE_ID`                      | `AP_INVOICE_LINES_INTERFACE_S.NEXTVAL`     | 行接口主键，每条接收事务独立序列             |
| `ORG_ID`                               | `R_INVOICES_H.ORG_ID`                      | OU                                           |
| `LINE_NUMBER`                          | 全局递增行号 `V_LINE_NO`                     | 跨 HEC 行连续编号                            |
| `LINE_TYPE_LOOKUP_CODE`                | `'ITEM'`                                   | 固定                                         |
| `ACCOUNTING_DATE`                      | `R_INVOICES_H.GL_DATE`                     | 头 GL 日期                                   |
| `DESCRIPTION`                          | `SUBSTRB(R_INVOICES_L.DESCRIPTION, 1, 200)`                 | 来自 HEC 行描述，截断到 200 字节              |
| `MATCH_OPTION`                         | `'R'`                                      | **按接收匹配，关键字段**               |
| `PO_HEADER_ID`                         | `RT.PO_HEADER_ID`                          | 接收事务关联 PO 头                           |
| `PO_LINE_ID`                           | `RT.PO_LINE_ID`                            | 接收事务关联 PO 行                           |
| `PO_LINE_LOCATION_ID`                  | `RT.PO_LINE_LOCATION_ID`                   | 接收事务关联发运行                           |
| `PO_DISTRIBUTION_ID`                   | `NULL`                                     | 不指定，让标准接口自动分配                   |
| `PO_RELEASE_ID`                        | `RT.PO_RELEASE_ID`                         | 一揽子 PO 版次（普通 PO 为 NULL）            |
| `RCV_TRANSACTION_ID`                   | `RT.TRANSACTION_ID`                        | **接收事务 ID，MATCH_OPTION='R' 必填** |
| `RECEIPT_NUMBER`                       | `SH.RECEIPT_NUM`                           | 接收单号                                     |
| `SHIP_TO_LOCATION_ID`                  | `PS.SHIP_TO_LOCATION_ID`                   | 收货地点                                     |
| `INVENTORY_ITEM_ID`                    | `PL.ITEM_ID`                               | 物料 ID                                      |
| `ITEM_DESCRIPTION`                     | `PL.ITEM_DESCRIPTION`                      | 物料描述                                     |
| `QUANTITY_INVOICED`                    | 见下方 "QTY/AMOUNT 分支处理"                | 按 PO 匹配方式分支取值                        |
| `UNIT_PRICE`                           | 见下方 "QTY/AMOUNT 分支处理"                | 按 PO 匹配方式分支取值                        |
| `AMOUNT`                               | 见下方 "QTY/AMOUNT 分支处理"                | 按 PO 匹配方式分支取值                        |
| `ATTRIBUTE11`                          | `R_INVOICES_H.INVOICE_INTERFACE_ID`        | 追溯：HEC 头接口 ID                          |
| `ATTRIBUTE12`                          | `R_INVOICES_L.INVOICE_LINE_ID`             | 追溯：HEC 行接口 ID                          |
| `ATTRIBUTE2/3/4/13/14`                 | `R_INVOICES_L.ATTRIBUTE2/3/4/13/14`        | 与原费用路径保持一致透传，便于后续按 ATTRIBUTE 字段统一查询追溯（已在原 INSERT 中使用，pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2978–2982） |
| `LAST_UPDATED_BY` / `CREATED_BY`     | `FND_GLOBAL.USER_ID`                       | WHO                                          |
| `LAST_UPDATE_DATE` / `CREATION_DATE` | `SYSDATE`                                  | WHO                                          |
| `LAST_UPDATE_LOGIN`                    | `-1`                                       | WHO（项目惯例：无登录上下文时用 -1，与现有 INSERT pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2996 一致） |

> **注意**：
> 1. PO 匹配路径不传 `DIST_CODE_COMBINATION_ID`，AP 标准接口会根据 `RCV_TRANSACTION_ID` 自动找 PO 分配并生成会计分录。
> 2. 列名与值的映射必须对齐 `PROCESS_ONE_REIMB_INVOICE` 步骤 12（pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2961–3004）现有 INSERT 顺序，原费用路径列保留不变，PO 匹配路径仅追加上面表格新增的列。

#### QTY/AMOUNT 分支处理

`PO_LINE_LOCATIONS_ALL.MATCHING_BASIS` 决定字段取值方式：

| 字段 | `MATCHING_BASIS='QUANTITY'`（量价匹配） | `MATCHING_BASIS='AMOUNT'`（金额匹配） |
| ---- | --------------------------------------- | -------------------------------------- |
| `QUANTITY_INVOICED` | 可开票净数量（见 §2.4） | `NULL` |
| `UNIT_PRICE` | `NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE)` | `NULL` |
| `AMOUNT` | `ROUND(QUANTITY_INVOICED * UNIT_PRICE, P_PRECISION)` | 可开票净金额（接收金额 - 已开票金额） |

`P_PRECISION` 取自 `FND_CURRENCIES.PRECISION` 的当前发票币种（`R_INVOICES_H.ENTERED_CURRENCY_CODE`），不要硬编码 2 位。

> **DEV 库验证**：截至 2026-05-19 验证时，DEV 近 6 个月 349 条已审批 PO 发运行均为 `QUANTITY`，未取到 `AMOUNT` 样本；上线时 `AMOUNT` 分支按本节文档实现，需要 UAT 配合补一笔 Amount-based PO 测试。

### 2.4 可开票数量计算

**关键发现（2026-05-19 DEV 验证）**：
- 现有 `CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY`（pkg/CUX_AP_INVOICE_MATCH_PVT.pck:357–443）末尾 `EXCEPTION WHEN OTHERS THEN NULL` 会吞掉异常，导致返回值为 NULL，无法直接复用。
- 标准 API `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES` 在没有 OU 上下文时报 `ORA-01403: no data found`。

**落地实现**：在本包内新增私有方法 `GET_RCV_INVOICE_QTY`，调用前先设 OU 上下文，结束时恢复，并把异常向上抛：

```sql
PROCEDURE GET_RCV_INVOICE_QTY(
   P_ORG_ID                IN  NUMBER,
   P_RCV_TRANSACTION_ID    IN  NUMBER,
   P_RECEIPT_REQUIRED_FLAG IN  VARCHAR2,
   X_QTY_INVOICED          OUT NUMBER,
   X_BILLED_TXN_QTY        OUT NUMBER) IS
   L_ORDERED_PO    NUMBER; L_CANCEL_PO    NUMBER; L_RECEIVED_PO  NUMBER;
   L_CORRECTED_PO  NUMBER; L_DELIV_PO     NUMBER; L_RTV_PO       NUMBER;
   L_BILLED_PO     NUMBER; L_ACCEPT_PO    NUMBER; L_REJECT_PO    NUMBER;
   L_ORDERED_TXN   NUMBER; L_CANCEL_TXN   NUMBER; L_RECEIVED_TXN NUMBER;
   L_CORRECTED_TXN NUMBER; L_DELIV_TXN    NUMBER; L_RTV_TXN      NUMBER;
   L_BILLED_TXN    NUMBER; L_ACCEPT_TXN   NUMBER; L_REJECT_TXN   NUMBER;
   L_NET_RECVD     NUMBER;
   L_PREV_ORG_ID   NUMBER;
BEGIN
   -- 保存原 OU 上下文，结束时恢复，避免对调用方后续 SQL 产生副作用
   L_PREV_ORG_ID := MO_GLOBAL.GET_CURRENT_ORG_ID;

   MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID);
   MO_GLOBAL.INIT('SQLAP');

   RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(
      TOP_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
      ORDERED_PO_QTY     => L_ORDERED_PO, CANCELLED_PO_QTY  => L_CANCEL_PO,
      RECEIVED_PO_QTY    => L_RECEIVED_PO, CORRECTED_PO_QTY => L_CORRECTED_PO,
      DELIVERED_PO_QTY   => L_DELIV_PO,  RTV_PO_QTY         => L_RTV_PO,
      BILLED_PO_QTY      => L_BILLED_PO, ACCEPTED_PO_QTY    => L_ACCEPT_PO,
      REJECTED_PO_QTY    => L_REJECT_PO, ORDERED_TXN_QTY    => L_ORDERED_TXN,
      CANCELLED_TXN_QTY  => L_CANCEL_TXN, RECEIVED_TXN_QTY  => L_RECEIVED_TXN,
      CORRECTED_TXN_QTY  => L_CORRECTED_TXN, DELIVERED_TXN_QTY => L_DELIV_TXN,
      RTV_TXN_QTY        => L_RTV_TXN, BILLED_TXN_QTY      => L_BILLED_TXN,
      ACCEPTED_TXN_QTY   => L_ACCEPT_TXN, REJECTED_TXN_QTY  => L_REJECT_TXN);

   -- 接收必填 + 净接收数量（与 POPULATE_RECT_QTY 业务口径一致）
   IF NVL(P_RECEIPT_REQUIRED_FLAG, 'N') = 'N'
      AND NVL(L_RECEIVED_TXN, 0) + NVL(L_CORRECTED_TXN, 0) = 0 THEN
      -- 语义：接收非必填且无任何接收记录，按"无可开票"处理
      L_NET_RECVD := 0;
   ELSE
      L_NET_RECVD := NVL(L_RECEIVED_TXN, 0) + NVL(L_CORRECTED_TXN, 0)
                     - NVL(L_RTV_TXN, 0);
   END IF;

   X_BILLED_TXN_QTY := NVL(L_BILLED_TXN, 0);
   X_QTY_INVOICED   := L_NET_RECVD - X_BILLED_TXN_QTY;

   -- 还原 OU 上下文
   IF L_PREV_ORG_ID IS NOT NULL THEN
      MO_GLOBAL.SET_POLICY_CONTEXT('S', L_PREV_ORG_ID);
   END IF;
EXCEPTION
   WHEN OTHERS THEN
      -- 还原 OU 上下文后再抛异常，确保副作用可控
      IF L_PREV_ORG_ID IS NOT NULL THEN
         BEGIN
            MO_GLOBAL.SET_POLICY_CONTEXT('S', L_PREV_ORG_ID);
         EXCEPTION
            WHEN OTHERS THEN NULL;
         END;
      END IF;
      RAISE_APPLICATION_ERROR(-20001,
         'GET_RCV_INVOICE_QTY 失败，RT_ID=' || P_RCV_TRANSACTION_ID ||
         '，ORG_ID=' || P_ORG_ID || '，错误：' || SQLERRM);
END GET_RCV_INVOICE_QTY;
```

**过滤规则**：`X_QTY_INVOICED <= 0` 的接收事务跳过，不生成接口行。

**DEV 库样本**（验证脚本 `sql/test/verify_po_match_qty2_sqlplus.sql`）：

| RT_ID | PO | ITEM | OU | 净接收 | 可开票 | 单价 | 行金额 |
|-------|----|------|----|------|------|------|------|
| 24024483 | RE20251127034011 | 581821 | 152 | 2400 | 2400 | 18.465133 | 44316.32 |
| 24024485 | RE20251127034011 | 581825 | 152 | 2400 | 2400 | 26.598585 | 63836.60 |
| 24024487 | RE20251128034017 | 581825 | 152 | 30   | 30   | 26.598585 | 797.96 |
| 24024489 | RE20251128034013 | 581821 | 152 | 140  | 140  | 18.465133 | 2585.12 |
| 24024491 | RE20251128034016 | 581825 | 152 | 80   | 80   | 26.598585 | 2127.89 |

---

## 3. 头接口字段变化

PO 匹配路径下，`AP_INVOICES_INTERFACE` 头接口仅 `INVOICE_AMOUNT` 一项需要调整：

| 字段                         | 原值                                                  | PO 匹配路径新值                        | 说明                                                   |
| ---------------------------- | ----------------------------------------------------- | -------------------------------------- | ------------------------------------------------------ |
| `INVOICE_AMOUNT`           | `R_INVOICES_H.ENTERED_AMOUNT`                       | 所有行金额合计（含 PO 匹配行计算金额） | 头金额必须等于行金额合计                               |

> **`INVOICE_TYPE_LOOKUP_CODE` 不在本次改造范围**：保持原 `NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT')` 逻辑不变。发票类型由 HEC 中间表传入决定，处理包侧不固定值；HEC 侧应根据业务场景（PO 匹配 / 费用报销）传入合适的类型（如 `STANDARD` / `EXPENSE REPORT` 等），由 HEC 业务侧负责该字段的合规性。

> **关键约束**：`AP_INVOICES_INTERFACE.INVOICE_AMOUNT` 必须等于所有 `AP_INVOICE_LINES_INTERFACE.AMOUNT` 之和，否则标准导入会拒绝。PO 匹配行的金额是按接收数量 × 单价计算的，可能与 HEC 传入的 `ENTERED_AMOUNT` 不一致，需要在写头接口前汇总所有行金额。

> **HEC 自身校验保持不变**：`PROCESS_ONE_REIMB_INVOICE` 第 2787–2798 行的 `V_AMOUNT_SUM != R_INVOICES_H.ENTERED_AMOUNT` 校验只校验 HEC 中间表自身头/行 `ENTERED_AMOUNT` 是否平，不涉及 AP 接口侧 `INVOICE_AMOUNT`，本次改造**不要删除或调整**该校验。

> **业务对账口径变化（方案 A）**：方案 A 落到 AP 后实际 AP 主单 `INVOICE_AMOUNT` 与 HEC `ENTERED_AMOUNT` 可能不等。这是新业务行为，上线前需要财务/HEC 侧确认接受；如不接受，切换到方案 B。

---

## 4. 金额一致性处理方案

由于 PO 匹配行金额是动态计算的（接收数量 × PO 单价），可能与 HEC 传入的 `ENTERED_AMOUNT` 不一致，有两种处理方案：

### 方案 A：以接收计算金额为准（推荐）

- 先遍历所有 HEC 行，生成所有接口行并累加金额
- 最后用累加金额写头接口的 `INVOICE_AMOUNT`
- 头循环结束后，如果 `V_LINE_AMOUNT_TOTAL` 与 `R_INVOICES_H.ENTERED_AMOUNT` 不相等，调用 `CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG` 记录信息日志（不报错，不阻塞流程）
- **优点**：金额准确，不会被 AP 标准接口拒绝
- **缺点**：头金额可能与 HEC 传入不一致，需要 HEC 侧接受

### 方案 B：以 HEC 传入金额为准，差额生成调整行

- 按接收计算金额生成 PO 匹配行
- 如果**当前 HEC 行**的合计金额与该行 `ENTERED_AMOUNT` 有**行级差额**（不是整张发票差额），生成一条 `ITEM` 类型的差额调整行（走费用路径，用原科目 CCID）
- **优点**：头金额与 HEC 一致，财务侧无需调整
- **缺点**：逻辑复杂，差额行的科目归属需要业务确认

#### 方案 B 详细改造逻辑

**差额计算规则**（行级，每条 HEC 行单独计算）：

```
L_PO_AMOUNT_TOTAL  := 当前 HEC 行所有 PO 匹配行金额合计（接收数量 × PO 单价 或 接收净金额）
L_DIFF_AMOUNT      := ROUND(R_INVOICES_L.ENTERED_AMOUNT - L_PO_AMOUNT_TOTAL,
                            L_CCY_PRECISION)

-- 差额 > 0：PO 计算金额 < HEC 金额，需要补一条正数调整行
-- 差额 < 0：PO 计算金额 > HEC 金额，需要补一条负数调整行（贷项）
-- 差额 = 0：无需调整行
```

**差额调整行字段**：

| 字段 | 取值 | 说明 |
|------|------|------|
| `INVOICE_LINE_ID` | `AP_INVOICE_LINES_INTERFACE_S.NEXTVAL` | 独立序列 |
| `INVOICE_ID` | `V_IFACE_INVOICE_ID` | 关联头接口 |
| `ORG_ID` | `R_INVOICES_H.ORG_ID` | OU |
| `LINE_NUMBER` | `V_LINE_NO + 1`（全局递增） | 接在 PO 匹配行之后 |
| `LINE_TYPE_LOOKUP_CODE` | `'ITEM'` | 固定 |
| `ACCOUNTING_DATE` | `R_INVOICES_H.GL_DATE` | 头 GL 日期 |
| `DESCRIPTION` | `'PO匹配差额调整-' \|\| R_INVOICES_L.DESCRIPTION` | 标识为差额行 |
| `MATCH_OPTION` | `NULL`（**显式列入并赋值，防御 trigger/默认值**） | 走费用路径，不做 PO/接收匹配 |
| `PO_HEADER_ID` / `PO_LINE_ID` / `PO_LINE_LOCATION_ID` / `PO_DISTRIBUTION_ID` / `PO_RELEASE_ID` / `RCV_TRANSACTION_ID` / `RECEIPT_NUMBER` / `INVENTORY_ITEM_ID` / `QUANTITY_INVOICED` / `UNIT_PRICE` | 全部 `NULL`（**显式列入并赋值**） | 同上 |
| `AMOUNT` | `L_DIFF_AMOUNT` | 差额金额（正或负） |
| `DIST_CODE_COMBINATION_ID` | `V_CODE_COMBINATION_ID`（原 HEC 行的 CCID） | 用原行科目，保持科目一致 |
| `ATTRIBUTE11` | `R_INVOICES_H.INVOICE_INTERFACE_ID` | 追溯：HEC 头接口 ID |
| `ATTRIBUTE12` | `R_INVOICES_L.INVOICE_LINE_ID` | 追溯：HEC 行接口 ID |
| `ATTRIBUTE15` | `'DIFF_ADJ'` | 标识为差额调整行（避开原费用路径已占用的 ATTRIBUTE13/14） |

> **科目来源**：差额调整行复用原 HEC 行的 `SEGMENT1~7` 生成的 CCID（即 `V_CODE_COMBINATION_ID`），因此 PO 匹配路径下也需要先执行 12.1（生成 CCID）再判断是否有差额。

**方案 B 在 §5.4 局部变量清单基础上额外需要的变量**：

```sql
L_PO_AMOUNT_TOTAL    NUMBER;   -- 当前 HEC 行所有 PO 匹配行金额合计（用于行级差额计算）
L_DIFF_AMOUNT        NUMBER;   -- 当前 HEC 行的行级差额（HEC 金额 - PO 计算金额）
```

**方案 B 步骤 12 改造伪代码**：

```sql
-- 步骤 12：行接口写入（方案 B）
V_LINE_AMOUNT_TOTAL := 0;
V_LINE_NO           := 0;

-- 当前发票币种精度（同方案 A，前置一次性查）
BEGIN
   SELECT FC.PRECISION INTO L_CCY_PRECISION
     FROM FND_CURRENCIES FC
    WHERE FC.CURRENCY_CODE = R_INVOICES_H.ENTERED_CURRENCY_CODE;
EXCEPTION
   WHEN NO_DATA_FOUND THEN L_CCY_PRECISION := 2;
END;

FOR R_INVOICES_L IN C_INVOICES_L(R_INVOICES_H.INVOICE_INTERFACE_ID) LOOP

    -- 12.1 无论哪条路径，都先生成 CCID（差额调整行需要用）
    EXECUTE IMMEDIATE V_ACCOUNT_LIST_SQL
        INTO V_ACCOUNT_VALUE
        USING R_INVOICES_L.INVOICE_INTERFACE_ID, R_INVOICES_L.INVOICE_LINE_ID;

    V_CODE_COMBINATION_ID := FND_FLEX_EXT.GET_CCID(..., V_ACCOUNT_VALUE);
    IF V_CODE_COMBINATION_ID = 0 THEN RAISE ERROR1_EXP; END IF;

    IF R_INVOICES_L.PO_NUMBER IS NOT NULL
       AND R_INVOICES_L.ITEM_CODE IS NOT NULL
    THEN
        -- ===== PO 接收匹配路径（方案 B）=====

        -- 1. 查找候选接收事务（同方案 A）
        GET_PO_RECEIPT_LINES(..., P_CURRENCY_CODE => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                             X_RECEIPT_LINES => L_RECEIPT_LINES, ...);
        -- 错误处理同方案 A

        -- 2. 生成 PO 匹配行，累计本 HEC 行的 PO 计算金额
        L_PO_AMOUNT_TOTAL := 0;
        L_VALID_RT_COUNT  := 0;
        FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
            -- ... 同方案 A：QTY/AMOUNT 分支算 L_AMOUNT_OUT、跳过 <=0 的 RT、INSERT
            L_PO_AMOUNT_TOTAL := L_PO_AMOUNT_TOTAL + L_AMOUNT_OUT;
            V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + L_AMOUNT_OUT;
            L_VALID_RT_COUNT := L_VALID_RT_COUNT + 1;
        END LOOP;

        IF L_VALID_RT_COUNT = 0 THEN ... RAISE ERROR1_EXP; END IF;

        -- 3. 计算行级差额
        L_DIFF_AMOUNT := ROUND(R_INVOICES_L.ENTERED_AMOUNT - L_PO_AMOUNT_TOTAL,
                               L_CCY_PRECISION);

        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '行 ' || R_INVOICES_L.LINE_NUMBER ||
                     ' PO 匹配金额=' || TO_CHAR(L_PO_AMOUNT_TOTAL) ||
                     '，HEC 金额=' || TO_CHAR(R_INVOICES_L.ENTERED_AMOUNT) ||
                     '，差额=' || TO_CHAR(L_DIFF_AMOUNT));

        -- 4. 差额不为 0 时生成调整行（PO/RCV 字段全部显式 NULL）
        IF L_DIFF_AMOUNT <> 0 THEN
            V_LINE_NO := V_LINE_NO + 1;
            INSERT INTO AP_INVOICE_LINES_INTERFACE (
                INVOICE_LINE_ID, INVOICE_ID, ORG_ID,
                LINE_NUMBER, LINE_TYPE_LOOKUP_CODE,
                ACCOUNTING_DATE, DESCRIPTION,
                AMOUNT,
                DIST_CODE_COMBINATION_ID,
                MATCH_OPTION,
                PO_HEADER_ID, PO_LINE_ID, PO_LINE_LOCATION_ID,
                PO_DISTRIBUTION_ID, PO_RELEASE_ID,
                RCV_TRANSACTION_ID, RECEIPT_NUMBER,
                INVENTORY_ITEM_ID, QUANTITY_INVOICED, UNIT_PRICE,
                ATTRIBUTE11, ATTRIBUTE12, ATTRIBUTE15,
                LAST_UPDATED_BY, LAST_UPDATE_DATE, LAST_UPDATE_LOGIN,
                CREATED_BY, CREATION_DATE
            ) VALUES (
                AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                V_IFACE_INVOICE_ID,
                R_INVOICES_H.ORG_ID,
                V_LINE_NO, 'ITEM',
                R_INVOICES_H.GL_DATE,
                SUBSTRB('PO匹配差额调整-' || R_INVOICES_L.DESCRIPTION, 1, 200),
                L_DIFF_AMOUNT,
                V_CODE_COMBINATION_ID,
                NULL, -- MATCH_OPTION
                NULL, NULL, NULL,        -- PO_HEADER_ID, PO_LINE_ID, PO_LINE_LOCATION_ID
                NULL, NULL,              -- PO_DISTRIBUTION_ID, PO_RELEASE_ID
                NULL, NULL,              -- RCV_TRANSACTION_ID, RECEIPT_NUMBER
                NULL, NULL, NULL,        -- INVENTORY_ITEM_ID, QUANTITY_INVOICED, UNIT_PRICE
                R_INVOICES_H.INVOICE_INTERFACE_ID,
                R_INVOICES_L.INVOICE_LINE_ID,
                'DIFF_ADJ',              -- ATTRIBUTE15
                FND_GLOBAL.USER_ID, SYSDATE, -1,
                FND_GLOBAL.USER_ID, SYSDATE
            );
            V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + L_DIFF_AMOUNT;
        END IF;

    ELSE
        -- ===== 原有费用报销路径（保持不变）=====
        V_LINE_NO := V_LINE_NO + 1;
        INSERT INTO AP_INVOICE_LINES_INTERFACE (...) VALUES (...);
        V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + R_INVOICES_L.ENTERED_AMOUNT;
    END IF;

END LOOP;

-- 方案 B：头接口金额 = ENTERED_AMOUNT 合计（与 HEC 传入一致）
-- INVOICE_TYPE_LOOKUP_CODE 沿用 HEC 传入值（同方案 A）
INSERT INTO AP_INVOICES_INTERFACE (
    ...,
    INVOICE_TYPE_LOOKUP_CODE,
    INVOICE_AMOUNT,
    ...
) VALUES (
    ...,
    NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT'),
    V_LINE_AMOUNT_TOTAL,  -- = SUM(ENTERED_AMOUNT)，与 HEC 传入一致
    ...
);
```

**方案 B 与方案 A 的核心差异对比**：

| 对比项 | 方案 A | 方案 B |
|--------|--------|--------|
| 头接口 `INVOICE_AMOUNT` | PO 计算金额合计（可能与 HEC 不同） | HEC `ENTERED_AMOUNT` 合计（与 HEC 一致） |
| 差额处理 | 不处理，日志记录 | 行级差额生成调整行（费用路径，用原科目） |
| 接口行数量 | PO 匹配行数 = 接收事务数 | PO 匹配行数 = 接收事务数 + 差额行（最多 1 条/HEC 行） |
| 差额行科目 | 无 | 复用原 HEC 行 CCID |
| 差额行标识 | 无 | `ATTRIBUTE15 = 'DIFF_ADJ'` |
| 适用场景 | 接收数量 × 单价与 HEC 金额高度一致 | 允许 PO 单价与 HEC 金额有差异，财务要求金额对齐 |

**本方案采用方案 A**，以接收计算金额为准，并在日志中记录与 `ENTERED_AMOUNT` 的差异。如业务要求金额对齐，可切换为方案 B。

---

## 5. 代码改造方案

### 5.1 改造位置

`PROCESS_ONE_REIMB_INVOICE` 方法中，步骤 12（行接口写入循环）内部。

### 5.2 新增辅助方法

在 `CUX_PROCESS_DOC_HEC_PCK` 包体中新增私有方法：

```sql
/*===============================================================
  Program Name:   GET_PO_RECEIPT_LINES
  Purpose     :   根据 PO 号、物料编码、接收日期范围、币种查找候选接收事务
                  （不含可开票数量过滤，由调用方调用 GET_RCV_INVOICE_QTY 后再过滤）
  Parameters  :
               in   P_PO_NUMBER          -- PO 号
               in   P_ITEM_CODE          -- 物料编码（SKU）
               in   P_VENDOR_ID          -- 供应商 ID
               in   P_ORG_ID             -- OU（EBS ORGANIZATION_ID）
               in   P_CURRENCY_CODE      -- 发票币种（与 RT.CURRENCY_CODE 一致过滤）
               in   P_RECEIVE_START_DATE -- 接收开始日期
               in   P_RECEIVE_END_DATE   -- 接收结束日期
               out  X_RECEIPT_LINES      -- 候选接收事务集合
               out  X_RETURN_STATUS      -- 返回状态
               out  X_RETURN_MSG         -- 返回消息
===============================================================*/
PROCEDURE GET_PO_RECEIPT_LINES(
    P_PO_NUMBER          IN  VARCHAR2,
    P_ITEM_CODE          IN  VARCHAR2,
    P_VENDOR_ID          IN  NUMBER,
    P_ORG_ID             IN  NUMBER,
    P_CURRENCY_CODE      IN  VARCHAR2,
    P_RECEIVE_START_DATE IN  DATE,
    P_RECEIVE_END_DATE   IN  DATE,
    X_RECEIPT_LINES      OUT T_RECEIPT_LINE_TBL,
    X_RETURN_STATUS      OUT VARCHAR2,
    X_RETURN_MSG         OUT VARCHAR2
);
```

辅助类型定义（包体顶部，字段与 §5.3 SQL、§5.4 调用一致）：

```sql
TYPE T_RECEIPT_LINE_REC IS RECORD (
    RCV_TRANSACTION_ID    NUMBER,
    PO_HEADER_ID          NUMBER,
    PO_LINE_ID            NUMBER,
    PO_LINE_LOCATION_ID   NUMBER,
    PO_RELEASE_ID         NUMBER,
    RECEIPT_REQUIRED_FLAG VARCHAR2(1),    -- 调 GET_RCV_INVOICE_QTY 用
    MATCHING_BASIS        VARCHAR2(30),   -- QTY/AMOUNT 分支判断
    RT_AMOUNT             NUMBER,         -- AMOUNT 分支：接收金额
    RT_AMOUNT_BILLED      NUMBER,         -- AMOUNT 分支：已开票金额
    RECEIPT_NUMBER        VARCHAR2(30),
    SHIP_TO_LOCATION_ID   NUMBER,
    INVENTORY_ITEM_ID     NUMBER,
    ITEM_DESCRIPTION      VARCHAR2(240),
    UNIT_PRICE            NUMBER          -- QTY 分支用
);
TYPE T_RECEIPT_LINE_TBL IS TABLE OF T_RECEIPT_LINE_REC INDEX BY PLS_INTEGER;
```

> 可开票数量（QTY 分支）和可开票金额（AMOUNT 分支）由调用方在 §5.4 单独算出，不存进 RECORD，避免数据复制和重复算。

### 5.3 GET_PO_RECEIPT_LINES 核心 SQL

```sql
-- 查询可开票接收事务（与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 第 1182 行过滤口径一致）
CURSOR C_RECEIPT IS
    SELECT RT.TRANSACTION_ID         RCV_TRANSACTION_ID,
           RT.PO_HEADER_ID,
           RT.PO_LINE_ID,
           RT.PO_LINE_LOCATION_ID,
           RT.PO_RELEASE_ID,
           RT.AMOUNT                 RT_AMOUNT,           -- AMOUNT 匹配分支用
           RT.AMOUNT_BILLED          RT_AMOUNT_BILLED,    -- AMOUNT 匹配分支用
           PS.RECEIPT_REQUIRED_FLAG,
           PS.MATCHING_BASIS,
           SH.RECEIPT_NUM            RECEIPT_NUMBER,
           PS.SHIP_TO_LOCATION_ID,
           PL.ITEM_ID                INVENTORY_ITEM_ID,
           PL.ITEM_DESCRIPTION,
           NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE
      FROM RCV_TRANSACTIONS             RT,
           RCV_SHIPMENT_HEADERS         SH,
           PO_HEADERS_ALL               PH,
           PO.PO_LINES_ALL              PL,
           PO_LINE_LOCATIONS_ALL        PS,
           MTL_SYSTEM_ITEMS_B           MSI,
           MTL_PARAMETERS               MP
     WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
       AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
       AND RT.PO_LINE_ID            = PL.PO_LINE_ID
       AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
       AND PL.ITEM_ID               = MSI.INVENTORY_ITEM_ID
       AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
       AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID  -- 物料走主组织
       AND RT.TRANSACTION_TYPE      IN ('RECEIVE','MATCH')       -- 注意：不是 'DELIVER'
       AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
       AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
       AND PS.APPROVED_FLAG         = 'Y'
       -- 排除已关闭/取消的 PO 头与发运行（INIT_LINE_DATA 中通过 SHIPMENT_TYPE 过滤，本场景按 CLOSED_CODE 显式排除更稳妥）
       AND NVL(PH.CLOSED_CODE, 'OPEN')   NOT IN ('CLOSED', 'FINALLY CLOSED')
       AND NVL(PS.CLOSED_CODE, 'OPEN')   NOT IN ('CLOSED', 'CLOSED FOR INVOICE', 'FINALLY CLOSED')
       AND NVL(PS.CANCEL_FLAG, 'N')      = 'N'
       -- 币种一致（与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA:1196 一致）
       AND RT.CURRENCY_CODE         = P_CURRENCY_CODE
       AND PH.SEGMENT1              = P_PO_NUMBER          -- 行上 PO_NUMBER
       AND MSI.SEGMENT1             = P_ITEM_CODE          -- 行上 ITEM_CODE
       AND RT.VENDOR_ID             = P_VENDOR_ID          -- 供应商一致
       AND PH.ORG_ID                = P_ORG_ID             -- OU 一致
       AND TRUNC(RT.TRANSACTION_DATE)
               BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
     ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID, RT.ROWID;
```

> **接收日期范围必填**：进入本方法前 §6.1 的入口校验已确保 `P_RECEIVE_START_DATE` 和 `P_RECEIVE_END_DATE` 都不为空且 START<=END，本 SQL 不再做兜底，避免全表扫描。

> **新增过滤说明**：
> - PO 关闭/取消：`CLOSED_CODE` 在 `'CLOSED' / 'FINALLY CLOSED' / 'CLOSED FOR INVOICE'` 状态下不能再开票；`CANCEL_FLAG='Y'` 表示发运行已取消。
> - 币种一致：`RT.CURRENCY_CODE` 必须与发票头币种一致，否则 AP 标准接口会按 PO 币种重算金额，导致 AMOUNT 与传入不符。
> - 寄售物料（`PS.CONSIGNED_FLAG='Y'`）：本方案默认跟随，不做特殊过滤（与 `CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA` 一致）。如业务要求寄售不走 PO 匹配，需要在 SQL 中追加 `AND NVL(PS.CONSIGNED_FLAG, 'N') = 'N'`，或在 §6.1 接收侧拦截。

> **性能调优提示**：本 SQL 涉及 7 张表 join。`PH.SEGMENT1`、`MSI.SEGMENT1` 是高选择性入口，但 `RCV_TRANSACTIONS` 数据量大。如执行计划不理想，可考虑加 hint：
> ```sql
> SELECT /*+ LEADING(PH MSI PL PS RT SH MP) USE_NL(PH MSI PL PS RT SH MP) */ ...
> ```
> 让优化器先按 PO 号收敛到 `PH.PO_HEADER_ID`，再用 NL 关联接收事务。建议上线前用真实数据量在 UAT 跑 explain plan 验证。

对每条接收事务调用本包 `GET_RCV_INVOICE_QTY`（见 §2.4）计算可开票净数量，跳过 `X_QTY_INVOICED <= 0` 的事务。

### 5.4 步骤 12 改造伪代码

**前置改造：`C_INVOICES_L` 游标补字段**（pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2488–2527）：

```sql
-- 在 SELECT 列表的 SEGMENT15 之后追加（其它列保持不变）
                L.SEGMENT15,
                L.PO_NUMBER,                    -- 新增：行上 PO 号
                L.ITEM_CODE                     -- 新增：行上物料编码
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;
```

**新增局部变量**（声明在 `PROCESS_ONE_REIMB_INVOICE` 已有变量列表末尾）：

```sql
V_LINE_NO            NUMBER;                          -- 跨 HEC 行连续递增的接口行号
V_LINE_AMOUNT_TOTAL  NUMBER;                          -- 累计行金额，写头接口用
L_CCY_PRECISION      NUMBER;                          -- 当前发票币种精度
L_VALID_RT_COUNT     NUMBER;                          -- 当前 HEC 行成功 INSERT 的接口行数（用于"全部已开票"判断）
L_QTY_INVOICED       NUMBER;                          -- GET_RCV_INVOICE_QTY 出参：可开票净数量
L_BILLED_QTY         NUMBER;                          -- GET_RCV_INVOICE_QTY 出参：已开票数量
L_QTY_INVOICED_OUT   NUMBER;                          -- 写入接口行的 QUANTITY_INVOICED（AMOUNT 分支为 NULL）
L_UNIT_PRICE_OUT     NUMBER;                          -- 写入接口行的 UNIT_PRICE（AMOUNT 分支为 NULL）
L_AMOUNT_OUT         NUMBER;                          -- 写入接口行的 AMOUNT
L_RECEIPT_LINES      T_RECEIPT_LINE_TBL;              -- 候选接收事务集合
```

```sql
-- 头循环开始时初始化（保证跨发票不残留）
V_LINE_AMOUNT_TOTAL := 0;
V_LINE_NO           := 0;

-- 取当前发票币种精度（找不到币种时按 2 兜底）
BEGIN
   SELECT FC.PRECISION
     INTO L_CCY_PRECISION
     FROM FND_CURRENCIES FC
    WHERE FC.CURRENCY_CODE = R_INVOICES_H.ENTERED_CURRENCY_CODE;
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      L_CCY_PRECISION := 2;
END;

-- 步骤 12：行接口写入（改造后）
FOR R_INVOICES_L IN C_INVOICES_L(R_INVOICES_H.INVOICE_INTERFACE_ID) LOOP

    -- 判断是否走 PO 匹配路径
    IF R_INVOICES_L.PO_NUMBER IS NOT NULL
       AND R_INVOICES_L.ITEM_CODE IS NOT NULL
    THEN
        -- ===== PO 接收匹配路径 =====
        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '行 ' || R_INVOICES_L.LINE_NUMBER ||
                     ' 走 PO 匹配路径，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                     '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE);

        -- 查找候选接收事务（不含可开票数量过滤）
        GET_PO_RECEIPT_LINES(
            P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
            P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
            P_VENDOR_ID          => L_VENDOR_ID,
            P_ORG_ID             => P_ORG_ID,
            P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
            P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
            P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
            X_RECEIPT_LINES      => L_RECEIPT_LINES,
            X_RETURN_STATUS      => X_RETURN_STATUS,
            X_RETURN_MSG         => X_RETURN_MSG);

        IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1041';
            V_ERROR_MSG  := '查询 PO 接收事务失败，行号=' ||
                            R_INVOICES_L.LINE_NUMBER || '：' || X_RETURN_MSG;
            RAISE ERROR1_EXP;
        END IF;

        IF L_RECEIPT_LINES.COUNT = 0 THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1042';
            V_ERROR_MSG  := '未找到可开票接收事务，行号=' ||
                            R_INVOICES_L.LINE_NUMBER ||
                            '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                            '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                            '，接收日期范围=' ||
                            TO_CHAR(R_INVOICES_H.RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                            '~' ||
                            TO_CHAR(R_INVOICES_H.RECEIVE_END_DATE, 'YYYY-MM-DD');
            RAISE ERROR1_EXP;
        END IF;

        -- 每条候选事务：计算可开票数量，>0 才生成接口行
        L_VALID_RT_COUNT := 0;
        FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
            GET_RCV_INVOICE_QTY(
                P_ORG_ID                => P_ORG_ID,
                P_RCV_TRANSACTION_ID    => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                P_RECEIPT_REQUIRED_FLAG => L_RECEIPT_LINES(I).RECEIPT_REQUIRED_FLAG,
                X_QTY_INVOICED          => L_QTY_INVOICED,
                X_BILLED_TXN_QTY        => L_BILLED_QTY);

            -- 按 MATCHING_BASIS 分支取 QTY/UNIT_PRICE/AMOUNT
            IF L_RECEIPT_LINES(I).MATCHING_BASIS = 'AMOUNT' THEN
                -- AMOUNT 匹配：可开票净金额 = 接收金额 - 已开票金额
                L_AMOUNT_OUT := ROUND(
                    NVL(L_RECEIPT_LINES(I).RT_AMOUNT, 0)
                    - NVL(L_RECEIPT_LINES(I).RT_AMOUNT_BILLED, 0),
                    L_CCY_PRECISION);
                L_QTY_INVOICED_OUT := NULL;
                L_UNIT_PRICE_OUT   := NULL;

                IF L_AMOUNT_OUT <= 0 THEN
                    CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '跳过 AMOUNT 已全部开票事务，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，可开票金额=' || L_AMOUNT_OUT);
                    CONTINUE;
                END IF;
            ELSE
                -- QUANTITY 匹配：按可开票数量 × PO 单价计算
                IF NVL(L_QTY_INVOICED, 0) <= 0 THEN
                    CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '跳过 QTY 已全部开票事务，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，QTY_INVOICED=' || L_QTY_INVOICED);
                    CONTINUE;
                END IF;
                L_QTY_INVOICED_OUT := L_QTY_INVOICED;
                L_UNIT_PRICE_OUT   := L_RECEIPT_LINES(I).UNIT_PRICE;
                L_AMOUNT_OUT       := ROUND(L_QTY_INVOICED * L_RECEIPT_LINES(I).UNIT_PRICE,
                                            L_CCY_PRECISION);
            END IF;

            L_VALID_RT_COUNT := L_VALID_RT_COUNT + 1;
            V_LINE_NO        := V_LINE_NO + 1;

            INSERT INTO AP_INVOICE_LINES_INTERFACE (
                ATTRIBUTE11, ATTRIBUTE12,
                INVOICE_ID, INVOICE_LINE_ID,
                LINE_NUMBER, LINE_TYPE_LOOKUP_CODE,
                AMOUNT, ACCOUNTING_DATE, DESCRIPTION,
                MATCH_OPTION,
                PO_HEADER_ID, PO_LINE_ID, PO_LINE_LOCATION_ID,
                PO_DISTRIBUTION_ID, PO_RELEASE_ID,
                RCV_TRANSACTION_ID, RECEIPT_NUMBER,
                SHIP_TO_LOCATION_ID, INVENTORY_ITEM_ID, ITEM_DESCRIPTION,
                QUANTITY_INVOICED, UNIT_PRICE,
                LAST_UPDATED_BY, LAST_UPDATE_DATE, LAST_UPDATE_LOGIN,
                CREATED_BY, CREATION_DATE,
                ORG_ID,
                ATTRIBUTE2, ATTRIBUTE3, ATTRIBUTE4, ATTRIBUTE13, ATTRIBUTE14
            ) VALUES (
                R_INVOICES_H.INVOICE_INTERFACE_ID, R_INVOICES_L.INVOICE_LINE_ID,
                V_IFACE_INVOICE_ID, AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                V_LINE_NO, 'ITEM',
                L_AMOUNT_OUT, R_INVOICES_H.GL_DATE,
                SUBSTRB(R_INVOICES_L.DESCRIPTION, 1, 200),
                'R',
                L_RECEIPT_LINES(I).PO_HEADER_ID,
                L_RECEIPT_LINES(I).PO_LINE_ID,
                L_RECEIPT_LINES(I).PO_LINE_LOCATION_ID,
                NULL,
                L_RECEIPT_LINES(I).PO_RELEASE_ID,
                L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                L_RECEIPT_LINES(I).RECEIPT_NUMBER,
                L_RECEIPT_LINES(I).SHIP_TO_LOCATION_ID,
                L_RECEIPT_LINES(I).INVENTORY_ITEM_ID,
                L_RECEIPT_LINES(I).ITEM_DESCRIPTION,
                L_QTY_INVOICED_OUT, L_UNIT_PRICE_OUT,
                FND_GLOBAL.USER_ID, SYSDATE, -1,
                FND_GLOBAL.USER_ID, SYSDATE,
                R_INVOICES_H.ORG_ID,
                R_INVOICES_L.ATTRIBUTE2, R_INVOICES_L.ATTRIBUTE3,
                R_INVOICES_L.ATTRIBUTE4, R_INVOICES_L.ATTRIBUTE13,
                R_INVOICES_L.ATTRIBUTE14);
            V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + L_AMOUNT_OUT;
        END LOOP;

        -- 全部接收事务都已开票完，整张发票按错误处理
        IF L_VALID_RT_COUNT = 0 THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1043';
            V_ERROR_MSG  := '所有候选接收事务均已全部开票，行号=' ||
                            R_INVOICES_L.LINE_NUMBER;
            RAISE ERROR1_EXP;
        END IF;

    ELSE
        -- ===== 原有费用报销路径 =====
        -- 12.1 EXECUTE IMMEDIATE V_ACCOUNT_LIST_SQL（pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2929–2942 原代码完整保留）
        -- 12.2 FND_FLEX_EXT.GET_CCID（pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2944–2957 原代码完整保留）
        -- 12.3 INSERT INTO AP_INVOICE_LINES_INTERFACE 原 INSERT 完整保留，唯一改动：
        --      把 LINE_NUMBER 列对应的 R_INVOICES_L.NO 改为 V_LINE_NO（V_LINE_NO 在 INSERT 前先 +1）
        V_LINE_NO := V_LINE_NO + 1;
        INSERT INTO AP_INVOICE_LINES_INTERFACE (...) VALUES (...);  -- 原 INSERT 列与值映射完全保留，仅 LINE_NUMBER 取值改为 V_LINE_NO
        V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + R_INVOICES_L.ENTERED_AMOUNT;
    END IF;

END LOOP;

-- 头循环结束后：方案 A 差额信息日志（不报错，仅记录）
IF V_LINE_AMOUNT_TOTAL <> NVL(R_INVOICES_H.ENTERED_AMOUNT, 0) THEN
    CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
        P_MSG => 'PO 匹配后行金额合计与 HEC 传入金额不一致，' ||
                 'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                 '，行合计=' || TO_CHAR(V_LINE_AMOUNT_TOTAL) ||
                 '，HEC 传入=' || TO_CHAR(R_INVOICES_H.ENTERED_AMOUNT) ||
                 '，差额=' || TO_CHAR(V_LINE_AMOUNT_TOTAL - NVL(R_INVOICES_H.ENTERED_AMOUNT, 0)));
END IF;

-- 步骤 12 结束后，写头接口
-- [改造点] 原 INSERT INTO AP_INVOICES_INTERFACE 完整保留（pkg/CUX_PROCESS_DOC_HEC_PCK.pck:3019–3111），
--   只把 INVOICE_AMOUNT 列对应的 VALUES 由 R_INVOICES_H.ENTERED_AMOUNT 改为 V_LINE_AMOUNT_TOTAL；
--   INVOICE_TYPE_LOOKUP_CODE 列对应的 VALUES 保持原 NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT') 不变。
INSERT INTO AP_INVOICES_INTERFACE (
    /* ...原所有列保持不变... */
    INVOICE_TYPE_LOOKUP_CODE,
    INVOICE_AMOUNT,
    /* ...原所有列保持不变... */
) VALUES (
    /* ...原所有值保持不变... */
    NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT'),  -- 保持原逻辑
    V_LINE_AMOUNT_TOTAL,                                            -- [唯一改动点] 原值是 R_INVOICES_H.ENTERED_AMOUNT
    /* ...原所有值保持不变... */
);
```

---

## 6. 校验逻辑变化

### 6.1 接收方包（CUX_DOC_HEC_PCK）校验变化

`VALIDATE_REIMB_INVOICE_HEADER` 和 `VALIDATE_REIMB_INVOICE_LINE` 的校验逻辑需要调整：

| 校验项                                 | 原逻辑                                                  | 新逻辑                                                                                            |
| -------------------------------------- | ------------------------------------------------------- | ------------------------------------------------------------------------------------------------- |
| 头行金额一致性（HEC 中间表内部）       | 头金额 = 行金额合计（已有前提条件：头行都有金额才校验） | **不变**：接收时仍然校验 HEC 头/行 `ENTERED_AMOUNT` 自身一致；处理包侧不再做"AP 头金额 vs HEC 行金额"的二次校验，AP 头接口直接用 `V_LINE_AMOUNT_TOTAL` 写入，差异通过日志告知（方案 A） |
| 行必填：`ENTERED_AMOUNT`             | 必填                                                    | **不变**，PO 匹配行也需要传 `ENTERED_AMOUNT`（用于接收时校验，处理时不直接落到 AP 接口） |
| 行新增校验：PO_NUMBER + ITEM_CODE 组合 | 无                                                      | 三种情况口径明确：(1) 都填→走 PO 匹配；(2) 都不填→走费用报销；(3) 只填一个→报错"PO_NUMBER 和 ITEM_CODE 必须同时填写或同时为空" |
| 头新增校验：接收日期范围必填           | 无                                                      | 若行上有 PO 匹配行（PO_NUMBER+ITEM_CODE 都填），则头上 `RECEIVE_START_DATE` 和 `RECEIVE_END_DATE` 必须同时不为空 |
| 头新增校验：接收日期范围合理性         | 无                                                      | 若两端都填，必须 `RECEIVE_START_DATE <= RECEIVE_END_DATE`，否则报错"接收开始日期不能晚于结束日期"。避免落到处理包后被静默吞为空集，最终报误导性的 1042 |

### 6.2 处理包（CUX_PROCESS_DOC_HEC_PCK）新增校验

在 `GET_PO_RECEIPT_LINES` 内部：

- `1041`：PO 接收事务查询执行失败（异常返回）
- `1042`：未找到候选接收事务（PO/物料/接收日期范围 + OU/供应商组合查不到 RECEIVE/MATCH 事务）
- `1043`：所有候选接收事务均已全部开票（可开票数量都 ≤ 0）
- `1044`：（保留）未来如需细分 PO 不存在
- `1045`：（保留）未来如需细分 ITEM_CODE 在当前 PO 上不存在

> **错误码避让说明**：现有代码已占用 1029（系统生成账户组合错误，pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2953）、1030（接口表写入失败，pkg/CUX_PROCESS_DOC_HEC_PCK.pck:3009/3116）、1034（核销锁定失败，pkg/CUX_PROCESS_DOC_HEC_PCK.pck:3307）；本次新增错误码统一使用 1041–1045 段位。1044/1045 暂时保留，后续如需要把"PO 不存在"和"物料编码在 PO 上不存在"从 1042 拆出来时直接占用，避免再次扩段。

---

## 7. 影响范围分析

| 模块                           | 改动类型     | 说明                                                                                                          |
| ------------------------------ | ------------ | ------------------------------------------------------------------------------------------------------------- |
| `CUX_DOC_HEC_PCK`            | 新增校验     | 行上 PO_NUMBER/ITEM_CODE 组合校验；头上接收日期范围校验                                                       |
| `CUX_PROCESS_DOC_HEC_PCK`    | 核心改造     | `C_INVOICES_L` 游标补字段；新增 `GET_PO_RECEIPT_LINES` 与 `GET_RCV_INVOICE_QTY` 方法；步骤 12 行接口写入分支；头接口金额改为行合计 |
| `CUX_AP_INVOICE_MATCH_PVT`   | 不修改       | 现有 `POPULATE_RECT_QTY` 异常吞没问题不在本次修复范围；本包内自封装替代实现                                  |
| `CUX_REIMB_INVOICE_L`        | 已有字段     | `PO_NUMBER`、`ITEM_CODE` 已存在，无需 DDL 变更                                                            |
| `CUX_REIMB_INVOICE_H`        | 已有字段     | `RECEIVE_START_DATE`、`RECEIVE_END_DATE` 已存在，无需 DDL 变更                                            |
| `AP_INVOICE_LINES_INTERFACE` | 新增字段使用 | 新增 `MATCH_OPTION`、`RCV_TRANSACTION_ID`、`RECEIPT_NUMBER`、`PO_*`、`INVENTORY_ITEM_ID`、`QUANTITY_INVOICED`、`UNIT_PRICE`、`SHIP_TO_LOCATION_ID` 等字段写入 |
| `AP_INVOICES_INTERFACE`      | 字段值变化   | `INVOICE_TYPE_LOOKUP_CODE` 沿用 HEC 中间表传入值（保持原 `NVL(...,'EXPENSE REPORT')` 逻辑）；`INVOICE_AMOUNT` 改为行合计 |

---

## 8. 边界场景处理

| 场景                                                | 处理方式                                                               |
| --------------------------------------------------- | ---------------------------------------------------------------------- |
| 同一张发票，部分行有 PO_NUMBER，部分行没有          | 混合处理：有 PO 的走匹配路径，没有的走费用路径；头类型沿用 HEC 中间表传入值，由 HEC 侧根据业务场景决定（不在处理包侧固定） |
| 一条 HEC 行对应多条接收事务                         | 每条接收事务生成一条接口行，`V_LINE_NO` 全局连续递增                   |
| 接收日期范围内有多个 PO 发运行（同 PO 号 + 同物料） | 全部纳入，每条 RECEIVE/MATCH 事务独立生成接口行                        |
| 接收事务已部分开票（可开票数量 < 接收数量）         | 只开可开票净数量，金额按净数量 × 单价计算                             |
| 接收事务已全部开票（可开票数量 ≤ 0）                | 跳过该事务，不生成接口行                                               |
| 所有接收事务均已全部开票                            | 报错 `1043`，整张发票处理失败                                        |
| `RECEIVE_START_DATE` / `RECEIVE_END_DATE` 为空  | 由 §6.1 入口校验拦截（行有 PO 匹配则头日期必填），处理包不再做兜底；DEV 库接收数据量大，无范围 SQL 会全表扫描 |
| PO 单价与 HEC 传入 `ENTERED_AMOUNT` 不一致        | 方案 A：以接收计算金额为准，日志记录差异，不报错；方案 B：差额行回填 |
| `MATCHING_BASIS='AMOUNT'` 的 PO                  | `QUANTITY_INVOICED` / `UNIT_PRICE` 传 NULL，`AMOUNT` 取接收净金额；DEV 暂无样本，UAT 补测 |
| HEC 行 `ENTERED_AMOUNT` 为 0                     | 仍走 PO 匹配路径（PO_NUMBER+ITEM_CODE 都填的话）。`ENTERED_AMOUNT` 不参与 AP 接口写入，不影响接口行生成；方案 A 头合计与 HEC 0 必然不等，仅日志记录 |
| HEC 行 `ENTERED_AMOUNT` 为负数                   | 接收方包 `VALIDATE_REIMB_INVOICE_LINE` 现有必填校验已通过；处理包不在 PO 匹配路径侧再做正负校验。负数行金额由接收侧业务（如退款/贷项）决定，AP 标准接口在 `INVOICE_TYPE_LOOKUP_CODE` 支持负数行的类型下（如 `STANDARD`、`MIXED`）可写入 |
| 多个 PO 都包含同一 ITEM_CODE 在同一接收日期范围   | 全部命中：每条候选 RECEIVE/MATCH 事务都生成一条接口行（按 SQL `ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID`）。如业务希望按 PO_NUMBER 做强收敛，可在 §6.1 加"PO_NUMBER 必须在 OU+VENDOR 下唯一"的前置校验；本方案默认接受多 PO 命中 |

---

## 9. 开发任务拆解

| 序号 | 任务                                                                                                 | 涉及文件                        | 优先级 | 依赖 |
| ---- | ---------------------------------------------------------------------------------------------------- | ------------------------------- | ------ | ---- |
| T1   | 更新 `C_INVOICES_L` 游标，补充 `PO_NUMBER`、`ITEM_CODE` 字段（其它任务的前置依赖，必须最先完成）        | `CUX_PROCESS_DOC_HEC_PCK.pck` | P0     | —    |
| T2   | 在 `CUX_PROCESS_DOC_HEC_PCK` 包体顶部新增 `T_RECEIPT_LINE_REC` / `T_RECEIPT_LINE_TBL` 类型定义         | `CUX_PROCESS_DOC_HEC_PCK.pck` | P0     | —    |
| T3   | 实现 `GET_PO_RECEIPT_LINES` 私有方法（按 §5.3 SQL 查候选接收事务，含 MATCHING_BASIS / RECEIPT_REQUIRED_FLAG / 币种 / PO 关闭过滤） | `CUX_PROCESS_DOC_HEC_PCK.pck` | P0     | T2   |
| T4   | 实现 `GET_RCV_INVOICE_QTY` 私有方法（按 §2.4，先 `MO_GLOBAL.SET_POLICY_CONTEXT` 再调 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES`） | `CUX_PROCESS_DOC_HEC_PCK.pck` | P0     | —    |
| T5   | 改造 `PROCESS_ONE_REIMB_INVOICE` 步骤 12 行接口写入逻辑（V_LINE_NO 初始化 + PO/费用分支 + QTY/AMOUNT 子分支 + 跳过 0 可开票事务 + 头循环结束差额日志） | `CUX_PROCESS_DOC_HEC_PCK.pck` | P0     | T1,T2,T3,T4 |
| T6   | 改造头接口 INSERT：仅替换 `INVOICE_AMOUNT` 列对应值为 `V_LINE_AMOUNT_TOTAL`，其它列保持不变 | `CUX_PROCESS_DOC_HEC_PCK.pck` | P0     | T5   |
| T7   | 在 `CUX_DOC_HEC_PCK` 的 `VALIDATE_REIMB_INVOICE_LINE` 新增 PO_NUMBER/ITEM_CODE 组合校验（同时填或同时为空） | `CUX_DOC_HEC_PCK.pck`         | P0     | —    |
| T8   | 在 `CUX_DOC_HEC_PCK` 的 `VALIDATE_REIMB_INVOICE_HEADER` 新增接收日期范围校验（行有 PO 匹配则头日期必填） | `CUX_DOC_HEC_PCK.pck`         | P0     | T7   |
| T9   | DEV/UAT 联调：用 §11 提供的样本（**先重新筛选确认仍可开票**）验证 PO 匹配路径；UAT 补一笔 Amount-based PO 测试 AMOUNT 分支 | `sql/test/`                    | P0     | T1–T8 |
| T10  | 上线沟通：方案 A 下 AP `INVOICE_AMOUNT` 与 HEC `ENTERED_AMOUNT` 可能不一致，对账口径以财务侧确认结果为准 | —                              | P1     | —    |

---

## 10. 关键注意事项

1. **`C_INVOICES_L` 游标需补充字段**：当前游标未查 `PO_NUMBER` 和 `ITEM_CODE`（pkg/CUX_PROCESS_DOC_HEC_PCK.pck:2488–2527），需要在游标 SELECT 列表中加上这两个字段。
2. **行号 `V_LINE_NO` 需要跨 HEC 行连续，且每张发票头循环开始处初始化为 0**：原来每条 HEC 行用 `R_INVOICES_L.NO`（游标 ROWNUM），PO 匹配路径一条 HEC 行可能生成多条接口行，需要改为方法级变量 `V_LINE_NO` 统一递增；初始化必须放在头循环开始处，避免跨发票残留。
3. **`SAVE_REIMB_INVOICE_DOC` 中的头行金额一致性校验**：接收时的校验是 `ENTERED_AMOUNT` 合计，处理时头接口金额改为行计算合计，两者可能不一致。这是预期行为，HEC 自身校验保留不变，处理包不再做一次金额一致性校验。
4. **`INVOICE_TYPE_LOOKUP_CODE` 由 HEC 中间表决定**：详见 §3 表后说明。处理包不在 PO 匹配路径侧固定值，沿用原 `NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT')` 逻辑。
5. **`PO_DISTRIBUTION_ID = NULL` 是必须的**：AP 标准接口在 `MATCH_OPTION='R'` 时，会沿 `RCV_TRANSACTION_ID → RCV_TRANSACTIONS.PO_DISTRIBUTION_ID` 自动找分配。当 PO 有多条分配（多账套/多预算）时 AP 会按比例自动拆分，这影响成本核算分布，上线前需要财务侧确认。
6. **`MTL_SYSTEM_ITEMS_B` 走主组织**：用 `PS.SHIP_TO_ORGANIZATION_ID` → `MTL_PARAMETERS.MASTER_ORGANIZATION_ID` 查 `SEGMENT1`。物料编码在主组织维护，子库存组织复制；用收货组织在没分配该物料的子库存中会查不到。
7. **`POPULATE_RECT_QTY` 不可直接复用**：现版本（pkg/CUX_AP_INVOICE_MATCH_PVT.pck:357–443）末尾 `EXCEPTION WHEN OTHERS THEN NULL` 吞异常，会让 `X_QTY_INVOICED` / `X_RECT_QTY_BILLED` 返回 NULL；本包必须自己封装 `GET_RCV_INVOICE_QTY`，且调用前先 `MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID)` 设 OU 上下文，否则标准 API 报 `ORA-01403`。
8. **已导入续跑路径不受影响**：`PROCESS_ONE_REIMB_INVOICE` 第 2622–2705 行处理 `INT_STATUS IN (IMPORT_SUCCESS, VALIDATE_FAILED)` 的续跑分支，跳过整个步骤 12，本次改造不修改这一段。
9. **接收事务 `TRANSACTION_TYPE` 必须是 `RECEIVE` 或 `MATCH`**：与 `CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA`（pkg/CUX_AP_INVOICE_MATCH_PVT.pck:1182）保持一致；`DELIVER` 仅在子库交付链上出现，不是 AP 标准接口 `MATCH_OPTION='R'` 的匹配目标。
10. **金额精度按币种**：`ROUND(AMOUNT, P_PRECISION)` 的 `P_PRECISION` 取自 `FND_CURRENCIES.PRECISION`，不要硬编码 2 位（DEV 库 CNY/USD/JPY 等都是 2，业务上 JPY/KRW 实际为 0；需要按真实库的 `FND_CURRENCIES` 取值）。
11. **并发与幂等的隐含假设**：本方案的可开票数量计算依赖 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES` 实时返回的 `BILLED_TXN_QTY`，而 `BILLED_TXN_QTY` 仅在正式 AP 发票生成后才会更新。因此本方案的幂等性建立在以下隐含假设上：**同一 RT 在两次 `PROCESS_ONE_REIMB_INVOICE` 调用之间，前一次必须已经完成 `AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES` 并落到 `AP_INVOICES_ALL`**。当前主流程串行调用 `IMPORT_INVOICES`，假设成立；如未来主流程改为异步或并发提交多张发票（同 OU+VENDOR），存在同 RT 双开票风险，需要额外加"接口表 `RCV_TRANSACTION_ID` 唯一约束"或"PROCESS_ONE_REIMB_INVOICE 在 OU+VENDOR 维度排队"。

---

## 11. 数据验证结果与可用样本（DEV 库 ebs_DEV，2026-05-19）

### 11.1 验证脚本

| 脚本 | 状态 | 用途 |
|------|------|------|
| `sql/test/verify_po_match_data_sqlplus.sql` | **保留** | 候选样本筛选 + 主组织 SEGMENT1 关联验证 |
| `sql/test/verify_po_match_qty2_sqlplus.sql` | **最终采用** | 直接调用 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES`（含 `MO_GLOBAL.SET_POLICY_CONTEXT`），验证可开票净数量 |
| `sql/test/verify_po_match_qty_sqlplus.sql`   | **已废弃** | 早期复用 `CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY` 路径，因吞异常返回 NULL，仅作存档参考，**不要用于回归** |

### 11.2 验证结论

| 验证项 | 结果 |
|--------|------|
| `TRANSACTION_TYPE` 用 `'DELIVER'`/`'RECEIVE'` 哪个 | `RECEIVE`/`DELIVER` 在 VENDOR 来源中各 91 条；`MATCH_OPTION='R'` 必须用 `RECEIVE`/`MATCH`，与 `CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA` 一致 |
| 调用 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES` | **必须先 `MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID)`**，否则报 `ORA-01403` |
| 主组织取 `SEGMENT1` | 样本主组织全部为 82，与项目内 `CUX_AP_INVOICE_MATCH_PVT` 第 1281 行硬编码 82 的口径一致 |
| `MATCHING_BASIS` 分布 | 截至 2026-05-19 验证时，DEV 库近 6 个月（约 2025-11-19 之后）349 条已审批 PO 发运行全部为 `QUANTITY`，未取到 `AMOUNT` 样本 |
| `FND_CURRENCIES.PRECISION` | CNY/USD/JPY/KRW/EUR/HKD 在 DEV 库都是 2（业务上 JPY/KRW 通常为 0，以真实库为准） |

### 11.3 可用测试样本

> **前提 1**：DEV 库当前所有样本 `BILLED_TXN_QTY = 0`（未开过票），所以"可开票数量 = 接收数量"。UAT 部分开票回归时可开票数量会小于接收数量，需要单独构造场景。

> **前提 2（重要）**：以下样本日期为 2025-11-27 / 2025-11-28，如果在测试间隔被其它流程开票，样本会失效。**使用前先跑 `sql/test/verify_po_match_data_sqlplus.sql` 重新筛选当前仍可开票的 RT_ID**，或参照脚本逻辑用同一组 OU+VENDOR+日期范围查询新样本。

**样本 A — 多事务多物料场景（一对多）**

| 字段 | 值 |
|------|----|
| ORG_ID | 152 |
| VENDOR_ID | 319621 |
| RECEIVE_START_DATE | 2025-11-27 |
| RECEIVE_END_DATE | 2025-11-28 |

构造 4 条 HEC 行：

| HEC 行 | PO_NUMBER | ITEM_CODE | 命中 RT 数 | RT_ID | 单价 | 可开票数量 | 行金额 |
|--------|-----------|-----------|------------|-------|------|----------|--------|
| 1 | RE20251127034011 | 581821 | 1 | 24024483 | 18.465133 | 2400 | 44316.32 |
| 2 | RE20251127034011 | 581825 | 1 | 24024485 | 26.598585 | 2400 | 63836.60 |
| 3 | RE20251128034017 | 581825 | 1 | 24024487 | 26.598585 | 30   | 797.96 |
| 4 | RE20251128034013 | 581821 | 1 | 24024489 | 18.465133 | 140  | 2585.12 |

预期 `INVOICE_AMOUNT` = 44316.32 + 63836.60 + 797.96 + 2585.12 = **111536.00**

**样本 B — 边界小额场景（单事务）**

| 字段 | 值 |
|------|----|
| ORG_ID | 152 |
| VENDOR_ID | 319621 |
| RECEIVE_START_DATE | 2025-11-28 |
| RECEIVE_END_DATE | 2025-11-28 |
| PO_NUMBER | RE20251128034017 |
| ITEM_CODE | 581825 |
| 预期 RT_ID | 24024487 |
| 单价 | 26.598585 |
| 可开票数量 | 30 |
| 行金额 | 797.96 |

**样本 C — 混合场景（PO 匹配 + 费用报销）**

在样本 A（4 条 PO 匹配行）基础上追加 1 条费用报销行（不带 `PO_NUMBER` / `ITEM_CODE`，走 SEGMENT1~7 + CCID 路径）。最终发票预期产生 5 条接口行，`V_LINE_NO` 连续 1~5。

费用行参数示例（SEGMENT 取 DEV 测试值，业务上以实际 OU=152 的会计科目为准）：

| 字段 | 值 |
|------|----|
| LINE_NUMBER | 5（HEC 中间表行序号） |
| DESCRIPTION | "差旅费报销" |
| ENTERED_AMOUNT | 1000.00 |
| SEGMENT1 | 152（公司） |
| SEGMENT2 | 1010（部门，按 OU=152 维护值） |
| SEGMENT3 | 6601（费用科目，差旅费） |
| SEGMENT4 | 0000 |
| SEGMENT5 | 0000 |
| SEGMENT6 | 0000 |
| SEGMENT7 | 0000 |

预期：第 5 条接口行 `LINE_TYPE_LOOKUP_CODE='ITEM'`、`DIST_CODE_COMBINATION_ID` = 上述 SEGMENT 生成的 CCID、`MATCH_OPTION` 为 NULL（不传）；`V_LINE_AMOUNT_TOTAL = 111536.00 + 1000.00 = 112536.00`。

### 11.4 暂未覆盖、UAT 需要补测

- `MATCHING_BASIS='AMOUNT'` 分支：DEV 库无样本，UAT 上线前补一笔 Amount-based PO 测试。
- 部分已开票场景：DEV 样本 `BILLED_TXN_QTY` 都是 0（未开过票）；UAT 上需要做"先开一半 → 再开剩余"的回归。
- 全部已开票（应触发错误码 1043）：UAT 用样本 B 开票后再用同条件复测。

### 11.5 UAT 验证 Checklist

| # | 验证项 | 输入 | 验证 SQL/方法 | 预期 | 通过标准 |
|---|--------|------|--------------|------|--------|
| 1 | QTY 匹配 - 单 RT | 样本 B（OU=152, PO=RE20251128034017, ITEM=581825, 日期=2025-11-28） | 调 `PROCESS_ONE_REIMB_INVOICE` 后查 `AP_INVOICE_LINES_INTERFACE` | 1 条接口行，`MATCH_OPTION='R'`，`AMOUNT=797.96`，`RCV_TRANSACTION_ID=24024487` | 字段值全部匹配 |
| 2 | QTY 匹配 - 多 RT 一对多 | 样本 A | 同上 | 4 条接口行，`V_LINE_NO` 连续递增，金额合计 111536.00 | INSERT 行数=4 且 `INVOICE_AMOUNT=111536.00` |
| 3 | 混合分支（PO+费用） | 样本 C | 同上 | 4 条 PO 匹配行 + 1 条费用行，`V_LINE_NO` 跨分支连续 | LINE_NUMBER 1~5 无跳号 |
| 4 | AMOUNT 匹配 | UAT 构造一笔 Amount-based PO+RCV | 同上 | `QUANTITY_INVOICED/UNIT_PRICE` 为 NULL，`AMOUNT` 为接收净金额 | 字段口径符合 §2.3 表格 |
| 5 | 部分已开票回归 | 先用样本 A 部分数量开票，再用同 PO+ITEM 复跑 | 调 `RCV_INVOICE_MATCHING_SV.GET_QUANTITIES` 验证 `BILLED_TXN_QTY` | 第二次接口行 `QUANTITY_INVOICED = 净接收 - BILLED_TXN_QTY`，跳过已全开 RT | 不出现重复开票 |
| 6 | 错误码 1042 | 用一个不存在的 PO_NUMBER | 跑 `PROCESS_ONE_REIMB_INVOICE` | 返回 `RETCODE=2`，`ERRBUF` 含 `1042` 与"未找到可开票接收事务" | 状态码与消息匹配 |
| 7 | 错误码 1043 | 样本 B 全开票后同条件再跑 | 同上 | 返回 `1043` "所有候选接收事务均已全部开票" | 状态码与消息匹配 |
| 8 | 入口校验：组合校验 | HEC 行只填 PO_NUMBER 不填 ITEM_CODE | `VALIDATE_REIMB_INVOICE_LINE` | 校验失败，错误信息含"必须同时填写或同时为空" | 接收侧拦截 |
| 9 | 入口校验：日期合理性 | 头 START=2025-11-28, END=2025-11-27 | `VALIDATE_REIMB_INVOICE_HEADER` | 校验失败，错误信息含"接收开始日期不能晚于结束日期" | 接收侧拦截 |
| 10 | 已导入续跑路径 | 先成功开票，把状态人工改为 `IMPORT_SUCCESS` 复跑 | 跑 `PROCESS_ONE_REIMB_INVOICE` | 跳过步骤 12，直接走验证/续跑分支 | 不重复写接口 |

---

## 12. 上线部署清单

| 步骤 | 操作 | 涉及文件 / 命令 | 备注 |
|------|------|----------------|------|
| 1 | 数据库表结构（已上线，无需重跑） | `sql/release/alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql` | 已添加 `RECEIVE_START_DATE/END_DATE`、`PO_NUMBER`、`ITEM_CODE` 四个字段；如目标库未执行需先执行 |
| 2 | 编译接收方包 | `pkg/CUX_DOC_HEC_PCK.pck` | 含 `VALIDATE_REIMB_INVOICE_HEADER/LINE` 新增校验（T7、T8） |
| 3 | 编译处理包 | `pkg/CUX_PROCESS_DOC_HEC_PCK.pck` | 含 `C_INVOICES_L` 游标、`T_RECEIPT_LINE_*` 类型、`GET_PO_RECEIPT_LINES`、`GET_RCV_INVOICE_QTY`、`PROCESS_ONE_REIMB_INVOICE` 步骤 12 改造、头接口 INSERT 改造（T1–T6） |
| 4 | DEV 冒烟 | 用 §11.3 样本 B 单条跑通 | 跑前先用 `verify_po_match_data_sqlplus.sql` 确认样本仍可开票 |
| 5 | UAT 全量回归 | §11.5 Checklist 10 项 | 含 AMOUNT 分支、部分开票、全开票、入口校验、续跑路径 |
| 6 | 上线沟通 | 财务/HEC 侧确认 | 方案 A 下 AP `INVOICE_AMOUNT` 与 HEC `ENTERED_AMOUNT` 可能不一致，对账口径以确认结果为准 |
| 7 | 生产部署 | 同步骤 2、3 在生产库重新编译 | 部署前先备份原 `.pck` 当前生产版本 |
| 8 | 上线后观察 | 头一周关注日志关键字"PO 匹配后行金额合计与 HEC 传入金额不一致" | 用于判断方案 A 差异频率，决定是否切换方案 B |

> **回滚策略**：保留生产库原 `CUX_PROCESS_DOC_HEC_PCK.pck` / `CUX_DOC_HEC_PCK.pck` 备份；如有严重问题，按备份回退。表字段（DDL）已上线且向后兼容，无需 DROP。

---

## 13. 变更历史

**V1.0**（2026-05-18，echizen_hua）：初稿。

**V1.1**（2026-05-19，基于 DEV 库数据验证结果）：
1. 接收事务过滤改为 `TRANSACTION_TYPE IN ('RECEIVE','MATCH')`，与 `CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA` 一致；原 `'DELIVER'` 在 `MATCH_OPTION='R'` 下查不到事务。
2. 不直接复用 `CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY`：现版本 `EXCEPTION WHEN OTHERS THEN NULL` 吞掉异常导致返回 NULL；改为本包自封装 `GET_RCV_INVOICE_QTY`，调用前先设 `MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID)`，否则标准 API 报 `ORA-01403`。
3. `MTL_SYSTEM_ITEMS_B` 关联改走主组织（`MTL_PARAMETERS.MASTER_ORGANIZATION_ID`），不再用 `PS.SHIP_TO_ORGANIZATION_ID`。
4. INSERT 模板按现有 `PROCESS_ONE_REIMB_INVOICE` 步骤 12 的列与值映射对齐；§2.3 字段表中 `INVOICE_LINE_ID` / `INVOICE_ID` 注释互换问题已修正。
5. 行金额精度按 `FND_CURRENCIES.PRECISION` 取，不再硬编码 `ROUND(...,2)`；并补充 `MATCHING_BASIS='AMOUNT'` 分支处理。
6. 错误码段位调整为 1040–1045，避免与现有 1029/1030/1034 冲突。
7. `INVOICE_TYPE_LOOKUP_CODE` 保持原逻辑不变（沿用 HEC 中间表传入值，处理包侧不固定）。
8. 差额行（方案 B）显式置 `MATCH_OPTION/PO_*/RCV_TRANSACTION_ID = NULL`，防御 trigger 默认值干扰。
9. `V_LINE_NO` 在头循环开始处初始化为 0，避免跨发票残留。
10. §6.1 的两条入口校验由 P1 升 P0（PO_NUMBER+ITEM_CODE 组合校验、接收日期范围校验）。
11. 已导入续跑路径（`INT_STATUS IN IMPORT_SUCCESS, VALIDATE_FAILED`）不受本次改造影响，明确声明。

**V1.2**（2026-05-19，自审查后补充）：
1. §5.3 SQL 增加 PO 关闭/取消过滤（`PH.CLOSED_CODE` / `PS.CLOSED_CODE` / `PS.CANCEL_FLAG`），避免开已关闭/取消的 PO。
2. §5.3 SQL 增加币种一致过滤（`RT.CURRENCY_CODE = R_INVOICES_H.ENTERED_CURRENCY_CODE`），与 `CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA:1196` 一致。
3. §4 方案 B 修齐：头类型沿用 HEC 传入值；差额按 `L_CCY_PRECISION`；差额行 INSERT 显式列出 `MATCH_OPTION/PO_*/RCV_TRANSACTION_ID = NULL`；差额标识从 `ATTRIBUTE13` 移到 `ATTRIBUTE15`。
4. §5.2 `T_RECEIPT_LINE_REC` 字段对齐 §5.3 SQL 与 §5.4 调用。
5. §5.4 币种精度查询加 `EXCEPTION WHEN NO_DATA_FOUND THEN L_CCY_PRECISION := 2`。
6. §5.4 新增局部变量清单单列说明。
7. §5.4 `MATCHING_BASIS='AMOUNT'` 分支补参考取数 `RT.AMOUNT - NVL(RT.AMOUNT_BILLED,0)`。
8. §4 方案 B 明确"行级差额"。
9. §11.1 标注最终采用脚本与过程脚本，避免误用。
10. §11.3 标注 DEV 样本 `BILLED_TXN_QTY = 0` 的前提。

**V1.3**（2026-05-19，用户反馈）：
1. `INVOICE_TYPE_LOOKUP_CODE` 不在处理包侧固定，沿用 HEC 中间表传入值；§3、§4、§5.4、§7、§8、§9、§10 同步对齐。

**V1.4**（2026-05-19，自审查后补充）：
1. §4 方案 A 描述与 §5.4 实现对齐，头循环结束后补差额信息日志。
2. §5.4 头接口 INSERT 改为"原 INSERT 完整保留，仅替换 `INVOICE_AMOUNT` 列对应值"。
3. §6.1 表格"头行金额一致性"行措辞精准化。
4. §9 任务表重排：T1 升为"补游标字段"，并加"依赖"列。
5. §3 表格只保留 `INVOICE_AMOUNT` 一行变化。
6. §11.3 加"样本失效保护"。
7. §6.1 PO_NUMBER/ITEM_CODE 组合校验补三种情况口径。
8. §5.4 顶部加 `C_INVOICES_L` 游标 diff。
9. §8 边界场景补 `ENTERED_AMOUNT = 0` 与 `< 0` 处理口径。

**V1.5**（2026-05-19，自审查后补充，详见文档头部修订摘要）：
1. `GET_RCV_INVOICE_QTY` OU 上下文还原 + EXCEPTION 处理。
2. §5.4 变量重命名 + 费用路径补 12.1/12.2 + emoji 替换。
3. §10 第 4 条改为引用 §3。
4. §6.1 增加日期合理性校验。
5. §5.3 SQL 增加 ROWID 兜底 + 寄售说明 + 性能 hint。
6. §6.2 错误码 1044/1045 预留段位。
7. §8 多 PO 同 ITEM_CODE 场景。
8. §10 并发幂等假设说明。
9. §11.5 UAT 验证 Checklist。
10. §13 变更历史 + §14 上线部署清单。
11. §11.2 时间锚点 + §2.3 ATTRIBUTE 透传与 LAST_UPDATE_LOGIN 解释 + §11.3 列名修正。
12. §4 方案 B 局部变量清单。
13. §11.3 样本 C 给出最小化具体示例。
