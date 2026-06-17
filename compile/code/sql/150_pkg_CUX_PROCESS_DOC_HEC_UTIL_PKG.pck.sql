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
             G_PAY_STATUS_UNPROCESS,
             G_PAY_STATUS_FAILED) THEN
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

END CUX_PROCESS_DOC_HEC_UTIL_PKG;
/
