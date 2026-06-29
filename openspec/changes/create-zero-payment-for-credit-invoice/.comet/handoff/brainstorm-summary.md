# Brainstorm Summary

- Change: create-zero-payment-for-credit-invoice
- Date: 2026-06-29
- Status: 待用户确认设计方案

## 已确认的需求事实

- 新增能力放在 `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`，不修改 `CUX_AP_PAYMENT_TO_HFM_PKG`。
- 请求参数为公司编码和反冲发票号码，发票号码传 `CUX_REIMB_INVOICE_H.INVOICE_NUM` 中的反冲发票号。
- 只处理 `CUX_REIMB_INVOICE_H.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'` 且中间表状态为 `COMPLETE` 的反冲发票。
- `CUX_REIMB_INVOICE_H.ATTRIBUTE3` 是对应正数发票号码。
- 正数发票与反冲发票必须同 OU、同供应商、同币种、同账套。
- 付款日期先用 `SYSDATE`，必须校验 AP 期间打开。
- `CUX_REIMB_INVOICE_H` 单独增加两个字段，记录反冲 0 金额付款处理状态和处理信息。
- 虚拟银行账户名称规则为 `<公司编码>虚拟银行-应付总账中转`，例如 `100虚拟银行-应付总账中转`。
- 目标 AP 结果是一张 `AP_CHECKS_ALL.AMOUNT = 0` 付款头，同一 `CHECK_ID` 下两条 `AP_INVOICE_PAYMENTS_ALL` 付款行，分别关联正数发票和反冲发票。
- 禁止空发票号码触发全量处理，必须具备重复创建防护。

## 候选方案

### 方案 A：独立请求 + 包内独立零付款创建逻辑（推荐）

- 在 `CUX_PROCESS_DOC_HEC_PCK` 新增公开并发入口，例如 `PROCESS_CREDIT_ZERO_PAYMENT`。
- 入口只处理单张反冲发票，先做参数规范化、行级锁或状态防并发，再执行校验和付款创建。
- 付款创建逻辑参考 `CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT` 的字段口径：付款头、付款历史、两条付款行、付款计划余额、发票已付金额、付款会计事件。
- 状态回写只写新增的反冲付款状态/信息字段，不改原发票接收 `INT_STATUS`。

取舍：最贴合需求边界，避免污染资金系统接口；代码会有一段 AP 付款插表逻辑，但上下文清晰、风险可控。

### 方案 B：抽出通用 AP 付款内部过程供多个包复用

- 把付款创建抽象成可复用过程，`CUX_AP_PAYMENT_TO_HFM_PKG` 和新逻辑共用。
- 复用度高，但需要改动已有资金付款链路。

取舍：理论上减少重复，但会扩大影响面；当前需求是上线前新增能力，不建议触碰既有资金系统回写逻辑。

### 方案 C：改造 `CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT` 增加 HEC 反冲分支

- 在资金付款包里增加 0 金额反冲发票模式。

取舍：可复用原完整付款逻辑，但会把 ERP 内部反冲处理混进资金回写包，并引入远端资金接口上下文依赖；不建议采用。

## 推荐技术方案

采用方案 A。

核心流程：

1. 并发入口规范化参数，去掉 `CHR(0)`，要求公司编码和反冲发票号都有效；反冲发票号为空直接 `RETCODE=2` 返回，不查全表。
2. 根据公司编码映射 `HR_OPERATING_UNITS.SHORT_CODE` 到 EBS `ORG_ID`，初始化 AP 职责上下文。
3. 锁定单张 `CUX_REIMB_INVOICE_H` 反冲发票记录，要求 `SOURCE=G_DOC_SOURCE`、`INVOICE_TYPE_LOOKUP_CODE='CREDIT'`、`INT_STATUS=COMPLETE`、`ATTRIBUTE3` 不为空。
4. 通过反冲发票号和 `ATTRIBUTE3` 找 AP 正负发票，校验同 OU、同供应商、同供应商地点、同币种、同账套；金额口径要求正负发票可组成 0 付款，默认校验 `INVOICE_AMOUNT` 合计为 0。
5. 校验两张发票均未被本功能创建过零付款。建议使用 `AP_CHECKS_ALL.ATTRIBUTE_CATEGORY='CUX_HEC_CREDIT_ZERO_PAYMENT'`，并在 `ATTRIBUTE1/ATTRIBUTE2/ATTRIBUTE3` 记录反冲发票号、正数发票号、`INVOICE_INTERFACE_ID` 或请求号，重复判断通过 `AP_INVOICE_PAYMENTS_ALL -> AP_CHECKS_ALL` 联查。
6. 按 `<公司编码>虚拟银行-应付总账中转` 查 `CE_BANK_ACCOUNTS`、`CE_BANK_ACCT_USES_ALL`、`CE_PAYMENT_DOCUMENTS`，限定当前 OU、账户未失效、付款文档有效；不做模糊兜底。
7. 使用 `SYSDATE` 作为付款日期，按账套校验 `GL_PERIOD_STATUSES` 中 AP 应用期间打开。
8. 创建一张 `AP_CHECKS_ALL` 付款头，`AMOUNT=0`，状态参考既有 `CREATE_PAYMENT` 使用 `NEGOTIABLE`，付款类型参考既有口径。
9. 写 `AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY`。
10. 写两条 `AP_INVOICE_PAYMENTS_ALL`：正数发票金额为正数剩余应付金额，反冲发票金额为负数剩余金额，合计为 0；两行使用同一 `CHECK_ID`。
11. 更新两张发票对应 `AP_PAYMENT_SCHEDULES_ALL` 的 `AMOUNT_REMAINING`、`PAYMENT_STATUS_FLAG`，并更新 `AP_INVOICES_ALL.AMOUNT_PAID`、`PAYMENT_STATUS_FLAG`。
12. 调用既有同包或移植的 `AP_ACCOUNTING(L_CHECK_ID)` 口径创建付款会计事件。
13. 成功回写 `CUX_REIMB_INVOICE_H` 新字段为 `SUCCESS` 和付款 `CHECK_ID/CHECK_NUMBER`；失败回写 `ERROR` 和明确错误信息。

## 关键取舍与风险

- 状态字段只记录本功能处理结果，不复用 `INT_STATUS`，避免把已 `COMPLETE` 的发票接收状态改回错误。
- 重复防护使用 AP 付款头标记 + 付款行联查，比只看中间表状态更稳；如果状态字段被人工清空，也不会重复付款。
- 付款行金额建议取 AP 当前剩余金额或发票金额需要在构建前用 UAT 样本确认。设计默认先以当前未支付余额为准，并要求两张发票待付余额合计为 0。
- 0 金额付款、负数付款行、AP 会计事件在 EBS 标准表中可能有隐藏约束，必须 UAT 样本验证。
- 当前 DEV/UAT MCP 只读元数据查询报 `ORA-12514`，所以构建前必须恢复连接后再确认表列、虚拟银行配置、期间状态和 AP 表字段。

## 测试策略

- 静态检查：确认包规范和包体新增过程、状态字段引用、重复防护标记、空发票号拦截、期间校验、虚拟银行名称规则存在。
- 元数据预检：查询 `CUX_REIMB_INVOICE_H`、`AP_INVOICES_ALL`、`AP_CHECKS_ALL`、`AP_INVOICE_PAYMENTS_ALL`、`CE_BANK_ACCOUNTS`、`CE_BANK_ACCT_USES_ALL`、`CE_PAYMENT_DOCUMENTS`、`GL_PERIOD_STATUSES` 必要列。
- UAT 编译：源码先提交推送 GitHub，再编译 UAT，查 `ALL_OBJECTS` 和 `ALL_ERRORS`。
- UAT 样本验证：选一张 `COMPLETE` 的 `CREDIT` 反冲发票，执行请求后验证一张 0 金额付款头、两条付款行、两张发票付款状态/余额、反冲状态字段。
- 负向验证：空发票号、非 CREDIT、未 COMPLETE、`ATTRIBUTE3` 为空、正负发票属性不一致、AP 期间关闭、虚拟银行缺失、重复执行。

## Spec Patch

候选补丁：在 delta spec 中补充“重复防护应基于本功能创建的 AP 付款标记和付款行关联判断”，以及“状态字段不改变原 HEC 发票接收 `INT_STATUS`”。待用户确认设计后再回写。
