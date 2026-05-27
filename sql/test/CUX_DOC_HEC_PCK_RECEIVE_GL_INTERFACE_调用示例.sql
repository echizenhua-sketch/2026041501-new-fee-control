SET SERVEROUTPUT ON SIZE UNLIMITED;

/*===============================================================
  CUX_DOC_HEC_PCK.RECEIVE_GL_INTERFACE 总账日记账数组调用示例

  注意：
  1. 成功时会写入 CUX_HEC_GL_INTERFACE 中间表并 COMMIT。
  2. 请只在联调/测试环境执行；生产执行前必须替换示例业务字段。
  3. 示例字段按当前对外业务请求口径列出；系统内部主键和审计字段由程序自动生成，不作为请求参数。
===============================================================*/

/*===============================================================
  1. RECEIVE_GL_INTERFACE 总账日记账数组接收使用例子
===============================================================*/
DECLARE
   RESULT         CUX_REQUEST_RES_TBL;
   P_REQUEST_DATA CLOB;
BEGIN
   P_REQUEST_DATA := TO_CLOB(q'~
{
  "DATA": [
    {
      "OU_CODE": 81,                                     -- 核算公司，对应 HR_OPERATING_UNITS.SHORT_CODE（必填）
      "CURRENCY_CODE": "CNY",                            -- 币种代码，对应 FND_CURRENCIES.CURRENCY_CODE（必填）
      "USER_JE_CATEGORY_NAME": "HEC_GL",                 -- 日记账类别名称（必填）
      "USER_JE_SOURCE_NAME": "HEC",                      -- 日记账来源名称（必填）
      "ACCOUNTING_DATE": "2026-05-22",                   -- 会计结算日期，GL 期间必须已打开，格式 YYYY-MM-DD（必填）
      "PERIOD_NAME": "2026-05",                           -- 会计期间，格式 YYYY-MM（必填）
      "CONCATENATED_SEGMENTS": "100.0.660201.0.0.0.0",    -- 账户组合，格式 公司.部门.科目...（必填）
      "TRANSACTION_QUANTITY": null,                       -- 处理数量（可选）
      "ENTERED_DR": 100,                                  -- 借方金额，正数（与 ENTERED_CR 至少填一个）
      "ENTERED_CR": null,                                 -- 贷方金额，正数（与 ENTERED_DR 至少填一个）
      "REFERENCE1": "HEC-GL-BATCH-DEMO-001",              -- 批名（可选）
      "REFERENCE2": "HEC总账日记账批量示例",               -- 批说明（可选）
      "REFERENCE4": "HEC-GL-JE-DEMO-001",                 -- 日记账分录名（可选）
      "REFERENCE10": "总账日记账接收示例行1",              -- 日记账分录说明（可选）
      "USER_CURRENCY_CONVERSION": null,                   -- 汇率类型，如 User（可选）
      "CURRENCY_CONVERSION_RATE": null,                   -- 汇率（可选）
      "DESCRIPTION": "总账日记账接收示例-行1",             -- 行备注说明（可选）
      "SOURCE_CODE": "N_HEC",                             -- 源系统代码，默认 N_HEC（必填，可覆盖）
      "SOURCE_LINE_ID": 950000001,                        -- 源系统行ID，HEC 唯一标识（可选，用于幂等防重）
      "SOURCE_REFERENCE": "HEC-GL-REF-DEMO-001",          -- 源系统参考，HEC 单据号等（可选）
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
      "ATTRIBUTE15": null                                 -- 弹性域备用字段15（可选）
    },
    {
      "OU_CODE": 81,                                     -- 核算公司（必填）
      "CURRENCY_CODE": "CNY",                            -- 币种代码（必填）
      "USER_JE_CATEGORY_NAME": "HEC_GL",                 -- 日记账类别名称（必填）
      "USER_JE_SOURCE_NAME": "HEC",                      -- 日记账来源名称（必填）
      "ACCOUNTING_DATE": "2026-05-22",                   -- 会计结算日期（必填）
      "PERIOD_NAME": "2026-05",                           -- 会计期间（必填）
      "CONCATENATED_SEGMENTS": "100.0.660201.0.0.0.0",    -- 账户组合（必填）
      "TRANSACTION_QUANTITY": null,                       -- 处理数量（可选）
      "ENTERED_DR": null,                                 -- 借方金额，正数
      "ENTERED_CR": 100,                                  -- 贷方金额，正数（与 ENTERED_DR 至少填一个）
      "REFERENCE1": "HEC-GL-BATCH-DEMO-001",              -- 批名，与第一条同批（可选）
      "REFERENCE2": "HEC总账日记账批量示例",               -- 批说明（可选）
      "REFERENCE4": "HEC-GL-JE-DEMO-001",                 -- 日记账分录名（可选）
      "REFERENCE10": "总账日记账接收示例行2",              -- 日记账分录说明（可选）
      "USER_CURRENCY_CONVERSION": null,                   -- 汇率类型（可选）
      "CURRENCY_CONVERSION_RATE": null,                   -- 汇率（可选）
      "DESCRIPTION": "总账日记账接收示例-行2",             -- 行备注说明（可选）
      "SOURCE_CODE": "N_HEC",                             -- 源系统代码（必填，可覆盖）
      "SOURCE_LINE_ID": 950000002,                        -- 源系统行ID（可选，用于幂等防重）
      "SOURCE_REFERENCE": "HEC-GL-REF-DEMO-002",          -- 源系统参考（可选）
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
      "ATTRIBUTE15": null                                 -- 弹性域备用字段15（可选）
    }
  ]
}
~');

   RESULT := CUX_DOC_HEC_PCK.RECEIVE_GL_INTERFACE(P_REQUEST_DATA => P_REQUEST_DATA);

   IF RESULT IS NOT NULL AND RESULT.COUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('RECEIVE_GL_INTERFACE.RETURN_STATUS=' || RESULT(1).RETURN_STATUS);
      DBMS_OUTPUT.PUT_LINE('RECEIVE_GL_INTERFACE.RETURN_DATA=' || RESULT(1).RETURN_DATA);
   ELSE
      DBMS_OUTPUT.PUT_LINE('RECEIVE_GL_INTERFACE 无返回结果');
   END IF;
END;
/

/*===============================================================
  2. RECEIVE_GL_INTERFACE 返回结果说明
===============================================================*/
/*
成功时：
RETURN_STATUS = S
RETURN_DATA   接收成功，日记账记录数=2，首条INTERFACE_ID=...

失败时：
RETURN_STATUS = E
RETURN_DATA   返回字段缺失、日期格式错误、SOURCE_CODE+SOURCE_LINE_ID 重复等错误说明

说明：
1. 推荐使用 DATA 数组一次传多条日记账记录；旧的单对象报文仍兼容。
2. 系统内部主键 INTERFACE_ID 使用 CUX.CUX_HEC_GL_INTERFACE_S.NEXTVAL 自动生成，不需要外部传入。
3. SOURCE_CODE + SOURCE_LINE_ID 组合必须全局唯一，重复传入会返回错误。
4. CREATED_BY、CREATION_DATE、LAST_UPDATED_BY、LAST_UPDATE_DATE、LAST_UPDATE_LOGIN
   由程序自动写入，不作为请求参数。
5. PROCESS_STATUS 默认 NEW，由后续处理链路更新。
6. vinsion@2026-05-27 AMOUNT 拆为 ENTERED_DR（借方金额）和 ENTERED_CR（贷方金额），二者至少填一个。
*/
