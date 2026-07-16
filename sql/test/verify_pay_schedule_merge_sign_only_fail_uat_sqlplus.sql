SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 220
SET FEEDBACK ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT 专项: 全量接口合计=发票未付，但非冻结合并金额符号错误
PROMPT 预期: 通过交叉金额校验后，在合并符号校验失败
PROMPT ============================================================

DECLARE
  L_TAG            VARCHAR2(30) := TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS');
  L_INVOICE_NUM    VARCHAR2(50) := '2026061501';
  L_INVOICE_ID     NUMBER;
  L_VENDOR_ID      NUMBER;
  L_ORG_ID         NUMBER;
  L_SHORT_CODE     NUMBER := 100;
  L_REMAIN         NUMBER;
  L_CURRENCY       VARCHAR2(15);
  L_VENDOR_SITE_ID NUMBER;
  L_RET_STATUS     VARCHAR2(10);
  L_RET_MSG        VARCHAR2(4000);
  L_ERR_COUNT      NUMBER;
  L_STATUS         VARCHAR2(30);
  L_MES            VARCHAR2(4000);
  L_SID1           VARCHAR2(80);
  L_SID2           VARCHAR2(80);
  L_SIDF           VARCHAR2(80);
  L_ID             NUMBER;
  L_AMT_NF1        NUMBER;
  L_AMT_NF2        NUMBER;
  L_AMT_FZ         NUMBER;
  L_CROSS          NUMBER;
  L_MERGE          NUMBER;
  L_HIT            NUMBER;

  PROCEDURE LOG_LINE(P_MSG IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(P_MSG);
  END;

  PROCEDURE INS_LINE(P_SOURCE_ID IN VARCHAR2,
                     P_AMOUNT    IN NUMBER,
                     P_FROZEN    IN VARCHAR2) IS
  BEGIN
    SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_ID FROM DUAL;
    INSERT INTO CUX_PAYMENT_SCHEDULES
      (INTERFACE_ID,
       SOURCE_CODE,
       SOURCE_ID,
       EXPENSE_DOC_NUM,
       PLANNED_PAYMENT_ID,
       DESCRIPTION,
       CURRENCY_CODE,
       DUE_DATE,
       GROSS_AMOUNT,
       PAYMENT_AMOUNT,
       FROZEN_FLAG,
       UPDATE_FLAG,
       INT_STATUS,
       PAYMENT_PRIORITY,
       PAYMENT_METHOD,
       CREATION_DATE,
       LAST_UPDATE_DATE,
       VENDOR_ID,
       ORG_ID,
       VENDOR_SITE_ID,
       ATTRIBUTE3,
       OBJECT_VERSION_NUMBER,
       REQUEST_ID)
    VALUES
      (L_ID,
       'N_HEC',
       P_SOURCE_ID,
       L_INVOICE_NUM,
       L_ID,
       'CODEX SIGN-ONLY FAIL ' || L_TAG,
       L_CURRENCY,
       TRUNC(SYSDATE) + 10,
       L_REMAIN,
       P_AMOUNT,
       P_FROZEN,
       'N',
       'NEW',
       99,
       'CHECK',
       SYSDATE,
       SYSDATE,
       L_VENDOR_ID,
       L_SHORT_CODE,
       L_VENDOR_SITE_ID,
       P_SOURCE_ID,
       1,
       NULL);
  END;
BEGIN
  LOG_LINE('TAG=' || L_TAG);

  SELECT AIA.INVOICE_ID,
         AIA.VENDOR_ID,
         AIA.ORG_ID,
         AIA.INVOICE_AMOUNT - NVL(AIA.AMOUNT_PAID, 0),
         AIA.INVOICE_CURRENCY_CODE,
         AIA.VENDOR_SITE_ID
    INTO L_INVOICE_ID,
         L_VENDOR_ID,
         L_ORG_ID,
         L_REMAIN,
         L_CURRENCY,
         L_VENDOR_SITE_ID
    FROM AP_INVOICES_ALL AIA
   WHERE AIA.INVOICE_NUM = L_INVOICE_NUM
     AND ROWNUM = 1;

  IF NVL(L_REMAIN, 0) <= 0 THEN
    RAISE_APPLICATION_ERROR(-20010, 'test invoice remain must > 0, remain=' || L_REMAIN);
  END IF;

  -- 清理本票历史测试接口行，避免交叉金额被污染
  DELETE FROM CUX_PAYMENT_SCHEDULES
   WHERE EXPENSE_DOC_NUM = L_INVOICE_NUM
     AND SOURCE_CODE = 'N_HEC'
     AND SOURCE_ID LIKE 'CODEX_PSM_%';
  COMMIT;

  -- 构造:
  -- 非冻结合计 = -REMAIN （符号与未付相反）
  -- 冻结金额   = +2*REMAIN
  -- 全量合计   = REMAIN = 发票未付 （交叉金额可通过）
  L_AMT_NF1 := ROUND(-ABS(L_REMAIN) * 0.6, 2);
  L_AMT_NF2 := ROUND(-ABS(L_REMAIN) - L_AMT_NF1, 2); -- 使非冻结合计精确为 -REMAIN
  L_AMT_FZ  := ROUND(ABS(L_REMAIN) * 2, 2);

  L_SID1 := 'CODEX_PSM_' || L_TAG || '_SN1';
  L_SID2 := 'CODEX_PSM_' || L_TAG || '_SN2';
  L_SIDF := 'CODEX_PSM_' || L_TAG || '_SFZ';

  INS_LINE(L_SID1, L_AMT_NF1, 'N');
  INS_LINE(L_SID2, L_AMT_NF2, 'N');
  INS_LINE(L_SIDF, L_AMT_FZ, 'Y');
  COMMIT;

  SELECT NVL(SUM(CPS.PAYMENT_AMOUNT), 0)
    INTO L_CROSS
    FROM CUX_PAYMENT_SCHEDULES CPS
   WHERE CPS.EXPENSE_DOC_NUM = L_INVOICE_NUM
     AND CPS.SOURCE_CODE = 'N_HEC'
     AND CPS.SOURCE_ID IN (L_SID1, L_SID2, L_SIDF)
     AND CPS.INT_STATUS NOT IN ('COMPLETED', 'SUCCESS');

  SELECT NVL(SUM(CPS.PAYMENT_AMOUNT), 0)
    INTO L_MERGE
    FROM CUX_PAYMENT_SCHEDULES CPS
   WHERE CPS.EXPENSE_DOC_NUM = L_INVOICE_NUM
     AND CPS.SOURCE_CODE = 'N_HEC'
     AND CPS.SOURCE_ID IN (L_SID1, L_SID2)
     AND NVL(CPS.FROZEN_FLAG, 'N') <> 'Y';

  LOG_LINE('INVOICE=' || L_INVOICE_NUM ||
           ' REMAIN=' || L_REMAIN ||
           ' CROSS_ALL=' || L_CROSS ||
           ' MERGE_NONFROZEN=' || L_MERGE ||
           ' NF1=' || L_AMT_NF1 ||
           ' NF2=' || L_AMT_NF2 ||
           ' FZ=' || L_AMT_FZ);

  IF ROUND(L_CROSS, 2) <> ROUND(L_REMAIN, 2) THEN
    RAISE_APPLICATION_ERROR(-20011,
                            'fixture cross amount must equal remain, cross=' ||
                            L_CROSS || ', remain=' || L_REMAIN);
  END IF;

  IF SIGN(ROUND(L_MERGE, 2)) = SIGN(ROUND(L_REMAIN, 2)) THEN
    RAISE_APPLICATION_ERROR(-20012,
                            'fixture merge sign must differ from remain, merge=' ||
                            L_MERGE || ', remain=' || L_REMAIN);
  END IF;

  CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.CREATE_PAY_SCHEDULE(X_RETURN_STATUS    => L_RET_STATUS,
                                                           X_RETURN_MSG       => L_RET_MSG,
                                                           X_ERR_COUNT        => L_ERR_COUNT,
                                                           P_ORG_ID           => L_ORG_ID,
                                                           P_INVOICE_NUM      => L_INVOICE_NUM,
                                                           P_PAY_SCHEDULE_NUM => L_INVOICE_NUM);

  SELECT MAX(INT_STATUS), MAX(INT_MES)
    INTO L_STATUS, L_MES
    FROM CUX_PAYMENT_SCHEDULES
   WHERE SOURCE_ID IN (L_SID1, L_SID2, L_SIDF);

  LOG_LINE('CREATE RET_STATUS=' || L_RET_STATUS ||
           ' ERR_COUNT=' || L_ERR_COUNT ||
           ' CPS_STATUS=' || L_STATUS ||
           ' CPS_MES=' || SUBSTR(L_MES, 1, 500));
  LOG_LINE('CREATE RET_MSG=' || SUBSTR(L_RET_MSG, 1, 500));

  -- 1. 必须失败
  IF NVL(L_ERR_COUNT, 0) = 0 OR L_STATUS IN ('COMPLETED', 'SUCCESS') THEN
    RAISE_APPLICATION_ERROR(-20001,
                            'expected create fail on merge sign, but success. status=' ||
                            L_STATUS);
  END IF;

  -- 2. 必须命中“合并符号”错误，而不是交叉金额不一致
  L_HIT := 0;
  IF INSTR(NVL(L_MES, '#'), '合并金额方向与发票未付方向不一致') > 0
     OR INSTR(NVL(L_RET_MSG, '#'), '合并金额方向与发票未付方向不一致') > 0 THEN
    L_HIT := 1;
  END IF;

  IF L_HIT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002,
                            'expected merge-sign error text, got MES=' ||
                            SUBSTR(NVL(L_MES, L_RET_MSG), 1, 400));
  END IF;

  IF INSTR(NVL(L_MES, '#'), '明细行的总金额与发票未支付金额不一致') > 0 THEN
    RAISE_APPLICATION_ERROR(-20003,
                            'should not fail by cross-amount, got MES=' ||
                            SUBSTR(L_MES, 1, 400));
  END IF;

  LOG_LINE('[PASS] sign-only wrong merge fails after cross-amount equals remain');
  LOG_LINE('TAG=' || L_TAG || ' DONE');
END;
/
EXIT;