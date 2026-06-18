SET SERVEROUTPUT ON SIZE 1000000
SET TIMING ON
SET LINESIZE 260
SET PAGESIZE 500
SET VERIFY OFF
SET FEEDBACK ON
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT 验证 APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE
PROMPT RETCODE 汇总口径: 0=全部成功, 1=部分失败, 2=全部失败
PROMPT 说明: 脚本会基于 UAT 已验证成功样本 ER55303367 克隆测试数据。
PROMPT ============================================================

COLUMN CASE_NAME FORMAT A18
COLUMN GROUP_ID FORMAT A30
COLUMN INVOICE_NUM FORMAT A35
COLUMN EXPECTED_RETCODE FORMAT A8
COLUMN ACTUAL_RETCODE FORMAT A8
COLUMN RESULT_FLAG FORMAT A8
COLUMN ERRBUF FORMAT A120
COLUMN INT_STATUS FORMAT A20
COLUMN INT_CODE FORMAT A30
COLUMN INT_MES FORMAT A120
COLUMN OBJECT_VERSION_NUMBER FORMAT 999999
COLUMN REQUEST_ID FORMAT 999999999999
COLUMN AP_CNT FORMAT 999999

COLUMN TEST_PREFIX NEW_VALUE TEST_PREFIX NOPRINT

SELECT 'CXRI' || TO_CHAR(SYSDATE, 'MMDDHH24MISS') TEST_PREFIX FROM DUAL;

DECLARE
   L_PREFIX        VARCHAR2(30) := '&TEST_PREFIX';
   L_SAMPLE_ID     NUMBER := 281159;
   L_CASE0_GROUP   VARCHAR2(50);
   L_CASE1_GROUP   VARCHAR2(50);
   L_CASE2_GROUP   VARCHAR2(50);
   L_CASE0_OK      VARCHAR2(50);
   L_CASE1_OK      VARCHAR2(50);
   L_CASE1_BAD     VARCHAR2(50);
   L_CASE2_BAD     VARCHAR2(50);
   L_NEW_ID        NUMBER;

   PROCEDURE CLONE_HEAD(P_NEW_ID      IN NUMBER,
                        P_INVOICE_NUM IN VARCHAR2,
                        P_GROUP_ID    IN VARCHAR2) IS
   BEGIN
      -- 1. 基于 UAT 已验证成功样本复制应付发票头，替换唯一单号和测试分组。
      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
         (INVOICE_INTERFACE_ID,
          INVOICE_NUM,
          INVOICE_TYPE_LOOKUP_CODE,
          BATCH_NAME,
          ORG_ID,
          INVOICE_DATE,
          GL_DATE,
          VENDOR_ID,
          VENDOR_NUM,
          VENDOR_NAME,
          VENDOR_SITE_ID,
          VENDOR_SITE_CODE,
          ENTERED_AMOUNT,
          ENTERED_CURRENCY_CODE,
          DESCRIPTION,
          EXCHANGE_RATE,
          EXCHANGE_RATE_TYPE,
          EXCHANGE_DATE,
          TERMS_ID,
          PAYMENT_METHOD_CODE,
          CHARGE_FLAG,
          LOAD_BATCH,
          LAST_UPDATE_DATE,
          LAST_UPDATED_BY,
          LAST_UPDATE_LOGIN,
          CREATION_DATE,
          CREATED_BY,
          ATTRIBUTE1,
          ATTRIBUTE2,
          ATTRIBUTE3,
          ATTRIBUTE4,
          ATTRIBUTE5,
          ATTRIBUTE6,
          ATTRIBUTE7,
          ATTRIBUTE8,
          ATTRIBUTE9,
          ATTRIBUTE10,
          ATTRIBUTE11,
          ATTRIBUTE12,
          ATTRIBUTE13,
          ATTRIBUTE14,
          ATTRIBUTE15,
          PROXY_USER,
          INTERFACE_ID,
          GROUP_ID,
          EMS_INVOICE_ID,
          EMS_INVOICE_NUM,
          INT_STATUS,
          INT_MES,
          INT_CODE,
          SOURCE,
          OPP_NAME,
          OPP_ACCOUNT_CODE,
          ERP_BANK_PARTY_ID,
          ERP_BRANCH_PARTY_ID,
          ERP_USER_ID,
          OPP_ACCOUNT_NAME,
          OPP_ACCOUNT_BANK,
          OPP_PROVINCE,
          OPP_CITY,
          CAPITAL_MODEL,
          ATTRIBUTE_CATEGORY,
          ATTRIBUTE18,
          ATTRIBUTE19,
          ATTRIBUTE16,
          ATTRIBUTE17,
          SOURCE_ID,
          OBJECT_VERSION_NUMBER,
          REQUEST_ID,
          RECEIVE_START_DATE,
          RECEIVE_END_DATE)
      SELECT P_NEW_ID,
             P_INVOICE_NUM,
             H.INVOICE_TYPE_LOOKUP_CODE,
             NULL,
             H.ORG_ID,
             TRUNC(SYSDATE),
             TRUNC(SYSDATE),
             H.VENDOR_ID,
             H.VENDOR_NUM,
             H.VENDOR_NAME,
             H.VENDOR_SITE_ID,
             H.VENDOR_SITE_CODE,
             H.ENTERED_AMOUNT,
             H.ENTERED_CURRENCY_CODE,
             H.DESCRIPTION,
             H.EXCHANGE_RATE,
             H.EXCHANGE_RATE_TYPE,
             H.EXCHANGE_DATE,
             H.TERMS_ID,
             H.PAYMENT_METHOD_CODE,
             H.CHARGE_FLAG,
             H.LOAD_BATCH,
             SYSDATE,
             FND_GLOBAL.USER_ID,
             FND_GLOBAL.LOGIN_ID,
             SYSDATE,
             FND_GLOBAL.USER_ID,
             H.ATTRIBUTE1,
             H.ATTRIBUTE2,
             H.ATTRIBUTE3,
             H.ATTRIBUTE4,
             H.ATTRIBUTE5,
             H.ATTRIBUTE6,
             H.ATTRIBUTE7,
             H.ATTRIBUTE8,
             H.ATTRIBUTE9,
             H.ATTRIBUTE10,
             H.ATTRIBUTE11,
             H.ATTRIBUTE12,
             H.ATTRIBUTE13,
             H.ATTRIBUTE14,
             H.ATTRIBUTE15,
             H.PROXY_USER,
             H.INTERFACE_ID,
             P_GROUP_ID,
             H.EMS_INVOICE_ID,
             P_INVOICE_NUM,
             'NEW',
             NULL,
             NULL,
             H.SOURCE,
             H.OPP_NAME,
             H.OPP_ACCOUNT_CODE,
             H.ERP_BANK_PARTY_ID,
             H.ERP_BRANCH_PARTY_ID,
             H.ERP_USER_ID,
             H.OPP_ACCOUNT_NAME,
             H.OPP_ACCOUNT_BANK,
             H.OPP_PROVINCE,
             H.OPP_CITY,
             H.CAPITAL_MODEL,
             H.ATTRIBUTE_CATEGORY,
             H.ATTRIBUTE18,
             H.ATTRIBUTE19,
             H.ATTRIBUTE16,
             H.ATTRIBUTE17,
             'SRC_' || P_INVOICE_NUM,
             1,
             NULL,
             H.RECEIVE_START_DATE,
             H.RECEIVE_END_DATE
        FROM EMSTOERP.CUX_REIMB_INVOICE_H H
       WHERE H.INVOICE_INTERFACE_ID = L_SAMPLE_ID;
   END CLONE_HEAD;

   PROCEDURE CLONE_LINES(P_NEW_ID      IN NUMBER,
                         P_INVOICE_NUM IN VARCHAR2) IS
   BEGIN
      -- 2. 成功用例复制样本行；失败用例不复制行，触发单据级业务错误并保留错误信息。
      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
         (INVOICE_INTERFACE_ID,
          INVOICE_LINE_ID,
          LINE_NUMBER,
          DESCRIPTION,
          ENTERED_AMOUNT,
          LAST_UPDATE_DATE,
          LAST_UPDATED_BY,
          LAST_UPDATE_LOGIN,
          CREATION_DATE,
          CREATED_BY,
          ATTRIBUTE1,
          ATTRIBUTE2,
          ATTRIBUTE3,
          ATTRIBUTE4,
          ATTRIBUTE5,
          ATTRIBUTE6,
          ATTRIBUTE7,
          ATTRIBUTE8,
          ATTRIBUTE9,
          ATTRIBUTE10,
          ATTRIBUTE11,
          ATTRIBUTE12,
          ATTRIBUTE13,
          ATTRIBUTE14,
          ATTRIBUTE15,
          CODE_COMBINATION_ID,
          SEGMENT1,
          SEGMENT2,
          SEGMENT3,
          SEGMENT4,
          SEGMENT5,
          SEGMENT6,
          SEGMENT7,
          SEGMENT8,
          SEGMENT9,
          SEGMENT10,
          SEGMENT11,
          SEGMENT12,
          SEGMENT13,
          SEGMENT14,
          SEGMENT15,
          SOURCE_LINE_ID,
          PO_NUMBER,
          ITEM_CODE,
          MATCH_QUANTITY,
          PROCESS_STATUS,
          PROCESS_MSG)
      SELECT P_NEW_ID,
             EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL,
             L.LINE_NUMBER,
             L.DESCRIPTION,
             L.ENTERED_AMOUNT,
             SYSDATE,
             FND_GLOBAL.USER_ID,
             FND_GLOBAL.LOGIN_ID,
             SYSDATE,
             FND_GLOBAL.USER_ID,
             L.ATTRIBUTE1,
             L.ATTRIBUTE2,
             L.ATTRIBUTE3,
             L.ATTRIBUTE4,
             L.ATTRIBUTE5,
             L.ATTRIBUTE6,
             L.ATTRIBUTE7,
             L.ATTRIBUTE8,
             L.ATTRIBUTE9,
             L.ATTRIBUTE10,
             L.ATTRIBUTE11,
             L.ATTRIBUTE12,
             L.ATTRIBUTE13,
             L.ATTRIBUTE14,
             L.ATTRIBUTE15,
             L.CODE_COMBINATION_ID,
             L.SEGMENT1,
             L.SEGMENT2,
             L.SEGMENT3,
             L.SEGMENT4,
             L.SEGMENT5,
             L.SEGMENT6,
             L.SEGMENT7,
             L.SEGMENT8,
             L.SEGMENT9,
             L.SEGMENT10,
             L.SEGMENT11,
             L.SEGMENT12,
             L.SEGMENT13,
             L.SEGMENT14,
             L.SEGMENT15,
             'SRC_LINE_' || P_INVOICE_NUM || '_' || TO_CHAR(ROWNUM),
             L.PO_NUMBER,
             L.ITEM_CODE,
             L.MATCH_QUANTITY,
             'NEW',
             NULL
       FROM EMSTOERP.CUX_REIMB_INVOICE_L L
      WHERE L.INVOICE_INTERFACE_ID = L_SAMPLE_ID;
   END CLONE_LINES;

   PROCEDURE CLONE_PAY_SCHEDULES(P_INVOICE_NUM IN VARCHAR2) IS
   BEGIN
      -- 3. 成功用例必须同步构造待处理付款计划，满足发票生成前置校验。
      INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
         (INTERFACE_ID,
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
          ATTRIBUTE1,
          ATTRIBUTE10,
          ATTRIBUTE11,
          ATTRIBUTE12,
          ATTRIBUTE13,
          ATTRIBUTE14,
          ATTRIBUTE15,
          ATTRIBUTE2,
          ATTRIBUTE3,
          ATTRIBUTE4,
          ATTRIBUTE5,
          ATTRIBUTE6,
          ATTRIBUTE7,
          ATTRIBUTE8,
          ATTRIBUTE9,
          VENDOR_ID,
          ORG_ID,
          INT_MES,
          VENDOR_SITE_ID,
          SOURCE_ID,
          OBJECT_VERSION_NUMBER,
          REQUEST_ID,
          CURRENT_PAY_AMOUNT,
          PAYMENT_RESULT_STATUS,
          PAYMENT_RESULT_MESSAGE)
      SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL,
             P_INVOICE_NUM,
             NULL,
             CPS.DESCRIPTION,
             CPS.CURRENCY_CODE,
             TRUNC(SYSDATE),
             CPS.GROSS_AMOUNT,
             CPS.PAYMENT_AMOUNT,
             CPS.FROZEN_FLAG,
             'N',
             'NEW',
             CPS.PAYMENT_PRIORITY,
             CPS.PAYMENT_METHOD,
             SYSDATE,
             SYSDATE,
             CPS.ATTRIBUTE1,
             CPS.ATTRIBUTE10,
             CPS.ATTRIBUTE11,
             CPS.ATTRIBUTE12,
             CPS.ATTRIBUTE13,
             CPS.ATTRIBUTE14,
             CPS.ATTRIBUTE15,
             CPS.ATTRIBUTE2,
             CPS.ATTRIBUTE3,
             CPS.ATTRIBUTE4,
             CPS.ATTRIBUTE5,
             CPS.ATTRIBUTE6,
             CPS.ATTRIBUTE7,
             CPS.ATTRIBUTE8,
             CPS.ATTRIBUTE9,
             CPS.VENDOR_ID,
             CPS.ORG_ID,
             NULL,
             CPS.VENDOR_SITE_ID,
             'PS_' || P_INVOICE_NUM || '_' || TO_CHAR(ROWNUM),
             1,
             NULL,
             NULL,
             NULL,
             NULL
        FROM (SELECT CPS.*
                FROM EMSTOERP.CUX_PAYMENT_SCHEDULES CPS
               WHERE CPS.EXPENSE_DOC_NUM = 'ER55303367'
               ORDER BY CPS.INTERFACE_ID) CPS;
   END CLONE_PAY_SCHEDULES;

   PROCEDURE RUN_CASE(P_CASE_NAME        IN VARCHAR2,
                      P_COMPANY_CODE     IN NUMBER,
                      P_GROUP_ID         IN VARCHAR2,
                      P_EXPECTED_RETCODE IN VARCHAR2) IS
      L_ERRBUF      VARCHAR2(4000);
      L_RETCODE     VARCHAR2(50);
      L_SUCCESS_CNT NUMBER;
      L_ERROR_CNT   NUMBER;
      L_LOCK_CNT    NUMBER;
   BEGIN
      -- 4. 每个用例都走公开批量入口，按 GROUP_ID 隔离测试数据。
      APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(ERRBUF         => L_ERRBUF,
                                                         RETCODE        => L_RETCODE,
                                                         P_COMPANY_CODE => P_COMPANY_CODE,
                                                         P_BATCH_NAME   => NULL,
                                                         P_GROUP_ID     => P_GROUP_ID,
                                                         P_INVOICE_NUM  => NULL);

      SELECT SUM(CASE WHEN H.INT_STATUS = 'COMPLETE' THEN 1 ELSE 0 END),
             SUM(CASE WHEN H.INT_STATUS IN ('ERROR', 'IMPORT_SUCCESS', 'VALIDATE_FAILED') THEN 1 ELSE 0 END),
             SUM(CASE WHEN NVL(H.OBJECT_VERSION_NUMBER, 1) = 2 THEN 1 ELSE 0 END)
        INTO L_SUCCESS_CNT,
             L_ERROR_CNT,
             L_LOCK_CNT
        FROM EMSTOERP.CUX_REIMB_INVOICE_H H
       WHERE H.GROUP_ID = P_GROUP_ID;

      DBMS_OUTPUT.PUT_LINE(P_CASE_NAME || '|GROUP_ID=' || P_GROUP_ID ||
                           '|EXPECTED=' || P_EXPECTED_RETCODE ||
                           '|ACTUAL=' || NVL(L_RETCODE, '<NULL>') ||
                           '|SUCCESS=' || NVL(TO_CHAR(L_SUCCESS_CNT), '0') ||
                           '|ERROR=' || NVL(TO_CHAR(L_ERROR_CNT), '0') ||
                           '|LOCKED=' || NVL(TO_CHAR(L_LOCK_CNT), '0') ||
                           '|ERRBUF=' || SUBSTR(NVL(L_ERRBUF, '<NULL>'), 1, 500));

      IF NVL(L_RETCODE, '#NULL#') <> P_EXPECTED_RETCODE THEN
         RAISE_APPLICATION_ERROR(-20001,
                                 P_CASE_NAME || ' RETCODE 不符合预期，期望=' ||
                                 P_EXPECTED_RETCODE || '，实际=' || NVL(L_RETCODE, '<NULL>') ||
                                 '，ERRBUF=' || SUBSTR(NVL(L_ERRBUF, '<NULL>'), 1, 500));
      END IF;
   END RUN_CASE;
BEGIN
   -- 0. 初始化 EBS 上下文，保持与历史应付发票成功验证脚本一致。
   DBMS_SESSION.RESET_PACKAGE;
   FND_GLOBAL.APPS_INITIALIZE(USER_ID      => 0,
                              RESP_ID      => 50833,
                              RESP_APPL_ID => 200);
   MO_GLOBAL.INIT('SQLAP');
   MO_GLOBAL.SET_POLICY_CONTEXT('S', 152);

   L_CASE0_GROUP := L_PREFIX || '_G0';
   L_CASE1_GROUP := L_PREFIX || '_G1';
   L_CASE2_GROUP := L_PREFIX || '_G2';
   L_CASE0_OK    := L_PREFIX || '_0OK';
   L_CASE1_OK    := L_PREFIX || '_1OK';
   L_CASE1_BAD   := L_PREFIX || '_1BAD';
   L_CASE2_BAD   := L_PREFIX || '_2BAD';

   -- 5. 构造全部成功用例。
   L_NEW_ID := EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL;
   CLONE_HEAD(L_NEW_ID, L_CASE0_OK, L_CASE0_GROUP);
   CLONE_LINES(L_NEW_ID, L_CASE0_OK);
   CLONE_PAY_SCHEDULES(L_CASE0_OK);

   -- 6. 构造部分失败用例：一张完整发票 + 一张缺付款计划发票。
   L_NEW_ID := EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL;
   CLONE_HEAD(L_NEW_ID, L_CASE1_OK, L_CASE1_GROUP);
   CLONE_LINES(L_NEW_ID, L_CASE1_OK);
   CLONE_PAY_SCHEDULES(L_CASE1_OK);

   L_NEW_ID := EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL;
   CLONE_HEAD(L_NEW_ID, L_CASE1_BAD, L_CASE1_GROUP);

   -- 7. 构造全部失败用例：一张缺付款计划发票。
   L_NEW_ID := EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL;
   CLONE_HEAD(L_NEW_ID, L_CASE2_BAD, L_CASE2_GROUP);

   COMMIT;

   DBMS_OUTPUT.PUT_LINE('TEST_PREFIX=' || L_PREFIX);
   DBMS_OUTPUT.PUT_LINE('CASE0_GROUP=' || L_CASE0_GROUP);
   DBMS_OUTPUT.PUT_LINE('CASE1_GROUP=' || L_CASE1_GROUP);
   DBMS_OUTPUT.PUT_LINE('CASE2_GROUP=' || L_CASE2_GROUP);

   RUN_CASE('ALL_SUCCESS', 100, L_CASE0_GROUP, '0');
   RUN_CASE('PARTIAL_FAILURE', 100, L_CASE1_GROUP, '1');
   RUN_CASE('ALL_FAILURE', 100, L_CASE2_GROUP, '2');
END;
/

PROMPT
PROMPT 结果明细：头表状态和错误信息
SELECT CASE
          WHEN H.GROUP_ID = '&TEST_PREFIX' || '_G0' THEN
           'ALL_SUCCESS'
          WHEN H.GROUP_ID = '&TEST_PREFIX' || '_G1' THEN
           'PARTIAL_FAILURE'
          WHEN H.GROUP_ID = '&TEST_PREFIX' || '_G2' THEN
           'ALL_FAILURE'
       END CASE_NAME,
       H.GROUP_ID,
       H.INVOICE_NUM,
       H.INT_STATUS,
       H.INT_CODE,
       SUBSTR(H.INT_MES, 1, 120) INT_MES,
       H.OBJECT_VERSION_NUMBER,
       H.REQUEST_ID
  FROM EMSTOERP.CUX_REIMB_INVOICE_H H
 WHERE H.GROUP_ID IN ('&TEST_PREFIX' || '_G0',
                      '&TEST_PREFIX' || '_G1',
                      '&TEST_PREFIX' || '_G2')
 ORDER BY H.GROUP_ID,
          H.INVOICE_NUM;

PROMPT
PROMPT 结果明细：成功用例 AP 发票数量
SELECT H.INVOICE_NUM,
       COUNT(AIA.INVOICE_ID) AP_CNT
  FROM EMSTOERP.CUX_REIMB_INVOICE_H H,
       AP.AP_INVOICES_ALL AIA
 WHERE H.GROUP_ID = '&TEST_PREFIX' || '_G0'
   AND AIA.INVOICE_NUM(+) = H.INVOICE_NUM
   AND AIA.ORG_ID(+) = 152
 GROUP BY H.INVOICE_NUM
 ORDER BY H.INVOICE_NUM;

PROMPT ============================================================
PROMPT PROCESS_REIMB_INVOICE RETCODE 验证脚本执行结束
PROMPT ============================================================

EXIT;
