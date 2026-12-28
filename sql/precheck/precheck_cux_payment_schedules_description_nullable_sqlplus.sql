SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 200;
SET PAGESIZE 1000;

PROMPT ============================================================
PROMPT Precheck DESCRIPTION nullable change
PROMPT ============================================================

-- 1. 确认目标列当前仍为 NOT NULL，且长度保持 240。
SELECT C.OWNER,
       C.TABLE_NAME,
       C.COLUMN_NAME,
       C.DATA_TYPE,
       C.DATA_LENGTH,
       C.NULLABLE
  FROM ALL_TAB_COLUMNS C
 WHERE C.OWNER = 'EMSTOERP'
   AND C.TABLE_NAME = 'CUX_PAYMENT_SCHEDULES'
   AND C.COLUMN_NAME = 'DESCRIPTION';

-- 2. 确认当前接收包仍包含 DESCRIPTION 必填校验，作为变更前基线。
SELECT S.NAME,
       S.TYPE,
       S.LINE,
       S.TEXT
  FROM ALL_SOURCE S
 WHERE S.OWNER = 'APPS'
   AND S.NAME = 'CUX_DOC_HEC_PCK'
   AND S.TYPE = 'PACKAGE BODY'
   AND S.TEXT LIKE '%P_SCHEDULE_REC.DESCRIPTION%';

EXIT;
