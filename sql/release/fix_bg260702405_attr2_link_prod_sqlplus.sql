--===============================================================================
-- Program Name:   fix_bg260702405_attr2_link_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-03
-- Purpose     :   修复 BG260702405-1 负数付款计划缺 APS.ATTRIBUTE2 链接（B3 类）
-- Parameters  :   无
-- Return      :   无
-- Description :
--   现场：发票 BG260702405-1（INVOICE_ID=2406527，MIXED，金额 -50000）
--         APS PAYMENT_NUM=1（GROSS=-50000）07-31 已建但 ATTRIBUTE2=NULL；
--         CPS INTERFACE_ID=268981（SOURCE_ID=136996）因非贷项负合并校验持续 ERROR。
--         正票 BG260702405（SOURCE_ID=91063）已 COMPLETED。
--   口径：与 fix_nhec_aps_attr2_link_18docs_prod_sqlplus.sql 完全一致：
--         1) 仅更新 APS.ATTRIBUTE2（NULL -> 136996）+ 审计列，不改任何金额；
--         2) APS 存在后，将同单 NEW/ERROR 接口行置 COMPLETED，INT_MES 记手工修复原因，
--            不改 PAYMENT_RESULT_STATUS，OBJECT_VERSION_NUMBER +1；
--         3) 全程断言保护（发票未取消、APS 唯一行、ATTRIBUTE2 为空、金额 -50000、CPS 唯一行），
--            任一不符整体中止；CPS 原行先备份到 APPS.CUX_HEC_PS_CLOSEOUT_BAK。
--   执行方式：本脚本为 SQLPlus 审计版本；实际执行通过 UAT 桥接 DBLink
--             TO_EBS_PROD_APPS 通道逐段执行（本地 SQLPlus 无法直连 PROD）。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-08-03   echizen_hua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT FIX PROD: BG260702405-1 APS.ATTRIBUTE2 link + CPS COMPLETED
PROMPT   INVOICE_ID=2406527 PAYMENT_NUM=1 GROSS=-50000
PROMPT   CPS INTERFACE_ID=268981 SOURCE_ID=136996
PROMPT Rule : no amount change; guarded asserts; abort on mismatch
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_CNT         NUMBER;
   L_ATTR2       VARCHAR2(150);
   L_GROSS       NUMBER;
   L_RC          NUMBER;
   L_BAK         NUMBER;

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
   -- 1. 目标门：仅允许 PROD.AULDEY.COM / PRODCDB。
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   ASSERT_TRUE(L_GLOBAL_NAME = 'PROD.AULDEY.COM' AND L_DB_NAME = 'PRODCDB',
               'Target is not PROD.AULDEY.COM/PRODCDB: ' ||
               L_GLOBAL_NAME || '/' || L_DB_NAME);
   LOG_LINE('TARGET_OK=' || L_GLOBAL_NAME || '/' || L_DB_NAME);

   -- 2. 发票存在且未取消；APS 唯一行、ATTRIBUTE2 为空、金额 -50000。
   SELECT COUNT(*)
     INTO L_CNT
     FROM AP_INVOICES_ALL@TO_EBS_PROD_APPS AIA
    WHERE AIA.INVOICE_ID = 2406527
      AND AIA.INVOICE_NUM = 'BG260702405-1'
      AND AIA.CANCELLED_DATE IS NULL;
   ASSERT_TRUE(L_CNT = 1,
               '发票 2406527/BG260702405-1 不存在或已取消，终止');

   SELECT COUNT(*), MAX(APS.ATTRIBUTE2), MAX(APS.GROSS_AMOUNT)
     INTO L_CNT, L_ATTR2, L_GROSS
     FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    WHERE APS.INVOICE_ID = 2406527
      AND APS.PAYMENT_NUM = 1;
   ASSERT_TRUE(L_CNT = 1,
               'APS 行不唯一，INVOICE_ID=2406527 PAYMENT_NUM=1，实际=' || L_CNT);
   ASSERT_TRUE(L_ATTR2 IS NULL,
               'APS.ATTRIBUTE2 已有值=' || L_ATTR2 || '，拒绝覆盖');
   ASSERT_TRUE(ROUND(NVL(L_GROSS, -1), 2) = -50000,
               'APS.GROSS_AMOUNT 不符，实际=' || L_GROSS || '，预期=-50000');

   -- 3. CPS 唯一行校验（单据号 + SOURCE_ID）。
   SELECT COUNT(*)
     INTO L_CNT
     FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260702405-1'
      AND CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.SOURCE_ID = '136996';
   ASSERT_TRUE(L_CNT = 1,
               'CPS SOURCE_ID=136996 行不唯一，实际=' || L_CNT);

   -- 4. CPS 原行备份到关闭清理备份表，保留原值可回滚追溯。
   INSERT INTO APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
      SELECT '20260803_B3_NEG' BATCH_ID,
             'NEG_ATTR2_FIX' CLOSE_CATEGORY,
             SYSDATE CLOSE_DATE,
             CPS.*
        FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.EXPENSE_DOC_NUM = 'BG260702405-1'
         AND CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.INT_STATUS IN ('NEW', 'ERROR');
   L_BAK := SQL%ROWCOUNT;
   ASSERT_TRUE(L_BAK = 1,
               'CPS 备份行数异常，预期 1，实际=' || L_BAK);

   -- 5. 补 APS.ATTRIBUTE2 链接：NULL -> SOURCE_ID，含重入守卫与审计列。
   UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
      SET APS.ATTRIBUTE2        = '136996',
          APS.LAST_UPDATE_DATE  = SYSDATE,
          APS.LAST_UPDATED_BY   = -1,
          APS.LAST_UPDATE_LOGIN = -1
    WHERE APS.INVOICE_ID = 2406527
      AND APS.PAYMENT_NUM = 1
      AND APS.ATTRIBUTE2 IS NULL
      AND ROUND(NVL(APS.GROSS_AMOUNT, -1), 2) = -50000;
   L_RC := SQL%ROWCOUNT;
   ASSERT_TRUE(L_RC = 1,
               'APS ATTRIBUTE2 补链预期 1 行，实际=' || L_RC);
   LOG_LINE('APS P1 ATTR2 NULL -> 136996');

   -- 6. 接口行置 COMPLETED：同 18 单先例口径，不改金额/PAYMENT_RESULT_STATUS。
   UPDATE CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.INT_STATUS            = 'COMPLETED',
          CPS.INT_MES               =
             SUBSTRB('手工修复：发票已有AP付款计划行，补齐ATTRIBUTE2链接后将接口状态置为COMPLETED；不改金额/PAYMENT_RESULT_STATUS',
                     1,
                     500),
          CPS.LAST_UPDATE_DATE      = SYSDATE,
          CPS.OBJECT_VERSION_NUMBER = NVL(CPS.OBJECT_VERSION_NUMBER, 1) + 1
    WHERE CPS.EXPENSE_DOC_NUM = 'BG260702405-1'
      AND CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.INT_STATUS IN ('NEW', 'ERROR');
   L_RC := SQL%ROWCOUNT;
   ASSERT_TRUE(L_RC = 1,
               'CPS 置 COMPLETED 预期 1 行，实际=' || L_RC);
   LOG_LINE('CPS BG260702405-1 ERROR -> COMPLETED rows=' || L_RC);

   COMMIT;
   LOG_LINE('FIX_DONE backup=1 aps_upd=1 cps_upd=1');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         'BG260702405-1 补链执行异常，已回滚：' || SQLCODE || ' ' || SQLERRM);
END;
/

EXIT;
