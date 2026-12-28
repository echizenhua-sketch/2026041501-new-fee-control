CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_UTIL_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_UTIL_PKG
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   HEC 单据处理公共工具包，承载日志、异常上下文、
   *                    状态模型校验、安全日期转换和公司编码转换等低耦合能力。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created，工具层拆包第一阶段复制工具能力，
   *                                            暂不替换主业务包调用。
   *     V1.1     2026-07-15  liguanhua        PREPAY_APPLY 状态模型放开 VALIDATE_FAILED。
   *     V1.2     2026-07-15  liguanhua        阶段一：下沉职责初始化/用户解析/批清理/超时锁/员工供应商/接口错误汇总。
   *     V1.3     2026-07-25  echizen_hua      新增 GET_PO_RCV_OCCUPIED_QTY 只读预占查询，
   *                                            预占过程与写接口前预检共用同一占用口径。
   *     V1.5     2026-11-02  echizen_hua      修复分批开票双重扣减缺陷：GET_PO_RCV_OCCUPIED_QTY
   *                                            只统计 STATUS=NEW 的在途预占，COMPLETED 发票已
   *                                            反映在标准 RCV_TRANSACTIONS.QUANTITY_BILLED 中，
   *                                            避免在预占表被二次扣减（如 BG261002519 少开 81190）。
   *     V1.6     2026-12-28  echizen_hua      新增 RESOLVE_INVOICE_PUB_PRI_FLAG：对公单据(ATTRIBUTE12='1')
   *                                            按供应商银行账户付款属性(IBY_EXT_BANK_ACCOUNTS.ATTRIBUTE1)
   *                                            二次识别，若为对私('0')则返回 '0' 更新发票弹性域。
   *===============================================================*/

   G_PKG_NAME         CONSTANT VARCHAR2(30) := 'CUX_PROCESS_DOC_HEC_UTIL_PKG';
   G_DOC_SOURCE       CONSTANT VARCHAR2(30) := 'N_HEC';
   G_AP_IMPORT_SOURCE CONSTANT VARCHAR2(80) := 'CUX_EMS_INVOICE';

   G_STATUS_NEW             CONSTANT VARCHAR2(30) := 'NEW';
   G_STATUS_COMPLETE        CONSTANT VARCHAR2(30) := 'COMPLETE';
   G_STATUS_ERROR           CONSTANT VARCHAR2(30) := 'ERROR';
   G_STATUS_IMPORT_SUCCESS  CONSTANT VARCHAR2(30) := 'IMPORT_SUCCESS';
   G_STATUS_VALIDATE_FAILED CONSTANT VARCHAR2(30) := 'VALIDATE_FAILED';
   G_PAY_STATUS_UNPROCESS        CONSTANT VARCHAR2(30) := G_STATUS_NEW;
   G_PAY_STATUS_SUCCESS          CONSTANT VARCHAR2(30) := 'COMPLETED';
   G_PAY_STATUS_FAILED           CONSTANT VARCHAR2(30) := G_STATUS_ERROR;
   G_PAY_STATUS_LEGACY_UNPROCESS CONSTANT VARCHAR2(30) := 'UNPROCESS';
   G_PAY_STATUS_LEGACY_SUCCESS   CONSTANT VARCHAR2(30) := 'SUCCESS';
   G_PAY_STATUS_LEGACY_FAILED    CONSTANT VARCHAR2(30) := 'FAILED';
   G_RCV_MATCH_STATUS_NEW        CONSTANT VARCHAR2(30) := 'NEW';
   G_RCV_MATCH_STATUS_COMPLETED  CONSTANT VARCHAR2(30) := 'COMPLETED';
   G_RCV_MATCH_STATUS_ERROR      CONSTANT VARCHAR2(30) := 'ERROR';
   G_RCV_MATCH_TIMEOUT_HOURS     CONSTANT NUMBER := 2;

   /*===============================================================
   *    Program Name:   LOG_MSG
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   统一调用 CUX_COMMON_UTL.LOG_MSG 输出工具层日志；
   *                    P_PACKAGE_NAME 用于后续主包迁移时保持原调用方日志前缀。
   *    PARAMETER   :   ITEM                           DESC
                        P_MSG                          日志正文
                        P_MODULE                       模块名
                        P_PACKAGE_NAME                 调用包名，默认工具包名
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   PROCEDURE LOG_MSG(P_MSG          IN VARCHAR2,
                     P_MODULE       IN VARCHAR2 DEFAULT NULL,
                     P_PACKAGE_NAME IN VARCHAR2 DEFAULT G_PKG_NAME);

   /*===============================================================
   *    Program Name:   OUT_MSG
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   输出关键业务信息，统一委托 LOG_MSG，后续迁移时保持 OUT_MSG 语义。
   *    PARAMETER   :   ITEM                           DESC
                        P_MSG                          输出正文
                        P_PACKAGE_NAME                 调用包名，默认工具包名
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   PROCEDURE OUT_MSG(P_MSG          IN VARCHAR2,
                     P_PACKAGE_NAME IN VARCHAR2 DEFAULT G_PKG_NAME);

   /*===============================================================
   *    Program Name:   BUILD_ERROR_CONTEXT
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   统一拼接异常上下文，保留模块、业务键、请求 ID、
   *                    错误码、错误信息和调用栈，并按 2000 字节截断。
   *    PARAMETER   :   ITEM                           DESC
                        P_MODULE                       模块名
                        P_BIZ_KEY                      业务主键或单号
                        P_REQUEST_ID                   并发请求 ID
                        P_EXTRA_MSG                    额外排障信息
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   FUNCTION BUILD_ERROR_CONTEXT(P_MODULE     IN VARCHAR2,
                                P_BIZ_KEY    IN VARCHAR2 DEFAULT NULL,
                                P_REQUEST_ID IN NUMBER DEFAULT NULL,
                                P_EXTRA_MSG  IN VARCHAR2 DEFAULT NULL)
      RETURN VARCHAR2;

   /*===============================================================
   *    Program Name:   ASSERT_HEC_STATUS
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   统一校验 HEC 四类单据状态模型，防止非法状态进入重跑链路。
   *    PARAMETER   :   ITEM                           DESC
                        P_DOMAIN                       业务域
                        P_STATUS                       待校验状态
                        P_MODULE                       调用模块
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   PROCEDURE ASSERT_HEC_STATUS(P_DOMAIN IN VARCHAR2,
                               P_STATUS IN VARCHAR2,
                               P_MODULE IN VARCHAR2);

   /*===============================================================
   *    Program Name:   COMMIT_STATUS
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   状态回写专用提交入口，显式记录历史兼容提交点。
   *    PARAMETER   :   ITEM                           DESC
                        P_MODULE                       调用模块
                        P_REASON                       提交原因
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   PROCEDURE COMMIT_STATUS(P_MODULE IN VARCHAR2,
                           P_REASON IN VARCHAR2);

   /*===============================================================
   *    Program Name:   GET_SORT_DATE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   将 HEC 字符日期安全转换为排序日期；非法日期返回 4712-12-31。
   *    PARAMETER   :   ITEM                           DESC
                        P_DATE_TEXT                    HEC 字符日期
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   FUNCTION GET_SORT_DATE(P_DATE_TEXT IN VARCHAR2) RETURN DATE;

   /*===============================================================
   *    Program Name:   GET_ORG_ID
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   将中间表 ORG_ID 保存的公司编码 SHORT_CODE 转换为 EBS ORGANIZATION_ID。
   *    PARAMETER   :   ITEM                           DESC
                        P_COMPANY_CODE                 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_PROXY_USER                   调用来源用户或代理标识，仅用于日志
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created
     ===============================================================*/
   FUNCTION GET_ORG_ID(P_COMPANY_CODE IN NUMBER,
                       P_PROXY_USER   IN VARCHAR2 DEFAULT NULL) RETURN NUMBER;

   /*===============================================================
   *    Program Name:   RESERVE_PO_RCV_MATCH_QTY
   *    Author      :   echizen_hua
   *    Created     :   2026-06-24
   *    Purpose     :   按 PO 接收事务预占 HEC 应付发票数量匹配额度。
   *    Parameters  :
                        in     P_REQUEST_ID            -- 当前处理请求 ID
                        in     P_INVOICE_INTERFACE_ID  -- HEC 应付发票接口头 ID
                        in     P_INVOICE_LINE_ID       -- HEC 应付发票接口行 ID
                        in     P_INVOICE_NUM           -- 发票号码
                        in     P_SOURCE_ID             -- 来源系统头 ID
                        in     P_SOURCE_LINE_ID        -- 来源系统行 ID
                        in     P_RCV_TRANSACTION_ID    -- PO 接收事务 ID
                        in     P_PO_HEADER_ID          -- PO 头 ID
                        in     P_PO_LINE_ID            -- PO 行 ID
                        in     P_PO_LINE_LOCATION_ID   -- PO 发运行 ID
                        in     P_PO_DISTRIBUTION_ID    -- PO 分配 ID
                        in     P_ORG_ID                -- 业务实体 ID
                        in     P_VENDOR_ID             -- 供应商 ID
                        in     P_MATCHING_BASIS        -- 匹配方式，仅处理 QUANTITY
                        in     P_ERP_AVAILABLE_QTY     -- EBS 标准 API 返回可开票数量
                        in     P_EXPECT_MATCH_QTY      -- 当前业务期望匹配数量
                        in     P_UNIT_PRICE            -- 单价
                        out    X_MATCH_QTY_ID          -- 本次预占记录 ID
                        out    X_AVAILABLE_QTY         -- 扣减预占表后的可匹配数量
                        out    X_RESERVED_QTY          -- 本次实际预占数量
                        out    X_RETURN_STATUS         -- 返回状态
                        out    X_RETURN_MSG            -- 返回消息
   *    Return      :   无
   *    Description :   自治事务中按 RCV_TRANSACTION_ID 串行计算预占额度。
   *                    正数量：EBS 可开票数量 - NEW/有效 COMPLETED 正预占；
   *                    负数量：EBS 已开票数量 - NEW/有效 COMPLETED 负预占绝对值，
   *                    写入 RESERVED_QTY 为负数，表示冲减已开票接收。
   *                    COMPLETED 有效性优先按 INVOICE_INTERFACE_ID 关联本单，
   *                    并兼容 AP 发票号原号与 原号-N 改号；关联到已取消/
   *                    discard 的 AP 时不再占用。
   *    Update History
   *    Version    Date         Name             Description
   *    --------  ----------   ---------------   --------------------
   *    V1.0      2026-06-24   echizen_hua       Creation
   *    V1.1      2026-07-15   echizen_hua       COMPLETED 占用按接口头ID关联，
   *                                              兼容发票号改号后取消释放。
   *    V1.2      2026-07-23   echizen_hua       支持负数量预占：冲减已开票接收数量。
   *    V1.4      2026-08-21   liguanhua         RTV 预占按源 RECEIVE/MATCH 关联 AP 行，
   *                                              支持已取消历史 AP 正确释放占用。
     ===============================================================*/
   PROCEDURE RESERVE_PO_RCV_MATCH_QTY(P_REQUEST_ID           IN NUMBER,
                                      P_INVOICE_INTERFACE_ID IN NUMBER,
                                      P_INVOICE_LINE_ID      IN NUMBER,
                                      P_INVOICE_NUM          IN VARCHAR2,
                                      P_SOURCE_ID            IN VARCHAR2,
                                      P_SOURCE_LINE_ID       IN VARCHAR2,
                                      P_RCV_TRANSACTION_ID   IN NUMBER,
                                      P_PO_HEADER_ID         IN NUMBER,
                                      P_PO_LINE_ID           IN NUMBER,
                                      P_PO_LINE_LOCATION_ID  IN NUMBER,
                                      P_PO_DISTRIBUTION_ID   IN NUMBER,
                                      P_ORG_ID               IN NUMBER,
                                      P_VENDOR_ID            IN NUMBER,
                                      P_MATCHING_BASIS       IN VARCHAR2,
                                      P_ERP_AVAILABLE_QTY    IN NUMBER,
                                      P_EXPECT_MATCH_QTY     IN NUMBER,
                                      P_UNIT_PRICE           IN NUMBER,
                                      X_MATCH_QTY_ID         OUT NUMBER,
                                      X_AVAILABLE_QTY        OUT NUMBER,
                                      X_RESERVED_QTY         OUT NUMBER,
                                      X_RETURN_STATUS        OUT VARCHAR2,
                                      X_RETURN_MSG           OUT VARCHAR2);

   /*===============================================================
   *    Program Name:   GET_PO_RCV_OCCUPIED_QTY
   *    Author      :   echizen_hua
   *    Created     :   2026-07-25
   *    Purpose     :   只读查询某接收事务上指定方向的有效预占数量。
   *    Parameters  :
                        in     P_RCV_TRANSACTION_ID    -- 接收事务 ID
                        in     P_DIRECTION_FLAG        -- P=正向占用可开票，N=负向占用可冲减
   *    Return      :   已占用数量绝对值；无占用或入参为空时返回 0
   *    Description :   与 RESERVE_PO_RCV_MATCH_QTY 第 3 步的占用统计口径完全一致：
   *                    统计 NEW 与有效 COMPLETED 的同向预占，COMPLETED 有效性按
   *                    INVOICE_INTERFACE_ID 关联本单 AP 发票并兼容 原号-N 改号，
   *                    RTV 预占同时按其源 RECEIVE/MATCH 事务关联 AP 行，关联到
   *                    已取消/discard 的 AP 时不计入占用。
   *                    供写接口前的只读预检复用，避免预检与实处理口径分叉。
   *                    本函数不加锁、不写表，只用于预检估算；真正的额度裁决仍在
   *                    RESERVE_PO_RCV_MATCH_QTY 内加 DBMS_LOCK 后重算。
   *    Update History
   *    Version    Date         Name             Description
   *    --------  ----------   ---------------   --------------------
   *    V1.0      2026-07-25   echizen_hua       Creation：修复预检不扣 CUX 预占缺陷
   *    V1.4      2026-08-21   liguanhua         RTV 预占按源 RECEIVE/MATCH 关联 AP 行，
   *                                              修复取消发票占用未释放。
   *    V1.5      2026-11-02   echizen_hua       修复分批开票双重扣减：仅统计 STATUS=NEW
   *                                              在途预占，COMPLETED 状态已由标准账本接管。
     ===============================================================*/
   FUNCTION GET_PO_RCV_OCCUPIED_QTY(P_RCV_TRANSACTION_ID IN NUMBER,
                                    P_DIRECTION_FLAG     IN VARCHAR2) RETURN NUMBER;

   /*===============================================================
   *    Program Name:   COMPLETE_PO_RCV_MATCH_QTY
   *    Author      :   echizen_hua
   *    Created     :   2026-06-24
   *    Purpose     :   AP 标准发票生成成功后确认 PO 接收数量预占。
   *    Parameters  :
                        in     P_INVOICE_INTERFACE_ID  -- HEC 应付发票接口头 ID
                        in     P_REQUEST_ID            -- 当前处理请求 ID
                        out    X_RETURN_STATUS         -- 返回状态
                        out    X_RETURN_MSG            -- 返回消息
   *    Return      :   无
   *    Description :   自治事务将当前发票仍处于 NEW 的预占记录更新为 COMPLETED；
   *                    发票已生成但验证失败也调用本方法，避免重复占用同一接收数量。
   *    Update History
   *    Version    Date         Name             Description
   *    --------  ----------   ---------------   --------------------
   *    V1.0      2026-06-24   echizen_hua       Creation
     ===============================================================*/
   PROCEDURE COMPLETE_PO_RCV_MATCH_QTY(P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_REQUEST_ID           IN NUMBER,
                                       X_RETURN_STATUS        OUT VARCHAR2,
                                       X_RETURN_MSG           OUT VARCHAR2);

   /*===============================================================
   *    Program Name:   ERROR_PO_RCV_MATCH_QTY
   *    Author      :   echizen_hua
   *    Created     :   2026-06-24
   *    Purpose     :   AP 标准发票未生成时释放 PO 接收数量预占。
   *    Parameters  :
                        in     P_INVOICE_INTERFACE_ID  -- HEC 应付发票接口头 ID
                        in     P_REQUEST_ID            -- 当前处理请求 ID
                        in     P_ERROR_MSG             -- 失败原因
                        out    X_RETURN_STATUS         -- 返回状态
                        out    X_RETURN_MSG            -- 返回消息
   *    Return      :   无
   *    Description :   自治事务将当前发票仍处于 NEW 的预占记录更新为 ERROR，
   *                    ERROR 记录不再参与后续可匹配数量扣减。
   *    Update History
   *    Version    Date         Name             Description
   *    --------  ----------   ---------------   --------------------
   *    V1.0      2026-06-24   echizen_hua       Creation
     ===============================================================*/
   PROCEDURE ERROR_PO_RCV_MATCH_QTY(P_INVOICE_INTERFACE_ID IN NUMBER,
                                    P_REQUEST_ID           IN NUMBER,
                                    P_ERROR_MSG            IN VARCHAR2,
                                    X_RETURN_STATUS        OUT VARCHAR2,
                                    X_RETURN_MSG           OUT VARCHAR2);


   /*===============================================================
   *    Program Name:   CLEAR_AP_BATCH_CONTROL
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   清理 AP 批控制字段；仅当批内发票全部来自 HEC 导入来源时执行。
   *    PARAMETER   :   ITEM                           DESC
                        P_BATCH_NAME                   AP 批名
                        P_ORG_ID                       业务实体 ID
                        P_BATCH_ID                     AP 批 ID，可为空
                        P_MODULE                       调用模块
                        X_RETURN_STATUS                返回状态
                        X_MSG_DATA                     返回消息
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段一从处理包下沉公共能力
     ===============================================================*/
   PROCEDURE CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    IN VARCHAR2,
                                    P_ORG_ID        IN NUMBER,
                                    P_BATCH_ID      IN NUMBER DEFAULT NULL,
                                    P_MODULE        IN VARCHAR2,
                                    X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                    X_MSG_DATA      OUT NOCOPY VARCHAR2);

   /*===============================================================
   *    Program Name:   INIT_AP_RESP_CONTEXT
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   按 OU 初始化 AP 超级用户职责上下文与策略组织。
   *    PARAMETER   :   ITEM                           DESC
                        P_ORG_ID                       业务实体 ID
                        X_RETURN_STATUS                返回状态
                        X_MSG_DATA                     返回消息
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段一从处理包下沉公共能力
     ===============================================================*/
   PROCEDURE INIT_AP_RESP_CONTEXT(P_ORG_ID        IN NUMBER,
                                  X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                  X_MSG_DATA      OUT NOCOPY VARCHAR2);

   /*===============================================================
   *    Program Name:   GET_USER_ID
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   按费控用户编码解析当前有效 FND_USER.USER_ID。
   *    PARAMETER   :   ITEM                           DESC
                        P_USER_CODE                    费控用户编码
                        X_ERROR_MSG                    未匹配/多匹配错误信息
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段一从处理包下沉公共能力
     ===============================================================*/
   FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2,
                        X_ERROR_MSG OUT NOCOPY VARCHAR2) RETURN NUMBER;

   /*===============================================================
   *    Program Name:   GET_ERROR_MSG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   汇总 AP 开放接口头/行拒绝原因，供中间表与并发日志使用。
   *    PARAMETER   :   ITEM                           DESC
                        P_INVOICE_ID                   AP_INVOICES_INTERFACE.INVOICE_ID
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段一从处理包下沉公共能力
     ===============================================================*/
   FUNCTION GET_ERROR_MSG(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2;

   /*===============================================================
   *    Program Name:   GET_VENDOR_INFO
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   按员工编号与 OU 获取员工供应商及地点。
   *    PARAMETER   :   ITEM                           DESC
                        X_VENDOR_ID                    供应商 ID
                        X_VENDOR_SITE_ID               供应商地点 ID
                        P_EMPLOYEE_NO                  员工编号
                        P_ORG_ID                       业务实体 ID
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段一从处理包下沉公共能力
     ===============================================================*/
   PROCEDURE GET_VENDOR_INFO(X_VENDOR_ID      OUT NUMBER,
                             X_VENDOR_SITE_ID OUT NUMBER,
                             P_EMPLOYEE_NO    IN VARCHAR2,
                             P_ORG_ID         IN NUMBER);

   /*===============================================================
   *    Program Name:   RELEASE_STALE_INTERFACE_LOCKS
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   释放 HEC 各中间表超时且原请求已不在运行中的处理锁。
   *    PARAMETER   :   ITEM                           DESC
                        P_TIMEOUT_MINUTES              超时分钟，默认 120
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段一从处理包下沉公共能力
     ===============================================================*/
   PROCEDURE RELEASE_STALE_INTERFACE_LOCKS(P_TIMEOUT_MINUTES IN NUMBER DEFAULT 120);

   /*===============================================================
     Program Name:   RESOLVE_INVOICE_PUB_PRI_FLAG
     Author      :   echizen_hua
     Created     :   2026-12-28
     Purpose     :   根据供应商银行账户付款属性二次识别 AP 发票弹性域公私标识
     Parameters  :
                  in     P_ORIG_ATTR12        -- 接口头表原始公私标识（ATTRIBUTE12）
                  in     P_VENDOR_ID          -- EBS 供应商 ID（AP_SUPPLIERS.VENDOR_ID）
                  in     P_VENDOR_SITE_ID     -- EBS 供应商地点 ID，可为空
                  in     P_BANK_ACCOUNT_NUM   -- 收款银行账号
                  in     P_BANK_PARTY_ID      -- 费控传入银行 PARTY_ID，仅用于多条记录优先消歧
                  in     P_BRANCH_PARTY_ID    -- 费控传入分行 PARTY_ID，仅用于多条记录优先消歧
                  in     P_DOC_NUM            -- 单据号/发票号，仅用于日志定位
                  in     P_PACKAGE_NAME       -- 调用包名，默认工具包名
     Return      :   VARCHAR2                 -- 写入 AP_INVOICES_INTERFACE.ATTRIBUTE12 的公私标识
     Description :   仅当接口头表原公私标识为 '1'（对公）时，沿供应商付款工具链
                     (AP_SUPPLIERS -> IBY_EXTERNAL_PAYEES_ALL -> IBY_PMT_INSTR_USES_ALL -> IBY_EXT_BANK_ACCOUNTS)
                     按供应商+清洗去空格后的银行账号识别付款属性(ATTRIBUTE1)。
                     若识别为 '0'（对私），返回 '0' 并记录日志；未命中、属性为空、仍为 '1' 或查询异常时
                     保留接口原值返回，不修改接口头表，不阻断发票生成。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RESOLVE_INVOICE_PUB_PRI_FLAG(P_ORIG_ATTR12      IN VARCHAR2,
                                         P_VENDOR_ID        IN NUMBER,
                                         P_VENDOR_SITE_ID   IN NUMBER DEFAULT NULL,
                                         P_BANK_ACCOUNT_NUM IN VARCHAR2,
                                         P_BANK_PARTY_ID    IN NUMBER DEFAULT NULL,
                                         P_BRANCH_PARTY_ID  IN NUMBER DEFAULT NULL,
                                         P_DOC_NUM          IN VARCHAR2 DEFAULT NULL,
                                         P_PACKAGE_NAME     IN VARCHAR2 DEFAULT G_PKG_NAME)
      RETURN VARCHAR2;

END CUX_PROCESS_DOC_HEC_UTIL_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_UTIL_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_UTIL_PKG
   *    Author      :   echizen_hua
   *    Date        :   2026-05-09
   *    Purpose     :   HEC 单据处理公共工具包实现。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-09  echizen_hua      Created，第一阶段仅新增工具包，
   *                                            不替换 CUX_PROCESS_DOC_HEC_PCK 调用。
   *     V1.6     2026-12-28  echizen_hua      新增 RESOLVE_INVOICE_PUB_PRI_FLAG：对公单据按供应商银行账户
   *                                            付款属性二次识别对私标识。
   *===============================================================*/

   PROCEDURE LOG_MSG(P_MSG          IN VARCHAR2,
                     P_MODULE       IN VARCHAR2 DEFAULT NULL,
                     P_PACKAGE_NAME IN VARCHAR2 DEFAULT G_PKG_NAME) IS
      L_MSG VARCHAR2(4000);
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 工具层统一日志入口；P_PACKAGE_NAME 支持后续
                                  主包调用迁移时保留原包名前缀，不改变日志识别口径。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      L_MSG := SUBSTRB(NVL(P_PACKAGE_NAME, G_PKG_NAME) || '.' ||
                       NVL(P_MODULE, 'GENERAL') || ': ' || P_MSG,
                       1,
                       4000);

      CUX_COMMON_UTL.LOG_MSG(P_MSG => L_MSG);
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END LOG_MSG;

   PROCEDURE OUT_MSG(P_MSG          IN VARCHAR2,
                     P_PACKAGE_NAME IN VARCHAR2 DEFAULT G_PKG_NAME) IS
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 工具层输出入口，统一走 LOG_MSG 的 OUT_MSG 模块，
                                  保持原主包 OUT_MSG 输出语义。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      LOG_MSG(P_MSG          => P_MSG,
              P_MODULE       => 'OUT_MSG',
              P_PACKAGE_NAME => P_PACKAGE_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END OUT_MSG;

   FUNCTION BUILD_ERROR_CONTEXT(P_MODULE     IN VARCHAR2,
                                P_BIZ_KEY    IN VARCHAR2 DEFAULT NULL,
                                P_REQUEST_ID IN NUMBER DEFAULT NULL,
                                P_EXTRA_MSG  IN VARCHAR2 DEFAULT NULL)
      RETURN VARCHAR2 IS
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 统一异常上下文模板，保留 SQLCODE/SQLERRM/
                                  FORMAT_ERROR_BACKTRACE，并按原主包 2000 字节截断。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      RETURN SUBSTRB('MODULE=' || NVL(P_MODULE, 'GENERAL') ||
                     '，BIZ_KEY=' || NVL(P_BIZ_KEY, 'NULL') ||
                     '，REQUEST_ID=' || NVL(TO_CHAR(P_REQUEST_ID), 'NULL') ||
                     '，SQLCODE=' || SQLCODE ||
                     '，SQLERRM=' || SQLERRM ||
                     CASE
                        WHEN P_EXTRA_MSG IS NOT NULL THEN
                         '，EXTRA=' || P_EXTRA_MSG
                        ELSE
                         NULL
                     END ||
                     '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                     1,
                     2000);
   END BUILD_ERROR_CONTEXT;

   PROCEDURE ASSERT_HEC_STATUS(P_DOMAIN IN VARCHAR2,
                               P_STATUS IN VARCHAR2,
                               P_MODULE IN VARCHAR2) IS
      L_VALID_FLAG VARCHAR2(1) := 'N';
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 复制主包 HEC 状态模型校验口径；当前阶段只供
                                  验证脚本直接调用，不接入生产业务入口。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      IF P_DOMAIN IN ('REIMB_INVOICE', 'PREPAY_INVOICE') AND
         P_STATUS IN
         (G_STATUS_NEW,
          G_STATUS_COMPLETE,
          G_STATUS_ERROR,
          G_STATUS_IMPORT_SUCCESS,
          G_STATUS_VALIDATE_FAILED) THEN
         L_VALID_FLAG := 'Y';
      ELSIF P_DOMAIN = 'PREPAY_APPLY' AND
            P_STATUS IN
            (G_STATUS_NEW,
             G_STATUS_COMPLETE,
             G_STATUS_ERROR,
             G_STATUS_VALIDATE_FAILED,
             G_PAY_STATUS_UNPROCESS,
             G_PAY_STATUS_FAILED) THEN
         -- 1.1 PREPAY_APPLY 允许 VALIDATE_FAILED：核销关系已创建但标准发票验证未通过时可保留可重试状态
         L_VALID_FLAG := 'Y';
      -- vinsion@2026-05-28 新增：PREPAY_UNAPPLY 域，支持取消核销状态模型校验
      ELSIF P_DOMAIN = 'PREPAY_UNAPPLY' AND
            P_STATUS IN
            (G_STATUS_NEW,
             G_STATUS_COMPLETE,
             G_STATUS_ERROR) THEN
         L_VALID_FLAG := 'Y';
      ELSIF P_DOMAIN = 'PAY_SCHEDULE' AND
            P_STATUS IN
            (G_PAY_STATUS_UNPROCESS,
             G_PAY_STATUS_SUCCESS,
             G_PAY_STATUS_FAILED,
             G_PAY_STATUS_LEGACY_UNPROCESS,
             G_PAY_STATUS_LEGACY_SUCCESS,
             G_PAY_STATUS_LEGACY_FAILED) THEN
         L_VALID_FLAG := 'Y';
      END IF;

      IF L_VALID_FLAG <> 'Y' THEN
         LOG_MSG(P_MSG    => 'HEC状态模型校验失败，DOMAIN=' || P_DOMAIN ||
                             '，STATUS=' || P_STATUS,
                 P_MODULE => P_MODULE);
         RAISE_APPLICATION_ERROR(-20001,
                                 '非法HEC状态，DOMAIN=' || P_DOMAIN ||
                                 '，STATUS=' || P_STATUS);
      END IF;
   END ASSERT_HEC_STATUS;

   PROCEDURE COMMIT_STATUS(P_MODULE IN VARCHAR2,
                           P_REASON IN VARCHAR2) IS
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 状态提交语义集中入口；保留原主包显式 COMMIT
                                  行为，后续替换前需单独评审事务边界。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      LOG_MSG(P_MSG    => '提交HEC状态回写事务，REASON=' || P_REASON,
              P_MODULE => P_MODULE);
      COMMIT;
   END COMMIT_STATUS;

   FUNCTION GET_SORT_DATE(P_DATE_TEXT IN VARCHAR2) RETURN DATE IS
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 安全日期转换工具；严格识别
                                  YYYY-MM-DD HH24:MI:SS，非法日期返回 4712-12-31。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      IF P_DATE_TEXT IS NOT NULL AND LENGTH(P_DATE_TEXT) = 19 AND
         SUBSTR(P_DATE_TEXT, 5, 1) = '-' AND
         SUBSTR(P_DATE_TEXT, 8, 1) = '-' AND
         SUBSTR(P_DATE_TEXT, 11, 1) = ' ' AND
         SUBSTR(P_DATE_TEXT, 14, 1) = ':' AND
         SUBSTR(P_DATE_TEXT, 17, 1) = ':' THEN
         BEGIN
            RETURN TO_DATE(P_DATE_TEXT, 'FXYYYY-MM-DD HH24:MI:SS');
         EXCEPTION
            WHEN OTHERS THEN
               RETURN DATE '4712-12-31';
         END;
      END IF;

      RETURN DATE '4712-12-31';
   END GET_SORT_DATE;

   FUNCTION GET_ORG_ID(P_COMPANY_CODE IN NUMBER,
                       P_PROXY_USER   IN VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
      L_ORG_ID NUMBER;
   BEGIN
      /**
       * @Description
          v1.0 2026-05-09 15:00:00 按主包现有口径，通过 HR_OPERATING_UNITS.SHORT_CODE
                                  将公司编码转换为 ORGANIZATION_ID。
       * @Author echizen_hua
       * @Date 2026-05-09 15:00:00
       **/
      LOG_MSG(P_MSG    => '根据公司编码转换业务实体，COMPANY_CODE=' ||
                          P_COMPANY_CODE || '，PROXY_USER=' || P_PROXY_USER,
              P_MODULE => 'GET_ORG_ID');

      SELECT HOU.ORGANIZATION_ID
        INTO L_ORG_ID
        FROM HR_OPERATING_UNITS HOU
       WHERE TO_CHAR(HOU.SHORT_CODE) = TO_CHAR(P_COMPANY_CODE);

      RETURN L_ORG_ID;
   END GET_ORG_ID;

   /*===============================================================
   *    Program Name:   CLEAN_STALE_PO_RCV_MATCH_QTY
   *    Author      :   echizen_hua
   *    Created     :   2026-06-24
   *    Purpose     :   清理超时且请求不再运行的 PO 接收数量 NEW 预占。
   *    Parameters  :
                        in     P_RCV_TRANSACTION_ID    -- PO 接收事务 ID，为空时清理全部
                        out    X_RELEASE_COUNT         -- 本次释放记录数
   *    Return      :   无
   *    Description :   供 RESERVE_PO_RCV_MATCH_QTY 在同一自治事务中调用，
   *                    将超过 G_RCV_MATCH_TIMEOUT_HOURS 且并发请求不在等待/运行的 NEW 记录改为 ERROR。
   *    Update History
   *    Version    Date         Name             Description
   *    --------  ----------   ---------------   --------------------
   *    V1.0      2026-06-24   echizen_hua       Creation
     ===============================================================*/
   PROCEDURE CLEAN_STALE_PO_RCV_MATCH_QTY(P_RCV_TRANSACTION_ID IN NUMBER,
                                          X_RELEASE_COUNT      OUT NUMBER) IS
   BEGIN
      -- 1. 释放超过 2 小时且请求已不在运行/等待状态的 NEW 预占记录，避免异常中断长期占用接收数量。
      X_RELEASE_COUNT := 0;

      UPDATE CUX_HEC_PO_RCV_MATCH_QTY Q
         SET Q.STATUS            = G_RCV_MATCH_STATUS_ERROR,
             Q.ERROR_MSG         = SUBSTRB('NEW 预占超过 ' ||
                                           G_RCV_MATCH_TIMEOUT_HOURS ||
                                           ' 小时且请求未运行，自动释放预占数量',
                                           1,
                                           1000),
             Q.LAST_UPDATE_DATE  = SYSDATE,
             Q.LAST_UPDATED_BY   = NVL(FND_GLOBAL.USER_ID, -1),
             Q.LAST_UPDATE_LOGIN = NVL(FND_GLOBAL.LOGIN_ID, -1)
       WHERE Q.STATUS = G_RCV_MATCH_STATUS_NEW
         AND Q.CREATION_DATE < SYSDATE - G_RCV_MATCH_TIMEOUT_HOURS / 24
         AND (P_RCV_TRANSACTION_ID IS NULL OR
             Q.RCV_TRANSACTION_ID = P_RCV_TRANSACTION_ID)
         AND NOT EXISTS
       (SELECT 1
                FROM FND_CONCURRENT_REQUESTS FCR
               WHERE FCR.REQUEST_ID = Q.REQUEST_ID
                 AND FCR.PHASE_CODE IN ('P', 'R'));

      X_RELEASE_COUNT := SQL%ROWCOUNT;
   END CLEAN_STALE_PO_RCV_MATCH_QTY;

   /*===============================================================
     Program Name:   GET_RCV_SOURCE_TRANSACTION_ID
     Author      :   liguanhua
     Created     :   2026-08-21
     Purpose     :   从当前接收事务沿父事务链回溯源 RECEIVE/MATCH 事务。
     Parameters  :
                  in     P_RCV_TRANSACTION_ID    -- 当前接收事务 ID
     Return      :   源 RECEIVE/MATCH 事务 ID；无源或异常时返回入参
     Description :   RTV 预占记录保留 RETURN TO VENDOR 事务 ID，但 AP 发票行
                     通过标准接口落在源 RECEIVE/MATCH 事务上；本函数统一解析
                     两者之间的 RCV_TRANSACTIONS 父链。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   liguanhua         Creation：支持 RTV 预占回溯源事务。
   ===============================================================*/
   FUNCTION GET_RCV_SOURCE_TRANSACTION_ID(P_RCV_TRANSACTION_ID IN NUMBER)
      RETURN NUMBER IS
      L_SOURCE_RCV_TRANSACTION_ID NUMBER;
   BEGIN
      -- 1. 入参缺失时无可回溯，保持 NULL 语义。
      IF P_RCV_TRANSACTION_ID IS NULL THEN
         RETURN NULL;
      END IF;

      -- 2. 沿 RCV_TRANSACTIONS.PARENT_TRANSACTION_ID 向上回溯，取最深层源 RECEIVE/MATCH。
      SELECT MAX(TRANSACTION_ID) KEEP (DENSE_RANK LAST ORDER BY LVL)
        INTO L_SOURCE_RCV_TRANSACTION_ID
        FROM (SELECT UP_RT.TRANSACTION_ID,
                     UP_RT.TRANSACTION_TYPE,
                     LEVEL LVL
                FROM RCV_TRANSACTIONS UP_RT
               START WITH UP_RT.TRANSACTION_ID = P_RCV_TRANSACTION_ID
             CONNECT BY NOCYCLE
                     PRIOR UP_RT.PARENT_TRANSACTION_ID = UP_RT.TRANSACTION_ID)
       WHERE TRANSACTION_TYPE IN ('RECEIVE', 'MATCH');

      -- 3. 无源事务时保留原事务 ID，确保历史直接按 RTV ID 的并发保护不被削弱。
      RETURN NVL(L_SOURCE_RCV_TRANSACTION_ID, P_RCV_TRANSACTION_ID);
   EXCEPTION
      WHEN OTHERS THEN
         -- 4. 回溯异常不阻断只读占用查询，回退原事务 ID并记录诊断信息。
         LOG_MSG(P_MSG    => '回溯 PO 接收源 RECEIVE/MATCH 失败，RCV_TRANSACTION_ID=' ||
                             P_RCV_TRANSACTION_ID || '，错误：' || SQLERRM,
                 P_MODULE => 'GET_RCV_SOURCE_TRANSACTION_ID');
         RETURN P_RCV_TRANSACTION_ID;
   END GET_RCV_SOURCE_TRANSACTION_ID;

   /*===============================================================
     Program Name:   GET_PO_RCV_OCCUPIED_QTY
     Author      :   echizen_hua
     Created     :   2026-07-25
     Purpose     :   只读查询某接收事务上指定方向的有效预占数量
     Parameters  :
                  in     P_RCV_TRANSACTION_ID    -- 接收事务 ID
                  in     P_DIRECTION_FLAG        -- P=正向占用可开票，N=负向占用可冲减
     Return      :   已占用数量绝对值；无占用或入参为空时返回 0
     Description :   只统计 STATUS=NEW 的同向在途预占数量。
                     COMPLETED 状态的发票已正式生成 AP 发票，其开票数量
                     已反映在 EBS 标准 RCV_TRANSACTIONS.QUANTITY_BILLED 账本中，
                     标准 API（RCV_INVOICE_MATCHING_SV.GET_QUANTITIES）已做权威扣减，
                     本函数不再累计 COMPLETED 占用，彻底根治分批开票的双重扣减缺陷。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-25   echizen_hua       Creation：修复预检不扣 CUX 预占缺陷
     V1.5      2026-11-02   echizen_hua       修复双重扣减缺陷：仅统计 STATUS=NEW
   ===============================================================*/
   FUNCTION GET_PO_RCV_OCCUPIED_QTY(P_RCV_TRANSACTION_ID IN NUMBER,
                                    P_DIRECTION_FLAG     IN VARCHAR2) RETURN NUMBER IS
      L_OCCUPIED_QTY NUMBER := 0;
   BEGIN
      -- 1. 入参缺失时按无占用处理，避免调用方额外判空
      IF P_RCV_TRANSACTION_ID IS NULL OR P_DIRECTION_FLAG IS NULL THEN
         RETURN 0;
      END IF;

      -- 2. 按方向统计 STATUS=NEW 的同向在途预占数量绝对值：
      --    2.1 N=负向只累计负预占（占用可冲减的已开票数量）；
      --    2.2 P=正向只累计正预占（占用可开票数量）。
      --    2.3 V1.5：仅统计 STATUS=NEW 在途预占；COMPLETED 状态发票已在
      --        EBS 标准表（AP_INVOICE_LINES_ALL）入账并反映在 QUANTITY_BILLED 中，
      --        标准 API 已扣减，此处不再重复累计 COMPLETED，防止分批开票双重扣减。
      SELECT NVL(SUM(CASE
                        WHEN P_DIRECTION_FLAG = 'N' AND NVL(Q.RESERVED_QTY, 0) < 0 THEN
                         ABS(Q.RESERVED_QTY)
                        WHEN P_DIRECTION_FLAG = 'P' AND NVL(Q.RESERVED_QTY, 0) > 0 THEN
                         Q.RESERVED_QTY
                        ELSE
                         0
                     END),
                 0)
        INTO L_OCCUPIED_QTY
        FROM CUX_HEC_PO_RCV_MATCH_QTY Q
       WHERE Q.RCV_TRANSACTION_ID = P_RCV_TRANSACTION_ID
         AND Q.MATCHING_BASIS = 'QUANTITY'
         AND Q.STATUS = G_RCV_MATCH_STATUS_NEW;

      RETURN NVL(L_OCCUPIED_QTY, 0);
   EXCEPTION
      WHEN OTHERS THEN
         -- 4. 只读函数异常不阻断主流程：按 0 占用返回并记日志，交由预占过程做最终裁决
         LOG_MSG(P_MSG    => '查询 PO 接收预占数量失败，RCV_TRANSACTION_ID=' ||
                             P_RCV_TRANSACTION_ID || '，方向=' || P_DIRECTION_FLAG ||
                             '，错误：' || SQLERRM,
                 P_MODULE => 'GET_PO_RCV_OCCUPIED_QTY');
         RETURN 0;
   END GET_PO_RCV_OCCUPIED_QTY;

   PROCEDURE RESERVE_PO_RCV_MATCH_QTY(P_REQUEST_ID           IN NUMBER,
                                      P_INVOICE_INTERFACE_ID IN NUMBER,
                                      P_INVOICE_LINE_ID      IN NUMBER,
                                      P_INVOICE_NUM          IN VARCHAR2,
                                      P_SOURCE_ID            IN VARCHAR2,
                                      P_SOURCE_LINE_ID       IN VARCHAR2,
                                      P_RCV_TRANSACTION_ID   IN NUMBER,
                                      P_PO_HEADER_ID         IN NUMBER,
                                      P_PO_LINE_ID           IN NUMBER,
                                      P_PO_LINE_LOCATION_ID  IN NUMBER,
                                      P_PO_DISTRIBUTION_ID   IN NUMBER,
                                      P_ORG_ID               IN NUMBER,
                                      P_VENDOR_ID            IN NUMBER,
                                      P_MATCHING_BASIS       IN VARCHAR2,
                                      P_ERP_AVAILABLE_QTY    IN NUMBER,
                                      P_EXPECT_MATCH_QTY     IN NUMBER,
                                      P_UNIT_PRICE           IN NUMBER,
                                      X_MATCH_QTY_ID         OUT NUMBER,
                                      X_AVAILABLE_QTY        OUT NUMBER,
                                      X_RESERVED_QTY         OUT NUMBER,
                                      X_RETURN_STATUS        OUT VARCHAR2,
                                      X_RETURN_MSG           OUT VARCHAR2) IS
      L_LOCKHANDLE        VARCHAR2(128);
      L_LOCK_RESULT       NUMBER;
      L_OCCUPIED_QTY      NUMBER := 0;
      L_RELEASE_COUNT     NUMBER := 0;
      L_RESERVED_AMOUNT   NUMBER;
      L_IS_NEGATIVE       BOOLEAN := FALSE;
      L_DIRECTION_FLAG    VARCHAR2(1) := 'P'; -- P=正数量占用可开票，N=负数量冲减已开票
      L_EXPECT_ABS_QTY    NUMBER := 0;
      L_ERP_ABS_QTY       NUMBER := 0;
      L_AVAILABLE_ABS_QTY NUMBER := 0;
      L_RESERVED_ABS_QTY  NUMBER := 0;
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      -- 1. 初始化返回值，仅处理 QUANTITY 数量匹配；AMOUNT 匹配保持原主流程逻辑。
      X_MATCH_QTY_ID  := NULL;
      X_AVAILABLE_QTY := 0;
      X_RESERVED_QTY  := 0;
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;

      IF NVL(P_MATCHING_BASIS, 'QUANTITY') <> 'QUANTITY' THEN
         X_RETURN_MSG := '非 QUANTITY 匹配不执行 PO 接收数量预占，MATCHING_BASIS=' ||
                         P_MATCHING_BASIS;
         COMMIT;
         RETURN;
      END IF;

      IF P_RCV_TRANSACTION_ID IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := 'PO 接收数量预占失败：RCV_TRANSACTION_ID 为空';
         ROLLBACK;
         RETURN;
      END IF;

      -- 1.1 区分正负数量：正数预占可开票，负数预占可冲减（已开票）。
      L_IS_NEGATIVE    := NVL(P_EXPECT_MATCH_QTY, 0) < 0;
      L_DIRECTION_FLAG := CASE WHEN L_IS_NEGATIVE THEN 'N' ELSE 'P' END;
      L_EXPECT_ABS_QTY := ABS(NVL(P_EXPECT_MATCH_QTY, 0));
      L_ERP_ABS_QTY    := ABS(NVL(P_ERP_AVAILABLE_QTY, 0));

      IF L_EXPECT_ABS_QTY <= 0 OR L_ERP_ABS_QTY <= 0 THEN
         X_RETURN_MSG := 'PO 接收数量无可预占数量，ERP_AVAILABLE_QTY=' ||
                         NVL(TO_CHAR(P_ERP_AVAILABLE_QTY), 'NULL') ||
                         '，EXPECT_MATCH_QTY=' ||
                         NVL(TO_CHAR(P_EXPECT_MATCH_QTY), 'NULL');
         COMMIT;
         RETURN;
      END IF;

      -- 1.2 正/负方向必须一致，避免把已开票量当成可开票量使用。
      IF (L_IS_NEGATIVE AND NVL(P_ERP_AVAILABLE_QTY, 0) > 0)
         OR ((NOT L_IS_NEGATIVE) AND NVL(P_ERP_AVAILABLE_QTY, 0) < 0) THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := 'PO 接收数量预占方向不一致，ERP_AVAILABLE_QTY=' ||
                            NVL(TO_CHAR(P_ERP_AVAILABLE_QTY), 'NULL') ||
                            '，EXPECT_MATCH_QTY=' ||
                            NVL(TO_CHAR(P_EXPECT_MATCH_QTY), 'NULL');
         ROLLBACK;
         RETURN;
      END IF;

      -- 2. 同一 RCV_TRANSACTION_ID 使用 DBMS_LOCK 串行化，防止两个请求同时看到相同可用数量。
      DBMS_LOCK.ALLOCATE_UNIQUE(LOCKNAME        => 'CUX_HEC_PO_RCV_MATCH_QTY_' ||
                                                   P_RCV_TRANSACTION_ID,
                                LOCKHANDLE      => L_LOCKHANDLE,
                                EXPIRATION_SECS => 86400);
      L_LOCK_RESULT := DBMS_LOCK.REQUEST(LOCKHANDLE        => L_LOCKHANDLE,
                                         LOCKMODE          => DBMS_LOCK.X_MODE,
                                         TIMEOUT           => 30,
                                         RELEASE_ON_COMMIT => TRUE);

      IF L_LOCK_RESULT NOT IN (0, 4) THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := 'PO 接收数量预占加锁失败，RCV_TRANSACTION_ID=' ||
                            P_RCV_TRANSACTION_ID || '，LOCK_RESULT=' ||
                            L_LOCK_RESULT;
         ROLLBACK;
         RETURN;
      END IF;

      -- 3. 先释放当前接收事务下超时 NEW 记录，再统计 NEW/有效 COMPLETED 已占用数量。
      -- 3.1 COMPLETED 优先按 INVOICE_INTERFACE_ID 关联本单；发票号兼容原号与 原号-N 改号。
      -- 3.1.1 关联条件以接口头ID/发票号/RCV 为准，不强制 SOURCE，兼容历史手工取消样本。
      -- 3.2 关联到已取消/discard 的 AP 时不计入占用；完全找不到本单 AP 时保留占用防并发抢量。
      -- 3.3 V1.2 按同号方向分别累计：正预占只占可开票，负预占只占可冲减。
      CLEAN_STALE_PO_RCV_MATCH_QTY(P_RCV_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
                                   X_RELEASE_COUNT      => L_RELEASE_COUNT);

      -- 3.4 V1.3 2026-07-25：占用统计下沉到 GET_PO_RCV_OCCUPIED_QTY，
      --      与写接口前预检共用同一口径，避免预检漏扣预占导致预检过、实处理 1047。
      L_OCCUPIED_QTY := GET_PO_RCV_OCCUPIED_QTY(
                           P_RCV_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
                           P_DIRECTION_FLAG     => L_DIRECTION_FLAG);

      L_AVAILABLE_ABS_QTY := GREATEST(L_ERP_ABS_QTY - NVL(L_OCCUPIED_QTY, 0), 0);
      L_RESERVED_ABS_QTY  := LEAST(L_AVAILABLE_ABS_QTY, L_EXPECT_ABS_QTY);

      IF NVL(L_RESERVED_ABS_QTY, 0) <= 0 THEN
         X_RETURN_MSG := CASE
                            WHEN L_IS_NEGATIVE THEN
                             'PO 接收数量已无剩余可冲减数量，RCV_TRANSACTION_ID='
                            ELSE
                             'PO 接收数量已无剩余可预占数量，RCV_TRANSACTION_ID='
                         END || P_RCV_TRANSACTION_ID ||
                         '，ERP_AVAILABLE_QTY=' || P_ERP_AVAILABLE_QTY ||
                         '，OCCUPIED_QTY=' || L_OCCUPIED_QTY ||
                         '，释放超时NEW数量=' || L_RELEASE_COUNT;
         COMMIT;
         RETURN;
      END IF;

      -- 3.4 返回值按调用方向保留符号：负数量预占返回负数。
      IF L_IS_NEGATIVE THEN
         X_AVAILABLE_QTY := -1 * L_AVAILABLE_ABS_QTY;
         X_RESERVED_QTY  := -1 * L_RESERVED_ABS_QTY;
      ELSE
         X_AVAILABLE_QTY := L_AVAILABLE_ABS_QTY;
         X_RESERVED_QTY  := L_RESERVED_ABS_QTY;
      END IF;

      -- 4. 写入 NEW 预占记录，COMMIT 后其它并发请求立即可见。
      SELECT CUX_HEC_PO_RCV_MATCH_QTY_S.NEXTVAL
        INTO X_MATCH_QTY_ID
        FROM DUAL;

      L_RESERVED_AMOUNT := CASE
                              WHEN P_UNIT_PRICE IS NOT NULL THEN
                               X_RESERVED_QTY * P_UNIT_PRICE
                              ELSE
                               NULL
                           END;

      INSERT INTO CUX_HEC_PO_RCV_MATCH_QTY
         (MATCH_QTY_ID,
          REQUEST_ID,
          INVOICE_INTERFACE_ID,
          INVOICE_LINE_ID,
          INVOICE_NUM,
          SOURCE_ID,
          SOURCE_LINE_ID,
          RCV_TRANSACTION_ID,
          PO_HEADER_ID,
          PO_LINE_ID,
          PO_LINE_LOCATION_ID,
          PO_DISTRIBUTION_ID,
          ORG_ID,
          VENDOR_ID,
          MATCHING_BASIS,
          ERP_AVAILABLE_QTY,
          OCCUPIED_QTY,
          AVAILABLE_QTY,
          RESERVED_QTY,
          UNIT_PRICE,
          RESERVED_AMOUNT,
          STATUS,
          CREATED_BY,
          CREATION_DATE,
          LAST_UPDATED_BY,
          LAST_UPDATE_DATE,
          LAST_UPDATE_LOGIN)
      VALUES
         (X_MATCH_QTY_ID,
          P_REQUEST_ID,
          P_INVOICE_INTERFACE_ID,
          P_INVOICE_LINE_ID,
          SUBSTRB(P_INVOICE_NUM, 1, 50),
          SUBSTRB(P_SOURCE_ID, 1, 50),
          SUBSTRB(P_SOURCE_LINE_ID, 1, 50),
          P_RCV_TRANSACTION_ID,
          P_PO_HEADER_ID,
          P_PO_LINE_ID,
          P_PO_LINE_LOCATION_ID,
          P_PO_DISTRIBUTION_ID,
          P_ORG_ID,
          P_VENDOR_ID,
          'QUANTITY',
          P_ERP_AVAILABLE_QTY,
          L_OCCUPIED_QTY,
          X_AVAILABLE_QTY,
          X_RESERVED_QTY,
          P_UNIT_PRICE,
          L_RESERVED_AMOUNT,
          G_RCV_MATCH_STATUS_NEW,
          NVL(FND_GLOBAL.USER_ID, -1),
          SYSDATE,
          NVL(FND_GLOBAL.USER_ID, -1),
          SYSDATE,
          NVL(FND_GLOBAL.LOGIN_ID, -1));

      COMMIT;

      X_RETURN_MSG := 'PO 接收数量预占成功，MATCH_QTY_ID=' ||
                      X_MATCH_QTY_ID || '，RCV_TRANSACTION_ID=' ||
                      P_RCV_TRANSACTION_ID || '，ERP_AVAILABLE_QTY=' ||
                      P_ERP_AVAILABLE_QTY || '，OCCUPIED_QTY=' ||
                      L_OCCUPIED_QTY || '，AVAILABLE_QTY=' ||
                      X_AVAILABLE_QTY || '，RESERVED_QTY=' ||
                      X_RESERVED_QTY || '，释放超时NEW数量=' ||
                      L_RELEASE_COUNT ||
                      CASE
                         WHEN L_IS_NEGATIVE THEN
                          '，方向=冲减已开票'
                         ELSE
                          '，方向=占用可开票'
                      END;

      LOG_MSG(P_MSG    => X_RETURN_MSG,
              P_MODULE => 'RESERVE_PO_RCV_MATCH_QTY');
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         X_MATCH_QTY_ID  := NULL;
         X_AVAILABLE_QTY := 0;
         X_RESERVED_QTY  := 0;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('PO 接收数量预占异常，RCV_TRANSACTION_ID=' ||
                                    P_RCV_TRANSACTION_ID || '，错误：' ||
                                    SQLCODE || SQLERRM || '，Backtrace=' ||
                                    DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                    1,
                                    2000);
         LOG_MSG(P_MSG    => X_RETURN_MSG,
                 P_MODULE => 'RESERVE_PO_RCV_MATCH_QTY');
   END RESERVE_PO_RCV_MATCH_QTY;

   PROCEDURE COMPLETE_PO_RCV_MATCH_QTY(P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_REQUEST_ID           IN NUMBER,
                                       X_RETURN_STATUS        OUT VARCHAR2,
                                       X_RETURN_MSG           OUT VARCHAR2) IS
      L_UPDATE_COUNT NUMBER := 0;
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      -- 1. AP 发票已生成后，当前发票的 NEW 预占转为 COMPLETED，后续继续占用可开票数量。
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;

      UPDATE CUX_HEC_PO_RCV_MATCH_QTY Q
         SET Q.STATUS            = G_RCV_MATCH_STATUS_COMPLETED,
             Q.ERROR_MSG         = NULL,
             Q.LAST_UPDATE_DATE  = SYSDATE,
             Q.LAST_UPDATED_BY   = NVL(FND_GLOBAL.USER_ID, -1),
             Q.LAST_UPDATE_LOGIN = NVL(FND_GLOBAL.LOGIN_ID, -1)
       WHERE Q.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
         AND (P_REQUEST_ID IS NULL OR Q.REQUEST_ID = P_REQUEST_ID)
         AND Q.STATUS = G_RCV_MATCH_STATUS_NEW;

      L_UPDATE_COUNT := SQL%ROWCOUNT;
      COMMIT;

      X_RETURN_MSG := 'PO 接收数量预占确认完成，INVOICE_INTERFACE_ID=' ||
                      P_INVOICE_INTERFACE_ID || '，REQUEST_ID=' ||
                      NVL(TO_CHAR(P_REQUEST_ID), 'NULL') || '，更新数量=' ||
                      L_UPDATE_COUNT;
      LOG_MSG(P_MSG    => X_RETURN_MSG,
              P_MODULE => 'COMPLETE_PO_RCV_MATCH_QTY');
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('确认 PO 接收数量预占失败，INVOICE_INTERFACE_ID=' ||
                                    P_INVOICE_INTERFACE_ID || '，REQUEST_ID=' ||
                                    NVL(TO_CHAR(P_REQUEST_ID), 'NULL') ||
                                    '，错误：' || SQLCODE || SQLERRM,
                                    1,
                                    2000);
         LOG_MSG(P_MSG    => X_RETURN_MSG,
                 P_MODULE => 'COMPLETE_PO_RCV_MATCH_QTY');
   END COMPLETE_PO_RCV_MATCH_QTY;

   PROCEDURE ERROR_PO_RCV_MATCH_QTY(P_INVOICE_INTERFACE_ID IN NUMBER,
                                    P_REQUEST_ID           IN NUMBER,
                                    P_ERROR_MSG            IN VARCHAR2,
                                    X_RETURN_STATUS        OUT VARCHAR2,
                                    X_RETURN_MSG           OUT VARCHAR2) IS
      L_UPDATE_COUNT NUMBER := 0;
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      -- 1. AP 发票未生成时释放当前发票 NEW 预占；ERROR 不参与后续占用扣减。
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;

      UPDATE CUX_HEC_PO_RCV_MATCH_QTY Q
         SET Q.STATUS            = G_RCV_MATCH_STATUS_ERROR,
             Q.ERROR_MSG         = SUBSTRB(P_ERROR_MSG, 1, 1000),
             Q.LAST_UPDATE_DATE  = SYSDATE,
             Q.LAST_UPDATED_BY   = NVL(FND_GLOBAL.USER_ID, -1),
             Q.LAST_UPDATE_LOGIN = NVL(FND_GLOBAL.LOGIN_ID, -1)
       WHERE Q.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
         AND (P_REQUEST_ID IS NULL OR Q.REQUEST_ID = P_REQUEST_ID)
         AND Q.STATUS = G_RCV_MATCH_STATUS_NEW;

      L_UPDATE_COUNT := SQL%ROWCOUNT;
      COMMIT;

      X_RETURN_MSG := 'PO 接收数量预占失败释放完成，INVOICE_INTERFACE_ID=' ||
                      P_INVOICE_INTERFACE_ID || '，REQUEST_ID=' ||
                      NVL(TO_CHAR(P_REQUEST_ID), 'NULL') || '，更新数量=' ||
                      L_UPDATE_COUNT;
      LOG_MSG(P_MSG    => X_RETURN_MSG,
              P_MODULE => 'ERROR_PO_RCV_MATCH_QTY');
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('释放 PO 接收数量预占失败，INVOICE_INTERFACE_ID=' ||
                                    P_INVOICE_INTERFACE_ID || '，REQUEST_ID=' ||
                                    NVL(TO_CHAR(P_REQUEST_ID), 'NULL') ||
                                    '，错误：' || SQLCODE || SQLERRM,
                                    1,
                                    2000);
         LOG_MSG(P_MSG    => X_RETURN_MSG,
                 P_MODULE => 'ERROR_PO_RCV_MATCH_QTY');
   END ERROR_PO_RCV_MATCH_QTY;


   /*===============================================================
     Program Name:   CLEAR_AP_BATCH_CONTROL
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   阶段一从 CUX_PROCESS_DOC_HEC_PCK 下沉的公共能力
     Parameters  :   见包规范声明
     Return      :   见包规范声明
     Description :   保持原处理包业务逻辑不变，仅迁移实现位置。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua        从处理包下沉
   ===============================================================*/
   PROCEDURE CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    IN VARCHAR2,
                                       P_ORG_ID        IN NUMBER,
                                       P_BATCH_ID      IN NUMBER DEFAULT NULL,
                                       P_MODULE        IN VARCHAR2,
                                       X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                       X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
         L_TOTAL_COUNT   NUMBER := 0;
         L_SOURCE_COUNT  NUMBER := 0;
         L_BATCH_COUNT   NUMBER := 0;
      -- CLEAR_AP_BATCH_CONTROL 主处理开始，先设置默认返回值并进入当前业务节点。
      BEGIN
         X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
         X_MSG_DATA      := NULL;

         IF P_BATCH_ID IS NULL AND P_BATCH_NAME IS NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => 'AP 批 ID 和批名均为空，跳过批控制清空，ORG_ID=' || P_ORG_ID, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;

         SELECT COUNT(1)
           INTO L_BATCH_COUNT
           FROM AP.AP_BATCHES_ALL AB
          WHERE ((P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID) OR
                (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND
                 AB.ORG_ID = P_ORG_ID));

         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT COUNT(1),
                SUM(CASE
                       WHEN AIA.SOURCE = G_AP_IMPORT_SOURCE THEN
                        1
                       ELSE
                        0
                    END)
           INTO L_TOTAL_COUNT,
                L_SOURCE_COUNT
           FROM AP.AP_INVOICES_ALL AIA
          WHERE AIA.BATCH_ID IN
                (SELECT AB.BATCH_ID
                   FROM AP.AP_BATCHES_ALL AB
                  WHERE ((P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID) OR
                        (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND
                         AB.ORG_ID = P_ORG_ID)));

         L_SOURCE_COUNT := NVL(L_SOURCE_COUNT, 0);

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '准备清空 AP 批控制，BATCH_NAME=' || P_BATCH_NAME ||
                 '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
                 '，ORG_ID=' || P_ORG_ID ||
                 '，批记录数=' || L_BATCH_COUNT ||
                 '，批内发票数=' || L_TOTAL_COUNT ||
                 '，HEC来源发票数=' || L_SOURCE_COUNT, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF L_TOTAL_COUNT > 0 AND L_TOTAL_COUNT <> L_SOURCE_COUNT THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA      := 'AP批控制清空被阻止：批名=' || P_BATCH_NAME ||
                               '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
                               '，ORG_ID=' || P_ORG_ID ||
                               ' 下存在非 ' || G_AP_IMPORT_SOURCE ||
                               ' 来源发票，批内发票数=' || L_TOTAL_COUNT ||
                               '，HEC来源发票数=' || L_SOURCE_COUNT;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;

         UPDATE AP.AP_BATCHES_ALL AB
            SET AB.CONTROL_INVOICE_COUNT = NULL,
                AB.CONTROL_INVOICE_TOTAL = NULL
          WHERE ((P_BATCH_ID IS NOT NULL AND AB.BATCH_ID = P_BATCH_ID) OR
                (P_BATCH_ID IS NULL AND AB.BATCH_NAME = P_BATCH_NAME AND
                 AB.ORG_ID = P_ORG_ID));

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => 'AP 批控制清空完成，BATCH_NAME=' || P_BATCH_NAME ||
                 '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
                 '，ORG_ID=' || P_ORG_ID ||
                 '，更新行数=' || SQL%ROWCOUNT, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA      := '清空 AP 批控制失败，BATCH_NAME=' || P_BATCH_NAME ||
                               '，BATCH_ID=' || NVL(TO_CHAR(P_BATCH_ID), 'NULL') ||
                               '，ORG_ID=' || P_ORG_ID ||
                               '，错误：' || SQLCODE || SQLERRM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' ||
                    DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => P_MODULE, P_PACKAGE_NAME => G_PKG_NAME);
      END CLEAR_AP_BATCH_CONTROL;

   /*===============================================================
     Program Name:   INIT_AP_RESP_CONTEXT
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   阶段一从 CUX_PROCESS_DOC_HEC_PCK 下沉的公共能力，初始化 EBS 应用职责、组织及 GL 账套验证上下文
     Parameters  :   见包规范声明
     Return      :   见包规范声明
     Description :   按 ORG_ID 定位公司代码与对应 AP 超级用户职责，初始化 AP 职责、MOAC 单组织策略，并刷新 GL_GLOBAL 账套上下文与弹性域缓存，支持跨公司循环批量处理。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua        从处理包下沉
     V1.1      2026-09-10   echizen_hua      增加 GL_GLOBAL.SET_AFF_VALIDATION 与 FND_FLEX_SERVER.CLEAR_CACHE，解决单请求跨公司批量运行报 1029 错误
   ===============================================================*/
   PROCEDURE INIT_AP_RESP_CONTEXT(P_ORG_ID        IN NUMBER,
                                     X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                     X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
         L_API_NAME        CONSTANT VARCHAR2(30) := 'INIT_AP_RESP_CONTEXT';
         L_COMPANY_CODE    HR_OPERATING_UNITS.SHORT_CODE%TYPE;
         L_RESP_ID         NUMBER;
         L_APPLICATION_ID  NUMBER;
         L_USER_ID         NUMBER := FND_GLOBAL.USER_ID;
         L_USER_NAME       FND_USER.USER_NAME%TYPE := 'SYS_YW';
      -- INIT_AP_RESP_CONTEXT 主处理开始，先设置默认返回值并进入当前业务节点。
      BEGIN
         X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
         X_MSG_DATA      := NULL;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始初始化 AP 职责上下文，P_ORG_ID=' || P_ORG_ID ||
                 '，当前 USER_ID=' || L_USER_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

         -- 1. 根据并发请求传入的 OU 获取公司代码，后续按公司代码拼接 AP 超级用户职责。
         BEGIN
            SELECT HOU.SHORT_CODE
              INTO L_COMPANY_CODE
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
         EXCEPTION
            WHEN OTHERS THEN
               X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
               X_MSG_DATA      := '根据 ORG_ID 获取公司代码失败，ORG_ID=' ||
                                  P_ORG_ID || '，错误：' || SQLERRM;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END;

         -- 2. 参考原 EMS/OM 包职责初始化规则，按「公司代码_AP_应付超级用户」定位 AP 职责。
         BEGIN
            SELECT FRV.RESPONSIBILITY_ID,
                   FRV.APPLICATION_ID
              INTO L_RESP_ID,
                   L_APPLICATION_ID
              FROM FND_RESPONSIBILITY_VL FRV
             WHERE FRV.RESPONSIBILITY_NAME =
                   L_COMPANY_CODE || '_AP_应付超级用户';
         EXCEPTION
            WHEN OTHERS THEN
               X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
               X_MSG_DATA      := '获取 AP 职责失败，职责名称=' ||
                                  L_COMPANY_CODE || '_AP_应付超级用户，错误：' ||
                                  SQLERRM;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END;

         -- 3. 并发请求一般已有 EBS 用户上下文；本地或脚本调用时使用 SYS_YW/SYSADMIN 兜底初始化。
         IF NVL(L_USER_ID, -1) = -1 THEN
            BEGIN
               SELECT FU.USER_ID
                 INTO L_USER_ID
                 FROM FND_USER FU
                WHERE FU.USER_NAME = L_USER_NAME;
            EXCEPTION
               WHEN OTHERS THEN
                  L_USER_ID := 0;
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '当前 USER_ID 为空，且未找到用户 ' || L_USER_NAME ||
                          '，使用 SYSADMIN USER_ID=0 初始化', P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            END;
         END IF;

         -- 4. 初始化 EBS 应用职责、MOAC 和单 OU 策略上下文，保证 AP 标准接口及多组织视图均按当前单据业务实体处理。
         FND_GLOBAL.APPS_INITIALIZE(USER_ID      => L_USER_ID,
                                    RESP_ID      => L_RESP_ID,
                                    RESP_APPL_ID => L_APPLICATION_ID);
         MO_GLOBAL.INIT('M');
         MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID);

         -- 4.1 同步刷新 GL 弹性域科目验证上下文，避免跨公司单会话循环时 GL_GLOBAL.context_ledger_id 滞留导致段1平衡段校验失败。
         BEGIN
            GL_GLOBAL.SET_AFF_VALIDATION(CONTEXT_TYPE => 'OU', CONTEXT_ID => P_ORG_ID);
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '设置 GL_GLOBAL 弹性域验证上下文异常：' || SQLERRM,
                  P_MODULE => L_API_NAME,
                  P_PACKAGE_NAME => G_PKG_NAME);
         END;

         -- 4.2 清除弹性域交叉验证及服务器缓存，确保不同公司的科目规则独立生效。
         BEGIN
            FND_FLEX_SERVER.CLEAR_CACHE;
         EXCEPTION
            WHEN OTHERS THEN
               NULL;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => 'AP 职责上下文初始化完成，COMPANY_CODE=' || L_COMPANY_CODE ||
                 '，RESP_ID=' || L_RESP_ID ||
                 '，RESP_APPL_ID=' || L_APPLICATION_ID ||
                 '，USER_ID=' || L_USER_ID ||
                 '，POLICY_ORG_ID=' || P_ORG_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA      := '初始化 AP 职责上下文异常，错误：' || SQLERRM ||
                               '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
      END INIT_AP_RESP_CONTEXT;

   /*===============================================================
     Program Name:   GET_USER_ID
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   阶段一从 CUX_PROCESS_DOC_HEC_PCK 下沉的公共能力
     Parameters  :   见包规范声明
     Return      :   见包规范声明
     Description :   保持原处理包业务逻辑不变，仅迁移实现位置。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua        从处理包下沉
   ===============================================================*/
   FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2,
                           X_ERROR_MSG OUT NOCOPY VARCHAR2) RETURN NUMBER IS
         L_EMPLOYEE_ID NUMBER;
         L_USER_ID     NUMBER;
         L_USER_COUNT  NUMBER;
         L_USER_LIST   VARCHAR2(1000);
      BEGIN
         X_ERROR_MSG := NULL;

         -- 1. 按费控用户编码查找当前有效人员，未匹配时返回 NULL。
         BEGIN
            SELECT PPF.PERSON_ID
              INTO L_EMPLOYEE_ID
              FROM PER_ALL_PEOPLE_F PPF
             WHERE PPF.ATTRIBUTE2 = P_USER_CODE
               AND SYSDATE BETWEEN NVL(PPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                   NVL(PPF.EFFECTIVE_END_DATE, SYSDATE + 1);
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               X_ERROR_MSG := '费控用户编码未匹配当前有效人员，USER_CODE=' || P_USER_CODE;
               RETURN NULL;
            WHEN TOO_MANY_ROWS THEN
               X_ERROR_MSG := '费控用户编码匹配多个当前有效人员，USER_CODE=' || P_USER_CODE;
               RETURN NULL;
            WHEN OTHERS THEN
               X_ERROR_MSG := '费控用户编码匹配人员异常，USER_CODE=' || P_USER_CODE ||
                              '，错误：' || SQLCODE || SQLERRM;
               RETURN NULL;
         END;

         -- 2. 按人员 ID 只获取当前有效 EBS 用户，避免历史失效用户造成多匹配。
         IF L_EMPLOYEE_ID IS NOT NULL THEN
            SELECT COUNT(*), SUBSTR(LISTAGG(FU.USER_NAME, ',') WITHIN GROUP(ORDER BY FU.USER_NAME), 1, 1000)
              INTO L_USER_COUNT, L_USER_LIST
              FROM FND_USER FU
             WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID
               AND SYSDATE BETWEEN NVL(FU.START_DATE, SYSDATE - 1) AND
                   NVL(FU.END_DATE, SYSDATE + 1);

            IF L_USER_COUNT = 1 THEN
               SELECT FU.USER_ID
                 INTO L_USER_ID
                 FROM FND_USER FU
                WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID
                  AND SYSDATE BETWEEN NVL(FU.START_DATE, SYSDATE - 1) AND
                      NVL(FU.END_DATE, SYSDATE + 1);
               RETURN L_USER_ID;
            ELSIF L_USER_COUNT > 1 THEN
               X_ERROR_MSG := '费控用户编码匹配多个当前有效 EBS 用户，USER_CODE=' ||
                              P_USER_CODE || '，PERSON_ID=' || L_EMPLOYEE_ID ||
                              '，USER_NAME=' || L_USER_LIST;
               RETURN NULL;
            ELSE
               SELECT COUNT(*), SUBSTR(LISTAGG(FU.USER_NAME, ',') WITHIN GROUP(ORDER BY FU.USER_NAME), 1, 1000)
                 INTO L_USER_COUNT, L_USER_LIST
                 FROM FND_USER FU
                WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID;

               IF L_USER_COUNT > 1 THEN
                  X_ERROR_MSG := '费控用户编码匹配多个 EBS 用户但没有当前有效用户，USER_CODE=' ||
                                 P_USER_CODE || '，PERSON_ID=' || L_EMPLOYEE_ID ||
                                 '，USER_NAME=' || L_USER_LIST;
               ELSE
                  X_ERROR_MSG := '费控用户编码未匹配当前有效 EBS 用户，USER_CODE=' ||
                                 P_USER_CODE || '，PERSON_ID=' || L_EMPLOYEE_ID;
               END IF;
               RETURN NULL;
            END IF;
         END IF;
      END GET_USER_ID;

   /*===============================================================
     Program Name:   GET_ERROR_MSG
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   阶段一从 CUX_PROCESS_DOC_HEC_PCK 下沉的公共能力
     Parameters  :   见包规范声明
     Return      :   见包规范声明
     Description :   保持原处理包业务逻辑不变，仅迁移实现位置。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua        从处理包下沉
   ===============================================================*/
   FUNCTION GET_ERROR_MSG(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2 IS
         L_ERROR_MSG VARCHAR2(4000);

         -- 发票头拒绝原因：AP 导入失败时优先取中文 Lookup 描述，取不到则保留原拒绝代码。
         CURSOR CUR_INTERFACE_HEAD IS
            SELECT NVL(FLV.DESCRIPTION, A.REJECT_LOOKUP_CODE) ERR_MSG
              FROM AP_INTERFACE_REJECTIONS A,
                   AP_INVOICES_INTERFACE   B,
                   FND_LOOKUP_VALUES       FLV
             WHERE A.PARENT_ID = B.INVOICE_ID
               AND A.PARENT_TABLE = 'AP_INVOICES_INTERFACE'
               AND FLV.LOOKUP_TYPE(+) = 'REJECT CODE'
               AND FLV.LOOKUP_CODE(+) = A.REJECT_LOOKUP_CODE
               AND FLV.LANGUAGE(+) = 'ZHS'
               AND B.INVOICE_ID = P_INVOICE_ID;

         -- 发票行拒绝原因：按 AP_INVOICE_LINES_INTERFACE 行表关联拒绝表，补充头表之外的明细错误。
         CURSOR CUR_INTERFACE_LINE IS
            SELECT NVL(FLV.DESCRIPTION, A.REJECT_LOOKUP_CODE) ERR_MSG
              FROM AP_INTERFACE_REJECTIONS    A,
                   AP_INVOICES_INTERFACE      B,
                   AP_INVOICE_LINES_INTERFACE C,
                   FND_LOOKUP_VALUES          FLV
             WHERE A.PARENT_ID = C.INVOICE_LINE_ID
               AND C.INVOICE_ID = B.INVOICE_ID
               AND A.PARENT_TABLE = 'AP_INVOICE_LINES_INTERFACE'
               AND FLV.LOOKUP_TYPE(+) = 'REJECT CODE'
               AND FLV.LOOKUP_CODE(+) = A.REJECT_LOOKUP_CODE
               AND FLV.LANGUAGE(+) = 'ZHS'
               AND B.INVOICE_ID = P_INVOICE_ID;
      BEGIN
         -- 初始化错误文本，后续按头/行两类拒绝原因拼接成并发日志可读信息。
         L_ERROR_MSG := NULL;

         -- 先拼接发票头导入错误，首次命中时增加分类前缀。
         FOR REC_HEAD IN CUR_INTERFACE_HEAD LOOP
            IF CUR_INTERFACE_HEAD%ROWCOUNT = 1 THEN
               L_ERROR_MSG := ' 发票头信息:';
            END IF;
            L_ERROR_MSG := L_ERROR_MSG || REC_HEAD.ERR_MSG;
         END LOOP;

         -- 再拼接发票行导入错误，便于定位具体行级科目、金额或税务校验失败。
         FOR REC_LINE IN CUR_INTERFACE_LINE LOOP
            IF CUR_INTERFACE_LINE%ROWCOUNT = 1 THEN
               L_ERROR_MSG := L_ERROR_MSG || ' 发票行信息:';
            END IF;
            L_ERROR_MSG := L_ERROR_MSG || REC_LINE.ERR_MSG;
         END LOOP;

         -- 限制返回长度，避免中间表 INT_MES 字段或并发输出因 AP 拒绝信息过长被截断报错。
         RETURN SUBSTRB(L_ERROR_MSG, 1, 1000);
      END GET_ERROR_MSG;

   /*===============================================================
     Program Name:   GET_VENDOR_INFO
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   阶段一从 CUX_PROCESS_DOC_HEC_PCK 下沉的公共能力
     Parameters  :   见包规范声明
     Return      :   见包规范声明
     Description :   保持原处理包业务逻辑不变，仅迁移实现位置。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua        从处理包下沉
   ===============================================================*/
   PROCEDURE GET_VENDOR_INFO(X_VENDOR_ID      OUT NUMBER,
                                X_VENDOR_SITE_ID OUT NUMBER,
                                P_EMPLOYEE_NO    IN VARCHAR2,
                                P_ORG_ID         IN NUMBER) IS
      -- GET_VENDOR_INFO 主处理开始，先设置默认返回值并进入当前业务节点。
      BEGIN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始获取员工供应商信息，EMPLOYEE_NO=' || P_EMPLOYEE_NO ||
                 '，ORG_ID=' || P_ORG_ID, P_MODULE => 'GET_VENDOR_INFO', P_PACKAGE_NAME => G_PKG_NAME);

         SELECT PVS.VENDOR_ID,
                PVS.VENDOR_SITE_ID
           INTO X_VENDOR_ID,
                X_VENDOR_SITE_ID
           FROM PER_ALL_PEOPLE_F PPF,
                PO_VENDORS PV,
                PO_VENDOR_SITES_ALL PVS
          WHERE PPF.ATTRIBUTE2 = P_EMPLOYEE_NO
            AND PPF.PERSON_ID = PV.EMPLOYEE_ID
            AND PV.VENDOR_TYPE_LOOKUP_CODE = 'EMPLOYEE'
            AND PV.VENDOR_ID = PVS.VENDOR_ID
             AND PVS.ORG_ID = P_ORG_ID
             AND SYSDATE BETWEEN NVL(PPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                 NVL(PPF.EFFECTIVE_END_DATE, SYSDATE + 1)
             AND SYSDATE BETWEEN PV.START_DATE_ACTIVE AND
                 NVL(PV.END_DATE_ACTIVE, SYSDATE + 1)
             /**
              * @Description
                 v1.1 2026-05-07 16:10:00 修正供应商地点失效判断；
                                         原逻辑会将未来失效的地点误判为无效，导致员工供应商取值失败。
              * @Author echizen_hua
              * @Date 2026-05-07 16:10:00
              **/
             AND (PVS.INACTIVE_DATE IS NULL OR PVS.INACTIVE_DATE > SYSDATE);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '获取员工供应商信息成功，VENDOR_ID=' || X_VENDOR_ID ||
                 '，VENDOR_SITE_ID=' || X_VENDOR_SITE_ID, P_MODULE => 'GET_VENDOR_INFO', P_PACKAGE_NAME => G_PKG_NAME);
      EXCEPTION
         WHEN OTHERS THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '获取员工供应商信息失败，EMPLOYEE_NO=' || P_EMPLOYEE_NO ||
                    '，ORG_ID=' || P_ORG_ID ||
                    '，错误：' || SQLCODE || SQLERRM, P_MODULE => 'GET_VENDOR_INFO', P_PACKAGE_NAME => G_PKG_NAME);
            X_VENDOR_ID      := NULL;
            X_VENDOR_SITE_ID := NULL;
      END GET_VENDOR_INFO;

   /*===============================================================
     Program Name:   RELEASE_STALE_INTERFACE_LOCKS
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   阶段一从 CUX_PROCESS_DOC_HEC_PCK 下沉的公共能力
     Parameters  :   见包规范声明
     Return      :   见包规范声明
     Description :   保持原处理包业务逻辑不变，仅迁移实现位置。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua        从处理包下沉
   ===============================================================*/
   PROCEDURE RELEASE_STALE_INTERFACE_LOCKS(P_TIMEOUT_MINUTES IN NUMBER DEFAULT 120) IS
         L_TIMEOUT_MINUTES NUMBER := NVL(P_TIMEOUT_MINUTES, 120);
         L_REIMB_COUNT     NUMBER := 0;
         L_PREPAY_COUNT    NUMBER := 0;
         L_APPLY_COUNT     NUMBER := 0;
         -- vinsion@2026-05-28 新增：取消核销锁释放计数
         L_UNAPPLY_COUNT   NUMBER := 0;
         L_PAY_COUNT       NUMBER := 0;
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始释放 HEC 超时中间表锁，P_TIMEOUT_MINUTES=' || L_TIMEOUT_MINUTES, P_MODULE => 'RELEASE_STALE_INTERFACE_LOCKS', P_PACKAGE_NAME => G_PKG_NAME);

         -- 1. 应付发票头锁释放：仅处理 HEC 来源、超时且原并发请求不在等待/运行中的记录。
         UPDATE CUX_REIMB_INVOICE_H H
            SET H.OBJECT_VERSION_NUMBER = 1,
                -- NEW 状态的超时锁需要写明释放原因，已进入处理结果状态的单据保留原业务信息。
                H.INT_MES               = CASE
                                              WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                               SUBSTRB('超时锁已释放，原请求ID=' || H.REQUEST_ID,
                                                       1,
                                                       500)
                                              ELSE
                                               H.INT_MES
                                           END,
                H.LAST_UPDATE_DATE      = SYSDATE,
                H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                H.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
          WHERE H.SOURCE = G_DOC_SOURCE
            AND H.OBJECT_VERSION_NUMBER = 2
            AND H.INT_STATUS IN
                (G_STATUS_NEW,
                 G_STATUS_ERROR,
                 G_STATUS_IMPORT_SUCCESS,
                 G_STATUS_VALIDATE_FAILED,
                 G_STATUS_COMPLETE)
            AND H.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
            -- 原请求仍处于 Pending/Running 时不释放，避免误抢正在执行的并发请求数据。
            AND NOT EXISTS
          (SELECT 1
                   FROM FND_CONCURRENT_REQUESTS FCR
                  WHERE FCR.REQUEST_ID = H.REQUEST_ID
                    AND FCR.PHASE_CODE IN ('P', 'R'));
         L_REIMB_COUNT := SQL%ROWCOUNT;

         -- 2. 预付款发票头锁释放：保留已进入业务结果状态的错误信息，只释放处理锁标识。
         UPDATE CUX_CHECKS_REQUEST_H H
            SET H.OBJECT_VERSION_NUMBER = 1,
                -- 预付款头 NEW 状态写入释放原因，其它状态避免覆盖导入或验证阶段错误信息。
                H.INT_MES               = CASE
                                              WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                               SUBSTRB('超时锁已释放，原请求ID=' || H.REQUEST_ID,
                                                       1,
                                                       1000)
                                              ELSE
                                               H.INT_MES
                                           END,
                H.LAST_UPDATE_DATE      = SYSDATE,
                H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID
          WHERE H.SOURCE = G_DOC_SOURCE
            AND H.OBJECT_VERSION_NUMBER = 2
            AND H.INT_STATUS IN
                (G_STATUS_NEW,
                 G_STATUS_ERROR,
                 G_STATUS_IMPORT_SUCCESS,
                 G_STATUS_VALIDATE_FAILED,
                 G_STATUS_COMPLETE)
            AND H.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
            -- 同样排除仍在运行的原请求，防止预付款导入中途被其它请求解锁重跑。
            AND NOT EXISTS
          (SELECT 1
                   FROM FND_CONCURRENT_REQUESTS FCR
                  WHERE FCR.REQUEST_ID = H.REQUEST_ID
                    AND FCR.PHASE_CODE IN ('P', 'R'));
         L_PREPAY_COUNT := SQL%ROWCOUNT;

         -- 3. 预付款核销锁释放：兼容新状态和原接口历史状态，避免历史未处理数据被锁死。
         UPDATE CUX_ERP_PREPAY_NUM_APPLY A
            SET A.OBJECT_VERSION_NUMBER = 1,
                -- NEW/UNPROCESS 代表未形成最终业务结果，可写入释放提示；错误/完成状态保留原处理信息。
                A.INT_MES               = CASE
                                              WHEN A.INT_STATUS IN (G_STATUS_NEW, 'UNPROCESS') THEN
                                               SUBSTRB('超时锁已释放，原请求ID=' || A.REQUEST_ID,
                                                       1,
                                                       1000)
                                              ELSE
                                               A.INT_MES
                                           END,
                A.LAST_UPDATE_DATE      = SYSDATE,
                A.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                A.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
          WHERE A.OBJECT_VERSION_NUMBER = 2
            AND A.INT_STATUS IN
                (G_STATUS_NEW,
                 G_STATUS_ERROR,
                 G_STATUS_COMPLETE,
                 'UNPROCESS',
                 'VALIDATE_FAILED',
                 'FAILED')
            AND A.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
            -- 核销原请求仍在运行时禁止释放，避免标准发票与预付款发票重复核销。
            AND NOT EXISTS
          (SELECT 1
                   FROM FND_CONCURRENT_REQUESTS FCR
                  WHERE FCR.REQUEST_ID = A.REQUEST_ID
                    AND FCR.PHASE_CODE IN ('P', 'R'));
         L_APPLY_COUNT := SQL%ROWCOUNT;

         -- vinsion@2026-05-28 新增：预付款取消核销锁释放
         -- 3.1 取消核销锁释放：NEW/ERROR 状态的超时锁需要释放，COMPLETE/ERROR 业务结果保留原处理信息
         UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY U
            SET U.OBJECT_VERSION_NUMBER = 1,
                U.INT_MES               = CASE
                                             WHEN U.INT_STATUS = G_STATUS_NEW THEN
                                              SUBSTRB('超时锁已释放，原请求ID=' || U.REQUEST_ID,
                                                      1,
                                                      1000)
                                             ELSE
                                              U.INT_MES
                                          END,
                U.LAST_UPDATE_DATE      = SYSDATE,
                U.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                U.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
          WHERE U.OBJECT_VERSION_NUMBER = 2
            AND U.INT_STATUS IN
                (G_STATUS_NEW,
                 G_STATUS_ERROR,
                 G_STATUS_COMPLETE)
            AND U.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
            AND NOT EXISTS
          (SELECT 1
                   FROM FND_CONCURRENT_REQUESTS FCR
                  WHERE FCR.REQUEST_ID = U.REQUEST_ID
                    AND FCR.PHASE_CODE IN ('P', 'R'));
         L_UNAPPLY_COUNT := SQL%ROWCOUNT;

         -- 4. 付款计划锁释放：COMPLETED/ERROR 的处理结果不覆盖，只释放异常残留的处理中标识。
         UPDATE CUX_PAYMENT_SCHEDULES CPS
            SET CPS.OBJECT_VERSION_NUMBER = 1,
                -- COMPLETED/ERROR 已是业务结果；历史 SUCCESS/FAILED 兼容保留原处理信息，未完成记录才写入超时释放提示供重跑定位。
                CPS.INT_MES = CASE
                                 WHEN CPS.INT_STATUS IN (G_PAY_STATUS_SUCCESS,
                                                         G_PAY_STATUS_FAILED,
                                                         G_PAY_STATUS_LEGACY_SUCCESS,
                                                         G_PAY_STATUS_LEGACY_FAILED) THEN
                                  CPS.INT_MES
                                 ELSE
                                  SUBSTRB('超时锁已释放，原请求ID=' || CPS.REQUEST_ID,
                                          1,
                                          500)
                               END,
                CPS.LAST_UPDATE_DATE = SYSDATE
          WHERE CPS.OBJECT_VERSION_NUMBER = 2
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_SUCCESS,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED,
                                   G_PAY_STATUS_LEGACY_SUCCESS)
            AND CPS.LAST_UPDATE_DATE < SYSDATE - L_TIMEOUT_MINUTES / 1440
            -- 原付款计划请求仍在运行时不释放，避免拆分付款计划时被并发请求重复 DML。
            AND NOT EXISTS
          (SELECT 1
                   FROM FND_CONCURRENT_REQUESTS FCR
                  WHERE FCR.REQUEST_ID = CPS.REQUEST_ID
                    AND FCR.PHASE_CODE IN ('P', 'R'));
         L_PAY_COUNT := SQL%ROWCOUNT;

         -- 5. 自治事务统一提交释放结果，避免被外层业务回滚重新带回锁定状态。
         COMMIT;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 超时中间表锁完成，应付发票=' || L_REIMB_COUNT ||
                 '，预付款发票=' || L_PREPAY_COUNT ||
                 '，预付款核销=' || L_APPLY_COUNT ||
                 '，预付款取消核销=' || L_UNAPPLY_COUNT ||
                 '，付款计划=' || L_PAY_COUNT, P_MODULE => 'RELEASE_STALE_INTERFACE_LOCKS', P_PACKAGE_NAME => G_PKG_NAME);
      EXCEPTION
         -- 6. 释放失败时回滚自治事务并记录调用栈，主流程后续仍可继续按业务异常处理。
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 超时中间表锁失败：' || SQLCODE || SQLERRM ||
                    '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_STALE_INTERFACE_LOCKS', P_PACKAGE_NAME => G_PKG_NAME);
      END RELEASE_STALE_INTERFACE_LOCKS;

   /*===============================================================
     Program Name:   RESOLVE_INVOICE_PUB_PRI_FLAG
     Author      :   echizen_hua
     Created     :   2026-12-28
     Purpose     :   根据供应商银行账户付款属性二次识别 AP 发票弹性域公私标识
     Parameters  :
                  in     P_ORIG_ATTR12        -- 接口头表原始公私标识（ATTRIBUTE12）
                  in     P_VENDOR_ID          -- EBS 供应商 ID（AP_SUPPLIERS.VENDOR_ID）
                  in     P_VENDOR_SITE_ID     -- EBS 供应商地点 ID，可为空
                  in     P_BANK_ACCOUNT_NUM   -- 收款银行账号
                  in     P_BANK_PARTY_ID      -- 费控传入银行 PARTY_ID，仅用于多条记录优先消歧
                  in     P_BRANCH_PARTY_ID    -- 费控传入分行 PARTY_ID，仅用于多条记录优先消歧
                  in     P_DOC_NUM            -- 单据号/发票号，仅用于日志定位
                  in     P_PACKAGE_NAME       -- 调用包名，默认工具包名
     Return      :   VARCHAR2                 -- 写入 AP_INVOICES_INTERFACE.ATTRIBUTE12 的公私标识
     Description :   仅对接口头表 ATTRIBUTE12='1'（对公）的单据，按当前供应商及收款银行账号
                     反查 IBY_EXT_BANK_ACCOUNTS.ATTRIBUTE1（付款属性，值集 1018640：0=对私、1=对公）；
                     当且仅当识别为 '0' 时返回 '0' 更新发票弹性域，其余场景兜底保留原值。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RESOLVE_INVOICE_PUB_PRI_FLAG(P_ORIG_ATTR12      IN VARCHAR2,
                                         P_VENDOR_ID        IN NUMBER,
                                         P_VENDOR_SITE_ID   IN NUMBER DEFAULT NULL,
                                         P_BANK_ACCOUNT_NUM IN VARCHAR2,
                                         P_BANK_PARTY_ID    IN NUMBER DEFAULT NULL,
                                         P_BRANCH_PARTY_ID  IN NUMBER DEFAULT NULL,
                                         P_DOC_NUM          IN VARCHAR2 DEFAULT NULL,
                                         P_PACKAGE_NAME     IN VARCHAR2 DEFAULT G_PKG_NAME)
      RETURN VARCHAR2 IS
      L_MODULE              CONSTANT VARCHAR2(40) := 'RESOLVE_INVOICE_PUB_PRI_FLAG';
      L_CALLER_PKG          VARCHAR2(50) := NVL(P_PACKAGE_NAME, G_PKG_NAME);
      L_ORIG_TRIM           VARCHAR2(150) := TRIM(P_ORIG_ATTR12);
      L_ACCT_NORM           VARCHAR2(240);
      L_EXT_BANK_ACCOUNT_ID NUMBER;
      L_BANK_ATTR1          VARCHAR2(150);
      L_IS_ACTIVE_FLAG      NUMBER;
   BEGIN
      -- 1. 入口判定：仅当接口原公私标识为 '1'（对公）时才执行银行账户二次识别；员工单('0')或空值原样返回。
      IF NVL(L_ORIG_TRIM, '#') <> '1' THEN
         RETURN P_ORIG_ATTR12;
      END IF;

      -- 1.1 规范化收款银行账号：去除首尾空白、空格、制表符及回车换行，避免格式空白导致匹配失败。
      L_ACCT_NORM := TRIM(REPLACE(REPLACE(REPLACE(REPLACE(P_BANK_ACCOUNT_NUM, ' ', ''), CHR(9), ''), CHR(13), ''), CHR(10), ''));

      -- 1.2 供应商 ID 或银行账号为空时无法绑定供应商银行账户，记录跟踪日志并保留原标识 '1'。
      IF P_VENDOR_ID IS NULL OR L_ACCT_NORM IS NULL THEN
         LOG_MSG(P_MSG          => '对公单据缺少供应商ID或收款银行账号，跳过银行付款属性二次识别，保留原公私标识=' ||
                                   NVL(P_ORIG_ATTR12, 'NULL') ||
                                   '，DOC_NUM=' || NVL(P_DOC_NUM, 'NULL') ||
                                   '，VENDOR_ID=' || NVL(TO_CHAR(P_VENDOR_ID), 'NULL') ||
                                   '，BANK_ACCOUNT=' || NVL(P_BANK_ACCOUNT_NUM, 'NULL'),
                 P_MODULE       => L_MODULE,
                 P_PACKAGE_NAME => L_CALLER_PKG);
         RETURN P_ORIG_ATTR12;
      END IF;

      -- 2. 按当前供应商 + 银行账号沿与主数据同步同源的付款工具链查询 IBY_EXT_BANK_ACCOUNTS.ATTRIBUTE1。
      --    限定当前供应商(APS.VENDOR_ID = P_VENDOR_ID)防止全库跨供应商同账号串用；
      --    多条候选按“有效期内 > 非空付款属性 > 供应商头层 > 匹配分行/银行 > 优先级 > 最近更新”确定性消歧。
      BEGIN
         SELECT EXT_BANK_ACCOUNT_ID,
                BANK_ATTR1,
                IS_ACTIVE_FLAG
           INTO L_EXT_BANK_ACCOUNT_ID,
                L_BANK_ATTR1,
                L_IS_ACTIVE_FLAG
           FROM (SELECT IEBA.EXT_BANK_ACCOUNT_ID,
                        TRIM(IEBA.ATTRIBUTE1) BANK_ATTR1,
                        CASE
                           WHEN (PIU.END_DATE IS NULL OR TRUNC(PIU.END_DATE) >= TRUNC(SYSDATE))
                            AND (IEP.INACTIVE_DATE IS NULL OR TRUNC(IEP.INACTIVE_DATE) >= TRUNC(SYSDATE))
                            AND (IEBA.END_DATE IS NULL OR TRUNC(IEBA.END_DATE) >= TRUNC(SYSDATE))
                            AND (PIU.START_DATE IS NULL OR TRUNC(PIU.START_DATE) <= TRUNC(SYSDATE))
                            AND (IEBA.START_DATE IS NULL OR TRUNC(IEBA.START_DATE) <= TRUNC(SYSDATE)) THEN
                            1
                           ELSE
                            0
                        END IS_ACTIVE_FLAG
                   FROM AP_SUPPLIERS            APS,
                        IBY_EXTERNAL_PAYEES_ALL IEP,
                        IBY_PMT_INSTR_USES_ALL  PIU,
                        IBY_EXT_BANK_ACCOUNTS   IEBA
                  WHERE APS.VENDOR_ID = P_VENDOR_ID
                    AND IEP.PAYEE_PARTY_ID = APS.PARTY_ID
                    AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
                    AND PIU.EXT_PMT_PARTY_ID = IEP.EXT_PAYEE_ID
                    AND PIU.INSTRUMENT_TYPE = 'BANKACCOUNT'
                    AND PIU.PAYMENT_FLOW = 'DISBURSEMENTS'
                    AND IEBA.EXT_BANK_ACCOUNT_ID = PIU.INSTRUMENT_ID
                    AND (IEP.SUPPLIER_SITE_ID IS NULL OR
                        (P_VENDOR_SITE_ID IS NOT NULL AND IEP.SUPPLIER_SITE_ID = P_VENDOR_SITE_ID))
                    AND (REPLACE(TRIM(IEBA.BANK_ACCOUNT_NUM), ' ', '') = L_ACCT_NORM OR
                        (IEBA.BANK_ACCOUNT_NUM_ELECTRONIC IS NOT NULL AND
                         REPLACE(TRIM(IEBA.BANK_ACCOUNT_NUM_ELECTRONIC), ' ', '') = L_ACCT_NORM))
                  ORDER BY CASE
                              WHEN (PIU.END_DATE IS NULL OR TRUNC(PIU.END_DATE) >= TRUNC(SYSDATE))
                               AND (IEP.INACTIVE_DATE IS NULL OR TRUNC(IEP.INACTIVE_DATE) >= TRUNC(SYSDATE))
                               AND (IEBA.END_DATE IS NULL OR TRUNC(IEBA.END_DATE) >= TRUNC(SYSDATE))
                               AND (PIU.START_DATE IS NULL OR TRUNC(PIU.START_DATE) <= TRUNC(SYSDATE))
                               AND (IEBA.START_DATE IS NULL OR TRUNC(IEBA.START_DATE) <= TRUNC(SYSDATE)) THEN
                               0
                              ELSE
                               1
                           END,
                           CASE
                              WHEN TRIM(IEBA.ATTRIBUTE1) IN ('0', '1') THEN
                               0
                              ELSE
                               1
                           END,
                           CASE
                              WHEN IEP.SUPPLIER_SITE_ID IS NULL THEN
                               0
                              ELSE
                               1
                           END,
                           CASE
                              WHEN P_BRANCH_PARTY_ID IS NOT NULL AND IEBA.BRANCH_ID = P_BRANCH_PARTY_ID THEN
                               0
                              ELSE
                               1
                           END,
                           CASE
                              WHEN P_BANK_PARTY_ID IS NOT NULL AND IEBA.BANK_ID = P_BANK_PARTY_ID THEN
                               0
                              ELSE
                               1
                           END,
                           PIU.ORDER_OF_PREFERENCE ASC NULLS LAST,
                           IEBA.LAST_UPDATE_DATE DESC NULLS LAST,
                           IEBA.EXT_BANK_ACCOUNT_ID DESC)
          WHERE ROWNUM = 1;
      EXCEPTION
         -- 2.1 未匹配到当前供应商下该银行账号时，兜底保留原公私标识 '1' 并记日志。
         WHEN NO_DATA_FOUND THEN
            LOG_MSG(P_MSG          => '未在当前供应商银行账户中匹配到该账号，保留原公私标识=' ||
                                      P_ORIG_ATTR12 ||
                                      '，DOC_NUM=' || NVL(P_DOC_NUM, 'NULL') ||
                                      '，VENDOR_ID=' || P_VENDOR_ID ||
                                      '，BANK_ACCOUNT=' || L_ACCT_NORM,
                    P_MODULE       => L_MODULE,
                    P_PACKAGE_NAME => L_CALLER_PKG);
            RETURN P_ORIG_ATTR12;
      END;

      -- 3. 命中银行账户后按付款属性判定：仅当付款属性为 '0'（对私）时更新为 '0'；否则维持原值 '1'。
      IF L_BANK_ATTR1 = '0' THEN
         LOG_MSG(P_MSG          => '发票弹性域公私标识二次识别命中对私账户，已由 1 更新为 0（对私），DOC_NUM=' ||
                                   NVL(P_DOC_NUM, 'NULL') ||
                                   '，VENDOR_ID=' || P_VENDOR_ID ||
                                   '，BANK_ACCOUNT=' || L_ACCT_NORM ||
                                   '，EXT_BANK_ACCOUNT_ID=' || L_EXT_BANK_ACCOUNT_ID ||
                                   '，ACTIVE_FLAG=' || L_IS_ACTIVE_FLAG,
                 P_MODULE       => L_MODULE,
                 P_PACKAGE_NAME => L_CALLER_PKG);
         RETURN '0';
      END IF;

      -- 3.1 银行账户付款属性为 '1'（对公）或为空/其它值时，保留原公私标识不变并记录核对日志。
      LOG_MSG(P_MSG          => '发票弹性域公私标识二次识别维持原值=' || P_ORIG_ATTR12 ||
                                '，银行付款属性=' || NVL(L_BANK_ATTR1, 'NULL') ||
                                '，DOC_NUM=' || NVL(P_DOC_NUM, 'NULL') ||
                                '，VENDOR_ID=' || P_VENDOR_ID ||
                                '，BANK_ACCOUNT=' || L_ACCT_NORM ||
                                '，EXT_BANK_ACCOUNT_ID=' || L_EXT_BANK_ACCOUNT_ID ||
                                '，ACTIVE_FLAG=' || L_IS_ACTIVE_FLAG,
              P_MODULE       => L_MODULE,
              P_PACKAGE_NAME => L_CALLER_PKG);
      RETURN P_ORIG_ATTR12;
   EXCEPTION
      -- 4. 非阻断兜底：任何意外查询异常均只记录日志并返回接口原值，不影响 AP 发票生成主流程。
      WHEN OTHERS THEN
         LOG_MSG(P_MSG          => '发票弹性域公私标识二次识别异常，兜底保留原值=' ||
                                   NVL(P_ORIG_ATTR12, 'NULL') ||
                                   '，DOC_NUM=' || NVL(P_DOC_NUM, 'NULL') ||
                                   '，VENDOR_ID=' || NVL(TO_CHAR(P_VENDOR_ID), 'NULL') ||
                                   '，BANK_ACCOUNT=' || NVL(P_BANK_ACCOUNT_NUM, 'NULL') ||
                                   '，错误=' || SQLCODE || SQLERRM,
                 P_MODULE       => L_MODULE,
                 P_PACKAGE_NAME => L_CALLER_PKG);
         RETURN P_ORIG_ATTR12;
   END RESOLVE_INVOICE_PUB_PRI_FLAG;
END CUX_PROCESS_DOC_HEC_UTIL_PKG;
/
