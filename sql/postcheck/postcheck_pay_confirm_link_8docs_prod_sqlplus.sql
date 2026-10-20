--===============================================================================
-- Program Name:   postcheck_pay_confirm_link_8docs_prod_sqlplus.sql
-- Author      :   liguanghua
-- Created     :   2026-10-20
-- Purpose     :   后检 PROD N_HEC 付款确认回传断链 8 笔单据补链与回传状态（只读）
-- Parameters  :   无
-- Return      :   无
-- Description :   检查 8 笔发票付款计划 ATTRIBUTE2 状态、CPS 接口表回传状态与最新并发请求日志。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-10-20   liguanghua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 280;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT Postcheck 8 docs pay-confirm link & status on PROD (read only)
PROMPT ============================================================

-- 1. 目标实例核对
SELECT 'GLOBAL=' || GLOBAL_NAME TARGET_INFO
  FROM GLOBAL_NAME@TO_EBS_PROD_APPS;

PROMPT ---- 1. AP 付款计划 ATTRIBUTE2 状态 ----
-- 1.1 核实 8 笔发票付款计划更新后的 ATTRIBUTE2 与长度
SELECT AI.INVOICE_NUM,
       APS.INVOICE_ID,
       APS.PAYMENT_NUM,
       APS.ATTRIBUTE2,
       LENGTH(APS.ATTRIBUTE2) LEN,
       APS.GROSS_AMOUNT,
       APS.AMOUNT_REMAINING,
       APS.PAYMENT_STATUS_FLAG
  FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
  JOIN AP_INVOICES_ALL@TO_EBS_PROD_APPS AI ON AI.INVOICE_ID = APS.INVOICE_ID
 WHERE APS.INVOICE_ID IN (2441481, 2443460, 2442511, 2438479, 2442568, 2442569, 2440518, 2404518)
 ORDER BY AI.INVOICE_NUM, APS.PAYMENT_NUM;

PROMPT ---- 2. CPS 接口表状态与回写结果 ----
-- 2.1 核查 13 行 CPS 记录回写后的状态、回写信息及金额
SELECT CPS.EXPENSE_DOC_NUM,
       CPS.INTERFACE_ID,
       CPS.SOURCE_ID,
       CPS.ORG_ID,
       CPS.APS_PAYMENT_NUM,
       CPS.INT_STATUS,
       NVL(CPS.PAYMENT_RESULT_STATUS, '<NULL>') PAYMENT_RESULT_STATUS,
       SUBSTR(CPS.PAYMENT_RESULT_MESSAGE, 1, 60) PAYMENT_RESULT_MESSAGE,
       CPS.CURRENT_PAY_AMOUNT,
       CPS.PAYMENT_AMOUNT,
       TO_CHAR(CPS.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE
  FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_CODE = 'N_HEC'
   AND CPS.EXPENSE_DOC_NUM IN ('BG260801914', 'BG260801921', 'BG260802245', 'BS260800164',
                               'BS260800471', 'BS260800478', 'TB260800049', 'BG260701909')
 ORDER BY CPS.EXPENSE_DOC_NUM, CPS.INTERFACE_ID;

PROMPT ---- 3. 最新付款确认并发请求状态 ----
-- 3.1 查询相关并发请求状态
SELECT r.request_id,
       p.concurrent_program_name,
       r.phase_code,
       r.status_code,
       r.argument_text,
       TO_CHAR(r.actual_start_date, 'YYYY-MM-DD HH24:MI:SS') AS act_start,
       TO_CHAR(r.actual_completion_date, 'YYYY-MM-DD HH24:MI:SS') AS act_end,
       r.completion_text
  FROM fnd_concurrent_requests@TO_EBS_PROD_APPS r
  JOIN fnd_concurrent_programs@TO_EBS_PROD_APPS p ON r.concurrent_program_id = p.concurrent_program_id
 WHERE p.concurrent_program_name = 'CUXDOCHECSYNCPAYMENTCONFIRM'
   AND r.actual_start_date >= TRUNC(SYSDATE)
 ORDER BY r.request_id DESC;

PROMPT ---- 4. 回传游标剩余候选数（回传成功后预期为 0） ----
-- 4.1 确认这 8 笔单据是否已全部完成回传闭环
SELECT NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) BUSINESS_CODE,
       COUNT(*) CANDIDATE_CNT
  FROM AP_INVOICES_ALL@TO_EBS_PROD_APPS          AI,
       AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS,
       AP_INVOICE_PAYMENTS_ALL@TO_EBS_PROD_APPS  AIP,
       AP_CHECKS_ALL@TO_EBS_PROD_APPS            AC,
       HR_OPERATING_UNITS@TO_EBS_PROD_APPS       HOU,
       FND_USER@TO_EBS_PROD_APPS                 FU,
       PER_ALL_PEOPLE_F@TO_EBS_PROD_APPS         PF,
       CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS    CPS
 WHERE AI.INVOICE_ID = APS.INVOICE_ID
   AND AI.INVOICE_ID = AIP.INVOICE_ID
   AND APS.PAYMENT_NUM = AIP.PAYMENT_NUM
   AND AIP.CHECK_ID = AC.CHECK_ID
   AND NVL(AI.INVOICE_TYPE_LOOKUP_CODE, '#') <> 'CREDIT'
   AND NVL(AC.STATUS_LOOKUP_CODE, 'VOIDED') = 'NEGOTIABLE'
   AND AI.ORG_ID = HOU.ORGANIZATION_ID
   AND AC.CREATED_BY = FU.USER_ID
   AND FU.EMPLOYEE_ID = PF.PERSON_ID(+)
   AND TRUNC(SYSDATE) BETWEEN PF.EFFECTIVE_START_DATE(+) AND PF.EFFECTIVE_END_DATE(+)
   AND ((CPS.APS_PAYMENT_NUM IS NOT NULL
         AND APS.PAYMENT_NUM = CPS.APS_PAYMENT_NUM)
     OR (CPS.APS_PAYMENT_NUM IS NULL
         AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
          OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
          OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
          OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID)))
   AND NVL(CPS.FROZEN_FLAG, 'N') <> 'Y'
   AND CPS.SOURCE_CODE = 'N_HEC'
   AND AI.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
   AND CPS.ORG_ID = HOU.SHORT_CODE
   AND NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) IN ('BG260801914', 'BG260801921', 'BG260802245', 'BS260800164',
                                                   'BS260800471', 'BS260800478', 'TB260800049', 'BG260701909')
 GROUP BY NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM),
          PF.ATTRIBUTE2,
          HOU.SHORT_CODE,
          AI.INVOICE_NUM,
          AI.INVOICE_TYPE_LOOKUP_CODE,
          AI.ATTRIBUTE12,
          AI.INVOICE_DATE
HAVING ROUND(SUM(AIP.AMOUNT) / NULLIF(COUNT(DISTINCT CPS.INTERFACE_ID), 0), 2) <>
       ROUND(SUM(NVL(CPS.CURRENT_PAY_AMOUNT, 0)) / NULLIF(COUNT(DISTINCT AIP.INVOICE_PAYMENT_ID), 0), 2);

EXIT;
