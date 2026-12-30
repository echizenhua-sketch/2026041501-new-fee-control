CREATE OR REPLACE PACKAGE "APPS"."CUX_AP_PUSHSCHE_2_HFM_PKG" IS

   /**************************************************************************
   REM Copyright (c) 2022 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : CUX_HW_CHANGEPCK_AUTO_PKG
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              :
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2022-11-22   ECHIZEN              First Version
   REM 1.1      2026-07-24   LIGUANGHUA           资金接口 ATTRIBUTE14/15 改取发票创建人姓名与工号
   REM 1.2      2026-08-27   ECHIZEN_HUA          GET_PLAN_ITEM_STR 支持预付款发票行与4类采购单据成本中心提取
    REM 1.3      2026-08-31   ECHIZEN_HUA          费控发票门禁：CPS 未全部 COMPLETED/SUCCESS 时禁止推资金，防止默认付款计划被过早支付
    REM 1.4      2026-09-23   ECHIZEN_HUA          放大 V_PLAN_ITEM_STR 至 VARCHAR2(32767)，防止多行发票计划占用串超长报错 ORA-06502
   REM 1.5      2026-09-29   LIGUANHUA            恢复费控冻结付款行门禁；推送时新增费控付款计划行级关联门禁，关联缺失回写推送失败原因
   REM 1.6      2026-12-30   LIGUANHUA            新增费控反冲发票门禁：刷新待推送时自动过滤并清理已反冲未推送行；推送时二次强拦截并回写清晰失败原因
   REM
   REM **************************************************************************/

   /* ===============================================================
   *    Program Name:   UPDATE_AP_PUSH_DATA
   *    Author      :
   *    Date        :   2022-11-22
   *    Purpose     :   刷新ap待推送付款计划
   *    PARAMETER   :   ITEM                           DESC
   
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2022-11-22   ECHIZEN            Creation
   *     V1.6     2026-12-30   LIGUANHUA          新增费控反冲发票门禁：刷新时自动过滤并清理已反冲的非已推送行
     ===============================================================*/
   PROCEDURE UPDATE_AP_PUSH_DATA(X_RETURN_STATUS       OUT VARCHAR2,
                                 X_RETURN_MSG          OUT VARCHAR2,
                                 X_MSG_COUNT           OUT NUMBER,
                                 P_ORG_ID              IN NUMBER,
                                 P_PREPARE_USER        IN VARCHAR2 DEFAULT NULL,
                                 P_INVOICE_NUMBER      IN VARCHAR2 DEFAULT NULL,
                                 P_VENDOR_NAME         IN VARCHAR2 DEFAULT NULL,
                                 P_SCHEDULE_PAY_DATE_F IN DATE DEFAULT NULL,
                                 P_SCHEDULE_PAY_DATE_E IN DATE DEFAULT NULL,
                                 P_GL_DATE_F           IN DATE DEFAULT NULL,
                                 P_GL_DATE_E           IN DATE DEFAULT NULL,
                                 P_COST_CENTER_F       IN VARCHAR2 DEFAULT NULL,
                                 P_COST_CENTER_E       IN VARCHAR2 DEFAULT NULL,
                                 P_PUSH_STATUS         IN VARCHAR2 DEFAULT NULL,
                                 P_REFRESH_OLD         IN VARCHAR2 DEFAULT NULL);

   /* ===============================================================
   *    Program Name:   PUSH_SCHEDULE_2_HFM
   *    Author      :
   *    Date        :   2022-11-22
   *    Purpose     :   推送付款计划到资金系统
   *    PARAMETER   :   ITEM                           DESC
   
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------

   *     V1.0     2022-11-22   ECHIZEN            Creation
     ===============================================================*/
   PROCEDURE PUSH_SCHEDULE_2_HFM(X_RETURN_STATUS OUT VARCHAR2,
                                 X_RETURN_MSG    OUT VARCHAR2,
                                 X_MSG_COUNT     OUT NUMBER,
                                 P_GROUP_ID      IN NUMBER);

   PROCEDURE GET_PLAN_ITEM_STR(P_INVOICE_ID     IN NUMBER,
                               P_PAYMENT_AMOUNT IN NUMBER,
                               X_PLAN_ITEM_STR  OUT VARCHAR2,
                               X_ERR_MSG        OUT VARCHAR2);
END CUX_AP_PUSHSCHE_2_HFM_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AP_PUSHSCHE_2_HFM_PKG" IS

   /**************************************************************************
   REM Copyright (c) 2022 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : CUX_AP_PUSHSCHE_2_HFM_PKG
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              :
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2023-02-15   ECHIZEN              First Version
   REM 1.1      2026-07-24   LIGUANGHUA           资金接口 ATTRIBUTE14/15 改取发票创建人姓名与工号
   REM 1.5      2026-09-29   LIGUANHUA            恢复费控冻结付款行门禁；推送时新增费控付款计划行级关联门禁，
   REM                                            关联缺失回写推送失败原因（调用 CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_SCHEDULE_LINK）
   REM 1.6      2026-12-30   LIGUANHUA            新增费控反冲发票门禁（调用 CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_CREDIT_REVERSAL）：
   REM                                            UPDATE_AP_PUSH_DATA 刷新时自动过滤并清理已反冲未推送行；
   REM                                            PUSH_SCHEDULE 推送时二次强拦截并回写清晰推送失败原因
   REM
   REM **************************************************************************/
   G_PKG_NAME  CONSTANT VARCHAR2(30) := 'CUX_AP_PUSHSCHE_2_HFM_PKG';
   G_MRP_DEBUG CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('MRP_DEBUG'), 'N'); --MRP：调试模型
   --G_DEBUG     CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'), 'N'); --FND：启用调试日志
   G_DEBUG     CONSTANT VARCHAR2(1) := 'Y';
   G_LOG_LEVEL CONSTANT NUMBER := FND_LOG.G_CURRENT_RUNTIME_LEVEL;
   -- FND global settings
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_USER_ID    CONSTANT NUMBER := FND_GLOBAL.USER_ID;
   G_LOGIN_ID   CONSTANT NUMBER := FND_GLOBAL.LOGIN_ID;
   --G_PGM_APP_ID CONSTANT NUMBER := FND_GLOBAL.PROG_APPL_ID;
   --G_PGM_ID     CONSTANT NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;

   G_LOG_ID CONSTANT NUMBER := CUX_TRACE_LOG_S.NEXTVAL;

   TYPE CUX_CASH_REC IS RECORD(
      BUSINESS_CASH VARCHAR2(100),
      CASH_NUMBER   VARCHAR2(100),
      AMOUNT        NUMBER);
   TYPE CUX_CASH_TBL IS TABLE OF CUX_CASH_REC;

   /*=============================================================================
   Procedure :  LOG
   Purpose : 日志信息
   ===============================================================================*/
   PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.LOG, P_MSG);
      IF G_DEBUG = 'Y' THEN
         DBMS_OUTPUT.PUT_LINE(P_MSG);
      END IF;
   END LOG_MSG;

   /*============================================================================
   Procedure :  OUTPUT
   Purpose : 输出信息
   ==============================================================================*/
   PROCEDURE OUT_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.OUTPUT, P_MSG);
   END OUT_MSG;

   /*============================================================================
   Procedure :  DEBUG
   Purpose : 调试输出
   ==============================================================================*/
   PROCEDURE DEBUG(LINE       IN VARCHAR2,
                   MSG_MODULE IN VARCHAR2 DEFAULT G_PKG_NAME,
                   MSG_LEVEL  IN NUMBER DEFAULT FND_LOG.LEVEL_STATEMENT) IS
   
      L_MSG_LEVEL  NUMBER;
      L_MSG_MODULE VARCHAR2(256);
      --L_BEG_END_SUFFIX VARCHAR2(15);

      L_ORG_CNT NUMBER;
      L_LINE    VARCHAR2(32767);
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

   /* ===============================================================
   *    Program Name:   PRINT_MESSAGESTACK
   *    Author      :
   *    Date        :   2022-11-22
   *    Purpose     :   this procedure is called from Match_RevenueCogs() to spit out
                        The contents of the message stack to the log file.
   *    PARAMETER   :   ITEM                           DESC
   
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     05/17/05     Bryan Kuntz      Created
     ===============================================================*/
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

   /* ===============================================================
   *    Program Name:   INSERT_NO_PUSH_DETAIL
   *    Author      :
   *    Date        :   2023-07-31
   *    Purpose     :   插入不需推送明细
   *    PARAMETER   :   ITEM                           DESC
   
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2023-07-31   ECHIZEN            Creation
     ===============================================================*/
   PROCEDURE INSERT_NO_PUSH_DETAIL(P_CUX_NO_PUSH_DETAIL IN OUT CUX_NO_PUSH_DETAIL%ROWTYPE) IS
      L_DETAIL_ID NUMBER;
   BEGIN
      SELECT CUX_NO_PUSH_DETAIL_S.NEXTVAL
        INTO P_CUX_NO_PUSH_DETAIL.DETAIL_ID
        FROM DUAL;
   
      P_CUX_NO_PUSH_DETAIL.CREATED_BY        := G_USER_ID;
      P_CUX_NO_PUSH_DETAIL.CREATION_DATE     := SYSDATE;

      P_CUX_NO_PUSH_DETAIL.LAST_UPDATE_DATE  := SYSDATE;
      P_CUX_NO_PUSH_DETAIL.LAST_UPDATE_LOGIN := G_LOGIN_ID;
      P_CUX_NO_PUSH_DETAIL.LAST_UPDATED_BY   := G_USER_ID;
   
      INSERT INTO CUX_NO_PUSH_DETAIL
      VALUES P_CUX_NO_PUSH_DETAIL;
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END INSERT_NO_PUSH_DETAIL;

   /* ===============================================================
   *    Program Name:   UPDATE_AP_PUSH_DATA
   *    Author      :
   *    Date        :   2022-11-22
   *    Purpose     :   刷新ap待推送付款计划
   *    PARAMETER   :   ITEM                           DESC
   
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2022-11-22   ECHIZEN            Creation
   *     V1.6     2026-12-30   LIGUANHUA          新增费控反冲发票门禁：刷新时自动过滤并清理已反冲的非已推送行
     ===============================================================*/
   PROCEDURE UPDATE_AP_PUSH_DATA(X_RETURN_STATUS       OUT VARCHAR2,
                                 X_RETURN_MSG          OUT VARCHAR2,
                                 X_MSG_COUNT           OUT NUMBER,
                                 P_ORG_ID              IN NUMBER,
                                 P_PREPARE_USER        IN VARCHAR2 DEFAULT NULL,
                                 P_INVOICE_NUMBER      IN VARCHAR2 DEFAULT NULL,
                                 P_VENDOR_NAME         IN VARCHAR2 DEFAULT NULL,
                                 P_SCHEDULE_PAY_DATE_F IN DATE DEFAULT NULL,
                                 P_SCHEDULE_PAY_DATE_E IN DATE DEFAULT NULL,
                                 P_GL_DATE_F           IN DATE DEFAULT NULL,
                                 P_GL_DATE_E           IN DATE DEFAULT NULL,
                                 P_COST_CENTER_F       IN VARCHAR2 DEFAULT NULL,
                                 P_COST_CENTER_E       IN VARCHAR2 DEFAULT NULL,
                                 P_PUSH_STATUS         IN VARCHAR2 DEFAULT NULL,
                                 P_REFRESH_OLD         IN VARCHAR2 DEFAULT NULL) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'UPDATE_AP_PUSH_DATA';
      L_SAVEPOINT VARCHAR2(25) := 'UPDATE_AP_PUSH_DATA';
   
      CURSOR CUR_SCHEDULE IS
         SELECT /*+PARALLEL(10)*/
          'AP' SYSTEM_SOURCE --来源系统代码
         ,
          APS.INVOICE_ID || '-' || APS.PAYMENT_NUM BILL_NUMBER --单据编号
         ,
          APS.INVOICE_ID,
          AIA.CREATED_BY,
          APS.PAYMENT_NUM,
          AIA.ATTRIBUTE13, --现金流量事业部
          AIA.ATTRIBUTE14, --现金流量项目
          APS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
          APS.ATTRIBUTE2 PLANNED_PAYMENT_ID, --付款计划行ID
          PV.VENDOR_ID,
          PV.VENDOR_NAME,
          PV.VENDOR_TYPE_LOOKUP_CODE,
          PV.SEGMENT1 VENDOR_NO,
          AIA.DOC_SEQUENCE_VALUE,
          AIA.INVOICE_NUM TRADE_CODE --来源单据编号
         ,
          NULL BIZ_TYPE --业务类型代码
         ,
          (SELECT XEP.FLEX_SEGMENT_VALUE
             FROM HR_OPERATING_UNITS     OOD,
                  GL_LEGAL_ENTITIES_BSVS XEP
            WHERE OOD.ORGANIZATION_ID = AIA.ORG_ID

              AND OOD.DEFAULT_LEGAL_CONTEXT_ID = XEP.LEGAL_ENTITY_ID
              AND ROWNUM = 1) COMPANY_CODE --机构代码
         ,
          AIA.ATTRIBUTE9 UNIT_CODE --部门代码
         ,
          AIA.ATTRIBUTE9， --mod by is_chenmanqiong 20190428 tb WT-3112
          NVL(AIA.ATTRIBUTE10, 'INTERFACE') PAYMENT_METHOD --付款方法
         ,
          TRIM(REPLACE(AIA.ATTRIBUTE4, '  ', '')) GATHER_ACCOUNT --收款账号 --modify by is_chenmanqiong 20180822 ERP-5016
         ,
          AIA.ATTRIBUTE1 GATHER_ACCOUNT_NAME --收款户名
         ,
          (SELECT EBA.BRANCH_NUMBER
             FROM CE_BANK_BRANCHES_V EBA
            WHERE EBA.BRANCH_PARTY_ID = AIA.ATTRIBUTE3
              AND ROWNUM = 1) GATHER_BRANCH_BANK_NUM --收款联行号
         ,
          (SELECT EBA.BANK_BRANCH_NAME
             FROM CE_BANK_BRANCHES_V EBA
            WHERE EBA.BRANCH_PARTY_ID = AIA.ATTRIBUTE3
              AND ROWNUM = 1) GATHER_BRANCH_BANK_NAME --收款分行名称
         ,
          NULL GATHER_BANK_NUM --收款银行编号
         ,
          (SELECT EBA.BANK_NAME
             FROM CE_BANKS_V EBA
            WHERE EBA.BANK_PARTY_ID = AIA.ATTRIBUTE2
              AND ROWNUM = 1) GATHER_BANK_NAME --收款银行名称
         ,
          AIA.ATTRIBUTE12 PROP_FLAG --公私标志
         ,
          '00' GATHER_BOOK_CARD --收款卡折标志
         ,
          DECODE(AIA.ATTRIBUTE10, 'CUTPAYMENT', '1', '0') PAYED_FLAG --付款标识
         ,
          DECODE(APS.PAYMENT_STATUS_FLAG, 'P', APS.AMOUNT_REMAINING, APS.GROSS_AMOUNT) AMOUNT --金额
         ,
          AIA.INVOICE_CURRENCY_CODE CURRENCY --币种
         ,
          AIA.DESCRIPTION SUMMARY --摘要
          -- APS.REMITTANCE_MESSAGE1 SUMMARY --摘要
         ,
          APS.DUE_DATE PLAN_PAYMEN_DATE --计划付款时间
         ,
          SYSDATE CREATION_DATE --创建日期
         ,
          SYSDATE LAST_UPDATE_DATE --最后更新日期
         ,
          '0' READ_FLAG --资金读取标志
         ,
          AIA.GL_DATE,
          NVL(APS.HOLD_FLAG, 'N') HOLD_FLAG,
          AIA.EXTERNAL_BANK_ACCOUNT_ID,
          NVL(APS.ATTRIBUTE1, 'N') PUSH_STATUS,
          APS.AMOUNT_REMAINING,
          AIA.ATTRIBUTE10,
          AIA.INVOICE_AMOUNT,
          AIA.PAYMENT_STATUS_FLAG,
          AIA.INVOICE_TYPE_LOOKUP_CODE
           FROM AP_INVOICES_ALL          AIA,
                AP_PAYMENT_SCHEDULES_ALL APS,
                PO_VENDORS               PV
          WHERE 1 = 1
               --AND AIA.PAYMENT_STATUS_FLAG <> 'Y'
            AND AIA.INVOICE_ID = APS.INVOICE_ID
            AND AIA.VENDOR_ID = PV.VENDOR_ID(+)
               --AND APS.DUE_DATE <= SYSDATE --小于等于系统日期
               --AND APS.HOLD_FLAG = 'N' --没暂挂
               --AND aps.payment_status_flag <> 'Y' --未付完
               --AND APS.AMOUNT_REMAINING > 0
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --付款方式为融信通的不传
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'DEDPAY' --抵冲货款付款方式的发票不传资金
               --AND NVL(AIA.ATTRIBUTE10, '@@') <> 'NOPAYMENT'

               --AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --未传输资金接口
            AND NOT EXISTS -- 费控发票门禁：若发票在费控付款计划接口表存在，但尚未全部重构成功(COMPLETED/SUCCESS)，则禁止推送到资金系统，防止默认付款计划被过早支付（V1.3 2026-08-31）
                  (SELECT 1
                     FROM CUX_PAYMENT_SCHEDULES CPS
                    WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
                      AND CPS.EXPENSE_DOC_NUM = AIA.INVOICE_NUM
                      AND NVL(CPS.INT_STATUS, '#') NOT IN ('COMPLETED', 'SUCCESS', 'S'))
            AND NOT EXISTS -- 费控冻结付款行门禁：若当前付款计划行对应的费控计划付款行为冻结状态(FROZEN_FLAG='Y')，禁止推送到资金系统（V1.5 2026-09-29 恢复 2026-09-16 版本）
                  (SELECT 1
                     FROM CUX_PAYMENT_SCHEDULES CPS
                    WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
                      AND CPS.EXPENSE_DOC_NUM = AIA.INVOICE_NUM
                      AND NVL(CPS.FROZEN_FLAG, 'N') = 'Y'
                      AND ((CPS.APS_PAYMENT_NUM IS NOT NULL
                            AND APS.PAYMENT_NUM = CPS.APS_PAYMENT_NUM)
                        OR (CPS.APS_PAYMENT_NUM IS NULL
                            AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
                             OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                             OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                             OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID
                             OR APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID)))))
            AND NOT EXISTS (SELECT 1
                   FROM AP_HOLDS_ALL AHA
                  WHERE AHA.RELEASE_LOOKUP_CODE IS NULL
                    AND AHA.INVOICE_ID = AIA.INVOICE_ID) --发票没被暂挂
               /*   AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                   AIA.INVOICE_AMOUNT,
                                                   AIA.PAYMENT_STATUS_FLAG,
                                                   AIA.INVOICE_TYPE_LOOKUP_CODE) IN
               ('APPROVED', 'UNPAID') --已验证、未付*/
            AND AIA.ORG_ID = P_ORG_ID
            AND EXISTS
          (SELECT 1
                   FROM FND_USER FU
                  WHERE 1 = 1
                    AND FU.USER_ID = AIA.CREATED_BY
                    AND FU.USER_NAME = NVL(P_PREPARE_USER, FU.USER_NAME))
               
               --AND PV.VENDOR_NAME = NVL(P_VENDOR_NAME, PV.VENDOR_NAME)
            AND NVL(APS.DUE_DATE, TRUNC(SYSDATE)) BETWEEN
                NVL(P_SCHEDULE_PAY_DATE_F, NVL(APS.DUE_DATE, TRUNC(SYSDATE))) AND
                NVL(P_SCHEDULE_PAY_DATE_E, NVL(APS.DUE_DATE + 1, SYSDATE + 1))
            AND AIA.GL_DATE BETWEEN NVL(P_GL_DATE_F, AIA.GL_DATE) AND
                NVL(P_GL_DATE_E, AIA.GL_DATE + 1)
               --AND AIA.INVOICE_NUM = NVL('B250201067', AIA.INVOICE_NUM)
            AND ((NVL(P_REFRESH_OLD, 'N') = 'N' AND AIA.CREATION_DATE >= DATE
                 '2023-01-01' AND AIA.INVOICE_NUM = NVL(P_INVOICE_NUMBER, AIA.INVOICE_NUM)) OR
                (NVL(P_REFRESH_OLD, 'N') = 'Y' AND AIA.INVOICE_NUM = P_INVOICE_NUMBER))
            AND NOT EXISTS
          (SELECT 1
                   FROM FND_LOOKUP_VALUES_VL FLV
                  WHERE 1 = 1
                    AND FLV.LOOKUP_TYPE = 'CUX_AP_SCHEDULE_2_HFM_EXC'
                    AND NVL(FLV.ENABLED_FLAG, 'N') <> 'N'
                    AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                        NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1)
                    AND FLV.MEANING = AIA.ORG_ID)
               /*  AND NOT EXISTS
               (SELECT 1
                        FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
                       WHERE 1 = 1
                         AND CAD.ORG_ID = AIA.ORG_ID
                         AND CAD.INVOICE_NUMBER = AIA.INVOICE_NUM
                         AND CAD.ATTRIBUTE5 = APS.PAYMENT_NUM
                         AND CAD.PUSH_STATUS = '已推送')*/
               
            AND ((NVL(P_REFRESH_OLD, 'N') = 'N' AND NOT EXISTS
                 (SELECT 1
                     FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
                    WHERE 1 = 1
                      AND CAD.ORG_ID = AIA.ORG_ID
                      AND CAD.INVOICE_NUMBER = AIA.INVOICE_NUM
                      AND CAD.ATTRIBUTE5 = APS.PAYMENT_NUM
                      AND CAD.PUSH_STATUS = '已推送')) OR
                NVL(P_REFRESH_OLD, 'N') = 'Y' AND AIA.INVOICE_NUM = P_INVOICE_NUMBER)
               
            AND ((NVL(P_REFRESH_OLD, 'N') = 'N' AND NOT EXISTS
                 (SELECT 1

                     FROM CUX_NO_PUSH_DETAIL CND
                    WHERE 1 = 1
                      AND CND.ORG_ID = AIA.ORG_ID
                      AND CND.INVOICE_ID = AIA.INVOICE_ID
                      AND CND.PAYMENT_NUM = APS.PAYMENT_NUM)) OR
                (NVL(P_REFRESH_OLD, 'N') = 'Y' AND AIA.INVOICE_NUM = P_INVOICE_NUMBER));
   
      TYPE L_CUR_SCHEDULE_TBL IS TABLE OF CUR_SCHEDULE%ROWTYPE INDEX BY BINARY_INTEGER;
      L_CUR_SCHEDULE L_CUR_SCHEDULE_TBL;
   
      L_CUX_AP_2_HFM_DETAILS CUX_AP_SCHEDULE_2_HFM_DETAILS%ROWTYPE;
      L_USER_NAME            VARCHAR2(2000);
      L_COUNTRY              VARCHAR2(250);
      L_DEPART_NO            VARCHAR2(250);
      L_FLAG                 NUMBER;
      L_PUSH_STATUS          VARCHAR2(25);
      L_TEMPLATE_ID          NUMBER;
      L_COUNT                NUMBER;
      L_APPROVAL_STATUS      VARCHAR2(25);
      L_PAYMENT_STATUS       VARCHAR2(25);
      L_REFUND_STATUS        VARCHAR2(25);
      L_INTERFACE_ID         NUMBER;
      L_CUX_NO_PUSH_DETAIL   CUX_NO_PUSH_DETAIL%ROWTYPE;
   
      L_RETURN_MSG       VARCHAR2(4000);
      L_PROCESS_GROUP_ID NUMBER;
      -- V1.6 2026-12-30 反冲发票门禁校验结果与命中的反冲单据信息
      L_CREDIT_CHECK       VARCHAR2(1);
      L_CREDIT_INVOICE_NUM VARCHAR2(100);
      L_CREDIT_STATUS      VARCHAR2(50);
   BEGIN
      --初始化处理方法返回状态
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
   
      SELECT CUX_UPDATE_AP_PUSH_DATA_S.NEXTVAL
        INTO L_PROCESS_GROUP_ID
        FROM DUAL;
   
      --打开游标，获取游标数据到变量中
      OPEN CUR_SCHEDULE;
      FETCH CUR_SCHEDULE BULK COLLECT
         INTO L_CUR_SCHEDULE;
   
      /* DELETE FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
      WHERE 1 = 1
        AND CAD.ORG_ID = P_ORG_ID
        AND CAD.PUSH_STATUS <> '已推送'
        AND CAD.VENDOR_NAME = NVL(P_VENDOR_NAME,CAD.VENDOR_NAME)
        AND CAD.INVOICE_NUMBER = NVL(P_INVOICE_NUMBER,CAD.INVOICE_NUMBER)
        AND NVL(CAD.ATTRIBUTE2,'***') = NVL(P_PREPARE_USER,NVL(CAD.ATTRIBUTE2,'***'))
         AND NVL(CAD.PAY_SCHEDULE_DATE, TRUNC(SYSDATE)) BETWEEN
               NVL(P_SCHEDULE_PAY_DATE_F, NVL(CAD.PAY_SCHEDULE_DATE, TRUNC(SYSDATE))) AND
               NVL(P_SCHEDULE_PAY_DATE_E,NVL(CAD.PAY_SCHEDULE_DATE + 1,SYSDATE + 1))
          AND CAD.GL_DATE BETWEEN NVL(P_GL_DATE_F,CAD.GL_DATE) AND NVL(P_GL_DATE_E,CAD.GL_DATE + 1);*/
   
      CUX_TRACE_PVT.INSERT_TRACE_LOG(P_PKG_NAME     => G_PKG_NAME,
                                     P_PREDURE_NAME => L_API_NAME,
                                     P_LOG_ID       => G_LOG_ID,
                                     P_ATTRIBUTE1   => P_ORG_ID || '-' || P_PREPARE_USER || '-' ||
                                                       P_INVOICE_NUMBER || '-' || P_VENDOR_NAME || '-' ||
                                                       P_SCHEDULE_PAY_DATE_F || '-' ||
                                                       P_SCHEDULE_PAY_DATE_E || '-' || P_GL_DATE_F || '-' ||
                                                       P_GL_DATE_E || '-' || P_COST_CENTER_F || '-' ||
                                                       P_COST_CENTER_E || '-' || P_PUSH_STATUS || '-' ||
                                                       P_REFRESH_OLD);
   
      FOR I IN 1 .. L_CUR_SCHEDULE.COUNT
      LOOP
         L_CUX_AP_2_HFM_DETAILS := NULL;

         L_CUX_NO_PUSH_DETAIL   := NULL;
         L_PUSH_STATUS          := NULL;
         L_TEMPLATE_ID          := NULL;
         L_INTERFACE_ID         := NULL;
         L_PAYMENT_STATUS       := NULL;
         L_REFUND_STATUS        := NULL;
      
         CUX_TRACE_PVT.INSERT_TRACE_LOG(P_PKG_NAME     => G_PKG_NAME,
                                        P_PREDURE_NAME => L_API_NAME,
                                        P_LOG_ID       => G_LOG_ID,
                                        P_ATTRIBUTE1   => L_CUR_SCHEDULE(I).BILL_NUMBER);
      
         --删除 未推送成功 数据
         BEGIN
            SELECT CAD.PUSH_STATUS,
                   CAD.TEMPLATE_ID
              INTO L_PUSH_STATUS,
                   L_TEMPLATE_ID
              FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
             WHERE 1 = 1
               AND CAD.ATTRIBUTE6 = L_CUR_SCHEDULE(I).INVOICE_ID
               AND CAD.ATTRIBUTE5 = L_CUR_SCHEDULE(I).PAYMENT_NUM
               AND CAD.ORG_ID = P_ORG_ID;
         EXCEPTION
            WHEN OTHERS THEN
               L_PUSH_STATUS := NULL;
         END;
      
         --判断是否在资金接口表中已存在
         BEGIN
            SELECT CI.INTERFACE_ID,
                   CI.PAYMENT_STATUS,
                   CI.REFUND_STATUS
              INTO L_INTERFACE_ID,
                   L_PAYMENT_STATUS,
                   L_REFUND_STATUS
              FROM (SELECT CII.*
                      FROM CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
                     WHERE 1 = 1
                          --AND (CII.PAYMENT_STATUS NOT IN ('00', 'PR', '3') AND CII.REFUND_STATUS NOT IN ('2')) --资金系统退回
                       AND CII.SYSTEM_SOURCE = 'AP'
                       AND SUBSTR(CII.BILL_NUMBER, 1, INSTR(CII.BILL_NUMBER, '-') - 1) = L_CUR_SCHEDULE(I)
                          .INVOICE_ID
                       AND SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1) = L_CUR_SCHEDULE(I)
                          .PAYMENT_NUM
                     ORDER BY CII.CREATION_DATE DESC) CI
             WHERE 1 = 1
               AND ROWNUM = 1;
         EXCEPTION
            WHEN OTHERS THEN
               L_INTERFACE_ID := NULL;
         END;
      
         IF L_PUSH_STATUS = '已推送' AND L_INTERFACE_ID IS NOT NULL AND
            (L_PAYMENT_STATUS NOT IN ('00', 'PR', '3') AND L_REFUND_STATUS NOT IN ('2')) THEN
            CONTINUE;
         ELSE
            IF L_PUSH_STATUS IS NULL AND L_CUR_SCHEDULE(I).AMOUNT_REMAINING <= 0 THEN
               CONTINUE;
            ELSIF L_PUSH_STATUS = '未推送' /*AND L_CUR_SCHEDULE(I)
                                                                                                                                                             .AMOUNT_REMAINING <= 0*/
             THEN
               L_CUX_NO_PUSH_DETAIL.ORG_ID           := P_ORG_ID;
               L_CUX_NO_PUSH_DETAIL.INVOICE_ID       := L_CUR_SCHEDULE(I).INVOICE_ID;
               L_CUX_NO_PUSH_DETAIL.PAYMENT_NUM      := L_CUR_SCHEDULE(I).PAYMENT_NUM;
               L_CUX_NO_PUSH_DETAIL.AMOUNT_REMAINING := L_CUR_SCHEDULE(I).AMOUNT_REMAINING;
            

               --INSERT_NO_PUSH_DETAIL(L_CUX_NO_PUSH_DETAIL);
            
               DELETE FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
                WHERE 1 = 1
                     --AND CAD.TEMPLATE_ID = L_TEMPLATE_ID;
                  AND CAD.ATTRIBUTE6 = L_CUR_SCHEDULE(I).INVOICE_ID
                  AND CAD.ATTRIBUTE5 = L_CUR_SCHEDULE(I).PAYMENT_NUM
                  AND CAD.ORG_ID = P_ORG_ID
                  AND CAD.PUSH_STATUS = '未推送';
            
               --CONTINUE;
            END IF;
         
            --ERP手工做单，后续在单据弹性域里维护“不需付款”标识，待推送页面对应单据（未推送状态）需要删除；
            IF (L_PUSH_STATUS IS NULL AND L_CUR_SCHEDULE(I).ATTRIBUTE10 = 'NOPAYMENT') OR
               (L_CUR_SCHEDULE(I)
               .PAYMENT_STATUS_FLAG = 'Y' AND L_CUR_SCHEDULE(I).ATTRIBUTE10 <> 'NOPAYMENT') THEN
               CONTINUE;
            ELSIF L_PUSH_STATUS = '未推送' AND L_CUR_SCHEDULE(I).ATTRIBUTE10 = 'NOPAYMENT' THEN
            
               L_CUX_NO_PUSH_DETAIL.ORG_ID      := P_ORG_ID;
               L_CUX_NO_PUSH_DETAIL.INVOICE_ID  := L_CUR_SCHEDULE(I).INVOICE_ID;
               L_CUX_NO_PUSH_DETAIL.PAYMENT_NUM := L_CUR_SCHEDULE(I).PAYMENT_NUM;
               L_CUX_NO_PUSH_DETAIL.ATTRIBUTE1  := L_CUR_SCHEDULE(I).ATTRIBUTE10;
            
               --INSERT_NO_PUSH_DETAIL(L_CUX_NO_PUSH_DETAIL);
            
               DELETE FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
                WHERE 1 = 1
                     --AND CAD.TEMPLATE_ID = L_TEMPLATE_ID;
                  AND CAD.ATTRIBUTE6 = L_CUR_SCHEDULE(I).INVOICE_ID
                  AND CAD.ATTRIBUTE5 = L_CUR_SCHEDULE(I).PAYMENT_NUM
                  AND CAD.ORG_ID = P_ORG_ID
                  AND CAD.PUSH_STATUS = '未推送';
            
               CONTINUE;
            END IF;
         
            --ERP单据操作了取消动作，待推送页面对应单据（未推送状态）需要删除；
            L_APPROVAL_STATUS := AP_INVOICES_PKG.GET_APPROVAL_STATUS(L_CUR_SCHEDULE(I).INVOICE_ID,
                                                                     L_CUR_SCHEDULE(I).INVOICE_AMOUNT,
                                                                     L_CUR_SCHEDULE(I)
                                                                     .PAYMENT_STATUS_FLAG,
                                                                     L_CUR_SCHEDULE(I)
                                                                     .INVOICE_TYPE_LOOKUP_CODE);
         
            IF L_APPROVAL_STATUS NOT IN ('APPROVED', 'UNPAID') AND L_PUSH_STATUS IS NULL THEN
               CONTINUE;
            ELSIF L_APPROVAL_STATUS = 'CANCELLED' AND L_PUSH_STATUS = '未推送' THEN
            
               L_CUX_NO_PUSH_DETAIL.ORG_ID      := P_ORG_ID;
               L_CUX_NO_PUSH_DETAIL.INVOICE_ID  := L_CUR_SCHEDULE(I).INVOICE_ID;
               L_CUX_NO_PUSH_DETAIL.PAYMENT_NUM := L_CUR_SCHEDULE(I).PAYMENT_NUM;
               L_CUX_NO_PUSH_DETAIL.ATTRIBUTE2  := L_APPROVAL_STATUS;
            
               --INSERT_NO_PUSH_DETAIL(L_CUX_NO_PUSH_DETAIL);
            

               DELETE FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
                WHERE 1 = 1
                     --AND CAD.TEMPLATE_ID = L_TEMPLATE_ID;
                  AND CAD.ATTRIBUTE6 = L_CUR_SCHEDULE(I).INVOICE_ID
                  AND CAD.ATTRIBUTE5 = L_CUR_SCHEDULE(I).PAYMENT_NUM
                  AND CAD.ORG_ID = P_ORG_ID
                  AND CAD.PUSH_STATUS = '未推送';
            
               CONTINUE;
            END IF;
         
            --推送到资金系统但被资金退回的单据
            /*            IF (L_PAYMENT_STATUS NOT IN ('00', 'PR', '3') OR L_REFUND_STATUS NOT IN ('2')) AND
               L_INTERFACE_ID IS NOT NULL THEN
               CONTINUE;
            END IF;*/
         
            IF (L_PAYMENT_STATUS IN ('00', 'PR', '3') OR L_REFUND_STATUS IN ('2')) AND
               L_INTERFACE_ID IS NOT NULL THEN
            
               L_CUX_NO_PUSH_DETAIL.ORG_ID      := P_ORG_ID;
               L_CUX_NO_PUSH_DETAIL.INVOICE_ID  := L_CUR_SCHEDULE(I).INVOICE_ID;
               L_CUX_NO_PUSH_DETAIL.PAYMENT_NUM := L_CUR_SCHEDULE(I).PAYMENT_NUM;
               L_CUX_NO_PUSH_DETAIL.ATTRIBUTE3  := L_PAYMENT_STATUS;
               L_CUX_NO_PUSH_DETAIL.ATTRIBUTE4  := L_REFUND_STATUS;
            
               --INSERT_NO_PUSH_DETAIL(L_CUX_NO_PUSH_DETAIL);
            
               DELETE FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
                WHERE 1 = 1
                     --AND CAD.TEMPLATE_ID = L_TEMPLATE_ID;
                  AND CAD.ATTRIBUTE6 = L_CUR_SCHEDULE(I).INVOICE_ID
                  AND CAD.ATTRIBUTE5 = L_CUR_SCHEDULE(I).PAYMENT_NUM
                  AND CAD.ORG_ID = P_ORG_ID;
            END IF;
         
            DELETE FROM CUX_AP_SCHEDULE_2_HFM_DETAILS CAD
             WHERE 1 = 1
                  --AND CAD.TEMPLATE_ID = L_TEMPLATE_ID;
               AND CAD.ATTRIBUTE6 = L_CUR_SCHEDULE(I).INVOICE_ID
               AND CAD.ATTRIBUTE5 = L_CUR_SCHEDULE(I).PAYMENT_NUM
               AND CAD.ORG_ID = P_ORG_ID
               AND CAD.PUSH_STATUS <> '已推送';

            -- 1.1 V1.6 2026-12-30 liguanhua 费控反冲发票门禁：
            --     刷新待推送清单时校验 CUX_REIMB_INVOICE_H(N_HEC/CREDIT) 是否存在未取消反冲发票；
            --     命中时上方已清理旧的未推送/推送失败行，此处跳过不再重新插入，并记录跟踪日志。
            L_CREDIT_CHECK := CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_CREDIT_REVERSAL(
                                 P_ORG_ID             => P_ORG_ID,
                                 P_INVOICE_NUM        => L_CUR_SCHEDULE(I).TRADE_CODE,
                                 X_CREDIT_INVOICE_NUM => L_CREDIT_INVOICE_NUM,
                                 X_CREDIT_STATUS      => L_CREDIT_STATUS);
            IF L_CREDIT_CHECK = 'N' THEN
               CUX_TRACE_PVT.INSERT_TRACE_LOG(
                  P_PKG_NAME     => G_PKG_NAME,
                  P_PREDURE_NAME => L_API_NAME,
                  P_LOG_ID       => G_LOG_ID,
                  P_ATTRIBUTE1   => '反冲发票门禁刷新过滤清理 ' || L_CUR_SCHEDULE(I).BILL_NUMBER || ' ' ||
                                    L_CUR_SCHEDULE(I).TRADE_CODE || ' 反冲票=' ||
                                    NVL(L_CREDIT_INVOICE_NUM, '<未知>') || ' 状态=' ||
                                    NVL(L_CREDIT_STATUS, '<未知>'));
               CONTINUE;
            END IF;
         END IF;
      
         /*   IF L_CUR_SCHEDULE(I).AMOUNT_REMAINING = 0 THEN
            CONTINUE;
         END IF;*/
      
         SELECT CUX_AP_SCHEDULE_2_HFM_DETAIL_S.NEXTVAL
           INTO L_CUX_AP_2_HFM_DETAILS.TEMPLATE_ID
           FROM DUAL;
      
         L_CUX_AP_2_HFM_DETAILS.INVOICE_NUMBER := L_CUR_SCHEDULE(I).TRADE_CODE;
         L_CUX_AP_2_HFM_DETAILS.PAY_AMOUNT     := L_CUR_SCHEDULE(I).AMOUNT;
         L_CUX_AP_2_HFM_DETAILS.VENDOR_ID      := L_CUR_SCHEDULE(I).VENDOR_ID;
         L_CUX_AP_2_HFM_DETAILS.VENDOR_NAME    := L_CUR_SCHEDULE(I).VENDOR_NAME;
         L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE1     := L_CUR_SCHEDULE(I).GL_DATE;
      
         SELECT COUNT(1)
           INTO L_FLAG
           FROM AP_PAYMENT_SCHEDULES_ALL T
          WHERE T.INVOICE_ID = L_CUR_SCHEDULE(I).INVOICE_ID
            AND T.PAYMENT_NUM = L_CUR_SCHEDULE(I).PAYMENT_NUM
            AND EXISTS (SELECT 1
                   FROM CUX_PAYMENT_SCHEDULES CPS
                  WHERE CPS.INTERFACE_ID = T.ATTRIBUTE4
                    AND CPS.ATTRIBUTE3 LIKE 'X%');
      

         --当收款户名为空时，相关收款人银行信息取供应商银行
         IF L_FLAG = 0 THEN
            IF L_CUR_SCHEDULE(I).GATHER_ACCOUNT_NAME IS NULL THEN
               BEGIN
                  SELECT TRIM(REPLACE(IEB.BANK_ACCOUNT_NUM, '  ', '')), --modify by is_chenmanqiong 20180822 ERP-5016
                         IEB.BANK_ACCOUNT_NAME,
                         CBB.BRANCH_NUMBER
                    INTO L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT --收款账号
                        ,
                         L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT_NAME --收款户名
                        ,
                         L_CUR_SCHEDULE(I).GATHER_BRANCH_BANK_NUM
                    FROM AP_SUPPLIERS            ASP,
                         IBY_EXT_BANK_ACCOUNTS   IEB,
                         IBY_EXTERNAL_PAYEES_ALL IEP,
                         IBY_PMT_INSTR_USES_ALL  USES,
                         CE_BANKS_V              CB,
                         CE_BANK_BRANCHES_V      CBB
                   WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                     AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                     AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                     AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                     AND IEP.PARTY_SITE_ID IS NULL
                     AND IEP.SUPPLIER_SITE_ID IS NULL
                     AND IEP.ORG_ID IS NULL
                     AND USES.START_DATE <= SYSDATE
                     AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                     AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                     AND IEB.BRANCH_ID = CBB.BRANCH_PARTY_ID
                     AND IEB.BANK_ID = CB.BANK_PARTY_ID
                     AND ASP.VENDOR_ID = L_CUR_SCHEDULE(I).VENDOR_ID;
               EXCEPTION
                  WHEN TOO_MANY_ROWS THEN
                     BEGIN
                        SELECT TRIM(REPLACE(IEB.BANK_ACCOUNT_NUM, '  ', '')), --modify by is_chenmanqiong 20180822 ERP-5016
                               IEB.BANK_ACCOUNT_NAME,
                               CBB.BRANCH_NUMBER
                          INTO L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT --收款账号
                              ,
                               L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT_NAME --收款户名
                              ,
                               L_CUR_SCHEDULE(I).GATHER_BRANCH_BANK_NUM
                          FROM AP_SUPPLIERS            ASP,
                               IBY_EXT_BANK_ACCOUNTS   IEB,
                               IBY_EXTERNAL_PAYEES_ALL IEP,
                               IBY_PMT_INSTR_USES_ALL  USES,
                               CE_BANKS_V              CB,
                               CE_BANK_BRANCHES_V      CBB
                         WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                           AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                           AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                           AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                           AND IEP.PARTY_SITE_ID IS NULL
                           AND IEP.SUPPLIER_SITE_ID IS NULL

                           AND IEP.ORG_ID IS NULL
                           AND USES.START_DATE <= SYSDATE
                           AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                           AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                           AND IEB.BRANCH_ID = CBB.BRANCH_PARTY_ID
                           AND IEB.BANK_ID = CB.BANK_PARTY_ID
                           AND ASP.VENDOR_ID = L_CUR_SCHEDULE(I).VENDOR_ID
                           AND IEB.EXT_BANK_ACCOUNT_ID = L_CUR_SCHEDULE(I).EXTERNAL_BANK_ACCOUNT_ID;
                     EXCEPTION
                        WHEN OTHERS THEN
                           --取不到默认供应商名称
                           SELECT ASP.VENDOR_NAME
                             INTO L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT_NAME
                             FROM AP_SUPPLIERS ASP
                            WHERE ASP.VENDOR_ID = L_CUR_SCHEDULE(I).VENDOR_ID;
                        
                           L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT := NULL; --收款账号
                     END;
                  WHEN OTHERS THEN
                     --取不到默认供应商名称
                     BEGIN
                        SELECT ASP.VENDOR_NAME
                          INTO L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT_NAME
                          FROM AP_SUPPLIERS ASP
                         WHERE ASP.VENDOR_ID = L_CUR_SCHEDULE(I).VENDOR_ID;
                     EXCEPTION
                        WHEN OTHERS THEN
                           L_RETURN_MSG := 'INVOICES_ID|VENDOR_ID[' || L_CUR_SCHEDULE(I).INVOICE_ID || '|' || L_CUR_SCHEDULE(I)
                                          .VENDOR_ID || ']供应商信息有误';
                           RAISE FND_API.G_EXC_ERROR;
                     END;
                  
                     L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT := NULL; --收款账号
               
               END;
            ELSE
               L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT := L_CUR_SCHEDULE(I).GATHER_ACCOUNT; --收款账号
            
               L_CUX_AP_2_HFM_DETAILS.RECEIPT_ACCOUNT_NAME := L_CUR_SCHEDULE(I).GATHER_ACCOUNT_NAME; --收款户名
            
            END IF;
         END IF;
      
         IF L_CUR_SCHEDULE(I).PROP_FLAG IS NULL THEN
            IF L_CUR_SCHEDULE(I).VENDOR_TYPE_LOOKUP_CODE = 'EMPLOYEE' THEN
               BEGIN
                  SELECT NVL(IEB.ATTRIBUTE1, '0')
                    INTO L_CUR_SCHEDULE(I).PROP_FLAG --公私标志
                    FROM AP_SUPPLIERS            ASP,
                         IBY_EXT_BANK_ACCOUNTS   IEB,
                         IBY_EXTERNAL_PAYEES_ALL IEP,
                         IBY_PMT_INSTR_USES_ALL  USES
                   WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                     AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                     AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                     AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                     AND IEP.PARTY_SITE_ID IS NULL
                     AND IEP.SUPPLIER_SITE_ID IS NULL
                     AND IEP.ORG_ID IS NULL
                     AND USES.START_DATE <= SYSDATE

                     AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                     AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                     AND ASP.VENDOR_ID = L_CUR_SCHEDULE(I).VENDOR_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     L_CUR_SCHEDULE(I).PROP_FLAG := '0'; --公私标志,0为对私标识
               END;
            ELSE
               BEGIN
                  SELECT NVL(IEB.ATTRIBUTE1, '1')
                    INTO L_CUR_SCHEDULE(I).PROP_FLAG --公私标志
                    FROM AP_SUPPLIERS            ASP,
                         IBY_EXT_BANK_ACCOUNTS   IEB,
                         IBY_EXTERNAL_PAYEES_ALL IEP,
                         IBY_PMT_INSTR_USES_ALL  USES
                   WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                     AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                     AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                     AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                     AND IEP.PARTY_SITE_ID IS NULL
                     AND IEP.SUPPLIER_SITE_ID IS NULL
                     AND IEP.ORG_ID IS NULL
                     AND USES.START_DATE <= SYSDATE
                     AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                     AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                     AND ASP.VENDOR_ID = L_CUR_SCHEDULE(I).VENDOR_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     L_CUR_SCHEDULE(I).PROP_FLAG := '1'; --公私标志,0为对公标识
               END;
            END IF;
         END IF;
      
         SELECT DECODE(L_CUR_SCHEDULE(I).PROP_FLAG, '1', '对公', '对私')
           INTO L_CUX_AP_2_HFM_DETAILS.PUB_PRI_FLAG
           FROM DUAL;
      
         L_CUX_AP_2_HFM_DETAILS.SUMMARY           := L_CUR_SCHEDULE(I).SUMMARY;
         L_CUX_AP_2_HFM_DETAILS.PAY_SCHEDULE_DATE := L_CUR_SCHEDULE(I).PLAN_PAYMEN_DATE;
         L_CUX_AP_2_HFM_DETAILS.DOC_NUMBER        := L_CUR_SCHEDULE(I).DOC_SEQUENCE_VALUE;
      
         BEGIN
            SELECT TRIM(FLV.DESCRIPTION)
              INTO L_CUR_SCHEDULE(I).UNIT_CODE
              FROM FND_LOOKUP_VALUES_VL FLV
             WHERE FLV.LOOKUP_TYPE = 'CUX_COST_CENTER_UPDATE'
               AND TO_CHAR(FLV.LOOKUP_CODE) = L_CUR_SCHEDULE(I).CREATED_BY
               AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE - 1) AND
                   NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1);
         
            L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE3 := L_CUR_SCHEDULE(I).UNIT_CODE;
         EXCEPTION
            WHEN OTHERS THEN
               NULL;
         END;
      
         BEGIN
            SELECT FFV.DESCRIPTION
              INTO L_CUX_AP_2_HFM_DETAILS.COST_CENTER
              FROM FND_FLEX_VALUES_VL  FFV,
                   FND_FLEX_VALUE_SETS FFVS
             WHERE FFV.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID
               AND FFVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
               AND (SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE - 1) AND
                   NVL(FFV.END_DATE_ACTIVE, SYSDATE + 1))
               AND FFV.FLEX_VALUE = L_CUR_SCHEDULE(I).UNIT_CODE;
         EXCEPTION

            WHEN OTHERS THEN
               L_CUX_AP_2_HFM_DETAILS.COST_CENTER := NULL;
         END;
      
         --获取银行所属国家
         BEGIN
            SELECT BN.COUNTRY
              INTO L_COUNTRY
              FROM BCDL_BANK_NUM@TO_HFM.AULDEY.COM BN
             WHERE BN.BANK_NUM = L_CUR_SCHEDULE(I).GATHER_BRANCH_BANK_NUM;
            --begin:add by cshenyang 20211118 添加报错消息
         EXCEPTION
            WHEN OTHERS THEN
               L_COUNTRY := NULL;
         END;
      
         IF L_CUR_SCHEDULE(I).UNIT_CODE IS NOT NULL THEN
            --不为空,检查部门代码是否有效
            BEGIN
               SELECT FFV.FLEX_VALUE
                 INTO L_DEPART_NO
                 FROM FND_FLEX_VALUES_VL  FFV,
                      FND_FLEX_VALUE_SETS FFVS
                WHERE FFV.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID
                  AND FFVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
                  AND FFV.STRUCTURED_HIERARCHY_LEVEL = 49 --一级
                  AND (SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE - 1) AND
                      NVL(FFV.END_DATE_ACTIVE, SYSDATE + 1))
                  AND TRIM(L_CUR_SCHEDULE(I).UNIT_CODE) LIKE FFV.FLEX_VALUE || '%';
            EXCEPTION
               WHEN OTHERS THEN
                  L_DEPART_NO := NULL;
            END;
         END IF;
      
         --获取资金有权限查询对应单据的用户
         BEGIN
            SELECT LISTAGG(TMP.USER_NAME, ',') WITHIN GROUP(ORDER BY TMP.USER_NAME)
              INTO L_USER_NAME
              FROM (SELECT CSV.USER_NAME
                      FROM CUX_HFM_SYS_CODE_V CSV
                     WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_CUTPAYMENT_103'
                       AND L_CUR_SCHEDULE(I).PAYMENT_METHOD = 'CUTPAYMENT'
                       AND L_CUR_SCHEDULE(I).COMPANY_CODE = 103
                       AND L_COUNTRY <> 'CHN'
                    UNION
                    SELECT CSV.USER_NAME
                      FROM CUX_HFM_SYS_CODE_V CSV
                     WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_CUTPAYMENT_100'
                       AND L_CUR_SCHEDULE(I).PAYMENT_METHOD = 'CUTPAYMENT'
                       AND L_CUR_SCHEDULE(I).COMPANY_CODE = 100
                       AND L_COUNTRY <> 'CHN'
                    UNION
                    SELECT CSV.USER_NAME
                      FROM CUX_HFM_SYS_CODE_V CSV
                     WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_100-103'
                       AND L_CUR_SCHEDULE(I).PAYMENT_METHOD <> 'CUTPAYMENT'
                       AND L_CUR_SCHEDULE(I).COMPANY_CODE IN (100, 103)
                       AND L_COUNTRY <> 'CHN'
                    UNION
                    SELECT CSV.USER_NAME
                      FROM CUX_HFM_SYS_CODE_V CSV
                     WHERE CSV.CODE = 'SUPPLY_CHAIN_FRONT'
                       AND L_CUR_SCHEDULE(I)
                          .UNIT_CODE IN (SELECT SCV.CODE_VALUE
                                           FROM SYS_CODES@TO_HFM.AULDEY.COM       SC,
                                                SYS_CODE_VALUES@TO_HFM.AULDEY.COM SCV
                                          WHERE SC.CODE_ID = SCV.CODE_ID

                                            AND SC.CODE = 'SUPPLY_CHAIN_FRONT_CENTER'
                                            AND SC.ENABLED_FLAG = 'Y'
                                            AND SCV.ENABLED_FLAG = 'Y')
                    UNION
                    SELECT CSV.USER_NAME
                      FROM CUX_HFM_SYS_CODE_V CSV
                     WHERE CSV.CODE = 'SUPPLY_CHAIN_BACKGROUND'
                       AND L_CUR_SCHEDULE(I)
                          .UNIT_CODE IN (SELECT SCV.CODE_VALUE
                                           FROM SYS_CODES@TO_HFM.AULDEY.COM       SC,
                                                SYS_CODE_VALUES@TO_HFM.AULDEY.COM SCV
                                          WHERE SC.CODE_ID = SCV.CODE_ID
                                            AND SC.CODE = 'SUPPLY_CHAIN_BACKGROUND_CENTER'
                                            AND SC.ENABLED_FLAG = 'Y'
                                            AND SCV.ENABLED_FLAG = 'Y')
                    UNION
                    SELECT SU.DESCRIPTION USER_NAME
                      FROM CP_ACCOUNT_RIGHT_BASE_INFO@TO_HFM.AULDEY.COM ARBI,
                           CP_ACCOUNT_RIGHT_UNIT_INFO@TO_HFM.AULDEY.COM ARUI,
                           SYS_USER@TO_HFM.AULDEY.COM                   SU
                     WHERE ARBI.BASE_ID = ARUI.BASE_ID
                       AND ARBI.USER_ID = SU.USER_ID
                       AND ARUI.UNIT_CODE = L_DEPART_NO
                       AND SU.END_DATE IS NULL
                       AND NOT EXISTS
                     (SELECT 1
                              FROM DUAL
                             WHERE L_COUNTRY <> 'CHN'
                               AND L_CUR_SCHEDULE(I).COMPANY_CODE IN (100, 103))) TMP;
         EXCEPTION
            WHEN OTHERS THEN
               L_USER_NAME := NULL;
         END;
      
         L_CUX_AP_2_HFM_DETAILS.HFM_RECEIPT_USER := L_USER_NAME;
         L_CUX_AP_2_HFM_DETAILS.PUSH_STATUS      := '未推送';
      
         L_CUX_AP_2_HFM_DETAILS.CREATION_DATE     := SYSDATE;
         L_CUX_AP_2_HFM_DETAILS.CREATED_BY        := G_USER_ID;
         L_CUX_AP_2_HFM_DETAILS.LAST_UPDATED_BY   := G_USER_ID;
         L_CUX_AP_2_HFM_DETAILS.LAST_UPDATE_DATE  := SYSDATE;
         L_CUX_AP_2_HFM_DETAILS.LAST_UPDATE_LOGIN := G_LOGIN_ID;
         L_CUX_AP_2_HFM_DETAILS.ORG_ID            := P_ORG_ID;
         L_CUX_AP_2_HFM_DETAILS.PROCESS_GROUP_ID  := L_PROCESS_GROUP_ID;
      
         --创建人
         BEGIN
            SELECT FU.USER_NAME
              INTO L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE2
              FROM FND_USER FU
             WHERE 1 = 1
               AND FU.USER_ID = L_CUR_SCHEDULE(I).CREATED_BY;
         EXCEPTION
            WHEN OTHERS THEN
               L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE2 := NULL;
         END;
      
         L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE4 := L_CUR_SCHEDULE(I).HOLD_FLAG;
         L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE5 := L_CUR_SCHEDULE(I).PAYMENT_NUM;
         L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE6 := L_CUR_SCHEDULE(I).INVOICE_ID;
      
         BEGIN
            SELECT TO_NUMBER(NVL(CPI.ATTRIBUTE8, '0'))
              INTO L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE7

              FROM CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CPI,
                   HR_OPERATING_UNITS                        HOU
             WHERE 1 = 1
               AND HOU.SHORT_CODE = CPI.COMPANY_CODE
               AND HOU.ORGANIZATION_ID = P_ORG_ID
               AND CPI.TRADE_CODE = L_CUR_SCHEDULE(I).TRADE_CODE
               AND CPI.PAYMENT_STATUS = '9';
         EXCEPTION
            WHEN OTHERS THEN
               L_CUX_AP_2_HFM_DETAILS.ATTRIBUTE7 := 0;
         END;
      
         L_CUX_AP_2_HFM_DETAILS.OBJECT_VERSION_NUMBER := 1;
      
         INSERT INTO CUX_AP_SCHEDULE_2_HFM_DETAILS
         VALUES L_CUX_AP_2_HFM_DETAILS;
      END LOOP;
   
      CLOSE CUR_SCHEDULE;
      COMMIT;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_RETURN_MSG);
         X_RETURN_MSG    := L_RETURN_MSG;
         --X_RETURN_MSG    := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
      
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_RETURN_MSG);
         X_RETURN_MSG    := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      WHEN OTHERS THEN
         ROLLBACK;
      
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_RETURN_MSG);
         X_RETURN_MSG    := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE ||
                            SQLERRM;
   END UPDATE_AP_PUSH_DATA;

   /*===============================================================
     Program Name:   GET_PLAN_ITEM_STR
     Author      :   ECHIZEN_HUA
     Created     :   2026-08-27
     Purpose     :   提取发票现金流计划占用串 PLAN_ITEM_STR
     Parameters  :
                  in     P_INVOICE_ID     -- AP 发票 ID
                  in     P_PAYMENT_AMOUNT -- 付款金额
                  out    X_PLAN_ITEM_STR  -- 现金流占用 JSON 字符串
                  out    X_ERR_MSG        -- 错误信息
     Return      :   无
     Description :   当发票头未维护现金流时，逐行提取发票行/接口行真实部门与费用编码，
                     匹配现金流项目与事业部，按金额分摊生成资金系统识别的占用串：
                     [{U:事业部, Y:现金流项目, A:分摊金额}]
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   -----------------------------------
     V1.0      2022-11-22   ECHIZEN           Creation
     V1.1      2026-08-27   ECHIZEN_HUA       支持预付款发票行与4类采购单据成本中心提取
   ===============================================================*/
   PROCEDURE GET_PLAN_ITEM_STR(P_INVOICE_ID     IN NUMBER,
                               P_PAYMENT_AMOUNT IN NUMBER,
                               X_PLAN_ITEM_STR  OUT VARCHAR2,
                               X_ERR_MSG        OUT VARCHAR2) IS
      V_CASH_TBL      CUX_CASH_TBL;
      V_COUNT         NUMBER := 0;
      V_SUM_AMOUNT    NUMBER := 0;
      V_CASH_NUMBER   VARCHAR2(100);
      V_BUSINESS_CASH VARCHAR2(100);
      V_ERROR_COUNT   NUMBER := 0;
      V_TAX_AMOUNT    NUMBER;

      -- 1. 游标定义：获取发票分摊明细及现金流提取维度
      CURSOR CUR_PLAN_ITEM IS
         -- 1.1 预付款发票分支：直接从发票行 AP_INVOICE_LINES_ALL 提取业务部门与费用编码（消除接口表关联笛卡尔积）
         SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
                NVL(AILA.ATTRIBUTE2, GCC.SEGMENT2) BUSINESS_SUBJECT,
                AIA.INVOICE_NUM,
                AIA.INVOICE_AMOUNT,
                AIA.INVOICE_ID,
                AILA.ATTRIBUTE1 HEC_EXPENSE_CODE,
                AIA.INVOICE_TYPE_LOOKUP_CODE,
                0 TAX_AMT,
                AILA.AMOUNT DIST_AMOUNT
           FROM AP_INVOICES_ALL      AIA,
                AP_INVOICE_LINES_ALL AILA,
                GL_CODE_COMBINATIONS GCC
          WHERE AIA.INVOICE_ID = AILA.INVOICE_ID
            AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX'
            AND GCC.SEGMENT3 <> '22210101'
            AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' -- 预付款发票
            AND AILA.AMOUNT <> 0
            AND AILA.DEFAULT_DIST_CCID = GCC.CODE_COMBINATION_ID
            AND AIA.INVOICE_ID = P_INVOICE_ID
         UNION ALL
         -- 1.2 非预付款应付发票分支：4类采购支付流程按应付发票接口行 CUX_REIMB_INVOICE_L 成本中心 SEGMENT2 更新
         SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
                CASE
                  WHEN CRIH.ATTRIBUTE1 IN (
                    '对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）',
                    '对公支付单-OEM采购流程(包括进口)',
                    '对公支付单-模具采购流程(包括进口)',
                    '对公支付单-推广物料采购流程'
                  ) THEN
                    NVL(CRIL.SEGMENT2, GCC.SEGMENT2) -- 4类采购单据优先取接口行成本中心 SEGMENT2
                  ELSE
                    GCC.SEGMENT2                     -- 其他常规单据保持原分配行部门
                END BUSINESS_SUBJECT,
                AIA.INVOICE_NUM,
                AIA.INVOICE_AMOUNT,
                AIA.INVOICE_ID,
                CRIL.ATTRIBUTE1 HEC_EXPENSE_CODE,
                AIA.INVOICE_TYPE_LOOKUP_CODE,
                SUM(ZL.TAX_AMT) TAX_AMT,
                SUM(AIDA.AMOUNT) DIST_AMOUNT
           FROM AP_INVOICES_ALL              AIA,
                AP_INVOICE_LINES_ALL         AILA,
                AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
                GL_CODE_COMBINATIONS         GCC,
                ZX_LINES                     ZL,
                CUX_REIMB_INVOICE_H          CRIH,
                CUX_REIMB_INVOICE_L          CRIL
          WHERE AIA.INVOICE_ID = AIDA.INVOICE_ID
            AND AIA.INVOICE_ID = AILA.INVOICE_ID
            AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX'
            AND GCC.SEGMENT3 <> '22210101'
            AND AIA.INVOICE_TYPE_LOOKUP_CODE <> 'PREPAYMENT' -- 非预付款发票
            AND AILA.AMOUNT <> 0
            AND AILA.LINE_TYPE_LOOKUP_CODE <> 'PREPAY'       -- 排除项目是预付款的
            AND AIDA.INVOICE_LINE_NUMBER = AILA.LINE_NUMBER
            AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
            AND AILA.INVOICE_ID = ZL.TRX_ID(+)
            AND AILA.LINE_NUMBER = ZL.TRX_LINE_ID(+)
            AND NVL(ZL.CANCEL_FLAG(+), 'N') = 'N'
            AND AIA.INVOICE_ID = P_INVOICE_ID
            -- 关联应付发票接口行与头表
            AND TO_CHAR(CRIL.INVOICE_INTERFACE_ID(+)) = AILA.ATTRIBUTE11
            AND TO_CHAR(CRIL.INVOICE_LINE_ID(+)) = AILA.ATTRIBUTE12
            AND CRIL.INVOICE_INTERFACE_ID = CRIH.INVOICE_INTERFACE_ID(+)
          GROUP BY GCC.SEGMENT3,
                   CASE
                     WHEN CRIH.ATTRIBUTE1 IN (
                       '对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）',
                       '对公支付单-OEM采购流程(包括进口)',
                       '对公支付单-模具采购流程(包括进口)',
                       '对公支付单-推广物料采购流程'
                     ) THEN
                       NVL(CRIL.SEGMENT2, GCC.SEGMENT2)
                     ELSE
                       GCC.SEGMENT2
                   END,
                   AIA.INVOICE_ID,
                   AIA.INVOICE_NUM,
                   AIA.INVOICE_AMOUNT,
                   CRIL.ATTRIBUTE1,
                   AIA.INVOICE_TYPE_LOOKUP_CODE;
   BEGIN
      V_CASH_TBL := CUX_CASH_TBL();

      -- 2. 遍历各行进行现金流与事业部映射计算
      FOR REC_PLAN_ITEM IN CUR_PLAN_ITEM
      LOOP
         -- 2.1 检验会计科目/费用类型与现金流项目关系是否有维护
         BEGIN
            IF REC_PLAN_ITEM.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND REC_PLAN_ITEM.HEC_EXPENSE_CODE IS NOT NULL THEN
               -- 预付款发票按：科目 + 费用编码 精确匹配
               SELECT CAC.CASH_NUMBER
                 INTO V_CASH_NUMBER
                 FROM CUX_ACCOUNT_CASH_RELATION CAC
                WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT
                  AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_PLAN_ITEM.HEC_EXPENSE_CODE);
            ELSIF REC_PLAN_ITEM.HEC_EXPENSE_CODE IS NOT NULL THEN
               -- 应付发票：优先按 科目 + 费用编码 匹配；未匹配时回退到纯科目
               BEGIN
                  SELECT CAC.CASH_NUMBER
                    INTO V_CASH_NUMBER
                    FROM CUX_ACCOUNT_CASH_RELATION CAC
                   WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT
                     AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_PLAN_ITEM.HEC_EXPENSE_CODE);
               EXCEPTION
                  WHEN NO_DATA_FOUND THEN
                     SELECT CAC.CASH_NUMBER
                       INTO V_CASH_NUMBER
                       FROM CUX_ACCOUNT_CASH_RELATION CAC
                      WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT
                        AND CAC.ATTRIBUTE1 IS NULL;
               END;
            ELSE
               -- 默认按会计科目匹配
               SELECT CAC.CASH_NUMBER
                 INTO V_CASH_NUMBER
                 FROM CUX_ACCOUNT_CASH_RELATION CAC
                WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT;
            END IF;
         EXCEPTION
            WHEN OTHERS THEN
               X_ERR_MSG     := X_ERR_MSG || '会计科目:' || REC_PLAN_ITEM.ACCOUNTING_SUBJECT ||
                                ',费用类型:' || NVL(REC_PLAN_ITEM.HEC_EXPENSE_CODE, '无') ||
                                '没有维护对应的现金流项目; ';
               V_ERROR_COUNT := V_ERROR_COUNT + 1;
         END;

         -- 2.2 检验COA事业部段与现金流项事业部关系是否有维护
         BEGIN
            SELECT CBC.BUSINESS_CASH
              INTO V_BUSINESS_CASH
              FROM CUX_BUSINESS_CASH_RELATION CBC
             WHERE CBC.BUSINESS_SUBJECT = REC_PLAN_ITEM.BUSINESS_SUBJECT;
         EXCEPTION
            WHEN OTHERS THEN
               X_ERR_MSG     := X_ERR_MSG || 'COA事业部:' || REC_PLAN_ITEM.BUSINESS_SUBJECT ||
                                '没有维护对应的现金流项事业部; ';
               V_ERROR_COUNT := V_ERROR_COUNT + 1;
         END;

         -- 2.3 计算发票中税科目是22210101对应的税额
         BEGIN
            SELECT NVL(SUM(AIDA.AMOUNT), 0)
              INTO V_TAX_AMOUNT
              FROM AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
                   GL_CODE_COMBINATIONS         GCC
             WHERE AIDA.LINE_TYPE_LOOKUP_CODE = 'ITEM'
               AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
               AND GCC.SEGMENT3 = '22210101'
               AND AIDA.INVOICE_ID = REC_PLAN_ITEM.INVOICE_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_TAX_AMOUNT := 0;
         END;

         -- 2.4 计算各行按比例分摊后的现金流金额
         V_COUNT := V_COUNT + 1;
         V_CASH_TBL.EXTEND;
         V_CASH_TBL(V_COUNT).BUSINESS_CASH := V_BUSINESS_CASH;
         V_CASH_TBL(V_COUNT).CASH_NUMBER := V_CASH_NUMBER;
         -- 现金流金额 S1 = 分配行金额 + 税详细信息税额
         V_CASH_TBL(V_COUNT).AMOUNT := REC_PLAN_ITEM.DIST_AMOUNT + NVL(REC_PLAN_ITEM.TAX_AMT, 0);
         -- 加上分配行项目的税额 V1, 再按比例 * 付款金额
         V_CASH_TBL(V_COUNT).AMOUNT := ROUND(((V_CASH_TBL(V_COUNT).AMOUNT +
                                               (V_CASH_TBL(V_COUNT).AMOUNT / (REC_PLAN_ITEM.INVOICE_AMOUNT -
                                                V_TAX_AMOUNT) * V_TAX_AMOUNT)) /
                                              REC_PLAN_ITEM.INVOICE_AMOUNT) * P_PAYMENT_AMOUNT,
                                              2);
         V_SUM_AMOUNT := V_SUM_AMOUNT + V_CASH_TBL(V_COUNT).AMOUNT;
      END LOOP;

      -- 2.5 最后一个消除尾差
      IF V_COUNT > 0 THEN
         V_CASH_TBL(V_COUNT).AMOUNT := V_CASH_TBL(V_COUNT).AMOUNT + (P_PAYMENT_AMOUNT - V_SUM_AMOUNT);
      END IF;

      -- 2.6 有错误抛出异常
      IF V_ERROR_COUNT > 0 THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      -- 3. 组装多段 JSON 占用串格式
      FOR I IN 1 .. V_CASH_TBL.COUNT
      LOOP
         IF I = 1 THEN
            X_PLAN_ITEM_STR := '{' || 'U:' || V_CASH_TBL(I).BUSINESS_CASH || ',Y:' || V_CASH_TBL(I)
                              .CASH_NUMBER || ',A:' || V_CASH_TBL(I).AMOUNT || '}';
         ELSE
            X_PLAN_ITEM_STR := X_PLAN_ITEM_STR || ',{' || 'U:' || V_CASH_TBL(I).BUSINESS_CASH ||
                               ',Y:' || V_CASH_TBL(I).CASH_NUMBER || ',A:' || V_CASH_TBL(I).AMOUNT || '}';
         END IF;
      END LOOP;

      IF X_PLAN_ITEM_STR IS NOT NULL THEN
         X_PLAN_ITEM_STR := '[' || X_PLAN_ITEM_STR || ']';
      END IF;

   EXCEPTION
      WHEN OTHERS THEN
         X_PLAN_ITEM_STR := NULL;
         X_ERR_MSG       := X_ERR_MSG || SQLERRM;
   END GET_PLAN_ITEM_STR;

   /*==================================================
   Procedure Name :
       push_schedule
   Description:
       付款计划推送
   Argument:
   History:
       1.00  2016-09-28  SIE          Creation
       1.01  2026-09-23  ECHIZEN_HUA  放大 V_PLAN_ITEM_STR 至 VARCHAR2(32767) 防 ORA-06502
       1.02  2026-09-29  LIGUANHUA    恢复费控冻结付款行门禁；新增费控付款计划行级关联门禁，关联缺失回写推送失败
       1.03  2026-12-30  LIGUANHUA    新增费控反冲发票门禁：推送前二次强拦截已反冲发票并回写清晰推送失败原因
   ==================================================*/
   PROCEDURE PUSH_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                           X_RETURN_MSG    OUT VARCHAR2,
                           P_GROUP_ID      IN NUMBER) IS
   
      V_INTERFACE_ID NUMBER;
      V_ERRCOUNT     NUMBER := 0;
      V_ERROR_MSG    VARCHAR2(1000);
      L_FLAG         NUMBER; --是否是事项申请单 --MOD BY IS_CHENMANQIONG 20190225 TB WT-229
      L_SAVE_POINT   VARCHAR2(250) := 'PUSH_SCHEDULE';
   
      --付款计划
      CURSOR CUR_SCHEDULE IS
         SELECT 'AP' SYSTEM_SOURCE --来源系统代码
               ,
                AIA.ORG_ID,
                APS.INVOICE_ID || '-' || APS.PAYMENT_NUM BILL_NUMBER --单据编号
               ,
                APS.INVOICE_ID,
                AIA.CREATED_BY,
                APS.PAYMENT_NUM,
                AIA.ATTRIBUTE13, --现金流量事业部
                AIA.ATTRIBUTE14, --现金流量项目
                APS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
                APS.ATTRIBUTE2 PLANNED_PAYMENT_ID, --付款计划行ID
                PV.VENDOR_NAME,
                PV.VENDOR_TYPE_LOOKUP_CODE,
                PV.SEGMENT1 VENDOR_NO,
                AIA.DOC_SEQUENCE_VALUE,
                AIA.INVOICE_NUM TRADE_CODE --来源单据编号
               ,
                NULL BIZ_TYPE --业务类型代码
               ,
                (SELECT XEP.FLEX_SEGMENT_VALUE
                   FROM HR_OPERATING_UNITS     OOD,
                        GL_LEGAL_ENTITIES_BSVS XEP
                  WHERE OOD.ORGANIZATION_ID = AIA.ORG_ID
                    AND OOD.DEFAULT_LEGAL_CONTEXT_ID = XEP.LEGAL_ENTITY_ID
                    AND ROWNUM = 1) COMPANY_CODE --机构代码
               ,
                AIA.ATTRIBUTE9 UNIT_CODE --部门代码
               ,
                AIA.ATTRIBUTE9， --mod by is_chenmanqiong 20190428 tb WT-3112
                NVL(AIA.ATTRIBUTE10, 'INTERFACE') PAYMENT_METHOD --付款方法
               ,
                REPLACE(AIA.ATTRIBUTE4, ' ', '') GATHER_ACCOUNT --收款账号 --modify by is_chenmanqiong 20180822 ERP-5016
               ,
                AIA.ATTRIBUTE1 GATHER_ACCOUNT_NAME --收款户名
               ,

                (SELECT EBA.BRANCH_NUMBER
                   FROM CE_BANK_BRANCHES_V EBA
                  WHERE EBA.BRANCH_PARTY_ID = AIA.ATTRIBUTE3
                    AND ROWNUM = 1) GATHER_BRANCH_BANK_NUM --收款联行号
               ,
                (SELECT EBA.BANK_BRANCH_NAME
                   FROM CE_BANK_BRANCHES_V EBA
                  WHERE EBA.BRANCH_PARTY_ID = AIA.ATTRIBUTE3
                    AND ROWNUM = 1) GATHER_BRANCH_BANK_NAME --收款分行名称
               ,
                NULL GATHER_BANK_NUM --收款银行编号
               ,
                (SELECT EBA.BANK_NAME
                   FROM CE_BANKS_V EBA
                  WHERE EBA.BANK_PARTY_ID = AIA.ATTRIBUTE2
                    AND ROWNUM = 1) GATHER_BANK_NAME --收款银行名称
               ,
                AIA.ATTRIBUTE12 PROP_FLAG --公私标志
               ,
                '00' GATHER_BOOK_CARD --收款卡折标志
               ,
                DECODE(AIA.ATTRIBUTE10, 'CUTPAYMENT', '1', '0') PAYED_FLAG --付款标识
               ,
                AIA.VENDOR_ID,
                DECODE(APS.PAYMENT_STATUS_FLAG, 'P', APS.AMOUNT_REMAINING, APS.GROSS_AMOUNT) AMOUNT --金额
               ,
                AIA.INVOICE_CURRENCY_CODE CURRENCY --币种
               ,
                NULL SUMMARY --摘要
                -- APS.REMITTANCE_MESSAGE1 SUMMARY --摘要
               ,
                APS.DUE_DATE PLAN_PAYMEN_DATE --计划付款时间
               ,
                SYSDATE CREATION_DATE --创建日期
               ,
                SYSDATE LAST_UPDATE_DATE --最后更新日期
               ,
                '0' READ_FLAG --资金读取标志
               ,
                APS.HOLD_FLAG,
                AIA.EXTERNAL_BANK_ACCOUNT_ID
           FROM AP_INVOICES_ALL          AIA,
                AP_PAYMENT_SCHEDULES_ALL APS,
                PO_VENDORS               PV
          WHERE 1 = 1
            AND AIA.INVOICE_ID = APS.INVOICE_ID
            AND AIA.VENDOR_ID = PV.VENDOR_ID(+)
            AND AIA.PAYMENT_STATUS_FLAG <> 'Y'
               --AND APS.DUE_DATE <= SYSDATE --小于等于系统日期
               --AND APS.HOLD_FLAG = 'N' --没暂挂
               --AND aps.payment_status_flag <> 'Y' --未付完
            AND APS.AMOUNT_REMAINING > 0
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --付款方式为融信通的不传
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'DEDPAY' --抵冲货款付款方式的发票不传资金
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'NOPAYMENT'
            AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --未传输资金接口
            AND NOT EXISTS -- 费控发票门禁：若发票在费控付款计划接口表存在，但尚未全部重构成功(COMPLETED/SUCCESS)，则禁止推送到资金系统，防止默认付款计划被过早支付（V1.3 2026-08-31）
                  (SELECT 1
                     FROM CUX_PAYMENT_SCHEDULES CPS
                    WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
                      AND CPS.EXPENSE_DOC_NUM = AIA.INVOICE_NUM
                      AND NVL(CPS.INT_STATUS, '#') NOT IN ('COMPLETED', 'SUCCESS', 'S'))
            AND NOT EXISTS -- 费控冻结付款行门禁：若当前付款计划行对应的费控计划付款行为冻结状态(FROZEN_FLAG='Y')，禁止推送到资金系统（V1.5 2026-09-29 恢复 2026-09-16 版本）
                  (SELECT 1
                     FROM CUX_PAYMENT_SCHEDULES CPS
                    WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
                      AND CPS.EXPENSE_DOC_NUM = AIA.INVOICE_NUM
                      AND NVL(CPS.FROZEN_FLAG, 'N') = 'Y'
                      AND ((CPS.APS_PAYMENT_NUM IS NOT NULL
                            AND APS.PAYMENT_NUM = CPS.APS_PAYMENT_NUM)
                        OR (CPS.APS_PAYMENT_NUM IS NULL
                            AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
                             OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                             OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                             OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID
                             OR APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID)))))
            AND NOT EXISTS (SELECT 1
                   FROM AP_HOLDS_ALL AHA
                  WHERE AHA.RELEASE_LOOKUP_CODE IS NULL
                    AND AHA.INVOICE_ID = AIA.INVOICE_ID) --发票没被暂挂
            AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                    AIA.INVOICE_AMOUNT,
                                                    AIA.PAYMENT_STATUS_FLAG,
                                                    AIA.INVOICE_TYPE_LOOKUP_CODE) IN

                ('APPROVED', 'UNPAID') --已验证、未付
               
               --AND AIA.INVOICE_ID = 947808
            AND EXISTS (SELECT 1
                   FROM CUX_SCHEDULE_2_HFM_DETAIL     CHD,
                        CUX_AP_SCHEDULE_2_HFM_DETAILS CAH
                  WHERE 1 = 1
                       --AND CHD.INVOICE_NUMBER = AIA.INVOICE_NUM
                       --and chd.line_num       = aps.payment_num
                    AND CHD.ROW_ID = CAH.ROWID
                    AND CAH.ATTRIBUTE6 = AIA.INVOICE_ID
                    AND CAH.ATTRIBUTE5 = APS.PAYMENT_NUM
                    AND CHD.ORG_ID = AIA.ORG_ID
                    AND CHD.GROUP_ID = P_GROUP_ID);
   
      V_VENDOR_NAME   VARCHAR2(400);
      -- 1.0 计划占用串局部变量放大至 32767 字符，防止分摊行过多时拼接溢出报错 ORA-06502
      V_PLAN_ITEM_STR VARCHAR2(32767);
      V_ERR_MSG       VARCHAR2(3000);
      V_SEP           VARCHAR2(20);
      V_LINE_STR      VARCHAR2(20000);
      V_PROP_FLAG     VARCHAR2(10);
      V_DEPART_NO     VARCHAR2(10);
      V_OU_NAME       VARCHAR2(100);
      L_DUMMY         NUMBER;
      --START ADD BY FENGWENXIONG@20210723
      L_COUNTRY            VARCHAR2(32);
      L_SUPPLY_CENTER_NAME VARCHAR2(240);
      L_USER_NAME          VARCHAR2(4000);
      --END ADD BY FENGWENXIONG@20210723
      L_PUSH_FLAG VARCHAR2(250);
      -- V1.5 2026-09-29 行级关联门禁校验结果（Y/W/N）
      L_LINK_CHECK VARCHAR2(1);
      -- V1.6 2026-12-30 反冲发票门禁校验结果（Y/N）与命中反冲单据信息
      L_CREDIT_CHECK       VARCHAR2(1);
      L_CREDIT_INVOICE_NUM VARCHAR2(100);
      L_CREDIT_STATUS      VARCHAR2(50);
   BEGIN
   
      X_RETURN_STATUS := 'S';
   
      --抓取收款计划插入资金系统接口表
      FOR REC_SCHEDULE IN CUR_SCHEDULE
      LOOP
         SAVEPOINT L_SAVE_POINT;
         L_PUSH_FLAG := '未推送';
         V_ERROR_MSG := NULL;
      
         IF REC_SCHEDULE.HOLD_FLAG = 'Y' THEN
            X_RETURN_STATUS := 'E';
            L_PUSH_FLAG     := '推送失败';
            V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                               REC_SCHEDULE.TRADE_CODE || ' 已经被暂挂，不能推送!';
            V_ERRCOUNT      := V_ERRCOUNT + 1;
            GOTO NEXT_LOOP;
         END IF;

         -- 0.1 V1.5 2026-09-29 liguanhua 费控付款计划行级关联门禁：
         --     费控发票付款计划行未关联到非冻结已完成的费控计划付款行时推送失败，原因回写推送工作台，
         --     财务补关联或维护快码 CUX_AP_SCHE_HFM_NOLINK_EXC（MEANING=发票号-期号）后可重推。
         L_LINK_CHECK := CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_SCHEDULE_LINK(P_INVOICE_NUM => REC_SCHEDULE.TRADE_CODE,
                                                                           P_PAYMENT_NUM => REC_SCHEDULE.PAYMENT_NUM,
                                                                           P_ATTRIBUTE2  => REC_SCHEDULE.PLANNED_PAYMENT_ID);
         CUX_TRACE_PVT.INSERT_TRACE_LOG(P_PKG_NAME     => G_PKG_NAME,
                                        P_PREDURE_NAME => 'PUSH_SCHEDULE',
                                        P_LOG_ID       => G_LOG_ID,
                                        P_ATTRIBUTE1   => '行级关联门禁 ' || REC_SCHEDULE.BILL_NUMBER || ' ' ||
                                                          REC_SCHEDULE.TRADE_CODE || ' ATTRIBUTE2=' ||
                                                          NVL(REC_SCHEDULE.PLANNED_PAYMENT_ID, '<空>') ||
                                                          ' 结果=' || L_LINK_CHECK);
         IF L_LINK_CHECK = 'N' THEN
            X_RETURN_STATUS := 'E';
            L_PUSH_FLAG     := '推送失败';
            V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                               REC_SCHEDULE.TRADE_CODE ||
                               ' 未关联费控计划付款行(或关联行冻结/未完成)，不能推送!请补关联或维护快码CUX_AP_SCHE_HFM_NOLINK_EXC放行';
            V_ERRCOUNT      := V_ERRCOUNT + 1;
            GOTO NEXT_LOOP;
         END IF;

         -- 0.2 V1.6 2026-12-30 liguanhua 费控反冲发票门禁（二次强拦截）：
         --     即使单据在反冲前已被刷新进待推送工作台，推送时再次实时校验接口表是否存在未取消反冲发票；
         --     命中时禁止推送资金并回写清晰失败原因至工作台明细表。
         L_CREDIT_CHECK := CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_CREDIT_REVERSAL(
                              P_ORG_ID             => REC_SCHEDULE.ORG_ID,
                              P_INVOICE_NUM        => REC_SCHEDULE.TRADE_CODE,
                              X_CREDIT_INVOICE_NUM => L_CREDIT_INVOICE_NUM,
                              X_CREDIT_STATUS      => L_CREDIT_STATUS);
         CUX_TRACE_PVT.INSERT_TRACE_LOG(
            P_PKG_NAME     => G_PKG_NAME,
            P_PREDURE_NAME => 'PUSH_SCHEDULE',
            P_LOG_ID       => G_LOG_ID,
            P_ATTRIBUTE1   => '反冲发票门禁 ' || REC_SCHEDULE.BILL_NUMBER || ' ' ||
                              REC_SCHEDULE.TRADE_CODE || ' 结果=' || L_CREDIT_CHECK ||
                              ' 反冲票=' || NVL(L_CREDIT_INVOICE_NUM, '<无>') ||
                              ' 状态=' || NVL(L_CREDIT_STATUS, '<无>'));
         IF L_CREDIT_CHECK = 'N' THEN
            X_RETURN_STATUS := 'E';
            L_PUSH_FLAG     := '推送失败';
            V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                               REC_SCHEDULE.TRADE_CODE || ' 在费控接口表存在有效反冲发票(' ||
                               NVL(L_CREDIT_INVOICE_NUM, '未知') || ',状态=' ||
                               NVL(L_CREDIT_STATUS, '未知') || ')，不允许推送资金付款!';
            V_ERRCOUNT      := V_ERRCOUNT + 1;
            GOTO NEXT_LOOP;
         END IF;
      
         BEGIN
            SELECT TRIM(FLV.DESCRIPTION)
              INTO REC_SCHEDULE.UNIT_CODE
              FROM FND_LOOKUP_VALUES_VL FLV
             WHERE FLV.LOOKUP_TYPE = 'CUX_COST_CENTER_UPDATE'
               AND TO_CHAR(FLV.LOOKUP_CODE) = REC_SCHEDULE.CREATED_BY
               AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE - 1) AND
                   NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1);
         EXCEPTION
            WHEN OTHERS THEN
               NULL;
         END;
      
         --add by sery 20161212 begin
         IF REC_SCHEDULE.UNIT_CODE IS NOT NULL THEN
            --不为空,检查部门代码是否有效
            BEGIN
               SELECT FFV.FLEX_VALUE
                 INTO V_DEPART_NO
                 FROM FND_FLEX_VALUES_VL  FFV,
                      FND_FLEX_VALUE_SETS FFVS
                WHERE FFV.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID
                  AND FFVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
                  AND FFV.STRUCTURED_HIERARCHY_LEVEL = 49 --一级
                  AND (SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE - 1) AND
                      NVL(FFV.END_DATE_ACTIVE, SYSDATE + 1))
                  AND TRIM(REC_SCHEDULE.UNIT_CODE) LIKE FFV.FLEX_VALUE || '%';

            EXCEPTION
               WHEN OTHERS THEN
                  X_RETURN_STATUS := 'E';
                  L_PUSH_FLAG     := '推送失败';
                  V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                                     REC_SCHEDULE.TRADE_CODE || '底层部门代码有误,不能获取到一级部门,传过来的部门代码是:' ||
                                     REC_SCHEDULE.UNIT_CODE;
                  V_ERRCOUNT      := V_ERRCOUNT + 1;
                  GOTO NEXT_LOOP;
            END;
         END IF;
      
         --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 START
         SELECT COUNT(1)
           INTO L_FLAG
           FROM AP_PAYMENT_SCHEDULES_ALL T
          WHERE T.INVOICE_ID = REC_SCHEDULE.INVOICE_ID
            AND T.PAYMENT_NUM = REC_SCHEDULE.PAYMENT_NUM
            AND EXISTS (SELECT 1
                   FROM CUX_PAYMENT_SCHEDULES CPS
                  WHERE CPS.INTERFACE_ID = T.ATTRIBUTE4
                    AND CPS.ATTRIBUTE3 LIKE 'X%');
      
         --当收款户名为空时，相关收款人银行信息取供应商银行
         IF L_FLAG = 0 THEN
            IF REC_SCHEDULE.GATHER_ACCOUNT_NAME IS NULL THEN
               BEGIN
                  SELECT REPLACE(IEB.BANK_ACCOUNT_NUM, ' ', ''), --modify by is_chenmanqiong 20180822 ERP-5016
                         IEB.BANK_ACCOUNT_NAME,
                         CBB.BRANCH_NUMBER,
                         CBB.BANK_BRANCH_NAME,
                         CB.BANK_NUMBER,
                         CB.BANK_NAME,
                         IEB.ATTRIBUTE1
                  
                    INTO REC_SCHEDULE.GATHER_ACCOUNT --收款账号
                        ,
                         REC_SCHEDULE.GATHER_ACCOUNT_NAME --收款户名
                        ,
                         REC_SCHEDULE.GATHER_BRANCH_BANK_NUM --收款联行号
                        ,
                         REC_SCHEDULE.GATHER_BRANCH_BANK_NAME --收款分行名称
                        ,
                         REC_SCHEDULE.GATHER_BANK_NUM --收款银行编号
                        ,
                         REC_SCHEDULE.GATHER_BANK_NAME --收款银行名称
                        ,
                         REC_SCHEDULE.PROP_FLAG --公私标志
                  
                    FROM AP_SUPPLIERS            ASP,
                         IBY_EXT_BANK_ACCOUNTS   IEB,
                         IBY_EXTERNAL_PAYEES_ALL IEP,
                         IBY_PMT_INSTR_USES_ALL  USES,
                         CE_BANKS_V              CB,
                         CE_BANK_BRANCHES_V      CBB
                   WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                     AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                     AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                     AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                     AND IEP.PARTY_SITE_ID IS NULL
                     AND IEP.SUPPLIER_SITE_ID IS NULL
                     AND IEP.ORG_ID IS NULL
                     AND USES.START_DATE <= SYSDATE
                     AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE

                     AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                     AND IEB.BRANCH_ID = CBB.BRANCH_PARTY_ID
                     AND IEB.BANK_ID = CB.BANK_PARTY_ID
                     AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
               EXCEPTION
                  WHEN TOO_MANY_ROWS THEN
                     BEGIN
                        SELECT REPLACE(IEB.BANK_ACCOUNT_NUM, ' ', ''), --modify by is_chenmanqiong 20180822 ERP-5016
                               IEB.BANK_ACCOUNT_NAME,
                               CBB.BRANCH_NUMBER,
                               CBB.BANK_BRANCH_NAME,
                               CB.BANK_NUMBER,
                               CB.BANK_NAME,
                               IEB.ATTRIBUTE1
                        
                          INTO REC_SCHEDULE.GATHER_ACCOUNT --收款账号
                              ,
                               REC_SCHEDULE.GATHER_ACCOUNT_NAME --收款户名
                              ,
                               REC_SCHEDULE.GATHER_BRANCH_BANK_NUM --收款联行号
                              ,
                               REC_SCHEDULE.GATHER_BRANCH_BANK_NAME --收款分行名称
                              ,
                               REC_SCHEDULE.GATHER_BANK_NUM --收款银行编号
                              ,
                               REC_SCHEDULE.GATHER_BANK_NAME --收款银行名称
                              ,
                               REC_SCHEDULE.PROP_FLAG --公私标志
                        
                          FROM AP_SUPPLIERS            ASP,
                               IBY_EXT_BANK_ACCOUNTS   IEB,
                               IBY_EXTERNAL_PAYEES_ALL IEP,
                               IBY_PMT_INSTR_USES_ALL  USES,
                               CE_BANKS_V              CB,
                               CE_BANK_BRANCHES_V      CBB
                         WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                           AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                           AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                           AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                           AND IEP.PARTY_SITE_ID IS NULL
                           AND IEP.SUPPLIER_SITE_ID IS NULL
                           AND IEP.ORG_ID IS NULL
                           AND USES.START_DATE <= SYSDATE
                           AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                           AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                           AND IEB.BRANCH_ID = CBB.BRANCH_PARTY_ID
                           AND IEB.BANK_ID = CB.BANK_PARTY_ID
                           AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID
                           AND IEB.EXT_BANK_ACCOUNT_ID = REC_SCHEDULE.EXTERNAL_BANK_ACCOUNT_ID;
                     EXCEPTION
                        WHEN OTHERS THEN
                           X_RETURN_STATUS := 'E';
                           L_PUSH_FLAG     := '推送失败';
                           V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||

                                              REC_SCHEDULE.TRADE_CODE || '银行账户信息为空，推送失败';
                           V_ERRCOUNT      := V_ERRCOUNT + 1;
                           GOTO NEXT_LOOP;
                     END;
                  WHEN OTHERS THEN
                     /*--取不到默认供应商名称
                     SELECT ASP.VENDOR_NAME
                       INTO REC_SCHEDULE.GATHER_ACCOUNT_NAME
                       FROM AP_SUPPLIERS ASP
                      WHERE ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
                     
                     REC_SCHEDULE.GATHER_ACCOUNT := NULL; --收款账号
                     --rec_schedule.gather_account_name     := ''; --收款户名
                     REC_SCHEDULE.GATHER_BRANCH_BANK_NUM  := NULL; --收款联行号
                     REC_SCHEDULE.GATHER_BRANCH_BANK_NAME := NULL; --收款分行名称
                     REC_SCHEDULE.GATHER_BANK_NUM         := NULL; --收款银行编号
                     REC_SCHEDULE.GATHER_BANK_NAME        := NULL; --收款银行名称
                     REC_SCHEDULE.PROP_FLAG               := NULL; --公私标志*/
                     X_RETURN_STATUS := 'E';
                     L_PUSH_FLAG     := '推送失败';
                     V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                                        REC_SCHEDULE.TRADE_CODE || '银行账户信息为空，推送失败';
                     V_ERRCOUNT      := V_ERRCOUNT + 1;
                     GOTO NEXT_LOOP;
               END;
            END IF;
         ELSE
            IF (REC_SCHEDULE.GATHER_ACCOUNT IS NULL) OR (REC_SCHEDULE.GATHER_ACCOUNT_NAME IS NULL) OR
               (REC_SCHEDULE.GATHER_BRANCH_BANK_NAME IS NULL) OR
               (REC_SCHEDULE.GATHER_BANK_NAME IS NULL) THEN
               X_RETURN_STATUS := 'E';
               L_PUSH_FLAG     := '推送失败';
               V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                                  REC_SCHEDULE.TRADE_CODE || '银行账户信息为空，推送失败';
               V_ERRCOUNT      := V_ERRCOUNT + 1;
               GOTO NEXT_LOOP;
            END IF;
         END IF;
         --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 END
      
         IF REC_SCHEDULE.PROP_FLAG IS NULL THEN
            IF REC_SCHEDULE.VENDOR_TYPE_LOOKUP_CODE = 'EMPLOYEE' THEN
               BEGIN
                  SELECT NVL(IEB.ATTRIBUTE1, '0')
                    INTO REC_SCHEDULE.PROP_FLAG --公私标志
                    FROM AP_SUPPLIERS            ASP,
                         IBY_EXT_BANK_ACCOUNTS   IEB,
                         IBY_EXTERNAL_PAYEES_ALL IEP,
                         IBY_PMT_INSTR_USES_ALL  USES
                   WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                     AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                     AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                     AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                     AND IEP.PARTY_SITE_ID IS NULL
                     AND IEP.SUPPLIER_SITE_ID IS NULL

                     AND IEP.ORG_ID IS NULL
                     AND USES.START_DATE <= SYSDATE
                     AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                     AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                     AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     REC_SCHEDULE.PROP_FLAG := '0'; --公私标志,0为对私标识
               END;
            ELSE
               BEGIN
                  SELECT NVL(IEB.ATTRIBUTE1, '1')
                    INTO REC_SCHEDULE.PROP_FLAG --公私标志
                    FROM AP_SUPPLIERS            ASP,
                         IBY_EXT_BANK_ACCOUNTS   IEB,
                         IBY_EXTERNAL_PAYEES_ALL IEP,
                         IBY_PMT_INSTR_USES_ALL  USES
                   WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
                     AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                     AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
                     AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
                     AND IEP.PARTY_SITE_ID IS NULL
                     AND IEP.SUPPLIER_SITE_ID IS NULL
                     AND IEP.ORG_ID IS NULL
                     AND USES.START_DATE <= SYSDATE
                     AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
                     AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
                     AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     REC_SCHEDULE.PROP_FLAG := '1'; --公私标志,0为对公标识
               END;
            END IF;
         END IF;
      
         --收款账号为空传0
         IF REC_SCHEDULE.GATHER_ACCOUNT IS NULL THEN
            REC_SCHEDULE.GATHER_ACCOUNT := '0';
         END IF;
      
         --收款联行号为空传12个0
         IF REC_SCHEDULE.GATHER_BRANCH_BANK_NUM IS NULL THEN
            REC_SCHEDULE.GATHER_BRANCH_BANK_NUM := '000000000000';
         END IF;
      
         BEGIN
            V_INTERFACE_ID := CP_PAYMENT_IN_INTERFACE_S.NEXTVAL;
            --获取计划占用串
            IF (REC_SCHEDULE.ATTRIBUTE13 IS NOT NULL AND REC_SCHEDULE.ATTRIBUTE14 IS NOT NULL) THEN
               V_PLAN_ITEM_STR := '[{' || 'U:' || REC_SCHEDULE.ATTRIBUTE13 || ',Y:' ||
                                  REC_SCHEDULE.ATTRIBUTE14 || ',A:' || REC_SCHEDULE.AMOUNT || '}]';
            ELSE
               GET_PLAN_ITEM_STR(REC_SCHEDULE.INVOICE_ID,
                                 REC_SCHEDULE.AMOUNT,
                                 V_PLAN_ITEM_STR,
                                 V_ERR_MSG);
            END IF;
         
            IF V_PLAN_ITEM_STR IS NULL THEN
               X_RETURN_STATUS := 'E';
               L_PUSH_FLAG     := '推送失败';
               V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                                  REC_SCHEDULE.TRADE_CODE || '计划占用串获取失败,原因：' || V_ERR_MSG;
            
               V_ERRCOUNT := V_ERRCOUNT + 1;
               GOTO NEXT_LOOP;
            END IF;
         

            --add by fengwenxiong@20210723 增加资金接收人
            --获取银行所属国家
            BEGIN
               SELECT BN.COUNTRY
                 INTO L_COUNTRY
                 FROM BCDL_BANK_NUM@TO_HFM.AULDEY.COM BN
                WHERE BN.BANK_NUM = REC_SCHEDULE.GATHER_BRANCH_BANK_NUM;
               --begin:add by cshenyang 20211118 添加报错消息
            EXCEPTION
               WHEN OTHERS THEN
                  X_RETURN_STATUS := 'E';
                  L_PUSH_FLAG     := '推送失败';
                  V_ERROR_MSG     := '未在资金找到收款方银行【' || REC_SCHEDULE.GATHER_BRANCH_BANK_NUM || '】';
                  V_ERRCOUNT      := V_ERRCOUNT + 1;
                  GOTO NEXT_LOOP;
            END;
            --end:add by cshenyang
         
            --获取资金有权限查询对应单据的用户
            BEGIN
               SELECT LISTAGG(TMP.USER_NAME, ',') WITHIN GROUP(ORDER BY TMP.USER_NAME)
                 INTO L_USER_NAME
                 FROM (SELECT CSV.USER_NAME
                         FROM CUX_HFM_SYS_CODE_V CSV
                        WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_CUTPAYMENT_103'
                          AND REC_SCHEDULE.PAYMENT_METHOD = 'CUTPAYMENT'
                          AND REC_SCHEDULE.COMPANY_CODE = 103
                          AND L_COUNTRY <> 'CHN'
                       UNION
                       SELECT CSV.USER_NAME
                         FROM CUX_HFM_SYS_CODE_V CSV
                        WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_CUTPAYMENT_100'
                          AND REC_SCHEDULE.PAYMENT_METHOD = 'CUTPAYMENT'
                          AND REC_SCHEDULE.COMPANY_CODE = 100
                          AND L_COUNTRY <> 'CHN'
                       UNION
                       SELECT CSV.USER_NAME
                         FROM CUX_HFM_SYS_CODE_V CSV
                        WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_100-103'
                          AND REC_SCHEDULE.PAYMENT_METHOD <> 'CUTPAYMENT'
                          AND REC_SCHEDULE.COMPANY_CODE IN (100, 103)
                          AND L_COUNTRY <> 'CHN'
                       UNION
                       SELECT CSV.USER_NAME
                         FROM CUX_HFM_SYS_CODE_V CSV
                        WHERE CSV.CODE = 'SUPPLY_CHAIN_FRONT'
                          AND REC_SCHEDULE.UNIT_CODE IN
                              (SELECT SCV.CODE_VALUE
                                 FROM SYS_CODES@TO_HFM.AULDEY.COM       SC,
                                      SYS_CODE_VALUES@TO_HFM.AULDEY.COM SCV
                                WHERE SC.CODE_ID = SCV.CODE_ID
                                  AND SC.CODE = 'SUPPLY_CHAIN_FRONT_CENTER'
                                  AND SC.ENABLED_FLAG = 'Y'
                                  AND SCV.ENABLED_FLAG = 'Y')
                       UNION
                       SELECT CSV.USER_NAME
                         FROM CUX_HFM_SYS_CODE_V CSV
                        WHERE CSV.CODE = 'SUPPLY_CHAIN_BACKGROUND'
                          AND REC_SCHEDULE.UNIT_CODE IN
                              (SELECT SCV.CODE_VALUE

                                 FROM SYS_CODES@TO_HFM.AULDEY.COM       SC,
                                      SYS_CODE_VALUES@TO_HFM.AULDEY.COM SCV
                                WHERE SC.CODE_ID = SCV.CODE_ID
                                  AND SC.CODE = 'SUPPLY_CHAIN_BACKGROUND_CENTER'
                                  AND SC.ENABLED_FLAG = 'Y'
                                  AND SCV.ENABLED_FLAG = 'Y')
                       UNION
                       SELECT SU.DESCRIPTION USER_NAME
                         FROM CP_ACCOUNT_RIGHT_BASE_INFO@TO_HFM.AULDEY.COM ARBI,
                              CP_ACCOUNT_RIGHT_UNIT_INFO@TO_HFM.AULDEY.COM ARUI,
                              SYS_USER@TO_HFM.AULDEY.COM                   SU
                        WHERE ARBI.BASE_ID = ARUI.BASE_ID
                          AND ARBI.USER_ID = SU.USER_ID
                          AND ARUI.UNIT_CODE = V_DEPART_NO
                          AND SU.END_DATE IS NULL
                          AND NOT EXISTS
                        (SELECT 1
                                 FROM DUAL
                                WHERE L_COUNTRY <> 'CHN'
                                  AND REC_SCHEDULE.COMPANY_CODE IN (100, 103))) TMP;
            EXCEPTION
               WHEN OTHERS THEN
                  X_RETURN_STATUS := 'E';
                  L_PUSH_FLAG     := '推送失败';
                  L_USER_NAME     := '资金未配置对应的接收人，请到资金给对应人员分配成本中心权限!';
            END;
         
            --查询成本中心名称
            BEGIN
               SELECT FFV.DESCRIPTION
                 INTO L_SUPPLY_CENTER_NAME
                 FROM FND_FLEX_VALUES_VL  FFV,
                      FND_FLEX_VALUE_SETS FFVS
                WHERE FFV.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID
                  AND FFVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
                  AND (SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE - 1) AND
                      NVL(FFV.END_DATE_ACTIVE, SYSDATE + 1))
                  AND FFV.FLEX_VALUE = REC_SCHEDULE.UNIT_CODE;
            EXCEPTION
               WHEN OTHERS THEN
                  X_RETURN_STATUS := 'E';
                  L_PUSH_FLAG     := '推送失败';
                  V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                                     REC_SCHEDULE.TRADE_CODE || '未查询到对应的成本中心名称';
                  V_ERRCOUNT      := V_ERRCOUNT + 1;
                  ROLLBACK;
                  GOTO NEXT_LOOP;
            END;
            --end add by fengwenxiong@20210723
         
            INSERT INTO CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM
               (INTERFACE_ID,
                SYSTEM_SOURCE,
                BILL_NUMBER,
                TRADE_CODE,
                BIZ_TYPE,
                COMPANY_CODE,
                PAYMENT_METHOD,
                GATHER_ACCOUNT,
                GATHER_ACCOUNT_NAME,
                GATHER_BRANCH_BANK_NUM,
                GATHER_BRANCH_BANK_NAME,
                GATHER_BANK_NUM,
                GATHER_BANK_NAME,
                PROP_FLAG,

                GATHER_BOOK_CARD,
                PAYED_FLAG,
                AMOUNT,
                CURRENCY,
                SUMMARY,
                PLAN_PAYMEN_DATE,
                CREATION_DATE,
                LAST_UPDATE_DATE,
                UNIT_CODE,
                PLAN_ITEM_STR,
                ERP_OP_FLAG,
                ATTRIBUTE1,
                ATTRIBUTE2,
                ATTRIBUTE4,
                ATTRIBUTE5,
                ATTRIBUTE17, --mod by is_chenmanqiong 20190428 tb WT-3112
                /*JIRA ERPPLAN-202 START*/
                /*记录创建人字段：ATTRIBUTE14=姓名，ATTRIBUTE15=工号*/
                /*V1.1 2026-07-24：由并发运行用户 G_USER_ID 改为发票创建人 REC_SCHEDULE.CREATED_BY*/
                ATTRIBUTE14, --发票创建人姓名
                ATTRIBUTE15 --发票创建人工号
                /*JIRA ERPPLAN-202 END*/)
            VALUES
               (V_INTERFACE_ID,
                REC_SCHEDULE.SYSTEM_SOURCE,
                REC_SCHEDULE.BILL_NUMBER,
                REC_SCHEDULE.TRADE_CODE,
                REC_SCHEDULE.BIZ_TYPE,
                REC_SCHEDULE.COMPANY_CODE,
                REC_SCHEDULE.PAYMENT_METHOD,
                REPLACE(REC_SCHEDULE.GATHER_ACCOUNT, '  ', ''), --mod by is_chenmanqiong 20190404 TB WT-2220
                REC_SCHEDULE.GATHER_ACCOUNT_NAME,
                REC_SCHEDULE.GATHER_BRANCH_BANK_NUM,
                REC_SCHEDULE.GATHER_BRANCH_BANK_NAME,
                REC_SCHEDULE.GATHER_BANK_NUM,
                REC_SCHEDULE.GATHER_BANK_NAME,
                REC_SCHEDULE.PROP_FLAG,
                REC_SCHEDULE.GATHER_BOOK_CARD,
                REC_SCHEDULE.PAYED_FLAG,
                REC_SCHEDULE.AMOUNT,
                REC_SCHEDULE.CURRENCY,
                REC_SCHEDULE.SUMMARY,
                REC_SCHEDULE.PLAN_PAYMEN_DATE,
                REC_SCHEDULE.CREATION_DATE,
                REC_SCHEDULE.LAST_UPDATE_DATE,
                REC_SCHEDULE.UNIT_CODE,
                V_PLAN_ITEM_STR,
                'N',
                REC_SCHEDULE.PLANNED_PAYMENT_ID,
                REC_SCHEDULE.REQUEST_NO,
                V_DEPART_NO,
                REC_SCHEDULE.VENDOR_NAME,
                REC_SCHEDULE.ATTRIBUTE9, --mod by is_chenmanqiong 20190428 tb WT-3112
                /*JIRA ERPPLAN-202 START*/
                /*发票创建人姓名 / 工号（AP_INVOICES_ALL.CREATED_BY -> FND_USER -> PER_ALL_PEOPLE_F）*/
                (SELECT PAPF.LAST_NAME
                   FROM PER_ALL_PEOPLE_F PAPF,
                        FND_USER         FU
                  WHERE PAPF.PERSON_ID = FU.EMPLOYEE_ID
                    AND SYSDATE BETWEEN NVL(PAPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                        NVL(PAPF.EFFECTIVE_END_DATE, SYSDATE + 1)
                    AND FU.USER_ID = REC_SCHEDULE.CREATED_BY),
                (SELECT PAPF.ATTRIBUTE2
                   FROM PER_ALL_PEOPLE_F PAPF,
                        FND_USER         FU
                  WHERE PAPF.PERSON_ID = FU.EMPLOYEE_ID
                    AND SYSDATE BETWEEN NVL(PAPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                        NVL(PAPF.EFFECTIVE_END_DATE, SYSDATE + 1)

                    AND FU.USER_ID = REC_SCHEDULE.CREATED_BY)
                /*JIRA ERPPLAN-202 END*/);
            --付款计划已推送标记
         
            UPDATE AP_PAYMENT_SCHEDULES_ALL APS
               SET APS.ATTRIBUTE1       = 'Y',
                   APS.LAST_UPDATED_BY  = G_USER_ID,
                   APS.LAST_UPDATE_DATE = SYSDATE,
                   APS.ATTRIBUTE14      = G_PKG_NAME || '.' || L_SAVE_POINT
             WHERE APS.INVOICE_ID = REC_SCHEDULE.INVOICE_ID
               AND APS.PAYMENT_NUM = REC_SCHEDULE.PAYMENT_NUM;
         
            L_PUSH_FLAG := '已推送';
         EXCEPTION
            WHEN OTHERS THEN
               X_RETURN_STATUS := 'E';
               L_PUSH_FLAG     := '推送失败';
               V_ERROR_MSG     := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                                  REC_SCHEDULE.TRADE_CODE || '推送资金系统失败,' || SQLERRM;
               V_ERRCOUNT      := V_ERRCOUNT + 1;
               ROLLBACK TO L_SAVE_POINT;
         END;
      
         <<NEXT_LOOP>>
      
         UPDATE CUX_AP_SCHEDULE_2_HFM_DETAILS CHD
            SET CHD.PROCESS_STATUS  = X_RETURN_STATUS,
                CHD.PROCESS_DATE    = SYSDATE,
                CHD.PROCESS_MESSAGE = V_ERROR_MSG,
                CHD.PUSH_STATUS     = L_PUSH_FLAG
          WHERE 1 = 1
            AND CHD.INVOICE_NUMBER = REC_SCHEDULE.TRADE_CODE
            AND CHD.ORG_ID = REC_SCHEDULE.ORG_ID
            AND CHD.ATTRIBUTE6 = REC_SCHEDULE.INVOICE_ID
            AND CHD.ATTRIBUTE5 = REC_SCHEDULE.PAYMENT_NUM;
      
         UPDATE CUX_SCHEDULE_2_HFM_DETAIL CSD
            SET CSD.PUSH_STATUS = L_PUSH_FLAG
          WHERE 1 = 1
            AND CSD.INVOICE_NUMBER = REC_SCHEDULE.TRADE_CODE
            AND CSD.ORG_ID = REC_SCHEDULE.ORG_ID
            AND CSD.GROUP_ID = P_GROUP_ID;
      
         COMMIT;
      END LOOP;
   
      IF V_ERRCOUNT <> 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SQLERRM;
   END PUSH_SCHEDULE;

   /* ===============================================================
   *    Program Name:   PUSH_SCHEDULE_2_HFM
   *    Author      :
   *    Date        :   2022-11-22
   *    Purpose     :   推送付款计划到资金系统
   *    PARAMETER   :   ITEM                           DESC
   
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2022-11-22   ECHIZEN            Creation
     ===============================================================*/
   PROCEDURE PUSH_SCHEDULE_2_HFM(X_RETURN_STATUS OUT VARCHAR2,
                                 X_RETURN_MSG    OUT VARCHAR2,
                                 X_MSG_COUNT     OUT NUMBER,
                                 P_GROUP_ID      IN NUMBER) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'PUSH_SCHEDULE_2_HFM';
      L_SAVEPOINT VARCHAR2(25) := 'PUSH_SCHEDULE_2_HFM';
   
      L_COUNT NUMBER;
   BEGIN
      --初始化处理方法返回状态
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
   

      --判断是否有请求在运行
      /* SELECT COUNT(1)
        INTO L_COUNT
        FROM CUX_SCHEDULE_2_HFM_DETAIL CSD
       WHERE 1 = 1
         AND CSD.INVOICE_NUMBER = 'ALL'
         AND CSD.ORG_ID = FND_PROFILE.VALUE('ORG_ID');
      
      IF L_COUNT <> 0 THEN
         X_RETURN_STATUS := 'S';
         X_RETURN_MSG    := '相同OU下有《CUX_AP_推送待付款记录到资金系统》请求在运行，请稍微再提交！';
         RETURN;
      END IF;*/
   
      --推送付款计划到资金
      PUSH_SCHEDULE(X_RETURN_STATUS => X_RETURN_STATUS,
                    X_RETURN_MSG    => X_RETURN_MSG,
                    P_GROUP_ID      => P_GROUP_ID);
   
      IF X_RETURN_STATUS <> 'S' THEN
         X_RETURN_MSG := '付款计划推送到资金有失败的记录，请查看';
         ROLLBACK;
      ELSE
         X_RETURN_MSG := '付款计划推送到资金成功';
         COMMIT;
      END IF;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_RETURN_MSG);
         X_RETURN_MSG    := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
      
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_RETURN_MSG);
         X_RETURN_MSG    := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      WHEN OTHERS THEN
         ROLLBACK;
      
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_RETURN_MSG);
         X_RETURN_MSG    := 'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
   END PUSH_SCHEDULE_2_HFM;
END CUX_AP_PUSHSCHE_2_HFM_PKG;
/
