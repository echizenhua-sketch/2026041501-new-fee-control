--===============================================================================
-- Program Name:   rollback_close_nhec_pay_confirm_reject_5docs_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-07
-- Purpose     :   回滚 close_nhec_pay_confirm_reject_5docs_prod_sqlplus.sql：
--                 从备份批次 20260807_CLOSEOUT_B 恢复 8 行的
--                 PAYMENT_RESULT_STATUS / PAYMENT_RESULT_MESSAGE / LAST_UPDATE_DATE
-- Parameters  :   无
-- Return      :   无
-- Description :
--   仅当关闭后出现非预期问题且业务确认需要重开时执行。逐行按
--   SOURCE_CODE+EXPENSE_DOC_NUM+SOURCE_ID 关联备份表恢复，且仅恢复当前仍为
--   SUCCESS 的目标行（程序回写不会覆盖 SUCCESS 行，故恢复前状态稳定）。
--   恢复后回传程序将重新把这些单据纳入候选并重推 HEC。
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
PROMPT ROLLBACK PROD: restore 8 closed N_HEC pay-confirm rows
PROMPT from backup batch 20260807_CLOSEOUT_B
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
   L_CNT         NUMBER;
   L_UPD         NUMBER := 0;
BEGIN
   -- 1. 目标闸门：必须落在 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   DBMS_OUTPUT.PUT_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   IF L_GLOBAL_NAME NOT LIKE 'PROD%' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20099, 'Target gate failed');
   END IF;

   -- 2. 备份批次必须恰好 8 行
   SELECT COUNT(*) INTO L_CNT
     FROM APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
    WHERE BATCH_ID = '20260807_CLOSEOUT_B';
   IF L_CNT <> 8 THEN
      RAISE_APPLICATION_ERROR(-20099, 'Backup batch 20260807_CLOSEOUT_B count mismatch: ' || L_CNT);
   END IF;

   -- 3. 目标 8 行当前必须全部为 SUCCESS（即只回滚本脚本关闭过的行）
   SELECT COUNT(*) INTO L_CNT
     FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.SOURCE_ID IN (176252, 22303, 23610, 22307, 23606, 78619, 78620, 67079)
      AND CPS.PAYMENT_RESULT_STATUS = 'SUCCESS';
   IF L_CNT <> 8 THEN
      RAISE_APPLICATION_ERROR(-20099, 'Target rows not all SUCCESS, abort. CURRENT_SUCCESS=' || L_CNT);
   END IF;

   -- 4. 逐行按备份恢复（备份值含关闭前的原始状态、原始消息与原始更新时间）
   FOR B IN (SELECT B2.SOURCE_CODE, B2.EXPENSE_DOC_NUM, B2.SOURCE_ID,
                    B2.PAYMENT_RESULT_STATUS, B2.PAYMENT_RESULT_MESSAGE, B2.LAST_UPDATE_DATE
               FROM APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS B2
              WHERE B2.BATCH_ID = '20260807_CLOSEOUT_B') LOOP
      UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
         SET CPS.PAYMENT_RESULT_STATUS  = B.PAYMENT_RESULT_STATUS,
             CPS.PAYMENT_RESULT_MESSAGE = B.PAYMENT_RESULT_MESSAGE,
             CPS.LAST_UPDATE_DATE       = B.LAST_UPDATE_DATE
       WHERE CPS.SOURCE_CODE = B.SOURCE_CODE
         AND CPS.EXPENSE_DOC_NUM = B.EXPENSE_DOC_NUM
         AND CPS.SOURCE_ID = B.SOURCE_ID
         AND CPS.PAYMENT_RESULT_STATUS = 'SUCCESS';
      L_UPD := L_UPD + SQL%ROWCOUNT;
   END LOOP;

   -- 5. 恢复行数必须为 8，否则整体回滚
   IF L_UPD <> 8 THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099, 'Restore rowcount mismatch: ' || L_UPD || ' (expect 8), rolled back');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('ROLLBACK DONE, restored rows=' || L_UPD);
END;
/

EXIT;
