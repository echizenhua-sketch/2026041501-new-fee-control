-- ===============================================================
-- Script Name : 20260922_rollback_archive_paid_and_cancelled_payment_schedules_prod_sqlplus.sql
-- Purpose     : 回滚PROD环境新费控付款计划存量已支付(56行)与已作废(1行)死锁数据归档状态
-- Author      : liguanhua
-- Created     : 2026-09-22
-- Environment : EBS PROD (PROD.AULDEY.COM / PRODCDB / APPS)
-- Total Rows  : 57 rows
-- ===============================================================

WHENEVER SQLERROR EXIT FAILURE ROLLBACK;

PROMPT [INFO] 开始执行新费控付款计划存量数据归档回滚...

DECLARE
  L_CNT NUMBER;
BEGIN
  SELECT COUNT(1)
    INTO L_CNT
    FROM ALL_TABLES
   WHERE OWNER = 'APPS'
     AND TABLE_NAME = 'CUX_PAY_SCHED_BAK_20260922';

  IF L_CNT = 0 THEN
    RAISE_APPLICATION_ERROR(-20002, '备份表 APPS.CUX_PAY_SCHED_BAK_20260922 不存在，无法执行回滚！');
  END IF;
END;
/

-- 从备份表恢复状态与消息
MERGE INTO CUX_PAYMENT_SCHEDULES T
USING APPS.CUX_PAY_SCHED_BAK_20260922 S
ON (T.INTERFACE_ID = S.INTERFACE_ID)
WHEN MATCHED THEN
  UPDATE SET
    T.INT_STATUS       = S.INT_STATUS,
    T.INT_MES          = S.INT_MES,
    T.LAST_UPDATE_DATE = S.LAST_UPDATE_DATE;

DECLARE
  L_MERGE_COUNT NUMBER := SQL%ROWCOUNT;
BEGIN
  IF L_MERGE_COUNT <> 57 THEN
    ROLLBACK;
    RAISE_APPLICATION_ERROR(-20003, '回滚行数不符：期望 57 行，实际恢复 ' || L_MERGE_COUNT || ' 行，已回滚。');
  END IF;

  DBMS_OUTPUT.PUT_LINE('[SUCCESS] 成功从备份表恢复付款计划记录 ' || L_MERGE_COUNT || ' 行。');
  COMMIT;
END;
/

PROMPT [INFO] 回滚执行完成。
EXIT;
