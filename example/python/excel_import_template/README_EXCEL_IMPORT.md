# 大数据量Excel导入Oracle数据库完整指南

## 📋 目录

1. [方案概述](#方案概述)
2. [方案一：Python脚本导入（推荐）](#方案一python脚本导入推荐)
3. [方案二：SQL*Loader导入](#方案二sqlloader导入)
4. [方案三：外部表导入](#方案三外部表导入)
5. [性能优化建议](#性能优化建议)
6. [常见问题处理](#常见问题处理)

---

## 方案概述

### 适用场景对比

| 方案 | 数据量 | 优点 | 缺点 | 推荐度 |
|------|--------|------|------|--------|
| **Python脚本** | 10万-1000万+ | 灵活、易用、支持复杂转换 | 需要Python环境 | ⭐⭐⭐⭐⭐ |
| **SQL*Loader** | 100万-1亿+ | 性能最高、Oracle官方工具 | 需要CSV转换、配置复杂 | ⭐⭐⭐⭐ |
| **外部表** | 100万-5000万 | 无需导入、直接查询 | 需要CSV转换、权限要求高 | ⭐⭐⭐ |

---

## 方案一：Python脚本导入（推荐）

### 特点

- ✅ **支持大数据量**：分批导入，内存占用小
- ✅ **灵活的数据转换**：支持复杂的数据清洗和转换
- ✅ **进度显示**：实时显示导入进度
- ✅ **错误处理**：详细的错误日志和统计
- ✅ **连接池支持**：提高导入性能

### 使用步骤

#### 1. 安装依赖

```bash
pip install pandas openpyxl oracledb tqdm
```

#### 2. 配置数据库连接

编辑 `example/python/oracle-python-template/oracle_config.json`：

```json
{
  "database": {
    "username": "USERNAME",
    "password": "PASSWORD",
    "host": "HOST",
    "port": 1541,
    "service_name": "ebs_DEV"
  },
  "oracle_client": {
    "lib_dir": "E:\\soft\\instantclient_23_9",
    "use_thick_mode": true
  },
  "connection_pool": {
    "min": 2,
    "max": 10,
    "increment": 2
  }
}
```

#### 3. 准备Excel文件

- 确保第一行为列名
- 数据格式正确（日期、数字格式统一）
- 文件大小建议不超过500MB（可通过分批文件处理）

#### 4. 编写导入脚本

```python
from excel_to_oracle_import import ExcelToOracleImporter

# 创建导入器
importer = ExcelToOracleImporter(
    excel_file="data.xlsx",
    table_name="TARGET_TABLE",
    column_mapping={
        "单位名称": "OU_NAME",
        "编码": "PARTNER_CODE",
        "金额": "AMOUNT",
        "日期": "TRX_DATE"
    },
    sheet_name="Sheet1",  # 工作表名称
    batch_size=1000,      # 批量大小
    use_connection_pool=True,
    auto_commit=True
)

# 执行导入
result = importer.import_data()
print(f"导入成功: {result['success_count']} 条")
```

#### 5. 运行脚本

```bash
python excel_to_oracle_import.py
```

### 性能参数调优

| 数据量 | batch_size | use_connection_pool | auto_commit |
|--------|------------|---------------------|-------------|
| < 10万 | 1000 | False | True |
| 10万-100万 | 2000-5000 | True | True |
| 100万-1000万 | 5000-10000 | True | False |
| > 1000万 | 10000 | True | False |

---

## 方案二：SQL*Loader导入

### 特点

- ✅ **性能最高**：Oracle官方工具，直接加载
- ✅ **支持超大数据量**：可处理数亿条记录
- ✅ **支持多种数据格式**：CSV、固定宽度等

### 使用步骤

#### 1. 将Excel转换为CSV

```python
import pandas as pd

# 读取Excel
df = pd.read_excel("data.xlsx", sheet_name="Sheet1")

# 保存为CSV（UTF-8编码，逗号分隔）
df.to_csv("data.csv", index=False, encoding='utf-8', sep=',')
```

#### 2. 创建控制文件（.ctl）

创建 `load_data.ctl`：

```sql
-- SQL*Loader控制文件
-- 功能说明：定义数据加载规则和格式
-- 创建时间：2025-11-07

OPTIONS (
    SKIP=1,                    -- 跳过第一行（标题行）
    ERRORS=1000,                -- 允许的最大错误数
    ROWS=10000,                 -- 每批处理行数
    DIRECT=FALSE,               -- 是否使用直接路径加载
    PARALLEL=FALSE              -- 是否并行加载
)

LOAD DATA
INFILE 'data.csv'              -- CSV文件路径
BADFILE 'data.bad'             -- 错误数据文件
DISCARDFILE 'data.dsc'         -- 丢弃数据文件
APPEND                         -- 加载模式：APPEND（追加）/REPLACE（替换）/INSERT（插入）
INTO TABLE TARGET_TABLE        -- 目标表名
FIELDS TERMINATED BY ','        -- 字段分隔符
OPTIONALLY ENCLOSED BY '"'     -- 字段包围符
TRAILING NULLCOLS              -- 允许末尾列为空
(
    OU_NAME CHAR(240),         -- 列定义：列名 数据类型(长度)
    PARTNER_CODE CHAR(240),
    AMOUNT DECIMAL EXTERNAL,   -- 数字类型使用EXTERNAL
    TRX_DATE DATE "YYYY-MM-DD HH24:MI:SS"  -- 日期格式
)
```

#### 3. 执行SQL*Loader

```bash
sqlldr userid=USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME \
       control=load_data.ctl \
       log=load_data.log \
       data=data.csv
```

#### 4. 查看加载结果

```bash
# 查看日志文件
cat load_data.log

# 查看错误文件（如果有）
cat data.bad
```

### 性能优化参数

```sql
OPTIONS (
    DIRECT=TRUE,        -- 直接路径加载（最快，但需要表空间权限）
    PARALLEL=TRUE,      -- 并行加载（多CPU）
    ROWS=50000          -- 增大批次大小
)
```

---

## 方案三：外部表导入

### 特点

- ✅ **无需导入**：数据仍在文件中，通过视图访问
- ✅ **实时查询**：数据更新后立即可见
- ✅ **节省空间**：不占用数据库存储

### 使用步骤

#### 1. 将Excel转换为CSV（同方案二）

#### 2. 创建目录对象

```sql
-- 创建目录对象
CREATE OR REPLACE DIRECTORY EXCEL_DATA_DIR AS 'E:\soft\AIProjects\oracle-sql\data';
GRANT READ ON DIRECTORY EXCEL_DATA_DIR TO APPS;
```

#### 3. 创建外部表

```sql
-- 创建外部表
CREATE TABLE TARGET_TABLE_EXT (
    OU_NAME VARCHAR2(240),
    PARTNER_CODE VARCHAR2(240),
    AMOUNT NUMBER(28,2),
    TRX_DATE DATE
)
ORGANIZATION EXTERNAL (
    TYPE ORACLE_LOADER
    DEFAULT DIRECTORY EXCEL_DATA_DIR
    ACCESS PARAMETERS (
        RECORDS DELIMITED BY NEWLINE
        SKIP 1                    -- 跳过标题行
        FIELDS TERMINATED BY ','
        OPTIONALLY ENCLOSED BY '"'
        MISSING FIELD VALUES ARE NULL
        (
            OU_NAME CHAR(240),
            PARTNER_CODE CHAR(240),
            AMOUNT CHAR(50),
            TRX_DATE CHAR(20) DATE_FORMAT DATE MASK "YYYY-MM-DD HH24:MI:SS"
        )
    )
    LOCATION ('data.csv')
)
REJECT LIMIT UNLIMITED;
```

#### 4. 查询外部表

```sql
-- 直接查询外部表
SELECT * FROM TARGET_TABLE_EXT WHERE AMOUNT > 1000;

-- 或者导入到普通表
INSERT INTO TARGET_TABLE
SELECT * FROM TARGET_TABLE_EXT;
```

---

## 性能优化建议

### 1. 数据库层面优化

```sql
-- 禁用索引（导入前）
ALTER TABLE TARGET_TABLE MODIFY CONSTRAINT PK_TARGET_TABLE DISABLE;

-- 禁用触发器（导入前）
ALTER TABLE TARGET_TABLE DISABLE ALL TRIGGERS;

-- 导入数据...

-- 重建索引（导入后）
ALTER TABLE TARGET_TABLE MODIFY CONSTRAINT PK_TARGET_TABLE ENABLE;

-- 启用触发器（导入后）
ALTER TABLE TARGET_TABLE ENABLE ALL TRIGGERS;

-- 收集统计信息
BEGIN
    DBMS_STATS.GATHER_TABLE_STATS(
        OWNNAME => USER,
        TABNAME => 'TARGET_TABLE',
        CASCADE => TRUE
    );
END;
/
```

### 2. Python脚本优化

```python
# 使用连接池
importer = ExcelToOracleImporter(
    ...
    use_connection_pool=True,
    batch_size=5000,  # 增大批次
    auto_commit=False  # 批量提交
)

# 多线程导入（适用于多个文件）
from concurrent.futures import ThreadPoolExecutor

files = ["data1.xlsx", "data2.xlsx", "data3.xlsx"]
with ThreadPoolExecutor(max_workers=3) as executor:
    futures = [executor.submit(import_file, f) for f in files]
    results = [f.result() for f in futures]
```

### 3. 内存优化

```python
# 分块读取大Excel文件
chunk_size = 10000
for chunk in pd.read_excel("large_file.xlsx", chunksize=chunk_size):
    # 处理每个块
    importer.import_chunk(chunk)
```

---

## 常见问题处理

### 问题1：内存不足

**症状**：导入大文件时内存溢出

**解决方案**：
```python
# 分块读取
chunk_size = 5000
for chunk in pd.read_excel("large.xlsx", chunksize=chunk_size):
    importer.import_chunk(chunk)
```

### 问题2：字符编码错误

**症状**：中文乱码

**解决方案**：
```python
# 确保Excel文件是UTF-8编码
df = pd.read_excel("data.xlsx", encoding='utf-8')

# 或者转换为CSV时指定编码
df.to_csv("data.csv", encoding='utf-8-sig')  # 带BOM的UTF-8
```

### 问题3：日期格式错误

**症状**：日期导入失败

**解决方案**：
```python
# 在转换函数中处理日期
def convert_date(value):
    if pd.isna(value):
        return None
    if isinstance(value, str):
        # 尝试多种日期格式
        for fmt in ['%Y-%m-%d', '%Y/%m/%d', '%d/%m/%Y']:
            try:
                return pd.to_datetime(value, format=fmt)
            except:
                continue
    return pd.to_datetime(value)
```

### 问题4：数字精度丢失

**症状**：大数字或小数精度问题

**解决方案**：
```python
# 使用Decimal类型
from decimal import Decimal

def convert_number(value):
    if pd.isna(value):
        return None
    return Decimal(str(value))
```

### 问题5：导入速度慢

**症状**：导入速度低于预期

**解决方案**：
1. **增大batch_size**：1000 -> 5000 -> 10000
2. **使用连接池**：`use_connection_pool=True`
3. **禁用索引和触发器**：导入前禁用，导入后启用
4. **使用SQL*Loader**：对于超大数据量，SQL*Loader性能更好

---

## 最佳实践总结

### ✅ 推荐做法

1. **数据量 < 100万**：使用Python脚本，简单灵活
2. **数据量 100万-1000万**：使用Python脚本 + 连接池 + 大批次
3. **数据量 > 1000万**：使用SQL*Loader，性能最优
4. **需要实时查询**：使用外部表
5. **导入前备份**：重要数据导入前先备份
6. **分批处理**：超大文件分成多个小文件处理
7. **错误处理**：记录详细日志，便于问题排查

### ❌ 避免做法

1. **一次性导入全部数据**：可能导致内存溢出
2. **逐条插入**：性能极差，应使用批量插入
3. **导入时启用索引**：会大幅降低导入速度
4. **不处理异常**：应捕获并记录所有错误
5. **硬编码配置**：应使用配置文件或环境变量

---

## 性能基准参考

| 数据量 | Python脚本 | SQL*Loader | 外部表 |
|--------|-----------|------------|--------|
| 10万条 | 30秒 | 10秒 | N/A |
| 100万条 | 5分钟 | 1分钟 | N/A |
| 1000万条 | 50分钟 | 8分钟 | N/A |
| 1亿条 | 8小时 | 1.5小时 | N/A |

*注：实际性能取决于硬件配置、网络、数据复杂度等因素*

---

## 技术支持

如有问题，请参考：
1. Python脚本：`example/python/excel_import_template/excel_to_oracle_import.py`
2. Oracle模板：`example/python/oracle-python-template/`
3. 项目示例：`problems/2025110301-往来科目余额表数据核对/`

---

**最后更新：2025-11-07**
