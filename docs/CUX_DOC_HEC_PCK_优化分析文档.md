# CUX_DOC_HEC_PCK 优化分析文档

## 1. 分析范围

- 目标包：`pkg/CUX_DOC_HEC_PCK.pck`
- 包用途：接收 HEC 入站单据 JSON，写入 ERP 自定义中间表。
- 分析视角：Oracle EBS/PLSQL 接口接收层的事务一致性、幂等性、批量性能、异常可观测性、上线可回滚性和后续处理协同。
- 关联资料：`README.md`、`pkg/CUX_DOC_HEC_PCK_调用示例.sql`、`sql/release/alter_*source*sqlplus.sql`、`sql/release/alter_*lock_fields*sqlplus.sql`。

## 2. 当前包结构概览

### 2.1 对外入口

| 入口 | 业务 | 目标表 |
|---|---|---|
| `RECEIVE_REIMB_INVOICE(P_REQUEST_DATA CLOB)` | 应付发票头行接收 | `CUX_REIMB_INVOICE_H`、`CUX_REIMB_INVOICE_L` |
| `RECEIVE_PREPAY_INVOICE(P_REQUEST_DATA CLOB)` | 预付款发票头行接收 | `CUX_CHECKS_REQUEST_H`、`CUX_CHECKS_REQUEST_L` |
| `RECEIVE_PREPAY_NUM_APPLY(P_REQUEST_DATA CLOB)` | 发票核销信息接收 | `CUX_ERP_PREPAY_NUM_APPLY` |
| `RECEIVE_PAYMENT_SCHEDULES(P_REQUEST_DATA CLOB)` | 付款计划信息接收 | `CUX_PAYMENT_SCHEDULES` |

四个入口均为 `PRAGMA AUTONOMOUS_TRANSACTION`，成功由 `FINISH_RECEIVE` 统一 `COMMIT`，失败统一 `ROLLBACK`，并返回 `CUX_REQUEST_RES_TBL`。

### 2.2 主要内部能力

| 能力 | 当前实现 |
|---|---|
| JSON 解析 | 使用 `JSON(P_REQUEST_DATA)`、`JSON_EXT.GET_STRING/GET_NUMBER/GET_JSON_LIST` |
| 日期解析 | `GET_DATE_VALUE` 支持 `YYYY-MM-DD HH24:MI:SS` 和 `YYYY-MM-DD`，并用 `FX` 严格匹配 |
| 数字解析 | `GET_NUMBER_VALUE` 先取文本并用正则校验，再调用 `JSON_EXT.GET_NUMBER` |
| 必填校验 | `ADD_REQUIRED_MSG` 汇总字段错误 |
| 幂等校验 | 应付/预付头按 `SOURCE + SOURCE_ID`，行按 `SOURCE_LINE_ID`；核销/付款计划按 `SOURCE_ID` |
| 并发兜底 | 保存前 `EXISTS/COUNT` 预检，插入时依赖唯一索引和 `DUP_VAL_ON_INDEX`/`SAVE EXCEPTIONS` 兜底 |
| 批量写入 | 行表、核销、付款计划均已使用 `FORALL ... SAVE EXCEPTIONS` |
| 日志 | `CUX_COMMON_UTL.LOG_MSG`，每次入口 `INIT_LOG_ID` 分配日志 ID |

## 3. 当前已具备的优化基础

1. 入口已拆分成四个独立函数，避免统一 `DOC_TYPE` 分流导致的校验分支膨胀。
2. 外部传入不再覆盖内部主键，主键均由序列生成。
3. 应付发票和预付款发票已先解析校验头和全部行，再统一插入，避免“有头无行”。
4. 行级错误可汇总返回，不再首个错误即终止。
5. 发票核销和付款计划已支持 `DATA` 数组批量接收，并兼容单对象格式。
6. 写入阶段已使用 `FORALL SAVE EXCEPTIONS`，批量异常可定位原始行号。
7. 防重口径已和配套唯一索引基本对齐。
8. `CUX_REIMB_INVOICE_H/L` 已有回填、NOT NULL 和唯一索引脚本；预付款、核销、付款计划也已有来源字段和唯一索引脚本。
9. 下游处理所需 `OBJECT_VERSION_NUMBER`、`REQUEST_ID` 锁字段脚本已存在于核销和付款计划表。

## 4. 关键发现与风险分级

| 优先级 | 优化点 | 当前风险 | 建议处理 |
|---|---|---|---|
| P1 | 批量入参无最大行数限制 | 大批量 JSON 会在 PGA 中累计 `%ROWTYPE` 集合，可能导致接口会话内存抖动或长事务 | 增加 `G_MAX_BATCH_ROWS` 并对 `LINE/DATA` 数组做上限校验 |
| P1 | `FINISH_RECEIVE` 内提交/回滚后再写日志 | 当前成功先 `COMMIT`，再写结束日志；结束日志若不是自治日志，可能不随主事务提交 | 调整为先写结束日志再提交/回滚，或确认日志工具为自治事务 |
| P1 | 接收层未写入统一入站审计表 | 仅依赖通用日志和业务中间表，无法稳定追溯原始请求摘要、调用入口、返回状态、耗时 | 新增轻量审计表/视图或复用现有日志表记录摘要 |
| P1 | 核销/付款计划来源唯一索引允许历史空值，但程序只做应用层必填 | 表字段未强制 `NOT NULL`，未来绕过包写入可能产生空 `SOURCE_ID` | 增加上线前检查脚本，阻断新数据空 `SOURCE_ID` 和索引缺失 |
| P2 | 单表批量接收逐行查询数据库防重 | `DATA` 数组每行一次 `SELECT COUNT`，批量越大数据库往返越多 | 改为收集 `SOURCE_ID` 后一次性查已存在集合 |
| P2 | 日期/数字解析函数可抽取到公共工具包 | 与处理包已有类似工具能力，后续多包维护可能重复 | 迁移到 `CUX_PROCESS_DOC_HEC_UTIL_PKG` 或新建接收公共工具包 |
| P2 | 业务字段取值范围校验偏弱 | `INT_STATUS`、`FROZEN_FLAG`、`UPDATE_FLAG`、币种、组织仅做必填，不做枚举/主数据存在性校验 | 增加轻量枚举校验，主数据校验可放到下游处理或预检查 |
| P2 | 行表防重字段长度与外部来源 ID 长度未统一说明 | `SOURCE_ID/SOURCE_LINE_ID` 脚本为 `VARCHAR2(50)`，若 HEC 来源 ID 超长会插入失败 | 文档和包内增加长度校验，提前返回明确错误 |
| P3 | 包体超过 3200 行，四类业务重复模板较多 | 后续维护新增字段时容易漏改解析、校验、插入、示例文档 | 逐步拆出公共接收框架，不建议一次性大重构 |
| P3 | 缺少面向接收包的专用 precheck/postcheck 脚本 | 当前验证散落于 README 和 release 脚本，不利于上线前一键核查 | 新增 `sql/precheck/CUX_DOC_HEC_PCK_上线前检查_sqlplus.sql` |

## 5. 可落地优化方案一：增加批量行数上限

### 5.1 背景

`SAVE_REIMB_INVOICE_DOC`、`SAVE_PREPAY_INVOICE_DOC` 会将 `LINE` 全部解析到 PL/SQL 集合后再批量插入；`SAVE_PREPAY_NUM_APPLY_DOC`、`SAVE_PAYMENT_SCHEDULES_DOC` 也会将 `DATA` 全部解析到集合。当前没有最大行数限制，如果调用方误传几千或几万行，会导致：

- 单次自治事务过大；
- PGA 占用升高；
- 返回错误消息被截断，定位困难；
- 下游处理锁定与处理周期不可控。

### 5.2 建议改动

在包体常量区增加：

```plsql
G_MAX_LINE_ROWS CONSTANT PLS_INTEGER := 500;
G_MAX_DATA_ROWS CONSTANT PLS_INTEGER := 1000;
```

在读取 `LINE` 或 `DATA` 数组后增加校验：

```plsql
IF L_JSON_LIST.COUNT > G_MAX_LINE_ROWS THEN
   X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
   X_RETURN_MESG   := '字段【LINE】一次最多允许 ' || G_MAX_LINE_ROWS ||
                      ' 行，当前行数=' || L_JSON_LIST.COUNT || ';';
   LOG_MSG(X_RETURN_MESG, L_API_NAME);
   RAISE FND_API.G_EXC_ERROR;
END IF;
```

核销和付款计划使用 `G_MAX_DATA_ROWS`。

### 5.3 验收方式

1. 构造 `LINE` 超过 500 行的应付发票/预付款发票报文，预期返回明确错误且无头行落库。
2. 构造 `DATA` 超过 1000 行的核销/付款计划报文，预期整体失败且无部分落库。
3. 正常 1 行、临界值 500/1000 行通过回归。

## 6. 可落地优化方案二：调整结束日志与提交顺序

### 6.1 背景

`FINISH_RECEIVE` 当前逻辑是先组装返回，再按状态 `COMMIT/ROLLBACK`，最后调用 `LOG_MSG` 写结束日志。如果 `CUX_COMMON_UTL.LOG_MSG` 不是自治事务，则结束日志不一定被提交；如果日志失败，虽然内部有兜底，但成功事务已经提交，结束日志与业务数据之间可能不完全一致。

### 6.2 建议改动

将结束日志移动到事务动作前：

```plsql
LOG_MSG(P_API_NAME || ' 结束处理，状态=' || P_RETURN_STATUS ||
        ', 来源单号=' || P_SOURCE_NUM,
        P_API_NAME);

IF P_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
   COMMIT;
ELSE
   ROLLBACK;
END IF;
```

如确认 `CUX_COMMON_UTL.LOG_MSG` 本身是自治事务，也建议在文档或注释中说明“结束日志独立提交”。

### 6.3 验收方式

1. 成功接收一单，确认业务中间表和日志均有开始/结束记录。
2. 构造必填缺失，确认无业务数据落库但日志中有失败结束记录。
3. 构造唯一索引冲突，确认返回错误和日志一致。

## 7. 可落地优化方案三：新增接收入站审计/监控视图

### 7.1 背景

当前返回结果给调用方，但项目内没有专门按“接口入口 + 来源单号 + 状态 + 时间”汇总的接收入站审计对象。排障时需要翻日志或查各业务表。

### 7.2 轻量落地方案

优先不改主流程表结构，新增监控视图：

```sql
CREATE OR REPLACE VIEW APPS.CUX_HEC_DOC_RECEIVE_MON_V AS
SELECT 'REIMB_INVOICE' DOC_TYPE,
       H.SOURCE,
       H.SOURCE_ID,
       H.INVOICE_NUM DOC_NUM,
       H.INT_STATUS STATUS_CODE,
       H.INT_MES MESSAGE_TEXT,
       H.CREATION_DATE,
       H.LAST_UPDATE_DATE
  FROM EMSTOERP.CUX_REIMB_INVOICE_H H
UNION ALL
SELECT 'PREPAY_INVOICE',
       H.SOURCE,
       H.SOURCE_ID,
       H.CHECK_REQUEST_NUMBER,
       H.INT_STATUS,
       H.INT_MES,
       H.CREATION_DATE,
       H.LAST_UPDATE_DATE
  FROM EMSTOERP.CUX_CHECKS_REQUEST_H H
UNION ALL
SELECT 'PREPAY_APPLY',
       'N_HEC',
       A.SOURCE_ID,
       A.APPLY_NUM,
       A.INT_STATUS,
       A.INT_MES,
       A.CREATION_DATE,
       A.LAST_UPDATE_DATE
  FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY A
UNION ALL
SELECT 'PAYMENT_SCHEDULE',
       'N_HEC',
       P.SOURCE_ID,
       P.EXPENSE_DOC_NUM,
       P.INT_STATUS,
       P.INT_MES,
       P.CREATION_DATE,
       P.LAST_UPDATE_DATE
  FROM EMSTOERP.CUX_PAYMENT_SCHEDULES P;
```

### 7.3 进一步增强方案

如需要保留失败报文摘要，可新增审计表：

```sql
CREATE TABLE EMSTOERP.CUX_HEC_DOC_RECEIVE_AUDIT (
   AUDIT_ID        NUMBER PRIMARY KEY,
   REQUEST_TIME    DATE DEFAULT SYSDATE NOT NULL,
   API_NAME        VARCHAR2(60) NOT NULL,
   SOURCE_NUM      VARCHAR2(200),
   RETURN_STATUS   VARCHAR2(30),
   RETURN_MESSAGE  VARCHAR2(3500),
   REQUEST_HASH    VARCHAR2(64),
   REQUEST_LENGTH  NUMBER,
   LOG_ID          NUMBER,
   CREATED_BY      NUMBER,
   CREATION_DATE   DATE DEFAULT SYSDATE
);
```

包内只记录 `DBMS_CRYPTO.HASH` 或 `STANDARD_HASH` 摘要、长度、状态和来源单号，不落完整 CLOB，避免敏感信息和大字段存储风险。

### 7.4 验收方式

1. 四类接口成功/失败各执行一次，视图可按 `DOC_TYPE/SOURCE_ID` 查到成功记录。
2. 若新增审计表，失败报文也应有审计行，且不影响业务事务回滚策略。

## 8. 可落地优化方案四：批量防重查询集合化

### 8.1 背景

核销和付款计划当前在循环中每行执行：

```plsql
SELECT COUNT(1)
  INTO L_EXISTS
  FROM DUAL
 WHERE EXISTS (... WHERE SOURCE_ID = L_APPLY_REC.SOURCE_ID);
```

对于 1000 行 `DATA`，会产生 1000 次查询。虽然单次查询有唯一索引支撑，但批量接口高频调用时仍会增加 SQL 执行次数。

### 8.2 建议改动

第一阶段保留当前逻辑，只增加行数上限，避免大批量风险。第二阶段可改为：

1. 解析并做报文内重复校验；
2. 将 `SOURCE_ID` 放入 PL/SQL 集合；
3. 使用 SQL nested table 类型或临时表一次性查询已存在 `SOURCE_ID`；
4. 把已存在集合映射回原始行号后统一返回。

示例方向：

```plsql
SELECT SOURCE_ID
  BULK COLLECT INTO L_EXIST_SOURCE_IDS
  FROM CUX_PAYMENT_SCHEDULES
 WHERE SOURCE_ID IN (SELECT COLUMN_VALUE FROM TABLE(L_SOURCE_ID_LIST));
```

如果当前数据库不方便创建 SQL 类型，可先不做集合化，避免为了优化引入额外对象。

### 8.3 验收方式

1. 批量 100 行全部新数据，SQL 执行次数明显下降。
2. 批量中夹杂已有 `SOURCE_ID`，返回原始行号和重复值。
3. 并发重复仍由唯一索引兜底，返回 `ORA-00001` 对应业务化消息。

## 9. 可落地优化方案五：补充上线前检查脚本

### 9.1 背景

`CUX_DOC_HEC_PCK` 的正确运行依赖表字段、唯一索引、序列、类型和日志工具。当前这些验证分散在 README 和 release 脚本，建议新增专用 precheck，便于上线前一键阻断。

### 9.2 建议新增脚本

文件：`sql/precheck/CUX_DOC_HEC_PCK_上线前检查_sqlplus.sql`

检查项：

1. 包对象状态：`APPS.CUX_DOC_HEC_PCK` package/body 是否 `VALID`。
2. 类型对象：`CUX_REQUEST_RES_TBL`、`CUX_REQUEST_RES_TYPE` 是否存在。
3. 依赖序列：
   - `CUX_TRACE_LOG_S`
   - `EMSTOERP.CUX_REIMB_INVOICE_H_S`
   - `EMSTOERP.CUX_REIMB_INVOICE_L_S`
   - `EMSTOERP.CUX_CHECKS_REQUEST_H_S`
   - `EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_S`
   - `EMSTOERP.CUX_PAYMENT_SCHEDULES_S`
4. 来源字段：`SOURCE_ID/SOURCE_LINE_ID/SOURCE` 是否存在，长度是否符合预期。
5. 唯一索引：
   - `CUX_REIMB_INVOICE_H_U1`
   - `CUX_REIMB_INVOICE_L_U1`
   - `CUX_CHECKS_REQUEST_H_U1`
   - `CUX_CHECKS_REQUEST_L_U1`
   - `CUX_ERP_PREPAY_NUM_APPLY_U2`
   - `CUX_PAYMENT_SCHEDULES_U2`
6. 锁字段：核销和付款计划表 `OBJECT_VERSION_NUMBER`、`REQUEST_ID` 是否存在。
7. 新数据质量：近 7 天 `SOURCE_ID` 为空、`SOURCE_LINE_ID` 为空、`INT_STATUS` 非法值数量。

### 9.3 阻断规则

- 包 invalid、类型缺失、目标表字段缺失、唯一索引缺失：阻断上线。
- 近 7 天新数据来源字段为空：阻断上线，需先修数据或确认非新接口数据。
- 锁字段缺失：如果下游处理包已依赖锁字段，则阻断上线。

## 10. 可落地优化方案六：来源字段长度和枚举值前置校验

### 10.1 背景

脚本中 `SOURCE_ID`、`SOURCE_LINE_ID` 多数为 `VARCHAR2(50)`。当前包直接读取 JSON 字符串，若调用方传入过长值，会在插入时才报数据库错误，返回信息不如业务校验清晰。

### 10.2 建议改动

新增通用长度校验过程：

```plsql
PROCEDURE ADD_MAX_LENGTH_MSG(P_VALUE       IN VARCHAR2,
                             P_FIELD_NAME  IN VARCHAR2,
                             P_MAX_LEN     IN PLS_INTEGER,
                             X_RETURN_MESG IN OUT VARCHAR2) IS
BEGIN
   IF LENGTHB(P_VALUE) > P_MAX_LEN THEN
      APPEND_RETURN_MSG('字段【' || P_FIELD_NAME || '】长度不能超过' ||
                        P_MAX_LEN || '字节;', X_RETURN_MESG);
   END IF;
END;
```

在各 `VALIDATE_*` 中补充：

- `SOURCE_ID` <= 50 字节；
- `SOURCE_LINE_ID` <= 50 字节；
- `SOURCE` <= 30 字节；
- `INT_STATUS` 只允许 `NEW` 或与项目状态模型一致的值；
- `FROZEN_FLAG` 建议只允许 `Y/N`；
- `UPDATE_FLAG` 建议限定为付款计划处理包支持的枚举。

### 10.3 验收方式

1. 超长 `SOURCE_ID` 返回字段级错误，不进入插入阶段。
2. 非法 `FROZEN_FLAG/UPDATE_FLAG` 返回明确错误。
3. 合法边界长度可正常入库。

## 11. 可落地优化方案七：工具方法拆分

### 11.1 背景

当前包内 `APPEND_RETURN_MSG`、`BUILD_EXCEPTION_RETURN_MSG`、`LOG_MSG`、`REPLACE_LINE_FEED`、`GET_DATE_VALUE`、`GET_NUMBER_VALUE` 等属于通用能力。项目已存在 `CUX_PROCESS_DOC_HEC_UTIL_PKG`，后续可复用或新建接收侧工具包。

### 11.2 建议阶段化实施

第一阶段：只在文档中标记公共方法，不动生产代码。

第二阶段：新增工具包并保持同名代理：

```plsql
FUNCTION GET_DATE_VALUE(...) RETURN DATE IS
BEGIN
   RETURN CUX_DOC_HEC_UTIL_PKG.GET_DATE_VALUE(...);
END;
```

第三阶段：四个保存主流程只保留业务解析、校验、DML，公共日志/异常/格式化迁出。

### 11.3 验收方式

1. 四个入口成功、重复、必填缺失、日期格式错误回归一致。
2. 包编译无 invalid。
3. 调用方无需修改。

## 12. 建议实施顺序

| 顺序 | 内容 | 风险 | 收益 |
|---|---|---|---|
| 1 | 新增 `CUX_DOC_HEC_PCK_上线前检查_sqlplus.sql` | 低 | 快速补齐上线阻断能力 |
| 2 | 增加批量行数上限 | 低 | 防止异常大报文拖垮会话 |
| 3 | 增加来源字段长度和枚举校验 | 低 | 错误前置，减少数据库异常 |
| 4 | 调整结束日志与提交顺序 | 中 | 提高日志一致性，需确认日志工具事务行为 |
| 5 | 新增接收监控视图 | 低 | 运维排障更直接 |
| 6 | 批量防重查询集合化 | 中 | 降低批量 SQL 次数，但改动较大 |
| 7 | 工具方法拆分 | 中 | 降低长期维护成本，建议在功能冻结后做 |

## 13. 最小验收矩阵

| 场景 | 应付发票 | 预付款发票 | 发票核销 | 付款计划 |
|---|---|---|---|---|
| 成功单据 | 头行落库，返回成功 | 头行落库，返回成功 | DATA/单对象落库 | DATA/单对象落库 |
| 空报文 | 返回“数据为空” | 返回“数据为空” | 返回“数据为空” | 返回“数据为空” |
| 非法 JSON | 返回 JSON 格式错误 | 返回 JSON 格式错误 | 返回 JSON 格式错误 | 返回 JSON 格式错误 |
| 必填缺失 | 字段级错误 | 字段级错误 | 字段级错误 | 字段级错误 |
| 日期错误 | 字段级错误 | 字段级错误 | 字段级错误 | 字段级错误 |
| 数字错误 | 字段级错误 | 字段级错误 | 字段级错误 | 字段级错误 |
| 报文内重复 | `LINE_NUMBER/SOURCE_LINE_ID` 重复报错 | `SOURCE_LINE_ID` 重复报错 | `SOURCE_ID` 重复报错 | `SOURCE_ID` 重复报错 |
| 数据库重复 | `SOURCE+SOURCE_ID` 或行唯一索引报错 | `SOURCE+SOURCE_ID` 或行唯一索引报错 | `SOURCE_ID` 报错 | `SOURCE_ID` 报错 |
| 超过批量上限 | 整体失败无落库 | 整体失败无落库 | 整体失败无落库 | 整体失败无落库 |
| 下游锁字段 | 不适用 | 不适用 | 字段存在且默认未锁 | 字段存在且默认未锁 |

## 14. 上线与回滚建议

### 14.1 上线前

1. 执行新增 precheck，确认包、类型、字段、索引、序列全部存在且有效。
2. 确认 `SOURCE_ID/SOURCE_LINE_ID` 唯一索引无重复数据阻断。
3. 对四个入口各执行一条成功样例和一条失败样例。
4. 若修改了事务/日志顺序，额外检查日志表是否记录开始与结束状态。

### 14.2 上线中

1. 先上线 SQL 对象和 precheck。
2. 再编译 `CUX_DOC_HEC_PCK`。
3. 最后执行调用示例或 UAT 报文回归。

### 14.3 回滚

1. 如果仅修改包体，保留上一版 `.pck`，出现异常直接回编译上一版。
2. 如果新增监控视图，可 `DROP VIEW APPS.CUX_HEC_DOC_RECEIVE_MON_V` 回退。
3. 如果新增审计表，建议先保留不删除，只停用包内写入逻辑；确认无依赖后再按变更流程删除。
4. 不建议回滚已存在的来源唯一索引，除非确认新接口全部停用并完成重复数据治理。

## 15. 总结

`CUX_DOC_HEC_PCK` 当前已经具备较好的接收层基础：入口拆分、内部主键保护、严格日期/数字解析、头行一致性校验、批量绑定、幂等索引兜底和统一异常返回都已落地。现阶段没有发现必须立即阻断上线的 P0 问题。

下一轮最值得落地的是三类低风险增强：新增上线前检查脚本、增加批量行数上限、补充来源字段长度和枚举校验；随后再处理日志提交顺序、监控视图、批量防重集合化和工具包拆分等中长期优化。
