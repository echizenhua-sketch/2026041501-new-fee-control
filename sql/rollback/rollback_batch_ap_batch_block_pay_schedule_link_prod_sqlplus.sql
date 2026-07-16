SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 280;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT Rollback batch pay-schedule link fix (AP-batch-block docs)
PROMPT Restore only rows still matching fix result:
PROMPT   APS.ATTRIBUTE2 = CPS.SOURCE_ID
PROMPT   CPS.INT_STATUS = COMPLETED
PROMPT   PAYMENT_RESULT_STATUS is null/not SUCCESS
PROMPT   and header still has AP批控制清空被阻止 message
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME   VARCHAR2(4000);
   L_DB_NAME       VARCHAR2(100);
   L_APS_UPD_TOTAL NUMBER := 0;
   L_CPS_UPD_TOTAL NUMBER := 0;
   L_APS_UPD       NUMBER;
   L_CPS_UPD       NUMBER;
   L_DOC_CNT       NUMBER := 0;
BEGIN
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'Target is not PROD.AULDEY.COM/PRODCDB: ' ||
                              L_GLOBAL_NAME || '/' || L_DB_NAME);
   END IF;

   FOR R IN (
      SELECT H.CHECK_REQUEST_NUMBER,
             CPS.SOURCE_ID,
             CPS.ROWID CPS_RID,
             AI.INVOICE_ID,
             APS.PAYMENT_NUM,
             APS.ROWID APS_RID
        FROM CUX_CHECKS_REQUEST_H@TO_EBS_PROD_APPS H
        JOIN CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
          ON CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = H.CHECK_REQUEST_NUMBER
         AND CPS.INT_STATUS = 'COMPLETED'
         AND NVL(CPS.PAYMENT_RESULT_STATUS, 'X') <> 'SUCCESS'
         AND CPS.INT_MES LIKE '%批量手工修复：补齐AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2=%'
        JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
          ON AI.INVOICE_NUM = H.CHECK_REQUEST_NUMBER
        JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
          ON APS.INVOICE_ID = AI.INVOICE_ID
         AND APS.ATTRIBUTE2 = CPS.SOURCE_ID
       WHERE H.SOURCE = 'N_HEC'
         AND H.INT_MES LIKE '%AP批控制清空被阻止%'
       ORDER BY H.CHECK_REQUEST_NUMBER
   ) LOOP
      L_DOC_CNT := L_DOC_CNT + 1;

      UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
         SET APS.ATTRIBUTE2         = NULL,
             APS.LAST_UPDATE_DATE   = SYSDATE,
             APS.LAST_UPDATED_BY    = -1,
             APS.LAST_UPDATE_LOGIN  = -1
       WHERE APS.ROWID = R.APS_RID
         AND APS.ATTRIBUTE2 = R.SOURCE_ID;
      L_APS_UPD := SQL%ROWCOUNT;
      IF L_APS_UPD <> 1 THEN
         RAISE_APPLICATION_ERROR(-20071,
                                 'Rollback APS failed DOC=' || R.CHECK_REQUEST_NUMBER ||
                                 ', rowcount=' || L_APS_UPD);
      END IF;
      L_APS_UPD_TOTAL := L_APS_UPD_TOTAL + L_APS_UPD;

      UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
         SET CPS.INT_STATUS            = 'NEW',
             CPS.INT_MES               = SUBSTRB('回滚批量手工修复：恢复INT_STATUS=NEW，清空ATTRIBUTE2关联，DOC=' ||
                                                 R.CHECK_REQUEST_NUMBER,
                                                 1,
                                                 500),
             CPS.LAST_UPDATE_DATE      = SYSDATE,
             CPS.OBJECT_VERSION_NUMBER = NVL(CPS.OBJECT_VERSION_NUMBER, 1) + 1
       WHERE CPS.ROWID = R.CPS_RID
         AND CPS.INT_STATUS = 'COMPLETED'
         AND NVL(CPS.PAYMENT_RESULT_STATUS, 'X') <> 'SUCCESS';
      L_CPS_UPD := SQL%ROWCOUNT;
      IF L_CPS_UPD <> 1 THEN
         RAISE_APPLICATION_ERROR(-20072,
                                 'Rollback CPS failed DOC=' || R.CHECK_REQUEST_NUMBER ||
                                 ', rowcount=' || L_CPS_UPD);
      END IF;
      L_CPS_UPD_TOTAL := L_CPS_UPD_TOTAL + L_CPS_UPD;

      DBMS_OUTPUT.PUT_LINE('ROLLED BACK DOC=' || R.CHECK_REQUEST_NUMBER ||
                           ', SOURCE_ID=' || R.SOURCE_ID);
   END LOOP;

   IF L_DOC_CNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20073,
                              'No rollback candidates found. Maybe already rolled back or SUCCESS.');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('BATCH ROLLBACK COMMITTED');
   DBMS_OUTPUT.PUT_LINE('DOC=' || L_DOC_CNT ||
                        ', APS_UPD=' || L_APS_UPD_TOTAL ||
                        ', CPS_UPD=' || L_CPS_UPD_TOTAL);
END;
/

EXIT;