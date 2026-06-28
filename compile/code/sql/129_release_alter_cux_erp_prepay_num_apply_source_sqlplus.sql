-- =============================================================================
-- Program Name : alter_cux_erp_prepay_num_apply_source_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-06-27
-- Description  : CUX_ERP_PREPAY_NUM_APPLY 增加 SOURCE 字段，
--                不处理历史数据、不回填、不设置 NOT NULL。
--                新接收数据由 CUX_DOC_HEC_PCK 默认写入 N_HEC，
--                处理程序按 SOURCE=N_HEC 限定核销范围。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. 增加 CUX_ERP_PREPAY_NUM_APPLY.SOURCE
PROMPT =============================================================================

DECLARE
   L_COL_COUNT NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO L_COL_COUNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_ERP_PREPAY_NUM_APPLY'
      AND COLUMN_NAME = 'SOURCE';

   IF L_COL_COUNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY ADD (SOURCE VARCHAR2(30))';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.SOURCE');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.SOURCE 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.SOURCE IS '来源系统编码，新接口默认N_HEC，历史数据不回填';

PROMPT =============================================================================
PROMPT Step 2. 验证字段状态
PROMPT =============================================================================

SELECT TABLE_NAME,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME = 'CUX_ERP_PREPAY_NUM_APPLY'
   AND COLUMN_NAME = 'SOURCE';

EXIT;
