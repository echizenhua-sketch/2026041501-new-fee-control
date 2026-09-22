--===============================================================================
-- Program Name:   rollback_nhec_pay_confirm_deadloop_and_bg718_prod_sqlplus.sql
-- Author      :   liguanghua
-- Created     :   2026-09-22
-- Purpose     :   回滚 PROD N_HEC 付款确认 120902 死循环与 3 笔单据修复
-- Parameters  :   无
-- Return      :   无
-- Description :
--   回滚对应脚本：sql/release/fix_nhec_pay_confirm_deadloop_and_bg718_prod_sqlplus.sql
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-22   liguanghua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT ROLLBACK PROD: N_HEC pay confirm deadloop and 3 docs attribute
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_ROW_CNT     NUMBER;

   PROCEDURE LOG_LINE(P_MSG IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(P_MSG);
   END;

   PROCEDURE ASSERT_TRUE(P_COND IN BOOLEAN, P_MSG IN VARCHAR2) IS
   BEGIN
      IF NOT P_COND THEN
         RAISE_APPLICATION_ERROR(-20099, P_MSG);
      END IF;
   END;
BEGIN
   -- 1. 目标闸门
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   LOG_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   ASSERT_TRUE(L_GLOBAL_NAME LIKE 'PROD%', 'Target gate failed: GLOBAL_NAME=' || L_GLOBAL_NAME);
   ASSERT_TRUE(L_DB_NAME = 'PRODCDB', 'Target gate failed: DB_NAME=' || L_DB_NAME);

   -- 2. 回滚 3 笔单据的 AP 发票头 ATTRIBUTE12 '1' -> '0'
   UPDATE AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
      SET AI.ATTRIBUTE12 = '0'
    WHERE AI.INVOICE_ID IN (2504447, 2486447, 2486448)
      AND AI.ATTRIBUTE12 = '1';
   LOG_LINE('ROLLBACK 1.1: AP_INVOICES_ALL ATTRIBUTE12 updated 1 -> 0, rows=' || SQL%ROWCOUNT);

   -- 3. 回滚 3 笔单据的 CPS 状态为 ERROR
   UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.PAYMENT_RESULT_STATUS  = 'ERROR',
          CPS.PAYMENT_RESULT_MESSAGE = '[B0001] 费控接口异常, 异常信息:121005-借款单不存在'
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM IN ('BG260900718', 'BG260900371', 'BG260900373')
      AND CPS.PAYMENT_RESULT_STATUS IS NULL;
   LOG_LINE('ROLLBACK 1.2: CUX_PAYMENT_SCHEDULES reset -> ERROR, rows=' || SQL%ROWCOUNT);

   -- 4. 回滚 120902 单据为 ERROR
   UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.PAYMENT_RESULT_STATUS  = 'ERROR',
          CPS.PAYMENT_RESULT_MESSAGE = '[B0001] 费控接口异常, 异常信息:120902-报销单已付款',
          CPS.LAST_UPDATE_DATE       = SYSDATE
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.PAYMENT_RESULT_STATUS = 'SUCCESS'
      AND CPS.PAYMENT_RESULT_MESSAGE = '历史已付款幂等闭环(120902)';
   LOG_LINE('ROLLBACK 2.1: CUX_PAYMENT_SCHEDULES restored 120902 rows count=' || SQL%ROWCOUNT);

   COMMIT;
   LOG_LINE('ROLLBACK COMPLETED SUCCESSFULLY');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      LOG_LINE('ABORTED: ' || SQLERRM);
      RAISE;
END;
/

EXIT;
