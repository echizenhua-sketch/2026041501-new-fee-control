-- CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE 发票取消接口验证脚本（含接口表持久化断言）
SET SERVEROUTPUT ON SIZE 1000000
SET TIMING ON
SET LINESIZE 200
SET PAGESIZE 1000
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
   V_REQ        CLOB;
   L_RES        CUX_REQUEST_RES_TBL;
   L_LOG_COUNT  NUMBER;
   L_LAST_STATUS VARCHAR2(30);
   L_LAST_MES   VARCHAR2(4000);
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
         "INVOICE_NUMBER": "TEST_INV_NO_COMP_001",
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

   -- 校验接口表是否成功记录该条失败数据
   SELECT COUNT(*), MAX(INT_STATUS), MAX(INT_MES)
     INTO L_LOG_COUNT, L_LAST_STATUS, L_LAST_MES
     FROM APPS.CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NO_COMP_001';

   IF L_LOG_COUNT = 0 OR L_LAST_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-200021, '接口表未正确记录缺失 COMPANY_CODE 的失败数据！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 接口表成功持久化记录失败数据，INT_STATUS=' || L_LAST_STATUS || '，INT_MES=' || L_LAST_MES);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('3. 测试用例：必填字段缺失校验（缺失 EMPLOYEE_NUMBER）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_NO_EMP_002",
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

   -- 校验接口表是否成功记录
   SELECT COUNT(*), MAX(INT_STATUS), MAX(INT_MES)
     INTO L_LOG_COUNT, L_LAST_STATUS, L_LAST_MES
     FROM APPS.CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NO_EMP_002';

   IF L_LOG_COUNT = 0 OR L_LAST_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-200031, '接口表未正确记录缺失 EMPLOYEE_NUMBER 的失败数据！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 接口表成功持久化记录失败数据，INT_STATUS=' || L_LAST_STATUS || '，INT_MES=' || L_LAST_MES);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('4. 测试用例：无效工号校验（禁止系统用户兜底，必须直接拦截并落表）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_INVALID_EMP_003",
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

   -- 校验接口表是否成功记录
   SELECT COUNT(*), MAX(INT_STATUS), MAX(INT_MES)
     INTO L_LOG_COUNT, L_LAST_STATUS, L_LAST_MES
     FROM APPS.CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_INVALID_EMP_003';

   IF L_LOG_COUNT = 0 OR L_LAST_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-200041, '接口表未正确记录无效工号的失败数据！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 接口表成功持久化记录失败数据，INT_STATUS=' || L_LAST_STATUS || '，INT_MES=' || L_LAST_MES);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('5. 测试用例：不存在的发票号校验（单对象模式 + 兼容 emploee_number 拼写）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   V_REQ := '{
     "company_code": "100",
     "invoice_number": "TEST_NOT_EXIST_INV_LOG_004",
     "emploee_number": "AF000855",
     "cancel_date": "2026-08-31"
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20005, '不存在的发票未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 不存在的发票拦截成功，消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表是否成功记录
   SELECT COUNT(*), MAX(INT_STATUS), MAX(INT_MES)
     INTO L_LOG_COUNT, L_LAST_STATUS, L_LAST_MES
     FROM APPS.CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_NOT_EXIST_INV_LOG_004';

   IF L_LOG_COUNT = 0 OR L_LAST_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-200051, '接口表未正确记录发票不存在的失败数据！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 接口表成功持久化记录失败数据，INT_STATUS=' || L_LAST_STATUS || '，INT_MES=' || L_LAST_MES);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('6. 全部测试用例与接口表持久化断言校验通过！');
   DBMS_OUTPUT.PUT_LINE('========================================================');
END;
/

EXIT;
