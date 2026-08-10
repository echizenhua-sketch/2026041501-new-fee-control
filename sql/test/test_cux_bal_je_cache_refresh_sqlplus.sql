-- ================================================================
-- 测试: CUX_BAL_JE_LINES_CACHE 刷新请求包
-- 用法: sqlplus apps/apps@ebs_UAT @test_cux_bal_je_cache_refresh_sqlplus.sql 2025-05 100
--       参数1=会计期间 参数2=公司编码(为空表示全部公司)
-- 作者: echizen_hua  日期: 2026-08-10
-- ================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

DECLARE
   L_PERIOD  VARCHAR2(30) := '&1';
   L_COMPANY VARCHAR2(100) := '&2';
   L_CNT     NUMBER;
BEGIN
   IF L_PERIOD IS NULL OR L_PERIOD = '&1' THEN
      RAISE_APPLICATION_ERROR(-20001, '请传入会计期间，例如 2025-05');
   END IF;

   APPS.CUX_PROC_BAL_JE_LINES_CACHE_PKG.REFRESH_CACHE(P_PERIOD_NAME  => L_PERIOD,
                                                      P_COMPANY_CODE => L_COMPANY,
                                                      P_MODE         => 'REQUEST');

   SELECT RECORD_COUNT
     INTO L_CNT
     FROM CUX_BAL_JE_LINES_CACHE
    WHERE PERIOD_NAME = L_PERIOD
      AND COMPANY_CODE = NVL(TRIM(L_COMPANY), 'ALL')
      AND STATUS = 'C';

   DBMS_OUTPUT.PUT_LINE('刷新完成, 期间=' || L_PERIOD || ', 公司=' || NVL(L_COMPANY,'ALL') ||
                        ', 条数=' || L_CNT);
EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('刷新失败: ' || SQLERRM);
      RAISE;
END;
/
EXIT;