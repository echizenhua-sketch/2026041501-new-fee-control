SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
SET VERIFY OFF;

PROMPT ============================================================
PROMPT 基于已成功样本复制中间表测试数据
PROMPT 用途:
PROMPT 1. 复制预付款发票中间表头/行
PROMPT 2. 复制应付发票中间表头/行
PROMPT 3. 将新单据状态置为 NEW，便于重新调用处理包
PROMPT
PROMPT 注意:
PROMPT - 本脚本会真实写入 EMSTOERP 中间表并 COMMIT
PROMPT - 不直接修改 AP 正式单据
PROMPT - 需要手工调整新单号，避免和已存在 AP 发票号冲突
PROMPT ============================================================

DEFINE P_NEW_PREPAY_NO = '&1'
DEFINE P_NEW_PREPAY_EMS_CHECK_ID = '&2'
DEFINE P_NEW_PREPAY_SOURCE_ID = '&3'
DEFINE P_NEW_PREPAY_SOURCE_LINE_ID = '&4'
DEFINE P_NEW_REIMB_NO = '&5'
DEFINE P_NEW_REIMB_EMS_INVOICE_ID = '&6'
DEFINE P_NEW_REIMB_SOURCE_ID = '&7'
DEFINE P_NEW_REIMB_SOURCE_LINE_ID1 = '&8'
DEFINE P_NEW_REIMB_SOURCE_LINE_ID2 = '&9'

DECLARE
   L_NEW_CHECK_REQUEST_ID      NUMBER;
   L_NEW_REIMB_INTERFACE_ID    NUMBER;
   L_NEW_REIMB_LINE_ID_1       NUMBER;
   L_NEW_REIMB_LINE_ID_2       NUMBER;
   L_NEXT_CHECK_LINE_IFACE_ID  NUMBER;
BEGIN
   DBMS_OUTPUT.PUT_LINE('开始复制预付款发票中间表样本...');

   SELECT EMSTOERP.CUX_CHECKS_REQUEST_H_S.NEXTVAL
     INTO L_NEW_CHECK_REQUEST_ID
     FROM DUAL;

   SELECT NVL(MAX(L.INTERFACE_ID), 0) + 1
     INTO L_NEXT_CHECK_LINE_IFACE_ID
     FROM EMSTOERP.CUX_CHECKS_REQUEST_L L;

   INSERT INTO EMSTOERP.CUX_CHECKS_REQUEST_H
      (CHECK_REQUEST_ID,
       CHECK_REQUEST_NUMBER,
       PAYMENT_TYPE,
       PAYMENT_TYPE_DESC,
       CHECK_ID,
       CHECK_NUMBER,
       EXPORT_FLAG,
       MODULE_FLAG,
       VENDOR_ID,
       VENDOR_CODE,
       VENDOR_NAME,
       VENDOR_SITE_ID,
       VENDOR_ADDRESS,
       AMOUNT,
       CURRENCY_CODE,
       CHECK_DATE,
       GL_DATE,
       INVOICE_NUM,
       STATUS,
       REMARK,
       ORG_ID,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       ATTRIBUTE_CATEGORY,
       ATTRIBUTE1,
       ATTRIBUTE2,
       ATTRIBUTE3,
       ATTRIBUTE4,
       ATTRIBUTE5,
       ATTRIBUTE6,
       ATTRIBUTE7,
       ATTRIBUTE8,
       ATTRIBUTE9,
       ATTRIBUTE10,
       ATTRIBUTE11,
       ATTRIBUTE12,
       ATTRIBUTE13,
       ATTRIBUTE14,
       ATTRIBUTE15,
       OPP_NAME,
       OPP_ACCOUNT_CODE,
       ERP_BANK_PARTY_ID,
       ERP_BRANCH_PARTY_ID,
       ERP_USER_ID,
       OPP_ACCOUNT_NAME,
       OPP_ACCOUNT_BANK,
       OPP_PROVINCE,
       OPP_CITY,
       ACCOUNT_FLAG,
       INTERFACE_ID,
       PROXY_USER,
       EMS_CHECK_ID,
       EMS_CHECK_NUM,
       INT_STATUS,
       INT_MES,
       INT_CODE,
       ATTRIBUTE17,
       ATTRIBUTE18,
       ATTRIBUTE16,
       SOURCE,
       SOURCE_ID,
       OBJECT_VERSION_NUMBER,
       REQUEST_ID)
   SELECT L_NEW_CHECK_REQUEST_ID,
          '&P_NEW_PREPAY_NO',
          H.PAYMENT_TYPE,
          H.PAYMENT_TYPE_DESC,
          H.CHECK_ID,
          H.CHECK_NUMBER,
          H.EXPORT_FLAG,
          H.MODULE_FLAG,
          H.VENDOR_ID,
          H.VENDOR_CODE,
          H.VENDOR_NAME,
          H.VENDOR_SITE_ID,
          H.VENDOR_ADDRESS,
          H.AMOUNT,
          H.CURRENCY_CODE,
          TRUNC(SYSDATE),
          TRUNC(SYSDATE),
          '&P_NEW_PREPAY_NO',
          H.STATUS,
          H.REMARK,
          H.ORG_ID,
          H.CREATED_BY,
          SYSDATE,
          H.LAST_UPDATED_BY,
          SYSDATE,
          H.ATTRIBUTE_CATEGORY,
          H.ATTRIBUTE1,
          H.ATTRIBUTE2,
          H.ATTRIBUTE3,
          H.ATTRIBUTE4,
          H.ATTRIBUTE5,
          H.ATTRIBUTE6,
          H.ATTRIBUTE7,
          H.ATTRIBUTE8,
          H.ATTRIBUTE9,
          H.ATTRIBUTE10,
          H.ATTRIBUTE11,
          H.ATTRIBUTE12,
          H.ATTRIBUTE13,
          H.ATTRIBUTE14,
          H.ATTRIBUTE15,
          H.OPP_NAME,
          H.OPP_ACCOUNT_CODE,
          H.ERP_BANK_PARTY_ID,
          H.ERP_BRANCH_PARTY_ID,
          H.ERP_USER_ID,
          H.OPP_ACCOUNT_NAME,
          H.OPP_ACCOUNT_BANK,
          H.OPP_PROVINCE,
          H.OPP_CITY,
          H.ACCOUNT_FLAG,
          H.INTERFACE_ID,
          H.PROXY_USER,
          TO_NUMBER('&P_NEW_PREPAY_EMS_CHECK_ID'),
          '&P_NEW_PREPAY_NO',
          'NEW',
          NULL,
          NULL,
          H.ATTRIBUTE17,
          H.ATTRIBUTE18,
          H.ATTRIBUTE16,
          H.SOURCE,
          '&P_NEW_PREPAY_SOURCE_ID',
          1,
          NULL
     FROM EMSTOERP.CUX_CHECKS_REQUEST_H H
    WHERE H.CHECK_REQUEST_ID = 77848;

   INSERT INTO EMSTOERP.CUX_CHECKS_REQUEST_L
      (CHECK_REQUEST_ID,
       INVOICE_ID,
       INVOICE_NUM,
       PAYMENT_NUM,
       AMOUNT,
       PAYMENT_AMOUNT,
       VENDOR_ID,
       REMARK,
       ORG_ID,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       ATTRIBUTE_CATEGORY,
       ATTRIBUTE1,
       ATTRIBUTE2,
       ATTRIBUTE3,
       ATTRIBUTE4,
       ATTRIBUTE5,
       ATTRIBUTE6,
       ATTRIBUTE7,
       ATTRIBUTE8,
       ATTRIBUTE9,
       ATTRIBUTE10,
       ATTRIBUTE11,
       ATTRIBUTE12,
       ATTRIBUTE13,
       ATTRIBUTE14,
       ATTRIBUTE15,
       VENDOR_SITE_ID,
       ERP_BATCH_NAME,
       DETAIL_BUDGET_ITEM,
       PROCESS_STATUS,
       INTERFACE_ID,
       SOURCE_LINE_ID)
   SELECT L_NEW_CHECK_REQUEST_ID,
          L.INVOICE_ID,
          '&P_NEW_PREPAY_NO',
          L.PAYMENT_NUM,
          L.AMOUNT,
          L.PAYMENT_AMOUNT,
          L.VENDOR_ID,
          L.REMARK,
          L.ORG_ID,
          L.CREATED_BY,
          SYSDATE,
          L.LAST_UPDATED_BY,
          SYSDATE,
          L.ATTRIBUTE_CATEGORY,
          L.ATTRIBUTE1,
          L.ATTRIBUTE2,
          L.ATTRIBUTE3,
          L.ATTRIBUTE4,
          L.ATTRIBUTE5,
          L.ATTRIBUTE6,
          L.ATTRIBUTE7,
          L.ATTRIBUTE8,
          L.ATTRIBUTE9,
          L.ATTRIBUTE10,
          L.ATTRIBUTE11,
          L.ATTRIBUTE12,
          L.ATTRIBUTE13,
          L.ATTRIBUTE14,
          L.ATTRIBUTE15,
          L.VENDOR_SITE_ID,
          L.ERP_BATCH_NAME,
          L.DETAIL_BUDGET_ITEM,
          L.PROCESS_STATUS,
          L_NEXT_CHECK_LINE_IFACE_ID,
          '&P_NEW_PREPAY_SOURCE_LINE_ID'
     FROM EMSTOERP.CUX_CHECKS_REQUEST_L L
    WHERE L.CHECK_REQUEST_ID = 77848;

   DBMS_OUTPUT.PUT_LINE('预付款发票中间表复制完成，NEW_CHECK_REQUEST_ID=' ||
                        L_NEW_CHECK_REQUEST_ID);

   DBMS_OUTPUT.PUT_LINE('开始复制应付发票中间表样本...');

   SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL
     INTO L_NEW_REIMB_INTERFACE_ID
     FROM DUAL;

   SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL
     INTO L_NEW_REIMB_LINE_ID_1
     FROM DUAL;

   SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL
     INTO L_NEW_REIMB_LINE_ID_2
     FROM DUAL;

   INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
      (INVOICE_INTERFACE_ID,
       INVOICE_NUM,
       INVOICE_TYPE_LOOKUP_CODE,
       BATCH_NAME,
       ORG_ID,
       INVOICE_DATE,
       GL_DATE,
       VENDOR_ID,
       VENDOR_NUM,
       VENDOR_NAME,
       VENDOR_SITE_ID,
       VENDOR_SITE_CODE,
       ENTERED_AMOUNT,
       ENTERED_CURRENCY_CODE,
       DESCRIPTION,
       EXCHANGE_RATE,
       EXCHANGE_RATE_TYPE,
       EXCHANGE_DATE,
       TERMS_ID,
       PAYMENT_METHOD_CODE,
       CHARGE_FLAG,
       LOAD_BATCH,
       LAST_UPDATE_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_LOGIN,
       CREATION_DATE,
       CREATED_BY,
       ATTRIBUTE1,
       ATTRIBUTE2,
       ATTRIBUTE3,
       ATTRIBUTE4,
       ATTRIBUTE5,
       ATTRIBUTE6,
       ATTRIBUTE7,
       ATTRIBUTE8,
       ATTRIBUTE9,
       ATTRIBUTE10,
       ATTRIBUTE11,
       ATTRIBUTE12,
       ATTRIBUTE13,
       ATTRIBUTE14,
       ATTRIBUTE15,
       PROXY_USER,
       INTERFACE_ID,
       GROUP_ID,
       EMS_INVOICE_ID,
       EMS_INVOICE_NUM,
       INT_STATUS,
       INT_MES,
       INT_CODE,
       SOURCE,
       OPP_NAME,
       OPP_ACCOUNT_CODE,
       ERP_BANK_PARTY_ID,
       ERP_BRANCH_PARTY_ID,
       ERP_USER_ID,
       OPP_ACCOUNT_NAME,
       OPP_ACCOUNT_BANK,
       OPP_PROVINCE,
       OPP_CITY,
       CAPITAL_MODEL,
       ATTRIBUTE_CATEGORY,
       ATTRIBUTE18,
       ATTRIBUTE19,
       ATTRIBUTE16,
       ATTRIBUTE17,
       SOURCE_ID,
       OBJECT_VERSION_NUMBER,
       REQUEST_ID)
   SELECT L_NEW_REIMB_INTERFACE_ID,
          '&P_NEW_REIMB_NO',
          H.INVOICE_TYPE_LOOKUP_CODE,
          H.BATCH_NAME,
          H.ORG_ID,
          TRUNC(SYSDATE),
          TRUNC(SYSDATE),
          H.VENDOR_ID,
          H.VENDOR_NUM,
          H.VENDOR_NAME,
          H.VENDOR_SITE_ID,
          H.VENDOR_SITE_CODE,
          H.ENTERED_AMOUNT,
          H.ENTERED_CURRENCY_CODE,
          H.DESCRIPTION || '-P0TEST',
          H.EXCHANGE_RATE,
          H.EXCHANGE_RATE_TYPE,
          H.EXCHANGE_DATE,
          H.TERMS_ID,
          H.PAYMENT_METHOD_CODE,
          H.CHARGE_FLAG,
          H.LOAD_BATCH,
          SYSDATE,
          H.LAST_UPDATED_BY,
          H.LAST_UPDATE_LOGIN,
          SYSDATE,
          H.CREATED_BY,
          H.ATTRIBUTE1,
          H.ATTRIBUTE2,
          H.ATTRIBUTE3,
          H.ATTRIBUTE4,
          H.ATTRIBUTE5,
          H.ATTRIBUTE6,
          H.ATTRIBUTE7,
          H.ATTRIBUTE8,
          H.ATTRIBUTE9,
          H.ATTRIBUTE10,
          H.ATTRIBUTE11,
          H.ATTRIBUTE12,
          H.ATTRIBUTE13,
          H.ATTRIBUTE14,
          H.ATTRIBUTE15,
          H.PROXY_USER,
          H.INTERFACE_ID,
          H.GROUP_ID || '_P0',
          TO_NUMBER('&P_NEW_REIMB_EMS_INVOICE_ID'),
          '&P_NEW_REIMB_NO',
          'NEW',
          NULL,
          NULL,
          H.SOURCE,
          H.OPP_NAME,
          H.OPP_ACCOUNT_CODE,
          H.ERP_BANK_PARTY_ID,
          H.ERP_BRANCH_PARTY_ID,
          H.ERP_USER_ID,
          H.OPP_ACCOUNT_NAME,
          H.OPP_ACCOUNT_BANK,
          H.OPP_PROVINCE,
          H.OPP_CITY,
          H.CAPITAL_MODEL,
          H.ATTRIBUTE_CATEGORY,
          H.ATTRIBUTE18,
          H.ATTRIBUTE19,
          H.ATTRIBUTE16,
          H.ATTRIBUTE17,
          '&P_NEW_REIMB_SOURCE_ID',
          1,
          NULL
     FROM EMSTOERP.CUX_REIMB_INVOICE_H H
    WHERE H.INVOICE_INTERFACE_ID = 269314;

   INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
      (INVOICE_INTERFACE_ID,
       INVOICE_LINE_ID,
       LINE_NUMBER,
       DESCRIPTION,
       ENTERED_AMOUNT,
       LAST_UPDATE_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_LOGIN,
       CREATION_DATE,
       CREATED_BY,
       ATTRIBUTE1,
       ATTRIBUTE2,
       ATTRIBUTE3,
       ATTRIBUTE4,
       ATTRIBUTE5,
       ATTRIBUTE6,
       ATTRIBUTE7,
       ATTRIBUTE8,
       ATTRIBUTE9,
       ATTRIBUTE10,
       ATTRIBUTE11,
       ATTRIBUTE12,
       ATTRIBUTE13,
       ATTRIBUTE14,
       ATTRIBUTE15,
       CODE_COMBINATION_ID,
       SEGMENT1,
       SEGMENT2,
       SEGMENT3,
       SEGMENT4,
       SEGMENT5,
       SEGMENT6,
       SEGMENT7,
       SEGMENT8,
       SEGMENT9,
       SEGMENT10,
       SEGMENT11,
       SEGMENT12,
       SEGMENT13,
       SEGMENT14,
       SEGMENT15,
       SOURCE_LINE_ID)
   SELECT L_NEW_REIMB_INTERFACE_ID,
          CASE
             WHEN L.LINE_NUMBER = 10 THEN L_NEW_REIMB_LINE_ID_1
             ELSE L_NEW_REIMB_LINE_ID_2
          END,
          L.LINE_NUMBER,
          L.DESCRIPTION,
          L.ENTERED_AMOUNT,
          SYSDATE,
          L.LAST_UPDATED_BY,
          L.LAST_UPDATE_LOGIN,
          SYSDATE,
          L.CREATED_BY,
          L.ATTRIBUTE1,
          L.ATTRIBUTE2,
          L.ATTRIBUTE3,
          L.ATTRIBUTE4,
          L.ATTRIBUTE5,
          L.ATTRIBUTE6,
          L.ATTRIBUTE7,
          L.ATTRIBUTE8,
          L.ATTRIBUTE9,
          L.ATTRIBUTE10,
          L.ATTRIBUTE11,
          L.ATTRIBUTE12,
          L.ATTRIBUTE13,
          L.ATTRIBUTE14,
          L.ATTRIBUTE15,
          L.CODE_COMBINATION_ID,
          L.SEGMENT1,
          L.SEGMENT2,
          L.SEGMENT3,
          L.SEGMENT4,
          L.SEGMENT5,
          L.SEGMENT6,
          L.SEGMENT7,
          L.SEGMENT8,
          L.SEGMENT9,
          L.SEGMENT10,
          L.SEGMENT11,
          L.SEGMENT12,
          L.SEGMENT13,
          L.SEGMENT14,
          L.SEGMENT15,
          CASE
             WHEN L.LINE_NUMBER = 10 THEN '&P_NEW_REIMB_SOURCE_LINE_ID1'
             ELSE '&P_NEW_REIMB_SOURCE_LINE_ID2'
          END
     FROM EMSTOERP.CUX_REIMB_INVOICE_L L
    WHERE L.INVOICE_INTERFACE_ID = 269314;

   COMMIT;

   DBMS_OUTPUT.PUT_LINE('应付发票中间表复制完成，NEW_INVOICE_INTERFACE_ID=' ||
                        L_NEW_REIMB_INTERFACE_ID);
   DBMS_OUTPUT.PUT_LINE('全部完成。');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('复制测试中间表失败: ' || SQLCODE || '-' || SQLERRM);
      DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
      RAISE;
END;
/

PROMPT ============================================================
PROMPT 样本复制完成，请结合以下脚本执行后续验证:
PROMPT 1. debug_process_prepay_invoice_sqlplus.sql
PROMPT 2. debug_process_reimb_invoice_sqlplus.sql
PROMPT 3. verify_cux_process_doc_hec_pck_p0_sqlplus.sql
PROMPT ============================================================

EXIT;
