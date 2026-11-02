/*===============================================================
  View Name:   CUX_BAD_DEBT_REC_V
  Author    :   echizen_hua
  Created   :   2026-11-02
  Purpose   :   坏账计提生成收款单 - 处理结果对外视图（V2.0）
  Description :
                 V2.0 起收款状态写入独立控制表，不回写 CUX_HEC_GL_INTERFACE 任何字段。
                 本视图供 HEC 与财务查询：单据键、状态中文描述、客户、借贷合计、
                 收款单 ID 与消息、时间。依赖控制表与快照表，须在两者之后创建。

  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-11-02   echizen_hua       Creation
===============================================================*/

CREATE OR REPLACE VIEW CUX.CUX_BAD_DEBT_REC_V AS
SELECT C.OU_CODE,
       HOU.NAME                                                    AS OU_NAME,
       C.SOURCE_REFERENCE,
       C.SOURCE_CODE,
       C.PROCESS_STATUS,
       DECODE(C.PROCESS_STATUS,
              'N', '待处理',
              'S', '成功',
              'E', '失败/人工处理',
              C.PROCESS_STATUS)                                    AS STATUS_DESC,
       L.CUSTOMER_NUMBER,
       C.ORG_ID,
       C.CASH_RECEIPT_ID,
       C.RECEIPT_NUMBER,
       C.PROCESS_MESSAGE,
       C.REQUEST_ID,
       NVL(L.LINE_CNT, 0)                                          AS LINE_CNT,
       L.SUM_DR,
       L.SUM_CR,
       C.CREATION_DATE,
       C.LAST_UPDATE_DATE
  FROM CUX.CUX_BAD_DEBT_REC_CTRL C,
       HR_OPERATING_UNITS HOU,
       (SELECT OU_CODE,
               SOURCE_REFERENCE,
               MAX(TRIM(ATTRIBUTE2))          AS CUSTOMER_NUMBER,
               COUNT(*)                       AS LINE_CNT,
               SUM(NVL(ENTERED_DR, 0))        AS SUM_DR,
               SUM(NVL(ENTERED_CR, 0))        AS SUM_CR
          FROM CUX.CUX_BAD_DEBT_REC_LINE
         GROUP BY OU_CODE, SOURCE_REFERENCE) L
 WHERE HOU.SHORT_CODE(+) = TO_CHAR(C.OU_CODE)
   AND L.OU_CODE(+) = C.OU_CODE
   AND L.SOURCE_REFERENCE(+) = C.SOURCE_REFERENCE;
/

COMMENT ON TABLE CUX.CUX_BAD_DEBT_REC_V IS '坏账计提生成收款单-处理结果对外视图';

CREATE SYNONYM APPS.CUX_BAD_DEBT_REC_V FOR CUX.CUX_BAD_DEBT_REC_V;

GRANT SELECT ON CUX.CUX_BAD_DEBT_REC_V TO APPS;
