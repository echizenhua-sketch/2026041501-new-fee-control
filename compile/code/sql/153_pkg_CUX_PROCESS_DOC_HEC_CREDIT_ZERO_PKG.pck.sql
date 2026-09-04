CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 反冲发票 0 金额付款业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责 CREDIT 反冲发票与正数发票的 AP 0 金额付款关联。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出 0 金额付款流程。
   *     V1.1     2026-07-31  liguanhua        支持同汇率外币反冲 0 金额付款；虚拟银行账户按币种匹配。
   *     V1.2     2026-07-31  liguanhua        付款计划方向校验排除冻结行后按合计校验。
   *     V1.3     2026-09-04  liguanhua        兼容无PO费用反冲发票类型转为EXPENSE REPORT的0金额付款。
   *===============================================================*/

/*===============================================================
     Program Name:   PROCESS_CREDIT_ZERO_PAYMENT
     Author      :   echizen_hua
     Created     :   2026-06-29
     Purpose     :   处理 HEC 反冲发票与正数发票的 AP 0 金额付款关联
     Parameters  :
                  out    ERRBUF          -- 并发程序错误信息
                  out    RETCODE         -- 并发程序返回状态，0成功，2错误
                  in     P_COMPANY_CODE  -- 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                  in     P_INVOICE_NUM   -- 反冲发票号码，可为空；为空时批量处理未完成反冲发票
     Return      :   无
     Description :   按单张或批量 CREDIT 反冲发票生成 0 金额付款，付款行关联正负两张 AP 发票。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
     V1.1      2026-06-29   echizen_hua       支持批量处理未完成反冲发票，付款日期改取反冲发票 GL_DATE
     V1.2      2026-07-31   liguanhua         支持同汇率外币；虚拟银行账户按发票币种匹配，账户名规范化比较
     V1.3      2026-07-31   liguanhua         付款计划方向校验排除冻结行(HOLD_FLAG=Y)后按非冻结合计校验
     V1.4      2026-09-04   liguanhua         放宽反冲发票类型校验，兼容EXPENSE REPORT发票
   ===============================================================*/
   PROCEDURE PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL);

END CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 反冲发票 0 金额付款业务流实现。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出 0 金额付款流程。
   *     V1.1     2026-07-31  liguanhua        支持同汇率外币反冲 0 金额付款；虚拟银行账户按币种匹配。
   *     V1.2     2026-07-31  liguanhua        付款计划方向校验排除冻结行后按合计校验。
   *     V1.3     2026-09-04  liguanhua        兼容无PO费用反冲发票类型转为EXPENSE REPORT的0金额付款。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG';
   G_DOC_SOURCE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_STATUS_COMPLETE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_CREDIT_ZERO_PAY_MARK CONSTANT VARCHAR2(30) := 'CUX_HEC_CREDIT_ZERO_PAYMENT';
   G_CREDIT_ZERO_PAY_OK   CONSTANT VARCHAR2(30) := 'SUCCESS';
   G_CREDIT_ZERO_PAY_ERR  CONSTANT VARCHAR2(30) := 'ERROR';

   /*===============================================================
     Program Name:   AP_ACCOUNTING_CREDIT_ZERO_PAY
     Author      :   echizen_hua
     Created     :   2026-06-29
     Purpose     :   为反冲发票 0 金额付款补充付款会计事件
     Parameters  :
                  in     P_CHECK_ID       -- AP 付款 ID
     Return      :   无
     Description :   参考 CUX_AP_PAYMENT_TO_HFM_PKG.AP_ACCOUNTING，为同一 CHECK_ID 下付款行写入会计事件。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE AP_ACCOUNTING_CREDIT_ZERO_PAY(P_CHECK_ID IN NUMBER) IS
      L_ACCOUNTING_EVENT_ID NUMBER;
   BEGIN
      -- 1. 获取或创建付款历史上的会计事件 ID，保证付款行和付款历史使用同一事件。
      BEGIN
         SELECT ACCOUNTING_EVENT_ID
           INTO L_ACCOUNTING_EVENT_ID
           FROM AP_PAYMENT_HISTORY_ALL
          WHERE CHECK_ID = P_CHECK_ID
            AND TRANSACTION_TYPE = 'PAYMENT CREATED';
      EXCEPTION
         WHEN OTHERS THEN
            SELECT AP.AP_ACCOUNTING_EVENTS_S.NEXTVAL
              INTO L_ACCOUNTING_EVENT_ID
              FROM DUAL;

            UPDATE AP_PAYMENT_HISTORY_ALL
               SET ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID
             WHERE CHECK_ID = P_CHECK_ID
               AND TRANSACTION_TYPE = 'PAYMENT CREATED';
      END;

      -- 2. 调用 AP 标准付款会计事件逻辑，并把事件 ID 回写到付款行。
      AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS(P_EVENT_TYPE       => 'PAYMENT CREATED',
                                                    P_CHECK_ID         => P_CHECK_ID,
                                                    P_EVENT_ID         => L_ACCOUNTING_EVENT_ID,
                                                    P_CALLING_SEQUENCE => 'CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG.PROCESS_CREDIT_ZERO_PAYMENT');

      UPDATE AP.AP_INVOICE_PAYMENTS_ALL AIP
         SET AIP.ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID,
             AIP.ACCRUAL_POSTED_FLAG = 'N',
             AIP.CASH_POSTED_FLAG    = 'N',
             AIP.POSTED_FLAG         = 'N'
       WHERE AIP.CHECK_ID = P_CHECK_ID;
   END AP_ACCOUNTING_CREDIT_ZERO_PAY;

   /*===============================================================
     Program Name:   UPDATE_CREDIT_ZERO_PAY_STATUS
     Author      :   echizen_hua
     Created     :   2026-06-29
     Purpose     :   回写 HEC 反冲发票 0 金额付款处理结果
     Parameters  :
                  in     P_INVOICE_INTERFACE_ID -- HEC 应付发票头 ID
                  in     P_STATUS               -- 处理状态
                  in     P_MSG                  -- 处理信息
                  in     P_DO_COMMIT            -- 是否提交
     Return      :   无
     Description :   只更新本功能新增字段，不覆盖原应付发票接收 INT_STATUS。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE UPDATE_CREDIT_ZERO_PAY_STATUS(P_INVOICE_INTERFACE_ID IN NUMBER,
                                           P_STATUS               IN VARCHAR2,
                                           P_MSG                  IN VARCHAR2,
                                           P_DO_COMMIT            IN VARCHAR2 DEFAULT 'Y') IS
   BEGIN
      -- 1. 回写反冲付款状态字段，保留原发票接收状态用于追溯。
      UPDATE CUX_REIMB_INVOICE_H H
         SET H.CREDIT_ZERO_PAY_STATUS = P_STATUS,
             H.CREDIT_ZERO_PAY_MSG    = SUBSTRB(P_MSG, 1, 1000),
             H.LAST_UPDATE_DATE       = SYSDATE,
             H.LAST_UPDATED_BY        = FND_GLOBAL.USER_ID,
             H.LAST_UPDATE_LOGIN      = FND_GLOBAL.LOGIN_ID
       WHERE H.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '反冲发票0金额付款状态回写完成，INVOICE_INTERFACE_ID=' ||
                                                    P_INVOICE_INTERFACE_ID ||
                                                    '，STATUS=' || P_STATUS ||
                                                    '，影响行数=' || SQL%ROWCOUNT,
                                           P_MODULE => 'UPDATE_CREDIT_ZERO_PAY_STATUS',
                                           P_PACKAGE_NAME => G_PKG_NAME);

      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_CREDIT_ZERO_PAY_STATUS',
                                                    P_REASON => '反冲发票0金额付款状态回写');
      END IF;
   END UPDATE_CREDIT_ZERO_PAY_STATUS;

   /*===============================================================
     Program Name:   PROCESS_CREDIT_ZERO_PAYMENT
     Author      :   echizen_hua
     Created     :   2026-06-29
     Purpose     :   处理 HEC 反冲发票与正数发票的 AP 0 金额付款关联
     Parameters  :
                  out    ERRBUF          -- 并发程序错误信息
                  out    RETCODE         -- 并发程序返回状态，0成功，2错误
                  in     P_COMPANY_CODE  -- 公司编码，可为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                  in     P_INVOICE_NUM   -- 反冲发票号码，可为空；为空时批量处理未完成反冲发票
     Return      :   无
     Description :   按单张或批量 CREDIT 反冲发票生成 0 金额付款，付款行关联正负两张 AP 发票。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
     V1.1      2026-06-29   echizen_hua       支持批量处理未完成反冲发票，付款日期改取反冲发票 GL_DATE
     V1.2      2026-07-31   liguanhua         支持同汇率外币；虚拟银行账户按发票币种匹配，账户名规范化比较
     V1.3      2026-07-31   liguanhua         付款计划方向校验排除冻结行(HOLD_FLAG=Y)后按非冻结合计校验
     V1.4      2026-09-04   liguanhua         放宽反冲发票类型校验，兼容EXPENSE REPORT发票
   ===============================================================*/
   PROCEDURE PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL) IS
      L_API_NAME             CONSTANT VARCHAR2(30) := 'PROCESS_CREDIT_ZERO_PAYMENT';
      L_COMPANY_CODE         NUMBER;
      L_INVOICE_NUM          CUX_REIMB_INVOICE_H.INVOICE_NUM%TYPE;
      L_POSITIVE_INVOICE_NUM CUX_REIMB_INVOICE_H.INVOICE_NUM%TYPE;
      L_INTERFACE_ID         CUX_REIMB_INVOICE_H.INVOICE_INTERFACE_ID%TYPE;
      L_ORG_ID               HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
      L_LEGAL_ENTITY_ID      HR_OPERATING_UNITS.DEFAULT_LEGAL_CONTEXT_ID%TYPE;
      L_INIT_STATUS          VARCHAR2(1);
      L_INIT_MSG             VARCHAR2(4000);
      L_PERIOD_NAME          GL_PERIOD_STATUSES.PERIOD_NAME%TYPE;
      L_BASE_CURRENCY_CODE   GL_SETS_OF_BOOKS.CURRENCY_CODE%TYPE;
      -- 外币付款行汇率信息，本位币发票时保持 NULL，与原本位币逻辑一致。
      L_PAY_EXCHANGE_RATE      AP_INVOICE_PAYMENTS_ALL.EXCHANGE_RATE%TYPE;
      L_PAY_EXCHANGE_RATE_TYPE AP_INVOICE_PAYMENTS_ALL.EXCHANGE_RATE_TYPE%TYPE;
      L_PAY_EXCHANGE_DATE      AP_INVOICE_PAYMENTS_ALL.EXCHANGE_DATE%TYPE;
      L_GL_DATE              CUX_REIMB_INVOICE_H.GL_DATE%TYPE;
      L_PAYMENT_DATE         DATE;
      L_CHECK_ID             NUMBER;
      L_CHECK_NUMBER         NUMBER;
      L_PAYMENT_ID           NUMBER;
      L_BANK_ACCOUNT_ID      NUMBER;
      L_BANK_ACCT_USE_ID     NUMBER;
      L_BANK_ACCOUNT_NAME    CE_BANK_ACCOUNTS.BANK_ACCOUNT_NAME%TYPE;
      L_BANK_ACCOUNT_NUM     CE_BANK_ACCOUNTS.BANK_ACCOUNT_NUM%TYPE;
      L_BANK_ACCOUNT_TYPE    CE_BANK_ACCOUNTS.BANK_ACCOUNT_TYPE%TYPE;
      L_PAYMENT_DOCUMENT_ID  CE_PAYMENT_DOCUMENTS.PAYMENT_DOCUMENT_ID%TYPE;
      L_PAYMENT_DOC_CATEGORY CE_PAYMENT_DOCUMENTS.PAYMENT_DOC_CATEGORY%TYPE;
      L_DOC_SEQUENCE_ID      NUMBER;
      L_DOC_SEQUENCE_NAME    FND_DOCUMENT_SEQUENCES.DB_SEQUENCE_NAME%TYPE;
      L_DOC_SEQUENCE_VALUE   NUMBER;
      L_SQL                  VARCHAR2(4000);
      L_DUP_COUNT            NUMBER;
      L_SCHEDULE_COUNT       NUMBER;
      L_POS_TOTAL_REMAINING  NUMBER;
      L_CREDIT_TOTAL_REMAINING NUMBER;
      L_TOTAL_REMAINING      NUMBER;
      L_TOTAL_CNT            NUMBER := 0;
      L_SUCCESS_CNT          NUMBER := 0;
      L_ERROR_CNT            NUMBER := 0;
      L_CHILD_ERRBUF         VARCHAR2(4000);
      L_CHILD_RETCODE        VARCHAR2(10);

      -- 1.1 批量模式读取 HEC 已完成且本功能尚未成功的 CREDIT 反冲发票。
      --     ATTRIBUTE3、GL_DATE 等业务必填项由单张逻辑校验并回写失败原因。
      CURSOR C_CREDIT_INVOICE IS
         SELECT H.ORG_ID COMPANY_CODE,
                H.INVOICE_NUM
           FROM CUX_REIMB_INVOICE_H H
          WHERE H.SOURCE = G_DOC_SOURCE
            AND H.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'
            AND H.INT_STATUS = G_STATUS_COMPLETE
            AND NVL(H.CREDIT_ZERO_PAY_STATUS, '#') <> G_CREDIT_ZERO_PAY_OK
            AND (L_COMPANY_CODE IS NULL OR H.ORG_ID = L_COMPANY_CODE)
          ORDER BY H.ORG_ID,
                   H.INVOICE_NUM;

      TYPE T_INV_REC IS RECORD(
         INVOICE_ID             AP_INVOICES_ALL.INVOICE_ID%TYPE,
         INVOICE_NUM            AP_INVOICES_ALL.INVOICE_NUM%TYPE,
         INVOICE_TYPE           AP_INVOICES_ALL.INVOICE_TYPE_LOOKUP_CODE%TYPE,
         INVOICE_AMOUNT         AP_INVOICES_ALL.INVOICE_AMOUNT%TYPE,
         AMOUNT_PAID            AP_INVOICES_ALL.AMOUNT_PAID%TYPE,
         VENDOR_ID              AP_INVOICES_ALL.VENDOR_ID%TYPE,
         VENDOR_SITE_ID         AP_INVOICES_ALL.VENDOR_SITE_ID%TYPE,
         PARTY_ID               AP_INVOICES_ALL.PARTY_ID%TYPE,
         PARTY_SITE_ID          AP_INVOICES_ALL.PARTY_SITE_ID%TYPE,
         CURRENCY_CODE          AP_INVOICES_ALL.INVOICE_CURRENCY_CODE%TYPE,
         PAYMENT_CURRENCY_CODE  AP_INVOICES_ALL.PAYMENT_CURRENCY_CODE%TYPE,
         EXCHANGE_RATE          AP_INVOICES_ALL.EXCHANGE_RATE%TYPE,
         EXCHANGE_RATE_TYPE     AP_INVOICES_ALL.EXCHANGE_RATE_TYPE%TYPE,
         EXCHANGE_DATE          AP_INVOICES_ALL.EXCHANGE_DATE%TYPE,
         SET_OF_BOOKS_ID        AP_INVOICES_ALL.SET_OF_BOOKS_ID%TYPE,
         ORG_ID                 AP_INVOICES_ALL.ORG_ID%TYPE,
         PAYMENT_METHOD_CODE    AP_INVOICES_ALL.PAYMENT_METHOD_CODE%TYPE,
         PAYMENT_NUM            AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM%TYPE,
         AMOUNT_REMAINING       AP_PAYMENT_SCHEDULES_ALL.AMOUNT_REMAINING%TYPE,
         HOLD_FLAG              AP_PAYMENT_SCHEDULES_ALL.HOLD_FLAG%TYPE,
         VENDOR_NAME            PO_VENDORS.VENDOR_NAME%TYPE,
         VENDOR_SITE_CODE       PO_VENDOR_SITES_ALL.VENDOR_SITE_CODE%TYPE,
         ADDRESS_LINE1          PO_VENDOR_SITES_ALL.ADDRESS_LINE1%TYPE,
         ADDRESS_LINE2          PO_VENDOR_SITES_ALL.ADDRESS_LINE2%TYPE,
         ADDRESS_LINE3          PO_VENDOR_SITES_ALL.ADDRESS_LINE3%TYPE,
         ADDRESS_LINE4          PO_VENDOR_SITES_ALL.ADDRESS_LINE4%TYPE,
         CITY                   PO_VENDOR_SITES_ALL.CITY%TYPE,
         STATE                  PO_VENDOR_SITES_ALL.STATE%TYPE,
         PROVINCE               PO_VENDOR_SITES_ALL.PROVINCE%TYPE,
         COUNTY                 PO_VENDOR_SITES_ALL.COUNTY%TYPE,
         COUNTRY                PO_VENDOR_SITES_ALL.COUNTRY%TYPE,
         ZIP                    PO_VENDOR_SITES_ALL.ZIP%TYPE);

      TYPE T_INV_TAB IS TABLE OF T_INV_REC;

      L_CREDIT_INV T_INV_REC;
      L_POS_INV    T_INV_REC;
      L_CREDIT_INV_LINES T_INV_TAB;
      L_POS_INV_LINES    T_INV_TAB;

      PROCEDURE RAISE_ERROR(P_MSG IN VARCHAR2) IS
      BEGIN
         ERRBUF  := P_MSG;
         RETCODE := '2';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_MSG, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => P_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         IF L_INTERFACE_ID IS NOT NULL THEN
            UPDATE_CREDIT_ZERO_PAY_STATUS(P_INVOICE_INTERFACE_ID => L_INTERFACE_ID,
                                          P_STATUS               => G_CREDIT_ZERO_PAY_ERR,
                                          P_MSG                  => P_MSG,
                                          P_DO_COMMIT            => 'Y');
         END IF;
      END RAISE_ERROR;

      PROCEDURE LOAD_AP_INVOICE(P_INVOICE_NUM IN VARCHAR2,
                                X_INV         OUT T_INV_REC,
                                X_INV_LINES   OUT T_INV_TAB,
                                X_TOTAL_REMAINING OUT NUMBER) IS
         L_LOCK_AMOUNT_REMAINING AP_PAYMENT_SCHEDULES_ALL.AMOUNT_REMAINING%TYPE;
         L_LOCK_HOLD_FLAG        AP_PAYMENT_SCHEDULES_ALL.HOLD_FLAG%TYPE;
      BEGIN
         X_TOTAL_REMAINING := 0;

         -- 1. 读取 AP 发票、供应商、供应商地点和全部待付付款计划，按 PAYMENT_NUM 排序处理。
         SELECT AIA.INVOICE_ID,
                AIA.INVOICE_NUM,
                AIA.INVOICE_TYPE_LOOKUP_CODE,
                AIA.INVOICE_AMOUNT,
                NVL(AIA.AMOUNT_PAID, 0),
                AIA.VENDOR_ID,
                AIA.VENDOR_SITE_ID,
                NVL(PV.PARTY_ID, AIA.PARTY_ID),
                NVL(PVSA.PARTY_SITE_ID, AIA.PARTY_SITE_ID),
                AIA.INVOICE_CURRENCY_CODE,
                NVL(AIA.PAYMENT_CURRENCY_CODE, AIA.INVOICE_CURRENCY_CODE),
                AIA.EXCHANGE_RATE,
                AIA.EXCHANGE_RATE_TYPE,
                AIA.EXCHANGE_DATE,
                AIA.SET_OF_BOOKS_ID,
                AIA.ORG_ID,
                NVL(AIA.PAYMENT_METHOD_CODE, 'CHECK'),
                APS.PAYMENT_NUM,
                APS.AMOUNT_REMAINING,
                NVL(APS.HOLD_FLAG, 'N'),
                PV.VENDOR_NAME,
                PVSA.VENDOR_SITE_CODE,
                PVSA.ADDRESS_LINE1,
                PVSA.ADDRESS_LINE2,
                PVSA.ADDRESS_LINE3,
                PVSA.ADDRESS_LINE4,
                PVSA.CITY,
                PVSA.STATE,
                PVSA.PROVINCE,
                PVSA.COUNTY,
                PVSA.COUNTRY,
                PVSA.ZIP
           BULK COLLECT
           INTO X_INV_LINES
           FROM AP_INVOICES_ALL AIA,
                AP_PAYMENT_SCHEDULES_ALL APS,
                PO_VENDORS PV,
                PO_VENDOR_SITES_ALL PVSA
          WHERE AIA.INVOICE_ID = APS.INVOICE_ID
            AND AIA.VENDOR_ID = PV.VENDOR_ID(+)
            AND AIA.VENDOR_ID = PVSA.VENDOR_ID(+)
            AND AIA.VENDOR_SITE_ID = PVSA.VENDOR_SITE_ID(+)
            AND AIA.ORG_ID = PVSA.ORG_ID(+)
            AND AIA.INVOICE_NUM = P_INVOICE_NUM
            AND AIA.ORG_ID = L_ORG_ID
            AND NVL(APS.AMOUNT_REMAINING, 0) <> 0
          ORDER BY APS.PAYMENT_NUM;

         IF X_INV_LINES.COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20001, '未找到待付款 AP 发票或付款计划，INVOICE_NUM=' || P_INVOICE_NUM);
         END IF;

         X_INV := X_INV_LINES(1);

         -- 2. 逐条锁定付款计划行，兼容一张发票存在多条待付付款计划。
         --    冻结标志同样在锁内读取，保证方向校验依据与锁定后的实际数据一致。
         FOR I IN 1 .. X_INV_LINES.COUNT LOOP
            SELECT APS.AMOUNT_REMAINING,
                   NVL(APS.HOLD_FLAG, 'N')
              INTO L_LOCK_AMOUNT_REMAINING,
                   L_LOCK_HOLD_FLAG
              FROM AP_PAYMENT_SCHEDULES_ALL APS
             WHERE APS.INVOICE_ID = X_INV_LINES(I).INVOICE_ID
               AND APS.PAYMENT_NUM = X_INV_LINES(I).PAYMENT_NUM
               AND NVL(APS.AMOUNT_REMAINING, 0) <> 0
             FOR UPDATE NOWAIT;

            X_INV_LINES(I).AMOUNT_REMAINING := L_LOCK_AMOUNT_REMAINING;
            X_INV_LINES(I).HOLD_FLAG        := L_LOCK_HOLD_FLAG;
            X_TOTAL_REMAINING := X_TOTAL_REMAINING + NVL(L_LOCK_AMOUNT_REMAINING, 0);
         END LOOP;

         X_INV.AMOUNT_REMAINING := X_TOTAL_REMAINING;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            RAISE_APPLICATION_ERROR(-20001, '未找到待付款 AP 发票或付款计划，INVOICE_NUM=' || P_INVOICE_NUM);
         WHEN OTHERS THEN
            IF SQLCODE = -54 THEN
               RAISE_APPLICATION_ERROR(-20003, 'AP 发票付款计划正在被其他请求处理，请稍后重试，INVOICE_NUM=' || P_INVOICE_NUM);
            ELSE
               RAISE;
            END IF;
      END LOAD_AP_INVOICE;

      PROCEDURE VALIDATE_SCHEDULE_DIRECTION(P_INV_LINES IN T_INV_TAB,
                                            P_EXPECT_SIGN IN NUMBER,
                                            P_ROLE        IN VARCHAR2) IS
         L_MERGE_REMAINING NUMBER := 0;
         L_MERGE_COUNT     NUMBER := 0;
      BEGIN
         -- 1. 校验付款计划方向，防止异常正负余额被 0 金额付款误清。
         -- 1.1 V1.3 对齐 CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG 口径：付款计划拆分产生的
         --      冻结行(HOLD_FLAG=Y)与合并行反向属正常形态，不再按单行方向拦截；
         --      排除冻结行后按非冻结付款计划余额合计校验方向。
         FOR I IN 1 .. P_INV_LINES.COUNT LOOP
            IF NVL(P_INV_LINES(I).HOLD_FLAG, 'N') <> 'Y' THEN
               L_MERGE_REMAINING := L_MERGE_REMAINING +
                                    NVL(P_INV_LINES(I).AMOUNT_REMAINING, 0);
               L_MERGE_COUNT     := L_MERGE_COUNT + 1;
            END IF;
         END LOOP;

         -- 1.2 全部付款计划均为冻结行时无法判定方向，按异常拦截，避免误清冻结余额。
         IF L_MERGE_COUNT = 0 THEN
            RAISE_APPLICATION_ERROR(-20004,
                                    P_ROLE || '不存在非冻结待付付款计划，发票=' ||
                                    P_INV_LINES(1).INVOICE_NUM);
         END IF;

         IF (P_EXPECT_SIGN > 0 AND ROUND(L_MERGE_REMAINING, 2) <= 0) OR
            (P_EXPECT_SIGN < 0 AND ROUND(L_MERGE_REMAINING, 2) >= 0) THEN
            RAISE_APPLICATION_ERROR(-20004,
                                    P_ROLE || '非冻结付款计划合并余额方向异常，发票=' ||
                                    P_INV_LINES(1).INVOICE_NUM ||
                                    '，非冻结行数=' || L_MERGE_COUNT ||
                                    '，MERGE_REMAINING=' || L_MERGE_REMAINING);
         END IF;
      END VALIDATE_SCHEDULE_DIRECTION;

      PROCEDURE VALIDATE_NO_PREPAY_DISTS(P_INV IN T_INV_REC,
                                         P_ROLE IN VARCHAR2) IS
         L_PREPAY_DIST_COUNT NUMBER;
      BEGIN
         -- 1. 预付款应用关系由专用流程处理，避免 0 金额付款误清已含 PREPAY 分配的发票。
         -- 1.1 仅统计未冲销的 PREPAY 分配；已 REVERSAL 的预付应用不再阻断 0 金额付款。
         SELECT COUNT(1)
           INTO L_PREPAY_DIST_COUNT
           FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
          WHERE AID.INVOICE_ID = P_INV.INVOICE_ID
            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
            AND NVL(AID.REVERSAL_FLAG, 'N') = 'N';

         IF L_PREPAY_DIST_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(-20005,
                                    P_ROLE || '存在预付款应用分配，禁止创建反冲0金额付款，发票=' ||
                                    P_INV.INVOICE_NUM || '，PREPAY分配数=' || L_PREPAY_DIST_COUNT);
         END IF;
      END VALIDATE_NO_PREPAY_DISTS;

      PROCEDURE INSERT_INVOICE_PAYMENT(P_INV IN T_INV_REC) IS
         L_INVOICE_PAYMENT_ID NUMBER;
         L_BASE_AMOUNT        AP_INVOICE_PAYMENTS_ALL.INVOICE_BASE_AMOUNT%TYPE;
      BEGIN
         -- 1. 为当前发票写入付款行，金额直接使用当前付款计划剩余金额。
         SELECT AP_INVOICE_PAYMENTS_S.NEXTVAL
           INTO L_INVOICE_PAYMENT_ID
           FROM DUAL;

         -- 1.1 本位币发票时基础金额等于付款金额；外币发票按发票汇率折算并按本位币精度取整。
         --      正负发票汇率已在主流程校验一致，因此两侧基础金额正负同额，合计为 0。
         IF L_PAY_EXCHANGE_RATE IS NULL THEN
            L_BASE_AMOUNT := P_INV.AMOUNT_REMAINING;
         ELSE
            L_BASE_AMOUNT := AP_UTILITIES_PKG.AP_ROUND_CURRENCY(P_INV.AMOUNT_REMAINING *
                                                                L_PAY_EXCHANGE_RATE,
                                                                L_BASE_CURRENCY_CODE);
         END IF;

         INSERT INTO AP_INVOICE_PAYMENTS_ALL
           (ACCOUNTING_DATE,
            ACCRUAL_POSTED_FLAG,
            AMOUNT,
            CASH_POSTED_FLAG,
            CHECK_ID,
            INVOICE_ID,
            INVOICE_PAYMENT_ID,
            LAST_UPDATED_BY,
            LAST_UPDATE_DATE,
            PAYMENT_NUM,
            PERIOD_NAME,
            POSTED_FLAG,
            SET_OF_BOOKS_ID,
            CREATED_BY,
            CREATION_DATE,
            EXCHANGE_DATE,
            EXCHANGE_RATE,
            EXCHANGE_RATE_TYPE,
            GAIN_CODE_COMBINATION_ID,
            LOSS_CODE_COMBINATION_ID,
            INVOICE_BASE_AMOUNT,
            PAYMENT_BASE_AMOUNT,
            FUTURE_PAY_CODE_COMBINATION_ID,
            REVERSAL_FLAG,
            ORG_ID)
         VALUES
           (L_PAYMENT_DATE,
            'N',
            P_INV.AMOUNT_REMAINING,
            'N',
            L_CHECK_ID,
            P_INV.INVOICE_ID,
            L_INVOICE_PAYMENT_ID,
            FND_GLOBAL.USER_ID,
            SYSDATE,
            P_INV.PAYMENT_NUM,
            L_PERIOD_NAME,
            'N',
            P_INV.SET_OF_BOOKS_ID,
            FND_GLOBAL.USER_ID,
            SYSDATE,
            L_PAY_EXCHANGE_DATE,
            L_PAY_EXCHANGE_RATE,
            L_PAY_EXCHANGE_RATE_TYPE,
            NULL,
            NULL,
            L_BASE_AMOUNT,
            L_BASE_AMOUNT,
            NULL,
            'N',
            P_INV.ORG_ID);

         -- 2. 同步更新付款计划余额和发票已付金额，保持与 AP 付款行金额一致。
         UPDATE AP_PAYMENT_SCHEDULES_ALL APS
            SET APS.AMOUNT_REMAINING          = APS.AMOUNT_REMAINING - P_INV.AMOUNT_REMAINING,
                APS.DISCOUNT_AMOUNT_REMAINING = 0,
                APS.PAYMENT_STATUS_FLAG       = 'Y',
                APS.LAST_UPDATE_DATE          = SYSDATE,
                APS.LAST_UPDATED_BY           = FND_GLOBAL.USER_ID,
                APS.CHECKRUN_ID               = NULL
          WHERE APS.INVOICE_ID = P_INV.INVOICE_ID
            AND APS.PAYMENT_NUM = P_INV.PAYMENT_NUM;

         UPDATE AP_INVOICES_ALL AIA
            SET AIA.AMOUNT_PAID         = NVL(AIA.AMOUNT_PAID, 0) + P_INV.AMOUNT_REMAINING,
                AIA.PAYMENT_STATUS_FLAG = 'Y',
                AIA.LAST_UPDATE_DATE    = SYSDATE,
                AIA.LAST_UPDATED_BY     = FND_GLOBAL.USER_ID
          WHERE AIA.INVOICE_ID = P_INV.INVOICE_ID;
      END INSERT_INVOICE_PAYMENT;
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1. 规范化并发参数；发票号为空时进入批量模式，发票号不为空时保持单张处理能力。
      L_INVOICE_NUM := TRIM(REPLACE(P_INVOICE_NUM, CHR(0), ''));

      IF P_COMPANY_CODE IS NULL OR
         TRIM(REPLACE(P_COMPANY_CODE, CHR(0), '')) IS NULL OR
         UPPER(TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''))) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(TRIM(REPLACE(P_COMPANY_CODE, CHR(0), '')));
         EXCEPTION
            WHEN OTHERS THEN
               RAISE_ERROR('反冲发票0金额付款公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE);
               RETURN;
         END;
      END IF;

      -- 1.2 批量模式参考同包应付发票处理方式：逐张发票调用单张逻辑，单张失败不影响后续发票。
      IF L_INVOICE_NUM IS NULL THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始批量处理反冲发票0金额付款，COMPANY_CODE=' ||
                                                       NVL(TO_CHAR(L_COMPANY_CODE), '全部'),
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);

         FOR R_CREDIT IN C_CREDIT_INVOICE LOOP
            L_TOTAL_CNT     := L_TOTAL_CNT + 1;
            L_CHILD_ERRBUF  := NULL;
            L_CHILD_RETCODE := '0';

            -- 1.2.1 每张反冲发票输出分隔日志，便于并发请求日志定位失败单据。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                          '张反冲发票0金额付款' ||
                                                          R_CREDIT.INVOICE_NUM ||
                                                          '开始处理====================',
                                                 P_PACKAGE_NAME => G_PKG_NAME);

            PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         => L_CHILD_ERRBUF,
                                        RETCODE        => L_CHILD_RETCODE,
                                        P_COMPANY_CODE => TO_CHAR(R_CREDIT.COMPANY_CODE),
                                        P_INVOICE_NUM  => R_CREDIT.INVOICE_NUM);

            IF NVL(L_CHILD_RETCODE, '0') = '0' THEN
               L_SUCCESS_CNT := L_SUCCESS_CNT + 1;
            ELSE
               L_ERROR_CNT := L_ERROR_CNT + 1;
            END IF;

            -- 1.2.2 单张处理结束输出返回码和消息，业务失败已由单张逻辑回写到 HEC 头表。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                          '张反冲发票0金额付款' ||
                                                          R_CREDIT.INVOICE_NUM ||
                                                          '处理结束====================',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                          NVL(L_CHILD_RETCODE, '0') ||
                                                          '，ERRBUF=' ||
                                                          SUBSTRB(NVL(L_CHILD_ERRBUF, 'NULL'), 1, 1000),
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         END LOOP;

         -- 1.2.3 批量汇总只反映本次扫描结果；没有候选数据时按成功结束，便于定时请求空跑。
         IF L_TOTAL_CNT = 0 THEN
            RETCODE := '0';
            ERRBUF  := '反冲发票0金额付款批量处理完成，没有可处理数据，COMPANY_CODE=' ||
                       NVL(TO_CHAR(L_COMPANY_CODE), '全部');
         ELSIF L_ERROR_CNT > 0 AND L_SUCCESS_CNT > 0 THEN
            RETCODE := '1';
            ERRBUF  := '反冲发票0金额付款批量处理完成，部分失败，总数=' ||
                       TO_CHAR(L_TOTAL_CNT) || '，成功=' ||
                       TO_CHAR(L_SUCCESS_CNT) || '，失败=' ||
                       TO_CHAR(L_ERROR_CNT);
         ELSIF L_ERROR_CNT > 0 THEN
            RETCODE := '2';
            ERRBUF  := '反冲发票0金额付款批量处理完成，全部失败，总数=' ||
                       TO_CHAR(L_TOTAL_CNT) || '，成功=0，失败=' ||
                       TO_CHAR(L_ERROR_CNT);
         ELSE
            RETCODE := '0';
            ERRBUF  := '反冲发票0金额付款批量处理完成，总数=' ||
                       TO_CHAR(L_TOTAL_CNT) || '，成功=' ||
                       TO_CHAR(L_SUCCESS_CNT) || '，失败=0';
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      IF L_COMPANY_CODE IS NULL THEN
         RAISE_ERROR('反冲发票0金额付款单张处理时公司编码不能为空');
         RETURN;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理反冲发票0金额付款，COMPANY_CODE=' ||
                                                    L_COMPANY_CODE || '，INVOICE_NUM=' || L_INVOICE_NUM,
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

      -- 2. 锁定并校验 HEC 反冲发票头，ATTRIBUTE3 必须指向正数发票号。
      BEGIN
         SELECT H.INVOICE_INTERFACE_ID,
                H.ATTRIBUTE3,
                H.GL_DATE,
                HOU.ORGANIZATION_ID,
                HOU.DEFAULT_LEGAL_CONTEXT_ID
           INTO L_INTERFACE_ID,
                L_POSITIVE_INVOICE_NUM,
                L_GL_DATE,
                L_ORG_ID,
                L_LEGAL_ENTITY_ID
           FROM CUX_REIMB_INVOICE_H H,
                HR_OPERATING_UNITS HOU
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
            AND H.ORG_ID = L_COMPANY_CODE
            AND H.INVOICE_NUM = L_INVOICE_NUM
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'
            AND H.INT_STATUS = G_STATUS_COMPLETE
          FOR UPDATE NOWAIT;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            RAISE_ERROR('未找到满足条件的 HEC COMPLETE CREDIT 反冲发票，COMPANY_CODE=' ||
                        L_COMPANY_CODE || '，INVOICE_NUM=' || L_INVOICE_NUM);
            RETURN;
         WHEN OTHERS THEN
            IF SQLCODE = -54 THEN
               RAISE_ERROR('反冲发票正在被其他请求处理，请稍后重试，INVOICE_NUM=' || L_INVOICE_NUM);
            ELSE
               RAISE_ERROR('锁定 HEC 反冲发票失败，INVOICE_NUM=' || L_INVOICE_NUM || '，错误：' || SQLERRM);
            END IF;
            RETURN;
      END;

      IF L_POSITIVE_INVOICE_NUM IS NULL THEN
         RAISE_ERROR('HEC 反冲发票 ATTRIBUTE3 为空，无法定位正数发票，INVOICE_NUM=' || L_INVOICE_NUM);
         RETURN;
      END IF;

      IF L_GL_DATE IS NULL THEN
         RAISE_ERROR('HEC 反冲发票 GL_DATE 为空，无法确定付款日期，INVOICE_NUM=' || L_INVOICE_NUM);
         RETURN;
      END IF;

      L_PAYMENT_DATE := TRUNC(L_GL_DATE);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '反冲发票0金额付款日期取 HEC GL_DATE，INVOICE_NUM=' ||
                                                    L_INVOICE_NUM ||
                                                    '，PAYMENT_DATE=' ||
                                                    TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD'),
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

      -- 3. 初始化 AP 职责上下文，并读取两张 AP 发票。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => L_ORG_ID,
                           X_RETURN_STATUS => L_INIT_STATUS,
                           X_MSG_DATA      => L_INIT_MSG);

      IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RAISE_ERROR('初始化 AP 职责失败，ORG_ID=' || L_ORG_ID || '，错误：' || L_INIT_MSG);
         RETURN;
      END IF;

      BEGIN
         LOAD_AP_INVOICE(P_INVOICE_NUM => L_INVOICE_NUM,
                         X_INV         => L_CREDIT_INV,
                         X_INV_LINES   => L_CREDIT_INV_LINES,
                         X_TOTAL_REMAINING => L_CREDIT_TOTAL_REMAINING);
         LOAD_AP_INVOICE(P_INVOICE_NUM => L_POSITIVE_INVOICE_NUM,
                         X_INV         => L_POS_INV,
                         X_INV_LINES   => L_POS_INV_LINES,
                         X_TOTAL_REMAINING => L_POS_TOTAL_REMAINING);
      EXCEPTION
         WHEN OTHERS THEN
            RAISE_ERROR(SQLERRM);
            RETURN;
      END;

      -- 4. 校验正负发票关键属性和待付余额，余额合计必须为 0。
      -- 4.0 校验反冲发票类型：兼容 CREDIT 与无 PO 费用反冲转为 EXPENSE REPORT 的发票
      IF L_CREDIT_INV.INVOICE_TYPE NOT IN ('CREDIT', 'EXPENSE REPORT') THEN
         RAISE_ERROR('AP 反冲发票类型不是 CREDIT 或 EXPENSE REPORT，INVOICE_NUM=' || L_INVOICE_NUM);
         RETURN;
      END IF;

      IF L_POS_INV.ORG_ID <> L_CREDIT_INV.ORG_ID OR
         L_POS_INV.VENDOR_ID <> L_CREDIT_INV.VENDOR_ID OR
         L_POS_INV.VENDOR_SITE_ID <> L_CREDIT_INV.VENDOR_SITE_ID OR
         L_POS_INV.CURRENCY_CODE <> L_CREDIT_INV.CURRENCY_CODE OR
         L_POS_INV.SET_OF_BOOKS_ID <> L_CREDIT_INV.SET_OF_BOOKS_ID THEN
         RAISE_ERROR('正数发票与反冲发票 OU/供应商/供应商地点/币种/账套不一致，正数发票=' ||
                     L_POSITIVE_INVOICE_NUM || '，反冲发票=' || L_INVOICE_NUM);
         RETURN;
      END IF;

      -- 4.1 取账套本位币，用于判断是否需要写付款行汇率和本位币金额。
      BEGIN
         SELECT GSOB.CURRENCY_CODE
           INTO L_BASE_CURRENCY_CODE
           FROM GL_SETS_OF_BOOKS GSOB
          WHERE GSOB.SET_OF_BOOKS_ID = L_POS_INV.SET_OF_BOOKS_ID;
      EXCEPTION
         WHEN OTHERS THEN
            RAISE_ERROR('获取账套本位币失败，SET_OF_BOOKS_ID=' || L_POS_INV.SET_OF_BOOKS_ID);
            RETURN;
      END;

      -- 4.2 外币场景：付款币种必须与发票币种一致，禁止跨币种付款，避免 PAYMENT_CROSS_RATE 折算差异。
      IF L_POS_INV.CURRENCY_CODE <> L_BASE_CURRENCY_CODE THEN
         IF NVL(L_POS_INV.PAYMENT_CURRENCY_CODE, L_POS_INV.CURRENCY_CODE) <> L_POS_INV.CURRENCY_CODE OR
            NVL(L_CREDIT_INV.PAYMENT_CURRENCY_CODE, L_CREDIT_INV.CURRENCY_CODE) <> L_CREDIT_INV.CURRENCY_CODE THEN
            RAISE_ERROR('外币反冲0金额付款不支持发票币种与付款币种不一致，发票币种=' ||
                        L_POS_INV.CURRENCY_CODE || '，正数发票付款币种=' ||
                        L_POS_INV.PAYMENT_CURRENCY_CODE || '，反冲发票付款币种=' ||
                        L_CREDIT_INV.PAYMENT_CURRENCY_CODE || '，正数发票=' ||
                        L_POSITIVE_INVOICE_NUM || '，反冲发票=' || L_INVOICE_NUM);
            RETURN;
         END IF;

         -- 4.3 外币只支持正负发票汇率完全一致的场景：此时本位币金额正负同额抵消，无汇兑损益需要处理。
         --     汇率或汇率类型不一致会产生汇兑差额，需财务确认汇兑科目口径后另行支持，此处直接阻断。
         IF L_POS_INV.EXCHANGE_RATE IS NULL OR
            L_CREDIT_INV.EXCHANGE_RATE IS NULL OR
            L_POS_INV.EXCHANGE_RATE <> L_CREDIT_INV.EXCHANGE_RATE OR
            NVL(L_POS_INV.EXCHANGE_RATE_TYPE, '#') <> NVL(L_CREDIT_INV.EXCHANGE_RATE_TYPE, '#') THEN
            RAISE_ERROR('外币反冲0金额付款只支持正负发票汇率一致，正数发票汇率=' ||
                        L_POS_INV.EXCHANGE_RATE || '/' || L_POS_INV.EXCHANGE_RATE_TYPE ||
                        '，反冲发票汇率=' || L_CREDIT_INV.EXCHANGE_RATE || '/' ||
                        L_CREDIT_INV.EXCHANGE_RATE_TYPE || '，正数发票=' ||
                        L_POSITIVE_INVOICE_NUM || '，反冲发票=' || L_INVOICE_NUM);
            RETURN;
         END IF;

         -- 4.4 外币付款行需要写入汇率信息，汇率取自 AP 发票，保证与发票本位币金额同口径。
         L_PAY_EXCHANGE_RATE      := L_POS_INV.EXCHANGE_RATE;
         L_PAY_EXCHANGE_RATE_TYPE := L_POS_INV.EXCHANGE_RATE_TYPE;
         L_PAY_EXCHANGE_DATE      := NVL(L_POS_INV.EXCHANGE_DATE, L_PAYMENT_DATE);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '外币反冲0金额付款，发票币种=' ||
                                                       L_POS_INV.CURRENCY_CODE ||
                                                       '，账套本位币=' || L_BASE_CURRENCY_CODE ||
                                                       '，付款汇率=' || L_PAY_EXCHANGE_RATE ||
                                                       '/' || L_PAY_EXCHANGE_RATE_TYPE ||
                                                       '，汇率日期=' ||
                                                       TO_CHAR(L_PAY_EXCHANGE_DATE, 'YYYY-MM-DD'),
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      VALIDATE_SCHEDULE_DIRECTION(P_INV_LINES  => L_POS_INV_LINES,
                                  P_EXPECT_SIGN => 1,
                                  P_ROLE        => '正数发票');
      VALIDATE_SCHEDULE_DIRECTION(P_INV_LINES  => L_CREDIT_INV_LINES,
                                  P_EXPECT_SIGN => -1,
                                  P_ROLE        => '反冲发票');

      VALIDATE_NO_PREPAY_DISTS(P_INV  => L_POS_INV,
                               P_ROLE => '正数发票');
      VALIDATE_NO_PREPAY_DISTS(P_INV  => L_CREDIT_INV,
                               P_ROLE => '反冲发票');

      L_TOTAL_REMAINING := NVL(L_POS_TOTAL_REMAINING, 0) + NVL(L_CREDIT_TOTAL_REMAINING, 0);
      IF ROUND(L_TOTAL_REMAINING, 2) <> 0 THEN
         RAISE_ERROR('正数发票与反冲发票待付余额合计不为0，正数发票余额=' ||
                     L_POS_TOTAL_REMAINING || '，反冲发票余额=' ||
                     L_CREDIT_TOTAL_REMAINING);
         RETURN;
      END IF;

      L_SCHEDULE_COUNT := NVL(L_POS_INV_LINES.COUNT, 0) + NVL(L_CREDIT_INV_LINES.COUNT, 0);
      IF NVL(L_POS_INV_LINES.COUNT, 0) = 0 OR NVL(L_CREDIT_INV_LINES.COUNT, 0) = 0 THEN
         RAISE_ERROR('正数发票或反冲发票不存在待付款计划，正数发票=' || L_POSITIVE_INVOICE_NUM ||
                     '，反冲发票=' || L_INVOICE_NUM);
         RETURN;
      END IF;

      -- 5. 重复防护：正数发票或反冲发票只要仍存在本功能有效（未作废）0金额付款，即禁止再次处理。
      --    已 VOIDED 的历史付款允许重跑，避免作废后无法重新生成。
      SELECT COUNT(1)
        INTO L_DUP_COUNT
        FROM AP_INVOICE_PAYMENTS_ALL AIP,
             AP_CHECKS_ALL AC
       WHERE AIP.CHECK_ID = AC.CHECK_ID
         AND AC.ATTRIBUTE_CATEGORY = G_CREDIT_ZERO_PAY_MARK
         AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
         AND NVL(AIP.REVERSAL_FLAG, 'N') = 'N'
         AND AIP.INVOICE_ID IN (L_POS_INV.INVOICE_ID, L_CREDIT_INV.INVOICE_ID);

      IF L_DUP_COUNT > 0 THEN
         RAISE_ERROR('正数发票或反冲发票已存在本功能创建的0金额付款，禁止重复创建，INVOICE_NUM=' ||
                     L_INVOICE_NUM);
         RETURN;
      END IF;

      -- 6. 获取虚拟银行账户、付款文档和 AP 打开期间。
      -- 6.1 账户口径：必须是本公司「虚拟银行 + 应付 + 总账/总帐中转」账户，且账户币种与发票币种一致。
      --      账户名在各 OU 存在「总账/总帐」「-/_」等写法差异，这里规范化后模糊匹配，币种作为精确条件。
      --      同名多币种账户（如 638 同时存在 THB、USD、CNY 三个应付中转户）必须靠币种区分，否则会开错币种付款。
      BEGIN
         SELECT CBA.BANK_ACCOUNT_ID,
                CBAU.BANK_ACCT_USE_ID,
                CBA.BANK_ACCOUNT_NAME,
                CBA.BANK_ACCOUNT_NUM,
                CBA.BANK_ACCOUNT_TYPE,
                CPD.PAYMENT_DOCUMENT_ID,
                CPD.PAYMENT_DOC_CATEGORY
           INTO L_BANK_ACCOUNT_ID,
                L_BANK_ACCT_USE_ID,
                L_BANK_ACCOUNT_NAME,
                L_BANK_ACCOUNT_NUM,
                L_BANK_ACCOUNT_TYPE,
                L_PAYMENT_DOCUMENT_ID,
                L_PAYMENT_DOC_CATEGORY
           FROM CE_BANK_ACCOUNTS CBA,
                CE_BANK_ACCT_USES_ALL CBAU,
                CE_PAYMENT_DOCUMENTS CPD
          WHERE CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
            AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
            AND CBAU.ORG_ID = L_ORG_ID
            AND NVL(CBAU.AP_USE_ENABLE_FLAG, 'N') = 'Y'
            AND CBA.CURRENCY_CODE = L_POS_INV.CURRENCY_CODE
            AND REPLACE(TRANSLATE(CBA.BANK_ACCOUNT_NAME, 'X-_', 'X'), '帐', '账') =
                TO_CHAR(L_COMPANY_CODE) || '虚拟银行应付总账中转'
            AND CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
            AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
            AND CPD.INACTIVE_DATE IS NULL;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            RAISE_ERROR('未找到有效虚拟银行账户或付款文档，期望账户=' ||
                        TO_CHAR(L_COMPANY_CODE) || '虚拟银行-应付总账中转，币种=' ||
                        L_POS_INV.CURRENCY_CODE || '，ORG_ID=' || L_ORG_ID);
            RETURN;
         WHEN TOO_MANY_ROWS THEN
            RAISE_ERROR('虚拟银行账户或付款文档存在多条，无法确定唯一账户，期望账户=' ||
                        TO_CHAR(L_COMPANY_CODE) || '虚拟银行-应付总账中转，币种=' ||
                        L_POS_INV.CURRENCY_CODE || '，ORG_ID=' || L_ORG_ID);
            RETURN;
         WHEN OTHERS THEN
            RAISE_ERROR('获取虚拟银行账户或付款文档失败，期望账户=' ||
                        TO_CHAR(L_COMPANY_CODE) || '虚拟银行-应付总账中转，币种=' ||
                        L_POS_INV.CURRENCY_CODE || '，ORG_ID=' || L_ORG_ID ||
                        '，错误：' || SQLERRM);
            RETURN;
      END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '反冲发票0金额付款取用虚拟银行账户，BANK_ACCOUNT_ID=' ||
                                                    L_BANK_ACCOUNT_ID || '，账户名=' ||
                                                    L_BANK_ACCOUNT_NAME || '，币种=' ||
                                                    L_POS_INV.CURRENCY_CODE,
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

      BEGIN
         SELECT GPS.PERIOD_NAME
           INTO L_PERIOD_NAME
           FROM GL_PERIOD_STATUSES GPS,
                FND_APPLICATION FA
          WHERE GPS.SET_OF_BOOKS_ID = L_POS_INV.SET_OF_BOOKS_ID
            AND GPS.APPLICATION_ID = FA.APPLICATION_ID
            AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
            AND GPS.CLOSING_STATUS = 'O'
            AND L_PAYMENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
      EXCEPTION
         WHEN OTHERS THEN
            RAISE_ERROR('付款日期对应的 AP 会计期间未打开，PAYMENT_DATE=' ||
                        TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') ||
                        '，SET_OF_BOOKS_ID=' || L_POS_INV.SET_OF_BOOKS_ID);
            RETURN;
      END;

      -- 7. 生成付款号、单据序列和付款头。
      SELECT AP_CHECKS_S.NEXTVAL INTO L_CHECK_ID FROM DUAL;
      SELECT CUX_AP_CHECK_NUMBER_S.NEXTVAL INTO L_CHECK_NUMBER FROM DUAL;
      SELECT IBY_PAYMENTS_ALL_S.NEXTVAL INTO L_PAYMENT_ID FROM DUAL;

      IF L_PAYMENT_DOC_CATEGORY IS NOT NULL THEN
         SELECT MAX(DOC_SEQUENCE_ID)
           INTO L_DOC_SEQUENCE_ID
           FROM FND_DOC_SEQUENCE_ASSIGNMENTS FADS
          WHERE FADS.CATEGORY_CODE = L_PAYMENT_DOC_CATEGORY
            AND NVL(FADS.SET_OF_BOOKS_ID, L_POS_INV.SET_OF_BOOKS_ID) = L_POS_INV.SET_OF_BOOKS_ID
            AND NVL(FADS.METHOD_CODE, 'M') = 'M'
            AND L_PAYMENT_DATE BETWEEN FADS.START_DATE AND NVL(FADS.END_DATE, L_PAYMENT_DATE);
      END IF;

      IF L_DOC_SEQUENCE_ID IS NOT NULL THEN
         SELECT FDS.DB_SEQUENCE_NAME
           INTO L_DOC_SEQUENCE_NAME
           FROM FND_DOCUMENT_SEQUENCES FDS
          WHERE FDS.DOC_SEQUENCE_ID = L_DOC_SEQUENCE_ID;
      END IF;

      IF L_DOC_SEQUENCE_NAME IS NOT NULL THEN
         L_SQL := 'SELECT ' || L_DOC_SEQUENCE_NAME || '.NEXTVAL FROM DUAL';
         EXECUTE IMMEDIATE L_SQL INTO L_DOC_SEQUENCE_VALUE;
      END IF;

      INSERT INTO AP_CHECKS_ALL
        (AMOUNT,
         CE_BANK_ACCT_USE_ID,
         BANK_ACCOUNT_NAME,
         CHECK_DATE,
         CHECK_ID,
         CHECK_NUMBER,
         CURRENCY_CODE,
         LAST_UPDATED_BY,
         LAST_UPDATE_DATE,
         PAYMENT_TYPE_FLAG,
         ADDRESS_LINE1,
         ADDRESS_LINE2,
         ADDRESS_LINE3,
         CHECKRUN_NAME,
         CHECK_FORMAT_ID,
         CHECK_STOCK_ID,
         CITY,
         COUNTRY,
         CREATED_BY,
         CREATION_DATE,
         LAST_UPDATE_LOGIN,
         STATUS_LOOKUP_CODE,
         VENDOR_NAME,
         VENDOR_SITE_CODE,
         EXTERNAL_BANK_ACCOUNT_ID,
         ZIP,
         BANK_ACCOUNT_NUM,
         IBAN_NUMBER,
         BANK_ACCOUNT_TYPE,
         BANK_NUM,
         EXCHANGE_RATE,
         EXCHANGE_RATE_TYPE,
         EXCHANGE_DATE,
         BASE_AMOUNT,
         CHECK_VOUCHER_NUM,
         CLEARED_AMOUNT,
         CLEARED_DATE,
         DOC_CATEGORY_CODE,
         DOC_SEQUENCE_ID,
         DOC_SEQUENCE_VALUE,
         PROVINCE,
         RELEASED_DATE,
         RELEASED_BY,
         STATE,
         STOPPED_DATE,
         STOPPED_BY,
         VOID_DATE,
         ATTRIBUTE1,
         ATTRIBUTE2,
         ATTRIBUTE3,
         ATTRIBUTE_CATEGORY,
         DESCRIPTION,
         ORG_ID,
         PAYMENT_METHOD_CODE,
         PAYMENT_PROFILE_ID,
         PAYMENT_DOCUMENT_ID,
         PARTY_ID,
         PARTY_SITE_ID,
         VENDOR_ID,
         VENDOR_SITE_ID,
         LEGAL_ENTITY_ID,
         PAYMENT_ID,
         REMIT_TO_SUPPLIER_NAME,
         REMIT_TO_SUPPLIER_ID,
         REMIT_TO_SUPPLIER_SITE,
         REMIT_TO_SUPPLIER_SITE_ID)
      VALUES
        (0,
         L_BANK_ACCT_USE_ID,
         L_BANK_ACCOUNT_NAME,
         L_PAYMENT_DATE,
         L_CHECK_ID,
         L_CHECK_NUMBER,
         L_POS_INV.CURRENCY_CODE,
         FND_GLOBAL.USER_ID,
         SYSDATE,
         'Q',
         L_POS_INV.ADDRESS_LINE1,
         L_POS_INV.ADDRESS_LINE2,
         L_POS_INV.ADDRESS_LINE3,
         'HEC反冲0付款-' || L_INVOICE_NUM,
         NULL,
         NULL,
         L_POS_INV.CITY,
         L_POS_INV.COUNTRY,
         FND_GLOBAL.USER_ID,
         SYSDATE,
         FND_GLOBAL.LOGIN_ID,
         'NEGOTIABLE',
         L_POS_INV.VENDOR_NAME,
         L_POS_INV.VENDOR_SITE_CODE,
         NULL,
         L_POS_INV.ZIP,
         L_BANK_ACCOUNT_NUM,
         NULL,
         L_BANK_ACCOUNT_TYPE,
         NULL,
         L_PAY_EXCHANGE_RATE,
         L_PAY_EXCHANGE_RATE_TYPE,
         L_PAY_EXCHANGE_DATE,
         CASE WHEN L_PAY_EXCHANGE_RATE IS NULL THEN NULL ELSE 0 END,
         NULL,
         NULL,
         NULL,
         L_PAYMENT_DOC_CATEGORY,
         L_DOC_SEQUENCE_ID,
         L_DOC_SEQUENCE_VALUE,
         L_POS_INV.PROVINCE,
         NULL,
         NULL,
         L_POS_INV.STATE,
         NULL,
         NULL,
         NULL,
         L_INVOICE_NUM,
         L_POSITIVE_INVOICE_NUM,
         TO_CHAR(L_INTERFACE_ID),
         G_CREDIT_ZERO_PAY_MARK,
         'HEC反冲发票0金额付款',
         L_ORG_ID,
         L_POS_INV.PAYMENT_METHOD_CODE,
         141,
         L_PAYMENT_DOCUMENT_ID,
         L_POS_INV.PARTY_ID,
         L_POS_INV.PARTY_SITE_ID,
         L_POS_INV.VENDOR_ID,
         L_POS_INV.VENDOR_SITE_ID,
         L_LEGAL_ENTITY_ID,
         L_PAYMENT_ID,
         L_POS_INV.VENDOR_NAME,
         L_POS_INV.VENDOR_ID,
         L_POS_INV.VENDOR_SITE_CODE,
         L_POS_INV.VENDOR_SITE_ID);

      AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY(X_CHECK_ID                    => L_CHECK_ID,
                                                   X_TRANSACTION_TYPE            => 'PAYMENT CREATED',
                                                   X_ACCOUNTING_DATE             => L_PAYMENT_DATE,
                                                   X_TRX_BANK_AMOUNT             => NULL,
                                                   X_ERRORS_BANK_AMOUNT          => NULL,
                                                   X_CHARGES_BANK_AMOUNT         => NULL,
                                                   X_BANK_CURRENCY_CODE          => NULL,
                                                   X_BANK_TO_BASE_XRATE_TYPE     => NULL,
                                                   X_BANK_TO_BASE_XRATE_DATE     => NULL,
                                                   X_BANK_TO_BASE_XRATE          => NULL,
                                                   X_TRX_PMT_AMOUNT              => 0,
                                                   X_ERRORS_PMT_AMOUNT           => NULL,
                                                   X_CHARGES_PMT_AMOUNT          => NULL,
                                                   X_PMT_CURRENCY_CODE           => L_POS_INV.CURRENCY_CODE,
                                                   X_PMT_TO_BASE_XRATE_TYPE      => L_PAY_EXCHANGE_RATE_TYPE,
                                                   X_PMT_TO_BASE_XRATE_DATE      => NVL(L_PAY_EXCHANGE_DATE, L_PAYMENT_DATE),
                                                   X_PMT_TO_BASE_XRATE           => L_PAY_EXCHANGE_RATE,
                                                   X_TRX_BASE_AMOUNT             => CASE WHEN L_PAY_EXCHANGE_RATE IS NULL THEN NULL ELSE 0 END,
                                                   X_ERRORS_BASE_AMOUNT          => NULL,
                                                   X_CHARGES_BASE_AMOUNT         => NULL,
                                                   X_MATCHED_FLAG                => NULL,
                                                   X_REV_PMT_HIST_ID             => NULL,
                                                   X_CREATION_DATE               => SYSDATE,
                                                   X_CREATED_BY                  => FND_GLOBAL.USER_ID,
                                                   X_LAST_UPDATE_DATE            => SYSDATE,
                                                   X_LAST_UPDATED_BY             => FND_GLOBAL.USER_ID,
                                                   X_LAST_UPDATE_LOGIN           => FND_GLOBAL.LOGIN_ID,
                                                   X_PROGRAM_UPDATE_DATE         => NULL,
                                                   X_PROGRAM_APPLICATION_ID      => NULL,
                                                   X_PROGRAM_ID                  => NULL,
                                                   X_REQUEST_ID                  => FND_GLOBAL.CONC_REQUEST_ID,
                                                   X_CALLING_SEQUENCE            => L_API_NAME,
                                                   X_ACCOUNTING_EVENT_ID         => NULL,
                                                   X_ORG_ID                      => L_ORG_ID,
                                                   X_INVOICE_ADJUSTMENT_EVENT_ID => NULL);

      -- 8. 写入正数发票和反冲发票全部付款计划行，更新余额后创建会计事件。
      FOR I IN 1 .. L_POS_INV_LINES.COUNT LOOP
         INSERT_INVOICE_PAYMENT(L_POS_INV_LINES(I));
      END LOOP;

      FOR I IN 1 .. L_CREDIT_INV_LINES.COUNT LOOP
         INSERT_INVOICE_PAYMENT(L_CREDIT_INV_LINES(I));
      END LOOP;
      AP_ACCOUNTING_CREDIT_ZERO_PAY(L_CHECK_ID);

      UPDATE_CREDIT_ZERO_PAY_STATUS(P_INVOICE_INTERFACE_ID => L_INTERFACE_ID,
                                    P_STATUS               => G_CREDIT_ZERO_PAY_OK,
                                    P_MSG                  => '反冲发票0金额付款创建成功，CHECK_ID=' ||
                                                              L_CHECK_ID || '，CHECK_NUMBER=' || L_CHECK_NUMBER,
                                    P_DO_COMMIT            => 'N');

      COMMIT;
      ERRBUF := '反冲发票0金额付款创建成功，CHECK_ID=' ||
                L_CHECK_ID || '，CHECK_NUMBER=' || L_CHECK_NUMBER;
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         RETCODE := '2';
         ERRBUF  := '反冲发票0金额付款处理异常，INVOICE_NUM=' ||
                    NVL(L_INVOICE_NUM, P_INVOICE_NUM) || '，错误：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' ||
                                                       DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         IF L_INTERFACE_ID IS NOT NULL THEN
            UPDATE_CREDIT_ZERO_PAY_STATUS(P_INVOICE_INTERFACE_ID => L_INTERFACE_ID,
                                          P_STATUS               => G_CREDIT_ZERO_PAY_ERR,
                                          P_MSG                  => ERRBUF,
                                          P_DO_COMMIT            => 'Y');
         END IF;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_CREDIT_ZERO_PAYMENT;


END CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG;
/
