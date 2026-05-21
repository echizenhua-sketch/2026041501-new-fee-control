SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 280;
SET PAGESIZE 1000;

PROMPT ============================================================
PROMPT Detail deterministic target mapping for supplier bank update
PROMPT ============================================================

COLUMN TARGET_STATUS FORMAT A16;
COLUMN IMPORT_ID FORMAT 999999;
COLUMN VENDOR_NUMBER FORMAT A20;
COLUMN BANK_ACCOUNT FORMAT A45;
COLUMN BANK_ACCOUNT_OLD FORMAT A45;
COLUMN EXT_BANK_ACCOUNT_ID FORMAT 999999999999;
COLUMN BANK_ACCOUNT_NUM FORMAT A45;
COLUMN BANK_ACCOUNT_NUM_ELECTRONIC FORMAT A45;
COLUMN ACTIVE_PAYMENT_FLAG FORMAT A8;
COLUMN MATCH_PRIORITY FORMAT 9999;
COLUMN RN FORMAT 9999;
COLUMN CANDIDATE_CNT FORMAT 9999;

WITH STG AS
 (SELECT S.IMPORT_ID,
         S.VENDOR_NUMBER,
         S.BANK_ACCOUNT,
         S.BANK_ACCOUNT_OLD,
         REGEXP_REPLACE(REPLACE(TRIM(NVL(S.BANK_ACCOUNT, '#')), CHR(160), ''),
                        '[[:space:]()（）\-－—–]',
                        '') BANK_ACCOUNT_NORM,
         REGEXP_REPLACE(REPLACE(TRIM(NVL(S.BANK_ACCOUNT_OLD, '#')), CHR(160), ''),
                        '[[:space:]()（）\-－—–]',
                        '') BANK_ACCOUNT_OLD_NORM
    FROM CUX.CUX_HEC_VENDOR_BANK_UPD_STG S),
BANK_BASE AS
 (SELECT PV.SEGMENT1 VENDOR_NUMBER,
         ASS.VENDOR_ID,
         ASS.PARTY_ID,
         IEBA.EXT_BANK_ACCOUNT_ID,
         IEBA.BANK_ACCOUNT_NUM,
         IEBA.BANK_ACCOUNT_NUM_ELECTRONIC,
         IEBA.BANK_ACCOUNT_NAME,
         IEBA.START_DATE,
         REGEXP_REPLACE(REPLACE(TRIM(NVL(IEBA.BANK_ACCOUNT_NUM, '#')), CHR(160), ''),
                        '[[:space:]()（）\-－—–]',
                        '') BANK_ACCOUNT_NUM_NORM,
         REGEXP_REPLACE(REPLACE(TRIM(NVL(IEBA.BANK_ACCOUNT_NUM_ELECTRONIC, '#')), CHR(160), ''),
                        '[[:space:]()（）\-－—–]',
                        '') BANK_ACCOUNT_ELEC_NORM,
         COUNT(1) OVER(PARTITION BY ASS.VENDOR_ID) VENDOR_BANK_CNT,
         CASE
            WHEN EXISTS
             (SELECT 1
                FROM IBY_PMT_INSTR_USES_ALL PIU
                JOIN IBY_EXTERNAL_PAYEES_ALL EPA
                  ON EPA.EXT_PAYEE_ID = PIU.EXT_PMT_PARTY_ID
               WHERE PIU.INSTRUMENT_ID = IEBA.EXT_BANK_ACCOUNT_ID
                 AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
                 AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS'
                 AND NVL(PIU.END_DATE, SYSDATE + 1) > SYSDATE
                 AND EPA.PAYEE_PARTY_ID = ASS.PARTY_ID
                 AND NVL(EPA.INACTIVE_DATE, SYSDATE + 1) > SYSDATE) THEN
             'Y'
            ELSE
             'N'
         END ACTIVE_PAYMENT_FLAG
    FROM PO_VENDORS PV
    JOIN AP_SUPPLIERS ASS
      ON ASS.VENDOR_ID = PV.VENDOR_ID
    JOIN IBY_ACCOUNT_OWNERS IAO
      ON IAO.ACCOUNT_OWNER_PARTY_ID = ASS.PARTY_ID
    JOIN IBY_EXT_BANK_ACCOUNTS IEBA
      ON IEBA.EXT_BANK_ACCOUNT_ID = IAO.EXT_BANK_ACCOUNT_ID
   WHERE NVL(IAO.END_DATE, SYSDATE + 1) > SYSDATE),
CANDIDATES AS
 (SELECT S.IMPORT_ID,
         S.VENDOR_NUMBER,
         S.BANK_ACCOUNT,
         S.BANK_ACCOUNT_OLD,
         B.EXT_BANK_ACCOUNT_ID,
         B.BANK_ACCOUNT_NUM,
         B.BANK_ACCOUNT_NUM_ELECTRONIC,
         B.BANK_ACCOUNT_NAME,
         B.ACTIVE_PAYMENT_FLAG,
         CASE
            WHEN B.BANK_ACCOUNT_NUM = S.BANK_ACCOUNT THEN
             1
            WHEN B.BANK_ACCOUNT_NUM_ELECTRONIC = S.BANK_ACCOUNT THEN
             2
            WHEN B.BANK_ACCOUNT_NUM_NORM = S.BANK_ACCOUNT_NORM THEN
             3
            WHEN B.BANK_ACCOUNT_ELEC_NORM = S.BANK_ACCOUNT_NORM THEN
             4
            WHEN B.BANK_ACCOUNT_NUM_NORM = S.BANK_ACCOUNT_OLD_NORM THEN
             5
            WHEN B.BANK_ACCOUNT_ELEC_NORM = S.BANK_ACCOUNT_OLD_NORM THEN
             6
            WHEN B.VENDOR_BANK_CNT = 1 THEN
             9
            ELSE
             99
         END MATCH_PRIORITY,
         ROW_NUMBER() OVER(PARTITION BY S.IMPORT_ID ORDER BY CASE
                              WHEN B.ACTIVE_PAYMENT_FLAG = 'Y' THEN
                               1
                              ELSE
                               2
                           END,
                           CASE
                              WHEN B.BANK_ACCOUNT_NUM = S.BANK_ACCOUNT THEN
                               1
                              WHEN B.BANK_ACCOUNT_NUM_ELECTRONIC = S.BANK_ACCOUNT THEN
                               2
                              WHEN B.BANK_ACCOUNT_NUM_NORM = S.BANK_ACCOUNT_NORM THEN
                               3
                              WHEN B.BANK_ACCOUNT_ELEC_NORM = S.BANK_ACCOUNT_NORM THEN
                               4
                              WHEN B.BANK_ACCOUNT_NUM_NORM = S.BANK_ACCOUNT_OLD_NORM THEN
                               5
                              WHEN B.BANK_ACCOUNT_ELEC_NORM = S.BANK_ACCOUNT_OLD_NORM THEN
                               6
                              WHEN B.VENDOR_BANK_CNT = 1 THEN
                               9
                              ELSE
                               99
                           END,
                           NVL(B.START_DATE, DATE '1900-01-01'),
                           B.EXT_BANK_ACCOUNT_ID) RN,
         COUNT(1) OVER(PARTITION BY S.IMPORT_ID) CANDIDATE_CNT
    FROM STG S
    JOIN BANK_BASE B
      ON B.VENDOR_NUMBER = S.VENDOR_NUMBER
   WHERE B.BANK_ACCOUNT_NUM_NORM IN (S.BANK_ACCOUNT_NORM, S.BANK_ACCOUNT_OLD_NORM)
      OR B.BANK_ACCOUNT_ELEC_NORM IN (S.BANK_ACCOUNT_NORM, S.BANK_ACCOUNT_OLD_NORM)
      OR B.VENDOR_BANK_CNT = 1)
SELECT CASE
          WHEN C.IMPORT_ID IS NULL THEN
           'MISSING'
          WHEN C.RN = 1 THEN
           'SELECTED'
          ELSE
           'CANDIDATE'
       END TARGET_STATUS,
       S.IMPORT_ID,
       S.VENDOR_NUMBER,
       S.BANK_ACCOUNT,
       S.BANK_ACCOUNT_OLD,
       C.EXT_BANK_ACCOUNT_ID,
       C.BANK_ACCOUNT_NUM,
       C.BANK_ACCOUNT_NUM_ELECTRONIC,
       C.ACTIVE_PAYMENT_FLAG,
       C.MATCH_PRIORITY,
       C.RN,
       C.CANDIDATE_CNT
  FROM STG S
  LEFT JOIN CANDIDATES C
    ON C.IMPORT_ID = S.IMPORT_ID
 ORDER BY CASE
             WHEN C.IMPORT_ID IS NULL THEN
              1
             WHEN C.RN = 1 AND C.CANDIDATE_CNT > 1 THEN
              2
             WHEN C.RN > 1 THEN
              3
             ELSE
              4
          END,
          S.IMPORT_ID,
          C.RN,
          C.EXT_BANK_ACCOUNT_ID;

EXIT;
