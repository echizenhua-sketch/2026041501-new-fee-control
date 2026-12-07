/*===============================================================
  View Name   :   CUX_ERP_CREDIT_ZERO_PAY_V
  Author      :   echizen_hua
  Created     :   2026-12-07
  Purpose     :   ERP计提费用反冲发票0金额虚拟支付监控查询视图
  Description :
                 关联控制日志表 CUX_ERP_CREDIT_ZERO_PAY_LOG、业务实体、供应商与
                 AP 付款头，供财务与运维按公司编码、发票号、执行状态、自动建户标识
                 及付款作废状态进行日常核对与异常排查。

  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-12-07   echizen_hua       Creation（按 V1.2 定稿设计落地）
===============================================================*/

CREATE OR REPLACE VIEW APPS.CUX_ERP_CREDIT_ZERO_PAY_V AS
SELECT L.LOG_ID,
       L.ORG_ID,
       L.COMPANY_CODE,
       HOU.NAME                                                    AS OU_NAME,
       L.SET_OF_BOOKS_ID,
       L.CREDIT_INVOICE_ID,
       L.CREDIT_INVOICE_NUM,
       L.CREDIT_INVOICE_TYPE,
       L.CREDIT_GL_DATE,
       L.POS_INVOICE_ID,
       L.POS_INVOICE_NUM,
       L.POS_INVOICE_TYPE,
       L.POS_GL_DATE,
       L.VENDOR_ID,
       PV.SEGMENT1                                                 AS VENDOR_NUMBER,
       PV.VENDOR_NAME,
       L.VENDOR_SITE_ID,
       L.CURRENCY_CODE,
       L.OFFSET_AMOUNT,
       L.PAYMENT_DATE,
       L.BANK_ACCOUNT_ID,
       L.BANK_ACCOUNT_NAME,
       L.AUTO_CREATED_BANK_FLAG,
       L.AUTO_CREATED_BANK_MSG,
       L.CHECK_ID,
       L.CHECK_NUMBER,
       L.DOC_SEQUENCE_VALUE,
       AC.STATUS_LOOKUP_CODE                                       AS CHECK_STATUS,
       AC.VOID_DATE                                                AS CHECK_VOID_DATE,
       L.PROCESS_STATUS,
       DECODE(L.PROCESS_STATUS,
              'S', '成功',
              'E', '失败',
              'LOCK_SKIP', '锁忙跳过',
              L.PROCESS_STATUS)                                    AS PROCESS_STATUS_DESC,
       L.PROCESS_MESSAGE,
       L.RETRY_COUNT,
       L.LAST_REQUEST_ID,
       L.CREATION_DATE,
       L.LAST_UPDATE_DATE
  FROM APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG L,
       HR_OPERATING_UNITS               HOU,
       PO_VENDORS                       PV,
       AP_CHECKS_ALL                    AC
 WHERE L.ORG_ID    = HOU.ORGANIZATION_ID(+)
   AND L.VENDOR_ID = PV.VENDOR_ID(+)
   AND L.CHECK_ID  = AC.CHECK_ID(+);
/

COMMENT ON TABLE APPS.CUX_ERP_CREDIT_ZERO_PAY_V IS 'ERP计提费用反冲发票0金额虚拟支付监控查询视图';
