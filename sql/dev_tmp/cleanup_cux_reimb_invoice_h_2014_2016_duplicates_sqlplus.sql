-- =============================================================================
-- Program Name : cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-04-30
-- Description  : 清理 EMSTOERP.CUX_REIMB_INVOICE_H 中 2014/2016 年历史重复数据。
--
-- 重复判断口径：
--   INVOICE_NUM + INVOICE_TYPE_LOOKUP_CODE + ORG_ID + TO_CHAR(GL_DATE,'YYYY-MM')
--
-- 保留规则：
--   每个重复组合保留 INVOICE_INTERFACE_ID 最小的一条头记录；
--   删除同组合内其余头记录；
--   删除头记录前先删除对应 CUX_REIMB_INVOICE_L 行记录。
--
-- 当前只读核查结果：
--   2014 年重复组合数：156，候选删除头记录：203，单组合最大重复数：8
--   2016 年重复组合数：291，候选删除头记录：390，单组合最大重复数：10
--   合计重复组合数：447，候选删除头记录：593
--   候选删除头记录对应行表记录：2677
--
-- 执行要求：
--   1. 建议在非业务高峰期执行。
--   2. 执行前确认备份表 cux_rinvh_dup_bak_20260430 /
--      cux_rinvl_dup_bak_20260430 不存在。
--   3. CREATE TABLE AS SELECT 是 DDL，会隐式提交。
--   4. 删除后先核对 v_deleted_line_rows / v_deleted_header_rows 输出，
--      数量符合预期后脚本会继续复核并提交。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. 执行前核查：按年份统计 2014/2016 历史重复数据
PROMPT =============================================================================

SELECT gl_year,
       COUNT(*)     AS dup_group_count,
       SUM(cnt - 1) AS delete_candidate_rows,
       MAX(cnt)     AS max_dup_count
  FROM (SELECT TO_CHAR(gl_date, 'YYYY') AS gl_year,
               invoice_num,
               invoice_type_lookup_code,
               org_id,
               TO_CHAR(gl_date, 'YYYY-MM') AS gl_month,
               COUNT(*) AS cnt
          FROM emstoerp.cux_reimb_invoice_h
         WHERE TO_CHAR(gl_date, 'YYYY') IN ('2014', '2016')
         GROUP BY TO_CHAR(gl_date, 'YYYY'),
                  invoice_num,
                  invoice_type_lookup_code,
                  org_id,
                  TO_CHAR(gl_date, 'YYYY-MM')
        HAVING COUNT(*) > 1)
 GROUP BY gl_year
 ORDER BY gl_year;

PROMPT =============================================================================
PROMPT Step 2. 执行前核查：查看重复样例
PROMPT =============================================================================

SELECT *
  FROM (SELECT invoice_num,
               invoice_type_lookup_code,
               org_id,
               TO_CHAR(gl_date, 'YYYY-MM') AS gl_month,
               COUNT(*) AS cnt,
               MIN(invoice_interface_id) AS keep_invoice_interface_id,
               LISTAGG(invoice_interface_id, ',')
                 WITHIN GROUP (ORDER BY invoice_interface_id) AS all_invoice_interface_ids
          FROM emstoerp.cux_reimb_invoice_h
         WHERE TO_CHAR(gl_date, 'YYYY') IN ('2014', '2016')
         GROUP BY invoice_num,
                  invoice_type_lookup_code,
                  org_id,
                  TO_CHAR(gl_date, 'YYYY-MM')
        HAVING COUNT(*) > 1
         ORDER BY COUNT(*) DESC, invoice_num)
 WHERE ROWNUM <= 50;

PROMPT =============================================================================
PROMPT Step 3. 备份待删除头记录
PROMPT =============================================================================

CREATE TABLE cux_rinvh_dup_bak_20260430 AS
SELECT x.*
  FROM (SELECT h.*,
               ROWIDTOCHAR(h.ROWID) AS source_rowid,
               TO_CHAR(h.gl_date, 'YYYY-MM') AS dup_gl_month,
               COUNT(*) OVER (
                  PARTITION BY h.invoice_num,
                               h.invoice_type_lookup_code,
                               h.org_id,
                               TO_CHAR(h.gl_date, 'YYYY-MM')
               ) AS dup_count,
               ROW_NUMBER() OVER (
                  PARTITION BY h.invoice_num,
                               h.invoice_type_lookup_code,
                               h.org_id,
                               TO_CHAR(h.gl_date, 'YYYY-MM')
                  ORDER BY h.invoice_interface_id, h.creation_date, h.ROWID
               ) AS dup_rn,
               SYSDATE AS backup_date
          FROM emstoerp.cux_reimb_invoice_h h
         WHERE TO_CHAR(h.gl_date, 'YYYY') IN ('2014', '2016')) x
 WHERE x.dup_count > 1
   AND x.dup_rn > 1;

PROMPT =============================================================================
PROMPT Step 4. 备份待删除头记录对应行记录
PROMPT =============================================================================

CREATE TABLE cux_rinvl_dup_bak_20260430 AS
SELECT l.*,
       ROWIDTOCHAR(l.ROWID) AS source_rowid,
       SYSDATE AS backup_date
  FROM emstoerp.cux_reimb_invoice_l l
 WHERE EXISTS (
       SELECT 1
         FROM cux_rinvh_dup_bak_20260430 b
        WHERE b.invoice_interface_id = l.invoice_interface_id
       );

PROMPT =============================================================================
PROMPT Step 5. 校验备份数量，预期 backup_header_rows=593, backup_line_rows=2677
PROMPT =============================================================================

SELECT COUNT(*) AS backup_header_rows
  FROM cux_rinvh_dup_bak_20260430;

SELECT COUNT(*) AS backup_line_rows
  FROM cux_rinvl_dup_bak_20260430;

DECLARE
   l_header_rows NUMBER;
   l_line_rows   NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_header_rows
     FROM cux_rinvh_dup_bak_20260430;

   SELECT COUNT(*)
     INTO l_line_rows
     FROM cux_rinvl_dup_bak_20260430;

   IF l_header_rows <> 593 THEN
      RAISE_APPLICATION_ERROR(-20001,
                              '备份头记录数量异常，预期 593，实际 ' || l_header_rows);
   END IF;

   IF l_line_rows <> 2677 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              '备份行记录数量异常，预期 2677，实际 ' || l_line_rows);
   END IF;
END;
/

PROMPT =============================================================================
PROMPT Step 6. 删除重复数据：先删行表，再删头表
PROMPT =============================================================================

VARIABLE v_deleted_line_rows NUMBER;
VARIABLE v_deleted_header_rows NUMBER;

BEGIN
   DELETE FROM emstoerp.cux_reimb_invoice_l l
    WHERE EXISTS (
          SELECT 1
            FROM cux_rinvh_dup_bak_20260430 b
           WHERE b.invoice_interface_id = l.invoice_interface_id
          );

   :v_deleted_line_rows := SQL%ROWCOUNT;

   DELETE FROM emstoerp.cux_reimb_invoice_h h
    WHERE h.ROWID IN (
          SELECT CHARTOROWID(b.source_rowid)
            FROM cux_rinvh_dup_bak_20260430 b
          );

   :v_deleted_header_rows := SQL%ROWCOUNT;

   IF :v_deleted_line_rows <> 2677 THEN
      RAISE_APPLICATION_ERROR(-20003,
                              '删除行表数量异常，预期 2677，实际 ' || :v_deleted_line_rows);
   END IF;

   IF :v_deleted_header_rows <> 593 THEN
      RAISE_APPLICATION_ERROR(-20004,
                              '删除头表数量异常，预期 593，实际 ' || :v_deleted_header_rows);
   END IF;
END;
/

PROMPT 删除行表记录数，预期 2677：
PRINT v_deleted_line_rows;

PROMPT 删除头表记录数，预期 593：
PRINT v_deleted_header_rows;

PROMPT =============================================================================
PROMPT Step 7. 删除后复核：2014/2016 年范围内不应再有四字段重复
PROMPT =============================================================================

SELECT COUNT(*) AS dup_group_count,
       NVL(SUM(cnt - 1), 0) AS dup_extra_row_count
  FROM (SELECT invoice_num,
               invoice_type_lookup_code,
               org_id,
               TO_CHAR(gl_date, 'YYYY-MM') AS gl_month,
               COUNT(*) AS cnt
          FROM emstoerp.cux_reimb_invoice_h
         WHERE TO_CHAR(gl_date, 'YYYY') IN ('2014', '2016')
         GROUP BY invoice_num,
                  invoice_type_lookup_code,
                  org_id,
                  TO_CHAR(gl_date, 'YYYY-MM')
        HAVING COUNT(*) > 1);

PROMPT =============================================================================
PROMPT Step 8. 删除后复核：不应存在本次删除范围对应的孤儿行
PROMPT =============================================================================

SELECT COUNT(*) AS orphan_line_rows
  FROM emstoerp.cux_reimb_invoice_l l
 WHERE EXISTS (
       SELECT 1
         FROM cux_rinvl_dup_bak_20260430 bl
        WHERE bl.invoice_interface_id = l.invoice_interface_id
       )
   AND NOT EXISTS (
       SELECT 1
         FROM emstoerp.cux_reimb_invoice_h h
        WHERE h.invoice_interface_id = l.invoice_interface_id
       );

DECLARE
   l_dup_group_count NUMBER;
   l_orphan_rows     NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_dup_group_count
     FROM (SELECT invoice_num,
                  invoice_type_lookup_code,
                  org_id,
                  TO_CHAR(gl_date, 'YYYY-MM') AS gl_month,
                  COUNT(*) AS cnt
             FROM emstoerp.cux_reimb_invoice_h
            WHERE TO_CHAR(gl_date, 'YYYY') IN ('2014', '2016')
            GROUP BY invoice_num,
                     invoice_type_lookup_code,
                     org_id,
                     TO_CHAR(gl_date, 'YYYY-MM')
           HAVING COUNT(*) > 1);

   SELECT COUNT(*)
     INTO l_orphan_rows
     FROM emstoerp.cux_reimb_invoice_l l
    WHERE EXISTS (
          SELECT 1
            FROM cux_rinvl_dup_bak_20260430 bl
           WHERE bl.invoice_interface_id = l.invoice_interface_id
          )
      AND NOT EXISTS (
          SELECT 1
            FROM emstoerp.cux_reimb_invoice_h h
           WHERE h.invoice_interface_id = l.invoice_interface_id
          );

   IF l_dup_group_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20005,
                              '删除后 2014/2016 范围仍存在重复组合，数量=' ||
                              l_dup_group_count);
   END IF;

   IF l_orphan_rows <> 0 THEN
      RAISE_APPLICATION_ERROR(-20006,
                              '删除后存在孤儿行，数量=' || l_orphan_rows);
   END IF;
END;
/

PROMPT =============================================================================
PROMPT Step 9. 提交事务
PROMPT =============================================================================

COMMIT;

PROMPT =============================================================================
PROMPT Step 10. 创建有效数据唯一索引
PROMPT 只约束 INT_STATUS = 'SUCCESS' 的有效记录：
PROMPT INVOICE_NUM + INVOICE_TYPE_LOOKUP_CODE + ORG_ID + TO_CHAR(GL_DATE,'YYYY-MM')
PROMPT =============================================================================

DECLARE
   l_index_count NUMBER;
   l_dup_count   NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO l_dup_count
     FROM (SELECT invoice_num,
                  invoice_type_lookup_code,
                  org_id,
                  TO_CHAR(gl_date, 'YYYY-MM') AS gl_month,
                  COUNT(*) AS cnt
             FROM emstoerp.cux_reimb_invoice_h
            WHERE int_status = 'SUCCESS'
            GROUP BY invoice_num,
                     invoice_type_lookup_code,
                     org_id,
                     TO_CHAR(gl_date, 'YYYY-MM')
           HAVING COUNT(*) > 1);

   IF l_dup_count <> 0 THEN
      RAISE_APPLICATION_ERROR(-20007,
                              'SUCCESS 有效数据仍存在重复组合，不能创建唯一索引，重复组合数=' ||
                              l_dup_count);
   END IF;

   SELECT COUNT(*)
     INTO l_index_count
     FROM all_indexes
    WHERE owner = 'EMSTOERP'
      AND table_owner = 'EMSTOERP'
      AND table_name = 'CUX_REIMB_INVOICE_H'
      AND index_name = 'CUX_REIMB_INVOICE_H_U1';

   IF l_index_count = 0 THEN
      EXECUTE IMMEDIATE q'[
         CREATE UNIQUE INDEX emstoerp.cux_reimb_invoice_h_u1
             ON emstoerp.cux_reimb_invoice_h (
                CASE WHEN int_status = 'SUCCESS' THEN invoice_num END,
                CASE WHEN int_status = 'SUCCESS' THEN invoice_type_lookup_code END,
                CASE WHEN int_status = 'SUCCESS' THEN org_id END,
                CASE WHEN int_status = 'SUCCESS' THEN TO_CHAR(gl_date, 'YYYY-MM') END
             )
      ]';
      DBMS_OUTPUT.PUT_LINE('已创建唯一索引 EMSTOERP.CUX_REIMB_INVOICE_H_U1');
   ELSE
      DBMS_OUTPUT.PUT_LINE('唯一索引 EMSTOERP.CUX_REIMB_INVOICE_H_U1 已存在，跳过创建');
   END IF;
END;
/

PROMPT =============================================================================
PROMPT 回退 SQL 说明
PROMPT 如果已 COMMIT 后发现误删，可使用下方注释中的 INSERT 语句恢复。
PROMPT 为避免误执行，回退 SQL 默认保持注释状态。
PROMPT =============================================================================

-- INSERT INTO emstoerp.cux_reimb_invoice_h
--       (invoice_interface_id,
--        invoice_num,
--        invoice_type_lookup_code,
--        batch_name,
--        org_id,
--        invoice_date,
--        gl_date,
--        vendor_id,
--        vendor_num,
--        vendor_name,
--        vendor_site_id,
--        vendor_site_code,
--        entered_amount,
--        entered_currency_code,
--        description,
--        exchange_rate,
--        exchange_rate_type,
--        exchange_date,
--        terms_id,
--        payment_method_code,
--        charge_flag,
--        load_batch,
--        last_update_date,
--        last_updated_by,
--        last_update_login,
--        creation_date,
--        created_by,
--        attribute1,
--        attribute2,
--        attribute3,
--        attribute4,
--        attribute5,
--        attribute6,
--        attribute7,
--        attribute8,
--        attribute9,
--        attribute10,
--        attribute11,
--        attribute12,
--        attribute13,
--        attribute14,
--        attribute15,
--        proxy_user,
--        interface_id,
--        group_id,
--        ems_invoice_id,
--        ems_invoice_num,
--        int_status,
--        int_mes,
--        int_code,
--        source,
--        opp_name,
--        opp_account_code,
--        erp_bank_party_id,
--        erp_branch_party_id,
--        erp_user_id,
--        opp_account_name,
--        opp_account_bank,
--        opp_province,
--        opp_city,
--        capital_model,
--        attribute_category,
--        attribute18,
--        attribute19,
--        attribute16,
--        attribute17)
-- SELECT invoice_interface_id,
--        invoice_num,
--        invoice_type_lookup_code,
--        batch_name,
--        org_id,
--        invoice_date,
--        gl_date,
--        vendor_id,
--        vendor_num,
--        vendor_name,
--        vendor_site_id,
--        vendor_site_code,
--        entered_amount,
--        entered_currency_code,
--        description,
--        exchange_rate,
--        exchange_rate_type,
--        exchange_date,
--        terms_id,
--        payment_method_code,
--        charge_flag,
--        load_batch,
--        last_update_date,
--        last_updated_by,
--        last_update_login,
--        creation_date,
--        created_by,
--        attribute1,
--        attribute2,
--        attribute3,
--        attribute4,
--        attribute5,
--        attribute6,
--        attribute7,
--        attribute8,
--        attribute9,
--        attribute10,
--        attribute11,
--        attribute12,
--        attribute13,
--        attribute14,
--        attribute15,
--        proxy_user,
--        interface_id,
--        group_id,
--        ems_invoice_id,
--        ems_invoice_num,
--        int_status,
--        int_mes,
--        int_code,
--        source,
--        opp_name,
--        opp_account_code,
--        erp_bank_party_id,
--        erp_branch_party_id,
--        erp_user_id,
--        opp_account_name,
--        opp_account_bank,
--        opp_province,
--        opp_city,
--        capital_model,
--        attribute_category,
--        attribute18,
--        attribute19,
--        attribute16,
--        attribute17
--   FROM cux_rinvh_dup_bak_20260430;
--
-- INSERT INTO emstoerp.cux_reimb_invoice_l
--       (invoice_interface_id,
--        invoice_line_id,
--        line_number,
--        description,
--        entered_amount,
--        last_update_date,
--        last_updated_by,
--        last_update_login,
--        creation_date,
--        created_by,
--        attribute1,
--        attribute2,
--        attribute3,
--        attribute4,
--        attribute5,
--        attribute6,
--        attribute7,
--        attribute8,
--        attribute9,
--        attribute10,
--        attribute11,
--        attribute12,
--        attribute13,
--        attribute14,
--        attribute15,
--        code_combination_id,
--        segment1,
--        segment2,
--        segment3,
--        segment4,
--        segment5,
--        segment6,
--        segment7,
--        segment8,
--        segment9,
--        segment10,
--        segment11,
--        segment12,
--        segment13,
--        segment14,
--        segment15)
-- SELECT invoice_interface_id,
--        invoice_line_id,
--        line_number,
--        description,
--        entered_amount,
--        last_update_date,
--        last_updated_by,
--        last_update_login,
--        creation_date,
--        created_by,
--        attribute1,
--        attribute2,
--        attribute3,
--        attribute4,
--        attribute5,
--        attribute6,
--        attribute7,
--        attribute8,
--        attribute9,
--        attribute10,
--        attribute11,
--        attribute12,
--        attribute13,
--        attribute14,
--        attribute15,
--        code_combination_id,
--        segment1,
--        segment2,
--        segment3,
--        segment4,
--        segment5,
--        segment6,
--        segment7,
--        segment8,
--        segment9,
--        segment10,
--        segment11,
--        segment12,
--        segment13,
--        segment14,
--        segment15
--   FROM cux_rinvl_dup_bak_20260430;
--
-- COMMIT;

EXIT;
