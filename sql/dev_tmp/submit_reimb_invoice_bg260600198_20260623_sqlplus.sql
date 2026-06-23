-- Program Name : submit_reimb_invoice_bg260600198_20260623_sqlplus.sql
-- Purpose      : Submit real concurrent request for BG260600198 after package fix.
SET SERVEROUTPUT ON SIZE 1000000
SET FEEDBACK ON
SET VERIFY OFF
SET ECHO OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE
   L_REQUEST_ID NUMBER;
   L_PHASE      VARCHAR2(30);
   L_STATUS     VARCHAR2(30);
   L_DEV_PHASE  VARCHAR2(30);
   L_DEV_STATUS VARCHAR2(30);
   L_MESSAGE    VARCHAR2(4000);
   L_DONE       BOOLEAN;
BEGIN
   -- 1. 使用已验证的 AP 职责初始化 EBS 上下文，确保提交并发程序时产生真实请求号。
   FND_GLOBAL.APPS_INITIALIZE(USER_ID      => 9306,
                              RESP_ID      => 52487,
                              RESP_APPL_ID => 200);

   -- 2. 通过 EBS 并发管理器提交应付发票处理请求，参数复用原请求 241522685。
   L_REQUEST_ID := FND_REQUEST.SUBMIT_REQUEST(APPLICATION => 'CUX',
                                              PROGRAM     => 'CUXPROCESSDOCHECREIMBINVOICE',
                                              DESCRIPTION => NULL,
                                              START_TIME  => NULL,
                                              SUB_REQUEST => FALSE,
                                              ARGUMENT1   => '150',
                                              ARGUMENT2   => NULL,
                                              ARGUMENT3   => NULL,
                                              ARGUMENT4   => 'BG260600198');

   IF NVL(L_REQUEST_ID, 0) <= 0 THEN
      RAISE_APPLICATION_ERROR(-20001,
                              '提交 CUXPROCESSDOCHECREIMBINVOICE 并发请求失败');
   END IF;

   COMMIT;
   DBMS_OUTPUT.PUT_LINE('SUBMITTED_REQUEST_ID=' || L_REQUEST_ID);

   -- 3. 等待请求完成，输出最终状态，便于后续按请求号查询日志和中间表。
   L_DONE := FND_CONCURRENT.WAIT_FOR_REQUEST(REQUEST_ID => L_REQUEST_ID,
                                             INTERVAL   => 5,
                                             MAX_WAIT   => 300,
                                             PHASE      => L_PHASE,
                                             STATUS     => L_STATUS,
                                             DEV_PHASE  => L_DEV_PHASE,
                                             DEV_STATUS => L_DEV_STATUS,
                                             MESSAGE    => L_MESSAGE);

   DBMS_OUTPUT.PUT_LINE('WAIT_DONE=' || CASE WHEN L_DONE THEN 'Y' ELSE 'N' END);
   DBMS_OUTPUT.PUT_LINE('PHASE=' || L_PHASE);
   DBMS_OUTPUT.PUT_LINE('STATUS=' || L_STATUS);
   DBMS_OUTPUT.PUT_LINE('DEV_PHASE=' || L_DEV_PHASE);
   DBMS_OUTPUT.PUT_LINE('DEV_STATUS=' || L_DEV_STATUS);
   DBMS_OUTPUT.PUT_LINE('MESSAGE=' || SUBSTR(L_MESSAGE, 1, 1000));
END;
/

EXIT;
