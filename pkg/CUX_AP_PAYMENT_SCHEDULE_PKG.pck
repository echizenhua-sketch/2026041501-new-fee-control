
  CREATE OR REPLACE PACKAGE "APPS"."CUX_AP_PAYMENT_SCHEDULE_PKG" IS
   /*==================================================
   Copyright (C) alpha
              AllRights Reserved
   ==================================================*/
   /*==================================================
   Program Name:
       cux_ap_payment_schedule_pkg
   Description:
       付款计划导入包

   History:
       1.00  2016-10-13  sery  Creation
   ==================================================*/

   /*==================================================
   Procedure Name :
       main
   Description:
       接口主程序
   Argument:
   History:
       1.00  2016-10-13  sery  Creation
   ==================================================*/
   PROCEDURE MAIN(ERRBUF        OUT VARCHAR2,
                  RETCODE       OUT VARCHAR2,
                  P_ORG_ID      IN NUMBER,
                  P_INVOICE_NUM IN VARCHAR2,
                  P_USER        IN VARCHAR2);
   /*==================================================
   Procedure Name :
       create_schedule
   Description:
       付款计划插入
   Argument:
   History:
       1.00  2016-10-13  sery  Creation
   ==================================================*/
   PROCEDURE CREATE_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL);
   PROCEDURE UPDATE_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL);
   PROCEDURE CREATE_EMPLOYEE_SUPPLIER(X_RETURN_STATUS    OUT VARCHAR2,
                                      X_RETURN_MSG       OUT VARCHAR2,
                                      X_ERR_COUNT        OUT NUMBER,
                                      X_VENDOR_ID        OUT NUMBER,
                                      X_VENDOR_SITE_ID   OUT NUMBER,
                                      P_ORG_ID           IN NUMBER,
                                      P_EMPLOYER_NO      IN VARCHAR2,
                                      P_EMPLOYER_NAME    IN VARCHAR2,
                                      P_VENDOR_SITE_CODE IN VARCHAR2,
                                      P_BANK_ID          IN NUMBER,
                                      P_BRANCH_ID        IN NUMBER,
                                      P_BANK_ACCOUNT     IN VARCHAR2);

END CUX_AP_PAYMENT_SCHEDULE_PKG;
/

  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AP_PAYMENT_SCHEDULE_PKG" IS
   PROCEDURE LOG(P_MSG IN VARCHAR2) AS
   BEGIN
      CUX_CONC_UTL.LOG_MSG(P_MSG);
   END;


   FUNCTION GET_CROSS_AMOUNT(P_INVOICE_NUMBER IN VARCHAR2,
                             P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                             P_SHORT_CODE     IN NUMBER,
                             P_UPDATE_FLAG    IN VARCHAR2) RETURN NUMBER IS
      L_CROSS_AMOUNT NUMBER;

   BEGIN
      SELECT NVL(SUM(CPS.PAYMENT_AMOUNT), 0)
        INTO L_CROSS_AMOUNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
         AND CPS.INT_STATUS <> 'SUCCESS';
      RETURN L_CROSS_AMOUNT;
   END;



   PROCEDURE UPDATE_INVOICE_STATUS(X_RETURN_STATUS  OUT VARCHAR2,
                                   X_RETURN_MSG     OUT VARCHAR2,
                                   P_INVOICE_NUMBER IN VARCHAR2,
                                   P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                   P_SHORT_CODE     IN NUMBER,
                                   P_UPDATE_FLAG    IN VARCHAR2,
                                   P_STATUS_CODE    IN VARCHAR2,
                                   P_ERROR_MSG      IN VARCHAR2 DEFAULT NULL) IS
   BEGIN
      X_RETURN_STATUS := 'S';
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.INT_STATUS = P_STATUS_CODE,
             CPS.INT_MES    = P_ERROR_MSG
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SUBSTR(SQLERRM, 1, 2000);
   END;
   /*==================================================
   Procedure Name :
       create_schedule
   Description:
       付款计划插入
   Argument:
   History:
       1.00  2016-10-13  sery  Creation
   ==================================================*/
   PROCEDURE CREATE_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL) IS

      V_INTERFACE_ID NUMBER;
      --创建付款计划
      CURSOR CUR_INS_SCHEDULE_HEADERS IS
         SELECT DISTINCT CPS.EXPENSE_DOC_NUM,
                         CPS.VENDOR_ID,
                         CPS.ORG_ID          SHORT_CODE,
                         HOU.ORGANIZATION_ID ORG_ID,
                         CPS.UPDATE_FLAG,
                         AIA.INVOICE_AMOUNT  GROSS_AMOUNT
         /*cps.gross_amount*/
           FROM CUX_PAYMENT_SCHEDULES CPS,
                HR_OPERATING_UNITS    HOU,
                AP_INVOICES_ALL       AIA
          WHERE 1 = 1
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN ('UNPROCESS', 'FAILED') --未处理
            AND CPS.UPDATE_FLAG = 'N' --新增付款计划
            AND CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)
            AND CPS.ORG_ID = HOU.SHORT_CODE
            AND AIA.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
            AND AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
            AND AIA.ORG_ID = HOU.ORGANIZATION_ID
            AND HOU.ORGANIZATION_ID = NVL(P_ORG_ID, HOU.ORGANIZATION_ID)
         /*and exists
         (select 1
                  from ap_invoices_all aia
                 where aia.invoice_num = cps.expense_doc_num
                   and aia.vendor_id = nvl(cps.vendor_id, aia.vendor_id)
                   and aia.org_id = hou.organization_id)*/
         ;

      CURSOR CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER IN VARCHAR2,
                                    P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                    P_SHORT_CODE     IN NUMBER,
                                    P_UPDATE_FLAG    IN VARCHAR2) IS
         SELECT CPS.INTERFACE_ID,
                CPS.EXPENSE_DOC_NUM,
                CPS.VENDOR_ID,
                CPS.ORG_ID,
                CPS.PLANNED_PAYMENT_ID,
                CPS.CURRENCY_CODE,
                CPS.DUE_DATE,
                CPS.GROSS_AMOUNT,
                CPS.PAYMENT_AMOUNT,
                CPS.FROZEN_FLAG,
                CPS.UPDATE_FLAG,
                CPS.PAYMENT_PRIORITY,
                CPS.INT_STATUS,
                CPS.PAYMENT_METHOD,
                CPS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
                CPS.DESCRIPTION
           FROM CUX_PAYMENT_SCHEDULES CPS
          WHERE 1 = 1
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN ('UNPROCESS', 'FAILED') --未处理
            AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = P_UPDATE_FLAG;
      L_INVOICE_NUMBER            VARCHAR2(50);
      L_VENDOR_ID                 NUMBER;
      L_SHORT_CODE                NUMBER;
      L_UPDATE_FLAG               VARCHAR2(1);
      L_CROSS_AMOUNT              NUMBER;
      L_INVOICE_ID                NUMBER;
      L_INVOICE_REMAIN_AMOUNT     NUMBER;
      L_BATCH_ID                  AP_PAYMENT_SCHEDULES_ALL.BATCH_ID%TYPE;
      L_EXTERNAL_BANK_ACCOUNT_ID  AP_PAYMENT_SCHEDULES_ALL.EXTERNAL_BANK_ACCOUNT_ID%TYPE;
      L_REMITTANCE_MESSAGE1       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE1%TYPE;
      L_REMITTANCE_MESSAGE2       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE2%TYPE;
      L_REMITTANCE_MESSAGE3       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE3%TYPE;
      L_REMIT_TO_SUPPLIER_NAME    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_NAME%TYPE;
      L_REMIT_TO_SUPPLIER_ID      AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_ID%TYPE;
      L_REMIT_TO_SUPPLIER_SITE    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE%TYPE;
      L_REMIT_TO_SUPPLIER_SITE_ID AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE_ID%TYPE;
      L_RELATIONSHIP_ID           AP_PAYMENT_SCHEDULES_ALL.RELATIONSHIP_ID%TYPE;
      L_PAYMENT_SCHD_REC          AP_PAYMENT_SCHEDULES_ALL%ROWTYPE;
      L_PAYMENT_NUM               NUMBER;
      L_PAYMENT_METHOD_NAME       VARCHAR2(50);
      L_PAYED                     VARCHAR2(1);
      L_MSG                       VARCHAR2(500);
      L_EXCEPTION EXCEPTION;
   BEGIN
      X_RETURN_STATUS := 'S';
      X_ERR_COUNT     := 0;
      FOR REC_INS_SCHEDULE_HEADERS IN CUR_INS_SCHEDULE_HEADERS
      LOOP
         L_PAYED := 'N';
         BEGIN
            LOG('发票号:' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM || '进行创建付款计划');
            L_INVOICE_NUMBER := REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM;
            L_VENDOR_ID      := REC_INS_SCHEDULE_HEADERS.VENDOR_ID;
            L_SHORT_CODE     := REC_INS_SCHEDULE_HEADERS.SHORT_CODE;
            L_UPDATE_FLAG    := REC_INS_SCHEDULE_HEADERS.UPDATE_FLAG;
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID,
                      AIA.EXTERNAL_BANK_ACCOUNT_ID,
                      AIA.REMITTANCE_MESSAGE1,
                      AIA.REMITTANCE_MESSAGE2,
                      AIA.REMITTANCE_MESSAGE3,
                      AIA.REMIT_TO_SUPPLIER_NAME,
                      AIA.REMIT_TO_SUPPLIER_ID,
                      AIA.REMIT_TO_SUPPLIER_SITE,
                      AIA.REMIT_TO_SUPPLIER_SITE_ID,
                      AIA.RELATIONSHIP_ID
                 INTO L_INVOICE_ID,
                      L_BATCH_ID,
                      L_EXTERNAL_BANK_ACCOUNT_ID,
                      L_REMITTANCE_MESSAGE1,
                      L_REMITTANCE_MESSAGE2,
                      L_REMITTANCE_MESSAGE3,
                      L_REMIT_TO_SUPPLIER_NAME,
                      L_REMIT_TO_SUPPLIER_ID,
                      L_REMIT_TO_SUPPLIER_SITE,
                      L_REMIT_TO_SUPPLIER_SITE_ID,
                      L_RELATIONSHIP_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_NUM = L_INVOICE_NUMBER
                  AND AIA.ORG_ID = REC_INS_SCHEDULE_HEADERS.ORG_ID
                  AND AIA.VENDOR_ID = NVL(L_VENDOR_ID, AIA.VENDOR_ID);
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG       := '未在发票中找到供应商,或者找到多个';
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  LOG('未在发票中找到供应商,或者找到多个');
                  RAISE L_EXCEPTION;
            END;
            /*update_invoice_status(x_return_status=>x_return_status,
            x_return_msg=>x_return_msg,
            p_invoice_number=>l_invoice_number,
            p_vendor_id    =>l_vendor_id,
            p_short_code   =>l_short_code,
            p_update_flag  =>l_update_flag,
            p_status_code  =>'PROCESSING');*/
            IF X_RETURN_STATUS = 'S' THEN
               L_CROSS_AMOUNT := GET_CROSS_AMOUNT(P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                                  P_VENDOR_ID      => L_VENDOR_ID,
                                                  P_SHORT_CODE     => L_SHORT_CODE,
                                                  P_UPDATE_FLAG    => L_UPDATE_FLAG);
               SELECT AIA.INVOICE_AMOUNT - NVL(AIA.AMOUNT_PAID, 0)
                 INTO L_INVOICE_REMAIN_AMOUNT
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_ID = L_INVOICE_ID;

               IF L_INVOICE_REMAIN_AMOUNT <> L_CROSS_AMOUNT THEN
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  L_MSG       := '进行创建付款计划时发现明细行的总金额与发票未支付金额不一致';
                  LOG('发票号:' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                      '进行创建付款计划时发现明细行的总金额与发票未支付金额不一致!');
                  RAISE L_EXCEPTION;
               END IF;
               --已经部分支付的进行状态更新
               UPDATE AP_PAYMENT_SCHEDULES_ALL PS
                  SET PS.AMOUNT_REMAINING    = 0,
                      PS.PAYMENT_STATUS_FLAG = 'Y',
                      PS.GROSS_AMOUNT        = PS.GROSS_AMOUNT - NVL(PS.AMOUNT_REMAINING, 0)
                WHERE PS.INVOICE_ID = L_INVOICE_ID
                  AND PS.GROSS_AMOUNT > NVL(PS.AMOUNT_REMAINING, 0); --已经有支付金额的
               IF SQL%FOUND THEN
                  --存在部分支付,
                  L_PAYED := 'Y';
               END IF;

               IF L_PAYED = 'N' THEN
                  --不存在支付行，则将创建的默认付款计划给删除
                  DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = L_INVOICE_ID;
               END IF;

               --获取最大的pamyment_num
               SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                 INTO L_PAYMENT_NUM
                 FROM AP_PAYMENT_SCHEDULES_ALL APS
                WHERE APS.INVOICE_ID = L_INVOICE_ID;

               FOR REC_INS_SCHEDULE_LINES IN CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  BEGIN
                     --检查付款方式
                     BEGIN
                        SELECT PM.PAYMENT_METHOD_NAME
                          INTO L_PAYMENT_METHOD_NAME
                          FROM IBY_PAYMENT_METHODS_VL PM
                         WHERE PM.INACTIVE_DATE IS NULL
                           AND PM.PAYMENT_METHOD_CODE =
                               NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK');
                     EXCEPTION
                        WHEN OTHERS THEN
                           L_MSG       := '付款方式错误';
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           RAISE L_EXCEPTION;
                     END;
                     --进行创建
                     INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                        (INVOICE_ID,
                         PAYMENT_NUM,
                         DUE_DATE,
                         DISCOUNT_DATE,
                         SECOND_DISCOUNT_DATE,
                         THIRD_DISCOUNT_DATE,
                         LAST_UPDATE_DATE,
                         LAST_UPDATED_BY,
                         LAST_UPDATE_LOGIN,
                         CREATION_DATE,
                         CREATED_BY,
                         PAYMENT_CROSS_RATE,
                         GROSS_AMOUNT,
                         INV_CURR_GROSS_AMOUNT,
                         DISCOUNT_AMOUNT_AVAILABLE,
                         SECOND_DISC_AMT_AVAILABLE,
                         THIRD_DISC_AMT_AVAILABLE,
                         AMOUNT_REMAINING,
                         DISCOUNT_AMOUNT_REMAINING,
                         PAYMENT_PRIORITY,
                         HOLD_FLAG,
                         PAYMENT_STATUS_FLAG,
                         BATCH_ID,
                         PAYMENT_METHOD_CODE,
                         EXTERNAL_BANK_ACCOUNT_ID,
                         ORG_ID,
                         REMITTANCE_MESSAGE1,
                         REMITTANCE_MESSAGE2,
                         REMITTANCE_MESSAGE3,
                         REMIT_TO_SUPPLIER_NAME,
                         REMIT_TO_SUPPLIER_ID,
                         REMIT_TO_SUPPLIER_SITE,
                         REMIT_TO_SUPPLIER_SITE_ID,
                         RELATIONSHIP_ID,
                         ATTRIBUTE2,
                         ATTRIBUTE3)
                     VALUES
                        (L_INVOICE_ID,
                         L_PAYMENT_NUM, --取当前发票计划的最大值
                         REC_INS_SCHEDULE_LINES.DUE_DATE,
                         NULL,
                         NULL,
                         NULL,
                         SYSDATE,
                         FND_GLOBAL.USER_ID,
                         FND_GLOBAL.LOGIN_ID,
                         SYSDATE,
                         FND_GLOBAL.USER_ID,
                         1,
                         REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                         REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                         NULL,
                         NULL,
                         NULL,
                         REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                         0,
                         NVL(REC_INS_SCHEDULE_LINES.PAYMENT_PRIORITY, 99),
                         NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG, 'N'),
                         'N',
                         L_BATCH_ID,
                         NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK'),
                         L_EXTERNAL_BANK_ACCOUNT_ID,
                         REC_INS_SCHEDULE_HEADERS.ORG_ID,
                         L_REMITTANCE_MESSAGE1,
                         L_REMITTANCE_MESSAGE2,
                         L_REMITTANCE_MESSAGE3,
                         L_REMIT_TO_SUPPLIER_NAME,
                         L_REMIT_TO_SUPPLIER_ID,
                         L_REMIT_TO_SUPPLIER_SITE,
                         L_REMIT_TO_SUPPLIER_SITE_ID,
                         L_RELATIONSHIP_ID,
                         REC_INS_SCHEDULE_LINES.PLANNED_PAYMENT_ID,
                         REC_INS_SCHEDULE_LINES.REQUEST_NO);

                     L_PAYMENT_NUM := L_PAYMENT_NUM + 1;
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_MSG        := SUBSTR(SQLERRM, 1, 500);
                        X_RETURN_MSG := X_RETURN_MSG || SQLERRM || SQLCODE;
                        X_ERR_COUNT  := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END LOOP;
            END IF;

            UPDATE_INVOICE_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                  X_RETURN_MSG     => X_RETURN_MSG,
                                  P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                  P_VENDOR_ID      => L_VENDOR_ID,
                                  P_SHORT_CODE     => L_SHORT_CODE,
                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                  P_STATUS_CODE    => 'SUCCESS');
            COMMIT;
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK; --回滚数据
               UPDATE_INVOICE_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                     X_RETURN_MSG     => X_RETURN_MSG,
                                     P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                     P_VENDOR_ID      => L_VENDOR_ID,
                                     P_SHORT_CODE     => L_SHORT_CODE,
                                     P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                     P_STATUS_CODE    => 'FAILED',
                                     P_ERROR_MSG      => L_MSG);
               COMMIT;
         END;
      END LOOP;
      IF X_ERR_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
   END CREATE_SCHEDULE;

   /*==================================================
   Procedure Name :
       update_schedule
   Description:
       付款计划更新
   Argument:
   History:
       1.00  2016-10-13  sery  Creation
   ==================================================*/
   PROCEDURE UPDATE_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL) IS

      V_INTERFACE_ID NUMBER;
      --创建付款计划
      CURSOR CUR_UPD_SCHEDULE_HEADERS IS
         SELECT DISTINCT CPS.EXPENSE_DOC_NUM,
                         CPS.VENDOR_ID,
                         CPS.ORG_ID          SHORT_CODE,
                         HOU.ORGANIZATION_ID ORG_ID,
                         CPS.UPDATE_FLAG
           FROM CUX_PAYMENT_SCHEDULES CPS,
                HR_OPERATING_UNITS    HOU
          WHERE 1 = 1
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN ('UNPROCESS', 'FAILED') --未处理
            AND CPS.UPDATE_FLAG = 'Y' --新增付款计划
            AND CPS.EXPENSE_DOC_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)
            AND CPS.ORG_ID = HOU.SHORT_CODE
            AND HOU.ORGANIZATION_ID = NVL(P_ORG_ID, HOU.ORGANIZATION_ID)
            AND EXISTS (SELECT 1
                   FROM AP_INVOICES_ALL AIA
                  WHERE AIA.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
                    AND AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
                    AND AIA.ORG_ID = HOU.ORGANIZATION_ID);

      CURSOR CUR_UPD_SCHEDULE_LINES(P_INVOICE_NUMBER IN VARCHAR2,
                                    P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                    P_SHORT_CODE     IN NUMBER,
                                    P_UPDATE_FLAG    IN VARCHAR2) IS
         SELECT CPS.INTERFACE_ID,
                CPS.EXPENSE_DOC_NUM,
                CPS.VENDOR_ID,
                CPS.ORG_ID,
                CPS.PLANNED_PAYMENT_ID,
                CPS.CURRENCY_CODE,
                CPS.DUE_DATE,
                CPS.GROSS_AMOUNT,
                CPS.PAYMENT_AMOUNT,
                CPS.FROZEN_FLAG,
                CPS.UPDATE_FLAG,
                CPS.PAYMENT_PRIORITY,
                CPS.INT_STATUS,
                CPS.PAYMENT_METHOD,
                CPS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
                CPS.DESCRIPTION
           FROM CUX_PAYMENT_SCHEDULES CPS
          WHERE 1 = 1
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN ('UNPROCESS', 'FAILED') --未处理
            AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = P_UPDATE_FLAG;

      L_INVOICE_NUMBER            VARCHAR2(50);
      L_VENDOR_ID                 NUMBER;
      L_SHORT_CODE                NUMBER;
      L_UPDATE_FLAG               VARCHAR2(1);
      L_CROSS_AMOUNT              NUMBER;
      L_INVOICE_ID                NUMBER;
      L_BATCH_ID                  AP_PAYMENT_SCHEDULES_ALL.BATCH_ID%TYPE;
      L_EXTERNAL_BANK_ACCOUNT_ID  AP_PAYMENT_SCHEDULES_ALL.EXTERNAL_BANK_ACCOUNT_ID%TYPE;
      L_REMITTANCE_MESSAGE1       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE1%TYPE;
      L_REMITTANCE_MESSAGE2       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE2%TYPE;
      L_REMITTANCE_MESSAGE3       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE3%TYPE;
      L_REMIT_TO_SUPPLIER_NAME    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_NAME%TYPE;
      L_REMIT_TO_SUPPLIER_ID      AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_ID%TYPE;
      L_REMIT_TO_SUPPLIER_SITE    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE%TYPE;
      L_REMIT_TO_SUPPLIER_SITE_ID AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE_ID%TYPE;
      L_RELATIONSHIP_ID           AP_PAYMENT_SCHEDULES_ALL.RELATIONSHIP_ID%TYPE;
      L_PAYMENT_SCHD_REC          AP_PAYMENT_SCHEDULES_ALL%ROWTYPE;
      L_PAYMENT_NUM               NUMBER;
      L_DUMMY                     NUMBER;
      L_MSG                       VARCHAR2(500);
      L_EXCEPTION EXCEPTION;
   BEGIN
      X_RETURN_STATUS := 'S';
      X_ERR_COUNT     := 0;
      FOR REC_UPD_SCHEDULE_HEADERS IN CUR_UPD_SCHEDULE_HEADERS
      LOOP

         BEGIN
            LOG('发票号:' || REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM || '进行更新付款计划');
            L_INVOICE_NUMBER := REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM;
            L_VENDOR_ID      := REC_UPD_SCHEDULE_HEADERS.VENDOR_ID;
            L_SHORT_CODE     := REC_UPD_SCHEDULE_HEADERS.SHORT_CODE;
            L_UPDATE_FLAG    := REC_UPD_SCHEDULE_HEADERS.UPDATE_FLAG;
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID,
                      AIA.EXTERNAL_BANK_ACCOUNT_ID,
                      AIA.REMITTANCE_MESSAGE1,
                      AIA.REMITTANCE_MESSAGE2,
                      AIA.REMITTANCE_MESSAGE3,
                      AIA.REMIT_TO_SUPPLIER_NAME,
                      AIA.REMIT_TO_SUPPLIER_ID,
                      AIA.REMIT_TO_SUPPLIER_SITE,
                      AIA.REMIT_TO_SUPPLIER_SITE_ID,
                      AIA.RELATIONSHIP_ID
                 INTO L_INVOICE_ID,
                      L_BATCH_ID,
                      L_EXTERNAL_BANK_ACCOUNT_ID,
                      L_REMITTANCE_MESSAGE1,
                      L_REMITTANCE_MESSAGE2,
                      L_REMITTANCE_MESSAGE3,
                      L_REMIT_TO_SUPPLIER_NAME,
                      L_REMIT_TO_SUPPLIER_ID,
                      L_REMIT_TO_SUPPLIER_SITE,
                      L_REMIT_TO_SUPPLIER_SITE_ID,
                      L_RELATIONSHIP_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_NUM = L_INVOICE_NUMBER
                  AND AIA.ORG_ID = REC_UPD_SCHEDULE_HEADERS.ORG_ID
                  AND AIA.VENDOR_ID = NVL(L_VENDOR_ID, AIA.VENDOR_ID);
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG       := '未找到发票,或者找到多个';
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  LOG('未找到发票,或者找到多个');
                  RAISE L_EXCEPTION;
            END;
            /*update_invoice_status(x_return_status=>x_return_status,
            x_return_msg=>x_return_msg,
            p_invoice_number=>l_invoice_number,
            p_vendor_id    =>l_vendor_id,
            p_short_code   =>l_short_code,
            p_update_flag  =>l_update_flag,
            p_status_code  =>'PROCESSING');*/
            IF X_RETURN_STATUS = 'S' THEN
               FOR REC_UPD_SCHEDULE_LINES IN CUR_UPD_SCHEDULE_LINES(P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  BEGIN

                     --1.首先检查需要更新的付款计划行是否有创建
                     SELECT COUNT(1)
                       INTO L_DUMMY
                       FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = L_INVOICE_ID
                        AND APS.ATTRIBUTE2 = REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID
                        AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --未推送到资金--add by sery 20161114
                        AND APS.AMOUNT_REMAINING >= REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                        AND APS.AMOUNT_REMAINING <> 0;

                     IF L_DUMMY = 0 THEN
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        L_MSG       := '需要更新的付款计划行尚未创建付款计划,或者可支付金额为0';
                        LOG('需要更新的付款计划行尚未创建付款计划,或者可支付金额为0');
                        RAISE L_EXCEPTION;
                     END IF;

                     SELECT COUNT(1)
                       INTO L_DUMMY
                       FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = L_INVOICE_ID
                        AND APS.ATTRIBUTE2 = REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID
                        AND APS.AMOUNT_REMAINING = REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                        AND APS.PAYMENT_STATUS_FLAG <> 'Y'
                        AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                        AND APS.DUE_DATE <> REC_UPD_SCHEDULE_LINES.DUE_DATE;

                     IF L_DUMMY > 0 THEN
                        --更新due_date
                        UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                           SET APS.DUE_DATE = REC_UPD_SCHEDULE_LINES.DUE_DATE
                         WHERE APS.INVOICE_ID = L_INVOICE_ID
                           AND APS.ATTRIBUTE2 = REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID
                           AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                           AND APS.AMOUNT_REMAINING = REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                           AND APS.PAYMENT_STATUS_FLAG <> 'Y';

                        L_DUMMY := 0;
                     END IF;

                     IF L_DUMMY = 0 THEN
                        --拆分付款计划
                        FOR DATA IN (SELECT *
                                       FROM (SELECT APS.*
                                               FROM AP_PAYMENT_SCHEDULES_ALL APS
                                              WHERE APS.INVOICE_ID = L_INVOICE_ID
                                                AND APS.ATTRIBUTE2 =
                                                    REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID
                                                AND APS.AMOUNT_REMAINING >=
                                                    REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT --MODIFIED BY ECHIZEN_HUA 20161219 增加金额相等的情况
                                                AND APS.AMOUNT_REMAINING > 0
                                                AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                                                AND APS.PAYMENT_STATUS_FLAG <> 'Y'
                                              ORDER BY APS.PAYMENT_NUM)
                                      WHERE ROWNUM = 1)
                        LOOP
                           --更新原有的gross_amount和amount_remaining.
                           UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                              SET APS.GROSS_AMOUNT     = APS.GROSS_AMOUNT -
                                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  APS.AMOUNT_REMAINING = APS.AMOUNT_REMAINING -
                                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  APS.HOLD_FLAG        = 'Y'
                            WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                              AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;

                           --插入新的记录
                           SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                             INTO L_PAYMENT_NUM
                             FROM AP_PAYMENT_SCHEDULES_ALL APS
                            WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                           INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                              (INVOICE_ID,
                               PAYMENT_NUM,
                               DUE_DATE,
                               DISCOUNT_DATE,
                               SECOND_DISCOUNT_DATE,
                               THIRD_DISCOUNT_DATE,
                               LAST_UPDATE_DATE,
                               LAST_UPDATED_BY,
                               LAST_UPDATE_LOGIN,
                               CREATION_DATE,
                               CREATED_BY,
                               PAYMENT_CROSS_RATE,
                               GROSS_AMOUNT,
                               INV_CURR_GROSS_AMOUNT,
                               DISCOUNT_AMOUNT_AVAILABLE,
                               SECOND_DISC_AMT_AVAILABLE,
                               THIRD_DISC_AMT_AVAILABLE,
                               AMOUNT_REMAINING,
                               DISCOUNT_AMOUNT_REMAINING,
                               PAYMENT_PRIORITY,
                               HOLD_FLAG,
                               PAYMENT_STATUS_FLAG,
                               BATCH_ID,
                               PAYMENT_METHOD_CODE,
                               EXTERNAL_BANK_ACCOUNT_ID,
                               ORG_ID,
                               REMITTANCE_MESSAGE1,
                               REMITTANCE_MESSAGE2,
                               REMITTANCE_MESSAGE3,
                               REMIT_TO_SUPPLIER_NAME,
                               REMIT_TO_SUPPLIER_ID,
                               REMIT_TO_SUPPLIER_SITE,
                               REMIT_TO_SUPPLIER_SITE_ID,
                               RELATIONSHIP_ID,
                               ATTRIBUTE2,
                               ATTRIBUTE3,
                               ATTRIBUTE4)
                           VALUES
                              (L_INVOICE_ID,
                               L_PAYMENT_NUM, --取当前发票计划的最大值
                               REC_UPD_SCHEDULE_LINES.DUE_DATE,
                               NULL,
                               NULL,
                               NULL,
                               SYSDATE,
                               FND_GLOBAL.USER_ID,
                               FND_GLOBAL.LOGIN_ID,
                               SYSDATE,
                               FND_GLOBAL.USER_ID,
                               1,
                               REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               NULL,
                               NULL,
                               NULL,
                               REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               0,
                               NVL(REC_UPD_SCHEDULE_LINES.PAYMENT_PRIORITY, 99),
                               'N',
                               'N',
                               L_BATCH_ID,
                               NVL(REC_UPD_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK'),
                               L_EXTERNAL_BANK_ACCOUNT_ID,
                               REC_UPD_SCHEDULE_HEADERS.ORG_ID,
                               L_REMITTANCE_MESSAGE1,
                               L_REMITTANCE_MESSAGE2,
                               L_REMITTANCE_MESSAGE3,
                               L_REMIT_TO_SUPPLIER_NAME,
                               L_REMIT_TO_SUPPLIER_ID,
                               L_REMIT_TO_SUPPLIER_SITE,
                               L_REMIT_TO_SUPPLIER_SITE_ID,
                               L_RELATIONSHIP_ID,
                               REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID,
                               REC_UPD_SCHEDULE_LINES.REQUEST_NO,
                               REC_UPD_SCHEDULE_LINES.INTERFACE_ID);
                        END LOOP;
                     END IF;
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_MSG       := SUBSTR(SQLERRM, 1, 500);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END LOOP;
            END IF;
            UPDATE_INVOICE_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                  X_RETURN_MSG     => X_RETURN_MSG,
                                  P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                  P_VENDOR_ID      => L_VENDOR_ID,
                                  P_SHORT_CODE     => L_SHORT_CODE,
                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                  P_STATUS_CODE    => 'SUCCESS');
            COMMIT;
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK;
               UPDATE_INVOICE_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                     X_RETURN_MSG     => X_RETURN_MSG,
                                     P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                     P_VENDOR_ID      => L_VENDOR_ID,
                                     P_SHORT_CODE     => L_SHORT_CODE,
                                     P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                     P_STATUS_CODE    => 'FAILED',
                                     P_ERROR_MSG      => L_MSG);
               COMMIT;
         END;

      END LOOP;
      IF X_ERR_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
   END UPDATE_SCHEDULE;

   PROCEDURE UPDATE_SCHEDULE2(X_RETURN_STATUS OUT VARCHAR2,
                              X_RETURN_MSG    OUT VARCHAR2,
                              X_ERR_COUNT     OUT NUMBER,
                              P_ORG_ID        IN NUMBER,
                              P_USER          IN VARCHAR2 DEFAULT NULL) IS
      L_AVAIL_AMOUNT  NUMBER;
      L_REMAIN_AMOUNT NUMBER; --剩余可处理金额
      L_HANDLE_AMOUNT NUMBER; --本次处理金额
      L_MSG           VARCHAR2(500);
      L_EXCEPTION EXCEPTION;
      L_INVOICE_ID                NUMBER;
      L_BATCH_ID                  AP_PAYMENT_SCHEDULES_ALL.BATCH_ID%TYPE;
      L_EXTERNAL_BANK_ACCOUNT_ID  AP_PAYMENT_SCHEDULES_ALL.EXTERNAL_BANK_ACCOUNT_ID%TYPE;
      L_REMITTANCE_MESSAGE1       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE1%TYPE;
      L_REMITTANCE_MESSAGE2       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE2%TYPE;
      L_REMITTANCE_MESSAGE3       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE3%TYPE;
      L_REMIT_TO_SUPPLIER_NAME    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_NAME%TYPE;
      L_REMIT_TO_SUPPLIER_ID      AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_ID%TYPE;
      L_REMIT_TO_SUPPLIER_SITE    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE%TYPE;
      L_REMIT_TO_SUPPLIER_SITE_ID AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE_ID%TYPE;
      L_RELATIONSHIP_ID           AP_PAYMENT_SCHEDULES_ALL.RELATIONSHIP_ID%TYPE;
      L_PAYMENT_SCHD_REC          AP_PAYMENT_SCHEDULES_ALL%ROWTYPE;
      L_PAYMENT_NUM               NUMBER;
      L_DUMMY                     NUMBER;
      CURSOR CUR_INVOICE_DATA(P_ORG_ID         IN NUMBER,
                              P_VENDOR_ID      IN NUMBER,
                              P_VENDOR_SITE_ID IN NUMBER,
                              P_CURRENCY_CODE  IN VARCHAR2) IS
         SELECT APS.INVOICE_ID,
                APS.ORG_ID,
                APS.PAYMENT_NUM,
                APS.GROSS_AMOUNT,
                APS.AMOUNT_REMAINING,
                AIA.BATCH_ID,
                AIA.INVOICE_NUM,
                AIA.EXTERNAL_BANK_ACCOUNT_ID,
                AIA.REMITTANCE_MESSAGE1,
                AIA.REMITTANCE_MESSAGE2,
                AIA.REMITTANCE_MESSAGE3,
                AIA.REMIT_TO_SUPPLIER_NAME,
                AIA.REMIT_TO_SUPPLIER_ID,
                AIA.REMIT_TO_SUPPLIER_SITE,
                AIA.REMIT_TO_SUPPLIER_SITE_ID,
                AIA.RELATIONSHIP_ID
           FROM AP_INVOICES_ALL          AIA,
                AP_PAYMENT_SCHEDULES_ALL APS
          WHERE AIA.ORG_ID = P_ORG_ID
            AND AIA.INVOICE_CURRENCY_CODE = P_CURRENCY_CODE
            AND AIA.INVOICE_ID = APS.INVOICE_ID
            AND APS.AMOUNT_REMAINING > 0
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --add by sery 20170426 融信通的不进行拆分
            AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --add by sery 20161125 未推送资金系统
            AND NVL(APS.HOLD_FLAG, 'N') = 'Y' --add by sery 20161125 取已暂挂
            AND APS.PAYMENT_STATUS_FLAG <> 'Y'
            AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                    AIA.INVOICE_AMOUNT,
                                                    AIA.PAYMENT_STATUS_FLAG,
                                                    AIA.INVOICE_TYPE_LOOKUP_CODE) IN ('APPROVED') --已验证
            AND AIA.VENDOR_ID = P_VENDOR_ID
            AND AIA.VENDOR_SITE_ID = P_VENDOR_SITE_ID
          ORDER BY AIA.INVOICE_ID,
                   AIA.INVOICE_DATE,
                   APS.PAYMENT_NUM;
   BEGIN
      X_ERR_COUNT := 0;
      FOR UPD_DATA IN (SELECT CPS.VENDOR_ID,
                              CPS.INTERFACE_ID,
                              CPS.VENDOR_SITE_ID,
                              CPS.ORG_ID             SHORT_CODE,
                              CPS.DUE_DATE,
                              CPS.ATTRIBUTE3         REQUEST_NO,
                              CPS.ATTRIBUTE5         GATHER_ACCOUNT_NAME, --收款方
                              CPS.ATTRIBUTE6         GATHER_ACCOUNT, --银行账户
                              CPS.ATTRIBUTE7         GATHER_BANK, --银行名称ID
                              CPS.ATTRIBUTE8         GATHER_BRANK_NAME, --分行名称ID
                              CPS.ATTRIBUTE9         PROP_FLAG, --付款公私标识
                              cps.attribute11,--MOD BY IS_CHENMANQIONG 20190225 TB WT-229
                              CPS.PAYMENT_AMOUNT,
                              CPS.CURRENCY_CODE,
                              CPS.PAYMENT_PRIORITY,
                              CPS.PAYMENT_METHOD,
                              CPS.PLANNED_PAYMENT_ID,
                              HOU.ORGANIZATION_ID    ORG_ID,
                              CPS.UPDATE_FLAG
                         FROM CUX_PAYMENT_SCHEDULES CPS,
                              HR_OPERATING_UNITS    HOU
                        WHERE 1 = 1
                          AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
                          AND CPS.INT_STATUS IN ('UNPROCESS' /*, 'FAILED'*/) --未处理 modify by yangchangwei20161203失败的不处理
                          AND CPS.UPDATE_FLAG = 'Y' --更新付款计划
                          AND CPS.EXPENSE_DOC_NUM IS NULL
                          AND CPS.ORG_ID = HOU.SHORT_CODE
                          AND HOU.ORGANIZATION_ID = NVL(P_ORG_ID, HOU.ORGANIZATION_ID))
      LOOP
         BEGIN
            --检查供应商剩余可付金额是否满足推送过来的支付金额
            SELECT NVL(SUM(APS.AMOUNT_REMAINING), 0)
              INTO L_AVAIL_AMOUNT
              FROM AP_INVOICES_ALL          AIA,
                   AP_PAYMENT_SCHEDULES_ALL APS
             WHERE AIA.ORG_ID = UPD_DATA.ORG_ID
               AND AIA.INVOICE_ID = APS.INVOICE_ID
               AND APS.AMOUNT_REMAINING > 0
               AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --add by sery 20170426 融信通的不进行拆分
               AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --add by sery 20161125 未推送资金系统
               AND NVL(APS.HOLD_FLAG, 'N') = 'Y' --add by sery 20161125 取已暂挂
               AND APS.PAYMENT_STATUS_FLAG <> 'Y'
               AND AIA.INVOICE_CURRENCY_CODE = UPD_DATA.CURRENCY_CODE
               AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                       AIA.INVOICE_AMOUNT,
                                                       AIA.PAYMENT_STATUS_FLAG,
                                                       AIA.INVOICE_TYPE_LOOKUP_CODE) IN
                   ('APPROVED') --已验证
               AND AIA.VENDOR_ID = UPD_DATA.VENDOR_ID
               AND AIA.VENDOR_SITE_ID = UPD_DATA.VENDOR_SITE_ID;
            IF L_AVAIL_AMOUNT < UPD_DATA.PAYMENT_AMOUNT THEN
               L_MSG       := '供应商可支付余额不足!';
               X_ERR_COUNT := X_ERR_COUNT + 1;
               LOG('供应商可支付余额不足');
               RAISE L_EXCEPTION;
            END IF;

            --对付款计划进行拆分
            L_REMAIN_AMOUNT := UPD_DATA.PAYMENT_AMOUNT;
            FOR DATA IN CUR_INVOICE_DATA(P_ORG_ID         => UPD_DATA.ORG_ID,
                                         P_VENDOR_ID      => UPD_DATA.VENDOR_ID,
                                         P_VENDOR_SITE_ID => UPD_DATA.VENDOR_SITE_ID,
                                         P_CURRENCY_CODE  => UPD_DATA.CURRENCY_CODE)
            LOOP
               IF L_REMAIN_AMOUNT <= 0 THEN
                  --可支付金额为0时退出循环
                  EXIT;
               END IF;
               LOG('拆分发票:' || DATA.INVOICE_NUM || '的付款计划');
               L_HANDLE_AMOUNT := ROUND(LEAST(DATA.AMOUNT_REMAINING, L_REMAIN_AMOUNT), 2); /*LEAST(DATA.AMOUNT_REMAINING, L_REMAIN_AMOUNT);*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
               --如果余额大于当前行的可支付金额的处理
               IF L_REMAIN_AMOUNT >= DATA.AMOUNT_REMAINING THEN
                  IF DATA.GROSS_AMOUNT = DATA.AMOUNT_REMAINING THEN
                     --未支付的,将原有的付款计划删除,插入新的付款计划行;有部分支付的将已支付的更新后,再插入新的付款计划行
                     DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                  ELSE
                     UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                        SET APS.GROSS_AMOUNT        = ROUND(APS.GROSS_AMOUNT - L_HANDLE_AMOUNT, 2), /*APS.GROSS_AMOUNT - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.AMOUNT_REMAINING    = ROUND(APS.AMOUNT_REMAINING - L_HANDLE_AMOUNT,
                                                            2), /*APS.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.PAYMENT_STATUS_FLAG = 'Y'
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                  END IF;
                  --插入新的记录
                  SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                    INTO L_PAYMENT_NUM
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                  INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                     (INVOICE_ID,
                      PAYMENT_NUM,
                      DUE_DATE,
                      DISCOUNT_DATE,
                      SECOND_DISCOUNT_DATE,
                      THIRD_DISCOUNT_DATE,
                      LAST_UPDATE_DATE,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_LOGIN,
                      CREATION_DATE,
                      CREATED_BY,
                      PAYMENT_CROSS_RATE,
                      GROSS_AMOUNT,
                      INV_CURR_GROSS_AMOUNT,
                      DISCOUNT_AMOUNT_AVAILABLE,
                      SECOND_DISC_AMT_AVAILABLE,
                      THIRD_DISC_AMT_AVAILABLE,
                      AMOUNT_REMAINING,
                      DISCOUNT_AMOUNT_REMAINING,
                      PAYMENT_PRIORITY,
                      HOLD_FLAG,
                      PAYMENT_STATUS_FLAG,
                      BATCH_ID,
                      PAYMENT_METHOD_CODE,
                      EXTERNAL_BANK_ACCOUNT_ID,
                      ORG_ID,
                      REMITTANCE_MESSAGE1,
                      REMITTANCE_MESSAGE2,
                      REMITTANCE_MESSAGE3,
                      REMIT_TO_SUPPLIER_NAME,
                      REMIT_TO_SUPPLIER_ID,
                      REMIT_TO_SUPPLIER_SITE,
                      REMIT_TO_SUPPLIER_SITE_ID,
                      RELATIONSHIP_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4)
                  VALUES
                     (DATA.INVOICE_ID,
                      L_PAYMENT_NUM, --取当前发票计划的最大值
                      UPD_DATA.DUE_DATE,
                      NULL,
                      NULL,
                      NULL,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      FND_GLOBAL.LOGIN_ID,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      1,
                      L_HANDLE_AMOUNT,
                      L_HANDLE_AMOUNT,
                      NULL,
                      NULL,
                      NULL,
                      L_HANDLE_AMOUNT,
                      0,
                      NVL(UPD_DATA.PAYMENT_PRIORITY, 99),
                      'N',
                      'N',
                      DATA.BATCH_ID,
                      NVL(UPD_DATA.PAYMENT_METHOD, 'CHECK'),
                      DATA.EXTERNAL_BANK_ACCOUNT_ID,
                      DATA.ORG_ID,
                      DATA.REMITTANCE_MESSAGE1,
                      DATA.REMITTANCE_MESSAGE2,
                      DATA.REMITTANCE_MESSAGE3,
                      DATA.REMIT_TO_SUPPLIER_NAME,
                      DATA.REMIT_TO_SUPPLIER_ID,
                      DATA.REMIT_TO_SUPPLIER_SITE,
                      DATA.REMIT_TO_SUPPLIER_SITE_ID,
                      DATA.RELATIONSHIP_ID,
                      UPD_DATA.PLANNED_PAYMENT_ID,
                      UPD_DATA.REQUEST_NO,
                      UPD_DATA.INTERFACE_ID);
                  L_REMAIN_AMOUNT := L_REMAIN_AMOUNT - L_HANDLE_AMOUNT;
               ELSE
                  IF DATA.GROSS_AMOUNT = DATA.AMOUNT_REMAINING THEN
                     --未支付的,将原有的付款计划删除,插入新的付款计划行;有部分支付的将已支付的更新后,再插入新的付款计划行
                     DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                  ELSE
                     UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                        SET APS.GROSS_AMOUNT        = ROUND(APS.GROSS_AMOUNT - DATA.AMOUNT_REMAINING,
                                                            2), /*APS.GROSS_AMOUNT - DATA.AMOUNT_REMAINING,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.AMOUNT_REMAINING    = ROUND(APS.AMOUNT_REMAINING -
                                                            DATA.AMOUNT_REMAINING,
                                                            2), /*APS.AMOUNT_REMAINING - DATA.AMOUNT_REMAINING,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.PAYMENT_STATUS_FLAG = 'Y'
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                  END IF;
                  --插入新的记录
                  SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                    INTO L_PAYMENT_NUM
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                  INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                     (INVOICE_ID,
                      PAYMENT_NUM,
                      DUE_DATE,
                      DISCOUNT_DATE,
                      SECOND_DISCOUNT_DATE,
                      THIRD_DISCOUNT_DATE,
                      LAST_UPDATE_DATE,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_LOGIN,
                      CREATION_DATE,
                      CREATED_BY,
                      PAYMENT_CROSS_RATE,
                      GROSS_AMOUNT,
                      INV_CURR_GROSS_AMOUNT,
                      DISCOUNT_AMOUNT_AVAILABLE,
                      SECOND_DISC_AMT_AVAILABLE,
                      THIRD_DISC_AMT_AVAILABLE,
                      AMOUNT_REMAINING,
                      DISCOUNT_AMOUNT_REMAINING,
                      PAYMENT_PRIORITY,
                      HOLD_FLAG,
                      PAYMENT_STATUS_FLAG,
                      BATCH_ID,
                      PAYMENT_METHOD_CODE,
                      EXTERNAL_BANK_ACCOUNT_ID,
                      ORG_ID,
                      REMITTANCE_MESSAGE1,
                      REMITTANCE_MESSAGE2,
                      REMITTANCE_MESSAGE3,
                      REMIT_TO_SUPPLIER_NAME,
                      REMIT_TO_SUPPLIER_ID,
                      REMIT_TO_SUPPLIER_SITE,
                      REMIT_TO_SUPPLIER_SITE_ID,
                      RELATIONSHIP_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4)
                  VALUES
                     (DATA.INVOICE_ID,
                      L_PAYMENT_NUM, --取当前发票计划的最大值
                      UPD_DATA.DUE_DATE,
                      NULL,
                      NULL,
                      NULL,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      FND_GLOBAL.LOGIN_ID,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      1,
                      L_HANDLE_AMOUNT,
                      L_HANDLE_AMOUNT,
                      NULL,
                      NULL,
                      NULL,
                      L_HANDLE_AMOUNT,
                      0,
                      NVL(UPD_DATA.PAYMENT_PRIORITY, 99),
                      'N',
                      'N',
                      DATA.BATCH_ID,
                      NVL(UPD_DATA.PAYMENT_METHOD, 'CHECK'),
                      DATA.EXTERNAL_BANK_ACCOUNT_ID,
                      DATA.ORG_ID,
                      DATA.REMITTANCE_MESSAGE1,
                      DATA.REMITTANCE_MESSAGE2,
                      DATA.REMITTANCE_MESSAGE3,
                      DATA.REMIT_TO_SUPPLIER_NAME,
                      DATA.REMIT_TO_SUPPLIER_ID,
                      DATA.REMIT_TO_SUPPLIER_SITE,
                      DATA.REMIT_TO_SUPPLIER_SITE_ID,
                      DATA.RELATIONSHIP_ID,
                      UPD_DATA.PLANNED_PAYMENT_ID,
                      UPD_DATA.REQUEST_NO,
                      UPD_DATA.INTERFACE_ID);
                  --将余额进行插入
                  INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                     (INVOICE_ID,
                      PAYMENT_NUM,
                      DUE_DATE,
                      DISCOUNT_DATE,
                      SECOND_DISCOUNT_DATE,
                      THIRD_DISCOUNT_DATE,
                      LAST_UPDATE_DATE,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_LOGIN,
                      CREATION_DATE,
                      CREATED_BY,
                      PAYMENT_CROSS_RATE,
                      GROSS_AMOUNT,
                      INV_CURR_GROSS_AMOUNT,
                      DISCOUNT_AMOUNT_AVAILABLE,
                      SECOND_DISC_AMT_AVAILABLE,
                      THIRD_DISC_AMT_AVAILABLE,
                      AMOUNT_REMAINING,
                      DISCOUNT_AMOUNT_REMAINING,
                      PAYMENT_PRIORITY,
                      HOLD_FLAG,
                      PAYMENT_STATUS_FLAG,
                      BATCH_ID,
                      PAYMENT_METHOD_CODE,
                      EXTERNAL_BANK_ACCOUNT_ID,
                      ORG_ID,
                      REMITTANCE_MESSAGE1,
                      REMITTANCE_MESSAGE2,
                      REMITTANCE_MESSAGE3,
                      REMIT_TO_SUPPLIER_NAME,
                      REMIT_TO_SUPPLIER_ID,
                      REMIT_TO_SUPPLIER_SITE,
                      REMIT_TO_SUPPLIER_SITE_ID,
                      RELATIONSHIP_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4)
                  VALUES
                     (DATA.INVOICE_ID,
                      L_PAYMENT_NUM + 1,
                      UPD_DATA.DUE_DATE,
                      NULL,
                      NULL,
                      NULL,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      FND_GLOBAL.LOGIN_ID,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      1,
                      ROUND(DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT, 2), /*DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                      ROUND(DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT, 2), /*DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                      NULL,
                      NULL,
                      NULL,
                      ROUND(DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT, 2), /*DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                      0,
                      NVL(UPD_DATA.PAYMENT_PRIORITY, 99),
                      'Y', --暂挂
                      'N',
                      DATA.BATCH_ID,
                      NVL(UPD_DATA.PAYMENT_METHOD, 'CHECK'),
                      DATA.EXTERNAL_BANK_ACCOUNT_ID,
                      DATA.ORG_ID,
                      DATA.REMITTANCE_MESSAGE1,
                      DATA.REMITTANCE_MESSAGE2,
                      DATA.REMITTANCE_MESSAGE3,
                      DATA.REMIT_TO_SUPPLIER_NAME,
                      DATA.REMIT_TO_SUPPLIER_ID,
                      DATA.REMIT_TO_SUPPLIER_SITE,
                      DATA.REMIT_TO_SUPPLIER_SITE_ID,
                      DATA.RELATIONSHIP_ID,
                      UPD_DATA.PLANNED_PAYMENT_ID,
                      UPD_DATA.REQUEST_NO,
                      UPD_DATA.INTERFACE_ID);

                  L_REMAIN_AMOUNT := L_REMAIN_AMOUNT - L_HANDLE_AMOUNT;
               END IF;
               --add by sery 20170103 begin
            --更新收款银行信息
            /*  UPDATE ap_invoices_all aia
                           SET aia.attribute1=UPD_DATA.GATHER_ACCOUNT_NAME,
                               aia.ATTRIBUTE2=UPD_DATA.GATHER_BANK,
                               aia.attribute3=UPD_DATA.GATHER_BRANK_NAME,
                               aia.attribute4=UPD_DATA.GATHER_ACCOUNT,
                               aia.attribute12=UPD_DATA.PROP_FLAG
                        WHERE  aia.invoice_id=DATA.Invoice_Id;*/
            --AND   aia.attribute1 IS  NULL;
            --add by sery 20170103 end

            --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 START
            IF UPD_DATA.REQUEST_NO LIKE 'X%' THEN
              UPDATE AP_INVOICES_ALL T
                 SET t.attribute1 = UPD_DATA.attribute11,
                     T.ATTRIBUTE2 = UPD_DATA.GATHER_BANK,
                     T.ATTRIBUTE3 = UPD_DATA.GATHER_BRANK_NAME,
                     T.ATTRIBUTE4 = UPD_DATA.GATHER_ACCOUNT
               WHERE T.INVOICE_ID = DATA.INVOICE_ID;
             END IF;
            --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 END
            END LOOP;
            UPDATE CUX_PAYMENT_SCHEDULES CPS
               SET CPS.INT_STATUS = 'SUCCESS'
             WHERE 1 = 1
               AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID;
            COMMIT;
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK;
               UPDATE CUX_PAYMENT_SCHEDULES CPS
                  SET CPS.INT_STATUS = 'FAILED',
                      CPS.INT_MES    = L_MSG
                WHERE 1 = 1
                  AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID;
               COMMIT;
         END;
      END LOOP;
   END UPDATE_SCHEDULE2;

   PROCEDURE MAIN(ERRBUF        OUT VARCHAR2,
                  RETCODE       OUT VARCHAR2,
                  P_ORG_ID      IN NUMBER,
                  P_INVOICE_NUM IN VARCHAR2,
                  P_USER        IN VARCHAR2) IS
      V_RETURN_STATUS VARCHAR2(100);
      V_RETURN_MSG    VARCHAR2(4000);
      V_ERR_COUNT     NUMBER;

   BEGIN
      RETCODE := 0;
      LOG('--------------插入付款计划开始-------------');

      BEGIN
         CREATE_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                         X_RETURN_MSG    => V_RETURN_MSG,
                         X_ERR_COUNT     => V_ERR_COUNT,
                         P_ORG_ID        => P_ORG_ID,
                         P_INVOICE_NUM   => P_INVOICE_NUM,
                         P_USER          => P_USER);
         IF V_RETURN_STATUS = 'E' THEN
            RETCODE := 1;
            LOG(V_RETURN_MSG);
            ERRBUF := V_RETURN_MSG;
         ELSIF V_ERR_COUNT > 0 THEN
            RETCODE := 1;
         END IF;
      EXCEPTION
         WHEN OTHERS THEN
            RETCODE := 1;
            ERRBUF  := SQLERRM;
      END;

      LOG('--------------插入付款计划结束-------------');

      LOG('--------------更新付款计划开始-------------');

      BEGIN
         UPDATE_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                         X_RETURN_MSG    => V_RETURN_MSG,
                         X_ERR_COUNT     => V_ERR_COUNT,
                         P_ORG_ID        => P_ORG_ID,
                         P_INVOICE_NUM   => P_INVOICE_NUM,
                         P_USER          => P_USER);
         IF V_RETURN_STATUS = 'E' THEN
            RETCODE := 1;
            LOG(V_RETURN_MSG);
            ERRBUF := V_RETURN_MSG;
         ELSIF V_ERR_COUNT > 0 THEN
            RETCODE := 1;
         END IF;
      EXCEPTION
         WHEN OTHERS THEN
            RETCODE := 1;
            ERRBUF  := SQLERRM;
      END;

      LOG('--------------更新付款计划结束-------------');
      LOG('--------------更新付款计划开始(无单据号)-------------');

      BEGIN
         UPDATE_SCHEDULE2(X_RETURN_STATUS => V_RETURN_STATUS,
                          X_RETURN_MSG    => V_RETURN_MSG,
                          X_ERR_COUNT     => V_ERR_COUNT,
                          P_ORG_ID        => P_ORG_ID,
                          P_USER          => P_USER);
         IF V_RETURN_STATUS = 'E' THEN
            RETCODE := 1;
            LOG(V_RETURN_MSG);
            ERRBUF := V_RETURN_MSG;
         ELSIF V_ERR_COUNT > 0 THEN
            RETCODE := 1;
         END IF;
      EXCEPTION
         WHEN OTHERS THEN
            RETCODE := 1;
            ERRBUF  := SQLERRM;
      END;

      LOG('--------------更新付款计划结束(无单据号)-------------');

   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := 2;
         ERRBUF  := SQLERRM;
   END;
   /*===============================================================
     Program Name:   CREATE_EMPLOYEE_SUPPLIER
     Author      :   echizen_hua
     Created     :   2016-10-13
     Purpose     :   按员工编码获取或创建员工供应商、地点及对私银行账号
     Parameters  :
                  out    X_RETURN_STATUS    -- 返回状态（S成功/E失败）
                  out    X_RETURN_MSG       -- 返回消息（失败时保证非空）
                  out    X_ERR_COUNT        -- 错误计数
                  out    X_VENDOR_ID        -- 供应商 ID
                  out    X_VENDOR_SITE_ID   -- 供应商地点 ID
                  in     P_ORG_ID           -- 业务实体 ID
                  in     P_EMPLOYER_NO      -- 费控传入员工编码（匹配 PER_ALL_PEOPLE_F.ATTRIBUTE2）
                  in     P_EMPLOYER_NAME    -- 员工姓名
                  in     P_VENDOR_SITE_CODE -- 供应商地点编码
                  in     P_BANK_ID          -- 银行 PARTY_ID
                  in     P_BRANCH_ID        -- 分行 PARTY_ID
                  in     P_BANK_ACCOUNT     -- 银行账号
     Return      :   无
     Description :   按员工编码匹配 EHR 同步人员并获取/补齐员工供应商、地点与银行账号。
                     V1.1 补齐各失败及异常分支的 X_RETURN_MSG 与日志记录，消除回写
                     CUX_REIMB_INVOICE_H.INT_CODE=1000 时 INT_MES 为空的盲区。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2016-10-13   sery              Creation
     V1.1      2026-12-31   echizen_hua       补齐查无员工/科目组合/API/异常分支的 X_RETURN_MSG 及日志，并放宽 L_EMPLOYEE_NO 长度防误传超长编码抛 ORA-06502
   ===============================================================*/
   PROCEDURE CREATE_EMPLOYEE_SUPPLIER(X_RETURN_STATUS    OUT VARCHAR2,
                                      X_RETURN_MSG       OUT VARCHAR2,
                                      X_ERR_COUNT        OUT NUMBER,
                                      X_VENDOR_ID        OUT NUMBER,
                                      X_VENDOR_SITE_ID   OUT NUMBER,
                                      P_ORG_ID           IN NUMBER,
                                      P_EMPLOYER_NO      IN VARCHAR2,
                                      P_EMPLOYER_NAME    IN VARCHAR2,
                                      P_VENDOR_SITE_CODE IN VARCHAR2,
                                      P_BANK_ID          IN NUMBER,
                                      P_BRANCH_ID        IN NUMBER,
                                      P_BANK_ACCOUNT     IN VARCHAR2) IS
      L_DUMMY       NUMBER;
      L_EMPLOYEE_NO VARCHAR2(240);
      L_VENDOR_NO   VARCHAR2(20);
      L_ORG_ID      NUMBER;
      L_EMPLOYEE_ID NUMBER;
      L_FULL_NAME   VARCHAR2(50);
      L_API_VERSION CONSTANT NUMBER := 1.0;
      L_VENDOR_REC           AP_VENDOR_PUB_PKG.R_VENDOR_REC_TYPE;
      L_VENDOR_SITE_REC      AP_VENDOR_PUB_PKG.R_VENDOR_SITE_REC_TYPE;
      L_VENDOR_SITE_CODE     VARCHAR2(20);
      L_PARTY_SITE_NAME      VARCHAR2(20);
      L_EXT_BANK_REC         IBY_EXT_BANKACCT_PUB.EXTBANK_REC_TYPE;
      L_EXT_BANK_BRANCH_REC  IBY_EXT_BANKACCT_PUB.EXTBANKBRANCH_REC_TYPE;
      L_EXT_BANK_ACCT_REC    IBY_EXT_BANKACCT_PUB.EXTBANKACCT_REC_TYPE;
      L_ACCTS_PAY_CCID       NUMBER; --负债科目
      L_PREPAY_PAY_CCID      NUMBER; --预付款科目
      L_CHART_OF_ACCOUNTS_ID NUMBER;
      L_COMPANY_CODE         VARCHAR2(10);
      X_ACCT_ID              NUMBER;
      X_PARTY_ID             HZ_PARTIES.PARTY_ID%TYPE;
      X_MSG_COUNT            NUMBER;
      X_MSG_DATA             VARCHAR2(2000);
      X_MSG_DUMMY            VARCHAR2(4000);
      X_OUTPUT               VARCHAR2(4000);
      X_PARTY_SITE_ID        NUMBER;
      X_LOCATION_ID          NUMBER;
      X_RESPONSE             IBY_FNDCPT_COMMON_PUB.RESULT_REC_TYPE;
      X_BANK_ID              NUMBER;
      X_BRANCH_ID            NUMBER;
      X_START_DATE           DATE;
      X_END_DATE             DATE;
   BEGIN
      -- 1. 初始化返回参数并设置当前 OU 策略上下文。
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
      X_ERR_COUNT     := 0;
      L_ORG_ID        := P_ORG_ID;
      L_EMPLOYEE_NO   := P_EMPLOYER_NO;
      LOG('----开始进行创建员工供应商----');
      MO_GLOBAL.SET_POLICY_CONTEXT('S', L_ORG_ID);
      IF L_EMPLOYEE_NO IS NOT NULL THEN
         -- 1.1 按费控员工编码匹配当前有效的 EHR 员工主数据，失败时明确回填 X_RETURN_MSG。
         LOG('获取EMS员工编码为:' || L_EMPLOYEE_NO);
         BEGIN
            SELECT PPF.PERSON_ID,
                   PPF.FULL_NAME
              INTO L_EMPLOYEE_ID,
                   L_FULL_NAME
              FROM PER_ALL_PEOPLE_F PPF
             WHERE PPF.ATTRIBUTE2 = L_EMPLOYEE_NO
               AND SYSDATE BETWEEN NVL(PPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                   NVL(PPF.EFFECTIVE_END_DATE, SYSDATE + 1);
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               X_RETURN_MSG := SUBSTRB('未在EBS找到员工编码为[' || L_EMPLOYEE_NO ||
                                       ']的有效员工，请检查费控传入员工编号或EHR推送',
                                       1,
                                       2000);
               LOG(X_RETURN_MSG);
               CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                               X_RETURN_MSG || '，ORG_ID=' || L_ORG_ID);
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE FND_API.G_EXC_ERROR;
            WHEN TOO_MANY_ROWS THEN
               X_RETURN_MSG := SUBSTRB('员工编码[' || L_EMPLOYEE_NO ||
                                       ']匹配到多条有效EBS员工记录，请检查HR主数据',
                                       1,
                                       2000);
               LOG(X_RETURN_MSG);
               CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                               X_RETURN_MSG || '，ORG_ID=' || L_ORG_ID);
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE FND_API.G_EXC_ERROR;
            WHEN OTHERS THEN
               X_RETURN_MSG := SUBSTRB('查询员工编码[' || L_EMPLOYEE_NO || ']异常：' ||
                                       SQLCODE || ':' || SQLERRM,
                                       1,
                                       2000);
               LOG(X_RETURN_MSG);
               CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                               X_RETURN_MSG || '，ORG_ID=' || L_ORG_ID);
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE FND_API.G_EXC_ERROR;
         END;
         BEGIN
            SELECT ASS.VENDOR_ID,
                   ASSA.VENDOR_SITE_ID
              INTO X_VENDOR_ID,
                   X_VENDOR_SITE_ID
              FROM AP_SUPPLIERS          ASS,
                   PER_ALL_PEOPLE_F      PPF,
                   AP_SUPPLIER_SITES_ALL ASSA
             WHERE 1 = 1
                  --AND ASS.VENDOR_NAME = PPF.FULL_NAME
               AND PPF.PERSON_ID = ASS.EMPLOYEE_ID
               AND PPF.PERSON_ID = L_EMPLOYEE_ID
               AND ASS.VENDOR_ID = ASSA.VENDOR_ID
               AND ASSA.ORG_ID = L_ORG_ID
               AND SYSDATE BETWEEN NVL(ASS.START_DATE_ACTIVE, SYSDATE - 1) AND
                   NVL(ASS.END_DATE_ACTIVE, SYSDATE + 1)
               AND SYSDATE BETWEEN NVL(ASSA.INACTIVE_DATE, SYSDATE - 1) AND
                   NVL(ASSA.INACTIVE_DATE, SYSDATE + 1) --ADDED BY ECHIZEN 20161228 增加对地点失效的控制
               AND ROWNUM = 1;
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               X_VENDOR_ID      := NULL;
               X_VENDOR_SITE_ID := NULL;
         END;
         IF X_VENDOR_ID IS NULL AND X_VENDOR_SITE_ID IS NULL THEN
            LOG('---检查员工供应商是否存在--');
            BEGIN
               SELECT ASS.VENDOR_ID
                 INTO X_VENDOR_ID
                 FROM AP_SUPPLIERS     ASS,
                      PER_ALL_PEOPLE_F PPF
                WHERE 1 = 1
                     --AND ASS.VENDOR_NAME = PPF.FULL_NAME
                  AND PPF.PERSON_ID = ASS.EMPLOYEE_ID
                  AND PPF.PERSON_ID = L_EMPLOYEE_ID
                  AND SYSDATE BETWEEN NVL(ASS.START_DATE_ACTIVE, SYSDATE - 1) AND
                      NVL(ASS.END_DATE_ACTIVE, SYSDATE + 1)
                  AND ROWNUM = 1;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  X_VENDOR_ID := NULL;
            END;
            IF X_VENDOR_ID IS NULL THEN
               LOG('----开始创建供应商资料----');
               --创建员工供应商
               L_VENDOR_REC.VENDOR_INTERFACE_ID     := AP_SUPPLIERS_INT_S.NEXTVAL;
               L_VENDOR_REC.VENDOR_NAME             := L_FULL_NAME;
               L_VENDOR_REC.VENDOR_TYPE_LOOKUP_CODE := 'EMPLOYEE';
               L_VENDOR_REC.EMPLOYEE_ID             := L_EMPLOYEE_ID;
               AP_VENDOR_PUB_PKG.CREATE_VENDOR(L_API_VERSION,
                                               FND_API.G_TRUE,
                                               FND_API.G_FALSE,
                                               FND_API.G_VALID_LEVEL_FULL,
                                               X_RETURN_STATUS,
                                               X_MSG_COUNT,
                                               X_MSG_DATA,
                                               L_VENDOR_REC,
                                               X_VENDOR_ID,
                                               X_PARTY_ID);
               IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                  -- 1.2 创建员工供应商头失败时确保返回非空错误消息。
                  IF X_MSG_COUNT > 0 THEN
                     FOR J IN 1 .. X_MSG_COUNT
                     LOOP
                        FND_MSG_PUB.GET(J, FND_API.G_FALSE, X_MSG_DATA, X_MSG_DUMMY);
                        X_OUTPUT := SUBSTRB(X_OUTPUT || ('Msg' || TO_CHAR(J) || ': ' || X_MSG_DATA),
                                            1,
                                            2000);
                     END LOOP;
                     X_RETURN_MSG := X_OUTPUT;
                  ELSE
                     X_RETURN_MSG := SUBSTRB('创建员工供应商失败，员工编码=' || L_EMPLOYEE_NO ||
                                             '，返回状态=' || X_RETURN_STATUS || '，消息=' ||
                                             NVL(X_MSG_DATA, '无API详细消息'),
                                             1,
                                             2000);
                  END IF;
                  LOG(X_RETURN_MSG);
                  CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                                  X_RETURN_MSG);
                  RAISE FND_API.G_EXC_ERROR;
               END IF;
               LOG('----供应商创建成功');
            END IF;
            LOG('----开始创建地址层资料');
            --创建供应商成功后创建供应商地址
            --l_vendor_site_code := 'OFFICE';
            --add by sery 20161201 begin
            SELECT SOB.CHART_OF_ACCOUNTS_ID,
                   HOU.SHORT_CODE
              INTO L_CHART_OF_ACCOUNTS_ID,
                   L_COMPANY_CODE
              FROM GL_SETS_OF_BOOKS   SOB,
                   HR_OPERATING_UNITS HOU
             WHERE SOB.SET_OF_BOOKS_ID = HOU.SET_OF_BOOKS_ID
               AND HOU.ORGANIZATION_ID = L_ORG_ID;

            --判断帐户是否存在,帐户不存在，则系统自动生成
            --验证科目组合，如果不存在，则建立
            IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                             APPL_SHORT_NAME  => 'SQLGL',
                                             KEY_FLEX_CODE    => 'GL#',
                                             STRUCTURE_NUMBER => L_CHART_OF_ACCOUNTS_ID,
                                             CONCAT_SEGMENTS  => L_COMPANY_CODE || '.' || '0' || '.' ||
                                                                 '224103' || '.' || --其他应付款
                                                                 '0' || '.' || '0' || '.' || '0' || '.' || '0') THEN
               --获取validate_segs处理过的科目组合的ID
               L_ACCTS_PAY_CCID := FND_FLEX_KEYVAL.COMBINATION_ID();
            ELSE
               -- 1.3 负债科目组合校验/生成失败时写入 X_RETURN_MSG 与跟踪日志。
               X_ERR_COUNT  := X_ERR_COUNT + 1;
               X_RETURN_MSG := SUBSTRB('生成负债帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE(),
                                       1,
                                       2000);
               LOG(X_RETURN_MSG);
               CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                               X_RETURN_MSG);
               RAISE FND_API.G_EXC_ERROR;
            END IF;

            --验证科目组合，如果不存在，则建立
            IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                             APPL_SHORT_NAME  => 'SQLGL',
                                             KEY_FLEX_CODE    => 'GL#',
                                             STRUCTURE_NUMBER => L_CHART_OF_ACCOUNTS_ID,
                                             CONCAT_SEGMENTS  => L_COMPANY_CODE || '.' || '0' || '.' ||
                                                                 '123102' || '.' || --其他应收款
                                                                 '0' || '.' || '0' || '.' || '0' || '.' || '0') THEN
               --获取validate_segs处理过的科目组合的ID
               L_PREPAY_PAY_CCID := FND_FLEX_KEYVAL.COMBINATION_ID();
            ELSE
               -- 1.4 预付款科目组合校验/生成失败时写入 X_RETURN_MSG 与跟踪日志。
               X_ERR_COUNT  := X_ERR_COUNT + 1;
               X_RETURN_MSG := SUBSTRB('生成预付款帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE(),
                                       1,
                                       2000);
               LOG(X_RETURN_MSG);
               CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                               X_RETURN_MSG);
               RAISE FND_API.G_EXC_ERROR;
            END IF;
            --add by sery 20161201 end
            L_VENDOR_SITE_CODE := NVL(P_VENDOR_SITE_CODE, 'OFFICE');
            --地址编码
            L_VENDOR_SITE_REC.VENDOR_SITE_CODE := L_VENDOR_SITE_CODE;
            --地址名称
            IF L_VENDOR_SITE_CODE = 'OFFICE' THEN
               L_PARTY_SITE_NAME := '办公室';
            ELSIF L_VENDOR_SITE_CODE = 'HOME' THEN
               L_PARTY_SITE_NAME := '家庭';
            ELSIF L_VENDOR_SITE_CODE = 'PROVISIONAL' THEN
               L_PARTY_SITE_NAME := '临时';
            ELSE
               L_PARTY_SITE_NAME := '其他';
            END IF;
            L_VENDOR_SITE_REC.PARTY_SITE_NAME               := L_PARTY_SITE_NAME;
            L_VENDOR_SITE_REC.ACCTS_PAY_CODE_COMBINATION_ID := L_ACCTS_PAY_CCID;
            L_VENDOR_SITE_REC.PREPAY_CODE_COMBINATION_ID    := L_PREPAY_PAY_CCID;
            --国家编码
            L_VENDOR_SITE_REC.COUNTRY := 'CN';
            --供应商id
            L_VENDOR_SITE_REC.VENDOR_ID := X_VENDOR_ID;
            --业务实体
            L_VENDOR_SITE_REC.ORG_ID := L_ORG_ID;
            --详细地址
            --l_vendor_site_rec.address_line1 := l_addr;
            --付款标识
            L_VENDOR_SITE_REC.PAY_SITE_FLAG := 'Y';
            --采购标识
            L_VENDOR_SITE_REC.PURCHASING_SITE_FLAG := 'Y';
            --付款冻结标识
            L_VENDOR_SITE_REC.HOLD_ALL_PAYMENTS_FLAG := 'N';
            AP_VENDOR_PUB_PKG.CREATE_VENDOR_SITE(L_API_VERSION,
                                                 FND_API.G_FALSE,
                                                 FND_API.G_FALSE,
                                                 FND_API.G_VALID_LEVEL_FULL,
                                                 X_RETURN_STATUS,
                                                 X_MSG_COUNT,
                                                 X_MSG_DATA,
                                                 L_VENDOR_SITE_REC,
                                                 X_VENDOR_SITE_ID,
                                                 X_PARTY_SITE_ID,
                                                 X_LOCATION_ID);

            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               -- 1.5 创建员工供应商地点失败时确保返回非空错误消息。
               IF X_MSG_COUNT > 0 THEN
                  FOR J IN 1 .. X_MSG_COUNT
                  LOOP
                     FND_MSG_PUB.GET(J, FND_API.G_FALSE, X_MSG_DATA, X_MSG_DUMMY);
                     X_OUTPUT := SUBSTRB(X_OUTPUT || ('Msg' || TO_CHAR(J) || ': ' || X_MSG_DATA),
                                         1,
                                         2000);
                  END LOOP;
                  X_RETURN_MSG := X_OUTPUT;
               ELSE
                  X_RETURN_MSG := SUBSTRB('创建员工供应商地点失败，员工编码=' || L_EMPLOYEE_NO ||
                                          '，ORG_ID=' || L_ORG_ID || '，返回状态=' || X_RETURN_STATUS ||
                                          '，消息=' || NVL(X_MSG_DATA, '无API详细消息'),
                                          1,
                                          2000);
               END IF;
               LOG(X_RETURN_MSG);
               CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                               X_RETURN_MSG);
               RAISE FND_API.G_EXC_ERROR;
            END IF;
            /* log('创建银行开始');
              log('检查银行是否存在!');
              iby_ext_bankacct_pub.check_bank_exist(p_api_version => l_api_version,
                                                    p_init_msg_list => fnd_api.G_FALSE,
                                                    p_country_code => l_vendor_site_rec.country,
                                                    p_bank_name =>p_bank_name,
                                                    p_bank_number =>p_bank_number,
                                                    x_return_status =>x_return_status,
                                                    x_msg_count =>x_msg_count,
                                                    x_msg_data =>x_msg_data,
                                                    x_bank_id =>x_bank_id,
                                                    x_end_date =>x_end_date,
                                                    x_response =>x_response);
            if x_bank_id is null then
              log('开始创建银行!');
              l_ext_bank_rec.bank_name:=l_bank_name;
              l_ext_bank_rec.bank_number:=l_bank_number;
              l_ext_bank_rec.country_code:=l_vendor_site_rec.country;
              iby_ext_bankacct_pub.create_ext_bank(p_api_version   => l_api_version,
                                                   p_init_msg_list => fnd_api.G_FALSE,
                                                   p_ext_bank_rec  => l_ext_bank_rec,
                                                   x_bank_id       => x_bank_id,
                                                   x_return_status => x_return_status,
                                                   x_msg_count     => x_msg_count,
                                                   x_msg_data      => x_msg_data,
                                                   x_response      => x_response);
                IF x_return_status <> fnd_api.g_ret_sts_success THEN
                IF x_msg_count > 0 THEN
                  FOR j IN 1 .. x_msg_count LOOP
                    fnd_msg_pub.get(j, fnd_api.g_false, x_msg_data, x_msg_dummy);
                    x_output := substrb(x_output ||
                                        ('Msg' || to_char(j) || ': ' || x_msg_data),
                                        1,
                                        2000);
                  END LOOP;
                  x_return_msg:=x_output;
                  log(x_return_msg);
                END IF;
                raise fnd_api.G_EXC_ERROR;
              END IF;
            else
                  log('存在银行资料!');
            end if;
             log('----创建银行分行开始');
             log('检查银行分行是否存在!');
             iby_ext_bankacct_pub.check_ext_bank_branch_exist(p_api_version => l_api_version,
                                                              p_init_msg_list => fnd_api.G_FALSE,
                                                              p_bank_id=>x_bank_id,
                                                              p_branch_name =>,
                                                              p_branch_number =>,
                                                              x_return_status =>x_return_status,
                                                              x_msg_count =>x_msg_count,
                                                              x_msg_data =>x_msg_data,
                                                              x_branch_id =>x_branch_id,
                                                              x_end_date =>x_end_date,
                                                              x_response =>x_response);
              if x_branch_id is null then
              log('开始创建分行银行!');
              l_ext_bank_branch_rec.bank_party_id:=x_bank_id;
              l_ext_bank_branch_rec.branch_name:=p_branch_name;
              l_ext_bank_branch_rec.branch_number:=p_branch_number;
              iby_ext_bankacct_pub.create_ext_bank_branch(p_api_version   => l_api_version,
                                                   p_init_msg_list => fnd_api.G_FALSE,
                                                   p_ext_bank_branch_rec =>l_ext_bank_branch_rec,
                                                   x_branch_id =>x_branch_id
                                                   x_return_status => x_return_status,
                                                   x_msg_count     => x_msg_count,
                                                   x_msg_data      => x_msg_data,
                                                   x_response      => x_response);
                IF x_return_status <> fnd_api.g_ret_sts_success THEN
                IF x_msg_count > 0 THEN
                  FOR j IN 1 .. x_msg_count LOOP
                    fnd_msg_pub.get(j, fnd_api.g_false, x_msg_data, x_msg_dummy);
                    x_output := substrb(x_output ||
                                        ('Msg' || to_char(j) || ': ' || x_msg_data),
                                        1,
                                        2000);
                  END LOOP;
                  x_return_msg:=x_output;
                  log(x_return_msg);
                END IF;
                raise fnd_api.G_EXC_ERROR;
              END IF;
            else
                  log('存在银行分行资料资料!');
            end if;*/
            LOG('----地址层资料创建成功');
         ELSE
            LOG('----已经找到对应的员工供应商，继续检查银行账号----');
         END IF;

         -- 2. 已有员工供应商地点也需要补齐银行账号，避免只创建基础供应商后跳过银行。
         IF P_BANK_ACCOUNT IS NOT NULL THEN
            IF P_BANK_ID IS NULL OR P_BRANCH_ID IS NULL THEN
               X_ERR_COUNT     := X_ERR_COUNT + 1;
               X_RETURN_MSG    := '员工供应商银行信息不完整，银行账号=' || P_BANK_ACCOUNT ||
                                  '，BANK_ID=' || P_BANK_ID || '，BRANCH_ID=' || P_BRANCH_ID;
               LOG(X_RETURN_MSG);
               RAISE FND_API.G_EXC_ERROR;
            END IF;

            IF X_PARTY_ID IS NULL THEN
               SELECT ASS.PARTY_ID
                 INTO X_PARTY_ID
                 FROM AP_SUPPLIERS ASS
                WHERE ASS.VENDOR_ID = X_VENDOR_ID;
            END IF;

            LOG('创建银行账号');
            X_ACCT_ID := NULL;
            X_OUTPUT  := NULL;
            L_EXT_BANK_ACCT_REC.BANK_ID           := P_BANK_ID;
            L_EXT_BANK_ACCT_REC.BRANCH_ID         := P_BRANCH_ID;
            L_EXT_BANK_ACCT_REC.COUNTRY_CODE      := 'CN';
            L_EXT_BANK_ACCT_REC.BANK_ACCOUNT_NUM  := P_BANK_ACCOUNT;
            L_EXT_BANK_ACCT_REC.BANK_ACCOUNT_NAME := P_EMPLOYER_NAME;
            L_EXT_BANK_ACCT_REC.CURRENCY          := 'CNY';
            L_EXT_BANK_ACCT_REC.ATTRIBUTE1        := '0'; --公私标识,0为对私
            --l_ext_bank_acct_rec.acct_type           := r1.account_type;
            L_EXT_BANK_ACCT_REC.ACCT_OWNER_PARTY_ID := X_PARTY_ID;
            --l_ext_bank_acct_rec.alternate_acct_name := r1.bank_account_name_alt;
            IBY_EXT_BANKACCT_PUB.CHECK_EXT_ACCT_EXIST(P_API_VERSION       => L_API_VERSION,
                                                      P_INIT_MSG_LIST     => FND_API.G_FALSE,
                                                      P_EXT_BANK_ACCT_REC => L_EXT_BANK_ACCT_REC,
                                                      X_ACCT_ID           => X_ACCT_ID,
                                                      X_START_DATE        => X_START_DATE,
                                                      X_END_DATE          => X_END_DATE,
                                                      X_RETURN_STATUS     => X_RETURN_STATUS,
                                                      X_MSG_COUNT         => X_MSG_COUNT,
                                                      X_MSG_DATA          => X_MSG_DATA,
                                                      X_RESPONSE          => X_RESPONSE);
            IF X_ACCT_ID IS NULL THEN
               IBY_EXT_BANKACCT_PUB.CREATE_EXT_BANK_ACCT(P_API_VERSION       => L_API_VERSION,
                                                         P_INIT_MSG_LIST     => FND_API.G_FALSE,
                                                         P_EXT_BANK_ACCT_REC => L_EXT_BANK_ACCT_REC,
                                                         P_ASSOCIATION_LEVEL => 'S', --S:供应商层；SS：供应商地点层；A:Address; AO:Address Operating Unit
                                                         P_SUPPLIER_SITE_ID  => NULL,
                                                         P_PARTY_SITE_ID     => NULL,
                                                         P_ORG_ID            => NULL,
                                                         P_ORG_TYPE          => NULL,
                                                         X_ACCT_ID           => X_ACCT_ID,
                                                         X_RETURN_STATUS     => X_RETURN_STATUS,
                                                         X_MSG_COUNT         => X_MSG_COUNT,
                                                         X_MSG_DATA          => X_MSG_DATA,
                                                         X_RESPONSE          => X_RESPONSE);
               IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                  -- 2.1 创建员工外部银行账号失败时确保返回非空错误消息。
                  IF X_MSG_COUNT > 0 THEN
                     FOR J IN 1 .. X_MSG_COUNT
                     LOOP
                        FND_MSG_PUB.GET(J, FND_API.G_FALSE, X_MSG_DATA, X_MSG_DUMMY);
                        X_OUTPUT := SUBSTRB(X_OUTPUT || ('Msg' || TO_CHAR(J) || ': ' || X_MSG_DATA),
                                            1,
                                            2000);
                     END LOOP;
                     X_RETURN_MSG := X_OUTPUT;
                  ELSE
                     X_RETURN_MSG := SUBSTRB('创建员工供应商银行账号失败，员工编码=' || L_EMPLOYEE_NO ||
                                             '，返回状态=' || X_RETURN_STATUS || '，消息=' ||
                                             NVL(X_MSG_DATA, '无API详细消息'),
                                             1,
                                             2000);
                  END IF;
                  LOG(X_RETURN_MSG);
                  CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                                  X_RETURN_MSG);
                  RAISE FND_API.G_EXC_ERROR;
               ELSE
                  LOG('银行账户创建成功!');
                  COMMIT;
               END IF;
            ELSE
               LOG('存在银行账户资料!');
            END IF;
         ELSE
            LOG('未传入银行账号，跳过员工供应商银行账号创建');
         END IF;
      END IF;

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         -- 3.1 业务异常统一回滚并确保返回非空错误消息，避免调用方写空 INT_MES。
         ROLLBACK;
         X_RETURN_STATUS := 'E';
         IF X_RETURN_MSG IS NULL THEN
            X_RETURN_MSG := SUBSTRB('创建或获取员工供应商失败，员工编码=' ||
                                    NVL(L_EMPLOYEE_NO, 'NULL') || '，ORG_ID=' ||
                                    NVL(TO_CHAR(L_ORG_ID), 'NULL'),
                                    1,
                                    2000);
         END IF;
         LOG(X_RETURN_MSG || ' (' || SQLCODE || SQLERRM || ')');
      WHEN OTHERS THEN
         -- 3.2 未预期异常兜底回滚、记跟踪日志并返回完整错误上下文。
         ROLLBACK;
         X_RETURN_STATUS := 'E';
         X_ERR_COUNT     := NVL(X_ERR_COUNT, 0) + 1;
         X_RETURN_MSG    := SUBSTRB('创建或获取员工供应商异常，员工编码=' ||
                                    NVL(L_EMPLOYEE_NO, 'NULL') || '，错误=' ||
                                    SQLCODE || ':' || SQLERRM,
                                    1,
                                    2000);
         LOG(X_RETURN_MSG);
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER: ' ||
                                         X_RETURN_MSG);
   END CREATE_EMPLOYEE_SUPPLIER;
END CUX_AP_PAYMENT_SCHEDULE_PKG;
/
