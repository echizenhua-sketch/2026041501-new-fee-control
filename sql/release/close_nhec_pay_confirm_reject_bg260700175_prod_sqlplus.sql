--===============================================================================
-- Program Name:   close_nhec_pay_confirm_reject_bg260700175_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-07
-- Purpose     :   关闭 BG260700175 被 HEC 终态拒绝（120902-报销单已付款）的
--                 N_HEC 付款确认 CPS 行 2 条，停止回传程序无限重推
-- Parameters  :   无
-- Return      :   无
-- Description :
--   背景：
--     BG260700175（INVOICE_ID=2405099）补链后于 2026-08-07 18:33 轮
--     （请求 245488031）成功推送 HEC，HEC 业务侧返回终态拒绝：
--       SOURCE_ID=84723 / 84724  120902-报销单已付款（HEC 侧该单已结算）
--     与同日 close_nhec_pay_confirm_reject_5docs_prod_sqlplus.sql 的 5 单同类：
--     推送链路已修复并打通，HEC 侧终态拒绝不可恢复，按用户批准口径置 SUCCESS 关闭。
--   关闭口径（最小变更）：
--     仅置 PAYMENT_RESULT_STATUS ERROR->SUCCESS 并在 PAYMENT_RESULT_MESSAGE 记录
--     人工关闭原因；不动金额、不动 INT_STATUS、不动 OVN。
--   圈定口径（钉死到行）：
--     SOURCE_CODE='N_HEC' AND EXPENSE_DOC_NUM='BG260700175'
--     AND SOURCE_ID IN (84723,84724)
--     AND NVL(PAYMENT_RESULT_STATUS,'ERROR')<>'SUCCESS'
--   安全措施：
--     1) 目标门 GLOBAL_NAME LIKE 'PROD%' 且 V$DATABASE.NAME='PRODCDB'；
--     2) 全量备份到 APPS.CUX_HEC_PS_CLOSEOUT_BAK（BATCH_ID='20260807_CLOSEOUT_C'）；
--     3) 断言：全口径=圈定=备份=更新=2，任一不符整体 ROLLBACK。
--   回滚脚本：sql/rollback/rollback_close_nhec_pay_confirm_reject_bg260700175_prod_sqlplus.sql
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
PROMPT CLOSE PROD: BG260700175 pay-confirm rows rejected by HEC
PROMPT Scope: 2 rows (120902 already paid on HEC side)
PROMPT Rule : PAYMENT_RESULT_STATUS ERROR to SUCCESS only;
PROMPT        no amount / INT_STATUS / OVN changes; full backup first
PROMPT ============================================================

-- 0. 目标门：确认 DBLink 目标为 PROD，防止误操作其它环境
DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);
BEGIN
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL_NAME NOT LIKE 'PROD%' OR L_DB_NAME <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20099,
         '目标门校验失败，GLOBAL_NAME=' || L_GLOBAL_NAME || '，DB=' || L_DB_NAME || '，不是 PROD，终止执行');
   END IF;
   DBMS_OUTPUT.PUT_LINE('目标门校验通过：' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
END;
/

-- 1. 备份 + 关闭：同一事务内先备份再更新，多重断言保证条数一致，否则整体回滚
DECLARE
   L_SCOPE NUMBER;
   L_BAK   NUMBER;
   L_UPD   NUMBER;
BEGIN
   -- 1.1 全口径计数：BG260700175 非 SUCCESS 总数必须恰为 2
   SELECT COUNT(*)
     INTO L_SCOPE
     FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM = 'BG260700175'
      AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   IF L_SCOPE <> 2 THEN
      RAISE_APPLICATION_ERROR(-20099,
         '全口径计数异常，预期 2，实际=' || L_SCOPE || '，终止执行');
   END IF;

   -- 1.2 全量备份命中行，CLOSE_CATEGORY 记录拒绝分类，便于追溯与回滚
   INSERT INTO APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
      SELECT '20260807_CLOSEOUT_C' BATCH_ID,
             'HEC_REJECT_ALREADY_PAID' CLOSE_CATEGORY,
             SYSDATE CLOSE_DATE,
             CPS.*
        FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = 'BG260700175'
         AND CPS.SOURCE_ID IN (84723, 84724)
         AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   L_BAK := SQL%ROWCOUNT;

   -- 1.3 关闭更新：仅翻 PAYMENT_RESULT_STATUS 并写入人工关闭原因，刷新 LAST_UPDATE_DATE
   UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.PAYMENT_RESULT_STATUS  = 'SUCCESS',
          CPS.PAYMENT_RESULT_MESSAGE = 'HEC 120902报销单已付款，HEC侧终态拒绝，人工确认关闭 2026-08-07',
          CPS.LAST_UPDATE_DATE       = SYSDATE
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM = 'BG260700175'
      AND CPS.SOURCE_ID IN (84723, 84724)
      AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   L_UPD := SQL%ROWCOUNT;

   -- 1.4 备份与更新条数必须一致且等于 2，否则整体回滚
   IF L_BAK <> 2 OR L_UPD <> 2 OR L_BAK <> L_UPD THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '备份/更新条数不一致，BAK=' || L_BAK || '，UPD=' || L_UPD || '（预期均为2），已回滚');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('关闭完成：备份=' || L_BAK || '，更新=' || L_UPD);
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '关闭执行异常，已回滚：' || SQLCODE || ' ' || SQLERRM);
END;
/

PROMPT ===== POSTCHECK closed rows =====
SELECT CPS.EXPENSE_DOC_NUM, CPS.SOURCE_ID, CPS.PAYMENT_RESULT_STATUS PRS,
       SUBSTR(CPS.PAYMENT_RESULT_MESSAGE, 1, 60) PRM
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM = 'BG260700175'
 ORDER BY CPS.SOURCE_ID;

PROMPT ===== POSTCHECK remaining non-SUCCESS of doc (expect 0) =====
SELECT COUNT(*) REMAIN_NOT_SUCCESS
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM = 'BG260700175'
   AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';

EXIT;
