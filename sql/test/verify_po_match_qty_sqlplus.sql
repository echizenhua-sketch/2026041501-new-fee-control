SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK ON
SET DEFINE OFF

PROMPT =============================================================================
PROMPT 验证：对前 5 条 RECEIVE 候选样本，调用可开票数量 API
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
            DBMS_OUTPUT.PUT_LINE('GET_QUANTITIES failed RT_ID='||R.TRANSACTION_ID||': '||SQLERRM);
      END;
      DBMS_OUTPUT.PUT_LINE(RPAD('--',80,'-'));
      DBMS_OUTPUT.PUT_LINE('RT_ID='||R.TRANSACTION_ID
                          ||' PO='||R.PO_NUMBER
                          ||' ITEM='||R.ITEM_CODE
                          ||' OU='||R.ORG_ID
                          ||' DATE='||TO_CHAR(R.TRANSACTION_DATE,'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('  MATCHING='||R.MATCHING_BASIS
                          ||' RCPT_REQ='||R.RECEIPT_REQUIRED_FLAG
                          ||' UNIT_PRICE='||R.UNIT_PRICE);
      DBMS_OUTPUT.PUT_LINE('  QTY_INVOICED(可开票净数量)='||L_QTY_INVOICED
                          ||'  RECT_QTY_BILLED(已开票)='||L_RECT_QTY_BILLED);
      IF L_QTY_INVOICED IS NOT NULL AND R.UNIT_PRICE IS NOT NULL THEN
         DBMS_OUTPUT.PUT_LINE('  ==> 预期生成行金额 AMOUNT='||
                              ROUND(L_QTY_INVOICED * R.UNIT_PRICE, 2));
      END IF;
   END LOOP;
END;
/

EXIT;
