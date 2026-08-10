# CUX_BAL_JE_LINES_CACHE 缓存设计（GET_BAL_JE_LINES 只读缓存）

## 结论

`APPS.CUX_DATABASE_HEC_PKG_V2.GET_BAL_JE_LINES` 从 19s 级实时重算改为**只读缓存表**：

- 命中 `CUX_BAL_JE_LINES_CACHE(STATUS='C')`：毫秒级直接返回缓存报文。
- 未命中：返回空数组 `[]`（接口保持成功语义），并**自动提交刷新并发请求** `CUXBALJECACHEREFRESH`。
- 刷新由 `APPS.CUX_PROC_BAL_JE_LINES_CACHE_PKG.REFRESH_CACHE` 重算并原子替换缓存。

## 数据流

```text
GET_BAL_JE_LINES(期间, 公司)
  ├─ 命中 C 行 ──> 直接返回缓存 JSON
  └─ 未命中 ──> 插入占位行(P/RUNNING) ──> 提交并发请求 CUXBALJECACHEREFRESH
                                       └─> 返回 '[]'
CUXBALJECACHEREFRESH(REQUEST/ONLINE_TRIGGERED)
  └─ 重算 CUX_GL_BAL_JE_LINES_V + 排除口径 ──> 原子替换(P->O->C) ──> COMMIT
```

## 缓存表

`CUX.CUX_BAL_JE_LINES_CACHE`（DDL：`table/CUX_BAL_JE_LINES_CACHE.sql`）

- 缓存键：`PERIOD_NAME + COMPANY_CODE`（公司为空用 `'ALL'`，Oracle 唯一索引 NULL 不参与唯一约束）。
- 唯一索引：`CUX_BAL_JE_LINES_CACHE_U1(PERIOD_NAME, COMPANY_CODE)`。
- 状态：`C`=当前有效（接口只读 C）；`P`=在线未命中占位；`O`=刷新替换中。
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

## 自动提交防重

- 未命中时先清理过期占位行（P/O 且非 30 分钟 RUNNING），再插入 `P/RUNNING` 占位行；
  唯一键保证同一期间+公司仅一个刷新在途，`DUP_VAL_ON_INDEX` 即跳过提交。
- 提交成功回写真实 `REFRESH_REQUEST_ID`；提交失败删除占位行，避免占用缓存键。
- 刷新包互斥检查只统计 `STATUS='O'` 的真实刷新，`P` 占位行不阻塞自身请求。
- 刷新失败回滚并标记 `REFRESH_STATUS=FAILED`（只标记 RUNNING 行，不误标有效 C 行）。

## 新鲜度口径（业务确认）

- 接口只返回缓存内数据；GL 过账后到下一次刷新前，接口返回旧数据。
- 刷新触发：未命中自动提交 + 手工跑数 + 可加入定时调度（GL 过账完成后触发/每日）。

## 一致性保障

- 刷新包游标与 JSON 拼装与主包历史口径逐字一致（发布前做归一化比对）。
- 后续调整过滤口径（如排除费控 AP 发票）必须同步刷新包与主包文档，并跑一致性验证。

## 验证

- `sql/precheck/precheck_cux_bal_je_cache_refresh_sqlplus.sql`
- `sql/test/test_cux_bal_je_cache_refresh_sqlplus.sql`
- `sql/postcheck/postcheck_cux_bal_je_cache_refresh_sqlplus.sql`