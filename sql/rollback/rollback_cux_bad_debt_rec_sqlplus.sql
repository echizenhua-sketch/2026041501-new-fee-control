-- ================================================================
-- 用途: 坏账计提生成收款单（V1.3）对象回滚脚本
-- 范围: CUX_BAD_DEBT_REC_V 视图、CUX_BAD_DEBT_REC_LINE / CUX_BAD_DEBT_REC_CTRL 表、
--       APPS 同义词；索引 CUX_HEC_GL_INTERFACE_N4 默认保留（纯性能优化，不影响业务）。
-- 执行: APPS 会话，脚本幂等（对象不存在则跳过）
-- 警告:
--   1) DROP TABLE 会永久丢失控制表与源行快照，属业务审计证据；
--      执行前必须确认控制表无未解决异常数据，并已按保留策略导出备份。
--   2) 本脚本不删除并发程序注册记录；如需下线，另行禁用或删除
--      FND_CONCURRENT_PROGRAMS 中 CUX_BAD_DEBT_TO_RECEIPT。
-- 作者: echizen_hua  日期: 2026-11-02
-- ================================================================
SET SERVEROUTPUT ON
SET LINESIZE 200
SET FEEDBACK ON

DECLARE
   L_CNT NUMBER := 0;

   -- 1 按对象类型安全删除（不存在则跳过）
   PROCEDURE DROP_OBJ(P_TYPE IN VARCHAR2, P_OWNER IN VARCHAR2, P_NAME IN VARCHAR2) IS
      L_EXIST NUMBER := 0;
   BEGIN
      SELECT COUNT(*)
        INTO L_EXIST
        FROM ALL_OBJECTS
       WHERE OWNER = P_OWNER
         AND OBJECT_NAME = P_NAME
         AND OBJECT_TYPE = P_TYPE;

      IF L_EXIST > 0 THEN
         EXECUTE IMMEDIATE 'DROP ' || P_TYPE || ' ' || P_OWNER || '.' || P_NAME;
         DBMS_OUTPUT.PUT_LINE('已删除 ' || P_TYPE || ' ' || P_OWNER || '.' || P_NAME);
      ELSE
         DBMS_OUTPUT.PUT_LINE('不存在，跳过 ' || P_TYPE || ' ' || P_OWNER || '.' || P_NAME);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         DBMS_OUTPUT.PUT_LINE('删除失败 ' || P_TYPE || ' ' || P_OWNER || '.' || P_NAME || ' : ' || SQLERRM);
         RAISE;
   END DROP_OBJ;

   PROCEDURE DROP_SYN(P_OWNER IN VARCHAR2, P_NAME IN VARCHAR2) IS
      L_EXIST NUMBER := 0;
   BEGIN
      SELECT COUNT(*)
        INTO L_EXIST
        FROM ALL_SYNONYMS
       WHERE OWNER = P_OWNER
         AND SYNONYM_NAME = P_NAME;

      IF L_EXIST > 0 THEN
         EXECUTE IMMEDIATE 'DROP SYNONYM ' || P_OWNER || '.' || P_NAME;
         DBMS_OUTPUT.PUT_LINE('已删除 SYNONYM ' || P_OWNER || '.' || P_NAME);
      ELSE
         DBMS_OUTPUT.PUT_LINE('不存在，跳过 SYNONYM ' || P_OWNER || '.' || P_NAME);
      END IF;
   END DROP_SYN;
BEGIN
   -- 2 视图优先（依赖两张表）
   DROP_OBJ('VIEW', 'CUX', 'CUX_BAD_DEBT_REC_V');

   -- 3 明细表先于控制表
   DROP_OBJ('TABLE', 'CUX', 'CUX_BAD_DEBT_REC_LINE');
   DROP_OBJ('TABLE', 'CUX', 'CUX_BAD_DEBT_REC_CTRL');

   -- 4 APPS 同义词
   DROP_SYN('APPS', 'CUX_BAD_DEBT_REC_V');
   DROP_SYN('APPS', 'CUX_BAD_DEBT_REC_LINE');
   DROP_SYN('APPS', 'CUX_BAD_DEBT_REC_CTRL');

   DBMS_OUTPUT.PUT_LINE('回滚完成。索引 CUX_HEC_GL_INTERFACE_N4 保留；如需删除请人工评估后执行。');
EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('回滚中断: ' || SQLERRM);
      RAISE;
END;
/

PROMPT ===== 回读校验：坏账收款对象应全部不存在 =====
SELECT COUNT(*) AS REMAIN_CNT
  FROM ALL_OBJECTS
 WHERE OBJECT_NAME IN ('CUX_BAD_DEBT_REC_V', 'CUX_BAD_DEBT_REC_LINE', 'CUX_BAD_DEBT_REC_CTRL');

EXIT;
