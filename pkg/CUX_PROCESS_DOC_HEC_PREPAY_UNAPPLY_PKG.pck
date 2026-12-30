CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 预付款取消核销业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责取消核销中间表处理与 AP 标准 UNAPPLY 调用。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出取消核销流程。
   *===============================================================*/

/*===============================================================
   *    Program Name:   PROCESS_PREPAY_UNAPPLY
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   处理 HEC 预付款取消核销中间表数据，调用 EBS 标准 API 取消预付款核销
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_APPLY_NUM                    标准发票号码，传入时只处理单张取消核销
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF       OUT NOCOPY VARCHAR2,
                                     RETCODE      OUT NOCOPY VARCHAR2,
                                     P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                     P_APPLY_NUM  IN VARCHAR2 DEFAULT NULL);

-- vinsion@2026-05-28 新增：取消核销辅助方法（迁移后作为独立包公共接口）

   PROCEDURE FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                         X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                         X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                         P_COMPANY_CODE  IN NUMBER,
                                         P_APPLY_NUM     IN VARCHAR2,
                                         P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N');

   PROCEDURE RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                          P_RELEASE_MSG  IN VARCHAR2);

   PROCEDURE UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                           P_RETURN_STA  IN VARCHAR2,
                                           P_RETURN_CODE IN VARCHAR2,
                                           P_RETURN_MES  IN VARCHAR2,
                                           P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                           P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                           P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y');

END CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 预付款取消核销业务流实现。
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出取消核销流程。
   *     V1.1     2026-12-30  echizen_hua      支持同标准发票+同预付款发票多行明细合并校验与整组原子取消核销。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG';
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DOC_SOURCE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_STATUS_NEW      CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_NEW;
   G_STATUS_COMPLETE CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_STATUS_ERROR    CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_ERROR;
   G_FK_PROXY_CODE  CONSTANT VARCHAR2(20) := 'N_HEC';
   G_PS_PROXY_CODE  CONSTANT VARCHAR2(20) := 'PS';
   G_RMA_PROXY_CODE CONSTANT VARCHAR2(20) := 'OM_RMA';


   /*============================================================================
   Function  :  GET_PREPAY_APPLY_LOCK_REQUEST_ID
   Purpose   :  生成当前请求的取消核销锁定请求 ID；并发请求中使用请求 ID，
                手工调试时使用负 SID，便于 REQUEST_ID 锁定链路追溯。
                说明：该函数仅包内使用，不对外暴露。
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

   /*===============================================================
   *    Program Name:   FREEZE_PREPAY_UNAPPLY_DATA
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   锁定 CUX_ERP_PREPAY_NUM_UPAPPLY 取消核销接口数据，
   *                    设置 OBJECT_VERSION_NUMBER=2 和 REQUEST_ID 防止并发处理
   *    Parameters :
                 in     P_COMPANY_CODE  公司编码
                 in     P_APPLY_NUM     标准发票号码
                 in     P_ONLY_NEW      仅锁定 NEW 状态，默认 N
                 out    X_RETURN_STATUS 返回状态
                 out    X_MSG_DATA      返回消息
                 out    X_LOCK_COUNT    锁定记录数
   *    Return      :   无
   *    Description :   参考 FREEZE_PREPAY_APPLY_DATA 实现模式，
   *                    使用 AUTONOMOUS_TRANSACTION 保证锁操作独立提交
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                         X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                         X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                         P_COMPANY_CODE  IN NUMBER,
                                         P_APPLY_NUM     IN VARCHAR2,
                                         P_ONLY_NEW      IN VARCHAR2 DEFAULT 'N') IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_PREPAY_UNAPPLY_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- 1. 锁定当前请求参数范围内仍可处理的取消核销记录
      CURSOR CUR_LOCK_UNAPPLY IS
         SELECT CUA.ROWID ROW_ID
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA,
                HR_OPERATING_UNITS HOU
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CUA.ORG_ID
            AND (P_COMPANY_CODE IS NULL OR
                CUA.ORG_ID = P_COMPANY_CODE)
            AND (CUA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
            AND ((NVL(P_ONLY_NEW, 'N') = 'Y' AND
                 CUA.INT_STATUS = G_STATUS_NEW)
              OR (NVL(P_ONLY_NEW, 'N') <> 'Y' AND
                 CUA.INT_STATUS IN (G_STATUS_NEW, G_STATUS_ERROR)))
            AND NVL(CUA.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY CUA.ORG_ID,
                   CUA.APPLY_NUM,
                   CUA.INTERFACE_ID
          FOR UPDATE NOWAIT;
   -- FREEZE_PREPAY_UNAPPLY_DATA 主处理开始
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_MSG_DATA      := NULL;
      X_LOCK_COUNT    := 0;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 预付款取消核销数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，P_ONLY_NEW=' || P_ONLY_NEW ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 2. 分批读取并批量处理锁定数据，控制大批量请求的 PGA 和锁持有范围
      OPEN CUR_LOCK_UNAPPLY;
      LOOP
         FETCH CUR_LOCK_UNAPPLY BULK COLLECT
            INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;

         IF L_ROWID_TBL.COUNT = 0 THEN
            L_LOCK_LOOP_BOOL := TRUE;
            EXIT;
         END IF;

         -- 2.1 批量更新锁定标识
         FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
            UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
               SET A.OBJECT_VERSION_NUMBER = 2,
                   A.REQUEST_ID            = L_LOCK_REQUEST_ID,
                   A.INT_MES           = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 1000),
                   A.LAST_UPDATE_DATE  = SYSDATE,
                   A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                   A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
             WHERE A.ROWID = L_ROWID_TBL(I);

          X_LOCK_COUNT := X_LOCK_COUNT + SQL%ROWCOUNT;
          L_LOCK_LOOP_BOOL := CUR_LOCK_UNAPPLY%NOTFOUND;

          EXIT WHEN L_LOCK_LOOP_BOOL;
       END LOOP;
       -- 2.2 FOR UPDATE 游标关闭后再统一提交，避免循环内提交导致后续 FETCH 触发 ORA-01002
       CLOSE CUR_LOCK_UNAPPLY;
       COMMIT;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 预付款取消核销数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         IF CUR_LOCK_UNAPPLY%ISOPEN THEN
            CLOSE CUR_LOCK_UNAPPLY;
         END IF;
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_MSG_DATA      := CASE
                               WHEN SQLCODE = -54 THEN
                                '锁定 HEC 预付款取消核销数据失败：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM
                               ELSE
                                '锁定 HEC 预付款取消核销数据失败：' || SQLCODE || SQLERRM
                            END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PREPAY_UNAPPLY_DATA;

   /*===============================================================
   *    Program Name:   RELEASE_PREPAY_UNAPPLY_LOCK
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   释放当前请求仍处于 OBJECT_VERSION_NUMBER=2 的取消核销记录。
   *                    已处理成 COMPLETE/ERROR 的业务结果不在释放方法中覆盖
   *    Parameters :
                 in     P_INTERFACE_ID  接口ID，为空时释放当前请求全部锁定
                 in     P_RELEASE_MSG   释放原因说明
   *    Return      :   无
   *    Description :   参考 RELEASE_PREPAY_APPLY_LOCK 实现
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID IN NUMBER,
                                          P_RELEASE_MSG  IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_APPLY_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PREPAY_UNAPPLY_LOCK 主处理开始
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款取消核销锁定，INTERFACE_ID=' ||
              NVL(TO_CHAR(P_INTERFACE_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_PREPAY_UNAPPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR 的业务结果不被解锁信息覆盖
      UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
         SET A.OBJECT_VERSION_NUMBER = 1,
             A.INT_MES               = CASE
                                          WHEN A.INT_STATUS IN
                                               (G_STATUS_COMPLETE, G_STATUS_ERROR) THEN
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

      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款取消核销锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PREPAY_UNAPPLY_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PREPAY_UNAPPLY_LOCK;

   /*===============================================================
   *    Program Name:   UPDATE_PREPAY_UNAPPLY_STATUS
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   回写 CUX_ERP_PREPAY_NUM_UPAPPLY 取消核销处理中间表状态
   *    Parameters :
                 in     P_INTERFACE_ID     接口记录ID
                 in     P_RETURN_STA       返回状态
                 in     P_RETURN_CODE      返回代码
                 in     P_RETURN_MES       返回消息
                 in     P_PREPAY_NUM       预付款发票号码
                 in     P_LOCK_REQUEST_ID  锁定请求ID
                 in     P_DO_COMMIT        是否提交，默认 Y
   *    Return      :   无
   *    Description :   参考 UPDATE_PREPAY_APPLY_STATUS 实现
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID IN NUMBER,
                                           P_RETURN_STA  IN VARCHAR2,
                                           P_RETURN_CODE IN VARCHAR2,
                                           P_RETURN_MES  IN VARCHAR2,
                                           P_PREPAY_NUM  IN VARCHAR2 DEFAULT NULL,
                                           P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL,
                                           P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y') IS
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_APPLY_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   -- UPDATE_PREPAY_UNAPPLY_STATUS 主处理开始
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写取消核销处理中间表状态，INTERFACE_ID=' || P_INTERFACE_ID ||
              '，状态=' || P_RETURN_STA || '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_UNAPPLY',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS');

      UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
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

      -- 1. 记录回写影响行数
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，INTERFACE_ID=' || P_INTERFACE_ID, P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；INTERFACE_ID=' ||
                 P_INTERFACE_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 2. 按需提交
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_PREPAY_UNAPPLY_STATUS',
                       P_REASON => '预付款取消核销状态回写');
      END IF;
   END UPDATE_PREPAY_UNAPPLY_STATUS;

   /*===============================================================
   *    Program Name:   PROCESS_ONE_PREPAY_UNAPPLY
   *    Author      :   vinsion
   *    Created     :   2026-05-28
   *    Purpose     :   单张标准发票的预付款取消核销处理，按预付款发票聚合多行明细后调用 EBS 标准 API
   *                    AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE 逐一取消核销分布行并原子回写整组状态
   *    Parameters  :
                 in     P_ORG_ID           业务实体ID
                 in     P_INVOICE_NUM      标准发票号码/APPLY_NUM
                 in     P_LOCK_REQUEST_ID  锁定请求ID
                 out    RETCODE            返回状态
                 out    ERRBUF             返回消息
   *    Return      :   无
   *    Description :   参考 PROCESS_ONE_PREPAY_APPLY 实现，
   *                    按 (APPLY_NUM, PREPAY_NUM) 聚合当前请求锁定/待处理的取消核销接口行，
   *                    完成组内一致性校验、发票与会计期校验及合计金额与 AP 已核销金额全额等值校验后，
   *                    逐一调用 AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE 取消全部核销分布行、
   *                    统一回减发票已付金额与付款计划余额，最后批量回写整组接口行状态并一次提交。
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   *     V1.1     2026-12-30   echizen_hua     按 (APPLY_NUM, PREPAY_NUM) 分组聚合多行取消核销金额校验，
   *                                           修复同一对发票拆多笔明细反冲必报 2009 的缺陷，并保证整组原子回写提交。
   ================================================================*/
   PROCEDURE PROCESS_ONE_PREPAY_UNAPPLY(RETCODE       OUT VARCHAR2,
                                         ERRBUF        OUT VARCHAR2,
                                         P_ORG_ID      IN NUMBER,
                                         P_INVOICE_NUM IN VARCHAR2,
                                         P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL) IS
      TYPE T_INTERFACE_ID_TBL IS TABLE OF CUX_ERP_PREPAY_NUM_UPAPPLY.INTERFACE_ID%TYPE;

      V_ERROR_MSG             VARCHAR2(1000);
      V_ERROR_CODE            VARCHAR2(50);
      V_RETCODE               VARCHAR2(100);
      V_SET_OF_BOOKS_ID       NUMBER;
      V_INVOICE_ID            NUMBER;
      V_PREPAY_INVOICE_ID     NUMBER;
      V_RETURN_RESULT         BOOLEAN;
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      V_TOTAL_UNAPPLIED       NUMBER;
      L_UNAPPLY_REMAIN_AMOUNT NUMBER;
      L_SCHEDULE_ADD_AMOUNT   NUMBER;
      V_PERIOD_NAME           VARCHAR2(30);
      V_PREPAY_INCLUDED       VARCHAR2(1);
      V_API_ERROR_MSG         VARCHAR2(2000);
      L_GROUP_IFACE_IDS       T_INTERFACE_ID_TBL := T_INTERFACE_ID_TBL();
      L_GROUP_CNT             NUMBER := 0;
      ERROR1_EXP EXCEPTION;

      -- 1. 分组主游标：按预付款发票号聚合当前标准发票下待取消核销的接口记录，
      --    兼容单行与同一对 (标准发票, 预付款发票) 多行拆笔反冲场景
      CURSOR C_UNAPPLY_GROUPS IS
         SELECT CUA.PREPAY_NUM,
                COUNT(1) AS GROUP_ROW_CNT,
                SUM(NVL(CUA.AMOUNT, 0)) AS GROUP_AMOUNT,
                SUM(CASE
                       WHEN CUA.AMOUNT IS NULL OR CUA.AMOUNT <= 0 THEN
                        1
                       ELSE
                        0
                    END) AS INVALID_AMT_CNT,
                MAX(CUA.APPLY_DATE) AS APPLY_DATE,
                SUM(CASE
                       WHEN CUA.APPLY_DATE IS NULL THEN
                        1
                       ELSE
                        0
                    END) AS NULL_APPLY_DATE_CNT,
                COUNT(DISTINCT TRUNC(CUA.APPLY_DATE)) AS APPLY_DATE_CNT,
                MIN(CUA.CURRENCY_CODE) AS CURRENCY_CODE,
                COUNT(DISTINCT NVL(CUA.CURRENCY_CODE, '#NULL#')) AS CURRENCY_CNT,
                MIN(CUA.VENDOR_ID) AS VENDOR_ID,
                COUNT(DISTINCT CUA.VENDOR_ID) AS VENDOR_ID_CNT,
                MIN(CUA.VENDOR_SITE_ID) AS VENDOR_SITE_ID,
                MIN(CUA.PROXY_USER) AS PROXY_USER,
                MIN(CUA.INTERFACE_ID) AS FIRST_INTERFACE_ID
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA
          WHERE ((CUA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                 EXISTS (SELECT 1
                            FROM HR_OPERATING_UNITS HOU
                           WHERE HOU.SHORT_CODE = CUA.ORG_ID
                             AND HOU.ORGANIZATION_ID = P_ORG_ID))
              OR (NVL(CUA.PROXY_USER, '#NULL#') NOT IN
                 (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                 CUA.ORG_ID = P_ORG_ID))
            AND CUA.APPLY_NUM = P_INVOICE_NUM
            AND ((P_LOCK_REQUEST_ID IS NOT NULL AND
                 CUA.OBJECT_VERSION_NUMBER = 2 AND
                 CUA.REQUEST_ID = P_LOCK_REQUEST_ID)
              OR (P_LOCK_REQUEST_ID IS NULL AND
                 CUA.INT_STATUS IN (G_STATUS_NEW, G_STATUS_ERROR) AND
                 NVL(CUA.OBJECT_VERSION_NUMBER, 1) <> 2))
          GROUP BY CUA.PREPAY_NUM
          ORDER BY MIN(CUA.INTERFACE_ID),
                   CUA.PREPAY_NUM;

      -- 1.1 分组明细游标：与分组主游标保持一致的过滤口径，精确提取当前分组全部 INTERFACE_ID 供整组状态回写
      CURSOR C_UNAPPLY_GROUP_ROWS(P_PREPAY_NUM IN VARCHAR2) IS
         SELECT CUA.INTERFACE_ID
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA
          WHERE ((CUA.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                 EXISTS (SELECT 1
                            FROM HR_OPERATING_UNITS HOU
                           WHERE HOU.SHORT_CODE = CUA.ORG_ID
                             AND HOU.ORGANIZATION_ID = P_ORG_ID))
              OR (NVL(CUA.PROXY_USER, '#NULL#') NOT IN
                 (G_FK_PROXY_CODE, G_DOC_SOURCE, G_PS_PROXY_CODE, G_RMA_PROXY_CODE) AND
                 CUA.ORG_ID = P_ORG_ID))
            AND CUA.APPLY_NUM = P_INVOICE_NUM
            AND ((P_PREPAY_NUM IS NULL AND CUA.PREPAY_NUM IS NULL)
              OR CUA.PREPAY_NUM = P_PREPAY_NUM)
            AND ((P_LOCK_REQUEST_ID IS NOT NULL AND
                 CUA.OBJECT_VERSION_NUMBER = 2 AND
                 CUA.REQUEST_ID = P_LOCK_REQUEST_ID)
              OR (P_LOCK_REQUEST_ID IS NULL AND
                 CUA.INT_STATUS IN (G_STATUS_NEW, G_STATUS_ERROR) AND
                 NVL(CUA.OBJECT_VERSION_NUMBER, 1) <> 2))
          ORDER BY CUA.INTERFACE_ID;

      -- 2. 核销分布游标：查询标准发票上来自指定预付款发票的核销分布行，
      --    获取标准发票行号 STD_LINE_NUM 和预付款发票行号 PREPAY_LINE_NUM 供 UNAPPLY_PREPAY_LINE 使用
      CURSOR C_PREPAY_DISTS(P_STD_INV_ID IN NUMBER, P_PREPAY_INV_NUM IN VARCHAR2) IS
         SELECT AID.INVOICE_DISTRIBUTION_ID,
                ABS(AID.AMOUNT) AS APPLIED_AMOUNT,
                AID.INVOICE_LINE_NUMBER AS STD_LINE_NUM,
                AID2.INVOICE_LINE_NUMBER AS PREPAY_LINE_NUM
           FROM AP_INVOICE_DISTRIBUTIONS_ALL AID,
                AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                AP_INVOICES_ALL AI2
          WHERE AID.INVOICE_ID = P_STD_INV_ID
            AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
            AND NVL(AID.REVERSAL_FLAG, 'N') != 'Y'
            AND AID.AMOUNT < 0
            AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
            AND AID2.INVOICE_ID = AI2.INVOICE_ID
            AND AI2.INVOICE_NUM = P_PREPAY_INV_NUM
            AND AI2.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
            AND AI2.ORG_ID = P_ORG_ID
          ORDER BY AID.INVOICE_DISTRIBUTION_ID;
   -- PROCESS_ONE_PREPAY_UNAPPLY 主处理开始
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始单张标准发票预付款取消核销处理，ORG_ID=' || P_ORG_ID ||
              '，INVOICE_NUM=' || P_INVOICE_NUM ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);

      FOR R_GROUP IN C_UNAPPLY_GROUPS LOOP
         L_GROUP_CNT := L_GROUP_CNT + 1;
         L_GROUP_IFACE_IDS := T_INTERFACE_ID_TBL();

         -- 2.1 按 (APPLY_NUM, PREPAY_NUM) 整组处理取消核销，确保单组原子提交/回滚
         BEGIN
            -- 2.1.1 预先采集本组全部 INTERFACE_ID，确保任意校验失败或成功都能完整回写整组状态
            OPEN C_UNAPPLY_GROUP_ROWS(R_GROUP.PREPAY_NUM);
            FETCH C_UNAPPLY_GROUP_ROWS BULK COLLECT
               INTO L_GROUP_IFACE_IDS;
            CLOSE C_UNAPPLY_GROUP_ROWS;

            L_VENDOR_ID      := R_GROUP.VENDOR_ID;
            L_VENDOR_SITE_ID := R_GROUP.VENDOR_SITE_ID;
            V_RETCODE        := G_STATUS_NEW;
            V_ERROR_MSG      := '准备取消核销预付款发票:' || R_GROUP.PREPAY_NUM ||
                                '，组内行数=' || R_GROUP.GROUP_ROW_CNT ||
                                '，合计金额=' || R_GROUP.GROUP_AMOUNT;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG || '，首条INTERFACE_ID=' || R_GROUP.FIRST_INTERFACE_ID, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);

            -- 2.2 校验组内明细金额必须为正数且非空，防止空值或正负相抵绕过总额校验
            IF R_GROUP.INVALID_AMT_CNT > 0 OR NVL(R_GROUP.GROUP_AMOUNT, 0) <= 0 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2009';
               V_ERROR_MSG  := '取消核销明细存在空值或非正数金额，预付款发票=' || R_GROUP.PREPAY_NUM ||
                               '，组内行数=' || R_GROUP.GROUP_ROW_CNT ||
                               '，合计金额=' || NVL(TO_CHAR(R_GROUP.GROUP_AMOUNT), 'NULL') || '.';
               RAISE ERROR1_EXP;
            END IF;

            -- 2.3 校验同组明细币种一致，防止跨币种错误合并
            IF R_GROUP.CURRENCY_CNT > 1 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2014';
               V_ERROR_MSG  := '标准发票' || P_INVOICE_NUM || '与预付款发票' || R_GROUP.PREPAY_NUM ||
                               '的多行取消核销明细币种不一致，无法合并取消核销.';
               RAISE ERROR1_EXP;
            END IF;

            -- 2.4 校验同组非空供应商一致，防止冲突供应商被静默覆盖
            IF R_GROUP.VENDOR_ID_CNT > 1 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2015';
               V_ERROR_MSG  := '标准发票' || P_INVOICE_NUM || '与预付款发票' || R_GROUP.PREPAY_NUM ||
                               '的多行取消核销明细供应商不一致，无法合并取消核销.';
               RAISE ERROR1_EXP;
            END IF;

            -- 2.5 校验同组取消核销日期非空；如存在多日期则采用最新日期并记录跟踪日志
            IF R_GROUP.NULL_APPLY_DATE_CNT > 0 OR R_GROUP.APPLY_DATE IS NULL THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2006';
               V_ERROR_MSG  := 'AP 会计期没有打开（存在取消核销日期为空的明细行）.';
               RAISE ERROR1_EXP;
            END IF;

            IF R_GROUP.APPLY_DATE_CNT > 1 THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '同组取消核销明细存在多个取消日期，采用最新日期=' ||
                       TO_CHAR(R_GROUP.APPLY_DATE, 'YYYY-MM-DD') ||
                       '，预付款发票=' || R_GROUP.PREPAY_NUM ||
                       '，组内行数=' || R_GROUP.GROUP_ROW_CNT, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
            END IF;

            -- 3. 员工报销来源如果取消核销中间表未带供应商，需反查原 HEC 发票员工编号并转换为 EBS 员工供应商
            IF R_GROUP.PROXY_USER IN (G_FK_PROXY_CODE, G_DOC_SOURCE) AND L_VENDOR_ID IS NULL THEN
               BEGIN
                  SELECT RIH.VENDOR_NUM
                    INTO V_ERROR_MSG
                    FROM CUX_REIMB_INVOICE_H RIH
                   WHERE RIH.INVOICE_NUM = P_INVOICE_NUM
                     AND RIH.SOURCE = G_DOC_SOURCE
                     AND ROWNUM = 1;
                  L_VENDOR_ID := TO_NUMBER(V_ERROR_MSG);
               EXCEPTION
                  WHEN OTHERS THEN
                     V_RETCODE    := G_STATUS_ERROR;
                     V_ERROR_CODE := '2000';
                     V_ERROR_MSG  := '获取发票员工编号失败！';
                     RAISE ERROR1_EXP;
               END;

               CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_VENDOR_INFO(X_VENDOR_ID      => L_VENDOR_ID,
                               X_VENDOR_SITE_ID => L_VENDOR_SITE_ID,
                               P_EMPLOYEE_NO    => V_ERROR_MSG,
                               P_ORG_ID         => P_ORG_ID);

               IF L_VENDOR_ID IS NULL THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2000';
                  V_ERROR_MSG  := '获取员工供应商失败！';
                  RAISE ERROR1_EXP;
               END IF;
            END IF;

            -- 4. 获取 ERP 帐套信息
            BEGIN
               SELECT HOU.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2001';
                  V_ERROR_MSG  := '获取ERP帐套信息错误.';
                  RAISE ERROR1_EXP;
            END;

            -- 5. 校验标准发票必须存在
            BEGIN
               SELECT A.INVOICE_ID
                 INTO V_INVOICE_ID
                 FROM AP_INVOICES_ALL A
                WHERE A.INVOICE_NUM = P_INVOICE_NUM
                  AND A.VENDOR_ID = L_VENDOR_ID
                  AND A.INVOICE_CURRENCY_CODE = R_GROUP.CURRENCY_CODE
                  AND A.ORG_ID = P_ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2010';
                  V_ERROR_MSG  := '找不到费用发票对应的ERP发票，无法取消核销.';
                  RAISE ERROR1_EXP;
            END;

            -- 6. 校验预付款发票必须存在
            BEGIN
               SELECT AIA.INVOICE_ID
                 INTO V_PREPAY_INVOICE_ID
                 FROM AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_GROUP.PREPAY_NUM
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                  AND AIA.INVOICE_CURRENCY_CODE = R_GROUP.CURRENCY_CODE;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2004';
                  V_ERROR_MSG  := '该供应商、该币种对应的预付款发票不存在ERP系统.';
                  RAISE ERROR1_EXP;
            END;

            -- 7. 校验 AP 会计期必须打开
            BEGIN
               SELECT GPS.PERIOD_NAME
                 INTO V_PERIOD_NAME
                 FROM GL_PERIOD_STATUSES GPS,
                      FND_APPLICATION FA
                WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                  AND GPS.APPLICATION_ID = FA.APPLICATION_ID
                  AND GPS.CLOSING_STATUS = 'O'
                  AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
                  AND TRUNC(R_GROUP.APPLY_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2006';
                  V_ERROR_MSG  := 'AP 会计期没有打开.';
                  RAISE ERROR1_EXP;
            END;

            -- 8. 校验标准发票与预付款发票之间是否存在核销关系并汇总 AP 已核销金额
            V_TOTAL_UNAPPLIED := 0;
            FOR R_DIST IN C_PREPAY_DISTS(V_INVOICE_ID, R_GROUP.PREPAY_NUM) LOOP
               V_TOTAL_UNAPPLIED := V_TOTAL_UNAPPLIED + R_DIST.APPLIED_AMOUNT;
            END LOOP;

            IF V_TOTAL_UNAPPLIED = 0 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2008';
               V_ERROR_MSG  := '标准发票' || P_INVOICE_NUM || '与预付款发票' ||
                               R_GROUP.PREPAY_NUM || '之间不存在核销关系，无法取消核销.';
               RAISE ERROR1_EXP;
            END IF;

            -- 9. 校验本组取消核销合计金额与 AP 已核销金额是否一致（单行保持原报错文案，多行注明行数）
            IF R_GROUP.GROUP_AMOUNT <> V_TOTAL_UNAPPLIED THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2009';
               IF R_GROUP.GROUP_ROW_CNT > 1 THEN
                  V_ERROR_MSG := '取消核销合计金额(' || R_GROUP.GROUP_AMOUNT ||
                                 '，共' || R_GROUP.GROUP_ROW_CNT || '行)与已核销金额(' ||
                                 V_TOTAL_UNAPPLIED || ')不一致，请确认取消核销金额.';
               ELSE
                  V_ERROR_MSG := '取消核销金额(' || R_GROUP.GROUP_AMOUNT ||
                                 ')与已核销金额(' || V_TOTAL_UNAPPLIED ||
                                 ')不一致，请确认取消核销金额.';
               END IF;
               RAISE ERROR1_EXP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '数据合法性验证成功，开始取消核销！', P_PACKAGE_NAME => G_PKG_NAME);

            -- 10. 逐一调用 EBS 标准 API 取消核销分布行
            V_TOTAL_UNAPPLIED := 0;
            -- vinsion@2026-05-29 修复：UNAPPLY_PREPAY 不存在，改用 UNAPPLY_PREPAY_LINE
            V_PREPAY_INCLUDED := 'Y';
            FOR R_DIST IN C_PREPAY_DISTS(V_INVOICE_ID, R_GROUP.PREPAY_NUM) LOOP
               V_API_ERROR_MSG := NULL;
               V_RETURN_RESULT := AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE(
                                           P_PREPAY_INVOICE_ID => V_PREPAY_INVOICE_ID,
                                           P_PREPAY_LINE_NUM   => R_DIST.PREPAY_LINE_NUM,
                                           P_INVOICE_ID        => V_INVOICE_ID,
                                           P_LINE_NUM          => R_DIST.STD_LINE_NUM,
                                           P_UNAPPLY_AMOUNT    => R_DIST.APPLIED_AMOUNT,
                                           P_GL_DATE           => R_GROUP.APPLY_DATE,
                                           P_PERIOD_NAME       => V_PERIOD_NAME,
                                           P_PREPAY_INCLUDED   => V_PREPAY_INCLUDED,
                                           P_USER_ID           => -1,
                                           P_LAST_UPDATE_LOGIN => -1,
                                           P_CALLING_SEQUENCE  => '',
                                           P_ERROR_MESSAGE     => V_API_ERROR_MSG);

               IF NOT V_RETURN_RESULT THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '2012';
                  V_ERROR_MSG  := SUBSTRB('标准发票' || P_INVOICE_NUM || '与预付款发票' ||
                                          R_GROUP.PREPAY_NUM || '取消核销分布行失败，分布ID=' ||
                                          R_DIST.INVOICE_DISTRIBUTION_ID ||
                                          CASE
                                             WHEN V_API_ERROR_MSG IS NOT NULL THEN
                                              '，错误=' || V_API_ERROR_MSG
                                             ELSE
                                              NULL
                                          END,
                                          1,
                                          1000);
                  RAISE ERROR1_EXP;
               END IF;

               V_TOTAL_UNAPPLIED := V_TOTAL_UNAPPLIED + R_DIST.APPLIED_AMOUNT;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销分布行成功，分布ID=' || R_DIST.INVOICE_DISTRIBUTION_ID ||
                       '，金额=' || R_DIST.APPLIED_AMOUNT, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
            END LOOP;

            -- 10.1 vinsion@2026-06-02 修复：取消核销后手动回减标准发票已付金额
            -- 原因: AP_PREPAY_PKG.UNAPPLY_PREPAY_LINE 不更新 AP_INVOICES_ALL.AMOUNT_PAID
            --       和 AP_PAYMENT_SCHEDULES_ALL，导致取消核销后发票已付金额未减少，
            --       付款计划 AMOUNT_REMAINING 未恢复，与发票头状态不一致
            UPDATE AP_INVOICES_ALL
               SET AMOUNT_PAID         = AMOUNT_PAID - V_TOTAL_UNAPPLIED,
                   PAYMENT_STATUS_FLAG = CASE
                     WHEN (AMOUNT_PAID - V_TOTAL_UNAPPLIED) >= INVOICE_AMOUNT THEN 'Y'
                     WHEN (AMOUNT_PAID - V_TOTAL_UNAPPLIED) > 0 THEN 'P'
                     ELSE 'N'
                   END,
                   LAST_UPDATE_DATE    = SYSDATE,
                   LAST_UPDATED_BY     = NVL(FND_GLOBAL.USER_ID, -1),
                   LAST_UPDATE_LOGIN   = NVL(FND_GLOBAL.LOGIN_ID, -1)
             WHERE INVOICE_ID = V_INVOICE_ID;

            -- 10.2 取消核销金额按计划付款行金额从大到小恢复，单行余额最多恢复到计划行金额。
            L_UNAPPLY_REMAIN_AMOUNT := V_TOTAL_UNAPPLIED;
            FOR R_PAY_SCHEDULE IN (SELECT APS.PAYMENT_NUM,
                                          APS.GROSS_AMOUNT,
                                          NVL(APS.AMOUNT_REMAINING, 0) AMOUNT_REMAINING
                                     FROM AP_PAYMENT_SCHEDULES_ALL APS
                                    WHERE APS.INVOICE_ID = V_INVOICE_ID
                                      AND NVL(APS.AMOUNT_REMAINING, 0) < APS.GROSS_AMOUNT
                                    ORDER BY APS.GROSS_AMOUNT DESC,
                                             APS.PAYMENT_NUM)
            LOOP
               EXIT WHEN L_UNAPPLY_REMAIN_AMOUNT <= 0;

               -- 10.2.1 本行只补足到 GROSS_AMOUNT，超过部分继续补下一条计划付款行。
               L_SCHEDULE_ADD_AMOUNT := LEAST(L_UNAPPLY_REMAIN_AMOUNT,
                                              R_PAY_SCHEDULE.GROSS_AMOUNT -
                                              R_PAY_SCHEDULE.AMOUNT_REMAINING);

               UPDATE AP_PAYMENT_SCHEDULES_ALL APS
                  SET APS.AMOUNT_REMAINING    = NVL(APS.AMOUNT_REMAINING, 0) + L_SCHEDULE_ADD_AMOUNT,
                      APS.PAYMENT_STATUS_FLAG = CASE
                        WHEN (NVL(APS.AMOUNT_REMAINING, 0) + L_SCHEDULE_ADD_AMOUNT) >= APS.GROSS_AMOUNT THEN 'N'
                        ELSE 'P'
                      END,
                      APS.LAST_UPDATE_DATE    = SYSDATE,
                      APS.LAST_UPDATED_BY     = NVL(FND_GLOBAL.USER_ID, -1),
                      APS.LAST_UPDATE_LOGIN   = NVL(FND_GLOBAL.LOGIN_ID, -1)
                WHERE APS.INVOICE_ID = V_INVOICE_ID
                  AND APS.PAYMENT_NUM = R_PAY_SCHEDULE.PAYMENT_NUM;

               L_UNAPPLY_REMAIN_AMOUNT := L_UNAPPLY_REMAIN_AMOUNT - L_SCHEDULE_ADD_AMOUNT;
            END LOOP;

            IF L_UNAPPLY_REMAIN_AMOUNT > 0 THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '2013';
               V_ERROR_MSG  := '取消核销金额超过付款计划可恢复余额，剩余金额=' ||
                               L_UNAPPLY_REMAIN_AMOUNT;
               RAISE ERROR1_EXP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '取消核销后更新标准发票已付金额和付款计划，INVOICE_ID=' || V_INVOICE_ID ||
                    '，减少金额=' || V_TOTAL_UNAPPLIED ||
                    '，预付款发票=' || R_GROUP.PREPAY_NUM ||
                    '，组内行数=' || R_GROUP.GROUP_ROW_CNT, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);

            -- 11. 全部分布行取消核销成功，整组批量回写接口表完成状态并统一提交，保证 AP 与接口表严格原子一致
            V_RETCODE    := G_STATUS_COMPLETE;
            V_ERROR_CODE := '2038';
            IF R_GROUP.GROUP_ROW_CNT > 1 THEN
               V_ERROR_MSG := '标准发票' || P_INVOICE_NUM || '与预付款发票' ||
                              R_GROUP.PREPAY_NUM || '合并取消核销成功（共' ||
                              R_GROUP.GROUP_ROW_CNT || '行），取消金额=' || V_TOTAL_UNAPPLIED;
            ELSE
               V_ERROR_MSG := '标准发票' || P_INVOICE_NUM || '与预付款发票' ||
                              R_GROUP.PREPAY_NUM || '取消核销成功，取消金额=' || V_TOTAL_UNAPPLIED;
            END IF;

            IF L_GROUP_IFACE_IDS.COUNT > 0 THEN
               FOR I IN L_GROUP_IFACE_IDS.FIRST .. L_GROUP_IFACE_IDS.LAST LOOP
                  UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => L_GROUP_IFACE_IDS(I),
                                                P_RETURN_STA  => V_RETCODE,
                                                P_RETURN_CODE => V_ERROR_CODE,
                                                P_RETURN_MES  => V_ERROR_MSG,
                                                P_PREPAY_NUM  => R_GROUP.PREPAY_NUM,
                                                P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                P_DO_COMMIT => 'N');
               END LOOP;
            END IF;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY',
                          P_REASON => '预付款取消核销分组成功提交');
            ERRBUF := V_ERROR_MSG;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

         EXCEPTION
            -- 12. 异常分支回滚本组 AP 变更，并将本组所有明细行统一回写为 ERROR 后提交，不影响其他已成功分组
            WHEN ERROR1_EXP THEN
               IF C_UNAPPLY_GROUP_ROWS%ISOPEN THEN
                  CLOSE C_UNAPPLY_GROUP_ROWS;
               END IF;
               RETCODE := '2';
               ROLLBACK;
               IF L_GROUP_IFACE_IDS.COUNT > 0 THEN
                  FOR I IN L_GROUP_IFACE_IDS.FIRST .. L_GROUP_IFACE_IDS.LAST LOOP
                     UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => L_GROUP_IFACE_IDS(I),
                                                   P_RETURN_STA  => G_STATUS_ERROR,
                                                   P_RETURN_CODE => V_ERROR_CODE,
                                                   P_RETURN_MES  => V_ERROR_MSG,
                                                   P_PREPAY_NUM  => R_GROUP.PREPAY_NUM,
                                                   P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                   P_DO_COMMIT => 'N');
                  END LOOP;
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY',
                                P_REASON => '预付款取消核销分组校验失败回写提交');
               END IF;
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
            WHEN OTHERS THEN
               IF C_UNAPPLY_GROUP_ROWS%ISOPEN THEN
                  CLOSE C_UNAPPLY_GROUP_ROWS;
               END IF;
               RETCODE      := '2';
               V_ERROR_CODE := '2011';
               V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_PREPAY_UNAPPLY',
                                                               P_BIZ_KEY    => 'APPLY_NUM=' || P_INVOICE_NUM ||
                                                                               ',PREPAY_NUM=' || R_GROUP.PREPAY_NUM ||
                                                                               ',FIRST_INTERFACE_ID=' || R_GROUP.FIRST_INTERFACE_ID,
                                                               P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                               P_EXTRA_MSG  => '取消核销接口程序处理出现异常'),
                                       1,
                                       1000);
               ROLLBACK;
               IF L_GROUP_IFACE_IDS.COUNT > 0 THEN
                  FOR I IN L_GROUP_IFACE_IDS.FIRST .. L_GROUP_IFACE_IDS.LAST LOOP
                     UPDATE_PREPAY_UNAPPLY_STATUS(P_INTERFACE_ID => L_GROUP_IFACE_IDS(I),
                                                   P_RETURN_STA  => G_STATUS_ERROR,
                                                   P_RETURN_CODE => V_ERROR_CODE,
                                                   P_RETURN_MES  => V_ERROR_MSG,
                                                   P_PREPAY_NUM  => R_GROUP.PREPAY_NUM,
                                                   P_LOCK_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                   P_DO_COMMIT => 'N');
                  END LOOP;
                  CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY',
                                P_REASON => '预付款取消核销分组异常处理回写提交');
               END IF;
               ERRBUF := V_ERROR_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         END;
      END LOOP;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '完成单张标准发票预付款取消核销处理，INVOICE_NUM=' || P_INVOICE_NUM ||
              '，处理分组数=' || L_GROUP_CNT || '，RETCODE=' || RETCODE, P_MODULE => 'PROCESS_ONE_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_ONE_PREPAY_UNAPPLY;

   /*===============================================================
   *    Program Name:   PROCESS_PREPAY_UNAPPLY
   *    Author      :   vinsion
   *    Date        :   2026-05-28
   *    Purpose     :   处理 HEC 预付款取消核销中间表数据，
   *                    按公司编码和标准发票号批量处理预付款取消核销关系
   *    Parameters :
                 out    ERRBUF         并发程序错误信息
                 out    RETCODE        并发程序返回状态，0成功，2错误
                 in     P_COMPANY_CODE 公司编码，可为空，传 ALL 等同为空
                 in     P_APPLY_NUM    标准发票号码，传入时只处理单张取消核销
   *    Return      :   无
   *    Description :   参考 PROCESS_PREPAY_APPLY 实现模式，
   *                    先锁定数据、再按 APPLY_NUM 分组逐一取消核销、
   *                    最后释放剩余锁并汇总结果
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-28   vinsion         Creation
   ================================================================*/
   PROCEDURE PROCESS_PREPAY_UNAPPLY(ERRBUF       OUT NOCOPY VARCHAR2,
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

      -- 1. 主游标：按 APPLY_NUM 分组，每组对应一张标准发票的取消核销处理
      CURSOR C_UNAPPLY_NUM IS
         SELECT CUA.APPLY_NUM,
                HOU.ORGANIZATION_ID ORG_ID,
                CUA.ORG_ID COMPANY_CODE
           FROM CUX_ERP_PREPAY_NUM_UPAPPLY CUA,
                HR_OPERATING_UNITS HOU
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = CUA.ORG_ID
            AND (L_COMPANY_CODE IS NULL OR
                CUA.ORG_ID = L_COMPANY_CODE)
            AND (CUA.APPLY_NUM = P_APPLY_NUM OR P_APPLY_NUM IS NULL)
            AND CUA.OBJECT_VERSION_NUMBER = 2
            AND CUA.REQUEST_ID = L_LOCK_REQUEST_ID
          GROUP BY CUA.APPLY_NUM,
                   HOU.ORGANIZATION_ID,
                   CUA.ORG_ID
          ORDER BY CUA.ORG_ID,
                   CUA.APPLY_NUM;
   -- PROCESS_PREPAY_UNAPPLY 主处理开始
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
               ERRBUF  := '预付款取消核销处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款取消核销，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_APPLY_NUM=' || P_APPLY_NUM ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS;

      -- 2. 并发保护：同一组请求参数不允许重复运行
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
         ERRBUF  := '同一个预付款取消核销处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 3. 先抢占当前请求可处理的取消核销记录
      FREEZE_PREPAY_UNAPPLY_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                  X_MSG_DATA      => L_LOCK_MSG,
                                  X_LOCK_COUNT    => L_LOCK_COUNT,
                                  P_COMPANY_CODE  => L_COMPANY_CODE,
                                  P_APPLY_NUM     => P_APPLY_NUM);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => NULL,
                                      P_RELEASE_MSG  => '预付款取消核销锁定失败，释放本请求锁定');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      -- 4. 逐张标准发票处理取消核销关系；单张失败不影响后续发票继续处理
      FOR R_UNAPPLY IN C_UNAPPLY_NUM LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;

         -- 4.1 按当前单据公司编码初始化 AP 职责，跨公司批量时避免重复初始化
         IF L_LAST_ORG_ID IS NULL OR L_LAST_ORG_ID <> R_UNAPPLY.ORG_ID THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_UNAPPLY.ORG_ID,
                                 X_RETURN_STATUS => L_INIT_STATUS,
                                 X_MSG_DATA      => L_INIT_MSG);

            IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
               L_ERROR_MSG := '预付款取消核销职责初始化失败，APPLY_NUM=' ||
                              R_UNAPPLY.APPLY_NUM ||
                              '，COMPANY_CODE=' || R_UNAPPLY.COMPANY_CODE ||
                              '，ORG_ID=' || R_UNAPPLY.ORG_ID ||
                              '，错误：' || L_INIT_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => L_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

               -- 职责初始化失败时回写当前 APPLY_NUM 下所有锁定记录
               UPDATE CUX_ERP_PREPAY_NUM_UPAPPLY A
                  SET A.INT_STATUS        = G_STATUS_ERROR,
                      A.INT_MES           = SUBSTRB(L_ERROR_MSG, 1, 1000),
                      A.INT_CODE          = 'INIT_RESP_ERROR',
                      A.REQUEST_ID        = L_LOCK_REQUEST_ID,
                      A.LAST_UPDATE_DATE  = SYSDATE,
                      A.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                      A.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
                WHERE A.APPLY_NUM = R_UNAPPLY.APPLY_NUM
                  AND A.ORG_ID = R_UNAPPLY.COMPANY_CODE
                  AND A.OBJECT_VERSION_NUMBER = 2
                  AND A.REQUEST_ID = L_LOCK_REQUEST_ID;
               COMMIT;
               CONTINUE;
            END IF;

            L_LAST_ORG_ID := R_UNAPPLY.ORG_ID;
         END IF;

         -- 4.2 单张取消核销逻辑内部完成校验、AP 标准 API 和状态回写
         PROCESS_ONE_PREPAY_UNAPPLY(RETCODE       => V_RETCODE,
                                     ERRBUF        => V_ERRBUF,
                                     P_ORG_ID      => R_UNAPPLY.ORG_ID,
                                     P_INVOICE_NUM => R_UNAPPLY.APPLY_NUM,
                                     P_LOCK_REQUEST_ID => L_LOCK_REQUEST_ID);

         IF NVL(V_RETCODE, '0') <> '0' THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
         END IF;
      END LOOP;

      -- 5. 无数据时输出请求条件
      IF L_TOTAL_CNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '请求参数如下', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '标准发票号：' || P_APPLY_NUM, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的预付款取消核销数据可供处理，锁定记录数=' ||
                 TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 6. 正常出口释放本请求剩余锁定
      RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => NULL,
                                   P_RELEASE_MSG  => 'HEC 预付款取消核销流程结束，释放本请求锁定');

      -- 7. 汇总请求结果
      IF L_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款取消核销处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 预付款取消核销处理完成，处理数=' || TO_CHAR(L_TOTAL_CNT);
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := '2';
         ERRBUF  := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_PREPAY_UNAPPLY',
                                         P_BIZ_KEY    => 'APPLY_NUM=' || NVL(P_APPLY_NUM, 'ALL'),
                                         P_REQUEST_ID => L_LOCK_REQUEST_ID,
                                         P_EXTRA_MSG  => 'HEC 预付款取消核销处理异常');
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
         -- 8. 异常出口也必须释放本请求锁
         BEGIN
            RELEASE_PREPAY_UNAPPLY_LOCK(P_INTERFACE_ID => NULL,
                                         P_RELEASE_MSG  => 'HEC 预付款取消核销异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常出口释放预付款取消核销锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PREPAY_UNAPPLY', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PREPAY_UNAPPLY;


END CUX_PROCESS_DOC_HEC_PREPAY_UNAPPLY_PKG;
/
