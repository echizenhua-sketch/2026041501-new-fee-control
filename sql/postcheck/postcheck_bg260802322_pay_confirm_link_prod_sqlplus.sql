--===============================================================================
-- Program Name:   postcheck_bg260802322_pay_confirm_link_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-31
-- Purpose     :   后检 PROD N_HEC 单据 BG260802322 付款确认回传结果与状态（只读）
-- Parameters  :   无
-- Return      :   无
-- Description :   检查发票 2442531 付款计划 ATTRIBUTE2 补链结果、回传游标命中情况
--                 以及 CUX_PAYMENT_SCHEDULES 接口表 PAYMENT_RESULT_STATUS 回写状态。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-08-31   echizen_hua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 260;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT Postcheck BG260802322 pay-confirm link & status (read only)
PROMPT ============================================================

SELECT 'GLOBAL=' || GLOBAL_NAME TARGET_INFO
  FROM GLOBAL_NAME@TO_EBS_PROD_APPS;

PROMPT ---- 1. AP 付款计划 ATTRIBUTE2 状态 ----
SELECT APS.INVOICE_ID,
       APS.PAYMENT_NUM,
       APS.ATTRIBUTE2,
       LENGTH(APS.ATTRIBUTE2) LEN,
       APS.GROSS_AMOUNT,
       APS.AMOUNT_REMAINING,
       APS.PAYMENT_STATUS_FLAG
  FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
 WHERE APS.INVOICE_ID = 2442531;

PROMPT ---- 2. CPS 接口表状态与回写结果 ----
SELECT CPS.INTERFACE_ID,
       CPS.SOURCE_ID,
       CPS.EXPENSE_DOC_NUM,
       CPS.ORG_ID,
       CPS.INT_STATUS,
       CPS.PAYMENT_RESULT_STATUS,
       CPS.PAYMENT_RESULT_MESSAGE,
       CPS.CURRENT_PAY_AMOUNT,
       CPS.PAYMENT_AMOUNT,
       TO_CHAR(CPS.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE
  FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM = 'BG260802322';

PROMPT ---- 3. 最新付款确认并发请求状态 ----
SELECT r.request_id,
       p.concurrent_program_name,
       r.phase_code,
       r.status_code,
       r.argument_text,
       TO_CHAR(r.actual_start_date, 'YYYY-MM-DD HH24:MI:SS') AS act_start,
       TO_CHAR(r.actual_completion_date, 'YYYY-MM-DD HH24:MI:SS') AS act_end
  FROM fnd_concurrent_requests@TO_EBS_PROD_APPS r
  JOIN fnd_concurrent_programs@TO_EBS_PROD_APPS p ON r.concurrent_program_id = p.concurrent_program_id
 WHERE p.concurrent_program_name = 'CUXDOCHECSYNCPAYMENTCONFIRM'
   AND r.argument_text LIKE '%BG260802322%'
   AND r.actual_start_date >= TRUNC(SYSDATE)
 ORDER BY r.request_id DESC;

EXIT;
