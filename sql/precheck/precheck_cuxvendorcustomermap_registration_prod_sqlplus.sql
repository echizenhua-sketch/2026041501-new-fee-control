REM **************************************************************************
REM Program Name : precheck_cuxvendorcustomermap_registration_prod_sqlplus.sql
REM Author       : echizen_hua
REM Created      : 2026-09-07
REM Purpose      : Precheck existence of Form, Function, and Menu entries for
REM                CUXVENDORCUSTOMERMAP before registration in EBS PROD.
REM Usage        : sqlplus apps/apps@<ENV> @precheck_cuxvendorcustomermap_registration_prod_sqlplus.sql
REM **************************************************************************

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
SET VERIFY OFF

PROMPT =========================================================================
PROMPT 1. Check Form: CUXVENDORCUSTOMERMAP
PROMPT =========================================================================
SELECT f.form_id,
       f.form_name,
       a.application_short_name,
       ft.language,
       ft.user_form_name
  FROM fnd_form f
  JOIN fnd_application a ON f.application_id = a.application_id
  LEFT JOIN fnd_form_tl ft ON f.form_id = ft.form_id
 WHERE f.form_name = 'CUXVENDORCUSTOMERMAP';

PROMPT =========================================================================
PROMPT 2. Check Function: CUXVENDORCUSTOMERMAP
PROMPT =========================================================================
SELECT fn.function_id,
       fn.function_name,
       fn.type,
       fnt.language,
       fnt.user_function_name
  FROM fnd_form_functions fn
  LEFT JOIN fnd_form_functions_tl fnt ON fn.function_id = fnt.function_id
 WHERE fn.function_name = 'CUXVENDORCUSTOMERMAP';

PROMPT =========================================================================
PROMPT 3. Check Target Menus: AR_NAVIGATE_GUI, CUX_AD_AR_MANAGER, CUX_JW_AR_MANAGER
PROMPT =========================================================================
SELECT m.menu_id,
       m.menu_name,
       mt.user_menu_name,
       (SELECT COUNT(1) FROM fnd_menu_entries me WHERE me.menu_id = m.menu_id) AS total_entries,
       (SELECT COUNT(1) FROM fnd_menu_entries me WHERE me.menu_id = m.menu_id AND me.entry_sequence = 250) AS seq_250_used
  FROM fnd_menus m
  JOIN fnd_menus_tl mt ON m.menu_id = mt.menu_id AND mt.language = 'ZHS'
 WHERE m.menu_name IN ('AR_NAVIGATE_GUI', 'CUX_AD_AR_MANAGER', 'CUX_JW_AR_MANAGER')
 ORDER BY m.menu_name;

PROMPT =========================================================================
PROMPT 4. Check Responsibilities Count linked to Target Menus
PROMPT =========================================================================
SELECT m.menu_name,
       COUNT(DISTINCT r.responsibility_id) AS resp_count
  FROM fnd_responsibility r
  JOIN fnd_menus m ON r.menu_id = m.menu_id
 WHERE m.menu_name IN ('AR_NAVIGATE_GUI', 'CUX_AD_AR_MANAGER', 'CUX_JW_AR_MANAGER')
 GROUP BY m.menu_name
 ORDER BY m.menu_name;

EXIT;
