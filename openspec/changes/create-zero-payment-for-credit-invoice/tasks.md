## 1. Database Objects

- [x] 1.1 Add an idempotent SQLPlus release script for the two `CUX_REIMB_INVOICE_H` credit zero-payment result fields.
- [x] 1.2 Verify the required table columns and AP payment tables exist in UAT/PROD metadata before coding assumptions are finalized.

## 2. Package Implementation

- [x] 2.1 Add the public concurrent request procedure declaration to `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`.
- [x] 2.2 Implement credit invoice lookup, eligibility validation, AP period validation, virtual bank lookup, duplicate prevention, and result-field updates.
- [x] 2.3 Implement AP zero-payment creation for one payment header and two invoice payment lines using the existing package logging and EBS context patterns.

## 3. Verification

- [x] 3.1 Add or run a static check that confirms the new procedure, required validation branches, and result-field references exist.
- [x] 3.2 Compile in UAT after Git push and verify `ALL_OBJECTS` and `ALL_ERRORS`.
- [x] 3.3 Run one controlled UAT sample for a completed `CREDIT` HEC invoice and verify AP payment header, two payment lines, and status/message fields.

Verification note:
- 2026-06-29 UAT compile verification passed after commit `8532ed7`: `APPS.CUX_PROCESS_DOC_HEC_PCK` package and package body are `VALID`, `ALL_ERRORS` returned no rows, and static source markers for payment schedule lock, functional-currency block, virtual bank, status fields, and payment table writes passed.
- 2026-06-29 UAT read-only sample check for `LX-JT2512003` / `LX-JT2512003-1` found no matching `CUX_REIMB_INVOICE_H` rows, while AP already has an existing zero-amount payment (`CHECK_ID=3387603`, `CHECK_NUMBER=1018`) linking the positive and credit invoices. The sample is therefore not suitable for executing the new request again; keep 3.3 open until a fresh completed HEC `CREDIT` sample exists.
- 2026-06-29 UAT controlled sample `BG260600318-1` passed end-to-end: request returned `RETCODE=0`, created zero payment `CHECK_ID=3394807`, `CHECK_NUMBER=2226933`; AP payment lines are `6000` for `BG260600318` and `-6000` for `BG260600318-1`; both payment schedules now have `AMOUNT_REMAINING=0` and `PAYMENT_STATUS_FLAG='Y'`; HEC `CREDIT_ZERO_PAY_STATUS='SUCCESS'`.
