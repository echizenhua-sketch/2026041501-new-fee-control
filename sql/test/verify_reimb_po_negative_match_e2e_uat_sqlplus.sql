-- ============================================================================
-- 功能：UAT 端到端回放 MATCH_QUANTITY 负数冲减已开票接收
-- 作者：echizen_hua
-- 日期：2026-07-23
-- 样本：
--   PO=26051000003, ITEM=WX664011, RCV_TRANSACTION_ID=25854492
--   公司编码=101 / ORG_ID=124, 供应商=1312699 / 地点=1122017
--   历史已开票约 700，本次冲减 -10
-- 步骤：
--   1. 造 HEC 应付头/行 + 付款计划（NEW）
--   2. 调用 PROCESS_REIMB_INVOICE
--   3. 校验接口状态、行状态、预占表、AP 负数量行
--   4. 清理中间表测试数据（AP 正式发票保留并标注测试号，便于核对）
-- ============================================================================

SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER OSERROR EXIT FAILURE
WHENEVER SQLERROR EXIT SQL.SQLCODE

COLUMN ENV_INFO FORMAT A80
COLUMN INVOICE_NUM FORMAT A40
COLUMN PROCESS_MSG FORMAT A100
COLUMN INT_MES FORMAT A100
COLUMN STATUS FORMAT A12

PROMPT ============================================================
PROMPT UAT E2E: negative MATCH_QUANTITY PO receipt credit match
PROMPT ============================================================

SELECT SYS_CONTEXT('USERENV','DB_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','SERVICE_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','CURRENT_USER') AS ENV_INFO
  FROM DUAL;

PROMPT
PROMPT 0. 前置：包状态与负数量源码/约束
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS
  FROM USER_OBJECTS
 WHERE OBJECT_NAME IN ('CUX_PROCESS_DOC_HEC_UTIL_PKG',
                       'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG',
                       'CUX_PROCESS_DOC_HEC_PCK')
 ORDER BY 1, 2;

SELECT CONSTRAINT_NAME, SEARCH_CONDITION_VC
  FROM USER_CONSTRAINTS
 WHERE TABLE_NAME = 'CUX_HEC_PO_RCV_MATCH_QTY'
   AND CONSTRAINT_NAME = 'CUX_HEC_PO_RCV_MATCH_QTY_C3';

DECLARE
   L_PREFIX           VARCHAR2(40) := 'UAT_NEG_' || TO_CHAR(SYSDATE, 'MMDDHH24MISS');
   L_INVOICE_NUM      VARCHAR2(50) := L_PREFIX;
   -- GROUP_ID 在处理包中用于 GET_USER_ID，必须是有效费控用户编码（PER_ALL_PEOPLE_F.ATTRIBUTE2）
   L_GROUP_ID         VARCHAR2(50) := '10004020';
   L_HEAD_ID          NUMBER;
   L_LINE_ID          NUMBER;
   L_PS_ID            NUMBER;
   L_ERRBUF           VARCHAR2(4000);
   L_RETCODE          VARCHAR2(50);
   L_INT_STATUS       VARCHAR2(50);
   L_INT_CODE         VARCHAR2(50);
   L_INT_MES          VARCHAR2(1000);
   L_LINE_STATUS      VARCHAR2(50);
   L_LINE_MSG         VARCHAR2(1000);
   L_MATCH_CNT        NUMBER;
   L_MATCH_QTY_SUM    NUMBER;
   L_AP_CNT           NUMBER;
   L_AP_ID            NUMBER;
   L_AP_NUM           VARCHAR2(50);
   L_AP_TYPE          VARCHAR2(25);
   L_AP_NEG_QTY       NUMBER;
   L_AP_NEG_AMT       NUMBER;
   L_AP_LINE_CNT      NUMBER;
   L_PASS             NUMBER := 0;
   L_FAIL             NUMBER := 0;

   -- 固定样本
   C_PO_NUMBER        CONSTANT VARCHAR2(30) := '26051000003';
   C_ITEM_CODE        CONSTANT VARCHAR2(40) := 'WX664011';
   C_RCV_TXN_ID       CONSTANT NUMBER := 25854492;
   C_COMPANY_CODE     CONSTANT NUMBER := 101;
   C_ORG_ID           CONSTANT NUMBER := 124;
   C_VENDOR_ID        CONSTANT NUMBER := 1312699;
   C_VENDOR_SITE_ID   CONSTANT NUMBER := 1122017;
   C_VENDOR_NUM       CONSTANT VARCHAR2(30) := '129420';
   C_VENDOR_NAME      CONSTANT VARCHAR2(240) := '诏安县乐升玩具有限公司';
   C_VENDOR_SITE_CODE CONSTANT VARCHAR2(30) := '乐升';
   C_CURRENCY         CONSTANT VARCHAR2(10) := 'CNY';
   C_UNIT_PRICE       CONSTANT NUMBER := 1.09469;
   C_MATCH_QTY        CONSTANT NUMBER := -10;
   C_AMOUNT           CONSTANT NUMBER := ROUND(C_MATCH_QTY * C_UNIT_PRICE, 2); -- -10.95

   PROCEDURE ASSERT_TRUE(P_COND IN BOOLEAN, P_MSG IN VARCHAR2) IS
   BEGIN
      IF P_COND THEN
         L_PASS := L_PASS + 1;
         DBMS_OUTPUT.PUT_LINE('[PASS] ' || P_MSG);
      ELSE
         L_FAIL := L_FAIL + 1;
         DBMS_OUTPUT.PUT_LINE('[FAIL] ' || P_MSG);
         RAISE_APPLICATION_ERROR(-20980, P_MSG);
      END IF;
   END ASSERT_TRUE;
BEGIN
   DBMS_OUTPUT.PUT_LINE('TEST_INVOICE_NUM=' || L_INVOICE_NUM);
   DBMS_OUTPUT.PUT_LINE('SAMPLE PO=' || C_PO_NUMBER ||
                        ' ITEM=' || C_ITEM_CODE ||
                        ' RT=' || C_RCV_TXN_ID ||
                        ' MATCH_QTY=' || C_MATCH_QTY ||
                        ' AMOUNT=' || C_AMOUNT);

   -- 1. 分配接口 ID
   SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL INTO L_HEAD_ID FROM DUAL;
   SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE_ID FROM DUAL;
   SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_PS_ID FROM DUAL;

   -- 2. 写入应付头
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
       TERMS_ID,
       PAYMENT_METHOD_CODE,
       LAST_UPDATE_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_LOGIN,
       CREATION_DATE,
       CREATED_BY,
       GROUP_ID,
       EMS_INVOICE_ID,
       EMS_INVOICE_NUM,
       INT_STATUS,
       INT_MES,
       INT_CODE,
       SOURCE,
       SOURCE_ID,
       OBJECT_VERSION_NUMBER,
       REQUEST_ID,
       RECEIVE_START_DATE,
       RECEIVE_END_DATE,
       ATTRIBUTE1,
       PROXY_USER)
   VALUES
      (L_HEAD_ID,
       L_INVOICE_NUM,
       'CREDIT', -- HEC 故意传 CREDIT；有 PO 匹配成功行时应被处理包强制为 MIXED
       NULL,
       C_COMPANY_CODE,
       TRUNC(SYSDATE),
       TRUNC(SYSDATE),
       C_VENDOR_ID,
       C_VENDOR_NUM,
       C_VENDOR_NAME,
       C_VENDOR_SITE_ID,
       C_VENDOR_SITE_CODE,
       C_AMOUNT,
       C_CURRENCY,
       'UAT negative MATCH_QUANTITY e2e ' || L_INVOICE_NUM,
       NULL,
       NULL,
       SYSDATE,
       NVL(FND_GLOBAL.USER_ID, -1),
       NVL(FND_GLOBAL.LOGIN_ID, -1),
       SYSDATE,
       NVL(FND_GLOBAL.USER_ID, -1),
       L_GROUP_ID,
       L_HEAD_ID,
       L_INVOICE_NUM,
       'NEW',
       NULL,
       NULL,
       'N_HEC',
       TO_CHAR(L_HEAD_ID),
       1,
       NULL,
       DATE '2026-05-01',
       DATE '2026-05-31',
       '对公支付单',
       'N_HEC');

   -- 3. 写入应付行（负数量）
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
       SEGMENT1,
       SEGMENT2,
       SEGMENT3,
       SEGMENT4,
       SEGMENT5,
       SEGMENT6,
       SEGMENT7,
       SOURCE_LINE_ID,
       PO_NUMBER,
       ITEM_CODE,
       MATCH_QUANTITY,
       PROCESS_STATUS,
       PROCESS_MSG)
   VALUES
      (L_HEAD_ID,
       L_LINE_ID,
       1,
       'UAT neg match line',
       C_AMOUNT,
       SYSDATE,
       NVL(FND_GLOBAL.USER_ID, -1),
       NVL(FND_GLOBAL.LOGIN_ID, -1),
       SYSDATE,
       NVL(FND_GLOBAL.USER_ID, -1),
       '101',
       '0',
       '66020108',
       '0',
       '0',
       '0',
       '0',
       L_INVOICE_NUM || '-1',
       C_PO_NUMBER,
       C_ITEM_CODE,
       C_MATCH_QTY,
       'NEW',
       NULL);

   -- 4. 写入待处理付款计划（生成 AP 前强校验）
   INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
      (INTERFACE_ID,
       EXPENSE_DOC_NUM,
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
       SOURCE_ID,
       OBJECT_VERSION_NUMBER,
       REQUEST_ID,
       SOURCE_CODE)
   VALUES
      (L_PS_ID,
       L_INVOICE_NUM,
       'UAT neg match pay schedule',
       C_CURRENCY,
       TRUNC(SYSDATE),
       C_AMOUNT,
       C_AMOUNT,
       'N',
       'N',
       'NEW',
       99,
       NULL,
       SYSDATE,
       SYSDATE,
       C_VENDOR_ID,
       C_COMPANY_CODE,
       C_VENDOR_SITE_ID,
       TO_CHAR(L_PS_ID),
       1,
       NULL,
       'N_HEC');

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('SEED OK HEAD_ID=' || L_HEAD_ID ||
                        ' LINE_ID=' || L_LINE_ID ||
                        ' PS_ID=' || L_PS_ID);

   -- 5. 调用处理入口
   APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(ERRBUF         => L_ERRBUF,
                                                      RETCODE        => L_RETCODE,
                                                      P_COMPANY_CODE => TO_CHAR(C_COMPANY_CODE),
                                                      P_BATCH_NAME   => NULL,
                                                      P_GROUP_ID     => L_GROUP_ID,
                                                      P_INVOICE_NUM  => L_INVOICE_NUM);

   DBMS_OUTPUT.PUT_LINE('PROCESS RETCODE=' || NVL(L_RETCODE, '<NULL>'));
   DBMS_OUTPUT.PUT_LINE('PROCESS ERRBUF=' || NVL(L_ERRBUF, '<NULL>'));

   -- 6. 回查接口头/行
   SELECT H.INT_STATUS, H.INT_CODE, SUBSTRB(H.INT_MES, 1, 1000)
     INTO L_INT_STATUS, L_INT_CODE, L_INT_MES
     FROM CUX_REIMB_INVOICE_H H
    WHERE H.INVOICE_INTERFACE_ID = L_HEAD_ID;

   SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 1000)
     INTO L_LINE_STATUS, L_LINE_MSG
     FROM CUX_REIMB_INVOICE_L L
    WHERE L.INVOICE_LINE_ID = L_LINE_ID;

   DBMS_OUTPUT.PUT_LINE('HEAD INT_STATUS=' || L_INT_STATUS ||
                        ' INT_CODE=' || L_INT_CODE ||
                        ' INT_MES=' || L_INT_MES);
   DBMS_OUTPUT.PUT_LINE('LINE PROCESS_STATUS=' || L_LINE_STATUS ||
                        ' PROCESS_MSG=' || L_LINE_MSG);

   -- 7. 预占表
   SELECT COUNT(*), NVL(SUM(Q.RESERVED_QTY), 0)
     INTO L_MATCH_CNT, L_MATCH_QTY_SUM
     FROM CUX_HEC_PO_RCV_MATCH_QTY Q
    WHERE Q.INVOICE_INTERFACE_ID = L_HEAD_ID
      AND Q.INVOICE_LINE_ID = L_LINE_ID
      AND Q.RCV_TRANSACTION_ID = C_RCV_TXN_ID
      AND Q.STATUS IN ('NEW', 'COMPLETED');

   DBMS_OUTPUT.PUT_LINE('MATCH_QTY_CNT=' || L_MATCH_CNT ||
                        ' RESERVED_QTY_SUM=' || L_MATCH_QTY_SUM);

   -- 8. AP 结果
   SELECT COUNT(*), MAX(AIA.INVOICE_ID), MAX(AIA.INVOICE_NUM),
          MAX(AIA.INVOICE_TYPE_LOOKUP_CODE)
     INTO L_AP_CNT, L_AP_ID, L_AP_NUM, L_AP_TYPE
     FROM AP_INVOICES_ALL AIA
    WHERE AIA.INVOICE_NUM = L_INVOICE_NUM
       OR AIA.INVOICE_NUM LIKE L_INVOICE_NUM || '-%';

   IF L_AP_ID IS NOT NULL THEN
      -- 仅统计 PO 匹配 ITEM 行（排除 AP 自动税行等），验证负数量冲减本身
      SELECT NVL(SUM(NVL(AIL.QUANTITY_INVOICED, 0)), 0),
             NVL(SUM(NVL(AIL.AMOUNT, 0)), 0),
             COUNT(*)
        INTO L_AP_NEG_QTY, L_AP_NEG_AMT, L_AP_LINE_CNT
        FROM AP_INVOICE_LINES_ALL AIL
       WHERE AIL.INVOICE_ID = L_AP_ID
         AND NVL(AIL.CANCELLED_FLAG, 'N') = 'N'
         AND AIL.LINE_TYPE_LOOKUP_CODE = 'ITEM'
         AND AIL.RCV_TRANSACTION_ID = C_RCV_TXN_ID;
   ELSE
      L_AP_NEG_QTY := NULL;
      L_AP_NEG_AMT := NULL;
      L_AP_LINE_CNT := 0;
   END IF;

   DBMS_OUTPUT.PUT_LINE('AP_CNT=' || L_AP_CNT ||
                        ' AP_ID=' || NVL(TO_CHAR(L_AP_ID), 'NULL') ||
                        ' AP_NUM=' || NVL(L_AP_NUM, 'NULL') ||
                        ' AP_TYPE=' || NVL(L_AP_TYPE, 'NULL') ||
                        ' AP_LINE_CNT=' || L_AP_LINE_CNT ||
                        ' AP_QTY_SUM=' || NVL(TO_CHAR(L_AP_NEG_QTY), 'NULL') ||
                        ' AP_AMT_SUM=' || NVL(TO_CHAR(L_AP_NEG_AMT), 'NULL'));

   -- 9. 断言
   ASSERT_TRUE(NVL(L_RETCODE, '2') IN ('0', '1'),
               'PROCESS RETCODE 应为 0/1，实际=' || NVL(L_RETCODE, 'NULL') ||
               ' ERRBUF=' || NVL(L_ERRBUF, 'NULL'));

   ASSERT_TRUE(L_LINE_STATUS = 'COMPLETE',
               '行 PROCESS_STATUS=COMPLETE，实际=' || NVL(L_LINE_STATUS, 'NULL') ||
               ' MSG=' || NVL(L_LINE_MSG, 'NULL'));

   ASSERT_TRUE(INSTR(NVL(L_LINE_MSG, '#'), 'PO 匹配信息不完整') = 0,
               '行消息不应再是“PO 匹配信息不完整”');

   ASSERT_TRUE(L_MATCH_CNT > 0,
               '应写入负数量预占记录，实际 CNT=' || L_MATCH_CNT);

   ASSERT_TRUE(L_MATCH_QTY_SUM = C_MATCH_QTY,
               '预占 RESERVED_QTY 合计应为 ' || C_MATCH_QTY ||
               '，实际=' || L_MATCH_QTY_SUM);

   ASSERT_TRUE(L_INT_STATUS IN ('COMPLETE', 'IMPORT_SUCCESS', 'VALIDATE_FAILED'),
               '头状态应完成/导入成功/验证失败，实际=' || NVL(L_INT_STATUS, 'NULL') ||
               ' MES=' || NVL(L_INT_MES, 'NULL'));

   ASSERT_TRUE(L_AP_CNT > 0 AND L_AP_ID IS NOT NULL,
               '应生成 AP 发票，实际 AP_CNT=' || L_AP_CNT);

   ASSERT_TRUE(NVL(L_AP_TYPE, '#NULL#') = 'MIXED',
               '有 PO 匹配成功行时 AP 类型应为 MIXED，实际=' || NVL(L_AP_TYPE, 'NULL') ||
               '（HEC 传入 CREDIT 应被覆盖）');

   ASSERT_TRUE(L_AP_LINE_CNT >= 1,
               '应至少生成 1 条匹配 ITEM 行，实际=' || L_AP_LINE_CNT);

   ASSERT_TRUE(NVL(L_AP_NEG_QTY, 0) = C_MATCH_QTY,
               'AP 匹配 ITEM 行数量合计应为 ' || C_MATCH_QTY ||
               '，实际=' || NVL(TO_CHAR(L_AP_NEG_QTY), 'NULL'));

   ASSERT_TRUE(NVL(L_AP_NEG_AMT, 0) = C_AMOUNT,
               'AP 匹配 ITEM 行金额合计应为 ' || C_AMOUNT ||
               '，实际=' || NVL(TO_CHAR(L_AP_NEG_AMT), 'NULL'));

   DBMS_OUTPUT.PUT_LINE('E2E ASSERT PASS=' || L_PASS || ' FAIL=' || L_FAIL);
   DBMS_OUTPUT.PUT_LINE('KEEP_AP_INVOICE_ID=' || NVL(TO_CHAR(L_AP_ID), 'NULL') ||
                        ' KEEP_AP_INVOICE_NUM=' || NVL(L_AP_NUM, 'NULL'));
   DBMS_OUTPUT.PUT_LINE('KEEP_HEC_HEAD_ID=' || L_HEAD_ID ||
                        ' KEEP_HEC_LINE_ID=' || L_LINE_ID);
END;
/

PROMPT
PROMPT 结果明细：HEC 头/行
SELECT H.INVOICE_INTERFACE_ID,
       H.INVOICE_NUM,
       H.INT_STATUS,
       H.INT_CODE,
       SUBSTR(H.INT_MES, 1, 200) INT_MES
  FROM CUX_REIMB_INVOICE_H H
 WHERE H.INVOICE_NUM LIKE 'UAT_NEG_%'
   AND H.CREATION_DATE > SYSDATE - 1/24
 ORDER BY H.INVOICE_INTERFACE_ID DESC
 FETCH FIRST 5 ROWS ONLY;

SELECT L.INVOICE_INTERFACE_ID,
       L.INVOICE_LINE_ID,
       L.LINE_NUMBER,
       L.PO_NUMBER,
       L.ITEM_CODE,
       L.MATCH_QUANTITY,
       L.PROCESS_STATUS,
       SUBSTR(L.PROCESS_MSG, 1, 160) PROCESS_MSG
  FROM CUX_REIMB_INVOICE_L L
 WHERE L.INVOICE_INTERFACE_ID IN (
         SELECT H.INVOICE_INTERFACE_ID
           FROM CUX_REIMB_INVOICE_H H
          WHERE H.INVOICE_NUM LIKE 'UAT_NEG_%'
            AND H.CREATION_DATE > SYSDATE - 1/24
       )
 ORDER BY L.INVOICE_INTERFACE_ID DESC, L.LINE_NUMBER
 FETCH FIRST 10 ROWS ONLY;

PROMPT
PROMPT 结果明细：预占表
SELECT Q.MATCH_QTY_ID,
       Q.INVOICE_NUM,
       Q.RCV_TRANSACTION_ID,
       Q.RESERVED_QTY,
       Q.AVAILABLE_QTY,
       Q.ERP_AVAILABLE_QTY,
       Q.STATUS,
       Q.UNIT_PRICE,
       Q.RESERVED_AMOUNT
  FROM CUX_HEC_PO_RCV_MATCH_QTY Q
 WHERE Q.INVOICE_NUM LIKE 'UAT_NEG_%'
   AND Q.CREATION_DATE > SYSDATE - 1/24
 ORDER BY Q.MATCH_QTY_ID DESC
 FETCH FIRST 10 ROWS ONLY;

PROMPT
PROMPT 结果明细：AP 发票行
SELECT AIA.INVOICE_ID,
       AIA.INVOICE_NUM,
       AIA.INVOICE_AMOUNT,
       AIA.INVOICE_TYPE_LOOKUP_CODE,
       AIL.LINE_NUMBER,
       AIL.QUANTITY_INVOICED,
       AIL.UNIT_PRICE,
       AIL.AMOUNT,
       AIL.RCV_TRANSACTION_ID,
       AIL.MATCH_TYPE
  FROM AP_INVOICES_ALL AIA
  JOIN AP_INVOICE_LINES_ALL AIL ON AIL.INVOICE_ID = AIA.INVOICE_ID
 WHERE AIA.INVOICE_NUM LIKE 'UAT_NEG_%'
   AND AIA.CREATION_DATE > SYSDATE - 1/24
 ORDER BY AIA.INVOICE_ID DESC, AIL.LINE_NUMBER
 FETCH FIRST 20 ROWS ONLY;

PROMPT ============================================================
PROMPT E2E DONE
PROMPT ============================================================

EXIT;
