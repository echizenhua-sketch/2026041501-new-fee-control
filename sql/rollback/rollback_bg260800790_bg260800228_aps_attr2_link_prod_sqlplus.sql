--===============================================================================
-- Program Name:   rollback_bg260800790_bg260800228_aps_attr2_link_prod_sqlplus.sql
-- Author      :   liguanhua
-- Created     :   2026-09-29
-- Purpose     :   回滚 fix_bg260800790_bg260800228_aps_attr2_link_prod_sqlplus.sql 的补链
--                 仅当修复产生非预期副作用且业务确认后，把 ATTRIBUTE2 还原为 NULL
-- Parameters  :   无
-- Return      :   无
-- Description :
--   APS.ATTRIBUTE2 当前值必须与修复脚本写入值完全一致才允许置 NULL，防止误回滚被其它流程
--   更新过的行。只改 ATTRIBUTE2，不动金额与 CPS 状态。注意：若付款确认已回传费控成功，
--   回滚 ATTRIBUTE2 不会撤销费控侧的付款确认。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-29   liguanhua         Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT ROLLBACK PROD: BG260800790 / BG260800228 APS.ATTRIBUTE2 back to NULL
PROMPT Only run if business confirms rolling back.
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);

   /*===============================================================
     Program Name:   ROLLBACK_ONE
     Author      :   liguanhua
     Created     :   2026-09-29
     Purpose     :   单张发票付款计划 ATTRIBUTE2 精确比对后置空
     Parameters  :   in P_INVOICE_NUM -- 发票号
                     in P_INVOICE_ID  -- AP 发票 ID
                     in P_PAYMENT_NUM -- 付款计划期号
                     in P_LINK        -- 修复脚本写入值
     Return      :   无
     Description :   当前值不等于修复写入值时中止
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-29   liguanhua         Creation
   ===============================================================*/
   PROCEDURE ROLLBACK_ONE(P_INVOICE_NUM IN VARCHAR2,
                          P_INVOICE_ID  IN NUMBER,
                          P_PAYMENT_NUM IN NUMBER,
                          P_LINK        IN VARCHAR2) IS
      L_CNT   NUMBER;
      L_ATTR2 VARCHAR2(150);
   BEGIN
      -- 1. 精确比对当前值
      SELECT COUNT(*), MAX(APS.ATTRIBUTE2)
        INTO L_CNT, L_ATTR2
        FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM;
      IF L_CNT <> 1 OR NVL(L_ATTR2, '#') <> P_LINK THEN
         RAISE_APPLICATION_ERROR(-20099, P_INVOICE_NUM || ' ATTR2 mismatch, abort. CURRENT=' ||
                                 NVL(L_ATTR2, '<NULL>'));
      END IF;

      -- 2. 置空并校验影响行数
      UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
         SET APS.ATTRIBUTE2 = NULL
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM
         AND APS.ATTRIBUTE2 = P_LINK;
      IF SQL%ROWCOUNT <> 1 THEN
         RAISE_APPLICATION_ERROR(-20099, P_INVOICE_NUM || ' rollback rowcount=' || SQL%ROWCOUNT);
      END IF;
      DBMS_OUTPUT.PUT_LINE(P_INVOICE_NUM || ' ROLLED BACK');
   END ROLLBACK_ONE;
BEGIN
   -- 1. 目标闸门：必须落在 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   DBMS_OUTPUT.PUT_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   IF L_GLOBAL_NAME NOT LIKE 'PROD%' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20099, 'Target gate failed');
   END IF;

   -- 2. 逐单回滚
   ROLLBACK_ONE('BG260800790', 2422444, 1, '215822');
   ROLLBACK_ONE('BG260800228', 2417676, 1, '178491');

   -- 3. 提交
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
 WHERE APS.INVOICE_ID IN (2422444, 2417676)
 ORDER BY APS.INVOICE_ID;

EXIT;
