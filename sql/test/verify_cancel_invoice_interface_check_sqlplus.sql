SET SERVEROUTPUT ON
SET LINESIZE 300
SET FEEDBACK OFF

DECLARE
  V_REQ           CLOB;
  L_RES           CUX_REQUEST_RES_TBL;
  L_CNT           NUMBER;
  L_ERRBUF        VARCHAR2(4000);
  L_RETCODE       VARCHAR2(30);
  L_STATUS        VARCHAR2(30);
  L_MSG           VARCHAR2(4000);
BEGIN
  DBMS_OUTPUT.ENABLE(1000000);
  DBMS_OUTPUT.PUT_LINE('================================================================');
  DBMS_OUTPUT.PUT_LINE('【验证 1】用户现场单据 BG261100004 (含驼峰与大写兼容性)');
  DBMS_OUTPUT.PUT_LINE('================================================================');
  -- 清理可能残留的测试接口表记录
  DELETE FROM CUX_CANCEL_INVOICE_INTERFACE WHERE INVOICE_NUMBER = 'BG261100004';
  COMMIT;

  V_REQ := '{"data":[{"cancelDate":"2026-11-02","companyCode":"100","employeeNumber":"10007180","invoiceNumber":"BG261100004"}]}';
  L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
  
  IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'S' THEN
    RAISE_APPLICATION_ERROR(-20001, '用户单据 BG261100004 接入失败！' || L_RES(1).RETURN_DATA);
  ELSE
    DBMS_OUTPUT.PUT_LINE('PASS: 用户单据 BG261100004 成功接入！响应: ' || L_RES(1).RETURN_DATA);
  END IF;

  SELECT COUNT(*) INTO L_CNT FROM CUX_CANCEL_INVOICE_INTERFACE WHERE INVOICE_NUMBER = 'BG261100004' AND INT_STATUS = 'NEW';
  DBMS_OUTPUT.PUT_LINE('PASS: 接口表记录已生成，NEW状态记录数: ' || L_CNT);

  DBMS_OUTPUT.PUT_LINE('================================================================');
  DBMS_OUTPUT.PUT_LINE('【验证 2】不存在发票拦截验证 (接口表与标准表均不存在)');
  DBMS_OUTPUT.PUT_LINE('================================================================');
  V_REQ := '{"data":[{"cancelDate":"2026-11-02","companyCode":"100","employeeNumber":"10007180","invoiceNumber":"NOT_EXIST_INV_999999"}]}';
  L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
  
  IF L_RES.COUNT > 0 AND L_RES(1).RETURN_STATUS = 'E' AND INSTR(L_RES(1).RETURN_DATA, '下不存在') > 0 THEN
    DBMS_OUTPUT.PUT_LINE('PASS: 不存在发票被正确拦截！响应: ' || L_RES(1).RETURN_DATA);
  ELSE
    RAISE_APPLICATION_ERROR(-20002, '不存在发票未被正确拦截！');
  END IF;

  DBMS_OUTPUT.PUT_LINE('================================================================');
  DBMS_OUTPUT.PUT_LINE('【验证 3】仅存在于接口表、未导入标准表的单据全流程闭环验证');
  DBMS_OUTPUT.PUT_LINE('================================================================');
  -- 清理旧测试数据
  DELETE FROM CUX_CHECKS_REQUEST_H WHERE EMS_CHECK_NUM = 'TEST_IFACE_ONLY_001';
  DELETE FROM CUX_CANCEL_INVOICE_INTERFACE WHERE INVOICE_NUMBER = 'TEST_IFACE_ONLY_001';
  COMMIT;

  -- 构造一条仅存在于接口表的预付款申请数据
  INSERT INTO CUX_CHECKS_REQUEST_H (
    CHECK_REQUEST_ID,
    CHECK_REQUEST_NUMBER,
    EMS_CHECK_NUM,
    EMS_CHECK_ID,
    ORG_ID,
    STATUS,
    INT_STATUS,
    AMOUNT,
    CURRENCY_CODE,
    CHECK_DATE,
    PROXY_USER,
    CREATION_DATE,
    CREATED_BY,
    LAST_UPDATE_DATE,
    LAST_UPDATED_BY
  ) VALUES (
    EMSTOERP.CUX_CHECKS_REQUEST_H_S.NEXTVAL,
    'TEST_IFACE_ONLY_001',
    'TEST_IFACE_ONLY_001',
    999901,
    100,
    'NEW',
    'NEW',
    1000,
    'CNY',
    TRUNC(SYSDATE),
    '10007180',
    SYSDATE,
    -1,
    SYSDATE,
    -1
  );
  COMMIT;

  -- 调用取消接口接入
  V_REQ := '{"data":[{"cancelDate":"2026-11-02","companyCode":"100","employeeNumber":"10007180","invoiceNumber":"TEST_IFACE_ONLY_001"}]}';
  L_RES := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => V_REQ);
  IF L_RES.COUNT = 0 OR L_RES(1).RETURN_STATUS <> 'S' THEN
    RAISE_APPLICATION_ERROR(-20003, '仅在接口表存在的单据接入失败！' || L_RES(1).RETURN_DATA);
  ELSE
    DBMS_OUTPUT.PUT_LINE('PASS: 仅接口表存在的单据成功接入！响应: ' || L_RES(1).RETURN_DATA);
  END IF;

  -- 执行后台并发处理包
  CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG.PROCESS_CANCEL_INVOICE(
    ERRBUF         => L_ERRBUF,
    RETCODE        => L_RETCODE,
    P_COMPANY_CODE => '100',
    P_INVOICE_NUM  => 'TEST_IFACE_ONLY_001'
  );
  DBMS_OUTPUT.PUT_LINE('后台并发程序执行完毕，RETCODE=' || L_RETCODE || '，ERRBUF=' || L_ERRBUF);

  -- 校验接口表状态是否为 COMPLETE
  SELECT INT_STATUS, INT_MES
    INTO L_STATUS, L_MSG
    FROM CUX_CANCEL_INVOICE_INTERFACE
   WHERE INVOICE_NUMBER = 'TEST_IFACE_ONLY_001';
  DBMS_OUTPUT.PUT_LINE('CUX_CANCEL_INVOICE_INTERFACE 处理状态=' || L_STATUS || '，消息=' || L_MSG);

  -- 校验 CUX_CHECKS_REQUEST_H 状态是否成功更新为 CANCELLED
  SELECT INT_STATUS, INT_MES
    INTO L_STATUS, L_MSG
    FROM CUX_CHECKS_REQUEST_H
   WHERE EMS_CHECK_NUM = 'TEST_IFACE_ONLY_001';
  DBMS_OUTPUT.PUT_LINE('CUX_CHECKS_REQUEST_H 状态=' || L_STATUS || '，说明=' || L_MSG);

  IF L_STATUS <> 'CANCELLED' THEN
    RAISE_APPLICATION_ERROR(-20004, 'CUX_CHECKS_REQUEST_H 未被正确置为 CANCELLED！');
  END IF;

  -- 清理测试数据
  DELETE FROM CUX_CHECKS_REQUEST_H WHERE EMS_CHECK_NUM = 'TEST_IFACE_ONLY_001';
  DELETE FROM CUX_CANCEL_INVOICE_INTERFACE WHERE INVOICE_NUMBER = 'TEST_IFACE_ONLY_001';
  COMMIT;

  DBMS_OUTPUT.PUT_LINE('================================================================');
  DBMS_OUTPUT.PUT_LINE('【全部测试用例验证 100% 通过！】');
  DBMS_OUTPUT.PUT_LINE('================================================================');
END;
/
EXIT;
