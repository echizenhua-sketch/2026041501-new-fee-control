-- ============================================================================
-- 功能：并发测试 Session B - 创建付款计划（延迟200ms后执行）
-- 作者：echizen_hua
-- 日期：2026-06-12
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 200;
SET PAGESIZE 1000;

DECLARE
   V_RETURN_STATUS VARCHAR2(1);
   V_RETURN_MSG    VARCHAR2(4000);
   V_ERR_COUNT     NUMBER;
   V_START_TIME    TIMESTAMP;
BEGIN
   -- 延迟200ms，让 Session A 先抢锁
   DBMS_LOCK.SLEEP(0.2);

   V_START_TIME := SYSTIMESTAMP;

   DBMS_OUTPUT.PUT_LINE('========================================');
   DBMS_OUTPUT.PUT_LINE('Session B 开始: ' || TO_CHAR(V_START_TIME, 'YYYY-MM-DD HH24:MI:SS.FF3'));
   DBMS_OUTPUT.PUT_LINE('========================================');

   CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_PAYMENT_SCHEDULE(
      X_RETURN_STATUS => V_RETURN_STATUS,
      X_RETURN_MSG    => V_RETURN_MSG,
      X_ERR_COUNT     => V_ERR_COUNT,
      P_COMPANY_CODE  => 100,
      P_ORG_ID        => 152,
      P_INVOICE_NUM   => 'ER55303367',
      P_USER          => NULL
   );

   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('Session B 执行结果:');
   DBMS_OUTPUT.PUT_LINE('  STATUS: ' || V_RETURN_STATUS);
   DBMS_OUTPUT.PUT_LINE('  ERR_COUNT: ' || V_ERR_COUNT);
   DBMS_OUTPUT.PUT_LINE('  MESSAGE: ' || SUBSTR(V_RETURN_MSG, 1, 500));
   DBMS_OUTPUT.PUT_LINE('  耗时(秒): ' || ROUND((EXTRACT(SECOND FROM (SYSTIMESTAMP - V_START_TIME))), 3));
   DBMS_OUTPUT.PUT_LINE('========================================');

   COMMIT;
END;
/

EXIT;
