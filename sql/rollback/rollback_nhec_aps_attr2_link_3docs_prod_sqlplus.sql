--===============================================================================
-- Program Name:   rollback_nhec_aps_attr2_link_3docs_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-07
-- Purpose     :   回滚 fix_nhec_aps_attr2_link_3docs_prod_sqlplus.sql 的补链
--                 仅当修复产生非预期副作用且业务确认后，把 ATTRIBUTE2 还原为 NULL
-- Parameters  :   无
-- Return      :   无
-- Description :
--   逐单校验 APS.ATTRIBUTE2 当前值必须与修复脚本写入的链接完全一致才允许置 NULL，
--   防止误回滚被其它流程更新过的行。只改 ATTRIBUTE2，不动金额与 CPS 状态。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-08-07   echizen_hua       Creation
--===============================================================================

SET SERVEROUTPUT ON
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT ROLLBACK PROD: 3-doc APS.ATTRIBUTE2 link back to NULL
PROMPT Only run if fix caused unexpected side effect and business
PROMPT confirms rolling back. Reverts the guarded UPDATEs done by
PROMPT sql/release/fix_nhec_aps_attr2_link_3docs_prod_sqlplus.sql
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_CNT         NUMBER;
   L_ATTR2       VARCHAR2(150);
   -- 1. 与修复脚本一致的链接常量，用于回滚前精确比对
   L_LINK_175 CONSTANT VARCHAR2(150) := '84723-84724';
   L_LINK_919 CONSTANT VARCHAR2(150) := '63940-63941-63942-63943-63944-63945-63946-63947-63948-63949-63951';
   L_LINK_271 CONSTANT VARCHAR2(150) := '173964';
BEGIN
   -- 2. 目标闸门：必须落在 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   DBMS_OUTPUT.PUT_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   IF L_GLOBAL_NAME NOT LIKE 'PROD%' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20099, 'Target gate failed');
   END IF;

   -- 3. BG260700175 (2405099) 精确比对后置 NULL
   SELECT COUNT(*), MAX(APS.ATTRIBUTE2) INTO L_CNT, L_ATTR2
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2405099 AND APS.PAYMENT_NUM = 1;
   IF L_CNT <> 1 OR L_ATTR2 <> L_LINK_175 THEN
      RAISE_APPLICATION_ERROR(-20099, 'BG260700175 ATTR2 mismatch, abort. CURRENT=' || NVL(L_ATTR2,'<NULL>'));
   END IF;
   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2 = NULL
    WHERE APS.INVOICE_ID = 2405099 AND APS.PAYMENT_NUM = 1 AND APS.ATTRIBUTE2 = L_LINK_175;
   DBMS_OUTPUT.PUT_LINE('BG260700175 ROLLED BACK, rows=' || SQL%ROWCOUNT);

   -- 4. BG260700919 (2403484) 精确比对后置 NULL
   SELECT COUNT(*), MAX(APS.ATTRIBUTE2) INTO L_CNT, L_ATTR2
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2403484 AND APS.PAYMENT_NUM = 1;
   IF L_CNT <> 1 OR L_ATTR2 <> L_LINK_919 THEN
      RAISE_APPLICATION_ERROR(-20099, 'BG260700919 ATTR2 mismatch, abort. CURRENT=' || NVL(L_ATTR2,'<NULL>'));
   END IF;
   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2 = NULL
    WHERE APS.INVOICE_ID = 2403484 AND APS.PAYMENT_NUM = 1 AND APS.ATTRIBUTE2 = L_LINK_919;
   DBMS_OUTPUT.PUT_LINE('BG260700919 ROLLED BACK, rows=' || SQL%ROWCOUNT);

   -- 5. BG260800271 (2413584) 精确比对后置 NULL
   SELECT COUNT(*), MAX(APS.ATTRIBUTE2) INTO L_CNT, L_ATTR2
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2413584 AND APS.PAYMENT_NUM = 1;
   IF L_CNT <> 1 OR L_ATTR2 <> L_LINK_271 THEN
      RAISE_APPLICATION_ERROR(-20099, 'BG260800271 ATTR2 mismatch, abort. CURRENT=' || NVL(L_ATTR2,'<NULL>'));
   END IF;
   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2 = NULL
    WHERE APS.INVOICE_ID = 2413584 AND APS.PAYMENT_NUM = 1 AND APS.ATTRIBUTE2 = L_LINK_271;
   DBMS_OUTPUT.PUT_LINE('BG260800271 ROLLED BACK, rows=' || SQL%ROWCOUNT);

   -- 6. 提交回滚
   COMMIT;
END;
/

EXIT;
