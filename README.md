# 新费控系统项目上线与开发说明

本文档用于说明 `projects/2026041501-新费控系统项目` 目录下对象的上线范围、执行顺序、依赖关系、验证 SQL、风险点，以及各 `.pck` 包中的主要方法用途。

适用范围：

- ERP 基础档案数据同步给 HEC。
- HEC 应付发票、预付款发票、发票核销信息、付款计划信息回写 ERP 中间表。
- 本目录下 `table/`、`view/`、`pkg/`、`sql/`、`doc/` 交付对象的上线和验证。

不适用范围：

- 本文档不替代上线前的数据库现场核验。
- 本文档不直接说明外部 HEC 系统的接口配置。
- 本文档不建议在未核对目标环境数据状态的情况下重复执行历史清理脚本。

## 一、上线结论

完整上线主线如下：

```text
日志表对象
  -> 公共工具包
  -> 供应商联系人视图
  -> 基础数据同步包
  -> 按需历史重复数据清理
  -> 单据来源字段和唯一索引脚本
  -> HEC 单据接收包
  -> 上线后对象、字段、索引、重复数据和接口冒烟验证
```

关键结论：

| 项目 | 结论 |
| --- | --- |
| 必须先建日志表 | `CUX_ERP_2_HEC_PUB.pck` 依赖 `CUX.CUX_ERP_2_HEC_LOG` 和序列 |
| 必须先建联系人视图 | `CUX_DATABASE_HEC_PKG_V2.GET_VENDOR_INFO` 依赖 `APPS.CUX_VENDOR_CONTACT_V` |
| 历史重复清理脚本 | 只在目标环境确实存在 2014/2016 年历史重复数据时按需执行 |
| 应付发票防重口径 | 头表 `SOURCE + SOURCE_ID`，行表 `SOURCE_LINE_ID` |
| 预付款发票防重口径 | 头表 `SOURCE + SOURCE_ID`，行表 `SOURCE_LINE_ID` |
| 发票核销防重口径 | `SOURCE_ID` |
| 付款计划防重口径 | `SOURCE_ID` |
| 入站事务处理 | `CUX_DOC_HEC_PCK` 四个入口均为自治事务，成功提交、失败回滚 |
| 入站日期格式 | 仅支持 `YYYY-MM-DD` 或 `YYYY-MM-DD HH24:MI:SS` 严格格式 |
| 付款计划长单号 | `RECEIVE_PAYMENT_SCHEDULES` 已支持 `EXPENSE_DOC_NUM` 长度到 200 字符级别 |
| 编译后验收 | 必须查询 `ALL_OBJECTS` 和 `ALL_ERRORS`，不能只看编译命令返回 |

## 二、项目目录

```text
doc/
  CUX_DOC_HEC_PCK_RECEIVE_DOC_请求参数说明.xlsx
  CUX_DOC_HEC_PCK_RECEIVE_PREPAY_INVOICE_请求参数说明.xlsx

pkg/
  CUX_ERP_2_HEC_PUB.pck
  CUX_DATABASE_HEC_PKG_V2.pck
  CUX_DOC_HEC_PCK.pck
  CUX_DATABASE_HEC_PKG_v2_调用示例.sql
  CUX_DOC_HEC_PCK_调用示例.sql

sql/
  cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql
  alter_cux_reimb_invoice_source_fields_sqlplus.sql
  alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql
  alter_cux_checks_request_source_fields_sqlplus.sql
  alter_cux_erp_prepay_num_apply_source_id_sqlplus.sql
  alter_cux_payment_schedules_source_id_sqlplus.sql

table/
  CUX_ERP_2_HEC_LOG.sql

view/
  CUX_VENDOR_CONTACT_V.sql
```

## 三、上线对象清单

| 顺序 | 文件 | 类型 | 是否必须 | 说明 |
| --- | --- | --- | --- | --- |
| 1 | `table/CUX_ERP_2_HEC_LOG.sql` | 表、主键、索引、序列、同义词 | 是 | ERP 对接 HEC 的接口日志基础对象 |
| 2 | `pkg/CUX_ERP_2_HEC_PUB.pck` | Package | 是 | 公共工具包，负责日志、HTTP、变量校验和接口 URL 获取 |
| 3 | `view/CUX_VENDOR_CONTACT_V.sql` | View | 是 | 供应商联系人视图，被 `GET_VENDOR_INFO` 使用 |
| 4 | `pkg/CUX_DATABASE_HEC_PKG_V2.pck` | Package | 是 | ERP 基础档案数据输出给 HEC |
| 5 | `sql/cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql` | SQL*Plus 脚本 | 按需 | 清理 2014/2016 年应付发票历史重复数据 |
| 6 | `sql/alter_cux_reimb_invoice_source_fields_sqlplus.sql` | SQL*Plus 脚本 | 是 | 应付发票来源字段和唯一索引 |
| 7 | `sql/alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql` | SQL*Plus 脚本 | 是 | 应付发票接收期间、采购订单号和物料编码字段 |
| 8 | `sql/alter_cux_checks_request_source_fields_sqlplus.sql` | SQL*Plus 脚本 | 是 | 预付款发票来源字段和唯一索引 |
| 9 | `sql/alter_cux_erp_prepay_num_apply_source_id_sqlplus.sql` | SQL*Plus 脚本 | 是 | 发票核销来源字段和唯一索引 |
| 10 | `sql/alter_cux_payment_schedules_source_id_sqlplus.sql` | SQL*Plus 脚本 | 是 | 付款计划来源字段和唯一索引 |
| 11 | `table/CUX_ERP_PREPAY_NUM_UPAPPLY.sql` | 表、索引、序列 | 是 | 预付款取消核销接口中间表，`CUX_DOC_HEC_PCK` 依赖 |
| 12 | `table/CUX_HEC_GL_INTERFACE.sql` | 表、索引、序列、同义词 | 是 | 总账日记账接口中间表，`CUX_DOC_HEC_PCK.RECEIVE_GL_INTERFACE` 依赖 |
| 13 | `pkg/CUX_DOC_HEC_PCK.pck` | Package | 是 | HEC 单据接收包，写入 ERP 中间表 |

辅助文件：

| 文件 | 用途 |
| --- | --- |
| `pkg/CUX_DATABASE_HEC_PKG_v2_调用示例.sql` | 基础数据同步包调用示例，用于联调或验证 |
| `pkg/CUX_DOC_HEC_PCK_调用示例.sql` | HEC 单据接收包调用示例，覆盖四个入站入口 |
| `doc/CUX_DOC_HEC_PCK_RECEIVE_DOC_请求参数说明.xlsx` | 应付发票接收接口请求参数说明 |
| `doc/CUX_DOC_HEC_PCK_RECEIVE_PREPAY_INVOICE_请求参数说明.xlsx` | 预付款发票接收接口请求参数说明 |

## 四、上线前检查

执行前必须确认：

1. 上线数据库环境、schema、权限正确。
2. `APPS`、`CUX`、`EMSTOERP` schema 可访问。
3. 目标环境需要先备份关键对象和数据。
4. 所有 SQL*Plus 脚本执行前，应确认脚本中的目标对象、字段、索引和备份表状态。
5. 所有 `.pck` 包编译后，应通过 `ALL_OBJECTS` 和 `ALL_ERRORS` 复核。

基础依赖对象：

| 对象 | 用途 |
| --- | --- |
| `CUX_REQUEST_RES_TBL` | 接口统一返回集合类型 |
| `CUX_REQUEST_RES_TYPE` | 接口统一返回对象类型 |
| `CUX_COMMON_UTL` | 日志输出和公共工具 |
| `FND_API` | EBS API 状态常量 |
| `FND_GLOBAL` | EBS 用户和职责上下文 |
| `FND_PROFILE` | EBS Profile 获取 |
| `JSON` / `JSON_LIST` / `JSON_EXT` | JSON 解析和处理 |
| `HZ_PARTIES` | TCA 主体信息 |
| `HZ_RELATIONSHIPS` | TCA 关系信息 |
| `HZ_PARTY_USG_ASSIGNMENTS` | TCA 主体用途 |
| `HZ_CONTACT_POINTS` | 联系方式 |
| `FND_USER` | EBS 用户 |
| `FND_MESSAGE` | EBS 消息 |
| `EMSTOERP.CUX_REIMB_INVOICE_H` | 应付发票头中间表 |
| `EMSTOERP.CUX_REIMB_INVOICE_L` | 应付发票行中间表 |
| `EMSTOERP.CUX_REIMB_INVOICE_H_S` | 应付发票头序列 |
| `EMSTOERP.CUX_REIMB_INVOICE_L_S` | 应付发票行序列 |
| `EMSTOERP.CUX_CHECKS_REQUEST_H` | 预付款发票头中间表 |
| `EMSTOERP.CUX_CHECKS_REQUEST_L` | 预付款发票行中间表 |
| `EMSTOERP.CUX_CHECKS_REQUEST_H_S` | 预付款发票头序列 |
| `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY` | 发票核销中间表 |
| `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_S` | 发票核销序列 |
| `EMSTOERP.CUX_PAYMENT_SCHEDULES` | 付款计划中间表 |
| `EMSTOERP.CUX_PAYMENT_SCHEDULES_S` | 付款计划序列 |

建议备份对象：

- `EMSTOERP.CUX_REIMB_INVOICE_H`
- `EMSTOERP.CUX_REIMB_INVOICE_L`
- `EMSTOERP.CUX_CHECKS_REQUEST_H`
- `EMSTOERP.CUX_CHECKS_REQUEST_L`
- `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY`
- `EMSTOERP.CUX_PAYMENT_SCHEDULES`
- `CUX.CUX_ERP_2_HEC_LOG`

## 五、推荐上线顺序

推荐完整顺序：

```text
1. table/CUX_ERP_2_HEC_LOG.sql
2. pkg/CUX_ERP_2_HEC_PUB.pck
3. view/CUX_VENDOR_CONTACT_V.sql
4. pkg/CUX_DATABASE_HEC_PKG_V2.pck
5. sql/cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql    -- 按需执行
6. sql/alter_cux_reimb_invoice_source_fields_sqlplus.sql
7. sql/alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql
8. sql/alter_cux_checks_request_source_fields_sqlplus.sql
9. sql/alter_cux_erp_prepay_num_apply_source_id_sqlplus.sql
10. sql/alter_cux_payment_schedules_source_id_sqlplus.sql
11. table/CUX_ERP_PREPAY_NUM_UPAPPLY.sql
12. table/CUX_HEC_GL_INTERFACE.sql
13. pkg/CUX_DOC_HEC_PCK.pck
```

执行工具建议：

- 普通 SQL、查询和对象验证优先使用 Oracle MCP。
- `.pck` 包推荐使用 Oracle MCP `execute_batch` 或同等批量编译工具。
- 文件名带 `_sqlplus` 的脚本按 SQL*Plus 脚本处理，脚本结尾应包含 `EXIT;`。
- 如果改用 SQL*Plus 手工编译 `.pck`，必须确认 package specification 和 package body 之间使用 `/` 正确分隔。

如果目标环境是全新环境且没有 2014/2016 历史重复数据，可跳过第 5 步。

如果目标环境已经执行过历史清理脚本，不能直接重复执行第 5 步，应先核查备份表和当前重复数据。

## 六、上线步骤说明

### 1. 日志表对象

执行：

```text
table/CUX_ERP_2_HEC_LOG.sql
```

该脚本创建：

| 对象 | 类型 | 用途 |
| --- | --- | --- |
| `CUX.CUX_ERP_2_HEC_LOG` | 表 | ERP 对接 HEC 的接口日志表，保存请求、返回、状态、错误信息和处理追踪字段 |
| `CUX.CUX_ERP_2_HEC_LOG_PK` | 主键 | `LOG_ID` 主键 |
| `CUX.CUX_ERP_2_HEC_LOG_N1` | 索引 | 按 `SOURCE_REFERENCE` 查询日志 |
| `CUX.CUX_ERP_2_HEC_LOG_S` | 序列 | 日志表主键序列 |
| `APPS.CUX_ERP_2_HEC_LOG` | 同义词 | APPS 下访问日志表 |
| `APPS.CUX_ERP_2_HEC_LOG_S` | 同义词 | APPS 下访问日志序列 |

### 2. 公共工具包

编译：

```text
pkg/CUX_ERP_2_HEC_PUB.pck
```

该包依赖 `CUX_ERP_2_HEC_LOG` 表和序列，基础数据同步包会调用该包写接口日志。

### 3. 供应商联系人视图

执行：

```text
view/CUX_VENDOR_CONTACT_V.sql
```

该脚本创建：

| 对象 | 类型 | 用途 |
| --- | --- | --- |
| `APPS.CUX_VENDOR_CONTACT_V` | 视图 | 基于 TCA 关系、联系人电话、邮箱、传真和用户账号信息生成供应商联系人数据 |

该视图被 `CUX_DATABASE_HEC_PKG_V2.GET_VENDOR_INFO` 使用，应在编译 `CUX_DATABASE_HEC_PKG_V2.pck` 前创建或刷新。

### 4. 基础数据同步包

编译：

```text
pkg/CUX_DATABASE_HEC_PKG_V2.pck
```

该包负责 ERP 基础档案数据输出给 HEC，并调用 `CUX_ERP_2_HEC_PUB` 写接口日志。

### 5. 历史重复数据清理脚本

按需执行：

```text
sql/cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql
```

该脚本用于清理 `EMSTOERP.CUX_REIMB_INVOICE_H` 中 2014/2016 年的历史重复数据。

重复判断口径：

```text
INVOICE_NUM + INVOICE_TYPE_LOOKUP_CODE + ORG_ID + TO_CHAR(GL_DATE,'YYYY-MM')
```

脚本逻辑：

1. 统计 2014/2016 年重复组合。
2. 备份待删除头记录到 `CUX_RINVH_DUP_BAK_20260430`。
3. 备份待删除行记录到 `CUX_RINVL_DUP_BAK_20260430`。
4. 先删除行表，再删除头表。
5. 删除后复核重复组合和孤儿行。

执行限制：

- 该脚本是历史数据治理脚本，不是每次上线都必须重复执行。
- 如果目标环境已清理过，重复执行前必须确认备份表是否已存在、预期删除数量是否仍一致。
- 当前最终唯一索引口径已经调整为 `SOURCE + SOURCE_ID`，因此即使执行该历史清理脚本，后续仍应执行 `alter_cux_reimb_invoice_source_fields_sqlplus.sql`，以最终索引脚本为准。

### 6. 应付发票来源字段和唯一索引脚本

执行：

```text
sql/alter_cux_reimb_invoice_source_fields_sqlplus.sql
```

该脚本用于：

| 目标表 | 字段/索引 | 用途 |
| --- | --- | --- |
| `EMSTOERP.CUX_REIMB_INVOICE_H` | `SOURCE_ID VARCHAR2(50) NOT NULL` | HEC/来源系统头 ID，历史数据按原接口主键口径回填 |
| `EMSTOERP.CUX_REIMB_INVOICE_L` | `SOURCE_LINE_ID VARCHAR2(50) NOT NULL` | HEC/来源系统行 ID，历史数据按原接口主键口径回填 |
| `EMSTOERP.CUX_REIMB_INVOICE_H_U1` | 唯一索引 `(SOURCE, SOURCE_ID)` | 头表按来源系统和来源头 ID 防重复 |
| `EMSTOERP.CUX_REIMB_INVOICE_L_U1` | 唯一索引 `(SOURCE_LINE_ID)` | 行表按来源行 ID 防重复 |

当前防重口径：

```text
头表：SOURCE + SOURCE_ID
行表：SOURCE_LINE_ID
```

`PROXY_USER` 不再参与唯一性判断，接口按入参 `PROXY_USER` 写入。

### 7. 应付发票接收期间和采购字段脚本

执行：

```text
sql/alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql
```

该脚本用于：

| 目标表 | 字段 | 用途 |
| --- | --- | --- |
| `EMSTOERP.CUX_REIMB_INVOICE_H` | `RECEIVE_START_DATE DATE` | HEC 应付发票接收开始日期，接口字段 `RECEIVE_START_DATE` |
| `EMSTOERP.CUX_REIMB_INVOICE_H` | `RECEIVE_END_DATE DATE` | HEC 应付发票接收结束日期，接口字段 `RECEIVE_END_DATE` |
| `EMSTOERP.CUX_REIMB_INVOICE_L` | `PO_NUMBER VARCHAR2(250)` | 应付发票行采购订单号，接口字段 `LINE[].PO_NUMBER` |
| `EMSTOERP.CUX_REIMB_INVOICE_L` | `ITEM_CODE VARCHAR2(250)` | 应付发票行物料编码，接口字段 `LINE[].ITEM_CODE` |

该脚本只补充字段和字段注释，不改变防重索引、不回填历史数据，也不把新增字段设为必填。

`CUX_DOC_HEC_PCK.RECEIVE_REIMB_INVOICE` 会按入参读取这些字段：头表日期字段使用统一 `GET_DATE_VALUE`，支持 `YYYY-MM-DD` 或 `YYYY-MM-DD HH24:MI:SS`；行表采购订单号和物料编码按字符串写入。

### 8. 预付款发票来源字段和唯一索引脚本

执行：

```text
sql/alter_cux_checks_request_source_fields_sqlplus.sql
```

该脚本用于：

| 目标表 | 字段/索引 | 用途 |
| --- | --- | --- |
| `EMSTOERP.CUX_CHECKS_REQUEST_H` | `SOURCE VARCHAR2(30)` | 来源系统编码，新接口由入参传入，未传时包内默认 `N_HEC` |
| `EMSTOERP.CUX_CHECKS_REQUEST_H` | `SOURCE_ID VARCHAR2(50)` | HEC/来源系统头 ID，新接口必填，历史数据不回填 |
| `EMSTOERP.CUX_CHECKS_REQUEST_L` | `SOURCE_LINE_ID VARCHAR2(50)` | HEC/来源系统行 ID，新接口必填，历史数据不回填 |
| `EMSTOERP.CUX_CHECKS_REQUEST_H_U1` | 唯一索引 `(SOURCE, SOURCE_ID)` | 头表按来源系统和来源头 ID 防重复 |
| `EMSTOERP.CUX_CHECKS_REQUEST_L_U1` | 唯一索引 `(SOURCE_LINE_ID)` | 行表按来源行 ID 防重复 |

该脚本不处理历史数据，不做回填，也不把新增字段强制修改为 `NOT NULL`；新数据必填由 `CUX_DOC_HEC_PCK.RECEIVE_PREPAY_INVOICE` 校验保证。

当前防重口径：

```text
头表：SOURCE + SOURCE_ID
行表：SOURCE_LINE_ID
```

### 9. 发票核销信息来源字段和唯一索引脚本

执行：

```text
sql/alter_cux_erp_prepay_num_apply_source_id_sqlplus.sql
```

该脚本用于：

| 目标表 | 字段/索引 | 用途 |
| --- | --- | --- |
| `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY` | `SOURCE VARCHAR2(30)` | 来源系统编码，新接口默认 `N_HEC`，历史数据不回填 |
| `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY` | `SOURCE_ID VARCHAR2(50)` | 来源系统核销记录 ID，新接口必填，历史数据不回填 |
| `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_U2` | 唯一索引 `(SOURCE_ID)` | 发票核销信息按来源 ID 防重复 |

该脚本不处理历史数据，不做回填，也不把新增字段强制修改为 `NOT NULL`；新数据必填由 `CUX_DOC_HEC_PCK.RECEIVE_PREPAY_NUM_APPLY` 校验保证。

当前防重口径：

```text
SOURCE_ID
```

### 10. 付款计划信息来源字段和唯一索引脚本

执行：

```text
sql/alter_cux_payment_schedules_source_id_sqlplus.sql
```

该脚本用于：

| 目标表 | 字段/索引 | 用途 |
| --- | --- | --- |
| `EMSTOERP.CUX_PAYMENT_SCHEDULES` | `SOURCE_ID VARCHAR2(50)` | 来源系统付款计划记录 ID，新接口必填，历史数据不回填 |
| `EMSTOERP.CUX_PAYMENT_SCHEDULES_U2` | 唯一索引 `(SOURCE_ID)` | 付款计划信息按来源 ID 防重复 |

该脚本不处理历史数据，不做回填，也不把新增字段强制修改为 `NOT NULL`；新数据必填由 `CUX_DOC_HEC_PCK.RECEIVE_PAYMENT_SCHEDULES` 校验保证。

当前防重口径：

```text
SOURCE_ID
```

### 11. HEC 单据接收包

编译：

```text
pkg/CUX_DOC_HEC_PCK.pck
```

该包负责接收 HEC 推送的应付发票、预付款发票、发票核销信息和付款计划信息 JSON 报文，并写入 ERP 中间表。

依赖对象：

- `EMSTOERP.CUX_REIMB_INVOICE_H`
- `EMSTOERP.CUX_REIMB_INVOICE_L`
- `EMSTOERP.CUX_REIMB_INVOICE_H_S`
- `EMSTOERP.CUX_REIMB_INVOICE_L_S`
- `EMSTOERP.CUX_CHECKS_REQUEST_H`
- `EMSTOERP.CUX_CHECKS_REQUEST_L`
- `EMSTOERP.CUX_CHECKS_REQUEST_H_S`
- `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY`
- `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_S`
- `EMSTOERP.CUX_PAYMENT_SCHEDULES`
- `EMSTOERP.CUX_PAYMENT_SCHEDULES_S`
- `CUX_COMMON_UTL`
- `JSON` / `JSON_LIST` / `JSON_EXT`
- `CUX_REQUEST_RES_TBL` / `CUX_REQUEST_RES_TYPE`

## 七、包对象方法说明

### 1. `CUX_ERP_2_HEC_PUB`

文件：

```text
pkg/CUX_ERP_2_HEC_PUB.pck
```

用途：ERP 对接 HEC 的公共工具包，主要负责日志写入、HTTP POST 调用、变量校验和接口 URL 获取。

公开方法：

| 方法 | 类型 | 用途 |
| --- | --- | --- |
| `PUT_LOG(P_LOG)` | Procedure | 输出调试日志，内部使用 `FND_FILE.PUT_LINE` |
| `INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG, P_OPERATE_CODE)` | Procedure | 插入或更新 `CUX_ERP_2_HEC_LOG` 日志表；`P_OPERATE_CODE='INSERT'` 时取序列插入，`'UPDATE'` 时更新返回信息和状态 |
| `SEND_HTTP_POST(P_REQURL, P_JSON_PARAMS, X_RETURN_STATUS, X_RETURN_MSG)` | Procedure | 发送 JSON CLOB 格式 HTTP POST 请求 |
| `SEND_HTTP_POST1(P_REQURL, P_VARCHAR2_PARAMS, X_RETURN_STATUS, X_RETURN_MSG)` | Procedure | 发送 VARCHAR2 参数格式 HTTP POST 请求 |
| `SEND_HTTP_POST2(P_REQURL, P_JSON_PARAMS, X_RETURN_STATUS, X_RETURN_MSG)` | Procedure | 发送 CLOB JSON 请求，使用 `DBMS_LOB.GETLENGTH` 计算长度 |
| `SEND_HTTP_POST3(P_REQURL, P_JSON_PARAMS, X_RETURN_STATUS, X_RETURN_MSG)` | Procedure | 发送大 CLOB JSON 请求，按 raw 分段写入请求体 |
| `SEND_HTTP_POST4(P_REQURL, P_JSON_PARAMS, X_RETURN_STATUS, X_RETURN_MSG)` | Procedure | 发送 HTTP POST 请求，使用另一套 UTF8/content-type 处理方式 |
| `VALIDATE_VAR(P_VAR, P_VAR_TYPE)` | Function | 按类型校验字符串变量，返回校验结果 |
| `GET_HTTP_URL(P_FUNC_NAME)` | Function | 根据功能名获取中台/HEC 回调接口地址 |

### 2. `CUX_DATABASE_HEC_PKG_V2`

文件：

```text
pkg/CUX_DATABASE_HEC_PKG_V2.pck
```

用途：ERP 基础数据输出给 HEC。所有业务查询方法统一入参为 `P_REQUEST_DATA CLOB`，返回 `CUX_REQUEST_RES_TBL`。请求报文中通常包含 `P_OPERATE_DATE`，用于增量查询。该包的 `GET_VENDOR_INFO` 会使用 `APPS.CUX_VENDOR_CONTACT_V` 读取供应商联系人信息。

公开方法：

| 方法 | 类型 | 用途 |
| --- | --- | --- |
| `REPLACE_LINE_FEED(P_VARCHAR)` | Function | 去掉返回文本中的回车换行，避免日志和返回报文多行展示 |
| `GET_ENABLED_FLAG(P_START_DATE, P_END_DATE)` | Function | 根据开始日期、结束日期判断档案是否启用，返回 `Y` / `N` |
| `GET_COST_CENTER(P_REQUEST_DATA)` | Function | 查询成本中心档案，按最近更新时间增量返回 JSON |
| `GET_BACKUP_SEGMENT(P_REQUEST_DATA)` | Function | 查询备用段档案，按最近更新时间增量返回 JSON |
| `GET_PRODUCT_LINE(P_REQUEST_DATA)` | Function | 查询产品线档案，按最近更新时间增量返回 JSON |
| `GET_VENDOR_INFO(P_REQUEST_DATA)` | Function | 查询供应商主信息和银行账户信息，返回供应商 JSON，银行账户为嵌套数组 |
| `GET_VENDOR_SITE_INFO(P_REQUEST_DATA)` | Function | 查询供应商地点层信息，包含供应商地点、组织、科目组合等信息，支持按增量日期及可选 `vendorId`（精确）、`vendorNumber`（精确）、`address`（模糊）过滤 |
| `GET_COMPANY_INFO(P_REQUEST_DATA)` | Function | 查询公司信息，包含公司编码、法人、币种、地址、启用状态等 |
| `GET_RATE_INFO(P_REQUEST_DATA)` | Function | 查询企业汇率信息，返回币种、汇率、汇率日期和账套信息 |
| `GET_ACCOUNT_INFO(P_REQUEST_DATA)` | Function | 查询科目信息，返回科目编码、名称、类型、余额方向、辅助核算、启用状态等 |
| `GET_BAL_JE_LINES(P_REQUEST_DATA)` | Function | 获取并增量推送总账日记账明细行 |
| `GET_AP_PERIOD_INFO(P_REQUEST_DATA)` | Function | 查询各公司 AP 应付与 GL 总账期间开关状态、模块编码（`moduleCode`）、更新人及更新日期，按增量日期及可选公司/期间/模块返回 JSON |

主要私有处理链路：

| 方法 | 用途 |
| --- | --- |
| `GET_OPERATE_DATE` | 从请求 JSON 读取 `P_OPERATE_DATE`，缺省时使用 `1990-01-01` |
| `ESCAPE_JSON_TEXT` / `JSON_STRING_OR_NULL` | 手工拼接 JSON 时处理转义、空值和 `null` 输出 |
| `INIT_LOG_REC` | 初始化并插入接口日志 |
| `HANDLE_SUCCESS` | 成功时更新日志并组装标准返回结构 |
| `HANDLE_EXCEPTION` | 异常时更新日志并组装标准错误返回结构 |
| `APPEND_BUFFER` | 分批写入 CLOB，减少高频 LOB 写入 |
| `BUILD_ARCHIVE_JSON_BY_TEMPLATE` | 按模板拼装通用档案 JSON 片段 |

### 3. `CUX_DOC_HEC_PCK`

文件：

```text
pkg/CUX_DOC_HEC_PCK.pck
```

用途：接收 HEC 单据写入 ERP 中间表。当前包提供四个独立入口：应付发票接收、预付款发票接收、发票核销信息接收、付款计划信息接收。

对外接收字段以 `doc` 目录下的请求参数说明 Excel 和 `pkg/CUX_DOC_HEC_PCK_调用示例.sql` 为准；系统内部主键和审计字段由程序自动生成或写入，不作为请求参数。

当前包级处理规则：

| 规则 | 当前实现 |
| --- | --- |
| 事务控制 | 四个公开入口均使用 `PRAGMA AUTONOMOUS_TRANSACTION`；成功时 `COMMIT`，失败时 `ROLLBACK` |
| 返回结构 | 统一返回 `CUX_REQUEST_RES_TBL`，第 1 条为 `RETURN_STATUS` 和清理换行后的 `RETURN_DATA` |
| 空报文 | `P_REQUEST_DATA IS NULL` 时直接返回错误，不进入 JSON 解析 |
| JSON 校验 | 请求报文必须能构造为合法 `JSON` 对象，否则返回“请求报文不是合法的JSON对象” |
| 日期格式 | `GET_DATE_VALUE` 仅支持 `YYYY-MM-DD` 或 `YYYY-MM-DD HH24:MI:SS`，内部使用 `FX` 严格匹配 |
| 状态默认值 | 多数入口的 `INT_STATUS` 未传时默认 `N` |
| 来源默认值 | 应付发票和预付款发票的 `SOURCE` 未传时使用包内默认来源 `N_HEC` |
| 防重策略 | 保存前先按当前业务口径 `EXISTS/COUNT` 校验，插入时再通过唯一索引和 `DUP_VAL_ON_INDEX` 兜底 |
| 行写入 | 应付发票行、预付款发票行使用 `FORALL ... SAVE EXCEPTIONS` 批量写入，并汇总行级异常 |
| 单表批量接收 | 发票核销和付款计划推荐使用根字段 `DATA` 数组一次传多条记录；未传 `DATA` 时兼容原单对象报文；写入阶段使用 `FORALL ... SAVE EXCEPTIONS` 批量绑定，唯一索引冲突会返回原始行号和 `SOURCE_ID` |

公开方法：

| 方法 | 类型 | 用途 |
| --- | --- | --- |
| `RECEIVE_REIMB_INVOICE(P_REQUEST_DATA)` | Function | 接收 HEC 应付发票 JSON 报文，解析头行、校验必填和一致性，写入 `CUX_REIMB_INVOICE_H`、`CUX_REIMB_INVOICE_L` |
| `RECEIVE_PREPAY_INVOICE(P_REQUEST_DATA)` | Function | 接收 HEC 预付款发票 JSON 报文，解析头行、校验必填和一致性，写入 `CUX_CHECKS_REQUEST_H`、`CUX_CHECKS_REQUEST_L` |
| `RECEIVE_PREPAY_NUM_APPLY(P_REQUEST_DATA)` | Function | 接收 HEC 发票核销信息 JSON 报文，支持 `DATA` 数组多行接收，校验必填和 `SOURCE_ID` 防重，写入 `CUX_ERP_PREPAY_NUM_APPLY`，`SOURCE` 默认 `N_HEC` |
| `RECEIVE_PAYMENT_SCHEDULES(P_REQUEST_DATA)` | Function | 接收 HEC 付款计划信息 JSON 报文，支持 `DATA` 数组多行接收，校验必填和 `SOURCE_ID` 防重，写入 `CUX_PAYMENT_SCHEDULES` |

应付发票处理链路：

| 方法 | 用途 |
| --- | --- |
| `PARSE_REIMB_INVOICE_HEADER` | 解析应付发票头 JSON，头表内部主键由系统序列生成；`SOURCE_ID` 和 `PROXY_USER` 按入参读取；`SOURCE` 未传时取默认值；`RECEIVE_START_DATE`、`RECEIVE_END_DATE` 按日期字段读取 |
| `PARSE_REIMB_INVOICE_LINE` | 解析应付发票行 JSON，行内部主键由系统序列生成并自动关联头记录；`SOURCE_LINE_ID` 为必填；`PO_NUMBER`、`ITEM_CODE` 按字符串字段读取 |
| `VALIDATE_REIMB_INVOICE_HEADER` | 校验应付发票头对外必填字段：`SOURCE_ID`、`INVOICE_NUM`、`INVOICE_TYPE_LOOKUP_CODE`、`ORG_ID`、`INVOICE_DATE`、`GL_DATE`、`ENTERED_AMOUNT`、`ENTERED_CURRENCY_CODE`、`DESCRIPTION`、`PROXY_USER`、`INT_STATUS`；`ATTRIBUTE12=0` 员工场景要求 `VENDOR_NUM` 传员工编号，`ATTRIBUTE12=1` 供应商场景要求 `VENDOR_NUM` 传供应商编码 |
| `VALIDATE_REIMB_INVOICE_LINE` | 校验应付发票行对外必填字段：`SOURCE_LINE_ID`、`ENTERED_AMOUNT`、`SEGMENT1` 至 `SEGMENT7` |
| `SAVE_REIMB_INVOICE_DOC` | 应付发票保存主流程：校验 JSON、解析头、解析 `LINE` 数组、校验行、校验头行金额一致性、按 `SOURCE + SOURCE_ID` 防重、插入头表，并用 `FORALL SAVE EXCEPTIONS` 批量插入行表 |

预付款发票处理链路：

| 方法 | 用途 |
| --- | --- |
| `PARSE_PREPAY_INVOICE_HEADER` | 解析预付款发票头 JSON，头表内部主键由系统序列生成；`SOURCE_ID` 按入参读取；`SOURCE` 未传时取默认值 |
| `PARSE_PREPAY_INVOICE_LINE` | 解析预付款发票行 JSON，自动关联头表内部主键；`SOURCE_LINE_ID` 为必填 |
| `VALIDATE_PREPAY_INVOICE_HEADER` | 校验预付款发票头对外必填字段：`SOURCE`、`SOURCE_ID`、`CHECK_REQUEST_NUMBER`、`AMOUNT`、`CURRENCY_CODE`、`CHECK_DATE`、`ORG_ID`、`PROXY_USER`、`EMS_CHECK_ID`、`EMS_CHECK_NUM`、`INT_STATUS` |
| `VALIDATE_PREPAY_INVOICE_LINE` | 校验预付款发票行对外必填字段：`SOURCE_LINE_ID`、`INVOICE_NUM`、`AMOUNT`、`PAYMENT_AMOUNT`、`ORG_ID` |
| `SAVE_PREPAY_INVOICE_DOC` | 预付款发票保存主流程：校验 JSON、解析头、解析 `LINE` 数组、校验行、校验金额/组织/供应商一致性、按 `SOURCE + SOURCE_ID` 防重、插入头表，并用 `FORALL SAVE EXCEPTIONS` 批量插入行表 |

发票核销信息处理链路：

| 方法 | 用途 |
| --- | --- |
| `PARSE_PREPAY_NUM_APPLY` | 解析发票核销 JSON，内部主键由系统序列生成，不接收外部传入；`SOURCE_ID` 按入参读取 |
| `VALIDATE_PREPAY_NUM_APPLY` | 校验发票核销对外必填字段：`SOURCE_ID`、`PROXY_USER`、`ORG_ID`、`INT_STATUS` |
| `SAVE_PREPAY_NUM_APPLY_DOC` | 发票核销保存主流程：校验 JSON、优先解析 `DATA` 数组、兼容原单对象格式、校验必填、按 `SOURCE_ID` 做报文内和数据库防重、`SOURCE` 默认 `N_HEC`、用 `FORALL SAVE EXCEPTIONS` 批量插入 `CUX_ERP_PREPAY_NUM_APPLY`；批量异常按原始行号返回，唯一索引冲突会带出 `SOURCE_ID`；任一行失败则整体失败并回滚 |

付款计划信息处理链路：

| 方法 | 用途 |
| --- | --- |
| `PARSE_PAYMENT_SCHEDULES` | 解析付款计划 JSON，内部主键由系统序列生成，不接收外部传入；`SOURCE_ID`、`EXPENSE_DOC_NUM` 按入参读取；创建时间、最近更新时间由程序写入 |
| `VALIDATE_PAYMENT_SCHEDULES` | 校验付款计划对外必填字段：`SOURCE_ID`、`CURRENCY_CODE`、`DUE_DATE`、`GROSS_AMOUNT`、`PAYMENT_AMOUNT`、`FROZEN_FLAG`、`UPDATE_FLAG`、`INT_STATUS`、`ORG_ID`；`DESCRIPTION` 可空，允许 null、缺字段和空串；创建时间不要求外部传入 |
| `SAVE_PAYMENT_SCHEDULES_DOC` | 付款计划保存主流程：校验 JSON、优先解析 `DATA` 数组、兼容原单对象格式、校验必填、按 `SOURCE_ID` 做报文内和数据库防重、用 `FORALL SAVE EXCEPTIONS` 批量插入 `CUX_PAYMENT_SCHEDULES`；批量异常按原始行号返回，唯一索引冲突会带出 `SOURCE_ID`；任一行失败则整体失败并回滚；日志来源单号优先使用 `EXPENSE_DOC_NUM`，为空时使用 `SOURCE_ID` |

通用私有方法：

| 方法 | 用途 |
| --- | --- |
| `APPEND_RETURN_MSG` | 汇总校验错误并限制返回消息长度 |
| `BUILD_EXCEPTION_RETURN_MSG` | 统一系统异常和业务异常返回格式 |
| `LOG_MSG` | 调用 `CUX_COMMON_UTL.LOG_MSG` 输出日志，并用 `DBMS_OUTPUT` 兜底 |
| `REPLACE_LINE_FEED` | 清理返回消息中的换行符 |
| `GET_DATE_VALUE` | 从 JSON 中读取日期，使用 `FXYYYY-MM-DD HH24:MI:SS` / `FXYYYY-MM-DD` 严格格式解析，格式错误抛业务错误 |
| `ADD_REQUIRED_MSG` | 追加必填字段缺失消息 |
| `RAISE_EXCEPTION` | 根据返回状态抛出业务异常 |

付款计划长单号说明：

- `CUX_PAYMENT_SCHEDULES.EXPENSE_DOC_NUM` 当前按 `NVARCHAR2(200)` 理解。
- `RECEIVE_PAYMENT_SCHEDULES` 中日志来源单号变量 `L_SOURCE_NUM` 已按 `VARCHAR2(200)` 定义，避免长 `EXPENSE_DOC_NUM` 在返回或日志链路触发 `ORA-06502`。
- 回归验证付款计划成功场景时，建议使用长 `EXPENSE_DOC_NUM` 覆盖该路径。

发票核销和付款计划批量报文说明：

- 推荐格式：`{"DATA":[{...},{...}]}`，`DATA` 中每个对象对应一条中间表记录。
- 兼容格式：仍可按旧方式直接传单个 JSON 对象，程序会按一条记录处理。
- 批量提交时任意一条记录必填缺失、日期格式错误、报文内 `SOURCE_ID` 重复或数据库已有 `SOURCE_ID`，本次调用整体失败并回滚。
- 写入阶段使用 `FORALL SAVE EXCEPTIONS`，如果并发窗口触发唯一索引冲突，会返回 `第N行.SOURCE_ID已存在，值=...;`，避免批量错误退化成只有 `ORA-00001`。

## 八、防重口径汇总

| 业务入口 | 目标表 | 防重字段 | 说明 |
| --- | --- | --- | --- |
| 应付发票 | `EMSTOERP.CUX_REIMB_INVOICE_H` | `SOURCE + SOURCE_ID` | 头表按来源系统和来源头 ID 防重复 |
| 应付发票 | `EMSTOERP.CUX_REIMB_INVOICE_L` | `SOURCE_LINE_ID` | 行表按来源行 ID 防重复 |
| 预付款发票 | `EMSTOERP.CUX_CHECKS_REQUEST_H` | `SOURCE + SOURCE_ID` | 头表按来源系统和来源头 ID 防重复 |
| 预付款发票 | `EMSTOERP.CUX_CHECKS_REQUEST_L` | `SOURCE_LINE_ID` | 行表按来源行 ID 防重复 |
| 发票核销信息 | `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY` | `SOURCE_ID` | 核销记录按来源 ID 防重复 |
| 发票核销信息 | `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY` | `SOURCE` | 核销处理范围按来源系统收敛，当前仅处理 `N_HEC` |
| 付款计划信息 | `EMSTOERP.CUX_PAYMENT_SCHEDULES` | `SOURCE_ID` | 付款计划按来源 ID 防重复 |

## 九、上线后验证

### 1. 验证包对象状态

```sql
SELECT OWNER,
       OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
  FROM ALL_OBJECTS
 WHERE OBJECT_NAME IN (
       'CUX_ERP_2_HEC_PUB',
       'CUX_DATABASE_HEC_PKG_V2',
       'CUX_DOC_HEC_PCK'
       )
   AND OBJECT_TYPE IN ('PACKAGE', 'PACKAGE BODY')
 ORDER BY OWNER, OBJECT_NAME, OBJECT_TYPE;
```

预期：所有 `PACKAGE` / `PACKAGE BODY` 均为 `VALID`。

### 2. 验证编译错误

```sql
SELECT OWNER,
       NAME,
       TYPE,
       LINE,
       POSITION,
       TEXT
  FROM ALL_ERRORS
 WHERE NAME IN (
       'CUX_ERP_2_HEC_PUB',
       'CUX_DATABASE_HEC_PKG_V2',
       'CUX_DOC_HEC_PCK'
       )
 ORDER BY OWNER, NAME, SEQUENCE;
```

预期：无返回记录。

### 3. 验证日志表对象

```sql
SELECT OWNER,
       OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
  FROM ALL_OBJECTS
 WHERE OBJECT_NAME IN (
       'CUX_ERP_2_HEC_LOG',
       'CUX_ERP_2_HEC_LOG_S'
       )
 ORDER BY OWNER, OBJECT_NAME, OBJECT_TYPE;
```

预期：日志表和序列对象存在，状态正常。

### 4. 验证视图对象

```sql
SELECT OWNER,
       OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
  FROM ALL_OBJECTS
 WHERE OWNER = 'APPS'
   AND OBJECT_NAME = 'CUX_VENDOR_CONTACT_V'
   AND OBJECT_TYPE = 'VIEW';
```

预期：`APPS.CUX_VENDOR_CONTACT_V` 为 `VALID`。

### 5. 验证单据来源字段

```sql
SELECT OWNER,
       TABLE_NAME,
       COLUMN_NAME,
       DATA_TYPE,
       DATA_LENGTH,
       NULLABLE
  FROM ALL_TAB_COLUMNS
 WHERE OWNER = 'EMSTOERP'
   AND TABLE_NAME IN (
       'CUX_REIMB_INVOICE_H',
       'CUX_REIMB_INVOICE_L',
       'CUX_CHECKS_REQUEST_H',
       'CUX_CHECKS_REQUEST_L',
       'CUX_ERP_PREPAY_NUM_APPLY',
       'CUX_PAYMENT_SCHEDULES'
       )
   AND COLUMN_NAME IN ('SOURCE',
                       'SOURCE_ID',
                       'SOURCE_LINE_ID',
                       'PROXY_USER',
                       'EXPENSE_DOC_NUM',
                       'RECEIVE_START_DATE',
                       'RECEIVE_END_DATE',
                       'PO_NUMBER',
                       'ITEM_CODE')
 ORDER BY TABLE_NAME, COLUMN_NAME;
```

预期：

- `CUX_REIMB_INVOICE_H.SOURCE_ID` 存在且 `NOT NULL`。
- `CUX_REIMB_INVOICE_L.SOURCE_LINE_ID` 存在且 `NOT NULL`。
- `CUX_REIMB_INVOICE_H.SOURCE` 存在。
- `CUX_CHECKS_REQUEST_H.SOURCE` 存在。
- `CUX_CHECKS_REQUEST_H.SOURCE_ID` 存在。
- `CUX_CHECKS_REQUEST_L.SOURCE_LINE_ID` 存在。
- `CUX_ERP_PREPAY_NUM_APPLY.SOURCE_ID` 存在。
- `CUX_PAYMENT_SCHEDULES.SOURCE_ID` 存在。
- `CUX_PAYMENT_SCHEDULES.EXPENSE_DOC_NUM` 存在，长度应能覆盖长付款计划单号，当前按 `NVARCHAR2(200)` 理解。
- `CUX_REIMB_INVOICE_H.PROXY_USER` 存在，接口按入参写入。
- `CUX_REIMB_INVOICE_H.RECEIVE_START_DATE`、`CUX_REIMB_INVOICE_H.RECEIVE_END_DATE` 存在，类型为 `DATE`。
- `CUX_REIMB_INVOICE_L.PO_NUMBER`、`CUX_REIMB_INVOICE_L.ITEM_CODE` 存在，长度为 `VARCHAR2(250)`。

### 6. 验证唯一索引

```sql
SELECT OWNER,
       INDEX_NAME,
       UNIQUENESS,
       STATUS,
       TABLE_NAME
  FROM ALL_INDEXES
 WHERE OWNER = 'EMSTOERP'
   AND INDEX_NAME IN (
       'CUX_REIMB_INVOICE_H_U1',
       'CUX_REIMB_INVOICE_L_U1',
       'CUX_CHECKS_REQUEST_H_U1',
       'CUX_CHECKS_REQUEST_L_U1',
       'CUX_ERP_PREPAY_NUM_APPLY_U2',
       'CUX_PAYMENT_SCHEDULES_U2'
       )
 ORDER BY INDEX_NAME;

SELECT INDEX_OWNER,
       INDEX_NAME,
       COLUMN_POSITION,
       COLUMN_NAME
  FROM ALL_IND_COLUMNS
 WHERE INDEX_OWNER = 'EMSTOERP'
   AND INDEX_NAME IN (
       'CUX_REIMB_INVOICE_H_U1',
       'CUX_REIMB_INVOICE_L_U1',
       'CUX_CHECKS_REQUEST_H_U1',
       'CUX_CHECKS_REQUEST_L_U1',
       'CUX_ERP_PREPAY_NUM_APPLY_U2',
       'CUX_PAYMENT_SCHEDULES_U2'
       )
 ORDER BY INDEX_NAME, COLUMN_POSITION;
```

预期：

```text
CUX_REIMB_INVOICE_H_U1: SOURCE, SOURCE_ID
CUX_REIMB_INVOICE_L_U1: SOURCE_LINE_ID
CUX_CHECKS_REQUEST_H_U1: SOURCE, SOURCE_ID
CUX_CHECKS_REQUEST_L_U1: SOURCE_LINE_ID
CUX_ERP_PREPAY_NUM_APPLY_U2: SOURCE_ID
CUX_PAYMENT_SCHEDULES_U2: SOURCE_ID
```

### 7. 验证当前重复数据

```sql
SELECT COUNT(*) AS H_SOURCE_SOURCE_ID_DUP_GROUPS
  FROM (
        SELECT SOURCE,
               SOURCE_ID
          FROM EMSTOERP.CUX_REIMB_INVOICE_H
         GROUP BY SOURCE, SOURCE_ID
        HAVING COUNT(*) > 1
       );

SELECT COUNT(*) AS L_SOURCE_LINE_ID_DUP_GROUPS
  FROM (
        SELECT SOURCE_LINE_ID
          FROM EMSTOERP.CUX_REIMB_INVOICE_L
         GROUP BY SOURCE_LINE_ID
        HAVING COUNT(*) > 1
       );

SELECT COUNT(*) AS CHK_H_SOURCE_SOURCE_ID_DUP_GROUPS
  FROM (
        SELECT SOURCE,
               SOURCE_ID
          FROM EMSTOERP.CUX_CHECKS_REQUEST_H
         WHERE SOURCE IS NOT NULL
           AND SOURCE_ID IS NOT NULL
         GROUP BY SOURCE, SOURCE_ID
        HAVING COUNT(*) > 1
       );

SELECT COUNT(*) AS CHK_L_SOURCE_LINE_ID_DUP_GROUPS
  FROM (
        SELECT SOURCE_LINE_ID
          FROM EMSTOERP.CUX_CHECKS_REQUEST_L
         WHERE SOURCE_LINE_ID IS NOT NULL
         GROUP BY SOURCE_LINE_ID
        HAVING COUNT(*) > 1
       );

SELECT COUNT(*) AS PREPAY_APPLY_SOURCE_ID_DUP_GROUPS
  FROM (
        SELECT SOURCE_ID
          FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY
         WHERE SOURCE_ID IS NOT NULL
         GROUP BY SOURCE_ID
        HAVING COUNT(*) > 1
       );

SELECT COUNT(*) AS PAYMENT_SCHEDULE_SOURCE_ID_DUP_GROUPS
  FROM (
        SELECT SOURCE_ID
          FROM EMSTOERP.CUX_PAYMENT_SCHEDULES
         WHERE SOURCE_ID IS NOT NULL
         GROUP BY SOURCE_ID
        HAVING COUNT(*) > 1
       );
```

预期：六个结果均为 `0`。其中预付款、发票核销、付款计划只校验非空来源字段，历史空值不纳入本次重复治理。

### 8. 接口冒烟验证建议

上线后建议至少覆盖：

| 包 | 入口 | 验证目标 |
| --- | --- | --- |
| `CUX_DATABASE_HEC_PKG_V2` | 任一基础数据查询接口 | 确认返回 `RETURN_STATUS` 正常 |
| `CUX_DOC_HEC_PCK` | `RECEIVE_REIMB_INVOICE` | 至少覆盖成功、重复、必填缺失、日期格式错误 |
| `CUX_DOC_HEC_PCK` | `RECEIVE_PREPAY_INVOICE` | 至少覆盖成功、重复、必填缺失、日期格式错误 |
| `CUX_DOC_HEC_PCK` | `RECEIVE_PREPAY_NUM_APPLY` | 至少覆盖成功、重复、必填缺失、日期格式错误 |
| `CUX_DOC_HEC_PCK` | `RECEIVE_PAYMENT_SCHEDULES` | 至少覆盖成功、重复、必填缺失、日期格式错误；成功用例建议包含长 `EXPENSE_DOC_NUM` |

## 十、上线风险与注意事项

1. `cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql` 是历史数据治理脚本，不是结构补丁脚本，执行前必须重新核对当前重复数据数量。
2. `alter_cux_reimb_invoice_source_fields_sqlplus.sql` 会删除并重建 `CUX_REIMB_INVOICE_H_U1`、`CUX_REIMB_INVOICE_L_U1`，建议在非业务高峰期执行。
3. `alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql` 必须先于新版 `CUX_DOC_HEC_PCK.pck` 编译执行；新版包引用 `CUX_REIMB_INVOICE_H`、`CUX_REIMB_INVOICE_L` 的新增列，目标库缺字段时会影响 `%ROWTYPE` 编译和插入逻辑。
4. `alter_cux_checks_request_source_fields_sqlplus.sql` 会创建 `CUX_CHECKS_REQUEST_H_U1`、`CUX_CHECKS_REQUEST_L_U1`，不处理历史数据，建议在非业务高峰期执行。
5. `CUX_DOC_HEC_PCK` 当前应付发票和预付款发票幂等判断均与头表唯一索引保持一致：`SOURCE + SOURCE_ID`；包内保存前先做 `EXISTS/COUNT` 校验，插入阶段再由唯一索引和 `DUP_VAL_ON_INDEX` 兜底。
6. `PROXY_USER` 当前按接口入参写入，不参与唯一性判断。
7. `CUX_VENDOR_CONTACT_V` 被 `CUX_DATABASE_HEC_PKG_V2.GET_VENDOR_INFO` 引用，必须先于 `CUX_DATABASE_HEC_PKG_V2.pck` 编译。
8. `SOURCE` 字段当前由接口从入参读取，未传时使用包内默认值；上线前应确认外部系统传入的 `SOURCE` 是否符合业务来源编码规范。
9. `.pck` 包编译后必须查 `ALL_OBJECTS` 和 `ALL_ERRORS`，不要只看编译命令返回。
10. SQL*Plus 脚本如果被复制或改名，文件名应保留 `_sqlplus` 标识，脚本结尾应保留 `EXIT;`。
11. 若上线对象、字段或索引与本文档描述不一致，应先以目标环境对象定义和实际编译结果为准，再回补更新本文档。
