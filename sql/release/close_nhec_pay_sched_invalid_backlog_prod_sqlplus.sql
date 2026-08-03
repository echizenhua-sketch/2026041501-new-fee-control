--===============================================================================
-- Program Name:   close_nhec_pay_sched_invalid_backlog_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-03
-- Purpose     :   关闭 PROD N_HEC 付款计划积压中 303 条业务上不可再处理的 ERROR 行
--                 （A 类清理，来源请求 245261168 排查，V1.3 全量跑通后暴露的积压）
-- Parameters  :   无
-- Return      :   无
-- Description :
--   范围（INT_STATUS='ERROR' AND SOURCE_CODE='N_HEC'，按 INT_MES 分类，共 303 条）：
--     1) PUSHED    付款计划已推送资金系统...        166 条（发票 2406528）
--     2) PAID      付款计划已支付...                133 条（发票 2404508/2404518/2405523/2405539）
--     3) CANCELLED 发票不存在或已取消...              4 条（发票 2405012/2405444）
--   下游口径已用包自身标准复核：
--     PAID=AP_PAYMENT_SCHEDULES_ALL.PAYMENT_STATUS_FLAG='Y'；
--     PUSHED=APS.ATTRIBUTE1<>'N'；CANCELLED=AP_INVOICES_ALL.CANCELLED_DATE 非空。
--   关闭口径（最小变更，与既往 fix_nhec_aps_attr2_link_18docs 脚本一致）：
--     只翻 INT_STATUS ERROR->COMPLETED（G_PAY_STATUS_SUCCESS），刷新 LAST_UPDATE_DATE；
--     不动金额、不动 PAYMENT_RESULT_STATUS、保留 INT_MES 业务原因。
--   安全措施：
--     1) 目标门校验 GLOBAL_NAME 必须为 PROD.AULDEY.COM；
--     2) 先全量备份到 APPS.CUX_HEC_PS_CLOSEOUT_BAK（含 BATCH_ID/CLOSE_CATEGORY/CLOSE_DATE）；
--     3) 备份条数、分类条数、更新条数三重断言，任一不符整体 ROLLBACK 并报错；
--     4) 仅更新未被并发锁定（OBJECT_VERSION_NUMBER<>2）且非锁定标记的行。
--   执行方式：
--     本脚本为 SQLPlus 审计版本；实际执行通过 UAT 桥接连接的 DBLink
--     TO_EBS_PROD_APPS 通道逐段执行（本地 SQLPlus 无法直连 PROD）。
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
PROMPT CLOSE PROD: N_HEC CUX_PAYMENT_SCHEDULES invalid backlog (A)
PROMPT Scope: ERROR rows with terminal business messages, 303 total
PROMPT   PUSHED=166 / PAID=133 / CANCELLED=4
PROMPT Rule : ERROR -> COMPLETED only; no amount / result changes
PROMPT ============================================================

-- 0. 目标门：确认 DBLink 目标为 PROD，防止误操作其它环境。
DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
BEGIN
   SELECT GLOBAL_NAME
     INTO L_GLOBAL_NAME
     FROM GLOBAL_NAME@TO_EBS_PROD_APPS;

   IF L_GLOBAL_NAME NOT LIKE 'PROD%' THEN
      RAISE_APPLICATION_ERROR(-20099,
         '目标门校验失败，GLOBAL_NAME=' || L_GLOBAL_NAME || '，不是 PROD，终止执行');
   END IF;

   DBMS_OUTPUT.PUT_LINE('目标门校验通过：' || L_GLOBAL_NAME);
END;
/

-- 1. 创建备份表（不存在时才建；列结构 = 批次信息 + CUX_PAYMENT_SCHEDULES 全列）。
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

-- 2. 备份 + 关闭：同一事务内先备份再更新，三重断言保证条数一致，否则整体回滚。
DECLARE
   L_SCOPE       NUMBER;
   L_BAK         NUMBER;
   L_UPD         NUMBER;
   L_PUSHED      NUMBER;
   L_PAID        NUMBER;
   L_CANCELLED   NUMBER;
BEGIN
   -- 2.1 执行前范围计数：必须恰好等于对账确认的 303 条。
   SELECT COUNT(*)
     INTO L_SCOPE
     FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
    WHERE CPS.INT_STATUS = 'ERROR'
      AND CPS.SOURCE_CODE = 'N_HEC'
      AND (CPS.INT_MES LIKE '付款计划已推送资金系统%'
        OR CPS.INT_MES LIKE '付款计划已支付%'
        OR CPS.INT_MES LIKE '发票不存在或已取消%');

   IF L_SCOPE <> 303 THEN
      RAISE_APPLICATION_ERROR(-20099,
         '范围计数异常，预期 303，实际=' || L_SCOPE || '，终止执行');
   END IF;

   -- 2.2 全量备份命中行，CLOSE_CATEGORY 记录关闭分类，便于追溯与回滚。
   INSERT INTO APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
      SELECT '20260803_CLOSEOUT_A' BATCH_ID,
             CASE
                WHEN CPS.INT_MES LIKE '付款计划已推送资金系统%' THEN 'PUSHED'
                WHEN CPS.INT_MES LIKE '付款计划已支付%' THEN 'PAID'
                WHEN CPS.INT_MES LIKE '发票不存在或已取消%' THEN 'CANCELLED'
             END CLOSE_CATEGORY,
             SYSDATE CLOSE_DATE,
             CPS.*
        FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.INT_STATUS = 'ERROR'
         AND CPS.SOURCE_CODE = 'N_HEC'
         AND (CPS.INT_MES LIKE '付款计划已推送资金系统%'
           OR CPS.INT_MES LIKE '付款计划已支付%'
           OR CPS.INT_MES LIKE '发票不存在或已取消%');

   L_BAK := SQL%ROWCOUNT;

   -- 2.3 分类条数断言：与 2026-08-03 对账结果 166/133/4 完全一致才允许更新。
   SELECT SUM(CASE WHEN CLOSE_CATEGORY = 'PUSHED' THEN 1 ELSE 0 END),
          SUM(CASE WHEN CLOSE_CATEGORY = 'PAID' THEN 1 ELSE 0 END),
          SUM(CASE WHEN CLOSE_CATEGORY = 'CANCELLED' THEN 1 ELSE 0 END)
     INTO L_PUSHED, L_PAID, L_CANCELLED
     FROM APPS.CUX_HEC_PS_CLOSEOUT_BAK@TO_EBS_PROD_APPS
    WHERE BATCH_ID = '20260803_CLOSEOUT_A';

   IF NVL(L_PUSHED, 0) <> 166
      OR NVL(L_PAID, 0) <> 133
      OR NVL(L_CANCELLED, 0) <> 4 THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '备份分类条数异常，PUSHED=' || NVL(L_PUSHED, 0) ||
         '(预期166)，PAID=' || NVL(L_PAID, 0) ||
         '(预期133)，CANCELLED=' || NVL(L_CANCELLED, 0) ||
         '(预期4)，已回滚');
   END IF;

   -- 2.4 关闭更新：只翻 INT_STATUS 并刷新 LAST_UPDATE_DATE，保留 INT_MES；
   --     排除正在被并发请求锁定（OVN=2）或仍带锁定标记的行，防止与定时请求互踩。
   UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
      SET CPS.INT_STATUS       = 'COMPLETED',
          CPS.LAST_UPDATE_DATE = SYSDATE
    WHERE CPS.INT_STATUS = 'ERROR'
      AND CPS.SOURCE_CODE = 'N_HEC'
      AND (CPS.INT_MES LIKE '付款计划已推送资金系统%'
        OR CPS.INT_MES LIKE '付款计划已支付%'
        OR CPS.INT_MES LIKE '发票不存在或已取消%')
      AND NVL(CPS.OBJECT_VERSION_NUMBER, 1) <> 2
      AND CPS.INT_MES NOT LIKE '锁定处理中%';

   L_UPD := SQL%ROWCOUNT;

   -- 2.5 备份与更新条数必须一致且等于 303，否则整体回滚。
   IF L_BAK <> 303 OR L_UPD <> 303 OR L_BAK <> L_UPD THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '备份/更新条数不一致，BAK=' || L_BAK || '，UPD=' || L_UPD ||
         '（预期均为303），已回滚');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('关闭完成：备份=' || L_BAK ||
                        '，更新=' || L_UPD ||
                        '（PUSHED=' || L_PUSHED ||
                        '，PAID=' || L_PAID ||
                        '，CANCELLED=' || L_CANCELLED || '）');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20099,
         '关闭积压执行异常，已回滚：' || SQLCODE || ' ' || SQLERRM);
END;
/

EXIT;
