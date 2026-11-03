-- ############################################################################
-- 《CUX_坏账计提生成收款单》V2.1
-- 口径：按 CUX_HEC_GL_INTERFACE 的 ATTRIBUTE1（单据类型）+ ATTRIBUTE2（客户编码）
--       用独立包生成 AR 收款单；不修改 GL 导入、不依赖凭证、接口表只读。
-- 状态与结果写独立控制表 CUX_BAD_DEBT_REC_CTRL（N/S/E）。
-- V2.1 变更：①金额改取 291103 贷方合计并做科目方向校验；②补齐 AR 收款单弹性域
--           ATTRIBUTE1(现金流量)/ATTRIBUTE2(事业部)；③幂等升级为四要素比对。
-- ############################################################################
CREATE OR REPLACE PACKAGE APPS.CUX_BAD_DEBT_TO_REC_PKG IS
/*===============================================================
  Program Name:   CUX_BAD_DEBT_TO_REC_PKG
  Author      :   echizen_hua
  Created     :   2026-11-02
  Purpose     :   按费控总账接口表的单据类型与客户编码生成 AR 坏账核销收款单
  Parameters  :   无
  Return      :   无
  Description :   扫描 CUX_HEC_GL_INTERFACE 中 ATTRIBUTE1 为目标类型的数据，按
                  (OU_CODE, SOURCE_REFERENCE) 聚合后逐单调用 AR_RECEIPT_API_PUB.CREATE_CASH
                  创建收款单；处理状态写入独立控制表，不回写接口表任何字段。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-11-02   echizen_hua       Creation（接口表驱动，回写 ATTRIBUTE3~8）
  V2.0      2026-11-02   echizen_hua       按最终口径重写：接口表只读、状态写独立控制表、
                                           去除凭证门禁与追溯、保留期间/幂等/主数据等防呆
  V2.1      2026-11-03   echizen_hua       ①收款金额改取 291103 贷方合计并校验借贷方向；
                                           ②补齐 AR 收款单弹性域 ATTRIBUTE1/ATTRIBUTE2；
                                           ③幂等升级为客户/金额/币种/收款方法四要素比对
===============================================================*/

  /*===============================================================
    Program Name:   MAIN
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   并发程序主调度入口
    Parameters  :
                 out    ERRBUF              -- 并发请求错误输出
                 out    RETCODE             -- 并发请求状态码 (0正常/1警告/2错误)
                 in     P_OU_CODE           -- 公司简码 (HR_OPERATING_UNITS.SHORT_CODE)
                 in     P_PERIOD_NAME       -- 会计期间 (YYYY-MM)
                 in     P_DATE_FROM         -- 会计日期起
                 in     P_DATE_TO           -- 会计日期止
                 in     P_SOURCE_REFERENCE  -- 指定费控单据号
    Return      :   无
    Description :   按 ATTRIBUTE1/ATTRIBUTE2 选单，逐单生成 AR 收款单并写控制表
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
    V2.0      2026-11-02   echizen_hua       接口表只读；控制表承载状态
  ===============================================================*/
  PROCEDURE MAIN(ERRBUF             OUT VARCHAR2,
                 RETCODE            OUT VARCHAR2,
                 P_OU_CODE          IN  VARCHAR2 DEFAULT NULL,
                 P_PERIOD_NAME      IN  VARCHAR2 DEFAULT NULL,
                 P_DATE_FROM        IN  VARCHAR2 DEFAULT NULL,
                 P_DATE_TO          IN  VARCHAR2 DEFAULT NULL,
                 P_SOURCE_REFERENCE IN  VARCHAR2 DEFAULT NULL);

END CUX_BAD_DEBT_TO_REC_PKG;
/

CREATE OR REPLACE PACKAGE BODY APPS.CUX_BAD_DEBT_TO_REC_PKG IS

  -- 1 常量：单据类型、金额容差、控制表状态
  G_PKG_NAME      CONSTANT VARCHAR2(30) := 'CUX_BAD_DEBT_TO_REC_PKG';
  C_DOC_TYPE      CONSTANT VARCHAR2(40) := '单项坏账计提、核销';
  C_AMT_TOLERANCE CONSTANT NUMBER       := 0.005;
  C_STATUS_NEW    CONSTANT VARCHAR2(1)  := 'N';
  C_STATUS_SUCC   CONSTANT VARCHAR2(1)  := 'S';
  C_STATUS_ERR    CONSTANT VARCHAR2(1)  := 'E';
  -- V2.2：GL 接口表的「已处理完成」状态，只有该状态才允许生成收款单
  C_GL_STATUS_COMPLETE CONSTANT VARCHAR2(30) := 'COMPLETE';

  -- 2 会话上下文
  G_USER_ID    NUMBER := FND_GLOBAL.USER_ID;
  G_RESP_ID    NUMBER := FND_GLOBAL.RESP_ID;
  G_APPL_ID    NUMBER := FND_GLOBAL.RESP_APPL_ID;
  G_REQUEST_ID NUMBER := NVL(FND_GLOBAL.CONC_REQUEST_ID, -1);

  -- 3 候选单据游标：按 ATTRIBUTE1 过滤，按 (OU_CODE, SOURCE_REFERENCE) 聚合
  --   注意：不在此过滤 ENTERED_DR，贷方行必须参与借贷平衡校验
  --   V2.1：增加科目段解析。坏账核销的标准方向为 借 124101(坏账准备) / 贷 291103(应收总账中转)，
  --         收款金额改取「贷方科目段=291103 的合计」，并据此识别方向相反的单据。
  CURSOR CUR_DOC(P_OU_CODE          VARCHAR2,
                 P_PERIOD_NAME      VARCHAR2,
                 P_DATE_FROM        DATE,
                 P_DATE_TO          DATE,
                 P_SOURCE_REFERENCE VARCHAR2) IS
    SELECT T.SOURCE_REFERENCE,
           T.OU_CODE,
           MAX(T.SOURCE_CODE)                                        AS SOURCE_CODE,
           MAX(T.CURRENCY_CODE)                                      AS CURRENCY_CODE,
           MAX(T.ACCOUNTING_DATE)                                    AS ACCOUNTING_DATE,
           MAX(T.PERIOD_NAME)                                        AS PERIOD_NAME,
           SUM(CASE WHEN NVL(T.ENTERED_DR, 0) > 0 THEN T.ENTERED_DR ELSE 0 END) AS SUM_DR,
           SUM(NVL(T.ENTERED_CR, 0))                                 AS SUM_CR,
           -- 3.1 贷方科目段=291103（中转科目-应收总账中转）的合计，作为收款金额唯一来源
           SUM(CASE WHEN REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 3) = '291103'
                    THEN NVL(T.ENTERED_CR, 0) ELSE 0 END)            AS SUM_CR_291103,
           -- 3.2 贷方存在非 291103 科目的行数，用于识别贷方方向不唯一的单据
           COUNT(CASE WHEN NVL(T.ENTERED_CR, 0) <> 0
                       AND NVL(REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 3), '#') <> '291103'
                      THEN 1 END)                                    AS CR_OTHER_CNT,
           -- 3.3 借方科目段=124101（坏账准备:应收帐款）的合计，用于方向校验留痕
           SUM(CASE WHEN REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 3) = '124101'
                    THEN NVL(T.ENTERED_DR, 0) ELSE 0 END)            AS SUM_DR_124101,
           -- 3.4 取 291103 贷方行的成本中心段（第 2 段），用于反查事业部
           MAX(CASE WHEN REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 3) = '291103'
                    THEN REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 2) END) AS BIZ_SUBJECT,
           -- 3.5 291103 贷方行成本中心段的去重个数，多值时无法确定唯一事业部
           COUNT(DISTINCT CASE WHEN REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 3) = '291103'
                               THEN REGEXP_SUBSTR(T.CONCATENATED_SEGMENTS, '[^.]+', 1, 2) END) AS BIZ_CNT,
           -- 3.6 V2.2：整单 GL 处理状态。只有全部行都 COMPLETE 才允许生成收款单
           MAX(NVL(TRIM(T.PROCESS_STATUS), '#'))                     AS GL_PROCESS_STATUS,
           COUNT(DISTINCT NVL(TRIM(T.PROCESS_STATUS), '#'))          AS GL_STATUS_CNT,
           MAX(T.DESCRIPTION)                                        AS DESCRIPTION,
           COUNT(*)                                                  AS LINE_CNT,
           COUNT(DISTINCT NVL(T.SOURCE_CODE, '#'))                   AS SRC_CNT,
           COUNT(DISTINCT NVL(T.CURRENCY_CODE, '#'))                 AS CURR_CNT,
           COUNT(DISTINCT NVL(T.PERIOD_NAME, '#'))                   AS PERIOD_CNT,
           COUNT(DISTINCT NVL(T.ACCOUNTING_DATE, DATE '1900-01-01')) AS DATE_CNT,
           COUNT(DISTINCT NVL(TRIM(T.ATTRIBUTE2), '#'))              AS CUST_CNT,
           MAX(TRIM(T.ATTRIBUTE2))                                   AS CUSTOMER_NUMBER
      FROM APPS.CUX_HEC_GL_INTERFACE T
     WHERE TRIM(T.ATTRIBUTE1) = C_DOC_TYPE
       AND (P_OU_CODE IS NULL OR TO_CHAR(T.OU_CODE) = P_OU_CODE)
       AND (P_PERIOD_NAME IS NULL OR T.PERIOD_NAME = P_PERIOD_NAME)
       AND (P_DATE_FROM IS NULL OR T.ACCOUNTING_DATE >= P_DATE_FROM)
       AND (P_DATE_TO IS NULL OR T.ACCOUNTING_DATE <= P_DATE_TO)
       AND (P_SOURCE_REFERENCE IS NULL OR T.SOURCE_REFERENCE = P_SOURCE_REFERENCE)
     GROUP BY T.SOURCE_REFERENCE, T.OU_CODE
     ORDER BY T.SOURCE_REFERENCE, T.OU_CODE;

  /*===============================================================
    Program Name:   LOG_MSG
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   统一日志输出
    Parameters  :
               in     P_MSG   -- 日志内容
               in     P_FUNC  -- 所属方法名
    Return      :   无
    Description :   先写并发请求日志，再按项目规范写 CUX_COMMON_UTL.LOG_MSG；日志失败不影响业务。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE LOG_MSG(P_MSG IN VARCHAR2, P_FUNC IN VARCHAR2 DEFAULT 'MAIN') IS
  BEGIN
    -- 1 并发请求日志
    FND_FILE.PUT_LINE(FND_FILE.LOG, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' ' || P_MSG);
    -- 2 项目统一日志表
    CUX_COMMON_UTL.LOG_MSG(P_MSG           => SUBSTRB(P_MSG, 1, 2000),
                           P_PACKAGE_NAME  => G_PKG_NAME,
                           P_FUNCTION_NAME => P_FUNC);
  EXCEPTION
    WHEN OTHERS THEN
      FND_FILE.PUT_LINE(FND_FILE.LOG, 'WARN: CUX_COMMON_UTL.LOG_MSG 失败: ' || SQLERRM);
  END LOG_MSG;

  /*===============================================================
    Program Name:   TO_DATE_SAFE
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   兼容 FND 标准格式与 YYYY-MM-DD 的日期解析
    Parameters  :
               in     P_STR -- 日期字符串
    Return      :   DATE，失败或空返回 NULL
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION TO_DATE_SAFE(P_STR IN VARCHAR2) RETURN DATE IS
  BEGIN
    -- 1 空值返回 NULL
    IF P_STR IS NULL OR TRIM(P_STR) IS NULL THEN
      RETURN NULL;
    END IF;
    -- 2 带斜杠按 FND 标准格式
    IF INSTR(P_STR, '/') > 0 THEN
      RETURN FND_DATE.CANONICAL_TO_DATE(P_STR);
    END IF;
    -- 3 其余按 YYYY-MM-DD
    RETURN TO_DATE(TRIM(P_STR), 'YYYY-MM-DD');
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END TO_DATE_SAFE;

  /*===============================================================
    Program Name:   GET_ORG_ID
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   公司简码反查组织 ID
    Parameters  :
               in     P_OU_CODE -- 公司简码
               out    X_MSG     -- 错误信息
    Return      :   NUMBER，失败返回 NULL
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_ORG_ID(P_OU_CODE IN VARCHAR2, X_MSG OUT VARCHAR2) RETURN NUMBER IS
    L_ORG_ID NUMBER;
    L_CNT    NUMBER := 0;
  BEGIN
    -- 1 简码是否存在
    SELECT COUNT(*) INTO L_CNT
      FROM HR_OPERATING_UNITS HOU
     WHERE HOU.SHORT_CODE = P_OU_CODE;

    IF L_CNT = 0 THEN
      X_MSG := '公司代码 ' || P_OU_CODE || ' 未配置组织映射 (HR_OPERATING_UNITS.SHORT_CODE)';
      RETURN NULL;
    END IF;

    -- 2 优先取有效记录，全部失效时兜底取最小值
    BEGIN
      SELECT HOU.ORGANIZATION_ID INTO L_ORG_ID
        FROM HR_OPERATING_UNITS HOU
       WHERE HOU.SHORT_CODE = P_OU_CODE
         AND NVL(HOU.DATE_TO, SYSDATE + 1) > SYSDATE
         AND ROWNUM = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        SELECT MIN(HOU.ORGANIZATION_ID) INTO L_ORG_ID
          FROM HR_OPERATING_UNITS HOU
         WHERE HOU.SHORT_CODE = P_OU_CODE;
    END;

    RETURN L_ORG_ID;
  EXCEPTION
    WHEN OTHERS THEN
      X_MSG := '组织映射解析异常: ' || SQLERRM;
      RETURN NULL;
  END GET_ORG_ID;

  /*===============================================================
    Program Name:   GET_RECEIPT_METHOD_ID
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   解析收款方法 ID（精确匹配 + 命名变体兜底）
    Parameters  :
               in     P_OU_CODE -- 公司简码
               out    X_MSG     -- 错误信息
    Return      :   NUMBER，失败返回 NULL
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_RECEIPT_METHOD_ID(P_OU_CODE IN VARCHAR2, X_MSG OUT VARCHAR2) RETURN NUMBER IS
    L_METHOD_NAME VARCHAR2(100);
    L_METHOD_ID   NUMBER;
  BEGIN
    -- 1 规范名精确匹配（AR_RECEIPT_METHODS 为全局表，无 ORG_ID）
    L_METHOD_NAME := P_OU_CODE || '_虚拟_应收总账中转';
    SELECT MIN(RM.RECEIPT_METHOD_ID) INTO L_METHOD_ID
      FROM AR_RECEIPT_METHODS RM
     WHERE RM.NAME = L_METHOD_NAME
       AND TRUNC(SYSDATE) BETWEEN NVL(RM.START_DATE, SYSDATE) AND NVL(RM.END_DATE, SYSDATE + 1);

    -- 2 命名变体兜底
    IF L_METHOD_ID IS NULL THEN
      SELECT MIN(RM.RECEIPT_METHOD_ID) INTO L_METHOD_ID
        FROM AR_RECEIPT_METHODS RM
       WHERE RM.NAME LIKE P_OU_CODE || '_虚拟%应收总账中转%'
         AND TRUNC(SYSDATE) BETWEEN NVL(RM.START_DATE, SYSDATE) AND NVL(RM.END_DATE, SYSDATE + 1);
      IF L_METHOD_ID IS NOT NULL THEN
        LOG_MSG('收款方法按命名变体兜底命中，公司=' || P_OU_CODE, 'GET_RECEIPT_METHOD_ID');
      END IF;
    END IF;

    IF L_METHOD_ID IS NULL THEN
      X_MSG := '未找到有效收款方法: ' || L_METHOD_NAME || '（含变体兜底）';
    END IF;
    RETURN L_METHOD_ID;
  EXCEPTION
    WHEN OTHERS THEN
      X_MSG := '收款方法解析异常: ' || SQLERRM;
      RETURN NULL;
  END GET_RECEIPT_METHOD_ID;

  /*===============================================================
    Program Name:   GET_REMIT_BANK_ACCT_ID
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   解析收款方法下指定币种的银行账户使用 ID（确定性排序）
    Parameters  :
               in     P_METHOD_ID     -- 收款方法 ID
               in     P_ORG_ID        -- 组织 ID
               in     P_CURRENCY_CODE -- 币种
               out    X_MSG           -- 错误信息
    Return      :   NUMBER，失败返回 NULL
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_REMIT_BANK_ACCT_ID(P_METHOD_ID     IN NUMBER,
                                  P_ORG_ID        IN NUMBER,
                                  P_CURRENCY_CODE IN VARCHAR2,
                                  X_MSG           OUT VARCHAR2) RETURN NUMBER IS
    L_ACCT_USE_ID NUMBER;
  BEGIN
    -- 1 三级排序：账户名含"应收总账中转"优先 -> PRIMARY_FLAG='Y' 优先 -> ID 倒序
    --   注意 CE_BANK_ACCT_USES_ALL 只有 END_DATE，无 START_DATE
    --   外层只按列名取值，不加内联视图别名限定，避免 PL/SQL 编译期对别名列解析失败
    SELECT REMIT_BANK_ACCT_USE_ID
      INTO L_ACCT_USE_ID
      FROM (SELECT ARMA.REMIT_BANK_ACCT_USE_ID,
                   CASE WHEN CBA.BANK_ACCOUNT_NAME LIKE '%应收总账中转%' THEN 1 ELSE 2 END AS NAME_PRI,
                   NVL(ARMA.PRIMARY_FLAG, 'N') AS PRI_FLAG
              FROM AR_RECEIPT_METHOD_ACCOUNTS_ALL ARMA,
                   CE_BANK_ACCT_USES_ALL          CBAU,
                   CE_BANK_ACCOUNTS               CBA
             WHERE ARMA.RECEIPT_METHOD_ID      = P_METHOD_ID
               AND ARMA.ORG_ID                 = P_ORG_ID
               AND ARMA.REMIT_BANK_ACCT_USE_ID = CBAU.BANK_ACCT_USE_ID
               AND CBAU.BANK_ACCOUNT_ID        = CBA.BANK_ACCOUNT_ID
               AND CBA.CURRENCY_CODE           = P_CURRENCY_CODE
               -- 有效期判断统一按天（TRUNC）。NVL 的默认值必须也是 TRUNC 后的日期，
               -- 否则 TRUNC(SYSDATE) 与带时分秒的 SYSDATE 比较会恒为假，主数据明明有效却查不到账户。
               AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(ARMA.START_DATE), TRUNC(SYSDATE))
                                      AND NVL(TRUNC(ARMA.END_DATE), TRUNC(SYSDATE))
               AND NVL(TRUNC(CBAU.END_DATE), TRUNC(SYSDATE)) >= TRUNC(SYSDATE)
               AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(CBA.START_DATE), TRUNC(SYSDATE))
                                      AND NVL(TRUNC(CBA.END_DATE), TRUNC(SYSDATE))
             ORDER BY NAME_PRI, PRI_FLAG DESC, ARMA.REMIT_BANK_ACCT_USE_ID DESC)
     WHERE ROWNUM = 1;

    LOG_MSG('银行账户定位: METHOD_ID=' || P_METHOD_ID || '，ORG_ID=' || P_ORG_ID ||
            '，币种=' || P_CURRENCY_CODE || '，BANK_ACCT_USE_ID=' || L_ACCT_USE_ID,
            'GET_REMIT_BANK_ACCT_ID');
    RETURN L_ACCT_USE_ID;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      X_MSG := '收款方法 ID=' || P_METHOD_ID || ' 在组织 ORG_ID=' || P_ORG_ID ||
               ' 下未维护币种 ' || P_CURRENCY_CODE || ' 的有效银行账户';
      RETURN NULL;
    WHEN OTHERS THEN
      X_MSG := '银行账户解析异常: ' || SQLERRM;
      RETURN NULL;
  END GET_REMIT_BANK_ACCT_ID;

  /*===============================================================
    Program Name:   GET_CUST_ACCOUNT_ID
    Author      :   echizen_hua
    Created     :   2026-11-03
    Purpose     :   按客户编码取唯一有效的客户账户 ID
    Parameters  :
               in     P_CUSTOMER_NUMBER -- 客户编码 (HZ_CUST_ACCOUNTS.ACCOUNT_NUMBER)
               out    X_MSG             -- 错误信息
    Return      :   NUMBER，失败返回 NULL
    Description :   收款单幂等四要素比对的客户维度使用 PAY_FROM_CUSTOMER(=CUST_ACCOUNT_ID)，
                  与 CREATE_CASH 内部按客户编码解析出的账户保持一致。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.1      2026-11-03   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_CUST_ACCOUNT_ID(P_CUSTOMER_NUMBER IN VARCHAR2,
                               X_MSG             OUT VARCHAR2) RETURN NUMBER IS
    L_CA_ID     NUMBER;
    L_CA_CNT    NUMBER := 0;
    L_CA_STATUS VARCHAR2(30);
  BEGIN
    -- 1 客户存在性、唯一性与有效性校验
    SELECT COUNT(*), MAX(CA.STATUS) INTO L_CA_CNT, L_CA_STATUS
      FROM HZ_CUST_ACCOUNTS CA
     WHERE CA.ACCOUNT_NUMBER = P_CUSTOMER_NUMBER;

    IF L_CA_CNT = 0 THEN
      X_MSG := '客户编码 ' || P_CUSTOMER_NUMBER || ' 在 HZ_CUST_ACCOUNTS 中不存在';
      RETURN NULL;
    ELSIF L_CA_CNT > 1 THEN
      X_MSG := '客户编码 ' || P_CUSTOMER_NUMBER || ' 存在多个客户账户，无法确定唯一客户';
      RETURN NULL;
    ELSIF NVL(L_CA_STATUS, 'X') <> 'A' THEN
      X_MSG := '客户编码 ' || P_CUSTOMER_NUMBER || ' 状态非有效 (STATUS=' || L_CA_STATUS || ')';
      RETURN NULL;
    END IF;

    -- 2 取唯一客户账户 ID
    SELECT CA.CUST_ACCOUNT_ID
      INTO L_CA_ID
      FROM HZ_CUST_ACCOUNTS CA
     WHERE CA.ACCOUNT_NUMBER = P_CUSTOMER_NUMBER;

    RETURN L_CA_ID;
  EXCEPTION
    WHEN OTHERS THEN
      X_MSG := '获取客户账户 ID 异常: ' || SQLERRM;
      RETURN NULL;
  END GET_CUST_ACCOUNT_ID;

  /*===============================================================
    Program Name:   GET_BILL_TO_SITE
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   校验客户并获取 BILL_TO 收单地点
    Parameters  :
               in     P_CUSTOMER_NUMBER -- 客户编码
               in     P_ORG_ID          -- 组织 ID
               out    X_MSG             -- 错误信息
    Return      :   NUMBER，失败返回 NULL
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_BILL_TO_SITE(P_CUSTOMER_NUMBER IN VARCHAR2,
                            P_ORG_ID          IN NUMBER,
                            X_MSG             OUT VARCHAR2) RETURN NUMBER IS
    L_SITE_USE_ID NUMBER;
    L_CA_CNT      NUMBER := 0;
    L_CA_STATUS   VARCHAR2(30);
  BEGIN
    -- 1 客户存在性与有效性
    SELECT COUNT(*), MAX(CA.STATUS) INTO L_CA_CNT, L_CA_STATUS
      FROM HZ_CUST_ACCOUNTS CA
     WHERE CA.ACCOUNT_NUMBER = P_CUSTOMER_NUMBER;

    IF L_CA_CNT = 0 THEN
      X_MSG := '客户编码 ' || P_CUSTOMER_NUMBER || ' 在 HZ_CUST_ACCOUNTS 中不存在';
      RETURN NULL;
    ELSIF L_CA_CNT > 1 THEN
      X_MSG := '客户编码 ' || P_CUSTOMER_NUMBER || ' 存在多个客户账户，无法确定唯一客户';
      RETURN NULL;
    ELSIF NVL(L_CA_STATUS, 'X') <> 'A' THEN
      X_MSG := '客户编码 ' || P_CUSTOMER_NUMBER || ' 状态非有效 (STATUS=' || L_CA_STATUS || ')';
      RETURN NULL;
    END IF;

    -- 2 地点三级优选
    SELECT SITE_USES.SITE_USE_ID
      INTO L_SITE_USE_ID
      FROM (SELECT SU.SITE_USE_ID
              FROM HZ_CUST_ACCOUNTS       CA,
                   HZ_CUST_ACCT_SITES_ALL CAS,
                   HZ_CUST_SITE_USES_ALL  SU
             WHERE CA.ACCOUNT_NUMBER   = P_CUSTOMER_NUMBER
               AND CAS.CUST_ACCOUNT_ID = CA.CUST_ACCOUNT_ID
               AND SU.CUST_ACCT_SITE_ID = CAS.CUST_ACCT_SITE_ID
               AND SU.SITE_USE_CODE    = 'BILL_TO'
               AND SU.ORG_ID           = P_ORG_ID
             ORDER BY CASE WHEN SU.STATUS = 'A' AND CAS.STATUS = 'A' THEN 1 ELSE 2 END,
                      CASE WHEN SU.PRIMARY_FLAG = 'Y' THEN 1 ELSE 2 END,
                      SU.SITE_USE_ID DESC) SITE_USES
     WHERE ROWNUM = 1;

    RETURN L_SITE_USE_ID;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      X_MSG := '客户 ' || P_CUSTOMER_NUMBER || ' 在组织 ORG_ID=' || P_ORG_ID ||
               ' 未维护有效的 BILL_TO 收单地点';
      RETURN NULL;
    WHEN OTHERS THEN
      X_MSG := '获取 BILL_TO 收单地点异常: ' || SQLERRM;
      RETURN NULL;
  END GET_BILL_TO_SITE;

  /*===============================================================
    Program Name:   CHECK_PERIOD
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   校验 GL 与 AR 会计期间均已打开
    Parameters  :
               in     P_ORG_ID  -- 组织 ID
               in     P_GL_DATE -- 会计日期
               out    X_STATUS  -- 'O' 通过；'E' 不通过
               out    X_MSG     -- 不通过原因
    Return      :   无
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE CHECK_PERIOD(P_ORG_ID  IN  NUMBER,
                         P_GL_DATE IN  DATE,
                         X_STATUS  OUT VARCHAR2,
                         X_MSG     OUT VARCHAR2) IS
    L_GL_PERIOD VARCHAR2(30);
    L_GL_STATUS VARCHAR2(3);
    L_AR_PERIOD VARCHAR2(30);
    L_AR_STATUS VARCHAR2(3);
  BEGIN
    X_STATUS := C_STATUS_ERR;

    -- 1 GL 期间
    BEGIN
      SELECT GPS.PERIOD_NAME, GPS.CLOSING_STATUS INTO L_GL_PERIOD, L_GL_STATUS
        FROM GL_PERIOD_STATUSES GPS, FND_APPLICATION FA, HR_OPERATING_UNITS HOU
       WHERE HOU.ORGANIZATION_ID       = P_ORG_ID
         AND GPS.SET_OF_BOOKS_ID       = HOU.SET_OF_BOOKS_ID
         AND GPS.APPLICATION_ID        = FA.APPLICATION_ID
         AND FA.APPLICATION_SHORT_NAME = 'SQLGL'
         AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
         AND P_GL_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
    EXCEPTION
      WHEN OTHERS THEN
        L_GL_PERIOD := NULL;
    END;

    -- 2 AR 期间
    BEGIN
      SELECT GPS.PERIOD_NAME, GPS.CLOSING_STATUS INTO L_AR_PERIOD, L_AR_STATUS
        FROM GL_PERIOD_STATUSES GPS, FND_APPLICATION FA, HR_OPERATING_UNITS HOU
       WHERE HOU.ORGANIZATION_ID       = P_ORG_ID
         AND GPS.SET_OF_BOOKS_ID       = HOU.SET_OF_BOOKS_ID
         AND GPS.APPLICATION_ID        = FA.APPLICATION_ID
         AND FA.APPLICATION_SHORT_NAME = 'AR'
         AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
         AND P_GL_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
    EXCEPTION
      WHEN OTHERS THEN
        L_AR_PERIOD := NULL;
    END;

    -- 3 判定
    IF L_GL_PERIOD IS NULL THEN
      X_MSG := 'GL 日期 ' || TO_CHAR(P_GL_DATE, 'YYYY-MM-DD') || ' 未落入任何已定义的 GL 期间';
      RETURN;
    ELSIF NVL(L_GL_STATUS, 'C') <> 'O' THEN
      X_MSG := 'GL 期间 ' || L_GL_PERIOD || ' 状态为 ' ||
               CASE L_GL_STATUS WHEN 'O' THEN '打开' WHEN 'C' THEN '已关闭'
                                WHEN 'F' THEN '未来可录入' WHEN 'N' THEN '未打开'
                                ELSE L_GL_STATUS END ||
               '，入账要求为打开(O)';
      RETURN;
    END IF;

    IF L_AR_PERIOD IS NULL THEN
      X_MSG := 'GL 日期 ' || TO_CHAR(P_GL_DATE, 'YYYY-MM-DD') || ' 未落入任何已定义的 AR 期间';
      RETURN;
    ELSIF NVL(L_AR_STATUS, 'C') <> 'O' THEN
      X_MSG := 'AR 期间 ' || L_AR_PERIOD || ' 状态为 ' ||
               CASE L_AR_STATUS WHEN 'O' THEN '打开' WHEN 'C' THEN '已关闭'
                                WHEN 'F' THEN '未来可录入' WHEN 'N' THEN '未打开'
                                ELSE L_AR_STATUS END ||
               '，入账要求为打开(O)，请先打开 AR 期间再重跑';
      RETURN;
    END IF;

    -- 4 通过
    X_STATUS := 'O';
    X_MSG    := NULL;
  EXCEPTION
    WHEN OTHERS THEN
      X_STATUS := C_STATUS_ERR;
      X_MSG    := '期间校验异常: ' || SQLERRM;
  END CHECK_PERIOD;

  /*===============================================================
    Program Name:   DUMP_MSG_STACK
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   汇总标准 API 消息栈
    Parameters  :
               in     P_PREFIX -- 前缀
               out    X_MSG    -- 汇总消息（截断 240 字节）
    Return      :   无
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE DUMP_MSG_STACK(P_PREFIX IN VARCHAR2, X_MSG OUT VARCHAR2) IS
    L_CNT NUMBER := NVL(FND_MSG_PUB.COUNT_MSG, 0);
    L_IDX NUMBER;
  BEGIN
    -- 1 拼接消息栈
    X_MSG := P_PREFIX;
    IF L_CNT > 0 THEN
      FOR L_IDX IN 1 .. L_CNT LOOP
        X_MSG := X_MSG || ' | ' || SUBSTRB(FND_MSG_PUB.GET(L_IDX, FND_API.G_FALSE), 1, 150);
      END LOOP;
    END IF;
    -- 2 截断
    X_MSG := SUBSTRB(X_MSG, 1, 240);
  EXCEPTION
    WHEN OTHERS THEN
      X_MSG := SUBSTRB(P_PREFIX, 1, 240);
  END DUMP_MSG_STACK;

  /*===============================================================
    Program Name:   ENSURE_CTRL
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   确保控制行存在（不存在则插入 N）
    Parameters  :
               in     P_OU_CODE          -- 公司简码
               in     P_SOURCE_REFERENCE -- 费控单号
               in     P_SOURCE_CODE      -- 源系统代码
    Return      :   无
    Description :   幂等插入，重复键忽略；调用方负责提交。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE ENSURE_CTRL(P_OU_CODE          IN NUMBER,
                        P_SOURCE_REFERENCE IN VARCHAR2,
                        P_SOURCE_CODE      IN VARCHAR2) IS
  BEGIN
    -- 1 插入待处理控制行
    INSERT INTO CUX.CUX_BAD_DEBT_REC_CTRL
      (OU_CODE, SOURCE_REFERENCE, SOURCE_CODE, PROCESS_STATUS,
       CREATION_DATE, CREATED_BY, LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN)
    VALUES
      (P_OU_CODE, P_SOURCE_REFERENCE, NVL(P_SOURCE_CODE, 'HEC'), C_STATUS_NEW,
       SYSDATE, G_USER_ID, SYSDATE, G_USER_ID, -1);
  EXCEPTION
    WHEN DUP_VAL_ON_INDEX THEN
      -- 2 已存在则忽略
      NULL;
  END ENSURE_CTRL;

  /*===============================================================
    Program Name:   LOCK_CTRL
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   锁定控制行并返回当前状态
    Parameters  :
               in     P_OU_CODE          -- 公司简码
               in     P_SOURCE_REFERENCE -- 费控单号
    Return      :   VARCHAR2  'N'/'S'/'E'=已锁定；'B'=锁忙；'X'=控制行不存在
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION LOCK_CTRL(P_OU_CODE IN NUMBER, P_SOURCE_REFERENCE IN VARCHAR2) RETURN VARCHAR2 IS
    L_STATUS VARCHAR2(30);
  BEGIN
    -- 1 FOR UPDATE NOWAIT 获取单据级锁
    SELECT PROCESS_STATUS INTO L_STATUS
      FROM CUX.CUX_BAD_DEBT_REC_CTRL
     WHERE OU_CODE = P_OU_CODE
       AND SOURCE_REFERENCE = P_SOURCE_REFERENCE
       FOR UPDATE NOWAIT;
    RETURN L_STATUS;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'X';
    WHEN OTHERS THEN
      -- 2 ORA-00054 资源忙：由调用方跳过
      IF SQLCODE = -54 THEN
        RETURN 'B';
      ELSE
        RAISE;
      END IF;
  END LOCK_CTRL;

  /*===============================================================
    Program Name:   SET_CTRL
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   回写控制行状态与结果
    Parameters  :
               in     P_OU_CODE          -- 公司简码
               in     P_SOURCE_REFERENCE -- 费控单号
               in     P_STATUS           -- S/E
               in     P_CR_ID            -- 收款单 ID
               in     P_RECEIPT_NUMBER   -- 收款单号
               in     P_ORG_ID           -- 组织 ID
               in     P_MSG              -- 结果消息
    Return      :   无
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE SET_CTRL(P_OU_CODE          IN NUMBER,
                     P_SOURCE_REFERENCE IN VARCHAR2,
                     P_STATUS           IN VARCHAR2,
                     P_CR_ID            IN NUMBER,
                     P_RECEIPT_NUMBER   IN VARCHAR2,
                     P_ORG_ID           IN NUMBER,
                     P_MSG              IN VARCHAR2) IS
  BEGIN
    -- 1 更新控制行
    UPDATE CUX.CUX_BAD_DEBT_REC_CTRL T
       SET T.PROCESS_STATUS   = P_STATUS,
           T.CASH_RECEIPT_ID  = P_CR_ID,
           T.RECEIPT_NUMBER   = P_RECEIPT_NUMBER,
           T.ORG_ID           = NVL(P_ORG_ID, T.ORG_ID),
           T.PROCESS_MESSAGE  = SUBSTRB(P_MSG, 1, 4000),
           T.REQUEST_ID       = G_REQUEST_ID,
           T.LAST_UPDATE_DATE = SYSDATE,
           T.LAST_UPDATED_BY  = G_USER_ID
     WHERE T.OU_CODE          = P_OU_CODE
       AND T.SOURCE_REFERENCE = P_SOURCE_REFERENCE;
  END SET_CTRL;

  /*===============================================================
    Program Name:   WRITE_BACK_RECEIPT
    Author      :   echizen_hua
    Created     :   2026-11-03
    Purpose     :   把 AR 收款单结果回写到源接口表
    Parameters  :
               in     P_OU_CODE          -- 公司简码
               in     P_SOURCE_REFERENCE -- 费控单据号
               in     P_CR_ID            -- AR 收款单 ID
               in     P_RECEIPT_NUMBER   -- AR 收款单号
    Return      :   无
    Description :   V2.2 需求变更：接口表不再完全只读，仅回写 CASH_RECEIPT_ID / RECEIPT_NUMBER
                  两个专用列，其余字段（含 ATTRIBUTE1~15）保持只读。
                  同一单据的所有源行写相同值，便于 HEC 与财务在接口表直接看到处理结果。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.2      2026-11-03   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE WRITE_BACK_RECEIPT(P_OU_CODE          IN NUMBER,
                               P_SOURCE_REFERENCE IN VARCHAR2,
                               P_CR_ID            IN NUMBER,
                               P_RECEIPT_NUMBER   IN VARCHAR2) IS
    L_UPD NUMBER := 0;
  BEGIN
    -- 1 仅回写收款单结果两列；不加 PROCESS_STATUS 条件，允许已处理完成的单据补齐结果
    UPDATE CUX.CUX_HEC_GL_INTERFACE T
       SET T.CASH_RECEIPT_ID = P_CR_ID,
           T.RECEIPT_NUMBER  = P_RECEIPT_NUMBER,
           T.LAST_UPDATE_DATE = SYSDATE,
           T.LAST_UPDATED_BY  = G_USER_ID
     WHERE T.OU_CODE          = P_OU_CODE
       AND T.SOURCE_REFERENCE = P_SOURCE_REFERENCE
       AND TRIM(T.ATTRIBUTE1) = C_DOC_TYPE;

    L_UPD := SQL%ROWCOUNT;
    LOG_MSG('接口表回写完成: 单号=' || P_SOURCE_REFERENCE || '，CASH_RECEIPT_ID=' || P_CR_ID ||
            '，影响行数=' || L_UPD, 'WRITE_BACK_RECEIPT');
  EXCEPTION
    WHEN OTHERS THEN
      -- 回写失败不能让已创建的收款单丢失：记录日志后继续，控制表仍保留收款单关联
      LOG_MSG('【告警】接口表回写失败: 单号=' || P_SOURCE_REFERENCE || '，' || SQLERRM,
              'WRITE_BACK_RECEIPT');
  END WRITE_BACK_RECEIPT;

  /*===============================================================
    Program Name:   BACKFILL_RECEIPT
    Author      :   echizen_hua
    Created     :   2026-11-03
    Purpose     :   控制行已成功但接口表未回写时补齐
    Parameters  :
               in     P_OU_CODE          -- 公司简码
               in     P_SOURCE_REFERENCE -- 费控单据号
    Return      :   无
    Description :   V2.2 控制行 S 短路分支使用：从控制表取 CASH_RECEIPT_ID，
                  若接口表对应单据的 CASH_RECEIPT_ID 为空则补齐。幂等，可重复执行。
                  控制行无收款单 ID 时直接返回，不做任何写操作。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.2      2026-11-03   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE BACKFILL_RECEIPT(P_OU_CODE          IN NUMBER,
                             P_SOURCE_REFERENCE IN VARCHAR2) IS
    L_CR_ID          NUMBER;
    L_RECEIPT_NUMBER VARCHAR2(30);
    L_NEED_CNT       NUMBER := 0;
  BEGIN
    -- 1 取控制表登记的收款单结果
    SELECT C.CASH_RECEIPT_ID, C.RECEIPT_NUMBER
      INTO L_CR_ID, L_RECEIPT_NUMBER
      FROM CUX.CUX_BAD_DEBT_REC_CTRL C
     WHERE C.OU_CODE          = P_OU_CODE
       AND C.SOURCE_REFERENCE = P_SOURCE_REFERENCE;

    IF L_CR_ID IS NULL THEN
      RETURN;
    END IF;

    -- 2 判断接口表是否仍缺失，缺失才回写，避免每次重跑都 UPDATE
    SELECT COUNT(*)
      INTO L_NEED_CNT
      FROM CUX.CUX_HEC_GL_INTERFACE T
     WHERE T.OU_CODE          = P_OU_CODE
       AND T.SOURCE_REFERENCE = P_SOURCE_REFERENCE
       AND TRIM(T.ATTRIBUTE1) = C_DOC_TYPE
       AND (T.CASH_RECEIPT_ID IS NULL OR T.CASH_RECEIPT_ID <> L_CR_ID);

    IF L_NEED_CNT > 0 THEN
      WRITE_BACK_RECEIPT(P_OU_CODE          => P_OU_CODE,
                         P_SOURCE_REFERENCE => P_SOURCE_REFERENCE,
                         P_CR_ID            => L_CR_ID,
                         P_RECEIPT_NUMBER   => NVL(L_RECEIPT_NUMBER, P_SOURCE_REFERENCE));
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
    WHEN OTHERS THEN
      LOG_MSG('【告警】接口表补写失败: 单号=' || P_SOURCE_REFERENCE || '，' || SQLERRM,
              'BACKFILL_RECEIPT');
  END BACKFILL_RECEIPT;

  /*===============================================================
    Program Name:   SNAP_LINES
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   写入单据源行快照
    Parameters  :
               in     P_OU_CODE          -- 公司简码
               in     P_SOURCE_REFERENCE -- 费控单号
    Return      :   无
    Description :   先清后插，保证重跑快照与当前源行一致。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE SNAP_LINES(P_OU_CODE IN NUMBER, P_SOURCE_REFERENCE IN VARCHAR2) IS
  BEGIN
    -- 1 清理旧快照
    DELETE FROM CUX.CUX_BAD_DEBT_REC_LINE
     WHERE OU_CODE = P_OU_CODE
       AND SOURCE_REFERENCE = P_SOURCE_REFERENCE;

    -- 2 插入当前源行快照
    INSERT INTO CUX.CUX_BAD_DEBT_REC_LINE
      (INTERFACE_ID, OU_CODE, SOURCE_REFERENCE, SOURCE_CODE, ATTRIBUTE1, ATTRIBUTE2,
       CURRENCY_CODE, ACCOUNTING_DATE, PERIOD_NAME, CONCATENATED_SEGMENTS,
       ENTERED_DR, ENTERED_CR, CURRENCY_CONVERSION_RATE, USER_CURRENCY_CONVERSION,
       DESCRIPTION, GL_PROCESS_STATUS, SNAPSHOT_DATE,
       CREATION_DATE, CREATED_BY, LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN)
    SELECT T.INTERFACE_ID, T.OU_CODE, T.SOURCE_REFERENCE, T.SOURCE_CODE, T.ATTRIBUTE1, T.ATTRIBUTE2,
           T.CURRENCY_CODE, T.ACCOUNTING_DATE, T.PERIOD_NAME, T.CONCATENATED_SEGMENTS,
           T.ENTERED_DR, T.ENTERED_CR, T.CURRENCY_CONVERSION_RATE, T.USER_CURRENCY_CONVERSION,
           T.DESCRIPTION, T.PROCESS_STATUS, SYSDATE,
           SYSDATE, G_USER_ID, SYSDATE, G_USER_ID, -1
      FROM APPS.CUX_HEC_GL_INTERFACE T
     WHERE T.OU_CODE = P_OU_CODE
       AND T.SOURCE_REFERENCE = P_SOURCE_REFERENCE
       AND TRIM(T.ATTRIBUTE1) = C_DOC_TYPE;
  END SNAP_LINES;

  /*===============================================================
    Program Name:   PROCESS_DOC
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   单张单据生成 AR 收款单
    Parameters  :
               in     P_DOC    -- 聚合后的单据记录
               out    X_STATUS -- 'S' 成功；'E' 失败
               out    X_MSG    -- 结果消息
               out    X_CR_ID  -- 收款单 ID
               out    X_ORG_ID -- 组织 ID
    Return      :   无
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE PROCESS_DOC(P_DOC    IN  CUR_DOC%ROWTYPE,
                        X_STATUS OUT VARCHAR2,
                        X_MSG    OUT VARCHAR2,
                        X_CR_ID  OUT NUMBER,
                        X_ORG_ID OUT NUMBER) IS
    L_RECEIPT_METHOD_ID  NUMBER;
    L_REMIT_BANK_ACCT_ID NUMBER;
    L_SITE_USE_ID        NUMBER;
    L_CUST_ACCOUNT_ID    NUMBER;   -- V2.1：客户账户 ID，用于幂等四要素中的客户维度
    L_PERIOD_STATUS      VARCHAR2(3);
    L_AMOUNT             NUMBER;
    L_CR_CNT_ALL         NUMBER := 0;
    L_CR_CNT_ACTIVE      NUMBER := 0;
    L_ACTIVE_CR_ID       NUMBER;
    L_ACTIVE_AMOUNT      NUMBER;   -- V2.1：同号单金额
    L_ACTIVE_CURR        VARCHAR2(15); -- V2.1：同号单币种
    L_ACTIVE_METHOD_ID   NUMBER;   -- V2.1：同号单收款方法
    L_ACTIVE_CUST_ID     NUMBER;   -- V2.1：同号单客户
    L_BUSINESS_DIVISION  VARCHAR2(30); -- V2.1：事业部（AR 收款单弹性域 Division）
    L_API_STATUS         VARCHAR2(10);
    L_API_MSG_COUNT      NUMBER;
    L_API_MSG_DATA       VARCHAR2(4000);
    L_COMMENTS           VARCHAR2(240);
    L_ATTRIBUTE_REC      AR_RECEIPT_API_PUB.ATTRIBUTE_REC_TYPE;
  BEGIN
    X_STATUS := C_STATUS_ERR;
    X_MSG    := NULL;
    X_CR_ID  := NULL;
    X_ORG_ID := NULL;

    -- 1 单据级一致性校验
    IF P_DOC.SOURCE_REFERENCE IS NULL THEN
      X_MSG := '费控单号为空';
      RETURN;
    END IF;
    IF LENGTHB(P_DOC.SOURCE_REFERENCE) > 30 THEN
      X_MSG := '费控单号超过 AR 收款单号 30 字节上限: ' || P_DOC.SOURCE_REFERENCE;
      RETURN;
    END IF;
    IF P_DOC.CUSTOMER_NUMBER IS NULL THEN
      X_MSG := '总账接口表 ATTRIBUTE2 客户编码为空';
      RETURN;
    END IF;
    IF P_DOC.CUST_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个客户编码，无法确定收款客户';
      RETURN;
    END IF;
    IF P_DOC.SRC_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个 SOURCE_CODE，数据冲突';
      RETURN;
    END IF;
    IF P_DOC.CURR_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个币种，无法生成单张收款单';
      RETURN;
    END IF;
    IF P_DOC.DATE_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个会计日期，请拆分后重跑';
      RETURN;
    END IF;
    IF P_DOC.PERIOD_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个会计期间，请拆分后重跑';
      RETURN;
    END IF;

    -- 1.5 V2.2：GL 处理状态门禁——整单必须全部 COMPLETE 才允许生成收款单
    --     放在记录级校验之后，保证同一单据状态不一致时给出可读原因而不是静默跳过
    IF NVL(P_DOC.GL_STATUS_CNT, 0) > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 各行的 GL 处理状态不一致，无法确定是否已处理完成';
      RETURN;
    END IF;
    IF NVL(P_DOC.GL_PROCESS_STATUS, '#') <> C_GL_STATUS_COMPLETE THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 的 GL 处理状态为 ' ||
               NVL(P_DOC.GL_PROCESS_STATUS, '(空)') || '，未处理完成(COMPLETE)，本次不生成收款单';
      RETURN;
    END IF;

    -- 2 金额与借贷平衡
    --   2.1 V2.1：收款金额改取「贷方科目段=291103（中转科目-应收总账中转）」的合计。
    --       原口径取正借方合计，遇到 PROD YT260800021 这类反向单据（借 291103 / 贷 124101）
    --       会生成方向错误的收款单；改为按贷方科目取数后，反向单据的 SUM_CR_291103 为 0 自然被拦截。
    L_AMOUNT := NVL(P_DOC.SUM_CR_291103, 0);
    --   2.2 贷方存在非 291103 科目：说明单据贷方方向不唯一，不能按单张收款单承载
    IF NVL(P_DOC.CR_OTHER_CNT, 0) > 0 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 贷方存在非应收总账中转(291103)科目，' ||
               '无法确定收款金额，请核对分录方向';
      RETURN;
    END IF;
    --   2.3 借方必须包含坏账准备(124101)，方向不符直接阻断并记录实际科目组合
    IF NVL(P_DOC.SUM_DR_124101, 0) <= 0 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 借方未找到坏账准备(124101)科目' ||
               '(借方合计=' || P_DOC.SUM_DR || '，其中 124101 合计=' || NVL(P_DOC.SUM_DR_124101, 0) ||
               ')，分录方向可能与坏账核销相反，拒绝生成收款单';
      RETURN;
    END IF;
    --   2.4 贷方 291103 合计必须大于 0；≤0 视为红字冲回
    IF L_AMOUNT <= 0 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 贷方应收总账中转(291103)合计=' || L_AMOUNT ||
               '，红字冲回或方向相反，不允许生成收款单，请改走 AR 贷项凭单(Credit Memo)或反冲原收款单';
      RETURN;
    END IF;
    --   2.5 借贷平衡门禁：借方合计与贷方合计必须一致，可拦截 HEC 丢行导致的残缺单据
    IF ABS(NVL(P_DOC.SUM_DR, 0) - NVL(P_DOC.SUM_CR, 0)) > C_AMT_TOLERANCE THEN
      X_MSG := '单据借贷不平(借方总额=' || P_DOC.SUM_DR || ', 贷方总额=' || P_DOC.SUM_CR ||
               ')，拒绝生成收款单';
      RETURN;
    END IF;

    -- 3 组织
    X_ORG_ID := GET_ORG_ID(TO_CHAR(P_DOC.OU_CODE), X_MSG);
    IF X_ORG_ID IS NULL THEN
      RETURN;
    END IF;

    -- 4 GL / AR 期间
    CHECK_PERIOD(P_ORG_ID  => X_ORG_ID,
                 P_GL_DATE => P_DOC.ACCOUNTING_DATE,
                 X_STATUS  => L_PERIOD_STATUS,
                 X_MSG     => X_MSG);
    IF L_PERIOD_STATUS <> 'O' THEN
      RETURN;
    END IF;

    -- 5 客户、收单地点、收款方法与银行账户
    --   先解析主数据再做强幂等比对，因为四要素比对需要客户账户 ID 与收款方法 ID
    L_CUST_ACCOUNT_ID := GET_CUST_ACCOUNT_ID(P_CUSTOMER_NUMBER => P_DOC.CUSTOMER_NUMBER,
                                             X_MSG             => X_MSG);
    IF L_CUST_ACCOUNT_ID IS NULL THEN
      RETURN;
    END IF;

    L_SITE_USE_ID := GET_BILL_TO_SITE(P_CUSTOMER_NUMBER => P_DOC.CUSTOMER_NUMBER,
                                      P_ORG_ID          => X_ORG_ID,
                                      X_MSG             => X_MSG);
    IF L_SITE_USE_ID IS NULL THEN
      RETURN;
    END IF;

    L_RECEIPT_METHOD_ID := GET_RECEIPT_METHOD_ID(TO_CHAR(P_DOC.OU_CODE), X_MSG);
    IF L_RECEIPT_METHOD_ID IS NULL THEN
      RETURN;
    END IF;

    L_REMIT_BANK_ACCT_ID := GET_REMIT_BANK_ACCT_ID(P_METHOD_ID     => L_RECEIPT_METHOD_ID,
                                                   P_ORG_ID        => X_ORG_ID,
                                                   P_CURRENCY_CODE => P_DOC.CURRENCY_CODE,
                                                   X_MSG           => X_MSG);
    IF L_REMIT_BANK_ACCT_ID IS NULL THEN
      RETURN;
    END IF;

    -- 6 幂等与反冲（V2.1：强幂等四要素）
    --   同号收款单必须与当前单据在「客户/金额/币种/收款方法」四要素上完全一致才认定为本单已生成，
    --   否则一律置 E 阻断，避免把无关手工单误判为本单成功。
    BEGIN
      SELECT COUNT(*),
             COUNT(CASE WHEN CR.REVERSAL_DATE IS NULL AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID') THEN 1 END),
             MAX(CASE WHEN CR.REVERSAL_DATE IS NULL AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                      THEN CR.CASH_RECEIPT_ID END),
             MAX(CASE WHEN CR.REVERSAL_DATE IS NULL AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                      THEN CR.AMOUNT END),
             MAX(CASE WHEN CR.REVERSAL_DATE IS NULL AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                      THEN CR.CURRENCY_CODE END),
             MAX(CASE WHEN CR.REVERSAL_DATE IS NULL AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                      THEN CR.RECEIPT_METHOD_ID END),
             MAX(CASE WHEN CR.REVERSAL_DATE IS NULL AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                      THEN CR.PAY_FROM_CUSTOMER END)
        INTO L_CR_CNT_ALL, L_CR_CNT_ACTIVE, L_ACTIVE_CR_ID,
             L_ACTIVE_AMOUNT, L_ACTIVE_CURR, L_ACTIVE_METHOD_ID, L_ACTIVE_CUST_ID
        FROM AR_CASH_RECEIPTS_ALL CR
       WHERE CR.RECEIPT_NUMBER = P_DOC.SOURCE_REFERENCE
         AND CR.ORG_ID         = X_ORG_ID;
    EXCEPTION
      WHEN OTHERS THEN
        X_MSG := '收款单幂等检查异常: ' || SQLERRM;
        RETURN;
    END;

    --   6.1 存在多张未反冲同号单：严重冲突，禁止任取一张置成功
    IF L_CR_CNT_ACTIVE > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在 ' || L_CR_CNT_ACTIVE ||
               ' 张未反冲同号收款单，无法确定关联对象，请先人工核对 AR 数据';
      RETURN;
    END IF;

    --   6.2 存在唯一未反冲同号单：必须通过四要素核验才认定为本单已生成
    IF L_CR_CNT_ACTIVE = 1 THEN
      IF L_ACTIVE_AMOUNT IS NULL OR L_ACTIVE_CURR IS NULL OR
         L_ACTIVE_METHOD_ID IS NULL OR L_ACTIVE_CUST_ID IS NULL OR
         ABS(L_ACTIVE_AMOUNT - L_AMOUNT) > C_AMT_TOLERANCE OR
         L_ACTIVE_CURR <> P_DOC.CURRENCY_CODE OR
         L_ACTIVE_METHOD_ID <> L_RECEIPT_METHOD_ID OR
         L_ACTIVE_CUST_ID <> L_CUST_ACCOUNT_ID THEN
        X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在同号收款单 CASH_RECEIPT_ID=' ||
                 L_ACTIVE_CR_ID || '，但四要素与当前单据不一致' ||
                 '(收款单: 客户=' || L_ACTIVE_CUST_ID || ',金额=' || L_ACTIVE_AMOUNT ||
                 ',币种=' || L_ACTIVE_CURR || ',方法=' || L_ACTIVE_METHOD_ID ||
                 '；当前单据: 客户=' || L_CUST_ACCOUNT_ID || ',金额=' || L_AMOUNT ||
                 ',币种=' || P_DOC.CURRENCY_CODE || ',方法=' || L_RECEIPT_METHOD_ID ||
                 ')，请人工核对，禁止自动关联';
        RETURN;
      END IF;

      X_STATUS := C_STATUS_SUCC;
      X_CR_ID  := L_ACTIVE_CR_ID;
      X_MSG    := '收款单已存在且四要素一致，已补齐关联 (CASH_RECEIPT_ID=' || L_ACTIVE_CR_ID || ')';
      LOG_MSG('单据 ' || P_DOC.SOURCE_REFERENCE || ' ' || X_MSG, 'PROCESS_DOC');
      RETURN;
    END IF;

    --   6.3 仅存在已反冲同号单：告警后重新生成
    IF L_CR_CNT_ALL > 0 THEN
      LOG_MSG('【告警】单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在 ' || L_CR_CNT_ALL ||
              ' 张已反冲/作废的同号收款单，本次将重新生成', 'PROCESS_DOC');
    END IF;

    -- 7 收款单描述性弹性域必填段
    --   AR_CASH_RECEIPTS 的 Global Data Elements 下 ATTRIBUTE1(Cash)/ATTRIBUTE2(Division) REQUIRED_FLAG='Y'，
    --   不赋值会被 AR_RECEIPT_API_PUB 的 Validate_Desc_Flexfield 直接拒绝（AR_RAPI_DESC_FLEX_INVALID）。
    --   口径：ATTRIBUTE1 固定 '0'（现金流量，与已验证范本 CUX_REIMB_PAY_TO_REC_PKG 一致）；
    --         ATTRIBUTE2 按 291103 贷方行的成本中心段（第 2 段）反查 CUX_BUSINESS_CASH_RELATION。
    --   291103 贷方行成本中心段必须唯一，否则无法确定单一事业部
    IF NVL(P_DOC.BIZ_CNT, 0) > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 贷方 291103 存在多个成本中心段(' ||
               P_DOC.BIZ_CNT || ' 个)，无法确定唯一事业部，请拆分后重跑';
      RETURN;
    END IF;

    L_ATTRIBUTE_REC.ATTRIBUTE1 := '0'; -- 现金流量
    BEGIN
      SELECT CBC.BUSINESS_CASH
        INTO L_BUSINESS_DIVISION
        FROM CUX_BUSINESS_CASH_RELATION CBC
       WHERE CBC.BUSINESS_SUBJECT = P_DOC.BIZ_SUBJECT;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        L_BUSINESS_DIVISION := NULL;
      WHEN OTHERS THEN
        L_BUSINESS_DIVISION := NULL;
    END;

    IF L_BUSINESS_DIVISION IS NULL THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 的成本中心段 ' || NVL(P_DOC.BIZ_SUBJECT, '(空)') ||
               ' 在 CUX_BUSINESS_CASH_RELATION 中没有维护事业部映射，无法填写收款单弹性域 Division';
      RETURN;
    END IF;
    L_ATTRIBUTE_REC.ATTRIBUTE2 := L_BUSINESS_DIVISION; -- 事业部

    -- 8 AR 上下文
    FND_GLOBAL.APPS_INITIALIZE(USER_ID      => G_USER_ID,
                               RESP_ID      => G_RESP_ID,
                               RESP_APPL_ID => G_APPL_ID);
    MO_GLOBAL.INIT('M');
    MO_GLOBAL.SET_POLICY_CONTEXT('S', X_ORG_ID);

    -- 9 调用标准 API
    FND_MSG_PUB.INITIALIZE;
    L_COMMENTS := SUBSTRB('费控坏账计提核销-单号:' || P_DOC.SOURCE_REFERENCE ||
                          CASE WHEN P_DOC.DESCRIPTION IS NOT NULL THEN '-' || P_DOC.DESCRIPTION ELSE '' END,
                          1, 240);

    AR_RECEIPT_API_PUB.CREATE_CASH(P_API_VERSION                => 1.0,
                                   P_INIT_MSG_LIST              => FND_API.G_TRUE,
                                   P_COMMIT                     => FND_API.G_FALSE,
                                   P_RECEIPT_METHOD_ID          => L_RECEIPT_METHOD_ID,
                                   P_REMITTANCE_BANK_ACCOUNT_ID => L_REMIT_BANK_ACCT_ID,
                                   P_RECEIPT_NUMBER             => P_DOC.SOURCE_REFERENCE,
                                   P_CURRENCY_CODE              => P_DOC.CURRENCY_CODE,
                                   P_AMOUNT                     => L_AMOUNT,
                                   P_RECEIPT_DATE               => P_DOC.ACCOUNTING_DATE,
                                   P_GL_DATE                    => P_DOC.ACCOUNTING_DATE,
                                   P_CUSTOMER_NUMBER            => P_DOC.CUSTOMER_NUMBER,
                                   P_CUSTOMER_SITE_USE_ID       => L_SITE_USE_ID,
                                   P_ORG_ID                     => X_ORG_ID,
                                   P_CALLED_FROM                => G_PKG_NAME,
                                   P_COMMENTS                   => L_COMMENTS,
                                   P_ATTRIBUTE_REC              => L_ATTRIBUTE_REC,
                                   P_CR_ID                      => X_CR_ID,
                                   X_RETURN_STATUS              => L_API_STATUS,
                                   X_MSG_COUNT                  => L_API_MSG_COUNT,
                                   X_MSG_DATA                   => L_API_MSG_DATA);

    -- 10 结果判定
    IF NVL(L_API_STATUS, 'E') <> FND_API.G_RET_STS_SUCCESS THEN
      DUMP_MSG_STACK(P_PREFIX => 'CREATE_CASH 失败: ' || NVL(L_API_MSG_DATA, ''), X_MSG => X_MSG);
      LOG_MSG('单据 ' || P_DOC.SOURCE_REFERENCE || ' ' || X_MSG, 'PROCESS_DOC');
      X_CR_ID := NULL;
      RETURN;
    END IF;

    -- 11 成功
    X_STATUS := C_STATUS_SUCC;
    X_MSG    := '生成成功，收款单号=' || P_DOC.SOURCE_REFERENCE || '，金额=' || L_AMOUNT;
    LOG_MSG('单据 ' || P_DOC.SOURCE_REFERENCE || ' ' || X_MSG ||
            '，CASH_RECEIPT_ID=' || X_CR_ID, 'PROCESS_DOC');
  EXCEPTION
    WHEN OTHERS THEN
      X_STATUS := C_STATUS_ERR;
      X_MSG    := SUBSTRB('未捕获异常: ' || SQLERRM, 1, 240);
      X_CR_ID  := NULL;
      LOG_MSG('单据 ' || P_DOC.SOURCE_REFERENCE || ' ' || X_MSG, 'PROCESS_DOC');
  END PROCESS_DOC;

  /*===============================================================
    Program Name:   MAIN
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   处理主流程
    Parameters  :
               out    ERRBUF              -- 并发请求错误输出
               out    RETCODE             -- 并发请求状态码
               in     P_OU_CODE           -- 公司代码
               in     P_PERIOD_NAME       -- 会计期间
               in     P_DATE_FROM         -- 会计日期起
               in     P_DATE_TO           -- 会计日期止
               in     P_SOURCE_REFERENCE  -- 指定费控单据号
    Return      :   无
    Description :   先取全量单据再关闭游标，逐单"建/锁控制行 -> 处理 -> 回写 -> 提交"。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V2.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE MAIN(ERRBUF             OUT VARCHAR2,
                 RETCODE            OUT VARCHAR2,
                 P_OU_CODE          IN  VARCHAR2 DEFAULT NULL,
                 P_PERIOD_NAME      IN  VARCHAR2 DEFAULT NULL,
                 P_DATE_FROM        IN  VARCHAR2 DEFAULT NULL,
                 P_DATE_TO          IN  VARCHAR2 DEFAULT NULL,
                 P_SOURCE_REFERENCE IN  VARCHAR2 DEFAULT NULL) IS
    -- 1.1 单据集合
    TYPE T_DOC_TBL IS TABLE OF CUR_DOC%ROWTYPE INDEX BY PLS_INTEGER;
    L_DOCS      T_DOC_TBL;
    L_DOC       CUR_DOC%ROWTYPE;
    L_IDX       PLS_INTEGER := 0;

    -- 1.2 日期边界
    L_DATE_FROM DATE;
    L_DATE_TO   DATE;

    -- 1.3 结果
    L_STATUS    VARCHAR2(1);
    L_MSG       VARCHAR2(500);
    L_CR_ID     NUMBER;
    L_ORG_ID    NUMBER;
    L_LOCK      VARCHAR2(1);
    L_TOTAL_CNT NUMBER := 0;
    L_SUCC_CNT  NUMBER := 0;
    L_FAIL_CNT  NUMBER := 0;
    L_SKIP_CNT  NUMBER := 0;
    L_BUSY_CNT  NUMBER := 0;
  BEGIN
    RETCODE := '0';
    ERRBUF  := NULL;

    -- 2 日期参数
    L_DATE_FROM := TO_DATE_SAFE(P_DATE_FROM);
    L_DATE_TO   := TO_DATE_SAFE(P_DATE_TO);
    IF P_DATE_FROM IS NOT NULL AND L_DATE_FROM IS NULL THEN
      RETCODE := '2';
      ERRBUF  := '参数 会计日期从 格式非法: ' || P_DATE_FROM;
      LOG_MSG(ERRBUF);
      RETURN;
    END IF;
    IF P_DATE_TO IS NOT NULL AND L_DATE_TO IS NULL THEN
      RETCODE := '2';
      ERRBUF  := '参数 会计日期至 格式非法: ' || P_DATE_TO;
      LOG_MSG(ERRBUF);
      RETURN;
    END IF;

    LOG_MSG('===== 《CUX_坏账计提生成收款单》V2.0 任务启动 =====');
    LOG_MSG('参数: 公司=' || NVL(P_OU_CODE, '<全部>') ||
            '，期间=' || NVL(P_PERIOD_NAME, '<全部>') ||
            '，日期从=' || NVL(P_DATE_FROM, '<空>') ||
            '，日期至=' || NVL(P_DATE_TO, '<空>') ||
            '，单据号=' || NVL(P_SOURCE_REFERENCE, '<全部>') ||
            '，请求ID=' || G_REQUEST_ID);

    -- 3 读取单据集合
    OPEN CUR_DOC(P_OU_CODE, P_PERIOD_NAME, L_DATE_FROM, L_DATE_TO, P_SOURCE_REFERENCE);
    LOOP
      FETCH CUR_DOC INTO L_DOC;
      EXIT WHEN CUR_DOC%NOTFOUND;
      L_IDX := L_IDX + 1;
      L_DOCS(L_IDX) := L_DOC;
    END LOOP;
    CLOSE CUR_DOC;
    LOG_MSG('候选单据数: ' || L_IDX);

    -- 4 逐单处理
    IF L_IDX > 0 THEN
      FOR I IN 1 .. L_IDX LOOP
        L_TOTAL_CNT := L_TOTAL_CNT + 1;
        L_STATUS    := NULL;
        L_MSG       := NULL;
        L_CR_ID     := NULL;
        L_ORG_ID    := NULL;

        -- 4.1 确保控制行存在（独立初始化事务）
        ENSURE_CTRL(P_OU_CODE          => L_DOCS(I).OU_CODE,
                    P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE,
                    P_SOURCE_CODE      => L_DOCS(I).SOURCE_CODE);
        COMMIT;

        -- 4.2 锁控制行
        L_LOCK := LOCK_CTRL(L_DOCS(I).OU_CODE, L_DOCS(I).SOURCE_REFERENCE);
        IF L_LOCK = 'B' THEN
          L_BUSY_CNT := L_BUSY_CNT + 1;
          LOG_MSG('锁忙跳过: 单号=' || L_DOCS(I).SOURCE_REFERENCE);
          CONTINUE;
        ELSIF L_LOCK = 'X' THEN
          L_SKIP_CNT := L_SKIP_CNT + 1;
          LOG_MSG('控制行缺失跳过: 单号=' || L_DOCS(I).SOURCE_REFERENCE);
          CONTINUE;
        ELSIF L_LOCK = C_STATUS_SUCC THEN
          -- 4.2.1 V2.2：控制行已成功但接口表可能尚未回写（历史数据/上版遗留），此处补齐
          BACKFILL_RECEIPT(L_DOCS(I).OU_CODE, L_DOCS(I).SOURCE_REFERENCE);
          L_SKIP_CNT := L_SKIP_CNT + 1;
          LOG_MSG('已成功跳过: 单号=' || L_DOCS(I).SOURCE_REFERENCE);
          COMMIT;
          CONTINUE;
        END IF;

        LOG_MSG('--------------------------------------------------');
        LOG_MSG('开始处理: 单号=' || L_DOCS(I).SOURCE_REFERENCE ||
                '，公司=' || L_DOCS(I).OU_CODE ||
                '，客户=' || L_DOCS(I).CUSTOMER_NUMBER ||
                '，币种=' || L_DOCS(I).CURRENCY_CODE ||
                '，借方合计=' || L_DOCS(I).SUM_DR ||
                '，行数=' || L_DOCS(I).LINE_CNT);

        -- 4.3 单据级保存点
        SAVEPOINT SP_DOC;

        -- 4.4 处理
        PROCESS_DOC(P_DOC    => L_DOCS(I),
                    X_STATUS => L_STATUS,
                    X_MSG    => L_MSG,
                    X_CR_ID  => L_CR_ID,
                    X_ORG_ID => L_ORG_ID);

        -- 4.5 成功：写快照 + 回写接口表 + 控制行 S + 提交
        IF L_STATUS = C_STATUS_SUCC THEN
          -- 4.5.1 先落源行快照，保留本次处理时的接口数据
          SNAP_LINES(P_OU_CODE          => L_DOCS(I).OU_CODE,
                     P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE);
          -- 4.5.2 V2.2：把收款单 ID 与单号回写到接口表专用列（含幂等命中路径，补齐历史缺失）
          WRITE_BACK_RECEIPT(P_OU_CODE          => L_DOCS(I).OU_CODE,
                             P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE,
                             P_CR_ID            => L_CR_ID,
                             P_RECEIPT_NUMBER   => L_DOCS(I).SOURCE_REFERENCE);
          SET_CTRL(P_OU_CODE          => L_DOCS(I).OU_CODE,
                   P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE,
                   P_STATUS           => C_STATUS_SUCC,
                   P_CR_ID            => L_CR_ID,
                   P_RECEIPT_NUMBER   => L_DOCS(I).SOURCE_REFERENCE,
                   P_ORG_ID           => L_ORG_ID,
                   P_MSG              => L_MSG);
          COMMIT;
          L_SUCC_CNT := L_SUCC_CNT + 1;
        ELSE
          -- 4.6 失败：回滚单据事务，控制行 E，提交
          ROLLBACK TO SP_DOC;
          SET_CTRL(P_OU_CODE          => L_DOCS(I).OU_CODE,
                   P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE,
                   P_STATUS           => C_STATUS_ERR,
                   P_CR_ID            => NULL,
                   P_RECEIPT_NUMBER   => NULL,
                   P_ORG_ID           => L_ORG_ID,
                   P_MSG              => L_MSG);
          COMMIT;
          L_FAIL_CNT := L_FAIL_CNT + 1;
          LOG_MSG('【处理失败】单号=' || L_DOCS(I).SOURCE_REFERENCE || '，原因: ' || L_MSG);
        END IF;
      END LOOP;
    END IF;

    -- 5 汇总
    LOG_MSG('================ 处理汇总 ================');
    LOG_MSG('扫描=' || L_TOTAL_CNT || '，成功=' || L_SUCC_CNT || '，失败=' || L_FAIL_CNT ||
            '，已成功跳过=' || L_SKIP_CNT || '，锁忙跳过=' || L_BUSY_CNT);

    IF L_FAIL_CNT > 0 THEN
      RETCODE := '1';
      ERRBUF  := '部分单据生成收款单失败，成功:' || L_SUCC_CNT || '，失败:' || L_FAIL_CNT;
    ELSIF L_TOTAL_CNT = 0 THEN
      ERRBUF  := '无待处理单据';
    ELSE
      ERRBUF  := '处理完成，成功:' || L_SUCC_CNT || '，跳过:' || L_SKIP_CNT ||
                 '，锁忙:' || L_BUSY_CNT;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      RETCODE := '2';
      ERRBUF  := SUBSTRB('并发请求执行异常: ' || SQLERRM, 1, 500);
      LOG_MSG(ERRBUF);
      IF CUR_DOC%ISOPEN THEN
        CLOSE CUR_DOC;
      END IF;
  END MAIN;

END CUX_BAD_DEBT_TO_REC_PKG;
/
