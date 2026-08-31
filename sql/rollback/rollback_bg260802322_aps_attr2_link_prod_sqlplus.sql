--===============================================================================
-- Program Name:   rollback_bg260802322_aps_attr2_link_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-31
-- Purpose     :   回滚 fix_bg260802322_aps_attr2_link_prod_sqlplus.sql 的补链
--                 仅当修复产生非预期副作用且业务确认后，把 ATTRIBUTE2 还原为 NULL
-- Parameters  :   无
-- Return      :   无
-- Description :
--   校验 APS.ATTRIBUTE2 当前值必须与修复脚本写入的 286520 完全一致才允许置 NULL，
--   防止误回滚被其它流程更新过的行。只改 ATTRIBUTE2，不动金额与 CPS 状态。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-08-31   echizen_hua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT ROLLBACK PROD: BG260802322 APS.ATTRIBUTE2 link back to NULL
PROMPT Only run if fix caused unexpected side effect and business
PROMPT confirms rolling back. Reverts the guarded UPDATE done by
PROMPT sql/release/fix_bg260802322_aps_attr2_link_prod_sqlplus.sql
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_CNT         NUMBER;
   L_ATTR2       VARCHAR2(150);
   L_LINK_322    CONSTANT VARCHAR2(150) := '286520';
BEGIN
   -- 1. 目标闸门：必须落在 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V@TO_EBS_PROD_APPS;
   DBMS_OUTPUT.PUT_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   IF L_GLOBAL_NAME NOT LIKE 'PROD%' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20099, 'Target gate failed');
   END IF;

   -- 2. BG260802322 (2442531) 精确比对后置 NULL
   SELECT COUNT(*), MAX(APS.ATTRIBUTE2) INTO L_CNT, L_ATTR2
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2442531 AND APS.PAYMENT_NUM = 1;
   IF L_CNT <> 1 OR L_ATTR2 <> L_LINK_322 THEN
      RAISE_APPLICATION_ERROR(-20099, 'BG260802322 ATTR2 mismatch, abort. CURRENT=' || NVL(L_ATTR2,'<NULL>'));
   END IF;

   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2 = NULL
    WHERE APS.INVOICE_ID = 2442531 AND APS.PAYMENT_NUM = 1 AND APS.ATTRIBUTE2 = L_LINK_322;
   DBMS_OUTPUT.PUT_LINE('BG260802322 ROLLED BACK, rows=' || SQL%ROWCOUNT);

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('ROLLBACK COMMITTED');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('ROLLBACK ABORTED: ' || SQLERRM);
      RAISE;
END;
/

PROMPT ===== POST-ROLLBACK CHECK APS =====
SELECT APS.INVOICE_ID, APS.PAYMENT_NUM, NVL(APS.ATTRIBUTE2, '<NULL>') ATTRIBUTE2, APS.GROSS_AMOUNT
  FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
 WHERE APS.INVOICE_ID = 2442531;

EXIT;
