-- ============================================================================
-- Program Name : 20260814_sync_tax_ref_supplier_b_uat_dblink_cux_om_customers
-- Author       : echizen_hua
-- Created      : 2026-08-14
-- Purpose      : EBS UAT 通过 DBLink EBS_TO_EBSMID.AULDEY.COM，把
--                CUX_AR_CUSTOMER_B 的有效税号回写到
--                CUX_AP_SUPPLIER_B.TAX_REFERENCE（供应商表）
-- Parameters   : 无
-- Return       : 无
-- Description  :
--   1. 有效税号口径：TAX_REFERENCE 非空、TRIM 非空且不等于 '无'。
--   2. 关联口径（已数据验证，跨系统唯一可靠键为名称）：
--      CUX_AP_SUPPLIER_B.VENDOR_NAME = CUX_AR_CUSTOMER_B.CUSTOMER_NAME。
--      ID/编号键验证结论：视图 CUSTOMER_ID 与 EBSMID CUST_ACCOUNT_ID
--      仅 18 个重叠；CUSTOMER_NUMBER 重叠 18 个（均为境外客户）；
--      CUSTOMER_INFO_ID 重叠 0；SOURCE_REFERENCE 命中 0。均不可作关联键。
--   3. 一一对应（Tier1）：供应商名称对应的有效税号去重后唯一 → 直接回写。
--   4. 一对多（Tier2）：同名存在多个不同有效税号时，用
--      CUX_OM_CUSTOMERS_V（STORE_CODE IS NOT NULL）限制候选范围：
--      候选客户 = EBSMID 记录中 CUSTOMER_NAME 且 CUSTOMER_NUMBER 均能命中
--      视图 STORE_CODE 集合的行；限制后唯一客户（唯一税号）才回写，
--      否则跳过（"找到多个的不更新"）。当前数据下该分支解析不出唯一客户，
--      47 个一对多名称全部跳过，脚本仍保留该逻辑以保证规则完整可复核。
--   5. 执行环境限制：Oracle 不允许对远程表执行 DDL，MERGE over DBLink
--      在部分版本受限；因此先建本地映射表/备份表（CTAS over DBLink），
--      再用 PL/SQL 按名称循环远程 UPDATE（走 CUX_AP_SUPPLIER_B_N2 索引）。
--   6. 备份：更新前快照保存到本库（APPS）表 CUX_SUP_TAX_SYNC_BKP_20260814，
--      回滚脚本：sql\rollback\rollback_20260814_sync_tax_ref_supplier_b_uat_dblink_sqlplus.sql
--   7. 幂等：只更新 TAX_REFERENCE 为空/空白/'无' 的供应商行，已写入不覆盖；
--      重复执行时映射表/备份表先删后建。
-- 回滚脚本     : sql\rollback\rollback_20260814_sync_tax_ref_supplier_b_uat_dblink_sqlplus.sql
-- 执行前注意   :
--   Windows SQL*Plus 下含中文，请先设置环境变量：
--   $env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
-- ============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET TIMING ON
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK ON

WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR  EXIT FAILURE ROLLBACK

PROMPT ============================================================
PROMPT 步骤 0/5：执行前分布预检
PROMPT ============================================================

-- 0.1 供应商总数 / 税号为空数（税号为空 = NULL 或空白或 '无'）
SELECT 'TOTAL_SUP' METRIC, COUNT(*) CNT FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM
UNION ALL
SELECT 'SUP_TAX_NULL', COUNT(*) FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM
 WHERE TAX_REFERENCE IS NULL OR TRIM(TAX_REFERENCE) IS NULL OR TAX_REFERENCE = '无';

-- 0.2 供应商名称命中的有效税号名称分布：一一对应 / 一对多
SELECT CASE WHEN TAX_CNT = 1 THEN 'ONE2ONE_NAMES' ELSE 'MULTI_NAMES' END BUCKET, COUNT(*) NAMES
  FROM (SELECT c.CUSTOMER_NAME, COUNT(DISTINCT TRIM(c.TAX_REFERENCE)) TAX_CNT
          FROM CUX_AR_CUSTOMER_B@EBS_TO_EBSMID.AULDEY.COM c
         WHERE c.TAX_REFERENCE IS NOT NULL
           AND TRIM(c.TAX_REFERENCE) IS NOT NULL
           AND TRIM(c.TAX_REFERENCE) <> '无'
           AND c.CUSTOMER_NAME IN (SELECT VENDOR_NAME FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM)
         GROUP BY c.CUSTOMER_NAME)
 GROUP BY CASE WHEN TAX_CNT = 1 THEN 'ONE2ONE_NAMES' ELSE 'MULTI_NAMES' END
 ORDER BY 1;

PROMPT ============================================================
PROMPT 步骤 1/5：本地映射表与备份表清理（幂等）
PROMPT ============================================================

-- 1.1 若存在旧的映射表/备份表则删除，保证重复执行结果一致
DECLARE
  v_cnt NUMBER;
BEGIN
  FOR t IN (SELECT TABLE_NAME FROM USER_TABLES
             WHERE TABLE_NAME IN ('CUX_SUP_TAX_MAP_T1_20260814',
                                  'CUX_SUP_TAX_MAP_T2_20260814',
                                  'CUX_SUP_TAX_SYNC_BKP_20260814')) LOOP
    EXECUTE IMMEDIATE 'DROP TABLE ' || t.TABLE_NAME || ' PURGE';
    DBMS_OUTPUT.PUT_LINE('已删除旧表 ' || t.TABLE_NAME);
  END LOOP;
END;
/

-- 1.2 Tier1 映射：一一对应名称（同名有效税号去重唯一）
CREATE TABLE CUX_SUP_TAX_MAP_T1_20260814 AS
SELECT c.CUSTOMER_NAME AS VENDOR_NAME, MAX(TRIM(c.TAX_REFERENCE)) AS TAX_REFERENCE
  FROM CUX_AR_CUSTOMER_B@EBS_TO_EBSMID.AULDEY.COM c
 WHERE c.TAX_REFERENCE IS NOT NULL
   AND TRIM(c.TAX_REFERENCE) IS NOT NULL
   AND TRIM(c.TAX_REFERENCE) <> '无'
   AND c.CUSTOMER_NAME IN (SELECT VENDOR_NAME FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM)
 GROUP BY c.CUSTOMER_NAME
HAVING COUNT(DISTINCT TRIM(c.TAX_REFERENCE)) = 1;

-- 1.3 Tier2 映射：一对多名称经视图 STORE_CODE 限制后收敛到唯一客户
--     候选 = EBSMID 有效税号记录中，名称+编号均命中视图（STORE_CODE 非空）集合
--     限制后客户数 = 1 且税号唯一才入映射；否则不入映射（即不更新）
CREATE TABLE CUX_SUP_TAX_MAP_T2_20260814 AS
SELECT r.VENDOR_NAME, r.TAX AS TAX_REFERENCE
  FROM (SELECT c.CUSTOMER_NAME AS VENDOR_NAME,
               MAX(TRIM(c.TAX_REFERENCE)) AS TAX,
               COUNT(DISTINCT c.CUST_ACCOUNT_ID) CUST_CNT
          FROM CUX_AR_CUSTOMER_B@EBS_TO_EBSMID.AULDEY.COM c
          JOIN (SELECT DISTINCT CUSTOMER_NAME, CUSTOMER_NUMBER
                  FROM CUX_OM_CUSTOMERS_V
                 WHERE STORE_CODE IS NOT NULL) v
            ON v.CUSTOMER_NAME = c.CUSTOMER_NAME
           AND v.CUSTOMER_NUMBER = c.CUSTOMER_NUMBER
         WHERE c.TAX_REFERENCE IS NOT NULL
           AND TRIM(c.TAX_REFERENCE) IS NOT NULL
           AND TRIM(c.TAX_REFERENCE) <> '无'
           AND c.CUSTOMER_NAME IN (SELECT VENDOR_NAME FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM)
           AND c.CUSTOMER_NAME IN (SELECT c2.CUSTOMER_NAME
                                     FROM CUX_AR_CUSTOMER_B@EBS_TO_EBSMID.AULDEY.COM c2
                                    WHERE c2.TAX_REFERENCE IS NOT NULL
                                      AND TRIM(c2.TAX_REFERENCE) IS NOT NULL
                                      AND TRIM(c2.TAX_REFERENCE) <> '无'
                                      AND c2.CUSTOMER_NAME IN (SELECT VENDOR_NAME FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM)
                                    GROUP BY c2.CUSTOMER_NAME
                                   HAVING COUNT(DISTINCT TRIM(c2.TAX_REFERENCE)) > 1)
         GROUP BY c.CUSTOMER_NAME) r
 WHERE r.CUST_CNT = 1;

-- 1.4 映射表行数检查
SELECT 'MAP_T1_ONE2ONE' METRIC, COUNT(*) CNT FROM CUX_SUP_TAX_MAP_T1_20260814
UNION ALL
SELECT 'MAP_T2_NARROWED', COUNT(*) FROM CUX_SUP_TAX_MAP_T2_20260814;

PROMPT ============================================================
PROMPT 步骤 2/5：更新前备份（本库 CTAS over DBLink，仅备份将被更新的行）
PROMPT ============================================================

-- 2.1 备份范围：税号为空且名称在 Tier1/Tier2 映射内的供应商行
CREATE TABLE CUX_SUP_TAX_SYNC_BKP_20260814 AS
SELECT s.SUPPLIER_INFO_ID, s.VENDOR_NAME, s.TAX_REFERENCE AS TAX_REFERENCE_OLD, SYSDATE AS BACKUP_DATE
  FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM s
 WHERE (s.TAX_REFERENCE IS NULL OR TRIM(s.TAX_REFERENCE) IS NULL OR s.TAX_REFERENCE = '无')
   AND (s.VENDOR_NAME IN (SELECT VENDOR_NAME FROM CUX_SUP_TAX_MAP_T1_20260814)
     OR s.VENDOR_NAME IN (SELECT VENDOR_NAME FROM CUX_SUP_TAX_MAP_T2_20260814));

-- 2.2 备份行数
SELECT COUNT(*) BACKUP_ROWS FROM CUX_SUP_TAX_SYNC_BKP_20260814;

PROMPT ============================================================
PROMPT 步骤 3/5：回写 TAX_REFERENCE（按名称循环远程 UPDATE）
PROMPT ============================================================

-- 3.1 Tier1 一一对应回写（只更新当前税号为空的行）
DECLARE
  v_rows  NUMBER;
  v_total NUMBER := 0;
BEGIN
  FOR r IN (SELECT VENDOR_NAME, TAX_REFERENCE FROM CUX_SUP_TAX_MAP_T1_20260814 ORDER BY VENDOR_NAME) LOOP
    UPDATE CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM s
       SET s.TAX_REFERENCE = r.TAX_REFERENCE
     WHERE s.VENDOR_NAME = r.VENDOR_NAME
       AND (s.TAX_REFERENCE IS NULL OR TRIM(s.TAX_REFERENCE) IS NULL OR s.TAX_REFERENCE = '无');
    v_rows  := SQL%ROWCOUNT;
    v_total := v_total + v_rows;
    IF v_rows > 0 THEN
      DBMS_OUTPUT.PUT_LINE('T1 ' || r.VENDOR_NAME || ' -> ' || r.TAX_REFERENCE || ' rows=' || v_rows);
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('T1 合计更新行数=' || v_total);
END;
/

-- 3.2 Tier2 一对多收敛后回写（当前数据下无命中，为规则完整性保留）
DECLARE
  v_rows  NUMBER;
  v_total NUMBER := 0;
BEGIN
  FOR r IN (SELECT VENDOR_NAME, TAX_REFERENCE FROM CUX_SUP_TAX_MAP_T2_20260814 ORDER BY VENDOR_NAME) LOOP
    UPDATE CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM s
       SET s.TAX_REFERENCE = r.TAX_REFERENCE
     WHERE s.VENDOR_NAME = r.VENDOR_NAME
       AND (s.TAX_REFERENCE IS NULL OR TRIM(s.TAX_REFERENCE) IS NULL OR s.TAX_REFERENCE = '无');
    v_rows  := SQL%ROWCOUNT;
    v_total := v_total + v_rows;
    IF v_rows > 0 THEN
      DBMS_OUTPUT.PUT_LINE('T2 ' || r.VENDOR_NAME || ' -> ' || r.TAX_REFERENCE || ' rows=' || v_rows);
    END IF;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('T2 合计更新行数=' || v_total);
END;
/

COMMIT;

PROMPT ============================================================
PROMPT 步骤 4/5：执行后验证
PROMPT ============================================================

-- 4.1 回填结果统计
SELECT 'TOTAL_SUP' METRIC, COUNT(*) CNT FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM
UNION ALL
SELECT 'SUP_TAX_FILLED', COUNT(*) FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM
 WHERE TAX_REFERENCE IS NOT NULL AND TRIM(TAX_REFERENCE) IS NOT NULL AND TAX_REFERENCE <> '无'
UNION ALL
SELECT 'SUP_TAX_NULL_AFTER', COUNT(*) FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM
 WHERE TAX_REFERENCE IS NULL OR TRIM(TAX_REFERENCE) IS NULL OR TAX_REFERENCE = '无';

-- 4.2 备份行回写完整性：备份行当前税号仍为空的行数应为 0
SELECT COUNT(*) BACKUP_ROW_STILL_NULL
  FROM CUX_SUP_TAX_SYNC_BKP_20260814 b
 WHERE EXISTS (SELECT 1 FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM s
                WHERE s.SUPPLIER_INFO_ID = b.SUPPLIER_INFO_ID
                  AND (s.TAX_REFERENCE IS NULL OR TRIM(s.TAX_REFERENCE) IS NULL OR s.TAX_REFERENCE = '无'));

-- 4.3 被跳过的一对多名称清单（含跳过原因）
SELECT x.CUSTOMER_NAME, x.TAX_CNT,
       CASE WHEN x.V_NAME_MATCH = 0 THEN 'NO_VIEW_STORE'
            WHEN x.RESTR_CUST_CNT = 0 THEN 'NO_NUMBER_MATCH'
            ELSE 'STILL_MULTI' END SKIP_REASON
  FROM (SELECT c.CUSTOMER_NAME,
               COUNT(DISTINCT TRIM(c.TAX_REFERENCE)) TAX_CNT,
               MAX(CASE WHEN v.CUSTOMER_NAME IS NOT NULL THEN 1 ELSE 0 END) V_NAME_MATCH,
               COUNT(DISTINCT CASE WHEN v.CUSTOMER_NUMBER = c.CUSTOMER_NUMBER THEN c.CUST_ACCOUNT_ID END) RESTR_CUST_CNT
          FROM CUX_AR_CUSTOMER_B@EBS_TO_EBSMID.AULDEY.COM c
          LEFT JOIN (SELECT DISTINCT CUSTOMER_NAME, CUSTOMER_NUMBER
                       FROM CUX_OM_CUSTOMERS_V
                      WHERE STORE_CODE IS NOT NULL) v
            ON v.CUSTOMER_NAME = c.CUSTOMER_NAME
         WHERE c.TAX_REFERENCE IS NOT NULL
           AND TRIM(c.TAX_REFERENCE) IS NOT NULL
           AND TRIM(c.TAX_REFERENCE) <> '无'
           AND c.CUSTOMER_NAME IN (SELECT VENDOR_NAME FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM)
         GROUP BY c.CUSTOMER_NAME
        HAVING COUNT(DISTINCT TRIM(c.TAX_REFERENCE)) > 1) x
 ORDER BY x.CUSTOMER_NAME;

PROMPT ============================================================
PROMPT 步骤 5/5：收尾说明
PROMPT ============================================================
PROMPT 如需回滚执行：sql\rollback\rollback_20260814_sync_tax_ref_supplier_b_uat_dblink_sqlplus.sql
PROMPT 备份表 CUX_SUP_TAX_SYNC_BKP_20260814 与映射表在确认无误后方可清理。

EXIT;
