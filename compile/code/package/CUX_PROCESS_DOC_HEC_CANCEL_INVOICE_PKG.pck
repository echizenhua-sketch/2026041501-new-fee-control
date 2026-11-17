CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   HEC 发票异步取消后台并发处理包。
   *                    负责扫描 CUX_CANCEL_INVOICE_INTERFACE 接口表数据，
   *                    完成业务校验、初始化 AP 职责并调用标准 AP_CANCEL_PKG 取消发票。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-09-01  liguanghua        Creation: 从实时取消架构升级为异步并发处理包
   *     V1.1     2026-11-02  liguanghua        兼容未生成AP标准发票的单据：查接口表并直接取消中间表待处理单据
   *     V1.2     2026-11-17  liguanghua        存在预付款核销记录时，先调用 CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.PROCESS_PREPAY_UNAPPLY 撤销核销
   *===============================================================*/

   /*===============================================================
   *    Program Name:   PROCESS_CANCEL_INVOICE
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   处理 HEC 发票取消接口表数据，调用 EBS 标准 API 取消发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，1警告，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_INVOICE_NUM                  发票号码，传入时只处理单张发票取消
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-09-01  liguanghua        Creation
   ===============================================================*/
   PROCEDURE PROCESS_CANCEL_INVOICE(ERRBUF            OUT NOCOPY VARCHAR2,
                                    RETCODE           OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE    IN VARCHAR2 DEFAULT NULL,
                                    P_INVOICE_NUM     IN VARCHAR2 DEFAULT NULL,
                                    P_AUTO_UNAPPLY    IN VARCHAR2 DEFAULT 'Y',
                                    P_EMPLOYEE_NUMBER IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   FREEZE_CANCEL_INVOICE_DATA
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   锁定 CUX_CANCEL_INVOICE_INTERFACE 接口数据，
   *                    设置 OBJECT_VERSION_NUMBER=2 和 REQUEST_ID 防止并发冲突
   *    Parameters :
                 in     P_COMPANY_CODE  公司编码
                 in     P_INVOICE_NUM   发票号码
                 in     P_ONLY_NEW      仅锁定 NEW 状态，默认 N
                 out    X_RETURN_STATUS 返回状态
                 out    X_MSG_DATA      返回消息
                 out    X_LOCK_COUNT    锁定记录数
   *    Return      :   无
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-09-01  liguanghua        Creation
   ================================================================*/
   PROCEDURE FREEZE_CANCEL_INVOICE_DATA(X_RETURN_STATUS   OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA        OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT      OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE    IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_NUM     IN VARCHAR2 DEFAULT NULL,
                                        P_ONLY_NEW        IN VARCHAR2 DEFAULT 'N',
                                        P_EMPLOYEE_NUMBER IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
   *    Program Name:   RELEASE_CANCEL_INVOICE_LOCK
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   释放发票取消接口表锁定，重置 OBJECT_VERSION_NUMBER=1
   ===============================================================*/
   PROCEDURE RELEASE_CANCEL_INVOICE_LOCK(P_INTERFACE_ID IN NUMBER,
                                         P_RELEASE_MSG  IN VARCHAR2);

   /*===============================================================
   *    Program Name:   UPDATE_CANCEL_INVOICE_STATUS
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   独立自治事务更新发票取消接口表处理终态及详细信息
   ===============================================================*/
   PROCEDURE UPDATE_CANCEL_INVOICE_STATUS(P_INTERFACE_ID   IN NUMBER,
                                          P_RETURN_STA     IN VARCHAR2,
                                          P_RETURN_MES     IN VARCHAR2,
                                          P_INVOICE_ID     IN NUMBER DEFAULT NULL,
                                          P_USER_ID        IN NUMBER DEFAULT NULL,
                                          P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                          P_DO_COMMIT      IN VARCHAR2 DEFAULT 'Y');

END CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   HEC 发票异步取消后台并发处理包体实现。
   *===============================================================*/

   G_PKG_NAME         CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG';
   G_REQUEST_ID       CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_STATUS_NEW       CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_NEW;
   G_STATUS_COMPLETE  CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_STATUS_ERROR     CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_ERROR;

   /*============================================================================
   Function  :  GET_CANCEL_INVOICE_LOCK_REQUEST_ID
   Purpose   :  生成当前请求的发票取消锁定请求 ID；并发请求中使用请求 ID，
                手工调试时使用负 SID，便于 REQUEST_ID 锁定链路追溯。
   ==============================================================================*/
   FUNCTION GET_CANCEL_INVOICE_LOCK_REQUEST_ID RETURN NUMBER IS
      L_REQUEST_ID NUMBER;
   BEGIN
      IF NVL(G_REQUEST_ID, -1) >= 0 THEN
         L_REQUEST_ID := G_REQUEST_ID;
      ELSE
         L_REQUEST_ID := -1 * TO_NUMBER(SYS_CONTEXT('USERENV', 'SID'));
      END IF;
      RETURN L_REQUEST_ID;
   END GET_CANCEL_INVOICE_LOCK_REQUEST_ID;

   /*===============================================================
   *    Program Name:   FREEZE_CANCEL_INVOICE_DATA
   *    Purpose     :   锁定符合条件的发票取消接口记录
   ================================================================*/
   PROCEDURE FREEZE_CANCEL_INVOICE_DATA(X_RETURN_STATUS   OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA        OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT      OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE    IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_NUM     IN VARCHAR2 DEFAULT NULL,
                                        P_ONLY_NEW        IN VARCHAR2 DEFAULT 'N',
                                        P_EMPLOYEE_NUMBER IN VARCHAR2 DEFAULT NULL) IS
      L_API_NAME        CONSTANT VARCHAR2(50) := 'FREEZE_CANCEL_INVOICE_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_CANCEL_INVOICE_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- 1. 游标定义：扫描 NEW 或 ERROR 待处理记录
      CURSOR CUR_LOCK_CANCEL IS
         SELECT CII.ROWID ROW_ID
           FROM CUX_CANCEL_INVOICE_INTERFACE CII
          WHERE (P_COMPANY_CODE IS NULL OR P_COMPANY_CODE = 'ALL' OR CII.COMPANY_CODE = P_COMPANY_CODE)
            AND (P_INVOICE_NUM IS NULL OR CII.INVOICE_NUMBER = P_INVOICE_NUM)
            AND (P_EMPLOYEE_NUMBER IS NULL OR P_INVOICE_NUM IS NOT NULL OR CII.EMPLOYEE_NUMBER = P_EMPLOYEE_NUMBER)
            AND ((NVL(P_ONLY_NEW, 'N') = 'Y' AND CII.INT_STATUS = G_STATUS_NEW)
                 OR (NVL(P_ONLY_NEW, 'N') = 'N' AND CII.INT_STATUS IN (G_STATUS_NEW, G_STATUS_ERROR)))
            AND NVL(CII.OBJECT_VERSION_NUMBER, 1) = 1
          ORDER BY CII.INTERFACE_ID;
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;
      X_LOCK_COUNT    := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         '开始锁定发票取消待处理数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
         '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
         '，P_EMPLOYEE_NUMBER=' || P_EMPLOYEE_NUMBER ||
         '，P_ONLY_NEW=' || P_ONLY_NEW ||
         '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID,
         L_API_NAME,
         G_PKG_NAME);

      -- 2. 批量锁定记录
      IF NOT CUR_LOCK_CANCEL%ISOPEN THEN
         OPEN CUR_LOCK_CANCEL;
      END IF;

      L_LOCK_LOOP_BOOL := TRUE;
      WHILE L_LOCK_LOOP_BOOL LOOP
         FETCH CUR_LOCK_CANCEL BULK COLLECT
            INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;

         IF L_ROWID_TBL.COUNT > 0 THEN
            FORALL I IN 1 .. L_ROWID_TBL.COUNT
               UPDATE CUX_CANCEL_INVOICE_INTERFACE
                  SET OBJECT_VERSION_NUMBER = 2,
                      REQUEST_ID            = L_LOCK_REQUEST_ID,
                      PROGRAM_APPLICATION_ID = FND_GLOBAL.PROG_APPL_ID,
                      PROGRAM_ID             = FND_GLOBAL.CONC_PROGRAM_ID,
                      PROGRAM_UPDATE_DATE    = SYSDATE,
                      LAST_UPDATE_DATE       = SYSDATE,
                      LAST_UPDATED_BY        = NVL(FND_GLOBAL.USER_ID, -1),
                      LAST_UPDATE_LOGIN      = FND_GLOBAL.LOGIN_ID
                WHERE ROWID = L_ROWID_TBL(I)
                  AND NVL(OBJECT_VERSION_NUMBER, 1) = 1;

            X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
         END IF;

         IF L_ROWID_TBL.COUNT < L_LOCK_ARRAY_SIZE THEN
            L_LOCK_LOOP_BOOL := FALSE;
         END IF;
      END LOOP;

      CLOSE CUR_LOCK_CANCEL;
      COMMIT;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         '锁定发票取消待处理数据完成，共锁定记录数=' || X_LOCK_COUNT ||
         '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID,
         L_API_NAME,
         G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         IF CUR_LOCK_CANCEL%ISOPEN THEN
            CLOSE CUR_LOCK_CANCEL;
         END IF;
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := '锁定发票取消待处理数据失败：' || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(X_MSG_DATA, L_API_NAME, G_PKG_NAME);
   END FREEZE_CANCEL_INVOICE_DATA;

   /*===============================================================
   *    Program Name:   RELEASE_CANCEL_INVOICE_LOCK
   *    Purpose     :   释放发票取消接口表锁定
   ================================================================*/
   PROCEDURE RELEASE_CANCEL_INVOICE_LOCK(P_INTERFACE_ID IN NUMBER,
                                         P_RELEASE_MSG  IN VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(50) := 'RELEASE_CANCEL_INVOICE_LOCK';
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      UPDATE CUX_CANCEL_INVOICE_INTERFACE
         SET OBJECT_VERSION_NUMBER = 1,
             REQUEST_ID            = NULL,
             INT_MES               = SUBSTRB(NVL(P_RELEASE_MSG, INT_MES), 1, 4000),
             LAST_UPDATE_DATE      = SYSDATE,
             LAST_UPDATED_BY       = NVL(FND_GLOBAL.USER_ID, -1),
             LAST_UPDATE_LOGIN     = FND_GLOBAL.LOGIN_ID
       WHERE INTERFACE_ID = P_INTERFACE_ID
         AND OBJECT_VERSION_NUMBER = 2;
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            '释放发票取消接口锁异常：INTERFACE_ID=' || P_INTERFACE_ID || '，SQLERRM=' || SQLERRM,
            L_API_NAME,
            G_PKG_NAME);
   END RELEASE_CANCEL_INVOICE_LOCK;

   /*===============================================================
   *    Program Name:   UPDATE_CANCEL_INVOICE_STATUS
   *    Purpose     :   独立自治事务回写发票取消接口表终态
   ================================================================*/
   PROCEDURE UPDATE_CANCEL_INVOICE_STATUS(P_INTERFACE_ID   IN NUMBER,
                                          P_RETURN_STA     IN VARCHAR2,
                                          P_RETURN_MES     IN VARCHAR2,
                                          P_INVOICE_ID     IN NUMBER DEFAULT NULL,
                                          P_USER_ID        IN NUMBER DEFAULT NULL,
                                          P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                          P_DO_COMMIT      IN VARCHAR2 DEFAULT 'Y') IS
      L_API_NAME CONSTANT VARCHAR2(50) := 'UPDATE_CANCEL_INVOICE_STATUS';
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      UPDATE CUX_CANCEL_INVOICE_INTERFACE
         SET INT_STATUS             = P_RETURN_STA,
             INT_MES                = SUBSTRB(P_RETURN_MES, 1, 4000),
             INVOICE_ID             = NVL(P_INVOICE_ID, INVOICE_ID),
             ERP_USER_ID            = NVL(P_USER_ID, ERP_USER_ID),
             OBJECT_VERSION_NUMBER  = 1,
             REQUEST_ID             = P_LOCK_REQUEST_ID,
             PROGRAM_APPLICATION_ID = FND_GLOBAL.PROG_APPL_ID,
             PROGRAM_ID             = FND_GLOBAL.CONC_PROGRAM_ID,
             PROGRAM_UPDATE_DATE    = SYSDATE,
             LAST_UPDATE_DATE       = SYSDATE,
             LAST_UPDATED_BY        = NVL(P_USER_ID, NVL(FND_GLOBAL.USER_ID, -1)),
             LAST_UPDATE_LOGIN      = FND_GLOBAL.LOGIN_ID
       WHERE INTERFACE_ID = P_INTERFACE_ID;

      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         COMMIT;
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            '更新发票取消接口表状态异常：INTERFACE_ID=' || P_INTERFACE_ID || '，SQLERRM=' || SQLERRM,
            L_API_NAME,
            G_PKG_NAME);
   END UPDATE_CANCEL_INVOICE_STATUS;

   /*===============================================================
   *    Program Name:   PROCESS_ONE_CANCEL_INVOICE
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   处理单张发票取消业务流（前置校验、AP职责初始化、API调用及中间表回写）
   *    Parameters  :
   *                 in     P_INT_REC              -- 取消接口表行记录
   *                 in     P_AUTO_UNAPPLY         -- 残留预付核销时是否直接自动撤销（Y/N）
   *                 in     P_EMPLOYEE_NUMBER      -- 外部传入取消经办员工工号
   *                 out    X_RETURN_STATUS        -- 返回状态
   *                 out    X_RETURN_MESG          -- 返回消息
   *                 in     P_UNAPPLY_CALLED_FLAG  -- 是否已前置调用撤销核销程序（Y/N）
   *                 in     P_UNAPPLY_RETCODE      -- 前置撤销核销程序返回码
   *                 in     P_UNAPPLY_ERRBUF       -- 前置撤销核销程序返回消息
   *    Return      :   无
   *    Description :   对单条待取消发票记录执行组织解析、用户初始化、期间校验、
   *                    核销与付款校验、标准取消 API 调用及接口表回写。
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-09-01  liguanghua       Creation
   *     V1.2     2026-11-17  liguanghua       增加前置调用撤销核销结果透传与阻断提示明细
   ================================================================*/
   PROCEDURE PROCESS_ONE_CANCEL_INVOICE(P_INT_REC             IN CUX_CANCEL_INVOICE_INTERFACE%ROWTYPE,
                                        P_AUTO_UNAPPLY        IN VARCHAR2 DEFAULT 'Y',
                                        P_EMPLOYEE_NUMBER     IN VARCHAR2 DEFAULT NULL,
                                        X_RETURN_STATUS       OUT NOCOPY VARCHAR2,
                                        X_RETURN_MESG         OUT NOCOPY VARCHAR2,
                                        P_UNAPPLY_CALLED_FLAG IN VARCHAR2 DEFAULT 'N',
                                        P_UNAPPLY_RETCODE     IN VARCHAR2 DEFAULT NULL,
                                        P_UNAPPLY_ERRBUF      IN VARCHAR2 DEFAULT NULL) IS
      L_API_NAME                   CONSTANT VARCHAR2(50) := 'PROCESS_ONE_CANCEL_INVOICE';
      L_ORG_ID                     HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
      L_USER_ID                    NUMBER;
      L_USER_ERR_MSG               VARCHAR2(4000);
      L_INIT_STATUS                VARCHAR2(30);
      L_INIT_MSG                   VARCHAR2(4000);
      L_INVOICE_ID                 AP_INVOICES_ALL.INVOICE_ID%TYPE;
      L_INVOICE_NUM                AP_INVOICES_ALL.INVOICE_NUM%TYPE;
      L_SOB_ID                     AP_INVOICES_ALL.SET_OF_BOOKS_ID%TYPE;
      L_CANCELLED_DATE             AP_INVOICES_ALL.CANCELLED_DATE%TYPE;
      L_AMOUNT_PAID                NUMBER;
      L_PAY_STATUS_FLAG            AP_INVOICES_ALL.PAYMENT_STATUS_FLAG%TYPE;
      L_PREPAY_APPLY_COUNT         PLS_INTEGER := 0;
      L_PAID_COUNT                 PLS_INTEGER := 0;
      L_PERIOD_OPEN_COUNT          PLS_INTEGER := 0;
      L_PERIOD_NAME                GL_PERIOD_STATUSES.PERIOD_NAME%TYPE;
      L_UNAPPLY_RES                BOOLEAN;
      L_UNAPPLY_API_MSG            VARCHAR2(4000);
      L_TOTAL_UNAPPLIED            NUMBER := 0;
      L_AUTO_UNAPPLY               VARCHAR2(10) := NVL(P_AUTO_UNAPPLY, 'Y');
      L_LOCKED_ID                  NUMBER;

      -- 游标：扫描待取消发票上所有未冲销的预付款核销分布行
      CURSOR CUR_PREPAY_APPLY_DISTS(P_STD_INV_ID IN NUMBER) IS
         SELECT AID.INVOICE_DISTRIBUTION_ID,
                ABS(AID.AMOUNT) AS APPLIED_AMOUNT,
                AID.INVOICE_LINE_NUMBER AS STD_LINE_NUM,
                AID2.INVOICE_LINE_NUMBER AS PREPAY_LINE_NUM,
                AI2.INVOICE_ID AS PREPAY_INVOICE_ID,
                AI2.INVOICE_NUM AS PREPAY_INVOICE_NUM
           FROM AP_INVOICE_DISTRIBUTIONS_ALL AID,
                AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                AP_INVOICES_ALL AI2
          WHERE AID.INVOICE_ID = P_STD_INV_ID
            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
            AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
            AND AID.AMOUNT < 0
            AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
            AND AID2.INVOICE_ID = AI2.INVOICE_ID
            AND AI2.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
          ORDER BY AID.INVOICE_DISTRIBUTION_ID;
      L_REIMB_COUNT                PLS_INTEGER := 0;
      L_CHECK_COUNT                PLS_INTEGER := 0;
      -- 标准 API 返回变量
      L_CANCEL_RESULT              BOOLEAN;
      L_MESSAGE_NAME               VARCHAR2(240);
      L_INVOICE_AMOUNT             NUMBER;
      L_BASE_AMOUNT                NUMBER;
      L_TEMP_CANCELLED_AMOUNT      NUMBER;
      L_CANCELLED_BY               NUMBER;
      L_CANCELLED_AMOUNT           NUMBER;
      L_LAST_UPDATE_DATE           DATE;
      L_ORIGINAL_PREPAYMENT_AMOUNT NUMBER;
      L_PAY_CURR_INVOICE_AMOUNT    NUMBER;
      L_TOKEN                      VARCHAR2(240);
      L_ERR_DETAIL                 VARCHAR2(4000);
      L_CANCEL_DATE                DATE;
   BEGIN
      X_RETURN_STATUS := G_STATUS_COMPLETE;
      X_RETURN_MESG   := NULL;
      L_CANCEL_DATE   := NVL(P_INT_REC.CANCEL_DATE, TRUNC(SYSDATE));

      -- 1. 业务实体 ORG_ID 校验与解析
      IF P_INT_REC.ORG_ID IS NOT NULL THEN
         L_ORG_ID := P_INT_REC.ORG_ID;
      ELSE
         BEGIN
            SELECT HOU.ORGANIZATION_ID
              INTO L_ORG_ID
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.SHORT_CODE = P_INT_REC.COMPANY_CODE
               AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(HOU.DATE_FROM), TRUNC(SYSDATE))
                                      AND NVL(TRUNC(HOU.DATE_TO), TRUNC(SYSDATE));
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               X_RETURN_STATUS := G_STATUS_ERROR;
               X_RETURN_MESG   := '公司编码【' || P_INT_REC.COMPANY_CODE || '】不存在或已失效;';
               RETURN;
            WHEN TOO_MANY_ROWS THEN
               X_RETURN_STATUS := G_STATUS_ERROR;
               X_RETURN_MESG   := '公司编码【' || P_INT_REC.COMPANY_CODE || '】匹配到多个有效业务实体(OU);';
               RETURN;
         END;
      END IF;

      -- 2. 解析员工工号对应当前有效 EBS USER_ID（优先取传入参数工号，未传时取接口表工号；严格校验，禁止系统用户兜底）
      DECLARE
         L_EMP_NUM VARCHAR2(100) := NVL(TRIM(P_EMPLOYEE_NUMBER), TRIM(P_INT_REC.EMPLOYEE_NUMBER));
      BEGIN
         L_USER_ID := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_USER_ID(
                         P_USER_CODE => L_EMP_NUM,
                         X_ERROR_MSG => L_USER_ERR_MSG);

         IF L_USER_ID IS NULL THEN
            X_RETURN_STATUS := G_STATUS_ERROR;
            X_RETURN_MESG   := '员工工号【' || L_EMP_NUM || '】无法匹配当前有效 EBS 用户：' ||
                               NVL(L_USER_ERR_MSG, '未找到对应人员或当前有效 FND_USER') || ';';
            RETURN;
         END IF;
      END;

      -- 3. 预置当前用户上下文并初始化 AP 职责
      FND_GLOBAL.APPS_INITIALIZE(USER_ID      => L_USER_ID,
                                 RESP_ID      => -1,
                                 RESP_APPL_ID => 200);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(
         P_ORG_ID        => L_ORG_ID,
         X_RETURN_STATUS => L_INIT_STATUS,
         X_MSG_DATA      => L_INIT_MSG);

      IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         X_RETURN_STATUS := G_STATUS_ERROR;
         X_RETURN_MESG   := '初始化 AP 职责上下文失败：' || L_INIT_MSG || ';';
         RETURN;
      END IF;

      -- 4. 显式设置 SQLAP 单 OU 策略上下文
      MO_GLOBAL.INIT('SQLAP');
      MO_GLOBAL.SET_POLICY_CONTEXT('S', L_ORG_ID);

      -- 5. 查询 AP 发票头信息
      BEGIN
         SELECT AI.INVOICE_ID,
                AI.INVOICE_NUM,
                AI.SET_OF_BOOKS_ID,
                AI.CANCELLED_DATE,
                NVL(AI.AMOUNT_PAID, 0),
                AI.PAYMENT_STATUS_FLAG
           INTO L_INVOICE_ID,
                L_INVOICE_NUM,
                L_SOB_ID,
                L_CANCELLED_DATE,
                L_AMOUNT_PAID,
                L_PAY_STATUS_FLAG
           FROM AP_INVOICES_ALL AI
          WHERE AI.ORG_ID = L_ORG_ID
            AND AI.INVOICE_NUM = P_INT_REC.INVOICE_NUMBER;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            -- 5.1 若 AP 标准发票表不存在，回溯校验接口表是否存在
            SELECT COUNT(*)
              INTO L_REIMB_COUNT
              FROM CUX_REIMB_INVOICE_H H
             WHERE (H.ORG_ID = TO_CHAR(P_INT_REC.COMPANY_CODE) OR H.ORG_ID = TO_CHAR(L_ORG_ID))
               AND (H.INVOICE_NUM = P_INT_REC.INVOICE_NUMBER OR H.EMS_INVOICE_NUM = P_INT_REC.INVOICE_NUMBER);

            SELECT COUNT(*)
              INTO L_CHECK_COUNT
              FROM CUX_CHECKS_REQUEST_H H
             WHERE (H.ORG_ID = TO_CHAR(P_INT_REC.COMPANY_CODE) OR H.ORG_ID = TO_CHAR(L_ORG_ID))
               AND (H.EMS_CHECK_NUM = P_INT_REC.INVOICE_NUMBER
                    OR H.CHECK_REQUEST_NUMBER = P_INT_REC.INVOICE_NUMBER
                    OR H.INVOICE_NUM = P_INT_REC.INVOICE_NUMBER);

            IF L_REIMB_COUNT + L_CHECK_COUNT = 0 THEN
               X_RETURN_STATUS := G_STATUS_ERROR;
               X_RETURN_MESG   := '发票【' || P_INT_REC.INVOICE_NUMBER || '】在公司【' || P_INT_REC.COMPANY_CODE || '】下不存在;';
               RETURN;
            ELSE
               -- 5.2 接口表存在但尚未生成标准 AP 发票：直接更新中间表状态为 CANCELLED 闭环
               UPDATE EMSTOERP.CUX_REIMB_INVOICE_H CRH
                  SET CRH.INT_STATUS       = 'CANCELLED',
                      CRH.INT_MES          = '发票未生成标准AP发票，已直接取消中间表待处理单据',
                      CRH.LAST_UPDATE_DATE = SYSDATE
                WHERE (CRH.ORG_ID = TO_CHAR(P_INT_REC.COMPANY_CODE) OR CRH.ORG_ID = TO_CHAR(L_ORG_ID))
                  AND (CRH.INVOICE_NUM = P_INT_REC.INVOICE_NUMBER OR CRH.EMS_INVOICE_NUM = P_INT_REC.INVOICE_NUMBER);

               UPDATE EMSTOERP.CUX_CHECKS_REQUEST_H CCH
                  SET CCH.INT_STATUS       = 'CANCELLED',
                      CCH.INT_MES          = '发票未生成标准AP发票，已直接取消中间表待处理单据',
                      CCH.LAST_UPDATE_DATE = SYSDATE
                WHERE (CCH.ORG_ID = TO_CHAR(P_INT_REC.COMPANY_CODE) OR CCH.ORG_ID = TO_CHAR(L_ORG_ID))
                  AND (CCH.INVOICE_NUM = P_INT_REC.INVOICE_NUMBER
                       OR CCH.EMS_CHECK_NUM = P_INT_REC.INVOICE_NUMBER
                       OR CCH.CHECK_REQUEST_NUMBER = P_INT_REC.INVOICE_NUMBER);

               X_RETURN_STATUS := G_STATUS_COMPLETE;
               X_RETURN_MESG   := '发票【' || P_INT_REC.INVOICE_NUMBER || '】尚未生成标准AP发票，已成功取消中间表待处理单据;';
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(X_RETURN_MESG, L_API_NAME, G_PKG_NAME);
               RETURN;
            END IF;
         WHEN TOO_MANY_ROWS THEN
            X_RETURN_STATUS := G_STATUS_ERROR;
            X_RETURN_MESG   := '发票【' || P_INT_REC.INVOICE_NUMBER || '】在公司【' || P_INT_REC.COMPANY_CODE || '】下匹配到多张发票;';
            RETURN;
      END;

      -- 6.1 幂等校验：检查发票是否已被取消
      IF L_CANCELLED_DATE IS NOT NULL THEN
         X_RETURN_STATUS := G_STATUS_COMPLETE;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】已处于取消状态，无需重复取消;';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(X_RETURN_MESG, L_API_NAME, G_PKG_NAME);
         RETURN;
      END IF;

      -- 6.2 会计期间状态校验：提前检查取消日期所属期间是否处于 OPEN 状态（撤销核销与取消发票均需此期间打开）
      SELECT COUNT(*),
             MAX(GPS.PERIOD_NAME)
        INTO L_PERIOD_OPEN_COUNT,
             L_PERIOD_NAME
        FROM GL_PERIOD_STATUSES GPS
       WHERE GPS.APPLICATION_ID = 200
         AND GPS.SET_OF_BOOKS_ID = L_SOB_ID
         AND GPS.CLOSING_STATUS IN ('O', 'F')
         AND TRUNC(L_CANCEL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE
         AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N';

      IF L_PERIOD_OPEN_COUNT = 0 THEN
         X_RETURN_STATUS := G_STATUS_ERROR;
         X_RETURN_MESG   := '取消日期【' || TO_CHAR(L_CANCEL_DATE, 'YYYY-MM-DD') || '】所属会计期间在 AP 账套中未打开或已关闭，无法执行取消;';
         RETURN;
      END IF;

      -- 6.3 预付款核销校验与自动撤销核销处理
      SELECT COUNT(*)
        INTO L_PREPAY_APPLY_COUNT
        FROM AP_INVOICE_LINES_ALL AIL
       WHERE AIL.INVOICE_ID = L_INVOICE_ID
         AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
         AND NVL(AIL.AMOUNT, 0) <> 0
         AND NVL(AIL.CANCELLED_FLAG, 'N') <> 'Y';

      IF L_PREPAY_APPLY_COUNT > 0 THEN
         -- 6.3.1 若配置为不自动撤销核销，则按业务红线严格阻断拦截
         IF NVL(L_AUTO_UNAPPLY, 'Y') <> 'Y' THEN
            X_RETURN_STATUS := G_STATUS_ERROR;
            IF NVL(P_UNAPPLY_CALLED_FLAG, 'N') = 'Y' THEN
               IF NVL(P_UNAPPLY_RETCODE, '0') <> '0' THEN
                  X_RETURN_MESG := '发票【' || L_INVOICE_NUM || '】存在预付款核销记录，先调用撤销核销程序(CUX_HEC撤销费用发票核销)失败：' ||
                                   NVL(P_UNAPPLY_ERRBUF, '返回错误') || ';';
               ELSE
                  X_RETURN_MESG := '发票【' || L_INVOICE_NUM || '】存在预付款核销记录，已调用撤销核销程序(CUX_HEC撤销费用发票核销)但仍未全部撤销核销（' ||
                                   NVL(P_UNAPPLY_ERRBUF, '接口无待处理撤销记录') || '），禁止直接取消，请先在费控发起或确认取消预付款核销;';
               END IF;
            ELSE
               X_RETURN_MESG := '发票【' || L_INVOICE_NUM || '】存在预付款核销记录，禁止直接取消，请先在费控取消预付款核销;';
            END IF;
            RETURN;
         ELSE
            -- 6.3.2 若开启自动撤销核销，循环调用 AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE 逐行撤销核销
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               '发票【' || L_INVOICE_NUM || '】存在' || L_PREPAY_APPLY_COUNT || '行预付款核销，开始执行自动撤销核销...',
               L_API_NAME, G_PKG_NAME);

            L_TOTAL_UNAPPLIED := 0;
            FOR R_DIST IN CUR_PREPAY_APPLY_DISTS(L_INVOICE_ID) LOOP
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  '调用 AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE：预付款发票=' || R_DIST.PREPAY_INVOICE_NUM ||
                  '，标准发票行=' || R_DIST.STD_LINE_NUM ||
                  '，预付行=' || R_DIST.PREPAY_LINE_NUM ||
                  '，核销金额=' || R_DIST.APPLIED_AMOUNT,
                  L_API_NAME, G_PKG_NAME);

               L_UNAPPLY_RES := AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE(
                                   P_PREPAY_INVOICE_ID => R_DIST.PREPAY_INVOICE_ID,
                                   P_PREPAY_LINE_NUM   => R_DIST.PREPAY_LINE_NUM,
                                   P_INVOICE_ID        => L_INVOICE_ID,
                                   P_LINE_NUM          => R_DIST.STD_LINE_NUM,
                                   P_UNAPPLY_AMOUNT    => R_DIST.APPLIED_AMOUNT,
                                   P_GL_DATE           => L_CANCEL_DATE,
                                   P_PERIOD_NAME       => L_PERIOD_NAME,
                                   P_PREPAY_INCLUDED   => 'Y',
                                   P_USER_ID           => L_USER_ID,
                                   P_LAST_UPDATE_LOGIN => NVL(FND_GLOBAL.LOGIN_ID, -1),
                                   P_CALLING_SEQUENCE  => G_PKG_NAME || '.' || L_API_NAME,
                                   P_ERROR_MESSAGE     => L_UNAPPLY_API_MSG);

               IF NOT L_UNAPPLY_RES THEN
                  X_RETURN_STATUS := G_STATUS_ERROR;
                  X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】自动撤销预付款【' ||
                                     R_DIST.PREPAY_INVOICE_NUM || '】核销失败：' ||
                                     NVL(L_UNAPPLY_API_MSG, 'AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE返回错误') || ';';
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(X_RETURN_MESG, L_API_NAME, G_PKG_NAME);
                  RETURN;
               END IF;

               L_TOTAL_UNAPPLIED := L_TOTAL_UNAPPLIED + R_DIST.APPLIED_AMOUNT;
            END LOOP;

            -- 6.3.3 撤销核销成功后，手动同步回减标准发票已付金额（因标准 API 不自动维护发票头及付款计划已付金额）
            IF L_TOTAL_UNAPPLIED > 0 THEN
               UPDATE AP_INVOICES_ALL
                  SET AMOUNT_PAID         = AMOUNT_PAID - L_TOTAL_UNAPPLIED,
                      PAYMENT_STATUS_FLAG = CASE
                        WHEN (AMOUNT_PAID - L_TOTAL_UNAPPLIED) >= INVOICE_AMOUNT THEN 'Y'
                        WHEN (AMOUNT_PAID - L_TOTAL_UNAPPLIED) > 0 THEN 'P'
                        ELSE 'N'
                      END,
                      LAST_UPDATE_DATE    = SYSDATE,
                      LAST_UPDATED_BY     = L_USER_ID,
                      LAST_UPDATE_LOGIN   = NVL(FND_GLOBAL.LOGIN_ID, -1)
                WHERE INVOICE_ID = L_INVOICE_ID;

               -- 6.3.4 同步按付款计划行恢复 AMOUNT_REMAINING 余额
               FOR R_PAY_SCHEDULE IN (
                  SELECT APS.PAYMENT_NUM,
                         APS.GROSS_AMOUNT,
                         NVL(APS.AMOUNT_REMAINING, 0) AS AMOUNT_REMAINING
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = L_INVOICE_ID
                     AND NVL(APS.AMOUNT_REMAINING, 0) < APS.GROSS_AMOUNT
                   ORDER BY APS.GROSS_AMOUNT DESC, APS.PAYMENT_NUM ASC
               ) LOOP
                  IF L_TOTAL_UNAPPLIED > 0 THEN
                     DECLARE
                        L_CAN_ADD NUMBER := R_PAY_SCHEDULE.GROSS_AMOUNT - R_PAY_SCHEDULE.AMOUNT_REMAINING;
                        L_ACTUAL_ADD NUMBER := LEAST(L_TOTAL_UNAPPLIED, L_CAN_ADD);
                     BEGIN
                        UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                           SET APS.AMOUNT_REMAINING    = APS.AMOUNT_REMAINING + L_ACTUAL_ADD,
                               APS.PAYMENT_STATUS_FLAG = CASE
                                 WHEN (APS.AMOUNT_REMAINING + L_ACTUAL_ADD) >= APS.GROSS_AMOUNT THEN 'N'
                                 WHEN (APS.AMOUNT_REMAINING + L_ACTUAL_ADD) > 0 THEN 'P'
                                 ELSE 'Y'
                               END,
                               APS.LAST_UPDATE_DATE    = SYSDATE,
                               APS.LAST_UPDATED_BY     = L_USER_ID,
                               APS.LAST_UPDATE_LOGIN   = NVL(FND_GLOBAL.LOGIN_ID, -1)
                         WHERE APS.INVOICE_ID = L_INVOICE_ID
                           AND APS.PAYMENT_NUM = R_PAY_SCHEDULE.PAYMENT_NUM;

                        L_TOTAL_UNAPPLIED := L_TOTAL_UNAPPLIED - L_ACTUAL_ADD;
                     END;
                  END IF;
               END LOOP;

               -- 6.3.5 同步更新预付款核销中间表状态（若存在）
               UPDATE EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY
                  SET INT_STATUS       = 'CANCELLED',
                      INT_MES          = '随发票取消自动联动撤销预付款核销',
                      LAST_UPDATE_DATE = SYSDATE
                WHERE APPLY_NUM = L_INVOICE_NUM
                  AND INT_STATUS = 'COMPLETE';

               -- 6.3.6 重新查询发票头已付金额与付款状态，用于后续付款严格校验
               SELECT NVL(AI.AMOUNT_PAID, 0), AI.PAYMENT_STATUS_FLAG
                 INTO L_AMOUNT_PAID, L_PAY_STATUS_FLAG
                 FROM AP_INVOICES_ALL AI
                WHERE AI.INVOICE_ID = L_INVOICE_ID;

               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
                  '发票【' || L_INVOICE_NUM || '】预付款核销已全部自动撤销并恢复发票状态，最新已付金额=' ||
                  L_AMOUNT_PAID || '，付款状态=' || L_PAY_STATUS_FLAG || '，继续执行发票取消',
                  L_API_NAME, G_PKG_NAME);
            END IF;
         END IF;
      END IF;

      -- 6.4 付款状态校验：检查发票是否有未作废的实际银行付款（核销撤销后剩余的付款金额）
      IF L_AMOUNT_PAID <> 0 OR L_PAY_STATUS_FLAG IN ('Y', 'P') THEN
         X_RETURN_STATUS := G_STATUS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】存在未作废的银行付款(已付金额=' || L_AMOUNT_PAID || ')，禁止直接取消，请先作废付款;';
         RETURN;
      END IF;

      -- 6.5 深度付款校验：检查是否存在未冲销付款记录
      SELECT COUNT(*)
        INTO L_PAID_COUNT
        FROM AP_INVOICE_PAYMENTS_ALL AIP
       WHERE AIP.INVOICE_ID = L_INVOICE_ID
         AND NVL(AIP.REVERSAL_FLAG, 'N') <> 'Y';

      IF L_PAID_COUNT > 0 THEN
         X_RETURN_STATUS := G_STATUS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】存在未冲销的付款记录，禁止直接取消;';
         RETURN;
      END IF;

      -- 6.6 获取发票排他行锁
      BEGIN
         SELECT AI.INVOICE_ID
           INTO L_LOCKED_ID
           FROM AP_INVOICES_ALL AI
          WHERE AI.INVOICE_ID = L_INVOICE_ID
            FOR UPDATE NOWAIT;
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := G_STATUS_ERROR;
            X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】正被其他会话处理中，无法获取行锁，请稍后重试;';
            RETURN;
      END;

      -- 7. 调用 Oracle EBS 标准发票取消 API
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         '开始调用 AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE，INVOICE_ID=' || L_INVOICE_ID ||
         '，CANCEL_DATE=' || TO_CHAR(L_CANCEL_DATE, 'YYYY-MM-DD') || '，USER_ID=' || L_USER_ID,
         L_API_NAME,
         G_PKG_NAME);

      L_CANCEL_RESULT := AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE(
                            P_INVOICE_ID                 => L_INVOICE_ID,
                            P_LAST_UPDATED_BY            => L_USER_ID,
                            P_LAST_UPDATE_LOGIN          => NVL(FND_GLOBAL.LOGIN_ID, -1),
                            P_ACCOUNTING_DATE            => L_CANCEL_DATE,
                            P_MESSAGE_NAME               => L_MESSAGE_NAME,
                            P_INVOICE_AMOUNT             => L_INVOICE_AMOUNT,
                            P_BASE_AMOUNT                => L_BASE_AMOUNT,
                            P_TEMP_CANCELLED_AMOUNT      => L_TEMP_CANCELLED_AMOUNT,
                            P_CANCELLED_BY               => L_CANCELLED_BY,
                            P_CANCELLED_AMOUNT           => L_CANCELLED_AMOUNT,
                            P_CANCELLED_DATE             => L_CANCELLED_DATE,
                            P_LAST_UPDATE_DATE           => L_LAST_UPDATE_DATE,
                            P_ORIGINAL_PREPAYMENT_AMOUNT => L_ORIGINAL_PREPAYMENT_AMOUNT,
                            P_PAY_CURR_INVOICE_AMOUNT    => L_PAY_CURR_INVOICE_AMOUNT,
                            P_TOKEN                      => L_TOKEN,
                            P_CALLING_SEQUENCE           => G_PKG_NAME || '.' || L_API_NAME);

      IF L_CANCEL_RESULT THEN
         -- 8.1 取消成功：同步更新应付发票头中间表状态为 CANCELLED
         UPDATE EMSTOERP.CUX_REIMB_INVOICE_H CRH
            SET CRH.INT_STATUS       = 'CANCELLED',
                CRH.INT_MES          = '发票已异步取消',
                CRH.LAST_UPDATE_DATE = SYSDATE
          WHERE CRH.ORG_ID = TO_CHAR(P_INT_REC.COMPANY_CODE)
            AND (CRH.INVOICE_NUM = L_INVOICE_NUM OR CRH.EMS_INVOICE_NUM = L_INVOICE_NUM);

         -- 8.2 取消成功：同步更新预付款发票头中间表状态为 CANCELLED
         UPDATE EMSTOERP.CUX_CHECKS_REQUEST_H CCH
            SET CCH.INT_STATUS       = 'CANCELLED',
                CCH.INT_MES          = '发票已异步取消',
                CCH.LAST_UPDATE_DATE = SYSDATE
          WHERE CCH.ORG_ID = TO_CHAR(P_INT_REC.COMPANY_CODE)
            AND (CCH.INVOICE_NUM = L_INVOICE_NUM
                 OR CCH.EMS_CHECK_NUM = L_INVOICE_NUM
                 OR CCH.CHECK_REQUEST_NUMBER = L_INVOICE_NUM);

         X_RETURN_STATUS := G_STATUS_COMPLETE;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】取消成功;';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(X_RETURN_MESG, L_API_NAME, G_PKG_NAME);
      ELSE
         IF L_MESSAGE_NAME IS NOT NULL THEN
            L_ERR_DETAIL := FND_MESSAGE.GET_STRING('SQLAP', L_MESSAGE_NAME);
            IF L_ERR_DETAIL IS NULL THEN
               L_ERR_DETAIL := L_MESSAGE_NAME;
            END IF;
         ELSE
            L_ERR_DETAIL := '未知原因取消失败';
         END IF;

         X_RETURN_STATUS := G_STATUS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】调用标准取消失败：' || L_ERR_DETAIL || ';';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(X_RETURN_MESG, L_API_NAME, G_PKG_NAME);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := G_STATUS_ERROR;
         X_RETURN_MESG   := '发票【' || P_INT_REC.INVOICE_NUMBER || '】处理异常：' || SQLERRM || ';';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            '发票取消异常：INVOICE_NUM=' || P_INT_REC.INVOICE_NUMBER || '，SQLERRM=' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
            L_API_NAME,
            G_PKG_NAME);
   END PROCESS_ONE_CANCEL_INVOICE;

   /*===============================================================
   *    Program Name:   PROCESS_CANCEL_INVOICE
   *    Author      :   liguanghua
   *    Date        :   2026-09-01
   *    Purpose     :   处理 HEC 发票取消接口表数据的主并发入口
   *    Parameters  :
   *                 out    ERRBUF             -- 并发程序返回消息
   *                 out    RETCODE            -- 并发程序返回码（0成功/1警告/2错误）
   *                 in     P_COMPANY_CODE     -- 公司编码（可选，ALL 等同全部）
   *                 in     P_INVOICE_NUM      -- 发票编号（可选）
   *                 in     P_AUTO_UNAPPLY     -- 残留核销时是否直接自动撤销（Y/N）
   *                 in     P_EMPLOYEE_NUMBER  -- 取消人员工号（可选）
   *    Return      :   无
   *    Description :   锁定接口表待处理数据，若发票存在预付款核销记录则先调用
   *                    CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.PROCESS_PREPAY_UNAPPLY
   *                    处理撤销核销接口表，再按单行保存点执行发票取消。
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-09-01  liguanghua       Creation
   *     V1.2     2026-11-17  liguanghua       存在预付款核销记录时先于单行保存点调用撤销核销处理方法
   ================================================================*/
   PROCEDURE PROCESS_CANCEL_INVOICE(ERRBUF            OUT NOCOPY VARCHAR2,
                                    RETCODE           OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE    IN VARCHAR2 DEFAULT NULL,
                                    P_INVOICE_NUM     IN VARCHAR2 DEFAULT NULL,
                                    P_AUTO_UNAPPLY    IN VARCHAR2 DEFAULT 'Y',
                                    P_EMPLOYEE_NUMBER IN VARCHAR2 DEFAULT NULL) IS
      L_API_NAME             CONSTANT VARCHAR2(50) := 'PROCESS_CANCEL_INVOICE';
      L_LOCK_REQUEST_ID      NUMBER := GET_CANCEL_INVOICE_LOCK_REQUEST_ID;
      L_LOCK_STATUS          VARCHAR2(30);
      L_LOCK_MSG             VARCHAR2(4000);
      L_LOCK_COUNT           NUMBER := 0;
      L_TOTAL_COUNT          NUMBER := 0;
      L_SUCCESS_COUNT        NUMBER := 0;
      L_FAIL_COUNT           NUMBER := 0;
      L_ROW_STATUS           VARCHAR2(30);
      L_ROW_MESG             VARCHAR2(4000);
      L_NORMAL_FLAG          VARCHAR2(1) := 'Y';
      L_PRECHECK_ORG_ID      HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
      L_UNAPPLY_COMPANY_CODE HR_OPERATING_UNITS.SHORT_CODE%TYPE;
      L_PREPAY_PRECHECK_CNT  PLS_INTEGER := 0;
      L_UNAPPLY_CALLED_FLAG  VARCHAR2(1) := 'N';
      L_UNAPPLY_RETCODE      VARCHAR2(30);
      L_UNAPPLY_ERRBUF       VARCHAR2(4000);

      -- 游标：扫描当前并发请求锁定的发票取消记录
      CURSOR CUR_LOCKED_CANCEL IS
         SELECT CII.*
           FROM CUX_CANCEL_INVOICE_INTERFACE CII
          WHERE CII.OBJECT_VERSION_NUMBER = 2
            AND CII.REQUEST_ID = L_LOCK_REQUEST_ID
          ORDER BY CII.INTERFACE_ID;
   BEGIN
      RETCODE := '0';
      ERRBUF  := '执行成功';

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         '=== 开始执行发票异步取消并发程序，P_COMPANY_CODE=' || P_COMPANY_CODE ||
         '，P_INVOICE_NUM=' || P_INVOICE_NUM ||
         '，P_AUTO_UNAPPLY=' || P_AUTO_UNAPPLY ||
         '，REQUEST_ID=' || L_LOCK_REQUEST_ID || ' ===',
         L_API_NAME,
         G_PKG_NAME);

      -- 1. 第一步：锁定待处理数据
      FREEZE_CANCEL_INVOICE_DATA(
         X_RETURN_STATUS   => L_LOCK_STATUS,
         X_MSG_DATA        => L_LOCK_MSG,
         X_LOCK_COUNT      => L_LOCK_COUNT,
         P_COMPANY_CODE    => P_COMPANY_CODE,
         P_INVOICE_NUM     => P_INVOICE_NUM,
         P_ONLY_NEW        => 'N',
         P_EMPLOYEE_NUMBER => P_EMPLOYEE_NUMBER);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := '锁定发票取消数据失败：' || L_LOCK_MSG;
         RETURN;
      END IF;

      IF L_LOCK_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG('没有需要处理的发票取消记录', L_API_NAME, G_PKG_NAME);
         RETURN;
      END IF;

      -- 2. 第二步：循环遍历已锁定的发票取消记录
      FOR REC IN CUR_LOCKED_CANCEL LOOP
         L_TOTAL_COUNT          := L_TOTAL_COUNT + 1;
         L_ROW_STATUS           := G_STATUS_COMPLETE;
         L_ROW_MESG             := NULL;
         L_PRECHECK_ORG_ID      := NULL;
         L_UNAPPLY_COMPANY_CODE := NULL;
         L_PREPAY_PRECHECK_CNT  := 0;
         L_UNAPPLY_CALLED_FLAG  := 'N';
         L_UNAPPLY_RETCODE      := NULL;
         L_UNAPPLY_ERRBUF       := NULL;

         -- 2.1 解析当前取消记录的 ORG_ID 与公司编码，用于前置检查是否存在预付款核销记录
         BEGIN
            IF REC.ORG_ID IS NOT NULL THEN
               L_PRECHECK_ORG_ID := REC.ORG_ID;
               IF REC.COMPANY_CODE IS NOT NULL THEN
                  L_UNAPPLY_COMPANY_CODE := TRIM(REC.COMPANY_CODE);
               ELSE
                  SELECT HOU.SHORT_CODE
                    INTO L_UNAPPLY_COMPANY_CODE
                    FROM HR_OPERATING_UNITS HOU
                   WHERE HOU.ORGANIZATION_ID = L_PRECHECK_ORG_ID;
               END IF;
            ELSIF REC.COMPANY_CODE IS NOT NULL THEN
               L_UNAPPLY_COMPANY_CODE := TRIM(REC.COMPANY_CODE);
               SELECT HOU.ORGANIZATION_ID
                 INTO L_PRECHECK_ORG_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.SHORT_CODE = L_UNAPPLY_COMPANY_CODE
                  AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(HOU.DATE_FROM), TRUNC(SYSDATE))
                                         AND NVL(TRUNC(HOU.DATE_TO), TRUNC(SYSDATE));
            END IF;
         EXCEPTION
            WHEN OTHERS THEN
               L_PRECHECK_ORG_ID := NULL;
         END;

         -- 2.2 预检查 AP 标准发票是否存在未冲销的预付款核销行
         IF L_PRECHECK_ORG_ID IS NOT NULL AND REC.INVOICE_NUMBER IS NOT NULL THEN
            BEGIN
               SELECT COUNT(*)
                 INTO L_PREPAY_PRECHECK_CNT
                 FROM AP_INVOICES_ALL AI,
                      AP_INVOICE_LINES_ALL AIL
                WHERE AI.ORG_ID = L_PRECHECK_ORG_ID
                  AND AI.INVOICE_NUM = REC.INVOICE_NUMBER
                  AND AI.CANCELLED_DATE IS NULL
                  AND AIL.INVOICE_ID = AI.INVOICE_ID
                  AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
                  AND NVL(AIL.AMOUNT, 0) <> 0
                  AND NVL(AIL.CANCELLED_FLAG, 'N') <> 'Y';
            EXCEPTION
               WHEN OTHERS THEN
                  L_PREPAY_PRECHECK_CNT := 0;
            END;
         END IF;

         -- 2.3 若存在预付款核销记录，先于 SAVEPOINT 调用 CUX_HEC撤销费用发票核销 对应方法处理撤销核销接口表
         --     （撤销核销方法内部含 COMMIT/ROLLBACK，必须在建立单行 SAVEPOINT 前执行完毕）
         IF L_PREPAY_PRECHECK_CNT > 0 AND L_UNAPPLY_COMPANY_CODE IS NOT NULL THEN
            L_UNAPPLY_CALLED_FLAG := 'Y';
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               '发票【' || REC.INVOICE_NUMBER || '】存在' || L_PREPAY_PRECHECK_CNT ||
               '行预付款核销记录，先调用 CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.PROCESS_PREPAY_UNAPPLY 撤销核销，COMPANY_CODE=' ||
               L_UNAPPLY_COMPANY_CODE,
               L_API_NAME,
               G_PKG_NAME);

            BEGIN
               CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.PROCESS_PREPAY_UNAPPLY(
                  ERRBUF         => L_UNAPPLY_ERRBUF,
                  RETCODE        => L_UNAPPLY_RETCODE,
                  P_COMPANY_CODE => L_UNAPPLY_COMPANY_CODE,
                  P_APPLY_NUM    => REC.INVOICE_NUMBER);
            EXCEPTION
               WHEN OTHERS THEN
                  L_UNAPPLY_RETCODE := '2';
                  L_UNAPPLY_ERRBUF  := '调用 CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG.PROCESS_PREPAY_UNAPPLY 异常：' || SQLERRM;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               '发票【' || REC.INVOICE_NUMBER || '】前置撤销核销执行完成，RETCODE=' ||
               NVL(L_UNAPPLY_RETCODE, 'NULL') || '，ERRBUF=' || L_UNAPPLY_ERRBUF,
               L_API_NAME,
               G_PKG_NAME);
         END IF;

         SAVEPOINT SP_CANCEL_ONE_ROW;

         BEGIN
            PROCESS_ONE_CANCEL_INVOICE(
               P_INT_REC             => REC,
               P_AUTO_UNAPPLY        => NVL(P_AUTO_UNAPPLY, 'Y'),
               P_EMPLOYEE_NUMBER     => P_EMPLOYEE_NUMBER,
               X_RETURN_STATUS       => L_ROW_STATUS,
               X_RETURN_MESG         => L_ROW_MESG,
               P_UNAPPLY_CALLED_FLAG => L_UNAPPLY_CALLED_FLAG,
               P_UNAPPLY_RETCODE     => L_UNAPPLY_RETCODE,
               P_UNAPPLY_ERRBUF      => L_UNAPPLY_ERRBUF);

            IF L_ROW_STATUS = G_STATUS_COMPLETE THEN
               COMMIT;
               L_SUCCESS_COUNT := L_SUCCESS_COUNT + 1;
               -- 回写接口表为 COMPLETE
               UPDATE_CANCEL_INVOICE_STATUS(
                  P_INTERFACE_ID    => REC.INTERFACE_ID,
                  P_RETURN_STA      => G_STATUS_COMPLETE,
                  P_RETURN_MES      => L_ROW_MESG,
                  P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
            ELSE
               ROLLBACK TO SP_CANCEL_ONE_ROW;
               L_FAIL_COUNT  := L_FAIL_COUNT + 1;
               L_NORMAL_FLAG := 'N';
               -- 回写接口表为 ERROR
               UPDATE_CANCEL_INVOICE_STATUS(
                  P_INTERFACE_ID    => REC.INTERFACE_ID,
                  P_RETURN_STA      => G_STATUS_ERROR,
                  P_RETURN_MES      => L_ROW_MESG,
                  P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
            END IF;
         EXCEPTION
            WHEN OTHERS THEN
               ROLLBACK TO SP_CANCEL_ONE_ROW;
               L_FAIL_COUNT  := L_FAIL_COUNT + 1;
               L_NORMAL_FLAG := 'N';
               L_ROW_MESG    := '发票取消处理异常：' || SQLERRM;
               UPDATE_CANCEL_INVOICE_STATUS(
                  P_INTERFACE_ID    => REC.INTERFACE_ID,
                  P_RETURN_STA      => G_STATUS_ERROR,
                  P_RETURN_MES      => L_ROW_MESG,
                  P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);
         END;
      END LOOP;

      -- 3. 统计汇总结果
      IF L_NORMAL_FLAG = 'Y' THEN
         RETCODE := '0';
         ERRBUF  := '处理完成，总数=' || L_TOTAL_COUNT || '，全部成功=' || L_SUCCESS_COUNT;
      ELSIF L_SUCCESS_COUNT > 0 THEN
         RETCODE := '1';
         ERRBUF  := '处理完成(警告)，总数=' || L_TOTAL_COUNT || '，成功=' || L_SUCCESS_COUNT || '，失败=' || L_FAIL_COUNT;
      ELSE
         RETCODE := '2';
         ERRBUF  := '处理完成(错误)，总数=' || L_TOTAL_COUNT || '，全部失败=' || L_FAIL_COUNT;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
         '=== 发票异步取消并发程序执行结束，' || ERRBUF || ' ===',
         L_API_NAME,
         G_PKG_NAME);

   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := '发票异步取消并发程序未捕获异常：' || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            ERRBUF || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
            L_API_NAME,
            G_PKG_NAME);
   END PROCESS_CANCEL_INVOICE;

END CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG;
/
