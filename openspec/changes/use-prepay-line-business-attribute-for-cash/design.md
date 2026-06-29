## Implementation

预付款发票生成 AP 标准行时，`CUX_CHECKS_REQUEST_L.ATTRIBUTE2` 已写入 `AP_INVOICE_LINES_ALL.ATTRIBUTE2`。现金流处理直接使用标准行该字段作为 `BUSINESS_SUBJECT`，再沿用现有 `CUX_BUSINESS_CASH_RELATION` 映射现金流事业部。

非预付款分支保持原 `GCC.SEGMENT2` 逻辑。

## Verification

- 查询 UAT 样例 `BG260600317 / 2291471`，确认 `AP_INVOICE_LINES_ALL.ATTRIBUTE2=10062302`，`GCC.SEGMENT2=0`。
- 静态检查包内预付款分支不再用 `GCC.SEGMENT2 BUSINESS_SUBJECT`。
- 如需要编译到 UAT，按项目 Git 规则先提交推送，再执行编译和 `ALL_OBJECTS` / `ALL_ERRORS` 验证。
