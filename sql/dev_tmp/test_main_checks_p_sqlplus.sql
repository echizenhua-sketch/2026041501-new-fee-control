SET SERVEROUTPUT ON SIZE 1000000
SET TIMING ON
SET LINESIZE 200
SET PAGESIZE 1000

DECLARE
   V_ERRBUF  VARCHAR2(1000);
   V_RETCODE VARCHAR2(1);
BEGIN
   DBMS_OUTPUT.PUT_LINE('=== MAIN_CHECKS_P 开始 ===');
   CUX_EMS_AP_INTERFACE_PKG.MAIN_CHECKS_P(ERRBUF       => V_ERRBUF,
                                            RETCODE      => V_RETCODE,
                                            P_ORG_ID     => 124,
                                            P_BATCH_NAME => 'TEST_PREPAY_20260528',
                                            P_EMS_NAME   => NULL);
   DBMS_OUTPUT.PUT_LINE('RETCODE=' || V_RETCODE);
   DBMS_OUTPUT.PUT_LINE('ERRBUF=' || V_ERRBUF);
   DBMS_OUTPUT.PUT_LINE('=== MAIN_CHECKS_P 结束 ===');
   COMMIT;
END;
/

EXIT;
