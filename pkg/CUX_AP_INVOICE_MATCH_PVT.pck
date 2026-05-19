
  CREATE OR REPLACE EDITIONABLE PACKAGE "APPS"."CUX_AP_INVOICE_MATCH_PVT" IS

   /**************************************************************************
   REM Copyright (c) 2019 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : CUX_AP_INVOICE_MATCH_PVT
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              : 发票匹配
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2019-11-22 echizen        First Version
   REM
   REM **************************************************************************/

   /*==================================================
   Procedure Name :
       INIT_LINE_DATA
   Description:
       初始化行数据
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE INIT_LINE_DATA(P_HEADER_ID         IN NUMBER,
                            P_GL_DATE           IN DATE,
                            P_ORG_ID            IN NUMBER,
                            P_VENDOR_ID         IN NUMBER,
                            P_VENDOR_SITE_ID    IN NUMBER,
                            P_CURRENCY_CODE     IN VARCHAR2,
                            P_RECEIVE_OP_DATE_F IN DATE,
                            P_RECEIVE_OP_DATE_T IN DATE,
                            P_REC_RET_DATE_F    IN DATE DEFAULT NULL,
                            P_REC_RET_DATE_T    IN DATE DEFAULT NULL,
                            P_PO_NUMBER         IN VARCHAR2,
                            P_RECEIVE_NUMBER    IN VARCHAR2,
                            P_ITEM_ID           IN NUMBER DEFAULT NULL,
                            X_RETURN_STATUS     OUT VARCHAR2,
                            X_MSG_DATA          OUT VARCHAR2);

   /*==================================================
   Procedure Name :
       create_invoice
   Description:
       创建发票
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE CREATE_INVOICE(P_HEADER_ID     IN NUMBER,
                            P_ORG_ID        IN NUMBER,
                            X_RETURN_STATUS OUT VARCHAR2,
                            X_MSG_DATA      OUT VARCHAR2);

   /*==================================================
   Procedure Name :
       UPDATE_CHECK_FLAG
   Description:
       更新全选标识，
   Argument:

   History:
       1.00  2019-07-23  ECHIZEN  Creation
   ==================================================*/
   PROCEDURE UPDATE_CHECK_FLAG(P_WHERE_CLAUSE          IN VARCHAR2,
                               L_CHECK_FLAG            IN VARCHAR2,
                               X_RECEIVE_QUANTITY_SUM  OUT NUMBER,
                               X_BILL_QUANTITY_SUM     OUT NUMBER,
                               X_BILL_AMOUNT_SUM       OUT NUMBER,
                               X_NET_BILL_QUANTITY_SUM OUT NUMBER,
                               X_NET_BILL_AMOUNT_SUM   OUT NUMBER);

   /*==================================================
   Procedure Name :
       VALIDATE_DATA
   Description:
       检验数据
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE VALIDATE_DATA(P_HEADER_ID     IN NUMBER,
                           X_RETURN_STATUS OUT VARCHAR2,
                           X_MSG_DATA      OUT VARCHAR2);

   FUNCTION VALIDATE_RETURN_DATA(P_TRANSACTION_ID     IN NUMBER,
                                 P_RCV_TRANSACTION_ID IN NUMBER) RETURN VARCHAR2;

   /*==================================================
   Procedure Name :
       POPULATE_RECT_QTY
   Description:
       标准分配界面获取可开票数量
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE POPULATE_RECT_QTY(P_RCV_TRANSACTION_ID    IN NUMBER,
                               P_RECEIPT_REQUIRED_FLAG IN VARCHAR2,
                               X_QTY_INVOICED          OUT NUMBER,
                               X_RECT_QTY_BILLED       OUT NUMBER);

END CUX_AP_INVOICE_MATCH_PVT;
/


  CREATE OR REPLACE EDITIONABLE PACKAGE BODY "APPS"."CUX_AP_INVOICE_MATCH_PVT" IS
   /**************************************************************************
   REM Copyright (c) 2018 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : CUX_AR_INVOICE_PVT
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              : 发票匹配
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2019-08-15   ECHIZEN_HUA   First Version
   REM
   REM **************************************************************************/
   G_PKG_NAME  CONSTANT VARCHAR2(30) := 'CUX_AP_INVOICE_MATCH_PVT';
   G_MRP_DEBUG CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('MRP_DEBUG'), 'N'); --MRP：调试模型
   G_DEBUG     CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'), 'N'); --FND：启用调试日志
   G_LOG_LEVEL CONSTANT NUMBER := FND_LOG.G_CURRENT_RUNTIME_LEVEL;

   G_USER_ID    NUMBER := FND_GLOBAL.USER_ID;
   G_RESP_ID    NUMBER := FND_PROFILE.VALUE('RESP_ID');
   G_APPL_ID    NUMBER := FND_PROFILE.VALUE('RESP_APPL_ID');
   G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;

   G_LOGIN_ID   NUMBER := FND_GLOBAL.LOGIN_ID;
   G_PGM_APP_ID NUMBER := FND_GLOBAL.PROG_APPL_ID;
   G_PGM_ID     NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;

   /*=============================================================================
   Procedure :  LOG
   Purpose : 日志信息
   ===============================================================================*/
   PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.LOG, P_MSG);
   END LOG_MSG;

   /*============================================================================
   Procedure :  OUTPUT
   Purpose : 输出信息
   ==============================================================================*/
   PROCEDURE OUT_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.OUTPUT, P_MSG);
   END OUT_MSG;

   /*==================================================
   Procedure Name :
       raise_exception
   Description:
        raise_exception

   Argument:

   History:
       1.00  2019-07-23  ECHIZEN  Creation
   ==================================================*/
   PROCEDURE RAISE_EXCEPTION(P_RETURN_STATUS VARCHAR2) IS
   BEGIN
      IF (P_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (P_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
   END RAISE_EXCEPTION;

   /*============================================================================
   Procedure :  DEBUG
   Purpose : 调试输出
   ==============================================================================*/
   PROCEDURE DEBUG(LINE       IN VARCHAR2,
                   MSG_MODULE IN VARCHAR2 DEFAULT G_PKG_NAME,
                   MSG_LEVEL  IN NUMBER DEFAULT FND_LOG.LEVEL_STATEMENT) IS

      L_MSG_LEVEL      NUMBER;
      L_MSG_MODULE     VARCHAR2(256);
      L_BEG_END_SUFFIX VARCHAR2(15);
      L_ORG_CNT        NUMBER;
      L_LINE           VARCHAR2(32767);
   BEGIN
      L_LINE := SUBSTRB(LINE, 1, 500);

      L_MSG_LEVEL  := MSG_LEVEL;
      L_MSG_MODULE := MSG_MODULE;

      IF G_MRP_DEBUG = 'Y' THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, G_PKG_NAME || ':' || L_LINE);
      ELSIF (INSTRB(UPPER(L_LINE), 'EXCEPTION') <> 0) THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, G_PKG_NAME || ' :' || L_LINE);
      END IF;

      IF (INSTRB(UPPER(L_LINE), 'EXCEPTION') <> 0) THEN
         L_MSG_LEVEL := FND_LOG.LEVEL_EXCEPTION;
      END IF;

      IF L_MSG_LEVEL <> FND_LOG.LEVEL_EXCEPTION AND G_DEBUG = 'N' THEN
         RETURN;
      END IF;

      IF (L_MSG_LEVEL >= FND_LOG.G_CURRENT_RUNTIME_LEVEL) THEN
         FND_LOG.STRING(L_MSG_LEVEL, L_MSG_MODULE, SUBSTRB(LINE, 1, 4000));
      END IF;

   EXCEPTION
      WHEN OTHERS THEN
         RAISE;
   END DEBUG;

   -----------------------------------------------------------------------------
   -- Start of comments                                                       --
   --                                                                         --
   -- PROCEDURE                                                               --
   --  Print_MessageStack                                                     --
   --           This procedure is called from Match_RevenueCogs() to spit out --
   --           the contents of the message stack to the log file.            --
   --                                                                         --
   -- VERSION 1.0                                                             --
   --                                                                         --
   -- PARAMETERS                                                              --
   --     none                                                                --
   --                                                                         --
   -- HISTORY:                                                                --
   --    05/17/05     Bryan Kuntz      Created                                --
   -- End of comments                                                         --
   -----------------------------------------------------------------------------
   PROCEDURE PRINT_MESSAGESTACK IS
      L_MSG_COUNT NUMBER;
      L_MSG_DATA  VARCHAR2(8000);
   BEGIN
      FND_MSG_PUB.COUNT_AND_GET(P_COUNT   => L_MSG_COUNT,
                                P_DATA    => L_MSG_DATA,
                                P_ENCODED => FND_API.G_FALSE);
      IF (L_MSG_COUNT > 1) THEN
         FOR I IN 1 .. L_MSG_COUNT
         LOOP
            L_MSG_DATA := FND_MSG_PUB.GET(I, FND_API.G_FALSE);
            FND_FILE.PUT_LINE(FND_FILE.LOG, L_MSG_DATA);
         END LOOP;
      ELSIF (L_MSG_COUNT = 1) THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, L_MSG_DATA);
      END IF;

      -- Reinitialize the message list
      FND_MSG_PUB.INITIALIZE;

   END PRINT_MESSAGESTACK;

   /*==================================================
   Procedure Name :
       GET_TRANSACTION_QUANTITYS_HIS
   Description:
       获取事务处理数量-历史
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE GET_TRANSACTION_QUANTITYS_HIS(P_ORG_ID           IN NUMBER,
                                           P_TRANSACTION_ID   IN NUMBER,
                                           P_TRANSACTION_TYPE IN VARCHAR2,
                                           X_BILL_QUANTITY    OUT NUMBER,
                                           X_RETURN_STATUS    OUT VARCHAR2,
                                           X_MSG_DATA         OUT VARCHAR2) IS
      L_API_NAME  VARCHAR2(250) := 'GET_TRANSACTION_QUANTITYS_HIS';
      X_MSG_COUNT NUMBER;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      SELECT SUM(NVL(CAMB.BILL_QUANTITY, 0))
        INTO X_BILL_QUANTITY
        FROM CUX_AP_MATCH_PO_BILL_HIS CAMB,
             CUX_AP_INVOICE_LINES_ALL CAIL
       WHERE 1 = 1
         AND CAMB.HEADER_ID = CAIL.HEADER_ID
         AND CAMB.LINE_ID = CAIL.LINE_ID
         AND CAIL.TRANSACTION_TYPE = P_TRANSACTION_TYPE
         AND CAMB.TRANSTION_ID = P_TRANSACTION_ID
         AND CAMB.ORG_ID = P_ORG_ID
         AND NOT EXISTS
       (SELECT 1
                FROM AP_INVOICES_ALL            AIA,
                     AP_INVOICE_LINES_ALL       AILA,
                     CUX_AP_INVOICE_HEADERS_ALL CAIH
               WHERE 1 = 1
                 AND AIA.INVOICE_ID = AILA.INVOICE_ID
                 AND CAIH.INVOICE_NUMBER = AIA.INVOICE_NUM
                 AND CAIH.HEADER_ID = CAMB.HEADER_ID
                 AND AIA.ORG_ID = P_ORG_ID
                 AND AILA.PO_HEADER_ID = CAMB.PO_HEADER_ID
                 AND AILA.PO_LINE_ID = CAMB.PO_LINE_ID
                 AND AILA.RCV_TRANSACTION_ID = AILA.RCV_TRANSACTION_ID
                 AND AILA.INVENTORY_ITEM_ID = CAMB.ITEM_ID
                 AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                         AIA.INVOICE_AMOUNT,
                                                         AIA.PAYMENT_STATUS_FLAG,
                                                         AIA.INVOICE_TYPE_LOOKUP_CODE) = 'CANCELLED');

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         X_MSG_DATA      := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         X_MSG_DATA      := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         X_MSG_DATA      := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
   END GET_TRANSACTION_QUANTITYS_HIS;

   /*==================================================
   Procedure Name :
       POPULATE_RECT_QTY
   Description:
       标准分配界面获取可开票数量
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE POPULATE_RECT_QTY(P_RCV_TRANSACTION_ID    IN NUMBER,
                               P_RECEIPT_REQUIRED_FLAG IN VARCHAR2,
                               X_QTY_INVOICED          OUT NUMBER,
                               X_RECT_QTY_BILLED       OUT NUMBER) IS
      L_ORDERED_PO_QTY     NUMBER;
      L_CANCELLED_PO_QTY   NUMBER;
      L_RECEIVED_PO_QTY    NUMBER;
      L_CORRECTED_PO_QTY   NUMBER;
      L_DELIVERED_PO_QTY   NUMBER;
      L_RTV_PO_QTY         NUMBER;
      L_BILLED_PO_QTY      NUMBER;
      L_ACCEPTED_PO_QTY    NUMBER;
      L_REJECTED_PO_QTY    NUMBER;
      L_ORDERED_TXN_QTY    NUMBER;
      L_CANCELLED_TXN_QTY  NUMBER;
      L_RECEIVED_QTY       NUMBER;
      L_CORRECTED_QTY      NUMBER;
      L_DELIVERED_TXN_QTY  NUMBER;
      L_RTV_TXN_QTY        NUMBER;
      L_BILLED_TXN_QTY     NUMBER;
      L_ACCEPTED_TXN_QTY   NUMBER;
      L_REJECTED_TXN_QTY   NUMBER;
      L_RECT_QTY_RECVD     NUMBER;
      L_RECT_QTY_BILLED    NUMBER;
      L_RECT_QTY_RETURNED  NUMBER;
      L_RECT_QTY_ACCEPTED  NUMBER;
      L_RECT_NET_QTY_RECVD NUMBER;
   BEGIN
      -- call the po api to get the following quantities

      RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(TOP_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
                                             ORDERED_PO_QTY     => L_ORDERED_PO_QTY,
                                             CANCELLED_PO_QTY   => L_CANCELLED_PO_QTY,
                                             RECEIVED_PO_QTY    => L_RECEIVED_PO_QTY,
                                             CORRECTED_PO_QTY   => L_CORRECTED_PO_QTY,
                                             DELIVERED_PO_QTY   => L_DELIVERED_PO_QTY,
                                             RTV_PO_QTY         => L_RTV_PO_QTY,
                                             BILLED_PO_QTY      => L_BILLED_PO_QTY,
                                             ACCEPTED_PO_QTY    => L_ACCEPTED_PO_QTY,
                                             REJECTED_PO_QTY    => L_REJECTED_PO_QTY,
                                             ORDERED_TXN_QTY    => L_ORDERED_TXN_QTY,
                                             CANCELLED_TXN_QTY  => L_CANCELLED_TXN_QTY,
                                             RECEIVED_TXN_QTY   => L_RECEIVED_QTY,
                                             CORRECTED_TXN_QTY  => L_CORRECTED_QTY,
                                             DELIVERED_TXN_QTY  => L_DELIVERED_TXN_QTY,
                                             RTV_TXN_QTY        => L_RTV_TXN_QTY,
                                             BILLED_TXN_QTY     => L_BILLED_TXN_QTY,
                                             ACCEPTED_TXN_QTY   => L_ACCEPTED_TXN_QTY,
                                             REJECTED_TXN_QTY   => L_REJECTED_TXN_QTY);

      --:RECEIPT_MATCH.PO_QTY_ORDERED := NVL(L_ORDERED_PO_QTY, 0) - NVL(L_CANCELLED_PO_QTY, 0);

      -- 2319154 fbreslin: If receipt is not required and qty received = 0, then qty received = N/A

      IF NVL(P_RECEIPT_REQUIRED_FLAG, 'N') = 'N' THEN
         IF NVL(L_RECEIVED_QTY, 0) + NVL(L_CORRECTED_QTY, 0) = 0 THEN
            L_RECT_QTY_RECVD := NULL; -- Bug16052678
         ELSE
            L_RECT_QTY_RECVD := NVL(L_RECEIVED_QTY, 0) + NVL(L_CORRECTED_QTY, 0);
         END IF;
      ELSE
         L_RECT_QTY_RECVD := NVL(L_RECEIVED_QTY, 0) + NVL(L_CORRECTED_QTY, 0);
      END IF;

      X_RECT_QTY_BILLED   := NVL(L_BILLED_TXN_QTY, 0);
      L_RECT_QTY_RETURNED := NVL(L_RTV_TXN_QTY, 0);

      -- 2319154 fbreslin: If receipt is not required and qty inspected = 0, then qty inspected = N/A

      /*IF NVL(P_INSPECTION_REQUIRED_FLAG, 'N') = 'N' THEN
         IF NVL(L_ACCEPTED_TXN_QTY, 0) = 0 THEN
            L_RECT_QTY_ACCEPTED := :PARAMETER.NLS_NOT_APPLICABLE;
         ELSE
            L_RECT_QTY_ACCEPTED := NVL(L_ACCEPTED_TXN_QTY, 0);
         END IF;
      ELSE
         L_RECT_QTY_ACCEPTED := NVL(L_ACCEPTED_TXN_QTY, 0);
      END IF;*/

      L_RECT_NET_QTY_RECVD := L_RECT_QTY_RECVD - NVL(L_RECT_QTY_RETURNED, 0);

      X_QTY_INVOICED := NVL(L_RECT_NET_QTY_RECVD, 0) --Bug 7370217
                        - NVL(X_RECT_QTY_BILLED, 0);
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END POPULATE_RECT_QTY;

   /*==================================================
   Procedure Name :
       GET_TRANSACTION_QUANTITYS
   Description:
       获取事务处理数量
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE GET_TRANSACTION_QUANTITYS(P_RCV_TRANSACTION_ID IN NUMBER,
                                       X_ORDERED_PO_QTY     OUT NUMBER,
                                       X_BILLED_TXN_QTY     OUT NUMBER,
                                       X_RECEIVED_TXN_QTY   OUT NUMBER,
                                       X_RTV_TXN_QTY        OUT NUMBER,
                                       X_DELIVERED_TXN_QTY  OUT NUMBER,
                                       X_ACCEPTED_TXN_QTY   OUT NUMBER,
                                       X_MSG_COUNT          OUT NUMBER,
                                       X_RETURN_STATUS      OUT VARCHAR2,
                                       X_MSG_DATA           OUT VARCHAR2) IS
      L_API_NAME          VARCHAR2(250) := 'GET_TRANSACTION_QUANTITYS';
      L_ORDERED_PO_QTY    NUMBER;
      L_CANCELLED_PO_QTY  NUMBER;
      L_RECEIVED_PO_QTY   NUMBER;
      L_CORRECTED_PO_QTY  NUMBER;
      L_DELIVERED_PO_QTY  NUMBER;
      L_RTV_PO_QTY        NUMBER;
      L_BILLED_PO_QTY     NUMBER;
      L_ACCEPTED_PO_QTY   NUMBER;
      L_REJECTED_PO_QTY   NUMBER;
      L_ORDERED_TXN_QTY   NUMBER;
      L_CANCELLED_TXN_QTY NUMBER;
      L_RECEIVED_QTY      NUMBER;
      L_CORRECTED_QTY     NUMBER;
      L_DELIVERED_TXN_QTY NUMBER;
      L_RTV_TXN_QTY       NUMBER;
      L_BILLED_TXN_QTY    NUMBER;
      L_ACCEPTED_TXN_QTY  NUMBER;
      L_REJECTED_TXN_QTY  NUMBER;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(TOP_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
                                             ORDERED_PO_QTY     => X_ORDERED_PO_QTY,
                                             CANCELLED_PO_QTY   => L_CANCELLED_PO_QTY,
                                             RECEIVED_PO_QTY    => L_RECEIVED_PO_QTY,
                                             CORRECTED_PO_QTY   => L_CORRECTED_PO_QTY,
                                             DELIVERED_PO_QTY   => L_DELIVERED_PO_QTY,
                                             RTV_PO_QTY         => L_RTV_PO_QTY,
                                             BILLED_PO_QTY      => L_BILLED_PO_QTY,
                                             ACCEPTED_PO_QTY    => L_ACCEPTED_PO_QTY,
                                             REJECTED_PO_QTY    => L_REJECTED_PO_QTY,
                                             ORDERED_TXN_QTY    => L_ORDERED_TXN_QTY,
                                             CANCELLED_TXN_QTY  => L_CANCELLED_TXN_QTY,
                                             RECEIVED_TXN_QTY   => X_RECEIVED_TXN_QTY,
                                             CORRECTED_TXN_QTY  => L_CORRECTED_QTY,
                                             DELIVERED_TXN_QTY  => X_DELIVERED_TXN_QTY,
                                             RTV_TXN_QTY        => X_RTV_TXN_QTY,
                                             BILLED_TXN_QTY     => X_BILLED_TXN_QTY,
                                             ACCEPTED_TXN_QTY   => X_ACCEPTED_TXN_QTY,
                                             REJECTED_TXN_QTY   => L_REJECTED_TXN_QTY);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END GET_TRANSACTION_QUANTITYS;

   /*==================================================
   Procedure Name :
       UPDATE_HEADER
   Description:
       更新头表
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE UPDATE_HEADER(P_HEADER_ID             IN NUMBER,
                           P_INF_INVOICE_HEADER_ID IN VARCHAR2 DEFAULT NULL,
                           P_INVOICE_STSTUS        IN VARCHAR2 DEFAULT NULL,
                           P_PROCESS_STATUS        IN VARCHAR2 DEFAULT NULL,
                           P_PROCESS_MSG           IN VARCHAR2 DEFAULT NULL) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'UPDATE_HEADER';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'UPDATE_HEADER_SP';
   BEGIN
      UPDATE CUX_AP_INVOICE_HEADERS_ALL CAIH
         SET CAIH.PROCESS_STATUS    = NVL(P_PROCESS_STATUS, CAIH.PROCESS_STATUS),
             CAIH.PROCESS_MESSAGE   = NVL(P_PROCESS_MSG, CAIH.PROCESS_MESSAGE),
             CAIH.PROCESS_DATE      = SYSDATE,
             CAIH.LAST_UPDATE_DATE  = SYSDATE,
             CAIH.LAST_UPDATE_LOGIN = G_LOGIN_ID,
             CAIH.LAST_UPDATED_BY   = G_USER_ID,
             CAIH.SOURCE_LINE_ID    = NVL(P_INF_INVOICE_HEADER_ID, CAIH.SOURCE_LINE_ID),
             CAIH.INVOICE_STATUS    = NVL(P_INVOICE_STSTUS, CAIH.INVOICE_STATUS)
       WHERE 1 = 1
         AND CAIH.HEADER_ID = P_HEADER_ID;

      COMMIT;
   END UPDATE_HEADER;

   /*==================================================
   Procedure Name :
       UPDATE_LINE
   Description:
       更新头表
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE UPDATE_LINE(P_HEADER_ID           IN NUMBER,
                         P_PROCESS_GROUP_ID    IN NUMBER DEFAULT NULL,
                         P_LINE_ID             IN NUMBER DEFAULT NULL,
                         P_INF_INVOICE_LINE_ID IN NUMBER DEFAULT NULL,
                         P_RCV_TRANSACTION_ID  IN NUMBER DEFAULT NULL,
                         P_PO_HEADER_ID        IN NUMBER DEFAULT NULL,
                         P_PO_LINE_ID          IN NUMBER DEFAULT NULL,
                         P_LINE_LOCATION_ID    IN NUMBER DEFAULT NULL,
                         P_ITEM_ID             IN NUMBER DEFAULT NULL,
                         P_RECEIPT_NUMBER      IN VARCHAR2 DEFAULT NULL,
                         P_PROCESS_STATUS      IN VARCHAR2 DEFAULT NULL,
                         P_PROCESS_MSG         IN VARCHAR2 DEFAULT NULL) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'UPDATE_LINE';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'UPDATE_LINE_SP';
   BEGIN
      UPDATE CUX_AP_INVOICE_LINES_ALL CAIL
         SET CAIL.PROCESS_STATUS    = P_PROCESS_STATUS,
             CAIL.PROCESS_MESSAGE   = P_PROCESS_MSG,
             CAIL.PROCESS_DATE      = SYSDATE,
             CAIL.LAST_UPDATE_DATE  = SYSDATE,
             CAIL.LAST_UPDATE_LOGIN = G_LOGIN_ID,
             CAIL.LAST_UPDATED_BY   = G_USER_ID,
             CAIL.SOURCE_LINE_ID    = NVL(P_INF_INVOICE_LINE_ID, CAIL.SOURCE_LINE_ID)
       WHERE 1 = 1
         AND CAIL.HEADER_ID = P_HEADER_ID
            --AND CAIL.PROCESS_GROUP_ID = P_PROCESS_GROUP_ID
         AND CAIL.LINE_ID = NVL(P_LINE_ID, CAIL.LINE_ID)
         AND CAIL.RCV_TRANSACTION_ID = NVL(P_RCV_TRANSACTION_ID, CAIL.RCV_TRANSACTION_ID)
         AND CAIL.PO_HEADER_ID = NVL(P_PO_HEADER_ID, CAIL.PO_HEADER_ID)
         AND CAIL.PO_LINE_ID = NVL(P_PO_LINE_ID, CAIL.PO_LINE_ID)
         AND CAIL.PO_LINE_LOCATION_ID = NVL(P_LINE_LOCATION_ID, CAIL.PO_LINE_LOCATION_ID)
         AND CAIL.ITEM_ID = NVL(P_ITEM_ID, CAIL.ITEM_ID)
         AND CAIL.RECEIVE_NUMBER = NVL(P_RECEIPT_NUMBER, CAIL.RECEIVE_NUMBER);

      COMMIT;
   END UPDATE_LINE;

   /*==================================================
   Procedure Name :
       DELETE_LINE
   Description:
       删除行表
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE DELETE_LINE(P_HEADER_ID        IN NUMBER,
                         P_PROCESS_GROUP_ID IN NUMBER DEFAULT NULL,
                         P_LINE_ID          IN NUMBER DEFAULT NULL,
                         P_CHECK            IN VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'DELETE_LINE';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'DELETE_LINE_SP';
   BEGIN
      DELETE FROM CUX_AP_INVOICE_LINES_ALL CAIL
       WHERE 1 = 1
         AND CAIL.HEADER_ID = P_HEADER_ID
            --AND CAIL.PROCESS_GROUP_ID = P_PROCESS_GROUP_ID
         AND CAIL.LINE_ID = NVL(P_LINE_ID, CAIL.LINE_ID)
         AND NVL(CAIL.CHECKS, 'N') = P_CHECK;

      COMMIT;
   END DELETE_LINE;

   /*==================================================
   Procedure Name :
       INSERT_BILL_HIS
   Description:
       插入开票历史表
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE INSERT_BILL_HIS(P_AP_MATCH_PO_BILL_HIS IN CUX_AP_MATCH_PO_BILL_HIS%ROWTYPE,
                             X_RETURN_STATUS        OUT VARCHAR2,
                             X_MSG_DATA             OUT VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'INSERT_BILL_HIS';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'INSERT_BILL_HIS_SP';
      X_MSG_COUNT NUMBER;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      INSERT INTO APPS.CUX_AP_MATCH_PO_BILL_HIS
      VALUES P_AP_MATCH_PO_BILL_HIS;

      COMMIT;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         X_MSG_DATA      := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         X_MSG_DATA      := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
      WHEN OTHERS THEN
         ROLLBACK;
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         X_MSG_DATA      := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
   END INSERT_BILL_HIS;

   /*==================================================
   Procedure Name :
       GET_HEADER_ERROR_MSG
   Description:
       获取头错误信息
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   FUNCTION GET_HEADER_ERROR_MSG(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2 IS
      L_ERROR_MSG VARCHAR2(4000);

      CURSOR CUR_INTERFACE_HEAD IS
         SELECT NVL(FLV.DESCRIPTION, A.REJECT_LOOKUP_CODE) ERR_MSG
           FROM AP_INTERFACE_REJECTIONS A,
                AP_INVOICES_INTERFACE   B,
                FND_LOOKUP_VALUES       FLV
          WHERE A.PARENT_ID = B.INVOICE_ID
            AND A.PARENT_TABLE = 'AP_INVOICES_INTERFACE'
            AND FLV.LOOKUP_TYPE(+) = 'REJECT CODE'
            AND FLV.LOOKUP_CODE(+) = A.REJECT_LOOKUP_CODE
            AND FLV.LANGUAGE(+) = 'ZHS'
            AND B.INVOICE_ID = P_INVOICE_ID;

      CURSOR CUR_INTERFACE_LINE IS
         SELECT NVL(FLV.DESCRIPTION, A.REJECT_LOOKUP_CODE) || ' ' || PHA.SEGMENT1 ERR_MSG
           FROM AP_INTERFACE_REJECTIONS    A,
                AP_INVOICES_INTERFACE      B,
                AP_INVOICE_LINES_INTERFACE C,
                FND_LOOKUP_VALUES          FLV,
                PO_HEADERS_ALL             PHA
          WHERE A.PARENT_ID = C.INVOICE_LINE_ID
            AND C.INVOICE_ID = B.INVOICE_ID
            AND A.PARENT_TABLE = 'AP_INVOICE_LINES_INTERFACE'
            AND FLV.LOOKUP_TYPE(+) = 'REJECT CODE'
            AND FLV.LOOKUP_CODE(+) = A.REJECT_LOOKUP_CODE
            AND C.PO_HEADER_ID = PHA.PO_HEADER_ID(+)
            AND FLV.LANGUAGE(+) = 'ZHS'
            AND B.INVOICE_ID = P_INVOICE_ID;
   BEGIN
      L_ERROR_MSG := NULL;
      --获取头信息
      FOR REC_HEAD IN CUR_INTERFACE_HEAD
      LOOP
         IF CUR_INTERFACE_HEAD%ROWCOUNT = 1 THEN
            L_ERROR_MSG := ' 发票头信息:';
         END IF;
         L_ERROR_MSG := L_ERROR_MSG || REC_HEAD.ERR_MSG;
      END LOOP;

      FOR REC_LINE IN CUR_INTERFACE_LINE
      LOOP
         IF CUR_INTERFACE_LINE%ROWCOUNT = 1 THEN
            L_ERROR_MSG := L_ERROR_MSG || ' 发票行信息:';
         END IF;
         L_ERROR_MSG := L_ERROR_MSG || REC_LINE.ERR_MSG;
      END LOOP;
      RETURN L_ERROR_MSG;
   END GET_HEADER_ERROR_MSG;

   /*==================================================
   Procedure Name :
       GET_LINE_ERROR_MSG
   Description:
       获取头错误信息
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   FUNCTION GET_LINE_ERROR_MSG(P_INVOICE_ID      IN NUMBER,
                               P_INVOICE_LINE_ID IN NUMBER) RETURN VARCHAR2 IS
      L_ERROR_MSG VARCHAR2(4000);

      CURSOR CUR_INTERFACE_LINE IS
         SELECT NVL(FLV.DESCRIPTION, A.REJECT_LOOKUP_CODE) ERR_MSG
           FROM AP_INTERFACE_REJECTIONS    A,
                AP_INVOICES_INTERFACE      B,
                AP_INVOICE_LINES_INTERFACE C,
                FND_LOOKUP_VALUES          FLV
          WHERE A.PARENT_ID = C.INVOICE_LINE_ID
            AND C.INVOICE_ID = B.INVOICE_ID
            AND A.PARENT_TABLE = 'AP_INVOICE_LINES_INTERFACE'
            AND FLV.LOOKUP_TYPE(+) = 'REJECT CODE'
            AND FLV.LOOKUP_CODE(+) = A.REJECT_LOOKUP_CODE
            AND FLV.LANGUAGE(+) = 'ZHS'
            AND B.INVOICE_ID = P_INVOICE_ID
            AND C.INVOICE_LINE_ID = P_INVOICE_LINE_ID;

   BEGIN
      L_ERROR_MSG := NULL;

      FOR REC_LINE IN CUR_INTERFACE_LINE
      LOOP
         IF CUR_INTERFACE_LINE%ROWCOUNT = 1 THEN
            L_ERROR_MSG := L_ERROR_MSG || ' 发票行信息:';
         END IF;

         L_ERROR_MSG := L_ERROR_MSG || REC_LINE.ERR_MSG;
      END LOOP;
      RETURN L_ERROR_MSG;
   END GET_LINE_ERROR_MSG;

   /*==================================================
   Procedure Name :
       UPDATE_CHECK_FLAG
   Description:
       更新全选标识，
   Argument:

   History:
       1.00  2019-07-23  ECHIZEN  Creation
   ==================================================*/
   PROCEDURE UPDATE_CHECK_FLAG(P_WHERE_CLAUSE          IN VARCHAR2,
                               L_CHECK_FLAG            IN VARCHAR2,
                               X_RECEIVE_QUANTITY_SUM  OUT NUMBER,
                               X_BILL_QUANTITY_SUM     OUT NUMBER,
                               X_BILL_AMOUNT_SUM       OUT NUMBER,
                               X_NET_BILL_QUANTITY_SUM OUT NUMBER,
                               X_NET_BILL_AMOUNT_SUM   OUT NUMBER) IS
      L_UPDATE_SQL  VARCHAR2(2000);
      L_SELECT_SQL1 VARCHAR2(2000);
      L_SELECT_SQL2 VARCHAR2(2000);

      TYPE L_CUX_AP_INVOICE_LINES_ALL_TBL IS TABLE OF CUX_AP_INVOICE_LINES_ALL_V%ROWTYPE INDEX BY BINARY_INTEGER;
      L_CUX_AP_INVOICE_LINES_ALL L_CUX_AP_INVOICE_LINES_ALL_TBL;

      TYPE CUR_SELECT IS REF CURSOR;
      CURS CUR_SELECT;
   BEGIN
      X_RECEIVE_QUANTITY_SUM  := NULL;
      X_BILL_QUANTITY_SUM     := NULL;
      X_BILL_AMOUNT_SUM       := NULL;
      X_NET_BILL_QUANTITY_SUM := NULL;
      X_NET_BILL_AMOUNT_SUM   := NULL;

      IF L_CHECK_FLAG = 'Y' THEN
         L_UPDATE_SQL := 'UPDATE CUX_AP_INVOICE_LINES_ALL_V CAIL SET CAIL.CHECKS = ''' ||
                         L_CHECK_FLAG || ''',CAIL.BILL_QUANTITY = CAIL.NET_BILL_QUANTITY, CAIL.BILL_AMOUNT = CAIL.NET_BILL_QUANTITY * CAIL.UNIT_PRICE
                         ,CAIL.NET_BILL_QUANTITY = 0,CAIL.NET_BILL_AMOUNT = 0,CAIL.ATTRIBUTE1 = CAIL.NET_BILL_QUANTITY,
                          CAIL.ATTRIBUTE2 = CAIL.NET_BILL_AMOUNT,
                          CAIL.ATTRIBUTE3 = CAIL.UNIT_PRICE
                          WHERE ' || P_WHERE_CLAUSE;
      ELSE
         L_UPDATE_SQL := 'UPDATE CUX_AP_INVOICE_LINES_ALL_V CAIL SET CAIL.CHECKS = ''' ||
                         L_CHECK_FLAG ||
                         ''',CAIL.BILL_QUANTITY =0,  CAIL.BILL_AMOUNT = 0
                         ,CAIL.NET_BILL_QUANTITY = CAIL.ATTRIBUTE1,CAIL.NET_BILL_AMOUNT = CAIL.ATTRIBUTE2 WHERE ' ||
                         P_WHERE_CLAUSE;
      END IF;

      EXECUTE IMMEDIATE L_UPDATE_SQL;

      IF L_CHECK_FLAG = 'Y' THEN
         L_SELECT_SQL1 := 'SELECT SUM(CAIL.RECEIVE_QUANTITY) RECEIVE_QUANTITY_SUM,
       SUM(CAIL.BILL_QUANTITY) BILL_QUANTITY_SUM,
       SUM(CAIL.BILL_AMOUNT) BILL_AMOUNT_SUM,
       SUM(CAIL.NET_BILL_QUANTITY) NET_BILL_QUANTITY_SUM,
       SUM(CAIL.NET_BILL_AMOUNT) NET_BILL_AMOUNT_SUM
      FROM CUX_AP_INVOICE_LINES_ALL_V CAIL WHERE ' || P_WHERE_CLAUSE;

         EXECUTE IMMEDIATE L_SELECT_SQL1
            INTO X_RECEIVE_QUANTITY_SUM, X_BILL_QUANTITY_SUM, X_BILL_AMOUNT_SUM, X_NET_BILL_QUANTITY_SUM, X_NET_BILL_AMOUNT_SUM;

      END IF;

      L_SELECT_SQL2 := 'SELECT * FROM CUX_AP_INVOICE_LINES_ALL_V CAIL WHERE ' || P_WHERE_CLAUSE;

      OPEN CURS FOR L_SELECT_SQL2;

      FETCH CURS BULK COLLECT
         INTO L_CUX_AP_INVOICE_LINES_ALL;

      --DELETE FROM CUX_AR_INVOICE_HEADERS_TEMP;
      FOR I IN 1 .. L_CUX_AP_INVOICE_LINES_ALL.COUNT
      LOOP
         IF L_CHECK_FLAG = 'Y' THEN
            INSERT INTO CUX_AP_INVOICE_MATH_TEMP
               (HEADER_ID,
                LINE_ID,
                RECEIVE_QUANTITY,
                BILL_QUANTITY,
                BILL_AMOUNT,
                NET_BILL_QUANTITY,
                NET_BILL_AMOUNT,
                TRANSACTION_ID,
                CHECKS)
            VALUES
               (L_CUX_AP_INVOICE_LINES_ALL(I).HEADER_ID,
                L_CUX_AP_INVOICE_LINES_ALL(I).LINE_ID,
                L_CUX_AP_INVOICE_LINES_ALL(I).RECEIVE_QUANTITY,
                L_CUX_AP_INVOICE_LINES_ALL(I).BILL_QUANTITY,
                L_CUX_AP_INVOICE_LINES_ALL(I).BILL_AMOUNT,
                L_CUX_AP_INVOICE_LINES_ALL(I).NET_BILL_QUANTITY,
                L_CUX_AP_INVOICE_LINES_ALL(I).NET_BILL_AMOUNT,
                L_CUX_AP_INVOICE_LINES_ALL(I).TRANSACTION_ID,
                L_CHECK_FLAG);
         ELSE
            DELETE FROM CUX_AP_INVOICE_MATH_TEMP T
             WHERE T.HEADER_ID = L_CUX_AP_INVOICE_LINES_ALL(I).HEADER_ID;
         END IF;
      END LOOP;

      CLOSE CURS;

      COMMIT;
   END UPDATE_CHECK_FLAG;

   /*==================================================
   Procedure Name :
       VALIDATE_RETURN_DATA
   Description:
       检验是否退货数据
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   FUNCTION VALIDATE_RETURN_DATA(P_TRANSACTION_ID     IN NUMBER,
                                 P_RCV_TRANSACTION_ID IN NUMBER) RETURN VARCHAR2 IS
      L_RETURN_NUM  NUMBER;
      L_RETRUN_FLAG VARCHAR2(2) := 'N';
   BEGIN
      SELECT ROW_NUM
        INTO L_RETURN_NUM
        FROM (SELECT ROWNUM ROW_NUM,
                     RTS.*
                FROM (SELECT RT.*
                        FROM RCV_TRANSACTIONS RT
                       WHERE 1 = 1
                       START WITH TRANSACTION_ID = P_RCV_TRANSACTION_ID
                      CONNECT BY PARENT_TRANSACTION_ID = PRIOR TRANSACTION_ID
                       ORDER BY RT.TRANSACTION_ID) RTS)
       WHERE 1 = 1
         AND TRANSACTION_ID = P_TRANSACTION_ID;

      FOR REC_NUM IN (SELECT ROW_NUM
                        FROM (SELECT ROWNUM ROW_NUM,
                                     RTS.*
                                FROM (SELECT RT.*
                                        FROM RCV_TRANSACTIONS RT
                                       WHERE 1 = 1
                                       START WITH TRANSACTION_ID = P_RCV_TRANSACTION_ID
                                      CONNECT BY PARENT_TRANSACTION_ID = PRIOR TRANSACTION_ID
                                       ORDER BY RT.TRANSACTION_ID) RTS)
                       WHERE 1 = 1
                         AND TRANSACTION_TYPE = 'RETURN TO RECEIVING'
                       ORDER BY ROW_NUM)
      LOOP
         IF L_RETURN_NUM - REC_NUM.ROW_NUM = 1 THEN
            L_RETRUN_FLAG := 'Y';
         END IF;
      END LOOP;

      RETURN L_RETRUN_FLAG;
   END VALIDATE_RETURN_DATA;

   /*==================================================
   Procedure Name :
       VALIDATE_DATA
   Description:
       检验数据
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE VALIDATE_DATA(P_HEADER_ID     IN NUMBER,
                           X_RETURN_STATUS OUT VARCHAR2,
                           X_MSG_DATA      OUT VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'VALIDATE_DATA';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'IVALIDATE_DATA_SP';
      X_MSG_COUNT NUMBER;

      CURSOR CUR_LINE IS
         SELECT CAIL.RCV_TRANSACTION_ID,
                CAIL.RECEIVE_NUMBER,
                CAIL.PO_HEADER_ID,
                CAIL.PO_LINE_ID,
                CAIL.ITEM_ID,
                SUM(CAIL.BILL_QUANTITY) BILL_QUANTITY
           FROM CUX_AP_INVOICE_LINES_ALL CAIL
          WHERE 1 = 1
            AND CAIL.HEADER_ID = P_HEADER_ID
            AND NVL(CAIL.CHECKS, 'N') = 'Y'
          GROUP BY CAIL.RCV_TRANSACTION_ID,
                   CAIL.RECEIVE_NUMBER,
                   CAIL.PO_HEADER_ID,
                   CAIL.PO_LINE_ID,
                   CAIL.ITEM_ID
          ORDER BY SUM(CAIL.BILL_QUANTITY) DESC;

      L_BILL_QUANTITY_SUM NUMBER;
      L_DIRECTION         VARCHAR2(25);
      L_COUNT             NUMBER := 0;
      L_LINE_NUMBER       NUMBER;
      L_PROCESS_GROUP_ID1 NUMBER := NULL;
      L_PROCESS_GROUP_ID2 NUMBER := NULL;
   BEGIN
      --INIT
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      /* SELECT DECODE(SIGN(L_BILL_QUANTITY_SUM), 1, '正', -1, '负')
      INTO L_DIRECTION
      FROM DUAL;*/

      --X_MSG_DATA := '本次选择记录的合计数是【' || L_DIRECTION || '】数;';

      FOR REC_LINE IN CUR_LINE
      LOOP
         IF SIGN(REC_LINE.BILL_QUANTITY) = 1 THEN
            IF L_PROCESS_GROUP_ID1 IS NULL THEN
               SELECT CUX_CREATE_INVOICE_GROUP_S.NEXTVAL
                 INTO L_PROCESS_GROUP_ID1
                 FROM DUAL;
            END IF;

            UPDATE CUX_AP_INVOICE_LINES_ALL CAIL
               SET CAIL.PROCESS_GROUP_ID = L_PROCESS_GROUP_ID1
             WHERE 1 = 1
               AND CAIL.HEADER_ID = P_HEADER_ID
               AND NVL(CAIL.CHECKS, 'N') = 'Y'
               AND CAIL.RCV_TRANSACTION_ID = REC_LINE.RCV_TRANSACTION_ID
               AND CAIL.PO_HEADER_ID = REC_LINE.PO_HEADER_ID
               AND CAIL.PO_LINE_ID = REC_LINE.PO_LINE_ID
               AND CAIL.RECEIVE_NUMBER = REC_LINE.RECEIVE_NUMBER
               AND CAIL.ITEM_ID = REC_LINE.ITEM_ID;
         ELSIF SIGN(REC_LINE.BILL_QUANTITY) = -1 THEN
            IF L_PROCESS_GROUP_ID2 IS NULL THEN
               SELECT CUX_CREATE_INVOICE_GROUP_S.NEXTVAL
                 INTO L_PROCESS_GROUP_ID2
                 FROM DUAL;
            END IF;

            UPDATE CUX_AP_INVOICE_LINES_ALL CAIL
               SET CAIL.PROCESS_GROUP_ID = L_PROCESS_GROUP_ID2
             WHERE 1 = 1
               AND CAIL.HEADER_ID = P_HEADER_ID
               AND NVL(CAIL.CHECKS, 'N') = 'Y'
               AND CAIL.RCV_TRANSACTION_ID = REC_LINE.RCV_TRANSACTION_ID
               AND CAIL.PO_HEADER_ID = REC_LINE.PO_HEADER_ID
               AND CAIL.PO_LINE_ID = REC_LINE.PO_LINE_ID
               AND CAIL.RECEIVE_NUMBER = REC_LINE.RECEIVE_NUMBER
               AND CAIL.ITEM_ID = REC_LINE.ITEM_ID;
         END IF;
      END LOOP;

      COMMIT;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END VALIDATE_DATA;

   /*==================================================
   Procedure Name :
       INIT_LINE_DATA
   Description:
       初始化行数据
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE INIT_LINE_DATA(P_HEADER_ID         IN NUMBER,
                            P_GL_DATE           IN DATE,
                            P_ORG_ID            IN NUMBER,
                            P_VENDOR_ID         IN NUMBER,
                            P_VENDOR_SITE_ID    IN NUMBER,
                            P_CURRENCY_CODE     IN VARCHAR2,
                            P_RECEIVE_OP_DATE_F IN DATE,
                            P_RECEIVE_OP_DATE_T IN DATE,
                            P_REC_RET_DATE_F    IN DATE DEFAULT NULL,
                            P_REC_RET_DATE_T    IN DATE DEFAULT NULL,
                            P_PO_NUMBER         IN VARCHAR2,
                            P_RECEIVE_NUMBER    IN VARCHAR2,
                            P_ITEM_ID           IN NUMBER DEFAULT NULL,
                            X_RETURN_STATUS     OUT VARCHAR2,
                            X_MSG_DATA          OUT VARCHAR2) IS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'INIT_LINE_DATA';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'INIT_LINE_DATA_SP';
      X_MSG_COUNT NUMBER;

      CURSOR CUR_DATA IS
         SELECT PL.ITEM_ID,
                PL.ITEM_DESCRIPTION,
                SH.RECEIPT_NUM RECEIPT_NUMBER,
                NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) PO_UNIT_PRICE,
                --RT.TRANSACTION_ID RCV_TRANSACTION_ID,
                PH.ORG_ID ORG_ID,
                PS.RECEIPT_REQUIRED_FLAG RECEIPT_REQUIRED_FLAG, /* 2319154 */
                OD.ORGANIZATION_CODE INVENTORY_ORGANIZATION_CODE,
                RT.TRANSACTION_ID RCV_TRANSACTION_ID,
                RT.QUANTITY RCV_TRANSACTION_QUANTITY,
                RT.PO_HEADER_ID PO_HEADER_ID,
                RT.PO_LINE_ID PO_LINE_ID,
                RT.PO_LINE_LOCATION_ID PO_LINE_LOCATION_ID,
                RT.PO_RELEASE_ID PO_RELEASE_ID,
                RT.UNIT_OF_MEASURE RECEIPT_UOM_LOOKUP_CODE, /* BUG 4158565 */
                RT.VENDOR_ID VENDOR_ID,
                (SELECT VENDOR_NAME
                   FROM AP_SUPPLIERS AS1
                 /* WHERE rt.vendor_id = as1.VENDOR_NAME Commented and added for bug 10205013 */
                  WHERE RT.VENDOR_ID = AS1.VENDOR_ID) VENDOR_NAME,
                /*VE.VENDOR_NAME  VENDOR_NAME, Commented for bug#10072369 */
                RT.VENDOR_SITE_ID VENDOR_SITE_ID,
                /*VS.VENDOR_SITE_CODE  VENDOR_SITE_NAME,Commented for bug#10072369 */
                (SELECT VENDOR_SITE_CODE
                   FROM AP_SUPPLIER_SITES_ALL ASSA
                  WHERE RT.VENDOR_SITE_ID = ASSA.VENDOR_SITE_ID) VENDOR_SITE_NAME,
                RT.CURRENCY_CODE CURRENCY_CODE,
                RT.QUANTITY_BILLED QUANTITY_BILLED,
                PS.CONSIGNED_FLAG CONSIGNED_FLAG,
                RT.AMOUNT RCV_TRANSACTION_AMOUNT, /* Amount Based Matching */
                RT.AMOUNT_BILLED AMOUNT_BILLED, /* Amount Based Matching */
                RT.LCM_SHIPMENT_LINE_ID, /* ER#17560481 */
                RT.LAST_UPDATE_DATE RECEIPT_OP_DATE,
                PS.SHIPMENT_TYPE SHIPMENT_TYPE,
                PS.PAYMENT_TYPE PAYMENT_TYPE,
                PS.APPROVED_FLAG PO_APPROVED_FLAG,
                NVL(PH.CLM_DOCUMENT_NUMBER, PH.SEGMENT1) PO_NUMBER, /*9481666 - CLM*/
                RT.TRANSACTION_DATE RCV_TRANSACTION_DATE,
                PS.INSPECTION_REQUIRED_FLAG INSPECTION_REQUIRED_FLAG /* 2319154 */
           FROM RCV_TRANSACTIONS             RT,
                PO_HEADERS_ALL               PH,
                PO.PO_LINES_ALL              PL,
                PO_LINE_LOCATIONS_ALL        PS,
                PO_RELEASES_ALL              PR,
                RCV_SHIPMENT_HEADERS         SH,
                RCV_SHIPMENT_LINES           SL,
                AP_LOOKUP_CODES              ALC,
                PO_LOOKUP_CODES              PLC2,
                PO_LOOKUP_CODES              PLC3,
                ORG_ORGANIZATION_DEFINITIONS OD
          WHERE 1 = 1
            AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
            AND RT.PO_HEADER_ID = PH.PO_HEADER_ID
            AND RT.PO_LINE_ID = PL.PO_LINE_ID
            AND RT.PO_LINE_LOCATION_ID = PS.LINE_LOCATION_ID
            AND RT.PO_RELEASE_ID = PR.PO_RELEASE_ID(+)
            AND RT.SHIPMENT_HEADER_ID = SH.SHIPMENT_HEADER_ID
            AND RT.SHIPMENT_HEADER_ID = SL.SHIPMENT_HEADER_ID
            AND RT.SHIPMENT_LINE_ID = SL.SHIPMENT_LINE_ID
            AND PS.SHIP_TO_ORGANIZATION_ID = OD.ORGANIZATION_ID(+)
            AND RT.TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')
            AND ALC.LOOKUP_TYPE = 'MATCHING BASIS'
            AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
            AND /* Amount Based Matching */
                ALC.LOOKUP_CODE = PS.MATCHING_BASIS /* Amount Based Matching */
            AND PLC2.LOOKUP_TYPE(+) = 'SHIPMENT TYPE'
            AND PLC2.LOOKUP_CODE(+) = PS.SHIPMENT_TYPE
            AND PLC3.LOOKUP_TYPE(+) = 'PAYMENT TYPE'
            AND PLC3.LOOKUP_CODE(+) = PS.PAYMENT_TYPE
            AND ((PS.PO_RELEASE_ID IS NOT NULL AND PR.PCARD_ID IS NULL) OR
                (PS.PO_RELEASE_ID IS NULL AND PH.PCARD_ID IS NULL))
            AND SHIPMENT_TYPE IN ('STANDARD', 'BLANKET', 'SCHEDULED', 'PREPAYMENT')
            AND NVL(PAYMENT_TYPE, 'N') <> 'ADVANCE'
            AND PS.APPROVED_FLAG = 'Y'
            AND (RT.CURRENCY_CODE = P_CURRENCY_CODE OR P_CURRENCY_CODE IS NULL)
            AND RT.VENDOR_ID = P_VENDOR_ID
            AND RT.VENDOR_SITE_ID = P_VENDOR_SITE_ID
            AND (NVL(PH.CLM_DOCUMENT_NUMBER, PH.SEGMENT1) = P_PO_NUMBER OR P_PO_NUMBER IS NULL)
            AND (SH.RECEIPT_NUM = P_RECEIVE_NUMBER OR P_RECEIVE_NUMBER IS NULL)
               /*            AND (TRUNC(RT.LAST_UPDATE_DATE) >= P_RECEIVE_OP_DATE_F OR P_RECEIVE_OP_DATE_F IS NULL)
               AND (TRUNC(RT.LAST_UPDATE_DATE) <= P_RECEIVE_OP_DATE_T OR P_RECEIVE_OP_DATE_T IS NULL)*/
            AND PL.ITEM_ID = NVL(P_ITEM_ID, PL.ITEM_ID)
            AND PH.ORG_ID = P_ORG_ID
            AND RT.TRANSACTION_DATE >= DATE '2015-01-01';

      CURSOR CUR_DELIVER(I_RCV_TRANSACTION_ID NUMBER) IS
         SELECT RT.*
           FROM RCV_TRANSACTIONS RT
          WHERE TRANSACTION_TYPE = 'DELIVER'
          START WITH TRANSACTION_ID = I_RCV_TRANSACTION_ID
         CONNECT BY PARENT_TRANSACTION_ID = PRIOR TRANSACTION_ID
          ORDER BY RT.TRANSACTION_ID;

      CURSOR CUR_RETURN_TO_VENDOR(I_RCV_TRANSACTION_ID NUMBER) IS
         SELECT RT.*
           FROM RCV_TRANSACTIONS RT
          WHERE TRANSACTION_TYPE IN ('RETURN TO VENDOR' /*, 'RETURN TO RECEIVING'*/)
          START WITH TRANSACTION_ID = I_RCV_TRANSACTION_ID
         CONNECT BY PARENT_TRANSACTION_ID = PRIOR TRANSACTION_ID
          ORDER BY RT.TRANSACTION_ID;

      TYPE L_CURSOR_DATA_TBL IS TABLE OF CUR_DATA%ROWTYPE INDEX BY BINARY_INTEGER;
      L_CURSOR_DATA L_CURSOR_DATA_TBL;

      L_CUX_AP_INVOICE_LINES_ALL CUX_AP_INVOICE_LINES_ALL%ROWTYPE;

      L_ORDERED_PO_QTY        NUMBER;
      L_BILLED_TXN_QTY        NUMBER;
      L_RECEIVED_TXN_QTY      NUMBER;
      L_RTV_TXN_QTY           NUMBER;
      L_DELIVERED_TXN_QTY     NUMBER;
      L_NET_RECEIVED_QUANTITY NUMBER;
      L_LINE_NUMBER           NUMBER := 1;
      L_BILL_QUANTITY_D       NUMBER;
      L_BILL_QUANTITY_D_SUM   NUMBER;
      L_BILL_QUANTITY_R       NUMBER;
      L_ACCEPTED_TXN_QTY      NUMBER;
      L_BILL_QUANTITY_SUM     NUMBER;
      L_QTY_INVOICED          NUMBER;
      L_RETURN_FLAG           VARCHAR2(2);
      L_TRANSACTION_TYPE      VARCHAR2(250);
      L_PARENT_TRANSACTION_ID NUMBER;
   BEGIN
      X_RETURN_STATUS                      := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA                           := NULL;
      L_CUX_AP_INVOICE_LINES_ALL.HEADER_ID := P_HEADER_ID;

      MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID);
      MO_GLOBAL.INIT('SQLAP');

      DELETE FROM CUX_AP_INVOICE_LINES_ALL CAIL
       WHERE 1 = 1
         AND CAIL.HEADER_ID = P_HEADER_ID;

      OPEN CUR_DATA;
      FETCH CUR_DATA BULK COLLECT
         INTO L_CURSOR_DATA;

      FOR I IN 1 .. L_CURSOR_DATA.COUNT
      LOOP
         --初始化数量
         L_ORDERED_PO_QTY        := 0;
         L_BILLED_TXN_QTY        := 0;
         L_RECEIVED_TXN_QTY      := 0;
         L_RTV_TXN_QTY           := 0;
         L_NET_RECEIVED_QUANTITY := 0;
         L_DELIVERED_TXN_QTY     := 0;
         L_ACCEPTED_TXN_QTY      := 0;
         L_BILL_QUANTITY_D_SUM   := 0;
         L_QTY_INVOICED          := 0;

         L_CUX_AP_INVOICE_LINES_ALL.PO_NUMBER      := L_CURSOR_DATA(I).PO_NUMBER;
         L_CUX_AP_INVOICE_LINES_ALL.RECEIVE_NUMBER := L_CURSOR_DATA(I).RECEIPT_NUMBER;
         L_CUX_AP_INVOICE_LINES_ALL.ITEM_ID        := L_CURSOR_DATA(I).ITEM_ID;

         SELECT MSI.SEGMENT1
           INTO L_CUX_AP_INVOICE_LINES_ALL.ITEM_CODE
           FROM MTL_SYSTEM_ITEMS_B MSI
          WHERE 1 = 1
            AND MSI.ORGANIZATION_ID = 82
            AND MSI.INVENTORY_ITEM_ID = L_CURSOR_DATA(I).ITEM_ID;

         --L_CUX_AP_INVOICE_LINES_ALL.ITEM_CODE          := L_CURSOR_DATA(I).ITEM_CODE;
         L_CUX_AP_INVOICE_LINES_ALL.ITEM_DESCRIPTION := L_CURSOR_DATA(I).ITEM_DESCRIPTION;

         L_CUX_AP_INVOICE_LINES_ALL.UNIT_PRICE         := ROUND(L_CURSOR_DATA(I).PO_UNIT_PRICE, 5);
         L_CUX_AP_INVOICE_LINES_ALL.RCV_TRANSACTION_ID := L_CURSOR_DATA(I).RCV_TRANSACTION_ID;
         L_CUX_AP_INVOICE_LINES_ALL.GL_DATE            := P_GL_DATE;

         L_CUX_AP_INVOICE_LINES_ALL.ORG_ID := L_CURSOR_DATA(I).ORG_ID;

         L_CUX_AP_INVOICE_LINES_ALL.PROCESS_STATUS := 'N';

         L_CUX_AP_INVOICE_LINES_ALL.CREATION_DATE     := SYSDATE;
         L_CUX_AP_INVOICE_LINES_ALL.CREATED_BY        := G_USER_ID;
         L_CUX_AP_INVOICE_LINES_ALL.LAST_UPDATE_DATE  := SYSDATE;
         L_CUX_AP_INVOICE_LINES_ALL.LAST_UPDATE_LOGIN := G_LOGIN_ID;
         L_CUX_AP_INVOICE_LINES_ALL.LAST_UPDATED_BY   := G_USER_ID;

         --获取接收净值
         /*GET_TRANSACTION_QUANTITYS(P_RCV_TRANSACTION_ID => L_CURSOR_DATA(I).RCV_TRANSACTION_ID,
                                   X_ORDERED_PO_QTY     => L_ORDERED_PO_QTY,
                                   X_BILLED_TXN_QTY     => L_BILLED_TXN_QTY,
                                   X_RECEIVED_TXN_QTY   => L_RECEIVED_TXN_QTY,
                                   X_RTV_TXN_QTY        => L_RTV_TXN_QTY,
                                   X_DELIVERED_TXN_QTY  => L_DELIVERED_TXN_QTY,
                                   X_ACCEPTED_TXN_QTY   => L_ACCEPTED_TXN_QTY,
                                   X_MSG_COUNT          => X_MSG_COUNT,
                                   X_RETURN_STATUS      => X_RETURN_STATUS,
                                   X_MSG_DATA           => X_MSG_DATA);

         RAISE_EXCEPTION(X_RETURN_STATUS);*/
         POPULATE_RECT_QTY(P_RCV_TRANSACTION_ID    => L_CURSOR_DATA(I).RCV_TRANSACTION_ID,
                           P_RECEIPT_REQUIRED_FLAG => L_CURSOR_DATA(I).RECEIPT_REQUIRED_FLAG,
                           X_QTY_INVOICED          => L_QTY_INVOICED,
                           X_RECT_QTY_BILLED       => L_BILLED_TXN_QTY);

         --已接收数量 <= 已开票数量，跳过
         /* IF L_DELIVERED_TXN_QTY <= L_BILLED_TXN_QTY THEN
            CONTINUE;
         END IF;*/
         IF L_QTY_INVOICED = 0 AND L_BILLED_TXN_QTY <> 0 THEN
            CONTINUE;
         END IF;

         L_BILL_QUANTITY_SUM := NVL(L_BILLED_TXN_QTY, 0);

         --交货数量
         FOR REC_DELIVER IN CUR_DELIVER(L_CURSOR_DATA(I).RCV_TRANSACTION_ID)
         LOOP
            IF (TRUNC(REC_DELIVER.TRANSACTION_DATE) >= P_REC_RET_DATE_F OR P_REC_RET_DATE_F IS NULL) AND
               (TRUNC(REC_DELIVER.TRANSACTION_DATE) <= P_REC_RET_DATE_T OR P_REC_RET_DATE_T IS NULL) AND
               (TRUNC(REC_DELIVER.LAST_UPDATE_DATE) >= P_RECEIVE_OP_DATE_F OR
               P_RECEIVE_OP_DATE_F IS NULL) AND (TRUNC(REC_DELIVER.LAST_UPDATE_DATE) <=
               P_RECEIVE_OP_DATE_T OR P_RECEIVE_OP_DATE_T IS NULL) THEN
               L_BILL_QUANTITY_D     := 0;
               L_BILL_QUANTITY_D_SUM := 0;

               --判断当前事务行是否有效入库
               SELECT TRANSACTION_TYPE,
                      PARENT_TRANSACTION_ID
                 INTO L_TRANSACTION_TYPE,
                      L_PARENT_TRANSACTION_ID
                 FROM (SELECT RT.*
                         FROM APPS.RCV_TRANSACTIONS RT
                        WHERE 1 = 1
                             --and TRANSACTION_TYPE = 'DELIVER'
                          AND RT.TRANSACTION_ID <> REC_DELIVER.TRANSACTION_ID
                        START WITH TRANSACTION_ID = L_CURSOR_DATA(I).RCV_TRANSACTION_ID
                       CONNECT BY PARENT_TRANSACTION_ID = PRIOR TRANSACTION_ID
                        ORDER BY RT.TRANSACTION_ID DESC)
                WHERE 1 = 1
                  AND ROWNUM = 1;

               IF L_TRANSACTION_TYPE = 'RETURN TO RECEIVING' AND
                  L_PARENT_TRANSACTION_ID = REC_DELIVER.TRANSACTION_ID THEN
                  CONTINUE;
               END IF;

               --校验每一个事物处理行在历史表的已开票情况
               GET_TRANSACTION_QUANTITYS_HIS(P_ORG_ID           => P_ORG_ID,
                                             P_TRANSACTION_ID   => REC_DELIVER.TRANSACTION_ID,
                                             P_TRANSACTION_TYPE => '入库',
                                             X_BILL_QUANTITY    => L_BILL_QUANTITY_D,
                                             X_RETURN_STATUS    => X_RETURN_STATUS,
                                             X_MSG_DATA         => X_MSG_DATA);
               RAISE_EXCEPTION(X_RETURN_STATUS);

               --同一个接收历史已开票数量累加
               L_BILL_QUANTITY_D_SUM := L_BILL_QUANTITY_D_SUM + NVL(L_BILL_QUANTITY_D, 0);

               IF NVL(L_BILLED_TXN_QTY, 0) = 0 THEN
                  --如果没有开票，剩余开票数量 = 事物处理数量
                  IF L_BILL_QUANTITY_D_SUM <> REC_DELIVER.QUANTITY THEN
                     L_NET_RECEIVED_QUANTITY := REC_DELIVER.QUANTITY;
                  ELSE
                     CONTINUE;
                  END IF;
               ELSE
                  --如果有部分开票，则优先从历史表里面找，如没有则按照先进先出原则
                  IF NVL(L_BILL_QUANTITY_D, 0) = 0 THEN
                     --如果有开票数量，按照开票数量的情况，先进先出
                     IF NVL(L_BILL_QUANTITY_SUM, 0) >= REC_DELIVER.QUANTITY THEN
                        --事务行的交货数量<已开票数量，跳过当前交货事务处理
                        L_BILL_QUANTITY_SUM := L_BILL_QUANTITY_SUM - REC_DELIVER.QUANTITY;
                        CONTINUE;
                     ELSE
                        IF L_BILL_QUANTITY_SUM > 0 THEN
                           L_NET_RECEIVED_QUANTITY := REC_DELIVER.QUANTITY - L_BILL_QUANTITY_SUM;
                           --L_BILL_QUANTITY_SUM     := 0;
                           L_BILL_QUANTITY_SUM := L_BILLED_TXN_QTY - REC_DELIVER.QUANTITY;
                        ELSE
                           L_NET_RECEIVED_QUANTITY := REC_DELIVER.QUANTITY;
                        END IF;

                        IF L_NET_RECEIVED_QUANTITY = 0 THEN
                           CONTINUE;
                        END IF;
                     END IF;
                  ELSE
                     L_NET_RECEIVED_QUANTITY := REC_DELIVER.QUANTITY - L_BILL_QUANTITY_D;
                     L_BILL_QUANTITY_SUM     := L_BILL_QUANTITY_SUM - L_BILL_QUANTITY_D;

                     IF L_NET_RECEIVED_QUANTITY = 0 THEN
                        CONTINUE;
                     END IF;
                  END IF;
               END IF;

               SELECT CUX_AP_INVOICE_LINES_S.NEXTVAL
                 INTO L_CUX_AP_INVOICE_LINES_ALL.LINE_ID
                 FROM DUAL;

               --L_CUX_AP_INVOICE_LINES_ALL.LINE_NUMBER      := L_LINE_NUMBER;

               L_CUX_AP_INVOICE_LINES_ALL.TRANSACTION_ID := REC_DELIVER.TRANSACTION_ID;

               L_CUX_AP_INVOICE_LINES_ALL.REC_RET_DATE := REC_DELIVER.TRANSACTION_DATE;

               L_CUX_AP_INVOICE_LINES_ALL.TRANSACTION_TYPE := '入库';

               L_CUX_AP_INVOICE_LINES_ALL.RECEIVE_QUANTITY := REC_DELIVER.QUANTITY;

               --L_CUX_AP_INVOICE_LINES_ALL.Bill_Quantity := L_CUX_AP_INVOICE_LINES_ALL.Receive_Quantity;

               --剩余可开票数量
               L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY := L_NET_RECEIVED_QUANTITY;
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE1        := L_NET_RECEIVED_QUANTITY;
               L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_AMOUNT   := ROUND(L_NET_RECEIVED_QUANTITY * L_CURSOR_DATA(I)
                                                                     .PO_UNIT_PRICE,
                                                                     2);
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE2        := L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_AMOUNT;

               L_CUX_AP_INVOICE_LINES_ALL.RECEIVE_OP_DATE := REC_DELIVER.LAST_UPDATE_DATE;

               L_CUX_AP_INVOICE_LINES_ALL.PO_DISTRIBUTION_ID  := REC_DELIVER.PO_DISTRIBUTION_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_HEADER_ID        := REC_DELIVER.PO_HEADER_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_ID          := REC_DELIVER.PO_LINE_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_LOCATION_ID := REC_DELIVER.PO_LINE_LOCATION_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_RELEASE_ID       := REC_DELIVER.PO_RELEASE_ID;
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE15         := L_CURSOR_DATA(I)
                                                                 .INVENTORY_ORGANIZATION_CODE;
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE3          := L_BILLED_TXN_QTY;

               SELECT PLL.SHIP_TO_LOCATION_ID
                 INTO L_CUX_AP_INVOICE_LINES_ALL.SHIP_TO_LOCATION_ID
                 FROM PO_LINE_LOCATIONS_ALL PLL
                WHERE 1 = 1
                  AND PLL.PO_HEADER_ID = L_CUX_AP_INVOICE_LINES_ALL.PO_HEADER_ID
                  AND PLL.PO_LINE_ID = L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_ID
                  AND PLL.LINE_LOCATION_ID = L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_LOCATION_ID;

               INSERT INTO CUX_AP_INVOICE_LINES_ALL
               VALUES L_CUX_AP_INVOICE_LINES_ALL;

               L_LINE_NUMBER := L_LINE_NUMBER + 1;
            END IF;
         END LOOP;

         --退货数据
         FOR REC_RETURN_TO_VENDOR IN CUR_RETURN_TO_VENDOR(L_CURSOR_DATA(I).RCV_TRANSACTION_ID)
         LOOP
            --退货要检查是否前面有交货
            /*SELECT COUNT(1)
              INTO L_COUNT
              FROM RCV_TRANSACTIONS RT
             WHERE TRANSACTION_TYPE = 'DELIVER'
             START WITH TRANSACTION_ID = REC_RETURN_TO_VENDOR.TRANSACTION_ID
            CONNECT BY PARENT_TRANSACTION_ID = PRIOR TRANSACTION_ID
             ORDER BY RT.TRANSACTION_ID;*/
            --如果是 RETURN TO RECEIVING，判断上一层是否是交货
            IF REC_RETURN_TO_VENDOR.TRANSACTION_TYPE = 'RETURN TO RECEIVING' THEN
               SELECT TRANSACTION_TYPE
                 INTO L_TRANSACTION_TYPE
                 FROM RCV_TRANSACTIONS RT
                WHERE 1 = 1
                  AND RT.TRANSACTION_ID = REC_RETURN_TO_VENDOR.PARENT_TRANSACTION_ID;

               IF L_TRANSACTION_TYPE <> 'DELIVER' THEN
                  CONTINUE;
               END IF;

            ELSIF REC_RETURN_TO_VENDOR.TRANSACTION_TYPE = 'RETURN TO VENDOR' THEN
               L_RETURN_FLAG := VALIDATE_RETURN_DATA(P_TRANSACTION_ID     => REC_RETURN_TO_VENDOR.TRANSACTION_ID,
                                                     P_RCV_TRANSACTION_ID => L_CURSOR_DATA(I)
                                                                             .RCV_TRANSACTION_ID);

               IF L_RETURN_FLAG = 'N' THEN
                  CONTINUE;
               END IF;
            END IF;

            IF (TRUNC(REC_RETURN_TO_VENDOR.TRANSACTION_DATE) >= P_REC_RET_DATE_F OR
               P_REC_RET_DATE_F IS NULL) AND (TRUNC(REC_RETURN_TO_VENDOR.TRANSACTION_DATE) <=
               P_REC_RET_DATE_T OR P_REC_RET_DATE_T IS NULL) AND
               (TRUNC(REC_RETURN_TO_VENDOR.LAST_UPDATE_DATE) >= P_RECEIVE_OP_DATE_F OR
               P_RECEIVE_OP_DATE_F IS NULL) AND (TRUNC(REC_RETURN_TO_VENDOR.LAST_UPDATE_DATE) <=
               P_RECEIVE_OP_DATE_T OR P_RECEIVE_OP_DATE_T IS NULL) THEN

               L_BILL_QUANTITY_R := 0;
               /* SELECT SUM(CAIL.BILL_QUANTITY)
                INTO L_BILL_QUANTITY
                FROM CUX_AP_INVOICE_LINES_ALL CAIL
               WHERE 1 = 1
                 AND CAIL.PO_HEADER_ID = L_CUX_AP_INVOICE_LINES_ALL.PO_HEADER_ID
                 AND CAIL.PO_LINE_ID = L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_ID
                 AND CAIL.PO_LINE_LOCATION_ID = L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_LOCATION_ID
                 AND CAIL.TRANSACTION_ID = L_CUX_AP_INVOICE_LINES_ALL.TRANSACTION_ID
                 AND CAIL.ITEM_ID = L_CUX_AP_INVOICE_LINES_ALL.ITEM_ID
                 AND CAIL.TRANSACTION_TYPE = '退货'
                 AND NVL(CAIL.PROCESS_STATUS, 'N') = 'S';*/

               --校验每一个事物处理行的已开票情况
               GET_TRANSACTION_QUANTITYS_HIS(P_ORG_ID           => P_ORG_ID,
                                             P_TRANSACTION_ID   => REC_RETURN_TO_VENDOR.TRANSACTION_ID,
                                             P_TRANSACTION_TYPE => '退货',
                                             X_BILL_QUANTITY    => L_BILL_QUANTITY_R,
                                             X_RETURN_STATUS    => X_RETURN_STATUS,
                                             X_MSG_DATA         => X_MSG_DATA);
               RAISE_EXCEPTION(X_RETURN_STATUS);

               IF L_BILLED_TXN_QTY <> 0 THEN
                  /*IF NVL(L_BILL_QUANTITY_R, 0) = 0 AND NVL(L_BILL_QUANTITY_D_SUM, 0) = 0 AND
                     L_QTY_INVOICED > 0 THEN
                     --如果有已开票数量，又没有历史退票和交货开票数量，跳过
                     CONTINUE;
                  ELSE*/
                  L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY := -REC_RETURN_TO_VENDOR.QUANTITY -
                                                                  NVL(L_BILL_QUANTITY_R, 0);
                  --END IF;
               ELSE
                  IF NVL(L_BILL_QUANTITY_R, 0) <> -REC_RETURN_TO_VENDOR.QUANTITY THEN
                     L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY := -REC_RETURN_TO_VENDOR.QUANTITY;
                  ELSE
                     CONTINUE;
                  END IF;
               END IF;

               /*    L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY := -REC_RETURN_TO_VENDOR.QUANTITY -
               NVL(L_BILL_QUANTITY, 0);*/

               IF L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY = 0 THEN
                  CONTINUE;
               END IF;

               SELECT CUX_AP_INVOICE_LINES_S.NEXTVAL
                 INTO L_CUX_AP_INVOICE_LINES_ALL.LINE_ID
                 FROM DUAL;

               --L_CUX_AP_INVOICE_LINES_ALL.LINE_NUMBER := L_LINE_NUMBER;

               L_CUX_AP_INVOICE_LINES_ALL.TRANSACTION_ID  := REC_RETURN_TO_VENDOR.TRANSACTION_ID;
               L_CUX_AP_INVOICE_LINES_ALL.RECEIVE_OP_DATE := REC_RETURN_TO_VENDOR.LAST_UPDATE_DATE;
               L_CUX_AP_INVOICE_LINES_ALL.REC_RET_DATE    := REC_RETURN_TO_VENDOR.TRANSACTION_DATE;

               L_CUX_AP_INVOICE_LINES_ALL.TRANSACTION_TYPE := '退货';
               --L_CUX_AP_INVOICE_LINES_ALL.RECEIVE_QUANTITY := -L_RTV_TXN_QTY;
               L_CUX_AP_INVOICE_LINES_ALL.RECEIVE_QUANTITY := -REC_RETURN_TO_VENDOR.QUANTITY;

               L_CUX_AP_INVOICE_LINES_ALL.PO_DISTRIBUTION_ID  := REC_RETURN_TO_VENDOR.PO_DISTRIBUTION_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_HEADER_ID        := REC_RETURN_TO_VENDOR.PO_HEADER_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_ID          := REC_RETURN_TO_VENDOR.PO_LINE_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_LINE_LOCATION_ID := REC_RETURN_TO_VENDOR.PO_LINE_LOCATION_ID;
               L_CUX_AP_INVOICE_LINES_ALL.PO_RELEASE_ID       := REC_RETURN_TO_VENDOR.PO_RELEASE_ID;

               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE1      := L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY;
               L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_AMOUNT := ROUND(L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_QUANTITY * L_CURSOR_DATA(I)
                                                                   .PO_UNIT_PRICE,
                                                                   2);
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE2      := L_CUX_AP_INVOICE_LINES_ALL.NET_BILL_AMOUNT;
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE15     := L_CURSOR_DATA(I)
                                                             .INVENTORY_ORGANIZATION_CODE;
               L_CUX_AP_INVOICE_LINES_ALL.ATTRIBUTE3      := L_BILLED_TXN_QTY;

               INSERT INTO APPS.CUX_AP_INVOICE_LINES_ALL
               VALUES L_CUX_AP_INVOICE_LINES_ALL;

               L_LINE_NUMBER := L_LINE_NUMBER + 1;
            END IF;

         END LOOP;
      END LOOP;

      COMMIT;

      CLOSE CUR_DATA;

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);

         X_MSG_DATA := DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' || SQLERRM;
   END INIT_LINE_DATA;

   /*==================================================
   Procedure Name :
       create_invoice
   Description:
       创建发票
   Argument:

   History:
       1.00  2019-11-22  echizen  Creation
   ==================================================*/
   PROCEDURE CREATE_INVOICE(P_HEADER_ID     IN NUMBER,
                            P_ORG_ID        IN NUMBER,
                            X_RETURN_STATUS OUT VARCHAR2,
                            X_MSG_DATA      OUT VARCHAR2) IS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'CREATE_INVOICE';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'CREATE_INVOICE_SP';
      X_MSG_COUNT NUMBER;

      L_IFACE_REC            AP_INVOICES_INTERFACE%ROWTYPE;
      L_IFACE_LINES_REC      AP_INVOICE_LINES_INTERFACE%ROWTYPE;
      L_AP_MATCH_PO_BILL_HIS CUX_AP_MATCH_PO_BILL_HIS%ROWTYPE;

      V_BATCH_ERROR_FLAG     VARCHAR2(50) := NULL;
      V_INVOICES_FETCHED     NUMBER := NULL;
      V_INVOICES_CREATED     NUMBER := NULL;
      V_PRINT_BATCH          VARCHAR2(50) := NULL;
      V_TOTAL_INVOICE_AMOUNT NUMBER;
      --L_ORG_ID               NUMBER;
      L_COUNT NUMBER;

      V_CREATE_INVOICES          BOOLEAN;
      L_ERROR_MSG                VARCHAR2(3000);
      L_LINE_ERR_MSG             VARCHAR2(3000);
      L_INVOICE_TYPE_LOOKUP_CODE VARCHAR2(250); --CREDIT STANDARD
      L_INVOICE_STSTUS           VARCHAR2(25);

      L_BILL_AMOUNT  NUMBER;
      L_LINE_NUMBER  NUMBER;
      L_LINE_NUMBER1 NUMBER := 1;
      L_MATCH_OPTION VARCHAR2(2) := 'R';
      L_BATCH_NAME   VARCHAR2(250);

      /* CURSOR CUR_GROUP_ID IS
      SELECT DISTINCT CAIL.PROCESS_GROUP_ID
        FROM CUX_AP_INVOICE_LINES_ALL CAIL
       WHERE 1 = 1
         AND CAIL.HEADER_ID = P_HEADER_ID
         AND NVL(CAIL.CHECKS, 'N') = 'Y'
         AND CAIL.PROCESS_GROUP_ID IS NOT NULL
       ORDER BY CAIL.PROCESS_GROUP_ID;*/

      CURSOR CUR_LINE IS
         SELECT CAIL.PO_HEADER_ID,
                CAIL.PO_NUMBER,
                CAIL.PO_LINE_ID,
                CAIL.PO_LINE_LOCATION_ID,
                CAIL.PO_RELEASE_ID,
                --CAIL.PO_DISTRIBUTION_ID,
                CAIL.RCV_TRANSACTION_ID,
                CAIL.GL_DATE,
                CAIL.DESCRIPTION,
                CAIL.ITEM_ID,
                CAIL.ITEM_DESCRIPTION,
                CAIL.SHIP_TO_LOCATION_ID,
                CAIL.UNIT_PRICE,
                CAIL.RECEIVE_NUMBER,
                SUM(CAIL.BILL_QUANTITY) BILL_QUANTITY,
                SUM(CAIL.BILL_AMOUNT) BILL_AMOUNT
           FROM CUX_AP_INVOICE_LINES_ALL CAIL
          WHERE 1 = 1
            AND CAIL.HEADER_ID = P_HEADER_ID
            AND NVL(CAIL.CHECKS, 'N') = 'Y'
         --AND CAIL.PROCESS_GROUP_ID = I_PROCESS_GROUP_ID
          GROUP BY CAIL.PO_HEADER_ID,
                   CAIL.PO_NUMBER,
                   CAIL.PO_LINE_ID,
                   CAIL.PO_LINE_LOCATION_ID,
                   CAIL.PO_RELEASE_ID,
                   --CAIL.PO_DISTRIBUTION_ID,
                   CAIL.RCV_TRANSACTION_ID,
                   CAIL.GL_DATE,
                   CAIL.DESCRIPTION,
                   CAIL.ITEM_ID,
                   CAIL.ITEM_DESCRIPTION,
                   CAIL.SHIP_TO_LOCATION_ID,
                   CAIL.UNIT_PRICE,
                   CAIL.RECEIVE_NUMBER
         HAVING SUM(CAIL.BILL_QUANTITY) <> 0;

      CURSOR CUR_LINE_MSG IS
         SELECT CAIL.*
           FROM CUX_AP_INVOICE_LINES_ALL CAIL
          WHERE 1 = 1
            AND CAIL.HEADER_ID = P_HEADER_ID
               --AND CAIL.PROCESS_GROUP_ID = I_PROCESS_GROUP_ID
            AND NVL(CAIL.CHECKS, 'N') = 'Y';

      L_CUX_AP_INVOICE_HEADERS_ALL CUX_AP_INVOICE_HEADERS_ALL%ROWTYPE;
      L_INF_INVOICE_HEADER_ID      VARCHAR2(50);
      L_ERR_COUNT                  NUMBER := 0;
      L_FORMAT_SYSDATE             VARCHAR2(15) := TO_CHAR(SYSDATE, 'YYYYMMDD');
      L_ORDERED_PO_QTY             NUMBER;
      L_BILLED_TXN_QTY             NUMBER;
      L_RECEIVED_TXN_QTY           NUMBER;
      L_RTV_TXN_QTY                NUMBER;
      L_DELIVERED_TXN_QTY          NUMBER;
      L_ACCEPTED_TXN_QTY           NUMBER;
      --begin:add by cshenyang 20220119 添加参数
      V_ERROR_CODE         VARCHAR2(50);
      V_ERROR_MSG          VARCHAR2(1000);
      V_SET_OF_BOOKS_ID    NUMBER;
      V_DOC_SEQUENCE_VALUE NUMBER;
      --end:add by cshenyang
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      FND_GLOBAL.APPS_INITIALIZE(USER_ID => G_USER_ID, RESP_ID => G_RESP_ID, RESP_APPL_ID => 200);
      MO_GLOBAL.INIT('M');

      /* --校验数据，区分要生成的正负发票
      VALIDATE_DATA(P_HEADER_ID     => P_HEADER_ID,
                    X_RETURN_STATUS => X_RETURN_STATUS,
                    X_MSG_DATA      => X_MSG_DATA);
      RAISE_EXCEPTION(X_RETURN_STATUS);*/

      /*      FOR REC_GROUP_ID IN CUR_GROUP_ID
      LOOP*/
      L_IFACE_REC       := NULL;
      L_IFACE_LINES_REC := NULL;
      L_BILL_AMOUNT     := 0;
      L_LINE_NUMBER     := 0;

      SELECT CAIH.*
        INTO L_CUX_AP_INVOICE_HEADERS_ALL
        FROM CUX_AP_INVOICE_HEADERS_ALL CAIH
       WHERE 1 = 1
         AND CAIH.HEADER_ID = P_HEADER_ID;

      --Who
      L_IFACE_REC.LAST_UPDATE_DATE        := SYSDATE;
      L_IFACE_REC.LAST_UPDATED_BY         := G_USER_ID;
      L_IFACE_REC.CREATION_DATE           := SYSDATE;
      L_IFACE_REC.CREATED_BY              := G_USER_ID;
      L_IFACE_REC.LAST_UPDATE_LOGIN       := G_LOGIN_ID;
      L_IFACE_LINES_REC.LAST_UPDATE_DATE  := SYSDATE;
      L_IFACE_LINES_REC.LAST_UPDATED_BY   := G_USER_ID;
      L_IFACE_LINES_REC.CREATION_DATE     := SYSDATE;
      L_IFACE_LINES_REC.CREATED_BY        := G_USER_ID;
      L_IFACE_LINES_REC.LAST_UPDATE_LOGIN := G_LOGIN_ID;


      SELECT AP_INVOICES_INTERFACE_S.NEXTVAL
        INTO L_IFACE_REC.INVOICE_ID
        FROM DUAL;

      FOR REC_LINE IN CUR_LINE
      LOOP
         L_BILLED_TXN_QTY := 0;
         --校验已开票数量是否为0
         GET_TRANSACTION_QUANTITYS(P_RCV_TRANSACTION_ID => REC_LINE.RCV_TRANSACTION_ID,
                                   X_ORDERED_PO_QTY     => L_ORDERED_PO_QTY,
                                   X_BILLED_TXN_QTY     => L_BILLED_TXN_QTY,
                                   X_RECEIVED_TXN_QTY   => L_RECEIVED_TXN_QTY,
                                   X_RTV_TXN_QTY        => L_RTV_TXN_QTY,
                                   X_DELIVERED_TXN_QTY  => L_DELIVERED_TXN_QTY,
                                   X_ACCEPTED_TXN_QTY   => L_ACCEPTED_TXN_QTY,
                                   X_MSG_COUNT          => X_MSG_COUNT,
                                   X_RETURN_STATUS      => X_RETURN_STATUS,
                                   X_MSG_DATA           => X_MSG_DATA);

         RAISE_EXCEPTION(X_RETURN_STATUS);

         --如果已开票数量=0，且当初是开贷项通知单
         IF NVL(L_BILLED_TXN_QTY, 0) = 0 AND REC_LINE.BILL_QUANTITY < 0 THEN
            L_ERR_COUNT := L_ERR_COUNT + 1;
            L_ERROR_MSG := L_ERROR_MSG || '采购订单【' || REC_LINE.PO_NUMBER || '】中物料【' ||
                           REC_LINE.ITEM_ID || '】在接收编号【' || REC_LINE.RECEIVE_NUMBER ||
                           '】的已开票数量为【0】，不能先匹配【退库】，要先匹配【入库】;';

            FOR REC_LINE1 IN (SELECT CAIL.*
                                FROM CUX_AP_INVOICE_LINES_ALL CAIL
                               WHERE 1 = 1
                                    --AND CAIL.PROCESS_GROUP_ID = REC_GROUP_ID.PROCESS_GROUP_ID
                                 AND CAIL.PO_HEADER_ID = REC_LINE.PO_HEADER_ID
                                 AND CAIL.PO_LINE_ID = REC_LINE.PO_LINE_ID
                                 AND CAIL.ITEM_ID = REC_LINE.ITEM_ID
                                 AND CAIL.RCV_TRANSACTION_ID = REC_LINE.RCV_TRANSACTION_ID
                                 AND CAIL.RECEIVE_NUMBER = REC_LINE.RECEIVE_NUMBER)
            LOOP
               UPDATE_LINE(P_HEADER_ID => P_HEADER_ID,
                           --P_PROCESS_GROUP_ID => REC_GROUP_ID.PROCESS_GROUP_ID,
                           P_LINE_ID        => REC_LINE1.LINE_ID,
                           P_PROCESS_STATUS => 'E',
                           P_PROCESS_MSG    => L_ERROR_MSG);
            END LOOP;
            GOTO ENDLOOP;
         END IF;

         --Line
         SELECT AP_INVOICE_LINES_INTERFACE_S.NEXTVAL
           INTO L_IFACE_LINES_REC.INVOICE_LINE_ID
           FROM DUAL;

         L_IFACE_LINES_REC.ORG_ID                := L_CUX_AP_INVOICE_HEADERS_ALL.ORG_ID;
         L_IFACE_LINES_REC.INVOICE_ID            := L_IFACE_REC.INVOICE_ID;
         L_IFACE_LINES_REC.ACCOUNTING_DATE       := REC_LINE.GL_DATE;
         L_IFACE_LINES_REC.LINE_NUMBER           := L_LINE_NUMBER + 1;
         L_IFACE_LINES_REC.LINE_TYPE_LOOKUP_CODE := 'ITEM';
         L_IFACE_LINES_REC.DESCRIPTION           := REC_LINE.DESCRIPTION;

         L_IFACE_LINES_REC.PO_HEADER_ID        := REC_LINE.PO_HEADER_ID;
         L_IFACE_LINES_REC.PO_LINE_ID          := REC_LINE.PO_LINE_ID;
         L_IFACE_LINES_REC.PO_LINE_LOCATION_ID := REC_LINE.PO_LINE_LOCATION_ID;
         --L_IFACE_LINES_REC.PO_DISTRIBUTION_ID  := REC_LINE.PO_DISTRIBUTION_ID;
         L_IFACE_LINES_REC.PO_DISTRIBUTION_ID := NULL;
         L_IFACE_LINES_REC.PO_RELEASE_ID      := REC_LINE.PO_RELEASE_ID;
         L_IFACE_LINES_REC.QUANTITY_INVOICED  := REC_LINE.BILL_QUANTITY;
         L_IFACE_LINES_REC.UNIT_PRICE         := REC_LINE.UNIT_PRICE;
         L_IFACE_LINES_REC.AMOUNT             := ROUND(L_IFACE_LINES_REC.QUANTITY_INVOICED *
                                                       L_IFACE_LINES_REC.UNIT_PRICE,
                                                       2);
         L_IFACE_LINES_REC.MATCH_OPTION       := L_MATCH_OPTION;

         L_IFACE_LINES_REC.RCV_TRANSACTION_ID  := REC_LINE.RCV_TRANSACTION_ID; --11744955
         L_IFACE_LINES_REC.RECEIPT_NUMBER      := REC_LINE.RECEIVE_NUMBER;
         L_IFACE_LINES_REC.SHIP_TO_LOCATION_ID := REC_LINE.SHIP_TO_LOCATION_ID;
         L_IFACE_LINES_REC.INVENTORY_ITEM_ID   := REC_LINE.ITEM_ID;
         L_IFACE_LINES_REC.ITEM_DESCRIPTION    := REC_LINE.ITEM_DESCRIPTION;

         INSERT INTO AP_INVOICE_LINES_INTERFACE
         VALUES L_IFACE_LINES_REC;

         UPDATE_LINE(P_HEADER_ID => P_HEADER_ID,
                     --P_PROCESS_GROUP_ID    => REC_GROUP_ID.PROCESS_GROUP_ID,
                     P_INF_INVOICE_LINE_ID => L_IFACE_LINES_REC.INVOICE_LINE_ID,
                     P_RCV_TRANSACTION_ID  => REC_LINE.RCV_TRANSACTION_ID,
                     P_PO_HEADER_ID        => REC_LINE.PO_HEADER_ID,
                     P_PO_LINE_ID          => REC_LINE.PO_LINE_ID,
                     P_LINE_LOCATION_ID    => REC_LINE.PO_LINE_LOCATION_ID,
                     P_ITEM_ID             => REC_LINE.ITEM_ID,
                     P_RECEIPT_NUMBER      => REC_LINE.RECEIVE_NUMBER);

         L_LINE_NUMBER := L_LINE_NUMBER + 1;
         L_BILL_AMOUNT := L_BILL_AMOUNT + L_IFACE_LINES_REC.AMOUNT;
      END LOOP;

      --如果没有导入行跳过
      IF L_LINE_NUMBER = 0 THEN
         L_ERR_COUNT := L_ERR_COUNT + 1;
         L_ERROR_MSG := L_ERROR_MSG || '当前发票没有需要处理的行,请检查;';
         GOTO ENDLOOP;
      END IF;

      L_IFACE_REC.INVOICE_NUM := L_CUX_AP_INVOICE_HEADERS_ALL.INVOICE_NUMBER;

      /* --Header
      IF L_LINE_NUMBER1 = 1 THEN
         L_IFACE_REC.INVOICE_NUM := L_CUX_AP_INVOICE_HEADERS_ALL.INVOICE_NUMBER;
      ELSE
         L_IFACE_REC.INVOICE_NUM := L_CUX_AP_INVOICE_HEADERS_ALL.INVOICE_NUMBER || '_1';
      END IF;*/

      L_INVOICE_TYPE_LOOKUP_CODE := 'MIXED'; --混合发票

      /* IF L_BILL_AMOUNT >= 0 THEN
         L_INVOICE_TYPE_LOOKUP_CODE := 'STANDARD';
      ELSE
         L_INVOICE_TYPE_LOOKUP_CODE := 'CREDIT';
      END IF;*/

      L_IFACE_REC.INVOICE_TYPE_LOOKUP_CODE := L_INVOICE_TYPE_LOOKUP_CODE;
      L_IFACE_REC.INVOICE_DATE             := L_CUX_AP_INVOICE_HEADERS_ALL.INVOICE_DATE;
      L_IFACE_REC.INVOICE_RECEIVED_DATE    := L_CUX_AP_INVOICE_HEADERS_ALL.INVOICE_RECEIVED_DATE;
      L_IFACE_REC.VENDOR_ID                := L_CUX_AP_INVOICE_HEADERS_ALL.VENDOR_ID;
      L_IFACE_REC.VENDOR_SITE_ID           := L_CUX_AP_INVOICE_HEADERS_ALL.VENDOR_SITE_ID;
      L_IFACE_REC.INVOICE_AMOUNT           := L_BILL_AMOUNT;
      L_IFACE_REC.INVOICE_CURRENCY_CODE    := L_CUX_AP_INVOICE_HEADERS_ALL.CURRENCY_CODE;
      L_IFACE_REC.EXCHANGE_RATE_TYPE       := L_CUX_AP_INVOICE_HEADERS_ALL.EXCHANGE_RATE_TYPE;
      --L_IFACE_REC.DOC_CATEGORY_CODE        := 'MIX INV';--mod by cshenyang 20220119 注释掉。因为序列编号为10位过大，不使用自动编号

      SELECT DECODE(L_IFACE_REC.EXCHANGE_RATE_TYPE,
                    NULL,
                    NULL,
                    L_CUX_AP_INVOICE_HEADERS_ALL.GL_DATE)
        INTO L_IFACE_REC.EXCHANGE_DATE
        FROM DUAL;

      L_IFACE_REC.EXCHANGE_RATE := L_CUX_AP_INVOICE_HEADERS_ALL.EXCHANGE_RATE;
      L_IFACE_REC.SOURCE        := 'AP_MATCH'; --Lookup type SOURCE
      L_IFACE_REC.GROUP_ID      := L_IFACE_REC.INVOICE_ID;
      L_IFACE_REC.ORG_ID        := L_CUX_AP_INVOICE_HEADERS_ALL.ORG_ID;
      L_IFACE_REC.DESCRIPTION   := L_CUX_AP_INVOICE_HEADERS_ALL.DESCRIPTION;
      L_IFACE_REC.TERMS_ID      := L_CUX_AP_INVOICE_HEADERS_ALL.TERMS_ID;
      --L_IFACE_REC.Goods_Received_Date          := date'2023-11-30';
      L_IFACE_REC.GOODS_RECEIVED_DATE            := L_IFACE_REC.INVOICE_DATE;

      INSERT INTO AP_INVOICES_INTERFACE
      VALUES L_IFACE_REC;

      --L_INF_INVOICE_HEADER_ID := L_IFACE_REC.INVOICE_ID || ';' || L_INF_INVOICE_HEADER_ID;
      L_INF_INVOICE_HEADER_ID := L_IFACE_REC.INVOICE_ID;

      UPDATE_HEADER(P_HEADER_ID => P_HEADER_ID, P_INF_INVOICE_HEADER_ID => L_INF_INVOICE_HEADER_ID);

      --批名
      L_BATCH_NAME := CUX_DOC_SEQUENCE_UTL2.NEXT_SEQ_NUMBER(P_DOC_TYPE   => 'AP_MATCH',
                                                            P_DOC_PREFIX => 'AP_MATCH' ||
                                                                            L_FORMAT_SYSDATE,
                                                            P_SEQ_LENGTH => 4,
                                                            P_PK1_VALUE  => P_ORG_ID,
                                                            P_PK2_VALUE  => L_FORMAT_SYSDATE);

      --调用接口引入创建发票
      V_CREATE_INVOICES := AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES(P_BATCH_NAME           => L_BATCH_NAME,
                                                                  P_GL_DATE              => L_CUX_AP_INVOICE_HEADERS_ALL.GL_DATE,
                                                                  P_HOLD_CODE            => NULL,
                                                                  P_HOLD_REASON          => NULL,
                                                                  P_COMMIT_CYCLES        => NULL,
                                                                  P_SOURCE               => L_IFACE_REC.SOURCE,
                                                                  P_GROUP_ID             => L_IFACE_REC.INVOICE_ID --debug huangdingfa20111217
                                                                 ,
                                                                  P_ORG_ID               => L_CUX_AP_INVOICE_HEADERS_ALL.ORG_ID,
                                                                  P_CONC_REQUEST_ID      => FND_GLOBAL.CONC_REQUEST_ID,
                                                                  P_DEBUG_SWITCH         => NULL,
                                                                  P_BATCH_ERROR_FLAG     => V_BATCH_ERROR_FLAG,
                                                                  P_INVOICES_FETCHED     => V_INVOICES_FETCHED,
                                                                  P_INVOICES_CREATED     => V_INVOICES_CREATED,
                                                                  P_TOTAL_INVOICE_AMOUNT => V_TOTAL_INVOICE_AMOUNT,
                                                                  P_PRINT_BATCH          => V_PRINT_BATCH,
                                                                  P_CALLING_SEQUENCE     => NULL);

      IF V_CREATE_INVOICES AND V_INVOICES_CREATED != 0 THEN
         --发票创建成功
         --IF L_INVOICE_TYPE_LOOKUP_CODE = 'STANDARD' THEN
         SELECT COUNT(1)
           INTO L_COUNT
           FROM AP_INVOICES_ALL AIA
          WHERE 1 = 1
            AND AIA.INVOICE_NUM = L_IFACE_REC.INVOICE_NUM
            AND AIA.ORG_ID = P_ORG_ID;

         IF L_COUNT <> 0 THEN

            --begin:mod by cshenyang 20220119 因为序列编号过长，创建发票不使用自动序列编号，通过程序获取(改用触发器)
            /*BEGIN
              SELECT ai.doc_sequence_value
                INTO v_doc_sequence_value
                FROM ap_invoices_all ai
               WHERE ai.invoice_id = l_iface_rec.invoice_num
                 AND ai.org_id = p_org_id;
            EXCEPTION
              WHEN OTHERS THEN
                v_doc_sequence_value := NULL;
            END;
             IF v_doc_sequence_value IS NULL THEN
               --生成凭证编号
               BEGIN
                  SELECT hou.set_of_books_id
                    INTO v_set_of_books_id
                    FROM hr_operating_units hou
                   WHERE hou.organization_id = p_org_id;
                 cux_ems_ap_interface_pkg.update_invoice_sequence(p_org_id            => p_org_id,
                                                                  p_invoice_id        => l_inf_invoice_header_id,
                                                                  p_set_books_id      => v_set_of_books_id,
                                                                  p_invoice_date      => l_cux_ap_invoice_headers_all.invoice_date,
                                                                  p_created_by        => g_user_id,
                                                                  p_error_desc        => L_ERROR_MSG,
                                                                  p_error_flag        => v_error_code,
                                                                  p_doc_category_code => 'MIX INV' --混合发票
                                                                  );
               EXCEPTION
                 WHEN OTHERS THEN
                   L_ERROR_MSG     := L_ERROR_MSG || '产生凭证编号出错！';
               END;
             END IF;*/
            --end:mod by cshenyang 20220112
            --删除没有选中的记录
            DELETE_LINE(P_HEADER_ID => P_HEADER_ID,
                        --P_PROCESS_GROUP_ID => REC_GROUP_ID.PROCESS_GROUP_ID,
                        P_CHECK => 'N');

            --插入开票历史表

            L_AP_MATCH_PO_BILL_HIS.HEADER_ID     := P_HEADER_ID;
            L_AP_MATCH_PO_BILL_HIS.ORG_ID        := P_ORG_ID;
            L_AP_MATCH_PO_BILL_HIS.VENDOR_ID     := L_CUX_AP_INVOICE_HEADERS_ALL.VENDOR_ID;
            L_AP_MATCH_PO_BILL_HIS.VENDO_SITE_ID := L_CUX_AP_INVOICE_HEADERS_ALL.VENDOR_SITE_ID;

            FOR REC_LINE IN (SELECT CAIL.*
                               FROM CUX_AP_INVOICE_LINES_ALL CAIL
                              WHERE 1 = 1
                                AND CAIL.HEADER_ID = P_HEADER_ID
                                AND NVL(CAIL.CHECKS, 'N') = 'Y'
                             --AND CAIL.PROCESS_GROUP_ID = REC_GROUP_ID.PROCESS_GROUP_ID
                             /*AND CAIL.BILL_QUANTITY > 0*/
                             )
            LOOP
               SELECT CUX_AP_MATCH_PO_BILL_HIS_S.NEXTVAL
                 INTO L_AP_MATCH_PO_BILL_HIS.TEMPLATE_ID
                 FROM DUAL;

               L_AP_MATCH_PO_BILL_HIS.LINE_ID             := REC_LINE.LINE_ID;
               L_AP_MATCH_PO_BILL_HIS.PO_HEADER_ID        := REC_LINE.PO_HEADER_ID;
               L_AP_MATCH_PO_BILL_HIS.PO_LINE_ID          := REC_LINE.PO_LINE_ID;
               L_AP_MATCH_PO_BILL_HIS.PO_DISTRIBUTION_ID  := REC_LINE.PO_DISTRIBUTION_ID;
               L_AP_MATCH_PO_BILL_HIS.PO_LINE_LOCATION_ID := REC_LINE.PO_LINE_LOCATION_ID;
               L_AP_MATCH_PO_BILL_HIS.PO_NUMBER           := REC_LINE.PO_NUMBER;
               L_AP_MATCH_PO_BILL_HIS.PO_RELEASE_ID       := REC_LINE.PO_RELEASE_ID;
               L_AP_MATCH_PO_BILL_HIS.ITEM_ID             := REC_LINE.ITEM_ID;
               L_AP_MATCH_PO_BILL_HIS.RECEIPT_NUMBER      := REC_LINE.RECEIVE_NUMBER;
               L_AP_MATCH_PO_BILL_HIS.TRANSTION_ID        := REC_LINE.TRANSACTION_ID;
               L_AP_MATCH_PO_BILL_HIS.RCV_TRANSTION_ID    := REC_LINE.RCV_TRANSACTION_ID;
               L_AP_MATCH_PO_BILL_HIS.BILL_QUANTITY       := REC_LINE.BILL_QUANTITY;
               L_AP_MATCH_PO_BILL_HIS.UNIT_PRICE          := REC_LINE.UNIT_PRICE;
               L_AP_MATCH_PO_BILL_HIS.BILL_AMOUNT         := REC_LINE.BILL_AMOUNT;

               L_AP_MATCH_PO_BILL_HIS.CREATED_BY        := G_USER_ID;
               L_AP_MATCH_PO_BILL_HIS.CREATION_DATE     := SYSDATE;
               L_AP_MATCH_PO_BILL_HIS.LAST_UPDATE_DATE  := SYSDATE;
               L_AP_MATCH_PO_BILL_HIS.LAST_UPDATE_LOGIN := G_LOGIN_ID;
               L_AP_MATCH_PO_BILL_HIS.LAST_UPDATED_BY   := G_USER_ID;

               INSERT_BILL_HIS(P_AP_MATCH_PO_BILL_HIS => L_AP_MATCH_PO_BILL_HIS,
                               X_RETURN_STATUS        => X_RETURN_STATUS,
                               X_MSG_DATA             => X_MSG_DATA);

               RAISE_EXCEPTION(X_RETURN_STATUS);
            END LOOP;
            L_ERROR_MSG := L_ERROR_MSG || '混合发票【' || L_IFACE_REC.INVOICE_NUM || '】创建发票成功';
         ELSE
            L_ERR_COUNT     := L_ERR_COUNT + 1;
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            L_ERROR_MSG     := L_ERROR_MSG || '混合发票【' || L_IFACE_REC.INVOICE_NUM || '】导入失败';
         END IF;

         --L_INVOICE_STSTUS := '已导入';

         UPDATE_LINE(P_HEADER_ID => P_HEADER_ID,
                     --P_PROCESS_GROUP_ID => REC_GROUP_ID.PROCESS_GROUP_ID,
                     P_PROCESS_STATUS => X_RETURN_STATUS,
                     P_PROCESS_MSG    => L_ERROR_MSG);
      ELSE
         L_ERR_COUNT := L_ERR_COUNT + 1;
         --L_INVOICE_STSTUS := '导入失败';
         --X_RETURN_STATUS  := FND_API.G_RET_STS_ERROR;
         /*         IF L_INVOICE_TYPE_LOOKUP_CODE = 'STANDARD' THEN
            L_ERROR_MSG := L_ERROR_MSG || '标准发票【' || L_IFACE_REC.INVOICE_NUM || '】导入失败';
         ELSIF L_INVOICE_TYPE_LOOKUP_CODE = 'CREDIT' THEN
            L_ERROR_MSG := L_ERROR_MSG || '贷项通知单【' || L_IFACE_REC.INVOICE_NUM || '】导入失败';
         END IF;
         */
         L_ERROR_MSG := L_ERROR_MSG || '混合发票【' || L_IFACE_REC.INVOICE_NUM || '】导入失败';

         FOR REC_LINE IN CUR_LINE_MSG
         LOOP
            L_LINE_ERR_MSG := GET_LINE_ERROR_MSG(P_INVOICE_ID      => L_IFACE_REC.INVOICE_ID,
                                                 P_INVOICE_LINE_ID => REC_LINE.SOURCE_LINE_ID);

            UPDATE_LINE(P_HEADER_ID => P_HEADER_ID,
                        --P_PROCESS_GROUP_ID => REC_GROUP_ID.PROCESS_GROUP_ID,
                        P_LINE_ID        => REC_LINE.LINE_ID,
                        P_PROCESS_STATUS => 'E',
                        P_PROCESS_MSG    => L_LINE_ERR_MSG);
         END LOOP;

         L_ERROR_MSG := L_ERROR_MSG || '失败原因是:' ||
                        GET_HEADER_ERROR_MSG(P_INVOICE_ID => L_IFACE_REC.INVOICE_ID);

      END IF;

      <<ENDLOOP>>
      NULL;

      IF L_ERR_COUNT <> 0 THEN
         L_INVOICE_STSTUS := '导入失败';
         X_RETURN_STATUS  := FND_API.G_RET_STS_ERROR;
      ELSE
         L_INVOICE_STSTUS := '已导入';
      END IF;

      UPDATE_HEADER(P_HEADER_ID      => P_HEADER_ID,
                    P_INVOICE_STSTUS => L_INVOICE_STSTUS,
                    P_PROCESS_STATUS => X_RETURN_STATUS,
                    P_PROCESS_MSG    => L_ERROR_MSG);

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);

         L_ERROR_MSG := L_ERROR_MSG || '失败原因是:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                        SQLERRM;
         UPDATE_HEADER(P_HEADER_ID      => P_HEADER_ID,
                       P_INVOICE_STSTUS => '导入失败',
                       P_PROCESS_STATUS => X_RETURN_STATUS,
                       P_PROCESS_MSG    => L_ERROR_MSG);

         UPDATE_LINE(P_HEADER_ID      => P_HEADER_ID,
                     P_PROCESS_STATUS => X_RETURN_STATUS,
                     P_PROCESS_MSG    => L_ERROR_MSG);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
         L_ERROR_MSG     := L_ERROR_MSG || '失败原因是:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                            SQLERRM;
         UPDATE_HEADER(P_HEADER_ID      => P_HEADER_ID,
                       P_INVOICE_STSTUS => '导入失败',
                       P_PROCESS_STATUS => X_RETURN_STATUS,
                       P_PROCESS_MSG    => L_ERROR_MSG);

         UPDATE_LINE(P_HEADER_ID      => P_HEADER_ID,
                     P_PROCESS_STATUS => X_RETURN_STATUS,
                     P_PROCESS_MSG    => L_ERROR_MSG);
   END CREATE_INVOICE;
END CUX_AP_INVOICE_MATCH_PVT;
/

