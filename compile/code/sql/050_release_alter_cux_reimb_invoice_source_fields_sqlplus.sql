-- =============================================================================
-- Program Name : alter_cux_reimb_invoice_source_fields_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-04-30
-- Description  : CUX_REIMB_INVOICE_H 增加 SOURCE_ID，
--                CUX_REIMB_INVOICE_L 增加 SOURCE_LINE_ID，
--                历史头数据使用 INVOICE_INTERFACE_ID 回填 SOURCE_ID，
--                历史行数据使用 INVOICE_INTERFACE_ID || '-' || INVOICE_LINE_ID
--                回填 SOURCE_LINE_ID，随后设置 NOT NULL 并创建唯一索引。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. 增加 CUX_REIMB_INVOICE_H.SOURCE_ID
PROMPT =============================================================================

DECLARE
   l_col_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_col_count
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_REIMB_INVOICE_H'
      AND column_name = 'SOURCE_ID';

   IF l_col_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_reimb_invoice_h ADD source_id VARCHAR2(50)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_H.SOURCE_ID');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_H.SOURCE_ID 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN emstoerp.cux_reimb_invoice_h.source_id IS 'HEC来源头ID，历史数据按INVOICE_INTERFACE_ID回填';

PROMPT =============================================================================
PROMPT Step 2. 增加 CUX_REIMB_INVOICE_L.SOURCE_LINE_ID
PROMPT =============================================================================

DECLARE
   l_col_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_col_count
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_REIMB_INVOICE_L'
      AND column_name = 'SOURCE_LINE_ID';

   IF l_col_count = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_reimb_invoice_l ADD source_line_id VARCHAR2(50)';
      DBMS_OUTPUT.PUT_LINE('已增加字段 EMSTOERP.CUX_REIMB_INVOICE_L.SOURCE_LINE_ID');
   ELSE
      DBMS_OUTPUT.PUT_LINE('字段 EMSTOERP.CUX_REIMB_INVOICE_L.SOURCE_LINE_ID 已存在，跳过 ADD');
   END IF;
END;
/

COMMENT ON COLUMN emstoerp.cux_reimb_invoice_l.source_line_id IS 'HEC来源行ID，历史数据按INVOICE_INTERFACE_ID-INVOICE_LINE_ID回填';

PROMPT =============================================================================
PROMPT Step 3. 历史数据回填
PROMPT =============================================================================

UPDATE emstoerp.cux_reimb_invoice_h
   SET source_id = TO_CHAR(invoice_interface_id)
 WHERE source_id IS NULL;

PROMPT 已回填 CUX_REIMB_INVOICE_H.SOURCE_ID：
SELECT COUNT(*) AS h_null_source_id_count
  FROM emstoerp.cux_reimb_invoice_h
 WHERE source_id IS NULL;

UPDATE emstoerp.cux_reimb_invoice_l
   SET source_line_id = TO_CHAR(invoice_interface_id) || '-' || TO_CHAR(invoice_line_id)
 WHERE source_line_id IS NULL
    OR source_line_id = TO_CHAR(invoice_line_id);

PROMPT 已回填 CUX_REIMB_INVOICE_L.SOURCE_LINE_ID：
SELECT COUNT(*) AS l_null_source_line_id_count
  FROM emstoerp.cux_reimb_invoice_l
 WHERE source_line_id IS NULL;

DECLARE
   l_h_null_count NUMBER;
   l_l_null_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_h_null_count
     FROM emstoerp.cux_reimb_invoice_h
    WHERE source_id IS NULL;

   SELECT COUNT(*)
     INTO l_l_null_count
     FROM emstoerp.cux_reimb_invoice_l
    WHERE source_line_id IS NULL;

   IF l_h_null_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
                              'CUX_REIMB_INVOICE_H.SOURCE_ID 仍存在空值，数量=' ||
                              l_h_null_count);
   END IF;

   IF l_l_null_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              'CUX_REIMB_INVOICE_L.SOURCE_LINE_ID 仍存在空值，数量=' ||
                              l_l_null_count);
   END IF;
END;
/

PROMPT =============================================================================
PROMPT Step 4. 设置 NOT NULL
PROMPT =============================================================================

DECLARE
   l_nullable VARCHAR2(1);
BEGIN
   SELECT nullable
     INTO l_nullable
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_REIMB_INVOICE_H'
      AND column_name = 'SOURCE_ID';

   IF l_nullable = 'Y' THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_reimb_invoice_h MODIFY source_id NOT NULL';
      DBMS_OUTPUT.PUT_LINE('已设置 EMSTOERP.CUX_REIMB_INVOICE_H.SOURCE_ID 为 NOT NULL');
   ELSE
      DBMS_OUTPUT.PUT_LINE('EMSTOERP.CUX_REIMB_INVOICE_H.SOURCE_ID 已是 NOT NULL，跳过 MODIFY');
   END IF;
END;
/

DECLARE
   l_nullable VARCHAR2(1);
BEGIN
   SELECT nullable
     INTO l_nullable
     FROM all_tab_columns
    WHERE owner = 'EMSTOERP'
      AND table_name = 'CUX_REIMB_INVOICE_L'
      AND column_name = 'SOURCE_LINE_ID';

   IF l_nullable = 'Y' THEN
      EXECUTE IMMEDIATE 'ALTER TABLE emstoerp.cux_reimb_invoice_l MODIFY source_line_id NOT NULL';
      DBMS_OUTPUT.PUT_LINE('已设置 EMSTOERP.CUX_REIMB_INVOICE_L.SOURCE_LINE_ID 为 NOT NULL');
   ELSE
      DBMS_OUTPUT.PUT_LINE('EMSTOERP.CUX_REIMB_INVOICE_L.SOURCE_LINE_ID 已是 NOT NULL，跳过 MODIFY');
   END IF;
END;
/

PROMPT =============================================================================
PROMPT Step 5. 创建唯一索引
PROMPT =============================================================================

DECLARE
   l_index_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_index_count
     FROM all_indexes
    WHERE owner = 'EMSTOERP'
      AND index_name = 'CUX_REIMB_INVOICE_H_U1';

   IF l_index_count > 0 THEN
      EXECUTE IMMEDIATE 'DROP INDEX emstoerp.cux_reimb_invoice_h_u1';
      DBMS_OUTPUT.PUT_LINE('已删除旧索引 EMSTOERP.CUX_REIMB_INVOICE_H_U1');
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
             FROM emstoerp.cux_reimb_invoice_h
            GROUP BY source, source_id
           HAVING COUNT(*) > 1);

   IF l_dup_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20003,
                              'CUX_REIMB_INVOICE_H SOURCE+SOURCE_ID 存在重复，不能创建唯一索引，重复组数=' ||
                              l_dup_count);
   END IF;
END;
/

CREATE UNIQUE INDEX emstoerp.cux_reimb_invoice_h_u1
    ON emstoerp.cux_reimb_invoice_h (source, source_id);

DECLARE
   l_index_count NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_index_count
     FROM all_indexes
    WHERE owner = 'EMSTOERP'
      AND index_name = 'CUX_REIMB_INVOICE_L_U1';

   IF l_index_count > 0 THEN
      EXECUTE IMMEDIATE 'DROP INDEX emstoerp.cux_reimb_invoice_l_u1';
      DBMS_OUTPUT.PUT_LINE('已删除旧索引 EMSTOERP.CUX_REIMB_INVOICE_L_U1');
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
             FROM emstoerp.cux_reimb_invoice_l
            GROUP BY source_line_id
           HAVING COUNT(*) > 1);

   IF l_dup_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20004,
                              'CUX_REIMB_INVOICE_L SOURCE_LINE_ID 存在重复，不能创建唯一索引，重复组数=' ||
                              l_dup_count);
   END IF;
END;
/

CREATE UNIQUE INDEX emstoerp.cux_reimb_invoice_l_u1
    ON emstoerp.cux_reimb_invoice_l (source_line_id);

PROMPT =============================================================================
PROMPT Step 6. 验证字段和索引状态
PROMPT =============================================================================

SELECT table_name,
       column_name,
       data_type,
       data_length,
       nullable
  FROM all_tab_columns
 WHERE owner = 'EMSTOERP'
   AND table_name IN ('CUX_REIMB_INVOICE_H', 'CUX_REIMB_INVOICE_L')
   AND column_name IN ('SOURCE_ID', 'SOURCE_LINE_ID')
 ORDER BY table_name, column_name;

SELECT owner,
       index_name,
       uniqueness,
       status,
       table_name
  FROM all_indexes
 WHERE owner = 'EMSTOERP'
   AND index_name IN ('CUX_REIMB_INVOICE_H_U1', 'CUX_REIMB_INVOICE_L_U1')
 ORDER BY index_name;

COMMIT;

EXIT;
