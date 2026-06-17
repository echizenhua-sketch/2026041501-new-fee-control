/*==============================================================================
  功能：查询符合条件的PO接收记录（应付发票PO匹配逻辑）
  作者：echizen_hua
  日期：2026-06-16
  说明：此SQL来自 CUX_PROCESS_DOC_HEC_PCK.GET_PO_RECEIPT_LINES 方法的查询逻辑
==============================================================================*/
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 1000;

DECLARE
   -- 输入参数（根据实际情况修改这些值）
   P_PO_NUMBER          VARCHAR2(50) := '4600014270';      -- PO单号
   P_ITEM_CODE          VARCHAR2(150) := 'C-211000-00';    -- 物料编码
   P_VENDOR_ID          NUMBER := 102776;                   -- 供应商ID
   P_VENDOR_SITE_ID     NUMBER := 17478;                    -- 供应商地点ID
   P_ORG_ID             NUMBER := 100;                      -- 组织ID
   P_CURRENCY_CODE      VARCHAR2(15) := 'CNY';              -- 币种
   P_RECEIVE_START_DATE DATE := TO_DATE('2026-05-01', 'YYYY-MM-DD');  -- 接收开始日期
   P_RECEIVE_END_DATE   DATE := TO_DATE('2026-06-16', 'YYYY-MM-DD');  -- 接收结束日期

   -- 输出变量
   L_COUNT              NUMBER := 0;

BEGIN
   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('查询参数：');
   DBMS_OUTPUT.PUT_LINE('  PO_NUMBER          : ' || P_PO_NUMBER);
   DBMS_OUTPUT.PUT_LINE('  ITEM_CODE          : ' || P_ITEM_CODE);
   DBMS_OUTPUT.PUT_LINE('  VENDOR_ID          : ' || P_VENDOR_ID);
   DBMS_OUTPUT.PUT_LINE('  VENDOR_SITE_ID     : ' || P_VENDOR_SITE_ID);
   DBMS_OUTPUT.PUT_LINE('  ORG_ID             : ' || P_ORG_ID);
   DBMS_OUTPUT.PUT_LINE('  CURRENCY_CODE      : ' || P_CURRENCY_CODE);
   DBMS_OUTPUT.PUT_LINE('  RECEIVE_DATE_RANGE : ' || TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                        ' ~ ' || TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD'));
   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('');

   -- 执行查询并输出结果
   FOR R IN (
      SELECT RT.TRANSACTION_ID         RCV_TRANSACTION_ID,
             RT.PO_HEADER_ID,
             RT.PO_LINE_ID,
             RT.PO_LINE_LOCATION_ID,
             RT.PO_RELEASE_ID,
             RT.AMOUNT                 RT_AMOUNT,
             RT.AMOUNT_BILLED          RT_AMOUNT_BILLED,
             PS.RECEIPT_REQUIRED_FLAG,
             PS.MATCHING_BASIS,
             SH.RECEIPT_NUM            RECEIPT_NUMBER,
             PS.SHIP_TO_LOCATION_ID,
             PL.ITEM_ID                INVENTORY_ITEM_ID,
             PL.ITEM_DESCRIPTION,
             NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
             RT.TRANSACTION_DATE,
             RT.TRANSACTION_TYPE
        FROM RCV_TRANSACTIONS             RT,
             RCV_SHIPMENT_HEADERS         SH,
             PO_HEADERS_ALL               PH,
             PO.PO_LINES_ALL              PL,
             PO_LINE_LOCATIONS_ALL        PS,
             MTL_SYSTEM_ITEMS_B           MSI,
             MTL_PARAMETERS               MP
       WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
         AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
         AND RT.PO_LINE_ID            = PL.PO_LINE_ID
         AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
         AND PL.ITEM_ID               = MSI.INVENTORY_ITEM_ID
         AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
         -- 物料走主组织 SEGMENT1：与项目内 CUX_AP_INVOICE_MATCH_PVT 一致
         AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID
         -- AP MATCH_OPTION='R' 标准接口匹配的是 RECEIVE/MATCH，DELIVER 不参与
         AND RT.TRANSACTION_TYPE      IN ('RECEIVE', 'MATCH')
         AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
         AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
         AND PS.APPROVED_FLAG         = 'Y'
         -- 排除已关闭/取消的 PO 头与发运行
         AND NVL(PH.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'FINALLY CLOSED')
         AND NVL(PS.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'CLOSED FOR INVOICE', 'FINALLY CLOSED')
         AND NVL(PS.CANCEL_FLAG, 'N')    = 'N'
         -- 币种一致：与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 1196 行一致
         AND RT.CURRENCY_CODE         = P_CURRENCY_CODE
         AND PH.SEGMENT1              = P_PO_NUMBER
         AND MSI.SEGMENT1             = P_ITEM_CODE
         -- V1.6 2026-05-20 echizen_hua: 补供应商地点过滤，避免同供应商不同地点的接收事务被误匹配
         AND RT.VENDOR_ID             = P_VENDOR_ID
         AND RT.VENDOR_SITE_ID        = P_VENDOR_SITE_ID
         AND PH.ORG_ID                = P_ORG_ID
         AND TRUNC(RT.TRANSACTION_DATE)
                 BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
       ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID, RT.ROWID
   ) LOOP
      L_COUNT := L_COUNT + 1;

      DBMS_OUTPUT.PUT_LINE('记录 #' || L_COUNT);
      DBMS_OUTPUT.PUT_LINE('  RCV_TRANSACTION_ID  : ' || R.RCV_TRANSACTION_ID);
      DBMS_OUTPUT.PUT_LINE('  TRANSACTION_TYPE    : ' || R.TRANSACTION_TYPE);
      DBMS_OUTPUT.PUT_LINE('  TRANSACTION_DATE    : ' || TO_CHAR(R.TRANSACTION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
      DBMS_OUTPUT.PUT_LINE('  RECEIPT_NUMBER      : ' || R.RECEIPT_NUMBER);
      DBMS_OUTPUT.PUT_LINE('  PO_HEADER_ID        : ' || R.PO_HEADER_ID);
      DBMS_OUTPUT.PUT_LINE('  PO_LINE_ID          : ' || R.PO_LINE_ID);
      DBMS_OUTPUT.PUT_LINE('  PO_LINE_LOCATION_ID : ' || R.PO_LINE_LOCATION_ID);
      DBMS_OUTPUT.PUT_LINE('  INVENTORY_ITEM_ID   : ' || R.INVENTORY_ITEM_ID);
      DBMS_OUTPUT.PUT_LINE('  ITEM_DESCRIPTION    : ' || R.ITEM_DESCRIPTION);
      DBMS_OUTPUT.PUT_LINE('  MATCHING_BASIS      : ' || R.MATCHING_BASIS);
      DBMS_OUTPUT.PUT_LINE('  UNIT_PRICE          : ' || R.UNIT_PRICE);
      DBMS_OUTPUT.PUT_LINE('  RT_AMOUNT           : ' || R.RT_AMOUNT);
      DBMS_OUTPUT.PUT_LINE('  RT_AMOUNT_BILLED    : ' || NVL(R.RT_AMOUNT_BILLED, 0));
      DBMS_OUTPUT.PUT_LINE('  可开票金额           : ' || (R.RT_AMOUNT - NVL(R.RT_AMOUNT_BILLED, 0)));
      DBMS_OUTPUT.PUT_LINE('  SHIP_TO_LOCATION_ID : ' || R.SHIP_TO_LOCATION_ID);
      DBMS_OUTPUT.PUT_LINE('----------------------------------------');
   END LOOP;

   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('查询完成，共找到 ' || L_COUNT || ' 条符合条件的接收记录');
   DBMS_OUTPUT.PUT_LINE('========================================');

   IF L_COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('');
      DBMS_OUTPUT.PUT_LINE('【提示】未找到符合条件的接收记录，可能原因：');
      DBMS_OUTPUT.PUT_LINE('  1. PO单号或物料编码不匹配');
      DBMS_OUTPUT.PUT_LINE('  2. 供应商ID或供应商地点ID不一致');
      DBMS_OUTPUT.PUT_LINE('  3. 接收日期不在指定范围内');
      DBMS_OUTPUT.PUT_LINE('  4. 接收记录已全部开票（RT_AMOUNT = RT_AMOUNT_BILLED）');
      DBMS_OUTPUT.PUT_LINE('  5. PO已关闭或取消');
      DBMS_OUTPUT.PUT_LINE('  6. 币种不匹配');
   END IF;

EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('');
      DBMS_OUTPUT.PUT_LINE('【错误】查询失败：' || SQLERRM);
      RAISE;
END;
/
