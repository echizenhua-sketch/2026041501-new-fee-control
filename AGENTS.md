# Oracle SQL / PL/SQL 开发规范

## 1. SQL / PLSQL 优化红线

进行 SQL 优化或 PL/SQL 优化时，必须遵守以下要求：

- 禁止改变原来的业务逻辑。
- 禁止使用简化版代码替代原业务代码。
- 每段代码都要有必要的业务注释和技术注释。
- 优化后必须对比前后代码的业务逻辑是否变化。
- 如果存在逻辑变化，必须明确说明。

## 1.1 代码注释规范

PL/SQL 注释规范分为两类：

1. **方法外对整个方法的注释**：说明整个 Procedure / Function / Package 方法的用途、入参出参、返回值、详细描述和更新历史。
2. **方法内对主要逻辑的注释**：说明方法体内部主要业务步骤、关键 SQL、循环、条件分支、状态回写、异常处理等核心逻辑。

### 1.1.1 方法外整体注释规范

每次新增或修改 PL/SQL Package、Procedure、Function 时，方法外整体注释必须使用，且必须放在对应方法定义之前。

方法外整体注释模板：

```sql
/*===============================================================
     Program Name:   VALIDATE_PAYMENT_SCHEDULES
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   校验付款计划信息必填字段
     Parameters  :
                  in     P_SCHEDULE_REC    -- 付款计划记录
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息

     Return      :   无
     Description :
                  按表约束和 SOURCE_ID 防重口径做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
   ===============================================================*/
```

方法外整体注释要求：

- `Program Name` 必须填写当前方法名。
- `Author` 必须填写开发人。
- `Created` 必须填写创建日期。
- `Purpose` 必须说明该方法的业务目的。
- `Parameters` 必须列出所有入参、出参和参数说明；无参数时填写“无”。
- `Return` 必须说明返回值；无返回值时填写“无”。
- `Description` 必须说明核心处理口径、业务规则或关键约束。
- `Update History` 必须记录版本、日期、开发人和变更说明。

### 1.1.2 方法内主要逻辑注释规范

方法内主要逻辑注释指位于方法体内部、贴近具体代码段的注释，用于说明当前代码段的功能目的，如果有业务逻辑可以加上代码对应的业务逻辑。

方法内主要逻辑注释模板：

```sql
-- 1.1 ATTRIBUTE 列按 1-15 顺序排列，存储的表的备用信息
```

方法内主要逻辑注释要求：

- 注释格式必须使用“序号 + 功能的简单描述+对应的业务逻辑（如果有）”。
- 序号按照代码执行顺序递增，可使用 `1`、`1.1`、`1.2`、`2` 等层级编号。
- 每次新增或修改 PL/SQL Package、Procedure、Function 时，方法内部关键功能代码必须添加功能说明注释，注释覆盖率不得低于 50%。
- 方法体内主要业务步骤、关键 SQL、循环、条件分支、状态回写、异常处理等都应按需补充功能说明注释。
- 仅有方法外整体注释不算满足方法内主要逻辑注释要求。
- 提交前必须检查当前修改范围内的方法内部功能注释覆盖率；低于 50% 时必须补齐功能说明注释后再交付。

## 1.2 日志记录规范

> 强制要求：在 PL/SQL 代码中必须使用日志方法记录关键信息，便于调试和问题定位。

标准日志方法：

```sql
CUX_COMMON_UTL.LOG_MSG(P_MSG => :P_MSG)
```

必须记录的场景：

- 过程 / 函数的开始和结束。
- 关键业务节点，例如状态变更、数据校验。
- 循环处理的关键信息，例如处理记录数、当前处理 ID。
- 重要变量的值变化。
- 异常处理的错误信息。
- 数据库操作前后的关键数据。

### 示例

正确示例：在关键位置添加日志。

```sql
PROCEDURE process_order(p_order_id NUMBER) IS
  v_status VARCHAR2(30);
  v_count NUMBER := 0;
BEGIN
  -- 记录过程开始
  CUX_COMMON_UTL.LOG_MSG(P_MSG => '开始处理订单：' || p_order_id);

  -- 记录关键变量
  SELECT status INTO v_status FROM orders WHERE order_id = p_order_id;
  CUX_COMMON_UTL.LOG_MSG(P_MSG => '订单状态：' || v_status);

  -- 记录循环处理
  FOR rec IN (SELECT * FROM order_lines WHERE order_id = p_order_id) LOOP
    v_count := v_count + 1;
    -- 处理逻辑
    CUX_COMMON_UTL.LOG_MSG(P_MSG => '处理明细行：' || v_count || ', 行ID：' || rec.line_id);
  END LOOP;

  -- 记录处理结果
  CUX_COMMON_UTL.LOG_MSG(P_MSG => '订单处理完成，共处理' || v_count || '行');

EXCEPTION
  WHEN OTHERS THEN
    -- 记录异常信息
    CUX_COMMON_UTL.LOG_MSG(P_MSG => '订单处理异常：' || SQLERRM);
    RAISE;
END;
```

错误示例：缺少日志记录。

```sql
PROCEDURE process_order(p_order_id NUMBER) IS
BEGIN
  -- 直接处理，无法追踪执行过程
  UPDATE orders SET status = 'PROCESSED' WHERE order_id = p_order_id;
END;
```

## 2. SQL 语句结束符规范

生成 SQL 语句时，语句结束必须添加分号（`;`）。

## 3. 数据库对象结束符规范

除 SQL 语句外，其它数据库对象（如 View、Table、Package 等）最后结束必须添加左斜杠（`/`）。

## 4. 建表规范

创建表规范请参考：

```text
example\table\CUX_TEMPLATES.sql
```

## 5. 建包规范

创建包规范请参考：

```text
example\pkg\CUX_UNIFIED_TEMPLATE_PKG.pck
example\pkg\CUX_HTML_DEMO_PKG.pck
```

## 6. 数据库操作工具规范

所有和数据库相关的操作优先使用 MCP 工具 `mcp-server-oracle`。

如果使用 `execute-sqlplus` 工具，命令脚本请参考：

```text
example\sqlplus\sqlplus_export_template.sql
```

## 7. Excel 表操作规范

所有和 Excel 表相关的操作优先使用 MCP 工具 `excle`。

如果表的数据量比较大，可以使用 Python 程序操作数据。数据库连接操作参考：

```text
example\python\oracle-python-template
```

## 8. 表结构确认规范

和表相关的操作（例如表查询、表关联等），都必须使用 MCP 工具确认表和列是否存在，不能无中生有。

## 9. SQLPlus 脚本规范

如果创建 SQLPlus 相关 SQL 文件：

- 文件名必须包含 `_sqlplus`。
- 文件内容最后必须添加 `EXIT;`。
- 如果不是 SQLPlus 脚本，只是简单 SQL 脚本，不要添加以下 SQLPlus 环境设置：

```sql
SET SERVEROUTPUT ON SIZE UNLIMITED;
SET TIMING ON;
SET LINESIZE 200;
SET PAGESIZE 1000;
```

## 10. SQL 文件执行规范

直接执行 SQL 文件或其它文件（如 `.pks`、`.pkb`、`.pck` 等）时：

- 如果内容是 SQLPlus 脚本，使用 SQLPlus 工具执行。
- 其它场景优先使用 `execute-batch` 执行。
- 如果 `execute-batch` 不可用，再使用执行 SQL 的工具。
- 不要使用 SQLPlus 工具执行非 SQLPlus 脚本。

## 11. 使用 MCP 工具导出 PL/SQL 包源码

需要把数据库中已存在的包（PACKAGE / PACKAGE BODY）下载为本地 `.pck` 文件时，**优先使用 MCP 工具 `mcp-server-oracle` 的 `execute_sqlplus`**，配合 `DBMS_METADATA.GET_DDL` 一次导出包规范和包体。

### 11.1 导出脚本模板

文件名必须以 `_sqlplus.sql` 结尾，放在与目标 `.pck` 文件相同的目录下（SPOOL 文件会生成在脚本所在目录）。

```sql
-- ============================================================================
-- 功能：导出包 <PACKAGE_NAME> 的包规范和包体到同名 .pck 文件
-- 作者：echizen_hua
-- 日期：YYYY-MM-DD
-- ============================================================================

-- 1. SQL*Plus 环境设置
SET LONG 100000000
SET LONGCHUNKSIZE 32767
SET LINESIZE 200
SET PAGESIZE 0
SET HEADING OFF
SET FEEDBACK OFF
SET ECHO OFF
SET VERIFY OFF
SET TRIMSPOOL ON
SET TRIM ON
SET SERVEROUTPUT OFF

-- 2. DDL 转换参数：包源码不需要存储子句和段属性
BEGIN
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'STORAGE', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'TABLESPACE', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SEGMENT_ATTRIBUTES', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SQLTERMINATOR', TRUE);
END;
/

-- 3. 导出包规范 + 包体到同一个 .pck 文件
SPOOL <PACKAGE_NAME>.pck

SELECT DBMS_METADATA.GET_DDL('PACKAGE_SPEC', '<PACKAGE_NAME>', '<SCHEMA>') FROM DUAL;
SELECT DBMS_METADATA.GET_DDL('PACKAGE_BODY', '<PACKAGE_NAME>', '<SCHEMA>') FROM DUAL;

SPOOL OFF

EXIT;
```

### 11.2 执行方式

调用 MCP 工具：

```
execute_sqlplus(script_path="<工作区绝对路径>\\export_<PACKAGE_NAME>_sqlplus.sql")
```

### 11.3 输出文件检查清单

- 文件以 `CREATE OR REPLACE EDITIONABLE PACKAGE "<SCHEMA>"."<PACKAGE_NAME>" IS` 开头
- 中间分隔符正确：包规范 `END ...;` + `/` + 包体 `CREATE OR REPLACE PACKAGE BODY ...`
- 文件以 `END <PACKAGE_NAME>;` + `/` 结尾
- 中文注释正常显示，无乱码

### 11.4 注意事项

- **DDL 类型**：包规范用 `PACKAGE_SPEC`，包体用 `PACKAGE_BODY`，不要写成 `PACKAGE`
- **SCHEMA 大写**：第三个参数必须是大写的方案名（如 `'APPS'`）
- **不要回滚 DBMS_METADATA 参数**：`SQLTERMINATOR=TRUE` 让每个 DDL 末尾自动带 `/`，便于后续直接编译
- **文件命名**：导出脚本必须含 `_sqlplus`，目标 `.pck` 文件名与包名一致
- **如果中文乱码**：检查 `mcp-server-oracle` 是否正确设置了 `NLS_LANG`（默认 `SIMPLIFIED CHINESE_CHINA.AL32UTF8` 兼容数据库 UTF8 字符集）

### 11.5 完整示例

参考 `projects\2026041501-新费控系统项目\pkg\export_CUX_AP_INVOICE_MATCH_PVT_sqlplus.sql`。

## 12. SQL 大小写规范

SQL 代码统一使用大写。

## 13. 新费控项目 Git 工作流强制规范

### 13.1 适用范围

- 本规范适用于当前 Git 仓库：`E:\soft\AIProjects\oracle-sql\projects\2026041501-新费控系统项目`。
- GitHub 远程仓库：`https://github.com/echizenhua-sketch/2026041501-new-fee-control`。
- 本规范优先级高于一般本地修改习惯；涉及数据库编译、发布、验证前必须先满足这里的 Git 闭环。

### 13.2 修改文件前必须先同步 GitHub 同名文件

- 修改本仓库任何已存在文件前，必须先从 `origin/main` 获取该文件最新版本，并用 GitHub 同名文件覆盖本地文件后再修改。
- 推荐命令：

```powershell
git fetch origin main
git checkout origin/main -- <相对路径>
```

- 如果远程不存在同名文件，必须先明确说明：`远程同名文件不存在，本次为新增文件`，然后再创建。
- 禁止在未确认远程最新版本的情况下，直接基于本地旧文件修改。
- 如果本地存在未提交改动，必须先通过 `git status --short` 识别改动来源；不得覆盖用户未确认的本地改动。

### 13.3 编译进数据库前必须先推送 GitHub

- 任何 `.pck`、`.sql`、`.pls`、`.pks`、`.pkb` 文件在编译、执行或发布到数据库前，必须先完成提交并推送到 GitHub。
- 编译前标准命令：

```powershell
git status --short
git add <相关文件>
git commit -m "<本次变更说明>" -m "Co-authored-by: OmX <omx@oh-my-codex.dev>"
git push origin main
git status --short --branch
```

- 只有确认本地分支已经同步 `origin/main` 后，才能执行 Oracle MCP、`execute_batch`、`execute_sqlplus`、SQL*Plus 或其他会把文件编译进数据库的操作。
- 编译完成后，如果产生新的源码、发布脚本、README、调用示例、验证脚本或编译目录副本变更，必须再次提交并推送 GitHub。
- 禁止出现“本地已编译数据库成功，但源码还没有推送到 GitHub”的状态。

### 13.4 推荐变更闭环

1. 执行 `git fetch origin main`。
2. 对每个要修改的已存在文件执行 `git checkout origin/main -- <相对路径>`。
3. 确认远程不存在的新增文件，再创建本地文件。
4. 修改文件。
5. 执行必要的静态检查、文档检查或 SQL 语法检查。
6. 执行 `git diff --check`，确认没有空白符和补丁格式问题。
7. 执行 `git add <相关文件>`。
8. 执行 `git commit`，提交信息必须说明业务目的。
9. 执行 `git push origin main`。
10. 如需数据库编译，在推送完成后再执行编译。
11. 编译后查询 `ALL_OBJECTS` / `ALL_ERRORS` 验证对象状态。
12. 如编译后又有文件变化，重复第 5-9 步。

### 13.5 冲突和异常处理

- 如果 `git checkout origin/main -- <相对路径>` 会覆盖本地未提交修改，必须先说明冲突文件和风险，不能直接覆盖。
- 如果 `git push origin main` 失败，必须先处理远程变更并重新完成同步、检查、提交、推送，不允许跳过 GitHub 推送直接编译数据库。
- 如果存在无法自动合并的冲突，必须暂停操作并向用户展示冲突文件和具体差异，等待用户确认解决方案后再继续。禁止自行跳过、强制覆盖或绕过无法自动合并的冲突。
- 如果数据库紧急验证确实需要临时执行，必须先得到用户明确确认，并在执行记录中说明偏离本规范的原因。

### 13.6 SQLPlus 编译字符集要求

- 在 Windows 环境使用 SQLPlus 编译包含中文注释、中文日志或中文字符串的 `.pck`、`.sql`、`.pls`、`.pks`、`.pkb` 文件前，必须先设置客户端字符集：

```powershell
$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
```

- 如果未设置正确 `NLS_LANG`，SQLPlus 可能把中文内容转成乱码，进一步破坏字符串引号或注释边界，导致 `PLS-00103`、`SP2-0734` 等伪语法错误；这类错误不能直接判断为代码逻辑问题。
- 遇到中文乱码、编译错误行号落在正常字符串附近、或错误文本出现乱码时，必须先重新设置 `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8` 后再编译验证。
- 编译完成后仍必须查询 `ALL_OBJECTS` 和 `ALL_ERRORS`，以数据库对象状态作为最终结果。
