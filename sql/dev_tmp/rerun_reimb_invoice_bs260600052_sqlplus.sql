SET SERVEROUTPUT ON SIZE UNLIMITED
SET TIMING ON
SET LINESIZE 200
SET PAGESIZE 1000
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT Rerun APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE
PROMPT Company Code: 100
PROMPT Invoice Num : BS260600052
PROMPT ============================================================

SELECT H.INVOICE_INTERFACE_ID,
       H.INVOICE_NUM,
       H.ORG_ID,
       H.VENDOR_ID,
       H.VENDOR_NUM,
       H.ATTRIBUTE12,
       H.INT_STATUS,
       H.INT_CODE,
       SUBSTR(H.INT_MES, 1, 160) INT_MES
  FROM CUX_REIMB_INVOICE_H H
 WHERE H.INVOICE_NUM = 'BS260600052';

DECLARE
   L_ERRBUF  VARCHAR2(250);
   L_RETCODE VARCHAR2(250);
BEGIN
   APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(ERRBUF         => L_ERRBUF,
                                                      RETCODE        => L_RETCODE,
                                                      P_COMPANY_CODE => 100,
                                                      P_BATCH_NAME   => NULL,
                                                      P_GROUP_ID     => NULL,
                                                      P_INVOICE_NUM  => 'BS260600052');

   DBMS_OUTPUT.PUT_LINE('RETCODE=' || NVL(L_RETCODE, '<NULL>'));
   DBMS_OUTPUT.PUT_LINE('ERRBUF=' || NVL(L_ERRBUF, '<NULL>'));
END;
/

SELECT H.INVOICE_INTERFACE_ID,
       H.INVOICE_NUM,
       H.ORG_ID,
       H.VENDOR_ID,
       H.VENDOR_NUM,
       H.ATTRIBUTE12,
       H.INT_STATUS,
       H.INT_CODE,
       SUBSTR(H.INT_MES, 1, 240) INT_MES
  FROM CUX_REIMB_INVOICE_H H
 WHERE H.INVOICE_NUM = 'BS260600052';

EXIT;
