SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
SET TRIMSPOOL ON
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT FIX PROD: N_HEC APS.ATTRIBUTE2 link + CPS INT_STATUS COMPLETED
PROMPT Scope (18 docs):
PROMPT   BG260700061 / BG260700065 / BG260700069 / BG260700498
PROMPT   BG260700552 / BG260700555 / BG260700692 / BG260700877
PROMPT   BG260701041 / BG260701238 / BG260701264 / BG260701265
PROMPT   BG260701266 / BG260701532 / BS260700020 / BS260700193
PROMPT   HL2026062924 / ZYQ2026062301
PROMPT Rules:
PROMPT   1) ONLY update AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2 (+ audit cols)
PROMPT   2) NEVER change GROSS_AMOUNT / AMOUNT_REMAINING / payments
PROMPT   3) If APS exists, set CUX_PAYMENT_SCHEDULES.INT_STATUS=COMPLETED
PROMPT      for NEW/ERROR rows of the same doc (N_HEC)
PROMPT   4) Do NOT change PAYMENT_RESULT_STATUS
PROMPT   5) Per-doc guarded updates; any mismatch aborts whole script
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_APS_UPD     NUMBER := 0;
   L_CPS_UPD     NUMBER := 0;
   L_TMP         NUMBER;
   L_ATTR2       VARCHAR2(150);
   L_GROSS       NUMBER;
   L_CNT         NUMBER;
   L_SUM         NUMBER;
   L_LIST        VARCHAR2(4000);
   L_STATUS      VARCHAR2(50);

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

   /*===============================================================
     Program Name:   FIX_NULL_ATTR2
     Purpose     :   APS.ATTRIBUTE2 is null -> set single SOURCE_ID
     Description :   only when payment_num + gross match; no amount change
   ===============================================================*/
   PROCEDURE FIX_NULL_ATTR2
   (
      P_DOC         IN VARCHAR2,
      P_INVOICE_ID  IN NUMBER,
      P_PAYMENT_NUM IN NUMBER,
      P_SOURCE_ID   IN VARCHAR2,
      P_GROSS       IN NUMBER
   ) IS
      L_RC NUMBER;
   BEGIN
      SELECT COUNT(*), MAX(APS.ATTRIBUTE2), MAX(APS.GROSS_AMOUNT)
        INTO L_CNT, L_ATTR2, L_GROSS
        FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM;

      ASSERT_TRUE(L_CNT = 1,
                  P_DOC || ' expected 1 APS row payment_num=' || P_PAYMENT_NUM ||
                  ' actual=' || L_CNT);
      ASSERT_TRUE(L_ATTR2 IS NULL,
                  P_DOC || ' APS.ATTRIBUTE2 already set=' || L_ATTR2 ||
                  ', refuse overwrite');
      ASSERT_TRUE(ROUND(NVL(L_GROSS, -1), 2) = ROUND(P_GROSS, 2),
                  P_DOC || ' APS.GROSS_AMOUNT mismatch actual=' || L_GROSS ||
                  ' expected=' || P_GROSS);

      SELECT COUNT(*)
        INTO L_CNT
        FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_DOC
         AND CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.SOURCE_ID = P_SOURCE_ID;
      ASSERT_TRUE(L_CNT = 1,
                  P_DOC || ' expected 1 CPS SOURCE_ID=' || P_SOURCE_ID ||
                  ' actual=' || L_CNT);

      UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
         SET APS.ATTRIBUTE2         = P_SOURCE_ID,
             APS.LAST_UPDATE_DATE   = SYSDATE,
             APS.LAST_UPDATED_BY    = -1,
             APS.LAST_UPDATE_LOGIN  = -1
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM
         AND APS.ATTRIBUTE2 IS NULL
         AND ROUND(NVL(APS.GROSS_AMOUNT, -1), 2) = ROUND(P_GROSS, 2);

      L_RC := SQL%ROWCOUNT;
      ASSERT_TRUE(L_RC = 1,
                  P_DOC || ' APS null-attr2 update expected 1, actual=' || L_RC);
      L_APS_UPD := L_APS_UPD + L_RC;
      LOG_LINE(P_DOC || ' APS P' || P_PAYMENT_NUM || ' ATTR2=NULL -> ' ||
               P_SOURCE_ID);
   END;

   /*===============================================================
     Program Name:   FIX_EXTEND_ATTR2
     Purpose     :   extend existing ATTR2 with missing SOURCE_IDs (dash join)
   ===============================================================*/
   PROCEDURE FIX_EXTEND_ATTR2
   (
      P_DOC         IN VARCHAR2,
      P_INVOICE_ID  IN NUMBER,
      P_PAYMENT_NUM IN NUMBER,
      P_OLD_ATTR2   IN VARCHAR2,
      P_NEW_ATTR2   IN VARCHAR2,
      P_GROSS       IN NUMBER
   ) IS
      L_RC NUMBER;
   BEGIN
      SELECT COUNT(*), MAX(APS.ATTRIBUTE2), MAX(APS.GROSS_AMOUNT)
        INTO L_CNT, L_ATTR2, L_GROSS
        FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM;

      ASSERT_TRUE(L_CNT = 1,
                  P_DOC || ' expected 1 APS row payment_num=' || P_PAYMENT_NUM ||
                  ' actual=' || L_CNT);
      ASSERT_TRUE(L_ATTR2 = P_OLD_ATTR2,
                  P_DOC || ' APS.ATTRIBUTE2 expected old=' || P_OLD_ATTR2 ||
                  ' actual=' || NVL(L_ATTR2, '<NULL>'));
      ASSERT_TRUE(ROUND(NVL(L_GROSS, -1), 2) = ROUND(P_GROSS, 2),
                  P_DOC || ' APS.GROSS_AMOUNT mismatch actual=' || L_GROSS ||
                  ' expected=' || P_GROSS);

      UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
         SET APS.ATTRIBUTE2         = P_NEW_ATTR2,
             APS.LAST_UPDATE_DATE   = SYSDATE,
             APS.LAST_UPDATED_BY    = -1,
             APS.LAST_UPDATE_LOGIN  = -1
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM
         AND APS.ATTRIBUTE2 = P_OLD_ATTR2
         AND ROUND(NVL(APS.GROSS_AMOUNT, -1), 2) = ROUND(P_GROSS, 2);

      L_RC := SQL%ROWCOUNT;
      ASSERT_TRUE(L_RC = 1,
                  P_DOC || ' APS extend-attr2 update expected 1, actual=' || L_RC);
      L_APS_UPD := L_APS_UPD + L_RC;
      LOG_LINE(P_DOC || ' APS P' || P_PAYMENT_NUM || ' ATTR2 ' || P_OLD_ATTR2 ||
               ' -> ' || P_NEW_ATTR2);
   END;

   /*===============================================================
     Program Name:   FIX_CPS_COMPLETED
     Purpose     :   APS exists => interface NEW/ERROR -> COMPLETED
     Description :   does not change PAYMENT_RESULT_STATUS
   ===============================================================*/
   PROCEDURE FIX_CPS_COMPLETED(P_DOC IN VARCHAR2) IS
      L_RC NUMBER;
   BEGIN
      -- require invoice has at least one APS
      SELECT COUNT(*)
        INTO L_CNT
        FROM AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
        JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
          ON APS.INVOICE_ID = AI.INVOICE_ID
       WHERE AI.INVOICE_NUM = P_DOC
         AND AI.CANCELLED_DATE IS NULL;
      ASSERT_TRUE(L_CNT >= 1,
                  P_DOC || ' no APS found, refuse CPS status fix');

      UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
         SET CPS.INT_STATUS            = 'COMPLETED',
             CPS.INT_MES               =
                SUBSTRB('手工修复：发票已有AP付款计划行，补齐ATTRIBUTE2链接后将接口状态置为COMPLETED；不改金额/PAYMENT_RESULT_STATUS',
                        1,
                        500),
             CPS.LAST_UPDATE_DATE      = SYSDATE,
             CPS.OBJECT_VERSION_NUMBER = NVL(CPS.OBJECT_VERSION_NUMBER, 1) + 1
       WHERE CPS.EXPENSE_DOC_NUM = P_DOC
         AND CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.INT_STATUS IN ('NEW', 'ERROR');

      L_RC := SQL%ROWCOUNT;
      L_CPS_UPD := L_CPS_UPD + L_RC;
      LOG_LINE(P_DOC || ' CPS NEW/ERROR -> COMPLETED rows=' || L_RC);
   END;

BEGIN
   -- 1. Target gate PROD only
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'Target is not PROD.AULDEY.COM/PRODCDB: ' ||
                              L_GLOBAL_NAME || '/' || L_DB_NAME);
   END IF;
   LOG_LINE('TARGET_OK=' || L_GLOBAL_NAME || '/' || L_DB_NAME);

   ------------------------------------------------------------------
   -- DOC 01 BG260700061 / 2397986
   -- P1 NULL -> 18254; CPS ERROR -> COMPLETED
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700061 -----');
   FIX_NULL_ATTR2('BG260700061', 2397986, 1, '18254', 20000);
   FIX_CPS_COMPLETED('BG260700061');

   ------------------------------------------------------------------
   -- DOC 02 BG260700065 / 2397982
   -- P1 NULL -> 18136; CPS NEW -> COMPLETED
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700065 -----');
   FIX_NULL_ATTR2('BG260700065', 2397982, 1, '18136', 104800);
   FIX_CPS_COMPLETED('BG260700065');

   ------------------------------------------------------------------
   -- DOC 03 BG260700069 / 2398502
   -- merge: P1 20480 -> 20480-20481 (329.52+2340.04=2669.56)
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700069 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          SUM(NVL(CPS.PAYMENT_AMOUNT, 0))
     INTO L_CNT, L_LIST, L_SUM
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260700069'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 2 AND L_LIST = '20480-20481' AND ROUND(L_SUM, 2) = 2669.56,
               'BG260700069 CPS list/sum mismatch list=' || L_LIST || ' sum=' || L_SUM);
   FIX_EXTEND_ATTR2('BG260700069', 2398502, 1, '20480', '20480-20481', 2669.56);
   FIX_CPS_COMPLETED('BG260700069');

   ------------------------------------------------------------------
   -- DOC 04 BG260700498 / 2398624
   -- 3 CPS same amount historical; keep all SOURCE_ID on single APS
   -- P1 23614 -> 21292-22299-23614
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700498 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          COUNT(DISTINCT ROUND(CPS.PAYMENT_AMOUNT, 2))
     INTO L_CNT, L_LIST, L_TMP
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260700498'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 3 AND L_LIST = '21292-22299-23614' AND L_TMP = 1,
               'BG260700498 CPS list mismatch list=' || L_LIST || ' cnt=' || L_CNT);
   FIX_EXTEND_ATTR2('BG260700498', 2398624, 1, '23614', '21292-22299-23614', 72299.75);
   FIX_CPS_COMPLETED('BG260700498');

   ------------------------------------------------------------------
   -- DOC 05 BG260700552 / 2398639
   -- active P2 already 42645 SUCCESS; ERROR 22303/23610 historical duplicates
   -- extend ATTR2 so all SOURCE_ID dash-match; P1 zero row untouched
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700552 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID))
     INTO L_CNT, L_LIST
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260700552'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 3 AND L_LIST = '22303-23610-42645',
               'BG260700552 CPS list mismatch list=' || L_LIST);
   -- guard zero line still NULL
   SELECT COUNT(*)
     INTO L_CNT
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2398639
      AND APS.PAYMENT_NUM = 1
      AND APS.ATTRIBUTE2 IS NULL
      AND ROUND(NVL(APS.GROSS_AMOUNT, -1), 2) = 0;
   ASSERT_TRUE(L_CNT = 1, 'BG260700552 P1 zero-line guard failed');
   FIX_EXTEND_ATTR2('BG260700552', 2398639, 2, '42645', '22303-23610-42645', 84205.34);
   FIX_CPS_COMPLETED('BG260700552');

   ------------------------------------------------------------------
   -- DOC 06 BG260700555 / 2398640
   -- same pattern as 552
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700555 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID))
     INTO L_CNT, L_LIST
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260700555'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 3 AND L_LIST = '22307-23606-42419',
               'BG260700555 CPS list mismatch list=' || L_LIST);
   SELECT COUNT(*)
     INTO L_CNT
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2398640
      AND APS.PAYMENT_NUM = 1
      AND APS.ATTRIBUTE2 IS NULL
      AND ROUND(NVL(APS.GROSS_AMOUNT, -1), 2) = 0;
   ASSERT_TRUE(L_CNT = 1, 'BG260700555 P1 zero-line guard failed');
   FIX_EXTEND_ATTR2('BG260700555', 2398640, 2, '42419', '22307-23606-42419', 73559);
   FIX_CPS_COMPLETED('BG260700555');

   ------------------------------------------------------------------
   -- DOC 07 BG260700692 / 2398931
   -- amount-map multi APS lines; P1 already 38679
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700692 -----');
   -- P1 already linked
   SELECT APS.ATTRIBUTE2
     INTO L_ATTR2
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2398931
      AND APS.PAYMENT_NUM = 1;
   ASSERT_TRUE(L_ATTR2 = '38679',
               'BG260700692 P1 ATTR2 expected 38679 actual=' || NVL(L_ATTR2, '<NULL>'));
   FIX_NULL_ATTR2('BG260700692', 2398931, 2, '38680', 2384.66);
   FIX_NULL_ATTR2('BG260700692', 2398931, 3, '38681', 36105.49);
   FIX_NULL_ATTR2('BG260700692', 2398931, 4, '38682', 3100.28);
   FIX_CPS_COMPLETED('BG260700692');

   ------------------------------------------------------------------
   -- DOC 08 BG260700877 / 2398932
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260700877 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          SUM(NVL(CPS.PAYMENT_AMOUNT, 0))
     INTO L_CNT, L_LIST, L_SUM
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260700877'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 2 AND L_LIST = '38720-38721' AND ROUND(L_SUM, 2) = 46122.24,
               'BG260700877 CPS list/sum mismatch list=' || L_LIST || ' sum=' || L_SUM);
   FIX_EXTEND_ATTR2('BG260700877', 2398932, 1, '38720', '38720-38721', 46122.24);
   FIX_CPS_COMPLETED('BG260700877');

   ------------------------------------------------------------------
   -- DOC 09 BG260701041 / 2399083
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260701041 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          SUM(NVL(CPS.PAYMENT_AMOUNT, 0))
     INTO L_CNT, L_LIST, L_SUM
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260701041'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 3 AND L_LIST = '39475-39476-39477' AND ROUND(L_SUM, 2) = 3495,
               'BG260701041 CPS list/sum mismatch list=' || L_LIST || ' sum=' || L_SUM);
   FIX_EXTEND_ATTR2('BG260701041', 2399083, 1, '39475', '39475-39476-39477', 3495);
   FIX_CPS_COMPLETED('BG260701041');

   ------------------------------------------------------------------
   -- DOC 10 BG260701238 / 2399105
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260701238 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          SUM(NVL(CPS.PAYMENT_AMOUNT, 0))
     INTO L_CNT, L_LIST, L_SUM
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260701238'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 3 AND L_LIST = '45144-45145-45146' AND ROUND(L_SUM, 2) = 1150,
               'BG260701238 CPS list/sum mismatch list=' || L_LIST || ' sum=' || L_SUM);
   FIX_EXTEND_ATTR2('BG260701238', 2399105, 1, '45144', '45144-45145-45146', 1150);
   FIX_CPS_COMPLETED('BG260701238');

   ------------------------------------------------------------------
   -- DOC 11-13 single NULL attr2 large amount unpaid
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260701264 -----');
   FIX_NULL_ATTR2('BG260701264', 2399112, 1, '45196', 10000000);
   FIX_CPS_COMPLETED('BG260701264');

   LOG_LINE('----- DOC BG260701265 -----');
   FIX_NULL_ATTR2('BG260701265', 2399113, 1, '45208', 20000000);
   FIX_CPS_COMPLETED('BG260701265');

   LOG_LINE('----- DOC BG260701266 -----');
   FIX_NULL_ATTR2('BG260701266', 2399114, 1, '45204', 5000000);
   FIX_CPS_COMPLETED('BG260701266');

   ------------------------------------------------------------------
   -- DOC 14 BG260701532 / 2400470
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BG260701532 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          SUM(NVL(CPS.PAYMENT_AMOUNT, 0))
     INTO L_CNT, L_LIST, L_SUM
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260701532'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 2 AND L_LIST = '50826-50827' AND ROUND(L_SUM, 2) = 2330,
               'BG260701532 CPS list/sum mismatch list=' || L_LIST || ' sum=' || L_SUM);
   FIX_EXTEND_ATTR2('BG260701532', 2400470, 1, '50826', '50826-50827', 2330);
   FIX_CPS_COMPLETED('BG260701532');

   ------------------------------------------------------------------
   -- DOC 15 BS260700020 / 2398960 only P2 exists
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BS260700020 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          SUM(NVL(CPS.PAYMENT_AMOUNT, 0))
     INTO L_CNT, L_LIST, L_SUM
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BS260700020'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 2 AND L_LIST = '36085-36087' AND ROUND(L_SUM, 2) = 11562.96,
               'BS260700020 CPS list/sum mismatch list=' || L_LIST || ' sum=' || L_SUM);
   FIX_EXTEND_ATTR2('BS260700020', 2398960, 2, '36087', '36085-36087', 11562.96);
   FIX_CPS_COMPLETED('BS260700020');

   ------------------------------------------------------------------
   -- DOC 16 BS260700193 / 2398975
   -- 38762 historical same amount as 40085; extend link
   ------------------------------------------------------------------
   LOG_LINE('----- DOC BS260700193 -----');
   SELECT COUNT(*),
          LISTAGG(CPS.SOURCE_ID, '-') WITHIN GROUP(ORDER BY TO_NUMBER(CPS.SOURCE_ID)),
          COUNT(DISTINCT ROUND(CPS.PAYMENT_AMOUNT, 2))
     INTO L_CNT, L_LIST, L_TMP
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BS260700193'
      AND CPS.SOURCE_CODE = 'N_HEC';
   ASSERT_TRUE(L_CNT = 2 AND L_LIST = '38762-40085' AND L_TMP = 1,
               'BS260700193 CPS list mismatch list=' || L_LIST);
   FIX_EXTEND_ATTR2('BS260700193', 2398975, 1, '40085', '38762-40085', 2000);
   FIX_CPS_COMPLETED('BS260700193');

   ------------------------------------------------------------------
   -- DOC 17 HL2026062924 / 2397297
   ------------------------------------------------------------------
   LOG_LINE('----- DOC HL2026062924 -----');
   FIX_NULL_ATTR2('HL2026062924', 2397297, 1, '41006', 2940);
   FIX_CPS_COMPLETED('HL2026062924');

   ------------------------------------------------------------------
   -- DOC 18 ZYQ2026062301 / 2395757
   ------------------------------------------------------------------
   LOG_LINE('----- DOC ZYQ2026062301 -----');
   FIX_NULL_ATTR2('ZYQ2026062301', 2395757, 1, '48033', 3534.87);
   FIX_CPS_COMPLETED('ZYQ2026062301');

   ------------------------------------------------------------------
   -- Final verify: planned docs unlinked count must be 0
   ------------------------------------------------------------------
   SELECT COUNT(*)
     INTO L_CNT
     FROM (
           SELECT CPS.INTERFACE_ID
             FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
             JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
               ON AI.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
              AND AI.CANCELLED_DATE IS NULL
             JOIN HR_OPERATING_UNITS@TO_EBS_PROD_APPS HOU
               ON HOU.ORGANIZATION_ID = AI.ORG_ID
              AND TO_CHAR(HOU.SHORT_CODE) = TO_CHAR(CPS.ORG_ID)
             JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
               ON APS.INVOICE_ID = AI.INVOICE_ID
            WHERE CPS.SOURCE_CODE = 'N_HEC'
              AND CPS.SOURCE_ID IS NOT NULL
              AND CPS.EXPENSE_DOC_NUM IN
                  ('BG260700061', 'BG260700065', 'BG260700069', 'BG260700498',
                   'BG260700552', 'BG260700555', 'BG260700692', 'BG260700877',
                   'BG260701041', 'BG260701238', 'BG260701264', 'BG260701265',
                   'BG260701266', 'BG260701532', 'BS260700020', 'BS260700193',
                   'HL2026062924', 'ZYQ2026062301')
            GROUP BY CPS.INTERFACE_ID
           HAVING MAX(CASE
                         WHEN APS.ATTRIBUTE2 = CPS.SOURCE_ID
                           OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                           OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                           OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID THEN
                          1
                         ELSE
                          0
                       END) = 0
          );
   ASSERT_TRUE(L_CNT = 0,
               'Post verify still has unlinked CPS rows among planned docs, count=' ||
               L_CNT);

   SELECT COUNT(*)
     INTO L_CNT
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.INT_STATUS IN ('NEW', 'ERROR')
      AND CPS.EXPENSE_DOC_NUM IN
          ('BG260700061', 'BG260700065', 'BG260700069', 'BG260700498',
           'BG260700552', 'BG260700555', 'BG260700692', 'BG260700877',
           'BG260701041', 'BG260701238', 'BG260701264', 'BG260701265',
           'BG260701266', 'BG260701532', 'BS260700020', 'BS260700193',
           'HL2026062924', 'ZYQ2026062301');
   ASSERT_TRUE(L_CNT = 0,
               'Post verify still has NEW/ERROR CPS among planned docs, count=' ||
               L_CNT);

   COMMIT;
   LOG_LINE('FIX_COMMITTED APS_UPD=' || L_APS_UPD || ' CPS_STATUS_UPD=' || L_CPS_UPD);
END;
/

PROMPT ===== AFTER: APS snapshot for 18 docs =====
SELECT AI.INVOICE_NUM,
       AI.INVOICE_ID,
       APS.PAYMENT_NUM,
       NVL(APS.ATTRIBUTE2, '<NULL>') ATTR2,
       APS.GROSS_AMOUNT
  FROM AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
  JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    ON APS.INVOICE_ID = AI.INVOICE_ID
 WHERE AI.CANCELLED_DATE IS NULL
   AND AI.INVOICE_NUM IN
       ('BG260700061', 'BG260700065', 'BG260700069', 'BG260700498',
        'BG260700552', 'BG260700555', 'BG260700692', 'BG260700877',
        'BG260701041', 'BG260701238', 'BG260701264', 'BG260701265',
        'BG260701266', 'BG260701532', 'BS260700020', 'BS260700193',
        'HL2026062924', 'ZYQ2026062301')
 ORDER BY AI.INVOICE_NUM, APS.PAYMENT_NUM;

PROMPT ===== AFTER: CPS status for 18 docs =====
SELECT CPS.EXPENSE_DOC_NUM,
       CPS.INTERFACE_ID,
       CPS.SOURCE_ID,
       CPS.INT_STATUS,
       NVL(CPS.PAYMENT_RESULT_STATUS, 'NULL') PAY_RESULT
  FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM IN
       ('BG260700061', 'BG260700065', 'BG260700069', 'BG260700498',
        'BG260700552', 'BG260700555', 'BG260700692', 'BG260700877',
        'BG260701041', 'BG260701238', 'BG260701264', 'BG260701265',
        'BG260701266', 'BG260701532', 'BS260700020', 'BS260700193',
        'HL2026062924', 'ZYQ2026062301')
 ORDER BY CPS.EXPENSE_DOC_NUM, CPS.INTERFACE_ID;

PROMPT ===== AFTER: unlinked count among planned docs (expect 0) =====
SELECT COUNT(*) REMAIN_UNLINKED
  FROM (
        SELECT CPS.INTERFACE_ID
          FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
          JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
            ON AI.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
           AND AI.CANCELLED_DATE IS NULL
          JOIN HR_OPERATING_UNITS@TO_EBS_PROD_APPS HOU
            ON HOU.ORGANIZATION_ID = AI.ORG_ID
           AND TO_CHAR(HOU.SHORT_CODE) = TO_CHAR(CPS.ORG_ID)
          JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
            ON APS.INVOICE_ID = AI.INVOICE_ID
         WHERE CPS.SOURCE_CODE = 'N_HEC'
           AND CPS.SOURCE_ID IS NOT NULL
           AND CPS.EXPENSE_DOC_NUM IN
               ('BG260700061', 'BG260700065', 'BG260700069', 'BG260700498',
                'BG260700552', 'BG260700555', 'BG260700692', 'BG260700877',
                'BG260701041', 'BG260701238', 'BG260701264', 'BG260701265',
                'BG260701266', 'BG260701532', 'BS260700020', 'BS260700193',
                'HL2026062924', 'ZYQ2026062301')
         GROUP BY CPS.INTERFACE_ID
        HAVING MAX(CASE
                      WHEN APS.ATTRIBUTE2 = CPS.SOURCE_ID
                        OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                        OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                        OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID THEN
                       1
                      ELSE
                       0
                    END) = 0
       );

PROMPT ============================================================
PROMPT Next (optional, only if payment not yet SUCCESS and already paid):
PROMPT   re-submit concurrent CUX_HEC付款结果回传给费控 by doc
PROMPT Docs already SUCCESS need no re-push for payment result.
PROMPT Docs only linked for schedule (unpaid / no SUCCESS) stay ready for later push.
PROMPT ============================================================

EXIT;