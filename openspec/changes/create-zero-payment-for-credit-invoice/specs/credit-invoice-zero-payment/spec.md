## ADDED Requirements

### Requirement: Process credit invoice zero payment by request
The system SHALL provide an EBS concurrent request entry that accepts optional company code and optional credit invoice number. When a credit invoice number is provided, the system SHALL process only the matching HEC credit invoice record. When no credit invoice number is provided, the system SHALL batch process all completed HEC credit invoice records whose credit zero-payment status is not success, optionally limited by company code.

#### Scenario: Successful request creates zero payment
- **WHEN** the request receives a company code and a credit invoice number for a completed HEC credit invoice
- **THEN** the system creates one AP payment with payment amount 0 and links both the credit invoice and its referenced positive invoice to that payment

#### Scenario: Empty invoice number triggers batch processing
- **WHEN** the request receives no invoice number
- **THEN** the system scans completed HEC credit invoices whose credit zero-payment status is not success and processes each eligible invoice independently

#### Scenario: Batch processing continues after one invoice fails
- **WHEN** one invoice in the batch fails validation or payment creation
- **THEN** the system records the failure on that invoice and continues processing the remaining batch candidates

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
The system SHALL require the credit invoice and referenced positive invoice to have the same OU, supplier, currency, and ledger before creating the zero payment, and SHALL reject non-functional-currency invoices until exchange-rate handling is explicitly implemented.

#### Scenario: Matching invoices pass validation
- **WHEN** the credit invoice and positive invoice have the same OU, supplier, currency, and ledger
- **THEN** the system continues to AP period and bank account validation

#### Scenario: Mismatched invoices are rejected
- **WHEN** any of OU, supplier, currency, or ledger differs between the credit invoice and positive invoice
- **THEN** the system does not create AP payment data and records the mismatch reason

#### Scenario: Non-functional-currency invoices are rejected
- **WHEN** the matched credit invoice and positive invoice currency differs from the ledger functional currency
- **THEN** the system does not create AP payment data and records that non-functional-currency zero payment is not supported

### Requirement: Use virtual bank account and open AP period
The system SHALL use the HEC credit invoice `GL_DATE` as the payment date, SHALL verify the AP period for that date is open, and SHALL use the OU virtual bank account named `<company code>虚拟银行-应付总账中转`.

#### Scenario: Open AP period and virtual bank are available
- **WHEN** the AP period for the HEC credit invoice `GL_DATE` is open and the OU has an active matching virtual bank account and payment document
- **THEN** the system creates the zero payment using that bank account

#### Scenario: Closed AP period is rejected
- **WHEN** the AP period for the HEC credit invoice `GL_DATE` is not open
- **THEN** the system does not create AP payment data and records a period validation failure

#### Scenario: Missing GL date is rejected
- **WHEN** the HEC credit invoice `GL_DATE` is null
- **THEN** the system does not create AP payment data and records that the payment date cannot be determined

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
The system SHALL not create a duplicate zero payment when either the credit invoice or referenced positive invoice has already been linked to an AP payment for this credit-payment process, and SHALL identify this process by an AP payment marker plus invoice payment linkage rather than only by the HEC result status fields. The system SHALL lock the AP payment schedules for the matched invoice pair before creating payment data.

#### Scenario: Existing payment link is rejected
- **WHEN** either invoice already has an AP invoice payment created by this process
- **THEN** the system does not create another zero payment and records a duplicate prevention message

#### Scenario: Concurrent processing is rejected
- **WHEN** another session is already locking either AP payment schedule for the matched invoice pair
- **THEN** the system does not create AP payment data and records a retry message
