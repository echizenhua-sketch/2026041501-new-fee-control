CREATE OR REPLACE
PACKAGE CUX_DATABASE_HEC_PKG_V2 IS

   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *===============================================================
   *    Program Name:   CUX_DATABASE_HEC_PKG
   *    Author      :   ECHIZEN
   *    Date        :   2026-04-17
   *    Purpose     :   CUX_ERP对接HEC基础数据
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-04-15    echizen           created
   *     V2.0     2026-04-15    echizen           optimized: JSON construction,
   *                                               CLOB operations, exception handling
   *     V4.0     2026-04-17    echizen           draft: join optimization,
   *                                               chunk fetch, JSON escape, common helpers
   *===============================================================*/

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
   FUNCTION REPLACE_LINE_FEED(P_VARCHAR IN VARCHAR2) RETURN VARCHAR2;

   /*===============================================================
     Program Name:   GET_ENABLED_FLAG
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   计算启用状态
     Parameters  :
                   in   P_START_DATE        -- 启用开始日期
                   in   P_END_DATE          -- 启用结束日期

     Return     :   VARCHAR2               -- Y/N
     Description:
                   根据开始和结束日期统一判断当前记录是否启用。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   FUNCTION GET_ENABLED_FLAG(P_START_DATE IN DATE,
                             P_END_DATE   IN DATE) RETURN VARCHAR2;

   /*===============================================================
     Program Name:   GET_COST_CENTER
     Author      :   ECHIZEN
     Created     :   2026-04-17
     Purpose     :   获取成本中心信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的成本中心数据
                                              JSON数组元素包含字段：
                                              COSTCENTERCODE, NAME, CODE,
                                              PARENTCOSTCENTERITEMCODE, MANAGEREMPLOYEEID,
                                              SETOFBOOKSCODE, ENABLED, PUBLICV2,
                                              ALLTENANT, COMPANYCODES, PRIMARYDEPARTMENT,
                                              CUSTOMFORMVALUES, ISQUERYSUBDIVISION,
                                              COSTCENTERITEMPOSITIONLIST, COMMONCHILD,
                                              PRIMARYCOMPANYCODE, COVERMODE, REMARK

     Description:
                   从档案库表 FND_FLEX_VALUES 查询成本中心信息，
                   根据 LAST_UPDATE_DATE 过滤，分批组装 JSON 返回。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_COST_CENTER(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_BACKUP_SEGMENT
     Author      :   ECHIZEN
     Created     :   2026-04-19
     Purpose     :   获取备用段信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的备用段数据
                                              JSON数组元素包含字段：
                                              COSTCENTERCODE, NAME, CODE,
                                              PARENTCOSTCENTERITEMCODE, MANAGEREMPLOYEEID,
                                              SETOFBOOKSCODE, ENABLED, PUBLICV2,
                                              ALLTENANT, COMPANYCODES, PRIMARYDEPARTMENT,
                                              CUSTOMFORMVALUES, ISQUERYSUBDIVISION,
                                              COSTCENTERITEMPOSITIONLIST, COMMONCHILD,
                                              PRIMARYCOMPANYCODE, COVERMODE, REMARK

     Description:
                   从档案库表 FND_FLEX_VALUES 查询备用段信息，
                   根据 LAST_UPDATE_DATE 过滤，分批组装 JSON 返回。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-19    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_BACKUP_SEGMENT(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_PRODUCT_LINE
     Author      :   ECHIZEN
     Created     :   2026-04-17
     Purpose     :   获取产品线信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的产品线数据
                                              JSON数组元素包含字段：
                                              PRODUCTCODE, NAME, CODE,
                                              PARENTPRODUCTITEMCODE, MANAGEREMPLOYEEID,
                                              SETOFBOOKSCODE, ENABLED, PUBLICV2,
                                              ALLTENANT, COMPANYCODES, PRIMARYDEPARTMENT,
                                              CUSTOMFORMVALUES, ISQUERYSUBDIVISION,
                                              COSTCENTERITEMPOSITIONLIST, COMMONCHILD,
                                              PRIMARYCOMPANYCODE, COVERMODE, REMARK

     Description:
                   从档案库表 FND_FLEX_VALUES 查询产品线信息，
                   根据 LAST_UPDATE_DATE 过滤，分批组装 JSON 返回。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_PRODUCT_LINE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_VENDOR_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-21
     Purpose     :   获取供应商及银行信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的供应商数据
                                              JSON数组元素包含字段：
                                              vendorName, vendorNumber,
                                              updatedVendorNumber,
                                              applicablePersonScope, status,
                                              artificialPerson, taxIdNumber,
                                              contact, contactPhone,
                                              contactMail, fax, address,
                                              notes, bankAccounts

     Description:
                   基于供应商主信息游标和银行信息游标拼装供应商报文，
                   根据 P_OPERATE_DATE 做增量过滤并返回嵌套银行账户数组。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-21    ECHIZEN          Creation
     V1.1      2026-05-20    echizen_hua      供应商类型编码输出前将空格替换为下划线。
   ===============================================================*/
   FUNCTION GET_VENDOR_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_VENDOR_SITE_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-24
     Purpose     :   获取供应商地点层信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的供应商地点层数据
                                              JSON数组元素包含字段：
                                              id, vendorSiteId,
                                              vendorSiteCode, vendorId,
                                              vendorNumber, entityCode,
                                              address, inactiveDate,
                                              status, payCodeComb,
                                              prepayCodeComb, apCodeComb,
                                              phone, emailAddress

     Description:
                   根据供应商、供应商地点、组织和科目组合信息查询供应商地点层数据，
                   并按 P_OPERATE_DATE 做增量过滤返回 JSON 数组。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-24    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_VENDOR_SITE_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_COMPANY_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-23
     Purpose     :   获取公司信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的公司数据
                                              JSON数组元素包含字段：
                                              companyCode, name, legalEntityOID,
                                              countryCode, parentCompanyCode,
                                              isEnabled, startDateActive,
                                              endDateActive, address,
                                              customFormValues,
                                              functionalCurrencyCode,
                                              language, remark

     Description:
                   根据公司编码值集、经营组织和账套币种信息拼装公司报文，
                   并按 P_OPERATE_DATE 做增量过滤返回 JSON 数组。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-23    ECHIZEN          Creation
     V1.1      2026-05-20    echizen_hua      公司名称固定取中文值集说明，避免会话语言为 US 时返回英文名称。
   ===============================================================*/
   FUNCTION GET_COMPANY_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_RATE_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-23
     Purpose     :   获取汇率信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的汇率数据
                                              JSON数组元素包含字段：
                                              baseCurrencyCode,
                                              currencyCode, rate,
                                              applyDate, setOfBooksCode

     Description:
                   根据 GL_DAILY_RATES_V 查询有效企业汇率，
                   按 P_OPERATE_DATE 做增量过滤并返回 JSON 数组。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-23    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_RATE_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_ACCOUNT_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-23
     Purpose     :   获取科目信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的科目数据
                                              JSON数组元素包含字段：
                                              accountSetCode,
                                              accountCode,
                                              accountName,
                                              accountType,
                                              balanceDirection,
                                              reportType,
                                              auxiliaryAccount01,
                                              auxiliaryAccount02,
                                              summaryFlag,
                                              enabled

     Description:
                   根据 ALPHA_GL_ACC 值集和科目类型值列表查询科目信息，
                   并按 P_OPERATE_DATE 做增量过滤返回 JSON 数组。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-23    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_ACCOUNT_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

END CUX_DATABASE_HEC_PKG_V2;
/

CREATE OR REPLACE
PACKAGE BODY CUX_DATABASE_HEC_PKG_V2 IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *===============================================================
   *    Program Name:   CUX_DATABASE_HEC_PKG
   *    Author      :   ECHIZEN
   *    Date        :   2026-04-17
   *    Purpose     :   CUX_ERP对接HEC基础数据
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-04-15    echizen           created
   *     V2.0     2026-04-15    echizen           optimized: JSON construction,
   *                                               CLOB operations, exception handling
   *     V4.0     2026-04-17    echizen           draft: join optimization,
   *                                               chunk fetch, JSON escape, common helpers
   *===============================================================*/

   /* v4.0 2026-04-18 修改说明
   包级常量集中管理默认日期、批量提取上限、缓冲区阈值和日志频率，
   后续调优时只需要收敛修改这一处。 */
   G_PKG_NAME CONSTANT VARCHAR2(30) := 'CUX_DATABASE_HEC_PKG';
   G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DEFAULT_OPERATE_DATE CONSTANT DATE := DATE '1990-01-01';
   G_FETCH_LIMIT          CONSTANT PLS_INTEGER := 200;
   --G_BUFFER_LIMIT         CONSTANT PLS_INTEGER := 28000;
   G_LOG_INTERVAL CONSTANT PLS_INTEGER := 200;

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
   BEGIN
      /* v4.0 2026-04-18 修改说明
      日志表错误信息和返回报文都可能走单行展示，
      这里统一清洗换行，避免下游展示错位。 */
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
   BEGIN
      /* v4.0 2026-04-17 修改说明
      统一处理手工拼接 JSON 时最容易出问题的特殊字符，
      避免双引号、反斜杠和制表符导致返回报文非法。 */
      RETURN REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(NVL(P_TEXT, ''), '\\', '\\\\'), '"', '\\"'),
                                     CHR(9),
                                     '\\t'),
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
                   当输入为空时返回 JSON null，
                   否则返回完成转义并带双引号的 JSON 字符串。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-21    echizen          Creation
   ===============================================================*/
   FUNCTION JSON_STRING_OR_NULL(P_VALUE IN VARCHAR2) RETURN VARCHAR2 IS
   BEGIN
      /* v4.1 2026-04-21 修改说明
      统一处理手工拼接 JSON 时的字符串/null 输出语义，
      避免各业务接口重复判断空值和转义逻辑。 */
      IF P_VALUE IS NULL THEN
         RETURN 'null';
      END IF;

      RETURN '"' || ESCAPE_JSON_TEXT(P_VALUE) || '"';
   END JSON_STRING_OR_NULL;

   /*===============================================================
     Program Name:   GET_OPERATE_DATE
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   解析请求中的操作日期
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   DATE                   -- 解析后的操作日期
     Description:
                   从请求 JSON 中读取 P_OPERATE_DATE，未传时使用默认日期。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   FUNCTION GET_OPERATE_DATE(P_REQUEST_DATA IN CLOB) RETURN DATE IS
      L_JSON_DATA         JSON;
      L_OPERATE_DATE_TEXT VARCHAR2(50);
   BEGIN
      L_JSON_DATA         := JSON(P_REQUEST_DATA);
      L_OPERATE_DATE_TEXT := JSON_EXT.GET_STRING(L_JSON_DATA, 'P_OPERATE_DATE');

      IF L_OPERATE_DATE_TEXT IS NULL THEN
         RETURN G_DEFAULT_OPERATE_DATE;
      END IF;

      RETURN TO_DATE(L_OPERATE_DATE_TEXT, 'YYYY-MM-DD HH24:MI:SS');
   EXCEPTION
      WHEN OTHERS THEN
         /* v4.0 2026-04-17 修改说明
         日期格式错误时返回明确业务提示，其余异常继续抛出，
         避免把 JSON 结构问题和日期格式问题混在一起。 */
         IF SQLCODE IN (-1841, -1843, -1858, -1861) THEN
            RAISE_APPLICATION_ERROR(-20001, 'P_OPERATE_DATE格式错误，要求YYYY-MM-DD HH24:MI:SS');
         END IF;
         RAISE;
   END GET_OPERATE_DATE;

   /*===============================================================
     Program Name:   GET_ENABLED_FLAG
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   计算启用状态
     Parameters  :
                   in   P_START_DATE        -- 启用开始日期
                   in   P_END_DATE          -- 启用结束日期

     Return     :   VARCHAR2               -- Y/N
     Description:
                   根据开始和结束日期统一判断当前记录是否启用。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   FUNCTION GET_ENABLED_FLAG(P_START_DATE IN DATE,
                             P_END_DATE   IN DATE) RETURN VARCHAR2 IS
   BEGIN
      /* v4.0 2026-04-18 修改说明
      启用判断逻辑集中到公共函数，避免两个接口各自维护时间边界规则。 */
      IF NVL(P_START_DATE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE) AND
         NVL(P_END_DATE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE) THEN
         RETURN 'Y';
      END IF;

      RETURN 'N';
   END GET_ENABLED_FLAG;

   /*===============================================================
     Program Name:   BUILD_ERROR_MSG
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   统一构建异常信息
     Parameters  :
                   in   P_API_NAME          -- 接口名称

     Return     :   VARCHAR2               -- 统一异常文本
     Description:
                   拼接包名、接口名、SQLERRM 和错误堆栈，便于统一排查。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   FUNCTION BUILD_ERROR_MSG(P_API_NAME IN VARCHAR2) RETURN VARCHAR2 IS
   BEGIN
      RETURN G_PKG_NAME || '.' || P_API_NAME || ' ERP-ERROR SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
   END BUILD_ERROR_MSG;

   /*===============================================================
     Program Name:   INIT_LOG_REC
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   初始化接口日志
     Parameters  :
                   in   P_API_NAME          -- 接口名称
                   in   P_REQ_MSG           -- 请求报文
                   in   P_SOURCE_CODE       -- 来源编码
                   out  P_LOG_REC           -- 日志记录

     Return     :   无
     Description:
                   统一初始化日志记录并插入日志表，减少主流程重复代码。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   PROCEDURE INIT_LOG_REC(P_API_NAME    IN VARCHAR2,
                          P_REQ_MSG     IN CLOB,
                          P_SOURCE_CODE IN VARCHAR2,
                          P_LOG_REC     OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE) IS
   BEGIN
      /* v4.0 2026-04-18 修改说明
      每个接口进入主流程前先落一笔请求日志，
      保证后面无论成功还是异常都能基于同一条日志做更新闭环。 */
      P_LOG_REC.PACKAGE_NAME  := G_PKG_NAME;
      P_LOG_REC.FUNCTION_NAME := P_API_NAME;
      P_LOG_REC.REQ_MSG       := P_REQ_MSG;
      P_LOG_REC.STATUS        := 'R';
      P_LOG_REC.SOURCE_CODE   := P_SOURCE_CODE;
      P_LOG_REC.REQUEST_ID    := G_REQUEST_ID;

      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'INSERT');
   END INIT_LOG_REC;

   /*===============================================================
     Program Name:   HANDLE_SUCCESS
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   成功结果统一收口
     Parameters  :
                   in out P_LOG_REC         -- 日志记录
                   in     P_RETURN_DATA     -- 返回数据
                   in out P_RESULT_TBL      -- 返回结果表

     Return     :   无
     Description:
                   统一回写成功日志和标准返回结构，保证成功路径闭环一致。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   PROCEDURE HANDLE_SUCCESS(P_LOG_REC     IN OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE,
                            P_RETURN_DATA IN CLOB,
                            P_RESULT_TBL  IN OUT NOCOPY CUX_REQUEST_RES_TBL) IS
   BEGIN
      /* v4.0 2026-04-18 修改说明
      成功路径统一更新日志状态并组装标准返回结构，
      避免每个业务函数单独维护成功收口逻辑。 */
      P_LOG_REC.RET_MSG := P_RETURN_DATA;
      P_LOG_REC.STATUS  := FND_API.G_RET_STS_SUCCESS;
      P_LOG_REC.ERR_MSG := NULL;

      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');

      P_RESULT_TBL(1) := CUX_REQUEST_RES_TYPE(RETURN_STATUS => FND_API.G_RET_STS_SUCCESS,
                                              RETURN_DATA   => P_RETURN_DATA);
   END HANDLE_SUCCESS;

   /*===============================================================
     Program Name:   HANDLE_EXCEPTION
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   异常结果统一收口
     Parameters  :
                   in out P_LOG_REC         -- 日志记录
                   in     P_RETURN_STATUS   -- 返回状态
                   in     P_RETURN_MESG     -- 返回消息
                   in out P_RESULT_TBL      -- 返回结果表

     Return     :   无
     Description:
                   统一处理异常日志和标准返回结构，保证异常路径闭环一致。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
   ===============================================================*/
   PROCEDURE HANDLE_EXCEPTION(P_LOG_REC       IN OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE,
                              P_RETURN_STATUS IN VARCHAR2,
                              P_RETURN_MESG   IN VARCHAR2,
                              P_RESULT_TBL    IN OUT NOCOPY CUX_REQUEST_RES_TBL) IS
   BEGIN
      /* v4.0 2026-04-18 修改说明
      异常路径统一把返回状态、错误信息和日志更新收敛到这里，
      保证所有异常出口返回格式一致。 */
      P_LOG_REC.RET_MSG := '{"RETURN_STATUS":"' || ESCAPE_JSON_TEXT(P_RETURN_STATUS) ||
                           '","RETURN_DATA":"' || ESCAPE_JSON_TEXT(P_RETURN_MESG) || '"}';
      P_LOG_REC.STATUS  := P_RETURN_STATUS;
      P_LOG_REC.ERR_MSG := SUBSTR(P_RETURN_MESG, 1, 2000);

      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');

      P_RESULT_TBL(1) := CUX_REQUEST_RES_TYPE(RETURN_STATUS => P_RETURN_STATUS,
                                              RETURN_DATA   => REPLACE_LINE_FEED(P_RETURN_MESG));
   END HANDLE_EXCEPTION;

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
   BEGIN
      IF P_BUFFER IS NOT NULL THEN
         /* v4.0 2026-04-17 修改说明
         达到阈值后统一刷入 CLOB，减少高频 LOB 写入带来的性能损耗。 */
         DBMS_LOB.WRITEAPPEND(P_TARGET_CLOB, LENGTH(P_BUFFER), P_BUFFER);
         P_BUFFER := NULL;
      END IF;
   END APPEND_BUFFER;

   /*===============================================================
     Program Name:   BUILD_ARCHIVE_JSON_BY_TEMPLATE
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   按模版编码构建单条档案 JSON 报文
     Parameters  :
                   in   P_TEMPLATE_CODE       -- 模版编码
                   in   P_KEY_ATTRIBUTE1      -- 字段名1
                   in   P_VALUE_ATTRIBUTE1    -- 字段值1
                   in   P_KEY_ATTRIBUTE2      -- 字段名2
                   in   P_VALUE_ATTRIBUTE2    -- 字段值2
                   in   P_KEY_ATTRIBUTE3      -- 字段名3
                   in   P_VALUE_ATTRIBUTE3    -- 字段值3
                   in   P_KEY_ATTRIBUTE4      -- 字段名4
                   in   P_VALUE_ATTRIBUTE4    -- 字段值4
                   in   P_KEY_ATTRIBUTE5      -- 字段名5
                   in   P_VALUE_ATTRIBUTE5    -- 字段值5
                   in   P_KEY_ATTRIBUTE6      -- 字段名6
                   in   P_VALUE_ATTRIBUTE6    -- 字段值6
                   in   P_KEY_ATTRIBUTE7      -- 字段名7
                   in   P_VALUE_ATTRIBUTE7    -- 字段值7
                   in   P_KEY_ATTRIBUTE8      -- 字段名8
                   in   P_VALUE_ATTRIBUTE8    -- 字段值8
                   in   P_KEY_ATTRIBUTE9      -- 字段名9
                   in   P_VALUE_ATTRIBUTE9    -- 字段值9
                   in   P_KEY_ATTRIBUTE10     -- 字段名10
                   in   P_VALUE_ATTRIBUTE10   -- 字段值10
                   in   P_KEY_ATTRIBUTE11     -- 字段名11
                   in   P_VALUE_ATTRIBUTE11   -- 字段值11
                   in   P_KEY_ATTRIBUTE12     -- 字段名12
                   in   P_VALUE_ATTRIBUTE12   -- 字段值12
                   in   P_KEY_ATTRIBUTE13     -- 字段名13
                   in   P_VALUE_ATTRIBUTE13   -- 字段值13
                   in   P_KEY_ATTRIBUTE14     -- 字段名14
                   in   P_VALUE_ATTRIBUTE14   -- 字段值14
                   in   P_KEY_ATTRIBUTE15     -- 字段名15
                   in   P_VALUE_ATTRIBUTE15   -- 字段值15

     Return     :   VARCHAR2                -- 单条 JSON 对象文本
     Description:
                   通过 15 对通用 key/value 参数拼装 JSON，
                   空 key 默认跳过，值只保留字符串和 null 两种颗粒度。
                   游标和程序无法直接获取的字段统一返回 null，不再填充默认值。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
     V2.0      2026-04-19    echizen          Support template code routing
     V3.0      2026-04-19    echizen          Unify common archive template
     V4.0      2026-04-19    echizen          Support 15 generic key/value pairs
   ===============================================================*/
   FUNCTION BUILD_ARCHIVE_JSON_BY_TEMPLATE(P_TEMPLATE_CODE     IN VARCHAR2,
                                           P_KEY_ATTRIBUTE1    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE1  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE2    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE2  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE3    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE3  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE4    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE4  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE5    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE5  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE6    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE6  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE7    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE7  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE8    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE8  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE9    IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE9  IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE10   IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE10 IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE11   IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE11 IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE12   IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE12 IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE13   IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE13 IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE14   IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE14 IN VARCHAR2 DEFAULT NULL,
                                           P_KEY_ATTRIBUTE15   IN VARCHAR2 DEFAULT NULL,
                                           P_VALUE_ATTRIBUTE15 IN VARCHAR2 DEFAULT NULL)
      RETURN VARCHAR2 IS
      L_JSON_TEXT VARCHAR2(32767);

      PROCEDURE APPEND_JSON_PAIR(P_KEY   IN VARCHAR2,
                                 P_VALUE IN VARCHAR2) IS
      BEGIN
         IF P_KEY IS NOT NULL THEN
            IF L_JSON_TEXT <> '{' THEN
               L_JSON_TEXT := L_JSON_TEXT || ',';
            END IF;

            /* v4.0 2026-04-19 修改说明
            通用模版方法只保留字符串和 null 两种输出类型，
            避免在这里继续承担布尔、数组、对象等多类型判断。 */
            IF P_VALUE IS NULL THEN
               L_JSON_TEXT := L_JSON_TEXT || '"' || ESCAPE_JSON_TEXT(P_KEY) || '":null';
            ELSE
               L_JSON_TEXT := L_JSON_TEXT || '"' || ESCAPE_JSON_TEXT(P_KEY) || '":"' ||
                              ESCAPE_JSON_TEXT(P_VALUE) || '"';
            END IF;
         END IF;
      END APPEND_JSON_PAIR;
   BEGIN
      /* v4.0 2026-04-19 修改说明
      当前先保留 template code 这个抓手，后续如果整段 JSON 结构真的不同，
      只需要在这里加新的模版分支；同一结构下直接传不同 key/value 即可。
      当前 value 只按字符串或 null 处理。 */
      CASE P_TEMPLATE_CODE
         WHEN 'COMMON_ARCHIVE' THEN
            L_JSON_TEXT := '{';
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE1, P_VALUE_ATTRIBUTE1);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE2, P_VALUE_ATTRIBUTE2);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE3, P_VALUE_ATTRIBUTE3);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE4, P_VALUE_ATTRIBUTE4);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE5, P_VALUE_ATTRIBUTE5);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE6, P_VALUE_ATTRIBUTE6);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE7, P_VALUE_ATTRIBUTE7);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE8, P_VALUE_ATTRIBUTE8);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE9, P_VALUE_ATTRIBUTE9);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE10, P_VALUE_ATTRIBUTE10);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE11, P_VALUE_ATTRIBUTE11);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE12, P_VALUE_ATTRIBUTE12);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE13, P_VALUE_ATTRIBUTE13);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE14, P_VALUE_ATTRIBUTE14);
            APPEND_JSON_PAIR(P_KEY_ATTRIBUTE15, P_VALUE_ATTRIBUTE15);
            L_JSON_TEXT := L_JSON_TEXT || '}';
            RETURN L_JSON_TEXT;
         ELSE
            RAISE_APPLICATION_ERROR(-20002, '不支持的模版编码:' || P_TEMPLATE_CODE);
      END CASE;
   END BUILD_ARCHIVE_JSON_BY_TEMPLATE;

   /*===============================================================
     Program Name:   GET_COST_CENTER
     Author      :   ECHIZEN
     Created     :   2026-04-17
     Purpose     :   获取成本中心信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   使用 ANSI JOIN 消除逐行子查询，按批次提取并分段拼接 JSON，
                   兼顾性能、稳定性和可维护性。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_COST_CENTER(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME             VARCHAR2(30) := 'GET_COST_CENTER';
      L_RETURN_STATUS        VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG          VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL  CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG    CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB     CLOB;
      L_JSON_BUFFER          VARCHAR2(32767);
      L_COST_CENTER_CFV_JSON VARCHAR2(32767);
      L_OPERATE_DATE         DATE;
      L_TOTAL_COUNT          PLS_INTEGER := 0;
      L_IS_FIRST_RECORD      BOOLEAN := TRUE;

      CURSOR CUR_COST_CENTER(I_OPERATE_DATE IN DATE) IS
      /* v4.2 2026-04-24 修改说明
                                                                                    成本中心游标补充是否父级和费用属性两个扩展字段，
                                                                                    customFormValues 后续按对象数组输出。 */
         SELECT 'costCenter' ITEM_TYPE,
                B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                PC.PARENT_FLEX_VALUE PARENT_CODE,
                B.START_DATE_ACTIVE,
                B.END_DATE_ACTIVE,
                B.SUMMARY_FLAG IFPARENTFLAG,
                FFV.DESCRIPTION EXPENSEPROPERTY
           FROM FND_FLEX_VALUES B
           JOIN FND_FLEX_VALUES_TL T
             ON T.FLEX_VALUE_ID = B.FLEX_VALUE_ID
           JOIN APPS.FND_FLEX_VALUE_SETS FVS
             ON FVS.FLEX_VALUE_SET_ID = B.FLEX_VALUE_SET_ID
           LEFT JOIN (SELECT FLEX_VALUE,
                             MIN(PARENT_FLEX_VALUE) PARENT_FLEX_VALUE
                        FROM FND_FLEX_VALUE_CHILDREN_V
                       GROUP BY FLEX_VALUE) PC
             ON PC.FLEX_VALUE = B.FLEX_VALUE
           LEFT JOIN FND_FLEX_VALUES_VL FFV
             ON FFV.FLEX_VALUE_SET_ID = 1018700
            AND FFV.FLEX_VALUE = B.ATTRIBUTE3
          WHERE FVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
            AND T.LANGUAGE = 'ZHS'
            AND B.FLEX_VALUE IN ('100101', '570102', '200245')
            --AND T.DESCRIPTION NOT LIKE '%失效%'
            AND T.DESCRIPTION IS NOT NULL
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
            AND ROWNUM <= 10
          ORDER BY B.FLEX_VALUE;

      TYPE T_COST_CENTER_TAB IS TABLE OF CUR_COST_CENTER%ROWTYPE INDEX BY PLS_INTEGER;
      L_COST_CENTER_TAB T_COST_CENTER_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-18 修改说明
      先扩展返回集合，确保后续成功和异常分支都能直接写入第一个返回对象。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_COST_CENTER',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-18 修改说明
      入参校验通过后再解析操作时间，避免无意义的 JSON 解析开销。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      /* v4.0 2026-04-18 修改说明
      返回数据使用临时 CLOB 承载，避免大结果集时 VARCHAR2 长度不够。 */
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_COST_CENTER(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-17 修改说明
         分批提取档案数据，避免一次性 BULK COLLECT 全量数据导致 PGA 抖动。 */
         FETCH CUR_COST_CENTER BULK COLLECT
            INTO L_COST_CENTER_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_COST_CENTER_TAB.COUNT = 0;

         FOR I IN 1 .. L_COST_CENTER_TAB.COUNT
         LOOP
            /* v4.1 2026-04-22 修改说明
            L_JSON_BUFFER 改成单条成本中心级别的临时缓冲，
            避免跨记录累计导致 VARCHAR2 长度超限。 */
            L_JSON_BUFFER := NULL;

            /* v4.0 2026-04-18 修改说明
            首条记录不补逗号，后续记录统一补逗号，确保拼接出的 JSON 数组格式正确。 */
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            /* v4.2 2026-04-24 修改说明
            当前仓库没有提供真实 fieldCode 映射，
            先用字段名本身作为稳定占位值输出。 */
            L_COST_CENTER_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).IFPARENTFLAG) || '},' ||
                                      '{"fieldCode":"EXPENSEPROPERTY","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).EXPENSEPROPERTY) || '}' || ']';

            /* v4.3 2026-04-24 修改说明
            成本中心接口存在 boolean 和数组两种原生 JSON 类型，
            这里改为手工拼装，避免公共模版把数组当字符串输出。 */
            L_JSON_BUFFER := L_JSON_BUFFER || '{' || '"costCenterCode":' ||
                             JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).ITEM_TYPE) || ',"name":' ||
                             JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).NAME) || ',"code":' ||
                             JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).CODE) ||
                             ',"parentCostCenterItemCode":' ||
                             JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).PARENT_CODE) ||
                             ',"sequenceNumber":null' || ',"managerEmployeeId":null' ||
                             ',"setOfBooksCode":null' || ',"enabled":' || CASE
                                WHEN GET_ENABLED_FLAG(P_START_DATE => L_COST_CENTER_TAB(I).START_DATE_ACTIVE,
                                                      P_END_DATE   => L_COST_CENTER_TAB(I).END_DATE_ACTIVE) = 'Y' THEN
                                 'true'
                                ELSE
                                 'false'
                             END || ',"publicV2":null' || ',"allTenant":true' || ',"companyCodes":null' ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_COST_CENTER_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            /* v4.1 2026-04-22 修改说明
            每完成一条成本中心记录就立即刷入 CLOB，
            不再等整批记录都拼完后再统一写入。 */
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条成本中心记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_COST_CENTER;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      /* v4.0 2026-04-18 修改说明
      主流程正常结束后统一走成功收口，日志表和返回结构同步完成闭环。 */
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         /* v4.0 2026-04-18 修改说明
         业务可预期异常走标准异常收口，不再重复拼接返回结构。 */
         IF CUR_COST_CENTER%ISOPEN THEN
            CLOSE CUR_COST_CENTER;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_COST_CENTER%ISOPEN THEN
            CLOSE CUR_COST_CENTER;
         END IF;

         /* v4.0 2026-04-17 修改说明
         未知异常统一收口到标准返回结构，并保留完整 backtrace 便于定位。 */
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_COST_CENTER;

   /*===============================================================
     Program Name:   GET_BACKUP_SEGMENT
     Author      :   ECHIZEN
     Created     :   2026-04-19
     Purpose     :   获取备用段信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   参考成本中心接口实现备用段查询，
                   主要区别是值集过滤条件改为 ALPHA_GL_MEM%，
                   返回 JSON 中 COSTCENTERCODE 固定传 backup。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-19    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_BACKUP_SEGMENT(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_BACKUP_SEGMENT';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_BACKUP_CFV_JSON     VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_BACKUP_SEGMENT(I_OPERATE_DATE IN DATE) IS
      /* v4.2 2026-04-24 修改说明
                                                                        备用段游标补充账套编码和是否父级字段，
                                                                        值集范围改为 ALPHA_GL_MEM_100%。 */
         SELECT 'backup' ITEM_TYPE,
                B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                PC.PARENT_FLEX_VALUE PARENT_CODE,
                B.START_DATE_ACTIVE,
                B.END_DATE_ACTIVE,
                SUBSTR(FVS.FLEX_VALUE_SET_NAME, -3, 3) SETOFBOOKSCODE,
                B.SUMMARY_FLAG IFPARENTFLAG
           FROM FND_FLEX_VALUES B
           JOIN FND_FLEX_VALUES_TL T
             ON T.FLEX_VALUE_ID = B.FLEX_VALUE_ID
           JOIN APPS.FND_FLEX_VALUE_SETS FVS
             ON FVS.FLEX_VALUE_SET_ID = B.FLEX_VALUE_SET_ID
           LEFT JOIN (SELECT FLEX_VALUE,
                             MIN(PARENT_FLEX_VALUE) PARENT_FLEX_VALUE
                        FROM FND_FLEX_VALUE_CHILDREN_V
                       GROUP BY FLEX_VALUE) PC
             ON PC.FLEX_VALUE = B.FLEX_VALUE
          WHERE FVS.FLEX_VALUE_SET_NAME LIKE 'ALPHA_GL_MEM%'
            AND B.FLEX_VALUE <> '0'
            AND T.LANGUAGE = 'ZHS'
            AND T.DESCRIPTION NOT LIKE '%失效%'
            AND T.DESCRIPTION IS NOT NULL
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
            AND ROWNUM <= 10
          ORDER BY B.FLEX_VALUE;

      TYPE T_BACKUP_SEGMENT_TAB IS TABLE OF CUR_BACKUP_SEGMENT%ROWTYPE INDEX BY PLS_INTEGER;
      L_BACKUP_SEGMENT_TAB T_BACKUP_SEGMENT_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-19 修改说明
      先扩展返回集合，确保后续成功和异常分支都能直接写入第一个返回对象。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_BACKUP_SEGMENT',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-19 修改说明
      入参校验通过后再解析操作时间，避免无意义的 JSON 解析开销。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      /* v4.0 2026-04-19 修改说明
      返回数据使用临时 CLOB 承载，避免大结果集时 VARCHAR2 长度不够。 */
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_BACKUP_SEGMENT(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-19 修改说明
         分批提取档案数据，避免一次性 BULK COLLECT 全量数据导致 PGA 抖动。 */
         FETCH CUR_BACKUP_SEGMENT BULK COLLECT
            INTO L_BACKUP_SEGMENT_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_BACKUP_SEGMENT_TAB.COUNT = 0;

         FOR I IN 1 .. L_BACKUP_SEGMENT_TAB.COUNT
         LOOP
            /* v4.1 2026-04-22 修改说明
            L_JSON_BUFFER 改成单条备用段级别的临时缓冲，
            避免跨记录累计导致 VARCHAR2 长度超限。 */
            L_JSON_BUFFER := NULL;

            /* v4.0 2026-04-19 修改说明
            首条记录不补逗号，后续记录统一补逗号，确保拼接出的 JSON 数组格式正确。 */
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            /* v4.2 2026-04-24 修改说明
            当前仓库没有提供真实 fieldCode 映射，
            先用字段名本身作为稳定占位值输出。 */
            L_BACKUP_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                 JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).IFPARENTFLAG) || '}' || ']';

            /* v4.2 2026-04-24 修改说明
            备用段接口存在 boolean 和数组两种原生 JSON 类型，
            这里改为手工拼装，避免公共模版把数组当字符串输出。 */
            L_JSON_BUFFER := L_JSON_BUFFER || '{' || '"costCenterCode":' ||
                             JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).ITEM_TYPE) || ',"name":' ||
                             JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).NAME) || ',"code":' ||
                             JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).CODE) ||
                             ',"parentCostCenterItemCode":' ||
                             JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).PARENT_CODE) ||
                             ',"sequenceNumber":null' || ',"managerEmployeeId":null' || ',"setOfBooksCode":' ||
                             JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).SETOFBOOKSCODE) || ',"enabled":' || CASE
                                WHEN GET_ENABLED_FLAG(P_START_DATE => L_BACKUP_SEGMENT_TAB(I).START_DATE_ACTIVE,
                                                      P_END_DATE   => L_BACKUP_SEGMENT_TAB(I).END_DATE_ACTIVE) = 'Y' THEN
                                 'true'
                                ELSE
                                 'false'
                             END || ',"publicV2":null' || ',"allTenant":false' || ',"companyCodes":null' ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_BACKUP_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            /* v4.1 2026-04-22 修改说明
            每完成一条备用段记录就立即刷入 CLOB，
            不再等整批记录都拼完后再统一写入。 */
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条备用段记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_BACKUP_SEGMENT;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      /* v4.0 2026-04-19 修改说明
      主流程正常结束后统一走成功收口，日志表和返回结构同步完成闭环。 */
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         /* v4.0 2026-04-19 修改说明
         业务可预期异常走标准异常收口，不再重复拼接返回结构。 */
         IF CUR_BACKUP_SEGMENT%ISOPEN THEN
            CLOSE CUR_BACKUP_SEGMENT;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_BACKUP_SEGMENT%ISOPEN THEN
            CLOSE CUR_BACKUP_SEGMENT;
         END IF;

         /* v4.0 2026-04-19 修改说明
         未知异常统一收口到标准返回结构，并保留完整 backtrace 便于定位。 */
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_BACKUP_SEGMENT;

   /*===============================================================
     Program Name:   GET_VENDOR_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-21
     Purpose     :   获取供应商及银行信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   通过供应商主信息游标驱动报文主结构，
                   再按供应商维度补充银行账户数组，最终返回供应商 JSON 数组。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-21    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_VENDOR_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_VENDOR_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_VENDOR_JSON_AFTER   VARCHAR2(32767);
      L_BANK_JSON           CLOB;
      L_BANK_ITEM_JSON      VARCHAR2(32767);
      L_BANK_CUSTOM_JSON    VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_TOTAL_BANK_COUNT    PLS_INTEGER := 0;
      L_BANK_COUNT          PLS_INTEGER;

      CURSOR CUR_VENDOR_MAIN(I_OPERATE_DATE IN DATE) IS
      /* v4.2 2026-04-21 修改说明
                                                                                                                                    供应商主游标按完整头字段补齐公司编码、生效失效时间、供应商类型等可取字段，
                                                                                                                                    对无直接来源的字段继续显式返回 null。 */
         WITH CONTACT_INFO AS
          (SELECT OBJECT_ID PARTY_ID,
                  PERSON_LAST_NAME CONTACT,
                  RAW_PHONE_NUMBER CONTACT_PHONE,
                  EMAIL_ADDRESS CONTACT_MAIL,
                  FAX_NUMBER FAX,
                  ROW_NUMBER() OVER(PARTITION BY OBJECT_ID ORDER BY CONTACT_REQUEST_ID DESC NULLS LAST, PERSON_LAST_NAME) RN
             FROM CUX_VENDOR_CONTACT_V),
         SITE_INFO AS
          (SELECT ASSA.VENDOR_ID,
                  RTRIM(NVL(ASSA.ADDRESS_LINE1, '') || NVL(ASSA.ADDRESS_LINE2, '') ||
                        NVL(ASSA.ADDRESS_LINE3, '') || NVL(ASSA.ADDRESS_LINE4, '')) ADDRESS,
                  /*CASE
                     WHEN ASSA.FAX IS NULL THEN
                      NULL
                     WHEN ASSA.FAX_AREA_CODE IS NULL THEN
                      ASSA.FAX
                     ELSE
                      ASSA.FAX_AREA_CODE || '-' || ASSA.FAX
                  END FAX,*/
                  --HOU.SHORT_CODE COMPANY_CODE,
                  NULL COMPANY_CODE,
                  ROW_NUMBER() OVER(PARTITION BY ASSA.VENDOR_ID ORDER BY ASSA.LAST_UPDATE_DATE DESC NULLS LAST, ASSA.VENDOR_SITE_ID DESC) RN
             FROM AP_SUPPLIER_SITES_ALL ASSA
             JOIN HR_OPERATING_UNITS HOU
               ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
            WHERE HOU.DATE_TO IS NULL)
         SELECT PV.SEGMENT1 VENDOR_NUMBER,
                NULL UPDATED_VENDOR_NUMBER,
                PV.VENDOR_NAME VENDOR_NAME,
                'all' APPLICABLE_PERSON_SCOPE,
                SI.COMPANY_CODE,
                CASE
                   WHEN GET_ENABLED_FLAG(P_START_DATE => ASS.START_DATE_ACTIVE,
                                         P_END_DATE   => ASS.END_DATE_ACTIVE) = 'Y' THEN
                    1001
                   ELSE
                    1002
                END STATUS,
                NULL ARTIFICIAL_PERSON,
                ZPT.REP_REGISTRATION_NUMBER TAX_ID_NUMBER,
                CI.CONTACT,
                CI.CONTACT_PHONE,
                CI.CONTACT_MAIL,
                CI.FAX,
                --SI.ADDRESS ADDRESS,
                NULL ADDRESS,
                NULL NOTES,
                NULL CUSTOM_FORM_VALUES,
                TO_CHAR(ASS.START_DATE_ACTIVE, 'YYYY-MM-DD HH24:MI:SS') EFFECTIVE_DATE,
                TO_CHAR(ASS.END_DATE_ACTIVE, 'YYYY-MM-DD HH24:MI:SS') EXPIRED_DATE,
                /*      (SELECT FLV.MEANING
                 FROM FND_LOOKUP_VALUES_VL FLV
                WHERE FLV.LOOKUP_TYPE = 'VENDOR TYPE'
                  AND FLV.LOOKUP_CODE = PV.VENDOR_TYPE_LOOKUP_CODE
                  AND ROWNUM = 1) VENDOR_TYPE_CODE,*/
                -- 1.1 供应商类型编码输出前统一将空格替换为下划线，满足费控编码格式要求
                REPLACE(PV.VENDOR_TYPE_LOOKUP_CODE, ' ', '_') VENDOR_TYPE_CODE,
                NULL VENDOR_PAYMENT_LIST,
                NULL OWNER_EMPLOYEE_ID,
                NULL COUNTRY_CODE,
                NULL UNSUPPORTED_OPERATIONS,
                NULL RELEVANCE_COMPANY_CODE_LIST,
                NULL UNRELEVANCE_COMPANY_CODE_LIST,
                NULL RELEVANCE_USER_LIST,
                NULL UNRELEVANCE_USERE_LIST,
                NULL PAYMENT_METHOD_CODE,
                NULL ASSOCIATED_VENDOR_LIST,
                'true' COVER_MODE,
                NULL RELEVANCE_COMPANY_GROUP_LIST,
                NULL UNRELEVANCE_COMPANY_GROUP_LIST,
                ASS.VENDOR_ID,
                ASS.PARTY_ID
           FROM AP_SUPPLIERS ASS
           JOIN PO_VENDORS PV
             ON PV.VENDOR_ID = ASS.VENDOR_ID
           JOIN HZ_PARTIES HP
             ON HP.PARTY_ID = ASS.PARTY_ID
           LEFT JOIN CONTACT_INFO CI
             ON CI.PARTY_ID = HP.PARTY_ID
            AND CI.RN = 1
           LEFT JOIN SITE_INFO SI
             ON SI.VENDOR_ID = ASS.VENDOR_ID
            AND SI.RN = 1
           LEFT JOIN ZX_PARTY_TAX_PROFILE ZPT
             ON ZPT.PARTY_ID = HP.PARTY_ID
            AND ZPT.PARTY_TYPE_CODE = 'THIRD_PARTY'
          WHERE 1 = 1
               --AND PV.SEGMENT1 = '100544'
            AND EXISTS
          (SELECT 1
                   FROM AP_SUPPLIER_SITES_ALL ASSA
                   JOIN HR_OPERATING_UNITS HOU
                     ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
                  WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
                    AND HOU.DATE_TO IS NULL)
            AND (PV.LAST_UPDATE_DATE > I_OPERATE_DATE OR ASS.LAST_UPDATE_DATE > I_OPERATE_DATE OR
                NVL(ZPT.LAST_UPDATE_DATE, G_DEFAULT_OPERATE_DATE) > I_OPERATE_DATE OR EXISTS
                 (SELECT 1
                    FROM AP_SUPPLIER_SITES_ALL ASSA
                    JOIN HR_OPERATING_UNITS HOU
                      ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
                   WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
                     AND HOU.DATE_TO IS NULL
                     AND ASSA.LAST_UPDATE_DATE > I_OPERATE_DATE) OR EXISTS
                 (SELECT 1
                    FROM IBY_ACCOUNT_OWNERS IAO
                    JOIN IBY_EXT_BANK_ACCOUNTS IEBA
                      ON IEBA.EXT_BANK_ACCOUNT_ID = IAO.EXT_BANK_ACCOUNT_ID
                   WHERE IAO.ACCOUNT_OWNER_PARTY_ID = ASS.PARTY_ID
                     AND (IAO.LAST_UPDATE_DATE > I_OPERATE_DATE OR
                         IEBA.LAST_UPDATE_DATE > I_OPERATE_DATE)))
            AND ROWNUM <= 10
          ORDER BY PV.SEGMENT1;

      TYPE T_VENDOR_INFO_TAB IS TABLE OF CUR_VENDOR_MAIN%ROWTYPE INDEX BY PLS_INTEGER;
      L_VENDOR_INFO_TAB T_VENDOR_INFO_TAB;

      CURSOR CUR_VENDOR_BANK(I_VENDOR_ID IN NUMBER,
                             I_PARTY_ID  IN NUMBER) IS
      /* v4.2 2026-04-21 修改说明
                                                                                                                                    银行游标按完整银行字段补齐主账户标识、备注、银行地址、币种等可取字段，
                                                                                                                                    对无直接来源的字段继续显式返回 null。 */
         SELECT DISTINCT IEBA.EXT_BANK_ACCOUNT_ID ACCOUNT_ID,
                         NVL(IEBA.BANK_ACCOUNT_NUM_ELECTRONIC, IEBA.BANK_ACCOUNT_NUM) BANK_ACCOUNT,
                         CASE
                            WHEN IEBA.BANK_ID IS NOT NULL OR IEBA.BRANCH_ID IS NOT NULL OR
                                 IEB.BRANCH_NUMBER IS NOT NULL THEN
                             'BANKCARD_ACCOUNT'
                            ELSE
                             'ALIPAY_LOGON_ID'
                         END ACCOUNT_TYPE,
                         NULL PRIMARY_FLAG,
                         --NVL(IEB.PRIMARY_ACCT_OWNER_NAME, IEBA.BANK_ACCOUNT_NAME) OWNER_NAME,
                         NULL OWNER_NAME,
                         CASE
                            WHEN IEBA.BANK_ID IS NOT NULL OR IEBA.BRANCH_ID IS NOT NULL OR
                                 IEB.BRANCH_NUMBER IS NOT NULL THEN
                             IEBA.BANK_ACCOUNT_NAME
                            ELSE
                             NULL
                         END VEN_BANK_NUMBER_NAME,
                         CASE
                            WHEN IEBA.BANK_ID IS NOT NULL OR IEBA.BRANCH_ID IS NOT NULL OR
                                 IEB.BRANCH_NUMBER IS NOT NULL THEN
                             IEB.BRANCH_NUMBER
                            ELSE
                             NULL
                         END BANK_OPERATOR_NUMBER,
                         --NULL ACCOUNT_MARK,
                         CASE
                            WHEN GET_ENABLED_FLAG(P_START_DATE => IEBA.START_DATE,
                                                  P_END_DATE   => IEBA.END_DATE) = 'Y' THEN
                             1001
                            ELSE
                             1002
                         END STATUS,
                         NULL CUSTOM_FORM_VALUES,
                         NVL(IEBA.DESCRIPTION, IEB.DESCRIPTION) REMARK,
                         --TRIM(NVL(IEB.BANK_NAME, '') || ' ' || NVL(IEB.BANK_BRANCH_NAME, '')) BANK_ADDRESS,
                         NULL BANK_ADDRESS,
                         IEB.BANK_NAME,
                         IEB.BANK_BRANCH_NAME,
                         NULL COMPANY_RANGE,
                         NULL COMPANY_LIST,
                         NULL COMPANY_GROUP_LIST,
                         NVL(IEBA.CURRENCY_CODE, IEB.CURRENCY_CODE) CURRENCY_LIST,
                         --NVL(IEBA.ACCOUNT_CLASSIFICATION, IEB.ACCOUNT_CLASSIFICATION) ACCOUNT_BUSINESS_TYPE,
                         NULL ACCOUNT_BUSINESS_TYPE,
                         NULL PAYMENT_METHOD_CODE,
                         DECODE(IEBA.ATTRIBUTE1, '1', '02', '0', '01', NULL) ACCOUNT_MARK
           FROM AP_SUPPLIERS ASS
           JOIN IBY_ACCOUNT_OWNERS IAO
             ON IAO.ACCOUNT_OWNER_PARTY_ID = ASS.PARTY_ID
           JOIN IBY_EXT_BANK_ACCOUNTS IEBA
             ON IEBA.EXT_BANK_ACCOUNT_ID = IAO.EXT_BANK_ACCOUNT_ID
           LEFT JOIN IBY_EXTERNAL_BANK_ACCOUNTS_V IEB
             ON IEB.BANK_ACCOUNT_ID = IEBA.EXT_BANK_ACCOUNT_ID
          WHERE ASS.VENDOR_ID = I_VENDOR_ID
            AND ASS.PARTY_ID = I_PARTY_ID
          ORDER BY ACCOUNT_ID;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.1 2026-04-21 修改说明
      供应商接口沿用统一日志入口和返回结构，
      先落请求日志，再开始主流程处理。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_VENDOR_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.1 2026-04-21 修改说明
      仍然复用公共操作时间解析逻辑，保证所有增量接口的入参规则一致。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_VENDOR_MAIN(L_OPERATE_DATE);
      LOOP
         /* v4.1 2026-04-21 修改说明
         主游标仍按批次抓取供应商，保持与现有接口一致的 PGA 和日志表现。 */
         FETCH CUR_VENDOR_MAIN BULK COLLECT
            INTO L_VENDOR_INFO_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_VENDOR_INFO_TAB.COUNT = 0;

         FOR I IN 1 .. L_VENDOR_INFO_TAB.COUNT
         LOOP
            /* v4.5 2026-05-20 修改说明
            银行账户数组改用 CLOB 拼装，避免大供应商多银行账号时报 ORA-06502。 */
            DBMS_LOB.CREATETEMPORARY(L_BANK_JSON, TRUE);
            DBMS_LOB.WRITEAPPEND(L_BANK_JSON, 1, '[');
            L_BANK_COUNT := 0;

            /* v4.2 2026-04-21 修改说明
            每个供应商单独拼装完整银行字段数组，
            字段顺序与接口报文定义保持一致。 */
            FOR REC_BANK IN CUR_VENDOR_BANK(I_VENDOR_ID => L_VENDOR_INFO_TAB(I).VENDOR_ID,
                                            I_PARTY_ID  => L_VENDOR_INFO_TAB(I).PARTY_ID)
            LOOP
               IF L_BANK_COUNT > 0 THEN
                  DBMS_LOB.WRITEAPPEND(L_BANK_JSON, 1, ',');
               END IF;

               /* v4.4 2026-04-22 修改说明
               银行名称和支行名称按 customFormValues 数组输出，
               当前默认使用字段名本身作为 fieldCode。 */
               L_BANK_CUSTOM_JSON := '[' || '{"fieldCode":"BANK_NAME","value":' ||
                                     JSON_STRING_OR_NULL(REC_BANK.BANK_NAME) || '},' ||
                                     '{"fieldCode":"BANK_BRANCH_NAME","value":' ||
                                     JSON_STRING_OR_NULL(REC_BANK.BANK_BRANCH_NAME) || '}' || ']';

               L_BANK_ITEM_JSON := '{' || '"bankAccount":' ||
                               JSON_STRING_OR_NULL(REC_BANK.BANK_ACCOUNT) || ',"accountType":' ||
                               JSON_STRING_OR_NULL(REC_BANK.ACCOUNT_TYPE) || ',"primaryFlag":' ||
                              JSON_STRING_OR_NULL(REC_BANK.PRIMARY_FLAG) || ',"ownerName":' ||
                              JSON_STRING_OR_NULL(REC_BANK.OWNER_NAME) || ',"venBankNumberName":' ||
                              JSON_STRING_OR_NULL(REC_BANK.VEN_BANK_NUMBER_NAME) ||
                              ',"bankOperatorNumber":' ||
                              JSON_STRING_OR_NULL(REC_BANK.BANK_OPERATOR_NUMBER) ||
                              ',"accountMark":' || JSON_STRING_OR_NULL(REC_BANK.ACCOUNT_MARK) ||
                              ',"status":' || TO_CHAR(REC_BANK.STATUS) || ',"customFormValues":' ||
                              L_BANK_CUSTOM_JSON || ',"remark":' ||
                              JSON_STRING_OR_NULL(REC_BANK.REMARK) || ',"bankAddress":' ||
                              JSON_STRING_OR_NULL(REC_BANK.BANK_ADDRESS) || ',"companyRange":' ||
                              JSON_STRING_OR_NULL(REC_BANK.COMPANY_RANGE) || ',"companyList":' ||
                              JSON_STRING_OR_NULL(REC_BANK.COMPANY_LIST) || ',"companyGroupList":' ||
                              JSON_STRING_OR_NULL(REC_BANK.COMPANY_GROUP_LIST) ||
                              ',"currencyList":' || JSON_STRING_OR_NULL(REC_BANK.CURRENCY_LIST) ||
                               ',"accountBusinessType":' ||
                               JSON_STRING_OR_NULL(REC_BANK.ACCOUNT_BUSINESS_TYPE) ||
                               ',"paymentMethodCode":' ||
                               JSON_STRING_OR_NULL(REC_BANK.PAYMENT_METHOD_CODE) || '}';
               DBMS_LOB.WRITEAPPEND(L_BANK_JSON, LENGTH(L_BANK_ITEM_JSON), L_BANK_ITEM_JSON);

               L_BANK_COUNT       := L_BANK_COUNT + 1;
               L_TOTAL_BANK_COUNT := L_TOTAL_BANK_COUNT + 1;
            END LOOP;

            DBMS_LOB.WRITEAPPEND(L_BANK_JSON, 1, ']');

            L_JSON_BUFFER := '{' || '"vendorNumber":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).VENDOR_NUMBER) ||
                             ',"updatedVendorNumber":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).UPDATED_VENDOR_NUMBER) ||
                             ',"vendorName":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).VENDOR_NAME) ||
                             ',"applicablePersonScope":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).APPLICABLE_PERSON_SCOPE) ||
                             ',"companyCode":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).COMPANY_CODE) || ',"status":' ||
                             TO_CHAR(L_VENDOR_INFO_TAB(I).STATUS) || ',"artificialPerson":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).ARTIFICIAL_PERSON) ||
                             ',"taxIdNumber":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).TAX_ID_NUMBER) ||
                             ',"contact":' || JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).CONTACT) ||
                             ',"contactPhone":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).CONTACT_PHONE) ||
                             ',"contactMail":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).CONTACT_MAIL) || ',"fax":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).FAX) || ',"address":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).ADDRESS) || ',"notes":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).NOTES) || ',"bankAccounts":';

            IF L_TOTAL_COUNT > 0 THEN
               DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ',');
            END IF;
            DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, LENGTH(L_JSON_BUFFER), L_JSON_BUFFER);

            IF DBMS_LOB.GETLENGTH(L_BANK_JSON) > 0 THEN
               DBMS_LOB.APPEND(L_RETURN_INFO_CLOB, L_BANK_JSON);
            END IF;

            DBMS_LOB.FREETEMPORARY(L_BANK_JSON);
            L_BANK_JSON := NULL;

            L_VENDOR_JSON_AFTER := ',"customFormValues":null' || ',"effectiveDate":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).EFFECTIVE_DATE) ||
                             ',"expiredDate":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).EXPIRED_DATE) ||
                             ',"vendorTypeCode":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).VENDOR_TYPE_CODE) ||
                             ',"vendorPaymentList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).VENDOR_PAYMENT_LIST) ||
                             ',"ownerEmployeeId":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).OWNER_EMPLOYEE_ID) ||
                             ',"countryCode":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).COUNTRY_CODE) ||
                             ',"unsupportedOperations":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).UNSUPPORTED_OPERATIONS) ||
                             ',"relevanceCompanyCodeList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).RELEVANCE_COMPANY_CODE_LIST) ||
                             ',"unrelevanceCompanyCodeList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).UNRELEVANCE_COMPANY_CODE_LIST) ||
                             ',"relevanceUserList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).RELEVANCE_USER_LIST) ||
                             ',"unrelevanceUsereList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).UNRELEVANCE_USERE_LIST) ||
                             ',"paymentMethodCode":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).PAYMENT_METHOD_CODE) ||
                             ',"associatedVendorList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).ASSOCIATED_VENDOR_LIST) ||
                             ',"coverMode":true' || ',"relevanceCompanyGroupList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).RELEVANCE_COMPANY_GROUP_LIST) ||
                             ',"unrelevanceCompanyGroupList":' ||
                             JSON_STRING_OR_NULL(L_VENDOR_INFO_TAB(I).UNRELEVANCE_COMPANY_GROUP_LIST) || '}';
            DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, LENGTH(L_VENDOR_JSON_AFTER), L_VENDOR_JSON_AFTER);

            /* v4.3 2026-04-21 修改说明
            每完成一个供应商对象就立即刷入 CLOB，
            不再等整批供应商都拼完后再统一写入。 */
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理供应商=' ||
                                         L_TOTAL_COUNT || ' 条, 银行账户=' || L_TOTAL_BANK_COUNT || ' 条');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_VENDOR_MAIN;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，供应商总数=' || L_TOTAL_COUNT ||
                                ', 银行账户总数=' || L_TOTAL_BANK_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF CUR_VENDOR_MAIN%ISOPEN THEN
            CLOSE CUR_VENDOR_MAIN;
         END IF;

         IF L_BANK_JSON IS NOT NULL AND DBMS_LOB.ISTEMPORARY(L_BANK_JSON) = 1 THEN
            DBMS_LOB.FREETEMPORARY(L_BANK_JSON);
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_VENDOR_MAIN%ISOPEN THEN
            CLOSE CUR_VENDOR_MAIN;
         END IF;

         IF L_BANK_JSON IS NOT NULL AND DBMS_LOB.ISTEMPORARY(L_BANK_JSON) = 1 THEN
            DBMS_LOB.FREETEMPORARY(L_BANK_JSON);
         END IF;

         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_VENDOR_INFO;

   /*===============================================================
     Program Name:   GET_VENDOR_SITE_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-24
     Purpose     :   获取供应商地点层信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   通过供应商、供应商地点、经营组织和科目组合组装供应商地点层 JSON 数组，
                   布尔字段按 JSON 原生布尔输出。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-24    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_VENDOR_SITE_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_VENDOR_SITE_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_VENDOR_SITE_JSON    VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_VENDOR_SITE_INFO(I_OPERATE_DATE IN DATE) IS
      /* v4.0 2026-04-24 修改说明
                                                                                                                  供应商地点接口按供应商、地点、组织和科目组合一次性关联取数，
                                                                                                                  增量过滤基于供应商和地点的 LAST_UPDATE_DATE 实现。 */
         SELECT NULL ID,
                APS.VENDOR_SITE_ID VENDOR_SITE_ID,
                APS.VENDOR_SITE_CODE VENDOR_SITE_CODE,
                TO_CHAR(APL.VENDOR_ID) VENDOR_ID,
                APL.SEGMENT1 VENDOR_NUMBER,
                HOU.SHORT_CODE ENTITY_CODE,
                --APS.VENDOR_SITE_CODE ADDRESS,
                APS.ADDRESS_LINE1 ADDRESS,
                TO_CHAR(APS.INACTIVE_DATE, 'YYYY-MM-DD HH24:MI:SS') INACTIVE_DATE,
                CASE
                   WHEN NVL(APS.INACTIVE_DATE, SYSDATE + 1) >= SYSDATE THEN
                    'true'
                   ELSE
                    'false'
                END STATUS,
                GCC.CONCATENATED_SEGMENTS PAY_CODE_COMB,
                GCC1.CONCATENATED_SEGMENTS PREPAY_CODE_COMB,
                GCC2.CONCATENATED_SEGMENTS AP_CODE_COMB,
                NULL PHONE,
                NULL EMAIL_ADDRESS
           FROM AP_SUPPLIERS APL
           JOIN AP_SUPPLIER_SITES_ALL APS
             ON APL.VENDOR_ID = APS.VENDOR_ID
           JOIN HR_OPERATING_UNITS HOU
             ON APS.ORG_ID = HOU.ORGANIZATION_ID
           LEFT JOIN GL_CODE_COMBINATIONS_KFV GCC
             ON APS.ACCTS_PAY_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
           LEFT JOIN GL_CODE_COMBINATIONS_KFV GCC1
             ON APS.PREPAY_CODE_COMBINATION_ID = GCC1.CODE_COMBINATION_ID
           LEFT JOIN GL_CODE_COMBINATIONS_KFV GCC2
             ON APS.FUTURE_DATED_PAYMENT_CCID = GCC2.CODE_COMBINATION_ID
          WHERE TRUNC(SYSDATE) BETWEEN NVL(HOU.DATE_FROM, TRUNC(SYSDATE)) AND
                NVL(HOU.DATE_TO, SYSDATE + 1)
            AND (APL.LAST_UPDATE_DATE >= I_OPERATE_DATE OR APS.LAST_UPDATE_DATE >= I_OPERATE_DATE)
            AND HOU.SHORT_CODE = '100'
               --AND APL.SEGMENT1 = '100544'
            AND ROWNUM <= 20
          ORDER BY APL.SEGMENT1,
                   APS.VENDOR_SITE_CODE;

      TYPE T_VENDOR_SITE_INFO_TAB IS TABLE OF CUR_VENDOR_SITE_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_VENDOR_SITE_INFO_TAB T_VENDOR_SITE_INFO_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-24 修改说明
      沿用统一日志入口和返回结构，
      先记录请求日志，再进入主流程处理。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_VENDOR_SITE_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-24 修改说明
      入参校验通过后再解析操作时间，保持和其他增量接口一致。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_VENDOR_SITE_INFO(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-24 修改说明
         按批次抓取供应商地点数据，避免一次性全量加载。 */
         FETCH CUR_VENDOR_SITE_INFO BULK COLLECT
            INTO L_VENDOR_SITE_INFO_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_VENDOR_SITE_INFO_TAB.COUNT = 0;

         FOR I IN 1 .. L_VENDOR_SITE_INFO_TAB.COUNT
         LOOP
            /* v4.0 2026-04-24 修改说明
            L_JSON_BUFFER 只承载当前供应商地点对象，避免跨记录累计超出上限。 */
            L_JSON_BUFFER := NULL;

            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := ',';
            END IF;

            L_VENDOR_SITE_JSON := '{' || '"id":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).ID) ||
                                  ',"vendorSiteId":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).VENDOR_SITE_ID) ||
                                  ',"vendorSiteCode":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).VENDOR_SITE_CODE) ||
                                  ',"vendorId":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).VENDOR_ID) ||
                                  ',"vendorNumber":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).VENDOR_NUMBER) ||
                                  ',"entityCode":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).ENTITY_CODE) ||
                                  ',"address":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).ADDRESS) ||
                                  ',"inactiveDate":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).INACTIVE_DATE) ||
                                  ',"status":' || L_VENDOR_SITE_INFO_TAB(I).STATUS ||
                                  ',"payCodeComb":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).PAY_CODE_COMB) ||
                                  ',"prepayCodeComb":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).PREPAY_CODE_COMB) ||
                                  ',"billsPayableAccount":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).AP_CODE_COMB) ||
                                  ',"phone":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).PHONE) ||
                                  ',"emailAddress":' ||
                                  JSON_STRING_OR_NULL(L_VENDOR_SITE_INFO_TAB(I).EMAIL_ADDRESS) || '}';

            L_JSON_BUFFER := L_JSON_BUFFER || L_VENDOR_SITE_JSON;
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条供应商地点记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_VENDOR_SITE_INFO;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF CUR_VENDOR_SITE_INFO%ISOPEN THEN
            CLOSE CUR_VENDOR_SITE_INFO;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_VENDOR_SITE_INFO%ISOPEN THEN
            CLOSE CUR_VENDOR_SITE_INFO;
         END IF;

         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_VENDOR_SITE_INFO;

   /*===============================================================
     Program Name:   GET_COMPANY_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-23
     Purpose     :   获取公司信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   通过经营组织、公司名称值集和账套信息组装公司 JSON 数组，
                   布尔字段按 JSON 原生布尔输出，日期按 yyyy-MM-dd 输出。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-23    ECHIZEN          Creation
     V1.1      2026-05-20    echizen_hua      公司名称固定取中文值集说明，避免会话语言为 US 时返回英文名称。
   ===============================================================*/
   FUNCTION GET_COMPANY_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_COMPANY_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_COMPANY_JSON        VARCHAR2(32767);
      L_COMPANY_CFV_JSON    VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_COMPANY_INFO(I_OPERATE_DATE IN DATE) IS
      /* v4.1 2026-04-24 修改说明
                                                            公司接口补充法人实体名称和纳税人识别号两个扩展字段，
                                                            customFormValues 后续按对象数组输出。 */
         SELECT HOU.SHORT_CODE COMPANY_CODE,
                FFT.DESCRIPTION NAME,
                TO_CHAR(HOU.SET_OF_BOOKS_ID) LEGAL_ENTITY_OID,
                'CN' COUNTRY_CODE,
                NULL PARENT_COMPANY_CODE,
                CASE
                   WHEN TRUNC(SYSDATE) BETWEEN NVL(HOU.DATE_FROM, TRUNC(SYSDATE)) AND
                        NVL(HOU.DATE_TO, SYSDATE + 1) THEN
                    'true'
                   ELSE
                    'false'
                END IS_ENABLED,
                TO_CHAR(HOU.DATE_FROM, 'YYYY-MM-DD') START_DATE_ACTIVE,
                TO_CHAR(HOU.DATE_TO, 'YYYY-MM-DD') END_DATE_ACTIVE,
                NULL ADDRESS,
                NULL CUSTOM_FORM_VALUES,
                GL.CURRENCY_CODE FUNCTIONAL_CURRENCY_CODE,
                'ZHS' LANGUAGE,
                NULL REMARK,
                XEP.NAME ENTITYNAME,
                XR.REGISTRATION_NUMBER TAXPAYERNUMBER
           FROM HR_OPERATING_UNITS HOU
           JOIN FND_FLEX_VALUES FFV
             ON HOU.SHORT_CODE = FFV.FLEX_VALUE
           JOIN FND_FLEX_VALUES_TL FFT
             ON FFT.FLEX_VALUE_ID = FFV.FLEX_VALUE_ID
            AND FFT.LANGUAGE = 'ZHS'
           JOIN GL_LEDGERS GL
             ON HOU.SET_OF_BOOKS_ID = GL.LEDGER_ID
           JOIN XLE_ENTITY_PROFILES XEP
             ON XEP.LEGAL_ENTITY_IDENTIFIER = HOU.SHORT_CODE
           LEFT JOIN XLE_REGISTRATIONS XR
             ON XR.SOURCE_ID = XEP.LEGAL_ENTITY_ID
            AND XR.SOURCE_TABLE = 'XLE_ENTITY_PROFILES'
          WHERE FFV.FLEX_VALUE_SET_ID = 1015871
            AND (FFV.LAST_UPDATE_DATE >= I_OPERATE_DATE OR FFT.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                GL.LAST_UPDATE_DATE >= I_OPERATE_DATE)
            AND ROWNUM <= 10
          ORDER BY HOU.SHORT_CODE;

      TYPE T_COMPANY_INFO_TAB IS TABLE OF CUR_COMPANY_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_COMPANY_INFO_TAB T_COMPANY_INFO_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-23 修改说明
      沿用统一日志入口和返回结构，
      先记录请求日志，再进入主流程处理。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_COMPANY_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-23 修改说明
      入参校验通过后再解析操作时间，保持和其他增量接口一致。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_COMPANY_INFO(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-23 修改说明
         按批次抓取公司数据，避免一次性全量加载。 */
         FETCH CUR_COMPANY_INFO BULK COLLECT
            INTO L_COMPANY_INFO_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_COMPANY_INFO_TAB.COUNT = 0;

         FOR I IN 1 .. L_COMPANY_INFO_TAB.COUNT
         LOOP
            /* v4.0 2026-04-23 修改说明
            L_JSON_BUFFER 只承载当前公司对象，避免跨记录累计超出上限。 */
            L_JSON_BUFFER := NULL;

            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := ',';
            END IF;

            /* v4.1 2026-04-24 修改说明
            当前仓库没有提供真实 fieldCode 映射，
            先用字段名本身作为稳定占位值输出。 */
            L_COMPANY_CFV_JSON := '[' || '{"fieldCode":"ENTITYNAME","value":' ||
                                  JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).ENTITYNAME) || '},' ||
                                  '{"fieldCode":"taxpayerNumber","value":' ||
                                  JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).TAXPAYERNUMBER) || '}' || ']';

            L_COMPANY_JSON := '{' || '"companyCode":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).COMPANY_CODE) || ',"name":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).NAME) ||
                              ',"legalEntityOID":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).LEGAL_ENTITY_OID) ||
                              ',"countryCode":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).COUNTRY_CODE) ||
                              ',"parentCompanyCode":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).PARENT_COMPANY_CODE) ||
                              ',"isEnabled":' || L_COMPANY_INFO_TAB(I).IS_ENABLED ||
                              ',"startDateActive":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).START_DATE_ACTIVE) ||
                              ',"endDateActive":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).END_DATE_ACTIVE) ||
                              ',"address":' || JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).ADDRESS) ||
                              ',"customFormValues":' || L_COMPANY_CFV_JSON ||
                              ',"functionalCurrencyCode":' ||
                              JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).FUNCTIONAL_CURRENCY_CODE) ||
                              ',"language":' || JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).LANGUAGE) ||
                              ',"remark":' || JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).REMARK) || '}';

            L_JSON_BUFFER := L_JSON_BUFFER || L_COMPANY_JSON;
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条公司记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_COMPANY_INFO;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF CUR_COMPANY_INFO%ISOPEN THEN
            CLOSE CUR_COMPANY_INFO;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_COMPANY_INFO%ISOPEN THEN
            CLOSE CUR_COMPANY_INFO;
         END IF;

         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_COMPANY_INFO;
   /*===============================================================
     Program Name:   GET_RATE_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-23
     Purpose     :   获取汇率信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   通过 GL_DAILY_RATES_V 组装汇率 JSON 数组，
                   汇率输出为 JSON 数值，日期按 yyyy-MM-dd 输出。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-23    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_RATE_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_RATE_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_RATE_JSON           VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_RATE_INFO(I_OPERATE_DATE IN DATE) IS
      /* v4.1 2026-04-23 修改说明
                                                                                                                              汇率接口直接复用 GL_DAILY_RATES_V 的业务筛选条件，
                                                                                                                              增量过滤基于 LAST_UPDATE_DATE 实现，且只传当年生效的汇率。 */
         SELECT TO_CURRENCY BASE_CURRENCY_CODE,
                FROM_CURRENCY CURRENCY_CODE,
                TO_CHAR(CONVERSION_RATE,
                        'FM9999999999999990D999999999999',
                        'NLS_NUMERIC_CHARACTERS=.,') RATE_TEXT,
                TO_CHAR(CONVERSION_DATE, 'YYYY-MM-DD') APPLY_DATE,
                'DEFAULT_SOB' SET_OF_BOOKS_CODE
           FROM GL_DAILY_RATES_V
          WHERE STATUS_CODE != 'D'
            AND VIEW_PRIVILEGE = 'Y'
            AND USER_CONVERSION_TYPE = 'Corporate'
               --AND CONVERSION_DATE >= TRUNC(SYSDATE, 'YYYY')
            AND CONVERSION_DATE >= DATE
          '2025-01-01' --测试环境数据问题，先固定一个日期，后续再评估是否调整回当年初
            AND CONVERSION_DATE < ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), 12)
            AND LAST_UPDATE_DATE >= I_OPERATE_DATE
            AND ROWNUM <= 10
          ORDER BY FROM_CURRENCY,
                   TO_CURRENCY,
                   CONVERSION_DATE DESC,
                   USER_CONVERSION_TYPE;

      TYPE T_RATE_INFO_TAB IS TABLE OF CUR_RATE_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_RATE_INFO_TAB T_RATE_INFO_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-23 修改说明
      沿用统一日志入口和返回结构，
      先记录请求日志，再进入主流程处理。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_RATE_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-23 修改说明
      入参校验通过后再解析操作时间，保持和其他增量接口一致。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_RATE_INFO(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-23 修改说明
         按批次抓取汇率数据，避免一次性全量加载。 */
         FETCH CUR_RATE_INFO BULK COLLECT
            INTO L_RATE_INFO_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_RATE_INFO_TAB.COUNT = 0;

         FOR I IN 1 .. L_RATE_INFO_TAB.COUNT
         LOOP
            /* v4.0 2026-04-23 修改说明
            L_JSON_BUFFER 只承载当前汇率对象，避免跨记录累计超出上限。 */
            L_JSON_BUFFER := NULL;

            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := ',';
            END IF;

            L_RATE_JSON := '{' || '"baseCurrencyCode":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).BASE_CURRENCY_CODE) ||
                           ',"currencyCode":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).CURRENCY_CODE) || ',"rate":' || L_RATE_INFO_TAB(I)
                          .RATE_TEXT || ',"applyDate":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).APPLY_DATE) ||
                           ',"setOfBooksCode":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).SET_OF_BOOKS_CODE) || '}';

            L_JSON_BUFFER := L_JSON_BUFFER || L_RATE_JSON;
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条汇率记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_RATE_INFO;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF CUR_RATE_INFO%ISOPEN THEN
            CLOSE CUR_RATE_INFO;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_RATE_INFO%ISOPEN THEN
            CLOSE CUR_RATE_INFO;
         END IF;

         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_RATE_INFO;

   /*===============================================================
     Program Name:   GET_PRODUCT_LINE
     Author      :   ECHIZEN
     Created     :   2026-04-17
     Purpose     :   获取产品线信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   使用 ANSI JOIN 消除逐行子查询，按批次提取并分段拼接 JSON，
                   兼顾性能、稳定性和可维护性。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_PRODUCT_LINE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME              VARCHAR2(30) := 'GET_PRODUCT_LINE';
      L_RETURN_STATUS         VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG           VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL   CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG     CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB      CLOB;
      L_JSON_BUFFER           VARCHAR2(32767);
      L_PRODUCT_LINE_CFV_JSON VARCHAR2(32767);
      L_OPERATE_DATE          DATE;
      L_TOTAL_COUNT           PLS_INTEGER := 0;
      L_IS_FIRST_RECORD       BOOLEAN := TRUE;

      CURSOR CUR_PRODUCT_LINE(I_OPERATE_DATE IN DATE) IS
      /* v4.0 2026-04-17 修改说明
                                                                              用聚合后的父级映射替代逐行相关子查询，降低 SQL 重复访问成本，
                                                                              同时保留原先“取一个父级值”的业务语义。 */
         SELECT 'product' ITEM_TYPE,
                B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                PC.PARENT_FLEX_VALUE PARENT_CODE,
                B.START_DATE_ACTIVE,
                B.END_DATE_ACTIVE,
                B.SUMMARY_FLAG IFPARENTFLAG
           FROM FND_FLEX_VALUES B
           JOIN FND_FLEX_VALUES_TL T
             ON T.FLEX_VALUE_ID = B.FLEX_VALUE_ID
           JOIN APPS.FND_FLEX_VALUE_SETS FVS
             ON FVS.FLEX_VALUE_SET_ID = B.FLEX_VALUE_SET_ID
           LEFT JOIN (SELECT FLEX_VALUE,
                             MIN(PARENT_FLEX_VALUE) PARENT_FLEX_VALUE
                        FROM FND_FLEX_VALUE_CHILDREN_V
                       GROUP BY FLEX_VALUE) PC
             ON PC.FLEX_VALUE = B.FLEX_VALUE
          WHERE FVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_PROJ'
            AND T.LANGUAGE = 'ZHS'
            AND T.DESCRIPTION NOT LIKE '%失效%'
            AND T.DESCRIPTION IS NOT NULL
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
            AND ROWNUM <= 10
          ORDER BY B.FLEX_VALUE;

      TYPE T_PRODUCT_LINE_TAB IS TABLE OF CUR_PRODUCT_LINE%ROWTYPE INDEX BY PLS_INTEGER;
      L_PRODUCT_LINE_TAB T_PRODUCT_LINE_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-18 修改说明
      先扩展返回集合，确保后续成功和异常分支都能直接写入第一个返回对象。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_PRODUCT_LINE',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-18 修改说明
      入参校验通过后再解析操作时间，避免无意义的 JSON 解析开销。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      /* v4.0 2026-04-18 修改说明
      返回数据使用临时 CLOB 承载，避免大结果集时 VARCHAR2 长度不够。 */
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_PRODUCT_LINE(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-17 修改说明
         分批提取档案数据，避免一次性 BULK COLLECT 全量数据导致 PGA 抖动。 */
         FETCH CUR_PRODUCT_LINE BULK COLLECT
            INTO L_PRODUCT_LINE_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_PRODUCT_LINE_TAB.COUNT = 0;

         FOR I IN 1 .. L_PRODUCT_LINE_TAB.COUNT
         LOOP
            /* v4.1 2026-04-22 修改说明
            L_JSON_BUFFER 改成单条产品线级别的临时缓冲，
            避免跨记录累计导致 VARCHAR2 长度超限。 */
            L_JSON_BUFFER := NULL;

            /* v4.0 2026-04-18 修改说明
            首条记录不补逗号，后续记录统一补逗号，确保拼接出的 JSON 数组格式正确。 */
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            /* v4.2 2026-04-24 修改说明
            当前仓库没有提供真实 fieldCode 映射，
            先用字段名本身作为稳定占位值输出。 */
            L_PRODUCT_LINE_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                       JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).IFPARENTFLAG) || '}' || ']';

            /* v4.2 2026-04-24 修改说明
            产品线接口存在 boolean 和数组两种原生 JSON 类型，
            这里改为手工拼装，避免公共模版把数组当字符串输出。 */
            L_JSON_BUFFER := L_JSON_BUFFER || '{' || '"costCenterCode":' ||
                             JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).ITEM_TYPE) || ',"name":' ||
                             JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).NAME) || ',"code":' ||
                             JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).CODE) ||
                             ',"parentCostCenterItemCode":' ||
                             JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).PARENT_CODE) ||
                             ',"sequenceNumber":null' || ',"managerEmployeeId":null' ||
                             ',"setOfBooksCode":null' || ',"enabled":' || CASE
                                WHEN GET_ENABLED_FLAG(P_START_DATE => L_PRODUCT_LINE_TAB(I).START_DATE_ACTIVE,
                                                      P_END_DATE   => L_PRODUCT_LINE_TAB(I).END_DATE_ACTIVE) = 'Y' THEN
                                 'true'
                                ELSE
                                 'false'
                             END || ',"publicV2":null' || ',"allTenant":true' || ',"companyCodes":null' ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_PRODUCT_LINE_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            /* v4.1 2026-04-22 修改说明
            每完成一条产品线记录就立即刷入 CLOB，
            不再等整批记录都拼完后再统一写入。 */
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条产品线记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_PRODUCT_LINE;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      /* v4.0 2026-04-18 修改说明
      主流程正常结束后统一走成功收口，日志表和返回结构同步完成闭环。 */
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         /* v4.0 2026-04-18 修改说明
         业务可预期异常走标准异常收口，不再重复拼接返回结构。 */
         IF CUR_PRODUCT_LINE%ISOPEN THEN
            CLOSE CUR_PRODUCT_LINE;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_PRODUCT_LINE%ISOPEN THEN
            CLOSE CUR_PRODUCT_LINE;
         END IF;

         /* v4.0 2026-04-17 修改说明
         未知异常统一收口到标准返回结构，并保留完整 backtrace 便于定位。 */
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_PRODUCT_LINE;
   /*===============================================================
     Program Name:   GET_ACCOUNT_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-23
     Purpose     :   获取科目信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文

     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   通过 ALPHA_GL_ACC 值集和科目类型值列表组装科目 JSON 数组，
                   布尔字段按 JSON 原生布尔输出。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-23    ECHIZEN          Creation
   ===============================================================*/
   FUNCTION GET_ACCOUNT_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_ACCOUNT_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_ACCOUNT_JSON        VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_ACCOUNT_INFO(I_OPERATE_DATE IN DATE) IS
      /* v4.0 2026-04-23 修改说明
                                                                                                                        科目接口按值集、科目名称和科目类型一次性关联取数，
                                                                                                                        增量过滤基于 FND_FLEX_VALUES.LAST_UPDATE_DATE 实现。 */
         SELECT 'ALPHA_GL_ACC' ACCOUNT_SET_CODE,
                B.FLEX_VALUE ACCOUNT_CODE,
                T.DESCRIPTION ACCOUNT_NAME,
                (SELECT FLV.MEANING
                   FROM FND_LOOKUP_VALUES FLV
                  WHERE FLV.LOOKUP_TYPE = 'ACCOUNT_TYPE'
                    AND FLV.LOOKUP_CODE = SUBSTR(B.COMPILED_VALUE_ATTRIBUTES, 5, 1)
                    AND FLV.LANGUAGE = 'ZHS'
                    AND ROWNUM = 1) ACCOUNT_TYPE,
                NULL BALANCE_DIRECTION,
                NULL REPORT_TYPE,
                NULL AUXILIARY_ACCOUNT01,
                NULL AUXILIARY_ACCOUNT02,
                NULL SUMMARY_FLAG,
                DECODE(B.ENABLED_FLAG, 'N', 'false', 'Y', 'true', 'false') ENABLED
           FROM FND_FLEX_VALUES B
           JOIN FND_FLEX_VALUES_TL T
             ON T.FLEX_VALUE_ID = B.FLEX_VALUE_ID
           JOIN APPS.FND_FLEX_VALUE_SETS FVS
             ON FVS.FLEX_VALUE_SET_ID = B.FLEX_VALUE_SET_ID
           LEFT JOIN (SELECT FLEX_VALUE,
                             MIN(PARENT_FLEX_VALUE) PARENT_FLEX_VALUE
                        FROM FND_FLEX_VALUE_CHILDREN_V
                       GROUP BY FLEX_VALUE) PC
             ON PC.FLEX_VALUE = B.FLEX_VALUE
          WHERE FVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_ACC'
            AND B.FLEX_VALUE <> '0'
            AND T.LANGUAGE = 'ZHS'
            AND T.DESCRIPTION NOT LIKE '%失效%'
            AND T.DESCRIPTION IS NOT NULL
            AND ROWNUM <= 10
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
          ORDER BY B.FLEX_VALUE;

      TYPE T_ACCOUNT_INFO_TAB IS TABLE OF CUR_ACCOUNT_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_ACCOUNT_INFO_TAB T_ACCOUNT_INFO_TAB;
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;
      /* v4.0 2026-04-23 修改说明
      沿用统一日志入口和返回结构，
      先记录请求日志，再进入主流程处理。 */
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_ACCOUNT_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /* v4.0 2026-04-23 修改说明
      入参校验通过后再解析操作时间，保持和其他增量接口一致。 */
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_ACCOUNT_INFO(L_OPERATE_DATE);
      LOOP
         /* v4.0 2026-04-23 修改说明
         按批次抓取科目数据，避免一次性全量加载。 */
         FETCH CUR_ACCOUNT_INFO BULK COLLECT
            INTO L_ACCOUNT_INFO_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_ACCOUNT_INFO_TAB.COUNT = 0;

         FOR I IN 1 .. L_ACCOUNT_INFO_TAB.COUNT
         LOOP
            /* v4.0 2026-04-23 修改说明
            L_JSON_BUFFER 只承载当前科目对象，避免跨记录累计超出上限。 */
            L_JSON_BUFFER := NULL;

            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := ',';
            END IF;

            L_ACCOUNT_JSON := '{' || '"accountSetCode":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).ACCOUNT_SET_CODE) ||
                              ',"accountCode":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).ACCOUNT_CODE) ||
                              ',"accountName":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).ACCOUNT_NAME) ||
                              ',"accountType":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).ACCOUNT_TYPE) ||
                              ',"balanceDirection":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).BALANCE_DIRECTION) ||
                              ',"reportType":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).REPORT_TYPE) ||
                              ',"auxiliaryAccount01":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).AUXILIARY_ACCOUNT01) ||
                              ',"auxiliaryAccount02":' ||
                              JSON_STRING_OR_NULL(L_ACCOUNT_INFO_TAB(I).AUXILIARY_ACCOUNT02) ||
                              ',"summaryFlag":null' || ',"enabled":' || L_ACCOUNT_INFO_TAB(I)
                             .ENABLED || '}';

            L_JSON_BUFFER := L_JSON_BUFFER || L_ACCOUNT_JSON;
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条科目记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_ACCOUNT_INFO;

      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF CUR_ACCOUNT_INFO%ISOPEN THEN
            CLOSE CUR_ACCOUNT_INFO;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_ACCOUNT_INFO%ISOPEN THEN
            CLOSE CUR_ACCOUNT_INFO;
         END IF;

         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_ACCOUNT_INFO;
END CUX_DATABASE_HEC_PKG_V2;
/
