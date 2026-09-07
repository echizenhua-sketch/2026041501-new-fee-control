REM **************************************************************************
REM Program Name : 20260907_register_cuxvendorcustomermap_form_function_menu_sqlplus.sql
REM Author       : echizen_hua
REM Created      : 2026-09-07
REM Purpose      : Register Form CUXVENDORCUSTOMERMAP, Function CUXVENDORCUSTOMERMAP,
REM                and mount menu entries to AR_NAVIGATE_GUI, CUX_AD_AR_MANAGER,
REM                and CUX_JW_AR_MANAGER for DEDPAY module.
REM Usage        : sqlplus apps/apps@<ENV> @20260907_register_cuxvendorcustomermap_form_function_menu_sqlplus.sql
REM Rollback     : see sql/rollback/rollback_cuxvendorcustomermap_registration_sqlplus.sql
REM **************************************************************************

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
SET VERIFY OFF

DECLARE
  L_APP_ID             NUMBER := 20003; -- CUX
  L_USER_ID            NUMBER := NVL(FND_GLOBAL.USER_ID, 1110);
  L_LOGIN_ID           NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);
  L_FORM_NAME          VARCHAR2(30) := 'CUXVENDORCUSTOMERMAP';
  L_FUNC_NAME          VARCHAR2(30) := 'CUXVENDORCUSTOMERMAP';
  L_PROMPT             VARCHAR2(100) := 'CUX_供应商名称映射客户信息';
  L_SEQ                NUMBER := 250;
  L_CNT                NUMBER;

  PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' [CUX] ' || P_MSG);
  END LOG_MSG;

BEGIN
  LOG_MSG('Starting CUXVENDORCUSTOMERMAP Form/Function/Menu registration...');

  -- =========================================================================
  -- 1. Register Form: CUXVENDORCUSTOMERMAP
  -- =========================================================================
  SELECT COUNT(1)
    INTO L_CNT
    FROM FND_FORM
   WHERE APPLICATION_ID = L_APP_ID
     AND FORM_NAME = L_FORM_NAME;

  IF L_CNT = 0 THEN
    LOG_MSG('Form ' || L_FORM_NAME || ' not found, calling FND_FORM_PKG.LOAD_ROW...');
    FND_FORM_PKG.LOAD_ROW(
      X_APPLICATION_SHORT_NAME => 'CUX',
      X_FORM_NAME              => L_FORM_NAME,
      X_AUDIT_ENABLED_FLAG     => 'N',
      X_USER_FORM_NAME         => L_FORM_NAME,
      X_DESCRIPTION            => '供应商名称映射客户信息',
      X_OWNER                  => 'ORACLE',
      X_CUSTOM_MODE            => 'FORCE',
      X_LAST_UPDATE_DATE       => TO_CHAR(SYSDATE, 'YYYY/MM/DD')
    );
    LOG_MSG('Form ' || L_FORM_NAME || ' registered successfully.');
  ELSE
    LOG_MSG('Form ' || L_FORM_NAME || ' already exists, skipping insert.');
  END IF;

  -- =========================================================================
  -- 2. Register Function: CUXVENDORCUSTOMERMAP
  -- =========================================================================
  SELECT COUNT(1)
    INTO L_CNT
    FROM FND_FORM_FUNCTIONS
   WHERE FUNCTION_NAME = L_FUNC_NAME;

  IF L_CNT = 0 THEN
    LOG_MSG('Function ' || L_FUNC_NAME || ' not found, calling FND_FORM_FUNCTIONS_PKG.LOAD_ROW...');
    FND_FORM_FUNCTIONS_PKG.LOAD_ROW(
      X_FUNCTION_NAME            => L_FUNC_NAME,
      X_APPLICATION_SHORT_NAME   => 'CUX',
      X_FORM_NAME                => L_FORM_NAME,
      X_PARAMETERS               => NULL,
      X_TYPE                     => 'FORM',
      X_WEB_HOST_NAME            => NULL,
      X_WEB_AGENT_NAME           => NULL,
      X_WEB_HTML_CALL            => NULL,
      X_WEB_ENCRYPT_PARAMETERS   => NULL,
      X_WEB_SECURED              => NULL,
      X_WEB_ICON                 => NULL,
      X_OBJECT_NAME              => NULL,
      X_REGION_APPLICATION_NAME  => NULL,
      X_REGION_CODE              => NULL,
      X_USER_FUNCTION_NAME       => L_FUNC_NAME,
      X_DESCRIPTION              => 'CUX_供应商名称映射客户信息',
      X_OWNER                    => 'ORACLE',
      X_CUSTOM_MODE              => 'FORCE',
      X_LAST_UPDATE_DATE         => TO_CHAR(SYSDATE, 'YYYY/MM/DD')
    );
    LOG_MSG('Function ' || L_FUNC_NAME || ' registered successfully.');
  ELSE
    LOG_MSG('Function ' || L_FUNC_NAME || ' already exists, skipping insert.');
  END IF;

  -- =========================================================================
  -- 3. Mount Function to Target Menus:
  --    - AR_NAVIGATE_GUI (xxx_AR应收超级用户)
  --    - CUX_AD_AR_MANAGER (xxx_AR应收发票收款管理)
  --    - CUX_JW_AR_MANAGER (146/150/151_AR应收发票收款管理)
  -- =========================================================================
  FOR REC_MENU IN (
    SELECT MENU_ID, MENU_NAME
      FROM FND_MENUS
     WHERE MENU_NAME IN ('AR_NAVIGATE_GUI', 'CUX_AD_AR_MANAGER', 'CUX_JW_AR_MANAGER')
     ORDER BY MENU_NAME
  ) LOOP
    SELECT COUNT(1)
      INTO L_CNT
      FROM FND_MENU_ENTRIES
     WHERE MENU_ID = REC_MENU.MENU_ID
       AND ENTRY_SEQUENCE = L_SEQ;

    IF L_CNT = 0 THEN
      LOG_MSG('Mounting function to menu ' || REC_MENU.MENU_NAME || ' at seq ' || L_SEQ || '...');
      FND_MENU_ENTRIES_PKG.LOAD_ROW(
        X_MODE             => 'MERGE',
        X_ENT_SEQUENCE     => TO_CHAR(L_SEQ),
        X_MENU_NAME        => REC_MENU.MENU_NAME,
        X_SUB_MENU_NAME    => NULL,
        X_FUNCTION_NAME    => L_FUNC_NAME,
        X_GRANT_FLAG       => 'Y',
        X_PROMPT           => L_PROMPT,
        X_DESCRIPTION      => NULL,
        X_OWNER            => 'ORACLE',
        X_CUSTOM_MODE      => 'FORCE',
        X_LAST_UPDATE_DATE => TO_CHAR(SYSDATE, 'YYYY/MM/DD')
      );
      LOG_MSG('Menu ' || REC_MENU.MENU_NAME || ' entry mounted successfully.');
    ELSE
      LOG_MSG('Menu ' || REC_MENU.MENU_NAME || ' at seq ' || L_SEQ || ' already exists, updating...');
      FND_MENU_ENTRIES_PKG.LOAD_ROW(
        X_MODE             => 'MERGE',
        X_ENT_SEQUENCE     => TO_CHAR(L_SEQ),
        X_MENU_NAME        => REC_MENU.MENU_NAME,
        X_SUB_MENU_NAME    => NULL,
        X_FUNCTION_NAME    => L_FUNC_NAME,
        X_GRANT_FLAG       => 'Y',
        X_PROMPT           => L_PROMPT,
        X_DESCRIPTION      => NULL,
        X_OWNER            => 'ORACLE',
        X_CUSTOM_MODE      => 'FORCE',
        X_LAST_UPDATE_DATE => TO_CHAR(SYSDATE, 'YYYY/MM/DD')
      );
    END IF;

    -- Ensure PROMPT is set in all languages (ZHS/US)
    UPDATE FND_MENU_ENTRIES_TL
       SET PROMPT = L_PROMPT,
           LAST_UPDATE_DATE = SYSDATE,
           LAST_UPDATED_BY = L_USER_ID
     WHERE MENU_ID = REC_MENU.MENU_ID
       AND ENTRY_SEQUENCE = L_SEQ;

  END LOOP;

  -- =========================================================================
  -- 4. Commit and Refresh Security Cache
  -- =========================================================================
  COMMIT;
  LOG_MSG('All changes committed.');

EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    LOG_MSG('Registration encountered error: ' || SQLERRM);
    RAISE;
END;
/

PROMPT =========================================================================
PROMPT Verification Output:
PROMPT =========================================================================
SELECT f.form_id, f.form_name, a.application_short_name, ft.language, ft.user_form_name
  FROM fnd_form f
  JOIN fnd_application a ON f.application_id = a.application_id
  JOIN fnd_form_tl ft ON f.form_id = ft.form_id
 WHERE f.form_name = 'CUXVENDORCUSTOMERMAP';

SELECT fn.function_id, fn.function_name, fn.type, fnt.language, fnt.user_function_name
  FROM fnd_form_functions fn
  JOIN fnd_form_functions_tl fnt ON fn.function_id = fnt.function_id
 WHERE fn.function_name = 'CUXVENDORCUSTOMERMAP';

SELECT m.menu_name, me.entry_sequence, met.language, met.prompt, fn.function_name
  FROM fnd_menu_entries me
  JOIN fnd_menus m ON me.menu_id = m.menu_id
  JOIN fnd_menu_entries_tl met ON me.menu_id = met.menu_id AND me.entry_sequence = met.entry_sequence
  JOIN fnd_form_functions fn ON me.function_id = fn.function_id
 WHERE fn.function_name = 'CUXVENDORCUSTOMERMAP'
 ORDER BY m.menu_name, met.language;

EXIT;
