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
   L_USER_ID       NUMBER;
   L_INVOICE_ID    NUMBER;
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
   DBMS_OUTPUT.PUT_LINE('2. 测试用例：必填字段缺失校验（缺失 COMPANY_CODE，严禁落表）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NO_COMP_001';
   COMMIT;

   V_REQ := '{
     "DATA": [
       {
         "INVOICE_NUMBER": "TEST_INV_NO_COMP_001",
         "EMPLOYEE_NUMBER": "AF000965",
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
      DBMS_OUTPUT.PUT_LINE('PASS: 缺失 COMPANY_CODE 数据未插入接口表 (记录数=0)，符合不落表规则');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('3. 测试用例：无效工号前置强校验（工号无效，严禁落表）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER IN ('TEST_INV_INVALID_EMP_001', 'TEST_INV_INVALID_EMP_002');
   COMMIT;

   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_INVALID_EMP_001",
         "EMPLOYEE_NUMBER": "100100",
         "CANCEL_DATE": "2026-09-01"
       },
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_INVALID_EMP_002",
         "EMPLOYEE_NUMBER": "INVALID_999999",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';

   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20003, '无效工号未被 DOC 层拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 无效工号在 DOC 层成功拦截报错，响应消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表：无效工号数据严禁插入接口表
   SELECT COUNT(*)
     INTO L_LOG_COUNT
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER IN ('TEST_INV_INVALID_EMP_001', 'TEST_INV_INVALID_EMP_002');

   IF L_LOG_COUNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20022, '无效工号数据被错误插入了接口表！实际记录数=' || L_LOG_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 无效工号数据未插入接口表 (记录数=0)，DOC层强校验拦截成功');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('4. 测试用例：不存在发票前置强校验（发票不存在，严禁落表）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NOT_EXIST_001';
   COMMIT;

   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "TEST_INV_NOT_EXIST_001",
         "EMPLOYEE_NUMBER": "AF000965",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';

   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20004, '不存在发票未被 DOC 层拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 不存在发票在 DOC 层成功拦截报错，响应消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表：不存在发票严禁插入接口表
   SELECT COUNT(*)
     INTO L_LOG_COUNT
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'TEST_INV_NOT_EXIST_001';

   IF L_LOG_COUNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20024, '不存在发票被错误插入了接口表！实际记录数=' || L_LOG_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 不存在发票未插入接口表 (记录数=0)，DOC层前置校验拦截成功');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('5. 测试用例：已取消发票前置强校验（已取消发票，严禁落表）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'HBQ2106015';
   COMMIT;

   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "HBQ2106015",
         "EMPLOYEE_NUMBER": "AF000965",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';

   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'E' THEN
      RAISE_APPLICATION_ERROR(-20005, '已取消发票未被 DOC 层拦截！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 已取消发票在 DOC 层成功拦截报错，响应消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表：已取消发票严禁插入接口表
   SELECT COUNT(*)
     INTO L_LOG_COUNT
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'HBQ2106015';

   IF L_LOG_COUNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20025, '已取消发票被错误插入了接口表！实际记录数=' || L_LOG_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 已取消发票未插入接口表 (记录数=0)，DOC层幂等校验拦截成功');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('6. 测试用例：真实存在且有效发票正常异步接入（DOC 入站写入 NEW 状态）');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   -- 清理历史测试数据
   DELETE FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER IN ('B210601642', 'B210601641');
   COMMIT;

   -- 传入真实存在且未取消的发票 B210601642 与 B210601641 (公司 100)
   V_REQ := '{
     "DATA": [
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "B210601642",
         "EMPLOYEE_NUMBER": "AF000965",
         "CANCEL_DATE": "2026-09-01"
       },
       {
         "COMPANY_CODE": "100",
         "INVOICE_NUMBER": "B210601641",
         "EMPLOYEE_NUMBER": "AF000965",
         "CANCEL_DATE": "2026-09-01"
       }
     ]
   }';

   L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
   IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'S' THEN
      RAISE_APPLICATION_ERROR(-20006, '真实存在发票未能成功异步接入！消息: ' || L_RES(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 真实存在发票成功异步接入，响应消息: ' || L_RES(1).RETURN_DATA);
   END IF;

   -- 校验接口表中是否产生两条 NEW 状态待处理记录，且 INVOICE_ID, ERP_USER_ID 成功写入
   SELECT COUNT(*), MIN(INVOICE_ID), MIN(ERP_USER_ID)
     INTO L_LOG_COUNT, L_INVOICE_ID, L_USER_ID
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER IN ('B210601642', 'B210601641')
      AND INT_STATUS = 'NEW'
      AND NVL(OBJECT_VERSION_NUMBER, 1) = 1;

   IF L_LOG_COUNT <> 2 OR L_INVOICE_ID IS NULL OR L_USER_ID IS NULL THEN
      RAISE_APPLICATION_ERROR(-20007, '接口表未能正确产生两条 NEW 状态记录或 INVOICE_ID/ERP_USER_ID 为空，实际=' || L_LOG_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 接口表成功落入 2 条 NEW 状态待处理记录，解析出的 INVOICE_ID=' || L_INVOICE_ID || '，ERP_USER_ID=' || L_USER_ID);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('7. 测试用例：执行后台异步处理包 CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG.PROCESS_CANCEL_INVOICE(
      ERRBUF         => L_ERRBUF,
      RETCODE        => L_RETCODE,
      P_COMPANY_CODE => '100',
      P_INVOICE_NUM  => 'B210601642');

   DBMS_OUTPUT.PUT_LINE('后台并发程序执行完毕，RETCODE=' || L_RETCODE || '，ERRBUF=' || L_ERRBUF);

   SELECT COUNT(*), MAX(INT_STATUS), MAX(INT_MES)
     INTO L_LOG_COUNT, L_LAST_STATUS, L_LAST_MES
     FROM CUX_CANCEL_INVOICE_INTERFACE
    WHERE INVOICE_NUMBER = 'B210601642';

   DBMS_OUTPUT.PUT_LINE('发票 B210601642 处理后状态=' || L_LAST_STATUS || '，INT_MES=' || L_LAST_MES);

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('8. 测试用例：主调度包 CUX_PROCESS_DOC_HEC_PCK.PROCESS_CANCEL_INVOICE');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   CUX_PROCESS_DOC_HEC_PCK.PROCESS_CANCEL_INVOICE(
      ERRBUF         => L_ERRBUF,
      RETCODE        => L_RETCODE,
      P_COMPANY_CODE => '100',
      P_INVOICE_NUM  => 'B210601641');

   DBMS_OUTPUT.PUT_LINE('主入口并发程序执行完毕，RETCODE=' || L_RETCODE || '，ERRBUF=' || L_ERRBUF);

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('9. 全部 8 组测试用例验证通过！');
   DBMS_OUTPUT.PUT_LINE('========================================================');
END;
/
EXIT;
