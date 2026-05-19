-- =============================================================================
-- Program Name : alter_cux_erp_prepay_num_apply_source_id_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-05-01
-- Description  : CUX_ERP_PREPAY_NUM_APPLY 增加 SOURCE_ID，
--                不处理历史数据、不回填、不设置 NOT NULL。
--                新接收数据由 CUX_DOC_HEC_PCK 做必填校验，
--                并通过唯一索引约束 SOURCE_ID，防止重复接收。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. 增加 CUX_ERP_PREPAY_NUM_APPLY.SOURCE_ID
PROMPT =============================================================================

DECLARE
   l_col_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_col_count
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_ERP_PREPAY_NUM_APPLY'
      AND column_name = 'SOURCE_ID';

   IF l_col_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_erp_prepay_num_apply ADD source_id VARCHAR2(50)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.SOURCE_ID');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.SOURCE_ID 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN emstoerp.cux_erp_prepay_num_apply.source_id IS '来源系统核销记录ID，新接口必填，历史数据不回填';

PROMPT =============================================================================
PROMPT Step 2. 创建唯一索引
PROMPT =============================================================================

DECLARE
   l_index_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_index_count
     FROM all_indexes
    WHERE owner = 'EMSTOERP'
      AND index_name = 'CUX_ERP_PREPAY_NUM_APPLY_U2';

   IF l_index_count > 0 THEN
      EXECUTE IMMEDIATE 'DROP INDEX emstoerp.cux_erp_prepay_num_apply_u2';
      DBMS_OUTPUT.PUT_LINE('已删除旧索引 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_U2');
   END IF;
END;
/

DECLARE
   l_dup_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_dup_count
     FROM (SELECT source_id,
                  COUNT(*) AS cnt
             FROM emstoerp.cux_erp_prepay_num_apply
            WHERE source_id IS NOT NULL
            GROUP BY source_id
           HAVING COUNT(*) > 1);

   IF l_dup_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'CUX_ERP_PREPAY_NUM_APPLY 非空 SOURCE_ID 存在重复，不能创建唯一索引，重复组数=' ||
                              l_dup_count);
   END IF;
END;
/

CREATE UNIQUE INDEX emstoerp.cux_erp_prepay_num_apply_u2
    ON emstoerp.cux_erp_prepay_num_apply (source_id);

PROMPT =============================================================================
PROMPT Step 3. 验证字段和索引状态
PROMPT =============================================================================

SELECT table_name,
       column_name,
       data_type,
       data_length,
       nullable
  FROM all_tab_columns
 WHERE owner = 'EMSTOERP'
   AND table_name = 'CUX_ERP_PREPAY_NUM_APPLY'
   AND column_name = 'SOURCE_ID';

SELECT owner,
       index_name,
       uniqueness,
       status,
       table_name
  FROM all_indexes
 WHERE owner = 'EMSTOERP'
   AND index_name = 'CUX_ERP_PREPAY_NUM_APPLY_U2';

COMMIT;

EXIT;
