-- SQL*Loader控制文件示例
-- 功能说明：用于将CSV文件批量导入Oracle数据库表
-- 创建时间：2025-11-07
-- 使用说明：
--   1. 将Excel文件转换为CSV格式
--   2. 修改本文件中的表名、列名和文件路径
--   3. 执行: sqlldr userid=用户名/密码@数据库 control=本文件.ctl log=日志文件.log

OPTIONS (
    SKIP=1,                    -- 跳过第一行（标题行）
    ERRORS=1000,               -- 允许的最大错误数
    ROWS=10000,                -- 每批处理行数（可根据内存调整）
    DIRECT=FALSE,              -- 直接路径加载（需要表空间权限，性能最高）
    PARALLEL=FALSE             -- 并行加载（多CPU，需要分区表）
)

LOAD DATA
INFILE 'data.csv'              -- CSV文件路径（相对路径或绝对路径）
BADFILE 'data.bad'             -- 错误数据文件（无法导入的数据）
DISCARDFILE 'data.dsc'         -- 丢弃数据文件（不符合条件的数据）
APPEND                         -- 加载模式：
                               --   APPEND：追加数据（推荐）
                               --   REPLACE：替换表数据
                               --   INSERT：插入数据（表必须为空）
INTO TABLE TARGET_TABLE        -- 目标表名（大写）
FIELDS TERMINATED BY ','       -- 字段分隔符（逗号）
OPTIONALLY ENCLOSED BY '"'     -- 字段包围符（双引号）
TRAILING NULLCOLS              -- 允许末尾列为空
(
    -- 列定义格式：列名 数据类型(长度) [格式]
    -- 注意：列的顺序必须与CSV文件中的列顺序一致

    OU_NAME CHAR(240),         -- VARCHAR2类型使用CHAR
    PARTNER_CODE CHAR(240),
    MID_CUSTOMER_CODE CHAR(240),
    MID_CUSTOMER_NAME CHAR(360),
    SUPPLIER_TYPE CHAR(240),
    ACCOUNT_CODE CHAR(240),
    ACCOUNT_NAME CHAR(240),
    CURRENCY_CODE CHAR(15),
    PERIOD_NAME CHAR(50),

    -- 数字类型使用DECIMAL EXTERNAL（从外部文件读取）
    BASE_BEGIN_BALANCE DECIMAL EXTERNAL,
    BASE_DEBIT_AMOUNT DECIMAL EXTERNAL,
    BASE_CREDIT_AMOUNT DECIMAL EXTERNAL,
    BASE_END_BALANCE DECIMAL EXTERNAL,
    FOREIGN_BEGIN_BALANCE DECIMAL EXTERNAL,
    FOREIGN_DEBIT_AMOUNT DECIMAL EXTERNAL,
    FOREIGN_CREDIT_AMOUNT DECIMAL EXTERNAL,
    FOREIGN_END_BALANCE DECIMAL EXTERNAL,

    -- 日期类型需要指定格式
    -- TRX_DATE DATE "YYYY-MM-DD HH24:MI:SS",
    -- CREATE_DATE DATE "YYYY-MM-DD HH24:MI:SS" "SYSDATE"  -- 使用系统日期
)

-- 性能优化说明：
-- 1. DIRECT=TRUE：直接路径加载，性能最高，但需要：
--    - 表空间有足够空间
--    - 用户有UNLIMITED TABLESPACE权限
--    - 导入期间表不可用
--
-- 2. ROWS参数：控制每批处理的行数
--    - 小数据量：1000-5000
--    - 中等数据量：5000-10000
--    - 大数据量：10000-50000
--
-- 3. PARALLEL=TRUE：并行加载，需要：
--    - 表已分区
--    - 多个数据文件
--    - 多CPU环境
