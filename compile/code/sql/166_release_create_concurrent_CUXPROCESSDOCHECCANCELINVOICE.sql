REM **************************************************************************
REM Program Name : create_concurrent_CUXPROCESSDOCHECCANCELINVOICE.sql
REM Author       : liguanghua
REM Created      : 2026-09-01
REM Purpose      : 注册 EBS 标准并发程序 CUXPROCESSDOCHECCANCELINVOICE
REM                (CUX_HEC发票取消处理程序) 及参数，并挂载到应付/通用请求组
REM Execution Method : PL/SQL Stored Procedure (I)
REM Execution File   : CUX_PROCESS_DOC_HEC_PCK.PROCESS_CANCEL_INVOICE
REM Parameters       :
REM   10: P_COMPANY_CODE (公司代码, CUX_HEC_DOC_COMPANY, 可选)
REM   20: P_INVOICE_NUM  (发票编号, 240 Characters, 可选)
REM Request Groups   :
REM   - All Reports (SQLAP)
REM   - CUX_US_AP_All_Reports (SQLAP)
REM   - CUX_US_FIN_All_Reports (CUX)
REM   - CUX_ALL (CUX)
REM **************************************************************************

SET SERVEROUTPUT ON
SET VERIFY OFF

DECLARE
   L_EXEC_NAME          VARCHAR2(50)  := 'CUXPROCESSDOCHECCANCELINVOICE';
   L_PROG_NAME          VARCHAR2(50)  := 'CUXPROCESSDOCHECCANCELINVOICE';
   L_PROG_USER_NAME     VARCHAR2(240) := 'CUX_HEC发票取消处理程序';
   L_PROG_DESC          VARCHAR2(240) := 'CUX: HEC发票取消异步处理并发程序';
   L_EXEC_FILE          VARCHAR2(240) := 'CUX_PROCESS_DOC_HEC_CANCEL_INVOICE_PKG.PROCESS_CANCEL_INVOICE';
   L_APP_SHORT_NAME     VARCHAR2(30)  := 'CUX';
   L_CNT                NUMBER;

   PROCEDURE LOG(P_MSG IN VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE('[' || TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || '] ' || P_MSG);
   END LOG;
BEGIN
   LOG('=== 开始注册发票取消并发程序与挂载请求组 ===');

   -- 1. 幂等性清理历史并发程序定义
   IF FND_PROGRAM.PROGRAM_EXISTS(PROGRAM => L_PROG_NAME, APPLICATION => L_APP_SHORT_NAME) THEN
      LOG('检测到并发程序 ' || L_PROG_NAME || ' 已存在，先执行清理...');
      FND_PROGRAM.DELETE_PROGRAM(PROGRAM_SHORT_NAME => L_PROG_NAME, APPLICATION => L_APP_SHORT_NAME);
      LOG('历史并发程序 ' || L_PROG_NAME || ' 删除完成');
   END IF;

   -- 2. 幂等性清理历史可执行定义
   IF FND_PROGRAM.EXECUTABLE_EXISTS(EXECUTABLE_SHORT_NAME => L_EXEC_NAME, APPLICATION => L_APP_SHORT_NAME) THEN
      LOG('检测到可执行 ' || L_EXEC_NAME || ' 已存在，先执行清理...');
      FND_PROGRAM.DELETE_EXECUTABLE(EXECUTABLE_SHORT_NAME => L_EXEC_NAME, APPLICATION => L_APP_SHORT_NAME);
      LOG('历史可执行 ' || L_EXEC_NAME || ' 删除完成');
   END IF;

   -- 3. 注册可执行 (EXECUTABLE)
   LOG('正在注册可执行: ' || L_EXEC_NAME || ' -> ' || L_EXEC_FILE);
   FND_PROGRAM.EXECUTABLE(
      EXECUTABLE          => L_EXEC_NAME,
      APPLICATION         => L_APP_SHORT_NAME,
      SHORT_NAME          => L_EXEC_NAME,
      DESCRIPTION         => L_PROG_DESC,
      EXECUTION_METHOD    => 'PL/SQL Stored Procedure',
      EXECUTION_FILE_NAME => L_EXEC_FILE
   );
   LOG('可执行注册成功');

   -- 4. 注册并发程序 (CONCURRENT PROGRAM)
   LOG('正在注册并发程序: ' || L_PROG_NAME || ' (' || L_PROG_USER_NAME || ')');
   FND_PROGRAM.REGISTER(
      PROGRAM                => L_PROG_USER_NAME,
      APPLICATION            => L_APP_SHORT_NAME,
      ENABLED                => 'Y',
      SHORT_NAME             => L_PROG_NAME,
      DESCRIPTION            => L_PROG_DESC,
      EXECUTABLE_SHORT_NAME  => L_EXEC_NAME,
      EXECUTABLE_APPLICATION => L_APP_SHORT_NAME,
      USE_IN_SRS             => 'Y',
      STYLE                  => 'LANDSCAPE',
      SAVE_OUTPUT            => 'Y'
   );
   LOG('并发程序注册成功');

   -- 5. 添加参数 10: 公司代码 (P_COMPANY_CODE)
   LOG('正在添加参数 10: 公司代码 (P_COMPANY_CODE)');
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 10,
      PARAMETER                     => 'P_COMPANY_CODE',
      DESCRIPTION                   => '公司代码(可选，默认全部)',
      ENABLED                       => 'Y',
      VALUE_SET                     => 'CUX_HEC_DOC_COMPANY',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 30,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '公司代码',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 6. 添加参数 20: 发票编号 (P_INVOICE_NUM)
   LOG('正在添加参数 20: 发票编号 (P_INVOICE_NUM)');
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 20,
      PARAMETER                     => 'P_INVOICE_NUM',
      DESCRIPTION                   => '发票编号(可选，默认全部)',
      ENABLED                       => 'Y',
      VALUE_SET                     => '240 Characters',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 50,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '发票编号',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 6.1 添加参数 30: 是否自动撤销核销 (P_AUTO_UNAPPLY)
   LOG('正在添加参数 30: 是否自动撤销核销 (P_AUTO_UNAPPLY)');
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 30,
      PARAMETER                     => 'P_AUTO_UNAPPLY',
      DESCRIPTION                   => '存在预付款核销时是否自动撤销核销(默认是)',
      ENABLED                       => 'Y',
      VALUE_SET                     => 'AP_SRS_YES_NO_MAND',
      DEFAULT_TYPE                  => 'Constant',
      DEFAULT_VALUE                 => 'Y',
      REQUIRED                      => 'Y',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 10,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '是否自动撤销核销',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );

   -- 6.2 添加参数 40: 取消人员工号 (P_EMPLOYEE_NUMBER)
   LOG('正在添加参数 40: 取消人员工号 (P_EMPLOYEE_NUMBER)');
   FND_PROGRAM.PARAMETER(
      PROGRAM_SHORT_NAME            => L_PROG_NAME,
      APPLICATION                   => L_APP_SHORT_NAME,
      SEQUENCE                      => 40,
      PARAMETER                     => 'P_EMPLOYEE_NUMBER',
      DESCRIPTION                   => '取消经办人员工号(可选，留空使用接口表工号)',
      ENABLED                       => 'Y',
      VALUE_SET                     => '100 Characters',
      DEFAULT_TYPE                  => NULL,
      DEFAULT_VALUE                 => NULL,
      REQUIRED                      => 'N',
      ENABLE_SECURITY               => 'N',
      RANGE                         => NULL,
      DISPLAY                       => 'Y',
      DISPLAY_SIZE                  => 30,
      DESCRIPTION_SIZE              => 50,
      CONCATENATED_DESCRIPTION_SIZE => 50,
      PROMPT                        => '取消人员工号',
      TOKEN                         => NULL,
      CD_PARAMETER                  => NULL
   );
   LOG('并发程序参数添加完成');

   -- 7. 挂载到请求组 (REQUEST GROUPS)
   FOR REC_GRP IN (
      SELECT 'All Reports' AS GRP_NAME, 'SQLAP' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT 'CUX_US_AP_All_Reports' AS GRP_NAME, 'SQLAP' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT '150_应付请求' AS GRP_NAME, 'SQLAP' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT 'CUX_US_FIN_All_Reports' AS GRP_NAME, 'CUX' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT 'CUX_ALL' AS GRP_NAME, 'CUX' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT 'All Reports' AS GRP_NAME, 'MFG' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT 'All Reports' AS GRP_NAME, 'CUN' AS GRP_APP FROM DUAL
      UNION ALL
      SELECT 'GL Concurrent Program Group' AS GRP_NAME, 'SQLGL' AS GRP_APP FROM DUAL
   ) LOOP
      -- 检查请求组是否存在
      SELECT COUNT(1)
        INTO L_CNT
        FROM FND_REQUEST_GROUPS FRG,
             FND_APPLICATION FA
       WHERE FRG.APPLICATION_ID = FA.APPLICATION_ID
         AND FRG.REQUEST_GROUP_NAME = REC_GRP.GRP_NAME
         AND FA.APPLICATION_SHORT_NAME = REC_GRP.GRP_APP;

      IF L_CNT > 0 THEN
         IF NOT FND_PROGRAM.PROGRAM_IN_GROUP(
                   PROGRAM_SHORT_NAME  => L_PROG_NAME,
                   PROGRAM_APPLICATION => L_APP_SHORT_NAME,
                   REQUEST_GROUP       => REC_GRP.GRP_NAME,
                   GROUP_APPLICATION   => REC_GRP.GRP_APP) THEN
            LOG('正在挂载到请求组: ' || REC_GRP.GRP_NAME || ' (' || REC_GRP.GRP_APP || ')');
            FND_PROGRAM.ADD_TO_GROUP(
               PROGRAM_SHORT_NAME  => L_PROG_NAME,
               PROGRAM_APPLICATION => L_APP_SHORT_NAME,
               REQUEST_GROUP       => REC_GRP.GRP_NAME,
               GROUP_APPLICATION   => REC_GRP.GRP_APP
            );
            LOG('成功挂载到请求组: ' || REC_GRP.GRP_NAME);
         ELSE
            LOG('已存在于请求组: ' || REC_GRP.GRP_NAME || '，跳过挂载');
         END IF;
      ELSE
         LOG('未找到请求组 ' || REC_GRP.GRP_NAME || ' (' || REC_GRP.GRP_APP || ')，跳过挂载');
      END IF;
   END LOOP;

   COMMIT;
   LOG('=== 并发程序注册与请求组挂载全部完成！ ===');
EXCEPTION
   WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('注册失败并回滚：' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
      RAISE;
END;
/
