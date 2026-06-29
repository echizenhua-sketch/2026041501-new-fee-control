## Context

`CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT` 已有一套从资金系统回写付款结果生成 AP 付款的逻辑：读取发票和付款计划，校验付款银行账户和 AP 期间，插入 `AP_CHECKS_ALL` 付款头，插入 `AP_INVOICE_PAYMENTS_ALL` 付款行，再更新 `AP_PAYMENT_SCHEDULES_ALL` 和 `AP_INVOICES_ALL`。本次需求不是资金系统回写，而是 HEC 反冲贷项发票与正数发票之间的 ERP 内部 0 金额付款关联，因此应在 `CUX_PROCESS_DOC_HEC_PCK` 内新增独立请求，复用必要的 AP 付款写表口径，避免改动资金系统接口包。

现有 `CUX_PROCESS_DOC_HEC_PCK` 已包含 EBS 并发入口、APPS 初始化、OU 上下文、日志和中间表状态回写模式。本次新增逻辑应沿用这些模式，并把处理结果写回 `CUX_REIMB_INVOICE_H` 新增字段。

## Goals / Non-Goals

**Goals:**
- 按公司编码和反冲发票号码处理单张反冲发票。
- 要求反冲发票来自 `CUX_REIMB_INVOICE_H`，类型为 `CREDIT`，且中间表处理状态为 `COMPLETE`。
- 通过 `CUX_REIMB_INVOICE_H.ATTRIBUTE3` 找到对应正数发票，并校验正负发票同 OU、同供应商、同币种、同账套；当前版本仅支持账套本位币，非本位币先阻断，避免缺汇率时写入错误本位币金额。
- 使用 `SYSDATE` 作为付款日期，并校验 AP 期间打开。
- 使用对应 OU 下 `<公司编码>虚拟银行-应付总账中转` 的有效银行账户和付款文档。
- 生成一张 `AP_CHECKS_ALL.AMOUNT = 0` 的付款头，并在同一 `CHECK_ID` 下生成两条 `AP_INVOICE_PAYMENTS_ALL` 付款行。
- 将处理状态和处理信息回写到 `CUX_REIMB_INVOICE_H` 新字段。

**Non-Goals:**
- 不修改 `CUX_AP_PAYMENT_TO_HFM_PKG`。
- 不创建或维护银行账户、付款文档、付款方法配置。
- 不处理非 `CREDIT` 发票。
- 不做无参数全量处理。
- 不改变 HEC 发票接收、AP 发票生成、发票验证的既有逻辑。

## Decisions

1. 新逻辑放在 `CUX_PROCESS_DOC_HEC_PCK`。
   - 原因：该包已经承载 HEC 单据生成和处理请求，新增入口属于 HEC 单据后处理，不应污染资金系统接口包。
   - 替代方案：修改 `CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT`。不采用，因为该包围绕资金系统回写接口和远端 `CP_PAYMENT_IN_INTERFACE`，本需求不依赖资金系统。

2. 请求只接受反冲发票号码。
   - 原因：`ATTRIBUTE3` 是从反冲发票指向正数发票，按反冲发票号处理能避免正向反查多行和误处理。
   - 替代方案：支持传正数发票号反查反冲发票。暂不采用，需求未要求，且容易扩大处理范围。

3. 状态字段写在 `CUX_REIMB_INVOICE_H`。
   - 原因：需求明确要求单独增加两个字段记录反冲操作状态和处理信息，且一张反冲发票对应一个处理结果。
   - 字段命名在实现阶段按项目字段风格确定，建议为 `REVERSE_PAYMENT_STATUS` 和 `REVERSE_PAYMENT_MSG`。

4. 付款头金额为 0，付款行按正负发票各自方向写入。
   - 原因：付款行必须能关联两张发票；付款头对外不产生实际支付金额。
   - 风险：AP 标准表对 0 金额付款和负数付款行的约束需要通过 UAT 编译/最小数据验证确认。

## Risks / Trade-offs

- 0 金额付款可能触发 AP 标准校验或后续会计限制 → 通过 UAT 最小样本验证 `AP_CHECKS_ALL`、`AP_INVOICE_PAYMENTS_ALL`、付款计划、发票付款状态是否一致。
- 虚拟银行账户命名不一致会导致请求失败 → 错误信息明确输出公司编码和期望银行账户名，不自动兜底其它账户。
- 正负发票金额不完全相反会导致 0 付款不平 → 实现时必须校验两张发票金额合计为 0 或付款行金额合计为 0，不满足则失败并回写信息。
- 新增表字段需要上线脚本 → 发布脚本必须幂等，先查字段是否存在，再增加字段和注释。
- 并发请求同时处理同一组正负发票可能重复占用待付余额 → 创建付款前锁定两张 AP 付款计划，锁失败时回写稍后重试信息。
