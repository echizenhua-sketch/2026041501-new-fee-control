-- =============================================================================
-- Program Name : alter_cux_checks_request_lock_fields_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-05-06
-- Description  : CUX_CHECKS_REQUEST_H 增加锁定处理字段。
--                OBJECT_VERSION_NUMBER 用于标识预付款发票处理锁定状态：
--                1/NULL 表示未锁定，2 表示已被请求锁定处理中。
--                REQUEST_ID 用于记录锁定该单据的并发请求 ID。
--                该脚本只补充字段和字段注释，不改变现有业务状态 NEW/COMPLETE/ERROR。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT STEP 1. 增加 CUX_CHECKS_REQUEST_H.OBJECT_VERSION_NUMBER
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
      AND COLUMN_NAME = 'OBJECT_VERSION_NUMBER';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H ADD OBJECT_VERSION_NUMBER NUMBER DEFAULT 1';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_CHECKS_REQUEST_H.OBJECT_VERSION_NUMBER');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_CHECKS_REQUEST_H.OBJECT_VERSION_NUMBER 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_CHECKS_REQUEST_H.OBJECT_VERSION_NUMBER IS '预付款发票锁定处理版本号：1/NULL=未锁定，2=已锁定处理中';

PROMPT =============================================================================
PROMPT STEP 2. 初始化 CUX_CHECKS_REQUEST_H.OBJECT_VERSION_NUMBER
PROMPT =============================================================================

UPDATE EMSTOERP.CUX_CHECKS_REQUEST_H H
   SET H.OBJECT_VERSION_NUMBER = 1
 WHERE H.OBJECT_VERSION_NUMBER IS NULL;

ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H MODIFY OBJECT_VERSION_NUMBER DEFAULT 1;

PROMPT =============================================================================
PROMPT STEP 3. 增加 CUX_CHECKS_REQUEST_H.REQUEST_ID
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
      AND COLUMN_NAME = 'REQUEST_ID';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H ADD REQUEST_ID NUMBER';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_CHECKS_REQUEST_H.REQUEST_ID');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_CHECKS_REQUEST_H.REQUEST_ID 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_CHECKS_REQUEST_H.REQUEST_ID IS '预付款发票锁定处理请求ID，记录当前处理该单据的并发请求';

PROMPT =============================================================================
PROMPT STEP 4. 验证字段状态
PROMPT =============================================================================

SELECT OWNER,
       TABLE_NAME,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       DATA_DEFAULT,
       NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
   AND COLUMN_NAME IN ('OBJECT_VERSION_NUMBER', 'REQUEST_ID')
 ORDER BY COLUMN_NAME;

COMMIT;

EXIT;
