CREATE OR REPLACE PACKAGE "APPS"."CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 预付款发票业务流独立包。
   *                    从 CUX_PROCESS_DOC_HEC_PCK 阶段二拆分，
   *                    负责预付款发票锁定、生成 AP 预付款发票、验证与状态回写。
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-07-15  liguanhua        阶段二：从处理入口包拆出预付款发票流程。
   *     V1.1     2026-07-16  echizen_hua      预付款发票已导入后批控制清空失败不阻断，对齐应付发票口径，终态仍回写 COMPLETE。
   *     V1.2     2026-07-16  echizen_hua      AP发票导入成功即回写 COMPLETE；验证/付款计划仅后置，失败只记提示不回落状态。
   *     V1.3     2026-07-21  echizen_hua      后置创建付款计划传入统一 LOCK_REQUEST_ID
   *     V1.4     2026-12-28  echizen_hua      写入 AP_INVOICES_INTERFACE.ATTRIBUTE12 时，对公预付款单(ATTRIBUTE12='1')调用 CUX_PROCESS_DOC_HEC_UTIL_PKG.RESOLVE_INVOICE_PUB_PRI_FLAG 按供应商银行账户付款属性二次识别，对私('0')时自动更新发票弹性域公私标识，接口头表原值保持不变。
   *===============================================================*/

/*===============================================================
   *    Program Name:   PROCESS_PREPAY_INVOICE
   *    Author      :   echizen_hua
   *    Date        :   2026-05-06
   *    Purpose     :   处理 HEC 预付款发票中间表数据，生成并验证 AP 预付款发票
   *    PARAMETER   :   ITEM                           DESC
                        ERRBUF                         并发程序错误信息
                        RETCODE                        并发程序返回状态，0成功，2错误
                        P_COMPANY_CODE                 公司编码，可为空，传 ALL 等同为空；对应 HR_OPERATING_UNITS.SHORT_CODE
                        P_BATCH_NAME                   AP 发票批名
                        P_EMS_NAME                     EMS/HEC 用户名，可为空
                        P_CHECK_REQUEST_NUMBER         付款申请编号，传入时只处理单张预付款单据
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-05-06   echizen_hua     Creation
   *     V2.0     2026-07-15   liguanhua       阶段二：迁移到独立包
     ===============================================================*/
   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME   IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL);

   -- 以下方法同时供入口包包装与后续扩展调用

   PROCEDURE FREEZE_PREPAY_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2, X_MSG_DATA OUT NOCOPY VARCHAR2, X_LOCK_COUNT OUT NOCOPY NUMBER, P_COMPANY_CODE IN NUMBER, P_EMS_NAME IN VARCHAR2, P_CHECK_REQUEST_NUMBER IN VARCHAR2);

   PROCEDURE RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID IN NUMBER, P_RELEASE_MSG IN VARCHAR2);

   PROCEDURE UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID IN NUMBER, P_RETURN_STA IN VARCHAR2, P_RETURN_CODE IN VARCHAR2, P_RETURN_MES IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL, P_DO_COMMIT IN VARCHAR2 DEFAULT 'Y');

   PROCEDURE PROCESS_ONE_PREPAY_INVOICE(RETCODE OUT VARCHAR2, ERRBUF OUT VARCHAR2, P_ORG_ID IN NUMBER, P_CHECK_REQUEST_ID IN NUMBER, P_BATCH_NAME IN VARCHAR2, P_LOCK_REQUEST_ID IN NUMBER DEFAULT NULL);

END CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *    Program Name:   CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG
   *    Author      :   liguanhua
   *    Date        :   2026-07-15
   *    Purpose     :   HEC 预付款发票业务流实现。
   *===============================================================*/

   -- 1. 包名长度超过 30，G_PKG_NAME 使用 50 避免赋值溢出。
   G_PKG_NAME   CONSTANT VARCHAR2(50) := 'CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG';
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_DOC_SOURCE       CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_DOC_SOURCE;
   G_AP_IMPORT_SOURCE CONSTANT VARCHAR2(80) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_AP_IMPORT_SOURCE;
   G_STATUS_NEW             CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_NEW;
   G_STATUS_COMPLETE        CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_COMPLETE;
   G_STATUS_ERROR           CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_ERROR;
   G_STATUS_IMPORT_SUCCESS  CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_IMPORT_SUCCESS;
   G_STATUS_VALIDATE_FAILED CONSTANT VARCHAR2(30) := CUX_PROCESS_DOC_HEC_UTIL_PKG.G_STATUS_VALIDATE_FAILED;
   G_FK_PROXY_CODE  CONSTANT VARCHAR2(20) := 'N_HEC';

   FUNCTION GET_PREPAY_LOCK_REQUEST_ID RETURN NUMBER IS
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
   END GET_PREPAY_LOCK_REQUEST_ID;

   PROCEDURE UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID IN NUMBER,
                                          P_RETURN_STA       IN VARCHAR2,
                                          P_RETURN_CODE      IN VARCHAR2,
                                          P_RETURN_MES       IN VARCHAR2,
                                          P_LOCK_REQUEST_ID  IN NUMBER DEFAULT NULL,
                                          P_DO_COMMIT        IN VARCHAR2 DEFAULT 'Y') IS
      L_REQUEST_ID NUMBER := NVL(P_LOCK_REQUEST_ID, GET_PREPAY_LOCK_REQUEST_ID);
      L_ROW_COUNT  NUMBER := 0;
   -- UPDATE_PREPAY_INVOICE_STATUS 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '回写预付款发票处理中间表状态，CHECK_REQUEST_ID=' ||
              P_CHECK_REQUEST_ID || '，状态=' || P_RETURN_STA ||
              '，代码=' || P_RETURN_CODE ||
              '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_INVOICE',
                        P_STATUS => P_RETURN_STA,
                        P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS');

      -- 回写处理状态或调整标准表数据，并保留请求号与更新时间用于追溯。
      UPDATE CUX_CHECKS_REQUEST_H
         SET INT_STATUS       = P_RETURN_STA,
             INT_MES          = SUBSTRB(P_RETURN_MES, 1, 1000),
             INT_CODE         = P_RETURN_CODE,
             REQUEST_ID       = L_REQUEST_ID,
             LAST_UPDATE_DATE = SYSDATE,
             LAST_UPDATED_BY  = FND_GLOBAL.USER_ID
       WHERE CHECK_REQUEST_ID = P_CHECK_REQUEST_ID
         AND (P_LOCK_REQUEST_ID IS NULL OR
             (OBJECT_VERSION_NUMBER = 2 AND REQUEST_ID = L_REQUEST_ID));

      L_ROW_COUNT := SQL%ROWCOUNT;

      -- 执行当前业务步骤，后续根据返回结果继续处理。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票状态回写完成，影响行数=' || L_ROW_COUNT ||
              '，CHECK_REQUEST_ID=' || P_CHECK_REQUEST_ID, P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);

      IF L_ROW_COUNT = 0 THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票状态回写未命中记录，可能原因：记录非本请求锁定、已被释放或状态已变化；CHECK_REQUEST_ID=' ||
                 P_CHECK_REQUEST_ID ||
                 '，LOCK_REQUEST_ID=' || NVL(TO_CHAR(P_LOCK_REQUEST_ID), 'NONE'), P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 输出本次状态回写消息到并发日志，确保错误原因不只保存在接口表。
      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => P_RETURN_MES, P_PACKAGE_NAME => G_PKG_NAME);

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF NVL(P_DO_COMMIT, 'Y') = 'Y' THEN
         CUX_PROCESS_DOC_HEC_UTIL_PKG.COMMIT_STATUS(P_MODULE => 'UPDATE_PREPAY_INVOICE_STATUS',
                       P_REASON => '预付款发票状态回写');
      END IF;
   END UPDATE_PREPAY_INVOICE_STATUS;

   PROCEDURE FREEZE_PREPAY_INVOICE_DATA(X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                        X_MSG_DATA      OUT NOCOPY VARCHAR2,
                                        X_LOCK_COUNT    OUT NOCOPY NUMBER,
                                        P_COMPANY_CODE  IN NUMBER,
                                        P_EMS_NAME      IN VARCHAR2,
                                        P_CHECK_REQUEST_NUMBER IN VARCHAR2) IS
      L_API_NAME        CONSTANT VARCHAR2(30) := 'FREEZE_PREPAY_INVOICE_DATA';
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_LOCK_REQUEST_ID;
      L_ROWID_TBL       DBMS_SQL.VARCHAR2_TABLE;
      L_LOCK_ARRAY_SIZE NUMBER := 200;
      L_LOCK_LOOP_BOOL  BOOLEAN;
      PRAGMA AUTONOMOUS_TRANSACTION;

      -- CUX_CHECKS_REQUEST_H.ORG_ID 保存公司编码 SHORT_CODE；
      -- P_COMPANY_CODE 为空时锁定所有有效公司；P_EMS_NAME 非空时按 ERP_USER_ID 过滤；
      -- P_CHECK_REQUEST_NUMBER 为空时不按付款申请编号过滤。
      CURSOR CUR_LOCK_PREPAY IS
         SELECT H.ROWID ROW_ID
           FROM CUX_CHECKS_REQUEST_H H
          WHERE EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID)
            AND (P_COMPANY_CODE IS NULL OR H.ORG_ID = P_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR, G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED)
            AND (H.ERP_USER_ID = P_EMS_NAME OR P_EMS_NAME IS NULL)
            AND (H.CHECK_REQUEST_NUMBER = P_CHECK_REQUEST_NUMBER OR
                P_CHECK_REQUEST_NUMBER IS NULL)
            AND NVL(H.OBJECT_VERSION_NUMBER, 1) <> 2
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE8),
                   H.CHECK_NUMBER
          FOR UPDATE NOWAIT;
   -- FREEZE_PREPAY_INVOICE_DATA 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_LOCK_COUNT    := 0;
      X_MSG_DATA      := NULL;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始锁定 HEC 预付款发票头数据，P_COMPANY_CODE=' || P_COMPANY_CODE ||
              '，P_EMS_NAME=' || P_EMS_NAME ||
              '，P_CHECK_REQUEST_NUMBER=' || P_CHECK_REQUEST_NUMBER ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);

      -- 1. 先通过 FOR UPDATE NOWAIT 抢占可处理 NEW 记录，避免范围请求和指定条件请求重复处理。
      BEGIN
         L_ROWID_TBL.DELETE;
         OPEN CUR_LOCK_PREPAY;
         LOOP
            FETCH CUR_LOCK_PREPAY BULK COLLECT
               INTO L_ROWID_TBL LIMIT L_LOCK_ARRAY_SIZE;
            L_LOCK_LOOP_BOOL := CUR_LOCK_PREPAY%NOTFOUND;

            IF L_ROWID_TBL.COUNT > 0 THEN
               X_LOCK_COUNT := X_LOCK_COUNT + L_ROWID_TBL.COUNT;

               -- 2. 批量标记为本请求处理中；主处理游标只读取本请求 REQUEST_ID 锁定的数据。
               FORALL I IN L_ROWID_TBL.FIRST .. L_ROWID_TBL.LAST
                  UPDATE CUX_CHECKS_REQUEST_H H
                     SET H.OBJECT_VERSION_NUMBER = 2,
                         H.REQUEST_ID            = L_LOCK_REQUEST_ID,
                         H.INT_MES               = SUBSTRB('锁定处理中，请求ID=' || L_LOCK_REQUEST_ID, 1, 1000),
                         H.LAST_UPDATE_DATE      = SYSDATE,
                         H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID
                   WHERE H.ROWID = L_ROWID_TBL(I);

               L_ROWID_TBL.DELETE;
            END IF;

            -- 3. 分批循环直到游标取完，控制一次性锁定数据量。
            EXIT WHEN L_LOCK_LOOP_BOOL;
         END LOOP;

         CLOSE CUR_LOCK_PREPAY;
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            IF CUR_LOCK_PREPAY%ISOPEN THEN
               CLOSE CUR_LOCK_PREPAY;
            END IF;

            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_MSG_DATA := CASE
                             -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                             WHEN SQLCODE = -54 THEN
                              '锁定 HEC 预付款发票头数据报错：数据正在被其他请求处理，请稍后重试，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                             ELSE
                              '锁定 HEC 预付款发票头数据报错，错误：' || SQLERRM || '-' ||
                              DBMS_UTILITY.FORMAT_ERROR_BACKTRACE
                          END;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => X_MSG_DATA, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
            ROLLBACK;
            RETURN;
      END;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '锁定 HEC 预付款发票头数据完成，锁定记录数=' || X_LOCK_COUNT, P_MODULE => L_API_NAME, P_PACKAGE_NAME => G_PKG_NAME);
   END FREEZE_PREPAY_INVOICE_DATA;

   PROCEDURE RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID IN NUMBER,
                                         P_RELEASE_MSG      IN VARCHAR2) IS
      L_LOCK_REQUEST_ID NUMBER := GET_PREPAY_LOCK_REQUEST_ID;
      PRAGMA AUTONOMOUS_TRANSACTION;
   -- RELEASE_PREPAY_INVOICE_LOCK 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款发票头锁定，CHECK_REQUEST_ID=' ||
              NVL(TO_CHAR(P_CHECK_REQUEST_ID), 'ALL') ||
              '，LOCK_REQUEST_ID=' || L_LOCK_REQUEST_ID, P_MODULE => 'RELEASE_PREPAY_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);

      -- 只释放当前请求 REQUEST_ID 锁定的记录；已处理成 COMPLETE/ERROR 的业务结果不被解锁信息覆盖。
      UPDATE CUX_CHECKS_REQUEST_H H
         SET H.OBJECT_VERSION_NUMBER = 1,
             H.INT_MES               = CASE
                                           WHEN H.INT_STATUS = G_STATUS_NEW THEN
                                            SUBSTRB(P_RELEASE_MSG, 1, 1000)
                                           ELSE
                                            H.INT_MES
                                        END,
             H.LAST_UPDATE_DATE      = SYSDATE,
             H.LAST_UPDATED_BY       = FND_GLOBAL.USER_ID
       WHERE (P_CHECK_REQUEST_ID IS NULL OR
             H.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID)
         AND H.OBJECT_VERSION_NUMBER = 2
         AND H.REQUEST_ID = L_LOCK_REQUEST_ID;

      -- 提交当前自治事务或单据处理结果，固化状态回写和锁释放。
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         -- 回滚当前单据未完成的 DML，防止部分写入造成数据不一致。
         ROLLBACK;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '释放 HEC 预付款发票头锁失败：' || SQLCODE || SQLERRM ||
                 '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'RELEASE_PREPAY_INVOICE_LOCK', P_PACKAGE_NAME => G_PKG_NAME);
   END RELEASE_PREPAY_INVOICE_LOCK;

   /*===============================================================
     Program Name:   PROCESS_ONE_PREPAY_INVOICE
     Author      :   liguanhua
     Created     :   2026-07-15
     Purpose     :   处理单张 HEC 预付款申请单，生成 AP 预付款发票、验证并触发付款计划创建
     Parameters  :
                  out    RETCODE             -- 处理返回状态（0成功，2错误）
                  out    ERRBUF              -- 处理返回错误信息
                  in     P_ORG_ID            -- EBS 业务实体组织 ID
                  in     P_CHECK_REQUEST_ID  -- 预付款中间表头 ID（CUX_CHECKS_REQUEST_H.CHECK_REQUEST_ID）
                  in     P_BATCH_NAME        -- AP 批名称
                  in     P_LOCK_REQUEST_ID   -- 锁定请求 ID（可选，默认自动获取）
     Return      :   无
     Description :   校验预付款数据完整性，调用标准 API 导入 AP 预付款发票；
                     对公预付款单写入 AP 发票弹性域 ATTRIBUTE12 前按供应商银行账户付款属性二次识别。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-15   liguanhua         Creation
     V1.4      2026-12-28   echizen_hua       对公预付款单按供应商银行账户付款属性二次识别发票弹性域公私标识(ATTRIBUTE12)
   ===============================================================*/
   PROCEDURE PROCESS_ONE_PREPAY_INVOICE(RETCODE            OUT VARCHAR2,
                                        ERRBUF             OUT VARCHAR2,
                                        P_ORG_ID           IN NUMBER,
                                        P_CHECK_REQUEST_ID IN NUMBER,
                                        P_BATCH_NAME       IN VARCHAR2,
                                        P_LOCK_REQUEST_ID  IN NUMBER DEFAULT NULL) IS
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
      -- 2026-08-19 抵充货款(DEDPAY)预付发票：按供应商名称匹配的客户编码，写 ATTRIBUTE15
      L_DEDPAY_CUSTOMER_CODE  VARCHAR2(30);
      L_DEDPAY_MATCH_MSG      VARCHAR2(1000);
      L_INVOICE_ATTRIBUTE12   VARCHAR2(150);   -- V1.4 写入 AP 预付款发票头的公私标识（对公单按银行账户付款属性二次识别）
      V_VENDOR_TERMS_ID       NUMBER;
      V_PAYMENT_METHOD_CODE   VARCHAR2(30);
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
      V_AP_INVOICE_DATE       DATE;
      V_AP_BATCH_ID           AP_INVOICES_ALL.BATCH_ID%TYPE;
      V_LINE_NUMBER           NUMBER;
      V_EXCHANGE_RATE         NUMBER;
      V_EXCHANGE_DATE         DATE;
      V_EXCHANGE_RATE_TYPE    VARCHAR2(30);
      V_DOC_CATEGORY_CODE     VARCHAR2(30);
      V_ERROR_CODE            VARCHAR2(50);
      V_ERROR_MSG             VARCHAR2(1000);
      V_RETCODE               VARCHAR2(50);
      V_INVOICE_NUMBER        AP_INVOICES_ALL.INVOICE_NUM%TYPE;
      X_RETURN_STATUS         VARCHAR2(1);
      X_RETURN_MSG            VARCHAR2(2000);
      X_ERR_COUNT             NUMBER;
      L_ACCOUNTING_SUBJECT    VARCHAR2(30);
      L_CASH_NUMBER           VARCHAR2(100);
      L_BUSINESS_CASH         VARCHAR2(100);
      L_HEADER_CASH_NUMBER    VARCHAR2(100);
      L_HEADER_BUSINESS_CASH  VARCHAR2(100);
      L_MULTI_CASH_DIFF       BOOLEAN;         -- 多行现金流或事业部是否存在差异标记
      X_VENDOR_ID             NUMBER;
      X_VENDOR_SITE_ID        NUMBER;
      L_VENDOR_ID             NUMBER;
      L_VENDOR_SITE_ID        NUMBER;
      L_PREPAY_CREATED_BY     NUMBER;          -- AP 接口 CREATED_BY，按预付款头 ERP_USER_ID 解析
      L_USER_ERROR_MSG        VARCHAR2(4000);  -- 费控用户编码解析失败原因
      L_BATCH_CONTROL_WARN    VARCHAR2(1000);  -- AP 发票已导入后批控制清空失败提示，不阻断后续流程
      ERROR1_EXP EXCEPTION;

      -- CUX_CHECKS_REQUEST_H.ORG_ID 保存 HR_OPERATING_UNITS.SHORT_CODE；
      -- P_ORG_ID 仍为主处理按公司编码映射出的 EBS ORGANIZATION_ID，供 AP 标准接口使用。
      -- 单张处理只读取本请求传入的 CHECK_REQUEST_ID，确保主流程加锁后逐单处理不会串单。
      CURSOR C_PREPAY_H IS
         SELECT H.CHECK_REQUEST_ID,
                H.CHECK_REQUEST_NUMBER,
                H.CHECK_NUMBER,
                H.PAYMENT_TYPE,
                H.PAYMENT_TYPE_DESC,
                H.CHECK_ID,
                H.EXPORT_FLAG,
                H.MODULE_FLAG,
                H.VENDOR_ID,
                H.VENDOR_CODE,
                H.VENDOR_NAME,
                H.VENDOR_SITE_ID,
                H.VENDOR_ADDRESS,
                H.AMOUNT,
                H.CURRENCY_CODE,
                NVL(H.CHECK_DATE, SYSDATE) CHECK_DATE,
                H.GL_DATE,
                H.INVOICE_NUM,
                H.STATUS,
                H.REMARK,
                P_ORG_ID ORG_ID,
                H.ORG_ID SHORT_CODE,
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
                H.OPP_NAME,
                H.OPP_ACCOUNT_CODE,
                H.ERP_BANK_PARTY_ID,
                H.ERP_BRANCH_PARTY_ID,
                H.ERP_USER_ID,
                H.OPP_ACCOUNT_NAME,
                H.OPP_ACCOUNT_BANK,
                H.OPP_PROVINCE,
                H.OPP_CITY,
                H.ACCOUNT_FLAG,
                H.INTERFACE_ID,
                H.PROXY_USER,
                H.EMS_CHECK_ID,
                H.EMS_CHECK_NUM,
                H.INT_STATUS,
                H.SOURCE,
                H.ATTRIBUTE17,
                H.ATTRIBUTE18
          FROM CUX_CHECKS_REQUEST_H H
          WHERE H.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR, G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED)
            AND EXISTS (SELECT 1
                          FROM HR_OPERATING_UNITS HOU
                         -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
                         WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
                           AND HOU.ORGANIZATION_ID = P_ORG_ID)
         ORDER BY CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE8),
                  H.CHECK_NUMBER;

      -- 预付款发票行用于写入 AP 开放接口行，金额汇总必须与头金额一致。
      -- 行维度保留 HEC 传入的弹性域字段，后续作为 AP 发票行属性追溯来源。
      CURSOR C_PREPAY_L(P_CHECK_ID NUMBER) IS
         SELECT ROWNUM NO,
                L.ROWID LINE_ROWID,
                L.CHECK_REQUEST_ID,
                L.SOURCE_LINE_ID,
                L.INVOICE_ID,
                L.INVOICE_NUM,
                L.PAYMENT_NUM,
                L.AMOUNT,
                L.PAYMENT_AMOUNT,
                L.VENDOR_ID,
                L.REMARK,
                P_ORG_ID ORG_ID,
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
                L.VENDOR_SITE_ID,
                L.ERP_BATCH_NAME,
                L.DETAIL_BUDGET_ITEM,
                L.PROCESS_STATUS,
                L.PROCESS_MSG,
                L.INTERFACE_ID
           FROM CUX_CHECKS_REQUEST_L L
          WHERE L.CHECK_REQUEST_ID = P_CHECK_ID;

      /*===============================================================
        Program Name:   UPDATE_PREPAY_LINE_STATUS
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   回写预付款发票行处理状态
        Parameters  :
                     in     P_LINE_ROWID      -- 预付款发票行 ROWID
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
      PROCEDURE UPDATE_PREPAY_LINE_STATUS(P_LINE_ROWID     IN ROWID,
                                          P_PROCESS_STATUS IN VARCHAR2,
                                          P_PROCESS_MSG    IN VARCHAR2) IS
      BEGIN
         -- 1. 回写当前预付款发票行状态，成功状态随主事务提交，失败状态使用自治事务单独保留。
         UPDATE CUX_CHECKS_REQUEST_L L
            SET L.PROCESS_STATUS   = P_PROCESS_STATUS,
                L.PROCESS_MSG      = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE = SYSDATE,
                L.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID
          WHERE L.ROWID = P_LINE_ROWID;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '回写预付款发票行处理状态，ROWID=' ||
                     ROWIDTOCHAR(P_LINE_ROWID) || '，PROCESS_STATUS=' ||
                     P_PROCESS_STATUS || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'UPDATE_PREPAY_LINE_STATUS',
            P_PACKAGE_NAME => G_PKG_NAME);
      END UPDATE_PREPAY_LINE_STATUS;

      /*===============================================================
        Program Name:   SAVE_PREPAY_LINE_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存预付款发票行级处理错误
        Parameters  :
                     in     P_LINE_ROWID   -- 预付款发票行 ROWID
                     in     P_PROCESS_MSG  -- 行级错误信息
        Return      :   无
        Description :   行级校验或接口写入失败后，主事务会 ROLLBACK；
                        本过程使用自治事务保留 PROCESS_STATUS/PROCESS_MSG。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID  IN ROWID,
                                       P_PROCESS_MSG IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 独立回写错误行，保证生成预付款发票主流程回滚后仍能追溯行级失败原因。
         UPDATE_PREPAY_LINE_STATUS(P_LINE_ROWID     => P_LINE_ROWID,
                                   P_PROCESS_STATUS => G_STATUS_ERROR,
                                   P_PROCESS_MSG    => P_PROCESS_MSG);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '回写预付款发票行错误失败，ROWID=' ||
                        ROWIDTOCHAR(P_LINE_ROWID) || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_PREPAY_LINE_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_PREPAY_LINE_ERROR;

      /*===============================================================
        Program Name:   SAVE_PREPAY_LINES_ERROR
        Author      :   echizen_hua
        Created     :   2026-06-16
        Purpose     :   独立保存预付款发票未完成行的错误
        Parameters  :
                     in     P_CHECK_REQUEST_ID -- 预付款发票头请求 ID
                     in     P_PROCESS_MSG      -- 行级错误信息
        Return      :   无
        Description :   当预付款发票未生成任何 AP 接口行时，批量回写仍未完成的行；
                        使用自治事务避免主流程回滚导致行级错误丢失。
        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-06-16   echizen_hua       Creation
      ===============================================================*/
      PROCEDURE SAVE_PREPAY_LINES_ERROR(P_CHECK_REQUEST_ID IN NUMBER,
                                        P_PROCESS_MSG      IN VARCHAR2) IS
         PRAGMA AUTONOMOUS_TRANSACTION;
      BEGIN
         -- 1. 仅回写未成功行，避免覆盖已确认生成 AP 接口行的 COMPLETE 状态。
         UPDATE CUX_CHECKS_REQUEST_L L
            SET L.PROCESS_STATUS   = G_STATUS_ERROR,
                L.PROCESS_MSG      = SUBSTRB(P_PROCESS_MSG, 1, 4000),
                L.LAST_UPDATE_DATE = SYSDATE,
                L.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID
          WHERE L.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID
            AND NVL(L.PROCESS_STATUS, G_STATUS_NEW) <> G_STATUS_COMPLETE;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
            P_MSG => '批量回写预付款发票行错误，CHECK_REQUEST_ID=' ||
                     P_CHECK_REQUEST_ID || '，更新行数=' || SQL%ROWCOUNT,
            P_MODULE => 'SAVE_PREPAY_LINES_ERROR',
            P_PACKAGE_NAME => G_PKG_NAME);
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            ROLLBACK;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(
               P_MSG => '批量回写预付款发票行错误失败，CHECK_REQUEST_ID=' ||
                        P_CHECK_REQUEST_ID || '，错误：' || SQLCODE || SQLERRM,
               P_MODULE => 'SAVE_PREPAY_LINES_ERROR',
               P_PACKAGE_NAME => G_PKG_NAME);
      END SAVE_PREPAY_LINES_ERROR;
   -- PROCESS_ONE_PREPAY_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
   BEGIN
      RETCODE := '0';
      ERRBUF  := NULL;

      -- 设置当前 AP 业务实体上下文，供 AP 标准接口和后续视图按 OU 取数。
      DBMS_APPLICATION_INFO.SET_CLIENT_INFO(P_ORG_ID);

      FOR R_PREPAY_H IN C_PREPAY_H LOOP
         -- 初始化本张预付款发票的供应商、地点和发票号变量。
         V_AP_BATCH_ID          := NULL;
         L_HEADER_CASH_NUMBER   := NULL;
         L_HEADER_BUSINESS_CASH := NULL;
         L_MULTI_CASH_DIFF      := FALSE;
         -- HEC 预付款发票号使用 EMS_CHECK_NUM 进入 AP_INVOICES_INTERFACE.INVOICE_NUM。
         L_VENDOR_ID       := R_PREPAY_H.VENDOR_ID;
         L_VENDOR_SITE_ID  := R_PREPAY_H.VENDOR_SITE_ID;
         V_INVOICE_NUMBER  := R_PREPAY_H.EMS_CHECK_NUM;
         V_PAYMENT_METHOD_CODE := NULL;
         V_DOC_CATEGORY_CODE   := NULL;
         L_PREPAY_CREATED_BY := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_USER_ID(R_PREPAY_H.ERP_USER_ID,
                                            L_USER_ERROR_MSG);
         IF L_PREPAY_CREATED_BY IS NULL THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := NVL(L_USER_ERROR_MSG,
                                '费控用户编码未匹配当前有效 EBS 用户，ERP_USER_ID=' ||
                                R_PREPAY_H.ERP_USER_ID || '，请检查人员是否维护 FND_USER');
            RAISE ERROR1_EXP;
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款发票，CHECK_REQUEST_ID=' ||
                 R_PREPAY_H.CHECK_REQUEST_ID || '，CHECK_REQUEST_NUMBER=' ||
                 R_PREPAY_H.CHECK_REQUEST_NUMBER || '，EMS_CHECK_NUM=' ||
                 R_PREPAY_H.EMS_CHECK_NUM, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '开始处理 HEC 预付款发票:' || R_PREPAY_H.CHECK_REQUEST_NUMBER, P_PACKAGE_NAME => G_PKG_NAME);

         -- 1.1 生成预付款标准发票前，必须确认费控已传入待处理付款计划。
         CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.VALIDATE_PAYMENT_SCHEDULE_EXISTS(P_BIZ_NUM       => R_PREPAY_H.CHECK_REQUEST_NUMBER,
                                          P_DOC_TYPE      => 'PREPAY_INVOICE',
                                          X_RETURN_STATUS => X_RETURN_STATUS,
                                          X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1043';
            V_ERROR_MSG  := SUBSTRB(X_RETURN_MSG, 1, 1000);
            RAISE ERROR1_EXP;
         END IF;

         -- 2.1 员工/对私付款如果未传供应商，需要先按员工信息创建/获取 EBS 员工供应商。
         --     兼容原 N_HEC 代理人判断，同时按 ATTRIBUTE12/ACCOUNT_FLAG=0 识别员工/对私预付款。
         IF (R_PREPAY_H.PROXY_USER = G_FK_PROXY_CODE OR
            NVL(TRIM(R_PREPAY_H.ATTRIBUTE12), '#') = '0' OR
            NVL(TRIM(R_PREPAY_H.ACCOUNT_FLAG), '#') = '0') AND L_VENDOR_ID IS NULL THEN
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款员工/对私供应商未传 VENDOR_ID，开始创建/补齐员工供应商，CHECK_REQUEST_NUMBER=' ||
                    R_PREPAY_H.CHECK_REQUEST_NUMBER || '，PROXY_USER=' || R_PREPAY_H.PROXY_USER || '，ATTRIBUTE12=' ||
                    R_PREPAY_H.ATTRIBUTE12 || '，ACCOUNT_FLAG=' || R_PREPAY_H.ACCOUNT_FLAG,
                    P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE',
                    P_PACKAGE_NAME => G_PKG_NAME);

            CUX_AP_PAYMENT_SCHEDULE_PKG.CREATE_EMPLOYEE_SUPPLIER(X_RETURN_STATUS    => X_RETURN_STATUS,
                                                                 X_RETURN_MSG       => X_RETURN_MSG,
                                                                 X_ERR_COUNT        => X_ERR_COUNT,
                                                                 X_VENDOR_ID        => X_VENDOR_ID,
                                                                 X_VENDOR_SITE_ID   => X_VENDOR_SITE_ID,
                                                                 P_ORG_ID           => R_PREPAY_H.ORG_ID,
                                                                 P_EMPLOYER_NO      => R_PREPAY_H.VENDOR_CODE,
                                                                 P_EMPLOYER_NAME    => R_PREPAY_H.VENDOR_NAME,
                                                                 P_VENDOR_SITE_CODE => R_PREPAY_H.VENDOR_ADDRESS,
                                                                 P_BANK_ID          => R_PREPAY_H.ERP_BANK_PARTY_ID,
                                                                 P_BRANCH_ID        => R_PREPAY_H.ERP_BRANCH_PARTY_ID,
                                                                 P_BANK_ACCOUNT     => NVL(R_PREPAY_H.OPP_ACCOUNT_CODE,
                                                                                           R_PREPAY_H.ATTRIBUTE4));

            IF X_RETURN_STATUS = 'S' THEN
               L_VENDOR_ID      := X_VENDOR_ID;
               L_VENDOR_SITE_ID := X_VENDOR_SITE_ID;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '员工供应商创建成功，VENDOR_ID=' || L_VENDOR_ID ||
                       '，VENDOR_SITE_ID=' || L_VENDOR_SITE_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
            ELSE
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1000';
               V_ERROR_MSG  := SUBSTRB(NVL(X_RETURN_MSG,
                                           '员工供应商创建/补齐失败，请检查员工、供应商地点或银行账号信息'),
                                      1,
                                      250);
               RAISE ERROR1_EXP;
            END IF;
         END IF;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始验证预付款发票数据合法性，CHECK_REQUEST_ID=' ||
                 R_PREPAY_H.CHECK_REQUEST_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 获取 OU 对应的帐套、币种和会计科目结构，后续会计期、币种和导入接口都依赖该信息。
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

         -- 校验 GL_DATE 所在 AP 会计期必须打开，否则开放接口导入后也无法成功验证。
         BEGIN
            SELECT GPS.PERIOD_NAME
              INTO V_PERIOD_NAME
              FROM GL_PERIOD_STATUSES GPS,
                   FND_APPLICATION FA
             WHERE GPS.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
               AND GPS.APPLICATION_ID = FA.APPLICATION_ID
               AND GPS.CLOSING_STATUS = 'O'
               AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
               AND TRUNC(R_PREPAY_H.GL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE;
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1006';
               V_ERROR_MSG  := '当前日期所在的AP会计期未打开.';
               RAISE ERROR1_EXP;
         END;

         -- 已导入或验证失败状态不重复写开放接口，直接回查 AP 发票后继续验证。
         IF R_PREPAY_H.INT_STATUS IN
            (G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED) THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.INVOICE_DATE,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_INVOICE_DATE,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_PREPAY_H.EMS_CHECK_NUM
                  AND AIA.ORG_ID = P_ORG_ID
                  AND AIA.SOURCE = G_AP_IMPORT_SOURCE;
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票已标记导入成功但未回查到正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票已标记导入成功但回查到多张正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            -- 2.1 已存在正式 AP 发票：导入成功口径即为 COMPLETE，后续验证/付款计划仅后置处理。
            V_RETCODE    := G_STATUS_COMPLETE;
            V_ERROR_CODE := '0';
            V_ERROR_MSG  := '预付款发票已导入 AP，AP发票ID=' || V_AP_INVOICE_ID;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG || '，继续执行后置验证和付款计划',
                                                 P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                         P_RETURN_STA       => G_STATUS_COMPLETE,
                                         P_RETURN_CODE      => V_ERROR_CODE,
                                         P_RETURN_MES       => V_ERROR_MSG,
                                         P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                         P_DO_COMMIT        => 'Y');
         ELSE
            -- 同一 OU、同一供应商下 EMS_CHECK_NUM 作为 AP 预付款发票号不允许重复。
            -- 该校验用于提前拦截重复导入，比标准接口报错更清晰。
         SELECT COUNT(1)
           INTO V_COUNT
           FROM AP_INVOICES_ALL AIA
          WHERE AIA.ORG_ID = P_ORG_ID
            AND AIA.VENDOR_ID = L_VENDOR_ID
            AND AIA.INVOICE_NUM = R_PREPAY_H.EMS_CHECK_NUM;

         IF V_COUNT > 0 THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1027';
            V_ERROR_MSG  := '当前供应商预付发票编码已经存在.';
            RAISE ERROR1_EXP;
         END IF;

         -- 校验供应商主数据有效性，同时取得供应商编码和名称写入 AP 开放接口头。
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

         -- 校验供应商地点属于当前 OU，避免跨业务实体错误导入供应商地点。
         BEGIN
            SELECT VENDOR_SITE_CODE
              INTO V_VENDOR_SITE_CODE
              FROM PO_VENDOR_SITES_ALL
             WHERE VENDOR_ID = L_VENDOR_ID
               AND ORG_ID = R_PREPAY_H.ORG_ID
               AND VENDOR_SITE_ID = L_VENDOR_SITE_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1017';
               V_ERROR_MSG  := '供应商地点' || L_VENDOR_SITE_ID || '不正确';
               RAISE ERROR1_EXP;
         END;

         -- 取得供应商地点付款条件，写入 AP 发票头 TERMS_ID，保持与供应商地点默认规则一致。
         BEGIN
            SELECT PVSA.TERMS_ID
              INTO V_VENDOR_TERMS_ID
              FROM PO_VENDOR_SITES_ALL PVSA
             WHERE (PVSA.INACTIVE_DATE IS NULL OR
                   TRUNC(PVSA.INACTIVE_DATE) > TRUNC(SYSDATE))
               AND PVSA.VENDOR_ID = L_VENDOR_ID
               AND PVSA.VENDOR_SITE_ID = L_VENDOR_SITE_ID;
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1028';
               V_ERROR_MSG  := '查找供应商付款条件ID时出错.';
               RAISE ERROR1_EXP;
         END;

         -- 预付款头金额必须等于行金额合计，防止 AP 开放接口头行金额不一致。
         SELECT SUM(NVL(L.AMOUNT, 0))
           INTO V_AMOUNT_SUM
           FROM CUX_CHECKS_REQUEST_L L
          WHERE L.CHECK_REQUEST_ID = R_PREPAY_H.CHECK_REQUEST_ID;

         IF V_AMOUNT_SUM != R_PREPAY_H.AMOUNT THEN
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1015';
            V_ERROR_MSG  := '发票头金额与行汇总金额不相等.';
            RAISE ERROR1_EXP;
         END IF;

         -- 外币预付款需要带入汇率日期和汇率类型；本位币则不传汇率相关字段。
         IF R_PREPAY_H.CURRENCY_CODE <> V_BASE_CURRENCY_CODE THEN
            V_EXCHANGE_RATE      := NULL;
            V_EXCHANGE_DATE      := R_PREPAY_H.GL_DATE;
            V_EXCHANGE_RATE_TYPE := 'Corporate';
         ELSE
            V_EXCHANGE_RATE      := NULL;
            V_EXCHANGE_DATE      := NULL;
            V_EXCHANGE_RATE_TYPE := NULL;
         END IF;

         SELECT AP_INVOICES_INTERFACE_S.NEXTVAL
           INTO V_IFACE_INVOICE_ID
           FROM DUAL;

         -- 按 HEC 预付款行写入 AP_INVOICE_LINES_INTERFACE。
         -- 预付款分配账户优先取供应商地点 PREPAY_CODE_COMBINATION_ID，取不到再使用系统参数。
         V_LINE_NUMBER := 0;
         FOR R_PREPAY_L IN C_PREPAY_L(R_PREPAY_H.CHECK_REQUEST_ID) LOOP
            /**
             * @Description
                v1.1 2026-05-07 16:10:00 预付款分配科目改为确定性兜底；
                                        优先取供应商地点 PREPAY_CODE_COMBINATION_ID，
                                        为空时再取系统参数，避免原 UNION ALL + ROWNUM 逻辑取值不稳定。
             * @Author echizen_hua
             * @Date 2026-05-07 16:10:00
             **/
            BEGIN
               SELECT PVS.PREPAY_CODE_COMBINATION_ID
                 INTO V_CODE_COMBINATION_ID
                 FROM PO_VENDOR_SITES_ALL PVS
                WHERE PVS.VENDOR_SITE_ID = L_VENDOR_SITE_ID
                  AND PVS.PREPAY_CODE_COMBINATION_ID IS NOT NULL;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  BEGIN
                     SELECT FSP.PREPAY_CODE_COMBINATION_ID
                       INTO V_CODE_COMBINATION_ID
                       FROM FINANCIALS_SYSTEM_PARAMETERS FSP
                      WHERE FSP.ORG_ID = R_PREPAY_H.ORG_ID
                        AND FSP.PREPAY_CODE_COMBINATION_ID IS NOT NULL;
                  -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
                  EXCEPTION
                     WHEN NO_DATA_FOUND THEN
                        V_RETCODE    := G_STATUS_ERROR;
                        V_ERROR_CODE := '1029';
                        V_ERROR_MSG  := '未找到预付款分配科目，VENDOR_SITE_ID=' ||
                                        L_VENDOR_SITE_ID || '，ORG_ID=' ||
                                        R_PREPAY_H.ORG_ID;
                        SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID  => R_PREPAY_L.LINE_ROWID,
                                               P_PROCESS_MSG => V_ERROR_MSG);
                        RAISE ERROR1_EXP;
                  END;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '确定预付款分配科目成功，CHECK_REQUEST_ID=' ||
                    R_PREPAY_H.CHECK_REQUEST_ID ||
                    '，VENDOR_SITE_ID=' || L_VENDOR_SITE_ID ||
                    '，ORG_ID=' || R_PREPAY_H.ORG_ID ||
                    '，DIST_CODE_COMBINATION_ID=' || V_CODE_COMBINATION_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 1.3 预付款行必须取得唯一现金流量和事业部（逐行强校验映射存在性，未维护报错）。
            BEGIN
               SELECT GCC.SEGMENT3 INTO L_ACCOUNTING_SUBJECT
                 FROM GL_CODE_COMBINATIONS GCC
                WHERE GCC.CODE_COMBINATION_ID = V_CODE_COMBINATION_ID;
               SELECT CAC.CASH_NUMBER INTO L_CASH_NUMBER
                 FROM CUX_ACCOUNT_CASH_RELATION CAC
                WHERE CAC.ACCOUNTING_SUBJECT = L_ACCOUNTING_SUBJECT
                  AND R_PREPAY_L.ATTRIBUTE1 IS NOT NULL
                  AND TRIM(CAC.ATTRIBUTE1) = TRIM(R_PREPAY_L.ATTRIBUTE1);
               SELECT CBC.BUSINESS_CASH INTO L_BUSINESS_CASH
                 FROM CUX_BUSINESS_CASH_RELATION CBC
                WHERE CBC.BUSINESS_SUBJECT = R_PREPAY_L.ATTRIBUTE2;
            EXCEPTION
               WHEN NO_DATA_FOUND OR TOO_MANY_ROWS THEN
                  V_RETCODE := G_STATUS_ERROR;
                  V_ERROR_CODE := '1038';
                  V_ERROR_MSG := '未获取到唯一预付款事业部或现金流量，科目=' || NVL(L_ACCOUNTING_SUBJECT, '空') ||
                                 '，费用类型=' || NVL(R_PREPAY_L.ATTRIBUTE1, '空') || '，COA事业部=' || NVL(R_PREPAY_L.ATTRIBUTE2, '空');
                  SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID => R_PREPAY_L.LINE_ROWID, P_PROCESS_MSG => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
            END;
            IF L_HEADER_CASH_NUMBER IS NULL THEN
               L_HEADER_CASH_NUMBER   := L_CASH_NUMBER;
               L_HEADER_BUSINESS_CASH := L_BUSINESS_CASH;
            ELSIF L_HEADER_CASH_NUMBER <> L_CASH_NUMBER OR L_HEADER_BUSINESS_CASH <> L_BUSINESS_CASH THEN
               -- 多行现金流或事业部存在差异，允许正常生成发票，标记差异后发票头置空，由行分配行承载明细现金流
               L_MULTI_CASH_DIFF := TRUE;
            END IF;

            -- PROCESS_ONE_PREPAY_INVOICE 主处理开始，先设置默认返回值并进入当前业务节点。
            BEGIN
               V_LINE_NUMBER := V_LINE_NUMBER + 1;
               INSERT INTO AP_INVOICE_LINES_INTERFACE
                  (INVOICE_ID,
                   INVOICE_LINE_ID,
                   LINE_NUMBER,
                   LINE_TYPE_LOOKUP_CODE,
                   AMOUNT,
                   ACCOUNTING_DATE,
                   DESCRIPTION,
                   ATTRIBUTE1,
                   ATTRIBUTE2,
                   ATTRIBUTE3,
                   ATTRIBUTE4,
                   ATTRIBUTE5,
                   ATTRIBUTE6,
                   ATTRIBUTE7,
                   ATTRIBUTE8,
                   ATTRIBUTE9,
                   ATTRIBUTE10,
                   ATTRIBUTE11,
                   ATTRIBUTE12,
                   ATTRIBUTE13,
                   ATTRIBUTE14,
                   ATTRIBUTE15,
                   DIST_CODE_COMBINATION_ID,
                   LAST_UPDATED_BY,
                   LAST_UPDATE_DATE,
                   LAST_UPDATE_LOGIN,
                   CREATED_BY,
                   CREATION_DATE,
                   ORG_ID)
               VALUES
                  (V_IFACE_INVOICE_ID,
                   AP_INVOICE_LINES_INTERFACE_S.NEXTVAL,
                   V_LINE_NUMBER,
                   'ITEM',
                   R_PREPAY_L.AMOUNT,
                   R_PREPAY_H.GL_DATE,
                   SUBSTRB(R_PREPAY_L.REMARK, 1, 200),
                   R_PREPAY_L.ATTRIBUTE1,
                   R_PREPAY_L.ATTRIBUTE2,
                   R_PREPAY_L.ATTRIBUTE3,
                   R_PREPAY_L.ATTRIBUTE4,
                   R_PREPAY_L.ATTRIBUTE5,
                   R_PREPAY_L.ATTRIBUTE6,
                   R_PREPAY_L.ATTRIBUTE7,
                   R_PREPAY_L.ATTRIBUTE8,
                   R_PREPAY_L.ATTRIBUTE9,
                   R_PREPAY_L.ATTRIBUTE10,
                   R_PREPAY_L.ATTRIBUTE11,
                   R_PREPAY_L.ATTRIBUTE12,
                   R_PREPAY_L.ATTRIBUTE13,
                   R_PREPAY_L.ATTRIBUTE14,
                   R_PREPAY_L.ATTRIBUTE15,
                   V_CODE_COMBINATION_ID,
                   FND_GLOBAL.USER_ID,
                   SYSDATE,
                   FND_GLOBAL.USER_ID,
                   L_PREPAY_CREATED_BY,
                   SYSDATE,
                   R_PREPAY_H.ORG_ID);
            -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
            EXCEPTION
               WHEN OTHERS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1030';
                  V_ERROR_MSG  := '在写入记录到AP_INVOICE_LINES_INTERFACE中时出错.' ||
                                  SQLCODE || SQLERRM;
                  SAVE_PREPAY_LINE_ERROR(P_LINE_ROWID  => R_PREPAY_L.LINE_ROWID,
                                         P_PROCESS_MSG => V_ERROR_MSG);
                  RAISE ERROR1_EXP;
            END;

            UPDATE_PREPAY_LINE_STATUS(P_LINE_ROWID     => R_PREPAY_L.LINE_ROWID,
                                      P_PROCESS_STATUS => G_STATUS_COMPLETE,
                                      P_PROCESS_MSG    => '预付款发票行已生成 AP 接口行，AP接口行号=' ||
                                                          V_LINE_NUMBER);
         END LOOP;

         -- 2026-08-19 抵充货款(DEDPAY)预付发票：按供应商名称匹配客户编码写 ATTRIBUTE15，
         --   与应付抵充同口径，供后续生成收款单与虚拟支付使用；
         --   非 DEDPAY 单据保持原逻辑（ATTRIBUTE15 取 CRH.ATTRIBUTE14），行为不变。
         --   匹配为非阻断步骤：多码/无码时返回空，由财务复核补录，不影响发票生成。
         IF NVL(R_PREPAY_H.ATTRIBUTE10, '#') = 'DEDPAY' THEN
            CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG.GET_DEDPAY_CUSTOMER_CODE(P_VENDOR_NAME          => V_VENDOR_NAME,
                                                                          P_INVOICE_INTERFACE_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                                                          X_CUSTOMER_CODE        => L_DEDPAY_CUSTOMER_CODE,
                                                                          X_MATCH_MSG            => L_DEDPAY_MATCH_MSG);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG          => '预付抵充货款客户编码匹配：' ||
                                                                   NVL(L_DEDPAY_MATCH_MSG, 'NULL'),
                                                 P_PACKAGE_NAME => G_PKG_NAME);
         ELSE
            L_DEDPAY_CUSTOMER_CODE := NULL;
         END IF;

         -- 若多行现金流项目或事业部不一致，发票头现金流属性置空，由明细行及分配行承载
         IF L_MULTI_CASH_DIFF THEN
            L_HEADER_BUSINESS_CASH := NULL;
            L_HEADER_CASH_NUMBER   := NULL;
         END IF;

         -- 9.5 V1.4 2026-12-28 echizen_hua:
         --     对公预付款单(ATTRIBUTE12='1')写入 AP 发票弹性域前，按当前供应商及收款银行账号
         --     识别 EBS 银行账户付款属性(IBY_EXT_BANK_ACCOUNTS.ATTRIBUTE1)；若为对私('0')则更新为 '0'。
         --     仅影响 AP 发票头弹性域(AP_INVOICES_INTERFACE.ATTRIBUTE12)，接口头表 CUX_CHECKS_REQUEST_H.ATTRIBUTE12 原值保持不变。
         L_INVOICE_ATTRIBUTE12 := CUX_PROCESS_DOC_HEC_UTIL_PKG.RESOLVE_INVOICE_PUB_PRI_FLAG(
            P_ORIG_ATTR12      => R_PREPAY_H.ATTRIBUTE12,
            P_VENDOR_ID        => L_VENDOR_ID,
            P_VENDOR_SITE_ID   => L_VENDOR_SITE_ID,
            P_BANK_ACCOUNT_NUM => NVL(R_PREPAY_H.OPP_ACCOUNT_CODE, R_PREPAY_H.ATTRIBUTE4),
            P_BANK_PARTY_ID    => R_PREPAY_H.ERP_BANK_PARTY_ID,
            P_BRANCH_PARTY_ID  => R_PREPAY_H.ERP_BRANCH_PARTY_ID,
            P_DOC_NUM          => R_PREPAY_H.EMS_CHECK_NUM,
            P_PACKAGE_NAME     => G_PKG_NAME);

         -- 写入 AP_INVOICES_INTERFACE 头记录。
         -- GROUP_ID 使用本次接口发票 ID，后续调用 AP_IMPORT_INVOICES_PKG 时只拉取当前单据。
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
                ATTRIBUTE1,
                ATTRIBUTE2,
                ATTRIBUTE3,
                ATTRIBUTE4,
                ATTRIBUTE5,
                ATTRIBUTE6,
                ATTRIBUTE7,
                ATTRIBUTE8,
                ATTRIBUTE9,
                ATTRIBUTE10,
                ATTRIBUTE11,
                ATTRIBUTE12,
                ATTRIBUTE13,
                ATTRIBUTE14,
                ATTRIBUTE15)
            VALUES
               (V_IFACE_INVOICE_ID,
                R_PREPAY_H.EMS_CHECK_NUM,
                'PREPAYMENT',
                R_PREPAY_H.CHECK_DATE,
                L_VENDOR_ID,
                V_VENDOR_CODE,
                V_VENDOR_NAME,
                L_VENDOR_SITE_ID,
                V_VENDOR_SITE_CODE,
                R_PREPAY_H.AMOUNT,
                R_PREPAY_H.CURRENCY_CODE,
                V_EXCHANGE_RATE,
                V_EXCHANGE_RATE_TYPE,
                V_EXCHANGE_DATE,
                V_VENDOR_TERMS_ID,
                NULL,
                SUBSTRB(R_PREPAY_H.REMARK, 1, 200),
                SYSDATE,
                FND_GLOBAL.USER_ID,
                FND_GLOBAL.LOGIN_ID,
                SYSDATE,
                L_PREPAY_CREATED_BY,
                NULL,
                G_AP_IMPORT_SOURCE,
                V_IFACE_INVOICE_ID,
                FND_GLOBAL.CONC_REQUEST_ID,
                NVL(V_PAYMENT_METHOD_CODE, NULL),
                NULL,
                R_PREPAY_H.CHECK_DATE,
                R_PREPAY_H.CHECK_DATE,
                R_PREPAY_H.GL_DATE,
                R_PREPAY_H.ORG_ID,
                R_PREPAY_H.CHECK_DATE,
                V_DOC_CATEGORY_CODE,
                R_PREPAY_H.ATTRIBUTE1,
                TO_CHAR(R_PREPAY_H.ERP_BANK_PARTY_ID),
                TO_CHAR(R_PREPAY_H.ERP_BRANCH_PARTY_ID),
                R_PREPAY_H.ATTRIBUTE4,
                R_PREPAY_H.ATTRIBUTE5,
                NULL,
                NULL,
                R_PREPAY_H.ATTRIBUTE8,
                R_PREPAY_H.ATTRIBUTE9,
                R_PREPAY_H.ATTRIBUTE10,
                R_PREPAY_H.ATTRIBUTE13,
                -- V1.4 2026-12-28 echizen_hua: 公私标识取银行账户付款属性二次识别结果
                L_INVOICE_ATTRIBUTE12,
                L_HEADER_BUSINESS_CASH,
                L_HEADER_CASH_NUMBER,
                -- 2026-08-19 DEDPAY 单据写匹配到的客户编码，其余保持原口径
                NVL(L_DEDPAY_CUSTOMER_CODE, R_PREPAY_H.ATTRIBUTE14));
         -- 异常分支统一记录错误并回写状态，避免失败原因丢失。
         EXCEPTION
            WHEN OTHERS THEN
               V_RETCODE    := G_STATUS_ERROR;
               V_ERROR_CODE := '1030';
               V_ERROR_MSG  := '在写入记录到AP_INVOICES_INTERFACE中时出错.' ||
                               SQLCODE || SQLERRM;
                 RAISE ERROR1_EXP;
         END;

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票已写入 AP 开放接口，CHECK_REQUEST_ID=' ||
                 R_PREPAY_H.CHECK_REQUEST_ID || '，INTERFACE_INVOICE_ID=' ||
                 V_IFACE_INVOICE_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 调用 AP 标准导入逻辑生成正式 AP 预付款发票。
         -- P_GROUP_ID 绑定 V_IFACE_INVOICE_ID，保证单张处理失败不会影响同批其他单据。
         V_CREATE_INVOICES := AP_IMPORT_INVOICES_PKG.IMPORT_INVOICES(P_BATCH_NAME           => P_BATCH_NAME,
                                                                     P_GL_DATE              => NULL,
                                                                     P_HOLD_CODE            => NULL,
                                                                     P_HOLD_REASON          => NULL,
                                                                     P_COMMIT_CYCLES        => NULL,
                                                                     P_SOURCE               => G_AP_IMPORT_SOURCE,
                                                                     P_GROUP_ID             => V_IFACE_INVOICE_ID,
                                                                     P_ORG_ID               => NULL,
                                                                     P_CONC_REQUEST_ID      => FND_GLOBAL.CONC_REQUEST_ID,
                                                                     P_DEBUG_SWITCH         => NULL,
                                                                     P_BATCH_ERROR_FLAG     => V_BATCH_ERROR_FLAG,
                                                                     P_INVOICES_FETCHED     => V_INVOICES_FETCHED,
                                                                     P_INVOICES_CREATED     => V_INVOICES_CREATED,
                                                                     P_TOTAL_INVOICE_AMOUNT => R_PREPAY_H.AMOUNT,
                                                                     P_PRINT_BATCH          => V_PRINT_BATCH,
                                                                     P_CALLING_SEQUENCE     => NULL);

         -- 导入成功后按供应商、发票号和来源回查 AP 发票 ID，供后续付款计划和验证使用。
         IF V_CREATE_INVOICES AND V_INVOICES_CREATED != 0 THEN
            BEGIN
               SELECT AIA.INVOICE_ID,
                      AIA.INVOICE_DATE,
                      AIA.BATCH_ID
                 INTO V_AP_INVOICE_ID,
                      V_AP_INVOICE_DATE,
                      V_AP_BATCH_ID
                 FROM AP.AP_INVOICES_ALL AIA
                WHERE AIA.VENDOR_ID = L_VENDOR_ID
                  AND AIA.INVOICE_NUM = R_PREPAY_H.EMS_CHECK_NUM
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
                  V_ERROR_MSG  := '预付款发票导入成功后未回查到正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
               WHEN TOO_MANY_ROWS THEN
                  V_RETCODE    := G_STATUS_ERROR;
                  V_ERROR_CODE := '1025';
                  V_ERROR_MSG  := '预付款发票导入成功后回查到多张正式 AP 发票，发票号=' ||
                                  R_PREPAY_H.EMS_CHECK_NUM || '，VENDOR_ID=' ||
                                  L_VENDOR_ID || '，ORG_ID=' || P_ORG_ID;
                  RAISE ERROR1_EXP;
            END;

            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票导入回查成功，CHECK_REQUEST_ID=' ||
                    R_PREPAY_H.CHECK_REQUEST_ID ||
                    '，AP_INVOICE_ID=' || V_AP_INVOICE_ID ||
                    '，BATCH_ID=' || NVL(TO_CHAR(V_AP_BATCH_ID), 'NULL') ||
                    '，ORG_ID=' || P_ORG_ID, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

            -- 2.2 正式 AP 发票导入回查成功：中间表立即回写 COMPLETE，不等待验证和付款计划。
            V_RETCODE    := G_STATUS_COMPLETE;
            V_ERROR_CODE := '0';
            V_ERROR_MSG  := '预付款发票已导入 AP，AP发票ID=' || V_AP_INVOICE_ID;
            UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                         P_RETURN_STA       => G_STATUS_COMPLETE,
                                         P_RETURN_CODE      => V_ERROR_CODE,
                                         P_RETURN_MES       => V_ERROR_MSG,
                                         P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                         P_DO_COMMIT        => 'Y');
         ELSE
            V_RETCODE    := G_STATUS_ERROR;
            V_ERROR_CODE := '1025';
            V_ERROR_MSG  := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_ERROR_MSG(P_INVOICE_ID => V_IFACE_INVOICE_ID);
            IF V_ERROR_MSG IS NULL THEN
               V_ERROR_MSG := '发票创建失败,请在开放接口界面查看详细信息.';
            END IF;
            SAVE_PREPAY_LINES_ERROR(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                    P_PROCESS_MSG      => V_ERROR_MSG);
            RAISE ERROR1_EXP;
         END IF;

         END IF;

         -- 预付款发票到期日按发票日期更新，避免付款计划日期与发票日期不一致。
         CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.LOG_PAY_SCHEDULE_DML(P_ACTION      => 'UPDATE_PREPAY_DUE_DATE',
                              P_INVOICE_ID  => V_AP_INVOICE_ID,
                              P_AMOUNT      => NULL,
                              P_CONTEXT     => 'PROCESS_ONE_PREPAY_INVOICE');
         CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.BACKUP_PAY_SCHEDULE_BEFORE_DML(P_ACTION      => 'UPDATE_PREPAY_DUE_DATE',
                                        P_CONTEXT     => 'PROCESS_ONE_PREPAY_INVOICE',
                                        P_INVOICE_ID  => V_AP_INVOICE_ID,
                                        P_AMOUNT      => NULL);
         UPDATE AP_PAYMENT_SCHEDULES_ALL
            SET DUE_DATE = V_AP_INVOICE_DATE
          WHERE INVOICE_ID = V_AP_INVOICE_ID
            AND NVL(PAYMENT_STATUS_FLAG, 'N') <> 'Y';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '更新预付款发票到期日，INVOICE_ID=' || V_AP_INVOICE_ID ||
                 '，DUE_DATE=' || TO_CHAR(V_AP_INVOICE_DATE, 'YYYY-MM-DD') ||
                 '，更新行数=' || SQL%ROWCOUNT, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 16. 清空批控制数量和金额，避免标准导入生成的批控制值影响后续人工维护。
         -- 16.1 AP 发票已创建成功后，批控制清理失败只记录提示，不阻断后续 AP 验证与付款计划。
         --      COMPLETE 已在导入成功时回写，后置步骤不得回落状态。
         L_BATCH_CONTROL_WARN := NULL;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.CLEAR_AP_BATCH_CONTROL(P_BATCH_NAME    => P_BATCH_NAME,
                                P_ORG_ID        => P_ORG_ID,
                                P_BATCH_ID      => V_AP_BATCH_ID,
                                P_MODULE        => 'PROCESS_ONE_PREPAY_INVOICE',
                                X_RETURN_STATUS => X_RETURN_STATUS,
                                X_MSG_DATA      => X_RETURN_MSG);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            L_BATCH_CONTROL_WARN := SUBSTRB('AP批控制清空失败，继续执行发票验证和付款计划处理，错误：' ||
                                            NVL(X_RETURN_MSG, '未知错误'),
                                            1,
                                            1000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => L_BATCH_CONTROL_WARN,
                                                 P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => L_BATCH_CONTROL_WARN,
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
            X_RETURN_MSG    := NULL;
         END IF;

         -- 调用 AP 标准验证，预付款发票验证通过后应处于 UNPAID 且无挂起。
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

         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票验证结果，INVOICE_ID=' || V_AP_INVOICE_ID ||
                 '，APPROVAL_STATUS=' || V_APPROVAL_STATUS ||
                 '，HOLDS_COUNT=' || V_HOLDS_COUNT, P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

         -- 17. 导入成功后状态已是 COMPLETE；验证与付款计划均为后置处理，失败只追加提示，不回落状态。
         V_RETCODE    := G_STATUS_COMPLETE;
         V_ERROR_CODE := '0';
         V_ERROR_MSG  := '预付款发票已导入 AP，付款申请编号=' ||
                         R_PREPAY_H.CHECK_REQUEST_NUMBER ||
                         '，AP发票ID=' || V_AP_INVOICE_ID;

         -- 17.1 批控制提示保留在后置信息中。
         IF L_BATCH_CONTROL_WARN IS NOT NULL THEN
            V_ERROR_MSG := SUBSTRB(V_ERROR_MSG || '；后续处理提示：' || L_BATCH_CONTROL_WARN, 1, 1000);
         END IF;

         -- 17.2 AP 验证失败不回落 COMPLETE，仅记录提示后继续付款计划。
         IF NOT (NVL(V_HOLDS_COUNT, 0) = 0 AND V_APPROVAL_STATUS = 'UNPAID') THEN
            V_ERROR_MSG := SUBSTRB(V_ERROR_MSG ||
                                   '；AP验证未通过但仍保持COMPLETE，APPROVAL_STATUS=' ||
                                   NVL(V_APPROVAL_STATUS, '<空>') ||
                                   '，HOLDS_COUNT=' || NVL(TO_CHAR(V_HOLDS_COUNT), '0'),
                                   1,
                                   1000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG,
                                                 P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 17.3 后置创建/关联付款计划行；失败只记提示，不改变 COMPLETE。
         --      AP 发票号使用 EMS_CHECK_NUM；付款计划接口单号使用 CHECK_REQUEST_NUMBER。
         -- V1.3 2026-07-21 echizen_hua: 与核销/应付一致，传入预付包锁请求号，避免付款计划包锁号漂移写负 SID
         CUX_PROCESS_DOC_HEC_PAY_SCHEDULE_PKG.PROCESS_REIMB_PAYMENT_SCHEDULE(X_RETURN_STATUS    => X_RETURN_STATUS,
                                        X_RETURN_MSG       => X_RETURN_MSG,
                                        X_ERR_COUNT        => X_ERR_COUNT,
                                        P_COMPANY_CODE     => R_PREPAY_H.SHORT_CODE,
                                        P_ORG_ID           => P_ORG_ID,
                                        P_INVOICE_NUM      => R_PREPAY_H.EMS_CHECK_NUM,
                                        P_PAY_SCHEDULE_NUM => R_PREPAY_H.CHECK_REQUEST_NUMBER,
                                        P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS OR NVL(X_ERR_COUNT, 0) > 0 THEN
            V_ERROR_MSG := SUBSTRB(V_ERROR_MSG ||
                                   '；付款计划后置处理失败：' ||
                                   NVL(X_RETURN_MSG, '未知错误'),
                                   1,
                                   1000);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => V_ERROR_MSG,
                                                 P_MODULE => 'PROCESS_ONE_PREPAY_INVOICE',
                                                 P_PACKAGE_NAME => G_PKG_NAME);
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
         END IF;

         -- 17.4 最终仍回写 COMPLETE，确保导入成功口径不被后置步骤覆盖。
         UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_H.CHECK_REQUEST_ID,
                                      P_RETURN_STA       => G_STATUS_COMPLETE,
                                      P_RETURN_CODE      => V_ERROR_CODE,
                                      P_RETURN_MES       => V_ERROR_MSG,
                                      P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                      P_DO_COMMIT        => 'Y');

         RETCODE := '0';
         ERRBUF  := V_ERROR_MSG;
      END LOOP;
   EXCEPTION
      WHEN ERROR1_EXP THEN
         -- 已知业务校验异常：回滚当前单据开放接口/标准导入未提交数据，并回写 HEC 错误状态。
         ROLLBACK;
         RETCODE := '2';
         ERRBUF  := V_ERROR_MSG;
         -- 已导入正式 AP 发票后，异常也不回落 ERROR/VALIDATE_FAILED，保持 COMPLETE。
         UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                      P_RETURN_STA       => CASE
                                                               WHEN V_AP_INVOICE_ID IS NOT NULL OR
                                                                    V_RETCODE = G_STATUS_COMPLETE OR
                                                                    V_RETCODE = G_STATUS_IMPORT_SUCCESS THEN
                                                                G_STATUS_COMPLETE
                                                               ELSE
                                                                G_STATUS_ERROR
                                                            END,
                                      P_RETURN_CODE      => V_ERROR_CODE,
                                      P_RETURN_MES       => V_ERROR_MSG,
                                      P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                      P_DO_COMMIT        => 'Y');
      WHEN OTHERS THEN
         -- 未预期异常：统一接入错误上下文，保留模块、业务键、请求 ID 和调用栈。
         ROLLBACK;
         V_ERROR_CODE := '1025';
         V_ERROR_MSG  := SUBSTRB(CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'PROCESS_ONE_PREPAY_INVOICE',
                                                     P_BIZ_KEY    => 'CHECK_REQUEST_ID=' || P_CHECK_REQUEST_ID,
                                                     P_REQUEST_ID => P_LOCK_REQUEST_ID,
                                                     P_EXTRA_MSG  => '生成预付款发票失败'),
                                 1,
                                 1000);
         RETCODE      := '2';
         ERRBUF       := V_ERROR_MSG;
         UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => P_CHECK_REQUEST_ID,
                                      P_RETURN_STA       => CASE
                                                               WHEN V_AP_INVOICE_ID IS NOT NULL OR
                                                                    V_RETCODE = G_STATUS_COMPLETE OR
                                                                    V_RETCODE = G_STATUS_IMPORT_SUCCESS THEN
                                                                G_STATUS_COMPLETE
                                                               ELSE
                                                                G_STATUS_ERROR
                                                            END,
                                      P_RETURN_CODE      => V_ERROR_CODE,
                                      P_RETURN_MES       => V_ERROR_MSG,
                                      P_LOCK_REQUEST_ID  => P_LOCK_REQUEST_ID,
                                      P_DO_COMMIT        => 'Y');
   END PROCESS_ONE_PREPAY_INVOICE;

   PROCEDURE PROCESS_PREPAY_INVOICE(ERRBUF       OUT NOCOPY VARCHAR2,
                                    RETCODE      OUT NOCOPY VARCHAR2,
                                    P_COMPANY_CODE IN VARCHAR2 DEFAULT NULL,
                                    P_BATCH_NAME IN VARCHAR2 DEFAULT NULL,
                                    P_EMS_NAME   IN VARCHAR2 DEFAULT NULL,
                                    P_CHECK_REQUEST_NUMBER IN VARCHAR2 DEFAULT NULL) IS
      V_ERROR_MSG   VARCHAR2(1000);
      V_RETCODE     VARCHAR2(10);
      L_RUNNING_CNT NUMBER;
      L_TOTAL_CNT   NUMBER := 0;
      L_ERROR_CNT   NUMBER := 0;
      L_OU_NAME     VARCHAR2(240);
      L_INIT_STATUS VARCHAR2(1);
      L_INIT_MSG    VARCHAR2(4000);
      L_LOCK_STATUS VARCHAR2(1);
      L_LOCK_MSG    VARCHAR2(4000);
      L_LOCK_COUNT  NUMBER := 0;
      L_LOCK_REQUEST_ID NUMBER;
      L_EFFECTIVE_BATCH_NAME VARCHAR2(50);
      L_COMPANY_CODE_PARAM VARCHAR2(240);
      L_COMPANY_CODE NUMBER;

      -- 主处理只读取本请求已锁定、且公司编码能映射到 EBS OU 的预付款发票头。
      -- H.ORG_ID 是 SHORT_CODE；HOU.ORGANIZATION_ID 才是 AP 接口和职责初始化需要的 ORG_ID。
      CURSOR C_PREPAY_INVOICE IS
         SELECT H.CHECK_REQUEST_ID,
                HOU.ORGANIZATION_ID ORG_ID,
                H.ORG_ID COMPANY_CODE,
                H.CHECK_REQUEST_NUMBER,
                H.EMS_CHECK_NUM,
                H.ATTRIBUTE15,
                H.ERP_USER_ID,
                H.INT_STATUS
           FROM CUX_CHECKS_REQUEST_H H,
                HR_OPERATING_UNITS HOU
          -- V1.4 2026-05-10 echizen_hua: 公司编码关联仅转换 HR_OPERATING_UNITS.SHORT_CODE，避免对中间表 ORG_ID 列做函数；上线前已验证 SHORT_CODE 无非数字和前导零。
          WHERE CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END = H.ORG_ID
            AND (L_COMPANY_CODE IS NULL OR H.ORG_ID = L_COMPANY_CODE)
            AND H.SOURCE = G_DOC_SOURCE
            AND H.INT_STATUS IN
                (G_STATUS_NEW, G_STATUS_ERROR, G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED)
            AND H.OBJECT_VERSION_NUMBER = 2
            AND H.REQUEST_ID = L_LOCK_REQUEST_ID
            AND (H.ERP_USER_ID = P_EMS_NAME OR P_EMS_NAME IS NULL)
            AND (H.CHECK_REQUEST_NUMBER = P_CHECK_REQUEST_NUMBER OR
                P_CHECK_REQUEST_NUMBER IS NULL)
          ORDER BY H.ORG_ID,
                   CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE(H.ATTRIBUTE8),
                   H.CHECK_NUMBER;
   -- PROCESS_PREPAY_INVOICE 进入主处理逻辑，初始化返回值后按业务步骤执行。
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
               ERRBUF  := '预付款发票处理公司编码必须是数字或 ALL，当前值=' || P_COMPANY_CODE;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
               RETURN;
         END;
      END IF;

      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '开始处理 HEC 预付款发票，P_COMPANY_CODE=' || NVL(TO_CHAR(L_COMPANY_CODE), '全部') ||
              '，P_BATCH_NAME=' || P_BATCH_NAME ||
              '，P_EMS_NAME=' || P_EMS_NAME ||
              '，P_CHECK_REQUEST_NUMBER=' || P_CHECK_REQUEST_NUMBER, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.RELEASE_STALE_INTERFACE_LOCKS;

      -- 1. 并发保护：同一组请求参数不允许重复运行；跨公司范围请求按参数组合区分。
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
         AND NVL(FCR.ARGUMENT3, '#NULL#') = NVL(TO_CHAR(P_EMS_NAME), '#NULL#')
         AND NVL(FCR.ARGUMENT4, '#NULL#') = NVL(TO_CHAR(P_CHECK_REQUEST_NUMBER), '#NULL#');

      -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
      IF L_RUNNING_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := '同一个预付款发票处理请求不能并发!';
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         RETURN;
      END IF;

      L_LOCK_REQUEST_ID := GET_PREPAY_LOCK_REQUEST_ID;

      -- 2. 先锁定当前请求可处理的 NEW 数据，后续主游标只读取本请求 REQUEST_ID 锁定的数据。
      FREEZE_PREPAY_INVOICE_DATA(X_RETURN_STATUS => L_LOCK_STATUS,
                                 X_MSG_DATA      => L_LOCK_MSG,
                                 X_LOCK_COUNT    => L_LOCK_COUNT,
                                 P_COMPANY_CODE  => L_COMPANY_CODE,
                                 P_EMS_NAME      => P_EMS_NAME,
                                 P_CHECK_REQUEST_NUMBER => P_CHECK_REQUEST_NUMBER);

      IF L_LOCK_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         RETCODE := '2';
         ERRBUF  := L_LOCK_MSG;
         -- 执行当前业务步骤，后续根据返回结果继续处理。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
         -- V1.1 2026-05-06 echizen_hua: 锁定失败返回前统一走专用方法释放本请求锁定。
         RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID => NULL,
                                      P_RELEASE_MSG      => 'HEC 预付款发票锁定失败，释放本请求锁定');
         RETURN;
      END IF;

      -- 3. 按公司编码排序逐张处理本请求锁定的预付款发票，单张失败不影响其他记录继续处理。
      FOR R_PREPAY_INVOICE IN C_PREPAY_INVOICE LOOP
         L_TOTAL_CNT := L_TOTAL_CNT + 1;
         V_RETCODE   := '0';

         -- 3.1 每张预付款发票使用固定分隔日志，方便并发请求输出中区分单据明细。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张预付款发票' ||
                                                       NVL(R_PREPAY_INVOICE.EMS_CHECK_NUM,
                                                           R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER) ||
                                                       '开始处理====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'CHECK_REQUEST_ID=' ||
                                                       TO_CHAR(R_PREPAY_INVOICE.CHECK_REQUEST_ID) ||
                                                       '，CHECK_REQUEST_NUMBER=' ||
                                                       R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER ||
                                                       '，COMPANY_CODE=' ||
                                                       TO_CHAR(R_PREPAY_INVOICE.COMPANY_CODE) ||
                                                       '，ORG_ID=' ||
                                                       TO_CHAR(R_PREPAY_INVOICE.ORG_ID),
                                              P_PACKAGE_NAME => G_PKG_NAME);

         -- 3.2 AP 导入批名优先使用参数；参数为空时沿用原 EMS 预付款程序口径自动生成批名。
         L_EFFECTIVE_BATCH_NAME := NVL(P_BATCH_NAME,
                                        TO_CHAR(SYSDATE, 'YYYYMM') ||
                                        TO_CHAR(R_PREPAY_INVOICE.COMPANY_CODE) ||
                                        R_PREPAY_INVOICE.ATTRIBUTE15);

         -- 3.3 未导入状态仍需要有效 AP 导入批名；为空时直接拦截，避免标准导入收到空批名。
         IF P_BATCH_NAME IS NULL AND
            L_EFFECTIVE_BATCH_NAME IS NULL AND
            R_PREPAY_INVOICE.INT_STATUS NOT IN
            (G_STATUS_IMPORT_SUCCESS, G_STATUS_VALIDATE_FAILED) THEN
            L_ERROR_CNT := L_ERROR_CNT + 1;
            V_RETCODE   := '2';
            V_ERROR_MSG := '发票批名为空，跳过预付款申请:' ||
                           R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER;
            CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
               UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_INVOICE.CHECK_REQUEST_ID,
                                            P_RETURN_STA       => G_STATUS_ERROR,
                                            P_RETURN_CODE      => '1001',
                                            P_RETURN_MES       => V_ERROR_MSG,
                                            P_LOCK_REQUEST_ID  => L_LOCK_REQUEST_ID,
                                            P_DO_COMMIT        => 'Y');
         -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
         ELSE
            IF P_BATCH_NAME IS NULL THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '预付款发票批名为空，使用自动批名，CHECK_REQUEST_NUMBER=' ||
                       R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER || '，BATCH_NAME=' ||
                       L_EFFECTIVE_BATCH_NAME, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
            END IF;

            -- 3.4 按当前预付款单据公司编码映射出的 OU 初始化 AP 职责上下文。
            CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => R_PREPAY_INVOICE.ORG_ID,
                                 X_RETURN_STATUS => L_INIT_STATUS,
                                 X_MSG_DATA      => L_INIT_MSG);

            IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_ERROR_CNT := L_ERROR_CNT + 1;
               V_RETCODE   := '2';
               V_ERROR_MSG := '预付款发票职责初始化失败，CHECK_REQUEST_NUMBER=' ||
                              R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER ||
                              '，COMPANY_CODE=' || R_PREPAY_INVOICE.COMPANY_CODE ||
                              '，ORG_ID=' || R_PREPAY_INVOICE.ORG_ID ||
                              '，错误：' || L_INIT_MSG;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);
               UPDATE_PREPAY_INVOICE_STATUS(P_CHECK_REQUEST_ID => R_PREPAY_INVOICE.CHECK_REQUEST_ID,
                                            P_RETURN_STA       => G_STATUS_ERROR,
                                            P_RETURN_CODE      => 'INIT_RESP_ERROR',
                                            P_RETURN_MES       => V_ERROR_MSG,
                                            P_LOCK_REQUEST_ID  => L_LOCK_REQUEST_ID,
                                            P_DO_COMMIT        => 'Y');
            -- 处理上一个条件未命中的替代分支，保持不同业务状态的处理口径一致。
            ELSE
               -- 3.5 职责初始化成功后进入原单张预付款发票生成和验证主逻辑。
               V_ERROR_MSG := '开始导入预付款发票:' ||
                              R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER;
               CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => V_ERROR_MSG, P_PACKAGE_NAME => G_PKG_NAME);

               PROCESS_ONE_PREPAY_INVOICE(RETCODE            => V_RETCODE,
                                          ERRBUF             => V_ERROR_MSG,
                                          P_ORG_ID           => R_PREPAY_INVOICE.ORG_ID,
                                          P_CHECK_REQUEST_ID => R_PREPAY_INVOICE.CHECK_REQUEST_ID,
                                          P_BATCH_NAME       => L_EFFECTIVE_BATCH_NAME,
                                          P_LOCK_REQUEST_ID  => L_LOCK_REQUEST_ID);

               -- 判断当前业务条件是否满足，失败时立即回写错误或跳过当前数据。
               IF NVL(V_RETCODE, '0') <> '0' THEN
                  L_ERROR_CNT := L_ERROR_CNT + 1;
               END IF;
            END IF;
         END IF;

         -- 3.6 每张预付款发票结束时输出同款分隔日志，保留返回码便于快速定位失败单据。
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '=============第' || TO_CHAR(L_TOTAL_CNT) ||
                                                       '张预付款发票' ||
                                                       NVL(R_PREPAY_INVOICE.EMS_CHECK_NUM,
                                                           R_PREPAY_INVOICE.CHECK_REQUEST_NUMBER) ||
                                                       '处理结束====================',
                                              P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '处理结果：RETCODE=' ||
                                                       NVL(V_RETCODE, '0'),
                                              P_PACKAGE_NAME => G_PKG_NAME);
      END LOOP;

      -- 4. 无数据时输出请求过滤条件，便于区分参数无匹配还是数据已被其他流程处理。
      IF L_TOTAL_CNT = 0 THEN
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
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '批名：' || P_BATCH_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '公司编码：' || NVL(TO_CHAR(L_COMPANY_CODE), '全部'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '业务实体：' || NVL(L_OU_NAME, '按单据公司编码自动匹配'), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'EMS用户名：' || P_EMS_NAME, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '付款申请编号：' || P_CHECK_REQUEST_NUMBER, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => 'HEC来源：' || G_DOC_SOURCE, P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '锁定记录数：' || TO_CHAR(L_LOCK_COUNT), P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '**********************', P_PACKAGE_NAME => G_PKG_NAME);
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => '接口无满足条件的数据可供处理，或数据已被其他请求锁定', P_PACKAGE_NAME => G_PKG_NAME);
      END IF;

      -- 5. 汇总本次请求成功/失败数量，单张失败时并发请求整体返回错误状态。
      IF L_ERROR_CNT > 0 THEN
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款发票处理完成，成功=' ||
                    TO_CHAR(L_TOTAL_CNT - L_ERROR_CNT) ||
                    '，失败=' || TO_CHAR(L_ERROR_CNT);
      ELSE
         RETCODE := '0';
         ERRBUF  := 'HEC 预付款发票处理完成，处理数=' || TO_CHAR(L_TOTAL_CNT);
      END IF;

      -- 6. 正常结束统一释放本请求剩余锁定记录，已处理完成的业务状态不在解锁方法中覆盖。
      RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID => NULL,
                                  P_RELEASE_MSG      => 'HEC 预付款发票流程结束，释放本请求锁定');

      CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
      CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
   EXCEPTION
      WHEN OTHERS THEN
         -- 7. 异常出口也必须释放本请求锁，避免 OBJECT_VERSION_NUMBER=2 的记录长期残留。
         RETCODE := '2';
         ERRBUF  := 'HEC 预付款发票处理异常：' || SQLCODE || SQLERRM;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => ERRBUF || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         BEGIN
            RELEASE_PREPAY_INVOICE_LOCK(P_CHECK_REQUEST_ID => NULL,
                                        P_RELEASE_MSG      => 'HEC 预付款发票异常退出，释放本请求锁定');
         EXCEPTION
            WHEN OTHERS THEN
               CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG => '异常退出时释放 HEC 预付款发票锁失败：' || SQLCODE || SQLERRM, P_MODULE => 'PROCESS_PREPAY_INVOICE', P_PACKAGE_NAME => G_PKG_NAME);
         END;
         CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG => ERRBUF, P_PACKAGE_NAME => G_PKG_NAME);
   END PROCESS_PREPAY_INVOICE;

END CUX_PROCESS_DOC_HEC_PREPAY_INVOICE_PKG;
/
