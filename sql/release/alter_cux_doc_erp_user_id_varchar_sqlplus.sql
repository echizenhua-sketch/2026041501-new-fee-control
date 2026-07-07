-- =============================================================================
-- Program Name : alter_cux_doc_erp_user_id_varchar_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-07-07
-- Description  : 将 HEC 单据头表 ERP_USER_ID 从 NUMBER 调整为 VARCHAR2(150)，
--                支持 AF000855 等费控用户编码。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
   PROCEDURE MIGRATE_ERP_USER_ID(P_TABLE_NAME IN VARCHAR2) IS
      L_DATA_TYPE       ALL_TAB_COLUMNS.DATA_TYPE%TYPE;
      L_DATA_LENGTH     ALL_TAB_COLUMNS.DATA_LENGTH%TYPE;
      L_ERP_COL_COUNT   NUMBER;
      L_TMP_COL_COUNT   NUMBER;
      L_BAK_COL_COUNT   NUMBER;
      L_TABLE_NAME      VARCHAR2(30) := UPPER(P_TABLE_NAME);
   BEGIN
      SELECT COUNT(*)
        INTO L_ERP_COL_COUNT
        FROM ALL_TAB_COLUMNS
       WHERE OWNER = 'EMSTOERP'
         AND TABLE_NAME = L_TABLE_NAME
         AND COLUMN_NAME = 'ERP_USER_ID';

      SELECT COUNT(*)
        INTO L_TMP_COL_COUNT
        FROM ALL_TAB_COLUMNS
       WHERE OWNER = 'EMSTOERP'
         AND TABLE_NAME = L_TABLE_NAME
         AND COLUMN_NAME = 'ERP_USER_ID_STR_TMP';

      SELECT COUNT(*)
        INTO L_BAK_COL_COUNT
        FROM ALL_TAB_COLUMNS
       WHERE OWNER = 'EMSTOERP'
         AND TABLE_NAME = L_TABLE_NAME
         AND COLUMN_NAME = 'ERP_USER_ID_NUM_BAK';

      IF L_ERP_COL_COUNT = 0 THEN
         IF L_TMP_COL_COUNT > 0 THEN
            EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                              ' RENAME COLUMN ERP_USER_ID_STR_TMP TO ERP_USER_ID';
            DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID 已由临时列恢复');
         ELSIF L_BAK_COL_COUNT > 0 THEN
            EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                              ' ADD ERP_USER_ID VARCHAR2(150)';
            EXECUTE IMMEDIATE 'UPDATE EMSTOERP.' || L_TABLE_NAME ||
                              ' SET ERP_USER_ID = TO_CHAR(ERP_USER_ID_NUM_BAK)';
            DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID 已由备份列重建');
         ELSE
            RAISE_APPLICATION_ERROR(-20001,
                                    L_TABLE_NAME || '.ERP_USER_ID 不存在，且无临时/备份列可恢复');
         END IF;
      ELSE
         SELECT DATA_TYPE, DATA_LENGTH
           INTO L_DATA_TYPE, L_DATA_LENGTH
           FROM ALL_TAB_COLUMNS
          WHERE OWNER = 'EMSTOERP'
            AND TABLE_NAME = L_TABLE_NAME
            AND COLUMN_NAME = 'ERP_USER_ID';

         IF L_DATA_TYPE = 'VARCHAR2' THEN
            IF L_DATA_LENGTH < 150 THEN
               EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                                 ' MODIFY ERP_USER_ID VARCHAR2(150)';
               DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID 已扩展到 VARCHAR2(150)');
            ELSE
               DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID 已是 VARCHAR2(' ||
                                    L_DATA_LENGTH || ')，跳过');
            END IF;
         ELSIF L_DATA_TYPE = 'NUMBER' THEN
            IF L_BAK_COL_COUNT > 0 THEN
               RAISE_APPLICATION_ERROR(-20002,
                                       L_TABLE_NAME ||
                                       '.ERP_USER_ID_NUM_BAK 已存在，停止以避免覆盖备份列');
            END IF;

            IF L_TMP_COL_COUNT = 0 THEN
               EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                                 ' ADD ERP_USER_ID_STR_TMP VARCHAR2(150)';
            END IF;

            EXECUTE IMMEDIATE 'UPDATE EMSTOERP.' || L_TABLE_NAME ||
                              ' SET ERP_USER_ID_STR_TMP = TO_CHAR(ERP_USER_ID)';
            EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                              ' RENAME COLUMN ERP_USER_ID TO ERP_USER_ID_NUM_BAK';
            EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.' || L_TABLE_NAME ||
                              ' RENAME COLUMN ERP_USER_ID_STR_TMP TO ERP_USER_ID';
            DBMS_OUTPUT.PUT_LINE(L_TABLE_NAME || '.ERP_USER_ID 已调整为 VARCHAR2(150)');
         ELSE
            RAISE_APPLICATION_ERROR(-20003,
                                    L_TABLE_NAME || '.ERP_USER_ID 当前类型=' ||
                                    L_DATA_TYPE || '，不支持自动调整');
         END IF;
      END IF;

      EXECUTE IMMEDIATE 'COMMENT ON COLUMN EMSTOERP.' || L_TABLE_NAME ||
                        '.ERP_USER_ID IS ''费控用户编码，支持数字编码和 AF000855 等字符串编码''';
   END;
BEGIN
   MIGRATE_ERP_USER_ID('CUX_CHECKS_REQUEST_H');
   MIGRATE_ERP_USER_ID('CUX_REIMB_INVOICE_H');
END;
/

ALTER VIEW APPS.CUX_HEC_DOC_PROCESS_MON_V COMPILE;
ALTER TRIGGER APPS.CUX_REIMB_INVOICE_H_TRG COMPILE;

SELECT OWNER, TABLE_NAME, COLUMN_NAME, DATA_TYPE, DATA_LENGTH, NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME IN ('CUX_CHECKS_REQUEST_H', 'CUX_REIMB_INVOICE_H')
   AND COLUMN_NAME IN ('ERP_USER_ID', 'ERP_USER_ID_NUM_BAK')
 ORDER BY TABLE_NAME, COLUMN_NAME;

EXIT;
