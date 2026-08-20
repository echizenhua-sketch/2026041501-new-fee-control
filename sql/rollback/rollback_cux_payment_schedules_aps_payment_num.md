# APS_PAYMENT_NUM 回滚说明

`EMSTOERP.CUX_PAYMENT_SCHEDULES.APS_PAYMENT_NUM` 是可空的系统内部关联字段。

回滚应用代码时，应先恢复改造前的付款计划包和付款确认包；字段本身保留，不影响旧代码。字段一旦产生业务数据，禁止自动执行 `DROP COLUMN`，避免丢失已建立的 CPS 到 APS 关联证据。

仅在确认字段从未被生产代码使用、字段值全部为空，并取得 DBA 与业务负责人书面确认后，才可由 DBA 单独评审以下语句：

```sql
ALTER TABLE EMSTOERP.CUX_PAYMENT_SCHEDULES DROP COLUMN APS_PAYMENT_NUM;
```

该语句不属于自动发布或自动回滚清单。
