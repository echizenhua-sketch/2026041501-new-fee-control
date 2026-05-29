-- 测试：xlsx H列=不传 字段全部不传，验证 RECEIVE_PREPAY_INVOICE 接收到生成 AP 发票全流程
SET SERVEROUTPUT ON SIZE 1000000
SET TIMING ON
SET LINESIZE 200
SET PAGESIZE 1000

DECLARE
   V_REQ CLOB;
   L_RES CUX_REQUEST_RES_TBL;
BEGIN
   V_REQ := '{
     "CHECK_REQUEST_NUMBER": "TEST-PREPAY-202605281301",
     "PAYMENT_TYPE": "AP",
     "VENDOR_CODE": "100165",
     "VENDOR_NAME": "汕头市澄海区迪铭玩具工艺有限公司",
     "VENDOR_SITE_ID": 7567,
     "VENDOR_ADDRESS": "迪铭",
     "AMOUNT": 1000,
     "CURRENCY_CODE": "CNY",
     "GL_DATE": "2026-05-15",
     "REMARK": "H列不传字段全流程测试",
     "ORG_ID": 101,
     "ATTRIBUTE1": "汕头市澄海区迪铭玩具工艺有限公司",
     "ATTRIBUTE4": "62226666999988887777",
     "ATTRIBUTE7": "Corporate",
     "ATTRIBUTE9": "700101",
     "ATTRIBUTE10": "INTERFACE",
     "ATTRIBUTE12": "1",
     "ATTRIBUTE17": "4078",
     "ATTRIBUTE18": "627871",
     "ERP_USER_ID": 10008932,
     "OPP_ACCOUNT_NAME": "测试支行",
     "OPP_ACCOUNT_BANK": "313584008146",
     "ACCOUNT_FLAG": "1",
     "SOURCE_ID": "20260528130001",
     "SOURCE": "N_HEC",
     "LINE": [
       {
         "PAYMENT_NUM": 1,
         "AMOUNT": 1000,
         "VENDOR_ID": 1005,
         "REMARK": "H列不传测试-第1行",
         "ORG_ID": 101
       }
     ]
   }';

   L_RES := CUX_DOC_HEC_PCK.RECEIVE_PREPAY_INVOICE(P_REQUEST_DATA => V_REQ);

   FOR I IN 1 .. L_RES.COUNT LOOP
      DBMS_OUTPUT.PUT_LINE('Result[' || I || ']: STATUS=' || L_RES(I).RETURN_STATUS ||
                           ', DATA=' || DBMS_LOB.SUBSTR(L_RES(I).RETURN_DATA, 500, 1));
   END LOOP;
   COMMIT;
END;
/

EXIT;
