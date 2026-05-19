-- =============================================================================
-- Program Name : alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-05-12
-- Description  : CUX_REIMB_INVOICE_H 增加接收起止日期字段；
--                CUX_REIMB_INVOICE_L 增加采购订单号和物料编码字段。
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
PROMPT STEP 1. 增加 CUX_REIMB_INVOICE_H.RECEIVE_START_DATE
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_H'
      AND COLUMN_NAME = 'RECEIVE_START_DATE';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_H ADD RECEIVE_START_DATE DATE';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_H.RECEIVE_START_DATE');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_H.RECEIVE_START_DATE 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_H.RECEIVE_START_DATE IS '接收开始日期';

PROMPT =============================================================================
PROMPT STEP 2. 增加 CUX_REIMB_INVOICE_H.RECEIVE_END_DATE
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_H'
      AND COLUMN_NAME = 'RECEIVE_END_DATE';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_H ADD RECEIVE_END_DATE DATE';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_H.RECEIVE_END_DATE');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_H.RECEIVE_END_DATE 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_H.RECEIVE_END_DATE IS '接收结束日期';

PROMPT =============================================================================
PROMPT STEP 3. 增加 CUX_REIMB_INVOICE_L.PO_NUMBER
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
      AND COLUMN_NAME = 'PO_NUMBER';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_L ADD PO_NUMBER VARCHAR2(250)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_L.PO_NUMBER');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_L.PO_NUMBER 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_L.PO_NUMBER IS '采购订单号';

PROMPT =============================================================================
PROMPT STEP 4. 增加 CUX_REIMB_INVOICE_L.ITEM_CODE
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_REIMB_INVOICE_L'
      AND COLUMN_NAME = 'ITEM_CODE';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_L ADD ITEM_CODE VARCHAR2(250)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_L.ITEM_CODE');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_L.ITEM_CODE 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_REIMB_INVOICE_L.ITEM_CODE IS '物料编码';

PROMPT =============================================================================
PROMPT STEP 5. 验证字段状态
PROMPT =============================================================================

SELECT OWNER,
       TABLE_NAME,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND ((TABLE_NAME = 'CUX_REIMB_INVOICE_H'
         AND COLUMN_NAME IN ('RECEIVE_START_DATE', 'RECEIVE_END_DATE'))
        OR (TABLE_NAME = 'CUX_REIMB_INVOICE_L'
            AND COLUMN_NAME IN ('PO_NUMBER', 'ITEM_CODE')))
 ORDER BY TABLE_NAME, COLUMN_ID;

COMMIT;

EXIT;
