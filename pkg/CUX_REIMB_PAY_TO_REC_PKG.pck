
  CREATE OR REPLACE PACKAGE "APPS"."CUX_REIMB_PAY_TO_REC_PKG" IS

  /**************************************************************************
  REM Copyright (c) 2018 ALPHA Corporation China.
  REM                All rights reserved.
  REM ***********************************************************************
  REM File name                : CUX_REIMB_PAY_TO_REC_PKG
  REM Doc Ref(s)               :
  REM Project                  :
  REM Description              : 抵充货款报销单生成收款单
  REM
  REM Change History Information
  REM --------------------------
  REM Version  Date         Author           Change Reference / Description
  REM -------  -----------  ---------------  ------------------------------------
  REM 1.0      2018-07-20   IS_CHENMANQIONG   First Version
  REM 1.1      2026-06-16   echizen_hua       ATTRIBUTE4 按客户编码匹配客户信息
  REM
  REM **************************************************************************/

  /* ===============================================================
  *    PROGRAM NAME:   MAIN
  *    AUTHOR      :   IS_CHENMANQIONG
  *    DATE        :   2018-07-20
  *    PURPOSE     :   抵充货款报销单生成收款单
  *    PARAMETER   :
                       OUT     ERRBUF              错误信息
  *                    OUT     RETCODE             返回标识（0正常，1警告，2错误）
                       IN      P_COM               公司编码
                       IN      P_PERIOD            期间
  *    UPDATE HISTORY
  *    VERSION    DATE         NAME            DESCRIPTION
  *    --------  ----------  ---------------  --------------------
  *     V1.0     2018-07-20   IS_CHENMANQIONG CREATION
  ===============================================================*/

  PROCEDURE MAIN(ERRBUF   OUT VARCHAR2,
                 RETCODE  OUT VARCHAR2,
                 P_COM    IN VARCHAR2,
                 P_PERIOD IN VARCHAR2);

END CUX_REIMB_PAY_TO_REC_PKG;
/

  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_REIMB_PAY_TO_REC_PKG" IS
  /**************************************************************************
  REM Copyright (c) 2018 ALPHA Corporation China.
  REM                All rights reserved.
  REM ***********************************************************************
  REM File name                : CUX_REIMB_PAYMENT_TO_RECEIPT_PKG
  REM Doc Ref(s)               :
  REM Project                  :
  REM Description              : 抵充货款报销单生成收款单
  REM
  REM Change History Information
  REM --------------------------
  REM Version  Date         Author           Change Reference / Description
  REM -------  -----------  ---------------  ------------------------------------
  REM 1.0      2018-07-20   IS_CHENMANQIONG   First Version
  REM 1.1      2026-06-16   echizen_hua       ATTRIBUTE4 按客户编码匹配客户信息
  REM
  REM **************************************************************************/
  G_PKG_NAME  CONSTANT VARCHAR2(30) := 'CUX_REIMB_PAY_TO_REC_PKG';
  G_MRP_DEBUG CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('MRP_DEBUG'),
                                          'N'); --MRP：调试模型
  G_DEBUG     CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'),
                                          'N'); --FND：启用调试日志
  G_LOG_LEVEL CONSTANT NUMBER := FND_LOG.G_CURRENT_RUNTIME_LEVEL;

  G_USER_ID    NUMBER := FND_GLOBAL.USER_ID;
  G_RESP_ID    NUMBER := FND_PROFILE.VALUE('RESP_ID');
  G_APPL_ID    NUMBER := FND_PROFILE.VALUE('RESP_APPL_ID');
  G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;

  G_LOGIN_ID   NUMBER := FND_GLOBAL.LOGIN_ID;
  L_PGM_APP_ID NUMBER := FND_GLOBAL.PROG_APPL_ID;
  L_PGM_ID     NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;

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
      FOR I IN 1 .. L_MSG_COUNT LOOP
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
        FROM FND_CONCURRENT_REQUESTS FCR, FND_CONCURRENT_PROGRAMS_VL FCP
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
        FROM FND_CONCURRENT_REQUESTS FCR, FND_CONCURRENT_PROGRAMS_VL FCP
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
      X_OUT_MSG := 'EXCEPTION PROGRAM DOES NOT EXIST FOR PRG_NAME :' ||
                   P_PRG_NAME || ' AND APP_ID :' || P_APP_ID;
      DEBUG(X_OUT_MSG);
    WHEN OTHERS THEN
      X_STATUS  := 'U';
      X_OUT_MSG := 'EXCEPTION OTHERS:' || SQLERRM;
      DEBUG(X_OUT_MSG);
  END CHECK_PROGRAM_RUNNING;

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
                            P_COM           IN VARCHAR2,
                            P_PERIOD        IN VARCHAR2) IS
    L_API_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST';

    CURSOR CUR_DATA IS
      SELECT *
        FROM CUX_REIMB_INVOICE_H CRI
       WHERE CRI.ORG_ID = NVL(P_COM, CRI.ORG_ID)
         AND TO_CHAR(CRI.GL_DATE, 'YYYY-MM') =
             NVL(P_PERIOD, TO_CHAR(CRI.GL_DATE, 'YYYY-MM'))
         AND (CRI.ATTRIBUTE13 IS NULL OR CRI.ATTRIBUTE13 <> 'S')
         AND CRI.ATTRIBUTE10 = 'DEDPAY'
         --modify by is_chenmanqiong 20180822 ERP-5082 start
         --AND CRI.ATTRIBUTE3 IS NOT NULL
         AND CRI.ATTRIBUTE4 IS NOT NULL;
         --AND CRI.ATTRIBUTE5 IS NOT NULL
         --AND CRI.ATTRIBUTE6 IS NOT NULL;
         --modify by is_chenmanqiong 20180822 ERP-5082 end

    TYPE TBL_DATA IS TABLE OF CUR_DATA%ROWTYPE INDEX BY PLS_INTEGER;

    T_DATA TBL_DATA;

    L_RECEIPT_METHODS_NAME VARCHAR2(30) := '_虚拟_应收应付对冲';
    L_RECEIPT_METHODS_ID   NUMBER;
    L_CR_ID                NUMBER;
    --收款信息的弹性域
    L_ATTRIBUTE_REC AR_RECEIPT_API_PUB.ATTRIBUTE_REC_TYPE;

    L_REMITTANCE_BANK_ACCOUNT_ID NUMBER;
    L_MSG_DATA                   VARCHAR2(32000);
    L_CASH_RECEIPT_ID            NUMBER;
    L_SITE_USE_ID                NUMBER;
    L_ORG_ID                     NUMBER;
    L_customer_number                AR_CUSTOMERS.customer_number%TYPE; --add by is_chenmanqiong 20180822 ERP-5082
  BEGIN
    --初始化处理方法返回状态
    X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;

    --收款信息的弹性域
    L_ATTRIBUTE_REC.ATTRIBUTE1 := '0'; --现金流量
    L_ATTRIBUTE_REC.ATTRIBUTE2 := '1002'; --事业部

    --根据账套找到公司id
    IF P_COM IS NOT NULL THEN
      BEGIN
        SELECT HOU.ORGANIZATION_ID
          INTO L_ORG_ID
          FROM HR_OPERATING_UNITS HOU
         WHERE HOU.SHORT_CODE = P_COM;
      EXCEPTION
        WHEN OTHERS THEN
          X_RETURN_STATUS := 'U';
          X_MSG_COUNT     := 1;
          X_MSG_DATA      := P_COM || '公司找不到';
          LOG_MSG(L_MSG_DATA);
          RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END;
    END IF;

    --收款方法名称
    L_RECEIPT_METHODS_NAME := P_COM || L_RECEIPT_METHODS_NAME;

    --获取收款方法的id
    BEGIN
      SELECT RMA.RECEIPT_METHOD_ID
        INTO L_RECEIPT_METHODS_ID
        FROM AR_RECEIPT_METHODS RMA
       WHERE RMA.NAME = L_RECEIPT_METHODS_NAME;
    EXCEPTION
      WHEN OTHERS THEN
        X_RETURN_STATUS := 'E';
        X_MSG_COUNT     := 1;
        X_MSG_DATA      := '收款方法:' || L_RECEIPT_METHODS_NAME || ' 没有找到';
        LOG_MSG(X_MSG_DATA);
        RAISE FND_API.G_EXC_ERROR;
    END;

    --打开游标，获取游标数据到变量中
    OPEN CUR_DATA;
    FETCH CUR_DATA BULK COLLECT
      INTO T_DATA;

    --对数据进行处理
    FOR IDX IN 1 .. T_DATA.COUNT LOOP

      --获取收款银行账户的id
      BEGIN
        SELECT ARMA.REMIT_BANK_ACCT_USE_ID
          INTO L_REMITTANCE_BANK_ACCOUNT_ID
          FROM AR_RECEIPT_METHOD_ACCOUNTS_ALL ARMA,
               CE_BANK_ACCT_USES_ALL          CBAU,
               CE_BANK_ACCOUNTS               CBA
         WHERE ARMA.REMIT_BANK_ACCT_USE_ID = CBAU.BANK_ACCT_USE_ID
           AND CBAU.BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
           AND CBA.CURRENCY_CODE = T_DATA(IDX).ENTERED_CURRENCY_CODE
           AND ARMA.RECEIPT_METHOD_ID = L_RECEIPT_METHODS_ID;
      EXCEPTION
        WHEN OTHERS THEN
          X_RETURN_STATUS := 'E';
          X_MSG_COUNT     := 1;
          X_MSG_DATA      := '收款方法为:' || L_RECEIPT_METHODS_NAME || ',且币种为:' || T_DATA(IDX).ENTERED_CURRENCY_CODE || '的收款银行账户没有找到';
          LOG_MSG(X_MSG_DATA);
      END;

      --add by is_chenmanqiong 20180822 ERP-5082 start
      --1. 获取客户编码，ATTRIBUTE4 当前传入 CUSTOMER_NUMBER
      BEGIN
        SELECT AC.CUSTOMER_NUMBER
          INTO L_CUSTOMER_NUMBER
          FROM AR_CUSTOMERS AC
         WHERE AC.CUSTOMER_NUMBER = T_DATA(IDX).ATTRIBUTE4;
      EXCEPTION
        WHEN OTHERS THEN
          X_RETURN_STATUS := 'E';
          X_MSG_COUNT     := 1;
          X_MSG_DATA      := '客户编码为:' || T_DATA(IDX).ATTRIBUTE4 || ' 找不到客户';
          LOG_MSG(X_MSG_DATA);
      END;
      --add by is_chenmanqiong 20180822 ERP-5082 end

      --客户地点
      BEGIN
            SELECT max(SITE_USES.SITE_USE_ID)
              INTO L_SITE_USE_ID
              FROM HZ_CUST_ACCOUNTS       CUST_ACCT,
                   HZ_PARTIES             PARTY,
                   HZ_CUST_ACCT_SITES_ALL ACCT_SITE,
                   HZ_PARTY_SITES         PARTY_SITE,
                   HZ_LOCATIONS           LOC,
                   HZ_CUST_SITE_USES_ALL  SITE_USES
             WHERE CUST_ACCT.PARTY_ID = PARTY.PARTY_ID
               AND ACCT_SITE.CUST_ACCT_SITE_ID = SITE_USES.CUST_ACCT_SITE_ID
               AND ACCT_SITE.PARTY_SITE_ID = PARTY_SITE.PARTY_SITE_ID
               AND LOC.LOCATION_ID = PARTY_SITE.LOCATION_ID
               AND SITE_USES.SITE_USE_CODE = 'BILL_TO' -- BILL_TO
               AND CUST_ACCT.ACCOUNT_NUMBER = L_CUSTOMER_NUMBER ----modify by is_chenmanqiong 20180822 ERP-5082
               AND ACCT_SITE.CUST_ACCOUNT_ID = CUST_ACCT.CUST_ACCOUNT_ID
               AND SITE_USES.ORG_ID = L_ORG_ID;
      EXCEPTION
        WHEN OTHERS THEN
          X_RETURN_STATUS := 'E';
          X_MSG_COUNT     := 1;
          --modify by is_chenmanqiong 20180822 ERP-5082 start
          --X_MSG_DATA      := '客户:' || T_DATA(IDX).ATTRIBUTE6 || ' 客户编码为:' ||  T_DATA(IDX).ATTRIBUTE3 || '没有维护收单地点';
          X_MSG_DATA      := ' 客户编码为:' ||  L_CUSTOMER_NUMBER || '没有维护收单地点';
          --modify by is_chenmanqiong 20180822 ERP-5082 end
          LOG_MSG(X_MSG_DATA);
      END;


      --传入数据，调用API,创建收款
      AR_RECEIPT_API_PUB.CREATE_CASH(P_API_VERSION                => 1.0,
                                     P_INIT_MSG_LIST              => FND_API.G_TRUE,
                                     P_RECEIPT_METHOD_ID          => L_RECEIPT_METHODS_ID,
                                     P_REMITTANCE_BANK_ACCOUNT_ID => L_REMITTANCE_BANK_ACCOUNT_ID,
                                     P_RECEIPT_NUMBER             => T_DATA(IDX)
                                                                     .INVOICE_NUM,
                                     P_CURRENCY_CODE              => T_DATA(IDX)
                                                                     .ENTERED_CURRENCY_CODE,
                                     P_AMOUNT                     => T_DATA(IDX)
                                                                     .ENTERED_AMOUNT,
                                     P_RECEIPT_DATE               => T_DATA(IDX)
                                                                     .INVOICE_DATE,

                                     P_GL_DATE => T_DATA(IDX).GL_DATE,

                                     P_CUSTOMER_NUMBER      => L_CUSTOMER_NUMBER, ----modify by is_chenmanqiong 20180822 ERP-5082
                                     P_CUSTOMER_SITE_USE_ID => L_SITE_USE_ID,
                                     X_RETURN_STATUS        => X_RETURN_STATUS,
                                     X_MSG_COUNT            => X_MSG_COUNT,
                                     X_MSG_DATA             => X_MSG_DATA,
                                     P_ATTRIBUTE_REC        => L_ATTRIBUTE_REC,
                                     P_CR_ID                => L_CASH_RECEIPT_ID,
                                     p_comments             => T_DATA(IDX).DESCRIPTION);

      --输出【调用API的结果+信息】到日志中
      LOG_MSG('INVOICE_INTERFACE_ID = ' || T_DATA(IDX)
              .INVOICE_INTERFACE_ID);
      LOG_MSG('Status ' || X_RETURN_STATUS);

      IF X_RETURN_STATUS = 'S' THEN

        LOG_MSG('收款创建成功，收款编号为：' || T_DATA(IDX).INVOICE_NUM);
        LOG_MSG('Cash Receipt id ' || L_CASH_RECEIPT_ID);
      ELSE

        LOG_MSG('收款创建失败，收款编号为：' || T_DATA(IDX).INVOICE_NUM);
        --输出错误信息
        PRINT_MESSAGESTACK;

      END IF;

      LOG_MSG(' ');

      --将调用创建收款API的返回状态、返回信息+当前请求id 这3个值回写到CUX_REIMB_INVOICE_H接口表中
      UPDATE CUX_REIMB_INVOICE_H RIH
         SET RIH.ATTRIBUTE13       = X_RETURN_STATUS,
             RIH.ATTRIBUTE14       = X_MSG_DATA,
             RIH.ATTRIBUTE15       = G_REQUEST_ID,
             RIH.LAST_UPDATE_DATE  = SYSDATE,
             RIH.LAST_UPDATED_BY   = G_USER_ID,
             RIH.LAST_UPDATE_LOGIN = G_LOGIN_ID
       WHERE RIH.INVOICE_INTERFACE_ID = T_DATA(IDX).INVOICE_INTERFACE_ID
         AND RIH.ORG_ID = T_DATA(IDX).ORG_ID;

    END LOOP;

    --关闭游标
    CLOSE CUR_DATA;

    --提交
    COMMIT;
  EXCEPTION
    WHEN FND_API.G_EXC_ERROR THEN
      ROLLBACK;
      FND_FILE.PUT_LINE(FND_FILE.LOG,
                        'format_error_backtrace:' ||
                        DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
      X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                   P_API_NAME       => L_API_NAME,
                                                   P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                   P_SAVEPOINT_NAME => NULL,
                                                   X_MSG_COUNT      => X_MSG_COUNT,
                                                   X_MSG_DATA       => X_MSG_DATA);
    WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
      ROLLBACK;
      FND_FILE.PUT_LINE(FND_FILE.LOG,
                        'format_error_backtrace:' ||
                        DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
      X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                   P_API_NAME       => L_API_NAME,
                                                   P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                   P_SAVEPOINT_NAME => NULL,
                                                   X_MSG_COUNT      => X_MSG_COUNT,
                                                   X_MSG_DATA       => X_MSG_DATA);
    WHEN OTHERS THEN
      ROLLBACK;
      FND_FILE.PUT_LINE(FND_FILE.LOG,
                        'format_error_backtrace:' ||
                        DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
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
  *    DATE        :   2018-07-20
  *    PURPOSE     :   抵充货款报销单生成收款单
  *    PARAMETER   :
                       OUT     ERRBUF              错误信息
  *                    OUT     RETCODE             返回标识（0正常，1警告，2错误）
                       IN      P_COM               公司编码
                       IN      P_PERIOD            期间
  *    UPDATE HISTORY
  *    VERSION    DATE         NAME            DESCRIPTION
  *    --------  ----------  ---------------  --------------------
  *     V1.0     2018-07-20   IS_CHENMANQIONG CREATION
  ===============================================================*/
  PROCEDURE MAIN(ERRBUF   OUT VARCHAR2,
                 RETCODE  OUT VARCHAR2,
                 P_COM    IN VARCHAR2,
                 P_PERIOD IN VARCHAR2) IS
    L_API_NAME CONSTANT VARCHAR2(30) := 'MAIN';
    L_MODULE   CONSTANT VARCHAR2(100) := G_PKG_NAME || '.' || L_API_NAME;

    L_UNEXPLOG CONSTANT BOOLEAN := (FND_LOG.LEVEL_UNEXPECTED >= G_LOG_LEVEL) AND
                                   FND_LOG.TEST(FND_LOG.LEVEL_UNEXPECTED,
                                                L_MODULE);
    L_ERRORLOG CONSTANT BOOLEAN := L_UNEXPLOG AND
                                   (FND_LOG.LEVEL_ERROR >= G_LOG_LEVEL);
    L_EVENTLOG CONSTANT BOOLEAN := L_ERRORLOG AND
                                   (FND_LOG.LEVEL_EVENT >= G_LOG_LEVEL);
    L_PROCLOG  CONSTANT BOOLEAN := L_EVENTLOG AND
                                   (FND_LOG.LEVEL_PROCEDURE >= G_LOG_LEVEL);
    L_STMTLOG  CONSTANT BOOLEAN := L_PROCLOG AND
                                   (FND_LOG.LEVEL_STATEMENT >= G_LOG_LEVEL);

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
  BEGIN
    -- Standard start of API savepoint
    SAVEPOINT MATCH_REVENUECOGS_PVT;

    L_STMT_NUM := 0;

    -- concurrent header log（输出请求参数详细信息）
    CUX_CONC_UTL.LOG_HEADER;
    -- conc body

    -- Standard call to check for call compatibility
    IF NOT FND_API.COMPATIBLE_API_CALL(L_API_VERSION,
                                       L_API_VERSION,
                                       L_API_NAME,
                                       G_PKG_NAME) THEN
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
                    P_COM    => P_COM,
                    P_PERIOD => P_PERIOD);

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
        FND_LOG.MESSAGE(FND_LOG.LEVEL_ERROR,
                        L_MODULE || '.' || L_STMT_NUM,
                        TRUE);
      END IF;

      /*  CONC_STATUS := FND_CONCURRENT.SET_COMPLETION_STATUS('ERROR',
      L_MODULE || ' failed to complete.');*/

      DECLARE
        L_CNT  NUMBER;
        L_DATA VARCHAR2(2000);
      BEGIN
        FND_MSG_PUB.COUNT_AND_GET(P_ENCODED => 'T',
                                  P_COUNT   => L_CNT,
                                  P_DATA    => L_DATA);

        FND_FILE.PUT_LINE(FND_FILE.LOG,
                          'PROGRAM_EXCEPTION IN' || L_MODULE || 'at (' ||
                          L_STMT_NUM || '): ' || SUBSTRB(L_DATA, 1, 400));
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

END CUX_REIMB_PAY_TO_REC_PKG;
/
