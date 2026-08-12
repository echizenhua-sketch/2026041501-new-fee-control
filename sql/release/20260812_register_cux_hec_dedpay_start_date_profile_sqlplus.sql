REM **************************************************************************
REM Program Name : 20260812_register_cux_hec_dedpay_start_date_profile_sqlplus.sql
REM Author       : echizen_hua
REM Created      : 2026-08-12
REM Purpose      : Register global Profile option CUX_HEC_DEDPAY_START_DATE
REM                (Dedpay processing start date gate, V1.2) and optionally
REM                set its SITE-level value.
REM Usage        : sqlplus apps/apps@<ENV> @<this script> <START_DATE|NONE>
REM                - START_DATE format YYYY-MM-DD, e.g. 2026-06-01
REM                - pass NONE to only register the option without a value
REM                (value can then be maintained via standard Profile form)
REM Rollback     : delete rows from FND_PROFILE_OPTION_VALUES /
REM                FND_PROFILE_OPTIONS_TL / FND_PROFILE_OPTIONS by name
REM                (see tail comments)
REM **************************************************************************

SET SERVEROUTPUT ON
SET VERIFY ON

ACCEPT P_START_DATE CHAR PROMPT 'Enter processing start date (YYYY-MM-DD) or NONE to skip value setup: '

DECLARE
  L_PROFILE_OPTION_ID NUMBER;
  L_CNT               NUMBER;
  L_INPUT             VARCHAR2(100) := TRIM('&&P_START_DATE');
  L_VALUE             VARCHAR2(30);
  L_DATE_CHECK        DATE;
  L_USER_ID           NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
  L_LOGIN_ID          NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);
  PROCEDURE LOG(P_MSG IN VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' ' || P_MSG);
  END LOG;
BEGIN
  -- 1. Input validation: NONE skips value setup; otherwise must be a valid YYYY-MM-DD date.
  IF UPPER(L_INPUT) = 'NONE' THEN
    L_VALUE := NULL;
    LOG('P_START_DATE=NONE, only registering the Profile option without setting a value');
  ELSE
    BEGIN
      L_DATE_CHECK := TO_DATE(L_INPUT, 'YYYY-MM-DD');
    EXCEPTION
      WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20001,
          'Invalid start date format (must be YYYY-MM-DD, e.g. 2026-06-01), input=' || L_INPUT);
    END;
    L_VALUE := TO_CHAR(L_DATE_CHECK, 'YYYY-MM-DD');
  END IF;

  -- 2. Register Profile option (idempotent, owner application CUX=20003).
  SELECT COUNT(1)
    INTO L_CNT
    FROM FND_PROFILE_OPTIONS FPO
   WHERE FPO.PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE';

  IF L_CNT = 0 THEN
    SELECT FND_PROFILE_OPTIONS_S.NEXTVAL INTO L_PROFILE_OPTION_ID FROM DUAL;

    INSERT INTO FND_PROFILE_OPTIONS
      (APPLICATION_ID,
       PROFILE_OPTION_ID,
       PROFILE_OPTION_NAME,
       LAST_UPDATE_DATE,
       LAST_UPDATED_BY,
       CREATION_DATE,
       CREATED_BY,
       LAST_UPDATE_LOGIN,
       WRITE_ALLOWED_FLAG,
       READ_ALLOWED_FLAG,
       USER_CHANGEABLE_FLAG,
       USER_VISIBLE_FLAG,
       SITE_ENABLED_FLAG,
       SITE_UPDATE_ALLOWED_FLAG,
       APP_ENABLED_FLAG,
       APP_UPDATE_ALLOWED_FLAG,
       RESP_ENABLED_FLAG,
       RESP_UPDATE_ALLOWED_FLAG,
       USER_ENABLED_FLAG,
       USER_UPDATE_ALLOWED_FLAG,
       START_DATE_ACTIVE,
       END_DATE_ACTIVE,
       HIERARCHY_TYPE,
       SERVER_ENABLED_FLAG,
       ORG_ENABLED_FLAG,
       SERVER_UPDATE_ALLOWED_FLAG,
       ORG_UPDATE_ALLOWED_FLAG,
       SERVERRESP_ENABLED_FLAG,
       SERVERRESP_UPDATE_ALLOWED_FLAG)
    VALUES
      (20003,
       L_PROFILE_OPTION_ID,
       'CUX_HEC_DEDPAY_START_DATE',
       SYSDATE,
       L_USER_ID,
       SYSDATE,
       L_USER_ID,
       L_LOGIN_ID,
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       'Y',
       SYSDATE,
       NULL,
       'SECURITY',
       'N',
       'N',
       'N',
       'N',
       'N',
       'N');
    LOG('FND_PROFILE_OPTIONS registered, PROFILE_OPTION_ID=' || L_PROFILE_OPTION_ID);
  ELSE
    SELECT FPO.PROFILE_OPTION_ID
      INTO L_PROFILE_OPTION_ID
      FROM FND_PROFILE_OPTIONS FPO
     WHERE FPO.PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE';
    LOG('FND_PROFILE_OPTIONS already exists, PROFILE_OPTION_ID=' || L_PROFILE_OPTION_ID);
  END IF;

  -- 3. Register translations (US/ZHS, idempotent).
  FOR REC_LANG IN (SELECT COLUMN_VALUE LANG
                     FROM TABLE(SYS.ODCIVARCHAR2LIST('US', 'ZHS'))) LOOP
    SELECT COUNT(1)
      INTO L_CNT
      FROM FND_PROFILE_OPTIONS_TL FPT
     WHERE FPT.PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE'
       AND FPT.LANGUAGE = REC_LANG.LANG;

    IF L_CNT = 0 THEN
      INSERT INTO FND_PROFILE_OPTIONS_TL
        (PROFILE_OPTION_NAME,
         LANGUAGE,
         USER_PROFILE_OPTION_NAME,
         CREATED_BY,
         CREATION_DATE,
         LAST_UPDATED_BY,
         LAST_UPDATE_DATE,
         LAST_UPDATE_LOGIN,
         DESCRIPTION,
         SOURCE_LANG)
      VALUES
        ('CUX_HEC_DEDPAY_START_DATE',
         REC_LANG.LANG,
         CASE WHEN REC_LANG.LANG = 'ZHS'
              THEN '抵充货款处理起始日期'
              ELSE 'CUX HEC Dedpay Start Date' END,
         L_USER_ID,
         SYSDATE,
         L_USER_ID,
         SYSDATE,
         L_LOGIN_ID,
         CASE WHEN REC_LANG.LANG = 'ZHS'
              THEN '抵充货款(DEDPAY)收款单/虚拟支付处理起始日期闸门（仅处理 GL_DATE >= 本日期数据），格式 YYYY-MM-DD，未设置或格式非法时请求 fail-closed 报错'
              ELSE 'Start date gate (GL_DATE >= value) for DEDPAY receipt/virtual payment processing, format YYYY-MM-DD, fail-closed when unset or invalid' END,
         'ZHS');
      LOG('FND_PROFILE_OPTIONS_TL inserted for language ' || REC_LANG.LANG);
    ELSE
      LOG('FND_PROFILE_OPTIONS_TL already exists for language ' || REC_LANG.LANG);
    END IF;
  END LOOP;

  -- 4. SITE-level value (LEVEL_ID=10001 SITE, LEVEL_VALUE=0), idempotent upsert.
  IF L_VALUE IS NOT NULL THEN
    SELECT COUNT(1)
      INTO L_CNT
      FROM FND_PROFILE_OPTION_VALUES FPV
     WHERE FPV.PROFILE_OPTION_ID = L_PROFILE_OPTION_ID
       AND FPV.LEVEL_ID = 10001;

    IF L_CNT = 0 THEN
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
         L_VALUE,
         NULL,
         NULL);
      LOG('SITE value inserted: ' || L_VALUE);
    ELSE
      UPDATE FND_PROFILE_OPTION_VALUES FPV
         SET FPV.PROFILE_OPTION_VALUE = L_VALUE,
             FPV.LAST_UPDATE_DATE     = SYSDATE,
             FPV.LAST_UPDATED_BY      = L_USER_ID,
             FPV.LAST_UPDATE_LOGIN    = L_LOGIN_ID
       WHERE FPV.PROFILE_OPTION_ID = L_PROFILE_OPTION_ID
         AND FPV.LEVEL_ID = 10001;
      LOG('SITE value updated: ' || L_VALUE || ', affected rows=' || SQL%ROWCOUNT);
    END IF;
  END IF;

  COMMIT;

  -- 5. Verification output (new value is read by FND_PROFILE.VALUE in a new session).
  FOR REC_CHK IN (SELECT (SELECT FPO.PROFILE_OPTION_NAME
                             FROM FND_PROFILE_OPTIONS FPO
                            WHERE FPO.PROFILE_OPTION_ID = FPV.PROFILE_OPTION_ID) NAME,
                         FPV.LEVEL_ID,
                         FPV.PROFILE_OPTION_VALUE
                    FROM FND_PROFILE_OPTION_VALUES FPV
                   WHERE FPV.PROFILE_OPTION_ID = L_PROFILE_OPTION_ID) LOOP
    LOG('Verify: ' || REC_CHK.NAME || ' LEVEL_ID=' || REC_CHK.LEVEL_ID ||
        ' VALUE=' || REC_CHK.PROFILE_OPTION_VALUE);
  END LOOP;
  LOG('Registration completed. Note: FND_PROFILE.VALUE takes effect in a new session/concurrent request.');
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    DBMS_OUTPUT.PUT_LINE('Registration failed, rolled back: ' || SQLERRM);
    DBMS_OUTPUT.PUT_LINE(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
    RAISE;
END;
/

REM ==========================================================================
REM Rollback reference (use with caution, removes the Profile option entirely):
REM DELETE FROM FND_PROFILE_OPTION_VALUES WHERE PROFILE_OPTION_ID =
REM        (SELECT PROFILE_OPTION_ID FROM FND_PROFILE_OPTIONS
REM          WHERE PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE');
REM DELETE FROM FND_PROFILE_OPTIONS_TL WHERE PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE';
REM DELETE FROM FND_PROFILE_OPTIONS WHERE PROFILE_OPTION_NAME = 'CUX_HEC_DEDPAY_START_DATE';
REM COMMIT;
REM ==========================================================================

EXIT;
