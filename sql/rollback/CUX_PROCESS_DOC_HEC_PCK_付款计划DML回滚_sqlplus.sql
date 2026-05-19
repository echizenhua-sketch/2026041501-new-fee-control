SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 200;
SET PAGESIZE 1000;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT HEC 付款计划直接 DML 回滚辅助脚本
PROMPT 说明：本脚本默认只生成最近一次快照的人工回滚参考，不自动更新 AP 标准表。
PROMPT 参数：DEFINE P_INVOICE_ID=发票ID；DEFINE P_PAYMENT_NUM=付款计划号，可为空。
PROMPT 可选：DEFINE P_REQUEST_ID=请求ID；为空时按发票/付款计划过滤。
PROMPT 可选：DEFINE P_DAYS=查询最近天数，默认7；DEFINE P_MAX_ROWS=最多输出行数，默认50。
PROMPT ============================================================

DEFINE P_INVOICE_ID = ''
DEFINE P_PAYMENT_NUM = ''
DEFINE P_REQUEST_ID = ''
DEFINE P_DAYS = '7'
DEFINE P_MAX_ROWS = '50'

PROMPT ============================================================
PROMPT 1. 回滚候选快照
PROMPT ============================================================
SELECT *
  FROM (SELECT B.BACKUP_ID,
               B.BACKUP_DATE,
               B.REQUEST_ID,
               B.ACTION_CODE,
               B.CONTEXT_CODE,
               B.SNAPSHOT_STAGE,
               B.INVOICE_ID,
               B.PAYMENT_NUM,
               B.DUE_DATE,
               B.GROSS_AMOUNT,
               B.AMOUNT_REMAINING,
               B.INV_CURR_GROSS_AMOUNT,
               B.PAYMENT_STATUS_FLAG,
               B.HOLD_FLAG,
               B.CHANGE_AMOUNT,
               SUBSTR(B.SNAPSHOT_DATA, 1, 1000) SNAPSHOT_DATA
          FROM CUX_AP_PAY_SCHED_BAK B
         WHERE B.BACKUP_DATE >= SYSDATE - TO_NUMBER(NVL('&&P_DAYS', '7'))
           AND ('&&P_INVOICE_ID' IS NULL OR B.INVOICE_ID = TO_NUMBER('&&P_INVOICE_ID'))
           AND ('&&P_PAYMENT_NUM' IS NULL OR B.PAYMENT_NUM = TO_NUMBER('&&P_PAYMENT_NUM'))
           AND ('&&P_REQUEST_ID' IS NULL OR B.REQUEST_ID = TO_NUMBER('&&P_REQUEST_ID'))
         ORDER BY B.BACKUP_DATE DESC,
                  B.BACKUP_ID DESC)
 WHERE ROWNUM <= TO_NUMBER(NVL('&&P_MAX_ROWS', '50'));

PROMPT ============================================================
PROMPT 2. 当前 AP 付款计划现状
PROMPT ============================================================
SELECT APS.INVOICE_ID,
       APS.PAYMENT_NUM,
       APS.DUE_DATE,
       APS.GROSS_AMOUNT,
       APS.AMOUNT_REMAINING,
       APS.INV_CURR_GROSS_AMOUNT,
       APS.PAYMENT_STATUS_FLAG,
       APS.ATTRIBUTE1,
       APS.ATTRIBUTE2,
       APS.ATTRIBUTE3,
       APS.ATTRIBUTE4,
       APS.LAST_UPDATE_DATE
  FROM AP_PAYMENT_SCHEDULES_ALL APS
 WHERE '&&P_INVOICE_ID' IS NOT NULL
   AND ('&&P_INVOICE_ID' IS NULL OR APS.INVOICE_ID = TO_NUMBER('&&P_INVOICE_ID'))
   AND ('&&P_PAYMENT_NUM' IS NULL OR APS.PAYMENT_NUM = TO_NUMBER('&&P_PAYMENT_NUM'))
 ORDER BY APS.INVOICE_ID,
          APS.PAYMENT_NUM;

PROMPT ============================================================
PROMPT 3. 人工回滚原则
PROMPT ============================================================
PROMPT - 先确认 AP 发票未付款、未推资金、未被后续流程继续处理。
PROMPT - 对 UPDATE 场景，按 SNAPSHOT_DATA 中金额和状态字段人工恢复。
PROMPT - 对 DELETE 场景，需根据上线前备份或 AP 标准审计恢复完整行。
PROMPT - 对 INSERT 场景，确认新付款计划未被付款/资金使用后再删除。
PROMPT - 不建议在未经过 AP 业务确认时直接自动回滚标准表。

PROMPT ============================================================
PROMPT 4. 受控 UPDATE 回滚参考 SQL（仅输出，不自动执行）
PROMPT ============================================================
SELECT '/* BACKUP_ID=' || B.BACKUP_ID || ', ACTION=' || B.ACTION_CODE ||
       ', REQUEST_ID=' || B.REQUEST_ID || ' */' || CHR(10) ||
       'UPDATE AP_PAYMENT_SCHEDULES_ALL APS' || CHR(10) ||
       '   SET APS.DUE_DATE = ' ||
       CASE
          WHEN B.DUE_DATE IS NULL THEN
           'NULL'
          ELSE
           'TO_DATE(''' || TO_CHAR(B.DUE_DATE, 'YYYY-MM-DD') || ''', ''YYYY-MM-DD'')'
       END ||
       ',' || CHR(10) ||
       '       APS.GROSS_AMOUNT = ' ||
       NVL(TO_CHAR(B.GROSS_AMOUNT), 'NULL') ||
       ',' || CHR(10) ||
       '       APS.AMOUNT_REMAINING = ' ||
       NVL(TO_CHAR(B.AMOUNT_REMAINING), 'NULL') ||
       ',' || CHR(10) ||
       '       APS.INV_CURR_GROSS_AMOUNT = ' ||
       NVL(TO_CHAR(B.INV_CURR_GROSS_AMOUNT), 'NULL') ||
       ',' || CHR(10) ||
       '       APS.PAYMENT_STATUS_FLAG = ' ||
       CASE WHEN B.PAYMENT_STATUS_FLAG IS NULL THEN 'NULL' ELSE '''' || REPLACE(B.PAYMENT_STATUS_FLAG, '''', '''''') || '''' END ||
       ',' || CHR(10) ||
       '       APS.HOLD_FLAG = ' ||
       CASE WHEN B.HOLD_FLAG IS NULL THEN 'NULL' ELSE '''' || REPLACE(B.HOLD_FLAG, '''', '''''') || '''' END ||
       ',' || CHR(10) ||
       '       APS.ATTRIBUTE1 = ' ||
       CASE WHEN B.ATTRIBUTE1 IS NULL THEN 'NULL' ELSE '''' || REPLACE(B.ATTRIBUTE1, '''', '''''') || '''' END ||
       ',' || CHR(10) ||
       '       APS.ATTRIBUTE2 = ' ||
       CASE WHEN B.ATTRIBUTE2 IS NULL THEN 'NULL' ELSE '''' || REPLACE(B.ATTRIBUTE2, '''', '''''') || '''' END ||
       ',' || CHR(10) ||
       '       APS.ATTRIBUTE3 = ' ||
       CASE WHEN B.ATTRIBUTE3 IS NULL THEN 'NULL' ELSE '''' || REPLACE(B.ATTRIBUTE3, '''', '''''') || '''' END ||
       ',' || CHR(10) ||
       '       APS.ATTRIBUTE4 = ' ||
       CASE WHEN B.ATTRIBUTE4 IS NULL THEN 'NULL' ELSE '''' || REPLACE(B.ATTRIBUTE4, '''', '''''') || '''' END ||
       CHR(10) ||
       ' WHERE APS.INVOICE_ID = ' || B.INVOICE_ID || CHR(10) ||
       '   AND APS.PAYMENT_NUM = ' || B.PAYMENT_NUM || CHR(10) ||
       '   AND NVL(APS.PAYMENT_STATUS_FLAG, ''N'') <> ''Y''' || CHR(10) ||
       '   AND NVL(APS.ATTRIBUTE1, ''N'') = ''N'';' ROLLBACK_SQL
  FROM (SELECT *
          FROM CUX_AP_PAY_SCHED_BAK B
         WHERE B.BACKUP_DATE >= SYSDATE - TO_NUMBER(NVL('&&P_DAYS', '7'))
           AND ('&&P_INVOICE_ID' IS NULL OR B.INVOICE_ID = TO_NUMBER('&&P_INVOICE_ID'))
           AND ('&&P_PAYMENT_NUM' IS NULL OR B.PAYMENT_NUM = TO_NUMBER('&&P_PAYMENT_NUM'))
           AND ('&&P_REQUEST_ID' IS NULL OR B.REQUEST_ID = TO_NUMBER('&&P_REQUEST_ID'))
         ORDER BY B.BACKUP_DATE DESC,
                  B.BACKUP_ID DESC) B
 WHERE ROWNUM <= TO_NUMBER(NVL('&&P_MAX_ROWS', '50'))
   AND ('&&P_INVOICE_ID' IS NULL OR B.INVOICE_ID = TO_NUMBER('&&P_INVOICE_ID'))
   AND ('&&P_PAYMENT_NUM' IS NULL OR B.PAYMENT_NUM = TO_NUMBER('&&P_PAYMENT_NUM'))
   AND ('&&P_REQUEST_ID' IS NULL OR B.REQUEST_ID = TO_NUMBER('&&P_REQUEST_ID'))
   AND B.ACTION_CODE NOT LIKE 'INSERT%'
   AND NVL(B.SNAPSHOT_STAGE, 'BEFORE') = 'BEFORE'
 ORDER BY B.BACKUP_DATE DESC,
          B.BACKUP_ID DESC;

PROMPT ============================================================
PROMPT 5. INSERT 后置快照受控删除参考 SQL（仅输出，不自动执行）
PROMPT ============================================================
SELECT '/* BACKUP_ID=' || B.BACKUP_ID || ', ACTION=' || B.ACTION_CODE ||
       ', REQUEST_ID=' || B.REQUEST_ID || ', SNAPSHOT_STAGE=' || B.SNAPSHOT_STAGE ||
       ' */' || CHR(10) ||
       'DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS' || CHR(10) ||
       ' WHERE APS.INVOICE_ID = ' || B.INVOICE_ID || CHR(10) ||
       '   AND APS.PAYMENT_NUM = ' || B.PAYMENT_NUM || CHR(10) ||
       '   AND NVL(APS.PAYMENT_STATUS_FLAG, ''N'') <> ''Y''' || CHR(10) ||
       '   AND NVL(APS.ATTRIBUTE1, ''N'') = ''N''' || CHR(10) ||
       '   AND NVL(APS.GROSS_AMOUNT, -999999999) = ' ||
       NVL(TO_CHAR(B.GROSS_AMOUNT), '-999999999') || CHR(10) ||
       '   AND NVL(APS.AMOUNT_REMAINING, -999999999) = ' ||
       NVL(TO_CHAR(B.AMOUNT_REMAINING), '-999999999') || CHR(10) ||
       '   AND NVL(APS.ATTRIBUTE2, ''#NULL#'') = ' ||
       CASE WHEN B.ATTRIBUTE2 IS NULL THEN '''#NULL#''' ELSE '''' || REPLACE(B.ATTRIBUTE2, '''', '''''') || '''' END ||
       ';' DELETE_SQL
  FROM (SELECT *
          FROM CUX_AP_PAY_SCHED_BAK B
         WHERE B.BACKUP_DATE >= SYSDATE - TO_NUMBER(NVL('&&P_DAYS', '7'))
           AND ('&&P_INVOICE_ID' IS NULL OR B.INVOICE_ID = TO_NUMBER('&&P_INVOICE_ID'))
           AND ('&&P_PAYMENT_NUM' IS NULL OR B.PAYMENT_NUM = TO_NUMBER('&&P_PAYMENT_NUM'))
           AND ('&&P_REQUEST_ID' IS NULL OR B.REQUEST_ID = TO_NUMBER('&&P_REQUEST_ID'))
           AND B.ACTION_CODE LIKE 'INSERT%'
           AND B.SNAPSHOT_STAGE = 'AFTER_INSERT'
         ORDER BY B.BACKUP_DATE DESC,
                  B.BACKUP_ID DESC) B
 WHERE ROWNUM <= TO_NUMBER(NVL('&&P_MAX_ROWS', '50'))
 ORDER BY B.BACKUP_DATE DESC,
          B.BACKUP_ID DESC;

EXIT;
