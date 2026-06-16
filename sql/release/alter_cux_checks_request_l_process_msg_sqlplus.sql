-- =============================================================================
-- Program Name : alter_cux_checks_request_l_process_msg_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-06-16
-- Description  : CUX_CHECKS_REQUEST_L 增加预付款发票行级处理信息字段。
--                PROCESS_MSG 记录生成预付款发票过程中的行级错误或处理说明。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT STEP 1. 增加 CUX_CHECKS_REQUEST_L.PROCESS_MSG
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_CHECKS_REQUEST_L'
      AND COLUMN_NAME = 'PROCESS_MSG';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_L ADD PROCESS_MSG VARCHAR2(4000)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_CHECKS_REQUEST_L.PROCESS_MSG');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_CHECKS_REQUEST_L.PROCESS_MSG 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_CHECKS_REQUEST_L.PROCESS_MSG IS '预付款发票行处理信息，记录生成预付款发票过程中的行级错误或处理说明';

PROMPT =============================================================================
PROMPT STEP 2. 验证字段状态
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
   AND TABLE_NAME = 'CUX_CHECKS_REQUEST_L'
   AND COLUMN_NAME IN ('PROCESS_STATUS', 'PROCESS_MSG')
 ORDER BY COLUMN_ID;

COMMIT;
EXIT;
