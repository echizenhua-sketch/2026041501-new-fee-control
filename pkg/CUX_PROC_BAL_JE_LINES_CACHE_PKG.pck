CREATE OR REPLACE PACKAGE "APPS"."CUX_PROC_BAL_JE_LINES_CACHE_PKG" IS

   /*===============================================================
     Program Name:   CUX_PROC_BAL_JE_LINES_CACHE_PKG
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   GET_BAL_JE_LINES 余额分录结果缓存刷新包
     Parameters  :   无
     Return      :   无
     Description :   重算 CUX_GL_BAL_JE_LINES_V 余额分录 JSON 报文并写入
                    CUX_BAL_JE_LINES_CACHE 缓存表，供输出接口 GET_BAL_JE_LINES
                    命中直接返回，避免每次 19s 实时重算。
                    游标与 JSON 拼装逻辑与 CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES
                      保持一致（红线：禁止改变业务逻辑）。
                     V1.1 新增明细表 CUX_BAL_JE_LINES_DTL 落库：刷新时将报文字段
                     按列同事务写入明细表，供后续数据核对。
                     V1.2 留空展开：公司编码为空时刷新 ALL 全量缓存，并按取数
                     结果中出现的公司集合逐公司各刷一条缓存（仅 REQUEST 模式展开）。
                     V1.3 科目范围过滤：仅取 ALPHA_GL_ACC 值集第一字段为 Y 的科目。
       Update History
       Version    Date         Name             Description
       --------  ----------   ---------------   --------------------
       V1.0      2026-08-10    echizen_hua      Creation
      V1.1      2026-08-11    echizen_hua      新增明细表 CUX_BAL_JE_LINES_DTL 落库（同事务，供核对）
      V1.2      2026-08-11    echizen_hua      留空展开：ALL缓存+逐公司缓存刷新
      V1.3      2026-08-19    echizen_hua      科目范围过滤：ALPHA_GL_ACC 值集第一字段必须为 Y
      V1.4      2026-08-24    echizen_hua      原币金额都为0逻辑调整：原币借贷(ENTERED_DR/ENTERED_CR)均为0时，currencyCode取对应账套本位币(GL_LEDGERS.CURRENCY_CODE)，enteredDr取accountedDr，enteredCr取accountedCr。
       V1.5      2026-08-24    echizen_hua      借贷金额全为0/NULL过滤：原币与本位币借贷金额均无有效值（全为0/NULL）的无效分录行直接过滤。
     ===============================================================*/

   /*===============================================================
     Program Name:   REFRESH_CACHE
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   重算并刷新指定期间+公司的余额分录缓存
     Parameters  :
               in     P_PERIOD_NAME    -- 会计期间（必填，精确匹配）
               in     P_COMPANY_CODE   -- 公司编码（科目段1，可选；为空=ALL全量+逐公司展开刷新）
               in     P_MODE           -- 来源：REQUEST=并发请求 / ONLINE=在线回源
     Return      :   无
     Description :   原子替换：旧行标 O -> 重算 -> 删旧行释放唯一键 -> 插入新 C 行 -> COMMIT。
                    重算异常 ROLLBACK，旧 C 行自动恢复，输出永不缺数据。
                      并发保护：30 分钟内已有 RUNNING 刷新则跳过，建议并发程序单实例运行。
                     V1.1 刷新同时把报文明细按列写入 CUX_BAL_JE_LINES_DTL（同事务），供数据核对。
                     V1.2 留空展开：公司为空刷新 ALL 全量缓存后，按取数公司集合
                     逐公司各刷一条缓存（仅 REQUEST 模式，逐公司错误隔离）。
                     V1.3 科目范围过滤：仅取 ALPHA_GL_ACC 值集第一字段为 Y 的科目。
       Update History
       Version    Date         Name             Description
       --------  ----------   ---------------   --------------------
       V1.0      2026-08-10    echizen_hua      Creation
      V1.1      2026-08-11    echizen_hua      新增明细表 CUX_BAL_JE_LINES_DTL 同事务落库
      V1.2      2026-08-11    echizen_hua      留空展开：ALL缓存+逐公司缓存刷新
      V1.3      2026-08-19    echizen_hua      科目范围过滤：ALPHA_GL_ACC 值集第一字段必须为 Y
      V1.4      2026-08-24    echizen_hua      原币金额都为0逻辑调整：原币借贷(ENTERED_DR/ENTERED_CR)均为0时，currencyCode取对应账套本位币(GL_LEDGERS.CURRENCY_CODE)，enteredDr取accountedDr，enteredCr取accountedCr。
     ===============================================================*/
    PROCEDURE REFRESH_CACHE(P_PERIOD_NAME  IN VARCHAR2,
                           P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                           P_MODE         IN VARCHAR2 DEFAULT 'REQUEST');

   /*===============================================================
     Program Name:   REFRESH_CACHE_CP
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   并发程序 CUXBALJECACHEREFRESH 标准入口
     Parameters  :
               out    P_ERRBUF         -- 标准并发程序错误缓冲
               out    P_RETCODE        -- 标准并发程序返回码 0=成功 2=失败
               in     P_PERIOD_NAME    -- 会计期间（必填，精确匹配）
               in     P_COMPANY_CODE   -- 公司编码（科目段1，可选，为空=ALL全量+逐公司展开刷新）
               in     P_MODE           -- 来源：REQUEST=并发请求
     Return      :   无
     Description :   EBS FNDLIBR 调用 PL/SQL 并发程序时固定传 ERRBUF/RETCODE
                    + SRS 参数（2+N），本入口补齐标准签名后转调 REFRESH_CACHE。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-10    echizen_hua      Creation
     V1.2      2026-08-11    echizen_hua      公司编码为空语义：ALL全量+逐公司展开刷新
   ===============================================================*/
   PROCEDURE REFRESH_CACHE_CP(P_ERRBUF        OUT VARCHAR2,
                              P_RETCODE       OUT VARCHAR2,
                              P_PERIOD_NAME   IN  VARCHAR2,
                              P_COMPANY_CODE  IN  VARCHAR2 DEFAULT NULL,
                              P_MODE          IN  VARCHAR2 DEFAULT 'REQUEST');

   /*===============================================================
     Program Name:   PURGE_EXPIRED_CACHE
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   清理过期缓存数据
     Parameters  :
               in     P_KEEP_DAYS      -- 保留天数，默认7天
     Return      :   无
     Description :   删除 STATUS='O'（刷新残留）以及 LAST_UPDATE_DATE 早于
                    当前时间-P_KEEP_DAYS 的缓存行，防止缓存表无限增长。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-10    echizen_hua      Creation
   ===============================================================*/
   PROCEDURE PURGE_EXPIRED_CACHE(P_KEEP_DAYS IN NUMBER DEFAULT 7);

END CUX_PROC_BAL_JE_LINES_CACHE_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROC_BAL_JE_LINES_CACHE_PKG" IS

   /*===============================================================
     Program Name:   CUX_PROC_BAL_JE_LINES_CACHE_PKG
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   GET_BAL_JE_LINES 余额分录结果缓存刷新包（包体）
     Parameters  :   无
     Return      :   无
     Description :   重算并写入缓存表，逻辑与主包 GET_BAL_JE_LINES 保持一致。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-10    echizen_hua      Creation
   ===============================================================*/

   G_PKG_NAME       CONSTANT VARCHAR2(60) := 'CUX_PROC_BAL_JE_LINES_CACHE_PKG';
   G_FETCH_LIMIT    CONSTANT PLS_INTEGER := 200;
   G_LOG_INTERVAL   CONSTANT PLS_INTEGER := 200;

   /*===============================================================
     Program Name:   REPLACE_LINE_FEED
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   去掉换行符
     Parameters  :
                   in   P_VARCHAR           -- 输入字符串
     Return     :   VARCHAR2               -- 去掉换行符后的字符串
     Description:
                   统一去掉回车和换行，避免日志和返回报文出现多行文本。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   FUNCTION REPLACE_LINE_FEED(P_VARCHAR IN VARCHAR2) RETURN VARCHAR2 IS

      -- 1 开始主流程
   BEGIN

      -- 2 返回处理结果
      RETURN REPLACE(REPLACE(P_VARCHAR, CHR(10), ''), CHR(13), '');
   END REPLACE_LINE_FEED;

   /*===============================================================
     Program Name:   ESCAPE_JSON_TEXT
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   JSON 特殊字符转义
     Parameters  :
                   in   P_TEXT              -- 原始文本
     Return     :   VARCHAR2               -- 可安全放入 JSON 字符串的文本
     Description:
                   统一处理反斜杠、双引号、TAB、回车换行，避免拼接出的 JSON 非法。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   FUNCTION ESCAPE_JSON_TEXT(P_TEXT IN VARCHAR2) RETURN VARCHAR2 IS

      -- 1 开始主流程
   BEGIN

      -- 2 返回处理结果
      RETURN REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(NVL(P_TEXT, ''), '\', '\\'), '"', '\"'),
                                     CHR(9),
                                     '\t'),
                             CHR(10),
                             ''),
                     CHR(13),
                     '');
   END ESCAPE_JSON_TEXT;

   /*===============================================================
     Program Name:   JSON_STRING_OR_NULL
     Author      :   echizen
     Created     :   2026-04-21
     Purpose     :   将文本转换为 JSON 字符串或 null
     Parameters  :
                   in   P_VALUE             -- 原始文本
     Return     :   VARCHAR2               -- JSON 字符串片段
     Description:
                   当输入为空时返回 JSON null，否则返回完成转义并带双引号的 JSON 字符串。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-21    echizen          Creation
   ===============================================================*/
   FUNCTION JSON_STRING_OR_NULL(P_VALUE IN VARCHAR2) RETURN VARCHAR2 IS

      -- 1 开始主流程
   BEGIN

      -- 2 判断当前业务条件
      IF P_VALUE IS NULL THEN

         -- 3 返回处理结果
         RETURN 'null';
      END IF;

      -- 4 序列化非空值
      RETURN '"' || ESCAPE_JSON_TEXT(P_VALUE) || '"';
   END JSON_STRING_OR_NULL;

   /*===============================================================
     Program Name:   JSON_NUMBER_OR_NULL
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   将数值转换为 JSON 数字字面量或 null
     Parameters  :
                   in   P_VALUE             -- 原始数值
     Return     :   VARCHAR2               -- JSON 数字片段
     Description:
                   当输入为空时返回 JSON null，否则返回标准 JSON 数字字面量。
                   Oracle TO_CHAR 对 |值|<1 的数值返回 .31 这类省略前导零的文本，
                   属非法 JSON 数字（费控网关 fastjson 解析报 syntax error），此处补前导零；
                   负数 -.31 补为 -0.31。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-10    echizen_hua      Creation
   ===============================================================*/
   FUNCTION JSON_NUMBER_OR_NULL(P_VALUE IN NUMBER) RETURN VARCHAR2 IS

      -- 局部变量：TO_CHAR 后的数字文本
      L_NUM_TEXT VARCHAR2(100);

      -- 1 开始主流程
   BEGIN

      -- 2 空值返回 JSON null
      IF P_VALUE IS NULL THEN
         RETURN 'null';
      END IF;

      -- 3 数值转文本并去除首尾空格
      L_NUM_TEXT := TRIM(TO_CHAR(P_VALUE));

      -- 4 补前导零：Oracle 对 |值|<1 省略前导零（.31 / -.31），JSON 数字必须带前导零
      IF SUBSTR(L_NUM_TEXT, 1, 1) = '.' THEN
         L_NUM_TEXT := '0' || L_NUM_TEXT;
      ELSIF SUBSTR(L_NUM_TEXT, 1, 2) = '-.' THEN
         L_NUM_TEXT := '-0' || SUBSTR(L_NUM_TEXT, 2);
      END IF;

      -- 5 返回 JSON 数字字面量
      RETURN L_NUM_TEXT;
   END JSON_NUMBER_OR_NULL;

   /*===============================================================
     Program Name:   APPEND_BUFFER
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   批量写入 CLOB 缓冲区
     Parameters  :
                   in out P_TARGET_CLOB     -- 目标 CLOB
                   in out P_BUFFER          -- 文本缓冲区
     Return     :   无
     Description:
                   将 VARCHAR2 缓冲区一次性刷入 CLOB，减少频繁 LOB APPEND 开销。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   PROCEDURE APPEND_BUFFER(P_TARGET_CLOB IN OUT NOCOPY CLOB,
                           P_BUFFER      IN OUT NOCOPY VARCHAR2) IS

      -- 1 开始主流程
   BEGIN

      -- 2 判断当前业务条件并追加缓冲
      IF P_BUFFER IS NOT NULL THEN
         DBMS_LOB.WRITEAPPEND(P_TARGET_CLOB, LENGTH(P_BUFFER), P_BUFFER);
         P_BUFFER := NULL;
      END IF;
   END APPEND_BUFFER;

   /*===============================================================
     Program Name:   REFRESH_CACHE
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   重算并刷新指定期间+公司的余额分录缓存
     Parameters  :
               in     P_PERIOD_NAME    -- 会计期间（必填，精确匹配）
               in     P_COMPANY_CODE   -- 公司编码（科目段1，可选；为空=ALL全量+逐公司展开刷新）
               in     P_MODE           -- 来源：REQUEST=并发请求 / ONLINE=在线回源
     Return      :   无
       Description :   原子替换旧缓存，重算失败自动回滚保留旧数据。
                     V1.1 同步写入明细表 CUX_BAL_JE_LINES_DTL（与缓存行同事务，供数据核对）。
                     V1.2 留空展开：公司为空刷新 ALL 全量缓存并逐公司展开刷新（仅 REQUEST 模式）。
       Update History
       Version    Date         Name             Description
       --------  ----------   ---------------   --------------------
       V1.0      2026-08-10    echizen_hua      Creation
      V1.1      2026-08-11    echizen_hua      新增明细表 CUX_BAL_JE_LINES_DTL 同事务落库
      V1.2      2026-08-11    echizen_hua      留空展开：ALL缓存+逐公司缓存刷新
      V1.4      2026-08-24    echizen_hua      原币金额都为0逻辑调整：原币借贷(ENTERED_DR/ENTERED_CR)均为0时，currencyCode取对应账套本位币(GL_LEDGERS.CURRENCY_CODE)，enteredDr取accountedDr，enteredCr取accountedCr。
     ===============================================================*/
    PROCEDURE REFRESH_CACHE(P_PERIOD_NAME  IN VARCHAR2,
                             P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                           P_MODE         IN VARCHAR2 DEFAULT 'REQUEST') IS

      -- 局部变量
      L_COMPANY_KEY      VARCHAR2(100);
      L_START_TIME       NUMBER;
      L_ELAPSED_SEC      NUMBER;
      L_RUNNING_CNT      NUMBER := 0;
      L_TOTAL_COUNT      PLS_INTEGER := 0;
      L_IS_FIRST_RECORD  BOOLEAN := TRUE;
      L_JSON_BUFFER      VARCHAR2(32767);
      L_LINE_JSON        VARCHAR2(32767);
      L_RETURN_DATA      CLOB;
      L_CACHE_ID         NUMBER;
      L_VERSION_NUMBER   NUMBER := 1;
       L_ERR_MSG          VARCHAR2(4000);

      -- 明细表集合：取数时逐行缓存，分批写入 CUX_BAL_JE_LINES_DTL（数据核对用）
      TYPE T_DTL_TAB IS TABLE OF CUX_BAL_JE_LINES_DTL%ROWTYPE INDEX BY PLS_INTEGER;
      L_DTL_TAB          T_DTL_TAB;
      L_DTL_NO           PLS_INTEGER := 0;

      -- V1.2 留空展开：有效公司过滤（空或字面ALL均视为不限公司，见步骤4.1）
      L_COMPANY_FILTER   VARCHAR2(100);

      -- V1.2 留空展开：公司集合收集（INDEX BY 公司编码自动去重），ALL完成后逐公司刷新
      TYPE T_COMPANY_SET IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(25);
      L_COMPANY_SET      T_COMPANY_SET;
      L_COMPANY_ITER     VARCHAR2(25);
      L_COMPANY_IDX      PLS_INTEGER := 0;
      L_COMPANY_TOTAL    PLS_INTEGER := 0;
      L_COMPANY_FAIL     PLS_INTEGER := 0;

       -- 游标：与主包 CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES 完全一致（红线：禁止改业务逻辑）
      CURSOR CUR_BAL_JE_LINES(I_PERIOD_NAME  VARCHAR2,
                              I_COMPANY_CODE VARCHAR2) IS
         SELECT GCC.CONCATENATED_SEGMENTS,
                GCC.SEGMENT1, -- 账套OU（科目段1）
                GCC.SEGMENT3, -- 科目段（科目段3）
                S1.DESCRIPTION || '.' ||
                S2.DESCRIPTION || '.' ||
                S3.DESCRIPTION || '.' ||
                S4.DESCRIPTION || '.' ||
                S5.DESCRIPTION || '.' ||
                S6.DESCRIPTION || '.' ||
                S7.DESCRIPTION AS CONCATENATED_SEGMENTS_DESC,
                L.CREATED_BY_NAME,
                L.DEFAULT_EFFECTIVE_DATE,
                L.BATCH_NAME,
                L.HEADER_NAME,
                L.HEADER_DESC,
                L.USER_JE_SOURCE_NAME,
                L.STATUS_DESC,
                L.STATUS,
                L.JE_LINE_NUM,
                -- V5.1 原币借贷都为0时取账套本位币
                CASE
                   WHEN NVL(L.ENTERED_DR, 0) = 0 AND NVL(L.ENTERED_CR, 0) = 0 THEN
                    NVL(GL.CURRENCY_CODE, L.CURRENCY_CODE)
                   ELSE
                    L.CURRENCY_CODE
                END AS CURRENCY_CODE,
                L.VOUCHER_NUMBER,
                L.USER_JE_CATEGORY_NAME,
                L.LINE_DESC,
                -- V5.1 原币借贷都为0时取本位币借方金额
                CASE
                   WHEN NVL(L.ENTERED_DR, 0) = 0 AND NVL(L.ENTERED_CR, 0) = 0 THEN
                    L.ACCOUNTED_DR
                   ELSE
                    L.ENTERED_DR
                END AS ENTERED_DR,
                -- V5.1 原币借贷都为0时取本位币贷方金额
                CASE
                   WHEN NVL(L.ENTERED_DR, 0) = 0 AND NVL(L.ENTERED_CR, 0) = 0 THEN
                    L.ACCOUNTED_CR
                   ELSE
                    L.ENTERED_CR
                END AS ENTERED_CR,
                L.ACCOUNTED_DR,
                L.ACCOUNTED_CR,
                L.JE_HEADER_ID,
                L.JE_BATCH_ID,
                L.AE_HEADER_ID,
                L.CODE_COMBINATION_ID,
                L.CHART_OF_ACCOUNTS_ID,
                L.PERIOD_START_DATE,
                L.PERIOD_YEAR,
                L.PERIOD_NUM,
                L.LEDGER_ID,
                L.SUBLEGER_FLAG,
                L.PERIOD_NAME,
                L.JE_SOURCE,
                L.JE_CATEGORY,
                L.SOURCE_ID,
                L.ENTITY_CODE,
                L.ATTRIBUTE4,
                L.CONTEXT,
                L.ATTRIBUTE11,
                L.ATTRIBUTE12,
                L.XLAT.XX_NUMBER AS XLAT_XX_NUMBER,
                L.XLAT.ACCOUNT_NUMBER AS XLAT_ACCOUNT_NUMBER,
                L.XLAT.PARTY_NAME AS XLAT_PARTY_NAME,
                L.XLAT.CREATED_BY_NAME AS XLAT_CREATED_BY_NAME,
                L.XLAT.TXN_DESC AS XLAT_TXN_DESC
           FROM CUX_GL_BAL_JE_LINES_V    L,
                GL_LEDGERS               GL,
                GL_CODE_COMBINATIONS_KFV GCC,
                FND_FLEX_VALUES_VL       S1,
                FND_FLEX_VALUES_VL       S2,
                FND_FLEX_VALUES_VL       S3,
                FND_FLEX_VALUES_VL       S4,
                FND_FLEX_VALUES_VL       S5,
                FND_FLEX_VALUES_VL       S6,
                FND_FLEX_VALUES_VL       S7
          WHERE 1 = 1
            AND L.LEDGER_ID = GL.LEDGER_ID(+)
            AND L.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
            AND S1.FLEX_VALUE_SET_ID(+) = 1015871
            AND S1.FLEX_VALUE(+) = GCC.SEGMENT1
            AND S2.FLEX_VALUE_SET_ID(+) = 1015872
            AND S2.FLEX_VALUE(+) = GCC.SEGMENT2
            AND S3.FLEX_VALUE_SET_ID(+) = 1015873
            AND S3.FLEX_VALUE(+) = GCC.SEGMENT3
            AND S4.FLEX_VALUE_SET_ID(+) = 1016139
            AND S4.FLEX_VALUE(+) = GCC.SEGMENT4
            AND S5.FLEX_VALUE_SET_ID(+) = 1015877
            AND S5.FLEX_VALUE(+) = GCC.SEGMENT5
            AND S6.FLEX_VALUE_SET_ID(+) = 1015878
            AND S6.FLEX_VALUE(+) = GCC.SEGMENT6
            AND S7.FLEX_VALUE_SET_ID(+) = 1016141
            AND S7.FLEX_VALUE(+) = GCC.SEGMENT7
            -- V1.4 期间精确过滤：只返回指定会计期
            AND L.PERIOD_NAME = I_PERIOD_NAME
            -- V1.1 可选公司过滤：公司编码为空时按期间返回全部公司分录
            AND (I_COMPANY_CODE IS NULL OR GCC.SEGMENT1 = I_COMPANY_CODE)
            -- V1.3 仅返回已过账日记账行（STATUS = 'P'）
            AND L.STATUS = 'P'
            -- V1.3 科目范围过滤修复：仅取 ALPHA_GL_ACC 值集第一字段为 Y 的科目
            AND SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES, 1, 1) = 'Y'
            -- V1.6 排除费控系统(HEC)创建的AP发票凭证
            AND (L.ENTITY_CODE IS NULL
                 OR L.ENTITY_CODE <> 'AP_INVOICES'
                 OR NOT EXISTS (SELECT 1
                                      FROM AP_INVOICES_ALL AI
                                     WHERE AI.INVOICE_ID = L.SOURCE_ID
                                       AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
            -- V1.7/V1.8 排除费控发票产生的AP付款凭证（NULL-safe 正向写法）
            AND (L.ENTITY_CODE IS NULL
                 OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                 OR NOT EXISTS (SELECT 1
                            FROM AP_INVOICE_PAYMENTS_ALL AIP,
                               AP_INVOICES_ALL         AI
                           WHERE AIP.CHECK_ID  = L.SOURCE_ID
                           AND AI.INVOICE_ID = AIP.INVOICE_ID
                           AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
            -- V1.7 排除费控GL直连日记账（来源名固定'费控导入'）
            AND (L.USER_JE_SOURCE_NAME IS NULL
                 OR L.USER_JE_SOURCE_NAME <> '费控导入')
            -- V1.5 过滤金额全为0或NULL的无效分录行：原币与本位币借贷金额均无有效值（全为0/NULL）的行直接过滤
            AND (NVL(L.ENTERED_DR, 0) <> 0 OR NVL(L.ENTERED_CR, 0) <> 0
                 OR NVL(L.ACCOUNTED_DR, 0) <> 0 OR NVL(L.ACCOUNTED_CR, 0) <> 0);
      TYPE T_BAL_JE_LINES_TAB IS TABLE OF CUR_BAL_JE_LINES%ROWTYPE INDEX BY PLS_INTEGER;
      L_BAL_JE_LINES_TAB T_BAL_JE_LINES_TAB;

   -- 1 开始主流程
   BEGIN
      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 开始处理, 期间=' ||
                                NVL(P_PERIOD_NAME, 'NULL') || ', 公司编码=' ||
                                NVL(P_COMPANY_CODE, '未指定') || ', 模式=' || P_MODE);

      -- 3 必填参数校验
      IF P_PERIOD_NAME IS NULL THEN
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 期间不能为空');
         RAISE_APPLICATION_ERROR(-20001, '期间不能为空');
      END IF;

      -- 4 缓存键统一：公司编码为空 -> 'ALL'（唯一索引中 NULL 不参与唯一约束，用 ALL 表示不限公司）
      L_COMPANY_KEY := NVL(TRIM(P_COMPANY_CODE), 'ALL');

      -- 4.1 V1.2 有效公司过滤：入参为空或字面'ALL'（ONLINE未命中自动提交传缓存键）均视为不限公司
      L_COMPANY_FILTER := NULLIF(TRIM(NVL(P_COMPANY_CODE, 'ALL')), 'ALL');

      -- 5 并发保护：30 分钟内已有真实刷新进行中（旧行已标 O）则跳过；
      --   P 占位行(在线未命中预约)是当前请求自己的任务，不参与互斥
      SELECT COUNT(*)
        INTO L_RUNNING_CNT
        FROM CUX_BAL_JE_LINES_CACHE
       WHERE PERIOD_NAME = P_PERIOD_NAME
         AND COMPANY_CODE = L_COMPANY_KEY
         AND STATUS = 'O'
         AND REFRESH_STATUS = 'RUNNING'
         AND REFRESH_START_DATE >= SYSDATE - 30 / 1440;

      -- 6 判断是否已有刷新进行中
      IF L_RUNNING_CNT > 0 THEN
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 已有刷新进行中，跳过本次刷新');
         RETURN;
      END IF;

      -- 7 旧行标 O（释放唯一键，标记待替换；重算失败 ROLLBACK 后自动恢复）
      UPDATE CUX_BAL_JE_LINES_CACHE
         SET STATUS            = 'O',
             REFRESH_STATUS    = 'RUNNING',
             REFRESH_START_DATE = SYSDATE,
             REFRESH_REQUEST_ID = FND_GLOBAL.CONC_REQUEST_ID
       WHERE PERIOD_NAME = P_PERIOD_NAME
         AND COMPANY_CODE = L_COMPANY_KEY;

       -- 8 记录重算开始时间
       L_START_TIME := DBMS_UTILITY.GET_TIME;

      -- 8.1 预生成缓存ID（原步骤28前移：明细表分批落库时需引用 CACHE_ID）
      SELECT CUX_BAL_JE_LINES_CACHE_S.NEXTVAL INTO L_CACHE_ID FROM DUAL;

      -- 8.2 删除同键旧明细行（与缓存行同事务，失败 ROLLBACK 自动恢复；明细表无唯一键可先删）
      DELETE FROM CUX_BAL_JE_LINES_DTL
       WHERE PERIOD_NAME = P_PERIOD_NAME
         AND COMPANY_CODE = L_COMPANY_KEY;

       -- 9 创建返回数据临时 CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_DATA, TRUE);

      -- 10 写入 JSON 数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_DATA, 1, '[');

      -- 11 按期间+有效公司过滤打开游标（L_COMPANY_FILTER：NULL=不限公司，已在步骤4.1归一化）
      OPEN CUR_BAL_JE_LINES(P_PERIOD_NAME, L_COMPANY_FILTER);

      -- 12 循环处理业务数据
      LOOP

         -- 13 批量读取游标数据
         FETCH CUR_BAL_JE_LINES BULK COLLECT
            INTO L_BAL_JE_LINES_TAB LIMIT G_FETCH_LIMIT;

         -- 14 无数据时退出循环
         EXIT WHEN L_BAL_JE_LINES_TAB.COUNT = 0;

         -- 15 逐条处理当前批次记录
         FOR I IN 1 .. L_BAL_JE_LINES_TAB.COUNT
         LOOP

            -- 16 清空当前 JSON 缓冲
            L_JSON_BUFFER := NULL;

            -- 17 控制 JSON 数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 18 设置 JSON 输出缓冲
               L_JSON_BUFFER := ',';
            END IF;

            -- 19 拼装当前记录 JSON 对象（与主包 GET_BAL_JE_LINES 逐字段一致）
            L_LINE_JSON := '{' || '"concatenatedSegments":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).CONCATENATED_SEGMENTS) ||
                           ',"concatenatedSegmentsDesc":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).CONCATENATED_SEGMENTS_DESC) ||
                           ',"ou":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).SEGMENT1) ||
                           ',"accountSegment":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).SEGMENT3) ||
                           ',"createdByName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).CREATED_BY_NAME) ||
                           ',"defaultEffectiveDate":' ||
                           JSON_STRING_OR_NULL(TO_CHAR(L_BAL_JE_LINES_TAB(I).DEFAULT_EFFECTIVE_DATE, 'YYYY-MM-DD')) ||
                           ',"batchName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).BATCH_NAME) ||
                           ',"headerName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).HEADER_NAME) ||
                           ',"headerDesc":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).HEADER_DESC) ||
                           ',"userJeSourceName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).USER_JE_SOURCE_NAME) ||
                           ',"statusDesc":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).STATUS_DESC) ||
                           ',"status":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).STATUS) ||
                           ',"jeLineNum":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).JE_LINE_NUM), 'null') ||
                           ',"currencyCode":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).CURRENCY_CODE) ||
                           ',"voucherNumber":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).VOUCHER_NUMBER) ||
                           ',"userJeCategoryName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).USER_JE_CATEGORY_NAME) ||
                           ',"lineDesc":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).LINE_DESC) ||
                           ',"enteredDr":' ||
                             JSON_NUMBER_OR_NULL(L_BAL_JE_LINES_TAB(I).ENTERED_DR) ||
                           ',"enteredCr":' ||
                             JSON_NUMBER_OR_NULL(L_BAL_JE_LINES_TAB(I).ENTERED_CR) ||
                           ',"accountedDr":' ||
                             JSON_NUMBER_OR_NULL(L_BAL_JE_LINES_TAB(I).ACCOUNTED_DR) ||
                           ',"accountedCr":' ||
                             JSON_NUMBER_OR_NULL(L_BAL_JE_LINES_TAB(I).ACCOUNTED_CR) ||
                           ',"jeHeaderId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).JE_HEADER_ID), 'null') ||
                           ',"jeBatchId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).JE_BATCH_ID), 'null') ||
                           ',"aeHeaderId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).AE_HEADER_ID), 'null') ||
                           ',"codeCombinationId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).CODE_COMBINATION_ID), 'null') ||
                           ',"chartOfAccountsId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).CHART_OF_ACCOUNTS_ID), 'null') ||
                           ',"periodStartDate":' ||
                           JSON_STRING_OR_NULL(TO_CHAR(L_BAL_JE_LINES_TAB(I).PERIOD_START_DATE, 'YYYY-MM-DD')) ||
                           ',"periodYear":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).PERIOD_YEAR), 'null') ||
                           ',"periodNum":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).PERIOD_NUM), 'null') ||
                           ',"ledgerId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).LEDGER_ID), 'null') ||
                           ',"sublegerFlag":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).SUBLEGER_FLAG) ||
                           ',"periodName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).PERIOD_NAME) ||
                           ',"jeSource":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).JE_SOURCE) ||
                           ',"jeCategory":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).JE_CATEGORY) ||
                           ',"sourceId":' ||
                           NVL(TO_CHAR(L_BAL_JE_LINES_TAB(I).SOURCE_ID), 'null') ||
                           ',"entityCode":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).ENTITY_CODE) ||
                           ',"attribute4":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).ATTRIBUTE4) ||
                           ',"context":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).CONTEXT) ||
                           ',"attribute11":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).ATTRIBUTE11) ||
                           ',"attribute12":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).ATTRIBUTE12) ||
                           ',"xlatXxNumber":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).XLAT_XX_NUMBER) ||
                           ',"xlatAccountNumber":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).XLAT_ACCOUNT_NUMBER) ||
                           ',"xlatPartyName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).XLAT_PARTY_NAME) ||
                           ',"xlatCreatedByName":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).XLAT_CREATED_BY_NAME) ||
                           ',"xlatTxnDesc":' ||
                           JSON_STRING_OR_NULL(L_BAL_JE_LINES_TAB(I).XLAT_TXN_DESC) || '}';

            -- 20 设置 JSON 输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || L_LINE_JSON;

             -- 21 累计处理记录数量
             L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 21.1 当前记录写入明细集合（与 JSON 报文字段逐列一致，落 CUX_BAL_JE_LINES_DTL 供核对）
            L_DTL_NO := L_DTL_NO + 1;
            L_DTL_TAB(L_DTL_NO).CACHE_ID                   := L_CACHE_ID;
            L_DTL_TAB(L_DTL_NO).PERIOD_NAME                := P_PERIOD_NAME;
            L_DTL_TAB(L_DTL_NO).COMPANY_CODE               := L_COMPANY_KEY;
            L_DTL_TAB(L_DTL_NO).DTL_LINE_NO                := L_DTL_NO;
            L_DTL_TAB(L_DTL_NO).CONCATENATED_SEGMENTS      := L_BAL_JE_LINES_TAB(I).CONCATENATED_SEGMENTS;
            L_DTL_TAB(L_DTL_NO).CONCATENATED_SEGMENTS_DESC := L_BAL_JE_LINES_TAB(I).CONCATENATED_SEGMENTS_DESC;
            L_DTL_TAB(L_DTL_NO).OU                         := L_BAL_JE_LINES_TAB(I).SEGMENT1;
            L_DTL_TAB(L_DTL_NO).ACCOUNT_SEGMENT            := L_BAL_JE_LINES_TAB(I).SEGMENT3;
            L_DTL_TAB(L_DTL_NO).CREATED_BY_NAME            := L_BAL_JE_LINES_TAB(I).CREATED_BY_NAME;
            L_DTL_TAB(L_DTL_NO).DEFAULT_EFFECTIVE_DATE     := L_BAL_JE_LINES_TAB(I).DEFAULT_EFFECTIVE_DATE;
            L_DTL_TAB(L_DTL_NO).BATCH_NAME                 := L_BAL_JE_LINES_TAB(I).BATCH_NAME;
            L_DTL_TAB(L_DTL_NO).HEADER_NAME                := L_BAL_JE_LINES_TAB(I).HEADER_NAME;
            L_DTL_TAB(L_DTL_NO).HEADER_DESC                := L_BAL_JE_LINES_TAB(I).HEADER_DESC;
            L_DTL_TAB(L_DTL_NO).USER_JE_SOURCE_NAME        := L_BAL_JE_LINES_TAB(I).USER_JE_SOURCE_NAME;
            L_DTL_TAB(L_DTL_NO).STATUS_DESC                := L_BAL_JE_LINES_TAB(I).STATUS_DESC;
            L_DTL_TAB(L_DTL_NO).STATUS                     := L_BAL_JE_LINES_TAB(I).STATUS;
            L_DTL_TAB(L_DTL_NO).JE_LINE_NUM                := L_BAL_JE_LINES_TAB(I).JE_LINE_NUM;
            L_DTL_TAB(L_DTL_NO).CURRENCY_CODE              := L_BAL_JE_LINES_TAB(I).CURRENCY_CODE;
            L_DTL_TAB(L_DTL_NO).VOUCHER_NUMBER             := L_BAL_JE_LINES_TAB(I).VOUCHER_NUMBER;
            L_DTL_TAB(L_DTL_NO).USER_JE_CATEGORY_NAME      := L_BAL_JE_LINES_TAB(I).USER_JE_CATEGORY_NAME;
            L_DTL_TAB(L_DTL_NO).LINE_DESC                  := L_BAL_JE_LINES_TAB(I).LINE_DESC;
            L_DTL_TAB(L_DTL_NO).ENTERED_DR                 := L_BAL_JE_LINES_TAB(I).ENTERED_DR;
            L_DTL_TAB(L_DTL_NO).ENTERED_CR                 := L_BAL_JE_LINES_TAB(I).ENTERED_CR;
            L_DTL_TAB(L_DTL_NO).ACCOUNTED_DR               := L_BAL_JE_LINES_TAB(I).ACCOUNTED_DR;
            L_DTL_TAB(L_DTL_NO).ACCOUNTED_CR               := L_BAL_JE_LINES_TAB(I).ACCOUNTED_CR;
            L_DTL_TAB(L_DTL_NO).JE_HEADER_ID               := L_BAL_JE_LINES_TAB(I).JE_HEADER_ID;
            L_DTL_TAB(L_DTL_NO).JE_BATCH_ID                := L_BAL_JE_LINES_TAB(I).JE_BATCH_ID;
            L_DTL_TAB(L_DTL_NO).AE_HEADER_ID               := L_BAL_JE_LINES_TAB(I).AE_HEADER_ID;
            L_DTL_TAB(L_DTL_NO).CODE_COMBINATION_ID        := L_BAL_JE_LINES_TAB(I).CODE_COMBINATION_ID;
            L_DTL_TAB(L_DTL_NO).CHART_OF_ACCOUNTS_ID       := L_BAL_JE_LINES_TAB(I).CHART_OF_ACCOUNTS_ID;
            L_DTL_TAB(L_DTL_NO).PERIOD_START_DATE          := L_BAL_JE_LINES_TAB(I).PERIOD_START_DATE;
            L_DTL_TAB(L_DTL_NO).PERIOD_YEAR                := L_BAL_JE_LINES_TAB(I).PERIOD_YEAR;
            L_DTL_TAB(L_DTL_NO).PERIOD_NUM                 := L_BAL_JE_LINES_TAB(I).PERIOD_NUM;
            L_DTL_TAB(L_DTL_NO).LEDGER_ID                  := L_BAL_JE_LINES_TAB(I).LEDGER_ID;
            L_DTL_TAB(L_DTL_NO).SUBLEGER_FLAG              := L_BAL_JE_LINES_TAB(I).SUBLEGER_FLAG;
            L_DTL_TAB(L_DTL_NO).JE_SOURCE                  := L_BAL_JE_LINES_TAB(I).JE_SOURCE;
            L_DTL_TAB(L_DTL_NO).JE_CATEGORY                := L_BAL_JE_LINES_TAB(I).JE_CATEGORY;
            L_DTL_TAB(L_DTL_NO).SOURCE_ID                  := L_BAL_JE_LINES_TAB(I).SOURCE_ID;
            L_DTL_TAB(L_DTL_NO).ENTITY_CODE                := L_BAL_JE_LINES_TAB(I).ENTITY_CODE;
            L_DTL_TAB(L_DTL_NO).DFF_ATTRIBUTE4             := L_BAL_JE_LINES_TAB(I).ATTRIBUTE4;
            L_DTL_TAB(L_DTL_NO).DFF_CONTEXT                := L_BAL_JE_LINES_TAB(I).CONTEXT;
            L_DTL_TAB(L_DTL_NO).DFF_ATTRIBUTE11            := L_BAL_JE_LINES_TAB(I).ATTRIBUTE11;
            L_DTL_TAB(L_DTL_NO).DFF_ATTRIBUTE12            := L_BAL_JE_LINES_TAB(I).ATTRIBUTE12;
            L_DTL_TAB(L_DTL_NO).XLAT_XX_NUMBER             := L_BAL_JE_LINES_TAB(I).XLAT_XX_NUMBER;
            L_DTL_TAB(L_DTL_NO).XLAT_ACCOUNT_NUMBER        := L_BAL_JE_LINES_TAB(I).XLAT_ACCOUNT_NUMBER;
            L_DTL_TAB(L_DTL_NO).XLAT_PARTY_NAME            := L_BAL_JE_LINES_TAB(I).XLAT_PARTY_NAME;
            L_DTL_TAB(L_DTL_NO).XLAT_CREATED_BY_NAME       := L_BAL_JE_LINES_TAB(I).XLAT_CREATED_BY_NAME;
            L_DTL_TAB(L_DTL_NO).XLAT_TXN_DESC              := L_BAL_JE_LINES_TAB(I).XLAT_TXN_DESC;
            L_DTL_TAB(L_DTL_NO).CREATION_DATE              := SYSDATE;
            L_DTL_TAB(L_DTL_NO).CREATED_BY                 := FND_GLOBAL.USER_ID;
            L_DTL_TAB(L_DTL_NO).LAST_UPDATED_BY            := FND_GLOBAL.USER_ID;
            L_DTL_TAB(L_DTL_NO).LAST_UPDATE_DATE           := SYSDATE;

            -- 21.2 V1.2 留空展开公司集合收集：不限公司且公司段非空时登记（INDEX BY 自动去重）
            IF L_COMPANY_FILTER IS NULL AND
               TRIM(L_BAL_JE_LINES_TAB(I).SEGMENT1) IS NOT NULL THEN
               L_COMPANY_SET(TRIM(L_BAL_JE_LINES_TAB(I).SEGMENT1)) := 1;
            END IF;
             -- 22 写入 JSON 缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_DATA, P_BUFFER => L_JSON_BUFFER);

            -- 23 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 24 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条分录明细记录');
            END IF;
           END LOOP;

          -- 24.1 当前批明细批量写入 CUX_BAL_JE_LINES_DTL（与缓存行同事务，数据核对用）
          FORALL I IN INDICES OF L_DTL_TAB
             INSERT INTO CUX_BAL_JE_LINES_DTL
                (CACHE_ID, PERIOD_NAME, COMPANY_CODE, DTL_LINE_NO,
                 CONCATENATED_SEGMENTS, CONCATENATED_SEGMENTS_DESC, OU, ACCOUNT_SEGMENT,
                 CREATED_BY_NAME, DEFAULT_EFFECTIVE_DATE, BATCH_NAME, HEADER_NAME, HEADER_DESC,
                 USER_JE_SOURCE_NAME, STATUS_DESC, STATUS, JE_LINE_NUM, CURRENCY_CODE,
                 VOUCHER_NUMBER, USER_JE_CATEGORY_NAME, LINE_DESC,
                 ENTERED_DR, ENTERED_CR, ACCOUNTED_DR, ACCOUNTED_CR,
                 JE_HEADER_ID, JE_BATCH_ID, AE_HEADER_ID, CODE_COMBINATION_ID, CHART_OF_ACCOUNTS_ID,
                 PERIOD_START_DATE, PERIOD_YEAR, PERIOD_NUM, LEDGER_ID, SUBLEGER_FLAG,
                 JE_SOURCE, JE_CATEGORY, SOURCE_ID, ENTITY_CODE,
                 DFF_ATTRIBUTE4, DFF_CONTEXT, DFF_ATTRIBUTE11, DFF_ATTRIBUTE12,
                 XLAT_XX_NUMBER, XLAT_ACCOUNT_NUMBER, XLAT_PARTY_NAME, XLAT_CREATED_BY_NAME, XLAT_TXN_DESC,
                 CREATION_DATE, CREATED_BY, LAST_UPDATED_BY, LAST_UPDATE_DATE)
             VALUES
                (L_DTL_TAB(I).CACHE_ID, L_DTL_TAB(I).PERIOD_NAME, L_DTL_TAB(I).COMPANY_CODE, L_DTL_TAB(I).DTL_LINE_NO,
                 L_DTL_TAB(I).CONCATENATED_SEGMENTS, L_DTL_TAB(I).CONCATENATED_SEGMENTS_DESC, L_DTL_TAB(I).OU, L_DTL_TAB(I).ACCOUNT_SEGMENT,
                 L_DTL_TAB(I).CREATED_BY_NAME, L_DTL_TAB(I).DEFAULT_EFFECTIVE_DATE, L_DTL_TAB(I).BATCH_NAME, L_DTL_TAB(I).HEADER_NAME, L_DTL_TAB(I).HEADER_DESC,
                 L_DTL_TAB(I).USER_JE_SOURCE_NAME, L_DTL_TAB(I).STATUS_DESC, L_DTL_TAB(I).STATUS, L_DTL_TAB(I).JE_LINE_NUM, L_DTL_TAB(I).CURRENCY_CODE,
                 L_DTL_TAB(I).VOUCHER_NUMBER, L_DTL_TAB(I).USER_JE_CATEGORY_NAME, L_DTL_TAB(I).LINE_DESC,
                 L_DTL_TAB(I).ENTERED_DR, L_DTL_TAB(I).ENTERED_CR, L_DTL_TAB(I).ACCOUNTED_DR, L_DTL_TAB(I).ACCOUNTED_CR,
                 L_DTL_TAB(I).JE_HEADER_ID, L_DTL_TAB(I).JE_BATCH_ID, L_DTL_TAB(I).AE_HEADER_ID, L_DTL_TAB(I).CODE_COMBINATION_ID, L_DTL_TAB(I).CHART_OF_ACCOUNTS_ID,
                 L_DTL_TAB(I).PERIOD_START_DATE, L_DTL_TAB(I).PERIOD_YEAR, L_DTL_TAB(I).PERIOD_NUM, L_DTL_TAB(I).LEDGER_ID, L_DTL_TAB(I).SUBLEGER_FLAG,
                 L_DTL_TAB(I).JE_SOURCE, L_DTL_TAB(I).JE_CATEGORY, L_DTL_TAB(I).SOURCE_ID, L_DTL_TAB(I).ENTITY_CODE,
                 L_DTL_TAB(I).DFF_ATTRIBUTE4, L_DTL_TAB(I).DFF_CONTEXT, L_DTL_TAB(I).DFF_ATTRIBUTE11, L_DTL_TAB(I).DFF_ATTRIBUTE12,
                 L_DTL_TAB(I).XLAT_XX_NUMBER, L_DTL_TAB(I).XLAT_ACCOUNT_NUMBER, L_DTL_TAB(I).XLAT_PARTY_NAME, L_DTL_TAB(I).XLAT_CREATED_BY_NAME, L_DTL_TAB(I).XLAT_TXN_DESC,
                 L_DTL_TAB(I).CREATION_DATE, L_DTL_TAB(I).CREATED_BY, L_DTL_TAB(I).LAST_UPDATED_BY, L_DTL_TAB(I).LAST_UPDATE_DATE);

          -- 24.2 清空当前批明细集合（行号计数器 L_DTL_NO 保留全局递增）
          L_DTL_TAB.DELETE;
        END LOOP;

        -- 25 关闭业务数据游标
      CLOSE CUR_BAL_JE_LINES;

      -- 26 写入 JSON 数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_DATA, 1, ']');

      -- 27 计算重算耗时（秒）
      L_ELAPSED_SEC := ROUND((DBMS_UTILITY.GET_TIME - L_START_TIME) / 100, 2);

      -- 28 CACHE_ID 已在步骤 8.1 预生成（明细表分批落库需引用），此处不再取序列

      -- 29 版本号递增：取该键最大版本+1
      SELECT NVL(MAX(VERSION_NUMBER), 0) + 1
        INTO L_VERSION_NUMBER
        FROM CUX_BAL_JE_LINES_CACHE
       WHERE PERIOD_NAME = P_PERIOD_NAME
         AND COMPANY_CODE = L_COMPANY_KEY;
      -- 30 删除旧 P/O 行释放唯一键（原子替换前提；失败整体回滚，旧 C 行自动恢复）
      DELETE FROM CUX_BAL_JE_LINES_CACHE
       WHERE PERIOD_NAME = P_PERIOD_NAME
         AND COMPANY_CODE = L_COMPANY_KEY;

      -- 31 插入新 C 行（当前有效缓存）
      INSERT INTO CUX_BAL_JE_LINES_CACHE
        (CACHE_ID,
         PERIOD_NAME,
         COMPANY_CODE,
         RET_DATA,
         RECORD_COUNT,
         STATUS,
         VERSION_NUMBER,
         GENERATED_BY,
         REFRESH_START_DATE,
         REFRESH_END_DATE,
         REFRESH_STATUS,
         REFRESH_MESSAGE,
         REFRESH_REQUEST_ID,
         CREATION_DATE,
         CREATED_BY,
         LAST_UPDATED_BY,
         LAST_UPDATE_DATE)
      VALUES
        (L_CACHE_ID,
         P_PERIOD_NAME,
         L_COMPANY_KEY,
         L_RETURN_DATA,
         L_TOTAL_COUNT,
         'C',
         L_VERSION_NUMBER,
         P_MODE,
         SYSDATE,
         SYSDATE,
         'SUCCESS',
         '重算完成, 耗时=' || L_ELAPSED_SEC || '秒, 条数=' || L_TOTAL_COUNT,
         FND_GLOBAL.CONC_REQUEST_ID,
         SYSDATE,
         FND_GLOBAL.USER_ID,
         FND_GLOBAL.USER_ID,
         SYSDATE);

      -- 32 删除旧 O 行（兜底清理，通常已在步骤30清除）
      DELETE FROM CUX_BAL_JE_LINES_CACHE
       WHERE PERIOD_NAME = P_PERIOD_NAME
         AND COMPANY_CODE = L_COMPANY_KEY
         AND STATUS = 'O';

      -- 33 一次性提交，缓存对外生效
      COMMIT;

      -- 34 记录处理节点日志
       CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 刷新完成, 期间=' ||
                                 P_PERIOD_NAME || ', 公司编码=' || L_COMPANY_KEY ||
                                 ', 条数=' || L_TOTAL_COUNT || ', 耗时=' ||
                                 L_ELAPSED_SEC || '秒');
      -- 34.1 记录明细表落库结果日志（明细行数与报文条数一致）
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 明细表已写入, 期间=' ||
                                P_PERIOD_NAME || ', 公司编码=' || L_COMPANY_KEY ||
                                ', 明细行数=' || L_TOTAL_COUNT);

      -- 34.2 V1.2 留空展开：ALL 全量缓存刷新完成后，逐公司各刷一条缓存
      --   仅 REQUEST 模式展开；ONLINE 未命中自动提交只补当前键，避免拖长接口链路
      IF L_COMPANY_FILTER IS NULL AND P_MODE = 'REQUEST' THEN
         L_COMPANY_TOTAL := L_COMPANY_SET.COUNT;

         -- 34.2.1 记录展开开始日志（公司集合来自步骤21.2取数收集）
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 留空展开开始, 期间=' ||
                                   P_PERIOD_NAME || ', 公司数=' || L_COMPANY_TOTAL);

         L_COMPANY_ITER := L_COMPANY_SET.FIRST;
         WHILE L_COMPANY_ITER IS NOT NULL
         LOOP
            L_COMPANY_IDX := L_COMPANY_IDX + 1;

            -- 34.2.2 逐公司刷新错误隔离：单公司失败仅回滚该公司变更，不影响 ALL 与其他公司
            BEGIN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 留空展开刷新 (' ||
                                         L_COMPANY_IDX || '/' || L_COMPANY_TOTAL ||
                                         '), 公司=' || L_COMPANY_ITER);
               REFRESH_CACHE(P_PERIOD_NAME  => P_PERIOD_NAME,
                             P_COMPANY_CODE => L_COMPANY_ITER,
                             P_MODE         => P_MODE);
            EXCEPTION
               WHEN OTHERS THEN
                  -- 34.2.3 单公司刷新失败：记录失败数与错误，继续下一公司
                  L_COMPANY_FAIL := L_COMPANY_FAIL + 1;
                  CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 留空展开刷新失败, 公司=' ||
                                            L_COMPANY_ITER || ', 错误=' ||
                                            REPLACE_LINE_FEED(SUBSTR(SQLERRM, 1, 2000)));
            END;

            -- 34.2.4 移至下一公司
            L_COMPANY_ITER := L_COMPANY_SET.NEXT(L_COMPANY_ITER);
         END LOOP;

         -- 34.2.5 记录展开完成汇总日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 留空展开完成, 期间=' ||
                                   P_PERIOD_NAME || ', 公司数=' || L_COMPANY_TOTAL ||
                                   ', 失败公司数=' || L_COMPANY_FAIL);
      END IF;

    -- 34 进入异常处理流程
   EXCEPTION
      WHEN OTHERS THEN

         -- 35 回滚本次刷新（旧 C 行自动恢复，输出永不缺数据）
         ROLLBACK;

         -- 36 组装错误信息
         L_ERR_MSG := SUBSTR(SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);

         -- 37 记录失败状态（回滚后占位/旧行仍为 RUNNING，只标记 RUNNING 行，避免误标有效缓存）
         BEGIN
            UPDATE CUX_BAL_JE_LINES_CACHE
               SET REFRESH_STATUS    = 'FAILED',
                   REFRESH_MESSAGE   = L_ERR_MSG,
                   REFRESH_END_DATE  = SYSDATE,
                   REFRESH_REQUEST_ID = FND_GLOBAL.CONC_REQUEST_ID
             WHERE PERIOD_NAME = P_PERIOD_NAME
               AND COMPANY_CODE = L_COMPANY_KEY
               AND REFRESH_STATUS = 'RUNNING';
            COMMIT;
         EXCEPTION
            WHEN OTHERS THEN
               NULL;
         END;

         -- 38 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE 刷新失败, 期间=' ||
                                   NVL(P_PERIOD_NAME, 'NULL') || ', 公司编码=' ||
                                   L_COMPANY_KEY || ', 错误=' || REPLACE_LINE_FEED(L_ERR_MSG));

         -- 39 重新抛出异常
         RAISE;
   END REFRESH_CACHE;

   /*===============================================================
     Program Name:   PURGE_EXPIRED_CACHE
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   清理过期缓存数据
     Parameters  :
               in     P_KEEP_DAYS      -- 保留天数，默认7天
     Return      :   无
      Description :   删除 STATUS='O' 残留行及超期未更新的缓存行。
                     V1.1 同步清理对应明细表 CUX_BAL_JE_LINES_DTL 行（生命周期与缓存一致）。
      Update History
      Version    Date         Name             Description
      --------  ----------   ---------------   --------------------
      V1.0      2026-08-10    echizen_hua      Creation
      V1.1      2026-08-11    echizen_hua      清理缓存时同步清理明细表
    ===============================================================*/
   PROCEDURE PURGE_EXPIRED_CACHE(P_KEEP_DAYS IN NUMBER DEFAULT 7) IS

      -- 局部变量：删除行数
      L_DELETED_CNT NUMBER;

   -- 1 开始主流程
   BEGIN
      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.PURGE_EXPIRED_CACHE 开始清理, 保留天数=' || P_KEEP_DAYS);

      -- 2.1 先删待清理缓存行对应的明细行（必须先于缓存行删除，否则 CACHE_ID 关联丢失）
      DELETE FROM CUX_BAL_JE_LINES_DTL
       WHERE CACHE_ID IN (SELECT CACHE_ID
                            FROM CUX_BAL_JE_LINES_CACHE
                           WHERE STATUS = 'O'
                              OR LAST_UPDATE_DATE < SYSDATE - NVL(P_KEEP_DAYS, 7));

      -- 3 删除 O 状态残留行与超期行
      DELETE FROM CUX_BAL_JE_LINES_CACHE
       WHERE STATUS = 'O'
          OR LAST_UPDATE_DATE < SYSDATE - NVL(P_KEEP_DAYS, 7);

      -- 4 获取删除行数
      L_DELETED_CNT := SQL%ROWCOUNT;

      -- 5 提交清理结果
      COMMIT;

      -- 6 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.PURGE_EXPIRED_CACHE 清理完成, 删除行数=' || L_DELETED_CNT);

   -- 7 进入异常处理流程
   EXCEPTION
      WHEN OTHERS THEN

         -- 8 回滚清理操作
         ROLLBACK;

         -- 9 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.PURGE_EXPIRED_CACHE 清理失败, 错误=' ||
                                   REPLACE_LINE_FEED(SQLERRM));

         -- 10 重新抛出异常
         RAISE;
   END PURGE_EXPIRED_CACHE;

   /*===============================================================
     Program Name:   REFRESH_CACHE_CP
     Author      :   echizen_hua
     Created     :   2026-08-10
     Purpose     :   并发程序 CUXBALJECACHEREFRESH 标准入口
     Parameters  :
               out    P_ERRBUF         -- 标准并发程序错误缓冲
               out    P_RETCODE        -- 标准并发程序返回码 0=成功 2=失败
               in     P_PERIOD_NAME    -- 会计期间（必填，精确匹配）
               in     P_COMPANY_CODE   -- 公司编码（科目段1，可选，为空=ALL全量+逐公司展开刷新）
               in     P_MODE           -- 来源：REQUEST=并发请求
     Return      :   无
     Description :   补齐 FNDLIBR 要求的 ERRBUF/RETCODE 签名后转调 REFRESH_CACHE；
                    异常不外抛，以 P_RETCODE=2 上报，保证并发请求正常收尾。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-10    echizen_hua      Creation
     V1.2      2026-08-11    echizen_hua      公司编码为空语义：ALL全量+逐公司展开刷新
   ===============================================================*/
   PROCEDURE REFRESH_CACHE_CP(P_ERRBUF        OUT VARCHAR2,
                              P_RETCODE       OUT VARCHAR2,
                              P_PERIOD_NAME   IN  VARCHAR2,
                              P_COMPANY_CODE  IN  VARCHAR2 DEFAULT NULL,
                              P_MODE          IN  VARCHAR2 DEFAULT 'REQUEST') IS
   BEGIN

      -- 1 记录并发入口开始日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE_CP 开始, 期间=' ||
                                P_PERIOD_NAME || ', 公司=' ||
                                NVL(P_COMPANY_CODE, '空(ALL+逐公司展开)'));

      -- 2 转调实际刷新逻辑（原子替换旧行、重算、写缓存、更新刷新状态）
      REFRESH_CACHE(P_PERIOD_NAME  => P_PERIOD_NAME,
                    P_COMPANY_CODE => P_COMPANY_CODE,
                    P_MODE         => P_MODE);

      -- 3 成功时回写标准返回码
      P_RETCODE := '0';
      P_ERRBUF  := NULL;

      -- 4 记录并发入口完成日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE_CP 完成, 期间=' ||
                                P_PERIOD_NAME);

   EXCEPTION
      WHEN OTHERS THEN

         -- 5 失败时回写标准返回码与错误信息，不再外抛
         P_RETCODE := '2';
         P_ERRBUF  := REPLACE_LINE_FEED(SUBSTR(SQLERRM, 1, 2000));

         -- 6 记录失败日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.REFRESH_CACHE_CP 失败, 错误=' ||
                                   P_ERRBUF);

   END REFRESH_CACHE_CP;

END CUX_PROC_BAL_JE_LINES_CACHE_PKG;
/
