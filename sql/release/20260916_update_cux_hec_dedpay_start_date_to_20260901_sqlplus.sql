REM **************************************************************************
REM Program Name : 20260916_update_cux_hec_dedpay_start_date_to_20260901_sqlplus.sql
REM Author       : echizen_hua
REM Created      : 2026-09-16
REM Purpose      : Update global Profile option CUX_HEC_DEDPAY_START_DATE SITE-level
REM                value from 2026-06-01 to 2026-09-01 to prevent picking up
REM                historical invoices (e.g. B260601006) before go-live.
REM Usage        : sqlplus apps/apps@<ENV> @20260916_update_cux_hec_dedpay_start_date_to_20260901_sqlplus.sql
REM Rollback     : UPDATE FND_PROFILE_OPTION_VALUES SET PROFILE_OPTION_VALUE = '2026-06-01' WHERE ...
REM **************************************************************************

SET SERVEROUTPUT ON
SET VERIFY OFF
SET FEEDBACK ON

DECLARE
  L_PROFILE_OPTION_ID NUMBER;
  L_CNT               NUMBER;
  L_OLD_VALUE         VARCHAR2(240);
  L_NEW_VALUE         VARCHAR2(30) := '2026-09-01';
  L_USER_ID           NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
  L_LOGIN_ID          NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);

  PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' ' || P_MSG);
  END LOG_MSG;
BEGIN
  LOG_MSG('START: Updating CUX_HEC_DEDPAY_START_DATE to ' || L_NEW_VALUE);

  -- 1. Locate Profile Option ID
  BEGIN
    SELECT PROFILE_OPTION_ID
      INTO L_PROFILE_OPTION_ID
      FROM FND_PROFILE_OPTIONS
     WHERE PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20001, 'Profile option CUX_HEC_DEDPAY_START_DATE is not registered in FND_PROFILE_OPTIONS.');
  END;

  -- 2. Query old SITE-level value
  BEGIN
    SELECT PROFILE_OPTION_VALUE
      INTO L_OLD_VALUE
      FROM FND_PROFILE_OPTION_VALUES
     WHERE PROFILE_OPTION_ID = L_PROFILE_OPTION_ID
       AND LEVEL_ID = 10001
       AND LEVEL_VALUE = 0;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      L_OLD_VALUE := '(NULL/UNSET)';
  END;

  LOG_MSG('Current SITE-level value: ' || L_OLD_VALUE);

  -- 3. Upsert SITE-level value
  SELECT COUNT(1)
    INTO L_CNT
    FROM FND_PROFILE_OPTION_VALUES
   WHERE PROFILE_OPTION_ID = L_PROFILE_OPTION_ID
     AND LEVEL_ID = 10001
     AND LEVEL_VALUE = 0;

  IF L_CNT > 0 THEN
    UPDATE FND_PROFILE_OPTION_VALUES
       SET PROFILE_OPTION_VALUE = L_NEW_VALUE,
           LAST_UPDATE_DATE     = SYSDATE,
           LAST_UPDATED_BY      = L_USER_ID,
           LAST_UPDATE_LOGIN    = L_LOGIN_ID
     WHERE PROFILE_OPTION_ID = L_PROFILE_OPTION_ID
       AND LEVEL_ID = 10001
       AND LEVEL_VALUE = 0;
    LOG_MSG('Updated existing FND_PROFILE_OPTION_VALUES row to ' || L_NEW_VALUE);
  ELSE
    INSERT INTO FND_PROFILE_OPTION_VALUES
      (APPLICATION_ID,
       PROFILE_OPTION_ID,
       LEVEL_ID,
       LEVEL_VALUE,
       LAST_UPDATE_DATE,
       LAST_UPDATED_BY,
       CREATION_DATE,
       CREATED_BY,
       LAST_UPDATE_LOGIN,
       PROFILE_OPTION_VALUE,
       LEVEL_VALUE_APPLICATION_ID,
       LEVEL_VALUE2)
    VALUES
      (20003,
       L_PROFILE_OPTION_ID,
       10001,
       0,
       SYSDATE,
       L_USER_ID,
       SYSDATE,
       L_USER_ID,
       L_LOGIN_ID,
       L_NEW_VALUE,
       NULL,
       NULL);
    LOG_MSG('Inserted new FND_PROFILE_OPTION_VALUES row with ' || L_NEW_VALUE);
  END IF;

  COMMIT;
  LOG_MSG('SUCCESS: Profile CUX_HEC_DEDPAY_START_DATE SITE-level value is now ' || L_NEW_VALUE);
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    LOG_MSG('ERROR: ' || SQLERRM);
    RAISE;
END;
/

EXIT;
