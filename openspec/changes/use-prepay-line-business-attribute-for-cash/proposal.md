## Why

预付款付款现金流事业部当前按预付款分配科目的 COA 事业部段取值，导致供应商预付款科目段为 0 时，现金流事业部也被带成 0。

## What Changes

- 调整 `CUX_AP_PAYMENT_CASH_PKG` 预付款现金流游标：预付款事业部来源改为标准发票行 `AP_INVOICE_LINES_ALL.ATTRIBUTE2`。
- 保留现有 `CUX_BUSINESS_CASH_RELATION` 映射逻辑，只替换预付款分支的业务事业部来源字段。
- 非预付款应付发票现金流逻辑不变。

## Capabilities

### New Capabilities

无。

### Modified Capabilities

无。此变更为现有现金流实现口径修正，不新增规格能力。

## Impact

- 影响文件：`pkg/CUX_AP_PAYMENT_CASH_PKG.pck`
- 影响范围：预付款发票付款现金流事业部取值
- 不涉及表结构、接口入参、依赖变更。
