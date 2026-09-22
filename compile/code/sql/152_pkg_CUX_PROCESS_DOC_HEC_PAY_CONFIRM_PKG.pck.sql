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
   *    Created     :   2026-05-21
   *    Purpose     :   查询ERP已实际付款但HEC未确认的数据，封装JSON后调用中台付款确认接口
   *    Parameters  :
   *                 out    ERRBUF             -- 并发程序错误信息
   *                 out    RETCODE            -- 0成功，1警告，2错误(ORA)
   *                 in     P_BUSINESS_CODE    -- 可选业务单据号
   *    Return      :   无
   *    Description :   同票 APS_PAYMENT_NUM 优先关联，字段为空时兼容 ATTRIBUTE2；
   *                    保持逐条 HTTP 调用、金额去重、CREDIT 排除和返回码语义。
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
   *     V1.12    2026-08-20   echizen_hua CPS 新字段优先关联 APS.PAYMENT_NUM，空值时兼容 ATTRIBUTE2 历史关联
   *     V1.15    2026-09-22   liguanhua   借款单前缀防护(LA%/J%)避免误判DOC_TYPE；增加120902已付款业务幂等收敛
   *     V1.16    2026-09-22   liguanhua   公私标识与DOC_TYPE改从接口表(CUX_CHECKS_REQUEST_H/CUX_REIMB_INVOICE_H)溯源，杜绝标准表被改污染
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
      -- 1 清空复用的日志记录，避免上一条记录的返回信息串入当前日志
      P_LOG_REC := NULL;
      -- 2 填充接口日志字段
      P_LOG_REC.PACKAGE_NAME  := G_PKG_NAME;
      -- 3 填充接口日志字段
      P_LOG_REC.FUNCTION_NAME := P_API_NAME;
      -- 4 填充接口日志字段
      P_LOG_REC.REQ_MSG       := P_REQ_MSG;
      -- 5 填充接口日志字段
      P_LOG_REC.STATUS        := 'R';
      -- 6 填充接口日志字段
      P_LOG_REC.SOURCE_CODE   := P_SOURCE_CODE;
      -- 7 填充接口日志字段
      P_LOG_REC.REQUEST_ID    := G_REQUEST_ID;
      -- 8 写入接口日志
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
                            P_RETURN_DATA IN CLOB) IS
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
     Program Name:   FREE_TEMP_CLOB
     Author      :   codex
     Created     :   2026-08-20
     Purpose     :   释放逐条 HTTP 调用产生的临时 CLOB
     Parameters  :
                   in out P_CLOB             -- 待释放的临时 CLOB
     Return      :   无
     Description :   逐条调用场景下每条请求和响应都会产生临时 LOB，
                     统一释放避免处理 100 条记录时累积会话资源。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-20   codex             Creation
   ===============================================================*/
   PROCEDURE FREE_TEMP_CLOB(P_CLOB IN OUT NOCOPY CLOB) IS
   BEGIN
      -- 1 检查并释放临时 CLOB
      IF P_CLOB IS NOT NULL AND DBMS_LOB.ISTEMPORARY(P_CLOB) = 1 THEN
         DBMS_LOB.FREETEMPORARY(P_CLOB);
      END IF;
      -- 2 清空定位器，避免后续重复使用已释放的 LOB
      P_CLOB := NULL;
   EXCEPTION
      WHEN OTHERS THEN
         -- 3 清理失败不影响下一条记录处理，但保留主流程继续执行
         P_CLOB := NULL;
   END FREE_TEMP_CLOB;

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
   *     V1.11    2026-08-20   codex        付款确认改为逐条调用接口并按逐条响应回写状态
   *     V1.12    2026-08-20   echizen_hua  CPS 新字段优先关联 APS.PAYMENT_NUM，空值时兼容 ATTRIBUTE2 历史关联
   *     V1.13    2026-09-16   echizen_hua  排除冻结状态付款计划行(FROZEN_FLAG='Y')，杜绝到票冻结行被误回传导致120902死循环
   *     V1.14    2026-09-17   echizen_hua  PAYMENT_TIME 取值由 AC.LAST_UPDATE_DATE 改为 AC.CREATION_DATE
   *     V1.15    2026-09-22   liguanhua    借款单前缀防护(LA%/J%)避免误判DOC_TYPE；增加120902已付款业务幂等收敛
   *     V1.16    2026-09-22   liguanhua    公私标识与DOC_TYPE改从接口表(CUX_CHECKS_REQUEST_H/CUX_REIMB_INVOICE_H)溯源，杜绝标准表被改污染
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
      -- V1.14 2026-09-17 PAYMENT_TIME 改为取 AP_CHECKS_ALL.CREATION_DATE，反映付款单初始生成日期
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
                        -- 1.5.1 V1.16 2026-09-22 liguanhua: 公私标识改从接口表溯源读取(CUX_CHECKS_REQUEST_H/CUX_REIMB_INVOICE_H)，杜绝标准表被改污染
                        CASE
                           WHEN COALESCE(
                                  (SELECT CRH.ATTRIBUTE12
                                     FROM CUX_CHECKS_REQUEST_H CRH
                                    WHERE (CRH.CHECK_REQUEST_NUMBER = AI.INVOICE_NUM OR
                                           CRH.CHECK_REQUEST_NUMBER = NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) OR
                                           CRH.INVOICE_NUM = AI.INVOICE_NUM)
                                      AND ROWNUM = 1),
                                  (SELECT RH.ATTRIBUTE12
                                     FROM CUX_REIMB_INVOICE_H RH
                                    WHERE (RH.INVOICE_NUM = AI.INVOICE_NUM OR
                                           RH.INVOICE_NUM = NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) OR
                                           RH.ATTRIBUTE3 = AI.INVOICE_NUM)
                                      AND RH.SOURCE = G_DOC_SOURCE
                                      AND ROWNUM = 1),
                                  AI.ATTRIBUTE12,
                                  '0') = '1' THEN
                            '1'
                           ELSE
                            '0'
                        END ORDER_TYPE,
                        -- 1.5 paymentTime 改为取支票表创建日期 CREATION_DATE
                        TO_CHAR(TRUNC(MAX(AC.CREATION_DATE)), 'YYYY-MM-DD') PAYMENT_TIME,
                        -- 1.5.2 V1.16 2026-09-22 liguanhua: 预付款单据且接口表标识为对私时判定为借款单 PREPAYMENT，其余均为 NOPREPAYMENT
                        CASE
                           WHEN AI.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND
                                COALESCE(
                                  (SELECT CRH.ATTRIBUTE12
                                     FROM CUX_CHECKS_REQUEST_H CRH
                                    WHERE (CRH.CHECK_REQUEST_NUMBER = AI.INVOICE_NUM OR
                                           CRH.CHECK_REQUEST_NUMBER = NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) OR
                                           CRH.INVOICE_NUM = AI.INVOICE_NUM)
                                       AND ROWNUM = 1),
                                  (SELECT RH.ATTRIBUTE12
                                     FROM CUX_REIMB_INVOICE_H RH
                                    WHERE (RH.INVOICE_NUM = AI.INVOICE_NUM OR
                                           RH.INVOICE_NUM = NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) OR
                                           RH.ATTRIBUTE3 = AI.INVOICE_NUM)
                                      AND RH.SOURCE = G_DOC_SOURCE
                                      AND ROWNUM = 1),
                                  AI.ATTRIBUTE12,
                                  '0') = '0' THEN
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
                    -- 1.2a V1.12 2026-08-20 echizen_hua: 新字段按同票 PAYMENT_NUM 优先关联；
                    --      仅新字段为空时回落 ATTRIBUTE2 分段匹配，避免新旧关联冲突时重复计数。
                    AND ((CPS.APS_PAYMENT_NUM IS NOT NULL
                          AND APS.PAYMENT_NUM = CPS.APS_PAYMENT_NUM)
                      OR (CPS.APS_PAYMENT_NUM IS NULL
                          AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
                           OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                           OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                           OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID)))
                    -- 1.2b V1.13 2026-09-16 echizen_hua: 排除冻结状态付款计划行(FROZEN_FLAG='Y')；
                    --      冻结行仅为到票挂起行，不回传费控付款确认，必须待前期付款解冻拆分后回传。
                    AND NVL(CPS.FROZEN_FLAG, 'N') <> 'Y'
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
                            -- 1.4.1 待回传判断也限定当前发票和组织，PAYMENT_NUM 不作为跨票全局键。
                            AND CPS2.EXPENSE_DOC_NUM = AI.INVOICE_NUM
                            AND CPS2.ORG_ID = HOU.SHORT_CODE
                            AND NVL(CPS2.FROZEN_FLAG, 'N') <> 'Y'
                            AND ((CPS2.APS_PAYMENT_NUM IS NOT NULL
                                  AND APS.PAYMENT_NUM = CPS2.APS_PAYMENT_NUM)
                              OR (CPS2.APS_PAYMENT_NUM IS NULL
                                  AND (CPS2.SOURCE_ID = APS.ATTRIBUTE2
                                   OR APS.ATTRIBUTE2 LIKE CPS2.SOURCE_ID || '-%'
                                   OR APS.ATTRIBUTE2 LIKE '%-' || CPS2.SOURCE_ID || '-%'
                                   OR APS.ATTRIBUTE2 LIKE '%-' || CPS2.SOURCE_ID))))
                       -- vinsion@2026-06-02 新增：按业务单据号过滤，为空全查询
                    AND (P_BUSINESS_CODE IS NULL OR
                        NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) = P_BUSINESS_CODE)
                  GROUP BY NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM),
                           PF.ATTRIBUTE2,
                           HOU.SHORT_CODE,
                           AI.INVOICE_NUM,
                           AI.INVOICE_TYPE_LOOKUP_CODE,
                           AI.ATTRIBUTE12,
                           AI.INVOICE_DATE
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
      L_RETURN_MSG    CLOB;
      L_RESPONSE_TEXT VARCHAR2(32767);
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
      L_ROW_UPDATE_COUNT NUMBER := 0;
      L_UPDATE_COUNT    NUMBER := 0;
      -- 1.1 逐条结果计数：业务失败和技术失败分别统计，技术失败保留可重试状态
      L_SUCCESS_BIZ_CNT NUMBER := 0;
      L_FAIL_BIZ_CNT    NUMBER := 0;
      L_TECH_FAIL_CNT   NUMBER := 0;
      L_FAIL_TOTAL_CNT  NUMBER := 0;
      L_LAST_TECH_ERROR VARCHAR2(4000);
      -- 1.2 接口配置只读取一次；读取失败后缓存错误，避免每条记录重复查询
      L_HTTP_CONFIG_ATTEMPTED BOOLEAN := FALSE;
      L_HTTP_CONFIG_ERROR     VARCHAR2(4000);
      -- 1.3 当前记录日志和临时 CLOB 的生命周期标记
      L_LOG_INITIALIZED BOOLEAN := FALSE;
      L_RECORD_HANDLED  BOOLEAN := FALSE;
   BEGIN
      -- 2. 初始化并发程序返回值
      ERRBUF  := NULL;
      RETCODE := '0';

      -- 3. 游标仍最多取 100 条，但每条记录独立构造请求、调用接口和解析结果
      FOR REC IN CUR_PAYMENT_CONFIRM LOOP
         L_RECORD_COUNT := L_RECORD_COUNT + 1;
         L_RECORD_HANDLED := FALSE;
         L_LOG_INITIALIZED := FALSE;
         L_RETURN_STATUS := NULL;
         L_RETURN_MSG := NULL;
         L_RESP_JSON := NULL;
         L_DATA_LIST := NULL;
         L_DATA_ITEM := NULL;
         L_BIZ_CODE := NULL;
         L_IS_SUCCESS := NULL;
         L_ERROR_MESSAGE := NULL;
         L_RESULT_STATUS := NULL;
         L_ROW_UPDATE_COUNT := 0;

         -- 3.1 每条记录单独封装为一个一元素 JSON 数组，保持原业务字段口径
         L_JSON_BODY := '[' || '{' || '"businessCode":"' ||
                        REPLACE(NVL(REC.BUSINESS_CODE, ''), CHR(34), CHR(92) || CHR(34)) || '",' ||
                        -- 3.1.1 corporateFlag 默认空值 null，不再固定 true
                        '"comment":"",' || '"corporateFlag":null,' ||
                        '"createPaymentJournal":true,' || '"documentCompanyCode":"' ||
                        REPLACE(NVL(REC.DOCUMENT_COMPANY_CODE, ''), CHR(34), CHR(92) || CHR(34)) || '",' ||
                        '"employeeID":"' ||
                        REPLACE(NVL(REC.EMPLOYEE_ID, ''), CHR(34), CHR(92) || CHR(34)) || '",' ||
                        '"orderType":' || NVL(REC.ORDER_TYPE, '0') || ',' ||
                        '"payAccountNumber":"",' || '"payCompanyCode":"",' || '"paymentTime":"' ||
                        NVL(REC.PAYMENT_TIME, '') || ' 23:59:59"' || ',' || '"docType":"' ||
                        REPLACE(NVL(REC.DOC_TYPE, ''), CHR(34), CHR(92) || CHR(34)) || '"}' || ']';

         -- 3.2 每条调用单独落一条接口日志，便于按业务号重试和追踪
         INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                      P_REQ_MSG     => L_JSON_BODY,
                      P_SOURCE_CODE => 'PAYMENT_CONFIRM',
                      P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);
         L_LOG_INITIALIZED := TRUE;

         BEGIN
            -- 4. 首条记录时读取接口快码，后续记录复用同一接口配置
            IF NOT L_HTTP_CONFIG_ATTEMPTED THEN
               L_HTTP_CONFIG_ATTEMPTED := TRUE;
               BEGIN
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
                  UTL_HTTP.SET_TRANSFER_TIMEOUT(60);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '付款确认接口地址已从快码 CUX_ERP_2_HEC_HTTP 获取',
                     P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
               EXCEPTION
                  WHEN OTHERS THEN
                     L_HTTP_CONFIG_ERROR := SUBSTR('付款确认接口配置读取失败：' || SQLCODE || '-' || SQLERRM,
                                                   1, 3900);
               END;
            END IF;

            IF L_HTTP_CONFIG_ERROR IS NOT NULL THEN
               RAISE_APPLICATION_ERROR(-20002, SUBSTR(L_HTTP_CONFIG_ERROR, 1, 1900));
            END IF;

            -- 5. 调用一次 HTTP POST；异常只影响当前记录，后续记录继续处理
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '付款确认逐条调用开始，序号=' || L_RECORD_COUNT ||
                        '，businessCode=' || NVL(REC.BUSINESS_CODE, '<空>'),
               P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            BEGIN
               CUX_ERP_2_HEC_PUB.SEND_HTTP_POST4(P_REQURL        => L_HTTP_URL,
                                                 P_JSON_PARAMS   => L_JSON_BODY,
                                                 X_RETURN_STATUS => L_RETURN_STATUS,
                                                 X_RETURN_MSG    => L_RETURN_MSG);
            EXCEPTION
               WHEN UTL_HTTP.REQUEST_FAILED THEN
                  L_RETURN_STATUS := 'E';
                  L_RETURN_MSG := 'HTTP请求失败：' || SQLERRM;
               WHEN UTL_HTTP.TOO_MANY_REQUESTS THEN
                  L_RETURN_STATUS := 'E';
                  L_RETURN_MSG := 'HTTP请求过多：' || SQLERRM;
               WHEN OTHERS THEN
                  L_RETURN_STATUS := 'E';
                  L_RETURN_MSG := 'HTTP调用异常：' || SQLERRM;
            END;

            -- 6. HTTP/中台外层失败属于技术失败，不回写付款计划状态，保留下一次重试机会
            IF NVL(L_RETURN_STATUS, 'E') <> 'S' THEN
               L_LAST_TECH_ERROR := SUBSTR(L_API_NAME || '，businessCode=' ||
                                           NVL(REC.BUSINESS_CODE, '<空>') ||
                                           '，HTTP返回状态=' || NVL(L_RETURN_STATUS, '<空>') ||
                                           '，错误消息=' ||
                                           NVL(DBMS_LOB.SUBSTR(L_RETURN_MSG, 1000, 1),
                                               '<HTTP接口未返回错误详情>'),
                                           1, 3900);
               L_TECH_FAIL_CNT  := L_TECH_FAIL_CNT + 1;
               L_FAIL_TOTAL_CNT := L_FAIL_TOTAL_CNT + 1;
               HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                                P_RETURN_STATUS => FND_API.G_RET_STS_ERROR,
                                P_RETURN_MESG   => L_LAST_TECH_ERROR);
               L_LOG_INITIALIZED := FALSE;
               L_RECORD_HANDLED := TRUE;
            ELSE
               -- 7. 逐条解析响应，必须得到当前 businessCode 对应的一条 data 明细
               L_RESPONSE_TEXT := DBMS_LOB.SUBSTR(L_RETURN_MSG, 32767, 1);
               L_RESP_JSON := JSON(L_RESPONSE_TEXT);
               L_DATA_LIST := JSON_EXT.GET_JSON_LIST(L_RESP_JSON, 'data');
               IF L_DATA_LIST IS NULL THEN
                  RAISE_APPLICATION_ERROR(-20003, '付款确认响应缺少 data 数组');
               END IF;
               IF L_DATA_LIST.COUNT <> 1 THEN
                  RAISE_APPLICATION_ERROR(-20004,
                                          '付款确认逐条响应 data 数量异常，实际数量=' ||
                                          L_DATA_LIST.COUNT);
               END IF;

               L_DATA_ITEM := JSON(L_DATA_LIST.GET(1));
               L_BIZ_CODE := JSON_EXT.GET_STRING(L_DATA_ITEM, 'businessCode');
               IF NVL(L_BIZ_CODE, '#') <> NVL(REC.BUSINESS_CODE, '#') THEN
                  RAISE_APPLICATION_ERROR(-20005,
                                          '付款确认响应 businessCode 不匹配，请求=' ||
                                          NVL(REC.BUSINESS_CODE, '<空>') ||
                                          '，响应=' || NVL(L_BIZ_CODE, '<空>'));
               END IF;

               -- 7.1 isSuccess 是布尔值，统一转小写后只接受 true/false 两种结果
               L_IS_SUCCESS := LOWER(NVL(L_DATA_ITEM.GET('isSuccess').TO_CHAR, '#'));
               IF L_IS_SUCCESS NOT IN ('true', 'false') THEN
                  RAISE_APPLICATION_ERROR(-20006,
                                          '付款确认响应 isSuccess 非法，businessCode=' ||
                                          NVL(REC.BUSINESS_CODE, '<空>') ||
                                          '，值=' || L_IS_SUCCESS);
               END IF;
               L_ERROR_MESSAGE := JSON_EXT.GET_STRING(L_DATA_ITEM, 'errorMessage');

                -- 7.2.1 V1.15 2026-09-22 liguanhua: 增加 120902 业务幂等识别
                --       若接口返回 true，或返回 false 提示「120902-报销单已付款」，均视为费控已支付闭环
                IF L_IS_SUCCESS = 'true' OR
                   INSTR(NVL(L_ERROR_MESSAGE, '#'), '120902-报销单已付款') > 0 THEN
                   L_RESULT_STATUS   := 'SUCCESS';
                   L_SUCCESS_BIZ_CNT := L_SUCCESS_BIZ_CNT + 1;
                ELSE
                   L_RESULT_STATUS  := 'ERROR';
                   L_FAIL_BIZ_CNT   := L_FAIL_BIZ_CNT + 1;
                   L_FAIL_TOTAL_CNT := L_FAIL_TOTAL_CNT + 1;
                END IF;

                -- 7.2.2 状态回写：成功或120902收敛时同步对齐 CURRENT_PAY_AMOUNT，防止游标金额差异反复选出
                UPDATE CUX_PAYMENT_SCHEDULES CPS
                   SET CPS.PAYMENT_RESULT_STATUS  = L_RESULT_STATUS,
                       CPS.PAYMENT_RESULT_MESSAGE = L_ERROR_MESSAGE,
                       CPS.CURRENT_PAY_AMOUNT     = CASE
                                                      WHEN L_RESULT_STATUS = 'SUCCESS' THEN
                                                       NVL(CPS.CURRENT_PAY_AMOUNT, CPS.PAYMENT_AMOUNT)
                                                      ELSE
                                                       CPS.CURRENT_PAY_AMOUNT
                                                    END,
                       CPS.LAST_UPDATE_DATE       = SYSDATE
                 WHERE NVL(CPS.ATTRIBUTE3, CPS.EXPENSE_DOC_NUM) = L_BIZ_CODE
                   AND CPS.SOURCE_CODE = G_DOC_SOURCE
                   AND NVL(CPS.FROZEN_FLAG, 'N') <> 'Y'
                   AND NVL(CPS.PAYMENT_RESULT_STATUS, 'ERROR') <> 'SUCCESS';
                L_ROW_UPDATE_COUNT := SQL%ROWCOUNT;
                L_UPDATE_COUNT := L_UPDATE_COUNT + L_ROW_UPDATE_COUNT;

                -- 7.2.3 记录回写明细日志
                CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                   P_MSG => '付款确认逐条回写，序号=' || L_RECORD_COUNT ||
                            '，businessCode=' || L_BIZ_CODE ||
                            '，isSuccess=' || L_IS_SUCCESS ||
                            '，resultStatus=' || L_RESULT_STATUS ||
                            '，errorMessage=' || NVL(L_ERROR_MESSAGE, '<空>') ||
                            '，更新行数=' || L_ROW_UPDATE_COUNT,
                   P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

               -- 7.3 接口调用成功时日志状态为成功，保留完整单条响应 CLOB
               HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                              P_RETURN_DATA => L_RETURN_MSG);
               L_LOG_INITIALIZED := FALSE;
               L_RECORD_HANDLED := TRUE;
            END IF;
         EXCEPTION
            WHEN OTHERS THEN
               -- 8. JSON、回写或 Oracle 异常均为技术失败，不改变付款计划结果状态
               IF NOT L_RECORD_HANDLED THEN
                  L_LAST_TECH_ERROR := SUBSTR(L_API_NAME || '，businessCode=' ||
                                              NVL(REC.BUSINESS_CODE, '<空>') ||
                                              '，技术处理失败：' || SQLCODE || '-' || SQLERRM || '-' ||
                                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                              1, 3900);
                  L_TECH_FAIL_CNT  := L_TECH_FAIL_CNT + 1;
                  L_FAIL_TOTAL_CNT := L_FAIL_TOTAL_CNT + 1;
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => L_LAST_TECH_ERROR,
                     P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
                  IF L_LOG_INITIALIZED THEN
                     HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                                      P_RETURN_STATUS => FND_API.G_RET_STS_ERROR,
                                      P_RETURN_MESG   => L_LAST_TECH_ERROR);
                     L_LOG_INITIALIZED := FALSE;
                  END IF;
               END IF;
         END;

         -- 9. 释放当前记录请求和响应临时 CLOB，再进入下一条记录
         FREE_TEMP_CLOB(L_RETURN_MSG);
         FREE_TEMP_CLOB(L_JSON_BODY);
      END LOOP;

      -- 10. 无候选数据时保留原有成功语义，并写一条空请求日志
      IF L_RECORD_COUNT = 0 THEN
         ERRBUF := L_API_NAME || ' 没有需要推送的付款确认数据';
         INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                      P_REQ_MSG     => NULL,
                      P_SOURCE_CODE => 'PAYMENT_CONFIRM',
                      P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => ERRBUF);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 11. 汇总逐条结果：技术失败优先返回 2，只有业务失败返回 1，全成功返回 0
      IF L_TECH_FAIL_CNT > 0 THEN
         RETCODE := '2';
      ELSIF L_FAIL_BIZ_CNT > 0 THEN
         RETCODE := '1';
      ELSE
         RETCODE := '0';
      END IF;
      ERRBUF := SUBSTR(L_API_NAME || ' 逐条推送完成，候选记录=' || L_RECORD_COUNT ||
                       '，成功=' || L_SUCCESS_BIZ_CNT ||
                       '，业务失败=' || L_FAIL_BIZ_CNT ||
                       '，技术失败=' || L_TECH_FAIL_CNT ||
                       '，失败总数=' || L_FAIL_TOTAL_CNT ||
                       '，回写行数=' || L_UPDATE_COUNT,
                       1, 3500);
      IF L_LAST_TECH_ERROR IS NOT NULL THEN
         ERRBUF := SUBSTR(ERRBUF || '，最后技术错误=' || L_LAST_TECH_ERROR, 1, 3900);
      END IF;
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF,
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

   -- 12. 兜底异常：记录系统错误并保持 RETCODE=2
   EXCEPTION
      WHEN OTHERS THEN
         ERRBUF := SUBSTR(L_API_NAME || ' 异常：' || SQLCODE || '-' || SQLERRM || '-' ||
                          DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                          1, 3900);
         RETCODE := '2';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         IF L_LOG_INITIALIZED THEN
            HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                             P_RETURN_STATUS => FND_API.G_RET_STS_UNEXP_ERROR,
                             P_RETURN_MESG   => ERRBUF);
         END IF;
         FREE_TEMP_CLOB(L_RETURN_MSG);
         FREE_TEMP_CLOB(L_JSON_BODY);
   END SYNC_PAYMENT_CONFIRM;
END CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG;
/
