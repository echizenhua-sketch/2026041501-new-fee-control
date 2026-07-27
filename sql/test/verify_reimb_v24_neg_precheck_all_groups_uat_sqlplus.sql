-- ============================================================================
-- V2.4 UAT 回归：负数 PO 预检全量收集失败组 + 逐行回写 + 候选为 0 接入只读诊断
--
-- 背景（PROD BG260702122 / INVOICE_INTERFACE_ID=286500）：
--   发票头供应商与行上 PO 的供应商不是同一家，GET_PO_RECEIPT_LINES 的
--   VENDOR_ID/VENDOR_SITE_ID 过滤把候选滤空，预检报 1045。V2.3 之前：
--   1) 预检首个失败组即 RETURN，其余失败组的行完全没有错误信息；
--   2) 候选为空的五个 AND 条件共用一条只提日期范围的文案，误导业务查日期。
--
-- 本脚本验证 V2.4 两点行为：
--   T1 单组失败：候选为 0 时行消息带出"供应商不匹配"等具体诊断维度；
--   T2 多组失败：两个 PO+物料组都失败时，两组的负行都各自写到自己的原因，
--                 且头表 INT_MES 带出失败汇总（不是只报第一组）。
--
-- 样本（UAT 探测 2026-07-27）：
--   头供应商 = 319621 / 16821（广东奥飞实业(制造)，国内营销），OU 152 / company 100
--   NEG_PO_A = 26051600011 + GPHB40D22A → 实际供应商 393738/543018（供应商不匹配）
--   NEG_PO_B = 26051600010 + GPHC13F51A → 实际供应商 393738/543018（供应商不匹配）
--   两组候选都必然为 0，不占用任何真实可开票额度，可重复执行。
-- ============================================================================
SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK OFF
SET VERIFY OFF
SET DEFINE OFF
WHENEVER OSERROR EXIT FAILURE
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT V2.4 negative precheck: collect all failed groups
PROMPT ============================================================

SELECT SYS_CONTEXT('USERENV','DB_NAME') || ' / ' ||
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
   -- 两个候选必然为 0 的负数样本组（PO 属于另一家供应商）
   C_PO_A           CONSTANT VARCHAR2(30) := '26051600011';
   C_ITEM_A         CONSTANT VARCHAR2(40) := 'GPHB40D22A';
   C_PO_B           CONSTANT VARCHAR2(30) := '26051600010';
   C_ITEM_B         CONSTANT VARCHAR2(40) := 'GPHC13F51A';
   C_RCV_START      CONSTANT DATE := DATE '2026-05-01';
   C_RCV_END        CONSTANT DATE := DATE '2026-06-30';

   L_TS         VARCHAR2(20) := TO_CHAR(SYSDATE, 'MMDDHH24MISS');
   L_PASS       NUMBER := 0;
   L_FAIL       NUMBER := 0;
   L_HEAD_ID    NUMBER;
   L_RETCODE    VARCHAR2(50);
   L_ERRBUF     VARCHAR2(4000);
   L_INT_STATUS VARCHAR2(50);
   L_INT_CODE   VARCHAR2(50);
   L_INT_MES    VARCHAR2(1000);
   L_NUM        VARCHAR2(50);
   L_LINE_IDS   DBMS_SQL.NUMBER_TABLE;
   L_ST         VARCHAR2(50);
   L_MSG        VARCHAR2(4000);
   L_MSG_A      VARCHAR2(4000);
   L_MSG_B      VARCHAR2(4000);
   L_AP_CNT     NUMBER;
   L_PRECHECK_CNT NUMBER;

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

   /*-------------------------------------------------------------
     SEED_AND_RUN：造一张含 1~2 组负数 PO 行的发票并跑处理
     P_CASE_ID    -- 用例标识，写入行描述
     P_INVOICE_NUM-- 发票号
     P_GRP_B      -- Y 时追加第二组（PO_B + ITEM_B）负行，用于多组失败
     X_*          -- 回传头状态、行状态与 AP 发票数
     每组造 2 个负行，用于验证同组内所有负行都被回写。
   -------------------------------------------------------------*/
   PROCEDURE SEED_AND_RUN(P_CASE_ID     IN  VARCHAR2,
                          P_INVOICE_NUM IN  VARCHAR2,
                          P_GRP_B       IN  VARCHAR2,
                          X_HEAD_ID     OUT NUMBER,
                          X_RETCODE     OUT VARCHAR2,
                          X_ERRBUF      OUT VARCHAR2,
                          X_INT_STATUS  OUT VARCHAR2,
                          X_INT_CODE    OUT VARCHAR2,
                          X_INT_MES     OUT VARCHAR2,
                          X_AP_CNT      OUT NUMBER) IS
      L_PS_ID    NUMBER;
      L_LINE_ID  NUMBER;
      L_LINE_NO  NUMBER := 0;
      L_HEAD_AMT NUMBER := 0;

      -- 1. 追加一条负数 PO 行；金额取负，与负数量方向一致
      PROCEDURE ADD_NEG_LINE(P_PO IN VARCHAR2, P_ITEM IN VARCHAR2, P_QTY IN NUMBER) IS
         L_ID NUMBER;
      BEGIN
         SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_ID FROM DUAL;
         L_LINE_NO := L_LINE_NO + 1;
         INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
            (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
             LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
             SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
             SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
         VALUES
            (X_HEAD_ID, L_ID, L_LINE_NO,
             P_CASE_ID || ' NEG ' || P_PO || '/' || P_ITEM, -1 * P_QTY,
             SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
             SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
             C_SEG1, C_SEG2, C_SEG3, '0', '0', '0', '0',
             P_INVOICE_NUM || '-' || L_LINE_NO, P_PO, P_ITEM, -1 * P_QTY, 'NEW');
         L_HEAD_AMT      := L_HEAD_AMT - P_QTY;
         L_LINE_IDS(L_LINE_NO) := L_ID;
      END ADD_NEG_LINE;
   BEGIN
      X_AP_CNT := 0;
      L_LINE_IDS.DELETE;

      SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL INTO X_HEAD_ID FROM DUAL;
      SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_PS_ID FROM DUAL;

      -- 2. 头行先按 0 金额落库，行造完后再按累计金额更新，避免两处硬编码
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
          0, C_CURRENCY, 'V2.4 e2e ' || P_CASE_ID || ' ' || P_INVOICE_NUM,
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), C_GROUP_ID, X_HEAD_ID, P_INVOICE_NUM,
          'NEW', 'N_HEC', TO_CHAR(X_HEAD_ID), 1,
          C_RCV_START, C_RCV_END, '对公支付单', 'N_HEC');

      -- 3. A 组两条负行；P_GRP_B=Y 时再造 B 组两条负行（多组失败场景）
      ADD_NEG_LINE(C_PO_A, C_ITEM_A, 100);
      ADD_NEG_LINE(C_PO_A, C_ITEM_A, 200);
      IF NVL(P_GRP_B, 'N') = 'Y' THEN
         ADD_NEG_LINE(C_PO_B, C_ITEM_B, 300);
         ADD_NEG_LINE(C_PO_B, C_ITEM_B, 400);
      END IF;

      UPDATE EMSTOERP.CUX_REIMB_INVOICE_H
         SET ENTERED_AMOUNT = L_HEAD_AMT
       WHERE INVOICE_INTERFACE_ID = X_HEAD_ID;

      INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
         (INTERFACE_ID, EXPENSE_DOC_NUM, DESCRIPTION, CURRENCY_CODE, DUE_DATE,
          GROSS_AMOUNT, PAYMENT_AMOUNT, FROZEN_FLAG, UPDATE_FLAG, INT_STATUS,
          PAYMENT_PRIORITY, CREATION_DATE, LAST_UPDATE_DATE,
          VENDOR_ID, ORG_ID, VENDOR_SITE_ID, SOURCE_ID, OBJECT_VERSION_NUMBER, SOURCE_CODE)
      VALUES
         (L_PS_ID, P_INVOICE_NUM, 'V2.4 e2e PS ' || P_CASE_ID, C_CURRENCY, TRUNC(SYSDATE),
          L_HEAD_AMT, L_HEAD_AMT, 'N', 'N', 'NEW',
          99, SYSDATE, SYSDATE,
          C_VENDOR_ID, C_COMPANY, C_VENDOR_SITE_ID, TO_CHAR(L_PS_ID), 1, 'N_HEC');

      COMMIT;

      -- 4. 走标准入口，与生产同一调用链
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

      SELECT COUNT(*)
        INTO X_AP_CNT
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_NUM = P_INVOICE_NUM
          OR AIA.INVOICE_NUM LIKE P_INVOICE_NUM || '-%';

      LOG('--- ' || P_CASE_ID || ' num=' || P_INVOICE_NUM ||
          ' HEAD=' || X_HEAD_ID ||
          ' RET=' || NVL(X_RETCODE, 'NULL') ||
          ' INT=' || NVL(X_INT_STATUS, 'NULL') || '/' || NVL(X_INT_CODE, 'NULL') ||
          ' AP_CNT=' || X_AP_CNT);
      LOG('    INT_MES=' || SUBSTRB(NVL(X_INT_MES, 'NULL'), 1, 400));
   END SEED_AND_RUN;
BEGIN
   LOG('TS=' || L_TS);

   -- ------------------------------------------------------------------
   -- 静态检查：V2.4 关键实现在包体内
   -- ------------------------------------------------------------------
   SELECT COUNT(*)
     INTO L_PRECHECK_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND UPPER(TEXT) LIKE '%SAVE_NEG_PRECHECK_LINE_ERROR%';
   ASSERT_TRUE(L_PRECHECK_CNT > 0,
               'V2.4 SAVE_NEG_PRECHECK_LINE_ERROR present, cnt=' || L_PRECHECK_CNT);

   SELECT COUNT(*)
     INTO L_PRECHECK_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND UPPER(TEXT) LIKE '%RECORD_GROUP_FAIL%';
   ASSERT_TRUE(L_PRECHECK_CNT > 0,
               'V2.4 RECORD_GROUP_FAIL present, cnt=' || L_PRECHECK_CNT);

   -- ------------------------------------------------------------------
   -- T1 单组失败：候选为 0，行消息必须带出具体诊断维度而不是只报日期
   -- ------------------------------------------------------------------
   LOG('=== T1 single failing group with diagnosis ===');
   L_NUM := 'UAT_V24_T1_' || L_TS;
   SEED_AND_RUN(P_CASE_ID     => 'T1',
                P_INVOICE_NUM => L_NUM,
                P_GRP_B       => 'N',
                X_HEAD_ID     => L_HEAD_ID,
                X_RETCODE     => L_RETCODE,
                X_ERRBUF      => L_ERRBUF,
                X_INT_STATUS  => L_INT_STATUS,
                X_INT_CODE    => L_INT_CODE,
                X_INT_MES     => L_INT_MES,
                X_AP_CNT      => L_AP_CNT);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR',
               'T1 head ERROR, actual=' || NVL(L_INT_STATUS, 'NULL'));
   ASSERT_TRUE(NVL(L_INT_CODE, '#') = '1045',
               'T1 INT_CODE=1045, actual=' || NVL(L_INT_CODE, 'NULL'));
   ASSERT_TRUE(L_AP_CNT = 0, 'T1 no AP invoice, cnt=' || L_AP_CNT);

   -- 组内两条负行都要写到错误
   FOR I IN 1 .. 2 LOOP
      SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 1000)
        INTO L_ST, L_MSG
        FROM CUX_REIMB_INVOICE_L L
       WHERE L.INVOICE_LINE_ID = L_LINE_IDS(I);
      LOG('    T1 L' || I || '=' || NVL(L_ST, 'NULL') || ' ' || SUBSTRB(NVL(L_MSG, ''), 1, 260));
      ASSERT_TRUE(NVL(L_ST, '#') = 'ERROR',
                  'T1 line' || I || ' status ERROR, actual=' || NVL(L_ST, 'NULL'));
      ASSERT_TRUE(INSTR(NVL(L_MSG, ''), '未匹配到接收事务') > 0,
                  'T1 line' || I || ' msg has precheck reason');
      ASSERT_TRUE(INSTR(NVL(L_MSG, ''), '诊断') > 0,
                  'T1 line' || I || ' msg has diagnosis section');
      ASSERT_TRUE(INSTR(NVL(L_MSG, ''), '供应商') > 0,
                  'T1 line' || I || ' diagnosis points at vendor mismatch');
   END LOOP;

   -- ------------------------------------------------------------------
   -- T2 多组失败：两组都必须各自写到自己的行，头表带失败汇总
   -- ------------------------------------------------------------------
   LOG('=== T2 two failing groups, both written ===');
   L_NUM := 'UAT_V24_T2_' || L_TS;
   SEED_AND_RUN(P_CASE_ID     => 'T2',
                P_INVOICE_NUM => L_NUM,
                P_GRP_B       => 'Y',
                X_HEAD_ID     => L_HEAD_ID,
                X_RETCODE     => L_RETCODE,
                X_ERRBUF      => L_ERRBUF,
                X_INT_STATUS  => L_INT_STATUS,
                X_INT_CODE    => L_INT_CODE,
                X_INT_MES     => L_INT_MES,
                X_AP_CNT      => L_AP_CNT);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR',
               'T2 head ERROR, actual=' || NVL(L_INT_STATUS, 'NULL'));
   ASSERT_TRUE(L_AP_CNT = 0, 'T2 no AP invoice, cnt=' || L_AP_CNT);
   -- 汇总必须在消息开头，头表 INT_MES 只有 500 字节，放尾部会被截断丢掉
   ASSERT_TRUE(INSTR(NVL(L_INT_MES, ''), '预检失败 2 处') > 0,
               'T2 head message carries multi-group summary, mes=' ||
               SUBSTRB(NVL(L_INT_MES, ''), 1, 300));
   ASSERT_TRUE(INSTR(NVL(L_INT_MES, ''), '涉及负数行 4 行') > 0,
               'T2 head summary states failed negative line count');

   -- 4 条负行（A 组 2 条 + B 组 2 条）全部要有错误，且各自 PO 号出现在自己的消息里
   FOR I IN 1 .. 4 LOOP
      SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 1000)
        INTO L_ST, L_MSG
        FROM CUX_REIMB_INVOICE_L L
       WHERE L.INVOICE_LINE_ID = L_LINE_IDS(I);
      LOG('    T2 L' || I || '=' || NVL(L_ST, 'NULL') || ' ' || SUBSTRB(NVL(L_MSG, ''), 1, 200));
      ASSERT_TRUE(NVL(L_ST, '#') = 'ERROR',
                  'T2 line' || I || ' status ERROR, actual=' || NVL(L_ST, 'NULL'));
      IF I <= 2 THEN
         L_MSG_A := L_MSG;
         ASSERT_TRUE(INSTR(NVL(L_MSG, ''), C_PO_A) > 0,
                     'T2 line' || I || ' msg names own PO ' || C_PO_A);
      ELSE
         L_MSG_B := L_MSG;
         ASSERT_TRUE(INSTR(NVL(L_MSG, ''), C_PO_B) > 0,
                     'T2 line' || I || ' msg names own PO ' || C_PO_B);
      END IF;
   END LOOP;

   -- 关键回归点：两组消息必须不同，证明第二组不是被第一组消息覆盖
   ASSERT_TRUE(NVL(L_MSG_A, 'a') <> NVL(L_MSG_B, 'b'),
               'T2 group A/B messages are distinct (no first-error-only overwrite)');

   LOG('============================================================');
   LOG('SUMMARY PASS=' || L_PASS || ' FAIL=' || L_FAIL);
   LOG('============================================================');

   IF L_FAIL > 0 THEN
      RAISE_APPLICATION_ERROR(-20991, 'V2.4 e2e FAILED fail_count=' || L_FAIL);
   END IF;
END;
/
EXIT
