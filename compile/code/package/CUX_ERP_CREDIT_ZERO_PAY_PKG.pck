CREATE OR REPLACE PACKAGE "APPS"."CUX_ERP_CREDIT_ZERO_PAY_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_ERP_CREDIT_ZERO_PAY_PKG
   *    Author      :   echizen_hua
   *    Created     :   2026-12-07
   *    Purpose     :   ERP计提费用反冲发票自动生成0金额虚拟付款独立业务包。
   *                    面向财务手工在 ERP 录入的 JT% 计提正数发票与 JT%-1 反冲
   *                    负数发票，按一法人一户多币种虚拟银行规则生成 0 金额付款，
   *                    并在缺失或缺少标志时按标杆法人同结构自动创建/补全虚拟银行。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-12-07  echizen_hua      Creation（按详细设计文档 V1.2 落地）
   *     V1.1     2026-12-07  echizen_hua      MAIN入口缓存并发请求ID(G_CONC_REQUEST_ID)，防INIT_AP_RESP_CONTEXT重置为-1
   *===============================================================*/

   /*===============================================================
     Program Name:   MAIN
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   并发程序《CUX_ERP贷项发票反冲生成0金额付款》主入口
     Parameters  :
                  out    ERRBUF          -- 并发程序返回消息
                  out    RETCODE         -- 并发程序返回码：0成功，1警告，2错误
                  in     P_COMPANY_CODE  -- 公司编码，可选；有 ALL 权限时支持 ALL/空跑全账套
                  in     P_GL_DATE_FROM  -- 反冲发票 GL 日期起，可选
                  in     P_GL_DATE_TO    -- 反冲发票 GL 日期止，可选
                  in     P_INVOICE_NUM   -- 指定单张发票编号（支持 JT% 或 JT%-1），可选
                  in     P_PREVIEW_ONLY  -- 仅预览演练：Y=仅校验不写库不建户，N=正式执行
     Return      :   无
     Description :   支持单张补跑、全账套批量调度及预览演练模式，逐对正负发票事务隔离。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE MAIN(ERRBUF         OUT NOCOPY VARCHAR2,
                  RETCODE        OUT NOCOPY VARCHAR2,
                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                  P_GL_DATE_FROM IN VARCHAR2 DEFAULT NULL,
                  P_GL_DATE_TO   IN VARCHAR2 DEFAULT NULL,
                  P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL,
                  P_PREVIEW_ONLY IN VARCHAR2 DEFAULT 'N');

END CUX_ERP_CREDIT_ZERO_PAY_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_ERP_CREDIT_ZERO_PAY_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_ERP_CREDIT_ZERO_PAY_PKG
   *    Author      :   echizen_hua
   *    Created     :   2026-12-07
   *    Purpose     :   ERP计提费用反冲发票自动生成0金额虚拟付款实现包。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-12-07  echizen_hua      Creation（按详细设计文档 V1.2 落地）
   *     V1.1     2026-12-07  echizen_hua      MAIN入口缓存并发请求ID(G_CONC_REQUEST_ID)，防INIT_AP_RESP_CONTEXT重置为-1
   *===============================================================*/

   G_PKG_NAME             CONSTANT VARCHAR2(30) := 'CUX_ERP_CREDIT_ZERO_PAY_PKG';
   G_MANUAL_SOURCE        CONSTANT VARCHAR2(30) := 'Manual Invoice Entry';
   G_ERP_ZERO_PAY_MARK    CONSTANT VARCHAR2(30) := 'CUX_ERP_CREDIT_ZERO_PAYMENT';
   G_HEC_ZERO_PAY_MARK    CONSTANT VARCHAR2(30) := 'CUX_HEC_CREDIT_ZERO_PAYMENT';
   G_PAYMENT_PROFILE_ID   CONSTANT NUMBER       := 141;
   G_STATUS_SUCCESS       CONSTANT VARCHAR2(30) := 'S';
   G_STATUS_ERROR         CONSTANT VARCHAR2(30) := 'E';
   G_STATUS_LOCK_SKIP     CONSTANT VARCHAR2(30) := 'LOCK_SKIP';
   G_PROFILE_START_DATE   CONSTANT VARCHAR2(80) := 'CUX_ERP_CREDIT_ZERO_START_DATE';
   G_PROFILE_COMPANY_ALL  CONSTANT VARCHAR2(80) := 'CUX_HEC_COMPANY_ALL';
   G_VP_BANK_SUFFIX_NORM  CONSTANT VARCHAR2(60) := UNISTR('\865A\62DF\94F6\884C\5E94\4ED8\603B\8D26\4E2D\8F6C');
   G_VP_BANK_NAME_DISPLAY CONSTANT VARCHAR2(60) := UNISTR('\865A\62DF\94F6\884C-\5E94\4ED8\603B\8D26\4E2D\8F6C');
   G_VP_BANK_ONLY_NAME    CONSTANT VARCHAR2(30) := UNISTR('\865A\62DF\94F6\884C');
   G_VP_DOC_SUFFIX        CONSTANT VARCHAR2(30) := UNISTR('\5355\636E');
   G_INVALID_TAG          CONSTANT VARCHAR2(30) := UNISTR('\5931\6548');
   G_ACCRUAL_GL_SEG3      CONSTANT VARCHAR2(30) := '291104';

   G_LAST_INIT_ORG_ID NUMBER := NULL;
   G_CONC_REQUEST_ID  NUMBER := -1;

   TYPE T_INV_HDR_REC IS RECORD(
      INVOICE_ID             AP_INVOICES_ALL.INVOICE_ID%TYPE,
      INVOICE_NUM            AP_INVOICES_ALL.INVOICE_NUM%TYPE,
      INVOICE_TYPE           AP_INVOICES_ALL.INVOICE_TYPE_LOOKUP_CODE%TYPE,
      SOURCE                 AP_INVOICES_ALL.SOURCE%TYPE,
      INVOICE_DATE           AP_INVOICES_ALL.INVOICE_DATE%TYPE,
      GL_DATE                AP_INVOICES_ALL.GL_DATE%TYPE,
      INVOICE_AMOUNT         AP_INVOICES_ALL.INVOICE_AMOUNT%TYPE,
      AMOUNT_PAID            AP_INVOICES_ALL.AMOUNT_PAID%TYPE,
      PAYMENT_STATUS_FLAG    AP_INVOICES_ALL.PAYMENT_STATUS_FLAG%TYPE,
      CANCELLED_DATE         AP_INVOICES_ALL.CANCELLED_DATE%TYPE,
      WFAPPROVAL_STATUS      AP_INVOICES_ALL.WFAPPROVAL_STATUS%TYPE,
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
      VENDOR_NAME            PO_VENDORS.VENDOR_NAME%TYPE,
      VENDOR_SITE_CODE       PO_VENDOR_SITES_ALL.VENDOR_SITE_CODE%TYPE,
      ADDRESS_LINE1          PO_VENDOR_SITES_ALL.ADDRESS_LINE1%TYPE,
      ADDRESS_LINE2          PO_VENDOR_SITES_ALL.ADDRESS_LINE2%TYPE,
      ADDRESS_LINE3          PO_VENDOR_SITES_ALL.ADDRESS_LINE3%TYPE,
      CITY                   PO_VENDOR_SITES_ALL.CITY%TYPE,
      STATE                  PO_VENDOR_SITES_ALL.STATE%TYPE,
      PROVINCE               PO_VENDOR_SITES_ALL.PROVINCE%TYPE,
      COUNTRY                PO_VENDOR_SITES_ALL.COUNTRY%TYPE,
      ZIP                    PO_VENDOR_SITES_ALL.ZIP%TYPE);

   TYPE T_SCHED_REC IS RECORD(
      INVOICE_ID       AP_PAYMENT_SCHEDULES_ALL.INVOICE_ID%TYPE,
      PAYMENT_NUM      AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM%TYPE,
      AMOUNT_REMAINING AP_PAYMENT_SCHEDULES_ALL.AMOUNT_REMAINING%TYPE,
      HOLD_FLAG        AP_PAYMENT_SCHEDULES_ALL.HOLD_FLAG%TYPE);

   TYPE T_SCHED_TAB IS TABLE OF T_SCHED_REC INDEX BY PLS_INTEGER;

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
     Program Name:   LOG_MSG
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   统一写入项目标准日志与并发请求日志
     Parameters  :
                  in     P_MSG    -- 日志内容
                  in     P_MODULE -- 子程序名称
     Return      :   无
     Description :   委托 CUX_COMMON_UTL.LOG_MSG 输出，确保满足项目日志规范。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE LOG_MSG(P_MSG    IN VARCHAR2,
                     P_MODULE IN VARCHAR2 DEFAULT NULL) IS
      L_LINE VARCHAR2(4000);
   BEGIN
      -- 1. 拼接包名与子模块前缀，防止超长截断。
      L_LINE := SUBSTRB('[' || G_PKG_NAME ||
                        CASE WHEN P_MODULE IS NOT NULL THEN '.' || P_MODULE ELSE '' END ||
                        '] ' || P_MSG,
                        1,
                        3900);
      -- 2. 调用项目标准日志工具写入日志。
      CUX_COMMON_UTL.LOG_MSG(P_MSG => L_LINE);
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END LOG_MSG;

   /*===============================================================
     Program Name:   OUT_MSG
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   向并发请求输出文件打印可读结果并同步记日志
     Parameters  :
                  in     P_MSG -- 输出文本
     Return      :   无
     Description :   在并发请求环境中写入 FND_FILE.OUTPUT，非并发环境兼容忽略。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE OUT_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      -- 1. 并发请求输出页打印摘要/预览行。
      BEGIN
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, P_MSG);
      EXCEPTION
         WHEN OTHERS THEN
            NULL;
      END;
      -- 2. 同步写入标准日志便于追踪。
      LOG_MSG(P_MSG => P_MSG, P_MODULE => 'OUTPUT');
   END OUT_MSG;

   /*===============================================================
     Program Name:   CLEAN_PARAM
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   清理并发入参中的 CHR(0) 与首尾空白
     Parameters  :
                  in     P_TEXT -- 原始输入字符串
     Return      :   VARCHAR2 -- 规范化后的字符串
     Description :   避免 EBS 表单或调度参数带入空字符导致匹配失败。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   FUNCTION CLEAN_PARAM(P_TEXT IN VARCHAR2) RETURN VARCHAR2 IS
   BEGIN
      -- 1. 剔除空字符并去除首尾空格。
      RETURN TRIM(REPLACE(P_TEXT, CHR(0), ''));
   END CLEAN_PARAM;

   /*===============================================================
     Program Name:   PARSE_INPUT_DATE
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   将字符型日期安全转换为 DATE（兼容 FND 标准与 ISO 格式）
     Parameters  :
                  in     P_DATE_STR  -- 输入日期文本
                  out    X_DATE_VAL  -- 解析后的日期（截断至天）
                  out    X_ERROR_MSG -- 解析失败原因
     Return      :   BOOLEAN -- TRUE=合法或为空，FALSE=格式非法
     Description :   兼容 YYYY/MM/DD HH24:MI:SS、YYYY-MM-DD HH24:MI:SS、YYYY/MM/DD、YYYY-MM-DD。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   FUNCTION PARSE_INPUT_DATE(P_DATE_STR  IN VARCHAR2,
                             X_DATE_VAL  OUT DATE,
                             X_ERROR_MSG OUT VARCHAR2) RETURN BOOLEAN IS
      L_STR VARCHAR2(100);
   BEGIN
      -- 1. 空值视为不限日期，直接通过。
      X_DATE_VAL  := NULL;
      X_ERROR_MSG := NULL;
      L_STR       := CLEAN_PARAM(P_DATE_STR);
      IF L_STR IS NULL THEN
         RETURN TRUE;
      END IF;

      -- 2. 按优先级依次尝试常见 EBS 与标准日期格式。
      BEGIN
         IF REGEXP_LIKE(L_STR, '^\d{4}/\d{2}/\d{2} \d{2}:\d{2}:\d{2}$') THEN
            X_DATE_VAL := TRUNC(TO_DATE(L_STR, 'YYYY/MM/DD HH24:MI:SS'));
         ELSIF REGEXP_LIKE(L_STR, '^\d{4}-\d{2}-\d{2} \d{2}:\d{2}:\d{2}$') THEN
            X_DATE_VAL := TRUNC(TO_DATE(L_STR, 'YYYY-MM-DD HH24:MI:SS'));
         ELSIF REGEXP_LIKE(L_STR, '^\d{4}/\d{2}/\d{2}$') THEN
            X_DATE_VAL := TRUNC(TO_DATE(L_STR, 'YYYY/MM/DD'));
         ELSIF REGEXP_LIKE(L_STR, '^\d{4}-\d{2}-\d{2}$') THEN
            X_DATE_VAL := TRUNC(TO_DATE(L_STR, 'YYYY-MM-DD'));
         ELSE
            X_DATE_VAL := TRUNC(FND_DATE.CANONICAL_TO_DATE(L_STR));
         END IF;
         RETURN TRUE;
      EXCEPTION
         WHEN OTHERS THEN
            X_ERROR_MSG := '日期格式非法（期望 YYYY-MM-DD 或 YYYY/MM/DD），当前值=' || L_STR;
            RETURN FALSE;
      END;
   END PARSE_INPUT_DATE;

   /*===============================================================
     Program Name:   GET_FND_MSG_STACK
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   汇总标准 EBS API 写入的 FND_MSG_PUB 消息栈文本
     Parameters  :
                  in     P_MSG_COUNT -- API 返回消息数
                  in     P_MSG_DATA  -- API 返回单条消息
     Return      :   VARCHAR2 -- 合并后的错误文本（截断至 1500 字节）
     Description :   便于完整留痕 CE_BANK_PUB 等标准 API 的业务校验错误。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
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
         L_BUF := SUBSTRB(P_MSG_DATA, 1, 1500);
      ELSIF NVL(P_MSG_COUNT, 0) = 1 THEN
         L_BUF := SUBSTRB(FND_MSG_PUB.GET(P_MSG_INDEX => 1, P_ENCODED => FND_API.G_FALSE), 1, 1500);
      END IF;
      RETURN NVL(L_BUF, '标准API返回失败但未提供具体消息');
   END GET_FND_MSG_STACK;

   /*===============================================================
     Program Name:   UPSERT_LOG
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   自治事务写入或更新控制日志表 CUX_ERP_CREDIT_ZERO_PAY_LOG
     Parameters  :
                  in     P_ORG_ID                -- 业务实体 ID
                  in     P_COMPANY_CODE          -- 公司编码
                  in     P_SET_OF_BOOKS_ID       -- 账套 ID
                  in     P_CREDIT_INVOICE_ID     -- 反冲负数发票 ID
                  in     P_CREDIT_INVOICE_NUM    -- 反冲负数发票号
                  in     P_CREDIT_INVOICE_TYPE   -- 反冲负数发票类型
                  in     P_CREDIT_GL_DATE        -- 反冲负数发票 GL 日期
                  in     P_POS_INVOICE_ID        -- 正数发票 ID
                  in     P_POS_INVOICE_NUM       -- 正数发票号
                  in     P_POS_INVOICE_TYPE      -- 正数发票类型
                  in     P_POS_GL_DATE           -- 正数发票 GL 日期
                  in     P_VENDOR_ID             -- 供应商 ID
                  in     P_VENDOR_SITE_ID        -- 供应商地点 ID
                  in     P_CURRENCY_CODE         -- 币种
                  in     P_OFFSET_AMOUNT         -- 对冲金额
                  in     P_PAYMENT_DATE          -- 付款日期
                  in     P_BANK_ACCOUNT_ID       -- 虚拟银行账户 ID
                  in     P_BANK_ACCOUNT_NAME     -- 虚拟银行账户名
                  in     P_AUTO_CREATED_FLAG     -- 本次是否自动建户/补全（Y/N）
                  in     P_AUTO_CREATED_MSG      -- 自动建户/补全审计详情
                  in     P_CHECK_ID              -- 付款头 ID
                  in     P_CHECK_NUMBER          -- 付款单号
                  in     P_DOC_SEQUENCE_VALUE    -- 单据序列号
                  in     P_PROCESS_STATUS        -- 处理状态（S/E/LOCK_SKIP）
                  in     P_PROCESS_MESSAGE       -- 处理消息
     Return      :   无
     Description :   以 (ORG_ID, CREDIT_INVOICE_ID) 为唯一键自治提交，确保主事务回滚时
                     失败原因与自动建户审计留痕仍可靠落盘；按先查后插/更避免序列空耗。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE UPSERT_LOG(P_ORG_ID              IN NUMBER,
                        P_COMPANY_CODE        IN VARCHAR2,
                        P_SET_OF_BOOKS_ID     IN NUMBER,
                        P_CREDIT_INVOICE_ID   IN NUMBER,
                        P_CREDIT_INVOICE_NUM  IN VARCHAR2,
                        P_CREDIT_INVOICE_TYPE IN VARCHAR2,
                        P_CREDIT_GL_DATE      IN DATE,
                        P_POS_INVOICE_ID      IN NUMBER,
                        P_POS_INVOICE_NUM     IN VARCHAR2,
                        P_POS_INVOICE_TYPE    IN VARCHAR2,
                        P_POS_GL_DATE         IN DATE,
                        P_VENDOR_ID           IN NUMBER,
                        P_VENDOR_SITE_ID      IN NUMBER,
                        P_CURRENCY_CODE       IN VARCHAR2,
                        P_OFFSET_AMOUNT       IN NUMBER,
                        P_PAYMENT_DATE        IN DATE,
                        P_BANK_ACCOUNT_ID     IN NUMBER,
                        P_BANK_ACCOUNT_NAME   IN VARCHAR2,
                        P_AUTO_CREATED_FLAG   IN VARCHAR2,
                        P_AUTO_CREATED_MSG    IN VARCHAR2,
                        P_CHECK_ID            IN NUMBER,
                        P_CHECK_NUMBER        IN NUMBER,
                        P_DOC_SEQUENCE_VALUE  IN NUMBER,
                        P_PROCESS_STATUS      IN VARCHAR2,
                        P_PROCESS_MESSAGE     IN VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_EXIST_CNT NUMBER := 0;
      L_USER_ID   NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
      L_LOGIN_ID  NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);
      L_REQ_ID    NUMBER := CASE WHEN NVL(G_CONC_REQUEST_ID, -1) > 0 THEN G_CONC_REQUEST_ID ELSE NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) END;
      L_AUTO_FLAG VARCHAR2(1) := CASE WHEN NVL(P_AUTO_CREATED_FLAG, 'N') = 'Y' THEN 'Y' ELSE 'N' END;
   BEGIN
      -- 1. 按业务唯一键判存量，避免 MERGE 无条件消耗 NOCACHE 序列。
      SELECT COUNT(1)
        INTO L_EXIST_CNT
        FROM APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG L
       WHERE L.ORG_ID            = P_ORG_ID
         AND L.CREDIT_INVOICE_ID = P_CREDIT_INVOICE_ID;

      IF L_EXIST_CNT = 0 THEN
         -- 2.1 首次处理插入新日志行。
         INSERT INTO APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG
           (LOG_ID,
            ORG_ID,
            COMPANY_CODE,
            SET_OF_BOOKS_ID,
            CREDIT_INVOICE_ID,
            CREDIT_INVOICE_NUM,
            CREDIT_INVOICE_TYPE,
            CREDIT_GL_DATE,
            POS_INVOICE_ID,
            POS_INVOICE_NUM,
            POS_INVOICE_TYPE,
            POS_GL_DATE,
            VENDOR_ID,
            VENDOR_SITE_ID,
            CURRENCY_CODE,
            OFFSET_AMOUNT,
            PAYMENT_DATE,
            BANK_ACCOUNT_ID,
            BANK_ACCOUNT_NAME,
            AUTO_CREATED_BANK_FLAG,
            AUTO_CREATED_BANK_MSG,
            CHECK_ID,
            CHECK_NUMBER,
            DOC_SEQUENCE_VALUE,
            PROCESS_STATUS,
            PROCESS_MESSAGE,
            RETRY_COUNT,
            LAST_REQUEST_ID,
            CREATED_BY,
            CREATION_DATE,
            LAST_UPDATED_BY,
            LAST_UPDATE_DATE,
            LAST_UPDATE_LOGIN)
         VALUES
           (APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG_S.NEXTVAL,
            P_ORG_ID,
            NVL(P_COMPANY_CODE, TO_CHAR(P_ORG_ID)),
            NVL(P_SET_OF_BOOKS_ID, -1),
            P_CREDIT_INVOICE_ID,
            P_CREDIT_INVOICE_NUM,
            P_CREDIT_INVOICE_TYPE,
            P_CREDIT_GL_DATE,
            P_POS_INVOICE_ID,
            P_POS_INVOICE_NUM,
            P_POS_INVOICE_TYPE,
            P_POS_GL_DATE,
            P_VENDOR_ID,
            P_VENDOR_SITE_ID,
            P_CURRENCY_CODE,
            P_OFFSET_AMOUNT,
            P_PAYMENT_DATE,
            P_BANK_ACCOUNT_ID,
            SUBSTRB(P_BANK_ACCOUNT_NAME, 1, 240),
            L_AUTO_FLAG,
            SUBSTRB(P_AUTO_CREATED_MSG, 1, 500),
            P_CHECK_ID,
            P_CHECK_NUMBER,
            P_DOC_SEQUENCE_VALUE,
            P_PROCESS_STATUS,
            SUBSTRB(P_PROCESS_MESSAGE, 1, 2000),
            1,
            L_REQ_ID,
            L_USER_ID,
            SYSDATE,
            L_USER_ID,
            SYSDATE,
            L_LOGIN_ID);
      ELSE
         -- 2.2 再次处理更新最新状态与重试次数；若历史上已记过自动建户标记则保留。
         UPDATE APPS.CUX_ERP_CREDIT_ZERO_PAY_LOG L
            SET L.COMPANY_CODE           = NVL(P_COMPANY_CODE, L.COMPANY_CODE),
                L.SET_OF_BOOKS_ID        = NVL(P_SET_OF_BOOKS_ID, L.SET_OF_BOOKS_ID),
                L.CREDIT_INVOICE_NUM     = NVL(P_CREDIT_INVOICE_NUM, L.CREDIT_INVOICE_NUM),
                L.CREDIT_INVOICE_TYPE    = NVL(P_CREDIT_INVOICE_TYPE, L.CREDIT_INVOICE_TYPE),
                L.CREDIT_GL_DATE         = NVL(P_CREDIT_GL_DATE, L.CREDIT_GL_DATE),
                L.POS_INVOICE_ID         = NVL(P_POS_INVOICE_ID, L.POS_INVOICE_ID),
                L.POS_INVOICE_NUM        = NVL(P_POS_INVOICE_NUM, L.POS_INVOICE_NUM),
                L.POS_INVOICE_TYPE       = NVL(P_POS_INVOICE_TYPE, L.POS_INVOICE_TYPE),
                L.POS_GL_DATE            = NVL(P_POS_GL_DATE, L.POS_GL_DATE),
                L.VENDOR_ID              = NVL(P_VENDOR_ID, L.VENDOR_ID),
                L.VENDOR_SITE_ID         = NVL(P_VENDOR_SITE_ID, L.VENDOR_SITE_ID),
                L.CURRENCY_CODE          = NVL(P_CURRENCY_CODE, L.CURRENCY_CODE),
                L.OFFSET_AMOUNT          = NVL(P_OFFSET_AMOUNT, L.OFFSET_AMOUNT),
                L.PAYMENT_DATE           = NVL(P_PAYMENT_DATE, L.PAYMENT_DATE),
                L.BANK_ACCOUNT_ID        = NVL(P_BANK_ACCOUNT_ID, L.BANK_ACCOUNT_ID),
                L.BANK_ACCOUNT_NAME      = NVL(SUBSTRB(P_BANK_ACCOUNT_NAME, 1, 240), L.BANK_ACCOUNT_NAME),
                L.AUTO_CREATED_BANK_FLAG = CASE WHEN L_AUTO_FLAG = 'Y' THEN 'Y' ELSE L.AUTO_CREATED_BANK_FLAG END,
                L.AUTO_CREATED_BANK_MSG  = CASE WHEN L_AUTO_FLAG = 'Y' THEN SUBSTRB(P_AUTO_CREATED_MSG, 1, 500) ELSE L.AUTO_CREATED_BANK_MSG END,
                L.CHECK_ID               = CASE WHEN P_PROCESS_STATUS = G_STATUS_SUCCESS THEN P_CHECK_ID ELSE L.CHECK_ID END,
                L.CHECK_NUMBER           = CASE WHEN P_PROCESS_STATUS = G_STATUS_SUCCESS THEN P_CHECK_NUMBER ELSE L.CHECK_NUMBER END,
                L.DOC_SEQUENCE_VALUE     = CASE WHEN P_PROCESS_STATUS = G_STATUS_SUCCESS THEN P_DOC_SEQUENCE_VALUE ELSE L.DOC_SEQUENCE_VALUE END,
                L.PROCESS_STATUS         = P_PROCESS_STATUS,
                L.PROCESS_MESSAGE        = SUBSTRB(P_PROCESS_MESSAGE, 1, 2000),
                L.RETRY_COUNT            = NVL(L.RETRY_COUNT, 0) + 1,
                L.LAST_REQUEST_ID        = L_REQ_ID,
                L.LAST_UPDATED_BY        = L_USER_ID,
                L.LAST_UPDATE_DATE       = SYSDATE,
                L.LAST_UPDATE_LOGIN      = L_LOGIN_ID
          WHERE L.ORG_ID            = P_ORG_ID
            AND L.CREDIT_INVOICE_ID = P_CREDIT_INVOICE_ID;
      END IF;

      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         LOG_MSG(P_MSG => '写控制日志表异常，CREDIT_INVOICE_ID=' || P_CREDIT_INVOICE_ID || '，错误：' || SQLERRM,
                 P_MODULE => 'UPSERT_LOG');
   END UPSERT_LOG;

   /*===============================================================
     Program Name:   AP_ACCOUNTING_ZERO_PAY
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   为0金额虚拟付款创建或关联标准付款会计事件
     Parameters  :
                  in     P_CHECK_ID -- AP 付款头 ID
     Return      :   无
     Description :   复用已验证 100% 过账的 AP_ACCOUNTING_EVENTS_PKG 逻辑，保证付款历史
                     与付款明细共享同一 ACCOUNTING_EVENT_ID。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE AP_ACCOUNTING_ZERO_PAY(P_CHECK_ID IN NUMBER) IS
      L_ACCOUNTING_EVENT_ID NUMBER;
   BEGIN
      -- 1. 获取付款历史上的会计事件 ID；为空时由标准序列补齐。
      BEGIN
         SELECT APH.ACCOUNTING_EVENT_ID
           INTO L_ACCOUNTING_EVENT_ID
           FROM AP_PAYMENT_HISTORY_ALL APH
          WHERE APH.CHECK_ID         = P_CHECK_ID
            AND APH.TRANSACTION_TYPE = 'PAYMENT CREATED';
      EXCEPTION
         WHEN OTHERS THEN
            L_ACCOUNTING_EVENT_ID := NULL;
      END;

      IF L_ACCOUNTING_EVENT_ID IS NULL THEN
         SELECT AP.AP_ACCOUNTING_EVENTS_S.NEXTVAL
           INTO L_ACCOUNTING_EVENT_ID
           FROM DUAL;

         UPDATE AP_PAYMENT_HISTORY_ALL APH
            SET APH.ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID
          WHERE APH.CHECK_ID         = P_CHECK_ID
            AND APH.TRANSACTION_TYPE = 'PAYMENT CREATED';
      END IF;

      -- 2. 调用 AP 标准会计事件处理并将事件 ID 回写至付款明细行。
      AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS(P_EVENT_TYPE       => 'PAYMENT CREATED',
                                                    P_CHECK_ID         => P_CHECK_ID,
                                                    P_EVENT_ID         => L_ACCOUNTING_EVENT_ID,
                                                    P_CALLING_SEQUENCE => G_PKG_NAME || '.MAIN');

      UPDATE AP.AP_INVOICE_PAYMENTS_ALL AIP
         SET AIP.ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID,
             AIP.ACCRUAL_POSTED_FLAG = 'N',
             AIP.CASH_POSTED_FLAG    = 'N',
             AIP.POSTED_FLAG         = 'N'
       WHERE AIP.CHECK_ID = P_CHECK_ID;

      LOG_MSG(P_MSG => '付款会计事件写入完成，CHECK_ID=' || P_CHECK_ID ||
                       '，EVENT_ID=' || L_ACCOUNTING_EVENT_ID ||
                       '，回写付款行数=' || SQL%ROWCOUNT,
              P_MODULE => 'AP_ACCOUNTING_ZERO_PAY');
   END AP_ACCOUNTING_ZERO_PAY;

   /*===============================================================
     Program Name:   FIND_STRICT_VIRTUAL_BANK
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   按一法人一户严格命名规则查找当前 OU 虚拟银行三件套
     Parameters  :
                  in     P_ORG_ID        -- 业务实体 ID
                  in     P_COMPANY_CODE  -- 公司编码
                  in     P_INV_CURRENCY  -- 发票币种
                  in     P_BASE_CURRENCY -- 账套本位币
                  out    X_BANK_REC      -- 命中的虚拟银行信息（含 FLAGS_READY）
                  out    X_MATCH_CNT     -- 最高优先级内命中条数（0/1/>1）
                  out    X_CONFLICT_MSG  -- 多条冲突时的账户 ID 清单
     Return      :   BOOLEAN -- TRUE=命中唯一账户（含需补开标志的情形 D），FALSE=未命中或冲突
     Description :   仅匹配规范化名为 <公司编码>虚拟银行应付总账中转 的有效账户，
                     不加币种后缀；优先同币种/多币种本位币户与非空付款文档类别。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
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
     Created     :   2026-12-07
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
     V1.0      2026-12-07   echizen_hua       Creation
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
                  WHERE B.BANK_PARTY_ID  = BR.BANK_PARTY_ID
                    AND B.BANK_NAME      = G_VP_BANK_ONLY_NAME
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
     Created     :   2026-12-07
     Purpose     :   校验 7 段 COA 与 291104 值集并解析或动态生成科目组合 CCID
     Parameters  :
                  in     P_SET_OF_BOOKS_ID -- 账套 ID
                  in     P_COMPANY_CODE    -- 公司编码
                  in     P_PREVIEW_ONLY    -- Y=只读预检不建 CCID，N=允许动态创建
                  out    X_CCID            -- 科目组合 ID（预览且未建时可返回 NULL）
                  out    X_CONCAT_SEGS     -- 拼接后的 7 段科目串
                  out    X_ERROR_MSG       -- 失败原因
     Return      :   BOOLEAN -- TRUE=合法/已解析，FALSE=阻断
     Description :   校验账套为 7 段结构且 SEGMENT3 启用 291104（拦截老 11 段 20 法人）；
                     CCID 不存在时调用 FND_FLEX_EXT.GET_COMBINATION_ID 动态生成。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RESOLVE_291104_CCID(P_SET_OF_BOOKS_ID IN NUMBER,
                                P_COMPANY_CODE    IN VARCHAR2,
                                P_PREVIEW_ONLY    IN VARCHAR2,
                                X_CCID            OUT NUMBER,
                                X_CONCAT_SEGS     OUT VARCHAR2,
                                X_ERROR_MSG       OUT VARCHAR2) RETURN BOOLEAN IS
      L_COA_ID      NUMBER;
      L_SEG_CNT     NUMBER;
      L_HAS_VAL     NUMBER;
      L_DYN_FLAG    VARCHAR2(1);
      L_SEG_ARR     FND_FLEX_EXT.SEGMENTARRAY;
      L_OK          BOOLEAN;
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

      -- 5. 尚未存在 CCID 时，预览模式仅校验动态插入许可不落库；正式模式动态创建 CCID。
      IF L_DYN_FLAG <> 'Y' THEN
         X_ERROR_MSG := '科目组合 ' || X_CONCAT_SEGS || ' 不存在且 COA 未允许动态插入';
         RETURN FALSE;
      END IF;

      IF NVL(P_PREVIEW_ONLY, 'N') = 'Y' THEN
         RETURN TRUE;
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

      LOG_MSG(P_MSG => '动态生成虚拟银行中转科目成功，SEGS=' || X_CONCAT_SEGS || '，CCID=' || X_CCID,
              P_MODULE => 'RESOLVE_291104_CCID');
      RETURN TRUE;
   END RESOLVE_291104_CCID;

   /*===============================================================
     Program Name:   RESOLVE_DOC_SEQUENCE
     Author      :   echizen_hua
     Created     :   2026-12-07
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
                     EFT PAY / CHECK PAY，确保生产 0 空单据序列强约束。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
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
         LOG_MSG(P_MSG => '付款文档类别为空，按付款方法(' || NVL(P_PAYMENT_METHOD_CODE, 'NULL') ||
                          ')推导回退为 ' || X_DOC_CATEGORY_OUT,
                 P_MODULE => 'RESOLVE_DOC_SEQUENCE');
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
     Created     :   2026-12-07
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
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   FUNCTION UPDATE_EXISTING_BANK_FLAGS(P_BANK_ACCOUNT_ID IN NUMBER,
                                       P_NEED_MULTI_CUR  IN VARCHAR2,
                                       P_NEED_ZERO_AMT   IN VARCHAR2,
                                       X_ERROR_MSG       OUT VARCHAR2) RETURN BOOLEAN IS
      L_OLD       CE_BANK_ACCOUNTS%ROWTYPE;
      L_ACCT_REC  CE_BANK_PUB.BANKACCT_REC_TYPE;
      L_OVN       NUMBER;
      L_RET_STS   VARCHAR2(1);
      L_MSG_CNT   NUMBER;
      L_MSG_DATA  VARCHAR2(4000);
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
     Created     :   2026-12-07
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
     V1.0      2026-12-07   echizen_hua       Creation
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
     Created     :   2026-12-07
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
                     支持情形 A(全套新建)/B(补CBAU+CCID)/C(补付款文档)/D(单向补开标志)。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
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

      -- 1. 申请单 OU 排他锁（每法人唯一一个多币种标准虚拟银行），防止并发重复建户。
      DBMS_LOCK.ALLOCATE_UNIQUE(LOCKNAME   => 'CUX_ERP_VPBANK_' || TO_CHAR(P_ORG_ID),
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
         LOG_MSG(P_MSG => X_AUTO_MSG, P_MODULE => 'AUTO_CREATE_VIRTUAL_BANK');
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
                                 P_PREVIEW_ONLY    => 'N',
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
            L_USE_REC                           := NULL;
            L_USE_REC.BANK_ACCOUNT_ID           := L_NEW_ACCT_ID;
            L_USE_REC.ORG_TYPE                  := 'OU';
            L_USE_REC.ORG_ID                    := P_ORG_ID;
            L_USE_REC.AP_USE_ENABLE_FLAG        := 'Y';
            L_USE_REC.AR_USE_ENABLE_FLAG        := 'N';
            L_USE_REC.PAY_USE_ENABLE_FLAG       := 'N';
            L_USE_REC.XTR_USE_ENABLE_FLAG       := 'N';
            L_USE_REC.AUTHORIZED_FLAG           := 'Y';
            L_USE_REC.AP_DEFAULT_SETTLEMENT_FLAG := 'N';
            L_USE_REC.DEFAULT_ACCOUNT_FLAG      := 'N';
            L_USE_REC.ASSET_CODE_COMBINATION_ID := L_CCID;
            L_USE_REC.AP_ASSET_CCID             := L_CCID;
            L_USE_REC.CASH_CLEARING_CCID        := L_CCID;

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
         L_ACCT_REC.DESCRIPTION                 := 'CUX_ERP_CREDIT_ZERO_PAY_PKG自动创建';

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
      LOG_MSG(P_MSG => '虚拟银行自动建户/补全完成：' || X_AUTO_MSG,
              P_MODULE => 'AUTO_CREATE_VIRTUAL_BANK');
      RETURN TRUE;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         X_ERROR_CODE := 'E024';
         X_ERROR_MSG  := '自动创建虚拟银行异常：' || SQLERRM || ' - ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         RETURN FALSE;
   END AUTO_CREATE_VIRTUAL_BANK;

   /*===============================================================
     Program Name:   LOAD_INVOICE_HEADER
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   按 INVOICE_ID 加载 AP 发票头及供应商/地点信息
     Parameters  :
                  in     P_INVOICE_ID -- AP 发票 ID
                  out    X_HDR        -- 发票头记录
     Return      :   BOOLEAN -- TRUE=存在，FALSE=不存在
     Description :   统一读取发票头、供应商及地址字段供门禁与付款头写入使用。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   FUNCTION LOAD_INVOICE_HEADER(P_INVOICE_ID IN NUMBER,
                                X_HDR        OUT T_INV_HDR_REC) RETURN BOOLEAN IS
   BEGIN
      -- 1. 联合 AP_INVOICES_ALL、PO_VENDORS、PO_VENDOR_SITES_ALL 加载单票头信息。
      SELECT AIA.INVOICE_ID,
             AIA.INVOICE_NUM,
             AIA.INVOICE_TYPE_LOOKUP_CODE,
             AIA.SOURCE,
             AIA.INVOICE_DATE,
             AIA.GL_DATE,
             AIA.INVOICE_AMOUNT,
             NVL(AIA.AMOUNT_PAID, 0),
             NVL(AIA.PAYMENT_STATUS_FLAG, 'N'),
             AIA.CANCELLED_DATE,
             NVL(AIA.WFAPPROVAL_STATUS, 'NOT REQUIRED'),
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
             NVL(AIA.PAYMENT_METHOD_CODE, 'EFT'),
             PV.VENDOR_NAME,
             PVSA.VENDOR_SITE_CODE,
             PVSA.ADDRESS_LINE1,
             PVSA.ADDRESS_LINE2,
             PVSA.ADDRESS_LINE3,
             PVSA.CITY,
             PVSA.STATE,
             PVSA.PROVINCE,
             PVSA.COUNTRY,
             PVSA.ZIP
        INTO X_HDR
        FROM AP_INVOICES_ALL     AIA,
             PO_VENDORS          PV,
             PO_VENDOR_SITES_ALL PVSA
       WHERE AIA.INVOICE_ID     = P_INVOICE_ID
         AND AIA.VENDOR_ID      = PV.VENDOR_ID(+)
         AND AIA.VENDOR_ID      = PVSA.VENDOR_ID(+)
         AND AIA.VENDOR_SITE_ID = PVSA.VENDOR_SITE_ID(+)
         AND AIA.ORG_ID         = PVSA.ORG_ID(+);
      RETURN TRUE;
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         X_HDR := NULL;
         RETURN FALSE;
   END LOAD_INVOICE_HEADER;

   /*===============================================================
     Program Name:   PROCESS_ONE_CREDIT_INVOICE
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   单对正负计提发票的原子化 0 金额虚拟支付处理（含预览与正式模式）
     Parameters  :
                  in     P_CREDIT_INVOICE_ID -- 反冲负数发票 ID
                  in     P_ORG_ID            -- 业务实体 ID
                  in     P_COMPANY_CODE      -- 公司编码
                  in     P_LEGAL_ENTITY_ID   -- 法人 ID
                  in     P_PREVIEW_ONLY      -- Y=仅预览，N=正式执行
                  out    X_RESULT_STATUS     -- S=成功 / E=失败 / LOCK_SKIP=锁忙跳过
                  out    X_RESULT_MSG        -- 结果或错误摘要
     Return      :   无
     Description :   SAVEPOINT 事务隔离；严格按「职责初始化→配对→升序锁计划行→
                     G1~G6与汇率与期间门禁→虚拟银行查找/自动建户→单据序列→写付款→
                     会计事件→日志留痕→提交」顺序执行。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE PROCESS_ONE_CREDIT_INVOICE(P_CREDIT_INVOICE_ID IN NUMBER,
                                        P_ORG_ID            IN NUMBER,
                                        P_COMPANY_CODE      IN VARCHAR2,
                                        P_LEGAL_ENTITY_ID   IN NUMBER,
                                        P_PREVIEW_ONLY      IN VARCHAR2,
                                        X_RESULT_STATUS     OUT VARCHAR2,
                                        X_RESULT_MSG        OUT VARCHAR2) IS
      L_API_NAME            CONSTANT VARCHAR2(30) := 'PROCESS_ONE_CREDIT_INVOICE';
      L_CR_HDR              T_INV_HDR_REC;
      L_POS_HDR             T_INV_HDR_REC;
      L_POS_INVOICE_NUM     VARCHAR2(50);
      L_POS_MATCH_CNT       NUMBER := 0;
      L_POS_INVOICE_ID      NUMBER := NULL;
      L_INIT_STATUS         VARCHAR2(1);
      L_INIT_MSG            VARCHAR2(4000);
      L_ALL_SCHEDS          T_SCHED_TAB;
      L_POS_SCHEDS          T_SCHED_TAB;
      L_CR_SCHEDS           T_SCHED_TAB;
      L_POS_TOTAL_REM       NUMBER := 0;
      L_CR_TOTAL_REM        NUMBER := 0;
      L_POS_HOLD_NUM        NUMBER := NULL;
      L_CR_HOLD_NUM         NUMBER := NULL;
      L_APPR_STATUS         VARCHAR2(50);
      L_HOLD_CNT            NUMBER;
      L_HOLD_CODES          VARCHAR2(500);
      L_PREPAY_CNT          NUMBER;
      L_DUP_CNT             NUMBER;
      L_DUP_CHECK_INFO      VARCHAR2(200);
      L_BASE_CURRENCY       GL_SETS_OF_BOOKS.CURRENCY_CODE%TYPE;
      L_PAY_EXCHANGE_RATE   AP_INVOICE_PAYMENTS_ALL.EXCHANGE_RATE%TYPE := NULL;
      L_PAY_EXCHANGE_TYPE   AP_INVOICE_PAYMENTS_ALL.EXCHANGE_RATE_TYPE%TYPE := NULL;
      L_PAY_EXCHANGE_DATE   AP_INVOICE_PAYMENTS_ALL.EXCHANGE_DATE%TYPE := NULL;
      L_PAYMENT_DATE        DATE := NULL;
      L_PERIOD_NAME         GL_PERIOD_STATUSES.PERIOD_NAME%TYPE;
      L_BANK_REC            T_BANK_REC;
      L_BANK_MATCH_CNT      NUMBER;
      L_BANK_CONFLICT       VARCHAR2(1000);
      L_AUTO_BANK_FLAG      VARCHAR2(1) := 'N';
      L_AUTO_BANK_MSG       VARCHAR2(500) := NULL;
      L_DOC_CATEGORY        VARCHAR2(30);
      L_DOC_SEQ_ID          NUMBER;
      L_DOC_SEQ_VAL         NUMBER;
      L_CHECK_ID            NUMBER := NULL;
      L_CHECK_NUMBER        NUMBER := NULL;
      L_PAYMENT_ID          NUMBER;
      L_INV_PAY_ID          NUMBER;
      L_BASE_AMOUNT         NUMBER;
      L_UNPAID_CNT          NUMBER;
      L_REM_SUM             NUMBER;
      L_SUB_ERR_CODE        VARCHAR2(10);
      L_SUB_ERR_MSG         VARCHAR2(2000);
      L_PREVIEW_BANK_TAG    VARCHAR2(100);
      L_TMP_BANK_ID         NUMBER;
      L_TMP_BRANCH_ID       NUMBER;
      L_TMP_CCID            NUMBER;
      L_TMP_SEGS            VARCHAR2(200);
      L_TMP_LE_PARTY_ID     NUMBER;
      L_USER_ID             NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
      L_LOGIN_ID            NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);
      L_REQ_ID              NUMBER := CASE WHEN NVL(G_CONC_REQUEST_ID, -1) > 0 THEN G_CONC_REQUEST_ID ELSE NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) END;

      PROCEDURE FINISH_FAIL(P_CODE   IN VARCHAR2,
                            P_MSG    IN VARCHAR2,
                            P_STATUS IN VARCHAR2 DEFAULT G_STATUS_ERROR) IS
         L_FULL_MSG VARCHAR2(2000) := '[' || P_CODE || '] ' || P_MSG;
      BEGIN
         ROLLBACK TO SP_ERP_CR_ZERO_ONE;
         X_RESULT_STATUS := P_STATUS;
         X_RESULT_MSG    := L_FULL_MSG;
         LOG_MSG(P_MSG => '单据处理终止(' || P_STATUS || ')：CR=' ||
                          NVL(L_CR_HDR.INVOICE_NUM, TO_CHAR(P_CREDIT_INVOICE_ID)) ||
                          '，原因=' || L_FULL_MSG,
                 P_MODULE => L_API_NAME);
         IF NVL(P_PREVIEW_ONLY, 'N') = 'Y' THEN
            OUT_MSG(P_COMPANY_CODE || ' | ' ||
                    NVL(L_POS_HDR.INVOICE_NUM, NVL(L_POS_INVOICE_NUM, '-')) || ' | ' ||
                    NVL(L_CR_HDR.INVOICE_NUM, TO_CHAR(P_CREDIT_INVOICE_ID)) || ' | ' ||
                    NVL(L_CR_HDR.CURRENCY_CODE, '-') || ' | ' ||
                    NVL(TO_CHAR(ABS(L_CR_HDR.INVOICE_AMOUNT)), '-') || ' | ' ||
                    NVL(TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD'), '-') || ' | ' ||
                    '- | BLOCK | ' || L_FULL_MSG);
         ELSE
            UPSERT_LOG(P_ORG_ID              => P_ORG_ID,
                       P_COMPANY_CODE        => P_COMPANY_CODE,
                       P_SET_OF_BOOKS_ID     => L_CR_HDR.SET_OF_BOOKS_ID,
                       P_CREDIT_INVOICE_ID   => P_CREDIT_INVOICE_ID,
                       P_CREDIT_INVOICE_NUM  => NVL(L_CR_HDR.INVOICE_NUM, TO_CHAR(P_CREDIT_INVOICE_ID)),
                       P_CREDIT_INVOICE_TYPE => L_CR_HDR.INVOICE_TYPE,
                       P_CREDIT_GL_DATE      => L_CR_HDR.GL_DATE,
                       P_POS_INVOICE_ID      => L_POS_HDR.INVOICE_ID,
                       P_POS_INVOICE_NUM     => NVL(L_POS_HDR.INVOICE_NUM, L_POS_INVOICE_NUM),
                       P_POS_INVOICE_TYPE    => L_POS_HDR.INVOICE_TYPE,
                       P_POS_GL_DATE         => L_POS_HDR.GL_DATE,
                       P_VENDOR_ID           => L_CR_HDR.VENDOR_ID,
                       P_VENDOR_SITE_ID      => L_CR_HDR.VENDOR_SITE_ID,
                       P_CURRENCY_CODE       => L_CR_HDR.CURRENCY_CODE,
                       P_OFFSET_AMOUNT       => CASE WHEN L_POS_TOTAL_REM > 0 THEN L_POS_TOTAL_REM ELSE ABS(L_CR_HDR.INVOICE_AMOUNT) END,
                       P_PAYMENT_DATE        => L_PAYMENT_DATE,
                       P_BANK_ACCOUNT_ID     => L_BANK_REC.BANK_ACCOUNT_ID,
                       P_BANK_ACCOUNT_NAME   => L_BANK_REC.BANK_ACCOUNT_NAME,
                       P_AUTO_CREATED_FLAG   => L_AUTO_BANK_FLAG,
                       P_AUTO_CREATED_MSG    => L_AUTO_BANK_MSG,
                       P_CHECK_ID            => NULL,
                       P_CHECK_NUMBER        => NULL,
                       P_DOC_SEQUENCE_VALUE  => NULL,
                       P_PROCESS_STATUS      => P_STATUS,
                       P_PROCESS_MESSAGE     => L_FULL_MSG);
         END IF;
      END FINISH_FAIL;

      PROCEDURE WRITE_INVOICE_PAYMENTS(P_HDR    IN T_INV_HDR_REC,
                                       P_SCHEDS IN T_SCHED_TAB) IS
         L_PAID_DELTA NUMBER := 0;
      BEGIN
         -- 1. 逐条计划行写入 AP_INVOICE_PAYMENTS_ALL 并清零计划行余额。
         FOR I IN 1 .. P_SCHEDS.COUNT LOOP
            SELECT AP_INVOICE_PAYMENTS_S.NEXTVAL INTO L_INV_PAY_ID FROM DUAL;

            IF L_PAY_EXCHANGE_RATE IS NULL THEN
               L_BASE_AMOUNT := P_SCHEDS(I).AMOUNT_REMAINING;
            ELSE
               L_BASE_AMOUNT := AP_UTILITIES_PKG.AP_ROUND_CURRENCY(P_SCHEDS(I).AMOUNT_REMAINING * L_PAY_EXCHANGE_RATE,
                                                                   L_BASE_CURRENCY);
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
               P_SCHEDS(I).AMOUNT_REMAINING,
               'N',
               L_CHECK_ID,
               P_HDR.INVOICE_ID,
               L_INV_PAY_ID,
               L_USER_ID,
               SYSDATE,
               P_SCHEDS(I).PAYMENT_NUM,
               L_PERIOD_NAME,
               'N',
               P_HDR.SET_OF_BOOKS_ID,
               L_USER_ID,
               SYSDATE,
               L_PAY_EXCHANGE_DATE,
               L_PAY_EXCHANGE_RATE,
               L_PAY_EXCHANGE_TYPE,
               NULL,
               NULL,
               L_BASE_AMOUNT,
               L_BASE_AMOUNT,
               NULL,
               'N',
               P_HDR.ORG_ID);

            UPDATE AP_PAYMENT_SCHEDULES_ALL APS
               SET APS.AMOUNT_REMAINING          = APS.AMOUNT_REMAINING - P_SCHEDS(I).AMOUNT_REMAINING,
                   APS.DISCOUNT_AMOUNT_REMAINING = 0,
                   APS.PAYMENT_STATUS_FLAG       = 'Y',
                   APS.LAST_UPDATE_DATE          = SYSDATE,
                   APS.LAST_UPDATED_BY           = L_USER_ID,
                   APS.CHECKRUN_ID               = NULL
             WHERE APS.INVOICE_ID  = P_HDR.INVOICE_ID
               AND APS.PAYMENT_NUM = P_SCHEDS(I).PAYMENT_NUM;

            L_PAID_DELTA := L_PAID_DELTA + P_SCHEDS(I).AMOUNT_REMAINING;
         END LOOP;

         -- 2. 全量重查整票全部计划行确认剩余未付为 0 后，再更新发票头 PAYMENT_STATUS_FLAG。
         SELECT COUNT(CASE WHEN ROUND(NVL(APS.AMOUNT_REMAINING, 0), 2) <> 0 THEN 1 END),
                NVL(SUM(NVL(APS.AMOUNT_REMAINING, 0)), 0)
           INTO L_UNPAID_CNT,
                L_REM_SUM
           FROM AP_PAYMENT_SCHEDULES_ALL APS
          WHERE APS.INVOICE_ID = P_HDR.INVOICE_ID;

         UPDATE AP_INVOICES_ALL AIA
            SET AIA.AMOUNT_PAID         = NVL(AIA.AMOUNT_PAID, 0) + L_PAID_DELTA,
                AIA.PAYMENT_STATUS_FLAG = CASE
                                             WHEN L_UNPAID_CNT = 0 AND ROUND(L_REM_SUM, 2) = 0 THEN 'Y'
                                             ELSE 'P'
                                          END,
                AIA.LAST_UPDATE_DATE    = SYSDATE,
                AIA.LAST_UPDATED_BY     = L_USER_ID
          WHERE AIA.INVOICE_ID = P_HDR.INVOICE_ID;
      END WRITE_INVOICE_PAYMENTS;
   BEGIN
      -- 0. 建立单笔保存点，确保任何失败或预览模式零业务残留。
      SAVEPOINT SP_ERP_CR_ZERO_ONE;
      X_RESULT_STATUS := G_STATUS_ERROR;
      X_RESULT_MSG    := NULL;

      -- 1. 加载反冲负数发票头并校验编号规则。
      IF NOT LOAD_INVOICE_HEADER(P_CREDIT_INVOICE_ID, L_CR_HDR) THEN
         FINISH_FAIL('E004', '未找到反冲负数发票，INVOICE_ID=' || P_CREDIT_INVOICE_ID);
         RETURN;
      END IF;

      IF L_CR_HDR.INVOICE_NUM NOT LIKE 'JT%-1' OR LENGTH(L_CR_HDR.INVOICE_NUM) < 5 THEN
         FINISH_FAIL('E003', '反冲发票编号不符合 JT%-1 规则，INVOICE_NUM=' || L_CR_HDR.INVOICE_NUM);
         RETURN;
      END IF;

      L_POS_INVOICE_NUM := SUBSTR(L_CR_HDR.INVOICE_NUM, 1, LENGTH(L_CR_HDR.INVOICE_NUM) - 2);
      L_PAYMENT_DATE    := TRUNC(L_CR_HDR.GL_DATE);

      -- 2. 按 OU 初始化 AP 职责与 MOAC 上下文（同 OU 批跑复用上下文）。
      IF G_LAST_INIT_ORG_ID IS NULL OR G_LAST_INIT_ORG_ID <> P_ORG_ID THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => P_ORG_ID,
                                                           X_RETURN_STATUS => L_INIT_STATUS,
                                                           X_MSG_DATA      => L_INIT_MSG);
         IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            FINISH_FAIL('E021', '初始化 AP 职责失败，ORG_ID=' || P_ORG_ID || '：' || L_INIT_MSG);
            RETURN;
         END IF;
         G_LAST_INIT_ORG_ID := P_ORG_ID;
      END IF;

      -- 3. 按 (ORG_ID, VENDOR_ID, INVOICE_NUM) 联合配对未取消的原正数计提发票。
      SELECT COUNT(1),
             MAX(AIA.INVOICE_ID)
        INTO L_POS_MATCH_CNT,
             L_POS_INVOICE_ID
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.ORG_ID         = L_CR_HDR.ORG_ID
         AND AIA.VENDOR_ID      = L_CR_HDR.VENDOR_ID
         AND AIA.INVOICE_NUM    = L_POS_INVOICE_NUM
         AND AIA.CANCELLED_DATE IS NULL;

      IF L_POS_MATCH_CNT = 0 THEN
         FINISH_FAIL('E004', '未找到同 OU、同供应商下的有效原正数计提发票，期望正数号=' ||
                             L_POS_INVOICE_NUM || '，反冲号=' || L_CR_HDR.INVOICE_NUM);
         RETURN;
      ELSIF L_POS_MATCH_CNT > 1 THEN
         FINISH_FAIL('E005', '同 OU、同供应商下存在 ' || L_POS_MATCH_CNT ||
                             ' 张同名有效原正数发票，禁止自动匹配，正数号=' || L_POS_INVOICE_NUM);
         RETURN;
      END IF;

      IF NOT LOAD_INVOICE_HEADER(L_POS_INVOICE_ID, L_POS_HDR) THEN
         FINISH_FAIL('E004', '读取原正数计提发票头失败，INVOICE_ID=' || L_POS_INVOICE_ID);
         RETURN;
      END IF;

      -- 4. 门禁 G1：来源、取消状态、发票类型（兼容 MIXED）及金额正负方向校验。
      IF L_CR_HDR.SOURCE <> G_MANUAL_SOURCE OR L_POS_HDR.SOURCE <> G_MANUAL_SOURCE THEN
         FINISH_FAIL('E006', '仅处理手工录入发票(Manual Invoice Entry)，正数来源=' ||
                             L_POS_HDR.SOURCE || '，负数来源=' || L_CR_HDR.SOURCE);
         RETURN;
      END IF;

      IF L_CR_HDR.CANCELLED_DATE IS NOT NULL OR L_POS_HDR.CANCELLED_DATE IS NOT NULL THEN
         FINISH_FAIL('E006', '正数或反冲发票已取消，禁止生成 0 金额付款');
         RETURN;
      END IF;

      IF L_POS_HDR.INVOICE_TYPE NOT IN ('STANDARD', 'MIXED') OR NVL(L_POS_HDR.INVOICE_AMOUNT, 0) <= 0 THEN
         FINISH_FAIL('E006', '原正数发票类型或金额异常（要求 STANDARD/MIXED 且金额>0），类型=' ||
                             L_POS_HDR.INVOICE_TYPE || '，金额=' || L_POS_HDR.INVOICE_AMOUNT);
         RETURN;
      END IF;

      IF L_CR_HDR.INVOICE_TYPE NOT IN ('CREDIT', 'MIXED') OR NVL(L_CR_HDR.INVOICE_AMOUNT, 0) >= 0 THEN
         FINISH_FAIL('E006', '反冲负数发票类型或金额异常（要求 CREDIT/MIXED 且金额<0），类型=' ||
                             L_CR_HDR.INVOICE_TYPE || '，金额=' || L_CR_HDR.INVOICE_AMOUNT);
         RETURN;
      END IF;

      -- 4.1 一致性校验：供应商地点、币种、账套必须一致。
      IF L_POS_HDR.ORG_ID <> L_CR_HDR.ORG_ID OR
         L_POS_HDR.VENDOR_ID <> L_CR_HDR.VENDOR_ID OR
         L_POS_HDR.VENDOR_SITE_ID <> L_CR_HDR.VENDOR_SITE_ID OR
         L_POS_HDR.CURRENCY_CODE <> L_CR_HDR.CURRENCY_CODE OR
         L_POS_HDR.SET_OF_BOOKS_ID <> L_CR_HDR.SET_OF_BOOKS_ID THEN
         FINISH_FAIL('E010', '正负发票 OU/供应商/地点/币种/账套不一致，正数=' ||
                             L_POS_HDR.INVOICE_NUM || '，负数=' || L_CR_HDR.INVOICE_NUM);
         RETURN;
      END IF;

      -- 5. 按 INVOICE_ID ASC, PAYMENT_NUM ASC 固定升序锁定双方全部非零付款计划行，消除并发死锁。
      BEGIN
         SELECT APS.INVOICE_ID,
                APS.PAYMENT_NUM,
                APS.AMOUNT_REMAINING,
                NVL(APS.HOLD_FLAG, 'N')
           BULK COLLECT INTO L_ALL_SCHEDS
           FROM AP_PAYMENT_SCHEDULES_ALL APS
          WHERE APS.INVOICE_ID IN (L_POS_HDR.INVOICE_ID, L_CR_HDR.INVOICE_ID)
            AND NVL(APS.AMOUNT_REMAINING, 0) <> 0
          ORDER BY APS.INVOICE_ID ASC, APS.PAYMENT_NUM ASC
            FOR UPDATE NOWAIT;
      EXCEPTION
         WHEN OTHERS THEN
            IF SQLCODE = -54 THEN
               FINISH_FAIL('E022', '付款计划行正在被其他请求锁定，本次跳过待下次重试', G_STATUS_LOCK_SKIP);
               RETURN;
            ELSE
               RAISE;
            END IF;
      END;

      -- 5.1 拆分正负计划行集合并统计合计余额及冻结行。
      FOR I IN 1 .. L_ALL_SCHEDS.COUNT LOOP
         IF L_ALL_SCHEDS(I).INVOICE_ID = L_POS_HDR.INVOICE_ID THEN
            L_POS_SCHEDS(L_POS_SCHEDS.COUNT + 1) := L_ALL_SCHEDS(I);
            L_POS_TOTAL_REM := L_POS_TOTAL_REM + NVL(L_ALL_SCHEDS(I).AMOUNT_REMAINING, 0);
            IF L_ALL_SCHEDS(I).HOLD_FLAG = 'Y' AND L_POS_HOLD_NUM IS NULL THEN
               L_POS_HOLD_NUM := L_ALL_SCHEDS(I).PAYMENT_NUM;
            END IF;
         ELSE
            L_CR_SCHEDS(L_CR_SCHEDS.COUNT + 1) := L_ALL_SCHEDS(I);
            L_CR_TOTAL_REM := L_CR_TOTAL_REM + NVL(L_ALL_SCHEDS(I).AMOUNT_REMAINING, 0);
            IF L_ALL_SCHEDS(I).HOLD_FLAG = 'Y' AND L_CR_HOLD_NUM IS NULL THEN
               L_CR_HOLD_NUM := L_ALL_SCHEDS(I).PAYMENT_NUM;
            END IF;
         END IF;
      END LOOP;

      -- 6. 门禁 G2：强制已验证(APPROVED) + 无未解除发票暂挂 + 审批状态合法（不强制已入账）。
      L_APPR_STATUS := APPS.AP_INVOICES_PKG.GET_APPROVAL_STATUS(L_POS_HDR.INVOICE_ID,
                                                                L_POS_HDR.INVOICE_AMOUNT,
                                                                L_POS_HDR.PAYMENT_STATUS_FLAG,
                                                                L_POS_HDR.INVOICE_TYPE);
      IF L_APPR_STATUS <> 'APPROVED' THEN
         FINISH_FAIL('E007', '原正数发票未通过验证，当前状态=' || NVL(L_APPR_STATUS, 'NULL') ||
                             '，正数号=' || L_POS_HDR.INVOICE_NUM);
         RETURN;
      END IF;

      L_APPR_STATUS := APPS.AP_INVOICES_PKG.GET_APPROVAL_STATUS(L_CR_HDR.INVOICE_ID,
                                                                L_CR_HDR.INVOICE_AMOUNT,
                                                                L_CR_HDR.PAYMENT_STATUS_FLAG,
                                                                L_CR_HDR.INVOICE_TYPE);
      IF L_APPR_STATUS <> 'APPROVED' THEN
         FINISH_FAIL('E007', '反冲负数发票未通过验证，当前状态=' || NVL(L_APPR_STATUS, 'NULL') ||
                             '，负数号=' || L_CR_HDR.INVOICE_NUM);
         RETURN;
      END IF;

      SELECT COUNT(1),
             SUBSTRB(LISTAGG(AHA.HOLD_LOOKUP_CODE, ',') WITHIN GROUP (ORDER BY AHA.HOLD_LOOKUP_CODE), 1, 400)
        INTO L_HOLD_CNT,
             L_HOLD_CODES
        FROM AP_HOLDS_ALL AHA
       WHERE AHA.INVOICE_ID IN (L_POS_HDR.INVOICE_ID, L_CR_HDR.INVOICE_ID)
         AND AHA.RELEASE_LOOKUP_CODE IS NULL;

      IF L_HOLD_CNT > 0 THEN
         FINISH_FAIL('E008', '正数或反冲发票存在 ' || L_HOLD_CNT || ' 条未解除发票暂挂：' || L_HOLD_CODES);
         RETURN;
      END IF;

      IF L_POS_HDR.WFAPPROVAL_STATUS NOT IN ('NOT REQUIRED', 'WFAPPROVED', 'MANUALLY APPROVED') OR
         L_CR_HDR.WFAPPROVAL_STATUS  NOT IN ('NOT REQUIRED', 'WFAPPROVED', 'MANUALLY APPROVED') THEN
         FINISH_FAIL('E009', '发票审批未完成，正数审批=' || L_POS_HDR.WFAPPROVAL_STATUS ||
                             '，负数审批=' || L_CR_HDR.WFAPPROVAL_STATUS);
         RETURN;
      END IF;

      -- 7. 门禁 G3：双方均无未冲销的预付款核销分配。
      SELECT COUNT(1)
        INTO L_PREPAY_CNT
        FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
       WHERE AID.INVOICE_ID IN (L_POS_HDR.INVOICE_ID, L_CR_HDR.INVOICE_ID)
         AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
         AND NVL(AID.REVERSAL_FLAG, 'N') = 'N';

      IF L_PREPAY_CNT > 0 THEN
         FINISH_FAIL('E011', '存在 ' || L_PREPAY_CNT || ' 条未冲销预付款核销分配，禁止 0 金额虚拟支付');
         RETURN;
      END IF;

      -- 8. 门禁 G4 & G5：无冻结计划行、方向正确、无部分付款、待付净额严格为 0。
      IF L_POS_HOLD_NUM IS NOT NULL OR L_CR_HOLD_NUM IS NOT NULL THEN
         FINISH_FAIL('E012', '付款计划存在冻结行(HOLD_FLAG=Y)，正数冻结行=' ||
                             NVL(TO_CHAR(L_POS_HOLD_NUM), '无') || '，负数冻结行=' ||
                             NVL(TO_CHAR(L_CR_HOLD_NUM), '无'));
         RETURN;
      END IF;

      IF L_POS_SCHEDS.COUNT = 0 OR L_CR_SCHEDS.COUNT = 0 OR
         ROUND(L_POS_TOTAL_REM, 2) <= 0 OR ROUND(L_CR_TOTAL_REM, 2) >= 0 THEN
         FINISH_FAIL('E013', '付款计划待付行缺失或余额方向异常，正数待付=' ||
                             L_POS_TOTAL_REM || '(' || L_POS_SCHEDS.COUNT || '行)，负数待付=' ||
                             L_CR_TOTAL_REM || '(' || L_CR_SCHEDS.COUNT || '行)');
         RETURN;
      END IF;

      IF ROUND(L_POS_TOTAL_REM + L_CR_TOTAL_REM, 2) <> 0 OR
         ROUND(NVL(L_POS_HDR.AMOUNT_PAID, 0), 2) <> 0 OR
         ROUND(NVL(L_CR_HDR.AMOUNT_PAID, 0), 2) <> 0 OR
         ROUND(ABS(L_POS_TOTAL_REM) - ABS(L_POS_HDR.INVOICE_AMOUNT), 2) <> 0 OR
         ROUND(ABS(L_CR_TOTAL_REM) - ABS(L_CR_HDR.INVOICE_AMOUNT), 2) <> 0 THEN
         FINISH_FAIL('E014', '正负待付余额合计不为 0 或已发生部分付款，正数原额/未付=' ||
                             L_POS_HDR.INVOICE_AMOUNT || '/' || L_POS_TOTAL_REM ||
                             '，负数原额/未付=' || L_CR_HDR.INVOICE_AMOUNT || '/' || L_CR_TOTAL_REM);
         RETURN;
      END IF;

      -- 9. 门禁 G6：防重校验（排除已作废 VOIDED 与已冲销行，确保作废后允许重跑）。
      SELECT COUNT(1),
             MAX(TO_CHAR(AC.CHECK_ID) || '/' || TO_CHAR(AC.CHECK_NUMBER))
        INTO L_DUP_CNT,
             L_DUP_CHECK_INFO
        FROM AP_INVOICE_PAYMENTS_ALL AIP,
             AP_CHECKS_ALL           AC
       WHERE AIP.CHECK_ID = AC.CHECK_ID
         AND AC.ATTRIBUTE_CATEGORY IN (G_ERP_ZERO_PAY_MARK, G_HEC_ZERO_PAY_MARK)
         AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
         AND NVL(AIP.REVERSAL_FLAG, 'N') = 'N'
         AND AIP.INVOICE_ID IN (L_POS_HDR.INVOICE_ID, L_CR_HDR.INVOICE_ID);

      IF L_DUP_CNT > 0 THEN
         FINISH_FAIL('E016', '发票已存在有效 0 金额虚拟付款(CHECK_ID/CHECK_NUMBER=' ||
                             L_DUP_CHECK_INFO || ')，禁止重复创建');
         RETURN;
      END IF;

      -- 10. 账套本位币与外币汇率一致性校验。
      SELECT GSOB.CURRENCY_CODE
        INTO L_BASE_CURRENCY
        FROM GL_SETS_OF_BOOKS GSOB
       WHERE GSOB.SET_OF_BOOKS_ID = L_POS_HDR.SET_OF_BOOKS_ID;

      IF L_POS_HDR.CURRENCY_CODE <> L_BASE_CURRENCY THEN
         IF L_POS_HDR.PAYMENT_CURRENCY_CODE <> L_POS_HDR.CURRENCY_CODE OR
            L_CR_HDR.PAYMENT_CURRENCY_CODE  <> L_CR_HDR.CURRENCY_CODE THEN
            FINISH_FAIL('E015', '外币不支持跨币种付款，发票币种=' || L_POS_HDR.CURRENCY_CODE ||
                                '，正/负付款币种=' || L_POS_HDR.PAYMENT_CURRENCY_CODE || '/' ||
                                L_CR_HDR.PAYMENT_CURRENCY_CODE);
            RETURN;
         END IF;

         IF L_POS_HDR.EXCHANGE_RATE IS NULL OR L_CR_HDR.EXCHANGE_RATE IS NULL OR
            L_POS_HDR.EXCHANGE_RATE <> L_CR_HDR.EXCHANGE_RATE OR
            NVL(L_POS_HDR.EXCHANGE_RATE_TYPE, '#') <> NVL(L_CR_HDR.EXCHANGE_RATE_TYPE, '#') THEN
            FINISH_FAIL('E015', '外币正负发票汇率或汇率类型不一致，正数=' ||
                                L_POS_HDR.EXCHANGE_RATE || '/' || L_POS_HDR.EXCHANGE_RATE_TYPE ||
                                '，负数=' || L_CR_HDR.EXCHANGE_RATE || '/' || L_CR_HDR.EXCHANGE_RATE_TYPE);
            RETURN;
         END IF;

         L_PAY_EXCHANGE_RATE := L_POS_HDR.EXCHANGE_RATE;
         L_PAY_EXCHANGE_TYPE := L_POS_HDR.EXCHANGE_RATE_TYPE;
         L_PAY_EXCHANGE_DATE := NVL(L_POS_HDR.EXCHANGE_DATE, L_PAYMENT_DATE);
      END IF;

      -- 11. 付款日期防倒挂及 AP 打开期间校验（必须在自动建户之前，且排除调整期）。
      IF L_PAYMENT_DATE < TRUNC(L_POS_HDR.GL_DATE) THEN
         FINISH_FAIL('E017', '反冲发票 GL 日期(' || TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') ||
                             ')早于原正数计提发票 GL 日期(' || TO_CHAR(L_POS_HDR.GL_DATE, 'YYYY-MM-DD') || ')');
         RETURN;
      END IF;

      BEGIN
         SELECT GPS.PERIOD_NAME
           INTO L_PERIOD_NAME
           FROM GL_PERIOD_STATUSES GPS,
                FND_APPLICATION    FA
          WHERE GPS.SET_OF_BOOKS_ID        = L_POS_HDR.SET_OF_BOOKS_ID
            AND GPS.APPLICATION_ID         = FA.APPLICATION_ID
            AND FA.APPLICATION_SHORT_NAME  = 'SQLAP'
            AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
            AND GPS.CLOSING_STATUS         = 'O'
            AND L_PAYMENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
      EXCEPTION
         WHEN OTHERS THEN
            FINISH_FAIL('E019', '付款日期(' || TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') ||
                                ')对应的 AP 会计期间未打开，SET_OF_BOOKS_ID=' || L_POS_HDR.SET_OF_BOOKS_ID);
            RETURN;
      END;

      -- 12. 严格规则查找虚拟银行；未命中或缺标志时（预览模式只读预检，正式模式自治自动建户/补全）。
      IF FIND_STRICT_VIRTUAL_BANK(P_ORG_ID        => P_ORG_ID,
                                  P_COMPANY_CODE  => P_COMPANY_CODE,
                                  P_INV_CURRENCY  => L_POS_HDR.CURRENCY_CODE,
                                  P_BASE_CURRENCY => L_BASE_CURRENCY,
                                  X_BANK_REC      => L_BANK_REC,
                                  X_MATCH_CNT     => L_BANK_MATCH_CNT,
                                  X_CONFLICT_MSG  => L_BANK_CONFLICT)
         AND L_BANK_REC.FLAGS_READY = 'Y' THEN
         L_PREVIEW_BANK_TAG := 'MATCHED(' || L_BANK_REC.BANK_ACCOUNT_NAME || ')';
      ELSIF L_BANK_MATCH_CNT > 1 THEN
         FINISH_FAIL('E018', '严格规则命中多条同优先级虚拟银行冲突：' || L_BANK_CONFLICT);
         RETURN;
      ELSE
         -- 12.1 预览模式绝对不写库不建户，仅做只读可行性预检并输出提示。
         IF NVL(P_PREVIEW_ONLY, 'N') = 'Y' THEN
            IF L_BANK_MATCH_CNT = 1 AND L_BANK_REC.FLAGS_READY = 'N' THEN
               L_PREVIEW_BANK_TAG := 'AUTO_ENABLE_FLAGS_REQUIRED(' || L_BANK_REC.BANK_ACCOUNT_NAME || ')';
            ELSE
               -- 预检法人、标杆分行、7段COA/291104、单据序列。
               IF P_LEGAL_ENTITY_ID IS NULL THEN
                  FINISH_FAIL('E023', '预览预检失败：业务实体缺少 DEFAULT_LEGAL_CONTEXT_ID');
                  RETURN;
               END IF;
               BEGIN
                  SELECT XEP.PARTY_ID INTO L_TMP_LE_PARTY_ID FROM XLE_ENTITY_PROFILES XEP WHERE XEP.LEGAL_ENTITY_ID = P_LEGAL_ENTITY_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     FINISH_FAIL('E023', '预览预检失败：缺少法人 PARTY_ID');
                     RETURN;
               END;
               IF NOT RESOLVE_TEMPLATE_BANK_BRANCH(L_TMP_BANK_ID, L_TMP_BRANCH_ID, L_SUB_ERR_MSG) THEN
                  FINISH_FAIL('E023', '预览预检失败：' || L_SUB_ERR_MSG);
                  RETURN;
               END IF;
               IF NOT RESOLVE_291104_CCID(L_POS_HDR.SET_OF_BOOKS_ID, P_COMPANY_CODE, 'Y',
                                          L_TMP_CCID, L_TMP_SEGS, L_SUB_ERR_MSG) THEN
                  FINISH_FAIL('E023', '预览预检失败：' || L_SUB_ERR_MSG);
                  RETURN;
               END IF;
               L_PREVIEW_BANK_TAG := 'AUTO_CREATE_REQUIRED(' || P_COMPANY_CODE || G_VP_BANK_NAME_DISPLAY || ',SEGS=' || L_TMP_SEGS || ')';
            END IF;
         ELSE
            -- 12.2 正式模式触发自治事务 + 单 OU DBMS_LOCK 分级自动建户/补全。
            IF NOT AUTO_CREATE_VIRTUAL_BANK(P_ORG_ID          => P_ORG_ID,
                                            P_COMPANY_CODE    => P_COMPANY_CODE,
                                            P_LEGAL_ENTITY_ID => P_LEGAL_ENTITY_ID,
                                            P_SET_OF_BOOKS_ID => L_POS_HDR.SET_OF_BOOKS_ID,
                                            P_INV_CURRENCY    => L_POS_HDR.CURRENCY_CODE,
                                            P_BASE_CURRENCY   => L_BASE_CURRENCY,
                                            P_PAYMENT_DATE    => L_PAYMENT_DATE,
                                            X_BANK_REC        => L_BANK_REC,
                                            X_AUTO_FLAG       => L_AUTO_BANK_FLAG,
                                            X_AUTO_MSG        => L_AUTO_BANK_MSG,
                                            X_ERROR_CODE      => L_SUB_ERR_CODE,
                                            X_ERROR_MSG       => L_SUB_ERR_MSG) THEN
               FINISH_FAIL(NVL(L_SUB_ERR_CODE, 'E024'),
                           L_SUB_ERR_MSG,
                           CASE WHEN L_SUB_ERR_CODE = 'E025' THEN G_STATUS_LOCK_SKIP ELSE G_STATUS_ERROR END);
               RETURN;
            END IF;
         END IF;
      END IF;

      -- 13. 解析付款单据序列（预览模式仅校验不耗号；正式模式必取非空 NEXTVAL）。
      IF NOT RESOLVE_DOC_SEQUENCE(P_SET_OF_BOOKS_ID     => L_POS_HDR.SET_OF_BOOKS_ID,
                                  P_PAYMENT_DATE        => L_PAYMENT_DATE,
                                  P_PAYMENT_METHOD_CODE => L_POS_HDR.PAYMENT_METHOD_CODE,
                                  P_DOC_CATEGORY_IN     => L_BANK_REC.PAYMENT_DOC_CATEGORY,
                                  P_FETCH_NEXTVAL       => CASE WHEN NVL(P_PREVIEW_ONLY, 'N') = 'Y' THEN 'N' ELSE 'Y' END,
                                  X_DOC_CATEGORY_OUT    => L_DOC_CATEGORY,
                                  X_DOC_SEQUENCE_ID     => L_DOC_SEQ_ID,
                                  X_DOC_SEQUENCE_VALUE  => L_DOC_SEQ_VAL,
                                  X_ERROR_MSG           => L_SUB_ERR_MSG) THEN
         FINISH_FAIL('E020', L_SUB_ERR_MSG);
         RETURN;
      END IF;

      -- 13.1 预览模式至此全部门禁通过，回滚释放行锁并输出预览通过记录。
      IF NVL(P_PREVIEW_ONLY, 'N') = 'Y' THEN
         ROLLBACK TO SP_ERP_CR_ZERO_ONE;
         X_RESULT_STATUS := G_STATUS_SUCCESS;
         X_RESULT_MSG    := '预览通过：' || L_PREVIEW_BANK_TAG || '，期间=' || L_PERIOD_NAME || '，类别=' || L_DOC_CATEGORY;
         OUT_MSG(P_COMPANY_CODE || ' | ' ||
                 L_POS_HDR.INVOICE_NUM || '(' || L_POS_HDR.INVOICE_TYPE || ') | ' ||
                 L_CR_HDR.INVOICE_NUM || '(' || L_CR_HDR.INVOICE_TYPE || ') | ' ||
                 L_CR_HDR.CURRENCY_CODE || ' | ' ||
                 TO_CHAR(L_POS_TOTAL_REM) || ' | ' ||
                 TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') || ' | ' ||
                 L_PREVIEW_BANK_TAG || ' | PASS | 校验通过(零写库)');
         RETURN;
      END IF;

      -- 14. 正式写入 AP_CHECKS_ALL 0 金额付款头（PAYMENT_TYPE_FLAG='Q'）。
      SELECT AP_CHECKS_S.NEXTVAL INTO L_CHECK_ID FROM DUAL;
      SELECT CUX_AP_CHECK_NUMBER_S.NEXTVAL INTO L_CHECK_NUMBER FROM DUAL;
      SELECT IBY_PAYMENTS_ALL_S.NEXTVAL INTO L_PAYMENT_ID FROM DUAL;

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
         L_BANK_REC.BANK_ACCT_USE_ID,
         L_BANK_REC.BANK_ACCOUNT_NAME,
         L_PAYMENT_DATE,
         L_CHECK_ID,
         L_CHECK_NUMBER,
         L_POS_HDR.CURRENCY_CODE,
         L_USER_ID,
         SYSDATE,
         'Q',
         L_POS_HDR.ADDRESS_LINE1,
         L_POS_HDR.ADDRESS_LINE2,
         L_POS_HDR.ADDRESS_LINE3,
         SUBSTRB('ERP计提反冲0付款-' || L_CR_HDR.INVOICE_NUM, 1, 255),
         NULL,
         NULL,
         L_POS_HDR.CITY,
         L_POS_HDR.COUNTRY,
         L_USER_ID,
         SYSDATE,
         L_LOGIN_ID,
         'NEGOTIABLE',
         L_POS_HDR.VENDOR_NAME,
         L_POS_HDR.VENDOR_SITE_CODE,
         NULL,
         L_POS_HDR.ZIP,
         L_BANK_REC.BANK_ACCOUNT_NUM,
         NULL,
         L_BANK_REC.BANK_ACCOUNT_TYPE,
         NULL,
         L_PAY_EXCHANGE_RATE,
         L_PAY_EXCHANGE_TYPE,
         L_PAY_EXCHANGE_DATE,
         CASE WHEN L_PAY_EXCHANGE_RATE IS NULL THEN NULL ELSE 0 END,
         NULL,
         NULL,
         NULL,
         L_DOC_CATEGORY,
         L_DOC_SEQ_ID,
         L_DOC_SEQ_VAL,
         L_POS_HDR.PROVINCE,
         NULL,
         NULL,
         L_POS_HDR.STATE,
         NULL,
         NULL,
         NULL,
         L_CR_HDR.INVOICE_NUM,
         L_POS_HDR.INVOICE_NUM,
         TO_CHAR(L_CR_HDR.INVOICE_ID) || '/' || TO_CHAR(L_POS_HDR.INVOICE_ID),
         G_ERP_ZERO_PAY_MARK,
         SUBSTRB('ERP计提费用反冲0金额付款:' || L_POS_HDR.INVOICE_NUM || '/' || L_CR_HDR.INVOICE_NUM, 1, 240),
         P_ORG_ID,
         L_POS_HDR.PAYMENT_METHOD_CODE,
         G_PAYMENT_PROFILE_ID,
         L_BANK_REC.PAYMENT_DOCUMENT_ID,
         L_POS_HDR.PARTY_ID,
         L_POS_HDR.PARTY_SITE_ID,
         L_POS_HDR.VENDOR_ID,
         L_POS_HDR.VENDOR_SITE_ID,
         P_LEGAL_ENTITY_ID,
         L_PAYMENT_ID,
         L_POS_HDR.VENDOR_NAME,
         L_POS_HDR.VENDOR_ID,
         L_POS_HDR.VENDOR_SITE_CODE,
         L_POS_HDR.VENDOR_SITE_ID);

      -- 15. 写入付款历史记录（与标杆多币种及本位币实库记录 100% 同构）。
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
                                                   X_PMT_CURRENCY_CODE           => L_POS_HDR.CURRENCY_CODE,
                                                   X_PMT_TO_BASE_XRATE_TYPE      => L_PAY_EXCHANGE_TYPE,
                                                   X_PMT_TO_BASE_XRATE_DATE      => NVL(L_PAY_EXCHANGE_DATE, L_PAYMENT_DATE),
                                                   X_PMT_TO_BASE_XRATE           => L_PAY_EXCHANGE_RATE,
                                                   X_TRX_BASE_AMOUNT             => CASE WHEN L_PAY_EXCHANGE_RATE IS NULL THEN NULL ELSE 0 END,
                                                   X_ERRORS_BASE_AMOUNT          => NULL,
                                                   X_CHARGES_BASE_AMOUNT         => NULL,
                                                   X_MATCHED_FLAG                => NULL,
                                                   X_REV_PMT_HIST_ID             => NULL,
                                                   X_CREATION_DATE               => SYSDATE,
                                                   X_CREATED_BY                  => L_USER_ID,
                                                   X_LAST_UPDATE_DATE            => SYSDATE,
                                                   X_LAST_UPDATED_BY             => L_USER_ID,
                                                   X_LAST_UPDATE_LOGIN           => L_LOGIN_ID,
                                                   X_PROGRAM_UPDATE_DATE         => NULL,
                                                   X_PROGRAM_APPLICATION_ID      => NULL,
                                                   X_PROGRAM_ID                  => NULL,
                                                   X_REQUEST_ID                  => L_REQ_ID,
                                                   X_CALLING_SEQUENCE            => L_API_NAME,
                                                   X_ACCOUNTING_EVENT_ID         => NULL,
                                                   X_ORG_ID                      => P_ORG_ID,
                                                   X_INVOICE_ADJUSTMENT_EVENT_ID => NULL);

      -- 16. 写入正负发票付款明细、更新付款计划与发票头状态，并生成会计事件。
      WRITE_INVOICE_PAYMENTS(L_POS_HDR, L_POS_SCHEDS);
      WRITE_INVOICE_PAYMENTS(L_CR_HDR, L_CR_SCHEDS);
      AP_ACCOUNTING_ZERO_PAY(L_CHECK_ID);

      -- 17. 主事务提交并写成功日志。
      COMMIT;

      X_RESULT_STATUS := G_STATUS_SUCCESS;
      X_RESULT_MSG    := '0金额付款创建成功，CHECK_ID=' || L_CHECK_ID ||
                         '，CHECK_NUMBER=' || L_CHECK_NUMBER ||
                         '，DOC_SEQ=' || L_DOC_SEQ_VAL ||
                         '，银行=' || L_BANK_REC.BANK_ACCOUNT_NAME ||
                         CASE WHEN L_AUTO_BANK_FLAG = 'Y' THEN '（本次自动建户/补全）' ELSE '' END;

      UPSERT_LOG(P_ORG_ID              => P_ORG_ID,
                 P_COMPANY_CODE        => P_COMPANY_CODE,
                 P_SET_OF_BOOKS_ID     => L_CR_HDR.SET_OF_BOOKS_ID,
                 P_CREDIT_INVOICE_ID   => P_CREDIT_INVOICE_ID,
                 P_CREDIT_INVOICE_NUM  => L_CR_HDR.INVOICE_NUM,
                 P_CREDIT_INVOICE_TYPE => L_CR_HDR.INVOICE_TYPE,
                 P_CREDIT_GL_DATE      => L_CR_HDR.GL_DATE,
                 P_POS_INVOICE_ID      => L_POS_HDR.INVOICE_ID,
                 P_POS_INVOICE_NUM     => L_POS_HDR.INVOICE_NUM,
                 P_POS_INVOICE_TYPE    => L_POS_HDR.INVOICE_TYPE,
                 P_POS_GL_DATE         => L_POS_HDR.GL_DATE,
                 P_VENDOR_ID           => L_CR_HDR.VENDOR_ID,
                 P_VENDOR_SITE_ID      => L_CR_HDR.VENDOR_SITE_ID,
                 P_CURRENCY_CODE       => L_CR_HDR.CURRENCY_CODE,
                 P_OFFSET_AMOUNT       => L_POS_TOTAL_REM,
                 P_PAYMENT_DATE        => L_PAYMENT_DATE,
                 P_BANK_ACCOUNT_ID     => L_BANK_REC.BANK_ACCOUNT_ID,
                 P_BANK_ACCOUNT_NAME   => L_BANK_REC.BANK_ACCOUNT_NAME,
                 P_AUTO_CREATED_FLAG   => L_AUTO_BANK_FLAG,
                 P_AUTO_CREATED_MSG    => L_AUTO_BANK_MSG,
                 P_CHECK_ID            => L_CHECK_ID,
                 P_CHECK_NUMBER        => L_CHECK_NUMBER,
                 P_DOC_SEQUENCE_VALUE  => L_DOC_SEQ_VAL,
                 P_PROCESS_STATUS      => G_STATUS_SUCCESS,
                 P_PROCESS_MESSAGE     => X_RESULT_MSG);

      OUT_MSG('【成功】公司=' || P_COMPANY_CODE || ' | 正数=' || L_POS_HDR.INVOICE_NUM ||
              ' | 负数=' || L_CR_HDR.INVOICE_NUM || ' | 币种=' || L_CR_HDR.CURRENCY_CODE ||
              ' | 金额=' || L_POS_TOTAL_REM || ' | 付款日=' || TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') ||
              ' | ' || X_RESULT_MSG);
   EXCEPTION
      WHEN OTHERS THEN
         FINISH_FAIL('E999', '未预期系统异常：' || SQLERRM || ' - ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
   END PROCESS_ONE_CREDIT_INVOICE;

   /*===============================================================
     Program Name:   MAIN
     Author      :   echizen_hua
     Created     :   2026-12-07
     Purpose     :   并发程序《CUX_ERP贷项发票反冲生成0金额付款》主入口实现
     Parameters  :   见包规范声明
     Return      :   无
     Description :   完成参数规范化、MOAC 权限校验、Profile 起始日期应用、单张/批量扫描、
                     逐笔隔离调用及汇总返回码计算。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-07   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE MAIN(ERRBUF         OUT NOCOPY VARCHAR2,
                  RETCODE        OUT NOCOPY VARCHAR2,
                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                  P_GL_DATE_FROM IN VARCHAR2 DEFAULT NULL,
                  P_GL_DATE_TO   IN VARCHAR2 DEFAULT NULL,
                  P_INVOICE_NUM  IN VARCHAR2 DEFAULT NULL,
                  P_PREVIEW_ONLY IN VARCHAR2 DEFAULT 'N') IS
      L_API_NAME          CONSTANT VARCHAR2(30) := 'MAIN';
      L_COMPANY_PARAM     VARCHAR2(100);
      L_INVOICE_PARAM     VARCHAR2(100);
      L_TARGET_CREDIT_NUM VARCHAR2(50) := NULL;
      L_PREVIEW_FLAG      VARCHAR2(1);
      L_ALL_ENABLED       VARCHAR2(10);
      L_SESSION_ORG_ID    NUMBER;
      L_SESSION_SHORT     VARCHAR2(30);
      L_TARGET_ORG_ID     NUMBER := NULL;
      L_TARGET_SHORT      VARCHAR2(30) := NULL;
      L_GL_DATE_FROM      DATE := NULL;
      L_GL_DATE_TO        DATE := NULL;
      L_PROFILE_DATE_STR  VARCHAR2(100);
      L_DATE_ERR          VARCHAR2(500);
      L_TOTAL_CNT         NUMBER := 0;
      L_SUCCESS_CNT       NUMBER := 0;
      L_ERROR_CNT         NUMBER := 0;
      L_LOCK_SKIP_CNT     NUMBER := 0;
      L_ONE_STATUS        VARCHAR2(30);
      L_ONE_MSG           VARCHAR2(2000);
      L_DIAG_CNT          NUMBER;
      L_DIAG_STATUS       VARCHAR2(1);
      L_DIAG_TYPE         VARCHAR2(25);
      L_DIAG_CANCEL       DATE;

      -- 1. 候选扫描游标：以 INVOICE_NUM LIKE 'JT%-1' 命中 AP_INVOICES_N6 索引，
      --    兼容 CREDIT 与 MIXED 负数反冲发票。
      CURSOR C_CANDIDATES(CP_ORG_ID       IN NUMBER,
                          CP_GL_DATE_FROM IN DATE,
                          CP_GL_DATE_TO   IN DATE,
                          CP_CREDIT_NUM   IN VARCHAR2) IS
         SELECT AIA.INVOICE_ID               AS CREDIT_INVOICE_ID,
                AIA.ORG_ID,
                HOU.SHORT_CODE               AS COMPANY_CODE,
                HOU.DEFAULT_LEGAL_CONTEXT_ID AS LEGAL_ENTITY_ID
           FROM AP_INVOICES_ALL    AIA,
                HR_OPERATING_UNITS HOU
          WHERE AIA.ORG_ID = HOU.ORGANIZATION_ID
            AND AIA.INVOICE_NUM LIKE 'JT%-1'
            AND LENGTH(AIA.INVOICE_NUM) >= 5
            AND AIA.SOURCE = G_MANUAL_SOURCE
            AND AIA.INVOICE_TYPE_LOOKUP_CODE IN ('CREDIT', 'MIXED')
            AND AIA.INVOICE_AMOUNT < 0
            AND AIA.CANCELLED_DATE IS NULL
            AND NVL(AIA.PAYMENT_STATUS_FLAG, 'N') <> 'Y'
            AND (CP_ORG_ID IS NULL OR AIA.ORG_ID = CP_ORG_ID)
            AND (CP_CREDIT_NUM IS NULL OR AIA.INVOICE_NUM = CP_CREDIT_NUM)
            AND (CP_CREDIT_NUM IS NOT NULL OR CP_GL_DATE_FROM IS NULL OR AIA.GL_DATE >= CP_GL_DATE_FROM)
            AND (CP_CREDIT_NUM IS NOT NULL OR CP_GL_DATE_TO   IS NULL OR AIA.GL_DATE <= CP_GL_DATE_TO)
            AND EXISTS (SELECT 1
                          FROM AP_PAYMENT_SCHEDULES_ALL APS
                         WHERE APS.INVOICE_ID = AIA.INVOICE_ID
                           AND NVL(APS.AMOUNT_REMAINING, 0) <> 0)
          ORDER BY AIA.ORG_ID, AIA.GL_DATE, AIA.INVOICE_ID;
   BEGIN
      RETCODE            := '0';
      ERRBUF             := NULL;
      G_LAST_INIT_ORG_ID := NULL;
      -- 0. 入口立即缓存并发请求 ID，避免后续 INIT_AP_RESP_CONTEXT 调用 APPS_INITIALIZE 将其重置为 -1。
      G_CONC_REQUEST_ID  := NVL(FND_GLOBAL.CONC_REQUEST_ID, -1);

      -- 1. 参数清洗与基础格式校验。
      L_COMPANY_PARAM := CLEAN_PARAM(P_COMPANY_CODE);
      L_INVOICE_PARAM := CLEAN_PARAM(P_INVOICE_NUM);
      L_PREVIEW_FLAG  := CASE WHEN UPPER(NVL(CLEAN_PARAM(P_PREVIEW_ONLY), 'N')) = 'Y' THEN 'Y' ELSE 'N' END;

      LOG_MSG(P_MSG => '开始执行《CUX_ERP贷项发票反冲生成0金额付款》，COMPANY=' || NVL(L_COMPANY_PARAM, '<NULL>') ||
                       '，GL_FROM=' || NVL(P_GL_DATE_FROM, '<NULL>') ||
                       '，GL_TO=' || NVL(P_GL_DATE_TO, '<NULL>') ||
                       '，INVOICE_NUM=' || NVL(L_INVOICE_PARAM, '<NULL>') ||
                       '，PREVIEW=' || L_PREVIEW_FLAG,
              P_MODULE => L_API_NAME);

      -- 1.1 日期参数解析与起止倒挂检查。
      IF NOT PARSE_INPUT_DATE(P_GL_DATE_FROM, L_GL_DATE_FROM, L_DATE_ERR) THEN
         RETCODE := '2';
         ERRBUF  := '[E002] 贷项GL日期起非法：' || L_DATE_ERR;
         OUT_MSG(ERRBUF);
         RETURN;
      END IF;

      IF NOT PARSE_INPUT_DATE(P_GL_DATE_TO, L_GL_DATE_TO, L_DATE_ERR) THEN
         RETCODE := '2';
         ERRBUF  := '[E002] 贷项GL日期止非法：' || L_DATE_ERR;
         OUT_MSG(ERRBUF);
         RETURN;
      END IF;

      IF L_GL_DATE_FROM IS NOT NULL AND L_GL_DATE_TO IS NOT NULL AND L_GL_DATE_FROM > L_GL_DATE_TO THEN
         RETCODE := '2';
         ERRBUF  := '[E002] 贷项GL日期起(' || TO_CHAR(L_GL_DATE_FROM, 'YYYY-MM-DD') ||
                    ')晚于贷项GL日期止(' || TO_CHAR(L_GL_DATE_TO, 'YYYY-MM-DD') || ')';
         OUT_MSG(ERRBUF);
         RETURN;
      END IF;

      -- 1.2 单张模式入参规范化：支持传正数号 JT...（自动拼 -1）或直接传负数号 JT...-1。
      IF L_INVOICE_PARAM IS NOT NULL THEN
         IF L_INVOICE_PARAM NOT LIKE 'JT%' THEN
            RETCODE := '2';
            ERRBUF  := '[E003] 指定发票编号必须以 JT 开头，当前值=' || L_INVOICE_PARAM;
            OUT_MSG(ERRBUF);
            RETURN;
         END IF;
         IF L_INVOICE_PARAM LIKE '%-1' THEN
            L_TARGET_CREDIT_NUM := L_INVOICE_PARAM;
         ELSE
            L_TARGET_CREDIT_NUM := L_INVOICE_PARAM || '-1';
            LOG_MSG(P_MSG => '单张模式输入正数号 ' || L_INVOICE_PARAM || '，自动转换为反冲号 ' || L_TARGET_CREDIT_NUM,
                    P_MODULE => L_API_NAME);
         END IF;
         IF LENGTH(L_TARGET_CREDIT_NUM) < 5 THEN
            RETCODE := '2';
            ERRBUF  := '[E003] 发票编号畸形，无法配对正数发票，当前值=' || L_TARGET_CREDIT_NUM;
            OUT_MSG(ERRBUF);
            RETURN;
         END IF;
      END IF;

      -- 2. 公司编码与 MOAC 权限隔离检查。
      L_ALL_ENABLED    := NVL(FND_PROFILE.VALUE(G_PROFILE_COMPANY_ALL), 'N');
      L_SESSION_ORG_ID := FND_PROFILE.VALUE('ORG_ID');
      IF L_SESSION_ORG_ID IS NOT NULL THEN
         BEGIN
            SELECT HOU.SHORT_CODE
              INTO L_SESSION_SHORT
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.ORGANIZATION_ID = L_SESSION_ORG_ID;
         EXCEPTION
            WHEN OTHERS THEN
               L_SESSION_SHORT := NULL;
         END;
      END IF;

      IF L_COMPANY_PARAM IS NULL OR UPPER(L_COMPANY_PARAM) = 'ALL' THEN
         -- 2.1 在有职责上下文时，未开通 CUX_HEC_COMPANY_ALL='Y' 禁止跨公司执行。
         IF NVL(FND_GLOBAL.RESP_ID, -1) > 0 AND L_ALL_ENABLED <> 'Y' THEN
            IF UPPER(NVL(L_COMPANY_PARAM, '#')) = 'ALL' THEN
               RETCODE := '2';
               ERRBUF  := '[E001] 当前职责未开通全账套权限(' || G_PROFILE_COMPANY_ALL || '=Y)，禁止传入 ALL';
               OUT_MSG(ERRBUF);
               RETURN;
            ELSIF L_SESSION_ORG_ID IS NOT NULL THEN
               L_TARGET_ORG_ID := L_SESSION_ORG_ID;
               L_TARGET_SHORT  := L_SESSION_SHORT;
               LOG_MSG(P_MSG => '未指定公司编码且无全账套权限，自动锁定当前职责 OU=' ||
                                L_TARGET_SHORT || '(' || L_TARGET_ORG_ID || ')',
                       P_MODULE => L_API_NAME);
            ELSE
               RETCODE := '2';
               ERRBUF  := '[E001] 未能识别当前职责业务实体且未开通全账套权限，请显式选择公司编码';
               OUT_MSG(ERRBUF);
               RETURN;
            END IF;
         ELSE
            L_TARGET_ORG_ID := NULL;
            L_TARGET_SHORT  := 'ALL';
         END IF;
      ELSE
         BEGIN
            SELECT HOU.ORGANIZATION_ID,
                   HOU.SHORT_CODE
              INTO L_TARGET_ORG_ID,
                   L_TARGET_SHORT
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.SHORT_CODE = L_COMPANY_PARAM
               AND (HOU.DATE_TO IS NULL OR HOU.DATE_TO > SYSDATE);
         EXCEPTION
            WHEN OTHERS THEN
               RETCODE := '2';
               ERRBUF  := '[E001] 未找到有效业务实体，公司编码=' || L_COMPANY_PARAM;
               OUT_MSG(ERRBUF);
               RETURN;
         END;

         IF NVL(FND_GLOBAL.RESP_ID, -1) > 0 AND L_ALL_ENABLED <> 'Y' AND
            L_SESSION_ORG_ID IS NOT NULL AND L_TARGET_ORG_ID <> L_SESSION_ORG_ID THEN
            RETCODE := '2';
            ERRBUF  := '[E001] 当前职责仅允许处理本公司(' || NVL(L_SESSION_SHORT, TO_CHAR(L_SESSION_ORG_ID)) ||
                       ')，禁止越权处理公司 ' || L_COMPANY_PARAM;
            OUT_MSG(ERRBUF);
            RETURN;
         END IF;
      END IF;

      -- 3. 批量模式未指定起始日期时，读取历史存量隔离 Profile：CUX_ERP_CREDIT_ZERO_START_DATE。
      IF L_TARGET_CREDIT_NUM IS NULL AND L_GL_DATE_FROM IS NULL THEN
         L_PROFILE_DATE_STR := CLEAN_PARAM(FND_PROFILE.VALUE(G_PROFILE_START_DATE));
         IF L_PROFILE_DATE_STR IS NOT NULL THEN
            IF NOT PARSE_INPUT_DATE(L_PROFILE_DATE_STR, L_GL_DATE_FROM, L_DATE_ERR) THEN
               RETCODE := '2';
               ERRBUF  := '[E002] Profile ' || G_PROFILE_START_DATE || ' 格式非法：' || L_DATE_ERR;
               OUT_MSG(ERRBUF);
               RETURN;
            END IF;
            LOG_MSG(P_MSG => '批量模式应用历史隔离起始日期(' || G_PROFILE_START_DATE || ')=' ||
                             TO_CHAR(L_GL_DATE_FROM, 'YYYY-MM-DD'),
                    P_MODULE => L_API_NAME);
         END IF;
      END IF;

      -- 4. 打印报表头信息（预览模式打印表头）。
      OUT_MSG('================================================================================');
      OUT_MSG('《CUX_ERP贷项发票反冲生成0金额付款》执行报告 | 模式=' ||
              CASE WHEN L_PREVIEW_FLAG = 'Y' THEN '仅预览演练(零写库)' ELSE '正式执行' END ||
              ' | 公司范围=' || NVL(L_TARGET_SHORT, 'ALL') ||
              ' | GL日期起=' || NVL(TO_CHAR(L_GL_DATE_FROM, 'YYYY-MM-DD'), '不限') ||
              ' | GL日期止=' || NVL(TO_CHAR(L_GL_DATE_TO, 'YYYY-MM-DD'), '不限') ||
              ' | 指定发票=' || NVL(L_TARGET_CREDIT_NUM, '批量'));
      OUT_MSG('================================================================================');
      IF L_PREVIEW_FLAG = 'Y' THEN
         OUT_MSG('公司 | 正数发票(类型) | 负数发票(类型) | 币种 | 对冲金额 | 付款日期 | 虚拟银行预检 | 结论 | 说明');
      END IF;

      -- 5. 遍历候选反冲发票逐对隔离处理。
      FOR R_CAND IN C_CANDIDATES(CP_ORG_ID       => L_TARGET_ORG_ID,
                                 CP_GL_DATE_FROM => L_GL_DATE_FROM,
                                 CP_GL_DATE_TO   => L_GL_DATE_TO,
                                 CP_CREDIT_NUM   => L_TARGET_CREDIT_NUM) LOOP
         L_TOTAL_CNT  := L_TOTAL_CNT + 1;
         L_ONE_STATUS := NULL;
         L_ONE_MSG    := NULL;

         PROCESS_ONE_CREDIT_INVOICE(P_CREDIT_INVOICE_ID => R_CAND.CREDIT_INVOICE_ID,
                                    P_ORG_ID            => R_CAND.ORG_ID,
                                    P_COMPANY_CODE      => R_CAND.COMPANY_CODE,
                                    P_LEGAL_ENTITY_ID   => R_CAND.LEGAL_ENTITY_ID,
                                    P_PREVIEW_ONLY      => L_PREVIEW_FLAG,
                                    X_RESULT_STATUS     => L_ONE_STATUS,
                                    X_RESULT_MSG        => L_ONE_MSG);

         IF L_ONE_STATUS = G_STATUS_SUCCESS THEN
            L_SUCCESS_CNT := L_SUCCESS_CNT + 1;
         ELSIF L_ONE_STATUS = G_STATUS_LOCK_SKIP THEN
            L_LOCK_SKIP_CNT := L_LOCK_SKIP_CNT + 1;
         ELSE
            L_ERROR_CNT := L_ERROR_CNT + 1;
         END IF;
      END LOOP;

      -- 6. 单张模式未命中候选时输出精确诊断原因，避免静默空跑误导。
      IF L_TOTAL_CNT = 0 AND L_TARGET_CREDIT_NUM IS NOT NULL THEN
         SELECT COUNT(1),
                MAX(AIA.PAYMENT_STATUS_FLAG),
                MAX(AIA.INVOICE_TYPE_LOOKUP_CODE),
                MAX(AIA.CANCELLED_DATE)
           INTO L_DIAG_CNT,
                L_DIAG_STATUS,
                L_DIAG_TYPE,
                L_DIAG_CANCEL
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.INVOICE_NUM = L_TARGET_CREDIT_NUM
            AND (L_TARGET_ORG_ID IS NULL OR AIA.ORG_ID = L_TARGET_ORG_ID);

         RETCODE := '2';
         IF L_DIAG_CNT = 0 THEN
            ERRBUF := '[E004] 未找到指定反冲负数发票，INVOICE_NUM=' || L_TARGET_CREDIT_NUM;
         ELSIF L_DIAG_CANCEL IS NOT NULL THEN
            ERRBUF := '[E006] 指定反冲负数发票已取消，INVOICE_NUM=' || L_TARGET_CREDIT_NUM;
         ELSIF NVL(L_DIAG_STATUS, 'N') = 'Y' THEN
            ERRBUF := '[E016] 指定反冲负数发票已付清(PAYMENT_STATUS_FLAG=Y)，无需重复处理，INVOICE_NUM=' || L_TARGET_CREDIT_NUM;
         ELSE
            ERRBUF := '[E006] 指定反冲负数发票不满足候选条件（需 Manual Invoice Entry、CREDIT/MIXED 且金额<0、有未付余额），当前类型=' ||
                      NVL(L_DIAG_TYPE, 'NULL') || '，INVOICE_NUM=' || L_TARGET_CREDIT_NUM;
         END IF;
         OUT_MSG(ERRBUF);
         RETURN;
      END IF;

      -- 7. 计算最终批量返回码并输出汇总统计。
      IF L_TOTAL_CNT = 0 THEN
         RETCODE := '0';
         ERRBUF  := '处理完成，本次无待处理的 JT%-1 手工反冲计提发票';
      ELSIF L_ERROR_CNT = 0 THEN
         RETCODE := '0';
         ERRBUF  := '处理完成，总数=' || L_TOTAL_CNT ||
                    '，成功=' || L_SUCCESS_CNT ||
                    '，锁忙跳过=' || L_LOCK_SKIP_CNT || '，失败=0';
      ELSIF L_SUCCESS_CNT > 0 OR L_LOCK_SKIP_CNT > 0 THEN
         RETCODE := '1';
         ERRBUF  := '处理完成（部分失败），总数=' || L_TOTAL_CNT ||
                    '，成功=' || L_SUCCESS_CNT ||
                    '，锁忙跳过=' || L_LOCK_SKIP_CNT ||
                    '，失败=' || L_ERROR_CNT;
      ELSE
         RETCODE := '2';
         ERRBUF  := '处理完成（全部失败），总数=' || L_TOTAL_CNT ||
                    '，成功=0，锁忙跳过=0，失败=' || L_ERROR_CNT;
      END IF;

      OUT_MSG('================================================================================');
      OUT_MSG(ERRBUF);
      OUT_MSG('================================================================================');
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         RETCODE := '2';
         ERRBUF  := '主程序执行异常：' || SQLERRM || ' - ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         OUT_MSG(ERRBUF);
   END MAIN;

END CUX_ERP_CREDIT_ZERO_PAY_PKG;
/
