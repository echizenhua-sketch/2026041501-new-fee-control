
-- ============================================================
-- APPS.CUX_DATABASE_HEC_PKG_V2 基础数据查询 SQL
-- 说明:
-- 1. 本文件整理的是包内 GET_* 方法游标对应的底层查询语句。
-- 2. 不是接口调用，不输出 JSON，不调用 GET_* 函数。
-- 3. 直接执行即可看到表格结果。
-- 4. 如需全量，请去掉各段里的 ROWNUM 限制。
-- 5. 固定参数按包默认值展开：
--    P_OPERATE_DATE = DATE '1990-01-01'
--    G_GO_LIVE_DATE = DATE '2026-06-22'
--    P_PERIOD_NAME  = '2026-05'
-- ============================================================


-- ==================== 1. GET_COST_CENTER ====================
-- 说明: 成本中心基础查询，对齐 CUR_COST_CENTER。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT 'costCenter' ITEM_TYPE,
               B.FLEX_VALUE CODE,
               T.DESCRIPTION NAME,
               NULL PARENT_CODE,
               B.START_DATE_ACTIVE,
               B.END_DATE_ACTIVE,
               B.SUMMARY_FLAG IFPARENTFLAG,
               FFV.FLEX_VALUE EXPENSEPROPERTY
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
           AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
           AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
           AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
           AND T.LANGUAGE = 'ZHS'
           AND B.LAST_UPDATE_DATE >= DATE '1990-01-01'
         ORDER BY B.FLEX_VALUE)
 WHERE ROWNUM <= 20;


-- ==================== 2. GET_CUSTOMER_INFO ====================
-- 说明: 客户基础查询，对齐 CUR_CUSTOMER_INFO。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01', I_CUSTOMER_CODE IS NULL
SELECT *
  FROM (SELECT 'customer' ITEM_TYPE,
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
                   LISTAGG('"' || BASE_DATA.COMPANY_CODE || '"', ',') WITHIN GROUP(ORDER BY BASE_DATA.COMPANY_CODE) || ']',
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
                   AND HOU.SHORT_CODE = FFV.FLEX_VALUE
                   AND FFV.FLEX_VALUE_SET_ID = 1015871
                   AND (HCA.LAST_UPDATE_DATE >= DATE '1990-01-01' OR
                       HP.LAST_UPDATE_DATE >= DATE '1990-01-01' OR
                       HPS.LAST_UPDATE_DATE >= DATE '1990-01-01' OR
                       HCSU.LAST_UPDATE_DATE >= DATE '1990-01-01' OR
                       HCAS.LAST_UPDATE_DATE >= DATE '1990-01-01' OR
                       FFV.LAST_UPDATE_DATE >= DATE '1990-01-01')) BASE_DATA
         GROUP BY BASE_DATA.CODE,
                  BASE_DATA.NAME,
                  BASE_DATA.STATUS
         ORDER BY BASE_DATA.CODE)
 WHERE ROWNUM <= 20;


-- ==================== 3. GET_COST_CENTER_BY_CODE ====================
-- 说明: 按成本中心编码查询，对齐 CUR_COST_CENTER_BY_CODE。
-- 参数条件: I_CENTER_CODE_STR IS NULL。如需指定编码，追加 INSTR 条件。
SELECT *
  FROM (SELECT 'costCenter' ITEM_TYPE,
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
         ORDER BY B.FLEX_VALUE)
 WHERE ROWNUM <= 20;


-- ==================== 4. GET_BACKUP_SEGMENT ====================
-- 说明: 备用段查询，对齐 CUR_BACKUP_SEGMENT。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT 'backup' ITEM_TYPE,
               SUBSTR(FVS.FLEX_VALUE_SET_NAME, -3, 3) || '_' || B.FLEX_VALUE CODE,
               T.DESCRIPTION NAME,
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
           AND NVL(B.SUMMARY_FLAG, 'N') = 'N'
           AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
           AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
           AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
           AND T.LANGUAGE = 'ZHS'
           AND B.LAST_UPDATE_DATE >= DATE '1990-01-01'
         ORDER BY B.FLEX_VALUE)
 WHERE ROWNUM <= 20;


-- ==================== 5. GET_DETAIL_SUBJECT_INFO ====================
-- 说明: 明细科目查询，对齐 CUR_DETAIL_SUBJECT。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT 'detail' ITEM_TYPE,
               SUBSTR(FVS.FLEX_VALUE_SET_NAME, -3, 3) || '_' || B.FLEX_VALUE CODE,
               B.FLEX_VALUE ORIGINAL_CODE,
               T.DESCRIPTION NAME,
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
           AND NVL(B.SUMMARY_FLAG, 'N') = 'N'
           AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
           AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
           AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
           AND T.LANGUAGE = 'ZHS'
           AND B.LAST_UPDATE_DATE >= DATE '1990-01-01'
         ORDER BY B.FLEX_VALUE)
 WHERE ROWNUM <= 20;


-- ==================== 6. GET_PRODUCT_LINE ====================
-- 说明: 产品线查询，对齐 CUR_PRODUCT_LINE。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT 'product' ITEM_TYPE,
               B.FLEX_VALUE CODE,
               T.DESCRIPTION NAME,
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
           AND NVL(B.SUMMARY_FLAG, 'N') = 'N'
           AND NVL(B.ENABLED_FLAG, 'N') = 'Y'
           AND NVL(B.START_DATE_ACTIVE, TRUNC(SYSDATE)) <= TRUNC(SYSDATE)
           AND NVL(B.END_DATE_ACTIVE, TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE)
           AND B.LAST_UPDATE_DATE >= DATE '1990-01-01'
         ORDER BY B.FLEX_VALUE)
 WHERE ROWNUM <= 20;


-- ==================== 7. GET_VENDOR_INFO ====================
-- 说明: 供应商主信息，对齐 CUR_VENDOR_MAIN。
-- 供应商银行增量按付款工具链路判断，包含失效变更以触发覆盖同步。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01', I_VENDOR_NUMBER_STR IS NULL
WITH CONTACT_INFO AS
 (SELECT OBJECT_ID PARTY_ID,
         PERSON_LAST_NAME CONTACT,
         RAW_PHONE_NUMBER CONTACT_PHONE,
         EMAIL_ADDRESS CONTACT_MAIL,
         FAX_NUMBER FAX,
         ROW_NUMBER() OVER(PARTITION BY OBJECT_ID ORDER BY CONTACT_REQUEST_ID DESC NULLS LAST,
                           PERSON_LAST_NAME) RN
    FROM CUX_VENDOR_CONTACT_V),
SITE_INFO AS
 (SELECT ASSA.VENDOR_ID,
         RTRIM(NVL(ASSA.ADDRESS_LINE1, '') || NVL(ASSA.ADDRESS_LINE2, '') ||
               NVL(ASSA.ADDRESS_LINE3, '') || NVL(ASSA.ADDRESS_LINE4, '')) ADDRESS,
         NULL COMPANY_CODE,
         ROW_NUMBER() OVER(PARTITION BY ASSA.VENDOR_ID ORDER BY ASSA.LAST_UPDATE_DATE DESC NULLS LAST,
                           ASSA.VENDOR_SITE_ID DESC) RN
    FROM AP_SUPPLIER_SITES_ALL ASSA
    JOIN HR_OPERATING_UNITS HOU
      ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
   WHERE HOU.DATE_TO IS NULL
     AND NVL(HOU.SHORT_CODE, '#') <> '20'),
COMPANY_CODE_INFO AS
 (SELECT VENDOR_ID,
         '[' || LISTAGG('"' || SHORT_CODE || '"', ',') WITHIN GROUP(ORDER BY SHORT_CODE) || ']' RELEVANCE_COMPANY_CODE_LIST
    FROM (SELECT DISTINCT ASSA.VENDOR_ID, HOU.SHORT_CODE SHORT_CODE
            FROM AP_SUPPLIER_SITES_ALL ASSA
            JOIN HR_OPERATING_UNITS HOU
              ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
           WHERE HOU.DATE_TO IS NULL
             AND HOU.SHORT_CODE IS NOT NULL
             AND HOU.SHORT_CODE <> '20'
             AND NVL(ASSA.INACTIVE_DATE, SYSDATE + 1) >= SYSDATE)
   GROUP BY VENDOR_ID)
SELECT *
  FROM (SELECT PV.SEGMENT1 VENDOR_NUMBER,
               NULL UPDATED_VENDOR_NUMBER,
               PV.VENDOR_NAME VENDOR_NAME,
               'all' APPLICABLE_PERSON_SCOPE,
               SI.COMPANY_CODE,
               CASE
                  WHEN NVL(TRUNC(ASS.START_DATE_ACTIVE), TRUNC(SYSDATE)) <= TRUNC(SYSDATE) AND
                       NVL(TRUNC(ASS.END_DATE_ACTIVE), TRUNC(SYSDATE) + 1) >= TRUNC(SYSDATE) THEN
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
         WHERE NVL(ASS.END_DATE_ACTIVE, DATE '2026-06-22' + 1) >= DATE '2026-06-22'
           AND EXISTS
         (SELECT 1
                FROM AP_SUPPLIER_SITES_ALL ASSA
                JOIN HR_OPERATING_UNITS HOU
                  ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
               WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
                 AND HOU.DATE_TO IS NULL
                 AND NVL(HOU.SHORT_CODE, '#') <> '20')
           AND (PV.LAST_UPDATE_DATE > DATE '1990-01-01' OR ASS.LAST_UPDATE_DATE > DATE '1990-01-01' OR
               NVL(ZPT.LAST_UPDATE_DATE, DATE '1990-01-01') > DATE '1990-01-01' OR EXISTS
                (SELECT 1
                   FROM AP_SUPPLIER_SITES_ALL ASSA
                   JOIN HR_OPERATING_UNITS HOU
                     ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
                  WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
                    AND HOU.DATE_TO IS NULL
                    AND NVL(HOU.SHORT_CODE, '#') <> '20'
                    AND ASSA.LAST_UPDATE_DATE > DATE '1990-01-01') OR EXISTS
                (SELECT 1
                   FROM IBY_EXTERNAL_PAYEES_ALL EPA
                   JOIN IBY_PMT_INSTR_USES_ALL PIU
                     ON PIU.EXT_PMT_PARTY_ID = EPA.EXT_PAYEE_ID
                  JOIN IBY_EXT_BANK_ACCOUNTS IEBA
                     ON IEBA.EXT_BANK_ACCOUNT_ID = PIU.INSTRUMENT_ID
                  WHERE EPA.PAYEE_PARTY_ID = ASS.PARTY_ID
                    -- 1.4 仅统计供应商头层付款对象的银行变更，排除供应商地点层银行。
                    AND EPA.SUPPLIER_SITE_ID IS NULL
                    AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
                    AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS'
                    AND (EPA.LAST_UPDATE_DATE > DATE '1990-01-01' OR
                        PIU.LAST_UPDATE_DATE > DATE '1990-01-01' OR
                        IEBA.LAST_UPDATE_DATE > DATE '1990-01-01')))
         ORDER BY PV.SEGMENT1)
 WHERE ROWNUM <= 20;


-- ==================== 8. GET_VENDOR_INFO - BANK ACCOUNTS ====================
-- 说明: 供应商银行信息明细，对齐 CUR_VENDOR_BANK；实际接口中嵌套在 GET_VENDOR_INFO 返回。
-- 供应商银行范围不过滤失效，状态按付款工具、付款对象和银行账户失效时间判断。
-- 参数条件: VENDOR_SCOPE 使用 CUR_VENDOR_MAIN 同口径。
WITH VENDOR_SCOPE AS
 (SELECT ASS.VENDOR_ID,
         ASS.PARTY_ID,
         PV.SEGMENT1 VENDOR_NUMBER
    FROM AP_SUPPLIERS ASS
    JOIN PO_VENDORS PV
      ON PV.VENDOR_ID = ASS.VENDOR_ID
    LEFT JOIN ZX_PARTY_TAX_PROFILE ZPT
      ON ZPT.PARTY_ID = ASS.PARTY_ID
     AND ZPT.PARTY_TYPE_CODE = 'THIRD_PARTY'
   WHERE NVL(ASS.END_DATE_ACTIVE, DATE '2026-06-22' + 1) >= DATE '2026-06-22'
     AND EXISTS
   (SELECT 1
          FROM AP_SUPPLIER_SITES_ALL ASSA
          JOIN HR_OPERATING_UNITS HOU
            ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
         WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
           AND HOU.DATE_TO IS NULL
           AND NVL(HOU.SHORT_CODE, '#') <> '20')
     AND (PV.LAST_UPDATE_DATE > DATE '1990-01-01' OR ASS.LAST_UPDATE_DATE > DATE '1990-01-01' OR
         NVL(ZPT.LAST_UPDATE_DATE, DATE '1990-01-01') > DATE '1990-01-01' OR EXISTS
          (SELECT 1
             FROM AP_SUPPLIER_SITES_ALL ASSA
             JOIN HR_OPERATING_UNITS HOU
               ON HOU.ORGANIZATION_ID = ASSA.ORG_ID
            WHERE ASSA.VENDOR_ID = ASS.VENDOR_ID
              AND HOU.DATE_TO IS NULL
              AND NVL(HOU.SHORT_CODE, '#') <> '20'
              AND ASSA.LAST_UPDATE_DATE > DATE '1990-01-01') OR EXISTS
          (SELECT 1
             FROM IBY_EXTERNAL_PAYEES_ALL EPA
             JOIN IBY_PMT_INSTR_USES_ALL PIU
               ON PIU.EXT_PMT_PARTY_ID = EPA.EXT_PAYEE_ID
            JOIN IBY_EXT_BANK_ACCOUNTS IEBA
               ON IEBA.EXT_BANK_ACCOUNT_ID = PIU.INSTRUMENT_ID
            WHERE EPA.PAYEE_PARTY_ID = ASS.PARTY_ID
              -- 1.4 仅统计供应商头层付款对象的银行变更，排除供应商地点层银行。
              AND EPA.SUPPLIER_SITE_ID IS NULL
              AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
              AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS'
              AND (EPA.LAST_UPDATE_DATE > DATE '1990-01-01' OR
                  PIU.LAST_UPDATE_DATE > DATE '1990-01-01' OR
                  IEBA.LAST_UPDATE_DATE > DATE '1990-01-01'))))
SELECT *
  FROM (SELECT ACCOUNT_ID,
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
               ACCOUNT_MARK,
               VENDOR_NUMBER
          FROM (SELECT IEBA.EXT_BANK_ACCOUNT_ID ACCOUNT_ID,
               NVL(IEBA.BANK_ACCOUNT_NUM_ELECTRONIC, IEBA.BANK_ACCOUNT_NUM) BANK_ACCOUNT,
               'BANKCARD_ACCOUNT' ACCOUNT_TYPE,
               NULL PRIMARY_FLAG,
               NULL OWNER_NAME,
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
               VS.VENDOR_NUMBER,
               -- 1.3 同一银行账户存在多条付款工具分配时，优先保留有效分配；
               --     仅存在失效分配时保留最新失效分配，避免与接口输出不一致。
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
          FROM VENDOR_SCOPE VS
          JOIN AP_SUPPLIERS ASS
            ON ASS.VENDOR_ID = VS.VENDOR_ID
           AND ASS.PARTY_ID = VS.PARTY_ID
          JOIN IBY_EXTERNAL_PAYEES_ALL EPA
            ON EPA.PAYEE_PARTY_ID = ASS.PARTY_ID
          JOIN IBY_PMT_INSTR_USES_ALL PIU
            ON PIU.EXT_PMT_PARTY_ID = EPA.EXT_PAYEE_ID
          JOIN IBY_EXT_BANK_ACCOUNTS IEBA
            ON IEBA.EXT_BANK_ACCOUNT_ID = PIU.INSTRUMENT_ID
          LEFT JOIN IBY_EXTERNAL_BANK_ACCOUNTS_V IEB
            ON IEB.BANK_ACCOUNT_ID = IEBA.EXT_BANK_ACCOUNT_ID
         WHERE -- 1.2 仅输出供应商头层付款对象的银行账户，失效状态由 STATUS 字段表达。
               EPA.SUPPLIER_SITE_ID IS NULL
           AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
           AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS')
         WHERE RN = 1
         ORDER BY ACCOUNT_ID)
 WHERE ROWNUM <= 20;


-- ==================== 9. GET_VENDOR_SITE_INFO ====================
-- 说明: 供应商地点层查询，对齐 CUR_VENDOR_SITE_INFO。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT NULL ID,
               APS.VENDOR_SITE_ID VENDOR_SITE_ID,
               APS.VENDOR_SITE_CODE VENDOR_SITE_CODE,
               TO_CHAR(APL.VENDOR_ID) VENDOR_ID,
               APL.SEGMENT1 VENDOR_NUMBER,
               HOU.SHORT_CODE ENTITY_CODE,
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
           AND NVL(HOU.SHORT_CODE, '#') <> '20'
           AND (APL.LAST_UPDATE_DATE >= DATE '1990-01-01' OR APS.LAST_UPDATE_DATE >= DATE '1990-01-01')
         ORDER BY APL.SEGMENT1,
                  APS.VENDOR_SITE_CODE)
 WHERE ROWNUM <= 20;


-- ==================== 10. GET_COMPANY_INFO ====================
-- 说明: 公司信息查询，对齐 CUR_COMPANY_INFO。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT HOU.SHORT_CODE COMPANY_CODE,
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
            ON XEP.LEGAL_ENTITY_ID = HOU.DEFAULT_LEGAL_CONTEXT_ID
          LEFT JOIN XLE_REGISTRATIONS XR
            ON XR.SOURCE_ID = XEP.LEGAL_ENTITY_ID
           AND XR.SOURCE_TABLE = 'XLE_ENTITY_PROFILES'
         WHERE FFV.FLEX_VALUE_SET_ID = 1015871
           AND (FFV.LAST_UPDATE_DATE >= DATE '1990-01-01' OR FFT.LAST_UPDATE_DATE >= DATE '1990-01-01' OR
               GL.LAST_UPDATE_DATE >= DATE '1990-01-01')
         ORDER BY HOU.SHORT_CODE)
 WHERE ROWNUM <= 20;


-- ==================== 11. GET_RATE_INFO ====================
-- 说明: 汇率查询，对齐 CUR_RATE_INFO。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT TO_CURRENCY BASE_CURRENCY_CODE,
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
           AND CONVERSION_DATE >= DATE '2025-01-01'
           AND CONVERSION_DATE < ADD_MONTHS(TRUNC(SYSDATE, 'YYYY'), 12)
           AND LAST_UPDATE_DATE >= DATE '1990-01-01'
         ORDER BY FROM_CURRENCY,
                  TO_CURRENCY,
                  CONVERSION_DATE DESC,
                  USER_CONVERSION_TYPE)
 WHERE ROWNUM <= 20;


-- ==================== 12. GET_ACCOUNT_INFO ====================
-- 说明: 科目信息查询，对齐 CUR_ACCOUNT_INFO。
-- 参数条件: I_OPERATE_DATE = DATE '1990-01-01'
SELECT *
  FROM (SELECT 'ALPHA_GL_ACC' ACCOUNT_SET_CODE,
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
           AND T.DESCRIPTION IS NOT NULL
           AND B.LAST_UPDATE_DATE >= DATE '1990-01-01'
         ORDER BY B.FLEX_VALUE)
 WHERE ROWNUM <= 20;


-- ==================== 13. GET_BAL_JE_LINES ====================
-- 参数条件: I_PERIOD_NAME = '2026-05'
-- 说明: 日记账分录明细行查询，对齐 CUR_BAL_JE_LINES（V1.6）。
-- 对齐口径: PERIOD_NAME 精确匹配、STATUS = 'P'、ALPHA_GL_ACC 值集第一字段 = 'Y'、排除费控AP发票凭证。
SELECT GCC.CONCATENATED_SEGMENTS,
       S1.DESCRIPTION || '.' || S2.DESCRIPTION || '.' || S3.DESCRIPTION || '.' ||
       S4.DESCRIPTION || '.' || S5.DESCRIPTION || '.' || S6.DESCRIPTION || '.' ||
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
       L.CURRENCY_CODE,
       L.VOUCHER_NUMBER,
       L.USER_JE_CATEGORY_NAME,
       L.LINE_DESC,
       L.ENTERED_DR,
       L.ENTERED_CR,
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
  FROM CUX_GL_BAL_JE_LINES_V L,
       GL_CODE_COMBINATIONS_KFV GCC,
       FND_FLEX_VALUES_VL S1,
       FND_FLEX_VALUES_VL S2,
       FND_FLEX_VALUES_VL S3,
       FND_FLEX_VALUES_VL S4,
       FND_FLEX_VALUES_VL S5,
       FND_FLEX_VALUES_VL S6,
       FND_FLEX_VALUES_VL S7
 WHERE L.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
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
   AND SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES, 1, 1) = 'Y'
   AND L.STATUS = 'P'
   AND L.PERIOD_NAME = '2026-05'
   -- V1.6 排除费控系统(HEC)创建的AP发票凭证（先限定 AP_INVOICES 防撞号）
   AND (L.ENTITY_CODE IS NULL
        OR L.ENTITY_CODE <> 'AP_INVOICES'
        OR NOT EXISTS (SELECT 1
                         FROM AP_INVOICES_ALL AI
                        WHERE AI.INVOICE_ID = L.SOURCE_ID
                          AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                          -- V1.7 排除费控发票产生的AP付款凭证（经 AP_INVOICE_PAYMENTS_ALL 追溯发票；混票整单排除）
                          AND (L.ENTITY_CODE IS NULL
                               OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                               OR NOT EXISTS (SELECT 1
                                           FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                AP_INVOICES_ALL         AI
                                          WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                            AND AI.INVOICE_ID = AIP.INVOICE_ID
                                            AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                          -- V1.7 排除费控GL直连日记账（来源名固定 '费控导入'）
                          AND (L.USER_JE_SOURCE_NAME IS NULL
                               OR L.USER_JE_SOURCE_NAME <> '费控导入');

-- ---- V1.7/V1.3 基线核验（对齐 CUR_BAL_JE_LINES：期间精确匹配 + STATUS='P' + ALPHA_GL_ACC 第一字段='Y' + 排除费控AP发票/付款/GL直连凭证）----
-- 三个独立的单次扫描 SELECT（Q1/Q2/Q3），兼容 MCP query / execute_batch 工具（不使用 WITH CTE）。
-- UAT 参考基线（2026-08-08 实测）：Q1: BASE_ROWS=10773, BASE_VOUCHERS=11, AFTER_ROWS=10455, AFTER_VOUCHERS=8, HEC_ROWS=317, PAY_ROWS=1, GL_ROWS=0;
-- Q2: COLLIDE_TOTAL=0, V17_EXCLUDED_COLLIDE=0; Q3: VOUCHERS=11, UNBAL_BEFORE=10, MIXED_VOUCHERS=2, UNBAL_AFTER=8, NEW_UNBAL=0。
-- PROD 同窗口参考（2026-05）：Q1: 48282,390,46132,351,2149,1,0; Q3: 390,374,21,337, NEW_UNBAL=0。
-- 数据增长时以 live 结果为准；重点核对：HEC_ROWS/PAY_ROWS/GL_ROWS 为本次排除的费控行数、撞号行不被排除（V17_EXCLUDED_COLLIDE=0）、不新增不平衡（NEW_UNBAL=0）。

-- Q1 基线对比：过滤前后行数/凭证数 + 费控行数分解（HEC_ROWS=AP发票凭证, PAY_ROWS=付款凭证, GL_ROWS=GL直连日记账）
SELECT COUNT(*) BASE_ROWS,
       COUNT(DISTINCT L.JE_HEADER_ID) BASE_VOUCHERS,
       SUM(CASE WHEN ((L.ENTITY_CODE IS NULL
                       OR L.ENTITY_CODE <> 'AP_INVOICES'
                       OR NOT EXISTS (SELECT 1
                                        FROM AP_INVOICES_ALL AI
                                       WHERE AI.INVOICE_ID = L.SOURCE_ID
                                         AND AI.SOURCE = 'CUX_EMS_INVOICE'))
                      AND (L.ENTITY_CODE IS NULL
                               OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                               OR NOT EXISTS (SELECT 1
                                             FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                  AP_INVOICES_ALL         AI
                                            WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                              AND AI.INVOICE_ID = AIP.INVOICE_ID
                                              AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                      AND (L.USER_JE_SOURCE_NAME IS NULL
                           OR L.USER_JE_SOURCE_NAME <> '费控导入'))
                THEN 1 ELSE 0 END) AFTER_ROWS,
       COUNT(DISTINCT CASE WHEN ((L.ENTITY_CODE IS NULL
                                  OR L.ENTITY_CODE <> 'AP_INVOICES'
                                  OR NOT EXISTS (SELECT 1
                                                   FROM AP_INVOICES_ALL AI
                                                  WHERE AI.INVOICE_ID = L.SOURCE_ID
                                                    AND AI.SOURCE = 'CUX_EMS_INVOICE'))
                                 AND (L.ENTITY_CODE IS NULL
                                          OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                                          OR NOT EXISTS (SELECT 1
                                                        FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                             AP_INVOICES_ALL         AI
                                                       WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                                         AND AI.INVOICE_ID = AIP.INVOICE_ID
                                                         AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                                 AND (L.USER_JE_SOURCE_NAME IS NULL
                                      OR L.USER_JE_SOURCE_NAME <> '费控导入'))
                           THEN L.JE_HEADER_ID END) AFTER_VOUCHERS,
       SUM(CASE WHEN L.ENTITY_CODE = 'AP_INVOICES'
                 AND EXISTS (SELECT 1
                               FROM AP_INVOICES_ALL AI
                              WHERE AI.INVOICE_ID = L.SOURCE_ID
                                AND AI.SOURCE = 'CUX_EMS_INVOICE')
                THEN 1 ELSE 0 END) HEC_ROWS,
       SUM(CASE WHEN L.ENTITY_CODE = 'AP_PAYMENTS'
                 AND EXISTS (SELECT 1
                               FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                    AP_INVOICES_ALL         AI
                              WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                AND AI.INVOICE_ID = AIP.INVOICE_ID
                                AND AI.SOURCE     = 'CUX_EMS_INVOICE')
                THEN 1 ELSE 0 END) PAY_ROWS,
       SUM(CASE WHEN L.USER_JE_SOURCE_NAME = '费控导入' THEN 1 ELSE 0 END) GL_ROWS
  FROM CUX_GL_BAL_JE_LINES_V L,
       GL_CODE_COMBINATIONS_KFV GCC,
       FND_FLEX_VALUES_VL S3
 WHERE L.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
   AND S3.FLEX_VALUE_SET_ID = 1015873
   AND S3.FLEX_VALUE = GCC.SEGMENT3
   AND SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES, 1, 1) = 'Y'
   AND L.STATUS = 'P'
   AND L.PERIOD_NAME = '2026-05';

-- Q2 撞号保留检查：非 AP_INVOICES/AP_PAYMENTS 行即使 SOURCE_ID 撞上费控 INVOICE_ID，也不得被排除（V17_EXCLUDED_COLLIDE 期望 0）
SELECT SUM(CASE WHEN L.ENTITY_CODE NOT IN ('AP_INVOICES', 'AP_PAYMENTS')
                 AND EXISTS (SELECT 1
                               FROM AP_INVOICES_ALL AI
                              WHERE AI.INVOICE_ID = L.SOURCE_ID
                                AND AI.SOURCE = 'CUX_EMS_INVOICE')
                THEN 1 ELSE 0 END) COLLIDE_TOTAL,
       SUM(CASE WHEN L.ENTITY_CODE NOT IN ('AP_INVOICES', 'AP_PAYMENTS')
                 AND EXISTS (SELECT 1
                               FROM AP_INVOICES_ALL AI
                              WHERE AI.INVOICE_ID = L.SOURCE_ID
                                AND AI.SOURCE = 'CUX_EMS_INVOICE')
                 AND NOT ((L.ENTITY_CODE IS NULL
                           OR L.ENTITY_CODE <> 'AP_INVOICES'
                           OR NOT EXISTS (SELECT 1
                                            FROM AP_INVOICES_ALL AI
                                           WHERE AI.INVOICE_ID = L.SOURCE_ID
                                             AND AI.SOURCE = 'CUX_EMS_INVOICE'))
                          AND (L.ENTITY_CODE IS NULL
                                   OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                                   OR NOT EXISTS (SELECT 1
                                                 FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                      AP_INVOICES_ALL         AI
                                                WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                                  AND AI.INVOICE_ID = AIP.INVOICE_ID
                                                  AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                          AND (L.USER_JE_SOURCE_NAME IS NULL
                               OR L.USER_JE_SOURCE_NAME <> '费控导入'))
                THEN 1 ELSE 0 END) V17_EXCLUDED_COLLIDE
  FROM CUX_GL_BAL_JE_LINES_V L,
       GL_CODE_COMBINATIONS_KFV GCC,
       FND_FLEX_VALUES_VL S3
 WHERE L.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
   AND S3.FLEX_VALUE_SET_ID = 1015873
   AND S3.FLEX_VALUE = GCC.SEGMENT3
   AND SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES, 1, 1) = 'Y'
   AND L.STATUS = 'P'
   AND L.PERIOD_NAME = '2026-05';

-- Q3 借贷平衡复核 + 不新增不平衡检查（差额>0.005；UAT 2026-05 实测：UNBAL_BEFORE=10 -> UNBAL_AFTER=8, NEW_UNBAL=0）
SELECT COUNT(*) VOUCHERS,
       SUM(CASE WHEN ABS(DR - CR) > 0.005 THEN 1 ELSE 0 END) UNBAL_BEFORE,
       SUM(CASE WHEN HEC_CNT > 0 AND KEPT_CNT > 0 THEN 1 ELSE 0 END) MIXED_VOUCHERS,
       SUM(CASE WHEN KEPT_CNT > 0 AND ABS(KDR - KCR) > 0.005 THEN 1 ELSE 0 END) UNBAL_AFTER,
       SUM(CASE WHEN ABS(DR - CR) <= 0.005 AND KEPT_CNT > 0 AND ABS(KDR - KCR) > 0.005 THEN 1 ELSE 0 END) NEW_UNBAL
  FROM (SELECT L.JE_HEADER_ID,
               SUM(NVL(L.ACCOUNTED_DR, 0)) DR,
               SUM(NVL(L.ACCOUNTED_CR, 0)) CR,
               SUM(CASE WHEN L.ENTITY_CODE = 'AP_INVOICES'
                         AND EXISTS (SELECT 1
                                       FROM AP_INVOICES_ALL AI
                                      WHERE AI.INVOICE_ID = L.SOURCE_ID
                                        AND AI.SOURCE = 'CUX_EMS_INVOICE')
                        THEN 1 ELSE 0 END) HEC_CNT,
               SUM(CASE WHEN ((L.ENTITY_CODE IS NULL
                               OR L.ENTITY_CODE <> 'AP_INVOICES'
                               OR NOT EXISTS (SELECT 1
                                                FROM AP_INVOICES_ALL AI
                                               WHERE AI.INVOICE_ID = L.SOURCE_ID
                                                 AND AI.SOURCE = 'CUX_EMS_INVOICE'))
                              AND (L.ENTITY_CODE IS NULL
                                       OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                                       OR NOT EXISTS (SELECT 1
                                                     FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                          AP_INVOICES_ALL         AI
                                               WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                                 AND AI.INVOICE_ID = AIP.INVOICE_ID
                                                 AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                              AND (L.USER_JE_SOURCE_NAME IS NULL
                                   OR L.USER_JE_SOURCE_NAME <> '费控导入'))
                        THEN 1 ELSE 0 END) KEPT_CNT,
               SUM(CASE WHEN ((L.ENTITY_CODE IS NULL
                               OR L.ENTITY_CODE <> 'AP_INVOICES'
                               OR NOT EXISTS (SELECT 1
                                                FROM AP_INVOICES_ALL AI
                                               WHERE AI.INVOICE_ID = L.SOURCE_ID
                                                 AND AI.SOURCE = 'CUX_EMS_INVOICE'))
                              AND (L.ENTITY_CODE IS NULL
                                       OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                                       OR NOT EXISTS (SELECT 1
                                                     FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                          AP_INVOICES_ALL         AI
                                               WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                                 AND AI.INVOICE_ID = AIP.INVOICE_ID
                                                 AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                              AND (L.USER_JE_SOURCE_NAME IS NULL
                                   OR L.USER_JE_SOURCE_NAME <> '费控导入'))
                        THEN NVL(L.ACCOUNTED_DR, 0) ELSE 0 END) KDR,
               SUM(CASE WHEN ((L.ENTITY_CODE IS NULL
                               OR L.ENTITY_CODE <> 'AP_INVOICES'
                               OR NOT EXISTS (SELECT 1
                                                FROM AP_INVOICES_ALL AI
                                               WHERE AI.INVOICE_ID = L.SOURCE_ID
                                                 AND AI.SOURCE = 'CUX_EMS_INVOICE'))
                              AND (L.ENTITY_CODE IS NULL
                                       OR L.ENTITY_CODE <> 'AP_PAYMENTS'
                                       OR NOT EXISTS (SELECT 1
                                                     FROM AP_INVOICE_PAYMENTS_ALL AIP,
                                                          AP_INVOICES_ALL         AI
                                               WHERE AIP.CHECK_ID  = L.SOURCE_ID
                                                 AND AI.INVOICE_ID = AIP.INVOICE_ID
                                                 AND AI.SOURCE     = 'CUX_EMS_INVOICE'))
                              AND (L.USER_JE_SOURCE_NAME IS NULL
                                   OR L.USER_JE_SOURCE_NAME <> '费控导入'))
                        THEN NVL(L.ACCOUNTED_CR, 0) ELSE 0 END) KCR
          FROM CUX_GL_BAL_JE_LINES_V L,
               GL_CODE_COMBINATIONS_KFV GCC,
               FND_FLEX_VALUES_VL S3
         WHERE L.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
           AND S3.FLEX_VALUE_SET_ID = 1015873
           AND S3.FLEX_VALUE = GCC.SEGMENT3
           AND SUBSTR(S3.COMPILED_VALUE_ATTRIBUTES, 1, 1) = 'Y'
           AND L.STATUS = 'P'
           AND L.PERIOD_NAME = '2026-05'
         GROUP BY L.JE_HEADER_ID);
