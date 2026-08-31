--===============================================================================
-- Program Name:   precheck_bg260802322_pay_confirm_link_prod_sqlplus.sql
-- Author      :   echizen_hua
-- Created     :   2026-08-31
-- Purpose     :   预检 PROD N_HEC 单据 BG260802322 付款确认回传断链状态（只读）
-- Parameters  :   无
-- Return      :   无
-- Description :   检查发票 2442531、付款计划、支票及 CUX_PAYMENT_SCHEDULES 接口表状态，
--                 确认当前 APS.ATTRIBUTE2 为 NULL 且满足补链前置条件。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-08-31   echizen_hua       Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED;
SET LINESIZE 260;
SET PAGESIZE 200;
SET VERIFY OFF;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT Precheck BG260802322 pay-confirm link (read only)
PROMPT ============================================================

SELECT 'GLOBAL=' || GLOBAL_NAME TARGET_INFO
  FROM GLOBAL_NAME@TO_EBS_PROD_APPS;

PROMPT ---- 1. CPS 接口表状态 ----
SELECT CPS.INTERFACE_ID,
       CPS.SOURCE_ID,
       CPS.SOURCE_CODE,
       CPS.EXPENSE_DOC_NUM,
       CPS.ORG_ID,
       CPS.APS_PAYMENT_NUM,
       CPS.INT_STATUS,
       CPS.INT_MES,
       NVL(CPS.PAYMENT_RESULT_STATUS, '<NULL>') PAYMENT_RESULT_STATUS,
       CPS.CURRENT_PAY_AMOUNT,
       CPS.PAYMENT_AMOUNT,
       CPS.GROSS_AMOUNT
  FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
 WHERE CPS.SOURCE_ID = '286520'
    OR CPS.EXPENSE_DOC_NUM = 'BG260802322';

PROMPT ---- 2. AP 发票 / 付款计划 / 支票 ----
SELECT AI.INVOICE_ID,
       AI.INVOICE_NUM,
       AI.INVOICE_TYPE_LOOKUP_CODE,
       AI.INVOICE_AMOUNT,
       AI.AMOUNT_PAID,
       AI.PAYMENT_STATUS_FLAG INV_PAID,
       APS.PAYMENT_NUM,
       NVL(APS.ATTRIBUTE2, '<NULL>') ATTRIBUTE2,
       APS.GROSS_AMOUNT,
       APS.AMOUNT_REMAINING,
       AIP.AMOUNT PAY_AMOUNT,
       AC.CHECK_ID,
       AC.CHECK_NUMBER,
       AC.STATUS_LOOKUP_CODE,
       TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD') CHECK_DATE
  FROM AP_INVOICES_ALL@TO_EBS_PROD_APPS AI
  JOIN AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
    ON APS.INVOICE_ID = AI.INVOICE_ID
  LEFT JOIN AP_INVOICE_PAYMENTS_ALL@TO_EBS_PROD_APPS AIP
    ON AIP.INVOICE_ID = APS.INVOICE_ID
   AND AIP.PAYMENT_NUM = APS.PAYMENT_NUM
  LEFT JOIN AP_CHECKS_ALL@TO_EBS_PROD_APPS AC
    ON AC.CHECK_ID = AIP.CHECK_ID
 WHERE AI.INVOICE_ID = 2442531
    OR AI.INVOICE_NUM = 'BG260802322';

PROMPT ---- 3. 回传游标命中情况（修复前预期为 0） ----
SELECT COUNT(*) CANDIDATE_CNT
  FROM (
        SELECT 1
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
           AND CPS.SOURCE_CODE = 'N_HEC'
           AND AI.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
           AND CPS.ORG_ID = HOU.SHORT_CODE
           AND AI.INVOICE_NUM = 'BG260802322'
         GROUP BY NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM),
                  PF.ATTRIBUTE2,
                  HOU.SHORT_CODE,
                  CASE WHEN NVL(AI.ATTRIBUTE12, '0') = '1' THEN '1' ELSE '0' END,
                  AI.INVOICE_DATE,
                  CASE
                     WHEN AI.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND
                          NVL(TRIM(AI.ATTRIBUTE12), '#') = '0' THEN
                      'PREPAYMENT'
                     ELSE
                      'NOPREPAYMENT'
                  END
        HAVING ROUND(SUM(AIP.AMOUNT) / NULLIF(COUNT(DISTINCT CPS.INTERFACE_ID), 0), 2) <>
               ROUND(SUM(NVL(CPS.CURRENT_PAY_AMOUNT, 0)) / NULLIF(COUNT(DISTINCT AIP.INVOICE_PAYMENT_ID), 0), 2)
       );

EXIT;
