## 1. Database Objects

- [x] 1.1 Add an idempotent SQLPlus release script for the two `CUX_REIMB_INVOICE_H` credit zero-payment result fields.
- [x] 1.2 Verify the required table columns and AP payment tables exist in UAT/PROD metadata before coding assumptions are finalized.

## 2. Package Implementation

- [x] 2.1 Add the public concurrent request procedure declaration to `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`.
- [x] 2.2 Implement credit invoice lookup, eligibility validation, AP period validation, virtual bank lookup, duplicate prevention, and result-field updates.
- [x] 2.3 Implement AP zero-payment creation for one payment header and two invoice payment lines using the existing package logging and EBS context patterns.

## 3. Verification

- [x] 3.1 Add or run a static check that confirms the new procedure, required validation branches, and result-field references exist.
- [ ] 3.2 Compile in UAT after Git push and verify `ALL_OBJECTS` and `ALL_ERRORS`.
- [ ] 3.3 Run one controlled UAT sample for a completed `CREDIT` HEC invoice and verify AP payment header, two payment lines, and status/message fields.
