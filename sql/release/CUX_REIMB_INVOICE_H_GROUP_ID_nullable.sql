/*
  Purpose : 允许 HEC 应付发票接收时 GROUP_ID 不传。
  Reason  : CUX_PROCESS_DOC_HEC_PCK 已调整为 P_GROUP_ID 为空时不按 H.GROUP_ID 过滤，
            接收中间表列约束需同步放开，否则 CUX_DOC_HEC_PCK 落表仍会失败。
  Date    : 2026-05-25
*/
ALTER TABLE EMSTOERP.CUX_REIMB_INVOICE_H MODIFY (GROUP_ID NULL);
