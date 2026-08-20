# APS Payment Number Linkage Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add a system-owned `CUX_PAYMENT_SCHEDULES.APS_PAYMENT_NUM` column and use it as the preferred single-invoice CPS-to-APS link while retaining `APS.ATTRIBUTE2` compatibility.

**Architecture:** `APS_PAYMENT_NUM NUMBER(15,0)` is written only by EBS processing code. CREATE writes the generated APS number to exact CPS interface rows; invoice-specific UPDATE resolves current/original CPS linkage, falls back to legacy ATTR2 only when the new field is null, and self-heals the current row. `UPDATE_PAY_SCHEDULE2` remains outside the single-value contract because one CPS row may produce APS rows across multiple invoices.

**Tech Stack:** Oracle EBS R12, Oracle SQL/PLSQL, SQL*Plus release scripts, GitHub `origin/main`, Oracle MCP UAT verification.

## Global Constraints

- Preserve all existing amount, freeze, payment-status, HFM-gate, lock, and transaction behavior.
- `UPDATE_PAY_SCHEDULE2` must not write a misleading single `APS_PAYMENT_NUM`.
- Keep `APS.ATTRIBUTE2` writes and reads as the historical compatibility path.
- Write back only by exact `INTERFACE_ID`; assert the expected row count and roll back on mismatch.
- Do not expose `APS_PAYMENT_NUM` through the inbound JSON contract.
- Push the exact source to GitHub before executing DDL or compiling packages in UAT.
- All SQLPlus scripts must end with `EXIT;`; package source must not contain `EDITIONABLE`.

---

### Task 1: Add the database column and verification scripts

**Files:**
- Create: `sql/precheck/precheck_cux_payment_schedules_aps_payment_num_sqlplus.sql`
- Create: `sql/release/add_cux_payment_schedules_aps_payment_num_sqlplus.sql`
- Create: `sql/postcheck/postcheck_cux_payment_schedules_aps_payment_num_sqlplus.sql`
- Create: `sql/rollback/rollback_cux_payment_schedules_aps_payment_num.md`

**Interfaces:**
- Produces: nullable `EMSTOERP.CUX_PAYMENT_SCHEDULES.APS_PAYMENT_NUM NUMBER(15,0)`.
- Preserves: existing `ATTRIBUTE14` and inbound JSON behavior unchanged.

- [ ] Write a read-only precheck that validates the column is absent or has exactly `NUMBER(15,0)`, checks `N_HEC SOURCE_ID` duplicate groups, and reports existing row counts.
- [ ] Write an idempotent release block: add the column when absent; fail with `RAISE_APPLICATION_ERROR` when an incompatible definition exists; add the column comment.
- [ ] Write a postcheck that validates column metadata, orphan pointers, and `(INVOICE_ID, APS_PAYMENT_NUM)` consistency for rows with an invoice number.
- [ ] Document rollback as package rollback plus retained nullable column; prohibit automatic `DROP COLUMN` after business data exists.
- [ ] Run static checks for `_sqlplus.sql`, terminal `EXIT;`, uppercase DDL, and forbidden DML.

### Task 2: Implement exact writeback and resolver helpers

**Files:**
- Modify: `pkg/CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck`

**Interfaces:**
- Produces: private `WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID NUMBER, P_PAYMENT_NUM NUMBER, P_CONTEXT VARCHAR2)`.
- Produces: private `RESOLVE_APS_PAYMENT_NUM(...)` returning one validated APS payment number and resolution mode.

- [ ] Add package/body update history and full method comments required by project rules.
- [ ] Implement exact writeback by `INTERFACE_ID` and `SOURCE_CODE=G_DOC_SOURCE`; require `SQL%ROWCOUNT=1` and raise on mismatch.
- [ ] Implement resolution order: current CPS field; prior CREATE CPS via `PLANNED_PAYMENT_ID -> SOURCE_ID`; legacy `MATCH_APS_SOURCE_ID`/ATTR2.
- [ ] Require same invoice/vendor/organization context for prior-CPS lookup and fail on multiple matches or conflicting new/legacy links.
- [ ] Log resolution mode, current/prior interface ID, invoice ID, payment number, and row count.
- [ ] Run a static contract script proving the helpers exist, no `ATTRIBUTE14` link was introduced, and `UPDATE_PAY_SCHEDULE2` has no writeback call.

### Task 3: Wire CREATE and invoice-specific UPDATE branches

**Files:**
- Modify: `pkg/CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck`

**Interfaces:**
- Consumes: helper contracts from Task 2.
- Produces: complete writeback coverage for CREATE, due-date update, ordinary split, and frozen-to-payment conversion.

- [ ] Add `APS_PAYMENT_NUM` to the relevant line cursor projections.
- [ ] After merged CREATE APS insert/backup, write the same payment number to every exact non-frozen interface row processed in the merge.
- [ ] After each frozen CREATE insert/backup, write its generated payment number to that exact CPS row.
- [ ] Resolve the source APS once per normal UPDATE line and reuse the resolved number for count/update/split predicates.
- [ ] After due-date-only update, self-heal the current CPS row with the resolved source number.
- [ ] After ordinary split target insert/backup, write the new target number to the current CPS row.
- [ ] After `INSERT_FROZEN_PAY_LINE`, write the new target number to the current CPS row.
- [ ] Leave `UPDATE_PAY_SCHEDULE2` unchanged except an explicit comment/log that no single mapping is maintained.
- [ ] Verify all writebacks occur before SUCCESS and inside the existing transaction.

### Task 4: Add payment-confirm dual read

**Files:**
- Modify: `pkg/CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck`

**Interfaces:**
- Consumes: `CPS.APS_PAYMENT_NUM` for new invoice-specific rows.
- Preserves: equal/dash-segment `APS.ATTRIBUTE2` fallback for historical rows.

- [ ] Change the CPS-to-APS predicate to prefer `APS.PAYMENT_NUM=CPS.APS_PAYMENT_NUM` in the same invoice context.
- [ ] Use ATTR2 equal/dash fallback only when `CPS.APS_PAYMENT_NUM IS NULL`.
- [ ] Preserve existing de-duplication, CREDIT exclusion, payment status, amount comparison, and HTTP response behavior.
- [ ] Add static assertions showing both new and fallback predicates are present and existing guards remain.

### Task 5: Update design documentation and release bundle

**Files:**
- Modify: `docs/HEC付款计划_CPS.ATTRIBUTE14回写APS.PAYMENT_NUM_双读与拆分维护落地方案.md`
- Modify: `compile/objectslist.cfg`
- Modify: `compile/code/package/CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck`
- Modify: `compile/code/package/CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck`
- Modify: `compile/code/sql/156_pkg_CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck.sql`
- Modify: `compile/code/sql/152_pkg_CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck.sql`
- Create: ordered `compile/code/sql` copy of the add-column release script.

**Interfaces:**
- Produces: a release bundle whose package copies match `pkg/` byte-for-byte where applicable.

- [ ] Rewrite the design from ATTRIBUTE14 to `APS_PAYMENT_NUM`, including the confirmed UPDATE2 exclusion.
- [ ] Document current-row/prior-row/fallback resolution and fail-closed conflict behavior.
- [ ] Copy package sources and DDL into compile paths without unrelated formatting changes.
- [ ] Register the table/package objects in `compile/objectslist.cfg` in execution order.
- [ ] Verify hashes of package source and compile copies.

### Task 6: Add UAT regression scripts

**Files:**
- Create: `sql/test/test_cux_payment_schedules_aps_payment_num_sqlplus.sql`

**Interfaces:**
- Verifies: schema, CREATE mappings, UPDATE inheritance/fallback, split target, frozen target, UPDATE2 NULL, conflict handling, rollback behavior, and payment-confirm dual read.

- [ ] Add read-only assertions for metadata and orphan links.
- [ ] Add controlled UAT cases for merged CREATE, frozen CREATE, due-date update, ordinary split, and frozen-to-payment conversion.
- [ ] Add negative cases for conflicting/missing links and forced writeback row-count mismatch.
- [ ] Verify `UPDATE_PAY_SCHEDULE2` leaves the field null.
- [ ] Verify payment confirmation can use the new link when ATTR2 is truncated or absent without duplicate amount counting.
- [ ] Ensure the script reports per-test PASS/FAIL totals and ends with `EXIT;`.

### Task 7: Git, UAT deployment, and final review

**Files:**
- Review all files from Tasks 1-6.

**Interfaces:**
- Produces: pushed Git source, VALID UAT objects, empty `ALL_ERRORS`, and recorded smoke evidence.

- [ ] Run diff review, SQL static checks, duplicate-object checks, and package source/compile-copy hash checks.
- [ ] Stage only explicit task files, commit with the required co-author trailer, and push `origin/main`.
- [ ] Confirm pushed HEAD equals local task files before database execution.
- [ ] Execute UAT precheck and add-column release script.
- [ ] Compile both pushed package sources in UAT with `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8`.
- [ ] Query `ALL_OBJECTS`, `ALL_ERRORS`, and `ALL_TAB_COLUMNS` for final status.
- [ ] Run the UAT regression script and capture PASS/FAIL totals and key business rows.
- [ ] Perform spec-compliance and engineering-quality review, then update durable memory with verified facts only.
