REM **************************************************************************
REM Program Name     : register_cux_erp_credit_zero_pay_sqlplus.sql
REM Author           : echizen_hua
REM Created          : 2026-12-07
REM Purpose          : 幂等注册并发程序 CUXERPCREDITZEROPAYMENT
REM                    (CUX_ERP贷项发票反冲生成0金额付款)、参数、请求组挂载
REM                    及上线历史隔离 Profile (CUX_ERP_CREDIT_ZERO_START_DATE)
REM Execution Method : PL/SQL Stored Procedure (I)
REM Execution File   : CUX_ERP_CREDIT_ZERO_PAY_PKG.MAIN
REM Parameters       :
REM   10: P_COMPANY_CODE (公司编码, CUX_HEC_DOC_COMPANY, 可选)
REM   20: P_GL_DATE_FROM (贷项GL日期起, CUX_STANDARD_DATE, 可选)
REM   30: P_GL_DATE_TO   (贷项GL日期止, CUX_STANDARD_DATE, 可选)
REM   40: P_INVOICE_NUM  (发票编号, 50 Characters, 可选)
REM   50: P_PREVIEW_ONLY (仅预览演练, AP_SRS_YES_NO_MAND, 必填, 默认 N)
REM **************************************************************************

SET SERVEROUTPUT ON
SET VERIFY OFF

DECLARE
   L_EXEC_NAME          CONSTANT VARCHAR2(50)  := 'CUXERPCREDITZEROPAYMENT';
   L_PROG_NAME          CONSTANT VARCHAR2(50)  := 'CUXERPCREDITZEROPAYMENT';
   L_PROG_USER_NAME_ZHS CONSTANT VARCHAR2(240) := 'CUX_ERP贷项发票反冲生成0金额付款';
   L_PROG_USER_NAME_US  CONSTANT VARCHAR2(240) := 'CUX: ERP Accrual Credit Invoice Zero Payment';
   L_PROG_DESC_ZHS      CONSTANT VARCHAR2(240) := '自动将手工录入JT%计提正数发票与JT%-1反冲负数发票通过虚拟银行生成0金额付款';
   L_PROG_DESC_US       CONSTANT VARCHAR2(240) := 'Auto create 0-amount virtual payment for manual JT% accrual and JT%-1 reversal invoices';
   L_EXEC_FILE          CONSTANT VARCHAR2(240) := 'CUX_ERP_CREDIT_ZERO_PAY_PKG.MAIN';
   L_APP_SHORT_NAME     CONSTANT VARCHAR2(30)  := 'CUX';
   L_PROFILE_NAME       CONSTANT VARCHAR2(80)  := 'CUX_ERP_CREDIT_ZERO_START_DATE';
   L_DEFAULT_START_DATE CONSTANT VARCHAR2(30)  := '2026-12-01';
   L_APP_ID             NUMBER;
   L_CP_ID              NUMBER;
   L_EXEC_ID            NUMBER;
   L_PROFILE_OPTION_ID  NUMBER;
   L_CNT                NUMBER;
   L_USER_ID            NUMBER := NVL(FND_GLOBAL.USER_ID, -1);
   L_LOGIN_ID           NUMBER := NVL(FND_GLOBAL.LOGIN_ID, -1);

   PROCEDURE LOG(P_MSG IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE('[' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || '] ' || P_MSG);
   END LOG;
BEGIN
   LOG('=== 开始注册 CUX_ERP贷项发票反冲生成0金额付款 并发程序与 Profile ===');

   -- 1. 获取 CUX 应用 ID。
   SELECT FA.APPLICATION_ID
     INTO L_APP_ID
     FROM FND_APPLICATION FA
    WHERE FA.APPLICATION_SHORT_NAME = L_APP_SHORT_NAME;

   -- 2. 幂等清理历史请求组关联、并发程序及可执行定义。
   DELETE FROM FND_REQUEST_GROUP_UNITS
    WHERE REQUEST_UNIT_TYPE = 'P'
      AND UNIT_APPLICATION_ID = L_APP_ID
      AND REQUEST_UNIT_ID IN (SELECT FCP.CONCURRENT_PROGRAM_ID
                                FROM FND_CONCURRENT_PROGRAMS FCP
                               WHERE FCP.APPLICATION_ID = L_APP_ID
                                 AND FCP.CONCURRENT_PROGRAM_NAME = L_PROG_NAME);

   IF FND_PROGRAM.PROGRAM_EXISTS(PROGRAM => L_PROG_NAME, APPLICATION => L_APP_SHORT_NAME) THEN
      LOG('检测到并发程序 ' || L_PROG_NAME || ' 已存在，先清理重注册...');
      FND_PROGRAM.DELETE_PROGRAM(PROGRAM_SHORT_NAME => L_PROG_NAME, APPLICATION => L_APP_SHORT_NAME);
   END IF;

   IF FND_PROGRAM.EXECUTABLE_EXISTS(EXECUTABLE_SHORT_NAME => L_EXEC_NAME, APPLICATION => L_APP_SHORT_NAME) THEN
      LOG('检测到可执行 ' || L_EXEC_NAME || ' 已存在，先清理重注册...');
      FND_PROGRAM.DELETE_EXECUTABLE(EXECUTABLE_SHORT_NAME => L_EXEC_NAME, APPLICATION => L_APP_SHORT_NAME);
   END IF;

   -- 3. 注册可执行 (PL/SQL 存储过程)。
   FND_PROGRAM.EXECUTABLE(
      EXECUTABLE          => L_EXEC_NAME,
      APPLICATION         => L_APP_SHORT_NAME,
      SHORT_NAME          => L_EXEC_NAME,
      DESCRIPTION         => L_PROG_DESC_ZHS,
      EXECUTION_METHOD    => 'PL/SQL Stored Procedure',
      EXECUTION_FILE_NAME => L_EXEC_FILE
   );

   SELECT FE.EXECUTABLE_ID
     INTO L_EXEC_ID
     FROM FND_EXECUTABLES FE
    WHERE FE.APPLICATION_ID  = L_APP_ID
      AND FE.EXECUTABLE_NAME = L_EXEC_NAME;

   UPDATE FND_EXECUTABLES_TL
      SET USER_EXECUTABLE_NAME = L_PROG_USER_NAME_ZHS,
          DESCRIPTION          = L_PROG_DESC_ZHS
    WHERE APPLICATION_ID = L_APP_ID
      AND EXECUTABLE_ID  = L_EXEC_ID
      AND LANGUAGE       = 'ZHS';

   UPDATE FND_EXECUTABLES_TL
      SET USER_EXECUTABLE_NAME = L_PROG_USER_NAME_US,
          DESCRIPTION          = L_PROG_DESC_US
    WHERE APPLICATION_ID = L_APP_ID
      AND EXECUTABLE_ID  = L_EXEC_ID
      AND LANGUAGE       = 'US';

   LOG('可执行注册完成，EXECUTABLE_ID=' || L_EXEC_ID);

   -- 4. 注册并发程序（RUN_ALONE_FLAG='N'，由包内升序行锁与 DBMS_LOCK 保障并发）。
   FND_PROGRAM.REGISTER(
      PROGRAM                => L_PROG_USER_NAME_ZHS,
      APPLICATION            => L_APP_SHORT_NAME,
      ENABLED                => 'Y',
      SHORT_NAME             => L_PROG_NAME,
      DESCRIPTION            => L_PROG_DESC_ZHS,
      EXECUTABLE_SHORT_NAME  => L_EXEC_NAME,
      EXECUTABLE_APPLICATION => L_APP_SHORT_NAME,
      USE_IN_SRS             => 'Y',
      STYLE                  => 'LANDSCAPE',
      SAVE_OUTPUT            => 'Y'
   );

   SELECT FCP.CONCURRENT_PROGRAM_ID
     INTO L_CP_ID
     FROM FND_CONCURRENT_PROGRAMS FCP
    WHERE FCP.APPLICATION_ID          = L_APP_ID
      AND FCP.CONCURRENT_PROGRAM_NAME = L_PROG_NAME;

   UPDATE FND_CONCURRENT_PROGRAMS
      SET RUN_ALONE_FLAG = 'N'
    WHERE APPLICATION_ID        = L_APP_ID
      AND CONCURRENT_PROGRAM_ID = L_CP_ID;

   UPDATE FND_CONCURRENT_PROGRAMS_TL
      SET USER_CONCURRENT_PROGRAM_NAME = L_PROG_USER_NAME_ZHS,
          DESCRIPTION                  = L_PROG_DESC_ZHS
    WHERE APPLICATION_ID        = L_APP_ID
      AND CONCURRENT_PROGRAM_ID = L_CP_ID
      AND LANGUAGE              = 'ZHS';

   UPDATE FND_CONCURRENT_PROGRAMS_TL
      SET USER_CONCURRENT_PROGRAM_NAME = L_PROG_USER_NAME_US,
          DESCRIPTION                  = L_PROG_DESC_US
    WHERE APPLICATION_ID        = L_APP_ID
      AND CONCURRENT_PROGRAM_ID = L_CP_ID
      AND LANGUAGE              = 'US';

   LOG('并发程序注册完成，CONCURRENT_PROGRAM_ID=' || L_CP_ID);

   -- 5. 注册 5 个并发程序参数（全部按名称绑定实库核验存在的值集）。
   -- 5.1 参数 10：公司编码
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 10,
      PARAMETER                     => 'P_COMPANY_CODE',
      DESCRIPTION                   => '公司编码（可选；具备全账套权限职责支持 ALL/留空，否则默认当前职责 OU）',
      ENABLED                       => 'Y',
      VALUE_SET                     => 'CUX_HEC_DOC_COMPANY',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 20,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '公司编码',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 5.2 参数 20：贷项GL日期起
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 20,
      PARAMETER                     => 'P_GL_DATE_FROM',
      DESCRIPTION                   => '反冲发票GL日期起（可选，批量模式留空时自动取Profile起始日期）',
      ENABLED                       => 'Y',
      VALUE_SET                     => 'CUX_STANDARD_DATE',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 20,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '贷项GL日期起',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 5.3 参数 30：贷项GL日期止
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 30,
      PARAMETER                     => 'P_GL_DATE_TO',
      DESCRIPTION                   => '反冲发票GL日期止（可选）',
      ENABLED                       => 'Y',
      VALUE_SET                     => 'CUX_STANDARD_DATE',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 20,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '贷项GL日期止',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 5.4 参数 40：发票编号（支持正数 JT... 或负数 JT...-1）
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 40,
      PARAMETER                     => 'P_INVOICE_NUM',
      DESCRIPTION                   => '发票编号（可选，支持输入JT%正数号或JT%-1负数号单笔补跑）',
      ENABLED                       => 'Y',
      VALUE_SET                     => '50 Characters',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 35,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '发票编号',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 5.5 参数 50：仅预览演练
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 50,
      PARAMETER                     => 'P_PREVIEW_ONLY',
      DESCRIPTION                   => '仅预览演练（Y=只校验不写库不建虚拟银行；N=正式执行）',
      ENABLED                       => 'Y',
      VALUE_SET                     => 'AP_SRS_YES_NO_MAND',
      DEFAULT_TYPE                  => 'Constant',
      DEFAULT_VALUE                 => 'N',
      REQUIRED                      => 'Y',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 10,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '仅预览演练',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 5.6 补齐 US 语言参数提示（按参数名匹配 COLUMN_USAGES，避免受动态分配列号影响）。
   UPDATE FND_DESCR_FLEX_COL_USAGE_TL T
      SET (T.FORM_LEFT_PROMPT, T.FORM_ABOVE_PROMPT) =
          (SELECT CASE U.END_USER_COLUMN_NAME
                     WHEN 'P_COMPANY_CODE' THEN 'Company Code'
                     WHEN 'P_GL_DATE_FROM' THEN 'Credit GL Date From'
                     WHEN 'P_GL_DATE_TO'   THEN 'Credit GL Date To'
                     WHEN 'P_INVOICE_NUM'  THEN 'Invoice Number'
                     WHEN 'P_PREVIEW_ONLY' THEN 'Preview Only'
                     ELSE T.FORM_LEFT_PROMPT
                  END,
                  CASE U.END_USER_COLUMN_NAME
                     WHEN 'P_COMPANY_CODE' THEN 'Company Code'
                     WHEN 'P_GL_DATE_FROM' THEN 'Credit GL Date From'
                     WHEN 'P_GL_DATE_TO'   THEN 'Credit GL Date To'
                     WHEN 'P_INVOICE_NUM'  THEN 'Invoice Number'
                     WHEN 'P_PREVIEW_ONLY' THEN 'Preview Only'
                     ELSE T.FORM_ABOVE_PROMPT
                  END
             FROM FND_DESCR_FLEX_COLUMN_USAGES U
            WHERE U.APPLICATION_ID                = T.APPLICATION_ID
              AND U.DESCRIPTIVE_FLEXFIELD_NAME    = T.DESCRIPTIVE_FLEXFIELD_NAME
              AND U.DESCRIPTIVE_FLEX_CONTEXT_CODE = T.DESCRIPTIVE_FLEX_CONTEXT_CODE
              AND U.APPLICATION_COLUMN_NAME       = T.APPLICATION_COLUMN_NAME)
    WHERE T.APPLICATION_ID             = L_APP_ID
      AND T.DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.' || L_PROG_NAME
      AND T.LANGUAGE                   = 'US';

   LOG('5 个并发程序参数注册完成');

   -- 6. 挂载到标准应付/通用请求组，并动态覆盖锚点程序 CUXHECPCKCREDITZEROPAYMENT 所在全部请求组。
   FOR REC_GRP IN (
      SELECT DISTINCT GRP_NAME, GRP_APP
        FROM (SELECT 'All Reports' AS GRP_NAME, 'SQLAP' AS GRP_APP FROM DUAL
              UNION ALL
              SELECT 'CUX_US_AP_All_Reports', 'SQLAP' FROM DUAL
              UNION ALL
              SELECT '150_应付请求', 'SQLAP' FROM DUAL
              UNION ALL
              SELECT 'CUX_US_FIN_All_Reports', 'CUX' FROM DUAL
              UNION ALL
              SELECT 'CUX_ALL', 'CUX' FROM DUAL
              UNION ALL
              SELECT FRG.REQUEST_GROUP_NAME, FA.APPLICATION_SHORT_NAME
                FROM FND_REQUEST_GROUP_UNITS FRGU,
                     FND_REQUEST_GROUPS      FRG,
                     FND_APPLICATION         FA,
                     FND_CONCURRENT_PROGRAMS FCP
               WHERE FRGU.REQUEST_GROUP_ID    = FRG.REQUEST_GROUP_ID
                 AND FRGU.APPLICATION_ID      = FRG.APPLICATION_ID
                 AND FRG.APPLICATION_ID       = FA.APPLICATION_ID
                 AND FRGU.REQUEST_UNIT_TYPE   = 'P'
                 AND FRGU.REQUEST_UNIT_ID     = FCP.CONCURRENT_PROGRAM_ID
                 AND FRGU.UNIT_APPLICATION_ID = FCP.APPLICATION_ID
                 AND FCP.CONCURRENT_PROGRAM_NAME = 'CUXHECPCKCREDITZEROPAYMENT')
       ORDER BY GRP_APP, GRP_NAME
   ) LOOP
      SELECT COUNT(1)
        INTO L_CNT
        FROM FND_REQUEST_GROUPS FRG,
             FND_APPLICATION    FA
       WHERE FRG.APPLICATION_ID      = FA.APPLICATION_ID
         AND FRG.REQUEST_GROUP_NAME  = REC_GRP.GRP_NAME
         AND FA.APPLICATION_SHORT_NAME = REC_GRP.GRP_APP;

      IF L_CNT > 0 THEN
         IF NOT FND_PROGRAM.PROGRAM_IN_GROUP(
                   PROGRAM_SHORT_NAME  => L_PROG_NAME,
                   PROGRAM_APPLICATION => L_APP_SHORT_NAME,
                   REQUEST_GROUP       => REC_GRP.GRP_NAME,
                   GROUP_APPLICATION   => REC_GRP.GRP_APP) THEN
            FND_PROGRAM.ADD_TO_GROUP(
               PROGRAM_SHORT_NAME  => L_PROG_NAME,
               PROGRAM_APPLICATION => L_APP_SHORT_NAME,
               REQUEST_GROUP       => REC_GRP.GRP_NAME,
               GROUP_APPLICATION   => REC_GRP.GRP_APP
            );
            IF FND_PROGRAM.MESSAGE IS NOT NULL THEN
               RAISE_APPLICATION_ERROR(-20001, '挂载请求组失败(' || REC_GRP.GRP_NAME || ')：' || FND_PROGRAM.MESSAGE);
            END IF;
            LOG('已挂载请求组：' || REC_GRP.GRP_NAME || ' (' || REC_GRP.GRP_APP || ')');
         ELSE
            LOG('请求组已存在挂载，跳过：' || REC_GRP.GRP_NAME || ' (' || REC_GRP.GRP_APP || ')');
         END IF;
      END IF;
   END LOOP;

   -- 7. 幂等注册历史存量隔离 Profile：CUX_ERP_CREDIT_ZERO_START_DATE（站点默认 2026-12-01，不覆盖已配置值）。
   SELECT COUNT(1)
     INTO L_CNT
     FROM FND_PROFILE_OPTIONS FPO
    WHERE FPO.PROFILE_OPTION_NAME = L_PROFILE_NAME;

   IF L_CNT = 0 THEN
      SELECT FND_PROFILE_OPTIONS_S.NEXTVAL INTO L_PROFILE_OPTION_ID FROM DUAL;

      INSERT INTO FND_PROFILE_OPTIONS
        (APPLICATION_ID, PROFILE_OPTION_ID, PROFILE_OPTION_NAME,
         LAST_UPDATE_DATE, LAST_UPDATED_BY, CREATION_DATE, CREATED_BY, LAST_UPDATE_LOGIN,
         WRITE_ALLOWED_FLAG, READ_ALLOWED_FLAG, USER_CHANGEABLE_FLAG, USER_VISIBLE_FLAG,
         SITE_ENABLED_FLAG, SITE_UPDATE_ALLOWED_FLAG, APP_ENABLED_FLAG, APP_UPDATE_ALLOWED_FLAG,
         RESP_ENABLED_FLAG, RESP_UPDATE_ALLOWED_FLAG, USER_ENABLED_FLAG, USER_UPDATE_ALLOWED_FLAG,
         START_DATE_ACTIVE, END_DATE_ACTIVE, HIERARCHY_TYPE,
         SERVER_ENABLED_FLAG, ORG_ENABLED_FLAG, SERVER_UPDATE_ALLOWED_FLAG,
         ORG_UPDATE_ALLOWED_FLAG, SERVERRESP_ENABLED_FLAG, SERVERRESP_UPDATE_ALLOWED_FLAG)
      VALUES
        (L_APP_ID, L_PROFILE_OPTION_ID, L_PROFILE_NAME,
         SYSDATE, L_USER_ID, SYSDATE, L_USER_ID, L_LOGIN_ID,
         'Y', 'Y', 'Y', 'Y',
         'Y', 'Y', 'Y', 'Y',
         'Y', 'Y', 'Y', 'Y',
         TRUNC(SYSDATE), NULL, 'SECURITY',
         'N', 'N', 'N',
         'N', 'N', 'N');
      LOG('Profile 注册完成，PROFILE_OPTION_ID=' || L_PROFILE_OPTION_ID);
   ELSE
      SELECT FPO.PROFILE_OPTION_ID
        INTO L_PROFILE_OPTION_ID
        FROM FND_PROFILE_OPTIONS FPO
       WHERE FPO.PROFILE_OPTION_NAME = L_PROFILE_NAME;
      LOG('Profile 已存在，PROFILE_OPTION_ID=' || L_PROFILE_OPTION_ID);
   END IF;

   FOR REC_LANG IN (SELECT 'ZHS' AS LANG FROM DUAL UNION ALL SELECT 'US' FROM DUAL) LOOP
      SELECT COUNT(1)
        INTO L_CNT
        FROM FND_PROFILE_OPTIONS_TL FPT
       WHERE FPT.PROFILE_OPTION_NAME = L_PROFILE_NAME
         AND FPT.LANGUAGE            = REC_LANG.LANG;

      IF L_CNT = 0 THEN
         INSERT INTO FND_PROFILE_OPTIONS_TL
           (PROFILE_OPTION_NAME, LANGUAGE, USER_PROFILE_OPTION_NAME,
            CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, LAST_UPDATE_LOGIN,
            DESCRIPTION, SOURCE_LANG)
         VALUES
           (L_PROFILE_NAME,
            REC_LANG.LANG,
            CASE WHEN REC_LANG.LANG = 'ZHS'
                 THEN 'CUX:ERP计提反冲0金额付款起始日期'
                 ELSE 'CUX: ERP Accrual Credit Zero Payment Start Date' END,
            L_USER_ID, SYSDATE, L_USER_ID, SYSDATE, L_LOGIN_ID,
            CASE WHEN REC_LANG.LANG = 'ZHS'
                 THEN 'CUX_ERP贷项发票反冲生成0金额付款批量模式默认扫描起始GL日期（YYYY-MM-DD），用于隔离历史已关期旧票'
                 ELSE 'Default start GL date (YYYY-MM-DD) for batch mode of CUXERPCREDITZEROPAYMENT' END,
            'ZHS');
      END IF;
   END LOOP;

   SELECT COUNT(1)
     INTO L_CNT
     FROM FND_PROFILE_OPTION_VALUES FPV
    WHERE FPV.PROFILE_OPTION_ID = L_PROFILE_OPTION_ID
      AND FPV.LEVEL_ID          = 10001;

   IF L_CNT = 0 THEN
      INSERT INTO FND_PROFILE_OPTION_VALUES
        (APPLICATION_ID, PROFILE_OPTION_ID, LEVEL_ID, LEVEL_VALUE,
         LAST_UPDATE_DATE, LAST_UPDATED_BY, CREATION_DATE, CREATED_BY, LAST_UPDATE_LOGIN,
         PROFILE_OPTION_VALUE, LEVEL_VALUE_APPLICATION_ID, LEVEL_VALUE2)
      VALUES
        (L_APP_ID, L_PROFILE_OPTION_ID, 10001, 0,
         SYSDATE, L_USER_ID, SYSDATE, L_USER_ID, L_LOGIN_ID,
         L_DEFAULT_START_DATE, NULL, NULL);
      LOG('已初始化 Profile 站点级默认值：' || L_DEFAULT_START_DATE);
   ELSE
      LOG('Profile 站点级已有值，保持原值不覆盖');
   END IF;

   COMMIT;
   LOG('=== 并发程序、请求组与 Profile 全部注册成功 ===');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('注册失败并回滚：' || SQLERRM || ' - ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
      RAISE;
END;
/

EXIT;
