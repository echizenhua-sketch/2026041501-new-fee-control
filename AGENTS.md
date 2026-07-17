# Oracle SQL / PL/SQL 开发规范

## 1. SQL / PL/SQL 红线

- 禁止改变原业务逻辑，禁止用简化版代码替代原业务代码。
- 每段代码必须保留必要的业务注释和技术注释。
- 优化后必须对比前后业务逻辑；如有逻辑变化，必须明确说明。
- SQL 代码统一使用大写。

## 2. 注释规范

新增或修改 Package、Procedure、Function 时，必须同时满足方法外整体注释和方法内主要逻辑注释。

### 2.1 方法外整体注释

- 必须放在对应方法定义前。
- 必填项：`Program Name`、`Author`、`Created`、`Purpose`、`Parameters`、`Return`、`Description`、`Update History`。
- 无参数或无返回值时写“无”。

```sql
/*===============================================================
  Program Name:   VALIDATE_PAYMENT_SCHEDULES
  Author      :   git用户名称
  Created     :   2026-05-01
  Purpose     :   校验付款计划信息必填字段
  Parameters  :
               in     P_SCHEDULE_REC    -- 付款计划记录
               out    X_RETURN_STATUS   -- 返回状态
               out    X_RETURN_MESG     -- 返回消息
  Return      :   无
  Description :   按表约束和 SOURCE_ID 防重口径做最小必填校验。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-05-01   git用户名称       Creation
===============================================================*/
```

### 2.2 方法内主要逻辑注释

- 贴近具体代码段，说明主要业务步骤、关键 SQL、循环、条件分支、状态回写、异常处理等。
- 格式必须是“序号 + 功能的简单描述 + 对应业务逻辑（如有）”，序号按执行顺序递增，可用 `1`、`1.1`、`1.2`、`2` 等。
- 当前修改范围内的方法内部功能注释覆盖率不得低于 50%；仅有方法外注释不算满足要求。

```sql
-- 1.1 ATTRIBUTE 列按 1-15 顺序排列，存储表的备用信息
```

## 3. 日志规范

- PL/SQL 必须记录关键信息，标准方法：`CUX_COMMON_UTL.LOG_MSG(P_MSG => :P_MSG)`。
- 必记场景：过程/函数开始和结束、关键业务节点、循环处理信息、重要变量变化、异常错误、数据库操作前后关键数据。
- 错误示例：只执行 `UPDATE` 等处理逻辑但没有任何日志。

## 4. SQL 与对象结束符

- SQL 语句必须以分号 `;` 结束。
- View、Table、Package 等数据库对象定义必须以 `/` 结束。

## 5. 模板与工具优先级

- 建表参考：`example\table\CUX_TEMPLATES.sql`。
- 建包参考：`example\pkg\CUX_UNIFIED_TEMPLATE_PKG.pck`、`example\pkg\CUX_HTML_DEMO_PKG.pck`。
- 数据库操作优先使用 MCP 工具 `mcp-server-oracle`。
- SQLPlus 命令脚本参考：`example\sqlplus\sqlplus_export_template.sql`。
- Excel 操作优先使用 MCP 工具 `excle`；数据量大时可用 Python，参考 `example\python\oracle-python-template`。
- 表查询、表关联等操作前，必须用 MCP 工具确认表和列存在，禁止凭空假设。

## 6. SQLPlus 脚本规范

- SQLPlus 脚本文件名必须包含 `_sqlplus`，文件末尾必须有 `EXIT;`。
- 所有 `.sql` 文件必须按照 `sql\README.md` 的文件夹用途说明存放到对应目录，例如 `sql\release`、`sql\precheck`、`sql\postcheck`、`sql\rollback`、`sql\test`、`sql\dev_tmp`；禁止随意放在不符合用途说明的目录。
- 如果要做上线初始化，必须按照 `compile\init.md` 的步骤执行，统一整理 `pkg`、`sql\release`、`table`、`view` 到 `compile\objectslist.cfg`、`compile\code\package` 和 `compile\code\sql`。
- 非 SQLPlus 脚本不要添加 `SET SERVEROUTPUT`、`SET TIMING`、`SET LINESIZE`、`SET PAGESIZE` 等 SQLPlus 环境设置。
- 执行文件时：SQLPlus 脚本用 SQLPlus；其它 `.sql`、`.pks`、`.pkb`、`.pck` 优先使用 Oracle MCP 的 mcp-server-oracle-env 的 `execute_batch`；仍不可用时再用执行 SQL 的工具。
- 禁止用 SQLPlus 执行非 SQLPlus 脚本。

## 7. 导出 PL/SQL 包源码

从数据库导出已有 Package / Package Body 到本地 `.pck` 时，优先用 `mcp-server-oracle` 的 `execute_sqlplus` + `DBMS_METADATA.GET_DDL`。

### 7.1 导出脚本要求

- 脚本名以 `_sqlplus.sql` 结尾，放在目标 `.pck` 同目录，SPOOL 文件生成在脚本目录。
- `PACKAGE_SPEC` / `PACKAGE_BODY` 必须分开导出；不要把 DDL 类型写成 `PACKAGE`。
- `<SCHEMA>` 必须大写，例如 `'APPS'`。
- 保留 `SQLTERMINATOR=TRUE`，方便导出结果直接编译。
- 输出 `.pck` 文件名与包名一致。

```sql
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

BEGIN
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'STORAGE', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'TABLESPACE', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SEGMENT_ATTRIBUTES', FALSE);
  DBMS_METADATA.SET_TRANSFORM_PARAM(DBMS_METADATA.SESSION_TRANSFORM, 'SQLTERMINATOR', TRUE);
END;
/

SPOOL <PACKAGE_NAME>.pck
SELECT DBMS_METADATA.GET_DDL('PACKAGE_SPEC', '<PACKAGE_NAME>', '<SCHEMA>') FROM DUAL;
SELECT DBMS_METADATA.GET_DDL('PACKAGE_BODY', '<PACKAGE_NAME>', '<SCHEMA>') FROM DUAL;
SPOOL OFF
EXIT;
```

执行方式：

```text
execute_sqlplus(script_path="<工作区绝对路径>\\export_<PACKAGE_NAME>_sqlplus.sql")
```

导出后检查：

- 文件以 `CREATE OR REPLACE PACKAGE "<SCHEMA>"."<PACKAGE_NAME>" IS` 开头；当前项目不要新增 `EDITIONABLE` 关键字。
- 中间分隔符为包规范 `END ...;` + `/` + 包体 `CREATE OR REPLACE PACKAGE BODY ...`。
- 文件以 `END <PACKAGE_NAME>;` + `/` 结尾。
- 中文注释正常显示，无乱码；如乱码，检查 `mcp-server-oracle` 的 `NLS_LANG`。
- 完整示例：`projects\2026041501-新费控系统项目\pkg\export_CUX_AP_INVOICE_MATCH_PVT_sqlplus.sql`。

## 8. 新费控项目 Git 工作流强制规范

适用仓库：`E:\soft\AIProjects\oracle-sql\projects\2026041501-新费控系统项目`
GitHub：`https://github.com/echizenhua-sketch/2026041501-new-fee-control`

本规范优先级高于一般本地修改习惯；涉及数据库编译、发布、验证前必须满足 Git 闭环。

### 8.1 修改文件前先同步 GitHub 同名文件

- 修改任何已存在文件前，必须先获取 `origin/main` 最新版本，并用 GitHub 同名文件覆盖本地文件后再改：

```powershell
git fetch origin main
git checkout origin/main -- <相对路径>
```

- 远程不存在同名文件时，必须先说明：`远程同名文件不存在，本次为新增文件`。
- 禁止基于未确认的本地旧文件修改。
- 如本地已有未提交改动，必须先 `git status --short` 识别来源；不得覆盖用户未确认的本地改动。

### 8.2 编译进数据库前先推送 GitHub

- 任何 `.pck`、`.sql`、`.pls`、`.pks`、`.pkb` 编译、执行或发布到数据库前，必须先提交并推送 GitHub。
- 标准闭环：

```powershell
git fetch origin main
git checkout origin/main -- <相对路径>
git status --short
git add <相关文件>
git commit -m "<本次变更说明>" -m "Co-authored-by: OmX <omx@oh-my-codex.dev>"
git push origin main
git status --short --branch
```

- 只有确认本地分支已同步 `origin/main` 后，才能执行 Oracle MCP 的 `execute_batch`、`execute_sqlplus`、SQLPlus 或其它会编译、执行、发布进数据库的操作。
- 编译后必须查询 `ALL_OBJECTS` / `ALL_ERRORS` 验证对象状态。
- 编译后如产生新的源码、发布脚本、README、调用示例、验证脚本或编译目录副本变更，必须再次提交并推送。
- 禁止出现“本地已编译数据库成功，但源码还没有推送到 GitHub”的状态。

### 8.3 冲突和异常

- `git checkout origin/main -- <相对路径>` 会覆盖本地未提交修改时，必须先说明冲突文件和风险。
- `git push origin main` 失败时，必须处理远程变更并重新完成同步、检查、提交、推送；禁止跳过 GitHub 推送直接编译数据库。
- 存在无法自动合并的冲突时，必须暂停并向用户展示冲突文件和具体差异，等待确认后继续；禁止自行跳过、强制覆盖或绕过。
- 数据库紧急验证确需临时执行时，必须先得到用户明确确认，并在执行记录中说明偏离原因。

### 8.4 SQLPlus 编译字符集

- Windows 使用 SQLPlus 编译包含中文注释、中文日志或中文字符串的 `.pck`、`.sql`、`.pls`、`.pks`、`.pkb` 前，必须设置：

```powershell
$env:NLS_LANG='SIMPLIFIED CHINESE_CHINA.AL32UTF8'
```

- 未设置正确 `NLS_LANG` 时，SQLPlus 可能把中文转成乱码并破坏字符串引号或注释边界，导致 `PLS-00103`、`SP2-0734` 等伪语法错误；不能直接判断为代码逻辑问题。
- 遇到中文乱码、编译错误行号落在正常字符串附近、或错误文本乱码时，必须先重新设置 `NLS_LANG=SIMPLIFIED CHINESE_CHINA.AL32UTF8` 后再编译验证。
- 编译完成后仍以 `ALL_OBJECTS` 和 `ALL_ERRORS` 作为最终结果依据。

### 8.5 `EDITIONABLE` 关键字规则

- 当前 EBS DEV/Windows SQLPlus 编译链路不使用 `EDITIONABLE` 关键字；`.pck`、`.pks`、`.pkb` 文件不要写成 `CREATE OR REPLACE EDITIONABLE PACKAGE` 或 `CREATE OR REPLACE EDITIONABLE PACKAGE BODY`。
- 新增或修改包文件时，必须使用普通形式：

```sql
CREATE OR REPLACE PACKAGE "<SCHEMA>"."<PACKAGE_NAME>" IS
...
CREATE OR REPLACE PACKAGE BODY "<SCHEMA>"."<PACKAGE_NAME>" IS
```

- 如果从数据库导出的源码自动带出 `EDITIONABLE`，提交和编译前必须先去掉该关键字。
- SQLPlus 报 `ORA-00900`，并随后出现多条 `SP2-0734`，且首个错误落在正常的 `PROCEDURE`、常量或类型声明附近时，必须先检查文件头是否误带 `EDITIONABLE`，不能直接判断为包体业务逻辑错误。

### 8.6 EBS PROD 编译必须使用 Skill

- 任何把 `.pck`、`.sql`、`.pls`、`.pks`、`.pkb` 编译、执行或发布到 EBS PROD 的操作，必须先使用 `$ebs-prod-compile` skill，并按该 skill 的 Git gate、Target gate、Precheck、执行、验证和清理流程执行。
- Skill 路径（`skills-custom` / customer skill 目录，不在默认 `~/.codex/skills`）：
  - `C:\Users\liguanghua\.codex\skills-custom\ebs-prod-compile\SKILL.md`
  - 使用前必须先读取该 `SKILL.md` 全文，再执行 PROD 编译。
  - 若当前会话 skills 列表未暴露该 skill，仍按上述绝对路径打开并遵循其流程，禁止因“列表里没有”而跳过。
- 使用 `mcp__oracle_ebs_prod` 访问 PROD 时，默认必须通过 `@to_ebs_prod_apps` DBLink 查询或执行；执行前必须确认目标为 `PROD.AULDEY.COM / PRODCDB / APPS`。
- 禁止在未确认连接上下文为 PROD 的情况下，直接使用 `mcp__oracle_ebs_prod.compile_staged_file` 编译 PROD 包；当前项目该工具可能落在 UAT 本地连接。
- PROD 编译后必须查询 `ALL_OBJECTS@to_ebs_prod_apps` 和 `ALL_ERRORS@to_ebs_prod_apps` 验证结果；如临时创建辅助对象，必须在收尾时删除并复查无残留。
