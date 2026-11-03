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
   *     V2.9     2026-07-15  liguanhua        阶段三：删除无调用的 FREEZE/PROCESS_ONE/UPDATE/RELEASE 兼容包装
   *     V3.0     2026-07-15  liguanhua        阶段三：删除入口包剩余无调用 UTIL/付款计划/GET_PREPAY_REMAIN 兼容方法
   *     V3.1     2026-09-22  liguanhua        PROCESS_CANCEL_INVOICE 改为动态调用解耦，防止未发布模块阻断门面包
   *     V3.2     2026-10-13  echizen_hua      恢复包头遗漏的 PROCESS_CREDIT_ZERO_PAYMENT 声明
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
   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF         OUT NOCOPY VARCHAR2,
                                   RETCODE        OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                   P_BATCH_NAME   IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID     IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL);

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
   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF                 OUT NOCOPY VARCHAR2,
                                    RETCODE                OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE         IN VARCHAR2 DEFAULT NULL,
                                    P_BATCH_NAME           IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME             IN VARCHAR2 DEFAULT NULL,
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
   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF         OUT NOCOPY VARCHAR2,
                                  RETCODE        OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                  P_APPLY_NUM    IN VARCHAR2 DEFAULT NULL);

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
   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF           OUT NOCOPY VARCHAR2,
                                      RETCODE          OUT NOCOPY VARCHAR2,
                                      P_COMPANY_CODE   IN VARCHAR2 DEFAULT NULL,
                                      P_INVOICE_NUM    IN VARCHAR2 DEFAULT NULL,
                                      P_USER           IN VARCHAR2 DEFAULT NULL,
                                      P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N',
                                      P_MAX_ROWS       IN NUMBER DEFAULT NULL);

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
   PROCEDURE PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL,
                                         P_USER         IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   SYNC_PAYMENT_CONFIRM
   *    Author      :   vinsion
   *    Date        :   2026-05-21
   *    Purpose     :   查询ERP已实际付款但HEC未确认的数据，封装JSON后调用中台付款确认接口
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误(ORA)
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-21   vinsion     Creation
     ===============================================================*/
   -- vinsion@2026-06-02 新增参数：P_BUSINESS_CODE 业务单据号，为空全查询
   PROCEDURE SYNC_PAYMENT_CONFIRM(ERRBUF          OUT NOCOPY VARCHAR2,
                                  RETCODE         OUT NOCOPY VARCHAR2,
                                  P_BUSINESS_CODE IN VARCHAR2 DEFAULT NULL);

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
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF         OUT NOCOPY VARCHAR2,
                                    RETCODE        OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_APPLY_NUM    IN VARCHAR2 DEFAULT NULL);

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
     V1.2      2026-10-13   echizen_hua       恢复包头声明，修复立即并发程序启动报错
   ===============================================================*/
   PROCEDURE PROCESS_CREDIT_ZERO_PAYMENT(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
     Program Name:   PROCESS_CANCEL_INVOICE
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   处理 HEC 发票取消接口表数据，异步调用 EBS 标准 API 取消发票
     Parameters  :
                  out    ERRBUF          -- 并发程序错误信息
                  out    RETCODE         -- 并发程序返回状态，0成功，1警告，2错误
                  in     P_COMPANY_CODE  -- 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                  in     P_INVOICE_NUM   -- 发票号码，传入时只处理单张发票取消
     Return      :   无
     Description :   入口方法，转发调用 CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG.PROCESS_CANCEL_INVOICE
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
   ===============================================================*/
   PROCEDURE PROCESS_CANCEL_INVOICE(ERRBUF            OUT NOCOPY VARCHAR2,
                                    RETCODE           OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE    IN VARCHAR2 DEFAULT NULL,
                                    P_INVOICE_NUM     IN VARCHAR2 DEFAULT NULL,
                                    P_AUTO_UNAPPLY    IN VARCHAR2 DEFAULT 'Y',
                                    P_EMPLOYEE_NUMBER IN VARCHAR2 DEFAULT NULL);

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
   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF         OUT NOCOPY VARCHAR2,
                                  RETCODE        OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                  P_APPLY_NUM    IN VARCHAR2 DEFAULT NULL) IS
      -- 1. 阶段二：预付款核销业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.PROCESS_PREPAY_APPLY(ERRBUF         => ERRBUF,
                                                                RETCODE        => RETCODE,
                                                                P_COMPANY_CODE => P_COMPANY_CODE,
                                                                P_APPLY_NUM    => P_APPLY_NUM);
   END PROCESS_PREPAY_APPLY;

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
   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF                 OUT NOCOPY VARCHAR2,
                                    RETCODE                OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE         IN VARCHAR2 DEFAULT NULL,
                                    P_BATCH_NAME           IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME             IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL) IS
      -- 1. 阶段二：预付款发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.PROCESS_PREPAY_INVOICE(ERRBUF                 => ERRBUF,
                                                                    RETCODE                => RETCODE,
                                                                    P_COMPANY_CODE         => P_COMPANY_CODE,
                                                                    P_BATCH_NAME           => P_BATCH_NAME,
                                                                    P_EMS_NAME             => P_EMS_NAME,
                                                                    P_CHECK_REQUEST_NUMBER => P_CHECK_REQUEST_NUMBER);
   END PROCESS_PREPAY_INVOICE;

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
   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF         OUT NOCOPY VARCHAR2,
                                   RETCODE        OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                   P_BATCH_NAME   IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID     IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL) IS
      -- 1. 阶段二：应付发票相关逻辑已迁移到独立包，入口包仅做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.PROCESS_REIMB_INVOICE(ERRBUF         => ERRBUF,
                                                                  RETCODE        => RETCODE,
                                                                  P_COMPANY_CODE => P_COMPANY_CODE,
                                                                  P_BATCH_NAME   => P_BATCH_NAME,
                                                                  P_GROUP_ID     => P_GROUP_ID,
                                                                  P_INVOICE_NUM  => P_INVOICE_NUM);
   END PROCESS_REIMB_INVOICE;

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
   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF           OUT NOCOPY VARCHAR2,
                                      RETCODE          OUT NOCOPY VARCHAR2,
                                      P_COMPANY_CODE   IN VARCHAR2 DEFAULT NULL,
                                      P_INVOICE_NUM    IN VARCHAR2 DEFAULT NULL,
                                      P_USER           IN VARCHAR2 DEFAULT NULL,
                                      P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N',
                                      P_MAX_ROWS       IN NUMBER DEFAULT NULL) IS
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
   PROCEDURE PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF         OUT NOCOPY VARCHAR2,
                                         RETCODE        OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL,
                                         P_USER         IN VARCHAR2 DEFAULT NULL) IS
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
   PROCEDURE SYNC_PAYMENT_CONFIRM(ERRBUF          OUT NOCOPY VARCHAR2,
                                  RETCODE         OUT NOCOPY VARCHAR2,
                                  P_BUSINESS_CODE IN VARCHAR2 DEFAULT NULL) IS
      -- 1. 阶段二：付款确认业务流已迁移到独立包，入口包只做签名兼容转发。
   BEGIN
      CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.SYNC_PAYMENT_CONFIRM(ERRBUF          => ERRBUF,
                                                               RETCODE         => RETCODE,
                                                               P_BUSINESS_CODE => P_BUSINESS_CODE);
   END SYNC_PAYMENT_CONFIRM;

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
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF         OUT NOCOPY VARCHAR2,
                                    RETCODE        OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_APPLY_NUM    IN VARCHAR2 DEFAULT NULL) IS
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

   /*===============================================================
     Program Name:   PROCESS_CANCEL_INVOICE
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   处理 HEC 发票取消接口表数据，异步调用 EBS 标准 API 取消发票
     Parameters  :
                  out    ERRBUF          -- 并发程序错误信息
                  out    RETCODE         -- 并发程序返回状态，0成功，1警告，2错误
                  in     P_COMPANY_CODE  -- 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                  in     P_INVOICE_NUM   -- 发票号码，传入时只处理单张发票取消
     Return      :   无
     Description :   入口方法，采用动态调用解耦，避免未发布发票取消模块的环境门面包编译失效
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
     V1.1      2026-09-22   liguanghua        改为动态调用解耦，避免未安装取消模块时门面包编译报错
   ===============================================================*/
   PROCEDURE PROCESS_CANCEL_INVOICE(ERRBUF            OUT NOCOPY VARCHAR2,
                                    RETCODE           OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE    IN VARCHAR2 DEFAULT NULL,
                                    P_INVOICE_NUM     IN VARCHAR2 DEFAULT NULL,
                                    P_AUTO_UNAPPLY    IN VARCHAR2 DEFAULT 'Y',
                                    P_EMPLOYEE_NUMBER IN VARCHAR2 DEFAULT NULL) IS
   BEGIN
      -- 1. 采用动态调用解耦发票取消包依赖，在未安装该模块的环境保持门面包编译有效。
      EXECUTE IMMEDIATE 'BEGIN CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG.PROCESS_CANCEL_INVOICE(:1, :2, :3, :4, :5, :6); END;'
         USING OUT ERRBUF, OUT RETCODE, IN P_COMPANY_CODE, IN P_INVOICE_NUM, IN NVL(P_AUTO_UNAPPLY, 'Y'), IN P_EMPLOYEE_NUMBER;
   EXCEPTION
      -- 2. 捕获动态调用异常，若包未安装或执行出错返回明确提示。
      WHEN OTHERS THEN
         ERRBUF  := 'CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG 未安装或执行异常: ' || SQLERRM;
         RETCODE := '2';
   END PROCESS_CANCEL_INVOICE;

END CUX_PROCESS_DOC_HEC_PCK;
/
