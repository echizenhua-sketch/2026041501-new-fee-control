-- =============================================================================
-- Program Name : alter_cux_reimb_invoice_l_process_fields_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-06-16
-- Description  : CUX_REIMB_INVOICE_L 增加行级处理状态和处理信息字段。
--                PROCESS_STATUS 记录发票行处理状态，PROCESS_MSG 记录行级错误或处理说明。
--                该脚本只补充字段和字段注释，不改变现有头表处理状态口径。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT STEP 1. 增加 CUX_REIMB_INVOICE_L.PROCESS_STATUS
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
      AND COLUMN_NAME = 'PROCESS_STATUS';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_L ADD PROCESS_STATUS VARCHAR2(30) DEFAULT ''NEW''';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_L.PROCESS_STATUS');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_L.PROCESS_STATUS 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_L.PROCESS_STATUS IS '行处理状态：NEW/待处理，COMPLETE/已生成AP接口行，ERROR/处理失败';

PROMPT =============================================================================
PROMPT STEP 2. 初始化 CUX_REIMB_INVOICE_L.PROCESS_STATUS
PROMPT =============================================================================

UPDATE EMSTOERP.CUX_REIMB_INVOICE_L L
   SET L.PROCESS_STATUS = 'NEW'
 WHERE L.PROCESS_STATUS IS NULL;

ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_L MODIFY PROCESS_STATUS DEFAULT 'NEW';

PROMPT =============================================================================
PROMPT STEP 3. 增加 CUX_REIMB_INVOICE_L.PROCESS_MSG
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
      AND COLUMN_NAME = 'PROCESS_MSG';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_L ADD PROCESS_MSG VARCHAR2(4000)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_L.PROCESS_MSG');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_L.PROCESS_MSG 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_L.PROCESS_MSG IS '行处理信息，记录生成应付发票过程中的行级错误或处理说明';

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
   AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
   AND COLUMN_NAME IN ('PROCESS_STATUS', 'PROCESS_MSG')
 ORDER BY COLUMN_ID;

COMMIT;

EXIT;
