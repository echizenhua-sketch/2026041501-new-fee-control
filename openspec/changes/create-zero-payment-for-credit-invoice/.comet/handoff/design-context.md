# Comet Design Handoff

- Change: create-zero-payment-for-credit-invoice
- Phase: design
- Mode: compact
- Context hash: 52f8883e02889630e1862a8f19a2a0255e8ad11447f81e3560ee68b25c01e88f

Generated-by: comet-handoff.sh

OpenSpec remains the canonical capability spec. This handoff is a deterministic, source-traceable context pack, not an agent-authored summary.

## openspec/changes/create-zero-payment-for-credit-invoice/proposal.md

- Source: openspec/changes/create-zero-payment-for-credit-invoice/proposal.md
- Lines: 1-27
- SHA256: 400849b811182b789731a2685263eeba3259412fbcf3c1fc563dbfbe130ecd32

```md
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
```

## openspec/changes/create-zero-payment-for-credit-invoice/design.md

- Source: openspec/changes/create-zero-payment-for-credit-invoice/design.md
- Lines: 1-48
- SHA256: 220698cb8c3d1487f6a1fea83a70732b887c1c0e0b9901d8a4f4843e0d172a23

```md
## Context

`CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT` 已有一套从资金系统回写付款结果生成 AP 付款的逻辑：读取发票和付款计划，校验付款银行账户和 AP 期间，插入 `AP_CHECKS_ALL` 付款头，插入 `AP_INVOICE_PAYMENTS_ALL` 付款行，再更新 `AP_PAYMENT_SCHEDULES_ALL` 和 `AP_INVOICES_ALL`。本次需求不是资金系统回写，而是 HEC 反冲贷项发票与正数发票之间的 ERP 内部 0 金额付款关联，因此应在 `CUX_PROCESS_DOC_HEC_PCK` 内新增独立请求，复用必要的 AP 付款写表口径，避免改动资金系统接口包。

现有 `CUX_PROCESS_DOC_HEC_PCK` 已包含 EBS 并发入口、APPS 初始化、OU 上下文、日志和中间表状态回写模式。本次新增逻辑应沿用这些模式，并把处理结果写回 `CUX_REIMB_INVOICE_H` 新增字段。

## Goals / Non-Goals

**Goals:**
- 按公司编码和反冲发票号码处理单张反冲发票。
- 要求反冲发票来自 `CUX_REIMB_INVOICE_H`，类型为 `CREDIT`，且中间表处理状态为 `COMPLETE`。
- 通过 `CUX_REIMB_INVOICE_H.ATTRIBUTE3` 找到对应正数发票，并校验正负发票同 OU、同供应商、同币种、同账套。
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
```

## openspec/changes/create-zero-payment-for-credit-invoice/tasks.md

- Source: openspec/changes/create-zero-payment-for-credit-invoice/tasks.md
- Lines: 1-16
- SHA256: 3dba9391885231a7a12a8fd2a99eb784bce0dde0c40dec59603ce06d8e711adc

```md
## 1. Database Objects

- [ ] 1.1 Add an idempotent SQLPlus release script for the two `CUX_REIMB_INVOICE_H` credit zero-payment result fields.
- [ ] 1.2 Verify the required table columns and AP payment tables exist in UAT/PROD metadata before coding assumptions are finalized.

## 2. Package Implementation

- [ ] 2.1 Add the public concurrent request procedure declaration to `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`.
- [ ] 2.2 Implement credit invoice lookup, eligibility validation, AP period validation, virtual bank lookup, duplicate prevention, and result-field updates.
- [ ] 2.3 Implement AP zero-payment creation for one payment header and two invoice payment lines using the existing package logging and EBS context patterns.

## 3. Verification

- [ ] 3.1 Add or run a static check that confirms the new procedure, required validation branches, and result-field references exist.
- [ ] 3.2 Compile in UAT after Git push and verify `ALL_OBJECTS` and `ALL_ERRORS`.
- [ ] 3.3 Run one controlled UAT sample for a completed `CREDIT` HEC invoice and verify AP payment header, two payment lines, and status/message fields.
```

## openspec/changes/create-zero-payment-for-credit-invoice/specs/credit-invoice-zero-payment/spec.md

- Source: openspec/changes/create-zero-payment-for-credit-invoice/specs/credit-invoice-zero-payment/spec.md
- Lines: 1-71
- SHA256: dbc028636c7e7eeec736a884273dc73da417c66b70d1456b301ad309699a43f7

```md
## ADDED Requirements

### Requirement: Process credit invoice zero payment by request
The system SHALL provide an EBS concurrent request entry that accepts company code and credit invoice number, and SHALL process only the matching HEC credit invoice record.

#### Scenario: Successful request creates zero payment
- **WHEN** the request receives a company code and a credit invoice number for a completed HEC credit invoice
- **THEN** the system creates one AP payment with payment amount 0 and links both the credit invoice and its referenced positive invoice to that payment

#### Scenario: Request rejects empty invoice number
- **WHEN** the request receives no invoice number
- **THEN** the system fails the request without performing full-table processing

### Requirement: Validate eligible HEC credit invoice
The system SHALL process only `CUX_REIMB_INVOICE_H` records whose invoice type is `CREDIT`, whose processing status is `COMPLETE`, and whose `ATTRIBUTE3` references the corresponding positive invoice number.

#### Scenario: Non-credit invoice is rejected
- **WHEN** the invoice type is not `CREDIT`
- **THEN** the system does not create AP payment data and records a failure message for the invoice

#### Scenario: Incomplete HEC invoice is rejected
- **WHEN** the HEC invoice processing status is not `COMPLETE`
- **THEN** the system does not create AP payment data and records a failure message for the invoice

#### Scenario: Missing referenced positive invoice is rejected
- **WHEN** `ATTRIBUTE3` is null or the referenced positive invoice cannot be found
- **THEN** the system does not create AP payment data and records a failure message for the credit invoice

### Requirement: Validate matching AP invoice attributes
The system SHALL require the credit invoice and referenced positive invoice to have the same OU, supplier, currency, and ledger before creating the zero payment.

#### Scenario: Matching invoices pass validation
- **WHEN** the credit invoice and positive invoice have the same OU, supplier, currency, and ledger
- **THEN** the system continues to AP period and bank account validation

#### Scenario: Mismatched invoices are rejected
- **WHEN** any of OU, supplier, currency, or ledger differs between the credit invoice and positive invoice
- **THEN** the system does not create AP payment data and records the mismatch reason

### Requirement: Use virtual bank account and open AP period
The system SHALL use `SYSDATE` as the payment date, SHALL verify the AP period for that date is open, and SHALL use the OU virtual bank account named `<company code>虚拟银行-应付总账中转`.

#### Scenario: Open AP period and virtual bank are available
- **WHEN** the AP period for `SYSDATE` is open and the OU has an active matching virtual bank account and payment document
- **THEN** the system creates the zero payment using that bank account

#### Scenario: Closed AP period is rejected
- **WHEN** the AP period for `SYSDATE` is not open
- **THEN** the system does not create AP payment data and records a period validation failure

#### Scenario: Missing virtual bank is rejected
- **WHEN** no active virtual bank account or payment document is found for the OU
- **THEN** the system does not create AP payment data and records the expected bank account name

### Requirement: Record credit payment processing result
The system SHALL add two fields to `CUX_REIMB_INVOICE_H` to store credit zero-payment processing status and message, SHALL update those fields after each processing attempt, and SHALL NOT overwrite the original HEC invoice receiving `INT_STATUS` for this credit-payment result.

#### Scenario: Successful processing status is recorded
- **WHEN** the zero payment is created successfully
- **THEN** the credit invoice record stores a success status and message with the created payment reference

#### Scenario: Failed processing status is recorded
- **WHEN** validation or payment creation fails
- **THEN** the credit invoice record stores a failure status and failure reason

### Requirement: Prevent duplicate zero payment creation
The system SHALL not create a duplicate zero payment when either the credit invoice or referenced positive invoice has already been linked to an AP payment for this credit-payment process, and SHALL identify this process by an AP payment marker plus invoice payment linkage rather than only by the HEC result status fields.

#### Scenario: Existing payment link is rejected
- **WHEN** either invoice already has an AP invoice payment created by this process
- **THEN** the system does not create another zero payment and records a duplicate prevention message
```

