-- ================================================================
-- 测试: CUX_BAL_JE_LINES_CACHE 按 ALPHA_GL_ACC 第一字段过滤科目
-- 用法: sqlplus apps/apps@ebs_UAT @test_cux_bal_je_first_attribute_sqlplus.sql 2025-06 100 12310401
-- 参数1=会计期间 参数2=公司编码 参数3=科目段3
-- 预期: 当 ALPHA_GL_ACC 第一字段为 N 时，CUX_BAL_JE_LINES_DTL 不得存在该科目行
-- 作者: echizen_hua  日期: 2026-08-19
-- ================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200

DECLARE
   L_PERIOD       VARCHAR2(30)  := '&1';
   L_COMPANY      VARCHAR2(100) := '&2';
   L_ACCOUNT      VARCHAR2(100) := '&3';
   L_FIRST_FIELD  VARCHAR2(1);
   L_DTL_COUNT    NUMBER;
BEGIN
   IF L_PERIOD IS NULL OR L_PERIOD = '&1'
      OR L_COMPANY IS NULL OR L_COMPANY = '&2'
      OR L_ACCOUNT IS NULL OR L_ACCOUNT = '&3' THEN
      RAISE_APPLICATION_ERROR(-20001,
                              '请传入期间、公司和科目，例如 2025-06 100 12310401');
   END IF;

   -- 1.1 读取 ALPHA_GL_ACC 科目值的弹性域第一字段
   SELECT SUBSTR(FV.COMPILED_VALUE_ATTRIBUTES, 1, 1)
     INTO L_FIRST_FIELD
     FROM FND_FLEX_VALUES_VL FV
    WHERE FV.FLEX_VALUE_SET_ID = 1015873
      AND FV.FLEX_VALUE = L_ACCOUNT;

   -- 2.1 刷新指定期间+公司，确保断言针对本次刷新结果
   APPS.CUX_PROC_BAL_JE_LINES_CACHE_PKG.REFRESH_CACHE(
      P_PERIOD_NAME  => L_PERIOD,
      P_COMPANY_CODE => L_COMPANY,
      P_MODE         => 'REQUEST');

   -- 3.1 统计刷新后明细表中的目标科目
   SELECT COUNT(*)
     INTO L_DTL_COUNT
     FROM CUX_BAL_JE_LINES_DTL D
    WHERE D.PERIOD_NAME = L_PERIOD
      AND D.COMPANY_CODE = TRIM(L_COMPANY)
      AND D.ACCOUNT_SEGMENT = L_ACCOUNT;

   DBMS_OUTPUT.PUT_LINE('ALPHA_GL_ACC=' || L_ACCOUNT ||
                        ', FIRST_FIELD=' || NVL(L_FIRST_FIELD, 'NULL') ||
                        ', DTL_COUNT=' || L_DTL_COUNT);

   -- 4.1 业务断言：第一字段不是 Y 时，目标科目不得进入明细表
   IF L_FIRST_FIELD <> 'Y' AND L_DTL_COUNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              '过滤失败：ALPHA_GL_ACC 第一字段不为 Y，但明细表仍存在目标科目');
   END IF;

   DBMS_OUTPUT.PUT_LINE('TEST PASSED');
EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('TEST FAILED: ' || SQLERRM);
      RAISE;
END;
/
EXIT;
