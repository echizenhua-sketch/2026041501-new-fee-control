# 新费控上线 SQL 执行目录

本目录按当前新费控系统上线顺序整理可执行 SQL/SQLPlus/PCK 脚本。

## 使用说明

1. `010_` 到 `240_` 前缀表示建议执行顺序。
2. `.pck` 包文件已按原内容复制为 `.pck.sql`，便于 `install.cfg` 的 `data` 步骤按 `*.sql` 识别。
3. 原始 `.pck` 文件另保留在 `compile/code/package`，用于源码归档和人工核对。
4. 多个 SQLPlus 脚本自身包含 `EXIT;`，因此 `install.cfg` 中 `data.SqlInBatch` 已设置为 `N`，避免拼接到同一个 SQLPlus 会话后中途退出。
5. `045_release_CUX_REIMB_INVOICE_H_GROUP_ID_nullable.sql`、`046_release_CUX_REIMB_INVOICE_H_EMS_INVOICE_nullable.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免中间表约束与接收、处理逻辑不一致。
6. `051_release_cleanup_cux_reimb_invoice_dup_bg260600092_sqlplus.sql` 必须先于 `052_release_CUX_REIMB_INVOICE_H_dedup_unique_index_sqlplus.sql` 执行，先清理 N_HEC 重复接收数据，再按新口径重建唯一索引。
7. `125_release_alter_cux_reimb_invoice_receive_po_fields_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 执行，避免新版包引用 `CUX_REIMB_INVOICE_H`、`CUX_REIMB_INVOICE_L` 新增列时目标库缺字段。
8. `126_release_alter_cux_reimb_invoice_l_process_fields_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免接收包和处理包引用 `CUX_REIMB_INVOICE_L.PROCESS_STATUS/PROCESS_MSG` 时目标库缺字段。
9. `127_release_alter_cux_checks_request_l_process_msg_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免接收包和处理包引用 `CUX_CHECKS_REQUEST_L.PROCESS_MSG` 时目标库缺字段。
10. `128_release_alter_cux_reimb_invoice_l_match_quantity_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免接收包和处理包引用 `CUX_REIMB_INVOICE_L.MATCH_QUANTITY` 时目标库缺字段。
11. `129_release_alter_cux_erp_prepay_num_apply_source_sqlplus.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，确保发票核销接收和处理逻辑引用 `SOURCE=N_HEC` 前目标库已有字段。
12. `123_table_CUX_ERP_PREPAY_NUM_UPAPPLY.sql`、`124_table_CUX_HEC_GL_INTERFACE.sql` 必须先于 `130_pkg_CUX_DOC_HEC_PCK.pck.sql` 执行，避免接收包引用缺失中间表和序列导致编译失败。
13. `145_release_create_cux_hec_po_rcv_match_qty_sqlplus.sql` 必须先于 `150_pkg_CUX_PROCESS_DOC_HEC_UTIL_PKG.pck.sql` 和 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免工具包和处理包引用 PO 接收数量预占表时目标库缺对象。
14. `151_release_add_cux_payment_schedules_aps_payment_num_sqlplus.sql` 必须先于 `152_pkg_CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck.sql` 和 `156_pkg_CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck.sql` 执行，避免两个包引用 `CUX_PAYMENT_SCHEDULES.APS_PAYMENT_NUM` 时目标库缺字段。
15. `152_pkg_CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用付款确认独立包时目标库缺对象。
16. `153_pkg_CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用 0 金额付款独立包时目标库缺对象。
17. `154_pkg_CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用取消核销独立包时目标库缺对象。
18. `155_pkg_CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用预付款核销独立包时目标库缺对象。
19. `156_pkg_CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用付款计划独立包时目标库缺对象。
20. `157_pkg_CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用预付款发票独立包时目标库缺对象。
21. `158_pkg_CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.pck.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免入口包包装调用应付发票独立包时目标库缺对象。
22. `155_release_add_cux_reimb_invoice_h_credit_zero_pay_cols_sqlplus.sql` 必须先于 `160_pkg_CUX_PROCESS_DOC_HEC_PCK.pck.sql` 执行，避免处理包引用 `CUX_REIMB_INVOICE_H.CREDIT_ZERO_PAY_STATUS/CREDIT_ZERO_PAY_MSG` 时目标库缺字段。
23. `180_release_CUX_PROCESS_DOC_HEC_PCK_公司编码索引优化_sqlplus.sql` 默认只预览，不直接创建索引；如需执行 DDL，应先在脚本内显式确认参数。
24. `200_release_create_cux_hec_vendor_bank_upd_tables_sqlplus.sql`、`210_release_import_cux_hec_vendor_bank_upd_stg_data_sqlplus.sql`、`220_release_update_cux_hec_vendor_bank_account_sqlplus.sql` 是供应商银行账号修正专项脚本：`210_` 会清空并导入暂存表，`220_` 会备份并更新 `IBY_EXT_BANK_ACCOUNTS`，生产执行前必须确认业务审批、执行窗口和回退预案。
25. `230_release_comment_cux_account_cash_relation_attr1_sqlplus.sql` 维护 `CUX_ACCOUNT_CASH_RELATION.ATTRIBUTE1` 字段备注为“费控费用编码”。
26. `240_release_alter_cux_account_cash_relation_unique_indexes_attr1_sqlplus.sql` 调整 `CUX_ACCOUNT_CASH_RELATION` 费用编码相关唯一索引。
27. `sql/release/fix_payment_confirm_acl_20260617_sqlplus.sql` 需要 SYS/DBA 用户执行，不纳入本目录的 APPS 自动安装步骤。
28. `245_alter_cux_hec_gl_interface_add_receipt_cols_sqlplus.sql` 为 `CUX_HEC_GL_INTERFACE` 新增 `CASH_RECEIPT_ID`/`RECEIPT_NUMBER` 两列，**必须先于 `263_pkg_CUX_BAD_DEBT_TO_REC_PKG.pck.sql` 执行**，否则包体引用新列会编译失败。
29. 坏账收款（V2.2）执行顺序：`259_table_CUX_BAD_DEBT_REC_CTRL.sql` → `260_table_CUX_BAD_DEBT_REC_LINE.sql` → `261_view_CUX_BAD_DEBT_REC_V.sql` → `262_release_add_cux_hec_gl_interface_n4_sqlplus.sql` → `263_pkg_CUX_BAD_DEBT_TO_REC_PKG.pck.sql` → `264_release_register_cux_bad_debt_to_rec_sqlplus.sql`。包必须先于注册脚本编译，否则并发程序指向的 `CUX_BAD_DEBT_TO_REC_PKG.MAIN` 不存在。
30. `sql/rollback/rollback_cux_bad_debt_rec_sqlplus.sql` **禁止**复制到本目录：本目录 `*.sql` 会被 `install.cfg` 按文件名升序自动执行，回滚脚本含 `DROP TABLE/VIEW`，误放会导致安装结束后对象被删除。

## 范围边界

- `release/` 正式上线脚本已复制到本目录。
- `precheck/`、`postcheck/`、`rollback/`、`test/`、`dev_tmp/` 未复制到本目录，避免被误作为生产上线脚本执行。
- 上线前仍需按 README 要求查询 `ALL_OBJECTS` 和 `ALL_ERRORS` 验证对象状态。
