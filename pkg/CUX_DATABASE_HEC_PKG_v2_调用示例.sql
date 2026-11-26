SET SERVEROUTPUT ON SIZE UNLIMITED;

/*===============================================================
  1. GET_COST_CENTER 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_v2.GET_COST_CENTER(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_COST_CENTER 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "costCenterCode": "costCenter",
    "name": "职能部门:综合部:其他",
    "code": "100101",
    "parentCostCenterItemCode": "10",
    "sequenceNumber": null,
    "managerEmployeeId": null,
    "setOfBooksCode": null,
    "enabled": true,
    "publicV2": null,
    "allTenant": true,
    "companyCodes": null,
    "primaryDepartment": null,
    "secondaryDepartment": null,
    "relevance": null,
    "customFormValues": [
      {
        "fieldOID": "IFPARENTFLAG",
        "value": "N"
      },
      {
        "fieldOID": "EXPENSEPROPERTY",
        "value": "管理费用"
      }
    ],
    "isQuerySubdivision": null,
    "costCenterItemPositionList": null,
    "commonChild": null,
    "primaryCompanyCode": null,
    "coverMode": null,
    "remark": null
  }
]
*/

/*===============================================================
  1. GET_DETAIL_SUBJECT_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_V2.GET_DETAIL_SUBJECT_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_DETAIL_SUBJECT_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "costCenterCode": "detail",
    "name": "-",
    "code": "100_0",
    "parentCostCenterItemCode": null,
    "sequenceNumber": null,
    "managerEmployeeId": null,
    "setOfBooksCode": "100",
    "enabled": true,
    "publicV2": true,
    "allTenant": false,
    "companyCodes": ["100"],
    "primaryDepartment": null,
    "secondaryDepartment": null,
    "relevance": null,
    "customFormValues": [
      {
        "fieldCode": "IFPARENTFLAG",
        "value": "N"
      }
    ],
    "isQuerySubdivision": null,
    "costCenterItemPositionList": null,
    "commonChild": null,
    "primaryCompanyCode": null,
    "coverMode": null,
    "remark": null
  }
]
*/

/*===============================================================
  1. GET_CUSTOMER_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06",
  "P_CUSTOMER_CODE": "GD00057"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_V2.GET_CUSTOMER_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_CUSTOMER_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "costCenterCode": "customer",
    "name": "奥飞娱乐股份有限公司(国内)",
    "code": "GD00057",
    "parentCostCenterItemCode": null,
    "sequenceNumber": null,
    "managerEmployeeId": null,
    "setOfBooksCode": null,
    "enabled": true,
    "publicV2": true,
    "allTenant": false,
    "companyCodes": ["102","192","101","630","104","214","128"],
    "primaryDepartment": null,
    "secondaryDepartment": null,
    "relevance": null,
    "customFormValues": [],
    "isQuerySubdivision": null,
    "costCenterItemPositionList": null,
    "commonChild": null,
    "primaryCompanyCode": null,
    "coverMode": null,
    "remark": null
  }
]
*/

/*===============================================================
  1. GET_COMPANY_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   /* v4.0 2026-04-23 修改说明
      GET_COMPANY_INFO 当前定义在 CUX_DATABASE_HEC_PKG_V4_DRAFT.PCK 对应的正式包中。
      如果数据库里已经发布到 CUX_DATABASE_HEC_PKG_v2，则把下面包名替换为 CUX_DATABASE_HEC_PKG_v2。 */
   RESULT := CUX_DATABASE_HEC_PKG.GET_COMPANY_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_COMPANY_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "companyCode": "100",
    "name": "Alpha Group Co.,Ltd",
    "legalEntityOID": "2029",
    "countryCode": "CN",
    "parentCompanyCode": null,
    "isEnabled": true,
    "startDateActive": "2014-11-28",
    "endDateActive": null,
    "address": null,
    "customFormValues": [
      {
        "fieldOID": "ENTITYNAME",
        "value": "奥飞娱乐股份有限公司"
      },
      {
        "fieldOID": "taxpayerNumber",
        "value": "91440500617557490G"
      }
    ],
    "functionalCurrencyCode": "CNY",
    "language": "ZHS",
    "remark": null
  }
]
*/

/*===============================================================
  1. GET_RATE_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   /* v4.0 2026-04-23 修改说明
      GET_RATE_INFO 当前定义在 CUX_DATABASE_HEC_PKG_V4_DRAFT.PCK 对应的正式包中。
      如果数据库里已经发布到 CUX_DATABASE_HEC_PKG_v2，则把下面包名替换为 CUX_DATABASE_HEC_PKG_v2。 */
   RESULT := CUX_DATABASE_HEC_PKG.GET_RATE_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_RATE_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "baseCurrencyCode": "CNY",
    "currencyCode": "USD",
    "rate": 6.705,
    "applyDate": "2020-11-01",
    "setOfBooksCode": "DEFAULT_SOB"
  }
]
*/

/*===============================================================
  1. GET_ACCOUNT_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   /* v4.0 2026-04-23 修改说明
      GET_ACCOUNT_INFO 当前定义在 CUX_DATABASE_HEC_PKG_V4_DRAFT.PCK 对应的正式包中。
      如果数据库里已经发布到 CUX_DATABASE_HEC_PKG_v2，则把下面包名替换为 CUX_DATABASE_HEC_PKG_v2。 */
   RESULT := CUX_DATABASE_HEC_PKG.GET_ACCOUNT_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_ACCOUNT_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "accountSetCode": "DEFAULT_ACC",
    "accountCode": "1613",
    "accountName": "使用权资产",
    "accountType": "资产",
    "balanceDirection": null,
    "reportType": null,
    "auxiliaryAccount01": null,
    "auxiliaryAccount02": null,
    "summaryFlag": null,
    "enabled": true
  }
]
*/

/*===============================================================
  1. GET_VENDOR_SITE_INFO 使用例子

  请求参数说明（P_REQUEST_DATA，JSON 对象，以下字段均为可选）：
  - operateDate  / P_OPERATE_DATE  : String，否，增量同步操作日期，
                                     格式 YYYY-MM-DD HH24:MI:SS，
                                     未传时默认 1990-01-01 00:00:00
  - vendorId     / P_VENDOR_ID     : String/Number，否，供应商ID，
                                     对应 AP_SUPPLIERS.VENDOR_ID，精确匹配（=），
                                     未传或为空时不限制供应商ID
  - vendorNumber / P_VENDOR_NUMBER : String/Number，否，供应商编码，
                                     对应 AP_SUPPLIERS.SEGMENT1，精确匹配（=），
                                     未传或为空时不限制供应商编码
  - address      / P_ADDRESS       : String，否，供应商地址，
                                     对应 AP_SUPPLIER_SITES_ALL.ADDRESS_LINE1，
                                     模糊匹配（LIKE '%address%'），未传或为空时不限制地址
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "operateDate": "2020-10-16 11:47:06",
  "vendorId": "437994",
  "vendorNumber": "108732",
  "address": "广州"
}
~');

   /* 仅按增量日期查询时，可只传 operateDate / P_OPERATE_DATE；
      与 vendorId、vendorNumber、address 同时传入时按 AND 关系组合过滤。 */
   RESULT := CUX_DATABASE_HEC_PKG_V2.GET_VENDOR_SITE_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
   DBMS_OUTPUT.PUT_LINE('RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
   DBMS_OUTPUT.PUT_LINE('RETURN_DATA=' || RESULT(1).RETURN_DATA);
END;
/

/*===============================================================
  2. GET_VENDOR_SITE_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "id": "123497",
    "vendorSiteId": "123497",
    "vendorSiteCode": "原创",
    "vendorId": "437994",
    "vendorNumber": "108732",
    "entityCode": "113",
    "address": "原创",
    "inactiveDate": null,
    "status": true,
    "payCodeComb": "113.0.22020201.0.0.0.0",
    "prepayCodeComb": "113.0.112301.0.0.0.0",
    "billsPayableAccount": null,
    "phone": null,
    "emailAddress": null
  }
]
*/

/*===============================================================
  1. GET_PRODUCT_LINE 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_v2.GET_PRODUCT_LINE(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_PRODUCT_LINE 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "costCenterCode": "product",
    "name": "消费电子",
    "code": "P001",
    "parentCostCenterItemCode": "P000",
    "sequenceNumber": null,
    "managerEmployeeId": null,
    "setOfBooksCode": null,
    "enabled": true,
    "publicV2": null,
    "allTenant": false,
    "companyCodes": null,
    "primaryDepartment": null,
    "secondaryDepartment": null,
    "relevance": null,
    "customFormValues": [
      {
        "fieldOID": "IFPARENTFLAG",
        "value": "N"
      }
    ],
    "isQuerySubdivision": null,
    "costCenterItemPositionList": null,
    "commonChild": null,
    "primaryCompanyCode": null,
    "coverMode": null,
    "remark": null
  }
]
*/

/*===============================================================
  1. GET_BACKUP_SEGMENT 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "2020-10-16 11:47:06"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_v2.GET_BACKUP_SEGMENT(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_BACKUP_SEGMENT 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "costCenterCode": "backup",
    "name": "研发费用:2018:通关轨道玩具-超级飞侠",
    "code": "1720",
    "parentCostCenterItemCode": "17",
    "sequenceNumber": null,
    "managerEmployeeId": null,
    "setOfBooksCode": "100",
    "enabled": true,
    "publicV2": null,
    "allTenant": false,
    "companyCodes": ["102","192","101","630","104","214","128"],
    "primaryDepartment": null,
    "secondaryDepartment": null,
    "relevance": null,
    "customFormValues": [
      {
        "fieldOID": "IFPARENTFLAG",
        "value": "N"
      }
    ],
    "isQuerySubdivision": null,
    "costCenterItemPositionList": null,
    "commonChild": null,
    "primaryCompanyCode": null,
    "coverMode": null,
    "remark": null
  }
]
*/

/*===============================================================
  1. GET_VENDOR_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "P_OPERATE_DATE": "1900-10-16 11:47:06",
  "P_VENDOR_NUMBERS": ["1212121", "21321312"]
}
~');

   /* v4.0 2026-04-21 修改说明
      GET_VENDOR_INFO 当前定义在 CUX_DATABASE_HEC_PKG_V4_DRAFT.PCK 对应的正式包中。
      如果数据库里已经发布到 CUX_DATABASE_HEC_PKG_v2，则把下面包名替换为 CUX_DATABASE_HEC_PKG_v2。 */
   RESULT := CUX_DATABASE_HEC_PKG_v2.GET_VENDOR_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_VENDOR_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "vendorNumber": "1000311112456",
    "updatedVendorNumber": null,
    "vendorName": "宁夏回族自治区盐业公司银川分公司",
    "applicablePersonScope": "all",
    "companyCode": "102",
    "status": 1002,
    "artificialPerson": null,
    "taxIdNumber": "17899011WED109",
    "contact": "李汇",
    "contactPhone": "19087766666",
    "contactMail": "19087766666@163.com",
    "fax": null,
    "address": "上海市普陀区金环商务花园",
    "notes": null,
    "bankAccounts": [
      {
        "bankAccount": "29-107001040003527",
        "accountType": "BANKCARD_ACCOUNT",
        "primaryFlag": null,
        "ownerName": "银行账户户名",
        "venBankNumberName": "银行户名",
        "bankOperatorNumber": "103871010707",
        "accountMark": null,
        "status": 1002,
        "customFormValues": [
          {
            "fieldCode": "BANK_NAME",
            "value": "中国工商银行"
          },
          {
            "fieldCode": "BANK_BRANCH_NAME",
            "value": "中国工商银行银川分行"
          }
        ],
        "remark": null,
        "bankAddress": "中国工商银行 中国工商银行银川分行",
        "companyRange": null,
        "companyList": null,
        "companyGroupList": null,
        "currencyList": "CNY",
        "accountBusinessType": "EXTERNAL",
        "paymentMethodCode": null
      },
      {
        "bankAccount": "213123124231231",
        "accountType": "ALIPAY_LOGON_ID",
        "primaryFlag": null,
        "ownerName": "张三",
        "venBankNumberName": null,
        "bankOperatorNumber": null,
        "accountMark": null,
        "status": 1002,
        "customFormValues": [
          {
            "fieldCode": "BANK_NAME",
            "value": null
          },
          {
            "fieldCode": "BANK_BRANCH_NAME",
            "value": null
          }
        ],
        "remark": null,
        "bankAddress": null,
        "companyRange": null,
        "companyList": null,
        "companyGroupList": null,
        "currencyList": null,
        "accountBusinessType": null,
        "paymentMethodCode": null
      }
    ],
    "customFormValues": null,
    "effectiveDate": "2010-05-25 00:00:00",
    "expiredDate": null,
    "vendorTypeCode": "材料供应商-包装",
    "vendorPaymentList": null,
    "ownerEmployeeId": null,
    "countryCode": null,
    "unsupportedOperations": null,
    "relevanceCompanyCodeList": null,
    "unrelevanceCompanyCodeList": null,
    "relevanceUserList": null,
    "unrelevanceUsereList": null,
    "paymentMethodCode": null,
    "associatedVendorList": null,
    "coverMode": true,
    "relevanceCompanyGroupList": null,
    "unrelevanceCompanyGroupList": null
  }
]
*/

/*===============================================================
  1. GET_AP_PERIOD_INFO 使用例子（ERP 应付/总账期间信息查询）

  请求参数说明（P_REQUEST_DATA，JSON 对象，以下字段均为可选）：
  - operateDate / P_OPERATE_DATE : String，否，增量同步操作日期，
                                   格式 YYYY-MM-DD HH24:MI:SS，
                                   未传时默认 1990-01-01 00:00:00；
                                   过滤 GPS.LAST_UPDATE_DATE >= operateDate
                                   或 FFV.LAST_UPDATE_DATE >= operateDate
  - companyCode / P_COMPANY_CODE : String，否，公司编号，
                                   对应 HR_OPERATING_UNITS.SHORT_CODE（如 "100"），
                                   未传或为空时返回全部有效公司
  - periodName  / P_PERIOD_NAME  : String，否，会计期间，
                                   对应 GL_PERIOD_STATUSES.PERIOD_NAME（如 "2026-11"），
                                   未传或为空时返回全部符合条件的期间
  - moduleCode  / P_MODULE_CODE  : String，否，模块编码，
                                   支持 "AP"（应付，APPLICATION_ID=200）或
                                   "GL"（总账，APPLICATION_ID=101），不区分大小写；
                                   未传或为空时同时返回 AP 与 GL 两个模块的期间
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "operateDate": "2026-11-01 00:00:00",
  "companyCode": "100",
  "periodName": "2026-11",
  "moduleCode": "GL"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_V2.GET_AP_PERIOD_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
   DBMS_OUTPUT.PUT_LINE('RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
   DBMS_OUTPUT.PUT_LINE('RETURN_DATA=' || RESULT(1).RETURN_DATA);
END;
/

/*===============================================================
  2. GET_AP_PERIOD_INFO 返回结果报文 JSON 格式及输出字段说明

  外层返回结构：CUX_REQUEST_RES_TBL(1)
  - RETURN_STATUS : "S"=成功，"E"=业务校验失败（如报文为空），"U"=系统异常
  - RETURN_DATA   : 成功时为 JSON 数组字符串；失败时为错误消息文本

  RETURN_DATA 数组元素输出字段说明：
  - companyCode    : String，必填，公司编号（对应 HR_OPERATING_UNITS.SHORT_CODE，
                     且落在有效值集 ALPHA_GL_COM/1015871 内）
  - moduleCode     : String，必填，模块编码（"AP"=应付/APPLICATION_ID=200，
                     "GL"=总账/APPLICATION_ID=101）
  - periodName     : String，必填，会计期间（对应 GL_PERIOD_STATUSES.PERIOD_NAME，
                     限定 APPLICATION_ID IN (200, 101) 且 ADJUSTMENT_PERIOD_FLAG='N'，如 "2026-11"）
  - periodStatus   : String，必填，期间状态（对应期间是否打开：
                     CLOSING_STATUS='O' 返回 "Y"，其余 C/N/F/P 等返回 "N"）
  - updatedBy      : String，非必填，更新人账号（对应 FND_USER.USER_NAME，如 "AF_FA_ZENGZITONG"）
  - lastUpdateDate : String，非必填，更新日期（对应 GL_PERIOD_STATUSES.LAST_UPDATE_DATE，
                     格式 YYYY-MM-DD HH24:MI:SS，如 "2026-11-09 09:37:11"）
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "companyCode": "100",                  // 公司编号（String，必填）
    "moduleCode": "AP",                    // 模块编码：AP=应付，GL=总账（String，必填）
    "periodName": "2026-11",               // 会计期间（String，必填）
    "periodStatus": "Y",                   // 期间状态：打开为 Y，否则为 N（String，必填）
    "updatedBy": "AF_FA_ZENGZITONG",       // 更新人账号（String，非必填）
    "lastUpdateDate": "2026-11-09 09:37:11"// 更新日期，格式 YYYY-MM-DD HH24:MI:SS（String，非必填）
  },
  {
    "companyCode": "100",                  // 公司编号（String，必填）
    "moduleCode": "GL",                    // 模块编码：AP=应付，GL=总账（String，必填）
    "periodName": "2026-11",               // 会计期间（String，必填）
    "periodStatus": "Y",                   // 期间状态：打开为 Y，否则为 N（String，必填）
    "updatedBy": "AF_FA_ZENGZITONG",       // 更新人账号（String，非必填）
    "lastUpdateDate": "2026-11-09 09:37:11"// 更新日期，格式 YYYY-MM-DD HH24:MI:SS（String，非必填）
  }
]
*/
