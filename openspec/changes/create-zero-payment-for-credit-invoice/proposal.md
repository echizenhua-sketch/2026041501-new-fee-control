## Why

HEC 传入的反冲贷项发票当前已经可以生成 AP 发票，但缺少一个独立请求把反冲发票和对应正数发票在 AP 侧做 0 金额付款关联。财务需要通过一张付款头同时关联正负两张发票，使两张发票的付款状态和后续账务链路可闭环，同时避免对资金系统产生实际支付金额。

## What Changes

- 新增一个处理反冲发票 0 金额付款的并发请求入口，参数为公司编码和反冲发票号码。
- 仅处理 `CUX_REIMB_INVOICE_H.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'` 且中间表状态已完成的反冲发票。
- 使用 `CUX_REIMB_INVOICE_H.ATTRIBUTE3` 定位对应正数发票，并要求正负发票同 OU、同供应商、同币种、同账套。
- 使用 `SYSDATE` 作为付款日期，并校验对应 AP 会计期间已打开。
- 在 `CUX_REIMB_INVOICE_H` 增加两个字段，记录反冲 0 金额付款处理状态和处理信息。
- 生成一张付款金额为 0 的 AP 付款，付款行关联反冲发票和对应正数发票。
- 使用对应 OU 下的虚拟银行账户，银行账户名称规则为 `<公司编码>虚拟银行-应付总账中转`。

## Capabilities

### New Capabilities
- `credit-invoice-zero-payment`: 处理 HEC 反冲贷项发票与对应正数发票的 AP 0 金额付款关联。

### Modified Capabilities

## Impact

- `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`：新增并发请求入口和内部处理逻辑。
- `compile/code/sql` 或 `sql/release`：新增 `CUX_REIMB_INVOICE_H` 反冲付款状态字段的发布脚本。
- `CUX_REIMB_INVOICE_H`：新增两个字段用于记录反冲付款处理状态和处理信息。
- AP 标准表：成功时写入 `AP_CHECKS_ALL`、`AP_INVOICE_PAYMENTS_ALL`，并更新相关付款计划和发票付款状态。
