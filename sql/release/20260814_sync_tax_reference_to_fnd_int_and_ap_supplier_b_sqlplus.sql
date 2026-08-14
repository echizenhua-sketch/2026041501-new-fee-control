-- ============================================================================
-- 功能：为 CUX_FND_INT 和 CUX_AP_SUPPLIER_B 增加 TAX_REFERENCE 列，
--       并从 CUX_AR_CUSTOMER_B 按三表名称交集同步非空税号（唯一税号才同步）
-- 环境：mid_uat
-- 作者：echizen_hua
-- 日期：2026-08-14
-- 说明：
--   1. 新增列与 CUX_AR_CUSTOMER_B.TAX_REFERENCE 保持一致：VARCHAR2(500) 可空。
--   2. 三表名称关联口径：
--      - CUX_AR_CUSTOMER_B.CUSTOMER_NAME
--      - CUX_FND_INT.MEANING
--      - CUX_AP_SUPPLIER_B.VENDOR_NAME
--   3. 仅同步同时存在于三张表且税号唯一的名称；同名存在多个不同税号时跳过。
--   4. 排除占位值 "无"（TAX_REFERENCE='无' 视为无有效税号）。
--   5. 重复执行安全：加列检查存在性；MERGE 会覆盖目标表已有 TAX_REFERENCE。
-- 执行前注意：
--   Windows SQL*Plus 下含中文，请先设置环境变量：
--   $env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
-- ============================================================================

SET SERVEROUTPUT ON
SET TIMING ON
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK ON

WHENEVER SQLERROR EXIT FAILURE ROLLBACK
WHENEVER OSERROR  EXIT FAILURE ROLLBACK

PROMPT ============================================================
PROMPT 步骤 1/3：为两张目标表添加 TAX_REFERENCE 列
PROMPT ============================================================

-- 1.1 为 CUX_FND_INT 增加 TAX_REFERENCE 列
DECLARE
  v_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_cnt
    FROM USER_TAB_COLUMNS
   WHERE TABLE_NAME = 'CUX_FND_INT'
     AND COLUMN_NAME = 'TAX_REFERENCE';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE CUX_FND_INT ADD TAX_REFERENCE VARCHAR2(500)';
    DBMS_OUTPUT.PUT_LINE('已添加列 CUX_FND_INT.TAX_REFERENCE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('列 CUX_FND_INT.TAX_REFERENCE 已存在，跳过 ADD');
  END IF;
END;
/

-- 1.2 为 CUX_AP_SUPPLIER_B 增加 TAX_REFERENCE 列
DECLARE
  v_cnt NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_cnt
    FROM USER_TAB_COLUMNS
   WHERE TABLE_NAME = 'CUX_AP_SUPPLIER_B'
     AND COLUMN_NAME = 'TAX_REFERENCE';
  IF v_cnt = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE CUX_AP_SUPPLIER_B ADD TAX_REFERENCE VARCHAR2(500)';
    DBMS_OUTPUT.PUT_LINE('已添加列 CUX_AP_SUPPLIER_B.TAX_REFERENCE');
  ELSE
    DBMS_OUTPUT.PUT_LINE('列 CUX_AP_SUPPLIER_B.TAX_REFERENCE 已存在，跳过 ADD');
  END IF;
END;
/

COMMIT;

PROMPT ============================================================
PROMPT 步骤 2/3：从 CUX_AR_CUSTOMER_B 同步 TAX_REFERENCE
PROMPT ============================================================

-- 2.1 同步到 CUX_FND_INT
--     源：三表名称交集 + 税号非空非"无" + 同名税号唯一
UPDATE CUX_FND_INT t
   SET t.TAX_REFERENCE = (
     SELECT m.TAX_REFERENCE
       FROM (
         SELECT c.CUSTOMER_NAME,
                MAX(c.TAX_REFERENCE) AS TAX_REFERENCE
           FROM CUX_AR_CUSTOMER_B c
           JOIN CUX_AP_SUPPLIER_B s ON s.VENDOR_NAME = c.CUSTOMER_NAME
          WHERE c.TAX_REFERENCE IS NOT NULL
            AND TRIM(c.TAX_REFERENCE) IS NOT NULL
            AND c.TAX_REFERENCE <> '无'
          GROUP BY c.CUSTOMER_NAME
          -- 同名税号唯一才同步，冲突名称跳过
         HAVING COUNT(DISTINCT c.TAX_REFERENCE) = 1
       ) m
      WHERE m.CUSTOMER_NAME = t.MEANING
   )
 WHERE EXISTS (
     SELECT 1
       FROM (
         SELECT c.CUSTOMER_NAME
           FROM CUX_AR_CUSTOMER_B c
           JOIN CUX_AP_SUPPLIER_B s ON s.VENDOR_NAME = c.CUSTOMER_NAME
          WHERE c.TAX_REFERENCE IS NOT NULL
            AND TRIM(c.TAX_REFERENCE) IS NOT NULL
            AND c.TAX_REFERENCE <> '无'
          GROUP BY c.CUSTOMER_NAME
         HAVING COUNT(DISTINCT c.TAX_REFERENCE) = 1
       ) m
      WHERE m.CUSTOMER_NAME = t.MEANING
   );

-- 2.2 同步到 CUX_AP_SUPPLIER_B
UPDATE CUX_AP_SUPPLIER_B t
   SET t.TAX_REFERENCE = (
     SELECT m.TAX_REFERENCE
       FROM (
         SELECT c.CUSTOMER_NAME,
                MAX(c.TAX_REFERENCE) AS TAX_REFERENCE
           FROM CUX_AR_CUSTOMER_B c
           JOIN CUX_FND_INT f ON f.MEANING = c.CUSTOMER_NAME
          WHERE c.TAX_REFERENCE IS NOT NULL
            AND TRIM(c.TAX_REFERENCE) IS NOT NULL
            AND c.TAX_REFERENCE <> '无'
          GROUP BY c.CUSTOMER_NAME
          -- 同名税号唯一才同步，冲突名称跳过
         HAVING COUNT(DISTINCT c.TAX_REFERENCE) = 1
       ) m
      WHERE m.CUSTOMER_NAME = t.VENDOR_NAME
   )
 WHERE EXISTS (
     SELECT 1
       FROM (
         SELECT c.CUSTOMER_NAME
           FROM CUX_AR_CUSTOMER_B c
           JOIN CUX_FND_INT f ON f.MEANING = c.CUSTOMER_NAME
          WHERE c.TAX_REFERENCE IS NOT NULL
            AND TRIM(c.TAX_REFERENCE) IS NOT NULL
            AND c.TAX_REFERENCE <> '无'
          GROUP BY c.CUSTOMER_NAME
         HAVING COUNT(DISTINCT c.TAX_REFERENCE) = 1
       ) m
      WHERE m.CUSTOMER_NAME = t.VENDOR_NAME
   );

COMMIT;

PROMPT ============================================================
PROMPT 步骤 3/3：验证更新结果
PROMPT ============================================================

-- 3.1 目标表 TAX_REFERENCE 非空行数
SELECT 'CUX_FND_INT'          AS table_name, COUNT(*) AS tax_reference_filled_rows
  FROM CUX_FND_INT
 WHERE TAX_REFERENCE IS NOT NULL
UNION ALL
SELECT 'CUX_AP_SUPPLIER_B'    AS table_name, COUNT(*) AS tax_reference_filled_rows
  FROM CUX_AP_SUPPLIER_B
 WHERE TAX_REFERENCE IS NOT NULL;

-- 3.2 目标表仍为空行数
SELECT 'CUX_FND_INT'          AS table_name, COUNT(*) AS tax_reference_null_rows
  FROM CUX_FND_INT
 WHERE TAX_REFERENCE IS NULL
UNION ALL
SELECT 'CUX_AP_SUPPLIER_B'    AS table_name, COUNT(*) AS tax_reference_null_rows
  FROM CUX_AP_SUPPLIER_B
 WHERE TAX_REFERENCE IS NULL;

-- 3.3 抽样：展示同步后的名称与税号
SELECT f.MEANING, f.TAX_REFERENCE
  FROM CUX_FND_INT f
 WHERE f.TAX_REFERENCE IS NOT NULL
   AND ROWNUM <= 10;

SELECT s.VENDOR_NAME, s.TAX_REFERENCE
  FROM CUX_AP_SUPPLIER_B s
 WHERE s.TAX_REFERENCE IS NOT NULL
   AND ROWNUM <= 10;

-- 3.4 三表名称都出现但税号冲突、本次未更新的名称数
SELECT COUNT(*) AS skipped_conflict_names
  FROM (
    SELECT c.CUSTOMER_NAME
      FROM CUX_AR_CUSTOMER_B c
     WHERE c.TAX_REFERENCE IS NOT NULL
       AND TRIM(c.TAX_REFERENCE) IS NOT NULL
       AND c.TAX_REFERENCE <> '无'
       AND c.CUSTOMER_NAME IN (SELECT f.MEANING FROM CUX_FND_INT f)
       AND c.CUSTOMER_NAME IN (SELECT s.VENDOR_NAME FROM CUX_AP_SUPPLIER_B s)
     GROUP BY c.CUSTOMER_NAME
    HAVING COUNT(DISTINCT c.TAX_REFERENCE) > 1
  );

EXIT;
