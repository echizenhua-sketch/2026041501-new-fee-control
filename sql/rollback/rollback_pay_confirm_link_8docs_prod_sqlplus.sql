--===============================================================================
-- Program Name:   rollback_pay_confirm_link_8docs_prod_sqlplus.sql
-- Author      :   liguanghua
-- Created     :   2026-10-20
-- Purpose     :   回滚 PROD N_HEC 付款确认回传断链 8 笔单据补链（8 笔单据，共 13 行 CPS 记录）
-- Parameters  :   无
-- Return      :   无
-- Description :   将 7 笔单据的 AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2 还原为 NULL，
--                 将 BG260701909 的 ATTRIBUTE2 还原为 '73308'，
--                 将 13 行 CPS 记录的 APS_PAYMENT_NUM 还原为 NULL。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-10-20   liguanghua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 280;
SET PAGESIZE 200;
SET FEEDBACK ON;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT ROLLBACK PROD: N_HEC payment confirm link for 8 docs
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
BEGIN
   -- 1. 目标门禁
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Target gate failed: ' || L_GLOBAL_NAME || '/' || L_DB_NAME);
   END IF;

   -- 2. 回滚 7 笔发票付款计划 ATTRIBUTE2 为 NULL
   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2        = NULL,
          APS.LAST_UPDATE_DATE  = SYSDATE,
          APS.LAST_UPDATED_BY   = -1,
          APS.LAST_UPDATE_LOGIN = -1
    WHERE APS.PAYMENT_NUM = 1
      AND ((APS.INVOICE_ID = 2441481 AND APS.ATTRIBUTE2 = '279079-279080-279082')
        OR (APS.INVOICE_ID = 2443460 AND APS.ATTRIBUTE2 = '285134-285136')
        OR (APS.INVOICE_ID = 2442511 AND APS.ATTRIBUTE2 = '285876')
        OR (APS.INVOICE_ID = 2438479 AND APS.ATTRIBUTE2 = '270776-270778')
        OR (APS.INVOICE_ID = 2442568 AND APS.ATTRIBUTE2 = '288227')
        OR (APS.INVOICE_ID = 2442569 AND APS.ATTRIBUTE2 = '288199')
        OR (APS.INVOICE_ID = 2440518 AND APS.ATTRIBUTE2 = '278370'));
   DBMS_OUTPUT.PUT_LINE('ROLLBACK 7 docs APS rowcount=' || SQL%ROWCOUNT);

   -- 3. 回滚 BG260701909 发票付款计划 ATTRIBUTE2 为 '73308'
   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2        = '73308',
          APS.LAST_UPDATE_DATE  = SYSDATE,
          APS.LAST_UPDATED_BY   = -1,
          APS.LAST_UPDATE_LOGIN = -1
    WHERE APS.INVOICE_ID = 2404518
      AND APS.PAYMENT_NUM = 1
      AND APS.ATTRIBUTE2 = '73308-73708';
   DBMS_OUTPUT.PUT_LINE('ROLLBACK BG260701909 APS rowcount=' || SQL%ROWCOUNT);

   -- 4. 回滚 8 笔单据对应的 13 行 CPS 记录 APS_PAYMENT_NUM 为 NULL
   UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.APS_PAYMENT_NUM  = NULL,
          CPS.LAST_UPDATE_DATE = SYSDATE
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.INTERFACE_ID IN (
          272708, 272709, 272710, -- BG260801914
          273041, 273042,         -- BG260801921
          273085,                 -- BG260802245
          272334, 272335,         -- BS260800164
          273133,                 -- BS260800471
          273132,                 -- BS260800478
          272642,                 -- TB260800049
          267498, 267512          -- BG260701909
      );
   DBMS_OUTPUT.PUT_LINE('ROLLBACK 13 CPS rows rowcount=' || SQL%ROWCOUNT);

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('ROLLBACK COMMITTED.');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('ROLLBACK FAILED: ' || SQLERRM);
      RAISE;
END;
/

EXIT;
