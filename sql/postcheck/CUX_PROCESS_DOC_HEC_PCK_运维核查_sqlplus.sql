SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 200;
SET PAGESIZE 1000;

PROMPT ============================================================
PROMPT 1. HEC 当前锁定数据
PROMPT ============================================================
SELECT 'REIMB' doc_type,
       h.request_id,
       h.invoice_num doc_num,
       h.org_id company_code,
       h.int_status,
       h.last_update_date
  FROM cux_reimb_invoice_h h
 WHERE h.object_version_number = 2
UNION ALL
SELECT 'PREPAY_INV' doc_type,
       h.request_id,
       h.check_request_number doc_num,
       h.org_id company_code,
       h.int_status,
       h.last_update_date
  FROM cux_checks_request_h h
 WHERE h.object_version_number = 2
UNION ALL
SELECT 'PREPAY_APPLY' doc_type,
       a.request_id,
       a.apply_num doc_num,
       a.org_id company_code,
       a.int_status,
       a.last_update_date
  FROM cux_erp_prepay_num_apply a
 WHERE a.object_version_number = 2
UNION ALL
SELECT 'PAY_SCHEDULE' doc_type,
       p.request_id,
       p.expense_doc_num doc_num,
       p.org_id company_code,
       p.int_status,
       p.last_update_date
  FROM cux_payment_schedules p
 WHERE p.object_version_number = 2;

PROMPT ============================================================
PROMPT 2. HEC 阶段状态停留超过 30 分钟的数据
PROMPT ============================================================
SELECT h.invoice_num,
       h.org_id,
       h.int_status,
       h.int_code,
       h.int_mes,
       h.last_update_date
  FROM cux_reimb_invoice_h h
 WHERE h.source = 'N_HEC'
   AND h.int_status IN ('IMPORT_SUCCESS', 'VALIDATE_FAILED')
   AND h.last_update_date < SYSDATE - 30 / 1440
UNION ALL
SELECT h.check_request_number invoice_num,
       h.org_id,
       h.int_status,
       h.int_code,
       h.int_mes,
       h.last_update_date
  FROM cux_checks_request_h h
 WHERE h.source = 'N_HEC'
   AND h.int_status IN ('IMPORT_SUCCESS', 'VALIDATE_FAILED')
   AND h.last_update_date < SYSDATE - 30 / 1440;

PROMPT ============================================================
PROMPT 3. AP 付款计划负数检查
PROMPT ============================================================
SELECT aps.invoice_id,
       aps.payment_num,
       aps.gross_amount,
       aps.amount_remaining,
       aps.inv_curr_gross_amount
  FROM ap_payment_schedules_all aps
 WHERE NVL(aps.gross_amount, 0) < 0
    OR NVL(aps.amount_remaining, 0) < 0
    OR NVL(aps.inv_curr_gross_amount, 0) < 0;

PROMPT ============================================================
PROMPT 4. HEC 批名下混入非 HEC 来源发票检查
PROMPT ============================================================
SELECT ab.org_id,
       ab.batch_name,
       COUNT(aia.invoice_id) invoice_count,
       SUM(CASE
             WHEN aia.source = 'CUX_EMS_INVOICE' THEN
              1
             ELSE
              0
           END) hec_invoice_count,
       SUM(CASE
             WHEN aia.source <> 'CUX_EMS_INVOICE' OR aia.source IS NULL THEN
              1
             ELSE
              0
           END) non_hec_invoice_count
  FROM ap_batches_all ab,
       ap_invoices_all aia
 WHERE ab.batch_id = aia.batch_id
   AND EXISTS
       (SELECT 1
          FROM cux_reimb_invoice_h h
         WHERE h.batch_name = ab.batch_name
           AND h.source = 'N_HEC'
        UNION ALL
        SELECT 1
          FROM cux_checks_request_h h
         WHERE h.batch_name = ab.batch_name
           AND h.source = 'N_HEC')
 GROUP BY ab.org_id,
          ab.batch_name
HAVING SUM(CASE
             WHEN aia.source <> 'CUX_EMS_INVOICE' OR aia.source IS NULL THEN
              1
             ELSE
              0
           END) > 0;

PROMPT ============================================================
PROMPT 5. 付款计划 DML 快照最近记录
PROMPT ============================================================
SELECT *
  FROM (SELECT B.BACKUP_ID,
               B.BACKUP_DATE,
               B.REQUEST_ID,
               B.ACTION_CODE,
               B.CONTEXT_CODE,
               B.INVOICE_ID,
               B.PAYMENT_NUM,
               SUBSTR(B.SNAPSHOT_DATA, 1, 300) SNAPSHOT_DATA
          FROM CUX_AP_PAY_SCHED_BAK B
         WHERE B.BACKUP_DATE >= SYSDATE - 7
         ORDER BY B.BACKUP_DATE DESC,
                  B.BACKUP_ID DESC)
 WHERE ROWNUM <= 50;

PROMPT ============================================================
PROMPT 6. HEC 付款计划中间表与 AP 付款计划对账
PROMPT ============================================================
SELECT cps.expense_doc_num,
       cps.org_id company_code,
       cps.int_status,
       cps.update_flag,
       COUNT(*) hec_line_count,
       SUM(NVL(cps.payment_amount, 0)) hec_payment_amount,
       SUM(NVL(aps.amount_remaining, 0)) ap_amount_remaining
  FROM cux_payment_schedules cps,
       hr_operating_units hou,
       ap_invoices_all aia,
       ap_payment_schedules_all aps
 WHERE cps.org_id = hou.short_code
   AND aia.org_id = hou.organization_id
   AND aia.invoice_num = cps.expense_doc_num
   AND aps.invoice_id = aia.invoice_id
   AND cps.int_status IN ('UNPROCESS', 'FAILED', 'SUCCESS')
 GROUP BY cps.expense_doc_num,
          cps.org_id,
          cps.int_status,
          cps.update_flag;

EXIT;
