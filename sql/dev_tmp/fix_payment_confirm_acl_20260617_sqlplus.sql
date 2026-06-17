SET SERVEROUTPUT ON
SET FEEDBACK ON
SET VERIFY OFF
SET HEADING ON
SET PAGESIZE 100
SET LINESIZE 200
WHENEVER SQLERROR EXIT FAILURE ROLLBACK

PROMPT === Required executor ===
PROMPT This script must be executed by SYS, DBA, or a user granted EXECUTE on SYS.DBMS_NETWORK_ACL_ADMIN.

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
BEGIN
   SYS.DBMS_NETWORK_ACL_ADMIN.APPEND_HOST_ACE(
      HOST => 'adp-api-qa.gdalpha.com',
      ACE  => XS$ACE_TYPE(
                 PRIVILEGE_LIST => XS$NAME_LIST('connect', 'resolve'),
                 PRINCIPAL_NAME => 'APPS',
                 PRINCIPAL_TYPE => XS_ACL.PTYPE_DB));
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

EXIT;
