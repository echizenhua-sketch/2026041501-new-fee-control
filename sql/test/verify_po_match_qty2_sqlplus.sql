SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK ON
SET DEFINE OFF

PROMPT =============================================================================
PROMPT 直接调用 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES 看可开票净数量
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

   L_ORDERED_PO    NUMBER; L_CANCEL_PO    NUMBER; L_RECEIVED_PO  NUMBER;
   L_CORRECTED_PO NUMBER; L_DELIV_PO     NUMBER; L_RTV_PO       NUMBER;
   L_BILLED_PO    NUMBER; L_ACCEPT_PO    NUMBER; L_REJECT_PO    NUMBER;
   L_ORDERED_TXN  NUMBER; L_CANCEL_TXN   NUMBER; L_RECEIVED_TXN NUMBER;
   L_CORRECTED_TXN NUMBER; L_DELIV_TXN   NUMBER; L_RTV_TXN     NUMBER;
   L_BILLED_TXN   NUMBER; L_ACCEPT_TXN   NUMBER; L_REJECT_TXN   NUMBER;
   L_NET_RECVD    NUMBER; L_QTY_INVOICED NUMBER;
BEGIN
   FOR R IN C_SAMPLE LOOP
      BEGIN
         MO_GLOBAL.SET_POLICY_CONTEXT('S', R.ORG_ID);
         MO_GLOBAL.INIT('SQLAP');
         RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(
            TOP_TRANSACTION_ID => R.TRANSACTION_ID,
            ORDERED_PO_QTY     => L_ORDERED_PO,
            CANCELLED_PO_QTY   => L_CANCEL_PO,
            RECEIVED_PO_QTY    => L_RECEIVED_PO,
            CORRECTED_PO_QTY   => L_CORRECTED_PO,
            DELIVERED_PO_QTY   => L_DELIV_PO,
            RTV_PO_QTY         => L_RTV_PO,
            BILLED_PO_QTY      => L_BILLED_PO,
            ACCEPTED_PO_QTY    => L_ACCEPT_PO,
            REJECTED_PO_QTY    => L_REJECT_PO,
            ORDERED_TXN_QTY    => L_ORDERED_TXN,
            CANCELLED_TXN_QTY  => L_CANCEL_TXN,
            RECEIVED_TXN_QTY   => L_RECEIVED_TXN,
            CORRECTED_TXN_QTY  => L_CORRECTED_TXN,
            DELIVERED_TXN_QTY  => L_DELIV_TXN,
            RTV_TXN_QTY        => L_RTV_TXN,
            BILLED_TXN_QTY     => L_BILLED_TXN,
            ACCEPTED_TXN_QTY   => L_ACCEPT_TXN,
            REJECTED_TXN_QTY   => L_REJECT_TXN);
         L_NET_RECVD := NVL(L_RECEIVED_TXN,0) + NVL(L_CORRECTED_TXN,0) - NVL(L_RTV_TXN,0);
         L_QTY_INVOICED := L_NET_RECVD - NVL(L_BILLED_TXN,0);
      EXCEPTION
         WHEN OTHERS THEN
            DBMS_OUTPUT.PUT_LINE('ERR RT_ID='||R.TRANSACTION_ID||': '||SQLERRM);
            L_QTY_INVOICED := NULL;
      END;

      DBMS_OUTPUT.PUT_LINE(RPAD('--',80,'-'));
      DBMS_OUTPUT.PUT_LINE('RT_ID='||R.TRANSACTION_ID
                          ||' PO='||R.PO_NUMBER
                          ||' ITEM='||R.ITEM_CODE
                          ||' OU='||R.ORG_ID
                          ||' DATE='||TO_CHAR(R.TRANSACTION_DATE,'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('  MATCHING='||R.MATCHING_BASIS||' RCPT_REQ='||R.RECEIPT_REQUIRED_FLAG
                          ||' UNIT_PRICE='||R.UNIT_PRICE);
      DBMS_OUTPUT.PUT_LINE('  RCV_TXN_QTY='||L_RECEIVED_TXN
                          ||' CORRECTED_TXN='||L_CORRECTED_TXN
                          ||' RTV_TXN='||L_RTV_TXN
                          ||' BILLED_TXN='||L_BILLED_TXN);
      DBMS_OUTPUT.PUT_LINE('  ==> 净接收='||L_NET_RECVD
                          ||' 可开票='||L_QTY_INVOICED
                          ||' 行金额='||CASE WHEN L_QTY_INVOICED IS NOT NULL AND R.UNIT_PRICE IS NOT NULL
                                               THEN TO_CHAR(ROUND(L_QTY_INVOICED * R.UNIT_PRICE, 2)) END);
   END LOOP;
END;
/

EXIT;
