-- =============================================================================
-- Program Name : alter_cux_erp_prepay_bill_type_150_sqlplus.sql
-- Author       : echizen_hua
-- Date         : 2026-07-23
-- Description  : 扩宽核销/取消核销 BILL_TYPE 到 VARCHAR2(150)，
--                兼容 HEC 传入“对公支付单-流程名”长描述，避免 ORA-06502。
-- =============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET VERIFY OFF
SET FEEDBACK ON
SET DEFINE OFF
SET LINESIZE 200
SET PAGESIZE 1000

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT =============================================================================
PROMPT Step 1. EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.BILL_TYPE -> VARCHAR2(150)
PROMPT =============================================================================

DECLARE
   L_DATA_LENGTH NUMBER;
BEGIN
   SELECT DATA_LENGTH
     INTO L_DATA_LENGTH
     FROM ALL_TAB_COLUMNS
    WHERE OWNER = 'EMSTOERP'
      AND TABLE_NAME = 'CUX_ERP_PREPAY_NUM_APPLY'
      AND COLUMN_NAME = 'BILL_TYPE';

   IF L_DATA_LENGTH < 150 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY MODIFY (BILL_TYPE VARCHAR2(150))';
      DBMS_OUTPUT.PUT_LINE('已扩宽 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.BILL_TYPE 到 VARCHAR2(150)，原长度=' || L_DATA_LENGTH);
   ELSE
      DBMS_OUTPUT.PUT_LINE('EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.BILL_TYPE 已满足长度=' || L_DATA_LENGTH || '，跳过');
   END IF;
EXCEPTION
   WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, '未找到 EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.BILL_TYPE');
END;
/

COMMENT ON COLUMN EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY.BILL_TYPE IS '单据类型/流程名，HEC可能传对公支付单-流程描述';

PROMPT =============================================================================
PROMPT Step 2. APPS.CUX_ERP_PREPAY_NUM_UPAPPLY.BILL_TYPE -> VARCHAR2(150)
PROMPT =============================================================================

DECLARE
   L_OWNER       VARCHAR2(30);
   L_DATA_LENGTH NUMBER;
BEGIN
   BEGIN
      SELECT OWNER, DATA_LENGTH
        INTO L_OWNER, L_DATA_LENGTH
        FROM ALL_TAB_COLUMNS
       WHERE OWNER = 'APPS'
         AND TABLE_NAME = 'CUX_ERP_PREPAY_NUM_UPAPPLY'
         AND COLUMN_NAME = 'BILL_TYPE';
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         BEGIN
            SELECT OWNER, DATA_LENGTH
              INTO L_OWNER, L_DATA_LENGTH
              FROM ALL_TAB_COLUMNS
             WHERE OWNER = 'EMSTOERP'
               AND TABLE_NAME = 'CUX_ERP_PREPAY_NUM_UPAPPLY'
               AND COLUMN_NAME = 'BILL_TYPE';
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               RAISE_APPLICATION_ERROR(-20002, '未找到 CUX_ERP_PREPAY_NUM_UPAPPLY.BILL_TYPE');
         END;
   END;

   IF L_DATA_LENGTH < 150 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE ' || L_OWNER || '.CUX_ERP_PREPAY_NUM_UPAPPLY MODIFY (BILL_TYPE VARCHAR2(150))';
      DBMS_OUTPUT.PUT_LINE('已扩宽 ' || L_OWNER || '.CUX_ERP_PREPAY_NUM_UPAPPLY.BILL_TYPE 到 VARCHAR2(150)，原长度=' || L_DATA_LENGTH);
   ELSE
      DBMS_OUTPUT.PUT_LINE(L_OWNER || '.CUX_ERP_PREPAY_NUM_UPAPPLY.BILL_TYPE 已满足长度=' || L_DATA_LENGTH || '，跳过');
   END IF;

   EXECUTE IMMEDIATE 'COMMENT ON COLUMN ' || L_OWNER ||
                     q'[.CUX_ERP_PREPAY_NUM_UPAPPLY.BILL_TYPE IS '取消核销单据类型/流程名，兼容HEC长描述']';
END;
/

PROMPT =============================================================================
PROMPT Step 3. 验证字段状态
PROMPT =============================================================================

COLUMN OWNER FORMAT A12
COLUMN TABLE_NAME FORMAT A32
COLUMN COLUMN_NAME FORMAT A20
COLUMN DATA_TYPE FORMAT A12

SELECT OWNER,
       TABLE_NAME,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       CHAR_USED
  FROM ALL_TAB_COLUMNS
 WHERE TABLE_NAME IN ('CUX_ERP_PREPAY_NUM_APPLY', 'CUX_ERP_PREPAY_NUM_UPAPPLY')
   AND COLUMN_NAME = 'BILL_TYPE'
 ORDER BY TABLE_NAME, OWNER;

EXIT;