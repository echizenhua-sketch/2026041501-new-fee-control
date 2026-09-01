-- CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE 发票取消接口验证脚本（含严格工号校验）
SET SERVEROUTPUT ON SIZE 1000000
SET TIMING ON
SET LINESIZE 200
SET PAGESIZE 1000
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
   V_REQ   CLOB;
   L_RES   CUX_REQUEST_RES_TBL;
BEGIN
   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('1. 测试用例：空报文校验');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => NULL);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20001, '空报文未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 空报文拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('2. 测试用例：必填字段缺失校验（缺失 COMPANY_CODE）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "DATA": [
       {
         "INVOICE_NUMBER": "NON_EXIST_INV_001",
         "EMPLOYEE_NUMBER": "AF000855",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20002, '缺失 COMPANY_CODE 未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 缺失 COMPANY_CODE 拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('3. 测试用例：必填字段缺失校验（缺失 EMPLOYEE_NUMBER）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "NON_EXIST_INV_001",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20003, '缺失 EMPLOYEE_NUMBER 未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 缺失 EMPLOYEE_NUMBER 拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('4. 测试用例：无效工号校验（禁止系统用户兜底，必须直接拦截）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "NON_EXIST_INV_001",
         "EMPLOYEE_NUMBER": "INVALID_EMP_999999",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20004, '无效工号未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 无效工号拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('5. 测试用例：无效公司编码校验');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "INVALID_COMPANY_9999",
         "INVOICE_NUMBER": "NON_EXIST_INV_001",
         "EMPLOYEE_NUMBER": "AF000855",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20005, '无效公司编码未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 无效公司编码拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('6. 测试用例：不存在的发票号校验（单对象模式 + 兼容 emploee_number 拼写）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "company_code": "100",
     "invoice_number": "TEST_NOT_EXIST_INV_20260901",
     "emploee_number": "AF000855",
     "cancel_date": "2026-09-01"
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20006, '不存在的发票未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 不存在的发票拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('7. 全部测试用例校验通过！');
   DBMS_OUTPUT.PUT_LINE('========================================================');
END;
/

EXIT;
