# 新费控上线 SQL 执行目录

本目录按当前新费控系统上线顺序整理可执行 SQL/SQLPlus/PCK 脚本。

## 使用说明

1. `010_` 到 `180_` 前缀表示建议执行顺序。
2. `.pck` 包文件已按原内容复制为 `.pck.sql`，便于 `install.cfg` 的 `data` 步骤按 `*.sql` 识别。
3. 原始 `.pck` 文件另保留在 `compile/code/package`，用于源码归档和人工核对。
4. 多个 SQLPlus 脚本自身包含 `EXIT;`，因此 `install.cfg` 中 `data.SqlInBatch` 已设置为 `N`，避免拼接到同一个 SQLPlus 会话后中途退出。
5. `125_release_alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 执行，避免新版包引用 `CUX_REIMB_INVOICE_H`、`CUX_REIMB_INVOICE_L` 新增列时目标库缺字段。
6. `126_release_alter_cux_reimb_invoice_l_process_fields_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免接收包和处理包引用 `CUX_REIMB_INVOICE_L.PROCESS_STATUS/PROCESS_MSG` 时目标库缺字段。
7. `127_release_alter_cux_checks_request_l_process_msg_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免接收包和处理包引用 `CUX_CHECKS_REQUEST_L.PROCESS_MSG` 时目标库缺字段。
8. `123_table_CUX_ERP_PREPAY_NUM_UPAPPLY.sql`、`124_table_CUX_HEC_GL_INTERFACE.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 执行，避免接收包引用缺失中间表和序列导致编译失败。
9. `180_release_CUX_PROCESS_DOC_HEC_PCK_公司编码索引优化_sqlplus.sql` 默认只预览，不直接创建索引；如需执行 DDL，应先在脚本内显式确认参数。

## 范围边界

- `release/` 正式上线脚本已复制到本目录。
- `precheck/`、`postcheck/`、`rollback/`、`test/`、`dev_tmp/` 未复制到本目录，避免被误作为生产上线脚本执行。
- 上线前仍需按 README 要求查询 `ALL_OBJECTS` 和 `ALL_ERRORS` 验证对象状态。
