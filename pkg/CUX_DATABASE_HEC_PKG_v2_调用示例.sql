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

   /* v4.0 2026-04-24 修改说明
      GET_VENDOR_SITE_INFO 当前定义在 CUX_DATABASE_HEC_PKG_V4_DRAFT.PCK 对应的正式包中。
      如果数据库里已经发布到 CUX_DATABASE_HEC_PKG_v2，则把下面包名替换为 CUX_DATABASE_HEC_PKG_v2。 */
   RESULT := CUX_DATABASE_HEC_PKG.GET_VENDOR_SITE_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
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
  1. GET_AP_PERIOD_INFO 使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "operateDate": "2026-11-01 00:00:00",
  "companyCode": "100",
  "periodName": "2026-11"
}
~');

   RESULT := CUX_DATABASE_HEC_PKG_V2.GET_AP_PERIOD_INFO(P_REQUEST_DATA => P_REQUEST_DATA);
END;
/

/*===============================================================
  2. GET_AP_PERIOD_INFO 返回结果报文 JSON 格式
===============================================================*/
/* 成功时 RETURN_DATA JSON 格式 */
/*
[
  {
    "companyCode": "100",
    "periodName": "2026-11",
    "periodStatus": "Y",
    "updatedBy": "AF_FA_ZENGZITONG",
    "lastUpdateDate": "2026-11-09 09:37:11"
  }
]
*/
