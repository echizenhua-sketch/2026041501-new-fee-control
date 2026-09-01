SET SERVEROUTPUT ON
SET FEEDBACK OFF
SET TIMING ON

DECLARE
   V_REQ           CLOB;
   L_RES           CUX_REQUEST_RES_TBL;
   L_ERRBUF        VARCHAR2(4000);
   L_RETCODE       VARCHAR2(30);
   L_LOG_COUNT     NUMBER;
   L_LAST_STATUS   VARCHAR2(30);
   L_LAST_MES      VARCHAR2(4000);
BEGIN
   DBMS_OUTPUT.ENABLE(1000000);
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
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NO_COMP_001';
   COMMIT;

   V_REQ := '{
     "DATA": [
       {
         "INVOICE_NUMBER": "TEST_INV_NO_COMP_001",
         "EMPLOYEE_NUMBER": "TEST_EMP_001",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';
   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20002, '缺失 COMPANY_CODE 未被正确拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 缺失 COMPANY_CODE 拦截成功，响应消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表：基础校验失败的数据严禁插入接口表
   SELECT COUNT(*)
     INTO L_LOG_COUNT
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NO_COMP_001';

   IF L_LOG_COUNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20021, '基础校验失败的数据被错误插入了接口表！实际记录数=' || L_LOG_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 基础校验失败的数据未插入接口表 (记录数=0)，符合不落表规则');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('3. 测试用例：异步接入待处理发票（DOC 入站写入 NEW 状态）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER IN ('TEST_INV_ASYNC_EXIST_001', 'TEST_INV_ASYNC_NO_EXIST_002');
   COMMIT;

   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_ASYNC_EXIST_001",
         "EMPLOYEE_NUMBER": "100100",
         "CANCEL_DATE": "2026-09-01"
       },
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_ASYNC_NO_EXIST_002",
         "EMPLOYEE_NUMBER": "100100",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';

   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'S' THEN
      RAISE_APPLICATION_ERROR(-20003, '正常格式单据未能成功异步接入！消息: ' || L_RES(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 正常格式单据成功异步接入，响应消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表中是否产生两条 NEW 状态待处理记录
   SELECT COUNT(*)
     INTO L_LOG_COUNT
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER IN ('TEST_INV_ASYNC_EXIST_001', 'TEST_INV_ASYNC_NO_EXIST_002')
      AND INT_STATUS = 'NEW'
      AND NVL(OBJECT_VERSION_NUMBER, 1) = 1;

   IF L_LOG_COUNT <> 2 THEN
      RAISE_APPLICATION_ERROR(-20004, '接口表未能正确产生两条 NEW 状态记录，实际=' || L_LOG_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 接口表成功落入 2 条 NEW 状态待处理记录');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('4. 测试用例：执行后台异步处理包 CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG.PROCESS_CANCEL_INVOICE(
      ERRBUF         => L_ERRBUF,
      RETCODE        => L_RETCODE,
      P_COMPANY_CODE => '100',
      P_INVOICE_NUM  => NULL);

   DBMS_OUTPUT.PUT_LINE('后台并发程序执行完毕，RETCODE=' || L_RETCODE || '，ERRBUF=' || L_ERRBUF);

   -- 验证不存在发票已被后台处理置为 ERROR
   SELECT COUNT(*), MAX(INT_STATUS), MAX(INT_MES)
     INTO L_LOG_COUNT, L_LAST_STATUS, L_LAST_MES
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_ASYNC_NO_EXIST_002';

   IF L_LOG_COUNT = 0 OR L_LAST_STATUS <> 'ERROR' THEN
      RAISE_APPLICATION_ERROR(-20005, '后台处理包未能将不存在发票正确标记为 ERROR！实际状态=' || L_LAST_STATUS);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 不存在发票已被后台正确置为 ERROR，INT_MES=' || L_LAST_MES);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('5. 测试用例：主调度包 CUX_PROCESS_DOC_HEC_PCK.PROCESS_CANCEL_INVOICE');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   CUX_PROCESS_DOC_HEC_PCK.PROCESS_CANCEL_INVOICE(
      ERRBUF         => L_ERRBUF,
      RETCODE        => L_RETCODE,
      P_COMPANY_CODE => '100',
      P_INVOICE_NUM  => 'TEST_INV_ASYNC_NO_EXIST_002');

   DBMS_OUTPUT.PUT_LINE('主入口并发程序执行完毕，RETCODE=' || L_RETCODE || '，ERRBUF=' || L_ERRBUF);

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('6. 全部异步链路与后台处理包测试通过！');
   DBMS_OUTPUT.PUT_LINE('========================================================');
END;
/
EXIT;
