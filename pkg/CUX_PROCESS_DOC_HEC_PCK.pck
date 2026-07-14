CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_PCK" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PCK
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 接收后的 ERP 单据，并调用 EBS 标准 API 生成业务单据
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06  echizen_hua      Created
   *     V2.0     2026-05-28  vinsion          新增 PROCESS_PREPAY_UNAPPLY 取消核销方法，调用 AP_PREPAY_PKG.UNAPPLY_PREPAY
   *===============================================================*/

   /*===============================================================
   *    Program Name:   PROCESS_REIMB_INVOICE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 应付发票中间表数据，生成并验证 AP 发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_BATCH_NAME                   AP 发票批名
                        P_GROUP_ID                     HEC 接收批/组标识
                        P_INVOICE_NUM                  发票号码，传入时只处理单张发票
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06   echizen_hua     Creation
     ===============================================================*/
   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                   RETCODE      OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                   P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID   IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_INVOICE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 预付款发票中间表数据，生成并验证 AP 预付款发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_BATCH_NAME                   AP 发票批名
                        P_EMS_NAME                     EMS/HEC 用户名，可为空
                        P_CHECK_REQUEST_NUMBER         付款申请编号，传入时只处理单张预付款单据
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06   echizen_hua     Creation
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME   IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_APPLY
   *    Author      :   echizen_hua
   *    Date        :   2026-05-07
   *    Purpose     :   处理 HEC 发票核销中间表数据，将 AP 标准发票与预付款发票核销
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_APPLY_NUM                    标准发票号码/APPLY_NUM，传入时只处理单张发票核销
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-07   echizen_hua     参考 CUX_EMS_AP_INTERFACE_PKG.PREPAY_APPLY_MAIN 迁移
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                  RETCODE      OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                  P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   PROCESS_PAYMENT_SCHEDULE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-07
   *    Purpose     :   处理 HEC 付款计划中间表数据，创建或更新 AP 付款计划
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_INVOICE_NUM                  AP 发票号码，可为空
                        P_USER                         EMS/HEC 用户标识，可为空
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-07   echizen_hua     参考 CUX_AP_PAYMENT_SCHEDULE_PKG.MAIN 迁移
     ===============================================================*/
   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF       OUT NOCOPY VARCHAR2,
                                       RETCODE      OUT NOCOPY VARCHAR2,
                                       P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                       P_USER        IN VARCHAR2 DEFAULT NULL,
                                       P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N',
                                       P_MAX_ROWS    IN NUMBER DEFAULT NULL);

   /*===============================================================
   *    Program Name:   PROCESS_PAYMENT_SCHEDULE_CP
   *    Author      :   echizen_hua
   *    Date        :   2026-05-08
   *    Purpose     :   EBS 并发程序专用入口，规范化 SRS 空参数后调用付款计划处理主入口
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_INVOICE_NUM                  AP 发票号码，可为空
                        P_USER                         EMS/HEC 用户标识，可为空
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-08   echizen_hua     处理 EBS SRS CHR(0) 空参数传递
     ===============================================================*/
   PROCEDURE PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF       OUT NOCOPY VARCHAR2,
                                          RETCODE      OUT NOCOPY VARCHAR2,
                                          P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                          P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                          P_USER        IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   SYNC_PAYMENT_CONFIRM
   *    Author      :   vinsion
   *    Date        :   2026-05-21
   *    Purpose     :   查询ERP已实际付款但HEC未确认的数据，封装JSON后调用中台付款确认接口
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-21   vinsion     Creation
     ===============================================================*/
   -- vinsion@2026-06-02 新增参数：P_BUSINESS_CODE 业务单据号，为空全查询
   PROCEDURE SYNC_PAYMENT_CONFIRM(ERRBUF           OUT NOCOPY VARCHAR2,
                                  RETCODE          OUT NOCOPY VARCHAR2,
                                  P_BUSINESS_CODE  IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_UNAPPLY
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   处理 HEC 预付款取消核销中间表数据，调用 EBS 标准 API 取消预付款核销
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_APPLY_NUM                    标准发票号码，传入时只处理单张取消核销
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                     RETCODE      OUT NOCOPY VARCHAR2,
                                     P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                     P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL);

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
   ===============================================================*/
   PROCEDURE PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL);

   -- vinsion@2026-05-28 新增：取消核销内部辅助方法声明
   PROCEDURE FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                         X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                         X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                         P_COMPANY_CODE  IN NUMBER,
                                         P_APPLY_NUM     IN VARCHAR2,
                                         P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N');

   PROCEDURE RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                          P_RELEASE_MSG  IN VARCHAR2);

   PROCEDURE UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                           P_RETURN_STA  IN VARCHAR2,
                                           P_RETURN_CODE IN VARCHAR2,
                                           P_RETURN_MES  IN VARCHAR2,
                                           P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                           P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                           P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y');

END CUX_PROCESS_DOC_HEC_PCK;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_PCK" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PCK
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 接收后的 ERP 单据，并调用 EBS 标准 API 生成业务单据
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06  echizen_hua      Created
   *===============================================================*/

   G_PKG_NAME         CONSTANT VARCHAR2(30) := 'CUX_PROCESS_DOC_HEC_PCK';
   -- vinsion@2026-05-22 新增：REQUEST_ID 常量，用于接口日志记录
   G_REQUEST_ID       CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DOC_SOURCE       CONSTANT VARCHAR2(30) := 'N_HEC';
   G_AP_IMPORT_SOURCE CONSTANT VARCHAR2(80) := 'CUX_EMS_INVOICE';

   G_STATUS_NEW             CONSTANT VARCHAR2(30) := 'NEW';
   G_STATUS_COMPLETE        CONSTANT VARCHAR2(30) := 'COMPLETE';
   G_STATUS_ERROR           CONSTANT VARCHAR2(30) := 'ERROR';
   G_STATUS_IMPORT_SUCCESS  CONSTANT VARCHAR2(30) := 'IMPORT_SUCCESS';
   G_STATUS_VALIDATE_FAILED CONSTANT VARCHAR2(30) := 'VALIDATE_FAILED';
   G_CREDIT_ZERO_PAY_MARK   CONSTANT VARCHAR2(30) := 'CUX_HEC_CREDIT_ZERO_PAYMENT';
   G_CREDIT_ZERO_PAY_OK     CONSTANT VARCHAR2(30) := 'SUCCESS';
   G_CREDIT_ZERO_PAY_ERR    CONSTANT VARCHAR2(30) := 'ERROR';
   G_PAY_STATUS_UNPROCESS        CONSTANT VARCHAR2(30) := G_STATUS_NEW;
   G_PAY_STATUS_SUCCESS          CONSTANT VARCHAR2(30) := 'COMPLETED';
   G_PAY_STATUS_FAILED           CONSTANT VARCHAR2(30) := G_STATUS_ERROR;
   G_PAY_STATUS_LEGACY_UNPROCESS CONSTANT VARCHAR2(30) := 'UNPROCESS';
   G_PAY_STATUS_LEGACY_SUCCESS   CONSTANT VARCHAR2(30) := 'SUCCESS';
   G_PAY_STATUS_LEGACY_FAILED    CONSTANT VARCHAR2(30) := 'FAILED';

   G_FK_PROXY_CODE  CONSTANT VARCHAR2(20) := 'N_HEC';
   G_PS_PROXY_CODE  CONSTANT VARCHAR2(20) := 'PS';
   G_RMA_PROXY_CODE CONSTANT VARCHAR2(20) := 'OM_RMA';

   /*===============================================================
   *    V1.5 2026-05-19 echizen_hua
   *    PO 接收匹配候选记录类型：
   *      在 PROCESS_ONE_REIMB_INVOICE 步骤 12 内，
   *      用 GET_PO_RECEIPT_LINES 一次性收集候选 RCV_TRANSACTIONS，
   *      再由调用方按 MATCHING_BASIS（QTY/AMOUNT）分支取数，
   *      避免对同一接收事务多次 SQL 往返。
   *===============================================================*/
   TYPE T_RECEIPT_LINE_REC IS RECORD(
      RCV_TRANSACTION_ID    NUMBER,
      PO_HEADER_ID          NUMBER,
      PO_LINE_ID            NUMBER,
      PO_LINE_LOCATION_ID   NUMBER,
      PO_RELEASE_ID         NUMBER,
      RECEIPT_REQUIRED_FLAG VARCHAR2(1),
      MATCHING_BASIS        VARCHAR2(30),
      RT_AMOUNT             NUMBER,
      RT_AMOUNT_BILLED      NUMBER,
      RECEIPT_NUMBER        VARCHAR2(30),
      SHIP_TO_LOCATION_ID   NUMBER,
      INVENTORY_ITEM_ID     NUMBER,
      ITEM_DESCRIPTION      VARCHAR2(240),
      UNIT_PRICE            NUMBER);

   TYPE T_RECEIPT_LINE_TBL IS TABLE OF T_RECEIPT_LINE_REC INDEX BY PLS_INTEGER;


   /*============================================================================
   Procedure :  CLEAR_AP_BATCH_CONTROL
   Purpose   :  安全清空 AP 批控制数量/金额；仅允许当前批次全部为 HEC 导入来源时执行，
               避免同 OU/同批名混入其他来源发票时误影响 AP_BATCHES_ALL。
               V1.0 2026-05-09 echizen_hua: 将原分散 UPDATE AP_BATCHES_ALL 收敛为统一校验入口。
   ==============================================================================*/
   PROCEDURE CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    IN VARCHAR2,
                                    P_ORG_ID        IN NUMBER,
                                    P_BATCH_ID      IN NUMBER DEFAULT NULL,
                                    P_MODULE        IN VARCHAR2,
                                    X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                    X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_TOTAL_COUNT   NUMBER := 0;
      L_SOURCE_COUNT  NUMBER := 0;
      L_BATCH_COUNT   NUMBER := 0;
   -- CLEAR_AP_BATCH_CONTROL 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      IF P_BATCH_ID IS NULL AND P_BATCH_NAME IS NULL THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => 'AP 批 ID 和批名均为空，跳过批控制清空，ORG_ID=' || P_ORG_ID, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      SELECT COUNT(1)
        INTO L_BATCH_COUNT
        FROM AP.AP_BATCHES_ALL AB
       WHERE ((P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID) OR
             (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND
              AB.ORG_ID = P_ORG_ID));

      -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
      SELECT COUNT(1),
             SUM(CASE
                    WHEN AIA.SOURCE = G_AP_IMPORT_SOURCE THEN
                     1
                    ELSE
                     0
                 END)
        INTO L_TOTAL_COUNT,
             L_SOURCE_COUNT
        FROM AP.AP_INVOICES_ALL AIA
       WHERE AIA.BATCH_ID IN
             (SELECT AB.BATCH_ID
                FROM AP.AP_BATCHES_ALL AB
               WHERE ((P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID) OR
                     (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND
                      AB.ORG_ID = P_ORG_ID)));

      L_SOURCE_COUNT := NVL(L_SOURCE_COUNT, 0);

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '准备清空 AP 批控制，BATCH_NAME=' || P_BATCH_NAME ||
              '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
              '，ORG_ID=' || P_ORG_ID ||
              '，批记录数=' || L_BATCH_COUNT ||
              '，批内发票数=' || L_TOTAL_COUNT ||
              '，HEC来源发票数=' || L_SOURCE_COUNT, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_TOTAL_COUNT > 0 AND L_TOTAL_COUNT <> L_SOURCE_COUNT THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := 'AP批控制清空被阻止：批名=' || P_BATCH_NAME ||
                            '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
                            '，ORG_ID=' || P_ORG_ID ||
                            ' 下存在非 ' || G_AP_IMPORT_SOURCE ||
                            ' 来源发票，批内发票数=' || L_TOTAL_COUNT ||
                            '，HEC来源发票数=' || L_SOURCE_COUNT;
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      UPDATE AP.AP_BATCHES_ALL AB
         SET AB.CONTROL_INVOICE_COUNT = NULL,
             AB.CONTROL_INVOICE_TOTAL = NULL
       WHERE ((P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID) OR
             (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND
              AB.ORG_ID = P_ORG_ID));

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => 'AP 批控制清空完成，BATCH_NAME=' || P_BATCH_NAME ||
              '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
              '，ORG_ID=' || P_ORG_ID ||
              '，更新行数=' || SQL%ROWCOUNT, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '清空 AP 批控制失败，BATCH_NAME=' || P_BATCH_NAME ||
                            '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
                            '，ORG_ID=' || P_ORG_ID ||
                            '，错误：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' ||
                 DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
   END CLEAR_AP_BATCH_CONTROL;

   FUNCTION GET_REIMB_LOCK_REQUEST_ID RETURN NUMBER;

   FUNCTION GET_PREPAY_LOCK_REQUEST_ID RETURN NUMBER;

   FUNCTION GET_PREPAY_APPLY_LOCK_REQUEST_ID RETURN NUMBER;

   FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2,
                        X_ERROR_MSG OUT NOCOPY VARCHAR2) RETURN NUMBER;

   PROCEDURE FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                      X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                      X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                      P_COMPANY_CODE  IN NUMBER,
                                      P_APPLY_NUM     IN VARCHAR2,
                                      P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N');

   PROCEDURE RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2);

   PROCEDURE LOG_PAY_SCHEDULE_DML(P_ACTION      IN VARCHAR2,
                                  P_INVOICE_ID  IN NUMBER,
                                  P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                  P_AMOUNT      IN NUMBER DEFAULT NULL,
                                  P_CONTEXT     IN VARCHAR2 DEFAULT NULL);

   PROCEDURE BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      IN VARCHAR2,
                                            P_CONTEXT     IN VARCHAR2,
                                            P_INVOICE_ID  IN NUMBER,
                                            P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                            P_AMOUNT      IN NUMBER DEFAULT NULL,
                                            P_SNAPSHOT_STAGE IN VARCHAR2 DEFAULT 'BEFORE');

   PROCEDURE CREATE_PAY_SCHEDULE(X_RETURN_STATUS   OUT VARCHAR2,
                                 X_RETURN_MSG      OUT VARCHAR2,
                                 X_ERR_COUNT       OUT NUMBER,
                                 P_ORG_ID          IN NUMBER,
                                 P_INVOICE_NUM     IN VARCHAR2,
                                 P_USER            IN VARCHAR2 DEFAULT NULL,
                                 P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                 P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL);

   PROCEDURE PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                                            X_RETURN_MSG    OUT VARCHAR2,
                                            X_ERR_COUNT     OUT NUMBER,
                                            P_COMPANY_CODE  IN NUMBER,
                                            P_ORG_ID        IN NUMBER,
                                            P_INVOICE_NUM   IN VARCHAR2,
                                            P_USER          IN VARCHAR2 DEFAULT NULL,
                                            P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL);

   PROCEDURE VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       IN VARCHAR2,
                                              P_DOC_TYPE      IN VARCHAR2,
                                              X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                              X_MSG_DATA      OUT NOCOPY VARCHAR2);


   /*============================================================================
   Procedure :  INIT_AP_RESP_CONTEXT
   Purpose   :  按业务实体初始化 AP 应付超级用户职责上下文，保证后续 AP 标准接口
                使用正确的 EBS USER/RESP/MO 环境。
               V1.0 2026-05-06 echizen_hua: 新增 HEC 应付发票处理前的 EBS 职责初始化。
   ==============================================================================*/
   PROCEDURE INIT_AP_RESP_CONTEXT(P_ORG_ID        IN NUMBER,
                                  X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                  X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'INIT_AP_RESP_CONTEXT';
      L_COMPANY_CODE    HR_OPERATING_UNITS.SHORT_CODE%TYPE;
      L_RESP_ID         NUMBER;
      L_APPLICATION_ID  NUMBER;
      L_USER_ID         NUMBER := FND_GLOBAL.USER_ID;
      L_USER_NAME       FND_USER.USER_NAME%TYPE := 'SYS_YW';
   -- INIT_AP_RESP_CONTEXT 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始初始化 AP 职责上下文，P_ORG_ID=' || P_ORG_ID ||
              '，当前 USER_ID=' || L_USER_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 根据并发请求传入的 OU 获取公司代码，后续按公司代码拼接 AP 超级用户职责。
      BEGIN
         SELECT HOU.SHORT_CODE
           INTO L_COMPANY_CODE
           FROM HR_OPERATING_UNITS HOU
          WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA      := '根据 ORG_ID 获取公司代码失败，ORG_ID=' ||
                               P_ORG_ID || '，错误：' || SQLERRM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END;

      -- 2. 参考原 EMS/OM 包职责初始化规则，按「公司代码_AP_应付超级用户」定位 AP 职责。
      BEGIN
         SELECT FRV.RESPONSIBILITY_ID,
                FRV.APPLICATION_ID
           INTO L_RESP_ID,
                L_APPLICATION_ID
           FROM FND_RESPONSIBILITY_VL FRV
          WHERE FRV.RESPONSIBILITY_NAME =
                L_COMPANY_CODE || '_AP_应付超级用户';
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA      := '获取 AP 职责失败，职责名称=' ||
                               L_COMPANY_CODE || '_AP_应付超级用户，错误：' ||
                               SQLERRM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END;

      -- 3. 并发请求一般已有 EBS 用户上下文；本地或脚本调用时使用 SYS_YW/SYSADMIN 兜底初始化。
      IF NVL(L_USER_ID, -1) = -1 THEN
         BEGIN
            SELECT FU.USER_ID
              INTO L_USER_ID
              FROM FND_USER FU
             WHERE FU.USER_NAME = L_USER_NAME;
         EXCEPTION
            WHEN OTHERS THEN
               L_USER_ID := 0;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '当前 USER_ID 为空，且未找到用户 ' || L_USER_NAME ||
                       '，使用 SYSADMIN USER_ID=0 初始化', P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END IF;

      -- V1.1 2026-05-07 echizen_hua: 初始化 EBS 应用职责、MOAC 和单 OU 策略上下文，
      -- 保证 AP 标准接口及多组织视图均按当前单据业务实体处理。
      FND_GLOBAL.APPS_INITIALIZE(USER_ID      => L_USER_ID,
                                 RESP_ID      => L_RESP_ID,
                                 RESP_APPL_ID => L_APPLICATION_ID);
      MO_GLOBAL.INIT('M');
      MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => 'AP 职责上下文初始化完成，COMPANY_CODE=' || L_COMPANY_CODE ||
              '，RESP_ID=' || L_RESP_ID ||
              '，RESP_APPL_ID=' || L_APPLICATION_ID ||
              '，USER_ID=' || L_USER_ID ||
              '，POLICY_ORG_ID=' || P_ORG_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '初始化 AP 职责上下文异常，错误：' || SQLERRM ||
                            '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END INIT_AP_RESP_CONTEXT;

   /*===============================================================
     Program Name:   GET_USER_ID
     Author      :   echizen_hua
     Created     :   2026-07-02
     Purpose     :   根据费控用户编码获取 EBS 用户 ID
     Parameters  :
                  in     P_USER_CODE -- 费控用户编码
                  out    X_ERROR_MSG -- 未匹配或多匹配时的错误原因
     Return      :   FND_USER.USER_ID，未唯一匹配当前有效用户时返回 NULL
     Description :   按 PER_ALL_PEOPLE_F.ATTRIBUTE2 定位人员，再按
                     FND_USER.EMPLOYEE_ID 获取当前有效用户 ID，供 AP
                     接口 CREATED_BY 字段使用。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-02   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2,
                        X_ERROR_MSG OUT NOCOPY VARCHAR2) RETURN NUMBER IS
      L_EMPLOYEE_ID NUMBER;
      L_USER_ID     NUMBER;
      L_USER_COUNT  NUMBER;
      L_USER_LIST   VARCHAR2(1000);
   BEGIN
      X_ERROR_MSG := NULL;

      -- 1. 按费控用户编码查找当前有效人员，未匹配时返回 NULL。
      BEGIN
         SELECT PPF.PERSON_ID
           INTO L_EMPLOYEE_ID
           FROM PER_ALL_PEOPLE_F PPF
          WHERE PPF.ATTRIBUTE2 = P_USER_CODE
            AND SYSDATE BETWEEN NVL(PPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                NVL(PPF.EFFECTIVE_END_DATE, SYSDATE + 1);
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            X_ERROR_MSG := '费控用户编码未匹配当前有效人员，USER_CODE=' || P_USER_CODE;
            RETURN NULL;
         WHEN TOO_MANY_ROWS THEN
            X_ERROR_MSG := '费控用户编码匹配多个当前有效人员，USER_CODE=' || P_USER_CODE;
            RETURN NULL;
         WHEN OTHERS THEN
            X_ERROR_MSG := '费控用户编码匹配人员异常，USER_CODE=' || P_USER_CODE ||
                           '，错误：' || SQLCODE || SQLERRM;
            RETURN NULL;
      END;

      -- 2. 按人员 ID 只获取当前有效 EBS 用户，避免历史失效用户造成多匹配。
      IF L_EMPLOYEE_ID IS NOT NULL THEN
         SELECT COUNT(*), SUBSTR(LISTAGG(FU.USER_NAME, ',') WITHIN GROUP(ORDER BY FU.USER_NAME), 1, 1000)
           INTO L_USER_COUNT, L_USER_LIST
           FROM FND_USER FU
          WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID
            AND SYSDATE BETWEEN NVL(FU.START_DATE, SYSDATE - 1) AND
                NVL(FU.END_DATE, SYSDATE + 1);

         IF L_USER_COUNT = 1 THEN
            SELECT FU.USER_ID
              INTO L_USER_ID
              FROM FND_USER FU
             WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID
               AND SYSDATE BETWEEN NVL(FU.START_DATE, SYSDATE - 1) AND
                   NVL(FU.END_DATE, SYSDATE + 1);
            RETURN L_USER_ID;
         ELSIF L_USER_COUNT > 1 THEN
            X_ERROR_MSG := '费控用户编码匹配多个当前有效 EBS 用户，USER_CODE=' ||
                           P_USER_CODE || '，PERSON_ID=' || L_EMPLOYEE_ID ||
                           '，USER_NAME=' || L_USER_LIST;
            RETURN NULL;
         ELSE
            SELECT COUNT(*), SUBSTR(LISTAGG(FU.USER_NAME, ',') WITHIN GROUP(ORDER BY FU.USER_NAME), 1, 1000)
              INTO L_USER_COUNT, L_USER_LIST
              FROM FND_USER FU
             WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID;

            IF L_USER_COUNT > 1 THEN
               X_ERROR_MSG := '费控用户编码匹配多个 EBS 用户但没有当前有效用户，USER_CODE=' ||
                              P_USER_CODE || '，PERSON_ID=' || L_EMPLOYEE_ID ||
                              '，USER_NAME=' || L_USER_LIST;
            ELSE
               X_ERROR_MSG := '费控用户编码未匹配当前有效 EBS 用户，USER_CODE=' ||
                              P_USER_CODE || '，PERSON_ID=' || L_EMPLOYEE_ID;
            END IF;
            RETURN NULL;
         END IF;
      END IF;
   END GET_USER_ID;

   /*============================================================================
   Function  :  GET_ERROR_MSG
   Purpose   :  获取 AP 开放接口导入失败原因，包含头表和行表拒绝原因
   ==============================================================================*/
   FUNCTION GET_ERROR_MSG(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2 IS
      L_ERROR_MSG VARCHAR2(4000);

      -- 发票头拒绝原因：AP 导入失败时优先取中文 Lookup 描述，取不到则保留原拒绝代码。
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

      -- 发票行拒绝原因：按 AP_INVOICE_LINES_INTERFACE 行表关联拒绝表，补充头表之外的明细错误。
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
            AND B.INVOICE_ID = P_INVOICE_ID;
   BEGIN
      -- 初始化错误文本，后续按头/行两类拒绝原因拼接成并发日志可读信息。
      L_ERROR_MSG := NULL;

      -- 先拼接发票头导入错误，首次命中时增加分类前缀。
      FOR REC_HEAD IN CUR_INTERFACE_HEAD LOOP
         IF CUR_INTERFACE_HEAD%ROWCOUNT = 1 THEN
            L_ERROR_MSG := ' 发票头信息:';
         END IF;
         L_ERROR_MSG := L_ERROR_MSG || REC_HEAD.ERR_MSG;
      END LOOP;

      -- 再拼接发票行导入错误，便于定位具体行级科目、金额或税务校验失败。
      FOR REC_LINE IN CUR_INTERFACE_LINE LOOP
         IF CUR_INTERFACE_LINE%ROWCOUNT = 1 THEN
            L_ERROR_MSG := L_ERROR_MSG || ' 发票行信息:';
         END IF;
         L_ERROR_MSG := L_ERROR_MSG || REC_LINE.ERR_MSG;
      END LOOP;

      -- 限制返回长度，避免中间表 INT_MES 字段或并发输出因 AP 拒绝信息过长被截断报错。
      RETURN SUBSTRB(L_ERROR_MSG, 1, 1000);
   END GET_ERROR_MSG;

   /*============================================================================
   Procedure :  GET_VENDOR_INFO
   Purpose   :  按员工编号和 OU 获取员工供应商及地点
   ==============================================================================*/
   PROCEDURE GET_VENDOR_INFO(X_VENDOR_ID      OUT NUMBER,
                             X_VENDOR_SITE_ID OUT NUMBER,
                             P_EMPLOYEE_NO    IN VARCHAR2,
                             P_ORG_ID         IN NUMBER) IS
   -- GET_VENDOR_INFO 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始获取员工供应商信息，EMPLOYEE_NO=' || P_EMPLOYEE_NO ||
              '，ORG_ID=' || P_ORG_ID, P_MODULE => 'GET_VENDOR_INFO', P_PACKAGE_NAME => G_PKG_NAME);

      SELECT PVS.VENDOR_ID,
             PVS.VENDOR_SITE_ID
        INTO X_VENDOR_ID,
             X_VENDOR_SITE_ID
        FROM PER_ALL_PEOPLE_F PPF,
             PO_VENDORS PV,
             PO_VENDOR_SITES_ALL PVS
       WHERE PPF.ATTRIBUTE2 = P_EMPLOYEE_NO
         AND PPF.PERSON_ID = PV.EMPLOYEE_ID
         AND PV.VENDOR_TYPE_LOOKUP_CODE = 'EMPLOYEE'
         AND PV.VENDOR_ID = PVS.VENDOR_ID
          AND PVS.ORG_ID = P_ORG_ID
          AND SYSDATE BETWEEN NVL(PPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
              NVL(PPF.EFFECTIVE_END_DATE, SYSDATE + 1)
          AND SYSDATE BETWEEN PV.START_DATE_ACTIVE AND
              NVL(PV.END_DATE_ACTIVE, SYSDATE + 1)
          /**
           * @Description
              v1.1 2026-05-07 16:10:00 修正供应商地点失效判断；
                                      原逻辑会将未来失效的地点误判为无效，导致员工供应商取值失败。
           * @Author echizen_hua
           * @Date 2026-05-07 16:10:00
           **/
          AND (PVS.INACTIVE_DATE IS NULL OR PVS.INACTIVE_DATE > SYSDATE);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '获取员工供应商信息成功，VENDOR_ID=' || X_VENDOR_ID ||
              '，VENDOR_SITE_ID=' || X_VENDOR_SITE_ID, P_MODULE => 'GET_VENDOR_INFO', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '获取员工供应商信息失败，EMPLOYEE_NO=' || P_EMPLOYEE_NO ||
                 '，ORG_ID=' || P_ORG_ID ||
                 '，错误：' || SQLCODE || SQLERRM, P_MODULE => 'GET_VENDOR_INFO', P_PACKAGE_NAME => G_PKG_NAME);
         X_VENDOR_ID      := NULL;
         X_VENDOR_SITE_ID := NULL;
   END GET_VENDOR_INFO;

   /*===============================================================
     Program Name:   VALIDATE_PAYMENT_SCHEDULE_EXISTS
     Author      :   echizen_hua
     Created     :   2026-06-17
     Purpose     :   校验发票生成前付款计划是否已传入
     Parameters  :
                  in     P_BIZ_NUM       -- 业务单据号
                  in     P_DOC_TYPE      -- 单据类型
                  out    X_RETURN_STATUS -- 返回状态
                  out    X_MSG_DATA      -- 返回消息
     Return      :   无
     Description :   生成应付发票和预付发票前，必须存在对应
                     CUX_PAYMENT_SCHEDULES.UPDATE_FLAG='N' 的付款计划，
                     否则阻断 AP 标准发票生成。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-17   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       IN VARCHAR2,
                                              P_DOC_TYPE      IN VARCHAR2,
                                              X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                              X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_PAY_SCHEDULE_COUNT NUMBER := 0;
   BEGIN
      -- 1. 初始化返回值并记录校验入口，便于从并发日志追踪阻断原因。
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '校验付款计划是否已传入，DOC_TYPE=' ||
              P_DOC_TYPE || '，BIZ_NUM=' || NVL(P_BIZ_NUM, 'NULL') ||
              '，UPDATE_FLAG=N', P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);

      -- 2. 单据号为空时无法与付款计划建立关联，直接阻断标准发票生成。
      IF P_BIZ_NUM IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '单据号为空，无法校验付款计划，不允许生成标准发票。';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA,
                 P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 3. 按业务单据号校验是否已收到待处理付款计划，UPDATE_FLAG='N' 表示本轮可创建付款计划。
      SELECT COUNT(1)
        INTO L_PAY_SCHEDULE_COUNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_BIZ_NUM
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.UPDATE_FLAG = 'N';

      -- 4. 未收到付款计划时阻断发票生成，避免标准发票先生成后付款计划缺失或重复请求。
      IF L_PAY_SCHEDULE_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '付款计划未传入，不允许生成标准发票，单据号=' ||
                            P_BIZ_NUM || '，UPDATE_FLAG=N';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA,
                 P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 5. 校验通过，仅记录匹配数量，不修改付款计划状态。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款计划校验通过，DOC_TYPE=' ||
              P_DOC_TYPE || '，BIZ_NUM=' || P_BIZ_NUM ||
              '，匹配数量=' || L_PAY_SCHEDULE_COUNT,
              P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 6. 校验 SQL 异常按业务错误返回，避免异常绕过头表状态回写。
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := SUBSTRB('校验付款计划异常，单据号=' || NVL(P_BIZ_NUM, 'NULL') ||
                                    '，错误：' || SQLCODE || SQLERRM, 1, 1000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' ||
                 DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                 P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
   END VALIDATE_PAYMENT_SCHEDULE_EXISTS;

   /*============================================================================
   Procedure :  UPDATE_INVOICE_STATUS
   Purpose   :  统一回写 HEC 应付发票头处理状态，状态范围为 NEW/COMPLETE/ERROR
               V1.1 2026-05-06 echizen_hua: 只回写业务处理结果和请求 ID，锁释放统一由专用方法处理
               V1.2 2026-05-07 echizen_hua: 支持按当前锁请求 ID 防御性回写，避免并发场景误更新非本请求记录
               V1.3 2026-05-09 echizen_hua: 增加 P_DO_COMMIT 显式事务开关，默认兼容历史提交语义
   ==============================================================================*/
   PROCEDURE UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID IN NUMBER,
                                   P_RETURN_STA           IN VARCHAR2,
                                   P_RETURN_CODE          IN VARCHAR2,
                                   P_RETURN_MES           IN VARCHAR2,
                                   P_LOCK_REQUEST_ID      IN NUMBER DEFAULT NULL,
                                   P_DO_COMMIT            IN VARCHAR2 DEFAULT 'Y') IS
      -- V1.2 2026-05-06 echizen_hua: 使用局部变量承接当前请求 ID，避免 SQL 语句直接调用本地函数。
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_REIMB_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写应付发票处理中间表状态，INVOICE_INTERFACE_ID=' ||
              P_INVOICE_INTERFACE_ID || '，状态=' || P_RETURN_STA ||
              '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'REIMB_INVOICE',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_INVOICE_STATUS');

      -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
      UPDATE CUX_REIMB_INVOICE_H
         SET INT_STATUS       = P_RETURN_STA,
             INT_MES          = SUBSTRB(P_RETURN_MES, 1, 500),
             INT_CODE         = P_RETURN_CODE,
             REQUEST_ID       = L_REQUEST_ID,
             LAST_UPDATE_DATE = SYSDATE,
             LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
             LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
       WHERE INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (OBJECT_VERSION_NUMBER = 2 AND REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID, P_MODULE => 'UPDATE_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INVOICE_INTERFACE_ID=' ||
                 P_INVOICE_INTERFACE_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => P_RETURN_MES, P_PACKAGE_NAME => G_PKG_NAME);
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_INVOICE_STATUS',
                       P_REASON => '应付发票状态回写');
      END IF;
   END UPDATE_INVOICE_STATUS;

   /*============================================================================
   Procedure :  UPDATE_PREPAY_INVOICE_STATUS
   Purpose   :  统一回写 HEC 预付款发票头处理状态，状态范围为 NEW/COMPLETE/ERROR
               V1.1 2026-05-07 echizen_hua: 支持按当前锁请求 ID 防御性回写，避免并发场景误更新非本请求记录
               V1.2 2026-05-09 echizen_hua: 增加 P_DO_COMMIT 显式事务开关，默认兼容历史提交语义
   ==============================================================================*/
   PROCEDURE UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID IN NUMBER,
                                          P_RETURN_STA       IN VARCHAR2,
                                          P_RETURN_CODE      IN VARCHAR2,
                                          P_RETURN_MES       IN VARCHAR2,
                                          P_LOCK_REQUEST_ID  IN NUMBER DEFAULT NULL,
                                          P_DO_COMMIT        IN VARCHAR2 DEFAULT 'Y') IS
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   -- UPDATE_PREPAY_INVOICE_STATUS 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写预付款发票处理中间表状态，CHECK_REQUEST_ID=' ||
              P_CHECK_REQUEST_ID || '，状态=' || P_RETURN_STA ||
              '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_INVOICE',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS');

      -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
      UPDATE CUX_CHECKS_REQUEST_H
         SET INT_STATUS       = P_RETURN_STA,
             INT_MES          = SUBSTRB(P_RETURN_MES, 1, 1000),
             INT_CODE         = P_RETURN_CODE,
             REQUEST_ID       = L_REQUEST_ID,
             LAST_UPDATE_DATE = SYSDATE,
             LAST_UPDATED_BY  = FND_GLOBAL.USER_ID
       WHERE CHECK_REQUEST_ID = P_CHECK_REQUEST_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (OBJECT_VERSION_NUMBER = 2 AND REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，CHECK_REQUEST_ID=' || P_CHECK_REQUEST_ID, P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；CHECK_REQUEST_ID=' ||
                 P_CHECK_REQUEST_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 输出本次状态回写消息到并发日志，确保错误原因不只保存在接口表。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => P_RETURN_MES, P_PACKAGE_NAME => G_PKG_NAME);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS',
                       P_REASON => '预付款发票状态回写');
      END IF;
   END UPDATE_PREPAY_INVOICE_STATUS;

   /*============================================================================
   Procedure :  UPDATE_PREPAY_APPLY_STATUS
   Purpose   :  统一回写 HEC 发票核销处理中间表状态，状态范围为 NEW/COMPLETE/ERROR
               V1.1 2026-05-07 echizen_hua: 支持按当前锁请求 ID 防御性回写，避免并发场景误更新非本请求记录
               V1.2 2026-05-09 echizen_hua: 增加 P_DO_COMMIT 显式事务开关，默认兼容历史提交语义
   ==============================================================================*/
   PROCEDURE UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                        P_RETURN_STA  IN VARCHAR2,
                                        P_RETURN_CODE IN VARCHAR2,
                                        P_RETURN_MES  IN VARCHAR2,
                                        P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                        P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                        P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_APPLY_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   -- UPDATE_PREPAY_APPLY_STATUS 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写发票核销处理中间表状态，INTERFACE_ID=' || P_INTERFACE_ID ||
              '，状态=' || P_RETURN_STA || '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_APPLY',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS');

      UPDATE CUX_ERP_PREPAY_NUM_APPLY A
         SET A.INT_STATUS       = P_RETURN_STA,
             A.INT_MES          = SUBSTRB(P_RETURN_MES, 1, 1000),
             A.INT_CODE         = P_RETURN_CODE,
             A.REQUEST_ID       = L_REQUEST_ID,
             A.LAST_UPDATE_DATE = SYSDATE,
             A.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID,
             A.PREPAY_NUM       = NVL(P_PREPAY_NUM, A.PREPAY_NUM)
       WHERE A.INTERFACE_ID = P_INTERFACE_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (A.OBJECT_VERSION_NUMBER = 2 AND A.REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票核销状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，INTERFACE_ID=' || P_INTERFACE_ID, P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票核销状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INTERFACE_ID=' ||
                 P_INTERFACE_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS',
                       P_REASON => '预付款核销状态回写');
      END IF;
   END UPDATE_PREPAY_APPLY_STATUS;

   /*============================================================================
   Procedure :  GET_PREPAY_REMAIN
   Purpose   :  获取预付款发票或标准发票的剩余可核销金额
   ==============================================================================*/
   PROCEDURE GET_PREPAY_REMAIN(RETCODE      OUT NUMBER,
                               ERRBUF       OUT VARCHAR2,
                               P_INVOICE_ID IN NUMBER,
                               P_TYPE       IN VARCHAR2,
                               P_REMAIN     OUT NUMBER) IS
   -- GET_PREPAY_REMAIN 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := 3;
      ERRBUF  := 'false';

      -- P_TYPE=PRE 时计算预付款发票剩余可核销金额：发票金额减已核销金额。
      IF P_TYPE = 'PRE' THEN
         SELECT NVL(SUM(NVL(T.INVOICE_AMOUNT, 0) - NVL(T.APPLY_AMOUNT, 0)), 0)
           INTO P_REMAIN
           FROM (SELECT T1_AI.INVOICE_ID,
                        T1_AI.INVOICE_NUM,
                        T1_AI.INVOICE_AMOUNT,
                        0 APPLY_AMOUNT,
                        T1_AI.VENDOR_ID,
                        T1_AI.INVOICE_DATE
                   FROM (SELECT AIA.INVOICE_ID
                           FROM AP.AP_INVOICES_ALL AIA
                          WHERE AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                            AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                                    AIA.INVOICE_AMOUNT,
                                                                    AIA.PAYMENT_STATUS_FLAG,
                                                                    AIA.INVOICE_TYPE_LOOKUP_CODE) IN
                                ('UNAPPROVED', 'AVAILABLE')
                            AND AIA.INVOICE_ID = P_INVOICE_ID
                         MINUS
                         SELECT DISTINCT AID2.INVOICE_ID
                           FROM AP.AP_INVOICES_ALL              AI,
                                AP.AP_INVOICE_DISTRIBUTIONS_ALL AID,
                                AP.AP_INVOICES_ALL              AI2,
                                AP.AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                                APPS.AP_TAX_CODES               ATC
                          WHERE AI.INVOICE_ID = AID.INVOICE_ID
                            AND AID.AMOUNT < 0
                            AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
                            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
                            AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
                            AND AID2.TAX_CODE_ID = ATC.TAX_ID(+)
                            AND AID2.INVOICE_ID = AI2.INVOICE_ID
                            AND ABS(AID.AMOUNT) <> AI2.INVOICE_AMOUNT
                            AND AI2.INVOICE_ID = P_INVOICE_ID) T1,
                        AP.AP_INVOICES_ALL T1_AI
                  WHERE T1.INVOICE_ID = T1_AI.INVOICE_ID
                 UNION ALL
            -- 预付款未完全核销时合并已核销分配金额，用于计算剩余可核销余额。
                 SELECT AID2.INVOICE_ID,
                        MAX(AI2.INVOICE_NUM),
                        MAX(AI2.INVOICE_AMOUNT),
                        ABS(SUM(AID.AMOUNT)),
                        MAX(AI2.VENDOR_ID) VENDOR_ID,
                        MAX(AI2.INVOICE_DATE) INVOICE_DATE
                   FROM AP.AP_INVOICES_ALL              AI,
                        AP.AP_INVOICE_DISTRIBUTIONS_ALL AID,
                        AP.AP_INVOICES_ALL              AI2,
                        AP.AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                        APPS.AP_TAX_CODES               ATC
                  WHERE AI.INVOICE_ID = AID.INVOICE_ID
                    AND AID.AMOUNT < 0
                    AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
                    AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
                    AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
                    AND AID2.TAX_CODE_ID = ATC.TAX_ID(+)
                    AND AID2.INVOICE_ID = AI2.INVOICE_ID
                    AND AI2.INVOICE_ID = P_INVOICE_ID
                  GROUP BY AID2.INVOICE_ID
                 HAVING ABS(SUM(AID.AMOUNT)) <> MAX(AI2.INVOICE_AMOUNT)) T;
      -- P_TYPE=STA 时计算标准发票可核销余额：分配金额减已付款金额。
      ELSIF P_TYPE = 'STA' THEN
         SELECT NVL(SUM(NVL(T.AMOUNT, 0)), 0)
           INTO P_REMAIN
           FROM (SELECT SUM(AIDA.AMOUNT) AMOUNT
                   FROM AP.AP_INVOICES_ALL AIA,
                        AP.AP_INVOICE_DISTRIBUTIONS_ALL AIDA
                  WHERE AIA.INVOICE_ID = AIDA.INVOICE_ID
                    AND AIA.INVOICE_ID = P_INVOICE_ID
                 UNION ALL
                 SELECT SUM(NVL(APA.AMOUNT, 0) * -1) AMOUNT
                   FROM AP.AP_CHECKS_ALL ACA,
                        AP.AP_INVOICE_PAYMENTS_ALL APA
                  WHERE ACA.CHECK_ID = APA.CHECK_ID
                    AND APA.INVOICE_ID = P_INVOICE_ID) T;
      END IF;

      -- 余额计算成功时返回 RETCODE=1/ERRBUF=ok，调用方据此判断是否继续核销。
      RETCODE := 1;
      ERRBUF  := 'ok';
   -- GET_PREPAY_REMAIN 异常时返回 0 余额和失败状态，避免调用方误按可核销继续处理。
   EXCEPTION
      WHEN OTHERS THEN
         P_REMAIN := 0;
         RETCODE  := 3;
         ERRBUF   := '获取预付发票余额异常.' || SQLERRM;
   END GET_PREPAY_REMAIN;

   /*============================================================================
   Procedure :  PROCESS_ONE_PREPAY_APPLY
   Purpose   :  处理应付发票生成成功后的预付款核销关系
   ==============================================================================*/
   PROCEDURE PROCESS_ONE_PREPAY_APPLY(RETCODE       OUT VARCHAR2,
                                      ERRBUF        OUT VARCHAR2,
                                      P_ORG_ID      IN NUMBER,
                                      P_INVOICE_NUM IN VARCHAR2,
                                      P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      V_ERROR_MSG             VARCHAR2(1000);
      V_ERROR_CODE            VARCHAR2(50);
      V_RETCODE               VARCHAR2(100);
      V_SET_OF_BOOKS_ID       NUMBER;
      V_PREPAY_INVOICE_ID     NUMBER;
      V_VENDORS_COUNT         NUMBER;
      V_PREPAY_INVOICE_NUM    VARCHAR2(100);
      V_ERR                   NUMBER;
      V_BUF                   VARCHAR2(2000);
      V_PREPAY_REMAIN         NUMBER;
      V_INVOICE_ID            NUMBER;
      V_INVOICE_AMOUNT        NUMBER;
      V_REMAIN                NUMBER;
      V_RETURN_RESULT         BOOLEAN;
      V_PREPAY_PERIOD_NAME    VARCHAR2(30);
      V_EMPLOYEE_NO           VARCHAR2(30);
      V_VENDOR_ID             NUMBER;
      V_VENDOR_SITE_ID        NUMBER;
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      L_HOLDS_COUNT           NUMBER := 0;
      L_APPROVAL_STATUS       VARCHAR2(50);
      L_FUNDS_RETURN_CODE     VARCHAR2(50);
      L_APPLY_ERROR_CNT       NUMBER := 0;
      ERROR1_EXP EXCEPTION;

      -- 主游标读取当前标准发票号下的核销关系；带锁调用时只处理本请求 REQUEST_ID 锁定的数据。
      CURSOR INVOICE_SELECT IS
         SELECT CPA.INTERFACE_ID,
                CPA.PROXY_USER,
                P_ORG_ID ORG_ID,
                CPA.APPLY_DATE,
                CPA.VENDOR_ID,
                CPA.PREPAY_NUM,
                CPA.AMOUNT,
                CPA.CURRENCY_CODE,
                CPA.APPLY_NUM,
                CPA.INT_STATUS,
                CPA.INT_MES,
                CPA.INT_CODE,
                CPA.EMS_CHECK_ID,
                CPA.EMS_CHECK_NUM,
                CPA.EMS_INVOICE_ID,
                CPA.EMS_INVOICE_NUM,
                CPA.VENDOR_SITE_ID,
                CPA.CHECK_REQUEST_ID,
                CPA.CHECK_REQUEST_NUMBER
           FROM CUX_ERP_PREPAY_NUM_APPLY CPA
         WHERE ((CPA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         WHERE HOU.SHORT_CODE = CPA.ORG_ID
                           AND HOU.ORGANIZATION_ID = P_ORG_ID))
             OR (NVL(CPA.PROXY_USER, '#NULL#') NOT IN
                (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                CPA.ORG_ID = P_ORG_ID))
            AND CPA.APPLY_NUM = P_INVOICE_NUM
            AND ((P_LOCK_REQUEST_ID IS NOT NULL AND
                 CPA.OBJECT_VERSION_NUMBER = 2 AND
                 CPA.REQUEST_ID = P_LOCK_REQUEST_ID)
              OR (P_LOCK_REQUEST_ID IS NULL AND
                 CPA.INT_STATUS IN
                 (G_STATUS_NEW,
                  G_STATUS_ERROR,
                  'UNPROCESS',
                  'VALIDATE_FAILED',
                  'FAILED') AND
                 NVL(CPA.OBJECT_VERSION_NUMBER, 1) <> 2));
   -- PROCESS_ONE_PREPAY_APPLY 进入主处理逻辑，初始化返回值后按业务步骤执行。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      FOR R_INVOICE IN INVOICE_SELECT LOOP
         -- PROCESS_ONE_PREPAY_APPLY 进入主处理逻辑，初始化返回值后按业务步骤执行。
         BEGIN
            L_VENDOR_ID      := R_INVOICE.VENDOR_ID;
            L_VENDOR_SITE_ID := R_INVOICE.VENDOR_SITE_ID;
            V_RETCODE        := G_STATUS_NEW;
            V_ERROR_MSG      := '准备核销预付款发票:' || R_INVOICE.APPLY_NUM;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

            -- V1.1 2026-05-07 echizen_hua: 公开入口已通过 OBJECT_VERSION_NUMBER/REQUEST_ID 完成锁单；
            -- 单行处理保留原业务校验和 AP 标准核销 API 调用，不再用 INT_STATUS=PROCESSING 承担并发锁职责。

            -- 1. 员工报销来源如果核销中间表未带供应商，需反查原 HEC 发票员工编号并转换为 EBS 员工供应商。
            IF R_INVOICE.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE) AND L_VENDOR_ID IS NULL THEN
               BEGIN
                  SELECT RIH.VENDOR_NUM
                    INTO V_EMPLOYEE_NO
                    FROM CUX_REIMB_INVOICE_H RIH
                   WHERE RIH.INVOICE_NUM = R_INVOICE.APPLY_NUM
                     AND RIH.SOURCE = G_DOC_SOURCE
                     AND ROWNUM = 1;
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1000';
                     V_ERROR_MSG  := '获取发票员工编号失败！';
                     RAISE ERROR1_EXP;
               END;

               GET_VENDOR_INFO(X_VENDOR_ID      => V_VENDOR_ID,
                               X_VENDOR_SITE_ID => V_VENDOR_SITE_ID,
                               P_EMPLOYEE_NO    => V_EMPLOYEE_NO,
                               P_ORG_ID         => P_ORG_ID);

               IF V_VENDOR_ID IS NOT NULL THEN
                  L_VENDOR_ID      := V_VENDOR_ID;
                  L_VENDOR_SITE_ID := V_VENDOR_SITE_ID;
               ELSE
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1000';
                  V_ERROR_MSG  := '获取员工供应商失败！';
                  RAISE ERROR1_EXP;
               END IF;
            END IF;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT HOU.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1001';
                  V_ERROR_MSG  := '获取ERP帐套信息错误.';
                  RAISE ERROR1_EXP;
            END;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT COUNT(1)
                 INTO V_VENDORS_COUNT
                 FROM PO_VENDORS PV,
                      PO_VENDOR_SITES_ALL PVS
                WHERE PV.VENDOR_ID = PVS.VENDOR_ID
                  AND NVL(PV.END_DATE_ACTIVE, SYSDATE + 1) > SYSDATE
                  AND NVL(PVS.INACTIVE_DATE, SYSDATE + 1) > SYSDATE
                  AND PV.VENDOR_ID = L_VENDOR_ID
                  AND PVS.VENDOR_SITE_ID = L_VENDOR_SITE_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1002';
                  V_ERROR_MSG  := 'ERP供应商ID无效.';
                  RAISE ERROR1_EXP;
            END;

            V_PREPAY_INVOICE_NUM := R_INVOICE.EMS_CHECK_NUM;

            -- 2. 校验预付款发票必须存在、已付款且状态允许核销，避免调用 AP 核销 API 时才失败。
            BEGIN
               SELECT AIA.INVOICE_ID
                 INTO V_PREPAY_INVOICE_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = V_PREPAY_INVOICE_NUM
                  AND AIA.ORG_ID = R_INVOICE.ORG_ID
                  AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                  AND AIA.INVOICE_AMOUNT = AIA.AMOUNT_PAID
                  AND AIA.INVOICE_CURRENCY_CODE = R_INVOICE.CURRENCY_CODE
                  AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                          AIA.INVOICE_AMOUNT,
                                                          AIA.PAYMENT_STATUS_FLAG,
                                                          AIA.INVOICE_TYPE_LOOKUP_CODE) IN
                      ('APPROVED', 'AVAILABLE');
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1004';
                  V_ERROR_MSG  := '该供应商,该币种对应的预付款发票不存在ERP系统,或者未付款,或者未验证.';
                  RAISE ERROR1_EXP;
            END;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT GPS.PERIOD_NAME
                 INTO V_ERROR_MSG
                 FROM GL_PERIOD_STATUSES GPS,
                      FND_APPLICATION FA
                WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                  AND GPS.APPLICATION_ID = FA.APPLICATION_ID
                  AND GPS.CLOSING_STATUS = 'O'
                  AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
                  AND TRUNC(R_INVOICE.APPLY_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1006';
                  V_ERROR_MSG  := 'AP 会计期没有打开.';
                  RAISE ERROR1_EXP;
            END;

            -- 3. 校验标准发票存在并计算本次核销前的可核销余额。
            BEGIN
               SELECT A.INVOICE_ID,
                      A.INVOICE_AMOUNT
                 INTO V_INVOICE_ID,
                      V_INVOICE_AMOUNT
                 FROM AP_INVOICES_ALL A
                WHERE A.INVOICE_NUM = R_INVOICE.APPLY_NUM
                  AND A.VENDOR_ID = L_VENDOR_ID
                  AND A.VENDOR_SITE_ID = L_VENDOR_SITE_ID
                  AND A.INVOICE_CURRENCY_CODE = R_INVOICE.CURRENCY_CODE
                  AND A.ORG_ID = R_INVOICE.ORG_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1010';
                  V_ERROR_MSG  := '找不到费用发票对应的ERP发票，确保发票生成成功后再提交请求.';
                  RAISE ERROR1_EXP;
            END;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT V_INVOICE_AMOUNT - NVL(SUM(B.PREPAY_AMOUNT_APPLIED), 0)
                 INTO V_REMAIN
                 FROM AP_UNAPPLY_PREPAYS_V B
                WHERE B.INVOICE_ID = V_INVOICE_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1037';
                  V_ERROR_MSG  := R_INVOICE.APPLY_NUM || '发票获取可核销金额出错.';
                  RAISE ERROR1_EXP;
            END;

            IF V_REMAIN < R_INVOICE.AMOUNT THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1036';
               V_ERROR_MSG  := R_INVOICE.APPLY_NUM || '发票可核销金额小于此次核销金额.';
               RAISE ERROR1_EXP;
            END IF;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT DISTINCT AIL.PERIOD_NAME
                 INTO V_PREPAY_PERIOD_NAME
                 FROM AP_INVOICE_LINES_ALL AIL,
                      AP_INVOICES_ALL AI
                WHERE AIL.INVOICE_ID = AI.INVOICE_ID
                  AND AI.INVOICE_NUM = V_PREPAY_INVOICE_NUM
                  AND ROWNUM = 1;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1067';
                  V_ERROR_MSG  := R_INVOICE.APPLY_NUM || '发票获取预付款发票期间出错.';
                  RAISE ERROR1_EXP;
            END;

            -- 4. 预付款发票余额必须覆盖本次核销金额，避免部分核销后形成负余额或标准 API 回滚。
            GET_PREPAY_REMAIN(RETCODE      => V_ERR,
                              ERRBUF       => V_BUF,
                              P_INVOICE_ID => V_PREPAY_INVOICE_ID,
                              P_TYPE       => 'PRE',
                              P_REMAIN     => V_PREPAY_REMAIN);

            IF V_ERR = -1 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1007';
               V_ERROR_MSG  := '获取预付款发票未核销余额异常.';
               RAISE ERROR1_EXP;
            ELSIF V_ERR <> 1 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1007';
               V_ERROR_MSG  := NVL(V_BUF, '获取预付款发票未核销余额异常.');
               RAISE ERROR1_EXP;
            ELSIF V_PREPAY_REMAIN < R_INVOICE.AMOUNT THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1008';
               V_ERROR_MSG  := '预付发票未核销余额小于需要核销金额.';
               RAISE ERROR1_EXP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '数据合法性验证成功，开始核销！', P_PACKAGE_NAME => G_PKG_NAME);
            V_REMAIN := R_INVOICE.AMOUNT;

            -- 5. 通过 AP 标准 API 建立标准发票与预付款发票核销关系，成功后回写核销中间表完成状态。
            V_RETURN_RESULT := AP_PREPAY_PKG.APPLY_PREPAY_FR_PREPAY(P_INVOICE_ID           => V_INVOICE_ID,
                                                                    P_PREPAY_NUM           => V_PREPAY_INVOICE_NUM,
                                                                    P_VENDOR_ID            => L_VENDOR_ID,
                                                                    P_PREPAY_APPLY_AMOUNT  => V_REMAIN,
                                                                    P_PREPAY_GL_DATE       => R_INVOICE.APPLY_DATE,
                                                                    P_PREPAY_PERIOD_NAME   => V_PREPAY_PERIOD_NAME,
                                                                    P_USER_ID              => -1,
                                                                    P_LAST_UPDATE_LOGIN    => -1,
                                                                    P_CALLING_SEQUENCE     => '',
                                                                    P_ERROR_MESSAGE        => V_ERROR_MSG);

            IF NOT V_RETURN_RESULT THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1012';
               ERRBUF       := V_ERROR_MSG;
               V_ERROR_MSG  := '标准发票' || R_INVOICE.APPLY_NUM || '与预付款发票' ||
                               V_PREPAY_INVOICE_NUM || '核销失败';
               RAISE ERROR1_EXP;
            ELSE
               -- 6. 核销关系创建成功后，按 APPLY_NUM 对应的标准发票再次执行 AP 发票验证。
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始验证核销后的标准发票，APPLY_NUM=' ||
                                                           R_INVOICE.APPLY_NUM,
                                                    P_PACKAGE_NAME => G_PKG_NAME);
               L_HOLDS_COUNT       := 0;
               L_APPROVAL_STATUS   := NULL;
               L_FUNDS_RETURN_CODE := NULL;
               AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                       P_INVOICE_BATCH_ID   => NULL,
                                       P_BEGIN_INVOICE_DATE => NULL,
                                       P_END_INVOICE_DATE   => NULL,
                                       P_VENDOR_ID          => NULL,
                                       P_PAY_GROUP          => NULL,
                                       P_INVOICE_ID         => V_INVOICE_ID,
                                       P_ENTERED_BY         => NULL,
                                       P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                       P_TRACE_OPTION       => 'N',
                                       P_CONC_FLAG          => NULL,
                                       P_HOLDS_COUNT        => L_HOLDS_COUNT,
                                       P_APPROVAL_STATUS    => L_APPROVAL_STATUS,
                                       P_FUNDS_RETURN_CODE  => L_FUNDS_RETURN_CODE,
                                       P_CALLING_SEQUENCE   => NULL);

               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款核销后标准发票验证结果，APPLY_NUM=' ||
                       R_INVOICE.APPLY_NUM ||
                       '，INVOICE_ID=' || V_INVOICE_ID ||
                       '，APPROVAL_STATUS=' || L_APPROVAL_STATUS ||
                       '，HOLDS_COUNT=' || L_HOLDS_COUNT,
                       P_MODULE => 'PROCESS_ONE_PREPAY_APPLY',
                       P_PACKAGE_NAME => G_PKG_NAME);

               -- 6.1 标准发票验证失败时保留已创建的核销关系，回写 VALIDATE_FAILED 供后续修复后重试验证。
               IF L_HOLDS_COUNT = 0 AND L_APPROVAL_STATUS = 'APPROVED' THEN
                  V_RETCODE    := G_STATUS_COMPLETE;
                  V_ERROR_CODE := '1038';
                  V_ERROR_MSG  := '标准发票' || R_INVOICE.APPLY_NUM || '与预付款发票' ||
                                  V_PREPAY_INVOICE_NUM || '核销成功，标准发票验证成功';
               ELSE
                  V_RETCODE    := G_STATUS_VALIDATE_FAILED;
                  V_ERROR_CODE := 'VALIDATE_FAILED';
                  V_ERROR_MSG  := '标准发票' || R_INVOICE.APPLY_NUM || '与预付款发票' ||
                                  V_PREPAY_INVOICE_NUM ||
                                  '核销成功，但标准发票验证失败，APPLY_NUM=' ||
                                  R_INVOICE.APPLY_NUM ||
                                  '，APPROVAL_STATUS=' || L_APPROVAL_STATUS ||
                                  '，HOLDS_COUNT=' || L_HOLDS_COUNT;
               END IF;

               UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => R_INVOICE.INTERFACE_ID,
                                          P_RETURN_STA  => V_RETCODE,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_PREPAY_NUM  => V_PREPAY_INVOICE_NUM,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
               -- 6.2 验证失败需要累计错误数，避免同一 APPLY_NUM 后续成功记录覆盖失败返回码。
               IF V_RETCODE = G_STATUS_VALIDATE_FAILED THEN
                  L_APPLY_ERROR_CNT := L_APPLY_ERROR_CNT + 1;
                  RETCODE           := '2';
               END IF;
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            END IF;
         EXCEPTION
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            WHEN ERROR1_EXP THEN
               L_APPLY_ERROR_CNT := L_APPLY_ERROR_CNT + 1;
               RETCODE           := '2';
               ROLLBACK;
               UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => R_INVOICE.INTERFACE_ID,
                                          P_RETURN_STA  => G_STATUS_ERROR,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            WHEN OTHERS THEN
               L_APPLY_ERROR_CNT := L_APPLY_ERROR_CNT + 1;
               RETCODE           := '2';
               V_ERROR_CODE := '1011';
               V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_PREPAY_APPLY',
                                                           P_BIZ_KEY    => 'APPLY_NUM=' || R_INVOICE.APPLY_NUM ||
                                                                           ',INTERFACE_ID=' || R_INVOICE.INTERFACE_ID,
                                                           P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                           P_EXTRA_MSG  => '接口程序处理出现异常'),
                                       1,
                                       1000);
               -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
               ROLLBACK;
               UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => R_INVOICE.INTERFACE_ID,
                                          P_RETURN_STA  => G_STATUS_ERROR,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END LOOP;

      -- 7. 同一 APPLY_NUM 下可能包含多条核销关系；只要任一关系失败，整张标准发票返回错误。
      IF L_APPLY_ERROR_CNT > 0 THEN
         RETCODE := '2';
      ELSE
         RETCODE := '0';
      END IF;
   END PROCESS_ONE_PREPAY_APPLY;

   /*===============================================================
   * @Description 释放超时残留的中间表锁，避免异常中断后 OBJECT_VERSION_NUMBER=2 长期阻塞重跑。
   * @param P_TIMEOUT_MINUTES 锁定超时时长，默认 120 分钟
   * @return 无
   * @Author echizen_hua
   * @Date 2026-05-07
   ===============================================================*/
   PROCEDURE RELEASE_STALE_INTERFACE_LOCKS(P_TIMEOUT_MINUTES IN NUMBER DEFAULT 120) IS
      L_TIMEOUT_MINUTES NUMBER := NVL(P_TIMEOUT_MINUTES, 120);
      L_REIMB_COUNT     NUMBER := 0;
      L_PREPAY_COUNT    NUMBER := 0;
      L_APPLY_COUNT     NUMBER := 0;
      -- vinsion@2026-05-28 新增：取消核销锁释放计数
      L_UNAPPLY_COUNT   NUMBER := 0;
      L_PAY_COUNT       NUMBER := 0;
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始释放 HEC 超时中间表锁，P_TIMEOUT_MINUTES=' || L_TIMEOUT_MINUTES, P_MODULE => 'RELEASE_STALE_INTERFACE_LOCKS', P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 应付发票头锁释放：仅处理 HEC 来源、超时且原并发请求不在等待/运行中的记录。
      UPDATE CUX_REIMB_INVOICE_H H
         SET H.OBJECT_VERSION_NUMBER = 1,
             -- NEW 状态的超时锁需要写明释放原因，已进入处理结果状态的单据保留原业务信息。
             H.INT_MES               = CASE
                                           WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                            SUBSTRB('超时锁已释放，原请求ID=' || H.REQUEST_ID,
                                                    1,
                                                    500)
                                           ELSE
                                            H.INT_MES
                                        END,
             H.LAST_UPDATE_DATE      = SYSDATE,
             H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             H.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE H.SOURCE = G_DOC_SOURCE
         AND H.OBJECT_VERSION_NUMBER = 2
         AND H.INT_STATUS IN
             (G_STATUS_NEW,
              G_STATUS_ERROR,
              G_STATUS_IMPORT_SUCCESS,
              G_STATUS_VALIDATE_FAILED,
              G_STATUS_COMPLETE)
         AND H.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
         -- 原请求仍处于 Pending/Running 时不释放，避免误抢正在执行的并发请求数据。
         AND NOT EXISTS
       (SELECT 1
                FROM FND_CONCURRENT_REQUESTS FCR
               WHERE FCR.REQUEST_ID = H.REQUEST_ID
                 AND FCR.PHASE_CODE IN ('P', 'R'));
      L_REIMB_COUNT := SQL%ROWCOUNT;

      -- 2. 预付款发票头锁释放：保留已进入业务结果状态的错误信息，只释放处理锁标识。
      UPDATE CUX_CHECKS_REQUEST_H H
         SET H.OBJECT_VERSION_NUMBER = 1,
             -- 预付款头 NEW 状态写入释放原因，其它状态避免覆盖导入或验证阶段错误信息。
             H.INT_MES               = CASE
                                           WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                            SUBSTRB('超时锁已释放，原请求ID=' || H.REQUEST_ID,
                                                    1,
                                                    1000)
                                           ELSE
                                            H.INT_MES
                                        END,
             H.LAST_UPDATE_DATE      = SYSDATE,
             H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID
       WHERE H.SOURCE = G_DOC_SOURCE
         AND H.OBJECT_VERSION_NUMBER = 2
         AND H.INT_STATUS IN
             (G_STATUS_NEW,
              G_STATUS_ERROR,
              G_STATUS_IMPORT_SUCCESS,
              G_STATUS_VALIDATE_FAILED,
              G_STATUS_COMPLETE)
         AND H.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
         -- 同样排除仍在运行的原请求，防止预付款导入中途被其它请求解锁重跑。
         AND NOT EXISTS
       (SELECT 1
                FROM FND_CONCURRENT_REQUESTS FCR
               WHERE FCR.REQUEST_ID = H.REQUEST_ID
                 AND FCR.PHASE_CODE IN ('P', 'R'));
      L_PREPAY_COUNT := SQL%ROWCOUNT;

      -- 3. 预付款核销锁释放：兼容新状态和原接口历史状态，避免历史未处理数据被锁死。
      UPDATE CUX_ERP_PREPAY_NUM_APPLY A
         SET A.OBJECT_VERSION_NUMBER = 1,
             -- NEW/UNPROCESS 代表未形成最终业务结果，可写入释放提示；错误/完成状态保留原处理信息。
             A.INT_MES               = CASE
                                           WHEN A.INT_STATUS IN (G_STATUS_NEW, 'UNPROCESS') THEN
                                            SUBSTRB('超时锁已释放，原请求ID=' || A.REQUEST_ID,
                                                    1,
                                                    1000)
                                           ELSE
                                            A.INT_MES
                                        END,
             A.LAST_UPDATE_DATE      = SYSDATE,
             A.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE A.OBJECT_VERSION_NUMBER = 2
         AND A.INT_STATUS IN
             (G_STATUS_NEW,
              G_STATUS_ERROR,
              G_STATUS_COMPLETE,
              'UNPROCESS',
              'VALIDATE_FAILED',
              'FAILED')
         AND A.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
         -- 核销原请求仍在运行时禁止释放，避免标准发票与预付款发票重复核销。
         AND NOT EXISTS
       (SELECT 1
                FROM FND_CONCURRENT_REQUESTS FCR
               WHERE FCR.REQUEST_ID = A.REQUEST_ID
                 AND FCR.PHASE_CODE IN ('P', 'R'));
      L_APPLY_COUNT := SQL%ROWCOUNT;

      -- vinsion@2026-05-28 新增：预付款取消核销锁释放
      -- 3.1 取消核销锁释放：NEW/ERROR 状态的超时锁需要释放，COMPLETE/ERROR 业务结果保留原处理信息
      UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY U
         SET U.OBJECT_VERSION_NUMBER = 1,
             U.INT_MES               = CASE
                                          WHEN U.INT_STATUS = G_STATUS_NEW THEN
                                           SUBSTRB('超时锁已释放，原请求ID=' || U.REQUEST_ID,
                                                   1,
                                                   1000)
                                          ELSE
                                           U.INT_MES
                                       END,
             U.LAST_UPDATE_DATE      = SYSDATE,
             U.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             U.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE U.OBJECT_VERSION_NUMBER = 2
         AND U.INT_STATUS IN
             (G_STATUS_NEW,
              G_STATUS_ERROR,
              G_STATUS_COMPLETE)
         AND U.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
         AND NOT EXISTS
       (SELECT 1
                FROM FND_CONCURRENT_REQUESTS FCR
               WHERE FCR.REQUEST_ID = U.REQUEST_ID
                 AND FCR.PHASE_CODE IN ('P', 'R'));
      L_UNAPPLY_COUNT := SQL%ROWCOUNT;

      -- 4. 付款计划锁释放：COMPLETED/ERROR 的处理结果不覆盖，只释放异常残留的处理中标识。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.OBJECT_VERSION_NUMBER = 1,
             -- COMPLETED/ERROR 已是业务结果；历史 SUCCESS/FAILED 兼容保留原处理信息，未完成记录才写入超时释放提示供重跑定位。
             CPS.INT_MES = CASE
                              WHEN CPS.INT_STATUS IN (G_PAY_STATUS_SUCCESS,
                                                      G_PAY_STATUS_FAILED,
                                                      G_PAY_STATUS_LEGACY_SUCCESS,
                                                      G_PAY_STATUS_LEGACY_FAILED) THEN
                               CPS.INT_MES
                              ELSE
                               SUBSTRB('超时锁已释放，原请求ID=' || CPS.REQUEST_ID,
                                       1,
                                       500)
                            END,
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                G_PAY_STATUS_FAILED,
                                G_PAY_STATUS_SUCCESS,
                                G_PAY_STATUS_LEGACY_UNPROCESS,
                                G_PAY_STATUS_LEGACY_FAILED,
                                G_PAY_STATUS_LEGACY_SUCCESS)
         AND CPS.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
         -- 原付款计划请求仍在运行时不释放，避免拆分付款计划时被并发请求重复 DML。
         AND NOT EXISTS
       (SELECT 1
                FROM FND_CONCURRENT_REQUESTS FCR
               WHERE FCR.REQUEST_ID = CPS.REQUEST_ID
                 AND FCR.PHASE_CODE IN ('P', 'R'));
      L_PAY_COUNT := SQL%ROWCOUNT;

      -- 5. 自治事务统一提交释放结果，避免被外层业务回滚重新带回锁定状态。
      COMMIT;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 超时中间表锁完成，应付发票=' || L_REIMB_COUNT ||
              '，预付款发票=' || L_PREPAY_COUNT ||
              '，预付款核销=' || L_APPLY_COUNT ||
              '，预付款取消核销=' || L_UNAPPLY_COUNT ||
              '，付款计划=' || L_PAY_COUNT, P_MODULE => 'RELEASE_STALE_INTERFACE_LOCKS', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      -- 6. 释放失败时回滚自治事务并记录调用栈，主流程后续仍可继续按业务异常处理。
      WHEN OTHERS THEN
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 超时中间表锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_STALE_INTERFACE_LOCKS', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_STALE_INTERFACE_LOCKS;

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_APPLY
   *    Author      :   echizen_hua
   *    Date        :   2026-05-07
   *    Purpose     :   参考 CUX_EMS_AP_INTERFACE_PKG.PREPAY_APPLY_MAIN，
   *                    按公司编码和标准发票号批量处理预付款核销关系。
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_APPLY_NUM                    标准发票号码/APPLY_NUM，传入时只处理单张核销
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-07   echizen_hua     从原 PREPAY_APPLY_MAIN 迁移独立核销入口
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                  RETCODE      OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                  P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL) IS
      V_RETCODE        VARCHAR2(10);
      V_ERRBUF         VARCHAR2(1000);
      L_RUNNING_CNT    NUMBER;
      L_TOTAL_CNT      NUMBER := 0;
      L_ERROR_CNT      NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      L_LOCK_STATUS    VARCHAR2(1);
      L_LOCK_MSG       VARCHAR2(4000);
      L_LOCK_COUNT     NUMBER := 0;
      L_INIT_STATUS    VARCHAR2(1);
      L_INIT_MSG       VARCHAR2(4000);
      L_ERROR_MSG      VARCHAR2(1000);
      L_LAST_ORG_ID    NUMBER;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE   NUMBER;

      -- 迁移原 PREPAY_APPLY_MAIN 的 APPLY_NUM 分组处理逻辑：
      -- 1. CUX_ERP_PREPAY_NUM_APPLY.ORG_ID 当前保存公司编码 SHORT_CODE；
      -- 2. 每个 APPLY_NUM 对应一张标准发票，可有一条或多条预付款核销关系；
      -- 3. 主游标只读取本请求已锁定的数据，避免范围请求与单张请求交叉重复核销。
      CURSOR C_APPLY_NUM IS
         SELECT CPA.APPLY_NUM,
                HOU.ORGANIZATION_ID ORG_ID,
                CPA.ORG_ID COMPANY_CODE
           FROM CUX_ERP_PREPAY_NUM_APPLY CPA,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CPA.ORG_ID
           AND (L_COMPANY_CODE IS NULL OR
               CPA.ORG_ID = L_COMPANY_CODE)
           AND (CPA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
           AND CPA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE)
           AND NVL(CPA.SOURCE, 'N_HEC') = 'N_HEC'
           AND CPA.OBJECT_VERSION_NUMBER = 2
           AND CPA.REQUEST_ID = L_LOCK_REQUEST_ID
          GROUP BY CPA.APPLY_NUM,
                   HOU.ORGANIZATION_ID,
                   CPA.ORG_ID
          ORDER BY CPA.ORG_ID,
                   CPA.APPLY_NUM;
   -- PROCESS_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL OR UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '预付款核销处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款核销，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);

      RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行；不同参数交叉范围由锁字段隔离。
      SELECT COUNT(1)
        INTO L_RUNNING_CNT
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R')
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
         AND NVL(CASE
                   WHEN FCR.ARGUMENT1 IS NULL OR
                        TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), '')) IS NULL OR
                        UPPER(TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))) = 'ALL' THEN
                    NULL
                   ELSE
                    TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))
                 END,
                 '#NULL#') = NVL(TO_CHAR(L_COMPANY_CODE), '#NULL#')
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_APPLY_NUM), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个预付款核销处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 先抢占当前请求可处理的核销记录，后续主游标只读取本请求 REQUEST_ID 锁定的数据。
      FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                               X_MSG_DATA      => L_LOCK_MSG,
                               X_LOCK_COUNT    => L_LOCK_COUNT,
                               P_COMPANY_CODE  => L_COMPANY_CODE,
                               P_APPLY_NUM     => P_APPLY_NUM);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => '预付款核销锁定失败，释放本请求锁定');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 3. 逐张标准发票处理核销关系；单张失败不影响后续发票继续处理。
      FOR R_APPLY IN C_APPLY_NUM LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;
         V_RETCODE   := '0';

         -- 3.1 每张标准发票核销使用固定分隔日志，方便并发请求输出中区分单据明细。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张发票核销' ||
                                                       R_APPLY.APPLY_NUM ||
                                                       '开始处理====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'APPLY_NUM=' ||
                                                       R_APPLY.APPLY_NUM ||
                                                       '，COMPANY_CODE=' ||
                                                       TO_CHAR(R_APPLY.COMPANY_CODE) ||
                                                       '，ORG_ID=' ||
                                                       TO_CHAR(R_APPLY.ORG_ID),
                                              P_PACKAGE_NAME => G_PKG_NAME);

         -- 3.2 按当前单据公司编码初始化 AP 职责。跨公司批量时，同一 OU 连续记录避免重复初始化。
         IF L_LAST_ORG_ID IS NULL OR L_LAST_ORG_ID <> R_APPLY.ORG_ID THEN
            INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_APPLY.ORG_ID,
                                 X_RETURN_STATUS => L_INIT_STATUS,
                                 X_MSG_DATA      => L_INIT_MSG);

            IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
               V_RETCODE   := '2';
               L_ERROR_MSG := '预付款核销职责初始化失败，APPLY_NUM=' ||
                              R_APPLY.APPLY_NUM ||
                              '，COMPANY_CODE=' || R_APPLY.COMPANY_CODE ||
                              '，ORG_ID=' || R_APPLY.ORG_ID ||
                              '，错误：' || L_INIT_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => L_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

               -- 职责初始化失败时，只回写当前请求已锁定的 APPLY_NUM 记录，便于修复后重跑。
               UPDATE CUX_ERP_PREPAY_NUM_APPLY A
                  SET A.INT_STATUS        = G_STATUS_ERROR,
                      A.INT_MES           = SUBSTRB(L_ERROR_MSG, 1, 1000),
                      A.INT_CODE          = 'INIT_RESP_ERROR',
                      A.REQUEST_ID        = L_LOCK_REQUEST_ID,
                      A.LAST_UPDATE_DATE  = SYSDATE,
                      A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                      A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                WHERE A.APPLY_NUM = R_APPLY.APPLY_NUM
                  AND A.ORG_ID = R_APPLY.COMPANY_CODE
                  AND A.OBJECT_VERSION_NUMBER = 2
                  AND A.REQUEST_ID = L_LOCK_REQUEST_ID;
               COMMIT;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                             '张发票核销' ||
                                                             R_APPLY.APPLY_NUM ||
                                                             '处理结束====================',
                                                    P_PACKAGE_NAME => G_PKG_NAME);
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                             NVL(V_RETCODE, '0'),
                                                    P_PACKAGE_NAME => G_PKG_NAME);
               CONTINUE;
            END IF;

            L_LAST_ORG_ID := R_APPLY.ORG_ID;
         END IF;

         -- 3.3 参考原 PREPAY_APPLY_P：单张核销逻辑内部完成校验、AP 核销 API 和状态回写。
         PROCESS_ONE_PREPAY_APPLY(RETCODE       => V_RETCODE,
                                  ERRBUF        => V_ERRBUF,
                                  P_ORG_ID      => R_APPLY.ORG_ID,
                                  P_INVOICE_NUM => R_APPLY.APPLY_NUM,
                                  P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

         IF NVL(V_RETCODE, '0') <> '0' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
         END IF;

         -- 3.4 每张标准发票核销结束时输出同款分隔日志，保留返回码便于快速定位失败单据。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张发票核销' ||
                                                       R_APPLY.APPLY_NUM ||
                                                       '处理结束====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                       NVL(V_RETCODE, '0'),
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 4. 无数据时输出请求条件，便于并发日志定位是过滤无结果还是数据已被其他请求锁定/处理。
      IF L_TOTAL_CNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '标准发票号：' || P_APPLY_NUM, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的预付款核销数据可供处理，锁定记录数=' ||
                 TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 5. 正常出口释放本请求剩余锁定。已 COMPLETE/ERROR 的业务结果不被释放方法覆盖。
      RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                P_RELEASE_MSG  => 'HEC 预付款核销流程结束，释放本请求锁定');

      -- 6. 汇总请求结果：全部成功返回 0，部分失败返回 1，全部失败或流程级异常返回 2。
      IF L_ERROR_CNT > 0 AND L_ERROR_CNT < L_TOTAL_CNT THEN
         RETCODE := '1';
         ERRBUF  := 'HEC 预付款核销处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSIF L_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款核销处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 预付款核销处理完成，处理数=' || TO_CHAR(L_TOTAL_CNT);
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PREPAY_APPLY',
                                         P_BIZ_KEY    => 'APPLY_NUM=' || NVL(P_APPLY_NUM, 'ALL'),
                                         P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                         P_EXTRA_MSG  => 'HEC 预付款核销处理异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
         -- 7. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         BEGIN
            RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                      P_RELEASE_MSG  => 'HEC 预付款核销异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常出口释放预付款核销锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PREPAY_APPLY;

   /*============================================================================
   Procedure :  PROCESS_ONE_PREPAY_INVOICE
   Purpose   :  单张 HEC 预付款发票生成 AP 预付款发票并验证
               V1.1 2026-05-06 echizen_hua: 补充预付款发票生成、校验、导入和验证
               关键逻辑注释，便于后续维护和问题定位。
   ==============================================================================*/
   PROCEDURE PROCESS_ONE_PREPAY_INVOICE(RETCODE            OUT VARCHAR2,
                                        ERRBUF             OUT VARCHAR2,
                                        P_ORG_ID           IN NUMBER,
                                        P_CHECK_REQUEST_ID IN NUMBER,
                                        P_BATCH_NAME       IN VARCHAR2,
                                        P_LOCK_REQUEST_ID  IN NUMBER DEFAULT NULL) IS
      V_SET_OF_BOOKS_ID       NUMBER;
      V_CHART_OF_ACCOUNTS_ID  NUMBER;
      V_BASE_CURRENCY_CODE    VARCHAR2(15);
      V_PERIOD_NAME           VARCHAR2(30);
      V_CODE_COMBINATION_ID   NUMBER;
      V_AMOUNT_SUM            NUMBER;
      V_COUNT                 NUMBER;
      V_VENDOR_CODE           VARCHAR2(30);
      V_VENDOR_NAME           VARCHAR2(240);
      V_VENDOR_SITE_CODE      VARCHAR2(15);
      V_VENDOR_TERMS_ID       NUMBER;
      V_PAYMENT_METHOD_CODE   VARCHAR2(30);
      V_BATCH_ERROR_FLAG      VARCHAR2(50);
      V_INVOICES_FETCHED      NUMBER;
      V_INVOICES_CREATED      NUMBER;
      V_PRINT_BATCH           VARCHAR2(50);
      V_CREATE_INVOICES       BOOLEAN;
      V_HOLDS_COUNT           NUMBER;
      V_APPROVAL_STATUS       VARCHAR2(50);
      V_FUNDS_RETURN_CODE     VARCHAR2(50);
      V_IFACE_INVOICE_ID      NUMBER;
      V_AP_INVOICE_ID         NUMBER;
      V_AP_INVOICE_DATE       DATE;
      V_AP_BATCH_ID           AP_INVOICES_ALL.BATCH_ID%TYPE;
      V_LINE_NUMBER           NUMBER;
      V_EXCHANGE_RATE         NUMBER;
      V_EXCHANGE_DATE         DATE;
      V_EXCHANGE_RATE_TYPE    VARCHAR2(30);
      V_DOC_CATEGORY_CODE     VARCHAR2(30);
      V_ERROR_CODE            VARCHAR2(50);
      V_ERROR_MSG             VARCHAR2(1000);
      V_RETCODE               VARCHAR2(50);
      V_INVOICE_NUMBER        AP_INVOICES_ALL.INVOICE_NUM%TYPE;
      X_RETURN_STATUS         VARCHAR2(1);
      X_RETURN_MSG            VARCHAR2(2000);
      X_ERR_COUNT             NUMBER;
      L_ACCOUNTING_SUBJECT    VARCHAR2(30);
      L_CASH_NUMBER           VARCHAR2(100);
      L_BUSINESS_CASH         VARCHAR2(100);
      L_HEADER_CASH_NUMBER    VARCHAR2(100);
      L_HEADER_BUSINESS_CASH  VARCHAR2(100);
      X_VENDOR_ID             NUMBER;
      X_VENDOR_SITE_ID        NUMBER;
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      L_PREPAY_CREATED_BY     NUMBER;          -- AP 接口 CREATED_BY，按预付款头 ERP_USER_ID 解析
      L_USER_ERROR_MSG        VARCHAR2(4000);  -- 费控用户编码解析失败原因
      ERROR1_EXP EXCEPTION;

      -- CUX_CHECKS_REQUEST_H.ORG_ID 保存 HR_OPERATING_UNITS.SHORT_CODE；
      -- P_ORG_ID 仍为主处理按公司编码映射出的 EBS ORGANIZATION_ID，供 AP 标准接口使用。
      -- 单张处理只读取本请求传入的 CHECK_REQUEST_ID，确保主流程加锁后逐单处理不会串单。
      CURSOR C_PREPAY_H IS
         SELECT H.CHECK_REQUEST_ID,
                H.CHECK_REQUEST_NUMBER,
                H.CHECK_NUMBER,
                H.PAYMENT_TYPE,
                H.PAYMENT_TYPE_DESC,
                H.CHECK_ID,
                H.EXPORT_FLAG,
                H.MODULE_FLAG,
                H.VENDOR_ID,
                H.VENDOR_CODE,
                H.VENDOR_NAME,
                H.VENDOR_SITE_ID,
                H.VENDOR_ADDRESS,
                H.AMOUNT,
                H.CURRENCY_CODE,
                NVL(H.CHECK_DATE, SYSDATE) CHECK_DATE,
                H.GL_DATE,
                H.INVOICE_NUM,
                H.STATUS,
                H.REMARK,
                P_ORG_ID ORG_ID,
                H.ORG_ID SHORT_CODE,
                H.ATTRIBUTE1,
                H.ATTRIBUTE2,
                H.ATTRIBUTE3,
                H.ATTRIBUTE4,
                H.ATTRIBUTE5,
                H.ATTRIBUTE6,
                H.ATTRIBUTE7,
                H.ATTRIBUTE8,
                H.ATTRIBUTE9,
                H.ATTRIBUTE10,
                H.ATTRIBUTE11,
                H.ATTRIBUTE12,
                H.ATTRIBUTE13,
                H.ATTRIBUTE14,
                H.ATTRIBUTE15,
                H.OPP_NAME,
                H.OPP_ACCOUNT_CODE,
                H.ERP_BANK_PARTY_ID,
                H.ERP_BRANCH_PARTY_ID,
                H.ERP_USER_ID,
                H.OPP_ACCOUNT_NAME,
                H.OPP_ACCOUNT_BANK,
                H.OPP_PROVINCE,
                H.OPP_CITY,
                H.ACCOUNT_FLAG,
                H.INTERFACE_ID,
                H.PROXY_USER,
                H.EMS_CHECK_ID,
                H.EMS_CHECK_NUM,
                H.INT_STATUS,
                H.SOURCE,
                H.ATTRIBUTE17,
                H.ATTRIBUTE18
          FROM CUX_CHECKS_REQUEST_H H
          WHERE H.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR, G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED)
            AND EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
                           AND HOU.ORGANIZATION_ID = P_ORG_ID)
         ORDER BY CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE8),
                  H.CHECK_NUMBER;

      -- 预付款发票行用于写入 AP 开放接口行，金额汇总必须与头金额一致。
      -- 行维度保留 HEC 传入的弹性域字段，后续作为 AP 发票行属性追溯来源。
      CURSOR C_PREPAY_L(P_CHECK_ID NUMBER) IS
         SELECT ROWNUM NO,
                L.ROWID LINE_ROWID,
                L.CHECK_REQUEST_ID,
                L.SOURCE_LINE_ID,
                L.INVOICE_ID,
                L.INVOICE_NUM,
                L.PAYMENT_NUM,
                L.AMOUNT,
                L.PAYMENT_AMOUNT,
                L.VENDOR_ID,
                L.REMARK,
                P_ORG_ID ORG_ID,
                L.ATTRIBUTE1,
                L.ATTRIBUTE2,
                L.ATTRIBUTE3,
                L.ATTRIBUTE4,
                L.ATTRIBUTE5,
                L.ATTRIBUTE6,
                L.ATTRIBUTE7,
                L.ATTRIBUTE8,
                L.ATTRIBUTE9,
                L.ATTRIBUTE10,
                L.ATTRIBUTE11,
                L.ATTRIBUTE12,
                L.ATTRIBUTE13,
                L.ATTRIBUTE14,
                L.ATTRIBUTE15,
                L.VENDOR_SITE_ID,
                L.ERP_BATCH_NAME,
                L.DETAIL_BUDGET_ITEM,
                L.PROCESS_STATUS,
                L.PROCESS_MSG,
                L.INTERFACE_ID
           FROM CUX_CHECKS_REQUEST_L L
          WHERE L.CHECK_REQUEST_ID = P_CHECK_ID;

      /*===============================================================
        Program Name:   UPDATE_PREPAY_LINE_STATUS
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   回写预付款发票行处理状态
        Parameters  :
                     in     P_LINE_ROWID      -- 预付款发票行 ROWID
                     in     P_PROCESS_STATUS  -- 行处理状态
                     in     P_PROCESS_MSG     -- 行处理信息
        Return      :   无
        Description :   在当前事务中回写成功状态；主事务异常回滚时一并回滚，
                        避免失败单据误保留成功行状态。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE UPDATE_PREPAY_LINE_STATUS(P_LINE_ROWID     IN ROWID,
                                          P_PROCESS_STATUS IN VARCHAR2,
                                          P_PROCESS_MSG    IN VARCHAR2) IS
      BEGIN
         -- 1. 回写当前预付款发票行状态，成功状态随主事务提交，失败状态使用自治事务单独保留。
         UPDATE CUX_CHECKS_REQUEST_L L
            SET L.PROCESS_STATUS   = P_PROCESS_STATUS,
                L.PROCESS_MSG      = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE = SYSDATE,
                L.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID
          WHERE L.ROWID = P_LINE_ROWID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '回写预付款发票行处理状态，ROWID=' ||
                     ROWIDTOCHAR(P_LINE_ROWID) || '，PROCESS_STATUS=' ||
                     P_PROCESS_STATUS || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'UPDATE_PREPAY_LINE_STATUS',
            P_PACKAGE_NAME => G_PKG_NAME);
      END UPDATE_PREPAY_LINE_STATUS;

      /*===============================================================
        Program Name:   SAVE_PREPAY_LINE_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存预付款发票行级处理错误
        Parameters  :
                     in     P_LINE_ROWID   -- 预付款发票行 ROWID
                     in     P_PROCESS_MSG  -- 行级错误信息
        Return      :   无
        Description :   行级校验或接口写入失败后，主事务会 ROLLBACK；
                        本过程使用自治事务保留 PROCESS_STATUS/PROCESS_MSG。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID  IN ROWID,
                                       P_PROCESS_MSG IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 独立回写错误行，保证生成预付款发票主流程回滚后仍能追溯行级失败原因。
         UPDATE_PREPAY_LINE_STATUS(P_LINE_ROWID     => P_LINE_ROWID,
                                   P_PROCESS_STATUS => G_STATUS_ERROR,
                                   P_PROCESS_MSG    => P_PROCESS_MSG);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '回写预付款发票行错误失败，ROWID=' ||
                        ROWIDTOCHAR(P_LINE_ROWID) || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_PREPAY_LINE_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_PREPAY_LINE_ERROR;

      /*===============================================================
        Program Name:   SAVE_PREPAY_LINES_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存预付款发票未完成行的错误
        Parameters  :
                     in     P_CHECK_REQUEST_ID -- 预付款发票头请求 ID
                     in     P_PROCESS_MSG      -- 行级错误信息
        Return      :   无
        Description :   当预付款发票未生成任何 AP 接口行时，批量回写仍未完成的行；
                        使用自治事务避免主流程回滚导致行级错误丢失。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_PREPAY_LINES_ERROR(P_CHECK_REQUEST_ID IN NUMBER,
                                        P_PROCESS_MSG      IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 仅回写未成功行，避免覆盖已确认生成 AP 接口行的 COMPLETE 状态。
         UPDATE CUX_CHECKS_REQUEST_L L
            SET L.PROCESS_STATUS   = G_STATUS_ERROR,
                L.PROCESS_MSG      = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE = SYSDATE,
                L.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID
          WHERE L.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID
            AND NVL(L.PROCESS_STATUS, G_STATUS_NEW) <> G_STATUS_COMPLETE;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '批量回写预付款发票行错误，CHECK_REQUEST_ID=' ||
                     P_CHECK_REQUEST_ID || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'SAVE_PREPAY_LINES_ERROR',
            P_PACKAGE_NAME => G_PKG_NAME);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '批量回写预付款发票行错误失败，CHECK_REQUEST_ID=' ||
                        P_CHECK_REQUEST_ID || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_PREPAY_LINES_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_PREPAY_LINES_ERROR;
   -- PROCESS_ONE_PREPAY_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 设置当前 AP 业务实体上下文，供 AP 标准接口和后续视图按 OU 取数。
      DBMS_APPLICATION_INFO.SET_CLIENT_INFO(P_ORG_ID);

      FOR R_PREPAY_H IN C_PREPAY_H LOOP
         -- 初始化本张预付款发票的供应商、地点和发票号变量。
         V_AP_BATCH_ID    := NULL;
         L_HEADER_CASH_NUMBER   := NULL;
         L_HEADER_BUSINESS_CASH := NULL;
         -- HEC 预付款发票号使用 EMS_CHECK_NUM 进入 AP_INVOICES_INTERFACE.INVOICE_NUM。
         L_VENDOR_ID       := R_PREPAY_H.VENDOR_ID;
         L_VENDOR_SITE_ID  := R_PREPAY_H.VENDOR_SITE_ID;
         V_INVOICE_NUMBER  := R_PREPAY_H.EMS_CHECK_NUM;
         V_PAYMENT_METHOD_CODE := NULL;
         V_DOC_CATEGORY_CODE   := NULL;
         L_PREPAY_CREATED_BY := GET_USER_ID(R_PREPAY_H.ERP_USER_ID,
                                            L_USER_ERROR_MSG);
         IF L_PREPAY_CREATED_BY IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := NVL(L_USER_ERROR_MSG,
                                '费控用户编码未匹配当前有效 EBS 用户，ERP_USER_ID=' ||
                                R_PREPAY_H.ERP_USER_ID || '，请检查人员是否维护 FND_USER');
            RAISE ERROR1_EXP;
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款发票，CHECK_REQUEST_ID=' ||
                 R_PREPAY_H.CHECK_REQUEST_ID || '，CHECK_REQUEST_NUMBER=' ||
                 R_PREPAY_H.CHECK_REQUEST_NUMBER || '，EMS_CHECK_NUM=' ||
                 R_PREPAY_H.EMS_CHECK_NUM, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始处理 HEC 预付款发票:' || R_PREPAY_H.CHECK_REQUEST_NUMBER, P_PACKAGE_NAME => G_PKG_NAME);

         -- 1.1 生成预付款标准发票前，必须确认费控已传入待处理付款计划。
         VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       => R_PREPAY_H.CHECK_REQUEST_NUMBER,
                                          P_DOC_TYPE      => 'PREPAY_INVOICE',
                                          X_RETURN_STATUS => X_RETURN_STATUS,
                                          X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1043';
            V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 1000);
            RAISE ERROR1_EXP;
         END IF;

         -- 2.1 员工/对私付款如果未传供应商，需要先按员工信息创建/获取 EBS 员工供应商。
         --     兼容原 N_HEC 代理人判断，同时按 ATTRIBUTE12/ACCOUNT_FLAG=0 识别员工/对私预付款。
         IF (R_PREPAY_H.PROXY_USER = G_FK_PROXY_CODE OR
            NVL(TRIM(R_PREPAY_H.ATTRIBUTE12), '#') = '0' OR
            NVL(TRIM(R_PREPAY_H.ACCOUNT_FLAG), '#') = '0') AND L_VENDOR_ID IS NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款员工/对私供应商未传 VENDOR_ID，开始创建/补齐员工供应商，CHECK_REQUEST_NUMBER=' ||
                    R_PREPAY_H.CHECK_REQUEST_NUMBER || '，PROXY_USER=' || R_PREPAY_H.PROXY_USER || '，ATTRIBUTE12=' ||
                    R_PREPAY_H.ATTRIBUTE12 || '，ACCOUNT_FLAG=' || R_PREPAY_H.ACCOUNT_FLAG,
                    P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE',
                    P_PACKAGE_NAME => G_PKG_NAME);

            CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER(X_RETURN_STATUS    => X_RETURN_STATUS,
                                                                 X_RETURN_MSG       => X_RETURN_MSG,
                                                                 X_ERR_COUNT        => X_ERR_COUNT,
                                                                 X_VENDOR_ID        => X_VENDOR_ID,
                                                                 X_VENDOR_SITE_ID   => X_VENDOR_SITE_ID,
                                                                 P_ORG_ID           => R_PREPAY_H.ORG_ID,
                                                                 P_EMPLOYER_NO      => R_PREPAY_H.VENDOR_CODE,
                                                                 P_EMPLOYER_NAME    => R_PREPAY_H.VENDOR_NAME,
                                                                 P_VENDOR_SITE_CODE => R_PREPAY_H.VENDOR_ADDRESS,
                                                                 P_BANK_ID          => R_PREPAY_H.ERP_BANK_PARTY_ID,
                                                                 P_BRANCH_ID        => R_PREPAY_H.ERP_BRANCH_PARTY_ID,
                                                                 P_BANK_ACCOUNT     => NVL(R_PREPAY_H.OPP_ACCOUNT_CODE,
                                                                                           R_PREPAY_H.ATTRIBUTE4));

            IF X_RETURN_STATUS = 'S' THEN
               L_VENDOR_ID      := X_VENDOR_ID;
               L_VENDOR_SITE_ID := X_VENDOR_SITE_ID;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '员工供应商创建成功，VENDOR_ID=' || L_VENDOR_ID ||
                       '，VENDOR_SITE_ID=' || L_VENDOR_SITE_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
            ELSE
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1000';
               V_ERROR_MSG  := SUBSTRB(NVL(X_RETURN_MSG,
                                           '员工供应商创建/补齐失败，请检查员工、供应商地点或银行账号信息'),
                                      1,
                                      250);
               RAISE ERROR1_EXP;
            END IF;
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始验证预付款发票数据合法性，CHECK_REQUEST_ID=' ||
                 R_PREPAY_H.CHECK_REQUEST_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 获取 OU 对应的帐套、币种和会计科目结构，后续会计期、币种和导入接口都依赖该信息。
         BEGIN
            SELECT GSOB.CURRENCY_CODE,
                   GSOB.SET_OF_BOOKS_ID,
                   GSOB.CHART_OF_ACCOUNTS_ID
              INTO V_BASE_CURRENCY_CODE,
                   V_SET_OF_BOOKS_ID,
                   V_CHART_OF_ACCOUNTS_ID
              FROM HR_ALL_ORGANIZATION_UNITS HOU,
                   HR.HR_ORGANIZATION_INFORMATION HOI,
                   GL_SETS_OF_BOOKS GSOB
             WHERE HOU.ORGANIZATION_ID = HOI.ORGANIZATION_ID
               AND (HOI.ORG_INFORMATION_CONTEXT || '') = 'Operating Unit Information'
               AND HOI.ORG_INFORMATION3 = TO_CHAR(GSOB.SET_OF_BOOKS_ID)
               AND HOU.ORGANIZATION_ID = P_ORG_ID;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1023';
               V_ERROR_MSG  := '获取ERP帐套信息错误.';
               RAISE ERROR1_EXP;
         END;

         -- 校验 GL_DATE 所在 AP 会计期必须打开，否则开放接口导入后也无法成功验证。
         BEGIN
            SELECT GPS.PERIOD_NAME
              INTO V_PERIOD_NAME
              FROM GL_PERIOD_STATUSES GPS,
                   FND_APPLICATION FA
             WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
               AND GPS.APPLICATION_ID = FA.APPLICATION_ID
               AND GPS.CLOSING_STATUS = 'O'
               AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
               AND TRUNC(R_PREPAY_H.GL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1006';
               V_ERROR_MSG  := '当前日期所在的AP会计期未打开.';
               RAISE ERROR1_EXP;
         END;

         -- 已导入或验证失败状态不重复写开放接口，直接回查 AP 发票后继续验证。
         IF R_PREPAY_H.INT_STATUS IN
            (G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED) THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.INVOICE_DATE,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_INVOICE_DATE,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_PREPAY_H.EMS_CHECK_NUM
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票已标记导入成功但未回查到正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票已标记导入成功但回查到多张正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
            V_ERROR_CODE := 'IMPORT_SUCCESS';
            V_ERROR_MSG  := '预付款发票已导入 AP，继续执行验证，AP发票ID=' || V_AP_INVOICE_ID;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            -- 同一 OU、同一供应商下 EMS_CHECK_NUM 作为 AP 预付款发票号不允许重复。
            -- 该校验用于提前拦截重复导入，比标准接口报错更清晰。
         SELECT COUNT(1)
           INTO V_COUNT
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.ORG_ID = P_ORG_ID
            AND AIA.VENDOR_ID = L_VENDOR_ID
            AND AIA.INVOICE_NUM = R_PREPAY_H.EMS_CHECK_NUM;

         IF V_COUNT > 0 THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1027';
            V_ERROR_MSG  := '当前供应商预付发票编码已经存在.';
            RAISE ERROR1_EXP;
         END IF;

         -- 校验供应商主数据有效性，同时取得供应商编码和名称写入 AP 开放接口头。
         BEGIN
            SELECT SEGMENT1,
                   VENDOR_NAME
              INTO V_VENDOR_CODE,
                   V_VENDOR_NAME
              FROM PO_VENDORS
             WHERE NVL(END_DATE_ACTIVE, SYSDATE) >= SYSDATE
               AND VENDOR_ID = L_VENDOR_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1026';
               V_ERROR_MSG  := '供应商ID:' || L_VENDOR_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- 校验供应商地点属于当前 OU，避免跨业务实体错误导入供应商地点。
         BEGIN
            SELECT VENDOR_SITE_CODE
              INTO V_VENDOR_SITE_CODE
              FROM PO_VENDOR_SITES_ALL
             WHERE VENDOR_ID = L_VENDOR_ID
               AND ORG_ID = R_PREPAY_H.ORG_ID
               AND VENDOR_SITE_ID = L_VENDOR_SITE_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1017';
               V_ERROR_MSG  := '供应商地点' || L_VENDOR_SITE_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- 取得供应商地点付款条件，写入 AP 发票头 TERMS_ID，保持与供应商地点默认规则一致。
         BEGIN
            SELECT PVSA.TERMS_ID
              INTO V_VENDOR_TERMS_ID
              FROM PO_VENDOR_SITES_ALL PVSA
             WHERE (PVSA.INACTIVE_DATE IS NULL OR
                   TRUNC(PVSA.INACTIVE_DATE) > TRUNC(SYSDATE))
               AND PVSA.VENDOR_ID = L_VENDOR_ID
               AND PVSA.VENDOR_SITE_ID = L_VENDOR_SITE_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1028';
               V_ERROR_MSG  := '查找供应商付款条件ID时出错.';
               RAISE ERROR1_EXP;
         END;

         -- 预付款头金额必须等于行金额合计，防止 AP 开放接口头行金额不一致。
         SELECT SUM(NVL(L.AMOUNT, 0))
           INTO V_AMOUNT_SUM
           FROM CUX_CHECKS_REQUEST_L L
          WHERE L.CHECK_REQUEST_ID = R_PREPAY_H.CHECK_REQUEST_ID;

         IF V_AMOUNT_SUM != R_PREPAY_H.AMOUNT THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1015';
            V_ERROR_MSG  := '发票头金额与行汇总金额不相等.';
            RAISE ERROR1_EXP;
         END IF;

         -- 外币预付款需要带入汇率日期和汇率类型；本位币则不传汇率相关字段。
         IF R_PREPAY_H.CURRENCY_CODE <> V_BASE_CURRENCY_CODE THEN
            V_EXCHANGE_RATE      := NULL;
            V_EXCHANGE_DATE      := R_PREPAY_H.GL_DATE;
            V_EXCHANGE_RATE_TYPE := 'Corporate';
         ELSE
            V_EXCHANGE_RATE      := NULL;
            V_EXCHANGE_DATE      := NULL;
            V_EXCHANGE_RATE_TYPE := NULL;
         END IF;

         SELECT AP_INVOICES_INTERFACE_S.NEXTVAL
           INTO V_IFACE_INVOICE_ID
           FROM DUAL;

         -- 按 HEC 预付款行写入 AP_INVOICE_LINES_INTERFACE。
         -- 预付款分配账户优先取供应商地点 PREPAY_CODE_COMBINATION_ID，取不到再使用系统参数。
         V_LINE_NUMBER := 0;
         FOR R_PREPAY_L IN C_PREPAY_L(R_PREPAY_H.CHECK_REQUEST_ID) LOOP
            /**
             * @Description
                v1.1 2026-05-07 16:10:00 预付款分配科目改为确定性兜底；
                                        优先取供应商地点 PREPAY_CODE_COMBINATION_ID，
                                        为空时再取系统参数，避免原 UNION ALL + ROWNUM 逻辑取值不稳定。
             * @Author echizen_hua
             * @Date 2026-05-07 16:10:00
             **/
            BEGIN
               SELECT PVS.PREPAY_CODE_COMBINATION_ID
                 INTO V_CODE_COMBINATION_ID
                 FROM PO_VENDOR_SITES_ALL PVS
                WHERE PVS.VENDOR_SITE_ID = L_VENDOR_SITE_ID
                  AND PVS.PREPAY_CODE_COMBINATION_ID IS NOT NULL;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  BEGIN
                     SELECT FSP.PREPAY_CODE_COMBINATION_ID
                       INTO V_CODE_COMBINATION_ID
                       FROM FINANCIALS_SYSTEM_PARAMETERS FSP
                      WHERE FSP.ORG_ID = R_PREPAY_H.ORG_ID
                        AND FSP.PREPAY_CODE_COMBINATION_ID IS NOT NULL;
                  -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                  EXCEPTION
                     WHEN NO_DATA_FOUND THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1029';
                        V_ERROR_MSG  := '未找到预付款分配科目，VENDOR_SITE_ID=' ||
                                        L_VENDOR_SITE_ID || '，ORG_ID=' ||
                                        R_PREPAY_H.ORG_ID;
                        SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID  => R_PREPAY_L.LINE_ROWID,
                                               P_PROCESS_MSG => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                  END;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '确定预付款分配科目成功，CHECK_REQUEST_ID=' ||
                    R_PREPAY_H.CHECK_REQUEST_ID ||
                    '，VENDOR_SITE_ID=' || L_VENDOR_SITE_ID ||
                    '，ORG_ID=' || R_PREPAY_H.ORG_ID ||
                    '，DIST_CODE_COMBINATION_ID=' || V_CODE_COMBINATION_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 1.3 预付款行必须取得唯一现金流量和事业部；多行结果必须一致，才允许继续导入。
            BEGIN
               SELECT GCC.SEGMENT3 INTO L_ACCOUNTING_SUBJECT
                 FROM GL_CODE_COMBINATIONS GCC
                WHERE GCC.CODE_COMBINATION_ID = V_CODE_COMBINATION_ID;
               SELECT CAC.CASH_NUMBER INTO L_CASH_NUMBER
                 FROM CUX_ACCOUNT_CASH_RELATION CAC
                WHERE CAC.ACCOUNTING_SUBJECT = L_ACCOUNTING_SUBJECT
                  AND R_PREPAY_L.ATTRIBUTE1 IS NOT NULL
                  AND TRIM(CAC.ATTRIBUTE1) = TRIM(R_PREPAY_L.ATTRIBUTE1);
               SELECT CBC.BUSINESS_CASH INTO L_BUSINESS_CASH
                 FROM CUX_BUSINESS_CASH_RELATION CBC
                WHERE CBC.BUSINESS_SUBJECT = R_PREPAY_L.ATTRIBUTE2;
            EXCEPTION
               WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
                  V_RETCODE := G_STATUS_ERROR;
                  V_ERROR_CODE := '1038';
                  V_ERROR_MSG := '未获取到唯一预付款事业部或现金流量，科目=' || NVL(L_ACCOUNTING_SUBJECT, '空') ||
                                 '，费用类型=' || NVL(R_PREPAY_L.ATTRIBUTE1, '空') || '，COA事业部=' || NVL(R_PREPAY_L.ATTRIBUTE2, '空');
                  SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID => R_PREPAY_L.LINE_ROWID, P_PROCESS_MSG => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
            END;
            IF L_HEADER_CASH_NUMBER IS NULL THEN
               L_HEADER_CASH_NUMBER := L_CASH_NUMBER;
               L_HEADER_BUSINESS_CASH := L_BUSINESS_CASH;
            ELSIF L_HEADER_CASH_NUMBER <> L_CASH_NUMBER OR L_HEADER_BUSINESS_CASH <> L_BUSINESS_CASH THEN
               V_RETCODE := G_STATUS_ERROR;
               V_ERROR_CODE := '1040';
               V_ERROR_MSG := '预付款多行事业部或现金流量不一致.';
               SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID => R_PREPAY_L.LINE_ROWID, P_PROCESS_MSG => V_ERROR_MSG);
               RAISE ERROR1_EXP;
            END IF;

            -- PROCESS_ONE_PREPAY_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               V_LINE_NUMBER := V_LINE_NUMBER + 1;
               INSERT INTO AP_INVOICE_LINES_INTERFACE
                  (INVOICE_ID,
                   INVOICE_LINE_ID,
                   LINE_NUMBER,
                   LINE_TYPE_LOOKUP_CODE,
                   AMOUNT,
                   ACCOUNTING_DATE,
                   DESCRIPTION,
                   ATTRIBUTE1,
                   ATTRIBUTE2,
                   ATTRIBUTE3,
                   ATTRIBUTE4,
                   ATTRIBUTE5,
                   ATTRIBUTE6,
                   ATTRIBUTE7,
                   ATTRIBUTE8,
                   ATTRIBUTE9,
                   ATTRIBUTE10,
                   ATTRIBUTE11,
                   ATTRIBUTE12,
                   ATTRIBUTE13,
                   ATTRIBUTE14,
                   ATTRIBUTE15,
                   DIST_CODE_COMBINATION_ID,
                   LAST_UPDATED_BY,
                   LAST_UPDATE_DATE,
                   LAST_UPDATE_LOGIN,
                   CREATED_BY,
                   CREATION_DATE,
                   ORG_ID)
               VALUES
                  (V_IFACE_INVOICE_ID,
                   AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                   V_LINE_NUMBER,
                   'ITEM',
                   R_PREPAY_L.AMOUNT,
                   R_PREPAY_H.GL_DATE,
                   SUBSTRB(R_PREPAY_L.REMARK, 1, 200),
                   R_PREPAY_L.ATTRIBUTE1,
                   R_PREPAY_L.ATTRIBUTE2,
                   R_PREPAY_L.ATTRIBUTE3,
                   R_PREPAY_L.ATTRIBUTE4,
                   R_PREPAY_L.ATTRIBUTE5,
                   R_PREPAY_L.ATTRIBUTE6,
                   R_PREPAY_L.ATTRIBUTE7,
                   R_PREPAY_L.ATTRIBUTE8,
                   R_PREPAY_L.ATTRIBUTE9,
                   R_PREPAY_L.ATTRIBUTE10,
                   R_PREPAY_L.ATTRIBUTE11,
                   R_PREPAY_L.ATTRIBUTE12,
                   R_PREPAY_L.ATTRIBUTE13,
                   R_PREPAY_L.ATTRIBUTE14,
                   R_PREPAY_L.ATTRIBUTE15,
                   V_CODE_COMBINATION_ID,
                   FND_GLOBAL.USER_ID,
                   SYSDATE,
                   FND_GLOBAL.USER_ID,
                   L_PREPAY_CREATED_BY,
                   SYSDATE,
                   R_PREPAY_H.ORG_ID);
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1030';
                  V_ERROR_MSG  := '在写入记录到AP_INVOICE_LINES_INTERFACE中时出错.' ||
                                  SQLCODE || SQLERRM;
                  SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID  => R_PREPAY_L.LINE_ROWID,
                                         P_PROCESS_MSG => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
            END;

            UPDATE_PREPAY_LINE_STATUS(P_LINE_ROWID     => R_PREPAY_L.LINE_ROWID,
                                      P_PROCESS_STATUS => G_STATUS_COMPLETE,
                                      P_PROCESS_MSG    => '预付款发票行已生成 AP 接口行，AP接口行号=' ||
                                                          V_LINE_NUMBER);
         END LOOP;

         -- 写入 AP_INVOICES_INTERFACE 头记录。
         -- GROUP_ID 使用本次接口发票 ID，后续调用 AP_IMPORT_INVOICES_PKG 时只拉取当前单据。
         BEGIN
            INSERT INTO AP_INVOICES_INTERFACE
               (INVOICE_ID,
                INVOICE_NUM,
                INVOICE_TYPE_LOOKUP_CODE,
                INVOICE_DATE,
                VENDOR_ID,
                VENDOR_NUM,
                VENDOR_NAME,
                VENDOR_SITE_ID,
                VENDOR_SITE_CODE,
                INVOICE_AMOUNT,
                INVOICE_CURRENCY_CODE,
                EXCHANGE_RATE,
                EXCHANGE_RATE_TYPE,
                EXCHANGE_DATE,
                TERMS_ID,
                TERMS_NAME,
                DESCRIPTION,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
                CREATION_DATE,
                CREATED_BY,
                STATUS,
                SOURCE,
                GROUP_ID,
                REQUEST_ID,
                PAYMENT_METHOD_LOOKUP_CODE,
                PAY_GROUP_LOOKUP_CODE,
                GOODS_RECEIVED_DATE,
                INVOICE_RECEIVED_DATE,
                GL_DATE,
                ORG_ID,
                TERMS_DATE,
                DOC_CATEGORY_CODE,
                ATTRIBUTE1,
                ATTRIBUTE2,
                ATTRIBUTE3,
                ATTRIBUTE4,
                ATTRIBUTE5,
                ATTRIBUTE6,
                ATTRIBUTE7,
                ATTRIBUTE8,
                ATTRIBUTE9,
                ATTRIBUTE10,
                ATTRIBUTE11,
                ATTRIBUTE12,
                ATTRIBUTE13,
                ATTRIBUTE14,
                ATTRIBUTE15)
            VALUES
               (V_IFACE_INVOICE_ID,
                R_PREPAY_H.EMS_CHECK_NUM,
                'PREPAYMENT',
                R_PREPAY_H.CHECK_DATE,
                L_VENDOR_ID,
                V_VENDOR_CODE,
                V_VENDOR_NAME,
                L_VENDOR_SITE_ID,
                V_VENDOR_SITE_CODE,
                R_PREPAY_H.AMOUNT,
                R_PREPAY_H.CURRENCY_CODE,
                V_EXCHANGE_RATE,
                V_EXCHANGE_RATE_TYPE,
                V_EXCHANGE_DATE,
                V_VENDOR_TERMS_ID,
                NULL,
                SUBSTRB(R_PREPAY_H.REMARK, 1, 200),
                SYSDATE,
                FND_GLOBAL.USER_ID,
                FND_GLOBAL.LOGIN_ID,
                SYSDATE,
                L_PREPAY_CREATED_BY,
                NULL,
                G_AP_IMPORT_SOURCE,
                V_IFACE_INVOICE_ID,
                FND_GLOBAL.CONC_REQUEST_ID,
                NVL(V_PAYMENT_METHOD_CODE, NULL),
                NULL,
                R_PREPAY_H.CHECK_DATE,
                R_PREPAY_H.CHECK_DATE,
                R_PREPAY_H.GL_DATE,
                R_PREPAY_H.ORG_ID,
                R_PREPAY_H.CHECK_DATE,
                V_DOC_CATEGORY_CODE,
                R_PREPAY_H.ATTRIBUTE1,
                TO_CHAR(R_PREPAY_H.ERP_BANK_PARTY_ID),
                TO_CHAR(R_PREPAY_H.ERP_BRANCH_PARTY_ID),
                R_PREPAY_H.ATTRIBUTE4,
                R_PREPAY_H.ATTRIBUTE5,
                NULL,
                NULL,
                R_PREPAY_H.ATTRIBUTE8,
                R_PREPAY_H.ATTRIBUTE9,
                R_PREPAY_H.ATTRIBUTE10,
                R_PREPAY_H.ATTRIBUTE13,
                R_PREPAY_H.ATTRIBUTE12,
                L_HEADER_BUSINESS_CASH,
                L_HEADER_CASH_NUMBER,
                R_PREPAY_H.ATTRIBUTE14);
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1030';
               V_ERROR_MSG  := '在写入记录到AP_INVOICES_INTERFACE中时出错.' ||
                               SQLCODE || SQLERRM;
                 RAISE ERROR1_EXP;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票已写入 AP 开放接口，CHECK_REQUEST_ID=' ||
                 R_PREPAY_H.CHECK_REQUEST_ID || '，INTERFACE_INVOICE_ID=' ||
                 V_IFACE_INVOICE_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 调用 AP 标准导入逻辑生成正式 AP 预付款发票。
         -- P_GROUP_ID 绑定 V_IFACE_INVOICE_ID，保证单张处理失败不会影响同批其他单据。
         V_CREATE_INVOICES := AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES(P_BATCH_NAME           => P_BATCH_NAME,
                                                                     P_GL_DATE              => NULL,
                                                                     P_HOLD_CODE            => NULL,
                                                                     P_HOLD_REASON          => NULL,
                                                                     P_COMMIT_CYCLES        => NULL,
                                                                     P_SOURCE               => G_AP_IMPORT_SOURCE,
                                                                     P_GROUP_ID             => V_IFACE_INVOICE_ID,
                                                                     P_ORG_ID               => NULL,
                                                                     P_CONC_REQUEST_ID      => FND_GLOBAL.CONC_REQUEST_ID,
                                                                     P_DEBUG_SWITCH         => NULL,
                                                                     P_BATCH_ERROR_FLAG     => V_BATCH_ERROR_FLAG,
                                                                     P_INVOICES_FETCHED     => V_INVOICES_FETCHED,
                                                                     P_INVOICES_CREATED     => V_INVOICES_CREATED,
                                                                     P_TOTAL_INVOICE_AMOUNT => R_PREPAY_H.AMOUNT,
                                                                     P_PRINT_BATCH          => V_PRINT_BATCH,
                                                                     P_CALLING_SEQUENCE     => NULL);

         -- 导入成功后按供应商、发票号和来源回查 AP 发票 ID，供后续付款计划和验证使用。
         IF V_CREATE_INVOICES AND V_INVOICES_CREATED != 0 THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.INVOICE_DATE,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_INVOICE_DATE,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_PREPAY_H.EMS_CHECK_NUM
                  /**
                   * @Description
                      v1.1 2026-05-07 16:10:00 补充 ORG_ID 条件，避免跨 OU 相同发票号回查错单。
                   * @Author echizen_hua
                   * @Date 2026-05-07 16:10:00
                   **/
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票导入成功后未回查到正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票导入成功后回查到多张正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票导入回查成功，CHECK_REQUEST_ID=' ||
                    R_PREPAY_H.CHECK_REQUEST_ID ||
                    '，AP_INVOICE_ID=' || V_AP_INVOICE_ID ||
                    '，BATCH_ID=' || NVL(TO_CHAR(V_AP_BATCH_ID), 'NULL') ||
                    '，ORG_ID=' || P_ORG_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                         P_RETURN_STA       => G_STATUS_IMPORT_SUCCESS,
                                         P_RETURN_CODE      => 'IMPORT_SUCCESS',
                                         P_RETURN_MES       => '预付款发票已导入 AP，AP发票ID=' || V_AP_INVOICE_ID,
                                         P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                         P_DO_COMMIT        => 'Y');
         ELSE
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := GET_ERROR_MSG(P_INVOICE_ID => V_IFACE_INVOICE_ID);
            IF V_ERROR_MSG IS NULL THEN
               V_ERROR_MSG := '发票创建失败,请在开放接口界面查看详细信息.';
            END IF;
            SAVE_PREPAY_LINES_ERROR(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                    P_PROCESS_MSG      => V_ERROR_MSG);
            RAISE ERROR1_EXP;
         END IF;

         END IF;

         -- 预付款发票到期日按发票日期更新，避免付款计划日期与发票日期不一致。
         LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_PREPAY_DUE_DATE',
                              P_INVOICE_ID  => V_AP_INVOICE_ID,
                              P_AMOUNT      => NULL,
                              P_CONTEXT     => 'PROCESS_ONE_PREPAY_INVOICE');
         BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_PREPAY_DUE_DATE',
                                        P_CONTEXT     => 'PROCESS_ONE_PREPAY_INVOICE',
                                        P_INVOICE_ID  => V_AP_INVOICE_ID,
                                        P_AMOUNT      => NULL);
         UPDATE AP_PAYMENT_SCHEDULES_ALL
            SET DUE_DATE = V_AP_INVOICE_DATE
          WHERE INVOICE_ID = V_AP_INVOICE_ID
            AND NVL(PAYMENT_STATUS_FLAG, 'N') <> 'Y';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '更新预付款发票到期日，INVOICE_ID=' || V_AP_INVOICE_ID ||
                 '，DUE_DATE=' || TO_CHAR(V_AP_INVOICE_DATE, 'YYYY-MM-DD') ||
                 '，更新行数=' || SQL%ROWCOUNT, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 清空批控制数量和金额，避免标准导入生成的批控制值影响后续人工维护。
         CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    => P_BATCH_NAME,
                                P_ORG_ID        => P_ORG_ID,
                                P_BATCH_ID      => V_AP_BATCH_ID,
                                P_MODULE        => 'PROCESS_ONE_PREPAY_INVOICE',
                                X_RETURN_STATUS => X_RETURN_STATUS,
                                X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1029';
            V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
            RAISE ERROR1_EXP;
         END IF;

         -- 调用 AP 标准验证，预付款发票验证通过后应处于 UNPAID 且无挂起。
         AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                 P_INVOICE_BATCH_ID   => NULL,
                                 P_BEGIN_INVOICE_DATE => NULL,
                                 P_END_INVOICE_DATE   => NULL,
                                 P_VENDOR_ID          => NULL,
                                 P_PAY_GROUP          => NULL,
                                 P_INVOICE_ID         => V_AP_INVOICE_ID,
                                 P_ENTERED_BY         => NULL,
                                 P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                 P_TRACE_OPTION       => 'N',
                                 P_CONC_FLAG          => NULL,
                                 P_HOLDS_COUNT        => V_HOLDS_COUNT,
                                 P_APPROVAL_STATUS    => V_APPROVAL_STATUS,
                                 P_FUNDS_RETURN_CODE  => V_FUNDS_RETURN_CODE,
                                 P_CALLING_SEQUENCE   => NULL);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票验证结果，INVOICE_ID=' || V_AP_INVOICE_ID ||
                 '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                 '，HOLDS_COUNT=' || V_HOLDS_COUNT, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 只有标准验证无挂起且状态为 UNPAID，才将 HEC 预付款头回写 COMPLETE。
         -- 验证失败保留已导入状态，后续普通入口会直接继续验证，不重复导入。
         IF V_HOLDS_COUNT = 0 AND V_APPROVAL_STATUS = 'UNPAID' THEN
            V_RETCODE    := G_STATUS_COMPLETE;
            V_ERROR_CODE := '0';
            V_ERROR_MSG  := '预付款发票处理完成，付款申请编号=' ||
                            R_PREPAY_H.CHECK_REQUEST_NUMBER ||
                            '，AP发票ID=' || V_AP_INVOICE_ID;

            -- 19.1 标准预付款发票生成并验证成功后，复用应付发票后置付款计划链路创建 AP 付款计划行。
            --      AP 发票号使用 EMS_CHECK_NUM；付款计划接口单号使用 CHECK_REQUEST_NUMBER。
            PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS    => X_RETURN_STATUS,
                                           X_RETURN_MSG       => X_RETURN_MSG,
                                           X_ERR_COUNT        => X_ERR_COUNT,
                                           P_COMPANY_CODE     => R_PREPAY_H.SHORT_CODE,
                                           P_ORG_ID           => P_ORG_ID,
                                           P_INVOICE_NUM      => R_PREPAY_H.EMS_CHECK_NUM,
                                           P_PAY_SCHEDULE_NUM => R_PREPAY_H.CHECK_REQUEST_NUMBER);
            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS OR NVL(X_ERR_COUNT, 0) > 0 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1044';
               V_ERROR_MSG  := SUBSTRB('创建预付款发票付款计划失败，付款申请编号=' ||
                                       R_PREPAY_H.CHECK_REQUEST_NUMBER ||
                                       '，AP发票号=' || R_PREPAY_H.EMS_CHECK_NUM ||
                                       '，错误：' || X_RETURN_MSG,
                                       1,
                                       1000);
               RAISE ERROR1_EXP;
            END IF;

            UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                         P_RETURN_STA       => G_STATUS_COMPLETE,
                                         P_RETURN_CODE      => V_ERROR_CODE,
                                         P_RETURN_MES       => V_ERROR_MSG,
                                         P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                         P_DO_COMMIT        => 'Y');

            RETCODE := '0';
            ERRBUF  := V_ERROR_MSG;
         ELSE
            V_RETCODE    := G_STATUS_VALIDATE_FAILED;
            V_ERROR_CODE := 'VALIDATE_FAILED';
            V_ERROR_MSG  := '预付款发票已生成但验证失败，AP发票ID=' || V_AP_INVOICE_ID ||
                            '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                            '，HOLDS_COUNT=' || V_HOLDS_COUNT;
            UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                         P_RETURN_STA       => G_STATUS_VALIDATE_FAILED,
                                         P_RETURN_CODE      => V_ERROR_CODE,
                                         P_RETURN_MES       => V_ERROR_MSG,
                                         P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                         P_DO_COMMIT        => 'Y');
            RAISE ERROR1_EXP;
         END IF;
      END LOOP;
   EXCEPTION
      WHEN ERROR1_EXP THEN
         -- 已知业务校验异常：回滚当前单据开放接口/标准导入未提交数据，并回写 HEC 错误状态。
         ROLLBACK;
         RETCODE := '2';
         ERRBUF  := V_ERROR_MSG;
         -- 已导入后的验证失败不回落 ERROR，保留阶段状态便于下次继续验证。
         UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                      P_RETURN_STA       => CASE
                                                               WHEN V_RETCODE = G_STATUS_VALIDATE_FAILED THEN
                                                                G_STATUS_VALIDATE_FAILED
                                                               WHEN V_RETCODE = G_STATUS_IMPORT_SUCCESS OR
                                                                    V_AP_INVOICE_ID IS NOT NULL THEN
                                                                G_STATUS_IMPORT_SUCCESS
                                                               ELSE
                                                                G_STATUS_ERROR
                                                            END,
                                      P_RETURN_CODE      => V_ERROR_CODE,
                                      P_RETURN_MES       => V_ERROR_MSG,
                                      P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                      P_DO_COMMIT        => 'Y');
      WHEN OTHERS THEN
         -- 未预期异常：统一接入错误上下文，保留模块、业务键、请求 ID 和调用栈。
         ROLLBACK;
         V_ERROR_CODE := '1025';
         V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_PREPAY_INVOICE',
                                                     P_BIZ_KEY    => 'CHECK_REQUEST_ID=' || P_CHECK_REQUEST_ID,
                                                     P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                     P_EXTRA_MSG  => '生成预付款发票失败'),
                                 1,
                                 1000);
         RETCODE      := '2';
         ERRBUF       := V_ERROR_MSG;
         UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                      P_RETURN_STA       => CASE
                                                               WHEN V_RETCODE = G_STATUS_VALIDATE_FAILED THEN
                                                                G_STATUS_VALIDATE_FAILED
                                                               WHEN V_RETCODE = G_STATUS_IMPORT_SUCCESS OR
                                                                    V_AP_INVOICE_ID IS NOT NULL THEN
                                                                G_STATUS_IMPORT_SUCCESS
                                                               ELSE
                                                                G_STATUS_ERROR
                                                            END,
                                      P_RETURN_CODE      => V_ERROR_CODE,
                                      P_RETURN_MES       => V_ERROR_MSG,
                                      P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                      P_DO_COMMIT        => 'Y');
   END PROCESS_ONE_PREPAY_INVOICE;

   /*===============================================================
     Program Name:   GET_RCV_INVOICE_QTY
     Author      :   echizen_hua
     Created     :   2026-05-19
     Purpose     :   查询单条 RCV_TRANSACTIONS 的可开票净数量与已开票数量
     Parameters  :
                  in     P_ORG_ID                -- OU（EBS ORGANIZATION_ID），调用前需要切换 MO 上下文
                  in     P_RCV_TRANSACTION_ID    -- 接收事务 ID（顶层 RCV_TRANSACTIONS.TRANSACTION_ID）
                  in     P_RECEIPT_REQUIRED_FLAG -- PO 发运行接收必填标识（PO_LINE_LOCATIONS_ALL.RECEIPT_REQUIRED_FLAG）
                  out    X_QTY_INVOICED          -- 可开票净数量 = 净接收数量 - 已开票数量
                  out    X_BILLED_TXN_QTY        -- 已开票数量

     Return      :   无
     Description :
                  V1.5 2026-05-19 新增。该方法替代 CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY，
                  原方法末尾 EXCEPTION WHEN OTHERS THEN NULL 会吞掉异常并返回 NULL，
                  无法用于 PO 匹配路径的"可开票数量过滤"。
                  该方法调用 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES 前必须先设置 MO 上下文，
                  否则 ORA-01403。调用结束时还原原 OU 上下文，避免对调用方后续 SQL 产生副作用。
                  净接收数量计算口径与 POPULATE_RECT_QTY 一致：
                    接收非必填 + 无任何接收记录 → 0（按"无可开票"处理，不再 NULL）
                    其他场景 → RECEIVED_TXN_QTY + CORRECTED_TXN_QTY - RTV_TXN_QTY

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-19   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE GET_RCV_INVOICE_QTY(P_ORG_ID                IN  NUMBER,
                                 P_RCV_TRANSACTION_ID    IN  NUMBER,
                                 P_RECEIPT_REQUIRED_FLAG IN  VARCHAR2,
                                 X_QTY_INVOICED          OUT NUMBER,
                                 X_BILLED_TXN_QTY        OUT NUMBER) IS
      L_ORDERED_PO    NUMBER; L_CANCEL_PO    NUMBER; L_RECEIVED_PO  NUMBER;
      L_CORRECTED_PO  NUMBER; L_DELIV_PO     NUMBER; L_RTV_PO       NUMBER;
      L_BILLED_PO     NUMBER; L_ACCEPT_PO    NUMBER; L_REJECT_PO    NUMBER;
      L_ORDERED_TXN   NUMBER; L_CANCEL_TXN   NUMBER; L_RECEIVED_TXN NUMBER;
      L_CORRECTED_TXN NUMBER; L_DELIV_TXN    NUMBER; L_RTV_TXN      NUMBER;
      L_BILLED_TXN    NUMBER; L_ACCEPT_TXN   NUMBER; L_REJECT_TXN   NUMBER;
      L_NET_RECVD     NUMBER;
      L_PREV_ORG_ID   NUMBER;
   -- GET_RCV_INVOICE_QTY 主处理开始：保存当前 OU 上下文 → 切换至目标 OU → 调标准 API → 还原上下文。
   BEGIN
      -- 1. 保存原 OU 上下文，结束时统一还原，避免对调用方后续 SQL 产生跨 OU 数据可见性副作用。
      L_PREV_ORG_ID := MO_GLOBAL.GET_CURRENT_ORG_ID;

      -- 2. 切换 MO 上下文到目标 OU，否则 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES 会因 VPD 找不到行而抛 ORA-01403。
      MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID);
      MO_GLOBAL.INIT('SQLAP');

      -- 3. 调用 EBS 标准 API 一次性取齐 PO 维度与 TXN 维度的接收/纠正/退货/已开票数量。
      RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(
         TOP_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
         ORDERED_PO_QTY     => L_ORDERED_PO,
         CANCELLED_PO_QTY   => L_CANCEL_PO,
         RECEIVED_PO_QTY    => L_RECEIVED_PO,
         CORRECTED_PO_QTY   => L_CORRECTED_PO,
         DELIVERED_PO_QTY   => L_DELIV_PO,
         RTV_PO_QTY         => L_RTV_PO,
         BILLED_PO_QTY      => L_BILLED_PO,
         ACCEPTED_PO_QTY    => L_ACCEPT_PO,
         REJECTED_PO_QTY    => L_REJECT_PO,
         ORDERED_TXN_QTY    => L_ORDERED_TXN,
         CANCELLED_TXN_QTY  => L_CANCEL_TXN,
         RECEIVED_TXN_QTY   => L_RECEIVED_TXN,
         CORRECTED_TXN_QTY  => L_CORRECTED_TXN,
         DELIVERED_TXN_QTY  => L_DELIV_TXN,
         RTV_TXN_QTY        => L_RTV_TXN,
         BILLED_TXN_QTY     => L_BILLED_TXN,
         ACCEPTED_TXN_QTY   => L_ACCEPT_TXN,
         REJECTED_TXN_QTY   => L_REJECT_TXN);

      -- 4. 计算净接收数量。口径与 CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY 一致：
      --    4.1 接收非必填 + 无任何接收/纠正记录 → 0（按"无可开票"处理）；
      --    4.2 其他情况 → 净接收 = 接收 + 纠正 - 退货。
      IF NVL(P_RECEIPT_REQUIRED_FLAG, 'N') = 'N'
         AND NVL(L_RECEIVED_TXN, 0) + NVL(L_CORRECTED_TXN, 0) = 0 THEN
         L_NET_RECVD := 0;
      ELSE
         L_NET_RECVD := NVL(L_RECEIVED_TXN, 0)
                        + NVL(L_CORRECTED_TXN, 0)
                        - NVL(L_RTV_TXN, 0);
      END IF;

      -- 5. 输出已开票数量与可开票净数量。
      X_BILLED_TXN_QTY := NVL(L_BILLED_TXN, 0);
      X_QTY_INVOICED   := L_NET_RECVD - X_BILLED_TXN_QTY;

      -- 6. 还原原 OU 上下文。
      IF L_PREV_ORG_ID IS NOT NULL THEN
         MO_GLOBAL.SET_POLICY_CONTEXT('S', L_PREV_ORG_ID);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         -- 7. 异常分支：先尝试还原 OU 上下文，再用 RAISE_APPLICATION_ERROR 抛带 RT_ID 的可定位异常。
         IF L_PREV_ORG_ID IS NOT NULL THEN
            BEGIN
               MO_GLOBAL.SET_POLICY_CONTEXT('S', L_PREV_ORG_ID);
            EXCEPTION
               WHEN OTHERS THEN NULL;
            END;
         END IF;
         RAISE_APPLICATION_ERROR(-20001,
            'GET_RCV_INVOICE_QTY 失败，RT_ID=' || P_RCV_TRANSACTION_ID ||
            '，ORG_ID=' || P_ORG_ID || '，错误：' || SQLERRM);
   END GET_RCV_INVOICE_QTY;

   /*===============================================================
     Program Name:   GET_PO_RECEIPT_LINES
     Author      :   echizen_hua
     Created     :   2026-05-19
     Purpose     :   按可选 PO 号 + 可选物料编码 + OU + 供应商 + 币种 + 接收日期范围查找候选接收事务
     Parameters  :
                  in     P_PO_NUMBER          -- 行上 PO 号（PO_HEADERS_ALL.SEGMENT1）；为空时不限定 PO 号
                  in     P_ITEM_CODE          -- 行上物料编码（MTL_SYSTEM_ITEMS_B.SEGMENT1，主组织维度）；为空时不限定物料
                  in     P_VENDOR_ID          -- 供应商 ID（与 RT.VENDOR_ID 一致过滤）
                  in     P_VENDOR_SITE_ID     -- 供应商地点 ID（与 RT.VENDOR_SITE_ID 一致过滤）
                  in     P_ORG_ID             -- OU（EBS ORGANIZATION_ID）
                  in     P_CURRENCY_CODE      -- 发票币种，与 RT.CURRENCY_CODE 一致
                  in     P_RECEIVE_START_DATE -- 接收开始日期
                  in     P_RECEIVE_END_DATE   -- 接收结束日期
                  out    X_RECEIPT_LINES      -- 候选接收事务集合（按 TRANSACTION_DATE/ID/ROWID 排序）
                  out    X_RETURN_STATUS      -- 返回状态（FND_API.G_RET_STS_*）
                  out    X_RETURN_MSG         -- 返回消息

     Return      :   无
     Description :
                  V1.5 2026-05-19 新增。过滤口径与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 保持一致：
                    1. RT.TRANSACTION_TYPE IN ('RECEIVE','MATCH')，不是 'DELIVER'。
                    2. 物料关联走主组织（MTL_PARAMETERS.MASTER_ORGANIZATION_ID），子库存组织未必维护。
                    3. 仅 VENDOR 来源接收 + 标准 PO + 已审批发运行 + 未关闭/未取消 + 币种一致。
                  本方法不做"可开票数量过滤"，由调用方按事务调 GET_RCV_INVOICE_QTY 进一步过滤。
                  V2.1 2026-06-16 支持 PO 号为空时按接收日期范围匹配全部可开票接收事务，
                  但仍保留供应商、供应商地点、OU、币种和接收日期范围过滤。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
      V1.0      2026-05-19   echizen_hua       Creation
      V2.1      2026-06-16   echizen_hua       PO 号支持为空时按接收日期范围匹配
   ===============================================================*/
   PROCEDURE GET_PO_RECEIPT_LINES(P_PO_NUMBER          IN  VARCHAR2,
                                  P_ITEM_CODE          IN  VARCHAR2,
                                  P_VENDOR_ID          IN  NUMBER,
                                  P_VENDOR_SITE_ID     IN  NUMBER,
                                  P_ORG_ID             IN  NUMBER,
                                  P_CURRENCY_CODE      IN  VARCHAR2,
                                  P_RECEIVE_START_DATE IN  DATE,
                                  P_RECEIVE_END_DATE   IN  DATE,
                                  X_RECEIPT_LINES      OUT T_RECEIPT_LINE_TBL,
                                  X_RETURN_STATUS      OUT VARCHAR2,
                                  X_RETURN_MSG         OUT VARCHAR2) IS
      L_IDX PLS_INTEGER := 0;
   -- GET_PO_RECEIPT_LINES 主处理开始：清空 OUT 集合，按入参拼装游标并 BULK 收集候选事务。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;
      X_RECEIPT_LINES.DELETE;

      -- 1. 候选接收事务查询：与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 第 1182 行过滤口径一致，
      --    通过可选 PO 号 + 可选物料 + 供应商 + OU + 币种 + 日期范围收敛到可开票事务。
      FOR R IN (
         SELECT RT.TRANSACTION_ID         RCV_TRANSACTION_ID,
                RT.PO_HEADER_ID,
                RT.PO_LINE_ID,
                RT.PO_LINE_LOCATION_ID,
                RT.PO_RELEASE_ID,
                RT.AMOUNT                 RT_AMOUNT,
                RT.AMOUNT_BILLED          RT_AMOUNT_BILLED,
                PS.RECEIPT_REQUIRED_FLAG,
                PS.MATCHING_BASIS,
                SH.RECEIPT_NUM            RECEIPT_NUMBER,
                PS.SHIP_TO_LOCATION_ID,
                PL.ITEM_ID                INVENTORY_ITEM_ID,
                PL.ITEM_DESCRIPTION,
                NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE
           FROM RCV_TRANSACTIONS             RT,
                RCV_SHIPMENT_HEADERS         SH,
                PO_HEADERS_ALL               PH,
                PO.PO_LINES_ALL              PL,
                PO_LINE_LOCATIONS_ALL        PS,
                MTL_SYSTEM_ITEMS_B           MSI,
                MTL_PARAMETERS               MP
          WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
            AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
            AND RT.PO_LINE_ID            = PL.PO_LINE_ID
            AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
            AND PL.ITEM_ID               = MSI.INVENTORY_ITEM_ID
            AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
            -- 物料走主组织 SEGMENT1：与项目内 CUX_AP_INVOICE_MATCH_PVT 一致
            AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID
            -- AP MATCH_OPTION='R' 标准接口匹配的是 RECEIVE/MATCH，DELIVER 不参与
            AND RT.TRANSACTION_TYPE      IN ('RECEIVE', 'MATCH')
            AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
            AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
            AND PS.APPROVED_FLAG         = 'Y'
            -- 排除已关闭/取消的 PO 头与发运行
            AND NVL(PH.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'FINALLY CLOSED')
            AND NVL(PS.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'CLOSED FOR INVOICE', 'FINALLY CLOSED')
            AND NVL(PS.CANCEL_FLAG, 'N')    = 'N'
            -- 币种一致：与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 1196 行一致
            AND RT.CURRENCY_CODE         = P_CURRENCY_CODE
            AND (P_PO_NUMBER IS NULL OR PH.SEGMENT1 = P_PO_NUMBER)
            AND (P_ITEM_CODE IS NULL OR MSI.SEGMENT1 = P_ITEM_CODE)
            -- V1.6 2026-05-20 echizen_hua: 补供应商地点过滤，避免同供应商不同地点的接收事务被误匹配。
            AND RT.VENDOR_ID             = P_VENDOR_ID
            AND RT.VENDOR_SITE_ID        = P_VENDOR_SITE_ID
            AND PH.ORG_ID                = P_ORG_ID
            AND TRUNC(RT.TRANSACTION_DATE)
                    BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
          ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID, RT.ROWID)
      LOOP
         -- 2. 命中事务追加到候选集合，由调用方再按 MATCHING_BASIS / 可开票数量过滤。
         L_IDX := L_IDX + 1;
         X_RECEIPT_LINES(L_IDX).RCV_TRANSACTION_ID    := R.RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_HEADER_ID          := R.PO_HEADER_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_ID            := R.PO_LINE_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_LOCATION_ID   := R.PO_LINE_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).PO_RELEASE_ID         := R.PO_RELEASE_ID;
         X_RECEIPT_LINES(L_IDX).RECEIPT_REQUIRED_FLAG := R.RECEIPT_REQUIRED_FLAG;
         X_RECEIPT_LINES(L_IDX).MATCHING_BASIS        := R.MATCHING_BASIS;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT             := R.RT_AMOUNT;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT_BILLED      := R.RT_AMOUNT_BILLED;
         X_RECEIPT_LINES(L_IDX).RECEIPT_NUMBER        := R.RECEIPT_NUMBER;
         X_RECEIPT_LINES(L_IDX).SHIP_TO_LOCATION_ID   := R.SHIP_TO_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).INVENTORY_ITEM_ID     := R.INVENTORY_ITEM_ID;
         X_RECEIPT_LINES(L_IDX).ITEM_DESCRIPTION      := R.ITEM_DESCRIPTION;
         X_RECEIPT_LINES(L_IDX).UNIT_PRICE            := R.UNIT_PRICE;
      END LOOP;

      -- 3. 仅记录命中数量到日志，由调用方根据 COUNT=0 抛错（错误码 1042）。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => 'GET_PO_RECEIPT_LINES 命中候选接收事务数=' || L_IDX ||
                  '，PO_NUMBER=' || P_PO_NUMBER ||
                  '，ITEM_CODE=' || P_ITEM_CODE ||
                  '，VENDOR_ID=' || P_VENDOR_ID ||
                  '，VENDOR_SITE_ID=' || P_VENDOR_SITE_ID ||
                  '，ORG_ID=' || P_ORG_ID ||
                  '，CURRENCY=' || P_CURRENCY_CODE ||
                  '，DATE=' || TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                  '~' || TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD'),
         P_MODULE => 'GET_PO_RECEIPT_LINES',
         P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 4. 异常分支：返回非成功状态并把 SQLERRM 回写 OUT，便于调用方装 1041 错误码。
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('查询 PO 接收事务异常：' || SQLERRM, 1, 2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => X_RETURN_MSG,
            P_MODULE => 'GET_PO_RECEIPT_LINES',
            P_PACKAGE_NAME => G_PKG_NAME);
   END GET_PO_RECEIPT_LINES;

   /*============================================================================
   Procedure :  PROCESS_ONE_REIMB_INVOICE
   Purpose   :  单张 HEC 应付发票生成 AP 发票、验证、付款计划和核销
   ==============================================================================*/
   PROCEDURE PROCESS_ONE_REIMB_INVOICE(RETCODE                OUT VARCHAR2,
                                       ERRBUF                 OUT VARCHAR2,
                                       P_ORG_ID               IN NUMBER,
                                       P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_BATCH_NAME           IN VARCHAR2,
                                       P_LOCK_REQUEST_ID      IN NUMBER DEFAULT NULL) IS
      V_BUDGET_DETAIL_PROFILE VARCHAR2(50);
      V_SET_OF_BOOKS_ID       NUMBER;
      V_CHART_OF_ACCOUNTS_ID  NUMBER;
      V_BASE_CURRENCY_CODE    VARCHAR2(15);
      V_PERIOD_NAME           VARCHAR2(30);
      V_CODE_COMBINATION_ID   NUMBER;
      V_AMOUNT_SUM            NUMBER;
      V_COUNT                 NUMBER;
      V_VENDOR_CODE           VARCHAR2(30);
      V_VENDOR_NAME           VARCHAR2(240);
      V_VENDOR_SITE_CODE      VARCHAR2(15);
      V_VENDOR_TERMS_ID       NUMBER;
      V_BATCH_ERROR_FLAG      VARCHAR2(50);
      V_INVOICES_FETCHED      NUMBER;
      V_INVOICES_CREATED      NUMBER;
      V_PRINT_BATCH           VARCHAR2(50);
      V_CREATE_INVOICES       BOOLEAN;
      V_HOLDS_COUNT           NUMBER;
      V_APPROVAL_STATUS       VARCHAR2(50);
      V_FUNDS_RETURN_CODE     VARCHAR2(50);
      V_IFACE_INVOICE_ID      NUMBER;
      V_AP_INVOICE_ID         NUMBER;
      V_AP_BATCH_ID           AP_INVOICES_ALL.BATCH_ID%TYPE;
      V_PAYMENT_METHOD_CODE   VARCHAR2(30);
      V_DOC_CATEGORY_CODE     VARCHAR2(30);
      V_ERROR_CODE            VARCHAR2(50);
      V_ERROR_MSG             VARCHAR2(1000);
      V_RETCODE               VARCHAR2(50);
      V_EXCHANGE_RATE         NUMBER;
      V_EXCHANGE_DATE         DATE;
      V_EXCHANGE_RATE_TYPE    VARCHAR2(30);
      V_INVOICE_NUMBER        AP_INVOICES_ALL.INVOICE_NUM%TYPE;
      V_ACCOUNT_STR_LIST      VARCHAR2(2000);
      V_ACCOUNT_VALUE         VARCHAR2(1000);
      V_ACCOUNT_LIST_SQL      VARCHAR2(2000);
      L_ACCOUNT_SEGMENT_COUNT NUMBER := 0;
      X_RETURN_STATUS         VARCHAR2(1);
      X_RETURN_MSG            VARCHAR2(2000);
      X_ERR_COUNT             NUMBER;
      X_VENDOR_ID             NUMBER;
      X_VENDOR_SITE_ID        NUMBER;
      X_COUNT                 NUMBER;
      L_IF_BW                 VARCHAR2(50);
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      L_PREPAY_RETCODE        VARCHAR2(10);
      L_PREPAY_ERRBUF         VARCHAR2(1000);
      L_PREPAY_LOCK_STATUS    VARCHAR2(1);
      L_PREPAY_LOCK_MSG       VARCHAR2(4000);
      L_PREPAY_LOCK_COUNT     NUMBER := 0;
      L_PREPAY_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      -- V1.5 2026-05-19 echizen_hua: PO 接收匹配路径新增局部变量
      V_LINE_NO            NUMBER;            -- 跨 HEC 行连续递增的 AP 接口行号
      V_LINE_AMOUNT_TOTAL  NUMBER;            -- 累计行金额，用于记录头行差异和判断是否生成接口行
      L_CCY_PRECISION      NUMBER;            -- 当前发票币种精度（FND_CURRENCIES.PRECISION）
      L_VALID_RT_COUNT     NUMBER;            -- 当前 HEC 行成功 INSERT 的接口行数
      L_QTY_INVOICED       NUMBER;            -- GET_RCV_INVOICE_QTY OUT：可开票净数量
      L_BILLED_QTY         NUMBER;            -- GET_RCV_INVOICE_QTY OUT：已开票数量
      L_QTY_INVOICED_OUT   NUMBER;            -- 写入接口行的 QUANTITY_INVOICED（AMOUNT 分支为 NULL）
      L_UNIT_PRICE_OUT     NUMBER;            -- 写入接口行的 UNIT_PRICE（AMOUNT 分支为 NULL）
      L_AMOUNT_OUT         NUMBER;            -- 写入接口行的 AMOUNT
      L_REMAIN_MATCH_QTY   NUMBER;            -- 当前 HEC PO 行剩余可匹配数量；为空表示 MATCH_QUANTITY 未传、不限制匹配总量
      L_MATCH_QTY_OUT      NUMBER;            -- 当前接收事务实际匹配数量
      L_RECEIPT_LINES      T_RECEIPT_LINE_TBL;-- 候选接收事务集合
      L_LINE_VARIANCE_CLEAR_COUNT NUMBER := 0;-- 清理过期 LINE VARIANCE 挂起数量
      L_LINE_VARIANCE_HOLD_COUNT  NUMBER := 0;-- 验证后未释放 LINE VARIANCE 挂起数量，用于识别头行金额不一致暂挂
      L_AP_HEAD_AMOUNT            NUMBER;      -- 正式 AP 发票头金额，用于识别头行金额不一致暂挂
      L_AP_LINE_AMOUNT_SUM        NUMBER;      -- 正式 AP 发票行合计，用于识别头行金额不一致暂挂
      L_SKIPPED_PO_LINE_COUNT NUMBER := 0;    -- PO 匹配未生成接口行的 HEC 行数
      L_SUCCESS_PO_LINE_COUNT NUMBER := 0;    -- PO 匹配成功生成接口行的 HEC 行数
      L_SKIPPED_PO_LINE_MSG   VARCHAR2(4000); -- PO 跳过行摘要，便于日志和最终错误提示
      L_CURRENT_SKIP_MSG      VARCHAR2(1000); -- 当前 PO 跳过行原因
      L_VALIDATE_WARNING_MSG  VARCHAR2(1000); -- AP 发票已生成但验证未通过时的提示，最终视同发票处理完成
      L_POST_PROCESS_MSG      VARCHAR2(2000); -- AP 发票生成后的验证、付款计划、核销提示，不影响发票接口完成状态
      L_RCV_MATCH_QTY_ID      NUMBER;         -- PO 接收数量预占记录 ID
      L_RCV_MATCH_AVAILABLE_QTY NUMBER;        -- 扣减预占表后的可匹配数量
      L_RCV_MATCH_RESERVED_QTY  NUMBER;        -- 本次实际预占的 PO 接收数量
      L_RCV_MATCH_STATUS      VARCHAR2(1);     -- PO 接收数量预占方法返回状态
      L_RCV_MATCH_MSG         VARCHAR2(2000);  -- PO 接收数量预占方法返回消息
      L_CREATED_BY            NUMBER;          -- AP 接口 CREATED_BY，按 HEC 头 GROUP_ID 解析
      L_USER_ERROR_MSG        VARCHAR2(4000);  -- 费控用户编码解析失败原因
      ERROR1_EXP EXCEPTION;

      -- CUX_REIMB_INVOICE_H.ORG_ID 保存 HR_OPERATING_UNITS.SHORT_CODE；
      -- P_ORG_ID 仍为并发请求传入的 EBS ORGANIZATION_ID，供 AP 标准接口使用。
      CURSOR C_INVOICES_H IS
         SELECT H.ROWID,
                H.INVOICE_INTERFACE_ID,
                H.INVOICE_NUM,
                H.INVOICE_TYPE_LOOKUP_CODE,
                H.BATCH_NAME,
                P_ORG_ID ORG_ID,
                H.ORG_ID SHORT_CODE,
                H.INVOICE_DATE,
                H.GL_DATE,
                -- V1.5 2026-05-19 echizen_hua: PO 接收匹配新增字段，PO 匹配路径据此筛选 RCV_TRANSACTIONS 接收日期范围
                H.RECEIVE_START_DATE,
                H.RECEIVE_END_DATE,
                H.VENDOR_ID,
                H.VENDOR_NUM,
                H.VENDOR_NAME,
                H.VENDOR_SITE_ID,
                H.VENDOR_SITE_CODE,
                H.ENTERED_AMOUNT,
                H.ENTERED_CURRENCY_CODE,
                H.DESCRIPTION,
                H.EXCHANGE_RATE,
                H.EXCHANGE_RATE_TYPE,
                H.EXCHANGE_DATE,
                H.TERMS_ID,
                H.PAYMENT_METHOD_CODE,
                H.CHARGE_FLAG,
                H.LOAD_BATCH,
                H.ATTRIBUTE1,
                H.ATTRIBUTE2,
                H.ATTRIBUTE3,
                H.ATTRIBUTE4,
                H.ATTRIBUTE5,
                H.ATTRIBUTE6,
                H.ATTRIBUTE7,
                H.ATTRIBUTE8,
                H.ATTRIBUTE9,
                H.ATTRIBUTE10,
                H.ATTRIBUTE11,
                H.ATTRIBUTE12,
                H.ATTRIBUTE13,
                H.ATTRIBUTE14,
                H.ATTRIBUTE15,
                H.ATTRIBUTE18,
                H.ATTRIBUTE19,
                H.PROXY_USER,
                H.GROUP_ID,
                H.EMS_INVOICE_ID,
                H.EMS_INVOICE_NUM,
                H.INT_STATUS,
                H.INT_MES,
                H.SOURCE,
                H.OPP_NAME,
                H.ERP_BANK_PARTY_ID,
                H.ERP_BRANCH_PARTY_ID,
                H.OPP_ACCOUNT_CODE,
                H.ERP_USER_ID
          FROM CUX_REIMB_INVOICE_H H
          WHERE H.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR)
            AND EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
                           AND HOU.ORGANIZATION_ID = P_ORG_ID)
         ORDER BY CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE2),
                  H.INVOICE_NUM;

      CURSOR C_INVOICES_L(P_INVOICE_INTERFACE_ID NUMBER) IS
         SELECT ROWNUM NO,
                L.INVOICE_INTERFACE_ID,
                L.INVOICE_LINE_ID,
                L.LINE_NUMBER,
                L.DESCRIPTION,
                L.ENTERED_AMOUNT,
                L.ATTRIBUTE1,
                L.ATTRIBUTE2,
                L.ATTRIBUTE3,
                L.ATTRIBUTE4,
                L.ATTRIBUTE5,
                L.ATTRIBUTE6,
                L.ATTRIBUTE7,
                L.ATTRIBUTE8,
                L.ATTRIBUTE9,
                L.ATTRIBUTE10,
                L.ATTRIBUTE11,
                L.ATTRIBUTE12,
                L.ATTRIBUTE13,
                L.ATTRIBUTE14,
                L.ATTRIBUTE15,
                L.CODE_COMBINATION_ID,
                L.SEGMENT1,
                L.SEGMENT2,
                L.SEGMENT3,
                L.SEGMENT4,
                L.SEGMENT5,
                L.SEGMENT6,
                L.SEGMENT7,
                L.SEGMENT8,
                L.SEGMENT9,
                L.SEGMENT10,
                L.SEGMENT11,
                L.SEGMENT12,
                L.SEGMENT13,
                L.SEGMENT14,
                L.SEGMENT15,
                -- V1.5 2026-05-19 echizen_hua: PO 接收匹配新增字段，行上同时存在 PO_NUMBER 与 ITEM_CODE 时走 PO 匹配路径
                L.PO_NUMBER,
                L.ITEM_CODE,
                L.MATCH_QUANTITY
           FROM CUX_REIMB_INVOICE_L L
         WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

      /*===============================================================
        Program Name:   APPEND_POST_PROCESS_MSG
        Author      :   echizen_hua
        Created     :   2026-06-23
        Purpose     :   追加 AP 发票生成后的后置处理提示
        Parameters  :
                     in     P_MSG -- 后置验证、付款计划或核销处理提示
        Return      :   无
        Description :   标准 AP 发票生成成功后，应付发票接口状态保持 COMPLETE；
                        后续验证、付款计划、核销的失败信息只追加到处理信息。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-23   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE APPEND_POST_PROCESS_MSG(P_MSG IN VARCHAR2) IS
      BEGIN
         -- 1. AP 发票已生成后的后置流程提示统一追加到处理信息，不改变发票接口完成状态。
         IF P_MSG IS NOT NULL THEN
            L_POST_PROCESS_MSG := SUBSTRB(CASE
                                             WHEN L_POST_PROCESS_MSG IS NULL THEN
                                              P_MSG
                                             ELSE
                                              L_POST_PROCESS_MSG || '；' || P_MSG
                                          END,
                                          1,
                                          2000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_MSG,
                                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         END IF;
      END APPEND_POST_PROCESS_MSG;

      /*===============================================================
        Program Name:   CLEAR_LINE_VARIANCE_HOLD
        Author      :   echizen_hua
        Created     :   2026-05-20
        Purpose     :   清理自动税行生成后已经过期的 LINE VARIANCE 挂起
        Parameters  :
                     in     P_INVOICE_ID     -- AP 发票 ID
                     in     P_ACTION_DESC    -- 调用场景描述
        Return      :   无
        Description :   仅当当前包来源发票头金额已经等于 AP 行金额合计时，
                        删除未释放的 LINE VARIANCE 挂起，避免过期挂起影响后续 AP 验证。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-05-20   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID    IN NUMBER,
                                         P_ACTION_DESC   IN VARCHAR2,
                                         X_CLEAR_COUNT   OUT NOCOPY NUMBER) IS
         L_SOURCE          AP_INVOICES_ALL.SOURCE%TYPE;
         L_HEAD_AMOUNT     NUMBER;
         L_LINE_AMOUNT_SUM NUMBER;
      BEGIN
         X_CLEAR_COUNT := 0;

         -- 1. 读取当前 AP 发票来源、头金额和正式行金额合计，作为清理挂起的前置校验。
         SELECT AIA.SOURCE,
                NVL(AIA.INVOICE_AMOUNT, 0),
                (SELECT NVL(SUM(NVL(AIL.AMOUNT, 0)), 0)
                   FROM AP_INVOICE_LINES_ALL AIL
                  WHERE AIL.INVOICE_ID = AIA.INVOICE_ID)
           INTO L_SOURCE,
                L_HEAD_AMOUNT,
                L_LINE_AMOUNT_SUM
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.INVOICE_ID = P_INVOICE_ID;

         -- 2. 只允许处理当前 HEC 导入来源发票，避免误清其它业务来源的标准 AP 挂起。
         IF NVL(L_SOURCE, '#NULL#') <> G_AP_IMPORT_SOURCE THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => P_ACTION_DESC || '，跳过 LINE VARIANCE 挂起清理，非 HEC 导入来源，INVOICE_ID=' ||
                        P_INVOICE_ID || '，SOURCE=' || NVL(L_SOURCE, 'NULL'),
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;

         -- 3. 只有头金额已经等于行金额合计时才清理 LINE VARIANCE，避免掩盖真实金额不平。
         IF NVL(L_HEAD_AMOUNT, 0) <> NVL(L_LINE_AMOUNT_SUM, 0) THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => P_ACTION_DESC || '，跳过 LINE VARIANCE 挂起清理，头行金额仍不一致，INVOICE_ID=' ||
                        P_INVOICE_ID || '，头金额=' || L_HEAD_AMOUNT ||
                        '，行合计=' || L_LINE_AMOUNT_SUM,
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;

         -- 4. 清理当前发票未释放的 LINE VARIANCE 挂起，其它挂起类型保持 AP 标准验证结果不变。
         DELETE FROM AP_HOLDS_ALL AHA
          WHERE AHA.INVOICE_ID = P_INVOICE_ID
            AND AHA.HOLD_LOOKUP_CODE = 'LINE VARIANCE'
            AND AHA.RELEASE_LOOKUP_CODE IS NULL;

         X_CLEAR_COUNT := SQL%ROWCOUNT;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => P_ACTION_DESC || '，LINE VARIANCE 挂起清理完成，INVOICE_ID=' ||
                     P_INVOICE_ID || '，头金额=' || L_HEAD_AMOUNT ||
                     '，行合计=' || L_LINE_AMOUNT_SUM ||
                     '，清理数量=' || X_CLEAR_COUNT,
            P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
            P_PACKAGE_NAME => G_PKG_NAME);
      END CLEAR_LINE_VARIANCE_HOLD;

      /*===============================================================
        Program Name:   UPDATE_REIMB_LINE_STATUS
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   回写报销发票行处理状态
        Parameters  :
                     in     P_INVOICE_LINE_ID -- 报销发票行 ID
                     in     P_PROCESS_STATUS  -- 行处理状态
                     in     P_PROCESS_MSG     -- 行处理信息
        Return      :   无
        Description :   在当前事务中回写成功状态；主事务异常回滚时一并回滚，
                        避免失败单据误保留成功行状态。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID IN NUMBER,
                                         P_PROCESS_STATUS  IN VARCHAR2,
                                         P_PROCESS_MSG     IN VARCHAR2) IS
      BEGIN
         -- 1. 回写当前发票行状态，成功状态随主事务提交，失败状态使用自治事务单独保留。
         UPDATE CUX_REIMB_INVOICE_L L
            SET L.PROCESS_STATUS    = P_PROCESS_STATUS,
                L.PROCESS_MSG       = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE  = SYSDATE,
                L.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                L.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
          WHERE L.INVOICE_LINE_ID = P_INVOICE_LINE_ID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '回写报销发票行处理状态，INVOICE_LINE_ID=' ||
                     P_INVOICE_LINE_ID || '，PROCESS_STATUS=' ||
                     P_PROCESS_STATUS || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'UPDATE_REIMB_LINE_STATUS',
            P_PACKAGE_NAME => G_PKG_NAME);
      END UPDATE_REIMB_LINE_STATUS;

      /*===============================================================
        Program Name:   SAVE_REIMB_LINE_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存报销发票行级处理错误
        Parameters  :
                     in     P_INVOICE_LINE_ID -- 报销发票行 ID
                     in     P_PROCESS_MSG     -- 行级错误信息
        Return      :   无
        Description :   行级校验或接口写入失败后，主事务会 ROLLBACK；
                        本过程使用自治事务保留 PROCESS_STATUS/PROCESS_MSG。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID IN NUMBER,
                                      P_PROCESS_MSG     IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 独立回写错误行，保证生成应付发票主流程回滚后仍能追溯行级失败原因。
         UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID => P_INVOICE_LINE_ID,
                                  P_PROCESS_STATUS  => G_STATUS_ERROR,
                                  P_PROCESS_MSG     => P_PROCESS_MSG);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '回写报销发票行错误失败，INVOICE_LINE_ID=' ||
                        P_INVOICE_LINE_ID || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_REIMB_LINE_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_REIMB_LINE_ERROR;

      /*===============================================================
        Program Name:   SAVE_REIMB_LINES_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存整张报销发票未成功行的错误
        Parameters  :
                     in     P_INVOICE_INTERFACE_ID -- 报销发票头接口 ID
                     in     P_PROCESS_MSG          -- 行级错误信息
        Return      :   无
        Description :   当整张发票未生成任何 AP 接口行时，批量回写仍未完成的行；
                        使用自治事务避免主流程回滚导致行级错误丢失。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_REIMB_LINES_ERROR(P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_PROCESS_MSG          IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 仅回写未成功行，避免覆盖已确认生成 AP 接口行的 COMPLETE 状态。
         UPDATE CUX_REIMB_INVOICE_L L
            SET L.PROCESS_STATUS    = G_STATUS_ERROR,
                L.PROCESS_MSG       = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE  = SYSDATE,
                L.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                L.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
            AND NVL(L.PROCESS_STATUS, G_STATUS_NEW) <> G_STATUS_COMPLETE;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '批量回写报销发票行错误，INVOICE_INTERFACE_ID=' ||
                     P_INVOICE_INTERFACE_ID || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'SAVE_REIMB_LINES_ERROR',
            P_PACKAGE_NAME => G_PKG_NAME);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '批量回写报销发票行错误失败，INVOICE_INTERFACE_ID=' ||
                        P_INVOICE_INTERFACE_ID || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_REIMB_LINES_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_REIMB_LINES_ERROR;
   -- PROCESS_ONE_REIMB_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;
      DBMS_APPLICATION_INFO.SET_CLIENT_INFO(P_ORG_ID);

      -- 1. 按头表主键读取本次锁定的 HEC 应付发票头，后续所有校验和接口写入都围绕当前单据展开。
      FOR R_INVOICES_H IN C_INVOICES_H LOOP
         L_VENDOR_ID      := R_INVOICES_H.VENDOR_ID;
         L_VENDOR_SITE_ID := R_INVOICES_H.VENDOR_SITE_ID;
         L_IF_BW          := NULL;
         V_AP_BATCH_ID    := NULL;
         V_AP_INVOICE_ID  := NULL;
         L_VALIDATE_WARNING_MSG := NULL;
         L_POST_PROCESS_MSG := NULL;
         L_CREATED_BY := GET_USER_ID(R_INVOICES_H.GROUP_ID,
                                     L_USER_ERROR_MSG);
         IF L_CREATED_BY IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := NVL(L_USER_ERROR_MSG,
                                '费控用户编码未匹配当前有效 EBS 用户，GROUP_ID=' ||
                                R_INVOICES_H.GROUP_ID || '，请检查人员是否维护 FND_USER');
            RAISE ERROR1_EXP;
         END IF;

         V_INVOICE_NUMBER := R_INVOICES_H.INVOICE_NUM;
         V_ERROR_MSG      := '开始处理 HEC 应付发票:' || R_INVOICES_H.INVOICE_NUM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

         -- 2. HEC 应付发票生成 AP 标准发票前，必须确认费控已传入待处理付款计划。
         VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       => R_INVOICES_H.INVOICE_NUM,
                                          P_DOC_TYPE      => 'REIMB_INVOICE',
                                          X_RETURN_STATUS => X_RETURN_STATUS,
                                          X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1043';
            V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 1000);
            RAISE ERROR1_EXP;
         END IF;

         -- 3. HEC 员工报销来源可能没有供应商主数据，先按员工和银行信息创建/补齐员工供应商。
         IF R_INVOICES_H.PROXY_USER IN (G_FK_PROXY_CODE, 'HEC')
            AND NVL(TRIM(R_INVOICES_H.ATTRIBUTE12), '#') = '0'
            AND L_VENDOR_ID IS NULL THEN
            -- 3.1 员工报销必须提供员工编号，CREATE_EMPLOYEE_SUPPLIER 按 VENDOR_NUM 匹配 EHR 员工。
            IF TRIM(R_INVOICES_H.VENDOR_NUM) IS NULL THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1000';
               V_ERROR_MSG  := '员工报销供应商信息不完整，ATTRIBUTE12=0 且 VENDOR_ID 为空时，必须传入员工编号 VENDOR_NUM，发票号=' ||
                               R_INVOICES_H.INVOICE_NUM;
               RAISE ERROR1_EXP;
            END IF;

            CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER(X_RETURN_STATUS    => X_RETURN_STATUS,
                                                                 X_RETURN_MSG       => X_RETURN_MSG,
                                                                 X_ERR_COUNT        => X_ERR_COUNT,
                                                                 X_VENDOR_ID        => X_VENDOR_ID,
                                                                 X_VENDOR_SITE_ID   => X_VENDOR_SITE_ID,
                                                                 P_ORG_ID           => R_INVOICES_H.ORG_ID,
                                                                 P_EMPLOYER_NO      => R_INVOICES_H.VENDOR_NUM,
                                                                 P_EMPLOYER_NAME    => R_INVOICES_H.VENDOR_NAME,
                                                                 P_VENDOR_SITE_CODE => R_INVOICES_H.VENDOR_SITE_CODE,
                                                                 P_BANK_ID          => R_INVOICES_H.ERP_BANK_PARTY_ID,
                                                                 P_BRANCH_ID        => R_INVOICES_H.ERP_BRANCH_PARTY_ID,
                                                                 P_BANK_ACCOUNT     => R_INVOICES_H.OPP_ACCOUNT_CODE);

            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF X_RETURN_STATUS = 'S' THEN
               L_VENDOR_ID      := X_VENDOR_ID;
               L_VENDOR_SITE_ID := X_VENDOR_SITE_ID;
            ELSE
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1000';
               V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
               RAISE ERROR1_EXP;
            END IF;
         END IF;

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始验证发票数据合法性，INVOICE_INTERFACE_ID=' ||
                 R_INVOICES_H.INVOICE_INTERFACE_ID, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始验证发票数据合法性', P_PACKAGE_NAME => G_PKG_NAME);

         -- 3. 获取 OU 对应账套、本位币和会计科目结构，后续校验币种、期间和生成组合账户使用。
         BEGIN
            SELECT GSOB.CURRENCY_CODE,
                   GSOB.SET_OF_BOOKS_ID,
                   GSOB.CHART_OF_ACCOUNTS_ID
              INTO V_BASE_CURRENCY_CODE,
                   V_SET_OF_BOOKS_ID,
                   V_CHART_OF_ACCOUNTS_ID
              FROM HR_ALL_ORGANIZATION_UNITS HOU,
                   HR.HR_ORGANIZATION_INFORMATION HOI,
                   GL_SETS_OF_BOOKS GSOB
             WHERE HOU.ORGANIZATION_ID = HOI.ORGANIZATION_ID
               AND (HOI.ORG_INFORMATION_CONTEXT || '') = 'Operating Unit Information'
               AND HOI.ORG_INFORMATION3 = TO_CHAR(GSOB.SET_OF_BOOKS_ID)
               AND HOU.ORGANIZATION_ID = P_ORG_ID;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1023';
               V_ERROR_MSG  := '获取ERP帐套信息错误.';
               RAISE ERROR1_EXP;
         END;

         -- 4. 校验 AP 会计期是否打开，避免标准导入后落入关闭期间导致接口失败。
         BEGIN
            SELECT GPS.PERIOD_NAME
              INTO V_PERIOD_NAME
              FROM GL_PERIOD_STATUSES GPS,
                   FND_APPLICATION FA
             WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
               AND GPS.APPLICATION_ID = FA.APPLICATION_ID
               AND GPS.CLOSING_STATUS = 'O'
               AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
               AND TRUNC(R_INVOICES_H.GL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1006';
               V_ERROR_MSG  := '当前日期所在的AP会计期未打开.';
               RAISE ERROR1_EXP;
         END;

         -- 已导入或验证失败状态不重复写开放接口，直接回查 AP 发票后继续验证。
         IF R_INVOICES_H.INT_STATUS IN
            (G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED) THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_INVOICES_H.INVOICE_NUM
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票已标记导入成功但未回查到正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票已标记导入成功但回查到多张正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
            V_ERROR_CODE := 'IMPORT_SUCCESS';
            V_ERROR_MSG  := '应付发票已导入 AP，继续执行验证，AP发票ID=' || V_AP_INVOICE_ID;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 4.1 标准 AP 发票已存在即视为发票接口处理完成，后续验证、付款计划、核销仅追加处理信息。
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => '0',
                                  P_RETURN_MES           => '发票处理完成，发票编号=' ||
                                                            R_INVOICES_H.INVOICE_NUM ||
                                                            '，AP发票ID=' ||
                                                            V_AP_INVOICE_ID ||
                                                            '；继续执行后续验证、付款计划和核销处理',
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');

            -- 4.2 续跑验证前头行金额已平时，清理自动税行导致的过期 LINE VARIANCE 挂起。
            CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID  => V_AP_INVOICE_ID,
                                     P_ACTION_DESC => '已导入应付发票续跑验证前',
                                     X_CLEAR_COUNT => L_LINE_VARIANCE_CLEAR_COUNT);

            BEGIN
               SELECT NVL(VAL.ATTRIBUTE4, 'N')
                 INTO L_IF_BW
                 FROM FND_FLEX_VALUES_VL VAL,
                      FND_FLEX_VSET_V VSET
                WHERE VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
                  AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                      (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
                  AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_COM'
                  AND VAL.FLEX_VALUE = R_INVOICES_H.SHORT_CODE
                  AND VSET.DEP_VALUE_SET_NAME IS NULL;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
                  V_ERROR_CODE := '1028';
                  V_ERROR_MSG  := '已导入应付发票续跑时获取账套【' ||
                                  R_INVOICES_H.SHORT_CODE ||
                                  '】的【是否启用税务系统进项】信息失败！';
                  RAISE ERROR1_EXP;
            END;

            -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
            SELECT COUNT(1)
              INTO X_COUNT
              FROM APPLSYS.FND_LOOKUP_VALUES VL,
                   APPS.HR_OPERATING_UNITS HOU
             WHERE VL.LANGUAGE = 'ZHS'
               AND VL.LOOKUP_TYPE = 'CUX_BW_VERIFICATION'
               AND VL.END_DATE_ACTIVE IS NULL
               AND VL.LOOKUP_CODE = HOU.SHORT_CODE
               AND HOU.ORGANIZATION_ID = P_ORG_ID;

            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF NVL(L_IF_BW, 'N') = 'Y' AND P_ORG_ID NOT IN (152, 124, 158) THEN
               CUX_AP_INVOICE_BW_PKG.UPDATE_BW_INVOICE(X_RETURN_STATUS        => X_RETURN_STATUS,
                                                       X_RETURN_MSG           => X_RETURN_MSG,
                                                       P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                                       P_INVOICE_ID           => V_AP_INVOICE_ID);
               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF X_RETURN_STATUS <> 'S' THEN
                  V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
                  V_ERROR_CODE := '9000';
                  V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
                  RAISE ERROR1_EXP;
               END IF;
            END IF;
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            -- 5. 发票号在同 OU、同供应商下不能重复，先挡住会导致 AP 标准导入失败的数据。
         SELECT COUNT(1)
           INTO V_COUNT
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.ORG_ID = P_ORG_ID
            AND AIA.VENDOR_ID = L_VENDOR_ID
            AND AIA.INVOICE_NUM = R_INVOICES_H.INVOICE_NUM;

         IF V_COUNT > 0 THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1027';
            V_ERROR_MSG  := '当前供应商发票编码已经存在.';
            RAISE ERROR1_EXP;
         END IF;

         -- 6. 校验供应商和供应商地点，并补齐标准接口需要的供应商编码、名称、地点编码。
         BEGIN
            SELECT SEGMENT1,
                   VENDOR_NAME
              INTO V_VENDOR_CODE,
                   V_VENDOR_NAME
              FROM PO_VENDORS
             WHERE NVL(END_DATE_ACTIVE, SYSDATE) >= SYSDATE
               AND VENDOR_ID = L_VENDOR_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1026';
               V_ERROR_MSG  := '供应商ID:' || L_VENDOR_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- PROCESS_ONE_REIMB_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
         BEGIN
            SELECT VENDOR_SITE_CODE
              INTO V_VENDOR_SITE_CODE
              FROM PO_VENDOR_SITES_ALL
             WHERE VENDOR_ID = L_VENDOR_ID
               AND ORG_ID = R_INVOICES_H.ORG_ID
               AND VENDOR_SITE_ID = L_VENDOR_SITE_ID;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1017';
               V_ERROR_MSG  := '供应商地址' || L_VENDOR_SITE_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- 7. 付款条件和付款方式优先使用 HEC 传入值；缺失时先取供应商地点，地点为空再取供应商头默认付款条件。
         IF R_INVOICES_H.TERMS_ID IS NULL OR R_INVOICES_H.PAYMENT_METHOD_CODE IS NULL THEN
            BEGIN
               SELECT NVL(R_INVOICES_H.TERMS_ID, NVL(PVSA.TERMS_ID, PV.TERMS_ID))
                 INTO V_VENDOR_TERMS_ID
                 FROM PO_VENDOR_SITES_ALL PVSA
                 JOIN PO_VENDORS PV
                   ON PV.VENDOR_ID = PVSA.VENDOR_ID
                 WHERE (PVSA.INACTIVE_DATE IS NULL OR TRUNC(PVSA.INACTIVE_DATE) > TRUNC(SYSDATE))
                   AND PVSA.VENDOR_ID = L_VENDOR_ID
                   AND PVSA.VENDOR_SITE_ID = L_VENDOR_SITE_ID;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '供应商付款条件取值完成，VENDOR_ID=' || L_VENDOR_ID ||
                           '，VENDOR_SITE_ID=' || L_VENDOR_SITE_ID ||
                           '，TERMS_ID=' || V_VENDOR_TERMS_ID,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1028';
                  V_ERROR_MSG  := '查找供应商付款条件ID时出错.';
                  RAISE ERROR1_EXP;
            END;
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            V_VENDOR_TERMS_ID     := R_INVOICES_H.TERMS_ID;
            V_PAYMENT_METHOD_CODE := R_INVOICES_H.PAYMENT_METHOD_CODE;
         END IF;

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF V_VENDOR_TERMS_ID IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1028';
            V_ERROR_MSG  := '没有维护供应商付款条件.';
            RAISE ERROR1_EXP;
         END IF;

         -- 8. 记录发票头金额与 HEC 行金额汇总差异；AP 头金额后续保留 HEC 传入头金额。
         SELECT SUM(NVL(L.ENTERED_AMOUNT, 0))
           INTO V_AMOUNT_SUM
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

         IF V_AMOUNT_SUM != R_INVOICES_H.ENTERED_AMOUNT THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '生成应付发票不再按 HEC 传入头行金额差异阻断，' ||
                        'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                        '，头金额=' || TO_CHAR(R_INVOICES_H.ENTERED_AMOUNT) ||
                        '，行汇总金额=' || TO_CHAR(V_AMOUNT_SUM) ||
                        '，差额=' || TO_CHAR(V_AMOUNT_SUM - NVL(R_INVOICES_H.ENTERED_AMOUNT, 0)),
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 9. 处理外币汇率信息：本位币不传汇率，外币按 HEC 汇率类型转换为 AP 标准值。
         IF R_INVOICES_H.ENTERED_CURRENCY_CODE <> V_BASE_CURRENCY_CODE THEN
            IF UPPER(R_INVOICES_H.EXCHANGE_RATE_TYPE) IN ('USER') THEN
               V_EXCHANGE_RATE      := R_INVOICES_H.EXCHANGE_RATE;
               V_EXCHANGE_DATE      := R_INVOICES_H.EXCHANGE_DATE;
               V_EXCHANGE_RATE_TYPE := 'User';
            ELSE
               V_EXCHANGE_RATE      := NULL;
               V_EXCHANGE_DATE      := R_INVOICES_H.EXCHANGE_DATE;
               V_EXCHANGE_RATE_TYPE := R_INVOICES_H.EXCHANGE_RATE_TYPE;
            END IF;
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            V_EXCHANGE_RATE      := NULL;
            V_EXCHANGE_DATE      := NULL;
            V_EXCHANGE_RATE_TYPE := NULL;
         END IF;

         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT AP_INVOICES_INTERFACE_S.NEXTVAL
           INTO V_IFACE_INVOICE_ID
           FROM DUAL;

         -- 10. 判断当前公司是否启用税务系统进项校验，启用时先执行白名单/税务侧前置校验。
         BEGIN
            SELECT NVL(VAL.ATTRIBUTE4, 'N')
              INTO L_IF_BW
              FROM FND_FLEX_VALUES_VL VAL,
                   FND_FLEX_VSET_V VSET
             WHERE VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
               AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                   (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
               AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_COM'
               AND VAL.FLEX_VALUE = R_INVOICES_H.SHORT_CODE
               AND VSET.DEP_VALUE_SET_NAME IS NULL;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1028';
               V_ERROR_MSG  := '值集【ALPHA_GL_COM】获取账套【' ||
                               R_INVOICES_H.SHORT_CODE ||
                               '】的【是否启用税务系统进项】信息失败！';
               RAISE ERROR1_EXP;
         END;

         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT COUNT(1)
           INTO X_COUNT
           FROM APPLSYS.FND_LOOKUP_VALUES VL,
                APPS.HR_OPERATING_UNITS HOU
          WHERE VL.LANGUAGE = 'ZHS'
            AND VL.LOOKUP_TYPE = 'CUX_BW_VERIFICATION'
            AND VL.END_DATE_ACTIVE IS NULL
            AND VL.LOOKUP_CODE = HOU.SHORT_CODE
            AND HOU.ORGANIZATION_ID = P_ORG_ID;

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF NVL(L_IF_BW, 'N') = 'Y' AND X_COUNT = 0 THEN
            CUX_AP_INVOICE_BW_PKG.CHECK_BW_INVOICE(X_RETURN_STATUS        => X_RETURN_STATUS,
                                                   X_RETURN_MSG           => X_RETURN_MSG,
                                                   P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID);
            IF X_RETURN_STATUS <> 'S' THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '9000';
               V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
               RAISE ERROR1_EXP;
            END IF;
         END IF;

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票数据验证完成', P_PACKAGE_NAME => G_PKG_NAME);

         -- 11. 按当前账套科目结构缓存 HEC 行上的段值表达式，同一发票内不再逐行查询元数据。
         V_ACCOUNT_STR_LIST      := NULL;
         L_ACCOUNT_SEGMENT_COUNT := 0;

         FOR R_LIST IN (SELECT FIF.APPLICATION_COLUMN_NAME,
                               FIF.SEGMENT_NUM
                          FROM APPS.GL_SETS_OF_BOOKS SOB,
                               APPS.FND_ID_FLEX_SEGMENTS_VL FIF,
                               APPS.FND_FLEX_VALUE_SETS FV
                         WHERE SOB.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                           AND FIF.APPLICATION_ID = 101
                           AND FIF.ID_FLEX_CODE = 'GL#'
                           AND FIF.ENABLED_FLAG = 'Y'
                           AND FIF.ID_FLEX_NUM = SOB.CHART_OF_ACCOUNTS_ID
                           AND FIF.FLEX_VALUE_SET_ID = FV.FLEX_VALUE_SET_ID
                         ORDER BY FIF.SEGMENT_NUM) LOOP
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF NOT REGEXP_LIKE(R_LIST.APPLICATION_COLUMN_NAME,
                               '^SEGMENT([1-9]|[12][0-9]|30)$') THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1017';
               V_ERROR_MSG  := '科目段列名不在白名单内，列名=' ||
                               R_LIST.APPLICATION_COLUMN_NAME ||
                               '，SEGMENT_NUM=' || R_LIST.SEGMENT_NUM;
               RAISE ERROR1_EXP;
            END IF;

            L_ACCOUNT_SEGMENT_COUNT := L_ACCOUNT_SEGMENT_COUNT + 1;
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF V_ACCOUNT_STR_LIST IS NULL THEN
               V_ACCOUNT_STR_LIST := R_LIST.APPLICATION_COLUMN_NAME;
            ELSE
               V_ACCOUNT_STR_LIST := V_ACCOUNT_STR_LIST || ' || ''.'' || ' ||
                                     R_LIST.APPLICATION_COLUMN_NAME;
            END IF;
         END LOOP;

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF V_ACCOUNT_STR_LIST IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1017';
            V_ERROR_MSG  := R_INVOICES_H.ORG_ID || '此OU下没有设置科目段信息';
            RAISE ERROR1_EXP;
         END IF;

         V_ACCOUNT_LIST_SQL := 'SELECT ' || V_ACCOUNT_STR_LIST ||
                               ' FROM CUX_REIMB_INVOICE_L RIL WHERE RIL.INVOICE_INTERFACE_ID = :1 AND RIL.INVOICE_LINE_ID = :2';

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '会计科目段表达式缓存完成，SET_OF_BOOKS_ID=' || V_SET_OF_BOOKS_ID ||
                 '，CHART_OF_ACCOUNTS_ID=' || V_CHART_OF_ACCOUNTS_ID ||
                 '，SEGMENT_COUNT=' || L_ACCOUNT_SEGMENT_COUNT, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- V1.5 2026-05-19 echizen_hua: PO 接收匹配路径准备工作
         -- 11.4 行接口写入前置变量初始化：跨 HEC 行连续递增行号 V_LINE_NO，
         --      累计金额 V_LINE_AMOUNT_TOTAL 写头 INVOICE_AMOUNT；
         --      L_CCY_PRECISION 取自 FND_CURRENCIES.PRECISION，避免硬编码 2 位精度。
         V_LINE_NO           := 0;
         V_LINE_AMOUNT_TOTAL := 0;
         BEGIN
            SELECT FC.PRECISION
              INTO L_CCY_PRECISION
              FROM FND_CURRENCIES FC
             WHERE FC.CURRENCY_CODE = R_INVOICES_H.ENTERED_CURRENCY_CODE;
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               -- 找不到币种时按 2 位兜底，与原硬编码精度一致
               L_CCY_PRECISION := 2;
         END;

         -- 12. 逐行生成 AP 发票行接口：读取行段值，再通过 FND_FLEX_EXT 生成 CCID。
         FOR R_INVOICES_L IN C_INVOICES_L(R_INVOICES_H.INVOICE_INTERFACE_ID) LOOP

            -- V1.5 2026-05-19 echizen_hua: PO 接收匹配路径分支判断
            -- 行上存在 PO_NUMBER 时按采购匹配行处理，PO_NUMBER 与可选 ITEM_CODE 走 PO 接收匹配；
            -- PO_NUMBER、ITEM_CODE、MATCH_QUANTITY 均为空且头上接收日期范围完整时，按接收日期范围匹配全部可开票接收记录，
            -- 一条 HEC 行可能展开为多条 AP 接口行（按命中 RCV_TRANSACTIONS 数量）；
            -- MATCH_QUANTITY 为空时匹配全部可开票接收记录，有正数时作为匹配数量上限；
            -- ITEM_CODE 为空且 MATCH_QUANTITY 为空时，按 PO 号匹配接收日期范围内全部可开票接收记录；
            -- 采购匹配信息不完整或无可匹配接收时仅跳过当前 PO 行并打印日志，后续统一判断是否允许生成发票。
            IF R_INVOICES_L.PO_NUMBER IS NOT NULL
               OR (R_INVOICES_L.PO_NUMBER IS NULL AND R_INVOICES_L.ITEM_CODE IS NULL
                   AND R_INVOICES_L.MATCH_QUANTITY IS NULL
                   AND R_INVOICES_H.RECEIVE_START_DATE IS NOT NULL
                   AND R_INVOICES_H.RECEIVE_END_DATE IS NOT NULL) THEN
               IF R_INVOICES_L.MATCH_QUANTITY <= 0
                  OR (R_INVOICES_L.ITEM_CODE IS NULL AND R_INVOICES_L.MATCH_QUANTITY IS NOT NULL) THEN
                  L_CURRENT_SKIP_MSG := SUBSTRB('PO 匹配信息不完整，行号=' ||
                                        R_INVOICES_L.LINE_NUMBER ||
                                        '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                        '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                        '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY, 1, 1000);
                  L_SKIPPED_PO_LINE_COUNT := L_SKIPPED_PO_LINE_COUNT + 1;
                  L_SKIPPED_PO_LINE_MSG := SUBSTRB(L_SKIPPED_PO_LINE_MSG || CASE
                                                  WHEN L_SKIPPED_PO_LINE_MSG IS NULL THEN NULL
                                                  ELSE '；'
                                               END || L_CURRENT_SKIP_MSG, 1, 4000);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_PACKAGE_NAME => G_PKG_NAME);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => L_CURRENT_SKIP_MSG);
                  CONTINUE;
               END IF;

               -- ===== 12.A PO 接收匹配路径 =====
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '行 ' || R_INVOICES_L.LINE_NUMBER ||
                           ' 走 PO 接收匹配路径，PO_NUMBER=' || NVL(R_INVOICES_L.PO_NUMBER, '未传') ||
                           '，ITEM_CODE=' || NVL(R_INVOICES_L.ITEM_CODE, '未传') ||
                           '，MATCH_QUANTITY=' || NVL(TO_CHAR(R_INVOICES_L.MATCH_QUANTITY), '未限制'),
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);

               -- 12.A.1 候选接收事务查询（不含可开票数量过滤）。
               GET_PO_RECEIPT_LINES(
                  P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
                  P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
                  P_VENDOR_ID          => L_VENDOR_ID,
                  P_VENDOR_SITE_ID     => L_VENDOR_SITE_ID,
                  P_ORG_ID             => P_ORG_ID,
                  P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                  P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
                  P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
                  X_RECEIPT_LINES      => L_RECEIPT_LINES,
                  X_RETURN_STATUS      => X_RETURN_STATUS,
                  X_RETURN_MSG         => X_RETURN_MSG);

               -- 1041：PO 接收事务查询执行失败
               IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1041';
                  V_ERROR_MSG  := SUBSTRB('查询 PO 接收事务失败，行号=' ||
                                  R_INVOICES_L.LINE_NUMBER || '：' || X_RETURN_MSG, 1, 1000);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
               END IF;

               -- 12.A.1.1 未找到候选接收事务时仅跳过当前 PO 行。
               --         多行 PO 单据只要后续存在成功生成接口行的记录，即允许继续生成发票。
               IF L_RECEIPT_LINES.COUNT = 0 THEN
                  L_CURRENT_SKIP_MSG := SUBSTRB('未匹配到可开票接收事务，行号=' ||
                                        R_INVOICES_L.LINE_NUMBER ||
                                        '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                        '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                        '，接收日期范围=' ||
                                        TO_CHAR(R_INVOICES_H.RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                                        '~' ||
                                        TO_CHAR(R_INVOICES_H.RECEIVE_END_DATE, 'YYYY-MM-DD'), 1, 1000);
                  L_SKIPPED_PO_LINE_COUNT := L_SKIPPED_PO_LINE_COUNT + 1;
                  L_SKIPPED_PO_LINE_MSG := SUBSTRB(L_SKIPPED_PO_LINE_MSG || CASE
                                                  WHEN L_SKIPPED_PO_LINE_MSG IS NULL THEN NULL
                                                  ELSE '；'
                                               END || L_CURRENT_SKIP_MSG, 1, 4000);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_PACKAGE_NAME => G_PKG_NAME);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => L_CURRENT_SKIP_MSG);
                  CONTINUE;
               END IF;

               -- 12.A.2 遍历候选事务，按 MATCHING_BASIS 分支算 QTY/UNIT_PRICE/AMOUNT，
               --        可开票数量/金额 <= 0 的事务跳过，其余生成 AP 接口行。
               --        MATCH_QUANTITY 为空时不设置剩余数量上限，匹配全部可开票接收事务。
               L_VALID_RT_COUNT := 0;
               L_REMAIN_MATCH_QTY := CASE
                                        WHEN R_INVOICES_L.MATCH_QUANTITY > 0 THEN R_INVOICES_L.MATCH_QUANTITY
                                        ELSE NULL
                                      END;
               FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
                  -- 12.A.2.0 当前 HEC 行匹配数量已用完时，停止继续匹配后续接收事务。
                  IF L_REMAIN_MATCH_QTY IS NOT NULL
                     AND L_REMAIN_MATCH_QTY <= 0 THEN
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => 'HEC PO 行匹配数量已用完，停止继续匹配接收事务，行号=' ||
                                 R_INVOICES_L.LINE_NUMBER ||
                                 '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                 '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                 '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY,
                        P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                        P_PACKAGE_NAME => G_PKG_NAME);
                     EXIT;
                  END IF;

                  -- 12.A.2.1 调标准 API 取可开票净数量（含 OU 上下文切换 + 还原）
                  GET_RCV_INVOICE_QTY(
                     P_ORG_ID                => P_ORG_ID,
                     P_RCV_TRANSACTION_ID    => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                     P_RECEIPT_REQUIRED_FLAG => L_RECEIPT_LINES(I).RECEIPT_REQUIRED_FLAG,
                     X_QTY_INVOICED          => L_QTY_INVOICED,
                     X_BILLED_TXN_QTY        => L_BILLED_QTY);

                  -- 12.A.2.2 按 MATCHING_BASIS 分支：AMOUNT 用接收净金额，QUANTITY 用可开票数量 × 单价
                  IF L_RECEIPT_LINES(I).MATCHING_BASIS = 'AMOUNT' THEN
                     -- AMOUNT 匹配：可开票净金额 = 接收金额 - 已开票金额
                     L_AMOUNT_OUT := ROUND(
                                       NVL(L_RECEIPT_LINES(I).RT_AMOUNT, 0)
                                       - NVL(L_RECEIPT_LINES(I).RT_AMOUNT_BILLED, 0),
                                       L_CCY_PRECISION);
                     L_QTY_INVOICED_OUT := NULL;
                     L_UNIT_PRICE_OUT   := NULL;

                     IF L_AMOUNT_OUT <= 0 THEN
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '跳过 AMOUNT 已全部开票事务，RT_ID=' ||
                                    L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，可开票金额=' || L_AMOUNT_OUT,
                           P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                           P_PACKAGE_NAME => G_PKG_NAME);
                        CONTINUE;
                     END IF;
                  ELSE
                     -- QUANTITY 匹配：MATCH_QUANTITY 为空时匹配全部可开票数量；有值时按剩余数量截断，防止超额匹配。
                     IF NVL(L_QTY_INVOICED, 0) <= 0 THEN
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '跳过 QTY 已全部开票事务，RT_ID=' ||
                                    L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，QTY_INVOICED=' || L_QTY_INVOICED,
                           P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                           P_PACKAGE_NAME => G_PKG_NAME);
                        CONTINUE;
                     END IF;
                     L_MATCH_QTY_OUT := CASE
                                           WHEN L_REMAIN_MATCH_QTY IS NULL THEN L_QTY_INVOICED
                                           ELSE LEAST(L_QTY_INVOICED, L_REMAIN_MATCH_QTY)
                                        END;
                     IF NVL(L_MATCH_QTY_OUT, 0) <= 0 THEN
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '跳过 QTY 匹配数量为 0 的事务，RT_ID=' ||
                                    L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，QTY_INVOICED=' || L_QTY_INVOICED ||
                                    '，剩余 MATCH_QUANTITY=' || L_REMAIN_MATCH_QTY,
                           P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                           P_PACKAGE_NAME => G_PKG_NAME);
                        CONTINUE;
                     END IF;

                     -- 12.A.2.2.1 QUANTITY 匹配写接口行前，先按接收事务预占可开票数量，防止并发或多行重复占用。
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY(
                        P_REQUEST_ID           => P_LOCK_REQUEST_ID,
                        P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                        P_INVOICE_LINE_ID      => R_INVOICES_L.INVOICE_LINE_ID,
                        P_INVOICE_NUM          => R_INVOICES_H.INVOICE_NUM,
                        P_SOURCE_ID            => R_INVOICES_H.EMS_INVOICE_ID,
                        P_SOURCE_LINE_ID       => R_INVOICES_L.INVOICE_LINE_ID,
                        P_RCV_TRANSACTION_ID   => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                        P_PO_HEADER_ID         => L_RECEIPT_LINES(I).PO_HEADER_ID,
                        P_PO_LINE_ID           => L_RECEIPT_LINES(I).PO_LINE_ID,
                        P_PO_LINE_LOCATION_ID  => L_RECEIPT_LINES(I).PO_LINE_LOCATION_ID,
                        P_PO_DISTRIBUTION_ID   => NULL,
                        P_ORG_ID               => P_ORG_ID,
                        P_VENDOR_ID            => L_VENDOR_ID,
                        P_MATCHING_BASIS       => L_RECEIPT_LINES(I).MATCHING_BASIS,
                        P_ERP_AVAILABLE_QTY    => L_QTY_INVOICED,
                        P_EXPECT_MATCH_QTY     => L_MATCH_QTY_OUT,
                        P_UNIT_PRICE           => L_RECEIPT_LINES(I).UNIT_PRICE,
                        X_MATCH_QTY_ID         => L_RCV_MATCH_QTY_ID,
                        X_AVAILABLE_QTY        => L_RCV_MATCH_AVAILABLE_QTY,
                        X_RESERVED_QTY         => L_RCV_MATCH_RESERVED_QTY,
                        X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
                        X_RETURN_MSG           => L_RCV_MATCH_MSG);

                     IF L_RCV_MATCH_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1043';
                        V_ERROR_MSG  := SUBSTRB('PO 接收数量预占失败，行号=' ||
                                                R_INVOICES_L.LINE_NUMBER ||
                                                '，RT_ID=' ||
                                                L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                                '，错误：' || L_RCV_MATCH_MSG,
                                                1,
                                                1000);
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                     END IF;

                     IF NVL(L_RCV_MATCH_RESERVED_QTY, 0) <= 0 THEN
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '跳过 QTY 预占后无剩余数量的事务，RT_ID=' ||
                                    L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，标准可开票数量=' || L_QTY_INVOICED ||
                                    '，预占后可用数量=' || L_RCV_MATCH_AVAILABLE_QTY ||
                                    '，期望匹配数量=' || L_MATCH_QTY_OUT ||
                                    '，说明=' || L_RCV_MATCH_MSG,
                           P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                           P_PACKAGE_NAME => G_PKG_NAME);
                        CONTINUE;
                     END IF;

                     L_QTY_INVOICED_OUT := L_RCV_MATCH_RESERVED_QTY;
                     L_UNIT_PRICE_OUT   := L_RECEIPT_LINES(I).UNIT_PRICE;
                     L_AMOUNT_OUT       := ROUND(L_QTY_INVOICED_OUT * L_RECEIPT_LINES(I).UNIT_PRICE,
                                                 L_CCY_PRECISION);
                     IF L_REMAIN_MATCH_QTY IS NOT NULL THEN
                        L_REMAIN_MATCH_QTY := L_REMAIN_MATCH_QTY - L_QTY_INVOICED_OUT;
                     END IF;
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => 'PO 接收事务匹配数量确认，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，可开票数量=' || L_QTY_INVOICED ||
                                 '，预占后可用数量=' || L_RCV_MATCH_AVAILABLE_QTY ||
                                 '，预占记录ID=' || L_RCV_MATCH_QTY_ID ||
                                 '，本次匹配数量=' || L_QTY_INVOICED_OUT ||
                                 '，剩余 MATCH_QUANTITY=' || NVL(TO_CHAR(L_REMAIN_MATCH_QTY), '未限制') ||
                                 '，单价=' || L_UNIT_PRICE_OUT ||
                                 '，金额=' || L_AMOUNT_OUT,
                        P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  END IF;

                  -- 12.A.2.3 写入 AP 发票行开放接口（MATCH_OPTION='R'）。
                  L_VALID_RT_COUNT := L_VALID_RT_COUNT + 1;
                  V_LINE_NO        := V_LINE_NO + 1;
                  BEGIN
                     INSERT INTO AP_INVOICE_LINES_INTERFACE
                        (ATTRIBUTE11,
                         ATTRIBUTE12,
                         INVOICE_ID,
                         INVOICE_LINE_ID,
                         LINE_NUMBER,
                         LINE_TYPE_LOOKUP_CODE,
                         AMOUNT,
                         ACCOUNTING_DATE,
                         DESCRIPTION,
                         MATCH_OPTION,
                         PO_HEADER_ID,
                         PO_LINE_ID,
                         PO_LINE_LOCATION_ID,
                         PO_DISTRIBUTION_ID,
                         PO_RELEASE_ID,
                         RCV_TRANSACTION_ID,
                         RECEIPT_NUMBER,
                         SHIP_TO_LOCATION_ID,
                         INVENTORY_ITEM_ID,
                         ITEM_DESCRIPTION,
                         QUANTITY_INVOICED,
                         UNIT_PRICE,
                         LAST_UPDATED_BY,
                         LAST_UPDATE_DATE,
                         LAST_UPDATE_LOGIN,
                         CREATED_BY,
                         CREATION_DATE,
                         ORG_ID,
                         ATTRIBUTE2,
                         ATTRIBUTE3,
                         ATTRIBUTE4,
                         ATTRIBUTE13,
                         ATTRIBUTE14)
                     VALUES
                        (R_INVOICES_H.INVOICE_INTERFACE_ID,
                         R_INVOICES_L.INVOICE_LINE_ID,
                         V_IFACE_INVOICE_ID,
                         AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                         V_LINE_NO,
                         'ITEM',
                         L_AMOUNT_OUT,
                         R_INVOICES_H.GL_DATE,
                         SUBSTRB(R_INVOICES_L.DESCRIPTION, 1, 200),
                         'R',
                         L_RECEIPT_LINES(I).PO_HEADER_ID,
                         L_RECEIPT_LINES(I).PO_LINE_ID,
                         L_RECEIPT_LINES(I).PO_LINE_LOCATION_ID,
                         NULL,
                         L_RECEIPT_LINES(I).PO_RELEASE_ID,
                         L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                         L_RECEIPT_LINES(I).RECEIPT_NUMBER,
                         L_RECEIPT_LINES(I).SHIP_TO_LOCATION_ID,
                         L_RECEIPT_LINES(I).INVENTORY_ITEM_ID,
                         L_RECEIPT_LINES(I).ITEM_DESCRIPTION,
                         L_QTY_INVOICED_OUT,
                         L_UNIT_PRICE_OUT,
                         FND_GLOBAL.USER_ID,
                         SYSDATE,
                         -1,
                         L_CREATED_BY,
                         SYSDATE,
                         R_INVOICES_H.ORG_ID,
                         R_INVOICES_L.ATTRIBUTE2,
                         R_INVOICES_L.ATTRIBUTE3,
                         R_INVOICES_L.ATTRIBUTE4,
                         R_INVOICES_L.ATTRIBUTE13,
                         R_INVOICES_L.ATTRIBUTE14);
                  EXCEPTION
                     WHEN OTHERS THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1030';
                        V_ERROR_MSG  := '在写入PO匹配行到AP_INVOICE_LINES_INTERFACE时出错，RT_ID=' ||
                                        L_RECEIPT_LINES(I).RCV_TRANSACTION_ID || '，' ||
                                        SQLCODE || SQLERRM;
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                  END;

                  V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + L_AMOUNT_OUT;
               END LOOP;

               -- 12.A.3 候选接收事务均不可开票时仅跳过当前 PO 行，等待其它行继续生成。
               IF L_VALID_RT_COUNT = 0 THEN
                  L_CURRENT_SKIP_MSG := SUBSTRB('候选接收事务均已全部开票或无可开票数量金额，行号=' ||
                                        R_INVOICES_L.LINE_NUMBER ||
                                        '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                        '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE, 1, 1000);
                  L_SKIPPED_PO_LINE_COUNT := L_SKIPPED_PO_LINE_COUNT + 1;
                  L_SKIPPED_PO_LINE_MSG := SUBSTRB(L_SKIPPED_PO_LINE_MSG || CASE
                                                  WHEN L_SKIPPED_PO_LINE_MSG IS NULL THEN NULL
                                                  ELSE '；'
                                               END || L_CURRENT_SKIP_MSG, 1, 4000);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_PACKAGE_NAME => G_PKG_NAME);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => L_CURRENT_SKIP_MSG);
                  CONTINUE;
               END IF;

               L_SUCCESS_PO_LINE_COUNT := L_SUCCESS_PO_LINE_COUNT + 1;
               UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_STATUS  => G_STATUS_COMPLETE,
                                        P_PROCESS_MSG     => 'PO 匹配行已生成 AP 接口行，生成接口行数=' ||
                                                             L_VALID_RT_COUNT);

            ELSE
               -- ===== 12.B 原有费用报销路径（保持业务逻辑不变）=====

               -- 12.B.1 按当前账套会计科目结构动态读取 HEC 行上的段值，保持不同账套结构兼容。
               BEGIN
                  EXECUTE IMMEDIATE V_ACCOUNT_LIST_SQL
                     INTO V_ACCOUNT_VALUE
                     USING R_INVOICES_L.INVOICE_INTERFACE_ID,
                           R_INVOICES_L.INVOICE_LINE_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1017';
                     V_ERROR_MSG  := R_INVOICES_L.INVOICE_LINE_ID ||
                                     '发票接口行组合科目段失败，错误：' || SQLERRM;
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
               END;

               -- 12.B.2 将拼接后的段值转换成标准会计科目组合 ID，失败时直接终止当前发票。
               V_CODE_COMBINATION_ID := FND_FLEX_EXT.GET_CCID(APPLICATION_SHORT_NAME => 'SQLGL',
                                                              KEY_FLEX_CODE          => 'GL#',
                                                              STRUCTURE_NUMBER       => V_CHART_OF_ACCOUNTS_ID,
                                                              VALIDATION_DATE        => NULL,
                                                              CONCATENATED_SEGMENTS  => V_ACCOUNT_VALUE);

               IF V_CODE_COMBINATION_ID = 0 THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1029';
                  V_ERROR_MSG  := FND_MESSAGE.GET || '|' || V_CHART_OF_ACCOUNTS_ID ||
                                  '|' || V_ACCOUNT_VALUE || '|系统生成帐户组合错误.';
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
               END IF;

               -- V1.5 2026-05-19 echizen_hua: 行号取值由原 R_INVOICES_L.NO 改为
               -- 跨 HEC 行连续递增的 V_LINE_NO，与 PO 匹配路径共享同一序列；
               -- 其他列与值保持原 INSERT 不变。
               V_LINE_NO := V_LINE_NO + 1;

               -- 12.B.3 写入 AP 发票行开放接口，保留 HEC 头行来源 ID 便于后续追溯。
               BEGIN
                  INSERT INTO AP_INVOICE_LINES_INTERFACE
                     (ATTRIBUTE11,
                      ATTRIBUTE12,
                      INVOICE_ID,
                      INVOICE_LINE_ID,
                      LINE_NUMBER,
                      LINE_TYPE_LOOKUP_CODE,
                      AMOUNT,
                      ACCOUNTING_DATE,
                      DESCRIPTION,
                      DIST_CODE_COMBINATION_ID,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_DATE,
                      LAST_UPDATE_LOGIN,
                      CREATED_BY,
                      CREATION_DATE,
                      ORG_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4,
                      ATTRIBUTE13,
                      ATTRIBUTE14)
                  VALUES
                     (R_INVOICES_H.INVOICE_INTERFACE_ID,
                      R_INVOICES_L.INVOICE_LINE_ID,
                      V_IFACE_INVOICE_ID,
                      AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                      V_LINE_NO,
                      'ITEM',
                      R_INVOICES_L.ENTERED_AMOUNT,
                      R_INVOICES_H.GL_DATE,
                      SUBSTRB(R_INVOICES_L.DESCRIPTION, 1, 200),
                      V_CODE_COMBINATION_ID,
                      FND_GLOBAL.USER_ID,
                      SYSDATE,
                      -1,
                      L_CREATED_BY,
                      SYSDATE,
                      R_INVOICES_H.ORG_ID,
                      R_INVOICES_L.ATTRIBUTE2,
                      R_INVOICES_L.ATTRIBUTE3,
                      R_INVOICES_L.ATTRIBUTE4,
                      R_INVOICES_L.ATTRIBUTE13,
                      R_INVOICES_L.ATTRIBUTE14);
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1030';
                     V_ERROR_MSG  := '在写入记录到AP_INVOICE_LINES_INTERFACE中时出错.' ||
                                     SQLCODE || SQLERRM;
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
               END;

               V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + NVL(R_INVOICES_L.ENTERED_AMOUNT, 0);
               UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_STATUS  => G_STATUS_COMPLETE,
                                        P_PROCESS_MSG     => '费用行已生成 AP 接口行，AP接口行号=' ||
                                                             V_LINE_NO);
            END IF;
          END LOOP;

          -- 12.1 若全部 HEC 行均未生成 AP 接口行，则禁止写入空发票头。
          IF V_LINE_NO = 0 THEN
             V_RETCODE    := G_STATUS_ERROR;
             V_ERROR_CODE := '1042';
             V_ERROR_MSG  := SUBSTRB('所有发票行均未生成 AP 接口行，无法生成应付发票。未匹配 PO 行数=' ||
                             L_SKIPPED_PO_LINE_COUNT ||
                             '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                             '，未匹配明细=' || L_SKIPPED_PO_LINE_MSG,
                             1,
                             1000);
             SAVE_REIMB_LINES_ERROR(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                    P_PROCESS_MSG          => V_ERROR_MSG);
             RAISE ERROR1_EXP;
          END IF;

          -- 12.2 若所有 PO 行均未生成接口行，则禁止继续写入发票头。
          --      避免 PO 全失败时被非 PO 费用行误放行。
          IF L_SKIPPED_PO_LINE_COUNT > 0 AND L_SUCCESS_PO_LINE_COUNT = 0 THEN
             V_RETCODE    := G_STATUS_ERROR;
             V_ERROR_CODE := '1042';
             V_ERROR_MSG  := SUBSTRB('所有 PO 行均未成功匹配接收并生成 AP 接口行，无法生成应付发票。未匹配 PO 行数=' ||
                             L_SKIPPED_PO_LINE_COUNT ||
                             '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                             '，已生成接口行数=' || V_LINE_NO ||
                             '，未匹配明细=' || L_SKIPPED_PO_LINE_MSG,
                             1,
                             1000);
             RAISE ERROR1_EXP;
          END IF;

          -- 12.3 存在 PO 行被跳过但已有其它 PO 行生成接口时，仅打印汇总日志并继续生成发票。
          IF L_SKIPPED_PO_LINE_COUNT > 0 THEN
             CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                P_MSG => '部分 PO 行未匹配接收事务，已跳过并继续生成发票，' ||
                         'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                         '，跳过行数=' || L_SKIPPED_PO_LINE_COUNT ||
                         '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                         '，已生成接口行数=' || V_LINE_NO ||
                         '，未匹配明细=' || L_SKIPPED_PO_LINE_MSG,
                P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                P_PACKAGE_NAME => G_PKG_NAME);
             CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                P_MSG => '部分 PO 行未匹配接收事务，已跳过并继续生成发票，跳过行数=' ||
                         L_SKIPPED_PO_LINE_COUNT ||
                         '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                         '，已生成接口行数=' || V_LINE_NO,
                P_PACKAGE_NAME => G_PKG_NAME);
          END IF;

          -- V1.5 2026-05-19 echizen_hua: 头循环结束后差额信息日志（方案 A：不报错）
         -- 当 PO 匹配路径动态计算金额与 HEC 传入头金额不一致时，仅记录日志；
         -- AP 头金额保留 HEC 传入金额，由 AP 验证产生头行金额不一致暂挂。
         IF V_LINE_AMOUNT_TOTAL <> NVL(R_INVOICES_H.ENTERED_AMOUNT, 0) THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => 'PO 匹配后行金额合计与 HEC 传入金额不一致，' ||
                        'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                        '，行合计=' || TO_CHAR(V_LINE_AMOUNT_TOTAL) ||
                        '，HEC 传入=' || TO_CHAR(R_INVOICES_H.ENTERED_AMOUNT) ||
                        '，差额=' || TO_CHAR(V_LINE_AMOUNT_TOTAL - NVL(R_INVOICES_H.ENTERED_AMOUNT, 0)),
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         V_BUDGET_DETAIL_PROFILE := NVL(R_INVOICES_H.ATTRIBUTE1, 'N');

         -- 12. 写入 AP 发票头开放接口；GROUP_ID 使用 HEC 头接口 ID，确保后续导入只处理当前发票。
         BEGIN
            INSERT INTO AP_INVOICES_INTERFACE
               (INVOICE_ID,
                INVOICE_NUM,
                INVOICE_TYPE_LOOKUP_CODE,
                INVOICE_DATE,
                VENDOR_ID,
                VENDOR_NUM,
                VENDOR_NAME,
                VENDOR_SITE_ID,
                VENDOR_SITE_CODE,
                INVOICE_AMOUNT,
                INVOICE_CURRENCY_CODE,
                EXCHANGE_RATE,
                EXCHANGE_RATE_TYPE,
                EXCHANGE_DATE,
                TERMS_ID,
                TERMS_NAME,
                DESCRIPTION,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
                CREATION_DATE,
                CREATED_BY,
                STATUS,
                SOURCE,
                GROUP_ID,
                REQUEST_ID,
                PAYMENT_METHOD_LOOKUP_CODE,
                PAY_GROUP_LOOKUP_CODE,
                GOODS_RECEIVED_DATE,
                INVOICE_RECEIVED_DATE,
                GL_DATE,
                ORG_ID,
                TERMS_DATE,
                DOC_CATEGORY_CODE,
                ATTRIBUTE_CATEGORY,
                ATTRIBUTE1,
                ATTRIBUTE2,
                ATTRIBUTE3,
                ATTRIBUTE4,
                ATTRIBUTE5,
                ATTRIBUTE14,
                ATTRIBUTE9,
                ATTRIBUTE10,
                ATTRIBUTE13,
                ATTRIBUTE12)
            VALUES
               (V_IFACE_INVOICE_ID,
                R_INVOICES_H.INVOICE_NUM,
                NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT'),
                R_INVOICES_H.INVOICE_DATE,
                L_VENDOR_ID,
                V_VENDOR_CODE,
                V_VENDOR_NAME,
                L_VENDOR_SITE_ID,
                V_VENDOR_SITE_CODE,
                -- V2.0 2026-06-16 echizen_hua: AP 头金额保留 HEC 传入头金额，
                -- 行金额按实际 PO 可匹配数量生成；差异交由 AP 验证产生头行金额不一致暂挂。
                R_INVOICES_H.ENTERED_AMOUNT,
                R_INVOICES_H.ENTERED_CURRENCY_CODE,
                V_EXCHANGE_RATE,
                V_EXCHANGE_RATE_TYPE,
                V_EXCHANGE_DATE,
                V_VENDOR_TERMS_ID,
                NULL,
                SUBSTRB(R_INVOICES_H.DESCRIPTION, 1, 200),
                SYSDATE,
                FND_GLOBAL.USER_ID,
                -1,
                SYSDATE,
                L_CREATED_BY,
                NULL,
                G_AP_IMPORT_SOURCE,
                R_INVOICES_H.INVOICE_INTERFACE_ID,
                FND_GLOBAL.CONC_REQUEST_ID,
                NVL(V_PAYMENT_METHOD_CODE, NULL),
                NULL,
                R_INVOICES_H.INVOICE_DATE,
                R_INVOICES_H.INVOICE_DATE,
                R_INVOICES_H.GL_DATE,
                R_INVOICES_H.ORG_ID,
                R_INVOICES_H.INVOICE_DATE,
                V_DOC_CATEGORY_CODE,
                NULL,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.OPP_NAME END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE TO_CHAR(R_INVOICES_H.ERP_BANK_PARTY_ID) END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE TO_CHAR(R_INVOICES_H.ERP_BRANCH_PARTY_ID) END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.OPP_ACCOUNT_CODE END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE TO_CHAR(R_INVOICES_H.ERP_USER_ID) END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.ATTRIBUTE19 END,
                R_INVOICES_H.ATTRIBUTE9,
                R_INVOICES_H.ATTRIBUTE10,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.ATTRIBUTE18 END,
                R_INVOICES_H.ATTRIBUTE12);
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1030';
               V_ERROR_MSG  := '在写入记录到AP_INVOICES_INTERFACE中时出错.' ||
                               SQLCODE || SQLERRM;
               RAISE ERROR1_EXP;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票插入ERP接口表完成', P_PACKAGE_NAME => G_PKG_NAME);
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始提交标准API创建发票', P_PACKAGE_NAME => G_PKG_NAME);

         -- 13. 调用 AP 标准导入 API，从开放接口生成正式 AP 发票。
         V_CREATE_INVOICES := AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES(P_BATCH_NAME           => P_BATCH_NAME,
                                                                     P_GL_DATE              => NULL,
                                                                     P_HOLD_CODE            => NULL,
                                                                     P_HOLD_REASON          => NULL,
                                                                     P_COMMIT_CYCLES        => NULL,
                                                                     P_SOURCE               => G_AP_IMPORT_SOURCE,
                                                                     P_GROUP_ID             => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                                                     P_ORG_ID               => NULL,
                                                                     P_CONC_REQUEST_ID      => FND_GLOBAL.CONC_REQUEST_ID,
                                                                     P_DEBUG_SWITCH         => NULL,
                                                                     P_BATCH_ERROR_FLAG     => V_BATCH_ERROR_FLAG,
                                                                     P_INVOICES_FETCHED     => V_INVOICES_FETCHED,
                                                                     P_INVOICES_CREATED     => V_INVOICES_CREATED,
                                                                      -- 13.1 AP 导入总金额与接口头 INVOICE_AMOUNT 保持一致，使用 HEC 传入头金额。
                                                                      P_TOTAL_INVOICE_AMOUNT => R_INVOICES_H.ENTERED_AMOUNT,
                                                                     P_PRINT_BATCH          => V_PRINT_BATCH,
                                                                     P_CALLING_SEQUENCE     => NULL);

         -- 14. 标准导入成功后回查 AP 发票 ID；启用税务进项时同步更新税务系统关联信息。
         IF V_CREATE_INVOICES AND V_INVOICES_CREATED != 0 THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_INVOICES_H.INVOICE_NUM
                  /**
                   * @Description
                      v1.1 2026-05-07 16:10:00 补充 ORG_ID 条件，避免跨 OU 相同发票号回查错单。
                   * @Author echizen_hua
                   * @Date 2026-05-07 16:10:00
                   **/
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票导入成功后未回查到正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票导入成功后回查到多张正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票导入回查成功，INVOICE_INTERFACE_ID=' ||
                    R_INVOICES_H.INVOICE_INTERFACE_ID ||
                    '，AP_INVOICE_ID=' || V_AP_INVOICE_ID ||
                    '，BATCH_ID=' || NVL(TO_CHAR(V_AP_BATCH_ID), 'NULL') ||
                    '，ORG_ID=' || P_ORG_ID, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 14.0 PO 数量匹配预占转完成：AP 标准发票已生成后即占用接收数量，后续验证失败也不释放。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            IF L_RCV_MATCH_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1044';
               V_ERROR_MSG  := SUBSTRB('AP 发票已生成，但确认 PO 接收数量预占失败，INVOICE_INTERFACE_ID=' ||
                                       R_INVOICES_H.INVOICE_INTERFACE_ID ||
                                       '，AP发票ID=' || V_AP_INVOICE_ID ||
                                       '，错误：' || L_RCV_MATCH_MSG,
                                       1,
                                       1000);
               RAISE ERROR1_EXP;
            END IF;

            -- 14.2 验证前头行金额已平时，清理自动税行导致的过期 LINE VARIANCE 挂起。
            CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID  => V_AP_INVOICE_ID,
                                     P_ACTION_DESC => '应付发票导入回查成功后',
                                     X_CLEAR_COUNT => L_LINE_VARIANCE_CLEAR_COUNT);

            -- 14.3 标准 AP 发票生成成功即视为发票接口处理完成，后续验证、付款计划、核销仅追加处理信息。
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => '0',
                                  P_RETURN_MES           => '发票处理完成，发票编号=' ||
                                                            R_INVOICES_H.INVOICE_NUM ||
                                                            '，AP发票ID=' ||
                                                            V_AP_INVOICE_ID ||
                                                            '；继续执行后续验证、付款计划和核销处理',
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');

            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF NVL(L_IF_BW, 'N') = 'Y' AND P_ORG_ID NOT IN (152, 124, 158) THEN
               CUX_AP_INVOICE_BW_PKG.UPDATE_BW_INVOICE(X_RETURN_STATUS        => X_RETURN_STATUS,
                                                       X_RETURN_MSG           => X_RETURN_MSG,
                                                       P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                                       P_INVOICE_ID           => V_AP_INVOICE_ID);
               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF X_RETURN_STATUS <> 'S' THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '9000';
                  V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
                  RAISE ERROR1_EXP;
               END IF;
            END IF;
         ELSE
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := GET_ERROR_MSG(P_INVOICE_ID => V_IFACE_INVOICE_ID);
            IF V_ERROR_MSG IS NULL THEN
               V_ERROR_MSG := '发票创建失败,请在开放接口界面查看详细信息.';
            END IF;
            RAISE ERROR1_EXP;
         END IF;

         END IF;

         -- 15. 清理批控制数量/金额，避免批控制值影响后续 AP 发票验证。
         CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    => P_BATCH_NAME,
                                P_ORG_ID        => P_ORG_ID,
                                P_BATCH_ID      => V_AP_BATCH_ID,
                                P_MODULE        => 'PROCESS_ONE_REIMB_INVOICE',
                                X_RETURN_STATUS => X_RETURN_STATUS,
                                X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            -- 15.1 AP 发票已创建成功后，批控制清理失败只记录后置提示，不阻断 AP 验证和付款计划创建。
            APPEND_POST_PROCESS_MSG('AP批控制清空失败，继续执行发票验证和付款计划处理，错误：' ||
                                    NVL(X_RETURN_MSG, '未知错误'));
            X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
            X_RETURN_MSG    := NULL;
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始验证发票', P_PACKAGE_NAME => G_PKG_NAME);

         -- 16. 调用 AP 验证程序，确认发票无挂起并达到 APPROVED 状态。
         AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                 P_INVOICE_BATCH_ID   => NULL,
                                 P_BEGIN_INVOICE_DATE => NULL,
                                 P_END_INVOICE_DATE   => NULL,
                                 P_VENDOR_ID          => NULL,
                                 P_PAY_GROUP          => NULL,
                                 P_INVOICE_ID         => V_AP_INVOICE_ID,
                                 P_ENTERED_BY         => NULL,
                                 P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                 P_TRACE_OPTION       => 'N',
                                 P_CONC_FLAG          => NULL,
                                 P_HOLDS_COUNT        => V_HOLDS_COUNT,
                                 P_APPROVAL_STATUS    => V_APPROVAL_STATUS,
                                 P_FUNDS_RETURN_CODE  => V_FUNDS_RETURN_CODE,
                                 P_CALLING_SEQUENCE   => NULL);

         -- 16.2 AP 验证可能在头金额刷新前产生 LINE VARIANCE；清理过期挂起后重新验证一次。
         IF NOT (V_HOLDS_COUNT = 0 AND V_APPROVAL_STATUS = 'APPROVED') THEN
            CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID  => V_AP_INVOICE_ID,
                                     P_ACTION_DESC => '应付发票验证后',
                                     X_CLEAR_COUNT => L_LINE_VARIANCE_CLEAR_COUNT);

            IF L_LINE_VARIANCE_CLEAR_COUNT > 0 THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '应付发票验证后已清理过期 LINE VARIANCE 挂起，重新执行 AP 验证，INVOICE_ID=' ||
                           V_AP_INVOICE_ID || '，清理数量=' || L_LINE_VARIANCE_CLEAR_COUNT,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);

               AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                       P_INVOICE_BATCH_ID   => NULL,
                                       P_BEGIN_INVOICE_DATE => NULL,
                                       P_END_INVOICE_DATE   => NULL,
                                       P_VENDOR_ID          => NULL,
                                       P_PAY_GROUP          => NULL,
                                       P_INVOICE_ID         => V_AP_INVOICE_ID,
                                       P_ENTERED_BY         => NULL,
                                       P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                       P_TRACE_OPTION       => 'N',
                                       P_CONC_FLAG          => NULL,
                                       P_HOLDS_COUNT        => V_HOLDS_COUNT,
                                       P_APPROVAL_STATUS    => V_APPROVAL_STATUS,
                                       P_FUNDS_RETURN_CODE  => V_FUNDS_RETURN_CODE,
                                       P_CALLING_SEQUENCE   => NULL);

            END IF;
         END IF;

         IF V_HOLDS_COUNT = 0 AND V_APPROVAL_STATUS = 'APPROVED' THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票验证成功.', P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            V_RETCODE    := G_STATUS_VALIDATE_FAILED;
            -- 16.3 识别“头行金额不一致且暂挂”场景：发票已生成后验证未通过不再阻断后续付款计划。
            BEGIN
               SELECT NVL(AIA.INVOICE_AMOUNT, 0),
                      (SELECT NVL(SUM(NVL(AIL.AMOUNT, 0)), 0)
                         FROM AP_INVOICE_LINES_ALL AIL
                        WHERE AIL.INVOICE_ID = AIA.INVOICE_ID),
                      (SELECT COUNT(1)
                         FROM AP_HOLDS_ALL AHA
                        WHERE AHA.INVOICE_ID = AIA.INVOICE_ID
                          AND AHA.HOLD_LOOKUP_CODE = 'LINE VARIANCE'
                          AND AHA.RELEASE_LOOKUP_CODE IS NULL)
                 INTO L_AP_HEAD_AMOUNT,
                      L_AP_LINE_AMOUNT_SUM,
                      L_LINE_VARIANCE_HOLD_COUNT
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_ID = V_AP_INVOICE_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  L_AP_HEAD_AMOUNT           := NULL;
                  L_AP_LINE_AMOUNT_SUM       := NULL;
                  L_LINE_VARIANCE_HOLD_COUNT := 0;
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '识别头行金额不一致暂挂失败，回退通用验证失败消息，INVOICE_ID=' ||
                              V_AP_INVOICE_ID || '，错误：' || SQLCODE || SQLERRM,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
            END;

            IF L_LINE_VARIANCE_HOLD_COUNT > 0
               AND NVL(L_AP_HEAD_AMOUNT, 0) <> NVL(L_AP_LINE_AMOUNT_SUM, 0) THEN
               V_ERROR_CODE := 'HEAD_LINE_MISMATCH_HOLD';
               V_ERROR_MSG  := '应付发票头行金额不一致，发票已生成并暂挂，AP发票ID=' || V_AP_INVOICE_ID ||
                               '，头金额=' || TO_CHAR(L_AP_HEAD_AMOUNT) ||
                               '，行合计=' || TO_CHAR(L_AP_LINE_AMOUNT_SUM) ||
                               '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                               '，HOLDS_COUNT=' || V_HOLDS_COUNT;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '识别到头行金额不一致暂挂，INVOICE_ID=' || V_AP_INVOICE_ID ||
                           '，头金额=' || TO_CHAR(L_AP_HEAD_AMOUNT) ||
                           '，行合计=' || TO_CHAR(L_AP_LINE_AMOUNT_SUM) ||
                           '，LINE_VARIANCE_HOLDS=' || L_LINE_VARIANCE_HOLD_COUNT,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
            ELSE
               V_ERROR_CODE := 'VALIDATE_FAILED';
               V_ERROR_MSG  := '应付发票已生成但验证失败，AP发票ID=' || V_AP_INVOICE_ID ||
                               '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                               '，HOLDS_COUNT=' || V_HOLDS_COUNT;
            END IF;
            -- 16.4 AP 发票已经生成时，验证失败只作为提示保留；继续创建付款计划，最终回写 COMPLETE 防止重复处理。
            L_VALIDATE_WARNING_MSG := SUBSTRB('发票已生成但验证未通过；' ||
                                              V_ERROR_MSG,
                                              1,
                                              1000);
            APPEND_POST_PROCESS_MSG(L_VALIDATE_WARNING_MSG);
         END IF;

          -- 17. HEC 报销发票需要生成付款计划，按来源 G_DOC_SOURCE 控制；其他来源按原逻辑不创建付款计划。
          IF R_INVOICES_H.SOURCE = G_DOC_SOURCE THEN
             CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始创建付款计划', P_PACKAGE_NAME => G_PKG_NAME);
             /**
              * @Description
                 v1.1 2026-05-07 13:35:00 应付发票后置付款计划改为调用本包带锁入口；
                                         保持原 CREATE_SCHEDULE 只创建当前发票付款计划的业务范围，
                                         同时使用 OBJECT_VERSION_NUMBER/REQUEST_ID 避免与独立付款计划请求并发重复处理。
              * @Author echizen_hua
              * @Date 2026-05-07 13:35:00
              **/
             PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS => X_RETURN_STATUS,
                                            X_RETURN_MSG    => X_RETURN_MSG,
                                            X_ERR_COUNT     => X_ERR_COUNT,
                                            P_COMPANY_CODE  => R_INVOICES_H.SHORT_CODE,
                                            P_ORG_ID        => R_INVOICES_H.ORG_ID,
                                            P_INVOICE_NUM   => R_INVOICES_H.INVOICE_NUM);
             IF X_RETURN_STATUS <> 'S' THEN
               APPEND_POST_PROCESS_MSG('付款计划创建失败，请检查付款计划接口数据.发票编码：' ||
                                       R_INVOICES_H.INVOICE_NUM ||
                                       '，错误：' ||
                                       NVL(X_RETURN_MSG, '未知错误'));
            END IF;
         END IF;

         -- 18. 如果存在以当前发票号为 APPLY_NUM 的预付款核销申请，发票创建成功后自动触发核销。
         -- V1.1 2026-05-07 echizen_hua: 自动核销也统一使用 OBJECT_VERSION_NUMBER/REQUEST_ID 锁单，
         -- 避免应付发票请求与独立预付款核销请求并发时重复处理同一核销关系。
         -- 18.1 应付发票重跑时允许重新锁定 ERROR/UNPROCESS/VALIDATE_FAILED/FAILED 等可重试核销关系。
         FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS => L_PREPAY_LOCK_STATUS,
                                  X_MSG_DATA      => L_PREPAY_LOCK_MSG,
                                  X_LOCK_COUNT    => L_PREPAY_LOCK_COUNT,
                                  P_COMPANY_CODE  => R_INVOICES_H.SHORT_CODE,
                                  P_APPLY_NUM     => V_INVOICE_NUMBER,
                                  P_ONLY_NEW      => 'N');

         IF L_PREPAY_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            APPEND_POST_PROCESS_MSG('发票核销锁定失败，请到ERP系统手工提交核销请求.发票编码：' ||
                                    V_INVOICE_NUMBER || '，错误：' ||
                                    L_PREPAY_LOCK_MSG);
         END IF;

         IF L_PREPAY_LOCK_STATUS = FND_API.G_RET_STS_SUCCESS AND
            L_PREPAY_LOCK_COUNT > 0 THEN
            BEGIN
               PROCESS_ONE_PREPAY_APPLY(RETCODE       => L_PREPAY_RETCODE,
                                        ERRBUF        => L_PREPAY_ERRBUF,
                                        P_ORG_ID      => P_ORG_ID,
                                        P_INVOICE_NUM => V_INVOICE_NUMBER,
                                        P_LOCK_REQUEST_ID => L_PREPAY_LOCK_REQUEST_ID);

               RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                         P_RELEASE_MSG  => '应付发票自动核销结束，释放本请求锁定');
            EXCEPTION
               WHEN OTHERS THEN
                  RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                            P_RELEASE_MSG  => '应付发票自动核销异常，释放本请求锁定');
                  L_PREPAY_RETCODE := '2';
                  L_PREPAY_ERRBUF  := '应付发票自动核销异常：' || SQLCODE || SQLERRM;
            END;

            IF NVL(L_PREPAY_RETCODE, '0') <> '0' THEN
               APPEND_POST_PROCESS_MSG('发票核销处理失败，请到ERP系统手工提交核销请求.发票编码：' ||
                                       V_INVOICE_NUMBER || '，错误：' ||
                                       L_PREPAY_ERRBUF);
            END IF;
         END IF;

         -- 19. 当前发票全链路成功后回写 HEC 应付发票中间表 COMPLETE 状态。
         V_RETCODE    := G_STATUS_COMPLETE;
         V_ERROR_CODE := '0';
         V_ERROR_MSG  := SUBSTRB('发票处理完成，发票编号=' || R_INVOICES_H.INVOICE_NUM ||
                                 '，AP发票ID=' || V_AP_INVOICE_ID ||
                                 CASE
                                    WHEN L_POST_PROCESS_MSG IS NOT NULL THEN
                                     '；后续处理提示：' || L_POST_PROCESS_MSG
                                    ELSE
                                     NULL
                                 END,
                                 1,
                                 1000);

         UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                               P_RETURN_STA           => G_STATUS_COMPLETE,
                               P_RETURN_CODE          => V_ERROR_CODE,
                               P_RETURN_MES           => V_ERROR_MSG,
                               P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                               P_DO_COMMIT            => 'Y');

         RETCODE := '0';
         ERRBUF  := V_ERROR_MSG;
      END LOOP;
   EXCEPTION
      WHEN ERROR1_EXP THEN
         -- 20. 业务校验或标准 API 返回错误时，AP 发票已生成则仍回写 COMPLETE，只把错误记录到处理信息。
         ROLLBACK;
         ERRBUF  := V_ERROR_MSG;
         IF V_AP_INVOICE_ID IS NOT NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '0';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => NVL(V_ERROR_CODE, '0'),
                                  P_RETURN_MES           => SUBSTRB('发票处理完成，AP发票ID=' ||
                                                                    V_AP_INVOICE_ID ||
                                                                    '；后续处理提示：' ||
                                                                    V_ERROR_MSG,
                                                                    1,
                                                                    1000),
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.ERROR_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               P_ERROR_MSG            => V_ERROR_MSG,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '2';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_ERROR,
                                  P_RETURN_CODE          => V_ERROR_CODE,
                                  P_RETURN_MES           => V_ERROR_MSG,
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         END IF;
      WHEN OTHERS THEN
         -- 21. 未预期异常统一回滚；AP 发票已生成则仍回写 COMPLETE，避免已生成标准发票反复重跑。
         ROLLBACK;
         V_ERROR_CODE := '1025';
         V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_REIMB_INVOICE',
                                                     P_BIZ_KEY    => 'INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID,
                                                     P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                     P_EXTRA_MSG  => '生成应付发票失败'),
                                 1,
                                 1000);
         ERRBUF       := V_ERROR_MSG;
         IF V_AP_INVOICE_ID IS NOT NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '0';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => V_ERROR_CODE,
                                  P_RETURN_MES           => SUBSTRB('发票处理完成，AP发票ID=' ||
                                                                    V_AP_INVOICE_ID ||
                                                                    '；后续处理提示：' ||
                                                                    V_ERROR_MSG,
                                                                    1,
                                                                    1000),
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.ERROR_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               P_ERROR_MSG            => V_ERROR_MSG,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '2';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_ERROR,
                                  P_RETURN_CODE          => V_ERROR_CODE,
                                  P_RETURN_MES           => V_ERROR_MSG,
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         END IF;
   END PROCESS_ONE_REIMB_INVOICE;

   /*============================================================================
   Function  :  GET_PREPAY_LOCK_REQUEST_ID
   Purpose   :  生成当前请求的预付款发票锁定请求 ID，用于防止范围请求和单据请求重复处理
   ==============================================================================*/
   FUNCTION GET_PREPAY_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      -- 并发程序运行时统一使用包级请求 ID，避免 AP 职责初始化后全局上下文变化导致锁号漂移。
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_PREPAY_LOCK_REQUEST_ID;

   /*============================================================================
   Function  :  GET_PREPAY_APPLY_LOCK_REQUEST_ID
   Purpose   :  生成当前请求的预付款核销锁定请求 ID；并发请求中使用请求 ID，
                手工调试时使用负 SID，便于 REQUEST_ID 锁定链路追溯。
   ==============================================================================*/
   FUNCTION GET_PREPAY_APPLY_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      -- 并发程序运行时统一使用包级请求 ID，避免 AP 职责初始化后全局上下文变化导致锁号漂移。
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_PREPAY_APPLY_LOCK_REQUEST_ID;

   /*============================================================================
   Procedure :  FREEZE_PREPAY_APPLY_DATA
   Purpose   :  参考应付发票 FREEZE 结构，锁定当前请求可处理的预付款核销关系。
               V1.1 2026-05-07 echizen_hua: CUX_ERP_PREPAY_NUM_APPLY 增加
               OBJECT_VERSION_NUMBER/REQUEST_ID 后，改用正式锁字段隔离并发请求。
   ==============================================================================*/
   PROCEDURE FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                      X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                      X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                      P_COMPANY_CODE  IN NUMBER,
                                      P_APPLY_NUM     IN VARCHAR2,
                                      P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N') IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_PREPAY_APPLY_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- 只锁定当前请求参数范围内仍可处理的核销关系；
      -- NEW/ERROR 为新接收链路状态，UNPROCESS/VALIDATE_FAILED/FAILED 为原接口历史状态。
      CURSOR CUR_LOCK_APPLY IS
         SELECT CPA.ROWID ROW_ID
           FROM CUX_ERP_PREPAY_NUM_APPLY CPA,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CPA.ORG_ID
           AND (P_COMPANY_CODE IS NULL OR
               CPA.ORG_ID = P_COMPANY_CODE)
           AND (CPA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
           AND CPA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE)
           AND NVL(CPA.SOURCE, 'N_HEC') = 'N_HEC'
           AND ((NVL(P_ONLY_NEW, 'N') = 'Y' AND
                CPA.INT_STATUS = G_STATUS_NEW)
              OR (NVL(P_ONLY_NEW, 'N') <> 'Y' AND
                 CPA.INT_STATUS IN
                 (G_STATUS_NEW,
                  G_STATUS_ERROR,
                  'UNPROCESS',
                  'VALIDATE_FAILED',
                  'FAILED')))
            AND NVL(CPA.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY CPA.ORG_ID,
                   CPA.APPLY_NUM,
                   CPA.INTERFACE_ID
          FOR UPDATE NOWAIT;
   -- FREEZE_PREPAY_APPLY_DATA 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;
      X_LOCK_COUNT    := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 预付款核销数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，P_ONLY_NEW=' || P_ONLY_NEW ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
      OPEN CUR_LOCK_APPLY;
     LOOP
         FETCH CUR_LOCK_APPLY BULK COLLECT
            INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;

         IF L_ROWID_TBL.COUNT = 0 THEN
            L_LOCK_LOOP_BOOL := TRUE;
            EXIT;
         END IF;

         -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
         FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
            UPDATE CUX_ERP_PREPAY_NUM_APPLY A
               SET A.OBJECT_VERSION_NUMBER = 2,
                   A.REQUEST_ID            = L_LOCK_REQUEST_ID,
                   A.INT_MES           = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 1000),
                   A.LAST_UPDATE_DATE  = SYSDATE,
                   A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                   A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
             WHERE A.ROWID = L_ROWID_TBL(I);

          X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
          L_LOCK_LOOP_BOOL := CUR_LOCK_APPLY%NOTFOUND;

          EXIT WHEN L_LOCK_LOOP_BOOL;
       END LOOP;
       -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
       CLOSE CUR_LOCK_APPLY;

       -- V1.3 2026-05-09 echizen_hua: FOR UPDATE 游标关闭后再统一提交，
       -- 避免循环内提交导致后续 FETCH 触发 ORA-01002。
       COMMIT;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 预付款核销数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         IF CUR_LOCK_APPLY%ISOPEN THEN
            CLOSE CUR_LOCK_APPLY;
         END IF;
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := CASE
                               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                               WHEN SQLCODE = -54 THEN
                                '锁定 HEC 预付款核销数据失败：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM
                               ELSE
                                '锁定 HEC 预付款核销数据失败：' || SQLCODE || SQLERRM
                            END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PREPAY_APPLY_DATA;

   /*============================================================================
   Procedure :  RELEASE_PREPAY_APPLY_LOCK
   Purpose   :  释放当前请求仍处于 OBJECT_VERSION_NUMBER=2 的预付款核销关系。
                已处理成 COMPLETE/ERROR 的业务结果不在释放方法中覆盖。
                V1.1 2026-05-07 echizen_hua: 解锁自治事务增加异常保护，避免释放锁失败影响主流程返回。
   ==============================================================================*/
   PROCEDURE RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PREPAY_APPLY_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款核销锁定，INTERFACE_ID=' ||
              NVL(TO_CHAR(P_INTERFACE_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_PREPAY_APPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR/VALIDATE_FAILED 的业务结果不被解锁信息覆盖。
      UPDATE CUX_ERP_PREPAY_NUM_APPLY A
         SET A.OBJECT_VERSION_NUMBER = 1,
             A.INT_MES               = CASE
                                           WHEN A.INT_STATUS IN
                                                (G_STATUS_COMPLETE, G_STATUS_ERROR, G_STATUS_VALIDATE_FAILED) THEN
                                            A.INT_MES
                                           ELSE
                                            SUBSTRB(P_RELEASE_MSG, 1, 1000)
                                       END,
             A.LAST_UPDATE_DATE      = SYSDATE,
             A.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE (P_INTERFACE_ID IS NULL OR A.INTERFACE_ID = P_INTERFACE_ID)
         AND A.OBJECT_VERSION_NUMBER = 2
         AND A.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款核销锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PREPAY_APPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PREPAY_APPLY_LOCK;

   /*============================================================================
   Procedure :  FREEZE_PREPAY_INVOICE_DATA
   Purpose   :  参考应付发票 FREEZE 逻辑锁定预付款发票头数据
               V1.0 2026-05-06 echizen_hua: 增加预付款发票行级锁定处理。
   ==============================================================================*/
   PROCEDURE FREEZE_PREPAY_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE  IN NUMBER,
                                        P_EMS_NAME      IN VARCHAR2,
                                        P_CHECK_REQUEST_NUMBER IN VARCHAR2) IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_PREPAY_INVOICE_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- CUX_CHECKS_REQUEST_H.ORG_ID 保存公司编码 SHORT_CODE；
      -- P_COMPANY_CODE 为空时锁定所有有效公司；P_EMS_NAME 非空时按 ERP_USER_ID 过滤；
      -- P_CHECK_REQUEST_NUMBER 为空时不按付款申请编号过滤。
      CURSOR CUR_LOCK_PREPAY IS
         SELECT H.ROWID ROW_ID
           FROM CUX_CHECKS_REQUEST_H H
          WHERE EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID)
            AND (P_COMPANY_CODE IS NULL OR H.ORG_ID = P_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR, G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED)
            AND (H.ERP_USER_ID = P_EMS_NAME OR P_EMS_NAME IS NULL)
            AND (H.CHECK_REQUEST_NUMBER = P_CHECK_REQUEST_NUMBER OR
                P_CHECK_REQUEST_NUMBER IS NULL)
            AND NVL(H.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE8),
                   H.CHECK_NUMBER
          FOR UPDATE NOWAIT;
   -- FREEZE_PREPAY_INVOICE_DATA 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_LOCK_COUNT    := 0;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 预付款发票头数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_EMS_NAME=' || P_EMS_NAME ||
              '，P_CHECK_REQUEST_NUMBER=' || P_CHECK_REQUEST_NUMBER ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 先通过 FOR UPDATE NOWAIT 抢占可处理 NEW 记录，避免范围请求和指定条件请求重复处理。
      BEGIN
         L_ROWID_TBL.DELETE;
         OPEN CUR_LOCK_PREPAY;
         LOOP
            FETCH CUR_LOCK_PREPAY BULK COLLECT
               INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;
            L_LOCK_LOOP_BOOL := CUR_LOCK_PREPAY%NOTFOUND;

            IF L_ROWID_TBL.COUNT > 0 THEN
               X_LOCK_COUNT := X_LOCK_COUNT + L_ROWID_TBL.COUNT;

               -- 2. 批量标记为本请求处理中；主处理游标只读取本请求 REQUEST_ID 锁定的数据。
               FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
                  UPDATE CUX_CHECKS_REQUEST_H H
                     SET H.OBJECT_VERSION_NUMBER = 2,
                         H.REQUEST_ID            = L_LOCK_REQUEST_ID,
                         H.INT_MES               = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 1000),
                         H.LAST_UPDATE_DATE      = SYSDATE,
                         H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID
                   WHERE H.ROWID = L_ROWID_TBL(I);

               L_ROWID_TBL.DELETE;
            END IF;

            -- 3. 分批循环直到游标取完，控制一次性锁定数据量。
            EXIT WHEN L_LOCK_LOOP_BOOL;
         END LOOP;

         CLOSE CUR_LOCK_PREPAY;
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            IF CUR_LOCK_PREPAY%ISOPEN THEN
               CLOSE CUR_LOCK_PREPAY;
            END IF;

            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA := CASE
                             -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                             WHEN SQLCODE = -54 THEN
                              '锁定 HEC 预付款发票头数据报错：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                             ELSE
                              '锁定 HEC 预付款发票头数据报错，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                          END;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            ROLLBACK;
            RETURN;
      END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 预付款发票头数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PREPAY_INVOICE_DATA;

   /*============================================================================
   Procedure :  RELEASE_PREPAY_INVOICE_LOCK
   Purpose   :  释放本请求锁定的 HEC 预付款发票头数据，不覆盖 COMPLETE/ERROR 业务结果
               V1.0 2026-05-06 echizen_hua: 增加预付款发票解锁处理。
               V1.1 2026-05-07 echizen_hua: 解锁自治事务增加异常保护，避免释放锁失败影响主流程返回。
   ==============================================================================*/
   PROCEDURE RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID IN NUMBER,
                                         P_RELEASE_MSG      IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PREPAY_INVOICE_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款发票头锁定，CHECK_REQUEST_ID=' ||
              NVL(TO_CHAR(P_CHECK_REQUEST_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_PREPAY_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR 的业务结果不被解锁信息覆盖。
      UPDATE CUX_CHECKS_REQUEST_H H
         SET H.OBJECT_VERSION_NUMBER = 1,
             H.INT_MES               = CASE
                                           WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                            SUBSTRB(P_RELEASE_MSG, 1, 1000)
                                           ELSE
                                            H.INT_MES
                                        END,
             H.LAST_UPDATE_DATE      = SYSDATE,
             H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID
       WHERE (P_CHECK_REQUEST_ID IS NULL OR
             H.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID)
         AND H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款发票头锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PREPAY_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PREPAY_INVOICE_LOCK;

   /* ===============================================================
   *    Program Name:   PROCESS_PREPAY_INVOICE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 预付款发票中间表数据，生成并验证 AP 预付款发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_BATCH_NAME                   AP 发票批名
                        P_EMS_NAME                     EMS/HEC 用户名，可为空
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06   echizen_hua     Creation
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME   IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL) IS
      V_ERROR_MSG   VARCHAR2(1000);
      V_RETCODE     VARCHAR2(10);
      L_RUNNING_CNT NUMBER;
      L_TOTAL_CNT   NUMBER := 0;
      L_ERROR_CNT   NUMBER := 0;
      L_OU_NAME     VARCHAR2(240);
      L_INIT_STATUS VARCHAR2(1);
      L_INIT_MSG    VARCHAR2(4000);
      L_LOCK_STATUS VARCHAR2(1);
      L_LOCK_MSG    VARCHAR2(4000);
      L_LOCK_COUNT  NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER;
      L_EFFECTIVE_BATCH_NAME VARCHAR2(50);
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE NUMBER;

      -- 主处理只读取本请求已锁定、且公司编码能映射到 EBS OU 的预付款发票头。
      -- H.ORG_ID 是 SHORT_CODE；HOU.ORGANIZATION_ID 才是 AP 接口和职责初始化需要的 ORG_ID。
      CURSOR C_PREPAY_INVOICE IS
         SELECT H.CHECK_REQUEST_ID,
                HOU.ORGANIZATION_ID ORG_ID,
                H.ORG_ID COMPANY_CODE,
                H.CHECK_REQUEST_NUMBER,
                H.EMS_CHECK_NUM,
                H.ATTRIBUTE15,
                H.ERP_USER_ID,
                H.INT_STATUS
           FROM CUX_CHECKS_REQUEST_H H,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
            AND (L_COMPANY_CODE IS NULL OR H.ORG_ID = L_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR, G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED)
            AND H.OBJECT_VERSION_NUMBER = 2
            AND H.REQUEST_ID = L_LOCK_REQUEST_ID
            AND (H.ERP_USER_ID = P_EMS_NAME OR P_EMS_NAME IS NULL)
            AND (H.CHECK_REQUEST_NUMBER = P_CHECK_REQUEST_NUMBER OR
                P_CHECK_REQUEST_NUMBER IS NULL)
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE8),
                   H.CHECK_NUMBER;
   -- PROCESS_PREPAY_INVOICE 进入主处理逻辑，初始化返回值后按业务步骤执行。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL OR UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '预付款发票处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款发票，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_BATCH_NAME=' || P_BATCH_NAME ||
              '，P_EMS_NAME=' || P_EMS_NAME ||
              '，P_CHECK_REQUEST_NUMBER=' || P_CHECK_REQUEST_NUMBER, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

      RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行；跨公司范围请求按参数组合区分。
      SELECT COUNT(1)
        INTO L_RUNNING_CNT
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R')
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
         AND NVL(CASE
                   WHEN FCR.ARGUMENT1 IS NULL OR
                        TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), '')) IS NULL OR
                        UPPER(TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))) = 'ALL' THEN
                    NULL
                   ELSE
                    TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))
                 END,
                 '#NULL#') = NVL(TO_CHAR(L_COMPANY_CODE), '#NULL#')
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_BATCH_NAME), '#NULL#')
         AND NVL(FCR.ARGUMENT3, '#NULL#') = NVL(TO_CHAR(P_EMS_NAME), '#NULL#')
         AND NVL(FCR.ARGUMENT4, '#NULL#') = NVL(TO_CHAR(P_CHECK_REQUEST_NUMBER), '#NULL#');

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个预付款发票处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      L_LOCK_REQUEST_ID := GET_PREPAY_LOCK_REQUEST_ID;

      -- 2. 先锁定当前请求可处理的 NEW 数据，后续主游标只读取本请求 REQUEST_ID 锁定的数据。
      FREEZE_PREPAY_INVOICE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                 X_MSG_DATA      => L_LOCK_MSG,
                                 X_LOCK_COUNT    => L_LOCK_COUNT,
                                 P_COMPANY_CODE  => L_COMPANY_CODE,
                                 P_EMS_NAME      => P_EMS_NAME,
                                 P_CHECK_REQUEST_NUMBER => P_CHECK_REQUEST_NUMBER);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- V1.1 2026-05-06 echizen_hua: 锁定失败返回前统一走专用方法释放本请求锁定。
         RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID => NULL,
                                      P_RELEASE_MSG      => 'HEC 预付款发票锁定失败，释放本请求锁定');
         RETURN;
      END IF;

      -- 3. 按公司编码排序逐张处理本请求锁定的预付款发票，单张失败不影响其他记录继续处理。
      FOR R_PREPAY_INVOICE IN C_PREPAY_INVOICE LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;
         V_RETCODE   := '0';

         -- 3.1 每张预付款发票使用固定分隔日志，方便并发请求输出中区分单据明细。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张预付款发票' ||
                                                       NVL(R_PREPAY_INVOICE.EMS_CHECK_NUM,
                                                           R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER) ||
                                                       '开始处理====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'CHECK_REQUEST_ID=' ||
                                                       TO_CHAR(R_PREPAY_INVOICE.CHECK_REQUEST_ID) ||
                                                       '，CHECK_REQUEST_NUMBER=' ||
                                                       R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER ||
                                                       '，COMPANY_CODE=' ||
                                                       TO_CHAR(R_PREPAY_INVOICE.COMPANY_CODE) ||
                                                       '，ORG_ID=' ||
                                                       TO_CHAR(R_PREPAY_INVOICE.ORG_ID),
                                              P_PACKAGE_NAME => G_PKG_NAME);

         -- 3.2 AP 导入批名优先使用参数；参数为空时沿用原 EMS 预付款程序口径自动生成批名。
         L_EFFECTIVE_BATCH_NAME := NVL(P_BATCH_NAME,
                                        TO_CHAR(SYSDATE, 'YYYYMM') ||
                                        TO_CHAR(R_PREPAY_INVOICE.COMPANY_CODE) ||
                                        R_PREPAY_INVOICE.ATTRIBUTE15);

         -- 3.3 未导入状态仍需要有效 AP 导入批名；为空时直接拦截，避免标准导入收到空批名。
         IF P_BATCH_NAME IS NULL AND
            L_EFFECTIVE_BATCH_NAME IS NULL AND
            R_PREPAY_INVOICE.INT_STATUS NOT IN
            (G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED) THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            V_RETCODE   := '2';
            V_ERROR_MSG := '发票批名为空，跳过预付款申请:' ||
                           R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
               UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_INVOICE.CHECK_REQUEST_ID,
                                            P_RETURN_STA       => G_STATUS_ERROR,
                                            P_RETURN_CODE      => '1001',
                                            P_RETURN_MES       => V_ERROR_MSG,
                                            P_LOCK_REQUEST_ID  => L_LOCK_REQUEST_ID,
                                            P_DO_COMMIT        => 'Y');
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            IF P_BATCH_NAME IS NULL THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票批名为空，使用自动批名，CHECK_REQUEST_NUMBER=' ||
                       R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER || '，BATCH_NAME=' ||
                       L_EFFECTIVE_BATCH_NAME, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
            END IF;

            -- 3.4 按当前预付款单据公司编码映射出的 OU 初始化 AP 职责上下文。
            INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_PREPAY_INVOICE.ORG_ID,
                                 X_RETURN_STATUS => L_INIT_STATUS,
                                 X_MSG_DATA      => L_INIT_MSG);

            IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
               V_RETCODE   := '2';
               V_ERROR_MSG := '预付款发票职责初始化失败，CHECK_REQUEST_NUMBER=' ||
                              R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER ||
                              '，COMPANY_CODE=' || R_PREPAY_INVOICE.COMPANY_CODE ||
                              '，ORG_ID=' || R_PREPAY_INVOICE.ORG_ID ||
                              '，错误：' || L_INIT_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
               UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_INVOICE.CHECK_REQUEST_ID,
                                            P_RETURN_STA       => G_STATUS_ERROR,
                                            P_RETURN_CODE      => 'INIT_RESP_ERROR',
                                            P_RETURN_MES       => V_ERROR_MSG,
                                            P_LOCK_REQUEST_ID  => L_LOCK_REQUEST_ID,
                                            P_DO_COMMIT        => 'Y');
            -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
            ELSE
               -- 3.5 职责初始化成功后进入原单张预付款发票生成和验证主逻辑。
               V_ERROR_MSG := '开始导入预付款发票:' ||
                              R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

               PROCESS_ONE_PREPAY_INVOICE(RETCODE            => V_RETCODE,
                                          ERRBUF             => V_ERROR_MSG,
                                          P_ORG_ID           => R_PREPAY_INVOICE.ORG_ID,
                                          P_CHECK_REQUEST_ID => R_PREPAY_INVOICE.CHECK_REQUEST_ID,
                                          P_BATCH_NAME       => L_EFFECTIVE_BATCH_NAME,
                                          P_LOCK_REQUEST_ID  => L_LOCK_REQUEST_ID);

               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF NVL(V_RETCODE, '0') <> '0' THEN
                  L_ERROR_CNT := L_ERROR_CNT + 1;
               END IF;
            END IF;
         END IF;

         -- 3.6 每张预付款发票结束时输出同款分隔日志，保留返回码便于快速定位失败单据。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张预付款发票' ||
                                                       NVL(R_PREPAY_INVOICE.EMS_CHECK_NUM,
                                                           R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER) ||
                                                       '处理结束====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                       NVL(V_RETCODE, '0'),
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 4. 无数据时输出请求过滤条件，便于区分参数无匹配还是数据已被其他流程处理。
      IF L_TOTAL_CNT = 0 THEN
         BEGIN
            SELECT NAME
              INTO L_OU_NAME
              FROM HR_OPERATING_UNITS HOU
             -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
             WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = L_COMPANY_CODE;
         EXCEPTION
            WHEN OTHERS THEN
               L_OU_NAME := NULL;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '批名：' || P_BATCH_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '业务实体：' || NVL(L_OU_NAME, '按单据公司编码自动匹配'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'EMS用户名：' || P_EMS_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '付款申请编号：' || P_CHECK_REQUEST_NUMBER, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'HEC来源：' || G_DOC_SOURCE, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '锁定记录数：' || TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的数据可供处理，或数据已被其他请求锁定', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 5. 汇总本次请求成功/失败数量，单张失败时并发请求整体返回错误状态。
      IF L_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款发票处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 预付款发票处理完成，处理数=' || TO_CHAR(L_TOTAL_CNT);
      END IF;

      -- 6. 正常结束统一释放本请求剩余锁定记录，已处理完成的业务状态不在解锁方法中覆盖。
      RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID => NULL,
                                  P_RELEASE_MSG      => 'HEC 预付款发票流程结束，释放本请求锁定');

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 7. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款发票处理异常：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         BEGIN
            RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID => NULL,
                                        P_RELEASE_MSG      => 'HEC 预付款发票异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常退出时释放 HEC 预付款发票锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PREPAY_INVOICE;

   /*============================================================================
   Function  :  GET_REIMB_LOCK_REQUEST_ID
   Purpose   :  生成当前请求的应付发票锁定请求 ID，用于防止范围请求和单张请求重复处理
   ==============================================================================*/
   FUNCTION GET_REIMB_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      -- 并发程序运行时统一使用包级请求 ID，避免 AP 职责初始化后全局上下文变化导致锁号漂移。
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_REIMB_LOCK_REQUEST_ID;

   /*============================================================================
   Procedure :  FREEZE_REIMB_INVOICE_DATA
   Purpose   :  参考 CUX_OM_ORDER_MIDGRP_PUB.FREEZE_HEADER_DATA 锁定应付发票头数据
   ==============================================================================*/
   PROCEDURE FREEZE_REIMB_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                       X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                       X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                       P_COMPANY_CODE  IN NUMBER,
                                       P_GROUP_ID      IN VARCHAR2,
                                       P_INVOICE_NUM   IN VARCHAR2) IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_REIMB_INVOICE_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_REIMB_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- CUX_REIMB_INVOICE_H.ORG_ID 保存公司编码 SHORT_CODE；
      -- P_COMPANY_CODE 为空时锁定所有有效公司；不为空时只锁定指定公司编码。
      CURSOR CUR_LOCK_REIMB IS
         SELECT H.ROWID ROW_ID
           FROM CUX_REIMB_INVOICE_H H
          WHERE EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID)
            AND (P_COMPANY_CODE IS NULL OR H.ORG_ID = P_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR)
            -- V1.7 2026-05-25 echizen_hua: GROUP_ID 改为可不传；参数为空时不再排除 H.GROUP_ID 为空的应付发票。
            AND (P_GROUP_ID IS NULL OR H.GROUP_ID = P_GROUP_ID)
            -- V1.4 2026-05-10 echizen_hua: 可空参数过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_INVOICE_NUM IS NULL AND H.INVOICE_NUM IS NOT NULL) OR H.INVOICE_NUM = P_INVOICE_NUM)
            AND NVL(H.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE2),
                   H.INVOICE_NUM
          FOR UPDATE NOWAIT;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_LOCK_COUNT    := 0;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 应付发票头数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_GROUP_ID=' || P_GROUP_ID ||
              '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 使用 FOR UPDATE NOWAIT 先拿数据库行锁，避免多个请求同时锁定同一批 NEW 数据。
      BEGIN
         L_ROWID_TBL.DELETE;
         OPEN CUR_LOCK_REIMB;
         LOOP
            FETCH CUR_LOCK_REIMB BULK COLLECT
               INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;
            L_LOCK_LOOP_BOOL := CUR_LOCK_REIMB%NOTFOUND;

            IF L_ROWID_TBL.COUNT > 0 THEN
               X_LOCK_COUNT := X_LOCK_COUNT + L_ROWID_TBL.COUNT;

               -- 2. 批量把抢到的记录标记为本请求处理中，主流程只读取本请求 REQUEST_ID 的锁定数据。
               FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
                  UPDATE CUX_REIMB_INVOICE_H H
                     SET H.OBJECT_VERSION_NUMBER = 2,
                         H.REQUEST_ID            = L_LOCK_REQUEST_ID,
                         H.INT_MES               = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 500),
                         H.LAST_UPDATE_DATE      = SYSDATE,
                         H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                          H.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                    WHERE H.ROWID = L_ROWID_TBL(I);

              L_ROWID_TBL.DELETE;
            END IF;

            -- 3. 分批循环直到游标取完，避免一次性锁定大量 ROWID 占用过多 PGA。
            EXIT WHEN L_LOCK_LOOP_BOOL;
         END LOOP;

         CLOSE CUR_LOCK_REIMB;
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            IF CUR_LOCK_REIMB%ISOPEN THEN
               CLOSE CUR_LOCK_REIMB;
            END IF;

            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA := CASE
                             -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                             WHEN SQLCODE = -54 THEN
                              '锁定 HEC 应付发票头数据报错：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                             ELSE
                              '锁定 HEC 应付发票头数据报错，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                          END;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            ROLLBACK;
            RETURN;
      END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 应付发票头数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_REIMB_INVOICE_DATA;

   /*============================================================================
   Procedure :  RELEASE_REIMB_INVOICE_LOCK
   Purpose   :  释放本请求锁定的 HEC 应付发票头数据，不回写业务 REQUEST_ID
               V1.1 2026-05-07 echizen_hua: 解锁自治事务增加异常保护，避免释放锁失败影响主流程返回。
   ==============================================================================*/
   PROCEDURE RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID IN NUMBER,
                                        P_RELEASE_MSG          IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_REIMB_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_REIMB_INVOICE_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 应付发票头锁定，INVOICE_INTERFACE_ID=' ||
              NVL(TO_CHAR(P_INVOICE_INTERFACE_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_REIMB_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR 的业务结果不被解锁信息覆盖。
      UPDATE CUX_REIMB_INVOICE_H H
         SET H.OBJECT_VERSION_NUMBER = 1,
             H.INT_MES               = CASE
                                           WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                            SUBSTRB(P_RELEASE_MSG, 1, 500)
                                           ELSE
                                            H.INT_MES
                                        END,
             H.LAST_UPDATE_DATE      = SYSDATE,
             H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             H.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE (P_INVOICE_INTERFACE_ID IS NULL OR
             H.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID)
         AND H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 应付发票头锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_REIMB_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_REIMB_INVOICE_LOCK;

   /* ===============================================================
   *    Program Name:   PROCESS_REIMB_INVOICE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 应付发票中间表数据，生成并验证 AP 发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_BATCH_NAME                   AP 发票批名
                        P_GROUP_ID                     HEC 接收批/组标识
                        P_INVOICE_NUM                  发票号码，传入时只处理单张发票
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06   echizen_hua     Creation
     ===============================================================*/
   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                   RETCODE      OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                   P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID   IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL) IS
      V_ERROR_MSG   VARCHAR2(1000);
      V_RETCODE     VARCHAR2(10);
      L_RUNNING_CNT NUMBER;
      L_TOTAL_CNT   NUMBER := 0;
      L_ERROR_CNT   NUMBER := 0;
      L_OU_NAME     VARCHAR2(240);
      L_LOCK_STATUS VARCHAR2(1);
      L_LOCK_MSG    VARCHAR2(4000);
      L_LOCK_COUNT  NUMBER := 0;
      L_INIT_STATUS VARCHAR2(1);
      L_INIT_MSG    VARCHAR2(4000);
      L_LOCK_REQUEST_ID NUMBER;
      L_EFFECTIVE_BATCH_NAME VARCHAR2(50);
      L_DEBUG_FLAG VARCHAR2(1);
      L_SUCCESS_CNT NUMBER := 0;
      L_FINAL_ERROR_CNT NUMBER := 0;
      L_PENDING_CNT NUMBER := 0;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE NUMBER;

      -- 主处理只读取本请求已锁定、且公司编码能映射到 EBS OU 的发票头。
      -- H.ORG_ID 是 SHORT_CODE；HOU.ORGANIZATION_ID 才是 AP 接口和职责初始化需要的 ORG_ID。
      CURSOR C_REIMB_INVOICE IS
         SELECT H.INVOICE_INTERFACE_ID,
                HOU.ORGANIZATION_ID ORG_ID,
                H.ORG_ID COMPANY_CODE,
                H.INVOICE_NUM,
                H.BATCH_NAME,
                H.ATTRIBUTE15,
                H.INT_STATUS
           FROM CUX_REIMB_INVOICE_H H,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
            AND (L_COMPANY_CODE IS NULL OR H.ORG_ID = L_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR)
            AND H.OBJECT_VERSION_NUMBER = 2
            AND H.REQUEST_ID = L_LOCK_REQUEST_ID
            -- V1.7 2026-05-25 echizen_hua: GROUP_ID 改为可不传；参数为空时不再排除 H.GROUP_ID 为空的应付发票。
            AND (P_GROUP_ID IS NULL OR H.GROUP_ID = P_GROUP_ID)
            -- V1.4 2026-05-10 echizen_hua: 可空参数过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_INVOICE_NUM IS NULL AND H.INVOICE_NUM IS NOT NULL) OR H.INVOICE_NUM = P_INVOICE_NUM)
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE2),
                   H.INVOICE_NUM;
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL OR UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '应付发票处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 应付发票，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_BATCH_NAME=' || P_BATCH_NAME ||
              '，P_GROUP_ID=' || P_GROUP_ID ||
              '，P_INVOICE_NUM=' || P_INVOICE_NUM, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

      RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行；范围请求与单公司请求的交叉冲突由行级锁处理。
      SELECT COUNT(1)
        INTO L_RUNNING_CNT
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R')
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
         AND NVL(CASE
                   WHEN FCR.ARGUMENT1 IS NULL OR
                        TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), '')) IS NULL OR
                        UPPER(TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))) = 'ALL' THEN
                    NULL
                   ELSE
                    TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))
                 END,
                 '#NULL#') = NVL(TO_CHAR(L_COMPANY_CODE), '#NULL#')
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_BATCH_NAME), '#NULL#')
         AND NVL(FCR.ARGUMENT3, '#NULL#') = NVL(TO_CHAR(P_GROUP_ID), '#NULL#')
         AND NVL(FCR.ARGUMENT4, '#NULL#') = NVL(TO_CHAR(P_INVOICE_NUM), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      L_LOCK_REQUEST_ID := GET_REIMB_LOCK_REQUEST_ID;
      L_DEBUG_FLAG := CASE
                         WHEN UPPER(NVL(FND_PROFILE.VALUE('CUX_HEC_PROCESS_DEBUG'), 'N')) = 'Y' THEN
                          'Y'
                         ELSE
                          'N'
                      END;

      -- 2. 按调试开关输出请求参数；默认精简日志，调试开启时输出完整参数块。
      IF L_DEBUG_FLAG = 'Y' THEN
         BEGIN
            SELECT NAME
              INTO L_OU_NAME
              FROM HR_OPERATING_UNITS HOU
             -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
             WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = L_COMPANY_CODE;
         EXCEPTION
            WHEN OTHERS THEN
               L_OU_NAME := NULL;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求ID：' || TO_CHAR(L_LOCK_REQUEST_ID), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '批名：' || NVL(P_BATCH_NAME, '空'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '业务实体：' || NVL(L_OU_NAME, '按单据公司编码自动匹配'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'HEC来源：' || G_DOC_SOURCE, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'GROUP_ID：' || NVL(P_GROUP_ID, '空'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票号码：' || NVL(P_INVOICE_NUM, '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
      ELSE
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数摘要：REQUEST_ID=' || TO_CHAR(L_LOCK_REQUEST_ID) ||
                                                      '，公司编码=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
                                                      '，批名=' || NVL(P_BATCH_NAME, '空') ||
                                                      '，GROUP_ID=' || NVL(P_GROUP_ID, '空') ||
                                                      '，发票号码=' || NVL(P_INVOICE_NUM, '全部') ||
                                                      '，DEBUG=N', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 3. 先锁定当前请求可处理的 NEW 数据，后续主游标只读取本请求 REQUEST_ID 锁定的数据。
      FREEZE_REIMB_INVOICE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                X_MSG_DATA      => L_LOCK_MSG,
                                X_LOCK_COUNT    => L_LOCK_COUNT,
                                P_COMPANY_CODE  => L_COMPANY_CODE,
                                P_GROUP_ID      => P_GROUP_ID,
                                P_INVOICE_NUM   => P_INVOICE_NUM);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- V1.2 2026-05-06 echizen_hua: 锁定失败返回前统一走专用方法释放本请求锁定。
         RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID => NULL,
                                     P_RELEASE_MSG          => 'HEC 应付发票锁定失败，释放本请求锁定');
         RETURN;
      END IF;

      -- 4. 遍历本请求锁定的发票头，游标已按公司编码排序；每张发票按自身 OU 初始化职责。
      FOR R_REIMB_INVOICE IN C_REIMB_INVOICE LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;
         V_RETCODE   := '0';

         -- 4.1 每张应付发票使用固定分隔日志，方便并发请求输出中区分单据明细。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                      '张应付发票' ||
                                                      R_REIMB_INVOICE.INVOICE_NUM ||
                                                      '开始处理====================',
                                             P_PACKAGE_NAME => G_PKG_NAME);
         IF L_DEBUG_FLAG = 'Y' THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'INVOICE_INTERFACE_ID=' || TO_CHAR(R_REIMB_INVOICE.INVOICE_INTERFACE_ID), P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'INVOICE_NUM=' || R_REIMB_INVOICE.INVOICE_NUM, P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'COMPANY_CODE=' || TO_CHAR(R_REIMB_INVOICE.COMPANY_CODE), P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'ORG_ID=' || TO_CHAR(R_REIMB_INVOICE.ORG_ID), P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理应付发票：第' || TO_CHAR(L_TOTAL_CNT) ||
                                                          '张，INVOICE_NUM=' || R_REIMB_INVOICE.INVOICE_NUM,
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- V2.1 2026-06-16 echizen_hua: BATCH_NAME 两边为空时参考预付款发票生成 YYYYMM+公司编码+EMS 用户名作为 AP 导入批名。
         L_EFFECTIVE_BATCH_NAME := NVL(NVL(R_REIMB_INVOICE.BATCH_NAME,
                                           P_BATCH_NAME),
                                       TO_CHAR(SYSDATE, 'YYYYMM') ||
                                       TO_CHAR(R_REIMB_INVOICE.COMPANY_CODE) ||
                                       R_REIMB_INVOICE.ATTRIBUTE15);

         -- 4.2 AP 导入批名优先使用头表批名，其次使用参数批名；两者为空时沿用预付款自动批名口径。
         IF R_REIMB_INVOICE.BATCH_NAME IS NULL AND P_BATCH_NAME IS NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票批名为空，使用自动批名作为 AP 导入批名，INVOICE_NUM=' ||
                    R_REIMB_INVOICE.INVOICE_NUM || '，BATCH_NAME=' ||
                    L_EFFECTIVE_BATCH_NAME, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 4.3 按单据公司编码映射出的 OU 初始化 AP 职责，避免跨公司批量处理时上下文错用。
         INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_REIMB_INVOICE.ORG_ID,
                              X_RETURN_STATUS => L_INIT_STATUS,
                              X_MSG_DATA      => L_INIT_MSG);

         IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            V_RETCODE   := '2';
            V_ERROR_MSG := '发票职责初始化失败，INVOICE_NUM=' ||
                           R_REIMB_INVOICE.INVOICE_NUM ||
                           '，COMPANY_CODE=' || R_REIMB_INVOICE.COMPANY_CODE ||
                           '，ORG_ID=' || R_REIMB_INVOICE.ORG_ID ||
                           '，错误：' || L_INIT_MSG;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_REIMB_INVOICE.INVOICE_INTERFACE_ID,
                                  P_RETURN_STA          => G_STATUS_ERROR,
                                  P_RETURN_CODE         => 'INIT_RESP_ERROR',
                                  P_RETURN_MES          => V_ERROR_MSG,
                                  P_LOCK_REQUEST_ID     => L_LOCK_REQUEST_ID,
                                  P_DO_COMMIT           => 'Y');
         ELSE
            -- 4.3.1 职责初始化成功的发票进入 AP 发票生成、验证、付款计划和预付款核销链路。
            V_ERROR_MSG := '开始导入发票:' || R_REIMB_INVOICE.INVOICE_NUM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

            PROCESS_ONE_REIMB_INVOICE(RETCODE                => V_RETCODE,
                                      ERRBUF                 => V_ERROR_MSG,
                                      P_ORG_ID               => R_REIMB_INVOICE.ORG_ID,
                                      P_INVOICE_INTERFACE_ID => R_REIMB_INVOICE.INVOICE_INTERFACE_ID,
                                      P_BATCH_NAME           => L_EFFECTIVE_BATCH_NAME,
                                      P_LOCK_REQUEST_ID      => L_LOCK_REQUEST_ID);

            IF NVL(V_RETCODE, '0') <> '0' THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
            END IF;
         END IF;

         -- 4.4 单张应付发票处理结束时输出同款分隔日志，保留返回码便于快速定位失败单据。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                      '张应付发票' ||
                                                      R_REIMB_INVOICE.INVOICE_NUM ||
                                                      '处理结束====================',
                                             P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                      NVL(V_RETCODE, '0'),
                                             P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 5. 没有可处理数据时补充锁定结果，方便并发日志中定位是条件无数据还是已被其他请求锁定。
      IF L_TOTAL_CNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '锁定记录数：' || TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的数据可供处理，或数据已被其他请求锁定', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 6.1 主游标结束后仍停留在 NEW 的锁定行，统一转 ERROR，避免并发请求成功但明细仍显示处理中。
      UPDATE CUX_REIMB_INVOICE_H H
         SET H.INT_STATUS        = G_STATUS_ERROR,
             H.INT_CODE          = 'NO_PROCESS_RESULT',
             H.INT_MES           = SUBSTRB('应付发票处理结束时仍未生成结果，可能原因：OU/发票号/分组等条件未命中处理游标，请检查接口数据',
                                           1,
                                           500),
             H.LAST_UPDATE_DATE  = SYSDATE,
             H.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
             H.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
       WHERE H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID
         AND H.INT_STATUS = G_STATUS_NEW;

      L_PENDING_CNT := SQL%ROWCOUNT;
      IF L_PENDING_CNT > 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票处理完成后存在未生成结果的锁定行，已回写失败，数量=' ||
                  TO_CHAR(L_PENDING_CNT) ||
                  '，LOCK_REQUEST_ID=' || TO_CHAR(L_LOCK_REQUEST_ID),
                  P_MODULE => 'PROCESS_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'PROCESS_REIMB_INVOICE',
                  P_REASON => '应付发票未完成锁定行回写失败');
      END IF;

      -- 6.2 按本请求锁定行的最终状态统计结果，避免只按过程变量判断导致部分成功场景返回码过重。
      SELECT NVL(SUM(CASE
                        WHEN H.INT_STATUS = G_STATUS_COMPLETE THEN
                         1
                        ELSE
                         0
                     END),
                 0),
             NVL(SUM(CASE
                        WHEN H.INT_STATUS IN (G_STATUS_ERROR,
                                              G_STATUS_IMPORT_SUCCESS,
                                              G_STATUS_VALIDATE_FAILED) THEN
                         1
                        ELSE
                         0
                     END),
                 0)
        INTO L_SUCCESS_CNT,
             L_FINAL_ERROR_CNT
        FROM CUX_REIMB_INVOICE_H H
       WHERE H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 6.3 汇总本次请求成功/失败数量，返回码按 0=成功、1=部分失败、2=全部失败或流程错误。
      IF L_FINAL_ERROR_CNT > 0 AND L_SUCCESS_CNT > 0 THEN
         RETCODE := '1';
         ERRBUF  := 'HEC 应付发票处理完成，部分记录失败，成功=' ||
                    TO_CHAR(L_SUCCESS_CNT) ||
                    '，失败=' || TO_CHAR(L_FINAL_ERROR_CNT);
      ELSIF L_FINAL_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 应付发票处理完成，全部记录失败，成功=0，失败=' ||
                    TO_CHAR(L_FINAL_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 应付发票处理完成，成功=' || TO_CHAR(L_SUCCESS_CNT) || '，失败=0';
      END IF;

      -- 7. 正常结束统一释放本请求剩余锁定记录，已处理完成的业务状态不在解锁方法中覆盖。
      RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID => NULL,
                                  P_RELEASE_MSG          => 'HEC 应付发票流程结束，释放本请求锁定');

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 8. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         RETCODE := '2';
         ERRBUF  := 'HEC 应付发票处理异常：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         BEGIN
            RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID => NULL,
                                        P_RELEASE_MSG          => 'HEC 应付发票异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常退出时释放 HEC 应付发票锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_REIMB_INVOICE;

   /*============================================================================
   Procedure :  LOG_PAY_SCHEDULE
   Purpose   :  付款计划处理专用日志入口，统一收敛到 CUX_COMMON_UTL.LOG_MSG。
               V1.0 2026-05-07 echizen_hua: 由 CUX_AP_PAYMENT_SCHEDULE_PKG 迁移。
   ==============================================================================*/
   PROCEDURE LOG_PAY_SCHEDULE(P_MSG IN VARCHAR2) IS
   BEGIN
      -- 付款计划迁移逻辑保留原模块输出习惯，这里统一落到 HEC 工具包日志方法。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_MSG, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      -- 日志失败不能反向影响付款计划主流程，保持原包日志吞异常语义。
      WHEN OTHERS THEN
         NULL;
   END LOG_PAY_SCHEDULE;

   /*============================================================================
   Function  :  GET_PAY_SCHED_LOCK_REQUEST_ID
   Purpose   :  获取付款计划锁定请求号；并发请求使用请求 ID，手工调试使用负 SID。
               V1.0 2026-05-07 echizen_hua: 付款计划并发控制新增。
   ==============================================================================*/
   FUNCTION GET_PAY_SCHED_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      -- 并发程序运行时统一使用包级请求 ID，确保锁定、处理、释放三段链路使用同一请求号。
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_PAY_SCHED_LOCK_REQUEST_ID;

   /*============================================================================
   Procedure :  FREEZE_PAY_SCHEDULE_DATA
   Purpose   :  锁定本次付款计划请求可处理的中间表数据，避免范围请求和单张请求重复处理。
               V1.0 2026-05-07 echizen_hua: 参考应付发票 FREEZE/RELEASE 链路新增。
   ==============================================================================*/
   PROCEDURE FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                       X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                       X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                       P_COMPANY_CODE  IN NUMBER,
                                       P_INVOICE_NUM   IN VARCHAR2,
                                       P_USER          IN VARCHAR2,
                                       P_MAX_ROWS      IN NUMBER DEFAULT NULL) IS
       TYPE T_INTERFACE_ID_TBL IS TABLE OF CUX_PAYMENT_SCHEDULES.INTERFACE_ID%TYPE INDEX BY PLS_INTEGER;

       L_INTERFACE_IDS   T_INTERFACE_ID_TBL;
       L_LOCK_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
       L_LOCK_ARRAY_SIZE NUMBER := 200;
       L_LOCK_LOOP_BOOL  BOOLEAN;
       L_FETCH_LIMIT     NUMBER;
       L_EFFECTIVE_MAX_ROWS NUMBER;
       PRAGMA AUTONOMOUS_TRANSACTION;

        CURSOR CUR_LOCK_PAY IS
         SELECT CPS.INTERFACE_ID
             FROM CUX_PAYMENT_SCHEDULES CPS
            WHERE (P_COMPANY_CODE IS NULL OR
                 /**
                  * @Description
                     v1.3 2026-05-09 12:55:00 CUX_PAYMENT_SCHEDULES.ORG_ID 与 P_COMPANY_CODE 均为 NUMBER，
                                             改为数字等值条件，避免对中间表列做 TO_CHAR 影响索引选择。
                  * @Author echizen_hua
                  * @Date 2026-05-09 12:55:00
                  **/
                 CPS.ORG_ID = P_COMPANY_CODE)
             -- 1.1 付款计划处理仅锁定 HEC 来源数据，避免处理其它来源接口行。
             AND CPS.SOURCE_CODE = G_DOC_SOURCE
             AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
             AND NVL(CPS.OBJECT_VERSION_NUMBER, 1) <> 2
             -- V1.4 2026-05-10 echizen_hua: 付款计划锁定使用显式 OR 判断，替代 EXPENSE_DOC_NUM = NVL(P, EXPENSE_DOC_NUM)，并保留参数为空时只处理有单号数据的原语义。
             AND ((((P_INVOICE_NUM IS NULL AND CPS.EXPENSE_DOC_NUM IS NOT NULL) OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)
                  AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                         G_PAY_STATUS_FAILED,
                                         G_PAY_STATUS_LEGACY_UNPROCESS,
                                         G_PAY_STATUS_LEGACY_FAILED)
                  AND CPS.UPDATE_FLAG IN ('N', 'Y')
                  AND CPS.EXPENSE_DOC_NUM IS NOT NULL)
               OR (P_INVOICE_NUM IS NULL
                  /**
                   * @Description
                      v1.2 2026-05-09 10:30:00 无发票号更新付款计划允许 FAILED 状态重跑；
                                              与 CREATE/UPDATE 付款计划分支的错误重跑口径保持一致。
                   * @Author echizen_hua
                   * @Date 2026-05-09 10:30:00
                   **/
                  AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                         G_PAY_STATUS_FAILED,
                                         G_PAY_STATUS_LEGACY_UNPROCESS,
                                         G_PAY_STATUS_LEGACY_FAILED)
                  AND CPS.UPDATE_FLAG = 'Y'
                  AND CPS.EXPENSE_DOC_NUM IS NULL))
           FOR UPDATE NOWAIT;
    BEGIN
       X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
       X_MSG_DATA      := NULL;
       X_LOCK_COUNT    := 0;

      LOG_PAY_SCHEDULE('开始锁定 HEC 付款计划数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
                       '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                       '，P_USER=' || P_USER ||
                       '，P_MAX_ROWS=' || NVL(TO_CHAR(P_MAX_ROWS), 'NULL') ||
                       '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);

       /**
        * @Description
           v1.2 2026-05-09 12:45:00 付款计划锁定阶段增加 P_MAX_ROWS 批量上限；
                                   默认 NULL 不限量，传入非正数时不锁定数据，避免误批量处理。
        * @Author echizen_hua
        * @Date 2026-05-09 12:45:00
        **/
       IF P_MAX_ROWS IS NOT NULL THEN
          L_EFFECTIVE_MAX_ROWS := TRUNC(P_MAX_ROWS);
       END IF;

       IF P_MAX_ROWS IS NOT NULL AND L_EFFECTIVE_MAX_ROWS <= 0 THEN
          LOG_PAY_SCHEDULE('付款计划 P_MAX_ROWS 非正数，本次不锁定数据，P_MAX_ROWS=' ||
                           P_MAX_ROWS || '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);
          COMMIT;
          RETURN;
       END IF;

       -- 1. 按原付款计划三段主逻辑的并集锁定数据：
       --    UPDATE_FLAG=N 创建付款计划；UPDATE_FLAG=Y 且有发票号更新付款计划；
       --    UPDATE_FLAG=Y 且无发票号按供应商余额拆分付款计划。
       -- V1.1 2026-05-09 echizen_hua: 改为分批 FETCH + FORALL 锁定，
       -- 避免一次性 BULK COLLECT 大量付款计划数据造成 PGA 压力。
       OPEN CUR_LOCK_PAY;
       LOOP
          L_FETCH_LIMIT := L_LOCK_ARRAY_SIZE;
          IF P_MAX_ROWS IS NOT NULL THEN
             L_FETCH_LIMIT := LEAST(L_LOCK_ARRAY_SIZE,
                                    GREATEST(L_EFFECTIVE_MAX_ROWS - X_LOCK_COUNT, 0));
          END IF;

          EXIT WHEN L_FETCH_LIMIT <= 0;

          -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
          FETCH CUR_LOCK_PAY BULK COLLECT
             INTO L_INTERFACE_IDS LIMIT L_FETCH_LIMIT;

          IF L_INTERFACE_IDS.COUNT = 0 THEN
             L_LOCK_LOOP_BOOL := TRUE;
             EXIT;
          END IF;

          -- 2. 将抢到的记录标记为本请求处理中；后续游标只读取本请求 REQUEST_ID 锁定的数据。
          FORALL I IN L_INTERFACE_IDS.FIRST .. L_INTERFACE_IDS.LAST
             UPDATE CUX_PAYMENT_SCHEDULES CPS
                SET CPS.OBJECT_VERSION_NUMBER = 2,
                    CPS.REQUEST_ID            = L_LOCK_REQUEST_ID,
                    CPS.INT_MES               = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID,
                                                        1,
                                                        500),
                    CPS.LAST_UPDATE_DATE      = SYSDATE
              WHERE CPS.INTERFACE_ID = L_INTERFACE_IDS(I)
               AND CPS.SOURCE_CODE = G_DOC_SOURCE;

          X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
          L_LOCK_LOOP_BOOL := CUR_LOCK_PAY%NOTFOUND;
          L_INTERFACE_IDS.DELETE;

          EXIT WHEN L_LOCK_LOOP_BOOL OR
                    (P_MAX_ROWS IS NOT NULL AND X_LOCK_COUNT >= L_EFFECTIVE_MAX_ROWS);
       END LOOP;
       -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
       CLOSE CUR_LOCK_PAY;

       LOG_PAY_SCHEDULE('付款计划本次可锁定记录数=' || X_LOCK_COUNT ||
                        '，P_MAX_ROWS=' || NVL(TO_CHAR(P_MAX_ROWS), 'NULL') ||
                        '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);

       -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
       COMMIT;
    EXCEPTION
       WHEN OTHERS THEN
          IF CUR_LOCK_PAY%ISOPEN THEN
             CLOSE CUR_LOCK_PAY;
          END IF;
          -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
          ROLLBACK;
          X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
          X_MSG_DATA      := CASE
                                -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                                WHEN SQLCODE = -54 THEN
                                 '锁定 HEC 付款计划数据失败：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM
                                ELSE
                                 '锁定 HEC 付款计划数据失败：' || SQLCODE || SQLERRM
                             END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'FREEZE_PAY_SCHEDULE_DATA', P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PAY_SCHEDULE_DATA;

   /*============================================================================
   Procedure :  RELEASE_PAY_SCHEDULE_LOCK
   Purpose   :  释放当前请求仍处于 OBJECT_VERSION_NUMBER=2 的付款计划中间表锁。
               V1.0 2026-05-07 echizen_hua: 付款计划并发控制新增。
   ==============================================================================*/
   PROCEDURE RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PAY_SCHEDULE_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      LOG_PAY_SCHEDULE('释放 HEC 付款计划锁定，INTERFACE_ID=' ||
                       NVL(TO_CHAR(P_INTERFACE_ID), 'ALL') ||
                       '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);

      -- 只释放当前请求锁定的记录；已处理成 SUCCESS/FAILED 的业务结果不被解锁信息覆盖。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.OBJECT_VERSION_NUMBER = 1,
             CPS.INT_MES = CASE
                              WHEN CPS.INT_STATUS IN (G_PAY_STATUS_SUCCESS,
                                                      G_PAY_STATUS_FAILED,
                                                      G_PAY_STATUS_LEGACY_SUCCESS,
                                                      G_PAY_STATUS_LEGACY_FAILED) THEN
                               CPS.INT_MES
                              ELSE
                               SUBSTRB(P_RELEASE_MSG, 1, 500)
                            END,
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE (P_INTERFACE_ID IS NULL OR CPS.INTERFACE_ID = P_INTERFACE_ID)
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 付款计划锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PAY_SCHEDULE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PAY_SCHEDULE_LOCK;

   /*============================================================================
   Procedure :  PROCESS_REIMB_PAYMENT_SCHEDULE
   Purpose   :  应付发票成功后创建当前发票付款计划，保持原 CREATE_SCHEDULE 单发票创建语义。
               V1.0 2026-05-07 echizen_hua: 增加付款计划锁定链路，避免与独立付款计划请求并发重复处理。
   ==============================================================================*/
   PROCEDURE PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                                            X_RETURN_MSG    OUT VARCHAR2,
                                            X_ERR_COUNT     OUT NUMBER,
                                            P_COMPANY_CODE  IN NUMBER,
                                            P_ORG_ID        IN NUMBER,
                                            P_INVOICE_NUM   IN VARCHAR2,
                                            P_USER          IN VARCHAR2 DEFAULT NULL,
                                            P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL) IS
      L_LOCK_STATUS     VARCHAR2(1);
      L_LOCK_MSG        VARCHAR2(4000);
      L_LOCK_COUNT      NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
      L_PAY_SCHEDULE_NUM VARCHAR2(240) := NVL(P_PAY_SCHEDULE_NUM, P_INVOICE_NUM);
   -- PROCESS_REIMB_PAYMENT_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
      X_ERR_COUNT     := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票后置创建付款计划开始，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_ORG_ID=' || P_ORG_ID ||
              '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
              '，P_PAY_SCHEDULE_NUM=' || L_PAY_SCHEDULE_NUM ||
              '，P_USER=' || P_USER ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 先锁定当前发票对应的付款计划中间表行，避免独立付款计划请求同时处理同一张发票。
      --    预付款发票场景下，AP 发票号可能来自 EMS_CHECK_NUM，付款计划接口单号来自 CHECK_REQUEST_NUMBER。
      FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                               X_MSG_DATA      => L_LOCK_MSG,
                               X_LOCK_COUNT    => L_LOCK_COUNT,
                               P_COMPANY_CODE  => P_COMPANY_CODE,
                               P_INVOICE_NUM   => L_PAY_SCHEDULE_NUM,
                               P_USER          => P_USER);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := L_LOCK_MSG;
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票后置付款计划锁定失败：' || X_RETURN_MSG, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      IF NVL(L_LOCK_COUNT, 0) = 0 THEN
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '当前应付发票没有需要创建的付款计划数据，P_INVOICE_NUM=' || P_INVOICE_NUM, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 保持原应付发票成功路径语义：只创建当前发票 UPDATE_FLAG='N' 的付款计划，不扩大到更新/无单号拆分。
      CREATE_PAY_SCHEDULE(X_RETURN_STATUS   => X_RETURN_STATUS,
                          X_RETURN_MSG      => X_RETURN_MSG,
                          X_ERR_COUNT       => X_ERR_COUNT,
                          P_ORG_ID          => P_ORG_ID,
                          P_INVOICE_NUM     => P_INVOICE_NUM,
                          P_USER            => P_USER,
                          P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID,
                          P_PAY_SCHEDULE_NUM => L_PAY_SCHEDULE_NUM);

      -- 3. 正常出口释放当前请求锁；SUCCESS/FAILED 的业务结果由 CREATE_PAY_SCHEDULE 已经回写，不在解锁时覆盖。
      RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                P_RELEASE_MSG  => '应付发票后置付款计划创建结束，释放本请求锁定');

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票后置创建付款计划结束，P_INVOICE_NUM=' || P_INVOICE_NUM ||
              '，P_PAY_SCHEDULE_NUM=' || L_PAY_SCHEDULE_NUM ||
              '，X_RETURN_STATUS=' || X_RETURN_STATUS ||
              '，X_ERR_COUNT=' || X_ERR_COUNT ||
              '，X_RETURN_MSG=' || X_RETURN_MSG, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_REIMB_PAYMENT_SCHEDULE',
                                                P_BIZ_KEY    => 'INVOICE_NUM=' || P_INVOICE_NUM,
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '应付发票后置创建付款计划异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_RETURN_MSG, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         -- 4. 异常出口也释放本请求锁，防止付款计划中间表长期保留 OBJECT_VERSION_NUMBER=2。
         RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => X_RETURN_MSG);
   END PROCESS_REIMB_PAYMENT_SCHEDULE;
   /*============================================================================
   Function  :  GET_PAY_SCHED_CROSS_AMOUNT
   Purpose   :  汇总本次请求范围内未成功处理的付款计划金额，用于校验中间表计划金额
                是否与 AP 发票未支付金额保持一致，防止直接 DML 后产生头行金额不平。
                V1.0 2026-05-07 echizen_hua: 由原付款计划包迁移金额汇总逻辑。
   ==============================================================================*/
   FUNCTION GET_PAY_SCHED_CROSS_AMOUNT(P_INVOICE_NUMBER IN VARCHAR2,
                             P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                             P_SHORT_CODE     IN NUMBER,
                             P_UPDATE_FLAG    IN VARCHAR2,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) RETURN NUMBER IS
      L_CROSS_AMOUNT NUMBER;

   -- GET_PAY_SCHED_CROSS_AMOUNT 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      SELECT NVL(SUM(CPS.PAYMENT_AMOUNT), 0)
        INTO L_CROSS_AMOUNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (CPS.OBJECT_VERSION_NUMBER = 2 AND
             CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
         AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS, G_PAY_STATUS_LEGACY_SUCCESS);
      -- 返回当前计算或处理结果，供上层流程继续判断。
      RETURN L_CROSS_AMOUNT;
   END;
   /*============================================================================
   Procedure :  UPDATE_PAY_SCHED_STATUS
   Purpose   :  统一回写付款计划中间表处理状态，按发票号、供应商、公司编码和更新标识
                定位当前请求锁定的数据，确保 CREATE/UPDATE/无单号拆分三段逻辑状态口径一致。
                V1.0 2026-05-07 echizen_hua: 由原付款计划包迁移状态回写逻辑。
   ==============================================================================*/
   PROCEDURE UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  OUT VARCHAR2,
                                   X_RETURN_MSG     OUT VARCHAR2,
                                   P_INVOICE_NUMBER IN VARCHAR2,
                                   P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                   P_SHORT_CODE     IN NUMBER,
                                   P_UPDATE_FLAG    IN VARCHAR2,
                                   P_STATUS_CODE    IN VARCHAR2,
                                   P_ERROR_MSG      IN VARCHAR2 DEFAULT NULL,
                                   P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      L_ROW_COUNT NUMBER := 0;
   -- UPDATE_PAY_SCHED_STATUS 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PAY_SCHEDULE',
                        P_STATUS => P_STATUS_CODE,
                        P_MODULE => 'UPDATE_PAY_SCHED_STATUS');
      LOG_PAY_SCHEDULE('回写付款计划中间表状态，INVOICE_NUMBER=' || P_INVOICE_NUMBER ||
                       '，VENDOR_ID=' || NVL(TO_CHAR(P_VENDOR_ID), 'ALL') ||
                       '，SHORT_CODE=' || P_SHORT_CODE ||
                       '，UPDATE_FLAG=' || P_UPDATE_FLAG ||
                       '，STATUS=' || P_STATUS_CODE ||
                       '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'));

      -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.INT_STATUS = P_STATUS_CODE,
             CPS.INT_MES    = P_ERROR_MSG,
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (CPS.OBJECT_VERSION_NUMBER = 2 AND
             CPS.REQUEST_ID = P_LOCK_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      LOG_PAY_SCHEDULE('付款计划中间表状态回写完成，影响行数=' || L_ROW_COUNT ||
                       '，INVOICE_NUMBER=' || P_INVOICE_NUMBER);

      IF L_ROW_COUNT = 0 THEN
         LOG_PAY_SCHEDULE('付款计划中间表状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INVOICE_NUMBER=' ||
                          P_INVOICE_NUMBER ||
                          '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'));
      END IF;
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SUBSTR(SQLERRM, 1, 2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款计划中间表状态回写异常：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'UPDATE_PAY_SCHED_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
   END;
   /*===============================================================
   * @Description 锁定 AP 发票主记录，作为付款计划直接 DML 前的发票级并发闸门。
   * @param P_INVOICE_ID AP 发票 ID
   * @return X_RETURN_STATUS/X_MSG_DATA 锁定结果与错误信息
   * @Author echizen_hua
   * @Date 2026-05-07
   ===============================================================*/
   PROCEDURE LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    IN NUMBER,
                                          X_RETURN_STATUS OUT VARCHAR2,
                                          X_MSG_DATA      OUT VARCHAR2) IS
      L_INVOICE_ID NUMBER;
   -- LOCK_AP_INVOICE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      SELECT AIA.INVOICE_ID
        INTO L_INVOICE_ID
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_ID = P_INVOICE_ID
         AND AIA.CANCELLED_DATE IS NULL
       FOR UPDATE NOWAIT;
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '发票不存在或已取消，不允许维护付款计划，INVOICE_ID=' || P_INVOICE_ID;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := CASE
                               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                               WHEN SQLCODE = -54 THEN
                                '锁定发票付款计划失败：发票正在被其他请求处理，请稍后重试，INVOICE_ID=' || P_INVOICE_ID || '，错误：' || SQLERRM
                               ELSE
                                '锁定发票付款计划失败，INVOICE_ID=' || P_INVOICE_ID || '，错误：' || SQLERRM
                            END;
   END LOCK_AP_INVOICE_PAY_SCHEDULE;

   /*===============================================================
   * @Description 校验付款计划是否允许维护，拦截已支付、已推资金和拆分金额不足场景。
   * @param P_INVOICE_ID AP 发票 ID
   * @param P_PAYMENT_NUM 付款计划序号
   * @param P_ACTION_CODE 操作类型
   * @param P_HANDLE_AMOUNT 本次处理金额
   * @return X_RETURN_STATUS/X_MSG_DATA 校验结果与错误信息
   * @Author echizen_hua
   * @Date 2026-05-07
   ===============================================================*/
   PROCEDURE VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    IN NUMBER,
                                        P_PAYMENT_NUM   IN NUMBER DEFAULT NULL,
                                        P_ACTION_CODE   IN VARCHAR2,
                                        P_HANDLE_AMOUNT IN NUMBER DEFAULT NULL,
                                        X_RETURN_STATUS OUT VARCHAR2,
                                        X_MSG_DATA      OUT VARCHAR2) IS
      L_COUNT          NUMBER;
      L_PAID_COUNT     NUMBER := 0;
      L_PUSHED_COUNT   NUMBER := 0;
      L_AMOUNT_OK_COUNT NUMBER := 0;
   -- VALIDATE_PAY_SCHEDULE_EDIT 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      SELECT COUNT(1)
        INTO L_COUNT
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_ID = P_INVOICE_ID
         AND AIA.CANCELLED_DATE IS NULL;

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_COUNT = 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '发票不存在或已取消，不允许维护付款计划，INVOICE_ID=' || P_INVOICE_ID;
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN;
      END IF;

      /**
       * @Description
          v1.1 2026-05-10 19:30:00 合并付款计划已支付、已推资金和金额充足性校验，
                                  减少循环拆分时 AP_PAYMENT_SCHEDULES_ALL 重复访问次数。
       * @Author echizen_hua
       * @Date 2026-05-10 19:30:00
       **/
      SELECT NVL(SUM(CASE
                        WHEN NVL(APS.PAYMENT_STATUS_FLAG, 'N') = 'Y' THEN
                         1
                        ELSE
                         0
                     END), 0),
             NVL(SUM(CASE
                        WHEN NVL(APS.ATTRIBUTE1, 'N') <> 'N' THEN
                         1
                        ELSE
                         0
                     END), 0),
             NVL(SUM(CASE
                        -- 捕获当前处理节点异常，回滚未完成变更并回写错误信息。
                        WHEN P_PAYMENT_NUM IS NOT NULL AND NVL(P_HANDLE_AMOUNT, 0) > 0 AND
                             APS.PAYMENT_NUM = P_PAYMENT_NUM AND
                             APS.AMOUNT_REMAINING >= P_HANDLE_AMOUNT THEN
                         1
                        ELSE
                         0
                     END), 0)
        INTO L_PAID_COUNT,
             L_PUSHED_COUNT,
             L_AMOUNT_OK_COUNT
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND (P_PAYMENT_NUM IS NULL OR APS.PAYMENT_NUM = P_PAYMENT_NUM);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_PAID_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划已支付，不允许维护，INVOICE_ID=' || P_INVOICE_ID ||
                            '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL');
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN;
      END IF;

      IF L_PUSHED_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划已推送资金系统，不允许维护，INVOICE_ID=' || P_INVOICE_ID ||
                            '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL');
         RETURN;
      END IF;

      IF P_PAYMENT_NUM IS NOT NULL AND NVL(P_HANDLE_AMOUNT, 0) > 0 AND L_AMOUNT_OK_COUNT = 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划剩余金额不足，不允许拆分，INVOICE_ID=' || P_INVOICE_ID ||
                            '，PAYMENT_NUM=' || P_PAYMENT_NUM ||
                            '，HANDLE_AMOUNT=' || P_HANDLE_AMOUNT;
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '校验付款计划维护安全性失败，INVOICE_ID=' || P_INVOICE_ID ||
                            '，ACTION=' || P_ACTION_CODE || '，错误：' || SQLERRM;
   END VALIDATE_PAY_SCHEDULE_EDIT;

   /*===============================================================
   * @Description 校验付款计划金额汇总结果，防止直接 DML 后产生负数付款计划。
   * @param P_INVOICE_ID AP 发票 ID
   * @return X_RETURN_STATUS/X_MSG_DATA 校验结果与错误信息
   * @Author echizen_hua
   * @Date 2026-05-07
   ===============================================================*/
   PROCEDURE VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    IN NUMBER,
                                            X_RETURN_STATUS OUT VARCHAR2,
                                            X_MSG_DATA      OUT VARCHAR2) IS
      L_NEG_COUNT NUMBER;
      L_INVOICE_TYPE_LOOKUP_CODE AP_INVOICES_ALL.INVOICE_TYPE_LOOKUP_CODE%TYPE;
   -- VALIDATE_PAY_SCHEDULE_SUMMARY 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      -- 1. 贷项发票标准付款计划允许为负数，普通发票仍继续执行负数防护。
      SELECT MAX(AIA.INVOICE_TYPE_LOOKUP_CODE)
        INTO L_INVOICE_TYPE_LOOKUP_CODE
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_ID = P_INVOICE_ID;

      IF L_INVOICE_TYPE_LOOKUP_CODE = 'CREDIT' THEN
         LOG_PAY_SCHEDULE('贷项发票允许负数付款计划，INVOICE_ID=' || P_INVOICE_ID ||
                          '，INVOICE_TYPE_LOOKUP_CODE=' ||
                          L_INVOICE_TYPE_LOOKUP_CODE);
         RETURN;
      END IF;

      -- 2. 非贷项发票不允许直接 DML 后产生负数付款计划。
      SELECT COUNT(1)
        INTO L_NEG_COUNT
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND (NVL(APS.GROSS_AMOUNT, 0) < 0 OR
             NVL(APS.AMOUNT_REMAINING, 0) < 0 OR
             NVL(APS.INV_CURR_GROSS_AMOUNT, 0) < 0);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_NEG_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划金额出现负数，不允许提交，INVOICE_ID=' || P_INVOICE_ID;
      END IF;
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
          X_MSG_DATA      := '校验付款计划汇总失败，INVOICE_ID=' || P_INVOICE_ID || '，错误：' || SQLERRM;
   END VALIDATE_PAY_SCHEDULE_SUMMARY;

   /*===============================================================
   * @Description 付款计划标准表直接 DML 日志，保留业务动作关键数据，便于上线排障定位。
   * @param P_ACTION 操作类型
   * @param P_INVOICE_ID AP 发票 ID
   * @param P_PAYMENT_NUM 付款计划号
   * @param P_AMOUNT 本次处理金额
   * @param P_CONTEXT 业务上下文
   * @Author echizen_hua
   * @Date 2026-05-09 00:00:00
   ===============================================================*/
   PROCEDURE LOG_PAY_SCHEDULE_DML(P_ACTION      IN VARCHAR2,
                                  P_INVOICE_ID  IN NUMBER,
                                  P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                  P_AMOUNT      IN NUMBER DEFAULT NULL,
                                  P_CONTEXT     IN VARCHAR2 DEFAULT NULL) IS
   -- LOG_PAY_SCHEDULE_DML 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      LOG_PAY_SCHEDULE('AP_PAYMENT_SCHEDULES_ALL DML，ACTION=' || P_ACTION ||
                       '，INVOICE_ID=' || P_INVOICE_ID ||
                       '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'NULL') ||
                       '，AMOUNT=' || NVL(TO_CHAR(P_AMOUNT), 'NULL') ||
                       '，CONTEXT=' || NVL(P_CONTEXT, 'NULL'));
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END LOG_PAY_SCHEDULE_DML;

   /*============================================================================
   Procedure :  BACKUP_PAY_SCHEDULE_BEFORE_DML
   Purpose   :  标准表 AP_PAYMENT_SCHEDULES_ALL 直接 DML 前自动写入快照，
                用于上线后按 REQUEST_ID/ACTION_CODE 追溯和人工受控回滚。
                V1.0 2026-05-09 echizen_hua: 接入付款计划标准表 DML 安全层。
   ==============================================================================*/
   PROCEDURE BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      IN VARCHAR2,
                                            P_CONTEXT     IN VARCHAR2,
                                            P_INVOICE_ID  IN NUMBER,
                                            P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                            P_AMOUNT      IN NUMBER DEFAULT NULL,
                                            P_SNAPSHOT_STAGE IN VARCHAR2 DEFAULT 'BEFORE') IS
      L_ROW_COUNT  NUMBER := 0;
      L_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
   -- BACKUP_PAY_SCHEDULE_BEFORE_DML 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      INSERT INTO CUX_AP_PAY_SCHED_BAK
         (BACKUP_ID,
          BACKUP_DATE,
          REQUEST_ID,
          ACTION_CODE,
          CONTEXT_CODE,
          SNAPSHOT_STAGE,
          INVOICE_ID,
          PAYMENT_NUM,
          APS_ROWID,
          DUE_DATE,
          GROSS_AMOUNT,
          AMOUNT_REMAINING,
          INV_CURR_GROSS_AMOUNT,
          PAYMENT_STATUS_FLAG,
          HOLD_FLAG,
          ATTRIBUTE1,
          ATTRIBUTE2,
          ATTRIBUTE3,
          ATTRIBUTE4,
          CHANGE_AMOUNT,
          SNAPSHOT_DATA,
          CREATED_BY,
          CREATION_DATE,
          LAST_UPDATED_BY,
          LAST_UPDATE_DATE,
          LAST_UPDATE_LOGIN)
         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT CUX_AP_PAY_SCHED_BAK_S.NEXTVAL,
                SYSDATE,
                L_REQUEST_ID,
                SUBSTRB(P_ACTION, 1, 100),
                SUBSTRB(P_CONTEXT, 1, 100),
                SUBSTRB(NVL(P_SNAPSHOT_STAGE, 'BEFORE'), 1, 30),
                APS.INVOICE_ID,
                APS.PAYMENT_NUM,
                APS.ROWID,
                APS.DUE_DATE,
                APS.GROSS_AMOUNT,
                APS.AMOUNT_REMAINING,
                APS.INV_CURR_GROSS_AMOUNT,
                APS.PAYMENT_STATUS_FLAG,
                APS.HOLD_FLAG,
                APS.ATTRIBUTE1,
                APS.ATTRIBUTE2,
                APS.ATTRIBUTE3,
                APS.ATTRIBUTE4,
                P_AMOUNT,
                SUBSTRB('DUE_DATE=' || TO_CHAR(APS.DUE_DATE, 'YYYY-MM-DD') ||
                        ';GROSS_AMOUNT=' || APS.GROSS_AMOUNT ||
                        ';AMOUNT_REMAINING=' || APS.AMOUNT_REMAINING ||
                        ';INV_CURR_GROSS_AMOUNT=' || APS.INV_CURR_GROSS_AMOUNT ||
                        ';PAYMENT_STATUS_FLAG=' || APS.PAYMENT_STATUS_FLAG ||
                        ';HOLD_FLAG=' || APS.HOLD_FLAG ||
                        ';ATTRIBUTE1=' || APS.ATTRIBUTE1 ||
                        ';ATTRIBUTE2=' || APS.ATTRIBUTE2 ||
                        ';ATTRIBUTE3=' || APS.ATTRIBUTE3 ||
                        ';ATTRIBUTE4=' || APS.ATTRIBUTE4 ||
                        ';CHANGE_AMOUNT=' || P_AMOUNT,
                        1,
                        4000),
                FND_GLOBAL.USER_ID,
                SYSDATE,
                FND_GLOBAL.USER_ID,
                SYSDATE,
                FND_GLOBAL.LOGIN_ID
           FROM AP_PAYMENT_SCHEDULES_ALL APS
          WHERE APS.INVOICE_ID = P_INVOICE_ID
            AND (P_PAYMENT_NUM IS NULL OR APS.PAYMENT_NUM = P_PAYMENT_NUM);

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      LOG_PAY_SCHEDULE('付款计划DML前快照完成，ACTION=' || P_ACTION ||
                       '，STAGE=' || NVL(P_SNAPSHOT_STAGE, 'BEFORE') ||
                       '，CONTEXT=' || P_CONTEXT ||
                       '，INVOICE_ID=' || P_INVOICE_ID ||
                       '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL') ||
                       '，快照行数=' || L_ROW_COUNT);
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         LOG_PAY_SCHEDULE('付款计划DML前快照失败，ACTION=' || P_ACTION ||
                          '，STAGE=' || NVL(P_SNAPSHOT_STAGE, 'BEFORE') ||
                          '，CONTEXT=' || P_CONTEXT ||
                          '，INVOICE_ID=' || P_INVOICE_ID ||
                          '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL') ||
                          '，错误：' || SQLCODE || SQLERRM ||
                          '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END BACKUP_PAY_SCHEDULE_BEFORE_DML;

   /*===============================================================
   * @Description 创建付款计划：处理 CUX_PAYMENT_SCHEDULES 中 UPDATE_FLAG='N' 的数据，
   *              将 AP 导入生成的默认付款计划替换为 HEC 明细付款计划。
   *              关键逻辑：先校验发票剩余金额与中间表计划金额一致；如原默认计划已部分支付，
   *              仅冲减未支付部分；未支付时删除默认计划后按 HEC 行逐条插入。
   * @param X_RETURN_STATUS 返回处理状态，S成功，E失败
   * @param X_RETURN_MSG 返回错误信息
   * @param X_ERR_COUNT 失败记录数
   * @param P_ORG_ID EBS 业务实体 ID，可为空表示全 OU
   * @param P_INVOICE_NUM AP 发票号码，可为空
   * @param P_USER HEC 用户标识，可为空
   * @param P_LOCK_REQUEST_ID 当前请求锁定 ID，非空时只处理本请求锁定记录
   * @param P_PAY_SCHEDULE_NUM 付款计划接口业务单号；为空时沿用 AP 发票号
   * @Author echizen_hua
   * @Date 2026-05-07
   ===============================================================*/
   PROCEDURE CREATE_PAY_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                             P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL) IS

      V_INTERFACE_ID NUMBER;
      L_EFFECTIVE_PAY_SCHEDULE_NUM VARCHAR2(240) := NVL(P_PAY_SCHEDULE_NUM, P_INVOICE_NUM);
      -- 创建付款计划头游标：一张 AP 发票对应一组 HEC 付款计划行，按发票号/供应商/公司编码聚合后处理。
      CURSOR CUR_INS_SCHEDULE_HEADERS IS
         SELECT DISTINCT CPS.EXPENSE_DOC_NUM,
                         AIA.INVOICE_NUM     AP_INVOICE_NUM,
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
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.UPDATE_FLAG = 'N' --新增付款计划
            -- V1.4 2026-05-10 echizen_hua: 可空发票号过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((L_EFFECTIVE_PAY_SCHEDULE_NUM IS NULL AND CPS.EXPENSE_DOC_NUM IS NOT NULL) OR
                CPS.EXPENSE_DOC_NUM = L_EFFECTIVE_PAY_SCHEDULE_NUM)
            AND CPS.ORG_ID = HOU.SHORT_CODE
            AND AIA.INVOICE_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)
            AND AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
            AND AIA.ORG_ID = HOU.ORGANIZATION_ID
            -- V1.4 2026-05-10 echizen_hua: 可空 OU 过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_ORG_ID IS NULL AND HOU.ORGANIZATION_ID IS NOT NULL) OR HOU.ORGANIZATION_ID = P_ORG_ID)
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID));

      CURSOR CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER IN VARCHAR2,
                                    P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                    P_SHORT_CODE     IN NUMBER,
                                    P_UPDATE_FLAG    IN VARCHAR2) IS
         SELECT CPS.INTERFACE_ID,
                CPS.EXPENSE_DOC_NUM,
                CPS.VENDOR_ID,
                CPS.ORG_ID,
                CPS.PLANNED_PAYMENT_ID,
                CPS.SOURCE_ID,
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
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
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
      L_DEBUG_MSG                 VARCHAR2(4000);
      L_SAFE_STATUS               VARCHAR2(1);
      L_SAFE_MSG                  VARCHAR2(4000);
      L_EXCEPTION EXCEPTION;
   -- CREATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_ERR_COUNT     := 0;
      FOR REC_INS_SCHEDULE_HEADERS IN CUR_INS_SCHEDULE_HEADERS
      LOOP
         L_PAYED := 'N';
         BEGIN
            -- 1.1 每张发票创建付款计划使用固定分隔日志，方便并发请求输出中区分单据明细。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_INS_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划创建' ||
                             REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '开始处理====================');
            LOG_PAY_SCHEDULE('EXPENSE_DOC_NUM=' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '，VENDOR_ID=' || TO_CHAR(REC_INS_SCHEDULE_HEADERS.VENDOR_ID) ||
                             '，COMPANY_CODE=' || TO_CHAR(REC_INS_SCHEDULE_HEADERS.SHORT_CODE) ||
                             '，ORG_ID=' || TO_CHAR(REC_INS_SCHEDULE_HEADERS.ORG_ID));
            LOG_PAY_SCHEDULE('发票号:' || REC_INS_SCHEDULE_HEADERS.AP_INVOICE_NUM ||
                             '，付款计划接口单号:' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '进行创建付款计划');
            L_INVOICE_NUMBER := REC_INS_SCHEDULE_HEADERS.AP_INVOICE_NUM;
            L_VENDOR_ID      := REC_INS_SCHEDULE_HEADERS.VENDOR_ID;
            L_SHORT_CODE     := REC_INS_SCHEDULE_HEADERS.SHORT_CODE;
            L_UPDATE_FLAG    := REC_INS_SCHEDULE_HEADERS.UPDATE_FLAG;
            -- CREATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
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
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG       := '查询AP发票信息失败，发票号=' || L_INVOICE_NUMBER || '，错误：' || SQLERRM;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  LOG_PAY_SCHEDULE(L_MSG);
                  RAISE L_EXCEPTION;
            END;

            LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    => L_INVOICE_ID,
                                         X_RETURN_STATUS => L_SAFE_STATUS,
                                         X_MSG_DATA      => L_SAFE_MSG);
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;

            -- 执行当前业务步骤，后续根据返回结果继续处理。
            VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => L_INVOICE_ID,
                                       P_ACTION_CODE   => 'CREATE',
                                       X_RETURN_STATUS => L_SAFE_STATUS,
                                       X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            IF X_RETURN_STATUS = 'S' THEN
               -- 1. 付款计划创建前先校验 HEC 明细计划金额合计必须等于 AP 发票未支付金额。
               L_CROSS_AMOUNT := GET_PAY_SCHED_CROSS_AMOUNT(P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                                  P_VENDOR_ID      => L_VENDOR_ID,
                                                  P_SHORT_CODE     => L_SHORT_CODE,
                                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                                  P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
               SELECT AIA.INVOICE_AMOUNT - NVL(AIA.AMOUNT_PAID, 0)
                 INTO L_INVOICE_REMAIN_AMOUNT
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_ID = L_INVOICE_ID;

               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF L_INVOICE_REMAIN_AMOUNT <> L_CROSS_AMOUNT THEN
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  L_MSG       := '进行创建付款计划时发现明细行的总金额与发票未支付金额不一致';
                  LOG_PAY_SCHEDULE('发票号:' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                      '进行创建付款计划时发现明细行的总金额与发票未支付金额不一致!');
                  RAISE L_EXCEPTION;
               END IF;
               --已经部分支付的进行状态更新
               -- 2. 保留已部分支付的默认付款计划历史金额；未支付的默认计划可整体删除后重建。
               LOG_PAY_SCHEDULE_DML(P_ACTION     => 'UPDATE_PARTIAL_PAID_DEFAULT',
                                    P_INVOICE_ID => L_INVOICE_ID,
                                    P_CONTEXT    => 'CREATE_PAY_SCHEDULE');
               BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION     => 'UPDATE_PARTIAL_PAID_DEFAULT',
                                               P_CONTEXT    => 'CREATE_PAY_SCHEDULE',
                                               P_INVOICE_ID => L_INVOICE_ID);
               UPDATE AP_PAYMENT_SCHEDULES_ALL PS
                  SET PS.AMOUNT_REMAINING    = 0,
                      PS.PAYMENT_STATUS_FLAG = 'Y',
                      PS.GROSS_AMOUNT        = PS.GROSS_AMOUNT - NVL(PS.AMOUNT_REMAINING, 0),
                      -- V1.1 2026-05-07 echizen_hua: 原付款计划金额被冲减时同步维护发票币金额，
                      -- 避免 INV_CURR_GROSS_AMOUNT 汇总与 GROSS_AMOUNT/AMOUNT_REMAINING 不一致。
                      PS.INV_CURR_GROSS_AMOUNT = PS.INV_CURR_GROSS_AMOUNT -
                                                 NVL(PS.AMOUNT_REMAINING, 0)
                WHERE PS.INVOICE_ID = L_INVOICE_ID
                  AND PS.GROSS_AMOUNT > NVL(PS.AMOUNT_REMAINING, 0); --已经有支付金额的
               LOG_PAY_SCHEDULE('更新已部分支付默认付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                '，影响行数=' || SQL%ROWCOUNT);
               IF SQL%FOUND THEN
                  --存在部分支付,
                  L_PAYED := 'Y';
               END IF;

               IF L_PAYED = 'N' THEN
                  --不存在支付行，则将创建的默认付款计划给删除
                  LOG_PAY_SCHEDULE_DML(P_ACTION     => 'DELETE_DEFAULT_FOR_CREATE',
                                       P_INVOICE_ID => L_INVOICE_ID,
                                       P_CONTEXT    => 'CREATE_PAY_SCHEDULE');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION     => 'DELETE_DEFAULT_FOR_CREATE',
                                                  P_CONTEXT    => 'CREATE_PAY_SCHEDULE',
                                                  P_INVOICE_ID => L_INVOICE_ID);
                  DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = L_INVOICE_ID;
                  LOG_PAY_SCHEDULE('删除默认付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                   '，影响行数=' || SQL%ROWCOUNT);
               END IF;

               --获取最大的pamyment_num
               SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                 INTO L_PAYMENT_NUM
                 FROM AP_PAYMENT_SCHEDULES_ALL APS
                WHERE APS.INVOICE_ID = L_INVOICE_ID;

               FOR REC_INS_SCHEDULE_LINES IN CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  -- 3. 按 HEC 付款计划明细逐条插入 AP 付款计划，保留计划 ID 和付款申请号便于资金侧追溯。
                  BEGIN
                     --检查付款方式
                     BEGIN
                        L_DEBUG_MSG := '校验付款方式，INVOICE_ID=' || L_INVOICE_ID ||
                                       '，INTERFACE_ID=' || REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                       '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                       '，PAYMENT_METHOD=' ||
                                       NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK') ||
                                       '，PAYMENT_AMOUNT=' ||
                                       REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                       '，FROZEN_FLAG=' ||
                                       NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG, 'N') ||
                                       '，DUE_DATE=' ||
                                       TO_CHAR(REC_INS_SCHEDULE_LINES.DUE_DATE,
                                               'YYYY-MM-DD');
                        LOG_PAY_SCHEDULE(L_DEBUG_MSG);
                        SELECT PM.PAYMENT_METHOD_NAME
                          INTO L_PAYMENT_METHOD_NAME
                          FROM IBY_PAYMENT_METHODS_VL PM
                         WHERE PM.INACTIVE_DATE IS NULL
                           AND PM.PAYMENT_METHOD_CODE =
                               NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK');
                      EXCEPTION
                         WHEN OTHERS THEN
                            L_MSG       := '付款方式错误，INTERFACE_ID=' ||
                                           REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                           '，PAYMENT_METHOD=' ||
                                           NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD,
                                               'CHECK') ||
                                           '，SQLCODE=' || SQLCODE ||
                                           '，SQLERRM=' || SUBSTR(SQLERRM, 1, 300) ||
                                           '，Backtrace=' ||
                                           DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
                            LOG_PAY_SCHEDULE(L_MSG);
                            X_ERR_COUNT := X_ERR_COUNT + 1;
                            RAISE L_EXCEPTION;
                      END;
                      --进行创建
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_CREATE',
                                          P_INVOICE_ID  => L_INVOICE_ID,
                                          P_PAYMENT_NUM => L_PAYMENT_NUM,
                                          P_AMOUNT      => REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                          P_CONTEXT     => 'CREATE_PAY_SCHEDULE');
                     L_DEBUG_MSG := '插入付款计划前准备快照，INVOICE_ID=' || L_INVOICE_ID ||
                                    '，INTERFACE_ID=' ||
                                    REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                    '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                    '，PAYMENT_AMOUNT=' ||
                                    REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                    '，FROZEN_FLAG=' ||
                                    NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG, 'N') ||
                                    '，PAYMENT_METHOD=' ||
                                    NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK') ||
                                    '，REQUEST_NO=' ||
                                    NVL(REC_INS_SCHEDULE_LINES.REQUEST_NO, '<NULL>') ||
                                    '，PLANNED_PAYMENT_ID=' ||
                                    NVL(TO_CHAR(REC_INS_SCHEDULE_LINES.PLANNED_PAYMENT_ID),
                                        '<NULL>');
                     LOG_PAY_SCHEDULE(L_DEBUG_MSG);
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_CREATE',
                                                    P_CONTEXT     => 'CREATE_PAY_SCHEDULE',
                                                    P_INVOICE_ID  => L_INVOICE_ID,
                                                    P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                    P_AMOUNT      => REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT);
                     LOG_PAY_SCHEDULE('插入付款计划前快照成功，INVOICE_ID=' || L_INVOICE_ID ||
                                      '，INTERFACE_ID=' ||
                                      REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                      '，PAYMENT_NUM=' || L_PAYMENT_NUM);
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
                          REC_INS_SCHEDULE_LINES.SOURCE_ID,
                          REC_INS_SCHEDULE_LINES.REQUEST_NO);
                      LOG_PAY_SCHEDULE('插入付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                       '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                       '，影响行数=' || SQL%ROWCOUNT);
                      -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                      -- 闭合新增付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                      BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_CREATE',
                                                     P_CONTEXT        => 'CREATE_PAY_SCHEDULE',
                                                     P_INVOICE_ID     => L_INVOICE_ID,
                                                     P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                     P_AMOUNT         => REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                     P_SNAPSHOT_STAGE => 'AFTER_INSERT');

                       L_PAYMENT_NUM := L_PAYMENT_NUM + 1;
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_MSG        := SUBSTR('创建付款计划插入阶段异常，INVOICE_ID=' ||
                                               L_INVOICE_ID ||
                                               '，INTERFACE_ID=' ||
                                               REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                               '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                               '，PAYMENT_AMOUNT=' ||
                                               REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                               '，FROZEN_FLAG=' ||
                                               NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG,
                                                   'N') ||
                                               '，PAYMENT_METHOD=' ||
                                               NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD,
                                                   'CHECK') ||
                                               '，REQUEST_NO=' ||
                                               NVL(REC_INS_SCHEDULE_LINES.REQUEST_NO,
                                                   '<NULL>') ||
                                               '，PLANNED_PAYMENT_ID=' ||
                                               NVL(TO_CHAR(REC_INS_SCHEDULE_LINES.PLANNED_PAYMENT_ID),
                                                   '<NULL>') ||
                                               '，SQLCODE=' || SQLCODE ||
                                               '，SQLERRM=' ||
                                               SUBSTR(SQLERRM, 1, 500) ||
                                               '，Backtrace=' ||
                                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                               1,
                                               500);
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_RETURN_MSG := X_RETURN_MSG || SQLERRM || SQLCODE;
                        X_ERR_COUNT  := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END LOOP;
            END IF;

            -- 执行当前业务步骤，后续根据返回结果继续处理。
            VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    => L_INVOICE_ID,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;

            -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
            UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                  X_RETURN_MSG     => X_RETURN_MSG,
                                  P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                  P_VENDOR_ID      => L_VENDOR_ID,
                                  P_SHORT_CODE     => L_SHORT_CODE,
                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                  P_STATUS_CODE    => G_PAY_STATUS_SUCCESS,
                                  P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
            -- 提交当前处理结果，固化状态回写、快照或锁释放。
            COMMIT;
            -- 1.8 每张发票创建付款计划结束时输出同款分隔日志，保留返回状态便于快速定位失败单据。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_INS_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划创建' ||
                             REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '处理结束====================');
            LOG_PAY_SCHEDULE('处理结果：STATUS=S');
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK; --回滚数据
               UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                     X_RETURN_MSG     => X_RETURN_MSG,
                                     P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                     P_VENDOR_ID      => L_VENDOR_ID,
                                     P_SHORT_CODE     => L_SHORT_CODE,
                                     P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                     P_STATUS_CODE    => G_PAY_STATUS_FAILED,
                                     P_ERROR_MSG      => L_MSG,
                                     P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
               COMMIT;
               -- 1.9 创建付款计划异常分支同样输出结束分隔日志，避免并发日志块不闭合。
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_INS_SCHEDULE_HEADERS%ROWCOUNT) ||
                                '张付款计划创建' ||
                                REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
         END;
      END LOOP;
      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF X_ERR_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         -- V1.1 2026-05-10 echizen_hua: 补充顶层异常日志，避免入口只返回 E 丢失 SQLCODE 和 Backtrace。
            X_RETURN_MSG    := SUBSTRB('CREATE_PAY_SCHEDULE异常：' || SQLCODE || SQLERRM ||
                                    '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                    1,
                                    2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_RETURN_MSG,
                                               P_MODULE => 'CREATE_PAY_SCHEDULE',
                                               P_PACKAGE_NAME => G_PKG_NAME);
   END CREATE_PAY_SCHEDULE;

   /*==================================================
   * @Description 更新已有付款计划：处理 CUX_PAYMENT_SCHEDULES 中 UPDATE_FLAG='Y' 且带发票号的数据，
   *              按 PLANNED_PAYMENT_ID 定位原付款计划行，支持只更新到期日或拆分出新的付款计划行。
   *              关键逻辑：目标行必须未支付、未推资金且剩余金额足够；拆分时原行暂挂并插入目标计划。
   * @param X_RETURN_STATUS 返回处理状态，S成功，E失败
   * @param X_RETURN_MSG 返回错误信息
   * @param X_ERR_COUNT 失败记录数
   * @param P_ORG_ID EBS 业务实体 ID，可为空表示全 OU
   * @param P_INVOICE_NUM AP 发票号码，可为空
   * @param P_USER HEC 用户标识，可为空
   * @param P_LOCK_REQUEST_ID 当前请求锁定 ID，非空时只处理本请求锁定记录
   * @Author echizen_hua
   * @Date 2026-05-07
   ==================================================*/
   PROCEDURE UPDATE_PAY_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS

      V_INTERFACE_ID NUMBER;
      -- 更新付款计划头游标：按发票号/供应商/公司编码聚合 UPDATE_FLAG='Y' 的有单号调整数据。
      CURSOR CUR_UPD_SCHEDULE_HEADERS IS
         SELECT DISTINCT CPS.EXPENSE_DOC_NUM,
                         CPS.VENDOR_ID,
                         CPS.ORG_ID          SHORT_CODE,
                         HOU.ORGANIZATION_ID ORG_ID,
                         CPS.UPDATE_FLAG
           FROM CUX_PAYMENT_SCHEDULES CPS,
                HR_OPERATING_UNITS    HOU
          WHERE 1 = 1
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.UPDATE_FLAG = 'Y' --新增付款计划
            -- V1.4 2026-05-10 echizen_hua: 可空发票号过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_INVOICE_NUM IS NULL AND CPS.EXPENSE_DOC_NUM IS NOT NULL) OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)
            AND CPS.ORG_ID = HOU.SHORT_CODE
            -- V1.4 2026-05-10 echizen_hua: 可空 OU 过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_ORG_ID IS NULL AND HOU.ORGANIZATION_ID IS NOT NULL) OR HOU.ORGANIZATION_ID = P_ORG_ID)
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
            AND EXISTS (SELECT 1
                   FROM AP_INVOICES_ALL AIA
                  WHERE AIA.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
                    AND AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
                    AND AIA.ORG_ID = HOU.ORGANIZATION_ID);

      CURSOR CUR_UPD_SCHEDULE_LINES(P_INVOICE_NUMBER IN VARCHAR2,
                                    P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                    P_SHORT_CODE     IN NUMBER,
                                    P_UPDATE_FLAG    IN VARCHAR2) IS
         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT CPS.INTERFACE_ID,
                CPS.EXPENSE_DOC_NUM,
                CPS.VENDOR_ID,
                CPS.ORG_ID,
                CPS.PLANNED_PAYMENT_ID,
                CPS.SOURCE_ID,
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
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID));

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
      L_SAFE_STATUS               VARCHAR2(1);
      L_SAFE_MSG                  VARCHAR2(4000);
      L_FROZEN_PAYMENT_NUM        AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM%TYPE;
      L_SPECIAL_PAY_LINE_HANDLED  BOOLEAN;
      L_EXCEPTION EXCEPTION;
   -- UPDATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_ERR_COUNT     := 0;
      FOR REC_UPD_SCHEDULE_HEADERS IN CUR_UPD_SCHEDULE_HEADERS
      LOOP

         BEGIN
            -- 1.1 每张发票更新付款计划使用固定分隔日志，方便并发请求输出中区分单据明细。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_UPD_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划更新' ||
                             REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '开始处理====================');
            LOG_PAY_SCHEDULE('EXPENSE_DOC_NUM=' || REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '，VENDOR_ID=' || TO_CHAR(REC_UPD_SCHEDULE_HEADERS.VENDOR_ID) ||
                             '，COMPANY_CODE=' || TO_CHAR(REC_UPD_SCHEDULE_HEADERS.SHORT_CODE) ||
                             '，ORG_ID=' || TO_CHAR(REC_UPD_SCHEDULE_HEADERS.ORG_ID));
            LOG_PAY_SCHEDULE('发票号:' || REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM || '进行更新付款计划');
            L_INVOICE_NUMBER := REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM;
            L_VENDOR_ID      := REC_UPD_SCHEDULE_HEADERS.VENDOR_ID;
            L_SHORT_CODE     := REC_UPD_SCHEDULE_HEADERS.SHORT_CODE;
            L_UPDATE_FLAG    := REC_UPD_SCHEDULE_HEADERS.UPDATE_FLAG;
            -- UPDATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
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
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG       := '查询AP发票信息失败，发票号=' || L_INVOICE_NUMBER || '，错误：' || SQLERRM;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  LOG_PAY_SCHEDULE(L_MSG);
                  RAISE L_EXCEPTION;
            END;

            LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    => L_INVOICE_ID,
                                         X_RETURN_STATUS => L_SAFE_STATUS,
                                         X_MSG_DATA      => L_SAFE_MSG);
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            IF X_RETURN_STATUS = 'S' THEN
               FOR REC_UPD_SCHEDULE_LINES IN CUR_UPD_SCHEDULE_LINES(P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  BEGIN
                     L_SPECIAL_PAY_LINE_HANDLED := FALSE;

                     -- 1.0 UPDATE_FLAG=Y 且 FROZEN_FLAG=N、付款申请号不为空时，
                     --     当前接口行表示付款行；需从同发票原冻结行扣减金额，再生成新的付款行。
                     IF NVL(REC_UPD_SCHEDULE_LINES.FROZEN_FLAG, 'N') = 'N' AND
                        REC_UPD_SCHEDULE_LINES.REQUEST_NO IS NOT NULL THEN
                        BEGIN
                           SELECT PAYMENT_NUM
                             INTO L_FROZEN_PAYMENT_NUM
                             FROM (SELECT APS.PAYMENT_NUM
                                     FROM AP_PAYMENT_SCHEDULES_ALL APS
                                    WHERE APS.INVOICE_ID = L_INVOICE_ID
                                      AND NVL(APS.HOLD_FLAG, 'N') = 'Y'
                                      AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                                      AND NVL(APS.PAYMENT_STATUS_FLAG, 'N') <> 'Y'
                                      AND APS.AMOUNT_REMAINING >=
                                          REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                                      AND APS.AMOUNT_REMAINING > 0
                                    ORDER BY APS.PAYMENT_NUM)
                            WHERE ROWNUM = 1;
                        EXCEPTION
                           WHEN NO_DATA_FOUND THEN
                              L_MSG       := '未找到可扣减的冻结付款计划行，发票号=' ||
                                             L_INVOICE_NUMBER ||
                                             '，付款申请号=' ||
                                             REC_UPD_SCHEDULE_LINES.REQUEST_NO;
                              X_ERR_COUNT := X_ERR_COUNT + 1;
                              LOG_PAY_SCHEDULE(L_MSG);
                              RAISE L_EXCEPTION;
                        END;

                        VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => L_INVOICE_ID,
                                                   P_PAYMENT_NUM   => L_FROZEN_PAYMENT_NUM,
                                                   P_ACTION_CODE   => 'SPLIT_FROZEN_PAY_LINE',
                                                   P_HANDLE_AMOUNT => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                   X_RETURN_STATUS => L_SAFE_STATUS,
                                                   X_MSG_DATA      => L_SAFE_MSG);
                        IF L_SAFE_STATUS <> 'S' THEN
                           L_MSG       := L_SAFE_MSG;
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           RAISE L_EXCEPTION;
                        END IF;

                        LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_FROZEN_SOURCE',
                                             P_INVOICE_ID  => L_INVOICE_ID,
                                             P_PAYMENT_NUM => L_FROZEN_PAYMENT_NUM,
                                             P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                             P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_FROZEN_SOURCE',
                                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID  => L_INVOICE_ID,
                                                       P_PAYMENT_NUM => L_FROZEN_PAYMENT_NUM,
                                                       P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);

                        -- 1.1 保留 0 金额冻结行：即使本次扣减后余额为 0，也不删除原冻结付款计划行。
                        UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                           SET APS.GROSS_AMOUNT          = APS.GROSS_AMOUNT -
                                                           REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               APS.INV_CURR_GROSS_AMOUNT = APS.INV_CURR_GROSS_AMOUNT -
                                                           REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               APS.AMOUNT_REMAINING      = APS.AMOUNT_REMAINING -
                                                           REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               APS.HOLD_FLAG             = 'Y'
                         WHERE APS.INVOICE_ID = L_INVOICE_ID
                           AND APS.PAYMENT_NUM = L_FROZEN_PAYMENT_NUM;

                        LOG_PAY_SCHEDULE('扣减原冻结付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                         '，PAYMENT_NUM=' || L_FROZEN_PAYMENT_NUM ||
                                         '，扣减金额=' ||
                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                         '，影响行数=' || SQL%ROWCOUNT);

                        SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                          INTO L_PAYMENT_NUM
                          FROM AP_PAYMENT_SCHEDULES_ALL APS
                         WHERE APS.INVOICE_ID = L_INVOICE_ID;

                        LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_FROZEN_PAY_LINE',
                                             P_INVOICE_ID  => L_INVOICE_ID,
                                             P_PAYMENT_NUM => L_PAYMENT_NUM,
                                             P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                             P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_FROZEN_PAY_LINE',
                                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID  => L_INVOICE_ID,
                                                       P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                       P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);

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
                            L_PAYMENT_NUM,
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
                            REC_UPD_SCHEDULE_LINES.SOURCE_ID,
                            REC_UPD_SCHEDULE_LINES.REQUEST_NO,
                            REC_UPD_SCHEDULE_LINES.INTERFACE_ID);

                        LOG_PAY_SCHEDULE('插入冻结转付款行完成，INVOICE_ID=' || L_INVOICE_ID ||
                                         '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                         '，影响行数=' || SQL%ROWCOUNT);
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_FROZEN_PAY_LINE',
                                                       P_CONTEXT        => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID     => L_INVOICE_ID,
                                                       P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                       P_AMOUNT         => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                       P_SNAPSHOT_STAGE => 'AFTER_INSERT');

                        L_SPECIAL_PAY_LINE_HANDLED := TRUE;
                     END IF;

                     IF NOT L_SPECIAL_PAY_LINE_HANDLED THEN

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
                        LOG_PAY_SCHEDULE('需要更新的付款计划行尚未创建付款计划,或者可支付金额为0');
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

                      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
                      IF L_DUMMY > 0 THEN
                         --更新due_date
                        LOG_PAY_SCHEDULE_DML(P_ACTION     => 'UPDATE_DUE_DATE',
                                             P_INVOICE_ID => L_INVOICE_ID,
                                             P_AMOUNT     => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                             P_CONTEXT    => 'UPDATE_PAY_SCHEDULE');
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION     => 'UPDATE_DUE_DATE',
                                                       P_CONTEXT    => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID => L_INVOICE_ID,
                                                       P_AMOUNT     => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);
                         UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                            SET APS.DUE_DATE = REC_UPD_SCHEDULE_LINES.DUE_DATE
                         WHERE APS.INVOICE_ID = L_INVOICE_ID
                           AND APS.ATTRIBUTE2 = REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID
                           AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                            AND APS.AMOUNT_REMAINING = REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                            AND APS.PAYMENT_STATUS_FLAG <> 'Y';
                        LOG_PAY_SCHEDULE('更新付款计划到期日完成，INVOICE_ID=' || L_INVOICE_ID ||
                                         '，PLANNED_PAYMENT_ID=' ||
                                         REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID ||
                                         '，影响行数=' || SQL%ROWCOUNT);

                         L_DUMMY := 0;
                      END IF;

                     -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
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
                           VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => DATA.INVOICE_ID,
                                                      P_PAYMENT_NUM   => DATA.PAYMENT_NUM,
                                                      P_ACTION_CODE   => 'SPLIT',
                                                      P_HANDLE_AMOUNT => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                      X_RETURN_STATUS => L_SAFE_STATUS,
                                                      X_MSG_DATA      => L_SAFE_MSG);
                           -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
                           IF L_SAFE_STATUS <> 'S' THEN
                              L_MSG       := L_SAFE_MSG;
                               X_ERR_COUNT := X_ERR_COUNT + 1;
                               RAISE L_EXCEPTION;
                            END IF;
                            --更新原有的gross_amount和amount_remaining.
                           LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_SPLIT_SOURCE',
                                                P_INVOICE_ID  => DATA.INVOICE_ID,
                                                P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                           BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_SPLIT_SOURCE',
                                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                          P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);
                             UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                               SET APS.GROSS_AMOUNT     = APS.GROSS_AMOUNT -
                                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  -- V1.1 2026-05-07 echizen_hua: 拆分原计划行时同步维护发票币金额。
                                  APS.INV_CURR_GROSS_AMOUNT = APS.INV_CURR_GROSS_AMOUNT -
                                                              REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  APS.AMOUNT_REMAINING = APS.AMOUNT_REMAINING -
                                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  APS.HOLD_FLAG        = 'Y'
                             WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                               AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                           LOG_PAY_SCHEDULE('拆分原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                            '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                            '，影响行数=' || SQL%ROWCOUNT);

                            --插入新的记录
                           SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                             INTO L_PAYMENT_NUM
                             FROM AP_PAYMENT_SCHEDULES_ALL APS
                            WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                           LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_SPLIT_TARGET',
                                                P_INVOICE_ID  => L_INVOICE_ID,
                                                P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                           BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_SPLIT_TARGET',
                                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                          P_INVOICE_ID  => L_INVOICE_ID,
                                                          P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                          P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);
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
                                REC_UPD_SCHEDULE_LINES.SOURCE_ID,
                                REC_UPD_SCHEDULE_LINES.REQUEST_NO,
                                REC_UPD_SCHEDULE_LINES.INTERFACE_ID);
                            LOG_PAY_SCHEDULE('插入拆分付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                             '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                             '，影响行数=' || SQL%ROWCOUNT);
                            -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                            -- 闭合拆分目标付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                            BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_SPLIT_TARGET',
                                                           P_CONTEXT        => 'UPDATE_PAY_SCHEDULE',
                                                           P_INVOICE_ID     => L_INVOICE_ID,
                                                           P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                           P_AMOUNT         => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                           P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                           END LOOP;
                      END IF;
                     END IF;
                   EXCEPTION
                      WHEN OTHERS THEN
                        IF L_MSG IS NULL THEN
                           L_MSG := SUBSTR(SQLERRM, 1, 500);
                        END IF;
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END LOOP;
            END IF;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    => L_INVOICE_ID,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
            UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                  X_RETURN_MSG     => X_RETURN_MSG,
                                  P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                  P_VENDOR_ID      => L_VENDOR_ID,
                                  P_SHORT_CODE     => L_SHORT_CODE,
                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                  P_STATUS_CODE    => G_PAY_STATUS_SUCCESS,
                                  P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
            -- 提交当前处理结果，固化状态回写、快照或锁释放。
            COMMIT;
            -- 1.8 每张发票更新付款计划结束时输出同款分隔日志，保留返回状态便于快速定位失败单据。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_UPD_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划更新' ||
                             REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '处理结束====================');
            LOG_PAY_SCHEDULE('处理结果：STATUS=S');
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK;
               UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                     X_RETURN_MSG     => X_RETURN_MSG,
                                     P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                     P_VENDOR_ID      => L_VENDOR_ID,
                                     P_SHORT_CODE     => L_SHORT_CODE,
                                     P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                     P_STATUS_CODE    => G_PAY_STATUS_FAILED,
                                     P_ERROR_MSG      => L_MSG,
                                     P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
               COMMIT;
               -- 1.9 更新付款计划异常分支同样输出结束分隔日志，避免并发日志块不闭合。
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_UPD_SCHEDULE_HEADERS%ROWCOUNT) ||
                                '张付款计划更新' ||
                                REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
         END;

      END LOOP;
      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF X_ERR_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         -- V1.1 2026-05-10 echizen_hua: 补充顶层异常日志，避免入口只返回 E 丢失 SQLCODE 和 Backtrace。
            X_RETURN_MSG    := SUBSTRB('UPDATE_PAY_SCHEDULE异常：' || SQLCODE || SQLERRM ||
                                    '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                    1,
                                    2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_RETURN_MSG,
                                               P_MODULE => 'UPDATE_PAY_SCHEDULE',
                                               P_PACKAGE_NAME => G_PKG_NAME);
   END UPDATE_PAY_SCHEDULE;

   /*============================================================================
   Procedure :  UPDATE_PAY_SCHEDULE2
   Purpose   :  无发票号付款计划更新：按供应商、地点、币种汇总可支付余额，
                从已验证且暂挂的 AP 付款计划中按日期顺序拆分出 HEC 指定付款金额。
                关键逻辑：先做供应商余额总量校验，再逐张发票锁定付款计划行并拆分；
                全部 DML 前后写入快照，便于按请求回溯。
                V1.0 2026-05-07 echizen_hua: 由原 UPDATE_SCHEDULE2 迁移。
   ==============================================================================*/
   PROCEDURE UPDATE_PAY_SCHEDULE2(X_RETURN_STATUS OUT VARCHAR2,
                               X_RETURN_MSG    OUT VARCHAR2,
                               X_ERR_COUNT     OUT NUMBER,
                               P_ORG_ID        IN NUMBER,
                               P_USER          IN VARCHAR2 DEFAULT NULL,
                               P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      L_AVAIL_AMOUNT  NUMBER;
      L_REMAIN_AMOUNT NUMBER; --剩余可处理金额
      L_HANDLE_AMOUNT NUMBER; --本次处理金额
      L_MSG           VARCHAR2(500);
      L_SAFE_STATUS   VARCHAR2(1);
      L_SAFE_MSG      VARCHAR2(4000);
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
      L_BATCH_INTERFACE_COUNT     NUMBER := 0;
      L_BATCH_INVOICE_COUNT       NUMBER := 0;
      L_BATCH_INSERT_COUNT        NUMBER := 0;
      L_BATCH_UPDATE_COUNT        NUMBER := 0;
      L_BATCH_DELETE_COUNT        NUMBER := 0;
      -- 候选付款计划游标：只选取同供应商/地点/币种、已验证、未推资金、未支付且暂挂的可拆分计划。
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
   -- UPDATE_PAY_SCHEDULE2 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
      X_ERR_COUNT := 0;
      LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2批次开始，P_ORG_ID=' || NVL(TO_CHAR(P_ORG_ID), 'ALL') ||
                       '，P_USER=' || NVL(P_USER, 'ALL') ||
                       '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'));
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
                              CPS.SOURCE_ID,
                              HOU.ORGANIZATION_ID    ORG_ID,
                              CPS.UPDATE_FLAG
                         FROM CUX_PAYMENT_SCHEDULES CPS,
                              HR_OPERATING_UNITS    HOU
                        WHERE 1 = 1
                          AND CPS.SOURCE_CODE = G_DOC_SOURCE
                          AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
                          /**
                           * @Description
                              v1.2 2026-05-09 10:30:00 无发票号更新付款计划支持 FAILED 状态自动重跑；
                                                      保留原有供应商余额校验、拆分和状态回写逻辑不变。
                           * @Author echizen_hua
                           * @Date 2026-05-09 10:30:00
                           **/
                          AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                         G_PAY_STATUS_FAILED,
                                         G_PAY_STATUS_LEGACY_UNPROCESS,
                                         G_PAY_STATUS_LEGACY_FAILED) --未处理/失败重跑
                          AND CPS.UPDATE_FLAG = 'Y' --更新付款计划
                           AND CPS.EXPENSE_DOC_NUM IS NULL
                           AND CPS.ORG_ID = HOU.SHORT_CODE
                           -- V1.4 2026-05-10 echizen_hua: 可空 OU 过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
                           AND ((P_ORG_ID IS NULL AND HOU.ORGANIZATION_ID IS NOT NULL) OR HOU.ORGANIZATION_ID = P_ORG_ID)
                           AND (P_LOCK_REQUEST_ID IS NULL OR
                               (CPS.OBJECT_VERSION_NUMBER = 2 AND
                               CPS.REQUEST_ID = P_LOCK_REQUEST_ID)))
      LOOP
         BEGIN
            L_BATCH_INTERFACE_COUNT := L_BATCH_INTERFACE_COUNT + 1;
            -- 1.1 每条无单号付款计划接口行使用固定分隔日志，方便并发请求输出中区分单据明细。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                             '条无单号付款计划' ||
                             TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                             '开始处理====================');
            LOG_PAY_SCHEDULE('INTERFACE_ID=' || TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                             '，VENDOR_ID=' || TO_CHAR(UPD_DATA.VENDOR_ID) ||
                             '，VENDOR_SITE_ID=' || TO_CHAR(UPD_DATA.VENDOR_SITE_ID) ||
                             '，PAYMENT_AMOUNT=' || TO_CHAR(UPD_DATA.PAYMENT_AMOUNT) ||
                             '，ORG_ID=' || TO_CHAR(UPD_DATA.ORG_ID));
            LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2处理接口行，INTERFACE_ID=' || UPD_DATA.INTERFACE_ID ||
                              '，VENDOR_ID=' || UPD_DATA.VENDOR_ID ||
                              '，VENDOR_SITE_ID=' || UPD_DATA.VENDOR_SITE_ID ||
                             '，PAYMENT_AMOUNT=' || UPD_DATA.PAYMENT_AMOUNT);
            -- 1. 先按供应商维度汇总可支付余额，避免进入逐发票拆分后才发现总余额不足。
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
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF L_AVAIL_AMOUNT < UPD_DATA.PAYMENT_AMOUNT THEN
               L_MSG       := '供应商可支付余额不足!';
               X_ERR_COUNT := X_ERR_COUNT + 1;
               LOG_PAY_SCHEDULE('供应商可支付余额不足');
               RAISE L_EXCEPTION;
            END IF;

            -- 2. 逐张消耗候选 AP 发票可支付余额，直到满足本条 HEC 无单号付款计划金额。
            --对付款计划进行拆分
            L_REMAIN_AMOUNT := UPD_DATA.PAYMENT_AMOUNT;
            FOR DATA IN CUR_INVOICE_DATA(P_ORG_ID         => UPD_DATA.ORG_ID,
                                         P_VENDOR_ID      => UPD_DATA.VENDOR_ID,
                                         P_VENDOR_SITE_ID => UPD_DATA.VENDOR_SITE_ID,
                                         P_CURRENCY_CODE  => UPD_DATA.CURRENCY_CODE)
            LOOP
               L_BATCH_INVOICE_COUNT := L_BATCH_INVOICE_COUNT + 1;
               IF L_REMAIN_AMOUNT <= 0 THEN
                  --可支付金额为0时退出循环
                  EXIT;
               END IF;
               LOG_PAY_SCHEDULE('拆分发票:' || DATA.INVOICE_NUM || '的付款计划');
               LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    => DATA.INVOICE_ID,
                                            X_RETURN_STATUS => L_SAFE_STATUS,
                                            X_MSG_DATA      => L_SAFE_MSG);
               IF L_SAFE_STATUS <> 'S' THEN
                  L_MSG       := L_SAFE_MSG;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  RAISE L_EXCEPTION;
               END IF;

               L_HANDLE_AMOUNT := ROUND(LEAST(DATA.AMOUNT_REMAINING, L_REMAIN_AMOUNT), 2); /*LEAST(DATA.AMOUNT_REMAINING, L_REMAIN_AMOUNT);*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
               VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM   => DATA.PAYMENT_NUM,
                                          P_ACTION_CODE   => 'SPLIT_NO_INVOICE',
                                          P_HANDLE_AMOUNT => L_HANDLE_AMOUNT,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
               IF L_SAFE_STATUS <> 'S' THEN
                  L_MSG       := L_SAFE_MSG;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  RAISE L_EXCEPTION;
               END IF;
               --如果余额大于当前行的可支付金额的处理
               IF L_REMAIN_AMOUNT >= DATA.AMOUNT_REMAINING THEN
                  IF DATA.GROSS_AMOUNT = DATA.AMOUNT_REMAINING THEN
                     --未支付的,将原有的付款计划删除,插入新的付款计划行;有部分支付的将已支付的更新后,再插入新的付款计划行
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_FULL',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => L_HANDLE_AMOUNT,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_FULL',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => L_HANDLE_AMOUNT);
                      -- 删除可被当前处理替换的旧付款计划数据，避免新旧计划重复生效。
                      DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号拆分删除原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_DELETE_COUNT := L_BATCH_DELETE_COUNT + SQL%ROWCOUNT;
                  ELSE
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_PART',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => L_HANDLE_AMOUNT,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_PART',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => L_HANDLE_AMOUNT);
                      UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                        SET APS.GROSS_AMOUNT        = ROUND(APS.GROSS_AMOUNT - L_HANDLE_AMOUNT, 2), /*APS.GROSS_AMOUNT - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            -- V1.1 2026-05-07 echizen_hua: 无单号拆分原计划行时同步维护发票币金额。
                            APS.INV_CURR_GROSS_AMOUNT = ROUND(APS.INV_CURR_GROSS_AMOUNT -
                                                               L_HANDLE_AMOUNT,
                                                               2),
                            APS.AMOUNT_REMAINING    = ROUND(APS.AMOUNT_REMAINING - L_HANDLE_AMOUNT,
                                                            2), /*APS.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.PAYMENT_STATUS_FLAG = 'Y'
                       WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                         AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号拆分更新原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_UPDATE_COUNT := L_BATCH_UPDATE_COUNT + SQL%ROWCOUNT;
                  END IF;
                  --插入新的记录
                  SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                    INTO L_PAYMENT_NUM
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                  LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET',
                                       P_INVOICE_ID  => DATA.INVOICE_ID,
                                       P_PAYMENT_NUM => L_PAYMENT_NUM,
                                       P_AMOUNT      => L_HANDLE_AMOUNT,
                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET',
                                                 P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID  => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                 P_AMOUNT      => L_HANDLE_AMOUNT);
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
                       UPD_DATA.SOURCE_ID,
                       UPD_DATA.REQUEST_NO,
                       UPD_DATA.INTERFACE_ID);
                  LOG_PAY_SCHEDULE('无单号拆分插入付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                   '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                   '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_INSERT_COUNT := L_BATCH_INSERT_COUNT + SQL%ROWCOUNT;
                  -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                  -- 闭合无单号拆分目标付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_NO_INVOICE_TARGET',
                                                 P_CONTEXT        => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID     => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                 P_AMOUNT         => L_HANDLE_AMOUNT,
                                                 P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                  L_REMAIN_AMOUNT := L_REMAIN_AMOUNT - L_HANDLE_AMOUNT;
               -- 3. 当前候选付款计划足够覆盖剩余待处理金额时，拆出处理金额并保留剩余金额为暂挂计划。
               ELSE
                  IF DATA.GROSS_AMOUNT = DATA.AMOUNT_REMAINING THEN
                     --未支付的,将原有的付款计划删除,插入新的付款计划行;有部分支付的将已支付的更新后,再插入新的付款计划行
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_REMAIN',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => DATA.AMOUNT_REMAINING,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_REMAIN',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => DATA.AMOUNT_REMAINING);
                      -- 删除可被当前处理替换的旧付款计划数据，避免新旧计划重复生效。
                      DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号余额拆分删除原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_DELETE_COUNT := L_BATCH_DELETE_COUNT + SQL%ROWCOUNT;
                  ELSE
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_REMAIN',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => DATA.AMOUNT_REMAINING,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_REMAIN',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => DATA.AMOUNT_REMAINING);
                      UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                        SET APS.GROSS_AMOUNT        = ROUND(APS.GROSS_AMOUNT - DATA.AMOUNT_REMAINING,
                                                            2), /*APS.GROSS_AMOUNT - DATA.AMOUNT_REMAINING,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            -- V1.1 2026-05-07 echizen_hua: 原计划行按已处理余额冲减时同步维护发票币金额。
                            APS.INV_CURR_GROSS_AMOUNT = ROUND(APS.INV_CURR_GROSS_AMOUNT -
                                                               DATA.AMOUNT_REMAINING,
                                                               2),
                            APS.AMOUNT_REMAINING    = ROUND(APS.AMOUNT_REMAINING -
                                                            DATA.AMOUNT_REMAINING,
                                                            2), /*APS.AMOUNT_REMAINING - DATA.AMOUNT_REMAINING,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.PAYMENT_STATUS_FLAG = 'Y'
                       WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                         AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号余额拆分更新原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_UPDATE_COUNT := L_BATCH_UPDATE_COUNT + SQL%ROWCOUNT;
                  END IF;
                  --插入新的记录
                  SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                    INTO L_PAYMENT_NUM
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                  LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_HANDLE',
                                       P_INVOICE_ID  => DATA.INVOICE_ID,
                                       P_PAYMENT_NUM => L_PAYMENT_NUM,
                                       P_AMOUNT      => L_HANDLE_AMOUNT,
                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_HANDLE',
                                                 P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID  => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                 P_AMOUNT      => L_HANDLE_AMOUNT);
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
                       UPD_DATA.SOURCE_ID,
                       UPD_DATA.REQUEST_NO,
                       UPD_DATA.INTERFACE_ID);
                  LOG_PAY_SCHEDULE('无单号余额拆分插入处理金额付款计划完成，INVOICE_ID=' ||
                                   DATA.INVOICE_ID ||
                                   '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                   '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_INSERT_COUNT := L_BATCH_INSERT_COUNT + SQL%ROWCOUNT;
                  -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                  -- 闭合无单号余额处理付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_NO_INVOICE_TARGET_HANDLE',
                                                 P_CONTEXT        => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID     => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                 P_AMOUNT         => L_HANDLE_AMOUNT,
                                                 P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                  --将余额进行插入
                  LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_REMAIN',
                                       P_INVOICE_ID  => DATA.INVOICE_ID,
                                       P_PAYMENT_NUM => L_PAYMENT_NUM + 1,
                                       P_AMOUNT      => ROUND(DATA.AMOUNT_REMAINING -
                                                             L_HANDLE_AMOUNT,
                                                             2),
                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_REMAIN',
                                                 P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID  => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM => L_PAYMENT_NUM + 1,
                                                 P_AMOUNT      => ROUND(DATA.AMOUNT_REMAINING -
                                                                       L_HANDLE_AMOUNT,
                                                                       2));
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
                       UPD_DATA.SOURCE_ID,
                       UPD_DATA.REQUEST_NO,
                       UPD_DATA.INTERFACE_ID);
                  LOG_PAY_SCHEDULE('无单号余额拆分插入剩余金额付款计划完成，INVOICE_ID=' ||
                                   DATA.INVOICE_ID ||
                                   '，PAYMENT_NUM=' || (L_PAYMENT_NUM + 1) ||
                                   '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_INSERT_COUNT := L_BATCH_INSERT_COUNT + SQL%ROWCOUNT;
                  -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                  -- 闭合无单号余额剩余付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_NO_INVOICE_TARGET_REMAIN',
                                                 P_CONTEXT        => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID     => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM    => L_PAYMENT_NUM + 1,
                                                 P_AMOUNT         => ROUND(DATA.AMOUNT_REMAINING -
                                                                           L_HANDLE_AMOUNT,
                                                                           2),
                                                 P_SNAPSHOT_STAGE => 'AFTER_INSERT');

                  L_REMAIN_AMOUNT := L_REMAIN_AMOUNT - L_HANDLE_AMOUNT;
               END IF;
            --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 START
            -- 4. 历史融信通特殊单号需要同步收款银行字段到发票头，保持原接口兼容。
            IF UPD_DATA.REQUEST_NO LIKE 'X%' THEN
              UPDATE AP_INVOICES_ALL T
                 SET t.attribute1 = UPD_DATA.attribute11,
                     T.ATTRIBUTE2 = UPD_DATA.GATHER_BANK,
                     T.ATTRIBUTE3 = UPD_DATA.GATHER_BRANK_NAME,
                     T.ATTRIBUTE4 = UPD_DATA.GATHER_ACCOUNT
               WHERE T.INVOICE_ID = DATA.INVOICE_ID;
             END IF;
            --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 END

            VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    => DATA.INVOICE_ID,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            END LOOP;
            -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
            UPDATE CUX_PAYMENT_SCHEDULES CPS
               SET CPS.INT_STATUS       = G_PAY_STATUS_SUCCESS,
                   CPS.INT_MES          = NULL,
                   CPS.LAST_UPDATE_DATE = SYSDATE
             WHERE 1 = 1
               AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID
               AND CPS.SOURCE_CODE = G_DOC_SOURCE
               AND (P_LOCK_REQUEST_ID IS NULL OR
                   (CPS.OBJECT_VERSION_NUMBER = 2 AND
                   CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
            -- 提交当前处理结果，固化状态回写、快照或锁释放。
            COMMIT;
            -- 1.9 每条无单号付款计划接口行结束时输出同款分隔日志，保留返回状态便于快速定位失败记录。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                             '条无单号付款计划' ||
                             TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                             '处理结束====================');
            LOG_PAY_SCHEDULE('处理结果：STATUS=S');
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK;
               X_RETURN_STATUS := 'E';
               X_RETURN_MSG    := SUBSTRB('UPDATE_PAY_SCHEDULE2接口行失败，INTERFACE_ID=' ||
                                          UPD_DATA.INTERFACE_ID || '，错误：' || L_MSG,
                                          1,
                                          2000);
               UPDATE CUX_PAYMENT_SCHEDULES CPS
                  SET CPS.INT_STATUS = G_PAY_STATUS_FAILED,
                      CPS.INT_MES          = SUBSTRB(L_MSG, 1, 500),
                      CPS.LAST_UPDATE_DATE = SYSDATE
                 WHERE 1 = 1
                   AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID
                   AND CPS.SOURCE_CODE = G_DOC_SOURCE
                   AND (P_LOCK_REQUEST_ID IS NULL OR
                      (CPS.OBJECT_VERSION_NUMBER = 2 AND
                      CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
               COMMIT;
               -- 1.10 无单号付款计划异常分支同样输出结束分隔日志，避免并发日志块不闭合。
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                                '条无单号付款计划' ||
                                TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
            WHEN OTHERS THEN
               ROLLBACK;
               L_MSG           := SUBSTRB('无单号付款计划处理异常，INTERFACE_ID=' ||
                                         UPD_DATA.INTERFACE_ID ||
                                         '，SQLCODE=' || SQLCODE ||
                                         '，SQLERRM=' || SUBSTR(SQLERRM, 1, 300),
                                         1,
                                         500);
               X_ERR_COUNT     := X_ERR_COUNT + 1;
               X_RETURN_STATUS := 'E';
               X_RETURN_MSG    := SUBSTRB(L_MSG || '，Backtrace=' ||
                                          DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                          1,
                                          2000);
               UPDATE CUX_PAYMENT_SCHEDULES CPS
                  SET CPS.INT_STATUS       = G_PAY_STATUS_FAILED,
                      CPS.INT_MES          = L_MSG,
                      CPS.LAST_UPDATE_DATE = SYSDATE
                WHERE 1 = 1
                  AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID
                  AND CPS.SOURCE_CODE = G_DOC_SOURCE
                  AND (P_LOCK_REQUEST_ID IS NULL OR
                      (CPS.OBJECT_VERSION_NUMBER = 2 AND
                      CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
               COMMIT;
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                                '条无单号付款计划' ||
                                TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
         END;
      END LOOP;
      -- 执行当前业务步骤，后续根据返回结果继续处理。
      LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2批次完成，接口行数=' || L_BATCH_INTERFACE_COUNT ||
                       '，候选发票行数=' || L_BATCH_INVOICE_COUNT ||
                       '，插入行数=' || L_BATCH_INSERT_COUNT ||
                       '，更新行数=' || L_BATCH_UPDATE_COUNT ||
                       '，删除行数=' || L_BATCH_DELETE_COUNT ||
                       '，错误数=' || X_ERR_COUNT);
   END UPDATE_PAY_SCHEDULE2;

   /*===============================================================
   *    Program Name:   PROCESS_PAYMENT_SCHEDULE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-07
   *    Purpose     :   参考 CUX_AP_PAYMENT_SCHEDULE_PKG.MAIN，按公司编码、发票号、用户处理付款计划创建与更新。
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_INVOICE_NUM                  AP 发票号码，可为空
                        P_USER                         EMS/HEC 用户标识，可为空
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-07   echizen_hua     从原 CUX_AP_PAYMENT_SCHEDULE_PKG.MAIN 迁移独立付款计划入口
     ===============================================================*/
   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF       OUT NOCOPY VARCHAR2,
                                       RETCODE      OUT NOCOPY VARCHAR2,
                                       P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                       P_USER        IN VARCHAR2 DEFAULT NULL,
                                       P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N',
                                       P_MAX_ROWS    IN NUMBER DEFAULT NULL) IS
      V_RETURN_STATUS VARCHAR2(100);
      V_RETURN_MSG    VARCHAR2(4000);
      V_ERR_COUNT     NUMBER;
      L_RUNNING_CNT   NUMBER;
      L_ERROR_CNT     NUMBER := 0;
      L_ORG_ID        NUMBER;
      L_INIT_STATUS   VARCHAR2(1);
      L_INIT_MSG      VARCHAR2(4000);
      L_LOCK_STATUS   VARCHAR2(1);
      L_LOCK_MSG      VARCHAR2(4000);
      L_LOCK_COUNT    NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
      L_SUCCESS_CNT   NUMBER := 0;
      L_FINAL_ERROR_CNT NUMBER := 0;
      L_PENDING_CNT   NUMBER := 0;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE   NUMBER;
   -- PROCESS_PAYMENT_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL OR UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '付款计划处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

       CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 付款计划，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
                '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                '，P_USER=' || P_USER ||
                '，P_ALLOW_FULL_RUN=' || P_ALLOW_FULL_RUN ||
                '，P_MAX_ROWS=' || NVL(TO_CHAR(P_MAX_ROWS), 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);

       /**
        * @Description
           v1.1 2026-05-09 00:00:00 付款计划主入口增加全量执行显式开关；
                                   默认拒绝三参数全空的直接调用，避免绕过并发入口保护后误全量处理。
           v1.2 2026-05-09 12:45:00 增加 P_MAX_ROWS 可选批量上限；默认不限制，
                                   用于上线初期按批处理付款计划，降低单次请求影响面。
        * @Author echizen_hua
        * @Date 2026-05-09 12:45:00
        **/
       IF L_COMPANY_CODE IS NULL AND P_INVOICE_NUM IS NULL AND P_USER IS NULL AND
          NVL(P_ALLOW_FULL_RUN, 'N') <> 'Y' THEN
          RETCODE := '2';
          ERRBUF  := '付款计划处理参数为空，默认禁止全量执行；如确需全量处理，请显式传入 P_ALLOW_FULL_RUN=Y。';
          CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
          CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
          RETURN;
       END IF;

      RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行，避免多个请求同时拆分同一批付款计划。
      SELECT COUNT(1)
        INTO L_RUNNING_CNT
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R')
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
         AND NVL(CASE
                   WHEN FCR.ARGUMENT1 IS NULL OR
                        TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), '')) IS NULL OR
                        UPPER(TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))) = 'ALL' THEN
                    NULL
                   ELSE
                    TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))
                 END,
                 '#NULL#') = NVL(TO_CHAR(L_COMPANY_CODE), '#NULL#')
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_INVOICE_NUM), '#NULL#')
         AND NVL(FCR.ARGUMENT3, '#NULL#') = NVL(TO_CHAR(P_USER), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个付款计划处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 新入口按公司编码 SHORT_CODE 过滤；为空时保持原 MAIN 的全 OU 处理能力。
      IF L_COMPANY_CODE IS NOT NULL THEN
         SELECT HOU.ORGANIZATION_ID
           INTO L_ORG_ID
           FROM HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = L_COMPANY_CODE;

         INIT_AP_RESP_CONTEXT(P_ORG_ID        => L_ORG_ID,
                              X_RETURN_STATUS => L_INIT_STATUS,
                              X_MSG_DATA      => L_INIT_MSG);

         IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            RETCODE := '2';
            ERRBUF  := '付款计划职责初始化失败，COMPANY_CODE=' || L_COMPANY_CODE ||
                       '，ORG_ID=' || L_ORG_ID || '，错误：' || L_INIT_MSG;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;
      ELSE
         L_ORG_ID := NULL;
      END IF;

      -- 3. 锁定本次请求范围内的付款计划中间表数据。
      --    后续三个处理阶段只读取当前 REQUEST_ID 锁定的记录，避免范围请求与单张请求重复拆分。
      FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                               X_MSG_DATA      => L_LOCK_MSG,
                               X_LOCK_COUNT    => L_LOCK_COUNT,
                               P_COMPANY_CODE  => L_COMPANY_CODE,
                               P_INVOICE_NUM   => P_INVOICE_NUM,
                               P_USER          => P_USER,
                               P_MAX_ROWS      => P_MAX_ROWS);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => 'HEC 付款计划锁定失败，释放本请求锁定');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN;
      END IF;

      IF NVL(L_LOCK_COUNT, 0) = 0 THEN
         RETCODE := '0';
         ERRBUF  := 'HEC 付款计划没有可处理数据，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
                    '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                    '，P_USER=' || P_USER;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 4. 创建付款计划：迁移原 CREATE_SCHEDULE，处理 UPDATE_FLAG='N' 的未处理/失败数据。
      LOG_PAY_SCHEDULE('--------------插入付款计划开始-------------');
      BEGIN
         CREATE_PAY_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                             X_RETURN_MSG    => V_RETURN_MSG,
                             X_ERR_COUNT     => V_ERR_COUNT,
                             P_ORG_ID        => L_ORG_ID,
                             P_INVOICE_NUM   => P_INVOICE_NUM,
                             P_USER          => P_USER,
                             P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         IF NVL(V_ERR_COUNT, 0) > 0 THEN
            L_ERROR_CNT := L_ERROR_CNT + V_ERR_COUNT;
         ELSIF V_RETURN_STATUS = 'E' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := V_RETURN_MSG;
            LOG_PAY_SCHEDULE(V_RETURN_MSG);
         END IF;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE.CREATE_PAY_SCHEDULE',
                                                P_BIZ_KEY    => 'INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'ALL'),
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '创建付款计划异常');
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
      END;
      LOG_PAY_SCHEDULE('--------------插入付款计划结束-------------');

      -- 5. 更新付款计划：迁移原 UPDATE_SCHEDULE，处理有发票号的 UPDATE_FLAG='Y' 数据。
      LOG_PAY_SCHEDULE('--------------更新付款计划开始-------------');
      BEGIN
         UPDATE_PAY_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                             X_RETURN_MSG    => V_RETURN_MSG,
                             X_ERR_COUNT     => V_ERR_COUNT,
                             P_ORG_ID        => L_ORG_ID,
                             P_INVOICE_NUM   => P_INVOICE_NUM,
                             P_USER          => P_USER,
                             P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         IF NVL(V_ERR_COUNT, 0) > 0 THEN
            L_ERROR_CNT := L_ERROR_CNT + V_ERR_COUNT;
         ELSIF V_RETURN_STATUS = 'E' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := V_RETURN_MSG;
            LOG_PAY_SCHEDULE(V_RETURN_MSG);
         END IF;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE.UPDATE_PAY_SCHEDULE',
                                                P_BIZ_KEY    => 'INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'ALL'),
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '更新付款计划异常');
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
      END;
      LOG_PAY_SCHEDULE('--------------更新付款计划结束-------------');

      -- 6. 无单据号更新付款计划：迁移原 UPDATE_SCHEDULE2，按供应商可支付余额拆分付款计划。
      LOG_PAY_SCHEDULE('--------------更新付款计划开始(无单据号)-------------');
      BEGIN
         UPDATE_PAY_SCHEDULE2(X_RETURN_STATUS => V_RETURN_STATUS,
                              X_RETURN_MSG    => V_RETURN_MSG,
                              X_ERR_COUNT     => V_ERR_COUNT,
                              P_ORG_ID        => L_ORG_ID,
                              P_USER          => P_USER,
                              P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         IF NVL(V_ERR_COUNT, 0) > 0 THEN
            L_ERROR_CNT := L_ERROR_CNT + V_ERR_COUNT;
         ELSIF V_RETURN_STATUS = 'E' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := V_RETURN_MSG;
            LOG_PAY_SCHEDULE(V_RETURN_MSG);
         END IF;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE.UPDATE_PAY_SCHEDULE2',
                                                P_BIZ_KEY    => 'COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), 'ALL') ||
                                                                ',USER=' || NVL(P_USER, 'ALL'),
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '无单据号更新付款计划异常');
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
      END;
      LOG_PAY_SCHEDULE('--------------更新付款计划结束(无单据号)-------------');

      -- 7.1 三段逻辑结束后仍未生成最终状态的锁定行，统一转 ERROR，避免并发请求显示成功但明细停留在处理中。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.INT_STATUS       = G_PAY_STATUS_FAILED,
             CPS.INT_MES          = SUBSTRB('付款计划处理结束时仍未生成结果，可能原因：发票/OU/供应商等条件未命中处理游标，请检查接口数据',
                                            1,
                                            500),
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.REQUEST_ID = L_LOCK_REQUEST_ID
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS,
                                    G_PAY_STATUS_FAILED,
                                    G_PAY_STATUS_LEGACY_SUCCESS,
                                    G_PAY_STATUS_LEGACY_FAILED);

      L_PENDING_CNT := SQL%ROWCOUNT;
      IF L_PENDING_CNT > 0 THEN
         LOG_PAY_SCHEDULE('付款计划处理完成后存在未生成结果的锁定行，已回写失败，数量=' ||
                          TO_CHAR(L_PENDING_CNT) ||
                          '，LOCK_REQUEST_ID=' || TO_CHAR(L_LOCK_REQUEST_ID));
         COMMIT;
      END IF;

      -- 7.2 按本请求锁定行的最终状态统计结果，避免按发票分组处理时错误数与接口行数不一致。
      SELECT NVL(SUM(CASE
                        WHEN CPS.INT_STATUS IN (G_PAY_STATUS_SUCCESS,
                                                G_PAY_STATUS_LEGACY_SUCCESS) THEN
                         1
                        ELSE
                         0
                     END),
                 0),
             NVL(SUM(CASE
                        WHEN CPS.INT_STATUS IN (G_PAY_STATUS_FAILED,
                                                G_PAY_STATUS_LEGACY_FAILED) THEN
                         1
                        ELSE
                         0
                     END),
                 0)
        INTO L_SUCCESS_CNT,
             L_FINAL_ERROR_CNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.REQUEST_ID = L_LOCK_REQUEST_ID
         AND CPS.SOURCE_CODE = G_DOC_SOURCE;

      -- 7.3 汇总三段处理结果。按并发请求规范区分全部成功、部分失败和全部失败，明细错误已回写 CUX_PAYMENT_SCHEDULES。
      IF L_FINAL_ERROR_CNT > 0 AND L_SUCCESS_CNT > 0 THEN
         RETCODE := '1';
         ERRBUF  := 'HEC 付款计划处理完成，部分记录失败，成功=' ||
                    TO_CHAR(L_SUCCESS_CNT) ||
                    '，失败=' || TO_CHAR(L_FINAL_ERROR_CNT);
      ELSIF L_FINAL_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 付款计划处理完成，全部记录失败，成功=0，失败=' ||
                    TO_CHAR(L_FINAL_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 付款计划处理完成，成功=' || TO_CHAR(L_SUCCESS_CNT) || '，失败=0';
      END IF;

      RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                P_RELEASE_MSG  => 'HEC 付款计划流程结束，释放本请求锁定');
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE',
                                         P_BIZ_KEY    => 'INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'ALL'),
                                         P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                         P_EXTRA_MSG  => 'HEC 付款计划处理异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         -- 8. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         BEGIN
            RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                      P_RELEASE_MSG  => ERRBUF);
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常退出时释放 HEC 付款计划锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PAYMENT_SCHEDULE;

   /*===============================================================
   * @Description EBS 并发程序专用入口，规范化 SRS CHR(0) 空参数后调用付款计划处理主入口。
   * @param ERRBUF 并发程序错误信息
   * @param RETCODE 并发程序返回状态
   * @param P_COMPANY_CODE 公司编码，可为空，传 ALL 等同为空
   * @param P_INVOICE_NUM AP 发票号码
   * @param P_USER HEC 用户标识
   * @return 无
   * @Author echizen_hua
   * @Date 2026-05-08
   ===============================================================*/
   PROCEDURE PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF       OUT NOCOPY VARCHAR2,
                                         RETCODE      OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                         P_USER        IN VARCHAR2 DEFAULT NULL) IS
      L_COMPANY_CODE_PARAM VARCHAR2(240) := P_COMPANY_CODE;
      L_INVOICE_NUM_PARAM  VARCHAR2(240) := P_INVOICE_NUM;
      L_USER_PARAM         VARCHAR2(240) := P_USER;
      L_COMPANY_CODE       NUMBER;
      L_INVOICE_NUM        VARCHAR2(100);
      L_USER               VARCHAR2(100);
      L_ARGUMENT_TEXT      VARCHAR2(2000);

      FUNCTION GET_REQUEST_ARGUMENT(P_PARAM_NAME IN VARCHAR2) RETURN VARCHAR2 IS
         L_ARGUMENT_POSITION NUMBER;
         L_VALUE             VARCHAR2(240);
      -- GET_REQUEST_ARGUMENT 根据 SRS 参数名称读取并发请求实参，解决 CHR(0) 空参数传递问题。
      BEGIN
         SELECT ARGUMENT_POSITION
           INTO L_ARGUMENT_POSITION
           FROM (SELECT FDFCU.END_USER_COLUMN_NAME,
                        ROW_NUMBER() OVER(ORDER BY FDFCU.COLUMN_SEQ_NUM,
                                                  FDFCU.APPLICATION_COLUMN_NAME) ARGUMENT_POSITION
                   FROM FND_CONCURRENT_PROGRAMS FCP,
                        FND_DESCR_FLEX_COL_USAGE_VL FDFCU
                  WHERE FDFCU.DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.' || FCP.CONCURRENT_PROGRAM_NAME
                    AND FCP.CONCURRENT_PROGRAM_NAME = 'CUX_PROCESS_DOC_HEC_PAY'
                    AND FDFCU.ENABLED_FLAG = 'Y')
          WHERE END_USER_COLUMN_NAME = P_PARAM_NAME;

         -- 动态读取 FND_CONCURRENT_REQUESTS.ARGUMENTn，n 来自 SRS 参数定义顺序。
         EXECUTE IMMEDIATE 'SELECT ARGUMENT' || L_ARGUMENT_POSITION ||
                           ' FROM FND_CONCURRENT_REQUESTS WHERE REQUEST_ID = :1'
            INTO L_VALUE
            USING FND_GLOBAL.CONC_REQUEST_ID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '读取付款计划并发参数，REQUEST_ID=' ||
                 FND_GLOBAL.CONC_REQUEST_ID || '，PARAM=' || P_PARAM_NAME ||
                 '，ARGUMENT_COLUMN=ARGUMENT' || L_ARGUMENT_POSITION ||
                 '，VALUE=' || NVL(L_VALUE, 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN L_VALUE;
      EXCEPTION
         WHEN OTHERS THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '读取付款计划并发参数失败，REQUEST_ID=' ||
                    FND_GLOBAL.CONC_REQUEST_ID || '，PARAM=' || P_PARAM_NAME ||
                    '，错误：' || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
            -- 返回当前计算或处理结果，供上层流程继续判断。
            RETURN NULL;
      END GET_REQUEST_ARGUMENT;
   BEGIN
      IF NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) > 0 THEN
         BEGIN
            SELECT FCR.ARGUMENT_TEXT
              INTO L_ARGUMENT_TEXT
              FROM FND_CONCURRENT_REQUESTS FCR
             WHERE FCR.REQUEST_ID = FND_GLOBAL.CONC_REQUEST_ID;

            L_COMPANY_CODE_PARAM := GET_REQUEST_ARGUMENT('P_COMPANY_CODE');
            L_INVOICE_NUM_PARAM  := GET_REQUEST_ARGUMENT('P_INVOICE_NUM');
            L_USER_PARAM         := GET_REQUEST_ARGUMENT('P_USER');
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回读付款计划并发请求参数失败，REQUEST_ID=' ||
                       FND_GLOBAL.CONC_REQUEST_ID || '，错误：' || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END IF;

      BEGIN
         L_COMPANY_CODE := CASE
                              -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
                              WHEN L_COMPANY_CODE_PARAM IS NULL OR
                                   TRIM(REPLACE(L_COMPANY_CODE_PARAM, CHR(0), '')) IS NULL OR
                                   UPPER(TRIM(REPLACE(L_COMPANY_CODE_PARAM, CHR(0), ''))) = 'ALL' THEN
                               NULL
                              ELSE
                               TO_NUMBER(TRIM(REPLACE(L_COMPANY_CODE_PARAM, CHR(0), '')))
                           END;
      EXCEPTION
         WHEN VALUE_ERROR THEN
            RETCODE := '2';
            ERRBUF  := '付款计划并发入口公司编码必须是数字或 ALL，当前值=' || L_COMPANY_CODE_PARAM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
      END;
      L_INVOICE_NUM  := CASE
                           -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                           WHEN L_INVOICE_NUM_PARAM IS NULL OR TRIM(REPLACE(L_INVOICE_NUM_PARAM, CHR(0), '')) IS NULL THEN
                            NULL
                           ELSE
                            TRIM(REPLACE(L_INVOICE_NUM_PARAM, CHR(0), ''))
                        END;
      L_USER         := CASE
                           -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                           WHEN L_USER_PARAM IS NULL OR TRIM(REPLACE(L_USER_PARAM, CHR(0), '')) IS NULL THEN
                            NULL
                           ELSE
                            TRIM(REPLACE(L_USER_PARAM, CHR(0), ''))
                        END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款计划并发入口参数规范化完成，REQUEST_ID=' || FND_GLOBAL.CONC_REQUEST_ID ||
              '，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), 'NULL') ||
              '，P_INVOICE_NUM=' || NVL(L_INVOICE_NUM, 'NULL') ||
              '，P_USER=' || NVL(L_USER, 'NULL') ||
              '，ARGUMENT_TEXT=' || NVL(L_ARGUMENT_TEXT, 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);

      IF NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) > 0 AND
         L_COMPANY_CODE IS NULL AND
         L_INVOICE_NUM IS NULL AND
         L_USER IS NULL THEN
         RETCODE := '2';
         ERRBUF  := '付款计划并发请求参数为空，已阻止全量执行。';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      PROCESS_PAYMENT_SCHEDULE(ERRBUF         => ERRBUF,
                               RETCODE        => RETCODE,
                               P_COMPANY_CODE => TO_CHAR(L_COMPANY_CODE),
                               P_INVOICE_NUM  => L_INVOICE_NUM,
                               P_USER         => L_USER);
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 付款计划并发入口异常：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PAYMENT_SCHEDULE_CP;

   /*===============================================================
     Program Name:   INIT_LOG_REC
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   初始化接口日志
     Parameters  :
                   in   P_API_NAME          -- 接口名称
                   in   P_REQ_MSG           -- 请求报文
                   in   P_SOURCE_CODE       -- 来源编码
                   out  P_LOG_REC           -- 日志记录
     Return      :   无
     Description :
                   参考 CUX_DOC_HEC_PCK.INIT_LOG_REC 实现，
                   统一初始化日志记录并插入 CUX_ERP_2_HEC_LOG 表。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
   ===============================================================*/
   PROCEDURE INIT_LOG_REC(P_API_NAME    IN VARCHAR2,
                          P_REQ_MSG     IN CLOB,
                          P_SOURCE_CODE IN VARCHAR2,
                          P_LOG_REC     OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE) IS
   BEGIN
      -- 1 填充接口日志字段
      P_LOG_REC.PACKAGE_NAME  := G_PKG_NAME;
      -- 2 填充接口日志字段
      P_LOG_REC.FUNCTION_NAME := P_API_NAME;
      -- 3 填充接口日志字段
      P_LOG_REC.REQ_MSG       := P_REQ_MSG;
      -- 4 填充接口日志字段
      P_LOG_REC.STATUS        := 'R';
      -- 5 填充接口日志字段
      P_LOG_REC.SOURCE_CODE   := P_SOURCE_CODE;
      -- 6 填充接口日志字段
      P_LOG_REC.REQUEST_ID    := G_REQUEST_ID;
      -- 7 写入接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'INSERT');
   END INIT_LOG_REC;

   /*===============================================================
     Program Name:   HANDLE_SUCCESS
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   成功结果统一收口
     Parameters  :
                   in out P_LOG_REC         -- 日志记录
                   in     P_RETURN_DATA     -- 返回数据
     Return      :   无
     Description :
                   统一回写成功日志，更新 CUX_ERP_2_HEC_LOG 表状态为成功。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
   ===============================================================*/
   PROCEDURE HANDLE_SUCCESS(P_LOG_REC     IN OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE,
                            P_RETURN_DATA IN VARCHAR2) IS
   BEGIN
      -- 1 填充接口日志字段
      P_LOG_REC.RET_MSG := P_RETURN_DATA;
      -- 2 填充接口日志字段
      P_LOG_REC.STATUS  := FND_API.G_RET_STS_SUCCESS;
      -- 3 填充接口日志字段
      P_LOG_REC.ERR_MSG := NULL;
      -- 4 更新接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');
   END HANDLE_SUCCESS;

   /*===============================================================
     Program Name:   HANDLE_EXCEPTION
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   异常结果统一收口
     Parameters  :
                   in out P_LOG_REC         -- 日志记录
                   in     P_RETURN_STATUS   -- 返回状态
                   in     P_RETURN_MESG     -- 返回消息
     Return      :   无
     Description :
                   统一处理异常日志，更新 CUX_ERP_2_HEC_LOG 表状态和错误信息。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
   ===============================================================*/
   PROCEDURE HANDLE_EXCEPTION(P_LOG_REC       IN OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE,
                              P_RETURN_STATUS IN VARCHAR2,
                              P_RETURN_MESG   IN VARCHAR2) IS
   BEGIN
      -- 1 填充接口日志字段
      P_LOG_REC.RET_MSG := '{"RETURN_STATUS":"' || REPLACE(REPLACE(P_RETURN_STATUS, CHR(10), ''), CHR(13), '') ||
                           '","RETURN_DATA":"' || REPLACE(REPLACE(P_RETURN_MESG, CHR(10), ''), CHR(13), '') || '"}';
      -- 2 填充接口日志字段
      P_LOG_REC.STATUS := P_RETURN_STATUS;
      -- 3 填充接口日志字段
      P_LOG_REC.ERR_MSG := SUBSTR(P_RETURN_MESG, 1, 2000);
      -- 4 更新接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');
   END HANDLE_EXCEPTION;

   /*===============================================================
   *    Program Name:   SYNC_PAYMENT_CONFIRM
   *    Author      :   vinsion
   *    Date        :   2026-05-21
   *    Purpose     :   查询ERP已实际付款但HEC未确认的数据，封装JSON后调用中台付款确认接口
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-21   vinsion     Creation
   *     V1.1     2026-05-22   vinsion     日志记录改为调用 CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG 存表
     ===============================================================*/
   PROCEDURE SYNC_PAYMENT_CONFIRM(ERRBUF           OUT NOCOPY VARCHAR2,
                                  RETCODE          OUT NOCOPY VARCHAR2,
                                  P_BUSINESS_CODE  IN VARCHAR2 DEFAULT NULL) IS
      -- vinsion@2026-05-21 新增：付款确认回传HEC主方法
      L_API_NAME CONSTANT VARCHAR2(30) := 'SYNC_PAYMENT_CONFIRM';
      L_HTTP_URL          VARCHAR2(500);
      L_HTTP_BASE_URL     VARCHAR2(500);
      L_HTTP_CLIENT_ID    VARCHAR2(240);

      -- 1. 定义游标：查询ERP已实际付款但CUX_PAYMENT_SCHEDULES未成功回传的数据
      -- vinsion@2026-05-22 限制每次只取前5行，控制单次推送量便于调试
      CURSOR CUR_PAYMENT_CONFIRM IS
         SELECT BUSINESS_CODE,
                EMPLOYEE_ID,
                DOCUMENT_COMPANY_CODE,
                ORDER_TYPE,
                PAYMENT_TIME,
                DOC_TYPE
           FROM (SELECT NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) BUSINESS_CODE,
                        PF.ATTRIBUTE2 EMPLOYEE_ID,
                        HOU.SHORT_CODE DOCUMENT_COMPANY_CODE,
                        CASE
                           WHEN NVL(AI.ATTRIBUTE12, '0') = '1' THEN
                            '1'
                           ELSE
                            '0'
                        END ORDER_TYPE,
                        TO_CHAR(TRUNC(MAX(AC.CHECK_DATE)), 'YYYY-MM-DD') PAYMENT_TIME,
                        CASE
                           WHEN AI.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND
                                NVL(TRIM(AI.ATTRIBUTE12), '#') = '0' THEN
                            'PREPAYMENT'
                           ELSE
                            'NOPREPAYMENT'
                        END DOC_TYPE
                   FROM AP_INVOICES_ALL          AI,
                        AP_PAYMENT_SCHEDULES_ALL APS,
                        AP_INVOICE_PAYMENTS_ALL  AIP,
                        AP_CHECKS_ALL            AC,
                        HR_OPERATING_UNITS       HOU,
                        FND_USER                 FU,
                        PER_ALL_PEOPLE_F         PF,
                        CUX_PAYMENT_SCHEDULES    CPS
                  WHERE 1 = 1
                    AND AI.INVOICE_ID = APS.INVOICE_ID
                    AND AI.INVOICE_ID = AIP.INVOICE_ID
                    AND APS.PAYMENT_NUM = AIP.PAYMENT_NUM
                    AND AIP.CHECK_ID = AC.CHECK_ID
                    AND NVL(AC.STATUS_LOOKUP_CODE, 'VOIDED') = 'NEGOTIABLE'
                    AND AI.ORG_ID = HOU.ORGANIZATION_ID
                    AND AC.CREATED_BY = FU.USER_ID
                    AND FU.EMPLOYEE_ID = PF.PERSON_ID(+)
                    AND TRUNC(SYSDATE) BETWEEN PF.EFFECTIVE_START_DATE(+) AND
                        PF.EFFECTIVE_END_DATE(+)
                    AND APS.ATTRIBUTE2 = CPS.SOURCE_ID
                    AND CPS.SOURCE_CODE = G_DOC_SOURCE
                    AND EXISTS
                  (SELECT 1
                           FROM CUX_PAYMENT_SCHEDULES CPS2
                          WHERE CPS2.SOURCE_ID = APS.ATTRIBUTE2
                            AND CPS2.SOURCE_CODE = G_DOC_SOURCE
                            AND NVL(CPS2.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS')
                       -- vinsion@2026-06-02 新增：按业务单据号过滤，为空全查询
                    AND (P_BUSINESS_CODE IS NULL OR
                        NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) = P_BUSINESS_CODE)
                  GROUP BY NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM),
                           PF.ATTRIBUTE2,
                           HOU.SHORT_CODE,
                           CASE
                              WHEN NVL(AI.ATTRIBUTE12, '0') = '1' THEN
                               '1'
                              ELSE
                               '0'
                           END,
                           AI.INVOICE_DATE,
                           CASE
                              WHEN AI.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND
                                   NVL(TRIM(AI.ATTRIBUTE12), '#') = '0' THEN
                               'PREPAYMENT'
                              ELSE
                               'NOPREPAYMENT'
                           END
                 HAVING SUM(AIP.AMOUNT) <> SUM(NVL(CPS.CURRENT_PAY_AMOUNT, 0))
                  ORDER BY MAX(AC.CHECK_DATE) DESC)
          WHERE ROWNUM <= 5;

      L_JSON_BODY     CLOB;
      L_RETURN_STATUS VARCHAR2(10);
      L_RETURN_MSG    VARCHAR2(32767);
      L_RECORD_COUNT  NUMBER := 0;
      -- vinsion@2026-05-22 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG CUX_ERP_2_HEC_LOG%ROWTYPE;
      -- vinsion@2026-06-02 新增：解析第三方接口返回 JSON 所需变量
      L_RESP_JSON     JSON;
      L_DATA_LIST     JSON_LIST;
      L_DATA_ITEM     JSON;
      L_BIZ_CODE      VARCHAR2(500);
      L_IS_SUCCESS    VARCHAR2(10);
      L_ERROR_MESSAGE VARCHAR2(4000);
      L_RESULT_STATUS VARCHAR2(30);
      L_UPDATE_COUNT  NUMBER := 0;
   BEGIN
      -- 2. 初始化返回值
      ERRBUF  := NULL;
      RETCODE := '0';

      -- 3. 拼接JSON数组请求体
      L_JSON_BODY := '[';

      FOR REC IN CUR_PAYMENT_CONFIRM LOOP
         L_RECORD_COUNT := L_RECORD_COUNT + 1;

         -- 3.1 多条记录之间添加逗号分隔
         IF L_RECORD_COUNT > 1 THEN
            L_JSON_BODY := L_JSON_BODY || ',';
         END IF;

         -- 3.2 拼接单条JSON对象，字段值中的双引号需转义避免破坏JSON结构
         L_JSON_BODY := L_JSON_BODY || '{' || '"businessCode":"' ||
                        REPLACE(NVL(REC.BUSINESS_CODE, ''), CHR(34), CHR(92) || CHR(34)) || '",' ||
                        '"comment":"",' || '"corporateFlag":true,' ||
                        '"createPaymentJournal":true,' || '"documentCompanyCode":"' ||
                        REPLACE(NVL(REC.DOCUMENT_COMPANY_CODE, ''), CHR(34), CHR(92) || CHR(34)) || '",' ||
                        '"employeeID":"' ||
                        REPLACE(NVL(REC.EMPLOYEE_ID, ''), CHR(34), CHR(92) || CHR(34)) || '",' ||
                        '"orderType":' || NVL(REC.ORDER_TYPE, '0') || ',' ||
                        '"payAccountNumber":"",' || '"payCompanyCode":"",' || '"paymentTime":"' ||
                        NVL(REC.PAYMENT_TIME, '') || ' 23:59:59"' || ',' || '"docType":"' ||
                        REPLACE(NVL(REC.DOC_TYPE, ''), CHR(34), CHR(92) || CHR(34))  || '"}';
      END LOOP;

      L_JSON_BODY := L_JSON_BODY || ']';

      -- 3.3 vinsion@2026-06-02 修改：拼接完请求参数后再新增日志，同时将请求参数写入 REQ_MSG
      -- 原因：原逻辑先新增日志再UPDATE回写REQ_MSG，改为拼接完参数后一次性写入，
      --       减少一次UPDATE操作，且日志新增时即包含完整请求报文
      IF L_RECORD_COUNT = 0 THEN
         INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                      P_REQ_MSG     => NULL,
                      P_SOURCE_CODE => 'PAYMENT_CONFIRM',
                      P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);
      ELSE
         INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                      P_REQ_MSG     => L_JSON_BODY,
                      P_SOURCE_CODE => 'PAYMENT_CONFIRM',
                      P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);
      END IF;

      -- 4. 判断是否有数据需要推送
      IF L_RECORD_COUNT = 0 THEN
         ERRBUF := L_API_NAME || ' 没有需要推送的付款确认数据';
         -- 4.1 无数据时更新日志为成功
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => ERRBUF);
         RETURN;
      END IF;

      -- 5.0 从快码读取付款确认接口地址，避免环境地址和 clientId 写死在包内。
      SELECT MAX(CASE
                    WHEN LOWER(FLV.MEANING) = 'url' THEN
                     TRIM(FLV.DESCRIPTION)
                 END),
             MAX(CASE
                    WHEN LOWER(FLV.MEANING) = 'clientid' THEN
                     TRIM(FLV.DESCRIPTION)
                 END)
        INTO L_HTTP_BASE_URL,
             L_HTTP_CLIENT_ID
        FROM FND_LOOKUP_VALUES_VL FLV
       WHERE FLV.LOOKUP_TYPE = 'CUX_ERP_2_HEC_HTTP'
         AND FLV.ENABLED_FLAG = 'Y'
         AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(FLV.START_DATE_ACTIVE), TRUNC(SYSDATE))
                                AND NVL(TRUNC(FLV.END_DATE_ACTIVE), TRUNC(SYSDATE));

      IF L_HTTP_BASE_URL IS NULL OR L_HTTP_CLIENT_ID IS NULL THEN
         RAISE_APPLICATION_ERROR(-20001,
                                 '付款确认接口快码 CUX_ERP_2_HEC_HTTP 缺少 url 或 clientid 配置');
      END IF;

      L_HTTP_URL := L_HTTP_BASE_URL || 'clientId=' || L_HTTP_CLIENT_ID;
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款确认接口地址已从快码 CUX_ERP_2_HEC_HTTP 获取',
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

      -- 5. 调用HTTP POST接口推送JSON数据
      -- vinsion@2026-05-22 改为调用 SEND_HTTP_POST4，支持 JSON 响应码解析
      -- 5.1 设置 HTTP 传输超时 60 秒，避免网络不通时无限挂起导致日志无法闭环
      UTL_HTTP.SET_TRANSFER_TIMEOUT(60);

      BEGIN
         CUX_ERP_2_HEC_PUB.SEND_HTTP_POST4(P_REQURL        => L_HTTP_URL,
                                           P_JSON_PARAMS   => L_JSON_BODY,
                                           X_RETURN_STATUS => L_RETURN_STATUS,
                                           X_RETURN_MSG    => L_RETURN_MSG);
      EXCEPTION
         WHEN UTL_HTTP.REQUEST_FAILED THEN
            L_RETURN_STATUS := 'E';
            L_RETURN_MSG    := 'HTTP请求失败：' || SQLERRM;
         WHEN UTL_HTTP.TOO_MANY_REQUESTS THEN
            L_RETURN_STATUS := 'E';
            L_RETURN_MSG    := 'HTTP请求过多：' || SQLERRM;
         WHEN OTHERS THEN
            L_RETURN_STATUS := 'E';
            L_RETURN_MSG    := 'HTTP调用异常：' || SQLERRM;
      END;

      -- 6. 根据接口返回状态处理结果
      IF L_RETURN_STATUS = 'S' THEN
         -- 6.1 vinsion@2026-06-02 新增：解析第三方接口返回 JSON，按 businessCode 回写 CUX_PAYMENT_SCHEDULES
         -- 原因：接口返回每条记录的 isSuccess 和 errorMessage，需逐条回写到付款计划表
         -- 使用 PLJSON 库：JSON=PLJSON, JSON_LIST=PLJSON_LIST, JSON_EXT 解析字段
         BEGIN
            L_RESP_JSON := JSON(L_RETURN_MSG);
            L_DATA_LIST := JSON_EXT.GET_JSON_LIST(L_RESP_JSON, 'data');

            FOR I IN 1 .. L_DATA_LIST.COUNT LOOP
               -- vinsion@2026-06-02 修正：PLJSON_LIST.GET 返回 PLJSON_VALUE，需用 JSON() 构造器转为对象
               L_DATA_ITEM    := JSON(L_DATA_LIST.GET(I));
               L_BIZ_CODE     := JSON_EXT.GET_STRING(L_DATA_ITEM, 'businessCode');
               -- vinsion@2026-06-02 修正：isSuccess 为布尔类型，GET_STRING 返回空，改用 .GET().TO_CHAR
               L_IS_SUCCESS   := NVL(L_DATA_ITEM.GET('isSuccess').TO_CHAR, 'false');
               L_ERROR_MESSAGE := JSON_EXT.GET_STRING(L_DATA_ITEM, 'errorMessage');

               -- 6.1.1 isSuccess 枚举映射：true → SUCCESS，false → ERROR
               IF L_IS_SUCCESS = 'true' THEN
                  L_RESULT_STATUS := 'SUCCESS';
               ELSE
                  L_RESULT_STATUS := 'ERROR';
               END IF;

               -- 6.1.2 按 businessCode 关联 CUX_PAYMENT_SCHEDULES 回写处理结果
               UPDATE CUX_PAYMENT_SCHEDULES CPS
                  SET CPS.PAYMENT_RESULT_STATUS  = L_RESULT_STATUS,
                      CPS.PAYMENT_RESULT_MESSAGE = L_ERROR_MESSAGE,
                      CPS.LAST_UPDATE_DATE       = SYSDATE
                WHERE NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) = L_BIZ_CODE
                  AND CPS.SOURCE_CODE = G_DOC_SOURCE
                  AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';

               L_UPDATE_COUNT := L_UPDATE_COUNT + SQL%ROWCOUNT;

               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '付款确认回写，businessCode=' || L_BIZ_CODE ||
                           '，isSuccess=' || L_IS_SUCCESS ||
                           '，errorMessage=' || NVL(L_ERROR_MESSAGE, '<无>') ||
                           '，更新行数=' || SQL%ROWCOUNT,
                  P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            END LOOP;
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '解析付款确认返回JSON异常：' || SQLCODE || '-' || SQLERRM,
                  P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         END;

         ERRBUF  := L_API_NAME || ' 推送成功，推送记录数=' || L_RECORD_COUNT ||
                    '，回写行数=' || L_UPDATE_COUNT ||
                    '，返回消息=' || SUBSTR(L_RETURN_MSG, 1, 500);
         RETCODE := '0';
         -- 6.2 推送成功时更新日志
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => ERRBUF);
      ELSE
         -- vinsion@2026-06-02 修改：推送失败时错误信息写入 ERR_MSG，STATUS 设为 E
         -- 原逻辑把错误信息写到 REQ_MSG 且没有更新 STATUS；改为通过 HANDLE_EXCEPTION
         -- 统一写入 ERR_MSG 和 STATUS=E，REQ_MSG 保留请求报文不变
         ERRBUF  := L_API_NAME || ' 推送失败，记录数=' || L_RECORD_COUNT ||
                    '，HTTP返回状态=' || L_RETURN_STATUS ||
                    '，错误消息=' || NVL(SUBSTR(L_RETURN_MSG, 1, 1000), '<HTTP接口未返回错误详情>');
         RETCODE := '2';
         -- 6.2 推送失败时更新日志
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => FND_API.G_RET_STS_ERROR,
                          P_RETURN_MESG   => ERRBUF);
      END IF;

   -- 7. 异常分支统一记录错误并回写状态，避免失败原因丢失
   EXCEPTION
      WHEN OTHERS THEN
         ERRBUF  := L_API_NAME || ' 异常：' || SQLCODE || '-' || SQLERRM;
         RETCODE := '2';
         -- 7.1 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => FND_API.G_RET_STS_UNEXP_ERROR,
                          P_RETURN_MESG   => ERRBUF);
   END SYNC_PAYMENT_CONFIRM;

   /*===============================================================
   *    Program Name:   FREEZE_PREPAY_UNAPPLY_DATA
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   锁定 CUX_ERP_PREPAY_NUM_UPAPPLY 取消核销接口数据，
   *                    设置 OBJECT_VERSION_NUMBER=2 和 REQUEST_ID 防止并发处理
   *    Parameters :
                 in     P_COMPANY_CODE  公司编码
                 in     P_APPLY_NUM     标准发票号码
                 in     P_ONLY_NEW      仅锁定 NEW 状态，默认 N
                 out    X_RETURN_STATUS 返回状态
                 out    X_MSG_DATA      返回消息
                 out    X_LOCK_COUNT    锁定记录数
   *    Return      :   无
   *    Description :   参考 FREEZE_PREPAY_APPLY_DATA 实现模式，
   *                    使用 AUTONOMOUS_TRANSACTION 保证锁操作独立提交
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                         X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                         X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                         P_COMPANY_CODE  IN NUMBER,
                                         P_APPLY_NUM     IN VARCHAR2,
                                         P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N') IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_PREPAY_UNAPPLY_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- 1. 锁定当前请求参数范围内仍可处理的取消核销记录
      CURSOR CUR_LOCK_UNAPPLY IS
         SELECT CUA.ROWID ROW_ID
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA,
                HR_OPERATING_UNITS HOU
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CUA.ORG_ID
            AND (P_COMPANY_CODE IS NULL OR
                CUA.ORG_ID = P_COMPANY_CODE)
            AND (CUA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
            AND ((NVL(P_ONLY_NEW, 'N') = 'Y' AND
                 CUA.INT_STATUS = G_STATUS_NEW)
              OR (NVL(P_ONLY_NEW, 'N') <> 'Y' AND
                 CUA.INT_STATUS IN (G_STATUS_NEW, G_STATUS_ERROR)))
            AND NVL(CUA.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY CUA.ORG_ID,
                   CUA.APPLY_NUM,
                   CUA.INTERFACE_ID
          FOR UPDATE NOWAIT;
   -- FREEZE_PREPAY_UNAPPLY_DATA 主处理开始
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;
      X_LOCK_COUNT    := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 预付款取消核销数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，P_ONLY_NEW=' || P_ONLY_NEW ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 2. 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围
      OPEN CUR_LOCK_UNAPPLY;
      LOOP
         FETCH CUR_LOCK_UNAPPLY BULK COLLECT
            INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;

         IF L_ROWID_TBL.COUNT = 0 THEN
            L_LOCK_LOOP_BOOL := TRUE;
            EXIT;
         END IF;

         -- 2.1 批量更新锁定标识
         FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
            UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
               SET A.OBJECT_VERSION_NUMBER = 2,
                   A.REQUEST_ID            = L_LOCK_REQUEST_ID,
                   A.INT_MES           = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 1000),
                   A.LAST_UPDATE_DATE  = SYSDATE,
                   A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                   A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
             WHERE A.ROWID = L_ROWID_TBL(I);

          X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
          L_LOCK_LOOP_BOOL := CUR_LOCK_UNAPPLY%NOTFOUND;

          EXIT WHEN L_LOCK_LOOP_BOOL;
       END LOOP;
       -- 2.2 FOR UPDATE 游标关闭后再统一提交，避免循环内提交导致后续 FETCH 触发 ORA-01002
       CLOSE CUR_LOCK_UNAPPLY;
       COMMIT;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 预付款取消核销数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         IF CUR_LOCK_UNAPPLY%ISOPEN THEN
            CLOSE CUR_LOCK_UNAPPLY;
         END IF;
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := CASE
                               WHEN SQLCODE = -54 THEN
                                '锁定 HEC 预付款取消核销数据失败：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM
                               ELSE
                                '锁定 HEC 预付款取消核销数据失败：' || SQLCODE || SQLERRM
                            END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PREPAY_UNAPPLY_DATA;

   /*===============================================================
   *    Program Name:   RELEASE_PREPAY_UNAPPLY_LOCK
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   释放当前请求仍处于 OBJECT_VERSION_NUMBER=2 的取消核销记录。
   *                    已处理成 COMPLETE/ERROR 的业务结果不在释放方法中覆盖
   *    Parameters :
                 in     P_INTERFACE_ID  接口ID，为空时释放当前请求全部锁定
                 in     P_RELEASE_MSG   释放原因说明
   *    Return      :   无
   *    Description :   参考 RELEASE_PREPAY_APPLY_LOCK 实现
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                          P_RELEASE_MSG  IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PREPAY_UNAPPLY_LOCK 主处理开始
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款取消核销锁定，INTERFACE_ID=' ||
              NVL(TO_CHAR(P_INTERFACE_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_PREPAY_UNAPPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR 的业务结果不被解锁信息覆盖
      UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
         SET A.OBJECT_VERSION_NUMBER = 1,
             A.INT_MES               = CASE
                                          WHEN A.INT_STATUS IN
                                               (G_STATUS_COMPLETE, G_STATUS_ERROR) THEN
                                           A.INT_MES
                                          ELSE
                                           SUBSTRB(P_RELEASE_MSG, 1, 1000)
                                       END,
             A.LAST_UPDATE_DATE      = SYSDATE,
             A.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE (P_INTERFACE_ID IS NULL OR A.INTERFACE_ID = P_INTERFACE_ID)
         AND A.OBJECT_VERSION_NUMBER = 2
         AND A.REQUEST_ID = L_LOCK_REQUEST_ID;

      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款取消核销锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PREPAY_UNAPPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PREPAY_UNAPPLY_LOCK;

   /*===============================================================
   *    Program Name:   UPDATE_PREPAY_UNAPPLY_STATUS
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   回写 CUX_ERP_PREPAY_NUM_UPAPPLY 取消核销处理中间表状态
   *    Parameters :
                 in     P_INTERFACE_ID     接口记录ID
                 in     P_RETURN_STA       返回状态
                 in     P_RETURN_CODE      返回代码
                 in     P_RETURN_MES       返回消息
                 in     P_PREPAY_NUM       预付款发票号码
                 in     P_LOCK_REQUEST_ID  锁定请求ID
                 in     P_DO_COMMIT        是否提交，默认 Y
   *    Return      :   无
   *    Description :   参考 UPDATE_PREPAY_APPLY_STATUS 实现
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                           P_RETURN_STA  IN VARCHAR2,
                                           P_RETURN_CODE IN VARCHAR2,
                                           P_RETURN_MES  IN VARCHAR2,
                                           P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                           P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                           P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_APPLY_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   -- UPDATE_PREPAY_UNAPPLY_STATUS 主处理开始
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写取消核销处理中间表状态，INTERFACE_ID=' || P_INTERFACE_ID ||
              '，状态=' || P_RETURN_STA || '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_UNAPPLY',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS');

      UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
         SET A.INT_STATUS       = P_RETURN_STA,
             A.INT_MES          = SUBSTRB(P_RETURN_MES, 1, 1000),
             A.INT_CODE         = P_RETURN_CODE,
             A.REQUEST_ID       = L_REQUEST_ID,
             A.LAST_UPDATE_DATE = SYSDATE,
             A.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID,
             A.PREPAY_NUM       = NVL(P_PREPAY_NUM, A.PREPAY_NUM)
       WHERE A.INTERFACE_ID = P_INTERFACE_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (A.OBJECT_VERSION_NUMBER = 2 AND A.REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 1. 记录回写影响行数
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，INTERFACE_ID=' || P_INTERFACE_ID, P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INTERFACE_ID=' ||
                 P_INTERFACE_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 2. 按需提交
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS',
                       P_REASON => '预付款取消核销状态回写');
      END IF;
   END UPDATE_PREPAY_UNAPPLY_STATUS;

   /*===============================================================
   *    Program Name:   PROCESS_ONE_PREPAY_UNAPPLY
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   单张标准发票的预付款取消核销处理，调用 EBS 标准 API
   *                    AP_PREPAY_PKG.UNAPPLY_PREPAY 逐一取消核销分布行
   *    Parameters :
                 in     P_ORG_ID           业务实体ID
                 in     P_INVOICE_NUM      标准发票号码/APPLY_NUM
                 in     P_LOCK_REQUEST_ID  锁定请求ID
                 out    RETCODE            返回状态
                 out    ERRBUF             返回消息
   *    Return      :   无
   *    Description :   参考 PROCESS_ONE_PREPAY_APPLY 实现，
   *                    校验发票和会计期后，查询 AP_INVOICE_DISTRIBUTIONS_ALL
   *                    找到标准发票上来自指定预付款发票的核销分布行，
   *                    逐一调用 AP_PREPAY_PKG.UNAPPLY_PREPAY 取消核销
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE PROCESS_ONE_PREPAY_UNAPPLY(RETCODE       OUT VARCHAR2,
                                         ERRBUF        OUT VARCHAR2,
                                         P_ORG_ID      IN NUMBER,
                                         P_INVOICE_NUM IN VARCHAR2,
                                         P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      V_ERROR_MSG             VARCHAR2(1000);
      V_ERROR_CODE            VARCHAR2(50);
      V_RETCODE               VARCHAR2(100);
      V_SET_OF_BOOKS_ID       NUMBER;
      V_INVOICE_ID            NUMBER;
      V_PREPAY_INVOICE_ID     NUMBER;
      V_RETURN_RESULT         BOOLEAN;
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      V_UNAPPLY_AMOUNT        NUMBER;
      V_TOTAL_UNAPPLIED       NUMBER;
      L_UNAPPLY_REMAIN_AMOUNT NUMBER;
      L_SCHEDULE_ADD_AMOUNT   NUMBER;
      V_PERIOD_NAME           VARCHAR2(30);
      V_PREPAY_INCLUDED       VARCHAR2(1);
      V_API_ERROR_MSG         VARCHAR2(2000);
      ERROR1_EXP EXCEPTION;

      -- 1. 主游标：读取当前标准发票号下待取消核销的接口记录
      CURSOR C_UNAPPLY IS
         SELECT CUA.INTERFACE_ID,
                CUA.PROXY_USER,
                P_ORG_ID ORG_ID,
                CUA.APPLY_DATE,
                CUA.VENDOR_ID,
                CUA.PREPAY_NUM,
                CUA.AMOUNT,
                CUA.CURRENCY_CODE,
                CUA.APPLY_NUM,
                CUA.INT_STATUS,
                CUA.VENDOR_SITE_ID,
                CUA.CHECK_REQUEST_NUMBER
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA
          WHERE ((CUA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                 EXISTS (SELECT 1
                            FROM HR_OPERATING_UNITS HOU
                           WHERE HOU.SHORT_CODE = CUA.ORG_ID
                             AND HOU.ORGANIZATION_ID = P_ORG_ID))
              OR (NVL(CUA.PROXY_USER, '#NULL#') NOT IN
                 (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                 CUA.ORG_ID = P_ORG_ID))
            AND CUA.APPLY_NUM = P_INVOICE_NUM
            AND ((P_LOCK_REQUEST_ID IS NOT NULL AND
                 CUA.OBJECT_VERSION_NUMBER = 2 AND
                 CUA.REQUEST_ID = P_LOCK_REQUEST_ID)
              OR (P_LOCK_REQUEST_ID IS NULL AND
                 CUA.INT_STATUS IN (G_STATUS_NEW, G_STATUS_ERROR) AND
                 NVL(CUA.OBJECT_VERSION_NUMBER, 1) <> 2));

      -- 2. 核销分布游标：查询标准发票上来自指定预付款发票的核销分布行，
      --    获取标准发票行号 STD_LINE_NUM 和预付款发票行号 PREPAY_LINE_NUM 供 UNAPPLY_PREPAY_LINE 使用
      CURSOR C_PREPAY_DISTS(P_STD_INV_ID IN NUMBER, P_PREPAY_INV_NUM IN VARCHAR2) IS
         SELECT AID.INVOICE_DISTRIBUTION_ID,
                ABS(AID.AMOUNT) AS APPLIED_AMOUNT,
                AID.INVOICE_LINE_NUMBER AS STD_LINE_NUM,
                AID2.INVOICE_LINE_NUMBER AS PREPAY_LINE_NUM
           FROM AP_INVOICE_DISTRIBUTIONS_ALL AID,
                AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                AP_INVOICES_ALL AI2
          WHERE AID.INVOICE_ID = P_STD_INV_ID
            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
            AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
            AND AID.AMOUNT < 0
            AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
            AND AID2.INVOICE_ID = AI2.INVOICE_ID
            AND AI2.INVOICE_NUM = P_PREPAY_INV_NUM
            AND AI2.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
            AND AI2.ORG_ID = P_ORG_ID
          ORDER BY AID.INVOICE_DISTRIBUTION_ID;
   -- PROCESS_ONE_PREPAY_UNAPPLY 主处理开始
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      FOR R_UNAPPLY IN C_UNAPPLY LOOP
         -- 逐条取消核销记录处理
         BEGIN
            L_VENDOR_ID      := R_UNAPPLY.VENDOR_ID;
            L_VENDOR_SITE_ID := R_UNAPPLY.VENDOR_SITE_ID;
            V_RETCODE        := G_STATUS_NEW;
            V_ERROR_MSG      := '准备取消核销预付款发票:' || R_UNAPPLY.PREPAY_NUM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

            -- 3. 员工报销来源如果取消核销中间表未带供应商，需反查原 HEC 发票员工编号并转换为 EBS 员工供应商
            IF R_UNAPPLY.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE) AND L_VENDOR_ID IS NULL THEN
               BEGIN
                  SELECT RIH.VENDOR_NUM
                    INTO V_ERROR_MSG
                    FROM CUX_REIMB_INVOICE_H RIH
                   WHERE RIH.INVOICE_NUM = R_UNAPPLY.APPLY_NUM
                     AND RIH.SOURCE = G_DOC_SOURCE
                     AND ROWNUM = 1;
                  L_VENDOR_ID := TO_NUMBER(V_ERROR_MSG);
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '2000';
                     V_ERROR_MSG  := '获取发票员工编号失败！';
                     RAISE ERROR1_EXP;
               END;

               GET_VENDOR_INFO(X_VENDOR_ID      => L_VENDOR_ID,
                               X_VENDOR_SITE_ID => L_VENDOR_SITE_ID,
                               P_EMPLOYEE_NO    => V_ERROR_MSG,
                               P_ORG_ID         => P_ORG_ID);

               IF L_VENDOR_ID IS NULL THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2000';
                  V_ERROR_MSG  := '获取员工供应商失败！';
                  RAISE ERROR1_EXP;
               END IF;
            END IF;

            -- 4. 获取 ERP 帐套信息
            BEGIN
               SELECT HOU.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2001';
                  V_ERROR_MSG  := '获取ERP帐套信息错误.';
                  RAISE ERROR1_EXP;
            END;

            -- 5. 校验标准发票必须存在
            BEGIN
               SELECT A.INVOICE_ID
                 INTO V_INVOICE_ID
                 FROM AP_INVOICES_ALL A
                WHERE A.INVOICE_NUM = R_UNAPPLY.APPLY_NUM
                  AND A.VENDOR_ID = L_VENDOR_ID
                  AND A.INVOICE_CURRENCY_CODE = R_UNAPPLY.CURRENCY_CODE
                  AND A.ORG_ID = R_UNAPPLY.ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2010';
                  V_ERROR_MSG  := '找不到费用发票对应的ERP发票，无法取消核销.';
                  RAISE ERROR1_EXP;
            END;

            -- 6. 校验预付款发票必须存在
            BEGIN
               SELECT AIA.INVOICE_ID
                 INTO V_PREPAY_INVOICE_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_UNAPPLY.PREPAY_NUM
                  AND AIA.ORG_ID = R_UNAPPLY.ORG_ID
                  AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                  AND AIA.INVOICE_CURRENCY_CODE = R_UNAPPLY.CURRENCY_CODE;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2004';
                  V_ERROR_MSG  := '该供应商、该币种对应的预付款发票不存在ERP系统.';
                  RAISE ERROR1_EXP;
            END;

            -- 7. 校验 AP 会计期必须打开
            BEGIN
               SELECT GPS.PERIOD_NAME
                 INTO V_PERIOD_NAME
                 FROM GL_PERIOD_STATUSES GPS,
                      FND_APPLICATION FA
                WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                  AND GPS.APPLICATION_ID = FA.APPLICATION_ID
                  AND GPS.CLOSING_STATUS = 'O'
                  AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
                  AND TRUNC(R_UNAPPLY.APPLY_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2006';
                  V_ERROR_MSG  := 'AP 会计期没有打开.';
                  RAISE ERROR1_EXP;
            END;

            -- 8. 校验标准发票与预付款发票之间是否存在核销关系
            V_TOTAL_UNAPPLIED := 0;
            FOR R_DIST IN C_PREPAY_DISTS(V_INVOICE_ID, R_UNAPPLY.PREPAY_NUM) LOOP
               V_TOTAL_UNAPPLIED := V_TOTAL_UNAPPLIED + R_DIST.APPLIED_AMOUNT;
            END LOOP;

            IF V_TOTAL_UNAPPLIED = 0 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2008';
               V_ERROR_MSG  := '标准发票' || R_UNAPPLY.APPLY_NUM || '与预付款发票' ||
                               R_UNAPPLY.PREPAY_NUM || '之间不存在核销关系，无法取消核销.';
               RAISE ERROR1_EXP;
            END IF;

            -- 9. 校验取消核销金额与已核销金额是否一致
            IF R_UNAPPLY.AMOUNT <> V_TOTAL_UNAPPLIED THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2009';
               V_ERROR_MSG  := '取消核销金额(' || R_UNAPPLY.AMOUNT ||
                               ')与已核销金额(' || V_TOTAL_UNAPPLIED ||
                               ')不一致，请确认取消核销金额.';
               RAISE ERROR1_EXP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '数据合法性验证成功，开始取消核销！', P_PACKAGE_NAME => G_PKG_NAME);

            -- 10. 逐一调用 EBS 标准 API 取消核销分布行
            V_TOTAL_UNAPPLIED := 0;
            -- vinsion@2026-05-29 修复：UNAPPLY_PREPAY 不存在，改用 UNAPPLY_PREPAY_LINE
            V_PREPAY_INCLUDED := 'Y';
            FOR R_DIST IN C_PREPAY_DISTS(V_INVOICE_ID, R_UNAPPLY.PREPAY_NUM) LOOP
               V_RETURN_RESULT := AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE(
                                           P_PREPAY_INVOICE_ID => V_PREPAY_INVOICE_ID,
                                           P_PREPAY_LINE_NUM   => R_DIST.PREPAY_LINE_NUM,
                                           P_INVOICE_ID        => V_INVOICE_ID,
                                           P_LINE_NUM          => R_DIST.STD_LINE_NUM,
                                           P_UNAPPLY_AMOUNT    => R_DIST.APPLIED_AMOUNT,
                                           P_GL_DATE           => R_UNAPPLY.APPLY_DATE,
                                           P_PERIOD_NAME       => V_PERIOD_NAME,
                                           P_PREPAY_INCLUDED   => V_PREPAY_INCLUDED,
                                           P_USER_ID           => -1,
                                           P_LAST_UPDATE_LOGIN => -1,
                                           P_CALLING_SEQUENCE  => '',
                                           P_ERROR_MESSAGE     => V_API_ERROR_MSG);

               IF NOT V_RETURN_RESULT THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2012';
                  V_ERROR_MSG  := '标准发票' || R_UNAPPLY.APPLY_NUM || '与预付款发票' ||
                                  R_UNAPPLY.PREPAY_NUM || '取消核销分布行失败，分布ID=' ||
                                  R_DIST.INVOICE_DISTRIBUTION_ID;
                  RAISE ERROR1_EXP;
               END IF;

               V_TOTAL_UNAPPLIED := V_TOTAL_UNAPPLIED + R_DIST.APPLIED_AMOUNT;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销分布行成功，分布ID=' || R_DIST.INVOICE_DISTRIBUTION_ID ||
                       '，金额=' || R_DIST.APPLIED_AMOUNT, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
            END LOOP;

            -- 10.1 vinsion@2026-06-02 修复：取消核销后手动回减标准发票已付金额
            -- 原因: AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE 不更新 AP_INVOICES_ALL.AMOUNT_PAID
            --       和 AP_PAYMENT_SCHEDULES_ALL，导致取消核销后发票已付金额未减少，
            --       付款计划 AMOUNT_REMAINING 未恢复，与发票头状态不一致
            UPDATE AP_INVOICES_ALL
               SET AMOUNT_PAID         = AMOUNT_PAID - V_TOTAL_UNAPPLIED,
                   PAYMENT_STATUS_FLAG = CASE
                     WHEN (AMOUNT_PAID - V_TOTAL_UNAPPLIED) >= INVOICE_AMOUNT THEN 'Y'
                     WHEN (AMOUNT_PAID - V_TOTAL_UNAPPLIED) > 0 THEN 'P'
                     ELSE 'N'
                   END,
                   LAST_UPDATE_DATE    = SYSDATE,
                   LAST_UPDATED_BY     = NVL(FND_GLOBAL.USER_ID, -1),
                   LAST_UPDATE_LOGIN   = NVL(FND_GLOBAL.LOGIN_ID, -1)
             WHERE INVOICE_ID = V_INVOICE_ID;

            -- 10.2 取消核销金额按计划付款行金额从大到小恢复，单行余额最多恢复到计划行金额。
            L_UNAPPLY_REMAIN_AMOUNT := V_TOTAL_UNAPPLIED;
            FOR R_PAY_SCHEDULE IN (SELECT APS.PAYMENT_NUM,
                                          APS.GROSS_AMOUNT,
                                          NVL(APS.AMOUNT_REMAINING, 0) AMOUNT_REMAINING
                                     FROM AP_PAYMENT_SCHEDULES_ALL APS
                                    WHERE APS.INVOICE_ID = V_INVOICE_ID
                                      AND NVL(APS.AMOUNT_REMAINING, 0) < APS.GROSS_AMOUNT
                                    ORDER BY APS.GROSS_AMOUNT DESC,
                                             APS.PAYMENT_NUM)
            LOOP
               EXIT WHEN L_UNAPPLY_REMAIN_AMOUNT <= 0;

               -- 10.2.1 本行只补足到 GROSS_AMOUNT，超过部分继续补下一条计划付款行。
               L_SCHEDULE_ADD_AMOUNT := LEAST(L_UNAPPLY_REMAIN_AMOUNT,
                                              R_PAY_SCHEDULE.GROSS_AMOUNT -
                                              R_PAY_SCHEDULE.AMOUNT_REMAINING);

               UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                  SET APS.AMOUNT_REMAINING    = NVL(APS.AMOUNT_REMAINING, 0) + L_SCHEDULE_ADD_AMOUNT,
                      APS.PAYMENT_STATUS_FLAG = CASE
                        WHEN (NVL(APS.AMOUNT_REMAINING, 0) + L_SCHEDULE_ADD_AMOUNT) >= APS.GROSS_AMOUNT THEN 'N'
                        ELSE 'P'
                      END,
                      APS.LAST_UPDATE_DATE    = SYSDATE,
                      APS.LAST_UPDATED_BY     = NVL(FND_GLOBAL.USER_ID, -1),
                      APS.LAST_UPDATE_LOGIN   = NVL(FND_GLOBAL.LOGIN_ID, -1)
                WHERE APS.INVOICE_ID = V_INVOICE_ID
                  AND APS.PAYMENT_NUM = R_PAY_SCHEDULE.PAYMENT_NUM;

               L_UNAPPLY_REMAIN_AMOUNT := L_UNAPPLY_REMAIN_AMOUNT - L_SCHEDULE_ADD_AMOUNT;
            END LOOP;

            IF L_UNAPPLY_REMAIN_AMOUNT > 0 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2013';
               V_ERROR_MSG  := '取消核销金额超过付款计划可恢复余额，剩余金额=' ||
                               L_UNAPPLY_REMAIN_AMOUNT;
               RAISE ERROR1_EXP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销后更新标准发票已付金额和付款计划，INVOICE_ID=' || V_INVOICE_ID ||
                    '，减少金额=' || V_TOTAL_UNAPPLIED ||
                    '，预付款发票=' || R_UNAPPLY.PREPAY_NUM, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);

            -- 11. 全部分布行取消核销成功，回写接口表完成状态
            V_RETCODE    := G_STATUS_COMPLETE;
            V_ERROR_CODE := '2038';
            V_ERROR_MSG  := '标准发票' || R_UNAPPLY.APPLY_NUM || '与预付款发票' ||
                            R_UNAPPLY.PREPAY_NUM || '取消核销成功，取消金额=' || V_TOTAL_UNAPPLIED;

            UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => R_UNAPPLY.INTERFACE_ID,
                                          P_RETURN_STA  => V_RETCODE,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_PREPAY_NUM  => R_UNAPPLY.PREPAY_NUM,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
            ERRBUF := V_ERROR_MSG;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

         EXCEPTION
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失
            WHEN ERROR1_EXP THEN
               RETCODE := '2';
               ROLLBACK;
               UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => R_UNAPPLY.INTERFACE_ID,
                                             P_RETURN_STA  => G_STATUS_ERROR,
                                             P_RETURN_CODE => V_ERROR_CODE,
                                             P_RETURN_MES  => V_ERROR_MSG,
                                             P_PREPAY_NUM  => R_UNAPPLY.PREPAY_NUM,
                                             P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                             P_DO_COMMIT => 'Y');
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            WHEN OTHERS THEN
               RETCODE      := '2';
               V_ERROR_CODE := '2011';
               V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_PREPAY_UNAPPLY',
                                                               P_BIZ_KEY    => 'APPLY_NUM=' || R_UNAPPLY.APPLY_NUM ||
                                                                               ',INTERFACE_ID=' || R_UNAPPLY.INTERFACE_ID,
                                                               P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                               P_EXTRA_MSG  => '取消核销接口程序处理出现异常'),
                                       1,
                                       1000);
               ROLLBACK;
               UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => R_UNAPPLY.INTERFACE_ID,
                                             P_RETURN_STA  => G_STATUS_ERROR,
                                             P_RETURN_CODE => V_ERROR_CODE,
                                             P_RETURN_MES  => V_ERROR_MSG,
                                             P_PREPAY_NUM  => R_UNAPPLY.PREPAY_NUM,
                                             P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                             P_DO_COMMIT => 'Y');
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END LOOP;
   END PROCESS_ONE_PREPAY_UNAPPLY;

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_UNAPPLY
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   处理 HEC 预付款取消核销中间表数据，
   *                    按公司编码和标准发票号批量处理预付款取消核销关系
   *    Parameters :
                 out    ERRBUF         并发程序错误信息
                 out    RETCODE        并发程序返回状态，0成功，2错误
                 in     P_COMPANY_CODE 公司编码，可为空，传 ALL 等同为空
                 in     P_APPLY_NUM    标准发票号码，传入时只处理单张取消核销
   *    Return      :   无
   *    Description :   参考 PROCESS_PREPAY_APPLY 实现模式，
   *                    先锁定数据、再按 APPLY_NUM 分组逐一取消核销、
   *                    最后释放剩余锁并汇总结果
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                     RETCODE      OUT NOCOPY VARCHAR2,
                                     P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                     P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL) IS
      V_RETCODE        VARCHAR2(10);
      V_ERRBUF         VARCHAR2(1000);
      L_RUNNING_CNT    NUMBER;
      L_TOTAL_CNT      NUMBER := 0;
      L_ERROR_CNT      NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      L_LOCK_STATUS    VARCHAR2(1);
      L_LOCK_MSG       VARCHAR2(4000);
      L_LOCK_COUNT     NUMBER := 0;
      L_INIT_STATUS    VARCHAR2(1);
      L_INIT_MSG       VARCHAR2(4000);
      L_ERROR_MSG      VARCHAR2(1000);
      L_LAST_ORG_ID    NUMBER;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE   NUMBER;

      -- 1. 主游标：按 APPLY_NUM 分组，每组对应一张标准发票的取消核销处理
      CURSOR C_UNAPPLY_NUM IS
         SELECT CUA.APPLY_NUM,
                HOU.ORGANIZATION_ID ORG_ID,
                CUA.ORG_ID COMPANY_CODE
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA,
                HR_OPERATING_UNITS HOU
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CUA.ORG_ID
            AND (L_COMPANY_CODE IS NULL OR
                CUA.ORG_ID = L_COMPANY_CODE)
            AND (CUA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
            AND CUA.OBJECT_VERSION_NUMBER = 2
            AND CUA.REQUEST_ID = L_LOCK_REQUEST_ID
          GROUP BY CUA.APPLY_NUM,
                   HOU.ORGANIZATION_ID,
                   CUA.ORG_ID
          ORDER BY CUA.ORG_ID,
                   CUA.APPLY_NUM;
   -- PROCESS_PREPAY_UNAPPLY 主处理开始
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL OR UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '预付款取消核销处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款取消核销，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);

      RELEASE_STALE_INTERFACE_LOCKS;

      -- 2. 并发保护：同一组请求参数不允许重复运行
      SELECT COUNT(1)
        INTO L_RUNNING_CNT
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R')
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
         AND NVL(CASE
                   WHEN FCR.ARGUMENT1 IS NULL OR
                        TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), '')) IS NULL OR
                        UPPER(TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))) = 'ALL' THEN
                    NULL
                   ELSE
                    TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))
                 END,
                 '#NULL#') = NVL(TO_CHAR(L_COMPANY_CODE), '#NULL#')
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_APPLY_NUM), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个预付款取消核销处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 3. 先抢占当前请求可处理的取消核销记录
      FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                  X_MSG_DATA      => L_LOCK_MSG,
                                  X_LOCK_COUNT    => L_LOCK_COUNT,
                                  P_COMPANY_CODE  => L_COMPANY_CODE,
                                  P_APPLY_NUM     => P_APPLY_NUM);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => NULL,
                                      P_RELEASE_MSG  => '预付款取消核销锁定失败，释放本请求锁定');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 4. 逐张标准发票处理取消核销关系；单张失败不影响后续发票继续处理
      FOR R_UNAPPLY IN C_UNAPPLY_NUM LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;

         -- 4.1 按当前单据公司编码初始化 AP 职责，跨公司批量时避免重复初始化
         IF L_LAST_ORG_ID IS NULL OR L_LAST_ORG_ID <> R_UNAPPLY.ORG_ID THEN
            INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_UNAPPLY.ORG_ID,
                                 X_RETURN_STATUS => L_INIT_STATUS,
                                 X_MSG_DATA      => L_INIT_MSG);

            IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
               L_ERROR_MSG := '预付款取消核销职责初始化失败，APPLY_NUM=' ||
                              R_UNAPPLY.APPLY_NUM ||
                              '，COMPANY_CODE=' || R_UNAPPLY.COMPANY_CODE ||
                              '，ORG_ID=' || R_UNAPPLY.ORG_ID ||
                              '，错误：' || L_INIT_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => L_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

               -- 职责初始化失败时回写当前 APPLY_NUM 下所有锁定记录
               UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
                  SET A.INT_STATUS        = G_STATUS_ERROR,
                      A.INT_MES           = SUBSTRB(L_ERROR_MSG, 1, 1000),
                      A.INT_CODE          = 'INIT_RESP_ERROR',
                      A.REQUEST_ID        = L_LOCK_REQUEST_ID,
                      A.LAST_UPDATE_DATE  = SYSDATE,
                      A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                      A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                WHERE A.APPLY_NUM = R_UNAPPLY.APPLY_NUM
                  AND A.ORG_ID = R_UNAPPLY.COMPANY_CODE
                  AND A.OBJECT_VERSION_NUMBER = 2
                  AND A.REQUEST_ID = L_LOCK_REQUEST_ID;
               COMMIT;
               CONTINUE;
            END IF;

            L_LAST_ORG_ID := R_UNAPPLY.ORG_ID;
         END IF;

         -- 4.2 单张取消核销逻辑内部完成校验、AP 标准 API 和状态回写
         PROCESS_ONE_PREPAY_UNAPPLY(RETCODE       => V_RETCODE,
                                     ERRBUF        => V_ERRBUF,
                                     P_ORG_ID      => R_UNAPPLY.ORG_ID,
                                     P_INVOICE_NUM => R_UNAPPLY.APPLY_NUM,
                                     P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

         IF NVL(V_RETCODE, '0') <> '0' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
         END IF;
      END LOOP;

      -- 5. 无数据时输出请求条件
      IF L_TOTAL_CNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '标准发票号：' || P_APPLY_NUM, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的预付款取消核销数据可供处理，锁定记录数=' ||
                 TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 6. 正常出口释放本请求剩余锁定
      RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => 'HEC 预付款取消核销流程结束，释放本请求锁定');

      -- 7. 汇总请求结果
      IF L_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款取消核销处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 预付款取消核销处理完成，处理数=' || TO_CHAR(L_TOTAL_CNT);
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PREPAY_UNAPPLY',
                                         P_BIZ_KEY    => 'APPLY_NUM=' || NVL(P_APPLY_NUM, 'ALL'),
                                         P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                         P_EXTRA_MSG  => 'HEC 预付款取消核销处理异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
         -- 8. 异常出口也必须释放本请求锁
         BEGIN
            RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => NULL,
                                         P_RELEASE_MSG  => 'HEC 预付款取消核销异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常出口释放预付款取消核销锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PREPAY_UNAPPLY;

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
                                                    P_CALLING_SEQUENCE => 'CUX_PROCESS_DOC_HEC_PCK.PROCESS_CREDIT_ZERO_PAYMENT');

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
         SET_OF_BOOKS_ID        AP_INVOICES_ALL.SET_OF_BOOKS_ID%TYPE,
         ORG_ID                 AP_INVOICES_ALL.ORG_ID%TYPE,
         PAYMENT_METHOD_CODE    AP_INVOICES_ALL.PAYMENT_METHOD_CODE%TYPE,
         PAYMENT_NUM            AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM%TYPE,
         AMOUNT_REMAINING       AP_PAYMENT_SCHEDULES_ALL.AMOUNT_REMAINING%TYPE,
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
                AIA.SET_OF_BOOKS_ID,
                AIA.ORG_ID,
                NVL(AIA.PAYMENT_METHOD_CODE, 'CHECK'),
                APS.PAYMENT_NUM,
                APS.AMOUNT_REMAINING,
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
         FOR I IN 1 .. X_INV_LINES.COUNT LOOP
            SELECT APS.AMOUNT_REMAINING
              INTO L_LOCK_AMOUNT_REMAINING
              FROM AP_PAYMENT_SCHEDULES_ALL APS
             WHERE APS.INVOICE_ID = X_INV_LINES(I).INVOICE_ID
               AND APS.PAYMENT_NUM = X_INV_LINES(I).PAYMENT_NUM
               AND NVL(APS.AMOUNT_REMAINING, 0) <> 0
             FOR UPDATE NOWAIT;

            X_INV_LINES(I).AMOUNT_REMAINING := L_LOCK_AMOUNT_REMAINING;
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
      BEGIN
         -- 1. 校验付款计划方向，防止异常正负余额被 0 金额付款误清。
         FOR I IN 1 .. P_INV_LINES.COUNT LOOP
            IF (P_EXPECT_SIGN > 0 AND NVL(P_INV_LINES(I).AMOUNT_REMAINING, 0) <= 0) OR
               (P_EXPECT_SIGN < 0 AND NVL(P_INV_LINES(I).AMOUNT_REMAINING, 0) >= 0) THEN
               RAISE_APPLICATION_ERROR(-20004,
                                       P_ROLE || '付款计划余额方向异常，发票=' ||
                                       P_INV_LINES(I).INVOICE_NUM || '，PAYMENT_NUM=' ||
                                       P_INV_LINES(I).PAYMENT_NUM || '，AMOUNT_REMAINING=' ||
                                       P_INV_LINES(I).AMOUNT_REMAINING);
            END IF;
         END LOOP;
      END VALIDATE_SCHEDULE_DIRECTION;

      PROCEDURE VALIDATE_NO_PREPAY_DISTS(P_INV IN T_INV_REC,
                                         P_ROLE IN VARCHAR2) IS
         L_PREPAY_DIST_COUNT NUMBER;
      BEGIN
         -- 1. 预付款应用关系由专用流程处理，避免 0 金额付款误清已含 PREPAY 分配的发票。
         SELECT COUNT(1)
           INTO L_PREPAY_DIST_COUNT
           FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
          WHERE AID.INVOICE_ID = P_INV.INVOICE_ID
            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY';

         IF L_PREPAY_DIST_COUNT > 0 THEN
            RAISE_APPLICATION_ERROR(-20005,
                                    P_ROLE || '存在预付款应用分配，禁止创建反冲0金额付款，发票=' ||
                                    P_INV.INVOICE_NUM || '，PREPAY分配数=' || L_PREPAY_DIST_COUNT);
         END IF;
      END VALIDATE_NO_PREPAY_DISTS;

      PROCEDURE INSERT_INVOICE_PAYMENT(P_INV IN T_INV_REC) IS
         L_INVOICE_PAYMENT_ID NUMBER;
      BEGIN
         -- 1. 为当前发票写入付款行，金额直接使用当前付款计划剩余金额。
         SELECT AP_INVOICE_PAYMENTS_S.NEXTVAL
           INTO L_INVOICE_PAYMENT_ID
           FROM DUAL;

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
            NULL,
            NULL,
            NULL,
            NULL,
            NULL,
            P_INV.AMOUNT_REMAINING,
            P_INV.AMOUNT_REMAINING,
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
      INIT_AP_RESP_CONTEXT(P_ORG_ID        => L_ORG_ID,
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
      IF L_CREDIT_INV.INVOICE_TYPE <> 'CREDIT' THEN
         RAISE_ERROR('AP 反冲发票类型不是 CREDIT，INVOICE_NUM=' || L_INVOICE_NUM);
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

      -- 4.1 只支持账套本位币零金额付款，避免外币基础金额和汇率字段被错误写入。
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

      IF L_POS_INV.CURRENCY_CODE <> L_BASE_CURRENCY_CODE THEN
         RAISE_ERROR('当前反冲发票0金额付款暂不支持非本位币，发票币种=' ||
                     L_POS_INV.CURRENCY_CODE || '，账套本位币=' ||
                     L_BASE_CURRENCY_CODE || '，正数发票=' ||
                     L_POSITIVE_INVOICE_NUM || '，反冲发票=' || L_INVOICE_NUM);
         RETURN;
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

      -- 5. 重复防护：正数发票或反冲发票只要已被本功能付款占用，即禁止再次处理。
      SELECT COUNT(1)
        INTO L_DUP_COUNT
        FROM AP_INVOICE_PAYMENTS_ALL AIP,
             AP_CHECKS_ALL AC
       WHERE AIP.CHECK_ID = AC.CHECK_ID
         AND AC.ATTRIBUTE_CATEGORY = G_CREDIT_ZERO_PAY_MARK
         AND AIP.INVOICE_ID IN (L_POS_INV.INVOICE_ID, L_CREDIT_INV.INVOICE_ID);

      IF L_DUP_COUNT > 0 THEN
         RAISE_ERROR('正数发票或反冲发票已存在本功能创建的0金额付款，禁止重复创建，INVOICE_NUM=' ||
                     L_INVOICE_NUM);
         RETURN;
      END IF;

      -- 6. 获取虚拟银行账户、付款文档和 AP 打开期间。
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
            AND CBA.BANK_ACCOUNT_NAME = TO_CHAR(L_COMPANY_CODE) || '虚拟银行-应付总账中转'
            AND CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
            AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
            AND CPD.INACTIVE_DATE IS NULL;
      EXCEPTION
         WHEN OTHERS THEN
            RAISE_ERROR('未找到有效虚拟银行账户或付款文档，期望账户=' ||
                        TO_CHAR(L_COMPANY_CODE) || '虚拟银行-应付总账中转，ORG_ID=' || L_ORG_ID);
            RETURN;
      END;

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
                                                   X_PMT_TO_BASE_XRATE_TYPE      => NULL,
                                                   X_PMT_TO_BASE_XRATE_DATE      => L_PAYMENT_DATE,
                                                   X_PMT_TO_BASE_XRATE           => NULL,
                                                   X_TRX_BASE_AMOUNT             => NULL,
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

END CUX_PROCESS_DOC_HEC_PCK;
/
