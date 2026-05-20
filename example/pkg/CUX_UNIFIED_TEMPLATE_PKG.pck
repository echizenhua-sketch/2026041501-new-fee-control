CREATE OR REPLACE PACKAGE CUX_UNIFIED_TEMPLATE_PKG IS
   /**************************************************************************
   REM Copyright (c) 2025 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : CUX_UNIFIED_TEMPLATE_PKG
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              : 统一的Oracle PL/SQL包模板
   REM                           融合了多种最佳实践和标准框架
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2025-01-20   TEMPLATE         First Version - Unified Template
   REM
   REM **************************************************************************/

   /* ===============================================================
   *    Program Name:   MAIN
   *    Author      :   [AUTHOR_NAME]
   *    Date        :   [CREATE_DATE]
   *    Purpose     :   [PURPOSE_DESCRIPTION]
   *    PARAMETER   :   ITEM                           DESC
                        P_API_VERSION                  API版本号
                        [PARAM1_NAME]                  [PARAM1_DESC]
                        [PARAM2_NAME]                  [PARAM2_DESC]
                        [PARAM3_NAME]                  [PARAM3_DESC]
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     [CREATE_DATE]   [AUTHOR_NAME]     Creation
     ===============================================================*/

   PROCEDURE MAIN(ERRBUF            OUT NOCOPY VARCHAR2,
                  RETCODE           OUT NOCOPY NUMBER,
                  P_API_VERSION     IN NUMBER DEFAULT 1.0,
                  P_PARAM1          IN VARCHAR2 DEFAULT NULL,
                  P_PARAM2          IN VARCHAR2 DEFAULT NULL,
                  P_PARAM3          IN NUMBER DEFAULT NULL);

END CUX_UNIFIED_TEMPLATE_PKG;
/

CREATE OR REPLACE PACKAGE BODY CUX_UNIFIED_TEMPLATE_PKG IS
   /**************************************************************************
   REM Copyright (c) 2025 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : CUX_UNIFIED_TEMPLATE_PKG
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              : 统一的Oracle PL/SQL包模板
   REM                           融合了多种最佳实践和标准框架
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2025-01-20   TEMPLATE         First Version - Unified Template
   REM
   REM **************************************************************************/

   -- =======================================================================
   -- 全局常量定义区域
   -- =======================================================================
   G_PKG_NAME   CONSTANT VARCHAR2(30) := 'CUX_UNIFIED_TEMPLATE_PKG';
   G_API_VERSION CONSTANT NUMBER := 1.0;

   -- FND调试配置
   G_MRP_DEBUG  CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('MRP_DEBUG'), 'N');
   G_DEBUG      CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'), 'N');
   G_LOG_LEVEL  CONSTANT NUMBER := FND_LOG.G_CURRENT_RUNTIME_LEVEL;

   -- FND全局设置
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;
   G_USER_ID    CONSTANT NUMBER := FND_GLOBAL.USER_ID;
   G_LOGIN_ID   CONSTANT NUMBER := FND_GLOBAL.LOGIN_ID;
   G_PGM_APP_ID CONSTANT NUMBER := FND_GLOBAL.PROG_APPL_ID;
   G_PGM_ID     CONSTANT NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;

   -- =======================================================================
   -- 基础工具过程
   -- =======================================================================

   /*=============================================================================
   Procedure :  LOG_MSG
   Purpose   :  输出日志信息到LOG文件
   ===============================================================================*/
   PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.LOG, TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' - ' || P_MSG);
   END LOG_MSG;

   /*============================================================================
   Procedure :  OUT_MSG
   Purpose   :  输出信息到OUTPUT文件
   ==============================================================================*/
   PROCEDURE OUT_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.OUTPUT, P_MSG);
   END OUT_MSG;

   /*============================================================================
   Procedure :  DEBUG
   Purpose   :  可配置的调试输出
   ==============================================================================*/
   PROCEDURE DEBUG(P_MESSAGE    IN VARCHAR2,
                   P_MODULE     IN VARCHAR2 DEFAULT G_PKG_NAME,
                   P_LEVEL      IN NUMBER DEFAULT FND_LOG.LEVEL_STATEMENT) IS
      L_MSG_LEVEL  NUMBER;
      L_MSG_MODULE VARCHAR2(256);
      L_MESSAGE    VARCHAR2(32767);
   BEGIN
      L_MESSAGE    := SUBSTRB(P_MESSAGE, 1, 500);
      L_MSG_LEVEL  := P_LEVEL;
      L_MSG_MODULE := P_MODULE;

      -- MRP调试模式
      IF G_MRP_DEBUG = 'Y' THEN
         LOG_MSG(G_PKG_NAME || ': ' || L_MESSAGE);
      ELSIF (INSTRB(UPPER(L_MESSAGE), 'EXCEPTION') <> 0) THEN
         LOG_MSG(G_PKG_NAME || ': ' || L_MESSAGE);
      END IF;

      -- 异常信息强制输出
      IF (INSTRB(UPPER(L_MESSAGE), 'EXCEPTION') <> 0) THEN
         L_MSG_LEVEL := FND_LOG.LEVEL_EXCEPTION;
      END IF;

      -- FND日志输出
      IF L_MSG_LEVEL <> FND_LOG.LEVEL_EXCEPTION AND G_DEBUG = 'N' THEN
         RETURN;
      END IF;

      IF (L_MSG_LEVEL >= FND_LOG.G_CURRENT_RUNTIME_LEVEL) THEN
         FND_LOG.STRING(L_MSG_LEVEL, L_MSG_MODULE, SUBSTRB(P_MESSAGE, 1, 4000));
      END IF;

   EXCEPTION
      WHEN OTHERS THEN
         NULL; -- 避免调试过程本身出错影响主流程
   END DEBUG;

   /*============================================================================
   Procedure :  PRINT_MESSAGE_STACK
   Purpose   :  打印FND消息栈到日志文件
   ==============================================================================*/
   PROCEDURE PRINT_MESSAGE_STACK IS
      L_MSG_COUNT NUMBER;
      L_MSG_DATA  VARCHAR2(8000);
   BEGIN
      FND_MSG_PUB.COUNT_AND_GET(P_COUNT   => L_MSG_COUNT,
                                P_DATA    => L_MSG_DATA,
                                P_ENCODED => FND_API.G_FALSE);

      IF (L_MSG_COUNT > 1) THEN
         FOR I IN 1 .. L_MSG_COUNT LOOP
            L_MSG_DATA := FND_MSG_PUB.GET(I, FND_API.G_FALSE);
            LOG_MSG('Message ' || I || ': ' || L_MSG_DATA);
         END LOOP;
      ELSIF (L_MSG_COUNT = 1) THEN
         LOG_MSG('Message: ' || L_MSG_DATA);
      END IF;

      -- 重新初始化消息列表
      FND_MSG_PUB.INITIALIZE;

   END PRINT_MESSAGE_STACK;

   -- =======================================================================
   -- 通用服务过程
   -- =======================================================================

   /*============================================================================
   Procedure :  CHECK_PROGRAM_RUNNING
   Purpose   :  检查同名程序是否正在运行，防止重复提交
   ==============================================================================*/
   PROCEDURE CHECK_PROGRAM_RUNNING(P_PROGRAM_NAME IN VARCHAR2,
                                   P_APP_ID       IN NUMBER,
                                   P_ORG_ID       IN NUMBER DEFAULT NULL,
                                   X_RUNNING      OUT NOCOPY VARCHAR2,
                                   X_STATUS       OUT NOCOPY VARCHAR2,
                                   X_MESSAGE      OUT NOCOPY VARCHAR2) IS

      CURSOR CUR_RUNNING_PROGRAMS IS
         SELECT FCP.USER_CONCURRENT_PROGRAM_NAME
           FROM FND_CONCURRENT_REQUESTS    FCR,
                FND_CONCURRENT_PROGRAMS_VL FCP
          WHERE FCR.PROGRAM_APPLICATION_ID = P_APP_ID
            AND FCP.APPLICATION_ID = P_APP_ID
            AND FCR.PHASE_CODE = 'R'
            AND FCR.REQUEST_ID <> NVL(G_REQUEST_ID, -1)
            AND FCR.CONCURRENT_PROGRAM_ID = FCP.CONCURRENT_PROGRAM_ID
            AND FCP.CONCURRENT_PROGRAM_NAME = P_PROGRAM_NAME
            AND (P_ORG_ID IS NULL OR FCR.ARGUMENT1 = TO_CHAR(P_ORG_ID))
            AND ROWNUM = 1;

      L_PROGRAM_NAME VARCHAR2(100);
   BEGIN
      DEBUG('CHECK_PROGRAM_RUNNING(+)', G_PKG_NAME || '.CHECK_PROGRAM_RUNNING');
      DEBUG('  P_PROGRAM_NAME: ' || P_PROGRAM_NAME);
      DEBUG('  P_APP_ID: ' || P_APP_ID);
      DEBUG('  P_ORG_ID: ' || P_ORG_ID);

      X_STATUS  := 'S';
      X_MESSAGE := '';

      OPEN CUR_RUNNING_PROGRAMS;
      FETCH CUR_RUNNING_PROGRAMS INTO L_PROGRAM_NAME;

      IF CUR_RUNNING_PROGRAMS%FOUND THEN
         X_RUNNING := 'Y';
         X_MESSAGE := '程序 ' || P_PROGRAM_NAME || ' 正在运行中，请稍后再试。';
         DEBUG('  程序正在运行: ' || L_PROGRAM_NAME);
      ELSE
         X_RUNNING := 'N';
         X_MESSAGE := '程序 ' || P_PROGRAM_NAME || ' 未在运行。';
         DEBUG('  程序未在运行');
      END IF;

      CLOSE CUR_RUNNING_PROGRAMS;

      DEBUG('  X_RUNNING: ' || X_RUNNING);
      DEBUG('CHECK_PROGRAM_RUNNING(-)', G_PKG_NAME || '.CHECK_PROGRAM_RUNNING');

   EXCEPTION
      WHEN OTHERS THEN
         IF CUR_RUNNING_PROGRAMS%ISOPEN THEN
            CLOSE CUR_RUNNING_PROGRAMS;
         END IF;
         X_STATUS  := 'E';
         X_MESSAGE := '检查程序运行状态时发生异常: ' || SQLERRM;
         DEBUG('EXCEPTION in CHECK_PROGRAM_RUNNING: ' || SQLERRM);
   END CHECK_PROGRAM_RUNNING;

   -- =======================================================================
   -- 业务处理框架
   -- =======================================================================

   /*============================================================================
   Procedure :  PROCESS_REQUEST
   Purpose   :  标准的业务处理框架，遵循Oracle API规范
   ==============================================================================*/
   PROCEDURE PROCESS_REQUEST(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                             X_MSG_COUNT     OUT NOCOPY NUMBER,
                             X_MSG_DATA      OUT NOCOPY VARCHAR2,
                             P_PARAM1        IN VARCHAR2,
                             P_PARAM2        IN VARCHAR2,
                             P_PARAM3        IN NUMBER) IS

      L_API_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST_SP';

      -- 示例游标 - 根据实际业务需求修改
      CURSOR CUR_BUSINESS_DATA IS
         SELECT SYSDATE AS CURRENT_TIME,
                USER AS CURRENT_USER,
                P_PARAM1 AS PARAM1_VALUE,
                P_PARAM2 AS PARAM2_VALUE,
                P_PARAM3 AS PARAM3_VALUE
           FROM DUAL;

      TYPE TBL_BUSINESS_DATA IS TABLE OF CUR_BUSINESS_DATA%ROWTYPE INDEX BY PLS_INTEGER;
      T_BUSINESS_DATA TBL_BUSINESS_DATA;

   BEGIN
      DEBUG('PROCESS_REQUEST(+)', G_PKG_NAME || '.' || L_API_NAME);

      -- 设置保存点
      SAVEPOINT PROCESS_REQUEST_SP;

      -- 初始化返回状态
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;

      -- 初始化消息列表
      IF FND_API.TO_BOOLEAN(P_INIT_MSG_LIST) THEN
         FND_MSG_PUB.INITIALIZE;
      END IF;

      -- 参数验证
      IF P_PARAM1 IS NULL THEN
         FND_MESSAGE.SET_NAME('FND', 'FND_GENERIC_MESSAGE');
         FND_MESSAGE.SET_TOKEN('MESSAGE', '参数P_PARAM1不能为空');
         FND_MSG_PUB.ADD;
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      DEBUG('开始处理业务逻辑');
      DEBUG('  P_PARAM1: ' || P_PARAM1);
      DEBUG('  P_PARAM2: ' || P_PARAM2);
      DEBUG('  P_PARAM3: ' || P_PARAM3);

      -- 打开游标，批量获取数据
      OPEN CUR_BUSINESS_DATA;
      FETCH CUR_BUSINESS_DATA BULK COLLECT INTO T_BUSINESS_DATA;
      CLOSE CUR_BUSINESS_DATA;

      DEBUG('获取到 ' || T_BUSINESS_DATA.COUNT || ' 条记录');

      -- 处理业务数据
      FOR I IN 1 .. T_BUSINESS_DATA.COUNT LOOP

         -- =======================================================
         -- 在此处添加具体的业务逻辑
         -- =======================================================

         DEBUG('处理第 ' || I || ' 条记录');

         -- 示例：简单的数据验证
         IF T_BUSINESS_DATA(I).PARAM3_VALUE < 0 THEN
            FND_MESSAGE.SET_NAME('FND', 'FND_GENERIC_MESSAGE');
            FND_MESSAGE.SET_TOKEN('MESSAGE', '参数P_PARAM3不能为负数');
            FND_MSG_PUB.ADD;
            RAISE FND_API.G_EXC_ERROR;
         END IF;

         -- 示例：输出处理结果
         OUT_MSG('处理记录 ' || I || ': ' ||
                 T_BUSINESS_DATA(I).CURRENT_TIME || ' | ' ||
                 T_BUSINESS_DATA(I).PARAM1_VALUE);

      END LOOP;

      DEBUG('业务逻辑处理完成');

      -- 提交事务
      IF FND_API.TO_BOOLEAN(P_COMMIT) THEN
         COMMIT;
         DEBUG('事务已提交');
      END IF;

      DEBUG('PROCESS_REQUEST(-)', G_PKG_NAME || '.' || L_API_NAME);

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK TO PROCESS_REQUEST_SP;
         DEBUG('EXCEPTION: FND_API.G_EXC_ERROR in ' || L_API_NAME);
         DEBUG('format_error_backtrace: ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);

      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK TO PROCESS_REQUEST_SP;
         DEBUG('EXCEPTION: FND_API.G_EXC_UNEXPECTED_ERROR in ' || L_API_NAME);
         DEBUG('format_error_backtrace: ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);

      WHEN OTHERS THEN
         ROLLBACK TO PROCESS_REQUEST_SP;
         DEBUG('EXCEPTION: OTHERS in ' || L_API_NAME || ' - ' || SQLERRM);
         DEBUG('format_error_backtrace: ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END PROCESS_REQUEST;

   -- =======================================================================
   -- 主入口过程
   -- =======================================================================

   /* ===============================================================
   *    Program Name:   MAIN
   *    Author      :   [AUTHOR_NAME]
   *    Date        :   [CREATE_DATE]
   *    Purpose     :   [PURPOSE_DESCRIPTION]
   *    PARAMETER   :   ITEM                           DESC
                        P_API_VERSION                  API版本号
                        [PARAM1_NAME]                  [PARAM1_DESC]
                        [PARAM2_NAME]                  [PARAM2_DESC]
                        [PARAM3_NAME]                  [PARAM3_DESC]
   *    Update History
   *    Version    Date         Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     [CREATE_DATE]   [AUTHOR_NAME]     Creation
     ===============================================================*/

   PROCEDURE MAIN(ERRBUF            OUT NOCOPY VARCHAR2,
                  RETCODE           OUT NOCOPY NUMBER,
                  P_API_VERSION     IN NUMBER DEFAULT 1.0,
                  P_PARAM1          IN VARCHAR2 DEFAULT NULL,
                  P_PARAM2          IN VARCHAR2 DEFAULT NULL,
                  P_PARAM3          IN NUMBER DEFAULT NULL) IS

      L_API_NAME CONSTANT VARCHAR2(30) := 'MAIN';
      L_MODULE   CONSTANT VARCHAR2(100) := G_PKG_NAME || '.' || L_API_NAME;

      -- FND日志级别常量
      L_UNEXPLOG CONSTANT BOOLEAN := (FND_LOG.LEVEL_UNEXPECTED >= G_LOG_LEVEL) AND
                                     FND_LOG.TEST(FND_LOG.LEVEL_UNEXPECTED, L_MODULE);
      L_ERRORLOG CONSTANT BOOLEAN := L_UNEXPLOG AND (FND_LOG.LEVEL_ERROR >= G_LOG_LEVEL);
      L_EVENTLOG CONSTANT BOOLEAN := L_ERRORLOG AND (FND_LOG.LEVEL_EVENT >= G_LOG_LEVEL);
      L_PROCLOG  CONSTANT BOOLEAN := L_EVENTLOG AND (FND_LOG.LEVEL_PROCEDURE >= G_LOG_LEVEL);
      L_STMTLOG  CONSTANT BOOLEAN := L_PROCLOG AND (FND_LOG.LEVEL_STATEMENT >= G_LOG_LEVEL);

      -- 业务变量
      L_RETURN_STATUS VARCHAR2(30);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(4000);

      -- 程序运行检查变量
      L_PROGRAM_NAME  VARCHAR2(30) := 'CUX_TEMPLATE_PROGRAM'; -- 修改为实际的程序名
      L_APP_ID        NUMBER := 20003; -- 修改为实际的应用ID
      X_RUNNING       VARCHAR2(1);
      X_CHECK_STATUS  VARCHAR2(1);
      X_CHECK_MESSAGE VARCHAR2(4000);

      -- 自定义异常
      PROGRAM_ALREADY_RUNNING EXCEPTION;
      PROGRAM_CHECK_ERROR     EXCEPTION;
      API_VERSION_INCOMPATIBLE EXCEPTION;

   BEGIN
      -- 初始化返回值
      RETCODE := 0;
      ERRBUF  := NULL;

      DEBUG('MAIN(+)', L_MODULE);

      -- 输出并发程序头部信息
      CUX_CONC_UTL.LOG_HEADER;

      LOG_MSG('========================================');
      LOG_MSG('程序开始执行: ' || G_PKG_NAME);
      LOG_MSG('请求ID: ' || G_REQUEST_ID);
      LOG_MSG('用户ID: ' || G_USER_ID);
      LOG_MSG('参数信息:');
      LOG_MSG('  P_API_VERSION: ' || P_API_VERSION);
      LOG_MSG('  P_PARAM1: ' || P_PARAM1);
      LOG_MSG('  P_PARAM2: ' || P_PARAM2);
      LOG_MSG('  P_PARAM3: ' || P_PARAM3);
      LOG_MSG('========================================');

      -- API版本兼容性检查
      IF NOT FND_API.COMPATIBLE_API_CALL(G_API_VERSION, P_API_VERSION, L_API_NAME, G_PKG_NAME) THEN
         RAISE API_VERSION_INCOMPATIBLE;
      END IF;

      -- 初始化FND消息
      FND_MSG_PUB.INITIALIZE;

      -- 检查程序是否已在运行
      CHECK_PROGRAM_RUNNING(P_PROGRAM_NAME => L_PROGRAM_NAME,
                            P_APP_ID       => L_APP_ID,
                            P_ORG_ID       => NULL, -- 如果需要按组织检查，传入组织ID
                            X_RUNNING      => X_RUNNING,
                            X_STATUS       => X_CHECK_STATUS,
                            X_MESSAGE      => X_CHECK_MESSAGE);

      IF X_CHECK_STATUS <> 'S' THEN
         RAISE PROGRAM_CHECK_ERROR;
      END IF;

      IF X_RUNNING = 'Y' THEN
         RAISE PROGRAM_ALREADY_RUNNING;
      END IF;

      -- 调用业务处理过程
      PROCESS_REQUEST(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA,
                      P_PARAM1        => P_PARAM1,
                      P_PARAM2        => P_PARAM2,
                      P_PARAM3        => P_PARAM3);

      -- 检查处理结果
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      -- 输出成功信息
      LOG_MSG('========================================');
      LOG_MSG('程序执行完成: ' || G_PKG_NAME);
      LOG_MSG('执行状态: 成功');
      LOG_MSG('========================================');

      OUT_MSG('程序执行成功完成。');

      -- 输出并发程序尾部信息
      CUX_CONC_UTL.LOG_FOOTER;

      DEBUG('MAIN(-)', L_MODULE);

   EXCEPTION
      WHEN API_VERSION_INCOMPATIBLE THEN
         RETCODE := 2;
         ERRBUF  := 'API版本不兼容。要求版本: ' || G_API_VERSION || ', 提供版本: ' || P_API_VERSION;
         LOG_MSG('ERROR: ' || ERRBUF);
         OUT_MSG('ERROR: ' || ERRBUF);

      WHEN PROGRAM_ALREADY_RUNNING THEN
         RETCODE := 1;
         ERRBUF  := X_CHECK_MESSAGE;
         LOG_MSG('WARNING: ' || ERRBUF);
         OUT_MSG('WARNING: ' || ERRBUF);

      WHEN PROGRAM_CHECK_ERROR THEN
         RETCODE := 2;
         ERRBUF  := '检查程序运行状态时发生错误: ' || X_CHECK_MESSAGE;
         LOG_MSG('ERROR: ' || ERRBUF);
         OUT_MSG('ERROR: ' || ERRBUF);

      WHEN FND_API.G_EXC_ERROR THEN
         RETCODE := 1;

         -- 记录消息栈
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST;
         END IF;

         -- 获取错误信息
         FND_MSG_PUB.COUNT_AND_GET(P_ENCODED => FND_API.G_FALSE,
                                   P_COUNT   => L_MSG_COUNT,
                                   P_DATA    => L_MSG_DATA);

         IF L_MSG_COUNT > 1 THEN
            L_MSG_DATA := FND_MSG_PUB.GET_DETAIL(P_MSG_INDEX => FND_MSG_PUB.G_FIRST,
                                                 P_ENCODED   => FND_API.G_FALSE);
         END IF;

         ERRBUF := L_MSG_DATA;
         LOG_MSG('ERROR: ' || ERRBUF);
         OUT_MSG('ERROR: ' || ERRBUF);

      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         RETCODE := 2;

         -- 记录消息栈
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST;
         END IF;

         -- 获取错误信息
         FND_MSG_PUB.COUNT_AND_GET(P_ENCODED => FND_API.G_FALSE,
                                   P_COUNT   => L_MSG_COUNT,
                                   P_DATA    => L_MSG_DATA);

         IF L_MSG_COUNT > 1 THEN
            L_MSG_DATA := FND_MSG_PUB.GET_DETAIL(P_MSG_INDEX => FND_MSG_PUB.G_FIRST,
                                                 P_ENCODED   => FND_API.G_FALSE);
         END IF;

         ERRBUF := L_MSG_DATA;
         LOG_MSG('UNEXPECTED ERROR: ' || ERRBUF);
         OUT_MSG('UNEXPECTED ERROR: ' || ERRBUF);

      WHEN OTHERS THEN
         RETCODE := 2;
         ERRBUF  := SUBSTRB(SQLERRM, 1, 240);

         -- 添加异常消息到栈
         FND_MSG_PUB.ADD_EXC_MSG(P_PKG_NAME       => G_PKG_NAME,
                                 P_PROCEDURE_NAME => L_API_NAME,
                                 P_ERROR_TEXT     => SUBSTRB(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || ' - ' || SQLERRM, 1, 240));

         -- 记录消息栈
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST;
         END IF;

         LOG_MSG('FATAL ERROR: ' || ERRBUF);
         LOG_MSG('Error Stack: ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         OUT_MSG('FATAL ERROR: ' || ERRBUF);

   END MAIN;

END CUX_UNIFIED_TEMPLATE_PKG;
/
