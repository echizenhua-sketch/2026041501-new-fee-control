# DEDPAY Unified MAIN Entry Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Keep one concurrent-program entry that processes both reimbursement and prepayment DEDPAY invoices without merging their business logic.

**Architecture:** Preserve `PROCESS_REQUEST` and `PROCESS_PREPAY_REQUEST` as isolated processing units. Change `MAIN` into a sequential orchestrator that records both results, continues after business failures, stops the second path after an unexpected or shared-environment failure, and returns the most severe final status.

**Tech Stack:** Oracle EBS R12, PL/SQL package, PowerShell static contract test, Oracle MCP UAT validation.

## Global Constraints

- Do not merge or simplify the reimbursement and prepayment cursors or processing loops.
- Execute reimbursement first and prepayment second.
- Continue the second path when the first path has a business failure.
- Return warning `1` for partial or complete business failure.
- Return error `2` only for an unexpected Oracle error or shared-environment failure.
- Preserve row-level commits and idempotent rerun behavior in both paths.
- Push the exact source to `origin/main` before compiling it in UAT.

---

### Task 1: Add the unified-entry regression contract

**Files:**
- Create: `tools/check_dedpay_unified_entry.ps1`

**Interfaces:**
- Consumes: `pkg/CUX_REIMB_PAY_TO_REC_PKG.pck`
- Produces: A static pass/fail check for call order, separate result variables, message prefixes, and return-code mappings.

- [ ] Run `powershell -ExecutionPolicy Bypass -File tools/check_dedpay_unified_entry.ps1` and verify it fails before implementation.
- [ ] Keep the test unchanged while implementing the package behavior.

### Task 2: Implement the unified `MAIN` orchestrator

**Files:**
- Modify: `pkg/CUX_REIMB_PAY_TO_REC_PKG.pck`

**Interfaces:**
- Consumes: `PROCESS_REQUEST(...)` and `PROCESS_PREPAY_REQUEST(...)`.
- Produces: Existing public entry `MAIN(ERRBUF, RETCODE, P_COM, P_PERIOD)` with unified behavior.

- [ ] Add separate reimbursement and prepayment status/message variables.
- [ ] Map reimbursement `S` to `0`, `W/E` to `1`, and `U` to `2`.
- [ ] Invoke prepayment after reimbursement `0/1`; skip it after reimbursement `2`.
- [ ] Change prepayment all-business-failure aggregation from `2` to `1` while preserving exception `2`.
- [ ] Prefix and combine both path summaries without parsing human-readable counts.
- [ ] Run the static contract test and verify it passes.

### Task 3: Release and validate in UAT

**Files:**
- Modify: `docs/费控应付发票抵充货款_生成收款单与虚拟支付_业务分析与实现方案.md`

**Interfaces:**
- Consumes: Pushed package source.
- Produces: Git and UAT evidence for the unified entry.

- [ ] Run `git diff --check` and the static contract test.
- [ ] Commit and push only the package, test, plan, and related documentation.
- [ ] Compile the pushed package in UAT.
- [ ] Query `ALL_OBJECTS` and `ALL_ERRORS`.
- [ ] Run no-data/idempotent and targeted reimbursement/prepayment scenarios, then verify receipts, virtual payments, status fields, and final return codes.
