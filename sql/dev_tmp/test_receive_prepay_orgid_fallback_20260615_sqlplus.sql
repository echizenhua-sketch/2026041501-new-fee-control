SET SERVEROUTPUT ON
SET FEEDBACK OFF
SET HEADING OFF
SET VERIFY OFF
DECLARE
  L_REQUEST_DATA CLOB := q'~{"checkRequestNumber":"BG260600014","orgId":"100","glDate":"2026-06-15","vendorCode":"102776","vendorName":"阿里云计算有限公司","vendorSiteId":"17478","amount":"10000.00","currencyCode":"CNY","remark":"测试预付接口","attribute7":"Corporate","sourceId":"1230019674063332455","proxyUser":"HEC","attribute1":"阿里云计算有限公司","attribute4":"571905493610702002565554","oppAccountName":"招商银行股份有限公司杭州高新支行","oppAccountBank":"308331012079","attribute9":"10062302","attribute10":"INTERFACE","attribute12":"1","accountFlag":"1","line":[{"sourceLineId":"1230019674127308566","remark":"测试预付接口","attribute1":"EX100100"}]}~';
  L_RES APPS.CUX_REQUEST_RES_TBL;
BEGIN
  L_RES := APPS.CUX_DOC_HEC_PCK.RECEIVE_PREPAY_INVOICE(L_REQUEST_DATA);
  FOR I IN 1 .. L_RES.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE('RETURN_STATUS=' || L_RES(I).RETURN_STATUS);
    DBMS_OUTPUT.PUT_LINE('RETURN_DATA=' || L_RES(I).RETURN_DATA);
  END LOOP;
END;
/
EXIT;
