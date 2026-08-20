-- ================================================================
-- 烟测: GET_BAL_JE_LINES 实时返回 + 同步刷新缓存主表/明细表
-- 执行: APPS 会话直连 UAT，无 FND 上下文(模拟在线网关调用)
-- 预期: 实时返回成功，返回条数=缓存主表条数=缓存明细表条数，缓存状态为 C/SUCCESS
-- 作者: echizen_hua  日期: 2026-08-20
-- ================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
DECLARE
   L_RES             CUX_REQUEST_RES_TBL;
   L_RETURN_COUNT    NUMBER;
   L_CACHE_COUNT     NUMBER;
   L_DTL_COUNT       NUMBER;
   L_STATUS          VARCHAR2(1);
   L_REFRESH_STATUS  VARCHAR2(10);
BEGIN
   -- 1 调用实时接口：使用已有 UAT 数据量较大的期间+公司场景
   L_RES := CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES(
               '{"P_PERIOD_NAME":"2025-05","P_COMPANY_CODE":"100"}');

   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'S' THEN
      RAISE_APPLICATION_ERROR(-20001,
                               'GET_BAL_JE_LINES 失败，STATUS=' ||
                               CASE WHEN L_RES.COUNT = 0 THEN 'NO_RESULT'
                                    ELSE L_RES(1).RETURN_STATUS END);
   END IF;

   -- 2 统计实时返回 JSON 行数：每条记录固定包含一个 jeHeaderId 字段
   L_RETURN_COUNT := REGEXP_COUNT(L_RES(1).RETURN_DATA, '"jeHeaderId":');

   -- 3 核对缓存主表和明细表的同步刷新结果
   SELECT RECORD_COUNT, STATUS, REFRESH_STATUS
     INTO L_CACHE_COUNT, L_STATUS, L_REFRESH_STATUS
     FROM CUX_BAL_JE_LINES_CACHE
    WHERE PERIOD_NAME = '2025-05'
      AND COMPANY_CODE = '100'
      AND STATUS = 'C';

   SELECT COUNT(*)
     INTO L_DTL_COUNT
     FROM CUX_BAL_JE_LINES_DTL D
    WHERE D.PERIOD_NAME = '2025-05'
      AND D.COMPANY_CODE = '100';

   DBMS_OUTPUT.PUT_LINE('RETURN_STATUS=' || L_RES(1).RETURN_STATUS ||
                        ', RETURN_COUNT=' || L_RETURN_COUNT ||
                        ', CACHE_COUNT=' || L_CACHE_COUNT ||
                        ', DTL_COUNT=' || L_DTL_COUNT ||
                        ', CACHE_STATUS=' || L_STATUS ||
                        ', REFRESH_STATUS=' || L_REFRESH_STATUS);

   IF L_RETURN_COUNT <> L_CACHE_COUNT OR L_RETURN_COUNT <> L_DTL_COUNT OR
      L_STATUS <> 'C' OR L_REFRESH_STATUS <> 'SUCCESS' THEN
      RAISE_APPLICATION_ERROR(-20002,
                               '实时返回与缓存主表/明细表数量或状态不一致');
   END IF;

   DBMS_OUTPUT.PUT_LINE('PASS: 实时返回、缓存主表、缓存明细表三者一致');
END;
/
EXIT;
