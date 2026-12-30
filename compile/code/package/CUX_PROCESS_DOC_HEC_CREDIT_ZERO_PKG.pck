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
   *     V1.4     2026-12-30  echizen_hua      移植一法人一户多币种虚拟银行严格匹配、缺失自动建户/补全(情形A/B/C/D)与单据序列兜底，AP开期校验前置并排除调整期。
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
     Description :   按单张或批量 CREDIT 反冲发票生成 0 金额付款，付款行关联正负两张 AP 发票；
                     虚拟银行缺失或缺多币种/0金额标志时经单 OU 排他锁自治事务按标杆结构自动新建或补全。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
     V1.1      2026-06-29   echizen_hua       支持批量处理未完成反冲发票，付款日期改取反冲发票 GL_DATE
     V1.2      2026-07-31   liguanhua         支持同汇率外币；虚拟银行账户按发票币种匹配，账户名规范化比较
     V1.3      2026-07-31   liguanhua         付款计划方向校验排除冻结行(HOLD_FLAG=Y)后按非冻结合计校验
     V1.4      2026-09-04   liguanhua         放宽反冲发票类型校验，兼容EXPENSE REPORT发票
     V1.5      2026-12-30   echizen_hua       移植ERP包虚拟银行自动新建/补全(情形A/B/C/D)与单据序列兜底，AP期间校验前置并过滤调整期，缓存并发请求ID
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
   *     V1.4     2026-12-30  echizen_hua      移植一法人一户多币种虚拟银行严格匹配、缺失自动建户/补全(情形A/B/C/D)与单据序列兜底，AP开期校验前置并排除调整期。
   *     V1.6     2026-12-30  echizen_hua      仅对可核实的正反票费控冻结计划随零金额付款一并解冻，失败整体回滚。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME             CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG';
   G_DOC_SOURCE           CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_STATUS_COMPLETE      CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_CREDIT_ZERO_PAY_MARK CONSTANT VARCHAR2(30) := 'CUX_HEC_CREDIT_ZERO_PAYMENT';
   G_CREDIT_ZERO_PAY_OK   CONSTANT VARCHAR2(30) := 'SUCCESS';
   G_CREDIT_ZERO_PAY_ERR  CONSTANT VARCHAR2(30) := 'ERROR';
   -- 1.1 一法人一户多币种虚拟银行标准常量（与 CUX_ERP_CREDIT_ZERO_PAY_PKG 保持同口径及同排他锁名前缀）。
   G_VP_BANK_SUFFIX_NORM  CONSTANT VARCHAR2(60) := UNISTR('\865A\62DF\94F6\884C\5E94\4ED8\603B\8D26\4E2D\8F6C');
   G_VP_BANK_NAME_DISPLAY CONSTANT VARCHAR2(60) := UNISTR('\865A\62DF\94F6\884C-\5E94\4ED8\603B\8D26\4E2D\8F6C');
   G_VP_BANK_ONLY_NAME    CONSTANT VARCHAR2(30) := UNISTR('\865A\62DF\94F6\884C');
   G_VP_DOC_SUFFIX        CONSTANT VARCHAR2(30) := UNISTR('\5355\636E');
   G_INVALID_TAG          CONSTANT VARCHAR2(30) := UNISTR('\5931\6548');
   G_ACCRUAL_GL_SEG3      CONSTANT VARCHAR2(30) := '291104';
   G_VP_BANK_LOCK_PREFIX  CONSTANT VARCHAR2(30) := 'CUX_ERP_VPBANK_';

   -- 1.2 顶层并发请求 ID 缓存，防止 INIT_AP_RESP_CONTEXT 调 APPS_INITIALIZE 后将其重置为 -1。
   G_CONC_REQUEST_ID      NUMBER  := -1;
   G_BATCH_MODE           BOOLEAN := FALSE;

   -- 1.3 虚拟银行与付款文档结构体，与 CUX_ERP_CREDIT_ZERO_PAY_PKG.T_BANK_REC 保持一致。
   TYPE T_BANK_REC IS RECORD(
      BANK_ACCOUNT_ID          CE_BANK_ACCOUNTS.BANK_ACCOUNT_ID%TYPE,
      BANK_ACCT_USE_ID         CE_BANK_ACCT_USES_ALL.BANK_ACCT_USE_ID%TYPE,
      BANK_ACCOUNT_NAME        CE_BANK_ACCOUNTS.BANK_ACCOUNT_NAME%TYPE,
      BANK_ACCOUNT_NUM         CE_BANK_ACCOUNTS.BANK_ACCOUNT_NUM%TYPE,
      BANK_ACCOUNT_TYPE        CE_BANK_ACCOUNTS.BANK_ACCOUNT_TYPE%TYPE,
      BANK_CURRENCY_CODE       CE_BANK_ACCOUNTS.CURRENCY_CODE%TYPE,
      MULTI_CURRENCY_FLAG      CE_BANK_ACCOUNTS.MULTI_CURRENCY_ALLOWED_FLAG%TYPE,
      PAYMENT_MULTI_CUR_FLAG   CE_BANK_ACCOUNTS.PAYMENT_MULTI_CURRENCY_FLAG%TYPE,
      ZERO_AMOUNT_ALLOWED      CE_BANK_ACCOUNTS.ZERO_AMOUNT_ALLOWED%TYPE,
      PAYMENT_DOCUMENT_ID      CE_PAYMENT_DOCUMENTS.PAYMENT_DOCUMENT_ID%TYPE,
      PAYMENT_DOC_CATEGORY     CE_PAYMENT_DOCUMENTS.PAYMENT_DOC_CATEGORY%TYPE,
      FLAGS_READY              VARCHAR2(1));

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
     Program Name:   GET_FND_MSG_STACK
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   汇总标准 EBS API 写入的 FND_MSG_PUB 消息栈文本
     Parameters  :
                  in     P_MSG_COUNT -- API 返回消息数
                  in     P_MSG_DATA  -- API 返回单条消息
     Return      :   VARCHAR2 -- 合并后的错误文本（截断至 1500 字节）
     Description :   移植自 CUX_ERP_CREDIT_ZERO_PAY_PKG，用于完整留痕 CE_BANK_PUB 业务校验错误。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION GET_FND_MSG_STACK(P_MSG_COUNT IN NUMBER,
                              P_MSG_DATA  IN VARCHAR2) RETURN VARCHAR2 IS
      L_BUF VARCHAR2(4000);
      L_ONE VARCHAR2(2000);
   BEGIN
      -- 1. 若消息栈有多条则逐条拉取并拼接。
      IF NVL(P_MSG_COUNT, 0) > 1 THEN
         FOR I IN 1 .. LEAST(P_MSG_COUNT, 10) LOOP
            L_ONE := FND_MSG_PUB.GET(P_MSG_INDEX => I, P_ENCODED => FND_API.G_FALSE);
            IF L_ONE IS NOT NULL THEN
               L_BUF := SUBSTRB(CASE WHEN L_BUF IS NULL THEN L_ONE ELSE L_BUF || ' | ' || L_ONE END,
                                1,
                                1500);
            END IF;
         END LOOP;
      ELSIF P_MSG_DATA IS NOT NULL THEN
         -- 2. 单条消息直接读取并截断。
         L_BUF := SUBSTRB(P_MSG_DATA, 1, 1500);
      ELSE
         -- 3. 兜底尝试从消息栈读取首条消息。
         L_BUF := SUBSTRB(FND_MSG_PUB.GET(P_MSG_INDEX => 1, P_ENCODED => FND_API.G_FALSE), 1, 1500);
      END IF;
      RETURN NVL(L_BUF, '未返回详细错误消息');
   EXCEPTION
      WHEN OTHERS THEN
         RETURN NVL(SUBSTRB(P_MSG_DATA, 1, 1500), SQLERRM);
   END GET_FND_MSG_STACK;

   /*===============================================================
     Program Name:   FIND_STRICT_VIRTUAL_BANK
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   按一法人一户多币种严格规则检索有效虚拟银行三件套
     Parameters  :
                  in     P_ORG_ID        -- 业务实体 ID
                  in     P_COMPANY_CODE  -- 公司编码
                  in     P_INV_CURRENCY  -- 发票币种
                  in     P_BASE_CURRENCY -- 账套本位币
                  out    X_BANK_REC      -- 命中的虚拟银行信息（含 FLAGS_READY）
                  out    X_MATCH_CNT     -- 最高优先级候选记录数（>1 表示冲突）
                  out    X_CONFLICT_MSG  -- 冲突清单说明
     Return      :   BOOLEAN -- TRUE=唯一命中，FALSE=未命中或冲突
     Description :   移植自 CUX_ERP_CREDIT_ZERO_PAY_PKG V1.2：
                     严格匹配 <公司编码>虚拟银行-应付总账中转（去 -/_/-/空格/全角空格，帐→账），
                     按同币种 -> 本位币双多币种 -> 本位币单币种及付款文档类别非空优先择优。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION FIND_STRICT_VIRTUAL_BANK(P_ORG_ID        IN NUMBER,
                                     P_COMPANY_CODE  IN VARCHAR2,
                                     P_INV_CURRENCY  IN VARCHAR2,
                                     P_BASE_CURRENCY IN VARCHAR2,
                                     X_BANK_REC      OUT T_BANK_REC,
                                     X_MATCH_CNT     OUT NUMBER,
                                     X_CONFLICT_MSG  OUT VARCHAR2) RETURN BOOLEAN IS
      L_TARGET_NORM VARCHAR2(200) := UPPER(TRIM(P_COMPANY_CODE)) || G_VP_BANK_SUFFIX_NORM;
      L_BEST_CUR    NUMBER := NULL;
      L_BEST_CAT    NUMBER := NULL;
      L_REC_CNT     NUMBER := 0;
      L_IDS         VARCHAR2(1000);
   BEGIN
      X_BANK_REC     := NULL;
      X_MATCH_CNT    := 0;
      X_CONFLICT_MSG := NULL;

      -- 1. 按严格名称与优先级检索有效三件套（CBA + CBAU AP 启用 + CPD 未失效）。
      --    注意：CE_BANK_ACCT_USES_ALL 仅有 END_DATE 无 START_DATE；日期统一按 TRUNC 比较。
      FOR R IN (SELECT CBA.BANK_ACCOUNT_ID,
                       CBAU.BANK_ACCT_USE_ID,
                       CBA.BANK_ACCOUNT_NAME,
                       CBA.BANK_ACCOUNT_NUM,
                       CBA.BANK_ACCOUNT_TYPE,
                       CBA.CURRENCY_CODE                                      AS BANK_CURRENCY_CODE,
                       NVL(CBA.MULTI_CURRENCY_ALLOWED_FLAG, 'N')              AS MULTI_CURRENCY_FLAG,
                       NVL(CBA.PAYMENT_MULTI_CURRENCY_FLAG, 'N')              AS PAYMENT_MULTI_CUR_FLAG,
                       NVL(CBA.ZERO_AMOUNT_ALLOWED, 'N')                      AS ZERO_AMOUNT_ALLOWED,
                       CPD.PAYMENT_DOCUMENT_ID,
                       CPD.PAYMENT_DOC_CATEGORY,
                       CASE
                          WHEN CBA.CURRENCY_CODE = P_INV_CURRENCY THEN 1
                          WHEN CBA.CURRENCY_CODE = P_BASE_CURRENCY
                               AND NVL(CBA.MULTI_CURRENCY_ALLOWED_FLAG, 'N') = 'Y'
                               AND NVL(CBA.PAYMENT_MULTI_CURRENCY_FLAG, 'N') = 'Y' THEN 2
                          WHEN CBA.CURRENCY_CODE = P_BASE_CURRENCY THEN 3
                          ELSE 9
                       END                                                    AS PRI_CUR,
                       CASE
                          WHEN CPD.PAYMENT_DOC_CATEGORY IS NOT NULL THEN 1
                          ELSE 2
                       END                                                    AS PRI_CAT
                  FROM CE_BANK_ACCOUNTS     CBA,
                       CE_BANK_ACCT_USES_ALL CBAU,
                       CE_PAYMENT_DOCUMENTS CPD
                 WHERE CBA.BANK_ACCOUNT_ID          = CBAU.BANK_ACCOUNT_ID
                   AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
                   AND CBAU.ORG_ID                  = P_ORG_ID
                   AND NVL(CBAU.AP_USE_ENABLE_FLAG, 'N') = 'Y'
                   AND CBA.BANK_ACCOUNT_NAME NOT LIKE '%' || G_INVALID_TAG || '%'
                   AND NVL(TRUNC(CBA.START_DATE), TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
                   AND NVL(TRUNC(CBA.END_DATE), TRUNC(SYSDATE) + 1) > TRUNC(SYSDATE)
                   AND NVL(TRUNC(CBAU.END_DATE), TRUNC(SYSDATE) + 1) > TRUNC(SYSDATE)
                   AND CPD.INACTIVE_DATE IS NULL
                   AND (CBA.CURRENCY_CODE = P_INV_CURRENCY OR CBA.CURRENCY_CODE = P_BASE_CURRENCY)
                   AND UPPER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(TRIM(CBA.BANK_ACCOUNT_NAME),
                                                                             '-',
                                                                             ''),
                                                                     '_',
                                                                     ''),
                                                             UNISTR('\2014'),
                                                             ''),
                                                     ' ',
                                                     ''),
                                             UNISTR('\3000'),
                                             ''),
                                     UNISTR('\5E10'),
                                     UNISTR('\8D26'))) = L_TARGET_NORM
                 ORDER BY PRI_CUR ASC, PRI_CAT ASC, CBA.BANK_ACCOUNT_ID ASC, CPD.PAYMENT_DOCUMENT_ID ASC) LOOP
         -- 1.1 只保留最高优先级组合 (PRI_CUR, PRI_CAT) 对应的候选集。
         IF L_BEST_CUR IS NULL THEN
            L_BEST_CUR := R.PRI_CUR;
            L_BEST_CAT := R.PRI_CAT;
         ELSIF R.PRI_CUR > L_BEST_CUR OR R.PRI_CAT > L_BEST_CAT THEN
            EXIT;
         END IF;

         L_REC_CNT := L_REC_CNT + 1;
         IF L_REC_CNT = 1 THEN
            X_BANK_REC.BANK_ACCOUNT_ID        := R.BANK_ACCOUNT_ID;
            X_BANK_REC.BANK_ACCT_USE_ID       := R.BANK_ACCT_USE_ID;
            X_BANK_REC.BANK_ACCOUNT_NAME      := R.BANK_ACCOUNT_NAME;
            X_BANK_REC.BANK_ACCOUNT_NUM       := R.BANK_ACCOUNT_NUM;
            X_BANK_REC.BANK_ACCOUNT_TYPE      := R.BANK_ACCOUNT_TYPE;
            X_BANK_REC.BANK_CURRENCY_CODE     := R.BANK_CURRENCY_CODE;
            X_BANK_REC.MULTI_CURRENCY_FLAG    := R.MULTI_CURRENCY_FLAG;
            X_BANK_REC.PAYMENT_MULTI_CUR_FLAG := R.PAYMENT_MULTI_CUR_FLAG;
            X_BANK_REC.ZERO_AMOUNT_ALLOWED    := R.ZERO_AMOUNT_ALLOWED;
            X_BANK_REC.PAYMENT_DOCUMENT_ID    := R.PAYMENT_DOCUMENT_ID;
            X_BANK_REC.PAYMENT_DOC_CATEGORY   := R.PAYMENT_DOC_CATEGORY;
            -- 1.2 判定当前命中户是否已满足 0 金额与多币种支付标志要求。
            IF R.ZERO_AMOUNT_ALLOWED = 'Y' AND
               (R.BANK_CURRENCY_CODE = P_INV_CURRENCY OR
                (R.MULTI_CURRENCY_FLAG = 'Y' AND R.PAYMENT_MULTI_CUR_FLAG = 'Y')) THEN
               X_BANK_REC.FLAGS_READY := 'Y';
            ELSE
               X_BANK_REC.FLAGS_READY := 'N';
            END IF;
            L_IDS := TO_CHAR(R.BANK_ACCOUNT_ID) || '/' || TO_CHAR(R.PAYMENT_DOCUMENT_ID);
         ELSE
            L_IDS := SUBSTRB(L_IDS || ',' || TO_CHAR(R.BANK_ACCOUNT_ID) || '/' || TO_CHAR(R.PAYMENT_DOCUMENT_ID),
                             1,
                             900);
         END IF;
      END LOOP;

      X_MATCH_CNT := L_REC_CNT;

      -- 2. 唯一命中返回 TRUE；多条同优先级冲突阻断并返回冲突清单。
      IF L_REC_CNT = 1 THEN
         RETURN TRUE;
      ELSIF L_REC_CNT > 1 THEN
         X_BANK_REC     := NULL;
         X_CONFLICT_MSG := '冲突账户/付款文档ID=' || L_IDS;
         RETURN FALSE;
      ELSE
         RETURN FALSE;
      END IF;
   END FIND_STRICT_VIRTUAL_BANK;

   /*===============================================================
     Program Name:   RESOLVE_TEMPLATE_BANK_BRANCH
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   动态解析集团标杆「虚拟银行」的 BANK_ID 与 BANK_BRANCH_ID
     Parameters  :
                  out    X_BANK_ID       -- 标杆银行 PARTY_ID（PROD/UAT=17553）
                  out    X_BRANCH_ID     -- 标杆分行 PARTY_ID（PROD/UAT=17555）
                  out    X_ERROR_MSG     -- 解析失败原因
     Return      :   BOOLEAN -- TRUE=成功，FALSE=失败
     Description :   避开同名第三方渠道分行（1533217），按银行名='虚拟银行'且现有
                     应付总账中转账户数最多的分行确定性定位。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION RESOLVE_TEMPLATE_BANK_BRANCH(X_BANK_ID   OUT NUMBER,
                                         X_BRANCH_ID OUT NUMBER,
                                         X_ERROR_MSG OUT VARCHAR2) RETURN BOOLEAN IS
   BEGIN
      X_BANK_ID   := NULL;
      X_BRANCH_ID := NULL;
      X_ERROR_MSG := NULL;

      -- 1. 统计名称为「虚拟银行」的银行与分行下挂接的「应付总账中转」账户数，取最多者。
      BEGIN
         SELECT BANK_PARTY_ID,
                BRANCH_PARTY_ID
           INTO X_BANK_ID,
                X_BRANCH_ID
           FROM (SELECT B.BANK_PARTY_ID,
                        BR.BRANCH_PARTY_ID,
                        COUNT(CBA.BANK_ACCOUNT_ID) ACCT_CNT
                   FROM CE_BANKS_V         B,
                        CE_BANK_BRANCHES_V BR,
                        CE_BANK_ACCOUNTS   CBA
                  WHERE B.BANK_PARTY_ID     = BR.BANK_PARTY_ID
                    AND B.BANK_NAME         = G_VP_BANK_ONLY_NAME
                    AND BR.BANK_BRANCH_NAME = G_VP_BANK_ONLY_NAME
                    AND B.END_DATE IS NULL
                    AND BR.END_DATE IS NULL
                    AND CBA.BANK_ID(+)        = B.BANK_PARTY_ID
                    AND CBA.BANK_BRANCH_ID(+) = BR.BRANCH_PARTY_ID
                    AND NVL(CBA.END_DATE(+), SYSDATE + 1) > SYSDATE
                    AND CBA.BANK_ACCOUNT_NAME(+) LIKE '%' || UNISTR('\5E94\4ED8\603B') || '%'
                  GROUP BY B.BANK_PARTY_ID, BR.BRANCH_PARTY_ID
                  ORDER BY COUNT(CBA.BANK_ACCOUNT_ID) DESC, BR.BRANCH_PARTY_ID ASC)
          WHERE ROWNUM = 1;
         RETURN TRUE;
      EXCEPTION
         WHEN OTHERS THEN
            X_ERROR_MSG := '未能解析标杆虚拟银行与分行(' || G_VP_BANK_ONLY_NAME || ')：' || SQLERRM;
            RETURN FALSE;
      END;
   END RESOLVE_TEMPLATE_BANK_BRANCH;

   /*===============================================================
     Program Name:   RESOLVE_291104_CCID
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   校验 7 段 COA 与 291104 值集并解析或动态生成科目组合 CCID
     Parameters  :
                  in     P_SET_OF_BOOKS_ID -- 账套 ID
                  in     P_COMPANY_CODE    -- 公司编码
                  out    X_CCID            -- 科目组合 ID
                  out    X_CONCAT_SEGS     -- 拼接后的 7 段科目串
                  out    X_ERROR_MSG       -- 失败原因
     Return      :   BOOLEAN -- TRUE=合法/已解析，FALSE=阻断
     Description :   校验账套为 7 段结构且 SEGMENT3 启用 291104（拦截老 11 段 20 法人）；
                     CCID 不存在时调用 FND_FLEX_EXT.GET_COMBINATION_ID 动态生成。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION RESOLVE_291104_CCID(P_SET_OF_BOOKS_ID IN NUMBER,
                                P_COMPANY_CODE    IN VARCHAR2,
                                X_CCID            OUT NUMBER,
                                X_CONCAT_SEGS     OUT VARCHAR2,
                                X_ERROR_MSG       OUT VARCHAR2) RETURN BOOLEAN IS
      L_COA_ID   NUMBER;
      L_SEG_CNT  NUMBER;
      L_HAS_VAL  NUMBER;
      L_DYN_FLAG VARCHAR2(1);
      L_SEG_ARR  FND_FLEX_EXT.SEGMENTARRAY;
      L_OK       BOOLEAN;
   BEGIN
      X_CCID        := NULL;
      X_CONCAT_SEGS := TRIM(P_COMPANY_CODE) || '.0.' || G_ACCRUAL_GL_SEG3 || '.0.0.0.0';
      X_ERROR_MSG   := NULL;

      -- 1. 读取账套 COA ID 及动态插入标志。
      BEGIN
         SELECT GSOB.CHART_OF_ACCOUNTS_ID,
                NVL(F.DYNAMIC_INSERTS_ALLOWED_FLAG, 'N')
           INTO L_COA_ID,
                L_DYN_FLAG
           FROM GL_SETS_OF_BOOKS       GSOB,
                FND_ID_FLEX_STRUCTURES F
          WHERE GSOB.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID
            AND F.APPLICATION_ID     = 101
            AND F.ID_FLEX_CODE       = 'GL#'
            AND F.ID_FLEX_NUM        = GSOB.CHART_OF_ACCOUNTS_ID;
      EXCEPTION
         WHEN OTHERS THEN
            X_ERROR_MSG := '获取账套 COA 结构失败，SET_OF_BOOKS_ID=' || P_SET_OF_BOOKS_ID || '：' || SQLERRM;
            RETURN FALSE;
      END;

      -- 2. 校验 COA 为标准 7 段结构，拦截历史 11 段老架构（如 20 法人）。
      SELECT COUNT(1)
        INTO L_SEG_CNT
        FROM FND_ID_FLEX_SEGMENTS S
       WHERE S.APPLICATION_ID = 101
         AND S.ID_FLEX_CODE   = 'GL#'
         AND S.ID_FLEX_NUM    = L_COA_ID
         AND S.ENABLED_FLAG   = 'Y';

      IF L_SEG_CNT <> 7 THEN
         X_ERROR_MSG := '账套 COA(' || L_COA_ID || ')启用段数为 ' || L_SEG_CNT ||
                        '（非标准 7 段结构），禁止自动创建虚拟银行';
         RETURN FALSE;
      END IF;

      -- 3. 校验第 3 段自然科目值集中已启用 291104。
      SELECT COUNT(1)
        INTO L_HAS_VAL
        FROM FND_ID_FLEX_SEGMENTS S,
             FND_FLEX_VALUES      V
       WHERE S.APPLICATION_ID          = 101
         AND S.ID_FLEX_CODE            = 'GL#'
         AND S.ID_FLEX_NUM             = L_COA_ID
         AND S.APPLICATION_COLUMN_NAME = 'SEGMENT3'
         AND V.FLEX_VALUE_SET_ID       = S.FLEX_VALUE_SET_ID
         AND V.FLEX_VALUE              = G_ACCRUAL_GL_SEG3
         AND V.ENABLED_FLAG            = 'Y';

      IF L_HAS_VAL = 0 THEN
         X_ERROR_MSG := '账套 COA(' || L_COA_ID || ')第 3 段未启用中转科目 ' || G_ACCRUAL_GL_SEG3;
         RETURN FALSE;
      END IF;

      -- 4. 优先查询现成启用的科目组合 CCID。
      BEGIN
         SELECT MAX(GCC.CODE_COMBINATION_ID)
           INTO X_CCID
           FROM GL_CODE_COMBINATIONS_KFV GCC
          WHERE GCC.CHART_OF_ACCOUNTS_ID  = L_COA_ID
            AND GCC.CONCATENATED_SEGMENTS = X_CONCAT_SEGS
            AND GCC.ENABLED_FLAG          = 'Y';
      EXCEPTION
         WHEN OTHERS THEN
            X_CCID := NULL;
      END;

      IF X_CCID IS NOT NULL THEN
         RETURN TRUE;
      END IF;

      -- 5. 尚未存在 CCID 时校验动态插入许可并调用标准 API 动态生成 CCID。
      IF L_DYN_FLAG <> 'Y' THEN
         X_ERROR_MSG := '科目组合 ' || X_CONCAT_SEGS || ' 不存在且 COA 未允许动态插入';
         RETURN FALSE;
      END IF;

      L_SEG_ARR(1) := TRIM(P_COMPANY_CODE);
      L_SEG_ARR(2) := '0';
      L_SEG_ARR(3) := G_ACCRUAL_GL_SEG3;
      L_SEG_ARR(4) := '0';
      L_SEG_ARR(5) := '0';
      L_SEG_ARR(6) := '0';
      L_SEG_ARR(7) := '0';

      L_OK := FND_FLEX_EXT.GET_COMBINATION_ID(APPLICATION_SHORT_NAME => 'SQLGL',
                                              KEY_FLEX_CODE          => 'GL#',
                                              STRUCTURE_NUMBER       => L_COA_ID,
                                              VALIDATION_DATE        => SYSDATE,
                                              N_SEGMENTS             => 7,
                                              SEGMENTS               => L_SEG_ARR,
                                              COMBINATION_ID         => X_CCID);

      IF NOT L_OK OR NVL(X_CCID, 0) <= 0 THEN
         X_CCID      := NULL;
         X_ERROR_MSG := '动态生成科目组合 ' || X_CONCAT_SEGS || ' 失败：' || FND_FLEX_EXT.GET_MESSAGE;
         RETURN FALSE;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '动态生成虚拟银行中转科目成功，SEGS=' ||
                                                    X_CONCAT_SEGS || '，CCID=' || X_CCID,
                                           P_MODULE => 'RESOLVE_291104_CCID',
                                           P_PACKAGE_NAME => G_PKG_NAME);
      RETURN TRUE;
   END RESOLVE_291104_CCID;

   /*===============================================================
     Program Name:   RESOLVE_DOC_SEQUENCE
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   解析付款单据类别并获取有效单据序列 ID 与序列值
     Parameters  :
                  in     P_SET_OF_BOOKS_ID      -- 账套 ID
                  in     P_PAYMENT_DATE         -- 付款日期
                  in     P_PAYMENT_METHOD_CODE  -- 付款方法（如 EFT/CHECK）
                  in     P_DOC_CATEGORY_IN      -- 付款文档上配置的单据类别（可空）
                  in     P_FETCH_NEXTVAL        -- Y=真正取 NEXTVAL，N=仅校验分配不耗号
                  out    X_DOC_CATEGORY_OUT     -- 最终生效单据类别
                  out    X_DOC_SEQUENCE_ID      -- 单据序列 ID
                  out    X_DOC_SEQUENCE_VALUE   -- 单据序列值（仅 P_FETCH_NEXTVAL='Y' 时非空）
                  out    X_ERROR_MSG            -- 失败原因
     Return      :   BOOLEAN -- TRUE=有效，FALSE=缺失或取号失败
     Description :   当既有付款文档 PAYMENT_DOC_CATEGORY 为空时，按付款方法回退
                     EFT PAY / CHECK PAY，确保付款头单据序列非空。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION RESOLVE_DOC_SEQUENCE(P_SET_OF_BOOKS_ID     IN NUMBER,
                                 P_PAYMENT_DATE        IN DATE,
                                 P_PAYMENT_METHOD_CODE IN VARCHAR2,
                                 P_DOC_CATEGORY_IN     IN VARCHAR2,
                                 P_FETCH_NEXTVAL       IN VARCHAR2,
                                 X_DOC_CATEGORY_OUT    OUT VARCHAR2,
                                 X_DOC_SEQUENCE_ID     OUT NUMBER,
                                 X_DOC_SEQUENCE_VALUE  OUT NUMBER,
                                 X_ERROR_MSG           OUT VARCHAR2) RETURN BOOLEAN IS
      L_SEQ_NAME VARCHAR2(100);
      L_SQL      VARCHAR2(500);
   BEGIN
      X_DOC_CATEGORY_OUT   := P_DOC_CATEGORY_IN;
      X_DOC_SEQUENCE_ID    := NULL;
      X_DOC_SEQUENCE_VALUE := NULL;
      X_ERROR_MSG          := NULL;

      -- 1. 付款文档未维护单据类别时，按付款方法兜底推导单据类别。
      IF X_DOC_CATEGORY_OUT IS NULL THEN
         IF UPPER(NVL(P_PAYMENT_METHOD_CODE, 'CHECK')) = 'EFT' THEN
            X_DOC_CATEGORY_OUT := 'EFT PAY';
         ELSE
            X_DOC_CATEGORY_OUT := 'CHECK PAY';
         END IF;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款文档类别为空，按付款方法(' ||
                                                       NVL(P_PAYMENT_METHOD_CODE, 'NULL') ||
                                                       ')推导回退为 ' || X_DOC_CATEGORY_OUT,
                                              P_MODULE => 'RESOLVE_DOC_SEQUENCE',
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 2. 按账套、类别及付款日期检索有效单据序列分配（兼容 METHOD_CODE 为空）。
      SELECT MAX(FADS.DOC_SEQUENCE_ID)
        INTO X_DOC_SEQUENCE_ID
        FROM FND_DOC_SEQUENCE_ASSIGNMENTS FADS
       WHERE FADS.CATEGORY_CODE = X_DOC_CATEGORY_OUT
         AND NVL(FADS.SET_OF_BOOKS_ID, P_SET_OF_BOOKS_ID) = P_SET_OF_BOOKS_ID
         AND NVL(FADS.METHOD_CODE, 'M') = 'M'
         AND P_PAYMENT_DATE BETWEEN FADS.START_DATE AND NVL(FADS.END_DATE, P_PAYMENT_DATE);

      -- 2.1 若推导类别无分配，再尝试另一种通用付款类别（CHECK PAY <-> EFT PAY）。
      IF X_DOC_SEQUENCE_ID IS NULL AND P_DOC_CATEGORY_IN IS NULL THEN
         X_DOC_CATEGORY_OUT := CASE WHEN X_DOC_CATEGORY_OUT = 'EFT PAY' THEN 'CHECK PAY' ELSE 'EFT PAY' END;
         SELECT MAX(FADS.DOC_SEQUENCE_ID)
           INTO X_DOC_SEQUENCE_ID
           FROM FND_DOC_SEQUENCE_ASSIGNMENTS FADS
          WHERE FADS.CATEGORY_CODE = X_DOC_CATEGORY_OUT
            AND NVL(FADS.SET_OF_BOOKS_ID, P_SET_OF_BOOKS_ID) = P_SET_OF_BOOKS_ID
            AND NVL(FADS.METHOD_CODE, 'M') = 'M'
            AND P_PAYMENT_DATE BETWEEN FADS.START_DATE AND NVL(FADS.END_DATE, P_PAYMENT_DATE);
      END IF;

      IF X_DOC_SEQUENCE_ID IS NULL THEN
         X_ERROR_MSG := '账套未配置有效单据序列分配，CATEGORY=' || X_DOC_CATEGORY_OUT ||
                        '，SET_OF_BOOKS_ID=' || P_SET_OF_BOOKS_ID ||
                        '，PAYMENT_DATE=' || TO_CHAR(P_PAYMENT_DATE, 'YYYY-MM-DD');
         RETURN FALSE;
      END IF;

      -- 3. 读取数据库序列名，并在正式模式下获取 NEXTVAL。
      BEGIN
         SELECT FDS.DB_SEQUENCE_NAME
           INTO L_SEQ_NAME
           FROM FND_DOCUMENT_SEQUENCES FDS
          WHERE FDS.DOC_SEQUENCE_ID = X_DOC_SEQUENCE_ID;
      EXCEPTION
         WHEN OTHERS THEN
            X_ERROR_MSG := '未找到单据序列定义，DOC_SEQUENCE_ID=' || X_DOC_SEQUENCE_ID;
            RETURN FALSE;
      END;

      IF L_SEQ_NAME IS NULL THEN
         X_ERROR_MSG := '单据序列数据库对象名为空，DOC_SEQUENCE_ID=' || X_DOC_SEQUENCE_ID;
         RETURN FALSE;
      END IF;

      IF NVL(P_FETCH_NEXTVAL, 'Y') = 'Y' THEN
         L_SQL := 'SELECT ' || L_SEQ_NAME || '.NEXTVAL FROM DUAL';
         EXECUTE IMMEDIATE L_SQL INTO X_DOC_SEQUENCE_VALUE;
         IF X_DOC_SEQUENCE_VALUE IS NULL THEN
            X_ERROR_MSG := '单据序列取号返回空值，SEQ=' || L_SEQ_NAME;
            RETURN FALSE;
         END IF;
      END IF;

      RETURN TRUE;
   EXCEPTION
      WHEN OTHERS THEN
         X_ERROR_MSG := '获取单据序列异常：' || SQLERRM;
         RETURN FALSE;
   END RESOLVE_DOC_SEQUENCE;

   /*===============================================================
     Program Name:   UPDATE_EXISTING_BANK_FLAGS
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   情形 D：通过官方 API 单向补开既有标准虚拟银行的多币种与 0 金额标志
     Parameters  :
                  in     P_BANK_ACCOUNT_ID  -- 既有标准虚拟银行账户 ID
                  in     P_NEED_MULTI_CUR   -- Y=需要补开多币种支付标志
                  in     P_NEED_ZERO_AMT    -- Y=需要补开 0 金额允许标志
                  out    X_ERROR_MSG        -- 失败原因
     Return      :   BOOLEAN -- TRUE=更新成功，FALSE=失败
     Description :   先全列读取 CE_BANK_ACCOUNTS 原值再仅将目标标志置 Y，避免
                     CE_BANK_PUB.UPDATE_BANK_ACCT 覆盖其它既有字段。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION UPDATE_EXISTING_BANK_FLAGS(P_BANK_ACCOUNT_ID IN NUMBER,
                                       P_NEED_MULTI_CUR  IN VARCHAR2,
                                       P_NEED_ZERO_AMT   IN VARCHAR2,
                                       X_ERROR_MSG       OUT VARCHAR2) RETURN BOOLEAN IS
      L_OLD      CE_BANK_ACCOUNTS%ROWTYPE;
      L_ACCT_REC CE_BANK_PUB.BANKACCT_REC_TYPE;
      L_OVN      NUMBER;
      L_RET_STS  VARCHAR2(1);
      L_MSG_CNT  NUMBER;
      L_MSG_DATA VARCHAR2(4000);
   BEGIN
      X_ERROR_MSG := NULL;

      -- 1. 锁定并全量读取原银行账户行，完整回填至 API 入参结构防止列被清零。
      SELECT *
        INTO L_OLD
        FROM CE_BANK_ACCOUNTS CBA
       WHERE CBA.BANK_ACCOUNT_ID = P_BANK_ACCOUNT_ID
         FOR UPDATE NOWAIT;

      L_OVN                                  := L_OLD.OBJECT_VERSION_NUMBER;
      L_ACCT_REC.BANK_ACCOUNT_ID             := L_OLD.BANK_ACCOUNT_ID;
      L_ACCT_REC.BRANCH_ID                   := L_OLD.BANK_BRANCH_ID;
      L_ACCT_REC.BANK_ID                     := L_OLD.BANK_ID;
      L_ACCT_REC.ACCOUNT_OWNER_PARTY_ID      := L_OLD.ACCOUNT_OWNER_PARTY_ID;
      L_ACCT_REC.ACCOUNT_OWNER_ORG_ID        := L_OLD.ACCOUNT_OWNER_ORG_ID;
      L_ACCT_REC.ACCOUNT_CLASSIFICATION      := L_OLD.ACCOUNT_CLASSIFICATION;
      L_ACCT_REC.BANK_ACCOUNT_NAME           := L_OLD.BANK_ACCOUNT_NAME;
      L_ACCT_REC.BANK_ACCOUNT_NUM            := L_OLD.BANK_ACCOUNT_NUM;
      L_ACCT_REC.CURRENCY                    := L_OLD.CURRENCY_CODE;
      L_ACCT_REC.IBAN                        := L_OLD.IBAN_NUMBER;
      L_ACCT_REC.CHECK_DIGITS                := L_OLD.CHECK_DIGITS;
      L_ACCT_REC.EFT_REQUESTER_ID            := L_OLD.EFT_REQUESTER_IDENTIFIER;
      L_ACCT_REC.SECONDARY_ACCOUNT_REFERENCE := L_OLD.SECONDARY_ACCOUNT_REFERENCE;
      L_ACCT_REC.ALTERNATE_ACCT_NAME         := L_OLD.BANK_ACCOUNT_NAME_ALT;
      L_ACCT_REC.SHORT_ACCOUNT_NAME          := L_OLD.SHORT_ACCOUNT_NAME;
      L_ACCT_REC.ACCT_TYPE                   := L_OLD.BANK_ACCOUNT_TYPE;
      L_ACCT_REC.ACCT_SUFFIX                 := L_OLD.ACCOUNT_SUFFIX;
      L_ACCT_REC.DESCRIPTION_CODE1           := L_OLD.DESCRIPTION_CODE1;
      L_ACCT_REC.DESCRIPTION_CODE2           := L_OLD.DESCRIPTION_CODE2;
      L_ACCT_REC.DESCRIPTION                 := L_OLD.DESCRIPTION;
      L_ACCT_REC.AGENCY_LOCATION_CODE        := L_OLD.AGENCY_LOCATION_CODE;
      L_ACCT_REC.AP_USE_ALLOWED_FLAG         := NVL(L_OLD.AP_USE_ALLOWED_FLAG, 'Y');
      L_ACCT_REC.AR_USE_ALLOWED_FLAG         := L_OLD.AR_USE_ALLOWED_FLAG;
      L_ACCT_REC.XTR_USE_ALLOWED_FLAG        := L_OLD.XTR_USE_ALLOWED_FLAG;
      L_ACCT_REC.PAY_USE_ALLOWED_FLAG        := L_OLD.PAY_USE_ALLOWED_FLAG;
      L_ACCT_REC.RECEIPT_MULTI_CURRENCY_FLAG := L_OLD.RECEIPT_MULTI_CURRENCY_FLAG;
      L_ACCT_REC.MAX_OUTLAY                  := L_OLD.MAX_OUTLAY;
      L_ACCT_REC.MAX_CHECK_AMOUNT            := L_OLD.MAX_CHECK_AMOUNT;
      L_ACCT_REC.MIN_CHECK_AMOUNT            := L_OLD.MIN_CHECK_AMOUNT;
      L_ACCT_REC.AP_AMOUNT_TOLERANCE         := L_OLD.AP_AMOUNT_TOLERANCE;
      L_ACCT_REC.AR_AMOUNT_TOLERANCE         := L_OLD.AR_AMOUNT_TOLERANCE;
      L_ACCT_REC.XTR_AMOUNT_TOLERANCE        := L_OLD.XTR_AMOUNT_TOLERANCE;
      L_ACCT_REC.PAY_AMOUNT_TOLERANCE        := L_OLD.PAY_AMOUNT_TOLERANCE;
      L_ACCT_REC.CE_AMOUNT_TOLERANCE         := L_OLD.CE_AMOUNT_TOLERANCE;
      L_ACCT_REC.AP_PERCENT_TOLERANCE        := L_OLD.AP_PERCENT_TOLERANCE;
      L_ACCT_REC.AR_PERCENT_TOLERANCE        := L_OLD.AR_PERCENT_TOLERANCE;
      L_ACCT_REC.XTR_PERCENT_TOLERANCE       := L_OLD.XTR_PERCENT_TOLERANCE;
      L_ACCT_REC.PAY_PERCENT_TOLERANCE       := L_OLD.PAY_PERCENT_TOLERANCE;
      L_ACCT_REC.CE_PERCENT_TOLERANCE        := L_OLD.CE_PERCENT_TOLERANCE;
      L_ACCT_REC.START_DATE                  := L_OLD.START_DATE;
      L_ACCT_REC.END_DATE                    := L_OLD.END_DATE;
      L_ACCT_REC.ACCOUNT_HOLDER_NAME_ALT     := L_OLD.ACCOUNT_HOLDER_NAME_ALT;
      L_ACCT_REC.ACCOUNT_HOLDER_NAME         := L_OLD.ACCOUNT_HOLDER_NAME;
      L_ACCT_REC.CASHFLOW_DISPLAY_ORDER      := L_OLD.CASHFLOW_DISPLAY_ORDER;
      L_ACCT_REC.POOLED_FLAG                 := L_OLD.POOLED_FLAG;
      L_ACCT_REC.MIN_TARGET_BALANCE          := L_OLD.MIN_TARGET_BALANCE;
      L_ACCT_REC.MAX_TARGET_BALANCE          := L_OLD.MAX_TARGET_BALANCE;
      L_ACCT_REC.EFT_USER_NUM                := L_OLD.EFT_USER_NUM;
      L_ACCT_REC.MASKED_ACCOUNT_NUM          := L_OLD.MASKED_ACCOUNT_NUM;
      L_ACCT_REC.MASKED_IBAN                 := L_OLD.MASKED_IBAN;
      L_ACCT_REC.INTEREST_SCHEDULE_ID        := L_OLD.INTEREST_SCHEDULE_ID;
      L_ACCT_REC.ASSET_CODE_COMBINATION_ID   := L_OLD.ASSET_CODE_COMBINATION_ID;
      L_ACCT_REC.CASH_CLEARING_CCID          := L_OLD.CASH_CLEARING_CCID;
      L_ACCT_REC.BANK_CHARGES_CCID           := L_OLD.BANK_CHARGES_CCID;
      L_ACCT_REC.BANK_ERRORS_CCID            := L_OLD.BANK_ERRORS_CCID;
      L_ACCT_REC.CASHPOOL_MIN_PAYMENT_AMT    := L_OLD.CASHPOOL_MIN_PAYMENT_AMT;
      L_ACCT_REC.CASHPOOL_MIN_RECEIPT_AMT    := L_OLD.CASHPOOL_MIN_RECEIPT_AMT;
      L_ACCT_REC.CASHPOOL_ROUND_FACTOR       := L_OLD.CASHPOOL_ROUND_FACTOR;
      L_ACCT_REC.CASHPOOL_ROUND_RULE         := L_OLD.CASHPOOL_ROUND_RULE;
      L_ACCT_REC.ATTRIBUTE_CATEGORY          := L_OLD.ATTRIBUTE_CATEGORY;
      L_ACCT_REC.ATTRIBUTE1                  := L_OLD.ATTRIBUTE1;
      L_ACCT_REC.ATTRIBUTE2                  := L_OLD.ATTRIBUTE2;
      L_ACCT_REC.ATTRIBUTE3                  := L_OLD.ATTRIBUTE3;
      L_ACCT_REC.ATTRIBUTE4                  := L_OLD.ATTRIBUTE4;
      L_ACCT_REC.ATTRIBUTE5                  := L_OLD.ATTRIBUTE5;
      L_ACCT_REC.ATTRIBUTE6                  := L_OLD.ATTRIBUTE6;
      L_ACCT_REC.ATTRIBUTE7                  := L_OLD.ATTRIBUTE7;
      L_ACCT_REC.ATTRIBUTE8                  := L_OLD.ATTRIBUTE8;
      L_ACCT_REC.ATTRIBUTE9                  := L_OLD.ATTRIBUTE9;
      L_ACCT_REC.ATTRIBUTE10                 := L_OLD.ATTRIBUTE10;
      L_ACCT_REC.ATTRIBUTE11                 := L_OLD.ATTRIBUTE11;
      L_ACCT_REC.ATTRIBUTE12                 := L_OLD.ATTRIBUTE12;
      L_ACCT_REC.ATTRIBUTE13                 := L_OLD.ATTRIBUTE13;
      L_ACCT_REC.ATTRIBUTE14                 := L_OLD.ATTRIBUTE14;
      L_ACCT_REC.ATTRIBUTE15                 := L_OLD.ATTRIBUTE15;
      L_ACCT_REC.XTR_BANK_ACCOUNT_REFERENCE  := L_OLD.XTR_BANK_ACCOUNT_REFERENCE;

      -- 2. 单向开启多币种与 0 金额标志（不关闭已开启的标志）。
      IF P_NEED_MULTI_CUR = 'Y' THEN
         L_ACCT_REC.MULTI_CURRENCY_ALLOWED_FLAG := 'Y';
         L_ACCT_REC.PAYMENT_MULTI_CURRENCY_FLAG := 'Y';
      ELSE
         L_ACCT_REC.MULTI_CURRENCY_ALLOWED_FLAG := L_OLD.MULTI_CURRENCY_ALLOWED_FLAG;
         L_ACCT_REC.PAYMENT_MULTI_CURRENCY_FLAG := L_OLD.PAYMENT_MULTI_CURRENCY_FLAG;
      END IF;

      IF P_NEED_ZERO_AMT = 'Y' THEN
         L_ACCT_REC.ZERO_AMOUNT_ALLOWED := 'Y';
      ELSE
         L_ACCT_REC.ZERO_AMOUNT_ALLOWED := L_OLD.ZERO_AMOUNT_ALLOWED;
      END IF;

      -- 3. 调用官方 CE_BANK_PUB.UPDATE_BANK_ACCT 提交标志变更。
      CE_BANK_PUB.UPDATE_BANK_ACCT(P_INIT_MSG_LIST         => FND_API.G_TRUE,
                                   P_ACCT_REC              => L_ACCT_REC,
                                   P_OBJECT_VERSION_NUMBER => L_OVN,
                                   X_RETURN_STATUS         => L_RET_STS,
                                   X_MSG_COUNT             => L_MSG_CNT,
                                   X_MSG_DATA              => L_MSG_DATA);

      IF L_RET_STS <> FND_API.G_RET_STS_SUCCESS THEN
         X_ERROR_MSG := 'CE_BANK_PUB.UPDATE_BANK_ACCT 补开标志失败：' ||
                        GET_FND_MSG_STACK(L_MSG_CNT, L_MSG_DATA);
         RETURN FALSE;
      END IF;

      RETURN TRUE;
   EXCEPTION
      WHEN OTHERS THEN
         X_ERROR_MSG := '更新既有虚拟银行标志异常：' || SQLERRM;
         RETURN FALSE;
   END UPDATE_EXISTING_BANK_FLAGS;

   /*===============================================================
     Program Name:   INSERT_STANDARD_PAYMENT_DOC
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   按标杆法人统一结构插入 CE_PAYMENT_DOCUMENTS 付款文档
     Parameters  :
                  in     P_BANK_ACCOUNT_ID -- 内部银行账户 ID
                  in     P_COMPANY_CODE    -- 公司编码
                  in     P_DOC_CATEGORY    -- 有效单据类别（CHECK PAY / EFT PAY）
                  out    X_PAY_DOC_ID      -- 新建付款文档 ID
                  out    X_ERROR_MSG       -- 失败原因
     Return      :   BOOLEAN -- TRUE=成功，FALSE=失败
     Description :   结构 100% 对齐标杆 100/102/612 法人（BLANK/N/IBY_PAY_CHK_STANDARD_1）。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION INSERT_STANDARD_PAYMENT_DOC(P_BANK_ACCOUNT_ID IN NUMBER,
                                        P_COMPANY_CODE    IN VARCHAR2,
                                        P_DOC_CATEGORY    IN VARCHAR2,
                                        X_PAY_DOC_ID      OUT NUMBER,
                                        X_ERROR_MSG       OUT VARCHAR2) RETURN BOOLEAN IS
      L_DOC_NAME VARCHAR2(100);
      L_USER_ID  NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
      L_LOGIN_ID NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);
   BEGIN
      X_PAY_DOC_ID := NULL;
      X_ERROR_MSG  := NULL;

      -- 1. 取标准序列并拼接付款文档名（<公司编码>虚拟银行-应付总账中转单据）。
      SELECT CE_PAYMENT_DOCUMENTS_S.NEXTVAL
        INTO X_PAY_DOC_ID
        FROM DUAL;

      L_DOC_NAME := SUBSTRB(TRIM(P_COMPANY_CODE) || G_VP_BANK_NAME_DISPLAY || G_VP_DOC_SUFFIX, 1, 100);

      -- 2. 按标杆结构插入付款文档行（该表零触发器）。
      INSERT INTO CE_PAYMENT_DOCUMENTS
        (PAYMENT_DOCUMENT_ID,
         PAYMENT_DOC_CATEGORY,
         PAYMENT_DOCUMENT_NAME,
         PAYMENT_INSTRUCTION_ID,
         INTERNAL_BANK_ACCOUNT_ID,
         PAPER_STOCK_TYPE,
         ATTACHED_REMITTANCE_STUB_FLAG,
         NUMBER_OF_LINES_PER_REMIT_STUB,
         NUMBER_OF_SETUP_DOCUMENTS,
         FORMAT_CODE,
         FIRST_AVAILABLE_DOCUMENT_NUM,
         LAST_AVAILABLE_DOCUMENT_NUMBER,
         LAST_ISSUED_DOCUMENT_NUMBER,
         MANUAL_PAYMENTS_ONLY_FLAG,
         INACTIVE_DATE,
         CREATED_BY,
         CREATION_DATE,
         LAST_UPDATED_BY,
         LAST_UPDATE_DATE,
         LAST_UPDATE_LOGIN,
         OBJECT_VERSION_NUMBER)
      VALUES
        (X_PAY_DOC_ID,
         P_DOC_CATEGORY,
         L_DOC_NAME,
         NULL,
         P_BANK_ACCOUNT_ID,
         'BLANK',
         'N',
         NULL,
         NULL,
         'IBY_PAY_CHK_STANDARD_1',
         1,
         NULL,
         0,
         'N',
         NULL,
         L_USER_ID,
         SYSDATE,
         L_USER_ID,
         SYSDATE,
         L_LOGIN_ID,
         1);

      RETURN TRUE;
   EXCEPTION
      WHEN OTHERS THEN
         X_PAY_DOC_ID := NULL;
         X_ERROR_MSG  := '插入 CE_PAYMENT_DOCUMENTS 失败：' || SQLERRM;
         RETURN FALSE;
   END INSERT_STANDARD_PAYMENT_DOC;

   /*===============================================================
     Program Name:   AUTO_CREATE_VIRTUAL_BANK
     Author      :   echizen_hua
     Created     :   2026-12-30
     Purpose     :   自治事务 + 单 OU 排他锁自动创建或分级补全虚拟银行四件套
     Parameters  :
                  in     P_ORG_ID           -- 业务实体 ID
                  in     P_COMPANY_CODE     -- 公司编码
                  in     P_LEGAL_ENTITY_ID  -- 法人 ID
                  in     P_SET_OF_BOOKS_ID  -- 账套 ID
                  in     P_INV_CURRENCY     -- 发票币种
                  in     P_BASE_CURRENCY    -- 账套本位币
                  in     P_PAYMENT_DATE     -- 付款日期
                  out    X_BANK_REC         -- 创建/补全后的虚拟银行信息
                  out    X_AUTO_FLAG        -- Y=执行了建户/补全，N=并发复用
                  out    X_AUTO_MSG         -- 审计详情
                  out    X_ERROR_CODE       -- 错误码（E018/E020/E023/E024/E025）
                  out    X_ERROR_MSG        -- 错误消息
     Return      :   BOOLEAN -- TRUE=成功就绪，FALSE=失败
     Description :   一法人统一唯一标准户 <公司编码>虚拟银行-应付总账中转（本位币+多币种Y+0金额Y），
                     与 CUX_ERP_CREDIT_ZERO_PAY_PKG 共用单 OU 锁 CUX_ERP_VPBANK_<ORG_ID>，
                     支持情形 A(全套新建)/B(补CBAU+CCID)/C(补付款文档)/D(单向补开标志)。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-30   echizen_hua       Creation（从 CUX_ERP_CREDIT_ZERO_PAY_PKG 移植）
   ===============================================================*/
   FUNCTION AUTO_CREATE_VIRTUAL_BANK(P_ORG_ID          IN NUMBER,
                                     P_COMPANY_CODE    IN VARCHAR2,
                                     P_LEGAL_ENTITY_ID IN NUMBER,
                                     P_SET_OF_BOOKS_ID IN NUMBER,
                                     P_INV_CURRENCY    IN VARCHAR2,
                                     P_BASE_CURRENCY   IN VARCHAR2,
                                     P_PAYMENT_DATE    IN DATE,
                                     X_BANK_REC        OUT T_BANK_REC,
                                     X_AUTO_FLAG       OUT VARCHAR2,
                                     X_AUTO_MSG        OUT VARCHAR2,
                                     X_ERROR_CODE      OUT VARCHAR2,
                                     X_ERROR_MSG       OUT VARCHAR2) RETURN BOOLEAN IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_LOCK_HANDLE   VARCHAR2(128);
      L_LOCK_RET      INTEGER;
      L_MATCH_CNT     NUMBER;
      L_CONFLICT_MSG  VARCHAR2(1000);
      L_BANK_ID       NUMBER;
      L_BRANCH_ID     NUMBER;
      L_LE_PARTY_ID   NUMBER;
      L_CCID          NUMBER;
      L_CONCAT_SEGS   VARCHAR2(200);
      L_DOC_CATEGORY  VARCHAR2(30);
      L_DUMMY_SEQ_ID  NUMBER;
      L_DUMMY_SEQ_VAL NUMBER;
      L_SUB_ERR       VARCHAR2(2000);
      L_TARGET_NORM   VARCHAR2(200) := UPPER(TRIM(P_COMPANY_CODE)) || G_VP_BANK_SUFFIX_NORM;
      L_EXIST_CBA_ID  NUMBER := NULL;
      L_EXIST_USE_ID  NUMBER := NULL;
      L_EXIST_USE_AP  VARCHAR2(1) := NULL;
      L_EXIST_USE_END DATE := NULL;
      L_EXIST_CBA_CUR VARCHAR2(15) := NULL;
      L_EXIST_MC_FLG  VARCHAR2(1) := NULL;
      L_EXIST_PMC_FLG VARCHAR2(1) := NULL;
      L_EXIST_ZR_FLG  VARCHAR2(1) := NULL;
      L_ACCT_NUM      VARCHAR2(100);
      L_DUP_NUM_CNT   NUMBER;
      L_NEW_ACCT_ID   NUMBER;
      L_NEW_USE_ID    NUMBER;
      L_NEW_DOC_ID    NUMBER;
      L_ACCT_REC      CE_BANK_PUB.BANKACCT_REC_TYPE;
      L_USE_REC       CE_BANK_PUB.BANKACCT_USE_REC_TYPE;
      L_RET_STS       VARCHAR2(1);
      L_MSG_CNT       NUMBER;
      L_MSG_DATA      VARCHAR2(4000);
      L_NEED_MC       VARCHAR2(1);
      L_NEED_ZR       VARCHAR2(1);
      L_SCENE_DESC    VARCHAR2(300);
   BEGIN
      X_BANK_REC   := NULL;
      X_AUTO_FLAG  := 'N';
      X_AUTO_MSG   := NULL;
      X_ERROR_CODE := NULL;
      X_ERROR_MSG  := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始执行虚拟银行自动新建/补全，ORG_ID=' || P_ORG_ID ||
                                                    '，COMPANY_CODE=' || P_COMPANY_CODE ||
                                                    '，INV_CUR=' || P_INV_CURRENCY ||
                                                    '，BASE_CUR=' || P_BASE_CURRENCY,
                                           P_MODULE => 'AUTO_CREATE_VIRTUAL_BANK',
                                           P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 申请单 OU 排他锁（与 CUX_ERP_CREDIT_ZERO_PAY_PKG 共用锁名），防止并发重复建户。
      DBMS_LOCK.ALLOCATE_UNIQUE(LOCKNAME   => G_VP_BANK_LOCK_PREFIX || TO_CHAR(P_ORG_ID),
                                LOCKHANDLE => L_LOCK_HANDLE);
      L_LOCK_RET := DBMS_LOCK.REQUEST(LOCKHANDLE        => L_LOCK_HANDLE,
                                      LOCKMODE          => DBMS_LOCK.X_MODE,
                                      TIMEOUT           => 30,
                                      RELEASE_ON_COMMIT => TRUE);
      IF L_LOCK_RET NOT IN (0, 4) THEN
         X_ERROR_CODE := 'E025';
         X_ERROR_MSG  := '获取虚拟银行自动建户互斥锁超时，ORG_ID=' || P_ORG_ID;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      -- 2. 拿锁后 Double-Check：若并发前序请求已建好且标志完整则直接复用。
      IF FIND_STRICT_VIRTUAL_BANK(P_ORG_ID        => P_ORG_ID,
                                  P_COMPANY_CODE  => P_COMPANY_CODE,
                                  P_INV_CURRENCY  => P_INV_CURRENCY,
                                  P_BASE_CURRENCY => P_BASE_CURRENCY,
                                  X_BANK_REC      => X_BANK_REC,
                                  X_MATCH_CNT     => L_MATCH_CNT,
                                  X_CONFLICT_MSG  => L_CONFLICT_MSG) THEN
         IF X_BANK_REC.FLAGS_READY = 'Y' THEN
            X_AUTO_FLAG := 'N';
            X_AUTO_MSG  := '并发二次复查已命中完整虚拟银行，跳过建户';
            ROLLBACK;
            RETURN TRUE;
         END IF;

         -- 2.1 情形 D：三件套完整但缺多币种付款或 0 金额标志，单向补开标志。
         L_NEED_MC := CASE
                         WHEN X_BANK_REC.BANK_CURRENCY_CODE <> P_INV_CURRENCY AND
                              (X_BANK_REC.MULTI_CURRENCY_FLAG <> 'Y' OR X_BANK_REC.PAYMENT_MULTI_CUR_FLAG <> 'Y') THEN 'Y'
                         ELSE 'N'
                      END;
         L_NEED_ZR := CASE WHEN X_BANK_REC.ZERO_AMOUNT_ALLOWED <> 'Y' THEN 'Y' ELSE 'N' END;

         IF NOT UPDATE_EXISTING_BANK_FLAGS(P_BANK_ACCOUNT_ID => X_BANK_REC.BANK_ACCOUNT_ID,
                                           P_NEED_MULTI_CUR  => L_NEED_MC,
                                           P_NEED_ZERO_AMT   => L_NEED_ZR,
                                           X_ERROR_MSG       => L_SUB_ERR) THEN
            X_ERROR_CODE := 'E024';
            X_ERROR_MSG  := L_SUB_ERR;
            ROLLBACK;
            RETURN FALSE;
         END IF;

         -- 2.2 更新后回读确认就绪并自治提交。
         IF NOT FIND_STRICT_VIRTUAL_BANK(P_ORG_ID, P_COMPANY_CODE, P_INV_CURRENCY, P_BASE_CURRENCY,
                                         X_BANK_REC, L_MATCH_CNT, L_CONFLICT_MSG) OR
            X_BANK_REC.FLAGS_READY <> 'Y' THEN
            X_ERROR_CODE := 'E024';
            X_ERROR_MSG  := '补开虚拟银行标志后复核未通过，BANK_ACCOUNT_ID=' || X_BANK_REC.BANK_ACCOUNT_ID;
            ROLLBACK;
            RETURN FALSE;
         END IF;

         X_AUTO_FLAG := 'Y';
         X_AUTO_MSG  := '情形D自动补开标志成功：BANK_ACCOUNT_ID=' || X_BANK_REC.BANK_ACCOUNT_ID ||
                        '，多币种=' || L_NEED_MC || '，0金额=' || L_NEED_ZR;
         COMMIT;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_AUTO_MSG,
                                              P_MODULE => 'AUTO_CREATE_VIRTUAL_BANK',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN TRUE;
      ELSIF L_MATCH_CNT > 1 THEN
         X_ERROR_CODE := 'E018';
         X_ERROR_MSG  := '严格规则命中多条同优先级虚拟银行冲突：' || L_CONFLICT_MSG;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      -- 3. 预检自动建户/补建所需的全部前置主数据：标杆银行分行、LE/Party、291104 科目、单据序列。
      IF P_LEGAL_ENTITY_ID IS NULL THEN
         X_ERROR_CODE := 'E023';
         X_ERROR_MSG  := '业务实体缺少 DEFAULT_LEGAL_CONTEXT_ID，无法自动创建虚拟银行，ORG_ID=' || P_ORG_ID;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      BEGIN
         SELECT XEP.PARTY_ID
           INTO L_LE_PARTY_ID
           FROM XLE_ENTITY_PROFILES XEP
          WHERE XEP.LEGAL_ENTITY_ID = P_LEGAL_ENTITY_ID;
      EXCEPTION
         WHEN OTHERS THEN
            X_ERROR_CODE := 'E023';
            X_ERROR_MSG  := '获取法人 PARTY_ID 失败，LEGAL_ENTITY_ID=' || P_LEGAL_ENTITY_ID || '：' || SQLERRM;
            ROLLBACK;
            RETURN FALSE;
      END;

      IF NOT RESOLVE_TEMPLATE_BANK_BRANCH(L_BANK_ID, L_BRANCH_ID, L_SUB_ERR) THEN
         X_ERROR_CODE := 'E023';
         X_ERROR_MSG  := L_SUB_ERR;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      IF NOT RESOLVE_291104_CCID(P_SET_OF_BOOKS_ID => P_SET_OF_BOOKS_ID,
                                 P_COMPANY_CODE    => P_COMPANY_CODE,
                                 X_CCID            => L_CCID,
                                 X_CONCAT_SEGS     => L_CONCAT_SEGS,
                                 X_ERROR_MSG       => L_SUB_ERR) THEN
         X_ERROR_CODE := 'E023';
         X_ERROR_MSG  := L_SUB_ERR;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      -- 3.1 预检单据类别与序列（优先 CHECK PAY，无分配则回退 EFT PAY，不消耗序列号）。
      IF NOT RESOLVE_DOC_SEQUENCE(P_SET_OF_BOOKS_ID     => P_SET_OF_BOOKS_ID,
                                  P_PAYMENT_DATE        => P_PAYMENT_DATE,
                                  P_PAYMENT_METHOD_CODE => 'CHECK',
                                  P_DOC_CATEGORY_IN     => NULL,
                                  P_FETCH_NEXTVAL       => 'N',
                                  X_DOC_CATEGORY_OUT    => L_DOC_CATEGORY,
                                  X_DOC_SEQUENCE_ID     => L_DUMMY_SEQ_ID,
                                  X_DOC_SEQUENCE_VALUE  => L_DUMMY_SEQ_VAL,
                                  X_ERROR_MSG           => L_SUB_ERR) THEN
         X_ERROR_CODE := 'E020';
         X_ERROR_MSG  := L_SUB_ERR;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      -- 4. 检查同法人下是否已有符合严格名称的半残缺 CBA（区分情形 A/B/C）。
      BEGIN
         SELECT BANK_ACCOUNT_ID,
                CURRENCY_CODE,
                NVL(MULTI_CURRENCY_ALLOWED_FLAG, 'N'),
                NVL(PAYMENT_MULTI_CURRENCY_FLAG, 'N'),
                NVL(ZERO_AMOUNT_ALLOWED, 'N')
           INTO L_EXIST_CBA_ID,
                L_EXIST_CBA_CUR,
                L_EXIST_MC_FLG,
                L_EXIST_PMC_FLG,
                L_EXIST_ZR_FLG
           FROM (SELECT CBA.BANK_ACCOUNT_ID,
                        CBA.CURRENCY_CODE,
                        CBA.MULTI_CURRENCY_ALLOWED_FLAG,
                        CBA.PAYMENT_MULTI_CURRENCY_FLAG,
                        CBA.ZERO_AMOUNT_ALLOWED
                   FROM CE_BANK_ACCOUNTS CBA
                  WHERE CBA.ACCOUNT_OWNER_ORG_ID = P_LEGAL_ENTITY_ID
                    AND CBA.BANK_ACCOUNT_NAME NOT LIKE '%' || G_INVALID_TAG || '%'
                    AND NVL(TRUNC(CBA.START_DATE), TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
                    AND NVL(TRUNC(CBA.END_DATE), TRUNC(SYSDATE) + 1) > TRUNC(SYSDATE)
                    AND (CBA.CURRENCY_CODE = P_INV_CURRENCY OR CBA.CURRENCY_CODE = P_BASE_CURRENCY)
                    AND UPPER(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(TRIM(CBA.BANK_ACCOUNT_NAME),
                                                                              '-',
                                                                              ''),
                                                                      '_',
                                                                      ''),
                                                              UNISTR('\2014'),
                                                              ''),
                                                      ' ',
                                                      ''),
                                              UNISTR('\3000'),
                                              ''),
                                      UNISTR('\5E10'),
                                      UNISTR('\8D26'))) = L_TARGET_NORM
                  ORDER BY CASE WHEN CBA.CURRENCY_CODE = P_BASE_CURRENCY THEN 1 ELSE 2 END,
                           CBA.BANK_ACCOUNT_ID ASC)
          WHERE ROWNUM = 1;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            L_EXIST_CBA_ID := NULL;
      END;

      IF L_EXIST_CBA_ID IS NOT NULL THEN
         -- 4.1 查该既有 CBA 是否已绑定当前 OU 的 CBAU。
         BEGIN
            SELECT CBAU.BANK_ACCT_USE_ID,
                   NVL(CBAU.AP_USE_ENABLE_FLAG, 'N'),
                   CBAU.END_DATE
              INTO L_EXIST_USE_ID,
                   L_EXIST_USE_AP,
                   L_EXIST_USE_END
              FROM CE_BANK_ACCT_USES_ALL CBAU
             WHERE CBAU.BANK_ACCOUNT_ID = L_EXIST_CBA_ID
               AND CBAU.ORG_ID          = P_ORG_ID
               AND ROWNUM               = 1;
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               L_EXIST_USE_ID := NULL;
         END;

         -- 4.2 若已有 CBAU 但被手工停用或未启用 AP，则阻断交人工确认避免静默覆盖。
         IF L_EXIST_USE_ID IS NOT NULL AND
            (L_EXIST_USE_AP <> 'Y' OR NVL(TRUNC(L_EXIST_USE_END), TRUNC(SYSDATE) + 1) <= TRUNC(SYSDATE)) THEN
            X_ERROR_CODE := 'E024';
            X_ERROR_MSG  := '已存在严格名称虚拟银行(BANK_ACCOUNT_ID=' || L_EXIST_CBA_ID ||
                            ')但当前 OU 使用权限未启用 AP 或已失效(BANK_ACCT_USE_ID=' ||
                            L_EXIST_USE_ID || ')，请人工核查';
            ROLLBACK;
            RETURN FALSE;
         END IF;

         L_NEW_ACCT_ID := L_EXIST_CBA_ID;

         -- 4.3 若既有 CBA 缺失多币种或 0 金额标志，先单向补开标志。
         L_NEED_MC := CASE
                         WHEN L_EXIST_CBA_CUR <> P_INV_CURRENCY AND
                              (L_EXIST_MC_FLG <> 'Y' OR L_EXIST_PMC_FLG <> 'Y') THEN 'Y'
                         ELSE 'N'
                      END;
         L_NEED_ZR := CASE WHEN L_EXIST_ZR_FLG <> 'Y' THEN 'Y' ELSE 'N' END;
         IF L_NEED_MC = 'Y' OR L_NEED_ZR = 'Y' THEN
            IF NOT UPDATE_EXISTING_BANK_FLAGS(L_NEW_ACCT_ID, L_NEED_MC, L_NEED_ZR, L_SUB_ERR) THEN
               X_ERROR_CODE := 'E024';
               X_ERROR_MSG  := L_SUB_ERR;
               ROLLBACK;
               RETURN FALSE;
            END IF;
         END IF;

         -- 4.4 情形 B：补挂 CBAU 与 CE_GL_ACCOUNTS_CCID。
         IF L_EXIST_USE_ID IS NULL THEN
            L_USE_REC                            := NULL;
            L_USE_REC.BANK_ACCOUNT_ID            := L_NEW_ACCT_ID;
            L_USE_REC.ORG_TYPE                   := 'OU';
            L_USE_REC.ORG_ID                     := P_ORG_ID;
            L_USE_REC.AP_USE_ENABLE_FLAG         := 'Y';
            L_USE_REC.AR_USE_ENABLE_FLAG         := 'N';
            L_USE_REC.PAY_USE_ENABLE_FLAG        := 'N';
            L_USE_REC.XTR_USE_ENABLE_FLAG        := 'N';
            L_USE_REC.AUTHORIZED_FLAG            := 'Y';
            L_USE_REC.AP_DEFAULT_SETTLEMENT_FLAG := 'N';
            L_USE_REC.DEFAULT_ACCOUNT_FLAG       := 'N';
            L_USE_REC.ASSET_CODE_COMBINATION_ID  := L_CCID;
            L_USE_REC.AP_ASSET_CCID              := L_CCID;
            L_USE_REC.CASH_CLEARING_CCID         := L_CCID;

            CE_BANK_PUB.CREATE_BANK_ACCT_USE(P_INIT_MSG_LIST => FND_API.G_TRUE,
                                             P_ACCT_USE_REC  => L_USE_REC,
                                             X_ACCT_USE_ID   => L_NEW_USE_ID,
                                             X_RETURN_STATUS => L_RET_STS,
                                             X_MSG_COUNT     => L_MSG_CNT,
                                             X_MSG_DATA      => L_MSG_DATA);
            IF L_RET_STS <> FND_API.G_RET_STS_SUCCESS THEN
               X_ERROR_CODE := 'E024';
               X_ERROR_MSG  := '情形B调用 CE_BANK_PUB.CREATE_BANK_ACCT_USE 失败：' ||
                               GET_FND_MSG_STACK(L_MSG_CNT, L_MSG_DATA);
               ROLLBACK;
               RETURN FALSE;
            END IF;
            L_SCENE_DESC := '情形B补建CBAU(' || L_NEW_USE_ID || ')';
         ELSE
            L_NEW_USE_ID := L_EXIST_USE_ID;
            L_SCENE_DESC := '情形C复用CBA/CBAU';
         END IF;

         -- 4.5 情形 B/C：检查是否缺有效付款文档，缺失则按标杆结构补插。
         SELECT MAX(CPD.PAYMENT_DOCUMENT_ID)
           INTO L_NEW_DOC_ID
           FROM CE_PAYMENT_DOCUMENTS CPD
          WHERE CPD.INTERNAL_BANK_ACCOUNT_ID = L_NEW_ACCT_ID
            AND CPD.INACTIVE_DATE IS NULL;

         IF L_NEW_DOC_ID IS NULL THEN
            IF NOT INSERT_STANDARD_PAYMENT_DOC(P_BANK_ACCOUNT_ID => L_NEW_ACCT_ID,
                                               P_COMPANY_CODE    => P_COMPANY_CODE,
                                               P_DOC_CATEGORY    => L_DOC_CATEGORY,
                                               X_PAY_DOC_ID      => L_NEW_DOC_ID,
                                               X_ERROR_MSG       => L_SUB_ERR) THEN
               X_ERROR_CODE := 'E024';
               X_ERROR_MSG  := L_SUB_ERR;
               ROLLBACK;
               RETURN FALSE;
            END IF;
            L_SCENE_DESC := L_SCENE_DESC || '+补建CPD(' || L_NEW_DOC_ID || ')';
         END IF;
      ELSE
         -- 5. 情形 A：完全不存在严格标准户，按标杆 100 法人结构全套自动创建本位币多币种虚拟银行。
         -- 5.1 生成全局不碰撞账号：<公司编码>291104（如碰撞则顺延 -N）。
         L_ACCT_NUM := TRIM(P_COMPANY_CODE) || G_ACCRUAL_GL_SEG3;
         FOR I IN 0 .. 20 LOOP
            SELECT COUNT(1)
              INTO L_DUP_NUM_CNT
              FROM CE_BANK_ACCOUNTS CBA
             WHERE CBA.BANK_BRANCH_ID   = L_BRANCH_ID
               AND CBA.BANK_ACCOUNT_NUM = L_ACCT_NUM
               AND CBA.CURRENCY_CODE    = P_BASE_CURRENCY;
            EXIT WHEN L_DUP_NUM_CNT = 0;
            L_ACCT_NUM := TRIM(P_COMPANY_CODE) || G_ACCRUAL_GL_SEG3 || '-' || TO_CHAR(I + 1);
         END LOOP;

         -- 5.2 调用 CE_BANK_PUB.CREATE_BANK_ACCT 创建本位币多币种内部虚拟银行账户。
         L_ACCT_REC                             := NULL;
         L_ACCT_REC.BANK_ID                     := L_BANK_ID;
         L_ACCT_REC.BRANCH_ID                   := L_BRANCH_ID;
         L_ACCT_REC.ACCOUNT_OWNER_ORG_ID        := P_LEGAL_ENTITY_ID;
         L_ACCT_REC.ACCOUNT_OWNER_PARTY_ID      := L_LE_PARTY_ID;
         L_ACCT_REC.ACCOUNT_CLASSIFICATION      := 'INTERNAL';
         L_ACCT_REC.BANK_ACCOUNT_NAME           := SUBSTRB(TRIM(P_COMPANY_CODE) || G_VP_BANK_NAME_DISPLAY, 1, 80);
         L_ACCT_REC.BANK_ACCOUNT_NUM            := L_ACCT_NUM;
         L_ACCT_REC.CURRENCY                    := P_BASE_CURRENCY;
         L_ACCT_REC.MULTI_CURRENCY_ALLOWED_FLAG := 'Y';
         L_ACCT_REC.PAYMENT_MULTI_CURRENCY_FLAG := 'Y';
         L_ACCT_REC.RECEIPT_MULTI_CURRENCY_FLAG := 'N';
         L_ACCT_REC.ZERO_AMOUNT_ALLOWED         := 'Y';
         L_ACCT_REC.AP_USE_ALLOWED_FLAG         := 'Y';
         L_ACCT_REC.AR_USE_ALLOWED_FLAG         := 'N';
         L_ACCT_REC.PAY_USE_ALLOWED_FLAG        := 'N';
         L_ACCT_REC.XTR_USE_ALLOWED_FLAG        := NULL;
         L_ACCT_REC.POOLED_FLAG                 := 'N';
         L_ACCT_REC.START_DATE                  := NULL;
         L_ACCT_REC.END_DATE                    := NULL;
         L_ACCT_REC.ASSET_CODE_COMBINATION_ID   := L_CCID;
         L_ACCT_REC.CASH_CLEARING_CCID          := L_CCID;
         L_ACCT_REC.DESCRIPTION                 := 'CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG自动创建';

         CE_BANK_PUB.CREATE_BANK_ACCT(P_INIT_MSG_LIST => FND_API.G_TRUE,
                                      P_ACCT_REC      => L_ACCT_REC,
                                      X_ACCT_ID       => L_NEW_ACCT_ID,
                                      X_RETURN_STATUS => L_RET_STS,
                                      X_MSG_COUNT     => L_MSG_CNT,
                                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RET_STS <> FND_API.G_RET_STS_SUCCESS OR L_NEW_ACCT_ID IS NULL THEN
            X_ERROR_CODE := 'E024';
            X_ERROR_MSG  := '情形A调用 CE_BANK_PUB.CREATE_BANK_ACCT 失败：' ||
                            GET_FND_MSG_STACK(L_MSG_CNT, L_MSG_DATA);
            ROLLBACK;
            RETURN FALSE;
         END IF;

         -- 5.3 调用 CE_BANK_PUB.CREATE_BANK_ACCT_USE 绑定 OU 使用权限并自动写入 CE_GL_ACCOUNTS_CCID。
         L_USE_REC                            := NULL;
         L_USE_REC.BANK_ACCOUNT_ID            := L_NEW_ACCT_ID;
         L_USE_REC.ORG_TYPE                   := 'OU';
         L_USE_REC.ORG_ID                     := P_ORG_ID;
         L_USE_REC.AP_USE_ENABLE_FLAG         := 'Y';
         L_USE_REC.AR_USE_ENABLE_FLAG         := 'N';
         L_USE_REC.PAY_USE_ENABLE_FLAG        := 'N';
         L_USE_REC.XTR_USE_ENABLE_FLAG        := 'N';
         L_USE_REC.AUTHORIZED_FLAG            := 'Y';
         L_USE_REC.AP_DEFAULT_SETTLEMENT_FLAG := 'N';
         L_USE_REC.DEFAULT_ACCOUNT_FLAG       := 'N';
         L_USE_REC.ASSET_CODE_COMBINATION_ID  := L_CCID;
         L_USE_REC.AP_ASSET_CCID              := L_CCID;
         L_USE_REC.CASH_CLEARING_CCID         := L_CCID;

         CE_BANK_PUB.CREATE_BANK_ACCT_USE(P_INIT_MSG_LIST => FND_API.G_TRUE,
                                          P_ACCT_USE_REC  => L_USE_REC,
                                          X_ACCT_USE_ID   => L_NEW_USE_ID,
                                          X_RETURN_STATUS => L_RET_STS,
                                          X_MSG_COUNT     => L_MSG_CNT,
                                          X_MSG_DATA      => L_MSG_DATA);
         IF L_RET_STS <> FND_API.G_RET_STS_SUCCESS OR L_NEW_USE_ID IS NULL THEN
            X_ERROR_CODE := 'E024';
            X_ERROR_MSG  := '情形A调用 CE_BANK_PUB.CREATE_BANK_ACCT_USE 失败：' ||
                            GET_FND_MSG_STACK(L_MSG_CNT, L_MSG_DATA);
            ROLLBACK;
            RETURN FALSE;
         END IF;

         -- 5.4 按标杆结构创建付款文档 CE_PAYMENT_DOCUMENTS。
         IF NOT INSERT_STANDARD_PAYMENT_DOC(P_BANK_ACCOUNT_ID => L_NEW_ACCT_ID,
                                            P_COMPANY_CODE    => P_COMPANY_CODE,
                                            P_DOC_CATEGORY    => L_DOC_CATEGORY,
                                            X_PAY_DOC_ID      => L_NEW_DOC_ID,
                                            X_ERROR_MSG       => L_SUB_ERR) THEN
            X_ERROR_CODE := 'E024';
            X_ERROR_MSG  := L_SUB_ERR;
            ROLLBACK;
            RETURN FALSE;
         END IF;

         L_SCENE_DESC := '情形A全套新建：ACCT=' || L_NEW_ACCT_ID ||
                         '/USE=' || L_NEW_USE_ID ||
                         '/DOC=' || L_NEW_DOC_ID ||
                         '/CUR=' || P_BASE_CURRENCY;
      END IF;

      -- 6. 回读验证新建/补全后的三件套满足严格查找且标志完整，自治提交释放锁。
      IF NOT FIND_STRICT_VIRTUAL_BANK(P_ORG_ID, P_COMPANY_CODE, P_INV_CURRENCY, P_BASE_CURRENCY,
                                      X_BANK_REC, L_MATCH_CNT, L_CONFLICT_MSG) OR
         X_BANK_REC.FLAGS_READY <> 'Y' THEN
         X_ERROR_CODE := 'E024';
         X_ERROR_MSG  := '自动建户/补全后回读复核失败(' || L_SCENE_DESC || ')：MATCH_CNT=' || L_MATCH_CNT;
         ROLLBACK;
         RETURN FALSE;
      END IF;

      X_AUTO_FLAG := 'Y';
      X_AUTO_MSG  := SUBSTRB(L_SCENE_DESC || '/CCID=' || L_CCID || '(' || L_CONCAT_SEGS ||
                             ')/CAT=' || L_DOC_CATEGORY,
                             1,
                             500);
      COMMIT;
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '虚拟银行自动建户/补全完成：' || X_AUTO_MSG,
                                           P_MODULE => 'AUTO_CREATE_VIRTUAL_BANK',
                                           P_PACKAGE_NAME => G_PKG_NAME);
      RETURN TRUE;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         X_ERROR_CODE := 'E024';
         X_ERROR_MSG  := '自动创建虚拟银行异常：' || SQLERRM || ' - ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MSG,
                                              P_MODULE => 'AUTO_CREATE_VIRTUAL_BANK',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN FALSE;
   END AUTO_CREATE_VIRTUAL_BANK;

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
     Description :   按单张或批量 CREDIT 反冲发票生成 0 金额付款，付款行关联正负两张 AP 发票；
                     虚拟银行缺失或缺多币种/0金额标志时经单 OU 排他锁自治事务按标杆结构自动新建或补全。
                     仅在正反票全部校验通过后解除原始费控冻结，解冻与付款共用单票事务。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-29   echizen_hua       Creation
     V1.1      2026-06-29   echizen_hua       支持批量处理未完成反冲发票，付款日期改取反冲发票 GL_DATE
     V1.2      2026-07-31   liguanhua         支持同汇率外币；虚拟银行账户按发票币种匹配，账户名规范化比较
     V1.3      2026-07-31   liguanhua         付款计划方向校验排除冻结行(HOLD_FLAG=Y)后按非冻结合计校验
     V1.4      2026-09-04   liguanhua         放宽反冲发票类型校验，兼容EXPENSE REPORT发票
     V1.5      2026-12-30   echizen_hua       移植ERP包虚拟银行自动新建/补全(情形A/B/C/D)与单据序列兜底，AP期间校验前置并过滤调整期，缓存并发请求ID
     V1.6      2026-12-30   echizen_hua       方案 B：正数票、反冲票同时校验冻结来源，付款前逐行解冻，不单独提交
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
      L_REQ_ID               NUMBER;
      L_CHECK_ID             NUMBER;
      L_CHECK_NUMBER         NUMBER;
      L_PAYMENT_ID           NUMBER;
      L_BANK_REC             T_BANK_REC;
      L_BANK_MATCH_CNT       NUMBER;
      L_BANK_CONFLICT        VARCHAR2(1000);
      L_AUTO_BANK_FLAG       VARCHAR2(1) := 'N';
      L_AUTO_BANK_MSG        VARCHAR2(1000);
      L_SUB_ERR_CODE         VARCHAR2(30);
      L_SUB_ERR_MSG          VARCHAR2(2000);
      L_BANK_ACCOUNT_ID      NUMBER;
      L_BANK_ACCT_USE_ID     NUMBER;
      L_BANK_ACCOUNT_NAME    CE_BANK_ACCOUNTS.BANK_ACCOUNT_NAME%TYPE;
      L_BANK_ACCOUNT_NUM     CE_BANK_ACCOUNTS.BANK_ACCOUNT_NUM%TYPE;
      L_BANK_ACCOUNT_TYPE    CE_BANK_ACCOUNTS.BANK_ACCOUNT_TYPE%TYPE;
      L_PAYMENT_DOCUMENT_ID  CE_PAYMENT_DOCUMENTS.PAYMENT_DOCUMENT_ID%TYPE;
      L_PAYMENT_DOC_CATEGORY CE_PAYMENT_DOCUMENTS.PAYMENT_DOC_CATEGORY%TYPE;
      L_DOC_SEQUENCE_ID      NUMBER;
      L_DOC_SEQUENCE_VALUE   NUMBER;
      L_SUCCESS_MSG          VARCHAR2(1000);
      L_DUP_COUNT            NUMBER;
      L_SCHEDULE_COUNT       NUMBER;
      L_UNHOLD_COUNT         PLS_INTEGER := 0;
      L_SAFE_COUNT           PLS_INTEGER;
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

      /*===============================================================
        Program Name:   VALIDATE_SCHEDULE_DIRECTION
        Author      :   echizen_hua
        Created     :   2026-06-29
        Purpose     :   核实费控冻结来源，预判解冻后的付款计划方向
        Parameters  :   IN P_INV_LINES   -- 当前发票已锁定的非零余额计划
                        IN P_EXPECT_SIGN -- 正数票 1，反冲票 -1
                        IN P_ROLE        -- 发票角色
        Return      :   无
        Description :   冻结行逐条核验并锁定原接口行；不改 AP，任一行不合格则整对拒绝。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.6      2026-12-30   echizen_hua       按拟解冻后的全部计划合计校验方向
      ===============================================================*/
      PROCEDURE VALIDATE_SCHEDULE_DIRECTION(P_INV_LINES IN T_INV_TAB,
                                            P_EXPECT_SIGN IN NUMBER,
                                            P_ROLE        IN VARCHAR2) IS
         L_LINE            T_INV_REC;
         L_CPS_ID          CUX_PAYMENT_SCHEDULES.INTERFACE_ID%TYPE;
         L_MERGE_REMAINING NUMBER := 0;
      BEGIN
         -- 1. LOAD_AP_INVOICE 已锁定全部待付行；即使只有部分冻结，也不能跳过来源校验。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_ROLE || '开始校验付款计划，发票=' ||
            P_INV_LINES(1).INVOICE_NUM || '，行数=' || P_INV_LINES.COUNT,
            P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         FOR I IN 1 .. P_INV_LINES.COUNT LOOP
            L_LINE := P_INV_LINES(I);
            IF L_LINE.HOLD_FLAG = 'Y' THEN
               -- 1.1 费控冻结按原 CREATE 行单独生成，禁止用合并行、模糊匹配或仅凭 HOLD_FLAG 解冻。
               --     票次非空必须一致；历史空票次也必须由同公司、同发票、唯一来源、同金额定位。
               BEGIN
                  SELECT CPS.INTERFACE_ID
                    INTO L_CPS_ID
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                    JOIN CUX_PAYMENT_SCHEDULES CPS ON CPS.SOURCE_ID = APS.ATTRIBUTE2
                   WHERE APS.INVOICE_ID = L_LINE.INVOICE_ID
                     AND APS.PAYMENT_NUM = L_LINE.PAYMENT_NUM
                     AND APS.HOLD_FLAG = 'Y'
                     AND APS.AMOUNT_REMAINING = L_LINE.AMOUNT_REMAINING
                     AND APS.GROSS_AMOUNT = APS.AMOUNT_REMAINING
                     AND APS.LAST_UPDATED_BY = APS.CREATED_BY
                     AND APS.LAST_UPDATE_DATE = APS.CREATION_DATE
                     AND CPS.SOURCE_CODE = G_DOC_SOURCE
                     AND CPS.ORG_ID = L_COMPANY_CODE
                     AND CPS.EXPENSE_DOC_NUM = L_LINE.INVOICE_NUM
                     AND (CPS.APS_PAYMENT_NUM IS NULL OR CPS.APS_PAYMENT_NUM = APS.PAYMENT_NUM)
                     AND (CPS.VENDOR_ID IS NULL OR CPS.VENDOR_ID = L_LINE.VENDOR_ID)
                     AND (CPS.VENDOR_SITE_ID IS NULL OR CPS.VENDOR_SITE_ID = L_LINE.VENDOR_SITE_ID)
                     AND CPS.CURRENCY_CODE = L_LINE.CURRENCY_CODE
                     AND CPS.PAYMENT_AMOUNT = APS.AMOUNT_REMAINING
                     AND CPS.UPDATE_FLAG = 'N'
                     AND CPS.FROZEN_FLAG = 'Y'
                     AND CPS.INT_STATUS = CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_SUCCESS
                     AND CPS.PAYMENT_RESULT_STATUS IS NULL
                     AND NOT EXISTS (SELECT 1
                            FROM AP_PAYMENT_SCHEDULES_ALL OTHER_APS
                           WHERE OTHER_APS.INVOICE_ID = APS.INVOICE_ID
                             AND OTHER_APS.ATTRIBUTE2 = APS.ATTRIBUTE2
                             AND OTHER_APS.PAYMENT_NUM <> APS.PAYMENT_NUM)
                     FOR UPDATE OF CPS.FROZEN_FLAG NOWAIT;
               EXCEPTION
                  -- 1.2 找不到唯一原始冻结记录或锁被占用时，不允许付款循环清掉该行余额。
                  WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
                     RAISE_APPLICATION_ERROR(-20004, P_ROLE || '无法确认唯一且未经修改的费控冻结计划，发票=' ||
                        L_LINE.INVOICE_NUM || '，付款计划号=' || L_LINE.PAYMENT_NUM);
                  WHEN OTHERS THEN
                     IF SQLCODE = -54 THEN
                        RAISE_APPLICATION_ERROR(-20003, P_ROLE || '费控冻结计划正在处理，请稍后重试，发票=' ||
                           L_LINE.INVOICE_NUM || '，付款计划号=' || L_LINE.PAYMENT_NUM);
                     END IF;
                     RAISE;
               END;
               L_UNHOLD_COUNT := L_UNHOLD_COUNT + 1;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_ROLE || '拟解冻，发票=' || L_LINE.INVOICE_NUM ||
                  '，付款计划号=' || L_LINE.PAYMENT_NUM || '，INTERFACE_ID=' || L_CPS_ID ||
                  '，余额=' || L_LINE.AMOUNT_REMAINING, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            END IF;

            -- 2. 已确认的冻结行按拟解冻状态计入合计；保留原始标记供付款前精确更新。
            L_MERGE_REMAINING := L_MERGE_REMAINING + L_LINE.AMOUNT_REMAINING;
         END LOOP;

         -- 3. 仍按合并金额判断方向，兼容同一张发票内的正负拆分行。
         IF (P_EXPECT_SIGN > 0 AND ROUND(L_MERGE_REMAINING, 2) <= 0) OR
            (P_EXPECT_SIGN < 0 AND ROUND(L_MERGE_REMAINING, 2) >= 0) THEN
            RAISE_APPLICATION_ERROR(-20004, P_ROLE || '付款计划合并余额方向异常，发票=' ||
               P_INV_LINES(1).INVOICE_NUM || '，行数=' || P_INV_LINES.COUNT || '，MERGE_REMAINING=' || L_MERGE_REMAINING);
         END IF;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_ROLE || '付款计划校验完成，发票=' ||
            P_INV_LINES(1).INVOICE_NUM || '，合计余额=' || L_MERGE_REMAINING,
            P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
      END VALIDATE_SCHEDULE_DIRECTION;

      /*===============================================================
        Program Name:   RELEASE_HEC_HOLDS
        Author      :   echizen_hua
        Created     :   2026-12-30
        Purpose     :   解除本次零金额付款已核准的费控冻结计划
        Parameters  :   IN P_INV_LINES -- 已锁定并完成来源校验的付款计划
        Return      :   无
        Description :   不改金额、不拆行、不提交；任何失败由单票外层回滚后写错。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.6      2026-12-30   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE RELEASE_HEC_HOLDS(P_INV_LINES IN T_INV_TAB) IS
         L_LINE T_INV_REC;
      BEGIN
         -- 1. 仅更新锁内读到的冻结行，不处理已付清行或新出现的计划。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始解冻零付计划，发票=' || P_INV_LINES(1).INVOICE_NUM,
            P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         FOR I IN 1 .. P_INV_LINES.COUNT LOOP
            L_LINE := P_INV_LINES(I);
            IF L_LINE.HOLD_FLAG = 'Y' THEN
               -- 1.1 按原发票 ID、票次和余额更新；复核资金占用和未释放暂挂。
               UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                  SET APS.HOLD_FLAG         = 'N',
                      APS.LAST_UPDATE_DATE  = SYSDATE,
                      APS.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                      APS.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                WHERE APS.INVOICE_ID = L_LINE.INVOICE_ID
                  AND APS.PAYMENT_NUM = L_LINE.PAYMENT_NUM
                  AND APS.HOLD_FLAG = 'Y'
                  AND APS.AMOUNT_REMAINING = L_LINE.AMOUNT_REMAINING
                  AND APS.AMOUNT_REMAINING <> 0
                  AND APS.PAYMENT_STATUS_FLAG = 'N'
                  AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                  AND APS.CHECKRUN_ID IS NULL
                  AND APS.IBY_HOLD_REASON IS NULL
                  AND NOT EXISTS (SELECT 1 FROM AP_HOLDS_ALL AH
                                   WHERE AH.INVOICE_ID IN (L_POS_INV.INVOICE_ID, L_CREDIT_INV.INVOICE_ID)
                                     AND AH.RELEASE_LOOKUP_CODE IS NULL);

               -- 1.2 此处不可调用会提交状态的 RAISE_ERROR，须先回滚双方已解冻的行。
               IF SQL%ROWCOUNT <> 1 THEN
                  RAISE_APPLICATION_ERROR(-20006, '冻结计划状态或余额已变化，发票=' ||
                     L_LINE.INVOICE_NUM || '，付款计划号=' || L_LINE.PAYMENT_NUM);
               END IF;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '零付计划已解冻待提交，发票=' ||
                  L_LINE.INVOICE_NUM || '，付款计划号=' || L_LINE.PAYMENT_NUM || '，余额=' || L_LINE.AMOUNT_REMAINING,
                  P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            END IF;
         END LOOP;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '零付计划解冻检查结束，发票=' || P_INV_LINES(1).INVOICE_NUM,
            P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
      END RELEASE_HEC_HOLDS;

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

      -- 1.0 非批量递归子调用时先缓存顶层并发请求 ID，防止 INIT_AP_RESP_CONTEXT 调 APPS_INITIALIZE 后将其重置为 -1。
      IF NOT G_BATCH_MODE THEN
         IF NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) > 0 THEN
            G_CONC_REQUEST_ID := FND_GLOBAL.CONC_REQUEST_ID;
         ELSE
            G_CONC_REQUEST_ID := -1;
         END IF;
      END IF;
      L_REQ_ID := CASE
                     WHEN NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) > 0 THEN FND_GLOBAL.CONC_REQUEST_ID
                     ELSE G_CONC_REQUEST_ID
                  END;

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

         G_BATCH_MODE := TRUE;
         BEGIN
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
            G_BATCH_MODE := FALSE;
         EXCEPTION
            WHEN OTHERS THEN
               G_BATCH_MODE := FALSE;
               RAISE;
         END;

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

      -- 4.5 仅对需要解冻的发票对加严校验。付款会遍历双方全部非零余额行，不能遗漏混合计划中的非冻结行。
      IF L_UNHOLD_COUNT > 0 THEN
         SELECT COUNT(*)
           INTO L_SAFE_COUNT
           FROM AP_PAYMENT_SCHEDULES_ALL APS
           JOIN AP_INVOICES_ALL AI ON AI.INVOICE_ID = APS.INVOICE_ID
          WHERE APS.INVOICE_ID IN (L_POS_INV.INVOICE_ID, L_CREDIT_INV.INVOICE_ID)
            AND AI.ORG_ID = L_ORG_ID
            AND APS.ORG_ID = AI.ORG_ID
            AND AI.SOURCE = CUX_PROCESS_DOC_HEC_UTIL_PKG.G_AP_IMPORT_SOURCE
            AND AI.CANCELLED_DATE IS NULL
            AND APS.AMOUNT_REMAINING <> 0
            AND APS.PAYMENT_STATUS_FLAG = 'N'
            AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
            AND APS.CHECKRUN_ID IS NULL
            AND APS.IBY_HOLD_REASON IS NULL
            AND NOT EXISTS (SELECT 1 FROM AP_HOLDS_ALL AH
                             WHERE AH.INVOICE_ID = AI.INVOICE_ID
                               AND AH.RELEASE_LOOKUP_CODE IS NULL);
         IF L_SAFE_COUNT <> L_SCHEDULE_COUNT THEN
            RAISE_APPLICATION_ERROR(-20006, '不能自动解冻：请核查发票来源、暂挂、已支付或资金占用，正数票=' ||
               L_POSITIVE_INVOICE_NUM || '，反冲票=' || L_INVOICE_NUM || '，可用/待付行数=' ||
               L_SAFE_COUNT || '/' || L_SCHEDULE_COUNT);
         END IF;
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

      -- 6. 校验 AP 打开期间并获取/自动创建虚拟银行账户与付款文档。
      -- 6.1 AP 打开期间校验前置在自动建户之前，并排除调整期(ADJUSTMENT_PERIOD_FLAG='N')，
      --      避免关期失败单据误触发自治建户及年末调整期命中多行。
      BEGIN
         SELECT GPS.PERIOD_NAME
           INTO L_PERIOD_NAME
           FROM GL_PERIOD_STATUSES GPS,
                FND_APPLICATION FA
          WHERE GPS.SET_OF_BOOKS_ID        = L_POS_INV.SET_OF_BOOKS_ID
            AND GPS.APPLICATION_ID         = FA.APPLICATION_ID
            AND FA.APPLICATION_SHORT_NAME  = 'SQLAP'
            AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
            AND GPS.CLOSING_STATUS         = 'O'
            AND L_PAYMENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
      EXCEPTION
         WHEN OTHERS THEN
            RAISE_ERROR('付款日期对应的 AP 会计期间未打开，PAYMENT_DATE=' ||
                        TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') ||
                        '，SET_OF_BOOKS_ID=' || L_POS_INV.SET_OF_BOOKS_ID);
            RETURN;
      END;

      -- 6.2 一法人一户多币种严格规则查找虚拟银行；未命中或缺少多币种/0金额标志时，
      --      走自治事务 + 单 OU 排他锁分级自动新建/补全（情形 A/B/C/D）。
      IF FIND_STRICT_VIRTUAL_BANK(P_ORG_ID        => L_ORG_ID,
                                  P_COMPANY_CODE  => TO_CHAR(L_COMPANY_CODE),
                                  P_INV_CURRENCY  => L_POS_INV.CURRENCY_CODE,
                                  P_BASE_CURRENCY => L_BASE_CURRENCY_CODE,
                                  X_BANK_REC      => L_BANK_REC,
                                  X_MATCH_CNT     => L_BANK_MATCH_CNT,
                                  X_CONFLICT_MSG  => L_BANK_CONFLICT)
         AND L_BANK_REC.FLAGS_READY = 'Y' THEN
         NULL;
      ELSIF L_BANK_MATCH_CNT > 1 THEN
         RAISE_ERROR('虚拟银行账户或付款文档存在多条同优先级冲突，无法确定唯一账户，期望账户=' ||
                     TO_CHAR(L_COMPANY_CODE) || G_VP_BANK_NAME_DISPLAY ||
                     '，币种=' || L_POS_INV.CURRENCY_CODE ||
                     '，ORG_ID=' || L_ORG_ID ||
                     '，' || L_BANK_CONFLICT);
         RETURN;
      ELSE
         IF NOT AUTO_CREATE_VIRTUAL_BANK(P_ORG_ID          => L_ORG_ID,
                                         P_COMPANY_CODE    => TO_CHAR(L_COMPANY_CODE),
                                         P_LEGAL_ENTITY_ID => L_LEGAL_ENTITY_ID,
                                         P_SET_OF_BOOKS_ID => L_POS_INV.SET_OF_BOOKS_ID,
                                         P_INV_CURRENCY    => L_POS_INV.CURRENCY_CODE,
                                         P_BASE_CURRENCY   => L_BASE_CURRENCY_CODE,
                                         P_PAYMENT_DATE    => L_PAYMENT_DATE,
                                         X_BANK_REC        => L_BANK_REC,
                                         X_AUTO_FLAG       => L_AUTO_BANK_FLAG,
                                         X_AUTO_MSG        => L_AUTO_BANK_MSG,
                                         X_ERROR_CODE      => L_SUB_ERR_CODE,
                                         X_ERROR_MSG       => L_SUB_ERR_MSG) THEN
            RAISE_ERROR('自动新建或补全虚拟银行账户失败[' || NVL(L_SUB_ERR_CODE, 'E024') ||
                        ']，期望账户=' || TO_CHAR(L_COMPANY_CODE) || G_VP_BANK_NAME_DISPLAY ||
                        '，币种=' || L_POS_INV.CURRENCY_CODE ||
                        '，ORG_ID=' || L_ORG_ID ||
                        '，原因：' || L_SUB_ERR_MSG);
            RETURN;
         END IF;
      END IF;

      L_BANK_ACCOUNT_ID      := L_BANK_REC.BANK_ACCOUNT_ID;
      L_BANK_ACCT_USE_ID     := L_BANK_REC.BANK_ACCT_USE_ID;
      L_BANK_ACCOUNT_NAME    := L_BANK_REC.BANK_ACCOUNT_NAME;
      L_BANK_ACCOUNT_NUM     := L_BANK_REC.BANK_ACCOUNT_NUM;
      L_BANK_ACCOUNT_TYPE    := L_BANK_REC.BANK_ACCOUNT_TYPE;
      L_PAYMENT_DOCUMENT_ID  := L_BANK_REC.PAYMENT_DOCUMENT_ID;
      L_PAYMENT_DOC_CATEGORY := L_BANK_REC.PAYMENT_DOC_CATEGORY;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '反冲发票0金额付款取用虚拟银行账户，BANK_ACCOUNT_ID=' ||
                                                    L_BANK_ACCOUNT_ID || '，账户名=' ||
                                                    L_BANK_ACCOUNT_NAME || '，账户币种=' ||
                                                    L_BANK_REC.BANK_CURRENCY_CODE || '，发票币种=' ||
                                                    L_POS_INV.CURRENCY_CODE ||
                                                    CASE WHEN L_AUTO_BANK_FLAG = 'Y' THEN '，自动建户/补全=' || L_AUTO_BANK_MSG ELSE '' END,
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

      -- 7. 生成付款号、单据序列（含空类别回退兜底）和付款头。
      IF NOT RESOLVE_DOC_SEQUENCE(P_SET_OF_BOOKS_ID     => L_POS_INV.SET_OF_BOOKS_ID,
                                  P_PAYMENT_DATE        => L_PAYMENT_DATE,
                                  P_PAYMENT_METHOD_CODE => L_POS_INV.PAYMENT_METHOD_CODE,
                                  P_DOC_CATEGORY_IN     => L_PAYMENT_DOC_CATEGORY,
                                  P_FETCH_NEXTVAL       => 'Y',
                                  X_DOC_CATEGORY_OUT    => L_PAYMENT_DOC_CATEGORY,
                                  X_DOC_SEQUENCE_ID     => L_DOC_SEQUENCE_ID,
                                  X_DOC_SEQUENCE_VALUE  => L_DOC_SEQUENCE_VALUE,
                                  X_ERROR_MSG           => L_SUB_ERR_MSG) THEN
         RAISE_ERROR('获取反冲发票0金额付款单据序列失败：' || L_SUB_ERR_MSG);
         RETURN;
      END IF;

      SELECT AP_CHECKS_S.NEXTVAL INTO L_CHECK_ID FROM DUAL;
      SELECT CUX_AP_CHECK_NUMBER_S.NEXTVAL INTO L_CHECK_NUMBER FROM DUAL;
      SELECT IBY_PAYMENTS_ALL_S.NEXTVAL INTO L_PAYMENT_ID FROM DUAL;

      -- 7.1 所有可能回写并提交错误状态的前置校验已经结束。解冻和付款同事务，异常统一回滚。
      IF L_UNHOLD_COUNT > 0 THEN
         RELEASE_HEC_HOLDS(L_POS_INV_LINES);
         RELEASE_HEC_HOLDS(L_CREDIT_INV_LINES);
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
                                                   X_REQUEST_ID                  => L_REQ_ID,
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

      L_SUCCESS_MSG := SUBSTRB('反冲发票0金额付款创建成功，CHECK_ID=' ||
                               L_CHECK_ID || '，CHECK_NUMBER=' || L_CHECK_NUMBER ||
                               CASE WHEN L_UNHOLD_COUNT > 0 THEN '，费控解冻行数=' || L_UNHOLD_COUNT END ||
                               CASE
                                  WHEN L_AUTO_BANK_FLAG = 'Y' THEN '，自动建户/补全=' || L_AUTO_BANK_MSG
                                  ELSE ''
                               END,
                               1,
                               1000);

      UPDATE_CREDIT_ZERO_PAY_STATUS(P_INVOICE_INTERFACE_ID => L_INTERFACE_ID,
                                    P_STATUS               => G_CREDIT_ZERO_PAY_OK,
                                    P_MSG                  => L_SUCCESS_MSG,
                                    P_DO_COMMIT            => 'N');

      COMMIT;
      ERRBUF := L_SUCCESS_MSG;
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
