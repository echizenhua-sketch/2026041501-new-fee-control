-- =============================================================================
-- Program Name : rollback_cux_doc_erp_user_id_varchar_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-07-07
-- Description  : 回退 HEC 单据头表 ERP_USER_ID 到 NUMBER。
--                若已存在非数字用户编码则停止，避免数据丢失。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
   PROCEDURE ROLLBACK_ERP_USER_ID(P_TABLE_NAME IN VARCHAR2) IS
      L_BAD_COUNT NUMBER;
      L_COL_COUNT NUMBER;
      L_TABLE_NAME VARCHAR2(30) := UPPER(P_TABLE_NAME);
   BEGIN
      SELECT COUNT(*)
        INTO L_COL_COUNT
        FROM ALL_TAB_COLUMNS
       WHERE OWNER = 'EMSTOERP'
         AND TABLE_NAME = L_TABLE_NAME
         AND COLUMN_NAME = 'ERP_USER_ID_NUM_BAK';

      IF L_COL_COUNT = 0 THEN
         DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID_NUM_BAK 不存在，跳过');
         RETURN;
      END IF;

      EXECUTE IMMEDIATE
         'SELECT COUNT(*) FROM EMSTOERP.' || L_TABLE_NAME ||
         ' WHERE ERP_USER_ID IS NOT NULL AND NOT REGEXP_LIKE(ERP_USER_ID, ''^[+-]?[[:digit:]]+(\.[[:digit:]]+)?$'')'
         INTO L_BAD_COUNT;

      IF L_BAD_COUNT > 0 THEN
         RAISE_APPLICATION_ERROR(-20001,
                                 L_TABLE_NAME ||
                                 '.ERP_USER_ID 已存在非数字值，不能安全回退为 NUMBER，数量=' ||
                                 L_BAD_COUNT);
      END IF;

      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                        ' RENAME COLUMN ERP_USER_ID TO ERP_USER_ID_CHAR_BAK';
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                        ' RENAME COLUMN ERP_USER_ID_NUM_BAK TO ERP_USER_ID';
      DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID 已回退为原 NUMBER 列');
   END;
BEGIN
   ROLLBACK_ERP_USER_ID('CUX_CHECKS_REQUEST_H');
   ROLLBACK_ERP_USER_ID('CUX_REIMB_INVOICE_H');
END;
/

ALTER VIEW APPS.CUX_HEC_DOC_PROCESS_MON_V COMPILE;
ALTER TRIGGER APPS.CUX_REIMB_INVOICE_H_TRG COMPILE;

EXIT;
