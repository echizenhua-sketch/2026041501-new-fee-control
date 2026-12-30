---
comet_change: create-zero-payment-for-credit-invoice
role: technical-design
canonical_spec: openspec
---

# HEC 反冲发票 0 金额付款设计

## 背景

HEC 反冲贷项发票已经可以生成 AP 发票，但缺少一个独立请求把反冲发票和对应正数发票在 AP 侧通过一张 0 金额付款关联起来。本设计只处理单张反冲发票，不改 HEC 发票接收、AP 发票生成、资金系统付款回写等既有流程。

## 推荐方案

在 `CUX_PROCESS_DOC_HEC_PCK` 新增并发入口，例如 `PROCESS_CREDIT_ZERO_PAYMENT`，参数为公司编码和反冲发票号码。入口负责参数规范化、单据校验、虚拟银行和期间校验、重复防护、AP 0 金额付款创建、结果回写。

不改 `CUX_AP_PAYMENT_TO_HFM_PKG.CREATE_PAYMENT`。该包属于资金系统回写链路，本需求是 ERP 内部反冲付款关联，混用会扩大影响面。

## 处理流程

1. 入口规范化参数，去掉 `CHR(0)` 和空白字符。
2. 反冲发票号为空时直接失败，禁止全量处理。
3. 按公司编码映射 `HR_OPERATING_UNITS.SHORT_CODE` 到 EBS `ORG_ID`，初始化 AP 职责上下文。
4. 锁定单张 `CUX_REIMB_INVOICE_H` 反冲发票，要求：
   - `SOURCE = G_DOC_SOURCE`
   - `INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'`
   - `INT_STATUS = 'COMPLETE'`
   - `ATTRIBUTE3` 不为空
5. 用反冲发票号和 `ATTRIBUTE3` 找 AP 正负发票。
6. 校验正负发票同 OU、同供应商、同供应商地点、同币种、同账套；当前版本仅支持账套本位币，非本位币先阻断。
7. 锁定正负发票 AP 付款计划，校验两张发票待付余额合计为 0。
8. 校验重复创建：通过本功能写入的 `AP_CHECKS_ALL.ATTRIBUTE_CATEGORY` 标记和 `AP_INVOICE_PAYMENTS_ALL` 联查，确认两张发票未被本功能付款关联过。
9. 按 `<公司编码>虚拟银行-应付总账中转` 查询当前 OU 有效内部银行账户和付款文档。
10. 使用 `SYSDATE` 作为付款日期，校验 AP 期间打开。
11. 创建一张 `AP_CHECKS_ALL.AMOUNT = 0` 付款头。
12. 写付款历史。
13. 创建两条 `AP_INVOICE_PAYMENTS_ALL`：
    - 正数发票行金额为正数待付余额。
    - 反冲发票行金额为负数待付余额。
    - 两行使用同一 `CHECK_ID`，合计为 0。
14. 更新两张发票的 `AP_PAYMENT_SCHEDULES_ALL` 和 `AP_INVOICES_ALL` 付款状态。
15. 创建付款会计事件。
16. 成功或失败都回写 `CUX_REIMB_INVOICE_H` 新增的反冲付款状态和消息字段。

## 数据标记

`CUX_REIMB_INVOICE_H` 新增两个字段：

- `CREDIT_ZERO_PAY_STATUS`：记录 `SUCCESS` 或 `ERROR`。
- `CREDIT_ZERO_PAY_MSG`：记录付款引用或失败原因。

该状态只表示反冲 0 金额付款处理结果，不改原发票接收 `INT_STATUS`，避免把已完成接收的发票状态覆盖掉。

AP 付款头建议使用：

- `AP_CHECKS_ALL.ATTRIBUTE_CATEGORY = 'CUX_HEC_CREDIT_ZERO_PAYMENT'`
- `ATTRIBUTE1` 记录反冲发票号。
- `ATTRIBUTE2` 记录正数发票号。
- `ATTRIBUTE3` 记录 `CUX_REIMB_INVOICE_H.INVOICE_INTERFACE_ID` 或请求号。

具体字段长度和已有占用在 build 前用 UAT 元数据确认。

## 风险

- EBS 对 0 金额付款、负数付款行、付款会计事件可能有隐藏限制，必须用 UAT 样本验证。
- 虚拟银行命名不一致会导致失败；设计不做模糊兜底，只输出期望账户名。
- 如果正负发票已部分付款，必须按当前待付余额校验合计为 0，不能按原始发票金额强行创建付款。
- 非本位币付款需要补充汇率和本位币金额处理；当前版本先阻断，避免生成错误基础金额。
- 并发请求同时处理同一组发票可能重复占用付款计划；创建付款前必须锁定正负发票付款计划。
- 当前 DEV/UAT MCP 元数据连接曾返回 `ORA-12514`，build 前必须恢复后再确认列和配置。

## 验证

- 静态检查：新增入口、空参数拦截、反冲类型校验、状态字段、重复防护标记、付款计划锁、本位币阻断、虚拟银行名称、期间校验均存在。
- 元数据预检：确认 `CUX_REIMB_INVOICE_H`、AP 付款表、银行账户表、期间表必要列。
- Git 闭环：源码提交并推送后再编译 UAT。
- UAT 编译：查询 `ALL_OBJECTS`、`ALL_ERRORS`。
- UAT 样本验证：验证 0 金额付款头、两条付款行、发票付款状态、付款计划余额、反冲状态字段。

## 附录 B：2026-12-30 正反票受控解冻（V1.6）

### B.1 发布结果

并发入口 `CUX_PROCESS_DOC_HEC_PCK.PROCESS_CREDIT_ZERO_PAYMENT` 不变。仅编译 `APPS.CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG` 包体，功能提交 `acccfa5`，合并提交 `089b9d3`。

| 环境 | 包体编译时间（数据库时间） | 包规范 / 包体 | ALL_ERRORS | 新增失效 |
| --- | --- | --- | ---: | ---: |
| UAT | 2026-12-30 16:51:55 | VALID / VALID | 0 | 0 |
| PROD | 2026-12-30 16:57:20 | VALID / VALID | 0 | 0 |

### B.2 执行与核验

分别通过 UAT、PROD 直连 Oracle MCP，以单条 DDL 执行已推送主分支的包体。两库原包体与 `3868d30` 对齐（生产旧版 154 个空行各有一个填充空格）；规范签名一致，未重新编译规范。两库新包体各 2,553 行，`ALL_SOURCE` 回读一致，归一化首行后与 `089b9d3` 逐行无差异；入口包与工具包保持有效，未创建辅助对象。

### B.3 业务范围

正数票、反冲票均按已锁定的非零余额计划逐行确认原始费控冻结来源，按拟解冻合计校验方向。来源不明、审计字段有变动、资金占用或其他暂挂时拒绝自动解冻。保留预付款、净额、防重、期间、银行及单据序列检查；校验全部通过后再解冻，和零金额付款在同一事务提交，异常先回滚再记录失败。未调整会计期间或取消预付款核销。

### B.4 验证及边界

本地三项合同检查和离线回滚模拟通过。UAT 无效公司编码按预期返回 `2`，未产生零金额付款。只读 SQL 样例 5/5 符合预期：正数票、历史空票次反冲票可匹配，非费控冻结、审计变更、票次冲突不匹配。

### B.5 运行观察

未手工提交付款请求，未做实单解冻或付款验证。生产 16:58:22 查询时，下一次全公司定时请求 `253198701` 计划于 17:22:22 执行；编译有效不代表存量单据符合付款条件。
