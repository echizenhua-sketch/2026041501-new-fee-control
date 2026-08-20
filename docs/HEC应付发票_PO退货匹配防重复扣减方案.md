# HEC 应付发票 PO 退货匹配防重复扣减方案

## 1. 背景

PROD 单据 `BG260702200` 出现 PO 接收匹配少 `230` 的问题。

关键业务对象：

| 项目 | 值 |
|------|----|
| 单据号 | `BG260702200` |
| AP 发票 ID | `2404490` |
| 采购单号 | `26051300239` |
| 物料编码 | `JWWG1202921001` |
| HEC 头接口 ID | `286622` |
| 问题负数行 | `SOURCE_LINE_ID=71139-54` / `INVOICE_LINE_ID=1376908` |
| 负数匹配数量 | `MATCH_QUANTITY=-230` |

现场数据表明：

1. HEC 同 PO+物料正数 `MATCH_QUANTITY` 合计为 `2385`。
2. HEC 同 PO+物料负数 `MATCH_QUANTITY` 合计为 `-230`。
3. HEC 净匹配意图为 `2155`。
4. 程序实际生成的 HEC 来源 AP 正向行合计为 `2155`，负向行为 `-230`，HEC 来源净数量为 `1925`。
5. 第 97 行 `HEADER MATCH`、`ATTRIBUTE11/12` 为空、数量 `+230`，实际是在抵回重复扣减。

## 2. 当前问题确认

`RT=26205611` 的接收链路如下：

| RT | 类型 | 日期 | 数量 | 父事务 |
|----|------|------|------|--------|
| `26205611` | `RECEIVE` | `2026-06-15` | `250` | `-1` |
| `26206537` | `ACCEPT` | `2026-06-15` | `250` | `26205611` |
| `26206618` | `DELIVER` | `2026-06-15` | `250` | `26206537` |
| `26215832` | `RETURN TO RECEIVING` | `2026-06-16` | `230` | `26206618` |
| `26215833` | `RETURN TO VENDOR` | `2026-06-16` | `230` | `26206537` |

EBS 标准可开票净数量已经体现退货影响：

```text
250 RECEIVE - 230 RETURN = 20
```

当前程序正向匹配调用标准数量口径后，只能匹配 `20`。随后 HEC 负数行 `MATCH_QUANTITY=-230` 又被当成独立冲减行处理，生成 `-230` AP 接口行。

因此，如果 HEC 负数行 `-230` 的业务含义就是 `RT=26205611` 对应退货，则当前逻辑形成重复扣减：

```text
250 接收已被标准净量压到 +20
HEC 又额外生成 -230
结果重复扣退货
```

## 3. 当前代码路径

涉及主文件：

```text
pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck
compile/code/package/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck
compile/code/sql/158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql
```

关键过程和位置：

| 过程 / 代码段 | 当前职责 | 问题点 |
|---------------|----------|--------|
| `T_RECEIPT_LINE_REC` | 保存 PO 接收候选事务 | 未保存 `TRANSACTION_TYPE` / `PARENT_TRANSACTION_ID`，无法区分 RECEIVE 和 RETURN |
| `GET_PO_RECEIPT_LINES` | 查询 PO 接收候选 | 当前只查 `RECEIVE` / `MATCH` |
| `PRECHECK_NEGATIVE_PO_MATCH` | 负数 PO 行处理前预检 | 当前按已开票 RECEIVE 可冲减量判断，不按退货事务判断 |
| `PROCESS_ONE_REIMB_INVOICE` 12.A | 逐行生成 AP 发票行接口 | 负数行当前按已开票 RECEIVE 冲减，可能错冲早期接收 |
| `AP_INVOICE_LINES_INTERFACE` INSERT | 写 AP 接口行 | 可复用，但负数退货模式下 `RCV_TRANSACTION_ID` 应写退货 RT |

当前负数路径简化如下：

```text
MATCH_QUANTITY < 0
  -> GET_PO_RECEIPT_LINES 查询 RECEIVE/MATCH
  -> GET_RCV_INVOICE_QTY 取得已开票量
  -> 按 BILLED + SESSION_POS_QTY 算可冲减量
  -> 生成负数 AP 接口行，RCV_TRANSACTION_ID 指向 RECEIVE RT
```

该逻辑适合“冲减历史已开票接收”的场景，不适合“HEC 负数代表 EBS 已存在退货事务”的场景。

## 4. 新业务口径

确认后的目标口径：

| HEC 行方向 | 应匹配事务 | 数量口径 |
|------------|------------|----------|
| `MATCH_QUANTITY > 0` | `RECEIVE` / `MATCH` | 正向接收数量 |
| `MATCH_QUANTITY < 0` | 优先 `RETURN TO RECEIVING` | 退货数量，写负 AP 行 |
| 无退货事务可匹配 | fallback 原冲减逻辑 | 冲减历史已开票 RECEIVE |

不直接使用 `RETURN TO VENDOR` 作为 AP 负行匹配对象。

原因：

1. 本单同一退货链路同时存在 `RETURN TO RECEIVING=230` 和 `RETURN TO VENDOR=230`，两个都算会重复。
2. PROD 历史 AP 负数匹配样本中存在 `RETURN TO RECEIVING` 负行，没有发现 `RETURN TO VENDOR` 负行。
3. AP 标准匹配口径更接近 `RETURN TO RECEIVING`。

## 5. 最小修改方案

### 5.1 扩展接收候选记录结构

在 `T_RECEIPT_LINE_REC` 增加字段：

```sql
TRANSACTION_TYPE      VARCHAR2(30),
PARENT_TRANSACTION_ID NUMBER,
TRANSACTION_DATE      DATE,
QUANTITY              NUMBER
```

用途：

1. 正数处理时继续识别 `RECEIVE` / `MATCH`。
2. 负数退货模式下识别 `RETURN TO RECEIVING`。
3. 日志和错误消息能打印退货事务链路。

### 5.2 新增退货候选查询过程

新增私有过程：

```sql
GET_PO_RETURN_LINES
```

查询条件参考 `GET_PO_RECEIPT_LINES`，但事务类型固定为：

```sql
RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING'
```

过滤维度保持一致：

1. PO 号。
2. 物料编码。
3. 供应商。
4. 供应商地点。
5. OU。
6. 币种。
7. 日期范围。
8. `RECEIPT_SOURCE_CODE='VENDOR'`。
9. `PH.TYPE_LOOKUP_CODE='STANDARD'`。

排序建议：

```sql
ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID, RT.ROWID
```

### 5.3 负数预检优先走退货事务

修改 `PRECHECK_NEGATIVE_PO_MATCH`：

1. 对每个 `PO_NUMBER + ITEM_CODE` 负数组，先查 `GET_PO_RETURN_LINES`。
2. 如果退货候选存在：
   - 只按退货候选数量校验 `ABS(NEG_DECLARED)`。
   - 退货数量足够则预检通过。
   - 退货数量不足则报 `1045`，不 fallback 到旧冲减逻辑。
3. 如果退货候选不存在：
   - 保留现有逻辑，按历史已开票 RECEIVE 可冲减量预检。
4. AMOUNT 匹配基仍保持 `1046`。

这里“不足不 fallback”很关键。否则同一业务退货会部分按退货、部分按历史 RECEIVE 冲减，仍可能错冲。

### 5.4 实处理负数行优先生成退货 AP 行

修改 `PROCESS_ONE_REIMB_INVOICE` 中 PO 行处理逻辑。

当前负数处理：

```text
负数行遍历 RECEIVE/MATCH 候选
按已开票量生成负数行
```

目标逻辑：

```text
负数行：
  1. 查询 RETURN TO RECEIVING 候选
  2. 若存在候选：
       按退货事务数量截断生成负数 AP 接口行
       RCV_TRANSACTION_ID = RETURN TO RECEIVING 的 RT
       不调用 GET_RCV_INVOICE_QTY 的已开票冲减口径
  3. 若不存在候选：
       走现有旧逻辑，冲减已开票 RECEIVE
```

退货模式下数量计算：

```sql
L_RETURN_AVAILABLE_QTY := RT.QUANTITY - CUX 已占用退货数量;
L_MATCH_QTY_OUT        := -1 * LEAST(L_RETURN_AVAILABLE_QTY, ABS(L_REMAIN_MATCH_QTY));
```

金额计算复用现有口径：

```sql
L_AMOUNT_OUT := ROUND(L_MATCH_QTY_OUT * UNIT_PRICE, L_CCY_PRECISION);
```

接口写入仍使用现有 `AP_INVOICE_LINES_INTERFACE` 列清单，关键差异是：

```text
RCV_TRANSACTION_ID = RETURN TO RECEIVING RT
QUANTITY_INVOICED  = 负数
AMOUNT             = 负数
```

### 5.5 正数处理的边界

正数逻辑原则上保持原标准净可开票口径，不在第一版里强行改为毛额接收。

原因：

1. 改毛额接收会影响所有正数 PO 匹配，风险大。
2. 只要负数行改为绑定退货事务，并且预检按退货事务处理，正负不会再错冲历史 RECEIVE。
3. 本单人工第 97 行的根因是负数错冲早期 RECEIVE；先修负数绑定退货，可以最小化改动。

注意：如果 UAT 发现 AP 标准导入负数退货行后，正数净量仍导致业务期望不一致，再追加“同组毛额模式”。本方案第一版不直接扩大到毛额模式。

## 6. 数据表和预占表影响

当前预占表：

```text
APPS.CUX_HEC_PO_RCV_MATCH_QTY
```

不建议第一版改表结构。

退货模式下继续写入：

| 字段 | 退货模式值 |
|------|------------|
| `RCV_TRANSACTION_ID` | `RETURN TO RECEIVING` RT |
| `ERP_AVAILABLE_QTY` | 负数退货可用量 |
| `RESERVED_QTY` | 负数匹配量 |
| `RESERVED_AMOUNT` | 负数金额 |
| `STATUS` | `NEW` -> `COMPLETED` / `ERROR` |

这样可以复用现有预占、完成、失败释放流程。

## 7. 风险点

| 风险 | 说明 | 控制方式 |
|------|------|----------|
| AP 接口是否接受退货 RT | PROD 历史有 `RETURN TO RECEIVING` 负行，但需要 UAT 验证接口导入路径 | 必须做 UAT E2E |
| 退货数量重复计算 | `RETURN TO RECEIVING` 和 `RETURN TO VENDOR` 同链路都存在 | 只取 `RETURN TO RECEIVING` |
| 旧冲减场景受影响 | 有些负数可能没有 EBS 退货事务，只是冲减历史开票 | 无退货候选时 fallback 旧逻辑 |
| 部分退货不足 | 有退货候选但数量小于负数输入 | 报 `1045`，不 fallback |
| AMOUNT 匹配基 | 退货模式暂不支持 AMOUNT | 保持 `1046` |

## 8. UAT 验证场景

### 8.1 本问题复刻

构造同 PO+物料：

```text
RECEIVE 250
RETURN TO RECEIVING 230
HEC 正数 MATCH_QUANTITY=250
HEC 负数 MATCH_QUANTITY=-230
```

期望：

| AP 行 | RT 类型 | 数量 |
|-------|---------|------|
| 正数行 | `RECEIVE` | `+250` 或按标准净量生成正向可接受值 |
| 负数行 | `RETURN TO RECEIVING` | `-230` |
| 净数 | 合计 | `20` |

重点断言：

1. 负数行 `RCV_TRANSACTION_ID` 必须是 `RETURN TO RECEIVING` RT。
2. 负数行不能再冲更早的 `RECEIVE` RT。
3. 不再需要 AP 标准额外 `HEADER MATCH +230` 抵回错冲。

### 8.2 无退货事务的旧负数冲减

构造：

```text
MATCH_QUANTITY=-100
无 RETURN TO RECEIVING 候选
历史 RECEIVE 已开票数量足够
```

期望：

1. 走旧逻辑。
2. 生成负数行冲减已开票 RECEIVE。
3. 不影响已有负数冲减能力。

### 8.3 退货事务数量不足

构造：

```text
RETURN TO RECEIVING=50
MATCH_QUANTITY=-100
```

期望：

1. 预检失败。
2. 错误码 `1045`。
3. 错误消息明确：退货事务数量不足。
4. 不 fallback 到旧 RECEIVE 冲减。

### 8.4 AMOUNT 匹配基

构造 AMOUNT 匹配基负数。

期望：

1. 保持 `1046`。
2. 不生成 AP 接口行。

## 9. 推荐实施顺序

1. 只修改 `pkg/CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck`。
2. 增加 UAT SQLPlus 验证脚本。
3. 本地静态检查和 SQL 语法检查。
4. 按项目 Git gate：提交、推送 GitHub。
5. 编译 UAT。
6. 查 `ALL_OBJECTS` / `ALL_ERRORS`。
7. 用 UAT 造数或已有样本跑 E2E。
8. 同步 `compile/code/package` 和 `compile/code/sql/158_pkg_...`。
9. 再次提交推送。

## 10. 待确认点

实施前仍需确认：

1. 有 `RETURN TO RECEIVING` 候选但数量不足时，是否确认直接报错，不 fallback 旧逻辑。
2. 第一版是否接受“正数路径保持标准净可开票口径，只修负数绑定退货 RT”。
3. 是否需要对错误消息增加退货 RT 明细，便于业务直接定位。

本方案建议：

```text
确认 1：是
确认 2：是
确认 3：是
```

如果 UAT 证明正数净量与退货负行仍不能满足 AP 导入或业务口径，再进入第二版“同组毛额接收 + 退货负行”模式。
