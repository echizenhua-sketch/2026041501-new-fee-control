# HEC 单据处理 SQL 脚本目录说明

本目录按正式上线、核查、回滚、测试和临时开发用途拆分，避免生产上线时误执行造单或清理类脚本。

## 目录用途

| 目录 | 用途 | 生产上线是否直接执行 |
|---|---|---|
| `release/` | 正式上线变更脚本，包含表字段、索引、备份表、监控视图等对象变更 | 按上线顺序执行 |
| `precheck/` | 上线前检查、阻断项检查、执行计划和索引建议 | 只读检查为主，按需执行 |
| `postcheck/` | 上线后运维核查、陈旧锁预览 | 上线后或日常运维按需执行 |
| `rollback/` | 回滚和应急辅助脚本 | 仅异常回退或人工确认后执行 |
| `test/` | DEV/UAT 测试造单、验证和回归脚本 | 禁止作为生产上线脚本执行 |
| `dev_tmp/` | 临时数据复制、清理、历史专项处理脚本 | 禁止进入生产上线清单 |

## 生产上线建议

1. 先执行 `precheck/CUX_PROCESS_DOC_HEC_PCK_上线前阻断检查_sqlplus.sql`。
2. 按评审后的上线顺序执行 `release/` 下的正式变更脚本。
3. 上线后执行 `postcheck/` 下的核查脚本。
4. `rollback/` 仅在出现异常且人工确认回退范围后使用。
5. `test/` 和 `dev_tmp/` 只用于 DEV/UAT 或专项排障，不随生产上线执行。

## 风险提醒

- `test/debug_process_doc_hec_all_four_sqlplus.sql` 会真实写入 EMSTOERP 中间表并调用 AP 标准接口生成测试单据。
- `test/debug_process_*.sql` 脚本均可能调用正式处理过程，不能在生产环境随意执行。
- `dev_tmp/clone_p0_test_middata_sqlplus.sql` 和 `dev_tmp/cleanup_p0_test_data_sqlplus.sql` 是测试数据辅助脚本。
- `dev_tmp/cleanup_cux_reimb_invoice_h_2014_2016_duplicates_sqlplus.sql` 是历史数据专项清理脚本，必须单独审批后才可使用。
- `release/CUX_PROCESS_DOC_HEC_PCK_公司编码索引优化_sqlplus.sql` 默认只预览；只有确认执行计划收益后，才可设置 `P_EXECUTE_DDL=Y` 执行 DDL。
