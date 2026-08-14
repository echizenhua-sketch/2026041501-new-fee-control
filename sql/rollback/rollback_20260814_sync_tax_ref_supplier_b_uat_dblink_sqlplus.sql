-- ============================================================================
-- Program Name : rollback_20260814_sync_tax_ref_supplier_b_uat_dblink
-- Author       : echizen_hua
-- Created      : 2026-08-14
-- Purpose      : 回滚 20260814_sync_tax_ref_supplier_b_uat_dblink_cux_om_customers
--                对 CUX_AP_SUPPLIER_B.TAX_REFERENCE 的回写
-- Parameters   : 无
-- Return       : 无
-- Description  :
--   1. 依据本库（APPS@UAT）备份表 CUX_SUP_TAX_SYNC_BKP_20260814 中保存的
--      更新前原值 TAX_REFERENCE_OLD，按主键 SUPPLIER_INFO_ID 逐行恢复。
--   2. 原值通常为 NULL（本次只更新税号为空的供应商行）。
--   3. 前置条件：备份表存在且未被清理。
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
PROMPT 步骤 1/3：检查备份表
PROMPT ============================================================

-- 1.1 备份行数（若备份表不存在，本步直接报错退出，符合预期）
SELECT COUNT(*) BACKUP_ROWS FROM CUX_SUP_TAX_SYNC_BKP_20260814;

PROMPT ============================================================
PROMPT 步骤 2/3：按主键恢复原税号
PROMPT ============================================================

-- 2.1 循环恢复：SUPPLIER_INFO_ID 主键定位（走 CUX_AP_SUPPLIER_B_PK）
DECLARE
  v_rows  NUMBER;
  v_total NUMBER := 0;
BEGIN
  FOR r IN (SELECT SUPPLIER_INFO_ID, TAX_REFERENCE_OLD FROM CUX_SUP_TAX_SYNC_BKP_20260814) LOOP
    UPDATE CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM s
       SET s.TAX_REFERENCE = r.TAX_REFERENCE_OLD
     WHERE s.SUPPLIER_INFO_ID = r.SUPPLIER_INFO_ID;
    v_rows  := SQL%ROWCOUNT;
    v_total := v_total + v_rows;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('恢复行数=' || v_total);
END;
/

COMMIT;

PROMPT ============================================================
PROMPT 步骤 3/3：回滚一致性验证
PROMPT ============================================================

-- 3.1 备份行当前值与原值不一致的行数，应为 0
SELECT COUNT(*) MISMATCH_ROWS
  FROM CUX_SUP_TAX_SYNC_BKP_20260814 b
 WHERE EXISTS (SELECT 1 FROM CUX_AP_SUPPLIER_B@EBS_TO_EBSMID.AULDEY.COM s
                WHERE s.SUPPLIER_INFO_ID = b.SUPPLIER_INFO_ID
                  AND DECODE(s.TAX_REFERENCE, b.TAX_REFERENCE_OLD, 0, 1) = 1);

EXIT;
