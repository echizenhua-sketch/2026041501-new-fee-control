SET SERVEROUTPUT ON
SET FEEDBACK ON
SET VERIFY OFF
SET ECHO OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE

DECLARE
   L_REQUEST_ID NUMBER;
BEGIN
   -- 1. 使用原请求用户和职责初始化 EBS 上下文，确保提交并发程序时产生真实请求号。
   FND_GLOBAL.APPS_INITIALIZE(USER_ID      => 9306,
                              RESP_ID      => 52487,
                              RESP_APPL_ID => 200);

   -- 2. 将指定付款计划中间表行恢复为可重跑状态，用于验证本次锁请求号修复。
   UPDATE EMSTOERP.CUX_PAYMENT_SCHEDULES CPS
      SET CPS.INT_STATUS             = 'NEW',
          CPS.INT_MES                = NULL,
          CPS.PAYMENT_RESULT_STATUS  = NULL,
          CPS.PAYMENT_RESULT_MESSAGE = NULL,
          CPS.OBJECT_VERSION_NUMBER  = 1,
          CPS.REQUEST_ID             = NULL,
          CPS.LAST_UPDATE_DATE       = SYSDATE
    WHERE CPS.INTERFACE_ID = 261587
      AND CPS.EXPENSE_DOC_NUM = 'BG260600069';

   IF SQL%ROWCOUNT <> 1 THEN
      RAISE_APPLICATION_ERROR(-20001,
                              '重置 BG260600069 付款计划中间表记录失败，影响行数=' ||
                              SQL%ROWCOUNT);
   END IF;

   -- 3. 通过 EBS 并发管理器提交付款计划处理请求，避免手工调用产生负 SID。
   L_REQUEST_ID := FND_REQUEST.SUBMIT_REQUEST(APPLICATION => 'CUX',
                                              PROGRAM     => 'CUXPROCESSHECPAYMENTSCHEDULE',
                                              DESCRIPTION => NULL,
                                              START_TIME  => NULL,
                                              SUB_REQUEST => FALSE,
                                              ARGUMENT1   => '100',
                                              ARGUMENT2   => 'BG260600069',
                                              ARGUMENT3   => NULL);

   IF NVL(L_REQUEST_ID, 0) <= 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              '提交 CUXPROCESSHECPAYMENTSCHEDULE 并发请求失败');
   END IF;

   DBMS_OUTPUT.PUT_LINE('SUBMITTED_REQUEST_ID=' || L_REQUEST_ID);
   COMMIT;
END;
/

EXIT;
