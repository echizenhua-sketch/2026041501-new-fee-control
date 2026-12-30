/*===============================================================
  Program Name:   create_idx_cux_reimb_invoice_h_credit_rev_n3
  Author      :   liguanhua
  Created     :   2026-12-30
  Purpose     :   在 EMSTOERP.CUX_REIMB_INVOICE_H 上幂等创建反冲发票稀疏函数索引
  Parameters  :   无
  Return      :   无
  Description :   仅对 SOURCE='N_HEC' 且 INVOICE_TYPE_LOOKUP_CODE='CREDIT' 的反冲记录
                  索引 (ORG_ID, ATTRIBUTE3)，支撑资金推送前反冲发票门禁
                  CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_CREDIT_REVERSAL 的 O(1) 检索，
                  避免对 27 万行接口表产生全表扫描。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-12-30   liguanhua         Creation
===============================================================*/
DECLARE
  L_CNT NUMBER := 0;
BEGIN
  -- 1. 检查索引 EMSTOERP.CUX_REIMB_INVOICE_H_N3 是否已存在，实现幂等执行
  SELECT COUNT(1)
    INTO L_CNT
    FROM ALL_INDEXES
   WHERE OWNER = 'EMSTOERP'
     AND TABLE_NAME = 'CUX_REIMB_INVOICE_H'
     AND INDEX_NAME = 'CUX_REIMB_INVOICE_H_N3';

  -- 2. 不存在时创建稀疏函数索引，放在同表索引表空间 CUX_DATA
  IF L_CNT = 0 THEN
    EXECUTE IMMEDIATE 'CREATE INDEX EMSTOERP.CUX_REIMB_INVOICE_H_N3 ' ||
                      'ON EMSTOERP.CUX_REIMB_INVOICE_H (' ||
                      '  CASE WHEN SOURCE = ''N_HEC'' AND INVOICE_TYPE_LOOKUP_CODE = ''CREDIT'' THEN ORG_ID END, ' ||
                      '  CASE WHEN SOURCE = ''N_HEC'' AND INVOICE_TYPE_LOOKUP_CODE = ''CREDIT'' THEN ATTRIBUTE3 END' ||
                      ') TABLESPACE CUX_DATA';
    CUX_COMMON_UTL.LOG_MSG(P_MSG => '索引 EMSTOERP.CUX_REIMB_INVOICE_H_N3 创建成功');
  ELSE
    CUX_COMMON_UTL.LOG_MSG(P_MSG => '索引 EMSTOERP.CUX_REIMB_INVOICE_H_N3 已存在，跳过创建');
  END IF;
END;
/
