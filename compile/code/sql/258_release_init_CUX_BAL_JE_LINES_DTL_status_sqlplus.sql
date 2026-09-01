-- ===============================================================
-- 脚本名称: init_CUX_BAL_JE_LINES_DTL_status_sqlplus.sql
-- 编写作者: echizen_hua
-- 编写日期: 2026-09-01
-- 脚本用途: 初始化 CUX_BAL_JE_LINES_DTL 历史存量数据推送状态为 SUCCESS
-- 执行环境: EBS APPS 用户 (SQLPlus)
-- ===============================================================

SET SERVEROUTPUT ON SIZE 1000000;
SET TIMING ON;
SET FEEDBACK ON;

DECLARE
   L_ROWCOUNT NUMBER := 0;
BEGIN
   DBMS_OUTPUT.PUT_LINE('--- 开始初始化 CUX_BAL_JE_LINES_DTL 历史数据状态 ---');

   UPDATE CUX.CUX_BAL_JE_LINES_DTL
      SET ATTRIBUTE1       = 'SUCCESS',
          ATTRIBUTE2       = TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS'),
          LAST_UPDATE_DATE = SYSDATE
    WHERE ATTRIBUTE1 IS NULL;

   L_ROWCOUNT := SQL%ROWCOUNT;
   COMMIT;

   DBMS_OUTPUT.PUT_LINE('--- 初始化完成，已更新 ' || L_ROWCOUNT || ' 条记录状态为 SUCCESS ---');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('--- 初始化异常: ' || SQLERRM || ' ---');
      RAISE;
END;
/

EXIT;
