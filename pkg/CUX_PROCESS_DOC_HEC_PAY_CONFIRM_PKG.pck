CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 付款确认业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责查询 ERP 已付款未回传数据并调用中台付款确认接口。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出付款确认流程。
   *===============================================================*/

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
   *     V1.2     2026-07-16   echizen_hua 业务失败回写警告RETCODE=1，仅ORA异常RETCODE=2
   *     V1.3     2026-07-16   echizen_hua corporateFlag 默认由 true 改为 null（空值）
   *     V1.4     2026-07-16   echizen_hua 付款确认游标单次推送上限 ROWNUM 5 -> 100
   *     V1.5     2026-07-16   echizen_hua 排除 CREDIT 贷项通知单，不回传费控
   *     V1.6     2026-07-16   echizen_hua 贷项单ATTRIBUTE3反冲发票也不回传费控
   *     V1.10    2026-07-22   echizen_hua 贷项反冲排除仅限 CREDIT 接口发票，避免未结初始化 ATTRIBUTE3 误伤
     ===============================================================*/
   -- vinsion@2026-06-02 新增参数：P_BUSINESS_CODE 业务单据号，为空全查询
   PROCEDURE SYNC_PAYMENT_CONFIRM(ERRBUF           OUT NOCOPY VARCHAR2,
                                  RETCODE          OUT NOCOPY VARCHAR2,
                                  P_BUSINESS_CODE  IN VARCHAR2 DEFAULT NULL);
END CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 付款确认业务流实现。
   *===============================================================*/
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG';
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   -- 1. 付款计划来源隔离口径继续使用 N_HEC，与 UTIL/处理包保持一致。
   G_DOC_SOURCE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;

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
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误(ORA)
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-21   vinsion     Creation
   *     V1.1     2026-05-22   vinsion     日志记录改为调用 CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG 存表
   *     V1.2     2026-07-16   echizen_hua 业务isSuccess失败汇总为RETCODE=1警告；仅ORA异常为RETCODE=2
   *     V1.3     2026-07-16   echizen_hua corporateFlag 默认由 true 改为 null（空值）
   *     V1.4     2026-07-16   echizen_hua 付款确认游标单次推送上限 ROWNUM 5 -> 100
   *     V1.5     2026-07-16   echizen_hua 排除 CREDIT 贷项通知单，不回传费控
   *     V1.6     2026-07-16   echizen_hua 贷项单ATTRIBUTE3反冲发票也不回传费控
   *     V1.7     2026-07-16   echizen_hua 付款确认游标按发票号+公司编码对齐，避免 ATTRIBUTE2 串票
   *     V1.8     2026-07-16   echizen_hua PAYMENT_TIME 改为取 AC.LAST_UPDATE_DATE
   *     V1.9     2026-07-16   echizen_hua ATTRIBUTE2 支持 SOURCE_ID 以-拼接匹配
   *     V1.10    2026-07-22   echizen_hua 贷项反冲排除仅限 CREDIT 接口发票，避免未结初始化 ATTRIBUTE3 误伤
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
      -- V1.5 2026-07-16 排除 AP_INVOICES_ALL.INVOICE_TYPE_LOOKUP_CODE='CREDIT' 贷项通知单
      -- V1.7 2026-07-16 增加 AI.INVOICE_NUM=CPS.EXPENSE_DOC_NUM 与 CPS.ORG_ID=HOU.SHORT_CODE 防串票
      -- V1.8 2026-07-16 PAYMENT_TIME 取 AP_CHECKS_ALL.LAST_UPDATE_DATE，不再取 CHECK_DATE
      -- V1.6 2026-07-16 贷项单在 CUX_REIMB_INVOICE_H.ATTRIBUTE3 指向的反冲发票也不回传
      -- vinsion@2026-05-22 限制每次只取前N行，控制单次推送量便于调试
      -- V1.4 2026-07-16 单次推送上限由 5 调整为 100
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
                        -- 1.5 paymentTime 取支票表最后更新日期，不再取 CHECK_DATE
                        TO_CHAR(TRUNC(MAX(AC.LAST_UPDATE_DATE)), 'YYYY-MM-DD') PAYMENT_TIME,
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
                    -- 1.1 CREDIT 贷项通知单不回传费控
                    AND NVL(AI.INVOICE_TYPE_LOOKUP_CODE, '#') <> 'CREDIT'
                    -- 1.2 仅 CREDIT 贷项接口发票的 ATTRIBUTE3 反冲关系排除，避免未结初始化等业务 ATTRIBUTE3 误伤
                    -- 1.2.1 V1.10 2026-07-22 echizen_hua: 增加 INVOICE_TYPE_LOOKUP_CODE='CREDIT' 限定
                    AND NOT EXISTS
                  (SELECT 1
                           FROM CUX_REIMB_INVOICE_H RH
                          WHERE RH.SOURCE = G_DOC_SOURCE
                            AND NVL(RH.INVOICE_TYPE_LOOKUP_CODE, '#') = 'CREDIT'
                            AND NVL(RH.ATTRIBUTE3, '#') <> '#'
                            AND (RH.INVOICE_NUM = AI.INVOICE_NUM OR
                                RH.INVOICE_NUM =
                                NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) OR
                                RH.ATTRIBUTE3 = AI.INVOICE_NUM OR
                                RH.ATTRIBUTE3 =
                                NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM)))
                    AND NVL(AC.STATUS_LOOKUP_CODE, 'VOIDED') = 'NEGOTIABLE'
                    AND AI.ORG_ID = HOU.ORGANIZATION_ID
                    AND AC.CREATED_BY = FU.USER_ID
                    AND FU.EMPLOYEE_ID = PF.PERSON_ID(+)
                    AND TRUNC(SYSDATE) BETWEEN PF.EFFECTIVE_START_DATE(+) AND
                        PF.EFFECTIVE_END_DATE(+)
                    -- 1.2a V1.9 2026-07-16 echizen_hua: ATTRIBUTE2 支持多 SOURCE_ID 以 - 拼接后的分段匹配
                    AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
                     OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                     OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                     OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID)
                    AND CPS.SOURCE_CODE = G_DOC_SOURCE
                    -- 1.3 发票号对齐：标准 AP 发票号必须等于付款计划接口 EXPENSE_DOC_NUM，避免 ATTRIBUTE2 历史串号带出他票。
                    AND AI.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
                    -- 1.4 组织/公司对齐：CUX_PAYMENT_SCHEDULES.ORG_ID 存公司编码(SHORT_CODE)，经 HOU 与 AI.ORG_ID 对齐。
                    AND CPS.ORG_ID = HOU.SHORT_CODE
                    AND EXISTS
                  (SELECT 1
                           FROM CUX_PAYMENT_SCHEDULES CPS2
                          WHERE CPS2.SOURCE_CODE = G_DOC_SOURCE
                            AND NVL(CPS2.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS'
                            AND (CPS2.SOURCE_ID = APS.ATTRIBUTE2
                             OR APS.ATTRIBUTE2 LIKE CPS2.SOURCE_ID || '-%'
                             OR APS.ATTRIBUTE2 LIKE '%-' || CPS2.SOURCE_ID || '-%'
                             OR APS.ATTRIBUTE2 LIKE '%-' || CPS2.SOURCE_ID))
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
                 -- 1.9 合并 ATTRIBUTE2 后一对多关联会放大行数，按去重计数还原真实已付与已回传金额再比较
                 HAVING ROUND(SUM(AIP.AMOUNT) /
                              NULLIF(COUNT(DISTINCT CPS.INTERFACE_ID), 0),
                              2) <>
                        ROUND(SUM(NVL(CPS.CURRENT_PAY_AMOUNT, 0)) /
                              NULLIF(COUNT(DISTINCT AIP.INVOICE_PAYMENT_ID), 0),
                              2)
                  ORDER BY MAX(AC.LAST_UPDATE_DATE) DESC)
          WHERE ROWNUM <= 100;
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
      -- 1.1 业务明细成功/失败计数：用于把 isSuccess=false 汇总为并发警告 RETCODE=1
      L_SUCCESS_BIZ_CNT NUMBER := 0;
      L_FAIL_BIZ_CNT    NUMBER := 0;
      -- 1.2 解析返回 JSON 时若发生 ORA 异常，标记为 RETCODE=2
      L_PARSE_ORA_FLAG  VARCHAR2(1) := 'N';
      L_PARSE_ORA_MSG   VARCHAR2(4000);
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
                        -- 3.2.1 corporateFlag 默认空值 null，不再固定 true
                        '"comment":"",' || '"corporateFlag":null,' ||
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

               -- 6.1.1 isSuccess 枚举映射：true → SUCCESS，false → ERROR，并累计业务结果
               IF L_IS_SUCCESS = 'true' THEN
                  L_RESULT_STATUS    := 'SUCCESS';
                  L_SUCCESS_BIZ_CNT  := L_SUCCESS_BIZ_CNT + 1;
               ELSE
                  L_RESULT_STATUS    := 'ERROR';
                  L_FAIL_BIZ_CNT     := L_FAIL_BIZ_CNT + 1;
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
                           '，errorMessage=' || NVL(L_ERROR_MESSAGE, '<空>') ||
                           '，更新行数=' || SQL%ROWCOUNT,
                  P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            END LOOP;
         EXCEPTION
            WHEN OTHERS THEN
               -- 6.1.3 解析返回 JSON 发生 ORA 异常时标记，外层汇总为 RETCODE=2
               L_PARSE_ORA_FLAG := 'Y';
               L_PARSE_ORA_MSG  := '解析付款确认返回JSON异常：' || SQLCODE || '-' || SQLERRM;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => L_PARSE_ORA_MSG,
                  P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         END;

         -- 6.2 按业务明细结果汇总并发返回码：
         --     0=全部业务成功；1=存在业务失败(含全部失败)；2=仅ORA异常
         IF L_PARSE_ORA_FLAG = 'Y' THEN
            ERRBUF  := L_API_NAME || ' ' || L_PARSE_ORA_MSG ||
                       '，推送记录数=' || L_RECORD_COUNT ||
                       '，业务成功=' || L_SUCCESS_BIZ_CNT ||
                       '，业务失败=' || L_FAIL_BIZ_CNT ||
                       '，回写行数=' || L_UPDATE_COUNT;
            RETCODE := '2';
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                             P_RETURN_STATUS => FND_API.G_RET_STS_ERROR,
                             P_RETURN_MESG   => ERRBUF);
         ELSIF L_FAIL_BIZ_CNT > 0 THEN
            ERRBUF  := L_API_NAME || ' 推送完成但存在业务失败，推送记录数=' || L_RECORD_COUNT ||
                       '，业务成功=' || L_SUCCESS_BIZ_CNT ||
                       '，业务失败=' || L_FAIL_BIZ_CNT ||
                       '，回写行数=' || L_UPDATE_COUNT ||
                       '，返回消息=' || SUBSTR(L_RETURN_MSG, 1, 500);
            RETCODE := '1';
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF,
                                                 P_MODULE => L_API_NAME,
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            -- 6.2.1 HTTP/中台通道成功，仅业务明细失败，接口日志仍按成功闭环并保留返回报文
            HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                           P_RETURN_DATA => ERRBUF);
         ELSE
            ERRBUF  := L_API_NAME || ' 推送成功，推送记录数=' || L_RECORD_COUNT ||
                       '，业务成功=' || L_SUCCESS_BIZ_CNT ||
                       '，业务失败=' || L_FAIL_BIZ_CNT ||
                       '，回写行数=' || L_UPDATE_COUNT ||
                       '，返回消息=' || SUBSTR(L_RETURN_MSG, 1, 500);
            RETCODE := '0';
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                           P_RETURN_DATA => ERRBUF);
         END IF;
      ELSE
         -- vinsion@2026-06-02 修改：推送失败时错误信息写入 ERR_MSG，STATUS 设为 E
         -- 原逻辑把错误信息写到 REQ_MSG 且没有更新 STATUS；改为通过 HANDLE_EXCEPTION
         -- 统一写入 ERR_MSG 和 STATUS=E，REQ_MSG 保留请求报文不变
         ERRBUF  := L_API_NAME || ' 推送失败，记录数=' || L_RECORD_COUNT ||
                    '，HTTP返回状态=' || L_RETURN_STATUS ||
                    '，错误消息=' || NVL(SUBSTR(L_RETURN_MSG, 1, 1000), '<HTTP接口未返回错误详情>');
         -- 6.3 通道失败默认警告 RETCODE=1；仅消息中含 ORA- 时按错误 RETCODE=2
         IF INSTR(UPPER(NVL(L_RETURN_MSG, '')), 'ORA-') > 0 THEN
            RETCODE := '2';
         ELSE
            RETCODE := '1';
         END IF;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- 6.3.1 推送失败时更新日志
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => FND_API.G_RET_STS_ERROR,
                          P_RETURN_MESG   => ERRBUF);
      END IF;

   -- 7. 异常分支：仅 ORA/未捕获异常回写 RETCODE=2，与业务警告 RETCODE=1 区分
   EXCEPTION
      WHEN OTHERS THEN
         ERRBUF  := L_API_NAME || ' 异常：' || SQLCODE || '-' || SQLERRM;
         RETCODE := '2';
         -- 7.1 ORA 异常时更新日志状态为失败
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => FND_API.G_RET_STS_UNEXP_ERROR,
                          P_RETURN_MESG   => ERRBUF);
   END SYNC_PAYMENT_CONFIRM;
END CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG;
/
