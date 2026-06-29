# Credit Invoice Zero Payment Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add one EBS request in `CUX_PROCESS_DOC_HEC_PCK` to create one AP zero-payment linking a HEC credit invoice and its positive invoice.

**Architecture:** Keep the change inside the existing HEC processing package and release SQL. Reuse the existing AP payment insert pattern from `CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT`; do not extract a shared abstraction or change the funds-system package.

**Tech Stack:** Oracle EBS R12 PL/SQL, SQLPlus release scripts, OpenSpec/Comet workflow, GitHub main branch, UAT compile verification.

## Metadata

---
change: create-zero-payment-for-credit-invoice
design-doc: docs/superpowers/specs/2026-06-29-credit-invoice-zero-payment-design.md
base-ref: 1ab663699c2337f0abe5bd4fe3dcd2b350a9ca30
---

## Global Constraints

- Use Chinese comments and logs consistent with `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`.
- Do not modify `pkg/CUX_AP_PAYMENT_TO_HFM_PKG.pck`.
- Do not run PROD DML/DDL; PROD is read-only sample verification only.
- Before compiling to UAT, commit and push source to GitHub.
- SQLPlus scripts must contain `_sqlplus` in the filename and end with `EXIT;`.
- Windows SQLPlus compile must set `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8`.
- Keep the diff minimal: one package, one release SQLPlus script, one static check script if needed.

## Files

- Modify: `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`
- Create: `sql/release/20260629_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql`
- Create or update: `compile/code/sql/<sequence>_release_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql`
- Optional create: `sql/dev_tmp/check_credit_zero_payment_static_20260629_sqlplus.sql`
- Update: `openspec/changes/create-zero-payment-for-credit-invoice/tasks.md`

## Task 1: Add idempotent table-field release script

**Files:**
- Create: `sql/release/20260629_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql`
- Create: `compile/code/sql/<next_sequence>_release_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql`

**Interfaces:**
- Produces columns on `CUX_REIMB_INVOICE_H`:
  - `CREDIT_ZERO_PAY_STATUS VARCHAR2(30)`
  - `CREDIT_ZERO_PAY_MSG VARCHAR2(1000)`

- [ ] **Step 1: Verify metadata**

Run a read-only query in UAT/available EBS MCP:

```sql
SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH
  FROM ALL_TAB_COLUMNS
 WHERE TABLE_NAME = 'CUX_REIMB_INVOICE_H'
   AND COLUMN_NAME IN ('CREDIT_ZERO_PAY_STATUS', 'CREDIT_ZERO_PAY_MSG');
```

Expected before release: zero rows or existing compatible rows.

- [ ] **Step 2: Create idempotent SQLPlus script**

Script shape:

```sql
SET SERVEROUTPUT ON

DECLARE
   L_CNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_CNT
     FROM ALL_TAB_COLUMNS
    WHERE TABLE_NAME = 'CUX_REIMB_INVOICE_H'
      AND COLUMN_NAME = 'CREDIT_ZERO_PAY_STATUS';

   IF L_CNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE CUX_REIMB_INVOICE_H ADD CREDIT_ZERO_PAY_STATUS VARCHAR2(30)';
      EXECUTE IMMEDIATE q'[COMMENT ON COLUMN CUX_REIMB_INVOICE_H.CREDIT_ZERO_PAY_STATUS IS '反冲发票0金额付款处理状态']';
   END IF;

   SELECT COUNT(1)
     INTO L_CNT
     FROM ALL_TAB_COLUMNS
    WHERE TABLE_NAME = 'CUX_REIMB_INVOICE_H'
      AND COLUMN_NAME = 'CREDIT_ZERO_PAY_MSG';

   IF L_CNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE CUX_REIMB_INVOICE_H ADD CREDIT_ZERO_PAY_MSG VARCHAR2(1000)';
      EXECUTE IMMEDIATE q'[COMMENT ON COLUMN CUX_REIMB_INVOICE_H.CREDIT_ZERO_PAY_MSG IS '反冲发票0金额付款处理信息']';
   END IF;
END;
/

EXIT;
```

- [ ] **Step 3: Copy the same release script into `compile/code/sql` with the next sequence**

Use the existing sequence naming in `compile/code/sql`; do not renumber old files.

- [ ] **Step 4: Mark OpenSpec task 1.1 complete after local static review**

Update only the matching checkbox in `openspec/changes/create-zero-payment-for-credit-invoice/tasks.md`.

## Task 2: Implement package entry and zero-payment logic

**Files:**
- Modify: `pkg/CUX_PROCESS_DOC_HEC_PCK.pck`

**Interfaces:**
- Public procedure:

```sql
PROCEDURE PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         OUT NOCOPY VARCHAR2,
                                      RETCODE        OUT NOCOPY VARCHAR2,
                                      P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                      P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL);
```

- Internal helper responsibilities may stay as local nested procedures/functions if that keeps the diff smaller.

- [ ] **Step 1: Sync GitHub source before editing**

Run:

```powershell
git fetch origin main
git checkout origin/main -- pkg/CUX_PROCESS_DOC_HEC_PCK.pck
```

If this would overwrite user changes in that file, stop and inspect the diff first.

- [ ] **Step 2: Add public procedure declaration and required method comment**

Add the declaration near existing request entries in the package spec.

- [ ] **Step 3: Add minimal private constants**

In package body, add constants only if not already present:

```sql
G_CREDIT_ZERO_PAY_MARK CONSTANT VARCHAR2(30) := 'CUX_HEC_CREDIT_ZERO_PAYMENT';
G_CREDIT_ZERO_PAY_OK   CONSTANT VARCHAR2(30) := 'SUCCESS';
G_CREDIT_ZERO_PAY_ERR  CONSTANT VARCHAR2(30) := 'ERROR';
```

- [ ] **Step 4: Implement status update helper**

Add a small helper that updates only `CREDIT_ZERO_PAY_STATUS`, `CREDIT_ZERO_PAY_MSG`, audit columns, and commits according to local package conventions. Do not change `INT_STATUS`.

- [ ] **Step 5: Implement request parameter normalization**

Normalize `P_COMPANY_CODE` and `P_INVOICE_NUM`; if invoice number is null after trimming, return `RETCODE='2'` and a clear `ERRBUF`.

- [ ] **Step 6: Implement validations**

Validate:
- HEC credit invoice exists for company/invoice.
- `INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'`.
- `INT_STATUS = G_STATUS_COMPLETE`.
- `ATTRIBUTE3` is not null.
- AP credit invoice and AP positive invoice exist.
- OU, vendor, vendor site, currency, and set of books match.
- Current AP payment schedule remaining amounts sum to zero.
- AP period for `SYSDATE` is open.
- Virtual bank account and payment document exist for `<company code>虚拟银行-应付总账中转`.
- No existing payment from this process links either invoice.

- [ ] **Step 7: Implement AP payment creation**

Use the existing `CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT` field pattern for:
- `AP_CHECKS_ALL`
- `AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY`
- two rows in `AP_INVOICE_PAYMENTS_ALL`
- `AP_PAYMENT_SCHEDULES_ALL`
- `AP_INVOICES_ALL`
- payment accounting event

Keep it direct in this package; do not add a new common payment package.

- [ ] **Step 8: Mark OpenSpec tasks 2.1, 2.2, 2.3 complete after package static check**

Only mark them after the procedure, validations, and AP write path exist.

## Task 3: Static and metadata verification

**Files:**
- Optional create: `sql/dev_tmp/check_credit_zero_payment_static_20260629_sqlplus.sql`
- Update: `openspec/changes/create-zero-payment-for-credit-invoice/tasks.md`

- [ ] **Step 1: Run static source checks locally**

Use `rg` to confirm:

```powershell
rg -n "PROCESS_CREDIT_ZERO_PAYMENT|CREDIT_ZERO_PAY_STATUS|CREDIT_ZERO_PAY_MSG|CUX_HEC_CREDIT_ZERO_PAYMENT|虚拟银行-应付总账中转|GL_PERIOD_STATUSES|AP_INVOICE_PAYMENTS_ALL" pkg/CUX_PROCESS_DOC_HEC_PCK.pck
```

Expected: each required marker appears.

- [ ] **Step 2: Run UAT metadata precheck**

Confirm required table columns and AP payment columns exist before compile or execute.

- [ ] **Step 3: Read PROD sample only**

For `LX-JT2512003` and `LX-JT2512003-1`, query PROD via DBLink only:
- HEC header rows.
- AP invoice rows.
- AP payment schedules.
- Existing AP payments.
- Virtual bank configuration for the company.

Do not execute PROD DML/DDL.

- [ ] **Step 4: Mark OpenSpec tasks 1.2 and 3.1 complete**

Only mark after evidence is captured.

## Task 4: Git push, UAT compile, and controlled verification

**Files:**
- Update: `openspec/changes/create-zero-payment-for-credit-invoice/tasks.md`

- [ ] **Step 1: Commit and push source before UAT execution**

Run:

```powershell
git add pkg/CUX_PROCESS_DOC_HEC_PCK.pck sql/release/20260629_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql compile/code/sql/<sequence>_release_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql openspec/changes/create-zero-payment-for-credit-invoice docs/superpowers
git commit -m "feat: add credit invoice zero payment request" -m "Co-authored-by: OmX <omx@oh-my-codex.dev>"
git push origin HEAD
```

- [ ] **Step 2: Execute release script in UAT**

Use SQLPlus for the `_sqlplus` script.

- [ ] **Step 3: Compile package in UAT**

Set:

```powershell
$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
```

Then compile `pkg/CUX_PROCESS_DOC_HEC_PCK.pck` using the project Oracle tool or SQLPlus path that supports package files.

- [ ] **Step 4: Verify UAT object status**

Query:

```sql
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
  FROM ALL_OBJECTS
 WHERE OWNER = 'APPS'
   AND OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_PCK';

SELECT LINE, POSITION, TEXT
  FROM ALL_ERRORS
 WHERE OWNER = 'APPS'
   AND NAME = 'CUX_PROCESS_DOC_HEC_PCK'
 ORDER BY SEQUENCE;
```

Expected: package and body `VALID`, no errors.

- [ ] **Step 5: Controlled UAT verification**

If UAT has equivalent sample data, run the new request/procedure for the credit invoice and verify:
- one `AP_CHECKS_ALL` row with `AMOUNT=0`
- two `AP_INVOICE_PAYMENTS_ALL` rows for same `CHECK_ID`
- positive and credit invoice payment schedule remaining amounts are zero
- `CUX_REIMB_INVOICE_H.CREDIT_ZERO_PAY_STATUS='SUCCESS'`

If UAT lacks sample data, stop after compile and metadata verification, and report that live payment execution is blocked by missing UAT sample data.

- [ ] **Step 6: Mark OpenSpec tasks 3.2 and 3.3 complete or record blocker**

Use exact evidence from UAT compile and controlled verification.

## Self-Review

- Spec coverage: table fields, package entry, eligibility validation, AP period, virtual bank, duplicate prevention, status recording, compile, and sample verification are covered.
- Placeholder scan: no placeholder tasks remain; dynamic compile sequence is intentionally determined from `compile/code/sql` at execution time.
- Type consistency: public procedure uses EBS concurrent request `ERRBUF/RETCODE` pattern and string parameters to support SRS `CHR(0)` normalization.
