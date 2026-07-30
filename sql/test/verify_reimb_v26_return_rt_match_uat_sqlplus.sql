-- ============================================================================
-- 功能：V2.8 UAT 验证退货 RT 绑定组按原始 RECEIVE 毛接收生成同票正负接口行，并覆盖多负数行预占不重复扣减
-- 作者：echizen_hua
-- 日期：2026-07-30
-- 覆盖：
--   1. 静态检查：代码只取 RETURN TO RECEIVING，不取 RETURN TO VENDOR
--   2. 真实退货样本造 HEC 同票正负单据：正数绑定源 RECEIVE 毛接收，负数绑定退货 RT
--   3. 同一退货样本数量不足：预检 1045，且消息禁止 fallback 旧冲减逻辑
--   4. 无退货样本：保留旧 RECEIVE 冲减 fallback 静态分支
--   5. 同票多负数行：前序行占用退货 RT 后，后续行仍能吃满剩余退货量，不重复扣占用
--   6. AMOUNT 负匹配：保持 1046 静态分支
-- ============================================================================
SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 260
SET PAGESIZE 300
SET FEEDBACK ON
SET VERIFY OFF
SET DEFINE OFF
WHENEVER OSERROR EXIT FAILURE
WHENEVER SQLERROR EXIT SQL.SQLCODE

COLUMN ENV_INFO FORMAT A80
COLUMN OBJECT_TYPE FORMAT A20
COLUMN STATUS FORMAT A12
COLUMN INVOICE_NUM FORMAT A40
COLUMN INT_MES FORMAT A120
COLUMN PROCESS_MSG FORMAT A120

PROMPT ============================================================
PROMPT V2.8 return RT gross receive match verification
PROMPT ============================================================

SELECT SYS_CONTEXT('USERENV','DB_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','SERVICE_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','CURRENT_USER') AS ENV_INFO
  FROM DUAL;

SELECT OBJECT_TYPE, STATUS, TO_CHAR(LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS') LAST_DDL
  FROM USER_OBJECTS
 WHERE OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
 ORDER BY OBJECT_TYPE;

DECLARE
   L_PASS              NUMBER := 0;
   L_FAIL              NUMBER := 0;
   L_SKIP              NUMBER := 0;
   L_SRC_CNT           NUMBER;
   L_TS                VARCHAR2(20) := TO_CHAR(SYSDATE, 'MMDDHH24MISS');
   L_GROUP_ID          VARCHAR2(50) := '10004020';
   L_RETCODE           VARCHAR2(50);
   L_ERRBUF            VARCHAR2(4000);
   L_HEAD_ID           NUMBER;
   L_LINE_ID           NUMBER;
   L_PS_ID             NUMBER;
   L_NUM               VARCHAR2(50);
   L_INT_STATUS        VARCHAR2(50);
   L_INT_CODE          VARCHAR2(50);
   L_INT_MES           VARCHAR2(1000);
   L_LINE_STATUS       VARCHAR2(50);
   L_LINE_MSG          VARCHAR2(1000);
   L_AP_CNT            NUMBER;
   L_NEG_RTR_CNT       NUMBER;
   L_NEG_RECV_CNT      NUMBER;
   L_PAIR_POS_RCV_CNT  NUMBER;
   L_PAIR_NEG_RTR_CNT  NUMBER;
   L_PAIR_NEG_RECV_CNT NUMBER;
   L_PAIR_POS_QTY      NUMBER;
   L_PAIR_NEG_QTY      NUMBER;
   L_PAIR_NET_QTY      NUMBER;
   L_PAIR_LINE_CNT     NUMBER;
   L_MATCH_QTY         NUMBER;
   L_OVER_QTY          NUMBER;
   L_AMOUNT            NUMBER;
   L_MULTI_HEAD_ID     NUMBER;
   L_MULTI_NUM         VARCHAR2(50);
   L_MULTI_LINE1_ID    NUMBER;
   L_MULTI_LINE2_ID    NUMBER;
   L_MULTI_TOTAL_QTY   NUMBER;
   L_MULTI_LINE1_QTY   NUMBER;
   L_MULTI_LINE2_QTY   NUMBER;
   L_MULTI_AP_QTY      NUMBER;
   L_MULTI_AP_LINE_CNT NUMBER;
   L_MULTI_COMP_CNT    NUMBER;
   L_MULTI_FIRST_RT    NUMBER;
   L_MULTI_SECOND_RT   NUMBER;
   L_MULTI_FIRST_QTY   NUMBER;
   L_MULTI_SECOND_QTY  NUMBER;

   L_PO_NUMBER         VARCHAR2(30);
   L_ITEM_CODE         VARCHAR2(40);
   L_RETURN_RT_ID      NUMBER;
   L_RETURN_QTY        NUMBER;
   L_SOURCE_RCV_RT_ID  NUMBER;
   L_SOURCE_RCV_QTY    NUMBER;
   L_VENDOR_ID         NUMBER;
   L_VENDOR_SITE_ID    NUMBER;
   L_VENDOR_NUM        VARCHAR2(30);
   L_VENDOR_NAME       VARCHAR2(240);
   L_VENDOR_SITE_CODE  VARCHAR2(30);
   L_COMPANY_CODE      NUMBER;
   L_ORG_ID            NUMBER;
   L_CURRENCY          VARCHAR2(15);
   L_UNIT_PRICE        NUMBER;
   L_RCV_START         DATE;
   L_RCV_END           DATE;

   PROCEDURE LOG(P_MSG IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(P_MSG);
   END LOG;

   PROCEDURE ASSERT_TRUE(P_COND IN BOOLEAN, P_MSG IN VARCHAR2) IS
   BEGIN
      IF P_COND THEN
         L_PASS := L_PASS + 1;
         LOG('[PASS] ' || P_MSG);
      ELSE
         L_FAIL := L_FAIL + 1;
         LOG('[FAIL] ' || P_MSG);
         RAISE_APPLICATION_ERROR(-20986, P_MSG);
      END IF;
   END ASSERT_TRUE;

   PROCEDURE ASSERT_SKIP(P_MSG IN VARCHAR2) IS
   BEGIN
      L_SKIP := L_SKIP + 1;
      LOG('[SKIP] ' || P_MSG);
   END ASSERT_SKIP;

   PROCEDURE LOAD_RETURN_SAMPLE IS
   BEGIN
      -- 1. 取一个真实 QUANTITY 匹配基 RETURN TO RECEIVING 样本，后续只造 HEC 中间表，不改 EBS 接收事务。
      SELECT PO_NUMBER,
             ITEM_CODE,
             RETURN_RT_ID,
             RETURN_QTY,
             SOURCE_RCV_RT_ID,
             SOURCE_RCV_QTY,
             VENDOR_ID,
             VENDOR_SITE_ID,
             VENDOR_NUM,
             VENDOR_NAME,
             VENDOR_SITE_CODE,
             COMPANY_CODE,
             ORG_ID,
             CURRENCY_CODE,
             UNIT_PRICE,
             RCV_START,
             RCV_END
        INTO L_PO_NUMBER,
             L_ITEM_CODE,
             L_RETURN_RT_ID,
             L_RETURN_QTY,
             L_SOURCE_RCV_RT_ID,
             L_SOURCE_RCV_QTY,
             L_VENDOR_ID,
             L_VENDOR_SITE_ID,
             L_VENDOR_NUM,
             L_VENDOR_NAME,
             L_VENDOR_SITE_CODE,
             L_COMPANY_CODE,
             L_ORG_ID,
             L_CURRENCY,
             L_UNIT_PRICE,
             L_RCV_START,
             L_RCV_END
        FROM (
              SELECT PH.SEGMENT1 PO_NUMBER,
                     MSI.SEGMENT1 ITEM_CODE,
                     RT.TRANSACTION_ID RETURN_RT_ID,
                     ABS(NVL(RT.QUANTITY, 0)) RETURN_QTY,
                     SRC.TRANSACTION_ID SOURCE_RCV_RT_ID,
                     ABS(NVL(SRC.QUANTITY, 0)) SOURCE_RCV_QTY,
                     RT.VENDOR_ID,
                     RT.VENDOR_SITE_ID,
                     PV.SEGMENT1 VENDOR_NUM,
                     PV.VENDOR_NAME,
                     PVS.VENDOR_SITE_CODE,
                     TO_NUMBER(HOU.SHORT_CODE) COMPANY_CODE,
                     PH.ORG_ID ORG_ID,
                     RT.CURRENCY_CODE,
                     NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                     LEAST(TRUNC(SRC.TRANSACTION_DATE),
                           TRUNC(RT.TRANSACTION_DATE)) RCV_START,
                     GREATEST(TRUNC(SRC.TRANSACTION_DATE),
                              TRUNC(RT.TRANSACTION_DATE)) RCV_END
                FROM RCV_TRANSACTIONS RT,
                     RCV_SHIPMENT_HEADERS SH,
                     PO_HEADERS_ALL PH,
                     PO.PO_LINES_ALL PL,
                     PO_LINE_LOCATIONS_ALL PS,
                     MTL_SYSTEM_ITEMS_B MSI,
                     MTL_PARAMETERS MP,
                     HR_OPERATING_UNITS HOU,
                     PO_VENDORS PV,
                     PO_VENDOR_SITES_ALL PVS
                     ,RCV_TRANSACTIONS SRC
               WHERE RT.SHIPMENT_HEADER_ID = SH.SHIPMENT_HEADER_ID
                 AND RT.PO_HEADER_ID = PH.PO_HEADER_ID
                 AND RT.PO_LINE_ID = PL.PO_LINE_ID
                 AND RT.PO_LINE_LOCATION_ID = PS.LINE_LOCATION_ID
                 AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
                 AND MSI.ORGANIZATION_ID = MP.MASTER_ORGANIZATION_ID
                 AND MSI.INVENTORY_ITEM_ID =
                     CASE
                        WHEN PL.LINE_TYPE_ID = 1020 THEN
                           NVL(PL.ITEM_ID,
                               CASE
                                  WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                                     TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                                  ELSE
                                     NULL
                               END)
                        ELSE
                           PL.ITEM_ID
                     END
                 AND HOU.ORGANIZATION_ID = PH.ORG_ID
                 AND PV.VENDOR_ID = RT.VENDOR_ID
                 AND PVS.VENDOR_SITE_ID = RT.VENDOR_SITE_ID
                 -- 1.1 从 RETURN TO RECEIVING 沿父事务链回溯，锁定其唯一源 RECEIVE/MATCH。
                 AND SRC.TRANSACTION_ID =
                     (SELECT MAX(TRANSACTION_ID)
                               KEEP (DENSE_RANK LAST ORDER BY LVL)
                        FROM (SELECT UP_RT.TRANSACTION_ID,
                                     UP_RT.TRANSACTION_TYPE,
                                     LEVEL LVL
                                FROM RCV_TRANSACTIONS UP_RT
                               START WITH UP_RT.TRANSACTION_ID = RT.TRANSACTION_ID
                             CONNECT BY NOCYCLE
                                     PRIOR UP_RT.PARENT_TRANSACTION_ID = UP_RT.TRANSACTION_ID)
                       WHERE TRANSACTION_TYPE IN ('RECEIVE', 'MATCH'))
                 AND SRC.TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')
                 AND RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING'
                 AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
                 AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
                 AND PS.APPROVED_FLAG = 'Y'
                 AND PS.MATCHING_BASIS = 'QUANTITY'
                 AND REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$')
                 -- 固定 101：会计期稳定，且与 focused/V2.9 主验证样本一致
                 AND HOU.SHORT_CODE = '101'
                AND RT.CURRENCY_CODE IS NOT NULL
                AND ABS(NVL(RT.QUANTITY, 0)) >= 2
                AND ABS(NVL(SRC.QUANTITY, 0)) > ABS(NVL(RT.QUANTITY, 0))
                AND NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) > 0
                AND NOT EXISTS
                    (SELECT 1
                       FROM CUX_HEC_PO_RCV_MATCH_QTY Q
                      WHERE Q.RCV_TRANSACTION_ID = RT.TRANSACTION_ID
                        AND Q.MATCHING_BASIS = 'QUANTITY'
                        AND Q.STATUS IN ('NEW', 'COMPLETED'))
               ORDER BY RT.TRANSACTION_DATE DESC, RT.TRANSACTION_ID DESC)
       WHERE ROWNUM = 1;

      LOG('SAMPLE PO=' || L_PO_NUMBER ||
          ' ITEM=' || L_ITEM_CODE ||
          ' RETURN_RT=' || L_RETURN_RT_ID ||
          ' RETURN_QTY=' || L_RETURN_QTY ||
          ' SOURCE_RCV_RT=' || L_SOURCE_RCV_RT_ID ||
          ' SOURCE_RCV_QTY=' || L_SOURCE_RCV_QTY ||
          ' VENDOR=' || L_VENDOR_ID || '/' || L_VENDOR_SITE_ID ||
          ' COMPANY=' || L_COMPANY_CODE ||
          ' ORG_ID=' || L_ORG_ID);
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         ASSERT_SKIP('UAT 未找到可用于 E2E 的真实 RETURN TO RECEIVING / QUANTITY 样本');
   END LOAD_RETURN_SAMPLE;

   PROCEDURE LOAD_MULTI_RETURN_SAMPLE IS
   BEGIN
      -- 1. 取同一 PO+物料下至少两个 RETURN TO RECEIVING 的真实样本，用于复刻 BG260702652 多负数分配场景。
      SELECT PO_NUMBER,
             ITEM_CODE,
             VENDOR_ID,
             VENDOR_SITE_ID,
             VENDOR_NUM,
             VENDOR_NAME,
             VENDOR_SITE_CODE,
             COMPANY_CODE,
             ORG_ID,
             CURRENCY_CODE,
             UNIT_PRICE,
             RCV_START,
             RCV_END,
             FIRST_RT_ID,
             FIRST_RETURN_QTY,
             SECOND_RT_ID,
             SECOND_RETURN_QTY
        INTO L_PO_NUMBER,
             L_ITEM_CODE,
             L_VENDOR_ID,
             L_VENDOR_SITE_ID,
             L_VENDOR_NUM,
             L_VENDOR_NAME,
             L_VENDOR_SITE_CODE,
             L_COMPANY_CODE,
             L_ORG_ID,
             L_CURRENCY,
             L_UNIT_PRICE,
             L_RCV_START,
             L_RCV_END,
             L_MULTI_FIRST_RT,
             L_MULTI_FIRST_QTY,
             L_MULTI_SECOND_RT,
             L_MULTI_SECOND_QTY
        FROM (
              SELECT S.PO_NUMBER,
                     S.ITEM_CODE,
                     S.VENDOR_ID,
                     S.VENDOR_SITE_ID,
                     S.VENDOR_NUM,
                     S.VENDOR_NAME,
                     S.VENDOR_SITE_CODE,
                     S.COMPANY_CODE,
                     S.ORG_ID,
                     S.CURRENCY_CODE,
                     S.UNIT_PRICE,
                     S.RCV_START,
                     S.RCV_END,
                     MAX(CASE WHEN S.RN = 1 THEN S.RETURN_RT_ID END) FIRST_RT_ID,
                     MAX(CASE WHEN S.RN = 1 THEN S.RETURN_QTY END) FIRST_RETURN_QTY,
                     MAX(CASE WHEN S.RN = 2 THEN S.RETURN_RT_ID END) SECOND_RT_ID,
                     MAX(CASE WHEN S.RN = 2 THEN S.RETURN_QTY END) SECOND_RETURN_QTY,
                     COUNT(*) RETURN_CNT,
                     SUM(S.RETURN_QTY) SUM_RETURN_QTY
                FROM (
                      SELECT G.PO_NUMBER,
                             G.ITEM_CODE,
                             G.VENDOR_ID,
                             G.VENDOR_SITE_ID,
                             G.VENDOR_NUM,
                             G.VENDOR_NAME,
                             G.VENDOR_SITE_CODE,
                             G.COMPANY_CODE,
                             G.ORG_ID,
                             G.CURRENCY_CODE,
                             G.UNIT_PRICE,
                             G.RCV_START,
                             G.RCV_END,
                             G.RETURN_RT_ID,
                             G.RETURN_QTY,
                             ROW_NUMBER() OVER(
                                PARTITION BY G.PO_NUMBER,
                                             G.ITEM_CODE,
                                             G.VENDOR_ID,
                                             G.VENDOR_SITE_ID,
                                             G.ORG_ID,
                                             G.CURRENCY_CODE
                                ORDER BY G.TRANSACTION_DATE, G.RETURN_RT_ID) RN
                        FROM (
                              SELECT PH.SEGMENT1 PO_NUMBER,
                                     MSI.SEGMENT1 ITEM_CODE,
                                     RT.TRANSACTION_ID RETURN_RT_ID,
                                     RT.TRANSACTION_DATE,
                                     ABS(NVL(RT.QUANTITY, 0)) RETURN_QTY,
                                     RT.VENDOR_ID,
                                     RT.VENDOR_SITE_ID,
                                     PV.SEGMENT1 VENDOR_NUM,
                                     PV.VENDOR_NAME,
                                     PVS.VENDOR_SITE_CODE,
                                     TO_NUMBER(HOU.SHORT_CODE) COMPANY_CODE,
                                     PH.ORG_ID ORG_ID,
                                     RT.CURRENCY_CODE,
                                     NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                                     MIN(TRUNC(RT.TRANSACTION_DATE)) OVER(
                                        PARTITION BY PH.SEGMENT1,
                                                     MSI.SEGMENT1,
                                                     RT.VENDOR_ID,
                                                     RT.VENDOR_SITE_ID,
                                                     PH.ORG_ID,
                                                     RT.CURRENCY_CODE) RCV_START,
                                     MAX(TRUNC(RT.TRANSACTION_DATE)) OVER(
                                        PARTITION BY PH.SEGMENT1,
                                                     MSI.SEGMENT1,
                                                     RT.VENDOR_ID,
                                                     RT.VENDOR_SITE_ID,
                                                     PH.ORG_ID,
                                                     RT.CURRENCY_CODE) RCV_END
                                FROM RCV_TRANSACTIONS RT,
                                     RCV_SHIPMENT_HEADERS SH,
                                     PO_HEADERS_ALL PH,
                                     PO.PO_LINES_ALL PL,
                                     PO_LINE_LOCATIONS_ALL PS,
                                     MTL_SYSTEM_ITEMS_B MSI,
                                     MTL_PARAMETERS MP,
                                     HR_OPERATING_UNITS HOU,
                                     PO_VENDORS PV,
                                     PO_VENDOR_SITES_ALL PVS
                               WHERE RT.SHIPMENT_HEADER_ID = SH.SHIPMENT_HEADER_ID
                                 AND RT.PO_HEADER_ID = PH.PO_HEADER_ID
                                 AND RT.PO_LINE_ID = PL.PO_LINE_ID
                                 AND RT.PO_LINE_LOCATION_ID = PS.LINE_LOCATION_ID
                                 AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
                                 AND MSI.ORGANIZATION_ID = MP.MASTER_ORGANIZATION_ID
                                 AND MSI.INVENTORY_ITEM_ID =
                                     CASE
                                        WHEN PL.LINE_TYPE_ID = 1020 THEN
                                           NVL(PL.ITEM_ID,
                                               CASE
                                                  WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                                                     TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                                                  ELSE
                                                     NULL
                                               END)
                                        ELSE
                                           PL.ITEM_ID
                                     END
                                 AND HOU.ORGANIZATION_ID = PH.ORG_ID
                                 AND PV.VENDOR_ID = RT.VENDOR_ID
                                 AND PVS.VENDOR_SITE_ID = RT.VENDOR_SITE_ID
                                 AND RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING'
                                 AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
                                 AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
                                 AND PS.APPROVED_FLAG = 'Y'
                                 AND PS.MATCHING_BASIS = 'QUANTITY'
                                 AND REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$')
                                 -- 1.1 多负数场景固定取 101 公司样本：当前月 AP 会计期已打开，
                                 --     避免抽到 128 等未打开期间的 OU 导致 1006，掩盖 V2.8 断言。
                                 AND HOU.SHORT_CODE = '101'
                                 -- 1.2 与主包供应商校验口径一致，只取当前有效供应商和有效付款地点，
                                 --     避免无效历史供应商在进入 RT 匹配前触发 1026。
                                 AND NVL(PV.END_DATE_ACTIVE, SYSDATE) >= SYSDATE
                                 AND (PVS.INACTIVE_DATE IS NULL
                                      OR TRUNC(PVS.INACTIVE_DATE) > TRUNC(SYSDATE))
                                 AND RT.CURRENCY_CODE IS NOT NULL
                                 AND ABS(NVL(RT.QUANTITY, 0)) >= 4
                                 AND ABS(NVL(RT.QUANTITY, 0)) <= 500
                                 AND NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) > 0
                                 AND NOT EXISTS
                                     (SELECT 1
                                        FROM CUX_HEC_PO_RCV_MATCH_QTY Q
                                       WHERE Q.RCV_TRANSACTION_ID = RT.TRANSACTION_ID
                                         AND Q.MATCHING_BASIS = 'QUANTITY'
                                         AND Q.STATUS IN ('NEW', 'COMPLETED'))
                             ) G
                     ) S
               WHERE S.RN <= 2
               GROUP BY S.PO_NUMBER,
                        S.ITEM_CODE,
                        S.VENDOR_ID,
                        S.VENDOR_SITE_ID,
                        S.VENDOR_NUM,
                        S.VENDOR_NAME,
                        S.VENDOR_SITE_CODE,
                        S.COMPANY_CODE,
                        S.ORG_ID,
                        S.CURRENCY_CODE,
                        S.UNIT_PRICE,
                        S.RCV_START,
                        S.RCV_END
              HAVING COUNT(*) = 2
                 AND MIN(S.RETURN_QTY) >= 4
                 AND SUM(S.RETURN_QTY) >= 8
              ORDER BY SUM(S.RETURN_QTY) ASC
             ) T
       WHERE ROWNUM = 1;

      L_MULTI_LINE1_QTY := -1 * FLOOR(L_MULTI_FIRST_QTY / 2);
      L_MULTI_LINE2_QTY := -1 * ((L_MULTI_FIRST_QTY - ABS(L_MULTI_LINE1_QTY)) +
                                 LEAST(L_MULTI_SECOND_QTY, GREATEST(FLOOR(L_MULTI_SECOND_QTY / 2), 1)));
      L_MULTI_TOTAL_QTY := ABS(L_MULTI_LINE1_QTY) + ABS(L_MULTI_LINE2_QTY);

      LOG('MULTI SAMPLE PO=' || L_PO_NUMBER ||
          ' ITEM=' || L_ITEM_CODE ||
          ' FIRST_RT=' || L_MULTI_FIRST_RT || '/' || L_MULTI_FIRST_QTY ||
          ' SECOND_RT=' || L_MULTI_SECOND_RT || '/' || L_MULTI_SECOND_QTY ||
          ' LINE1=' || L_MULTI_LINE1_QTY ||
          ' LINE2=' || L_MULTI_LINE2_QTY);
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         ASSERT_SKIP('UAT 未找到可用于 V2.8 多负数退货 RT 分配的真实样本');
   END LOAD_MULTI_RETURN_SAMPLE;

   PROCEDURE SEED_AND_RUN(P_CASE_ID     IN VARCHAR2,
                          P_MATCH_QTY   IN NUMBER,
                          P_SECOND_MATCH_QTY IN NUMBER DEFAULT NULL,
                          X_HEAD_ID     OUT NUMBER,
                          X_INVOICE_NUM OUT VARCHAR2,
                          X_INT_STATUS  OUT VARCHAR2,
                          X_INT_CODE    OUT VARCHAR2,
                          X_INT_MES     OUT VARCHAR2,
                          X_LINE_STATUS OUT VARCHAR2,
                          X_LINE_MSG    OUT VARCHAR2,
                          X_AP_CNT      OUT NUMBER) IS
   BEGIN
      SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL INTO X_HEAD_ID FROM DUAL;
      SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE_ID FROM DUAL;
      SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_PS_ID FROM DUAL;

      X_INVOICE_NUM := 'UAT_V27_' || P_CASE_ID || '_' || L_TS;
      L_AMOUNT      := ROUND((P_MATCH_QTY + NVL(P_SECOND_MATCH_QTY, 0)) * L_UNIT_PRICE, 2);

      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
         (INVOICE_INTERFACE_ID, INVOICE_NUM, INVOICE_TYPE_LOOKUP_CODE, BATCH_NAME,
          ORG_ID, INVOICE_DATE, GL_DATE,
          VENDOR_ID, VENDOR_NUM, VENDOR_NAME, VENDOR_SITE_ID, VENDOR_SITE_CODE,
          ENTERED_AMOUNT, ENTERED_CURRENCY_CODE, DESCRIPTION,
          LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY, GROUP_ID, EMS_INVOICE_ID, EMS_INVOICE_NUM,
          INT_STATUS, INT_MES, INT_CODE, SOURCE, SOURCE_ID, OBJECT_VERSION_NUMBER,
          RECEIVE_START_DATE, RECEIVE_END_DATE, ATTRIBUTE1, PROXY_USER)
      VALUES
         (X_HEAD_ID, X_INVOICE_NUM,
          CASE
             WHEN P_SECOND_MATCH_QTY IS NULL THEN 'CREDIT'
             ELSE 'MIXED'
          END,
          NULL,
          L_COMPANY_CODE, TRUNC(SYSDATE), TRUNC(SYSDATE),
          L_VENDOR_ID, L_VENDOR_NUM, L_VENDOR_NAME, L_VENDOR_SITE_ID, L_VENDOR_SITE_CODE,
          L_AMOUNT, L_CURRENCY, 'V2.6 return rt match ' || P_CASE_ID,
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), L_GROUP_ID, X_HEAD_ID, X_INVOICE_NUM,
          'NEW', NULL, NULL, 'N_HEC', TO_CHAR(X_HEAD_ID), 1,
          L_RCV_START, L_RCV_END, 'Y', 'N_HEC');

      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
         (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION,
          ENTERED_AMOUNT, LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY,
          SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
          SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
      VALUES
         (X_HEAD_ID, L_LINE_ID, 1, 'V2.6 return rt line ' || P_CASE_ID,
          L_AMOUNT, SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
          TO_CHAR(L_COMPANY_CODE), '0', '66020108', '0', '0', '0', '0',
          X_INVOICE_NUM || '-1', L_PO_NUMBER, L_ITEM_CODE, P_MATCH_QTY, 'NEW');

      -- 2. 同票第二行用于复刻正式单据：正数源 RECEIVE 与负数 RETURN TO RECEIVING 同时存在。
      IF P_SECOND_MATCH_QTY IS NOT NULL THEN
         SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE_ID FROM DUAL;

         INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
            (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION,
             ENTERED_AMOUNT, LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
             CREATION_DATE, CREATED_BY,
             SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
             SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
         VALUES
            (X_HEAD_ID, L_LINE_ID, 2, 'V2.8 return rt pair line ' || P_CASE_ID,
             ROUND(P_SECOND_MATCH_QTY * L_UNIT_PRICE, 2),
             SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
             SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
             TO_CHAR(L_COMPANY_CODE), '0', '66020108', '0', '0', '0', '0',
             X_INVOICE_NUM || '-2', L_PO_NUMBER, L_ITEM_CODE, P_SECOND_MATCH_QTY, 'NEW');
      END IF;

      INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
         (INTERFACE_ID, EXPENSE_DOC_NUM, DESCRIPTION, CURRENCY_CODE, DUE_DATE,
          GROSS_AMOUNT, PAYMENT_AMOUNT, FROZEN_FLAG, UPDATE_FLAG, INT_STATUS,
          PAYMENT_PRIORITY, CREATION_DATE, LAST_UPDATE_DATE,
          VENDOR_ID, ORG_ID, VENDOR_SITE_ID, SOURCE_ID, OBJECT_VERSION_NUMBER, SOURCE_CODE)
      VALUES
         (L_PS_ID, X_INVOICE_NUM, 'V2.6 return rt payment schedule ' || P_CASE_ID,
          L_CURRENCY, TRUNC(SYSDATE), L_AMOUNT, L_AMOUNT,
          'N', 'N', 'NEW', 99, SYSDATE, SYSDATE,
          L_VENDOR_ID, L_COMPANY_CODE, L_VENDOR_SITE_ID, TO_CHAR(L_PS_ID), 1, 'N_HEC');

      COMMIT;

      APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(
         ERRBUF         => L_ERRBUF,
         RETCODE        => L_RETCODE,
         P_COMPANY_CODE => TO_CHAR(L_COMPANY_CODE),
         P_BATCH_NAME   => NULL,
         P_GROUP_ID     => L_GROUP_ID,
         P_INVOICE_NUM  => X_INVOICE_NUM);

      SELECT H.INT_STATUS, H.INT_CODE, SUBSTRB(H.INT_MES, 1, 1000)
        INTO X_INT_STATUS, X_INT_CODE, X_INT_MES
        FROM CUX_REIMB_INVOICE_H H
       WHERE H.INVOICE_INTERFACE_ID = X_HEAD_ID;

      SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 1000)
        INTO X_LINE_STATUS, X_LINE_MSG
        FROM CUX_REIMB_INVOICE_L L
       WHERE L.INVOICE_INTERFACE_ID = X_HEAD_ID
         AND L.LINE_NUMBER = 1;

      SELECT COUNT(*)
        INTO X_AP_CNT
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_NUM = X_INVOICE_NUM
          OR AIA.INVOICE_NUM LIKE X_INVOICE_NUM || '-%';

      LOG('CASE=' || P_CASE_ID ||
          ' NUM=' || X_INVOICE_NUM ||
          ' HEAD=' || X_HEAD_ID ||
          ' RET=' || NVL(L_RETCODE, 'NULL') ||
          ' INT=' || NVL(X_INT_STATUS, 'NULL') || '/' || NVL(X_INT_CODE, 'NULL') ||
          ' AP_CNT=' || X_AP_CNT ||
          ' MSG=' || SUBSTRB(NVL(X_INT_MES, 'NULL'), 1, 300));
   END SEED_AND_RUN;

   PROCEDURE SEED_MULTI_NEG_AND_RUN(X_HEAD_ID     OUT NUMBER,
                                    X_INVOICE_NUM OUT VARCHAR2,
                                    X_INT_STATUS  OUT VARCHAR2,
                                    X_INT_CODE    OUT VARCHAR2,
                                    X_INT_MES     OUT VARCHAR2) IS
      L_LINE1_STATUS VARCHAR2(50);
      L_LINE2_STATUS VARCHAR2(50);
   BEGIN
      SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL INTO X_HEAD_ID FROM DUAL;
      SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_MULTI_LINE1_ID FROM DUAL;
      SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_MULTI_LINE2_ID FROM DUAL;
      SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_PS_ID FROM DUAL;

      X_INVOICE_NUM := 'UAT_V28_RTR_MULTI_' || L_TS;
      L_AMOUNT      := ROUND((L_MULTI_LINE1_QTY + L_MULTI_LINE2_QTY) * L_UNIT_PRICE, 2);

      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
         (INVOICE_INTERFACE_ID, INVOICE_NUM, INVOICE_TYPE_LOOKUP_CODE, BATCH_NAME,
          ORG_ID, INVOICE_DATE, GL_DATE,
          VENDOR_ID, VENDOR_NUM, VENDOR_NAME, VENDOR_SITE_ID, VENDOR_SITE_CODE,
          ENTERED_AMOUNT, ENTERED_CURRENCY_CODE, DESCRIPTION,
          LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY, GROUP_ID, EMS_INVOICE_ID, EMS_INVOICE_NUM,
          INT_STATUS, INT_MES, INT_CODE, SOURCE, SOURCE_ID, OBJECT_VERSION_NUMBER,
          RECEIVE_START_DATE, RECEIVE_END_DATE, ATTRIBUTE1, PROXY_USER)
      VALUES
         (X_HEAD_ID, X_INVOICE_NUM, 'CREDIT', NULL,
          L_COMPANY_CODE, TRUNC(SYSDATE), TRUNC(SYSDATE),
          L_VENDOR_ID, L_VENDOR_NUM, L_VENDOR_NAME, L_VENDOR_SITE_ID, L_VENDOR_SITE_CODE,
          L_AMOUNT, L_CURRENCY, 'V2.8 multi return rt negative allocation',
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), L_GROUP_ID, X_HEAD_ID, X_INVOICE_NUM,
          'NEW', NULL, NULL, 'N_HEC', TO_CHAR(X_HEAD_ID), 1,
          L_RCV_START, L_RCV_END, 'Y', 'N_HEC');

      -- 1. 第一条负数先占用第一个 RETURN RT 的一部分。
      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
         (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION,
          ENTERED_AMOUNT, LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY,
          SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
          SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
      VALUES
         (X_HEAD_ID, L_MULTI_LINE1_ID, 1, 'V2.8 return rt multi line 1',
          ROUND(L_MULTI_LINE1_QTY * L_UNIT_PRICE, 2),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
          TO_CHAR(L_COMPANY_CODE), '0', '66020108', '0', '0', '0', '0',
          X_INVOICE_NUM || '-1', L_PO_NUMBER, L_ITEM_CODE, L_MULTI_LINE1_QTY, 'NEW');

      -- 2. 第二条负数必须继续吃第一个 RETURN RT 剩余量，并跨到第二个 RETURN RT。
      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
         (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION,
          ENTERED_AMOUNT, LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY,
          SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
          SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
      VALUES
         (X_HEAD_ID, L_MULTI_LINE2_ID, 2, 'V2.8 return rt multi line 2',
          ROUND(L_MULTI_LINE2_QTY * L_UNIT_PRICE, 2),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
          TO_CHAR(L_COMPANY_CODE), '0', '66020108', '0', '0', '0', '0',
          X_INVOICE_NUM || '-2', L_PO_NUMBER, L_ITEM_CODE, L_MULTI_LINE2_QTY, 'NEW');

      INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
         (INTERFACE_ID, EXPENSE_DOC_NUM, DESCRIPTION, CURRENCY_CODE, DUE_DATE,
          GROSS_AMOUNT, PAYMENT_AMOUNT, FROZEN_FLAG, UPDATE_FLAG, INT_STATUS,
          PAYMENT_PRIORITY, CREATION_DATE, LAST_UPDATE_DATE,
          VENDOR_ID, ORG_ID, VENDOR_SITE_ID, SOURCE_ID, OBJECT_VERSION_NUMBER, SOURCE_CODE)
      VALUES
         (L_PS_ID, X_INVOICE_NUM, 'V2.8 multi return rt payment schedule',
          L_CURRENCY, TRUNC(SYSDATE), L_AMOUNT, L_AMOUNT,
          'N', 'N', 'NEW', 99, SYSDATE, SYSDATE,
          L_VENDOR_ID, L_COMPANY_CODE, L_VENDOR_SITE_ID, TO_CHAR(L_PS_ID), 1, 'N_HEC');

      COMMIT;

      APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(
         ERRBUF         => L_ERRBUF,
         RETCODE        => L_RETCODE,
         P_COMPANY_CODE => TO_CHAR(L_COMPANY_CODE),
         P_BATCH_NAME   => NULL,
         P_GROUP_ID     => L_GROUP_ID,
         P_INVOICE_NUM  => X_INVOICE_NUM);

      SELECT H.INT_STATUS, H.INT_CODE, SUBSTRB(H.INT_MES, 1, 1000)
        INTO X_INT_STATUS, X_INT_CODE, X_INT_MES
        FROM CUX_REIMB_INVOICE_H H
       WHERE H.INVOICE_INTERFACE_ID = X_HEAD_ID;

      SELECT MAX(CASE WHEN INVOICE_LINE_ID = L_MULTI_LINE1_ID THEN PROCESS_STATUS END),
             MAX(CASE WHEN INVOICE_LINE_ID = L_MULTI_LINE2_ID THEN PROCESS_STATUS END)
        INTO L_LINE1_STATUS,
             L_LINE2_STATUS
        FROM CUX_REIMB_INVOICE_L
       WHERE INVOICE_INTERFACE_ID = X_HEAD_ID;

      SELECT NVL(SUM(NVL(AIL.QUANTITY_INVOICED, 0)), 0),
             COUNT(*),
             COUNT(CASE
                      WHEN NVL(AIL.QUANTITY_INVOICED, 0) < 0
                       AND RT.TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')
                      THEN 1
                   END),
             COUNT(CASE
                      WHEN NVL(AIL.QUANTITY_INVOICED, 0) < 0
                       AND RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING'
                      THEN 1
                   END)
        INTO L_MULTI_AP_QTY,
             L_MULTI_AP_LINE_CNT,
             L_NEG_RTR_CNT,
             L_NEG_RECV_CNT
        FROM AP_INVOICE_LINES_INTERFACE AIL,
             AP_INVOICES_INTERFACE AIH,
             RCV_TRANSACTIONS RT
       WHERE AIH.INVOICE_ID = AIL.INVOICE_ID
         AND RT.TRANSACTION_ID(+) = AIL.RCV_TRANSACTION_ID
         AND AIH.GROUP_ID = TO_CHAR(X_HEAD_ID);

      ASSERT_TRUE(L_LINE1_STATUS = 'COMPLETE' AND L_LINE2_STATUS = 'COMPLETE',
                  'RTR_MULTI both negative HEC lines completed, line1=' ||
                  NVL(L_LINE1_STATUS, 'NULL') || ', line2=' || NVL(L_LINE2_STATUS, 'NULL') ||
                  ', head=' || NVL(X_INT_STATUS, 'NULL') || '/' || NVL(X_INT_CODE, 'NULL'));
      ASSERT_TRUE(L_MULTI_AP_QTY = -1 * L_MULTI_TOTAL_QTY,
                  'RTR_MULTI interface quantity=' || L_MULTI_AP_QTY ||
                  ', expected=' || (-1 * L_MULTI_TOTAL_QTY));
      ASSERT_TRUE(L_NEG_RTR_CNT >= 1 AND L_NEG_RECV_CNT = 0,
                  'RTR_MULTI negative interface lines map to source RECEIVE, src_cnt=' ||
                  L_NEG_RTR_CNT || ', return_iface_cnt=' || L_NEG_RECV_CNT ||
                  ', total interface lines=' || L_MULTI_AP_LINE_CNT);
      ASSERT_TRUE(NVL(X_INT_CODE, '#') NOT IN ('1045', '1046', '1047'),
                  'RTR_MULTI does not fail return RT quantity check, head status/code=' ||
                  NVL(X_INT_STATUS, 'NULL') || '/' || NVL(X_INT_CODE, 'NULL') ||
                  ', msg=' || SUBSTRB(NVL(X_INT_MES, 'NULL'), 1, 240));

      LOG('CASE=RTR_MULTI NUM=' || X_INVOICE_NUM ||
          ' HEAD=' || X_HEAD_ID ||
          ' QTY=' || L_MULTI_AP_QTY ||
          ' INT=' || NVL(X_INT_STATUS, 'NULL') || '/' || NVL(X_INT_CODE, 'NULL'));
   END SEED_MULTI_NEG_AND_RUN;
BEGIN
   -- 0. 静态源码契约检查。
   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%GET_PO_RETURN_LINES%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'GET_PO_RETURN_LINES present, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%RETURN TO RECEIVING%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'RETURN TO RECEIVING marker present, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%TRANSACTION_TYPE%RETURN TO VENDOR%';
   ASSERT_TRUE(L_SRC_CNT = 0, 'RETURN TO VENDOR not used as transaction type filter, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%L_NEG_USE_RETURN_MATCH%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'return RT process branch present, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%退货 RT 绑定模式这里传原始退货数量%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'V2.8 original return quantity reservation marker present, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%负数退货接口落源 RECEIVE%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'V2.9 negative return maps to source RECEIVE marker present, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%UNIT_OF_MEAS_LOOKUP_CODE%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'UNIT_OF_MEAS_LOOKUP_CODE written to AP interface, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%数量不足时报错，不允许 fallback%';
   ASSERT_TRUE(L_SRC_CNT > 0, 'precheck no-fallback message present, cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%''1046''%';
   ASSERT_TRUE(L_SRC_CNT >= 2, 'AMOUNT negative 1046 branches retained, cnt=' || L_SRC_CNT);

   LOAD_RETURN_SAMPLE;
   IF L_RETURN_RT_ID IS NOT NULL THEN
      -- 1. 正式单据同构场景：源 RECEIVE 毛接收 300，RETURN TO RECEIVING 退货 100。
      --    旧代码会将正数压成标准净量 200，因此本断言用于先红后绿。
      SEED_AND_RUN(P_CASE_ID          => 'RTR_GROSS',
                   P_MATCH_QTY        => L_SOURCE_RCV_QTY,
                   P_SECOND_MATCH_QTY => -1 * L_RETURN_QTY,
                   X_HEAD_ID          => L_HEAD_ID,
                   X_INVOICE_NUM      => L_NUM,
                   X_INT_STATUS       => L_INT_STATUS,
                   X_INT_CODE         => L_INT_CODE,
                   X_INT_MES          => L_INT_MES,
                   X_LINE_STATUS      => L_LINE_STATUS,
                   X_LINE_MSG         => L_LINE_MSG,
                   X_AP_CNT           => L_AP_CNT);

      -- 导入成功后开放接口可能被清理；优先用正式 AP 行断言，接口行作为兜底。
      SELECT COUNT(CASE
                       WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                        AND NVL(AIL.QUANTITY_INVOICED, 0) > 0
                       THEN 1
                   END),
             NVL(SUM(CASE
                        WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                         AND NVL(AIL.QUANTITY_INVOICED, 0) > 0
                        THEN AIL.QUANTITY_INVOICED
                     END), 0),
             COUNT(CASE
                       WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                        AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
                       THEN 1
                   END),
             NVL(SUM(CASE
                        WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                         AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
                        THEN AIL.QUANTITY_INVOICED
                     END), 0),
             NVL(SUM(NVL(AIL.QUANTITY_INVOICED, 0)), 0),
             COUNT(CASE
                       WHEN NVL(AIL.QUANTITY_INVOICED, 0) < 0
                        AND AIL.RCV_TRANSACTION_ID = L_RETURN_RT_ID
                       THEN 1
                   END)
        INTO L_PAIR_POS_RCV_CNT,
             L_PAIR_POS_QTY,
             L_PAIR_NEG_RTR_CNT,
             L_PAIR_NEG_QTY,
             L_PAIR_NET_QTY,
             L_PAIR_NEG_RECV_CNT
        FROM AP_INVOICE_LINES_ALL AIL,
             AP_INVOICES_ALL AI
       WHERE AI.INVOICE_ID = AIL.INVOICE_ID
         AND AI.INVOICE_NUM = L_NUM
         AND AI.SOURCE = 'CUX_EMS_INVOICE'
         AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N';

      IF L_PAIR_POS_RCV_CNT = 0 AND L_PAIR_NEG_RTR_CNT = 0 THEN
         SELECT COUNT(CASE
                          WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                           AND NVL(AIL.QUANTITY_INVOICED, 0) > 0
                          THEN 1
                      END),
                NVL(SUM(CASE
                           WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                            AND NVL(AIL.QUANTITY_INVOICED, 0) > 0
                           THEN AIL.QUANTITY_INVOICED
                        END), 0),
                COUNT(CASE
                          WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                           AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
                          THEN 1
                      END),
                NVL(SUM(CASE
                           WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
                            AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
                           THEN AIL.QUANTITY_INVOICED
                        END), 0),
                NVL(SUM(NVL(AIL.QUANTITY_INVOICED, 0)), 0),
                COUNT(CASE
                          WHEN NVL(AIL.QUANTITY_INVOICED, 0) < 0
                           AND AIL.RCV_TRANSACTION_ID = L_RETURN_RT_ID
                          THEN 1
                      END)
           INTO L_PAIR_POS_RCV_CNT,
                L_PAIR_POS_QTY,
                L_PAIR_NEG_RTR_CNT,
                L_PAIR_NEG_QTY,
                L_PAIR_NET_QTY,
                L_PAIR_NEG_RECV_CNT
           FROM AP_INVOICE_LINES_INTERFACE AIL,
                AP_INVOICES_INTERFACE AIH
          WHERE AIH.INVOICE_ID = AIL.INVOICE_ID
            AND AIH.GROUP_ID = TO_CHAR(L_HEAD_ID);
      END IF;

      SELECT COUNT(*)
        INTO L_PAIR_LINE_CNT
        FROM CUX_REIMB_INVOICE_L
       WHERE INVOICE_INTERFACE_ID = L_HEAD_ID
         AND PROCESS_STATUS = 'COMPLETE';

      ASSERT_TRUE(L_PAIR_POS_RCV_CNT > 0
                  AND L_PAIR_POS_QTY = L_SOURCE_RCV_QTY,
                  'RTR_GROSS positive line binds source RECEIVE RT=' ||
                  L_SOURCE_RCV_RT_ID || ' at gross quantity=' || L_SOURCE_RCV_QTY ||
                  ', actual=' || L_PAIR_POS_QTY);
      -- V2.9：负向数量仍按退货量，但 AP 接口/正式行 RCV 落到源 RECEIVE，避免 Import 拒收 RETURN。
      ASSERT_TRUE(L_PAIR_NEG_RTR_CNT > 0
                  AND L_PAIR_NEG_QTY = -1 * L_RETURN_QTY,
                  'RTR_GROSS negative line maps to source RECEIVE quantity=' || L_PAIR_NEG_QTY ||
                  ', expected=' || (-1 * L_RETURN_QTY));
      ASSERT_TRUE(L_PAIR_NET_QTY = L_SOURCE_RCV_QTY - L_RETURN_QTY,
                  'RTR_GROSS net quantity=' || L_PAIR_NET_QTY ||
                  ', expected=' || (L_SOURCE_RCV_QTY - L_RETURN_QTY));
      ASSERT_TRUE(L_PAIR_NEG_RECV_CNT = 0,
                  'RTR_GROSS has no negative line still bound to RETURN RT, cnt=' ||
                  L_PAIR_NEG_RECV_CNT);
      ASSERT_TRUE(L_PAIR_LINE_CNT = 2,
                  'RTR_GROSS both HEC lines completed return pair matching, cnt=' ||
                  L_PAIR_LINE_CNT);

      DECLARE
         L_NEG_SRC_CNT NUMBER;
         L_NEG_RTR_IFACE_CNT NUMBER;
         L_POD_CNT NUMBER;
         L_UOM_CNT NUMBER;
         L_NEG_CNT NUMBER;
      BEGIN
         SELECT COUNT(*),
                COUNT(CASE WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID THEN 1 END),
                COUNT(CASE WHEN AIL.RCV_TRANSACTION_ID = L_RETURN_RT_ID THEN 1 END),
                COUNT(CASE WHEN AIL.PO_DISTRIBUTION_ID IS NOT NULL THEN 1 END),
                COUNT(CASE WHEN AIL.UNIT_MEAS_LOOKUP_CODE IS NOT NULL THEN 1 END)
           INTO L_NEG_CNT, L_NEG_SRC_CNT, L_NEG_RTR_IFACE_CNT, L_POD_CNT, L_UOM_CNT
           FROM AP_INVOICE_LINES_ALL AIL,
                AP_INVOICES_ALL AI
          WHERE AI.INVOICE_ID = AIL.INVOICE_ID
            AND AI.INVOICE_NUM = L_NUM
            AND AI.SOURCE = 'CUX_EMS_INVOICE'
            AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N'
            AND NVL(AIL.QUANTITY_INVOICED, 0) < 0;

         IF L_NEG_CNT = 0 THEN
            SELECT COUNT(*),
                   COUNT(CASE WHEN AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID THEN 1 END),
                   COUNT(CASE WHEN AIL.RCV_TRANSACTION_ID = L_RETURN_RT_ID THEN 1 END),
                   COUNT(CASE WHEN AIL.PO_DISTRIBUTION_ID IS NOT NULL THEN 1 END),
                   COUNT(CASE WHEN AIL.UNIT_OF_MEAS_LOOKUP_CODE IS NOT NULL THEN 1 END)
              INTO L_NEG_CNT, L_NEG_SRC_CNT, L_NEG_RTR_IFACE_CNT, L_POD_CNT, L_UOM_CNT
              FROM AP_INVOICE_LINES_INTERFACE AIL,
                   AP_INVOICES_INTERFACE AIH
             WHERE AIH.INVOICE_ID = AIL.INVOICE_ID
               AND AIH.GROUP_ID = TO_CHAR(L_HEAD_ID)
               AND NVL(AIL.QUANTITY_INVOICED, 0) < 0;
         END IF;

         ASSERT_TRUE(L_NEG_CNT > 0
                     AND L_NEG_SRC_CNT = L_NEG_CNT
                     AND L_NEG_RTR_IFACE_CNT = 0
                     AND L_POD_CNT = L_NEG_CNT
                     AND L_UOM_CNT = L_NEG_CNT,
                     'RTR_GROSS negative lines map to source RECEIVE with POD/UOM, neg=' ||
                     L_NEG_CNT || ', src=' || L_NEG_SRC_CNT ||
                     ', rtr_iface=' || L_NEG_RTR_IFACE_CNT ||
                     ', pod=' || L_POD_CNT || ', uom=' || L_UOM_CNT);
      END;

      -- 1. 退货数量足够：负数行必须绑定 RETURN TO RECEIVING RT。
      L_MATCH_QTY := -1 * LEAST(ABS(L_RETURN_QTY), 2);
      SEED_AND_RUN(P_CASE_ID     => 'RTR_OK',
                   P_MATCH_QTY   => L_MATCH_QTY,
                   X_HEAD_ID     => L_HEAD_ID,
                   X_INVOICE_NUM => L_NUM,
                   X_INT_STATUS  => L_INT_STATUS,
                   X_INT_CODE    => L_INT_CODE,
                   X_INT_MES     => L_INT_MES,
                   X_LINE_STATUS => L_LINE_STATUS,
                   X_LINE_MSG    => L_LINE_MSG,
                   X_AP_CNT      => L_AP_CNT);

      SELECT COUNT(*)
        INTO L_NEG_RTR_CNT
        FROM AP_INVOICE_LINES_ALL AIL,
             AP_INVOICES_ALL AI
       WHERE AI.INVOICE_ID = AIL.INVOICE_ID
         AND AI.INVOICE_NUM = L_NUM
         AND AI.SOURCE = 'CUX_EMS_INVOICE'
         AND AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
         AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
         AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N';

      IF L_NEG_RTR_CNT = 0 THEN
         SELECT COUNT(*)
           INTO L_NEG_RTR_CNT
           FROM AP_INVOICE_LINES_INTERFACE AIL,
                AP_INVOICES_INTERFACE AIH
          WHERE AIH.INVOICE_ID = AIL.INVOICE_ID
            AND AIH.GROUP_ID = TO_CHAR(L_HEAD_ID)
            AND AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
            AND NVL(AIL.QUANTITY_INVOICED, 0) < 0;
      END IF;

      SELECT COUNT(*)
        INTO L_NEG_RECV_CNT
        FROM AP_INVOICE_LINES_ALL AIL,
             AP_INVOICES_ALL AI,
             RCV_TRANSACTIONS RT
       WHERE AI.INVOICE_ID = AIL.INVOICE_ID
         AND RT.TRANSACTION_ID = AIL.RCV_TRANSACTION_ID
         AND AI.INVOICE_NUM = L_NUM
         AND AI.SOURCE = 'CUX_EMS_INVOICE'
         AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
         AND RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING'
         AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N';

      IF L_NEG_RECV_CNT = 0 AND L_NEG_RTR_CNT = 0 THEN
         SELECT COUNT(*)
           INTO L_NEG_RECV_CNT
           FROM AP_INVOICE_LINES_INTERFACE AIL,
                AP_INVOICES_INTERFACE AIH,
                RCV_TRANSACTIONS RT
          WHERE AIH.INVOICE_ID = AIL.INVOICE_ID
            AND RT.TRANSACTION_ID = AIL.RCV_TRANSACTION_ID
            AND AIH.GROUP_ID = TO_CHAR(L_HEAD_ID)
            AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
            AND RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING';
      END IF;

      ASSERT_TRUE(L_NEG_RTR_CNT > 0,
                  'RTR_OK generated negative line bound to source RECEIVE RT=' ||
                  L_SOURCE_RCV_RT_ID ||
                  ', NEG_SRC_CNT=' || L_NEG_RTR_CNT ||
                  ', HEAD_STATUS=' || NVL(L_INT_STATUS, 'NULL') ||
                  ', HEAD_CODE=' || NVL(L_INT_CODE, 'NULL'));
      ASSERT_TRUE(L_NEG_RECV_CNT = 0,
                  'RTR_OK negative line does not bind RETURN TO RECEIVING RT, cnt=' || L_NEG_RECV_CNT);
      ASSERT_TRUE(NVL(L_LINE_STATUS, '#') = 'COMPLETE' AND NVL(L_INT_CODE, '#') NOT IN ('1045', '1046', '1047'),
                  'RTR_OK line completed return RT matching; downstream AP import code=' ||
                  NVL(L_INT_CODE, 'NULL'));

      DECLARE
         L_POD_CNT NUMBER;
         L_UOM_CNT NUMBER;
      BEGIN
         SELECT COUNT(CASE WHEN AIL.PO_DISTRIBUTION_ID IS NOT NULL THEN 1 END),
                COUNT(CASE WHEN AIL.UNIT_MEAS_LOOKUP_CODE IS NOT NULL THEN 1 END)
           INTO L_POD_CNT, L_UOM_CNT
           FROM AP_INVOICE_LINES_ALL AIL,
                AP_INVOICES_ALL AI
          WHERE AI.INVOICE_ID = AIL.INVOICE_ID
            AND AI.INVOICE_NUM = L_NUM
            AND AI.SOURCE = 'CUX_EMS_INVOICE'
            AND AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
            AND NVL(AIL.QUANTITY_INVOICED, 0) < 0
            AND NVL(AIL.DISCARDED_FLAG, 'N') = 'N';

         IF L_POD_CNT = 0 AND L_UOM_CNT = 0 THEN
            SELECT COUNT(CASE WHEN AIL.PO_DISTRIBUTION_ID IS NOT NULL THEN 1 END),
                   COUNT(CASE WHEN AIL.UNIT_OF_MEAS_LOOKUP_CODE IS NOT NULL THEN 1 END)
              INTO L_POD_CNT, L_UOM_CNT
              FROM AP_INVOICE_LINES_INTERFACE AIL,
                   AP_INVOICES_INTERFACE AIH
             WHERE AIH.INVOICE_ID = AIL.INVOICE_ID
               AND AIH.GROUP_ID = TO_CHAR(L_HEAD_ID)
               AND AIL.RCV_TRANSACTION_ID = L_SOURCE_RCV_RT_ID
               AND NVL(AIL.QUANTITY_INVOICED, 0) < 0;
         END IF;

         ASSERT_TRUE(L_POD_CNT = L_NEG_RTR_CNT AND L_UOM_CNT = L_NEG_RTR_CNT,
                     'RTR_OK negative source-RECEIVE lines have POD/UOM, neg=' || L_NEG_RTR_CNT ||
                     ', pod=' || L_POD_CNT || ', uom=' || L_UOM_CNT);
      END;

      -- 2. 退货数量不足：必须 1045，不 fallback。
      L_OVER_QTY := -1 * (ABS(L_RETURN_QTY) + 1);
      SEED_AND_RUN(P_CASE_ID     => 'RTR_SHORT',
                   P_MATCH_QTY   => L_OVER_QTY,
                   X_HEAD_ID     => L_HEAD_ID,
                   X_INVOICE_NUM => L_NUM,
                   X_INT_STATUS  => L_INT_STATUS,
                   X_INT_CODE    => L_INT_CODE,
                   X_INT_MES     => L_INT_MES,
                   X_LINE_STATUS => L_LINE_STATUS,
                   X_LINE_MSG    => L_LINE_MSG,
                   X_AP_CNT      => L_AP_CNT);

      ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR' AND NVL(L_INT_CODE, '#') = '1045',
                  'RTR_SHORT failed at precheck 1045, status/code=' ||
                  NVL(L_INT_STATUS, 'NULL') || '/' || NVL(L_INT_CODE, 'NULL'));
      ASSERT_TRUE(INSTR(NVL(L_INT_MES, '') || NVL(L_LINE_MSG, ''),
                        'RETURN TO RECEIVING') > 0
                  AND INSTR(LOWER(NVL(L_INT_MES, '') || NVL(L_LINE_MSG, '')),
                            'fallback') > 0,
                  'RTR_SHORT message states RETURN TO RECEIVING insufficient and no fallback');
      ASSERT_TRUE(L_AP_CNT = 0, 'RTR_SHORT does not create AP invoice, AP_CNT=' || L_AP_CNT);

      -- 3. V2.8 多负数行：前序行已占用同一 RETURN RT 后，后续行不应被重复扣占用。
      LOAD_MULTI_RETURN_SAMPLE;
      IF L_MULTI_FIRST_RT IS NOT NULL THEN
         SEED_MULTI_NEG_AND_RUN(X_HEAD_ID     => L_HEAD_ID,
                                X_INVOICE_NUM => L_NUM,
                                X_INT_STATUS  => L_INT_STATUS,
                                X_INT_CODE    => L_INT_CODE,
                                X_INT_MES     => L_INT_MES);
      END IF;
   END IF;

   LOG('SUMMARY PASS=' || L_PASS || ' FAIL=' || L_FAIL || ' SKIP=' || L_SKIP);
   ASSERT_TRUE(L_FAIL = 0, 'all V2.8 assertions passed');
END;
/

PROMPT
PROMPT V2.8 verification completed
EXIT;
