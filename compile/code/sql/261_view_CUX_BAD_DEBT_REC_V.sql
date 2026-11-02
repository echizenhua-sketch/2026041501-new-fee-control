/*===============================================================
  View Name:   CUX_BAD_DEBT_REC_V
  Author    :   echizen_hua
  Created   :   2026-11-02
  Purpose   :   坏账计提生成收款单 - 处理结果对外视图（V1.3 设计契约）
  Description :
                 V1.2/V1.3 起收款状态写入独立控制表，不再回写 CUX_HEC_GL_INTERFACE 的
                 ATTRIBUTE3~8。为让 HEC 与财务能查询处理结果，提供本视图：
                 单据键、状态中文描述、等待原因、凭证与收款单关联、借贷合计。
                 依赖 CUX_BAD_DEBT_REC_CTRL / CUX_BAD_DEBT_REC_LINE，须在两者之后创建。

  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-11-02   echizen_hua       Creation
===============================================================*/

CREATE OR REPLACE VIEW CUX.CUX_BAD_DEBT_REC_V AS
SELECT C.OU_CODE,
       HOU.NAME                                                   AS OU_NAME,
       C.SOURCE_REFERENCE,
       C.SOURCE_CODE,
       C.PROCESS_STATUS,
       DECODE(C.PROCESS_STATUS,
              'N', '待处理',
              'W', '等待凭证',
              'S', '成功',
              'E', '失败/人工处理',
              C.PROCESS_STATUS)                                   AS STATUS_DESC,
       C.ORG_ID,
       C.SOURCE_GROUP_ID,
       C.JE_HEADER_ID,
       C.CASH_RECEIPT_ID,
       C.RECEIPT_NUMBER,
       C.PROCESS_MESSAGE,
       C.WAIT_REASON,
       C.WAIT_SINCE,
       C.REQUEST_ID,
       NVL(L.LINE_CNT, 0)                                         AS LINE_CNT,
       L.SUM_DR,
       L.SUM_CR,
       C.CREATION_DATE,
       C.LAST_UPDATE_DATE
  FROM CUX.CUX_BAD_DEBT_REC_CTRL C,
       HR_OPERATING_UNITS HOU,
       (SELECT OU_CODE,
               SOURCE_REFERENCE,
               COUNT(*)                   AS LINE_CNT,
               SUM(NVL(ENTERED_DR, 0))    AS SUM_DR,
               SUM(NVL(ENTERED_CR, 0))    AS SUM_CR
          FROM CUX.CUX_BAD_DEBT_REC_LINE
         GROUP BY OU_CODE, SOURCE_REFERENCE) L
 WHERE HOU.SHORT_CODE(+) = TO_CHAR(C.OU_CODE)
   AND L.OU_CODE(+) = C.OU_CODE
   AND L.SOURCE_REFERENCE(+) = C.SOURCE_REFERENCE;
/

COMMENT ON TABLE CUX.CUX_BAD_DEBT_REC_V IS '坏账计提生成收款单-处理结果对外视图';

CREATE SYNONYM APPS.CUX_BAD_DEBT_REC_V FOR CUX.CUX_BAD_DEBT_REC_V;
