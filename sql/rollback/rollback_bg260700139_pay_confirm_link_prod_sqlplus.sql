SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 260;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT Rollback PROD pay-confirm link fix for BG260700139
PROMPT Restore:
PROMPT   APS.ATTRIBUTE2 30438 -> NULL
PROMPT   CPS.INT_STATUS COMPLETED -> NEW
PROMPT Only when current values still match the fix result
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_APS_UPD     NUMBER;
   L_CPS_UPD     NUMBER;
BEGIN
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'Target is not PROD.AULDEY.COM/PRODCDB: ' ||
                              L_GLOBAL_NAME || '/' || L_DB_NAME);
   END IF;

   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2         = NULL,
          APS.LAST_UPDATE_DATE   = SYSDATE,
          APS.LAST_UPDATED_BY    = -1,
          APS.LAST_UPDATE_LOGIN  = -1
    WHERE APS.INVOICE_ID = 2398690
      AND APS.PAYMENT_NUM = 1
      AND APS.ATTRIBUTE2 = '30438';

   L_APS_UPD := SQL%ROWCOUNT;
   IF L_APS_UPD <> 1 THEN
      RAISE_APPLICATION_ERROR(-20071,
                              'APS rollback rowcount expected 1, actual=' ||
                              L_APS_UPD);
   END IF;

   UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.INT_STATUS            = 'NEW',
          CPS.INT_MES               = SUBSTRB('回滚手工修复：恢复INT_STATUS=NEW，清空ATTRIBUTE2关联', 1, 500),
          CPS.LAST_UPDATE_DATE      = SYSDATE,
          CPS.OBJECT_VERSION_NUMBER = NVL(CPS.OBJECT_VERSION_NUMBER, 1) + 1
    WHERE CPS.SOURCE_ID = '30438'
      AND CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM = 'BG260700139'
      AND CPS.INT_STATUS = 'COMPLETED'
      AND NVL(CPS.PAYMENT_RESULT_STATUS, 'X') <> 'SUCCESS';

   L_CPS_UPD := SQL%ROWCOUNT;
   IF L_CPS_UPD <> 1 THEN
      RAISE_APPLICATION_ERROR(-20072,
                              'CPS rollback rowcount expected 1, actual=' ||
                              L_CPS_UPD || ' (if SUCCESS, do not auto rollback)');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('ROLLBACK COMMITTED, APS_UPD=' || L_APS_UPD || ', CPS_UPD=' || L_CPS_UPD);
END;
/

EXIT;