
  CREATE OR REPLACE PACKAGE "APPS"."CUX_DATABASE_HEC_PKG_V2" IS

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
     V1.1      2026-07-03    echizen_hua      开始/结束日期按日期粒度判断，避免当天带时间误判失效。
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
     V1.1      2026-07-03    echizen_hua      开始/结束日期按日期粒度判断，避免当天带时间误判失效。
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
                   根据 LAST_UPDATE_DATE 过滤，不过滤失效数据，
                   按有效时间动态计算 enabled 状态，分批组装 JSON 返回。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    ECHIZEN          Creation
     V1.1      2026-08-27    echizen_hua      不过滤失效数据，按有效时间(START_DATE_ACTIVE/END_DATE_ACTIVE)动态计算enabled
   ===============================================================*/
   FUNCTION GET_COST_CENTER(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_CUSTOMER_INFO
     Author      :   echizen_hua
     Created     :   2026-05-25
     Purpose     :   获取客户信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00
                                              - P_CUSTOMER_CODE: 客户编码，如 GD00057（可选）
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的客户数据
                                              JSON数组元素字段结构与 GET_COST_CENTER 保持一致
     Description:
                   根据客户账号、客户地点用途和经营组织查询客户信息，
                   返回字段结构与 GET_COST_CENTER 一致，便于费控侧复用同一接收模型。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-25   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_CUSTOMER_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_COST_CENTER_BY_CODE
     Author      :   vinsion
     Created     :   2026-05-14
     Purpose     :   获取成本中心信息-根据成本中心编码
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文，包含以下字段：
                                              - P_CENTER_CODE: 成本中心编码数组，例如 ["1000250","1000251"]
                                                               传空数组或null时默认查全部数据
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   从档案库表 FND_FLEX_VALUES 查询成本中心信息，
                   当 P_CENTER_CODE 数组有值时按编码过滤，未传或传空时返回全量数据。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-14    vinsion          Creation
     V2.0      2026-05-15    vinsion          P_CENTER_CODE改为数组格式，传空默认查全部
     V3.0      2026-05-15    echizen_hua      调整为静态游标结构并统一返回格式
   ===============================================================*/
   FUNCTION GET_COST_CENTER_BY_CODE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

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
     Program Name:   GET_DETAIL_SUBJECT_INFO
     Author      :   echizen_hua
     Created     :   2026-05-25
     Purpose     :   获取明细科目信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的明细科目数据
                                              JSON数组元素字段结构参考 GET_BACKUP_SEGMENT
     Description:
                   从档案库表 FND_FLEX_VALUES 查询 ALPHA_GL_SUB 明细科目信息，
                   仅返回非父级明细值，分批组装 JSON 返回。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-25   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_DETAIL_SUBJECT_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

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
                                             - P_VENDOR_NUMBERS/vendorNumbers: 供应商编码数组，不传时查询全部增量供应商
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
                   根据 P_OPERATE_DATE 做增量过滤，可按 P_VENDOR_NUMBERS/vendorNumbers 限定供应商编码，
                   并返回嵌套银行账户数组。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-21    ECHIZEN          Creation
     V1.1      2026-05-20    echizen_hua      供应商类型编码输出前将空格替换为下划线。
     V1.2      2026-05-21    echizen_hua      供应商接口排除公司编码20的数据。
     V1.3      2026-05-21    echizen_hua      供应商银行户名直接取银行账户名称。
     V1.4      2026-05-21    echizen_hua      增加 P_VENDOR_NUMBERS 数组过滤供应商编码。
     V1.5      2026-05-21    echizen_hua      供应商银行记录仅保留有效付款工具分配。
     V1.6      2026-05-21    echizen_hua      仅同步在系统上线日(2026-01-01)仍处于有效期内的供应商主信息。
     V1.7      2026-05-29    echizen_hua      GET_VENDOR_INFO 严格按 P_OPERATE_DATE 和 P_VENDOR_NUMBERS 解析请求参数。
     V1.8      2026-07-03    echizen_hua      供应商银行按有效付款工具链路获取，避免缺少账户所有人关系时漏同步。
     V1.9      2026-07-03    echizen_hua      供应商编码数组兼容 vendorNumbers 入参。
      V1.10     2026-07-08    echizen_hua      供应商银行失效变更也触发供应商增量同步。
      V1.11     2026-07-08    echizen_hua      供应商银行今日失效记录当天仍输出。
      V1.12     2026-07-08    echizen_hua      供应商银行范围不过滤失效，状态按失效时间判断。
      V1.13     2026-07-10    echizen_hua      供应商银行仅同步供应商头层付款对象。
      V1.14     2026-08-19    echizen_hua      获取供应商信息排除员工供应商。
   ===============================================================*/
   FUNCTION GET_VENDOR_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_VENDOR_SITE_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-24
     Purpose     :   获取供应商地点层信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                              - operateDate / P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                默认为1990-01-01 00:00:00（可选）
                                              - vendorId / P_VENDOR_ID: 供应商ID，对应 APL.VENDOR_ID，精确匹配（可选）
                                              - vendorNumber / P_VENDOR_NUMBER: 供应商编码，对应 APL.SEGMENT1，精确匹配（可选）
                                              - address / P_ADDRESS: 供应商地址，对应 APS.ADDRESS_LINE1，模糊匹配（可选）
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
                   按 P_OPERATE_DATE 做增量过滤，并支持按可选参数 vendorId（精确）、
                   vendorNumber（精确）和 address（模糊）组合过滤返回 JSON 数组。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-24    ECHIZEN          Creation
     V1.1      2026-05-21    echizen_hua      供应商地点接口排除公司编码20的数据。
     V1.2      2026-07-09    echizen_hua      供应商地点失效日期兼容 PO_VENDOR_SITES_ALL。
     V1.3      2026-07-09    echizen_hua      PO_VENDOR_SITES_ALL 失效日期参与增量过滤。
     V1.4      2026-11-19    echizen_hua      新增可选参数 vendorId/P_VENDOR_ID（精确）与 address/P_ADDRESS（模糊）。
     V1.5      2026-11-19    echizen_hua      新增可选参数 vendorNumber/P_VENDOR_NUMBER（精确匹配 APL.SEGMENT1）。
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
     V1.2      2026-05-21    echizen_hua      法人实体改用经营组织默认法人上下文关联。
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

   /*===============================================================
     Program Name:   GET_BAL_JE_LINES
     Author      :   vinsion
     Created     :   2026-05-19
     Purpose     :   获取日记账分录明细行（增量推送模式）
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据
                                               -- P_PERIOD_NAME: 会计期间（精确匹配）
                                               -- P_COMPANY_CODE: 公司编码（科目段1，可选，未传或为空则不限公司）
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含日记账分录明细数据
     Description:
                   1. 增量同步：从 CUX_GL_BAL_JE_LINES_V 视图查询符合条件的已过账日记账行，
                      按 (JE_HEADER_ID, JE_LINE_NUM) 与 CUX_BAL_JE_LINES_DTL 比对，
                      不存在则增量插入，初始状态 ATTRIBUTE1='NEW'，已存在则不处理；
                   2. 增量抽取：查询 CUX_BAL_JE_LINES_DTL 中指定期间/公司且 ATTRIBUTE1='NEW' 的分录行，
                      组装为标准 JSON 数组返回；
                   3. 状态回写：将本次成功抽取的行状态批量回写为 ATTRIBUTE1='SUCCESS'，
                      记录推送时间 ATTRIBUTE2=TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS')；
                   4. 手工重置支持：若人工将历史行重置为 ATTRIBUTE1='NEW'，本方法亦能重新抽取并推送；
                   5. 业务过滤规则：仅取已过账（STATUS='P'）、科目值集第一字段为 Y（SUBSTR(COMPILED_VALUE_ATTRIBUTES,1,1)='Y'）、
                      排除费控AP发票凭证与付款凭证（SOURCE='CUX_EMS_INVOICE'）、排除费控GL直连凭证（USER_JE_SOURCE_NAME='费控导入'）、
                      过滤金额全为0/NULL的无效分录行。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-19    vinsion          Creation
     V1.1      2026-08-05    echizen_hua      去掉rownum<=10测试限制；新增P_COMPANY_CODE可选参数，支持公司+期间过滤，未传公司仅按期间过滤。
     V1.2      2026-08-05    echizen_hua      返回JSON新增账套OU(ou,SEGMENT1)与科目段(accountSegment,SEGMENT3)字段。
     V1.3      2026-08-07    echizen_hua      仅返回已过账日记账行（STATUS = 'P'）。
     V1.4      2026-08-07    echizen_hua      期间精确过滤：只返回指定会计期（原 >= 增量语义会跨期返回全部期间数据）。
     V1.5      2026-08-08    echizen_hua      科目范围过滤：仅取ALPHA_GL_ACC值集属性DETAIL_BUDGETING_ALLOWED=Y的科目分录。
     V1.6      2026-08-08    echizen_hua      排除费控AP发票凭证：排除ENTITY_CODE='AP_INVOICES'且发票SOURCE='CUX_EMS_INVOICE'的凭证行；先限定ENTITY_CODE防SOURCE_ID跨实体撞号误删。
     V1.7      2026-08-08    echizen_hua      排除费控全触点凭证：费控发票的AP付款凭证（AP_PAYMENTS经AP_INVOICE_PAYMENTS_ALL追溯发票）与费控GL直连日记账（USER_JE_SOURCE_NAME='费控导入'）。
     V1.8      2026-08-10    echizen_hua      金额字段JSON序列化修复：enteredDr/enteredCr/accountedDr/accountedCr 改经 JSON_NUMBER_OR_NULL 补前导零（网关 fastjson 无法解析 .xx 非法数字）；V1.7 AP_PAYMENTS 排除谓词改写为 NULL-safe 正向写法（ENTITY_CODE 为空行不再参与 AP_PAYMENTS 排除判定）。
     V2.0      2026-08-10    echizen_hua      缓存改造：命中 CUX_BAL_JE_LINES_CACHE 直接返回缓存报文。
     V3.0      2026-08-10    echizen_hua      只读缓存：未命中返回空数组并自动提交刷新并发请求。
     V4.0      2026-08-20    echizen_hua      取消缓存：每次实时查询返回；科目过滤改为 SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES,1,1)='Y'。
     V5.0      2026-08-20    echizen_hua      实时返回并同步刷新缓存主表和明细表；刷新失败按接口异常返回。
     V5.1      2026-08-24    echizen_hua      原币金额都为0逻辑调整：原币借贷(ENTERED_DR/ENTERED_CR)均为0时，currencyCode取对应账套本位币(GL_LEDGERS.CURRENCY_CODE)，enteredDr取accountedDr，enteredCr取accountedCr。
     V5.2      2026-08-24    echizen_hua      借贷金额全为0/NULL过滤：原币与本位币借贷金额均无有效值（全为0/NULL）的无效分录行直接过滤。
     V6.0      2026-09-01    echizen_hua      明细表增量状态流转改造：每次调用先增量刷新入表(不存在则插入，状态NEW)，仅抽取状态为NEW的分录并回写为SUCCESS，支持手工置为NEW后重新抽取。
   ===============================================================*/
   FUNCTION GET_BAL_JE_LINES(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   GET_AP_PERIOD_INFO
     Author      :   echizen_hua
     Created     :   2026-11-16
     Purpose     :   获取ERP应付/总账期间信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                               - operateDate / P_OPERATE_DATE: 查询操作日期(YYYY-MM-DD HH24:MI:SS)，
                                                                 默认为1990-01-01 00:00:00（可选）
                                               - companyCode / P_COMPANY_CODE: 公司编码（可选）
                                               - periodName / P_PERIOD_NAME: 会计期间，如 2026-11（可选）
                                               - moduleCode / P_MODULE_CODE: 模块编码，支持 AP / GL（可选，不传返回全部）
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含：
                                            - RETURN_STATUS: 返回状态
                                            - RETURN_DATA: JSON格式的ERP应付/总账期间数据
                                              JSON数组元素包含字段：
                                              companyCode, moduleCode, periodName, periodStatus,
                                              updatedBy, lastUpdateDate
     Description:
                   从 HR_OPERATING_UNITS、FND_FLEX_VALUES(ALPHA_GL_COM)、
                   GL_PERIOD_STATUSES(APPLICATION_ID IN (200, 101), 非调整期) 及 FND_USER
                   查询公司应付(AP)与总账(GL)期间开关状态信息，按增量更新日期及可选公司/期间/模块过滤，
                   分批组装 JSON 数组返回。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-11-16   echizen_hua       Creation
     V1.1      2026-11-26   echizen_hua       新增总账(GL, APPLICATION_ID=101)期间查询；返回字段增加 moduleCode(AP/GL)，入参支持可选 moduleCode/P_MODULE_CODE 过滤
   ===============================================================*/
   FUNCTION GET_AP_PERIOD_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;
END CUX_DATABASE_HEC_PKG_V2;
/



  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_DATABASE_HEC_PKG_V2" IS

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
   G_PKG_NAME CONSTANT VARCHAR2(30) := 'CUX_DATABASE_HEC_PKG_V2';
   G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DEFAULT_OPERATE_DATE CONSTANT DATE := DATE '1990-01-01';
   -- 系统上线日：供应商主信息有效日期需覆盖该日期才同步到费控
   G_GO_LIVE_DATE         CONSTANT DATE := DATE '2026-06-22';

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
     --------  ----------   ---------------    --------------------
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
                   当输入为空时返回 JSON null，
                   否则返回完成转义并带双引号的 JSON 字符串。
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
                   当输入为空时返回 JSON null，
                   否则返回标准 JSON 数字字面量。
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
     Program Name:   GET_OPERATE_DATE
     Author      :   echizen
     Created     :   2026-04-17
     Purpose     :   解析请求中的操作日期
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文
     Return     :   DATE                   -- 解析后的操作日期
     Description:
                   从请求 JSON 中读取 operateDate，兼容旧字段 P_OPERATE_DATE，未传时使用默认日期。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    echizen          Creation
     V1.1      2026-05-21    echizen_hua      增加 operateDate 入参兼容。
   ===============================================================*/
   FUNCTION GET_OPERATE_DATE(P_REQUEST_DATA IN CLOB) RETURN DATE IS
      L_JSON_DATA         JSON;
      L_OPERATE_DATE_TEXT VARCHAR2(50);

      -- 1 开始主流程
   BEGIN
      L_JSON_DATA         := JSON(P_REQUEST_DATA);
      -- 1.1 优先解析新入参 operateDate，兼容旧字段 P_OPERATE_DATE
      L_OPERATE_DATE_TEXT := JSON_EXT.GET_STRING(L_JSON_DATA, 'operateDate');
      IF L_OPERATE_DATE_TEXT IS NULL THEN
         L_OPERATE_DATE_TEXT := JSON_EXT.GET_STRING(L_JSON_DATA, 'P_OPERATE_DATE');
      END IF;
      IF L_OPERATE_DATE_TEXT IS NULL THEN
         RETURN G_DEFAULT_OPERATE_DATE;
      END IF;
      RETURN TO_DATE(L_OPERATE_DATE_TEXT, 'YYYY-MM-DD HH24:MI:SS');

      -- 2 进入异常处理流程
   EXCEPTION
      WHEN OTHERS THEN

         -- 3 判断当前业务条件
         IF SQLCODE IN (-1841, -1843, -1858, -1861) THEN

            -- 4 返回业务校验错误
            RAISE_APPLICATION_ERROR(-20001, 'operateDate格式错误，要求YYYY-MM-DD HH24:MI:SS');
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

      -- 1 开始主流程
   BEGIN
      IF NVL(TRUNC(P_START_DATE), TRUNC(SYSDATE)) <= TRUNC(SYSDATE) AND
         NVL(TRUNC(P_END_DATE), TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE) THEN

         -- 2 返回处理结果
         RETURN 'Y';
      END IF;

      -- 3 返回处理结果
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

      -- 1 开始主流程
   BEGIN

      -- 2 返回处理结果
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

      -- 1 开始主流程
   BEGIN

      -- 2 填充接口日志字段
      P_LOG_REC.PACKAGE_NAME := G_PKG_NAME;

      -- 3 填充接口日志字段
      P_LOG_REC.FUNCTION_NAME := P_API_NAME;

      -- 4 填充接口日志字段
      P_LOG_REC.REQ_MSG := P_REQ_MSG;

      -- 5 填充接口日志字段
      P_LOG_REC.STATUS := 'R';

      -- 6 填充接口日志字段
      P_LOG_REC.SOURCE_CODE := P_SOURCE_CODE;

      -- 7 填充接口日志字段
      P_LOG_REC.REQUEST_ID := G_REQUEST_ID;

      -- 8 写入或更新接口日志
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

      -- 2 开始主流程
   BEGIN

      -- 3 填充接口日志字段
      P_LOG_REC.RET_MSG := P_RETURN_DATA;

      -- 4 填充接口日志字段
      P_LOG_REC.STATUS := FND_API.G_RET_STS_SUCCESS;

      -- 5 填充接口日志字段
      P_LOG_REC.ERR_MSG := NULL;

      -- 6 写入或更新接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');

      -- 7 组装标准返回结果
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

      -- 2 开始主流程
   BEGIN

      -- 3 填充接口日志字段
      P_LOG_REC.RET_MSG := '{"RETURN_STATUS":"' || ESCAPE_JSON_TEXT(P_RETURN_STATUS) ||
                           '","RETURN_DATA":"' || ESCAPE_JSON_TEXT(P_RETURN_MESG) || '"}';

      -- 4 填充接口日志字段
      P_LOG_REC.STATUS := P_RETURN_STATUS;

      -- 5 填充接口日志字段
      P_LOG_REC.ERR_MSG := SUBSTR(P_RETURN_MESG, 1, 2000);

      -- 6 写入或更新接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');

      -- 7 组装标准返回结果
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

      -- 1 开始主流程
   BEGIN

      -- 2 判断当前业务条件并追加缓冲
      IF P_BUFFER IS NOT NULL THEN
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

         -- 1 开始主流程
      BEGIN

         -- 2 判断当前业务条件
         IF P_KEY IS NOT NULL THEN

            -- 3 判断当前业务条件
            IF L_JSON_TEXT <> '{' THEN
               L_JSON_TEXT := L_JSON_TEXT || ',';
            END IF;

            -- 4 判断当前业务条件
            IF P_VALUE IS NULL THEN
               L_JSON_TEXT := L_JSON_TEXT || '"' || ESCAPE_JSON_TEXT(P_KEY) || '":null';
            ELSE
               L_JSON_TEXT := L_JSON_TEXT || '"' || ESCAPE_JSON_TEXT(P_KEY) || '":"' ||
                              ESCAPE_JSON_TEXT(P_VALUE) || '"';
            END IF;
         END IF;
      END APPEND_JSON_PAIR;

      -- 5 开始主流程
   BEGIN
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

            -- 6 返回处理结果
            RETURN L_JSON_TEXT;
         ELSE

            -- 7 返回业务校验错误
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
                   不过滤失效数据，按有效时间(START_DATE_ACTIVE/END_DATE_ACTIVE)动态计算 enabled 状态。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-17    ECHIZEN          Creation
     V1.1      2026-08-27    echizen_hua      不过滤失效数据，按有效时间(START_DATE_ACTIVE/END_DATE_ACTIVE)动态计算enabled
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
         SELECT 'costCenter' ITEM_TYPE,
                B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                --PC.PARENT_FLEX_VALUE PARENT_CODE,
                NULL PARENT_CODE,
                B.START_DATE_ACTIVE,
                B.END_DATE_ACTIVE,
                B.SUMMARY_FLAG IFPARENTFLAG,
                FFV.FLEX_VALUE EXPENSEPROPERTY
         --FFV.DESCRIPTION EXPENSEPROPERTY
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
            AND NVL(B.SUMMARY_FLAG, 'N') = 'N'
            AND T.LANGUAGE = 'ZHS'
            -- V1.1 不在此处按 ENABLED_FLAG 或有效日期过滤失效数据，全量/增量查出后统一在 JSON 序列化时按有效时间动态计算 enabled
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
          ORDER BY B.FLEX_VALUE;

      TYPE T_COST_CENTER_TAB IS TABLE OF CUR_COST_CENTER%ROWTYPE INDEX BY PLS_INTEGER;
      L_COST_CENTER_TAB T_COST_CENTER_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_COST_CENTER',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_COST_CENTER(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_COST_CENTER BULK COLLECT
            INTO L_COST_CENTER_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_COST_CENTER_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_COST_CENTER_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            -- 21 拼装扩展字段JSON数组
            L_COST_CENTER_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).IFPARENTFLAG) || '},' ||
                                      '{"fieldCode":"EXPENSEPROPERTY","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).EXPENSEPROPERTY) || '}' || ']';

            -- 22 设置JSON输出缓冲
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
                             END || ',"publicV2":true' || ',"allTenant":true' || ',"companyCodes":null' ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_COST_CENTER_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            -- 23 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 24 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 25 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 26 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条成本中心记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 27 关闭业务数据游标
      CLOSE CUR_COST_CENTER;

      -- 28 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 29 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 31 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 32 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 33 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 34 异常时检查游标状态
         IF CUR_COST_CENTER%ISOPEN THEN

            -- 35 关闭业务数据游标
            CLOSE CUR_COST_CENTER;
         END IF;

         -- 36 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 38 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 39 异常时检查游标状态
         IF CUR_COST_CENTER%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_COST_CENTER;
         END IF;

         -- 41 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 42 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 43 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 44 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 46 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_COST_CENTER;

   /*===============================================================
     Program Name:   GET_CUSTOMER_INFO
     Author      :   echizen_hua
     Created     :   2026-05-25
     Purpose     :   获取客户信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   按客户编码查询客户信息，返回字段结构与 GET_COST_CENTER 保持一致。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-25   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_CUSTOMER_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_CUSTOMER_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_CUSTOMER_CODE       VARCHAR2(50);
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_CUSTOMER_INFO(I_OPERATE_DATE  IN DATE,
                               I_CUSTOMER_CODE IN VARCHAR2) IS
         SELECT 'customer' ITEM_TYPE,
                BASE_DATA.CODE,
                BASE_DATA.NAME,
                NULL PARENT_CODE,
                NULL START_DATE_ACTIVE,
                NULL END_DATE_ACTIVE,
                NULL IFPARENTFLAG,
                NULL EXPENSEPROPERTY,
                CASE
                   WHEN BASE_DATA.STATUS = 'A' THEN
                    'true'
                   ELSE
                    'false'
                END ENABLED_JSON,
                NVL('[' ||
                    LISTAGG('"' || BASE_DATA.COMPANY_CODE || '"', ',')
                    WITHIN GROUP(ORDER BY BASE_DATA.COMPANY_CODE) || ']',
                    '[]') COMPANY_CODES_JSON
           FROM (SELECT DISTINCT HCA.ACCOUNT_NUMBER CODE,
                                 HP.PARTY_NAME NAME,
                                 HOU.SHORT_CODE COMPANY_CODE,
                                 HCA.STATUS STATUS
                   FROM HZ_CUST_ACCOUNTS       HCA,
                        HZ_PARTIES             HP,
                        HZ_PARTY_SITES         HPS,
                        HZ_CUST_SITE_USES_ALL  HCSU,
                        HZ_CUST_ACCT_SITES_ALL HCAS,
                        HR_OPERATING_UNITS     HOU,
                        FND_FLEX_VALUES        FFV
                  WHERE HCA.PARTY_ID = HP.PARTY_ID
                    AND HP.PARTY_ID = HPS.PARTY_ID
                    AND HPS.PARTY_SITE_ID = HCAS.PARTY_SITE_ID
                    AND HCAS.CUST_ACCT_SITE_ID = HCSU.CUST_ACCT_SITE_ID
                    AND HCSU.ORG_ID = HOU.ORGANIZATION_ID
                       -- 10.1 公司编码必须落在 ALPHA_GL_COM 值集(1015871)内，过滤 10/20/30 等非法人账套经营组织
                    AND HOU.SHORT_CODE = FFV.FLEX_VALUE
                    AND FFV.FLEX_VALUE_SET_ID = 1015871
                       -- 10.2 客户主数据仅同步有效状态，过滤停用客户
                    --AND HCA.STATUS = 'A'
                       -- 10.3 客户及关联地点、公司编码任一维护后进入增量同步
                    AND (HCA.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                        HP.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                        HPS.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                        HCSU.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                        HCAS.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                        FFV.LAST_UPDATE_DATE >= I_OPERATE_DATE)
                    AND (I_CUSTOMER_CODE IS NULL OR HCA.ACCOUNT_NUMBER = I_CUSTOMER_CODE)) BASE_DATA
          GROUP BY BASE_DATA.CODE,
                   BASE_DATA.NAME,
                   BASE_DATA.STATUS
          ORDER BY BASE_DATA.CODE;

      TYPE T_CUSTOMER_INFO_TAB IS TABLE OF CUR_CUSTOMER_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_CUSTOMER_INFO_TAB T_CUSTOMER_INFO_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_CUSTOMER_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 解析客户编码过滤条件
      BEGIN
         L_CUSTOMER_CODE := JSON_EXT.GET_STRING(JSON(P_REQUEST_DATA), 'P_CUSTOMER_CODE');
      EXCEPTION
         WHEN OTHERS THEN
            L_CUSTOMER_CODE := NULL;
      END;

      -- 11 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS') ||
                                '，客户编码=' || NVL(L_CUSTOMER_CODE, 'ALL'));

      -- 12 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 13 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_CUSTOMER_INFO(L_OPERATE_DATE, L_CUSTOMER_CODE);

      -- 14 循环处理业务数据
      LOOP

         -- 15 批量读取游标数据
         FETCH CUR_CUSTOMER_INFO BULK COLLECT
            INTO L_CUSTOMER_INFO_TAB LIMIT G_FETCH_LIMIT;

         -- 16 无数据时退出循环
         EXIT WHEN L_CUSTOMER_INFO_TAB.COUNT = 0;

         -- 17 逐条处理当前批次记录
         FOR I IN 1 .. L_CUSTOMER_INFO_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            -- 21 设置JSON输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || '{' || '"costCenterCode":' ||
                             JSON_STRING_OR_NULL(L_CUSTOMER_INFO_TAB(I).ITEM_TYPE) || ',"name":' ||
                             JSON_STRING_OR_NULL(L_CUSTOMER_INFO_TAB(I).NAME) || ',"code":' ||
                             JSON_STRING_OR_NULL(L_CUSTOMER_INFO_TAB(I).CODE) ||
                             ',"parentCostCenterItemCode":' ||
                             JSON_STRING_OR_NULL(L_CUSTOMER_INFO_TAB(I).PARENT_CODE) ||
                             ',"sequenceNumber":null' || ',"managerEmployeeId":null' ||
                             ',"setOfBooksCode":null' || ',"enabled":' || L_CUSTOMER_INFO_TAB(I).ENABLED_JSON ||
                             ',"publicV2":true' || ',"allTenant":false' || ',"companyCodes":' ||
                             L_CUSTOMER_INFO_TAB(I).COMPANY_CODES_JSON ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":[]' ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            -- 22 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 23 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 24 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 25 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条客户记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 26 关闭业务数据游标
      CLOSE CUR_CUSTOMER_INFO;

      -- 27 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 28 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 29 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 30 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF CUR_CUSTOMER_INFO%ISOPEN THEN
            CLOSE CUR_CUSTOMER_INFO;
         END IF;

         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         IF CUR_CUSTOMER_INFO%ISOPEN THEN
            CLOSE CUR_CUSTOMER_INFO;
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
   END GET_CUSTOMER_INFO;

   /*===============================================================
     Program Name:   GET_COST_CENTER_BY_CODE
     Author      :   vinsion
     Created     :   2026-05-14
     Purpose     :   获取成本中心信息-根据成本中心编码
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文，包含以下字段：
                                              - P_CENTER_CODE: 成本中心编码数组，例如 ["1000250","1000251"]
                                                               传空数组或null时默认查全部数据
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   从档案库表 FND_FLEX_VALUES 查询成本中心信息，
                   当 P_CENTER_CODE 数组有值时按编码过滤，未传或传空时返回全量数据。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-14    vinsion          Creation
     V2.0      2026-05-15    vinsion          P_CENTER_CODE改为数组格式，传空默认查全部
     V3.0      2026-05-15    echizen_hua      调整为静态游标结构并统一返回格式
   ===============================================================*/
   FUNCTION GET_COST_CENTER_BY_CODE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME             VARCHAR2(30) := 'GET_COST_CENTER_BY_CODE';
      L_RETURN_STATUS        VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG          VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL  CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG    CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB     CLOB;
      L_JSON_BUFFER          VARCHAR2(32767);
      L_COST_CENTER_CFV_JSON VARCHAR2(32767);
      L_JSON_DATA            JSON;
      L_JSON_LIST            JSON_LIST;
      L_CENTER_CODE          VARCHAR2(150);
      L_CENTER_CODE_STR      VARCHAR2(32767);
      L_CODE_COUNT           PLS_INTEGER := 0;
      L_TOTAL_COUNT          PLS_INTEGER := 0;
      L_IS_FIRST_RECORD      BOOLEAN := TRUE;

      CURSOR CUR_COST_CENTER_BY_CODE(I_CENTER_CODE_STR IN VARCHAR2) IS
         SELECT 'costCenter' ITEM_TYPE,
                B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                PC.PARENT_FLEX_VALUE PARENT_CODE,
                B.START_DATE_ACTIVE,
                B.END_DATE_ACTIVE,
                B.SUMMARY_FLAG IFPARENTFLAG,
                FFV.DESCRIPTION EXPENSEPROPERTY,
                B.ATTRIBUTE12 DEVCOSTCENTER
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
            --AND T.DESCRIPTION NOT LIKE '%失效%'
            --AND T.DESCRIPTION IS NOT NULL
            AND (I_CENTER_CODE_STR IS NULL OR
                INSTR(I_CENTER_CODE_STR, ',' || B.FLEX_VALUE || ',') > 0)
          ORDER BY B.FLEX_VALUE;
      TYPE T_COST_CENTER_TAB IS TABLE OF CUR_COST_CENTER_BY_CODE%ROWTYPE INDEX BY PLS_INTEGER;
      L_COST_CENTER_TAB T_COST_CENTER_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_COST_CENTER',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析成本中心编码数组条件
      L_JSON_DATA := JSON(P_REQUEST_DATA);

      -- 10 解析成本中心编码数组
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'P_CENTER_CODE');
      EXCEPTION
         WHEN OTHERS THEN
            L_JSON_LIST := NULL;
      END;

      IF L_JSON_LIST IS NOT NULL AND L_JSON_LIST.COUNT > 0 THEN

         -- 11 循环解析成本中心编码数组
         FOR I IN 1 .. L_JSON_LIST.COUNT
         LOOP
            L_CENTER_CODE := JSON_EXT.GET_STRING(L_JSON_DATA, 'P_CENTER_CODE[' || I || ']');
            IF L_CENTER_CODE IS NOT NULL THEN
               L_CENTER_CODE := TRIM(L_CENTER_CODE);
               IF L_CENTER_CODE IS NOT NULL THEN

                  -- 12 累计成本中心编码数量
                  L_CODE_COUNT := L_CODE_COUNT + 1;
                  IF L_CENTER_CODE_STR IS NULL THEN

                     -- 13 初始化成本中心过滤串
                     L_CENTER_CODE_STR := ',' || REPLACE(L_CENTER_CODE, ',', '') || ',';
                  ELSE

                     -- 14 追加成本中心过滤串
                     L_CENTER_CODE_STR := L_CENTER_CODE_STR || REPLACE(L_CENTER_CODE, ',', '') || ',';
                  END IF;
               END IF;
            END IF;
         END LOOP;
      ELSE

         -- 15 兼容旧格式单值字符串
         BEGIN
            L_CENTER_CODE := JSON_EXT.GET_STRING(L_JSON_DATA, 'P_CENTER_CODE');
         EXCEPTION
            WHEN OTHERS THEN
               L_CENTER_CODE := NULL;
         END;

         IF L_CENTER_CODE IS NOT NULL THEN
            L_CENTER_CODE := TRIM(L_CENTER_CODE);
            IF L_CENTER_CODE IS NOT NULL THEN

               -- 16 初始化单值成本中心过滤串
               L_CODE_COUNT      := 1;
               L_CENTER_CODE_STR := ',' || REPLACE(L_CENTER_CODE, ',', '') || ',';
            END IF;
         END IF;
      END IF;

      -- 17 记录处理节点日志
      IF L_CODE_COUNT > 0 THEN
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 成本中心编码数量=' || L_CODE_COUNT);
      ELSE
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 成本中心编码为空，查询全部数据');
      END IF;

      -- 18 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 19 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_COST_CENTER_BY_CODE(L_CENTER_CODE_STR);

      -- 20 循环处理业务数据
      LOOP

         -- 21 批量读取游标数据
         FETCH CUR_COST_CENTER_BY_CODE BULK COLLECT
            INTO L_COST_CENTER_TAB LIMIT G_FETCH_LIMIT;

         -- 22 无数据时退出循环
         EXIT WHEN L_COST_CENTER_TAB.COUNT = 0;

         -- 23 逐条处理当前批次记录
         FOR I IN 1 .. L_COST_CENTER_TAB.COUNT
         LOOP

            -- 24 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 25 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 26 设置JSON输出缓冲
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            -- 27 拼装扩展字段JSON数组
            L_COST_CENTER_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).IFPARENTFLAG) || '},' ||
                                      '{"fieldCode":"EXPENSEPROPERTY","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).EXPENSEPROPERTY) || '},' ||
                                      '{"fieldCode":"DEVCOSTCENTER","value":' ||
                                      JSON_STRING_OR_NULL(L_COST_CENTER_TAB(I).DEVCOSTCENTER) || '}' || ']';

            -- 28 设置JSON输出缓冲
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
                             END || ',"publicV2":true' || ',"allTenant":true' || ',"companyCodes":null' ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_COST_CENTER_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            -- 29 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 30 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 31 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 32 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条成本中心记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 33 关闭业务数据游标
      CLOSE CUR_COST_CENTER_BY_CODE;

      -- 34 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 35 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 36 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 37 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 38 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 39 异常时检查游标状态
         IF CUR_COST_CENTER_BY_CODE%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_COST_CENTER_BY_CODE;
         END IF;

         -- 41 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 42 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 43 异常时检查游标状态
         IF CUR_COST_CENTER_BY_CODE%ISOPEN THEN

            -- 44 关闭业务数据游标
            CLOSE CUR_COST_CENTER_BY_CODE;
         END IF;

         -- 45 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 46 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 47 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 48 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 49 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_COST_CENTER_BY_CODE;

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
         SELECT 'backup' ITEM_TYPE,
                SUBSTR(FVS.FLEX_VALUE_SET_NAME, -3, 3) || '_' || B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                --PC.PARENT_FLEX_VALUE PARENT_CODE,
                NULL PARENT_CODE,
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
            --AND B.FLEX_VALUE <> '0'
            AND NVL(B.SUMMARY_FLAG,'N') = 'N'
            AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
            AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
            AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
            AND T.LANGUAGE = 'ZHS'
            --AND T.DESCRIPTION NOT LIKE '%失效%'
            --AND T.DESCRIPTION IS NOT NULL
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
            --AND ROWNUM <= 10
          ORDER BY B.FLEX_VALUE;
      TYPE T_BACKUP_SEGMENT_TAB IS TABLE OF CUR_BACKUP_SEGMENT%ROWTYPE INDEX BY PLS_INTEGER;
      L_BACKUP_SEGMENT_TAB T_BACKUP_SEGMENT_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_BACKUP_SEGMENT',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_BACKUP_SEGMENT(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_BACKUP_SEGMENT BULK COLLECT
            INTO L_BACKUP_SEGMENT_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_BACKUP_SEGMENT_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_BACKUP_SEGMENT_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            -- 21 拼装扩展字段JSON数组
            L_BACKUP_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                 JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).IFPARENTFLAG) || '}' || ']';

            -- 22 设置JSON输出缓冲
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
                             END || ',"publicV2":true' || ',"allTenant":false' || ',"companyCodes":[' ||
                             JSON_STRING_OR_NULL(L_BACKUP_SEGMENT_TAB(I).SETOFBOOKSCODE) ||
                             '],"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_BACKUP_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            -- 23 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 24 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 25 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 26 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条备用段记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 27 关闭业务数据游标
      CLOSE CUR_BACKUP_SEGMENT;

      -- 28 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 29 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 31 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 32 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 33 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 34 异常时检查游标状态
         IF CUR_BACKUP_SEGMENT%ISOPEN THEN

            -- 35 关闭业务数据游标
            CLOSE CUR_BACKUP_SEGMENT;
         END IF;

         -- 36 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 38 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 39 异常时检查游标状态
         IF CUR_BACKUP_SEGMENT%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_BACKUP_SEGMENT;
         END IF;

         -- 41 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 42 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 43 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 44 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 46 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_BACKUP_SEGMENT;

   /*===============================================================
     Program Name:   GET_DETAIL_SUBJECT_INFO
     Author      :   echizen_hua
     Created     :   2026-05-25
     Purpose     :   获取明细科目信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   参考备用段接口实现明细科目查询，
                   主要区别是值集过滤条件改为 ALPHA_GL_SUB%，
                   返回 JSON 中 COSTCENTERCODE 固定传 detail。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-25   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_DETAIL_SUBJECT_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_DETAIL_SUBJECT_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_DETAIL_CFV_JSON     VARCHAR2(32767);
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_DETAIL_SUBJECT(I_OPERATE_DATE IN DATE) IS
         SELECT 'detail' ITEM_TYPE,
                SUBSTR(FVS.FLEX_VALUE_SET_NAME, -3, 3) || '_' || B.FLEX_VALUE CODE,
                B.FLEX_VALUE,
                T.DESCRIPTION NAME,
                --PC.PARENT_FLEX_VALUE PARENT_CODE,
                NULL PARENT_CODE,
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
          WHERE FVS.FLEX_VALUE_SET_NAME LIKE 'ALPHA_GL_SUB%'
            --AND B.FLEX_VALUE <> '0'
            AND NVL(B.SUMMARY_FLAG, 'N') = 'N'
            AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
            AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
            AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
            AND T.LANGUAGE = 'ZHS'
            --AND T.DESCRIPTION NOT LIKE '%失效%'
            --AND T.DESCRIPTION IS NOT NULL
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
            --AND ROWNUM <= 10
          ORDER BY B.FLEX_VALUE;
      TYPE T_DETAIL_SUBJECT_TAB IS TABLE OF CUR_DETAIL_SUBJECT%ROWTYPE INDEX BY PLS_INTEGER;
      L_DETAIL_SUBJECT_TAB T_DETAIL_SUBJECT_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_DETAIL_SUBJECT_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析请求操作时间，当前 SQL 保持用户提供口径，未启用增量过滤
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_DETAIL_SUBJECT(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_DETAIL_SUBJECT BULK COLLECT
            INTO L_DETAIL_SUBJECT_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_DETAIL_SUBJECT_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_DETAIL_SUBJECT_TAB.COUNT
         LOOP

            -- 17 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 18 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 19 设置JSON输出缓冲
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            -- 20 拼装扩展字段JSON数组，保留明细科目父级标识便于费控侧识别
            L_DETAIL_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                 JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).IFPARENTFLAG) || '}' || ']';

            -- 21 设置JSON输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || '{' || '"costCenterCode":' ||
                             JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).ITEM_TYPE) || ',"name":' ||
                             JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).NAME) || ',"code":' ||
                             JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).CODE) ||
                             ',"parentCostCenterItemCode":' ||
                             JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).PARENT_CODE) ||
                             ',"sequenceNumber":null' || ',"managerEmployeeId":null' || ',"setOfBooksCode":' ||
                             JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).SETOFBOOKSCODE) || ',"enabled":' || CASE
                                WHEN GET_ENABLED_FLAG(P_START_DATE => L_DETAIL_SUBJECT_TAB(I).START_DATE_ACTIVE,
                                                      P_END_DATE   => L_DETAIL_SUBJECT_TAB(I).END_DATE_ACTIVE) = 'Y' THEN
                                 'true'
                                ELSE
                                 'false'
                             END || ',"publicV2":true' || ',"allTenant":false' || ',"companyCodes":[' ||
                             JSON_STRING_OR_NULL(L_DETAIL_SUBJECT_TAB(I).SETOFBOOKSCODE) ||
                             '],"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_DETAIL_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            -- 22 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 23 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 24 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 25 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条明细科目记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 26 关闭业务数据游标
      CLOSE CUR_DETAIL_SUBJECT;

      -- 27 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 28 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 29 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 30 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 31 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 32 异常时检查游标状态
         IF CUR_DETAIL_SUBJECT%ISOPEN THEN

            -- 33 关闭业务数据游标
            CLOSE CUR_DETAIL_SUBJECT;
         END IF;

         -- 34 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 35 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 36 异常时检查游标状态
         IF CUR_DETAIL_SUBJECT%ISOPEN THEN

            -- 37 关闭业务数据游标
            CLOSE CUR_DETAIL_SUBJECT;
         END IF;

         -- 38 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 39 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 40 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 41 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 42 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_DETAIL_SUBJECT_INFO;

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
                   可按 P_VENDOR_NUMBERS/vendorNumbers 限定供应商编码，再按供应商维度补充银行账户数组，
                   最终返回供应商 JSON 数组。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-21    ECHIZEN          Creation
     V1.1      2026-05-20    echizen_hua      供应商类型编码输出前将空格替换为下划线。
     V1.2      2026-05-21    echizen_hua      供应商接口排除公司编码20的数据。
     V1.3      2026-05-21    echizen_hua      供应商银行户名直接取银行账户名称。
     V1.4      2026-05-21    echizen_hua      增加 P_VENDOR_NUMBERS 数组过滤供应商编码。
     V1.5      2026-05-21    echizen_hua      供应商银行记录仅保留有效付款工具分配。
     V1.6      2026-05-21    echizen_hua      仅同步在系统上线日(2026-01-01)仍处于有效期内的供应商主信息。
     V1.7      2026-05-29    echizen_hua      GET_VENDOR_INFO 严格按 P_OPERATE_DATE 和 P_VENDOR_NUMBERS 解析请求参数。
     V1.8      2026-07-03    echizen_hua      供应商银行按有效付款工具链路获取，避免缺少账户所有人关系时漏同步。
     V1.9      2026-07-03    echizen_hua      供应商编码数组兼容 vendorNumbers 入参。
     V1.14     2026-08-19    echizen_hua      获取供应商信息排除员工供应商。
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
      L_JSON_DATA           JSON;
      L_JSON_LIST           JSON_LIST;
      L_OPERATE_DATE_TEXT   VARCHAR2(50);
      L_VENDOR_NUMBER       VARCHAR2(150);
      L_VENDOR_NUMBER_FIELD VARCHAR2(30) := 'P_VENDOR_NUMBERS';
      L_VENDOR_NUMBER_STR   VARCHAR2(32767);
      L_VENDOR_NUMBER_COUNT PLS_INTEGER := 0;
      L_OPERATE_DATE        DATE;
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_TOTAL_BANK_COUNT    PLS_INTEGER := 0;
      L_BANK_COUNT          PLS_INTEGER;

      CURSOR CUR_VENDOR_MAIN(I_OPERATE_DATE      IN DATE,
                             I_VENDOR_NUMBER_STR IN VARCHAR2) IS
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
                  NULL COMPANY_CODE,
                  ROW_NUMBER() OVER(PARTITION BY ASSA.VENDOR_ID ORDER BY ASSA.LAST_UPDATE_DATE DESC NULLS LAST, ASSA.VENDOR_SITE_ID DESC) RN
             FROM AP_SUPPLIER_SITES_ALL ASSA
             JOIN HR_OPERATING_UNITS HOU
               ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
            WHERE HOU.DATE_TO IS NULL
              -- 1.1 供应商接口排除公司编码20，避免向HEC同步该公司口径的供应商数据
              AND NVL(HOU.SHORT_CODE, '#') <> '20'),
         -- 1.5 按供应商有效地点聚合非20公司编码的SHORT_CODE，输出JSON数组格式；
         --     使用 DISTINCT 子查询去重，避免地点重复导致 LISTAGG 溢出
         COMPANY_CODE_INFO AS
          (SELECT VENDOR_ID,
                  '[' || LISTAGG('"' || SHORT_CODE || '"', ',') WITHIN GROUP(ORDER BY SHORT_CODE) || ']' RELEVANCE_COMPANY_CODE_LIST
             FROM (SELECT DISTINCT ASSA.VENDOR_ID, HOU.SHORT_CODE SHORT_CODE
                      FROM AP_SUPPLIER_SITES_ALL ASSA
                      JOIN HR_OPERATING_UNITS HOU
                        ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
                      WHERE HOU.DATE_TO IS NULL
                        AND HOU.SHORT_CODE IS NOT NULL
                        -- 1.5.1 聚合公司编码同样排除20，并排除已失效供应商地点
                        AND HOU.SHORT_CODE <> '20'
                        AND NVL(ASSA.INACTIVE_DATE, SYSDATE + 1) >= SYSDATE)
            GROUP BY VENDOR_ID)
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
                NULL ADDRESS,
                NULL NOTES,
                NULL CUSTOM_FORM_VALUES,
                TO_CHAR(ASS.START_DATE_ACTIVE, 'YYYY-MM-DD HH24:MI:SS') EFFECTIVE_DATE,
                TO_CHAR(ASS.END_DATE_ACTIVE, 'YYYY-MM-DD HH24:MI:SS') EXPIRED_DATE,
                -- 1.1 供应商类型编码输出前统一将空格替换为下划线，满足费控编码格式要求
                REPLACE(PV.VENDOR_TYPE_LOOKUP_CODE, ' ', '_') VENDOR_TYPE_CODE,
                NULL VENDOR_PAYMENT_LIST,
                NULL OWNER_EMPLOYEE_ID,
                NULL COUNTRY_CODE,
                NULL UNSUPPORTED_OPERATIONS,
                CCI.RELEVANCE_COMPANY_CODE_LIST,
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
           LEFT JOIN COMPANY_CODE_INFO CCI
             ON CCI.VENDOR_ID = ASS.VENDOR_ID
           LEFT JOIN ZX_PARTY_TAX_PROFILE ZPT
             ON ZPT.PARTY_ID = HP.PARTY_ID
            AND ZPT.PARTY_TYPE_CODE = 'THIRD_PARTY'
          WHERE 1 = 1
            -- 1.14 排除员工供应商，避免向费控同步员工供应商主信息
            AND NVL(PV.VENDOR_TYPE_LOOKUP_CODE, '#') <> 'EMPLOYEE'
            -- 1.4 仅同步在系统上线日(G_GO_LIVE_DATE)仍处于有效期内的供应商主信息，
            --     即 START_DATE_ACTIVE <= 上线日 <= END_DATE_ACTIVE
            --AND NVL(ASS.START_DATE_ACTIVE, G_GO_LIVE_DATE)     <= G_GO_LIVE_DATE
            AND NVL(ASS.END_DATE_ACTIVE,   G_GO_LIVE_DATE + 1) >= G_GO_LIVE_DATE
            AND (I_VENDOR_NUMBER_STR IS NULL OR
                INSTR(I_VENDOR_NUMBER_STR, ',' || PV.SEGMENT1 || ',') > 0)
            AND EXISTS
          (SELECT 1
                   FROM AP_SUPPLIER_SITES_ALL ASSA
                   JOIN HR_OPERATING_UNITS HOU
                     ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
                  WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
                    AND HOU.DATE_TO IS NULL
                    -- 1.2 供应商存在性判断仅保留非20公司编码的有效地点
                    AND NVL(HOU.SHORT_CODE, '#') <> '20')
            AND (PV.LAST_UPDATE_DATE > I_OPERATE_DATE OR ASS.LAST_UPDATE_DATE > I_OPERATE_DATE OR
                NVL(ZPT.LAST_UPDATE_DATE, G_DEFAULT_OPERATE_DATE) > I_OPERATE_DATE OR EXISTS
                 (SELECT 1
                    FROM AP_SUPPLIER_SITES_ALL ASSA
                    JOIN HR_OPERATING_UNITS HOU
                      ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
                   WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
                     AND HOU.DATE_TO IS NULL
                     -- 1.3 供应商增量触发仅统计非20公司编码的地点变更
                     AND NVL(HOU.SHORT_CODE, '#') <> '20'
                     AND ASSA.LAST_UPDATE_DATE > I_OPERATE_DATE) OR EXISTS
                 (SELECT 1
                    FROM IBY_EXTERNAL_PAYEES_ALL EPA
                    JOIN IBY_PMT_INSTR_USES_ALL PIU
                      ON PIU.EXT_PMT_PARTY_ID = EPA.EXT_PAYEE_ID
                   JOIN IBY_EXT_BANK_ACCOUNTS IEBA
                     ON IEBA.EXT_BANK_ACCOUNT_ID = PIU.INSTRUMENT_ID
                   WHERE EPA.PAYEE_PARTY_ID = ASS.PARTY_ID
                      -- 1.4 供应商银行增量仅统计头层付款对象，排除供应商地点层银行变更。
                      AND EPA.SUPPLIER_SITE_ID IS NULL
                      AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
                      AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS'
                      AND (EPA.LAST_UPDATE_DATE > I_OPERATE_DATE OR
                          PIU.LAST_UPDATE_DATE > I_OPERATE_DATE OR
                          IEBA.LAST_UPDATE_DATE > I_OPERATE_DATE)))
         --AND ROWNUM <= 10
          ORDER BY PV.SEGMENT1;

      TYPE T_VENDOR_INFO_TAB IS TABLE OF CUR_VENDOR_MAIN%ROWTYPE INDEX BY PLS_INTEGER;
      L_VENDOR_INFO_TAB T_VENDOR_INFO_TAB;

      CURSOR CUR_VENDOR_BANK(I_VENDOR_ID IN NUMBER,
                             I_PARTY_ID  IN NUMBER) IS
         SELECT ACCOUNT_ID,
                BANK_ACCOUNT,
                ACCOUNT_TYPE,
                PRIMARY_FLAG,
                OWNER_NAME,
                VEN_BANK_NUMBER_NAME,
                BANK_OPERATOR_NUMBER,
                STATUS,
                CUSTOM_FORM_VALUES,
                REMARK,
                BANK_ADDRESS,
                BANK_NAME,
                BANK_BRANCH_NAME,
                COMPANY_RANGE,
                COMPANY_LIST,
                COMPANY_GROUP_LIST,
                CURRENCY_LIST,
                ACCOUNT_BUSINESS_TYPE,
                PAYMENT_METHOD_CODE,
                ACCOUNT_MARK
           FROM (SELECT IEBA.EXT_BANK_ACCOUNT_ID ACCOUNT_ID,
                        NVL(IEBA.BANK_ACCOUNT_NUM_ELECTRONIC, IEBA.BANK_ACCOUNT_NUM) BANK_ACCOUNT,
                        'BANKCARD_ACCOUNT' ACCOUNT_TYPE,
                        NULL PRIMARY_FLAG,
                        NULL OWNER_NAME,
                        -- 1.1 供应商银行户名直接取银行账户名称，不再按银行/分行信息置空
                        IEBA.BANK_ACCOUNT_NAME VEN_BANK_NUMBER_NAME,
                        CASE
                           WHEN IEBA.BANK_ID IS NOT NULL OR IEBA.BRANCH_ID IS NOT NULL OR
                                IEB.BRANCH_NUMBER IS NOT NULL THEN
                            IEB.BRANCH_NUMBER
                           ELSE
                            NULL
                        END BANK_OPERATOR_NUMBER,
                        CASE
                           WHEN (PIU.END_DATE IS NOT NULL AND PIU.END_DATE <= SYSDATE) OR
                                (EPA.INACTIVE_DATE IS NOT NULL AND EPA.INACTIVE_DATE <= SYSDATE) OR
                                (IEBA.END_DATE IS NOT NULL AND IEBA.END_DATE <= SYSDATE) THEN
                             1002
                           ELSE
                             1001
                        END STATUS,
                        NULL CUSTOM_FORM_VALUES,
                        NVL(IEBA.DESCRIPTION, IEB.DESCRIPTION) REMARK,
                        NULL BANK_ADDRESS,
                        IEB.BANK_NAME,
                        IEB.BANK_BRANCH_NAME,
                        NULL COMPANY_RANGE,
                        NULL COMPANY_LIST,
                        NULL COMPANY_GROUP_LIST,
                        NVL(IEBA.CURRENCY_CODE, IEB.CURRENCY_CODE) CURRENCY_LIST,
                        NULL ACCOUNT_BUSINESS_TYPE,
                        NULL PAYMENT_METHOD_CODE,
                        DECODE(IEBA.ATTRIBUTE1, '1', '02', '0', '01', NULL) ACCOUNT_MARK,
                        -- 1.3 同一银行账户存在多条付款工具分配时，优先保留有效分配；
                        --     仅存在失效分配时保留最新失效分配，避免接口重复输出同一银行账户。
                        ROW_NUMBER() OVER(
                           PARTITION BY PIU.INSTRUMENT_ID
                           ORDER BY CASE
                                      WHEN (PIU.END_DATE IS NOT NULL AND PIU.END_DATE <= SYSDATE) OR
                                           (EPA.INACTIVE_DATE IS NOT NULL AND EPA.INACTIVE_DATE <= SYSDATE) OR
                                           (IEBA.END_DATE IS NOT NULL AND IEBA.END_DATE <= SYSDATE) THEN
                                       1
                                      ELSE
                                       0
                                    END,
                                    PIU.END_DATE DESC NULLS LAST,
                                    PIU.LAST_UPDATE_DATE DESC NULLS LAST,
                                    PIU.INSTRUMENT_PAYMENT_USE_ID DESC) RN
                   FROM AP_SUPPLIERS ASS
                   JOIN IBY_EXTERNAL_PAYEES_ALL EPA
                     ON EPA.PAYEE_PARTY_ID = ASS.PARTY_ID
                   JOIN IBY_PMT_INSTR_USES_ALL PIU
                     ON PIU.EXT_PMT_PARTY_ID = EPA.EXT_PAYEE_ID
                   JOIN IBY_EXT_BANK_ACCOUNTS IEBA
                     ON IEBA.EXT_BANK_ACCOUNT_ID = PIU.INSTRUMENT_ID
                   LEFT JOIN IBY_EXTERNAL_BANK_ACCOUNTS_V IEB
                     ON IEB.BANK_ACCOUNT_ID = IEBA.EXT_BANK_ACCOUNT_ID
                  WHERE ASS.VENDOR_ID = I_VENDOR_ID
                    AND ASS.PARTY_ID = I_PARTY_ID
                    -- 1.2 仅输出供应商头层付款对象的银行账户，失效状态由STATUS字段表达。
                    AND EPA.SUPPLIER_SITE_ID IS NULL
                    AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
                    AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS')
          WHERE RN = 1
          ORDER BY ACCOUNT_ID;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_VENDOR_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 仅按供应商接口约定字段 P_OPERATE_DATE 解析增量同步时间
      L_JSON_DATA := JSON(P_REQUEST_DATA);
      BEGIN
         L_OPERATE_DATE_TEXT := JSON_EXT.GET_STRING(L_JSON_DATA, 'P_OPERATE_DATE');
         IF L_OPERATE_DATE_TEXT IS NULL THEN
            L_OPERATE_DATE := G_DEFAULT_OPERATE_DATE;
         ELSE
            L_OPERATE_DATE := TO_DATE(L_OPERATE_DATE_TEXT, 'YYYY-MM-DD HH24:MI:SS');
         END IF;
      EXCEPTION
         WHEN OTHERS THEN
            IF SQLCODE IN (-1841, -1843, -1858, -1861) THEN
               RAISE_APPLICATION_ERROR(-20001, 'P_OPERATE_DATE格式错误，要求YYYY-MM-DD HH24:MI:SS');
            END IF;
            RAISE;
      END;

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 10.1 解析供应商编码数组过滤条件，优先兼容旧字段 P_VENDOR_NUMBERS，未传时读取日志中的 vendorNumbers
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'P_VENDOR_NUMBERS');
      EXCEPTION
         WHEN OTHERS THEN
            L_JSON_LIST := NULL;
      END;

      IF L_JSON_LIST IS NULL OR L_JSON_LIST.COUNT = 0 THEN
         BEGIN
            L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'vendorNumbers');
            L_VENDOR_NUMBER_FIELD := 'vendorNumbers';
         EXCEPTION
            WHEN OTHERS THEN
               L_JSON_LIST := NULL;
         END;
      END IF;

      IF L_JSON_LIST IS NOT NULL AND L_JSON_LIST.COUNT > 0 THEN
         FOR I IN 1 .. L_JSON_LIST.COUNT
         LOOP
            L_VENDOR_NUMBER := JSON_EXT.GET_STRING(L_JSON_DATA, L_VENDOR_NUMBER_FIELD || '[' || I || ']');
            IF L_VENDOR_NUMBER IS NOT NULL THEN
               L_VENDOR_NUMBER := TRIM(L_VENDOR_NUMBER);
               IF L_VENDOR_NUMBER IS NOT NULL THEN
                  L_VENDOR_NUMBER_COUNT := L_VENDOR_NUMBER_COUNT + 1;
                  IF L_VENDOR_NUMBER_STR IS NULL THEN
                     L_VENDOR_NUMBER_STR := ',' || REPLACE(L_VENDOR_NUMBER, ',', '') || ',';
                  ELSE
                     L_VENDOR_NUMBER_STR := L_VENDOR_NUMBER_STR || REPLACE(L_VENDOR_NUMBER, ',', '') || ',';
                  END IF;
               END IF;
            END IF;
         END LOOP;
      END IF;

      -- 10.2 记录公司编码过滤口径
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 公司编码过滤=排除20');

      -- 10.3 记录供应商编码过滤数量
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 供应商编码过滤数量=' ||
                                L_VENDOR_NUMBER_COUNT);

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_VENDOR_MAIN(I_OPERATE_DATE      => L_OPERATE_DATE,
                           I_VENDOR_NUMBER_STR => L_VENDOR_NUMBER_STR);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_VENDOR_MAIN BULK COLLECT
            INTO L_VENDOR_INFO_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_VENDOR_INFO_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_VENDOR_INFO_TAB.COUNT
         LOOP

            -- 21 拼装当前记录JSON对象（银行账户使用CLOB避免溢出）
            DBMS_LOB.CREATETEMPORARY(L_BANK_JSON, TRUE);
            DBMS_LOB.WRITEAPPEND(L_BANK_JSON, 1, '[');
            L_BANK_COUNT := 0;

            -- 22 循环处理供应商银行账户
            FOR REC_BANK IN CUR_VENDOR_BANK(I_VENDOR_ID => L_VENDOR_INFO_TAB(I).VENDOR_ID,
                                            I_PARTY_ID  => L_VENDOR_INFO_TAB(I).PARTY_ID)

            -- 23 循环处理业务数据
            LOOP

               -- 24 判断当前业务条件
               IF L_BANK_COUNT > 0 THEN

                  -- 25 拼装当前记录JSON对象
                  DBMS_LOB.WRITEAPPEND(L_BANK_JSON, 1, ',');
               END IF;

               -- 26 拼装扩展字段JSON数组
               L_BANK_CUSTOM_JSON := '[' || '{"fieldCode":"BANK_NAME","value":' ||
                                     JSON_STRING_OR_NULL(REC_BANK.BANK_NAME) || '},' ||
                                     '{"fieldCode":"BANK_BRANCH_NAME","value":' ||
                                     JSON_STRING_OR_NULL(REC_BANK.BANK_BRANCH_NAME) || '}' || ']';

               -- 27 拼装当前银行账户记录JSON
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
               L_BANK_COUNT := L_BANK_COUNT + 1;

               -- 28 累计银行账户数量
               L_TOTAL_BANK_COUNT := L_TOTAL_BANK_COUNT + 1;
            END LOOP;

            -- 29 拼装当前记录JSON对象（闭合银行账户数组）
            DBMS_LOB.WRITEAPPEND(L_BANK_JSON, 1, ']');

            -- 30 拼装当前供应商JSON对象（分段写入CLOB，避免VARCHAR2溢出）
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

            -- 30.1 写入供应商JSON前半段（含逗号分隔符）
            IF L_TOTAL_COUNT > 0 THEN
               DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ',');
            END IF;
            DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, LENGTH(L_JSON_BUFFER), L_JSON_BUFFER);

            -- 30.2 写入银行账户CLOB数据
            IF DBMS_LOB.GETLENGTH(L_BANK_JSON) > 0 THEN
               DBMS_LOB.APPEND(L_RETURN_INFO_CLOB, L_BANK_JSON);
            END IF;

            -- 30.3 释放银行账户临时CLOB
            DBMS_LOB.FREETEMPORARY(L_BANK_JSON);
            L_BANK_JSON := NULL;

            -- 30.4 写入供应商JSON后半段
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
                             -- 1.5 relevanceCompanyCodeList 已由 CTE 聚合为JSON数组，无需 JSON_STRING_OR_NULL 再次包裹
                             ',"relevanceCompanyCodeList":' ||
                             NVL(L_VENDOR_INFO_TAB(I).RELEVANCE_COMPANY_CODE_LIST, 'null') ||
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

            -- 31 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 32 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 35 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理供应商=' ||
                                         L_TOTAL_COUNT || ' 条, 银行账户=' || L_TOTAL_BANK_COUNT || ' 条');
            END IF;
         END LOOP;
      END LOOP;

      -- 36 关闭业务数据游标
      CLOSE CUR_VENDOR_MAIN;

      -- 37 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 38 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 40 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，供应商总数=' || L_TOTAL_COUNT ||
                                ', 银行账户总数=' || L_TOTAL_BANK_COUNT);

      -- 41 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 42 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 43 异常时检查游标状态
         IF CUR_VENDOR_MAIN%ISOPEN THEN

            -- 44 关闭业务数据游标
            CLOSE CUR_VENDOR_MAIN;
         END IF;

         -- 44.1 释放银行账户临时CLOB
         IF L_BANK_JSON IS NOT NULL AND DBMS_LOB.ISTEMPORARY(L_BANK_JSON) = 1 THEN
            DBMS_LOB.FREETEMPORARY(L_BANK_JSON);
         END IF;

         -- 45 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 47 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 48 异常时检查游标状态
         IF CUR_VENDOR_MAIN%ISOPEN THEN

            -- 49 关闭业务数据游标
            CLOSE CUR_VENDOR_MAIN;
         END IF;

         -- 49.1 释放银行账户临时CLOB
         IF L_BANK_JSON IS NOT NULL AND DBMS_LOB.ISTEMPORARY(L_BANK_JSON) = 1 THEN
            DBMS_LOB.FREETEMPORARY(L_BANK_JSON);
         END IF;

         -- 50 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 51 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 52 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 53 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 55 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_VENDOR_INFO;

   /*===============================================================
     Program Name:   GET_VENDOR_SITE_INFO
     Author      :   ECHIZEN
     Created     :   2026-04-24
     Purpose     :   获取供应商地点层信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 请求报文，支持以下可选字段：
                                               - operateDate / P_OPERATE_DATE: 增量同步日期(YYYY-MM-DD HH24:MI:SS)
                                               - vendorId / P_VENDOR_ID: 供应商ID（精确匹配 APL.VENDOR_ID）
                                               - vendorNumber / P_VENDOR_NUMBER: 供应商编码（精确匹配 APL.SEGMENT1）
                                               - address / P_ADDRESS: 供应商地址（模糊匹配 APS.ADDRESS_LINE1）
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   通过供应商、供应商地点、经营组织和科目组合组装供应商地点层 JSON 数组，
                   支持增量日期及可选供应商ID、供应商编码、供应商地址组合过滤，布尔字段按 JSON 原生布尔输出。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-24    ECHIZEN          Creation
     V1.1      2026-05-21    echizen_hua      供应商地点接口排除公司编码20的数据。
     V1.2      2026-07-09    echizen_hua      供应商地点失效日期兼容 PO_VENDOR_SITES_ALL。
     V1.3      2026-07-09    echizen_hua      PO_VENDOR_SITES_ALL 失效日期参与增量过滤。
     V1.4      2026-11-19    echizen_hua      新增可选参数 vendorId/P_VENDOR_ID（精确）与 address/P_ADDRESS（模糊）。
     V1.5      2026-11-19    echizen_hua      新增可选参数 vendorNumber/P_VENDOR_NUMBER（精确匹配 APL.SEGMENT1）。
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
      L_JSON_DATA           JSON;
      L_OPERATE_DATE        DATE;
      L_VENDOR_ID_TEXT      VARCHAR2(100);
      L_VENDOR_ID           NUMBER;
      L_VENDOR_NUMBER       VARCHAR2(100);
      L_ADDRESS             VARCHAR2(500);
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;
      CURSOR CUR_VENDOR_SITE_INFO(I_OPERATE_DATE  IN DATE,
                                  I_VENDOR_ID     IN NUMBER,
                                  I_VENDOR_NUMBER IN VARCHAR2,
                                  I_ADDRESS       IN VARCHAR2) IS
         SELECT NULL ID,
                APS.VENDOR_SITE_ID VENDOR_SITE_ID,
                APS.VENDOR_SITE_CODE VENDOR_SITE_CODE,
                TO_CHAR(APL.VENDOR_ID) VENDOR_ID,
                APL.SEGMENT1 VENDOR_NUMBER,
                HOU.SHORT_CODE ENTITY_CODE,
                --APS.VENDOR_SITE_CODE ADDRESS,
                APS.ADDRESS_LINE1 ADDRESS,
                TO_CHAR(NVL(APS.INACTIVE_DATE, PVSA.INACTIVE_DATE), 'YYYY-MM-DD HH24:MI:SS') INACTIVE_DATE,
                CASE
                   WHEN NVL(NVL(APS.INACTIVE_DATE, PVSA.INACTIVE_DATE), SYSDATE + 1) >= SYSDATE THEN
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
           JOIN PO_VENDOR_SITES_ALL PVSA
             ON PVSA.VENDOR_ID = APL.VENDOR_ID
            AND APS.VENDOR_SITE_ID = PVSA.VENDOR_SITE_ID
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
            -- 1.1 供应商地点接口排除公司编码20，避免向HEC同步该公司地点层数据
            AND NVL(HOU.SHORT_CODE, '#') <> '20'
            -- 1.2 按可选供应商ID(APL.VENDOR_ID)精确过滤
            AND (I_VENDOR_ID IS NULL OR APL.VENDOR_ID = I_VENDOR_ID)
            -- 1.2.1 按可选供应商编码(APL.SEGMENT1)精确过滤
            AND (I_VENDOR_NUMBER IS NULL OR APL.SEGMENT1 = I_VENDOR_NUMBER)
            -- 1.3 按可选供应商地址(APS.ADDRESS_LINE1)模糊过滤
            AND (I_ADDRESS IS NULL OR APS.ADDRESS_LINE1 LIKE '%' || I_ADDRESS || '%')
            -- 1.4 PO 供应商地点失效日期非空时，也作为供应商地点接口增量触发条件
            AND (APL.LAST_UPDATE_DATE >= I_OPERATE_DATE OR APS.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                (PVSA.INACTIVE_DATE IS NOT NULL AND PVSA.INACTIVE_DATE >= I_OPERATE_DATE))
         --AND HOU.SHORT_CODE = '100'
         --AND APL.SEGMENT1 = '100544'
         --AND ROWNUM <= 20
          ORDER BY APL.SEGMENT1,
                   APS.VENDOR_SITE_CODE;
      TYPE T_VENDOR_SITE_INFO_TAB IS TABLE OF CUR_VENDOR_SITE_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_VENDOR_SITE_INFO_TAB T_VENDOR_SITE_INFO_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_VENDOR_SITE_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间（优先 operateDate，兼容 P_OPERATE_DATE，未传默认 1990-01-01）
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 9.1 解析可选过滤参数（供应商ID、供应商地址），兼容驼峰与 P_ 前缀命名
      L_JSON_DATA      := JSON(P_REQUEST_DATA);
      L_VENDOR_ID_TEXT := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'vendorId'));
      IF L_VENDOR_ID_TEXT IS NULL THEN
         BEGIN
            L_VENDOR_ID := JSON_EXT.GET_NUMBER(L_JSON_DATA, 'vendorId');
         EXCEPTION
            WHEN OTHERS THEN
               L_VENDOR_ID := NULL;
         END;
      END IF;

      IF L_VENDOR_ID_TEXT IS NULL AND L_VENDOR_ID IS NULL THEN
         L_VENDOR_ID_TEXT := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_VENDOR_ID'));
         IF L_VENDOR_ID_TEXT IS NULL THEN
            BEGIN
               L_VENDOR_ID := JSON_EXT.GET_NUMBER(L_JSON_DATA, 'P_VENDOR_ID');
            EXCEPTION
               WHEN OTHERS THEN
                  L_VENDOR_ID := NULL;
            END;
         END IF;
      END IF;

      -- 9.2 若供应商ID按字符串传入，校验数字合法性并转为 NUMBER 以便走索引精确匹配
      IF L_VENDOR_ID_TEXT IS NOT NULL THEN
         IF NOT REGEXP_LIKE(L_VENDOR_ID_TEXT, '^[0-9]+$') THEN
            L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            L_RETURN_MESG   := 'vendorId格式错误，要求为整数供应商ID!';
            CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' ' || L_RETURN_MESG ||
                                      ', 原始值=' || L_VENDOR_ID_TEXT);
            RAISE FND_API.G_EXC_ERROR;
         END IF;
         L_VENDOR_ID := TO_NUMBER(L_VENDOR_ID_TEXT);
      END IF;

      -- 9.2.1 解析可选供应商编码（对应 APL.SEGMENT1，兼容字符串与数字，精确匹配）
      L_VENDOR_NUMBER := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'vendorNumber'));
      IF L_VENDOR_NUMBER IS NULL THEN
         BEGIN
            L_VENDOR_NUMBER := TO_CHAR(JSON_EXT.GET_NUMBER(L_JSON_DATA, 'vendorNumber'));
         EXCEPTION
            WHEN OTHERS THEN
               L_VENDOR_NUMBER := NULL;
         END;
      END IF;

      IF L_VENDOR_NUMBER IS NULL THEN
         L_VENDOR_NUMBER := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_VENDOR_NUMBER'));
         IF L_VENDOR_NUMBER IS NULL THEN
            BEGIN
               L_VENDOR_NUMBER := TO_CHAR(JSON_EXT.GET_NUMBER(L_JSON_DATA, 'P_VENDOR_NUMBER'));
            EXCEPTION
               WHEN OTHERS THEN
                  L_VENDOR_NUMBER := NULL;
            END;
         END IF;
      END IF;

      -- 9.3 解析可选供应商地址（对应 APS.ADDRESS_LINE1，支持模糊匹配）
      L_ADDRESS := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'address'));
      IF L_ADDRESS IS NULL THEN
         L_ADDRESS := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_ADDRESS'));
      END IF;

      -- 10 记录关键入参日志，便于排查增量与过滤范围
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS') ||
                                ', 供应商ID=' || NVL(TO_CHAR(L_VENDOR_ID), 'ALL') ||
                                ', 供应商编码=' || NVL(L_VENDOR_NUMBER, 'ALL') ||
                                ', 供应商地址=' || NVL(L_ADDRESS, 'ALL'));

      -- 10.1 记录公司编码过滤口径
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 公司编码过滤=排除20');

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_VENDOR_SITE_INFO(I_OPERATE_DATE  => L_OPERATE_DATE,
                                I_VENDOR_ID     => L_VENDOR_ID,
                                I_VENDOR_NUMBER => L_VENDOR_NUMBER,
                                I_ADDRESS       => L_ADDRESS);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_VENDOR_SITE_INFO BULK COLLECT
            INTO L_VENDOR_SITE_INFO_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_VENDOR_SITE_INFO_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_VENDOR_SITE_INFO_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := ',';
            END IF;

            -- 21 拼装当前记录JSON对象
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

            -- 22 设置JSON输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || L_VENDOR_SITE_JSON;

            -- 23 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 24 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 25 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 26 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条供应商地点记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 27 关闭业务数据游标
      CLOSE CUR_VENDOR_SITE_INFO;

      -- 28 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 29 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 31 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 32 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 33 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 34 异常时检查游标状态
         IF CUR_VENDOR_SITE_INFO%ISOPEN THEN

            -- 35 关闭业务数据游标
            CLOSE CUR_VENDOR_SITE_INFO;
         END IF;

         -- 36 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 38 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 39 异常时检查游标状态
         IF CUR_VENDOR_SITE_INFO%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_VENDOR_SITE_INFO;
         END IF;

         -- 41 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 42 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 43 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 44 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 46 返回处理结果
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
     V1.2      2026-05-21    echizen_hua      法人实体改用经营组织默认法人上下文关联。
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
             -- 1.1 法人实体按经营组织默认法人上下文关联，保证税务登记取默认法人数据
             ON XEP.LEGAL_ENTITY_ID = HOU.DEFAULT_LEGAL_CONTEXT_ID
           LEFT JOIN XLE_REGISTRATIONS XR
             ON XR.SOURCE_ID = XEP.LEGAL_ENTITY_ID
            AND XR.SOURCE_TABLE = 'XLE_ENTITY_PROFILES'
         WHERE FFV.FLEX_VALUE_SET_ID = 1015871
            AND (FFV.LAST_UPDATE_DATE >= I_OPERATE_DATE OR FFT.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                GL.LAST_UPDATE_DATE >= I_OPERATE_DATE)
         --AND ROWNUM <= 10
          ORDER BY HOU.SHORT_CODE;
      TYPE T_COMPANY_INFO_TAB IS TABLE OF CUR_COMPANY_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_COMPANY_INFO_TAB T_COMPANY_INFO_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_COMPANY_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 10.1 记录法人实体关联口径
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME ||
                                ' 法人实体关联=DEFAULT_LEGAL_CONTEXT_ID');

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_COMPANY_INFO(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_COMPANY_INFO BULK COLLECT
            INTO L_COMPANY_INFO_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_COMPANY_INFO_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_COMPANY_INFO_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := ',';
            END IF;

            -- 21 拼装扩展字段JSON数组
            L_COMPANY_CFV_JSON := '[' || '{"fieldCode":"ENTITYNAME","value":' ||
                                  JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).ENTITYNAME) || '},' ||
                                  '{"fieldCode":"taxpayerNumber","value":' ||
                                  JSON_STRING_OR_NULL(L_COMPANY_INFO_TAB(I).TAXPAYERNUMBER) || '}' || ']';

            -- 22 拼装当前记录JSON对象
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

            -- 23 设置JSON输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || L_COMPANY_JSON;

            -- 24 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 25 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 26 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 27 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条公司记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 28 关闭业务数据游标
      CLOSE CUR_COMPANY_INFO;

      -- 29 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 30 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 32 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 33 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 34 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 35 异常时检查游标状态
         IF CUR_COMPANY_INFO%ISOPEN THEN

            -- 36 关闭业务数据游标
            CLOSE CUR_COMPANY_INFO;
         END IF;

         -- 37 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 39 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 40 异常时检查游标状态
         IF CUR_COMPANY_INFO%ISOPEN THEN

            -- 41 关闭业务数据游标
            CLOSE CUR_COMPANY_INFO;
         END IF;

         -- 42 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 43 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 44 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 45 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 47 返回处理结果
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
         --AND ROWNUM <= 10
          ORDER BY FROM_CURRENCY,
                   TO_CURRENCY,
                   CONVERSION_DATE DESC,
                   USER_CONVERSION_TYPE;
      TYPE T_RATE_INFO_TAB IS TABLE OF CUR_RATE_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_RATE_INFO_TAB T_RATE_INFO_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_RATE_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_RATE_INFO(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_RATE_INFO BULK COLLECT
            INTO L_RATE_INFO_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_RATE_INFO_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_RATE_INFO_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := ',';
            END IF;

            -- 21 拼装当前记录JSON对象
            L_RATE_JSON := '{' || '"baseCurrencyCode":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).BASE_CURRENCY_CODE) ||
                           ',"currencyCode":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).CURRENCY_CODE) || ',"rate":' || L_RATE_INFO_TAB(I)
                          .RATE_TEXT || ',"applyDate":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).APPLY_DATE) ||
                           ',"setOfBooksCode":' ||
                           JSON_STRING_OR_NULL(L_RATE_INFO_TAB(I).SET_OF_BOOKS_CODE) || '}';

            -- 22 设置JSON输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || L_RATE_JSON;

            -- 23 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 24 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 25 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 26 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条汇率记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 27 关闭业务数据游标
      CLOSE CUR_RATE_INFO;

      -- 28 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 29 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 31 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 32 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 33 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 34 异常时检查游标状态
         IF CUR_RATE_INFO%ISOPEN THEN

            -- 35 关闭业务数据游标
            CLOSE CUR_RATE_INFO;
         END IF;

         -- 36 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 38 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 39 异常时检查游标状态
         IF CUR_RATE_INFO%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_RATE_INFO;
         END IF;

         -- 41 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 42 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 43 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 44 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 46 返回处理结果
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
         SELECT 'product' ITEM_TYPE,
                B.FLEX_VALUE CODE,
                T.DESCRIPTION NAME,
                --PC.PARENT_FLEX_VALUE PARENT_CODE,
                NULL PARENT_CODE,
                B.START_DATE_ACTIVE,
                B.END_DATE_ACTIVE,
                B.SUMMARY_FLAG IFPARENTFLAG,
                B.ATTRIBUTE12 PRODUCTLINE,
                B.ATTRIBUTE13 MPRODUCTLINE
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
            AND NVL(B.SUMMARY_FLAG,'N') = 'N'
            AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
            AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
            AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
            --AND T.DESCRIPTION NOT LIKE '%失效%'
            --AND T.DESCRIPTION IS NOT NULL
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
            --AND B.FLEX_VALUE = '100101'
         --AND ROWNUM <= 10
          ORDER BY B.FLEX_VALUE;

      TYPE T_PRODUCT_LINE_TAB IS TABLE OF CUR_PRODUCT_LINE%ROWTYPE INDEX BY PLS_INTEGER;
      L_PRODUCT_LINE_TAB T_PRODUCT_LINE_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_PRODUCT_LINE',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_PRODUCT_LINE(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_PRODUCT_LINE BULK COLLECT
            INTO L_PRODUCT_LINE_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_PRODUCT_LINE_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_PRODUCT_LINE_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := L_JSON_BUFFER || ',';
            END IF;

            -- 21 拼装扩展字段JSON数组
            L_PRODUCT_LINE_CFV_JSON := '[' || '{"fieldCode":"IFPARENTFLAG","value":' ||
                                       JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).IFPARENTFLAG) || '}' ||
                                       ',{"fieldCode":"PRODUCTLINE","value":' ||
                                       JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).PRODUCTLINE) || '}' ||
                                       ',{"fieldCode":"MPRODUCTLINE","value":' ||
                                       JSON_STRING_OR_NULL(L_PRODUCT_LINE_TAB(I).MPRODUCTLINE) || '}' || ']';

            -- 22 设置JSON输出缓冲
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
                             END || ',"publicV2":true' || ',"allTenant":true' || ',"companyCodes":null' ||
                             ',"primaryDepartment":null' || ',"secondaryDepartment":null' ||
                             ',"relevance":null' || ',"customFormValues":' || L_PRODUCT_LINE_CFV_JSON ||
                             ',"isQuerySubdivision":null' || ',"costCenterItemPositionList":null' ||
                             ',"commonChild":null' || ',"primaryCompanyCode":null' || ',"coverMode":null' ||
                             ',"remark":null' || '}';

            -- 23 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 24 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 25 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 26 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条产品线记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 27 关闭业务数据游标
      CLOSE CUR_PRODUCT_LINE;

      -- 28 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 29 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 31 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 32 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 33 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 34 异常时检查游标状态
         IF CUR_PRODUCT_LINE%ISOPEN THEN

            -- 35 关闭业务数据游标
            CLOSE CUR_PRODUCT_LINE;
         END IF;

         -- 36 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 38 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 39 异常时检查游标状态
         IF CUR_PRODUCT_LINE%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_PRODUCT_LINE;
         END IF;

         -- 41 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 42 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 43 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 44 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 46 返回处理结果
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
            AND NVL(B.SUMMARY_FLAG, 'N') = 'N'
            AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
            AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
            AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
            --AND T.DESCRIPTION NOT LIKE '%失效%'
            AND T.DESCRIPTION IS NOT NULL
               --AND ROWNUM <= 10
            AND B.LAST_UPDATE_DATE >= I_OPERATE_DATE
          ORDER BY B.FLEX_VALUE;

      TYPE T_ACCOUNT_INFO_TAB IS TABLE OF CUR_ACCOUNT_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_ACCOUNT_INFO_TAB T_ACCOUNT_INFO_TAB;

      -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_ACCOUNT_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS'));

      -- 11 创建返回数据临时CLOB
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);

      -- 12 写入JSON数组开始标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');
      OPEN CUR_ACCOUNT_INFO(L_OPERATE_DATE);

      -- 13 循环处理业务数据
      LOOP

         -- 14 批量读取游标数据
         FETCH CUR_ACCOUNT_INFO BULK COLLECT
            INTO L_ACCOUNT_INFO_TAB LIMIT G_FETCH_LIMIT;

         -- 15 无数据时退出循环
         EXIT WHEN L_ACCOUNT_INFO_TAB.COUNT = 0;

         -- 16 逐条处理当前批次记录
         FOR I IN 1 .. L_ACCOUNT_INFO_TAB.COUNT
         LOOP

            -- 18 清空当前JSON缓冲
            L_JSON_BUFFER := NULL;

            -- 19 控制JSON数组分隔符
            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE

               -- 20 设置JSON输出缓冲
               L_JSON_BUFFER := ',';
            END IF;

            -- 21 拼装当前记录JSON对象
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

            -- 22 设置JSON输出缓冲
            L_JSON_BUFFER := L_JSON_BUFFER || L_ACCOUNT_JSON;

            -- 23 累计处理记录数量
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 24 写入JSON缓冲内容
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 25 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN

               -- 26 记录处理节点日志
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条科目记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 27 关闭业务数据游标
      CLOSE CUR_ACCOUNT_INFO;

      -- 28 写入JSON数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 29 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 31 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);

      -- 32 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 33 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN

         -- 34 异常时检查游标状态
         IF CUR_ACCOUNT_INFO%ISOPEN THEN

            -- 35 关闭业务数据游标
            CLOSE CUR_ACCOUNT_INFO;
         END IF;

         -- 36 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 38 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN

         -- 39 异常时检查游标状态
         IF CUR_ACCOUNT_INFO%ISOPEN THEN

            -- 40 关闭业务数据游标
            CLOSE CUR_ACCOUNT_INFO;
         END IF;

         -- 41 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 42 设置返回消息
         L_RETURN_MESG := BUILD_ERROR_MSG(L_API_NAME);

         -- 43 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 44 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 46 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_ACCOUNT_INFO;

   /*===============================================================
     Program Name:   GET_BAL_JE_LINES
     Author      :   vinsion
     Created     :   2026-05-19
     Purpose     :   获取日记账分录明细行（增量推送模式）
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据
                                               -- P_PERIOD_NAME: 会计期间（精确匹配）
                                               -- P_COMPANY_CODE: 公司编码（科目段1，可选，未传或为空则不限公司）
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表，包含日记账分录明细数据
     Description:
                   1. 增量同步：从 CUX_GL_BAL_JE_LINES_V 视图查询符合条件的已过账日记账行，
                      按 (JE_HEADER_ID, JE_LINE_NUM) 与 CUX_BAL_JE_LINES_DTL 比对，
                      不存在则增量插入，初始状态 ATTRIBUTE1='NEW'，已存在则不处理；
                   2. 增量抽取：查询 CUX_BAL_JE_LINES_DTL 中指定期间/公司且 ATTRIBUTE1='NEW' 的分录行，
                      组装为标准 JSON 数组返回；
                   3. 状态回写：将本次成功抽取的行状态批量回写为 ATTRIBUTE1='SUCCESS'，
                      记录推送时间 ATTRIBUTE2=TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS')；
                   4. 手工重置支持：若人工将历史行重置为 ATTRIBUTE1='NEW'，本方法亦能重新抽取并推送；
                   5. 业务过滤规则：仅取已过账（STATUS='P'）、科目值集第一字段为 Y（SUBSTR(COMPILED_VALUE_ATTRIBUTES,1,1)='Y'）、
                      排除费控AP发票凭证与付款凭证（SOURCE='CUX_EMS_INVOICE'）、排除费控GL直连凭证（USER_JE_SOURCE_NAME='费控导入'）、
                      过滤金额全为0/NULL的无效分录行。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-19    vinsion          Creation
     V1.1      2026-08-05    echizen_hua      去掉rownum<=10测试限制；新增P_COMPANY_CODE可选参数，支持公司+期间过滤，未传公司仅按期间过滤。
     V1.2      2026-08-05    echizen_hua      返回JSON新增账套OU(ou,SEGMENT1)与科目段(accountSegment,SEGMENT3)字段。
     V1.3      2026-08-07    echizen_hua      仅返回已过账日记账行（STATUS = 'P'）。
     V1.4      2026-08-07    echizen_hua      期间精确过滤：只返回指定会计期（原 >= 增量语义会跨期返回全部期间数据）。
     V1.5      2026-08-08    echizen_hua      科目范围过滤：仅取ALPHA_GL_ACC值集属性DETAIL_BUDGETING_ALLOWED=Y的科目分录。
     V1.6      2026-08-08    echizen_hua      排除费控AP发票凭证：排除ENTITY_CODE='AP_INVOICES'且发票SOURCE='CUX_EMS_INVOICE'的凭证行；先限定ENTITY_CODE防SOURCE_ID跨实体撞号误删。
     V1.7      2026-08-08    echizen_hua      排除费控全触点凭证：费控发票的AP付款凭证（AP_PAYMENTS经AP_INVOICE_PAYMENTS_ALL追溯发票）与费控GL直连日记账（USER_JE_SOURCE_NAME='费控导入'）。
     V1.8      2026-08-10    echizen_hua      金额字段JSON序列化修复：enteredDr/enteredCr/accountedDr/accountedCr 改经 JSON_NUMBER_OR_NULL 补前导零（网关 fastjson 无法解析 .xx 非法数字）；V1.7 AP_PAYMENTS 排除谓词改写为 NULL-safe 正向写法（ENTITY_CODE 为空行不再参与 AP_PAYMENTS 排除判定）。
     V2.0      2026-08-10    echizen_hua      缓存改造：命中 CUX_BAL_JE_LINES_CACHE 直接返回缓存报文。
     V3.0      2026-08-10    echizen_hua      只读缓存：未命中返回空数组并自动提交刷新并发请求。
     V4.0      2026-08-20    echizen_hua      取消缓存：每次实时查询返回；科目过滤改为 SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES,1,1)='Y'。
     V5.0      2026-08-20    echizen_hua      实时返回并同步刷新缓存主表和明细表；刷新失败按接口异常返回。
     V5.1      2026-08-24    echizen_hua      原币金额都为0逻辑调整：原币借贷(ENTERED_DR/ENTERED_CR)均为0时，currencyCode取对应账套本位币(GL_LEDGERS.CURRENCY_CODE)，enteredDr取accountedDr，enteredCr取accountedCr。
     V5.2      2026-08-24    echizen_hua      借贷金额全为0/NULL过滤：原币与本位币借贷金额均无有效值（全为0/NULL）的无效分录行直接过滤。
     V6.0      2026-09-01    echizen_hua      明细表增量状态流转改造：每次调用先增量刷新入表(不存在则插入，状态NEW)，仅抽取状态为NEW的分录并回写为SUCCESS，支持手工置为NEW后重新抽取。
   ===============================================================*/
   FUNCTION GET_BAL_JE_LINES(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_BAL_JE_LINES';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_LINE_JSON           VARCHAR2(32767);
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_SYNC_COUNT          PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;
      L_JSON_DATA           JSON;
      L_PERIOD_NAME         VARCHAR2(100);
      L_COMPANY_CODE        VARCHAR2(100);
      L_BATCH_CACHE_ID      NUMBER;
      L_DTL_LINE_NO         NUMBER := 0;

      -- 游标1：从总账视图增量扫描待同步的分录行（防重规则：DTL表中不存在 JE_HEADER_ID + JE_LINE_NUM）
      CURSOR CUR_SYNC_GL_LINES(I_PERIOD_NAME  VARCHAR2,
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
            -- V4.0 科目范围过滤修复：仅取 ALPHA_GL_ACC 值集第一字段为 Y 的科目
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
            -- V5.2 过滤金额全为0或NULL的无效分录行：原币与本位币借贷金额均无有效值（全为0/NULL）的行直接过滤
            AND (NVL(L.ENTERED_DR, 0) <> 0 OR NVL(L.ENTERED_CR, 0) <> 0
                 OR NVL(L.ACCOUNTED_DR, 0) <> 0 OR NVL(L.ACCOUNTED_CR, 0) <> 0)
            -- V6.0 增量防重关键条件：DTL 表中不存在对应日记账头+日记账行
            AND NOT EXISTS (
                SELECT 1
                  FROM CUX_BAL_JE_LINES_DTL DTL
                 WHERE DTL.JE_HEADER_ID = L.JE_HEADER_ID
                   AND DTL.JE_LINE_NUM  = L.JE_LINE_NUM
            );
      TYPE T_SYNC_GL_LINES_TAB IS TABLE OF CUR_SYNC_GL_LINES%ROWTYPE INDEX BY PLS_INTEGER;
      L_SYNC_GL_LINES_TAB T_SYNC_GL_LINES_TAB;

      -- 游标2：从明细表抽取待推送分录行（状态 ATTRIBUTE1 = 'NEW'）
      CURSOR CUR_PUSH_DTL_LINES(I_PERIOD_NAME  VARCHAR2,
                                I_COMPANY_CODE VARCHAR2) IS
         SELECT DTL.ROWID AS ROW_ID,
                DTL.CONCATENATED_SEGMENTS,
                DTL.CONCATENATED_SEGMENTS_DESC,
                DTL.OU,
                DTL.ACCOUNT_SEGMENT,
                DTL.CREATED_BY_NAME,
                DTL.DEFAULT_EFFECTIVE_DATE,
                DTL.BATCH_NAME,
                DTL.HEADER_NAME,
                DTL.HEADER_DESC,
                DTL.USER_JE_SOURCE_NAME,
                DTL.STATUS_DESC,
                DTL.STATUS,
                DTL.JE_LINE_NUM,
                DTL.CURRENCY_CODE,
                DTL.VOUCHER_NUMBER,
                DTL.USER_JE_CATEGORY_NAME,
                DTL.LINE_DESC,
                DTL.ENTERED_DR,
                DTL.ENTERED_CR,
                DTL.ACCOUNTED_DR,
                DTL.ACCOUNTED_CR,
                DTL.JE_HEADER_ID,
                DTL.JE_BATCH_ID,
                DTL.AE_HEADER_ID,
                DTL.CODE_COMBINATION_ID,
                DTL.CHART_OF_ACCOUNTS_ID,
                DTL.PERIOD_START_DATE,
                DTL.PERIOD_YEAR,
                DTL.PERIOD_NUM,
                DTL.LEDGER_ID,
                DTL.SUBLEGER_FLAG,
                DTL.PERIOD_NAME,
                DTL.JE_SOURCE,
                DTL.JE_CATEGORY,
                DTL.SOURCE_ID,
                DTL.ENTITY_CODE,
                DTL.DFF_ATTRIBUTE4,
                DTL.DFF_CONTEXT,
                DTL.DFF_ATTRIBUTE11,
                DTL.DFF_ATTRIBUTE12,
                DTL.XLAT_XX_NUMBER,
                DTL.XLAT_ACCOUNT_NUMBER,
                DTL.XLAT_PARTY_NAME,
                DTL.XLAT_CREATED_BY_NAME,
                DTL.XLAT_TXN_DESC
           FROM CUX_BAL_JE_LINES_DTL DTL
          WHERE DTL.PERIOD_NAME = I_PERIOD_NAME
            AND (I_COMPANY_CODE IS NULL OR DTL.OU = I_COMPANY_CODE OR DTL.COMPANY_CODE = I_COMPANY_CODE)
            AND DTL.ATTRIBUTE1 = 'NEW'
          ORDER BY DTL.JE_HEADER_ID, DTL.JE_LINE_NUM;
      TYPE T_PUSH_DTL_LINES_TAB IS TABLE OF CUR_PUSH_DTL_LINES%ROWTYPE INDEX BY PLS_INTEGER;
      L_PUSH_DTL_LINES_TAB T_PUSH_DTL_LINES_TAB;

      -- 记录待回写成功状态的 ROWID 集合
      TYPE T_ROWID_TAB IS TABLE OF ROWID INDEX BY PLS_INTEGER;
      L_SUCCESS_ROWIDS T_ROWID_TAB;

   -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_BAL_JE_LINES',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG   := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析会计期间
      L_JSON_DATA         := JSON(P_REQUEST_DATA);
      L_PERIOD_NAME       := JSON_EXT.GET_STRING(L_JSON_DATA, 'P_PERIOD_NAME');

      -- 9.1 解析公司编码（可选参数，为空表示不限公司，仅按期间过滤）
      L_COMPANY_CODE      := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_COMPANY_CODE'));

      -- 9.2 记录关键入参，便于接口日志核对
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 期间=' ||
                                NVL(L_PERIOD_NAME, 'NULL') || ', 公司编码=' ||
                                NVL(L_COMPANY_CODE, '未指定'));

      -- 10 步骤一：增量同步总账新分录至 CUX_BAL_JE_LINES_DTL
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始执行增量数据同步');
      SELECT CUX_BAL_JE_LINES_CACHE_S.NEXTVAL INTO L_BATCH_CACHE_ID FROM DUAL;

      OPEN CUR_SYNC_GL_LINES(L_PERIOD_NAME, L_COMPANY_CODE);
      LOOP
         FETCH CUR_SYNC_GL_LINES BULK COLLECT
            INTO L_SYNC_GL_LINES_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_SYNC_GL_LINES_TAB.COUNT = 0;

         -- 10.1 批量插入不存在的新分录行，初始推送状态 ATTRIBUTE1='NEW'
         FOR I IN 1 .. L_SYNC_GL_LINES_TAB.COUNT LOOP
            L_DTL_LINE_NO := L_DTL_LINE_NO + 1;
            L_SYNC_COUNT  := L_SYNC_COUNT + 1;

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
                CREATION_DATE, CREATED_BY, LAST_UPDATED_BY, LAST_UPDATE_DATE,
                ATTRIBUTE1, ATTRIBUTE2)
            VALUES
               (L_BATCH_CACHE_ID, L_PERIOD_NAME, NVL(L_SYNC_GL_LINES_TAB(I).SEGMENT1, 'ALL'), L_DTL_LINE_NO,
                L_SYNC_GL_LINES_TAB(I).CONCATENATED_SEGMENTS, L_SYNC_GL_LINES_TAB(I).CONCATENATED_SEGMENTS_DESC, L_SYNC_GL_LINES_TAB(I).SEGMENT1, L_SYNC_GL_LINES_TAB(I).SEGMENT3,
                L_SYNC_GL_LINES_TAB(I).CREATED_BY_NAME, L_SYNC_GL_LINES_TAB(I).DEFAULT_EFFECTIVE_DATE, L_SYNC_GL_LINES_TAB(I).BATCH_NAME, L_SYNC_GL_LINES_TAB(I).HEADER_NAME, L_SYNC_GL_LINES_TAB(I).HEADER_DESC,
                L_SYNC_GL_LINES_TAB(I).USER_JE_SOURCE_NAME, L_SYNC_GL_LINES_TAB(I).STATUS_DESC, L_SYNC_GL_LINES_TAB(I).STATUS, L_SYNC_GL_LINES_TAB(I).JE_LINE_NUM, L_SYNC_GL_LINES_TAB(I).CURRENCY_CODE,
                L_SYNC_GL_LINES_TAB(I).VOUCHER_NUMBER, L_SYNC_GL_LINES_TAB(I).USER_JE_CATEGORY_NAME, L_SYNC_GL_LINES_TAB(I).LINE_DESC,
                L_SYNC_GL_LINES_TAB(I).ENTERED_DR, L_SYNC_GL_LINES_TAB(I).ENTERED_CR, L_SYNC_GL_LINES_TAB(I).ACCOUNTED_DR, L_SYNC_GL_LINES_TAB(I).ACCOUNTED_CR,
                L_SYNC_GL_LINES_TAB(I).JE_HEADER_ID, L_SYNC_GL_LINES_TAB(I).JE_BATCH_ID, L_SYNC_GL_LINES_TAB(I).AE_HEADER_ID, L_SYNC_GL_LINES_TAB(I).CODE_COMBINATION_ID, L_SYNC_GL_LINES_TAB(I).CHART_OF_ACCOUNTS_ID,
                L_SYNC_GL_LINES_TAB(I).PERIOD_START_DATE, L_SYNC_GL_LINES_TAB(I).PERIOD_YEAR, L_SYNC_GL_LINES_TAB(I).PERIOD_NUM, L_SYNC_GL_LINES_TAB(I).LEDGER_ID, L_SYNC_GL_LINES_TAB(I).SUBLEGER_FLAG,
                L_SYNC_GL_LINES_TAB(I).JE_SOURCE, L_SYNC_GL_LINES_TAB(I).JE_CATEGORY, L_SYNC_GL_LINES_TAB(I).SOURCE_ID, L_SYNC_GL_LINES_TAB(I).ENTITY_CODE,
                L_SYNC_GL_LINES_TAB(I).ATTRIBUTE4, L_SYNC_GL_LINES_TAB(I).CONTEXT, L_SYNC_GL_LINES_TAB(I).ATTRIBUTE11, L_SYNC_GL_LINES_TAB(I).ATTRIBUTE12,
                L_SYNC_GL_LINES_TAB(I).XLAT_XX_NUMBER, L_SYNC_GL_LINES_TAB(I).XLAT_ACCOUNT_NUMBER, L_SYNC_GL_LINES_TAB(I).XLAT_PARTY_NAME, L_SYNC_GL_LINES_TAB(I).XLAT_CREATED_BY_NAME, L_SYNC_GL_LINES_TAB(I).XLAT_TXN_DESC,
                SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.USER_ID, -1), SYSDATE,
                'NEW', NULL);
         END LOOP;
      END LOOP;
      CLOSE CUR_SYNC_GL_LINES;
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 增量同步完成，本次新入库记录数=' || L_SYNC_COUNT);

      -- 11 步骤二：从 CUX_BAL_JE_LINES_DTL 仅抽取待推送数据（ATTRIBUTE1='NEW'）
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_PUSH_DTL_LINES(L_PERIOD_NAME, L_COMPANY_CODE);
      LOOP
         FETCH CUR_PUSH_DTL_LINES BULK COLLECT
            INTO L_PUSH_DTL_LINES_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_PUSH_DTL_LINES_TAB.COUNT = 0;

         -- 11.1 循环序列化当前批次记录并收集 ROWID
         FOR I IN 1 .. L_PUSH_DTL_LINES_TAB.COUNT
         LOOP
            L_JSON_BUFFER := NULL;

            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := ',';
            END IF;

            -- 11.2 组装 JSON 对象（与各对外字段完全对齐）
            L_LINE_JSON := '{' || '"concatenatedSegments":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).CONCATENATED_SEGMENTS) ||
                           ',"concatenatedSegmentsDesc":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).CONCATENATED_SEGMENTS_DESC) ||
                           ',"ou":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).OU) ||
                           ',"accountSegment":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).ACCOUNT_SEGMENT) ||
                           ',"createdByName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).CREATED_BY_NAME) ||
                           ',"defaultEffectiveDate":' ||
                           JSON_STRING_OR_NULL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).DEFAULT_EFFECTIVE_DATE, 'YYYY-MM-DD')) ||
                           ',"batchName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).BATCH_NAME) ||
                           ',"headerName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).HEADER_NAME) ||
                           ',"headerDesc":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).HEADER_DESC) ||
                           ',"userJeSourceName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).USER_JE_SOURCE_NAME) ||
                           ',"statusDesc":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).STATUS_DESC) ||
                           ',"status":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).STATUS) ||
                           ',"jeLineNum":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).JE_LINE_NUM), 'null') ||
                           ',"currencyCode":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).CURRENCY_CODE) ||
                           ',"voucherNumber":' ||
                           JSON_STRING_OR_NULL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).VOUCHER_NUMBER)) ||
                           ',"userJeCategoryName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).USER_JE_CATEGORY_NAME) ||
                           ',"lineDesc":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).LINE_DESC) ||
                           ',"enteredDr":' ||
                             JSON_NUMBER_OR_NULL(L_PUSH_DTL_LINES_TAB(I).ENTERED_DR) ||
                           ',"enteredCr":' ||
                             JSON_NUMBER_OR_NULL(L_PUSH_DTL_LINES_TAB(I).ENTERED_CR) ||
                           ',"accountedDr":' ||
                             JSON_NUMBER_OR_NULL(L_PUSH_DTL_LINES_TAB(I).ACCOUNTED_DR) ||
                           ',"accountedCr":' ||
                             JSON_NUMBER_OR_NULL(L_PUSH_DTL_LINES_TAB(I).ACCOUNTED_CR) ||
                           ',"jeHeaderId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).JE_HEADER_ID), 'null') ||
                           ',"jeBatchId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).JE_BATCH_ID), 'null') ||
                           ',"aeHeaderId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).AE_HEADER_ID), 'null') ||
                           ',"codeCombinationId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).CODE_COMBINATION_ID), 'null') ||
                           ',"chartOfAccountsId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).CHART_OF_ACCOUNTS_ID), 'null') ||
                           ',"periodStartDate":' ||
                           JSON_STRING_OR_NULL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).PERIOD_START_DATE, 'YYYY-MM-DD')) ||
                           ',"periodYear":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).PERIOD_YEAR), 'null') ||
                           ',"periodNum":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).PERIOD_NUM), 'null') ||
                           ',"ledgerId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).LEDGER_ID), 'null') ||
                           ',"sublegerFlag":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).SUBLEGER_FLAG) ||
                           ',"periodName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).PERIOD_NAME) ||
                           ',"jeSource":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).JE_SOURCE) ||
                           ',"jeCategory":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).JE_CATEGORY) ||
                           ',"sourceId":' ||
                           NVL(TO_CHAR(L_PUSH_DTL_LINES_TAB(I).SOURCE_ID), 'null') ||
                           ',"entityCode":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).ENTITY_CODE) ||
                           ',"attribute4":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).DFF_ATTRIBUTE4) ||
                           ',"context":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).DFF_CONTEXT) ||
                           ',"attribute11":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).DFF_ATTRIBUTE11) ||
                           ',"attribute12":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).DFF_ATTRIBUTE12) ||
                           ',"xlatXxNumber":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).XLAT_XX_NUMBER) ||
                           ',"xlatAccountNumber":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).XLAT_ACCOUNT_NUMBER) ||
                           ',"xlatPartyName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).XLAT_PARTY_NAME) ||
                           ',"xlatCreatedByName":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).XLAT_CREATED_BY_NAME) ||
                           ',"xlatTxnDesc":' ||
                           JSON_STRING_OR_NULL(L_PUSH_DTL_LINES_TAB(I).XLAT_TXN_DESC) || '}';

            L_JSON_BUFFER := L_JSON_BUFFER || L_LINE_JSON;
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 11.3 记录当前记录 ROWID 用于后续状态回写
            L_SUCCESS_ROWIDS(L_TOTAL_COUNT) := L_PUSH_DTL_LINES_TAB(I).ROW_ID;

            -- 11.4 追加至返回数据 CLOB
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 11.5 按间隔输出处理进度
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已抽取 ' ||
                                         L_TOTAL_COUNT || ' 条分录明细记录');
            END IF;
         END LOOP;
      END LOOP;
      CLOSE CUR_PUSH_DTL_LINES;

      -- 12 写入 JSON 数组结束标记
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 13 步骤三：批量回写已抽取的记录状态为 SUCCESS
      IF L_SUCCESS_ROWIDS.COUNT > 0 THEN
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME ||
                                   ' 开始回写抽取记录状态为 SUCCESS，条数=' || L_SUCCESS_ROWIDS.COUNT);
         FORALL I IN INDICES OF L_SUCCESS_ROWIDS
            UPDATE CUX_BAL_JE_LINES_DTL
               SET ATTRIBUTE1       = 'SUCCESS',
                   ATTRIBUTE2       = TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS'),
                   LAST_UPDATED_BY  = NVL(FND_GLOBAL.USER_ID, -1),
                   LAST_UPDATE_DATE = SYSDATE
             WHERE ROWID = L_SUCCESS_ROWIDS(I);
      END IF;

      -- 14 提交事务，固化数据变更与状态
      COMMIT;

      -- 15 统一回写成功结果
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 16 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总抽取并推送记录数=' || L_TOTAL_COUNT);

      -- 17 返回处理结果
      RETURN L_CUX_REQUEST_RES_TBL;

   -- 18 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         -- 19 异常时回滚未提交的变更
         ROLLBACK;

         -- 20 异常时检查游标状态
         IF CUR_SYNC_GL_LINES%ISOPEN THEN
            CLOSE CUR_SYNC_GL_LINES;
         END IF;
         IF CUR_PUSH_DTL_LINES%ISOPEN THEN
            CLOSE CUR_PUSH_DTL_LINES;
         END IF;

         -- 21 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 22 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         -- 23 异常时回滚未提交的变更
         ROLLBACK;

         -- 24 异常时检查游标状态
         IF CUR_SYNC_GL_LINES%ISOPEN THEN
            CLOSE CUR_SYNC_GL_LINES;
         END IF;
         IF CUR_PUSH_DTL_LINES%ISOPEN THEN
            CLOSE CUR_PUSH_DTL_LINES;
         END IF;

         -- 25 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;

         -- 26 设置返回消息
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);

         -- 27 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 28 统一回写异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);

         -- 29 返回处理结果
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_BAL_JE_LINES;

   /*===============================================================
     Program Name:   GET_AP_PERIOD_INFO
     Author      :   echizen_hua
     Created     :   2026-11-16
     Purpose     :   获取ERP应付/总账期间信息
     Parameters  :
                   in   P_REQUEST_DATA      -- JSON 格式请求数据，包含以下字段：
                                               - operateDate / P_OPERATE_DATE: 增量同步日期(YYYY-MM-DD HH24:MI:SS)
                                               - companyCode / P_COMPANY_CODE: 公司编码（可选）
                                               - periodName / P_PERIOD_NAME: 会计期间（可选）
                                               - moduleCode / P_MODULE_CODE: 模块编码，支持 AP / GL（可选）
     Return     :   CUX_REQUEST_RES_TBL    -- 返回结果表
     Description:
                   查询 HR_OPERATING_UNITS 关联 ALPHA_GL_COM 值集(1015871) 有效业务实体下的
                   AP 应付期间(APPLICATION_ID=200) 与 GL 总账期间(APPLICATION_ID=101, ADJUSTMENT_PERIOD_FLAG='N')，
                   返回 moduleCode('AP'/'GL')，CLOSING_STATUS='O' 返回 'Y'，其余返回 'N'；
                   返回更新人账号与最后更新日期，并按 LAST_UPDATE_DATE >= I_OPERATE_DATE 增量过滤。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-11-16   echizen_hua       Creation
     V1.1      2026-11-26   echizen_hua       新增总账(GL, APPLICATION_ID=101)期间查询；返回字段增加 moduleCode(AP/GL)，入参支持可选 moduleCode/P_MODULE_CODE 过滤
   ===============================================================*/
   FUNCTION GET_AP_PERIOD_INFO(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      L_API_NAME            VARCHAR2(30) := 'GET_AP_PERIOD_INFO';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(2000);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
      L_RETURN_INFO_CLOB    CLOB;
      L_JSON_BUFFER         VARCHAR2(32767);
      L_PERIOD_JSON         VARCHAR2(32767);
      L_JSON_DATA           JSON;
      L_OPERATE_DATE        DATE;
      L_COMPANY_CODE        VARCHAR2(50);
      L_PERIOD_NAME         VARCHAR2(50);
      L_MODULE_CODE         VARCHAR2(20);
      L_TOTAL_COUNT         PLS_INTEGER := 0;
      L_IS_FIRST_RECORD     BOOLEAN := TRUE;

      CURSOR CUR_AP_PERIOD_INFO(I_OPERATE_DATE IN DATE,
                                I_COMPANY_CODE IN VARCHAR2,
                                I_PERIOD_NAME  IN VARCHAR2,
                                I_MODULE_CODE  IN VARCHAR2) IS
         SELECT HOU.SHORT_CODE COMPANY_CODE,
                CASE GPS.APPLICATION_ID
                   WHEN 200 THEN
                    'AP'
                   WHEN 101 THEN
                    'GL'
                END MODULE_CODE,
                GPS.PERIOD_NAME PERIOD_NAME,
                CASE
                   WHEN GPS.CLOSING_STATUS = 'O' THEN
                    'Y'
                   ELSE
                    'N'
                END PERIOD_STATUS,
                FU.USER_NAME UPDATED_BY,
                TO_CHAR(GPS.LAST_UPDATE_DATE, 'YYYY-MM-DD HH24:MI:SS') LAST_UPDATE_DATE
           FROM HR_OPERATING_UNITS HOU
           JOIN FND_FLEX_VALUES FFV
             ON HOU.SHORT_CODE = FFV.FLEX_VALUE
            AND FFV.FLEX_VALUE_SET_ID = 1015871
           JOIN GL_PERIOD_STATUSES GPS
             ON GPS.SET_OF_BOOKS_ID = HOU.SET_OF_BOOKS_ID
           LEFT JOIN FND_USER FU
             ON FU.USER_ID = GPS.LAST_UPDATED_BY
          WHERE GPS.APPLICATION_ID IN (200, 101)
            AND NVL(GPS.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
            AND TRUNC(SYSDATE) BETWEEN NVL(HOU.DATE_FROM, TRUNC(SYSDATE)) AND
                NVL(HOU.DATE_TO, TRUNC(SYSDATE) + 1)
            AND NVL(FFV.ENABLED_FLAG, 'N') = 'Y'
            AND (I_COMPANY_CODE IS NULL OR HOU.SHORT_CODE = I_COMPANY_CODE)
            AND (I_PERIOD_NAME IS NULL OR GPS.PERIOD_NAME = I_PERIOD_NAME)
            AND (I_MODULE_CODE IS NULL OR
                 (I_MODULE_CODE = 'AP' AND GPS.APPLICATION_ID = 200) OR
                 (I_MODULE_CODE = 'GL' AND GPS.APPLICATION_ID = 101))
            AND (GPS.LAST_UPDATE_DATE >= I_OPERATE_DATE OR
                 FFV.LAST_UPDATE_DATE >= I_OPERATE_DATE)
          ORDER BY HOU.SHORT_CODE,
                   GPS.PERIOD_YEAR,
                   GPS.PERIOD_NUM,
                   MODULE_CODE;

      TYPE T_AP_PERIOD_INFO_TAB IS TABLE OF CUR_AP_PERIOD_INFO%ROWTYPE INDEX BY PLS_INTEGER;
      L_AP_PERIOD_INFO_TAB T_AP_PERIOD_INFO_TAB;

   -- 1 开始主流程
   BEGIN
      L_CUX_REQUEST_RES_TBL.EXTEND;

      -- 2 记录处理节点日志
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 开始处理');

      -- 3 初始化接口调用日志
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'GET_AP_PERIOD_INFO',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      -- 4 校验请求报文为空
      IF P_REQUEST_DATA IS NULL THEN

         -- 5 设置返回状态
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;

         -- 6 设置返回消息
         L_RETURN_MESG := '数据为空!';

         -- 7 记录处理节点日志
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 请求数据为空');

         -- 8 抛出业务异常
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 9 解析增量同步时间（优先 operateDate，兼容 P_OPERATE_DATE，未传默认 1990-01-01）
      L_OPERATE_DATE := GET_OPERATE_DATE(P_REQUEST_DATA);

      -- 10 解析可选过滤参数（公司编码、会计期间、模块编码），兼容驼峰与 P_ 前缀命名
      L_JSON_DATA    := JSON(P_REQUEST_DATA);
      L_COMPANY_CODE := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'companyCode'));
      IF L_COMPANY_CODE IS NULL THEN
         L_COMPANY_CODE := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_COMPANY_CODE'));
      END IF;

      L_PERIOD_NAME := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'periodName'));
      IF L_PERIOD_NAME IS NULL THEN
         L_PERIOD_NAME := TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_PERIOD_NAME'));
      END IF;

      L_MODULE_CODE := UPPER(TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'moduleCode')));
      IF L_MODULE_CODE IS NULL THEN
         L_MODULE_CODE := UPPER(TRIM(JSON_EXT.GET_STRING(L_JSON_DATA, 'P_MODULE_CODE')));
      END IF;

      -- 11 记录关键入参日志，便于排查增量范围
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 操作日期=' ||
                                TO_CHAR(L_OPERATE_DATE, 'YYYY-MM-DD HH24:MI:SS') ||
                                ', 公司编码=' || NVL(L_COMPANY_CODE, 'ALL') ||
                                ', 期间=' || NVL(L_PERIOD_NAME, 'ALL') ||
                                ', 模块=' || NVL(L_MODULE_CODE, 'ALL'));

      -- 12 创建返回数据临时CLOB并写入JSON数组开始标记
      DBMS_LOB.CREATETEMPORARY(L_RETURN_INFO_CLOB, TRUE);
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, '[');

      OPEN CUR_AP_PERIOD_INFO(L_OPERATE_DATE, L_COMPANY_CODE, L_PERIOD_NAME, L_MODULE_CODE);

      -- 13 循环分批提取业务数据
      LOOP
         FETCH CUR_AP_PERIOD_INFO BULK COLLECT
            INTO L_AP_PERIOD_INFO_TAB LIMIT G_FETCH_LIMIT;
         EXIT WHEN L_AP_PERIOD_INFO_TAB.COUNT = 0;

         -- 14 逐条拼装期间JSON对象
         FOR I IN 1 .. L_AP_PERIOD_INFO_TAB.COUNT
         LOOP
            L_JSON_BUFFER := NULL;

            IF L_IS_FIRST_RECORD THEN
               L_IS_FIRST_RECORD := FALSE;
            ELSE
               L_JSON_BUFFER := ',';
            END IF;

            -- 14.1 按接口契约拼装字段：公司编号/模块编码/会计期间/期间状态/更新人账号/更新日期
            L_PERIOD_JSON := '{' || '"companyCode":' ||
                             JSON_STRING_OR_NULL(L_AP_PERIOD_INFO_TAB(I).COMPANY_CODE) ||
                             ',"moduleCode":' ||
                             JSON_STRING_OR_NULL(L_AP_PERIOD_INFO_TAB(I).MODULE_CODE) ||
                             ',"periodName":' ||
                             JSON_STRING_OR_NULL(L_AP_PERIOD_INFO_TAB(I).PERIOD_NAME) ||
                             ',"periodStatus":' ||
                             JSON_STRING_OR_NULL(L_AP_PERIOD_INFO_TAB(I).PERIOD_STATUS) ||
                             ',"updatedBy":' ||
                             JSON_STRING_OR_NULL(L_AP_PERIOD_INFO_TAB(I).UPDATED_BY) ||
                             ',"lastUpdateDate":' ||
                             JSON_STRING_OR_NULL(L_AP_PERIOD_INFO_TAB(I).LAST_UPDATE_DATE) || '}';

            L_JSON_BUFFER := L_JSON_BUFFER || L_PERIOD_JSON;
            L_TOTAL_COUNT := L_TOTAL_COUNT + 1;

            -- 14.2 分段追加写入CLOB
            APPEND_BUFFER(P_TARGET_CLOB => L_RETURN_INFO_CLOB, P_BUFFER => L_JSON_BUFFER);

            -- 14.3 按固定间隔输出处理进度日志
            IF MOD(L_TOTAL_COUNT, G_LOG_INTERVAL) = 0 THEN
               CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 已处理 ' ||
                                         L_TOTAL_COUNT || ' 条应付/总账期间记录');
            END IF;
         END LOOP;
      END LOOP;

      -- 15 关闭业务数据游标并补全JSON数组结束标记
      CLOSE CUR_AP_PERIOD_INFO;
      DBMS_LOB.WRITEAPPEND(L_RETURN_INFO_CLOB, 1, ']');

      -- 16 统一回写成功状态与返回报文
      HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                     P_RETURN_DATA => L_RETURN_INFO_CLOB,
                     P_RESULT_TBL  => L_CUX_REQUEST_RES_TBL);

      -- 17 记录完成日志并返回结果
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 处理完成，总记录数=' || L_TOTAL_COUNT);
      RETURN L_CUX_REQUEST_RES_TBL;

      -- 18 进入异常处理流程
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         -- 19 异常时确保关闭游标
         IF CUR_AP_PERIOD_INFO%ISOPEN THEN
            CLOSE CUR_AP_PERIOD_INFO;
         END IF;

         -- 20 统一回写业务异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
      WHEN OTHERS THEN
         -- 21 异常时确保关闭游标
         IF CUR_AP_PERIOD_INFO%ISOPEN THEN
            CLOSE CUR_AP_PERIOD_INFO;
         END IF;

         -- 22 构建系统异常消息并记录日志
         L_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         L_RETURN_MESG   := BUILD_ERROR_MSG(L_API_NAME);
         CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || L_API_NAME || ' 异常=' ||
                                   REPLACE_LINE_FEED(L_RETURN_MESG));

         -- 23 统一回写系统异常结果
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG,
                          P_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END GET_AP_PERIOD_INFO;

END CUX_DATABASE_HEC_PKG_V2;
/
