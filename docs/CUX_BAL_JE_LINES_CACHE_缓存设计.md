# CUX_BAL_JE_LINES_CACHE 缓存设计（GET_BAL_JE_LINES 实时查询 + 同步持久化）

## 结论

`APPS.CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES` 每次以实时游标作为接口返回数据源，并同步刷新缓存主表和明细表：

- 实时查询 `CUX_GL_BAL_JE_LINES_V`，按期间、公司、过账状态和费控排除口径生成返回 JSON。
- 返回 JSON 生成成功后，同步调用 `APPS.CUX_PROC_BAL_JE_LINES_CACHE_PKG.REFRESH_CACHE(P_MODE='ONLINE')`。
- 刷新过程原子替换 `CUX_BAL_JE_LINES_CACHE`，并同步重建 `CUX_BAL_JE_LINES_DTL`。
- 刷新过程抛出异常时，接口进入统一异常处理并返回失败，不返回假成功。

## 数据流

```text
GET_BAL_JE_LINES(期间, 公司)
  ├─ 实时游标查询 CUX_GL_BAL_JE_LINES_V
  ├─ 生成并直接返回实时 JSON
  └─ 同步调用 REFRESH_CACHE(ONLINE)
       ├─ 重算同口径游标
       ├─ 原子替换 CUX_BAL_JE_LINES_CACHE
       ├─ 同事务写入 CUX_BAL_JE_LINES_DTL
       └─ COMMIT；异常则接口失败
```

## 缓存表

`CUX.CUX_BAL_JE_LINES_CACHE`（DDL：`table/CUX_BAL_JE_LINES_CACHE.sql`）

- 缓存键：`PERIOD_NAME + COMPANY_CODE`（公司为空用 `'ALL'`，Oracle 唯一索引 NULL 不参与唯一约束）。
- 唯一索引：`CUX_BAL_JE_LINES_CACHE_U1(PERIOD_NAME, COMPANY_CODE)`。
- 状态：`C`=当前有效持久化结果；`O`=刷新替换中；历史未命中流程遗留的 `P` 行不再由接口创建。
- 刷新状态：`RUNNING / SUCCESS / FAILED`；30 分钟 RUNNING 窗口作用户互斥。

## 并发程序

| 项 | 值 |
|---|---|
| 可执行 | `CUX_BAL_JE_CACHE_REFRESH`（PL/SQL Procedure） |
| 程序短名 | `CUXBALJECACHEREFRESH` |
| 入口 | `CUX_PROC_BAL_JE_LINES_CACHE_PKG.REFRESH_CACHE` |
| 参数 | `P_PERIOD_NAME`(必填)、`P_COMPANY_CODE`(可选)、`P_MODE`(默认 REQUEST) |
| 请求组 | `CUX_EBS_TO_BI`(2887, 自动提交) + `All Reports`(1, 手工跑数) |
| 提交用户 | `FEEDER SYSTEM` + 职责 `101_EBS数据推送` |

注册脚本：`sql/release/register_cux_bal_je_cache_refresh_sqlplus.sql`（幂等可重跑）。

## 同步刷新与并发保护

- `GET_BAL_JE_LINES` 不再读取已有缓存作为返回数据，也不再插入在线未命中占位行或自动提交并发请求。
- 接口生成实时返回后同步调用 `REFRESH_CACHE(P_MODE='ONLINE')`，由刷新包负责原子替换缓存行和同步写入明细行。
- 刷新包保留同一期间+公司的并发保护；已有刷新进行时沿用现有互斥逻辑，避免并发重算破坏缓存原子性。
- 刷新失败回滚缓存和明细表变更，并由主接口统一返回失败状态。

## 新鲜度口径（业务确认）

- 接口返回值以本次实时游标结果为准，不受历史缓存新鲜度影响。
- 本次调用成功完成后，缓存主表和明细表同步更新为本次刷新结果。
- 并发刷新期间可能沿用已有刷新结果，但接口本身仍直接返回本次实时游标数据。

## 一致性保障

- 刷新包游标与 JSON 拼装与主包历史口径逐字一致（发布前做归一化比对）。
- 后续调整过滤口径（如排除费控 AP 发票）必须同步刷新包与主包文档，并跑一致性验证。

## 验证

- `sql/precheck/precheck_cux_bal_je_cache_refresh_sqlplus.sql`
- `sql/test/smoke_get_bal_je_lines_cache_sqlplus.sql`
- `sql/test/test_cux_bal_je_cache_refresh_sqlplus.sql`
- `sql/postcheck/postcheck_cux_bal_je_cache_refresh_sqlplus.sql`
