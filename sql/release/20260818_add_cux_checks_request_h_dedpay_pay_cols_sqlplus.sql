-- =============================================================================
-- Program Name : 20260818_add_cux_checks_request_h_dedpay_pay_cols_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-08-18
-- Description  : 预付发票抵充货款(DEDPAY)扩展：CUX_CHECKS_REQUEST_H 增加
--                DEDPAY_PAY_STATUS / DEDPAY_PAY_MSG 两列，作为预付路径虚拟支付
--                状态载体。与应付侧 CUX_REIMB_INVOICE_H 同名列口径对称
--                （参照 20260812_add_cux_reimb_invoice_h_dedpay_pay_cols_sqlplus.sql）。
--                CRH.INT_STATUS 受 CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS
--                白名单硬校验（NEW/COMPLETE/ERROR/IMPORT_SUCCESS/VALIDATE_FAILED），
--                写入自定义状态会抛 ORA-20001，故必须新增独立列而非复用。
--                幂等：列已存在则跳过；不回填历史数据、不设 NOT NULL。
-- Rollback     : sql/rollback/rollback_cux_checks_request_h_dedpay_pay_cols_sqlplus.sql
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. 增加 EMSTOERP.CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS
PROMPT =============================================================================

DECLARE
   L_CNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_CNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
      AND COLUMN_NAME = 'DEDPAY_PAY_STATUS';

   IF L_CNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H ADD DEDPAY_PAY_STATUS VARCHAR2(30)';
      DBMS_OUTPUT.PUT_LINE('Added CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS');
   ELSE
      DBMS_OUTPUT.PUT_LINE('CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS already exists');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS IS '抵充货款虚拟支付处理状态(预付路径)';

PROMPT =============================================================================
PROMPT Step 2. 增加 EMSTOERP.CUX_CHECKS_REQUEST_H.DEDPAY_PAY_MSG
PROMPT =============================================================================

DECLARE
   L_CNT NUMBER;
BEGIN
   SELECT COUNT(1)
     INTO L_CNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
      AND COLUMN_NAME = 'DEDPAY_PAY_MSG';

   IF L_CNT = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H ADD DEDPAY_PAY_MSG VARCHAR2(1000)';
      DBMS_OUTPUT.PUT_LINE('Added CUX_CHECKS_REQUEST_H.DEDPAY_PAY_MSG');
   ELSE
      DBMS_OUTPUT.PUT_LINE('CUX_CHECKS_REQUEST_H.DEDPAY_PAY_MSG already exists');
   END IF;
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_CHECKS_REQUEST_H.DEDPAY_PAY_MSG IS '抵充货款虚拟支付处理信息(预付路径)';

PROMPT =============================================================================
PROMPT Step 3. 校验结果（应输出 2 行）
PROMPT =============================================================================

SELECT COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
   AND COLUMN_NAME IN ('DEDPAY_PAY_STATUS', 'DEDPAY_PAY_MSG')
 ORDER BY COLUMN_NAME;

EXIT;
