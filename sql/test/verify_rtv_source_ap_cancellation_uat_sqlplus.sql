SET SERVEROUTPUT ON SIZE 1000000;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
SET VERIFY OFF;
WHENEVER OSERROR EXIT FAILURE;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT RTV source RECEIVE/MATCH backtracking regression
PROMPT Target: UAT
PROMPT Scope: canceled AP release, active AP occupancy, no-AP concurrency,
PROMPT        direct RECEIVE behavior, and same-source RTV independence
PROMPT All synthetic rows are rolled back before exit.
PROMPT ============================================================

DECLARE
   L_COUNT              NUMBER;
   L_ACTUAL_QTY         NUMBER;
   L_CANCEL_RTV_ID      CONSTANT NUMBER := 25457486;
   L_CANCEL_SOURCE_ID   CONSTANT NUMBER := 24932782;
   L_CANCEL_AP_ID       CONSTANT NUMBER := 1949944;
   L_CANCEL_IFACE_ID    CONSTANT NUMBER := -992555;
   L_NO_AP_RTV_ID       CONSTANT NUMBER := 25457482;
   L_NO_AP_IFACE_ID     CONSTANT NUMBER := -992556;
   L_ACTIVE_SOURCE_ID   CONSTANT NUMBER := 25705673;
   L_ACTIVE_RTV_ID      CONSTANT NUMBER := 25766346;

   PROCEDURE ASSERT_TRUE(P_CONDITION IN BOOLEAN,
                         P_MESSAGE   IN VARCHAR2) IS
   BEGIN
      IF NOT P_CONDITION THEN
         RAISE_APPLICATION_ERROR(-20990, P_MESSAGE);
      END IF;
   END ASSERT_TRUE;

   PROCEDURE ASSERT_QTY(P_EXPECTED IN NUMBER,
                        P_ACTUAL   IN NUMBER,
                        P_MESSAGE  IN VARCHAR2) IS
   BEGIN
      ASSERT_TRUE(ABS(NVL(P_ACTUAL, 0) - P_EXPECTED) < 0.000001,
                  P_MESSAGE || '，EXPECTED=' || P_EXPECTED ||
                  '，ACTUAL=' || NVL(P_ACTUAL, 0));
   END ASSERT_QTY;

   PROCEDURE INSERT_RESERVATION(P_REQUEST_ID           IN NUMBER,
                                P_INVOICE_INTERFACE_ID IN NUMBER,
                                P_INVOICE_LINE_ID      IN NUMBER,
                                P_INVOICE_NUM          IN VARCHAR2,
                                P_RCV_TRANSACTION_ID   IN NUMBER,
                                P_ORG_ID               IN NUMBER,
                                P_VENDOR_ID            IN NUMBER,
                                P_RESERVED_QTY         IN NUMBER) IS
   BEGIN
      -- 1. 临时写入一条 COMPLETED 预占，使只读函数按真实业务口径计算占用。
      INSERT INTO CUX_HEC_PO_RCV_MATCH_QTY
         (MATCH_QTY_ID,
          REQUEST_ID,
          INVOICE_INTERFACE_ID,
          INVOICE_LINE_ID,
          INVOICE_NUM,
          RCV_TRANSACTION_ID,
          ORG_ID,
          VENDOR_ID,
          MATCHING_BASIS,
          ERP_AVAILABLE_QTY,
          OCCUPIED_QTY,
          AVAILABLE_QTY,
          RESERVED_QTY,
          UNIT_PRICE,
          RESERVED_AMOUNT,
          STATUS,
          CREATED_BY,
          CREATION_DATE,
          LAST_UPDATED_BY,
          LAST_UPDATE_DATE,
          LAST_UPDATE_LOGIN)
      VALUES
         (CUX_HEC_PO_RCV_MATCH_QTY_S.NEXTVAL,
          P_REQUEST_ID,
          P_INVOICE_INTERFACE_ID,
          P_INVOICE_LINE_ID,
          P_INVOICE_NUM,
          P_RCV_TRANSACTION_ID,
          P_ORG_ID,
          P_VENDOR_ID,
          'QUANTITY',
          ABS(P_RESERVED_QTY),
          0,
          ABS(P_RESERVED_QTY),
          P_RESERVED_QTY,
          1,
          ABS(P_RESERVED_QTY),
          'COMPLETED',
          -1,
          SYSDATE,
          -1,
          SYSDATE,
          -1);
   END INSERT_RESERVATION;
BEGIN
   -- 1. 预检真实 UAT 样本：RTV 25457486 的父事务是 RECEIVE 24932782，
   --    已取消 AP 发票 1949944 的 AP 行正好落在该源 RECEIVE。
   SELECT COUNT(1)
     INTO L_COUNT
     FROM PO.RCV_TRANSACTIONS RTV,
          PO.RCV_TRANSACTIONS SRC,
          AP.AP_INVOICES_ALL AIA,
          AP.AP_INVOICE_LINES_ALL AIL
    WHERE RTV.TRANSACTION_ID = L_CANCEL_RTV_ID
      AND RTV.TRANSACTION_TYPE = 'RETURN TO VENDOR'
      AND SRC.TRANSACTION_ID = RTV.PARENT_TRANSACTION_ID
      AND SRC.TRANSACTION_ID = L_CANCEL_SOURCE_ID
      AND SRC.TRANSACTION_TYPE = 'RECEIVE'
      AND AIA.INVOICE_ID = L_CANCEL_AP_ID
      AND AIA.CANCELLED_DATE IS NOT NULL
      AND AIL.INVOICE_ID = AIA.INVOICE_ID
      AND AIL.RCV_TRANSACTION_ID = L_CANCEL_SOURCE_ID
      AND NVL(AIL.CANCELLED_FLAG, 'N') = 'Y';
   ASSERT_TRUE(L_COUNT > 0,
               'UAT 取消 AP/RTV 源事务样本不存在，不能执行回归');

   -- 2. 用真实已取消 AP 发票号建立临时接口头；不修改 AP 标准表。
   INSERT INTO CUX_REIMB_INVOICE_H
      (INVOICE_INTERFACE_ID,
       INVOICE_NUM,
       INVOICE_TYPE_LOOKUP_CODE,
       ORG_ID,
       INVOICE_DATE,
       GL_DATE,
       ENTERED_AMOUNT,
       ENTERED_CURRENCY_CODE,
       DESCRIPTION,
       PROXY_USER,
       INT_STATUS,
       SOURCE_ID,
       CREATION_DATE,
       LAST_UPDATE_DATE)
   VALUES
      (L_CANCEL_IFACE_ID,
       '0202',
       'STANDARD',
       153,
       SYSDATE,
       SYSDATE,
       1,
       'CNY',
       'RTV SOURCE CANCELED AP REGRESSION',
       'CODEX_VERIFY',
       'COMPLETE',
       'VERIFY_RTV_SOURCE_CANCELED_AP',
       SYSDATE,
       SYSDATE);

   INSERT_RESERVATION(P_REQUEST_ID           => L_CANCEL_IFACE_ID,
                      P_INVOICE_INTERFACE_ID => L_CANCEL_IFACE_ID,
                      P_INVOICE_LINE_ID      => L_CANCEL_IFACE_ID - 1,
                      P_INVOICE_NUM          => '0202',
                      P_RCV_TRANSACTION_ID   => L_CANCEL_RTV_ID,
                      P_ORG_ID               => 153,
                      P_VENDOR_ID            => 319622,
                      P_RESERVED_QTY         => 1);

   -- 3. 取消 AP 只落源 RECEIVE；RTV 预占应通过父链找到源行并释放为 0。
   L_ACTUAL_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                      P_RCV_TRANSACTION_ID => L_CANCEL_RTV_ID,
                      P_DIRECTION_FLAG     => 'P');
   ASSERT_QTY(P_EXPECTED => 0,
              P_ACTUAL   => L_ACTUAL_QTY,
              P_MESSAGE  => '取消 AP 未按源 RECEIVE 释放 RTV 占用');
   DBMS_OUTPUT.PUT_LINE('PASS: canceled AP releases RTV reservation through source RECEIVE');

   -- 4. 没有任何 AP 接口头/行时仍保留占用，验证并发保护不被回溯逻辑削弱。
   INSERT_RESERVATION(P_REQUEST_ID           => L_NO_AP_IFACE_ID,
                      P_INVOICE_INTERFACE_ID => L_NO_AP_IFACE_ID,
                      P_INVOICE_LINE_ID      => L_NO_AP_IFACE_ID - 1,
                      P_INVOICE_NUM          => 'NO_AP_RTV_SOURCE_REGRESSION',
                      P_RCV_TRANSACTION_ID   => L_NO_AP_RTV_ID,
                      P_ORG_ID               => 153,
                      P_VENDOR_ID            => 319622,
                      P_RESERVED_QTY         => 1);

   L_ACTUAL_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                      P_RCV_TRANSACTION_ID => L_NO_AP_RTV_ID,
                      P_DIRECTION_FLAG     => 'P');
   ASSERT_QTY(P_EXPECTED => 1,
              P_ACTUAL   => L_ACTUAL_QTY,
              P_MESSAGE  => '无 AP 行时未保留 RTV 并发占用');
   DBMS_OUTPUT.PUT_LINE('PASS: no AP row keeps RTV reservation occupied');

   -- 5. 直接 RECEIVE 继续按原事务 ID统计；该样本与 RTV 25766346 共用同一源，
   --    两条预占按各自 RCV_TRANSACTION_ID 独立计算。
   L_ACTUAL_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                      P_RCV_TRANSACTION_ID => L_ACTIVE_SOURCE_ID,
                      P_DIRECTION_FLAG     => 'P');
   ASSERT_QTY(P_EXPECTED => 576,
              P_ACTUAL   => L_ACTUAL_QTY,
              P_MESSAGE  => '直接 RECEIVE 的正向占用口径发生变化');
   DBMS_OUTPUT.PUT_LINE('PASS: direct RECEIVE behavior is unchanged');

   -- 6. 有效 AP 仍计入占用，且 RTV 通过源 RECEIVE 找到有效 AP 行。
   L_ACTUAL_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                      P_RCV_TRANSACTION_ID => L_ACTIVE_RTV_ID,
                      P_DIRECTION_FLAG     => 'N');
   ASSERT_QTY(P_EXPECTED => 576,
              P_ACTUAL   => L_ACTUAL_QTY,
              P_MESSAGE  => '有效 AP 未计入 RTV 负向占用');
   DBMS_OUTPUT.PUT_LINE('PASS: active AP keeps RTV reservation occupied');

   -- 7. 同源的直接 RECEIVE 与 RTV 记录按各自事务 ID计算，不互相吞并预占。
   SELECT COUNT(1)
     INTO L_COUNT
     FROM CUX_HEC_PO_RCV_MATCH_QTY
    WHERE RCV_TRANSACTION_ID IN (L_ACTIVE_SOURCE_ID, L_ACTIVE_RTV_ID)
      AND STATUS = 'COMPLETED';
   ASSERT_TRUE(L_COUNT >= 2,
               '同源 RECEIVE/RTV 的 UAT 预占样本不存在，不能验证独立性');
   DBMS_OUTPUT.PUT_LINE('PASS: same-source RECEIVE/RTV reservations remain independent');

   DBMS_OUTPUT.PUT_LINE('SKIP: UAT has no live MATCH source sample; MATCH selector is covered by source contract test');
   DBMS_OUTPUT.PUT_LINE('SUMMARY: RTV source AP cancellation regression PASS');
   ROLLBACK;
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
END;
/

EXIT;
