-- =============================================================================
-- Program Name : alter_cux_checks_request_source_fields_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-05-01
-- Description  : CUX_CHECKS_REQUEST_H 增加 SOURCE、SOURCE_ID，
--                CUX_CHECKS_REQUEST_L 增加 SOURCE_LINE_ID，
--                不处理历史数据、不回填、不设置 NOT NULL。
--                新接收数据由 CUX_DOC_HEC_PCK 做必填校验，
--                并通过唯一索引约束 SOURCE + SOURCE_ID、SOURCE_LINE_ID。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. 增加 CUX_CHECKS_REQUEST_H.SOURCE
PROMPT =============================================================================

DECLARE
   l_col_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_col_count
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_CHECKS_REQUEST_H'
      AND column_name = 'SOURCE';

   IF l_col_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_checks_request_h ADD source VARCHAR2(30)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_CHECKS_REQUEST_H.SOURCE');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_CHECKS_REQUEST_H.SOURCE 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN emstoerp.cux_checks_request_h.source IS '来源系统编码';

PROMPT =============================================================================
PROMPT Step 2. 增加 CUX_CHECKS_REQUEST_H.SOURCE_ID
PROMPT =============================================================================

DECLARE
   l_col_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_col_count
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_CHECKS_REQUEST_H'
      AND column_name = 'SOURCE_ID';

   IF l_col_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_checks_request_h ADD source_id VARCHAR2(50)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_CHECKS_REQUEST_H.SOURCE_ID');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_CHECKS_REQUEST_H.SOURCE_ID 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN emstoerp.cux_checks_request_h.source_id IS 'HEC来源头ID，新接口必填，历史数据不回填';

PROMPT =============================================================================
PROMPT Step 3. 增加 CUX_CHECKS_REQUEST_L.SOURCE_LINE_ID
PROMPT =============================================================================

DECLARE
   l_col_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_col_count
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_CHECKS_REQUEST_L'
      AND column_name = 'SOURCE_LINE_ID';

   IF l_col_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_checks_request_l ADD source_line_id VARCHAR2(50)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_CHECKS_REQUEST_L.SOURCE_LINE_ID');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_CHECKS_REQUEST_L.SOURCE_LINE_ID 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN emstoerp.cux_checks_request_l.source_line_id IS 'HEC来源行ID，新接口必填，历史数据不回填';

PROMPT =============================================================================
PROMPT Step 4. 创建唯一索引
PROMPT =============================================================================

DECLARE
   l_index_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_index_count
     FROM all_indexes
    WHERE owner = 'EMSTOERP'
      AND index_name = 'CUX_CHECKS_REQUEST_H_U1';

   IF l_index_count > 0 THEN
      EXECUTE IMMEDIATE 'DROP INDEX emstoerp.cux_checks_request_h_u1';
      DBMS_OUTPUT.PUT_LINE('已删除旧索引 EMSTOERP.CUX_CHECKS_REQUEST_H_U1');
   END IF;
END;
/

DECLARE
   l_dup_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_dup_count
     FROM (SELECT source,
                  source_id,
                  COUNT(*) AS cnt
             FROM emstoerp.cux_checks_request_h
            WHERE source IS NOT NULL
              AND source_id IS NOT NULL
            GROUP BY source, source_id
           HAVING COUNT(*) > 1);

   IF l_dup_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'CUX_CHECKS_REQUEST_H 非空 SOURCE+SOURCE_ID 存在重复，不能创建唯一索引，重复组数=' ||
                              l_dup_count);
   END IF;
END;
/

CREATE UNIQUE INDEX emstoerp.cux_checks_request_h_u1
    ON emstoerp.cux_checks_request_h (source, source_id);

DECLARE
   l_index_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_index_count
     FROM all_indexes
    WHERE owner = 'EMSTOERP'
      AND index_name = 'CUX_CHECKS_REQUEST_L_U1';

   IF l_index_count > 0 THEN
      EXECUTE IMMEDIATE 'DROP INDEX emstoerp.cux_checks_request_l_u1';
      DBMS_OUTPUT.PUT_LINE('已删除旧索引 EMSTOERP.CUX_CHECKS_REQUEST_L_U1');
   END IF;
END;
/

DECLARE
   l_dup_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_dup_count
     FROM (SELECT source_line_id,
                  COUNT(*) AS cnt
             FROM emstoerp.cux_checks_request_l
            WHERE source_line_id IS NOT NULL
            GROUP BY source_line_id
           HAVING COUNT(*) > 1);

   IF l_dup_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              'CUX_CHECKS_REQUEST_L 非空 SOURCE_LINE_ID 存在重复，不能创建唯一索引，重复组数=' ||
                              l_dup_count);
   END IF;
END;
/

CREATE UNIQUE INDEX emstoerp.cux_checks_request_l_u1
    ON emstoerp.cux_checks_request_l (source_line_id);

PROMPT =============================================================================
PROMPT Step 5. 验证字段和索引状态
PROMPT =============================================================================

SELECT table_name,
       column_name,
       data_type,
       data_length,
       nullable
  FROM all_tab_columns
 WHERE owner = 'EMSTOERP'
   AND table_name IN ('CUX_CHECKS_REQUEST_H', 'CUX_CHECKS_REQUEST_L')
   AND column_name IN ('SOURCE', 'SOURCE_ID', 'SOURCE_LINE_ID')
 ORDER BY table_name, column_name;

SELECT owner,
       index_name,
       uniqueness,
       status,
       table_name
  FROM all_indexes
 WHERE owner = 'EMSTOERP'
   AND index_name IN ('CUX_CHECKS_REQUEST_H_U1', 'CUX_CHECKS_REQUEST_L_U1')
 ORDER BY index_name;

COMMIT;

EXIT;
