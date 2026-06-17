-- =============================================================================
-- Program Name : alter_cux_reimb_invoice_l_match_quantity_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-06-15
-- Description  : CUX_REIMB_INVOICE_L 增加 PO 匹配数量字段 MATCH_QUANTITY。
--                该脚本只补充字段和字段注释，不改变现有业务逻辑。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT STEP 1. 增加 CUX_REIMB_INVOICE_L.MATCH_QUANTITY
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
      AND COLUMN_NAME = 'MATCH_QUANTITY';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_L ADD MATCH_QUANTITY NUMBER';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_L.MATCH_QUANTITY');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_L.MATCH_QUANTITY 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_L.MATCH_QUANTITY IS 'PO匹配数量';

PROMPT =============================================================================
PROMPT STEP 2. 验证字段状态
PROMPT =============================================================================

SELECT OWNER,
       TABLE_NAME,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
   AND COLUMN_NAME = 'MATCH_QUANTITY'
 ORDER BY COLUMN_ID;

COMMIT;

EXIT;
