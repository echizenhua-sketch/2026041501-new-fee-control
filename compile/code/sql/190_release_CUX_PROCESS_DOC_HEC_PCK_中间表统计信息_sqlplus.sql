SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT HEC 中间表统计信息收集脚本
PROMPT 说明：默认预览，不收集统计信息；确认上线窗口后设置 P_EXECUTE_STATS=Y。
PROMPT ============================================================

DEFINE P_EXECUTE_STATS = 'N'

DECLARE
   PROCEDURE GATHER_TABLE_STATS_IF_NEEDED(P_OWNER IN VARCHAR2,
                                          P_TABLE IN VARCHAR2) IS
      L_NUM_ROWS      NUMBER;
      L_BLOCKS        NUMBER;
      L_LAST_ANALYZED DATE;
   BEGIN
      SELECT NUM_ROWS,
             BLOCKS,
             LAST_ANALYZED
        INTO L_NUM_ROWS,
             L_BLOCKS,
             L_LAST_ANALYZED
        FROM ALL_TABLES
       WHERE OWNER = UPPER(P_OWNER)
         AND TABLE_NAME = UPPER(P_TABLE);

      DBMS_OUTPUT.PUT_LINE('统计信息检查：' || P_OWNER || '.' || P_TABLE ||
                           '，NUM_ROWS=' || NVL(TO_CHAR(L_NUM_ROWS), 'NULL') ||
                           '，BLOCKS=' || NVL(TO_CHAR(L_BLOCKS), 'NULL') ||
                           '，LAST_ANALYZED=' || NVL(TO_CHAR(L_LAST_ANALYZED, 'YYYY-MM-DD HH24:MI:SS'), 'NULL'));

      IF UPPER('&&P_EXECUTE_STATS') = 'Y' THEN
         DBMS_OUTPUT.PUT_LINE('开始收集统计信息：' || P_OWNER || '.' || P_TABLE);
         DBMS_STATS.GATHER_TABLE_STATS(OWNNAME          => UPPER(P_OWNER),
                                       TABNAME          => UPPER(P_TABLE),
                                       ESTIMATE_PERCENT => DBMS_STATS.AUTO_SAMPLE_SIZE,
                                       METHOD_OPT       => 'FOR ALL COLUMNS SIZE AUTO',
                                       CASCADE          => TRUE,
                                       NO_INVALIDATE    => DBMS_STATS.AUTO_INVALIDATE);
         DBMS_OUTPUT.PUT_LINE('完成收集统计信息：' || P_OWNER || '.' || P_TABLE);
      ELSE
         DBMS_OUTPUT.PUT_LINE('预览模式，未收集统计信息：' || P_OWNER || '.' || P_TABLE);
      END IF;
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         DBMS_OUTPUT.PUT_LINE('表不存在，跳过：' || P_OWNER || '.' || P_TABLE);
      WHEN OTHERS THEN
         DBMS_OUTPUT.PUT_LINE('统计信息处理异常：' || P_OWNER || '.' || P_TABLE ||
                              '，错误=' || SQLCODE || SQLERRM);
         RAISE;
   END;
BEGIN
   GATHER_TABLE_STATS_IF_NEEDED('EMSTOERP', 'CUX_REIMB_INVOICE_H');
   GATHER_TABLE_STATS_IF_NEEDED('EMSTOERP', 'CUX_CHECKS_REQUEST_H');
   GATHER_TABLE_STATS_IF_NEEDED('EMSTOERP', 'CUX_ERP_PREPAY_NUM_APPLY');
   GATHER_TABLE_STATS_IF_NEEDED('EMSTOERP', 'CUX_PAYMENT_SCHEDULES');
END;
/

PROMPT ============================================================
PROMPT 当前 HEC 中间表统计信息
PROMPT ============================================================
SELECT OWNER,
       TABLE_NAME,
       NUM_ROWS,
       BLOCKS,
       LAST_ANALYZED
  FROM ALL_TABLES
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME IN ('CUX_REIMB_INVOICE_H',
                      'CUX_CHECKS_REQUEST_H',
                      'CUX_ERP_PREPAY_NUM_APPLY',
                      'CUX_PAYMENT_SCHEDULES')
 ORDER BY TABLE_NAME;

EXIT;
