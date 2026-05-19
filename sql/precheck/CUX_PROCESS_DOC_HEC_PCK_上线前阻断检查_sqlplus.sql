SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT HEC 单据处理包上线前阻断检查
PROMPT 说明：默认只预览阻断项；上线门禁请设置 P_FAIL_ON_BLOCKER=Y。
PROMPT ============================================================

DEFINE P_LOCK_TIMEOUT_MINUTES = '120'
DEFINE P_FAIL_ON_BLOCKER = 'N'
DEFINE P_MAX_DETAIL_ROWS = '50'

COLUMN CHECK_TYPE FORMAT A30
COLUMN CHECK_NAME FORMAT A45
COLUMN CHECK_RESULT FORMAT A12
COLUMN DETAIL_MSG FORMAT A140

PROMPT ============================================================
PROMPT 1. 对象有效性检查
PROMPT ============================================================
SELECT 'OBJECT_STATUS' CHECK_TYPE,
       OBJECT_NAME || ':' || OBJECT_TYPE CHECK_NAME,
       STATUS CHECK_RESULT,
       'LAST_DDL_TIME=' || TO_CHAR(LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS') DETAIL_MSG
  FROM ALL_OBJECTS
 WHERE OWNER = 'APPS'
   AND OBJECT_NAME IN ('CUX_PROCESS_DOC_HEC_PCK',
                       'CUX_AP_PAY_SCHED_BAK',
                       'CUX_AP_PAY_SCHED_BAK_S',
                       'CUX_HEC_DOC_PROCESS_MON_V',
                       'CUX_HEC_PAY_SCHED_RISK_V',
                       'CUX_HEC_PROCESS_ALERT_V')
 ORDER BY OBJECT_NAME,
          OBJECT_TYPE;

PROMPT ============================================================
PROMPT 2. 包编译错误检查
PROMPT ============================================================
SELECT OWNER,
       NAME,
       TYPE,
       LINE,
       POSITION,
       TEXT
  FROM ALL_ERRORS
 WHERE OWNER = 'APPS'
   AND NAME = 'CUX_PROCESS_DOC_HEC_PCK'
 ORDER BY TYPE,
          SEQUENCE;

PROMPT ============================================================
PROMPT 3. 付款计划快照结构化列检查
PROMPT ============================================================
SELECT REQUIRED_COLUMN CHECK_NAME,
       CASE
          WHEN EXISTS (SELECT 1
                  FROM ALL_TAB_COLUMNS C
                 WHERE C.OWNER = 'APPS'
                   AND C.TABLE_NAME = 'CUX_AP_PAY_SCHED_BAK'
                   AND C.COLUMN_NAME = REQUIRED_COLUMN) THEN
           'PASS'
          ELSE
           'BLOCK'
       END CHECK_RESULT
  FROM (SELECT 'SNAPSHOT_STAGE' REQUIRED_COLUMN FROM DUAL UNION ALL
        SELECT 'DUE_DATE' FROM DUAL UNION ALL
        SELECT 'GROSS_AMOUNT' FROM DUAL UNION ALL
        SELECT 'AMOUNT_REMAINING' FROM DUAL UNION ALL
        SELECT 'INV_CURR_GROSS_AMOUNT' FROM DUAL UNION ALL
        SELECT 'PAYMENT_STATUS_FLAG' FROM DUAL UNION ALL
        SELECT 'HOLD_FLAG' FROM DUAL UNION ALL
        SELECT 'CHANGE_AMOUNT' FROM DUAL);

PROMPT ============================================================
PROMPT 4. 陈旧锁检查
PROMPT ============================================================
SELECT *
  FROM CUX_HEC_DOC_PROCESS_MON_V M
 WHERE M.OBJECT_VERSION_NUMBER = 2
   AND M.LAST_UPDATE_DATE < SYSDATE - TO_NUMBER('&&P_LOCK_TIMEOUT_MINUTES') / 1440
 ORDER BY M.LAST_UPDATE_DATE;

PROMPT ============================================================
PROMPT 5. HEC 来源 AP 付款计划负数检查
PROMPT ============================================================
SELECT APS.INVOICE_ID,
       AIA.INVOICE_NUM,
       APS.PAYMENT_NUM,
       APS.GROSS_AMOUNT,
       APS.AMOUNT_REMAINING,
       APS.INV_CURR_GROSS_AMOUNT
  FROM (SELECT APS.INVOICE_ID,
               AIA.INVOICE_NUM,
               APS.PAYMENT_NUM,
               APS.GROSS_AMOUNT,
               APS.AMOUNT_REMAINING,
               APS.INV_CURR_GROSS_AMOUNT,
               APS.LAST_UPDATE_DATE
          FROM AP_PAYMENT_SCHEDULES_ALL APS,
               AP_INVOICES_ALL AIA
         WHERE APS.INVOICE_ID = AIA.INVOICE_ID
           AND AIA.SOURCE = 'CUX_EMS_INVOICE'
           AND (NVL(APS.GROSS_AMOUNT, 0) < 0 OR
                NVL(APS.AMOUNT_REMAINING, 0) < 0 OR
                NVL(APS.INV_CURR_GROSS_AMOUNT, 0) < 0)
         ORDER BY APS.LAST_UPDATE_DATE DESC,
                  APS.INVOICE_ID,
                  APS.PAYMENT_NUM) APS,
       AP_INVOICES_ALL AIA
 WHERE APS.INVOICE_ID = AIA.INVOICE_ID
   AND ROWNUM <= TO_NUMBER('&&P_MAX_DETAIL_ROWS');

PROMPT ============================================================
PROMPT 6. HEC 应付发票批名混入非 HEC 来源发票检查
PROMPT ============================================================
SELECT AB.ORG_ID,
       AB.BATCH_ID,
       AB.BATCH_NAME,
       COUNT(AIA.INVOICE_ID) INVOICE_COUNT,
       SUM(CASE WHEN AIA.SOURCE = 'CUX_EMS_INVOICE' THEN 1 ELSE 0 END) HEC_INVOICE_COUNT,
       SUM(CASE WHEN AIA.SOURCE <> 'CUX_EMS_INVOICE' OR AIA.SOURCE IS NULL THEN 1 ELSE 0 END) NON_HEC_INVOICE_COUNT
  FROM AP_BATCHES_ALL AB,
       AP_INVOICES_ALL AIA
 WHERE AB.BATCH_ID = AIA.BATCH_ID
   AND EXISTS
       (SELECT 1
          FROM CUX_REIMB_INVOICE_H H
         WHERE H.BATCH_NAME = AB.BATCH_NAME
           AND H.SOURCE = 'N_HEC')
 GROUP BY AB.ORG_ID,
          AB.BATCH_ID,
          AB.BATCH_NAME
HAVING SUM(CASE WHEN AIA.SOURCE <> 'CUX_EMS_INVOICE' OR AIA.SOURCE IS NULL THEN 1 ELSE 0 END) > 0;

PROMPT ============================================================
PROMPT 7. 阻断汇总
PROMPT ============================================================
DECLARE
   L_BLOCKERS NUMBER := 0;
BEGIN
   SELECT COUNT(1)
     INTO L_BLOCKERS
     FROM ALL_OBJECTS
    WHERE OWNER = 'APPS'
      AND OBJECT_NAME IN ('CUX_PROCESS_DOC_HEC_PCK',
                          'CUX_AP_PAY_SCHED_BAK',
                          'CUX_AP_PAY_SCHED_BAK_S',
                          'CUX_HEC_DOC_PROCESS_MON_V',
                          'CUX_HEC_PAY_SCHED_RISK_V')
      AND STATUS <> 'VALID';

   SELECT L_BLOCKERS + COUNT(1)
     INTO L_BLOCKERS
     FROM ALL_ERRORS
    WHERE OWNER = 'APPS'
      AND NAME = 'CUX_PROCESS_DOC_HEC_PCK';

   SELECT L_BLOCKERS + COUNT(1)
     INTO L_BLOCKERS
     FROM (SELECT 'SNAPSHOT_STAGE' REQUIRED_COLUMN FROM DUAL UNION ALL
           SELECT 'DUE_DATE' FROM DUAL UNION ALL
           SELECT 'GROSS_AMOUNT' FROM DUAL UNION ALL
           SELECT 'AMOUNT_REMAINING' FROM DUAL UNION ALL
           SELECT 'INV_CURR_GROSS_AMOUNT' FROM DUAL UNION ALL
           SELECT 'PAYMENT_STATUS_FLAG' FROM DUAL UNION ALL
           SELECT 'HOLD_FLAG' FROM DUAL UNION ALL
           SELECT 'CHANGE_AMOUNT' FROM DUAL) R
    WHERE NOT EXISTS (SELECT 1
             FROM ALL_TAB_COLUMNS C
            WHERE C.OWNER = 'APPS'
              AND C.TABLE_NAME = 'CUX_AP_PAY_SCHED_BAK'
              AND C.COLUMN_NAME = R.REQUIRED_COLUMN);

   SELECT L_BLOCKERS + COUNT(1)
     INTO L_BLOCKERS
     FROM CUX_HEC_DOC_PROCESS_MON_V M
    WHERE M.OBJECT_VERSION_NUMBER = 2
      AND M.LAST_UPDATE_DATE < SYSDATE - TO_NUMBER('&&P_LOCK_TIMEOUT_MINUTES') / 1440;

   SELECT L_BLOCKERS + COUNT(1)
     INTO L_BLOCKERS
     FROM AP_PAYMENT_SCHEDULES_ALL APS,
          AP_INVOICES_ALL AIA
    WHERE APS.INVOICE_ID = AIA.INVOICE_ID
      AND AIA.SOURCE = 'CUX_EMS_INVOICE'
      AND (NVL(APS.GROSS_AMOUNT, 0) < 0 OR
           NVL(APS.AMOUNT_REMAINING, 0) < 0 OR
           NVL(APS.INV_CURR_GROSS_AMOUNT, 0) < 0);

   SELECT L_BLOCKERS + COUNT(1)
     INTO L_BLOCKERS
     FROM (SELECT AB.BATCH_ID
             FROM AP_BATCHES_ALL AB,
                  AP_INVOICES_ALL AIA
            WHERE AB.BATCH_ID = AIA.BATCH_ID
              AND EXISTS
                  (SELECT 1
                     FROM CUX_REIMB_INVOICE_H H
                    WHERE H.BATCH_NAME = AB.BATCH_NAME
                      AND H.SOURCE = 'N_HEC')
            GROUP BY AB.BATCH_ID
           HAVING SUM(CASE WHEN AIA.SOURCE <> 'CUX_EMS_INVOICE' OR AIA.SOURCE IS NULL THEN 1 ELSE 0 END) > 0);

   DBMS_OUTPUT.PUT_LINE('上线前阻断项数量=' || L_BLOCKERS ||
                        '，P_FAIL_ON_BLOCKER=&&P_FAIL_ON_BLOCKER');

   IF UPPER('&&P_FAIL_ON_BLOCKER') = 'Y' AND L_BLOCKERS > 0 THEN
      RAISE_APPLICATION_ERROR(-20080,
                              'HEC 单据处理包上线前阻断检查未通过，阻断项数量=' || L_BLOCKERS);
   END IF;
END;
/

EXIT;
