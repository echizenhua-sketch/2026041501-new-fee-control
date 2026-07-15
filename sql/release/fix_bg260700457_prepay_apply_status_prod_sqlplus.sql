SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 260;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT Fix PROD CUX_ERP_PREPAY_NUM_APPLY status for BG260700457
PROMPT Scope: INTERFACE_ID 120023-120029
PROMPT Rule : only when AP prepay line already exists and amount matches
PROMPT ============================================================

COLUMN TARGET_INFO FORMAT A100;
COLUMN INTERFACE_ID FORMAT 999999999;
COLUMN PREPAY_NUM FORMAT A20;
COLUMN APPLY_NUM FORMAT A20;
COLUMN INT_STATUS FORMAT A18;
COLUMN INT_CODE FORMAT A18;
COLUMN INT_MES FORMAT A90;

PROMPT ============================================================
PROMPT Target database
PROMPT ============================================================

SELECT 'GLOBAL=' || GLOBAL_NAME TARGET_INFO
  FROM GLOBAL_NAME@TO_EBS_PROD_APPS;

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
BEGIN
   -- 1.1 确认 DBLink 目标必须是 PROD，避免误修非生产数据
   SELECT GLOBAL_NAME
     INTO L_GLOBAL_NAME
     FROM GLOBAL_NAME@TO_EBS_PROD_APPS;

   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'Target DBLink is not PROD.AULDEY.COM: ' ||
                              L_GLOBAL_NAME);
   END IF;
END;
/

PROMPT ============================================================
PROMPT Before fix
PROMPT ============================================================

SELECT CPA.INTERFACE_ID,
       CPA.PREPAY_NUM,
       CPA.APPLY_NUM,
       CPA.AMOUNT,
       CPA.INT_STATUS,
       CPA.INT_CODE,
       SUBSTR(CPA.INT_MES, 1, 120) INT_MES,
       TO_CHAR(CPA.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE,
       (SELECT COUNT(*)
          FROM AP_INVOICE_LINES_ALL@TO_EBS_PROD_APPS AIL
          JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AIA
            ON AIA.INVOICE_ID = AIL.INVOICE_ID
          JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS PRE
            ON PRE.INVOICE_ID = AIL.PREPAY_INVOICE_ID
         WHERE AIA.INVOICE_NUM = CPA.APPLY_NUM
           AND PRE.INVOICE_NUM = CPA.PREPAY_NUM
           AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
           AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N'
           AND ABS(AIL.AMOUNT) = CPA.AMOUNT) AP_PREPAY_LINE_CNT
  FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY@TO_EBS_PROD_APPS CPA
 WHERE CPA.INTERFACE_ID BETWEEN 120023 AND 120029
 ORDER BY CPA.INTERFACE_ID;

PROMPT ============================================================
PROMPT Apply safe status fix
PROMPT ============================================================

DECLARE
   L_UPDATED_COUNT NUMBER := 0;
   L_SKIPPED_COUNT NUMBER := 0;
   L_AP_LINE_CNT   NUMBER;
BEGIN
   -- 2.1 仅修复：接口状态 ERROR/1011，且 AP 已存在匹配核销行
   FOR R IN (SELECT CPA.INTERFACE_ID,
                    CPA.PREPAY_NUM,
                    CPA.APPLY_NUM,
                    CPA.AMOUNT,
                    CPA.INT_STATUS,
                    CPA.INT_CODE,
                    CPA.ROWID RID
               FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY@TO_EBS_PROD_APPS CPA
              WHERE CPA.INTERFACE_ID BETWEEN 120023 AND 120029
                AND CPA.APPLY_NUM = 'BG260700457'
                AND CPA.INT_STATUS = 'ERROR'
                AND CPA.INT_CODE = '1011'
              ORDER BY CPA.INTERFACE_ID) LOOP
      SELECT COUNT(*)
        INTO L_AP_LINE_CNT
        FROM AP_INVOICE_LINES_ALL@TO_EBS_PROD_APPS AIL
        JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AIA
          ON AIA.INVOICE_ID = AIL.INVOICE_ID
        JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS PRE
          ON PRE.INVOICE_ID = AIL.PREPAY_INVOICE_ID
       WHERE AIA.INVOICE_NUM = R.APPLY_NUM
         AND PRE.INVOICE_NUM = R.PREPAY_NUM
         AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
         AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N'
         AND ABS(AIL.AMOUNT) = R.AMOUNT;

      IF L_AP_LINE_CNT = 1 THEN
         -- 2.2 AP 核销关系已存在，回写 COMPLETE，避免重复核销
         UPDATE EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY@TO_EBS_PROD_APPS CPA
            SET CPA.INT_STATUS         = 'COMPLETE',
                CPA.INT_CODE           = '1038',
                CPA.INT_MES            = SUBSTRB('标准发票' || R.APPLY_NUM ||
                                                 '与预付款发票' || R.PREPAY_NUM ||
                                                 '核销成功，标准发票验证成功；历史ERROR/1011为VALIDATE_FAILED状态机缺陷误报，已按AP核销关系修复',
                                                 1,
                                                 1000),
                CPA.LAST_UPDATE_DATE   = SYSDATE,
                CPA.LAST_UPDATED_BY    = -1,
                CPA.LAST_UPDATE_LOGIN  = -1,
                CPA.OBJECT_VERSION_NUMBER = NVL(CPA.OBJECT_VERSION_NUMBER, 1)
          WHERE CPA.ROWID = R.RID
            AND CPA.INT_STATUS = 'ERROR'
            AND CPA.INT_CODE = '1011';

         IF SQL%ROWCOUNT = 1 THEN
            L_UPDATED_COUNT := L_UPDATED_COUNT + 1;
            DBMS_OUTPUT.PUT_LINE('UPDATED INTERFACE_ID=' || R.INTERFACE_ID ||
                                 ', PREPAY_NUM=' || R.PREPAY_NUM ||
                                 ', AMOUNT=' || R.AMOUNT);
         ELSE
            L_SKIPPED_COUNT := L_SKIPPED_COUNT + 1;
            DBMS_OUTPUT.PUT_LINE('SKIP LOCK/STATUS CHANGED INTERFACE_ID=' ||
                                 R.INTERFACE_ID);
         END IF;
      ELSE
         L_SKIPPED_COUNT := L_SKIPPED_COUNT + 1;
         DBMS_OUTPUT.PUT_LINE('SKIP NO UNIQUE AP PREPAY LINE INTERFACE_ID=' ||
                              R.INTERFACE_ID || ', CNT=' || L_AP_LINE_CNT);
      END IF;
   END LOOP;

   IF L_UPDATED_COUNT <> 7 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              'Expected 7 rows updated, actual=' ||
                              L_UPDATED_COUNT || ', skipped=' ||
                              L_SKIPPED_COUNT);
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('FIX COMMITTED, UPDATED=' || L_UPDATED_COUNT ||
                        ', SKIPPED=' || L_SKIPPED_COUNT);
END;
/

PROMPT ============================================================
PROMPT After fix
PROMPT ============================================================

SELECT CPA.INTERFACE_ID,
       CPA.PREPAY_NUM,
       CPA.APPLY_NUM,
       CPA.AMOUNT,
       CPA.INT_STATUS,
       CPA.INT_CODE,
       SUBSTR(CPA.INT_MES, 1, 120) INT_MES,
       TO_CHAR(CPA.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE,
       (SELECT COUNT(*)
          FROM AP_INVOICE_LINES_ALL@TO_EBS_PROD_APPS AIL
          JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AIA
            ON AIA.INVOICE_ID = AIL.INVOICE_ID
          JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS PRE
            ON PRE.INVOICE_ID = AIL.PREPAY_INVOICE_ID
         WHERE AIA.INVOICE_NUM = CPA.APPLY_NUM
           AND PRE.INVOICE_NUM = CPA.PREPAY_NUM
           AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
           AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N'
           AND ABS(AIL.AMOUNT) = CPA.AMOUNT) AP_PREPAY_LINE_CNT
  FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY@TO_EBS_PROD_APPS CPA
 WHERE CPA.INTERFACE_ID BETWEEN 120023 AND 120029
 ORDER BY CPA.INTERFACE_ID;

PROMPT ============================================================
PROMPT Summary check
PROMPT ============================================================

SELECT CPA.INT_STATUS,
       CPA.INT_CODE,
       COUNT(*) CNT
  FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY@TO_EBS_PROD_APPS CPA
 WHERE CPA.INTERFACE_ID BETWEEN 120023 AND 120029
 GROUP BY CPA.INT_STATUS, CPA.INT_CODE
 ORDER BY CPA.INT_STATUS, CPA.INT_CODE;

EXIT;