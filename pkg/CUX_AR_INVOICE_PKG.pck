CREATE OR REPLACE PACKAGE "APPS"."CUX_AR_INVOICE_PKG" IS

  /**************************************************************************
  REM Copyright (c) 2018 ALPHA Corporation China.
  REM                All rights reserved.
  REM ***********************************************************************
  REM File name                : cux_ar_invoice_pkg
  REM Doc Ref(s)               :
  REM Project                  :
  REM Description              : 模板
  REM
  REM Change History Information
  REM --------------------------
  REM Version  Date         Author           Change Reference / Description
  REM -------  -----------  ---------------  ------------------------------------
  REM 1.0      2019-08-15   IS_CHENMANQIONG   First Version
  REM
  REM **************************************************************************/
  PROCEDURE UPDATE_CUX_AR_INVOICE_LINE(P_HEADER_ID      IN NUMBER DEFAULT NULL,
                                       P_REQUEST_ID     IN VARCHAR2,
                                       P_PROCESS_STATUS IN VARCHAR2,
                                       P_STATUS         IN VARCHAR2,
                                       P_MESSAGE        IN VARCHAR2,
                                       P_MODULE         IN VARCHAR2 DEFAULT NULL);

  PROCEDURE UPDATE_CUX_AR_INVOICE_LINE(P_LINE_ID                 IN NUMBER DEFAULT NULL,
                                       P_HEADER_ID               IN NUMBER DEFAULT NULL,
                                       P_REQUEST_ID              IN VARCHAR2,
                                       P_PROCESS_STATUS          IN VARCHAR2,
                                       P_STATUS                  IN VARCHAR2,
                                       P_MESSAGE                 IN VARCHAR2,
                                       P_MODULE                  IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_CODE            IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_NO              IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_TOTAL_PRICE_TAX IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_DATE            IN VARCHAR2 DEFAULT NULL);

  PROCEDURE UPDATE_CUX_AR_INVOICE_HEADER(P_HEADER_ID      IN NUMBER,
                                         P_REQUEST_ID     IN VARCHAR2,
                                         P_PROCESS_STATUS IN VARCHAR2,
                                         P_MESSAGE        IN VARCHAR2,
                                         P_MODULE         IN VARCHAR2 DEFAULT NULL);

  PROCEDURE UPDATE_CUX_AR_INVOICE_INFO(P_HEADER_ID               IN NUMBER,
                                       P_REQUEST_ID              IN VARCHAR2,
                                       P_PROCESS_STATUS          IN VARCHAR2,
                                       P_STATUS                  IN VARCHAR2,
                                       P_MESSAGE                 IN VARCHAR2,
                                       P_MODULE                  IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_CODE            IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_NO              IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_TOTAL_PRICE_TAX IN VARCHAR2 DEFAULT NULL,
                                       P_INVOICE_DATE            IN VARCHAR2 DEFAULT NULL);

  --add by is_chenmanqiong 20190924 tb 7077 start 
  PROCEDURE ROW_TRANSFER_COLUMN_NEGATIVE(P_HEADER_ID               IN NUMBER,
                                         X_INVOICE_NO              OUT VARCHAR2,
                                         X_INVOICE_CODE            OUT VARCHAR2,
                                         X_INVOICE_TOTAL_PRICE_TAX OUT NUMBER,
                                         X_INVOICE_TIME            OUT DATE,
                                         X_STATUS                  OUT VARCHAR2,
                                         X_MSG                     OUT VARCHAR2);

  PROCEDURE ROW_TRANSFER_COLUMN(P_HEADER_ID               IN NUMBER,
                                X_INVOICE_NO              OUT VARCHAR2,
                                X_INVOICE_CODE            OUT VARCHAR2,
                                X_INVOICE_TOTAL_PRICE_TAX OUT NUMBER,
                                X_INVOICE_TIME            OUT DATE,
                                X_STATUS                  OUT VARCHAR2,
                                X_MSG                     OUT VARCHAR2);
  --add by is_chenmanqiong 20190924 tb 7077 end                                                                      

  --mod by is_chenmanqiong 20191108 tb WT-9821 start
  PROCEDURE CUX_BW_INVOICE_NUM(ERRBUF                OUT VARCHAR2,
                               RETCODE               OUT VARCHAR2,
                               X_INVOICE_NUM         OUT VARCHAR2,
                               P_SHORT_CODE          IN VARCHAR2,
                               P_INVOICE_PROCESS_NUM IN VARCHAR2);
  --mod by is_chenmanqiong 20191108 tb WT-9821 end                                                                                                    

/*===============================================================
  Program Name:   CUX_BW_OPEN_INVOICE_STATE
  Author      :   echizen_hua
  Created     :   2026-08-25
  Purpose     :   百望销项发票开票状态回写（支持按天数回溯过滤）
  Parameters  :
               out    ERRBUF          -- 错误信息
               out    RETCODE         -- 状态码 (0:成功, 1:警告, 2:错误)
               in     P_ORG_ID        -- 业务实体组织 ID
               in     P_DAYS          -- 回溯天数（跑最近 N 天内创建的数据）
               in     P_CUSTOMER_NAME -- 客户名称（选填）
  Return      :   无
  Description :   定时拉取百望开票结果并回写到 CUX_AR_INVOICE_HEADERS/LINES，
                  支持按天数参数过滤最近 N 天内创建的待开票/开票中及异常重试单据。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2019-08-15   IS_CHENMANQIONG   Creation
  V1.1      2026-08-25   echizen_hua       将 P_PERIOD 期间参数改为 P_DAYS 天数参数，按 CREATION_DATE 回溯最近 N 天内数据
===============================================================*/
  PROCEDURE CUX_BW_OPEN_INVOICE_STATE(ERRBUF          OUT VARCHAR2,
                                      RETCODE         OUT VARCHAR2,
                                      P_ORG_ID        IN NUMBER,
                                      P_DAYS          IN NUMBER,
                                      P_CUSTOMER_NAME IN VARCHAR2);

  --mod by is_chenmanqiong 20191212 tb WT-10829 start
  PROCEDURE PROCESS_STR(PRE_STR         IN VARCHAR2,
                        PRO_STR         OUT VARCHAR2,
                        X_RETURN_STATUS OUT VARCHAR2,
                        X_RETURN_MSG    OUT VARCHAR2);

  PROCEDURE GET_SPLIT_STR(PRE_SPLIT_STR   IN VARCHAR2,
                          START_STR       IN VARCHAR2,
                          END_STR         IN VARCHAR2,
                          SPLIT_STR       OUT VARCHAR2,
                          X_RETURN_STATUS OUT VARCHAR2,
                          X_RETURN_MSG    OUT VARCHAR2);
  --对切分字符串进行处理
  PROCEDURE PROCESS_SPLIT_STR(SPLIT_STR       IN VARCHAR2,
                              PRO_SPLIT_STR   OUT VARCHAR2,
                              X_RETURN_STATUS OUT VARCHAR2,
                              X_RETURN_MSG    OUT VARCHAR2);
  --mod by is_chenmanqiong 20191212 tb WT-10829 end

  PROCEDURE CUX_PUSH_INVOICE_BW(ERRBUF             OUT VARCHAR2,
                                RETCODE            OUT VARCHAR2,
                                P_PROCESS_GROUP_ID IN NUMBER DEFAULT NULL);

  /* ===============================================================
  *    PROGRAM NAME:   MAIN
  *    AUTHOR      :   IS_CHENMANQIONG
  *    DATE        :   2019-08-15
  *    PURPOSE     :   模板
  *    PARAMETER   :
                       OUT     ERRBUF              错误信息
  *                    OUT     RETCODE             返回标识（0正常，1警告，2错误）
                       IN      P_org_id            公司ID
                       IN      P_PERIOD            期间
  *    UPDATE HISTORY
  *    VERSION    DATE         NAME            DESCRIPTION
  *    --------  ----------  ---------------  --------------------
  *     V1.0     2019-08-15   IS_CHENMANQIONG CREATION
  ===============================================================*/

  PROCEDURE MAIN(ERRBUF   OUT VARCHAR2,
                 RETCODE  OUT VARCHAR2,
                 P_ORG_ID IN NUMBER,
                 --P_PERIOD        IN VARCHAR2,
                 P_START_DATE    IN VARCHAR2,
                 P_END_DATE      IN VARCHAR2,
                 P_CUSTOMER_NAME IN VARCHAR2);

END CUX_AR_INVOICE_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AR_INVOICE_PKG" IS
   /**************************************************************************
   REM Copyright (c) 2018 ALPHA Corporation China.
   REM                All rights reserved.
   REM ***********************************************************************
   REM File name                : cux_ar_invoice_pkg
   REM Doc Ref(s)               :
   REM Project                  :
   REM Description              : 模板
   REM
   REM Change History Information
   REM --------------------------
   REM Version  Date         Author           Change Reference / Description
   REM -------  -----------  ---------------  ------------------------------------
   REM 1.0      2019-08-15   IS_CHENMANQIONG   First Version
   REM
   REM **************************************************************************/
   G_PKG_NAME  CONSTANT VARCHAR2(30) := 'cux_ar_invoice_pkg';
   G_MRP_DEBUG CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('MRP_DEBUG'), 'N'); --MRP：调试模型
   G_DEBUG     CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'), 'N'); --FND：启用调试日志
   G_LOG_LEVEL CONSTANT NUMBER := FND_LOG.G_CURRENT_RUNTIME_LEVEL;

   G_USER_ID    NUMBER := FND_GLOBAL.USER_ID;
   G_RESP_ID    NUMBER := FND_PROFILE.VALUE('RESP_ID');
   G_APPL_ID    NUMBER := FND_PROFILE.VALUE('RESP_APPL_ID');
   G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;

   G_LOGIN_ID   NUMBER := FND_GLOBAL.LOGIN_ID;
   G_PGM_APP_ID NUMBER := FND_GLOBAL.PROG_APPL_ID;
   G_PGM_ID     NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;

   /*=============================================================================
   Procedure :  LOG
   Purpose : 日志信息
   ===============================================================================*/
   PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.LOG, P_MSG);
   END LOG_MSG;

   /*============================================================================
   Procedure :  OUTPUT
   Purpose : 输出信息
   ==============================================================================*/
   PROCEDURE OUT_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.OUTPUT, P_MSG);
   END OUT_MSG;

   /*==================================================
   Procedure Name :
       raise_exception
   Description:
        raise_exception
           
   Argument:
   
   History: 
       1.00  2019-07-23  ECHIZEN  Creation
   ==================================================*/
   PROCEDURE RAISE_EXCEPTION(P_RETURN_STATUS VARCHAR2) IS
   BEGIN
      IF (P_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (P_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
   END RAISE_EXCEPTION;

   /*============================================================================
   Procedure :  DEBUG
   Purpose : 调试输出
   ==============================================================================*/
   PROCEDURE DEBUG(LINE       IN VARCHAR2,
                   MSG_MODULE IN VARCHAR2 DEFAULT G_PKG_NAME,
                   MSG_LEVEL  IN NUMBER DEFAULT FND_LOG.LEVEL_STATEMENT) IS
   
      L_MSG_LEVEL      NUMBER;
      L_MSG_MODULE     VARCHAR2(256);
      L_BEG_END_SUFFIX VARCHAR2(15);
      L_ORG_CNT        NUMBER;
      L_LINE           VARCHAR2(32767);
   BEGIN
      L_LINE := SUBSTRB(LINE, 1, 500);
   
      L_MSG_LEVEL  := MSG_LEVEL;
      L_MSG_MODULE := MSG_MODULE;
   
      IF G_MRP_DEBUG = 'Y' THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, G_PKG_NAME || ':' || L_LINE);
      ELSIF (INSTRB(UPPER(L_LINE), 'EXCEPTION') <> 0) THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, G_PKG_NAME || ' :' || L_LINE);
      END IF;
   
      IF (INSTRB(UPPER(L_LINE), 'EXCEPTION') <> 0) THEN
         L_MSG_LEVEL := FND_LOG.LEVEL_EXCEPTION;
      END IF;
   
      IF L_MSG_LEVEL <> FND_LOG.LEVEL_EXCEPTION AND G_DEBUG = 'N' THEN
         RETURN;
      END IF;
   
      IF (L_MSG_LEVEL >= FND_LOG.G_CURRENT_RUNTIME_LEVEL) THEN
         FND_LOG.STRING(L_MSG_LEVEL, L_MSG_MODULE, SUBSTRB(LINE, 1, 4000));
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RAISE;
   END DEBUG;

   -----------------------------------------------------------------------------
   -- Start of comments                                                       --
   --                                                                         --
   -- PROCEDURE                                                               --
   --  Print_MessageStack                                                     --
   --           This procedure is called from Match_RevenueCogs() to spit out --
   --           the contents of the message stack to the log file.            --
   --                                                                         --
   -- VERSION 1.0                                                             --
   --                                                                         --
   -- PARAMETERS                                                              --
   --     none                                                                --
   --                                                                         --
   -- HISTORY:                                                                --
   --    05/17/05     Bryan Kuntz      Created                                --
   -- End of comments                                                         --
   -----------------------------------------------------------------------------
   PROCEDURE PRINT_MESSAGESTACK IS
      L_MSG_COUNT NUMBER;
      L_MSG_DATA  VARCHAR2(8000);
   BEGIN
      FND_MSG_PUB.COUNT_AND_GET(P_COUNT   => L_MSG_COUNT,
                                P_DATA    => L_MSG_DATA,
                                P_ENCODED => FND_API.G_FALSE);
      IF (L_MSG_COUNT > 1) THEN
         FOR I IN 1 .. L_MSG_COUNT
         LOOP
            L_MSG_DATA := FND_MSG_PUB.GET(I, FND_API.G_FALSE);
            FND_FILE.PUT_LINE(FND_FILE.LOG, L_MSG_DATA);
         END LOOP;
      ELSIF (L_MSG_COUNT = 1) THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, L_MSG_DATA);
      END IF;
   
      -- Reinitialize the message list
      FND_MSG_PUB.INITIALIZE;
   
   END PRINT_MESSAGESTACK;

   /*============================================================================
   Procedure :  CHECK_PROGRAM_RUNNING
   Purpose   :  校验同样的程序是否有在跑
   ==============================================================================*/
   PROCEDURE CHECK_PROGRAM_RUNNING(P_PRG_NAME  IN VARCHAR2,
                                   P_APP_ID    IN NUMBER,
                                   P_LEDGER_ID IN NUMBER DEFAULT NULL,
                                   X_RUNNING   OUT NOCOPY VARCHAR2,
                                   X_STATUS    OUT NOCOPY VARCHAR2,
                                   X_OUT_MSG   OUT NOCOPY VARCHAR2) IS
      /* CURSOR cu_program_id IS
      SELECT concurrent_program_id
        FROM fnd_concurrent_programs
       WHERE application_id          = p_app_id
         AND concurrent_program_name = p_prg_name;
      
       CURSOR cu_exec(p_prg_id IN NUMBER) IS
       SELECT NULL
         FROM fnd_concurrent_requests FCR
        WHERE FCR.program_application_id = 702
          AND FCR.concurrent_program_id  = p_prg_id
          AND (FCR.argument3  = TO_CHAR(p_ledger_id) OR
       -- User submits a request for ledger A and CP for all ledger is running
               FCR.argument3  IS NULL)
          AND FCR.phase_code             = 'R'
          AND FCR.request_id             <> FND_GLOBAL.CONC_REQUEST_ID
          AND ROWNUM                     = 1;
      
       -- User submits CP for all ledgers and CP for ledger A is running
       CURSOR cu_exec_all(p_prg_id IN NUMBER) IS
       SELECT NULL
         FROM fnd_concurrent_requests FCR
        WHERE FCR.program_application_id = 702
          AND FCR.concurrent_program_id  = p_prg_id
          AND FCR.phase_code             = 'R'
          AND FCR.request_id             <> FND_GLOBAL.CONC_REQUEST_ID
          AND ROWNUM                     = 1;  */
   
      CURSOR CU_EXEC IS
         SELECT FCP.USER_CONCURRENT_PROGRAM_NAME
           FROM FND_CONCURRENT_REQUESTS    FCR,
                FND_CONCURRENT_PROGRAMS_VL FCP
          WHERE FCR.PROGRAM_APPLICATION_ID = P_APP_ID
            AND FCP.APPLICATION_ID = P_APP_ID
            AND (FCR.ARGUMENT3 = TO_CHAR(P_LEDGER_ID) OR
                -- User submits a request for ledger A and CP for all ledger is running
                FCR.ARGUMENT3 IS NULL)
            AND FCR.PHASE_CODE = 'R'
            AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
            AND FCR.CONCURRENT_PROGRAM_ID = FCP.CONCURRENT_PROGRAM_ID
            AND FCP.CONCURRENT_PROGRAM_NAME = P_PRG_NAME;
   
      CURSOR CU_EXEC_ALL IS
         SELECT FCP.USER_CONCURRENT_PROGRAM_NAME
           FROM FND_CONCURRENT_REQUESTS    FCR,
                FND_CONCURRENT_PROGRAMS_VL FCP
          WHERE FCR.PROGRAM_APPLICATION_ID = P_APP_ID
            AND FCP.APPLICATION_ID = P_APP_ID
            AND FCR.PHASE_CODE = 'R'
            AND FCR.REQUEST_ID <> FND_GLOBAL.CONC_REQUEST_ID
            AND FCR.CONCURRENT_PROGRAM_ID = FCP.CONCURRENT_PROGRAM_ID
            AND FCP.CONCURRENT_PROGRAM_NAME = P_PRG_NAME;
   
      L_PRG_ID   NUMBER;
      L_RES      VARCHAR2(1);
      L_PRG_NAME VARCHAR2(100);
      NO_PROGRAM EXCEPTION;
   
   BEGIN
      DEBUG('check_program_running(+)');
      DEBUG(' p_prg_name   : ' || P_PRG_NAME);
      DEBUG(' p_app_id     : ' || P_APP_ID);
      DEBUG(' p_ledger_id  : ' || P_LEDGER_ID);
   
      X_STATUS  := 'S';
      X_OUT_MSG := '';
   
      /*
      OPEN cu_program_id;
      FETCH cu_program_id INTO l_prg_id;
      IF cu_program_id%NOTFOUND THEN
        l_prg_id := -1;
      END IF;
      CLOSE cu_program_id;
      
      IF l_prg_id = -1 THEN
        RAISE no_program;
      END IF;
      */
   
      IF P_LEDGER_ID IS NOT NULL THEN
         OPEN CU_EXEC;
         FETCH CU_EXEC
            INTO L_PRG_NAME;
      
         IF CU_EXEC%NOTFOUND THEN
            --No program running
            X_RUNNING := 'N';
            X_OUT_MSG := '没有程序 ' || P_PRG_NAME || ' is running.';
         ELSE
            --Program is running
            X_RUNNING := 'Y';
            X_OUT_MSG := '程序 ' || P_PRG_NAME || ' is running.';
         END IF;
         CLOSE CU_EXEC;
      
      ELSE
      
         OPEN CU_EXEC_ALL;
         FETCH CU_EXEC_ALL
            INTO L_PRG_NAME;
         IF CU_EXEC_ALL%NOTFOUND THEN
            --No program running
            X_RUNNING := 'N';
            X_OUT_MSG := '没有程序 ' || P_PRG_NAME || ' is running.';
         ELSE
            --Program is running
            X_RUNNING := 'Y';
            X_OUT_MSG := '程序 ' || P_PRG_NAME || ' is running.';
         END IF;
         CLOSE CU_EXEC_ALL;
      
      END IF;
      DEBUG(' x_running :' || X_RUNNING);
      DEBUG(LINE => 'check_program_running(-)');
   EXCEPTION
      WHEN NO_PROGRAM THEN
         X_STATUS  := 'E';
         X_OUT_MSG := 'EXCEPTION PROGRAM DOES NOT EXIST FOR PRG_NAME :' || P_PRG_NAME ||
                      ' AND APP_ID :' || P_APP_ID;
         DEBUG(X_OUT_MSG);
      WHEN OTHERS THEN
         X_STATUS  := 'U';
         X_OUT_MSG := 'EXCEPTION OTHERS:' || SQLERRM;
         DEBUG(X_OUT_MSG);
   END CHECK_PROGRAM_RUNNING;

   PROCEDURE UPDATE_CUX_AR_INVOICE_LINE(P_HEADER_ID      IN NUMBER DEFAULT NULL,
                                        P_REQUEST_ID     IN VARCHAR2,
                                        P_PROCESS_STATUS IN VARCHAR2,
                                        P_STATUS         IN VARCHAR2,
                                        P_MESSAGE        IN VARCHAR2,
                                        P_MODULE         IN VARCHAR2 DEFAULT NULL
                                        
                                        ) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      --mod by is_chenmanqiong 2019 tb WT-10829 start
      L_MESSAGE       CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      X_RETURN_STATUS VARCHAR2(10);
      X_RETURN_MSG    VARCHAR2(30000);
      --mod by is_chenmanqiong 2019 tb WT-10829 end
      L_PARAMERS VARCHAR2(30000);
   
      L_CUX_ERP_2_MIDGRP_LOG CUX_ERP_2_MIDGRP_LOG%ROWTYPE;
      L_API_NAME             VARCHAR2(50) := 'UPDATE_CUX_AR_INVOICE_LINE1';
   BEGIN
      L_PARAMERS := 'P_HEADER_ID=' || P_HEADER_ID || ' P_REQUEST_ID=' || P_REQUEST_ID ||
                    ' P_PROCESS_STATUS=' || P_PROCESS_STATUS || ' P_STATUS=' || P_STATUS ||
                    ' P_MESSAGE=' || P_MESSAGE || ' P_MODULE=' || P_MODULE;
   
      L_CUX_ERP_2_MIDGRP_LOG.PACKAGE_NAME  := G_PKG_NAME;
      L_CUX_ERP_2_MIDGRP_LOG.FUNCTION_NAME := L_API_NAME;
      L_CUX_ERP_2_MIDGRP_LOG.REQ_MSG       := L_PARAMERS;
      L_CUX_ERP_2_MIDGRP_LOG.STATUS        := 'R';
      L_CUX_ERP_2_MIDGRP_LOG.SOURCE_CODE   := 'PUSH_BW';
      L_CUX_ERP_2_MIDGRP_LOG.REQUEST_ID    := G_REQUEST_ID;
   
      --请求报文写入日志表
      CUX_ERP_2_MIDGRP_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_MIDGRP_LOG => L_CUX_ERP_2_MIDGRP_LOG,
                                             P_OPERATE_CODE         => 'INSERT');
   
      --mod by is_chenmanqiong 2019 tb WT-10829 start
      L_MESSAGE := P_MESSAGE;
   
      IF P_PROCESS_STATUS = 'E' AND L_MESSAGE LIKE '%商品编码%' THEN
         PROCESS_STR(PRE_STR         => P_MESSAGE,
                     PRO_STR         => L_MESSAGE,
                     X_RETURN_STATUS => X_RETURN_STATUS,
                     X_RETURN_MSG    => X_RETURN_MSG);
      END IF;
      --mod by is_chenmanqiong 2019 tb WT-10829 end    
   
      UPDATE CUX_AR_INVOICE_LINES T
         SET T.PROCESS_STATUS = P_PROCESS_STATUS,
             T.PROCESS_DATE   = SYSDATE,
             --T.REQUEST_ID      = G_REQUEST_ID,
             T.STATUS_CODE = P_STATUS,
             T.ATTRIBUTE14 = P_PROCESS_STATUS,
             T.ATTRIBUTE13 = P_MODULE,
             --T.ATTRIBUTE14     = P_REQUEST_ID,
             /*           --mod by is_chenmanqiong 2019 tb WT-10829 start
             t.attribute4 = DECODE(P_PROCESS_STATUS,
                                        'E',
                                        DECODE(P_MODULE,
                                               'P',
                                               '【推送结果】_',
                                               'I',
                                               '【开票结果】_',
                                               'W',
                                               '【回写结果】_') || P_MESSAGE,
                                        NULL),
             --mod by is_chenmanqiong 2019 tb WT-10829 end*/
             T.PROCESS_MESSAGE = DECODE(P_PROCESS_STATUS,
                                        'E',
                                        DECODE(P_MODULE,
                                               'P',
                                               '【推送结果】_',
                                               'I',
                                               '【开票结果】_',
                                               'W',
                                               '【回写结果】_') || L_MESSAGE,
                                        NULL)
       WHERE 1 = 1
         AND T.HEADER_ID = NVL(P_HEADER_ID, T.HEADER_ID);
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         UPDATE CUX_AR_INVOICE_LINES T
            SET T.PROCESS_STATUS  = 'E',
                T.PROCESS_DATE    = SYSDATE,
                T.STATUS_CODE     = DECODE(P_MODULE, 'P', 'PE', 'I', 'IE', 'W', 'WE', NULL),
                T.PROCESS_MESSAGE = DECODE(P_MODULE,
                                           'P',
                                           '【推送结果】_',
                                           'I',
                                           '【开票结果】_',
                                           'W',
                                           '【回写结果】_') || '调用存储回写存储过程失败！'
          WHERE 1 = 1
            AND T.HEADER_ID = NVL(P_HEADER_ID, T.HEADER_ID);
         COMMIT;
   END;

   PROCEDURE UPDATE_CUX_AR_INVOICE_LINE(P_LINE_ID                 IN NUMBER DEFAULT NULL,
                                        P_HEADER_ID               IN NUMBER DEFAULT NULL,
                                        P_REQUEST_ID              IN VARCHAR2,
                                        P_PROCESS_STATUS          IN VARCHAR2,
                                        P_STATUS                  IN VARCHAR2,
                                        P_MESSAGE                 IN VARCHAR2,
                                        P_MODULE                  IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_CODE            IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_NO              IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_TOTAL_PRICE_TAX IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_DATE            IN VARCHAR2 DEFAULT NULL) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_ERROR_MESSAGE        VARCHAR2(3000);
      L_PARAMERS             VARCHAR2(3000);
      L_API_NAME             VARCHAR2(50) := 'UPDATE_CUX_AR_INVOICE_LINE2';
      L_CUX_ERP_2_MIDGRP_LOG CUX_ERP_2_MIDGRP_LOG%ROWTYPE;
   BEGIN
      L_PARAMERS := 'P_HEADER_ID=' || P_HEADER_ID || ' P_LINE_ID=' || P_LINE_ID || ' P_REQUEST_ID=' ||
                    P_REQUEST_ID || ' P_PROCESS_STATUS=' || P_PROCESS_STATUS || ' P_STATUS=' ||
                    P_STATUS || ' P_MESSAGE=' || P_MESSAGE || ' P_MODULE=' || P_MODULE;
   
      L_CUX_ERP_2_MIDGRP_LOG.PACKAGE_NAME  := G_PKG_NAME;
      L_CUX_ERP_2_MIDGRP_LOG.FUNCTION_NAME := L_API_NAME;
      L_CUX_ERP_2_MIDGRP_LOG.REQ_MSG       := L_PARAMERS;
      L_CUX_ERP_2_MIDGRP_LOG.STATUS        := 'R';
      L_CUX_ERP_2_MIDGRP_LOG.SOURCE_CODE   := 'PUSH_BW';
      L_CUX_ERP_2_MIDGRP_LOG.REQUEST_ID    := G_REQUEST_ID;
   
      --请求报文写入日志表
      CUX_ERP_2_MIDGRP_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_MIDGRP_LOG => L_CUX_ERP_2_MIDGRP_LOG,
                                             P_OPERATE_CODE         => 'INSERT');
   
      UPDATE CUX_AR_INVOICE_LINES T
         SET T.PROCESS_STATUS = P_PROCESS_STATUS,
             T.STATUS_CODE    = P_STATUS,
             --T.REQUEST_ID      = G_REQUEST_ID,
             --T.ATTRIBUTE14     = P_REQUEST_ID,
             T.PROCESS_DATE   = SYSDATE,
             T.INVOICE_CODE   = P_INVOICE_CODE,
             T.INVOICE_NUMBER = P_INVOICE_NO,
             T.INVOICE_AMOUNT = T.TAX_INCLUD_AMOUNT,
             /*T.ATTRIBUTE13     = DECODE(P_INVOICE_TOTAL_PRICE_TAX,
             -11111,
             NULL,
             P_INVOICE_TOTAL_PRICE_TAX),*/
             T.ATTRIBUTE14     = P_PROCESS_STATUS,
             T.ATTRIBUTE13     = P_MODULE,
             T.INVOICE_DATE    = TO_DATE(P_INVOICE_DATE, 'yyyy-mm-dd'),
             T.PROCESS_MESSAGE = DECODE(P_PROCESS_STATUS,
                                        'E',
                                        DECODE(P_MODULE,
                                               'P',
                                               '【推送结果】_',
                                               'I',
                                               '【开票结果】_',
                                               'W',
                                               '【回写结果】_') || P_MESSAGE,
                                        NULL)
       WHERE T.LINE_ID = DECODE(P_LINE_ID, -11111, T.LINE_ID, NVL(P_LINE_ID, T.LINE_ID))
         AND T.HEADER_ID = NVL(P_HEADER_ID, T.HEADER_ID);
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         L_ERROR_MESSAGE := SQLERRM;
         UPDATE CUX_AR_INVOICE_LINES T
            SET T.PROCESS_STATUS  = 'E',
                T.PROCESS_DATE    = SYSDATE,
                T.STATUS_CODE     = DECODE(P_MODULE, 'P', 'PE', 'I', 'IE', 'W', 'WE', NULL),
                T.PROCESS_MESSAGE = DECODE(P_MODULE,
                                           'P',
                                           '【推送结果】_',
                                           'I',
                                           '【开票结果】_',
                                           'W',
                                           '【回写结果】_') || L_ERROR_MESSAGE || '调用存储回写存储过程失败！'
          WHERE T.LINE_ID = DECODE(P_LINE_ID, -11111, T.LINE_ID, NVL(P_LINE_ID, T.LINE_ID))
            AND T.HEADER_ID = NVL(P_HEADER_ID, T.HEADER_ID);
         COMMIT;
   END;

   PROCEDURE UPDATE_CUX_AR_INVOICE_HEADER(P_HEADER_ID      IN NUMBER,
                                          P_REQUEST_ID     IN VARCHAR2,
                                          P_PROCESS_STATUS IN VARCHAR2,
                                          P_MESSAGE        IN VARCHAR2,
                                          P_MODULE         IN VARCHAR2 DEFAULT NULL) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_ERROR_MESSAGE VARCHAR2(3000);
      --mod by is_chenmanqiong 2019 tb WT-10829 start
      SPLIT_STR       CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      PRO_SPLIT_STR   CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      X_RETURN_STATUS VARCHAR2(10);
      X_RETURN_MSG    VARCHAR2(30000);
      L_MESSAGE       CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      --mod by is_chenmanqiong 2019 tb WT-10829 end
      L_PARAMERS             VARCHAR2(3000);
      L_API_NAME             VARCHAR2(50) := 'UPDATE_CUX_AR_INVOICE_HEADER';
      L_CUX_ERP_2_MIDGRP_LOG CUX_ERP_2_MIDGRP_LOG%ROWTYPE;
   BEGIN
      L_PARAMERS := 'P_HEADER_ID=' || P_HEADER_ID || ' P_REQUEST_ID=' || P_REQUEST_ID ||
                    ' P_PROCESS_STATUS=' || P_PROCESS_STATUS || ' P_MESSAGE=' || P_MESSAGE ||
                    ' P_MODULE=' || P_MODULE;
   
      L_CUX_ERP_2_MIDGRP_LOG.PACKAGE_NAME  := G_PKG_NAME;
      L_CUX_ERP_2_MIDGRP_LOG.FUNCTION_NAME := L_API_NAME;
      L_CUX_ERP_2_MIDGRP_LOG.REQ_MSG       := L_PARAMERS;
      L_CUX_ERP_2_MIDGRP_LOG.STATUS        := 'R';
      L_CUX_ERP_2_MIDGRP_LOG.SOURCE_CODE   := 'PUSH_BW';
      L_CUX_ERP_2_MIDGRP_LOG.REQUEST_ID    := G_REQUEST_ID;
   
      --请求报文写入日志表
      CUX_ERP_2_MIDGRP_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_MIDGRP_LOG => L_CUX_ERP_2_MIDGRP_LOG,
                                             P_OPERATE_CODE         => 'INSERT');
   
      --mod by is_chenmanqiong 2019 tb WT-10829 start
      L_MESSAGE := P_MESSAGE;
      IF P_PROCESS_STATUS = 'E' AND L_MESSAGE LIKE '%商品编码%' THEN
         PROCESS_STR(PRE_STR         => P_MESSAGE,
                     PRO_STR         => L_MESSAGE,
                     X_RETURN_STATUS => X_RETURN_STATUS,
                     X_RETURN_MSG    => X_RETURN_MSG);
      END IF;
      --mod by is_chenmanqiong 2019 tb WT-10829 end
   
      UPDATE CUX_AR_INVOICE_HEADERS T
         SET T.PROCESS_STATUS = P_PROCESS_STATUS,
             --T.REQUEST_ID      = G_REQUEST_ID,
             T.PROCESS_DATE = SYSDATE,
             --T.ATTRIBUTE14     = P_REQUEST_ID,
             --mod by is_chenmanqiong 2019 tb WT-10829 start
             /*           t.attribute2   = DECODE(P_PROCESS_STATUS,
             'E',
             DECODE(P_MODULE,
                    'P',
                    '【推送结果】_',
                    'I',
                    '【开票结果】_',
                    'W',
                    '【回写结果】_') || P_MESSAGE,
             NULL),*/
             --mod by is_chenmanqiong 2019 tb WT-10829 end
             T.PROCESS_MESSAGE = DECODE(P_PROCESS_STATUS,
                                        'E',
                                        DECODE(P_MODULE,
                                               'P',
                                               '【推送结果】_',
                                               'I',
                                               '【开票结果】_',
                                               'W',
                                               '【回写结果】_') || L_MESSAGE,
                                        NULL)
       WHERE T.HEADER_ID = P_HEADER_ID;
   
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         L_ERROR_MESSAGE := SQLERRM;
         UPDATE CUX_AR_INVOICE_HEADERS T
            SET T.PROCESS_STATUS  = 'E',
                T.PROCESS_DATE    = SYSDATE,
                T.PROCESS_MESSAGE = DECODE(P_MODULE,
                                           'P',
                                           '【推送结果】_',
                                           'I',
                                           '【开票结果】_',
                                           'W',
                                           '【回写结果】_') || L_ERROR_MESSAGE || '调用存储回写存储过程失败'
          WHERE T.HEADER_ID = P_HEADER_ID;
         COMMIT;
   END;

   PROCEDURE UPDATE_CUX_AR_INVOICE_INFO(P_HEADER_ID               IN NUMBER,
                                        P_REQUEST_ID              IN VARCHAR2,
                                        P_PROCESS_STATUS          IN VARCHAR2,
                                        P_STATUS                  IN VARCHAR2,
                                        P_MESSAGE                 IN VARCHAR2,
                                        P_MODULE                  IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_CODE            IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_NO              IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_TOTAL_PRICE_TAX IN VARCHAR2 DEFAULT NULL,
                                        P_INVOICE_DATE            IN VARCHAR2 DEFAULT NULL) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_ERROR_MESSAGE VARCHAR2(3000);
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'UPDATE_CUX_AR_INVOICE_info_SP';
   BEGIN
      SAVEPOINT L_SAVEPOINT_NAME;
   
      UPDATE CUX_AR_INVOICE_HEADERS T
         SET T.PROCESS_STATUS = P_PROCESS_STATUS,
             T.PROCESS_DATE   = SYSDATE,
             T.REQUEST_ID     = G_REQUEST_ID,
             --T.ATTRIBUTE14       = NVL(P_REQUEST_ID, T.REQUEST_ID),
             --T.ATTRIBUTE15       = G_REQUEST_ID,
             T.LAST_UPDATED_BY   = G_USER_ID,
             T.LAST_UPDATE_DATE  = SYSDATE,
             T.LAST_UPDATE_LOGIN = G_USER_ID,
             T.PROCESS_MESSAGE   = DECODE(P_PROCESS_STATUS,
                                          'E',
                                          DECODE(P_MODULE,
                                                 'P',
                                                 '【推送结果】_',
                                                 'I',
                                                 '【开票结果】_',
                                                 'W',
                                                 '【回写结果】_') || P_MESSAGE,
                                          NULL)
       WHERE T.HEADER_ID = P_HEADER_ID;
   
      UPDATE CUX_AR_INVOICE_LINES T
         SET T.PROCESS_STATUS = P_PROCESS_STATUS,
             T.PROCESS_DATE   = SYSDATE,
             T.STATUS_CODE    = P_STATUS,
             T.REQUEST_ID     = G_REQUEST_ID,
             --T.ATTRIBUTE15       = NVL(P_REQUEST_ID, T.REQUEST_ID),
             T.LAST_UPDATED_BY   = G_USER_ID,
             T.LAST_UPDATE_DATE  = SYSDATE,
             T.LAST_UPDATE_LOGIN = G_USER_ID,
             T.INVOICE_CODE      = P_INVOICE_CODE,
             T.INVOICE_NUMBER    = P_INVOICE_NO,
             T.INVOICE_DATE      = P_INVOICE_DATE,
             T.INVOICE_AMOUNT    = DECODE(P_INVOICE_TOTAL_PRICE_TAX, NULL, 0, T.TAX_INCLUD_AMOUNT),
             T.PROCESS_MESSAGE   = DECODE(P_PROCESS_STATUS,
                                          'E',
                                          DECODE(P_MODULE,
                                                 'P',
                                                 '【推送结果】_',
                                                 'I',
                                                 '【开票结果】_',
                                                 'W',
                                                 '【回写结果】_') || P_MESSAGE,
                                          NULL)
       WHERE 1 = 1
         AND T.HEADER_ID = NVL(P_HEADER_ID, T.HEADER_ID);
   
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK TO L_SAVEPOINT_NAME;
         L_ERROR_MESSAGE := SQLERRM;
      
         UPDATE CUX_AR_INVOICE_HEADERS T
            SET T.PROCESS_STATUS  = 'E',
                T.PROCESS_DATE    = SYSDATE,
                T.PROCESS_MESSAGE = DECODE(P_MODULE,
                                           'P',
                                           '【推送结果】_',
                                           'I',
                                           '【开票结果】_',
                                           'W',
                                           '【回写结果】_') || '调用存储回写存储过程失败'
          WHERE T.HEADER_ID = P_HEADER_ID;
      
         UPDATE CUX_AR_INVOICE_LINES T
            SET T.PROCESS_STATUS  = 'E',
                T.PROCESS_DATE    = SYSDATE,
                T.STATUS_CODE     = DECODE(P_MODULE, 'P', 'PE', 'I', 'IE', 'W', 'WE', NULL),
                T.PROCESS_MESSAGE = DECODE(P_MODULE,
                                           'P',
                                           '【推送结果】_',
                                           'I',
                                           '【开票结果】_',
                                           'W',
                                           '【回写结果】_') || '调用存储回写存储过程失败！'
          WHERE 1 = 1
            AND T.HEADER_ID = NVL(P_HEADER_ID, T.HEADER_ID);
      
         COMMIT;
   END;

   --mod by is_chenmanqiong 20190924 tb 7077 start  
   PROCEDURE ROW_TRANSFER_COLUMN_NEGATIVE(P_HEADER_ID               IN NUMBER,
                                          X_INVOICE_NO              OUT VARCHAR2,
                                          X_INVOICE_CODE            OUT VARCHAR2,
                                          X_INVOICE_TOTAL_PRICE_TAX OUT NUMBER,
                                          X_INVOICE_TIME            OUT DATE,
                                          X_STATUS                  OUT VARCHAR2,
                                          X_MSG                     OUT VARCHAR2) IS
      CURSOR CUR_DATA IS
         SELECT AIV.INVOICE_NO,
                AIV.INVOICE_CODE,
                AIV.INVOICE_TOTAL_PRICE_TAX,
                AIV.INVOICE_TIME,
                AIH.TRX_NUMBER,
                AIH.HEADER_ID
           FROM ALPHA_INVOICES_V       AIV,
                CUX_AR_INVOICE_HEADERS AIH
          WHERE 1 = 1
            AND AIV.INVOICE_TYPE = '1'
            AND AIV.STATUS = '00'
            AND AIV.SELLER_TAX_NO = AIH.COMPANY_TAX_NUM
            AND AIV.SERIAL_NO = AIH.TRX_NUMBER
            AND AIH.HEADER_ID = P_HEADER_ID
          ORDER BY AIV.INVOICE_TIME;
   
      L_ERROR_COUNT NUMBER := 0;
   BEGIN
      X_STATUS := '0';
      X_MSG    := NULL;
   
      FOR REC_DATA IN CUR_DATA
      LOOP
         BEGIN
            IF X_INVOICE_NO IS NULL THEN
               X_INVOICE_NO := REC_DATA.INVOICE_NO;
            ELSE
               X_INVOICE_NO := X_INVOICE_NO || ',' || REC_DATA.INVOICE_NO;
            END IF;
         
            IF X_INVOICE_CODE IS NULL THEN
               X_INVOICE_CODE := REC_DATA.INVOICE_CODE;
            ELSE
               X_INVOICE_CODE := X_INVOICE_CODE || ',' || REC_DATA.INVOICE_CODE;
            END IF;
         
            X_INVOICE_TOTAL_PRICE_TAX := NVL(X_INVOICE_TOTAL_PRICE_TAX, 0) +
                                         NVL(REC_DATA.INVOICE_TOTAL_PRICE_TAX, 0);
         
            X_INVOICE_TIME := REC_DATA.INVOICE_TIME;
         
         EXCEPTION
            WHEN OTHERS THEN
               LOG_MSG('应收事务处理编号【' || REC_DATA.TRX_NUMBER || '】ID ' || REC_DATA.HEADER_ID ||
                       ' 获取多行回写过程出错了，具体信息如下:');
               LOG_MSG(SQLCODE || '-' || SQLERRM);
               L_ERROR_COUNT := L_ERROR_COUNT + 1;
         END;
      END LOOP;
   
      IF L_ERROR_COUNT <> 0 THEN
         X_STATUS := '2';
         X_MSG    := 'ID ' || P_HEADER_ID || ' 获取多行回写过程出错了';
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         X_STATUS := '2';
         X_MSG    := 'ID ' || P_HEADER_ID || '获取多行回写过程出错了，具体错误信息:' || SUBSTR(SQLERRM, 0, 1000);
         LOG_MSG(X_MSG);
   END ROW_TRANSFER_COLUMN_NEGATIVE;

   PROCEDURE ROW_TRANSFER_COLUMN(P_HEADER_ID               IN NUMBER,
                                 X_INVOICE_NO              OUT VARCHAR2,
                                 X_INVOICE_CODE            OUT VARCHAR2,
                                 X_INVOICE_TOTAL_PRICE_TAX OUT NUMBER,
                                 X_INVOICE_TIME            OUT DATE,
                                 X_STATUS                  OUT VARCHAR2,
                                 X_MSG                     OUT VARCHAR2) IS
      CURSOR CUR_DATA IS
         SELECT AIV.INVOICE_NO,
                AIV.INVOICE_CODE,
                AIV.INVOICE_TOTAL_PRICE_TAX,
                AIV.INVOICE_TIME,
                AIH.TRX_NUMBER,
                AIH.HEADER_ID
           FROM ALPHA_INVOICES_V /*ALPHA_INVOICES_V@EBSMID_TO_BW.AULDEY.COM*/       AIV,
                CUX_AR_INVOICE_HEADERS AIH
          WHERE 1 = 1
            AND AIV.INVOICE_TYPE = '0'
            AND AIV.STATUS = '00'
            AND AIV.ORDER_NO = AIH.TRX_NUMBER || '_' || AIH.SOURCE_LINE_ID
            AND AIH.HEADER_ID = P_HEADER_ID
          ORDER BY AIV.INVOICE_TIME;
   
      L_ERROR_COUNT NUMBER := 0;
   BEGIN
      X_STATUS := '0';
      X_MSG    := NULL;
   
      FOR REC_DATA IN CUR_DATA
      LOOP
         BEGIN
            IF X_INVOICE_NO IS NULL THEN
               X_INVOICE_NO := REC_DATA.INVOICE_NO;
            ELSE
               X_INVOICE_NO := X_INVOICE_NO || ',' || REC_DATA.INVOICE_NO;
            END IF;
         
            IF X_INVOICE_CODE IS NULL THEN
               X_INVOICE_CODE := REC_DATA.INVOICE_CODE;
            ELSE
               X_INVOICE_CODE := X_INVOICE_CODE || ',' || REC_DATA.INVOICE_CODE;
            END IF;
         
            X_INVOICE_TOTAL_PRICE_TAX := NVL(X_INVOICE_TOTAL_PRICE_TAX, 0) +
                                         NVL(REC_DATA.INVOICE_TOTAL_PRICE_TAX, 0);
         
            X_INVOICE_TIME := REC_DATA.INVOICE_TIME;
         
         EXCEPTION
            WHEN OTHERS THEN
               LOG_MSG('应收事务处理编号【' || REC_DATA.TRX_NUMBER || '】ID ' || REC_DATA.HEADER_ID ||
                       ' 获取多行回写过程出错了，具体信息如下:');
               LOG_MSG(SQLCODE || '-' || SQLERRM);
               L_ERROR_COUNT := L_ERROR_COUNT + 1;
         END;
      END LOOP;
   
      IF L_ERROR_COUNT <> 0 THEN
         X_STATUS := '2';
         X_MSG    := 'ID ' || P_HEADER_ID || ' 获取多行回写过程出错了';
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         X_STATUS := '2';
         X_MSG    := 'ID ' || P_HEADER_ID || '获取多行回写过程出错了，具体错误信息:' || SUBSTR(SQLERRM, 0, 1000);
         LOG_MSG(X_MSG);
   END;

   --mod by is_chenmanqiong 20191108 tb WT-9821 start
   PROCEDURE CUX_BW_INVOICE_NUM(ERRBUF                OUT VARCHAR2,
                                RETCODE               OUT VARCHAR2,
                                X_INVOICE_NUM         OUT VARCHAR2,
                                P_SHORT_CODE          IN VARCHAR2,
                                P_INVOICE_PROCESS_NUM IN VARCHAR2) IS
      CURSOR CUX_DATA IS
         SELECT AIH.*
           FROM HR_OPERATING_UNITS     HOU,
                RA_CUSTOMER_TRX_ALL    RCT,
                CUX_AR_INVOICE_HEADERS AIH
          WHERE 1 = 1
            AND RCT.CUSTOMER_TRX_ID = AIH.SOURCE_LINE_ID
            AND AIH.SOURCE_NAME = 'OA_IMPORTED'
            AND RCT.ORG_ID = HOU.ORGANIZATION_ID
            AND RCT.INTERFACE_HEADER_ATTRIBUTE1 = P_INVOICE_PROCESS_NUM
            AND HOU.SHORT_CODE = P_SHORT_CODE;
   
      L_INVOICE_NO              CUX_AR_INVOICE_LINES.INVOICE_NUMBER%TYPE;
      L_INVOICE_CODE            CUX_AR_INVOICE_LINES.INVOICE_CODE%TYPE;
      L_INVOICE_TOTAL_PRICE_TAX CUX_AR_INVOICE_LINES.TAX_INCLUD_AMOUNT%TYPE;
      L_INVOICE_TIME            CUX_AR_INVOICE_LINES.INVOICE_DATE%TYPE;
      L_X_STATUS                VARCHAR2(10);
      L_X_MSG                   VARCHAR2(3000);
      L_STATUS                  NUMBER;
      L_MSG                     VARCHAR2(3000);
      L_ERR_COUNT               NUMBER := 0;
      E_EXC EXCEPTION;
      L_COUNT NUMBER := 0;
   BEGIN
      --初始化
      RETCODE := '0';
      ERRBUF  := NULL;
   
      FOR REC_DATA IN CUX_DATA
      LOOP
         BEGIN
            L_COUNT  := L_COUNT + 1;
            L_MSG    := NULL;
            L_STATUS := 0;
         
            L_INVOICE_NO              := NULL;
            L_INVOICE_CODE            := NULL;
            L_INVOICE_TOTAL_PRICE_TAX := 0;
            L_INVOICE_TIME            := NULL;
         
            --正数
            BEGIN
               SELECT AIV.INVOICE_NO,
                      AIV.INVOICE_CODE,
                      AIV.INVOICE_TOTAL_PRICE_TAX,
                      AIV.INVOICE_TIME
                 INTO L_INVOICE_NO,
                      L_INVOICE_CODE,
                      L_INVOICE_TOTAL_PRICE_TAX,
                      L_INVOICE_TIME
                 FROM ALPHA_INVOICES_V       AIV,
                      CUX_AR_INVOICE_HEADERS AIH
                WHERE 1 = 1
                  AND AIV.INVOICE_TYPE = '0'
                  AND AIV.STATUS = '00'
                  AND AIV.ORDER_NO = AIH.TRX_NUMBER || '_' || AIH.SOURCE_LINE_ID
                  AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
            
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  L_INVOICE_NO              := NULL;
                  L_INVOICE_CODE            := NULL;
                  L_INVOICE_TOTAL_PRICE_TAX := 0;
                  L_INVOICE_TIME            := NULL;
               
               WHEN TOO_MANY_ROWS THEN
                  CUX_AR_INVOICE_PKG.ROW_TRANSFER_COLUMN(P_HEADER_ID               => REC_DATA.HEADER_ID,
                                                         X_INVOICE_NO              => L_INVOICE_NO,
                                                         X_INVOICE_CODE            => L_INVOICE_CODE,
                                                         X_INVOICE_TOTAL_PRICE_TAX => L_INVOICE_TOTAL_PRICE_TAX,
                                                         X_INVOICE_TIME            => L_INVOICE_TIME,
                                                         X_STATUS                  => L_X_STATUS,
                                                         X_MSG                     => L_X_MSG);
               
                  IF L_X_STATUS = '2' THEN
                     RAISE FND_API.G_EXC_ERROR;
                  END IF;
               WHEN OTHERS THEN
                  RAISE FND_API.G_EXC_ERROR;
            END;
         
            --负数
            IF (L_INVOICE_NO IS NULL AND L_INVOICE_CODE IS NULL AND
               NVL(L_INVOICE_TOTAL_PRICE_TAX, 0) = 0 AND L_INVOICE_TIME IS NULL) THEN
               BEGIN
                  SELECT AIV.INVOICE_NO,
                         AIV.INVOICE_CODE,
                         AIV.INVOICE_TOTAL_PRICE_TAX,
                         AIV.INVOICE_TIME
                    INTO L_INVOICE_NO,
                         L_INVOICE_CODE,
                         L_INVOICE_TOTAL_PRICE_TAX,
                         L_INVOICE_TIME
                    FROM ALPHA_INVOICES_V       AIV,
                         CUX_AR_INVOICE_HEADERS AIH
                   WHERE 1 = 1
                     AND AIV.INVOICE_TYPE = '1'
                     AND AIV.STATUS = '00'
                     AND AIV.SELLER_TAX_NO = AIH.COMPANY_TAX_NUM
                     AND AIV.SERIAL_NO = AIH.TRX_NUMBER
                     AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
               
               EXCEPTION
                  WHEN NO_DATA_FOUND THEN
                     L_INVOICE_NO              := NULL;
                     L_INVOICE_CODE            := NULL;
                     L_INVOICE_TOTAL_PRICE_TAX := 0;
                     L_INVOICE_TIME            := NULL;
                  
                  WHEN TOO_MANY_ROWS THEN
                     CUX_AR_INVOICE_PKG.ROW_TRANSFER_COLUMN_NEGATIVE(P_HEADER_ID               => REC_DATA.HEADER_ID,
                                                                     X_INVOICE_NO              => L_INVOICE_NO,
                                                                     X_INVOICE_CODE            => L_INVOICE_CODE,
                                                                     X_INVOICE_TOTAL_PRICE_TAX => L_INVOICE_TOTAL_PRICE_TAX,
                                                                     X_INVOICE_TIME            => L_INVOICE_TIME,
                                                                     X_STATUS                  => L_X_STATUS,
                                                                     X_MSG                     => L_X_MSG);
                  
                     IF L_X_STATUS = '2' THEN
                        RAISE FND_API.G_EXC_ERROR;
                     END IF;
                  WHEN OTHERS THEN
                     RAISE FND_API.G_EXC_ERROR;
               END;
            END IF;
         
         EXCEPTION
            WHEN E_EXC THEN
               L_ERR_COUNT := L_ERR_COUNT + 1;
               L_STATUS    := 2;
               L_MSG       := L_X_MSG;
            WHEN OTHERS THEN
               L_ERR_COUNT := L_ERR_COUNT + 1;
               L_STATUS    := 2;
               L_MSG       := SUBSTR('具体错误信息：' || SQLERRM, 0, 2000);
         END;
      END LOOP;
   
      IF L_COUNT = 0 THEN
         ERRBUF        := '2';
         RETCODE       := '在ERP没有找到 合同流程单号:' || P_INVOICE_PROCESS_NUM || ' 对应的发票';
         X_INVOICE_NUM := NULL;
      ELSE
         ERRBUF        := L_STATUS;
         RETCODE       := L_MSG;
         X_INVOICE_NUM := L_INVOICE_NO;
      END IF;
   
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := 2;
         LOG_MSG('此次查询信息失败，具体错误信息:' || SQLERRM);
         ERRBUF := SUBSTR('此次查询信息失败，具体错误信息: ' || SQLERRM, 0, 1000);
   END;
   --mod by is_chenmanqiong 20191108 tb WT-9821 end

/*===============================================================
  Program Name:   CUX_BW_OPEN_INVOICE_STATE
  Author      :   echizen_hua
  Created     :   2026-08-25
  Purpose     :   百望销项发票开票状态回写（支持按天数回溯过滤）
  Parameters  :
               out    ERRBUF          -- 错误信息
               out    RETCODE         -- 状态码 (0:成功, 1:警告, 2:错误)
               in     P_ORG_ID        -- 业务实体组织 ID
               in     P_DAYS          -- 回溯天数（跑最近 N 天内创建的数据）
               in     P_CUSTOMER_NAME -- 客户名称（选填）
  Return      :   无
  Description :   定时拉取百望开票结果并回写到 CUX_AR_INVOICE_HEADERS/LINES，
                  支持按天数参数过滤最近 N 天内创建的待开票/开票中及异常重试单据。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2019-08-15   IS_CHENMANQIONG   Creation
  V1.1      2026-08-25   echizen_hua       将 P_PERIOD 期间参数改为 P_DAYS 天数参数，按 CREATION_DATE 回溯最近 N 天内数据
===============================================================*/
   PROCEDURE CUX_BW_OPEN_INVOICE_STATE(ERRBUF          OUT VARCHAR2,
                                       RETCODE         OUT VARCHAR2,
                                       P_ORG_ID        IN NUMBER,
                                       P_DAYS          IN NUMBER,
                                       P_CUSTOMER_NAME IN VARCHAR2) IS
      -- 1. 变量与游标定义
      REQ                       UTL_HTTP.REQ;
      RESP                      UTL_HTTP.RESP;
      VAL                       VARCHAR2(4000);
      L_ERR_COUNT               NUMBER := 0;
      E_EXC                     EXCEPTION;
      L_PROCESS_STATUS          CUX_AR_INVOICE_HEADERS.PROCESS_STATUS%TYPE;
      L_PROCESS_MESSAGE         CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      L_STATUS                  NUMBER;
      L_MSG                     VARCHAR2(3000);
      L_SUM_COUNT               NUMBER;
      L_PROCESS_GROUP_ID        NUMBER;
      L_ERROR_COUNT             NUMBER;
      L_COUNT                   NUMBER;
      L_MSG_COUNT               NUMBER;

      L_INVOICE_NO              CUX_AR_INVOICE_LINES.INVOICE_NUMBER%TYPE;
      L_INVOICE_CODE            CUX_AR_INVOICE_LINES.INVOICE_CODE%TYPE;
      L_INVOICE_TOTAL_PRICE_TAX CUX_AR_INVOICE_LINES.TAX_INCLUD_AMOUNT%TYPE;
      L_INVOICE_TIME            CUX_AR_INVOICE_LINES.INVOICE_DATE%TYPE;
      L_X_STATUS                VARCHAR2(10);
      L_X_MSG                   VARCHAR2(3000);
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'CUX_BW_OPEN_INVOICE_STATE_SP';
      L_DOC_NUMBER              VARCHAR2(250);
      L_DOC_TYPE                VARCHAR2(250);

      -- 1.1 游标 CUR_DATA：按天数回溯（CREATION_DATE >= TRUNC(SYSDATE) - P_DAYS）、组织、客户及待处理状态筛选发票头
      CURSOR CUR_DATA IS
         SELECT *
           FROM CUX_AR_INVOICE_HEADERS AIH
          WHERE 1 = 1
            AND (AIH.PROCESS_STATUS IN ('P', 'I', 'W') OR EXISTS
                 (SELECT 1
                    FROM CUX_AR_INVOICE_LINES AIL
                   WHERE 1 = 1
                     AND NVL(AIL.PROCESS_STATUS, 'N') = 'E'
                     AND NVL(AIL.STATUS_CODE, 'N') IN ('PE', 'IE', 'WE')
                     AND AIL.HEADER_ID = AIH.HEADER_ID))
            AND AIH.CUSTOMER_NAME = NVL(P_CUSTOMER_NAME, AIH.CUSTOMER_NAME)
            AND (P_DAYS IS NULL OR AIH.CREATION_DATE >= TRUNC(SYSDATE) - P_DAYS)
            AND AIH.ORG_ID = NVL(P_ORG_ID, AIH.ORG_ID);

   BEGIN
      -- 2. 过程执行开始：记录入参信息
      LOG_MSG('CUX_BW_OPEN_INVOICE_STATE 开始执行, P_ORG_ID=' || P_ORG_ID || ', P_DAYS=' || P_DAYS || ', P_CUSTOMER_NAME=' || P_CUSTOMER_NAME);

      -- 2.1 循环遍历待回写发票头记录
      FOR REC_DATA IN CUR_DATA
      LOOP
         BEGIN
            LOG_MSG('===============================================================================================================');
            L_MSG := '【应收事务处理编号: ' || REC_DATA.TRX_NUMBER || ' ID: ' || REC_DATA.HEADER_ID || '】';
            LOG_MSG(L_MSG);

            -- 2.2 重置单据变量与状态
            L_MSG                     := NULL;
            L_STATUS                  := 0;
            L_INVOICE_NO              := NULL;
            L_INVOICE_CODE            := NULL;
            L_INVOICE_TOTAL_PRICE_TAX := 0;
            L_INVOICE_TIME            := NULL;

            -- 2.3 判断百望环境配置（ALPHA_GL_COM 弹性域）
            SELECT COUNT(1)
              INTO L_COUNT
              FROM FND_FLEX_VALUE_SETS FFS,
                   FND_FLEX_VALUES_VL  FFV,
                   HR_OPERATING_UNITS  HOU
             WHERE 1 = 1
               AND HOU.ORGANIZATION_ID = REC_DATA.ORG_ID
               AND FFS.FLEX_VALUE_SET_ID = FFV.FLEX_VALUE_SET_ID
               AND FFS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_COM'
               AND NVL(FFV.ATTRIBUTE5, 'N') = 'Y'
               AND FFV.FLEX_VALUE = HOU.SHORT_CODE;

            IF L_COUNT = 0 THEN
               -- 2.4 从旧百望视图获取正数发票开票信息
               BEGIN
                  SELECT AIV.INVOICE_NO,
                         AIV.INVOICE_CODE,
                         AIV.INVOICE_TOTAL_PRICE_TAX,
                         AIV.INVOICE_TIME
                    INTO L_INVOICE_NO,
                         L_INVOICE_CODE,
                         L_INVOICE_TOTAL_PRICE_TAX,
                         L_INVOICE_TIME
                    FROM ALPHA_INVOICES_V       AIV,
                         CUX_AR_INVOICE_HEADERS AIH
                   WHERE 1 = 1
                     AND AIV.INVOICE_TYPE = '0'
                     AND AIV.STATUS = '00'
                     AND AIV.ORDER_NO = AIH.TRX_NUMBER || '_' || AIH.SOURCE_LINE_ID
                     AND AIH.HEADER_ID = REC_DATA.HEADER_ID;

               EXCEPTION
                  WHEN NO_DATA_FOUND THEN
                     L_INVOICE_NO              := NULL;
                     L_INVOICE_CODE            := NULL;
                     L_INVOICE_TOTAL_PRICE_TAX := 0;
                     L_INVOICE_TIME            := NULL;

                  WHEN TOO_MANY_ROWS THEN
                     -- 2.4.1 多行发票拆票处理
                     CUX_AR_INVOICE_PKG.ROW_TRANSFER_COLUMN(P_HEADER_ID               => REC_DATA.HEADER_ID,
                                                            X_INVOICE_NO              => L_INVOICE_NO,
                                                            X_INVOICE_CODE            => L_INVOICE_CODE,
                                                            X_INVOICE_TOTAL_PRICE_TAX => L_INVOICE_TOTAL_PRICE_TAX,
                                                            X_INVOICE_TIME            => L_INVOICE_TIME,
                                                            X_STATUS                  => L_X_STATUS,
                                                            X_MSG                     => L_X_MSG);

                     IF L_X_STATUS = '2' THEN
                        RAISE FND_API.G_EXC_ERROR;
                     END IF;
                  WHEN OTHERS THEN
                     RAISE FND_API.G_EXC_ERROR;
               END;

               -- 2.5 若正数未取到，获取负数/红字发票开票信息
               IF (L_INVOICE_NO IS NULL AND L_INVOICE_CODE IS NULL AND
                  NVL(L_INVOICE_TOTAL_PRICE_TAX, 0) = 0 AND L_INVOICE_TIME IS NULL) THEN
                  BEGIN
                     SELECT AIV.INVOICE_NO,
                            AIV.INVOICE_CODE,
                            AIV.INVOICE_TOTAL_PRICE_TAX,
                            AIV.INVOICE_TIME
                       INTO L_INVOICE_NO,
                            L_INVOICE_CODE,
                            L_INVOICE_TOTAL_PRICE_TAX,
                            L_INVOICE_TIME
                       FROM ALPHA_INVOICES_V       AIV,
                            CUX_AR_INVOICE_HEADERS AIH
                      WHERE 1 = 1
                        AND AIV.INVOICE_TYPE = '1'
                        AND AIV.STATUS = '00'
                        AND AIV.SELLER_TAX_NO = AIH.COMPANY_TAX_NUM
                        AND AIV.SERIAL_NO = AIH.TRX_NUMBER
                        AND AIH.HEADER_ID = REC_DATA.HEADER_ID;

                  EXCEPTION
                     WHEN NO_DATA_FOUND THEN
                        L_INVOICE_NO              := NULL;
                        L_INVOICE_CODE            := NULL;
                        L_INVOICE_TOTAL_PRICE_TAX := 0;
                        L_INVOICE_TIME            := NULL;

                     WHEN TOO_MANY_ROWS THEN
                        -- 2.5.1 负数多行拆票处理
                        CUX_AR_INVOICE_PKG.ROW_TRANSFER_COLUMN_NEGATIVE(P_HEADER_ID               => REC_DATA.HEADER_ID,
                                                                        X_INVOICE_NO              => L_INVOICE_NO,
                                                                        X_INVOICE_CODE            => L_INVOICE_CODE,
                                                                        X_INVOICE_TOTAL_PRICE_TAX => L_INVOICE_TOTAL_PRICE_TAX,
                                                                        X_INVOICE_TIME            => L_INVOICE_TIME,
                                                                        X_STATUS                  => L_X_STATUS,
                                                                        X_MSG                     => L_X_MSG);

                        IF L_X_STATUS = '2' THEN
                           RAISE FND_API.G_EXC_ERROR;
                        END IF;
                     WHEN OTHERS THEN
                        RAISE FND_API.G_EXC_ERROR;
                  END;
               END IF;
            ELSE
               -- 2.6 从新百望视图获取开票信息
               BEGIN
                  SELECT AIV.INVOICE_NO,
                         AIV.INVOICE_CODE,
                         AIV.INVOICE_TOTAL_PRICE_TAX,
                         AIV.INVOICE_TIME
                    INTO L_INVOICE_NO,
                         L_INVOICE_CODE,
                         L_INVOICE_TOTAL_PRICE_TAX,
                         L_INVOICE_TIME
                    FROM ALPHA_INVOICES_V@TO_NEW_BW.AULDEY.COM AIV,
                         CUX_AR_INVOICE_HEADERS                AIH
                   WHERE 1 = 1
                     AND AIV.SERIAL_NO IS NOT NULL
                     AND AIV.STATUS = '00'
                     AND AIV.SERIAL_NO = AIH.TRX_NUMBER || '_' || AIH.SOURCE_LINE_ID
                     AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     L_INVOICE_NO              := NULL;
                     L_INVOICE_CODE            := NULL;
                     L_INVOICE_TOTAL_PRICE_TAX := 0;
                     L_INVOICE_TIME            := NULL;
               END;
            END IF;

            -- 2.7 若成功获取开票数据，调用 UPDATE_CUX_AR_INVOICE_INFO 回写发票信息
            IF (L_INVOICE_NO IS NOT NULL OR L_INVOICE_CODE IS NOT NULL OR
               NVL(L_INVOICE_TOTAL_PRICE_TAX, 0) <> 0 OR L_INVOICE_TIME IS NOT NULL) THEN
               LOG_MSG('======================回写开始=======================');

               CUX_AR_INVOICE_PKG.UPDATE_CUX_AR_INVOICE_INFO(P_HEADER_ID               => REC_DATA.HEADER_ID,
                                                             P_REQUEST_ID              => G_REQUEST_ID,
                                                             P_PROCESS_STATUS          => 'I',
                                                             P_STATUS                  => NULL,
                                                             P_MESSAGE                 => NULL,
                                                             P_MODULE                  => 'I',
                                                             P_INVOICE_CODE            => L_INVOICE_CODE,
                                                             P_INVOICE_NO              => L_INVOICE_NO,
                                                             P_INVOICE_TOTAL_PRICE_TAX => L_INVOICE_TOTAL_PRICE_TAX,
                                                             P_INVOICE_DATE            => L_INVOICE_TIME);

               -- 2.8 判断单据类型（MIDGRP 调整单或 OM 销售订单）并回调中台接口推送发票结果
               SELECT DOC_NUMBER,
                      DOC_TYPE
                 INTO L_DOC_NUMBER,
                      L_DOC_TYPE
                 FROM (SELECT DISTINCT 1                           DOC_TYPE,
                                       L.INTERFACE_LINE_ATTRIBUTE1 DOC_NUMBER
                         FROM RA_CUSTOMER_TRX_LINES_ALL L
                        WHERE 1 = 1
                          AND L.INTERFACE_LINE_CONTEXT = 'MIDGRP'
                          AND L.CUSTOMER_TRX_ID = REC_DATA.SOURCE_LINE_ID
                       UNION ALL
                       SELECT DISTINCT 2              DOC_TYPE,
                                       OH.ATTRIBUTE11 DOC_NUMBER
                         FROM RA_CUSTOMER_TRX_LINES_ALL L,
                              OE_ORDER_LINES_ALL        OL,
                              OE_ORDER_HEADERS_ALL      OH
                        WHERE 1 = 1
                          AND L.INTERFACE_LINE_ATTRIBUTE6 = OL.LINE_ID
                          AND OL.HEADER_ID = OH.HEADER_ID
                          AND L.INTERFACE_LINE_CONTEXT <> 'MIDGRP'
                          AND L.CUSTOMER_TRX_ID = REC_DATA.SOURCE_LINE_ID);

               IF L_DOC_TYPE = 1 THEN
                  CUX_AR_MIDGRP_PUB.PUSH_AR_ADJUST_MIDGRP(P_DOC_NUMBER    => L_DOC_NUMBER,
                                                          X_RETURN_STATUS => L_PROCESS_STATUS,
                                                          X_MSG_DATA      => L_MSG);
               ELSIF L_DOC_TYPE = 2 THEN
                  CUX_OM_ORDER_MIDGRP_PUB.PROCESS_OM_AR_INFO_QUERY(P_DOC_NUM       => L_DOC_NUMBER,
                                                                   X_RETURN_STATUS => L_PROCESS_STATUS,
                                                                   X_MSG_COUNT     => L_MSG_COUNT,
                                                                   X_MSG_DATA      => L_MSG);

                  CUX_OM_ORDER_MIDGRP_PUB.PUSH_OM_NUMBER_MIDGRP(P_OM_NUMBER     => L_DOC_NUMBER,
                                                                X_RETURN_STATUS => L_PROCESS_STATUS,
                                                                X_MSG_DATA      => L_MSG);
               END IF;

               LOG_MSG('======================回写结束=========================');
            END IF;
            LOG_MSG('===============================================================================================================');
            COMMIT;
         EXCEPTION
            WHEN OTHERS THEN
               -- 2.9 单条记录异常捕获与状态回写
               L_ERR_COUNT := L_ERR_COUNT + 1;
               L_STATUS    := 2;
               L_MSG       := SUBSTR('具体错误信息：' || SQLERRM, 0, 2000);
               LOG_MSG('应收事务处理编号【' || REC_DATA.TRX_NUMBER || '】ID ' || REC_DATA.HEADER_ID || L_MSG);

               UPDATE CUX_AR_INVOICE_HEADERS AIH
                  SET AIH.ATTRIBUTE10 = L_MSG
                WHERE 1 = 1
                  AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
               COMMIT;
               LOG_MSG('===============================================================================================================');
         END;
      END LOOP;

      -- 3. 统计检查当前批次是否存在接口错误记录
      BEGIN
         SELECT COUNT(1)
           INTO L_ERROR_COUNT
           FROM CUX_AR_INVOICE_HEADERS AIH,
                CUX_AR_INVOICE_LINES   AIL
          WHERE 1 = 1
            AND AIH.PROCESS_STATUS = 'E'
            AND AIL.STATUS_CODE = 'IE'
            AND AIH.HEADER_ID = AIL.HEADER_ID
            AND AIL.PROCESS_GROUP_ID = L_PROCESS_GROUP_ID;

         IF NVL(L_ERROR_COUNT, 0) <> 0 THEN
            L_ERR_COUNT := L_ERR_COUNT + 1;
         END IF;

      EXCEPTION
         WHEN OTHERS THEN
            LOG_MSG('获取查询结果失败');
            L_ERR_COUNT := L_ERR_COUNT + 1;
      END;

      IF L_ERR_COUNT <> 0 THEN
         RAISE E_EXC;
      END IF;

   -- 4. 异常处理与状态返回
   EXCEPTION
      WHEN E_EXC THEN
         RETCODE := 2;
         ERRBUF  := '【查询是否开票】过程中有数据有问题,请查看日志信息！';
         LOG_MSG(ERRBUF);
      WHEN OTHERS THEN
         RETCODE := 2;
         LOG_MSG('此次查询信息失败，具体错误信息:' || SQLERRM);
         ERRBUF := SUBSTR('此次查询信息失败，具体错误信息: ' || SQLERRM, 0, 1000);
   END CUX_BW_OPEN_INVOICE_STATE;
   --mod by is_chenmanqiong 20190924 tb 7077 end

   --mod by is_chenmanqiong 20191212 tb WT-10829 start
   PROCEDURE PROCESS_STR(PRE_STR         IN VARCHAR2,
                         PRO_STR         OUT VARCHAR2,
                         X_RETURN_STATUS OUT VARCHAR2,
                         X_RETURN_MSG    OUT VARCHAR2) IS
   
      SPLIT_STR     CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      PRO_SPLIT_STR CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
   
      GET_SPLIT_STR(PRE_SPLIT_STR   => PRE_STR,
                    START_STR       => '[',
                    END_STR         => ']',
                    SPLIT_STR       => SPLIT_STR,
                    X_RETURN_STATUS => X_RETURN_STATUS,
                    X_RETURN_MSG    => X_RETURN_MSG);
   
      IF X_RETURN_STATUS <> 'S' THEN
         PRO_STR := SUBSTR(PRE_STR || ' 调用CUX_AR_INVOICE_PKG.GET_SPLIT_STR函数失败:' || X_RETURN_MSG,
                           0,
                           4000);
      ELSE
         PROCESS_SPLIT_STR(SPLIT_STR       => SPLIT_STR,
                           PRO_SPLIT_STR   => PRO_SPLIT_STR,
                           X_RETURN_STATUS => X_RETURN_STATUS,
                           X_RETURN_MSG    => X_RETURN_MSG);
      
         IF X_RETURN_STATUS <> 'S' THEN
            PRO_STR := SUBSTR(PRE_STR || ' 调用CUX_AR_INVOICE_PKG.PROCESS_SPLIT_STR函数失败:' ||
                              X_RETURN_MSG,
                              0,
                              4000);
         ELSE
            BEGIN
               SELECT REPLACE(PRE_STR, SPLIT_STR, PRO_SPLIT_STR)
                 INTO PRO_STR
                 FROM DUAL;
            EXCEPTION
               WHEN OTHERS THEN
                  PRO_STR := SUBSTR(PRE_STR || ' 替换字符串失败' || X_RETURN_MSG, 0, 4000);
            END;
         END IF;
      
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SUBSTR(SQLCODE || SQLERRM, 0, 2000);
         PRO_STR         := SUBSTR(PRE_STR || ' 调用CUX_AR_INVOICE_PKG.PROCESS_STR函数失败:' ||
                                   X_RETURN_MSG,
                                   0,
                                   4000);
   END;

   --获取切分的字符串
   PROCEDURE GET_SPLIT_STR(PRE_SPLIT_STR   IN VARCHAR2,
                           START_STR       IN VARCHAR2,
                           END_STR         IN VARCHAR2,
                           SPLIT_STR       OUT VARCHAR2,
                           X_RETURN_STATUS OUT VARCHAR2,
                           X_RETURN_MSG    OUT VARCHAR2) IS
      STAR_LOC NUMBER;
      END_LOC  NUMBER;
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
   
      SELECT NVL(INSTR(PRE_SPLIT_STR, START_STR), 0)
        INTO STAR_LOC
        FROM DUAL;
   
      SELECT NVL(INSTR(PRE_SPLIT_STR, END_STR), 0)
        INTO END_LOC
        FROM DUAL;
   
      SELECT SUBSTR(PRE_SPLIT_STR, STAR_LOC + 1, END_LOC - STAR_LOC - 1)
        INTO SPLIT_STR
        FROM DUAL;
   
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SUBSTR(SQLCODE || SQLERRM, 0, 2000);
         SPLIT_STR       := NULL;
   END;

   --对切分字符串进行处理
   PROCEDURE PROCESS_SPLIT_STR(SPLIT_STR       IN VARCHAR2,
                               PRO_SPLIT_STR   OUT VARCHAR2,
                               X_RETURN_STATUS OUT VARCHAR2,
                               X_RETURN_MSG    OUT VARCHAR2) IS
      CURSOR CUR_DATA IS
         SELECT REGEXP_SUBSTR(SPLIT_STR, '[^,]+', 1, ROWNUM) ITEM_NUM
           FROM DUAL
         CONNECT BY ROWNUM <= LENGTH(SPLIT_STR) - LENGTH(REGEXP_REPLACE(SPLIT_STR, ',', '')) + 1;
   
      L_DESC MTL_SYSTEM_ITEMS_B.DESCRIPTION%TYPE;
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;
      PRO_SPLIT_STR   := NULL;
   
      FOR REC_DATA IN CUR_DATA
      LOOP
         SELECT T.DESCRIPTION
           INTO L_DESC
           FROM MTL_SYSTEM_ITEMS_B T
          WHERE T.SEGMENT1 = REC_DATA.ITEM_NUM
            AND ROWNUM = 1;
      
         PRO_SPLIT_STR := PRO_SPLIT_STR || REC_DATA.ITEM_NUM || ' ' || L_DESC || ',';
      END LOOP;
   
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := SUBSTR(SQLCODE || SQLERRM, 0, 2000);
         PRO_SPLIT_STR   := NULL;
   END;
   --mod by is_chenmanqiong 20191212 tb WT-10829 end

   PROCEDURE CUX_PUSH_INVOICE_BW(ERRBUF             OUT VARCHAR2,
                                 RETCODE            OUT VARCHAR2,
                                 P_PROCESS_GROUP_ID IN NUMBER DEFAULT NULL) IS
      L_TIMEOUT NUMBER := 300;
   
      REQ         UTL_HTTP.REQ;
      RESP        UTL_HTTP.RESP;
      VAL         VARCHAR2(4000);
      L_ERR_COUNT NUMBER := 0;
      E_EXC EXCEPTION;
      L_PROCESS_STATUS  CUX_AR_INVOICE_HEADERS.PROCESS_STATUS%TYPE;
      L_PROCESS_MESSAGE CUX_AR_INVOICE_HEADERS.PROCESS_MESSAGE%TYPE;
      L_STATUS          NUMBER;
      L_MSG             VARCHAR2(3000);
      L_SUM_COUNT       NUMBER;
      L_ERROR_COUNT     NUMBER;
      L_URL             VARCHAR2(30000);
   
      --start add by fengwenxiong@20210716
      L_SOAP_RESPOND VARCHAR2(4000);
      L_JSON         JSON;
      L_MESSAGE      VARCHAR2(10);
      L_HEADER_COUNT NUMBER;
      L_LINE_COUNT   NUMBER;
      --end add by fengwenxiong@20210716
   
      CURSOR CUR_DATA IS
         SELECT DISTINCT AIH.HEADER_ID,
                         AIH.TRX_NUMBER,
                         AIH.ORG_ID,
                         AIH.SOURCE_LINE_ID CUSTOMER_TRX_ID
           FROM CUX_AR_INVOICE_LINES   AIL,
                CUX_AR_INVOICE_HEADERS AIH
          WHERE 1 = 1
            AND AIL.PROCESS_GROUP_ID = NVL(P_PROCESS_GROUP_ID, AIL.PROCESS_GROUP_ID)
            AND AIL.PROCESS_STATUS = 'M'
            --AND AIL.LINE_ID NOT IN (3830327)  
            --AND AIH.HEADER_ID NOT IN (734377)
               /*AND ((NVL(AIH.PROCESS_STATUS, 'N') = 'N') OR
               (NVL(AIH.PROCESS_STATUS, 'N') = 'E' AND
               NVL(AIL.STATUS_CODE, 'PE') = 'PE'))*/
            AND AIL.HEADER_ID = AIH.HEADER_ID;
   
      L_COUNT NUMBER;
   
      L_DOC_NUMBER    VARCHAR2(250);
      L_DOC_TYPE      VARCHAR2(250);
      X_RETURN_STATUS VARCHAR2(25);
      X_MSG_DATA      VARCHAR2(4000);
      X_MSG_COUNT     NUMBER;
   BEGIN
      RETCODE := 0;
      ERRBUF  := NULL;
   
      BEGIN
         UPDATE CUX_AR_INVOICE_HEADERS AIH
            SET AIH.REQUEST_ID = G_REQUEST_ID
          WHERE 1=1
            --AND AIH.HEADER_ID  NOT IN (734377)
            AND EXISTS (SELECT 1
                   FROM CUX_AR_INVOICE_LINES AIL
                  WHERE 1 = 1
                    AND AIL.HEADER_ID = AIH.HEADER_ID
                    AND AIL.PROCESS_GROUP_ID = P_PROCESS_GROUP_ID
                    AND AIL.PROCESS_STATUS = 'M');
         COMMIT;
      EXCEPTION
         WHEN OTHERS THEN
            L_MSG := '批次:' || P_PROCESS_GROUP_ID || ' 记录请求号' || G_REQUEST_ID || '失败';
            LOG_MSG(L_MSG);
            RAISE FND_API.G_EXC_ERROR;
      END;
   
      FOR REC_DATA IN CUR_DATA
      LOOP
         BEGIN
            L_MSG    := NULL;
            L_STATUS := 0;
            LOG_MSG('===============================================================================================================');
            L_MSG := '【应收事务处理编号: ' || REC_DATA.TRX_NUMBER || ' ID: ' || REC_DATA.HEADER_ID || '】';
            LOG_MSG(L_MSG);
            LOG_MSG('【调用接口开始】');
         
            --获取
            BEGIN
               SELECT COUNT(1)
                 INTO L_COUNT
                 FROM FND_FLEX_VALUE_SETS FFS,
                      FND_FLEX_VALUES_VL  FFV,
                      HR_OPERATING_UNITS  HOU
                WHERE 1 = 1
                  AND HOU.ORGANIZATION_ID = REC_DATA.ORG_ID
                  AND FFS.FLEX_VALUE_SET_ID = FFV.FLEX_VALUE_SET_ID
                  AND FFS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_COM'
                  AND NVL(FFV.ATTRIBUTE5, 'N') = 'Y'
                  AND FFV.FLEX_VALUE = HOU.SHORT_CODE;
            
               IF L_COUNT = 0 THEN
                  SELECT FLV.DESCRIPTION
                    INTO L_URL
                    FROM FND_LOOKUP_VALUES_VL FLV
                   WHERE 1 = 1
                     AND FLV.LOOKUP_TYPE = 'CUX_BW_URL'
                     AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
                     AND TRUNC(SYSDATE) BETWEEN NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE - 1)) AND
                         NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
                     AND FLV.MEANING = '百望流水单接口';
               ELSE
                  SELECT FLV.DESCRIPTION
                    INTO L_URL
                    FROM FND_LOOKUP_VALUES_VL FLV
                   WHERE 1 = 1
                     AND FLV.LOOKUP_TYPE = 'CUX_BW_URL'
                     AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
                     AND TRUNC(SYSDATE) BETWEEN NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE - 1)) AND
                         NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
                     AND FLV.MEANING = '百望流水单接口-新';
               END IF;
               --LOG_MSG(L_url);
            EXCEPTION
               WHEN OTHERS THEN
                  L_MSG := '获取【百望流水单接口URL】失败，请检查块码 CUX_BW_URL 信息!';
                  LOG_MSG(L_MSG);
                  RAISE FND_API.G_EXC_ERROR;
            END;
         
            --定义为系统参数,不设置该值会报超时HTTP错误,Begin Request之前设置
            UTL_HTTP.SET_TRANSFER_TIMEOUT(TIMEOUT => L_TIMEOUT);
         
            REQ := UTL_HTTP.BEGIN_REQUEST(L_URL /*'http://192.168.200.66:8082/ebs-baiwang-pro-0.0.1-SNAPSHOT/batchimport/testApiJson?'*/
                                          || 'header_id=' || REC_DATA.HEADER_ID,
                                          'GET',
                                          UTL_HTTP.HTTP_VERSION_1_1);
            --保持连接状态 在长时间提交时非常有用
            UTL_HTTP.SET_PERSISTENT_CONN_SUPPORT(REQ, TRUE);
         
            UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'text/html; charset=utf-8'); --add this
            RESP := UTL_HTTP.GET_RESPONSE(REQ);
         
            --start add by fengwenxiong@20210716
            UTL_HTTP.READ_TEXT(RESP, L_SOAP_RESPOND); --把接口返回信息转为字符串赋值给L_SOAP_RESPOND
            L_JSON := JSON(L_SOAP_RESPOND); --把字符串转为json对象
         
            L_MESSAGE := JSON_EXT.GET_STRING(L_JSON, 'message'); --获取返回信息
            LOG_MSG('message:' || L_MESSAGE);
         
            --UTL_HTTP.READ_LINE(RESP, VAL, TRUE);
            UTL_HTTP.END_RESPONSE(RESP);
         
            --返回message为-1，调用百望接口异常
            IF L_MESSAGE = '-1' THEN
               --检查数据是否为推送中
               SELECT COUNT(1)
                 INTO L_HEADER_COUNT
                 FROM CUX_AR_INVOICE_HEADERS AIH
                WHERE AIH.PROCESS_STATUS = 'M'
                  AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
            
               SELECT COUNT(1)
                 INTO L_LINE_COUNT
                 FROM CUX_AR_INVOICE_LINES AIL
                WHERE AIL.PROCESS_STATUS = 'M'
                  AND AIL.HEADER_ID = REC_DATA.HEADER_ID;
            
               --如果为推送中，则更新状态为未推送
               IF L_HEADER_COUNT > 0 THEN
                  UPDATE CUX_AR_INVOICE_HEADERS AIH
                     SET AIH.PROCESS_STATUS = 'N',
                         AIH.ATTRIBUTE10    = '调用百望接口异常，返回-1'
                   WHERE 1 = 1
                     AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
               END IF;
            
               IF L_LINE_COUNT > 0 THEN
                  UPDATE CUX_AR_INVOICE_LINES AIL
                     SET AIL.PROCESS_STATUS  = 'N',
                         AIL.PROCESS_DATE    = SYSDATE,
                         AIL.PROCESS_MESSAGE = '调用百望接口异常，返回-1'
                   WHERE 1 = 1
                     AND AIL.HEADER_ID = REC_DATA.HEADER_ID;
               END IF;
               COMMIT;
               --end add by fengwenxiong@20210716
            ELSE
               --回调中台
               --判断是销售订单还是应收调账单
               BEGIN
                  SELECT DOC_NUMBER,
                         DOC_TYPE
                    INTO L_DOC_NUMBER,
                         L_DOC_TYPE
                    FROM (SELECT DISTINCT 1                           DOC_TYPE,
                                          L.INTERFACE_LINE_ATTRIBUTE1 DOC_NUMBER
                            FROM RA_CUSTOMER_TRX_LINES_ALL L
                           WHERE 1 = 1
                             AND L.INTERFACE_LINE_CONTEXT = 'MIDGRP'
                             AND L.CUSTOMER_TRX_ID = REC_DATA.CUSTOMER_TRX_ID
                          UNION ALL
                          SELECT DISTINCT 2              DOC_TYPE,
                                          OH.ATTRIBUTE11 DOC_NUMBER
                            FROM RA_CUSTOMER_TRX_LINES_ALL L,
                                 OE_ORDER_LINES_ALL        OL,
                                 OE_ORDER_HEADERS_ALL      OH
                           WHERE 1 = 1
                             AND L.INTERFACE_LINE_ATTRIBUTE6 = OL.LINE_ID
                             AND OL.HEADER_ID = OH.HEADER_ID
                             AND L.INTERFACE_LINE_CONTEXT <> 'MIDGRP'
                             AND L.CUSTOMER_TRX_ID = REC_DATA.CUSTOMER_TRX_ID);
               
                  IF L_DOC_TYPE = 1 THEN
                     CUX_AR_MIDGRP_PUB.PUSH_AR_ADJUST_MIDGRP(P_DOC_NUMBER    => L_DOC_NUMBER,
                                                             X_RETURN_STATUS => X_RETURN_STATUS,
                                                             X_MSG_DATA      => X_MSG_DATA);
                  ELSIF L_DOC_TYPE = 2 THEN
                     CUX_OM_ORDER_MIDGRP_PUB.PROCESS_OM_AR_INFO_QUERY(P_DOC_NUM       => L_DOC_NUMBER,
                                                                      X_RETURN_STATUS => X_RETURN_STATUS,
                                                                      X_MSG_COUNT     => X_MSG_COUNT,
                                                                      X_MSG_DATA      => X_MSG_DATA);
                  
                     CUX_OM_ORDER_MIDGRP_PUB.PUSH_OM_NUMBER_MIDGRP(P_OM_NUMBER     => L_DOC_NUMBER,
                                                                   X_RETURN_STATUS => X_RETURN_STATUS,
                                                                   X_MSG_DATA      => X_MSG_DATA);
                  END IF;
               EXCEPTION
                  WHEN OTHERS THEN
                     LOG_MSG('【回调中台失败】');
               END;
            
               LOG_MSG('【调用接口成功】');
               LOG_MSG('===============================================================================================================');
            END IF;
         EXCEPTION
            WHEN OTHERS THEN
               L_ERR_COUNT := L_ERR_COUNT + 1;
               L_STATUS    := 2;
               L_MSG       := '【调用接口失败】,具体错误信息：' || SQLERRM;
               LOG_MSG(L_MSG);
               L_MSG := SUBSTR(L_MSG, 0, 1000);
            
               UPDATE CUX_AR_INVOICE_HEADERS AIH
                  SET AIH.ATTRIBUTE10    = L_MSG,
                      AIH.PROCESS_STATUS = 'N'
                WHERE 1 = 1
                  AND AIH.HEADER_ID = REC_DATA.HEADER_ID;
            
               UPDATE CUX_AR_INVOICE_LINES AIL
                  SET AIL.PROCESS_STATUS  = 'N',
                      AIL.PROCESS_DATE    = SYSDATE,
                      AIL.PROCESS_MESSAGE = '调用百望接口异常，返回-1'
                WHERE 1 = 1
                  AND AIL.HEADER_ID = REC_DATA.HEADER_ID;
               COMMIT;
               LOG_MSG('===============================================================================================================');
         END;
      END LOOP;
   
      BEGIN
         SELECT COUNT(1)
           INTO L_ERROR_COUNT
           FROM CUX_AR_INVOICE_HEADERS AIH,
                CUX_AR_INVOICE_LINES   AIL
          WHERE 1 = 1
            AND AIH.PROCESS_STATUS = 'E'
            AND AIL.STATUS_CODE = 'PE'
            AND AIH.HEADER_ID = AIL.HEADER_ID
            AND AIL.PROCESS_GROUP_ID = P_PROCESS_GROUP_ID;
      
         IF NVL(L_ERROR_COUNT, 0) <> 0 THEN
            L_ERR_COUNT := L_ERR_COUNT + 1;
         END IF;
      
      EXCEPTION
         WHEN OTHERS THEN
            LOG_MSG('获取推送结果失败');
            L_ERR_COUNT := L_ERR_COUNT + 1;
      END;
   
      IF L_ERR_COUNT <> 0 THEN
         RAISE E_EXC;
      END IF;
   
   EXCEPTION
      WHEN E_EXC THEN
         RETCODE := 1;
         ERRBUF  := '此时推送过程中有数据有问题,请到待推送发票平台查看';
         LOG_MSG(ERRBUF);
      WHEN OTHERS THEN
         RETCODE := 2;
         ERRBUF  := '此次推送信息失败，具体错误信息: ' || SQLERRM;
         LOG_MSG(ERRBUF);
         ERRBUF := SUBSTR(ERRBUF, 0, 1000);
      
         UPDATE CUX_AR_INVOICE_HEADERS AIH
            SET AIH.PROCESS_STATUS = 'E',
                AIH.PROCESS_DATE   = SYSDATE,
                AIH.ATTRIBUTE10    = ERRBUF,
                --AIH.ATTRIBUTE15       = G_REQUEST_ID,
                AIH.REQUEST_ID        = G_REQUEST_ID,
                AIH.LAST_UPDATED_BY   = G_USER_ID,
                AIH.LAST_UPDATE_LOGIN = G_USER_ID,
                AIH.LAST_UPDATE_DATE  = SYSDATE,
                AIH.PROCESS_GROUP_ID  = P_PROCESS_GROUP_ID
          WHERE 1 = 1
            AND EXISTS (SELECT 1
                   FROM CUX_AR_INVOICE_LINES AIL
                  WHERE 1 = 1
                    AND AIL.STATUS_CODE = 'M'
                    AND AIL.PROCESS_GROUP_ID = P_PROCESS_GROUP_ID
                    AND AIL.HEADER_ID = AIH.HEADER_ID);
      
         UPDATE CUX_AR_INVOICE_LINES AIL
            SET AIL.PROCESS_STATUS = 'E',
                AIL.STATUS_CODE    = 'PE',
                --AIL.PROCESS_MESSAGE   = ERRBUF,
                AIL.PROCESS_DATE = SYSDATE,
                --AIL.ATTRIBUTE15       = G_REQUEST_ID,
                AIL.REQUEST_ID        = G_REQUEST_ID,
                AIL.LAST_UPDATED_BY   = G_USER_ID,
                AIL.LAST_UPDATE_LOGIN = G_USER_ID,
                AIL.LAST_UPDATE_DATE  = SYSDATE,
                AIL.PROCESS_GROUP_ID  = P_PROCESS_GROUP_ID
          WHERE 1 = 1
            AND AIL.PROCESS_GROUP_ID = P_PROCESS_GROUP_ID
            AND AIL.PROCESS_STATUS = 'M';
         COMMIT;
      
   END CUX_PUSH_INVOICE_BW;

   ----------------------------------------------------------------------
   --- Package name      ： PROCESS_REQUEST
   --- Purpose           ： 处理请求主方法
   --- PARAMETERS:
   --- NAME                   TYPE                               DESC
   --- P_INIT_MSG_LIST        VARCHAR2
   --- P_COMMIT               VARCHAR2
   --- X_RETURN_STATUS        VARCHAR2
   --- X_MSG_COUNT            NUMBER
   --- X_MSG_DATA             VARCHAR2
   --- Create by         ：   ECHIZEN
   --- Creation date     ：   20170110
   --- Last Create by    ：
   --- Last creation date：
   -----------------------------------------------------------------------
   PROCEDURE PROCESS_REQUEST(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                             X_MSG_COUNT     OUT NOCOPY NUMBER,
                             X_MSG_DATA      OUT NOCOPY VARCHAR2,
                             P_ORG_ID        IN NUMBER,
                             --P_PERIOD        IN VARCHAR2,
                             P_START_DATE    IN VARCHAR2,
                             P_END_DATE      IN VARCHAR2,
                             P_CUSTOMER_NAME IN VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST';
      L_FLAG         VARCHAR2(10);
      L_ERROR_COUNT  NUMBER := 0;
      L_COUNT        NUMBER;
      L_START_DATE   DATE;
      L_END_DATE     DATE;
      L_INVOICE_FLAG VARCHAR2(20);
      L_RATE         NUMBER;
      L_BATCH_COUNT  NUMBER; --mod by is_chenmanqiong 20191213 tb WT-10829 
      L_UPDATE_COUNT NUMBER; --mod by is_chenmanqiong 20200224 tb WT-10829 
   
      CURSOR CUR_DATA IS
      --已过账
         SELECT /*+ PARALLEL(10)*/
          RT.CUSTOMER_TRX_ID,
          RT.TRX_NUMBER,
          RS.NAME SOURCE_NAME,
          HCA.CUST_ACCOUNT_ID,
          GD.GL_DATE,
          RT.TRX_DATE,
          CTT.CUST_TRX_TYPE_ID TRX_TYPE_ID,
          CTT.NAME TRX_TYPE_NAME,
          HCA.ACCOUNT_NUMBER CUSTOMER_NUMBER,
          CCI.PARTY_NAME CUSTOMER_NAME,
          HCA.ATTRIBUTE15 IF_GENERAL_TAX,
          DECODE(HCA.GLOBAL_ATTRIBUTE3,
                 '流通',
                 HCA.GLOBAL_ATTRIBUTE3 || '-' || HCA.ATTRIBUTE14,
                 HCA.GLOBAL_ATTRIBUTE3) CUSTOMER_AFFILIA,
          HCA.ATTRIBUTE20 ORGANIZATION_CODE,
          RT.INVOICE_CURRENCY_CODE CURRENCY_CODE,
          NULL FUN_NO_TAX_AMOUNT,
          NULL FUN_TAX_AMOUNT,
          NULL FUN_TAX_INCLUD_AMOUNT,
          NULL NO_TAX_AMOUNT,
          NULL TAX_AMOUNT,
          NULL TAX_INCLUD_AMOUNT,
          RT.ORG_ID,
          'N' PROCESS_STATUS,
          HCA.ATTRIBUTE14 SALE_TEAM,
          
          CM.INVOICE_TYPE,
          RT.COMMENTS REMARKS,
          CCI.ADDRESS1 || ' ' || CCI.PHONE_NUMBER CUST_ADDRESS_PHONE,
          CCI.BANK_NAME || ' ' || CCI.BANK_ACCOUNT_NUM CUST_BANK_ACCOUNT,
          NULL CUST_EMAIL,
          NULL CUST_PHONE,
          REGISTRATIONEO.REGISTRATION_NUMBER COMPANY_TAX_NUM,
          DECODE(NVL(HCA.ATTRIBUTE15, 'N'), 'Y', '004', NULL) INVOICE_TYPE_CODE,
          
          CASE
             WHEN (NVL(HCA.ATTRIBUTE11, 'N') = 'Y' OR NVL(HCA.CUSTOMER_CLASS_CODE, 'N') = '外销') THEN
              0
             ELSE
              1
          END BUYER_TYPE,
          
          REGISTRATIONEO.REGISTRATION_ID,
          VAL.ROW_ID,
          CCI.PARTY_ID2,
          CCI.PARTY_ID1,
          GD.CUST_TRX_LINE_GL_DIST_ID,
          RS.BATCH_SOURCE_ID,
          CM.TEMPLATE_ID,
          TO_CHAR(GD.GL_DATE, 'yyyy-mm') PERIOD_NAME,
          NVL(CM.ATTRIBUTE3, 'I') INVOICE_CODE_TYPE,
          CTT.TYPE,
          CM.ATTRIBUTE4 INVOICE_CODE,
          CM.ATTRIBUTE6 INVOICE_DESC,
          CM.ATTRIBUTE5 IF_MERGE,
          CCI.PARTY_SITE_ID
           FROM RA_CUSTOMER_TRX_ALL          RT,
                RA_CUST_TRX_LINE_GL_DIST_ALL GD,
                RA_CUST_TRX_TYPES_ALL        CTT,
                RA_BATCH_SOURCES_ALL         RS,
                
                FND_FLEX_VALUES_VL VAL,
                FND_FLEX_VSET_V    VSET,
                HR_OPERATING_UNITS HOU,
                XLE_REGISTRATIONS  REGISTRATIONEO,
                
                CUX_CUSTOMER_INFO_V CCI,
                
                HZ_CUST_ACCOUNTS            HCA,
                CUX_AR_INVOICE_TYPE_MAPPING CM
          WHERE 1 = 1
            AND RT.CUSTOMER_TRX_ID = GD.CUSTOMER_TRX_ID
            AND GD.LATEST_REC_FLAG = 'Y'
            AND GD.ACCOUNT_CLASS = 'REC'
            AND RT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
            AND RT.ORG_ID = CTT.ORG_ID
               
            AND RT.BATCH_SOURCE_ID = RS.BATCH_SOURCE_ID
            AND RT.ORG_ID = RS.ORG_ID
            AND RS.BATCH_SOURCE_ID = TO_NUMBER(CM.ATTRIBUTE2)
               
            AND VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
            AND VAL.FLEX_VALUE_MEANING = HOU.SHORT_CODE
            AND REGISTRATIONEO.SOURCE_ID = HOU.DEFAULT_LEGAL_CONTEXT_ID
            AND RT.ORG_ID = HOU.ORGANIZATION_ID
               
            AND RT.BILL_TO_SITE_USE_ID = CCI.PARTY_SITE_ID
            AND RT.BILL_TO_CUSTOMER_ID = CCI.PARTY_ID1
            AND CCI.COMPANY_CODE = HOU.SHORT_CODE
               
            AND RT.BILL_TO_CUSTOMER_ID = HCA.CUST_ACCOUNT_ID
            AND RT.ORG_ID = TO_NUMBER(CM.ATTRIBUTE1)
            AND RT.CUST_TRX_TYPE_ID = CM.CUST_TRX_TYPE_ID
               
            AND NVL(VAL.ATTRIBUTE10, 'N') = 'Y'
            AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
            AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_COM'
               
            AND REGISTRATIONEO.SOURCE_TABLE = 'XLE_ENTITY_PROFILES'
            AND HOU.ORGANIZATION_ID = P_ORG_ID
               --AND RT.TRX_NUMBER = '3656'
            AND NOT EXISTS
          (SELECT 1
                   FROM CUX.CUX_AR_INVOICE_HEADERS AIH,
                        CUX.CUX_AR_INVOICE_LINES   AIL
                  WHERE 1 = 1
                    AND (NVL(AIL.PROCESS_STATUS, 'N') IN ('M', 'P', 'I') OR
                        (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') <> 'PE') OR
                        (NVL(AIL.APPROTION_STATUS, 'N') IN ('Y', 'P') AND
                        NVL(AIL.IF_APPRORTION, 'N') = 'Y'))
                    AND AIH.HEADER_ID = AIL.HEADER_ID
                    AND AIH.SOURCE_LINE_ID = RT.CUSTOMER_TRX_ID)
               
            AND CCI.PARTY_NAME = NVL(P_CUSTOMER_NAME, CCI.PARTY_NAME)
            AND EXISTS (SELECT 1
                   FROM RA_CUST_TRX_LINE_GL_DIST_ALL T
                  WHERE 1 = 1
                    AND RT.CUSTOMER_TRX_ID = T.CUSTOMER_TRX_ID
                    AND T.POSTING_CONTROL_ID <> -3
                       /*AND T.GL_DATE BETWEEN NVL(CM.START_DATE, T.GL_DATE - 1) AND
                       NVL(CM.END_DATA, T.GL_DATE + 1)*/
                       --AND TO_CHAR(T.GL_DATE, 'yyyy-mm') = P_PERIOD
                       --AND TRUNC(T.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
                    AND T.ORG_ID = P_ORG_ID)
               
            AND GD.GL_DATE BETWEEN NVL(CM.START_DATE, GD.GL_DATE - 1) AND
                NVL(CM.END_DATA, GD.GL_DATE + 1)
            AND TRUNC(GD.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
               
            AND ((CM.CUSTOMER_AFFILIA IS NULL AND HCA.GLOBAL_ATTRIBUTE3 IS NULL) OR
                ((CM.CUSTOMER_AFFILIA NOT LIKE '%流通%') AND
                HCA.GLOBAL_ATTRIBUTE3 = CM.CUSTOMER_AFFILIA) OR
                (HCA.GLOBAL_ATTRIBUTE3 = '流通' AND CM.CUSTOMER_AFFILIA LIKE '%流通%' AND
                CM.CUSTOMER_AFFILIA LIKE '%' || HCA.ATTRIBUTE14 || '%'))
               
            AND RT.ORG_ID = P_ORG_ID
         --AND rt.customer_trx_id = 1075493
         
         UNION ALL
         
         --KA票扣：未过账的数据
         SELECT /*+ PARALLEL(8)*/
          RT.CUSTOMER_TRX_ID,
          RT.TRX_NUMBER,
          RS.NAME SOURCE_NAME,
          HCA.CUST_ACCOUNT_ID,
          GD.GL_DATE,
          RT.TRX_DATE,
          CTT.CUST_TRX_TYPE_ID TRX_TYPE_ID,
          CTT.NAME TRX_TYPE_NAME,
          HCA.ACCOUNT_NUMBER CUSTOMER_NUMBER,
          CCI.PARTY_NAME CUSTOMER_NAME,
          HCA.ATTRIBUTE15 IF_GENERAL_TAX,
          DECODE(HCA.GLOBAL_ATTRIBUTE3,
                 '流通',
                 HCA.GLOBAL_ATTRIBUTE3 || '-' || HCA.ATTRIBUTE14,
                 HCA.GLOBAL_ATTRIBUTE3) CUSTOMER_AFFILIA,
          HCA.ATTRIBUTE20 ORGANIZATION_CODE,
          RT.INVOICE_CURRENCY_CODE CURRENCY_CODE,
          NULL FUN_NO_TAX_AMOUNT,
          NULL FUN_TAX_AMOUNT,
          NULL FUN_TAX_INCLUD_AMOUNT,
          NULL NO_TAX_AMOUNT,
          NULL TAX_AMOUNT,
          NULL TAX_INCLUD_AMOUNT,
          RT.ORG_ID,
          'N' PROCESS_STATUS,
          HCA.ATTRIBUTE14 SALE_TEAM,
          
          CM.INVOICE_TYPE,
          RT.COMMENTS REMARKS,
          CCI.ADDRESS1 || ' ' || CCI.PHONE_NUMBER CUST_ADDRESS_PHONE,
          CCI.BANK_NAME || ' ' || CCI.BANK_ACCOUNT_NUM CUST_BANK_ACCOUNT,
          NULL CUST_EMAIL,
          NULL CUST_PHONE,
          REGISTRATIONEO.REGISTRATION_NUMBER COMPANY_TAX_NUM,
          DECODE(NVL(HCA.ATTRIBUTE15, 'N'), 'Y', '004', NULL) INVOICE_TYPE_CODE,
          
          CASE
             WHEN (NVL(HCA.ATTRIBUTE11, 'N') = 'Y' OR NVL(HCA.CUSTOMER_CLASS_CODE, 'N') = '外销') THEN
              0
             ELSE
              1
          END BUYER_TYPE,
          
          REGISTRATIONEO.REGISTRATION_ID,
          VAL.ROW_ID,
          CCI.PARTY_ID2,
          CCI.PARTY_ID1,
          GD.CUST_TRX_LINE_GL_DIST_ID,
          RS.BATCH_SOURCE_ID,
          CM.TEMPLATE_ID,
          TO_CHAR(GD.GL_DATE, 'yyyy-mm') PERIOD_NAME,
          NVL(CM.ATTRIBUTE3, 'I') INVOICE_CODE_TYPE,
          CTT.TYPE,
          CM.ATTRIBUTE4 INVOICE_CODE,
          CM.ATTRIBUTE6 INVOICE_DESC,
          CM.ATTRIBUTE5 IF_MERGE,
          CCI.PARTY_SITE_ID
           FROM RA_CUSTOMER_TRX_ALL          RT,
                RA_CUST_TRX_LINE_GL_DIST_ALL GD,
                RA_CUST_TRX_TYPES_ALL        CTT,
                RA_BATCH_SOURCES_ALL         RS,
                
                FND_FLEX_VALUES_VL VAL,
                FND_FLEX_VSET_V    VSET,
                HR_OPERATING_UNITS HOU,
                XLE_REGISTRATIONS  REGISTRATIONEO,
                
                CUX_CUSTOMER_INFO_V CCI,
                
                HZ_CUST_ACCOUNTS            HCA,
                CUX_AR_INVOICE_TYPE_MAPPING CM
          WHERE 1 = 1
            AND RT.CUSTOMER_TRX_ID = GD.CUSTOMER_TRX_ID
            AND GD.LATEST_REC_FLAG = 'Y'
            AND GD.ACCOUNT_CLASS = 'REC'
            AND RT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
            AND RT.ORG_ID = CTT.ORG_ID
               
            AND RT.BATCH_SOURCE_ID = RS.BATCH_SOURCE_ID
            AND RT.ORG_ID = RS.ORG_ID
            AND RS.BATCH_SOURCE_ID = TO_NUMBER(CM.ATTRIBUTE2)
               
            AND VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
            AND VAL.FLEX_VALUE_MEANING = HOU.SHORT_CODE
            AND REGISTRATIONEO.SOURCE_ID = HOU.DEFAULT_LEGAL_CONTEXT_ID
            AND RT.ORG_ID = HOU.ORGANIZATION_ID
               
            AND RT.BILL_TO_SITE_USE_ID = CCI.PARTY_SITE_ID
            AND RT.BILL_TO_CUSTOMER_ID = CCI.PARTY_ID1
            AND CCI.COMPANY_CODE = HOU.SHORT_CODE
               
            AND RT.BILL_TO_CUSTOMER_ID = HCA.CUST_ACCOUNT_ID
            AND RT.ORG_ID = TO_NUMBER(CM.ATTRIBUTE1)
            AND RT.CUST_TRX_TYPE_ID = CM.CUST_TRX_TYPE_ID
               
            AND NVL(VAL.ATTRIBUTE10, 'N') = 'Y'
            AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
            AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_COM'
               
            AND REGISTRATIONEO.SOURCE_TABLE = 'XLE_ENTITY_PROFILES'
            AND HOU.ORGANIZATION_ID = P_ORG_ID
               --AND RT.TRX_NUMBER = '3656'
            AND NOT EXISTS
          (SELECT 1
                   FROM CUX.CUX_AR_INVOICE_HEADERS AIH,
                        CUX.CUX_AR_INVOICE_LINES   AIL
                  WHERE 1 = 1
                    AND (NVL(AIL.PROCESS_STATUS, 'N') IN ('M', 'P', 'I') OR
                        (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') <> 'PE') OR
                        (NVL(AIL.APPROTION_STATUS, 'N') IN ('Y', 'P') AND
                        NVL(AIL.IF_APPRORTION, 'N') = 'Y'))
                    AND AIH.HEADER_ID = AIL.HEADER_ID
                    AND AIH.SOURCE_LINE_ID = RT.CUSTOMER_TRX_ID)
               
            AND CCI.PARTY_NAME = NVL(P_CUSTOMER_NAME, CCI.PARTY_NAME)
               --KA票扣的条件 start            
            AND RS.NAME = '人工'
               
            AND EXISTS
          (SELECT 1
                   FROM FND_LOOKUP_VALUES_VL         FLV,
                        RA_CUST_TRX_LINE_GL_DIST_ALL T
                  WHERE 1 = 1
                    AND FLV.ATTRIBUTE2 = 'KA'
                    AND FLV.DESCRIPTION = DECODE(HCA.GLOBAL_ATTRIBUTE3,
                                                 '流通',
                                                 HCA.GLOBAL_ATTRIBUTE3 || '-' || HCA.ATTRIBUTE14,
                                                 HCA.GLOBAL_ATTRIBUTE3)
                       /* AND TRUNC(T.GL_DATE) BETWEEN
                       NVL(FLV.START_DATE_ACTIVE, TRUNC(T.GL_DATE - 1)) AND
                       NVL(FLV.END_DATE_ACTIVE, TRUNC(T.GL_DATE + 1))*/
                    AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                        NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1)
                    AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
                    AND FLV.LOOKUP_TYPE = 'CUX_CUSTOMER_AFFILIA'
                       
                    AND RT.CUSTOMER_TRX_ID = T.CUSTOMER_TRX_ID
                    AND T.POSTING_CONTROL_ID = -3 --未过账
                       /*AND T.GL_DATE BETWEEN NVL(CM.START_DATE, T.GL_DATE - 1) AND
                           NVL(CM.END_DATA, T.GL_DATE + 1)
                          --AND TO_CHAR(T.GL_DATE, 'yyyy-mm') = P_PERIOD
                       AND TRUNC(T.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE*/
                    AND T.ORG_ID = P_ORG_ID)
            AND GD.GL_DATE BETWEEN NVL(CM.START_DATE, GD.GL_DATE - 1) AND
                NVL(CM.END_DATA, GD.GL_DATE + 1)
               --AND TO_CHAR(T.GL_DATE, 'yyyy-mm') = P_PERIOD
            AND TRUNC(GD.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
               
               --KA票扣的条件 end   
            AND ((CM.CUSTOMER_AFFILIA IS NULL AND HCA.GLOBAL_ATTRIBUTE3 IS NULL) OR
                ((CM.CUSTOMER_AFFILIA NOT LIKE '%流通%') AND
                HCA.GLOBAL_ATTRIBUTE3 = CM.CUSTOMER_AFFILIA) OR
                (HCA.GLOBAL_ATTRIBUTE3 = '流通' AND CM.CUSTOMER_AFFILIA LIKE '%流通%' AND
                CM.CUSTOMER_AFFILIA LIKE '%' || HCA.ATTRIBUTE14 || '%'))
               
               --AND rt.customer_trx_id = 1075493   
            AND RT.ORG_ID = P_ORG_ID;
   
      CURSOR CUR_LINE_DATA(P_CUSTOMER_TRX_ID IN NUMBER) IS
         SELECT /*+ PARALLEL(4)*/
          CTL.LINE_NUMBER LINE_NUM,
          CTL.CUSTOMER_TRX_ID,
          CTL.CUSTOMER_TRX_LINE_ID,
          DECODE(CTL.INTERFACE_LINE_CONTEXT,
                 'OA_IMPORTED',
                 CTL.INTERFACE_LINE_ATTRIBUTE2,
                 CTL.INTERFACE_LINE_ATTRIBUTE1) ORDER_NUMBER,
          MB.SEGMENT1 ITEM_NUMBER,
          CTL.DESCRIPTION ITEM_DESC,
          
          NULL PRODUCT_CODE,
          NULL PRODUCT_NAME,
          --GCC.SEGMENT5 PRODUCT_CODE,
          /*(SELECT FFV.DESCRIPTION
           FROM FND_FLEX_VALUES_VL FFV
          WHERE FFV.FLEX_VALUE_SET_ID = 1015877
            AND TO_CHAR(FFV.FLEX_VALUE) = GCC.SEGMENT5) PRODUCT_NAME,*/
          CTL.UOM_CODE UNIT,
          NVL(CTL.QUANTITY_CREDITED, CTL.QUANTITY_INVOICED) QUANTITY,
          NULL CURRENCY_CODE,
          NVL(CT.EXCHANGE_RATE, 1) EXCHANGE_RATE,
          
          (NVL(CTL.GROSS_EXTENDED_AMOUNT, CTL.EXTENDED_AMOUNT) - NVL(CTL.TAX_RECOVERABLE, 0)) *
          NVL(CT.EXCHANGE_RATE, 1) FUN_NO_TAX_AMOUNT,
          NVL(CTL.TAX_RECOVERABLE, 0) * NVL(CT.EXCHANGE_RATE, 1) FUN_TAX_AMOUNT,
          NVL(CTL.GROSS_EXTENDED_AMOUNT, CTL.EXTENDED_AMOUNT) * NVL(CT.EXCHANGE_RATE, 1) FUN_TAX_INCLUD_AMOUNT,
          NVL(CTL.GROSS_EXTENDED_AMOUNT, CTL.EXTENDED_AMOUNT) - NVL(CTL.TAX_RECOVERABLE, 0) NO_TAX_AMOUNT,
          NVL(CTL.TAX_RECOVERABLE, 0) TAX_AMOUNT,
          NVL(CTL.GROSS_EXTENDED_AMOUNT, CTL.EXTENDED_AMOUNT) TAX_INCLUD_AMOUNT,
          
          NULL IF_APPRORTION,
          NULL APPROTION_STATUS,
          NULL APPROTION_TYPE,
          NULL APPROTION_LINE_ID,
          NULL STATUS_CODE,
          CTL.CUSTOMER_TRX_LINE_ID SOURCE_LINE_ID,
          CT.ORG_ID ORGANIZATION_ID,
          'N' PROCESS_STATUS,
          
          NULL GL_DATE,
          NULL PERIOD_NAME,
          --GD.GL_DATE,
          CTL.UNIT_SELLING_PRICE,
          --TO_CHAR(GD.GL_DATE, 'yyyy-mm') PERIOD_NAME,
          CTL.INTERFACE_LINE_ATTRIBUTE1,
          CTL.INTERFACE_LINE_ATTRIBUTE4
           FROM MTL_SYSTEM_ITEMS_B        MB,
                RA_CUSTOMER_TRX_LINES_ALL CTL,
                RA_CUSTOMER_TRX_ALL       CT
          WHERE 1 = 1
               /*       AND NOT EXISTS
               (SELECT 1
                        FROM CUX.CUX_AR_INVOICE_LINES AIL
                       WHERE 1 = 1
                         AND (NVL(AIL.PROCESS_STATUS, 'N') <> 'N' OR
                             (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') <> 'PE'))
                         AND AIL.SOURCE_LINE_ID = CTL.CUSTOMER_TRX_LINE_ID)*/
            AND MB.ORGANIZATION_ID(+) = CTL.WAREHOUSE_ID
            AND MB.INVENTORY_ITEM_ID(+) = CTL.INVENTORY_ITEM_ID
            AND CTL.CUSTOMER_TRX_ID = CT.CUSTOMER_TRX_ID
            AND CTL.LINE_TYPE = 'LINE'
            AND CT.CUSTOMER_TRX_ID = P_CUSTOMER_TRX_ID;
   
      CURSOR CUR_APPROTION IS
         SELECT 'RETURN' APPROTION_MODE,
                AIH.CUSTOMER_NAME,
                AIH.ORG_ID,
                AIL.APPROTION_TYPE APPROTION_TYPE,
                TO_CHAR(AIH.GL_DATE, 'yyyy-mm') PERIOD_NAME, --mod by is_chenmanqiong 20191213 tb WT-10829
                NULL SUM_SOURCE_NAME,
                SUM(DECODE(SIGN(AIL.FUN_TAX_INCLUD_AMOUNT),
                           -1,
                           NVL(AIL.FUN_TAX_INCLUD_AMOUNT, 0),
                           0)) NETATIVE_AMOUNT,
                SUM(NVL(AIL.FUN_TAX_INCLUD_AMOUNT, 0)) SUM_AMOUNT
           FROM CUX_AR_INVOICE_HEADERS   AIH,
                CUX.CUX_AR_INVOICE_LINES AIL
          WHERE 1 = 1
            AND AIH.SOURCE_NAME <> 'OA_IMPORTED'
            AND (NVL(AIL.PROCESS_STATUS, 'N') = 'N' OR
                (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') = 'PE'))
            AND NVL(AIL.APPROTION_STATUS, 'N') = 'N'
               --mod by is_chenmanqiong 20191213 tb WT-10829 start
               --AND TRUNC(AIH.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') >= TO_CHAR(L_START_DATE, 'yyyy-mm')
            AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') <= TO_CHAR(L_END_DATE, 'yyyy-mm')
               --mod by is_chenmanqiong 20191213 tb WT-10829 end
            AND AIH.HEADER_ID = AIL.HEADER_ID
            AND AIH.CUSTOMER_NAME = NVL(P_CUSTOMER_NAME, AIH.CUSTOMER_NAME)
            AND AIH.ORG_ID = NVL(P_ORG_ID, AIH.ORG_ID)
            AND (AIL.APPROTION_TYPE = 'AG' OR
                (AIL.APPROTION_TYPE = 'KA' AND AIH.SOURCE_NAME <> '人工'))
          GROUP BY AIH.CUSTOMER_NAME,
                   AIL.APPROTION_TYPE,
                   AIH.ORG_ID,
                   TO_CHAR(AIH.GL_DATE, 'yyyy-mm') --mod by is_chenmanqiong 20191213 tb WT-10829
         UNION ALL
         SELECT 'DEDUCTION' APPROTION_MODE,
                AIH.CUSTOMER_NAME,
                AIH.ORG_ID,
                AIL.APPROTION_TYPE APPROTION_TYPE,
                TO_CHAR(AIH.GL_DATE, 'yyyy-mm') PERIOD_NAME, --mod by is_chenmanqiong 20191213 tb WT-10829
                SUM(DECODE(AIH.SOURCE_NAME, '人工', 1, 0)) SUM_SOURCE_NAME,
                SUM(DECODE(SIGN(AIL.FUN_TAX_INCLUD_AMOUNT),
                           -1,
                           NVL(AIL.FUN_TAX_INCLUD_AMOUNT, 0),
                           0)) NETATIVE_AMOUNT,
                SUM(NVL(AIL.FUN_TAX_INCLUD_AMOUNT, 0)) SUM_AMOUNT
           FROM CUX_AR_INVOICE_HEADERS   AIH,
                CUX.CUX_AR_INVOICE_LINES AIL
          WHERE 1 = 1
            AND AIH.SOURCE_NAME <> 'OA_IMPORTED'
            AND (NVL(AIL.PROCESS_STATUS, 'N') = 'N' OR
                (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') = 'PE'))
            AND NVL(AIL.APPROTION_STATUS, 'N') = 'N'
               --mod by is_chenmanqiong 20191213 tb WT-10829 start
               --AND TRUNC(AIH.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') >= TO_CHAR(L_START_DATE, 'yyyy-mm')
            AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') <= TO_CHAR(L_END_DATE, 'yyyy-mm')
               --mod by is_chenmanqiong 20191213 tb WT-10829 end
            AND AIH.HEADER_ID = AIL.HEADER_ID
            AND AIH.CUSTOMER_NAME = NVL(P_CUSTOMER_NAME, AIH.CUSTOMER_NAME)
            AND AIH.ORG_ID = NVL(P_ORG_ID, AIH.ORG_ID)
            AND (AIL.APPROTION_TYPE = 'KA' AND
                (AIH.FUN_TAX_INCLUD_AMOUNT > 0 OR AIH.SOURCE_NAME = '人工'))
          GROUP BY AIH.CUSTOMER_NAME,
                   AIL.APPROTION_TYPE,
                   AIH.ORG_ID,
                   TO_CHAR(AIH.GL_DATE, 'yyyy-mm') --mod by is_chenmanqiong 20191213 tb WT-10829
         ;
   
      CURSOR CUX_DELETE IS
         SELECT AIL.HEADER_ID,
                AIL.LINE_ID
           FROM CUX_AR_INVOICE_LINES AIL
          WHERE 1 = 1
            AND EXISTS
          (SELECT 1
                   FROM CUX_AR_INVOICE_HEADERS AIH
                  WHERE 1 = 1
                    AND AIH.CUSTOMER_NAME = NVL(P_CUSTOMER_NAME, AIH.CUSTOMER_NAME)
                    AND AIH.HEADER_ID = AIL.HEADER_ID
                    AND AIH.ORG_ID = P_ORG_ID)
            AND (NVL(AIL.PROCESS_STATUS, 'N') = 'N' OR
                (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'N') = 'PE') OR
                (AIL.IF_APPRORTION = 'Y' AND AIL.APPROTION_STATUS = 'N'))
               --mod by is_chenmanqiong 20191213 tb WT-10829 start
            AND NOT EXISTS (SELECT 1
                   FROM CUX_AR_INVOICE_LINES TEMP
                  WHERE 1 = 1
                    AND NVL(TEMP.PROCESS_STATUS, 'N') IN ('P', 'I', 'M') --ADDED BY ECHIZEN 20231130 增加推送中状态
                    AND TEMP.LINE_ID <> AIL.LINE_ID
                    AND TEMP.ATTRIBUTE4 = AIL.ATTRIBUTE4
                    AND TEMP.ORG_ID = AIL.ORG_ID)
               --mod by is_chenmanqiong 20191213 tb WT-10829 end    
            AND AIL.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND AIL.ORG_ID = P_ORG_ID
            FOR UPDATE SKIP LOCKED;
   
      TYPE TBL_DATA IS TABLE OF CUR_DATA%ROWTYPE INDEX BY PLS_INTEGER;
   
      T_DATA                  TBL_DATA;
      L_HEADER_ID             NUMBER;
      L_LINE_ID               NUMBER;
      L_FUN_NO_TAX_AMOUNT     NUMBER;
      L_FUN_TAX_AMOUNT        NUMBER;
      L_FUN_TAX_INCLUD_AMOUNT NUMBER;
      L_NO_TAX_AMOUNT         NUMBER;
      L_TAX_AMOUNT            NUMBER;
      L_TAX_INCLUD_AMOUNT     NUMBER;
      L_APPROTION_TYPE        VARCHAR2(100);
      L_IF_APPRORTION         VARCHAR2(100);
      L_IS_FIRST              VARCHAR2(10);
      L_TEMP_HEADER_ID        NUMBER;
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST_SP';
      L_NETATIVE_AMOUNT NUMBER;
      L_LINE_COUNT      NUMBER;
   
      TYPE L_HEADER_ID_TAB IS TABLE OF NUMBER INDEX BY BINARY_INTEGER;
      L_HEADER_ID_T L_HEADER_ID_TAB;
   
      L_INVOICE_NUMBER VARCHAR2(50);
      L_SOURCE_LINE_ID NUMBER;
      L_SOURCE_NAME    CUX_AR_INVOICE_HEADERS.SOURCE_NAME%TYPE; --mod by is_chenmanqiong 20191213 tb WT-10829
   BEGIN
      --初始化处理方法返回状态
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
   
      L_START_DATE := FND_DATE.CANONICAL_TO_DATE(P_START_DATE);
      L_END_DATE   := FND_DATE.CANONICAL_TO_DATE(P_END_DATE);
   
      --删除数据
      FOR REC_DELETE IN CUX_DELETE
      LOOP
         INSERT INTO CUX_AR_INVOICE_TEMP
         VALUES
            (REC_DELETE.HEADER_ID,
             REC_DELETE.LINE_ID);
      END LOOP;
   
      FOR REC_DELETE1 IN (SELECT DISTINCT HEADER_ID
                            FROM CUX_AR_INVOICE_TEMP)
      LOOP
         --mod by is_chenmanqiong 20191213 tb WT-10829 start
         /*      BEGIN
           SELECT aih.source_name 
                  INTO l_source_name
             FROM CUX_AR_INVOICE_HEADERS AIH
            WHERE AIH.HEADER_ID = REC_DELETE1.HEADER_ID;
         EXCEPTION
           WHEN OTHERS THEN
             l_source_name := NULL;
         END;
         
         IF nvl(l_source_name,'-1') = '人工-票扣' THEN
           CONTINUE;
         END IF;    */
         --mod by is_chenmanqiong 20191213 tb WT-10829 end
      
         DELETE FROM CUX_AR_INVOICE_LINES AIL
          WHERE 1 = 1
            AND AIL.HEADER_ID = REC_DELETE1.HEADER_ID;
      
         DELETE FROM CUX_AR_INVOICE_HEADERS AIH
          WHERE AIH.HEADER_ID = REC_DELETE1.HEADER_ID;
      END LOOP;
   
      COMMIT;
   
      --打开游标，获取游标数据到变量中
      OPEN CUR_DATA;
      FETCH CUR_DATA BULK COLLECT
         INTO T_DATA;
   
      --对数据进行处理
      FOR IDX IN 1 .. T_DATA.COUNT
      LOOP
         BEGIN
            SAVEPOINT L_SAVEPOINT_NAME;
         
            L_FUN_NO_TAX_AMOUNT     := 0;
            L_FUN_TAX_AMOUNT        := 0;
            L_FUN_TAX_INCLUD_AMOUNT := 0;
            L_NO_TAX_AMOUNT         := 0;
            L_TAX_AMOUNT            := 0;
            L_TAX_INCLUD_AMOUNT     := 0;
            L_APPROTION_TYPE        := NULL;
            L_IF_APPRORTION         := NULL;
            L_FLAG                  := NULL;
            L_IS_FIRST              := NULL;
            L_LINE_COUNT            := 0;
            L_INVOICE_NUMBER        := NULL;
         
            --mod by is_chenmanqiong 20191213 tb WT-10829 start
            SELECT COUNT(1)
              INTO L_BATCH_COUNT
              FROM CUX_AR_INVOICE_HEADERS AIH,
                   CUX_AR_INVOICE_LINES   AIL,
                   CUX_AR_INVOICE_LINES   TEMP
             WHERE 1 = 1
               AND TEMP.ORG_ID = AIL.ORG_ID
               AND TEMP.LINE_ID <> AIL.LINE_ID
               AND NVL(TEMP.PROCESS_STATUS, 'N') IN ('P', 'I')
               AND TEMP.ATTRIBUTE4 = AIL.ATTRIBUTE4
               AND AIL.HEADER_ID = AIH.HEADER_ID
               AND AIH.ORG_ID = T_DATA(IDX).ORG_ID
               AND AIH.SOURCE_LINE_ID = T_DATA(IDX).CUSTOMER_TRX_ID;
         
            IF L_BATCH_COUNT > 0 THEN
               LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                       .TRX_NUMBER || '已经被成功分摊，并且同一批分摊的数据已有部分成功推送到百望！');
               CONTINUE;
            END IF;
            --mod by is_chenmanqiong 20191213 tb WT-10829 end        
         
            IF T_DATA(IDX).BUYER_TYPE = '1' AND T_DATA(IDX).ORGANIZATION_CODE IS NULL THEN
               L_ERROR_COUNT := L_ERROR_COUNT + 1;
               LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                       .TRX_NUMBER || '购方单位类型为企业，则购方单位税号不能为空！');
               CONTINUE;
            END IF;
         
            BEGIN
               SELECT CUX.CUX_AR_INVOICE_HEADERS_S.NEXTVAL
                 INTO L_HEADER_ID
                 FROM DUAL;
            EXCEPTION
               WHEN OTHERS THEN
                  L_ERROR_COUNT := L_ERROR_COUNT + 1;
                  LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                          .TRX_NUMBER || '客户：' || T_DATA(IDX).CUSTOMER_NAME || '客户账号：' || T_DATA(IDX)
                          .CUSTOMER_NUMBER || '获取 CUX_AR_INVOICE_HEADERS 的 NEXTVAL 失败！');
                  CONTINUE;
            END;
         
            BEGIN
               SELECT FLV.ATTRIBUTE2
                 INTO L_APPROTION_TYPE
                 FROM FND_LOOKUP_VALUES_VL FLV
                WHERE 1 = 1
                  AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                      NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1)
                  AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
                  AND FLV.LOOKUP_TYPE = 'CUX_CUSTOMER_AFFILIA'
                  AND FLV.DESCRIPTION = T_DATA(IDX).CUSTOMER_AFFILIA;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  L_APPROTION_TYPE := NULL;
               WHEN OTHERS THEN
                  L_ERROR_COUNT := L_ERROR_COUNT + 1;
                  LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                          .TRX_NUMBER || '对应的客户归属【' || T_DATA(IDX).CUSTOMER_AFFILIA ||
                          '】在快码【CUX_CUSTOMER_AFFILIA】没有维护分摊类型！');
                  CONTINUE;
            END;
         
            FOR REC_LINE_DATA IN CUR_LINE_DATA(T_DATA(IDX).CUSTOMER_TRX_ID)
            LOOP
               BEGIN
                  L_SOURCE_LINE_ID := REC_LINE_DATA.SOURCE_LINE_ID;
                  --【校验】贷项通知单事务处理行，单价>0,金额<0
                  IF T_DATA(IDX).TYPE IN ('DM', 'CM') AND REC_LINE_DATA.UNIT_SELLING_PRICE < 0 THEN
                     L_ERROR_COUNT := L_ERROR_COUNT + 1;
                     LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                             .TRX_NUMBER || ' 属于贷项通知单/借项通知单,行号' || REC_LINE_DATA.LINE_NUM || '，单价：' ||
                             REC_LINE_DATA.UNIT_SELLING_PRICE || '<0,不符合推送条件');
                     ROLLBACK TO L_SAVEPOINT_NAME;
                     GOTO ENDLOOP;
                  END IF;
               
                  IF NVL(REC_LINE_DATA.TAX_AMOUNT, 0) = 0 AND
                     NVL(REC_LINE_DATA.TAX_INCLUD_AMOUNT, 0) = 0 AND
                     NVL(REC_LINE_DATA.NO_TAX_AMOUNT, 0) = 0 THEN
                     CONTINUE;
                  END IF;
               
                  IF NVL(T_DATA(IDX).IF_MERGE, 'N') <> 'Y' THEN
                     --获取产品线信息
                     BEGIN
                        SELECT GCC.SEGMENT5    PRODUCT_CODE,
                               VAL.DESCRIPTION PRODUCT_NAME
                          INTO REC_LINE_DATA.PRODUCT_CODE,
                               REC_LINE_DATA.PRODUCT_NAME
                          FROM FND_FLEX_VALUES_VL           VAL,
                               FND_FLEX_VSET_V              VSET,
                               GL_CODE_COMBINATIONS         GCC,
                               RA_CUST_TRX_LINE_GL_DIST_ALL GD
                         WHERE 1 = 1
                           AND VSET.FLEX_VALUE_SET_ID = VAL.FLEX_VALUE_SET_ID
                           AND (VSET.VALIDATION_TYPE IN ('I', 'D', 'X', 'Y') OR
                               (VSET.VALIDATION_TYPE = 'F' AND VSET.SUMMARY_ALLOWED_FLAG = 'Y'))
                           AND VSET.PARENT_VALUE_SET_NAME = 'ALPHA_GL_PROJ'
                           AND VSET.DEP_VALUE_SET_NAME IS NULL
                           AND TO_CHAR(VAL.FLEX_VALUE) = GCC.SEGMENT5
                           AND GCC.CODE_COMBINATION_ID = GD.CODE_COMBINATION_ID
                           AND GD.CUSTOMER_TRX_LINE_ID = REC_LINE_DATA.CUSTOMER_TRX_LINE_ID
                           AND ROWNUM = 1;
                     
                     EXCEPTION
                        WHEN OTHERS THEN
                           NULL;
                           L_ERROR_COUNT := L_ERROR_COUNT + 1;
                           LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                                   .TRX_NUMBER || ' 获取产品线信息失败');
                           ROLLBACK TO L_SAVEPOINT_NAME;
                           GOTO ENDLOOP;
                     END;
                  
                     REC_LINE_DATA.GL_DATE     := T_DATA(IDX).GL_DATE;
                     REC_LINE_DATA.PERIOD_NAME := T_DATA(IDX).PERIOD_NAME;
                  
                     --类型      
                     /*DELETE FROM CUX_AR_INVOICE_LINES T
                     WHERE 1 = 1
                       AND T.ORG_ID = P_ORG_ID
                       AND T.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                       AND T.SOURCE_LINE_ID = REC_LINE_DATA.SOURCE_LINE_ID;*/
                  
                     --按照事务处理类型映射的开票代码类型获取商品编码，商品编码（I)行上item_code,其它（O） attribute4，合同代码（C），attribute4
                     BEGIN
                        SELECT FLV.TAG
                          INTO L_INVOICE_FLAG
                          FROM FND_LOOKUP_VALUES_VL FLV
                         WHERE 1 = 1
                           AND FLV.LOOKUP_TYPE = 'CUX_AR_ITEM_INVOICE_TYPE'
                           AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
                           AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                               NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1)
                           AND FLV.MEANING = T_DATA(IDX).INVOICE_CODE_TYPE;
                     EXCEPTION
                        WHEN OTHERS THEN
                           L_INVOICE_FLAG := 'N';
                     END;
                  
                     IF NVL(L_INVOICE_FLAG, 'N') = 'Y' THEN
                        L_INVOICE_NUMBER := T_DATA(IDX).INVOICE_CODE;
                     ELSE
                        L_INVOICE_NUMBER := REPLACE(REC_LINE_DATA.ITEM_NUMBER, ' ', '');
                     END IF;
                  
                     --如果来源是合同+开票流程的，含税金额取接口表的
                     IF T_DATA(IDX).SOURCE_NAME = 'OA_IMPORTED' AND
                         SUBSTR(REC_LINE_DATA.INTERFACE_LINE_ATTRIBUTE1, 1, 4) = '开票流程' THEN
                        BEGIN
                           SELECT TO_NUMBER(RCTY.ATTRIBUTE3)
                             INTO L_RATE
                             FROM RA_CUST_TRX_TYPES_ALL RCTY
                            WHERE 1 = 1
                              AND RCTY.ORG_ID = P_ORG_ID
                              AND RCTY.CUST_TRX_TYPE_ID = T_DATA(IDX).TRX_TYPE_ID;
                        EXCEPTION
                           WHEN OTHERS THEN
                              L_RATE := NULL;
                        END;
                     
                        IF L_RATE IS NULL THEN
                           BEGIN
                              SELECT TO_NUMBER(SUBSTR(CCI.TAX_CODE, 9))
                                INTO L_RATE
                                FROM CUX_CUSTOMER_INFO_V CCI,
                                     HR_OPERATING_UNITS  HOU
                               WHERE 1 = 1
                                 AND CCI.COMPANY_CODE = HOU.SHORT_CODE
                                 AND HOU.ORGANIZATION_ID = P_ORG_ID
                                 AND CCI.PARTY_ID1 = T_DATA(IDX).CUST_ACCOUNT_ID
                                 AND CCI.PARTY_SITE_ID = T_DATA(IDX).PARTY_SITE_ID;
                           EXCEPTION
                              WHEN OTHERS THEN
                                 L_ERROR_COUNT := L_ERROR_COUNT + 1;
                                 LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID ||
                                         ' AR事务处理编号：' || T_DATA(IDX).TRX_NUMBER || ' 获取税率失败');
                                 ROLLBACK TO L_SAVEPOINT_NAME;
                                 GOTO ENDLOOP;
                           END;
                        END IF;
                     
                        SELECT CII.AMOUNT,
                               CII.AMOUNT * REC_LINE_DATA.EXCHANGE_RATE
                          INTO REC_LINE_DATA.TAX_INCLUD_AMOUNT,
                               REC_LINE_DATA.FUN_TAX_INCLUD_AMOUNT
                          FROM CUX_AR_INVOICE_INTERFACE CII
                         WHERE 1 = 1
                           AND CII.INTERFACE_ID = REC_LINE_DATA.INTERFACE_LINE_ATTRIBUTE4;
                     
                        REC_LINE_DATA.TAX_AMOUNT := ROUND(REC_LINE_DATA.TAX_INCLUD_AMOUNT /
                                                          (1 + L_RATE / 100) * (L_RATE / 100),
                                                          2);
                     
                        REC_LINE_DATA.FUN_TAX_AMOUNT := ROUND(REC_LINE_DATA.FUN_TAX_INCLUD_AMOUNT /
                                                              (1 + L_RATE / 100) * (L_RATE / 100),
                                                              2) * REC_LINE_DATA.EXCHANGE_RATE;
                     
                        REC_LINE_DATA.NO_TAX_AMOUNT := NVL(REC_LINE_DATA.TAX_INCLUD_AMOUNT, 0) -
                                                       NVL(REC_LINE_DATA.TAX_AMOUNT, 0);
                     
                        REC_LINE_DATA.FUN_NO_TAX_AMOUNT := NVL(REC_LINE_DATA.FUN_TAX_INCLUD_AMOUNT,
                                                               0) -
                                                           NVL(REC_LINE_DATA.FUN_TAX_AMOUNT, 0);
                     
                     END IF;
                  
                     --插入数据
                     INSERT INTO CUX.CUX_AR_INVOICE_LINES
                        (HEADER_ID,
                         LINE_ID,
                         LINE_NUM,
                         ORDER_NUMBER,
                         ITEM_NUMBER,
                         ITEM_DESC,
                         PRODUCT_CODE,
                         PRODUCT_NAME,
                         UNIT,
                         QUANTITY,
                         CURRENCY_CODE,
                         FUN_NO_TAX_AMOUNT,
                         FUN_TAX_AMOUNT,
                         FUN_TAX_INCLUD_AMOUNT,
                         NO_TAX_AMOUNT,
                         TAX_AMOUNT,
                         TAX_INCLUD_AMOUNT,
                         IF_APPRORTION,
                         APPROTION_STATUS,
                         APPROTION_TYPE,
                         APPROTION_LINE_ID,
                         STATUS_CODE,
                         INVOICE_CODE,
                         INVOICE_NUMBER,
                         INVOICE_AMOUNT,
                         INVOICE_DATE,
                         ORGANIZATION_ID,
                         DESCRIPTION,
                         SOURCE_CODE,
                         SOURCE_LINE_ID,
                         SOURCE_REFERENCE,
                         PROCESS_GROUP_ID,
                         PROCESS_STATUS,
                         PROCESS_DATE,
                         PROCESS_MESSAGE,
                         OBJECT_VERSION_NUMBER,
                         CREATION_DATE,
                         CREATED_BY,
                         LAST_UPDATED_BY,
                         LAST_UPDATE_DATE,
                         LAST_UPDATE_LOGIN,
                         PROGRAM_APPLICATION_ID,
                         PROGRAM_ID,
                         PROGRAM_UPDATE_DATE,
                         REQUEST_ID,
                         ATTRIBUTE_CATEGORY,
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
                         GL_DATE,
                         PERIOD_NAME,
                         ORG_ID)
                     VALUES
                        (L_HEADER_ID,
                         CUX.CUX_AR_INVOICE_LINES_S.NEXTVAL,
                         REC_LINE_DATA.LINE_NUM,
                         REC_LINE_DATA.ORDER_NUMBER,
                         L_INVOICE_NUMBER,
                         REC_LINE_DATA.ITEM_DESC,
                         /*  DECODE(T_DATA(IDX).SOURCE_NAME,
                         'OA_IMPORTED',
                         L_INVOICE_TYPE,
                         REC_LINE_DATA.ITEM_NUMBER),*/
                         --REC_LINE_DATA.ITEM_DESC,
                         REC_LINE_DATA.PRODUCT_CODE,
                         REC_LINE_DATA.PRODUCT_NAME,
                         REC_LINE_DATA.UNIT,
                         REC_LINE_DATA.QUANTITY,
                         T_DATA(IDX).CURRENCY_CODE,
                         REC_LINE_DATA.FUN_NO_TAX_AMOUNT,
                         REC_LINE_DATA.FUN_TAX_AMOUNT,
                         REC_LINE_DATA.FUN_TAX_INCLUD_AMOUNT,
                         REC_LINE_DATA.NO_TAX_AMOUNT,
                         REC_LINE_DATA.TAX_AMOUNT,
                         REC_LINE_DATA.TAX_INCLUD_AMOUNT,
                         L_IF_APPRORTION,
                         REC_LINE_DATA.APPROTION_STATUS,
                         L_APPROTION_TYPE,
                         REC_LINE_DATA.APPROTION_LINE_ID,
                         REC_LINE_DATA.STATUS_CODE,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         REC_LINE_DATA.ORGANIZATION_ID,
                         NULL,
                         NULL,
                         REC_LINE_DATA.SOURCE_LINE_ID,
                         NULL,
                         NULL,
                         REC_LINE_DATA.PROCESS_STATUS,
                         NULL,
                         NULL,
                         NULL,
                         SYSDATE,
                         -1,
                         -1,
                         SYSDATE,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         NULL,
                         REC_LINE_DATA.GL_DATE,
                         REC_LINE_DATA.PERIOD_NAME,
                         P_ORG_ID);
                  
                  END IF;
               
                  L_FUN_NO_TAX_AMOUNT := L_FUN_NO_TAX_AMOUNT + REC_LINE_DATA.FUN_NO_TAX_AMOUNT;
               
                  L_FUN_TAX_AMOUNT := L_FUN_TAX_AMOUNT + REC_LINE_DATA.FUN_TAX_AMOUNT;
               
                  L_FUN_TAX_INCLUD_AMOUNT := L_FUN_TAX_INCLUD_AMOUNT +
                                             REC_LINE_DATA.FUN_TAX_INCLUD_AMOUNT;
               
                  L_NO_TAX_AMOUNT := L_NO_TAX_AMOUNT + REC_LINE_DATA.NO_TAX_AMOUNT;
               
                  L_TAX_AMOUNT := L_TAX_AMOUNT + REC_LINE_DATA.TAX_AMOUNT;
               
                  L_TAX_INCLUD_AMOUNT := L_TAX_INCLUD_AMOUNT + REC_LINE_DATA.TAX_INCLUD_AMOUNT;
               
                  L_LINE_COUNT := L_LINE_COUNT + 1;
               EXCEPTION
                  WHEN OTHERS THEN
                  
                     LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                             .TRX_NUMBER || ' 行id' || REC_LINE_DATA.CUSTOMER_TRX_LINE_ID ||
                             '处理过程中失败！具体错误如下：');
                     LOG_MSG(SQLCODE || '-' || SQLERRM);
                     L_ERROR_COUNT := L_ERROR_COUNT + 1;
                     ROLLBACK TO L_SAVEPOINT_NAME;
                     GOTO ENDLOOP;
               END;
            END LOOP;
         
            IF L_LINE_COUNT = 0 THEN
               CONTINUE;
            END IF;
         
            T_DATA(IDX).FUN_NO_TAX_AMOUNT := L_FUN_NO_TAX_AMOUNT;
            T_DATA(IDX).FUN_TAX_AMOUNT := L_FUN_TAX_AMOUNT;
            T_DATA(IDX).FUN_TAX_INCLUD_AMOUNT := L_FUN_TAX_INCLUD_AMOUNT;
            T_DATA(IDX).NO_TAX_AMOUNT := L_NO_TAX_AMOUNT;
            T_DATA(IDX).TAX_AMOUNT := L_TAX_AMOUNT;
            T_DATA(IDX).TAX_INCLUD_AMOUNT := L_TAX_INCLUD_AMOUNT;
         
            IF NVL(T_DATA(IDX).IF_MERGE, 'N') = 'Y' THEN
               --插入数据
               INSERT INTO CUX.CUX_AR_INVOICE_LINES
                  (HEADER_ID,
                   LINE_ID,
                   LINE_NUM,
                   ORDER_NUMBER,
                   ITEM_NUMBER,
                   ITEM_DESC,
                   PRODUCT_CODE,
                   PRODUCT_NAME,
                   UNIT,
                   QUANTITY,
                   CURRENCY_CODE,
                   FUN_NO_TAX_AMOUNT,
                   FUN_TAX_AMOUNT,
                   FUN_TAX_INCLUD_AMOUNT,
                   NO_TAX_AMOUNT,
                   TAX_AMOUNT,
                   TAX_INCLUD_AMOUNT,
                   IF_APPRORTION,
                   APPROTION_STATUS,
                   APPROTION_TYPE,
                   APPROTION_LINE_ID,
                   STATUS_CODE,
                   INVOICE_CODE,
                   INVOICE_NUMBER,
                   INVOICE_AMOUNT,
                   INVOICE_DATE,
                   ORGANIZATION_ID,
                   DESCRIPTION,
                   SOURCE_CODE,
                   SOURCE_LINE_ID,
                   SOURCE_REFERENCE,
                   PROCESS_GROUP_ID,
                   PROCESS_STATUS,
                   PROCESS_DATE,
                   PROCESS_MESSAGE,
                   OBJECT_VERSION_NUMBER,
                   CREATION_DATE,
                   CREATED_BY,
                   LAST_UPDATED_BY,
                   LAST_UPDATE_DATE,
                   LAST_UPDATE_LOGIN,
                   PROGRAM_APPLICATION_ID,
                   PROGRAM_ID,
                   PROGRAM_UPDATE_DATE,
                   REQUEST_ID,
                   ATTRIBUTE_CATEGORY,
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
                   GL_DATE,
                   PERIOD_NAME,
                   ORG_ID)
               VALUES
                  (L_HEADER_ID,
                   CUX.CUX_AR_INVOICE_LINES_S.NEXTVAL,
                   1,
                   NULL,
                   T_DATA(IDX).INVOICE_CODE,
                   T_DATA(IDX).INVOICE_DESC,
                   /*  DECODE(T_DATA(IDX).SOURCE_NAME,
                   'OA_IMPORTED',
                   L_INVOICE_TYPE,
                   REC_LINE_DATA.ITEM_NUMBER),*/
                   --REC_LINE_DATA.ITEM_DESC,
                   NULL,
                   NULL,
                   NULL,
                   1,
                   T_DATA(IDX).CURRENCY_CODE,
                   T_DATA(IDX).FUN_NO_TAX_AMOUNT,
                   T_DATA(IDX).FUN_TAX_AMOUNT,
                   T_DATA(IDX).FUN_TAX_INCLUD_AMOUNT,
                   T_DATA(IDX).NO_TAX_AMOUNT,
                   T_DATA(IDX).TAX_AMOUNT,
                   T_DATA(IDX).TAX_INCLUD_AMOUNT,
                   --mod by is_chenmanqiong 20191225 tb WT-10829 start
                   L_IF_APPRORTION,
                   NULL,
                   L_APPROTION_TYPE,
                   --mod by is_chenmanqiong 20191225 tb WT-10829 end
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   L_SOURCE_LINE_ID,
                   NULL,
                   NULL,
                   T_DATA(IDX).PROCESS_STATUS,
                   NULL,
                   NULL,
                   NULL,
                   SYSDATE,
                   -1,
                   -1,
                   SYSDATE,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   NULL,
                   T_DATA(IDX).GL_DATE,
                   T_DATA(IDX).PERIOD_NAME,
                   P_ORG_ID);
            END IF;
         
            /*DELETE FROM CUX.CUX_AR_INVOICE_HEADERS T
            WHERE T.SOURCE_LINE_ID = T_DATA(IDX).CUSTOMER_TRX_ID;*/
         
            INSERT INTO CUX.CUX_AR_INVOICE_HEADERS
               (HEADER_ID,
                TRX_NUMBER,
                SOURCE_NAME,
                GL_DATE,
                TRX_DATE,
                TRX_TYPE_ID,
                TRX_TYPE_NAME,
                CUSTOMER_NUMBER,
                CUSTOMER_NAME,
                CUST_ADDRESS_PHONE,
                CUST_BANK_ACCOUNT,
                CUST_EMAIL,
                CUST_PHONE,
                REMARKS,
                INVOICE_TYPE,
                COMPANY_TAX_NUM,
                INVOICE_TYPE_CODE,
                BUYER_TYPE,
                IF_GENERAL_TAX,
                CUSTOMER_AFFILIA,
                ORGANIZATION_CODE,
                CURRENCY_CODE,
                FUN_NO_TAX_AMOUNT,
                FUN_TAX_AMOUNT,
                FUN_TAX_INCLUD_AMOUNT,
                NO_TAX_AMOUNT,
                TAX_AMOUNT,
                TAX_INCLUD_AMOUNT,
                ORG_ID,
                DESCRIPTION,
                SOURCE_CODE,
                SOURCE_LINE_ID,
                SOURCE_REFERENCE,
                PROCESS_GROUP_ID,
                PROCESS_STATUS,
                PROCESS_DATE,
                PROCESS_MESSAGE,
                OBJECT_VERSION_NUMBER,
                CREATION_DATE,
                CREATED_BY,
                LAST_UPDATED_BY,
                LAST_UPDATE_DATE,
                LAST_UPDATE_LOGIN,
                PROGRAM_APPLICATION_ID,
                PROGRAM_ID,
                PROGRAM_UPDATE_DATE,
                REQUEST_ID,
                ATTRIBUTE_CATEGORY,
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
                PERIOD_NAME)
            VALUES
               (L_HEADER_ID,
                T_DATA(IDX).TRX_NUMBER,
                T_DATA(IDX).SOURCE_NAME,
                T_DATA(IDX).GL_DATE,
                T_DATA(IDX).TRX_DATE,
                T_DATA(IDX).TRX_TYPE_ID,
                T_DATA(IDX).TRX_TYPE_NAME,
                T_DATA(IDX).CUSTOMER_NUMBER,
                T_DATA(IDX).CUSTOMER_NAME,
                T_DATA(IDX).CUST_ADDRESS_PHONE,
                T_DATA(IDX).CUST_BANK_ACCOUNT,
                T_DATA(IDX).CUST_EMAIL,
                T_DATA(IDX).CUST_PHONE,
                T_DATA(IDX).REMARKS,
                T_DATA(IDX).INVOICE_TYPE,
                T_DATA(IDX).COMPANY_TAX_NUM,
                T_DATA(IDX).INVOICE_TYPE_CODE,
                T_DATA(IDX).BUYER_TYPE,
                T_DATA(IDX).IF_GENERAL_TAX,
                T_DATA(IDX).CUSTOMER_AFFILIA,
                T_DATA(IDX).ORGANIZATION_CODE,
                T_DATA(IDX).CURRENCY_CODE,
                T_DATA(IDX).FUN_NO_TAX_AMOUNT,
                T_DATA(IDX).FUN_TAX_AMOUNT,
                T_DATA(IDX).FUN_TAX_INCLUD_AMOUNT,
                T_DATA(IDX).NO_TAX_AMOUNT,
                T_DATA(IDX).TAX_AMOUNT,
                T_DATA(IDX).TAX_INCLUD_AMOUNT,
                T_DATA(IDX).ORG_ID,
                NULL,
                NULL,
                T_DATA(IDX).CUSTOMER_TRX_ID,
                NULL,
                NULL,
                T_DATA(IDX).PROCESS_STATUS,
                NULL,
                NULL,
                NULL,
                SYSDATE,
                -1,
                -1,
                SYSDATE,
                NULL,
                NULL,
                NULL,
                NULL,
                G_REQUEST_ID,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                NULL,
                T_DATA(IDX).PERIOD_NAME);
         
            COMMIT;
         
            <<ENDLOOP>>
            NULL;
         EXCEPTION
            WHEN OTHERS THEN
            
               LOG_MSG('AR事务处理id:' || T_DATA(IDX).CUSTOMER_TRX_ID || ' AR事务处理编号：' || T_DATA(IDX)
                       .TRX_NUMBER || '处理过程中失败！具体错误如下：');
               LOG_MSG(SQLCODE || '-' || SQLERRM);
               L_ERROR_COUNT := L_ERROR_COUNT + 1;
               ROLLBACK TO L_SAVEPOINT_NAME;
         END;
      END LOOP;
   
      --关闭游标
      CLOSE CUR_DATA;
   
      FOR REC_APPROTION IN CUR_APPROTION
      LOOP
         BEGIN
            SAVEPOINT L_SAVEPOINT_NAME;
         
            --AG-KA_RETURN
            IF REC_APPROTION.APPROTION_MODE = 'RETURN' AND
               NVL(REC_APPROTION.NETATIVE_AMOUNT, 0) < 0 AND NVL(REC_APPROTION.SUM_AMOUNT, 0) > 0 THEN
            
               UPDATE CUX_AR_INVOICE_LINES AIL
                  SET AIL.APPROTION_TYPE = REC_APPROTION.APPROTION_TYPE,
                      AIL.IF_APPRORTION  = 'Y'
                WHERE 1 = 1
                  AND EXISTS
                (SELECT 1
                         FROM CUX_AR_INVOICE_HEADERS AIH,
                              CUX_AR_INVOICE_LINES   AIL1
                        WHERE 1 = 1
                          AND AIH.HEADER_ID = AIL1.HEADER_ID
                          AND AIH.CUSTOMER_NAME = REC_APPROTION.CUSTOMER_NAME
                          AND AIH.ORG_ID = REC_APPROTION.ORG_ID
                          AND AIH.HEADER_ID = AIL.HEADER_ID
                          AND AIL1.LINE_ID = AIL.LINE_ID
                          AND (AIL.APPROTION_TYPE = 'AG' OR
                              (AIL.APPROTION_TYPE = 'KA' AND AIH.SOURCE_NAME <> '人工'))
                             --mod by is_chenmanqiong 20191213 tb WT-10829 start    
                             --AND AIH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                          AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') = REC_APPROTION.PERIOD_NAME
                       --mod by is_chenmanqiong 20191213 tb WT-10829 end
                       )
                  AND (NVL(AIL.PROCESS_STATUS, 'N') = 'N' OR
                      (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') = 'PE'))
               --AND AIL.PERIOD_NAME = P_PERIOD
               ;
            
            END IF;
         
            --KA DEDUCTION
            IF REC_APPROTION.APPROTION_MODE = 'DEDUCTION' AND REC_APPROTION.SUM_SOURCE_NAME > 0 AND
               NVL(REC_APPROTION.SUM_AMOUNT, 0) > 0 THEN
            
               --mod by is_chenmanqiong 20191219 tb WT-10841 start
               --检查过账状态
               /*          SELECT COUNT(1)
                INTO L_COUNT
                FROM CUX_AR_INVOICE_LINES         CIL,
                     CUX_AR_INVOICE_HEADERS       CIH,
                     RA_CUST_TRX_LINE_GL_DIST_ALL RCTL
               WHERE 1 = 1
                 AND CIH.HEADER_ID = CIL.HEADER_ID
                 AND CIH.CUSTOMER_NAME = REC_APPROTION.CUSTOMER_NAME
                 AND CIH.ORG_ID = REC_APPROTION.ORG_ID
                 AND CIH.SOURCE_NAME = '人工'
                    --AND CIH.PERIOD_NAME = P_PERIOD
                 AND CIH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                 AND CIL.SOURCE_LINE_ID = RCTL.CUSTOMER_TRX_LINE_ID
                 AND RCTL.ORG_ID = P_ORG_ID
                    --AND TO_CHAR(RCTL.GL_DATE, 'YYYY-MM') = P_PERIOD
                 AND CIH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                 AND RCTL.POSTING_CONTROL_ID <> -3;*/
               --mod by is_chenmanqiong 20191219 tb WT-10841 end
            
               --IF L_COUNT = 0 THEN  --mod by is_chenmanqiong 20191219 tb WT-10841
               UPDATE CUX_AR_INVOICE_LINES AIL
                  SET AIL.APPROTION_TYPE = REC_APPROTION.APPROTION_TYPE,
                      AIL.IF_APPRORTION  = 'Y'
                WHERE 1 = 1
                  AND EXISTS
                (SELECT 1
                         FROM RA_CUST_TRX_LINE_GL_DIST_ALL RCTL,
                              CUX_AR_INVOICE_HEADERS       AIH
                        WHERE 1 = 1
                          AND RCTL.POSTING_CONTROL_ID = -3 --未过账
                          AND RCTL.CUSTOMER_TRX_LINE_ID = AIL.SOURCE_LINE_ID
                          AND AIH.CUSTOMER_NAME = REC_APPROTION.CUSTOMER_NAME
                          AND AIH.ORG_ID = REC_APPROTION.ORG_ID
                          AND AIH.HEADER_ID = AIL.HEADER_ID
                          AND AIL.APPROTION_TYPE = 'KA'
                          AND AIH.SOURCE_NAME = '人工'
                             --mod by is_chenmanqiong 20191213 tb WT-10829 start 
                             --AND AIH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                          AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') = REC_APPROTION.PERIOD_NAME
                       --mod by is_chenmanqiong 20191213 tb WT-10829 end
                       )
                  AND (NVL(AIL.PROCESS_STATUS, 'N') = 'N' OR
                      (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') = 'PE'))
               --AND AIL.PERIOD_NAME = P_PERIOD
               ;
            
               L_UPDATE_COUNT := SQL%ROWCOUNT;
            
               IF NVL(L_UPDATE_COUNT, 0) > 0 THEN
                  UPDATE CUX_AR_INVOICE_LINES AIL
                     SET AIL.APPROTION_TYPE = REC_APPROTION.APPROTION_TYPE,
                         AIL.IF_APPRORTION  = 'Y'
                   WHERE 1 = 1
                     AND AIL.FUN_TAX_INCLUD_AMOUNT >= 0
                     AND EXISTS
                   (SELECT 1
                            FROM CUX_AR_INVOICE_HEADERS AIH
                           WHERE 1 = 1
                             AND AIH.CUSTOMER_NAME = REC_APPROTION.CUSTOMER_NAME
                             AND AIH.ORG_ID = REC_APPROTION.ORG_ID
                             AND AIH.HEADER_ID = AIL.HEADER_ID
                             AND AIL.APPROTION_TYPE = 'KA'
                             AND AIH.SOURCE_NAME <> '人工'
                                --mod by is_chenmanqiong 20191213 tb WT-10829 start 
                                --AND AIH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                             AND TO_CHAR(AIH.GL_DATE, 'yyyy-mm') = REC_APPROTION.PERIOD_NAME
                          --mod by is_chenmanqiong 20191213 tb WT-10829 end
                          )
                     AND (NVL(AIL.PROCESS_STATUS, 'N') = 'N' OR
                         (NVL(AIL.PROCESS_STATUS, 'N') = 'E' AND NVL(AIL.STATUS_CODE, 'PE') = 'PE'))
                  --AND AIL.PERIOD_NAME = P_PERIOD
                  ;
               END IF; --mod by is_chenmanqiong 20191219 tb WT-10841
            END IF;
         
         EXCEPTION
            WHEN OTHERS THEN
               LOG_MSG('客户:' || REC_APPROTION.CUSTOMER_NAME || '处理分摊过程失败！具体错误信息如下:');
               LOG_MSG(SQLCODE || '-' || SQLERRM);
               L_ERROR_COUNT := L_ERROR_COUNT + 1;
               ROLLBACK TO L_SAVEPOINT_NAME;
         END;
      END LOOP;
   
      IF L_ERROR_COUNT <> 0 THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
   
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         --ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         ROLLBACK;
         FND_FILE.PUT_LINE(FND_FILE.LOG,
                           'format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      P_SAVEPOINT_NAME => NULL,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END PROCESS_REQUEST;

   /* ===============================================================
   *    PROGRAM NAME:   MAIN
   *    AUTHOR      :   IS_CHENMANQIONG
   *    DATE        :   2019-08-15
   *    PURPOSE     :   模板
   *    PARAMETER   :
                        OUT     ERRBUF              错误信息
   *                    OUT     RETCODE             返回标识（0正常，1警告，2错误）
                        IN      P_org_id            公司ID
                        IN      P_PERIOD            期间
   *    UPDATE HISTORY
   *    VERSION    DATE         NAME            DESCRIPTION
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2019-08-15   IS_CHENMANQIONG CREATION
   ===============================================================*/
   PROCEDURE MAIN(ERRBUF   OUT VARCHAR2,
                  RETCODE  OUT VARCHAR2,
                  P_ORG_ID IN NUMBER,
                  --P_PERIOD        IN VARCHAR2,
                  P_START_DATE    IN VARCHAR2,
                  P_END_DATE      IN VARCHAR2,
                  P_CUSTOMER_NAME IN VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'MAIN';
      L_MODULE   CONSTANT VARCHAR2(100) := G_PKG_NAME || '.' || L_API_NAME;
   
      --调试时使用
      L_UNEXPLOG CONSTANT BOOLEAN := (FND_LOG.LEVEL_UNEXPECTED >= G_LOG_LEVEL) AND
                                     FND_LOG.TEST(FND_LOG.LEVEL_UNEXPECTED, L_MODULE);
      L_ERRORLOG CONSTANT BOOLEAN := L_UNEXPLOG AND (FND_LOG.LEVEL_ERROR >= G_LOG_LEVEL);
      L_EVENTLOG CONSTANT BOOLEAN := L_ERRORLOG AND (FND_LOG.LEVEL_EVENT >= G_LOG_LEVEL);
      L_PROCLOG  CONSTANT BOOLEAN := L_EVENTLOG AND (FND_LOG.LEVEL_PROCEDURE >= G_LOG_LEVEL);
      L_STMTLOG  CONSTANT BOOLEAN := L_PROCLOG AND (FND_LOG.LEVEL_STATEMENT >= G_LOG_LEVEL);
   
      L_API_VERSION CONSTANT NUMBER := 1.0;
   
      L_RETURN_STATUS VARCHAR2(30);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(4000);
      L_PRG_NAME      VARCHAR2(30);
   
      X_RUNNING VARCHAR2(1);
   
      PROGRAM_EXCEPTION EXCEPTION;
      ALREADY_RUNNING   EXCEPTION;
      --调试断点
      L_STMT_NUM NUMBER := 0;
   
      --L_ORG_ID   NUMBER;
   BEGIN
      -- Standard start of API savepoint
      SAVEPOINT MATCH_REVENUECOGS_PVT;
   
      L_STMT_NUM := 0;
   
      -- concurrent header log（输出请求参数详细信息）
      CUX_CONC_UTL.LOG_HEADER;
      -- conc body
   
      -- Standard call to check for call compatibility
      IF NOT FND_API.COMPATIBLE_API_CALL(L_API_VERSION, L_API_VERSION, L_API_NAME, G_PKG_NAME) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
   
      -- Initialize message list if p_init_msg_list is set to TRUE
      FND_MSG_PUB.INITIALIZE;
   
      -- Initialize API return status to success
      RETCODE := 0;
      ERRBUF  := NULL;
   
      -- API Body
   
      -- convert parameter data type, such as varchar2 to date
      -- l_date := fnd_conc_date.string_to_date(p_parameter1);  
   
      -- call process request api
      PROCESS_REQUEST(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS, --方法返回的状态值
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA,
                      --上面参数固定，下面为请求的具体参数
                      --P_ORG_ID => L_ORG_ID,
                      P_ORG_ID => P_ORG_ID,
                      --P_PERIOD        => P_PERIOD,
                      P_START_DATE    => P_START_DATE,
                      P_END_DATE      => P_END_DATE,
                      P_CUSTOMER_NAME => P_CUSTOMER_NAME);
   
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      -- conc end body
      -- concurrent footer log
      CUX_CONC_UTL.LOG_FOOTER;
   
   EXCEPTION
      WHEN ALREADY_RUNNING THEN
         FND_FILE.PUT_LINE(FND_FILE.LOG, L_MSG_DATA);
         RETCODE := '1';
         /* X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         
         CONC_STATUS := FND_CONCURRENT.SET_COMPLETION_STATUS('ERROR',
                                                             L_MODULE || ' failed to complete.');*/
      
         PRINT_MESSAGESTACK;
         ERRBUF := L_MSG_DATA;
      WHEN PROGRAM_EXCEPTION THEN
         RETCODE := '1';
      
         FND_MESSAGE.SET_NAME('BOM', 'PLSQL_ERROR');
         FND_MESSAGE.SET_TOKEN('PACKAGE', G_PKG_NAME);
         FND_MESSAGE.SET_TOKEN('PROCEDURE', L_API_NAME);
         FND_MESSAGE.SET_TOKEN('STATEMENT', TO_CHAR(L_STMT_NUM));
      
         IF FND_MSG_PUB.CHECK_MSG_LEVEL(FND_MSG_PUB.G_MSG_LVL_ERROR) THEN
            FND_MSG_PUB.ADD;
         END IF;
      
         IF L_ERRORLOG THEN
            FND_LOG.MESSAGE(FND_LOG.LEVEL_ERROR, L_MODULE || '.' || L_STMT_NUM, TRUE);
         END IF;
      
         /*  CONC_STATUS := FND_CONCURRENT.SET_COMPLETION_STATUS('ERROR',
         L_MODULE || ' failed to complete.');*/
      
         DECLARE
            L_CNT  NUMBER;
            L_DATA VARCHAR2(2000);
         BEGIN
            FND_MSG_PUB.COUNT_AND_GET(P_ENCODED => 'T', P_COUNT => L_CNT, P_DATA => L_DATA);
         
            FND_FILE.PUT_LINE(FND_FILE.LOG,
                              'PROGRAM_EXCEPTION IN' || L_MODULE || 'at (' || L_STMT_NUM || '): ' ||
                              SUBSTRB(L_DATA, 1, 400));
         END;
      
         PRINT_MESSAGESTACK;
      WHEN FND_API.G_EXC_ERROR THEN
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST; --查看日志
         END IF;
      
         RETCODE := '1';
      
         --查看输出
         FND_MSG_PUB.COUNT_AND_GET(P_ENCODED => FND_API.G_FALSE,
                                   P_COUNT   => L_MSG_COUNT,
                                   P_DATA    => L_MSG_DATA);
      
         IF L_MSG_COUNT > 1 THEN
            L_MSG_DATA := FND_MSG_PUB.GET_DETAIL(P_MSG_INDEX => FND_MSG_PUB.G_FIRST,
                                                 P_ENCODED   => FND_API.G_FALSE);
         END IF;
      
         ERRBUF := L_MSG_DATA;
      
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST;
         END IF;
         RETCODE := '2';
         FND_MSG_PUB.COUNT_AND_GET(P_ENCODED => FND_API.G_FALSE,
                                   P_COUNT   => L_MSG_COUNT,
                                   P_DATA    => L_MSG_DATA);
         IF L_MSG_COUNT > 1 THEN
            L_MSG_DATA := FND_MSG_PUB.GET_DETAIL(P_MSG_INDEX => FND_MSG_PUB.G_FIRST,
                                                 P_ENCODED   => FND_API.G_FALSE);
         END IF;
         ERRBUF := L_MSG_DATA;
      WHEN OTHERS THEN
         FND_MSG_PUB.ADD_EXC_MSG(P_PKG_NAME       => G_PKG_NAME,
                                 P_PROCEDURE_NAME => 'MAIN',
                                 P_ERROR_TEXT     => SUBSTRB(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                                                             SQLERRM,
                                                             1,
                                                             240));
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST;
         END IF;
         RETCODE := '2';
         ERRBUF  := SQLERRM;
   END MAIN;

END CUX_AR_INVOICE_PKG;
/
