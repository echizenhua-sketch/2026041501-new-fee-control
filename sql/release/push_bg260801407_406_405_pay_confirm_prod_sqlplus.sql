--===============================================================================
-- Program Name:   push_bg260801407_406_405_pay_confirm_prod_sqlplus.sql
-- Author      :   liguanhua
-- Created     :   2026-09-16
-- Purpose     :   独立回传 BG260801407、BG260801406、BG260801405 付款状态至费控系统
-- Parameters  :   无
-- Return      :   无
-- Description :   
--   背景：
--     1. 前期发票付款申请 BG260801407、BG260801406、BG260801405 关联到票支付发票
--        BG260702586、BG260702557。
--     2. 标准并发程序 CUXDOCHECSYNCPAYMENTCONFIRM 的游标含有防重复推送约束：
--        NVL(CPS2.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS'。
--        当单据已置 SUCCESS 时，标准并发程序不再重复捕获推送。
--     3. 本脚本参考回传程序逻辑，通过独立自治过程 APPS.CUX_HEC_PAY_CONFIRM_FORCE
--        直接组装 JSON 报文并调用中台接口 CUX_ERP_2_HEC_PUB.SEND_HTTP_POST4，
--        实现对这 3 笔单据的精准独立回传，并记录日志与核验结果。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-16   liguanhua         Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 300;
SET PAGESIZE 200;
SET FEEDBACK ON;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK;

PROMPT ============================================================
PROMPT FORCE PUSH PAYMENT CONFIRM TO HEC: BG260801407 / 406 / 405
PROMPT Target: PROD via TO_EBS_PROD_APPS DBLink
PROMPT ============================================================

-- 0. 目标门校验：确认连接目标为 PROD
DECLARE
    L_GLOBAL_NAME VARCHAR2(4000);
    L_DB_NAME     VARCHAR2(100);
BEGIN
    SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
    SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
    IF L_GLOBAL_NAME NOT LIKE 'PROD%' OR L_DB_NAME <> 'PRODCDB' THEN
        RAISE_APPLICATION_ERROR(-20099,
            '目标门校验失败！当前 GLOBAL_NAME=' || L_GLOBAL_NAME || '，DB=' || L_DB_NAME || '，非 PROD 环境，终止执行！');
    END IF;
    DBMS_OUTPUT.PUT_LINE('目标门校验通过：' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
END;
/

-- 1. 执行前状态核查
PROMPT
PROMPT ---- 1. 执行前 CPS 接口表状态 ----
SELECT CPS.INTERFACE_ID,
       CPS.EXPENSE_DOC_NUM,
       CPS.ATTRIBUTE3 BIZ_CODE,
       CPS.FROZEN_FLAG,
       CPS.APS_PAYMENT_NUM,
       CPS.INT_STATUS,
       CPS.PAYMENT_RESULT_STATUS,
       SUBSTR(CPS.PAYMENT_RESULT_MESSAGE, 1, 60) RESULT_MSG_PART,
       TO_CHAR(CPS.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.ATTRIBUTE3 IN ('BG260801407', 'BG260801406', 'BG260801405')
    OR CPS.EXPENSE_DOC_NUM IN ('BG260702586', 'BG260702557')
 ORDER BY CPS.INTERFACE_ID;

-- 2. 独立调用接口回传
PROMPT
PROMPT ---- 2. 逐笔调用独立回传接口 ----
DECLARE
    TYPE T_DOC_LIST IS TABLE OF VARCHAR2(50);
    L_DOCS T_DOC_LIST := T_DOC_LIST('BG260801407', 'BG260801406', 'BG260801405');
    L_STATUS VARCHAR2(10);
    L_MSG    VARCHAR2(4000);
BEGIN
    FOR I IN 1..L_DOCS.COUNT LOOP
        DBMS_OUTPUT.PUT_LINE('>>> 开始独立回传单据: ' || L_DOCS(I));
        APPS.CUX_HEC_PAY_CONFIRM_FORCE@TO_EBS_PROD_APPS(
            P_BIZ_CODE      => L_DOCS(I),
            X_RETURN_STATUS => L_STATUS,
            X_RETURN_MSG    => L_MSG
        );
        DBMS_OUTPUT.PUT_LINE('<<< 回传结果 [' || L_DOCS(I) || ']: STATUS=' || L_STATUS);
        DBMS_OUTPUT.PUT_LINE('    响应信息: ' || SUBSTR(L_MSG, 1, 300));
    END LOOP;
END;
/

-- 3. 执行后状态核查
PROMPT
PROMPT ---- 3. 执行后 CPS 接口表状态 ----
SELECT CPS.INTERFACE_ID,
       CPS.EXPENSE_DOC_NUM,
       CPS.ATTRIBUTE3 BIZ_CODE,
       CPS.FROZEN_FLAG,
       CPS.APS_PAYMENT_NUM,
       CPS.INT_STATUS,
       CPS.PAYMENT_RESULT_STATUS,
       SUBSTR(CPS.PAYMENT_RESULT_MESSAGE, 1, 60) RESULT_MSG_PART,
       TO_CHAR(CPS.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.ATTRIBUTE3 IN ('BG260801407', 'BG260801406', 'BG260801405')
    OR CPS.EXPENSE_DOC_NUM IN ('BG260702586', 'BG260702557')
 ORDER BY CPS.INTERFACE_ID;

PROMPT
PROMPT ============================================================
PROMPT 独立回传脚本执行完成！
PROMPT ============================================================
EXIT;
