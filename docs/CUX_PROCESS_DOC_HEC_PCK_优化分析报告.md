# CUX_PROCESS_DOC_HEC_PCK 优化分析报告

> 文档版本：v1.0
> 分析人：echizen_hua
> 分析日期：2026-05-10
> 分析对象：`projects/2026041501-新费控系统项目/pkg/CUX_PROCESS_DOC_HEC_PCK.pck`
> 文件规模：约 6052 行（包头 + 包体）

---

## 一、包整体结构与职责

| 项 | 内容 |
|---|---|
| 包头公共入口 | `PROCESS_REIMB_INVOICE`（应付发票）、`PROCESS_PREPAY_INVOICE`（预付款发票）、`PROCESS_PREPAY_APPLY`（预付款核销）、`PROCESS_PAYMENT_SCHEDULE` / `PROCESS_PAYMENT_SCHEDULE_CP`（付款计划） |
| 包体内部过程 | `INIT_AP_RESP_CONTEXT`、`FREEZE_XXX_DATA`（3 套锁定）、`RELEASE_XXX_LOCK`（3 套解锁）、`UPDATE_XXX_STATUS`（3 套状态回写）、`PROCESS_ONE_REIMB_INVOICE`（约 1350 行）、`PROCESS_ONE_PREPAY_INVOICE`（约 830 行）、`PROCESS_ONE_PREPAY_APPLY`、`CREATE_PAY_SCHEDULE`、`UPDATE_PAY_SCHEDULE`、`UPDATE_PAY_SCHEDULE2`、`CLEAR_AP_BATCH_CONTROL`、`GET_PREPAY_REMAIN`、`BACKUP_PAY_SCHEDULE_BEFORE_DML`、`RELEASE_STALE_INTERFACE_LOCKS` 等 |
| 代码风格与日志 | 使用 `CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG/OUT_MSG`；另存在独立 `LOG_PAY_SCHEDULE`；并发锁基于 `OBJECT_VERSION_NUMBER=2 + REQUEST_ID` 模式 |

**总体评价**：一个典型的 EBS 大型集成处理包，完整覆盖「加锁 → 职责初始化 → 子单处理 → 开放接口 → 标准 API → 状态回写 → 解锁」全链路；并发保护、审计快照、超时锁释放等机制已具备。

**主要问题集中在四类**：

1. 单个过程过长
2. 代码重复度高
3. 部分 SQL 性能隐患
4. 异常处理不精确



---

## 二、高优先级问题

### 2.1 超长过程，严重违反单一职责（可维护性 / 可测试性）

**证据**：

- `PROCESS_ONE_REIMB_INVOICE`：从第 2272 行起，约 **1350 行**
- `PROCESS_ONE_PREPAY_INVOICE`：从 1439 行起，约 **830 行**
- `CREATE_PAY_SCHEDULE` / `UPDATE_PAY_SCHEDULE` / `UPDATE_PAY_SCHEDULE2` 每个都超过 300~500 行

**问题**：单过程承担十几个步骤（取帐套、校验会计期、校验供应商、校验金额、写接口头/行、动态 CCID、调用 AP 导入、回查、验证、挂起清除、批控制清空、付款计划、核销等），导致：

- 本地变量 30+ 个集中声明，认知负荷极高
- 同一段代码（如「取帐套+校验会计期+校验供应商」）在多个 `PROCESS_ONE_*` 过程中重复
- 无法做细粒度单元测试

**优化建议（纯重构，业务逻辑不变）**：

- 抽取共性私有过程：`VALIDATE_LEDGER_AND_PERIOD`、`VALIDATE_VENDOR_AND_SITE`、`INSERT_AP_INVOICE_HEADER_IF`、`INSERT_AP_INVOICE_LINES_IF`、`CALL_AP_IMPORT_AND_FETCH`、`CALL_AP_APPROVE`
- 把「已导入/已验证失败续跑」分支单独成过程 `RESUME_IMPORTED_INVOICE`
- 对应的变量声明收敛到子过程内，主过程仅做编排（Orchestrator）

---

### 2.2 游标中反复出现 `CASE WHEN REGEXP_LIKE(...) THEN TO_NUMBER(...) END = H.ORG_ID`（SQL 性能）

**证据**：至少 10 处游标都出现此表达式，包括 `C_INVOICES_H`、`C_PREPAY_H`、`C_REIMB_INVOICE`、`C_PREPAY_INVOICE`、`FREEZE_REIMB_INVOICE_DATA.CUR_LOCK_REIMB` 等。

**典型代码**：

```sql
WHERE CASE
         WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN
          TO_NUMBER(HOU.SHORT_CODE)
      END = H.ORG_ID
```

**问题**：

- 对 `HR_OPERATING_UNITS.SHORT_CODE` 做 `REGEXP_LIKE + TO_NUMBER`，**无法走 SHORT_CODE 上的普通索引**
- `HR_OPERATING_UNITS` 记录数不大，影响相对可控，但正则每次都要执行
- 表达式每次重复书写，维护风险高，一旦 `SHORT_CODE` 规则变化需改十几处

**优化建议（语义等价）**：

- 方案 A：在 `CUX_PROCESS_DOC_HEC_UTIL_PKG` 里新增**确定性函数** `TO_SHORT_CODE_NUM(P_SHORT_CODE)`（DETERMINISTIC + PRAGMA UDF），所有游标引用该函数
- 方案 B：建基础视图 `CUX_HEC_OU_V`，预过滤出纯数字 SHORT_CODE 的 OU。所有游标统一 `JOIN CUX_HEC_OU_V V ON V.SHORT_CODE_NUM = H.ORG_ID`
- 方案 C（业务允许时）：在 `HR_OPERATING_UNITS` 上建**基于函数的索引（Function-Based Index）**：`CASE WHEN REGEXP_LIKE(SHORT_CODE,'^[0-9]+$') THEN TO_NUMBER(SHORT_CODE) END`

---

### 2.3 大量 `EXCEPTION WHEN OTHERS THEN`（异常处理过粗）

**证据**：`PROCESS_ONE_REIMB_INVOICE`、`PROCESS_ONE_PREPAY_INVOICE`、`PROCESS_ONE_PREPAY_APPLY` 内部几乎所有 `SELECT INTO` 都用 `WHEN OTHERS THEN ... RAISE ERROR1_EXP`。

**反面示例**：

```sql
BEGIN
   SELECT HOU.SET_OF_BOOKS_ID
     INTO V_SET_OF_BOOKS_ID
     FROM HR_OPERATING_UNITS HOU
    WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
EXCEPTION
   WHEN OTHERS THEN   -- 会吞掉 NO_DATA_FOUND / TOO_MANY_ROWS / 权限错误
      V_RETCODE    := G_STATUS_ERROR;
      V_ERROR_CODE := '1001';
      V_ERROR_MSG  := '获取ERP帐套信息错误.';
      RAISE ERROR1_EXP;
END;
```

**正面对照（少数位置做得好）**：约 3000 行附近 AP 发票回查处使用了 `WHEN NO_DATA_FOUND` / `WHEN TOO_MANY_ROWS`。

**问题**：

- `WHEN OTHERS` 会把 `TOO_MANY_ROWS`、权限错误、`ORA-1422` 等都按「NO_DATA_FOUND」处理，业务现象难以定位
- 异常日志大多只输出固定中文描述（如「获取ERP帐套信息错误.」），没有 `SQLCODE / SQLERRM`，生产排障困难

**优化建议**：

- 除 `PROCESS_ONE_*` 最外层兜底 `WHEN OTHERS`，**所有 SELECT INTO 块改为显式 `WHEN NO_DATA_FOUND / TOO_MANY_ROWS`**
- 所有 `WHEN OTHERS` 输出日志必须同时带上 `SQLCODE || SQLERRM || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE`

---

### 2.4 `GET_PREPAY_REMAIN` 存在潜在 Bug + SQL 复杂度极高

**证据**（约 700 行）：

```sql
RETCODE := 3;
ERRBUF  := 'false';
IF P_TYPE = 'PRE' THEN
   -- 60+ 行 UNION ALL + MINUS + 嵌套子查询，引用 AP_TAX_CODES 但结果未使用
ELSIF P_TYPE = 'STA' THEN ...
END IF;
RETCODE := 1;
ERRBUF  := 'ok';
EXCEPTION
   WHEN OTHERS THEN
      P_REMAIN := 0;
      RETCODE  := 3;
      ERRBUF   := '获取预付发票余额异常.' || SQLERRM;
```

调用方在 `PROCESS_ONE_PREPAY_APPLY`：

```sql
IF V_ERR = -1 THEN ... ELSIF V_ERR <> 1 THEN ...
```

**问题**：

1. `GET_PREPAY_REMAIN` 永远不会把 `RETCODE` 设为 `-1`，`IF V_ERR = -1` 分支是**死代码**
2. `ERRBUF := 'false'` 初始值是英文字符串 "false" 而非 NULL，严重不规范
3. `OUT` 参数 `RETCODE`、`ERRBUF` 建议改用常量替代 magic number
4. 子查询内 `T1 MINUS T2 + UNION ALL` 结构，CBO 难优化
5. 内部的 `AP_TAX_CODES ATC` 做 `(+)` 外连接但结果未使用，可直接去掉（需 SIT 验证执行计划）

**优化建议**：

- 使用常量替换 magic number：`K_OK CONSTANT NUMBER := 1; K_ERR CONSTANT NUMBER := 3;`
- 死分支 `V_ERR = -1` 与 `V_ERR <> 1` 合并
- 移除无用的 `AP_TAX_CODES` 外连接（属于「优化但不改变业务结果」，需在 SIT 跑 SQL 计划对比验证）

---

### 2.5 `PROCESS_PAYMENT_SCHEDULE_CP.GET_REQUEST_ARGUMENT` 性能与安全隐患

**证据**（约 6660 行）：

```sql
FUNCTION GET_REQUEST_ARGUMENT(P_PARAM_NAME IN VARCHAR2) RETURN VARCHAR2 IS
BEGIN
   SELECT ARGUMENT_POSITION INTO ...
     FROM (ROW_NUMBER + FND_DESCR_FLEX_COL_USAGE_VL);

   EXECUTE IMMEDIATE 'SELECT ARGUMENT' || L_ARGUMENT_POSITION ||
                     ' FROM FND_CONCURRENT_REQUESTS WHERE REQUEST_ID = :1'
      INTO L_VALUE
      USING FND_GLOBAL.CONC_REQUEST_ID;
```

该函数在单次并发入口被调用 **3 次**，每次都做 FND 大表 JOIN + 一次动态 SQL。

**优化建议**：

- 在方法开始处**一次性**读取 `FND_CONCURRENT_REQUESTS` 的 `ARGUMENT1..ARGUMENT10` 到局部变量；参数位置映射写成 CASE WHEN
- 或直接解析 `FCR.ARGUMENT_TEXT`（代码已读入 `L_ARGUMENT_TEXT`，但未使用）
- 避免 `EXECUTE IMMEDIATE` 拼接列名——虽然列名来自元数据表不构成 SQL 注入，但仍应首选硬解析 + CASE 分发



---

## 三、中优先级问题

### 3.1 大量重复代码（可抽取公共方法）

| 重复组 | 重复方法 | 共同结构 |
|---|---|---|
| 状态回写 | `UPDATE_INVOICE_STATUS`、`UPDATE_PREPAY_INVOICE_STATUS`、`UPDATE_PREPAY_APPLY_STATUS`、`UPDATE_PAY_SCHED_STATUS` | `UPDATE 中间表 SET INT_STATUS/INT_MES/REQUEST_ID/... WHERE ID=? AND (版本锁条件)` |
| 锁抢占 | `FREEZE_REIMB_INVOICE_DATA`、`FREEZE_PREPAY_INVOICE_DATA`、`FREEZE_PREPAY_APPLY_DATA`、`FREEZE_PAY_SCHEDULE_DATA` | `OPEN FOR UPDATE NOWAIT + BULK COLLECT + FORALL UPDATE OBJECT_VERSION_NUMBER=2` |
| 锁释放 | `RELEASE_REIMB_INVOICE_LOCK`、`RELEASE_PREPAY_INVOICE_LOCK`、`RELEASE_PREPAY_APPLY_LOCK`、`RELEASE_PAY_SCHEDULE_LOCK` | `UPDATE WHERE OBJECT_VERSION_NUMBER=2 AND REQUEST_ID=本请求` + 自治事务 |
| Lock Request ID | `GET_REIMB_LOCK_REQUEST_ID`、`GET_PREPAY_LOCK_REQUEST_ID`、`GET_PREPAY_APPLY_LOCK_REQUEST_ID`、`GET_PAY_SCHED_LOCK_REQUEST_ID` | 代码完全相同，返回 `NVL(FND_GLOBAL.CONC_REQUEST_ID, -1*SID)` |

**优化建议**：

- `GET_*_LOCK_REQUEST_ID` 四个函数代码完全一致，**合并为 1 个** `GET_LOCK_REQUEST_ID`（或放到 UTIL 包），立即减少 30~50 行
- 状态回写设计通用过程：`UPDATE_INTF_STATUS(P_TABLE_NAME, P_PK_NAME, P_PK_VALUE, P_STATUS, ...)`，或四个专用过程内部调用一个私有 "compose msg" 辅助过程
- 锁抢占/释放：保守做法只抽「日志 + 异常捕获 + 自治事务骨架」这一层，每个表保留极短的 `FREEZE_xx_DATA` 作为游标持有者

---

### 3.2 AP 发票头行 INSERT 重复结构

`PROCESS_ONE_REIMB_INVOICE` 和 `PROCESS_ONE_PREPAY_INVOICE` 中都用大段 `INSERT INTO AP_INVOICES_INTERFACE` / `AP_INVOICE_LINES_INTERFACE` 列清单；列顺序不同但语义完全相同。

**优化建议**：将 AP 开放接口写入封装为私有过程（如 `INSERT_AP_IFACE_HDR(P_REC IN XX_REC_TYPE)`），以 `%ROWTYPE` 或 PL/SQL RECORD 传参，减少几百行重复。

---

### 3.3 可空参数过滤语义不统一

**现状**：V1.4（2026-05-10）已将 `COL = NVL(P, COL)` 统一改为 `((P IS NULL AND COL IS NOT NULL) OR COL = P)`（改善索引选择），已体现在 `C_INVOICES_H`、`CUR_LOCK_REIMB`、`CUR_INS_SCHEDULE_HEADERS` 等位置。

**仍有风险点**：

- `CUR_INS_SCHEDULE_LINES` 的 `(CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)`
- `GET_PAY_SCHED_CROSS_AMOUNT` 使用 `(P IS NULL OR COL=P)`——**允许 COL 为 NULL**

**风险**：V1.4 改写语义是**不允许 COL 为 NULL**，两套语义并存，必须确认每处「业务是否需要放行空值」。

**建议**：

1. 先输出清单（参数名 → 涉及列 → 语义差异）
2. 让业务方逐条确认「空值是否允许参与」
3. 再统一改写
4. 属于「看似等价实则不等价」的典型坑

---

### 3.4 PL/SQL 循环内逐行 SELECT，未利用 BULK COLLECT

**证据**：

- `PROCESS_ONE_REIMB_INVOICE` 行循环内 `FOR R_INVOICES_L IN C_INVOICES_L(...)` 每行做 `EXECUTE IMMEDIATE V_ACCOUNT_LIST_SQL` + `FND_FLEX_EXT.GET_CCID`（GET_CCID 内部有大量 SQL）
- `CREATE_PAY_SCHEDULE` 内两层嵌套游标 FOR

**优化建议（业务不变）**：

- 在单张发票内，行数较多（几十~几百）时，先 `BULK COLLECT` 行到 PL/SQL 集合
- 使用单次 SQL 批量拼接段值，再批量调用 GET_CCID
- 对中间表 INSERT 改为 `FORALL ... INSERT`（注意兼容 EXCEPTION 捕获）

---

### 3.5 硬编码的业务数字 `P_ORG_ID NOT IN (152, 124, 158)`

**证据**（约 3200 行附近 `PROCESS_ONE_REIMB_INVOICE`）：

```sql
IF NVL(L_IF_BW, 'N') = 'Y' AND P_ORG_ID NOT IN (152, 124, 158) THEN
   CUX_AP_INVOICE_BW_PKG.UPDATE_BW_INVOICE(...);
```

**问题**：业务实体 ID 写死在代码里，扩展新公司时需要改包。

**优化建议**：将 152/124/158 移到 `FND_LOOKUP_VALUES`（如 `CUX_BW_INVOICE_EXCLUDE_OU`）或 `CUX_HEC_CONFIG` 配置表，通过 lookup 动态判定。

---

### 3.6 日志调用冗长

**现状**：每次日志都要传三个参数：

```sql
CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG          => '...',
                                     P_MODULE       => 'XXX',
                                     P_PACKAGE_NAME => G_PKG_NAME);
```

**优化建议**：

- `G_PKG_NAME` 作为包级常量
- 在 UTIL_PKG 中增加重载 `LOG_MSG(P_MSG, P_MODULE)`，默认 `P_PACKAGE_NAME` 由调用栈自动推断（`DBMS_UTILITY.FORMAT_CALL_STACK`）
- 或 UTIL_PKG 初始化时 `SET_CONTEXT('CUX_PROCESS_DOC_HEC_PCK')`
- 整包日志调用可减少 2000+ 次字符

---

### 3.7 旧式逗号联接 + `(+)` 外连接

**证据**：

- `GET_ERROR_MSG` 游标、`GET_PREPAY_REMAIN`、`PROCESS_ONE_REIMB_INVOICE` 多处使用 `FROM A, B, C WHERE A.X=B.Y(+)` 语法
- 与现代 `LEFT JOIN / INNER JOIN` 混用

**优化建议**：统一改为 ANSI JOIN。改写必须确保结果完全等价：

- 涉及 `(+)` 的关联 + WHERE 过滤要判断过滤条件属于「保留表」还是「内部表」
- 涉及 `MINUS / UNION ALL` 的结构保持原顺序



---

## 四、低优先级问题（风格 / 小隐患）

### 4.1 SUBSTR 与 SUBSTRB 混用

规则要求统一使用 `SUBSTRB`（字节），但 `UPDATE_PAY_SCHED_STATUS` 中：

```sql
X_RETURN_MSG := SUBSTR(SQLERRM, 1, 2000);
```

应改为 `SUBSTRB(SQLERRM, 1, 2000)`，确保多字节字符不溢出目标列。

### 4.2 变量命名不统一

- `V_xxx`（过程局部）、`L_xxx`（方法局部）、`X_xxx`（OUT 参数）、`P_xxx`（IN 参数）交替使用
- 同一过程内混淆，如 `PROCESS_ONE_REIMB_INVOICE` 里 `V_VENDOR_ID` 和 `L_VENDOR_ID` 同时存在

### 4.3 注释版本记录规范执行不彻底

- 规则 4.2 要求每次修改单行代码都追加 `v1.x 修改说明`
- 实际很多地方没加，如 `GET_VENDOR_INFO`
- `CREATE_PAY_SCHEDULE` 历史注释仍是 `2016-10-13 sery Creation`，期间的改动（V1.4 相关调整）都未追加到方法头注释

### 4.4 用户异常命名不规范

- `ERROR1_EXP` 命名无语义
- 建议按业务分类：`E_DATA_ERROR`、`E_VENDOR_INVALID`、`E_PERIOD_CLOSED` 等

### 4.5 子过程默认 COMMIT，事务边界不清

- `UPDATE_INVOICE_STATUS` 等方法默认 `P_DO_COMMIT='Y'`
- 主入口对单张发票整体失败时，已 COMMIT 的部分无法回滚
- V1.3 虽然增加了 `P_DO_COMMIT`，但默认值仍为 'Y'
- 建议长期往「主入口统一控制事务」方向演进，子过程默认 `'N'`（需业务方确认）

### 4.6 两个日志通道并存

- `LOG_PAY_SCHEDULE` 与 `CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG` 并存
- 代码阅读时需同时知道两个日志方法
- 建议统一收敛到 UTIL_PKG

---

## 五、性能排查建议清单（需生产环境验证）

以下 SQL 建议在生产用真实数据做执行计划核查（可用 `analyze_performance` 工具）：

1. `GET_PREPAY_REMAIN` 的 `P_TYPE='PRE'` 分支——6 层嵌套子查询
2. `CREATE_PAY_SCHEDULE` 的 `CUR_INS_SCHEDULE_HEADERS`（DISTINCT + 三表 JOIN）
3. `FREEZE_*` 游标在 `CUX_REIMB_INVOICE_H`、`CUX_CHECKS_REQUEST_H`、`CUX_ERP_PREPAY_NUM_APPLY`、`CUX_PAYMENT_SCHEDULES` 上的 `FOR UPDATE NOWAIT`
   - **建议确认这些表在 `(SOURCE, INT_STATUS, OBJECT_VERSION_NUMBER)`、`(REQUEST_ID)` 上有复合索引**
4. `RELEASE_STALE_INTERFACE_LOCKS` 的 `NOT EXISTS (FND_CONCURRENT_REQUESTS)`，在 FCR 大表上可能走全表扫描
5. `PROCESS_ONE_REIMB_INVOICE` 中获取 `L_IF_BW` 的值集查询（`FND_FLEX_VALUES_VL + FND_FLEX_VSET_V`），同一张发票走两次（已导入分支 + 正常分支），可合并

---

## 六、优化建议分阶段实施计划

| 阶段 | 范围 | 风险 | 预期收益 |
|---|---|---|---|
| **阶段 1（低风险，纯清理）** | 3.1、3.6、4.1、4.2、4.4 条：合并 4 个 `GET_LOCK_REQUEST_ID` → 1 个；日志参数精简；SUBSTR 统一 SUBSTRB；变量命名规范化；异常命名 | 低 | 代码量减少 200~300 行，可维护性显著提升 |
| **阶段 2（中风险，需回归测试）** | 2.3、3.5、4.3 条：精确异常处理（`NO_DATA_FOUND` / `TOO_MANY_ROWS`）；硬编码改配置；注释规范补齐 | 中 | 生产排障时效提升；配置化后扩展公司不改代码 |
| **阶段 3（中高风险，需业务 + 性能回归）** | 2.2、2.4、2.5、3.4、3.7 条：HEC OU 视图/基于函数索引；`GET_PREPAY_REMAIN` 精简；`GET_REQUEST_ARGUMENT` 合并；ANSI JOIN；BULK COLLECT | 中高 | SQL 计划稳定性提升，执行时间可能明显下降 |
| **阶段 4（高风险，纯重构）** | 2.1、3.2、4.5 条：超长过程拆分；AP 接口 INSERT 抽取；事务边界收敛 | 高 | 单元测试可行，长期维护成本大幅下降 |

---

## 七、技术红线（必须遵守）

对照 `oraclerules.md` 规则 1，所有优化都必须满足：

- **禁止改变原业务逻辑**
- **禁止使用简化版代码替代原业务代码**
- **每段代码都要有必要的业务注释和技术注释**
- **优化后必须对比前后代码的业务逻辑是否变化**
- **如存在逻辑变化，必须明确说明**

落地时必须做到：

1. 改写前后跑同一组测试数据，对比中间表与 AP 正式表的差异行数、金额 HASH：
   - `CUX_REIMB_INVOICE_H`、`CUX_CHECKS_REQUEST_H`、`CUX_ERP_PREPAY_NUM_APPLY`、`CUX_PAYMENT_SCHEDULES`
   - `AP_INVOICES_ALL`、`AP_PAYMENT_SCHEDULES_ALL`
2. **第 3.3 条**的「V1.4 空值语义变更」需业务方**逐条**确认
3. `GET_PREPAY_REMAIN` 去掉 `AP_TAX_CODES` 外连接这类「看似无影响」的改动，必须在 SIT 用真实数据做**行级 MD5 比对**
4. 所有修改方法必须按注释规范追加修改记录（版本号 + 日期 + 修改人 + 修改说明）
5. 所有修改位置必须补充 `CUX_COMMON_UTL.LOG_MSG` 调试日志

---

## 八、附录：问题索引

| 问题编号 | 问题简述 | 优先级 | 所属阶段 |
|---|---|---|---|
| 2.1 | 超长过程，违反单一职责 | 高 | 阶段 4 |
| 2.2 | 游标反复使用 REGEXP_LIKE + TO_NUMBER 函数 | 高 | 阶段 3 |
| 2.3 | EXCEPTION WHEN OTHERS 异常处理过粗 | 高 | 阶段 2 |
| 2.4 | GET_PREPAY_REMAIN 潜在 Bug + SQL 复杂度高 | 高 | 阶段 3 |
| 2.5 | GET_REQUEST_ARGUMENT 性能与安全隐患 | 高 | 阶段 3 |
| 3.1 | 大量重复代码（状态回写/锁抢占/锁释放） | 中 | 阶段 1 |
| 3.2 | AP 发票头行 INSERT 重复结构 | 中 | 阶段 4 |
| 3.3 | 可空参数过滤语义不统一 | 中 | 阶段 2 |
| 3.4 | 循环内逐行 SELECT，未利用 BULK COLLECT | 中 | 阶段 3 |
| 3.5 | 硬编码业务数字 | 中 | 阶段 2 |
| 3.6 | 日志调用冗长 | 中 | 阶段 1 |
| 3.7 | 旧式逗号联接 + (+) 外连接 | 中 | 阶段 3 |
| 4.1 | SUBSTR 与 SUBSTRB 混用 | 低 | 阶段 1 |
| 4.2 | 变量命名不统一 | 低 | 阶段 1 |
| 4.3 | 注释版本记录不彻底 | 低 | 阶段 2 |
| 4.4 | 用户异常命名不规范 | 低 | 阶段 1 |
| 4.5 | 子过程默认 COMMIT，事务边界不清 | 低 | 阶段 4 |
| 4.6 | 两个日志通道并存 | 低 | 阶段 1 |

---

*文档结束*
