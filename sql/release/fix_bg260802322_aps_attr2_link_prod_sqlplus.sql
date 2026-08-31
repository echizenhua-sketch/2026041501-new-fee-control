--===============================================================================
-- Program Name:   fix_bg260802322_aps_attr2_link_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-31
-- Purpose     :   修复 PROD N_HEC 付款确认回传断链（单据 BG260802322）
--                 补写 AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2，恢复回传游标与
--                 CUX_PAYMENT_SCHEDULES.SOURCE_ID 的关联
-- Parameters  :   无
-- Return      :   无
-- Description :
--   范围：
--     BG260802322  INVOICE_ID=2442531  ORG 152(SHORT_CODE 100)  P1  1 CPS 行   GROSS=42260  链接 286520（6 字符）
--   根因：发票创建后在付款计划创建程序运行前已完成 AP 付款，APS.ATTRIBUTE2 未写入，
--   CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.SYNC_PAYMENT_CONFIRM 游标无法通过 ATTRIBUTE2 / APS_PAYMENT_NUM
--   关联 CPS.SOURCE_ID，导致付款确认无法回传费控。
--   安全措施：
--     1) 目标门 GLOBAL_NAME LIKE 'PROD%' 且 V.NAME='PRODCDB'；
--     2) 链接长度闸门 <=150；
--     3) 每单守卫：APS 恰 1 行且 ATTRIBUTE2 IS NULL 且 GROSS 精确匹配且 CPS 行数匹配；
--     4) 只改 ATTRIBUTE2；不动金额；不改 CPS INT_STATUS / PAYMENT_RESULT_STATUS。
--   回滚脚本：sql/rollback/rollback_bg260802322_aps_attr2_link_prod_sqlplus.sql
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
PROMPT FIX PROD: N_HEC APS.ATTRIBUTE2 link for BG260802322
PROMPT Scope:
PROMPT   BG260802322 / INVOICE_ID=2442531 / PAYMENT_NUM=1 / 1 CPS row (SOURCE_ID=286520)
PROMPT Root cause: AP invoice was paid before pay schedule creation job ran;
PROMPT   APS.ATTRIBUTE2 stayed NULL, so the pay-confirm cursor cannot join
PROMPT   CUX_PAYMENT_SCHEDULES.SOURCE_ID.
PROMPT Rules:
PROMPT   1) ONLY update AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2
PROMPT   2) NEVER change GROSS_AMOUNT / AMOUNT_REMAINING / payments
PROMPT   3) Do NOT change CPS INT_STATUS / PAYMENT_RESULT_STATUS directly
PROMPT   4) Per-doc guards: ATTR2 currently NULL, gross matches, CPS row count=1
PROMPT Rollback: sql/rollback/rollback_bg260802322_aps_attr2_link_prod_sqlplus.sql
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_CNT         NUMBER;
   L_ATTR2       VARCHAR2(150);
   L_GROSS       NUMBER;
   L_LINK_322    CONSTANT VARCHAR2(150) := '286520';

   PROCEDURE LOG_LINE(P_MSG IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(P_MSG);
   END;

   PROCEDURE ASSERT_TRUE(P_COND IN BOOLEAN, P_MSG IN VARCHAR2) IS
   BEGIN
      IF NOT P_COND THEN
         RAISE_APPLICATION_ERROR(-20099, P_MSG);
      END IF;
   END;
BEGIN
   -- 1. 目标闸门：必须落在 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V@TO_EBS_PROD_APPS;
   LOG_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   ASSERT_TRUE(L_GLOBAL_NAME LIKE 'PROD%', 'Target gate failed: GLOBAL_NAME=' || L_GLOBAL_NAME);
   ASSERT_TRUE(L_DB_NAME = 'PRODCDB', 'Target gate failed: DB_NAME=' || L_DB_NAME);

   -- 2. 长度闸门：链接必须装进 VARCHAR2(150)
   ASSERT_TRUE(LENGTH(L_LINK_322) <= 150, '322 link too long: ' || LENGTH(L_LINK_322));

   -- 3. BG260802322 状态守卫并修复（APS 恰 1 行、ATTR2 为空、GROSS 精确匹配、CPS 行数恰为 1）
   SELECT COUNT(*), MAX(APS.ATTRIBUTE2), MAX(APS.GROSS_AMOUNT)
     INTO L_CNT, L_ATTR2, L_GROSS
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2442531 AND APS.PAYMENT_NUM = 1;
   ASSERT_TRUE(L_CNT = 1, 'BG260802322 APS row count mismatch: ' || L_CNT);
   ASSERT_TRUE(L_ATTR2 IS NULL, 'BG260802322 ATTR2 already set: ' || L_ATTR2);
   ASSERT_TRUE(L_GROSS = 42260, 'BG260802322 GROSS mismatch: ' || L_GROSS);

   SELECT COUNT(*) INTO L_CNT
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.SOURCE_CODE = 'N_HEC' AND CPS.EXPENSE_DOC_NUM = 'BG260802322';
   ASSERT_TRUE(L_CNT = 1, 'BG260802322 CPS row count mismatch: ' || L_CNT);

   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2 = L_LINK_322
    WHERE APS.INVOICE_ID = 2442531
      AND APS.PAYMENT_NUM = 1
      AND APS.ATTRIBUTE2 IS NULL;
   ASSERT_TRUE(SQL%ROWCOUNT = 1, 'BG260802322 UPDATE rowcount mismatch: ' || SQL%ROWCOUNT);
   LOG_LINE('FIXED: BG260802322 P1 <- SOURCE_ID 286520 (6 chars)');

   -- 4. 全部守卫通过后提交
   COMMIT;
   LOG_LINE('ALL FIXES COMMITTED');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      LOG_LINE('ABORTED: ' || SQLERRM);
      RAISE;
END;
/

PROMPT ===== POSTCHECK APS =====
SELECT APS.INVOICE_ID, APS.PAYMENT_NUM, APS.ATTRIBUTE2, LENGTH(APS.ATTRIBUTE2) LEN, APS.GROSS_AMOUNT
  FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
 WHERE APS.INVOICE_ID = 2442531
 ORDER BY APS.INVOICE_ID;

PROMPT ===== POSTCHECK linked CPS count (expect 1) =====
SELECT CPS.EXPENSE_DOC_NUM, COUNT(*) LINKED_CPS
  FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM = 'BG260802322'
   AND EXISTS (SELECT 1 FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
                WHERE APS.INVOICE_ID = 2442531
                  AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
                    OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                    OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                    OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID))
 GROUP BY CPS.EXPENSE_DOC_NUM;

EXIT;
