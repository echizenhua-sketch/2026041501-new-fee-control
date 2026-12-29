CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 应付发票业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责应付发票锁定、生成 AP 标准发票、验证、付款计划与自动核销。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出应付发票流程。
   *     V1.1     2026-07-16  echizen_hua      自动核销 FREEZE/RELEASE 传入统一 LOCK_REQUEST_ID
   *     V1.2     2026-07-20  echizen_hua      费用类 PO 行(LINE_TYPE_ID=1020)按 ATTRIBUTE7 取 SKU 匹配接收
   *     V1.3     2026-07-20  echizen_hua      费用类 PO 匹配成功后写 AP 接口不回写物料ID，仅回写物料描述
   *     V1.4     2026-07-21  echizen_hua      后置创建付款计划传入统一 LOCK_REQUEST_ID
   *     V1.5     2026-07-21  echizen_hua      匹配接收允许已取消发运行上的未开票接收
   *     V1.6     2026-07-23  echizen_hua      支持 MATCH_QUANTITY 负数冲减已开票接收
   *     V1.7     2026-07-23  echizen_hua      同 PO+物料按 MATCH_QUANTITY 绝对值从小到大匹配
   *     V1.8     2026-07-23  echizen_hua      存在 PO 匹配成功行时发票类型强制 MIXED
   *     V1.9     2026-07-23  echizen_hua      方案A：负数PO行写接口前预检，已开票量不足则整单失败(1045)
   *     V1.10    2026-07-24  echizen_hua      ATTRIBUTE1 预算开关归一化 Y/N，避免长中文触发 ORA-06502
   *     V2.0     2026-07-24  echizen_hua      负数PO同票闭环：合并预检(POS_EFF)+先正后负+会话拟开账本；负向必须冲满；AMOUNT负匹配1046；实处理未冲满1047
   *     V2.1     2026-07-24  echizen_hua      负向COUNT=0禁止skip(1047)；null正MATCH计入POS_EFF；候选含AMOUNT即1046；失败行定位绑定同行
   *     V2.2     2026-07-25  echizen_hua      负数预检扣减CUX同向在途预占，与预占过程同口径，消除预检过实处理1047
   *     V2.3     2026-07-27  echizen_hua      候选接收事务为0时增加只读诊断，行消息给出具体不匹配维度
   *     V2.4     2026-07-27  echizen_hua      负数预检改全量收集：所有失败组检完并逐行回写原因，预检候选为0也接入诊断
   *     V2.5     2026-07-29  echizen_hua      负数冲减允许业务确认已关闭 PO/发运行，正向匹配仍排除关闭状态
   *     V2.6     2026-07-30  echizen_hua      负数行优先绑定 RETURN TO RECEIVING；存在退货但数量不足时报错，不 fallback 旧冲减逻辑
   *     V2.7     2026-07-30  echizen_hua      同票退货绑定组内正数按源 RECEIVE/MATCH 毛接收上限匹配，避免正数净量与负数退货重复扣减
   *     V2.8     2026-07-30  echizen_hua      修复退货 RT 绑定模式预占数量重复扣减，避免同票多负数行误判退货数量不足
   *     V2.9     2026-07-30  echizen_hua      负数/退货匹配写 AP 接口补 PO_DISTRIBUTION_ID 与 UOM；负向接口落到源 RECEIVE，避免 AP 拒收 RETURN TO RECEIVING
   *     V3.0     2026-07-30  echizen_hua      同票退货对组正数：候选查询前识别对组，放开关闭态并只留退货源 RECEIVE，保证全退场景正数可毛开
   *     V3.1     2026-07-31  echizen_hua      退货对组正数改为源 RECEIVE 优先 + 严格候选兜底，修复同组正数行被锁死在单一源 RECEIVE 导致其余行少匹配
   *     V3.2     2026-08-05  echizen_hua      按订单类型(ATTRIBUTE1)切换接收日期匹配口径：采购支付/OEM/模具流程按库存接收日期(DELIVER)严格匹配并按期内入库量封顶，推广物料及其余类型维持暂收日期
   *     V3.3     2026-08-12  echizen_hua      抵充货款(DEDPAY)发票按供应商名称精确匹配客户编码写 AP 接口 ATTRIBUTE15，多码/无码不写并记差异日志
   *     V3.4     2026-08-12  echizen_hua      GET_DEDPAY_CUSTOMER_CODE 提升为规范公开方法，供付款计划包路径二关联前期发票时复用
   *     V3.5     2026-08-14  echizen_hua      正数 QUANTITY 匹配统一按毛接收可开票(接收+纠正-已开票)，不再扣减退货；退货由后续负数/红字单据回收，负数预检 POS_EFFECTIVE 同口径
   *     V3.6     2026-08-19  echizen_hua      三项全空时按事务明细先处理 RECEIVE/DELIVER 正向，再逐笔处理期间内 RETURN TO VENDOR 负向
   *     V3.7     2026-08-20  echizen_hua      自动模式同期间存在 RTV 时仅定向放开同发运行 CLOSED/CLOSED FOR INVOICE，所有匹配路径永久排除 FINALLY CLOSED
   *     V3.8     2026-08-21  echizen_hua      自动退货按订单日期口径选唯一事务类型：DELIVER 口径取 RTR，RECEIVE 口径取 RTV
   *     V3.9     2026-08-26  echizen_hua      MATCH_QUANTITY 为空时自动匹配符合条件的正向与负向退货事务（先正后负），扩展 GET_AUTO_RETURN_LINES 支持 PO/物料过滤
   *     V4.0     2026-09-04  liguanhua        方案B：无 PO 匹配成功行且发票类型为 CREDIT 时，若单据为纯费用冲销单（无税），写入 AP 接口时将发票类型转为 EXPENSE REPORT，避免触发系统级采购税推导规则带出默认税行导致头行金额不一致暂挂(LINE VARIANCE)。
   *     V4.1     2026-09-16  liguanhua        对公收款单（ATTRIBUTE1 为对公收款单或发票号以 AR 开头）强制排除 PO 匹配逻辑，即使发票头存在接收起止日期亦直接进入费用报销路径，跳过负数 PO 预检，避免误判为采购接收匹配导致 1042 报错。
   *     V4.2     2026-09-28  liguanhua        应付发票生成接口中 INVOICE_DATE、GOODS_RECEIVED_DATE、INVOICE_RECEIVED_DATE、TERMS_DATE 赋值逻辑与 GL_DATE 对齐取 R_INVOICES_H.GL_DATE。
   *     V4.3     2026-10-09  liguanhua        0金额发票无需传入付款计划，放开前置校验直接生成发票；标准程序自动生成0金额计划行，后置跳过自定义付款计划创建。
   *     V4.4     2026-10-28  liguanhua        GET_AUTO_RETURN_LINES 增加有效可用量过滤：自动模式排除已被历史/并发单据完全占用的退货候选(QUANTITY - OCC_NEG_QTY <= 0)，避免重叠期间历史退货误计入期望退货数引发 1047 报错。
   *     V4.5     2026-11-05  liguanhua        PO 匹配行写入 AP_INVOICE_LINES_INTERFACE.DESCRIPTION 优先取 PO 行摘要(PO_LINES_ALL.ITEM_DESCRIPTION)，为空时兜底取 HEC 行描述。
   *     V4.6     2026-12-28  echizen_hua      写入 AP_INVOICES_INTERFACE.ATTRIBUTE12 时，对公单据(ATTRIBUTE12='1')调用 CUX_PROCESS_DOC_HEC_UTIL_PKG.RESOLVE_INVOICE_PUB_PRI_FLAG 按供应商银行账户付款属性二次识别，对私('0')时自动更新发票弹性域公私标识，接口头表原值保持不变。
   *===============================================================*/

/*===============================================================
   *    Program Name:   PROCESS_REIMB_INVOICE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 应付发票中间表数据，生成并验证 AP 标准发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_BATCH_NAME                   AP 发票批名
                        P_GROUP_ID                     HEC 接收批/组标识
                        P_INVOICE_NUM                  发票号码，传入时只处理单张发票
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06   echizen_hua     Creation
   *     V2.0     2026-07-15   liguanhua       阶段二：迁移到独立包
     ===============================================================*/
   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                   RETCODE      OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                   P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID   IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL);

   -- 以下方法同时供入口包包装与后续扩展调用

   PROCEDURE FREEZE_REIMB_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2, X_MSG_DATA OUT NOCOPY VARCHAR2, X_LOCK_COUNT OUT NOCOPY NUMBER, P_COMPANY_CODE IN NUMBER, P_GROUP_ID IN VARCHAR2, P_INVOICE_NUM IN VARCHAR2);

   PROCEDURE RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID IN NUMBER, P_RELEASE_MSG IN VARCHAR2);

   PROCEDURE UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID IN NUMBER, P_RETURN_STA IN VARCHAR2, P_RETURN_CODE IN VARCHAR2, P_RETURN_MES IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL, P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y');

   PROCEDURE PROCESS_ONE_REIMB_INVOICE(RETCODE OUT VARCHAR2, ERRBUF OUT VARCHAR2, P_ORG_ID IN NUMBER, P_INVOICE_INTERFACE_ID IN NUMBER, P_BATCH_NAME IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);

   /*===============================================================
     Program Name:   GET_DEDPAY_CUSTOMER_CODE
     Author      :   echizen_hua
     Created     :   2026-08-12
     Purpose     :   抵充货款(DEDPAY)按供应商名称精确匹配客户编码
     Parameters  :
                  in     P_VENDOR_NAME          -- 供应商名称（PO_VENDORS.VENDOR_NAME）
                  in     P_INVOICE_INTERFACE_ID -- 接口 ID，仅日志定位，调用方无此上下文时可传 NULL
                  out    X_CUSTOMER_CODE        -- 匹配到的客户编码；多码或无码时为空，不写入
                  out    X_MATCH_MSG            -- 匹配结果/差异信息
     Return      :   无
     Description :   按供应商名称与客户名称(HZ_PARTIES.PARTY_NAME)精确匹配：
                     唯一命中返回客户编码；多码/无码返回空并记差异日志，由财务人工复核补录。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-12   echizen_hua       Creation（包体私有）
     V1.1      2026-08-12   echizen_hua       V3.4 提升为规范公开方法，供付款计划包抵充关联复用
   ===============================================================*/
   PROCEDURE GET_DEDPAY_CUSTOMER_CODE(P_VENDOR_NAME          IN VARCHAR2,
                                      P_INVOICE_INTERFACE_ID IN NUMBER,
                                      X_CUSTOMER_CODE        OUT VARCHAR2,
                                      X_MATCH_MSG            OUT VARCHAR2);

END CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 应付发票业务流实现。
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V4.7     2026-12-29  echizen_hua      新增 CLEAN_PO_SESSION_GT，在 AP 标准导入前后及单张发票处理结束兜底清理会话级临时表 PO_SESSION_GT，防范 Oracle 标准包 PO_AP_INVOICE_MATCH_GRP.GET_AMOUNT_TO_RETAIN 异常未清理导致的跨单 O(K^2) 雪崩。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG';
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DOC_SOURCE       CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_AP_IMPORT_SOURCE CONSTANT VARCHAR2(80) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_AP_IMPORT_SOURCE;
   G_STATUS_NEW             CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_NEW;
   G_STATUS_COMPLETE        CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_STATUS_ERROR           CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_ERROR;
   G_STATUS_IMPORT_SUCCESS  CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_IMPORT_SUCCESS;
   G_STATUS_VALIDATE_FAILED CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_VALIDATE_FAILED;
   G_FK_PROXY_CODE  CONSTANT VARCHAR2(20) := 'N_HEC';
   G_PS_PROXY_CODE  CONSTANT VARCHAR2(20) := 'PS';
   G_RMA_PROXY_CODE CONSTANT VARCHAR2(20) := 'OM_RMA';
   -- 费用类 PO 行类型：该类型行 ITEM_ID 常为空，SKU 物料 ID 存于 ATTRIBUTE7。
   G_EXPENSE_LINE_TYPE_ID CONSTANT NUMBER := 1020;

   -- V3.2：PO 匹配接收日期口径。RECEIVE=暂收接收日期（RECEIVE 事务日期，V3.1 及以前默认口径）；
   --       DELIVER=库存接收日期（RECEIVE 子树上 DELIVER 事务日期），用于采购类订单流程。
   G_DATE_BASIS_RECEIVE CONSTANT VARCHAR2(10) := 'RECEIVE';
   G_DATE_BASIS_DELIVER CONSTANT VARCHAR2(10) := 'DELIVER';
   -- V3.8：自动退货匹配的唯一事务类型。DELIVER 口径在入库层冲减，RECEIVE 口径在暂收层冲减。
   G_AUTO_RETURN_TYPE_RTR CONSTANT VARCHAR2(30) := 'RETURN TO RECEIVING';
   G_AUTO_RETURN_TYPE_RTV CONSTANT VARCHAR2(30) := 'RETURN TO VENDOR';
   -- V3.2：库存接收日期口径的订单类型前缀（发票头 ATTRIBUTE1，HEC 传"单据类型-流程名"）。
   --       PROD 实际值括号全半角不一致（采购支付流程为全角括号，OEM/模具为半角括号），
   --       因此统一按流程名前缀匹配，不比较括号及其内容。
   G_DELIVER_BASIS_PREFIX_1 CONSTANT VARCHAR2(150) := '对公支付单-采购支付流程';
   G_DELIVER_BASIS_PREFIX_2 CONSTANT VARCHAR2(150) := '对公支付单-OEM采购流程';
   G_DELIVER_BASIS_PREFIX_3 CONSTANT VARCHAR2(150) := '对公支付单-模具采购流程';
   -- V3.2：暂收接收日期口径的显式订单类型前缀（与默认口径一致，保留以便日志追溯）。
   G_RECEIVE_BASIS_PREFIX_1 CONSTANT VARCHAR2(150) := '对公支付单-推广物料采购流程';
   -- V4.1 2026-09-16：对公收款单单据类型前缀（发票头 ATTRIBUTE1）。对公收款单强制不走 PO 匹配。
   G_DOC_TYPE_REC_PREFIX    CONSTANT VARCHAR2(30)  := '对公收款单';

   TYPE T_RECEIPT_LINE_REC IS RECORD(
      RCV_TRANSACTION_ID    NUMBER,
      PO_HEADER_ID          NUMBER,
      PO_LINE_ID            NUMBER,
      PO_LINE_LOCATION_ID   NUMBER,
      PO_DISTRIBUTION_ID    NUMBER,
      PO_RELEASE_ID         NUMBER,
      RECEIPT_REQUIRED_FLAG VARCHAR2(1),
      MATCHING_BASIS        VARCHAR2(30),
      RT_AMOUNT             NUMBER,
      RT_AMOUNT_BILLED      NUMBER,
      TRANSACTION_TYPE      VARCHAR2(30),
      PARENT_TRANSACTION_ID NUMBER,
      SOURCE_RCV_TRANSACTION_ID NUMBER,
      TRANSACTION_DATE      DATE,
      QUANTITY              NUMBER,
      RECEIPT_NUMBER        VARCHAR2(30),
      SHIP_TO_LOCATION_ID   NUMBER,
      INVENTORY_ITEM_ID     NUMBER,
      ITEM_DESCRIPTION      VARCHAR2(240),
      UNIT_PRICE            NUMBER,
      UNIT_OF_MEASURE       VARCHAR2(25),
      -- V3.2：DELIVER 口径下该 RECEIVE 事务子树在接收期间内的入库(DELIVER)数量，作为可匹配数量封顶值；
      --       RECEIVE 口径或退货候选（GET_PO_RETURN_LINES）下为 NULL。
      DELIVERED_QTY_IN_RANGE NUMBER);

   TYPE T_RECEIPT_LINE_TBL IS TABLE OF T_RECEIPT_LINE_REC INDEX BY PLS_INTEGER;

   FUNCTION GET_REIMB_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      -- 并发程序运行时统一使用包级请求 ID，避免 AP 职责初始化后全局上下文变化导致锁号漂移。
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_REIMB_LOCK_REQUEST_ID;

   /*===============================================================
     Program Name:   CLEAN_PO_SESSION_GT
     Author      :   echizen_hua
     Created     :   2026-12-29
     Purpose     :   清理当前会话级临时表 PO_SESSION_GT 残留记录
     Parameters  :
                  in     P_SCENE                -- 清理触发场景描述
                  in     P_INVOICE_INTERFACE_ID -- 接口头 ID（可选，仅用于日志定位）
                  in     P_INVOICE_NUM          -- 发票编号（可选，仅用于日志定位）
     Return      :   无
     Description :   Oracle 标准包 PO_AP_INVOICE_MATCH_GRP.GET_AMOUNT_TO_RETAIN
                     在异常退出时未清理会话级全局临时表 PO_SESSION_GT（SYS$SESSION），
                     在 ALL/多单同会话场景下会导致残留行跨单累积并引发 O(K^2) 性能雪崩。
                     本方法在调用 AP 导入前后及单票处理结束时兜底清空 PO_SESSION_GT，
                     不执行 COMMIT，避免改变外层业务事务边界。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-12-29   echizen_hua       Creation（V4.7 防跨单 PO_SESSION_GT 雪崩）
   ===============================================================*/
   PROCEDURE CLEAN_PO_SESSION_GT(P_SCENE                IN VARCHAR2,
                                 P_INVOICE_INTERFACE_ID IN NUMBER DEFAULT NULL,
                                 P_INVOICE_NUM          IN VARCHAR2 DEFAULT NULL) IS
      L_DEL_CNT NUMBER := 0;
   BEGIN
      -- 1. 清理当前会话 PO_SESSION_GT 残留记录，仅影响当前会话临时表，不提交外层事务。
      DELETE FROM PO_SESSION_GT;
      L_DEL_CNT := SQL%ROWCOUNT;

      -- 2. 仅在实际清理到残留脏行时输出诊断日志，便于生产观测泄漏触发频次且不刷普通费用单日志。
      IF L_DEL_CNT > 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => 'V4.7 清理会话级临时表 PO_SESSION_GT 完成，场景=' || NVL(P_SCENE, 'UNSPECIFIED') ||
                     '，INVOICE_INTERFACE_ID=' || NVL(TO_CHAR(P_INVOICE_INTERFACE_ID), 'NULL') ||
                     '，INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'NULL') ||
                     '，清理行数=' || TO_CHAR(L_DEL_CNT),
            P_MODULE => 'CLEAN_PO_SESSION_GT',
            P_PACKAGE_NAME => G_PKG_NAME);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         -- 3. 清理异常仅记录警告日志，不阻断主发票导入与核销流程。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => 'V4.7 清理会话级临时表 PO_SESSION_GT 异常（忽略继续），场景=' || NVL(P_SCENE, 'UNSPECIFIED') ||
                     '，INVOICE_INTERFACE_ID=' || NVL(TO_CHAR(P_INVOICE_INTERFACE_ID), 'NULL') ||
                     '，INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'NULL') ||
                     '，错误=' || SQLCODE || SQLERRM,
            P_MODULE => 'CLEAN_PO_SESSION_GT',
            P_PACKAGE_NAME => G_PKG_NAME);
   END CLEAN_PO_SESSION_GT;

   PROCEDURE UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID IN NUMBER,
                                   P_RETURN_STA           IN VARCHAR2,
                                   P_RETURN_CODE          IN VARCHAR2,
                                   P_RETURN_MES           IN VARCHAR2,
                                   P_LOCK_REQUEST_ID      IN NUMBER DEFAULT NULL,
                                   P_DO_COMMIT            IN VARCHAR2 DEFAULT 'Y') IS
      -- V1.2 2026-05-06 echizen_hua: 使用局部变量承接当前请求 ID，避免 SQL 语句直接调用本地函数。
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_REIMB_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写应付发票处理中间表状态，INVOICE_INTERFACE_ID=' ||
              P_INVOICE_INTERFACE_ID || '，状态=' || P_RETURN_STA ||
              '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'REIMB_INVOICE',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_INVOICE_STATUS');

      -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
      UPDATE CUX_REIMB_INVOICE_H
         SET INT_STATUS       = P_RETURN_STA,
             INT_MES          = SUBSTRB(P_RETURN_MES, 1, 500),
             INT_CODE         = P_RETURN_CODE,
             REQUEST_ID       = L_REQUEST_ID,
             LAST_UPDATE_DATE = SYSDATE,
             LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
             LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
       WHERE INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (OBJECT_VERSION_NUMBER = 2 AND REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID, P_MODULE => 'UPDATE_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INVOICE_INTERFACE_ID=' ||
                 P_INVOICE_INTERFACE_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => P_RETURN_MES, P_PACKAGE_NAME => G_PKG_NAME);
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_INVOICE_STATUS',
                       P_REASON => '应付发票状态回写');
      END IF;
   END UPDATE_INVOICE_STATUS;

   /*===============================================================
     Program Name:   GET_RCV_INVOICE_QTY
     Author      :   echizen_hua
     Created     :   2026-07-08
     Purpose     :   按接收事务调用标准 API，取齐接收/纠正/退货/已开票数量并输出可开票口径
     Parameters  :
                  in     P_ORG_ID                 -- EBS 业务实体 ORGANIZATION_ID，用于 MO 上下文切换
                  in     P_RCV_TRANSACTION_ID     -- RCV 接收事务 ID
                  in     P_RECEIPT_REQUIRED_FLAG  -- PO 行接收必填标志 Y/N
                  out    X_QTY_INVOICED           -- 可开票净数量 = 净接收(接收+纠正-退货) - 已开票
                  out    X_BILLED_TXN_QTY         -- 该事务已开票数量
                  out    X_GROSS_QTY_INVOICED     -- V3.5 毛接收可开票数量 = (接收+纠正) - 已开票，不扣退货
     Return      :   无
     Description :   切换 MO 上下文后调用 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES，
                     同时输出净额与毛额两种可开票口径。V3.5 起正数 QUANTITY 匹配使用
                     毛额口径，退货由后续负数/红字单据回收，不在正数匹配时净额扣减。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-08   echizen_hua       Creation
     V3.5      2026-08-14   echizen_hua       新增 X_GROSS_QTY_INVOICED 毛接收可开票数量输出
   ===============================================================*/
   PROCEDURE GET_RCV_INVOICE_QTY(P_ORG_ID                IN  NUMBER,
                                 P_RCV_TRANSACTION_ID    IN  NUMBER,
                                 P_RECEIPT_REQUIRED_FLAG IN  VARCHAR2,
                                 X_QTY_INVOICED          OUT NUMBER,
                                 X_BILLED_TXN_QTY        OUT NUMBER,
                                 X_GROSS_QTY_INVOICED    OUT NUMBER) IS
      L_ORDERED_PO    NUMBER; L_CANCEL_PO    NUMBER; L_RECEIVED_PO  NUMBER;
      L_CORRECTED_PO  NUMBER; L_DELIV_PO     NUMBER; L_RTV_PO       NUMBER;
      L_BILLED_PO     NUMBER; L_ACCEPT_PO    NUMBER; L_REJECT_PO    NUMBER;
      L_ORDERED_TXN   NUMBER; L_CANCEL_TXN   NUMBER; L_RECEIVED_TXN NUMBER;
      L_CORRECTED_TXN NUMBER; L_DELIV_TXN    NUMBER; L_RTV_TXN      NUMBER;
      L_BILLED_TXN    NUMBER; L_ACCEPT_TXN   NUMBER; L_REJECT_TXN   NUMBER;
      L_NET_RECVD     NUMBER;
      L_GROSS_RECVD   NUMBER;   -- V3.5 毛接收数量（接收+纠正，不扣退货）
      L_PREV_ORG_ID   NUMBER;
   -- GET_RCV_INVOICE_QTY 主处理开始：保存当前 OU 上下文 → 切换至目标 OU → 调标准 API → 还原上下文。
   BEGIN
      -- 1. 保存原 OU 上下文，结束时统一还原，避免对调用方后续 SQL 产生跨 OU 数据可见性副作用。
      L_PREV_ORG_ID := MO_GLOBAL.GET_CURRENT_ORG_ID;

      -- 2. 切换 MO 上下文到目标 OU，否则 RCV_INVOICE_MATCHING_SV.GET_QUANTITIES 会因 VPD 找不到行而抛 ORA-01403。
      MO_GLOBAL.SET_POLICY_CONTEXT('S', P_ORG_ID);
      MO_GLOBAL.INIT('SQLAP');

      -- 3. 调用 EBS 标准 API 一次性取齐 PO 维度与 TXN 维度的接收/纠正/退货/已开票数量。
      RCV_INVOICE_MATCHING_SV.GET_QUANTITIES(
         TOP_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
         ORDERED_PO_QTY     => L_ORDERED_PO,
         CANCELLED_PO_QTY   => L_CANCEL_PO,
         RECEIVED_PO_QTY    => L_RECEIVED_PO,
         CORRECTED_PO_QTY   => L_CORRECTED_PO,
         DELIVERED_PO_QTY   => L_DELIV_PO,
         RTV_PO_QTY         => L_RTV_PO,
         BILLED_PO_QTY      => L_BILLED_PO,
         ACCEPTED_PO_QTY    => L_ACCEPT_PO,
         REJECTED_PO_QTY    => L_REJECT_PO,
         ORDERED_TXN_QTY    => L_ORDERED_TXN,
         CANCELLED_TXN_QTY  => L_CANCEL_TXN,
         RECEIVED_TXN_QTY   => L_RECEIVED_TXN,
         CORRECTED_TXN_QTY  => L_CORRECTED_TXN,
         DELIVERED_TXN_QTY  => L_DELIV_TXN,
         RTV_TXN_QTY        => L_RTV_TXN,
         BILLED_TXN_QTY     => L_BILLED_TXN,
         ACCEPTED_TXN_QTY   => L_ACCEPT_TXN,
         REJECTED_TXN_QTY   => L_REJECT_TXN);

      -- 4. 计算净接收数量。口径与 CUX_AP_INVOICE_MATCH_PVT.POPULATE_RECT_QTY 一致：
      --    4.1 接收非必填 + 无任何接收/纠正记录 → 0（按"无可开票"处理）；
      --    4.2 其他情况 → 净接收 = 接收 + 纠正 - 退货。
      IF NVL(P_RECEIPT_REQUIRED_FLAG, 'N') = 'N'
         AND NVL(L_RECEIVED_TXN, 0) + NVL(L_CORRECTED_TXN, 0) = 0 THEN
         L_NET_RECVD := 0;
      ELSE
         L_NET_RECVD := NVL(L_RECEIVED_TXN, 0)
                        + NVL(L_CORRECTED_TXN, 0)
                        - NVL(L_RTV_TXN, 0);
      END IF;

      -- 4.5 V3.5 计算毛接收数量：接收 + 纠正，不扣退货；接收非必填且无接收/纠正记录时为 0，与净额规则一致。
      IF NVL(P_RECEIPT_REQUIRED_FLAG, 'N') = 'N'
         AND NVL(L_RECEIVED_TXN, 0) + NVL(L_CORRECTED_TXN, 0) = 0 THEN
         L_GROSS_RECVD := 0;
      ELSE
         L_GROSS_RECVD := NVL(L_RECEIVED_TXN, 0) + NVL(L_CORRECTED_TXN, 0);
      END IF;

      -- 5. 输出已开票数量、可开票净数量与毛接收可开票数量（V3.5）。
      X_BILLED_TXN_QTY     := NVL(L_BILLED_TXN, 0);
      X_QTY_INVOICED       := L_NET_RECVD - X_BILLED_TXN_QTY;
      X_GROSS_QTY_INVOICED := L_GROSS_RECVD - X_BILLED_TXN_QTY;

      -- 6. 还原原 OU 上下文。
      IF L_PREV_ORG_ID IS NOT NULL THEN
         MO_GLOBAL.SET_POLICY_CONTEXT('S', L_PREV_ORG_ID);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         -- 7. 异常分支：先尝试还原 OU 上下文，再用 RAISE_APPLICATION_ERROR 抛带 RT_ID 的可定位异常。
         IF L_PREV_ORG_ID IS NOT NULL THEN
            BEGIN
               MO_GLOBAL.SET_POLICY_CONTEXT('S', L_PREV_ORG_ID);
            EXCEPTION
               WHEN OTHERS THEN NULL;
            END;
         END IF;
         RAISE_APPLICATION_ERROR(-20001,
            'GET_RCV_INVOICE_QTY 失败，RT_ID=' || P_RCV_TRANSACTION_ID ||
            '，ORG_ID=' || P_ORG_ID || '，错误：' || SQLERRM);
   END GET_RCV_INVOICE_QTY;

   /*===============================================================
     Program Name:   DIAGNOSE_PO_MATCH_MISS
     Author      :   echizen_hua
     Created     :   2026-07-27
     Purpose     :   候选接收事务命中数为 0 时，定位是哪个匹配条件把事务过滤掉
     Parameters  :
                  in     P_PO_NUMBER          -- HEC 行传入 PO 号
                  in     P_ITEM_CODE          -- HEC 行传入物料编码
                  in     P_VENDOR_ID          -- 发票头供应商 ID
                  in     P_VENDOR_SITE_ID     -- 发票头供应商地点 ID
                  in     P_ORG_ID             -- EBS 业务实体 ORGANIZATION_ID
                  in     P_CURRENCY_CODE      -- 发票币种
                  in     P_RECEIVE_START_DATE -- 接收开始日期
                  in     P_RECEIVE_END_DATE   -- 接收结束日期
                  in     P_DATE_BASIS         -- 日期口径：RECEIVE 暂收接收日期 / DELIVER 库存接收日期
                  out    X_DIAG_MSG           -- 诊断结论，无法定位时返回 NULL

     Return      :   无
     Description :
                  只读诊断，不写任何表、不预占。以 PO 号 + 物料 + OU 为基准放宽
                  GET_PO_RECEIPT_LINES 的单个过滤条件，看放宽后是否有 RECEIVE/MATCH
                  事务出现，从而指出真实差异（供应商地点、供应商、币种、接收日期、
                  PO/发运行关闭状态）。典型场景：HEC 传的供应商地点与 PO 接收事务
                  上的地点不一致（如 BG260700915 传 3020073、PO 实际 2757015），
                  原消息只说"未匹配到可开票接收事务"，无法直接定位。
                  为控制消息长度，仅输出实际存在差异的维度。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-27   echizen_hua       Creation
     V1.1      2026-08-05   echizen_hua       新增 P_DATE_BASIS：DELIVER 口径按入库日期诊断
   ===============================================================*/
   PROCEDURE DIAGNOSE_PO_MATCH_MISS(P_PO_NUMBER          IN  VARCHAR2,
                                    P_ITEM_CODE          IN  VARCHAR2,
                                    P_VENDOR_ID          IN  NUMBER,
                                    P_VENDOR_SITE_ID     IN  NUMBER,
                                    P_ORG_ID             IN  NUMBER,
                                    P_CURRENCY_CODE      IN  VARCHAR2,
                                    P_RECEIVE_START_DATE IN  DATE,
                                    P_RECEIVE_END_DATE   IN  DATE,
                                    P_DATE_BASIS         IN  VARCHAR2 DEFAULT 'RECEIVE',
                                    X_DIAG_MSG           OUT VARCHAR2) IS
      L_BASE_COUNT   PLS_INTEGER := 0;
      L_SITE_LIST    VARCHAR2(500);
      L_VENDOR_LIST  VARCHAR2(500);
      L_CCY_LIST     VARCHAR2(200);
      L_DATE_RANGE   VARCHAR2(200);
      L_CLOSED_LIST  VARCHAR2(500);
      L_MSG          VARCHAR2(2000);
      -- V2.4 2026-07-27：PL/SQL 不支持裸 EXISTS，改用计数变量承接日期范围内接收数
      L_IN_RANGE_CNT PLS_INTEGER := 0;
      -- V3.2：DELIVER 口径诊断变量：PO 入库事务总数、入库日期范围、期内入库事务数
      L_DELIVER_TOTAL_CNT    PLS_INTEGER := 0;
      L_DELIVER_IN_RANGE_CNT PLS_INTEGER := 0;
      L_DELIVER_RANGE        VARCHAR2(200);
   BEGIN
      X_DIAG_MSG := NULL;

      -- 1. 诊断只在能定位到 PO 时有意义；PO 号为空时候选范围太大，不做诊断。
      IF P_PO_NUMBER IS NULL THEN
         RETURN;
      END IF;

      -- 2. 基准集合：只按 PO 号 + 物料 + OU + RECEIVE/MATCH 事务类型收敛，
      --    放开供应商、地点、币种、日期、关闭状态，用于判断"PO 上到底有没有接收"。
      --    物料关联口径与 GET_PO_RECEIPT_LINES 第 1.2 步保持一致（费用行支持 ATTRIBUTE7）。
      SELECT COUNT(*),
             -- 2.1 按维度聚合实际值，供后续与入参逐项对比
             SUBSTRB(LISTAGG(DISTINCT TO_CHAR(RT.VENDOR_SITE_ID), ',')
                        WITHIN GROUP(ORDER BY TO_CHAR(RT.VENDOR_SITE_ID)), 1, 200),
             SUBSTRB(LISTAGG(DISTINCT TO_CHAR(RT.VENDOR_ID), ',')
                        WITHIN GROUP(ORDER BY TO_CHAR(RT.VENDOR_ID)), 1, 200),
             SUBSTRB(LISTAGG(DISTINCT RT.CURRENCY_CODE, ',')
                        WITHIN GROUP(ORDER BY RT.CURRENCY_CODE), 1, 100),
             TO_CHAR(MIN(TRUNC(RT.TRANSACTION_DATE)), 'YYYY-MM-DD') || '~' ||
             TO_CHAR(MAX(TRUNC(RT.TRANSACTION_DATE)), 'YYYY-MM-DD'),
             SUBSTRB(LISTAGG(DISTINCT NVL(PH.CLOSED_CODE, 'OPEN') || '/' ||
                                      NVL(PS.CLOSED_CODE, 'OPEN'), ',')
                        WITHIN GROUP(ORDER BY NVL(PH.CLOSED_CODE, 'OPEN') || '/' ||
                                              NVL(PS.CLOSED_CODE, 'OPEN')), 1, 200)
        INTO L_BASE_COUNT, L_SITE_LIST, L_VENDOR_LIST, L_CCY_LIST, L_DATE_RANGE, L_CLOSED_LIST
        FROM RCV_TRANSACTIONS             RT,
             RCV_SHIPMENT_HEADERS         SH,
             PO_HEADERS_ALL               PH,
             PO.PO_LINES_ALL              PL,
             PO_LINE_LOCATIONS_ALL        PS,
             MTL_SYSTEM_ITEMS_B           MSI,
             MTL_PARAMETERS               MP
       WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
         AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
         AND RT.PO_LINE_ID            = PL.PO_LINE_ID
         AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
         AND MSI.INVENTORY_ITEM_ID    =
             CASE
                WHEN PL.LINE_TYPE_ID = G_EXPENSE_LINE_TYPE_ID THEN
                   NVL(PL.ITEM_ID,
                       CASE
                          WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                             TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                          ELSE
                             NULL
                       END)
                ELSE
                   PL.ITEM_ID
             END
         AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
         AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID
         AND RT.TRANSACTION_TYPE      IN ('RECEIVE', 'MATCH')
         AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
         AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
         AND PH.SEGMENT1              = P_PO_NUMBER
         AND (P_ITEM_CODE IS NULL OR MSI.SEGMENT1 = P_ITEM_CODE)
         AND PH.ORG_ID                = P_ORG_ID;

      -- 3. PO 上完全没有 RECEIVE/MATCH 事务：说明是未接收或 PO/物料/OU 传错，不再逐项对比。
      IF L_BASE_COUNT = 0 THEN
         X_DIAG_MSG := '诊断：该 PO+物料在本 OU 下没有任何 RECEIVE/MATCH 接收事务，' ||
                       '请确认 PO 号、物料编码是否正确以及是否已做接收';
         RETURN;
      END IF;

      -- 4. PO 上有接收事务，逐项比对被过滤的维度，只输出确实不一致的维度。
      -- 4.1 供应商地点：HEC 头传入地点与接收事务地点不一致是最常见的业务填错场景
      IF L_SITE_LIST IS NOT NULL
         AND INSTR(',' || L_SITE_LIST || ',', ',' || TO_CHAR(P_VENDOR_SITE_ID) || ',') = 0 THEN
         L_MSG := L_MSG || '；供应商地点不匹配：发票头 VENDOR_SITE_ID=' ||
                  P_VENDOR_SITE_ID || '，PO 接收事务实际 VENDOR_SITE_ID=' || L_SITE_LIST;
      END IF;

      -- 4.2 供应商：发票与 PO 不是同一供应商
      IF L_VENDOR_LIST IS NOT NULL
         AND INSTR(',' || L_VENDOR_LIST || ',', ',' || TO_CHAR(P_VENDOR_ID) || ',') = 0 THEN
         L_MSG := L_MSG || '；供应商不匹配：发票头 VENDOR_ID=' || P_VENDOR_ID ||
                  '，PO 接收事务实际 VENDOR_ID=' || L_VENDOR_LIST;
      END IF;

      -- 4.3 币种：接收事务币种与发票币种不一致
      IF L_CCY_LIST IS NOT NULL
         AND INSTR(',' || L_CCY_LIST || ',', ',' || P_CURRENCY_CODE || ',') = 0 THEN
         L_MSG := L_MSG || '；币种不匹配：发票币种=' || P_CURRENCY_CODE ||
                  '，PO 接收事务实际币种=' || L_CCY_LIST;
      END IF;

      -- 4.4 接收日期范围：按口径判断是暂收日期还是库存接收日期把候选滤掉。
      IF NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_DELIVER THEN
         -- 4.4.1 V3.2 DELIVER 口径：统计 PO 上 DELIVER 入库事务的日期分布。
         --       DELIVER 事务保留 PO_LINE_ID，直接按 PO 行关联物料过滤；
         --       该口径不区分未开票与否，只回答"入库日期是否在区间内"。
         SELECT COUNT(*),
                TO_CHAR(MIN(TRUNC(D.TRANSACTION_DATE)), 'YYYY-MM-DD') || '~' ||
                TO_CHAR(MAX(TRUNC(D.TRANSACTION_DATE)), 'YYYY-MM-DD')
           INTO L_DELIVER_TOTAL_CNT, L_DELIVER_RANGE
           FROM RCV_TRANSACTIONS             D,
                PO_HEADERS_ALL               PH,
                PO.PO_LINES_ALL              PL,
                PO_LINE_LOCATIONS_ALL        PS,
                MTL_SYSTEM_ITEMS_B           MSI,
                MTL_PARAMETERS               MP
          WHERE D.PO_HEADER_ID         = PH.PO_HEADER_ID
            AND D.PO_LINE_ID           = PL.PO_LINE_ID
            AND D.PO_LINE_LOCATION_ID  = PS.LINE_LOCATION_ID
            AND D.TRANSACTION_TYPE     = 'DELIVER'
            -- 物料关联口径与基准集合一致（费用行支持 ATTRIBUTE7）
            AND MSI.INVENTORY_ITEM_ID  =
                CASE
                   WHEN PL.LINE_TYPE_ID = G_EXPENSE_LINE_TYPE_ID THEN
                      NVL(PL.ITEM_ID,
                          CASE
                             WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                                TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                             ELSE
                                NULL
                          END)
                   ELSE
                      PL.ITEM_ID
                END
            AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
            AND MSI.ORGANIZATION_ID    = MP.MASTER_ORGANIZATION_ID
            AND PH.SEGMENT1            = P_PO_NUMBER
            AND (P_ITEM_CODE IS NULL OR MSI.SEGMENT1 = P_ITEM_CODE)
            AND PH.ORG_ID              = P_ORG_ID;

         SELECT COUNT(*)
           INTO L_DELIVER_IN_RANGE_CNT
           FROM (SELECT 1
                   FROM RCV_TRANSACTIONS D, PO_HEADERS_ALL PH
                  WHERE D.PO_HEADER_ID = PH.PO_HEADER_ID
                    AND PH.SEGMENT1    = P_PO_NUMBER
                    AND PH.ORG_ID      = P_ORG_ID
                    AND D.TRANSACTION_TYPE = 'DELIVER'
                    AND TRUNC(D.TRANSACTION_DATE)
                            BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
                    AND ROWNUM = 1);

         -- 4.4.2 未入库与入库日期越界分别给出可读结论。
         IF L_DELIVER_TOTAL_CNT = 0 THEN
            L_MSG := L_MSG || '；接收均未入库（无库存接收事务），库存接收日期口径不匹配，' ||
                     'PO 实际暂收日期范围=' || L_DATE_RANGE;
         ELSIF L_DELIVER_IN_RANGE_CNT = 0 THEN
            L_MSG := L_MSG || '；库存接收日期不在范围内：传入范围=' ||
                     TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') || '~' ||
                     TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD') ||
                     '，PO 实际库存接收日期范围=' || L_DELIVER_RANGE;
         END IF;
      ELSE
         -- 4.4.3 RECEIVE 口径：保持 V2.3 原有诊断逻辑。
         SELECT COUNT(*)
           INTO L_IN_RANGE_CNT
           FROM (SELECT 1
                   FROM RCV_TRANSACTIONS RT, PO_HEADERS_ALL PH
                  WHERE RT.PO_HEADER_ID = PH.PO_HEADER_ID
                    AND PH.SEGMENT1     = P_PO_NUMBER
                    AND PH.ORG_ID       = P_ORG_ID
                    AND RT.TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')
                    AND TRUNC(RT.TRANSACTION_DATE)
                            BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
                    AND ROWNUM = 1);

         IF L_IN_RANGE_CNT = 0 THEN
            L_MSG := L_MSG || '；接收日期不在范围内：传入范围=' ||
                     TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') || '~' ||
                     TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD') ||
                     '，PO 实际接收日期范围=' || L_DATE_RANGE;
         END IF;
      END IF;

      -- 4.5 关闭状态诊断（V3.0）：区分真正阻断正数匹配的关闭码与仅关接收。
      --     旧逻辑 INSTR(...,'CLOSED') 会把 CLOSED FOR RECEIVING 误报成“关闭阻止匹配”。
      IF L_CLOSED_LIST IS NOT NULL THEN
         IF INSTR(L_CLOSED_LIST, 'CLOSED FOR INVOICE') > 0
            OR INSTR(L_CLOSED_LIST, 'FINALLY CLOSED') > 0
            OR REGEXP_LIKE(L_CLOSED_LIST, '(^|[,/])CLOSED([,/]|$)') THEN
            L_MSG := L_MSG || '；PO 头/发运行关闭状态可能阻止匹配，实际 PO头/发运行 CLOSED_CODE=' ||
                     L_CLOSED_LIST;
         ELSIF INSTR(L_CLOSED_LIST, 'CLOSED FOR RECEIVING') > 0 THEN
            L_MSG := L_MSG || '；发运行 CLOSED FOR RECEIVING（仅关闭接收；同票退货对组正数应按源 RECEIVE 毛开，' ||
                     '不因该状态直接判定无法匹配），实际 CLOSED_CODE=' || L_CLOSED_LIST;
         END IF;
      END IF;

      -- 5. 所有维度都一致时不给结论，避免误导；此时通常是可开票数量已用尽或已被预占。
      IF L_MSG IS NULL THEN
         X_DIAG_MSG := '诊断：PO 上存在接收事务但被可开票数量或匹配基口径过滤，' ||
                       '请检查是否已全部开票或被在途单据预占';
      ELSE
         X_DIAG_MSG := SUBSTRB('诊断' || L_MSG, 1, 1000);
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => 'DIAGNOSE_PO_MATCH_MISS 结论：' || X_DIAG_MSG ||
                  '，PO_NUMBER=' || P_PO_NUMBER ||
                  '，ITEM_CODE=' || P_ITEM_CODE ||
                  '，基准候选数=' || L_BASE_COUNT,
         P_MODULE => 'DIAGNOSE_PO_MATCH_MISS',
         P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 6. 诊断失败不能影响主流程，只记录日志并返回空诊断。
         X_DIAG_MSG := NULL;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => 'DIAGNOSE_PO_MATCH_MISS 执行异常，忽略诊断，PO_NUMBER=' ||
                     P_PO_NUMBER || '，错误：' || SQLERRM,
            P_MODULE => 'DIAGNOSE_PO_MATCH_MISS',
            P_PACKAGE_NAME => G_PKG_NAME);
   END DIAGNOSE_PO_MATCH_MISS;

   /*===============================================================
     Program Name:   GET_RECEIPT_DATE_BASIS
     Author      :   echizen_hua
     Created     :   2026-08-05
     Purpose     :   按发票头 ATTRIBUTE1（订单类型/流程名）解析 PO 匹配接收日期口径
     Parameters  :
                  in     P_ATTRIBUTE1 -- 发票头 ATTRIBUTE1，HEC 传"单据类型-流程名"，可为空
     Return      :   G_DATE_BASIS_DELIVER 或 G_DATE_BASIS_RECEIVE
     Description :
                  对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）、
                  对公支付单-OEM采购流程(包括进口)、对公支付单-模具采购流程(包括进口)
                  按库存接收日期(DELIVER)匹配；对公支付单-推广物料采购流程及其余
                  订单类型（含空值）维持暂收接收日期(RECEIVE)口径，与 V3.1 及以前一致。
                  订单类型按流程名前缀匹配，不区分括号全半角及流程名后缀。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-05   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_RECEIPT_DATE_BASIS(P_ATTRIBUTE1 IN VARCHAR2) RETURN VARCHAR2 IS
      L_ORDER_TYPE VARCHAR2(1500);
   BEGIN
      -- 1. 订单类型取发票头 ATTRIBUTE1，TRIM 后按流程名前缀匹配；NULL 走默认口径。
      L_ORDER_TYPE := TRIM(P_ATTRIBUTE1);

      -- 2. 采购支付/OEM/模具采购流程命中库存接收日期口径。
      IF L_ORDER_TYPE LIKE G_DELIVER_BASIS_PREFIX_1 || '%'
         OR L_ORDER_TYPE LIKE G_DELIVER_BASIS_PREFIX_2 || '%'
         OR L_ORDER_TYPE LIKE G_DELIVER_BASIS_PREFIX_3 || '%' THEN
         RETURN G_DATE_BASIS_DELIVER;
      END IF;

      -- 3. 推广物料采购流程显式命中暂收口径；其余订单类型默认同口径（现状不变）。
      RETURN G_DATE_BASIS_RECEIVE;
   EXCEPTION
      WHEN OTHERS THEN
         -- 4. 解析异常不影响主流程，回落默认暂收口径并留痕。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => 'GET_RECEIPT_DATE_BASIS 解析订单类型异常，回落暂收口径，ATTRIBUTE1=' ||
                     NVL(SUBSTRB(P_ATTRIBUTE1, 1, 150), '<空>') || '，错误：' || SQLERRM,
            P_MODULE => 'GET_RECEIPT_DATE_BASIS',
            P_PACKAGE_NAME => G_PKG_NAME);
         RETURN G_DATE_BASIS_RECEIVE;
   END GET_RECEIPT_DATE_BASIS;

   /*===============================================================
     Program Name:   GET_AUTO_RETURN_TRANSACTION_TYPE
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   按接收日期口径确定自动退货匹配的唯一事务类型
     Parameters  :
                  in     P_DATE_BASIS -- RECEIVE 暂收口径 / DELIVER 库存入库口径
     Return      :   RETURN TO RECEIVING 或 RETURN TO VENDOR
     Description :   采购支付/OEM/模具采购三类订单已由 GET_RECEIPT_DATE_BASIS
                     解析为 DELIVER，自动退货只取 RETURN TO RECEIVING；
                     其余订单默认 RECEIVE，自动退货只取 RETURN TO VENDOR。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-21   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_AUTO_RETURN_TRANSACTION_TYPE(P_DATE_BASIS IN VARCHAR2) RETURN VARCHAR2 IS
      L_RETURN_TRANSACTION_TYPE VARCHAR2(30);
   BEGIN
      -- 1. DELIVER 口径只匹配库存退回接收的 RTR；其余口径保持暂收层 RTV。
      L_RETURN_TRANSACTION_TYPE := CASE
                                      WHEN NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_DELIVER THEN G_AUTO_RETURN_TYPE_RTR
                                      ELSE G_AUTO_RETURN_TYPE_RTV
                                   END;

      -- 2. 记录本票自动退货口径，便于从并发日志追溯订单类型分支。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => 'GET_AUTO_RETURN_TRANSACTION_TYPE DATE_BASIS=' ||
                  NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) ||
                  '，RETURN_TRANSACTION_TYPE=' || L_RETURN_TRANSACTION_TYPE,
         P_MODULE => 'GET_AUTO_RETURN_TRANSACTION_TYPE',
         P_PACKAGE_NAME => G_PKG_NAME);

      -- 3. 返回唯一允许的自动退货事务类型，禁止同一退货链 RTR/RTV 双计。
      RETURN L_RETURN_TRANSACTION_TYPE;
   END GET_AUTO_RETURN_TRANSACTION_TYPE;

   /*===============================================================
     Program Name:   GET_PO_RECEIPT_LINES
     Author      :   echizen_hua
     Created     :   2026-07-15
     Purpose     :   查询 HEC 应付发票可参与 PO 接收匹配的 RECEIVE/MATCH 候选
     Parameters  :
                  in     P_PO_NUMBER                    -- 采购单号，可为空
                  in     P_ITEM_CODE                    -- 物料编码，可为空
                  in     P_VENDOR_ID                    -- 供应商ID
                  in     P_VENDOR_SITE_ID               -- 供应商地点ID
                  in     P_ORG_ID                       -- 采购组织ID
                  in     P_CURRENCY_CODE                -- 币种
                  in     P_RECEIVE_START_DATE           -- 接收期间起
                  in     P_RECEIVE_END_DATE             -- 接收期间止
                  in     P_ALLOW_CLOSED_FOR_NEG         -- 负数路径是否放开普通关闭状态
                  in     P_AUTO_RETURN_TRANSACTION_TYPE -- 自动模式退货事务类型，传入时定向放开发运行
                  in     P_DATE_BASIS                   -- RECEIVE/DELIVER 日期口径
                  out    X_RECEIPT_LINES                -- 接收候选集合
                  out    X_RETURN_STATUS                -- 返回状态
                  out    X_RETURN_MSG                   -- 返回消息
     Return      :   无
     Description :   普通正向路径排除关闭 PO/发运行；负数路径可放开普通关闭状态；
                     自动模式仅允许同期间存在本票期望退货事务类型的同一
                     PO_LINE_LOCATION_ID 放开 CLOSED/CLOSED FOR INVOICE；
                     所有路径永久排除 FINALLY CLOSED。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   echizen_hua       Creation
     V3.7      2026-08-20   echizen_hua       自动 RTV 同发运行定向放开并硬排除 FINALLY CLOSED
     V3.8      2026-08-21   echizen_hua       关闭发运行白名单改按本票期望 RTR/RTV 事务类型判断
   ===============================================================*/
   PROCEDURE GET_PO_RECEIPT_LINES(P_PO_NUMBER          IN  VARCHAR2,
                                  P_ITEM_CODE          IN  VARCHAR2,
                                  P_VENDOR_ID          IN  NUMBER,
                                  P_VENDOR_SITE_ID     IN  NUMBER,
                                  P_ORG_ID             IN  NUMBER,
                                  P_CURRENCY_CODE      IN  VARCHAR2,
                                  P_RECEIVE_START_DATE IN  DATE,
                                  P_RECEIVE_END_DATE   IN  DATE,
                                  P_ALLOW_CLOSED_FOR_NEG IN VARCHAR2 DEFAULT 'N',
                                  -- V3.8：传入本票期望 RTR/RTV 类型时，仅定向放开同期间退货所在发运行。
                                  P_AUTO_RETURN_TRANSACTION_TYPE IN VARCHAR2 DEFAULT NULL,
                                  -- V3.2：接收日期口径：RECEIVE 暂收(默认/现状) / DELIVER 库存接收。
                                  P_DATE_BASIS         IN  VARCHAR2 DEFAULT 'RECEIVE',
                                  X_RECEIPT_LINES      OUT T_RECEIPT_LINE_TBL,
                                  X_RETURN_STATUS      OUT VARCHAR2,
                                  X_RETURN_MSG         OUT VARCHAR2) IS
      L_IDX PLS_INTEGER := 0;
   -- GET_PO_RECEIPT_LINES 主处理开始：清空 OUT 集合，按入参拼装游标并 BULK 收集候选事务。
   -- V3.2：P_DATE_BASIS=DELIVER 时，日期过滤改为 RECEIVE 子树上的 DELIVER 入库日期；
   --       已暂收未入库（无 DELIVER）的接收一律排除，不回落暂收日期；
   --       DELIVERED_QTY_IN_RANGE 输出期内入库数量，供调用方做跨期分发数量封顶。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;
      X_RECEIPT_LINES.DELETE;

      -- 1. 候选接收事务查询：与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 第 1182 行过滤口径一致，
      --    通过可选 PO 号 + 可选物料 + 供应商 + OU + 币种 + 日期范围收敛到可开票事务。
      -- 1.0 V1.2 2026-07-20：费用类 PO 行(LINE_TYPE_ID=1020) ITEM_ID 为空时，用 ATTRIBUTE7 作为 SKU 物料 ID。
      -- 1.06 V3.2 2026-08-05：日期过滤移到外层按 P_DATE_BASIS 分支；内联视图先计算
      --      DELIVERED_QTY_IN_RANGE（期内入库量），避免子树汇总子查询在谓词与 SELECT 中重复求值。
      FOR R IN (
         SELECT V.*
           FROM (SELECT RT.TRANSACTION_ID         RCV_TRANSACTION_ID,
                        RT.PO_HEADER_ID,
                        RT.PO_LINE_ID,
                        RT.PO_LINE_LOCATION_ID,
                        -- 1.05 V2.9：优先取 RT 上分配；为空时回落发运行首个分配，供 AP 接收匹配使用。
                        NVL(RT.PO_DISTRIBUTION_ID,
                            (SELECT MIN(PD.PO_DISTRIBUTION_ID)
                               FROM PO_DISTRIBUTIONS_ALL PD
                              WHERE PD.LINE_LOCATION_ID = RT.PO_LINE_LOCATION_ID)) PO_DISTRIBUTION_ID,
                        RT.PO_RELEASE_ID,
                        RT.AMOUNT                 RT_AMOUNT,
                        RT.AMOUNT_BILLED          RT_AMOUNT_BILLED,
                        PS.RECEIPT_REQUIRED_FLAG,
                        PS.MATCHING_BASIS,
                        RT.TRANSACTION_TYPE,
                        RT.PARENT_TRANSACTION_ID,
                        RT.TRANSACTION_ID         SOURCE_RCV_TRANSACTION_ID,
                        RT.TRANSACTION_DATE,
                        ABS(NVL(RT.QUANTITY, 0))  QUANTITY,
                        SH.RECEIPT_NUM            RECEIPT_NUMBER,
                        PS.SHIP_TO_LOCATION_ID,
                        -- 1.1 回写 AP 接口的物料 ID：始终取 PO 行 ITEM_ID。
                        --     费用行 ITEM_ID 通常为空，只传物料描述，避免 AP 导入 INCONSISTENT PO LINE INFO。
                        --     匹配过滤仍用下方 JOIN 的有效物料（ATTRIBUTE7）。
                        PL.ITEM_ID                INVENTORY_ITEM_ID,
                        PL.ITEM_DESCRIPTION,
                        NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                        RT.UNIT_OF_MEASURE        UNIT_OF_MEASURE,
                        RT.ROWID                  ROW_ID,
                        -- 1.07 V3.2：DELIVER 口径输出该 RECEIVE 子树在期内的 DELIVER 数量（期内入库量封顶值）；
                        --      RECEIVE 口径输出 NULL，保持原行为。子树遍历兼容 RECEIVE->DELIVER
                        --      与 RECEIVE->ACCEPT->DELIVER 两种链路（CONNECT BY 与包内 V2.6 写法一致）。
                        CASE
                           WHEN NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_DELIVER THEN
                              (SELECT SUM(ABS(NVL(D.QUANTITY, 0)))
                                 FROM RCV_TRANSACTIONS D
                                WHERE D.TRANSACTION_TYPE = 'DELIVER'
                                  AND TRUNC(D.TRANSACTION_DATE)
                                          BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
                                START WITH D.PARENT_TRANSACTION_ID = RT.TRANSACTION_ID
                              CONNECT BY NOCYCLE PRIOR D.TRANSACTION_ID = D.PARENT_TRANSACTION_ID)
                        END DELIVERED_QTY_IN_RANGE
                   FROM RCV_TRANSACTIONS             RT,
                        RCV_SHIPMENT_HEADERS         SH,
                        PO_HEADERS_ALL               PH,
                        PO.PO_LINES_ALL              PL,
                        PO_LINE_LOCATIONS_ALL        PS,
                        MTL_SYSTEM_ITEMS_B           MSI,
                        MTL_PARAMETERS               MP
                  WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
                    AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
                    AND RT.PO_LINE_ID            = PL.PO_LINE_ID
                    AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
                    -- 1.2 物料关联改为有效物料 ID，支持费用类 PO 行 ATTRIBUTE7 存 SKU
                    AND MSI.INVENTORY_ITEM_ID    =
                        CASE
                           WHEN PL.LINE_TYPE_ID = G_EXPENSE_LINE_TYPE_ID THEN
                              NVL(PL.ITEM_ID,
                                  CASE
                                     WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                                        TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                                     ELSE
                                        NULL
                                  END)
                           ELSE
                              PL.ITEM_ID
                        END
                    AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
                    -- 物料走主组织 SEGMENT1：与项目内 CUX_AP_INVOICE_MATCH_PVT 一致
                    AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID
                    -- AP MATCH_OPTION='R' 标准接口匹配的是 RECEIVE/MATCH，DELIVER 不参与
                    AND RT.TRANSACTION_TYPE      IN ('RECEIVE', 'MATCH')
                    AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
                    AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
                    AND PS.APPROVED_FLAG         = 'Y'
                    -- 排除已关闭的 PO 头与发运行
                    -- 1.3 V1.5 2026-07-21 echizen_hua: 放开发运行 CANCEL_FLAG 限制。
                    --     发运行取消剩余未交数量后，已接收未开票事务仍挂在原发运行上，需允许匹配开票
                    --     （如 BG260701521 / PO 26051800025）。仍排除 CLOSED / CLOSED FOR INVOICE / FINALLY CLOSED。
                    -- 1.4 V2.5 2026-07-29：仅负数冲减路径可显式放开普通关闭状态。
                    --     业务确认关闭状态符合预期时，负数行用于冲减历史已开票数量；
                    --     正数开票仍保持原过滤，避免已关闭 PO/发运行继续产生新的正向 AP 接口行。
                    -- 1.5 V3.7/V3.8：FINALLY CLOSED 为永久硬排除，不允许负数或自动模式绕过；
                    --     自动模式只对白名单发运行放开 CLOSED/CLOSED FOR INVOICE。白名单定义为：
                    --     同供应商、地点、币种、期间、PO_LINE_LOCATION_ID 且事务类型等于本票期望 RTR/RTV。
                    AND NVL(PH.CLOSED_CODE, 'OPEN') <> 'FINALLY CLOSED'
                    AND NVL(PS.CLOSED_CODE, 'OPEN') <> 'FINALLY CLOSED'
                    AND (NVL(P_ALLOW_CLOSED_FOR_NEG, 'N') = 'Y'
                         OR (NVL(PH.CLOSED_CODE, 'OPEN') <> 'CLOSED'
                             AND NVL(PS.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'CLOSED FOR INVOICE'))
                         OR (P_AUTO_RETURN_TRANSACTION_TYPE IN (G_AUTO_RETURN_TYPE_RTR,
                                                                G_AUTO_RETURN_TYPE_RTV)
                             AND EXISTS
                                 (SELECT 1
                                    FROM RCV_TRANSACTIONS RET
                                   WHERE RET.PO_LINE_LOCATION_ID = RT.PO_LINE_LOCATION_ID
                                     AND RET.TRANSACTION_TYPE = P_AUTO_RETURN_TRANSACTION_TYPE
                                     AND RET.VENDOR_ID = P_VENDOR_ID
                                     AND RET.VENDOR_SITE_ID = P_VENDOR_SITE_ID
                                     AND RET.CURRENCY_CODE = P_CURRENCY_CODE
                                     AND TRUNC(RET.TRANSACTION_DATE)
                                             BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE)))
                    -- 币种一致：与 CUX_AP_INVOICE_MATCH_PVT.INIT_LINE_DATA 1196 行一致
                    AND RT.CURRENCY_CODE         = P_CURRENCY_CODE
                    AND (P_PO_NUMBER IS NULL OR PH.SEGMENT1 = P_PO_NUMBER)
                    AND (P_ITEM_CODE IS NULL OR MSI.SEGMENT1 = P_ITEM_CODE)
                    -- V1.6 2026-05-20 echizen_hua: 补供应商地点过滤，避免同供应商不同地点的接收事务被误匹配。
                    AND RT.VENDOR_ID             = P_VENDOR_ID
                    AND RT.VENDOR_SITE_ID        = P_VENDOR_SITE_ID
                    AND PH.ORG_ID                = P_ORG_ID) V
          -- 1.08 V3.2：日期过滤按口径分支。RECEIVE 口径与原谓词完全一致；DELIVER 口径要求
          --      期内存在入库事务（DELIVERED_QTY_IN_RANGE > 0），已暂收未入库严格排除、不兜底。
          WHERE (NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_RECEIVE
                 AND TRUNC(V.TRANSACTION_DATE)
                         BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE)
             OR (NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_DELIVER
                 AND V.DELIVERED_QTY_IN_RANGE > 0)
          ORDER BY V.TRANSACTION_DATE, V.RCV_TRANSACTION_ID, V.ROW_ID)
      LOOP
         -- 2. 命中事务追加到候选集合，由调用方再按 MATCHING_BASIS / 可开票数量过滤。
         L_IDX := L_IDX + 1;
         X_RECEIPT_LINES(L_IDX).RCV_TRANSACTION_ID    := R.RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_HEADER_ID          := R.PO_HEADER_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_ID            := R.PO_LINE_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_LOCATION_ID   := R.PO_LINE_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).PO_DISTRIBUTION_ID    := R.PO_DISTRIBUTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_RELEASE_ID         := R.PO_RELEASE_ID;
         X_RECEIPT_LINES(L_IDX).RECEIPT_REQUIRED_FLAG := R.RECEIPT_REQUIRED_FLAG;
         X_RECEIPT_LINES(L_IDX).MATCHING_BASIS        := R.MATCHING_BASIS;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT             := R.RT_AMOUNT;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT_BILLED      := R.RT_AMOUNT_BILLED;
         X_RECEIPT_LINES(L_IDX).TRANSACTION_TYPE      := R.TRANSACTION_TYPE;
         X_RECEIPT_LINES(L_IDX).PARENT_TRANSACTION_ID := R.PARENT_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).SOURCE_RCV_TRANSACTION_ID := R.SOURCE_RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).TRANSACTION_DATE      := R.TRANSACTION_DATE;
         X_RECEIPT_LINES(L_IDX).QUANTITY              := R.QUANTITY;
         X_RECEIPT_LINES(L_IDX).RECEIPT_NUMBER        := R.RECEIPT_NUMBER;
         X_RECEIPT_LINES(L_IDX).SHIP_TO_LOCATION_ID   := R.SHIP_TO_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).INVENTORY_ITEM_ID     := R.INVENTORY_ITEM_ID;
         X_RECEIPT_LINES(L_IDX).ITEM_DESCRIPTION      := R.ITEM_DESCRIPTION;
         X_RECEIPT_LINES(L_IDX).UNIT_PRICE            := R.UNIT_PRICE;
         X_RECEIPT_LINES(L_IDX).UNIT_OF_MEASURE       := R.UNIT_OF_MEASURE;
         -- 2.1 V3.2：带出期内入库数量封顶值（RECEIVE 口径为 NULL）。
         X_RECEIPT_LINES(L_IDX).DELIVERED_QTY_IN_RANGE := R.DELIVERED_QTY_IN_RANGE;
      END LOOP;

      -- 3. 仅记录命中数量到日志，由调用方根据 COUNT=0 抛错（错误码 1042）。
      -- 3.1 记录命中数量与关键过滤条件；费用行有效物料来自 ITEM_ID/ATTRIBUTE7。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => 'GET_PO_RECEIPT_LINES 命中候选接收事务数=' || L_IDX ||
                  '，PO_NUMBER=' || P_PO_NUMBER ||
                  '，ITEM_CODE=' || P_ITEM_CODE ||
                  '，VENDOR_ID=' || P_VENDOR_ID ||
                  '，VENDOR_SITE_ID=' || P_VENDOR_SITE_ID ||
                  '，ORG_ID=' || P_ORG_ID ||
                  '，CURRENCY=' || P_CURRENCY_CODE ||
                  '，EXPENSE_LINE_TYPE_ID=' || G_EXPENSE_LINE_TYPE_ID ||
                  '，DATE=' || TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                  '~' || TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD') ||
                  '，ALLOW_CLOSED_FOR_NEG=' || NVL(P_ALLOW_CLOSED_FOR_NEG, 'N') ||
                  '，AUTO_RETURN_TRANSACTION_TYPE=' || NVL(P_AUTO_RETURN_TRANSACTION_TYPE, '<无>') ||
                  '，DATE_BASIS=' || NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE),
         P_MODULE => 'GET_PO_RECEIPT_LINES',
         P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 4. 异常分支：返回非成功状态并把 SQLERRM 回写 OUT，便于调用方装 1041 错误码。
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('查询 PO 接收事务异常：' || SQLERRM, 1, 2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => X_RETURN_MSG,
            P_MODULE => 'GET_PO_RECEIPT_LINES',
            P_PACKAGE_NAME => G_PKG_NAME);
   END GET_PO_RECEIPT_LINES;

   /*===============================================================
     Program Name:   GET_PO_RETURN_LINES
     Author      :   echizen_hua
     Created     :   2026-07-30
     Purpose     :   查询负数 PO 行绑定的 RETURN TO RECEIVING 退货候选事务
     Parameters  :
                  in     P_PO_NUMBER            -- 采购单号
                  in     P_ITEM_CODE            -- 物料编码
                  in     P_VENDOR_ID            -- 供应商ID
                  in     P_VENDOR_SITE_ID       -- 供应商地点ID
                  in     P_ORG_ID               -- 采购组织ID
                  in     P_CURRENCY_CODE        -- 币种
                  in     P_RECEIVE_START_DATE   -- 接收日期起
                  in     P_RECEIVE_END_DATE     -- 接收日期止
                  out    X_RECEIPT_LINES        -- 退货候选集合
                  out    X_RETURN_STATUS        -- 返回状态
                  out    X_RETURN_MSG           -- 返回消息
     Return      :   无
     Description :   负数 PO 行若存在 RETURN TO RECEIVING 候选，
                     必须直接绑定退货 RT 写入 AP 接口行；
                     无候选时才允许 fallback 到旧的已开票 RECEIVE 冲减逻辑。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-30   echizen_hua       Creation
     V3.7      2026-08-20   echizen_hua       永久排除 FINALLY CLOSED
   ===============================================================*/
   PROCEDURE GET_PO_RETURN_LINES(P_PO_NUMBER          IN  VARCHAR2,
                                 P_ITEM_CODE          IN  VARCHAR2,
                                 P_VENDOR_ID          IN  NUMBER,
                                 P_VENDOR_SITE_ID     IN  NUMBER,
                                 P_ORG_ID             IN  NUMBER,
                                 P_CURRENCY_CODE      IN  VARCHAR2,
                                 P_RECEIVE_START_DATE IN  DATE,
                                 P_RECEIVE_END_DATE   IN  DATE,
                                 X_RECEIPT_LINES      OUT T_RECEIPT_LINE_TBL,
                                 X_RETURN_STATUS      OUT VARCHAR2,
                                 X_RETURN_MSG         OUT VARCHAR2) IS
      L_IDX PLS_INTEGER := 0;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;
      X_RECEIPT_LINES.DELETE;

      -- 1. 退货候选查询：只取 RETURN TO RECEIVING，避免与 RETURN TO VENDOR 双计同链路退货。
      FOR R IN (
         SELECT RT.TRANSACTION_ID         RCV_TRANSACTION_ID,
                RT.PO_HEADER_ID,
                RT.PO_LINE_ID,
                RT.PO_LINE_LOCATION_ID,
                -- 1.1 V2.9：退货 RT 同样回填分配与 UOM，避免 AP 导入 INVALID/INCONSISTENT RECEIPT INFO。
                NVL(RT.PO_DISTRIBUTION_ID,
                    (SELECT MIN(PD.PO_DISTRIBUTION_ID)
                       FROM PO_DISTRIBUTIONS_ALL PD
                      WHERE PD.LINE_LOCATION_ID = RT.PO_LINE_LOCATION_ID)) PO_DISTRIBUTION_ID,
                RT.PO_RELEASE_ID,
                RT.AMOUNT                 RT_AMOUNT,
                RT.AMOUNT_BILLED          RT_AMOUNT_BILLED,
                PS.RECEIPT_REQUIRED_FLAG,
                PS.MATCHING_BASIS,
                RT.TRANSACTION_TYPE,
                RT.PARENT_TRANSACTION_ID,
                (SELECT MAX(TRANSACTION_ID)
                          KEEP (DENSE_RANK LAST ORDER BY LVL)
                   FROM (SELECT UP_RT.TRANSACTION_ID,
                                UP_RT.TRANSACTION_TYPE,
                                LEVEL LVL
                           FROM RCV_TRANSACTIONS UP_RT
                          START WITH UP_RT.TRANSACTION_ID = RT.TRANSACTION_ID
                        CONNECT BY NOCYCLE
                                PRIOR UP_RT.PARENT_TRANSACTION_ID = UP_RT.TRANSACTION_ID)
                  WHERE TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')) SOURCE_RCV_TRANSACTION_ID,
                RT.TRANSACTION_DATE,
                ABS(NVL(RT.QUANTITY, 0))  QUANTITY,
                SH.RECEIPT_NUM            RECEIPT_NUMBER,
                PS.SHIP_TO_LOCATION_ID,
                PL.ITEM_ID                INVENTORY_ITEM_ID,
                PL.ITEM_DESCRIPTION,
                NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                RT.UNIT_OF_MEASURE        UNIT_OF_MEASURE
           FROM RCV_TRANSACTIONS             RT,
                RCV_SHIPMENT_HEADERS         SH,
                PO_HEADERS_ALL               PH,
                PO.PO_LINES_ALL              PL,
                PO_LINE_LOCATIONS_ALL        PS,
                MTL_SYSTEM_ITEMS_B           MSI,
                MTL_PARAMETERS               MP
          WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
            AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
            AND RT.PO_LINE_ID            = PL.PO_LINE_ID
            AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
            AND MSI.INVENTORY_ITEM_ID    =
                CASE
                   WHEN PL.LINE_TYPE_ID = G_EXPENSE_LINE_TYPE_ID THEN
                      NVL(PL.ITEM_ID,
                          CASE
                             WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                                TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                             ELSE
                                NULL
                          END)
                   ELSE
                      PL.ITEM_ID
                END
            AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
            AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID
            AND RT.TRANSACTION_TYPE      = 'RETURN TO RECEIVING'
            AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
            AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
            AND PS.APPROVED_FLAG         = 'Y'
            -- 1.2 V3.7：FINALLY CLOSED 永久排除，负数退货匹配同样不得绕过。
            AND NVL(PH.CLOSED_CODE, 'OPEN') <> 'FINALLY CLOSED'
            AND NVL(PS.CLOSED_CODE, 'OPEN') <> 'FINALLY CLOSED'
            AND RT.CURRENCY_CODE         = P_CURRENCY_CODE
            AND (P_PO_NUMBER IS NULL OR PH.SEGMENT1 = P_PO_NUMBER)
            AND (P_ITEM_CODE IS NULL OR MSI.SEGMENT1 = P_ITEM_CODE)
            AND RT.VENDOR_ID             = P_VENDOR_ID
            AND RT.VENDOR_SITE_ID        = P_VENDOR_SITE_ID
            AND PH.ORG_ID                = P_ORG_ID
            AND TRUNC(RT.TRANSACTION_DATE)
                    BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
          ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID, RT.ROWID)
      LOOP
         -- 2. 缓存退货事务完整信息，供负数预检/实处理直接绑定退货 RT。
         L_IDX := L_IDX + 1;
         X_RECEIPT_LINES(L_IDX).RCV_TRANSACTION_ID    := R.RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_HEADER_ID          := R.PO_HEADER_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_ID            := R.PO_LINE_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_LOCATION_ID   := R.PO_LINE_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).PO_DISTRIBUTION_ID    := R.PO_DISTRIBUTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_RELEASE_ID         := R.PO_RELEASE_ID;
         X_RECEIPT_LINES(L_IDX).RECEIPT_REQUIRED_FLAG := R.RECEIPT_REQUIRED_FLAG;
         X_RECEIPT_LINES(L_IDX).MATCHING_BASIS        := R.MATCHING_BASIS;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT             := R.RT_AMOUNT;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT_BILLED      := R.RT_AMOUNT_BILLED;
         X_RECEIPT_LINES(L_IDX).TRANSACTION_TYPE      := R.TRANSACTION_TYPE;
         X_RECEIPT_LINES(L_IDX).PARENT_TRANSACTION_ID := R.PARENT_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).SOURCE_RCV_TRANSACTION_ID := R.SOURCE_RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).TRANSACTION_DATE      := R.TRANSACTION_DATE;
         X_RECEIPT_LINES(L_IDX).QUANTITY              := R.QUANTITY;
         X_RECEIPT_LINES(L_IDX).RECEIPT_NUMBER        := R.RECEIPT_NUMBER;
         X_RECEIPT_LINES(L_IDX).SHIP_TO_LOCATION_ID   := R.SHIP_TO_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).INVENTORY_ITEM_ID     := R.INVENTORY_ITEM_ID;
         X_RECEIPT_LINES(L_IDX).ITEM_DESCRIPTION      := R.ITEM_DESCRIPTION;
         X_RECEIPT_LINES(L_IDX).UNIT_PRICE            := R.UNIT_PRICE;
         X_RECEIPT_LINES(L_IDX).UNIT_OF_MEASURE       := R.UNIT_OF_MEASURE;
      END LOOP;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => 'GET_PO_RETURN_LINES 命中退货候选事务数=' || L_IDX ||
                  '，PO_NUMBER=' || P_PO_NUMBER ||
                  '，ITEM_CODE=' || P_ITEM_CODE ||
                  '，VENDOR_ID=' || P_VENDOR_ID ||
                  '，VENDOR_SITE_ID=' || P_VENDOR_SITE_ID ||
                  '，ORG_ID=' || P_ORG_ID ||
                  '，CURRENCY=' || P_CURRENCY_CODE ||
                  '，DATE=' || TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                  '~' || TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD'),
         P_MODULE => 'GET_PO_RETURN_LINES',
         P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('查询 PO 退货事务异常：' || SQLERRM, 1, 2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => X_RETURN_MSG,
            P_MODULE => 'GET_PO_RETURN_LINES',
            P_PACKAGE_NAME => G_PKG_NAME);
   END GET_PO_RETURN_LINES;

   /*===============================================================
     Program Name:   GET_AUTO_RETURN_LINES
     Author      :   echizen_hua
     Created     :   2026-08-19
     Purpose     :   查询自动展开模式的期望退货事务明细（支持MATCH_QUANTITY为空时的PO/物料过滤）
     Parameters  :
                  in     P_RETURN_TRANSACTION_TYPE -- 本票期望退货事务类型：RTR 或 RTV
                  in     P_VENDOR_ID            -- 供应商ID
                  in     P_VENDOR_SITE_ID       -- 供应商地点ID
                  in     P_ORG_ID               -- 采购组织ID
                  in     P_CURRENCY_CODE        -- 币种
                  in     P_RECEIVE_START_DATE   -- 退货事务日期起
                  in     P_RECEIVE_END_DATE     -- 退货事务日期止
                  out    X_RECEIPT_LINES        -- 期望退货明细集合
                  out    X_RETURN_STATUS        -- 返回状态
                  out    X_RETURN_MSG           -- 返回消息
     Return      :   无
     Description :   PO_NUMBER、ITEM_CODE、MATCH_QUANTITY 三项全空时，
                     DELIVER 口径只查 RETURN TO RECEIVING，RECEIVE 口径只查
                     RETURN TO VENDOR；按退货事务自身 TRANSACTION_DATE 归属期间并逐笔返回；
                     源 RECEIVE/MATCH 仅供 AP 开放接口关联，不参与日期过滤。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-19   echizen_hua       Creation
     V3.7      2026-08-20   echizen_hua       自动 RTV 候选永久排除 FINALLY CLOSED
     V3.8      2026-08-21   echizen_hua       按订单日期口径参数只查唯一 RTR/RTV 类型
     V3.9      2026-08-26   echizen_hua       新增 P_PO_NUMBER 与 P_ITEM_CODE 支持 MATCH_QUANTITY 为空时的自动退货过滤
     V4.4      2026-10-28   liguanhua         增加有效可用量过滤，跳过已被历史/并发单据完全占用的退货候选
   ===============================================================*/
   PROCEDURE GET_AUTO_RETURN_LINES(P_RETURN_TRANSACTION_TYPE IN  VARCHAR2,
                                   P_PO_NUMBER                IN  VARCHAR2 DEFAULT NULL,
                                   P_ITEM_CODE                IN  VARCHAR2 DEFAULT NULL,
                                   P_VENDOR_ID                IN  NUMBER,
                                   P_VENDOR_SITE_ID           IN  NUMBER,
                                   P_ORG_ID                   IN  NUMBER,
                                   P_CURRENCY_CODE            IN  VARCHAR2,
                                   P_RECEIVE_START_DATE       IN  DATE,
                                   P_RECEIVE_END_DATE         IN  DATE,
                                   X_RECEIPT_LINES            OUT T_RECEIPT_LINE_TBL,
                                   X_RETURN_STATUS            OUT VARCHAR2,
                                   X_RETURN_MSG               OUT VARCHAR2) IS
      L_IDX         PLS_INTEGER := 0;
      L_OCC_NEG_QTY NUMBER      := 0;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;
      X_RECEIPT_LINES.DELETE;

      -- 1. 只允许两种标准退货事务类型，参数异常时失败封闭，禁止放宽为同时查 RTR/RTV。
      IF P_RETURN_TRANSACTION_TYPE IS NULL
         OR P_RETURN_TRANSACTION_TYPE NOT IN (G_AUTO_RETURN_TYPE_RTR,
                                              G_AUTO_RETURN_TYPE_RTV) THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG := SUBSTRB('自动退货事务类型非法：' ||
                                 NVL(P_RETURN_TRANSACTION_TYPE, '<空>'),
                                 1,
                                 2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => X_RETURN_MSG,
            P_MODULE => 'GET_AUTO_RETURN_LINES',
            P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 按供应商、地点、OU、币种和退货自身事务日期逐笔查询，不按 PO、物料或源 RECEIVE 汇总。
      FOR R IN (
         SELECT RT.TRANSACTION_ID         RCV_TRANSACTION_ID,
                RT.PO_HEADER_ID,
                RT.PO_LINE_ID,
                RT.PO_LINE_LOCATION_ID,
                NVL(RT.PO_DISTRIBUTION_ID,
                    (SELECT MIN(PD.PO_DISTRIBUTION_ID)
                       FROM PO_DISTRIBUTIONS_ALL PD
                      WHERE PD.LINE_LOCATION_ID = RT.PO_LINE_LOCATION_ID)) PO_DISTRIBUTION_ID,
                RT.PO_RELEASE_ID,
                RT.AMOUNT                 RT_AMOUNT,
                RT.AMOUNT_BILLED          RT_AMOUNT_BILLED,
                PS.RECEIPT_REQUIRED_FLAG,
                PS.MATCHING_BASIS,
                RT.TRANSACTION_TYPE,
                RT.PARENT_TRANSACTION_ID,
                (SELECT MAX(TRANSACTION_ID)
                          KEEP (DENSE_RANK LAST ORDER BY LVL)
                   FROM (SELECT UP_RT.TRANSACTION_ID,
                                UP_RT.TRANSACTION_TYPE,
                                LEVEL LVL
                           FROM RCV_TRANSACTIONS UP_RT
                          START WITH UP_RT.TRANSACTION_ID = RT.TRANSACTION_ID
                        CONNECT BY NOCYCLE
                                PRIOR UP_RT.PARENT_TRANSACTION_ID = UP_RT.TRANSACTION_ID)
                  WHERE TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')) SOURCE_RCV_TRANSACTION_ID,
                RT.TRANSACTION_DATE,
                ABS(NVL(RT.QUANTITY, 0))  QUANTITY,
                SH.RECEIPT_NUM            RECEIPT_NUMBER,
                PS.SHIP_TO_LOCATION_ID,
                PL.ITEM_ID                INVENTORY_ITEM_ID,
                PL.ITEM_DESCRIPTION,
                NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                RT.UNIT_OF_MEASURE        UNIT_OF_MEASURE
           FROM RCV_TRANSACTIONS             RT,
                RCV_SHIPMENT_HEADERS         SH,
                PO_HEADERS_ALL               PH,
                PO.PO_LINES_ALL              PL,
                PO_LINE_LOCATIONS_ALL        PS,
                MTL_SYSTEM_ITEMS_B           MSI,
                MTL_PARAMETERS               MP
          WHERE RT.SHIPMENT_HEADER_ID    = SH.SHIPMENT_HEADER_ID
            AND RT.PO_HEADER_ID          = PH.PO_HEADER_ID
            AND RT.PO_LINE_ID            = PL.PO_LINE_ID
            AND RT.PO_LINE_LOCATION_ID   = PS.LINE_LOCATION_ID
            AND MSI.INVENTORY_ITEM_ID    =
                CASE
                   WHEN PL.LINE_TYPE_ID = G_EXPENSE_LINE_TYPE_ID THEN
                      NVL(PL.ITEM_ID,
                          CASE
                             WHEN REGEXP_LIKE(TRIM(PL.ATTRIBUTE7), '^[0-9]+$') THEN
                                TO_NUMBER(TRIM(PL.ATTRIBUTE7))
                             ELSE
                                NULL
                          END)
                   ELSE
                      PL.ITEM_ID
                END
            AND PS.SHIP_TO_ORGANIZATION_ID = MP.ORGANIZATION_ID
            AND MSI.ORGANIZATION_ID      = MP.MASTER_ORGANIZATION_ID
            AND RT.TRANSACTION_TYPE      = P_RETURN_TRANSACTION_TYPE
            AND SH.RECEIPT_SOURCE_CODE   = 'VENDOR'
            AND PH.TYPE_LOOKUP_CODE      = 'STANDARD'
            AND PS.APPROVED_FLAG         = 'Y'
            -- 2.1 V3.7：自动退货候选也永久排除 FINALLY CLOSED。
            AND NVL(PH.CLOSED_CODE, 'OPEN') <> 'FINALLY CLOSED'
            AND NVL(PS.CLOSED_CODE, 'OPEN') <> 'FINALLY CLOSED'
            AND RT.CURRENCY_CODE         = P_CURRENCY_CODE
            AND (P_PO_NUMBER IS NULL OR PH.SEGMENT1 = P_PO_NUMBER)
            AND (P_ITEM_CODE IS NULL OR MSI.SEGMENT1 = P_ITEM_CODE)
            AND RT.VENDOR_ID             = P_VENDOR_ID
            AND RT.VENDOR_SITE_ID        = P_VENDOR_SITE_ID
            AND PH.ORG_ID                = P_ORG_ID
            AND TRUNC(RT.TRANSACTION_DATE)
                    BETWEEN P_RECEIVE_START_DATE AND P_RECEIVE_END_DATE
          ORDER BY RT.TRANSACTION_DATE, RT.TRANSACTION_ID, RT.ROWID)
      LOOP
         -- 2.2 V4.4 2026-10-28 liguanhua: 校验退货事务有效可用量（排除已被历史/并发单据完全占用的退货记录）。
         --                                若可用量已为0，说明已在前序发票中结清，跳过本条退货候选，避免计入期望退货数引发 1047 报错。
         L_OCC_NEG_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                            P_RCV_TRANSACTION_ID => R.RCV_TRANSACTION_ID,
                            P_DIRECTION_FLAG     => 'N');
         IF NVL(R.QUANTITY, 0) - L_OCC_NEG_QTY <= 0 THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '跳过已无可用净退货量的自动退货候选，RT_ID=' || R.RCV_TRANSACTION_ID ||
                        '，TRANSACTION_TYPE=' || R.TRANSACTION_TYPE ||
                        '，QUANTITY=' || R.QUANTITY ||
                        '，OCC_NEG_QTY=' || L_OCC_NEG_QTY,
               P_MODULE => 'GET_AUTO_RETURN_LINES',
               P_PACKAGE_NAME => G_PKG_NAME);
            CONTINUE;
         END IF;

         -- 3. 每笔退货独立写入集合，保留同一源 RECEIVE 下的多笔同类型退货事务。
         L_IDX := L_IDX + 1;
         X_RECEIPT_LINES(L_IDX).RCV_TRANSACTION_ID    := R.RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_HEADER_ID          := R.PO_HEADER_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_ID            := R.PO_LINE_ID;
         X_RECEIPT_LINES(L_IDX).PO_LINE_LOCATION_ID   := R.PO_LINE_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).PO_DISTRIBUTION_ID    := R.PO_DISTRIBUTION_ID;
         X_RECEIPT_LINES(L_IDX).PO_RELEASE_ID         := R.PO_RELEASE_ID;
         X_RECEIPT_LINES(L_IDX).RECEIPT_REQUIRED_FLAG := R.RECEIPT_REQUIRED_FLAG;
         X_RECEIPT_LINES(L_IDX).MATCHING_BASIS        := R.MATCHING_BASIS;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT             := R.RT_AMOUNT;
         X_RECEIPT_LINES(L_IDX).RT_AMOUNT_BILLED      := R.RT_AMOUNT_BILLED;
         X_RECEIPT_LINES(L_IDX).TRANSACTION_TYPE      := R.TRANSACTION_TYPE;
         X_RECEIPT_LINES(L_IDX).PARENT_TRANSACTION_ID := R.PARENT_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).SOURCE_RCV_TRANSACTION_ID := R.SOURCE_RCV_TRANSACTION_ID;
         X_RECEIPT_LINES(L_IDX).TRANSACTION_DATE      := R.TRANSACTION_DATE;
         X_RECEIPT_LINES(L_IDX).QUANTITY              := R.QUANTITY;
         X_RECEIPT_LINES(L_IDX).RECEIPT_NUMBER        := R.RECEIPT_NUMBER;
         X_RECEIPT_LINES(L_IDX).SHIP_TO_LOCATION_ID   := R.SHIP_TO_LOCATION_ID;
         X_RECEIPT_LINES(L_IDX).INVENTORY_ITEM_ID     := R.INVENTORY_ITEM_ID;
         X_RECEIPT_LINES(L_IDX).ITEM_DESCRIPTION      := R.ITEM_DESCRIPTION;
         X_RECEIPT_LINES(L_IDX).UNIT_PRICE            := R.UNIT_PRICE;
         X_RECEIPT_LINES(L_IDX).UNIT_OF_MEASURE       := R.UNIT_OF_MEASURE;
         X_RECEIPT_LINES(L_IDX).DELIVERED_QTY_IN_RANGE := NULL;
      END LOOP;

      -- 4. 记录自动展开命中类型、数量和期间，便于核对正向完成后追加的负事务明细。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => 'GET_AUTO_RETURN_LINES 命中退货明细数=' || L_IDX ||
                  '，TRANSACTION_TYPE=' || P_RETURN_TRANSACTION_TYPE ||
                  '，PO_NUMBER=' || NVL(P_PO_NUMBER, '<全量>') ||
                  '，ITEM_CODE=' || NVL(P_ITEM_CODE, '<全量>') ||
                  '，VENDOR_ID=' || P_VENDOR_ID ||
                  '，VENDOR_SITE_ID=' || P_VENDOR_SITE_ID ||
                  '，ORG_ID=' || P_ORG_ID ||
                  '，CURRENCY=' || P_CURRENCY_CODE ||
                  '，RETURN_DATE=' || TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                  '~' || TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD'),
         P_MODULE => 'GET_AUTO_RETURN_LINES',
         P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 5. 查询异常返回失败，由主流程整单回滚，禁止只保留正向接口行。
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MSG    := SUBSTRB('查询自动展开退货明细异常，TRANSACTION_TYPE=' ||
                                    NVL(P_RETURN_TRANSACTION_TYPE, '<空>') || '：' || SQLERRM,
                                    1,
                                    2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => X_RETURN_MSG,
            P_MODULE => 'GET_AUTO_RETURN_LINES',
            P_PACKAGE_NAME => G_PKG_NAME);
   END GET_AUTO_RETURN_LINES;

   /*===============================================================
     Program Name:   SAVE_NEG_PRECHECK_LINE_ERROR
     Author      :   echizen_hua
     Created     :   2026-07-27
     Purpose     :   负数 PO 预检失败信息自治回写到发票行
     Parameters  :
                  in     P_INVOICE_INTERFACE_ID -- HEC 应付发票头接口 ID
                  in     P_INVOICE_LINE_ID      -- 指定行；传值时只回写该行
                  in     P_PO_NUMBER            -- 组 PO 号；LINE_ID 为空时按组回写
                  in     P_ITEM_CODE            -- 组物料编码
                  in     P_PROCESS_MSG          -- 行级错误信息
     Return      :   无
     Description :   预检失败后主事务会 ROLLBACK，本过程用自治事务保留行级错误。
                     只回写负数行（MATCH_QUANTITY<0）：正行是否可处理由实处理阶段裁决。
                     PROCESS_ONE_REIMB_INVOICE 内的 SAVE_REIMB_LINE_ERROR 是嵌套过程，
                     预检过程取不到，因此单独提供包体级版本。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-27   echizen_hua       Creation（配合预检全量收集失败）
   ===============================================================*/
   PROCEDURE SAVE_NEG_PRECHECK_LINE_ERROR(P_INVOICE_INTERFACE_ID IN NUMBER,
                                          P_INVOICE_LINE_ID      IN NUMBER DEFAULT NULL,
                                          P_PO_NUMBER            IN VARCHAR2 DEFAULT NULL,
                                          P_ITEM_CODE            IN VARCHAR2 DEFAULT NULL,
                                          P_PROCESS_MSG          IN VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      -- 1. 指定行时只更新该行；否则更新同组（PO+物料）全部负数行。
      UPDATE CUX_REIMB_INVOICE_L L
         SET L.PROCESS_STATUS    = G_STATUS_ERROR,
             L.PROCESS_MSG       = SUBSTRB(P_PROCESS_MSG, 1, 4000),
             L.LAST_UPDATE_DATE  = SYSDATE,
             L.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
             L.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
       WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
         AND NVL(L.MATCH_QUANTITY, 0) < 0
         AND (P_INVOICE_LINE_ID IS NULL OR L.INVOICE_LINE_ID = P_INVOICE_LINE_ID)
         AND (P_INVOICE_LINE_ID IS NOT NULL
              OR (L.PO_NUMBER = P_PO_NUMBER AND L.ITEM_CODE = P_ITEM_CODE));

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => '回写负数 PO 预检行错误，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID ||
                  '，INVOICE_LINE_ID=' || NVL(TO_CHAR(P_INVOICE_LINE_ID), 'ALL') ||
                  '，PO_NUMBER=' || P_PO_NUMBER ||
                  '，ITEM_CODE=' || P_ITEM_CODE ||
                  '，更新行数=' || SQL%ROWCOUNT,
         P_MODULE => 'SAVE_NEG_PRECHECK_LINE_ERROR',
         P_PACKAGE_NAME => G_PKG_NAME);
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 2. 回写失败不能影响预检结论，只记录日志。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '回写负数 PO 预检行错误失败，INVOICE_INTERFACE_ID=' ||
                     P_INVOICE_INTERFACE_ID || '，错误：' || SQLCODE || SQLERRM,
            P_MODULE => 'SAVE_NEG_PRECHECK_LINE_ERROR',
            P_PACKAGE_NAME => G_PKG_NAME);
   END SAVE_NEG_PRECHECK_LINE_ERROR;

   /*===============================================================
     Program Name:   PRECHECK_NEGATIVE_PO_MATCH
     Author      :   echizen_hua
     Created     :   2026-07-23
     Purpose     :   生成 AP 接口前预检本票负数 PO 匹配是否可完整冲减（含同票正负合并）
     Parameters  :
                  in     P_INVOICE_INTERFACE_ID  -- HEC 应付发票头接口 ID
                  in     P_ORG_ID                -- EBS 业务实体 ORGANIZATION_ID
                  in     P_VENDOR_ID             -- 供应商 ID
                  in     P_VENDOR_SITE_ID        -- 供应商地点 ID
                  in     P_CURRENCY_CODE         -- 发票币种
                  in     P_RECEIVE_START_DATE    -- 接收开始日期
                  in     P_RECEIVE_END_DATE      -- 接收结束日期
                  out    X_RETURN_STATUS         -- S 通过 / E 失败
                  out    X_RETURN_MSG            -- 失败原因（首条明细 + 失败组数汇总）
                  out    X_FAIL_LINE_ID          -- 首个失败行 ID
                  out    X_ERROR_CODE            -- 1045 预检不足 / 1046 AMOUNT 负匹配
     Return      :   无
     Description :
                  V2.1 同票闭环严格口径：按 PO_NUMBER + ITEM_CODE 分组。
                  POS_DECLARED = 组内正 MATCH 合计（MATCH>0）；
                  若组内存在 MATCH IS NULL 的非负行（全量正匹配意图），
                  则 POS_EFFECTIVE = 候选 QUANTITY 可开票合计 POS_AVAIL；
                  否则 POS_EFFECTIVE = min(POS_DECLARED, POS_AVAIL)。
                  NEG_DECLARED = 组内 |负 MATCH| 合计；
                  ERP_BILLED_SUM = 候选净可冲减已开票数量合计；
                  通过条件：NEG_DECLARED <= POS_EFFECTIVE + ERP_BILLED_SUM。
                  含：仅负行时 POS_EFF=0 只看 BILLED；NET=0 且 POS_EFF 足够可通过。
                  候选中任一 AMOUNT 匹配基 → 1046（负向不支持）。
                  V2.2：POS_AVAIL 与 ERP_BILLED_SUM 均按 RT 扣减 CUX 同向有效预占
                  （GET_PO_RCV_OCCUPIED_QTY），与 RESERVE_PO_RCV_MATCH_QTY 同口径，
                  避免 AP 导入异步期间预检看到未扣减旧数导致预检过、实处理 1047。
                  本过程只读：不预占、不写 AP 接口；最终额度仍由预占过程加锁裁决。
                  V2.4：不再首错即返回。所有含负行的 PO+物料组全部检完，
                  每个失败组的原因通过自治事务写到该组全部负行 PROCESS_MSG，
                  业务一次就能看清整单所有问题行；X_RETURN_MSG 返回首条明细
                  加失败组数汇总，X_FAIL_LINE_ID / X_ERROR_CODE 沿用首个失败组
                  （1046 优先于 1045，便于调用方按最严重原因归类）。
                  候选为空时调 DIAGNOSE_PO_MATCH_MISS 给出具体不匹配维度。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-23   echizen_hua       Creation（V1.9 包版本，仅看 ERP BILLED）
     V2.0      2026-07-24   echizen_hua       同票合并预检 + POS_EFFECTIVE + AMOUNT 负匹配拦截
     V2.1      2026-07-24   echizen_hua       null正MATCH计入POS_EFF；任一AMOUNT→1046；失败行绑定
     V2.2      2026-07-25   echizen_hua       POS_AVAIL/ERP_BILLED_SUM 扣减 CUX 同向预占，修复预检口径漏扣
     V2.4      2026-07-27   echizen_hua       全量收集所有失败组并逐行回写；候选为空接入只读诊断
     V2.5      2026-07-29   echizen_hua       负数冲减候选放开关闭状态；正向 POS_EFFECTIVE 仍用原关闭过滤
     V2.6      2026-07-30   echizen_hua       RETURN TO RECEIVING 存在时只按退货事务数量预检，不 fallback 旧冲减逻辑
     V3.2      2026-08-05   echizen_hua       新增 P_DATE_BASIS；DELIVER 口径负向可冲减与正向可用量按期内入库量封顶
     V3.5      2026-08-14   echizen_hua       正向 POS_EFFECTIVE 可用量改按毛接收可开票（不扣退货），与实处理同口径
   ===============================================================*/
   PROCEDURE PRECHECK_NEGATIVE_PO_MATCH(P_INVOICE_INTERFACE_ID IN  NUMBER,
                                        P_ORG_ID               IN  NUMBER,
                                        P_VENDOR_ID            IN  NUMBER,
                                        P_VENDOR_SITE_ID       IN  NUMBER,
                                        P_CURRENCY_CODE        IN  VARCHAR2,
                                        P_RECEIVE_START_DATE   IN  DATE,
                                        P_RECEIVE_END_DATE     IN  DATE,
                                        P_DATE_BASIS           IN  VARCHAR2 DEFAULT 'RECEIVE',
                                        X_RETURN_STATUS        OUT VARCHAR2,
                                        X_RETURN_MSG           OUT VARCHAR2,
                                        X_FAIL_LINE_ID         OUT NUMBER,
                                        X_ERROR_CODE           OUT VARCHAR2) IS
      L_RECEIPT_LINES   T_RECEIPT_LINE_TBL;
      L_POS_RECEIPT_LINES T_RECEIPT_LINE_TBL;
      L_RETURN_LINES    T_RECEIPT_LINE_TBL;
      L_GET_STATUS      VARCHAR2(1);
      L_GET_MSG         VARCHAR2(2000);
      L_POS_GET_STATUS  VARCHAR2(1);
      L_POS_GET_MSG     VARCHAR2(2000);
      L_RETURN_GET_STATUS VARCHAR2(1);
      L_RETURN_GET_MSG    VARCHAR2(2000);
      L_QTY_INVOICED    NUMBER;
      L_GROSS_QTY_INVOICED NUMBER; -- V3.5 毛接收可开票数量（接收+纠正-已开票，不扣退货）
      L_BILLED_QTY      NUMBER;
      L_BILLED_SUM      NUMBER;
      L_POS_AVAIL_SUM   NUMBER;
      L_POS_DECLARED    NUMBER;
      L_NEG_DECLARED    NUMBER;
      L_POS_EFFECTIVE   NUMBER;
      L_RETURN_AVAIL_SUM NUMBER;
      L_HAS_QTY_BASIS   BOOLEAN;
      L_HAS_AMT_BASIS   BOOLEAN;
      L_HAS_UNLIMITED_POS BOOLEAN;
      L_HAS_RETURN_TXN  BOOLEAN;
      L_GROUP_COUNT     NUMBER := 0;
      L_NEG_LINE_COUNT  NUMBER := 0;
      -- V2.2 2026-07-25：预检扣减 CUX 同向预占用局部变量
      L_OCC_POS_QTY     NUMBER;   -- 本 RT 上 CUX 正向已占用数量（占可开票）
      L_OCC_NEG_QTY     NUMBER;   -- 本 RT 上 CUX 负向已占用数量（占可冲减）
      L_POS_AVAIL_NET   NUMBER;   -- 扣预占后的净可开票数量
      L_BILLED_NET      NUMBER;   -- 扣预占后的净可冲减已开票数量
      L_RETURN_QTY_NET  NUMBER;   -- 扣负预占后的净退货数量
      -- V2.4 2026-07-27：全量收集失败组，不再首错即返回
      L_FAIL_GROUP_CNT  NUMBER := 0;         -- 累计失败组数
      L_FAIL_LINE_CNT   NUMBER := 0;         -- 累计失败负行数
      L_GRP_MSG         VARCHAR2(4000);      -- 当前组失败原因
      L_FIRST_FAIL_MSG  VARCHAR2(4000);      -- 首个失败组原因，回写头表
      L_DIAG_MSG        VARCHAR2(1000);      -- 候选为空时的只读诊断结论

      /*-------------------------------------------------------------
        RECORD_GROUP_FAIL：登记一个失败组
        P_MSG          -- 本组失败原因
        P_ERROR_CODE   -- 1045 预检不足 / 1046 AMOUNT 负匹配
        P_FAIL_LINE_ID -- 本组首个负行 ID
        P_PO_NUMBER    -- 本组 PO 号
        P_ITEM_CODE    -- 本组物料编码
        P_NEG_LINE_CNT -- 本组负行数
        错误信息回写本组全部负行；头表主原因取首个失败组，
        但出现 1046 时升级为 1046（AMOUNT 负匹配需业务优先处理）。
      -------------------------------------------------------------*/
      PROCEDURE RECORD_GROUP_FAIL(P_MSG          IN VARCHAR2,
                                  P_ERROR_CODE   IN VARCHAR2,
                                  P_FAIL_LINE_ID IN NUMBER,
                                  P_PO_NUMBER    IN VARCHAR2,
                                  P_ITEM_CODE    IN VARCHAR2,
                                  P_NEG_LINE_CNT IN NUMBER) IS
      BEGIN
         X_RETURN_STATUS  := FND_API.G_RET_STS_ERROR;
         L_FAIL_GROUP_CNT := L_FAIL_GROUP_CNT + 1;
         L_FAIL_LINE_CNT  := L_FAIL_LINE_CNT + NVL(P_NEG_LINE_CNT, 0);

         IF L_FIRST_FAIL_MSG IS NULL
            OR (P_ERROR_CODE = '1046' AND NVL(X_ERROR_CODE, '1045') <> '1046') THEN
            L_FIRST_FAIL_MSG := P_MSG;
            X_ERROR_CODE     := P_ERROR_CODE;
            X_FAIL_LINE_ID   := P_FAIL_LINE_ID;
         END IF;

         SAVE_NEG_PRECHECK_LINE_ERROR(
            P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
            P_PO_NUMBER            => P_PO_NUMBER,
            P_ITEM_CODE            => P_ITEM_CODE,
            P_PROCESS_MSG          => P_MSG);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => P_MSG,
            P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
            P_PACKAGE_NAME => G_PKG_NAME);
      END RECORD_GROUP_FAIL;
   BEGIN
      -- 1. 默认通过；无负数 PO 行时直接返回成功
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MSG    := NULL;
      X_FAIL_LINE_ID  := NULL;
      X_ERROR_CODE    := NULL;

      -- 1.1 先扫信息不完整的负数行（缺 PO/ITEM/接收日期），直接 1045
      --     V2.4：逐行回写后继续扫，不再首错即返回；这类行不参与下方分组（分组要求 PO/ITEM 非空）。
      FOR R_BAD IN (
         SELECT L.INVOICE_LINE_ID,
                L.LINE_NUMBER,
                L.PO_NUMBER,
                L.ITEM_CODE,
                L.MATCH_QUANTITY
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
            AND NVL(L.MATCH_QUANTITY, 0) < 0
            AND (L.PO_NUMBER IS NULL
                 OR L.ITEM_CODE IS NULL
                 OR P_RECEIVE_START_DATE IS NULL
                 OR P_RECEIVE_END_DATE IS NULL)
          ORDER BY L.LINE_NUMBER, L.INVOICE_LINE_ID)
      LOOP
         L_GRP_MSG := SUBSTRB(
                         '负数 PO 匹配预检失败：匹配信息不完整，行号=' ||
                         R_BAD.LINE_NUMBER ||
                         '，PO_NUMBER=' || R_BAD.PO_NUMBER ||
                         '，ITEM_CODE=' || R_BAD.ITEM_CODE ||
                         '，MATCH_QUANTITY=' || R_BAD.MATCH_QUANTITY ||
                         '，接收日期范围=' ||
                         TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                         '~' ||
                         TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD') ||
                         '。负数冲减必须同时提供 PO、物料与接收日期范围。',
                         1,
                         1000);

         X_RETURN_STATUS  := FND_API.G_RET_STS_ERROR;
         L_FAIL_GROUP_CNT := L_FAIL_GROUP_CNT + 1;
         L_FAIL_LINE_CNT  := L_FAIL_LINE_CNT + 1;
         -- 首个失败保留为头表主原因与失败行定位；后续失败只写行
         IF L_FIRST_FAIL_MSG IS NULL THEN
            L_FIRST_FAIL_MSG := L_GRP_MSG;
            X_ERROR_CODE     := '1045';
            X_FAIL_LINE_ID   := R_BAD.INVOICE_LINE_ID;
         END IF;

         SAVE_NEG_PRECHECK_LINE_ERROR(
            P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
            P_INVOICE_LINE_ID      => R_BAD.INVOICE_LINE_ID,
            P_PROCESS_MSG          => L_GRP_MSG);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => L_GRP_MSG,
            P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
            P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 2. 按 PO_NUMBER + ITEM_CODE 分组合并预检（仅含负向的组）
      --    FAIL_LINE_* 按 LINE_NUMBER, INVOICE_LINE_ID 绑定同一首个负行，避免 MIN 分列指向不同行。
      --    UNLIMITED_POS_CNT：MATCH IS NULL 的同组行表示全量正匹配意图，POS_EFF 取 POS_AVAIL。
      FOR R_GRP IN (
         SELECT L.PO_NUMBER,
                L.ITEM_CODE,
                SUM(CASE
                       WHEN NVL(L.MATCH_QUANTITY, 0) > 0 THEN L.MATCH_QUANTITY
                       ELSE 0
                    END) AS POS_DECLARED,
                SUM(CASE
                       WHEN NVL(L.MATCH_QUANTITY, 0) < 0 THEN ABS(L.MATCH_QUANTITY)
                       ELSE 0
                    END) AS NEG_DECLARED,
                -- 同 ORDER BY 绑定首个负行：先负行(0)后非负(1)，再 LINE_NUMBER/ID
                MIN(L.INVOICE_LINE_ID) KEEP (DENSE_RANK FIRST ORDER BY
                      CASE WHEN NVL(L.MATCH_QUANTITY, 0) < 0 THEN 0 ELSE 1 END,
                      L.LINE_NUMBER,
                      L.INVOICE_LINE_ID) AS FAIL_LINE_ID,
                MIN(L.LINE_NUMBER) KEEP (DENSE_RANK FIRST ORDER BY
                      CASE WHEN NVL(L.MATCH_QUANTITY, 0) < 0 THEN 0 ELSE 1 END,
                      L.LINE_NUMBER,
                      L.INVOICE_LINE_ID) AS FAIL_LINE_NUMBER,
                SUM(CASE
                       WHEN NVL(L.MATCH_QUANTITY, 0) < 0 THEN 1
                       ELSE 0
                    END) AS NEG_LINE_CNT,
                SUM(CASE
                       WHEN L.MATCH_QUANTITY IS NULL THEN 1
                       ELSE 0
                    END) AS UNLIMITED_POS_CNT
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
            AND L.PO_NUMBER IS NOT NULL
            AND L.ITEM_CODE IS NOT NULL
          GROUP BY L.PO_NUMBER, L.ITEM_CODE
         HAVING SUM(CASE
                       WHEN NVL(L.MATCH_QUANTITY, 0) < 0 THEN 1
                       ELSE 0
                    END) > 0
          ORDER BY L.PO_NUMBER, L.ITEM_CODE)
      LOOP
         L_GROUP_COUNT    := L_GROUP_COUNT + 1;
         L_NEG_LINE_COUNT := L_NEG_LINE_COUNT + R_GRP.NEG_LINE_CNT;
         L_POS_DECLARED   := NVL(R_GRP.POS_DECLARED, 0);
         L_NEG_DECLARED   := NVL(R_GRP.NEG_DECLARED, 0);
         L_BILLED_SUM     := 0;
         L_POS_AVAIL_SUM  := 0;
         L_RETURN_AVAIL_SUM := 0;
         L_HAS_QTY_BASIS  := FALSE;
         L_HAS_AMT_BASIS  := FALSE;
         L_HAS_UNLIMITED_POS := NVL(R_GRP.UNLIMITED_POS_CNT, 0) > 0;
         L_HAS_RETURN_TXN := FALSE;
         -- V2.4：每组独立判定，本组结论存 L_GRP_MSG，非空即为本组失败
         L_GRP_MSG        := NULL;
         L_DIAG_MSG       := NULL;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '负数 PO 合并预检开始，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                     '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                     '，POS_DECLARED=' || L_POS_DECLARED ||
                     '，NEG_DECLARED=' || L_NEG_DECLARED ||
                     '，UNLIMITED_POS=' || CASE WHEN L_HAS_UNLIMITED_POS THEN 'Y' ELSE 'N' END ||
                     '，负行数=' || R_GRP.NEG_LINE_CNT,
            P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
            P_PACKAGE_NAME => G_PKG_NAME);

         -- 2.1 先查 RETURN TO RECEIVING 退货候选。
         --     若存在候选，负数预检必须只按退货事务数量判定，禁止 fallback 到旧冲减逻辑。
         GET_PO_RETURN_LINES(P_PO_NUMBER          => R_GRP.PO_NUMBER,
                             P_ITEM_CODE          => R_GRP.ITEM_CODE,
                             P_VENDOR_ID          => P_VENDOR_ID,
                             P_VENDOR_SITE_ID     => P_VENDOR_SITE_ID,
                             P_ORG_ID             => P_ORG_ID,
                             P_CURRENCY_CODE      => P_CURRENCY_CODE,
                             P_RECEIVE_START_DATE => P_RECEIVE_START_DATE,
                             P_RECEIVE_END_DATE   => P_RECEIVE_END_DATE,
                             X_RECEIPT_LINES      => L_RETURN_LINES,
                             X_RETURN_STATUS      => L_RETURN_GET_STATUS,
                             X_RETURN_MSG         => L_RETURN_GET_MSG);

         IF L_RETURN_GET_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            RECORD_GROUP_FAIL(
               P_MSG          => SUBSTRB('负数 PO 匹配预检失败：查询退货事务异常，行号=' ||
                                         R_GRP.FAIL_LINE_NUMBER || '，' || L_RETURN_GET_MSG, 1, 1000),
               P_ERROR_CODE   => '1045',
               P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
               P_PO_NUMBER    => R_GRP.PO_NUMBER,
               P_ITEM_CODE    => R_GRP.ITEM_CODE,
               P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
            CONTINUE;
         END IF;

         L_HAS_RETURN_TXN := L_RETURN_LINES.COUNT > 0;

         IF L_HAS_RETURN_TXN THEN
            L_RECEIPT_LINES := L_RETURN_LINES;
         ELSE
            -- 2.1.1 无退货候选时，保留旧的已开票 RECEIVE 冲减预检逻辑。
            --       V2.5：业务确认 PO/发运行关闭是正常状态时，负数行可冲减历史已开票数量；
            --       因此本查询放开关闭状态，只用于 ERP_BILLED_SUM 与负向 fallback 候选。
            GET_PO_RECEIPT_LINES(P_PO_NUMBER          => R_GRP.PO_NUMBER,
                                 P_ITEM_CODE          => R_GRP.ITEM_CODE,
                                 P_VENDOR_ID          => P_VENDOR_ID,
                                 P_VENDOR_SITE_ID     => P_VENDOR_SITE_ID,
                                 P_ORG_ID             => P_ORG_ID,
                                 P_CURRENCY_CODE      => P_CURRENCY_CODE,
                                 P_RECEIVE_START_DATE => P_RECEIVE_START_DATE,
                                 P_RECEIVE_END_DATE   => P_RECEIVE_END_DATE,
                                 P_ALLOW_CLOSED_FOR_NEG => 'Y',
                                 P_DATE_BASIS           => P_DATE_BASIS,
                                 X_RECEIPT_LINES      => L_RECEIPT_LINES,
                                 X_RETURN_STATUS      => L_GET_STATUS,
                                 X_RETURN_MSG         => L_GET_MSG);

            IF L_GET_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               RECORD_GROUP_FAIL(
                  P_MSG          => SUBSTRB('负数 PO 匹配预检失败：查询接收事务异常，行号=' ||
                                            R_GRP.FAIL_LINE_NUMBER || '，' || L_GET_MSG, 1, 1000),
                  P_ERROR_CODE   => '1045',
                  P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
                  P_PO_NUMBER    => R_GRP.PO_NUMBER,
                  P_ITEM_CODE    => R_GRP.ITEM_CODE,
                  P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
               CONTINUE;
            END IF;
         END IF;

         -- 2.1.1 正向可开票候选仍使用原关闭状态过滤。
         --       同组正行只在实际正向路径可匹配时才计入 POS_EFFECTIVE，防止关闭 PO 被新开正向发票。
         IF L_POS_DECLARED > 0 OR L_HAS_UNLIMITED_POS THEN
            GET_PO_RECEIPT_LINES(P_PO_NUMBER          => R_GRP.PO_NUMBER,
                                 P_ITEM_CODE          => R_GRP.ITEM_CODE,
                                 P_VENDOR_ID          => P_VENDOR_ID,
                                 P_VENDOR_SITE_ID     => P_VENDOR_SITE_ID,
                                 P_ORG_ID             => P_ORG_ID,
                                 P_CURRENCY_CODE      => P_CURRENCY_CODE,
                                 P_RECEIVE_START_DATE => P_RECEIVE_START_DATE,
                                 P_RECEIVE_END_DATE   => P_RECEIVE_END_DATE,
                                 P_ALLOW_CLOSED_FOR_NEG => 'N',
                                 P_DATE_BASIS           => P_DATE_BASIS,
                                 X_RECEIPT_LINES      => L_POS_RECEIPT_LINES,
                                 X_RETURN_STATUS      => L_POS_GET_STATUS,
                                 X_RETURN_MSG         => L_POS_GET_MSG);

            IF L_POS_GET_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               RECORD_GROUP_FAIL(
                  P_MSG          => SUBSTRB('负数 PO 匹配预检失败：查询正向可开票接收事务异常，行号=' ||
                                            R_GRP.FAIL_LINE_NUMBER || '，' || L_POS_GET_MSG, 1, 1000),
                  P_ERROR_CODE   => '1045',
                  P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
                  P_PO_NUMBER    => R_GRP.PO_NUMBER,
                  P_ITEM_CODE    => R_GRP.ITEM_CODE,
                  P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
               CONTINUE;
            END IF;
         ELSE
            L_POS_RECEIPT_LINES.DELETE;
         END IF;

         IF L_RECEIPT_LINES.COUNT = 0 THEN
            -- V2.4 2026-07-27 echizen_hua: 候选为空的五个 AND 条件（供应商/地点/币种/
            -- 接收日期/关闭状态）共用一条文案会误导业务，接入只读诊断给出具体维度。
            DIAGNOSE_PO_MATCH_MISS(
               P_PO_NUMBER          => R_GRP.PO_NUMBER,
               P_ITEM_CODE          => R_GRP.ITEM_CODE,
               P_VENDOR_ID          => P_VENDOR_ID,
               P_VENDOR_SITE_ID     => P_VENDOR_SITE_ID,
               P_ORG_ID             => P_ORG_ID,
               P_CURRENCY_CODE      => P_CURRENCY_CODE,
               P_RECEIVE_START_DATE => P_RECEIVE_START_DATE,
               P_RECEIVE_END_DATE   => P_RECEIVE_END_DATE,
               P_DATE_BASIS         => P_DATE_BASIS,
               X_DIAG_MSG           => L_DIAG_MSG);

            RECORD_GROUP_FAIL(
               P_MSG          => SUBSTRB('负数 PO 匹配预检失败：未匹配到接收事务，行号=' ||
                                         R_GRP.FAIL_LINE_NUMBER ||
                                         '，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                                         '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                                         '，NEG_DECLARED=' || L_NEG_DECLARED ||
                                         '，接收日期范围=' ||
                                         TO_CHAR(P_RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                                         '~' ||
                                         TO_CHAR(P_RECEIVE_END_DATE, 'YYYY-MM-DD') ||
                                         CASE
                                            WHEN L_HAS_RETURN_TXN THEN
                                             '。检测到 RETURN TO RECEIVING 候选但集合为空，请检查退货事务链路。'
                                            ELSE
                                             NULL
                                         END ||
                                         CASE
                                            WHEN L_DIAG_MSG IS NOT NULL THEN '。' || L_DIAG_MSG
                                            ELSE NULL
                                         END, 1, 1000),
               P_ERROR_CODE   => '1045',
               P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
               P_PO_NUMBER    => R_GRP.PO_NUMBER,
               P_ITEM_CODE    => R_GRP.ITEM_CODE,
               P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
            CONTINUE;
         END IF;

         -- 2.2 负数预检分两条路径：
         --     2.2.1 有 RETURN TO RECEIVING 候选：只按退货事务数量预检，禁止 fallback。
         --     2.2.2 无退货候选：保留原已开票 RECEIVE 冲减口径。
         IF L_HAS_RETURN_TXN THEN
            FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
               IF L_RECEIPT_LINES(I).MATCHING_BASIS = 'AMOUNT' THEN
                  L_HAS_AMT_BASIS := TRUE;
               ELSE
                  L_HAS_QTY_BASIS := TRUE;
                  L_OCC_NEG_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                                      P_RCV_TRANSACTION_ID => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                      P_DIRECTION_FLAG     => 'N');
                  L_RETURN_QTY_NET := GREATEST(NVL(L_RECEIPT_LINES(I).QUANTITY, 0) - L_OCC_NEG_QTY, 0);
                  L_RETURN_AVAIL_SUM := L_RETURN_AVAIL_SUM + L_RETURN_QTY_NET;

                  IF L_OCC_NEG_QTY > 0 THEN
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '负数 PO 预检扣减退货 CUX 预占，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，TRANSACTION_TYPE=' || L_RECEIPT_LINES(I).TRANSACTION_TYPE ||
                                 '，退货数量=' || NVL(L_RECEIPT_LINES(I).QUANTITY, 0) ||
                                 '，负预占=' || L_OCC_NEG_QTY ||
                                 '，净退货可用量=' || L_RETURN_QTY_NET,
                        P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  END IF;
               END IF;
            END LOOP;
         ELSE
            FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
               IF L_RECEIPT_LINES(I).MATCHING_BASIS = 'AMOUNT' THEN
                  L_HAS_AMT_BASIS := TRUE;
               ELSE
                  L_HAS_QTY_BASIS := TRUE;
                  -- V3.5：负数旧冲减路径只使用已开票量；新增毛额出参仅占位，不参与本路径计算。
                  GET_RCV_INVOICE_QTY(P_ORG_ID                => P_ORG_ID,
                                      P_RCV_TRANSACTION_ID    => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                      P_RECEIPT_REQUIRED_FLAG => L_RECEIPT_LINES(I).RECEIPT_REQUIRED_FLAG,
                                      X_QTY_INVOICED          => L_QTY_INVOICED,
                                      X_BILLED_TXN_QTY        => L_BILLED_QTY,
                                      X_GROSS_QTY_INVOICED    => L_GROSS_QTY_INVOICED);

                  L_OCC_POS_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                                      P_RCV_TRANSACTION_ID => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                      P_DIRECTION_FLAG     => 'P');
                  L_OCC_NEG_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                                      P_RCV_TRANSACTION_ID => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                      P_DIRECTION_FLAG     => 'N');
                  L_BILLED_NET  := GREATEST(NVL(L_BILLED_QTY, 0) - L_OCC_NEG_QTY, 0);
                  -- V3.2：DELIVER 口径下负向可冲减量严格受期内入库量封顶（退货路径候选该字段为 NULL，不受影响）。
                  IF NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_DELIVER
                     AND L_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE IS NOT NULL THEN
                     L_BILLED_NET := LEAST(L_BILLED_NET, L_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE);
                  END IF;
                  L_BILLED_SUM  := L_BILLED_SUM + L_BILLED_NET;

                  IF L_OCC_POS_QTY > 0 OR L_OCC_NEG_QTY > 0 THEN
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '负数 PO 预检扣减 CUX 预占，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，正预占=' || L_OCC_POS_QTY ||
                                 '，标准已开票=' || NVL(L_BILLED_QTY, 0) ||
                                 '，负预占=' || L_OCC_NEG_QTY ||
                                 '，净可冲减=' || L_BILLED_NET,
                        P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  END IF;
               END IF;
            END LOOP;
         END IF;

         -- 2.2.4 正向可开票数量仅从严格候选中取，保持正向路径不匹配已关闭 PO/发运行。
            IF L_POS_RECEIPT_LINES.COUNT > 0 THEN
               FOR I IN 1 .. L_POS_RECEIPT_LINES.COUNT LOOP
                  IF L_POS_RECEIPT_LINES(I).MATCHING_BASIS <> 'AMOUNT' THEN
                     GET_RCV_INVOICE_QTY(P_ORG_ID                => P_ORG_ID,
                                         P_RCV_TRANSACTION_ID    => L_POS_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                         P_RECEIPT_REQUIRED_FLAG => L_POS_RECEIPT_LINES(I).RECEIPT_REQUIRED_FLAG,
                                         X_QTY_INVOICED          => L_QTY_INVOICED,
                                         X_BILLED_TXN_QTY        => L_BILLED_QTY,
                                         X_GROSS_QTY_INVOICED    => L_GROSS_QTY_INVOICED);

                     L_OCC_POS_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                                         P_RCV_TRANSACTION_ID => L_POS_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                         P_DIRECTION_FLAG     => 'P');

                     -- 2.2.4.1 V3.5：正向可用量改按毛接收可开票（接收+纠正-已开票，不扣退货），与实处理同口径。
                     L_POS_AVAIL_NET := GREATEST(NVL(L_GROSS_QTY_INVOICED, 0) - L_OCC_POS_QTY, 0);
                     -- V3.2：DELIVER 口径下正向可开票量严格受期内入库量封顶，保证预检与实处理同口径。
                     IF NVL(P_DATE_BASIS, G_DATE_BASIS_RECEIVE) = G_DATE_BASIS_DELIVER
                        AND L_POS_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE IS NOT NULL THEN
                        L_POS_AVAIL_NET := LEAST(L_POS_AVAIL_NET, L_POS_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE);
                     END IF;
                     L_POS_AVAIL_SUM := L_POS_AVAIL_SUM + L_POS_AVAIL_NET;

                     IF L_OCC_POS_QTY > 0 THEN
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '负数 PO 预检扣减正向 CUX 预占，RT_ID=' ||
                                    L_POS_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，标准可开票=' || NVL(L_QTY_INVOICED, 0) ||
                                    '，毛接收可开票=' || NVL(L_GROSS_QTY_INVOICED, 0) ||
                                    '，正预占=' || L_OCC_POS_QTY ||
                                    '，净可开票=' || L_POS_AVAIL_NET,
                           P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
                           P_PACKAGE_NAME => G_PKG_NAME);
                     END IF;
                  END IF;
               END LOOP;
            END IF;

         -- 2.3 V2.1：负向组候选中任一 AMOUNT 匹配基即 1046（与实处理一致，禁止混合基线假通过）
         IF L_HAS_AMT_BASIS THEN
            RECORD_GROUP_FAIL(
               P_MSG          => SUBSTRB('负数 PO 匹配预检失败：AMOUNT 匹配基暂不支持负匹配，行号=' ||
                                         R_GRP.FAIL_LINE_NUMBER ||
                                         '，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                                         '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                                         '，NEG_DECLARED=' || L_NEG_DECLARED ||
                                         CASE
                                            WHEN L_HAS_QTY_BASIS THEN
                                             '（候选同时含 QUANTITY/AMOUNT）'
                                            ELSE
                                             NULL
                                         END, 1, 1000),
               P_ERROR_CODE   => '1046',
               P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
               P_PO_NUMBER    => R_GRP.PO_NUMBER,
               P_ITEM_CODE    => R_GRP.ITEM_CODE,
               P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
            CONTINUE;
         END IF;

         IF NOT L_HAS_QTY_BASIS THEN
            RECORD_GROUP_FAIL(
               P_MSG          => SUBSTRB('负数 PO 匹配预检失败：无 QUANTITY 匹配基候选事务，行号=' ||
                                         R_GRP.FAIL_LINE_NUMBER ||
                                         '，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                                         '，ITEM_CODE=' || R_GRP.ITEM_CODE, 1, 1000),
               P_ERROR_CODE   => '1045',
               P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
               P_PO_NUMBER    => R_GRP.PO_NUMBER,
               P_ITEM_CODE    => R_GRP.ITEM_CODE,
               P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
            CONTINUE;
         END IF;

         -- 2.4 同票闭环：
         --     2.4.1 检测到 RETURN TO RECEIVING 时，只按退货事务数量预检，禁止 fallback。
         --     2.4.2 未检测到退货事务时，保留 POS_EFFECTIVE + ERP_BILLED 的旧冲减逻辑。
         IF L_HAS_RETURN_TXN THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '负数 PO 退货预检数量，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                        '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                        '，退货候选数=' || L_RECEIPT_LINES.COUNT ||
                        '，RETURN_AVAIL_SUM=' || L_RETURN_AVAIL_SUM ||
                        '，NEG_DECLARED=' || L_NEG_DECLARED,
               P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
               P_PACKAGE_NAME => G_PKG_NAME);

            IF L_NEG_DECLARED > NVL(L_RETURN_AVAIL_SUM, 0) THEN
               RECORD_GROUP_FAIL(
                  P_MSG          => SUBSTRB('负数 PO 匹配预检失败：RETURN TO RECEIVING 退货数量不足，行号=' ||
                                            R_GRP.FAIL_LINE_NUMBER ||
                                            '，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                                            '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                                            '，NEG_DECLARED=' || L_NEG_DECLARED ||
                                            '，RETURN_AVAIL_SUM=' || NVL(L_RETURN_AVAIL_SUM, 0) ||
                                            '。检测到 RETURN TO RECEIVING 候选时，负数行必须直接绑定退货 RT；' ||
                                            '数量不足时报错，不允许 fallback 到旧冲减逻辑。',
                                            1,
                                            1000),
                  P_ERROR_CODE   => '1045',
                  P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
                  P_PO_NUMBER    => R_GRP.PO_NUMBER,
                  P_ITEM_CODE    => R_GRP.ITEM_CODE,
                  P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
               CONTINUE;
            END IF;
         ELSE
            IF L_HAS_UNLIMITED_POS THEN
               L_POS_EFFECTIVE := NVL(L_POS_AVAIL_SUM, 0);
            ELSE
               L_POS_EFFECTIVE := LEAST(L_POS_DECLARED, NVL(L_POS_AVAIL_SUM, 0));
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '负数 PO 合并预检数量，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                        '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                        '，候选事务数=' || L_RECEIPT_LINES.COUNT ||
                        '，POS_DECLARED=' || L_POS_DECLARED ||
                        '，POS_AVAIL=' || L_POS_AVAIL_SUM ||
                        '，UNLIMITED_POS=' || CASE WHEN L_HAS_UNLIMITED_POS THEN 'Y' ELSE 'N' END ||
                        '，POS_EFFECTIVE=' || L_POS_EFFECTIVE ||
                        '，ERP_BILLED_SUM=' || L_BILLED_SUM ||
                        '，NEG_DECLARED=' || L_NEG_DECLARED,
               P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
               P_PACKAGE_NAME => G_PKG_NAME);

            IF L_NEG_DECLARED > (L_POS_EFFECTIVE + NVL(L_BILLED_SUM, 0)) THEN
               RECORD_GROUP_FAIL(
                  P_MSG          => SUBSTRB('负数 PO 匹配预检失败：负向无法完整冲减，行号=' ||
                                            R_GRP.FAIL_LINE_NUMBER ||
                                            '，PO_NUMBER=' || R_GRP.PO_NUMBER ||
                                            '，ITEM_CODE=' || R_GRP.ITEM_CODE ||
                                            '，NEG_DECLARED=' || L_NEG_DECLARED ||
                                            '，POS_DECLARED=' || L_POS_DECLARED ||
                                            '，POS_EFFECTIVE=' || L_POS_EFFECTIVE ||
                                            '，ERP_BILLED_SUM=' || NVL(L_BILLED_SUM, 0) ||
                                            '，可用合计(POS_EFF+BILLED)=' ||
                                            (L_POS_EFFECTIVE + NVL(L_BILLED_SUM, 0)) ||
                                            '。负向必须完整冲减；同票正行可按可开票截断计入 POS_EFFECTIVE；' ||
                                            '可用量已扣除其它单据在途预占。', 1, 1000),
                  P_ERROR_CODE   => '1045',
                  P_FAIL_LINE_ID => R_GRP.FAIL_LINE_ID,
                  P_PO_NUMBER    => R_GRP.PO_NUMBER,
                  P_ITEM_CODE    => R_GRP.ITEM_CODE,
                  P_NEG_LINE_CNT => R_GRP.NEG_LINE_CNT);
               CONTINUE;
            END IF;
         END IF;
      END LOOP;

      -- 3. V2.4：存在失败组时统一装配头表消息（首条明细 + 失败汇总），行消息已逐组回写
      --    汇总放在最前：头表 INT_MES 只有 500 字节，明细在后被截断也不会丢掉"有几处失败"。
      IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         X_RETURN_MSG := SUBSTRB(
                            CASE
                               WHEN L_FAIL_GROUP_CNT > 1 THEN
                                '负数 PO 匹配预检失败 ' || L_FAIL_GROUP_CNT || ' 处、' ||
                                '涉及负数行 ' || L_FAIL_LINE_CNT ||
                                ' 行，各行原因已写入发票行处理信息，请逐行查看。首条：'
                               ELSE
                                NULL
                            END || L_FIRST_FAIL_MSG, 1, 1000);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '负数 PO 合并预检失败汇总，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID ||
                     '，负数组数=' || L_GROUP_COUNT ||
                     '，负数行数=' || L_NEG_LINE_COUNT ||
                     '，失败组数=' || L_FAIL_GROUP_CNT ||
                     '，失败负行数=' || L_FAIL_LINE_CNT ||
                     '，主错误码=' || X_ERROR_CODE,
            P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
            P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 4. 全部负数组通过（或本票无负数行）
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         P_MSG => '负数 PO 合并预检通过，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID ||
                  '，负数组数=' || L_GROUP_COUNT ||
                  '，负数行数=' || L_NEG_LINE_COUNT,
         P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
         P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_ERROR_CODE    := '1045';
         X_RETURN_MSG    := SUBSTRB('负数 PO 匹配预检异常：' || SQLERRM, 1, 1000);
         -- V2.1：异常时兜底首个负行 ID，保证有失败行定位
         IF X_FAIL_LINE_ID IS NULL THEN
            BEGIN
               SELECT MIN(L.INVOICE_LINE_ID) KEEP (DENSE_RANK FIRST
                       ORDER BY L.LINE_NUMBER, L.INVOICE_LINE_ID)
                 INTO X_FAIL_LINE_ID
                 FROM CUX_REIMB_INVOICE_L L
                WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
                  AND NVL(L.MATCH_QUANTITY, 0) < 0;
            EXCEPTION
               WHEN OTHERS THEN
                  NULL;
            END;
         END IF;
         -- V2.4：行错回写收敛到本过程内，异常路径也要留痕，避免调用方拿不到行级原因
         IF X_FAIL_LINE_ID IS NOT NULL THEN
            SAVE_NEG_PRECHECK_LINE_ERROR(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_INVOICE_LINE_ID      => X_FAIL_LINE_ID,
               P_PROCESS_MSG          => X_RETURN_MSG);
         END IF;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => X_RETURN_MSG,
            P_MODULE => 'PRECHECK_NEGATIVE_PO_MATCH',
            P_PACKAGE_NAME => G_PKG_NAME);
   END PRECHECK_NEGATIVE_PO_MATCH;


   /*===============================================================
     Program Name:   GET_DEDPAY_CUSTOMER_CODE
     Author      :   echizen_hua
     Created     :   2026-08-12
     Purpose     :   抵充货款(DEDPAY)发票按供应商名称匹配客户编码
     Parameters  :
                  in     P_VENDOR_NAME          -- 供应商名称（取 PO_VENDORS.VENDOR_NAME）
                  in     P_INVOICE_INTERFACE_ID -- HEC 发票头接口 ID，仅用于日志定位
                  out    X_CUSTOMER_CODE        -- 匹配到的客户编码；多码或无码时为空，不写入
                  out    X_MATCH_MSG            -- 匹配结果/差异信息
     Return      :   无
     Description :   按供应商名称与客户名称(HZ_PARTIES.PARTY_NAME)精确匹配：
                     唯一命中返回客户编码；多码或无码返回空并写差异日志，
                     由财务人工复核后补录；匹配异常不阻断发票生成。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-12   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE GET_DEDPAY_CUSTOMER_CODE(P_VENDOR_NAME          IN VARCHAR2,
                                      P_INVOICE_INTERFACE_ID IN NUMBER,
                                      X_CUSTOMER_CODE        OUT VARCHAR2,
                                      X_MATCH_MSG            OUT VARCHAR2) IS
      L_VENDOR_NAME VARCHAR2(240);
      L_MATCH_COUNT NUMBER;
      L_CODE_LIST   VARCHAR2(1000);
   BEGIN
      X_CUSTOMER_CODE := NULL;
      X_MATCH_MSG     := NULL;

      -- 1. 规范化供应商名称；名称为空时不匹配，差异日志留痕。
      L_VENDOR_NAME := TRIM(P_VENDOR_NAME);
      IF L_VENDOR_NAME IS NULL THEN
         X_MATCH_MSG := '供应商名称为空，未匹配客户编码，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MATCH_MSG,
                                              P_MODULE => 'GET_DEDPAY_CUSTOMER_CODE',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 按客户名称(HZ_PARTIES.PARTY_NAME)精确匹配，只统计有效客户账户。
      SELECT COUNT(DISTINCT AC.ACCOUNT_NUMBER)
        INTO L_MATCH_COUNT
        FROM HZ_CUST_ACCOUNTS AC,
             HZ_PARTIES       PTY
       WHERE AC.PARTY_ID = PTY.PARTY_ID
         AND NVL(AC.STATUS, 'A') = 'A'
         AND TRIM(PTY.PARTY_NAME) = L_VENDOR_NAME;

      IF L_MATCH_COUNT = 0 THEN
         -- 2.1 无码：不写入，财务复核后手工补录客户编码。
         X_MATCH_MSG := '未匹配到客户名称，不写入客户编码，供应商名称=' || L_VENDOR_NAME ||
                        '，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID;
      ELSIF L_MATCH_COUNT > 1 THEN
         -- 2.2 多码：不写入，差异日志给出前 5 个客户编码供财务复核。
         BEGIN
            SELECT LISTAGG(ACCOUNT_NUMBER, ',') WITHIN GROUP (ORDER BY ACCOUNT_NUMBER)
              INTO L_CODE_LIST
              FROM (SELECT DISTINCT AC.ACCOUNT_NUMBER
                      FROM HZ_CUST_ACCOUNTS AC,
                           HZ_PARTIES       PTY
                     WHERE AC.PARTY_ID = PTY.PARTY_ID
                       AND NVL(AC.STATUS, 'A') = 'A'
                       AND TRIM(PTY.PARTY_NAME) = L_VENDOR_NAME
                       AND ROWNUM <= 5);
         EXCEPTION
            WHEN OTHERS THEN
               L_CODE_LIST := NULL;
         END;
         X_MATCH_MSG := '匹配到同名客户编码 ' || L_MATCH_COUNT || ' 个，不写入，待财务复核，供应商名称=' || L_VENDOR_NAME ||
                        '，编码=' || NVL(L_CODE_LIST, '<获取失败>') ||
                        '，INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID;
      ELSE
         -- 2.3 唯一命中：取客户编码，后续写入 AP 接口 ATTRIBUTE15。
         SELECT AC.ACCOUNT_NUMBER
           INTO X_CUSTOMER_CODE
           FROM HZ_CUST_ACCOUNTS AC,
                HZ_PARTIES       PTY
          WHERE AC.PARTY_ID = PTY.PARTY_ID
            AND NVL(AC.STATUS, 'A') = 'A'
            AND TRIM(PTY.PARTY_NAME) = L_VENDOR_NAME
            AND ROWNUM = 1;
         X_MATCH_MSG := '客户编码匹配成功，供应商名称=' || L_VENDOR_NAME || '，客户编码=' || X_CUSTOMER_CODE;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MATCH_MSG,
                                           P_MODULE => 'GET_DEDPAY_CUSTOMER_CODE',
                                           P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      -- 3. 匹配为非阻断步骤：任何异常只留痕，不中断应付发票生成。
      WHEN OTHERS THEN
         X_CUSTOMER_CODE := NULL;
         X_MATCH_MSG     := '客户编码匹配异常，不写入，供应商名称=' || L_VENDOR_NAME ||
                            '，SQLERRM=' || SUBSTRB(SQLERRM, 1, 300);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MATCH_MSG,
                                              P_MODULE => 'GET_DEDPAY_CUSTOMER_CODE',
                                              P_PACKAGE_NAME => G_PKG_NAME);
   END GET_DEDPAY_CUSTOMER_CODE;

   /*===============================================================
     Program Name:   PROCESS_ONE_REIMB_INVOICE
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   处理单张 HEC 应付发票，完成发票生成、验证、付款计划创建与自动核销
     Parameters  :
                  out    RETCODE                -- 处理返回状态（0成功，2错误）
                  out    ERRBUF                 -- 处理返回错误信息
                  in     P_ORG_ID               -- 业务实体组织 ID
                  in     P_INVOICE_INTERFACE_ID -- 发票中间表头 ID（CUX_REIMB_INVOICE_H.INVOICE_INTERFACE_ID）
                  in     P_BATCH_NAME           -- AP 批名称
                  in     P_LOCK_REQUEST_ID      -- 锁定请求 ID（可选，默认自动获取）
     Return      :   无
     Description :   校验发票数据完整性，调用标准 API 生成 AP 标准发票；
                     针对 0 金额发票放开付款计划前置校验并跳过后置付款计划创建，由标准程序自动生成计划付款行。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua         Creation
     V4.3      2026-10-09   liguanhua         0金额发票跳过付款计划校验与后置创建
     V4.5      2026-11-05   liguanhua         PO匹配行DESCRIPTION优先取PO行摘要(ITEM_DESCRIPTION)
     V4.6      2026-12-28   echizen_hua       对公单据按供应商银行账户付款属性二次识别发票弹性域公私标识(ATTRIBUTE12)
   ===============================================================*/
   PROCEDURE PROCESS_ONE_REIMB_INVOICE(RETCODE                OUT VARCHAR2,
                                       ERRBUF                 OUT VARCHAR2,
                                       P_ORG_ID               IN NUMBER,
                                       P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_BATCH_NAME           IN VARCHAR2,
                                       P_LOCK_REQUEST_ID      IN NUMBER DEFAULT NULL) IS
      -- V1.10 2026-07-24：放宽长度对齐中间表 ATTRIBUTE1(150)，赋值时归一化为 Y/N，避免长中文 ORA-06502
      V_BUDGET_DETAIL_PROFILE VARCHAR2(150);
      V_SET_OF_BOOKS_ID       NUMBER;
      V_CHART_OF_ACCOUNTS_ID  NUMBER;
      V_BASE_CURRENCY_CODE    VARCHAR2(15);
      V_PERIOD_NAME           VARCHAR2(30);
      V_CODE_COMBINATION_ID   NUMBER;
      V_AMOUNT_SUM            NUMBER;
      V_COUNT                 NUMBER;
      V_VENDOR_CODE           VARCHAR2(30);
      V_VENDOR_NAME           VARCHAR2(240);
      V_VENDOR_SITE_CODE      VARCHAR2(15);
      V_VENDOR_TERMS_ID       NUMBER;
      V_BATCH_ERROR_FLAG      VARCHAR2(50);
      V_INVOICES_FETCHED      NUMBER;
      V_INVOICES_CREATED      NUMBER;
      V_PRINT_BATCH           VARCHAR2(50);
      V_CREATE_INVOICES       BOOLEAN;
      V_HOLDS_COUNT           NUMBER;
      V_APPROVAL_STATUS       VARCHAR2(50);
      V_FUNDS_RETURN_CODE     VARCHAR2(50);
      V_IFACE_INVOICE_ID      NUMBER;
      V_AP_INVOICE_ID         NUMBER;
      V_AP_BATCH_ID           AP_INVOICES_ALL.BATCH_ID%TYPE;
      V_PAYMENT_METHOD_CODE   VARCHAR2(30);
      V_DOC_CATEGORY_CODE     VARCHAR2(30);
      V_ERROR_CODE            VARCHAR2(50);
      V_ERROR_MSG             VARCHAR2(1000);
      V_RETCODE               VARCHAR2(50);
      V_EXCHANGE_RATE         NUMBER;
      V_EXCHANGE_DATE         DATE;
      V_EXCHANGE_RATE_TYPE    VARCHAR2(30);
      V_INVOICE_NUMBER        AP_INVOICES_ALL.INVOICE_NUM%TYPE;
      V_ACCOUNT_STR_LIST      VARCHAR2(2000);
      V_ACCOUNT_VALUE         VARCHAR2(1000);
      V_ACCOUNT_LIST_SQL      VARCHAR2(2000);
      L_ACCOUNT_SEGMENT_COUNT NUMBER := 0;
      X_RETURN_STATUS         VARCHAR2(1);
      X_RETURN_MSG            VARCHAR2(2000);
      X_ERR_COUNT             NUMBER;
      X_VENDOR_ID             NUMBER;
      X_VENDOR_SITE_ID        NUMBER;
      X_COUNT                 NUMBER;
      L_IF_BW                 VARCHAR2(50);
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      L_PREPAY_RETCODE        VARCHAR2(10);
      L_PREPAY_ERRBUF         VARCHAR2(1000);
      L_PREPAY_LOCK_STATUS    VARCHAR2(1);
      L_PREPAY_LOCK_MSG       VARCHAR2(4000);
      L_PREPAY_LOCK_COUNT     NUMBER := 0;
      L_PREPAY_LOCK_REQUEST_ID NUMBER := GET_REIMB_LOCK_REQUEST_ID;
      -- V1.5 2026-05-19 echizen_hua: PO 接收匹配路径新增局部变量
      V_LINE_NO            NUMBER;            -- 跨 HEC 行连续递增的 AP 接口行号
      V_LINE_AMOUNT_TOTAL  NUMBER;            -- 累计行金额，用于记录头行差异和判断是否生成接口行
      L_CCY_PRECISION      NUMBER;            -- 当前发票币种精度（FND_CURRENCIES.PRECISION）
      L_VALID_RT_COUNT     NUMBER;            -- 当前 HEC 行成功 INSERT 的接口行数
      L_QTY_INVOICED       NUMBER;            -- GET_RCV_INVOICE_QTY OUT：可开票净数量
      L_BILLED_QTY         NUMBER;            -- GET_RCV_INVOICE_QTY OUT：已开票数量
      L_QTY_INVOICED_OUT   NUMBER;            -- 写入接口行的 QUANTITY_INVOICED（AMOUNT 分支为 NULL）
      L_UNIT_PRICE_OUT     NUMBER;            -- 写入接口行的 UNIT_PRICE（AMOUNT 分支为 NULL）
      L_AMOUNT_OUT         NUMBER;            -- 写入接口行的 AMOUNT
      L_REMAIN_MATCH_QTY   NUMBER;            -- 当前 HEC PO 行剩余可匹配数量；为空表示 MATCH_QUANTITY 未传、不限制匹配总量
      L_MATCH_QTY_OUT      NUMBER;            -- 当前接收事务实际匹配数量
      L_RECEIPT_LINES      T_RECEIPT_LINE_TBL;-- 候选接收事务集合
      L_RETURN_LINES       T_RECEIPT_LINE_TBL;-- 负数行优先绑定的 RETURN TO RECEIVING 候选集合
      L_AUTO_RETURN_LINES  T_RECEIPT_LINE_TBL;-- V3.8 三项全空自动展开的期望 RTR/RTV 明细集合
      L_AUTO_TXN_MODE      BOOLEAN := FALSE;  -- V3.6/V3.9 当前 HEC 行是否为 MATCH_QUANTITY 为空自动事务模式
      L_AUTO_RETURN_START_IDX PLS_INTEGER := 0;  -- V3.8 合并集合中第一笔自动退货的下标
      L_AUTO_RETURN_EXPECTED_COUNT PLS_INTEGER := 0; -- V3.8 应逐笔生成的自动退货数量
      L_AUTO_RETURN_SUCCESS_COUNT  PLS_INTEGER := 0; -- V3.8 已成功生成的自动退货接口行数量
      L_AUTO_RETURN_TRANSACTION_TYPE VARCHAR2(30); -- V3.8 本票订单类型对应的唯一 RTR/RTV 类型
      L_LINE_VARIANCE_CLEAR_COUNT NUMBER := 0;-- 清理过期 LINE VARIANCE 挂起数量
      L_LINE_VARIANCE_HOLD_COUNT  NUMBER := 0;-- 验证后未释放 LINE VARIANCE 挂起数量，用于识别头行金额不一致暂挂
      L_AP_HEAD_AMOUNT            NUMBER;      -- 正式 AP 发票头金额，用于识别头行金额不一致暂挂
      L_AP_LINE_AMOUNT_SUM        NUMBER;      -- 正式 AP 发票行合计，用于识别头行金额不一致暂挂
      L_SKIPPED_PO_LINE_COUNT NUMBER := 0;    -- PO 匹配未生成接口行的 HEC 行数
      L_SUCCESS_PO_LINE_COUNT NUMBER := 0;    -- PO 匹配成功生成接口行的 HEC 行数
      L_SKIPPED_PO_LINE_MSG   VARCHAR2(4000); -- PO 跳过行摘要，便于日志和最终错误提示
      L_CURRENT_SKIP_MSG      VARCHAR2(1000); -- 当前 PO 跳过行原因
      -- V2.3 2026-07-27 echizen_hua: 候选为空时的匹配条件差异诊断结论
      L_PO_MATCH_DIAG_MSG     VARCHAR2(1000);
      L_VALIDATE_WARNING_MSG  VARCHAR2(1000); -- AP 发票已生成但验证未通过时的提示，最终视同发票处理完成
      L_POST_PROCESS_MSG      VARCHAR2(2000); -- AP 发票生成后的验证、付款计划、核销提示，不影响发票接口完成状态
      L_RCV_MATCH_QTY_ID      NUMBER;         -- PO 接收数量预占记录 ID
      L_RCV_MATCH_AVAILABLE_QTY NUMBER;        -- 扣减预占表后的可匹配数量
      L_RCV_MATCH_RESERVED_QTY  NUMBER;        -- 本次实际预占的 PO 接收数量
      L_RCV_MATCH_STATUS      VARCHAR2(1);     -- PO 接收数量预占方法返回状态
      L_RCV_MATCH_MSG         VARCHAR2(2000);  -- PO 接收数量预占方法返回消息
      L_DATE_BASIS            VARCHAR2(10);     -- V3.2 本票接收日期匹配口径：RECEIVE 暂收 / DELIVER 库存接收
      L_IS_NEGATIVE_MATCH     BOOLEAN := FALSE; -- V1.6 MATCH_QUANTITY 是否为负数冲减
      L_NEG_USE_RETURN_MATCH BOOLEAN := FALSE; -- V2.6/V3.8 负数行是否直接绑定实际退货事务 RTR/RTV
      L_POS_USE_RETURN_GROSS BOOLEAN := FALSE; -- V2.7 正数行是否按退货源 RECEIVE/MATCH 毛接收匹配
      L_POS_RETURN_PAIR_CNT  NUMBER := 0;       -- V2.7/V3.0 同票同 PO+物料负数退货行数量
      L_POS_SOURCE_FILTERED  T_RECEIPT_LINE_TBL; -- V3.0/V3.1 退货对组正数重排结果：源 RECEIVE 在前
      L_POS_FILTER_IDX       PLS_INTEGER;       -- V3.0 源 RT 过滤写入下标
      L_POS_KEEP_SOURCE      BOOLEAN;           -- V3.0 当前 RECEIVE 是否属于退货源
      L_POS_SOURCE_CNT       PLS_INTEGER;       -- V3.1 排在前部的退货源 RECEIVE 数量，仅用于日志
      -- V3.1 退货对组放开关闭态取到的候选中，仅这些 RT 允许参与匹配（源 RT + 严格候选）
      TYPE T_RT_ALLOW_MAP IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
      L_POS_STRICT_RT_MAP    T_RT_ALLOW_MAP;    -- V3.1 未放开关闭态时的严格候选 RT 白名单
      L_POS_STRICT_LINES     T_RECEIPT_LINE_TBL;-- V3.1 严格口径（不放开关闭态）候选，作为源 RECEIVE 之后的兜底
      L_POS_STRICT_STATUS    VARCHAR2(1);       -- V3.1 严格候选查询返回状态
      L_POS_STRICT_MSG       VARCHAR2(2000);    -- V3.1 严格候选查询返回消息
      L_GROSS_QTY_INVOICED   NUMBER;            -- V2.7 正数退货组毛接收可开票数量
      L_ERP_MATCH_AVAILABLE_QTY NUMBER;        -- 本次方向可用数量：正=可开票，负=可冲减已开票
      L_OCC_NEG_QTY             NUMBER;        -- V2.6 当前退货 RT 已被其它负数行预占的数量
      L_RETURN_QTY_NET          NUMBER;        -- V2.6 当前退货事务扣减负预占后的净可匹配数量
      L_RETURN_GET_STATUS       VARCHAR2(1);   -- V2.6 查询退货候选返回状态
      L_RETURN_GET_MSG          VARCHAR2(2000);-- V2.6 查询退货候选返回消息
      L_IFACE_RCV_TRANSACTION_ID NUMBER;       -- V2.9 写入 AP 接口的接收事务（负向退货时落源 RECEIVE）
      L_IFACE_RECEIPT_NUMBER     VARCHAR2(30); -- V2.9 写入 AP 接口的接收号
      L_IFACE_PO_DISTRIBUTION_ID NUMBER;       -- V2.9 写入 AP 接口的分配
      L_IFACE_UNIT_OF_MEASURE    VARCHAR2(25); -- V2.9 写入 AP 接口的单位
      L_INVOICE_TYPE_LOOKUP_CODE VARCHAR2(25); -- 写入 AP 接口的发票类型
      L_CREATED_BY            NUMBER;          -- AP 接口 CREATED_BY，按 HEC 头 GROUP_ID 解析
      L_USER_ERROR_MSG        VARCHAR2(4000);  -- 费控用户编码解析失败原因
      L_DEDPAY_CUSTOMER_CODE  VARCHAR2(150);   -- V3.3 抵充货款客户编码：供应商名称精确匹配客户，写 AP 接口 ATTRIBUTE15
      L_DEDPAY_MATCH_MSG      VARCHAR2(1000);  -- V3.3 抵充货款客户匹配差异信息（多码/无码/异常留痕）
      L_INVOICE_ATTRIBUTE12   VARCHAR2(150);   -- V4.6 写入 AP 发票头的公私标识（对公单按银行账户付款属性二次识别）
      L_NEG_PRECHECK_FAIL_LINE_ID NUMBER;      -- V1.9/V2.0 负数预检失败的 HEC 行 ID
      L_NEG_PRECHECK_ERROR_CODE   VARCHAR2(10); -- V2.0 预检错误码 1045/1046
      L_SESSION_KEY               VARCHAR2(40); -- V2.0 会话拟开账本键：RT_ID
      L_SESSION_POS_QTY           NUMBER;       -- V2.0 本票已成功正匹配拟开量（按 RT）
      L_EFFECTIVE_BILLED_QTY      NUMBER;       -- V2.0 负向有效已开票=ERP.BILLED+会话拟开
      -- V2.0 本票会话内按接收事务累计正匹配成功数量，供后续负行冲减
      TYPE T_SESSION_DELTA_MAP IS TABLE OF NUMBER INDEX BY VARCHAR2(40);
      L_SESSION_DELTA             T_SESSION_DELTA_MAP;
      ERROR1_EXP EXCEPTION;

      -- CUX_REIMB_INVOICE_H.ORG_ID 保存 HR_OPERATING_UNITS.SHORT_CODE；
      -- P_ORG_ID 仍为并发请求传入的 EBS ORGANIZATION_ID，供 AP 标准接口使用。
      CURSOR C_INVOICES_H IS
         SELECT H.ROWID,
                H.INVOICE_INTERFACE_ID,
                H.INVOICE_NUM,
                H.INVOICE_TYPE_LOOKUP_CODE,
                H.BATCH_NAME,
                P_ORG_ID ORG_ID,
                H.ORG_ID SHORT_CODE,
                H.INVOICE_DATE,
                H.GL_DATE,
                -- V1.5 2026-05-19 echizen_hua: PO 接收匹配新增字段，PO 匹配路径据此筛选 RCV_TRANSACTIONS 接收日期范围
                H.RECEIVE_START_DATE,
                H.RECEIVE_END_DATE,
                H.VENDOR_ID,
                H.VENDOR_NUM,
                H.VENDOR_NAME,
                H.VENDOR_SITE_ID,
                H.VENDOR_SITE_CODE,
                H.ENTERED_AMOUNT,
                H.ENTERED_CURRENCY_CODE,
                H.DESCRIPTION,
                H.EXCHANGE_RATE,
                H.EXCHANGE_RATE_TYPE,
                H.EXCHANGE_DATE,
                H.TERMS_ID,
                H.PAYMENT_METHOD_CODE,
                H.CHARGE_FLAG,
                H.LOAD_BATCH,
                H.ATTRIBUTE1,
                H.ATTRIBUTE2,
                H.ATTRIBUTE3,
                H.ATTRIBUTE4,
                H.ATTRIBUTE5,
                H.ATTRIBUTE6,
                H.ATTRIBUTE7,
                H.ATTRIBUTE8,
                H.ATTRIBUTE9,
                H.ATTRIBUTE10,
                H.ATTRIBUTE11,
                H.ATTRIBUTE12,
                H.ATTRIBUTE13,
                H.ATTRIBUTE14,
                H.ATTRIBUTE15,
                H.ATTRIBUTE18,
                H.ATTRIBUTE19,
                H.PROXY_USER,
                H.GROUP_ID,
                H.EMS_INVOICE_ID,
                H.EMS_INVOICE_NUM,
                H.INT_STATUS,
                H.INT_MES,
                H.SOURCE,
                H.OPP_NAME,
                H.ERP_BANK_PARTY_ID,
                H.ERP_BRANCH_PARTY_ID,
                H.OPP_ACCOUNT_CODE,
                H.ERP_USER_ID
          FROM CUX_REIMB_INVOICE_H H
          WHERE H.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR)
            AND EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
                           AND HOU.ORGANIZATION_ID = P_ORG_ID)
         ORDER BY CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE2),
                  H.INVOICE_NUM;

      -- V1.7 2026-07-23 echizen_hua:
      -- 同 PO_NUMBER + ITEM_CODE 多行时，按 MATCH_QUANTITY 绝对值从小到大处理，
      -- 避免大数量行先占光日期范围内接收量，导致小数量行失败（如 BG260701838 行24/102）。
      -- MATCH_QUANTITY 为空的行放同组最后；无 PO 的费用行排在有 PO 行之后。
      CURSOR C_INVOICES_L(P_INVOICE_INTERFACE_ID NUMBER) IS
         SELECT ROWNUM NO,
                X.INVOICE_INTERFACE_ID,
                X.INVOICE_LINE_ID,
                X.LINE_NUMBER,
                X.DESCRIPTION,
                X.ENTERED_AMOUNT,
                X.ATTRIBUTE1,
                X.ATTRIBUTE2,
                X.ATTRIBUTE3,
                X.ATTRIBUTE4,
                X.ATTRIBUTE5,
                X.ATTRIBUTE6,
                X.ATTRIBUTE7,
                X.ATTRIBUTE8,
                X.ATTRIBUTE9,
                X.ATTRIBUTE10,
                X.ATTRIBUTE11,
                X.ATTRIBUTE12,
                X.ATTRIBUTE13,
                X.ATTRIBUTE14,
                X.ATTRIBUTE15,
                X.CODE_COMBINATION_ID,
                X.SEGMENT1,
                X.SEGMENT2,
                X.SEGMENT3,
                X.SEGMENT4,
                X.SEGMENT5,
                X.SEGMENT6,
                X.SEGMENT7,
                X.SEGMENT8,
                X.SEGMENT9,
                X.SEGMENT10,
                X.SEGMENT11,
                X.SEGMENT12,
                X.SEGMENT13,
                X.SEGMENT14,
                X.SEGMENT15,
                -- V1.5 2026-05-19 echizen_hua: PO 接收匹配新增字段，行上同时存在 PO_NUMBER 与 ITEM_CODE 时走 PO 匹配路径
                X.PO_NUMBER,
                X.ITEM_CODE,
                X.MATCH_QUANTITY
           FROM (SELECT L.INVOICE_INTERFACE_ID,
                        L.INVOICE_LINE_ID,
                        L.LINE_NUMBER,
                        L.DESCRIPTION,
                        L.ENTERED_AMOUNT,
                        L.ATTRIBUTE1,
                        L.ATTRIBUTE2,
                        L.ATTRIBUTE3,
                        L.ATTRIBUTE4,
                        L.ATTRIBUTE5,
                        L.ATTRIBUTE6,
                        L.ATTRIBUTE7,
                        L.ATTRIBUTE8,
                        L.ATTRIBUTE9,
                        L.ATTRIBUTE10,
                        L.ATTRIBUTE11,
                        L.ATTRIBUTE12,
                        L.ATTRIBUTE13,
                        L.ATTRIBUTE14,
                        L.ATTRIBUTE15,
                        L.CODE_COMBINATION_ID,
                        L.SEGMENT1,
                        L.SEGMENT2,
                        L.SEGMENT3,
                        L.SEGMENT4,
                        L.SEGMENT5,
                        L.SEGMENT6,
                        L.SEGMENT7,
                        L.SEGMENT8,
                        L.SEGMENT9,
                        L.SEGMENT10,
                        L.SEGMENT11,
                        L.SEGMENT12,
                        L.SEGMENT13,
                        L.SEGMENT14,
                        L.SEGMENT15,
                        L.PO_NUMBER,
                        L.ITEM_CODE,
                        L.MATCH_QUANTITY
                   FROM CUX_REIMB_INVOICE_L L
                  WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
                  ORDER BY CASE
                              WHEN L.PO_NUMBER IS NULL THEN 1
                              ELSE 0
                           END,
                           NVL(L.PO_NUMBER, CHR(255)),
                           NVL(L.ITEM_CODE, CHR(255)),
                           -- V2.0：同 PO+ITEM 先非负后负，保证会话拟开账本先记正再冲负
                           CASE
                              WHEN NVL(L.MATCH_QUANTITY, 0) < 0 THEN 1
                              ELSE 0
                           END,
                           CASE
                              WHEN L.MATCH_QUANTITY IS NULL THEN 1
                              ELSE 0
                           END,
                           ABS(NVL(L.MATCH_QUANTITY, 0)),
                           NVL(L.MATCH_QUANTITY, 0),
                           L.LINE_NUMBER,
                           L.INVOICE_LINE_ID) X;

      /*===============================================================
        Program Name:   APPEND_POST_PROCESS_MSG
        Author      :   echizen_hua
        Created     :   2026-06-23
        Purpose     :   追加 AP 发票生成后的后置处理提示
        Parameters  :
                     in     P_MSG -- 后置验证、付款计划或核销处理提示
        Return      :   无
        Description :   标准 AP 发票生成成功后，应付发票接口状态保持 COMPLETE；
                        后续验证、付款计划、核销的失败信息只追加到处理信息。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-23   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE APPEND_POST_PROCESS_MSG(P_MSG IN VARCHAR2) IS
      BEGIN
         -- 1. AP 发票已生成后的后置流程提示统一追加到处理信息，不改变发票接口完成状态。
         IF P_MSG IS NOT NULL THEN
            L_POST_PROCESS_MSG := SUBSTRB(CASE
                                             WHEN L_POST_PROCESS_MSG IS NULL THEN
                                              P_MSG
                                             ELSE
                                              L_POST_PROCESS_MSG || '；' || P_MSG
                                          END,
                                          1,
                                          2000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_MSG,
                                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         END IF;
      END APPEND_POST_PROCESS_MSG;

      /*===============================================================
        Program Name:   CLEAR_LINE_VARIANCE_HOLD
        Author      :   echizen_hua
        Created     :   2026-05-20
        Purpose     :   清理自动税行生成后已经过期的 LINE VARIANCE 挂起
        Parameters  :
                     in     P_INVOICE_ID     -- AP 发票 ID
                     in     P_ACTION_DESC    -- 调用场景描述
        Return      :   无
        Description :   仅当当前包来源发票头金额已经等于 AP 行金额合计时，
                        删除未释放的 LINE VARIANCE 挂起，避免过期挂起影响后续 AP 验证。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-05-20   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID    IN NUMBER,
                                         P_ACTION_DESC   IN VARCHAR2,
                                         X_CLEAR_COUNT   OUT NOCOPY NUMBER) IS
         L_SOURCE          AP_INVOICES_ALL.SOURCE%TYPE;
         L_HEAD_AMOUNT     NUMBER;
         L_LINE_AMOUNT_SUM NUMBER;
      BEGIN
         X_CLEAR_COUNT := 0;

         -- 1. 读取当前 AP 发票来源、头金额和正式行金额合计，作为清理挂起的前置校验。
         SELECT AIA.SOURCE,
                NVL(AIA.INVOICE_AMOUNT, 0),
                (SELECT NVL(SUM(NVL(AIL.AMOUNT, 0)), 0)
                   FROM AP_INVOICE_LINES_ALL AIL
                  WHERE AIL.INVOICE_ID = AIA.INVOICE_ID)
           INTO L_SOURCE,
                L_HEAD_AMOUNT,
                L_LINE_AMOUNT_SUM
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.INVOICE_ID = P_INVOICE_ID;

         -- 2. 只允许处理当前 HEC 导入来源发票，避免误清其它业务来源的标准 AP 挂起。
         IF NVL(L_SOURCE, '#NULL#') <> G_AP_IMPORT_SOURCE THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => P_ACTION_DESC || '，跳过 LINE VARIANCE 挂起清理，非 HEC 导入来源，INVOICE_ID=' ||
                        P_INVOICE_ID || '，SOURCE=' || NVL(L_SOURCE, 'NULL'),
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;

         -- 3. 只有头金额已经等于行金额合计时才清理 LINE VARIANCE，避免掩盖真实金额不平。
         IF NVL(L_HEAD_AMOUNT, 0) <> NVL(L_LINE_AMOUNT_SUM, 0) THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => P_ACTION_DESC || '，跳过 LINE VARIANCE 挂起清理，头行金额仍不一致，INVOICE_ID=' ||
                        P_INVOICE_ID || '，头金额=' || L_HEAD_AMOUNT ||
                        '，行合计=' || L_LINE_AMOUNT_SUM,
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;

         -- 4. 清理当前发票未释放的 LINE VARIANCE 挂起，其它挂起类型保持 AP 标准验证结果不变。
         DELETE FROM AP_HOLDS_ALL AHA
          WHERE AHA.INVOICE_ID = P_INVOICE_ID
            AND AHA.HOLD_LOOKUP_CODE = 'LINE VARIANCE'
            AND AHA.RELEASE_LOOKUP_CODE IS NULL;

         X_CLEAR_COUNT := SQL%ROWCOUNT;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => P_ACTION_DESC || '，LINE VARIANCE 挂起清理完成，INVOICE_ID=' ||
                     P_INVOICE_ID || '，头金额=' || L_HEAD_AMOUNT ||
                     '，行合计=' || L_LINE_AMOUNT_SUM ||
                     '，清理数量=' || X_CLEAR_COUNT,
            P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
            P_PACKAGE_NAME => G_PKG_NAME);
      END CLEAR_LINE_VARIANCE_HOLD;

      /*===============================================================
        Program Name:   UPDATE_REIMB_LINE_STATUS
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   回写报销发票行处理状态
        Parameters  :
                     in     P_INVOICE_LINE_ID -- 报销发票行 ID
                     in     P_PROCESS_STATUS  -- 行处理状态
                     in     P_PROCESS_MSG     -- 行处理信息
        Return      :   无
        Description :   在当前事务中回写成功状态；主事务异常回滚时一并回滚，
                        避免失败单据误保留成功行状态。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID IN NUMBER,
                                         P_PROCESS_STATUS  IN VARCHAR2,
                                         P_PROCESS_MSG     IN VARCHAR2) IS
      BEGIN
         -- 1. 回写当前发票行状态，成功状态随主事务提交，失败状态使用自治事务单独保留。
         UPDATE CUX_REIMB_INVOICE_L L
            SET L.PROCESS_STATUS    = P_PROCESS_STATUS,
                L.PROCESS_MSG       = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE  = SYSDATE,
                L.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                L.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
          WHERE L.INVOICE_LINE_ID = P_INVOICE_LINE_ID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '回写报销发票行处理状态，INVOICE_LINE_ID=' ||
                     P_INVOICE_LINE_ID || '，PROCESS_STATUS=' ||
                     P_PROCESS_STATUS || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'UPDATE_REIMB_LINE_STATUS',
            P_PACKAGE_NAME => G_PKG_NAME);
      END UPDATE_REIMB_LINE_STATUS;

      /*===============================================================
        Program Name:   SAVE_REIMB_LINE_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存报销发票行级处理错误
        Parameters  :
                     in     P_INVOICE_LINE_ID -- 报销发票行 ID
                     in     P_PROCESS_MSG     -- 行级错误信息
        Return      :   无
        Description :   行级校验或接口写入失败后，主事务会 ROLLBACK；
                        本过程使用自治事务保留 PROCESS_STATUS/PROCESS_MSG。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID IN NUMBER,
                                      P_PROCESS_MSG     IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 独立回写错误行，保证生成应付发票主流程回滚后仍能追溯行级失败原因。
         UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID => P_INVOICE_LINE_ID,
                                  P_PROCESS_STATUS  => G_STATUS_ERROR,
                                  P_PROCESS_MSG     => P_PROCESS_MSG);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '回写报销发票行错误失败，INVOICE_LINE_ID=' ||
                        P_INVOICE_LINE_ID || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_REIMB_LINE_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_REIMB_LINE_ERROR;

      /*===============================================================
        Program Name:   SAVE_REIMB_LINES_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存整张报销发票未成功行的错误
        Parameters  :
                     in     P_INVOICE_INTERFACE_ID -- 报销发票头接口 ID
                     in     P_PROCESS_MSG          -- 行级错误信息
        Return      :   无
        Description :   当整张发票未生成任何 AP 接口行时，批量回写仍未完成的行；
                        使用自治事务避免主流程回滚导致行级错误丢失。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_REIMB_LINES_ERROR(P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_PROCESS_MSG          IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 仅回写未成功行，避免覆盖已确认生成 AP 接口行的 COMPLETE 状态。
         UPDATE CUX_REIMB_INVOICE_L L
            SET L.PROCESS_STATUS    = G_STATUS_ERROR,
                L.PROCESS_MSG       = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE  = SYSDATE,
                L.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                L.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
            AND NVL(L.PROCESS_STATUS, G_STATUS_NEW) <> G_STATUS_COMPLETE;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '批量回写报销发票行错误，INVOICE_INTERFACE_ID=' ||
                     P_INVOICE_INTERFACE_ID || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'SAVE_REIMB_LINES_ERROR',
            P_PACKAGE_NAME => G_PKG_NAME);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '批量回写报销发票行错误失败，INVOICE_INTERFACE_ID=' ||
                        P_INVOICE_INTERFACE_ID || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_REIMB_LINES_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_REIMB_LINES_ERROR;
   -- PROCESS_ONE_REIMB_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;
      DBMS_APPLICATION_INFO.SET_CLIENT_INFO(P_ORG_ID);

      -- 1. 按头表主键读取本次锁定的 HEC 应付发票头，后续所有校验和接口写入都围绕当前单据展开。
      FOR R_INVOICES_H IN C_INVOICES_H LOOP
         L_VENDOR_ID      := R_INVOICES_H.VENDOR_ID;
         L_VENDOR_SITE_ID := R_INVOICES_H.VENDOR_SITE_ID;
         L_IF_BW          := NULL;
         V_AP_BATCH_ID    := NULL;
         V_AP_INVOICE_ID  := NULL;
         L_VALIDATE_WARNING_MSG := NULL;
         L_POST_PROCESS_MSG := NULL;
         L_CREATED_BY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_USER_ID(R_INVOICES_H.GROUP_ID,
                                     L_USER_ERROR_MSG);
         IF L_CREATED_BY IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := NVL(L_USER_ERROR_MSG,
                                '费控用户编码未匹配当前有效 EBS 用户，GROUP_ID=' ||
                                R_INVOICES_H.GROUP_ID || '，请检查人员是否维护 FND_USER');
            RAISE ERROR1_EXP;
         END IF;

         V_INVOICE_NUMBER := R_INVOICES_H.INVOICE_NUM;
         V_ERROR_MSG      := '开始处理 HEC 应付发票:' || R_INVOICES_H.INVOICE_NUM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

         -- 2. HEC 应付发票生成 AP 标准发票前，必须确认费控已传入待处理付款计划。
         -- 2.1 V4.3 2026-10-09 liguanhua: 0金额发票费控不传付款计划，EBS标准程序自动生成1行计划付款行，因此跳过校验直接生成发票。
         IF NVL(R_INVOICES_H.ENTERED_AMOUNT, 0) <> 0 THEN
            CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       => R_INVOICES_H.INVOICE_NUM,
                                             P_DOC_TYPE      => 'REIMB_INVOICE',
                                             X_RETURN_STATUS => X_RETURN_STATUS,
                                             X_MSG_DATA      => X_RETURN_MSG);
            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1043';
               V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 1000);
               RAISE ERROR1_EXP;
            END IF;
         ELSE
            -- 2.2 0金额发票记录跳过前置校验日志，便于追踪
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票金额为0，跳过付款计划存在性校验，直接生成发票，单据号=' ||
                                                 R_INVOICES_H.INVOICE_NUM,
                                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 3. HEC 员工报销来源可能没有供应商主数据，先按员工和银行信息创建/补齐员工供应商。
         IF R_INVOICES_H.PROXY_USER IN (G_FK_PROXY_CODE, 'HEC')
            AND NVL(TRIM(R_INVOICES_H.ATTRIBUTE12), '#') = '0'
            AND L_VENDOR_ID IS NULL THEN
            -- 3.1 员工报销必须提供员工编号，CREATE_EMPLOYEE_SUPPLIER 按 VENDOR_NUM 匹配 EHR 员工。
            IF TRIM(R_INVOICES_H.VENDOR_NUM) IS NULL THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1000';
               V_ERROR_MSG  := '员工报销供应商信息不完整，ATTRIBUTE12=0 且 VENDOR_ID 为空时，必须传入员工编号 VENDOR_NUM，发票号=' ||
                               R_INVOICES_H.INVOICE_NUM;
               RAISE ERROR1_EXP;
            END IF;

            CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER(X_RETURN_STATUS    => X_RETURN_STATUS,
                                                                 X_RETURN_MSG       => X_RETURN_MSG,
                                                                 X_ERR_COUNT        => X_ERR_COUNT,
                                                                 X_VENDOR_ID        => X_VENDOR_ID,
                                                                 X_VENDOR_SITE_ID   => X_VENDOR_SITE_ID,
                                                                 P_ORG_ID           => R_INVOICES_H.ORG_ID,
                                                                 P_EMPLOYER_NO      => R_INVOICES_H.VENDOR_NUM,
                                                                 P_EMPLOYER_NAME    => R_INVOICES_H.VENDOR_NAME,
                                                                 P_VENDOR_SITE_CODE => R_INVOICES_H.VENDOR_SITE_CODE,
                                                                 P_BANK_ID          => R_INVOICES_H.ERP_BANK_PARTY_ID,
                                                                 P_BRANCH_ID        => R_INVOICES_H.ERP_BRANCH_PARTY_ID,
                                                                 P_BANK_ACCOUNT     => R_INVOICES_H.OPP_ACCOUNT_CODE);

            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF X_RETURN_STATUS = 'S' THEN
               L_VENDOR_ID      := X_VENDOR_ID;
               L_VENDOR_SITE_ID := X_VENDOR_SITE_ID;
            ELSE
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1000';
               V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
               RAISE ERROR1_EXP;
            END IF;
         END IF;

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始验证发票数据合法性，INVOICE_INTERFACE_ID=' ||
                 R_INVOICES_H.INVOICE_INTERFACE_ID, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始验证发票数据合法性', P_PACKAGE_NAME => G_PKG_NAME);

         -- 3. 获取 OU 对应账套、本位币和会计科目结构，后续校验币种、期间和生成组合账户使用。
         BEGIN
            SELECT GSOB.CURRENCY_CODE,
                   GSOB.SET_OF_BOOKS_ID,
                   GSOB.CHART_OF_ACCOUNTS_ID
              INTO V_BASE_CURRENCY_CODE,
                   V_SET_OF_BOOKS_ID,
                   V_CHART_OF_ACCOUNTS_ID
              FROM HR_ALL_ORGANIZATION_UNITS HOU,
                   HR.HR_ORGANIZATION_INFORMATION HOI,
                   GL_SETS_OF_BOOKS GSOB
             WHERE HOU.ORGANIZATION_ID = HOI.ORGANIZATION_ID
               AND (HOI.ORG_INFORMATION_CONTEXT || '') = 'Operating Unit Information'
               AND HOI.ORG_INFORMATION3 = TO_CHAR(GSOB.SET_OF_BOOKS_ID)
               AND HOU.ORGANIZATION_ID = P_ORG_ID;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1023';
               V_ERROR_MSG  := '获取ERP帐套信息错误.';
               RAISE ERROR1_EXP;
         END;

         -- 4. 校验 AP 会计期是否打开，避免标准导入后落入关闭期间导致接口失败。
         BEGIN
            SELECT GPS.PERIOD_NAME
              INTO V_PERIOD_NAME
              FROM GL_PERIOD_STATUSES GPS,
                   FND_APPLICATION FA
             WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
               AND GPS.APPLICATION_ID = FA.APPLICATION_ID
               AND GPS.CLOSING_STATUS = 'O'
               AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
               AND TRUNC(R_INVOICES_H.GL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1006';
               V_ERROR_MSG  := '当前日期所在的AP会计期未打开.';
               RAISE ERROR1_EXP;
         END;

         -- 已导入或验证失败状态不重复写开放接口，直接回查 AP 发票后继续验证。
         IF R_INVOICES_H.INT_STATUS IN
            (G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED) THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_INVOICES_H.INVOICE_NUM
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票已标记导入成功但未回查到正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票已标记导入成功但回查到多张正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
            V_ERROR_CODE := 'IMPORT_SUCCESS';
            V_ERROR_MSG  := '应付发票已导入 AP，继续执行验证，AP发票ID=' || V_AP_INVOICE_ID;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 4.1 标准 AP 发票已存在即视为发票接口处理完成，后续验证、付款计划、核销仅追加处理信息。
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => '0',
                                  P_RETURN_MES           => '发票处理完成，发票编号=' ||
                                                            R_INVOICES_H.INVOICE_NUM ||
                                                            '，AP发票ID=' ||
                                                            V_AP_INVOICE_ID ||
                                                            '；继续执行后续验证、付款计划和核销处理',
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');

            -- 4.2 续跑验证前头行金额已平时，清理自动税行导致的过期 LINE VARIANCE 挂起。
            CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID  => V_AP_INVOICE_ID,
                                     P_ACTION_DESC => '已导入应付发票续跑验证前',
                                     X_CLEAR_COUNT => L_LINE_VARIANCE_CLEAR_COUNT);

            BEGIN
               SELECT NVL(VAL.ATTRIBUTE4, 'N')
                 INTO L_IF_BW
                 FROM FND_FLEX_VALUES_VL VAL,
                      FND_FLEX_VSET_V VSET
                WHERE VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
                  AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                      (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
                  AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_COM'
                  AND VAL.FLEX_VALUE = R_INVOICES_H.SHORT_CODE
                  AND VSET.DEP_VALUE_SET_NAME IS NULL;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
                  V_ERROR_CODE := '1028';
                  V_ERROR_MSG  := '已导入应付发票续跑时获取账套【' ||
                                  R_INVOICES_H.SHORT_CODE ||
                                  '】的【是否启用税务系统进项】信息失败！';
                  RAISE ERROR1_EXP;
            END;

            -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
            SELECT COUNT(1)
              INTO X_COUNT
              FROM APPLSYS.FND_LOOKUP_VALUES VL,
                   APPS.HR_OPERATING_UNITS HOU
             WHERE VL.LANGUAGE = 'ZHS'
               AND VL.LOOKUP_TYPE = 'CUX_BW_VERIFICATION'
               AND VL.END_DATE_ACTIVE IS NULL
               AND VL.LOOKUP_CODE = HOU.SHORT_CODE
               AND HOU.ORGANIZATION_ID = P_ORG_ID;

            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF NVL(L_IF_BW, 'N') = 'Y' AND P_ORG_ID NOT IN (152, 124, 158) THEN
               CUX_AP_INVOICE_BW_PKG.UPDATE_BW_INVOICE(X_RETURN_STATUS        => X_RETURN_STATUS,
                                                       X_RETURN_MSG           => X_RETURN_MSG,
                                                       P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                                       P_INVOICE_ID           => V_AP_INVOICE_ID);
               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF X_RETURN_STATUS <> 'S' THEN
                  V_RETCODE    := G_STATUS_IMPORT_SUCCESS;
                  V_ERROR_CODE := '9000';
                  V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
                  RAISE ERROR1_EXP;
               END IF;
            END IF;
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            -- 5. 发票号在同 OU、同供应商下不能重复，先挡住会导致 AP 标准导入失败的数据。
         SELECT COUNT(1)
           INTO V_COUNT
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.ORG_ID = P_ORG_ID
            AND AIA.VENDOR_ID = L_VENDOR_ID
            AND AIA.INVOICE_NUM = R_INVOICES_H.INVOICE_NUM;

         IF V_COUNT > 0 THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1027';
            V_ERROR_MSG  := '当前供应商发票编码已经存在.';
            RAISE ERROR1_EXP;
         END IF;

         -- 6. 校验供应商和供应商地点，并补齐标准接口需要的供应商编码、名称、地点编码。
         BEGIN
            SELECT SEGMENT1,
                   VENDOR_NAME
              INTO V_VENDOR_CODE,
                   V_VENDOR_NAME
              FROM PO_VENDORS
             WHERE NVL(END_DATE_ACTIVE, SYSDATE) >= SYSDATE
               AND VENDOR_ID = L_VENDOR_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1026';
               V_ERROR_MSG  := '供应商ID:' || L_VENDOR_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- PROCESS_ONE_REIMB_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
         BEGIN
            SELECT VENDOR_SITE_CODE
              INTO V_VENDOR_SITE_CODE
              FROM PO_VENDOR_SITES_ALL
             WHERE VENDOR_ID = L_VENDOR_ID
               AND ORG_ID = R_INVOICES_H.ORG_ID
               AND VENDOR_SITE_ID = L_VENDOR_SITE_ID;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1017';
               V_ERROR_MSG  := '供应商地址' || L_VENDOR_SITE_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- 7. 付款条件和付款方式优先使用 HEC 传入值；缺失时先取供应商地点，地点为空再取供应商头默认付款条件。
         IF R_INVOICES_H.TERMS_ID IS NULL OR R_INVOICES_H.PAYMENT_METHOD_CODE IS NULL THEN
            BEGIN
               SELECT NVL(R_INVOICES_H.TERMS_ID, NVL(PVSA.TERMS_ID, PV.TERMS_ID))
                 INTO V_VENDOR_TERMS_ID
                 FROM PO_VENDOR_SITES_ALL PVSA
                 JOIN PO_VENDORS PV
                   ON PV.VENDOR_ID = PVSA.VENDOR_ID
                 WHERE (PVSA.INACTIVE_DATE IS NULL OR TRUNC(PVSA.INACTIVE_DATE) > TRUNC(SYSDATE))
                   AND PVSA.VENDOR_ID = L_VENDOR_ID
                   AND PVSA.VENDOR_SITE_ID = L_VENDOR_SITE_ID;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '供应商付款条件取值完成，VENDOR_ID=' || L_VENDOR_ID ||
                           '，VENDOR_SITE_ID=' || L_VENDOR_SITE_ID ||
                           '，TERMS_ID=' || V_VENDOR_TERMS_ID,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1028';
                  V_ERROR_MSG  := '查找供应商付款条件ID时出错.';
                  RAISE ERROR1_EXP;
            END;
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            V_VENDOR_TERMS_ID     := R_INVOICES_H.TERMS_ID;
            V_PAYMENT_METHOD_CODE := R_INVOICES_H.PAYMENT_METHOD_CODE;
         END IF;

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF V_VENDOR_TERMS_ID IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1028';
            V_ERROR_MSG  := '没有维护供应商付款条件.';
            RAISE ERROR1_EXP;
         END IF;

         -- 8. 记录发票头金额与 HEC 行金额汇总差异；AP 头金额后续保留 HEC 传入头金额。
         SELECT SUM(NVL(L.ENTERED_AMOUNT, 0))
           INTO V_AMOUNT_SUM
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

         IF V_AMOUNT_SUM != R_INVOICES_H.ENTERED_AMOUNT THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '生成应付发票不再按 HEC 传入头行金额差异阻断，' ||
                        'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                        '，头金额=' || TO_CHAR(R_INVOICES_H.ENTERED_AMOUNT) ||
                        '，行汇总金额=' || TO_CHAR(V_AMOUNT_SUM) ||
                        '，差额=' || TO_CHAR(V_AMOUNT_SUM - NVL(R_INVOICES_H.ENTERED_AMOUNT, 0)),
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 9. 处理外币汇率信息：本位币不传汇率，外币按 HEC 汇率类型转换为 AP 标准值。
         IF R_INVOICES_H.ENTERED_CURRENCY_CODE <> V_BASE_CURRENCY_CODE THEN
            IF UPPER(R_INVOICES_H.EXCHANGE_RATE_TYPE) IN ('USER') THEN
               V_EXCHANGE_RATE      := R_INVOICES_H.EXCHANGE_RATE;
               V_EXCHANGE_DATE      := R_INVOICES_H.EXCHANGE_DATE;
               V_EXCHANGE_RATE_TYPE := 'User';
            ELSE
               V_EXCHANGE_RATE      := NULL;
               V_EXCHANGE_DATE      := R_INVOICES_H.EXCHANGE_DATE;
               V_EXCHANGE_RATE_TYPE := R_INVOICES_H.EXCHANGE_RATE_TYPE;
            END IF;
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            V_EXCHANGE_RATE      := NULL;
            V_EXCHANGE_DATE      := NULL;
            V_EXCHANGE_RATE_TYPE := NULL;
         END IF;

         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT AP_INVOICES_INTERFACE_S.NEXTVAL
           INTO V_IFACE_INVOICE_ID
           FROM DUAL;

         -- 10. 判断当前公司是否启用税务系统进项校验，启用时先执行白名单/税务侧前置校验。
         BEGIN
            SELECT NVL(VAL.ATTRIBUTE4, 'N')
              INTO L_IF_BW
              FROM FND_FLEX_VALUES_VL VAL,
                   FND_FLEX_VSET_V VSET
             WHERE VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
               AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                   (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
               AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_COM'
               AND VAL.FLEX_VALUE = R_INVOICES_H.SHORT_CODE
               AND VSET.DEP_VALUE_SET_NAME IS NULL;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1028';
               V_ERROR_MSG  := '值集【ALPHA_GL_COM】获取账套【' ||
                               R_INVOICES_H.SHORT_CODE ||
                               '】的【是否启用税务系统进项】信息失败！';
               RAISE ERROR1_EXP;
         END;

         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT COUNT(1)
           INTO X_COUNT
           FROM APPLSYS.FND_LOOKUP_VALUES VL,
                APPS.HR_OPERATING_UNITS HOU
          WHERE VL.LANGUAGE = 'ZHS'
            AND VL.LOOKUP_TYPE = 'CUX_BW_VERIFICATION'
            AND VL.END_DATE_ACTIVE IS NULL
            AND VL.LOOKUP_CODE = HOU.SHORT_CODE
            AND HOU.ORGANIZATION_ID = P_ORG_ID;

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF NVL(L_IF_BW, 'N') = 'Y' AND X_COUNT = 0 THEN
            CUX_AP_INVOICE_BW_PKG.CHECK_BW_INVOICE(X_RETURN_STATUS        => X_RETURN_STATUS,
                                                   X_RETURN_MSG           => X_RETURN_MSG,
                                                   P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID);
            IF X_RETURN_STATUS <> 'S' THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '9000';
               V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
               RAISE ERROR1_EXP;
            END IF;
         END IF;

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票数据验证完成', P_PACKAGE_NAME => G_PKG_NAME);

         -- 11. 按当前账套科目结构缓存 HEC 行上的段值表达式，同一发票内不再逐行查询元数据。
         V_ACCOUNT_STR_LIST      := NULL;
         L_ACCOUNT_SEGMENT_COUNT := 0;

         FOR R_LIST IN (SELECT FIF.APPLICATION_COLUMN_NAME,
                               FIF.SEGMENT_NUM
                          FROM APPS.GL_SETS_OF_BOOKS SOB,
                               APPS.FND_ID_FLEX_SEGMENTS_VL FIF,
                               APPS.FND_FLEX_VALUE_SETS FV
                         WHERE SOB.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                           AND FIF.APPLICATION_ID = 101
                           AND FIF.ID_FLEX_CODE = 'GL#'
                           AND FIF.ENABLED_FLAG = 'Y'
                           AND FIF.ID_FLEX_NUM = SOB.CHART_OF_ACCOUNTS_ID
                           AND FIF.FLEX_VALUE_SET_ID = FV.FLEX_VALUE_SET_ID
                         ORDER BY FIF.SEGMENT_NUM) LOOP
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF NOT REGEXP_LIKE(R_LIST.APPLICATION_COLUMN_NAME,
                               '^SEGMENT([1-9]|[12][0-9]|30)$') THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1017';
               V_ERROR_MSG  := '科目段列名不在白名单内，列名=' ||
                               R_LIST.APPLICATION_COLUMN_NAME ||
                               '，SEGMENT_NUM=' || R_LIST.SEGMENT_NUM;
               RAISE ERROR1_EXP;
            END IF;

            L_ACCOUNT_SEGMENT_COUNT := L_ACCOUNT_SEGMENT_COUNT + 1;
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF V_ACCOUNT_STR_LIST IS NULL THEN
               V_ACCOUNT_STR_LIST := R_LIST.APPLICATION_COLUMN_NAME;
            ELSE
               V_ACCOUNT_STR_LIST := V_ACCOUNT_STR_LIST || ' || ''.'' || ' ||
                                     R_LIST.APPLICATION_COLUMN_NAME;
            END IF;
         END LOOP;

         -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
         IF V_ACCOUNT_STR_LIST IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1017';
            V_ERROR_MSG  := R_INVOICES_H.ORG_ID || '此OU下没有设置科目段信息';
            RAISE ERROR1_EXP;
         END IF;

         V_ACCOUNT_LIST_SQL := 'SELECT ' || V_ACCOUNT_STR_LIST ||
                               ' FROM CUX_REIMB_INVOICE_L RIL WHERE RIL.INVOICE_INTERFACE_ID = :1 AND RIL.INVOICE_LINE_ID = :2';

         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '会计科目段表达式缓存完成，SET_OF_BOOKS_ID=' || V_SET_OF_BOOKS_ID ||
                 '，CHART_OF_ACCOUNTS_ID=' || V_CHART_OF_ACCOUNTS_ID ||
                 '，SEGMENT_COUNT=' || L_ACCOUNT_SEGMENT_COUNT, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- V1.5 2026-05-19 echizen_hua: PO 接收匹配路径准备工作
         -- 11.4 行接口写入前置变量初始化：跨 HEC 行连续递增行号 V_LINE_NO，
         --      累计金额 V_LINE_AMOUNT_TOTAL 写头 INVOICE_AMOUNT；
         --      L_CCY_PRECISION 取自 FND_CURRENCIES.PRECISION，避免硬编码 2 位精度。
         V_LINE_NO           := 0;
         V_LINE_AMOUNT_TOTAL := 0;
         BEGIN
            SELECT FC.PRECISION
              INTO L_CCY_PRECISION
              FROM FND_CURRENCIES FC
             WHERE FC.CURRENCY_CODE = R_INVOICES_H.ENTERED_CURRENCY_CODE;
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               -- 找不到币种时按 2 位兜底，与原硬编码精度一致
               L_CCY_PRECISION := 2;
         END;

         -- 11.45 V3.2 2026-08-05：按发票头 ATTRIBUTE1（订单类型/流程名）解析接收日期匹配口径：
         --       采购支付/OEM/模具采购流程按库存接收日期(DELIVER)严格匹配并按期内入库量封顶；
         --       推广物料采购流程及其余订单类型维持暂收接收日期(RECEIVE)口径（现状）。
         L_DATE_BASIS := GET_RECEIPT_DATE_BASIS(R_INVOICES_H.ATTRIBUTE1);
         -- 11.46 V3.8：复用同一订单口径，DELIVER 口径取 RTR，RECEIVE 口径取 RTV。
         L_AUTO_RETURN_TRANSACTION_TYPE := GET_AUTO_RETURN_TRANSACTION_TYPE(L_DATE_BASIS);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '发票头订单类型=' || NVL(R_INVOICES_H.ATTRIBUTE1, '<空>') ||
                     '，接收日期匹配口径=' || L_DATE_BASIS ||
                     '，自动退货事务类型=' || L_AUTO_RETURN_TRANSACTION_TYPE,
            P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
            P_PACKAGE_NAME => G_PKG_NAME);

         -- 11.5 V2.0 2026-07-24 echizen_hua: 同票闭环合并预检。
         --      按 PO+ITEM 汇总 POS_EFFECTIVE + ERP_BILLED 是否 >= NEG_DECLARED；
         --      AMOUNT 负匹配 1046；不足/信息不完整 1045；失败整单不写接口。
         --      V2.4 2026-07-27：预检内部已把每个失败组的原因自治回写到对应负行，
         --      此处不再覆盖行消息，只取汇总消息回写头表。
         --      V4.1 2026-09-16：对公收款单不走 PO 匹配逻辑，跳过负数 PO 预检。
         IF NVL(R_INVOICES_H.ATTRIBUTE1, '#') NOT LIKE G_DOC_TYPE_REC_PREFIX || '%'
            AND NVL(R_INVOICES_H.INVOICE_NUM, '#') NOT LIKE 'AR%' THEN
            L_NEG_PRECHECK_ERROR_CODE := NULL;
            PRECHECK_NEGATIVE_PO_MATCH(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                       P_ORG_ID               => P_ORG_ID,
                                       P_VENDOR_ID            => L_VENDOR_ID,
                                       P_VENDOR_SITE_ID       => L_VENDOR_SITE_ID,
                                       P_CURRENCY_CODE        => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                                       P_RECEIVE_START_DATE   => R_INVOICES_H.RECEIVE_START_DATE,
                                       P_RECEIVE_END_DATE     => R_INVOICES_H.RECEIVE_END_DATE,
                                       P_DATE_BASIS           => L_DATE_BASIS,
                                       X_RETURN_STATUS        => X_RETURN_STATUS,
                                       X_RETURN_MSG           => X_RETURN_MSG,
                                       X_FAIL_LINE_ID         => L_NEG_PRECHECK_FAIL_LINE_ID,
                                       X_ERROR_CODE           => L_NEG_PRECHECK_ERROR_CODE);
            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := NVL(L_NEG_PRECHECK_ERROR_CODE, '1045');
               V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 1000);
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
               RAISE ERROR1_EXP;
            END IF;
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '发票单据类型为对公收款单（ATTRIBUTE1=' || NVL(R_INVOICES_H.ATTRIBUTE1, '<空>') ||
                        '，INVOICE_NUM=' || R_INVOICES_H.INVOICE_NUM || '），跳过负数 PO 预检',
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 12. 逐行生成 AP 发票行接口：读取行段值，再通过 FND_FLEX_EXT 生成 CCID。
         FOR R_INVOICES_L IN C_INVOICES_L(R_INVOICES_H.INVOICE_INTERFACE_ID) LOOP

            -- V1.5 2026-05-19 echizen_hua: PO 接收匹配路径分支判断
            -- 行上存在 PO_NUMBER 时按采购匹配行处理，PO_NUMBER 与可选 ITEM_CODE 走 PO 接收匹配；
            -- PO_NUMBER、ITEM_CODE、MATCH_QUANTITY 均为空且头上接收日期范围完整时，按接收日期范围匹配全部可开票接收记录，
            -- 一条 HEC 行可能展开为多条 AP 接口行（按命中 RCV_TRANSACTIONS 数量）；
            -- MATCH_QUANTITY 为空时匹配全部可开票接收记录，有正数时作为匹配数量上限；
            -- MATCH_QUANTITY 为负数时按冲减已开票接收数量处理，生成负数量/负金额 AP 接口行；
            -- ITEM_CODE 为空且 MATCH_QUANTITY 为空时，按 PO 号匹配接收日期范围内全部可开票接收记录；
            -- 采购匹配信息不完整或无可匹配接收时仅跳过当前 PO 行并打印日志，后续统一判断是否允许生成发票。
            -- V2.0：负数行已在 11.5 合并预检；正数失败仍可 skip，但若导致负向冲不满则 1047 整单失败；
            --       负行 VALID=0 或未冲满禁止 skip，AMOUNT 负匹配 1046。
            -- V4.1 2026-09-16 echizen_hua/liguanhua:
            -- 对公收款单（发票头 ATTRIBUTE1 为对公收款单或发票号以 AR 开头）强制不走 PO 匹配路径；
            -- 即使发票头上存在接收起止日期，也直接回落到 12.B 原有费用报销路径，避免误触发自动接收匹配与 1042 报错。
            IF NVL(R_INVOICES_H.ATTRIBUTE1, '#') NOT LIKE G_DOC_TYPE_REC_PREFIX || '%'
               AND NVL(R_INVOICES_H.INVOICE_NUM, '#') NOT LIKE 'AR%'
               AND (R_INVOICES_L.PO_NUMBER IS NOT NULL
                    OR (R_INVOICES_L.PO_NUMBER IS NULL AND R_INVOICES_L.ITEM_CODE IS NULL
                        AND R_INVOICES_L.MATCH_QUANTITY IS NULL
                        AND R_INVOICES_H.RECEIVE_START_DATE IS NOT NULL
                        AND R_INVOICES_H.RECEIVE_END_DATE IS NOT NULL)) THEN
               -- V1.6 2026-07-23: 仅拦截 MATCH_QUANTITY=0；负数走冲减路径，正数/空仍走原正向匹配。
               -- ITEM_CODE 为空时仍禁止传 MATCH_QUANTITY（含负数），避免无法按 SKU 定位冲减对象。
               IF R_INVOICES_L.MATCH_QUANTITY = 0
                  OR (R_INVOICES_L.ITEM_CODE IS NULL AND R_INVOICES_L.MATCH_QUANTITY IS NOT NULL) THEN
                  L_CURRENT_SKIP_MSG := SUBSTRB('PO 匹配信息不完整，行号=' ||
                                        R_INVOICES_L.LINE_NUMBER ||
                                        '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                        '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                        '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY, 1, 1000);
                  L_SKIPPED_PO_LINE_COUNT := L_SKIPPED_PO_LINE_COUNT + 1;
                  L_SKIPPED_PO_LINE_MSG := SUBSTRB(L_SKIPPED_PO_LINE_MSG || CASE
                                                  WHEN L_SKIPPED_PO_LINE_MSG IS NULL THEN NULL
                                                  ELSE '；'
                                               END || L_CURRENT_SKIP_MSG, 1, 4000);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_PACKAGE_NAME => G_PKG_NAME);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => L_CURRENT_SKIP_MSG);
                  CONTINUE;
               END IF;

               -- ===== 12.A PO 接收匹配路径 =====
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '行 ' || R_INVOICES_L.LINE_NUMBER ||
                           ' 走 PO 接收匹配路径，PO_NUMBER=' || NVL(R_INVOICES_L.PO_NUMBER, '未传') ||
                           '，ITEM_CODE=' || NVL(R_INVOICES_L.ITEM_CODE, '未传') ||
                           '，MATCH_QUANTITY=' || NVL(TO_CHAR(R_INVOICES_L.MATCH_QUANTITY), '未限制'),
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);

               -- 12.A.1 候选接收事务查询（不含可开票数量过滤）。
               --        V2.6：负数行先查 RETURN TO RECEIVING；若无退货候选，再 fallback 到旧 RECEIVE 冲减逻辑。
               --        V3.0：正数行若同票同 PO+物料存在负行（退货对组），先查退货并放开关闭态取源 RECEIVE，
               --              避免全收全退/CLOSED FOR RECEIVING 场景在 V2.7 毛接收之前就因候选为空 skip。
               L_NEG_USE_RETURN_MATCH := FALSE;
               L_AUTO_TXN_MODE := R_INVOICES_L.MATCH_QUANTITY IS NULL;
               L_AUTO_RETURN_START_IDX := 0;
               L_AUTO_RETURN_EXPECTED_COUNT := 0;
               L_AUTO_RETURN_SUCCESS_COUNT := 0;
               L_POS_RETURN_PAIR_CNT := 0;
               L_RECEIPT_LINES.DELETE;
               L_RETURN_LINES.DELETE;
               L_AUTO_RETURN_LINES.DELETE;
               L_POS_SOURCE_FILTERED.DELETE;

               -- 12.A.1.0 V3.0：正数退货对组判定必须在 GET_PO_RECEIPT_LINES 之前完成。
               IF NVL(R_INVOICES_L.MATCH_QUANTITY, 0) > 0 THEN
                  SELECT COUNT(*)
                    INTO L_POS_RETURN_PAIR_CNT
                    FROM CUX_REIMB_INVOICE_L NL
                   WHERE NL.INVOICE_INTERFACE_ID = R_INVOICES_H.INVOICE_INTERFACE_ID
                     AND NVL(NL.MATCH_QUANTITY, 0) < 0
                     AND NVL(NL.PO_NUMBER, '#') = NVL(R_INVOICES_L.PO_NUMBER, '#')
                     AND NVL(NL.ITEM_CODE, '#') = NVL(R_INVOICES_L.ITEM_CODE, '#');

                  IF L_POS_RETURN_PAIR_CNT > 0 THEN
                     GET_PO_RETURN_LINES(
                        P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
                        P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
                        P_VENDOR_ID          => L_VENDOR_ID,
                        P_VENDOR_SITE_ID     => L_VENDOR_SITE_ID,
                        P_ORG_ID             => P_ORG_ID,
                        P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                        P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
                        P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
                        X_RECEIPT_LINES      => L_RETURN_LINES,
                        X_RETURN_STATUS      => L_RETURN_GET_STATUS,
                        X_RETURN_MSG         => L_RETURN_GET_MSG);

                     IF L_RETURN_GET_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1041';
                        V_ERROR_MSG  := SUBSTRB('查询 PO 退货事务失败，行号=' ||
                                                R_INVOICES_L.LINE_NUMBER || '：' || L_RETURN_GET_MSG,
                                                1,
                                                1000);
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                     END IF;

                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '正数 PO 行进入同票退货对组模式，行号=' ||
                                 R_INVOICES_L.LINE_NUMBER ||
                                 '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                 '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                 '，同组负行数=' || L_POS_RETURN_PAIR_CNT ||
                                 '，退货候选数=' || L_RETURN_LINES.COUNT,
                        P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  END IF;
               END IF;

               IF NVL(R_INVOICES_L.MATCH_QUANTITY, 0) < 0 THEN
                  GET_PO_RETURN_LINES(
                     P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
                     P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
                     P_VENDOR_ID          => L_VENDOR_ID,
                     P_VENDOR_SITE_ID     => L_VENDOR_SITE_ID,
                     P_ORG_ID             => P_ORG_ID,
                     P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                     P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
                     P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
                     X_RECEIPT_LINES      => L_RETURN_LINES,
                     X_RETURN_STATUS      => L_RETURN_GET_STATUS,
                     X_RETURN_MSG         => L_RETURN_GET_MSG);

                  IF L_RETURN_GET_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1041';
                     V_ERROR_MSG  := SUBSTRB('查询 PO 退货事务失败，行号=' ||
                                             R_INVOICES_L.LINE_NUMBER || '：' || L_RETURN_GET_MSG,
                                             1,
                                             1000);
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
                  END IF;

                  IF L_RETURN_LINES.COUNT > 0 THEN
                     L_RECEIPT_LINES := L_RETURN_LINES;
                     L_NEG_USE_RETURN_MATCH := TRUE;
                  END IF;
               END IF;

               -- 12.A.1.03 V3.8：自动模式先取得本期间期望 RTR/RTV 明细，作为关闭发运行的定向白名单。
               --                  后续正向查询只允许相同 PO_LINE_LOCATION_ID 突破 CLOSED/CLOSED FOR INVOICE；
               --                  退货明细仍在正向候选之后追加，保持接口行固定先正后负。
               IF L_AUTO_TXN_MODE THEN
                  GET_AUTO_RETURN_LINES(
                     P_RETURN_TRANSACTION_TYPE => L_AUTO_RETURN_TRANSACTION_TYPE,
                     P_PO_NUMBER                => R_INVOICES_L.PO_NUMBER,
                     P_ITEM_CODE                => R_INVOICES_L.ITEM_CODE,
                     P_VENDOR_ID                => L_VENDOR_ID,
                     P_VENDOR_SITE_ID           => L_VENDOR_SITE_ID,
                     P_ORG_ID                   => P_ORG_ID,
                     P_CURRENCY_CODE            => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                     P_RECEIVE_START_DATE       => R_INVOICES_H.RECEIVE_START_DATE,
                     P_RECEIVE_END_DATE         => R_INVOICES_H.RECEIVE_END_DATE,
                     X_RECEIPT_LINES            => L_AUTO_RETURN_LINES,
                     X_RETURN_STATUS            => L_RETURN_GET_STATUS,
                     X_RETURN_MSG               => L_RETURN_GET_MSG);

                  IF L_RETURN_GET_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1041';
                     V_ERROR_MSG  := SUBSTRB('查询自动展开退货明细失败，TRANSACTION_TYPE=' ||
                                             L_AUTO_RETURN_TRANSACTION_TYPE || '，行号=' ||
                                             R_INVOICES_L.LINE_NUMBER || '：' || L_RETURN_GET_MSG,
                                             1,
                                             1000);
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
                  END IF;
               END IF;

               IF L_RECEIPT_LINES.COUNT = 0 THEN
                  -- V2.5：仅负数冲减行允许匹配业务确认已关闭的 PO/发运行；
                  -- V3.0：同票退货对组正数同样放开关闭态，否则全退/CLOSED FOR RECEIVING 无法取到源 RECEIVE。
                  --       普通正数仍排除关闭状态，避免关闭发运行继续产生无关正向开票。
                  GET_PO_RECEIPT_LINES(
                     P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
                     P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
                     P_VENDOR_ID          => L_VENDOR_ID,
                     P_VENDOR_SITE_ID     => L_VENDOR_SITE_ID,
                     P_ORG_ID             => P_ORG_ID,
                     P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                     P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
                     P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
                     P_ALLOW_CLOSED_FOR_NEG => CASE
                                                  WHEN NVL(R_INVOICES_L.MATCH_QUANTITY, 0) < 0 THEN 'Y'
                                                  -- V3.0：仅当同组负行且已查到退货候选时，正数才放开关闭态
                                                  WHEN NVL(R_INVOICES_L.MATCH_QUANTITY, 0) > 0
                                                       AND L_POS_RETURN_PAIR_CNT > 0
                                                       AND L_RETURN_LINES.COUNT > 0 THEN 'Y'
                                                  ELSE 'N'
                                               END,
                     P_AUTO_RETURN_TRANSACTION_TYPE => CASE
                                                          WHEN L_AUTO_TXN_MODE
                                                               AND L_AUTO_RETURN_LINES.COUNT > 0 THEN L_AUTO_RETURN_TRANSACTION_TYPE
                                                          ELSE NULL
                                                       END,
                     P_DATE_BASIS         => L_DATE_BASIS,
                     X_RECEIPT_LINES      => L_RECEIPT_LINES,
                     X_RETURN_STATUS      => X_RETURN_STATUS,
                     X_RETURN_MSG         => X_RETURN_MSG);
               ELSE
                  X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
                  X_RETURN_MSG    := NULL;
               END IF;

               -- 1041：PO 接收事务查询执行失败
               IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1041';
                  V_ERROR_MSG  := SUBSTRB('查询 PO 接收事务失败，行号=' ||
                                  R_INVOICES_L.LINE_NUMBER || '：' || X_RETURN_MSG, 1, 1000);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
               END IF;

               -- 12.A.1.04 V3.6/V3.8：正向候选完成后，将预先取得的期望退货逐笔追加到集合尾部，
               --                       保证固定先正后负且不按源 RECEIVE 汇总。
               IF L_AUTO_TXN_MODE THEN
                  L_AUTO_RETURN_START_IDX := L_RECEIPT_LINES.COUNT + 1;
                  L_AUTO_RETURN_EXPECTED_COUNT := L_AUTO_RETURN_LINES.COUNT;
                  IF L_AUTO_RETURN_LINES.COUNT > 0 THEN
                     FOR J IN 1 .. L_AUTO_RETURN_LINES.COUNT LOOP
                        L_RECEIPT_LINES(L_RECEIPT_LINES.COUNT + 1) := L_AUTO_RETURN_LINES(J);
                     END LOOP;
                  END IF;

                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '自动事务模式候选完成，行号=' ||
                              R_INVOICES_L.LINE_NUMBER ||
                              '，PO_NUMBER=' || NVL(R_INVOICES_L.PO_NUMBER, '<全量>') ||
                              '，ITEM_CODE=' || NVL(R_INVOICES_L.ITEM_CODE, '<全量>') ||
                              '，DATE_BASIS=' || L_DATE_BASIS ||
                              '，正向事务数=' || (L_AUTO_RETURN_START_IDX - 1) ||
                              '，退货事务类型=' || L_AUTO_RETURN_TRANSACTION_TYPE ||
                              '，退货事务数=' || L_AUTO_RETURN_EXPECTED_COUNT ||
                              '，处理顺序=先正后负',
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
               END IF;

               -- 12.A.1.05 V3.0：退货对组正数需要用到退货 SOURCE 指向的 RECEIVE/MATCH（可能已关闭），
               --                 同时不能因为放开关闭态而误吃无关的已关闭历史接收。
               -- 12.A.1.05 V3.1 2026-07-31 echizen_hua：由"只保留源 RECEIVE"改为"源 RECEIVE 优先 + 严格候选兜底"。
               --                 原实现把整组正数行的候选硬替换成源 RECEIVE 集合，导致同 PO+物料下的
               --                 每一个正数行都只能匹配这一条源事务；源事务数量被前几行预占耗尽后，
               --                 其余正数行候选归零并回写"候选接收事务均已全部开票或无可开票数量金额"，
               --                 即使发运行上另有大量未开票 RECEIVE 也开不出来
               --                 （如 BG260702872 / PO 26043000050 / XCD7908501SM，少匹配 31920）。
               --                 修正口径：源 RECEIVE 排在候选前部保证退货对组毛开优先命中，
               --                 其后追加严格口径（不放开关闭态）候选，供超出对组数量的部分正常开票。
               IF NVL(R_INVOICES_L.MATCH_QUANTITY, 0) > 0
                  AND L_POS_RETURN_PAIR_CNT > 0
                  AND L_RETURN_LINES.COUNT > 0
                  AND L_RECEIPT_LINES.COUNT > 0 THEN
                  L_POS_SOURCE_FILTERED.DELETE;
                  L_POS_STRICT_LINES.DELETE;
                  L_POS_STRICT_RT_MAP.DELETE;
                  L_POS_FILTER_IDX := 0;

                  -- 12.A.1.05.1 V3.1：先取严格口径候选（排除关闭 PO/发运行），作为源 RECEIVE 之后的兜底白名单。
                  --              这里复用与普通正数行完全相同的过滤口径，保证兜底部分不会突破 V2.5 的
                  --              "正向不匹配已关闭 PO/发运行"约束。
                  GET_PO_RECEIPT_LINES(
                     P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
                     P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
                     P_VENDOR_ID          => L_VENDOR_ID,
                     P_VENDOR_SITE_ID     => L_VENDOR_SITE_ID,
                     P_ORG_ID             => P_ORG_ID,
                     P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                     P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
                     P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
                     P_ALLOW_CLOSED_FOR_NEG => 'N',
                     P_DATE_BASIS         => L_DATE_BASIS,
                     X_RECEIPT_LINES      => L_POS_STRICT_LINES,
                     X_RETURN_STATUS      => L_POS_STRICT_STATUS,
                     X_RETURN_MSG         => L_POS_STRICT_MSG);

                  IF L_POS_STRICT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1041';
                     V_ERROR_MSG  := SUBSTRB('查询退货对组正数严格候选失败，行号=' ||
                                             R_INVOICES_L.LINE_NUMBER || '：' || L_POS_STRICT_MSG,
                                             1,
                                             1000);
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
                  END IF;

                  FOR I IN 1 .. L_POS_STRICT_LINES.COUNT LOOP
                     L_POS_STRICT_RT_MAP(TO_CHAR(L_POS_STRICT_LINES(I).RCV_TRANSACTION_ID)) := 1;
                  END LOOP;

                  -- 12.A.1.05.2 V3.1：第一轮只放退货源 RECEIVE/MATCH，保证退货对组毛接收优先被匹配。
                  FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
                     L_POS_KEEP_SOURCE := FALSE;
                     FOR J IN 1 .. L_RETURN_LINES.COUNT LOOP
                        IF L_RETURN_LINES(J).SOURCE_RCV_TRANSACTION_ID =
                           L_RECEIPT_LINES(I).RCV_TRANSACTION_ID THEN
                           L_POS_KEEP_SOURCE := TRUE;
                           EXIT;
                        END IF;
                     END LOOP;
                     IF L_POS_KEEP_SOURCE THEN
                        L_POS_FILTER_IDX := L_POS_FILTER_IDX + 1;
                        L_POS_SOURCE_FILTERED(L_POS_FILTER_IDX) := L_RECEIPT_LINES(I);
                     END IF;
                  END LOOP;
                  L_POS_SOURCE_CNT := L_POS_FILTER_IDX;

                  -- 12.A.1.05.3 V3.1：第二轮追加非源候选，但只保留严格口径也命中的 RT，
                  --              过滤掉仅因放开关闭态才出现的无关已关闭接收（保持 V3.0 的防误吃目的）。
                  FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
                     L_POS_KEEP_SOURCE := FALSE;
                     FOR J IN 1 .. L_RETURN_LINES.COUNT LOOP
                        IF L_RETURN_LINES(J).SOURCE_RCV_TRANSACTION_ID =
                           L_RECEIPT_LINES(I).RCV_TRANSACTION_ID THEN
                           L_POS_KEEP_SOURCE := TRUE;
                           EXIT;
                        END IF;
                     END LOOP;
                     IF NOT L_POS_KEEP_SOURCE
                        AND L_POS_STRICT_RT_MAP.EXISTS(
                               TO_CHAR(L_RECEIPT_LINES(I).RCV_TRANSACTION_ID)) THEN
                        L_POS_FILTER_IDX := L_POS_FILTER_IDX + 1;
                        L_POS_SOURCE_FILTERED(L_POS_FILTER_IDX) := L_RECEIPT_LINES(I);
                     END IF;
                  END LOOP;

                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '退货对组正数源 RECEIVE 优先重排，行号=' ||
                              R_INVOICES_L.LINE_NUMBER ||
                              '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                              '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                              '，重排前候选=' || L_RECEIPT_LINES.COUNT ||
                              '，重排后候选=' || L_POS_SOURCE_FILTERED.COUNT ||
                              '，其中退货源=' || NVL(L_POS_SOURCE_CNT, 0) ||
                              '，严格候选=' || L_POS_STRICT_LINES.COUNT ||
                              '，退货候选=' || L_RETURN_LINES.COUNT,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);

                  -- 12.A.1.05.4 重排结果非空才替换；为空时保留原候选，避免误杀后无路可走。
                  IF L_POS_SOURCE_FILTERED.COUNT > 0 THEN
                     L_RECEIPT_LINES := L_POS_SOURCE_FILTERED;
                  END IF;
               END IF;

               -- 12.A.1.1 未找到候选接收事务：
               --         正数路径仍可 skip，其它行可继续；
               --         V2.1 负向禁止 skip，否则正行已写接口时会半成功，整单 1047。
               IF L_RECEIPT_LINES.COUNT = 0 THEN
                  -- V2.3 2026-07-27 echizen_hua: 追加只读诊断，定位是哪个匹配条件把候选滤空
                  -- （供应商地点/供应商/币种/接收日期/关闭状态），便于业务直接看行上消息排查。
                  DIAGNOSE_PO_MATCH_MISS(
                     P_PO_NUMBER          => R_INVOICES_L.PO_NUMBER,
                     P_ITEM_CODE          => R_INVOICES_L.ITEM_CODE,
                     P_VENDOR_ID          => L_VENDOR_ID,
                     P_VENDOR_SITE_ID     => L_VENDOR_SITE_ID,
                     P_ORG_ID             => P_ORG_ID,
                     P_CURRENCY_CODE      => R_INVOICES_H.ENTERED_CURRENCY_CODE,
                     P_RECEIVE_START_DATE => R_INVOICES_H.RECEIVE_START_DATE,
                     P_RECEIVE_END_DATE   => R_INVOICES_H.RECEIVE_END_DATE,
                     P_DATE_BASIS         => L_DATE_BASIS,
                     X_DIAG_MSG           => L_PO_MATCH_DIAG_MSG);

                  L_CURRENT_SKIP_MSG := SUBSTRB('未匹配到可开票接收事务，行号=' ||
                                        R_INVOICES_L.LINE_NUMBER ||
                                        '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                        '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                        '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY ||
                                        '，接收日期范围=' ||
                                        TO_CHAR(R_INVOICES_H.RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                                        '~' ||
                                        TO_CHAR(R_INVOICES_H.RECEIVE_END_DATE, 'YYYY-MM-DD') ||
                                        CASE
                                           WHEN L_PO_MATCH_DIAG_MSG IS NULL THEN NULL
                                           ELSE '，' || L_PO_MATCH_DIAG_MSG
                                        END, 1, 1000);
                  IF NVL(R_INVOICES_L.MATCH_QUANTITY, 0) < 0 THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1047';
                     V_ERROR_MSG  := SUBSTRB(
                                        CASE
                                           WHEN L_NEG_USE_RETURN_MATCH THEN
                                            '负数 PO 匹配实处理未完整绑定退货 RT：' || L_CURRENT_SKIP_MSG ||
                                            '。检测到 RETURN TO RECEIVING 候选时，负数行必须直接绑定退货 RT；' ||
                                            '退货数量不足，禁止 fallback 到旧冲减逻辑。'
                                           ELSE
                                            '负数 PO 匹配实处理未完整冲减：' || L_CURRENT_SKIP_MSG ||
                                            '。负向禁止跳过；请检查接收日期、历史已开票或其它匹配条件。'
                                        END,
                                        1,
                                        1000);
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG,
                                                          P_PACKAGE_NAME => G_PKG_NAME);
                     RAISE ERROR1_EXP;
                  END IF;
                  L_SKIPPED_PO_LINE_COUNT := L_SKIPPED_PO_LINE_COUNT + 1;
                  L_SKIPPED_PO_LINE_MSG := SUBSTRB(L_SKIPPED_PO_LINE_MSG || CASE
                                                  WHEN L_SKIPPED_PO_LINE_MSG IS NULL THEN NULL
                                                  ELSE '；'
                                               END || L_CURRENT_SKIP_MSG, 1, 4000);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_PACKAGE_NAME => G_PKG_NAME);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => L_CURRENT_SKIP_MSG);
                  CONTINUE;
               END IF;

               -- 12.A.2 遍历候选事务，按 MATCHING_BASIS 分支算 QTY/UNIT_PRICE/AMOUNT。
               --        正数：可开票数量/金额 <= 0 的事务跳过；
               --        负数：已开票数量/金额 <= 0 的事务跳过，生成负数量/负金额冲减行；
               --        MATCH_QUANTITY 为空时不设置剩余数量上限，匹配全部可开票接收事务。
               L_VALID_RT_COUNT := 0;
               L_IS_NEGATIVE_MATCH := NVL(R_INVOICES_L.MATCH_QUANTITY, 0) < 0;
               L_REMAIN_MATCH_QTY := CASE
                                        WHEN R_INVOICES_L.MATCH_QUANTITY > 0 THEN R_INVOICES_L.MATCH_QUANTITY
                                        WHEN R_INVOICES_L.MATCH_QUANTITY < 0 THEN R_INVOICES_L.MATCH_QUANTITY
                                        ELSE NULL
                                      END;
               FOR I IN 1 .. L_RECEIPT_LINES.COUNT LOOP
                  -- 12.A.2.0.0 V3.6/V3.8：自动模式按当前事务切换方向；集合已保证所有正向事务在退货事务之前。
                  IF L_AUTO_TXN_MODE THEN
                     L_IS_NEGATIVE_MATCH := I >= L_AUTO_RETURN_START_IDX
                                            AND L_AUTO_RETURN_EXPECTED_COUNT > 0;
                     L_NEG_USE_RETURN_MATCH := L_IS_NEGATIVE_MATCH;
                     L_REMAIN_MATCH_QTY := NULL;

                     IF L_IS_NEGATIVE_MATCH
                        AND L_RECEIPT_LINES(I).TRANSACTION_TYPE <> L_AUTO_RETURN_TRANSACTION_TYPE THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1047';
                        V_ERROR_MSG  := SUBSTRB('自动模式负向候选不是期望退货类型，行号=' ||
                                                R_INVOICES_L.LINE_NUMBER ||
                                                '，EXPECTED_TYPE=' || L_AUTO_RETURN_TRANSACTION_TYPE ||
                                                '，RT_ID=' || L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                                '，TRANSACTION_TYPE=' || L_RECEIPT_LINES(I).TRANSACTION_TYPE,
                                                1,
                                                1000);
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                     END IF;

                     IF L_IS_NEGATIVE_MATCH
                        AND L_RECEIPT_LINES(I).SOURCE_RCV_TRANSACTION_ID IS NULL THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1047';
                        V_ERROR_MSG  := SUBSTRB('自动模式无法解析退货事务的源 RECEIVE/MATCH，行号=' ||
                                                R_INVOICES_L.LINE_NUMBER ||
                                                '，TRANSACTION_TYPE=' || L_AUTO_RETURN_TRANSACTION_TYPE ||
                                                '，RETURN_RT_ID=' || L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                                1,
                                                1000);
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                     END IF;
                  END IF;

                  -- 12.A.2.0 当前 HEC 行匹配数量已用完时，停止继续匹配后续接收事务。
                  --          正数：剩余 <= 0 结束；负数：剩余 >= 0 结束。
                  IF L_REMAIN_MATCH_QTY IS NOT NULL
                     AND ((NOT L_IS_NEGATIVE_MATCH AND L_REMAIN_MATCH_QTY <= 0)
                          OR (L_IS_NEGATIVE_MATCH AND L_REMAIN_MATCH_QTY >= 0)) THEN
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                         P_MSG => 'HEC PO 行匹配数量已用完，停止继续匹配接收事务，行号=' ||
                                  R_INVOICES_L.LINE_NUMBER ||
                                  '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                  '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                  '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY ||
                                  '，方向=' || CASE
                                                 WHEN L_IS_NEGATIVE_MATCH AND L_NEG_USE_RETURN_MATCH THEN '绑定退货RT'
                                                 WHEN L_IS_NEGATIVE_MATCH THEN '冲减已开票'
                                                 ELSE '占用可开票'
                                              END,
                         P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                         P_PACKAGE_NAME => G_PKG_NAME);
                      EXIT;
                   END IF;

                  -- 12.A.2.1 数量来源分两条路径：
                  --         12.A.2.1.1 退货 RT 绑定模式：直接使用实际 RTR/RTV 数量，不走已开票冲减口径。
                  --         12.A.2.1.2 其它模式：保留标准 API 的可开票/已开票数量。
                  L_RETURN_QTY_NET := NULL;
                  L_POS_USE_RETURN_GROSS := FALSE;
                  IF L_IS_NEGATIVE_MATCH AND L_NEG_USE_RETURN_MATCH THEN
                     L_QTY_INVOICED := NULL;
                     L_BILLED_QTY   := NULL;
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '负数 PO 行进入退货 RT 绑定模式，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，TRANSACTION_TYPE=' || L_RECEIPT_LINES(I).TRANSACTION_TYPE ||
                                 '，RETURN_QTY=' || NVL(L_RECEIPT_LINES(I).QUANTITY, 0),
                        P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  ELSE
                     GET_RCV_INVOICE_QTY(
                        P_ORG_ID                => P_ORG_ID,
                        P_RCV_TRANSACTION_ID    => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                        P_RECEIPT_REQUIRED_FLAG => L_RECEIPT_LINES(I).RECEIPT_REQUIRED_FLAG,
                        X_QTY_INVOICED          => L_QTY_INVOICED,
                        X_BILLED_TXN_QTY        => L_BILLED_QTY,
                        X_GROSS_QTY_INVOICED    => L_GROSS_QTY_INVOICED);

                     -- 12.A.2.1.3 V3.5：正数 QUANTITY 行统一按毛接收可开票匹配（接收 + 纠正 - 已开票），
                     --             不再扣减退货。业务口径：退货由后续负数/红字单据回收，
                     --             不在正数匹配时净额扣减。V2.7 同票退货对组的毛接收特例与本口径一致，
                     --             其独立数量分支取消，仅保留对组标记用于日志追溯。
                     IF NOT L_IS_NEGATIVE_MATCH THEN
                        -- 12.A.2.1.3.1 对组标记：当前 RECEIVE 是否为同票负数行绑定的退货源，仅用于日志追溯。
                        IF L_RETURN_LINES.COUNT > 0 THEN
                           FOR J IN 1 .. L_RETURN_LINES.COUNT LOOP
                              IF L_RETURN_LINES(J).SOURCE_RCV_TRANSACTION_ID =
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID THEN
                                 L_POS_USE_RETURN_GROSS := TRUE;
                                 EXIT;
                              END IF;
                           END LOOP;
                        END IF;

                        -- 12.A.2.1.3.2 毛接收可开票 = (接收 + 纠正) - 已开票；已开票仍扣减，防跨发票重复开票。
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '正数 PO 行按毛接收可开票匹配(V3.5)，RT_ID=' ||
                                    L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，标准净可开票=' || NVL(L_QTY_INVOICED, 0) ||
                                    '，毛接收可开票=' || NVL(L_GROSS_QTY_INVOICED, 0) ||
                                    '，已开票数量=' || NVL(L_BILLED_QTY, 0) ||
                                    '，同票退货对组=' || CASE WHEN L_POS_USE_RETURN_GROSS THEN 'Y' ELSE 'N' END,
                           P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                           P_PACKAGE_NAME => G_PKG_NAME);
                        L_QTY_INVOICED := GREATEST(NVL(L_GROSS_QTY_INVOICED, 0), 0);
                     END IF;
                  END IF;

                  -- 12.A.2.1.4 V3.2：库存接收日期口径下，候选可匹配数量严格按期内入库数量封顶；
                  --             跨期分发的接收只匹配期内 DELIVER 部分；退货绑定模式与 RECEIVE 口径不受影响。
                  IF L_DATE_BASIS = G_DATE_BASIS_DELIVER
                     AND L_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE IS NOT NULL
                     AND L_QTY_INVOICED IS NOT NULL THEN
                     L_QTY_INVOICED := LEAST(L_QTY_INVOICED, L_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE);
                  END IF;

                  -- 12.A.2.2 按 MATCHING_BASIS 分支：AMOUNT 用接收净金额，QUANTITY 用数量 × 单价
                  IF L_RECEIPT_LINES(I).MATCHING_BASIS = 'AMOUNT' THEN
                     -- AMOUNT 匹配：
                     --   正数 = 接收金额 - 已开票金额；
                     --   负数 = -已开票金额（冲减），再按剩余 MATCH 绝对值截断。
                     IF L_IS_NEGATIVE_MATCH THEN
                        -- V2.0：AMOUNT 匹配基暂不支持负匹配，整单失败 1046
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1046';
                        V_ERROR_MSG  := SUBSTRB(
                                          'AMOUNT 匹配基暂不支持负匹配，行号=' ||
                                          R_INVOICES_L.LINE_NUMBER ||
                                          '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                          '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                          '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY ||
                                          '，RT_ID=' || L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                          1,
                                          1000);
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                     ELSE
                        -- V3.2：库存接收日期口径要求严格按入库数量匹配；AMOUNT 基无数量维度，
                        --       无法确定期内入库对应金额，跳过该候选并留痕（RECEIVE 口径行为不变）。
                        IF L_DATE_BASIS = G_DATE_BASIS_DELIVER THEN
                           CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                              P_MSG => '库存接收日期口径跳过 AMOUNT 匹配基候选，行号='
                                       || R_INVOICES_L.LINE_NUMBER ||
                                       '，RT_ID=' || L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                              P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                              P_PACKAGE_NAME => G_PKG_NAME);
                           CONTINUE;
                        END IF;
                        L_AMOUNT_OUT := ROUND(
                                          NVL(L_RECEIPT_LINES(I).RT_AMOUNT, 0)
                                          - NVL(L_RECEIPT_LINES(I).RT_AMOUNT_BILLED, 0),
                                          L_CCY_PRECISION);
                        IF L_AMOUNT_OUT <= 0 THEN
                           CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                              P_MSG => '跳过 AMOUNT 已全部开票事务，RT_ID=' ||
                                       L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                       '，可开票金额=' || L_AMOUNT_OUT,
                              P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                              P_PACKAGE_NAME => G_PKG_NAME);
                           CONTINUE;
                        END IF;
                     END IF;
                     L_QTY_INVOICED_OUT := NULL;
                     L_UNIT_PRICE_OUT   := NULL;
                  ELSE
                     -- QUANTITY 匹配：
                     --   正数：MATCH_QUANTITY 为空匹配全部可开票；有值按剩余正数截断；
                     --   负数：按已开票数量冲减，MATCH_QUANTITY 为负上限，输出负数量/负金额。
                     IF L_IS_NEGATIVE_MATCH THEN
                        IF L_NEG_USE_RETURN_MATCH THEN
                           L_OCC_NEG_QTY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_PO_RCV_OCCUPIED_QTY(
                                              P_RCV_TRANSACTION_ID => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                                              P_DIRECTION_FLAG     => 'N');
                           L_RETURN_QTY_NET := GREATEST(NVL(L_RECEIPT_LINES(I).QUANTITY, 0) - L_OCC_NEG_QTY,
                                                        0);
                           IF L_RETURN_QTY_NET <= 0 THEN
                              CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                                 P_MSG => '跳过退货 RT 可绑定数量为 0 的事务，RT_ID=' ||
                                          L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                          '，TRANSACTION_TYPE=' || L_RECEIPT_LINES(I).TRANSACTION_TYPE ||
                                          '，RETURN_QTY=' || NVL(L_RECEIPT_LINES(I).QUANTITY, 0) ||
                                          '，OCC_NEG_QTY=' || L_OCC_NEG_QTY,
                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                 P_PACKAGE_NAME => G_PKG_NAME);
                              CONTINUE;
                           END IF;
                           -- 12.A.2.2.1.1 V2.8：预占工具内部会再次按 RT 统计同向占用。
                           --               退货 RT 绑定模式这里传原始退货数量，避免先扣占用后工具再扣一次，
                           --               造成同票多负数行误判 RETURN TO RECEIVING 数量不足。
                           L_ERP_MATCH_AVAILABLE_QTY := -1 * NVL(L_RECEIPT_LINES(I).QUANTITY, 0);
                           L_MATCH_QTY_OUT := CASE
                                                 WHEN L_REMAIN_MATCH_QTY IS NULL THEN -1 * L_RETURN_QTY_NET
                                                 ELSE -1 * LEAST(L_RETURN_QTY_NET, ABS(L_REMAIN_MATCH_QTY))
                                              END;
                           IF NVL(L_MATCH_QTY_OUT, 0) >= 0 THEN
                              CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                                 P_MSG => '跳过退货 RT 冲减匹配数量为 0 的事务，RT_ID=' ||
                                          L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                          '，RETURN_QTY_NET=' || L_RETURN_QTY_NET ||
                                          '，剩余 MATCH_QUANTITY=' || L_REMAIN_MATCH_QTY,
                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                 P_PACKAGE_NAME => G_PKG_NAME);
                              CONTINUE;
                           END IF;
                        ELSE
                           -- V2.0：有效已开票 = ERP.BILLED + 本票同 RT 已成功正匹配拟开量
                           L_SESSION_KEY := TO_CHAR(L_RECEIPT_LINES(I).RCV_TRANSACTION_ID);
                           IF L_SESSION_DELTA.EXISTS(L_SESSION_KEY) THEN
                              L_SESSION_POS_QTY := NVL(L_SESSION_DELTA(L_SESSION_KEY), 0);
                           ELSE
                              L_SESSION_POS_QTY := 0;
                           END IF;
                           L_EFFECTIVE_BILLED_QTY := NVL(L_BILLED_QTY, 0) + L_SESSION_POS_QTY;
                           -- V3.2：DELIVER 口径下负向冲减上限同样受期内入库量严格约束。
                           IF L_DATE_BASIS = G_DATE_BASIS_DELIVER
                              AND L_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE IS NOT NULL THEN
                              L_EFFECTIVE_BILLED_QTY := LEAST(L_EFFECTIVE_BILLED_QTY,
                                                              L_RECEIPT_LINES(I).DELIVERED_QTY_IN_RANGE);
                           END IF;
                           IF NVL(L_EFFECTIVE_BILLED_QTY, 0) <= 0 THEN
                              CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                                 P_MSG => '跳过 QTY 无可冲减已开票事务，RT_ID=' ||
                                          L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                          '，BILLED_QTY=' || L_BILLED_QTY ||
                                          '，SESSION_POS_QTY=' || L_SESSION_POS_QTY ||
                                          '，EFFECTIVE_BILLED=' || L_EFFECTIVE_BILLED_QTY,
                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                 P_PACKAGE_NAME => G_PKG_NAME);
                              CONTINUE;
                           END IF;
                           -- 可冲减量取负号，与 MATCH_QUANTITY 同向；预占传入有效可用量
                           L_ERP_MATCH_AVAILABLE_QTY := -1 * L_EFFECTIVE_BILLED_QTY;
                           L_MATCH_QTY_OUT := GREATEST(L_ERP_MATCH_AVAILABLE_QTY, L_REMAIN_MATCH_QTY);
                           IF NVL(L_MATCH_QTY_OUT, 0) >= 0 THEN
                              CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                                 P_MSG => '跳过 QTY 冲减匹配数量为 0 的事务，RT_ID=' ||
                                          L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                          '，BILLED_QTY=' || L_BILLED_QTY ||
                                          '，剩余 MATCH_QUANTITY=' || L_REMAIN_MATCH_QTY,
                                 P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                 P_PACKAGE_NAME => G_PKG_NAME);
                              CONTINUE;
                           END IF;
                        END IF;
                     ELSE
                        IF NVL(L_QTY_INVOICED, 0) <= 0 THEN
                           CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                              P_MSG => '跳过 QTY 已全部开票事务，RT_ID=' ||
                                       L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                       '，QTY_INVOICED=' || L_QTY_INVOICED,
                              P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                              P_PACKAGE_NAME => G_PKG_NAME);
                           CONTINUE;
                        END IF;
                        L_ERP_MATCH_AVAILABLE_QTY := L_QTY_INVOICED;
                        L_MATCH_QTY_OUT := CASE
                                              WHEN L_REMAIN_MATCH_QTY IS NULL THEN L_QTY_INVOICED
                                              ELSE LEAST(L_QTY_INVOICED, L_REMAIN_MATCH_QTY)
                                           END;
                        IF NVL(L_MATCH_QTY_OUT, 0) <= 0 THEN
                           CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                              P_MSG => '跳过 QTY 匹配数量为 0 的事务，RT_ID=' ||
                                       L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                       '，QTY_INVOICED=' || L_QTY_INVOICED ||
                                       '，剩余 MATCH_QUANTITY=' || L_REMAIN_MATCH_QTY,
                              P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                              P_PACKAGE_NAME => G_PKG_NAME);
                           CONTINUE;
                        END IF;
                     END IF;

                     -- 12.A.2.2.1 QUANTITY 匹配写接口行前，先按接收事务预占（正=可开票，负=可冲减）。
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY(
                        P_REQUEST_ID           => P_LOCK_REQUEST_ID,
                        P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                        P_INVOICE_LINE_ID      => R_INVOICES_L.INVOICE_LINE_ID,
                        P_INVOICE_NUM          => R_INVOICES_H.INVOICE_NUM,
                        P_SOURCE_ID            => R_INVOICES_H.EMS_INVOICE_ID,
                        P_SOURCE_LINE_ID       => R_INVOICES_L.INVOICE_LINE_ID,
                        P_RCV_TRANSACTION_ID   => L_RECEIPT_LINES(I).RCV_TRANSACTION_ID,
                        P_PO_HEADER_ID         => L_RECEIPT_LINES(I).PO_HEADER_ID,
                        P_PO_LINE_ID           => L_RECEIPT_LINES(I).PO_LINE_ID,
                        P_PO_LINE_LOCATION_ID  => L_RECEIPT_LINES(I).PO_LINE_LOCATION_ID,
                        P_PO_DISTRIBUTION_ID   => NULL,
                        P_ORG_ID               => P_ORG_ID,
                        P_VENDOR_ID            => L_VENDOR_ID,
                        P_MATCHING_BASIS       => L_RECEIPT_LINES(I).MATCHING_BASIS,
                        P_ERP_AVAILABLE_QTY    => L_ERP_MATCH_AVAILABLE_QTY,
                        P_EXPECT_MATCH_QTY     => L_MATCH_QTY_OUT,
                        P_UNIT_PRICE           => L_RECEIPT_LINES(I).UNIT_PRICE,
                        X_MATCH_QTY_ID         => L_RCV_MATCH_QTY_ID,
                        X_AVAILABLE_QTY        => L_RCV_MATCH_AVAILABLE_QTY,
                        X_RESERVED_QTY         => L_RCV_MATCH_RESERVED_QTY,
                        X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
                        X_RETURN_MSG           => L_RCV_MATCH_MSG);

                     IF L_RCV_MATCH_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1043';
                        V_ERROR_MSG  := SUBSTRB('PO 接收数量预占失败，行号=' ||
                                                R_INVOICES_L.LINE_NUMBER ||
                                                '，RT_ID=' ||
                                                L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                                '，错误：' || L_RCV_MATCH_MSG,
                                                1,
                                                1000);
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                     END IF;

                     IF (L_IS_NEGATIVE_MATCH AND NVL(L_RCV_MATCH_RESERVED_QTY, 0) >= 0)
                        OR ((NOT L_IS_NEGATIVE_MATCH) AND NVL(L_RCV_MATCH_RESERVED_QTY, 0) <= 0) THEN
                        CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                           P_MSG => '跳过 QTY 预占后无剩余数量的事务，RT_ID=' ||
                                    L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                    '，标准可用数量=' || L_ERP_MATCH_AVAILABLE_QTY ||
                                    '，预占后可用数量=' || L_RCV_MATCH_AVAILABLE_QTY ||
                                    '，期望匹配数量=' || L_MATCH_QTY_OUT ||
                                    '，方向=' || CASE
                                                   WHEN L_IS_NEGATIVE_MATCH AND L_NEG_USE_RETURN_MATCH THEN '绑定退货RT'
                                                   WHEN L_IS_NEGATIVE_MATCH THEN '冲减已开票'
                                                   ELSE '占用可开票'
                                                END ||
                                    '，说明=' || L_RCV_MATCH_MSG,
                           P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                           P_PACKAGE_NAME => G_PKG_NAME);
                        CONTINUE;
                     END IF;

                     L_QTY_INVOICED_OUT := L_RCV_MATCH_RESERVED_QTY;
                     L_UNIT_PRICE_OUT   := L_RECEIPT_LINES(I).UNIT_PRICE;
                     L_AMOUNT_OUT       := ROUND(L_QTY_INVOICED_OUT * L_RECEIPT_LINES(I).UNIT_PRICE,
                                                 L_CCY_PRECISION);
                     -- V2.0：会话拟开账本仅用于 RECEIVE 冲减模式；退货 RT 绑定模式直接按退货事务预占。
                     IF NOT (L_IS_NEGATIVE_MATCH AND L_NEG_USE_RETURN_MATCH) THEN
                        L_SESSION_KEY := TO_CHAR(L_RECEIPT_LINES(I).RCV_TRANSACTION_ID);
                        IF L_SESSION_DELTA.EXISTS(L_SESSION_KEY) THEN
                           L_SESSION_DELTA(L_SESSION_KEY) := NVL(L_SESSION_DELTA(L_SESSION_KEY), 0) +
                                                             L_QTY_INVOICED_OUT;
                        ELSE
                           L_SESSION_DELTA(L_SESSION_KEY) := L_QTY_INVOICED_OUT;
                        END IF;
                     END IF;
                     IF L_REMAIN_MATCH_QTY IS NOT NULL THEN
                        -- 正数：剩余 = 剩余 - 本次正预占；负数：剩余 = 剩余 - 本次负预占（代数相减）。
                        L_REMAIN_MATCH_QTY := L_REMAIN_MATCH_QTY - L_QTY_INVOICED_OUT;
                     END IF;
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => 'PO 接收事务匹配数量确认，RT_ID=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，TRANSACTION_TYPE=' || L_RECEIPT_LINES(I).TRANSACTION_TYPE ||
                                 '，可开票数量=' || L_QTY_INVOICED ||
                                 '，已开票数量=' || L_BILLED_QTY ||
                                 '，RETURN_QTY_NET=' || L_RETURN_QTY_NET ||
                                 '，预占后可用数量=' || L_RCV_MATCH_AVAILABLE_QTY ||
                                 '，预占记录ID=' || L_RCV_MATCH_QTY_ID ||
                                 '，本次匹配数量=' || L_QTY_INVOICED_OUT ||
                                 '，剩余 MATCH_QUANTITY=' || NVL(TO_CHAR(L_REMAIN_MATCH_QTY), '未限制') ||
                                 '，方向=' || CASE
                                                WHEN L_IS_NEGATIVE_MATCH AND L_NEG_USE_RETURN_MATCH THEN '绑定退货RT'
                                                WHEN L_IS_NEGATIVE_MATCH THEN '冲减已开票'
                                                ELSE '占用可开票'
                                             END ||
                                 '，单价=' || L_UNIT_PRICE_OUT ||
                                 '，金额=' || L_AMOUNT_OUT,
                        P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  END IF;

                  -- 12.A.2.3 写入 AP 发票行开放接口（MATCH_OPTION='R'）。
                  --         费用类 PO 行 INVENTORY_ITEM_ID 为空，仅传 ITEM_DESCRIPTION。
                  --         V2.9：
                  --           1) 补 PO_DISTRIBUTION_ID 与 UNIT_OF_MEAS_LOOKUP_CODE；
                  --           2) 负向退货模式预占使用实际退货 RT（RTR/RTV），
                  --              但 AP 接口 RCV 落到源 RECEIVE/MATCH。
                  --              标准 AP 开放接口对直接匹配 RETURN TO RECEIVING 会报
                  --              INCONSISTENT/INVALID RECEIPT INFO 与 UOM DOES NOT MATCH RECPT。
                  L_IFACE_RCV_TRANSACTION_ID := L_RECEIPT_LINES(I).RCV_TRANSACTION_ID;
                  L_IFACE_RECEIPT_NUMBER     := L_RECEIPT_LINES(I).RECEIPT_NUMBER;
                  L_IFACE_PO_DISTRIBUTION_ID := L_RECEIPT_LINES(I).PO_DISTRIBUTION_ID;
                  L_IFACE_UNIT_OF_MEASURE    := L_RECEIPT_LINES(I).UNIT_OF_MEASURE;

                  IF L_IS_NEGATIVE_MATCH
                     AND L_NEG_USE_RETURN_MATCH
                     AND L_RECEIPT_LINES(I).SOURCE_RCV_TRANSACTION_ID IS NOT NULL THEN
                     BEGIN
                        SELECT RT.TRANSACTION_ID,
                               SH.RECEIPT_NUM,
                               NVL(RT.PO_DISTRIBUTION_ID, L_IFACE_PO_DISTRIBUTION_ID),
                               NVL(RT.UNIT_OF_MEASURE, L_IFACE_UNIT_OF_MEASURE)
                          INTO L_IFACE_RCV_TRANSACTION_ID,
                               L_IFACE_RECEIPT_NUMBER,
                               L_IFACE_PO_DISTRIBUTION_ID,
                               L_IFACE_UNIT_OF_MEASURE
                          FROM RCV_TRANSACTIONS RT,
                               RCV_SHIPMENT_HEADERS SH
                         WHERE RT.TRANSACTION_ID = L_RECEIPT_LINES(I).SOURCE_RCV_TRANSACTION_ID
                           AND RT.SHIPMENT_HEADER_ID = SH.SHIPMENT_HEADER_ID
                           AND RT.TRANSACTION_TYPE IN ('RECEIVE', 'MATCH');
                     EXCEPTION
                         WHEN NO_DATA_FOUND THEN
                            -- V3.6 自动模式要求负事务完整封闭，源 RECEIVE 不存在时整单失败；显式负数保留原行为。
                            IF L_AUTO_TXN_MODE THEN
                               V_RETCODE    := G_STATUS_ERROR;
                               V_ERROR_CODE := '1047';
                               V_ERROR_MSG  := SUBSTRB('自动模式查询不到退货源 RECEIVE/MATCH，行号=' ||
                                                       R_INVOICES_L.LINE_NUMBER ||
                                                       '，TRANSACTION_TYPE=' || L_AUTO_RETURN_TRANSACTION_TYPE ||
                                                       '，RETURN_RT_ID=' ||
                                                       L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                                       '，SOURCE_RT=' ||
                                                       L_RECEIPT_LINES(I).SOURCE_RCV_TRANSACTION_ID,
                                                       1,
                                                       1000);
                               SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                                     P_PROCESS_MSG     => V_ERROR_MSG);
                               RAISE ERROR1_EXP;
                            END IF;
                        WHEN OTHERS THEN
                           V_RETCODE    := G_STATUS_ERROR;
                           V_ERROR_CODE := '1041';
                           V_ERROR_MSG  := SUBSTRB('查询退货源 RECEIVE 失败，行号=' ||
                                                   R_INVOICES_L.LINE_NUMBER ||
                                                   '，RETURN_RT=' ||
                                                   L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                                   '，SOURCE_RT=' ||
                                                   L_RECEIPT_LINES(I).SOURCE_RCV_TRANSACTION_ID ||
                                                   '：' || SQLERRM,
                                                   1,
                                                   1000);
                           SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                                 P_PROCESS_MSG     => V_ERROR_MSG);
                           RAISE ERROR1_EXP;
                     END;

                     CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                        P_MSG => '负数退货接口落源 RECEIVE，RETURN_RT=' ||
                                 L_RECEIPT_LINES(I).RCV_TRANSACTION_ID ||
                                 '，IFACE_RT=' || L_IFACE_RCV_TRANSACTION_ID ||
                                 '，RECEIPT_NUM=' || L_IFACE_RECEIPT_NUMBER ||
                                 '，POD=' || L_IFACE_PO_DISTRIBUTION_ID ||
                                 '，UOM=' || L_IFACE_UNIT_OF_MEASURE ||
                                 '，QTY=' || L_QTY_INVOICED_OUT,
                        P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                        P_PACKAGE_NAME => G_PKG_NAME);
                  END IF;

                  L_VALID_RT_COUNT := L_VALID_RT_COUNT + 1;
                  V_LINE_NO        := V_LINE_NO + 1;
                  -- 12.A.2.3.1 V4.5：PO 匹配行写入 AP 接口表，摘要列(DESCRIPTION)优先取对应 PO 行摘要(ITEM_DESCRIPTION)，为空时兜底取 HEC 行描述
                  BEGIN
                     INSERT INTO AP_INVOICE_LINES_INTERFACE
                        (ATTRIBUTE11,
                         ATTRIBUTE12,
                         INVOICE_ID,
                         INVOICE_LINE_ID,
                         LINE_NUMBER,
                         LINE_TYPE_LOOKUP_CODE,
                         AMOUNT,
                         ACCOUNTING_DATE,
                         DESCRIPTION,
                         MATCH_OPTION,
                         PO_HEADER_ID,
                         PO_LINE_ID,
                         PO_LINE_LOCATION_ID,
                         PO_DISTRIBUTION_ID,
                         PO_RELEASE_ID,
                         RCV_TRANSACTION_ID,
                         RECEIPT_NUMBER,
                         SHIP_TO_LOCATION_ID,
                         INVENTORY_ITEM_ID,
                         ITEM_DESCRIPTION,
                         QUANTITY_INVOICED,
                         UNIT_PRICE,
                         UNIT_OF_MEAS_LOOKUP_CODE,
                         LAST_UPDATED_BY,
                         LAST_UPDATE_DATE,
                         LAST_UPDATE_LOGIN,
                         CREATED_BY,
                         CREATION_DATE,
                         ORG_ID,
                         ATTRIBUTE2,
                         ATTRIBUTE3,
                         ATTRIBUTE4,
                         ATTRIBUTE13,
                         ATTRIBUTE14)
                     VALUES
                        (R_INVOICES_H.INVOICE_INTERFACE_ID,
                         R_INVOICES_L.INVOICE_LINE_ID,
                         V_IFACE_INVOICE_ID,
                         AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                         V_LINE_NO,
                         'ITEM',
                         L_AMOUNT_OUT,
                         R_INVOICES_H.GL_DATE,
                         NVL(L_RECEIPT_LINES(I).ITEM_DESCRIPTION, SUBSTRB(R_INVOICES_L.DESCRIPTION, 1, 200)),
                         'R',
                         L_RECEIPT_LINES(I).PO_HEADER_ID,
                         L_RECEIPT_LINES(I).PO_LINE_ID,
                         L_RECEIPT_LINES(I).PO_LINE_LOCATION_ID,
                         L_IFACE_PO_DISTRIBUTION_ID,
                         L_RECEIPT_LINES(I).PO_RELEASE_ID,
                         L_IFACE_RCV_TRANSACTION_ID,
                         L_IFACE_RECEIPT_NUMBER,
                         L_RECEIPT_LINES(I).SHIP_TO_LOCATION_ID,
                         L_RECEIPT_LINES(I).INVENTORY_ITEM_ID,
                         L_RECEIPT_LINES(I).ITEM_DESCRIPTION,
                         L_QTY_INVOICED_OUT,
                         L_UNIT_PRICE_OUT,
                         L_IFACE_UNIT_OF_MEASURE,
                         FND_GLOBAL.USER_ID,
                         SYSDATE,
                         -1,
                         L_CREATED_BY,
                         SYSDATE,
                         R_INVOICES_H.ORG_ID,
                         R_INVOICES_L.ATTRIBUTE2,
                         R_INVOICES_L.ATTRIBUTE3,
                         R_INVOICES_L.ATTRIBUTE4,
                         R_INVOICES_L.ATTRIBUTE13,
                         R_INVOICES_L.ATTRIBUTE14);

                     -- 12.A.2.4 V3.6/V3.8：自动退货每成功写入一行单独计数，最终与查询明细数做完整性校验。
                     IF L_AUTO_TXN_MODE AND L_IS_NEGATIVE_MATCH THEN
                        L_AUTO_RETURN_SUCCESS_COUNT := L_AUTO_RETURN_SUCCESS_COUNT + 1;
                     END IF;
                  EXCEPTION
                     WHEN OTHERS THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1030';
                        V_ERROR_MSG  := '在写入PO匹配行到AP_INVOICE_LINES_INTERFACE时出错，RT_ID=' ||
                                        L_RECEIPT_LINES(I).RCV_TRANSACTION_ID || '，' ||
                                        SQLCODE || SQLERRM;
                        SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                              P_PROCESS_MSG     => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                  END;

                  V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + L_AMOUNT_OUT;
               END LOOP;

               -- 12.A.3.0 V3.6/V3.8：自动模式的每笔期望退货都必须成功生成，禁止因预占或数量为零静默跳过。
               IF L_AUTO_TXN_MODE
                  AND L_AUTO_RETURN_SUCCESS_COUNT <> L_AUTO_RETURN_EXPECTED_COUNT THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1047';
                  V_ERROR_MSG  := SUBSTRB('自动模式退货未完整生成，行号=' ||
                                          R_INVOICES_L.LINE_NUMBER ||
                                          '，TRANSACTION_TYPE=' || L_AUTO_RETURN_TRANSACTION_TYPE ||
                                          '，RETURN_EXPECTED=' || L_AUTO_RETURN_EXPECTED_COUNT ||
                                          '，RETURN_SUCCESS=' || L_AUTO_RETURN_SUCCESS_COUNT ||
                                          '。每笔退货必须独立预占并生成负行，禁止部分成功。',
                                          1,
                                          1000);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => V_ERROR_MSG);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG,
                                                       P_PACKAGE_NAME => G_PKG_NAME);
                  RAISE ERROR1_EXP;
               END IF;

               -- 12.A.3 V2.0：负向必须完整冲减；VALID=0 或剩余 MATCH 仍为负 → 1047 整单失败，禁止 skip。
               --         正数路径保持原 skip 行为。
               IF L_IS_NEGATIVE_MATCH THEN
                  IF L_VALID_RT_COUNT = 0 OR NVL(L_REMAIN_MATCH_QTY, 0) < 0 THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1047';
                     V_ERROR_MSG  := SUBSTRB(
                                       CASE
                                          WHEN L_NEG_USE_RETURN_MATCH THEN
                                           '负数 PO 匹配实处理未完整绑定退货 RT，行号=' ||
                                           R_INVOICES_L.LINE_NUMBER ||
                                           '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                           '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                           '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY ||
                                           '，成功接口行数=' || L_VALID_RT_COUNT ||
                                           '，剩余 MATCH_QUANTITY=' ||
                                           NVL(TO_CHAR(L_REMAIN_MATCH_QTY), 'NULL') ||
                                           '。检测到 RETURN TO RECEIVING 候选时，负数行必须直接绑定退货 RT；' ||
                                           '退货数量不足，禁止 fallback 到旧冲减逻辑。'
                                          ELSE
                                           '负数 PO 匹配实处理未完整冲减，行号=' ||
                                           R_INVOICES_L.LINE_NUMBER ||
                                           '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                           '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                           '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY ||
                                           '，成功接口行数=' || L_VALID_RT_COUNT ||
                                           '，剩余 MATCH_QUANTITY=' ||
                                           NVL(TO_CHAR(L_REMAIN_MATCH_QTY), 'NULL') ||
                                           '。负向必须完整冲减，禁止跳过；请检查同票正行是否成功拟开或历史已开票是否足够。'
                                       END,
                                       1,
                                       1000);
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG,
                                                          P_PACKAGE_NAME => G_PKG_NAME);
                     RAISE ERROR1_EXP;
                  END IF;
               ELSIF L_VALID_RT_COUNT = 0 THEN
                  L_CURRENT_SKIP_MSG := SUBSTRB(
                                        '候选接收事务均已全部开票或无可开票数量金额，行号=' ||
                                        R_INVOICES_L.LINE_NUMBER ||
                                        '，PO_NUMBER=' || R_INVOICES_L.PO_NUMBER ||
                                        '，ITEM_CODE=' || R_INVOICES_L.ITEM_CODE ||
                                        '，MATCH_QUANTITY=' || R_INVOICES_L.MATCH_QUANTITY, 1, 1000);
                  L_SKIPPED_PO_LINE_COUNT := L_SKIPPED_PO_LINE_COUNT + 1;
                  L_SKIPPED_PO_LINE_MSG := SUBSTRB(L_SKIPPED_PO_LINE_MSG || CASE
                                                  WHEN L_SKIPPED_PO_LINE_MSG IS NULL THEN NULL
                                                  ELSE '；'
                                               END || L_CURRENT_SKIP_MSG, 1, 4000);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                     P_MSG => '跳过 PO 匹配行：' || L_CURRENT_SKIP_MSG,
                     P_PACKAGE_NAME => G_PKG_NAME);
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => L_CURRENT_SKIP_MSG);
                  CONTINUE;
               END IF;

               L_SUCCESS_PO_LINE_COUNT := L_SUCCESS_PO_LINE_COUNT + 1;
               UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_STATUS  => G_STATUS_COMPLETE,
                                        P_PROCESS_MSG     => 'PO 匹配行已生成 AP 接口行，生成接口行数=' ||
                                                             L_VALID_RT_COUNT);

            ELSE
                -- ===== 12.B 原有费用报销路径（保持业务逻辑不变）=====
                -- V4.1 2026-09-16：对公收款单带有发票头接收日期时记录明确跟踪日志
                IF (NVL(R_INVOICES_H.ATTRIBUTE1, '#') LIKE G_DOC_TYPE_REC_PREFIX || '%'
                    OR NVL(R_INVOICES_H.INVOICE_NUM, '#') LIKE 'AR%')
                   AND (R_INVOICES_H.RECEIVE_START_DATE IS NOT NULL OR R_INVOICES_H.RECEIVE_END_DATE IS NOT NULL) THEN
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                      P_MSG => '行 ' || R_INVOICES_L.LINE_NUMBER || ' 单据类型为对公收款单，忽略发票头接收日期范围（' ||
                               TO_CHAR(R_INVOICES_H.RECEIVE_START_DATE, 'YYYY-MM-DD') || '~' ||
                               TO_CHAR(R_INVOICES_H.RECEIVE_END_DATE, 'YYYY-MM-DD') || '），进入标准费用报销路径',
                      P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                      P_PACKAGE_NAME => G_PKG_NAME);
                END IF;

                -- 12.B.1 按当前账套会计科目结构动态读取 HEC 行上的段值，保持不同账套结构兼容。
               BEGIN
                  EXECUTE IMMEDIATE V_ACCOUNT_LIST_SQL
                     INTO V_ACCOUNT_VALUE
                     USING R_INVOICES_L.INVOICE_INTERFACE_ID,
                           R_INVOICES_L.INVOICE_LINE_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1017';
                     V_ERROR_MSG  := R_INVOICES_L.INVOICE_LINE_ID ||
                                     '发票接口行组合科目段失败，错误：' || SQLERRM;
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
               END;

               -- 12.B.2 将拼接后的段值转换成标准会计科目组合 ID，失败时直接终止当前发票。
               V_CODE_COMBINATION_ID := FND_FLEX_EXT.GET_CCID(APPLICATION_SHORT_NAME => 'SQLGL',
                                                              KEY_FLEX_CODE          => 'GL#',
                                                              STRUCTURE_NUMBER       => V_CHART_OF_ACCOUNTS_ID,
                                                              VALIDATION_DATE        => NULL,
                                                              CONCATENATED_SEGMENTS  => V_ACCOUNT_VALUE);

               IF V_CODE_COMBINATION_ID = 0 THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1029';
                  V_ERROR_MSG  := FND_MESSAGE.GET || '|' || V_CHART_OF_ACCOUNTS_ID ||
                                  '|' || V_ACCOUNT_VALUE || '|系统生成帐户组合错误.';
                  SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_MSG     => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
               END IF;

               -- V1.5 2026-05-19 echizen_hua: 行号取值由原 R_INVOICES_L.NO 改为
               -- 跨 HEC 行连续递增的 V_LINE_NO，与 PO 匹配路径共享同一序列；
               -- 其他列与值保持原 INSERT 不变。
               V_LINE_NO := V_LINE_NO + 1;

               -- 12.B.3 写入 AP 发票行开放接口，保留 HEC 头行来源 ID 便于后续追溯。
               BEGIN
                  INSERT INTO AP_INVOICE_LINES_INTERFACE
                     (ATTRIBUTE11,
                      ATTRIBUTE12,
                      INVOICE_ID,
                      INVOICE_LINE_ID,
                      LINE_NUMBER,
                      LINE_TYPE_LOOKUP_CODE,
                      AMOUNT,
                      ACCOUNTING_DATE,
                      DESCRIPTION,
                      DIST_CODE_COMBINATION_ID,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_DATE,
                      LAST_UPDATE_LOGIN,
                      CREATED_BY,
                      CREATION_DATE,
                      ORG_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4,
                      ATTRIBUTE13,
                      ATTRIBUTE14)
                  VALUES
                     (R_INVOICES_H.INVOICE_INTERFACE_ID,
                      R_INVOICES_L.INVOICE_LINE_ID,
                      V_IFACE_INVOICE_ID,
                      AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                      V_LINE_NO,
                      'ITEM',
                      R_INVOICES_L.ENTERED_AMOUNT,
                      R_INVOICES_H.GL_DATE,
                      SUBSTRB(R_INVOICES_L.DESCRIPTION, 1, 200),
                      V_CODE_COMBINATION_ID,
                      FND_GLOBAL.USER_ID,
                      SYSDATE,
                      -1,
                      L_CREATED_BY,
                      SYSDATE,
                      R_INVOICES_H.ORG_ID,
                      R_INVOICES_L.ATTRIBUTE2,
                      R_INVOICES_L.ATTRIBUTE3,
                      R_INVOICES_L.ATTRIBUTE4,
                      R_INVOICES_L.ATTRIBUTE13,
                      R_INVOICES_L.ATTRIBUTE14);
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1030';
                     V_ERROR_MSG  := '在写入记录到AP_INVOICE_LINES_INTERFACE中时出错.' ||
                                     SQLCODE || SQLERRM;
                     SAVE_REIMB_LINE_ERROR(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                           P_PROCESS_MSG     => V_ERROR_MSG);
                     RAISE ERROR1_EXP;
               END;

               V_LINE_AMOUNT_TOTAL := V_LINE_AMOUNT_TOTAL + NVL(R_INVOICES_L.ENTERED_AMOUNT, 0);
               UPDATE_REIMB_LINE_STATUS(P_INVOICE_LINE_ID => R_INVOICES_L.INVOICE_LINE_ID,
                                        P_PROCESS_STATUS  => G_STATUS_COMPLETE,
                                        P_PROCESS_MSG     => '费用行已生成 AP 接口行，AP接口行号=' ||
                                                             V_LINE_NO);
            END IF;
          END LOOP;

          -- 12.1 若全部 HEC 行均未生成 AP 接口行，则禁止写入空发票头。
          IF V_LINE_NO = 0 THEN
             V_RETCODE    := G_STATUS_ERROR;
             V_ERROR_CODE := '1042';
             V_ERROR_MSG  := SUBSTRB('所有发票行均未生成 AP 接口行，无法生成应付发票。未匹配 PO 行数=' ||
                             L_SKIPPED_PO_LINE_COUNT ||
                             '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                             '，未匹配明细=' || L_SKIPPED_PO_LINE_MSG,
                             1,
                             1000);
             SAVE_REIMB_LINES_ERROR(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                    P_PROCESS_MSG          => V_ERROR_MSG);
             RAISE ERROR1_EXP;
          END IF;

          -- 12.2 若所有 PO 行均未生成接口行，则禁止继续写入发票头。
          --      避免 PO 全失败时被非 PO 费用行误放行。
          IF L_SKIPPED_PO_LINE_COUNT > 0 AND L_SUCCESS_PO_LINE_COUNT = 0 THEN
             V_RETCODE    := G_STATUS_ERROR;
             V_ERROR_CODE := '1042';
             V_ERROR_MSG  := SUBSTRB('所有 PO 行均未成功匹配接收并生成 AP 接口行，无法生成应付发票。未匹配 PO 行数=' ||
                             L_SKIPPED_PO_LINE_COUNT ||
                             '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                             '，已生成接口行数=' || V_LINE_NO ||
                             '，未匹配明细=' || L_SKIPPED_PO_LINE_MSG,
                             1,
                             1000);
             RAISE ERROR1_EXP;
          END IF;

          -- 12.3 存在 PO 行被跳过但已有其它 PO 行生成接口时，仅打印汇总日志并继续生成发票。
          IF L_SKIPPED_PO_LINE_COUNT > 0 THEN
             CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                P_MSG => '部分 PO 行未匹配接收事务，已跳过并继续生成发票，' ||
                         'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                         '，跳过行数=' || L_SKIPPED_PO_LINE_COUNT ||
                         '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                         '，已生成接口行数=' || V_LINE_NO ||
                         '，未匹配明细=' || L_SKIPPED_PO_LINE_MSG,
                P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                P_PACKAGE_NAME => G_PKG_NAME);
             CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(
                P_MSG => '部分 PO 行未匹配接收事务，已跳过并继续生成发票，跳过行数=' ||
                         L_SKIPPED_PO_LINE_COUNT ||
                         '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT ||
                         '，已生成接口行数=' || V_LINE_NO,
                P_PACKAGE_NAME => G_PKG_NAME);
          END IF;

          -- V1.5 2026-05-19 echizen_hua: 头循环结束后差额信息日志（方案 A：不报错）
         -- 当 PO 匹配路径动态计算金额与 HEC 传入头金额不一致时，仅记录日志；
         -- AP 头金额保留 HEC 传入金额，由 AP 验证产生头行金额不一致暂挂。
         IF V_LINE_AMOUNT_TOTAL <> NVL(R_INVOICES_H.ENTERED_AMOUNT, 0) THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => 'PO 匹配后行金额合计与 HEC 传入金额不一致，' ||
                        'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                        '，行合计=' || TO_CHAR(V_LINE_AMOUNT_TOTAL) ||
                        '，HEC 传入=' || TO_CHAR(R_INVOICES_H.ENTERED_AMOUNT) ||
                        '，差额=' || TO_CHAR(V_LINE_AMOUNT_TOTAL - NVL(R_INVOICES_H.ENTERED_AMOUNT, 0)),
               P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
               P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- V1.10 2026-07-24：ATTRIBUTE1 仅作预算明细开关；非精确 Y 一律按 N，避免流程名等长串塞爆变量或误判
         V_BUDGET_DETAIL_PROFILE := CASE
                                       WHEN UPPER(TRIM(NVL(R_INVOICES_H.ATTRIBUTE1, 'N'))) = 'Y' THEN 'Y'
                                       ELSE 'N'
                                    END;

         -- 11.9 V3.3 抵充货款(DEDPAY)发票：按供应商名称精确匹配客户编码，写 AP 接口 ATTRIBUTE15。
         --      多码/无码不写入，差异写日志由财务人工补录；匹配异常不阻断发票生成。
         IF NVL(R_INVOICES_H.ATTRIBUTE10, '#') = 'DEDPAY' THEN
            GET_DEDPAY_CUSTOMER_CODE(P_VENDOR_NAME          => V_VENDOR_NAME,
                                     P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                     X_CUSTOMER_CODE        => L_DEDPAY_CUSTOMER_CODE,
                                     X_MATCH_MSG            => L_DEDPAY_MATCH_MSG);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '抵充货款客户编码匹配：' || NVL(L_DEDPAY_MATCH_MSG, 'NULL'),
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            L_DEDPAY_CUSTOMER_CODE := NULL;
         END IF;

         -- 12. 写入 AP 发票头开放接口；GROUP_ID 使用 HEC 头接口 ID，确保后续导入只处理当前发票。
         -- V1.8 2026-07-23 echizen_hua:
         -- 只要本单存在 PO 匹配成功生成的接口行，AP 发票类型统一强制为 MIXED（混合发票），
         -- 覆盖 HEC 传入的 CREDIT/STANDARD 等；无 PO 匹配成功行时仍沿用 HEC 传入值。
         L_INVOICE_TYPE_LOOKUP_CODE := NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'EXPENSE REPORT');
         IF L_SUCCESS_PO_LINE_COUNT > 0 THEN
            IF NVL(L_INVOICE_TYPE_LOOKUP_CODE, '#NULL#') <> 'MIXED' THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '存在 PO 匹配成功行，发票类型强制 MIXED，' ||
                           'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                           '，HEC 原类型=' || NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'NULL') ||
                           '，PO成功行数=' || L_SUCCESS_PO_LINE_COUNT,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
            END IF;
            L_INVOICE_TYPE_LOOKUP_CODE := 'MIXED';
         ELSE
            -- 12.1 V4.0 2026-09-04 liguanhua:
            --      无 PO 匹配成功行的纯费用报销/对公支付红冲单（HEC 传入 CREDIT），
            --      写入 AP 接口时自动将发票类型转为 EXPENSE REPORT。
            --      避免作为采购类 CREDIT 导入时触发系统级税分类代码默认规则（ZX_PRODUCT_OPTIONS_ALL 默认 TAX_IN_13A）
            --      自动生成税行导致头行金额不一致暂挂（LINE VARIANCE）。
            IF L_INVOICE_TYPE_LOOKUP_CODE = 'CREDIT' THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '无 PO 匹配行的费用类冲销单(CREDIT)，发票类型自动转为 EXPENSE REPORT，' ||
                           'INVOICE_INTERFACE_ID=' || R_INVOICES_H.INVOICE_INTERFACE_ID ||
                           '，INVOICE_NUM=' || R_INVOICES_H.INVOICE_NUM ||
                           '，HEC 原类型=' || NVL(R_INVOICES_H.INVOICE_TYPE_LOOKUP_CODE, 'NULL') ||
                           '，头金额=' || R_INVOICES_H.ENTERED_AMOUNT,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
               L_INVOICE_TYPE_LOOKUP_CODE := 'EXPENSE REPORT';
            END IF;
         END IF;

         -- 12.2 V4.6 2026-12-28 echizen_hua:
         --      对公支付单/报销单(ATTRIBUTE12='1')写入 AP 发票弹性域前，按当前供应商及收款银行账号
         --      识别 EBS 银行账户付款属性(IBY_EXT_BANK_ACCOUNTS.ATTRIBUTE1)；若为对私('0')则更新为 '0'。
         --      仅影响 AP 发票头弹性域(AP_INVOICES_INTERFACE.ATTRIBUTE12)，接口头表 CUX_REIMB_INVOICE_H.ATTRIBUTE12 原值保持不变。
         L_INVOICE_ATTRIBUTE12 := CUX_PROCESS_DOC_HEC_UTIL_PKG.RESOLVE_INVOICE_PUB_PRI_FLAG(
            P_ORIG_ATTR12      => R_INVOICES_H.ATTRIBUTE12,
            P_VENDOR_ID        => L_VENDOR_ID,
            P_VENDOR_SITE_ID   => L_VENDOR_SITE_ID,
            P_BANK_ACCOUNT_NUM => CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.OPP_ACCOUNT_CODE END,
            P_BANK_PARTY_ID    => R_INVOICES_H.ERP_BANK_PARTY_ID,
            P_BRANCH_PARTY_ID  => R_INVOICES_H.ERP_BRANCH_PARTY_ID,
            P_DOC_NUM          => R_INVOICES_H.INVOICE_NUM,
            P_PACKAGE_NAME     => G_PKG_NAME);

         BEGIN
            INSERT INTO AP_INVOICES_INTERFACE
               (INVOICE_ID,
                INVOICE_NUM,
                INVOICE_TYPE_LOOKUP_CODE,
                INVOICE_DATE,
                VENDOR_ID,
                VENDOR_NUM,
                VENDOR_NAME,
                VENDOR_SITE_ID,
                VENDOR_SITE_CODE,
                INVOICE_AMOUNT,
                INVOICE_CURRENCY_CODE,
                EXCHANGE_RATE,
                EXCHANGE_RATE_TYPE,
                EXCHANGE_DATE,
                TERMS_ID,
                TERMS_NAME,
                DESCRIPTION,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
                CREATION_DATE,
                CREATED_BY,
                STATUS,
                SOURCE,
                GROUP_ID,
                REQUEST_ID,
                PAYMENT_METHOD_LOOKUP_CODE,
                PAY_GROUP_LOOKUP_CODE,
                GOODS_RECEIVED_DATE,
                INVOICE_RECEIVED_DATE,
                GL_DATE,
                ORG_ID,
                TERMS_DATE,
                DOC_CATEGORY_CODE,
                ATTRIBUTE_CATEGORY,
                ATTRIBUTE1,
                ATTRIBUTE2,
                ATTRIBUTE3,
                ATTRIBUTE4,
                ATTRIBUTE5,
                ATTRIBUTE14,
                ATTRIBUTE9,
                ATTRIBUTE10,
                ATTRIBUTE13,
                ATTRIBUTE12,
                ATTRIBUTE15)
            VALUES
               (V_IFACE_INVOICE_ID,
                R_INVOICES_H.INVOICE_NUM,
                L_INVOICE_TYPE_LOOKUP_CODE,
                -- V4.2 2026-09-28 liguanhua: 应付发票头 INVOICE_DATE 赋值逻辑与 GL_DATE 对齐取 R_INVOICES_H.GL_DATE
                R_INVOICES_H.GL_DATE,
                L_VENDOR_ID,
                V_VENDOR_CODE,
                V_VENDOR_NAME,
                L_VENDOR_SITE_ID,
                V_VENDOR_SITE_CODE,
                -- V2.0 2026-06-16 echizen_hua: AP 头金额保留 HEC 传入头金额，
                -- 行金额按实际 PO 可匹配数量生成；差异交由 AP 验证产生头行金额不一致暂挂。
                R_INVOICES_H.ENTERED_AMOUNT,
                R_INVOICES_H.ENTERED_CURRENCY_CODE,
                V_EXCHANGE_RATE,
                V_EXCHANGE_RATE_TYPE,
                V_EXCHANGE_DATE,
                V_VENDOR_TERMS_ID,
                NULL,
                SUBSTRB(R_INVOICES_H.DESCRIPTION, 1, 200),
                SYSDATE,
                FND_GLOBAL.USER_ID,
                -1,
                SYSDATE,
                L_CREATED_BY,
                NULL,
                G_AP_IMPORT_SOURCE,
                R_INVOICES_H.INVOICE_INTERFACE_ID,
                FND_GLOBAL.CONC_REQUEST_ID,
                NVL(V_PAYMENT_METHOD_CODE, NULL),
                NULL,
                -- V4.2 2026-09-28 liguanhua: 发票头 GOODS_RECEIVED_DATE/INVOICE_RECEIVED_DATE/TERMS_DATE 与 GL_DATE 对齐取 GL_DATE
                R_INVOICES_H.GL_DATE,
                R_INVOICES_H.GL_DATE,
                R_INVOICES_H.GL_DATE,
                R_INVOICES_H.ORG_ID,
                R_INVOICES_H.GL_DATE,
                V_DOC_CATEGORY_CODE,
                NULL,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.OPP_NAME END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE TO_CHAR(R_INVOICES_H.ERP_BANK_PARTY_ID) END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE TO_CHAR(R_INVOICES_H.ERP_BRANCH_PARTY_ID) END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.OPP_ACCOUNT_CODE END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE TO_CHAR(R_INVOICES_H.ERP_USER_ID) END,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.ATTRIBUTE19 END,
                R_INVOICES_H.ATTRIBUTE9,
                R_INVOICES_H.ATTRIBUTE10,
                CASE WHEN V_BUDGET_DETAIL_PROFILE = 'Y' THEN NULL ELSE R_INVOICES_H.ATTRIBUTE18 END,
                -- V4.6 2026-12-28 echizen_hua: 公私标识取银行账户付款属性二次识别结果
                L_INVOICE_ATTRIBUTE12,
                -- V3.3 抵充货款客户编码：供应商名称精确匹配结果，多码/无码为 NULL，财务补录后由收款单请求读取
                L_DEDPAY_CUSTOMER_CODE);
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1030';
               V_ERROR_MSG  := '在写入记录到AP_INVOICES_INTERFACE中时出错.' ||
                               SQLCODE || SQLERRM;
               RAISE ERROR1_EXP;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票插入ERP接口表完成', P_PACKAGE_NAME => G_PKG_NAME);
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始提交标准API创建发票', P_PACKAGE_NAME => G_PKG_NAME);

         -- 12.9 V4.7 防跨单雪崩：进入 AP 标准导入前先清空会话级临时表 PO_SESSION_GT。
         CLEAN_PO_SESSION_GT(P_SCENE                => 'BEFORE_IMPORT_INVOICES',
                             P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                             P_INVOICE_NUM          => R_INVOICES_H.INVOICE_NUM);

         -- 13. 调用 AP 标准导入 API，从开放接口生成正式 AP 发票。
         V_CREATE_INVOICES := AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES(P_BATCH_NAME           => P_BATCH_NAME,
                                                                     P_GL_DATE              => NULL,
                                                                     P_HOLD_CODE            => NULL,
                                                                     P_HOLD_REASON          => NULL,
                                                                     P_COMMIT_CYCLES        => NULL,
                                                                     P_SOURCE               => G_AP_IMPORT_SOURCE,
                                                                     P_GROUP_ID             => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                                                     P_ORG_ID               => NULL,
                                                                     P_CONC_REQUEST_ID      => FND_GLOBAL.CONC_REQUEST_ID,
                                                                     P_DEBUG_SWITCH         => NULL,
                                                                     P_BATCH_ERROR_FLAG     => V_BATCH_ERROR_FLAG,
                                                                     P_INVOICES_FETCHED     => V_INVOICES_FETCHED,
                                                                     P_INVOICES_CREATED     => V_INVOICES_CREATED,
                                                                      -- 13.1 AP 导入总金额与接口头 INVOICE_AMOUNT 保持一致，使用 HEC 传入头金额。
                                                                      P_TOTAL_INVOICE_AMOUNT => R_INVOICES_H.ENTERED_AMOUNT,
                                                                     P_PRINT_BATCH          => V_PRINT_BATCH,
                                                                     P_CALLING_SEQUENCE     => NULL);

         -- 13.2 V4.7 防跨单雪崩：AP 标准导入返回后立即清空会话级临时表 PO_SESSION_GT，避免残留行带入后续验证或下一张发票。
         CLEAN_PO_SESSION_GT(P_SCENE                => 'AFTER_IMPORT_INVOICES',
                             P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                             P_INVOICE_NUM          => R_INVOICES_H.INVOICE_NUM);

         -- 14. 标准导入成功后回查 AP 发票 ID；启用税务进项时同步更新税务系统关联信息。
         IF V_CREATE_INVOICES AND V_INVOICES_CREATED != 0 THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_INVOICES_H.INVOICE_NUM
                  /**
                   * @Description
                      v1.1 2026-05-07 16:10:00 补充 ORG_ID 条件，避免跨 OU 相同发票号回查错单。
                   * @Author echizen_hua
                   * @Date 2026-05-07 16:10:00
                   **/
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票导入成功后未回查到正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '应付发票导入成功后回查到多张正式 AP 发票，发票号=' ||
                                  R_INVOICES_H.INVOICE_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票导入回查成功，INVOICE_INTERFACE_ID=' ||
                    R_INVOICES_H.INVOICE_INTERFACE_ID ||
                    '，AP_INVOICE_ID=' || V_AP_INVOICE_ID ||
                    '，BATCH_ID=' || NVL(TO_CHAR(V_AP_BATCH_ID), 'NULL') ||
                    '，ORG_ID=' || P_ORG_ID, P_MODULE => 'PROCESS_ONE_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 14.0 PO 数量匹配预占转完成：AP 标准发票已生成后即占用接收数量，后续验证失败也不释放。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            IF L_RCV_MATCH_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1044';
               V_ERROR_MSG  := SUBSTRB('AP 发票已生成，但确认 PO 接收数量预占失败，INVOICE_INTERFACE_ID=' ||
                                       R_INVOICES_H.INVOICE_INTERFACE_ID ||
                                       '，AP发票ID=' || V_AP_INVOICE_ID ||
                                       '，错误：' || L_RCV_MATCH_MSG,
                                       1,
                                       1000);
               RAISE ERROR1_EXP;
            END IF;

            -- 14.2 验证前头行金额已平时，清理自动税行导致的过期 LINE VARIANCE 挂起。
            CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID  => V_AP_INVOICE_ID,
                                     P_ACTION_DESC => '应付发票导入回查成功后',
                                     X_CLEAR_COUNT => L_LINE_VARIANCE_CLEAR_COUNT);

            -- 14.3 标准 AP 发票生成成功即视为发票接口处理完成，后续验证、付款计划、核销仅追加处理信息。
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => '0',
                                  P_RETURN_MES           => '发票处理完成，发票编号=' ||
                                                            R_INVOICES_H.INVOICE_NUM ||
                                                            '，AP发票ID=' ||
                                                            V_AP_INVOICE_ID ||
                                                            '；继续执行后续验证、付款计划和核销处理',
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');

            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF NVL(L_IF_BW, 'N') = 'Y' AND P_ORG_ID NOT IN (152, 124, 158) THEN
               CUX_AP_INVOICE_BW_PKG.UPDATE_BW_INVOICE(X_RETURN_STATUS        => X_RETURN_STATUS,
                                                       X_RETURN_MSG           => X_RETURN_MSG,
                                                       P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                                                       P_INVOICE_ID           => V_AP_INVOICE_ID);
               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF X_RETURN_STATUS <> 'S' THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '9000';
                  V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 250);
                  RAISE ERROR1_EXP;
               END IF;
            END IF;
         ELSE
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_ERROR_MSG(P_INVOICE_ID => V_IFACE_INVOICE_ID);
            IF V_ERROR_MSG IS NULL THEN
               V_ERROR_MSG := '发票创建失败,请在开放接口界面查看详细信息.';
            END IF;
            RAISE ERROR1_EXP;
         END IF;

         END IF;

         -- 15. 清理批控制数量/金额，避免批控制值影响后续 AP 发票验证。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    => P_BATCH_NAME,
                                P_ORG_ID        => P_ORG_ID,
                                P_BATCH_ID      => V_AP_BATCH_ID,
                                P_MODULE        => 'PROCESS_ONE_REIMB_INVOICE',
                                X_RETURN_STATUS => X_RETURN_STATUS,
                                X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            -- 15.1 AP 发票已创建成功后，批控制清理失败只记录后置提示，不阻断 AP 验证和付款计划创建。
            APPEND_POST_PROCESS_MSG('AP批控制清空失败，继续执行发票验证和付款计划处理，错误：' ||
                                    NVL(X_RETURN_MSG, '未知错误'));
            X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
            X_RETURN_MSG    := NULL;
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始验证发票', P_PACKAGE_NAME => G_PKG_NAME);

         -- 16. 调用 AP 验证程序，确认发票无挂起并达到 APPROVED 状态。
         AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                 P_INVOICE_BATCH_ID   => NULL,
                                 P_BEGIN_INVOICE_DATE => NULL,
                                 P_END_INVOICE_DATE   => NULL,
                                 P_VENDOR_ID          => NULL,
                                 P_PAY_GROUP          => NULL,
                                 P_INVOICE_ID         => V_AP_INVOICE_ID,
                                 P_ENTERED_BY         => NULL,
                                 P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                 P_TRACE_OPTION       => 'N',
                                 P_CONC_FLAG          => NULL,
                                 P_HOLDS_COUNT        => V_HOLDS_COUNT,
                                 P_APPROVAL_STATUS    => V_APPROVAL_STATUS,
                                 P_FUNDS_RETURN_CODE  => V_FUNDS_RETURN_CODE,
                                 P_CALLING_SEQUENCE   => NULL);

         -- 16.2 AP 验证可能在头金额刷新前产生 LINE VARIANCE；清理过期挂起后重新验证一次。
         IF NOT (V_HOLDS_COUNT = 0 AND V_APPROVAL_STATUS = 'APPROVED') THEN
            CLEAR_LINE_VARIANCE_HOLD(P_INVOICE_ID  => V_AP_INVOICE_ID,
                                     P_ACTION_DESC => '应付发票验证后',
                                     X_CLEAR_COUNT => L_LINE_VARIANCE_CLEAR_COUNT);

            IF L_LINE_VARIANCE_CLEAR_COUNT > 0 THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '应付发票验证后已清理过期 LINE VARIANCE 挂起，重新执行 AP 验证，INVOICE_ID=' ||
                           V_AP_INVOICE_ID || '，清理数量=' || L_LINE_VARIANCE_CLEAR_COUNT,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);

               AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                       P_INVOICE_BATCH_ID   => NULL,
                                       P_BEGIN_INVOICE_DATE => NULL,
                                       P_END_INVOICE_DATE   => NULL,
                                       P_VENDOR_ID          => NULL,
                                       P_PAY_GROUP          => NULL,
                                       P_INVOICE_ID         => V_AP_INVOICE_ID,
                                       P_ENTERED_BY         => NULL,
                                       P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                       P_TRACE_OPTION       => 'N',
                                       P_CONC_FLAG          => NULL,
                                       P_HOLDS_COUNT        => V_HOLDS_COUNT,
                                       P_APPROVAL_STATUS    => V_APPROVAL_STATUS,
                                       P_FUNDS_RETURN_CODE  => V_FUNDS_RETURN_CODE,
                                       P_CALLING_SEQUENCE   => NULL);

            END IF;
         END IF;

         IF V_HOLDS_COUNT = 0 AND V_APPROVAL_STATUS = 'APPROVED' THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票验证成功.', P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            V_RETCODE    := G_STATUS_VALIDATE_FAILED;
            -- 16.3 识别“头行金额不一致且暂挂”场景：发票已生成后验证未通过不再阻断后续付款计划。
            BEGIN
               SELECT NVL(AIA.INVOICE_AMOUNT, 0),
                      (SELECT NVL(SUM(NVL(AIL.AMOUNT, 0)), 0)
                         FROM AP_INVOICE_LINES_ALL AIL
                        WHERE AIL.INVOICE_ID = AIA.INVOICE_ID),
                      (SELECT COUNT(1)
                         FROM AP_HOLDS_ALL AHA
                        WHERE AHA.INVOICE_ID = AIA.INVOICE_ID
                          AND AHA.HOLD_LOOKUP_CODE = 'LINE VARIANCE'
                          AND AHA.RELEASE_LOOKUP_CODE IS NULL)
                 INTO L_AP_HEAD_AMOUNT,
                      L_AP_LINE_AMOUNT_SUM,
                      L_LINE_VARIANCE_HOLD_COUNT
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_ID = V_AP_INVOICE_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  L_AP_HEAD_AMOUNT           := NULL;
                  L_AP_LINE_AMOUNT_SUM       := NULL;
                  L_LINE_VARIANCE_HOLD_COUNT := 0;
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                     P_MSG => '识别头行金额不一致暂挂失败，回退通用验证失败消息，INVOICE_ID=' ||
                              V_AP_INVOICE_ID || '，错误：' || SQLCODE || SQLERRM,
                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                     P_PACKAGE_NAME => G_PKG_NAME);
            END;

            IF L_LINE_VARIANCE_HOLD_COUNT > 0
               AND NVL(L_AP_HEAD_AMOUNT, 0) <> NVL(L_AP_LINE_AMOUNT_SUM, 0) THEN
               V_ERROR_CODE := 'HEAD_LINE_MISMATCH_HOLD';
               V_ERROR_MSG  := '应付发票头行金额不一致，发票已生成并暂挂，AP发票ID=' || V_AP_INVOICE_ID ||
                               '，头金额=' || TO_CHAR(L_AP_HEAD_AMOUNT) ||
                               '，行合计=' || TO_CHAR(L_AP_LINE_AMOUNT_SUM) ||
                               '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                               '，HOLDS_COUNT=' || V_HOLDS_COUNT;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  P_MSG => '识别到头行金额不一致暂挂，INVOICE_ID=' || V_AP_INVOICE_ID ||
                           '，头金额=' || TO_CHAR(L_AP_HEAD_AMOUNT) ||
                           '，行合计=' || TO_CHAR(L_AP_LINE_AMOUNT_SUM) ||
                           '，LINE_VARIANCE_HOLDS=' || L_LINE_VARIANCE_HOLD_COUNT,
                  P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
            ELSE
               V_ERROR_CODE := 'VALIDATE_FAILED';
               V_ERROR_MSG  := '应付发票已生成但验证失败，AP发票ID=' || V_AP_INVOICE_ID ||
                               '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                               '，HOLDS_COUNT=' || V_HOLDS_COUNT;
            END IF;
            -- 16.4 AP 发票已经生成时，验证失败只作为提示保留；继续创建付款计划，最终回写 COMPLETE 防止重复处理。
            L_VALIDATE_WARNING_MSG := SUBSTRB('发票已生成但验证未通过；' ||
                                              V_ERROR_MSG,
                                              1,
                                              1000);
            APPEND_POST_PROCESS_MSG(L_VALIDATE_WARNING_MSG);
         END IF;

          -- 17. HEC 报销发票需要生成付款计划，按来源 G_DOC_SOURCE 控制；其他来源按原逻辑不创建付款计划。
          -- 17.1 V4.3 2026-10-09 liguanhua: 0金额发票无需创建自定义付款计划，EBS标准导入程序已自动生成1行0金额计划付款行。
          IF R_INVOICES_H.SOURCE = G_DOC_SOURCE AND NVL(R_INVOICES_H.ENTERED_AMOUNT, 0) <> 0 THEN
             CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始创建付款计划', P_PACKAGE_NAME => G_PKG_NAME);
             /**
              * @Description
                 v1.1 2026-05-07 13:35:00 应付发票后置付款计划改为调用本包带锁入口；
                                         保持原 CREATE_SCHEDULE 只创建当前发票付款计划的业务范围，
                                         同时使用 OBJECT_VERSION_NUMBER/REQUEST_ID 避免与独立付款计划请求并发重复处理。
              * @Author echizen_hua
              * @Date 2026-05-07 13:35:00
              **/
             -- V1.4 2026-07-21 echizen_hua: 与核销一致，传入应付包锁请求号，避免付款计划包锁号漂移写负 SID
             CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS => X_RETURN_STATUS,
                                            X_RETURN_MSG    => X_RETURN_MSG,
                                            X_ERR_COUNT     => X_ERR_COUNT,
                                            P_COMPANY_CODE  => R_INVOICES_H.SHORT_CODE,
                                            P_ORG_ID        => R_INVOICES_H.ORG_ID,
                                            P_INVOICE_NUM   => R_INVOICES_H.INVOICE_NUM,
                                            P_LOCK_REQUEST_ID => NVL(P_LOCK_REQUEST_ID, L_PREPAY_LOCK_REQUEST_ID));
             IF X_RETURN_STATUS <> 'S' THEN
               APPEND_POST_PROCESS_MSG('付款计划创建失败，请检查付款计划接口数据.发票编码：' ||
                                       R_INVOICES_H.INVOICE_NUM ||
                                       '，错误：' ||
                                       NVL(X_RETURN_MSG, '未知错误'));
            END IF;
         ELSE
             -- 17.2 0金额发票记录跳过后置付款计划创建日志，避免产生缺失报警
             IF R_INVOICES_H.SOURCE = G_DOC_SOURCE AND NVL(R_INVOICES_H.ENTERED_AMOUNT, 0) = 0 THEN
                CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票金额为0，无需创建自定义付款计划，标准程序已自动生成计划付款行，单据号=' ||
                                                     R_INVOICES_H.INVOICE_NUM,
                                                     P_MODULE => 'PROCESS_ONE_REIMB_INVOICE',
                                                     P_PACKAGE_NAME => G_PKG_NAME);
             END IF;
         END IF;

         -- 18. 如果存在以当前发票号为 APPLY_NUM 的预付款核销申请，发票创建成功后自动触发核销。
         -- V1.1 2026-05-07 echizen_hua: 自动核销也统一使用 OBJECT_VERSION_NUMBER/REQUEST_ID 锁单，
         -- 避免应付发票请求与独立预付款核销请求并发时重复处理同一核销关系。
         -- 18.1 应付发票重跑时允许重新锁定 ERROR/UNPROCESS/VALIDATE_FAILED/FAILED 等可重试核销关系。
         -- V1.1 2026-07-16 echizen_hua: FREEZE/PROCESS_ONE/RELEASE 统一传入应付包锁请求号，
         -- 避免核销包首次加载时 CONC_REQUEST_ID 已漂移导致只锁定不处理。
         CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS => L_PREPAY_LOCK_STATUS,
                                  X_MSG_DATA      => L_PREPAY_LOCK_MSG,
                                  X_LOCK_COUNT    => L_PREPAY_LOCK_COUNT,
                                  P_COMPANY_CODE  => R_INVOICES_H.SHORT_CODE,
                                  P_APPLY_NUM     => V_INVOICE_NUMBER,
                                  P_ONLY_NEW      => 'N',
                                  P_LOCK_REQUEST_ID => L_PREPAY_LOCK_REQUEST_ID);

         IF L_PREPAY_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            APPEND_POST_PROCESS_MSG('发票核销锁定失败，请到ERP系统手工提交核销请求.发票编码：' ||
                                    V_INVOICE_NUMBER || '，错误：' ||
                                    L_PREPAY_LOCK_MSG);
         END IF;

         IF L_PREPAY_LOCK_STATUS = FND_API.G_RET_STS_SUCCESS AND
            L_PREPAY_LOCK_COUNT > 0 THEN
            BEGIN
               CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.PROCESS_ONE_PREPAY_APPLY(RETCODE       => L_PREPAY_RETCODE,
                                        ERRBUF        => L_PREPAY_ERRBUF,
                                        P_ORG_ID      => P_ORG_ID,
                                        P_INVOICE_NUM => V_INVOICE_NUMBER,
                                        P_LOCK_REQUEST_ID => L_PREPAY_LOCK_REQUEST_ID);

               CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                         P_RELEASE_MSG  => '应付发票自动核销结束，释放本请求锁定',
                                         P_LOCK_REQUEST_ID => L_PREPAY_LOCK_REQUEST_ID);
            EXCEPTION
               WHEN OTHERS THEN
                  CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG.RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                            P_RELEASE_MSG  => '应付发票自动核销异常，释放本请求锁定',
                                            P_LOCK_REQUEST_ID => L_PREPAY_LOCK_REQUEST_ID);
                  L_PREPAY_RETCODE := '2';
                  L_PREPAY_ERRBUF  := '应付发票自动核销异常：' || SQLCODE || SQLERRM;
            END;

            IF NVL(L_PREPAY_RETCODE, '0') <> '0' THEN
               APPEND_POST_PROCESS_MSG('发票核销处理失败，请到ERP系统手工提交核销请求.发票编码：' ||
                                       V_INVOICE_NUMBER || '，错误：' ||
                                       L_PREPAY_ERRBUF);
            END IF;
         END IF;

         -- 19. 当前发票全链路成功后回写 HEC 应付发票中间表 COMPLETE 状态。
         V_RETCODE    := G_STATUS_COMPLETE;
         V_ERROR_CODE := '0';
         V_ERROR_MSG  := SUBSTRB('发票处理完成，发票编号=' || R_INVOICES_H.INVOICE_NUM ||
                                 '，AP发票ID=' || V_AP_INVOICE_ID ||
                                 CASE
                                    WHEN L_POST_PROCESS_MSG IS NOT NULL THEN
                                     '；后续处理提示：' || L_POST_PROCESS_MSG
                                    ELSE
                                     NULL
                                 END,
                                 1,
                                 1000);

         UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_INVOICES_H.INVOICE_INTERFACE_ID,
                               P_RETURN_STA           => G_STATUS_COMPLETE,
                               P_RETURN_CODE          => V_ERROR_CODE,
                               P_RETURN_MES           => V_ERROR_MSG,
                               P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                               P_DO_COMMIT            => 'Y');

         RETCODE := '0';
         ERRBUF  := V_ERROR_MSG;
      END LOOP;
   EXCEPTION
      WHEN ERROR1_EXP THEN
         -- 20. 业务校验或标准 API 返回错误时，AP 发票已生成则仍回写 COMPLETE，只把错误记录到处理信息。
         ROLLBACK;
         ERRBUF  := V_ERROR_MSG;
         IF V_AP_INVOICE_ID IS NOT NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '0';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => NVL(V_ERROR_CODE, '0'),
                                  P_RETURN_MES           => SUBSTRB('发票处理完成，AP发票ID=' ||
                                                                    V_AP_INVOICE_ID ||
                                                                    '；后续处理提示：' ||
                                                                    V_ERROR_MSG,
                                                                    1,
                                                                    1000),
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.ERROR_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               P_ERROR_MSG            => V_ERROR_MSG,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '2';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_ERROR,
                                  P_RETURN_CODE          => V_ERROR_CODE,
                                  P_RETURN_MES           => V_ERROR_MSG,
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         END IF;
      WHEN OTHERS THEN
         -- 21. 未预期异常统一回滚；AP 发票已生成则仍回写 COMPLETE，避免已生成标准发票反复重跑。
         ROLLBACK;
         V_ERROR_CODE := '1025';
         V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_REIMB_INVOICE',
                                                     P_BIZ_KEY    => 'INVOICE_INTERFACE_ID=' || P_INVOICE_INTERFACE_ID,
                                                     P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                     P_EXTRA_MSG  => '生成应付发票失败'),
                                 1,
                                 1000);
         ERRBUF       := V_ERROR_MSG;
         IF V_AP_INVOICE_ID IS NOT NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '0';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_COMPLETE,
                                  P_RETURN_CODE          => V_ERROR_CODE,
                                  P_RETURN_MES           => SUBSTRB('发票处理完成，AP发票ID=' ||
                                                                    V_AP_INVOICE_ID ||
                                                                    '；后续处理提示：' ||
                                                                    V_ERROR_MSG,
                                                                    1,
                                                                    1000),
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.ERROR_PO_RCV_MATCH_QTY(
               P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
               P_REQUEST_ID           => P_LOCK_REQUEST_ID,
               P_ERROR_MSG            => V_ERROR_MSG,
               X_RETURN_STATUS        => L_RCV_MATCH_STATUS,
               X_RETURN_MSG           => L_RCV_MATCH_MSG);
            RETCODE := '2';
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => P_INVOICE_INTERFACE_ID,
                                  P_RETURN_STA           => G_STATUS_ERROR,
                                  P_RETURN_CODE          => V_ERROR_CODE,
                                  P_RETURN_MES           => V_ERROR_MSG,
                                  P_LOCK_REQUEST_ID      => P_LOCK_REQUEST_ID,
                                  P_DO_COMMIT            => 'Y');
         END IF;
   END PROCESS_ONE_REIMB_INVOICE;

   PROCEDURE FREEZE_REIMB_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                       X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                       X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                       P_COMPANY_CODE  IN NUMBER,
                                       P_GROUP_ID      IN VARCHAR2,
                                       P_INVOICE_NUM   IN VARCHAR2) IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_REIMB_INVOICE_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_REIMB_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- CUX_REIMB_INVOICE_H.ORG_ID 保存公司编码 SHORT_CODE；
      -- P_COMPANY_CODE 为空时锁定所有有效公司；不为空时只锁定指定公司编码。
      CURSOR CUR_LOCK_REIMB IS
         SELECT H.ROWID ROW_ID
           FROM CUX_REIMB_INVOICE_H H
          WHERE EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID)
            AND (P_COMPANY_CODE IS NULL OR H.ORG_ID = P_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR)
            -- V1.7 2026-05-25 echizen_hua: GROUP_ID 改为可不传；参数为空时不再排除 H.GROUP_ID 为空的应付发票。
            AND (P_GROUP_ID IS NULL OR H.GROUP_ID = P_GROUP_ID)
            -- V1.4 2026-05-10 echizen_hua: 可空参数过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_INVOICE_NUM IS NULL AND H.INVOICE_NUM IS NOT NULL) OR H.INVOICE_NUM = P_INVOICE_NUM)
            AND NVL(H.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE2),
                   H.INVOICE_NUM
          FOR UPDATE NOWAIT;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_LOCK_COUNT    := 0;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 应付发票头数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_GROUP_ID=' || P_GROUP_ID ||
              '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 使用 FOR UPDATE NOWAIT 先拿数据库行锁，避免多个请求同时锁定同一批 NEW 数据。
      BEGIN
         L_ROWID_TBL.DELETE;
         OPEN CUR_LOCK_REIMB;
         LOOP
            FETCH CUR_LOCK_REIMB BULK COLLECT
               INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;
            L_LOCK_LOOP_BOOL := CUR_LOCK_REIMB%NOTFOUND;

            IF L_ROWID_TBL.COUNT > 0 THEN
               X_LOCK_COUNT := X_LOCK_COUNT + L_ROWID_TBL.COUNT;

               -- 2. 批量把抢到的记录标记为本请求处理中，主流程只读取本请求 REQUEST_ID 的锁定数据。
               FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
                  UPDATE CUX_REIMB_INVOICE_H H
                     SET H.OBJECT_VERSION_NUMBER = 2,
                         H.REQUEST_ID            = L_LOCK_REQUEST_ID,
                         H.INT_MES               = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 500),
                         H.LAST_UPDATE_DATE      = SYSDATE,
                         H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                          H.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                    WHERE H.ROWID = L_ROWID_TBL(I);

              L_ROWID_TBL.DELETE;
            END IF;

            -- 3. 分批循环直到游标取完，避免一次性锁定大量 ROWID 占用过多 PGA。
            EXIT WHEN L_LOCK_LOOP_BOOL;
         END LOOP;

         CLOSE CUR_LOCK_REIMB;
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            IF CUR_LOCK_REIMB%ISOPEN THEN
               CLOSE CUR_LOCK_REIMB;
            END IF;

            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA := CASE
                             -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                             WHEN SQLCODE = -54 THEN
                              '锁定 HEC 应付发票头数据报错：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                             ELSE
                              '锁定 HEC 应付发票头数据报错，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                          END;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            ROLLBACK;
            RETURN;
      END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 应付发票头数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_REIMB_INVOICE_DATA;

   PROCEDURE RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID IN NUMBER,
                                        P_RELEASE_MSG          IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_REIMB_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_REIMB_INVOICE_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 应付发票头锁定，INVOICE_INTERFACE_ID=' ||
              NVL(TO_CHAR(P_INVOICE_INTERFACE_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_REIMB_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR 的业务结果不被解锁信息覆盖。
      UPDATE CUX_REIMB_INVOICE_H H
         SET H.OBJECT_VERSION_NUMBER = 1,
             H.INT_MES               = CASE
                                           WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                            SUBSTRB(P_RELEASE_MSG, 1, 500)
                                           ELSE
                                            H.INT_MES
                                        END,
             H.LAST_UPDATE_DATE      = SYSDATE,
             H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             H.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE (P_INVOICE_INTERFACE_ID IS NULL OR
             H.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID)
         AND H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 应付发票头锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_REIMB_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_REIMB_INVOICE_LOCK;

   PROCEDURE PROCESS_REIMB_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                   RETCODE      OUT NOCOPY VARCHAR2,
                                   P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                   P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                   P_GROUP_ID   IN VARCHAR2 DEFAULT NULL,
                                   P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL) IS
      V_ERROR_MSG   VARCHAR2(1000);
      V_RETCODE     VARCHAR2(10);
      L_RUNNING_CNT NUMBER;
      L_TOTAL_CNT   NUMBER := 0;
      L_ERROR_CNT   NUMBER := 0;
      L_OU_NAME     VARCHAR2(240);
      L_LOCK_STATUS VARCHAR2(1);
      L_LOCK_MSG    VARCHAR2(4000);
      L_LOCK_COUNT  NUMBER := 0;
      L_INIT_STATUS VARCHAR2(1);
      L_INIT_MSG    VARCHAR2(4000);
      L_LOCK_REQUEST_ID NUMBER;
      L_EFFECTIVE_BATCH_NAME VARCHAR2(50);
      L_DEBUG_FLAG VARCHAR2(1);
      L_SUCCESS_CNT NUMBER := 0;
      L_FINAL_ERROR_CNT NUMBER := 0;
      L_PENDING_CNT NUMBER := 0;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE NUMBER;

      -- 主处理只读取本请求已锁定、且公司编码能映射到 EBS OU 的发票头。
      -- H.ORG_ID 是 SHORT_CODE；HOU.ORGANIZATION_ID 才是 AP 接口和职责初始化需要的 ORG_ID。
      CURSOR C_REIMB_INVOICE IS
         SELECT H.INVOICE_INTERFACE_ID,
                HOU.ORGANIZATION_ID ORG_ID,
                H.ORG_ID COMPANY_CODE,
                H.INVOICE_NUM,
                H.BATCH_NAME,
                H.ATTRIBUTE15,
                H.INT_STATUS
           FROM CUX_REIMB_INVOICE_H H,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
            AND (L_COMPANY_CODE IS NULL OR H.ORG_ID = L_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR)
            AND H.OBJECT_VERSION_NUMBER = 2
            AND H.REQUEST_ID = L_LOCK_REQUEST_ID
            -- V1.7 2026-05-25 echizen_hua: GROUP_ID 改为可不传；参数为空时不再排除 H.GROUP_ID 为空的应付发票。
            AND (P_GROUP_ID IS NULL OR H.GROUP_ID = P_GROUP_ID)
            -- V1.4 2026-05-10 echizen_hua: 可空参数过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_INVOICE_NUM IS NULL AND H.INVOICE_NUM IS NOT NULL) OR H.INVOICE_NUM = P_INVOICE_NUM)
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE2),
                   H.INVOICE_NUM;
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL OR UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         L_COMPANY_CODE := NULL;
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '应付发票处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 应付发票，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_BATCH_NAME=' || P_BATCH_NAME ||
              '，P_GROUP_ID=' || P_GROUP_ID ||
              '，P_INVOICE_NUM=' || P_INVOICE_NUM, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行；范围请求与单公司请求的交叉冲突由行级锁处理。
      SELECT COUNT(1)
        INTO L_RUNNING_CNT
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R')
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
         AND NVL(CASE
                   WHEN FCR.ARGUMENT1 IS NULL OR
                        TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), '')) IS NULL OR
                        UPPER(TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))) = 'ALL' THEN
                    NULL
                   ELSE
                    TRIM(REPLACE(FCR.ARGUMENT1, CHR(0), ''))
                 END,
                 '#NULL#') = NVL(TO_CHAR(L_COMPANY_CODE), '#NULL#')
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_BATCH_NAME), '#NULL#')
         AND NVL(FCR.ARGUMENT3, '#NULL#') = NVL(TO_CHAR(P_GROUP_ID), '#NULL#')
         AND NVL(FCR.ARGUMENT4, '#NULL#') = NVL(TO_CHAR(P_INVOICE_NUM), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      L_LOCK_REQUEST_ID := GET_REIMB_LOCK_REQUEST_ID;
      L_DEBUG_FLAG := CASE
                         WHEN UPPER(NVL(FND_PROFILE.VALUE('CUX_HEC_PROCESS_DEBUG'), 'N')) = 'Y' THEN
                          'Y'
                         ELSE
                          'N'
                      END;

      -- 2. 按调试开关输出请求参数；默认精简日志，调试开启时输出完整参数块。
      IF L_DEBUG_FLAG = 'Y' THEN
         BEGIN
            SELECT NAME
              INTO L_OU_NAME
              FROM HR_OPERATING_UNITS HOU
             -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
             WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = L_COMPANY_CODE;
         EXCEPTION
            WHEN OTHERS THEN
               L_OU_NAME := NULL;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求ID：' || TO_CHAR(L_LOCK_REQUEST_ID), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '批名：' || NVL(P_BATCH_NAME, '空'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '业务实体：' || NVL(L_OU_NAME, '按单据公司编码自动匹配'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'HEC来源：' || G_DOC_SOURCE, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'GROUP_ID：' || NVL(P_GROUP_ID, '空'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '发票号码：' || NVL(P_INVOICE_NUM, '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
      ELSE
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数摘要：REQUEST_ID=' || TO_CHAR(L_LOCK_REQUEST_ID) ||
                                                      '，公司编码=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
                                                      '，批名=' || NVL(P_BATCH_NAME, '空') ||
                                                      '，GROUP_ID=' || NVL(P_GROUP_ID, '空') ||
                                                      '，发票号码=' || NVL(P_INVOICE_NUM, '全部') ||
                                                      '，DEBUG=N', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 3. 先锁定当前请求可处理的 NEW 数据，后续主游标只读取本请求 REQUEST_ID 锁定的数据。
      FREEZE_REIMB_INVOICE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                X_MSG_DATA      => L_LOCK_MSG,
                                X_LOCK_COUNT    => L_LOCK_COUNT,
                                P_COMPANY_CODE  => L_COMPANY_CODE,
                                P_GROUP_ID      => P_GROUP_ID,
                                P_INVOICE_NUM   => P_INVOICE_NUM);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- V1.2 2026-05-06 echizen_hua: 锁定失败返回前统一走专用方法释放本请求锁定。
         RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID => NULL,
                                     P_RELEASE_MSG          => 'HEC 应付发票锁定失败，释放本请求锁定');
         RETURN;
      END IF;

      -- 4. 遍历本请求锁定的发票头，游标已按公司编码排序；每张发票按自身 OU 初始化职责。
      FOR R_REIMB_INVOICE IN C_REIMB_INVOICE LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;
         V_RETCODE   := '0';

         -- 4.1 每张应付发票使用固定分隔日志，方便并发请求输出中区分单据明细。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                      '张应付发票' ||
                                                      R_REIMB_INVOICE.INVOICE_NUM ||
                                                      '开始处理====================',
                                             P_PACKAGE_NAME => G_PKG_NAME);
         IF L_DEBUG_FLAG = 'Y' THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'INVOICE_INTERFACE_ID=' || TO_CHAR(R_REIMB_INVOICE.INVOICE_INTERFACE_ID), P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'INVOICE_NUM=' || R_REIMB_INVOICE.INVOICE_NUM, P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'COMPANY_CODE=' || TO_CHAR(R_REIMB_INVOICE.COMPANY_CODE), P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'ORG_ID=' || TO_CHAR(R_REIMB_INVOICE.ORG_ID), P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理应付发票：第' || TO_CHAR(L_TOTAL_CNT) ||
                                                          '张，INVOICE_NUM=' || R_REIMB_INVOICE.INVOICE_NUM,
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- V2.1 2026-06-16 echizen_hua: BATCH_NAME 两边为空时参考预付款发票生成 YYYYMM+公司编码+EMS 用户名作为 AP 导入批名。
         L_EFFECTIVE_BATCH_NAME := NVL(NVL(R_REIMB_INVOICE.BATCH_NAME,
                                           P_BATCH_NAME),
                                       TO_CHAR(SYSDATE, 'YYYYMM') ||
                                       TO_CHAR(R_REIMB_INVOICE.COMPANY_CODE) ||
                                       R_REIMB_INVOICE.ATTRIBUTE15);

         -- 4.2 AP 导入批名优先使用头表批名，其次使用参数批名；两者为空时沿用预付款自动批名口径。
         IF R_REIMB_INVOICE.BATCH_NAME IS NULL AND P_BATCH_NAME IS NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票批名为空，使用自动批名作为 AP 导入批名，INVOICE_NUM=' ||
                    R_REIMB_INVOICE.INVOICE_NUM || '，BATCH_NAME=' ||
                    L_EFFECTIVE_BATCH_NAME, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 4.3 按单据公司编码映射出的 OU 初始化 AP 职责，避免跨公司批量处理时上下文错用。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_REIMB_INVOICE.ORG_ID,
                              X_RETURN_STATUS => L_INIT_STATUS,
                              X_MSG_DATA      => L_INIT_MSG);

         IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            V_RETCODE   := '2';
            V_ERROR_MSG := '发票职责初始化失败，INVOICE_NUM=' ||
                           R_REIMB_INVOICE.INVOICE_NUM ||
                           '，COMPANY_CODE=' || R_REIMB_INVOICE.COMPANY_CODE ||
                           '，ORG_ID=' || R_REIMB_INVOICE.ORG_ID ||
                           '，错误：' || L_INIT_MSG;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            UPDATE_INVOICE_STATUS(P_INVOICE_INTERFACE_ID => R_REIMB_INVOICE.INVOICE_INTERFACE_ID,
                                  P_RETURN_STA          => G_STATUS_ERROR,
                                  P_RETURN_CODE         => 'INIT_RESP_ERROR',
                                  P_RETURN_MES          => V_ERROR_MSG,
                                  P_LOCK_REQUEST_ID     => L_LOCK_REQUEST_ID,
                                  P_DO_COMMIT           => 'Y');
         ELSE
            -- 4.3.1 职责初始化成功的发票进入 AP 发票生成、验证、付款计划和预付款核销链路。
            V_ERROR_MSG := '开始导入发票:' || R_REIMB_INVOICE.INVOICE_NUM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

            PROCESS_ONE_REIMB_INVOICE(RETCODE                => V_RETCODE,
                                      ERRBUF                 => V_ERROR_MSG,
                                      P_ORG_ID               => R_REIMB_INVOICE.ORG_ID,
                                      P_INVOICE_INTERFACE_ID => R_REIMB_INVOICE.INVOICE_INTERFACE_ID,
                                      P_BATCH_NAME           => L_EFFECTIVE_BATCH_NAME,
                                      P_LOCK_REQUEST_ID      => L_LOCK_REQUEST_ID);

            -- 4.3.2 V4.7 防跨单雪崩：单张发票处理结束（含异常/早退路径）后兜底清空 PO_SESSION_GT，确保下一张发票从空表起步。
            CLEAN_PO_SESSION_GT(P_SCENE                => 'AFTER_PROCESS_ONE_INVOICE',
                                P_INVOICE_INTERFACE_ID => R_REIMB_INVOICE.INVOICE_INTERFACE_ID,
                                P_INVOICE_NUM          => R_REIMB_INVOICE.INVOICE_NUM);

            IF NVL(V_RETCODE, '0') <> '0' THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
            END IF;
         END IF;

         -- 4.4 单张应付发票处理结束时输出同款分隔日志，保留返回码便于快速定位失败单据。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                      '张应付发票' ||
                                                      R_REIMB_INVOICE.INVOICE_NUM ||
                                                      '处理结束====================',
                                             P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                      NVL(V_RETCODE, '0'),
                                             P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 5. 没有可处理数据时补充锁定结果，方便并发日志中定位是条件无数据还是已被其他请求锁定。
      IF L_TOTAL_CNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '锁定记录数：' || TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的数据可供处理，或数据已被其他请求锁定', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 6.1 主游标结束后仍停留在 NEW 的锁定行，统一转 ERROR，避免并发请求成功但明细仍显示处理中。
      UPDATE CUX_REIMB_INVOICE_H H
         SET H.INT_STATUS        = G_STATUS_ERROR,
             H.INT_CODE          = 'NO_PROCESS_RESULT',
             H.INT_MES           = SUBSTRB('应付发票处理结束时仍未生成结果，可能原因：OU/发票号/分组等条件未命中处理游标，请检查接口数据',
                                           1,
                                           500),
             H.LAST_UPDATE_DATE  = SYSDATE,
             H.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
             H.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
       WHERE H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID
         AND H.INT_STATUS = G_STATUS_NEW;

      L_PENDING_CNT := SQL%ROWCOUNT;
      IF L_PENDING_CNT > 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票处理完成后存在未生成结果的锁定行，已回写失败，数量=' ||
                  TO_CHAR(L_PENDING_CNT) ||
                  '，LOCK_REQUEST_ID=' || TO_CHAR(L_LOCK_REQUEST_ID),
                  P_MODULE => 'PROCESS_REIMB_INVOICE',
                  P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'PROCESS_REIMB_INVOICE',
                  P_REASON => '应付发票未完成锁定行回写失败');
      END IF;

      -- 6.2 按本请求锁定行的最终状态统计结果，避免只按过程变量判断导致部分成功场景返回码过重。
      SELECT NVL(SUM(CASE
                        WHEN H.INT_STATUS = G_STATUS_COMPLETE THEN
                         1
                        ELSE
                         0
                     END),
                 0),
             NVL(SUM(CASE
                        WHEN H.INT_STATUS IN (G_STATUS_ERROR,
                                              G_STATUS_IMPORT_SUCCESS,
                                              G_STATUS_VALIDATE_FAILED) THEN
                         1
                        ELSE
                         0
                     END),
                 0)
        INTO L_SUCCESS_CNT,
             L_FINAL_ERROR_CNT
        FROM CUX_REIMB_INVOICE_H H
       WHERE H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 6.3 汇总本次请求成功/失败数量，返回码按 0=成功、1=部分失败、2=全部失败或流程错误。
      IF L_FINAL_ERROR_CNT > 0 AND L_SUCCESS_CNT > 0 THEN
         RETCODE := '1';
         ERRBUF  := 'HEC 应付发票处理完成，部分记录失败，成功=' ||
                    TO_CHAR(L_SUCCESS_CNT) ||
                    '，失败=' || TO_CHAR(L_FINAL_ERROR_CNT);
      ELSIF L_FINAL_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 应付发票处理完成，全部记录失败，成功=0，失败=' ||
                    TO_CHAR(L_FINAL_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 应付发票处理完成，成功=' || TO_CHAR(L_SUCCESS_CNT) || '，失败=0';
      END IF;

      -- 7. 正常结束统一释放本请求剩余锁定记录，已处理完成的业务状态不在解锁方法中覆盖。
      RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID => NULL,
                                  P_RELEASE_MSG          => 'HEC 应付发票流程结束，释放本请求锁定');

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 8. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         RETCODE := '2';
         ERRBUF  := 'HEC 应付发票处理异常：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         BEGIN
            RELEASE_REIMB_INVOICE_LOCK(P_INVOICE_INTERFACE_ID => NULL,
                                        P_RELEASE_MSG          => 'HEC 应付发票异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常退出时释放 HEC 应付发票锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_REIMB_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_REIMB_INVOICE;

END CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG;
/
