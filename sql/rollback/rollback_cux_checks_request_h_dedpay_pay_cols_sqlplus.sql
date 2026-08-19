-- =============================================================================
-- Program Name : rollback_cux_checks_request_h_dedpay_pay_cols_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-08-18
-- Description  : 回退 CUX_CHECKS_REQUEST_H 的 DEDPAY_PAY_STATUS / DEDPAY_PAY_MSG 两列。
--                注意：DROP COLUMN 会丢弃已回写的预付抵充处理状态，仅在确认
--                预付 DEDPAY 功能整体下线时执行。幂等：列不存在则跳过。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT 回退 EMSTOERP.CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS / DEDPAY_PAY_MSG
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

   IF L_CNT > 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H DROP COLUMN DEDPAY_PAY_STATUS';
      DBMS_OUTPUT.PUT_LINE('Dropped CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS');
   ELSE
      DBMS_OUTPUT.PUT_LINE('CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS not found, skipped');
   END IF;

   SELECT COUNT(1)
     INTO L_CNT
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_CHECKS_REQUEST_H'
      AND COLUMN_NAME = 'DEDPAY_PAY_MSG';

   IF L_CNT > 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_CHECKS_REQUEST_H DROP COLUMN DEDPAY_PAY_MSG';
      DBMS_OUTPUT.PUT_LINE('Dropped CUX_CHECKS_REQUEST_H.DEDPAY_PAY_MSG');
   ELSE
      DBMS_OUTPUT.PUT_LINE('CUX_CHECKS_REQUEST_H.DEDPAY_PAY_MSG not found, skipped');
   END IF;
END;
/

EXIT;
