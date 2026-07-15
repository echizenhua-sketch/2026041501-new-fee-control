SET SERVEROUTPUT ON SIZE 1000000;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
SET VERIFY OFF;
WHENEVER OSERROR EXIT FAILURE;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT HEC 单据处理工具包 CUX_PROCESS_DOC_HEC_UTIL_PKG 验证
PROMPT 用途:
PROMPT 1. 验证工具包独立编译后可直接调用
PROMPT 2. 覆盖日志、错误上下文、安全日期、状态模型、公司编码转换
PROMPT 3. 不调用 COMMIT_STATUS，避免验证脚本产生额外事务提交语义
PROMPT ============================================================

COLUMN OWNER FORMAT A12
COLUMN OBJECT_NAME FORMAT A35
COLUMN OBJECT_TYPE FORMAT A18
COLUMN STATUS FORMAT A10
COLUMN NAME FORMAT A35
COLUMN TYPE FORMAT A18
COLUMN TEXT FORMAT A120

PROMPT
PROMPT 1. 工具方法行为验证
DECLARE
   L_EXPECTED_DATE   DATE := TO_DATE('2025-10-30 12:13:14',
                                     'YYYY-MM-DD HH24:MI:SS');
   L_ACTUAL_DATE     DATE;
   L_CONTEXT_MSG     VARCHAR2(2000);
   L_COMPANY_CODE    NUMBER;
   L_EXPECTED_ORG_ID NUMBER;
   L_ACTUAL_ORG_ID   NUMBER;
BEGIN
   -- 功能说明：验证日志方法可独立调用；关键逻辑：日志异常由工具包内部吞掉，不应中断验证脚本。
   -- 修改记录：V1.0 2026-05-09 echizen_hua 新增工具包拆分第一阶段验证。
   CUX_PROCESS_DOC_HEC_UTIL_PKG.LOG_MSG(P_MSG          => 'VERIFY LOG_MSG',
                                        P_MODULE       => 'VERIFY_UTIL',
                                        P_PACKAGE_NAME => 'VERIFY_CALLER_PKG');
   CUX_PROCESS_DOC_HEC_UTIL_PKG.OUT_MSG(P_MSG          => 'VERIFY OUT_MSG',
                                        P_PACKAGE_NAME => 'VERIFY_CALLER_PKG');

   -- 功能说明：验证安全日期转换；关键逻辑：合法日期精确转换，非法日期返回最大兜底日期。
   L_ACTUAL_DATE := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE('2025-10-30 12:13:14');
   IF L_ACTUAL_DATE <> L_EXPECTED_DATE THEN
      RAISE_APPLICATION_ERROR(-20901,
                              'GET_SORT_DATE 合法日期验证失败，ACTUAL=' ||
                              TO_CHAR(L_ACTUAL_DATE,
                                      'YYYY-MM-DD HH24:MI:SS'));
   END IF;

   L_ACTUAL_DATE := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_SORT_DATE('2025-02-30 12:13:14');
   IF L_ACTUAL_DATE <> DATE '4712-12-31' THEN
      RAISE_APPLICATION_ERROR(-20902,
                              'GET_SORT_DATE 非法日期兜底失败，ACTUAL=' ||
                              TO_CHAR(L_ACTUAL_DATE,
                                      'YYYY-MM-DD HH24:MI:SS'));
   END IF;

   -- 功能说明：验证异常上下文拼接；关键逻辑：必须保留模块名，并控制在 2000 字节内。
   L_CONTEXT_MSG := CUX_PROCESS_DOC_HEC_UTIL_PKG.BUILD_ERROR_CONTEXT(P_MODULE     => 'VERIFY_UTIL',
                                                                     P_BIZ_KEY    => 'VERIFY_BIZ_KEY',
                                                                     P_REQUEST_ID => 10086,
                                                                     P_EXTRA_MSG  => 'VERIFY_EXTRA');
   IF INSTR(L_CONTEXT_MSG, 'MODULE=VERIFY_UTIL') = 0 OR
      LENGTHB(L_CONTEXT_MSG) > 2000 THEN
      RAISE_APPLICATION_ERROR(-20903,
                              'BUILD_ERROR_CONTEXT 验证失败，CONTEXT=' ||
                              L_CONTEXT_MSG);
   END IF;

   -- 功能说明：验证状态模型白名单；关键逻辑：合法状态通过，非法状态必须抛出 -20001。
   CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'REIMB_INVOICE',
                                                  P_STATUS => 'COMPLETE',
                                                  P_MODULE => 'VERIFY_UTIL');
   CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_INVOICE',
                                                  P_STATUS => 'IMPORT_SUCCESS',
                                                  P_MODULE => 'VERIFY_UTIL');
   CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_APPLY',
                                                  P_STATUS => 'FAILED',
                                                  P_MODULE => 'VERIFY_UTIL');
   CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PREPAY_APPLY',
                                                  P_STATUS => 'VALIDATE_FAILED',
                                                  P_MODULE => 'VERIFY_UTIL');
   CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PAY_SCHEDULE',
                                                  P_STATUS => 'SUCCESS',
                                                  P_MODULE => 'VERIFY_UTIL');

   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.ASSERT_HEC_STATUS(P_DOMAIN => 'PAY_SCHEDULE',
                                                     P_STATUS => 'NOT_A_STATUS',
                                                     P_MODULE => 'VERIFY_UTIL');
      RAISE_APPLICATION_ERROR(-20904,
                              'ASSERT_HEC_STATUS 未拦截非法状态');
   EXCEPTION
      WHEN OTHERS THEN
         IF SQLCODE <> -20001 THEN
            RAISE;
         END IF;
   END;

   -- 功能说明：验证公司编码转换；关键逻辑：选择唯一数字 SHORT_CODE，避免测试数据重复导致误判。
   SELECT TO_NUMBER(SHORT_CODE),
          ORGANIZATION_ID
     INTO L_COMPANY_CODE,
          L_EXPECTED_ORG_ID
     FROM (SELECT TRIM(TO_CHAR(HOU.SHORT_CODE)) SHORT_CODE,
                  MIN(HOU.ORGANIZATION_ID) ORGANIZATION_ID,
                  COUNT(1) ORG_COUNT
             FROM HR_OPERATING_UNITS HOU
            WHERE REGEXP_LIKE(TRIM(TO_CHAR(HOU.SHORT_CODE)), '^[0-9]+$')
              AND TO_CHAR(TO_NUMBER(TRIM(TO_CHAR(HOU.SHORT_CODE)))) =
                  TRIM(TO_CHAR(HOU.SHORT_CODE))
            GROUP BY TRIM(TO_CHAR(HOU.SHORT_CODE))
           HAVING COUNT(1) = 1
            ORDER BY CASE
                        WHEN TRIM(TO_CHAR(HOU.SHORT_CODE)) IN ('100', '102') THEN
                         0
                        ELSE
                         1
                     END,
                     TRIM(TO_CHAR(HOU.SHORT_CODE)))
    WHERE ROWNUM = 1;

   L_ACTUAL_ORG_ID := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_ORG_ID(P_COMPANY_CODE => L_COMPANY_CODE,
                                                              P_PROXY_USER   => 'VERIFY_UTIL');
   IF L_ACTUAL_ORG_ID <> L_EXPECTED_ORG_ID THEN
      RAISE_APPLICATION_ERROR(-20905,
                              'GET_ORG_ID 验证失败，COMPANY_CODE=' ||
                              L_COMPANY_CODE || '，EXPECTED=' ||
                              L_EXPECTED_ORG_ID || '，ACTUAL=' ||
                              L_ACTUAL_ORG_ID);
   END IF;

   DBMS_OUTPUT.PUT_LINE('工具包行为验证通过，COMPANY_CODE=' || L_COMPANY_CODE ||
                        '，ORG_ID=' || L_ACTUAL_ORG_ID);
END;
/

PROMPT
PROMPT 2. 工具包对象状态
SELECT OWNER,
       OBJECT_NAME,
       OBJECT_TYPE,
       STATUS
  FROM ALL_OBJECTS
 WHERE OWNER = 'APPS'
   AND OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_UTIL_PKG'
 ORDER BY OBJECT_TYPE;

PROMPT
PROMPT 3. 工具包编译错误
SELECT OWNER,
       NAME,
       TYPE,
       LINE,
       POSITION,
       TEXT
  FROM ALL_ERRORS
 WHERE OWNER = 'APPS'
   AND NAME = 'CUX_PROCESS_DOC_HEC_UTIL_PKG'
 ORDER BY TYPE,
          SEQUENCE;

EXIT;
