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
*     V2.2     2026-07-15  liguanhua        阶段二：SYNC_PAYMENT_CONFIRM 下沉独立包
   *     V2.0     2026-05-28  vinsion          新增 PROCESS_PREPAY_UNAPPLY 取消核销方法，调用 AP_PREPAY_PKG.UNAPPLY_PREPAY
*     V2.1     2026-07-15  liguanhua        阶段一：公共能力下沉 UTIL，入口保留兼容包装
*     V2.2     2026-07-15  liguanhua        阶段二：付款确认业务流下沉 PAY_CONFIRM_PKG，入口保留兼容包装
*     V2.3     2026-07-15  liguanhua        阶段二：0 金额付款业务流下沉 CREDIT_ZERO_PKG，入口保留兼容包装
*     V2.4     2026-07-15  liguanhua        阶段二：取消核销业务流下沉 PREPAY_UNAPPLY_PKG，入口保留兼容包装
*     V2.8     2026-07-15  liguanhua        阶段二：应付发票业务流下沉 REIMB_INVOICE_PKG，入口保留兼容包装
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
   -- 1. 阶段一：批控制清理下沉到公共工具包，本包仅保留兼容包装。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    => P_BATCH_NAME,
                                                          P_ORG_ID        => P_ORG_ID,
                                                          P_BATCH_ID      => P_BATCH_ID,
                                                          P_MODULE        => P_MODULE,
                                                          X_RETURN_STATUS => X_RETURN_STATUS,
                                                          X_MSG_DATA      => X_MSG_DATA);
   END CLEAR_AP_BATCH_CONTROL;

   /*============================================================================
   Procedure :  INIT_AP_RESP_CONTEXT
   Purpose   :  阶段一公共能力下沉后的兼容包装，实际逻辑在 UTIL 包。
   ==============================================================================*/
   PROCEDURE INIT_AP_RESP_CONTEXT(P_ORG_ID        IN NUMBER,
                                  X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                  X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
   -- 1. 阶段一：AP 职责初始化下沉到公共工具包，本包仅保留兼容包装。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => P_ORG_ID,
                                                        X_RETURN_STATUS => X_RETURN_STATUS,
                                                        X_MSG_DATA      => X_MSG_DATA);
   END INIT_AP_RESP_CONTEXT;
   FUNCTION GET_PREPAY_APPLY_LOCK_REQUEST_ID RETURN NUMBER;

   FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2,
                        X_ERROR_MSG OUT NOCOPY VARCHAR2) RETURN NUMBER IS
   -- 1. 阶段一：费控用户解析下沉到公共工具包，本包仅保留兼容包装。
   BEGIN
      RETURN CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_USER_ID(P_USER_CODE => P_USER_CODE,
                                                      X_ERROR_MSG => X_ERROR_MSG);
   END GET_USER_ID;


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
   Function  :  GET_ERROR_MSG
   Purpose   :  获取 AP 开放接口导入失败原因，包含头表和行表拒绝原因
   ==============================================================================*/
   FUNCTION GET_ERROR_MSG(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2 IS
   -- 1. 阶段一：AP 接口错误汇总下沉到公共工具包，本包仅保留兼容包装。
   BEGIN
      RETURN CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_ERROR_MSG(P_INVOICE_ID => P_INVOICE_ID);
   END GET_ERROR_MSG;

   /*============================================================================
   Procedure :  GET_VENDOR_INFO
   Purpose   :  按员工编号和 OU 获取员工供应商及地点
   ==============================================================================*/
   PROCEDURE GET_VENDOR_INFO(X_VENDOR_ID      OUT NUMBER,
                             X_VENDOR_SITE_ID OUT NUMBER,
                             P_EMPLOYEE_NO    IN VARCHAR2,
                             P_ORG_ID         IN NUMBER) IS
   -- 1. 阶段一：员工供应商查询下沉到公共工具包，本包仅保留兼容包装。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_VENDOR_INFO(X_VENDOR_ID      => X_VENDOR_ID,
                                                   X_VENDOR_SITE_ID => X_VENDOR_SITE_ID,
                                                   P_EMPLOYEE_NO    => P_EMPLOYEE_NO,
                                                   P_ORG_ID         => P_ORG_ID);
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
   -- 1. 阶段二：付款计划存在性校验已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       => P_BIZ_NUM,
                                                                            P_DOC_TYPE      => P_DOC_TYPE,
                                                                            X_RETURN_STATUS => X_RETURN_STATUS,
                                                                            X_MSG_DATA      => X_MSG_DATA);
   END VALIDATE_PAYMENT_SCHEDULE_EXISTS;

   /*============================================================================
   Procedure :  UPDATE_INVOICE_STATUS
   Purpose   :  统一回写 HEC 应付发票头处理状态，状态范围为 NEW/COMPLETE/ERROR
               V1.1 2026-05-06 echizen_hua: 只回写业务处理结果和请求 ID，锁释放统一由专用方法处理
               V1.2 2026-05-07 echizen_hua: 支持按当前锁请求 ID 防御性回写，避免并发场景误更新非本请求记录
               V1.3 2026-05-09 echizen_hua: 增加 P_DO_COMMIT 显式事务开关，默认兼容历史提交语义
   ==============================================================================*/
      PROCEDURE UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID IN NUMBER, P_RETURN_STA IN VARCHAR2, P_RETURN_CODE IN VARCHAR2, P_RETURN_MES IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL, P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
   -- 1. 阶段二：应付发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.UPDATE_INVOICE_STATUS(
                                                                        P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                                                        P_RETURN_STA => P_RETURN_STA,
                                                                        P_RETURN_CODE => P_RETURN_CODE,
                                                                        P_RETURN_MES => P_RETURN_MES,
                                                                        P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                                        P_DO_COMMIT => P_DO_COMMIT);
   END UPDATE_INVOICE_STATUS;

   /*============================================================================
   Procedure :  UPDATE_PREPAY_INVOICE_STATUS
   Purpose   :  统一回写 HEC 预付款发票头处理状态，状态范围为 NEW/COMPLETE/ERROR
               V1.1 2026-05-07 echizen_hua: 支持按当前锁请求 ID 防御性回写，避免并发场景误更新非本请求记录
               V1.2 2026-05-09 echizen_hua: 增加 P_DO_COMMIT 显式事务开关，默认兼容历史提交语义
   ==============================================================================*/
      PROCEDURE UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID IN NUMBER, P_RETURN_STA IN VARCHAR2, P_RETURN_CODE IN VARCHAR2, P_RETURN_MES IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL, P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
   -- 1. 阶段二：预付款发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.UPDATE_PREPAY_INVOICE_STATUS(
                                                                        P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                                                        P_RETURN_STA => P_RETURN_STA,
                                                                        P_RETURN_CODE => P_RETURN_CODE,
                                                                        P_RETURN_MES => P_RETURN_MES,
                                                                        P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                                        P_DO_COMMIT => P_DO_COMMIT);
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
   -- 1. 阶段二：核销状态回写逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => P_INTERFACE_ID,
                                                                      P_RETURN_STA  => P_RETURN_STA,
                                                                      P_RETURN_CODE => P_RETURN_CODE,
                                                                      P_RETURN_MES  => P_RETURN_MES,
                                                                      P_PREPAY_NUM  => P_PREPAY_NUM,
                                                                      P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                                      P_DO_COMMIT => P_DO_COMMIT);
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
   *               V1.3 2026-07-15 liguanhua: AP核销成功即回写 COMPLETE，发票验证失败仅提示
   ==============================================================================*/
      PROCEDURE PROCESS_ONE_PREPAY_APPLY(RETCODE       OUT VARCHAR2,
                                      ERRBUF        OUT VARCHAR2,
                                      P_ORG_ID      IN NUMBER,
                                      P_INVOICE_NUM IN VARCHAR2,
                                      P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
   -- 1. 阶段二：单张核销逻辑已迁移到独立包，应付发票自动核销路径继续经本包装调用。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.PROCESS_ONE_PREPAY_APPLY(RETCODE           => RETCODE,
                                                                    ERRBUF            => ERRBUF,
                                                                    P_ORG_ID          => P_ORG_ID,
                                                                    P_INVOICE_NUM     => P_INVOICE_NUM,
                                                                    P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
   END PROCESS_ONE_PREPAY_APPLY;

   /*===============================================================
   * @Description 释放超时残留的中间表锁，避免异常中断后 OBJECT_VERSION_NUMBER=2 长期阻塞重跑。
   * @param P_TIMEOUT_MINUTES 锁定超时时长，默认 120 分钟
   * @return 无
   * @Author echizen_hua
   * @Date 2026-05-07
   ===============================================================*/
   PROCEDURE RELEASE_STALE_INTERFACE_LOCKS(P_TIMEOUT_MINUTES IN NUMBER DEFAULT 120) IS
   -- 1. 阶段一：超时锁释放下沉到公共工具包，本包仅保留兼容包装。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS(P_TIMEOUT_MINUTES => P_TIMEOUT_MINUTES);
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
   -- 1. 阶段二：预付款核销业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.PROCESS_PREPAY_APPLY(ERRBUF         => ERRBUF,
                                                                RETCODE        => RETCODE,
                                                                P_COMPANY_CODE => P_COMPANY_CODE,
                                                                P_APPLY_NUM    => P_APPLY_NUM);
   END PROCESS_PREPAY_APPLY;

   /*============================================================================
   Procedure :  PROCESS_ONE_PREPAY_INVOICE
   Purpose   :  单张 HEC 预付款发票生成 AP 预付款发票并验证
               V1.1 2026-05-06 echizen_hua: 补充预付款发票生成、校验、导入和验证
               关键逻辑注释，便于后续维护和问题定位。
   ==============================================================================*/
      PROCEDURE PROCESS_ONE_PREPAY_INVOICE(RETCODE OUT VARCHAR2, ERRBUF OUT VARCHAR2, P_ORG_ID IN NUMBER, P_CHECK_REQUEST_ID IN NUMBER, P_BATCH_NAME IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
   -- 1. 阶段二：预付款发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.PROCESS_ONE_PREPAY_INVOICE(
                                                                        RETCODE => RETCODE,
                                                                        ERRBUF => ERRBUF,
                                                                        P_ORG_ID => P_ORG_ID,
                                                                        P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                                                        P_BATCH_NAME => P_BATCH_NAME,
                                                                        P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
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
   

   /*============================================================================
   Procedure :  PROCESS_ONE_REIMB_INVOICE
   Purpose   :  单张 HEC 应付发票生成 AP 发票、验证、付款计划和核销
   ==============================================================================*/
      PROCEDURE PROCESS_ONE_REIMB_INVOICE(RETCODE OUT VARCHAR2, ERRBUF OUT VARCHAR2, P_ORG_ID IN NUMBER, P_INVOICE_INTERFACE_ID IN NUMBER, P_BATCH_NAME IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
   -- 1. 阶段二：应付发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.PROCESS_ONE_REIMB_INVOICE(
                                                                        RETCODE => RETCODE,
                                                                        ERRBUF => ERRBUF,
                                                                        P_ORG_ID => P_ORG_ID,
                                                                        P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                                                        P_BATCH_NAME => P_BATCH_NAME,
                                                                        P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
   END PROCESS_ONE_REIMB_INVOICE;

   /*============================================================================
   Function  :  GET_PREPAY_LOCK_REQUEST_ID
   Purpose   :  生成当前请求的预付款发票锁定请求 ID，用于防止范围请求和单据请求重复处理
   ==============================================================================*/
   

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
   -- 1. 阶段二：核销锁定逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS => X_RETURN_STATUS,
                                                                    X_MSG_DATA      => X_MSG_DATA,
                                                                    X_LOCK_COUNT    => X_LOCK_COUNT,
                                                                    P_COMPANY_CODE  => P_COMPANY_CODE,
                                                                    P_APPLY_NUM     => P_APPLY_NUM,
                                                                    P_ONLY_NEW      => P_ONLY_NEW);
   END FREEZE_PREPAY_APPLY_DATA;

   /*============================================================================
   Procedure :  RELEASE_PREPAY_APPLY_LOCK
   Purpose   :  释放当前请求仍处于 OBJECT_VERSION_NUMBER=2 的预付款核销关系。
                已处理成 COMPLETE/ERROR 的业务结果不在释放方法中覆盖。
                V1.1 2026-05-07 echizen_hua: 解锁自治事务增加异常保护，避免释放锁失败影响主流程返回。
   ==============================================================================*/
      PROCEDURE RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2) IS
   -- 1. 阶段二：核销锁释放逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => P_INTERFACE_ID,
                                                                     P_RELEASE_MSG  => P_RELEASE_MSG);
   END RELEASE_PREPAY_APPLY_LOCK;

   /*============================================================================
   Procedure :  FREEZE_PREPAY_INVOICE_DATA
   Purpose   :  参考应付发票 FREEZE 逻辑锁定预付款发票头数据
               V1.0 2026-05-06 echizen_hua: 增加预付款发票行级锁定处理。
   ==============================================================================*/
      PROCEDURE FREEZE_PREPAY_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2, X_MSG_DATA OUT NOCOPY VARCHAR2, X_LOCK_COUNT OUT NOCOPY NUMBER, P_COMPANY_CODE IN NUMBER, P_EMS_NAME IN VARCHAR2, P_CHECK_REQUEST_NUMBER IN VARCHAR2) IS
   -- 1. 阶段二：预付款发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.FREEZE_PREPAY_INVOICE_DATA(
                                                                        X_RETURN_STATUS => X_RETURN_STATUS,
                                                                        X_MSG_DATA => X_MSG_DATA,
                                                                        X_LOCK_COUNT => X_LOCK_COUNT,
                                                                        P_COMPANY_CODE => P_COMPANY_CODE,
                                                                        P_EMS_NAME => P_EMS_NAME,
                                                                        P_CHECK_REQUEST_NUMBER => P_CHECK_REQUEST_NUMBER);
   END FREEZE_PREPAY_INVOICE_DATA;

   /*============================================================================
   Procedure :  RELEASE_PREPAY_INVOICE_LOCK
   Purpose   :  释放本请求锁定的 HEC 预付款发票头数据，不覆盖 COMPLETE/ERROR 业务结果
               V1.0 2026-05-06 echizen_hua: 增加预付款发票解锁处理。
               V1.1 2026-05-07 echizen_hua: 解锁自治事务增加异常保护，避免释放锁失败影响主流程返回。
   ==============================================================================*/
      PROCEDURE RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID IN NUMBER, P_RELEASE_MSG IN VARCHAR2) IS
   -- 1. 阶段二：预付款发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.RELEASE_PREPAY_INVOICE_LOCK(
                                                                        P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                                                        P_RELEASE_MSG => P_RELEASE_MSG);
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
      PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF OUT NOCOPY VARCHAR2, RETCODE OUT NOCOPY VARCHAR2, P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL, P_BATCH_NAME IN VARCHAR2 DEFAULT NULL, P_EMS_NAME IN VARCHAR2 DEFAULT NULL, P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：预付款发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.PROCESS_PREPAY_INVOICE(
                                                                        ERRBUF => ERRBUF,
                                                                        RETCODE => RETCODE,
                                                                        P_COMPANY_CODE => P_COMPANY_CODE,
                                                                        P_BATCH_NAME => P_BATCH_NAME,
                                                                        P_EMS_NAME => P_EMS_NAME,
                                                                        P_CHECK_REQUEST_NUMBER => P_CHECK_REQUEST_NUMBER);
   END PROCESS_PREPAY_INVOICE;

      

   /*============================================================================
   Procedure :  FREEZE_REIMB_INVOICE_DATA
   Purpose   :  参考 CUX_OM_ORDER_MIDGRP_PUB.FREEZE_HEADER_DATA 锁定应付发票头数据
   ==============================================================================*/
      PROCEDURE FREEZE_REIMB_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2, X_MSG_DATA OUT NOCOPY VARCHAR2, X_LOCK_COUNT OUT NOCOPY NUMBER, P_COMPANY_CODE IN NUMBER, P_GROUP_ID IN VARCHAR2, P_INVOICE_NUM IN VARCHAR2) IS
   -- 1. 阶段二：应付发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.FREEZE_REIMB_INVOICE_DATA(
                                                                        X_RETURN_STATUS => X_RETURN_STATUS,
                                                                        X_MSG_DATA => X_MSG_DATA,
                                                                        X_LOCK_COUNT => X_LOCK_COUNT,
                                                                        P_COMPANY_CODE => P_COMPANY_CODE,
                                                                        P_GROUP_ID => P_GROUP_ID,
                                                                        P_INVOICE_NUM => P_INVOICE_NUM);
   END FREEZE_REIMB_INVOICE_DATA;

   /*============================================================================
   Procedure :  RELEASE_REIMB_INVOICE_LOCK
   Purpose   :  释放本请求锁定的 HEC 应付发票头数据，不回写业务 REQUEST_ID
               V1.1 2026-05-07 echizen_hua: 解锁自治事务增加异常保护，避免释放锁失败影响主流程返回。
   ==============================================================================*/
      PROCEDURE RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID IN NUMBER, P_RELEASE_MSG IN VARCHAR2) IS
   -- 1. 阶段二：应付发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.RELEASE_REIMB_INVOICE_LOCK(
                                                                        P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                                                        P_RELEASE_MSG => P_RELEASE_MSG);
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
      PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF OUT NOCOPY VARCHAR2, RETCODE OUT NOCOPY VARCHAR2, P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL, P_BATCH_NAME IN VARCHAR2 DEFAULT NULL, P_GROUP_ID IN VARCHAR2 DEFAULT NULL, P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：应付发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.PROCESS_REIMB_INVOICE(
                                                                        ERRBUF => ERRBUF,
                                                                        RETCODE => RETCODE,
                                                                        P_COMPANY_CODE => P_COMPANY_CODE,
                                                                        P_BATCH_NAME => P_BATCH_NAME,
                                                                        P_GROUP_ID => P_GROUP_ID,
                                                                        P_INVOICE_NUM => P_INVOICE_NUM);
   END PROCESS_REIMB_INVOICE;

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
   -- 1. 阶段二：应付/预付发票后置付款计划调用下沉到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS => X_RETURN_STATUS,
                                                                          X_RETURN_MSG    => X_RETURN_MSG,
                                                                          X_ERR_COUNT     => X_ERR_COUNT,
                                                                          P_COMPANY_CODE  => P_COMPANY_CODE,
                                                                          P_ORG_ID        => P_ORG_ID,
                                                                          P_INVOICE_NUM   => P_INVOICE_NUM,
                                                                          P_USER          => P_USER,
                                                                          P_PAY_SCHEDULE_NUM => P_PAY_SCHEDULE_NUM);
   END PROCESS_REIMB_PAYMENT_SCHEDULE;

   

PROCEDURE LOG_PAY_SCHEDULE_DML(P_ACTION      IN VARCHAR2,
                                  P_INVOICE_ID  IN NUMBER,
                                  P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                  P_AMOUNT      IN NUMBER DEFAULT NULL,
                                  P_CONTEXT     IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：付款计划 DML 日志已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.LOG_PAY_SCHEDULE_DML(P_ACTION      => P_ACTION,
                                                                P_INVOICE_ID  => P_INVOICE_ID,
                                                                P_PAYMENT_NUM => P_PAYMENT_NUM,
                                                                P_AMOUNT      => P_AMOUNT,
                                                                P_CONTEXT     => P_CONTEXT);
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
   -- 1. 阶段二：付款计划 DML 前快照已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => P_ACTION,
                                                                          P_CONTEXT        => P_CONTEXT,
                                                                          P_INVOICE_ID     => P_INVOICE_ID,
                                                                          P_PAYMENT_NUM    => P_PAYMENT_NUM,
                                                                          P_AMOUNT         => P_AMOUNT,
                                                                          P_SNAPSHOT_STAGE => P_SNAPSHOT_STAGE);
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
      PROCEDURE CREATE_PAY_SCHEDULE(X_RETURN_STATUS   OUT VARCHAR2,
                                 X_RETURN_MSG      OUT VARCHAR2,
                                 X_ERR_COUNT       OUT NUMBER,
                                 P_ORG_ID          IN NUMBER,
                                 P_INVOICE_NUM     IN VARCHAR2,
                                 P_USER            IN VARCHAR2 DEFAULT NULL,
                                 P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                 P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：创建付款计划逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.CREATE_PAY_SCHEDULE(X_RETURN_STATUS    => X_RETURN_STATUS,
                                                               X_RETURN_MSG       => X_RETURN_MSG,
                                                               X_ERR_COUNT        => X_ERR_COUNT,
                                                               P_ORG_ID           => P_ORG_ID,
                                                               P_INVOICE_NUM      => P_INVOICE_NUM,
                                                               P_USER             => P_USER,
                                                               P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                                               P_PAY_SCHEDULE_NUM => P_PAY_SCHEDULE_NUM);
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
   -- 1. 阶段二：付款计划业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.PROCESS_PAYMENT_SCHEDULE(ERRBUF           => ERRBUF,
                                                                    RETCODE          => RETCODE,
                                                                    P_COMPANY_CODE   => P_COMPANY_CODE,
                                                                    P_INVOICE_NUM    => P_INVOICE_NUM,
                                                                    P_USER           => P_USER,
                                                                    P_ALLOW_FULL_RUN => P_ALLOW_FULL_RUN,
                                                                    P_MAX_ROWS       => P_MAX_ROWS);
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
   -- 1. 阶段二：并发入口仍保留在本包，实际处理下沉到付款计划独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF         => ERRBUF,
                                                                       RETCODE        => RETCODE,
                                                                       P_COMPANY_CODE => P_COMPANY_CODE,
                                                                       P_INVOICE_NUM  => P_INVOICE_NUM,
                                                                       P_USER         => P_USER);
   END PROCESS_PAYMENT_SCHEDULE_CP;

   /*===============================================================
   *    Program Name:   SYNC_PAYMENT_CONFIRM
   *    Author      :   vinsion / liguanhua
   *    Date        :   2026-05-21
   *    Purpose     :   阶段二兼容包装：并发程序仍进入本入口包，
   *                    实际业务下沉到 CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG。
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-21   vinsion         Creation
   *     V1.1     2026-05-22   vinsion         日志记录改为调用 CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG 存表
   *     V2.0     2026-07-15   liguanhua       阶段二：业务流下沉到付款确认独立包，本包仅保留入口包装
   ===============================================================*/
   PROCEDURE SYNC_PAYMENT_CONFIRM(ERRBUF           OUT NOCOPY VARCHAR2,
                                  RETCODE          OUT NOCOPY VARCHAR2,
                                  P_BUSINESS_CODE  IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：付款确认业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.SYNC_PAYMENT_CONFIRM(ERRBUF          => ERRBUF,
                                                               RETCODE         => RETCODE,
                                                               P_BUSINESS_CODE => P_BUSINESS_CODE);
   END SYNC_PAYMENT_CONFIRM;

   /*===============================================================
     Program Name:   FREEZE_PREPAY_UNAPPLY_DATA
     Purpose     :   阶段二兼容包装，实际逻辑在 PREPAY_UNAPPLY 独立包。
   ===============================================================*/
   PROCEDURE FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE  IN NUMBER,
                                        P_APPLY_NUM     IN VARCHAR2,
                                        P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N') IS
   -- 1. 阶段二：取消核销锁定逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS => X_RETURN_STATUS,
                                                                        X_MSG_DATA      => X_MSG_DATA,
                                                                        X_LOCK_COUNT    => X_LOCK_COUNT,
                                                                        P_COMPANY_CODE  => P_COMPANY_CODE,
                                                                        P_APPLY_NUM     => P_APPLY_NUM,
                                                                        P_ONLY_NEW      => P_ONLY_NEW);
   END FREEZE_PREPAY_UNAPPLY_DATA;

   /*===============================================================
     Program Name:   RELEASE_PREPAY_UNAPPLY_LOCK
     Purpose     :   阶段二兼容包装，实际逻辑在 PREPAY_UNAPPLY 独立包。
   ===============================================================*/
   PROCEDURE RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                         P_RELEASE_MSG  IN VARCHAR2) IS
   -- 1. 阶段二：取消核销锁释放逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => P_INTERFACE_ID,
                                                                         P_RELEASE_MSG  => P_RELEASE_MSG);
   END RELEASE_PREPAY_UNAPPLY_LOCK;

   /*===============================================================
     Program Name:   UPDATE_PREPAY_UNAPPLY_STATUS
     Purpose     :   阶段二兼容包装，实际逻辑在 PREPAY_UNAPPLY 独立包。
   ===============================================================*/
   PROCEDURE UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                          P_RETURN_STA  IN VARCHAR2,
                                          P_RETURN_CODE IN VARCHAR2,
                                          P_RETURN_MES  IN VARCHAR2,
                                          P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                          P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                          P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
   -- 1. 阶段二：取消核销状态回写逻辑已迁移到独立包。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => P_INTERFACE_ID,
                                                                          P_RETURN_STA  => P_RETURN_STA,
                                                                          P_RETURN_CODE => P_RETURN_CODE,
                                                                          P_RETURN_MES  => P_RETURN_MES,
                                                                          P_PREPAY_NUM  => P_PREPAY_NUM,
                                                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                                          P_DO_COMMIT => P_DO_COMMIT);
   END UPDATE_PREPAY_UNAPPLY_STATUS;

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_UNAPPLY
   *    Author      :   vinsion / liguanhua
   *    Date        :   2026-05-28
   *    Purpose     :   阶段二兼容包装：并发程序仍进入本入口包，
   *                    实际业务下沉到 CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG。
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   *     V2.0     2026-07-15   liguanhua       阶段二：业务流下沉到取消核销独立包，本包仅保留入口包装
   ===============================================================*/
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：取消核销业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.PROCESS_PREPAY_UNAPPLY(ERRBUF         => ERRBUF,
                                                                    RETCODE        => RETCODE,
                                                                    P_COMPANY_CODE => P_COMPANY_CODE,
                                                                    P_APPLY_NUM    => P_APPLY_NUM);
   END PROCESS_PREPAY_UNAPPLY;

   /*===============================================================
     Program Name:   PROCESS_CREDIT_ZERO_PAYMENT
     Author      :   echizen_hua / liguanhua
     Created     :   2026-06-29
     Purpose     :   阶段二兼容包装：并发程序仍进入本入口包，
                     实际业务下沉到 CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG。
     Parameters  :
                  out    ERRBUF          -- 并发程序错误信息
                  out    RETCODE         -- 并发程序返回状态，0成功，2错误
                  in     P_COMPANY_CODE  -- 公司编码，可为空，传 ALL 等同为空
                  in     P_INVOICE_NUM   -- 反冲发票号码，可为空
     Return      :   无
     Description :   入口签名保持不变，仅转发到 0 金额付款独立包。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
     V1.1      2026-06-29   echizen_hua       支持批量处理未完成反冲发票，付款日期改取反冲发票 GL_DATE
     V2.0      2026-07-15   liguanhua         阶段二：业务流下沉到 CREDIT_ZERO 独立包，本包仅保留入口包装
   ===============================================================*/
   PROCEDURE PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL) IS
   -- 1. 阶段二：0 金额付款业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG.PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         => ERRBUF,
                                                                      RETCODE        => RETCODE,
                                                                      P_COMPANY_CODE => P_COMPANY_CODE,
                                                                      P_INVOICE_NUM  => P_INVOICE_NUM);
   END PROCESS_CREDIT_ZERO_PAYMENT;

END CUX_PROCESS_DOC_HEC_PCK;
/
