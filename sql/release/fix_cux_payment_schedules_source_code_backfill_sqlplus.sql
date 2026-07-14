SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 200;
SET PAGESIZE 1000;

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT Fix UAT SOURCE_CODE backfill for EMSTOERP.CUX_PAYMENT_SCHEDULES
PROMPT ============================================================

SELECT SYS_CONTEXT('USERENV', 'DB_NAME') DB_NAME,
       SYS_CONTEXT('USERENV', 'SERVICE_NAME') SERVICE_NAME,
       USER CURRENT_USER
  FROM DUAL;

DECLARE
   L_CNT NUMBER;
BEGIN
   -- 1. 确认字段已存在，避免在未发布表结构的环境误执行数据修复。
   SELECT COUNT(1)
     INTO L_CNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_PAYMENT_SCHEDULES'
      AND COLUMN_NAME = 'SOURCE_CODE';

   IF L_CNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'EMSTOERP.CUX_PAYMENT_SCHEDULES.SOURCE_CODE does not exist.');
   END IF;
END;
/

PROMPT ============================================================
PROMPT Before fix
PROMPT ============================================================

SELECT SOURCE_CODE,
       CASE WHEN SOURCE_ID IS NULL THEN 'SOURCE_ID_NULL' ELSE 'SOURCE_ID_NOT_NULL' END SOURCE_ID_FLAG,
       COUNT(1) ROW_COUNT
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES
 GROUP BY SOURCE_CODE,
          CASE WHEN SOURCE_ID IS NULL THEN 'SOURCE_ID_NULL' ELSE 'SOURCE_ID_NOT_NULL' END
 ORDER BY SOURCE_CODE, SOURCE_ID_FLAG;

PROMPT ============================================================
PROMPT Reset rows that do not belong to N_HEC
PROMPT ============================================================

DECLARE
   L_ROW_COUNT NUMBER;
BEGIN
   -- 2. SOURCE_ID 为空的付款计划不属于新费控 N_HEC 来源，恢复为空。
   UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES T
      SET T.SOURCE_CODE = NULL
    WHERE T.SOURCE_CODE = 'N_HEC'
      AND T.SOURCE_ID IS NULL;

   L_ROW_COUNT := SQL%ROWCOUNT;
   DBMS_OUTPUT.PUT_LINE('RESET_ROWS=' || L_ROW_COUNT);
END;
/

PROMPT ============================================================
PROMPT Backfill only N_HEC source rows
PROMPT ============================================================

DECLARE
   L_ROW_COUNT NUMBER;
BEGIN
   -- 3. 只有 SOURCE_ID 不为空的付款计划才按 N_HEC 来源补值。
   UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES T
      SET T.SOURCE_CODE = 'N_HEC'
    WHERE T.SOURCE_CODE IS NULL
      AND T.SOURCE_ID IS NOT NULL;

   L_ROW_COUNT := SQL%ROWCOUNT;
   DBMS_OUTPUT.PUT_LINE('BACKFILL_ROWS=' || L_ROW_COUNT);
END;
/

PROMPT ============================================================
PROMPT After fix
PROMPT ============================================================

SELECT SOURCE_CODE,
       CASE WHEN SOURCE_ID IS NULL THEN 'SOURCE_ID_NULL' ELSE 'SOURCE_ID_NOT_NULL' END SOURCE_ID_FLAG,
       COUNT(1) ROW_COUNT
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES
 GROUP BY SOURCE_CODE,
          CASE WHEN SOURCE_ID IS NULL THEN 'SOURCE_ID_NULL' ELSE 'SOURCE_ID_NOT_NULL' END
 ORDER BY SOURCE_CODE, SOURCE_ID_FLAG;

COMMIT;

EXIT;
