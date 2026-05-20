# Oracle数据库连接模板使用说明

## 📋 项目概述

这是一个功能完整的Oracle数据库连接Python模板，提供了标准化、易用的数据库操作接口。

### ✨ 主要特性

- ✅ 支持多种配置方式（环境变量、JSON文件、连接字符串）
- ✅ 支持Thick模式（Oracle Client）和Thin模式（纯Python）
- ✅ 内置连接池管理
- ✅ 提供常用数据库操作方法
- ✅ 支持上下文管理器（with语句）
- ✅ 完善的日志记录
- ✅ 类型注解支持

---

## 📦 安装依赖

### 1. 安装Python驱动

```bash
pip install oracledb
```

### 2. 安装Oracle Instant Client（可选，Thick模式需要）

- **Windows**: 下载并解压到指定目录（如：`E:\soft\instantclient_23_9`）
- **Linux**: 使用包管理器安装或下载解压
- **下载地址**: https://www.oracle.com/database/technologies/instant-client/downloads.html

### 3. 安装配置加载器依赖（可选）

如果需要从.env文件加载配置：

```bash
pip install python-dotenv
```

---

## 🚀 快速开始

### 方式1：使用连接字符串（最简单）

```python
from oracle_db_template import OracleDBTemplate

# 创建数据库连接
db = OracleDBTemplate(
    connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
    oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
)

# 测试连接
db.test_connection()

# 执行查询
results = db.execute_query("SELECT * FROM dual")
print(results)
```

### 方式2：使用参数配置

```python
from oracle_db_template import OracleDBTemplate

db = OracleDBTemplate(
    username="USERNAME",
    password="PASSWORD",
    host="HOST",
    port=1541,
    service_name="ebs_DEV",
    oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
)

db.test_connection()
```

### 方式3：使用JSON配置文件

```python
from oracle_db_template import OracleDBTemplate
from oracle_config_loader import OracleConfigLoader

# 从JSON文件加载配置
config = OracleConfigLoader.from_json_file("oracle_config.json")

# 创建数据库连接
db = OracleDBTemplate(**config)

db.test_connection()
```

### 方式4：使用环境变量

```python
from oracle_db_template import OracleDBTemplate
from oracle_config_loader import OracleConfigLoader

# 从环境变量加载配置
config = OracleConfigLoader.from_env()

# 创建数据库连接
db = OracleDBTemplate(**config)

db.test_connection()
```

---

## 📚 核心功能

### 1. 执行查询（SELECT）

```python
# 简单查询
sql = "SELECT USER, SYSDATE FROM DUAL"
results = db.execute_query(sql)

# 带参数的查询
sql = "SELECT * FROM employees WHERE department_id = :dept_id"
results = db.execute_query(sql, {"dept_id": 10})

# 遍历结果
for row in results:
    print(row)
```

### 2. 执行DML操作（INSERT/UPDATE/DELETE）

```python
# 插入数据
insert_sql = "INSERT INTO employees (id, name) VALUES (:id, :name)"
rows = db.execute_dml(insert_sql, {"id": 1, "name": "张三"})
print(f"插入了 {rows} 行")

# 更新数据
update_sql = "UPDATE employees SET name = :name WHERE id = :id"
rows = db.execute_dml(update_sql, {"id": 1, "name": "李四"})

# 删除数据
delete_sql = "DELETE FROM employees WHERE id = :id"
rows = db.execute_dml(delete_sql, {"id": 1})

# 手动控制提交
rows = db.execute_dml(insert_sql, {"id": 2, "name": "王五"}, auto_commit=False)
```

### 3. 批量操作

```python
# 批量插入
insert_sql = "INSERT INTO employees (id, name, salary) VALUES (:1, :2, :3)"
data = [
    (1, "张三", 5000),
    (2, "李四", 6000),
    (3, "王五", 7000),
]
total_rows = db.execute_many(insert_sql, data, batch_size=1000)
print(f"共插入 {total_rows} 行")
```

### 4. 使用连接池

```python
# 创建连接池
db.create_connection_pool()

# 执行多次查询（复用连接）
for i in range(100):
    results = db.execute_query("SELECT SYSDATE FROM DUAL")
    print(f"查询 {i+1}: {results[0][0]}")

# 关闭连接池
db.close_connection_pool()
```

### 5. 使用上下文管理器

```python
# 自动管理连接的打开和关闭
with db.get_connection() as conn:
    cursor = conn.cursor()

    cursor.execute("SELECT * FROM dual")
    result = cursor.fetchall()

    cursor.close()
# 连接自动关闭
```

### 6. 调用存储过程

```python
# 调用存储过程
result = db.call_procedure("my_procedure", [param1, param2])
print(result)
```

### 7. 获取表结构信息

```python
# 获取表的列信息
table_info = db.get_table_info("EMPLOYEES")

for col in table_info:
    print(f"列名: {col[0]}, 类型: {col[1]}, 长度: {col[2]}, 可空: {col[3]}")
```

### 8. 事务处理

```python
# 使用上下文管理器处理事务
try:
    with db.get_connection() as conn:
        cursor = conn.cursor()

        # 执行多个操作
        cursor.execute("INSERT INTO table1 VALUES (:1)", [value1])
        cursor.execute("INSERT INTO table2 VALUES (:1)", [value2])

        # 提交事务
        conn.commit()

        cursor.close()
except Exception as e:
    # 发生错误时自动回滚
    print(f"事务回滚: {str(e)}")
```

---

## ⚙️ 配置说明

### 环境变量配置

在`env.example`文件中查看完整配置示例，复制为`.env`文件并修改：

```bash
# 数据库连接
ORACLE_USERNAME=USERNAME
ORACLE_PASSWORD=PASSWORD
ORACLE_HOST=HOST
ORACLE_PORT=1541
ORACLE_SERVICE_NAME=ebs_DEV

# Oracle客户端库路径
ORACLE_CLIENT_LIB_DIR=E:\soft\instantclient_23_9

# 连接池配置
ORACLE_POOL_MIN=1
ORACLE_POOL_MAX=5
ORACLE_POOL_INCREMENT=1
```

### JSON配置文件

参考`oracle_config.json`：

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
    "min": 1,
    "max": 5,
    "increment": 1
  }
}
```

---

## 📖 文件说明

| 文件名 | 说明 |
|--------|------|
| `oracle_db_template.py` | 核心模板类 - OracleDBTemplate |
| `oracle_config_loader.py` | 配置加载器 - 支持多种配置来源 |
| `oracle_config.json` | JSON配置文件示例 |
| `env.example` | 环境变量配置文件示例 |
| `test_template.py` | 快速功能测试脚本 |
| `example_usage.py` | 详细使用示例集合 |
| `test_oracle_connection.py` | 原始连接测试脚本 |

---

## 🧪 测试

### 快速测试

```bash
python test_template.py
```

### 查看详细示例

```bash
python example_usage.py
```

选择要运行的示例：
1. 基本连接测试
2. 使用连接字符串
3. 从JSON配置文件加载
4. 执行查询操作
5. 执行DML操作
6. 批量操作
7. 使用连接池
8. 使用上下文管理器
9. 获取表结构信息
10. 事务处理

---

## 💡 最佳实践

### 1. 使用连接池提高性能

```python
# ✅ 推荐：使用连接池
db = OracleDBTemplate(
    connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
    pool_min=2,
    pool_max=10
)
db.create_connection_pool()

# 执行大量查询
for i in range(1000):
    db.execute_query("SELECT * FROM dual")

db.close_connection_pool()
```

### 2. 使用上下文管理器自动管理连接

```python
# ✅ 推荐：使用with语句
with db.get_connection() as conn:
    cursor = conn.cursor()
    # 执行操作
    cursor.close()
# 连接自动关闭
```

### 3. 批量操作提高效率

```python
# ❌ 不推荐：逐条插入
for row in data:
    db.execute_dml(insert_sql, row)

# ✅ 推荐：批量插入
db.execute_many(insert_sql, data, batch_size=1000)
```

### 4. 敏感信息使用环境变量

```python
# ✅ 推荐：从环境变量加载
config = OracleConfigLoader.from_env()
db = OracleDBTemplate(**config)

# ❌ 不推荐：硬编码密码
db = OracleDBTemplate(username="USERNAME", password="PASSWORD", ...)
```

### 5. 异常处理

```python
# ✅ 推荐：添加异常处理
try:
    results = db.execute_query(sql)
except Exception as e:
    print(f"查询失败: {str(e)}")
    # 进行错误处理
```

---

## 🔒 安全建议

1. **不要将密码硬编码在代码中**
   - 使用环境变量或配置文件
   - 配置文件添加到`.gitignore`

2. **使用参数化查询防止SQL注入**
   ```python
   # ✅ 安全
   db.execute_query("SELECT * FROM users WHERE id = :id", {"id": user_id})

   # ❌ 不安全
   db.execute_query(f"SELECT * FROM users WHERE id = {user_id}")
   ```

3. **最小权限原则**
   - 使用权限最小的数据库用户

4. **连接加密**
   - 生产环境建议使用SSL/TLS连接

---

## 📝 日志记录

模板内置了日志功能，所有关键操作都会输出日志：

```
[OracleDBTemplate] 开始初始化Oracle数据库连接配置
[OracleDBTemplate] 配置初始化完成 - 用户:apps, 主机:HOST:1541/ebs_DEV
[OracleDBTemplate] 创建新连接
[OracleDBTemplate] 查询完成，返回 10 条记录
[OracleDBTemplate] 连接已关闭
```

---

## ❓ 常见问题

### Q1: 如何选择Thick模式还是Thin模式？

- **Thin模式**（默认）：纯Python实现，无需安装Oracle Client，适合大多数场景
- **Thick模式**：需要Oracle Client，支持一些高级特性（如Oracle Wallets、LDAP等）

### Q2: 连接池的大小如何设置？

建议根据应用负载设置：
- 轻量应用：min=1, max=5
- 中等应用：min=2, max=10
- 重载应用：min=5, max=20

### Q3: 如何处理大量数据查询？

```python
# 使用游标逐行处理
with db.get_connection() as conn:
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM large_table")

    for row in cursor:
        # 处理每一行
        process_row(row)

    cursor.close()
```

### Q4: 支持哪些Python版本？

Python 3.7+（推荐使用3.9+）

---

## 🔄 版本历史

### v1.0.0 (2025-11-03)
- ✅ 初始版本发布
- ✅ 支持基本数据库操作
- ✅ 支持连接池
- ✅ 支持多种配置方式
- ✅ 完整的使用示例

---

## 📧 技术支持

如有问题或建议，请联系开发团队。

---

## 📄 许可证

本项目仅供内部使用。

---

**祝您使用愉快！** 🎉
