# Oracle Python模板快速入门指南

## 🚀 30秒快速开始

### 步骤1：安装依赖

```bash
pip install oracledb
```

### 步骤2：创建连接

```python
from oracle_db_template import OracleDBTemplate

# 使用连接字符串（最简单）
db = OracleDBTemplate(
    connection_string="USERNAME/PASSWORD@HOST:PORT/SERVICE_NAME",
    oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
)
```

### 步骤3：测试连接

```python
# 测试连接是否正常
db.test_connection()
```

### 步骤4：执行查询

```python
# 查询数据
results = db.execute_query("SELECT * FROM dual")
print(results)
```

---

## 📋 常用操作速查

### 查询数据

```python
# 简单查询
sql = "SELECT * FROM employees WHERE department_id = :dept"
results = db.execute_query(sql, {"dept": 10})

# 遍历结果
for row in results:
    print(row)
```

### 插入数据

```python
# 单条插入
sql = "INSERT INTO employees (id, name) VALUES (:id, :name)"
db.execute_dml(sql, {"id": 1, "name": "张三"})

# 批量插入
data = [(1, "张三"), (2, "李四"), (3, "王五")]
db.execute_many(sql, data)
```

### 更新数据

```python
sql = "UPDATE employees SET name = :name WHERE id = :id"
db.execute_dml(sql, {"id": 1, "name": "新名字"})
```

### 删除数据

```python
sql = "DELETE FROM employees WHERE id = :id"
db.execute_dml(sql, {"id": 1})
```

### 使用连接池

```python
# 创建连接池
db.create_connection_pool()

# 执行查询（自动使用连接池）
for i in range(100):
    db.execute_query("SELECT SYSDATE FROM DUAL")

# 关闭连接池
db.close_connection_pool()
```

### 事务处理

```python
# 手动控制提交
db.execute_dml(insert_sql, data, auto_commit=False)

# 或使用上下文管理器
with db.get_connection() as conn:
    cursor = conn.cursor()
    cursor.execute("INSERT INTO ...")
    cursor.execute("UPDATE ...")
    conn.commit()  # 手动提交
    cursor.close()
```

---

## ⚙️ 配置方式

### 方式1：连接字符串（推荐新手）

```python
db = OracleDBTemplate(
    connection_string="user/pass@host:port/service",
    oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
)
```

### 方式2：分别指定参数

```python
db = OracleDBTemplate(
    username="USERNAME",
    password="PASSWORD",
    host="HOST",
    port=1541,
    service_name="ebs_DEV",
    oracle_client_lib_dir=r"E:\soft\instantclient_23_9"
)
```

### 方式3：从JSON文件加载（推荐生产环境）

```python
from oracle_config_loader import OracleConfigLoader

config = OracleConfigLoader.from_json_file("oracle_config.json")
db = OracleDBTemplate(**config)
```

### 方式4：从环境变量加载（推荐部署）

```python
from oracle_config_loader import OracleConfigLoader

config = OracleConfigLoader.from_env()
db = OracleDBTemplate(**config)
```

---

## 💡 实用技巧

### 1. 查看表结构

```python
table_info = db.get_table_info("EMPLOYEES")
for col in table_info:
    print(f"{col[0]}: {col[1]}({col[2]})")
```

### 2. 执行存储过程

```python
result = db.call_procedure("proc_name", [param1, param2])
```

### 3. 获取数据库信息

```python
# 查询当前用户
db.execute_query("SELECT USER FROM DUAL")

# 查询数据库版本
db.execute_query("SELECT * FROM v$version WHERE ROWNUM = 1")

# 查询系统时间
db.execute_query("SELECT SYSDATE FROM DUAL")
```

### 4. 处理大数据量

```python
# 使用游标逐行处理
with db.get_connection() as conn:
    cursor = conn.cursor()
    cursor.execute("SELECT * FROM large_table")

    for row in cursor:  # 逐行读取，节省内存
        process_row(row)

    cursor.close()
```

---

## 🧪 快速测试

### 运行测试脚本

```bash
# 快速功能测试
python test_template.py

# 查看详细示例
python example_usage.py
```

---

## ⚠️ 注意事项

1. **密码安全**
   - 不要在代码中硬编码密码
   - 使用环境变量或配置文件
   - 配置文件添加到 `.gitignore`

2. **连接管理**
   - 使用 `with` 语句自动关闭连接
   - 或手动调用 `close_connection_pool()`

3. **SQL注入防护**
   - 始终使用参数化查询
   - 不要用字符串拼接SQL

4. **性能优化**
   - 大量查询使用连接池
   - 批量操作使用 `execute_many()`
   - 大数据量使用游标逐行处理

---

## 📚 更多信息

- 完整文档：查看 `README_ORACLE_TEMPLATE.md`
- 示例代码：运行 `example_usage.py`
- 功能测试：运行 `test_template.py`

---

## 🆘 遇到问题？

### 常见错误

1. **模块未安装**
   ```
   ❌ oracledb模块未安装
   ✅ 运行: pip install oracledb
   ```

2. **连接失败**
   - 检查数据库地址、端口、服务名
   - 检查用户名、密码
   - 检查网络连接
   - 检查防火墙设置

3. **Oracle Client问题**
   - 确认路径正确
   - 或使用Thin模式（不需要Oracle Client）

---

**祝您编码愉快！** ✨
