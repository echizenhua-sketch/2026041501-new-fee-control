SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 200;
SET PAGESIZE 1000;

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT Make EMSTOERP.CUX_PAYMENT_SCHEDULES.DESCRIPTION nullable
PROMPT ============================================================

DECLARE
   L_NULLABLE ALL_TAB_COLUMNS.NULLABLE%TYPE;
BEGIN
   -- 1. 先确认目标列存在，避免对错误对象执行 DDL。
   SELECT C.NULLABLE
     INTO L_NULLABLE
     FROM ALL_TAB_COLUMNS C
    WHERE C.OWNER = 'EMSTOERP'
      AND C.TABLE_NAME = 'CUX_PAYMENT_SCHEDULES'
      AND C.COLUMN_NAME = 'DESCRIPTION';

   -- 1.1 DESCRIPTION 改为可空，允许接口传入 null、缺字段或空串。
   --     Oracle 将空串视为 NULL，仅去掉包校验而不改表约束仍会插入失败。
   IF L_NULLABLE = 'N' THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_PAYMENT_SCHEDULES MODIFY DESCRIPTION NULL';
      DBMS_OUTPUT.PUT_LINE('DESCRIPTION nullable applied.');
   ELSE
      DBMS_OUTPUT.PUT_LINE('DESCRIPTION already nullable.');
   END IF;
END;
/

PROMPT ============================================================
PROMPT Postcheck DESCRIPTION nullable
PROMPT ============================================================

SELECT C.OWNER,
       C.TABLE_NAME,
       C.COLUMN_NAME,
       C.NULLABLE,
       C.DATA_LENGTH
  FROM ALL_TAB_COLUMNS C
 WHERE C.OWNER = 'EMSTOERP'
   AND C.TABLE_NAME = 'CUX_PAYMENT_SCHEDULES'
   AND C.COLUMN_NAME = 'DESCRIPTION';

EXIT;
