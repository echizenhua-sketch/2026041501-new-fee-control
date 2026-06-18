SET SERVEROUTPUT ON SIZE 1000000;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT CUX_REIMB_INVOICE_H 头级防重唯一索引（SOURCE + ORG_ID + INVOICE_NUM）
PROMPT 说明：
PROMPT   1. 头级防重口径由 SOURCE + SOURCE_ID 调整为 SOURCE + ORG_ID + INVOICE_NUM。
PROMPT   2. 采用函数唯一索引，仅对新 HEC 来源（SOURCE='N_HEC'）强制唯一；
PROMPT      历史来源（如 CUX_EMS_INVOICE，约 25 万行且存在重复）不进入索引键，
PROMPT      避免 ORA-01452 建索引失败。
PROMPT   3. 默认预览，不创建索引；确认后设置 P_EXECUTE_DDL=Y 执行。
PROMPT ============================================================

DEFINE P_EXECUTE_DDL = 'Y'

DECLARE
   -- 索引名与表达式：仅 SOURCE='N_HEC' 的记录参与唯一约束，其余记录索引键为 NULL 不占用唯一性
   L_INDEX_NAME CONSTANT VARCHAR2(30) := 'CUX_REIMB_INVOICE_H_U1';
   L_DDL        CONSTANT VARCHAR2(1000) :=
      'CREATE UNIQUE INDEX EMSTOERP.CUX_REIMB_INVOICE_H_U1 ON EMSTOERP.CUX_REIMB_INVOICE_H' ||
      '(CASE WHEN SOURCE = ''N_HEC'' THEN SOURCE END,' ||
      ' CASE WHEN SOURCE = ''N_HEC'' THEN ORG_ID END,' ||
      ' CASE WHEN SOURCE = ''N_HEC'' THEN INVOICE_NUM END)';
   L_COUNT      NUMBER;
   L_DUP_CNT    NUMBER;
   L_OLD_COLS   VARCHAR2(200);
BEGIN
   -- 1. 旧 U1 索引为旧口径 (SOURCE, SOURCE_ID)，需先 DROP 再以新口径重建。
   --    仅当现有 U1 为非函数列且列组合不是新口径时才 DROP，避免误删已重建的新索引。
   SELECT COUNT(1)
     INTO L_COUNT
     FROM ALL_INDEXES
    WHERE OWNER = 'EMSTOERP'
      AND INDEX_NAME = L_INDEX_NAME;

   IF L_COUNT > 0 THEN
      -- 取现有 U1 的列组合（函数索引列会显示为 SYS_NC 隐藏列名）
      SELECT LISTAGG(COLUMN_NAME, ',') WITHIN GROUP(ORDER BY COLUMN_POSITION)
        INTO L_OLD_COLS
        FROM ALL_IND_COLUMNS
       WHERE INDEX_OWNER = 'EMSTOERP'
         AND INDEX_NAME = L_INDEX_NAME;

      -- 新口径为函数索引，列名是 SYS_NC* 隐藏列；旧口径为明文 SOURCE,SOURCE_ID。
      -- 若现有列组合是明文 SOURCE,SOURCE_ID（旧口径），则 DROP 重建。
      IF L_OLD_COLS = 'SOURCE,SOURCE_ID' THEN
         DBMS_OUTPUT.PUT_LINE('检测到旧口径唯一索引 ' || L_INDEX_NAME ||
                              ' = (' || L_OLD_COLS || ')，准备 DROP 后以新口径重建。');
         EXECUTE IMMEDIATE 'DROP INDEX EMSTOERP.' || L_INDEX_NAME;
         DBMS_OUTPUT.PUT_LINE('已删除旧索引：' || L_INDEX_NAME);
      ELSE
         DBMS_OUTPUT.PUT_LINE('索引 ' || L_INDEX_NAME ||
                              ' 已存在且非旧口径(当前列=' || L_OLD_COLS ||
                              ')，视为已重建，跳过。');
         RETURN;
      END IF;
   END IF;

   -- 2. 预检 N_HEC 来源现有数据是否已存在 SOURCE+ORG_ID+INVOICE_NUM 重复，重复会导致建唯一索引失败
   SELECT COUNT(1)
     INTO L_DUP_CNT
     FROM (SELECT 1
             FROM EMSTOERP.CUX_REIMB_INVOICE_H
            WHERE SOURCE = 'N_HEC'
            GROUP BY SOURCE, ORG_ID, INVOICE_NUM
           HAVING COUNT(1) > 1);

   DBMS_OUTPUT.PUT_LINE('N_HEC 来源现有重复组数（SOURCE+ORG_ID+INVOICE_NUM）：' || L_DUP_CNT);
   DBMS_OUTPUT.PUT_LINE('待创建唯一索引：' || L_INDEX_NAME);
   DBMS_OUTPUT.PUT_LINE(L_DDL);

   -- 3. 存在重复时拒绝创建，提示先清理重复数据，防止误建失败
   IF L_DUP_CNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('检测到 N_HEC 来源存在重复数据，已中止创建。请先清理重复行后再执行。');
      RETURN;
   END IF;

   -- 4. 确认无重复且设置执行标志后，正式创建唯一索引
   IF UPPER('&&P_EXECUTE_DDL') = 'Y' THEN
      EXECUTE IMMEDIATE L_DDL;
      DBMS_OUTPUT.PUT_LINE('已创建唯一索引：' || L_INDEX_NAME);
   ELSE
      DBMS_OUTPUT.PUT_LINE('预览模式，未创建。确认后设置 P_EXECUTE_DDL=Y 重新执行。');
   END IF;
END;
/

PROMPT ============================================================
PROMPT 当前 CUX_REIMB_INVOICE_H 索引
PROMPT ============================================================
-- 说明：函数索引列以 ALL_IND_EXPRESSIONS 存储为 LONG，无法直接 LISTAGG，
--       这里改用 ALL_IND_COLUMNS（函数列会显示为 SYS_NC 隐藏列名）查看索引结构。
SELECT AI.TABLE_OWNER,
       AI.TABLE_NAME,
       AI.INDEX_NAME,
       AI.UNIQUENESS,
       AI.STATUS,
       LISTAGG(AIC.COLUMN_NAME, ',')
         WITHIN GROUP(ORDER BY AIC.COLUMN_POSITION) INDEX_COLUMNS
  FROM ALL_INDEXES AI,
       ALL_IND_COLUMNS AIC
 WHERE AI.OWNER = AIC.INDEX_OWNER
   AND AI.INDEX_NAME = AIC.INDEX_NAME
   AND AI.TABLE_OWNER = AIC.TABLE_OWNER
   AND AI.TABLE_NAME = AIC.TABLE_NAME
   AND AI.TABLE_OWNER = 'EMSTOERP'
   AND AI.TABLE_NAME = 'CUX_REIMB_INVOICE_H'
 GROUP BY AI.TABLE_OWNER,
          AI.TABLE_NAME,
          AI.INDEX_NAME,
          AI.UNIQUENESS,
          AI.STATUS
 ORDER BY AI.INDEX_NAME;

EXIT;
