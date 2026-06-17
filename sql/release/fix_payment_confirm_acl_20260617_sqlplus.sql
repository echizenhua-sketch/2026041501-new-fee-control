SET SERVEROUTPUT ON
SET FEEDBACK ON
SET VERIFY OFF
SET HEADING ON
SET PAGESIZE 100
SET LINESIZE 200
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

PROMPT === Required executor ===
PROMPT This script must be executed by SYS or DBA user.
PROMPT It grants APPS execute privilege on SYS.DBMS_NETWORK_ACL_ADMIN, then appends APPS network ACL.

PROMPT === Current User ===
SELECT USER AS CURRENT_USER FROM DUAL;

PROMPT === Before APPS package privilege ===
SELECT OWNER,
       TABLE_NAME,
       GRANTEE,
       PRIVILEGE,
       GRANTABLE
  FROM DBA_TAB_PRIVS
 WHERE OWNER = 'SYS'
   AND TABLE_NAME = 'DBMS_NETWORK_ACL_ADMIN'
   AND GRANTEE = 'APPS'
 ORDER BY OWNER, TABLE_NAME, GRANTEE, PRIVILEGE;

PROMPT === Grant APPS execute privilege on SYS.DBMS_NETWORK_ACL_ADMIN ===
GRANT EXECUTE ON SYS.DBMS_NETWORK_ACL_ADMIN TO APPS;

PROMPT === After APPS package privilege ===
SELECT OWNER,
       TABLE_NAME,
       GRANTEE,
       PRIVILEGE,
       GRANTABLE
  FROM DBA_TAB_PRIVS
 WHERE OWNER = 'SYS'
   AND TABLE_NAME = 'DBMS_NETWORK_ACL_ADMIN'
   AND GRANTEE = 'APPS'
 ORDER BY OWNER, TABLE_NAME, GRANTEE, PRIVILEGE;

PROMPT === Before ACL ===
SELECT HOST,
       LOWER_PORT,
       UPPER_PORT,
       ACE_ORDER,
       PRINCIPAL,
       PRIVILEGE,
       GRANT_TYPE
  FROM DBA_HOST_ACES
 WHERE HOST IN ('adp-api-qa.gdalpha.com', '*.gdalpha.com', '*')
    OR 'adp-api-qa.gdalpha.com' LIKE REPLACE(HOST, '*', '%')
 ORDER BY HOST, ACE_ORDER, PRINCIPAL, PRIVILEGE;

PROMPT === Append APPS CONNECT and RESOLVE ACL ===
DECLARE
   L_CONNECT_COUNT NUMBER := 0;
   L_RESOLVE_COUNT NUMBER := 0;
BEGIN
   -- 1. Check existing APPS host ACE first, so the release script can be safely re-run.
   SELECT COUNT(1)
     INTO L_CONNECT_COUNT
     FROM DBA_HOST_ACES
    WHERE HOST = 'adp-api-qa.gdalpha.com'
      AND PRINCIPAL = 'APPS'
      AND PRIVILEGE = 'connect';

   SELECT COUNT(1)
     INTO L_RESOLVE_COUNT
     FROM DBA_HOST_ACES
    WHERE HOST = 'adp-api-qa.gdalpha.com'
      AND PRINCIPAL = 'APPS'
      AND PRIVILEGE = 'resolve';

   -- 2. Grant APPS outbound HTTP/DNS privilege for payment confirmation host when missing.
   IF L_CONNECT_COUNT = 0 OR L_RESOLVE_COUNT = 0 THEN
      SYS.DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
         HOST => 'adp-api-qa.gdalpha.com',
         ACE  => XS$ACE_TYPE(
                    PRIVILEGE_LIST => XS$NAME_LIST('connect', 'resolve'),
                    PRINCIPAL_NAME => 'APPS',
                    PRINCIPAL_TYPE => XS_ACL.PTYPE_DB));
   ELSE
      DBMS_OUTPUT.PUT_LINE('APPS connect/resolve ACL already exists, skip append.');
   END IF;
END;
/

COMMIT;

PROMPT === After ACL ===
SELECT HOST,
       LOWER_PORT,
       UPPER_PORT,
       ACE_ORDER,
       PRINCIPAL,
       PRIVILEGE,
       GRANT_TYPE
  FROM DBA_HOST_ACES
 WHERE HOST IN ('adp-api-qa.gdalpha.com', '*.gdalpha.com', '*')
    OR 'adp-api-qa.gdalpha.com' LIKE REPLACE(HOST, '*', '%')
 ORDER BY HOST, ACE_ORDER, PRINCIPAL, PRIVILEGE;

PROMPT === Resolve Test ===
SELECT UTL_INADDR.GET_HOST_ADDRESS('adp-api-qa.gdalpha.com') AS HOST_ADDRESS
  FROM DUAL;

PROMPT === APPS ACL Function Access Test ===
DECLARE
   L_COUNT NUMBER;
BEGIN
   -- 2. Compile-time privilege smoke test: APPS must be able to reference the ACL package after grant.
   SELECT COUNT(1)
     INTO L_COUNT
     FROM DBA_TAB_PRIVS
    WHERE OWNER = 'SYS'
      AND TABLE_NAME = 'DBMS_NETWORK_ACL_ADMIN'
      AND GRANTEE = 'APPS'
      AND PRIVILEGE = 'EXECUTE';

   IF L_COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'APPS missing EXECUTE on SYS.DBMS_NETWORK_ACL_ADMIN');
   END IF;
END;
/

EXIT;
