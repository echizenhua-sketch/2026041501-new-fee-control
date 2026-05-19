CREATE OR REPLACE PACKAGE APPS.CUX_HEC_PROCESS_FACADE_PKG IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_HEC_PROCESS_FACADE_PKG
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   HEC 单据处理门面包，按业务域暴露调用入口。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created，作为后续拆包迁移的兼容入口
   *===============================================================*/

   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                   RETCODE      OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                   P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID   IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL);

   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                    P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME   IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL);

   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                  RETCODE      OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                  P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL);

   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF       OUT NOCOPY VARCHAR2,
                                      RETCODE      OUT NOCOPY VARCHAR2,
                                      P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                      P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                      P_USER        IN VARCHAR2 DEFAULT NULL,
                                      P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N');
END CUX_HEC_PROCESS_FACADE_PKG;
/

CREATE OR REPLACE PACKAGE BODY APPS.CUX_HEC_PROCESS_FACADE_PKG IS
   /*===============================================================
   * @Description 应付发票业务域入口，暂委托主包执行，后续可平滑迁移到独立业务包。
   * @Author echizen_hua
   * @Date 2026-05-09
   ===============================================================*/
   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                   RETCODE      OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                   P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID   IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL) IS
   BEGIN
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_REIMB_INVOICE start');
      CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(ERRBUF,
                                                    RETCODE,
                                                    P_COMPANY_CODE,
                                                    P_BATCH_NAME,
                                                    P_GROUP_ID,
                                                    P_INVOICE_NUM);
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_REIMB_INVOICE end，RETCODE=' || RETCODE);
   END PROCESS_REIMB_INVOICE;

   /*===============================================================
   * @Description 预付款发票业务域入口，暂委托主包执行，后续可平滑迁移到独立业务包。
   * @Author echizen_hua
   * @Date 2026-05-09
   ===============================================================*/
   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                    P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME   IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL) IS
   BEGIN
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_PREPAY_INVOICE start');
      CUX_PROCESS_DOC_HEC_PCK.PROCESS_PREPAY_INVOICE(ERRBUF,
                                                     RETCODE,
                                                     P_COMPANY_CODE,
                                                     P_BATCH_NAME,
                                                     P_EMS_NAME,
                                                     P_CHECK_REQUEST_NUMBER);
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_PREPAY_INVOICE end，RETCODE=' || RETCODE);
   END PROCESS_PREPAY_INVOICE;

   /*===============================================================
   * @Description 预付款核销业务域入口，暂委托主包执行，后续可平滑迁移到独立业务包。
   * @Author echizen_hua
   * @Date 2026-05-09
   ===============================================================*/
   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                  RETCODE      OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                  P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL) IS
   BEGIN
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_PREPAY_APPLY start');
      CUX_PROCESS_DOC_HEC_PCK.PROCESS_PREPAY_APPLY(ERRBUF,
                                                   RETCODE,
                                                   P_COMPANY_CODE,
                                                   P_APPLY_NUM);
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_PREPAY_APPLY end，RETCODE=' || RETCODE);
   END PROCESS_PREPAY_APPLY;

   /*===============================================================
   * @Description 付款计划业务域入口，暂委托主包执行，后续可平滑迁移到独立业务包。
   * @Author echizen_hua
   * @Date 2026-05-09
   ===============================================================*/
   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF       OUT NOCOPY VARCHAR2,
                                      RETCODE      OUT NOCOPY VARCHAR2,
                                      P_COMPANY_CODE IN NUMBER DEFAULT NULL,
                                      P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                      P_USER        IN VARCHAR2 DEFAULT NULL,
                                      P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N') IS
   BEGIN
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_PAYMENT_SCHEDULE start');
      CUX_PROCESS_DOC_HEC_PCK.PROCESS_PAYMENT_SCHEDULE(ERRBUF,
                                                       RETCODE,
                                                       P_COMPANY_CODE,
                                                       P_INVOICE_NUM,
                                                       P_USER,
                                                       P_ALLOW_FULL_RUN);
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_HEC_PROCESS_FACADE_PKG.PROCESS_PAYMENT_SCHEDULE end，RETCODE=' || RETCODE);
   END PROCESS_PAYMENT_SCHEDULE;
END CUX_HEC_PROCESS_FACADE_PKG;
/
