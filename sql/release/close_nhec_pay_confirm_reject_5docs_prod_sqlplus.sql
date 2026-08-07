--===============================================================================
-- Program Name:   close_nhec_pay_confirm_reject_5docs_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-07
-- Purpose     :   关闭 PROD 被 HEC 持续终态拒绝的 N_HEC 付款确认 CPS 行 8 条，
--                 停止 CUXDOCHECSYNCPAYMENTCONFIRM（CUX_HEC付款结果回传给费控，
--                 约每 12 分钟一轮）对 5 单 / 7 个 businessCode 的无限重推
-- Parameters  :   无
-- Return      :   无
-- Description :
--   背景：
--     5 单在 ERP 已实际付款并已推送 HEC，HEC 业务侧终态拒绝：
--       AR00000960   1 行  129702-单据不存在
--       BG260700552  2 行  120902-报销单已付款（第 3 行 ATTR3=BG260701016 已 SUCCESS）
--       BG260700555  2 行  120902-报销单已付款（第 3 行 ATTR3=BG260701013 已 SUCCESS）
--       BG260701432  2 行  120902-报销单已付款
--       BG260701739  1 行  120902-报销单已付款
--     SYNC_PAYMENT_CONFIRM 回写只更新 PAYMENT_RESULT_STATUS/MESSAGE，从不写
--     CURRENT_PAY_AMOUNT，因此游标 HAVING（已付<>已回传）恒过；APS.ATTRIBUTE2 链上
--     只要存在非 SUCCESS 行，EXISTS CPS2 即成立，上述单据每轮被重推（现场证据：
--     CPS.LAST_UPDATE_DATE 持续刷新，2026-08-07 17:56/18:08 两轮请求均重推并拒绝）。
--     8 条已经业务人工确认：HEC 侧终态拒绝（已付款/单据不存在），无需再推，置 SUCCESS 关闭。
--   关闭口径（最小变更）：
--     仅置 PAYMENT_RESULT_STATUS ERROR->SUCCESS 并在 PAYMENT_RESULT_MESSAGE 记录
--     人工关闭原因；不动金额、不动 INT_STATUS（8 行均已是 COMPLETED）、不动 OVN。
--     BG260700552/555 共 4 行 OVN=2 系 2026-07-10 请求 244610049 手工修复遗留，
--     非活动锁（回写程序每轮仍正常更新这些行），故不按 OVN 排除。
--   圈定口径（钉死到行）：
--     SOURCE_CODE='N_HEC' AND EXPENSE_DOC_NUM IN (5 单)
--     AND SOURCE_ID IN (176252,22303,23610,22307,23606,78619,78620,67079)
--     AND NVL(PAYMENT_RESULT_STATUS,'ERROR')<>'SUCCESS'
--   安全措施：
--     1) 目标门 GLOBAL_NAME LIKE 'PROD%' 且 V$DATABASE.NAME='PRODCDB'；
--     2) 全量备份到 APPS.CUX_HEC_PS_CLOSEOUT_BAK（复用 2026-08-03 建的备份表，
--        BATCH_ID='20260807_CLOSEOUT_B'，CLOSE_CATEGORY 区分拒绝原因）；
--     3) 断言：5 单非 SUCCESS 总数=8（无游离新行）、圈定行数=8、分类 1+7、
--        备份数=更新数=8，任一不符整体 ROLLBACK；
--     4) 关闭后各单 APS.ATTRIBUTE2 链上全部 SUCCESS，游标 EXISTS CPS2 失败，
--        5 单 / 7 个 businessCode（含寄生单 BG260701013/BG260701016）停止重推。
--   回滚脚本：sql/rollback/rollback_close_nhec_pay_confirm_reject_5docs_prod_sqlplus.sql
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
PROMPT CLOSE PROD: N_HEC pay-confirm rows rejected terminally by HEC
PROMPT Scope: 8 rows / 5 docs (1 x 129702, 7 x 120902)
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

-- 1. 备份表存在性检查（2026-08-03 已建 APPS.CUX_HEC_PS_CLOSEOUT_BAK，此处复用）
DECLARE
   L_CNT NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO L_CNT
     FROM ALL_TABLES@TO_EBS_PROD_APPS
    WHERE OWNER = 'APPS'
      AND TABLE_NAME = 'CUX_HEC_PS_CLOSEOUT_BAK';
   IF L_CNT = 0 THEN
      DBMS_UTILITY.EXEC_DDL_STATEMENT@TO_EBS_PROD_APPS(
         'CREATE TABLE APPS.CUX_HEC_PS_CLOSEOUT_BAK AS ' ||
         'SELECT CAST(NULL AS VARCHAR2(30)) BATCH_ID, ' ||
         'CAST(NULL AS VARCHAR2(30)) CLOSE_CATEGORY, ' ||
         'CAST(NULL AS DATE) CLOSE_DATE, CPS.* ' ||
         'FROM EMSTOERP.CUX_PAYMENT_SCHEDULES CPS WHERE 1=0');
      DBMS_OUTPUT.PUT_LINE('备份表 APPS.CUX_HEC_PS_CLOSEOUT_BAK 创建完成');
   ELSE
      DBMS_OUTPUT.PUT_LINE('备份表 APPS.CUX_HEC_PS_CLOSEOUT_BAK 已存在，复用');
   END IF;
END;
/

-- 2. 备份 + 关闭：同一事务内先备份再更新，多重断言保证条数一致，否则整体回滚
DECLARE
   L_SCOPE     NUMBER;
   L_PIN       NUMBER;
   L_BAK       NUMBER;
   L_UPD       NUMBER;
   L_NOTEXIST  NUMBER;
   L_PAID      NUMBER;
BEGIN
   -- 2.1 全口径计数：5 单非 SUCCESS 总数必须恰为 8，防止存在游离新行漏关
   SELECT COUNT(*)
     INTO L_SCOPE
     FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM IN ('AR00000960','BG260700552','BG260700555','BG260701432','BG260701739')
      AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   IF L_SCOPE <> 8 THEN
      RAISE_APPLICATION_ERROR(-20099,
         '全口径计数异常，预期 8，实际=' || L_SCOPE || '，终止执行');
   END IF;

   -- 2.2 圈定计数：钉死的 8 个 SOURCE_ID 必须全部非 SUCCESS
   SELECT COUNT(*)
     INTO L_PIN
     FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM IN ('AR00000960','BG260700552','BG260700555','BG260701432','BG260701739')
      AND CPS.SOURCE_ID IN (176252, 22303, 23610, 22307, 23606, 78619, 78620, 67079)
      AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   IF L_PIN <> 8 THEN
      RAISE_APPLICATION_ERROR(-20099,
         '圈定计数异常，预期 8，实际=' || L_PIN || '，终止执行');
   END IF;

   -- 2.3 全量备份命中行，CLOSE_CATEGORY 记录拒绝分类，便于追溯与回滚
   INSERT INTO APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
      SELECT '20260807_CLOSEOUT_B' BATCH_ID,
             CASE
                WHEN CPS.EXPENSE_DOC_NUM = 'AR00000960' THEN 'HEC_REJECT_DOC_NOT_EXIST'
                ELSE 'HEC_REJECT_ALREADY_PAID'
             END CLOSE_CATEGORY,
             SYSDATE CLOSE_DATE,
             CPS.*
        FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM IN ('AR00000960','BG260700552','BG260700555','BG260701432','BG260701739')
         AND CPS.SOURCE_ID IN (176252, 22303, 23610, 22307, 23606, 78619, 78620, 67079)
         AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   L_BAK := SQL%ROWCOUNT;

   -- 2.4 分类条数断言：单据不存在 1 条、报销单已付款 7 条，与对账结果一致才允许更新
   SELECT SUM(CASE WHEN CLOSE_CATEGORY = 'HEC_REJECT_DOC_NOT_EXIST' THEN 1 ELSE 0 END),
          SUM(CASE WHEN CLOSE_CATEGORY = 'HEC_REJECT_ALREADY_PAID' THEN 1 ELSE 0 END)
     INTO L_NOTEXIST, L_PAID
     FROM APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
    WHERE BATCH_ID = '20260807_CLOSEOUT_B';
   IF NVL(L_NOTEXIST, 0) <> 1 OR NVL(L_PAID, 0) <> 7 THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '备份分类条数异常，DOC_NOT_EXIST=' || NVL(L_NOTEXIST, 0) ||
         '(预期1)，ALREADY_PAID=' || NVL(L_PAID, 0) || '(预期7)，已回滚');
   END IF;

   -- 2.5 关闭更新：仅翻 PAYMENT_RESULT_STATUS 并写入人工关闭原因，刷新 LAST_UPDATE_DATE
   UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.PAYMENT_RESULT_STATUS = 'SUCCESS',
          CPS.PAYMENT_RESULT_MESSAGE = CASE
             WHEN CPS.EXPENSE_DOC_NUM = 'AR00000960' THEN
              'HEC 129702单据不存在，HEC侧终态拒绝，人工确认关闭 2026-08-07'
             ELSE
              'HEC 120902报销单已付款，HEC侧终态拒绝，人工确认关闭 2026-08-07'
          END,
          CPS.LAST_UPDATE_DATE = SYSDATE
    WHERE CPS.SOURCE_CODE = 'N_HEC'
      AND CPS.EXPENSE_DOC_NUM IN ('AR00000960','BG260700552','BG260700555','BG260701432','BG260701739')
      AND CPS.SOURCE_ID IN (176252, 22303, 23610, 22307, 23606, 78619, 78620, 67079)
      AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
   L_UPD := SQL%ROWCOUNT;

   -- 2.6 备份与更新条数必须一致且等于 8，否则整体回滚
   IF L_BAK <> 8 OR L_UPD <> 8 OR L_BAK <> L_UPD THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '备份/更新条数不一致，BAK=' || L_BAK || '，UPD=' || L_UPD || '（预期均为8），已回滚');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('关闭完成：备份=' || L_BAK || '，更新=' || L_UPD ||
                        '（DOC_NOT_EXIST=' || L_NOTEXIST || '，ALREADY_PAID=' || L_PAID || '）');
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
   AND CPS.SOURCE_ID IN (176252, 22303, 23610, 22307, 23606, 78619, 78620, 67079)
 ORDER BY CPS.EXPENSE_DOC_NUM, CPS.SOURCE_ID;

PROMPT ===== POSTCHECK remaining non-SUCCESS of 5 docs (expect 0) =====
SELECT COUNT(*) REMAIN_NOT_SUCCESS
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM IN ('AR00000960','BG260700552','BG260700555','BG260701432','BG260701739')
   AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';

EXIT;
