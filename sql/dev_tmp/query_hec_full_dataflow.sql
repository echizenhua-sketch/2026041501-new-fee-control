/*==============================================================================
  功能：HEC 新费控系统三大流程全数据流查询（应付发票/预付发票/付款计划）
  作者：echizen_hua
  日期：2026-06-16
  说明：从接收数据到生成标准表的全流程，包括中间表、接口表、标准表、日志表
==============================================================================*/
SET SERVEROUTPUT ON;
SET LINESIZE 300;
SET PAGESIZE 1000;

DECLARE
   -- 查询条件（根据实际情况修改）
   P_SOURCE_ID       VARCHAR2(50) := '1230019674063332455';  -- 来源单据ID
   P_INVOICE_NUM     VARCHAR2(50) := 'INV20260615001';       -- 发票号
   P_CHECK_REQ_NUM   VARCHAR2(50) := 'BG260600014';          -- 预付单号
   P_VENDOR_NAME     VARCHAR2(240) := '阿里云计算有限公司';  -- 供应商名称

   V_COUNT           NUMBER;
   V_HEADER_ID       NUMBER;
   V_CHECK_ID        NUMBER;
   V_INVOICE_ID      NUMBER;
   V_PAYMENT_ID      NUMBER;

BEGIN
   DBMS_OUTPUT.PUT_LINE('================================================================================');
   DBMS_OUTPUT.PUT_LINE('HEC 新费控系统全数据流查询');
   DBMS_OUTPUT.PUT_LINE('================================================================================');
   DBMS_OUTPUT.PUT_LINE('查询条件：');
   DBMS_OUTPUT.PUT_LINE('  SOURCE_ID       : ' || P_SOURCE_ID);
   DBMS_OUTPUT.PUT_LINE('  INVOICE_NUM     : ' || P_INVOICE_NUM);
   DBMS_OUTPUT.PUT_LINE('  CHECK_REQ_NUM   : ' || P_CHECK_REQ_NUM);
   DBMS_OUTPUT.PUT_LINE('  VENDOR_NAME     : ' || P_VENDOR_NAME);
   DBMS_OUTPUT.PUT_LINE('================================================================================');
   DBMS_OUTPUT.PUT_LINE('');

   -- ========================================================================
   -- 一、应付发票流程（REIMB INVOICE）
   -- ========================================================================
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('【一、应付发票流程】');
   DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');

   -- 1.1 中间表头：CUX_REIMB_INVOICE_H
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('1.1 应付发票头中间表（CUX_REIMB_INVOICE_H）');
   FOR R IN (
      SELECT H.INVOICE_INTERFACE_ID,
             H.SOURCE,
             H.SOURCE_ID,
             H.INVOICE_NUM,
             H.VENDOR_ID,
             H.VENDOR_NAME,
             H.VENDOR_SITE_ID,
             H.INVOICE_AMOUNT,
             H.INVOICE_DATE,
             H.ORG_ID,
             H.CURRENCY_CODE,
             H.DESCRIPTION,
             H.INT_STATUS,
             H.PROCESS_STATUS,
             H.PROCESS_MESSAGE,
             H.RECEIVE_START_DATE,
             H.RECEIVE_END_DATE,
             H.CREATION_DATE
        FROM EMSTOERP.CUX_REIMB_INVOICE_H H
       WHERE (H.SOURCE_ID = P_SOURCE_ID OR H.INVOICE_NUM = P_INVOICE_NUM)
         AND ROWNUM <= 5
       ORDER BY H.CREATION_DATE DESC
   ) LOOP
      V_HEADER_ID := R.INVOICE_INTERFACE_ID;
      DBMS_OUTPUT.PUT_LINE('  INVOICE_INTERFACE_ID : ' || R.INVOICE_INTERFACE_ID);
      DBMS_OUTPUT.PUT_LINE('  SOURCE/SOURCE_ID     : ' || R.SOURCE || '/' || R.SOURCE_ID);
      DBMS_OUTPUT.PUT_LINE('  INVOICE_NUM          : ' || R.INVOICE_NUM);
      DBMS_OUTPUT.PUT_LINE('  VENDOR               : [' || R.VENDOR_ID || '] ' || R.VENDOR_NAME);
      DBMS_OUTPUT.PUT_LINE('  VENDOR_SITE_ID       : ' || R.VENDOR_SITE_ID);
      DBMS_OUTPUT.PUT_LINE('  INVOICE_AMOUNT       : ' || R.INVOICE_AMOUNT || ' ' || R.CURRENCY_CODE);
      DBMS_OUTPUT.PUT_LINE('  INVOICE_DATE         : ' || TO_CHAR(R.INVOICE_DATE, 'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('  ORG_ID               : ' || R.ORG_ID);
      DBMS_OUTPUT.PUT_LINE('  INT_STATUS           : ' || R.INT_STATUS);
      DBMS_OUTPUT.PUT_LINE('  PROCESS_STATUS       : ' || R.PROCESS_STATUS);
      DBMS_OUTPUT.PUT_LINE('  PROCESS_MESSAGE      : ' || SUBSTR(R.PROCESS_MESSAGE, 1, 100));
      DBMS_OUTPUT.PUT_LINE('  RECEIVE_DATE_RANGE   : ' ||
         NVL(TO_CHAR(R.RECEIVE_START_DATE, 'YYYY-MM-DD'), 'NULL') || ' ~ ' ||
         NVL(TO_CHAR(R.RECEIVE_END_DATE, 'YYYY-MM-DD'), 'NULL'));
      DBMS_OUTPUT.PUT_LINE('  CREATION_DATE        : ' || TO_CHAR(R.CREATION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
      DBMS_OUTPUT.PUT_LINE('  ----------------------------------------');
   END LOOP;

   -- 1.2 中间表行：CUX_REIMB_INVOICE_L
   IF V_HEADER_ID IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE('');
      DBMS_OUTPUT.PUT_LINE('1.2 应付发票行中间表（CUX_REIMB_INVOICE_L）');
      V_COUNT := 0;
      FOR R IN (
         SELECT L.INVOICE_LINE_INTERFACE_ID,
                L.SOURCE_LINE_ID,
                L.LINE_NUMBER,
                L.ENTERED_AMOUNT,
                L.SEGMENT1, L.SEGMENT2, L.SEGMENT3, L.SEGMENT4,
                L.SEGMENT5, L.SEGMENT6, L.SEGMENT7,
                L.PO_NUMBER,
                L.ITEM_CODE,
                L.DESCRIPTION
           FROM EMSTOERP.CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_INTERFACE_ID = V_HEADER_ID
          ORDER BY L.LINE_NUMBER
      ) LOOP
         V_COUNT := V_COUNT + 1;
         DBMS_OUTPUT.PUT_LINE('  行#' || V_COUNT || ' [LINE_ID=' || R.INVOICE_LINE_INTERFACE_ID || ']');
         DBMS_OUTPUT.PUT_LINE('    SOURCE_LINE_ID : ' || R.SOURCE_LINE_ID);
         DBMS_OUTPUT.PUT_LINE('    LINE_NUMBER    : ' || R.LINE_NUMBER);
         DBMS_OUTPUT.PUT_LINE('    ENTERED_AMOUNT : ' || R.ENTERED_AMOUNT);
         DBMS_OUTPUT.PUT_LINE('    科目组合        : ' || R.SEGMENT1 || '.' || R.SEGMENT2 || '.' ||
            R.SEGMENT3 || '.' || R.SEGMENT4 || '.' || R.SEGMENT5 || '.' || R.SEGMENT6 || '.' || R.SEGMENT7);
         IF R.PO_NUMBER IS NOT NULL THEN
            DBMS_OUTPUT.PUT_LINE('    PO_NUMBER      : ' || R.PO_NUMBER);
            DBMS_OUTPUT.PUT_LINE('    ITEM_CODE      : ' || R.ITEM_CODE);
         END IF;
         DBMS_OUTPUT.PUT_LINE('    DESCRIPTION    : ' || SUBSTR(R.DESCRIPTION, 1, 50));
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('  共 ' || V_COUNT || ' 行');
   END IF;

   -- 1.3 AP接口表头：AP_INVOICES_INTERFACE
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('1.3 AP发票接口表头（AP_INVOICES_INTERFACE）');
   V_COUNT := 0;
   FOR R IN (
      SELECT AII.INVOICE_ID,
             AII.INVOICE_NUM,
             AII.INVOICE_AMOUNT,
             AII.INVOICE_DATE,
             AII.VENDOR_ID,
             AII.VENDOR_SITE_ID,
             AII.ORG_ID,
             AII.INVOICE_CURRENCY_CODE,
             AII.STATUS,
             AII.SOURCE,
             AII.GROUP_ID,
             AII.CREATION_DATE
        FROM AP.AP_INVOICES_INTERFACE AII
       WHERE (AII.INVOICE_NUM = P_INVOICE_NUM OR AII.ATTRIBUTE14 = P_SOURCE_ID)
         AND ROWNUM <= 5
       ORDER BY AII.CREATION_DATE DESC
   ) LOOP
      V_COUNT := V_COUNT + 1;
      DBMS_OUTPUT.PUT_LINE('  记录#' || V_COUNT);
      DBMS_OUTPUT.PUT_LINE('    INVOICE_ID     : ' || R.INVOICE_ID);
      DBMS_OUTPUT.PUT_LINE('    INVOICE_NUM    : ' || R.INVOICE_NUM);
      DBMS_OUTPUT.PUT_LINE('    INVOICE_AMOUNT : ' || R.INVOICE_AMOUNT);
      DBMS_OUTPUT.PUT_LINE('    STATUS         : ' || R.STATUS);
      DBMS_OUTPUT.PUT_LINE('    SOURCE         : ' || R.SOURCE);
      DBMS_OUTPUT.PUT_LINE('    CREATION_DATE  : ' || TO_CHAR(R.CREATION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
   END LOOP;
   IF V_COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  【无数据】');
   END IF;

   -- 1.4 AP标准表：AP_INVOICES_ALL
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('1.4 AP发票标准表（AP_INVOICES_ALL）');
   V_COUNT := 0;
   FOR R IN (
      SELECT AI.INVOICE_ID,
             AI.INVOICE_NUM,
             AI.INVOICE_AMOUNT,
             AI.INVOICE_DATE,
             AI.VENDOR_ID,
             AI.VENDOR_SITE_ID,
             AI.ORG_ID,
             AI.INVOICE_CURRENCY_CODE,
             AI.PAYMENT_STATUS_FLAG,
             AI.CANCELLED_DATE,
             AI.CREATION_DATE
        FROM AP.AP_INVOICES_ALL AI
       WHERE AI.INVOICE_NUM = P_INVOICE_NUM
         AND ROWNUM <= 5
       ORDER BY AI.CREATION_DATE DESC
   ) LOOP
      V_COUNT := V_COUNT + 1;
      V_INVOICE_ID := R.INVOICE_ID;
      DBMS_OUTPUT.PUT_LINE('  INVOICE_ID          : ' || R.INVOICE_ID);
      DBMS_OUTPUT.PUT_LINE('  INVOICE_NUM         : ' || R.INVOICE_NUM);
      DBMS_OUTPUT.PUT_LINE('  INVOICE_AMOUNT      : ' || R.INVOICE_AMOUNT || ' ' || R.INVOICE_CURRENCY_CODE);
      DBMS_OUTPUT.PUT_LINE('  PAYMENT_STATUS_FLAG : ' || NVL(R.PAYMENT_STATUS_FLAG, 'NULL'));
      DBMS_OUTPUT.PUT_LINE('  CANCELLED_DATE      : ' || NVL(TO_CHAR(R.CANCELLED_DATE, 'YYYY-MM-DD'), 'NULL'));
      DBMS_OUTPUT.PUT_LINE('  CREATION_DATE       : ' || TO_CHAR(R.CREATION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
   END LOOP;
   IF V_COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  【无数据】');
   END IF;

   -- ========================================================================
   -- 二、预付发票流程（PREPAY INVOICE）
   -- ========================================================================
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('【二、预付发票流程】');
   DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');

   -- 2.1 中间表头：CUX_CHECKS_REQUEST_H
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('2.1 预付发票头中间表（CUX_CHECKS_REQUEST_H）');
   V_CHECK_ID := NULL;
   FOR R IN (
      SELECT H.CHECK_REQUEST_ID,
             H.SOURCE,
             H.SOURCE_ID,
             H.CHECK_REQUEST_NUMBER,
             H.VENDOR_ID,
             H.VENDOR_CODE,
             H.VENDOR_NAME,
             H.VENDOR_SITE_ID,
             H.AMOUNT,
             H.CHECK_DATE,
             H.GL_DATE,
             H.ORG_ID,
             H.CURRENCY_CODE,
             H.INT_STATUS,
             H.PROCESS_STATUS,
             H.PROCESS_MESSAGE,
             H.CREATION_DATE
        FROM EMSTOERP.CUX_CHECKS_REQUEST_H H
       WHERE (H.SOURCE_ID = P_SOURCE_ID OR H.CHECK_REQUEST_NUMBER = P_CHECK_REQ_NUM)
         AND ROWNUM <= 5
       ORDER BY H.CREATION_DATE DESC
   ) LOOP
      V_CHECK_ID := R.CHECK_REQUEST_ID;
      DBMS_OUTPUT.PUT_LINE('  CHECK_REQUEST_ID     : ' || R.CHECK_REQUEST_ID);
      DBMS_OUTPUT.PUT_LINE('  SOURCE/SOURCE_ID     : ' || R.SOURCE || '/' || R.SOURCE_ID);
      DBMS_OUTPUT.PUT_LINE('  CHECK_REQUEST_NUMBER : ' || R.CHECK_REQUEST_NUMBER);
      DBMS_OUTPUT.PUT_LINE('  VENDOR               : [' || R.VENDOR_ID || '] ' || R.VENDOR_NAME);
      DBMS_OUTPUT.PUT_LINE('  VENDOR_SITE_ID       : ' || R.VENDOR_SITE_ID);
      DBMS_OUTPUT.PUT_LINE('  AMOUNT               : ' || R.AMOUNT || ' ' || R.CURRENCY_CODE);
      DBMS_OUTPUT.PUT_LINE('  CHECK_DATE/GL_DATE   : ' || TO_CHAR(R.CHECK_DATE, 'YYYY-MM-DD') ||
         '/' || TO_CHAR(R.GL_DATE, 'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('  ORG_ID               : ' || R.ORG_ID);
      DBMS_OUTPUT.PUT_LINE('  INT_STATUS           : ' || R.INT_STATUS);
      DBMS_OUTPUT.PUT_LINE('  PROCESS_STATUS       : ' || R.PROCESS_STATUS);
      DBMS_OUTPUT.PUT_LINE('  PROCESS_MESSAGE      : ' || SUBSTR(R.PROCESS_MESSAGE, 1, 100));
      DBMS_OUTPUT.PUT_LINE('  CREATION_DATE        : ' || TO_CHAR(R.CREATION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
      DBMS_OUTPUT.PUT_LINE('  ----------------------------------------');
   END LOOP;

   -- 2.2 中间表行：CUX_CHECKS_REQUEST_L
   IF V_CHECK_ID IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE('');
      DBMS_OUTPUT.PUT_LINE('2.2 预付发票行中间表（CUX_CHECKS_REQUEST_L）');
      V_COUNT := 0;
      FOR R IN (
         SELECT L.INTERFACE_ID,
                L.SOURCE_LINE_ID,
                L.INVOICE_ID,
                L.INVOICE_NUM,
                L.AMOUNT,
                L.PAYMENT_AMOUNT,
                L.ORG_ID,
                L.REMARK
           FROM EMSTOERP.CUX_CHECKS_REQUEST_L L
          WHERE L.CHECK_REQUEST_ID = V_CHECK_ID
          ORDER BY L.INTERFACE_ID
      ) LOOP
         V_COUNT := V_COUNT + 1;
         DBMS_OUTPUT.PUT_LINE('  行#' || V_COUNT || ' [INTERFACE_ID=' || R.INTERFACE_ID || ']');
         DBMS_OUTPUT.PUT_LINE('    SOURCE_LINE_ID : ' || R.SOURCE_LINE_ID);
         DBMS_OUTPUT.PUT_LINE('    INVOICE_NUM    : ' || R.INVOICE_NUM);
         DBMS_OUTPUT.PUT_LINE('    AMOUNT         : ' || R.AMOUNT);
         DBMS_OUTPUT.PUT_LINE('    PAYMENT_AMOUNT : ' || R.PAYMENT_AMOUNT);
         DBMS_OUTPUT.PUT_LINE('    ORG_ID         : ' || R.ORG_ID);
         DBMS_OUTPUT.PUT_LINE('    REMARK         : ' || SUBSTR(R.REMARK, 1, 50));
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('  共 ' || V_COUNT || ' 行');
   END IF;

   -- ========================================================================
   -- 三、付款计划流程（PAYMENT SCHEDULES）
   -- ========================================================================
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('【三、付款计划流程】');
   DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');

   -- 3.1 中间表：CUX_PAYMENT_SCHEDULES
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('3.1 付款计划中间表（CUX_PAYMENT_SCHEDULES）');
   V_COUNT := 0;
   FOR R IN (
      SELECT PS.PLANNED_PAYMENT_ID,
             PS.SOURCE_ID,
             PS.EXPENSE_DOC_NUM,
             PS.VENDOR_ID,
             PS.PAYMENT_METHOD_CODE,
             PS.PAYMENT_AMOUNT,
             PS.PAYMENT_DATE,
             PS.ORG_ID,
             PS.CURRENCY_CODE,
             PS.INT_STATUS,
             PS.PROCESS_STATUS,
             PS.PROCESS_MESSAGE,
             PS.CREATION_DATE
        FROM EMSTOERP.CUX_PAYMENT_SCHEDULES PS
       WHERE PS.SOURCE_ID = P_SOURCE_ID
         AND ROWNUM <= 10
       ORDER BY PS.CREATION_DATE DESC
   ) LOOP
      V_COUNT := V_COUNT + 1;
      V_PAYMENT_ID := R.PLANNED_PAYMENT_ID;
      DBMS_OUTPUT.PUT_LINE('  记录#' || V_COUNT);
      DBMS_OUTPUT.PUT_LINE('    PLANNED_PAYMENT_ID  : ' || R.PLANNED_PAYMENT_ID);
      DBMS_OUTPUT.PUT_LINE('    SOURCE_ID           : ' || R.SOURCE_ID);
      DBMS_OUTPUT.PUT_LINE('    EXPENSE_DOC_NUM     : ' || R.EXPENSE_DOC_NUM);
      DBMS_OUTPUT.PUT_LINE('    VENDOR_ID           : ' || R.VENDOR_ID);
      DBMS_OUTPUT.PUT_LINE('    PAYMENT_METHOD_CODE : ' || R.PAYMENT_METHOD_CODE);
      DBMS_OUTPUT.PUT_LINE('    PAYMENT_AMOUNT      : ' || R.PAYMENT_AMOUNT || ' ' || R.CURRENCY_CODE);
      DBMS_OUTPUT.PUT_LINE('    PAYMENT_DATE        : ' || TO_CHAR(R.PAYMENT_DATE, 'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('    INT_STATUS          : ' || R.INT_STATUS);
      DBMS_OUTPUT.PUT_LINE('    PROCESS_STATUS      : ' || R.PROCESS_STATUS);
      DBMS_OUTPUT.PUT_LINE('    PROCESS_MESSAGE     : ' || SUBSTR(R.PROCESS_MESSAGE, 1, 100));
      DBMS_OUTPUT.PUT_LINE('    CREATION_DATE       : ' || TO_CHAR(R.CREATION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
      DBMS_OUTPUT.PUT_LINE('  ----------------------------------------');
   END LOOP;
   IF V_COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  【无数据】');
   END IF;

   -- 3.2 IBY标准表：IBY_DOCS_PAYABLE_ALL
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('3.2 IBY付款文档标准表（IBY_DOCS_PAYABLE_ALL）');
   V_COUNT := 0;
   FOR R IN (
      SELECT IDP.DOCUMENT_PAYABLE_ID,
             IDP.CALLING_APP_DOC_REF_NUMBER,
             IDP.DOCUMENT_AMOUNT,
             IDP.PAYMENT_CURRENCY_CODE,
             IDP.PAYMENT_METHOD_CODE,
             IDP.PAYMENT_DATE,
             IDP.PAYMENT_STATUS,
             IDP.CREATION_DATE
        FROM IBY.IBY_DOCS_PAYABLE_ALL IDP
       WHERE IDP.CALLING_APP_DOC_REF_NUMBER = P_SOURCE_ID
         AND ROWNUM <= 10
       ORDER BY IDP.CREATION_DATE DESC
   ) LOOP
      V_COUNT := V_COUNT + 1;
      DBMS_OUTPUT.PUT_LINE('  记录#' || V_COUNT);
      DBMS_OUTPUT.PUT_LINE('    DOCUMENT_PAYABLE_ID : ' || R.DOCUMENT_PAYABLE_ID);
      DBMS_OUTPUT.PUT_LINE('    DOC_REF_NUMBER      : ' || R.CALLING_APP_DOC_REF_NUMBER);
      DBMS_OUTPUT.PUT_LINE('    DOCUMENT_AMOUNT     : ' || R.DOCUMENT_AMOUNT || ' ' || R.PAYMENT_CURRENCY_CODE);
      DBMS_OUTPUT.PUT_LINE('    PAYMENT_METHOD_CODE : ' || R.PAYMENT_METHOD_CODE);
      DBMS_OUTPUT.PUT_LINE('    PAYMENT_DATE        : ' || TO_CHAR(R.PAYMENT_DATE, 'YYYY-MM-DD'));
      DBMS_OUTPUT.PUT_LINE('    PAYMENT_STATUS      : ' || R.PAYMENT_STATUS);
      DBMS_OUTPUT.PUT_LINE('    CREATION_DATE       : ' || TO_CHAR(R.CREATION_DATE, 'YYYY-MM-DD HH24:MI:SS'));
      DBMS_OUTPUT.PUT_LINE('  ----------------------------------------');
   END LOOP;
   IF V_COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  【无数据】');
   END IF;

   -- ========================================================================
   -- 四、日志表查询（CUX_COMMON_LOG）
   -- ========================================================================
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('【四、日志表查询】');
   DBMS_OUTPUT.PUT_LINE('------------------------------------------------------------------------');

   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('4.1 通用日志表（CUX_COMMON_LOG）- 最近20条');
   V_COUNT := 0;
   FOR R IN (
      SELECT L.LOG_ID,
             L.LOG_DATE,
             L.MODULE_NAME,
             L.PACKAGE_NAME,
             L.MESSAGE,
             L.USER_ID,
             L.REQUEST_ID
        FROM EMSTOERP.CUX_COMMON_LOG L
       WHERE (L.MESSAGE LIKE '%' || P_SOURCE_ID || '%'
          OR L.MESSAGE LIKE '%' || P_INVOICE_NUM || '%'
          OR L.MESSAGE LIKE '%' || P_CHECK_REQ_NUM || '%')
         AND ROWNUM <= 20
       ORDER BY L.LOG_DATE DESC
   ) LOOP
      V_COUNT := V_COUNT + 1;
      DBMS_OUTPUT.PUT_LINE('  [' || V_COUNT || '] ' ||
         TO_CHAR(R.LOG_DATE, 'YYYY-MM-DD HH24:MI:SS') ||
         ' | ' || R.MODULE_NAME);
      DBMS_OUTPUT.PUT_LINE('      ' || SUBSTR(R.MESSAGE, 1, 150));
      IF LENGTH(R.MESSAGE) > 150 THEN
         DBMS_OUTPUT.PUT_LINE('      ...(更多内容)');
      END IF;
   END LOOP;
   IF V_COUNT = 0 THEN
      DBMS_OUTPUT.PUT_LINE('  【无匹配日志】');
   END IF;

   -- ========================================================================
   -- 汇总统计
   -- ========================================================================
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('');
   DBMS_OUTPUT.PUT_LINE('================================================================================');
   DBMS_OUTPUT.PUT_LINE('【数据流汇总】');
   DBMS_OUTPUT.PUT_LINE('================================================================================');

   -- 应付发票统计
   SELECT COUNT(*) INTO V_COUNT
     FROM EMSTOERP.CUX_REIMB_INVOICE_H
    WHERE SOURCE_ID = P_SOURCE_ID OR INVOICE_NUM = P_INVOICE_NUM;
   DBMS_OUTPUT.PUT_LINE('应付发票中间表：' || V_COUNT || ' 条头记录');

   -- 预付发票统计
   SELECT COUNT(*) INTO V_COUNT
     FROM EMSTOERP.CUX_CHECKS_REQUEST_H
    WHERE SOURCE_ID = P_SOURCE_ID OR CHECK_REQUEST_NUMBER = P_CHECK_REQ_NUM;
   DBMS_OUTPUT.PUT_LINE('预付发票中间表：' || V_COUNT || ' 条头记录');

   -- 付款计划统计
   SELECT COUNT(*) INTO V_COUNT
     FROM EMSTOERP.CUX_PAYMENT_SCHEDULES
    WHERE SOURCE_ID = P_SOURCE_ID;
   DBMS_OUTPUT.PUT_LINE('付款计划中间表：' || V_COUNT || ' 条记录');

   -- AP标准表统计
   SELECT COUNT(*) INTO V_COUNT
     FROM AP.AP_INVOICES_ALL
    WHERE INVOICE_NUM = P_INVOICE_NUM;
   DBMS_OUTPUT.PUT_LINE('AP标准发票表 ：' || V_COUNT || ' 条记录');

   DBMS_OUTPUT.PUT_LINE('================================================================================');
   DBMS_OUTPUT.PUT_LINE('查询完成！');
   DBMS_OUTPUT.PUT_LINE('================================================================================');

EXCEPTION
   WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('');
      DBMS_OUTPUT.PUT_LINE('【错误】查询失败：' || SQLERRM);
      RAISE;
END;
/
