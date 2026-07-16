SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 280;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT Batch fix PROD pay-schedule link for AP-batch-block docs
PROMPT Criteria:
PROMPT   H.SOURCE=N_HEC
PROMPT   H.INT_MES like %AP批控制清空被阻止%
PROMPT   CPS.SOURCE_CODE=N_HEC, CPS.INT_STATUS=NEW
PROMPT   APS.ATTRIBUTE2 IS NULL
PROMPT Actions:
PROMPT   1) APS.ATTRIBUTE2 = CPS.SOURCE_ID
PROMPT   2) CPS.INT_STATUS NEW -> COMPLETED
PROMPT Safe:
PROMPT   - no overwrite of non-null ATTRIBUTE2
PROMPT   - amount match CPS.PAYMENT_AMOUNT = APS.GROSS_AMOUNT
PROMPT   - one CPS + one APS payment schedule per doc
PROMPT   - expected candidate count = 9
PROMPT   - do NOT change PAYMENT_RESULT_STATUS
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME     VARCHAR2(4000);
   L_DB_NAME         VARCHAR2(100);
   L_CANDIDATE_CNT   NUMBER;
   L_APS_UPD_TOTAL   NUMBER := 0;
   L_CPS_UPD_TOTAL   NUMBER := 0;
   L_APS_UPD         NUMBER;
   L_CPS_UPD         NUMBER;
   L_CPS_CNT         NUMBER;
   L_APS_CNT         NUMBER;
   L_AI_CNT          NUMBER;
   L_DOC_CNT         NUMBER := 0;
BEGIN
   -- 1. 目标闸门
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'Target is not PROD.AULDEY.COM/PRODCDB: ' ||
                              L_GLOBAL_NAME || '/' || L_DB_NAME);
   END IF;
   DBMS_OUTPUT.PUT_LINE('TARGET_OK=' || L_GLOBAL_NAME || '/' || L_DB_NAME);

   -- 2. 候选数必须为 9（排除已修复的 BG260700139）
   SELECT COUNT(*)
     INTO L_CANDIDATE_CNT
     FROM CUX_CHECKS_REQUEST_H@TO_EBS_PROD_APPS H
     JOIN CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       ON CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM = H.CHECK_REQUEST_NUMBER
      AND CPS.INT_STATUS = 'NEW'
     JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
       ON AI.INVOICE_NUM = H.CHECK_REQUEST_NUMBER
     JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       ON APS.INVOICE_ID = AI.INVOICE_ID
      AND APS.ATTRIBUTE2 IS NULL
    WHERE H.SOURCE = 'N_HEC'
      AND H.INT_MES LIKE '%AP批控制清空被阻止%';

   IF L_CANDIDATE_CNT <> 9 THEN
      RAISE_APPLICATION_ERROR(-20011,
                              'Expected 9 candidates, actual=' || L_CANDIDATE_CNT ||
                              '. Re-run precheck before fix.');
   END IF;

   -- 3. 逐单安全修复
   FOR R IN (
      SELECT H.CHECK_REQUEST_NUMBER,
             H.CHECK_REQUEST_ID,
             CPS.SOURCE_ID,
             CPS.PAYMENT_AMOUNT,
             CPS.ROWID CPS_RID,
             AI.INVOICE_ID,
             APS.PAYMENT_NUM,
             APS.GROSS_AMOUNT,
             APS.ROWID APS_RID
        FROM CUX_CHECKS_REQUEST_H@TO_EBS_PROD_APPS H
        JOIN CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
          ON CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = H.CHECK_REQUEST_NUMBER
         AND CPS.INT_STATUS = 'NEW'
        JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
          ON AI.INVOICE_NUM = H.CHECK_REQUEST_NUMBER
        JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
          ON APS.INVOICE_ID = AI.INVOICE_ID
         AND APS.ATTRIBUTE2 IS NULL
       WHERE H.SOURCE = 'N_HEC'
         AND H.INT_MES LIKE '%AP批控制清空被阻止%'
       ORDER BY H.CHECK_REQUEST_NUMBER
   ) LOOP
      L_DOC_CNT := L_DOC_CNT + 1;

      -- 3.1 每单仅 1 条 CPS
      SELECT COUNT(*)
        INTO L_CPS_CNT
        FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = R.CHECK_REQUEST_NUMBER
         AND CPS.INT_STATUS = 'NEW';
      IF L_CPS_CNT <> 1 THEN
         RAISE_APPLICATION_ERROR(-20021,
                                 'Doc ' || R.CHECK_REQUEST_NUMBER ||
                                 ' expected 1 NEW CPS, actual=' || L_CPS_CNT);
      END IF;

      -- 3.2 每单仅 1 张 AP 发票
      SELECT COUNT(*)
        INTO L_AI_CNT
        FROM AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
       WHERE AI.INVOICE_NUM = R.CHECK_REQUEST_NUMBER;
      IF L_AI_CNT <> 1 THEN
         RAISE_APPLICATION_ERROR(-20022,
                                 'Doc ' || R.CHECK_REQUEST_NUMBER ||
                                 ' expected 1 AP invoice, actual=' || L_AI_CNT);
      END IF;

      -- 3.3 每张发票仅 1 条 ATTRIBUTE2 为空的付款计划
      SELECT COUNT(*)
        INTO L_APS_CNT
        FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       WHERE APS.INVOICE_ID = R.INVOICE_ID
         AND APS.ATTRIBUTE2 IS NULL;
      IF L_APS_CNT <> 1 THEN
         RAISE_APPLICATION_ERROR(-20023,
                                 'Doc ' || R.CHECK_REQUEST_NUMBER ||
                                 ' invoice ' || R.INVOICE_ID ||
                                 ' expected 1 APS with null ATTRIBUTE2, actual=' ||
                                 L_APS_CNT);
      END IF;

      -- 3.4 金额一致
      IF NVL(R.PAYMENT_AMOUNT, -1) <> NVL(R.GROSS_AMOUNT, -2) THEN
         RAISE_APPLICATION_ERROR(-20024,
                                 'Doc ' || R.CHECK_REQUEST_NUMBER ||
                                 ' amount mismatch CPS=' ||
                                 NVL(TO_CHAR(R.PAYMENT_AMOUNT), '<NULL>') ||
                                 ', APS=' ||
                                 NVL(TO_CHAR(R.GROSS_AMOUNT), '<NULL>'));
      END IF;

      -- 3.5 回写 APS.ATTRIBUTE2
      UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
         SET APS.ATTRIBUTE2         = R.SOURCE_ID,
             APS.LAST_UPDATE_DATE   = SYSDATE,
             APS.LAST_UPDATED_BY    = -1,
             APS.LAST_UPDATE_LOGIN  = -1
       WHERE APS.ROWID = R.APS_RID
         AND APS.INVOICE_ID = R.INVOICE_ID
         AND APS.PAYMENT_NUM = R.PAYMENT_NUM
         AND APS.ATTRIBUTE2 IS NULL;
      L_APS_UPD := SQL%ROWCOUNT;
      IF L_APS_UPD <> 1 THEN
         RAISE_APPLICATION_ERROR(-20031,
                                 'Doc ' || R.CHECK_REQUEST_NUMBER ||
                                 ' APS update expected 1, actual=' || L_APS_UPD);
      END IF;
      L_APS_UPD_TOTAL := L_APS_UPD_TOTAL + L_APS_UPD;

      -- 3.6 CPS NEW -> COMPLETED，不改 PAYMENT_RESULT_STATUS
      UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
         SET CPS.INT_STATUS            = 'COMPLETED',
             CPS.INT_MES               = SUBSTRB('批量手工修复：补齐AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2=SOURCE_ID(' ||
                                                 R.SOURCE_ID ||
                                                 ')，单据=' || R.CHECK_REQUEST_NUMBER ||
                                                 '；原因为AP批控制清空被阻止后付款计划未完成关联',
                                                 1,
                                                 500),
             CPS.LAST_UPDATE_DATE      = SYSDATE,
             CPS.OBJECT_VERSION_NUMBER = NVL(CPS.OBJECT_VERSION_NUMBER, 1) + 1
       WHERE CPS.ROWID = R.CPS_RID
         AND CPS.SOURCE_ID = R.SOURCE_ID
         AND CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = R.CHECK_REQUEST_NUMBER
         AND CPS.INT_STATUS = 'NEW';
      L_CPS_UPD := SQL%ROWCOUNT;
      IF L_CPS_UPD <> 1 THEN
         RAISE_APPLICATION_ERROR(-20032,
                                 'Doc ' || R.CHECK_REQUEST_NUMBER ||
                                 ' CPS update expected 1, actual=' || L_CPS_UPD);
      END IF;
      L_CPS_UPD_TOTAL := L_CPS_UPD_TOTAL + L_CPS_UPD;

      DBMS_OUTPUT.PUT_LINE('FIXED DOC=' || R.CHECK_REQUEST_NUMBER ||
                           ', SOURCE_ID=' || R.SOURCE_ID ||
                           ', INVOICE_ID=' || R.INVOICE_ID ||
                           ', PAYMENT_NUM=' || R.PAYMENT_NUM);
   END LOOP;

   IF L_DOC_CNT <> 9 OR L_APS_UPD_TOTAL <> 9 OR L_CPS_UPD_TOTAL <> 9 THEN
      RAISE_APPLICATION_ERROR(-20041,
                              'Batch totals unexpected DOC=' || L_DOC_CNT ||
                              ', APS_UPD=' || L_APS_UPD_TOTAL ||
                              ', CPS_UPD=' || L_CPS_UPD_TOTAL);
   END IF;

   -- 4. 修复后候选必须为 0
   SELECT COUNT(*)
     INTO L_CANDIDATE_CNT
     FROM CUX_CHECKS_REQUEST_H@TO_EBS_PROD_APPS H
     JOIN CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       ON CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM = H.CHECK_REQUEST_NUMBER
      AND CPS.INT_STATUS = 'NEW'
     JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
       ON AI.INVOICE_NUM = H.CHECK_REQUEST_NUMBER
     JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       ON APS.INVOICE_ID = AI.INVOICE_ID
      AND APS.ATTRIBUTE2 IS NULL
    WHERE H.SOURCE = 'N_HEC'
      AND H.INT_MES LIKE '%AP批控制清空被阻止%';

   IF L_CANDIDATE_CNT <> 0 THEN
      RAISE_APPLICATION_ERROR(-20051,
                              'After fix candidate expected 0, actual=' ||
                              L_CANDIDATE_CNT);
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('BATCH FIX COMMITTED');
   DBMS_OUTPUT.PUT_LINE('DOC=' || L_DOC_CNT ||
                        ', APS_UPD=' || L_APS_UPD_TOTAL ||
                        ', CPS_UPD=' || L_CPS_UPD_TOTAL);
END;
/

PROMPT ============================================================
PROMPT After fix verification
PROMPT ============================================================

SELECT H.CHECK_REQUEST_NUMBER,
       CPS.SOURCE_ID,
       CPS.INT_STATUS AS CPS_STATUS,
       NVL(CPS.PAYMENT_RESULT_STATUS, '<NULL>') PAY_RESULT,
       AI.INVOICE_ID,
       APS.PAYMENT_NUM,
       NVL(APS.ATTRIBUTE2, '<NULL>') APS_ATTRIBUTE2,
       CASE WHEN APS.ATTRIBUTE2 = CPS.SOURCE_ID THEN 'Y' ELSE 'N' END ATTR2_EQ_SOURCE,
       AI.PAYMENT_STATUS_FLAG
  FROM CUX_CHECKS_REQUEST_H@TO_EBS_PROD_APPS H
  JOIN CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    ON CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM = H.CHECK_REQUEST_NUMBER
  JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
    ON AI.INVOICE_NUM = H.CHECK_REQUEST_NUMBER
  JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    ON APS.INVOICE_ID = AI.INVOICE_ID
 WHERE H.SOURCE = 'N_HEC'
   AND H.INT_MES LIKE '%AP批控制清空被阻止%'
 ORDER BY H.CHECK_REQUEST_NUMBER, APS.PAYMENT_NUM;

SELECT COUNT(*) REMAINING_NEW_NULL_ATTR2_CNT
  FROM CUX_CHECKS_REQUEST_H@TO_EBS_PROD_APPS H
  JOIN CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    ON CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM = H.CHECK_REQUEST_NUMBER
   AND CPS.INT_STATUS = 'NEW'
  JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
    ON AI.INVOICE_NUM = H.CHECK_REQUEST_NUMBER
  JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    ON APS.INVOICE_ID = AI.INVOICE_ID
   AND APS.ATTRIBUTE2 IS NULL
 WHERE H.SOURCE = 'N_HEC'
   AND H.INT_MES LIKE '%AP批控制清空被阻止%';

PROMPT Remaining expected = 0
PROMPT Note: unpaid invoices still will not enter payment-confirm push until paid.
EXIT;