# 新费控上线初始化流程

本文档用于初始化 `compile` 发布目录，确保上线对象清单、源码归档目录和实际执行脚本保持一致。

## 1. 初始化目标

上线初始化时，必须把以下目录中的数据库对象和上线文件统一整理到 `compile` 目录：

- `pkg\`：PL/SQL Package 源码。
- `sql\release\`：正式上线 SQL / SQLPlus 脚本。
- `table\`：表、序列、表相关初始化脚本。
- `view\`：视图脚本。

整理完成后必须满足：

- `compile\objectslist.cfg` 能清晰列出本次上线涉及的对象。
- `pkg\` 下纳入上线的包源码复制到 `compile\code\package`。
- `sql\release\`、`table\`、`view\` 下纳入上线的 SQL 文件统一复制到 `compile\code\sql`。
- `compile\code\sql` 中的文件必须按上线执行顺序增加数字前缀，例如 `010_`、`020_`、`030_`。

## 2. objectslist.cfg 登记规则

### 2.1 Package 对象

`pkg\` 下纳入上线的 `.pck` 包必须在 `compile\objectslist.cfg` 中同时登记包规范和包体。

格式固定为：

```text
PACKAGE_SPECIAL APPS.<PACKAGE_NAME>
PACKAGE_BODY APPS.<PACKAGE_NAME>
```

示例：

```text
# 基础数据输出与公共工具
PACKAGE_SPECIAL APPS.CUX_ERP_2_HEC_PUB
PACKAGE_BODY APPS.CUX_ERP_2_HEC_PUB
```

对应文件处理：

- 原始包源码复制到 `compile\code\package\<PACKAGE_NAME>.pck`。
- 如该包需要随 `data` 步骤按顺序执行，另复制为 `compile\code\sql\<序号>_pkg_<PACKAGE_NAME>.pck.sql`。

### 2.2 table、sequence、view、release SQL 对象

`table\`、`view\`、`sql\release\` 下纳入上线的文件，必须按业务分组注释登记到 `compile\objectslist.cfg`。

注释分组格式：

```text
# <对象分组说明>
```

对象登记格式：

```text
TABLE <SCHEMA>.<TABLE_NAME>
SEQUENCE <SCHEMA>.<SEQUENCE_NAME>
VIEW <SCHEMA>.<VIEW_NAME>
```

示例：

```text
# 基础日志对象
#TABLE CUX.CUX_ERP_2_HEC_LOG
#SEQUENCE CUX.CUX_ERP_2_HEC_LOG_S
```

```text
# 运维监控视图
#VIEW APPS.CUX_HEC_DOC_PROCESS_MON_V
#VIEW APPS.CUX_HEC_PAY_SCHED_RISK_V
#VIEW APPS.CUX_HEC_PROCESS_ALERT_V
```

对应文件处理：

- `table\*.sql` 复制到 `compile\code\sql\<序号>_table_<对象名>.sql`。
- `view\*.sql` 复制到 `compile\code\sql\<序号>_view_<对象名>.sql`。
- `sql\release\*.sql` 复制到 `compile\code\sql\<序号>_release_<原文件名>`。
- 不允许把 `sql\test`、`sql\dev_tmp`、`sql\precheck`、`sql\postcheck`、`sql\rollback` 的脚本混入生产上线执行目录；如确需纳入，必须先调整到 `sql\release` 并经过评审。

## 3. 文件归位规则

### 3.1 compile\code\package

只存放包源码归档文件：

```text
compile\code\package\<PACKAGE_NAME>.pck
```

这些文件用于源码归档和人工核对，不作为 `data` 步骤的主要执行入口。

### 3.2 compile\code\sql

统一存放本次正式上线要执行的 SQL 文件：

```text
compile\code\sql\<序号>_<类型>_<对象或脚本名>.sql
```

常用命名示例：

```text
010_table_CUX_ERP_2_HEC_LOG.sql
020_pkg_CUX_ERP_2_HEC_PUB.pck.sql
030_view_CUX_VENDOR_CONTACT_V.sql
050_release_alter_cux_reimb_invoice_source_fields_sqlplus.sql
```

`compile\code\sql` 的内容必须能和 `compile\objectslist.cfg` 的对象分组互相对应，避免对象清单列了但没有执行文件，或执行文件存在但对象清单没有记录。

## 4. 初始化步骤

1. 清点来源目录：
   - `pkg\`
   - `sql\release\`
   - `table\`
   - `view\`
2. 按业务分组更新 `compile\objectslist.cfg`。
3. 将 `pkg\` 下纳入上线的 `.pck` 复制到 `compile\code\package`。
4. 将需要按顺序执行的包、表、视图、release 脚本复制到 `compile\code\sql`，并增加执行序号。
5. 检查 `compile\install.cfg`：
   - `data.SourceDir` 必须为 `code/sql`。
   - `data.Filter` 必须能匹配 `.sql`。
   - 如果 SQLPlus 脚本包含 `EXIT;`，`data.SqlInBatch` 必须保持 `N`。
6. 对照 `compile\objectslist.cfg` 和 `compile\code\sql`，确认对象清单、执行脚本、执行顺序一致。

## 5. 上线前检查

提交发布包前必须检查：

- `compile\objectslist.cfg` 中 Package 均同时包含 `PACKAGE_SPECIAL` 和 `PACKAGE_BODY`。
- `compile\objectslist.cfg` 中表、序列、视图均有明确业务分组注释。
- `compile\code\package` 中存在对应 `.pck` 源码归档。
- `compile\code\sql` 中存在所有正式上线执行脚本，且文件名前缀顺序符合实际依赖。
- `compile\code\sql` 中没有测试、临时、回滚、预检查、后检查脚本误入生产执行目录。
- SQLPlus 脚本文件名包含 `_sqlplus.sql`，文件末尾包含 `EXIT;`。
