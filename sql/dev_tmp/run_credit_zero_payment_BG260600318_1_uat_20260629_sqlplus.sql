SET SERVEROUTPUT ON

DECLARE
   L_ERRBUF  VARCHAR2(4000);
   L_RETCODE VARCHAR2(30);
BEGIN
   APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         => L_ERRBUF,
                                                            RETCODE        => L_RETCODE,
                                                            P_COMPANY_CODE => '100',
                                                            P_INVOICE_NUM  => 'BG260600318-1');
   DBMS_OUTPUT.PUT_LINE('RETCODE=' || L_RETCODE);
   DBMS_OUTPUT.PUT_LINE('ERRBUF=' || L_ERRBUF);
END;
/

EXIT;
