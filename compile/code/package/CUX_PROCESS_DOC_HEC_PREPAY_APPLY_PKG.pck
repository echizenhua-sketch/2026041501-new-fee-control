CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 预付款核销业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责核销中间表处理与 AP 标准 APPLY 调用。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出预付款核销流程。
   *     V1.1     2026-07-16  echizen_hua      支持外部传入 LOCK_REQUEST_ID，修复应付自动核销锁号不一致
   *     V1.2     2026-11-27  echizen_hua      新增 APPLY_PREPAY_BY_LINES 绕开 Bug 14112307 提前退出缺陷并强制校验实核总额；修复核销期间取 APPLY_DATE 对应打开 AP 期间
   *===============================================================*/

/*===============================================================
   *    Program Name:   PROCESS_PREPAY_APPLY
   *    Author      :   echizen_hua
   *    Date        :   2026-05-07
   *    Purpose     :   处理 HEC 发票核销中间表数据，将 AP 标准发票与预付款发票核销
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_APPLY_NUM                    标准发票号码/APPLY_NUM，传入时只处理单张发票核销
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-07   echizen_hua     参考 CUX_EMS_AP_INTERFACE_PKG.PREPAY_APPLY_MAIN 迁移
   *     V1.1     2026-07-16   echizen_hua     FREEZE/RELEASE 支持 P_LOCK_REQUEST_ID
   *     V2.0     2026-07-15   liguanhua       阶段二：迁移到独立包
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                  RETCODE      OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                  P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL);

   -- 以下方法同时供入口包包装与应付发票自动核销路径调用

   PROCEDURE FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                      X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                      X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                      P_COMPANY_CODE  IN NUMBER,
                                      P_APPLY_NUM     IN VARCHAR2,
                                      P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N',
                                      P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);

   PROCEDURE RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);

   PROCEDURE UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                        P_RETURN_STA  IN VARCHAR2,
                                        P_RETURN_CODE IN VARCHAR2,
                                        P_RETURN_MES  IN VARCHAR2,
                                        P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                        P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                        P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y');

   PROCEDURE PROCESS_ONE_PREPAY_APPLY(RETCODE       OUT VARCHAR2,
                                      ERRBUF        OUT VARCHAR2,
                                      P_ORG_ID      IN NUMBER,
                                      P_INVOICE_NUM IN VARCHAR2,
                                      P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);

   /*===============================================================
     Program Name:   APPLY_PREPAY_BY_LINES
     Author      :   echizen_hua
     Created     :   2026-11-27
     Purpose     :   按预付款可用 ITEM 行逐行核销标准发票并校验实际落库总额
     Parameters  :
                  in     P_ORG_ID               -- 业务实体 ID (ORG_ID)
                  in     P_INVOICE_ID           -- 标准发票 ID
                  in     P_PREPAY_INVOICE_ID    -- 预付款发票 ID
                  in     P_PREPAY_NUM           -- 预付款发票号
                  in     P_VENDOR_ID            -- 供应商 ID
                  in     P_APPLY_AMOUNT         -- 本次目标核销金额
                  in     P_PREPAY_GL_DATE       -- 核销 GL 日期
                  in     P_PREPAY_PERIOD_NAME   -- 核销 AP 会计期间（需与 GL 日期匹配）
                  in     P_USER_ID              -- 操作用户 ID
                  in     P_LAST_UPDATE_LOGIN    -- 登录会话 ID
                  in     P_CALLING_SEQUENCE     -- 调用链标识
                  out    X_APPLIED_AMOUNT       -- 实际落库核销金额增量
                  out    X_ERROR_MESSAGE        -- 失败原因说明
     Return      :   BOOLEAN（TRUE=全额核销成功且落库总额校验通过；FALSE=核销失败或金额不足，需调用方回滚）
     Description :   替代存在 Oracle Bug 14112307 提前退出缺陷的 AP_PREPAY_PKG.APPLY_PREPAY_FR_PREPAY，
                     按预付款发票可用 ITEM 行顺序循环调用 AP_PREPAY_PKG.APPLY_PREPAY_LINE，
                     并在核销前后比对 AP_INVOICE_LINES_ALL 实核增量，确保不出现部分核销误报成功。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-11-27   echizen_hua       Creation
   ===============================================================*/
   FUNCTION APPLY_PREPAY_BY_LINES(P_ORG_ID             IN NUMBER,
                                  P_INVOICE_ID         IN NUMBER,
                                  P_PREPAY_INVOICE_ID  IN NUMBER,
                                  P_PREPAY_NUM         IN VARCHAR2,
                                  P_VENDOR_ID          IN NUMBER,
                                  P_APPLY_AMOUNT       IN NUMBER,
                                  P_PREPAY_GL_DATE     IN DATE,
                                  P_PREPAY_PERIOD_NAME IN VARCHAR2,
                                  P_USER_ID            IN NUMBER DEFAULT -1,
                                  P_LAST_UPDATE_LOGIN  IN NUMBER DEFAULT -1,
                                  P_CALLING_SEQUENCE   IN VARCHAR2 DEFAULT NULL,
                                  X_APPLIED_AMOUNT     OUT NOCOPY NUMBER,
                                  X_ERROR_MESSAGE      OUT NOCOPY VARCHAR2)
      RETURN BOOLEAN;

END CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 预付款核销业务流实现。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG';
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DOC_SOURCE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_STATUS_NEW             CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_NEW;
   G_STATUS_COMPLETE        CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_STATUS_ERROR           CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_ERROR;
   G_STATUS_VALIDATE_FAILED CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_VALIDATE_FAILED;
   G_FK_PROXY_CODE  CONSTANT VARCHAR2(20) := 'N_HEC';
   G_PS_PROXY_CODE  CONSTANT VARCHAR2(20) := 'PS';
   G_RMA_PROXY_CODE CONSTANT VARCHAR2(20) := 'OM_RMA';

/*============================================================================
   Function  :  GET_PREPAY_APPLY_LOCK_REQUEST_ID（包内私有）
   Purpose   :  生成当前请求的预付款核销锁定请求 ID；并发请求中使用请求 ID，
                手工调试时使用负 SID，便于 REQUEST_ID 锁定链路追溯。
   ==============================================================================*/
   FUNCTION GET_PREPAY_APPLY_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      -- 1. 并发程序运行时统一使用包级请求 ID，避免职责初始化后全局上下文变化导致锁号漂移。
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      -- 2. 本地脚本或手工调试没有并发请求号时，使用负 SID 避免与真实请求号冲突。
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;

      -- 3. 返回统一锁请求号，供 FREEZE/UPDATE/RELEASE 三段链路使用。
      RETURN L_REQUEST_ID;
   END GET_PREPAY_APPLY_LOCK_REQUEST_ID;

   PROCEDURE FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                      X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                      X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                      P_COMPANY_CODE  IN NUMBER,
                                      P_APPLY_NUM     IN VARCHAR2,
                                      P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N',
                                      P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_PREPAY_APPLY_DATA';
      -- V1.1 2026-07-16 echizen_hua: 允许调用方传入锁请求号，避免跨包首次加载时 CONC_REQUEST_ID 漂移
      L_LOCK_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_APPLY_LOCK_REQUEST_ID);
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- 只锁定当前请求参数范围内仍可处理的核销关系；
      -- NEW/ERROR 为新接收链路状态，UNPROCESS/VALIDATE_FAILED/FAILED 为原接口历史状态。
      CURSOR CUR_LOCK_APPLY IS
         SELECT CPA.ROWID ROW_ID
           FROM CUX_ERP_PREPAY_NUM_APPLY CPA,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CPA.ORG_ID
           AND (P_COMPANY_CODE IS NULL OR
               CPA.ORG_ID = P_COMPANY_CODE)
           AND (CPA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
           AND CPA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE)
           AND NVL(CPA.SOURCE, 'N_HEC') = 'N_HEC'
           AND ((NVL(P_ONLY_NEW, 'N') = 'Y' AND
                CPA.INT_STATUS = G_STATUS_NEW)
              OR (NVL(P_ONLY_NEW, 'N') <> 'Y' AND
                 CPA.INT_STATUS IN
                 (G_STATUS_NEW,
                  G_STATUS_ERROR,
                  'UNPROCESS',
                  'VALIDATE_FAILED',
                  'FAILED')))
            AND NVL(CPA.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY CPA.ORG_ID,
                   CPA.APPLY_NUM,
                   CPA.INTERFACE_ID
          FOR UPDATE NOWAIT;
   -- FREEZE_PREPAY_APPLY_DATA 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;
      X_LOCK_COUNT    := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 预付款核销数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，P_ONLY_NEW=' || P_ONLY_NEW ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
      OPEN CUR_LOCK_APPLY;
     LOOP
         FETCH CUR_LOCK_APPLY BULK COLLECT
            INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;

         IF L_ROWID_TBL.COUNT = 0 THEN
            L_LOCK_LOOP_BOOL := TRUE;
            EXIT;
         END IF;

         -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
         FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
            UPDATE CUX_ERP_PREPAY_NUM_APPLY A
               SET A.OBJECT_VERSION_NUMBER = 2,
                   A.REQUEST_ID            = L_LOCK_REQUEST_ID,
                   A.INT_MES           = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 1000),
                   A.LAST_UPDATE_DATE  = SYSDATE,
                   A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                   A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
             WHERE A.ROWID = L_ROWID_TBL(I);

          X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
          L_LOCK_LOOP_BOOL := CUR_LOCK_APPLY%NOTFOUND;

          EXIT WHEN L_LOCK_LOOP_BOOL;
       END LOOP;
       -- 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围。
       CLOSE CUR_LOCK_APPLY;

       -- V1.3 2026-05-09 echizen_hua: FOR UPDATE 游标关闭后再统一提交，
       -- 避免循环内提交导致后续 FETCH 触发 ORA-01002。
       COMMIT;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 预付款核销数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         IF CUR_LOCK_APPLY%ISOPEN THEN
            CLOSE CUR_LOCK_APPLY;
         END IF;
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := CASE
                               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                               WHEN SQLCODE = -54 THEN
                                '锁定 HEC 预付款核销数据失败：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM
                               ELSE
                                '锁定 HEC 预付款核销数据失败：' || SQLCODE || SQLERRM
                            END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PREPAY_APPLY_DATA;

   PROCEDURE RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                       P_RELEASE_MSG  IN VARCHAR2,
                                       P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      -- V1.1 2026-07-16 echizen_hua: 与 FREEZE/PROCESS_ONE 共用同一锁请求号
      L_LOCK_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_APPLY_LOCK_REQUEST_ID);
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PREPAY_APPLY_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款核销锁定，INTERFACE_ID=' ||
              NVL(TO_CHAR(P_INTERFACE_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_PREPAY_APPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR/VALIDATE_FAILED 的业务结果不被解锁信息覆盖。
      UPDATE CUX_ERP_PREPAY_NUM_APPLY A
         SET A.OBJECT_VERSION_NUMBER = 1,
             A.INT_MES               = CASE
                                           WHEN A.INT_STATUS IN
                                                (G_STATUS_COMPLETE, G_STATUS_ERROR, G_STATUS_VALIDATE_FAILED) THEN
                                            A.INT_MES
                                           ELSE
                                            SUBSTRB(P_RELEASE_MSG, 1, 1000)
                                       END,
             A.LAST_UPDATE_DATE      = SYSDATE,
             A.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE (P_INTERFACE_ID IS NULL OR A.INTERFACE_ID = P_INTERFACE_ID)
         AND A.OBJECT_VERSION_NUMBER = 2
         AND A.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款核销锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PREPAY_APPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PREPAY_APPLY_LOCK;

   PROCEDURE UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                        P_RETURN_STA  IN VARCHAR2,
                                        P_RETURN_CODE IN VARCHAR2,
                                        P_RETURN_MES  IN VARCHAR2,
                                        P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                        P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                        P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_APPLY_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   -- UPDATE_PREPAY_APPLY_STATUS 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写发票核销处理中间表状态，INTERFACE_ID=' || P_INTERFACE_ID ||
              '，状态=' || P_RETURN_STA || '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_APPLY',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS');

      UPDATE CUX_ERP_PREPAY_NUM_APPLY A
         SET A.INT_STATUS       = P_RETURN_STA,
             A.INT_MES          = SUBSTRB(P_RETURN_MES, 1, 1000),
             A.INT_CODE         = P_RETURN_CODE,
             A.REQUEST_ID       = L_REQUEST_ID,
             A.LAST_UPDATE_DATE = SYSDATE,
             A.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
             A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID,
             A.PREPAY_NUM       = NVL(P_PREPAY_NUM, A.PREPAY_NUM)
       WHERE A.INTERFACE_ID = P_INTERFACE_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (A.OBJECT_VERSION_NUMBER = 2 AND A.REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票核销状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，INTERFACE_ID=' || P_INTERFACE_ID, P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '发票核销状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INTERFACE_ID=' ||
                 P_INTERFACE_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_PREPAY_APPLY_STATUS',
                       P_REASON => '预付款核销状态回写');
      END IF;
   END UPDATE_PREPAY_APPLY_STATUS;

   PROCEDURE GET_PREPAY_REMAIN(RETCODE      OUT NUMBER,
                               ERRBUF       OUT VARCHAR2,
                               P_INVOICE_ID IN NUMBER,
                               P_TYPE       IN VARCHAR2,
                               P_REMAIN     OUT NUMBER) IS
   -- GET_PREPAY_REMAIN 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := 3;
      ERRBUF  := 'false';

      -- P_TYPE=PRE 时计算预付款发票剩余可核销金额：发票金额减已核销金额。
      IF P_TYPE = 'PRE' THEN
         SELECT NVL(SUM(NVL(T.INVOICE_AMOUNT, 0) - NVL(T.APPLY_AMOUNT, 0)), 0)
           INTO P_REMAIN
           FROM (SELECT T1_AI.INVOICE_ID,
                        T1_AI.INVOICE_NUM,
                        T1_AI.INVOICE_AMOUNT,
                        0 APPLY_AMOUNT,
                        T1_AI.VENDOR_ID,
                        T1_AI.INVOICE_DATE
                   FROM (SELECT AIA.INVOICE_ID
                           FROM AP.AP_INVOICES_ALL AIA
                          WHERE AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                            AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                                    AIA.INVOICE_AMOUNT,
                                                                    AIA.PAYMENT_STATUS_FLAG,
                                                                    AIA.INVOICE_TYPE_LOOKUP_CODE) IN
                                ('UNAPPROVED', 'AVAILABLE')
                            AND AIA.INVOICE_ID = P_INVOICE_ID
                         MINUS
                         SELECT DISTINCT AID2.INVOICE_ID
                           FROM AP.AP_INVOICES_ALL              AI,
                                AP.AP_INVOICE_DISTRIBUTIONS_ALL AID,
                                AP.AP_INVOICES_ALL              AI2,
                                AP.AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                                APPS.AP_TAX_CODES               ATC
                          WHERE AI.INVOICE_ID = AID.INVOICE_ID
                            AND AID.AMOUNT < 0
                            AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
                            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
                            AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
                            AND AID2.TAX_CODE_ID = ATC.TAX_ID(+)
                            AND AID2.INVOICE_ID = AI2.INVOICE_ID
                            AND ABS(AID.AMOUNT) <> AI2.INVOICE_AMOUNT
                            AND AI2.INVOICE_ID = P_INVOICE_ID) T1,
                        AP.AP_INVOICES_ALL T1_AI
                  WHERE T1.INVOICE_ID = T1_AI.INVOICE_ID
                 UNION ALL
            -- 预付款未完全核销时合并已核销分配金额，用于计算剩余可核销余额。
                 SELECT AID2.INVOICE_ID,
                        MAX(AI2.INVOICE_NUM),
                        MAX(AI2.INVOICE_AMOUNT),
                        ABS(SUM(AID.AMOUNT)),
                        MAX(AI2.VENDOR_ID) VENDOR_ID,
                        MAX(AI2.INVOICE_DATE) INVOICE_DATE
                   FROM AP.AP_INVOICES_ALL              AI,
                        AP.AP_INVOICE_DISTRIBUTIONS_ALL AID,
                        AP.AP_INVOICES_ALL              AI2,
                        AP.AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                        APPS.AP_TAX_CODES               ATC
                  WHERE AI.INVOICE_ID = AID.INVOICE_ID
                    AND AID.AMOUNT < 0
                    AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
                    AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
                    AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
                    AND AID2.TAX_CODE_ID = ATC.TAX_ID(+)
                    AND AID2.INVOICE_ID = AI2.INVOICE_ID
                    AND AI2.INVOICE_ID = P_INVOICE_ID
                  GROUP BY AID2.INVOICE_ID
                 HAVING ABS(SUM(AID.AMOUNT)) <> MAX(AI2.INVOICE_AMOUNT)) T;

         -- 2026-08-19 抵充货款额度扣减：已做抵充货款虚拟支付的预付发票，
         --   其额度已被抵充占用，对外可核销余额按 0 返回，避免额度被重复使用。
         DECLARE
            L_DEDPAY_VP_AMT NUMBER := 0;
         BEGIN
            SELECT NVL(SUM(AIP.AMOUNT), 0)
              INTO L_DEDPAY_VP_AMT
              FROM AP.AP_INVOICE_PAYMENTS_ALL AIP,
                   AP.AP_CHECKS_ALL           AC
             WHERE AIP.INVOICE_ID = P_INVOICE_ID
               AND AC.CHECK_ID = AIP.CHECK_ID
               AND AC.ATTRIBUTE_CATEGORY = 'CUX_HEC_DEDPAY_VIRTUAL_PAYMENT'
               AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED';

            IF L_DEDPAY_VP_AMT > 0 THEN
               P_REMAIN := GREATEST(NVL(P_REMAIN, 0) - L_DEDPAY_VP_AMT, 0);
            END IF;
         END;
      -- P_TYPE=STA 时计算标准发票可核销余额：分配金额减已付款金额。
      ELSIF P_TYPE = 'STA' THEN
         SELECT NVL(SUM(NVL(T.AMOUNT, 0)), 0)
           INTO P_REMAIN
           FROM (SELECT SUM(AIDA.AMOUNT) AMOUNT
                   FROM AP.AP_INVOICES_ALL AIA,
                        AP.AP_INVOICE_DISTRIBUTIONS_ALL AIDA
                  WHERE AIA.INVOICE_ID = AIDA.INVOICE_ID
                    AND AIA.INVOICE_ID = P_INVOICE_ID
                 UNION ALL
                 SELECT SUM(NVL(APA.AMOUNT, 0) * -1) AMOUNT
                   FROM AP.AP_CHECKS_ALL ACA,
                        AP.AP_INVOICE_PAYMENTS_ALL APA
                  WHERE ACA.CHECK_ID = APA.CHECK_ID
                    AND APA.INVOICE_ID = P_INVOICE_ID) T;
      END IF;

      -- 余额计算成功时返回 RETCODE=1/ERRBUF=ok，调用方据此判断是否继续核销。
      RETCODE := 1;
      ERRBUF  := 'ok';
   -- GET_PREPAY_REMAIN 异常时返回 0 余额和失败状态，避免调用方误按可核销继续处理。
   EXCEPTION
      WHEN OTHERS THEN
         P_REMAIN := 0;
         RETCODE  := 3;
         ERRBUF   := '获取预付发票余额异常.' || SQLERRM;
   END GET_PREPAY_REMAIN;

   /*===============================================================
     Program Name:   APPLY_PREPAY_BY_LINES
     Author      :   echizen_hua
     Created     :   2026-11-27
     Purpose     :   按预付款可用 ITEM 行逐行核销标准发票并校验实际落库总额
     Parameters  :
                  in     P_ORG_ID               -- 业务实体 ID (ORG_ID)
                  in     P_INVOICE_ID           -- 标准发票 ID
                  in     P_PREPAY_INVOICE_ID    -- 预付款发票 ID
                  in     P_PREPAY_NUM           -- 预付款发票号
                  in     P_VENDOR_ID            -- 供应商 ID
                  in     P_APPLY_AMOUNT         -- 本次目标核销金额
                  in     P_PREPAY_GL_DATE       -- 核销 GL 日期
                  in     P_PREPAY_PERIOD_NAME   -- 核销 AP 会计期间（需与 GL 日期匹配）
                  in     P_USER_ID              -- 操作用户 ID
                  in     P_LAST_UPDATE_LOGIN    -- 登录会话 ID
                  in     P_CALLING_SEQUENCE     -- 调用链标识
                  out    X_APPLIED_AMOUNT       -- 实际落库核销金额增量
                  out    X_ERROR_MESSAGE        -- 失败原因说明
     Return      :   BOOLEAN（TRUE=全额核销成功且落库总额校验通过；FALSE=核销失败或金额不足，需调用方回滚）
     Description :   替代存在 Oracle Bug 14112307 提前退出缺陷的 AP_PREPAY_PKG.APPLY_PREPAY_FR_PREPAY，
                     按预付款发票可用 ITEM 行顺序循环调用 AP_PREPAY_PKG.APPLY_PREPAY_LINE，
                     并在核销前后比对 AP_INVOICE_LINES_ALL 实核增量，确保不出现部分核销误报成功。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-11-27   echizen_hua       Creation
   ===============================================================*/
   FUNCTION APPLY_PREPAY_BY_LINES(P_ORG_ID             IN NUMBER,
                                  P_INVOICE_ID         IN NUMBER,
                                  P_PREPAY_INVOICE_ID  IN NUMBER,
                                  P_PREPAY_NUM         IN VARCHAR2,
                                  P_VENDOR_ID          IN NUMBER,
                                  P_APPLY_AMOUNT       IN NUMBER,
                                  P_PREPAY_GL_DATE     IN DATE,
                                  P_PREPAY_PERIOD_NAME IN VARCHAR2,
                                  P_USER_ID            IN NUMBER DEFAULT -1,
                                  P_LAST_UPDATE_LOGIN  IN NUMBER DEFAULT -1,
                                  P_CALLING_SEQUENCE   IN VARCHAR2 DEFAULT NULL,
                                  X_APPLIED_AMOUNT     OUT NOCOPY NUMBER,
                                  X_ERROR_MESSAGE      OUT NOCOPY VARCHAR2)
      RETURN BOOLEAN IS
      L_API_NAME                 CONSTANT VARCHAR2(30) := 'APPLY_PREPAY_BY_LINES';
      L_PAYMENT_STATUS_FLAG      AP_INVOICES_ALL.PAYMENT_STATUS_FLAG%TYPE;
      L_EARLIEST_SETTLEMENT_DATE AP_INVOICES_ALL.EARLIEST_SETTLEMENT_DATE%TYPE;
      L_APPLIED_BEFORE           NUMBER := 0;
      L_APPLIED_AFTER            NUMBER := 0;
      L_REMAIN_TO_APPLY          NUMBER := 0;
      L_LOOP_APPLIED_AMT         NUMBER := 0;
      L_LINE_APPLY_AMT           NUMBER := 0;
      L_APPLIED_LINE_CNT         NUMBER := 0;
      L_PREPAY_DIST_INFO         AP_PREPAY_PKG.PREPAY_DIST_TAB_TYPE;
      L_LINE_RESULT              BOOLEAN;
      L_LINE_ERR_MSG             VARCHAR2(4000);
      L_CALLING_SEQ              VARCHAR2(2000);

      -- 按行号顺序枚举预付款发票所有未废弃且尚有剩余可核销额度的 ITEM 行。
      CURSOR CUR_PREPAY_LINES IS
         SELECT AIL.LINE_NUMBER,
                AP_PREPAY_UTILS_PKG.GET_LINE_PREPAY_AMT_REMAINING(AIL.INVOICE_ID,
                                                                  AIL.LINE_NUMBER) AS LINE_REMAINING
           FROM AP_INVOICE_LINES_ALL AIL
          WHERE AIL.INVOICE_ID = P_PREPAY_INVOICE_ID
            AND AIL.LINE_TYPE_LOOKUP_CODE = 'ITEM'
            AND NVL(AIL.DISCARDED_FLAG, 'N') <> 'Y'
            AND AP_PREPAY_UTILS_PKG.GET_LINE_PREPAY_AMT_REMAINING(AIL.INVOICE_ID,
                                                                  AIL.LINE_NUMBER) > 0
          ORDER BY AIL.LINE_NUMBER;
   BEGIN
      -- 1.1 初始化出参并校验核心入参合法性，同时记录入口日志便于追溯。
      X_APPLIED_AMOUNT := 0;
      X_ERROR_MESSAGE  := NULL;
      L_CALLING_SEQ    := 'APPLY_PREPAY_BY_LINES<-' || NVL(P_CALLING_SEQUENCE, G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始按预付款可用行逐行核销，INVOICE_ID=' ||
                                                    NVL(TO_CHAR(P_INVOICE_ID), 'NULL') ||
                                                    '，PREPAY_INVOICE_ID=' ||
                                                    NVL(TO_CHAR(P_PREPAY_INVOICE_ID), 'NULL') ||
                                                    '，PREPAY_NUM=' || NVL(P_PREPAY_NUM, 'NULL') ||
                                                    '，APPLY_AMOUNT=' ||
                                                    NVL(TO_CHAR(P_APPLY_AMOUNT), 'NULL') ||
                                                    '，GL_DATE=' ||
                                                    NVL(TO_CHAR(P_PREPAY_GL_DATE, 'YYYY-MM-DD'), 'NULL') ||
                                                    '，PERIOD_NAME=' || NVL(P_PREPAY_PERIOD_NAME, 'NULL'),
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);

      IF P_ORG_ID IS NULL OR P_INVOICE_ID IS NULL OR P_PREPAY_INVOICE_ID IS NULL OR
         P_VENDOR_ID IS NULL OR P_PREPAY_GL_DATE IS NULL OR
         P_PREPAY_PERIOD_NAME IS NULL OR NVL(P_APPLY_AMOUNT, 0) <= 0 THEN
         X_ERROR_MESSAGE := '核销入参不完整或目标金额无效，PREPAY_NUM=' || NVL(P_PREPAY_NUM, 'NULL') ||
                            '，APPLY_AMOUNT=' || NVL(TO_CHAR(P_APPLY_AMOUNT), 'NULL');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN FALSE;
      END IF;

      -- 1.2 继承 AP_PREPAY_PKG.APPLY_PREPAY_FR_PREPAY 头级可核销门禁：必须已全额付款且已到最早结算日。
      BEGIN
         SELECT AIA.PAYMENT_STATUS_FLAG,
                AIA.EARLIEST_SETTLEMENT_DATE
           INTO L_PAYMENT_STATUS_FLAG,
                L_EARLIEST_SETTLEMENT_DATE
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.INVOICE_ID = P_PREPAY_INVOICE_ID
            AND AIA.ORG_ID = P_ORG_ID
            AND AIA.VENDOR_ID = P_VENDOR_ID
            AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT';
      EXCEPTION
         WHEN OTHERS THEN
            X_ERROR_MESSAGE := SUBSTRB('预付款头可核销门禁查询失败，PREPAY_INVOICE_ID=' ||
                                       P_PREPAY_INVOICE_ID || '，错误=' || SQLERRM,
                                       1,
                                       1000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE,
                                                 P_MODULE => L_API_NAME,
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            RETURN FALSE;
      END;

      IF NVL(L_PAYMENT_STATUS_FLAG, 'N') <> 'Y' OR
         NVL(L_EARLIEST_SETTLEMENT_DATE, SYSDATE + 1) > SYSDATE THEN
         X_ERROR_MESSAGE := SUBSTRB('预付款未达到可核销条件，PREPAY_NUM=' || NVL(P_PREPAY_NUM, 'NULL') ||
                                    '，PAYMENT_STATUS_FLAG=' || NVL(L_PAYMENT_STATUS_FLAG, 'NULL') ||
                                    '，EARLIEST_SETTLEMENT_DATE=' ||
                                    NVL(TO_CHAR(L_EARLIEST_SETTLEMENT_DATE, 'YYYY-MM-DD'), 'NULL'),
                                    1,
                                    1000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN FALSE;
      END IF;

      -- 1.3 记录核销前标准发票上已核该预付款的累计金额，用于核销后计算真实落库增量。
      SELECT NVL(ABS(SUM(AIL.AMOUNT)), 0)
        INTO L_APPLIED_BEFORE
        FROM AP_INVOICE_LINES_ALL AIL
       WHERE AIL.INVOICE_ID = P_INVOICE_ID
         AND AIL.PREPAY_INVOICE_ID = P_PREPAY_INVOICE_ID
         AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
         AND NVL(AIL.DISCARDED_FLAG, 'N') <> 'Y';

      -- 1.4 顺序遍历预付款可用 ITEM 行并调用单行标准 API AP_PREPAY_PKG.APPLY_PREPAY_LINE，
      --     严格按剩余未核金额 L_REMAIN_TO_APPLY > 0 控制循环，彻底避开 Bug 14112307 错误退出条件。
      L_REMAIN_TO_APPLY := P_APPLY_AMOUNT;

      FOR R_LINE IN CUR_PREPAY_LINES LOOP
         EXIT WHEN L_REMAIN_TO_APPLY <= 0;

         L_LINE_APPLY_AMT := LEAST(R_LINE.LINE_REMAINING, L_REMAIN_TO_APPLY);
         L_PREPAY_DIST_INFO.DELETE;
         L_LINE_ERR_MSG   := NULL;

         L_LINE_RESULT := AP_PREPAY_PKG.APPLY_PREPAY_LINE(P_PREPAY_INVOICE_ID   => P_PREPAY_INVOICE_ID,
                                                          P_PREPAY_LINE_NUM     => R_LINE.LINE_NUMBER,
                                                          P_PREPAY_DIST_INFO    => L_PREPAY_DIST_INFO,
                                                          P_PRORATE_FLAG        => 'Y',
                                                          P_INVOICE_ID          => P_INVOICE_ID,
                                                          P_INVOICE_LINE_NUMBER => NULL,
                                                          P_APPLY_AMOUNT        => L_LINE_APPLY_AMT,
                                                          P_GL_DATE             => P_PREPAY_GL_DATE,
                                                          P_PERIOD_NAME         => P_PREPAY_PERIOD_NAME,
                                                          P_PREPAY_INCLUDED     => 'N',
                                                          P_USER_ID             => NVL(P_USER_ID, -1),
                                                          P_LAST_UPDATE_LOGIN   => NVL(P_LAST_UPDATE_LOGIN, -1),
                                                          P_CALLING_SEQUENCE    => L_CALLING_SEQ,
                                                          P_CALLING_MODE        => 'PREPAYMENT APPLICATION',
                                                          P_ERROR_MESSAGE       => L_LINE_ERR_MSG);

         IF NOT NVL(L_LINE_RESULT, FALSE) THEN
            X_ERROR_MESSAGE := SUBSTRB('核销预付款第' || R_LINE.LINE_NUMBER || '行失败：' ||
                                       NVL(L_LINE_ERR_MSG, 'AP_PREPAY_PKG.APPLY_PREPAY_LINE返回FALSE'),
                                       1,
                                       1000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE,
                                                 P_MODULE => L_API_NAME,
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            RETURN FALSE;
         END IF;

         L_REMAIN_TO_APPLY  := L_REMAIN_TO_APPLY - L_LINE_APPLY_AMT;
         L_LOOP_APPLIED_AMT := L_LOOP_APPLIED_AMT + L_LINE_APPLY_AMT;
         L_APPLIED_LINE_CNT := L_APPLIED_LINE_CNT + 1;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '单行预付核销完成，PREPAY_NUM=' || P_PREPAY_NUM ||
                                                       '，PREPAY_LINE_NUM=' || R_LINE.LINE_NUMBER ||
                                                       '，LINE_REMAINING=' || R_LINE.LINE_REMAINING ||
                                                       '，APPLIED_AMT=' || L_LINE_APPLY_AMT ||
                                                       '，REMAIN_TO_APPLY=' || L_REMAIN_TO_APPLY,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 1.5 双重总额强校验：必须覆盖全部目标金额且实际 AP 落库 PREPAY 增量与之相等，防止部分核销误报成功。
      IF L_APPLIED_LINE_CNT = 0 OR ABS(L_REMAIN_TO_APPLY) >= 0.01 THEN
         X_ERROR_MESSAGE := SUBSTRB('预付款可用行总额不足以完成本次核销，目标金额=' ||
                                    TO_CHAR(P_APPLY_AMOUNT) || '，循环已核金额=' ||
                                    TO_CHAR(L_LOOP_APPLIED_AMT) || '，剩余未核金额=' ||
                                    TO_CHAR(L_REMAIN_TO_APPLY) || '，处理行数=' ||
                                    TO_CHAR(L_APPLIED_LINE_CNT),
                                    1,
                                    1000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN FALSE;
      END IF;

      SELECT NVL(ABS(SUM(AIL.AMOUNT)), 0)
        INTO L_APPLIED_AFTER
        FROM AP_INVOICE_LINES_ALL AIL
       WHERE AIL.INVOICE_ID = P_INVOICE_ID
         AND AIL.PREPAY_INVOICE_ID = P_PREPAY_INVOICE_ID
         AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
         AND NVL(AIL.DISCARDED_FLAG, 'N') <> 'Y';

      X_APPLIED_AMOUNT := L_APPLIED_AFTER - L_APPLIED_BEFORE;

      IF ABS(X_APPLIED_AMOUNT - P_APPLY_AMOUNT) >= 0.01 THEN
         X_ERROR_MESSAGE := SUBSTRB('实际落库核销金额与目标金额不一致，目标金额=' ||
                                    TO_CHAR(P_APPLY_AMOUNT) || '，AP实核增量=' ||
                                    TO_CHAR(X_APPLIED_AMOUNT) || '，核销前=' ||
                                    TO_CHAR(L_APPLIED_BEFORE) || '，核销后=' ||
                                    TO_CHAR(L_APPLIED_AFTER),
                                    1,
                                    1000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN FALSE;
      END IF;

      -- 1.6 全部行核销及落库总额校验通过，记录汇总日志并返回 TRUE。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '逐行预付款核销及总额校验通过，INVOICE_ID=' ||
                                                    P_INVOICE_ID || '，PREPAY_NUM=' || P_PREPAY_NUM ||
                                                    '，处理行数=' || L_APPLIED_LINE_CNT ||
                                                    '，AP实核增量=' || X_APPLIED_AMOUNT,
                                           P_MODULE => L_API_NAME,
                                           P_PACKAGE_NAME => G_PKG_NAME);
      RETURN TRUE;
   EXCEPTION
      WHEN OTHERS THEN
         X_ERROR_MESSAGE := SUBSTRB('逐行核销预付款异常：' || SQLCODE || ' ' || SQLERRM, 1, 1000);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_ERROR_MESSAGE || '，Backtrace=' ||
                                                       DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                                              P_MODULE => L_API_NAME,
                                              P_PACKAGE_NAME => G_PKG_NAME);
         RETURN FALSE;
   END APPLY_PREPAY_BY_LINES;

   /*===============================================================
     Program Name:   PROCESS_ONE_PREPAY_APPLY
     Author      :   echizen_hua
     Created     :   2026-05-07
     Purpose     :   处理单张标准发票下的 HEC 预付款核销关系并重验发票
     Parameters  :
                  out    RETCODE             -- 返回状态码（0成功，2存在失败）
                  out    ERRBUF              -- 返回说明信息
                  in     P_ORG_ID            -- 业务实体 ID (ORG_ID)
                  in     P_INVOICE_NUM       -- 标准发票号 (APPLY_NUM)
                  in     P_LOCK_REQUEST_ID   -- 锁定请求号（空则按可处理状态直接筛选）
     Return      :   无
     Description :   逐笔校验供应商、预付状态/抵充互斥、打开 AP 期间、标准发票余额及预付可用余额，
                     通过 APPLY_PREPAY_BY_LINES 逐行核销后调用 AP_APPROVAL_PKG.APPROVE 验证发票。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-07   echizen_hua       Creation
     V1.1      2026-07-16   echizen_hua       支持外部传入 P_LOCK_REQUEST_ID 并阻断 0 行锁定误成功
     V1.2      2026-11-27   echizen_hua       改用 APPLY_PREPAY_BY_LINES 避开 Bug 14112307，核销期间改取 APPLY_DATE 对应打开 AP 期间
   ===============================================================*/
   PROCEDURE PROCESS_ONE_PREPAY_APPLY(RETCODE       OUT VARCHAR2,
                                      ERRBUF        OUT VARCHAR2,
                                      P_ORG_ID      IN NUMBER,
                                      P_INVOICE_NUM IN VARCHAR2,
                                      P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      V_ERROR_MSG             VARCHAR2(1000);
      V_ERROR_CODE            VARCHAR2(50);
      V_RETCODE               VARCHAR2(100);
      V_SET_OF_BOOKS_ID       NUMBER;
      V_PREPAY_INVOICE_ID     NUMBER;
      V_VENDORS_COUNT         NUMBER;
      V_PREPAY_INVOICE_NUM    VARCHAR2(100);
      V_ERR                   NUMBER;
      V_BUF                   VARCHAR2(2000);
      V_PREPAY_REMAIN         NUMBER;
      V_INVOICE_ID            NUMBER;
      V_INVOICE_AMOUNT        NUMBER;
      V_REMAIN                NUMBER;
      V_RETURN_RESULT         BOOLEAN;
      V_PREPAY_PERIOD_NAME    VARCHAR2(30);
      V_APPLIED_AMOUNT        NUMBER := 0;
      V_API_ERROR_MSG         VARCHAR2(1000);
      V_EMPLOYEE_NO           VARCHAR2(30);
      V_VENDOR_ID             NUMBER;
      V_VENDOR_SITE_ID        NUMBER;
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      L_HOLDS_COUNT           NUMBER := 0;
      L_APPROVAL_STATUS       VARCHAR2(50);
      L_FUNDS_RETURN_CODE     VARCHAR2(50);
      L_APPLY_ERROR_CNT       NUMBER := 0;
      L_HIT_CNT               NUMBER := 0;
      ERROR1_EXP EXCEPTION;

      -- 主游标读取当前标准发票号下的核销关系；带锁调用时只处理本请求 REQUEST_ID 锁定的数据。
      CURSOR INVOICE_SELECT IS
         SELECT CPA.INTERFACE_ID,
                CPA.PROXY_USER,
                P_ORG_ID ORG_ID,
                CPA.APPLY_DATE,
                CPA.VENDOR_ID,
                CPA.PREPAY_NUM,
                CPA.AMOUNT,
                CPA.CURRENCY_CODE,
                CPA.APPLY_NUM,
                CPA.INT_STATUS,
                CPA.INT_MES,
                CPA.INT_CODE,
                CPA.EMS_CHECK_ID,
                CPA.EMS_CHECK_NUM,
                CPA.EMS_INVOICE_ID,
                CPA.EMS_INVOICE_NUM,
                CPA.VENDOR_SITE_ID,
                CPA.CHECK_REQUEST_ID,
                CPA.CHECK_REQUEST_NUMBER
           FROM CUX_ERP_PREPAY_NUM_APPLY CPA
         WHERE ((CPA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         WHERE HOU.SHORT_CODE = CPA.ORG_ID
                           AND HOU.ORGANIZATION_ID = P_ORG_ID))
             OR (NVL(CPA.PROXY_USER, '#NULL#') NOT IN
                (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                CPA.ORG_ID = P_ORG_ID))
            AND CPA.APPLY_NUM = P_INVOICE_NUM
            AND ((P_LOCK_REQUEST_ID IS NOT NULL AND
                 CPA.OBJECT_VERSION_NUMBER = 2 AND
                 CPA.REQUEST_ID = P_LOCK_REQUEST_ID)
              OR (P_LOCK_REQUEST_ID IS NULL AND
                 CPA.INT_STATUS IN
                 (G_STATUS_NEW,
                  G_STATUS_ERROR,
                  'UNPROCESS',
                  'VALIDATE_FAILED',
                  'FAILED') AND
                 NVL(CPA.OBJECT_VERSION_NUMBER, 1) <> 2));
   -- PROCESS_ONE_PREPAY_APPLY 进入主处理逻辑，初始化返回值后按业务步骤执行。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      FOR R_INVOICE IN INVOICE_SELECT LOOP
         -- PROCESS_ONE_PREPAY_APPLY 进入主处理逻辑，初始化返回值后按业务步骤执行。
         L_HIT_CNT := L_HIT_CNT + 1;
         BEGIN
            L_VENDOR_ID      := R_INVOICE.VENDOR_ID;
            L_VENDOR_SITE_ID := R_INVOICE.VENDOR_SITE_ID;
            V_RETCODE        := G_STATUS_NEW;
            V_ERROR_MSG      := '准备核销预付款发票:' || R_INVOICE.APPLY_NUM;
            -- 执行当前业务步骤，后续根据返回结果继续处理。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

            -- V1.1 2026-05-07 echizen_hua: 公开入口已通过 OBJECT_VERSION_NUMBER/REQUEST_ID 完成锁单；
            -- 单行处理保留原业务校验和 AP 标准核销 API 调用，不再用 INT_STATUS=PROCESSING 承担并发锁职责。

            -- 1. 员工报销来源如果核销中间表未带供应商，需反查原 HEC 发票员工编号并转换为 EBS 员工供应商。
            IF R_INVOICE.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE) AND L_VENDOR_ID IS NULL THEN
               BEGIN
                  SELECT RIH.VENDOR_NUM
                    INTO V_EMPLOYEE_NO
                    FROM CUX_REIMB_INVOICE_H RIH
                   WHERE RIH.INVOICE_NUM = R_INVOICE.APPLY_NUM
                     AND RIH.SOURCE = G_DOC_SOURCE
                     AND ROWNUM = 1;
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '1000';
                     V_ERROR_MSG  := '获取发票员工编号失败！';
                     RAISE ERROR1_EXP;
               END;

               CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_VENDOR_INFO(X_VENDOR_ID      => V_VENDOR_ID,
                               X_VENDOR_SITE_ID => V_VENDOR_SITE_ID,
                               P_EMPLOYEE_NO    => V_EMPLOYEE_NO,
                               P_ORG_ID         => P_ORG_ID);

               IF V_VENDOR_ID IS NOT NULL THEN
                  L_VENDOR_ID      := V_VENDOR_ID;
                  L_VENDOR_SITE_ID := V_VENDOR_SITE_ID;
               ELSE
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1000';
                  V_ERROR_MSG  := '获取员工供应商失败！';
                  RAISE ERROR1_EXP;
               END IF;
            END IF;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT HOU.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1001';
                  V_ERROR_MSG  := '获取ERP帐套信息错误.';
                  RAISE ERROR1_EXP;
            END;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT COUNT(1)
                 INTO V_VENDORS_COUNT
                 FROM PO_VENDORS PV,
                      PO_VENDOR_SITES_ALL PVS
                WHERE PV.VENDOR_ID = PVS.VENDOR_ID
                  AND NVL(PV.END_DATE_ACTIVE, SYSDATE + 1) > SYSDATE
                  AND NVL(PVS.INACTIVE_DATE, SYSDATE + 1) > SYSDATE
                  AND PV.VENDOR_ID = L_VENDOR_ID
                  AND PVS.VENDOR_SITE_ID = L_VENDOR_SITE_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1002';
                  V_ERROR_MSG  := 'ERP供应商ID无效.';
                  RAISE ERROR1_EXP;
            END;

            V_PREPAY_INVOICE_NUM := R_INVOICE.EMS_CHECK_NUM;

            -- 2. 校验预付款发票必须存在、已付款且状态允许核销，避免调用 AP 核销 API 时才失败。
            BEGIN
               SELECT AIA.INVOICE_ID
                 INTO V_PREPAY_INVOICE_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = V_PREPAY_INVOICE_NUM
                  AND AIA.ORG_ID = R_INVOICE.ORG_ID
                  AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                  AND AIA.INVOICE_AMOUNT = AIA.AMOUNT_PAID
                  AND AIA.INVOICE_CURRENCY_CODE = R_INVOICE.CURRENCY_CODE
                  AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                          AIA.INVOICE_AMOUNT,
                                                          AIA.PAYMENT_STATUS_FLAG,
                                                          AIA.INVOICE_TYPE_LOOKUP_CODE) IN
                      ('APPROVED', 'AVAILABLE');
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1004';
                  V_ERROR_MSG  := '该供应商,该币种对应的预付款发票不存在ERP系统,或者未付款,或者未验证.';
                  RAISE ERROR1_EXP;
            END;

            -- 2.1 2026-08-19 抵充货款互斥闸门：已做抵充货款虚拟支付的预付发票禁止再核销。
            --     虚拟支付会使 INVOICE_AMOUNT = AMOUNT_PAID 成立，从而"解锁"上面的核销前置校验，
            --     若不拦截会造成同一笔预付额度既抵充货款又核销应付发票（重复使用）。
            --     判据用虚拟支付打标而非付款/核销状态，正常真实付款的预付发票不受影响。
            DECLARE
               L_DEDPAY_VP_CNT NUMBER := 0;
            BEGIN
               SELECT COUNT(1)
                 INTO L_DEDPAY_VP_CNT
                 FROM AP_INVOICE_PAYMENTS_ALL AIP,
                      AP_CHECKS_ALL           AC
                WHERE AIP.INVOICE_ID = V_PREPAY_INVOICE_ID
                  AND AC.CHECK_ID = AIP.CHECK_ID
                  AND AC.ATTRIBUTE_CATEGORY = 'CUX_HEC_DEDPAY_VIRTUAL_PAYMENT'
                  AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED';

               IF L_DEDPAY_VP_CNT > 0 THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1005';
                  V_ERROR_MSG  := '该预付款发票已做抵充货款虚拟支付(' || L_DEDPAY_VP_CNT ||
                                  '笔),额度已被抵充占用,不允许再核销,预付发票号=' ||
                                  V_PREPAY_INVOICE_NUM;
                  RAISE ERROR1_EXP;
               END IF;
            EXCEPTION
               WHEN ERROR1_EXP THEN
                  RAISE;
               -- 查询异常按 fail-closed 处理，宁可拒绝核销也不放过重复使用风险。
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1005';
                  V_ERROR_MSG  := '抵充货款互斥校验失败:' || SQLERRM ||
                                  ',预付发票号=' || V_PREPAY_INVOICE_NUM;
                  RAISE ERROR1_EXP;
            END;

            -- 2.2 校验 APPLY_DATE 所在 AP 期间已打开（排除调整期），并直接作为核销期间传给 AP API。
            -- V1.2 2026-11-27 echizen_hua: 不再覆盖为预付款发票原历史期间，避免跨月核销出现期间错配。
            BEGIN
               SELECT GPS.PERIOD_NAME
                 INTO V_PREPAY_PERIOD_NAME
                 FROM GL_PERIOD_STATUSES GPS,
                      FND_APPLICATION FA
                WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                  AND GPS.APPLICATION_ID = FA.APPLICATION_ID
                  AND GPS.CLOSING_STATUS = 'O'
                  AND NVL(GPS.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
                  AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
                  AND TRUNC(R_INVOICE.APPLY_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1006';
                  V_ERROR_MSG  := 'AP 会计期没有打开.';
                  RAISE ERROR1_EXP;
            END;

            -- 3. 校验标准发票存在并计算本次核销前的可核销余额。
            BEGIN
               SELECT A.INVOICE_ID,
                      A.INVOICE_AMOUNT
                 INTO V_INVOICE_ID,
                      V_INVOICE_AMOUNT
                 FROM AP_INVOICES_ALL A
                WHERE A.INVOICE_NUM = R_INVOICE.APPLY_NUM
                  AND A.VENDOR_ID = L_VENDOR_ID
                  AND A.VENDOR_SITE_ID = L_VENDOR_SITE_ID
                  AND A.INVOICE_CURRENCY_CODE = R_INVOICE.CURRENCY_CODE
                  AND A.ORG_ID = R_INVOICE.ORG_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1010';
                  V_ERROR_MSG  := '找不到费用发票对应的ERP发票，确保发票生成成功后再提交请求.';
                  RAISE ERROR1_EXP;
            END;

            -- PROCESS_ONE_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               SELECT V_INVOICE_AMOUNT - NVL(SUM(B.PREPAY_AMOUNT_APPLIED), 0)
                 INTO V_REMAIN
                 FROM AP_UNAPPLY_PREPAYS_V B
                WHERE B.INVOICE_ID = V_INVOICE_ID;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1037';
                  V_ERROR_MSG  := R_INVOICE.APPLY_NUM || '发票获取可核销金额出错.';
                  RAISE ERROR1_EXP;
            END;

            IF V_REMAIN < R_INVOICE.AMOUNT THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1036';
               V_ERROR_MSG  := R_INVOICE.APPLY_NUM || '发票可核销金额小于此次核销金额.';
               RAISE ERROR1_EXP;
            END IF;

            -- 3.2 V1.2 直接沿用步骤 2.2 取得的 APPLY_DATE 对应打开 AP 期间，仅记录日志不再读取预付历史期间覆盖。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '核销期间取 APPLY_DATE 对应打开 AP 期间，APPLY_NUM=' ||
                                                          R_INVOICE.APPLY_NUM ||
                                                          '，APPLY_DATE=' || TO_CHAR(R_INVOICE.APPLY_DATE, 'YYYY-MM-DD') ||
                                                          '，PERIOD_NAME=' || V_PREPAY_PERIOD_NAME,
                                                 P_MODULE => 'PROCESS_ONE_PREPAY_APPLY',
                                                 P_PACKAGE_NAME => G_PKG_NAME);

            -- 4. 预付款发票余额必须覆盖本次核销金额，避免部分核销后形成负余额或标准 API 回滚。
            GET_PREPAY_REMAIN(RETCODE      => V_ERR,
                              ERRBUF       => V_BUF,
                              P_INVOICE_ID => V_PREPAY_INVOICE_ID,
                              P_TYPE       => 'PRE',
                              P_REMAIN     => V_PREPAY_REMAIN);

            IF V_ERR = -1 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1007';
               V_ERROR_MSG  := '获取预付款发票未核销余额异常.';
               RAISE ERROR1_EXP;
            ELSIF V_ERR <> 1 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1007';
               V_ERROR_MSG  := NVL(V_BUF, '获取预付款发票未核销余额异常.');
               RAISE ERROR1_EXP;
            ELSIF V_PREPAY_REMAIN < R_INVOICE.AMOUNT THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1008';
               V_ERROR_MSG  := '预付发票未核销余额小于需要核销金额.';
               RAISE ERROR1_EXP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '数据合法性验证成功，开始核销！', P_PACKAGE_NAME => G_PKG_NAME);
            V_REMAIN := R_INVOICE.AMOUNT;

            -- 5. V1.2 通过 APPLY_PREPAY_BY_LINES 按可用预付行逐行核销并强校验实核总额，
            --    彻底避开 AP_PREPAY_PKG.APPLY_PREPAY_FR_PREPAY 的 Bug 14112307 提前退出缺陷。
            V_APPLIED_AMOUNT := 0;
            V_API_ERROR_MSG  := NULL;
            V_RETURN_RESULT := APPLY_PREPAY_BY_LINES(P_ORG_ID             => R_INVOICE.ORG_ID,
                                                     P_INVOICE_ID         => V_INVOICE_ID,
                                                     P_PREPAY_INVOICE_ID  => V_PREPAY_INVOICE_ID,
                                                     P_PREPAY_NUM         => V_PREPAY_INVOICE_NUM,
                                                     P_VENDOR_ID          => L_VENDOR_ID,
                                                     P_APPLY_AMOUNT       => V_REMAIN,
                                                     P_PREPAY_GL_DATE     => R_INVOICE.APPLY_DATE,
                                                     P_PREPAY_PERIOD_NAME => V_PREPAY_PERIOD_NAME,
                                                     P_USER_ID            => -1,
                                                     P_LAST_UPDATE_LOGIN  => -1,
                                                     P_CALLING_SEQUENCE   => 'PROCESS_ONE_PREPAY_APPLY',
                                                     X_APPLIED_AMOUNT     => V_APPLIED_AMOUNT,
                                                     X_ERROR_MESSAGE      => V_API_ERROR_MSG);

            IF NOT V_RETURN_RESULT THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1012';
               ERRBUF       := V_API_ERROR_MSG;
               V_ERROR_MSG  := SUBSTRB('标准发票' || R_INVOICE.APPLY_NUM || '与预付款发票' ||
                                       V_PREPAY_INVOICE_NUM || '核销失败' ||
                                       CASE
                                          WHEN V_API_ERROR_MSG IS NOT NULL THEN
                                           '：' || V_API_ERROR_MSG
                                          ELSE
                                           ''
                                       END,
                                       1,
                                       1000);
               RAISE ERROR1_EXP;
            ELSE
               -- 6. 核销关系创建成功后，按 APPLY_NUM 对应的标准发票再次执行 AP 发票验证。
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始验证核销后的标准发票，APPLY_NUM=' ||
                                                           R_INVOICE.APPLY_NUM,
                                                    P_PACKAGE_NAME => G_PKG_NAME);
               L_HOLDS_COUNT       := 0;
               L_APPROVAL_STATUS   := NULL;
               L_FUNDS_RETURN_CODE := NULL;
               AP_APPROVAL_PKG.APPROVE(P_RUN_OPTION         => NULL,
                                       P_INVOICE_BATCH_ID   => NULL,
                                       P_BEGIN_INVOICE_DATE => NULL,
                                       P_END_INVOICE_DATE   => NULL,
                                       P_VENDOR_ID          => NULL,
                                       P_PAY_GROUP          => NULL,
                                       P_INVOICE_ID         => V_INVOICE_ID,
                                       P_ENTERED_BY         => NULL,
                                       P_SET_OF_BOOKS_ID    => V_SET_OF_BOOKS_ID,
                                       P_TRACE_OPTION       => 'N',
                                       P_CONC_FLAG          => NULL,
                                       P_HOLDS_COUNT        => L_HOLDS_COUNT,
                                       P_APPROVAL_STATUS    => L_APPROVAL_STATUS,
                                       P_FUNDS_RETURN_CODE  => L_FUNDS_RETURN_CODE,
                                       P_CALLING_SEQUENCE   => NULL);

               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款核销后标准发票验证结果，APPLY_NUM=' ||
                       R_INVOICE.APPLY_NUM ||
                       '，INVOICE_ID=' || V_INVOICE_ID ||
                       '，APPROVAL_STATUS=' || L_APPROVAL_STATUS ||
                       '，HOLDS_COUNT=' || L_HOLDS_COUNT,
                       P_MODULE => 'PROCESS_ONE_PREPAY_APPLY',
                       P_PACKAGE_NAME => G_PKG_NAME);

               -- 6.1 AP 核销关系已生成即视为核销成功；标准发票验证失败只写入提示，不影响接口成功状态。
               V_RETCODE    := G_STATUS_COMPLETE;
               V_ERROR_CODE := '1038';
               IF L_HOLDS_COUNT = 0 AND L_APPROVAL_STATUS = 'APPROVED' THEN
                  V_ERROR_MSG := '标准发票' || R_INVOICE.APPLY_NUM || '与预付款发票' ||
                                 V_PREPAY_INVOICE_NUM || '核销成功，标准发票验证成功';
               ELSE
                  V_ERROR_MSG := '标准发票' || R_INVOICE.APPLY_NUM || '与预付款发票' ||
                                 V_PREPAY_INVOICE_NUM ||
                                 '核销成功；标准发票验证未通过，仅作提示，不影响核销成功状态，APPLY_NUM=' ||
                                 R_INVOICE.APPLY_NUM ||
                                 '，APPROVAL_STATUS=' || L_APPROVAL_STATUS ||
                                 '，HOLDS_COUNT=' || L_HOLDS_COUNT;
               END IF;

               UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => R_INVOICE.INTERFACE_ID,
                                          P_RETURN_STA  => V_RETCODE,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_PREPAY_NUM  => V_PREPAY_INVOICE_NUM,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
               -- 6.2 核销关系已成功创建，验证结果不再累计为核销失败。
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            END IF;
         EXCEPTION
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            WHEN ERROR1_EXP THEN
               L_APPLY_ERROR_CNT := L_APPLY_ERROR_CNT + 1;
               RETCODE           := '2';
               ROLLBACK;
               UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => R_INVOICE.INTERFACE_ID,
                                          P_RETURN_STA  => G_STATUS_ERROR,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            WHEN OTHERS THEN
               L_APPLY_ERROR_CNT := L_APPLY_ERROR_CNT + 1;
               RETCODE           := '2';
               V_ERROR_CODE := '1011';
               V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_PREPAY_APPLY',
                                                           P_BIZ_KEY    => 'APPLY_NUM=' || R_INVOICE.APPLY_NUM ||
                                                                           ',INTERFACE_ID=' || R_INVOICE.INTERFACE_ID,
                                                           P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                           P_EXTRA_MSG  => '接口程序处理出现异常'),
                                       1,
                                       1000);
               -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
               ROLLBACK;
               UPDATE_PREPAY_APPLY_STATUS(P_INTERFACE_ID => R_INVOICE.INTERFACE_ID,
                                          P_RETURN_STA  => G_STATUS_ERROR,
                                          P_RETURN_CODE => V_ERROR_CODE,
                                          P_RETURN_MES  => V_ERROR_MSG,
                                          P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                          P_DO_COMMIT => 'Y');
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END LOOP;

      -- 7. 带锁调用但未命中任何核销关系时显式返回错误，避免静默成功后仅释放锁。
      -- V1.1 2026-07-16 echizen_hua: 应付自动核销锁号不一致时曾出现锁定后 0 行处理。
      IF P_LOCK_REQUEST_ID IS NOT NULL AND L_HIT_CNT = 0 THEN
         RETCODE := '2';
         ERRBUF  := '带锁核销未命中任何核销关系，P_INVOICE_NUM=' || P_INVOICE_NUM ||
                    '，LOCK_REQUEST_ID=' || TO_CHAR(P_LOCK_REQUEST_ID) ||
                    '，请检查 FREEZE/PROCESS_ONE 是否共用同一锁请求号';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_ONE_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
      -- 8. 同一 APPLY_NUM 下可能包含多条核销关系；只要任一关系失败，整张标准发票返回错误。
      ELSIF L_APPLY_ERROR_CNT > 0 THEN
         RETCODE := '2';
      ELSE
         RETCODE := '0';
      END IF;
   END PROCESS_ONE_PREPAY_APPLY;

   PROCEDURE PROCESS_PREPAY_APPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                  RETCODE      OUT NOCOPY VARCHAR2,
                                  P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                  P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL) IS
      V_RETCODE        VARCHAR2(10);
      V_ERRBUF         VARCHAR2(1000);
      L_RUNNING_CNT    NUMBER;
      L_TOTAL_CNT      NUMBER := 0;
      L_ERROR_CNT      NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      L_LOCK_STATUS    VARCHAR2(1);
      L_LOCK_MSG       VARCHAR2(4000);
      L_LOCK_COUNT     NUMBER := 0;
      L_INIT_STATUS    VARCHAR2(1);
      L_INIT_MSG       VARCHAR2(4000);
      L_ERROR_MSG      VARCHAR2(1000);
      L_LAST_ORG_ID    NUMBER;
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE   NUMBER;

      -- 迁移原 PREPAY_APPLY_MAIN 的 APPLY_NUM 分组处理逻辑：
      -- 1. CUX_ERP_PREPAY_NUM_APPLY.ORG_ID 当前保存公司编码 SHORT_CODE；
      -- 2. 每个 APPLY_NUM 对应一张标准发票，可有一条或多条预付款核销关系；
      -- 3. 主游标只读取本请求已锁定的数据，避免范围请求与单张请求交叉重复核销。
      CURSOR C_APPLY_NUM IS
         SELECT CPA.APPLY_NUM,
                HOU.ORGANIZATION_ID ORG_ID,
                CPA.ORG_ID COMPANY_CODE
           FROM CUX_ERP_PREPAY_NUM_APPLY CPA,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CPA.ORG_ID
           AND (L_COMPANY_CODE IS NULL OR
               CPA.ORG_ID = L_COMPANY_CODE)
           AND (CPA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
           AND CPA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE)
           AND NVL(CPA.SOURCE, 'N_HEC') = 'N_HEC'
           AND CPA.OBJECT_VERSION_NUMBER = 2
           AND CPA.REQUEST_ID = L_LOCK_REQUEST_ID
          GROUP BY CPA.APPLY_NUM,
                   HOU.ORGANIZATION_ID,
                   CPA.ORG_ID
          ORDER BY CPA.ORG_ID,
                   CPA.APPLY_NUM;
   -- PROCESS_PREPAY_APPLY 主处理开始，先设置默认返回值并进入当前业务节点。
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
               ERRBUF  := '预付款核销处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款核销，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行；不同参数交叉范围由锁字段隔离。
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
         AND NVL(FCR.ARGUMENT2, '#NULL#') = NVL(TO_CHAR(P_APPLY_NUM), '#NULL#');

      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个预付款核销处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 先抢占当前请求可处理的核销记录，后续主游标只读取本请求 REQUEST_ID 锁定的数据。
      FREEZE_PREPAY_APPLY_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                               X_MSG_DATA      => L_LOCK_MSG,
                               X_LOCK_COUNT    => L_LOCK_COUNT,
                               P_COMPANY_CODE  => L_COMPANY_CODE,
                               P_APPLY_NUM     => P_APPLY_NUM,
                               P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => '预付款核销锁定失败，释放本请求锁定',
                                   P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 3. 逐张标准发票处理核销关系；单张失败不影响后续发票继续处理。
      FOR R_APPLY IN C_APPLY_NUM LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;
         V_RETCODE   := '0';

         -- 3.1 每张标准发票核销使用固定分隔日志，方便并发请求输出中区分单据明细。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张发票核销' ||
                                                       R_APPLY.APPLY_NUM ||
                                                       '开始处理====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'APPLY_NUM=' ||
                                                       R_APPLY.APPLY_NUM ||
                                                       '，COMPANY_CODE=' ||
                                                       TO_CHAR(R_APPLY.COMPANY_CODE) ||
                                                       '，ORG_ID=' ||
                                                       TO_CHAR(R_APPLY.ORG_ID),
                                              P_PACKAGE_NAME => G_PKG_NAME);

         -- 3.2 按当前单据公司编码初始化 AP 职责。跨公司批量时，同一 OU 连续记录避免重复初始化。
         IF L_LAST_ORG_ID IS NULL OR L_LAST_ORG_ID <> R_APPLY.ORG_ID THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_APPLY.ORG_ID,
                                 X_RETURN_STATUS => L_INIT_STATUS,
                                 X_MSG_DATA      => L_INIT_MSG);

            IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
               V_RETCODE   := '2';
               L_ERROR_MSG := '预付款核销职责初始化失败，APPLY_NUM=' ||
                              R_APPLY.APPLY_NUM ||
                              '，COMPANY_CODE=' || R_APPLY.COMPANY_CODE ||
                              '，ORG_ID=' || R_APPLY.ORG_ID ||
                              '，错误：' || L_INIT_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => L_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

               -- 职责初始化失败时，只回写当前请求已锁定的 APPLY_NUM 记录，便于修复后重跑。
               UPDATE CUX_ERP_PREPAY_NUM_APPLY A
                  SET A.INT_STATUS        = G_STATUS_ERROR,
                      A.INT_MES           = SUBSTRB(L_ERROR_MSG, 1, 1000),
                      A.INT_CODE          = 'INIT_RESP_ERROR',
                      A.REQUEST_ID        = L_LOCK_REQUEST_ID,
                      A.LAST_UPDATE_DATE  = SYSDATE,
                      A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                      A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                WHERE A.APPLY_NUM = R_APPLY.APPLY_NUM
                  AND A.ORG_ID = R_APPLY.COMPANY_CODE
                  AND A.OBJECT_VERSION_NUMBER = 2
                  AND A.REQUEST_ID = L_LOCK_REQUEST_ID;
               COMMIT;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                             '张发票核销' ||
                                                             R_APPLY.APPLY_NUM ||
                                                             '处理结束====================',
                                                    P_PACKAGE_NAME => G_PKG_NAME);
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                             NVL(V_RETCODE, '0'),
                                                    P_PACKAGE_NAME => G_PKG_NAME);
               CONTINUE;
            END IF;

            L_LAST_ORG_ID := R_APPLY.ORG_ID;
         END IF;

         -- 3.3 参考原 PREPAY_APPLY_P：单张核销逻辑内部完成校验、AP 核销 API 和状态回写。
         PROCESS_ONE_PREPAY_APPLY(RETCODE       => V_RETCODE,
                                  ERRBUF        => V_ERRBUF,
                                  P_ORG_ID      => R_APPLY.ORG_ID,
                                  P_INVOICE_NUM => R_APPLY.APPLY_NUM,
                                  P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

         IF NVL(V_RETCODE, '0') <> '0' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
         END IF;

         -- 3.4 每张标准发票核销结束时输出同款分隔日志，保留返回码便于快速定位失败单据。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张发票核销' ||
                                                       R_APPLY.APPLY_NUM ||
                                                       '处理结束====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                       NVL(V_RETCODE, '0'),
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 4. 无数据时输出请求条件，便于并发日志定位是过滤无结果还是数据已被其他请求锁定/处理。
      IF L_TOTAL_CNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '标准发票号：' || P_APPLY_NUM, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的预付款核销数据可供处理，锁定记录数=' ||
                 TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 5. 正常出口释放本请求剩余锁定。已 COMPLETE/ERROR 的业务结果不被释放方法覆盖。
      RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                P_RELEASE_MSG  => 'HEC 预付款核销流程结束，释放本请求锁定',
                                P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

      -- 6. 汇总请求结果：全部成功返回 0，部分失败返回 1，全部失败或流程级异常返回 2。
      IF L_ERROR_CNT > 0 AND L_ERROR_CNT < L_TOTAL_CNT THEN
         RETCODE := '1';
         ERRBUF  := 'HEC 预付款核销处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSIF L_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款核销处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 预付款核销处理完成，处理数=' || TO_CHAR(L_TOTAL_CNT);
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PREPAY_APPLY',
                                         P_BIZ_KEY    => 'APPLY_NUM=' || NVL(P_APPLY_NUM, 'ALL'),
                                         P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                         P_EXTRA_MSG  => 'HEC 预付款核销处理异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
         -- 7. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         BEGIN
            RELEASE_PREPAY_APPLY_LOCK(P_INTERFACE_ID => NULL,
                                      P_RELEASE_MSG  => 'HEC 预付款核销异常退出，释放本请求锁定',
                                      P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常出口释放预付款核销锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PREPAY_APPLY', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PREPAY_APPLY;

END CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG;
/
