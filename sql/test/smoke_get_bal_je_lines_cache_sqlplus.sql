-- ================================================================
-- 烟测: GET_BAL_JE_LINES 缓存命中/未命中+自动提交刷新
-- 执行: APPS 会话直连 UAT，无 FND 上下文(模拟在线网关调用)
-- 预期: HIT 返回 2025-05/ALL 缓存报文; MISS 返回 [] 并提交 CUXBALJECACHEREFRESH
-- 作者: echizen_hua  日期: 2026-08-10
-- ================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
DECLARE
   L_RES CUX_REQUEST_RES_TBL;
   L_MSG VARCHAR2(4000);
BEGIN
   -- 1 命中测试: 2025-05/ALL 已有缓存
   L_RES := CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES('{"P_PERIOD_NAME":"2025-05","P_COMPANY_CODE":"ALL"}');
   L_MSG := 'HIT: STATUS=' || L_RES(1).RETURN_STATUS || ' LEN=' || LENGTH(L_RES(1).RETURN_DATA) || ' HEAD=' || SUBSTR(L_RES(1).RETURN_DATA, 1, 120);
   DBMS_OUTPUT.PUT_LINE(L_MSG);

   -- 2 结果判断: 2025-04/ALL 无缓存时应返回空数组并自动提交刷新请求；
   --    已有缓存（含重算后条数=0）时应命中直接返回。
   --    空结果无法仅凭返回体区分 MISS/HIT，以包日志“命中缓存直接返回”/“未命中缓存返回空”为准
   L_RES := CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES('{"P_PERIOD_NAME":"2025-04","P_COMPANY_CODE":"ALL"}');
   IF L_RES(1).RETURN_DATA IS NOT NULL AND LENGTH(L_RES(1).RETURN_DATA) > 2 THEN
      L_MSG := 'HIT: STATUS=' || L_RES(1).RETURN_STATUS || ' LEN=' || LENGTH(L_RES(1).RETURN_DATA) ||
               ' HEAD=' || SUBSTR(L_RES(1).RETURN_DATA, 1, 120);
   ELSE
      L_MSG := 'EMPTY: STATUS=' || L_RES(1).RETURN_STATUS || ' DATA=' || L_RES(1).RETURN_DATA ||
               ' LEN=' || LENGTH(L_RES(1).RETURN_DATA);
   END IF;
   DBMS_OUTPUT.PUT_LINE(L_MSG);
END;
/
EXIT;
