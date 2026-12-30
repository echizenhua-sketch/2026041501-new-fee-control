/*===============================================================
  Program Name:   drop_idx_cux_reimb_invoice_h_credit_rev_n3
  Author      :   liguanhua
  Created     :   2026-12-30
  Purpose     :   回滚删除 EMSTOERP.CUX_REIMB_INVOICE_H_N3 稀疏函数索引
  Parameters  :   无
  Return      :   无
  Description :   仅在需要回退反冲发票稀疏函数索引时人工确认后执行。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-12-30   liguanhua         Creation
===============================================================*/
DECLARE
  L_CNT NUMBER := 0;
BEGIN
  -- 1. 检查索引是否存在，避免回滚脚本重复执行报错
  SELECT COUNT(1)
    INTO L_CNT
    FROM ALL_INDEXES
   WHERE OWNER = 'EMSTOERP'
     AND TABLE_NAME = 'CUX_REIMB_INVOICE_H'
     AND INDEX_NAME = 'CUX_REIMB_INVOICE_H_N3';

  -- 2. 存在则删除索引
  IF L_CNT > 0 THEN
    EXECUTE IMMEDIATE 'DROP INDEX EMSTOERP.CUX_REIMB_INVOICE_H_N3';
    CUX_COMMON_UTL.LOG_MSG(P_MSG => '索引 EMSTOERP.CUX_REIMB_INVOICE_H_N3 已回滚删除');
  ELSE
    CUX_COMMON_UTL.LOG_MSG(P_MSG => '索引 EMSTOERP.CUX_REIMB_INVOICE_H_N3 不存在，无需删除');
  END IF;
END;
/
