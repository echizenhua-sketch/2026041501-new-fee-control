SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 260;
SET PAGESIZE 1000;

PROMPT ============================================================
PROMPT Update supplier bank account by deterministic target mapping
PROMPT ============================================================

DECLARE
   L_TOTAL_ROWS    NUMBER;
   L_TARGET_ROWS   NUMBER;
   L_MISSING_ROWS  NUMBER;
   L_MULTI_ROWS    NUMBER;
   L_BACKUP_ID     NUMBER;
   L_BATCH_ID      NUMBER := TO_NUMBER(TO_CHAR(SYSDATE, 'YYYYMMDDHH24MISS'));
   L_UPDATED_ROWS  NUMBER := 0;
   L_USER_ID       NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
   L_LOGIN_ID      NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);

   CURSOR CUR_BANK IS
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
               IEBA.OBJECT_VERSION_NUMBER,
               IEBA.LAST_UPDATE_DATE,
               IEBA.LAST_UPDATED_BY,
               IEBA.LAST_UPDATE_LOGIN,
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
               B.VENDOR_ID,
               B.PARTY_ID,
               B.EXT_BANK_ACCOUNT_ID,
               B.BANK_ACCOUNT_NUM,
               B.BANK_ACCOUNT_NUM_ELECTRONIC,
               B.OBJECT_VERSION_NUMBER,
               B.LAST_UPDATE_DATE,
               B.LAST_UPDATED_BY,
               B.LAST_UPDATE_LOGIN,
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
      SELECT *
        FROM CANDIDATES
       WHERE RN = 1
       ORDER BY IMPORT_ID;
BEGIN
   -- 1.1 检查每条导入数据是否能定位到一个确定的原表银行账号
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
         OR B.VENDOR_BANK_CNT = 1),
   BEST_MATCH AS
    (SELECT *
       FROM CANDIDATES
      WHERE RN = 1)
   SELECT (SELECT COUNT(1) FROM STG),
          (SELECT COUNT(1) FROM BEST_MATCH),
          (SELECT COUNT(1)
             FROM STG S
            WHERE NOT EXISTS (SELECT 1
                     FROM BEST_MATCH BM
                    WHERE BM.IMPORT_ID = S.IMPORT_ID)),
          (SELECT COUNT(1)
             FROM BEST_MATCH
            WHERE CANDIDATE_CNT > 1)
     INTO L_TOTAL_ROWS,
          L_TARGET_ROWS,
          L_MISSING_ROWS,
          L_MULTI_ROWS
     FROM DUAL;

   DBMS_OUTPUT.PUT_LINE('STAGING_ROWS=' || L_TOTAL_ROWS);
   DBMS_OUTPUT.PUT_LINE('SELECTED_TARGET_ROWS=' || L_TARGET_ROWS);
   DBMS_OUTPUT.PUT_LINE('MISSING_TARGET_ROWS=' || L_MISSING_ROWS);
   DBMS_OUTPUT.PUT_LINE('MULTI_CANDIDATE_ROWS=' || L_MULTI_ROWS);

   IF L_TOTAL_ROWS = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, 'CUX_HEC_VENDOR_BANK_UPD_STG has no data.');
   END IF;

   IF NVL(L_MISSING_ROWS, 0) > 0 THEN
      RAISE_APPLICATION_ERROR(-20002,
                              'Vendor bank account update stopped. Please resolve missing target rows.');
   END IF;

   SELECT NVL(MAX(BACKUP_ID), 0)
     INTO L_BACKUP_ID
     FROM CUX.CUX_HEC_VENDOR_BANK_UPD_BAK;

   -- 1.2 按确定性目标逐行备份原值，再统一更新银行账号字段
   FOR REC IN CUR_BANK LOOP
      L_BACKUP_ID := L_BACKUP_ID + 1;

      INSERT INTO CUX.CUX_HEC_VENDOR_BANK_UPD_BAK
         (BACKUP_ID,
          BACKUP_BATCH_ID,
          BACKUP_DATE,
          IMPORT_ID,
          VENDOR_NUMBER,
          VENDOR_ID,
          PARTY_ID,
          EXT_BANK_ACCOUNT_ID,
          STG_BANK_ACCOUNT,
          STG_BANK_ACCOUNT_OLD,
          OLD_BANK_ACCOUNT_NUM,
          OLD_BANK_ACCOUNT_NUM_ELECTRONIC,
          OLD_OBJECT_VERSION_NUMBER,
          OLD_LAST_UPDATE_DATE,
          OLD_LAST_UPDATED_BY,
          OLD_LAST_UPDATE_LOGIN,
          RESTORE_FLAG,
          CREATION_DATE,
          CREATED_BY,
          LAST_UPDATE_DATE,
          LAST_UPDATED_BY)
      VALUES
         (L_BACKUP_ID,
          L_BATCH_ID,
          SYSDATE,
          REC.IMPORT_ID,
          REC.VENDOR_NUMBER,
          REC.VENDOR_ID,
          REC.PARTY_ID,
          REC.EXT_BANK_ACCOUNT_ID,
          REC.BANK_ACCOUNT,
          REC.BANK_ACCOUNT_OLD,
          REC.BANK_ACCOUNT_NUM,
          REC.BANK_ACCOUNT_NUM_ELECTRONIC,
          REC.OBJECT_VERSION_NUMBER,
          REC.LAST_UPDATE_DATE,
          REC.LAST_UPDATED_BY,
          REC.LAST_UPDATE_LOGIN,
          'N',
          SYSDATE,
          L_USER_ID,
          SYSDATE,
          L_USER_ID);

      UPDATE IBY_EXT_BANK_ACCOUNTS IEBA
         SET IEBA.BANK_ACCOUNT_NUM            = REC.BANK_ACCOUNT,
             IEBA.BANK_ACCOUNT_NUM_ELECTRONIC = REC.BANK_ACCOUNT,
             IEBA.OBJECT_VERSION_NUMBER       = NVL(IEBA.OBJECT_VERSION_NUMBER, 0) + 1,
             IEBA.LAST_UPDATE_DATE            = SYSDATE,
             IEBA.LAST_UPDATED_BY             = L_USER_ID,
             IEBA.LAST_UPDATE_LOGIN           = L_LOGIN_ID
       WHERE IEBA.EXT_BANK_ACCOUNT_ID = REC.EXT_BANK_ACCOUNT_ID;

      L_UPDATED_ROWS := L_UPDATED_ROWS + SQL%ROWCOUNT;
   END LOOP;

   COMMIT;

   DBMS_OUTPUT.PUT_LINE('BACKUP_BATCH_ID=' || L_BATCH_ID);
   DBMS_OUTPUT.PUT_LINE('UPDATED_ROWS=' || L_UPDATED_ROWS);
END;
/

PROMPT ============================================================
PROMPT Latest backup batch
PROMPT ============================================================

COLUMN BACKUP_BATCH_ID FORMAT 99999999999999;
COLUMN BACKUP_ROWS FORMAT 999999999;

SELECT BACKUP_BATCH_ID,
       COUNT(1) BACKUP_ROWS
  FROM CUX.CUX_HEC_VENDOR_BANK_UPD_BAK
 WHERE BACKUP_BATCH_ID = (SELECT MAX(BACKUP_BATCH_ID)
                            FROM CUX.CUX_HEC_VENDOR_BANK_UPD_BAK)
 GROUP BY BACKUP_BATCH_ID;

EXIT;
