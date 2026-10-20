CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 付款计划业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责付款计划锁定、创建、更新与并发入口处理。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出付款计划流程。
   *     V1.1     2026-07-16  echizen_hua      CREATE 非冻结行物理合并；汇总校验改合并金额。
   *     V1.2     2026-07-21  echizen_hua      FREEZE/RELEASE/后置创建支持传入 LOCK_REQUEST_ID；锁号优先实时 CONC_REQUEST_ID。
   *     V1.3     2026-08-03  echizen_hua      主入口公司编码 ALL 视为显式全公司范围，不再触发空参全量护栏。
   *     V1.4     2026-08-03  echizen_hua      CREATE 非冻结合并 ATTRIBUTE2 超长改为按 SOURCE_ID 边界截断，截断明细记日志。
   *     V1.5     2026-08-12  echizen_hua      抵充货款路径二：UPDATE 流程关联前期发票时按供应商名自动匹配写客户编码（仅空值、唯一命中才写）。
   *     V1.5.1   2026-08-13  echizen_hua      噪声值 '0' 归一与收款请求包 V1.3.3 口径对齐。
   *     V1.5.2   2026-08-13  echizen_hua      客户编码写入改为自治事务 WRITE_DEDPAY_CUSTOMER_CODE，解耦外层回滚。
   *     V1.6     2026-08-20  echizen_hua      新增 CPS.APS_PAYMENT_NUM 单票关联，覆盖 CREATE、普通 UPDATE、拆分和冻结转付款；UPDATE2 不维护单值。
   *     V1.7     2026-08-31  echizen_hua      发票后置创建付款计划优化：增加并发锁重试与强制接管机制（TAKEOVER_PAY_SCHEDULE_LOCK），防止被定时任务并发锁定后静默跳过。
   *     V1.8     2026-09-22  liguanhua        支持负数发票/冲销报销单放行负数付款计划。
   *     V1.9     2026-10-09  liguanhua        合并多冻结行级联贪心扣减解冻（方案二）；CUR_UPD_SCHEDULE_LINES 游标增加按接口行金额从大到小排序。
   *     V2.0     2026-10-20  echizen_hua      修正兜底 ERROR 不覆盖“锁定处理中”占位消息；补齐 6 处 APS UPDATE 审计列维护。
   *===============================================================*/

   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF       OUT NOCOPY VARCHAR2,
                                       RETCODE      OUT NOCOPY VARCHAR2,
                                       P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                       P_USER        IN VARCHAR2 DEFAULT NULL,
                                       P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N',
                                       P_MAX_ROWS    IN NUMBER DEFAULT NULL);
   PROCEDURE PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF       OUT NOCOPY VARCHAR2,
                                          RETCODE      OUT NOCOPY VARCHAR2,
                                          P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                          P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                          P_USER        IN VARCHAR2 DEFAULT NULL);
   PROCEDURE PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                                            X_RETURN_MSG    OUT VARCHAR2,
                                            X_ERR_COUNT     OUT NUMBER,
                                            P_COMPANY_CODE  IN NUMBER,
                                            P_ORG_ID        IN NUMBER,
                                            P_INVOICE_NUM   IN VARCHAR2,
                                            P_USER          IN VARCHAR2 DEFAULT NULL,
                                            P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL,
                                            P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);
   PROCEDURE CREATE_PAY_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                             P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL);
   PROCEDURE VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       IN VARCHAR2,
                                              P_DOC_TYPE      IN VARCHAR2,
                                              X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                              X_MSG_DATA      OUT NOCOPY VARCHAR2);
   PROCEDURE LOG_PAY_SCHEDULE_DML(P_ACTION      IN VARCHAR2,
                                  P_INVOICE_ID  IN NUMBER,
                                  P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                  P_AMOUNT      IN NUMBER DEFAULT NULL,
                                  P_CONTEXT     IN VARCHAR2 DEFAULT NULL);
   PROCEDURE BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      IN VARCHAR2,
                                            P_CONTEXT     IN VARCHAR2,
                                            P_INVOICE_ID  IN NUMBER,
                                            P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                            P_AMOUNT      IN NUMBER DEFAULT NULL,
                                            P_SNAPSHOT_STAGE IN VARCHAR2 DEFAULT 'BEFORE');
   PROCEDURE FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                       X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                       X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                       P_COMPANY_CODE  IN NUMBER,
                                       P_INVOICE_NUM   IN VARCHAR2,
                                       P_USER          IN VARCHAR2,
                                       P_MAX_ROWS      IN NUMBER DEFAULT NULL,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);
   PROCEDURE TAKEOVER_PAY_SCHEDULE_LOCK(X_RETURN_STATUS   OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA        OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT      OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE    IN NUMBER,
                                        P_INVOICE_NUM     IN VARCHAR2,
                                        P_USER            IN VARCHAR2,
                                        P_LOCK_REQUEST_ID IN NUMBER);
   PROCEDURE RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);
   /* V1.5.2 抵充货款路径二：自治事务写 AP 发票客户编码（ATTRIBUTE15），
      仅空值/噪声值 '0' 可写，已有真实客户编码不覆盖；写入立即提交，不受外层回滚影响。 */
   PROCEDURE WRITE_DEDPAY_CUSTOMER_CODE(P_INVOICE_ID   IN NUMBER,
                                        P_INVOICE_NUM  IN VARCHAR2,
                                        P_CUST_CODE    IN VARCHAR2);

END CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 付款计划业务流实现。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        Created
   *     V1.8     2026-09-22  liguanhua        支持负数发票/冲销报销单放行负数付款计划
   *     V1.9     2026-10-09  liguanhua        合并多冻结行级联贪心扣减解冻（方案二）；CUR_UPD_SCHEDULE_LINES 游标增加按接口行金额从大到小排序。
   *     V2.0     2026-10-20  echizen_hua      修正兜底 ERROR 不覆盖“锁定处理中”占位消息；补齐 6 处 APS UPDATE 审计列维护。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG';
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DOC_SOURCE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_STATUS_NEW      CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_NEW;
   G_STATUS_COMPLETE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_STATUS_ERROR    CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_ERROR;
   G_PAY_STATUS_UNPROCESS        CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_UNPROCESS;
   G_PAY_STATUS_SUCCESS          CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_SUCCESS;
   G_PAY_STATUS_FAILED           CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_FAILED;
   G_PAY_STATUS_LEGACY_UNPROCESS CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_LEGACY_UNPROCESS;
   G_PAY_STATUS_LEGACY_SUCCESS   CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_LEGACY_SUCCESS;
   G_PAY_STATUS_LEGACY_FAILED    CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_PAY_STATUS_LEGACY_FAILED;
   -- V2.0 2026-10-20 echizen_hua: FREEZE_PAY_SCHEDULE_DATA 写入的锁定占位消息前缀。
   --   兜底 ERROR 需要据此区分“本轮仅被锁定未处理”与“本轮已写入真实业务错误”，只覆盖前者。
   G_PAY_STATUS_LOCKING_PREFIX   CONSTANT VARCHAR2(30) := '锁定处理中';

   PROCEDURE LOG_PAY_SCHEDULE(P_MSG IN VARCHAR2) IS
   BEGIN
      -- 付款计划迁移逻辑保留原模块输出习惯，这里统一落到 HEC 工具包日志方法。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => P_MSG, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      -- 日志失败不能反向影响付款计划主流程，保持原包日志吞异常语义。
      WHEN OTHERS THEN
         NULL;
   END LOG_PAY_SCHEDULE;

   /*============================================================================
   Procedure :  WRITE_DEDPAY_CUSTOMER_CODE
   Purpose   :  自治事务：将供应商名称匹配到的客户编码写入 AP_INVOICES_ALL.ATTRIBUTE15。
                使用 PRAGMA AUTONOMOUS_TRANSACTION 确保写入立即提交，不受外层
                付款计划处理事务回滚影响（参照包内 FREEZE/RELEASE 同款模式）。
   V1.5.2    2026-08-13 echizen_hua  新增，解耦写入与付款计划处理事务
   ==============================================================================*/
   PROCEDURE WRITE_DEDPAY_CUSTOMER_CODE(P_INVOICE_ID   IN NUMBER,
                                        P_INVOICE_NUM  IN VARCHAR2,
                                        P_CUST_CODE    IN VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_ROWS NUMBER;
   BEGIN
      UPDATE AP_INVOICES_ALL AIA
         SET AIA.ATTRIBUTE15       = P_CUST_CODE,
             AIA.LAST_UPDATE_DATE  = SYSDATE,
             AIA.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
             AIA.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
       WHERE AIA.INVOICE_ID = P_INVOICE_ID
         AND (AIA.ATTRIBUTE15 IS NULL OR
              TRIM(TRANSLATE(AIA.ATTRIBUTE15, '0', ' ')) IS NULL);
      L_ROWS := SQL%ROWCOUNT;
      COMMIT;
      LOG_PAY_SCHEDULE('抵充货款关联客户编码写入完成（自治事务）：INVOICE_ID=' || P_INVOICE_ID ||
                       '，INVOICE_NUM=' || P_INVOICE_NUM ||
                       '，客户编码=' || P_CUST_CODE ||
                       '，影响行数=' || L_ROWS);
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         LOG_PAY_SCHEDULE('抵充货款关联客户编码自治事务写入异常（已回滚本自治事务，不影响主流程）：' ||
                          'INVOICE_NUM=' || P_INVOICE_NUM || '，错误：' || SQLERRM);
   END WRITE_DEDPAY_CUSTOMER_CODE;
   FUNCTION GET_PAY_SCHED_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID           NUMBER;
      L_LIVE_CONC_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   BEGIN
      -- 1. 优先实时并发请求号，避免包级 CONSTANT 在会话复用/跨包加载时冻结为 -1。
      IF NVL(L_LIVE_CONC_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := L_LIVE_CONC_REQUEST_ID;
      -- 2. 回退包级请求 ID（首次加载时的并发号）。
      ELSIF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 3. 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_PAY_SCHED_LOCK_REQUEST_ID;
   FUNCTION GET_REQUEST_ARGUMENT(P_PARAM_NAME IN VARCHAR2) RETURN VARCHAR2 IS
         L_ARGUMENT_POSITION NUMBER;
         L_VALUE             VARCHAR2(240);
      -- GET_REQUEST_ARGUMENT 根据 SRS 参数名称读取并发请求实参，解决 CHR(0) 空参数传递问题。
      BEGIN
         SELECT ARGUMENT_POSITION
           INTO L_ARGUMENT_POSITION
           FROM (SELECT FDFCU.END_USER_COLUMN_NAME,
                        ROW_NUMBER() OVER(ORDER BY FDFCU.COLUMN_SEQ_NUM,
                                                  FDFCU.APPLICATION_COLUMN_NAME) ARGUMENT_POSITION
                   FROM FND_CONCURRENT_PROGRAMS FCP,
                        FND_DESCR_FLEX_COL_USAGE_VL FDFCU
                  WHERE FDFCU.DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.' || FCP.CONCURRENT_PROGRAM_NAME
                    AND FCP.CONCURRENT_PROGRAM_NAME = 'CUX_PROCESS_DOC_HEC_PAY'
                    AND FDFCU.ENABLED_FLAG = 'Y')
          WHERE END_USER_COLUMN_NAME = P_PARAM_NAME;

         -- 动态读取 FND_CONCURRENT_REQUESTS.ARGUMENTn，n 来自 SRS 参数定义顺序。
         EXECUTE IMMEDIATE 'SELECT ARGUMENT' || L_ARGUMENT_POSITION ||
                           ' FROM FND_CONCURRENT_REQUESTS WHERE REQUEST_ID = :1'
            INTO L_VALUE
            USING FND_GLOBAL.CONC_REQUEST_ID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '读取付款计划并发参数，REQUEST_ID=' ||
                 FND_GLOBAL.CONC_REQUEST_ID || '，PARAM=' || P_PARAM_NAME ||
                 '，ARGUMENT_COLUMN=ARGUMENT' || L_ARGUMENT_POSITION ||
                 '，VALUE=' || NVL(L_VALUE, 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN L_VALUE;
      EXCEPTION
         WHEN OTHERS THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '读取付款计划并发参数失败，REQUEST_ID=' ||
                    FND_GLOBAL.CONC_REQUEST_ID || '，PARAM=' || P_PARAM_NAME ||
                    '，错误：' || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
            -- 返回当前计算或处理结果，供上层流程继续判断。
            RETURN NULL;
      END GET_REQUEST_ARGUMENT;
   FUNCTION GET_PAY_SCHED_CROSS_AMOUNT(P_INVOICE_NUMBER IN VARCHAR2,
                             P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                             P_SHORT_CODE     IN NUMBER,
                             P_UPDATE_FLAG    IN VARCHAR2,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) RETURN NUMBER IS
      L_CROSS_AMOUNT NUMBER;

   -- GET_PAY_SCHED_CROSS_AMOUNT 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      SELECT NVL(SUM(CPS.PAYMENT_AMOUNT), 0)
        INTO L_CROSS_AMOUNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (CPS.OBJECT_VERSION_NUMBER = 2 AND
             CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
         AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS, G_PAY_STATUS_LEGACY_SUCCESS);
      -- 返回当前计算或处理结果，供上层流程继续判断。
      RETURN L_CROSS_AMOUNT;
   END;

   /*===============================================================
     Program Name:   MATCH_APS_SOURCE_ID
     Author      :   echizen_hua
     Created     :   2026-07-16
     Purpose     :   判断 APS.ATTRIBUTE2 是否匹配接口 SOURCE_ID（支持多 SOURCE_ID 以-拼接）
     Parameters  :
                  in     P_ATTRIBUTE2   -- APS.ATTRIBUTE2
                  in     P_SOURCE_ID    -- 接口 SOURCE_ID
     Return      :   Y/N
     Description :   兼容单 SOURCE_ID 与 SOURCE1-SOURCE2-... 合并串的分段精确匹配。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-16   echizen_hua       Creation
   ===============================================================*/
   FUNCTION MATCH_APS_SOURCE_ID(P_ATTRIBUTE2 IN VARCHAR2,
                                P_SOURCE_ID  IN VARCHAR2) RETURN VARCHAR2 IS
   BEGIN
      -- 1. 空值直接不匹配。
      IF P_ATTRIBUTE2 IS NULL OR P_SOURCE_ID IS NULL THEN
         RETURN 'N';
      END IF;

      -- 2. 全等或按 - 分段边界匹配，避免 SOURCE_ID 子串误命中。
      IF P_ATTRIBUTE2 = P_SOURCE_ID
         OR P_ATTRIBUTE2 LIKE P_SOURCE_ID || '-%'
         OR P_ATTRIBUTE2 LIKE '%-' || P_SOURCE_ID || '-%'
         OR P_ATTRIBUTE2 LIKE '%-' || P_SOURCE_ID THEN
         RETURN 'Y';
      END IF;

      RETURN 'N';
   END MATCH_APS_SOURCE_ID;

   /*===============================================================
     Program Name:   WRITEBACK_CPS_APS_PAYMENT_NUM
     Author      :   echizen_hua
     Created     :   2026-08-20
     Purpose     :   将新生成或已解析的 APS 付款计划号精确回写到 CPS 接口行
     Parameters  :
                  in     P_INTERFACE_ID   -- CPS 接口行主键
                  in     P_PAYMENT_NUM    -- 同票 APS.PAYMENT_NUM
                  in     P_CONTEXT        -- 调用业务节点
     Return      :   无
     Description :   仅按 INTERFACE_ID 与 N_HEC 来源精确更新一行；影响行数不为 1
                     时立即报错，确保 APS 与 CPS 关联在同一事务内同进同退。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-20   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID IN NUMBER,
                                            P_PAYMENT_NUM  IN NUMBER,
                                            P_CONTEXT      IN VARCHAR2) IS
      L_ROW_COUNT NUMBER;
   BEGIN
      -- 1. 入参必须能唯一描述 CPS 接口行及同票 APS 付款计划号。
      IF P_INTERFACE_ID IS NULL OR P_PAYMENT_NUM IS NULL THEN
         RAISE_APPLICATION_ERROR(-20020,
            'APS_PAYMENT_NUM 回写入参为空，INTERFACE_ID=' ||
            NVL(TO_CHAR(P_INTERFACE_ID), 'NULL') || '，PAYMENT_NUM=' ||
            NVL(TO_CHAR(P_PAYMENT_NUM), 'NULL') || '，CONTEXT=' || P_CONTEXT);
      END IF;

      -- 2. 仅精确更新当前 N_HEC 接口行，不使用票号或 SOURCE_ID 批量回写。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.APS_PAYMENT_NUM = P_PAYMENT_NUM,
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE CPS.INTERFACE_ID = P_INTERFACE_ID
         AND CPS.SOURCE_CODE = G_DOC_SOURCE;

      L_ROW_COUNT := SQL%ROWCOUNT;
      LOG_PAY_SCHEDULE('CPS APS_PAYMENT_NUM 回写，CONTEXT=' || P_CONTEXT ||
                       '，INTERFACE_ID=' || P_INTERFACE_ID ||
                       '，PAYMENT_NUM=' || P_PAYMENT_NUM ||
                       '，影响行数=' || L_ROW_COUNT);

      -- 3. 0 行或多行均表示关联契约被破坏，禁止带着半成功状态继续提交。
      IF L_ROW_COUNT <> 1 THEN
         RAISE_APPLICATION_ERROR(-20021,
            'APS_PAYMENT_NUM 精确回写影响行数必须为1，实际=' || L_ROW_COUNT ||
            '，INTERFACE_ID=' || P_INTERFACE_ID ||
            '，PAYMENT_NUM=' || P_PAYMENT_NUM || '，CONTEXT=' || P_CONTEXT);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         LOG_PAY_SCHEDULE('CPS APS_PAYMENT_NUM 回写失败，CONTEXT=' || P_CONTEXT ||
                          '，INTERFACE_ID=' || NVL(TO_CHAR(P_INTERFACE_ID), 'NULL') ||
                          '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'NULL') ||
                          '，错误：' || SQLCODE || SQLERRM ||
                          '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END WRITEBACK_CPS_APS_PAYMENT_NUM;

   /*===============================================================
     Program Name:   RESOLVE_APS_PAYMENT_NUM
     Author      :   echizen_hua
     Created     :   2026-08-20
     Purpose     :   为有明确发票号的 UPDATE 接口行解析唯一 APS 付款计划号
     Parameters  :
                  in     P_INTERFACE_ID          -- 当前 CPS 接口行主键
                  in     P_INVOICE_ID            -- AP 发票主键
                  in     P_EXPENSE_DOC_NUM       -- CPS 发票号
                  in     P_VENDOR_ID             -- CPS 供应商主键
                  in     P_SHORT_CODE            -- CPS 公司编码
                  in     P_PLANNED_PAYMENT_ID     -- 原 CREATE CPS.SOURCE_ID
                  in     P_CURRENT_PAYMENT_NUM    -- 当前 CPS 已保存的 APS 付款计划号
                  out    X_PAYMENT_NUM            -- 唯一解析出的 APS 付款计划号
                  out    X_RESOLVE_MODE           -- CURRENT_CPS/PRIOR_CPS/LEGACY_ATTR2
     Return      :   无
     Description :   优先当前 CPS 字段，其次按 PLANNED_PAYMENT_ID 反查原 CREATE CPS，
                     最后兼容 APS.ATTRIBUTE2；多命中、冲突或无命中均封闭失败。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-20   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE RESOLVE_APS_PAYMENT_NUM(P_INTERFACE_ID       IN NUMBER,
                                     P_INVOICE_ID         IN NUMBER,
                                     P_EXPENSE_DOC_NUM    IN VARCHAR2,
                                     P_VENDOR_ID          IN NUMBER,
                                     P_SHORT_CODE         IN NUMBER,
                                     P_PLANNED_PAYMENT_ID IN VARCHAR2,
                                     P_CURRENT_PAYMENT_NUM IN NUMBER,
                                     X_PAYMENT_NUM        OUT NUMBER,
                                     X_RESOLVE_MODE       OUT VARCHAR2) IS
      L_CURRENT_APS_COUNT NUMBER := 0;
      L_PRIOR_ROW_COUNT   NUMBER := 0;
      L_PRIOR_DISTINCT_COUNT NUMBER := 0;
      L_PRIOR_PAYMENT_NUM NUMBER;
      L_LEGACY_COUNT      NUMBER := 0;
      L_LEGACY_PAYMENT_NUM NUMBER;
   BEGIN
      X_PAYMENT_NUM  := NULL;
      X_RESOLVE_MODE := NULL;

      -- 1. 当前 CPS 已有新字段时，先验证它在当前发票内唯一存在。
      IF P_CURRENT_PAYMENT_NUM IS NOT NULL THEN
         SELECT COUNT(*)
           INTO L_CURRENT_APS_COUNT
           FROM AP_PAYMENT_SCHEDULES_ALL APS
          WHERE APS.INVOICE_ID = P_INVOICE_ID
            AND APS.PAYMENT_NUM = P_CURRENT_PAYMENT_NUM;

         IF L_CURRENT_APS_COUNT <> 1 THEN
            RAISE_APPLICATION_ERROR(-20022,
               '当前 CPS.APS_PAYMENT_NUM 未在同票唯一命中 APS，INTERFACE_ID=' ||
               P_INTERFACE_ID || '，INVOICE_ID=' || P_INVOICE_ID ||
               '，PAYMENT_NUM=' || P_CURRENT_PAYMENT_NUM ||
               '，命中数=' || L_CURRENT_APS_COUNT);
         END IF;

         X_PAYMENT_NUM  := P_CURRENT_PAYMENT_NUM;
         X_RESOLVE_MODE := 'CURRENT_CPS';
      END IF;

      -- 2. 当前字段为空时，按 PLANNED_PAYMENT_ID 精确反查同票原 CREATE CPS。
      IF X_PAYMENT_NUM IS NULL AND P_PLANNED_PAYMENT_ID IS NOT NULL THEN
         SELECT COUNT(*),
                COUNT(DISTINCT CPS.APS_PAYMENT_NUM),
                MIN(CPS.APS_PAYMENT_NUM)
           INTO L_PRIOR_ROW_COUNT,
                L_PRIOR_DISTINCT_COUNT,
                L_PRIOR_PAYMENT_NUM
           FROM CUX_PAYMENT_SCHEDULES CPS
          WHERE CPS.SOURCE_CODE = G_DOC_SOURCE
            AND CPS.SOURCE_ID = P_PLANNED_PAYMENT_ID
            AND CPS.EXPENSE_DOC_NUM = P_EXPENSE_DOC_NUM
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = 'N';

         IF L_PRIOR_ROW_COUNT > 1 OR L_PRIOR_DISTINCT_COUNT > 1 THEN
            RAISE_APPLICATION_ERROR(-20023,
               'PLANNED_PAYMENT_ID 反查原 CREATE CPS 非唯一，INTERFACE_ID=' ||
               P_INTERFACE_ID || '，PLANNED_PAYMENT_ID=' || P_PLANNED_PAYMENT_ID ||
               '，记录数=' || L_PRIOR_ROW_COUNT ||
               '，付款计划号数=' || L_PRIOR_DISTINCT_COUNT);
         ELSIF L_PRIOR_ROW_COUNT = 1 AND L_PRIOR_PAYMENT_NUM IS NOT NULL THEN
            X_PAYMENT_NUM  := L_PRIOR_PAYMENT_NUM;
            X_RESOLVE_MODE := 'PRIOR_CPS';
         END IF;
      END IF;

      -- 3. 查询历史 ATTR2 兼容关联；新旧关联同时存在时必须一致。
      IF P_PLANNED_PAYMENT_ID IS NOT NULL THEN
         SELECT COUNT(DISTINCT APS.PAYMENT_NUM), MIN(APS.PAYMENT_NUM)
           INTO L_LEGACY_COUNT, L_LEGACY_PAYMENT_NUM
           FROM AP_PAYMENT_SCHEDULES_ALL APS
          WHERE APS.INVOICE_ID = P_INVOICE_ID
            AND (APS.ATTRIBUTE2 = P_PLANNED_PAYMENT_ID
             OR APS.ATTRIBUTE2 LIKE P_PLANNED_PAYMENT_ID || '-%'
             OR APS.ATTRIBUTE2 LIKE '%-' || P_PLANNED_PAYMENT_ID || '-%'
             OR APS.ATTRIBUTE2 LIKE '%-' || P_PLANNED_PAYMENT_ID);

         IF L_LEGACY_COUNT > 1 THEN
            RAISE_APPLICATION_ERROR(-20024,
               'APS.ATTRIBUTE2 历史关联命中多个付款计划，INTERFACE_ID=' ||
               P_INTERFACE_ID || '，INVOICE_ID=' || P_INVOICE_ID ||
               '，PLANNED_PAYMENT_ID=' || P_PLANNED_PAYMENT_ID ||
               '，命中数=' || L_LEGACY_COUNT);
         ELSIF X_PAYMENT_NUM IS NOT NULL AND L_LEGACY_COUNT = 1
            AND X_PAYMENT_NUM <> L_LEGACY_PAYMENT_NUM THEN
            RAISE_APPLICATION_ERROR(-20025,
               'APS_PAYMENT_NUM 与 ATTRIBUTE2 历史关联冲突，INTERFACE_ID=' ||
               P_INTERFACE_ID || '，新字段=' || X_PAYMENT_NUM ||
               '，历史字段=' || L_LEGACY_PAYMENT_NUM);
         ELSIF X_PAYMENT_NUM IS NULL AND L_LEGACY_COUNT = 1 THEN
            X_PAYMENT_NUM  := L_LEGACY_PAYMENT_NUM;
            X_RESOLVE_MODE := 'LEGACY_ATTR2';
         END IF;
      END IF;

      -- 4. 所有路径均未解析到唯一 APS 时终止当前发票处理。
      IF X_PAYMENT_NUM IS NULL THEN
         RAISE_APPLICATION_ERROR(-20026,
            '未解析到唯一 APS 付款计划，INTERFACE_ID=' || P_INTERFACE_ID ||
            '，INVOICE_ID=' || P_INVOICE_ID ||
            '，PLANNED_PAYMENT_ID=' || NVL(P_PLANNED_PAYMENT_ID, 'NULL'));
      END IF;

      -- 4.1 原 CREATE CPS 保存的号码也必须在当前发票内唯一存在，防止陈旧指针参与更新。
      SELECT COUNT(*)
        INTO L_CURRENT_APS_COUNT
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = X_PAYMENT_NUM;

      IF L_CURRENT_APS_COUNT <> 1 THEN
         RAISE_APPLICATION_ERROR(-20027,
            '解析出的 APS 付款计划未在同票唯一存在，INTERFACE_ID=' ||
            P_INTERFACE_ID || '，INVOICE_ID=' || P_INVOICE_ID ||
            '，PAYMENT_NUM=' || X_PAYMENT_NUM ||
            '，RESOLVE_MODE=' || X_RESOLVE_MODE ||
            '，命中数=' || L_CURRENT_APS_COUNT);
      END IF;

      LOG_PAY_SCHEDULE('APS 付款计划号解析完成，INTERFACE_ID=' || P_INTERFACE_ID ||
                       '，INVOICE_ID=' || P_INVOICE_ID ||
                       '，PAYMENT_NUM=' || X_PAYMENT_NUM ||
                       '，RESOLVE_MODE=' || X_RESOLVE_MODE);
   EXCEPTION
      WHEN OTHERS THEN
         LOG_PAY_SCHEDULE('APS 付款计划号解析失败，INTERFACE_ID=' ||
                          NVL(TO_CHAR(P_INTERFACE_ID), 'NULL') ||
                          '，INVOICE_ID=' || NVL(TO_CHAR(P_INVOICE_ID), 'NULL') ||
                          '，PLANNED_PAYMENT_ID=' || NVL(P_PLANNED_PAYMENT_ID, 'NULL') ||
                          '，错误：' || SQLCODE || SQLERRM ||
                          '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END RESOLVE_APS_PAYMENT_NUM;

   /*===============================================================
     Program Name:   GET_PAY_SCHED_MERGE_AMOUNT
     Author      :   echizen_hua
     Created     :   2026-07-16
     Purpose     :   汇总同票非冻结未处理接口行付款金额
     Parameters  :
                  in     P_INVOICE_NUMBER
                  in     P_VENDOR_ID
                  in     P_SHORT_CODE
                  in     P_UPDATE_FLAG
                  in     P_LOCK_REQUEST_ID
     Return      :   合并付款金额
     Description :   排除 FROZEN_FLAG=Y 与已成功行，供 CREATE 合并前符号校验使用。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-16   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_PAY_SCHED_MERGE_AMOUNT(P_INVOICE_NUMBER IN VARCHAR2,
                                       P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                       P_SHORT_CODE     IN NUMBER,
                                       P_UPDATE_FLAG    IN VARCHAR2,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) RETURN NUMBER IS
      L_MERGE_AMOUNT NUMBER;
   BEGIN
      SELECT NVL(SUM(CPS.PAYMENT_AMOUNT), 0)
        INTO L_MERGE_AMOUNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
         AND NVL(CPS.FROZEN_FLAG, 'N') <> 'Y'
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (CPS.OBJECT_VERSION_NUMBER = 2 AND
             CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
         AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS, G_PAY_STATUS_LEGACY_SUCCESS);
      RETURN L_MERGE_AMOUNT;
   END GET_PAY_SCHED_MERGE_AMOUNT;

   PROCEDURE UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  OUT VARCHAR2,
                                   X_RETURN_MSG     OUT VARCHAR2,
                                   P_INVOICE_NUMBER IN VARCHAR2,
                                   P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                   P_SHORT_CODE     IN NUMBER,
                                   P_UPDATE_FLAG    IN VARCHAR2,
                                   P_STATUS_CODE    IN VARCHAR2,
                                   P_ERROR_MSG      IN VARCHAR2 DEFAULT NULL,
                                   P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      L_ROW_COUNT NUMBER := 0;
   -- UPDATE_PAY_SCHED_STATUS 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PAY_SCHEDULE',
                        P_STATUS => P_STATUS_CODE,
                        P_MODULE => 'UPDATE_PAY_SCHED_STATUS');
      LOG_PAY_SCHEDULE('回写付款计划中间表状态，INVOICE_NUMBER=' || P_INVOICE_NUMBER ||
                       '，VENDOR_ID=' || NVL(TO_CHAR(P_VENDOR_ID), 'ALL') ||
                       '，SHORT_CODE=' || P_SHORT_CODE ||
                       '，UPDATE_FLAG=' || P_UPDATE_FLAG ||
                       '，STATUS=' || P_STATUS_CODE ||
                       '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'));

      -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.INT_STATUS = P_STATUS_CODE,
             CPS.INT_MES    = P_ERROR_MSG,
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
         AND CPS.ORG_ID = P_SHORT_CODE
         AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (CPS.OBJECT_VERSION_NUMBER = 2 AND
             CPS.REQUEST_ID = P_LOCK_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      LOG_PAY_SCHEDULE('付款计划中间表状态回写完成，影响行数=' || L_ROW_COUNT ||
                       '，INVOICE_NUMBER=' || P_INVOICE_NUMBER);

      IF L_ROW_COUNT = 0 THEN
         LOG_PAY_SCHEDULE('付款计划中间表状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INVOICE_NUMBER=' ||
                          P_INVOICE_NUMBER ||
                          '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'));
      END IF;
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SUBSTR(SQLERRM, 1, 2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款计划中间表状态回写异常：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'UPDATE_PAY_SCHED_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
   END;

   PROCEDURE LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    IN NUMBER,
                                          X_RETURN_STATUS OUT VARCHAR2,
                                          X_MSG_DATA      OUT VARCHAR2) IS
      L_INVOICE_ID NUMBER;
   -- LOCK_AP_INVOICE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      SELECT AIA.INVOICE_ID
        INTO L_INVOICE_ID
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_ID = P_INVOICE_ID
         AND AIA.CANCELLED_DATE IS NULL
       FOR UPDATE NOWAIT;
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN NO_DATA_FOUND THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '发票不存在或已取消，不允许维护付款计划，INVOICE_ID=' || P_INVOICE_ID;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := CASE
                               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                               WHEN SQLCODE = -54 THEN
                                '锁定发票付款计划失败：发票正在被其他请求处理，请稍后重试，INVOICE_ID=' || P_INVOICE_ID || '，错误：' || SQLERRM
                               ELSE
                                '锁定发票付款计划失败，INVOICE_ID=' || P_INVOICE_ID || '，错误：' || SQLERRM
                            END;
   END LOCK_AP_INVOICE_PAY_SCHEDULE;
   PROCEDURE VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    IN NUMBER,
                                        P_PAYMENT_NUM   IN NUMBER DEFAULT NULL,
                                        P_ACTION_CODE   IN VARCHAR2,
                                        P_HANDLE_AMOUNT IN NUMBER DEFAULT NULL,
                                        X_RETURN_STATUS OUT VARCHAR2,
                                        X_MSG_DATA      OUT VARCHAR2) IS
      L_COUNT          NUMBER;
      L_PAID_COUNT     NUMBER := 0;
      L_PUSHED_COUNT   NUMBER := 0;
      L_AMOUNT_OK_COUNT NUMBER := 0;
   -- VALIDATE_PAY_SCHEDULE_EDIT 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      SELECT COUNT(1)
        INTO L_COUNT
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_ID = P_INVOICE_ID
         AND AIA.CANCELLED_DATE IS NULL;

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_COUNT = 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '发票不存在或已取消，不允许维护付款计划，INVOICE_ID=' || P_INVOICE_ID;
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN;
      END IF;

      /**
       * @Description
          v1.1 2026-05-10 19:30:00 合并付款计划已支付、已推资金和金额充足性校验，
                                  减少循环拆分时 AP_PAYMENT_SCHEDULES_ALL 重复访问次数。
       * @Author echizen_hua
       * @Date 2026-05-10 19:30:00
       **/
      SELECT NVL(SUM(CASE
                        WHEN NVL(APS.PAYMENT_STATUS_FLAG, 'N') = 'Y' THEN
                         1
                        ELSE
                         0
                     END), 0),
             NVL(SUM(CASE
                        WHEN NVL(APS.ATTRIBUTE1, 'N') <> 'N' THEN
                         1
                        ELSE
                         0
                     END), 0),
             NVL(SUM(CASE
                        -- 捕获当前处理节点异常，回滚未完成变更并回写错误信息。
                        WHEN P_PAYMENT_NUM IS NOT NULL AND NVL(P_HANDLE_AMOUNT, 0) > 0 AND
                             APS.PAYMENT_NUM = P_PAYMENT_NUM AND
                             APS.AMOUNT_REMAINING >= P_HANDLE_AMOUNT THEN
                         1
                        ELSE
                         0
                     END), 0)
        INTO L_PAID_COUNT,
             L_PUSHED_COUNT,
             L_AMOUNT_OK_COUNT
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND (P_PAYMENT_NUM IS NULL OR APS.PAYMENT_NUM = P_PAYMENT_NUM);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_PAID_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划已支付，不允许维护，INVOICE_ID=' || P_INVOICE_ID ||
                            '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL');
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN;
      END IF;

      IF L_PUSHED_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划已推送资金系统，不允许维护，INVOICE_ID=' || P_INVOICE_ID ||
                            '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL');
         RETURN;
      END IF;

      IF P_PAYMENT_NUM IS NOT NULL AND NVL(P_HANDLE_AMOUNT, 0) > 0 AND L_AMOUNT_OK_COUNT = 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '付款计划剩余金额不足，不允许拆分，INVOICE_ID=' || P_INVOICE_ID ||
                            '，PAYMENT_NUM=' || P_PAYMENT_NUM ||
                            '，HANDLE_AMOUNT=' || P_HANDLE_AMOUNT;
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '校验付款计划维护安全性失败，INVOICE_ID=' || P_INVOICE_ID ||
                            '，ACTION=' || P_ACTION_CODE || '，错误：' || SQLERRM;
   END VALIDATE_PAY_SCHEDULE_EDIT;
   /*===============================================================
     Program Name:   VALIDATE_PAY_SCHEDULE_SUMMARY
     Author      :   liguanhua
     Created     :   2026-07-16
     Purpose     :   校验付款计划合并后金额及方向安全性
     Parameters  :
                  in     P_INVOICE_ID     -- AP发票ID
                  out    X_RETURN_STATUS  -- 返回状态
                  out    X_MSG_DATA       -- 返回消息
     Return      :   无
     Description :   贷项或负数发票允许负数计划行，普通正数发票拦截负数合并金额。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-16   echizen_hua       Creation
     V1.1      2026-09-22   liguanhua         支持负数发票/冲销报销单放行负数付款计划
   ===============================================================*/
   PROCEDURE VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    IN NUMBER,
                                            X_RETURN_STATUS OUT VARCHAR2,
                                            X_MSG_DATA      OUT VARCHAR2) IS
      L_MERGE_GROSS    NUMBER;
      L_MERGE_REMAIN   NUMBER;
      L_INVOICE_TYPE_LOOKUP_CODE AP_INVOICES_ALL.INVOICE_TYPE_LOOKUP_CODE%TYPE;
      L_INVOICE_AMOUNT           NUMBER;
   -- VALIDATE_PAY_SCHEDULE_SUMMARY 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      -- 1. 贷项发票或发票本身金额为负数时（如负数报销单EXPENSE REPORT、MIXED冲销），允许负数付款计划；其余普通发票继续执行负数防护。
      SELECT MAX(AIA.INVOICE_TYPE_LOOKUP_CODE),
             NVL(MAX(AIA.INVOICE_AMOUNT), 0)
        INTO L_INVOICE_TYPE_LOOKUP_CODE,
             L_INVOICE_AMOUNT
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_ID = P_INVOICE_ID;

      IF L_INVOICE_TYPE_LOOKUP_CODE = 'CREDIT' OR L_INVOICE_AMOUNT < 0 THEN
         LOG_PAY_SCHEDULE('贷项或负数发票允许负数付款计划，INVOICE_ID=' || P_INVOICE_ID ||
                          '，INVOICE_TYPE_LOOKUP_CODE=' ||
                          L_INVOICE_TYPE_LOOKUP_CODE ||
                          '，INVOICE_AMOUNT=' || L_INVOICE_AMOUNT);
         RETURN;
      END IF;

      -- 2. V1.1 2026-07-16 echizen_hua: 非贷项不再按单行负数拦截；
      --    排除冻结行(HOLD_FLAG=Y)后，对非冻结付款计划金额合并再校验方向。
      SELECT NVL(SUM(CASE
                        WHEN NVL(APS.HOLD_FLAG, 'N') = 'Y' THEN
                         0
                        ELSE
                         NVL(APS.GROSS_AMOUNT, 0)
                     END),
                 0),
             NVL(SUM(CASE
                        WHEN NVL(APS.HOLD_FLAG, 'N') = 'Y' THEN
                         0
                        ELSE
                         NVL(APS.AMOUNT_REMAINING, 0)
                     END),
                 0)
        INTO L_MERGE_GROSS,
             L_MERGE_REMAIN
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID;

      LOG_PAY_SCHEDULE('非冻结付款计划合并金额，INVOICE_ID=' || P_INVOICE_ID ||
                       '，MERGE_GROSS=' || L_MERGE_GROSS ||
                       '，MERGE_REMAIN=' || L_MERGE_REMAIN);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_MERGE_GROSS < 0 OR L_MERGE_REMAIN < 0 THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := '非冻结付款计划合并金额为负，不允许提交，INVOICE_ID=' ||
                            P_INVOICE_ID || '，MERGE_GROSS=' || L_MERGE_GROSS ||
                            '，MERGE_REMAIN=' || L_MERGE_REMAIN;
      END IF;
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
          X_MSG_DATA      := '校验付款计划汇总失败，INVOICE_ID=' || P_INVOICE_ID || '，错误：' || SQLERRM;
   END VALIDATE_PAY_SCHEDULE_SUMMARY;
   PROCEDURE LOG_PAY_SCHEDULE_DML(P_ACTION      IN VARCHAR2,
                                  P_INVOICE_ID  IN NUMBER,
                                  P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                  P_AMOUNT      IN NUMBER DEFAULT NULL,
                                  P_CONTEXT     IN VARCHAR2 DEFAULT NULL) IS
   -- LOG_PAY_SCHEDULE_DML 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      LOG_PAY_SCHEDULE('AP_PAYMENT_SCHEDULES_ALL DML，ACTION=' || P_ACTION ||
                       '，INVOICE_ID=' || P_INVOICE_ID ||
                       '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'NULL') ||
                       '，AMOUNT=' || NVL(TO_CHAR(P_AMOUNT), 'NULL') ||
                       '，CONTEXT=' || NVL(P_CONTEXT, 'NULL'));
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END LOG_PAY_SCHEDULE_DML;
   PROCEDURE BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      IN VARCHAR2,
                                            P_CONTEXT     IN VARCHAR2,
                                            P_INVOICE_ID  IN NUMBER,
                                            P_PAYMENT_NUM IN NUMBER DEFAULT NULL,
                                            P_AMOUNT      IN NUMBER DEFAULT NULL,
                                            P_SNAPSHOT_STAGE IN VARCHAR2 DEFAULT 'BEFORE') IS
      L_ROW_COUNT  NUMBER := 0;
      L_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
   -- BACKUP_PAY_SCHEDULE_BEFORE_DML 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      INSERT INTO CUX_AP_PAY_SCHED_BAK
         (BACKUP_ID,
          BACKUP_DATE,
          REQUEST_ID,
          ACTION_CODE,
          CONTEXT_CODE,
          SNAPSHOT_STAGE,
          INVOICE_ID,
          PAYMENT_NUM,
          APS_ROWID,
          DUE_DATE,
          GROSS_AMOUNT,
          AMOUNT_REMAINING,
          INV_CURR_GROSS_AMOUNT,
          PAYMENT_STATUS_FLAG,
          HOLD_FLAG,
          ATTRIBUTE1,
          ATTRIBUTE2,
          ATTRIBUTE3,
          ATTRIBUTE4,
          CHANGE_AMOUNT,
          SNAPSHOT_DATA,
          CREATED_BY,
          CREATION_DATE,
          LAST_UPDATED_BY,
          LAST_UPDATE_DATE,
          LAST_UPDATE_LOGIN)
         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT CUX_AP_PAY_SCHED_BAK_S.NEXTVAL,
                SYSDATE,
                L_REQUEST_ID,
                SUBSTRB(P_ACTION, 1, 100),
                SUBSTRB(P_CONTEXT, 1, 100),
                SUBSTRB(NVL(P_SNAPSHOT_STAGE, 'BEFORE'), 1, 30),
                APS.INVOICE_ID,
                APS.PAYMENT_NUM,
                APS.ROWID,
                APS.DUE_DATE,
                APS.GROSS_AMOUNT,
                APS.AMOUNT_REMAINING,
                APS.INV_CURR_GROSS_AMOUNT,
                APS.PAYMENT_STATUS_FLAG,
                APS.HOLD_FLAG,
                APS.ATTRIBUTE1,
                APS.ATTRIBUTE2,
                APS.ATTRIBUTE3,
                APS.ATTRIBUTE4,
                P_AMOUNT,
                SUBSTRB('DUE_DATE=' || TO_CHAR(APS.DUE_DATE, 'YYYY-MM-DD') ||
                        ';GROSS_AMOUNT=' || APS.GROSS_AMOUNT ||
                        ';AMOUNT_REMAINING=' || APS.AMOUNT_REMAINING ||
                        ';INV_CURR_GROSS_AMOUNT=' || APS.INV_CURR_GROSS_AMOUNT ||
                        ';PAYMENT_STATUS_FLAG=' || APS.PAYMENT_STATUS_FLAG ||
                        ';HOLD_FLAG=' || APS.HOLD_FLAG ||
                        ';ATTRIBUTE1=' || APS.ATTRIBUTE1 ||
                        ';ATTRIBUTE2=' || APS.ATTRIBUTE2 ||
                        ';ATTRIBUTE3=' || APS.ATTRIBUTE3 ||
                        ';ATTRIBUTE4=' || APS.ATTRIBUTE4 ||
                        ';CHANGE_AMOUNT=' || P_AMOUNT,
                        1,
                        4000),
                FND_GLOBAL.USER_ID,
                SYSDATE,
                FND_GLOBAL.USER_ID,
                SYSDATE,
                FND_GLOBAL.LOGIN_ID
           FROM AP_PAYMENT_SCHEDULES_ALL APS
          WHERE APS.INVOICE_ID = P_INVOICE_ID
            AND (P_PAYMENT_NUM IS NULL OR APS.PAYMENT_NUM = P_PAYMENT_NUM);

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      LOG_PAY_SCHEDULE('付款计划DML前快照完成，ACTION=' || P_ACTION ||
                       '，STAGE=' || NVL(P_SNAPSHOT_STAGE, 'BEFORE') ||
                       '，CONTEXT=' || P_CONTEXT ||
                       '，INVOICE_ID=' || P_INVOICE_ID ||
                       '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL') ||
                       '，快照行数=' || L_ROW_COUNT);
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         LOG_PAY_SCHEDULE('付款计划DML前快照失败，ACTION=' || P_ACTION ||
                          '，STAGE=' || NVL(P_SNAPSHOT_STAGE, 'BEFORE') ||
                          '，CONTEXT=' || P_CONTEXT ||
                          '，INVOICE_ID=' || P_INVOICE_ID ||
                          '，PAYMENT_NUM=' || NVL(TO_CHAR(P_PAYMENT_NUM), 'ALL') ||
                          '，错误：' || SQLCODE || SQLERRM ||
                          '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END BACKUP_PAY_SCHEDULE_BEFORE_DML;
   PROCEDURE FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                       X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                       X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                       P_COMPANY_CODE  IN NUMBER,
                                       P_INVOICE_NUM   IN VARCHAR2,
                                       P_USER          IN VARCHAR2,
                                       P_MAX_ROWS      IN NUMBER DEFAULT NULL,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
       TYPE T_INTERFACE_ID_TBL IS TABLE OF CUX_PAYMENT_SCHEDULES.INTERFACE_ID%TYPE INDEX BY PLS_INTEGER;

       L_INTERFACE_IDS   T_INTERFACE_ID_TBL;
       -- V1.2 2026-07-21 echizen_hua: 允许调用方传入锁请求号，避免跨包首次加载时 CONC_REQUEST_ID 漂移
       L_LOCK_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PAY_SCHED_LOCK_REQUEST_ID);
       L_LOCK_ARRAY_SIZE NUMBER := 200;
       L_LOCK_LOOP_BOOL  BOOLEAN;
       L_FETCH_LIMIT     NUMBER;
       L_EFFECTIVE_MAX_ROWS NUMBER;
       PRAGMA AUTONOMOUS_TRANSACTION;

        CURSOR CUR_LOCK_PAY IS
         SELECT CPS.INTERFACE_ID
             FROM CUX_PAYMENT_SCHEDULES CPS
            WHERE (P_COMPANY_CODE IS NULL OR
                 /**
                  * @Description
                     v1.3 2026-05-09 12:55:00 CUX_PAYMENT_SCHEDULES.ORG_ID 与 P_COMPANY_CODE 均为 NUMBER，
                                             改为数字等值条件，避免对中间表列做 TO_CHAR 影响索引选择。
                  * @Author echizen_hua
                  * @Date 2026-05-09 12:55:00
                  **/
                 CPS.ORG_ID = P_COMPANY_CODE)
             -- 1.1 付款计划处理仅锁定 HEC 来源数据，避免处理其它来源接口行。
             AND CPS.SOURCE_CODE = G_DOC_SOURCE
             AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
             AND NVL(CPS.OBJECT_VERSION_NUMBER, 1) <> 2
             -- V1.4 2026-05-10 echizen_hua: 付款计划锁定使用显式 OR 判断，替代 EXPENSE_DOC_NUM = NVL(P, EXPENSE_DOC_NUM)，并保留参数为空时只处理有单号数据的原语义。
             AND ((((P_INVOICE_NUM IS NULL AND CPS.EXPENSE_DOC_NUM IS NOT NULL) OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)
                  AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                         G_PAY_STATUS_FAILED,
                                         G_PAY_STATUS_LEGACY_UNPROCESS,
                                         G_PAY_STATUS_LEGACY_FAILED)
                  AND CPS.UPDATE_FLAG IN ('N', 'Y')
                  AND CPS.EXPENSE_DOC_NUM IS NOT NULL)
               OR (P_INVOICE_NUM IS NULL
                  /**
                   * @Description
                      v1.2 2026-05-09 10:30:00 无发票号更新付款计划允许 FAILED 状态重跑；
                                              与 CREATE/UPDATE 付款计划分支的错误重跑口径保持一致。
                   * @Author echizen_hua
                   * @Date 2026-05-09 10:30:00
                   **/
                  AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                         G_PAY_STATUS_FAILED,
                                         G_PAY_STATUS_LEGACY_UNPROCESS,
                                         G_PAY_STATUS_LEGACY_FAILED)
                  AND CPS.UPDATE_FLAG = 'Y'
                  AND CPS.EXPENSE_DOC_NUM IS NULL))
           FOR UPDATE NOWAIT;
    BEGIN
       X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
       X_MSG_DATA      := NULL;
       X_LOCK_COUNT    := 0;

      LOG_PAY_SCHEDULE('开始锁定 HEC 付款计划数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
                       '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                       '，P_USER=' || P_USER ||
                       '，P_MAX_ROWS=' || NVL(TO_CHAR(P_MAX_ROWS), 'NULL') ||
                       '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);

       /**
        * @Description
           v1.2 2026-05-09 12:45:00 付款计划锁定阶段增加 P_MAX_ROWS 批量上限；
                                   默认 NULL 不限量，传入非正数时不锁定数据，避免误批量处理。
        * @Author echizen_hua
        * @Date 2026-05-09 12:45:00
        **/
       IF P_MAX_ROWS IS NOT NULL THEN
          L_EFFECTIVE_MAX_ROWS := TRUNC(P_MAX_ROWS);
       END IF;

       IF P_MAX_ROWS IS NOT NULL AND L_EFFECTIVE_MAX_ROWS <= 0 THEN
          LOG_PAY_SCHEDULE('付款计划 P_MAX_ROWS 非正数，本次不锁定数据，P_MAX_ROWS=' ||
                           P_MAX_ROWS || '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);
          COMMIT;
          RETURN;
       END IF;

       -- 1. 按原付款计划三段主逻辑的并集锁定数据：
       --    UPDATE_FLAG=N 创建付款计划；UPDATE_FLAG=Y 且有发票号更新付款计划；
       --    UPDATE_FLAG=Y 且无发票号按供应商余额拆分付款计划。
       -- V1.1 2026-05-09 echizen_hua: 改为分批 FETCH + FORALL 锁定，
       -- 避免一次性 BULK COLLECT 大量付款计划数据造成 PGA 压力。
       OPEN CUR_LOCK_PAY;
       LOOP
          L_FETCH_LIMIT := L_LOCK_ARRAY_SIZE;
          IF P_MAX_ROWS IS NOT NULL THEN
             L_FETCH_LIMIT := LEAST(L_LOCK_ARRAY_SIZE,
                                    GREATEST(L_EFFECTIVE_MAX_ROWS - X_LOCK_COUNT, 0));
          END IF;

          EXIT WHEN L_FETCH_LIMIT <= 0;

          -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
          FETCH CUR_LOCK_PAY BULK COLLECT
             INTO L_INTERFACE_IDS LIMIT L_FETCH_LIMIT;

          IF L_INTERFACE_IDS.COUNT = 0 THEN
             L_LOCK_LOOP_BOOL := TRUE;
             EXIT;
          END IF;

          -- 2. 将抢到的记录标记为本请求处理中；后续游标只读取本请求 REQUEST_ID 锁定的数据。
          FORALL I IN L_INTERFACE_IDS.FIRST .. L_INTERFACE_IDS.LAST
             UPDATE CUX_PAYMENT_SCHEDULES CPS
                SET CPS.OBJECT_VERSION_NUMBER = 2,
                    CPS.REQUEST_ID            = L_LOCK_REQUEST_ID,
                    CPS.INT_MES               = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID,
                                                        1,
                                                        500),
                    CPS.LAST_UPDATE_DATE      = SYSDATE
              WHERE CPS.INTERFACE_ID = L_INTERFACE_IDS(I)
               AND CPS.SOURCE_CODE = G_DOC_SOURCE;

          X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
          L_LOCK_LOOP_BOOL := CUR_LOCK_PAY%NOTFOUND;
          L_INTERFACE_IDS.DELETE;

          EXIT WHEN L_LOCK_LOOP_BOOL OR
                    (P_MAX_ROWS IS NOT NULL AND X_LOCK_COUNT >= L_EFFECTIVE_MAX_ROWS);
       END LOOP;
       -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
       CLOSE CUR_LOCK_PAY;

       LOG_PAY_SCHEDULE('付款计划本次可锁定记录数=' || X_LOCK_COUNT ||
                        '，P_MAX_ROWS=' || NVL(TO_CHAR(P_MAX_ROWS), 'NULL') ||
                        '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);

       -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
       COMMIT;
    EXCEPTION
       WHEN OTHERS THEN
          IF CUR_LOCK_PAY%ISOPEN THEN
             CLOSE CUR_LOCK_PAY;
          END IF;
          -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
          ROLLBACK;
          X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
          X_MSG_DATA      := CASE
                                -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                                WHEN SQLCODE = -54 THEN
                                 '锁定 HEC 付款计划数据失败：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM
                                ELSE
                                 '锁定 HEC 付款计划数据失败：' || SQLCODE || SQLERRM
                             END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'FREEZE_PAY_SCHEDULE_DATA', P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PAY_SCHEDULE_DATA;

   /*===============================================================
     Program Name:   TAKEOVER_PAY_SCHEDULE_LOCK
     Author      :   echizen_hua
     Created     :   2026-08-31
     Purpose     :   发票导入后置创建付款计划时强制接管锁定（防并发冲突）
     Parameters  :
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_MSG_DATA        -- 返回消息
                  out    X_LOCK_COUNT      -- 锁定行数
                  in     P_COMPANY_CODE    -- 公司编码
                  in     P_INVOICE_NUM     -- 发票/单据编号
                  in     P_USER            -- 用户
                  in     P_LOCK_REQUEST_ID -- 目标锁请求号
     Return      :   无
     Description :   当发票后置创建付款计划检测到接口行被定时全量任务或其他请求锁定
                     （OBJECT_VERSION_NUMBER=2）且重试后仍未获取到锁时，强制接管该发票
                     的接口行锁定，确保发票后置付款计划不被静默跳过。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-31   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE TAKEOVER_PAY_SCHEDULE_LOCK(X_RETURN_STATUS   OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA        OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT      OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE    IN NUMBER,
                                        P_INVOICE_NUM     IN VARCHAR2,
                                        P_USER            IN VARCHAR2,
                                        P_LOCK_REQUEST_ID IN NUMBER) IS
      TYPE T_INTERFACE_ID_TBL IS TABLE OF CUX_PAYMENT_SCHEDULES.INTERFACE_ID%TYPE INDEX BY PLS_INTEGER;
      L_INTERFACE_IDS T_INTERFACE_ID_TBL;
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      -- 1. 初始化返回值并记录开始日志
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;
      X_LOCK_COUNT    := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始执行发票后置强制接管锁定，P_COMPANY_CODE=' || P_COMPANY_CODE ||
                                                   '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                                                   '，P_USER=' || P_USER ||
                                                   '，LOCK_REQUEST_ID=' || P_LOCK_REQUEST_ID,
                                           P_MODULE => 'TAKEOVER_PAY_SCHEDULE_LOCK',
                                           P_PACKAGE_NAME => G_PKG_NAME);

      -- 2. 仅锁定当前发票且尚未处于最终成功状态的接口行（阻塞等待锁释放）
      SELECT CPS.INTERFACE_ID
        BULK COLLECT INTO L_INTERFACE_IDS
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE (P_COMPANY_CODE IS NULL OR CPS.ORG_ID = P_COMPANY_CODE)
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM
         AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
         AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS, G_PAY_STATUS_LEGACY_SUCCESS)
         FOR UPDATE;

      -- 3. 将接口行强行打上当前请求锁标记 OBJECT_VERSION_NUMBER=2 与 REQUEST_ID
      IF L_INTERFACE_IDS.COUNT > 0 THEN
         FORALL I IN L_INTERFACE_IDS.FIRST .. L_INTERFACE_IDS.LAST
            UPDATE CUX_PAYMENT_SCHEDULES CPS
               SET CPS.OBJECT_VERSION_NUMBER = 2,
                   CPS.REQUEST_ID            = P_LOCK_REQUEST_ID,
                   CPS.INT_MES               = SUBSTRB('发票后置接管锁定，请求ID=' || P_LOCK_REQUEST_ID,
                                                       1,
                                                       500),
                   CPS.LAST_UPDATE_DATE      = SYSDATE
             WHERE CPS.INTERFACE_ID = L_INTERFACE_IDS(I)
               AND CPS.SOURCE_CODE = G_DOC_SOURCE;

         X_LOCK_COUNT := SQL%ROWCOUNT;
      END IF;

      -- 4. 提交自治事务并输出接管结果日志
      COMMIT;
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票后置强制接管锁定完成，锁定行数=' || X_LOCK_COUNT ||
                                                   '，LOCK_REQUEST_ID=' || P_LOCK_REQUEST_ID,
                                           P_MODULE => 'TAKEOVER_PAY_SCHEDULE_LOCK',
                                           P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 5. 异常回滚并记录错误信息
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         X_MSG_DATA      := '强制接管付款计划锁异常：' || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                              P_MODULE => 'TAKEOVER_PAY_SCHEDULE_LOCK',
                                              P_PACKAGE_NAME => G_PKG_NAME);
   END TAKEOVER_PAY_SCHEDULE_LOCK;
   PROCEDURE RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      -- V1.2 2026-07-21 echizen_hua: 与 FREEZE 使用同一传入锁请求号，防止跨包锁号不一致导致无法释放
      L_LOCK_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PAY_SCHED_LOCK_REQUEST_ID);
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PAY_SCHEDULE_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      LOG_PAY_SCHEDULE('释放 HEC 付款计划锁定，INTERFACE_ID=' ||
                       NVL(TO_CHAR(P_INTERFACE_ID), 'ALL') ||
                       '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID);

      -- 只释放当前请求锁定的记录；已处理成 SUCCESS/FAILED 的业务结果不被解锁信息覆盖。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.OBJECT_VERSION_NUMBER = 1,
             CPS.INT_MES = CASE
                              WHEN CPS.INT_STATUS IN (G_PAY_STATUS_SUCCESS,
                                                      G_PAY_STATUS_FAILED,
                                                      G_PAY_STATUS_LEGACY_SUCCESS,
                                                      G_PAY_STATUS_LEGACY_FAILED) THEN
                               CPS.INT_MES
                              ELSE
                               SUBSTRB(P_RELEASE_MSG, 1, 500)
                            END,
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE (P_INTERFACE_ID IS NULL OR CPS.INTERFACE_ID = P_INTERFACE_ID)
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 付款计划锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PAY_SCHEDULE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PAY_SCHEDULE_LOCK;

   /*===============================================================
     Program Name:   CREATE_PAY_SCHEDULE
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   按有发票号的 CREATE 接口数据重建标准付款计划
     Parameters  :
                  out    X_RETURN_STATUS       -- 返回状态
                  out    X_RETURN_MSG          -- 返回消息
                  out    X_ERR_COUNT           -- 错误数量
                  in     P_ORG_ID              -- 组织主键
                  in     P_INVOICE_NUM         -- AP 发票号
                  in     P_USER                -- 接口用户过滤
                  in     P_LOCK_REQUEST_ID     -- 锁定请求号
                  in     P_PAY_SCHEDULE_NUM    -- 付款计划业务单号
     Return      :   无
     Description :   保留原金额、冻结和合并逻辑；APS 插入后按精确接口行回写
                     CPS.APS_PAYMENT_NUM，并在同一事务内校验后提交。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua         Creation
     V1.6      2026-08-20   echizen_hua       新增合并及冻结 APS 付款计划号回写
   ===============================================================*/
   PROCEDURE CREATE_PAY_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                             P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL) IS

      V_INTERFACE_ID NUMBER;
      L_EFFECTIVE_PAY_SCHEDULE_NUM VARCHAR2(240) := NVL(P_PAY_SCHEDULE_NUM, P_INVOICE_NUM);
      -- 创建付款计划头游标：一张 AP 发票对应一组 HEC 付款计划行，按发票号/供应商/公司编码聚合后处理。
      CURSOR CUR_INS_SCHEDULE_HEADERS IS
         SELECT DISTINCT CPS.EXPENSE_DOC_NUM,
                         AIA.INVOICE_NUM     AP_INVOICE_NUM,
                         CPS.VENDOR_ID,
                         CPS.ORG_ID          SHORT_CODE,
                         HOU.ORGANIZATION_ID ORG_ID,
                         CPS.UPDATE_FLAG,
                         AIA.INVOICE_AMOUNT  GROSS_AMOUNT
         /*cps.gross_amount*/
           FROM CUX_PAYMENT_SCHEDULES CPS,
                HR_OPERATING_UNITS    HOU,
                AP_INVOICES_ALL       AIA
          WHERE 1 = 1
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.UPDATE_FLAG = 'N' --新增付款计划
            -- V1.4 2026-05-10 echizen_hua: 可空发票号过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((L_EFFECTIVE_PAY_SCHEDULE_NUM IS NULL AND CPS.EXPENSE_DOC_NUM IS NOT NULL) OR
                CPS.EXPENSE_DOC_NUM = L_EFFECTIVE_PAY_SCHEDULE_NUM)
            AND CPS.ORG_ID = HOU.SHORT_CODE
            AND AIA.INVOICE_NUM = NVL(P_INVOICE_NUM, CPS.EXPENSE_DOC_NUM)
            AND AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
            AND AIA.ORG_ID = HOU.ORGANIZATION_ID
            -- V1.4 2026-05-10 echizen_hua: 可空 OU 过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_ORG_ID IS NULL AND HOU.ORGANIZATION_ID IS NOT NULL) OR HOU.ORGANIZATION_ID = P_ORG_ID)
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID));

      CURSOR CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER IN VARCHAR2,
                                    P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                    P_SHORT_CODE     IN NUMBER,
                                    P_UPDATE_FLAG    IN VARCHAR2) IS
         SELECT CPS.INTERFACE_ID,
                CPS.EXPENSE_DOC_NUM,
                CPS.VENDOR_ID,
                CPS.ORG_ID,
                CPS.PLANNED_PAYMENT_ID,
                CPS.SOURCE_ID,
                CPS.CURRENCY_CODE,
                CPS.DUE_DATE,
                CPS.GROSS_AMOUNT,
                CPS.PAYMENT_AMOUNT,
                CPS.FROZEN_FLAG,
                CPS.UPDATE_FLAG,
                CPS.PAYMENT_PRIORITY,
                CPS.INT_STATUS,
                CPS.PAYMENT_METHOD,
                CPS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
                CPS.DESCRIPTION
           FROM CUX_PAYMENT_SCHEDULES CPS
          WHERE 1 = 1
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
          ORDER BY CPS.INTERFACE_ID;
      L_INVOICE_NUMBER            VARCHAR2(50);
      L_VENDOR_ID                 NUMBER;
      L_SHORT_CODE                NUMBER;
      L_UPDATE_FLAG               VARCHAR2(1);
      L_CROSS_AMOUNT              NUMBER;
      L_INVOICE_ID                NUMBER;
      L_INVOICE_REMAIN_AMOUNT     NUMBER;
      L_BATCH_ID                  AP_PAYMENT_SCHEDULES_ALL.BATCH_ID%TYPE;
      L_EXTERNAL_BANK_ACCOUNT_ID  AP_PAYMENT_SCHEDULES_ALL.EXTERNAL_BANK_ACCOUNT_ID%TYPE;
      L_REMITTANCE_MESSAGE1       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE1%TYPE;
      L_REMITTANCE_MESSAGE2       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE2%TYPE;
      L_REMITTANCE_MESSAGE3       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE3%TYPE;
      L_REMIT_TO_SUPPLIER_NAME    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_NAME%TYPE;
      L_REMIT_TO_SUPPLIER_ID      AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_ID%TYPE;
      L_REMIT_TO_SUPPLIER_SITE    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE%TYPE;
      L_REMIT_TO_SUPPLIER_SITE_ID AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE_ID%TYPE;
      L_RELATIONSHIP_ID           AP_PAYMENT_SCHEDULES_ALL.RELATIONSHIP_ID%TYPE;
      L_PAYMENT_SCHD_REC          AP_PAYMENT_SCHEDULES_ALL%ROWTYPE;
      L_PAYMENT_NUM               NUMBER;
      L_PAYMENT_METHOD_NAME       VARCHAR2(50);
      L_PAYED                     VARCHAR2(1);
      L_MSG                       VARCHAR2(500);
      L_DEBUG_MSG                 VARCHAR2(4000);
      L_SAFE_STATUS               VARCHAR2(1);
      L_SAFE_MSG                  VARCHAR2(4000);
      L_MERGE_AMOUNT              NUMBER;
      L_MERGE_ATTR2               VARCHAR2(4000);
      L_MERGE_DUE_DATE            DATE;
      L_MERGE_METHOD              VARCHAR2(30);
      L_MERGE_PRIORITY            NUMBER;
      L_MERGE_REQUEST_NO          VARCHAR2(240);
      L_MERGE_COUNT               NUMBER;
      L_MERGE_HAS                 BOOLEAN;
      L_LINE_METHOD               VARCHAR2(30);
      L_INVOICE_TYPE_LOOKUP_CODE  AP_INVOICES_ALL.INVOICE_TYPE_LOOKUP_CODE%TYPE;
      -- V1.4 2026-08-03 echizen_hua: 合并 ATTRIBUTE2 超长时按 SOURCE_ID 边界截断的临时变量。
      L_TRUNC_ATTR2               VARCHAR2(4000);
      L_CUT_ATTR2                 VARCHAR2(4000);
      L_TOKEN_POS                 PLS_INTEGER;
      L_SEP_POS                   PLS_INTEGER;
      L_TOKEN                     VARCHAR2(4000);
      L_CANDIDATE                 VARCHAR2(4000);
      L_EXCEPTION EXCEPTION;
      -- APS.ATTRIBUTE2 标准长度上限；V1.4 起合并 SOURCE_ID 超长时按边界截断，不再整组失败。
      G_APS_ATTR2_MAX    CONSTANT PLS_INTEGER := 150;
   -- CREATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_ERR_COUNT     := 0;
      FOR REC_INS_SCHEDULE_HEADERS IN CUR_INS_SCHEDULE_HEADERS
      LOOP
         L_PAYED := 'N';
         BEGIN
            -- 1.1 每张发票创建付款计划使用固定分隔日志，方便并发请求输出中区分单据明细。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_INS_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划创建' ||
                             REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '开始处理====================');
            LOG_PAY_SCHEDULE('EXPENSE_DOC_NUM=' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '，VENDOR_ID=' || TO_CHAR(REC_INS_SCHEDULE_HEADERS.VENDOR_ID) ||
                             '，COMPANY_CODE=' || TO_CHAR(REC_INS_SCHEDULE_HEADERS.SHORT_CODE) ||
                             '，ORG_ID=' || TO_CHAR(REC_INS_SCHEDULE_HEADERS.ORG_ID));
            LOG_PAY_SCHEDULE('发票号:' || REC_INS_SCHEDULE_HEADERS.AP_INVOICE_NUM ||
                             '，付款计划接口单号:' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '进行创建付款计划');
            L_INVOICE_NUMBER := REC_INS_SCHEDULE_HEADERS.AP_INVOICE_NUM;
            L_VENDOR_ID      := REC_INS_SCHEDULE_HEADERS.VENDOR_ID;
            L_SHORT_CODE     := REC_INS_SCHEDULE_HEADERS.SHORT_CODE;
            L_UPDATE_FLAG    := REC_INS_SCHEDULE_HEADERS.UPDATE_FLAG;
            -- CREATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID,
                      AIA.EXTERNAL_BANK_ACCOUNT_ID,
                      AIA.REMITTANCE_MESSAGE1,
                      AIA.REMITTANCE_MESSAGE2,
                      AIA.REMITTANCE_MESSAGE3,
                      AIA.REMIT_TO_SUPPLIER_NAME,
                      AIA.REMIT_TO_SUPPLIER_ID,
                      AIA.REMIT_TO_SUPPLIER_SITE,
                      AIA.REMIT_TO_SUPPLIER_SITE_ID,
                      AIA.RELATIONSHIP_ID
                 INTO L_INVOICE_ID,
                      L_BATCH_ID,
                      L_EXTERNAL_BANK_ACCOUNT_ID,
                      L_REMITTANCE_MESSAGE1,
                      L_REMITTANCE_MESSAGE2,
                      L_REMITTANCE_MESSAGE3,
                      L_REMIT_TO_SUPPLIER_NAME,
                      L_REMIT_TO_SUPPLIER_ID,
                      L_REMIT_TO_SUPPLIER_SITE,
                      L_REMIT_TO_SUPPLIER_SITE_ID,
                      L_RELATIONSHIP_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_NUM = L_INVOICE_NUMBER
                  AND AIA.ORG_ID = REC_INS_SCHEDULE_HEADERS.ORG_ID
                  AND AIA.VENDOR_ID = NVL(L_VENDOR_ID, AIA.VENDOR_ID);
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG       := '查询AP发票信息失败，发票号=' || L_INVOICE_NUMBER || '，错误：' || SQLERRM;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  LOG_PAY_SCHEDULE(L_MSG);
                  RAISE L_EXCEPTION;
            END;

            LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    => L_INVOICE_ID,
                                         X_RETURN_STATUS => L_SAFE_STATUS,
                                         X_MSG_DATA      => L_SAFE_MSG);
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;

            -- 执行当前业务步骤，后续根据返回结果继续处理。
            VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => L_INVOICE_ID,
                                       P_ACTION_CODE   => 'CREATE',
                                       X_RETURN_STATUS => L_SAFE_STATUS,
                                       X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            IF X_RETURN_STATUS = 'S' THEN
               -- 1. 付款计划创建前先校验 HEC 明细计划金额合计必须等于 AP 发票未支付金额。
               L_CROSS_AMOUNT := GET_PAY_SCHED_CROSS_AMOUNT(P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                                  P_VENDOR_ID      => L_VENDOR_ID,
                                                  P_SHORT_CODE     => L_SHORT_CODE,
                                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                                  P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
               SELECT AIA.INVOICE_AMOUNT - NVL(AIA.AMOUNT_PAID, 0)
                 INTO L_INVOICE_REMAIN_AMOUNT
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_ID = L_INVOICE_ID;

               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF L_INVOICE_REMAIN_AMOUNT <> L_CROSS_AMOUNT THEN
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  L_MSG       := '进行创建付款计划时发现明细行的总金额与发票未支付金额不一致';
                  LOG_PAY_SCHEDULE('发票号:' || REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                      '进行创建付款计划时发现明细行的总金额与发票未支付金额不一致!');
                  RAISE L_EXCEPTION;
               END IF;
               --已经部分支付的进行状态更新
               -- 2. 保留已部分支付的默认付款计划历史金额；未支付的默认计划可整体删除后重建。
               LOG_PAY_SCHEDULE_DML(P_ACTION     => 'UPDATE_PARTIAL_PAID_DEFAULT',
                                    P_INVOICE_ID => L_INVOICE_ID,
                                    P_CONTEXT    => 'CREATE_PAY_SCHEDULE');
               BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION     => 'UPDATE_PARTIAL_PAID_DEFAULT',
                                               P_CONTEXT    => 'CREATE_PAY_SCHEDULE',
                                               P_INVOICE_ID => L_INVOICE_ID);
               UPDATE AP_PAYMENT_SCHEDULES_ALL PS
                  SET PS.AMOUNT_REMAINING    = 0,
                      PS.PAYMENT_STATUS_FLAG = 'Y',
                      PS.GROSS_AMOUNT        = PS.GROSS_AMOUNT - NVL(PS.AMOUNT_REMAINING, 0),
                      -- V1.1 2026-05-07 echizen_hua: 原付款计划金额被冲减时同步维护发票币金额，
                      -- 避免 INV_CURR_GROSS_AMOUNT 汇总与 GROSS_AMOUNT/AMOUNT_REMAINING 不一致。
                      PS.INV_CURR_GROSS_AMOUNT = PS.INV_CURR_GROSS_AMOUNT -
                                                 NVL(PS.AMOUNT_REMAINING, 0),
                      -- V2.0 2026-10-20 echizen_hua: 补维护审计列，避免包内金额变更不在 APS 留痕。
                      PS.LAST_UPDATE_DATE      = SYSDATE,
                      PS.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                      PS.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
                WHERE PS.INVOICE_ID = L_INVOICE_ID
                  AND PS.GROSS_AMOUNT > NVL(PS.AMOUNT_REMAINING, 0); --已经有支付金额的
               LOG_PAY_SCHEDULE('更新已部分支付默认付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                '，影响行数=' || SQL%ROWCOUNT);
               IF SQL%FOUND THEN
                  --存在部分支付,
                  L_PAYED := 'Y';
               END IF;

               IF L_PAYED = 'N' THEN
                  --不存在支付行，则将创建的默认付款计划给删除
                  LOG_PAY_SCHEDULE_DML(P_ACTION     => 'DELETE_DEFAULT_FOR_CREATE',
                                       P_INVOICE_ID => L_INVOICE_ID,
                                       P_CONTEXT    => 'CREATE_PAY_SCHEDULE');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION     => 'DELETE_DEFAULT_FOR_CREATE',
                                                  P_CONTEXT    => 'CREATE_PAY_SCHEDULE',
                                                  P_INVOICE_ID => L_INVOICE_ID);
                  DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = L_INVOICE_ID;
                  LOG_PAY_SCHEDULE('删除默认付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                   '，影响行数=' || SQL%ROWCOUNT);
               END IF;

               --获取最大的pamyment_num
               SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                 INTO L_PAYMENT_NUM
                 FROM AP_PAYMENT_SCHEDULES_ALL APS
                WHERE APS.INVOICE_ID = L_INVOICE_ID;

               -- 3. V1.1 2026-07-16 echizen_hua: 非冻结未处理行先合并金额/SOURCE_ID，再写 1 条标准付款计划；
               --    冻结行仍逐条写入。ATTRIBUTE2=SOURCE_ID 以 - 拼接（INTERFACE_ID 升序）。
               L_MERGE_AMOUNT     := 0;
               L_MERGE_ATTR2      := NULL;
               L_MERGE_DUE_DATE   := NULL;
               L_MERGE_METHOD     := NULL;
               L_MERGE_PRIORITY   := NULL;
               L_MERGE_REQUEST_NO := NULL;
               L_MERGE_COUNT      := 0;
               L_MERGE_HAS        := FALSE;

               SELECT MAX(AIA.INVOICE_TYPE_LOOKUP_CODE)
                 INTO L_INVOICE_TYPE_LOOKUP_CODE
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_ID = L_INVOICE_ID;

               -- 3.1 第一遍：校验付款方式，并累计非冻结行合并字段；冻结行本遍不写 APS。
               FOR REC_INS_SCHEDULE_LINES IN CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  BEGIN
                     L_LINE_METHOD := NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK');
                     L_DEBUG_MSG   := '校验付款方式，INVOICE_ID=' || L_INVOICE_ID ||
                                      '，INTERFACE_ID=' || REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                      '，PAYMENT_METHOD=' || L_LINE_METHOD ||
                                      '，PAYMENT_AMOUNT=' || REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                      '，FROZEN_FLAG=' || NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG, 'N') ||
                                      '，SOURCE_ID=' || NVL(REC_INS_SCHEDULE_LINES.SOURCE_ID, '<NULL>');
                     LOG_PAY_SCHEDULE(L_DEBUG_MSG);
                     BEGIN
                        SELECT PM.PAYMENT_METHOD_NAME
                          INTO L_PAYMENT_METHOD_NAME
                          FROM IBY_PAYMENT_METHODS_VL PM
                         WHERE PM.INACTIVE_DATE IS NULL
                           AND PM.PAYMENT_METHOD_CODE = L_LINE_METHOD;
                     EXCEPTION
                        WHEN OTHERS THEN
                           L_MSG       := '付款方式错误，INTERFACE_ID=' ||
                                          REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                          '，PAYMENT_METHOD=' || L_LINE_METHOD ||
                                          '，SQLCODE=' || SQLCODE ||
                                          '，SQLERRM=' || SUBSTR(SQLERRM, 1, 300);
                           LOG_PAY_SCHEDULE(L_MSG);
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           RAISE L_EXCEPTION;
                     END;

                     IF NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG, 'N') = 'Y' THEN
                        NULL; -- 冻结行第二遍单独插入
                     ELSE
                        -- 3.1.1 非冻结行并入合并金额
                        L_MERGE_HAS    := TRUE;
                        L_MERGE_COUNT  := L_MERGE_COUNT + 1;
                        L_MERGE_AMOUNT := NVL(L_MERGE_AMOUNT, 0) +
                                          NVL(REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT, 0);

                        -- 3.1.2 SOURCE_ID 按 INTERFACE_ID 游标顺序以 - 拼接
                        IF REC_INS_SCHEDULE_LINES.SOURCE_ID IS NOT NULL THEN
                           IF L_MERGE_ATTR2 IS NULL THEN
                              L_MERGE_ATTR2 := REC_INS_SCHEDULE_LINES.SOURCE_ID;
                           ELSE
                              L_MERGE_ATTR2 := L_MERGE_ATTR2 || '-' ||
                                               REC_INS_SCHEDULE_LINES.SOURCE_ID;
                           END IF;
                        END IF;

                        -- 3.1.3 DUE_DATE 取最小到期日
                        IF L_MERGE_DUE_DATE IS NULL
                           OR REC_INS_SCHEDULE_LINES.DUE_DATE < L_MERGE_DUE_DATE THEN
                           L_MERGE_DUE_DATE := REC_INS_SCHEDULE_LINES.DUE_DATE;
                        END IF;

                        -- 3.1.4 付款方式必须一致，否则拒绝合并
                        IF L_MERGE_METHOD IS NULL THEN
                           L_MERGE_METHOD := L_LINE_METHOD;
                        ELSIF L_MERGE_METHOD <> L_LINE_METHOD THEN
                           L_MSG       := '非冻结付款计划行付款方式不一致，不允许合并，发票号=' ||
                                          REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                          '，METHOD1=' || L_MERGE_METHOD ||
                                          '，METHOD2=' || L_LINE_METHOD;
                           LOG_PAY_SCHEDULE(L_MSG);
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           RAISE L_EXCEPTION;
                        END IF;

                        -- 3.1.5 优先级取最小；付款申请号取首个非空
                        IF L_MERGE_PRIORITY IS NULL
                           OR NVL(REC_INS_SCHEDULE_LINES.PAYMENT_PRIORITY, 99) < L_MERGE_PRIORITY THEN
                           L_MERGE_PRIORITY := NVL(REC_INS_SCHEDULE_LINES.PAYMENT_PRIORITY, 99);
                        END IF;
                        IF L_MERGE_REQUEST_NO IS NULL
                           AND REC_INS_SCHEDULE_LINES.REQUEST_NO IS NOT NULL THEN
                           L_MERGE_REQUEST_NO := REC_INS_SCHEDULE_LINES.REQUEST_NO;
                        END IF;
                     END IF;
                  EXCEPTION
                     WHEN L_EXCEPTION THEN
                        RAISE;
                     WHEN OTHERS THEN
                        L_MSG        := SUBSTR('创建付款计划合并累计异常，INVOICE_ID=' ||
                                               L_INVOICE_ID ||
                                               '，INTERFACE_ID=' ||
                                               REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                               '，SQLERRM=' || SUBSTR(SQLERRM, 1, 500),
                                               1,
                                               500);
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END LOOP;

               -- 3.2 非冻结合并行：符号校验 + ATTRIBUTE2 超长边界截断 + 写 1 条 APS
               IF L_MERGE_HAS THEN
                  IF L_MERGE_ATTR2 IS NULL THEN
                     L_MSG       := '非冻结付款计划合并失败：SOURCE_ID 全部为空，发票号=' ||
                                    REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM;
                     LOG_PAY_SCHEDULE(L_MSG);
                     X_ERR_COUNT := X_ERR_COUNT + 1;
                     RAISE L_EXCEPTION;
                  END IF;

                  -- V1.4 2026-08-03 echizen_hua: 合并 ATTRIBUTE2 超长改为按 SOURCE_ID 边界截断。
                  --    保留前部可容纳的完整 SOURCE_ID，不切断单个 SOURCE_ID；
                  --    被截断的尾部 SOURCE_ID 将失去 APS 链接，截断明细记入并发日志供稽核。
                  IF LENGTH(L_MERGE_ATTR2) > G_APS_ATTR2_MAX THEN
                     L_TRUNC_ATTR2 := NULL;
                     L_CUT_ATTR2   := NULL;
                     L_TOKEN_POS   := 1;

                     -- 3.2.1 逐段遍历以 - 分隔的 SOURCE_ID，长度允许则累入截断结果，否则记入被截断尾部。
                     LOOP
                        L_SEP_POS := INSTR(L_MERGE_ATTR2, '-', L_TOKEN_POS);
                        IF L_SEP_POS = 0 THEN
                           L_TOKEN := SUBSTR(L_MERGE_ATTR2, L_TOKEN_POS);
                        ELSE
                           L_TOKEN := SUBSTR(L_MERGE_ATTR2, L_TOKEN_POS, L_SEP_POS - L_TOKEN_POS);
                        END IF;

                        L_CANDIDATE := CASE
                                          WHEN L_TRUNC_ATTR2 IS NULL THEN L_TOKEN
                                          ELSE L_TRUNC_ATTR2 || '-' || L_TOKEN
                                       END;

                        IF LENGTH(L_CANDIDATE) <= G_APS_ATTR2_MAX THEN
                           L_TRUNC_ATTR2 := L_CANDIDATE;
                        ELSE
                           IF L_CUT_ATTR2 IS NULL THEN
                              L_CUT_ATTR2 := L_TOKEN;
                           ELSE
                              L_CUT_ATTR2 := L_CUT_ATTR2 || '-' || L_TOKEN;
                           END IF;
                        END IF;

                        EXIT WHEN L_SEP_POS = 0;
                        L_TOKEN_POS := L_SEP_POS + 1;
                     END LOOP;

                     -- 3.2.2 单个 SOURCE_ID 即超长的极端情形防御：保持整组失败，避免写入残缺链接。
                     IF L_TRUNC_ATTR2 IS NULL THEN
                        L_MSG       := '非冻结付款计划合并 ATTRIBUTE2 截断失败：单个 SOURCE_ID 超长，发票号=' ||
                                       REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                       '，ATTR2=' || SUBSTR(L_MERGE_ATTR2, 1, 200);
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                     END IF;

                     -- 3.2.3 记录原长度、截断后取值与被截断尾部，便于核对失去链接的接口行。
                     LOG_PAY_SCHEDULE('非冻结付款计划合并 ATTRIBUTE2 超长，按 SOURCE_ID 边界截断，发票号=' ||
                                      REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                      '，ORIGINAL_LENGTH=' || LENGTH(L_MERGE_ATTR2) ||
                                      '，TRUNC_LENGTH=' || LENGTH(L_TRUNC_ATTR2) ||
                                      '，MAX=' || G_APS_ATTR2_MAX ||
                                      '，TRUNCATED_SOURCE_IDS=' || SUBSTR(L_CUT_ATTR2, 1, 3000));
                     L_MERGE_ATTR2 := L_TRUNC_ATTR2;
                  END IF;

                  -- 非 CREDIT：合并金额方向须与发票未付金额方向一致；合并为 0 且未付非 0 则失败
                  IF NVL(L_INVOICE_TYPE_LOOKUP_CODE, '#') <> 'CREDIT' THEN
                     IF ROUND(NVL(L_MERGE_AMOUNT, 0), 2) = 0
                        AND ROUND(NVL(L_INVOICE_REMAIN_AMOUNT, 0), 2) <> 0 THEN
                        L_MSG       := '非冻结付款计划合并金额为 0，与发票未付金额不一致，发票号=' ||
                                       REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                       '，MERGE_AMOUNT=' || L_MERGE_AMOUNT ||
                                       '，INVOICE_REMAIN=' || L_INVOICE_REMAIN_AMOUNT;
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                     END IF;

                     IF ROUND(NVL(L_MERGE_AMOUNT, 0), 2) <> 0
                        AND ROUND(NVL(L_INVOICE_REMAIN_AMOUNT, 0), 2) <> 0
                        AND SIGN(ROUND(L_MERGE_AMOUNT, 2)) <>
                            SIGN(ROUND(L_INVOICE_REMAIN_AMOUNT, 2)) THEN
                        L_MSG       := '非冻结付款计划合并金额方向与发票未付方向不一致，发票号=' ||
                                       REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                       '，MERGE_AMOUNT=' || L_MERGE_AMOUNT ||
                                       '，INVOICE_REMAIN=' || L_INVOICE_REMAIN_AMOUNT;
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                     END IF;
                  END IF;

                  LOG_PAY_SCHEDULE('合并非冻结付款计划，INVOICE_ID=' || L_INVOICE_ID ||
                                   '，LINE_COUNT=' || L_MERGE_COUNT ||
                                   '，MERGE_AMOUNT=' || L_MERGE_AMOUNT ||
                                   '，ATTRIBUTE2=' || L_MERGE_ATTR2 ||
                                   '，DUE_DATE=' || TO_CHAR(L_MERGE_DUE_DATE, 'YYYY-MM-DD') ||
                                   '，PAYMENT_METHOD=' || L_MERGE_METHOD);

                  BEGIN
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_CREATE_MERGED',
                                          P_INVOICE_ID  => L_INVOICE_ID,
                                          P_PAYMENT_NUM => L_PAYMENT_NUM,
                                          P_AMOUNT      => L_MERGE_AMOUNT,
                                          P_CONTEXT     => 'CREATE_PAY_SCHEDULE');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_CREATE_MERGED',
                                                    P_CONTEXT     => 'CREATE_PAY_SCHEDULE',
                                                    P_INVOICE_ID  => L_INVOICE_ID,
                                                    P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                    P_AMOUNT      => L_MERGE_AMOUNT);
                     INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                        (INVOICE_ID,
                         PAYMENT_NUM,
                         DUE_DATE,
                         DISCOUNT_DATE,
                         SECOND_DISCOUNT_DATE,
                         THIRD_DISCOUNT_DATE,
                         LAST_UPDATE_DATE,
                         LAST_UPDATED_BY,
                         LAST_UPDATE_LOGIN,
                         CREATION_DATE,
                         CREATED_BY,
                         PAYMENT_CROSS_RATE,
                         GROSS_AMOUNT,
                         INV_CURR_GROSS_AMOUNT,
                         DISCOUNT_AMOUNT_AVAILABLE,
                         SECOND_DISC_AMT_AVAILABLE,
                         THIRD_DISC_AMT_AVAILABLE,
                         AMOUNT_REMAINING,
                         DISCOUNT_AMOUNT_REMAINING,
                         PAYMENT_PRIORITY,
                         HOLD_FLAG,
                         PAYMENT_STATUS_FLAG,
                         BATCH_ID,
                         PAYMENT_METHOD_CODE,
                         EXTERNAL_BANK_ACCOUNT_ID,
                         ORG_ID,
                         REMITTANCE_MESSAGE1,
                         REMITTANCE_MESSAGE2,
                         REMITTANCE_MESSAGE3,
                         REMIT_TO_SUPPLIER_NAME,
                         REMIT_TO_SUPPLIER_ID,
                         REMIT_TO_SUPPLIER_SITE,
                         REMIT_TO_SUPPLIER_SITE_ID,
                         RELATIONSHIP_ID,
                         ATTRIBUTE2,
                         ATTRIBUTE3)
                     VALUES
                        (L_INVOICE_ID,
                         L_PAYMENT_NUM,
                         L_MERGE_DUE_DATE,
                         NULL,
                         NULL,
                         NULL,
                         SYSDATE,
                         FND_GLOBAL.USER_ID,
                         FND_GLOBAL.LOGIN_ID,
                         SYSDATE,
                         FND_GLOBAL.USER_ID,
                         1,
                         L_MERGE_AMOUNT,
                         L_MERGE_AMOUNT,
                         NULL,
                         NULL,
                         NULL,
                         L_MERGE_AMOUNT,
                         0,
                         NVL(L_MERGE_PRIORITY, 99),
                         'N',
                         'N',
                         L_BATCH_ID,
                         NVL(L_MERGE_METHOD, 'CHECK'),
                         L_EXTERNAL_BANK_ACCOUNT_ID,
                         REC_INS_SCHEDULE_HEADERS.ORG_ID,
                         L_REMITTANCE_MESSAGE1,
                         L_REMITTANCE_MESSAGE2,
                         L_REMITTANCE_MESSAGE3,
                         L_REMIT_TO_SUPPLIER_NAME,
                         L_REMIT_TO_SUPPLIER_ID,
                         L_REMIT_TO_SUPPLIER_SITE,
                         L_REMIT_TO_SUPPLIER_SITE_ID,
                         L_RELATIONSHIP_ID,
                         L_MERGE_ATTR2,
                         L_MERGE_REQUEST_NO);
                     LOG_PAY_SCHEDULE('合并付款计划插入完成，INVOICE_ID=' || L_INVOICE_ID ||
                                      '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                      '，ATTRIBUTE2=' || L_MERGE_ATTR2 ||
                                      '，AMOUNT=' || L_MERGE_AMOUNT);
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_CREATE_MERGED',
                                                    P_CONTEXT        => 'CREATE_PAY_SCHEDULE',
                                                    P_INVOICE_ID     => L_INVOICE_ID,
                                                    P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                    P_AMOUNT         => L_MERGE_AMOUNT,
                                                    P_SNAPSHOT_STAGE => 'AFTER_INSERT');

                     -- 3.2.4 合并生成一条 APS 后，逐个精确回写本组全部非冻结 CPS 接口行。
                     FOR REC_MERGED_WRITEBACK IN CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                                                        P_VENDOR_ID      => L_VENDOR_ID,
                                                                        P_SHORT_CODE     => L_SHORT_CODE,
                                                                        P_UPDATE_FLAG    => L_UPDATE_FLAG)
                     LOOP
                        IF NVL(REC_MERGED_WRITEBACK.FROZEN_FLAG, 'N') <> 'Y' THEN
                           WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID => REC_MERGED_WRITEBACK.INTERFACE_ID,
                                                         P_PAYMENT_NUM  => L_PAYMENT_NUM,
                                                         P_CONTEXT      => 'CREATE_MERGED');
                        END IF;
                     END LOOP;
                     L_PAYMENT_NUM := L_PAYMENT_NUM + 1;
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_MSG        := SUBSTR('合并付款计划插入异常，INVOICE_ID=' ||
                                               L_INVOICE_ID ||
                                               '，ATTRIBUTE2=' || L_MERGE_ATTR2 ||
                                               '，AMOUNT=' || L_MERGE_AMOUNT ||
                                               '，SQLERRM=' || SUBSTR(SQLERRM, 1, 500),
                                               1,
                                               500);
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END IF;

               -- 3.3 第二遍：冻结行仍逐条插入标准付款计划
               FOR REC_INS_SCHEDULE_LINES IN CUR_INS_SCHEDULE_LINES(P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  IF NVL(REC_INS_SCHEDULE_LINES.FROZEN_FLAG, 'N') = 'Y' THEN
                  BEGIN
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_CREATE_FROZEN',
                                          P_INVOICE_ID  => L_INVOICE_ID,
                                          P_PAYMENT_NUM => L_PAYMENT_NUM,
                                          P_AMOUNT      => REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                          P_CONTEXT     => 'CREATE_PAY_SCHEDULE');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_CREATE_FROZEN',
                                                    P_CONTEXT     => 'CREATE_PAY_SCHEDULE',
                                                    P_INVOICE_ID  => L_INVOICE_ID,
                                                    P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                    P_AMOUNT      => REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT);
                     INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                        (INVOICE_ID,
                         PAYMENT_NUM,
                         DUE_DATE,
                         DISCOUNT_DATE,
                         SECOND_DISCOUNT_DATE,
                         THIRD_DISCOUNT_DATE,
                         LAST_UPDATE_DATE,
                         LAST_UPDATED_BY,
                         LAST_UPDATE_LOGIN,
                         CREATION_DATE,
                         CREATED_BY,
                         PAYMENT_CROSS_RATE,
                         GROSS_AMOUNT,
                         INV_CURR_GROSS_AMOUNT,
                         DISCOUNT_AMOUNT_AVAILABLE,
                         SECOND_DISC_AMT_AVAILABLE,
                         THIRD_DISC_AMT_AVAILABLE,
                         AMOUNT_REMAINING,
                         DISCOUNT_AMOUNT_REMAINING,
                         PAYMENT_PRIORITY,
                         HOLD_FLAG,
                         PAYMENT_STATUS_FLAG,
                         BATCH_ID,
                         PAYMENT_METHOD_CODE,
                         EXTERNAL_BANK_ACCOUNT_ID,
                         ORG_ID,
                         REMITTANCE_MESSAGE1,
                         REMITTANCE_MESSAGE2,
                         REMITTANCE_MESSAGE3,
                         REMIT_TO_SUPPLIER_NAME,
                         REMIT_TO_SUPPLIER_ID,
                         REMIT_TO_SUPPLIER_SITE,
                         REMIT_TO_SUPPLIER_SITE_ID,
                         RELATIONSHIP_ID,
                         ATTRIBUTE2,
                         ATTRIBUTE3)
                     VALUES
                        (L_INVOICE_ID,
                         L_PAYMENT_NUM,
                         REC_INS_SCHEDULE_LINES.DUE_DATE,
                         NULL,
                         NULL,
                         NULL,
                         SYSDATE,
                         FND_GLOBAL.USER_ID,
                         FND_GLOBAL.LOGIN_ID,
                         SYSDATE,
                         FND_GLOBAL.USER_ID,
                         1,
                         REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                         REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                         NULL,
                         NULL,
                         NULL,
                         REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                         0,
                         NVL(REC_INS_SCHEDULE_LINES.PAYMENT_PRIORITY, 99),
                         'Y',
                         'N',
                         L_BATCH_ID,
                         NVL(REC_INS_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK'),
                         L_EXTERNAL_BANK_ACCOUNT_ID,
                         REC_INS_SCHEDULE_HEADERS.ORG_ID,
                         L_REMITTANCE_MESSAGE1,
                         L_REMITTANCE_MESSAGE2,
                         L_REMITTANCE_MESSAGE3,
                         L_REMIT_TO_SUPPLIER_NAME,
                         L_REMIT_TO_SUPPLIER_ID,
                         L_REMIT_TO_SUPPLIER_SITE,
                         L_REMIT_TO_SUPPLIER_SITE_ID,
                         L_RELATIONSHIP_ID,
                         REC_INS_SCHEDULE_LINES.SOURCE_ID,
                         REC_INS_SCHEDULE_LINES.REQUEST_NO);
                     LOG_PAY_SCHEDULE('冻结付款计划插入完成，INVOICE_ID=' || L_INVOICE_ID ||
                                      '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                      '，SOURCE_ID=' || REC_INS_SCHEDULE_LINES.SOURCE_ID ||
                                      '，AMOUNT=' || REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT);
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_CREATE_FROZEN',
                                                    P_CONTEXT        => 'CREATE_PAY_SCHEDULE',
                                                    P_INVOICE_ID     => L_INVOICE_ID,
                                                    P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                    P_AMOUNT         => REC_INS_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                    P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                     -- 3.3.1 冻结 CREATE 为一对一关系，插入后精确回写当前 CPS。
                     WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID => REC_INS_SCHEDULE_LINES.INTERFACE_ID,
                                                   P_PAYMENT_NUM  => L_PAYMENT_NUM,
                                                   P_CONTEXT      => 'CREATE_FROZEN');
                     L_PAYMENT_NUM := L_PAYMENT_NUM + 1;
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_MSG        := SUBSTR('冻结付款计划插入异常，INVOICE_ID=' ||
                                               L_INVOICE_ID ||
                                               '，INTERFACE_ID=' ||
                                               REC_INS_SCHEDULE_LINES.INTERFACE_ID ||
                                               '，SQLERRM=' || SUBSTR(SQLERRM, 1, 500),
                                               1,
                                               500);
                        LOG_PAY_SCHEDULE(L_MSG);
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
                  END IF;
               END LOOP;
            END IF;

            -- 执行当前业务步骤，后续根据返回结果继续处理。
            VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    => L_INVOICE_ID,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;

            -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
            UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                  X_RETURN_MSG     => X_RETURN_MSG,
                                  P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                  P_VENDOR_ID      => L_VENDOR_ID,
                                  P_SHORT_CODE     => L_SHORT_CODE,
                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                  P_STATUS_CODE    => G_PAY_STATUS_SUCCESS,
                                  P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
            -- 提交当前处理结果，固化状态回写、快照或锁释放。
            COMMIT;
            -- 1.8 每张发票创建付款计划结束时输出同款分隔日志，保留返回状态便于快速定位失败单据。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_INS_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划创建' ||
                             REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '处理结束====================');
            LOG_PAY_SCHEDULE('处理结果：STATUS=S');
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK; --回滚数据
               UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                     X_RETURN_MSG     => X_RETURN_MSG,
                                     P_INVOICE_NUMBER => REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM,
                                     P_VENDOR_ID      => L_VENDOR_ID,
                                     P_SHORT_CODE     => L_SHORT_CODE,
                                     P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                     P_STATUS_CODE    => G_PAY_STATUS_FAILED,
                                     P_ERROR_MSG      => L_MSG,
                                     P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
               COMMIT;
               -- 1.9 创建付款计划异常分支同样输出结束分隔日志，避免并发日志块不闭合。
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_INS_SCHEDULE_HEADERS%ROWCOUNT) ||
                                '张付款计划创建' ||
                                REC_INS_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
         END;
      END LOOP;
      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF X_ERR_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         -- V1.1 2026-05-10 echizen_hua: 补充顶层异常日志，避免入口只返回 E 丢失 SQLCODE 和 Backtrace。
            X_RETURN_MSG    := SUBSTRB('CREATE_PAY_SCHEDULE异常：' || SQLCODE || SQLERRM ||
                                    '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                    1,
                                    2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_RETURN_MSG,
                                               P_MODULE => 'CREATE_PAY_SCHEDULE',
                                               P_PACKAGE_NAME => G_PKG_NAME);
   END CREATE_PAY_SCHEDULE;

   /*===============================================================
     Program Name:   UPDATE_PAY_SCHEDULE
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   处理有发票号的付款计划更新、拆分和冻结转付款
     Parameters  :
                  out    X_RETURN_STATUS       -- 返回状态
                  out    X_RETURN_MSG          -- 返回消息
                  out    X_ERR_COUNT           -- 错误数量
                  in     P_ORG_ID              -- 组织主键
                  in     P_INVOICE_NUM         -- AP 发票号
                  in     P_USER                -- 接口用户过滤
                  in     P_LOCK_REQUEST_ID     -- 锁定请求号
     Return      :   无
     Description :   冻结转付款按同票冻结状态解析唯一 APS，普通更新按 CPS 关联解析
                     唯一 APS.PAYMENT_NUM，再沿用原业务门闩处理并维护 CPS 单值关联。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua         Creation
     V1.6      2026-08-20   echizen_hua       增加新字段优先、历史回落和拆分回写
     V1.7      2026-08-21   echizen_hua       冻结释放跳过 ATTRIBUTE2 关联并修复错误消息串行污染
   ===============================================================*/
   PROCEDURE UPDATE_PAY_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2,
                             X_ERR_COUNT     OUT NUMBER,
                             P_ORG_ID        IN NUMBER,
                             P_INVOICE_NUM   IN VARCHAR2,
                             P_USER          IN VARCHAR2 DEFAULT NULL,
                             P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS

      V_INTERFACE_ID NUMBER;
      -- 更新付款计划头游标：按发票号/供应商/公司编码聚合 UPDATE_FLAG='Y' 的有单号调整数据。
      CURSOR CUR_UPD_SCHEDULE_HEADERS IS
         SELECT DISTINCT CPS.EXPENSE_DOC_NUM,
                         CPS.VENDOR_ID,
                         CPS.ORG_ID          SHORT_CODE,
                         HOU.ORGANIZATION_ID ORG_ID,
                         CPS.UPDATE_FLAG
           FROM CUX_PAYMENT_SCHEDULES CPS,
                HR_OPERATING_UNITS    HOU
          WHERE 1 = 1
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.UPDATE_FLAG = 'Y' --新增付款计划
            -- V1.4 2026-05-10 echizen_hua: 可空发票号过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_INVOICE_NUM IS NULL AND CPS.EXPENSE_DOC_NUM IS NOT NULL) OR CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM)
            AND CPS.ORG_ID = HOU.SHORT_CODE
            -- V1.4 2026-05-10 echizen_hua: 可空 OU 过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
            AND ((P_ORG_ID IS NULL AND HOU.ORGANIZATION_ID IS NOT NULL) OR HOU.ORGANIZATION_ID = P_ORG_ID)
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
            AND EXISTS (SELECT 1
                   FROM AP_INVOICES_ALL AIA
                  WHERE AIA.INVOICE_NUM = CPS.EXPENSE_DOC_NUM
                    AND AIA.VENDOR_ID = NVL(CPS.VENDOR_ID, AIA.VENDOR_ID)
                    AND AIA.ORG_ID = HOU.ORGANIZATION_ID);

      CURSOR CUR_UPD_SCHEDULE_LINES(P_INVOICE_NUMBER IN VARCHAR2,
                                    P_VENDOR_ID      IN NUMBER DEFAULT NULL,
                                    P_SHORT_CODE     IN NUMBER,
                                    P_UPDATE_FLAG    IN VARCHAR2) IS
         -- 读取当前步骤需要的主数据或金额汇总，用于后续业务校验。
         SELECT CPS.INTERFACE_ID,
                CPS.EXPENSE_DOC_NUM,
                CPS.VENDOR_ID,
                CPS.ORG_ID,
                CPS.PLANNED_PAYMENT_ID,
                CPS.SOURCE_ID,
                CPS.CURRENCY_CODE,
                CPS.DUE_DATE,
                CPS.GROSS_AMOUNT,
                CPS.PAYMENT_AMOUNT,
                CPS.FROZEN_FLAG,
                CPS.UPDATE_FLAG,
                CPS.PAYMENT_PRIORITY,
                CPS.INT_STATUS,
                 CPS.PAYMENT_METHOD,
                 CPS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
                 CPS.APS_PAYMENT_NUM,
                 CPS.DESCRIPTION
           FROM CUX_PAYMENT_SCHEDULES CPS
          WHERE 1 = 1
            AND CPS.SOURCE_CODE = G_DOC_SOURCE
            AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
            AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                   G_PAY_STATUS_FAILED,
                                   G_PAY_STATUS_LEGACY_UNPROCESS,
                                   G_PAY_STATUS_LEGACY_FAILED) --未处理
            AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUMBER
            AND (P_VENDOR_ID IS NULL OR CPS.VENDOR_ID = P_VENDOR_ID)
            AND CPS.ORG_ID = P_SHORT_CODE
            AND CPS.UPDATE_FLAG = P_UPDATE_FLAG
            AND (P_LOCK_REQUEST_ID IS NULL OR
                (CPS.OBJECT_VERSION_NUMBER = 2 AND
                CPS.REQUEST_ID = P_LOCK_REQUEST_ID))
          ORDER BY CPS.PAYMENT_AMOUNT DESC, CPS.INTERFACE_ID ASC;

      L_INVOICE_NUMBER            VARCHAR2(50);
      L_VENDOR_ID                 NUMBER;
      L_SHORT_CODE                NUMBER;
      L_UPDATE_FLAG               VARCHAR2(1);
      L_CROSS_AMOUNT              NUMBER;
      L_INVOICE_ID                NUMBER;
      L_BATCH_ID                  AP_PAYMENT_SCHEDULES_ALL.BATCH_ID%TYPE;
      L_EXTERNAL_BANK_ACCOUNT_ID  AP_PAYMENT_SCHEDULES_ALL.EXTERNAL_BANK_ACCOUNT_ID%TYPE;
      L_REMITTANCE_MESSAGE1       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE1%TYPE;
      L_REMITTANCE_MESSAGE2       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE2%TYPE;
      L_REMITTANCE_MESSAGE3       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE3%TYPE;
      L_REMIT_TO_SUPPLIER_NAME    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_NAME%TYPE;
      L_REMIT_TO_SUPPLIER_ID      AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_ID%TYPE;
      L_REMIT_TO_SUPPLIER_SITE    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE%TYPE;
      L_REMIT_TO_SUPPLIER_SITE_ID AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE_ID%TYPE;
      L_RELATIONSHIP_ID           AP_PAYMENT_SCHEDULES_ALL.RELATIONSHIP_ID%TYPE;
      L_PAYMENT_SCHD_REC          AP_PAYMENT_SCHEDULES_ALL%ROWTYPE;
      L_PAYMENT_NUM               NUMBER;
      L_DUMMY                     NUMBER;
      L_MSG                       VARCHAR2(500);
      L_SAFE_STATUS               VARCHAR2(1);
      L_SAFE_MSG                  VARCHAR2(4000);
      L_FROZEN_MATCH_COUNT        NUMBER;
      L_FROZEN_PAYMENT_NUM        AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM%TYPE;
      -- V1.9 多冻结行级联贪心扣减解冻变量（2026-09-09 / 2026-10-09）
      L_TOTAL_FROZEN_AVAIL        NUMBER;
      L_REMAIN_TO_DECREASE        NUMBER;
      L_CURR_DECREASE             NUMBER;
      L_SOURCE_PAYMENT_NUM        AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM%TYPE;
      L_APS_RESOLVE_MODE          VARCHAR2(30);
      L_SPECIAL_PAY_LINE_HANDLED  BOOLEAN;
      -- V1.5 抵充货款(DEDPAY)关联前期发票自动写客户编码相关变量（2026-08-12）
      L_DEDPAY_LINE_CNT   NUMBER;         -- 本发票当前锁定批内 DEDPAY 计划行数
      L_DEDPAY_CUR_CUST   VARCHAR2(150);  -- AP 发票当前客户编码（ATTRIBUTE15）
      L_DEDPAY_VENDOR_NAME VARCHAR2(240); -- AP 发票供应商名称（匹配输入）
      L_DEDPAY_CUST_CODE  VARCHAR2(150);  -- 供应商名匹配到的客户编码
      L_DEDPAY_MATCH_MSG  VARCHAR2(1000); -- 匹配结果/差异信息
      L_EXCEPTION EXCEPTION;
   -- UPDATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_ERR_COUNT     := 0;
      FOR REC_UPD_SCHEDULE_HEADERS IN CUR_UPD_SCHEDULE_HEADERS
      LOOP

         BEGIN
            -- 1.0 每张发票开始前清空错误消息，防止上一张发票的失败原因污染当前处理结果。
            L_MSG := NULL;
            -- 1.1 每张发票更新付款计划使用固定分隔日志，方便并发请求输出中区分单据明细。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_UPD_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划更新' ||
                             REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '开始处理====================');
            LOG_PAY_SCHEDULE('EXPENSE_DOC_NUM=' || REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '，VENDOR_ID=' || TO_CHAR(REC_UPD_SCHEDULE_HEADERS.VENDOR_ID) ||
                             '，COMPANY_CODE=' || TO_CHAR(REC_UPD_SCHEDULE_HEADERS.SHORT_CODE) ||
                             '，ORG_ID=' || TO_CHAR(REC_UPD_SCHEDULE_HEADERS.ORG_ID));
            LOG_PAY_SCHEDULE('发票号:' || REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM || '进行更新付款计划');
            L_INVOICE_NUMBER := REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM;
            L_VENDOR_ID      := REC_UPD_SCHEDULE_HEADERS.VENDOR_ID;
            L_SHORT_CODE     := REC_UPD_SCHEDULE_HEADERS.SHORT_CODE;
            L_UPDATE_FLAG    := REC_UPD_SCHEDULE_HEADERS.UPDATE_FLAG;
            -- UPDATE_PAY_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.BATCH_ID,
                      AIA.EXTERNAL_BANK_ACCOUNT_ID,
                      AIA.REMITTANCE_MESSAGE1,
                      AIA.REMITTANCE_MESSAGE2,
                      AIA.REMITTANCE_MESSAGE3,
                      AIA.REMIT_TO_SUPPLIER_NAME,
                      AIA.REMIT_TO_SUPPLIER_ID,
                      AIA.REMIT_TO_SUPPLIER_SITE,
                      AIA.REMIT_TO_SUPPLIER_SITE_ID,
                      AIA.RELATIONSHIP_ID
                 INTO L_INVOICE_ID,
                      L_BATCH_ID,
                      L_EXTERNAL_BANK_ACCOUNT_ID,
                      L_REMITTANCE_MESSAGE1,
                      L_REMITTANCE_MESSAGE2,
                      L_REMITTANCE_MESSAGE3,
                      L_REMIT_TO_SUPPLIER_NAME,
                      L_REMIT_TO_SUPPLIER_ID,
                      L_REMIT_TO_SUPPLIER_SITE,
                      L_REMIT_TO_SUPPLIER_SITE_ID,
                      L_RELATIONSHIP_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.INVOICE_NUM = L_INVOICE_NUMBER
                  AND AIA.ORG_ID = REC_UPD_SCHEDULE_HEADERS.ORG_ID
                  AND AIA.VENDOR_ID = NVL(L_VENDOR_ID, AIA.VENDOR_ID);
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG       := '查询AP发票信息失败，发票号=' || L_INVOICE_NUMBER || '，错误：' || SQLERRM;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  LOG_PAY_SCHEDULE(L_MSG);
                  RAISE L_EXCEPTION;
            END;

            LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    => L_INVOICE_ID,
                                         X_RETURN_STATUS => L_SAFE_STATUS,
                                         X_MSG_DATA      => L_SAFE_MSG);
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;

            -- 2.0 V1.5 抵充货款(DEDPAY)关联前期发票客户编码自动写入（方案文档 1.2/3.2 路径二）：
            --     本发票存在本次锁定的 ATTRIBUTE2='DEDPAY' 计划付款行且 AP 发票客户编码为空时，
            --     按供应商名称精确匹配客户并写入 AP_INVOICES_ALL.ATTRIBUTE15；
            --     多码/无码不写并记差异日志，等待财务补录；本段异常不阻断付款计划主流程。
            BEGIN
               -- 2.1 判定本发票当前锁定批内是否存在 DEDPAY 计划付款行（路径二标识）。
               SELECT COUNT(1)
                 INTO L_DEDPAY_LINE_CNT
                 FROM CUX_PAYMENT_SCHEDULES CPS
                WHERE CPS.EXPENSE_DOC_NUM = L_INVOICE_NUMBER
                  AND CPS.ORG_ID = L_SHORT_CODE
                  AND CPS.SOURCE_CODE = G_DOC_SOURCE
                  AND CPS.ATTRIBUTE2 = 'DEDPAY'
                  AND (P_LOCK_REQUEST_ID IS NULL OR
                      (CPS.OBJECT_VERSION_NUMBER = 2 AND
                      CPS.REQUEST_ID = P_LOCK_REQUEST_ID));

               IF NVL(L_DEDPAY_LINE_CNT, 0) > 0 THEN
                  -- 2.2 读取发票当前客户编码与供应商名称；已有客户编码（含财务补录）不覆盖。
                  BEGIN
                     SELECT AIA.ATTRIBUTE15, PV.VENDOR_NAME
                       INTO L_DEDPAY_CUR_CUST, L_DEDPAY_VENDOR_NAME
                       FROM AP_INVOICES_ALL AIA, PO_VENDORS PV
                      WHERE AIA.INVOICE_ID = L_INVOICE_ID
                        AND AIA.VENDOR_ID = PV.VENDOR_ID(+);
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_DEDPAY_CUR_CUST    := NULL;
                        L_DEDPAY_VENDOR_NAME := NULL;
                  END;

                  -- 2.2.1 V1.5.1 2026-08-13 噪声值归一：ATTRIBUTE15 的纯零串（'0'，UAT 实测
                  --       1,460 张 2014-01~2026-04 历史发票带此值）不是有效客户编码，按空处理
                  --       允许自动写入覆盖；与收款请求包 V1.3.3 的 4.5.0 噪声口径保持一致，
                  --       否则该类发票在本环节被视为"已有客户编码"跳过，到收款环节又被判为
                  --       噪声行级跳过，形成必须人工补录才能推进的死角。
                  IF L_DEDPAY_CUR_CUST IS NOT NULL AND
                     TRIM(TRANSLATE(L_DEDPAY_CUR_CUST, '0', ' ')) IS NULL THEN
                     LOG_PAY_SCHEDULE('抵充货款关联：发票 ATTRIBUTE15 为历史噪声值(' ||
                                      L_DEDPAY_CUR_CUST || ')，按空值处理并允许自动写入，INVOICE_NUM=' ||
                                      L_INVOICE_NUMBER);
                     L_DEDPAY_CUR_CUST := NULL;
                  END IF;

                  IF L_DEDPAY_CUR_CUST IS NULL THEN
                     -- 2.3 复用发票生成包供应商名→客户匹配：唯一命中返回编码，多码/无码返回空并附差异原因。
                     CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.GET_DEDPAY_CUSTOMER_CODE(P_VENDOR_NAME          => L_DEDPAY_VENDOR_NAME,
                                                                                    P_INVOICE_INTERFACE_ID => NULL,
                                                                                    X_CUSTOMER_CODE        => L_DEDPAY_CUST_CODE,
                                                                                    X_MATCH_MSG            => L_DEDPAY_MATCH_MSG);
                     LOG_PAY_SCHEDULE('抵充货款关联客户编码匹配：INVOICE_NUM=' || L_INVOICE_NUMBER ||
                                      '，' || NVL(L_DEDPAY_MATCH_MSG, 'NULL'));

                     -- 2.4 唯一命中才写入；V1.5.2 2026-08-13 改用自治事务过程，
                     --     写入成功后立即提交，不受外层付款计划处理事务回滚影响。
                     --     (V1.5.1 的噪声口径已由自治事务过程内部复用)
                     IF L_DEDPAY_CUST_CODE IS NOT NULL THEN
                        WRITE_DEDPAY_CUSTOMER_CODE(P_INVOICE_ID  => L_INVOICE_ID,
                                                   P_INVOICE_NUM => L_INVOICE_NUMBER,
                                                   P_CUST_CODE   => L_DEDPAY_CUST_CODE);
                     END IF;
                  ELSE
                     -- 2.5 已有客户编码：记录后跳过，保留财务补录值。
                     LOG_PAY_SCHEDULE('抵充货款关联：发票已存在客户编码，不覆盖，INVOICE_NUM=' ||
                                      L_INVOICE_NUMBER || '，ATTRIBUTE15=' || L_DEDPAY_CUR_CUST);
                  END IF;
               END IF;
            EXCEPTION
               WHEN OTHERS THEN
                  -- 2.6 自动写客户编码异常仅记日志，不影响付款计划主流程（重跑自愈）。
                  LOG_PAY_SCHEDULE('抵充货款关联客户编码自动写入异常（不阻断主流程）：INVOICE_NUM=' ||
                                   L_INVOICE_NUMBER || '，错误：' || SQLERRM);
            END;

            IF X_RETURN_STATUS = 'S' THEN
               FOR REC_UPD_SCHEDULE_LINES IN CUR_UPD_SCHEDULE_LINES(P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                                                    P_VENDOR_ID      => L_VENDOR_ID,
                                                                    P_SHORT_CODE     => L_SHORT_CODE,
                                                                    P_UPDATE_FLAG    => L_UPDATE_FLAG)
               LOOP
                  BEGIN
                     -- 3.0 每条接口行独立初始化错误消息和特殊分支标记，避免批次内串行污染。
                     L_MSG                       := NULL;
                     L_SPECIAL_PAY_LINE_HANDLED := FALSE;

                     -- 3.1 UPDATE_FLAG=Y 且 FROZEN_FLAG=N、付款申请号不为空时，
                     --     当前接口行表示付款行；需从同发票原冻结行扣减金额，再生成新的付款行。
                     --     V1.8/V1.9 方案二：支持多冻结行，按余额从大到小（次序：到期日早、行号小）级联贪心扣减。
                     IF NVL(REC_UPD_SCHEDULE_LINES.FROZEN_FLAG, 'N') = 'N' AND
                        REC_UPD_SCHEDULE_LINES.REQUEST_NO IS NOT NULL THEN
                        -- 3.1.1 汇总同票所有满足条件的有效冻结行可用余额（排除已推资金、已支付、0金额行）。
                        SELECT NVL(SUM(APS.AMOUNT_REMAINING), 0),
                               COUNT(1)
                          INTO L_TOTAL_FROZEN_AVAIL,
                               L_FROZEN_MATCH_COUNT
                          FROM AP_PAYMENT_SCHEDULES_ALL APS
                         WHERE APS.INVOICE_ID = L_INVOICE_ID
                           AND NVL(APS.HOLD_FLAG, 'N') = 'Y'
                           AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                           AND NVL(APS.PAYMENT_STATUS_FLAG, 'N') <> 'Y'
                           AND APS.AMOUNT_REMAINING > 0;

                        -- 3.1.2 校验发票可用冻结总额是否足够扣减；若无冻结行或总额不足则报错阻断。
                        IF L_FROZEN_MATCH_COUNT = 0 THEN
                           L_MSG       := '未找到可扣减的冻结付款计划行，发票号=' ||
                                          L_INVOICE_NUMBER ||
                                          '，付款申请号=' ||
                                          REC_UPD_SCHEDULE_LINES.REQUEST_NO ||
                                          '，INTERFACE_ID=' ||
                                          REC_UPD_SCHEDULE_LINES.INTERFACE_ID;
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           LOG_PAY_SCHEDULE(L_MSG);
                           RAISE L_EXCEPTION;
                        ELSIF L_TOTAL_FROZEN_AVAIL < REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT THEN
                           L_MSG       := '发票冻结行可用总余额不足，发票号=' ||
                                          L_INVOICE_NUMBER ||
                                          '，付款申请号=' ||
                                          REC_UPD_SCHEDULE_LINES.REQUEST_NO ||
                                          '，申请解冻金额=' ||
                                          REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                          '，可用冻结总额=' ||
                                          L_TOTAL_FROZEN_AVAIL ||
                                          '，冻结行数=' ||
                                          L_FROZEN_MATCH_COUNT ||
                                          '，INTERFACE_ID=' ||
                                          REC_UPD_SCHEDULE_LINES.INTERFACE_ID;
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           LOG_PAY_SCHEDULE(L_MSG);
                           RAISE L_EXCEPTION;
                        END IF;

                        LOG_PAY_SCHEDULE('多冻结行解冻扣减开始，INVOICE_ID=' || L_INVOICE_ID ||
                                         '，发票号=' || L_INVOICE_NUMBER ||
                                         '，申请解冻金额=' || REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT ||
                                         '，可用冻结总额=' || L_TOTAL_FROZEN_AVAIL ||
                                         '，候选冻结行数=' || L_FROZEN_MATCH_COUNT);

                        -- 3.1.3 按余额从大到小（次序：到期日早、行号小）遍历候选冻结行，执行级联贪心扣减。
                        L_REMAIN_TO_DECREASE := REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT;

                        FOR CUR_FROZEN IN (SELECT APS.PAYMENT_NUM,
                                                  APS.AMOUNT_REMAINING
                                             FROM AP_PAYMENT_SCHEDULES_ALL APS
                                            WHERE APS.INVOICE_ID = L_INVOICE_ID
                                              AND NVL(APS.HOLD_FLAG, 'N') = 'Y'
                                              AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                                              AND NVL(APS.PAYMENT_STATUS_FLAG, 'N') <> 'Y'
                                              AND APS.AMOUNT_REMAINING > 0
                                            ORDER BY APS.AMOUNT_REMAINING DESC,
                                                     APS.DUE_DATE ASC,
                                                     APS.PAYMENT_NUM ASC)
                        LOOP
                           EXIT WHEN L_REMAIN_TO_DECREASE <= 0;

                           -- 3.1.3.1 计算当前冻结行本次扣减金额
                           L_CURR_DECREASE := LEAST(CUR_FROZEN.AMOUNT_REMAINING, L_REMAIN_TO_DECREASE);

                           -- 3.1.3.2 校验当前冻结行扣减安全性
                           VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => L_INVOICE_ID,
                                                      P_PAYMENT_NUM   => CUR_FROZEN.PAYMENT_NUM,
                                                      P_ACTION_CODE   => 'SPLIT_FROZEN_PAY_LINE',
                                                      P_HANDLE_AMOUNT => L_CURR_DECREASE,
                                                      X_RETURN_STATUS => L_SAFE_STATUS,
                                                      X_MSG_DATA      => L_SAFE_MSG);
                           IF L_SAFE_STATUS <> 'S' THEN
                              L_MSG       := L_SAFE_MSG;
                              X_ERR_COUNT := X_ERR_COUNT + 1;
                              RAISE L_EXCEPTION;
                           END IF;

                           -- 3.1.3.3 记录 DML 日志与快照
                           LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_FROZEN_SOURCE',
                                                P_INVOICE_ID  => L_INVOICE_ID,
                                                P_PAYMENT_NUM => CUR_FROZEN.PAYMENT_NUM,
                                                P_AMOUNT      => L_CURR_DECREASE,
                                                P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                           BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_FROZEN_SOURCE',
                                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                          P_INVOICE_ID  => L_INVOICE_ID,
                                                          P_PAYMENT_NUM => CUR_FROZEN.PAYMENT_NUM,
                                                          P_AMOUNT      => L_CURR_DECREASE);

                           -- 3.1.3.4 扣减当前冻结行金额，保留原冻结行标记（HOLD_FLAG='Y'）
                           UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                              SET APS.GROSS_AMOUNT          = APS.GROSS_AMOUNT - L_CURR_DECREASE,
                                  APS.INV_CURR_GROSS_AMOUNT = APS.INV_CURR_GROSS_AMOUNT - L_CURR_DECREASE,
                                  APS.AMOUNT_REMAINING      = APS.AMOUNT_REMAINING - L_CURR_DECREASE,
                                  APS.HOLD_FLAG             = 'Y',
                                  -- V2.0 2026-10-20 echizen_hua: 补维护审计列，冻结行扣减时间可追溯。
                                  APS.LAST_UPDATE_DATE      = SYSDATE,
                                  APS.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
                                  APS.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
                            WHERE APS.INVOICE_ID = L_INVOICE_ID
                              AND APS.PAYMENT_NUM = CUR_FROZEN.PAYMENT_NUM;

                           LOG_PAY_SCHEDULE('级联扣减冻结行完成，INVOICE_ID=' || L_INVOICE_ID ||
                                            '，PAYMENT_NUM=' || CUR_FROZEN.PAYMENT_NUM ||
                                            '，原余额=' || CUR_FROZEN.AMOUNT_REMAINING ||
                                            '，扣减金额=' || L_CURR_DECREASE ||
                                            '，剩余待扣=' || (L_REMAIN_TO_DECREASE - L_CURR_DECREASE) ||
                                            '，影响行数=' || SQL%ROWCOUNT);

                           L_REMAIN_TO_DECREASE := L_REMAIN_TO_DECREASE - L_CURR_DECREASE;
                        END LOOP;

                        -- 3.1.4 防御性检查：确保待解冻金额已被完全扣减，若仍有未抵扣余额则报错阻断。
                        IF L_REMAIN_TO_DECREASE <> 0 THEN
                           L_MSG       := '级联扣减后待解冻金额未完全抵扣，发票号=' ||
                                          L_INVOICE_NUMBER ||
                                          '，未抵扣余额=' || L_REMAIN_TO_DECREASE;
                           X_ERR_COUNT := X_ERR_COUNT + 1;
                           LOG_PAY_SCHEDULE(L_MSG);
                           RAISE L_EXCEPTION;
                        END IF;

                        SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                          INTO L_PAYMENT_NUM
                          FROM AP_PAYMENT_SCHEDULES_ALL APS
                         WHERE APS.INVOICE_ID = L_INVOICE_ID;

                        LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_FROZEN_PAY_LINE',
                                             P_INVOICE_ID  => L_INVOICE_ID,
                                             P_PAYMENT_NUM => L_PAYMENT_NUM,
                                             P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                             P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_FROZEN_PAY_LINE',
                                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID  => L_INVOICE_ID,
                                                       P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                       P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);

                        INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                           (INVOICE_ID,
                            PAYMENT_NUM,
                            DUE_DATE,
                            DISCOUNT_DATE,
                            SECOND_DISCOUNT_DATE,
                            THIRD_DISCOUNT_DATE,
                            LAST_UPDATE_DATE,
                            LAST_UPDATED_BY,
                            LAST_UPDATE_LOGIN,
                            CREATION_DATE,
                            CREATED_BY,
                            PAYMENT_CROSS_RATE,
                            GROSS_AMOUNT,
                            INV_CURR_GROSS_AMOUNT,
                            DISCOUNT_AMOUNT_AVAILABLE,
                            SECOND_DISC_AMT_AVAILABLE,
                            THIRD_DISC_AMT_AVAILABLE,
                            AMOUNT_REMAINING,
                            DISCOUNT_AMOUNT_REMAINING,
                            PAYMENT_PRIORITY,
                            HOLD_FLAG,
                            PAYMENT_STATUS_FLAG,
                            BATCH_ID,
                            PAYMENT_METHOD_CODE,
                            EXTERNAL_BANK_ACCOUNT_ID,
                            ORG_ID,
                            REMITTANCE_MESSAGE1,
                            REMITTANCE_MESSAGE2,
                            REMITTANCE_MESSAGE3,
                            REMIT_TO_SUPPLIER_NAME,
                            REMIT_TO_SUPPLIER_ID,
                            REMIT_TO_SUPPLIER_SITE,
                            REMIT_TO_SUPPLIER_SITE_ID,
                            RELATIONSHIP_ID,
                            ATTRIBUTE2,
                            ATTRIBUTE3,
                            ATTRIBUTE4)
                        VALUES
                           (L_INVOICE_ID,
                            L_PAYMENT_NUM,
                            REC_UPD_SCHEDULE_LINES.DUE_DATE,
                            NULL,
                            NULL,
                            NULL,
                            SYSDATE,
                            FND_GLOBAL.USER_ID,
                            FND_GLOBAL.LOGIN_ID,
                            SYSDATE,
                            FND_GLOBAL.USER_ID,
                            1,
                            REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                            REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                            NULL,
                            NULL,
                            NULL,
                            REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                            0,
                            NVL(REC_UPD_SCHEDULE_LINES.PAYMENT_PRIORITY, 99),
                            'N',
                            'N',
                            L_BATCH_ID,
                            NVL(REC_UPD_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK'),
                            L_EXTERNAL_BANK_ACCOUNT_ID,
                            REC_UPD_SCHEDULE_HEADERS.ORG_ID,
                            L_REMITTANCE_MESSAGE1,
                            L_REMITTANCE_MESSAGE2,
                            L_REMITTANCE_MESSAGE3,
                            L_REMIT_TO_SUPPLIER_NAME,
                            L_REMIT_TO_SUPPLIER_ID,
                            L_REMIT_TO_SUPPLIER_SITE,
                            L_REMIT_TO_SUPPLIER_SITE_ID,
                            L_RELATIONSHIP_ID,
                            REC_UPD_SCHEDULE_LINES.SOURCE_ID,
                            REC_UPD_SCHEDULE_LINES.REQUEST_NO,
                            REC_UPD_SCHEDULE_LINES.INTERFACE_ID);

                        LOG_PAY_SCHEDULE('插入冻结转付款行完成，INVOICE_ID=' || L_INVOICE_ID ||
                                         '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                         '，影响行数=' || SQL%ROWCOUNT);
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_FROZEN_PAY_LINE',
                                                       P_CONTEXT        => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID     => L_INVOICE_ID,
                                                       P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                       P_AMOUNT         => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                       P_SNAPSHOT_STAGE => 'AFTER_INSERT');

                        -- 3.1 冻结转付款后，当前 CPS 改指新生成的可付款 APS。
                        WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID => REC_UPD_SCHEDULE_LINES.INTERFACE_ID,
                                                      P_PAYMENT_NUM  => L_PAYMENT_NUM,
                                                      P_CONTEXT      => 'FROZEN_TO_PAYMENT');

                        L_SPECIAL_PAY_LINE_HANDLED := TRUE;
                     ELSE
                        -- 3.2 普通到期日更新和拆分继续按 CPS 新字段、原 CREATE CPS、历史 ATTRIBUTE2 顺序解析。
                        RESOLVE_APS_PAYMENT_NUM(P_INTERFACE_ID        => REC_UPD_SCHEDULE_LINES.INTERFACE_ID,
                                                P_INVOICE_ID          => L_INVOICE_ID,
                                                P_EXPENSE_DOC_NUM     => REC_UPD_SCHEDULE_LINES.EXPENSE_DOC_NUM,
                                                P_VENDOR_ID           => REC_UPD_SCHEDULE_LINES.VENDOR_ID,
                                                P_SHORT_CODE          => REC_UPD_SCHEDULE_LINES.ORG_ID,
                                                P_PLANNED_PAYMENT_ID  => REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID,
                                                P_CURRENT_PAYMENT_NUM => REC_UPD_SCHEDULE_LINES.APS_PAYMENT_NUM,
                                                X_PAYMENT_NUM         => L_SOURCE_PAYMENT_NUM,
                                                X_RESOLVE_MODE        => L_APS_RESOLVE_MODE);
                     END IF;

                     IF NOT L_SPECIAL_PAY_LINE_HANDLED THEN

                     --1.首先检查需要更新的付款计划行是否有创建
                     SELECT COUNT(1)
                       INTO L_DUMMY
                       FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = L_INVOICE_ID
                        AND APS.PAYMENT_NUM = L_SOURCE_PAYMENT_NUM
                        AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --未推送到资金--add by sery 20161114
                        AND APS.AMOUNT_REMAINING >= REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                        AND APS.AMOUNT_REMAINING <> 0;

                     IF L_DUMMY = 0 THEN
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        L_MSG       := '需要更新的付款计划行尚未创建付款计划,或者可支付金额为0';
                        LOG_PAY_SCHEDULE('需要更新的付款计划行尚未创建付款计划,或者可支付金额为0');
                        RAISE L_EXCEPTION;
                     END IF;

                     SELECT COUNT(1)
                       INTO L_DUMMY
                       FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = L_INVOICE_ID
                        AND APS.PAYMENT_NUM = L_SOURCE_PAYMENT_NUM
                        AND APS.AMOUNT_REMAINING = REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                        AND APS.PAYMENT_STATUS_FLAG <> 'Y'
                        AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                        AND APS.DUE_DATE <> REC_UPD_SCHEDULE_LINES.DUE_DATE;

                      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
                      IF L_DUMMY > 0 THEN
                         --更新due_date
                        LOG_PAY_SCHEDULE_DML(P_ACTION     => 'UPDATE_DUE_DATE',
                                             P_INVOICE_ID => L_INVOICE_ID,
                                             P_AMOUNT     => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                             P_CONTEXT    => 'UPDATE_PAY_SCHEDULE');
                        BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION     => 'UPDATE_DUE_DATE',
                                                       P_CONTEXT    => 'UPDATE_PAY_SCHEDULE',
                                                       P_INVOICE_ID => L_INVOICE_ID,
                                                       P_AMOUNT     => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);
                         UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                            SET APS.DUE_DATE = REC_UPD_SCHEDULE_LINES.DUE_DATE,
                                -- V2.0 2026-10-20 echizen_hua: 补维护审计列，到期日调整时间可追溯。
                                APS.LAST_UPDATE_DATE   = SYSDATE,
                                APS.LAST_UPDATED_BY    = FND_GLOBAL.USER_ID,
                                APS.LAST_UPDATE_LOGIN  = FND_GLOBAL.LOGIN_ID
                         WHERE APS.INVOICE_ID = L_INVOICE_ID
                           AND APS.PAYMENT_NUM = L_SOURCE_PAYMENT_NUM
                           AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                            AND APS.AMOUNT_REMAINING = REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT
                            AND APS.PAYMENT_STATUS_FLAG <> 'Y';
                        LOG_PAY_SCHEDULE('更新付款计划到期日完成，INVOICE_ID=' || L_INVOICE_ID ||
                                         '，PLANNED_PAYMENT_ID=' ||
                                         REC_UPD_SCHEDULE_LINES.PLANNED_PAYMENT_ID ||
                                         '，影响行数=' || SQL%ROWCOUNT);

                        -- 3.2 到期日更新未生成新 APS，但仍回写解析结果以自愈历史 CPS。
                        WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID => REC_UPD_SCHEDULE_LINES.INTERFACE_ID,
                                                      P_PAYMENT_NUM  => L_SOURCE_PAYMENT_NUM,
                                                      P_CONTEXT      => 'UPDATE_DUE_DATE');

                         L_DUMMY := 0;
                      END IF;

                     -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
                     IF L_DUMMY = 0 THEN
                        --拆分付款计划
                        FOR DATA IN (SELECT *
                                       FROM (SELECT APS.*
                                               FROM AP_PAYMENT_SCHEDULES_ALL APS
                                              WHERE APS.INVOICE_ID = L_INVOICE_ID
                                                AND APS.PAYMENT_NUM = L_SOURCE_PAYMENT_NUM
                                                AND APS.AMOUNT_REMAINING >=
                                                    REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT --MODIFIED BY ECHIZEN_HUA 20161219 增加金额相等的情况
                                                AND APS.AMOUNT_REMAINING > 0
                                                AND NVL(APS.ATTRIBUTE1, 'N') = 'N'
                                                AND APS.PAYMENT_STATUS_FLAG <> 'Y'
                                              ORDER BY APS.PAYMENT_NUM)
                                      WHERE ROWNUM = 1)
                        LOOP
                           VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => DATA.INVOICE_ID,
                                                      P_PAYMENT_NUM   => DATA.PAYMENT_NUM,
                                                      P_ACTION_CODE   => 'SPLIT',
                                                      P_HANDLE_AMOUNT => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                      X_RETURN_STATUS => L_SAFE_STATUS,
                                                      X_MSG_DATA      => L_SAFE_MSG);
                           -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
                           IF L_SAFE_STATUS <> 'S' THEN
                              L_MSG       := L_SAFE_MSG;
                               X_ERR_COUNT := X_ERR_COUNT + 1;
                               RAISE L_EXCEPTION;
                            END IF;
                            --更新原有的gross_amount和amount_remaining.
                           LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_SPLIT_SOURCE',
                                                P_INVOICE_ID  => DATA.INVOICE_ID,
                                                P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                           BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_SPLIT_SOURCE',
                                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                          P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);
                             UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                               SET APS.GROSS_AMOUNT     = APS.GROSS_AMOUNT -
                                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  -- V1.1 2026-05-07 echizen_hua: 拆分原计划行时同步维护发票币金额。
                                  APS.INV_CURR_GROSS_AMOUNT = APS.INV_CURR_GROSS_AMOUNT -
                                                              REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  APS.AMOUNT_REMAINING = APS.AMOUNT_REMAINING -
                                                         REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                  APS.HOLD_FLAG        = 'Y',
                                  -- V2.0 2026-10-20 echizen_hua: 补维护审计列，拆分原行变更时间可追溯。
                                  APS.LAST_UPDATE_DATE   = SYSDATE,
                                  APS.LAST_UPDATED_BY    = FND_GLOBAL.USER_ID,
                                  APS.LAST_UPDATE_LOGIN  = FND_GLOBAL.LOGIN_ID
                             WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                               AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                           LOG_PAY_SCHEDULE('拆分原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                            '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                            '，影响行数=' || SQL%ROWCOUNT);

                            --插入新的记录
                           SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                             INTO L_PAYMENT_NUM
                             FROM AP_PAYMENT_SCHEDULES_ALL APS
                            WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                           LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_SPLIT_TARGET',
                                                P_INVOICE_ID  => L_INVOICE_ID,
                                                P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                P_CONTEXT     => 'UPDATE_PAY_SCHEDULE');
                           BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_SPLIT_TARGET',
                                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE',
                                                          P_INVOICE_ID  => L_INVOICE_ID,
                                                          P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                          P_AMOUNT      => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT);
                             INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                              (INVOICE_ID,
                               PAYMENT_NUM,
                               DUE_DATE,
                               DISCOUNT_DATE,
                               SECOND_DISCOUNT_DATE,
                               THIRD_DISCOUNT_DATE,
                               LAST_UPDATE_DATE,
                               LAST_UPDATED_BY,
                               LAST_UPDATE_LOGIN,
                               CREATION_DATE,
                               CREATED_BY,
                               PAYMENT_CROSS_RATE,
                               GROSS_AMOUNT,
                               INV_CURR_GROSS_AMOUNT,
                               DISCOUNT_AMOUNT_AVAILABLE,
                               SECOND_DISC_AMT_AVAILABLE,
                               THIRD_DISC_AMT_AVAILABLE,
                               AMOUNT_REMAINING,
                               DISCOUNT_AMOUNT_REMAINING,
                               PAYMENT_PRIORITY,
                               HOLD_FLAG,
                               PAYMENT_STATUS_FLAG,
                               BATCH_ID,
                               PAYMENT_METHOD_CODE,
                               EXTERNAL_BANK_ACCOUNT_ID,
                               ORG_ID,
                               REMITTANCE_MESSAGE1,
                               REMITTANCE_MESSAGE2,
                               REMITTANCE_MESSAGE3,
                               REMIT_TO_SUPPLIER_NAME,
                               REMIT_TO_SUPPLIER_ID,
                               REMIT_TO_SUPPLIER_SITE,
                               REMIT_TO_SUPPLIER_SITE_ID,
                               RELATIONSHIP_ID,
                               ATTRIBUTE2,
                               ATTRIBUTE3,
                               ATTRIBUTE4)
                           VALUES
                              (L_INVOICE_ID,
                               L_PAYMENT_NUM, --取当前发票计划的最大值
                               REC_UPD_SCHEDULE_LINES.DUE_DATE,
                               NULL,
                               NULL,
                               NULL,
                               SYSDATE,
                               FND_GLOBAL.USER_ID,
                               FND_GLOBAL.LOGIN_ID,
                               SYSDATE,
                               FND_GLOBAL.USER_ID,
                               1,
                               REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               NULL,
                               NULL,
                               NULL,
                               REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                               0,
                               NVL(REC_UPD_SCHEDULE_LINES.PAYMENT_PRIORITY, 99),
                               'N',
                               'N',
                               L_BATCH_ID,
                               NVL(REC_UPD_SCHEDULE_LINES.PAYMENT_METHOD, 'CHECK'),
                               L_EXTERNAL_BANK_ACCOUNT_ID,
                               REC_UPD_SCHEDULE_HEADERS.ORG_ID,
                               L_REMITTANCE_MESSAGE1,
                               L_REMITTANCE_MESSAGE2,
                               L_REMITTANCE_MESSAGE3,
                               L_REMIT_TO_SUPPLIER_NAME,
                               L_REMIT_TO_SUPPLIER_ID,
                               L_REMIT_TO_SUPPLIER_SITE,
                               L_REMIT_TO_SUPPLIER_SITE_ID,
                                L_RELATIONSHIP_ID,
                                REC_UPD_SCHEDULE_LINES.SOURCE_ID,
                                REC_UPD_SCHEDULE_LINES.REQUEST_NO,
                                REC_UPD_SCHEDULE_LINES.INTERFACE_ID);
                            LOG_PAY_SCHEDULE('插入拆分付款计划完成，INVOICE_ID=' || L_INVOICE_ID ||
                                             '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                             '，影响行数=' || SQL%ROWCOUNT);
                            -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                            -- 闭合拆分目标付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                            BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_SPLIT_TARGET',
                                                           P_CONTEXT        => 'UPDATE_PAY_SCHEDULE',
                                                           P_INVOICE_ID     => L_INVOICE_ID,
                                                           P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                           P_AMOUNT         => REC_UPD_SCHEDULE_LINES.PAYMENT_AMOUNT,
                                                           P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                            -- 3.3 普通拆分后，只有当前 CPS 改指新目标 APS，其余合并组接口行保持源号。
                            WRITEBACK_CPS_APS_PAYMENT_NUM(P_INTERFACE_ID => REC_UPD_SCHEDULE_LINES.INTERFACE_ID,
                                                          P_PAYMENT_NUM  => L_PAYMENT_NUM,
                                                          P_CONTEXT      => 'SPLIT_TARGET');
                           END LOOP;
                      END IF;
                     END IF;
                   EXCEPTION
                      WHEN OTHERS THEN
                        IF L_MSG IS NULL THEN
                           L_MSG := SUBSTR(SQLERRM, 1, 500);
                        END IF;
                        X_ERR_COUNT := X_ERR_COUNT + 1;
                        RAISE L_EXCEPTION;
                  END;
               END LOOP;
            END IF;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    => L_INVOICE_ID,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
            UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                  X_RETURN_MSG     => X_RETURN_MSG,
                                  P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                  P_VENDOR_ID      => L_VENDOR_ID,
                                  P_SHORT_CODE     => L_SHORT_CODE,
                                  P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                  P_STATUS_CODE    => G_PAY_STATUS_SUCCESS,
                                  P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
            -- 提交当前处理结果，固化状态回写、快照或锁释放。
            COMMIT;
            -- 1.8 每张发票更新付款计划结束时输出同款分隔日志，保留返回状态便于快速定位失败单据。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_UPD_SCHEDULE_HEADERS%ROWCOUNT) ||
                             '张付款计划更新' ||
                             REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                             '处理结束====================');
            LOG_PAY_SCHEDULE('处理结果：STATUS=S');
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK;
               UPDATE_PAY_SCHED_STATUS(X_RETURN_STATUS  => X_RETURN_STATUS,
                                     X_RETURN_MSG     => X_RETURN_MSG,
                                     P_INVOICE_NUMBER => L_INVOICE_NUMBER,
                                     P_VENDOR_ID      => L_VENDOR_ID,
                                     P_SHORT_CODE     => L_SHORT_CODE,
                                     P_UPDATE_FLAG    => L_UPDATE_FLAG,
                                     P_STATUS_CODE    => G_PAY_STATUS_FAILED,
                                     P_ERROR_MSG      => L_MSG,
                                     P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID);
               COMMIT;
               -- 1.9 更新付款计划异常分支同样输出结束分隔日志，避免并发日志块不闭合。
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(CUR_UPD_SCHEDULE_HEADERS%ROWCOUNT) ||
                                '张付款计划更新' ||
                                REC_UPD_SCHEDULE_HEADERS.EXPENSE_DOC_NUM ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
         END;

      END LOOP;
      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF X_ERR_COUNT > 0 THEN
         X_RETURN_STATUS := 'E';
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         -- V1.1 2026-05-10 echizen_hua: 补充顶层异常日志，避免入口只返回 E 丢失 SQLCODE 和 Backtrace。
            X_RETURN_MSG    := SUBSTRB('UPDATE_PAY_SCHEDULE异常：' || SQLCODE || SQLERRM ||
                                    '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                    1,
                                    2000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_RETURN_MSG,
                                               P_MODULE => 'UPDATE_PAY_SCHEDULE',
                                               P_PACKAGE_NAME => G_PKG_NAME);
   END UPDATE_PAY_SCHEDULE;

   /*===============================================================
     Program Name:   UPDATE_PAY_SCHEDULE2
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   处理无发票号的供应商余额付款计划拆分
     Parameters  :
                  out    X_RETURN_STATUS       -- 返回状态
                  out    X_RETURN_MSG          -- 返回消息
                  out    X_ERR_COUNT           -- 错误数量
                  in     P_ORG_ID              -- 组织主键
                  in     P_USER                -- 接口用户过滤
                  in     P_LOCK_REQUEST_ID     -- 锁定请求号
     Return      :   无
     Description :   单条 CPS 可跨多张发票生成多条 APS，保持原分摊逻辑且明确
                     不维护单值 CPS.APS_PAYMENT_NUM。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua         Creation
     V1.6      2026-08-20   echizen_hua       明确排除单值 APS_PAYMENT_NUM 维护
   ===============================================================*/
   PROCEDURE UPDATE_PAY_SCHEDULE2(X_RETURN_STATUS OUT VARCHAR2,
                               X_RETURN_MSG    OUT VARCHAR2,
                               X_ERR_COUNT     OUT NUMBER,
                               P_ORG_ID        IN NUMBER,
                               P_USER          IN VARCHAR2 DEFAULT NULL,
                               P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      L_AVAIL_AMOUNT  NUMBER;
      L_REMAIN_AMOUNT NUMBER; --剩余可处理金额
      L_HANDLE_AMOUNT NUMBER; --本次处理金额
      L_MSG           VARCHAR2(500);
      L_SAFE_STATUS   VARCHAR2(1);
      L_SAFE_MSG      VARCHAR2(4000);
      L_EXCEPTION EXCEPTION;
      L_INVOICE_ID                NUMBER;
      L_BATCH_ID                  AP_PAYMENT_SCHEDULES_ALL.BATCH_ID%TYPE;
      L_EXTERNAL_BANK_ACCOUNT_ID  AP_PAYMENT_SCHEDULES_ALL.EXTERNAL_BANK_ACCOUNT_ID%TYPE;
      L_REMITTANCE_MESSAGE1       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE1%TYPE;
      L_REMITTANCE_MESSAGE2       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE2%TYPE;
      L_REMITTANCE_MESSAGE3       AP_PAYMENT_SCHEDULES_ALL.REMITTANCE_MESSAGE3%TYPE;
      L_REMIT_TO_SUPPLIER_NAME    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_NAME%TYPE;
      L_REMIT_TO_SUPPLIER_ID      AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_ID%TYPE;
      L_REMIT_TO_SUPPLIER_SITE    AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE%TYPE;
      L_REMIT_TO_SUPPLIER_SITE_ID AP_PAYMENT_SCHEDULES_ALL.REMIT_TO_SUPPLIER_SITE_ID%TYPE;
      L_RELATIONSHIP_ID           AP_PAYMENT_SCHEDULES_ALL.RELATIONSHIP_ID%TYPE;
      L_PAYMENT_SCHD_REC          AP_PAYMENT_SCHEDULES_ALL%ROWTYPE;
      L_PAYMENT_NUM               NUMBER;
      L_DUMMY                     NUMBER;
      L_BATCH_INTERFACE_COUNT     NUMBER := 0;
      L_BATCH_INVOICE_COUNT       NUMBER := 0;
      L_BATCH_INSERT_COUNT        NUMBER := 0;
      L_BATCH_UPDATE_COUNT        NUMBER := 0;
      L_BATCH_DELETE_COUNT        NUMBER := 0;
      -- 候选付款计划游标：只选取同供应商/地点/币种、已验证、未推资金、未支付且暂挂的可拆分计划。
      CURSOR CUR_INVOICE_DATA(P_ORG_ID         IN NUMBER,
                              P_VENDOR_ID      IN NUMBER,
                              P_VENDOR_SITE_ID IN NUMBER,
                              P_CURRENCY_CODE  IN VARCHAR2) IS
         SELECT APS.INVOICE_ID,
                APS.ORG_ID,
                APS.PAYMENT_NUM,
                APS.GROSS_AMOUNT,
                APS.AMOUNT_REMAINING,
                AIA.BATCH_ID,
                AIA.INVOICE_NUM,
                AIA.EXTERNAL_BANK_ACCOUNT_ID,
                AIA.REMITTANCE_MESSAGE1,
                AIA.REMITTANCE_MESSAGE2,
                AIA.REMITTANCE_MESSAGE3,
                AIA.REMIT_TO_SUPPLIER_NAME,
                AIA.REMIT_TO_SUPPLIER_ID,
                AIA.REMIT_TO_SUPPLIER_SITE,
                AIA.REMIT_TO_SUPPLIER_SITE_ID,
                AIA.RELATIONSHIP_ID
           FROM AP_INVOICES_ALL          AIA,
                AP_PAYMENT_SCHEDULES_ALL APS
          WHERE AIA.ORG_ID = P_ORG_ID
            AND AIA.INVOICE_CURRENCY_CODE = P_CURRENCY_CODE
            AND AIA.INVOICE_ID = APS.INVOICE_ID
            AND APS.AMOUNT_REMAINING > 0
            AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --add by sery 20170426 融信通的不进行拆分
            AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --add by sery 20161125 未推送资金系统
            AND NVL(APS.HOLD_FLAG, 'N') = 'Y' --add by sery 20161125 取已暂挂
            AND APS.PAYMENT_STATUS_FLAG <> 'Y'
            AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                    AIA.INVOICE_AMOUNT,
                                                    AIA.PAYMENT_STATUS_FLAG,
                                                    AIA.INVOICE_TYPE_LOOKUP_CODE) IN ('APPROVED') --已验证
            AND AIA.VENDOR_ID = P_VENDOR_ID
            AND AIA.VENDOR_SITE_ID = P_VENDOR_SITE_ID
          ORDER BY AIA.INVOICE_ID,
                   AIA.INVOICE_DATE,
                   APS.PAYMENT_NUM;
   -- UPDATE_PAY_SCHEDULE2 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
      X_ERR_COUNT := 0;
      LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2批次开始，P_ORG_ID=' || NVL(TO_CHAR(P_ORG_ID), 'ALL') ||
                       '，P_USER=' || NVL(P_USER, 'ALL') ||
                       '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'));
      -- 1.0 无发票号 CPS 可跨多张发票生成多条 APS，不维护误导性的单值 APS_PAYMENT_NUM。
      LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2 不维护 CPS.APS_PAYMENT_NUM：该流程不存在唯一单票映射。');
      FOR UPD_DATA IN (SELECT CPS.VENDOR_ID,
                              CPS.INTERFACE_ID,
                              CPS.VENDOR_SITE_ID,
                              CPS.ORG_ID             SHORT_CODE,
                              CPS.DUE_DATE,
                              CPS.ATTRIBUTE3         REQUEST_NO,
                              CPS.ATTRIBUTE5         GATHER_ACCOUNT_NAME, --收款方
                              CPS.ATTRIBUTE6         GATHER_ACCOUNT, --银行账户
                              CPS.ATTRIBUTE7         GATHER_BANK, --银行名称ID
                              CPS.ATTRIBUTE8         GATHER_BRANK_NAME, --分行名称ID
                              CPS.ATTRIBUTE9         PROP_FLAG, --付款公私标识
                              cps.attribute11,--MOD BY IS_CHENMANQIONG 20190225 TB WT-229
                              CPS.PAYMENT_AMOUNT,
                              CPS.CURRENCY_CODE,
                              CPS.PAYMENT_PRIORITY,
                              CPS.PAYMENT_METHOD,
                              CPS.PLANNED_PAYMENT_ID,
                              CPS.SOURCE_ID,
                              HOU.ORGANIZATION_ID    ORG_ID,
                              CPS.UPDATE_FLAG
                         FROM CUX_PAYMENT_SCHEDULES CPS,
                              HR_OPERATING_UNITS    HOU
                        WHERE 1 = 1
                          AND CPS.SOURCE_CODE = G_DOC_SOURCE
                          AND (CPS.ATTRIBUTE4 = P_USER OR P_USER IS NULL)
                          /**
                           * @Description
                              v1.2 2026-05-09 10:30:00 无发票号更新付款计划支持 FAILED 状态自动重跑；
                                                      保留原有供应商余额校验、拆分和状态回写逻辑不变。
                           * @Author echizen_hua
                           * @Date 2026-05-09 10:30:00
                           **/
                          AND CPS.INT_STATUS IN (G_PAY_STATUS_UNPROCESS,
                                         G_PAY_STATUS_FAILED,
                                         G_PAY_STATUS_LEGACY_UNPROCESS,
                                         G_PAY_STATUS_LEGACY_FAILED) --未处理/失败重跑
                          AND CPS.UPDATE_FLAG = 'Y' --更新付款计划
                           AND CPS.EXPENSE_DOC_NUM IS NULL
                           AND CPS.ORG_ID = HOU.SHORT_CODE
                           -- V1.4 2026-05-10 echizen_hua: 可空 OU 过滤改为显式 OR 判断，替代 COL = NVL(P, COL) 以改善索引选择，并保留参数为空时排除列为空记录的原语义。
                           AND ((P_ORG_ID IS NULL AND HOU.ORGANIZATION_ID IS NOT NULL) OR HOU.ORGANIZATION_ID = P_ORG_ID)
                           AND (P_LOCK_REQUEST_ID IS NULL OR
                               (CPS.OBJECT_VERSION_NUMBER = 2 AND
                               CPS.REQUEST_ID = P_LOCK_REQUEST_ID)))
      LOOP
         BEGIN
            L_BATCH_INTERFACE_COUNT := L_BATCH_INTERFACE_COUNT + 1;
            -- 1.1 每条无单号付款计划接口行使用固定分隔日志，方便并发请求输出中区分单据明细。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                             '条无单号付款计划' ||
                             TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                             '开始处理====================');
            LOG_PAY_SCHEDULE('INTERFACE_ID=' || TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                             '，VENDOR_ID=' || TO_CHAR(UPD_DATA.VENDOR_ID) ||
                             '，VENDOR_SITE_ID=' || TO_CHAR(UPD_DATA.VENDOR_SITE_ID) ||
                             '，PAYMENT_AMOUNT=' || TO_CHAR(UPD_DATA.PAYMENT_AMOUNT) ||
                             '，ORG_ID=' || TO_CHAR(UPD_DATA.ORG_ID));
            LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2处理接口行，INTERFACE_ID=' || UPD_DATA.INTERFACE_ID ||
                              '，VENDOR_ID=' || UPD_DATA.VENDOR_ID ||
                              '，VENDOR_SITE_ID=' || UPD_DATA.VENDOR_SITE_ID ||
                             '，PAYMENT_AMOUNT=' || UPD_DATA.PAYMENT_AMOUNT);
            -- 1. 先按供应商维度汇总可支付余额，避免进入逐发票拆分后才发现总余额不足。
            --检查供应商剩余可付金额是否满足推送过来的支付金额
            SELECT NVL(SUM(APS.AMOUNT_REMAINING), 0)
              INTO L_AVAIL_AMOUNT
              FROM AP_INVOICES_ALL          AIA,
                   AP_PAYMENT_SCHEDULES_ALL APS
             WHERE AIA.ORG_ID = UPD_DATA.ORG_ID
               AND AIA.INVOICE_ID = APS.INVOICE_ID
               AND APS.AMOUNT_REMAINING > 0
               AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --add by sery 20170426 融信通的不进行拆分
               AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --add by sery 20161125 未推送资金系统
               AND NVL(APS.HOLD_FLAG, 'N') = 'Y' --add by sery 20161125 取已暂挂
               AND APS.PAYMENT_STATUS_FLAG <> 'Y'
               AND AIA.INVOICE_CURRENCY_CODE = UPD_DATA.CURRENCY_CODE
               AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                       AIA.INVOICE_AMOUNT,
                                                       AIA.PAYMENT_STATUS_FLAG,
                                                       AIA.INVOICE_TYPE_LOOKUP_CODE) IN
                   ('APPROVED') --已验证
               AND AIA.VENDOR_ID = UPD_DATA.VENDOR_ID
               AND AIA.VENDOR_SITE_ID = UPD_DATA.VENDOR_SITE_ID;
            -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
            IF L_AVAIL_AMOUNT < UPD_DATA.PAYMENT_AMOUNT THEN
               L_MSG       := '供应商可支付余额不足!';
               X_ERR_COUNT := X_ERR_COUNT + 1;
               LOG_PAY_SCHEDULE('供应商可支付余额不足');
               RAISE L_EXCEPTION;
            END IF;

            -- 2. 逐张消耗候选 AP 发票可支付余额，直到满足本条 HEC 无单号付款计划金额。
            --对付款计划进行拆分
            L_REMAIN_AMOUNT := UPD_DATA.PAYMENT_AMOUNT;
            FOR DATA IN CUR_INVOICE_DATA(P_ORG_ID         => UPD_DATA.ORG_ID,
                                         P_VENDOR_ID      => UPD_DATA.VENDOR_ID,
                                         P_VENDOR_SITE_ID => UPD_DATA.VENDOR_SITE_ID,
                                         P_CURRENCY_CODE  => UPD_DATA.CURRENCY_CODE)
            LOOP
               L_BATCH_INVOICE_COUNT := L_BATCH_INVOICE_COUNT + 1;
               IF L_REMAIN_AMOUNT <= 0 THEN
                  --可支付金额为0时退出循环
                  EXIT;
               END IF;
               LOG_PAY_SCHEDULE('拆分发票:' || DATA.INVOICE_NUM || '的付款计划');
               LOCK_AP_INVOICE_PAY_SCHEDULE(P_INVOICE_ID    => DATA.INVOICE_ID,
                                            X_RETURN_STATUS => L_SAFE_STATUS,
                                            X_MSG_DATA      => L_SAFE_MSG);
               IF L_SAFE_STATUS <> 'S' THEN
                  L_MSG       := L_SAFE_MSG;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  RAISE L_EXCEPTION;
               END IF;

               L_HANDLE_AMOUNT := ROUND(LEAST(DATA.AMOUNT_REMAINING, L_REMAIN_AMOUNT), 2); /*LEAST(DATA.AMOUNT_REMAINING, L_REMAIN_AMOUNT);*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
               VALIDATE_PAY_SCHEDULE_EDIT(P_INVOICE_ID    => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM   => DATA.PAYMENT_NUM,
                                          P_ACTION_CODE   => 'SPLIT_NO_INVOICE',
                                          P_HANDLE_AMOUNT => L_HANDLE_AMOUNT,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
               IF L_SAFE_STATUS <> 'S' THEN
                  L_MSG       := L_SAFE_MSG;
                  X_ERR_COUNT := X_ERR_COUNT + 1;
                  RAISE L_EXCEPTION;
               END IF;
               --如果余额大于当前行的可支付金额的处理
               IF L_REMAIN_AMOUNT >= DATA.AMOUNT_REMAINING THEN
                  IF DATA.GROSS_AMOUNT = DATA.AMOUNT_REMAINING THEN
                     --未支付的,将原有的付款计划删除,插入新的付款计划行;有部分支付的将已支付的更新后,再插入新的付款计划行
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_FULL',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => L_HANDLE_AMOUNT,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_FULL',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => L_HANDLE_AMOUNT);
                      -- 删除可被当前处理替换的旧付款计划数据，避免新旧计划重复生效。
                      DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号拆分删除原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_DELETE_COUNT := L_BATCH_DELETE_COUNT + SQL%ROWCOUNT;
                  ELSE
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_PART',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => L_HANDLE_AMOUNT,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_PART',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => L_HANDLE_AMOUNT);
                      UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                        SET APS.GROSS_AMOUNT        = ROUND(APS.GROSS_AMOUNT - L_HANDLE_AMOUNT, 2), /*APS.GROSS_AMOUNT - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            -- V1.1 2026-05-07 echizen_hua: 无单号拆分原计划行时同步维护发票币金额。
                            APS.INV_CURR_GROSS_AMOUNT = ROUND(APS.INV_CURR_GROSS_AMOUNT -
                                                               L_HANDLE_AMOUNT,
                                                               2),
                            APS.AMOUNT_REMAINING    = ROUND(APS.AMOUNT_REMAINING - L_HANDLE_AMOUNT,
                                                            2), /*APS.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.PAYMENT_STATUS_FLAG = 'Y',
                            -- V2.0 2026-10-20 echizen_hua: 补维护审计列，无单号拆分原行变更时间可追溯。
                            APS.LAST_UPDATE_DATE    = SYSDATE,
                            APS.LAST_UPDATED_BY     = FND_GLOBAL.USER_ID,
                            APS.LAST_UPDATE_LOGIN   = FND_GLOBAL.LOGIN_ID
                       WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                         AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号拆分更新原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_UPDATE_COUNT := L_BATCH_UPDATE_COUNT + SQL%ROWCOUNT;
                  END IF;
                  --插入新的记录
                  SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                    INTO L_PAYMENT_NUM
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                  LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET',
                                       P_INVOICE_ID  => DATA.INVOICE_ID,
                                       P_PAYMENT_NUM => L_PAYMENT_NUM,
                                       P_AMOUNT      => L_HANDLE_AMOUNT,
                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET',
                                                 P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID  => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                 P_AMOUNT      => L_HANDLE_AMOUNT);
                  INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                     (INVOICE_ID,
                      PAYMENT_NUM,
                      DUE_DATE,
                      DISCOUNT_DATE,
                      SECOND_DISCOUNT_DATE,
                      THIRD_DISCOUNT_DATE,
                      LAST_UPDATE_DATE,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_LOGIN,
                      CREATION_DATE,
                      CREATED_BY,
                      PAYMENT_CROSS_RATE,
                      GROSS_AMOUNT,
                      INV_CURR_GROSS_AMOUNT,
                      DISCOUNT_AMOUNT_AVAILABLE,
                      SECOND_DISC_AMT_AVAILABLE,
                      THIRD_DISC_AMT_AVAILABLE,
                      AMOUNT_REMAINING,
                      DISCOUNT_AMOUNT_REMAINING,
                      PAYMENT_PRIORITY,
                      HOLD_FLAG,
                      PAYMENT_STATUS_FLAG,
                      BATCH_ID,
                      PAYMENT_METHOD_CODE,
                      EXTERNAL_BANK_ACCOUNT_ID,
                      ORG_ID,
                      REMITTANCE_MESSAGE1,
                      REMITTANCE_MESSAGE2,
                      REMITTANCE_MESSAGE3,
                      REMIT_TO_SUPPLIER_NAME,
                      REMIT_TO_SUPPLIER_ID,
                      REMIT_TO_SUPPLIER_SITE,
                      REMIT_TO_SUPPLIER_SITE_ID,
                      RELATIONSHIP_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4)
                  VALUES
                     (DATA.INVOICE_ID,
                      L_PAYMENT_NUM, --取当前发票计划的最大值
                      UPD_DATA.DUE_DATE,
                      NULL,
                      NULL,
                      NULL,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      FND_GLOBAL.LOGIN_ID,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      1,
                      L_HANDLE_AMOUNT,
                      L_HANDLE_AMOUNT,
                      NULL,
                      NULL,
                      NULL,
                      L_HANDLE_AMOUNT,
                      0,
                      NVL(UPD_DATA.PAYMENT_PRIORITY, 99),
                      'N',
                      'N',
                      DATA.BATCH_ID,
                      NVL(UPD_DATA.PAYMENT_METHOD, 'CHECK'),
                      DATA.EXTERNAL_BANK_ACCOUNT_ID,
                      DATA.ORG_ID,
                      DATA.REMITTANCE_MESSAGE1,
                      DATA.REMITTANCE_MESSAGE2,
                      DATA.REMITTANCE_MESSAGE3,
                      DATA.REMIT_TO_SUPPLIER_NAME,
                      DATA.REMIT_TO_SUPPLIER_ID,
                      DATA.REMIT_TO_SUPPLIER_SITE,
                      DATA.REMIT_TO_SUPPLIER_SITE_ID,
                       DATA.RELATIONSHIP_ID,
                       UPD_DATA.SOURCE_ID,
                       UPD_DATA.REQUEST_NO,
                       UPD_DATA.INTERFACE_ID);
                  LOG_PAY_SCHEDULE('无单号拆分插入付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                   '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                   '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_INSERT_COUNT := L_BATCH_INSERT_COUNT + SQL%ROWCOUNT;
                  -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                  -- 闭合无单号拆分目标付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_NO_INVOICE_TARGET',
                                                 P_CONTEXT        => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID     => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                 P_AMOUNT         => L_HANDLE_AMOUNT,
                                                 P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                  L_REMAIN_AMOUNT := L_REMAIN_AMOUNT - L_HANDLE_AMOUNT;
               -- 3. 当前候选付款计划足够覆盖剩余待处理金额时，拆出处理金额并保留剩余金额为暂挂计划。
               ELSE
                  IF DATA.GROSS_AMOUNT = DATA.AMOUNT_REMAINING THEN
                     --未支付的,将原有的付款计划删除,插入新的付款计划行;有部分支付的将已支付的更新后,再插入新的付款计划行
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_REMAIN',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => DATA.AMOUNT_REMAINING,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'DELETE_NO_INVOICE_SOURCE_REMAIN',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => DATA.AMOUNT_REMAINING);
                      -- 删除可被当前处理替换的旧付款计划数据，避免新旧计划重复生效。
                      DELETE FROM AP_PAYMENT_SCHEDULES_ALL APS
                      WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                        AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号余额拆分删除原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_DELETE_COUNT := L_BATCH_DELETE_COUNT + SQL%ROWCOUNT;
                  ELSE
                     LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_REMAIN',
                                          P_INVOICE_ID  => DATA.INVOICE_ID,
                                          P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                          P_AMOUNT      => DATA.AMOUNT_REMAINING,
                                          P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                     BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_NO_INVOICE_SOURCE_REMAIN',
                                                    P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                    P_INVOICE_ID  => DATA.INVOICE_ID,
                                                    P_PAYMENT_NUM => DATA.PAYMENT_NUM,
                                                    P_AMOUNT      => DATA.AMOUNT_REMAINING);
                      UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                        SET APS.GROSS_AMOUNT        = ROUND(APS.GROSS_AMOUNT - DATA.AMOUNT_REMAINING,
                                                            2), /*APS.GROSS_AMOUNT - DATA.AMOUNT_REMAINING,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            -- V1.1 2026-05-07 echizen_hua: 原计划行按已处理余额冲减时同步维护发票币金额。
                            APS.INV_CURR_GROSS_AMOUNT = ROUND(APS.INV_CURR_GROSS_AMOUNT -
                                                               DATA.AMOUNT_REMAINING,
                                                               2),
                            APS.AMOUNT_REMAINING    = ROUND(APS.AMOUNT_REMAINING -
                                                            DATA.AMOUNT_REMAINING,
                                                            2), /*APS.AMOUNT_REMAINING - DATA.AMOUNT_REMAINING,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                            APS.PAYMENT_STATUS_FLAG = 'Y',
                            -- V2.0 2026-10-20 echizen_hua: 补维护审计列，无单号余额拆分原行变更时间可追溯。
                            APS.LAST_UPDATE_DATE    = SYSDATE,
                            APS.LAST_UPDATED_BY     = FND_GLOBAL.USER_ID,
                            APS.LAST_UPDATE_LOGIN   = FND_GLOBAL.LOGIN_ID
                       WHERE APS.INVOICE_ID = DATA.INVOICE_ID
                         AND APS.PAYMENT_NUM = DATA.PAYMENT_NUM;
                     LOG_PAY_SCHEDULE('无单号余额拆分更新原付款计划完成，INVOICE_ID=' || DATA.INVOICE_ID ||
                                      '，PAYMENT_NUM=' || DATA.PAYMENT_NUM ||
                                      '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_UPDATE_COUNT := L_BATCH_UPDATE_COUNT + SQL%ROWCOUNT;
                  END IF;
                  --插入新的记录
                  SELECT NVL(MAX(APS.PAYMENT_NUM), 0) + 1
                    INTO L_PAYMENT_NUM
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = DATA.INVOICE_ID;

                  LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_HANDLE',
                                       P_INVOICE_ID  => DATA.INVOICE_ID,
                                       P_PAYMENT_NUM => L_PAYMENT_NUM,
                                       P_AMOUNT      => L_HANDLE_AMOUNT,
                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_HANDLE',
                                                 P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID  => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM => L_PAYMENT_NUM,
                                                 P_AMOUNT      => L_HANDLE_AMOUNT);
                  INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                     (INVOICE_ID,
                      PAYMENT_NUM,
                      DUE_DATE,
                      DISCOUNT_DATE,
                      SECOND_DISCOUNT_DATE,
                      THIRD_DISCOUNT_DATE,
                      LAST_UPDATE_DATE,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_LOGIN,
                      CREATION_DATE,
                      CREATED_BY,
                      PAYMENT_CROSS_RATE,
                      GROSS_AMOUNT,
                      INV_CURR_GROSS_AMOUNT,
                      DISCOUNT_AMOUNT_AVAILABLE,
                      SECOND_DISC_AMT_AVAILABLE,
                      THIRD_DISC_AMT_AVAILABLE,
                      AMOUNT_REMAINING,
                      DISCOUNT_AMOUNT_REMAINING,
                      PAYMENT_PRIORITY,
                      HOLD_FLAG,
                      PAYMENT_STATUS_FLAG,
                      BATCH_ID,
                      PAYMENT_METHOD_CODE,
                      EXTERNAL_BANK_ACCOUNT_ID,
                      ORG_ID,
                      REMITTANCE_MESSAGE1,
                      REMITTANCE_MESSAGE2,
                      REMITTANCE_MESSAGE3,
                      REMIT_TO_SUPPLIER_NAME,
                      REMIT_TO_SUPPLIER_ID,
                      REMIT_TO_SUPPLIER_SITE,
                      REMIT_TO_SUPPLIER_SITE_ID,
                      RELATIONSHIP_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4)
                  VALUES
                     (DATA.INVOICE_ID,
                      L_PAYMENT_NUM, --取当前发票计划的最大值
                      UPD_DATA.DUE_DATE,
                      NULL,
                      NULL,
                      NULL,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      FND_GLOBAL.LOGIN_ID,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      1,
                      L_HANDLE_AMOUNT,
                      L_HANDLE_AMOUNT,
                      NULL,
                      NULL,
                      NULL,
                      L_HANDLE_AMOUNT,
                      0,
                      NVL(UPD_DATA.PAYMENT_PRIORITY, 99),
                      'N',
                      'N',
                      DATA.BATCH_ID,
                      NVL(UPD_DATA.PAYMENT_METHOD, 'CHECK'),
                      DATA.EXTERNAL_BANK_ACCOUNT_ID,
                      DATA.ORG_ID,
                      DATA.REMITTANCE_MESSAGE1,
                      DATA.REMITTANCE_MESSAGE2,
                      DATA.REMITTANCE_MESSAGE3,
                      DATA.REMIT_TO_SUPPLIER_NAME,
                      DATA.REMIT_TO_SUPPLIER_ID,
                      DATA.REMIT_TO_SUPPLIER_SITE,
                      DATA.REMIT_TO_SUPPLIER_SITE_ID,
                       DATA.RELATIONSHIP_ID,
                       UPD_DATA.SOURCE_ID,
                       UPD_DATA.REQUEST_NO,
                       UPD_DATA.INTERFACE_ID);
                  LOG_PAY_SCHEDULE('无单号余额拆分插入处理金额付款计划完成，INVOICE_ID=' ||
                                   DATA.INVOICE_ID ||
                                   '，PAYMENT_NUM=' || L_PAYMENT_NUM ||
                                   '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_INSERT_COUNT := L_BATCH_INSERT_COUNT + SQL%ROWCOUNT;
                  -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                  -- 闭合无单号余额处理付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_NO_INVOICE_TARGET_HANDLE',
                                                 P_CONTEXT        => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID     => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM    => L_PAYMENT_NUM,
                                                 P_AMOUNT         => L_HANDLE_AMOUNT,
                                                 P_SNAPSHOT_STAGE => 'AFTER_INSERT');
                  --将余额进行插入
                  LOG_PAY_SCHEDULE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_REMAIN',
                                       P_INVOICE_ID  => DATA.INVOICE_ID,
                                       P_PAYMENT_NUM => L_PAYMENT_NUM + 1,
                                       P_AMOUNT      => ROUND(DATA.AMOUNT_REMAINING -
                                                             L_HANDLE_AMOUNT,
                                                             2),
                                       P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2');
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'INSERT_NO_INVOICE_TARGET_REMAIN',
                                                 P_CONTEXT     => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID  => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM => L_PAYMENT_NUM + 1,
                                                 P_AMOUNT      => ROUND(DATA.AMOUNT_REMAINING -
                                                                       L_HANDLE_AMOUNT,
                                                                       2));
                  INSERT INTO AP_PAYMENT_SCHEDULES_ALL
                     (INVOICE_ID,
                      PAYMENT_NUM,
                      DUE_DATE,
                      DISCOUNT_DATE,
                      SECOND_DISCOUNT_DATE,
                      THIRD_DISCOUNT_DATE,
                      LAST_UPDATE_DATE,
                      LAST_UPDATED_BY,
                      LAST_UPDATE_LOGIN,
                      CREATION_DATE,
                      CREATED_BY,
                      PAYMENT_CROSS_RATE,
                      GROSS_AMOUNT,
                      INV_CURR_GROSS_AMOUNT,
                      DISCOUNT_AMOUNT_AVAILABLE,
                      SECOND_DISC_AMT_AVAILABLE,
                      THIRD_DISC_AMT_AVAILABLE,
                      AMOUNT_REMAINING,
                      DISCOUNT_AMOUNT_REMAINING,
                      PAYMENT_PRIORITY,
                      HOLD_FLAG,
                      PAYMENT_STATUS_FLAG,
                      BATCH_ID,
                      PAYMENT_METHOD_CODE,
                      EXTERNAL_BANK_ACCOUNT_ID,
                      ORG_ID,
                      REMITTANCE_MESSAGE1,
                      REMITTANCE_MESSAGE2,
                      REMITTANCE_MESSAGE3,
                      REMIT_TO_SUPPLIER_NAME,
                      REMIT_TO_SUPPLIER_ID,
                      REMIT_TO_SUPPLIER_SITE,
                      REMIT_TO_SUPPLIER_SITE_ID,
                      RELATIONSHIP_ID,
                      ATTRIBUTE2,
                      ATTRIBUTE3,
                      ATTRIBUTE4)
                  VALUES
                     (DATA.INVOICE_ID,
                      L_PAYMENT_NUM + 1,
                      UPD_DATA.DUE_DATE,
                      NULL,
                      NULL,
                      NULL,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      FND_GLOBAL.LOGIN_ID,
                      SYSDATE,
                      FND_GLOBAL.USER_ID,
                      1,
                      ROUND(DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT, 2), /*DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                      ROUND(DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT, 2), /*DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                      NULL,
                      NULL,
                      NULL,
                      ROUND(DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT, 2), /*DATA.AMOUNT_REMAINING - L_HANDLE_AMOUNT,*/ --MOD BY IS_CHENMANQIONG 20181120 ERP-170
                      0,
                      NVL(UPD_DATA.PAYMENT_PRIORITY, 99),
                      'Y', --暂挂
                      'N',
                      DATA.BATCH_ID,
                      NVL(UPD_DATA.PAYMENT_METHOD, 'CHECK'),
                      DATA.EXTERNAL_BANK_ACCOUNT_ID,
                      DATA.ORG_ID,
                      DATA.REMITTANCE_MESSAGE1,
                      DATA.REMITTANCE_MESSAGE2,
                      DATA.REMITTANCE_MESSAGE3,
                      DATA.REMIT_TO_SUPPLIER_NAME,
                      DATA.REMIT_TO_SUPPLIER_ID,
                      DATA.REMIT_TO_SUPPLIER_SITE,
                      DATA.REMIT_TO_SUPPLIER_SITE_ID,
                       DATA.RELATIONSHIP_ID,
                       UPD_DATA.SOURCE_ID,
                       UPD_DATA.REQUEST_NO,
                       UPD_DATA.INTERFACE_ID);
                  LOG_PAY_SCHEDULE('无单号余额拆分插入剩余金额付款计划完成，INVOICE_ID=' ||
                                   DATA.INVOICE_ID ||
                                   '，PAYMENT_NUM=' || (L_PAYMENT_NUM + 1) ||
                                   '，影响行数=' || SQL%ROWCOUNT);
                  L_BATCH_INSERT_COUNT := L_BATCH_INSERT_COUNT + SQL%ROWCOUNT;
                  -- V1.2 2026-05-09 echizen_hua: INSERT 成功后补记结构化快照，
                  -- 闭合无单号余额剩余付款计划行的 REQUEST_ID/ACTION_CODE 回滚链路。
                  BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION         => 'INSERT_NO_INVOICE_TARGET_REMAIN',
                                                 P_CONTEXT        => 'UPDATE_PAY_SCHEDULE2',
                                                 P_INVOICE_ID     => DATA.INVOICE_ID,
                                                 P_PAYMENT_NUM    => L_PAYMENT_NUM + 1,
                                                 P_AMOUNT         => ROUND(DATA.AMOUNT_REMAINING -
                                                                           L_HANDLE_AMOUNT,
                                                                           2),
                                                 P_SNAPSHOT_STAGE => 'AFTER_INSERT');

                  L_REMAIN_AMOUNT := L_REMAIN_AMOUNT - L_HANDLE_AMOUNT;
               END IF;
            --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 START
            -- 4. 历史融信通特殊单号需要同步收款银行字段到发票头，保持原接口兼容。
            IF UPD_DATA.REQUEST_NO LIKE 'X%' THEN
              UPDATE AP_INVOICES_ALL T
                 SET t.attribute1 = UPD_DATA.attribute11,
                     T.ATTRIBUTE2 = UPD_DATA.GATHER_BANK,
                     T.ATTRIBUTE3 = UPD_DATA.GATHER_BRANK_NAME,
                     T.ATTRIBUTE4 = UPD_DATA.GATHER_ACCOUNT
               WHERE T.INVOICE_ID = DATA.INVOICE_ID;
             END IF;
            --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 END

            VALIDATE_PAY_SCHEDULE_SUMMARY(P_INVOICE_ID    => DATA.INVOICE_ID,
                                          X_RETURN_STATUS => L_SAFE_STATUS,
                                          X_MSG_DATA      => L_SAFE_MSG);
            IF L_SAFE_STATUS <> 'S' THEN
               L_MSG       := L_SAFE_MSG;
               X_ERR_COUNT := X_ERR_COUNT + 1;
               RAISE L_EXCEPTION;
            END IF;
            END LOOP;
            -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
            UPDATE CUX_PAYMENT_SCHEDULES CPS
               SET CPS.INT_STATUS       = G_PAY_STATUS_SUCCESS,
                   CPS.INT_MES          = NULL,
                   CPS.LAST_UPDATE_DATE = SYSDATE
             WHERE 1 = 1
               AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID
               AND CPS.SOURCE_CODE = G_DOC_SOURCE
               AND (P_LOCK_REQUEST_ID IS NULL OR
                   (CPS.OBJECT_VERSION_NUMBER = 2 AND
                   CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
            -- 提交当前处理结果，固化状态回写、快照或锁释放。
            COMMIT;
            -- 1.9 每条无单号付款计划接口行结束时输出同款分隔日志，保留返回状态便于快速定位失败记录。
            LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                             '条无单号付款计划' ||
                             TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                             '处理结束====================');
            LOG_PAY_SCHEDULE('处理结果：STATUS=S');
         EXCEPTION
            WHEN L_EXCEPTION THEN
               ROLLBACK;
               X_RETURN_STATUS := 'E';
               X_RETURN_MSG    := SUBSTRB('UPDATE_PAY_SCHEDULE2接口行失败，INTERFACE_ID=' ||
                                          UPD_DATA.INTERFACE_ID || '，错误：' || L_MSG,
                                          1,
                                          2000);
               UPDATE CUX_PAYMENT_SCHEDULES CPS
                  SET CPS.INT_STATUS = G_PAY_STATUS_FAILED,
                      CPS.INT_MES          = SUBSTRB(L_MSG, 1, 500),
                      CPS.LAST_UPDATE_DATE = SYSDATE
                 WHERE 1 = 1
                   AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID
                   AND CPS.SOURCE_CODE = G_DOC_SOURCE
                   AND (P_LOCK_REQUEST_ID IS NULL OR
                      (CPS.OBJECT_VERSION_NUMBER = 2 AND
                      CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
               COMMIT;
               -- 1.10 无单号付款计划异常分支同样输出结束分隔日志，避免并发日志块不闭合。
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                                '条无单号付款计划' ||
                                TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
            WHEN OTHERS THEN
               ROLLBACK;
               L_MSG           := SUBSTRB('无单号付款计划处理异常，INTERFACE_ID=' ||
                                         UPD_DATA.INTERFACE_ID ||
                                         '，SQLCODE=' || SQLCODE ||
                                         '，SQLERRM=' || SUBSTR(SQLERRM, 1, 300),
                                         1,
                                         500);
               X_ERR_COUNT     := X_ERR_COUNT + 1;
               X_RETURN_STATUS := 'E';
               X_RETURN_MSG    := SUBSTRB(L_MSG || '，Backtrace=' ||
                                          DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                          1,
                                          2000);
               UPDATE CUX_PAYMENT_SCHEDULES CPS
                  SET CPS.INT_STATUS       = G_PAY_STATUS_FAILED,
                      CPS.INT_MES          = L_MSG,
                      CPS.LAST_UPDATE_DATE = SYSDATE
                WHERE 1 = 1
                  AND CPS.INTERFACE_ID = UPD_DATA.INTERFACE_ID
                  AND CPS.SOURCE_CODE = G_DOC_SOURCE
                  AND (P_LOCK_REQUEST_ID IS NULL OR
                      (CPS.OBJECT_VERSION_NUMBER = 2 AND
                      CPS.REQUEST_ID = P_LOCK_REQUEST_ID));
               COMMIT;
               LOG_PAY_SCHEDULE('=============第' || TO_CHAR(L_BATCH_INTERFACE_COUNT) ||
                                '条无单号付款计划' ||
                                TO_CHAR(UPD_DATA.INTERFACE_ID) ||
                                '处理结束====================');
               LOG_PAY_SCHEDULE('处理结果：STATUS=E，ERROR=' || L_MSG);
         END;
      END LOOP;
      -- 执行当前业务步骤，后续根据返回结果继续处理。
      LOG_PAY_SCHEDULE('UPDATE_PAY_SCHEDULE2批次完成，接口行数=' || L_BATCH_INTERFACE_COUNT ||
                       '，候选发票行数=' || L_BATCH_INVOICE_COUNT ||
                       '，插入行数=' || L_BATCH_INSERT_COUNT ||
                       '，更新行数=' || L_BATCH_UPDATE_COUNT ||
                       '，删除行数=' || L_BATCH_DELETE_COUNT ||
                       '，错误数=' || X_ERR_COUNT);
   END UPDATE_PAY_SCHEDULE2;
   PROCEDURE PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                                            X_RETURN_MSG    OUT VARCHAR2,
                                            X_ERR_COUNT     OUT NUMBER,
                                            P_COMPANY_CODE  IN NUMBER,
                                            P_ORG_ID        IN NUMBER,
                                            P_INVOICE_NUM   IN VARCHAR2,
                                            P_USER          IN VARCHAR2 DEFAULT NULL,
                                            P_PAY_SCHEDULE_NUM IN VARCHAR2 DEFAULT NULL,
                                            P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      L_LOCK_STATUS     VARCHAR2(1);
      L_LOCK_MSG        VARCHAR2(4000);
      L_LOCK_COUNT      NUMBER := 0;
      -- V1.2 2026-07-21 echizen_hua: 优先使用应付/预付发票包传入的统一锁请求号
      L_LOCK_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PAY_SCHED_LOCK_REQUEST_ID);
      L_PAY_SCHEDULE_NUM VARCHAR2(240) := NVL(P_PAY_SCHEDULE_NUM, P_INVOICE_NUM);
   -- PROCESS_REIMB_PAYMENT_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
      X_ERR_COUNT     := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票后置创建付款计划开始，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_ORG_ID=' || P_ORG_ID ||
              '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
              '，P_PAY_SCHEDULE_NUM=' || L_PAY_SCHEDULE_NUM ||
              '，P_USER=' || P_USER ||
              '，P_LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 先锁定当前发票对应的付款计划中间表行，避免独立付款计划请求同时处理同一张发票。
      --    预付款发票场景下，AP 发票号可能来自 EMS_CHECK_NUM，付款计划接口单号来自 CHECK_REQUEST_NUMBER。
      FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                               X_MSG_DATA      => L_LOCK_MSG,
                               X_LOCK_COUNT    => L_LOCK_COUNT,
                               P_COMPANY_CODE  => P_COMPANY_CODE,
                               P_INVOICE_NUM   => L_PAY_SCHEDULE_NUM,
                               P_USER          => P_USER,
                               P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := L_LOCK_MSG;
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票后置付款计划锁定失败：' || X_RETURN_MSG, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 1.1 V1.7 2026-08-31 echizen_hua: 若锁定行数为 0，检查是否因并发定时请求导致被锁，进行重试与强制接管
      IF NVL(L_LOCK_COUNT, 0) = 0 THEN
         DECLARE
            L_EXISTING_PENDING_CNT NUMBER := 0;
         BEGIN
            -- 检查当前发票是否存在待处理/被锁定的付款计划接口行
            SELECT COUNT(1)
              INTO L_EXISTING_PENDING_CNT
              FROM CUX_PAYMENT_SCHEDULES CPS
             WHERE CPS.EXPENSE_DOC_NUM = L_PAY_SCHEDULE_NUM
               AND CPS.SOURCE_CODE = G_DOC_SOURCE
               AND (P_COMPANY_CODE IS NULL OR CPS.ORG_ID = P_COMPANY_CODE)
               AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS, G_PAY_STATUS_LEGACY_SUCCESS);

            IF L_EXISTING_PENDING_CNT > 0 THEN
               -- 重试循环：最多等待重试 3 次（每次间隔 2 秒）
               FOR I IN 1 .. 3 LOOP
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '检测到当前发票存在未完成付款计划数据(行数=' || L_EXISTING_PENDING_CNT || ')但处于锁定状态，等待重试第 ' || I || ' 次，发票号=' || P_INVOICE_NUM,
                                                       P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
                  DBMS_LOCK.SLEEP(2);

                  FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                           X_MSG_DATA      => L_LOCK_MSG,
                                           X_LOCK_COUNT    => L_LOCK_COUNT,
                                           P_COMPANY_CODE  => P_COMPANY_CODE,
                                           P_INVOICE_NUM   => L_PAY_SCHEDULE_NUM,
                                           P_USER          => P_USER,
                                           P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
                  EXIT WHEN NVL(L_LOCK_COUNT, 0) > 0;
               END LOOP;

               -- 若重试后仍未获取到锁，执行单张发票强制接管
               IF NVL(L_LOCK_COUNT, 0) = 0 THEN
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '等待重试后仍未获取到锁，执行单张发票强制接管锁定，发票号=' || P_INVOICE_NUM || '，目标REQUEST_ID=' || L_LOCK_REQUEST_ID,
                                                       P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
                  TAKEOVER_PAY_SCHEDULE_LOCK(X_RETURN_STATUS   => L_LOCK_STATUS,
                                             X_MSG_DATA        => L_LOCK_MSG,
                                             X_LOCK_COUNT      => L_LOCK_COUNT,
                                             P_COMPANY_CODE    => P_COMPANY_CODE,
                                             P_INVOICE_NUM     => L_PAY_SCHEDULE_NUM,
                                             P_USER            => P_USER,
                                             P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
               END IF;
            END IF;
         END;
      END IF;

      IF NVL(L_LOCK_COUNT, 0) = 0 THEN
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '当前应付发票没有需要创建的付款计划数据，P_INVOICE_NUM=' || P_INVOICE_NUM, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 保持原应付发票成功路径语义：只创建当前发票 UPDATE_FLAG='N' 的付款计划，不扩大到更新/无单号拆分。
      CREATE_PAY_SCHEDULE(X_RETURN_STATUS   => X_RETURN_STATUS,
                          X_RETURN_MSG      => X_RETURN_MSG,
                          X_ERR_COUNT       => X_ERR_COUNT,
                          P_ORG_ID          => P_ORG_ID,
                          P_INVOICE_NUM     => P_INVOICE_NUM,
                          P_USER            => P_USER,
                          P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID,
                          P_PAY_SCHEDULE_NUM => L_PAY_SCHEDULE_NUM);

      -- 3. 正常出口释放当前请求锁；SUCCESS/FAILED 的业务结果由 CREATE_PAY_SCHEDULE 已经回写，不在解锁时覆盖。
      RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                P_RELEASE_MSG  => '应付发票后置付款计划创建结束，释放本请求锁定',
                                P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '应付发票后置创建付款计划结束，P_INVOICE_NUM=' || P_INVOICE_NUM ||
              '，P_PAY_SCHEDULE_NUM=' || L_PAY_SCHEDULE_NUM ||
              '，X_RETURN_STATUS=' || X_RETURN_STATUS ||
              '，X_ERR_COUNT=' || X_ERR_COUNT ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID ||
              '，X_RETURN_MSG=' || X_RETURN_MSG, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_REIMB_PAYMENT_SCHEDULE',
                                                P_BIZ_KEY    => 'INVOICE_NUM=' || P_INVOICE_NUM,
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '应付发票后置创建付款计划异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_RETURN_MSG, P_MODULE => 'PROCESS_REIMB_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         -- 4. 异常出口也释放本请求锁，防止付款计划中间表长期保留 OBJECT_VERSION_NUMBER=2。
         RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => X_RETURN_MSG,
                                   P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
   END PROCESS_REIMB_PAYMENT_SCHEDULE;
   PROCEDURE VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       IN VARCHAR2,
                                              P_DOC_TYPE      IN VARCHAR2,
                                              X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                              X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_PAY_SCHEDULE_COUNT NUMBER := 0;
   BEGIN
      -- 1. 初始化返回值并记录校验入口，便于从并发日志追踪阻断原因。
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '校验付款计划是否已传入，DOC_TYPE=' ||
              P_DOC_TYPE || '，BIZ_NUM=' || NVL(P_BIZ_NUM, 'NULL') ||
              '，UPDATE_FLAG=N', P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);

      -- 2. 单据号为空时无法与付款计划建立关联，直接阻断标准发票生成。
      IF P_BIZ_NUM IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '单据号为空，无法校验付款计划，不允许生成标准发票。';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA,
                 P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 3. 按业务单据号校验是否已收到待处理付款计划，UPDATE_FLAG='N' 表示本轮可创建付款计划。
      SELECT COUNT(1)
        INTO L_PAY_SCHEDULE_COUNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.EXPENSE_DOC_NUM = P_BIZ_NUM
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.UPDATE_FLAG = 'N';

      -- 4. 未收到付款计划时阻断发票生成，避免标准发票先生成后付款计划缺失或重复请求。
      IF L_PAY_SCHEDULE_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '付款计划未传入，不允许生成标准发票，单据号=' ||
                            P_BIZ_NUM || '，UPDATE_FLAG=N';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA,
                 P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 5. 校验通过，仅记录匹配数量，不修改付款计划状态。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款计划校验通过，DOC_TYPE=' ||
              P_DOC_TYPE || '，BIZ_NUM=' || P_BIZ_NUM ||
              '，匹配数量=' || L_PAY_SCHEDULE_COUNT,
              P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 6. 校验 SQL 异常按业务错误返回，避免异常绕过头表状态回写。
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := SUBSTRB('校验付款计划异常，单据号=' || NVL(P_BIZ_NUM, 'NULL') ||
                                    '，错误：' || SQLCODE || SQLERRM, 1, 1000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' ||
                 DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                 P_MODULE => 'VALIDATE_PAYMENT_SCHEDULE_EXISTS', P_PACKAGE_NAME => G_PKG_NAME);
   END VALIDATE_PAYMENT_SCHEDULE_EXISTS;
   PROCEDURE PROCESS_PAYMENT_SCHEDULE(ERRBUF       OUT NOCOPY VARCHAR2,
                                       RETCODE      OUT NOCOPY VARCHAR2,
                                       P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                       P_USER        IN VARCHAR2 DEFAULT NULL,
                                       P_ALLOW_FULL_RUN IN VARCHAR2 DEFAULT 'N',
                                       P_MAX_ROWS    IN NUMBER DEFAULT NULL) IS
      V_RETURN_STATUS VARCHAR2(100);
      V_RETURN_MSG    VARCHAR2(4000);
      V_ERR_COUNT     NUMBER;
      L_RUNNING_CNT   NUMBER;
      L_ERROR_CNT     NUMBER := 0;
      L_ORG_ID        NUMBER;
      L_INIT_STATUS   VARCHAR2(1);
      L_INIT_MSG      VARCHAR2(4000);
      L_LOCK_STATUS   VARCHAR2(1);
      L_LOCK_MSG      VARCHAR2(4000);
      L_LOCK_COUNT    NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER := GET_PAY_SCHED_LOCK_REQUEST_ID;
      L_SUCCESS_CNT   NUMBER := 0;
      L_FINAL_ERROR_CNT NUMBER := 0;
      L_PENDING_CNT   NUMBER := 0;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE   NUMBER;
      -- V1.3 2026-08-03: ALL 显式全公司标记（Y/N），区分显式全量与三参数全空的隐式全量。
      L_ALL_COMPANY    VARCHAR2(1) := 'N';
   -- PROCESS_PAYMENT_SCHEDULE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景；V1.3 起 ALL 为显式全公司范围，不按空参处理。
      L_COMPANY_CODE_PARAM := TRIM(REPLACE(P_COMPANY_CODE, CHR(0), ''));
      IF L_COMPANY_CODE_PARAM IS NULL THEN
         L_COMPANY_CODE := NULL;
      ELSIF UPPER(L_COMPANY_CODE_PARAM) = 'ALL' THEN
         -- 1.1 V1.3 2026-08-03: ALL 为显式全公司执行，置 L_ALL_COMPANY 标记，空参护栏对其放行。
         L_COMPANY_CODE := NULL;
         L_ALL_COMPANY  := 'Y';
      ELSE
         BEGIN
            L_COMPANY_CODE := TO_NUMBER(L_COMPANY_CODE_PARAM);
         EXCEPTION
            WHEN VALUE_ERROR THEN
               RETCODE := '2';
               ERRBUF  := '付款计划处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

       CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 付款计划，P_COMPANY_CODE=' || CASE WHEN L_ALL_COMPANY = 'Y' THEN 'ALL(全部公司)' ELSE NVL(TO_CHAR(L_COMPANY_CODE), '全部') END ||
                '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                '，P_USER=' || P_USER ||
                '，P_ALLOW_FULL_RUN=' || P_ALLOW_FULL_RUN ||
                '，P_MAX_ROWS=' || NVL(TO_CHAR(P_MAX_ROWS), 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);

       /**
        * @Description
           v1.1 2026-05-09 00:00:00 付款计划主入口增加全量执行显式开关；
                                   默认拒绝三参数全空的直接调用，避免绕过并发入口保护后误全量处理。
           v1.2 2026-05-09 12:45:00 增加 P_MAX_ROWS 可选批量上限；默认不限制，
                                   用于上线初期按批处理付款计划，降低单次请求影响面。
           v1.3 2026-08-03 00:00:00 公司编码显式传 ALL 按全公司范围执行，不再命中空参护栏；
                                   仅三参数真正全空且未显式 P_ALLOW_FULL_RUN=Y 时才拒绝。
        * @Author echizen_hua
        * @Date 2026-05-09 12:45:00
        **/
       -- 1.2 V1.3 2026-08-03: 护栏仅拦截三参数全空的隐式全量；显式 ALL（L_ALL_COMPANY='Y'）放行。
       IF L_COMPANY_CODE IS NULL AND L_ALL_COMPANY <> 'Y' AND P_INVOICE_NUM IS NULL AND P_USER IS NULL AND
          NVL(P_ALLOW_FULL_RUN, 'N') <> 'Y' THEN
          RETCODE := '2';
          ERRBUF  := '付款计划处理参数为空，默认禁止全量执行；如确需全量处理，请显式传入 P_ALLOW_FULL_RUN=Y。';
          CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
          CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
          RETURN;
       END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行，避免多个请求同时拆分同一批付款计划。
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
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_INVOICE_NUM), '#NULL#')
         AND NVL(FCR.ARGUMENT3, '#NULL#') = NVL(TO_CHAR(P_USER), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个付款计划处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 新入口按公司编码 SHORT_CODE 过滤；为空时保持原 MAIN 的全 OU 处理能力。
      IF L_COMPANY_CODE IS NOT NULL THEN
         SELECT HOU.ORGANIZATION_ID
           INTO L_ORG_ID
           FROM HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = L_COMPANY_CODE;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => L_ORG_ID,
                              X_RETURN_STATUS => L_INIT_STATUS,
                              X_MSG_DATA      => L_INIT_MSG);

         IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            RETCODE := '2';
            ERRBUF  := '付款计划职责初始化失败，COMPANY_CODE=' || L_COMPANY_CODE ||
                       '，ORG_ID=' || L_ORG_ID || '，错误：' || L_INIT_MSG;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
         END IF;
      ELSE
         L_ORG_ID := NULL;
      END IF;

      -- 3. 锁定本次请求范围内的付款计划中间表数据。
      --    后续三个处理阶段只读取当前 REQUEST_ID 锁定的记录，避免范围请求与单张请求重复拆分。
      FREEZE_PAY_SCHEDULE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                               X_MSG_DATA      => L_LOCK_MSG,
                               X_LOCK_COUNT    => L_LOCK_COUNT,
                               P_COMPANY_CODE  => L_COMPANY_CODE,
                               P_INVOICE_NUM   => P_INVOICE_NUM,
                               P_USER          => P_USER,
                               P_MAX_ROWS      => P_MAX_ROWS,
                               P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => 'HEC 付款计划锁定失败，释放本请求锁定',
                                   P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN;
      END IF;

      IF NVL(L_LOCK_COUNT, 0) = 0 THEN
         RETCODE := '0';
         ERRBUF  := 'HEC 付款计划没有可处理数据，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
                    '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                    '，P_USER=' || P_USER;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 4. 创建付款计划：迁移原 CREATE_SCHEDULE，处理 UPDATE_FLAG='N' 的未处理/失败数据。
      LOG_PAY_SCHEDULE('--------------插入付款计划开始-------------');
      BEGIN
         CREATE_PAY_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                             X_RETURN_MSG    => V_RETURN_MSG,
                             X_ERR_COUNT     => V_ERR_COUNT,
                             P_ORG_ID        => L_ORG_ID,
                             P_INVOICE_NUM   => P_INVOICE_NUM,
                             P_USER          => P_USER,
                             P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         IF NVL(V_ERR_COUNT, 0) > 0 THEN
            L_ERROR_CNT := L_ERROR_CNT + V_ERR_COUNT;
         ELSIF V_RETURN_STATUS = 'E' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := V_RETURN_MSG;
            LOG_PAY_SCHEDULE(V_RETURN_MSG);
         END IF;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE.CREATE_PAY_SCHEDULE',
                                                P_BIZ_KEY    => 'INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'ALL'),
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '创建付款计划异常');
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
      END;
      LOG_PAY_SCHEDULE('--------------插入付款计划结束-------------');

      -- 5. 更新付款计划：迁移原 UPDATE_SCHEDULE，处理有发票号的 UPDATE_FLAG='Y' 数据。
      LOG_PAY_SCHEDULE('--------------更新付款计划开始-------------');
      BEGIN
         UPDATE_PAY_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                             X_RETURN_MSG    => V_RETURN_MSG,
                             X_ERR_COUNT     => V_ERR_COUNT,
                             P_ORG_ID        => L_ORG_ID,
                             P_INVOICE_NUM   => P_INVOICE_NUM,
                             P_USER          => P_USER,
                             P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         IF NVL(V_ERR_COUNT, 0) > 0 THEN
            L_ERROR_CNT := L_ERROR_CNT + V_ERR_COUNT;
         ELSIF V_RETURN_STATUS = 'E' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := V_RETURN_MSG;
            LOG_PAY_SCHEDULE(V_RETURN_MSG);
         END IF;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE.UPDATE_PAY_SCHEDULE',
                                                P_BIZ_KEY    => 'INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'ALL'),
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '更新付款计划异常');
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
      END;
      LOG_PAY_SCHEDULE('--------------更新付款计划结束-------------');

      -- 6. 无单据号更新付款计划：迁移原 UPDATE_SCHEDULE2，按供应商可支付余额拆分付款计划。
      LOG_PAY_SCHEDULE('--------------更新付款计划开始(无单据号)-------------');
      BEGIN
         UPDATE_PAY_SCHEDULE2(X_RETURN_STATUS => V_RETURN_STATUS,
                              X_RETURN_MSG    => V_RETURN_MSG,
                              X_ERR_COUNT     => V_ERR_COUNT,
                              P_ORG_ID        => L_ORG_ID,
                              P_USER          => P_USER,
                              P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         IF NVL(V_ERR_COUNT, 0) > 0 THEN
            L_ERROR_CNT := L_ERROR_CNT + V_ERR_COUNT;
         ELSIF V_RETURN_STATUS = 'E' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := V_RETURN_MSG;
            LOG_PAY_SCHEDULE(V_RETURN_MSG);
         END IF;
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      EXCEPTION
         WHEN OTHERS THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            ERRBUF      := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE.UPDATE_PAY_SCHEDULE2',
                                                P_BIZ_KEY    => 'COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), 'ALL') ||
                                                                ',USER=' || NVL(P_USER, 'ALL'),
                                                P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                                P_EXTRA_MSG  => '无单据号更新付款计划异常');
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
      END;
      LOG_PAY_SCHEDULE('--------------更新付款计划结束(无单据号)-------------');

      -- 7.1 三段逻辑结束后仍未生成最终状态的锁定行，统一转 ERROR，避免并发请求显示成功但明细停留在处理中。
      -- V2.0 2026-10-20 echizen_hua: 上一轮已是 ERROR 的锁定行，本轮仅被 FREEZE 写入“锁定处理中，请求ID=…”占位消息，
      --   若继续按“排除 FAILED”处理，INT_MES 将永久停留在占位文本，运维会误判为“仍在处理中”。
      --   调整口径：成功状态一律不覆盖；FAILED 状态仅在消息仍为锁定占位文本时覆盖为兜底失败原因；
      --   本轮已由 UPDATE_PAY_SCHED_STATUS 写入真实业务错误的行（消息非占位前缀）保持原样，避免丢失真实原因。
      UPDATE CUX_PAYMENT_SCHEDULES CPS
         SET CPS.INT_STATUS       = G_PAY_STATUS_FAILED,
             CPS.INT_MES          = SUBSTRB('付款计划处理结束时仍未生成结果，可能原因：发票/OU/供应商等条件未命中处理游标，请检查接口数据',
                                            1,
                                            500),
             CPS.LAST_UPDATE_DATE = SYSDATE
       WHERE CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.REQUEST_ID = L_LOCK_REQUEST_ID
         AND CPS.SOURCE_CODE = G_DOC_SOURCE
         AND CPS.INT_STATUS NOT IN (G_PAY_STATUS_SUCCESS,
                                    G_PAY_STATUS_LEGACY_SUCCESS)
         AND (CPS.INT_STATUS NOT IN (G_PAY_STATUS_FAILED,
                                     G_PAY_STATUS_LEGACY_FAILED)
              OR CPS.INT_MES LIKE G_PAY_STATUS_LOCKING_PREFIX || '%');

      L_PENDING_CNT := SQL%ROWCOUNT;
      IF L_PENDING_CNT > 0 THEN
         LOG_PAY_SCHEDULE('付款计划处理完成后存在未生成结果的锁定行，已回写失败，数量=' ||
                          TO_CHAR(L_PENDING_CNT) ||
                          '，LOCK_REQUEST_ID=' || TO_CHAR(L_LOCK_REQUEST_ID));
         COMMIT;
      END IF;

      -- 7.2 按本请求锁定行的最终状态统计结果，避免按发票分组处理时错误数与接口行数不一致。
      SELECT NVL(SUM(CASE
                        WHEN CPS.INT_STATUS IN (G_PAY_STATUS_SUCCESS,
                                                G_PAY_STATUS_LEGACY_SUCCESS) THEN
                         1
                        ELSE
                         0
                     END),
                 0),
             NVL(SUM(CASE
                        WHEN CPS.INT_STATUS IN (G_PAY_STATUS_FAILED,
                                                G_PAY_STATUS_LEGACY_FAILED) THEN
                         1
                        ELSE
                         0
                     END),
                 0)
        INTO L_SUCCESS_CNT,
             L_FINAL_ERROR_CNT
        FROM CUX_PAYMENT_SCHEDULES CPS
       WHERE CPS.OBJECT_VERSION_NUMBER = 2
         AND CPS.REQUEST_ID = L_LOCK_REQUEST_ID
         AND CPS.SOURCE_CODE = G_DOC_SOURCE;

      -- 7.3 汇总三段处理结果。按并发请求规范区分全部成功、部分失败和全部失败，明细错误已回写 CUX_PAYMENT_SCHEDULES。
      IF L_FINAL_ERROR_CNT > 0 AND L_SUCCESS_CNT > 0 THEN
         RETCODE := '1';
         ERRBUF  := 'HEC 付款计划处理完成，部分记录失败，成功=' ||
                    TO_CHAR(L_SUCCESS_CNT) ||
                    '，失败=' || TO_CHAR(L_FINAL_ERROR_CNT);
      ELSIF L_FINAL_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 付款计划处理完成，全部记录失败，成功=0，失败=' ||
                    TO_CHAR(L_FINAL_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 付款计划处理完成，成功=' || TO_CHAR(L_SUCCESS_CNT) || '，失败=0';
      END IF;

      RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                P_RELEASE_MSG  => 'HEC 付款计划流程结束，释放本请求锁定',
                                P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PAYMENT_SCHEDULE',
                                         P_BIZ_KEY    => 'INVOICE_NUM=' || NVL(P_INVOICE_NUM, 'ALL'),
                                         P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                         P_EXTRA_MSG  => 'HEC 付款计划处理异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         -- 8. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         BEGIN
            RELEASE_PAY_SCHEDULE_LOCK(P_INTERFACE_ID => NULL,
                                      P_RELEASE_MSG  => ERRBUF,
                                      P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常退出时释放 HEC 付款计划锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PAYMENT_SCHEDULE;
   PROCEDURE PROCESS_PAYMENT_SCHEDULE_CP(ERRBUF       OUT NOCOPY VARCHAR2,
                                         RETCODE      OUT NOCOPY VARCHAR2,
                                         P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                         P_INVOICE_NUM IN VARCHAR2 DEFAULT NULL,
                                         P_USER        IN VARCHAR2 DEFAULT NULL) IS
      L_COMPANY_CODE_PARAM VARCHAR2(240) := P_COMPANY_CODE;
      L_INVOICE_NUM_PARAM  VARCHAR2(240) := P_INVOICE_NUM;
      L_USER_PARAM         VARCHAR2(240) := P_USER;
      L_COMPANY_CODE       NUMBER;
      L_INVOICE_NUM        VARCHAR2(100);
      L_USER               VARCHAR2(100);
      L_ARGUMENT_TEXT      VARCHAR2(2000);

      FUNCTION GET_REQUEST_ARGUMENT(P_PARAM_NAME IN VARCHAR2) RETURN VARCHAR2 IS
         L_ARGUMENT_POSITION NUMBER;
         L_VALUE             VARCHAR2(240);
      -- GET_REQUEST_ARGUMENT 根据 SRS 参数名称读取并发请求实参，解决 CHR(0) 空参数传递问题。
      BEGIN
         SELECT ARGUMENT_POSITION
           INTO L_ARGUMENT_POSITION
           FROM (SELECT FDFCU.END_USER_COLUMN_NAME,
                        ROW_NUMBER() OVER(ORDER BY FDFCU.COLUMN_SEQ_NUM,
                                                  FDFCU.APPLICATION_COLUMN_NAME) ARGUMENT_POSITION
                   FROM FND_CONCURRENT_PROGRAMS FCP,
                        FND_DESCR_FLEX_COL_USAGE_VL FDFCU
                  WHERE FDFCU.DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.' || FCP.CONCURRENT_PROGRAM_NAME
                    AND FCP.CONCURRENT_PROGRAM_NAME = 'CUX_PROCESS_DOC_HEC_PAY'
                    AND FDFCU.ENABLED_FLAG = 'Y')
          WHERE END_USER_COLUMN_NAME = P_PARAM_NAME;

         -- 动态读取 FND_CONCURRENT_REQUESTS.ARGUMENTn，n 来自 SRS 参数定义顺序。
         EXECUTE IMMEDIATE 'SELECT ARGUMENT' || L_ARGUMENT_POSITION ||
                           ' FROM FND_CONCURRENT_REQUESTS WHERE REQUEST_ID = :1'
            INTO L_VALUE
            USING FND_GLOBAL.CONC_REQUEST_ID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '读取付款计划并发参数，REQUEST_ID=' ||
                 FND_GLOBAL.CONC_REQUEST_ID || '，PARAM=' || P_PARAM_NAME ||
                 '，ARGUMENT_COLUMN=ARGUMENT' || L_ARGUMENT_POSITION ||
                 '，VALUE=' || NVL(L_VALUE, 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         -- 返回当前计算或处理结果，供上层流程继续判断。
         RETURN L_VALUE;
      EXCEPTION
         WHEN OTHERS THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '读取付款计划并发参数失败，REQUEST_ID=' ||
                    FND_GLOBAL.CONC_REQUEST_ID || '，PARAM=' || P_PARAM_NAME ||
                    '，错误：' || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
            -- 返回当前计算或处理结果，供上层流程继续判断。
            RETURN NULL;
      END GET_REQUEST_ARGUMENT;
   BEGIN
      IF NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) > 0 THEN
         BEGIN
            SELECT FCR.ARGUMENT_TEXT
              INTO L_ARGUMENT_TEXT
              FROM FND_CONCURRENT_REQUESTS FCR
             WHERE FCR.REQUEST_ID = FND_GLOBAL.CONC_REQUEST_ID;

            L_COMPANY_CODE_PARAM := GET_REQUEST_ARGUMENT('P_COMPANY_CODE');
            L_INVOICE_NUM_PARAM  := GET_REQUEST_ARGUMENT('P_INVOICE_NUM');
            L_USER_PARAM         := GET_REQUEST_ARGUMENT('P_USER');
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回读付款计划并发请求参数失败，REQUEST_ID=' ||
                       FND_GLOBAL.CONC_REQUEST_ID || '，错误：' || SQLERRM, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END IF;

      BEGIN
         L_COMPANY_CODE := CASE
                              -- 1.0 公司编码参数兼容并发请求传入 ALL 的场景，ALL 按全公司处理。
                              WHEN L_COMPANY_CODE_PARAM IS NULL OR
                                   TRIM(REPLACE(L_COMPANY_CODE_PARAM, CHR(0), '')) IS NULL OR
                                   UPPER(TRIM(REPLACE(L_COMPANY_CODE_PARAM, CHR(0), ''))) = 'ALL' THEN
                               NULL
                              ELSE
                               TO_NUMBER(TRIM(REPLACE(L_COMPANY_CODE_PARAM, CHR(0), '')))
                           END;
      EXCEPTION
         WHEN VALUE_ERROR THEN
            RETCODE := '2';
            ERRBUF  := '付款计划并发入口公司编码必须是数字或 ALL，当前值=' || L_COMPANY_CODE_PARAM;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
            RETURN;
      END;
      L_INVOICE_NUM  := CASE
                           -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                           WHEN L_INVOICE_NUM_PARAM IS NULL OR TRIM(REPLACE(L_INVOICE_NUM_PARAM, CHR(0), '')) IS NULL THEN
                            NULL
                           ELSE
                            TRIM(REPLACE(L_INVOICE_NUM_PARAM, CHR(0), ''))
                        END;
      L_USER         := CASE
                           -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                           WHEN L_USER_PARAM IS NULL OR TRIM(REPLACE(L_USER_PARAM, CHR(0), '')) IS NULL THEN
                            NULL
                           ELSE
                            TRIM(REPLACE(L_USER_PARAM, CHR(0), ''))
                        END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '付款计划并发入口参数规范化完成，REQUEST_ID=' || FND_GLOBAL.CONC_REQUEST_ID ||
              '，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), 'NULL') ||
              '，P_INVOICE_NUM=' || NVL(L_INVOICE_NUM, 'NULL') ||
              '，P_USER=' || NVL(L_USER, 'NULL') ||
              '，ARGUMENT_TEXT=' || NVL(L_ARGUMENT_TEXT, 'NULL'), P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);

      IF NVL(FND_GLOBAL.CONC_REQUEST_ID, -1) > 0 AND
         L_COMPANY_CODE IS NULL AND
         L_INVOICE_NUM IS NULL AND
         L_USER IS NULL THEN
         RETCODE := '2';
         ERRBUF  := '付款计划并发请求参数为空，已阻止全量执行。';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      PROCESS_PAYMENT_SCHEDULE(ERRBUF         => ERRBUF,
                               RETCODE        => RETCODE,
                               P_COMPANY_CODE => TO_CHAR(L_COMPANY_CODE),
                               P_INVOICE_NUM  => L_INVOICE_NUM,
                               P_USER         => L_USER);
   -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 付款计划并发入口异常：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'PROCESS_PAYMENT_SCHEDULE_CP', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PAYMENT_SCHEDULE_CP;

END CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG;
/
