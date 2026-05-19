-- =============================================================================
-- Program Name : verify_po_match_data_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-05-19
-- Description  : 应付发票 PO 匹配落地方案数据验证
--                1) 验证 TRANSACTION_TYPE IN ('RECEIVE','MATCH') 能查到 VENDOR 来源接收
--                2) 找出 1-2 组完整可用的测试样本（PO + 物料 + 接收日期范围）
--                3) 用 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES 验证可开票数量
--                4) 检查 PO 行匹配方式 (QUANTITY vs AMOUNT) 与币种精度
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK ON
SET TIMING ON
SET DEFINE OFF

PROMPT =============================================================================
PROMPT STEP 1. 对比 TRANSACTION_TYPE：DELIVER vs RECEIVE/MATCH（近 6 个月，限制 ROWNUM）
PROMPT =============================================================================

SELECT RT.TRANSACTION_TYPE,
       SH.RECEIPT_SOURCE_CODE,
       COUNT(*) CNT
  FROM RCV_TRANSACTIONS     RT,
       RCV_SHIPMENT_HEADERS SH
 WHERE RT.SHIPMENT_HEADER_ID = SH.SHIPMENT_HEADER_ID
   AND RT.TRANSACTION_DATE >= ADD_MONTHS(TRUNC(SYSDATE), -6)
   AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
 GROUP BY RT.TRANSACTION_TYPE, SH.RECEIPT_SOURCE_CODE
 ORDER BY CNT DESC;

PROMPT =============================================================================
PROMPT STEP 2. 找候选测试样本：近 6 个月、有 RECEIVE 事务、PO 行有 ITEM_ID
PROMPT          按"未全开票数量"筛选，只保留还能开票的样本
PROMPT =============================================================================

WITH RT_BASE AS (
   SELECT RT.TRANSACTION_ID,
          RT.PO_HEADER_ID,
          RT.PO_LINE_ID,
          RT.PO_LINE_LOCATION_ID,
          RT.VENDOR_ID,
          RT.VENDOR_SITE_ID,
          RT.TRANSACTION_DATE,
          PH.SEGMENT1                              PO_NUMBER,
          PH.ORG_ID,
          PL.ITEM_ID,
          PS.SHIP_TO_ORGANIZATION_ID,
          PS.MATCHING_BASIS,
          NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE)   UNIT_PRICE,
          PS.QUANTITY                              SHIPMENT_QTY,
          PS.QUANTITY_BILLED                       SHIPMENT_QTY_BILLED,
          PS.QUANTITY_RECEIVED                     SHIPMENT_QTY_RECEIVED,
          MP.MASTER_ORGANIZATION_ID
     FROM RCV_TRANSACTIONS      RT,
          RCV_SHIPMENT_HEADERS  SH,
          PO_HEADERS_ALL        PH,
          PO.PO_LINES_ALL       PL,
          PO_LINE_LOCATIONS_ALL PS,
          MTL_PARAMETERS        MP
    WHERE RT.SHIPMENT_HEADER_ID  = SH.SHIPMENT_HEADER_ID
      AND RT.PO_HEADER_ID        = PH.PO_HEADER_ID
      AND RT.PO_LINE_ID          = PL.PO_LINE_ID
      AND RT.PO_LINE_LOCATION_ID = PS.LINE_LOCATION_ID
      AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
      AND RT.TRANSACTION_TYPE IN ('RECEIVE','MATCH')
      AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
      AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
      AND PS.APPROVED_FLAG = 'Y'
      AND RT.TRANSACTION_DATE >= ADD_MONTHS(TRUNC(SYSDATE), -6)
      AND PL.ITEM_ID IS NOT NULL
      AND PS.QUANTITY > NVL(PS.QUANTITY_BILLED, 0)
)
SELECT *
  FROM (SELECT RT_BASE.*,
               (SELECT MSI.SEGMENT1
                  FROM MTL_SYSTEM_ITEMS_B MSI
                 WHERE MSI.INVENTORY_ITEM_ID = RT_BASE.ITEM_ID
                   AND MSI.ORGANIZATION_ID   = RT_BASE.MASTER_ORGANIZATION_ID
                   AND ROWNUM = 1)              ITEM_CODE,
               (SELECT COUNT(1)
                  FROM RCV_TRANSACTIONS RT2,
                       RCV_SHIPMENT_HEADERS SH2
                 WHERE RT2.SHIPMENT_HEADER_ID = SH2.SHIPMENT_HEADER_ID
                   AND SH2.RECEIPT_SOURCE_CODE = 'VENDOR'
                   AND RT2.TRANSACTION_TYPE IN ('RECEIVE','MATCH')
                   AND RT2.PO_HEADER_ID = RT_BASE.PO_HEADER_ID
                   AND RT2.PO_LINE_ID   = RT_BASE.PO_LINE_ID
                   AND RT2.TRANSACTION_DATE
                          BETWEEN RT_BASE.TRANSACTION_DATE - 30
                              AND RT_BASE.TRANSACTION_DATE + 30) NEARBY_RT_CNT
          FROM RT_BASE)
 WHERE ITEM_CODE IS NOT NULL
   AND ROWNUM <= 10
 ORDER BY NEARBY_RT_CNT DESC, TRANSACTION_DATE DESC;

PROMPT =============================================================================
PROMPT STEP 3. 选其中一条候选，用 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES 算可开票净数量
PROMPT          （这里仅打印 SQL；实际值在 STEP 4 PL/SQL 块中算出）
PROMPT =============================================================================

PROMPT =============================================================================
PROMPT STEP 4. 对 STEP 2 的前 5 条样本逐条调用 GET_QUANTITIES，输出可开票净数量
PROMPT =============================================================================

DECLARE
   CURSOR C_SAMPLE IS
      WITH RT_BASE AS (
         SELECT RT.TRANSACTION_ID,
                RT.PO_HEADER_ID,
                RT.PO_LINE_ID,
                RT.PO_LINE_LOCATION_ID,
                RT.TRANSACTION_DATE,
                PH.SEGMENT1                            PO_NUMBER,
                PH.ORG_ID,
                PL.ITEM_ID,
                PS.SHIP_TO_ORGANIZATION_ID,
                PS.MATCHING_BASIS,
                PS.RECEIPT_REQUIRED_FLAG,
                NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                MP.MASTER_ORGANIZATION_ID
           FROM RCV_TRANSACTIONS      RT,
                RCV_SHIPMENT_HEADERS  SH,
                PO_HEADERS_ALL        PH,
                PO.PO_LINES_ALL       PL,
                PO_LINE_LOCATIONS_ALL PS,
                MTL_PARAMETERS        MP
          WHERE RT.SHIPMENT_HEADER_ID  = SH.SHIPMENT_HEADER_ID
            AND RT.PO_HEADER_ID        = PH.PO_HEADER_ID
            AND RT.PO_LINE_ID          = PL.PO_LINE_ID
            AND RT.PO_LINE_LOCATION_ID = PS.LINE_LOCATION_ID
            AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
            AND RT.TRANSACTION_TYPE IN ('RECEIVE','MATCH')
            AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
            AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
            AND PS.APPROVED_FLAG = 'Y'
            AND RT.TRANSACTION_DATE >= ADD_MONTHS(TRUNC(SYSDATE), -6)
            AND PL.ITEM_ID IS NOT NULL
            AND PS.QUANTITY > NVL(PS.QUANTITY_BILLED, 0)
      )
      SELECT RT_BASE.*,
             (SELECT MSI.SEGMENT1
                FROM MTL_SYSTEM_ITEMS_B MSI
               WHERE MSI.INVENTORY_ITEM_ID = RT_BASE.ITEM_ID
                 AND MSI.ORGANIZATION_ID   = RT_BASE.MASTER_ORGANIZATION_ID
                 AND ROWNUM = 1) ITEM_CODE
        FROM RT_BASE
       WHERE ROWNUM <= 5;

   L_QTY_INVOICED    NUMBER;
   L_RECT_QTY_BILLED NUMBER;
BEGIN
   FOR R IN C_SAMPLE LOOP
      L_QTY_INVOICED    := NULL;
      L_RECT_QTY_BILLED := NULL;
      BEGIN
         CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY(
            P_RCV_TRANSACTION_ID    => R.TRANSACTION_ID,
            P_RECEIPT_REQUIRED_FLAG => R.RECEIPT_REQUIRED_FLAG,
            X_QTY_INVOICED          => L_QTY_INVOICED,
            X_RECT_QTY_BILLED       => L_RECT_QTY_BILLED);
      EXCEPTION
         WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('GET_QUANTITIES failed for RT_ID='||R.TRANSACTION_ID||': '||SQLERRM);
      END;

      DBMS_OUTPUT.PUT_LINE('---- SAMPLE ----');
      DBMS_OUTPUT.PUT_LINE('  RT_TRANSACTION_ID = '||R.TRANSACTION_ID);
      DBMS_OUTPUT.PUT_LINE('  PO_NUMBER         = '||R.PO_NUMBER);
      DBMS_OUTPUT.PUT_LINE('  ITEM_CODE         = '||R.ITEM_CODE);
      DBMS_OUTPUT.PUT_LINE('  ORG_ID(OU)        = '||R.ORG_ID);
      DBMS_OUTPUT.PUT_LINE('  SHIP_TO_ORG       = '||R.SHIP_TO_ORGANIZATION_ID);
      DBMS_OUTPUT.PUT_LINE('  MASTER_ORG        = '||R.MASTER_ORGANIZATION_ID);
      DBMS_OUTPUT.PUT_LINE('  TRANSACTION_DATE  = '||TO_CHAR(R.TRANSACTION_DATE,'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('  MATCHING_BASIS    = '||R.MATCHING_BASIS);
      DBMS_OUTPUT.PUT_LINE('  UNIT_PRICE        = '||R.UNIT_PRICE);
      DBMS_OUTPUT.PUT_LINE('  QTY_INVOICED      = '||L_QTY_INVOICED);
      DBMS_OUTPUT.PUT_LINE('  RECT_QTY_BILLED   = '||L_RECT_QTY_BILLED);
   END LOOP;
END;
/

PROMPT =============================================================================
PROMPT STEP 5. 看 PO 匹配方式与币种精度
PROMPT =============================================================================

SELECT MATCHING_BASIS, COUNT(*) CNT
  FROM PO_LINE_LOCATIONS_ALL PS,
       PO_HEADERS_ALL        PH
 WHERE PS.PO_HEADER_ID = PH.PO_HEADER_ID
   AND PS.APPROVED_FLAG = 'Y'
   AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
   AND PS.CREATION_DATE >= ADD_MONTHS(TRUNC(SYSDATE), -6)
 GROUP BY MATCHING_BASIS;

SELECT CURRENCY_CODE, PRECISION, MINIMUM_ACCOUNTABLE_UNIT
  FROM FND_CURRENCIES
 WHERE CURRENCY_CODE IN ('CNY','USD','JPY','KRW','EUR','HKD');

EXIT;
