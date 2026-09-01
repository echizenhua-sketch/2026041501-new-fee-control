SET SERVEROUTPUT ON SIZE UNLIMITED;

/*===============================================================
  CUX_DOC_HEC_PCK 调用示例

  注意：
  1. RECEIVE_REIMB_INVOICE、RECEIVE_PREPAY_INVOICE、RECEIVE_PREPAY_NUM_APPLY、
     RECEIVE_PAYMENT_SCHEDULES 成功时会写入中间表并 COMMIT。
  2. RECEIVE_CANCEL_INVOICE 接口实时调用 EBS 标准 AP_CANCEL_PKG 取消发票，
     并同步更新中间表状态为 CANCELLED。
  3. 请只在联调/测试环境执行；生产执行前必须替换示例单号、来源 ID、组织、供应商等业务字段。
  4. 示例字段按当前对外业务请求口径列出；系统内部主键和审计字段由程序自动生成，不作为请求参数。
===============================================================*/

/*===============================================================
  1. RECEIVE_REIMB_INVOICE 应付发票接收使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "INVOICE_NUM": "HEC-RINV-DEMO-202604300001",        -- 发票编号（必填）
  "INVOICE_TYPE_LOOKUP_CODE": "STANDARD",             -- 发票类型：STANDARD=标准发票（必填）
  "BATCH_NAME": "HEC_DEMO_BATCH",                     -- 批次名称（可选）
  "ORG_ID": 81,                                       -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
  "INVOICE_DATE": "2026-04-30",                       -- 发票日期，格式 YYYY-MM-DD（必填）
  "GL_DATE": "2026-04-30",                            -- 会计日期，格式 YYYY-MM-DD（必填）
  "RECEIVE_START_DATE": "2026-04-01",                 -- 接收起始日期，发票头接收期间起（可选）
  "RECEIVE_END_DATE": "2026-04-30",                   -- 接收截止日期，发票头接收期间止（可选）
  "VENDOR_ID": 1001,                                  -- 供应商 ID（可选）
  "VENDOR_NUM": "V0001",                              -- 供应商编号（可选）
  "VENDOR_NAME": "测试供应商",                         -- 供应商名称（可选）
  "VENDOR_SITE_ID": 10001,                            -- 供应商地点 ID（可选）
  "VENDOR_SITE_CODE": "DEFAULT",                      -- 供应商地点编码（可选）
  "ENTERED_AMOUNT": 100,                              -- 发票金额（必填）
  "ENTERED_CURRENCY_CODE": "CNY",                     -- 币种，如 CNY/USD（必填）
  "DESCRIPTION": "HEC应付发票接收示例",                -- 发票描述（必填）
  "EXCHANGE_RATE": null,                              -- 汇率，本币时传 null（可选）
  "EXCHANGE_RATE_TYPE": null,                         -- 汇率类型，如 Corporate（可选）
  "EXCHANGE_DATE": null,                              -- 汇率日期（可选）
  "TERMS_ID": null,                                   -- 付款条款 ID（可选）
  "PAYMENT_METHOD_CODE": "CHECK",                     -- 付款方式，如 CHECK/EFT（可选）
  "CHARGE_FLAG": null,                                -- 费用标志（可选）
  "LOAD_BATCH": null,                                 -- 导入批次（可选）
  "SOURCE_ID": "HEC-RINV-DEMO-202604300001",          -- 来源单号，幂等防重唯一键（必填）
  "PROXY_USER": "HEC_USER",                           -- 代办人，HEC 系统用户标识（必填）
  "GROUP_ID": "HEC-DEMO-GROUP-001",                   -- 分组 ID，用于批量关联（必填）
  "EMS_INVOICE_ID": 900000001,                        -- EMS 发票 ID（必填）
  "EMS_INVOICE_NUM": "EMS-RINV-DEMO-001",             -- EMS 发票编号（必填）
  "INT_STATUS": "NEW",                                -- 接口状态，默认 NEW（必填）
  "INT_MES": null,                                    -- 接口处理消息，初始传 null（可选）
  "INT_CODE": null,                                   -- 接口处理代码，初始传 null（可选）
  "SOURCE": "HEC",                                    -- 来源系统标识，默认 N_HEC（可选）
  "OPP_NAME": null,                                   -- 对方户名（可选）
  "OPP_ACCOUNT_CODE": null,                           -- 对方账号（可选）
  "ERP_BANK_PARTY_ID": null,                          -- ERP 银行 Party ID（可选）
  "ERP_BRANCH_PARTY_ID": null,                        -- ERP 支行 Party ID（可选）
  "ERP_USER_ID": null,                                -- ERP 用户 ID（可选）
  "OPP_ACCOUNT_NAME": null,                           -- 对方账户名称（可选）
  "OPP_ACCOUNT_BANK": null,                           -- 对方开户行（可选）
  "OPP_PROVINCE": null,                               -- 对方开户行省份（可选）
  "OPP_CITY": null,                                   -- 对方开户行城市（可选）
  "CAPITAL_MODEL": null,                              -- 资金模式（可选）
  "ATTRIBUTE_CATEGORY": null,                         -- 弹性域分类（可选）
  "ATTRIBUTE1": null,                                 -- 弹性域备用字段1（可选）
  "ATTRIBUTE2": null,                                 -- 弹性域备用字段2（可选）
  "ATTRIBUTE3": null,                                 -- 弹性域备用字段3（可选）
  "ATTRIBUTE4": null,                                 -- 弹性域备用字段4（可选）
  "ATTRIBUTE5": null,                                 -- 弹性域备用字段5（可选）
  "ATTRIBUTE6": null,                                 -- 弹性域备用字段6（可选）
  "ATTRIBUTE7": null,                                 -- 弹性域备用字段7（可选）
  "ATTRIBUTE8": null,                                 -- 弹性域备用字段8（可选）
  "ATTRIBUTE9": null,                                 -- 弹性域备用字段9（可选）
  "ATTRIBUTE10": null,                                -- 弹性域备用字段10（可选）
  "ATTRIBUTE11": null,                                -- 弹性域备用字段11（可选）
  "ATTRIBUTE12": null,                                -- 弹性域备用字段12（可选）
  "ATTRIBUTE13": null,                                -- 弹性域备用字段13（可选）
  "ATTRIBUTE14": null,                                -- 弹性域备用字段14（可选）
  "ATTRIBUTE15": null,                                -- 弹性域备用字段15（可选）
  "ATTRIBUTE16": null,                                -- 弹性域备用字段16（可选）
  "ATTRIBUTE17": null,                                -- 弹性域备用字段17（可选）
  "ATTRIBUTE18": null,                                -- 弹性域备用字段18（可选）
  "ATTRIBUTE19": null,                                -- 弹性域备用字段19（可选）
  "LINE": [
    {
      "SOURCE_LINE_ID": "HEC-RINV-DEMO-202604300001-1", -- 来源行 ID，行级幂等防重唯一键（必填）
      "LINE_NUMBER": 1,                               -- 行号，不传时按行序自动生成（可选）
      "DESCRIPTION": "费用行1",                       -- 行描述（可选）
      "ENTERED_AMOUNT": 100,                          -- 行金额（必填）
      "PO_NUMBER": "PO-DEMO-202604300001",            -- 采购订单号（可选）
      "ITEM_CODE": "ITEM-DEMO-001",                   -- 物料编码（可选）
      "MATCH_QUANTITY": 1,                             -- PO匹配数量（可选）
      "ATTRIBUTE1": null,                             -- 行弹性域备用字段1（可选）
      "ATTRIBUTE2": null,                             -- 行弹性域备用字段2（可选）
      "ATTRIBUTE3": null,                             -- 行弹性域备用字段3（可选）
      "ATTRIBUTE4": null,                             -- 行弹性域备用字段4（可选）
      "ATTRIBUTE5": null,                             -- 行弹性域备用字段5（可选）
      "ATTRIBUTE6": null,                             -- 行弹性域备用字段6（可选）
      "ATTRIBUTE7": null,                             -- 行弹性域备用字段7（可选）
      "ATTRIBUTE8": null,                             -- 行弹性域备用字段8（可选）
      "ATTRIBUTE9": null,                             -- 行弹性域备用字段9（可选）
      "ATTRIBUTE10": null,                            -- 行弹性域备用字段10（可选）
      "ATTRIBUTE11": null,                            -- 行弹性域备用字段11（可选）
      "ATTRIBUTE12": null,                            -- 行弹性域备用字段12（可选）
      "ATTRIBUTE13": null,                            -- 行弹性域备用字段13（可选）
      "ATTRIBUTE14": null,                            -- 行弹性域备用字段14（可选）
      "ATTRIBUTE15": null,                            -- 行弹性域备用字段15（可选）
      "CODE_COMBINATION_ID": null,                    -- 科目组合 ID，与 SEGMENT 二选一（可选）
      "SEGMENT1": "100",                              -- 科目段1：公司段（必填）
      "SEGMENT2": "0",                                -- 科目段2（必填）
      "SEGMENT3": "660201",                           -- 科目段3：自然科目（必填）
      "SEGMENT4": "0",                                -- 科目段4（必填）
      "SEGMENT5": "0",                                -- 科目段5（必填）
      "SEGMENT6": "0",                                -- 科目段6（必填）
      "SEGMENT7": "0",                                -- 科目段7（必填）
      "SEGMENT8": null,                               -- 科目段8（可选）
      "SEGMENT9": null,                               -- 科目段9（可选）
      "SEGMENT10": null,                              -- 科目段10（可选）
      "SEGMENT11": null,                              -- 科目段11（可选）
      "SEGMENT12": null,                              -- 科目段12（可选）
      "SEGMENT13": null,                              -- 科目段13（可选）
      "SEGMENT14": null,                              -- 科目段14（可选）
      "SEGMENT15": null                               -- 科目段15（可选）
    }
  ]
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_REIMB_INVOICE(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('RECEIVE_REIMB_INVOICE.RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
      DBMS_OUTPUT.PUT_LINE('RECEIVE_REIMB_INVOICE.RETURN_DATA=' || RESULT(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_REIMB_INVOICE 无返回结果');
   END IF;
END;
/

/*===============================================================
  2. RECEIVE_REIMB_INVOICE 返回结果说明
===============================================================*/
/*
成功时：
RETURN_STATUS = S
RETURN_DATA   为空或成功说明

失败时：
RETURN_STATUS = E
RETURN_DATA   返回字段缺失、LINE 为空、头行金额不一致、SOURCE + SOURCE_ID 重复等错误说明
*/

/*===============================================================
  3. RECEIVE_PREPAY_INVOICE 预付款发票接收使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "CHECK_REQUEST_NUMBER": "HEC-PREPAY-DEMO-202604300001", -- 付款申请单号，幂等防重唯一键（必填）
  "PAYMENT_TYPE": "PREPAY",                           -- 付款类型，如 PREPAY=预付款（可选）
  "PAYMENT_TYPE_DESC": "预付款",                      -- 付款类型描述（可选）
  "CHECK_ID": null,                                   -- ERP 支票 ID（可选）
  "CHECK_NUMBER": null,                               -- ERP 支票号（可选）
  "EXPORT_FLAG": null,                                -- 出口标志（可选）
  "MODULE_FLAG": null,                                -- 模块标志（可选）
  "VENDOR_ID": 1001,                                  -- 供应商 ID（可选）
  "VENDOR_CODE": "V0001",                             -- 供应商编号（可选）
  "VENDOR_NAME": "测试供应商",                         -- 供应商名称（可选）
  "VENDOR_SITE_ID": 10001,                            -- 供应商地点 ID（可选）
  "VENDOR_ADDRESS": "测试地址",                        -- 供应商地址（可选）
  "AMOUNT": 100,                                      -- 付款金额（必填）
  "CURRENCY_CODE": "CNY",                             -- 币种，如 CNY/USD（必填）
  "CHECK_DATE": "2026-04-30",                         -- 付款日期，格式 YYYY-MM-DD（必填）
  "GL_DATE": "2026-04-30",                            -- 会计日期，格式 YYYY-MM-DD（可选）
  "INVOICE_NUM": "HEC-PREPAY-INV-DEMO-001",           -- 关联发票号（可选）
  "DEBIT_ASSET_CODE_ID": null,                        -- 借方资产科目 ID（可选）
  "DEBIT_ASSET_CODE_CONC": null,                      -- 借方资产科目拼接值（可选）
  "DEBIT_ASSET_CODE_DESC": null,                      -- 借方资产科目描述（可选）
  "STATUS": null,                                     -- 状态，不传时默认 NEW（可选）
  "REMARK": "HEC预付款发票接收示例",                   -- 备注（可选）
  "ORG_ID": 81,                                       -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
  "ATTRIBUTE_CATEGORY": null,                         -- 弹性域分类（可选）
  "ATTRIBUTE1": null,                                 -- 弹性域备用字段1（可选）
  "ATTRIBUTE2": null,                                 -- 弹性域备用字段2（可选）
  "ATTRIBUTE3": null,                                 -- 弹性域备用字段3（可选）
  "ATTRIBUTE4": null,                                 -- 弹性域备用字段4（可选）
  "ATTRIBUTE5": null,                                 -- 弹性域备用字段5（可选）
  "ATTRIBUTE6": null,                                 -- 弹性域备用字段6（可选）
  "ATTRIBUTE7": null,                                 -- 弹性域备用字段7（可选）
  "ATTRIBUTE8": null,                                 -- 弹性域备用字段8（可选）
  "ATTRIBUTE9": null,                                 -- 弹性域备用字段9（可选）
  "ATTRIBUTE10": null,                                -- 弹性域备用字段10（可选）
  "ATTRIBUTE11": null,                                -- 弹性域备用字段11（可选）
  "ATTRIBUTE12": null,                                -- 弹性域备用字段12（可选）
  "ATTRIBUTE13": null,                                -- 弹性域备用字段13（可选）
  "ATTRIBUTE14": null,                                -- 弹性域备用字段14（可选）
  "ATTRIBUTE15": null,                                -- 弹性域备用字段15（可选）
  "ATTRIBUTE16": null,                                -- 弹性域备用字段16（可选）
  "ATTRIBUTE17": null,                                -- 弹性域备用字段17（可选）
  "ATTRIBUTE18": null,                                -- 弹性域备用字段18（可选）
  "OPP_NAME": null,                                   -- 对方户名（可选）
  "OPP_ACCOUNT_CODE": null,                           -- 对方账号（可选）
  "ERP_BANK_PARTY_ID": null,                          -- ERP 银行 Party ID（可选）
  "ERP_BRANCH_PARTY_ID": null,                        -- ERP 支行 Party ID（可选）
  "ERP_USER_ID": null,                                -- ERP 用户 ID（可选）
  "OPP_ACCOUNT_NAME": null,                           -- 对方账户名称（可选）
  "OPP_ACCOUNT_BANK": null,                           -- 对方开户行（可选）
  "OPP_PROVINCE": null,                               -- 对方开户行省份（可选）
  "OPP_CITY": null,                                   -- 对方开户行城市（可选）
  "ACCOUNT_FLAG": null,                               -- 账户标志（可选）
  "SOURCE_ID": "HEC-PREPAY-DEMO-202604300001",        -- 来源单号，幂等防重唯一键（可选）
  "SOURCE": "HEC",                                    -- 来源系统标识，默认 N_HEC（可选）
  "PROXY_USER": "HEC_USER",                           -- 代办人，HEC 系统用户标识（必填）
  "EMS_CHECK_ID": 910000001,                          -- EMS 付款申请 ID（必填）
  "EMS_CHECK_NUM": "EMS-PREPAY-DEMO-001",             -- EMS 付款申请编号（必填）
  "INT_STATUS": "NEW",                                -- 接口状态，默认 NEW（必填）
  "INT_MES": null,                                    -- 接口处理消息，初始传 null（可选）
  "INT_CODE": null,                                   -- 接口处理代码，初始传 null（可选）
  "LINE": [
    {
      "SOURCE_LINE_ID": "HEC-PREPAY-DEMO-202604300001-1", -- 来源行 ID，行级幂等防重唯一键（可选）
      "INVOICE_ID": 920000001,                        -- 关联发票 ID（可选）
      "INVOICE_NUM": "HEC-PREPAY-INV-DEMO-001",       -- 关联发票号（必填）
      "PAYMENT_NUM": 1,                               -- 付款次数（可选）
      "AMOUNT": 100,                                  -- 行金额（必填）
      "PAYMENT_AMOUNT": 100,                          -- 行付款金额（必填）
      "VENDOR_ID": 1001,                              -- 行供应商 ID（可选）
      "REMARK": "预付款行1",                           -- 行备注（可选）
      "ORG_ID": 81,                                   -- 行公司编码，须与头 ORG_ID 一致（必填）
      "ATTRIBUTE_CATEGORY": null,                     -- 行弹性域分类（可选）
      "ATTRIBUTE1": null,                             -- 行弹性域备用字段1（可选）
      "ATTRIBUTE2": null,                             -- 行弹性域备用字段2（可选）
      "ATTRIBUTE3": null,                             -- 行弹性域备用字段3（可选）
      "ATTRIBUTE4": null,                             -- 行弹性域备用字段4（可选）
      "ATTRIBUTE5": null,                             -- 行弹性域备用字段5（可选）
      "ATTRIBUTE6": null,                             -- 行弹性域备用字段6（可选）
      "ATTRIBUTE7": null,                             -- 行弹性域备用字段7（可选）
      "ATTRIBUTE8": null,                             -- 行弹性域备用字段8（可选）
      "ATTRIBUTE9": null,                             -- 行弹性域备用字段9（可选）
      "ATTRIBUTE10": null,                            -- 行弹性域备用字段10（可选）
      "ATTRIBUTE11": null,                            -- 行弹性域备用字段11（可选）
      "ATTRIBUTE12": null,                            -- 行弹性域备用字段12（可选）
      "ATTRIBUTE13": null,                            -- 行弹性域备用字段13（可选）
      "ATTRIBUTE14": null,                            -- 行弹性域备用字段14（可选）
      "ATTRIBUTE15": null,                            -- 行弹性域备用字段15（可选）
      "VENDOR_SITE_ID": 10001,                        -- 行供应商地点 ID（可选）
      "ERP_BATCH_NAME": null,                         -- ERP 批次名称（可选）
      "DETAIL_BUDGET_ITEM": null,                     -- 明细预算科目（可选）
      "PROCESS_STATUS": null                          -- 行处理状态，不传时默认 NEW（可选）
    }
  ]
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_PREPAY_INVOICE(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PREPAY_INVOICE.RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PREPAY_INVOICE.RETURN_DATA=' || RESULT(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PREPAY_INVOICE 无返回结果');
   END IF;
END;
/

/*===============================================================
  4. RECEIVE_PREPAY_INVOICE 返回结果说明
===============================================================*/
/*
成功时：
RETURN_STATUS = S
RETURN_DATA   为空或成功说明

失败时：
RETURN_STATUS = E
RETURN_DATA   返回字段缺失、LINE 为空、头行付款金额不一致、头行 ORG_ID 不一致、
                SOURCE + SOURCE_ID 重复、SOURCE_LINE_ID 重复等错误说明
*/

/*===============================================================
  5. RECEIVE_PREPAY_NUM_APPLY 发票核销信息批量接收使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "DATA": [
    {
      "SOURCE_ID": "HEC-PREPAY-APPLY-DEMO-202605010001", -- 来源单号，幂等防重唯一键（必填）
      "PROXY_USER": "HEC_USER",                       -- 代办人，HEC 系统用户标识（必填）
      "ORG_ID": 81,                                   -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
      "APPLY_DATE": "2026-05-01",                     -- 核销日期，格式 YYYY-MM-DD（可选）
      "VENDOR_ID": 1001,                              -- 供应商 ID（可选）
      "PREPAY_NUM": "HEC-PREPAY-INV-DEMO-001",        -- 预付款发票号（可选）
      "AMOUNT": 100,                                  -- 核销金额（可选）
      "CURRENCY_CODE": "CNY",                         -- 币种，如 CNY/USD（可选）
      "APPLY_NUM": "HEC-APPLY-DEMO-202605010001",     -- 核销申请单号（可选）
      "INT_STATUS": "NEW",                            -- 接口状态，默认 NEW（必填）
      "INT_MES": null,                                -- 接口处理消息，初始传 null（可选）
      "INT_CODE": null,                               -- 接口处理代码，初始传 null（可选）
      "EMS_CHECK_ID": 910000001,                      -- EMS 付款申请 ID（可选）
      "EMS_CHECK_NUM": "EMS-PREPAY-DEMO-001",         -- EMS 付款申请编号（可选）
      "EMS_INVOICE_ID": 920000001,                    -- EMS 发票 ID（可选）
      "EMS_INVOICE_NUM": "EMS-RINV-DEMO-001",         -- EMS 发票编号（可选）
      "ATTRIBUTE1": null,                             -- 弹性域备用字段1（可选）
      "ATTRIBUTE2": null,                             -- 弹性域备用字段2（可选）
      "ATTRIBUTE3": null,                             -- 弹性域备用字段3（可选）
      "ATTRIBUTE4": null,                             -- 弹性域备用字段4（可选）
      "ATTRIBUTE5": null,                             -- 弹性域备用字段5（可选）
      "ATTRIBUTE6": null,                             -- 弹性域备用字段6（可选）
      "ATTRIBUTE7": null,                             -- 弹性域备用字段7（可选）
      "ATTRIBUTE8": null,                             -- 弹性域备用字段8（可选）
      "ATTRIBUTE9": null,                             -- 弹性域备用字段9（可选）
      "ATTRIBUTE10": null,                            -- 弹性域备用字段10（可选）
      "ATTRIBUTE11": null,                            -- 弹性域备用字段11（可选）
      "ATTRIBUTE12": null,                            -- 弹性域备用字段12（可选）
      "ATTRIBUTE13": null,                            -- 弹性域备用字段13（可选）
      "ATTRIBUTE14": null,                            -- 弹性域备用字段14（可选）
      "ATTRIBUTE15": null,                            -- 弹性域备用字段15（可选）
      "ATTRIBUTE_CATEGORY": null,                     -- 弹性域分类（可选）
      "VENDOR_SITE_ID": 10001,                        -- 供应商地点 ID（可选）
      "CHECK_REQUEST_NUMBER": "HEC-PREPAY-DEMO-202604300001", -- 关联付款申请单号（可选）
      "BILL_TYPE": "PREPAY_APPLY"                     -- 单据类型，如 PREPAY_APPLY=预付款核销（可选）
    },
    {
      "SOURCE_ID": "HEC-PREPAY-APPLY-DEMO-202605010002", -- 来源单号，幂等防重唯一键（必填）
      "PROXY_USER": "HEC_USER",                       -- 代办人，HEC 系统用户标识（必填）
      "ORG_ID": 81,                                   -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
      "APPLY_DATE": "2026-05-01",                     -- 核销日期，格式 YYYY-MM-DD（可选）
      "VENDOR_ID": 1001,                              -- 供应商 ID（可选）
      "PREPAY_NUM": "HEC-PREPAY-INV-DEMO-002",        -- 预付款发票号（可选）
      "AMOUNT": 100,                                  -- 核销金额（可选）
      "CURRENCY_CODE": "CNY",                         -- 币种，如 CNY/USD（可选）
      "APPLY_NUM": "HEC-APPLY-DEMO-202605010002",     -- 核销申请单号（可选）
      "INT_STATUS": "NEW",                            -- 接口状态，默认 NEW（必填）
      "INT_MES": null,                                -- 接口处理消息，初始传 null（可选）
      "INT_CODE": null,                               -- 接口处理代码，初始传 null（可选）
      "EMS_CHECK_ID": 910000002,                      -- EMS 付款申请 ID（可选）
      "EMS_CHECK_NUM": "EMS-PREPAY-DEMO-002",         -- EMS 付款申请编号（可选）
      "EMS_INVOICE_ID": 920000002,                    -- EMS 发票 ID（可选）
      "EMS_INVOICE_NUM": "EMS-RINV-DEMO-002",         -- EMS 发票编号（可选）
      "ATTRIBUTE1": null,                             -- 弹性域备用字段1（可选）
      "ATTRIBUTE2": null,                             -- 弹性域备用字段2（可选）
      "ATTRIBUTE3": null,                             -- 弹性域备用字段3（可选）
      "ATTRIBUTE4": null,                             -- 弹性域备用字段4（可选）
      "ATTRIBUTE5": null,                             -- 弹性域备用字段5（可选）
      "ATTRIBUTE6": null,                             -- 弹性域备用字段6（可选）
      "ATTRIBUTE7": null,                             -- 弹性域备用字段7（可选）
      "ATTRIBUTE8": null,                             -- 弹性域备用字段8（可选）
      "ATTRIBUTE9": null,                             -- 弹性域备用字段9（可选）
      "ATTRIBUTE10": null,                            -- 弹性域备用字段10（可选）
      "ATTRIBUTE11": null,                            -- 弹性域备用字段11（可选）
      "ATTRIBUTE12": null,                            -- 弹性域备用字段12（可选）
      "ATTRIBUTE13": null,                            -- 弹性域备用字段13（可选）
      "ATTRIBUTE14": null,                            -- 弹性域备用字段14（可选）
      "ATTRIBUTE15": null,                            -- 弹性域备用字段15（可选）
      "ATTRIBUTE_CATEGORY": null,                     -- 弹性域分类（可选）
      "VENDOR_SITE_ID": 10001,                        -- 供应商地点 ID（可选）
      "CHECK_REQUEST_NUMBER": "HEC-PREPAY-DEMO-202604300002", -- 关联付款申请单号（可选）
      "BILL_TYPE": "PREPAY_APPLY"                     -- 单据类型，如 PREPAY_APPLY=预付款核销（可选）
    }
  ]
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_PREPAY_NUM_APPLY(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PREPAY_NUM_APPLY.RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PREPAY_NUM_APPLY.RETURN_DATA=' || RESULT(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PREPAY_NUM_APPLY 无返回结果');
   END IF;
END;
/

/*===============================================================
  6. RECEIVE_PREPAY_NUM_APPLY 返回结果说明
===============================================================*/
/*
成功时：
RETURN_STATUS = S
RETURN_DATA   接收成功，发票核销记录数=2，首条来源ID=...

失败时：
RETURN_STATUS = E
RETURN_DATA   返回字段缺失、日期格式错误、SOURCE_ID 重复等错误说明

说明：
1. 推荐使用 DATA 数组一次传多条发票核销记录；旧的单对象报文仍兼容。
2. 系统内部主键 INTERFACE_ID 使用 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_S.NEXTVAL 自动生成，不需要外部传入。
3. 每条记录的 SOURCE_ID 必须全局唯一，重复传入会返回错误。
4. CREATED_BY、CREATION_DATE、LAST_UPDATED_BY、LAST_UPDATE_DATE、LAST_UPDATE_LOGIN
   由程序自动写入，不作为请求参数。
5. CHECK_REQUEST_ID、FEE_LOAN_ID、REPAY_INFO_L_ID、MES_INTERFACE_ID 为内部关联 ID，
   由后续处理链路自动填充，不接收外部传入。
*/

/*===============================================================
  7. RECEIVE_PAYMENT_SCHEDULES 付款计划信息批量接收使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "DATA": [
    {
      "SOURCE_ID": "HEC-PAY-SCH-DEMO-202605010001",   -- 来源单号，幂等防重唯一键（可选）
      "EXPENSE_DOC_NUM": "HEC-EXP-DEMO-202605010001", -- 费用单号（可选）
      "PLANNED_PAYMENT_ID": 930000001,                -- HEC 计划付款 ID（可选）
      "DESCRIPTION": "付款计划接收示例",               -- 付款计划描述（必填）
      "CURRENCY_CODE": "CNY",                         -- 币种，如 CNY/USD（必填）
      "DUE_DATE": "2026-05-31",                       -- 到期日，格式 YYYY-MM-DD（必填）
      "GROSS_AMOUNT": 100,                            -- 应付总金额（必填）
      "PAYMENT_AMOUNT": 100,                          -- 实际付款金额（必填）
      "FROZEN_FLAG": "N",                             -- 冻结标志：Y=冻结，N=未冻结（必填）
      "UPDATE_FLAG": "N",                             -- 更新标志：Y=更新，N=新增（必填）
      "INT_STATUS": "NEW",                            -- 接口状态，默认 NEW（必填）
      "PAYMENT_PRIORITY": null,                       -- 付款优先级（可选）
      "PAYMENT_METHOD": null,                         -- 付款方式（可选）
      "ATTRIBUTE1": null,                             -- 弹性域备用字段1（可选）
      "ATTRIBUTE2": null,                             -- 弹性域备用字段2（可选）
      "ATTRIBUTE3": null,                             -- 弹性域备用字段3（可选）
      "ATTRIBUTE4": null,                             -- 弹性域备用字段4（可选）
      "ATTRIBUTE5": null,                             -- 弹性域备用字段5（可选）
      "ATTRIBUTE6": null,                             -- 弹性域备用字段6（可选）
      "ATTRIBUTE7": null,                             -- 弹性域备用字段7（可选）
      "ATTRIBUTE8": null,                             -- 弹性域备用字段8（可选）
      "ATTRIBUTE9": null,                             -- 弹性域备用字段9（可选）
      "ATTRIBUTE10": null,                            -- 弹性域备用字段10（可选）
      "ATTRIBUTE11": null,                            -- 弹性域备用字段11（可选）
      "ATTRIBUTE12": null,                            -- 弹性域备用字段12（可选）
      "ATTRIBUTE13": null,                            -- 弹性域备用字段13（可选）
      "ATTRIBUTE14": null,                            -- 弹性域备用字段14（可选）
      "ATTRIBUTE15": null,                            -- 弹性域备用字段15（可选）
      "VENDOR_ID": 1001,                              -- 供应商 ID（可选）
      "ORG_ID": 81,                                   -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
      "INT_MES": null,                                -- 接口处理消息，初始传 null（可选）
      "VENDOR_SITE_ID": 10001                         -- 供应商地点 ID（可选）
    },
    {
      "SOURCE_ID": "HEC-PAY-SCH-DEMO-202605010002",   -- 来源单号，幂等防重唯一键（可选）
      "EXPENSE_DOC_NUM": "HEC-EXP-DEMO-202605010002", -- 费用单号（可选）
      "PLANNED_PAYMENT_ID": 930000002,                -- HEC 计划付款 ID（可选）
      "DESCRIPTION": "付款计划接收示例-2",             -- 付款计划描述（必填）
      "CURRENCY_CODE": "CNY",                         -- 币种，如 CNY/USD（必填）
      "DUE_DATE": "2026-06-30",                       -- 到期日，格式 YYYY-MM-DD（必填）
      "GROSS_AMOUNT": 200,                            -- 应付总金额（必填）
      "PAYMENT_AMOUNT": 200,                          -- 实际付款金额（必填）
      "FROZEN_FLAG": "N",                             -- 冻结标志：Y=冻结，N=未冻结（必填）
      "UPDATE_FLAG": "N",                             -- 更新标志：Y=更新，N=新增（必填）
      "INT_STATUS": "NEW",                            -- 接口状态，默认 NEW（必填）
      "PAYMENT_PRIORITY": null,                       -- 付款优先级（可选）
      "PAYMENT_METHOD": null,                         -- 付款方式（可选）
      "ATTRIBUTE1": null,                             -- 弹性域备用字段1（可选）
      "ATTRIBUTE2": null,                             -- 弹性域备用字段2（可选）
      "ATTRIBUTE3": null,                             -- 弹性域备用字段3（可选）
      "ATTRIBUTE4": null,                             -- 弹性域备用字段4（可选）
      "ATTRIBUTE5": null,                             -- 弹性域备用字段5（可选）
      "ATTRIBUTE6": null,                             -- 弹性域备用字段6（可选）
      "ATTRIBUTE7": null,                             -- 弹性域备用字段7（可选）
      "ATTRIBUTE8": null,                             -- 弹性域备用字段8（可选）
      "ATTRIBUTE9": null,                             -- 弹性域备用字段9（可选）
      "ATTRIBUTE10": null,                            -- 弹性域备用字段10（可选）
      "ATTRIBUTE11": null,                            -- 弹性域备用字段11（可选）
      "ATTRIBUTE12": null,                            -- 弹性域备用字段12（可选）
      "ATTRIBUTE13": null,                            -- 弹性域备用字段13（可选）
      "ATTRIBUTE14": null,                            -- 弹性域备用字段14（可选）
      "ATTRIBUTE15": null,                            -- 弹性域备用字段15（可选）
      "VENDOR_ID": 1001,                              -- 供应商 ID（可选）
      "ORG_ID": 81,                                   -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
      "INT_MES": null,                                -- 接口处理消息，初始传 null（可选）
      "VENDOR_SITE_ID": 10001                         -- 供应商地点 ID（可选）
    }
  ]
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_PAYMENT_SCHEDULES(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PAYMENT_SCHEDULES.RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PAYMENT_SCHEDULES.RETURN_DATA=' || RESULT(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_PAYMENT_SCHEDULES 无返回结果');
   END IF;
END;
/

/*===============================================================
  8. RECEIVE_PAYMENT_SCHEDULES 返回结果说明
===============================================================*/
/*
成功时：
RETURN_STATUS = S
RETURN_DATA   接收成功，付款计划记录数=2，首条来源ID=...

失败时：
RETURN_STATUS = E
RETURN_DATA   返回字段缺失、日期格式错误、SOURCE_ID 重复等错误说明

说明：
1. 推荐使用 DATA 数组一次传多条付款计划记录；旧的单对象报文仍兼容。
2. 系统内部主键 INTERFACE_ID 使用 EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL 自动生成，不需要外部传入。
3. 每条记录的 SOURCE_ID 必须全局唯一，重复传入会返回错误。
4. CREATION_DATE、LAST_UPDATE_DATE 由程序自动写入，不作为请求参数。
*/

/*===============================================================
  9. RECEIVE_CANCEL_INVOICE 发票取消接口使用例子
===============================================================*/
-- 示例 A：推荐使用 DATA 数组批量传递发票取消列表
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "DATA": [
    {
      "COMPANY_CODE": "100",                          -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
      "INVOICE_NUMBER": "HEC-RINV-DEMO-202604300001",  -- 发票编号（必填）
      "EMPLOYEE_NUMBER": "AF000855",                  -- 员工工号，用于匹配有效 EBS 用户作为取消人（必填，禁止默认用户兜底）
      "CANCEL_DATE": "2026-08-31"                     -- 取消日期/会计日期，格式 YYYY-MM-DD，所属期间必须在 AP 账套中处于 OPEN 状态（必填）
    },
    {
      "COMPANY_CODE": "100",
      "INVOICE_NUMBER": "HEC-RINV-DEMO-202604300002",
      "EMPLOYEE_NUMBER": "AF000855",
      "CANCEL_DATE": "2026-08-31"
    }
  ]
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      FOR I IN 1 .. RESULT.COUNT LOOP
         DBMS_OUTPUT.PUT_LINE('RECEIVE_CANCEL_INVOICE(' || I || ').RETURN_STATUS=' || RESULT(I).RETURN_STATUS);
         DBMS_OUTPUT.PUT_LINE('RECEIVE_CANCEL_INVOICE(' || I || ').RETURN_DATA=' || RESULT(I).RETURN_DATA);
      END LOOP;
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_CANCEL_INVOICE 无返回结果');
   END IF;
END;
/

-- 示例 B：单对象格式调用示例（兼容格式，工号兼容 emploee_number 拼写）
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "company_code": "100",                              -- 公司编码（必填，大小写不敏感）
  "invoice_number": "HEC-RINV-DEMO-202604300001",    -- 发票编号（必填，大小写不敏感）
  "emploee_number": "AF000855",                      -- 员工工号（必填，兼容 employee_number 与 emploee_number）
  "cancel_date": "2026-08-31"                         -- 取消日期（必填，格式 YYYY-MM-DD）
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('RECEIVE_CANCEL_INVOICE.RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
      DBMS_OUTPUT.PUT_LINE('RECEIVE_CANCEL_INVOICE.RETURN_DATA=' || RESULT(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_CANCEL_INVOICE 无返回结果');
   END IF;
END;
/

/*===============================================================
  10. RECEIVE_CANCEL_INVOICE 返回结果说明
===============================================================*/
/*
成功时：
RETURN_STATUS = S
RETURN_DATA   返回批量处理汇总消息，例如：
              接收完成，成功=2，失败=0；明细：第1行:发票【HEC-RINV-DEMO-202604300001】取消成功;第2行:发票【HEC-RINV-DEMO-202604300002】取消成功;

失败/部分失败时：
RETURN_STATUS = E
RETURN_DATA   返回详细错误明细，例如：
              - 缺失参数：第1行:公司编码【COMPANY_CODE】不能为空;
              - 组织失效：第1行:公司编码【999】不存在或已失效;
              - 工号无效：第1行:员工工号【AF999999】无法匹配当前有效 EBS 用户：费控用户编码未匹配当前有效人员;
              - 会计期间未开：第1行:取消日期【2026-09-01】所属会计期间在 AP 账套中未打开或已关闭，无法执行取消;
              - 发票已付款：第1行:发票【INV001】已付款，禁止直接取消，请先在系统作废付款;
              - 预付款核销未撤销：第1行:发票【INV001】存在预付款核销，请先在费控取消预付款核销;
              - 发票不存在：第1行:发票【INV001】在公司【100】下不存在;

业务逻辑与规则说明：
1. 事务控制：采用 PRAGMA AUTONOMOUS_TRANSACTION 自治事务，行级独立 SAVEPOINT，单张发票失败回滚单张，不影响其他正常发票。
2. 权限与职责：根据 COMPANY_CODE 自动映射 ORG_ID，并动态初始化 OU 对应的 AP 应付超级用户职责与多组织策略环境（MOAC）。
3. 严格审计与用户拦截：取消人严格按照传入的 EMPLOYEE_NUMBER 匹配有效 EBS 用户，若未匹配到有效人员禁止使用默认系统用户兜底，直接返回报错。
4. 幂等性：对于已处于取消状态（CANCELLED）的发票再次调用，将直接返回成功提示，避免重复调用报错。
5. 状态双向同步：调用 Oracle EBS 标准 API AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE 取消成功后，自动将中间表 CUX_REIMB_INVOICE_H / CUX_CHECKS_REQUEST_H 对应单据状态更新为 CANCELLED，生成发票的所有游标均已隔离该状态，杜绝重新生成发票。
*/
