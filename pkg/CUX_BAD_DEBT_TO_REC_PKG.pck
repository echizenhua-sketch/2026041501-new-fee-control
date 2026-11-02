-- ############################################################################
-- 【已废弃 · 禁止部署】本包为 V1.1 基线，未实现 V1.2/V1.3 设计契约：
--   1) 回写 CUX_HEC_GL_INTERFACE.ATTRIBUTE3~8，而上游 HEC 报文可能占用该段字段；
--   2) 无 GL 凭证生成门禁（PROCESS_GROUP_ID -> GL_JE_BATCHES -> GL_JE_HEADERS）；
--   3) 无独立控制表、无单据级行锁，改由 ATTRIBUTE3='P' 认领代替。
-- 现行设计见 docs/CUX_坏账计提生成收款单_详细设计文档.md（V1.3，§6.2 分层追溯）。
-- ############################################################################
CREATE OR REPLACE PACKAGE APPS.CUX_BAD_DEBT_TO_REC_PKG IS
/*===============================================================
  Program Name:   CUX_BAD_DEBT_TO_REC_PKG
  Author      :   echizen_hua
  Created     :   2026-11-02
  Purpose     :   根据费控总账接口表 CUX_HEC_GL_INTERFACE 生成 AR 坏账核销收款单
  Parameters  :   无
  Return      :   无
  Description :   扫描 ATTRIBUTE1='单项坏账计提、核销' 的接口数据，按 SOURCE_REFERENCE + OU_CODE
                  聚合借方金额，调用 AR_RECEIPT_API_PUB.CREATE_CASH 自动创建 AR 收款单，
                  并回写 ATTRIBUTE3~ATTRIBUTE8 记录状态、收款单 ID、单号、消息、时间、请求 ID。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-11-02   echizen_hua       Creation
  V1.1      2026-11-02   echizen_hua       按 PROD 实测取证修订：
                                            1) 形参 P_OU_CODE 改 VARCHAR2，与值集 CUX_OPERATING_UNITS(SHORT_CODE) 对齐；
                                            2) 补 GL/AR 双期间打开校验（排除调整期）；
                                            3) 幂等改为 COUNT/MAX 聚合，兼容无唯一约束与历史重复单号；
                                            4) 反冲收款单（REVERSAL_DATE）识别与告警；
                                            5) 银行账户定位改为确定性排序，消除 ROWNUM 随机取值；
                                            6) 收款方法精确匹配 + 模糊兜底，兼容命名变体；
                                            7) 单据认领（ATTRIBUTE3='P' + 超时重认领）关闭并发双开窗口；
                                            8) 分组键收敛为 SOURCE_REFERENCE + OU_CODE，避免同单号跨日期被拆单；
                                            9) 回写带 OU_CODE 条件，避免同单号多 OU 串标；
                                           10) 日期形参兼容 YYYY-MM-DD 与 FND 标准格式。
===============================================================*/

  /*===============================================================
    Program Name:   MAIN
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   并发程序主调度入口
    Parameters  :
                 out    ERRBUF              -- 并发请求错误输出
                 out    RETCODE             -- 并发请求状态码 (0正常/1警告/2错误)
                 in     P_OU_CODE           -- 公司代码 (HR_OPERATING_UNITS.SHORT_CODE)
                 in     P_PERIOD_NAME       -- 会计期间 (YYYY-MM)
                 in     P_DATE_FROM         -- GL 日期起
                 in     P_DATE_TO           -- GL 日期止
                 in     P_SOURCE_REFERENCE  -- 指定费控单据号（单笔重跑）
    Return      :   无
    Description :   并发程序主入口，按条件抓取坏账核销分录并逐笔生成收款单
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
    V1.1      2026-11-02   echizen_hua       形参 P_OU_CODE 改 VARCHAR2；新增单据认领与跳过计数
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

  -- 1 常量定义：单据类型、收款方法后缀、认领超时、金额容差、状态枚举
  G_PKG_NAME            CONSTANT VARCHAR2(30) := 'CUX_BAD_DEBT_TO_REC_PKG';
  C_DOC_TYPE            CONSTANT VARCHAR2(40) := '单项坏账计提、核销';
  C_METHOD_SUFFIX       CONSTANT VARCHAR2(40) := '_虚拟_应收总账中转';
  C_CLAIM_TIMEOUT_HOURS CONSTANT NUMBER       := 2;
  C_AMT_TOLERANCE       CONSTANT NUMBER       := 0.005;
  C_STATUS_NEW          CONSTANT VARCHAR2(1)  := 'N';
  C_STATUS_PROC         CONSTANT VARCHAR2(1)  := 'P';
  C_STATUS_SUCC         CONSTANT VARCHAR2(1)  := 'S';
  C_STATUS_ERR          CONSTANT VARCHAR2(1)  := 'E';

  -- 2 会话上下文（并发程序已初始化，取不到时兜底 -1）
  G_USER_ID             NUMBER := FND_GLOBAL.USER_ID;
  G_RESP_ID             NUMBER := FND_GLOBAL.RESP_ID;
  G_APPL_ID             NUMBER := FND_GLOBAL.RESP_APPL_ID;
  G_REQUEST_ID          NUMBER := NVL(FND_GLOBAL.CONC_REQUEST_ID, -1);

  -- 3 待处理单据游标：按 SOURCE_REFERENCE + OU_CODE 收敛分组，其余属性聚合取值
  CURSOR CUR_DOC(P_OU_CODE          VARCHAR2,
                 P_PERIOD_NAME      VARCHAR2,
                 P_DATE_FROM        DATE,
                 P_DATE_TO          DATE,
                 P_SOURCE_REFERENCE VARCHAR2) IS
    SELECT T.SOURCE_REFERENCE,
           T.OU_CODE,
           MAX(T.CURRENCY_CODE)                                      AS CURRENCY_CODE,
           MAX(T.ACCOUNTING_DATE)                                    AS ACCOUNTING_DATE,
           MAX(T.PERIOD_NAME)                                        AS PERIOD_NAME,
           SUM(NVL(T.ENTERED_DR, 0))                                 AS SUM_DR,
           SUM(NVL(T.ENTERED_CR, 0))                                 AS SUM_CR,
           MAX(T.DESCRIPTION)                                        AS DESCRIPTION,
           COUNT(*)                                                  AS LINE_CNT,
           COUNT(DISTINCT NVL(T.CURRENCY_CODE, '#'))                 AS CURR_CNT,
           COUNT(DISTINCT NVL(T.ACCOUNTING_DATE, DATE '1900-01-01')) AS DATE_CNT,
           COUNT(DISTINCT NVL(TRIM(T.ATTRIBUTE2), '#'))              AS CUST_CNT,
           MAX(TRIM(T.ATTRIBUTE2))                                   AS CUSTOMER_NUMBER
      FROM APPS.CUX_HEC_GL_INTERFACE T
     WHERE T.ATTRIBUTE1 = C_DOC_TYPE
       AND NVL(T.ENTERED_DR, 0) > 0
       AND ( T.ATTRIBUTE3 IS NULL
             OR T.ATTRIBUTE3 IN (C_STATUS_NEW, C_STATUS_ERR)
             OR ( T.ATTRIBUTE3 = C_STATUS_PROC
                  AND ( T.ATTRIBUTE7 IS NULL
                       OR ( CASE WHEN REGEXP_LIKE(T.ATTRIBUTE7,
                                                  '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}$')
                                 THEN TO_DATE(T.ATTRIBUTE7, 'YYYY-MM-DD HH24:MI:SS') END <
                            SYSDATE - C_CLAIM_TIMEOUT_HOURS / 24 ) ) ) )
       AND ( P_OU_CODE IS NULL OR TO_CHAR(T.OU_CODE) = P_OU_CODE )
       AND ( P_PERIOD_NAME IS NULL OR T.PERIOD_NAME = P_PERIOD_NAME )
       AND ( P_DATE_FROM IS NULL OR T.ACCOUNTING_DATE >= P_DATE_FROM )
       AND ( P_DATE_TO IS NULL OR T.ACCOUNTING_DATE <= P_DATE_TO )
       AND ( P_SOURCE_REFERENCE IS NULL OR T.SOURCE_REFERENCE = P_SOURCE_REFERENCE )
     GROUP BY T.SOURCE_REFERENCE, T.OU_CODE
     ORDER BY T.SOURCE_REFERENCE, T.OU_CODE;

  /*===============================================================
    Program Name:   LOG_MSG
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   统一日志输出（并发请求日志 + 项目日志表）
    Parameters  :
               in     P_MSG   -- 日志内容
               in     P_FUNC  -- 所属方法名
    Return      :   无
    Description :   先写 FND_FILE.LOG 保证运维可在请求日志看到，再按 AGENTS.md 规范
                    调 CUX_COMMON_UTL.LOG_MSG 落项目日志表；日志失败不影响主流程。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE LOG_MSG(P_MSG IN VARCHAR2, P_FUNC IN VARCHAR2 DEFAULT 'MAIN') IS
  BEGIN
    -- 1 并发请求日志输出
    FND_FILE.PUT_LINE(FND_FILE.LOG,
                      TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' ' || P_MSG);
    -- 2 项目统一日志表
    CUX_COMMON_UTL.LOG_MSG(P_MSG           => SUBSTRB(P_MSG, 1, 2000),
                           P_PACKAGE_NAME  => G_PKG_NAME,
                           P_FUNCTION_NAME => P_FUNC);
  EXCEPTION
    WHEN OTHERS THEN
      -- 3 日志写入异常不得中断业务处理，仅在并发日志留痕
      FND_FILE.PUT_LINE(FND_FILE.LOG, 'WARN: CUX_COMMON_UTL.LOG_MSG 写入失败: ' || SQLERRM);
  END LOG_MSG;

  /*===============================================================
    Program Name:   TO_DATE_SAFE
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   兼容多种格式的日期形参解析
    Parameters  :
               in     P_STR   -- 日期字符串
    Return      :   DATE  解析成功返回日期，失败或空返回 NULL
    Description :   FND 标准日期值集传参为 YYYY/MM/DD HH24:MI:SS，手工输入常为
                    YYYY-MM-DD；统一在此吸收差异，避免 ORA-01861。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION TO_DATE_SAFE(P_STR IN VARCHAR2) RETURN DATE IS
  BEGIN
    -- 1 空值直接返回 NULL
    IF P_STR IS NULL OR TRIM(P_STR) IS NULL THEN
      RETURN NULL;
    END IF;
    -- 2 带斜杠的按 FND 标准格式解析
    IF INSTR(P_STR, '/') > 0 THEN
      RETURN FND_DATE.CANONICAL_TO_DATE(P_STR);
    END IF;
    -- 3 其余按 YYYY-MM-DD 解析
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
               in     P_OU_CODE  -- 公司简码 (SHORT_CODE)
               out    X_MSG      -- 错误信息
    Return      :   NUMBER  组织 ID，失败返回 NULL
    Description :   优先取未失效记录（DATE_TO 为空或大于当前），兼容历史失效记录存在
                    同 SHORT_CODE 的场景，避免 TOO_MANY_ROWS。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_ORG_ID(P_OU_CODE IN VARCHAR2, X_MSG OUT VARCHAR2) RETURN NUMBER IS
    L_ORG_ID NUMBER;
    L_CNT    NUMBER := 0;
  BEGIN
    -- 1 先判断公司简码是否存在
    SELECT COUNT(*)
      INTO L_CNT
      FROM HR_OPERATING_UNITS HOU
     WHERE HOU.SHORT_CODE = P_OU_CODE;

    IF L_CNT = 0 THEN
      X_MSG := '公司代码 ' || P_OU_CODE || ' 未配置组织映射 (HR_OPERATING_UNITS.SHORT_CODE)';
      RETURN NULL;
    END IF;

    -- 2 优先取有效记录
    BEGIN
      SELECT HOU.ORGANIZATION_ID
        INTO L_ORG_ID
        FROM HR_OPERATING_UNITS HOU
       WHERE HOU.SHORT_CODE = P_OU_CODE
         AND NVL(HOU.DATE_TO, SYSDATE + 1) > SYSDATE
         AND ROWNUM = 1;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        -- 3 全部失效时兜底取最小值，保证可读报错而非无解
        SELECT MIN(HOU.ORGANIZATION_ID)
          INTO L_ORG_ID
          FROM HR_OPERATING_UNITS HOU
         WHERE HOU.SHORT_CODE = P_OU_CODE;
    END;

    RETURN L_ORG_ID;
  EXCEPTION
    WHEN OTHERS THEN
      X_MSG := '公司代码 ' || P_OU_CODE || ' 组织映射解析异常: ' || SQLERRM;
      RETURN NULL;
  END GET_ORG_ID;

  /*===============================================================
    Program Name:   GET_RECEIPT_METHOD_ID
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   解析收款方法 ID
    Parameters  :
               in     P_OU_CODE  -- 公司简码
               out    X_MSG      -- 错误信息
    Return      :   NUMBER  收款方法 ID，失败返回 NULL
    Description :   规范名称为 [OU_CODE]_虚拟_应收总账中转；实测存在 120_虚拟应收总账中转、
                    192_虚拟_应收总账中转2 等命名变体，故精确匹配失败后按变体兜底并告警。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_RECEIPT_METHOD_ID(P_OU_CODE IN VARCHAR2, X_MSG OUT VARCHAR2) RETURN NUMBER IS
    L_METHOD_NAME VARCHAR2(100);
    L_METHOD_ID   NUMBER;
  BEGIN
    -- 1 规范名称精确匹配（AR_RECEIPT_METHODS 为全局表，无 ORG_ID）
    L_METHOD_NAME := P_OU_CODE || C_METHOD_SUFFIX;
    SELECT MIN(RM.RECEIPT_METHOD_ID)
      INTO L_METHOD_ID
      FROM AR_RECEIPT_METHODS RM
     WHERE RM.NAME = L_METHOD_NAME
       AND TRUNC(SYSDATE) BETWEEN NVL(RM.START_DATE, SYSDATE) AND NVL(RM.END_DATE, SYSDATE + 1);

    -- 2 命名变体兜底
    IF L_METHOD_ID IS NULL THEN
      SELECT MIN(RM.RECEIPT_METHOD_ID)
        INTO L_METHOD_ID
        FROM AR_RECEIPT_METHODS RM
       WHERE RM.NAME LIKE P_OU_CODE || '_虚拟%应收总账中转%'
         AND TRUNC(SYSDATE) BETWEEN NVL(RM.START_DATE, SYSDATE) AND NVL(RM.END_DATE, SYSDATE + 1);
      IF L_METHOD_ID IS NOT NULL THEN
        LOG_MSG('收款方法按命名变体兜底命中，公司=' || P_OU_CODE || '，请核对主数据命名规范');
      END IF;
    END IF;

    -- 3 仍未命中则给出可读错误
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
    Purpose     :   解析收款方法下指定币种的汇款银行账户使用 ID
    Parameters  :
               in     P_METHOD_ID     -- 收款方法 ID
               in     P_ORG_ID        -- 组织 ID
               in     P_CURRENCY_CODE -- 币种
               out    X_MSG           -- 错误信息
    Return      :   NUMBER  CE_BANK_ACCT_USES_ALL.BANK_ACCT_USE_ID，失败返回 NULL
    Description :   实测同一收款方法可挂多个同币种账户（123、137 各有 2 个 CNY 账户），
                    原 ROWNUM=1 无排序会随机挂错科目；此处改为确定性三级排序并留痕。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_REMIT_BANK_ACCT_ID(P_METHOD_ID     IN NUMBER,
                                  P_ORG_ID        IN NUMBER,
                                  P_CURRENCY_CODE IN VARCHAR2,
                                  X_MSG           OUT VARCHAR2) RETURN NUMBER IS
    L_ACCT_USE_ID NUMBER;
  BEGIN
    -- 1 三级排序：账户名含"应收总账中转"优先 -> PRIMARY_FLAG='Y' 优先 -> 账户使用 ID 倒序
    SELECT T.REMIT_BANK_ACCT_USE_ID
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
               AND TRUNC(SYSDATE) BETWEEN ARMA.START_DATE AND NVL(ARMA.END_DATE, SYSDATE + 1)
               AND NVL(CBAU.END_DATE, SYSDATE + 1) > SYSDATE
               AND TRUNC(SYSDATE) BETWEEN NVL(CBA.START_DATE, SYSDATE) AND NVL(CBA.END_DATE, SYSDATE + 1)
             ORDER BY NAME_PRI, PRI_FLAG DESC, ARMA.REMIT_BANK_ACCT_USE_ID DESC)
     WHERE ROWNUM = 1;

    -- 2 命中结果留痕，便于主数据治理复核
    LOG_MSG('银行账户定位: RECEIPT_METHOD_ID=' || P_METHOD_ID ||
            '，ORG_ID=' || P_ORG_ID || '，币种=' || P_CURRENCY_CODE ||
            '，BANK_ACCT_USE_ID=' || L_ACCT_USE_ID);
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
    Program Name:   GET_BILL_TO_SITE
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   三级优先级获取客户 BILL_TO 收单地点
    Parameters  :
               in     P_CUSTOMER_NUMBER -- 客户编码
               in     P_ORG_ID          -- 组织 ID
               out    X_MSG             -- 错误信息
    Return      :   NUMBER  HZ_CUST_SITE_USES_ALL.SITE_USE_ID，失败返回 NULL
    Description :   先校验客户存在且有效（STATUS='A'），再按"有效且主地点优先 -> 最新
                    SITE_USE_ID 兜底"定位；区分 NO_DATA_FOUND 与其它异常，不再吞掉真实错误。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION GET_BILL_TO_SITE(P_CUSTOMER_NUMBER IN VARCHAR2,
                            P_ORG_ID          IN NUMBER,
                            X_MSG             OUT VARCHAR2) RETURN NUMBER IS
    L_SITE_USE_ID NUMBER;
    L_CA_CNT      NUMBER := 0;
    L_CA_STATUS   VARCHAR2(30);
  BEGIN
    -- 1 客户主数据存在性与有效性校验
    SELECT COUNT(*), MAX(CA.STATUS)
      INTO L_CA_CNT, L_CA_STATUS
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

    -- 2 收单地点三级优选：有效+主地点 -> 有效 -> 最新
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
               in     P_ORG_ID  -- 组织 ID（用于取账套）
               in     P_GL_DATE -- 会计日期
               out    X_STATUS  -- 'O' 通过；'E' 不通过
               out    X_MSG     -- 不通过原因
    Return      :   无
    Description :   AR 收款单入账要求 GL 与 AR 期间同时为打开(O)。实测 2026-11 的 AR 期间
                    为未打开、GL 为未来可录入，若不前置校验会整批 API 失败；
                    同时排除调整期(ADJUSTMENT_PERIOD_FLAG='Y')，避免同日期命中两行。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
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

    -- 1 取 GL 期间与状态
    BEGIN
      SELECT GPS.PERIOD_NAME, GPS.CLOSING_STATUS
        INTO L_GL_PERIOD, L_GL_STATUS
        FROM GL_PERIOD_STATUSES GPS,
             FND_APPLICATION    FA,
             HR_OPERATING_UNITS HOU
       WHERE HOU.ORGANIZATION_ID      = P_ORG_ID
         AND GPS.SET_OF_BOOKS_ID      = HOU.SET_OF_BOOKS_ID
         AND GPS.APPLICATION_ID       = FA.APPLICATION_ID
         AND FA.APPLICATION_SHORT_NAME = 'SQLGL'
         AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
         AND P_GL_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
    EXCEPTION
      WHEN OTHERS THEN
        L_GL_PERIOD := NULL;
    END;

    -- 2 取 AR 期间与状态
    BEGIN
      SELECT GPS.PERIOD_NAME, GPS.CLOSING_STATUS
        INTO L_AR_PERIOD, L_AR_STATUS
        FROM GL_PERIOD_STATUSES GPS,
             FND_APPLICATION    FA,
             HR_OPERATING_UNITS HOU
       WHERE HOU.ORGANIZATION_ID      = P_ORG_ID
         AND GPS.SET_OF_BOOKS_ID      = HOU.SET_OF_BOOKS_ID
         AND GPS.APPLICATION_ID       = FA.APPLICATION_ID
         AND FA.APPLICATION_SHORT_NAME = 'AR'
         AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N'
         AND P_GL_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
    EXCEPTION
      WHEN OTHERS THEN
        L_AR_PERIOD := NULL;
    END;

    -- 3 判定：任一期间非打开即拦截，并给出可直接执行的处置提示
    IF L_GL_PERIOD IS NULL THEN
      X_MSG := 'GL 日期 ' || TO_CHAR(P_GL_DATE, 'YYYY-MM-DD') || ' 未落入任何已定义的 GL 期间';
      RETURN;
    ELSIF NVL(L_GL_STATUS, 'C') <> 'O' THEN
      X_MSG := 'GL 期间 ' || L_GL_PERIOD || ' 状态为 ' ||
               DECODE(L_GL_STATUS, 'O', '打开', 'C', '已关闭', 'F', '未来可录入', 'N', '未打开', L_GL_STATUS) ||
               '，入账要求为打开(O)';
      RETURN;
    END IF;

    IF L_AR_PERIOD IS NULL THEN
      X_MSG := 'GL 日期 ' || TO_CHAR(P_GL_DATE, 'YYYY-MM-DD') || ' 未落入任何已定义的 AR 期间';
      RETURN;
    ELSIF NVL(L_AR_STATUS, 'C') <> 'O' THEN
      X_MSG := 'AR 期间 ' || L_AR_PERIOD || ' 状态为 ' ||
               DECODE(L_AR_STATUS, 'O', '打开', 'C', '已关闭', 'F', '未来可录入', 'N', '未打开', L_AR_STATUS) ||
               '，入账要求为打开(O)，请先打开 AR 期间再重跑';
      RETURN;
    END IF;

    -- 4 双期间均打开
    X_STATUS := 'O';
    X_MSG    := NULL;
  EXCEPTION
    WHEN OTHERS THEN
      X_STATUS := C_STATUS_ERR;
      X_MSG    := '期间校验异常: ' || SQLERRM;
  END CHECK_PERIOD;

  /*===============================================================
    Program Name:   MARK_DOC
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   回写单据处理结果
    Parameters  :
               in     P_SOURCE_REFERENCE -- 费控单号
               in     P_OU_CODE          -- 公司简码
               in     P_STATUS           -- S/E
               in     P_CR_ID            -- 收款单 ID
               in     P_RECEIPT_NUM      -- 收款单号
               in     P_MSG              -- 结果消息
    Return      :   无
    Description :   仅回写本单据本 OU 的待处理行（N/E/P），成功行不再重复覆盖；
                    带 OU_CODE 条件避免同单号多 OU 串标。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE MARK_DOC(P_SOURCE_REFERENCE IN VARCHAR2,
                     P_OU_CODE          IN NUMBER,
                     P_STATUS           IN VARCHAR2,
                     P_CR_ID            IN NUMBER,
                     P_RECEIPT_NUM      IN VARCHAR2,
                     P_MSG              IN VARCHAR2) IS
  BEGIN
    -- 1 只更新本单据本 OU 的待处理行
    UPDATE APPS.CUX_HEC_GL_INTERFACE T
       SET T.ATTRIBUTE3       = P_STATUS,
           T.ATTRIBUTE4       = TO_CHAR(P_CR_ID),
           T.ATTRIBUTE5       = P_RECEIPT_NUM,
           T.ATTRIBUTE6       = SUBSTRB(P_MSG, 1, 240),
           T.ATTRIBUTE7       = TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS'),
           T.ATTRIBUTE8       = TO_CHAR(G_REQUEST_ID),
           T.LAST_UPDATE_DATE = SYSDATE,
           T.LAST_UPDATED_BY  = G_USER_ID
     WHERE T.SOURCE_REFERENCE   = P_SOURCE_REFERENCE
       AND T.OU_CODE            = P_OU_CODE
       AND T.ATTRIBUTE1         = C_DOC_TYPE
       AND NVL(T.ENTERED_DR, 0) > 0
       AND NVL(T.ATTRIBUTE3, C_STATUS_PROC) IN (C_STATUS_PROC, C_STATUS_NEW, C_STATUS_ERR);
  END MARK_DOC;

  /*===============================================================
    Program Name:   CLAIM_DOC
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   单据认领（置 ATTRIBUTE3='P'）以关闭并发双开窗口
    Parameters  :
               in     P_SOURCE_REFERENCE -- 费控单号
               in     P_OU_CODE          -- 公司简码
    Return      :   NUMBER  认领到的接口行数，0 表示已被其它请求认领
    Description :   AR_CASH_RECEIPTS_ALL 无 (RECEIPT_NUMBER, ORG_ID) 唯一约束（实测存在
                    3854 组重复单号），无法依赖数据库兜底，必须在接口表侧做认领；
                    认领条件含"P 且超过超时阈值可重认领"，避免请求异常中断后单据永久卡死。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  FUNCTION CLAIM_DOC(P_SOURCE_REFERENCE IN VARCHAR2, P_OU_CODE IN NUMBER) RETURN NUMBER IS
  BEGIN
    -- 1 认领：置处理中并记录时间戳与请求 ID
    UPDATE APPS.CUX_HEC_GL_INTERFACE T
       SET T.ATTRIBUTE3       = C_STATUS_PROC,
           T.ATTRIBUTE6       = '处理中',
           T.ATTRIBUTE7       = TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS'),
           T.ATTRIBUTE8       = TO_CHAR(G_REQUEST_ID),
           T.LAST_UPDATE_DATE = SYSDATE,
           T.LAST_UPDATED_BY  = G_USER_ID
     WHERE T.SOURCE_REFERENCE   = P_SOURCE_REFERENCE
       AND T.OU_CODE            = P_OU_CODE
       AND T.ATTRIBUTE1         = C_DOC_TYPE
       AND NVL(T.ENTERED_DR, 0) > 0
       AND ( T.ATTRIBUTE3 IS NULL
             OR T.ATTRIBUTE3 IN (C_STATUS_NEW, C_STATUS_ERR)
             OR ( T.ATTRIBUTE3 = C_STATUS_PROC
                  AND ( T.ATTRIBUTE7 IS NULL
                       OR ( CASE WHEN REGEXP_LIKE(T.ATTRIBUTE7,
                                                  '^[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}$')
                                 THEN TO_DATE(T.ATTRIBUTE7, 'YYYY-MM-DD HH24:MI:SS') END <
                            SYSDATE - C_CLAIM_TIMEOUT_HOURS / 24 ) ) ) );

    -- 2 返回认领行数，供调用方与分组行数比对
    RETURN SQL%ROWCOUNT;
  END CLAIM_DOC;

  /*===============================================================
    Program Name:   DUMP_MSG_STACK
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   汇总标准 API 消息栈
    Parameters  :
               in     P_PREFIX -- 消息前缀
               out    X_MSG    -- 汇总后的消息（截断 240 字节）
    Return      :   无
    Description :   标准 API 常返回多条消息，仅取 X_MSG_DATA 会丢失关键信息，
                    此处遍历 FND_MSG_PUB 消息栈拼接，保证错误原因可读。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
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
    -- 2 按接口表字段长度截断
    X_MSG := SUBSTRB(X_MSG, 1, 240);
  EXCEPTION
    WHEN OTHERS THEN
      X_MSG := SUBSTRB(P_PREFIX, 1, 240);
  END DUMP_MSG_STACK;

  /*===============================================================
    Program Name:   PROCESS_DOC
    Author      :   echizen_hua
    Created     :   2026-11-02
    Purpose     :   单张费控坏账单生成 AR 收款单
    Parameters  :
               in     P_DOC    -- 游标聚合后的单据记录
               out    X_STATUS -- 'S' 成功；'E' 失败
               out    X_MSG    -- 结果消息
               out    X_CR_ID  -- 生成的收款单 ID
    Return      :   无
    Description :   按"数据一致性 -> 期间 -> 幂等/反冲 -> 客户地点 -> 收款方法/银行账户
                    -> 标准 API"的顺序校验并创建，任一步失败即返回可读原因，不产生脏数据。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
  ===============================================================*/
  PROCEDURE PROCESS_DOC(P_DOC    IN  CUR_DOC%ROWTYPE,
                        X_STATUS OUT VARCHAR2,
                        X_MSG    OUT VARCHAR2,
                        X_CR_ID  OUT NUMBER) IS
    L_ORG_ID             NUMBER;
    L_RECEIPT_METHOD_ID  NUMBER;
    L_REMIT_BANK_ACCT_ID NUMBER;
    L_SITE_USE_ID        NUMBER;
    L_PERIOD_STATUS      VARCHAR2(3);
    L_AMOUNT             NUMBER;
    L_CR_CNT_ALL         NUMBER := 0;
    L_CR_CNT_ACTIVE      NUMBER := 0;
    L_ACTIVE_CR_ID       NUMBER;
    L_API_STATUS         VARCHAR2(10);
    L_API_MSG_COUNT      NUMBER;
    L_API_MSG_DATA       VARCHAR2(4000);
    L_COMMENTS           VARCHAR2(240);
    L_ATTRIBUTE_REC      AR_RECEIPT_API_PUB.ATTRIBUTE_REC_TYPE;
  BEGIN
    X_STATUS := C_STATUS_ERR;
    X_MSG    := NULL;
    X_CR_ID  := NULL;

    -- 1 单据级数据一致性校验（跨行属性必须唯一，否则无法确定入账口径）
    IF P_DOC.CUSTOMER_NUMBER IS NULL THEN
      X_MSG := '总账接口表 ATTRIBUTE2 客户编码为空';
      RETURN;
    END IF;
    IF P_DOC.CUST_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个客户编码，无法确定收款客户';
      RETURN;
    END IF;
    IF P_DOC.CURR_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个币种，无法生成单张收款单';
      RETURN;
    END IF;
    IF P_DOC.DATE_CNT > 1 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在多个会计日期，请按期间拆分处理后重跑';
      RETURN;
    END IF;

    -- 2 金额校验：借贷必须平衡，收款金额取借方合计
    L_AMOUNT := NVL(P_DOC.SUM_DR, 0);
    IF L_AMOUNT <= 0 THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 借方金额合计必须大于 0，实际=' || L_AMOUNT;
      RETURN;
    END IF;
    IF ABS(NVL(P_DOC.SUM_DR, 0) - NVL(P_DOC.SUM_CR, 0)) > C_AMT_TOLERANCE THEN
      X_MSG := '单据 ' || P_DOC.SOURCE_REFERENCE || ' 借贷不平衡，借方=' || P_DOC.SUM_DR ||
               '，贷方=' || P_DOC.SUM_CR;
      RETURN;
    END IF;

    -- 3 公司简码 -> 组织
    L_ORG_ID := GET_ORG_ID(TO_CHAR(P_DOC.OU_CODE), X_MSG);
    IF L_ORG_ID IS NULL THEN
      RETURN;
    END IF;

    -- 4 GL / AR 期间校验
    CHECK_PERIOD(P_ORG_ID  => L_ORG_ID,
                 P_GL_DATE => P_DOC.ACCOUNTING_DATE,
                 X_STATUS  => L_PERIOD_STATUS,
                 X_MSG     => X_MSG);
    IF L_PERIOD_STATUS <> 'O' THEN
      RETURN;
    END IF;

    -- 5 幂等与反冲识别：聚合查询，避免历史重复单号触发 TOO_MANY_ROWS
    BEGIN
      SELECT COUNT(*),
             COUNT(CASE WHEN CR.REVERSAL_DATE IS NULL THEN 1 END),
             MAX(CASE WHEN CR.REVERSAL_DATE IS NULL THEN CR.CASH_RECEIPT_ID END)
        INTO L_CR_CNT_ALL, L_CR_CNT_ACTIVE, L_ACTIVE_CR_ID
        FROM AR_CASH_RECEIPTS_ALL CR
       WHERE CR.RECEIPT_NUMBER = P_DOC.SOURCE_REFERENCE
         AND CR.ORG_ID         = L_ORG_ID;
    EXCEPTION
      WHEN OTHERS THEN
        X_MSG := '收款单幂等检查异常: ' || SQLERRM;
        RETURN;
    END;

    -- 5.1 已存在未反冲同号收款单：补关联并跳过
    IF L_CR_CNT_ACTIVE > 0 THEN
      X_STATUS := C_STATUS_SUCC;
      X_CR_ID  := L_ACTIVE_CR_ID;
      X_MSG    := '收款单已存在，已补齐关联 (CASH_RECEIPT_ID=' || L_ACTIVE_CR_ID || ')';
      LOG_MSG('单据 ' || P_DOC.SOURCE_REFERENCE || ' ' || X_MSG, 'PROCESS_DOC');
      RETURN;
    END IF;

    -- 5.2 仅存在已反冲收款单：告警后继续生成，否则坏账无法闭环
    IF L_CR_CNT_ALL > 0 THEN
      LOG_MSG('【告警】单据 ' || P_DOC.SOURCE_REFERENCE || ' 存在 ' || L_CR_CNT_ALL ||
              ' 张已反冲的同号收款单，本次将重新生成', 'PROCESS_DOC');
    END IF;

    -- 6 客户 BILL_TO 收单地点
    L_SITE_USE_ID := GET_BILL_TO_SITE(P_CUSTOMER_NUMBER => P_DOC.CUSTOMER_NUMBER,
                                      P_ORG_ID          => L_ORG_ID,
                                      X_MSG             => X_MSG);
    IF L_SITE_USE_ID IS NULL THEN
      RETURN;
    END IF;

    -- 7 收款方法与银行账户
    L_RECEIPT_METHOD_ID := GET_RECEIPT_METHOD_ID(TO_CHAR(P_DOC.OU_CODE), X_MSG);
    IF L_RECEIPT_METHOD_ID IS NULL THEN
      RETURN;
    END IF;

    L_REMIT_BANK_ACCT_ID := GET_REMIT_BANK_ACCT_ID(P_METHOD_ID     => L_RECEIPT_METHOD_ID,
                                                   P_ORG_ID        => L_ORG_ID,
                                                   P_CURRENCY_CODE => P_DOC.CURRENCY_CODE,
                                                   X_MSG           => X_MSG);
    IF L_REMIT_BANK_ACCT_ID IS NULL THEN
      RETURN;
    END IF;

    -- 8 切换 AR 上下文与多组织策略（与既有抵充货款包保持一致）
    FND_GLOBAL.APPS_INITIALIZE(USER_ID      => G_USER_ID,
                               RESP_ID      => G_RESP_ID,
                               RESP_APPL_ID => G_APPL_ID);
    MO_GLOBAL.INIT('M');
    MO_GLOBAL.SET_POLICY_CONTEXT('S', L_ORG_ID);

    -- 9 调用标准收款单创建 API
    FND_MSG_PUB.INITIALIZE;
    L_COMMENTS := SUBSTRB('费控坏账计提核销-单号:' || P_DOC.SOURCE_REFERENCE ||
                          NVL2(P_DOC.DESCRIPTION, '-' || P_DOC.DESCRIPTION, ''), 1, 240);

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
                                   P_ORG_ID                     => L_ORG_ID,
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
               in     P_OU_CODE           -- 公司代码 (SHORT_CODE)
               in     P_PERIOD_NAME       -- 会计期间 (YYYY-MM)
               in     P_DATE_FROM         -- GL 日期起
               in     P_DATE_TO           -- GL 日期止
               in     P_SOURCE_REFERENCE  -- 指定费控单据号
    Return      :   无
    Description :   先把待处理单据一次性读入集合再关闭游标（避免跨提交取数），
                    再逐单"认领 -> 处理 -> 回写 -> 提交"，单张失败仅回滚自身。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-11-02   echizen_hua       Creation
    V1.1      2026-11-02   echizen_hua       新增认领与跳过计数；游标结果集化避免 ORA-01555
  ===============================================================*/
  PROCEDURE MAIN(ERRBUF             OUT VARCHAR2,
                 RETCODE            OUT VARCHAR2,
                 P_OU_CODE          IN  VARCHAR2 DEFAULT NULL,
                 P_PERIOD_NAME      IN  VARCHAR2 DEFAULT NULL,
                 P_DATE_FROM        IN  VARCHAR2 DEFAULT NULL,
                 P_DATE_TO          IN  VARCHAR2 DEFAULT NULL,
                 P_SOURCE_REFERENCE IN  VARCHAR2 DEFAULT NULL) IS
    -- 1.1 单据集合：先取全量再关闭游标，避免 COMMIT 后继续 FETCH
    TYPE T_DOC_TBL IS TABLE OF CUR_DOC%ROWTYPE INDEX BY PLS_INTEGER;
    L_DOCS      T_DOC_TBL;
    L_DOC       CUR_DOC%ROWTYPE;
    L_IDX       PLS_INTEGER := 0;

    -- 1.2 形参解析后的日期边界
    L_DATE_FROM DATE;
    L_DATE_TO   DATE;

    -- 1.3 处理结果
    L_STATUS    VARCHAR2(1);
    L_MSG       VARCHAR2(500);
    L_CR_ID     NUMBER;
    L_CLAIM_CNT NUMBER;
    L_TOTAL_CNT NUMBER := 0;
    L_SUCC_CNT  NUMBER := 0;
    L_FAIL_CNT  NUMBER := 0;
    L_SKIP_CNT  NUMBER := 0;
  BEGIN
    RETCODE := '0';
    ERRBUF  := NULL;

    -- 2 日期形参解析（兼容 YYYY-MM-DD 与 FND 标准格式）
    L_DATE_FROM := TO_DATE_SAFE(P_DATE_FROM);
    L_DATE_TO   := TO_DATE_SAFE(P_DATE_TO);
    IF P_DATE_FROM IS NOT NULL AND L_DATE_FROM IS NULL THEN
      RETCODE := '2';
      ERRBUF  := '参数 GL 日期从 格式非法: ' || P_DATE_FROM;
      LOG_MSG(ERRBUF);
      RETURN;
    END IF;
    IF P_DATE_TO IS NOT NULL AND L_DATE_TO IS NULL THEN
      RETCODE := '2';
      ERRBUF  := '参数 GL 日期至 格式非法: ' || P_DATE_TO;
      LOG_MSG(ERRBUF);
      RETURN;
    END IF;

    LOG_MSG('===== 《CUX_坏账计提生成收款单》任务启动 =====');
    LOG_MSG('参数: 公司=' || NVL(P_OU_CODE, '<全部>') ||
            '，期间=' || NVL(P_PERIOD_NAME, '<全部>') ||
            '，日期从=' || NVL(P_DATE_FROM, '<空>') ||
            '，日期至=' || NVL(P_DATE_TO, '<空>') ||
            '，单据号=' || NVL(P_SOURCE_REFERENCE, '<全部>') ||
            '，请求ID=' || G_REQUEST_ID);

    -- 3 读取待处理单据集合
    OPEN CUR_DOC(P_OU_CODE, P_PERIOD_NAME, L_DATE_FROM, L_DATE_TO, P_SOURCE_REFERENCE);
    LOOP
      FETCH CUR_DOC INTO L_DOC;
      EXIT WHEN CUR_DOC%NOTFOUND;
      L_IDX := L_IDX + 1;
      L_DOCS(L_IDX) := L_DOC;
    END LOOP;
    CLOSE CUR_DOC;
    LOG_MSG('待处理单据数: ' || L_IDX);

    -- 4 逐单处理
    IF L_IDX > 0 THEN
      FOR I IN 1 .. L_IDX LOOP
        L_TOTAL_CNT := L_TOTAL_CNT + 1;
        L_STATUS    := NULL;
        L_MSG       := NULL;
        L_CR_ID     := NULL;

        LOG_MSG('--------------------------------------------------');
        LOG_MSG('开始处理: 单号=' || L_DOCS(I).SOURCE_REFERENCE ||
                '，公司=' || L_DOCS(I).OU_CODE ||
                '，客户=' || L_DOCS(I).CUSTOMER_NUMBER ||
                '，币种=' || L_DOCS(I).CURRENCY_CODE ||
                '，借方合计=' || L_DOCS(I).SUM_DR ||
                '，行数=' || L_DOCS(I).LINE_CNT);

        -- 4.1 认领：置 P 并提交，确保并发请求不会双开
        L_CLAIM_CNT := CLAIM_DOC(L_DOCS(I).SOURCE_REFERENCE, L_DOCS(I).OU_CODE);
        COMMIT;
        IF L_CLAIM_CNT = 0 THEN
          L_SKIP_CNT := L_SKIP_CNT + 1;
          LOG_MSG('跳过: 单号=' || L_DOCS(I).SOURCE_REFERENCE ||
                  ' 已被其它请求认领或状态已变更');
          CONTINUE;
        END IF;

        -- 4.2 单据级保存点
        SAVEPOINT SP_DOC;

        -- 4.3 处理
        PROCESS_DOC(P_DOC    => L_DOCS(I),
                    X_STATUS => L_STATUS,
                    X_MSG    => L_MSG,
                    X_CR_ID  => L_CR_ID);

        -- 4.4 成功：回写并提交
        IF L_STATUS = C_STATUS_SUCC THEN
          MARK_DOC(P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE,
                   P_OU_CODE          => L_DOCS(I).OU_CODE,
                   P_STATUS           => C_STATUS_SUCC,
                   P_CR_ID            => L_CR_ID,
                   P_RECEIPT_NUM      => L_DOCS(I).SOURCE_REFERENCE,
                   P_MSG              => L_MSG);
          COMMIT;
          L_SUCC_CNT := L_SUCC_CNT + 1;
        ELSE
          -- 4.5 失败：回滚单据自身，仅保留失败打标
          ROLLBACK TO SP_DOC;
          MARK_DOC(P_SOURCE_REFERENCE => L_DOCS(I).SOURCE_REFERENCE,
                   P_OU_CODE          => L_DOCS(I).OU_CODE,
                   P_STATUS           => C_STATUS_ERR,
                   P_CR_ID            => NULL,
                   P_RECEIPT_NUM      => NULL,
                   P_MSG              => L_MSG);
          COMMIT;
          L_FAIL_CNT := L_FAIL_CNT + 1;
          LOG_MSG('【处理失败】单号=' || L_DOCS(I).SOURCE_REFERENCE || '，原因: ' || L_MSG);
        END IF;
      END LOOP;
    END IF;

    -- 5 汇总
    LOG_MSG('================ 处理汇总 ================');
    LOG_MSG('扫描=' || L_TOTAL_CNT || '，成功=' || L_SUCC_CNT ||
            '，失败=' || L_FAIL_CNT || '，跳过=' || L_SKIP_CNT);

    IF L_FAIL_CNT > 0 THEN
      RETCODE := '1';
      ERRBUF  := '部分单据生成收款单失败，成功:' || L_SUCC_CNT || '，失败:' || L_FAIL_CNT;
    ELSIF L_TOTAL_CNT = 0 THEN
      ERRBUF  := '无待处理单据';
    ELSE
      ERRBUF  := '处理完成，成功:' || L_SUCC_CNT || '，跳过:' || L_SKIP_CNT;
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
