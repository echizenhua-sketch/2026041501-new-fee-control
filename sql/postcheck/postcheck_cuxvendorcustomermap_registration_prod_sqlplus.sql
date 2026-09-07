REM **************************************************************************
REM Program Name : postcheck_cuxvendorcustomermap_registration_prod_sqlplus.sql
REM Author       : echizen_hua
REM Created      : 2026-09-07
REM Purpose      : Postcheck verification of Form, Function, Menu entries and
REM                Responsibility access for CUXVENDORCUSTOMERMAP in EBS PROD.
REM Usage        : sqlplus apps/apps@<ENV> @postcheck_cuxvendorcustomermap_registration_prod_sqlplus.sql
REM **************************************************************************

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 200
SET PAGESIZE 100
SET FEEDBACK OFF
SET VERIFY OFF

PROMPT =========================================================================
PROMPT 1. Form Verification: CUXVENDORCUSTOMERMAP
PROMPT =========================================================================
SELECT f.form_id,
       f.form_name,
       a.application_short_name,
       ft.language,
       ft.user_form_name,
       ft.description
  FROM fnd_form f
  JOIN fnd_application a ON f.application_id = a.application_id
  JOIN fnd_form_tl ft ON f.form_id = ft.form_id
 WHERE f.form_name = 'CUXVENDORCUSTOMERMAP'
 ORDER BY ft.language;

PROMPT =========================================================================
PROMPT 2. Function Verification: CUXVENDORCUSTOMERMAP
PROMPT =========================================================================
SELECT fn.function_id,
       fn.function_name,
       fn.type,
       fnt.language,
       fnt.user_function_name,
       fnt.description
  FROM fnd_form_functions fn
  JOIN fnd_form_functions_tl fnt ON fn.function_id = fnt.function_id
 WHERE fn.function_name = 'CUXVENDORCUSTOMERMAP'
 ORDER BY fnt.language;

PROMPT =========================================================================
PROMPT 3. Menu Entries Verification:
PROMPT =========================================================================
SELECT m.menu_name,
       me.entry_sequence,
       met.language,
       met.prompt,
       fn.function_name,
       me.grant_flag
  FROM fnd_menu_entries me
  JOIN fnd_menus m ON me.menu_id = m.menu_id
  JOIN fnd_menu_entries_tl met ON me.menu_id = met.menu_id AND me.entry_sequence = met.entry_sequence
  JOIN fnd_form_functions fn ON me.function_id = fn.function_id
 WHERE fn.function_name = 'CUXVENDORCUSTOMERMAP'
 ORDER BY m.menu_name, met.language;

PROMPT =========================================================================
PROMPT 4. Responsibilities Accessible Verification:
PROMPT =========================================================================
SELECT m.menu_name,
       COUNT(DISTINCT r.responsibility_id) AS total_resps_count
  FROM fnd_responsibility r
  JOIN fnd_menus m ON r.menu_id = m.menu_id
 WHERE m.menu_id IN (
       SELECT me.menu_id
         FROM fnd_menu_entries me
         JOIN fnd_form_functions fn ON me.function_id = fn.function_id
        WHERE fn.function_name = 'CUXVENDORCUSTOMERMAP'
 )
 GROUP BY m.menu_name
 ORDER BY m.menu_name;

EXIT;
