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
   *    Description :   自治事务中按 RCV_TRANSACTION_ID 串行计算
   *                    EBS 可开票数量 - NEW/有效 COMPLETED 已占用数量；
   *                    有可用数量时写入 NEW 预占记录。
   *                    COMPLETED 有效性优先按 INVOICE_INTERFACE_ID 关联本单，
   *                    并兼容 AP 发票号原号与 原号-N 改号；关联到已取消/
   *                    discard 的 AP 时不再占用。
   *    Update History
   *    Version    Date         Name             Description
   *    --------  ----------   ---------------   --------------------
   *    V1.0      2026-06-24   echizen_hua       Creation
   *    V1.1      2026-07-15   echizen_hua       COMPLETED 占用按接口头ID关联，
   *                                              兼容发票号改号后取消释放。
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
      L_LOCKHANDLE      VARCHAR2(128);
      L_LOCK_RESULT     NUMBER;
      L_OCCUPIED_QTY    NUMBER := 0;
      L_RELEASE_COUNT   NUMBER := 0;
      L_RESERVED_AMOUNT NUMBER;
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

      IF NVL(P_ERP_AVAILABLE_QTY, 0) <= 0 OR
         NVL(P_EXPECT_MATCH_QTY, 0) <= 0 THEN
         X_RETURN_MSG := 'PO 接收数量无可预占数量，ERP_AVAILABLE_QTY=' ||
                         NVL(TO_CHAR(P_ERP_AVAILABLE_QTY), 'NULL') ||
                         '，EXPECT_MATCH_QTY=' ||
                         NVL(TO_CHAR(P_EXPECT_MATCH_QTY), 'NULL');
         COMMIT;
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
      CLEAN_STALE_PO_RCV_MATCH_QTY(P_RCV_TRANSACTION_ID => P_RCV_TRANSACTION_ID,
                                   X_RELEASE_COUNT      => L_RELEASE_COUNT);

      SELECT NVL(SUM(NVL(Q.RESERVED_QTY, 0)), 0)
        INTO L_OCCUPIED_QTY
        FROM CUX_HEC_PO_RCV_MATCH_QTY Q
       WHERE Q.RCV_TRANSACTION_ID = P_RCV_TRANSACTION_ID
         AND Q.MATCHING_BASIS = 'QUANTITY'
         AND (Q.STATUS = G_RCV_MATCH_STATUS_NEW OR
             (Q.STATUS = G_RCV_MATCH_STATUS_COMPLETED AND
             (EXISTS
              (SELECT 1
                  FROM AP_INVOICES_ALL       AIA,
                       AP_INVOICE_LINES_ALL  AIL,
                       CUX_REIMB_INVOICE_H   H
                 WHERE H.INVOICE_INTERFACE_ID = Q.INVOICE_INTERFACE_ID
                   AND AIL.INVOICE_ID = AIA.INVOICE_ID
                   AND AIL.RCV_TRANSACTION_ID = Q.RCV_TRANSACTION_ID
                   AND AIA.CANCELLED_DATE IS NULL
                   AND NVL(AIL.CANCELLED_FLAG, 'N') <> 'Y'
                   AND NVL(AIL.DISCARDED_FLAG, 'N') <> 'Y'
                   AND (Q.ORG_ID IS NULL OR AIA.ORG_ID = Q.ORG_ID)
                   AND (Q.VENDOR_ID IS NULL OR AIA.VENDOR_ID = Q.VENDOR_ID)
                   AND (AIA.INVOICE_NUM = H.INVOICE_NUM OR
                        AIA.INVOICE_NUM LIKE H.INVOICE_NUM || '-%' OR
                        AIA.INVOICE_NUM = Q.INVOICE_NUM OR
                        AIA.INVOICE_NUM LIKE Q.INVOICE_NUM || '-%')) OR
              NOT EXISTS
              (SELECT 1
                  FROM AP_INVOICES_ALL       AIA,
                       AP_INVOICE_LINES_ALL  AIL,
                       CUX_REIMB_INVOICE_H   H
                 WHERE H.INVOICE_INTERFACE_ID = Q.INVOICE_INTERFACE_ID
                   AND AIL.INVOICE_ID = AIA.INVOICE_ID
                   AND AIL.RCV_TRANSACTION_ID = Q.RCV_TRANSACTION_ID
                   AND (Q.ORG_ID IS NULL OR AIA.ORG_ID = Q.ORG_ID)
                   AND (Q.VENDOR_ID IS NULL OR AIA.VENDOR_ID = Q.VENDOR_ID)
                   AND (AIA.INVOICE_NUM = H.INVOICE_NUM OR
                        AIA.INVOICE_NUM LIKE H.INVOICE_NUM || '-%' OR
                        AIA.INVOICE_NUM = Q.INVOICE_NUM OR
                        AIA.INVOICE_NUM LIKE Q.INVOICE_NUM || '-%')))));

      X_AVAILABLE_QTY := GREATEST(NVL(P_ERP_AVAILABLE_QTY, 0) -
                                  NVL(L_OCCUPIED_QTY, 0),
                                  0);
      X_RESERVED_QTY  := LEAST(X_AVAILABLE_QTY, P_EXPECT_MATCH_QTY);

      IF NVL(X_RESERVED_QTY, 0) <= 0 THEN
         X_RETURN_MSG := 'PO 接收数量已无剩余可预占数量，RCV_TRANSACTION_ID=' ||
                         P_RCV_TRANSACTION_ID || '，ERP_AVAILABLE_QTY=' ||
                         P_ERP_AVAILABLE_QTY || '，OCCUPIED_QTY=' ||
                         L_OCCUPIED_QTY || '，释放超时NEW数量=' ||
                         L_RELEASE_COUNT;
         COMMIT;
         RETURN;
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
                      L_RELEASE_COUNT;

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

END CUX_PROCESS_DOC_HEC_UTIL_PKG;
/
