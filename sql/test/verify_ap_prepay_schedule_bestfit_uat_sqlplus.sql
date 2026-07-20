-- ============================================================================
-- 功能：UAT 真实造数验证 AP_PREPAY_PKG.Update_Payment_Schedule APPLICATION best-fit
-- 作者：echizen_hua
-- 日期：2026-07-20
-- 说明：
--   1. 方案 A 改动点就是 Update_Payment_Schedule 的 APPLICATION 排序
--   2. 本脚本新建标准发票 + 可控付款计划行，直接调用该函数做真实 UPDATE
--   3. 每个场景后调用 UNAPPLICATION 回滚计划余额，便于连续验证
--   4. 本脚本会 COMMIT 真实数据，仅限 UAT
-- ============================================================================

SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 220
SET PAGESIZE 200
SET FEEDBACK OFF
SET VERIFY OFF
SET DEFINE OFF

PROMPT ============================================================
PROMPT UAT verify Update_Payment_Schedule APPLICATION best-fit
PROMPT ============================================================

DECLARE
  G_TAG            VARCHAR2(30) := TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS');
  G_ORG_ID         NUMBER := 152;
  G_SOB_ID         NUMBER := 2029;
  G_CCID           NUMBER;
  G_TERMS_ID       NUMBER := 10003;
  G_VENDOR_ID      NUMBER := 294192;
  G_VENDOR_SITE_ID NUMBER := 17478;
  G_PREPAY_ID      NUMBER := 2291471; -- BG260600317, only for API param
  G_PERIOD_NAME    VARCHAR2(15);
  G_GL_DATE        DATE := TRUNC(SYSDATE);
  G_USER_ID        NUMBER := -1;
  G_PASS           NUMBER := 0;
  G_FAIL           NUMBER := 0;

  TYPE T_NUM_TAB IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  TYPE T_STR_TAB IS TABLE OF VARCHAR2(30) INDEX BY PLS_INTEGER;

  V_PN     T_NUM_TAB;
  V_GROSS  T_NUM_TAB;
  V_REMAIN T_NUM_TAB;
  V_ST     T_STR_TAB;
  V_HOLD   T_STR_TAB;
  V_DUE    T_NUM_TAB;
  V_EXP_R  T_NUM_TAB;
  V_EXP_S  T_STR_TAB;

  PROCEDURE LOG_MSG(P_MSG VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSDATE, 'HH24:MI:SS') || ' ' || P_MSG);
  END;

  PROCEDURE ASSERT_EQ(P_CASE VARCHAR2, P_ACT NUMBER, P_EXP NUMBER) IS
  BEGIN
    IF NVL(P_ACT, -999999) = NVL(P_EXP, -999999) THEN
      G_PASS := G_PASS + 1;
      LOG_MSG('[PASS] ' || P_CASE || ' act=' || P_ACT || ' exp=' || P_EXP);
    ELSE
      G_FAIL := G_FAIL + 1;
      LOG_MSG('[FAIL] ' || P_CASE || ' act=' || P_ACT || ' exp=' || P_EXP);
    END IF;
  END;

  PROCEDURE ASSERT_STR(P_CASE VARCHAR2, P_ACT VARCHAR2, P_EXP VARCHAR2) IS
  BEGIN
    IF NVL(P_ACT, '#') = NVL(P_EXP, '#') THEN
      G_PASS := G_PASS + 1;
      LOG_MSG('[PASS] ' || P_CASE || ' act=' || P_ACT || ' exp=' || P_EXP);
    ELSE
      G_FAIL := G_FAIL + 1;
      LOG_MSG('[FAIL] ' || P_CASE || ' act=' || P_ACT || ' exp=' || P_EXP);
    END IF;
  END;

  PROCEDURE CREATE_STD_INVOICE(P_INV_NUM    IN VARCHAR2,
                               P_AMOUNT     IN NUMBER,
                               X_INVOICE_ID OUT NUMBER) IS
  BEGIN
    SELECT AP_INVOICES_S.NEXTVAL INTO X_INVOICE_ID FROM DUAL;

    INSERT INTO AP_INVOICES_ALL (
      INVOICE_ID, LAST_UPDATE_DATE, LAST_UPDATED_BY, CREATED_BY, CREATION_DATE,
      VENDOR_ID, VENDOR_SITE_ID, INVOICE_NUM, INVOICE_AMOUNT,
      INVOICE_CURRENCY_CODE, PAYMENT_CURRENCY_CODE, PAYMENT_CROSS_RATE,
      INVOICE_TYPE_LOOKUP_CODE, INVOICE_DATE, SOURCE, DESCRIPTION,
      SET_OF_BOOKS_ID, ORG_ID, GL_DATE, TERMS_ID, TERMS_DATE,
      PAYMENT_STATUS_FLAG, AMOUNT_PAID, APPROVAL_READY_FLAG, WFAPPROVAL_STATUS,
      ACCTS_PAY_CODE_COMBINATION_ID, EXCLUSIVE_PAYMENT_FLAG, PAYMENT_METHOD_LOOKUP_CODE
    ) VALUES (
      X_INVOICE_ID, SYSDATE, G_USER_ID, G_USER_ID, SYSDATE,
      G_VENDOR_ID, G_VENDOR_SITE_ID, P_INV_NUM, P_AMOUNT,
      'CNY', 'CNY', 1,
      'STANDARD', G_GL_DATE, 'CUX_BESTFIT_TEST', 'best-fit ' || G_TAG,
      G_SOB_ID, G_ORG_ID, G_GL_DATE, G_TERMS_ID, G_GL_DATE,
      'N', 0, 'Y', 'NOT REQUIRED',
      G_CCID, 'N', 'CHECK'
    );
  END;

  PROCEDURE ADD_SCHEDULE(P_INVOICE_ID  IN NUMBER,
                         P_PAYMENT_NUM IN NUMBER,
                         P_GROSS       IN NUMBER,
                         P_REMAIN      IN NUMBER,
                         P_STATUS      IN VARCHAR2,
                         P_HOLD        IN VARCHAR2,
                         P_DUE_DATE    IN DATE) IS
  BEGIN
    INSERT INTO AP_PAYMENT_SCHEDULES_ALL (
      INVOICE_ID, LAST_UPDATED_BY, LAST_UPDATE_DATE, CREATED_BY, CREATION_DATE,
      PAYMENT_CROSS_RATE, PAYMENT_NUM, AMOUNT_REMAINING, GROSS_AMOUNT, DUE_DATE,
      HOLD_FLAG, PAYMENT_STATUS_FLAG, ORG_ID, PAYMENT_METHOD_LOOKUP_CODE,
      PAYMENT_PRIORITY, INV_CURR_GROSS_AMOUNT
    ) VALUES (
      P_INVOICE_ID, G_USER_ID, SYSDATE, G_USER_ID, SYSDATE,
      1, P_PAYMENT_NUM, P_REMAIN, P_GROSS, P_DUE_DATE,
      P_HOLD, P_STATUS, G_ORG_ID, 'CHECK',
      99, P_GROSS
    );
  END;

  PROCEDURE SNAP_SCHEDULES(P_INVOICE_ID IN NUMBER, P_CASE IN VARCHAR2) IS
  BEGIN
    LOG_MSG('--- schedules ' || P_CASE || ' invoice_id=' || P_INVOICE_ID || ' ---');
    FOR R IN (
      SELECT PAYMENT_NUM, GROSS_AMOUNT, AMOUNT_REMAINING, PAYMENT_STATUS_FLAG,
             NVL(HOLD_FLAG, 'N') HOLD_FLAG, DUE_DATE
        FROM AP_PAYMENT_SCHEDULES_ALL
       WHERE INVOICE_ID = P_INVOICE_ID
       ORDER BY PAYMENT_NUM
    ) LOOP
      LOG_MSG('  pn=' || R.PAYMENT_NUM ||
              ' gross=' || R.GROSS_AMOUNT ||
              ' remain=' || R.AMOUNT_REMAINING ||
              ' st=' || R.PAYMENT_STATUS_FLAG ||
              ' hold=' || R.HOLD_FLAG ||
              ' due=' || TO_CHAR(R.DUE_DATE, 'YYYY-MM-DD'));
    END LOOP;
  END;

  PROCEDURE GET_SCHEDULE(P_INVOICE_ID  IN NUMBER,
                         P_PAYMENT_NUM IN NUMBER,
                         X_REMAIN      OUT NUMBER,
                         X_STATUS      OUT VARCHAR2) IS
  BEGIN
    SELECT AMOUNT_REMAINING, PAYMENT_STATUS_FLAG
      INTO X_REMAIN, X_STATUS
      FROM AP_PAYMENT_SCHEDULES_ALL
     WHERE INVOICE_ID = P_INVOICE_ID
       AND PAYMENT_NUM = P_PAYMENT_NUM;
  END;

  FUNCTION CALL_UPDATE_PS(P_INVOICE_ID IN NUMBER,
                         P_AMOUNT     IN NUMBER,
                         P_APPL_TYPE  IN VARCHAR2) RETURN BOOLEAN IS
    V_OK  BOOLEAN;
    V_ERR VARCHAR2(4000);
  BEGIN
    MO_GLOBAL.SET_POLICY_CONTEXT('S', G_ORG_ID);
    FND_CLIENT_INFO.SET_ORG_CONTEXT(G_ORG_ID);

    V_OK := AP_PREPAY_PKG.UPDATE_PAYMENT_SCHEDULE(
              P_INVOICE_ID            => P_INVOICE_ID,
              P_PREPAY_INVOICE_ID     => G_PREPAY_ID,
              P_PREPAY_LINE_NUM       => 1,
              P_APPLY_AMOUNT          => P_AMOUNT,
              P_APPL_TYPE             => P_APPL_TYPE,
              P_PAYMENT_CURRENCY_CODE => 'CNY',
              P_USER_ID               => G_USER_ID,
              P_LAST_UPDATE_LOGIN     => G_USER_ID,
              P_CALLING_SEQUENCE      => 'BESTFIT_UAT_' || G_TAG,
              P_CALLING_MODE          => NULL,
              P_ERROR_MESSAGE         => V_ERR);

    IF NOT V_OK THEN
      LOG_MSG('[ERR] Update_Payment_Schedule failed type=' || P_APPL_TYPE ||
              ' invoice_id=' || P_INVOICE_ID ||
              ' amt=' || P_AMOUNT ||
              ' err=' || V_ERR);
    END IF;
    RETURN V_OK;
  END;

  PROCEDURE RUN_CASE(P_CASE          IN VARCHAR2,
                     P_AMOUNT        IN NUMBER,
                     P_APPLY_AMT     IN NUMBER,
                     P_PN            IN T_NUM_TAB,
                     P_GROSS         IN T_NUM_TAB,
                     P_REMAIN_BEFORE IN T_NUM_TAB,
                     P_STATUS_BEFORE IN T_STR_TAB,
                     P_HOLD          IN T_STR_TAB,
                     P_DUE           IN T_NUM_TAB,
                     P_EXP_REMAIN    IN T_NUM_TAB,
                     P_EXP_STATUS    IN T_STR_TAB,
                     P_DO_UNAPPLY    IN BOOLEAN DEFAULT TRUE) IS
    V_INV_ID   NUMBER;
    V_INV_NUM  VARCHAR2(50);
    V_OK       BOOLEAN;
    V_REMAIN   NUMBER;
    V_STATUS   VARCHAR2(1);
    V_AMT_PAID NUMBER;
  BEGIN
    LOG_MSG('========== ' || P_CASE || ' start ==========');
    V_INV_NUM := 'BF' || SUBSTR(P_CASE, 1, 2) || '_' || G_TAG;
    CREATE_STD_INVOICE(V_INV_NUM, P_AMOUNT, V_INV_ID);

    FOR I IN 1 .. P_PN.COUNT LOOP
      ADD_SCHEDULE(V_INV_ID,
                   P_PN(I),
                   P_GROSS(I),
                   P_REMAIN_BEFORE(I),
                   P_STATUS_BEFORE(I),
                   P_HOLD(I),
                   G_GL_DATE + NVL(P_DUE(I), 0));
    END LOOP;

    SNAP_SCHEDULES(V_INV_ID, P_CASE || ' BEFORE');

    V_OK := CALL_UPDATE_PS(V_INV_ID, P_APPLY_AMT, 'APPLICATION');
    IF NOT V_OK THEN
      G_FAIL := G_FAIL + 1;
      LOG_MSG('[FAIL] ' || P_CASE || ' APPLICATION returned FALSE');
      RETURN;
    END IF;

    SNAP_SCHEDULES(V_INV_ID, P_CASE || ' AFTER_APP');

    FOR I IN 1 .. P_PN.COUNT LOOP
      GET_SCHEDULE(V_INV_ID, P_PN(I), V_REMAIN, V_STATUS);
      ASSERT_EQ(P_CASE || ' pn' || P_PN(I) || '.remain', V_REMAIN, P_EXP_REMAIN(I));
      ASSERT_STR(P_CASE || ' pn' || P_PN(I) || '.status', V_STATUS, P_EXP_STATUS(I));
    END LOOP;

    SELECT NVL(AMOUNT_PAID, 0)
      INTO V_AMT_PAID
      FROM AP_INVOICES_ALL
     WHERE INVOICE_ID = V_INV_ID;
    ASSERT_EQ(P_CASE || ' amount_paid', V_AMT_PAID, P_APPLY_AMT);

    IF P_DO_UNAPPLY THEN
      -- UNAPPLICATION 标准口径要求 apply_amount 为负数
      V_OK := CALL_UPDATE_PS(V_INV_ID, -P_APPLY_AMT, 'UNAPPLICATION');
      IF NOT V_OK THEN
        G_FAIL := G_FAIL + 1;
        LOG_MSG('[FAIL] ' || P_CASE || ' UNAPPLICATION returned FALSE');
        RETURN;
      END IF;

      SNAP_SCHEDULES(V_INV_ID, P_CASE || ' AFTER_UNAPP');

      FOR I IN 1 .. P_PN.COUNT LOOP
        GET_SCHEDULE(V_INV_ID, P_PN(I), V_REMAIN, V_STATUS);
        ASSERT_EQ(P_CASE || ' unapp pn' || P_PN(I) || '.remain', V_REMAIN, P_REMAIN_BEFORE(I));
      END LOOP;

      SELECT NVL(AMOUNT_PAID, 0)
        INTO V_AMT_PAID
        FROM AP_INVOICES_ALL
       WHERE INVOICE_ID = V_INV_ID;
      ASSERT_EQ(P_CASE || ' unapp amount_paid', V_AMT_PAID, 0);
    END IF;

    COMMIT;
    LOG_MSG('========== ' || P_CASE || ' end ==========');
  EXCEPTION
    WHEN OTHERS THEN
      G_FAIL := G_FAIL + 1;
      LOG_MSG('[FAIL] ' || P_CASE || ' exception=' || SQLERRM);
      ROLLBACK;
  END;

  PROCEDURE A1(P_TAB IN OUT T_NUM_TAB, A NUMBER) IS BEGIN P_TAB.DELETE; P_TAB(1) := A; END;
  PROCEDURE A2(P_TAB IN OUT T_NUM_TAB, A NUMBER, B NUMBER) IS BEGIN P_TAB.DELETE; P_TAB(1) := A; P_TAB(2) := B; END;
  PROCEDURE S1(P_TAB IN OUT T_STR_TAB, A VARCHAR2) IS BEGIN P_TAB.DELETE; P_TAB(1) := A; END;
  PROCEDURE S2(P_TAB IN OUT T_STR_TAB, A VARCHAR2, B VARCHAR2) IS BEGIN P_TAB.DELETE; P_TAB(1) := A; P_TAB(2) := B; END;

BEGIN
  SELECT GPS.PERIOD_NAME
    INTO G_PERIOD_NAME
    FROM GL_PERIOD_STATUSES GPS,
         FND_APPLICATION FA
   WHERE GPS.SET_OF_BOOKS_ID = G_SOB_ID
     AND GPS.APPLICATION_ID = FA.APPLICATION_ID
     AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
     AND GPS.CLOSING_STATUS = 'O'
     AND TRUNC(G_GL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE
     AND ROWNUM = 1;

  SELECT AI.ACCTS_PAY_CODE_COMBINATION_ID
    INTO G_CCID
    FROM AP_INVOICES_ALL AI
   WHERE AI.INVOICE_ID = 2291454;

  MO_GLOBAL.SET_POLICY_CONTEXT('S', G_ORG_ID);
  FND_CLIENT_INFO.SET_ORG_CONTEXT(G_ORG_ID);

  LOG_MSG('env db=UAT tag=' || G_TAG || ' period=' || G_PERIOD_NAME || ' ccid=' || G_CCID);

  -- T1: same due, apply=small exact fit
  A2(V_PN, 1, 2); A2(V_GROSS, 1000, 3000); A2(V_REMAIN, 1000, 3000);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 0, 3000); S2(V_EXP_S, 'Y', 'N');
  RUN_CASE('T1_same_due_hit_small', 4000, 1000,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T2: best-fit prefers a single sufficient line over sequential small-line drain
  -- apply 2500, lines 1000/3000 => only pn2 sufficient, pn2=500, pn1 untouched
  A2(V_PN, 1, 2); A2(V_GROSS, 1000, 3000); A2(V_REMAIN, 1000, 3000);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 1000, 500); S2(V_EXP_S, 'N', 'P');
  RUN_CASE('T2_prefer_sufficient_line', 4000, 2500,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T2B: no single line sufficient => chain by payment_num among insufficient
  -- apply 3500, lines 1000/2000 => pn1=0, pn2=0? wait 1000+2000=3000 < 3500, need larger
  -- use 1000/3000 apply 3500: both? 1000 insufficient, 3000 insufficient, chain
  -- pn1 case2 ->0 remain_apply=2500; pn2 case1 3000-2500=500
  A2(V_PN, 1, 2); A2(V_GROSS, 1000, 3000); A2(V_REMAIN, 1000, 3000);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 0, 500); S2(V_EXP_S, 'Y', 'P');
  RUN_CASE('T2B_chain_when_no_single_fit', 4000, 3500,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T3: single line
  A1(V_PN, 1); A1(V_GROSS, 5000); A1(V_REMAIN, 5000);
  S1(V_ST, 'N'); S1(V_HOLD, 'N'); A1(V_DUE, 0);
  A1(V_EXP_R, 4000); S1(V_EXP_S, 'P');
  RUN_CASE('T3_single_line', 5000, 1000,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T4: due_date still first
  A2(V_PN, 1, 2); A2(V_GROSS, 3000, 1000); A2(V_REMAIN, 3000, 1000);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 5);
  A2(V_EXP_R, 2000, 1000); S2(V_EXP_S, 'P', 'N');
  RUN_CASE('T4_due_date_priority', 4000, 1000,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T5: hold priority still first
  A2(V_PN, 1, 2); A2(V_GROSS, 1000, 3000); A2(V_REMAIN, 1000, 3000);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'Y', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 1000, 2000); S2(V_EXP_S, 'N', 'P');
  RUN_CASE('T5_hold_priority', 4000, 1000,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T6: unapply restore (asserts inside RUN_CASE)
  A2(V_PN, 1, 2); A2(V_GROSS, 1200, 2800); A2(V_REMAIN, 1200, 2800);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 0, 2800); S2(V_EXP_S, 'Y', 'N');
  RUN_CASE('T6_unapply_restore', 4000, 1200,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T7: large first payment_num, best-fit still hits exact small line
  A2(V_PN, 1, 2); A2(V_GROSS, 3000, 1000); A2(V_REMAIN, 3000, 1000);
  S2(V_ST, 'N', 'N'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 3000, 0); S2(V_EXP_S, 'N', 'Y');
  RUN_CASE('T7_bestfit_not_payment_num', 4000, 1000,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  -- T8: status P preferred over N before best-fit
  A2(V_PN, 1, 2); A2(V_GROSS, 2000, 3000); A2(V_REMAIN, 2000, 2000);
  S2(V_ST, 'N', 'P'); S2(V_HOLD, 'N', 'N'); A2(V_DUE, 0, 0);
  A2(V_EXP_R, 2000, 1500); S2(V_EXP_S, 'N', 'P');
  RUN_CASE('T8_status_p_priority', 5000, 500,
           V_PN, V_GROSS, V_REMAIN, V_ST, V_HOLD, V_DUE, V_EXP_R, V_EXP_S, TRUE);

  LOG_MSG('============================================================');
  LOG_MSG('SUMMARY pass=' || G_PASS || ' fail=' || G_FAIL || ' tag=' || G_TAG);
  LOG_MSG('============================================================');

  IF G_FAIL > 0 THEN
    RAISE_APPLICATION_ERROR(-20002, 'best-fit UAT failed, fail_count=' || G_FAIL);
  END IF;
END;
/

EXIT;
