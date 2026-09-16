--===============================================================================
-- Program Name:   rollback_bg260801407_pay_confirm_link_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-09-16
-- Purpose     :   回滚 fix_bg260801407_pay_confirm_link_prod_sqlplus.sql 的数据修改
-- Parameters  :   无
-- Return      :   无
-- Description :   从 APPS.CUX_HEC_PS_CLOSEOUT_BAK(批次 20260916_BG260801407_FIX)精确还原 6 条 CPS 行
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-16   echizen_hua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT ROLLBACK PROD: Restore 6 CPS Rows from Backup
PROMPT Batch: 20260916_BG260801407_FIX
PROMPT ============================================================

-- 1. 目标门校验
DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
BEGIN
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME <> 'PROD.AULDEY.COM' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001,
         'Target is not PROD.AULDEY.COM/PRODCDB: ' || L_GLOBAL_NAME || '/' || L_DB_NAME);
   END IF;
   DBMS_OUTPUT.PUT_LINE('TARGET_OK=' || L_GLOBAL_NAME || '/' || L_DB_NAME);
END;
/

-- 2. 还原数据
DECLARE
   L_BAK_CNT NUMBER := 0;
   L_RST_CNT NUMBER := 0;
BEGIN
   SELECT COUNT(*)
     INTO L_BAK_CNT
     FROM APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS BAK
    WHERE BAK.BATCH_ID = '20260916_BG260801407_FIX';

   IF L_BAK_CNT <> 6 THEN
      RAISE_APPLICATION_ERROR(-20021,
         '备份记录数不为 6，实际=' || L_BAK_CNT || '，终止回滚');
   END IF;

   -- 原样还原 6 条 CPS 行
   FOR R IN (
      SELECT *
        FROM APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS BAK
       WHERE BAK.BATCH_ID = '20260916_BG260801407_FIX'
   ) LOOP
      UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
         SET CPS.APS_PAYMENT_NUM        = R.APS_PAYMENT_NUM,
             CPS.INT_STATUS             = R.INT_STATUS,
             CPS.INT_MES                = R.INT_MES,
             CPS.PAYMENT_RESULT_STATUS  = R.PAYMENT_RESULT_STATUS,
             CPS.PAYMENT_RESULT_MESSAGE = R.PAYMENT_RESULT_MESSAGE,
             CPS.LAST_UPDATE_DATE       = SYSDATE
       WHERE CPS.INTERFACE_ID = R.INTERFACE_ID;
      L_RST_CNT := L_RST_CNT + SQL%ROWCOUNT;
   END LOOP;

   IF L_RST_CNT <> 6 THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20022,
         '还原行数异常，预期 6，实际=' || L_RST_CNT || '，已回滚');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('回滚完成，还原行数=' || L_RST_CNT);
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '回滚执行异常已回滚：' || SQLCODE || ' ' || SQLERRM);
END;
/

-- 3. 核验还原后状态
PROMPT ===== POSTCHECK Restored Rows =====
SELECT CPS.INTERFACE_ID,
       CPS.EXPENSE_DOC_NUM,
       CPS.ATTRIBUTE3,
       CPS.APS_PAYMENT_NUM,
       CPS.INT_STATUS,
       CPS.PAYMENT_RESULT_STATUS PRS,
       SUBSTR(CPS.PAYMENT_RESULT_MESSAGE, 1, 40) PRM
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.INTERFACE_ID IN (268379, 268380, 268381, 271445, 271446, 271447)
 ORDER BY CPS.INTERFACE_ID;

EXIT;
