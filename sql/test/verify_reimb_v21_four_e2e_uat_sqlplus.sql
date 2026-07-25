-- ============================================================================
-- V2.1 UAT e2e: T1 / T-null / T-cnt0 / T2
-- PO=CG2604030006 ITEM=654112 ORG company=100 (OU 152)
-- POS_AVAIL live ~1728, BILLED=0 (probed 2026-07-24)
-- ============================================================================
SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK OFF
SET VERIFY OFF
WHENEVER OSERROR EXIT FAILURE
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT V2.1 four-case e2e T1/T-null/T-cnt0/T2
PROMPT ============================================================

SELECT SYS_CONTEXT('USERENV','DB_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','SERVICE_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','CURRENT_USER') AS ENV_INFO
  FROM DUAL;

COLUMN OBJECT_TYPE FORMAT A15
COLUMN STATUS FORMAT A10
SELECT OBJECT_TYPE, STATUS, TO_CHAR(LAST_DDL_TIME,'YYYY-MM-DD HH24:MI:SS') LAST_DDL
  FROM USER_OBJECTS
 WHERE OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
 ORDER BY 1;

DECLARE
   C_COMPANY        CONSTANT NUMBER := 100;   -- SHORT_CODE → OU 152
   C_OU             CONSTANT NUMBER := 152;
   -- 样本 PO / 物料 / 单价 / 接收窗：T1 与 T-null 会真实占用可开票额度，
   -- 反复执行会把样本耗尽（V2.2 预检扣在途预占后表现为正行 skip）。
   -- 额度用尽时脚本会 SKIP 并提示，此时换一组未被占用的 PO+ITEM 即可继续回归。
   -- 2026-07-25 换用 RE20260519080489/466055（单 RT 1000 件、BILLED=0、无 CUX 预占）；
   -- 原样本 CG2604030006/654112 的可开票额度已被 07-24 与 07-25 多轮测试占满。
   C_PO             CONSTANT VARCHAR2(30) := 'RE20260519080489';
   C_ITEM           CONSTANT VARCHAR2(40) := '466055';
   C_UNIT_PRICE     CONSTANT NUMBER := 6.402585;
   C_RCV_START      CONSTANT DATE := DATE '2026-05-19';
   C_RCV_END        CONSTANT DATE := DATE '2026-05-19';
   C_VENDOR_ID      CONSTANT NUMBER := 319621;
   C_VENDOR_SITE_ID CONSTANT NUMBER := 16821;
   C_VENDOR_NUM     CONSTANT VARCHAR2(30) := '104130';
   C_VENDOR_NAME    CONSTANT VARCHAR2(240) := '广东奥飞实业有限公司(制造)';
   C_VENDOR_SITE    CONSTANT VARCHAR2(30) := '国内营销';
   C_CURRENCY       CONSTANT VARCHAR2(10) := 'CNY';
   C_GROUP_ID       CONSTANT VARCHAR2(50) := '10004020';
   C_SEG1           CONSTANT VARCHAR2(25) := '100';
   C_SEG2           CONSTANT VARCHAR2(25) := '0';
   C_SEG3           CONSTANT VARCHAR2(25) := '22210101';

   L_TS             VARCHAR2(20) := TO_CHAR(SYSDATE, 'MMDDHH24MISS');
   L_PASS           NUMBER := 0;
   L_FAIL           NUMBER := 0;
   L_SRC_CNT        NUMBER;
   L_HEAD_ID        NUMBER;
   L_RETCODE        VARCHAR2(50);
   L_ERRBUF         VARCHAR2(4000);
   L_INT_STATUS     VARCHAR2(50);
   L_INT_CODE       VARCHAR2(50);
   L_INT_MES        VARCHAR2(1000);
   L_L1_STATUS      VARCHAR2(50);
   L_L1_MSG         VARCHAR2(1000);
   L_L2_STATUS      VARCHAR2(50);
   L_L2_MSG         VARCHAR2(1000);
   L_AP_CNT         NUMBER;
   L_AP_ID          NUMBER;
   L_AP_TYPE        VARCHAR2(25);
   L_AP_QTY         NUMBER;
   L_N              NUMBER := 100;
   L_AMT_POS        NUMBER;
   L_AMT_NEG        NUMBER;
   L_NUM            VARCHAR2(50);
   L_SKIP           NUMBER := 0;

   -- 前置额度校验：样本被反复占用后额度会耗尽，需按 V2.2 口径算净可开票量
   L_POS_RESERVABLE NUMBER;
   L_T1_RUNNABLE    BOOLEAN;
   L_T2_POS         NUMBER;   -- T2 正向申报量（按样本额度动态放大）
   L_T2_NEG         NUMBER;   -- T2 负向申报量（必然超过可用合计）
   L_NET_RCVD       NUMBER;
   L_RCVD_TXN       NUMBER;
   L_CORR_TXN       NUMBER;
   L_RTV_TXN        NUMBER;
   L_BILLED_TXN     NUMBER;
   -- GET_QUANTITIES 的其余 OUT 参数占位，本脚本不使用
   L_G1 NUMBER; L_G2 NUMBER; L_G3 NUMBER; L_G4 NUMBER; L_G5 NUMBER;
   L_G6 NUMBER; L_G7 NUMBER; L_G8 NUMBER; L_G9 NUMBER;
   L_H1 NUMBER; L_H2 NUMBER; L_H5 NUMBER; L_H8 NUMBER; L_H9 NUMBER;

   PROCEDURE LOG(P_MSG VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(P_MSG);
   END;

   PROCEDURE ASSERT_TRUE(P_COND BOOLEAN, P_MSG VARCHAR2) IS
   BEGIN
      IF P_COND THEN
         L_PASS := L_PASS + 1;
         LOG('[PASS] ' || P_MSG);
      ELSE
         L_FAIL := L_FAIL + 1;
         LOG('[FAIL] ' || P_MSG);
      END IF;
   END;

   -- 样本额度不足等环境前提不满足时记 SKIP，不计入 FAIL，避免掩盖真实回归
   PROCEDURE ASSERT_SKIP(P_MSG VARCHAR2) IS
   BEGIN
      L_SKIP := L_SKIP + 1;
      LOG('[SKIP] ' || P_MSG);
   END;

   PROCEDURE SEED_AND_RUN(
      P_CASE_ID      IN VARCHAR2,
      P_INVOICE_NUM  IN VARCHAR2,
      P_LINE1_MATCH  IN NUMBER,   -- NULL = unlimited pos
      P_LINE1_AMT    IN NUMBER,
      P_LINE2_MATCH  IN NUMBER,   -- NULL = no second line
      P_LINE2_AMT    IN NUMBER,
      P_LINE2_PO     IN VARCHAR2 DEFAULT NULL,  -- override PO on line2
      P_LINE2_ITEM   IN VARCHAR2 DEFAULT NULL,
      P_RCV_START    IN DATE DEFAULT C_RCV_START,
      P_RCV_END      IN DATE DEFAULT C_RCV_END,
      X_HEAD_ID      OUT NUMBER,
      X_RETCODE      OUT VARCHAR2,
      X_ERRBUF       OUT VARCHAR2,
      X_INT_STATUS   OUT VARCHAR2,
      X_INT_CODE     OUT VARCHAR2,
      X_INT_MES      OUT VARCHAR2,
      X_L1_STATUS    OUT VARCHAR2,
      X_L1_MSG       OUT VARCHAR2,
      X_L2_STATUS    OUT VARCHAR2,
      X_L2_MSG       OUT VARCHAR2,
      X_AP_CNT       OUT NUMBER,
      X_AP_ID        OUT NUMBER,
      X_AP_TYPE      OUT VARCHAR2,
      X_AP_QTY_SUM   OUT NUMBER
   ) IS
      L_LINE1_ID NUMBER;
      L_LINE2_ID NUMBER;
      L_PS_ID    NUMBER;
      L_HEAD_AMT NUMBER;
   BEGIN
      X_L1_STATUS := NULL; X_L1_MSG := NULL;
      X_L2_STATUS := NULL; X_L2_MSG := NULL;
      X_AP_CNT := 0; X_AP_ID := NULL; X_AP_TYPE := NULL; X_AP_QTY_SUM := NULL;

      SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL INTO X_HEAD_ID FROM DUAL;
      SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE1_ID FROM DUAL;
      IF P_LINE2_MATCH IS NOT NULL OR P_LINE2_AMT IS NOT NULL THEN
         SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE2_ID FROM DUAL;
      END IF;
      SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_PS_ID FROM DUAL;

      L_HEAD_AMT := NVL(P_LINE1_AMT, 0) + NVL(P_LINE2_AMT, 0);

      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
         (INVOICE_INTERFACE_ID, INVOICE_NUM, INVOICE_TYPE_LOOKUP_CODE, BATCH_NAME,
          ORG_ID, INVOICE_DATE, GL_DATE,
          VENDOR_ID, VENDOR_NUM, VENDOR_NAME, VENDOR_SITE_ID, VENDOR_SITE_CODE,
          ENTERED_AMOUNT, ENTERED_CURRENCY_CODE, DESCRIPTION,
          LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY, GROUP_ID, EMS_INVOICE_ID, EMS_INVOICE_NUM,
          INT_STATUS, SOURCE, SOURCE_ID, OBJECT_VERSION_NUMBER,
          RECEIVE_START_DATE, RECEIVE_END_DATE, ATTRIBUTE1, PROXY_USER)
      VALUES
         (X_HEAD_ID, P_INVOICE_NUM, 'STANDARD', NULL,
          C_COMPANY, TRUNC(SYSDATE), TRUNC(SYSDATE),
          C_VENDOR_ID, C_VENDOR_NUM, C_VENDOR_NAME, C_VENDOR_SITE_ID, C_VENDOR_SITE,
          L_HEAD_AMT, C_CURRENCY, 'V2.1 e2e ' || P_CASE_ID || ' ' || P_INVOICE_NUM,
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), C_GROUP_ID, X_HEAD_ID, P_INVOICE_NUM,
          'NEW', 'N_HEC', TO_CHAR(X_HEAD_ID), 1,
          P_RCV_START, P_RCV_END, '对公支付单', 'N_HEC');

      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
         (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
          LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
          SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
          SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
      VALUES
         (X_HEAD_ID, L_LINE1_ID, 1, P_CASE_ID || ' L1', P_LINE1_AMT,
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
          C_SEG1, C_SEG2, C_SEG3, '0', '0', '0', '0',
          P_INVOICE_NUM || '-1', C_PO, C_ITEM, P_LINE1_MATCH, 'NEW');

      IF L_LINE2_ID IS NOT NULL THEN
         INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
            (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
             LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
             SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
             SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
         VALUES
            (X_HEAD_ID, L_LINE2_ID, 2, P_CASE_ID || ' L2', P_LINE2_AMT,
             SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
             C_SEG1, C_SEG2, C_SEG3, '0', '0', '0', '0',
             P_INVOICE_NUM || '-2',
             NVL(P_LINE2_PO, C_PO), NVL(P_LINE2_ITEM, C_ITEM), P_LINE2_MATCH, 'NEW');
      END IF;

      INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
         (INTERFACE_ID, EXPENSE_DOC_NUM, DESCRIPTION, CURRENCY_CODE, DUE_DATE,
          GROSS_AMOUNT, PAYMENT_AMOUNT, FROZEN_FLAG, UPDATE_FLAG, INT_STATUS,
          PAYMENT_PRIORITY, CREATION_DATE, LAST_UPDATE_DATE,
          VENDOR_ID, ORG_ID, VENDOR_SITE_ID, SOURCE_ID, OBJECT_VERSION_NUMBER, SOURCE_CODE)
      VALUES
         (L_PS_ID, P_INVOICE_NUM, 'V2.1 e2e PS ' || P_CASE_ID, C_CURRENCY, TRUNC(SYSDATE),
          L_HEAD_AMT, L_HEAD_AMT, 'N', 'N', 'NEW',
          99, SYSDATE, SYSDATE,
          C_VENDOR_ID, C_COMPANY, C_VENDOR_SITE_ID, TO_CHAR(L_PS_ID), 1, 'N_HEC');

      COMMIT;

      APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(
         ERRBUF         => X_ERRBUF,
         RETCODE        => X_RETCODE,
         P_COMPANY_CODE => TO_CHAR(C_COMPANY),
         P_BATCH_NAME   => NULL,
         P_GROUP_ID     => C_GROUP_ID,
         P_INVOICE_NUM  => P_INVOICE_NUM);

      SELECT H.INT_STATUS, H.INT_CODE, SUBSTRB(H.INT_MES, 1, 1000)
        INTO X_INT_STATUS, X_INT_CODE, X_INT_MES
        FROM CUX_REIMB_INVOICE_H H
       WHERE H.INVOICE_INTERFACE_ID = X_HEAD_ID;

      SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 500)
        INTO X_L1_STATUS, X_L1_MSG
        FROM CUX_REIMB_INVOICE_L L
       WHERE L.INVOICE_LINE_ID = L_LINE1_ID;

      IF L_LINE2_ID IS NOT NULL THEN
         SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 500)
           INTO X_L2_STATUS, X_L2_MSG
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_LINE_ID = L_LINE2_ID;
      END IF;

      SELECT COUNT(*), MAX(AIA.INVOICE_ID), MAX(AIA.INVOICE_TYPE_LOOKUP_CODE)
        INTO X_AP_CNT, X_AP_ID, X_AP_TYPE
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_NUM = P_INVOICE_NUM
          OR AIA.INVOICE_NUM LIKE P_INVOICE_NUM || '-%';

      IF X_AP_ID IS NOT NULL THEN
         SELECT NVL(SUM(NVL(AIL.QUANTITY_INVOICED, 0)), 0)
           INTO X_AP_QTY_SUM
           FROM AP_INVOICE_LINES_ALL AIL
          WHERE AIL.INVOICE_ID = X_AP_ID
            AND NVL(AIL.CANCELLED_FLAG, 'N') = 'N'
            AND AIL.LINE_TYPE_LOOKUP_CODE = 'ITEM'
            AND AIL.RCV_TRANSACTION_ID IS NOT NULL;
      END IF;

      LOG('--- ' || P_CASE_ID || ' num=' || P_INVOICE_NUM ||
          ' HEAD=' || X_HEAD_ID ||
          ' RET=' || NVL(X_RETCODE, 'NULL') ||
          ' INT=' || NVL(X_INT_STATUS, 'NULL') ||
          '/' || NVL(X_INT_CODE, 'NULL') ||
          ' AP_CNT=' || X_AP_CNT ||
          ' AP_ID=' || NVL(TO_CHAR(X_AP_ID), 'NULL') ||
          ' AP_TYPE=' || NVL(X_AP_TYPE, 'NULL') ||
          ' AP_QTY=' || NVL(TO_CHAR(X_AP_QTY_SUM), 'NULL'));
      LOG('    INT_MES=' || SUBSTRB(NVL(X_INT_MES, 'NULL'), 1, 300));
      LOG('    L1=' || NVL(X_L1_STATUS, 'NULL') || ' ' || SUBSTRB(NVL(X_L1_MSG, ''), 1, 160));
      IF L_LINE2_ID IS NOT NULL THEN
         LOG('    L2=' || NVL(X_L2_STATUS, 'NULL') || ' ' || SUBSTRB(NVL(X_L2_MSG, ''), 1, 160));
      END IF;
   END SEED_AND_RUN;

   BEGIN
   LOG('TS=' || L_TS || ' N=' || L_N || ' unit=' || C_UNIT_PRICE);
   L_AMT_POS := ROUND(L_N * C_UNIT_PRICE, 2);
   L_AMT_NEG := ROUND((-1) * L_N * C_UNIT_PRICE, 2);

   -- ------------------------------------------------------------------
   -- Static: V2.1 negative COUNT=0 branch present
   -- ------------------------------------------------------------------
   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND (UPPER(TEXT) LIKE '%UNLIMITED_POS%'
           OR TEXT LIKE '%负向禁止跳过%'
           OR TEXT LIKE '%V2.1%');
   ASSERT_TRUE(L_SRC_CNT >= 5, 'STATIC V2.1 keywords in package body, cnt=' || L_SRC_CNT);

   -- ------------------------------------------------------------------
   -- Precondition: T1 需要样本 PO+ITEM 上仍有"扣除在途预占后"的净可开票量 >= N。
   -- 该样本被本脚本和第二批脚本反复占用，额度会逐轮减少；额度不足时 T1 的正行
   -- 必然 skip（属正确行为），此时应 SKIP 而不是报 FAIL 掩盖真实回归。
   -- 净可开票量口径与 PRECHECK_NEGATIVE_PO_MATCH V2.2 一致：
   --   标准 API 可开票净量 - CUX 同向正预占（GET_PO_RCV_OCCUPIED_QTY）。
   -- ------------------------------------------------------------------
   L_POS_RESERVABLE := 0;
   FOR R_RT IN (SELECT RT.TRANSACTION_ID RT_ID, PS.RECEIPT_REQUIRED_FLAG
                  FROM RCV_TRANSACTIONS RT, RCV_SHIPMENT_HEADERS SH, PO_HEADERS_ALL PH,
                       PO.PO_LINES_ALL PL, PO_LINE_LOCATIONS_ALL PS,
                       MTL_SYSTEM_ITEMS_B MSI, MTL_PARAMETERS MP
                 WHERE RT.SHIPMENT_HEADER_ID = SH.SHIPMENT_HEADER_ID
                   AND RT.PO_HEADER_ID = PH.PO_HEADER_ID
                   AND RT.PO_LINE_ID = PL.PO_LINE_ID
                   AND RT.PO_LINE_LOCATION_ID = PS.LINE_LOCATION_ID
                   AND MSI.INVENTORY_ITEM_ID =
                       CASE WHEN PL.LINE_TYPE_ID = 1020 THEN
                          NVL(PL.ITEM_ID,
                              CASE WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$')
                                   THEN TO_NUMBER(TRIM(PL.ATTRIBUTE7)) END)
                       ELSE PL.ITEM_ID END
                   AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
                   AND MSI.ORGANIZATION_ID = MP.MASTER_ORGANIZATION_ID
                   AND RT.TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')
                   AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
                   AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
                   AND PS.APPROVED_FLAG = 'Y'
                   AND NVL(PH.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'FINALLY CLOSED')
                   AND NVL(PS.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'CLOSED FOR INVOICE', 'FINALLY CLOSED')
                   AND NVL(PS.MATCHING_BASIS, 'QUANTITY') = 'QUANTITY'
                   AND RT.CURRENCY_CODE = C_CURRENCY
                   AND PH.SEGMENT1 = C_PO
                   AND MSI.SEGMENT1 = C_ITEM
                   AND PH.ORG_ID = C_OU
                   AND RT.VENDOR_ID = C_VENDOR_ID
                   AND RT.VENDOR_SITE_ID = C_VENDOR_SITE_ID
                   AND TRUNC(RT.TRANSACTION_DATE) BETWEEN C_RCV_START AND C_RCV_END)
   LOOP
      -- 用标准 API 取净可开票量：RCV_TRANSACTIONS.QUANTITY_BILLED 与 API 口径可能不一致，
      -- 必须与包内 GET_RCV_INVOICE_QTY 走同一 API，否则前置判断会偏大。
      MO_GLOBAL.SET_POLICY_CONTEXT('S', C_OU);
      MO_GLOBAL.INIT('SQLAP');
      RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(
         R_RT.RT_ID,
         L_G1, L_G2, L_G3, L_G4, L_G5, L_G6, L_G7, L_G8, L_G9,
         L_H1, L_H2, L_RCVD_TXN, L_CORR_TXN, L_H5, L_RTV_TXN, L_BILLED_TXN, L_H8, L_H9);
      L_NET_RCVD := NVL(L_RCVD_TXN, 0) + NVL(L_CORR_TXN, 0) - NVL(L_RTV_TXN, 0);
      IF NVL(R_RT.RECEIPT_REQUIRED_FLAG, 'N') = 'N'
         AND NVL(L_RCVD_TXN, 0) + NVL(L_CORR_TXN, 0) = 0 THEN
         L_NET_RCVD := 0;
      END IF;
      L_POS_RESERVABLE := L_POS_RESERVABLE +
                          GREATEST(L_NET_RCVD - NVL(L_BILLED_TXN, 0) -
                                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(R_RT.RT_ID, 'P'),
                                   0);
   END LOOP;
   LOG('PRE T1 net positive reservable on ' || C_PO || '/' || C_ITEM || ' = ' || L_POS_RESERVABLE ||
       ' (need >= ' || L_N || ')');

   IF L_POS_RESERVABLE < L_N THEN
      ASSERT_SKIP('T1/T-null skipped: sample PO ' || C_PO || '/' || C_ITEM ||
                  ' has only ' || L_POS_RESERVABLE || ' reservable qty left (need ' || L_N ||
                  '). Positive line would legitimately skip. Free reservations or pick a fresh PO.');
      L_T1_RUNNABLE := FALSE;
   ELSE
      L_T1_RUNNABLE := TRUE;
   END IF;

   -- ------------------------------------------------------------------
   -- T1: same invoice +N/-N, POS_AVAIL>=N, billed=0 → COMPLETE, AP, net qty ~0
   -- ------------------------------------------------------------------
  IF L_T1_RUNNABLE THEN
   L_NUM := 'UAT_V21_T1_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T1',
      P_INVOICE_NUM => L_NUM,
      P_LINE1_MATCH => L_N,
      P_LINE1_AMT   => L_AMT_POS,
      P_LINE2_MATCH => -L_N,
      P_LINE2_AMT   => L_AMT_NEG,
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') IN ('COMPLETE', 'IMPORT_SUCCESS', 'VALIDATE_FAILED'),
               'T1 head status complete-ish, actual=' || NVL(L_INT_STATUS, 'NULL') ||
               ' code=' || NVL(L_INT_CODE, 'NULL'));
   ASSERT_TRUE(NVL(L_INT_CODE, '#') NOT IN ('1045', '1046', '1047'),
               'T1 should not be 1045/46/47, code=' || NVL(L_INT_CODE, 'NULL'));
   ASSERT_TRUE(NVL(L_L1_STATUS, '#') = 'COMPLETE',
               'T1 L1 COMPLETE, actual=' || NVL(L_L1_STATUS, 'NULL'));
   ASSERT_TRUE(NVL(L_L2_STATUS, '#') = 'COMPLETE',
               'T1 L2 COMPLETE, actual=' || NVL(L_L2_STATUS, 'NULL') ||
               ' msg=' || NVL(L_L2_MSG, ''));
   ASSERT_TRUE(L_AP_CNT > 0 AND L_AP_ID IS NOT NULL,
               'T1 AP generated, cnt=' || L_AP_CNT);
   ASSERT_TRUE(NVL(L_AP_TYPE, '#') = 'MIXED',
               'T1 AP type MIXED, actual=' || NVL(L_AP_TYPE, 'NULL'));
   -- net qty on RCV item lines should be near 0 (+N-N)
   ASSERT_TRUE(ABS(NVL(L_AP_QTY, -999)) < 0.0001,
               'T1 AP item qty net ~0, actual=' || NVL(TO_CHAR(L_AP_QTY), 'NULL'));

   -- ------------------------------------------------------------------
   -- T-null: MATCH null positive + negative → POS_EFF=POS_AVAIL, succeed
   -- ------------------------------------------------------------------
   L_NUM := 'UAT_V21_TN_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T-null',
      P_INVOICE_NUM => L_NUM,
      P_LINE1_MATCH => NULL,          -- unlimited pos
      P_LINE1_AMT   => L_AMT_POS,     -- head amount for pay schedule; match may open more
      P_LINE2_MATCH => -L_N,
      P_LINE2_AMT   => L_AMT_NEG,
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_CODE, '#') <> '1045',
               'T-null must not false-fail 1045 on null pos, code=' || NVL(L_INT_CODE, 'NULL') ||
               ' mes=' || SUBSTRB(NVL(L_INT_MES, ''), 1, 120));
   ASSERT_TRUE(NVL(L_INT_STATUS, '#') IN ('COMPLETE', 'IMPORT_SUCCESS', 'VALIDATE_FAILED'),
               'T-null head complete-ish, actual=' || NVL(L_INT_STATUS, 'NULL'));
   ASSERT_TRUE(NVL(L_L2_STATUS, '#') = 'COMPLETE',
               'T-null L2(neg) COMPLETE, actual=' || NVL(L_L2_STATUS, 'NULL') ||
               ' msg=' || NVL(L_L2_MSG, ''));
   ASSERT_TRUE(L_AP_CNT > 0,
               'T-null AP generated, cnt=' || L_AP_CNT);
  END IF;

   -- ------------------------------------------------------------------
   -- T-cnt0: negative line with item that has zero candidates → 1045 precheck
   --         + static branch for process-time 1047 already checked above.
   --         Runtime race (candidates vanish after precheck) not injectable;
   --         empty candidate at process is sealed by source assert.
   -- ------------------------------------------------------------------
   L_NUM := 'UAT_V21_TC0_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T-cnt0',
      P_INVOICE_NUM => L_NUM,
      P_LINE1_MATCH => -50,
      P_LINE1_AMT   => ROUND(-50 * C_UNIT_PRICE, 2),
      P_LINE2_MATCH => NULL,
      P_LINE2_AMT   => NULL,
      P_LINE2_PO    => NULL,
      P_LINE2_ITEM  => NULL,
      -- keep same PO but force empty window so no RTs
      P_RCV_START   => DATE '2099-01-01',
      P_RCV_END     => DATE '2099-01-31',
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR',
               'T-cnt0 head ERROR, actual=' || NVL(L_INT_STATUS, 'NULL'));
   -- empty candidates fail at precheck 1045 (or 1047 if ever reached process)
   ASSERT_TRUE(NVL(L_INT_CODE, '#') IN ('1045', '1047'),
               'T-cnt0 code 1045/1047, actual=' || NVL(L_INT_CODE, 'NULL') ||
               ' mes=' || SUBSTRB(NVL(L_INT_MES, ''), 1, 160));
   ASSERT_TRUE(L_AP_CNT = 0,
               'T-cnt0 no AP, cnt=' || L_AP_CNT);
   ASSERT_TRUE(INSTR(NVL(L_INT_MES, '') || NVL(L_L1_MSG, ''), '未匹配到') > 0
               OR INSTR(NVL(L_INT_MES, ''), '预检') > 0
               OR NVL(L_INT_CODE, '#') IN ('1045', '1047'),
               'T-cnt0 message indicates no candidate / precheck fail');

   -- ------------------------------------------------------------------
   -- T2: 负向申报量远超 POS_EFF + BILLED → 1045。
   --     数量按样本额度动态放大（取剩余可用量的 10 倍再加 1 万），
   --     保证与具体样本无关，换 PO 后无需改数值。
   -- ------------------------------------------------------------------
   L_T2_POS := (L_POS_RESERVABLE + 1000) * 10;
   L_T2_NEG := -1 * ((L_POS_RESERVABLE + 1000) * 10 - 1000);
   L_NUM := 'UAT_V21_T2_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T2',
      P_INVOICE_NUM => L_NUM,
      P_LINE1_MATCH => L_T2_POS,
      P_LINE1_AMT   => ROUND(L_T2_POS * C_UNIT_PRICE, 2),
      P_LINE2_MATCH => L_T2_NEG,
      P_LINE2_AMT   => ROUND(L_T2_NEG * C_UNIT_PRICE, 2),
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR',
               'T2 head ERROR, actual=' || NVL(L_INT_STATUS, 'NULL'));
   ASSERT_TRUE(NVL(L_INT_CODE, '#') = '1045',
               'T2 INT_CODE=1045, actual=' || NVL(L_INT_CODE, 'NULL') ||
               ' mes=' || SUBSTRB(NVL(L_INT_MES, ''), 1, 200));
   ASSERT_TRUE(L_AP_CNT = 0,
               'T2 no AP, cnt=' || L_AP_CNT);
   ASSERT_TRUE(INSTR(NVL(L_INT_MES, ''), 'NEG_DECLARED') > 0
               OR INSTR(NVL(L_INT_MES, ''), '无法完整冲减') > 0
               OR INSTR(NVL(L_INT_MES, ''), 'POS_EFFECTIVE') > 0,
               'T2 message shows insufficient POS_EFF+BILLED');

   LOG('============================================================');
   LOG('SUMMARY PASS=' || L_PASS || ' FAIL=' || L_FAIL || ' SKIP=' || L_SKIP);
   LOG('============================================================');

   IF L_FAIL > 0 THEN
      RAISE_APPLICATION_ERROR(-20991, 'V2.1 e2e FAILED fail_count=' || L_FAIL);
   END IF;
END;
/
EXIT
