CREATE OR REPLACE PACKAGE "APPS"."CUX_AP_INVOICE_BW_PKG" IS
  /**************************************************************************
  REM Copyright (c) 2017 ALPHA Corporation China.
  REM                All rights reserved.
  REM ***********************************************************************
  REM File name                : cux_ap_invoice_bw_pkg
  REM Doc Ref(s)               :
  REM Project                  :
  REM Description              :
  REM
  REM Change History Information
  REM --------------------------
  REM Version  Date         Author           Change Reference / Description
  REM -------  -----------  ---------------  ------------------------------------
  REM 1.0      2019-09-29   IS_CHENMANQIONG              First Version
  REM
  REM **************************************************************************/

  PROCEDURE CHECK_BW_INVOICE(X_RETURN_STATUS        OUT VARCHAR2,
                             X_RETURN_MSG           OUT VARCHAR2,
                             P_INVOICE_INTERFACE_ID IN NUMBER);

  PROCEDURE UPDATE_BW_INVOICE(X_RETURN_STATUS        OUT VARCHAR2,
                              X_RETURN_MSG           OUT VARCHAR2,
                              P_INVOICE_INTERFACE_ID IN NUMBER,
                              P_INVOICE_ID           IN NUMBER);

  PROCEDURE UPDATE_CUX_AP_INVOICE_MAPPING(P_TEMPLATE_ID     IN NUMBER,
                                          P_PROCESS_STATUS  IN VARCHAR2,
                                          P_PROCESS_MESSAGE IN VARCHAR2,
                                          P_TASKNO          IN VARCHAR2,
                                          P_DEDUCTIBLEDATE  IN VARCHAR2,
                                          P_MODULE          IN VARCHAR2,
                                          P_RESULTCODE      IN VARCHAR2);

  PROCEDURE PROCESS_ERROR(P_MSG         OUT VARCHAR2,
                          P_COUNT       OUT VARCHAR,
                          P_TEMPLATE_ID IN VARCHAR2);

  PROCEDURE SYN_APPROVE_RESULT(ERRBUF           OUT VARCHAR2,
                               RETCODE          OUT VARCHAR2,
                               P_ORG_ID         IN VARCHAR2,
                               P_PERIOD         IN VARCHAR2,
                               P_INVOICE_NUMBER IN VARCHAR2);

  /* ===============================================================
  *    Program Name:   MAIN
  *    Author      :
  *    Date        :   2016-01-25
  *    Purpose     :   获取客户资料
  *    PARAMETER   :   data                           返回数据
                       P_PAGE                         页码
                       P_PAGE_CNT                     页显示行数
                       P_PRE_UPDATE_DATE              最后更新时间
  *    Update History
  *    Version    Date         Name            Description
  *    --------  ----------  ---------------  --------------------
  *     V1.0     2019-09-29   IS_CHENMANQIONG           Creation
    ===============================================================*/

  PROCEDURE MAIN(ERRBUF           OUT VARCHAR2,
                 RETCODE          OUT VARCHAR2,
                 P_ORG_ID         IN NUMBER,
                 P_PERIOD         IN VARCHAR2,
                 P_INVOICE_NUMBER IN VARCHAR2);

  PROCEDURE SUBMIT_URL_REQUEST(X_RETURN_STATUS OUT VARCHAR2,
                               X_RETURN_MSG    OUT VARCHAR2,
                               P_URL           IN VARCHAR2);

END CUX_AP_INVOICE_BW_PKG;
/

  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AP_INVOICE_BW_PKG" IS
  /**************************************************************************
  REM Copyright (c) 2017 ALPHA Corporation China.
  REM                All rights reserved.
  REM ***********************************************************************
  REM File name                : cux_ap_invoice_bw_pkg
  REM Doc Ref(s)               :
  REM Project                  :
  REM Description              :
  REM
  REM Change History Information
  REM --------------------------
  REM Version  Date         Author           Change Reference / Description
  REM -------  -----------  ---------------  ------------------------------------
  REM 1.0      2019-09-29   IS_CHENMANQIONG              First Version
  REM
  REM **************************************************************************/
  G_PKG_NAME  CONSTANT VARCHAR2(30) := 'cux_ap_invoice_bw_pkg';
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

  PROCEDURE UPDATE_CUX_AP_INVOICE_MAPPING(P_TEMPLATE_ID     IN NUMBER,
                                          P_PROCESS_STATUS  IN VARCHAR2,
                                          P_PROCESS_MESSAGE IN VARCHAR2,
                                          P_TASKNO          IN VARCHAR2,
                                          P_DEDUCTIBLEDATE  IN VARCHAR2,
                                          P_MODULE          IN VARCHAR2,
                                          P_RESULTCODE      IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    L_ERROR_MSG VARCHAR2(3000);
  BEGIN

    IF P_MODULE = 'P' THEN
      UPDATE CUX_AP_INVOICE_MAPPING T
         SET T.PROCESS_STATUS  = P_PROCESS_STATUS,
             T.ATTRIBUTE14     = P_TASKNO,
             T.ATTRIBUTE13     = P_DEDUCTIBLEDATE,
             T.PROCESS_DATE    = SYSDATE,
             T.STATUS_CODE     = DECODE(P_PROCESS_STATUS, 'E', 'PE', NULL),
             T.PROCESS_MESSAGE = P_PROCESS_MESSAGE
       WHERE 1 = 1
         AND T.TEMPLATE_ID = P_TEMPLATE_ID;

    ELSIF P_MODULE = 'S' THEN
      UPDATE CUX_AP_INVOICE_MAPPING T
         SET T.PROCESS_STATUS  = P_PROCESS_STATUS,
             T.PROCESS_DATE    = SYSDATE,
             T.PROCESS_MESSAGE = P_PROCESS_MESSAGE,

             T.APPROVE_DATE   = P_DEDUCTIBLEDATE,
             T.APPROVE_STATUS = DECODE(P_PROCESS_STATUS, 'S', '已认证'),
             T.STATUS_CODE    = DECODE(P_PROCESS_STATUS, 'E', 'SE', NULL),
             T.ATTRIBUTE13    = P_RESULTCODE
       WHERE 1 = 1
         AND T.TEMPLATE_ID = P_TEMPLATE_ID;
    END IF;

    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      L_ERROR_MSG := SUBSTR('调用存储过程回写失败:' || SQLERRM, 0, 2000);

      UPDATE CUX_AP_INVOICE_MAPPING T
         SET T.PROCESS_STATUS  = 'E',
             T.PROCESS_DATE    = SYSDATE,
             T.PROCESS_MESSAGE = L_ERROR_MSG
       WHERE 1 = 1
         AND T.TEMPLATE_ID = P_TEMPLATE_ID;

      COMMIT;
  END;

  /*===============================================================
    Program Name:   CHECK_BW_INVOICE
    Author      :   echizen_hua
    Created     :   2026-08-03
    Purpose     :   校验报销发票对应的底账库映射数据
    Parameters  :
                 out X_RETURN_STATUS        -- 返回状态
                 out X_RETURN_MSG           -- 返回消息
                 in  P_INVOICE_INTERFACE_ID -- 发票接口主键
    Return      :   无
    Description :   税票类型同时兼容值集 MEANING/DESCRIPTION，并允许按
                    ATTRIBUTE2+OU 作为底账映射兜底匹配口径。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------  --------------------
    V1.0      2019-09-29   IS_CHENMANQIONG  Creation
    V1.1      2026-08-03   echizen_hua       按 ATTRIBUTE2+OU 放开底账映射校验
  ===============================================================*/
  PROCEDURE CHECK_BW_INVOICE(X_RETURN_STATUS        OUT VARCHAR2,
                             X_RETURN_MSG           OUT VARCHAR2,
                             P_INVOICE_INTERFACE_ID IN NUMBER) IS
    L_COUNT        NUMBER := 0;
    L_FIRST_CHAR   VARCHAR2(2);
    L_OCR_COUNT    NUMBER := 0;
    L_MANUAL_COUNT NUMBER := 0;
    X_RETURN_MSG1  VARCHAR2(250);

    --手工专票:其它普通报销单,但该报销单行的报销类型是 增值税
    CURSOR CUR_DATA IS
      SELECT HOU.ORGANIZATION_ID, RIL.*
        FROM HR_OPERATING_UNITS HOU, CUX_REIMB_INVOICE_L RIL
       WHERE 1 = 1
         AND HOU.SHORT_CODE = RIL.SEGMENT1
         AND NVL(RIL.ATTRIBUTE6, 'N') = 'Y'
         AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

    --获取底账库不存在具体报错单据 add by qiugantao@20191113
    CURSOR EXC_DATA IS
      SELECT RIL.ATTRIBUTE2 INVOICE_NUMBER,RIL.ATTRIBUTE3 INVOICE_CODE
          FROM FND_LOOKUP_VALUES_VL FLV,
               HR_OPERATING_UNITS   HOU,
               CUX_REIMB_INVOICE_L  RIL
         WHERE 1 = 1
               AND NOT EXISTS
             (SELECT 1
                      FROM CUX_AP_INVOICE_MAPPING AIM
                     WHERE AIM.ORG_ID = HOU.ORGANIZATION_ID
                       AND AIM.INVOICE_NUMBER = RIL.ATTRIBUTE2)
           AND HOU.SHORT_CODE = RIL.SEGMENT1
           AND FLV.LOOKUP_TYPE = 'CUX_BW_INVOICE_TYPE'
           AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
           AND TRUNC(SYSDATE) BETWEEN
               NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE)) AND
               NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
           AND (RIL.ATTRIBUTE4 = FLV.MEANING OR
                RIL.ATTRIBUTE4 = FLV.DESCRIPTION)
           AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

  BEGIN
    --初始化
    X_RETURN_STATUS := 'S';
    X_RETURN_MSG    := NULL;
    X_RETURN_MSG1   := NULL;

    --获取报销单号第一个字母
    SELECT SUBSTR(CIH.INVOICE_NUM, 1, 1)
      INTO L_FIRST_CHAR
      FROM CUX_REIMB_INVOICE_H CIH
     WHERE 1 = 1
       AND CIH.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

    IF L_FIRST_CHAR = 'B' THEN
      --如果是正常的报销单，校验税行是增值税的
      --mod by is_chenmanqiong 20191112 tb WT-9975 start
      SELECT COUNT(1)
        INTO L_OCR_COUNT
        FROM FND_LOOKUP_VALUES_VL FLV, CUX_REIMB_INVOICE_L RIL
       WHERE 1 = 1
         AND FLV.LOOKUP_TYPE = 'CUX_BW_INVOICE_TYPE'
         AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
         AND TRUNC(SYSDATE) BETWEEN
             NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE)) AND
             NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
         AND (RIL.ATTRIBUTE4 = FLV.MEANING OR
              RIL.ATTRIBUTE4 = FLV.DESCRIPTION)
         AND FLV.MEANING != '10'
         AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;
      --mod by is_chenmanqiong 20191112 tb WT-9975 end

      IF L_OCR_COUNT > 0 THEN
        --OCR扫描
        SELECT COUNT(1)
          INTO L_COUNT
          FROM FND_LOOKUP_VALUES_VL FLV,
               HR_OPERATING_UNITS   HOU,
               CUX_REIMB_INVOICE_L  RIL
         WHERE 1 = 1
           AND NOT EXISTS
         (SELECT 1
                  FROM CUX_AP_INVOICE_MAPPING AIM
                 WHERE AIM.ORG_ID = HOU.ORGANIZATION_ID
                   AND AIM.INVOICE_NUMBER = RIL.ATTRIBUTE2)
           AND HOU.SHORT_CODE = RIL.SEGMENT1
           AND FLV.LOOKUP_TYPE = 'CUX_BW_INVOICE_TYPE'
           AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
           AND FLV.MEANING NOT IN ('10','31')                         --add by czr 不校验普通发票20211112 电子发票(增值税专用发票)20221208
           AND TRUNC(SYSDATE) BETWEEN
               NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE)) AND
               NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
           AND (RIL.ATTRIBUTE4 = FLV.MEANING OR
                RIL.ATTRIBUTE4 = FLV.DESCRIPTION)
           AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

        IF L_COUNT > 0 THEN
          FOR EXC_D IN EXC_DATA LOOP
            ----获取底账库不存在具体报错单据 add by qiugantao@20191113
            X_RETURN_MSG1 := '发票号码' || EXC_D.INVOICE_NUMBER || '发票代码' || EXC_D.INVOICE_CODE || '对应的底账库数据不存在!';
            X_RETURN_MSG := X_RETURN_MSG || X_RETURN_MSG1;
          END LOOP;
          X_RETURN_STATUS := 'E';
        END IF;

      ELSE
        --手工专票
        SELECT COUNT(1)
          INTO L_MANUAL_COUNT
          FROM CUX_REIMB_INVOICE_L RIL
         WHERE NVL(RIL.ATTRIBUTE6, 'N') = 'Y'
           AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

        IF L_MANUAL_COUNT > 0 THEN

          FOR REC_DATA IN CUR_DATA LOOP
            SELECT COUNT(1)
              INTO L_COUNT
              FROM CUX_AP_INVOICE_MAPPING AIM
             WHERE 1 = 1
               AND AIM.ORG_ID = REC_DATA.ORGANIZATION_ID
               AND AIM.INVOICE_NUMBER = TRIM(REC_DATA.ATTRIBUTE2);
            --获取底账库不存在具体报错单据 add by qiugantao@20191113
            IF NVL(L_COUNT, 0) = 0 THEN
              X_RETURN_STATUS := 'E';
              X_RETURN_MSG    := '发票号码' || REC_DATA.ATTRIBUTE2 || '对应的底账库数据不存在';
              EXIT;
            ELSIF NVL(L_COUNT, 0) > 1 THEN
              X_RETURN_STATUS := 'E';
              X_RETURN_MSG    := '发票号码' || REC_DATA.ATTRIBUTE2 ||'对应到多条底账库数据';
              EXIT;
            END IF;

          END LOOP;

        END IF;

      END IF;

    ELSIF L_FIRST_CHAR = 'A' THEN
      --如果是手工导入的手工进项税认证报销单，校验税行是 进项税认证
      SELECT COUNT(1)
        INTO L_COUNT
        FROM HR_OPERATING_UNITS HOU, CUX_REIMB_INVOICE_L RIL
       WHERE 1 = 1
       AND NOT EXISTS
       (SELECT 1
                FROM CUX_AP_INVOICE_MAPPING AIM
               WHERE AIM.ORG_ID = HOU.ORGANIZATION_ID
                 AND AIM.INVOICE_NUMBER = RIL.ATTRIBUTE2)
         AND HOU.SHORT_CODE = RIL.SEGMENT1
         AND RIL.ATTRIBUTE5 = '4024'
         AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

      IF L_COUNT > 0 THEN
        X_RETURN_STATUS := 'E';
        X_RETURN_MSG    := '对应的底账库数据不存在';
      END IF;
    ELSIF L_FIRST_CHAR = 'C' THEN
      --如果是手工导入的手工进项税转出报销单，校验税行是 进项税转出
      SELECT COUNT(1)
        INTO L_COUNT
        FROM HR_OPERATING_UNITS HOU, CUX_REIMB_INVOICE_L RIL
       WHERE 1 = 1
       AND NOT EXISTS
       (SELECT 1
                FROM CUX_AP_INVOICE_MAPPING AIM
               WHERE AIM.ORG_ID = HOU.ORGANIZATION_ID
                 AND AIM.INVOICE_NUMBER = RIL.ATTRIBUTE2)
         AND HOU.SHORT_CODE = RIL.SEGMENT1
         AND RIL.ATTRIBUTE5 = '4025'
         AND RIL.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

      IF L_COUNT > 0 THEN
        X_RETURN_STATUS := 'E';
        X_RETURN_MSG    := '对应的底账库数据不存在';
      END IF;
    END IF;

  EXCEPTION
    WHEN OTHERS THEN
      LOG_MSG(SQLCODE || SQLERRM);
      X_RETURN_MSG    := SUBSTR(SQLCODE || SQLERRM, 0, 2000);
      X_RETURN_STATUS := 'E';
  END;

  /*===============================================================
    Program Name:   UPDATE_BW_INVOICE
    Author      :   echizen_hua
    Created     :   2026-08-03
    Purpose     :   回写底账映射表与 AP 发票关联关系
    Parameters  :
                 out X_RETURN_STATUS        -- 返回状态
                 out X_RETURN_MSG           -- 返回消息
                 in  P_INVOICE_INTERFACE_ID -- 发票接口主键
                 in  P_INVOICE_ID           -- AP 发票主键
    Return      :   无
    Description :   B 类 OCR 发票兼容税票类型描述传入，先按发票代码精确
                    回写，未命中时按 ATTRIBUTE2+OU 兜底回写；兜底命中多条
                    底账映射（同号码不同发票代码）时不批量更新，只报错。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------  --------------------
    V1.0      2019-09-29   IS_CHENMANQIONG  Creation
    V1.1      2026-08-03   echizen_hua       增加 ATTRIBUTE2+OU 兜底回写
    V1.2      2026-08-03   echizen_hua       兜底前校验命中行数，多行时报错不误更新
  ===============================================================*/
  PROCEDURE UPDATE_BW_INVOICE(X_RETURN_STATUS        OUT VARCHAR2,
                              X_RETURN_MSG           OUT VARCHAR2,
                              P_INVOICE_INTERFACE_ID IN NUMBER,
                              P_INVOICE_ID           IN NUMBER) IS
    L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'UPDATE_BW_INVOICE_SP';
    L_FALLBACK_COUNT NUMBER; --兜底匹配到的底账映射行数

    CURSOR CUR_DATA IS
    --增值税类报销单 —— OCR报销单
      SELECT HOU.ORGANIZATION_ID,
             SUBSTR(CRH.INVOICE_NUM, 1, 1) FIRST_CHAR,
             CRI.*
        FROM FND_LOOKUP_VALUES_VL FLV,
             HR_OPERATING_UNITS   HOU,
             CUX_REIMB_INVOICE_L  CRI,
             CUX_REIMB_INVOICE_H  CRH
       WHERE 1 = 1

         AND CRH.INVOICE_INTERFACE_ID = CRI.INVOICE_INTERFACE_ID
         AND HOU.SHORT_CODE = CRI.SEGMENT1
         AND FLV.LOOKUP_TYPE = 'CUX_BW_INVOICE_TYPE'
         AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
         AND TRUNC(SYSDATE) BETWEEN
             NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE)) AND
             NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
         AND (CRI.ATTRIBUTE4 = FLV.MEANING OR
              CRI.ATTRIBUTE4 = FLV.DESCRIPTION)
         AND SUBSTR(CRH.INVOICE_NUM, 1, 1) = 'B'
         AND CRI.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID

      UNION ALL
      --增值税类报销单 —— 手工专票
      SELECT HOU.ORGANIZATION_ID,
             SUBSTR(CRH.INVOICE_NUM, 1, 1) FIRST_CHAR,
             CRI.*
        FROM HR_OPERATING_UNITS  HOU,
             CUX_REIMB_INVOICE_L CRI,
             CUX_REIMB_INVOICE_H CRH
       WHERE 1 = 1
         AND CRH.INVOICE_INTERFACE_ID = CRI.INVOICE_INTERFACE_ID
         AND HOU.SHORT_CODE = CRI.SEGMENT1
         AND CRI.Attribute6 = 'Y'
         AND CRI.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID

      UNION ALL
      --调整类报销单
      SELECT HOU.ORGANIZATION_ID,
             SUBSTR(CRH.INVOICE_NUM, 1, 1) FIRST_CHAR,
             CRI.*
        FROM HR_OPERATING_UNITS  HOU,
             CUX_REIMB_INVOICE_L CRI,
             CUX_REIMB_INVOICE_H CRH
       WHERE 1 = 1
         AND CRH.INVOICE_INTERFACE_ID = CRI.INVOICE_INTERFACE_ID
         AND HOU.SHORT_CODE = CRI.SEGMENT1
         AND ((SUBSTR(CRH.INVOICE_NUM, 1, 1) = 'A' AND
             CRI.ATTRIBUTE5 = '4024') OR (SUBSTR(CRH.INVOICE_NUM, 1, 1) = 'C' AND
             CRI.ATTRIBUTE5 = '4025'))
         AND CRI.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID;

  BEGIN
    --初始化
    X_RETURN_STATUS := 'S';
    X_RETURN_MSG    := NULL;
    SAVEPOINT L_SAVEPOINT_NAME;

    FOR REC_DATA IN CUR_DATA LOOP
      IF REC_DATA.FIRST_CHAR = 'B' THEN
        IF nvl(REC_DATA.Attribute6,'N') = 'N' THEN
          UPDATE CUX_AP_INVOICE_MAPPING API
             SET API.AP_INVOICE_ID = P_INVOICE_ID, API.IF_CHOICE = 'Y'
           WHERE 1 = 1
             AND API.ORG_ID = REC_DATA.ORGANIZATION_ID
             AND API.INVOICE_NUMBER = REC_DATA.ATTRIBUTE2
             ---AND API.INVOICE_CODE = REC_DATA.ATTRIBUTE3;
             AND NVL(API.INVOICE_CODE, '999') = NVL(REC_DATA.ATTRIBUTE3, '999'); --modify by vinsion@2024-01-30 允许发票代码为空
          -- 1.1 保留发票代码精确回写；未命中时按 ATTRIBUTE2+OU 兜底。
          IF SQL%ROWCOUNT = 0 THEN
            -- 1.2 兜底前先按 ORG_ID+INVOICE_NUMBER 统计命中行数：该组合非唯一键，
            --     同号码下允许存在多条不同 INVOICE_CODE 的底账映射，命中多行时不能批量误更新，只能报错让人工核对。
            SELECT COUNT(1)
              INTO L_FALLBACK_COUNT
              FROM CUX_AP_INVOICE_MAPPING API
             WHERE API.ORG_ID = REC_DATA.ORGANIZATION_ID
               AND API.INVOICE_NUMBER = REC_DATA.ATTRIBUTE2;

            IF L_FALLBACK_COUNT = 1 THEN
              LOG_MSG('按发票代码精确回写底账映射未命中，改按 ATTRIBUTE2+OU 兜底，' ||
                      'ORG_ID=' || REC_DATA.ORGANIZATION_ID ||
                      '，INVOICE_NUMBER=' || REC_DATA.ATTRIBUTE2);
              UPDATE CUX_AP_INVOICE_MAPPING API
                 SET API.AP_INVOICE_ID = P_INVOICE_ID, API.IF_CHOICE = 'Y'
               WHERE API.ORG_ID = REC_DATA.ORGANIZATION_ID
                 AND API.INVOICE_NUMBER = REC_DATA.ATTRIBUTE2;
            ELSIF L_FALLBACK_COUNT > 1 THEN
              LOG_MSG('按 ATTRIBUTE2+OU 兜底匹配到多条底账映射，跳过回写，' ||
                      'ORG_ID=' || REC_DATA.ORGANIZATION_ID ||
                      '，INVOICE_NUMBER=' || REC_DATA.ATTRIBUTE2 ||
                      '，命中行数=' || L_FALLBACK_COUNT);
              X_RETURN_STATUS := 'E';
              X_RETURN_MSG    := '发票号码' || REC_DATA.ATTRIBUTE2 || '按 ATTRIBUTE2+OU 兜底对应到多条底账库数据';
            END IF;
          END IF;
        ELSE
          UPDATE CUX_AP_INVOICE_MAPPING API
             SET API.AP_INVOICE_ID = P_INVOICE_ID, API.IF_CHOICE = 'Y'
           WHERE 1 = 1
             AND API.ORG_ID = REC_DATA.ORGANIZATION_ID
             AND API.INVOICE_NUMBER = REC_DATA.ATTRIBUTE2;
        END IF;
      ELSIF REC_DATA.FIRST_CHAR = 'A' THEN
        UPDATE CUX_AP_INVOICE_MAPPING API
           SET API.ATTRIBUTE1 = P_INVOICE_ID
         WHERE 1 = 1
           AND API.ORG_ID = REC_DATA.ORGANIZATION_ID
           AND API.INVOICE_NUMBER = REC_DATA.ATTRIBUTE2
           --AND API.INVOICE_CODE = REC_DATA.ATTRIBUTE3;
           AND NVL(API.INVOICE_CODE, '999') = NVL(REC_DATA.ATTRIBUTE3, '999'); --modify by vinsion@2024-01-30 允许发票代码为空
      ELSIF REC_DATA.FIRST_CHAR = 'C' THEN
        UPDATE CUX_AP_INVOICE_MAPPING API
           SET API.ATTRIBUTE2 = P_INVOICE_ID
         WHERE 1 = 1
           AND API.ORG_ID = REC_DATA.ORGANIZATION_ID
           AND API.INVOICE_NUMBER = REC_DATA.ATTRIBUTE2
           --AND API.INVOICE_CODE = REC_DATA.ATTRIBUTE3;
           AND NVL(API.INVOICE_CODE, '999') = NVL(REC_DATA.ATTRIBUTE3, '999'); --modify by vinsion@2024-01-30 允许发票代码为空
      END IF;
    END LOOP;

  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO L_SAVEPOINT_NAME;
      LOG_MSG(SQLCODE || SQLERRM);
      X_RETURN_MSG    := SUBSTR(SQLCODE || SQLERRM, 0, 2000);
      X_RETURN_STATUS := 'E';
  END;

  PROCEDURE SUBMIT_URL_REQUEST(X_RETURN_STATUS OUT VARCHAR2,
                               X_RETURN_MSG    OUT VARCHAR2,
                               P_URL           IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'SUBMIT_URL_REQUEST_SP';

    L_TIMEOUT NUMBER := 100;
    REQ       UTL_HTTP.REQ;
    RESP      UTL_HTTP.RESP;
  BEGIN
    --初始化
    X_RETURN_STATUS := 'S';
    X_RETURN_MSG    := NULL;
    SAVEPOINT L_SAVEPOINT_NAME;

    --定义为系统参数,不设置该值会报超时HTTP错误,Begin Request之前设置
    UTL_HTTP.SET_TRANSFER_TIMEOUT(TIMEOUT => L_TIMEOUT);

    --P_URL := 'http://10.10.13.190/ebs-baiwang-pro1-0.0.1-SNAPSHOT/apinvoice/deductible?template_id=45660';

    REQ := UTL_HTTP.BEGIN_REQUEST(P_URL, 'POST', UTL_HTTP.HTTP_VERSION_1_1);
    --保持连接状态 在长时间提交时非常有用
    UTL_HTTP.SET_PERSISTENT_CONN_SUPPORT(REQ, TRUE);

    UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'text/html; charset=utf-8');

    RESP := UTL_HTTP.GET_RESPONSE(REQ);

    --UTL_HTTP.READ_LINE(RESP, VAL, TRUE);
    UTL_HTTP.END_RESPONSE(RESP);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO L_SAVEPOINT_NAME;
      LOG_MSG(SQLCODE || SQLERRM);
      X_RETURN_MSG    := SUBSTR(SQLCODE || SQLERRM, 0, 2000);
      X_RETURN_STATUS := 'E';
  END SUBMIT_URL_REQUEST;

  PROCEDURE PROCESS_ERROR(P_MSG         OUT VARCHAR2,
                          P_COUNT       OUT VARCHAR,
                          P_TEMPLATE_ID IN VARCHAR2) IS
  BEGIN
    LOG_MSG('【调用接口失败】,具体错误信息：' || NVL(P_MSG, SQLERRM));

    P_MSG := SUBSTR('【调用接口失败】,具体错误信息：' || NVL(P_MSG, SQLERRM),
                    0,
                    240);

    UPDATE CUX_AP_INVOICE_MAPPING AIM
       SET AIM.SUCCESS = 'F', AIM.MESSAGE = P_MSG
     WHERE 1 = 1
       AND AIM.TEMPLATE_ID = P_TEMPLATE_ID;
    COMMIT;

    P_COUNT := P_COUNT + 1;
  END;

  PROCEDURE SYN_APPROVE_RESULT(ERRBUF           OUT VARCHAR2,
                               RETCODE          OUT VARCHAR2,
                               P_ORG_ID         IN VARCHAR2,
                               P_PERIOD         IN VARCHAR2,
                               P_INVOICE_NUMBER IN VARCHAR2) IS

    L_API_NAME CONSTANT VARCHAR2(30) := 'SYN_APPROVE_RESULT';
    L_TIMEOUT NUMBER := 100;
    L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'SYN_APPROVE_RESULT_SP';

    --数据
    CURSOR CUR_DATA IS
      SELECT AIA.INVOICE_NUM, AIM.*
        FROM CUX_AP_INVOICE_MAPPING AIM, AP_INVOICES_ALL AIA
       WHERE 1 = 1
         AND nvl(AIM.APPROVE_STATUS,'未认证') = '未认证' --mod by is_chenmanqiong 20191211 tb WT-10867
         AND (NVL(AIM.PROCESS_STATUS, 'N') = 'P' OR
             (NVL(AIM.PROCESS_STATUS, 'N') = 'E' AND
             NVL(AIM.STATUS_CODE, 'N') = 'SE'))
         AND (AIM.AP_INVOICE_ID = AIA.INVOICE_ID OR
             AIM.ATTRIBUTE1 = AIA.INVOICE_ID OR
             AIM.ATTRIBUTE2 = AIA.INVOICE_ID)
            --AND NVL(AIM.IF_CHOICE, 'N') = 'Y'
         AND AP_INVOICES_PKG.GET_POSTING_STATUS(AIA.INVOICE_ID) = 'Y'
         AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                 AIA.INVOICE_AMOUNT,
                                                 AIA.PAYMENT_STATUS_FLAG,
                                                 AIA.INVOICE_TYPE_LOOKUP_CODE) =
             'APPROVED'
         AND AIA.INVOICE_NUM = NVL(P_INVOICE_NUMBER, AIA.INVOICE_NUM)
         AND TO_CHAR(AIA.GL_DATE, 'yyyy-mm') = P_PERIOD
         AND AIA.ORG_ID = P_ORG_ID
      --AND aim.template_id = 47070
      ;

    TYPE TBL_DATA IS TABLE OF CUR_DATA%ROWTYPE INDEX BY PLS_INTEGER;
    T_DATA            TBL_DATA;
    L_MSG             VARCHAR2(2000);
    L_ERR_COUNT       NUMBER := 0;
    L_ERROR_COUNT     NUMBER := 0;
    L_COUNT           NUMBER := 0;
    L_PROCESS_STATUS  CUX_AP_INVOICE_MAPPING.PROCESS_STATUS%TYPE;
    L_PROCESS_MESSAGE CUX_AP_INVOICE_MAPPING.PROCESS_MESSAGE%TYPE;
    L_RESULT_CODE     CUX_AP_INVOICE_MAPPING.ATTRIBUTE13%TYPE;

    --调用请求变量
    L_URL VARCHAR2(1000);
    REQ   UTL_HTTP.REQ;
    RESP  UTL_HTTP.RESP;
    VAL   VARCHAR2(4000);
    E_EXC EXCEPTION;
    L_ID_URL      VARCHAR2(1000);
    X_STATUS      VARCHAR2(10);
    X_MSG         VARCHAR2(3000);
    L_INVOICE_MSG VARCHAR2(1000);

  BEGIN
    --初始化处理方法返回状态
    -- Initialize API return status to success
    RETCODE := '0';
    ERRBUF  := NULL;

    --限定数据处理范围
    BEGIN
      UPDATE CUX_AP_INVOICE_MAPPING AIM
         SET AIM.REQUEST_ID = G_REQUEST_ID
       WHERE 1 = 1
         AND EXISTS (SELECT 1
                FROM AP_INVOICES_ALL AIA
               WHERE 1 = 1
                 AND (NVL(AIM.PROCESS_STATUS, 'N') = 'P' OR
                     (NVL(AIM.PROCESS_STATUS, 'N') = 'E' AND
                     NVL(AIM.STATUS_CODE, 'N') = 'SE'))
                 AND (AIM.AP_INVOICE_ID = AIA.INVOICE_ID OR
                     AIM.ATTRIBUTE1 = AIA.INVOICE_ID OR
                     AIM.ATTRIBUTE2 = AIA.INVOICE_ID)
                 AND AP_INVOICES_PKG.GET_POSTING_STATUS(AIA.INVOICE_ID) = 'Y'
                 AND AIA.INVOICE_NUM =
                     NVL(P_INVOICE_NUMBER, AIA.INVOICE_NUM)
                 AND TO_CHAR(AIA.GL_DATE, 'yyyy-mm') = P_PERIOD
                 AND AIA.ORG_ID = P_ORG_ID)
      --AND aim.template_id = 47070
      ;
    EXCEPTION
      WHEN OTHERS THEN
        LOG_MSG('更新表CUX_AP_INVOICE_MAPPING 请求号:' || G_REQUEST_ID || ' 失败！');
        RAISE E_EXC;
    END;

    COMMIT;

    --获取url并输出
    BEGIN
      SELECT FLV.DESCRIPTION
        INTO L_URL
        FROM FND_LOOKUP_VALUES_VL FLV
       WHERE 1 = 1
         AND FLV.LOOKUP_TYPE = 'CUX_BW_URL'
         AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
         AND TRUNC(SYSDATE) BETWEEN
             NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE - 1)) AND
             NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
         AND FLV.MEANING = '认证抵扣结果同步';

    EXCEPTION
      WHEN OTHERS THEN
        L_MSG := '获取【认证抵扣结果同步 URL】失败，请检查块码 CUX_BW_URL 信息!';
        LOG_MSG(L_MSG);
        RAISE E_EXC;
    END;

    --打开游标，获取游标数据到变量中
    OPEN CUR_DATA;
    FETCH CUR_DATA BULK COLLECT
      INTO T_DATA;

    --对数据进行处理
    FOR IDX IN 1 .. T_DATA.COUNT LOOP
      BEGIN
        SAVEPOINT L_SAVEPOINT_NAME;
        L_COUNT := L_COUNT + 1;
        LOG_MSG('===============================================================================================================');
        L_INVOICE_MSG := 'AP发票编号:' || T_DATA(IDX).INVOICE_NUM ||
                         ' 底账库发票号码:' || T_DATA(IDX).INVOICE_NUMBER ||
                         ' 底账库发票代码:' || T_DATA(IDX).INVOICE_CODE;
        LOG_MSG(L_INVOICE_MSG);
        LOG_MSG('【调用接口开始】');

        L_ID_URL := L_URL || T_DATA(IDX).TEMPLATE_ID;
        --LOG_MSG(L_ID_URL);

        CUX_AP_INVOICE_BW_PKG.SUBMIT_URL_REQUEST(X_RETURN_STATUS => X_STATUS,
                                                 X_RETURN_MSG    => X_MSG,
                                                 P_URL           => L_ID_URL);

        IF X_STATUS = 'E' AND X_MSG NOT LIKE '%传输超时%' THEN
          RAISE FND_API.G_EXC_ERROR;
        END IF;

        BEGIN
          SELECT NVL(AIM.PROCESS_STATUS, 'N'),
                 AIM.PROCESS_MESSAGE,
                 AIM.ATTRIBUTE13
            INTO L_PROCESS_STATUS, L_PROCESS_MESSAGE, L_RESULT_CODE
            FROM CUX_AP_INVOICE_MAPPING AIM
           WHERE 1 = 1
             AND AIM.TEMPLATE_ID = T_DATA(IDX).TEMPLATE_ID;
        EXCEPTION
          WHEN OTHERS THEN
            RAISE FND_API.G_EXC_ERROR;
        END;

        IF L_PROCESS_STATUS = 'E' THEN
          IF TRIM(L_PROCESS_MESSAGE) = '执行成功' THEN
            BEGIN
              SELECT FLV.DESCRIPTION
                INTO L_PROCESS_MESSAGE
                FROM FND_LOOKUP_VALUES_VL FLV
               WHERE 1 = 1
                 AND FLV.MEANING = L_RESULT_CODE
                 AND FLV.LOOKUP_TYPE = 'CUX_BW_RESULT_CODE'
                 AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
                 AND TRUNC(SYSDATE) BETWEEN
                     NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE)) AND
                     NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1));
            EXCEPTION
              WHEN OTHERS THEN
                X_MSG := '错误代码:' || L_RESULT_CODE ||
                         '未在块码【CUX_BW_RESULT_CODE】维护映射';
                RAISE FND_API.G_EXC_ERROR;
            END;
          END IF;

          LOG_MSG('底账库发票号码:' || T_DATA(IDX).INVOICE_NUM ||
                  ' 同步认证结果失败！具体错误信息:' || L_PROCESS_MESSAGE);
          L_ERR_COUNT := L_ERR_COUNT + 1;
        ELSIF L_PROCESS_STATUS = 'S' THEN
          LOG_MSG('底账库发票号码:' || T_DATA(IDX).INVOICE_NUM || ' 同步认证结果成功！');
        ELSIF L_PROCESS_STATUS = 'P' THEN
          LOG_MSG('底账库发票号码:' || T_DATA(IDX).INVOICE_NUM ||
                  ' 改数据未处理到！请联系对应的IT同事');
          L_ERR_COUNT := L_ERR_COUNT + 1;
        END IF;

      EXCEPTION
        WHEN FND_API.G_EXC_ERROR THEN
          ROLLBACK TO L_SAVEPOINT_NAME;
          L_MSG := NVL(X_MSG, L_MSG);

          CUX_AP_INVOICE_BW_PKG.PROCESS_ERROR(P_MSG         => L_MSG,
                                              P_COUNT       => L_ERR_COUNT,
                                              P_TEMPLATE_ID => T_DATA(IDX)
                                                               .TEMPLATE_ID);
        WHEN OTHERS THEN
          ROLLBACK TO L_SAVEPOINT_NAME;
          CUX_AP_INVOICE_BW_PKG.PROCESS_ERROR(P_MSG         => L_MSG,
                                              P_COUNT       => L_ERR_COUNT,
                                              P_TEMPLATE_ID => T_DATA(IDX)
                                                               .TEMPLATE_ID);
      END;
      LOG_MSG('【调用接口结束】');
      LOG_MSG('===============================================================================================================');
    END LOOP;

    --关闭游标
    CLOSE CUR_DATA;

    --提交
    COMMIT;

    IF NVL(L_COUNT, 0) = 0 THEN
      L_MSG := '================当前【没有数据】需要处理，请检查请求参数和数据状态================';
      RAISE FND_API.G_EXC_ERROR;
    END IF;

    --处理返回结果
    IF L_ERR_COUNT <> 0 THEN
      RAISE E_EXC;
    END IF;

  EXCEPTION
    WHEN E_EXC THEN
      RETCODE := 2;
      ERRBUF  := '【同步认证结果】处理过程中有数据有问题,请查看日志，具体看日志信息';
      LOG_MSG(ERRBUF);
    WHEN FND_API.G_EXC_ERROR THEN
      RETCODE := 1;
      ERRBUF  := NVL(L_MSG, SQLCODE || SQLERRM);
      LOG_MSG(ERRBUF);
    WHEN OTHERS THEN
      RETCODE := 2;
      LOG_MSG('此次查询信息失败，具体错误信息:' || SQLERRM);
      ERRBUF := SUBSTR('此次查询信息失败，具体错误信息: ' || SQLERRM,
                       0,
                       1000);
  END;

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
  --- Create by         ：   IS_CHENMANQIONG
  --- Creation date     ：   20170110
  --- Last Create by    ：
  --- Last creation date：
  -----------------------------------------------------------------------
  PROCEDURE PROCESS_REQUEST(P_INIT_MSG_LIST  IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                            P_COMMIT         IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                            X_RETURN_STATUS  OUT NOCOPY VARCHAR2,
                            X_MSG_COUNT      OUT NOCOPY NUMBER,
                            X_MSG_DATA       OUT NOCOPY VARCHAR2,
                            P_ORG_ID         IN NUMBER,
                            P_PERIOD         IN VARCHAR2,
                            P_INVOICE_NUMBER IN VARCHAR2) IS
    L_API_NAME       CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST';
    L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST_SP';
    L_TIMEOUT NUMBER := 100;

    CURSOR CUR_DATA IS
      SELECT AIA.INVOICE_NUM, AIM.*
        FROM CUX_AP_INVOICE_MAPPING AIM, AP_INVOICES_ALL AIA
       WHERE 1 = 1
         AND nvl(AIM.APPROVE_STATUS,'未认证') = '未认证' --mod by is_chenmanqiong 20191211 tb WT-10867
         AND AIM.INVOICE_TYPE IN ('增值税专用发票',
                                  '货运运输业增值税专用发票',
                                  '机动车销售统一发票',
                                  '增值税电子专用发票', --add by cshenyang 20211207 添加发票类型
                                  '增值税电子普通发票（通行费）',
                  '08'
                  ,'31') --add by czr@20220915 添加发票类型
         AND (NVL(AIM.PROCESS_STATUS, 'N') = 'N' OR
             (NVL(AIM.PROCESS_STATUS, 'N') = 'E' AND
             NVL(AIM.STATUS_CODE, 'N') = 'PE'))
         AND (AIM.AP_INVOICE_ID = AIA.INVOICE_ID OR
             AIM.ATTRIBUTE1 = AIA.INVOICE_ID OR
             AIM.ATTRIBUTE2 = AIA.INVOICE_ID)
            --AND NVL(AIM.IF_CHOICE, 'N') = 'Y'
         AND AP_INVOICES_PKG.GET_POSTING_STATUS(AIA.INVOICE_ID) = 'Y'
         AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                 AIA.INVOICE_AMOUNT,
                                                 AIA.PAYMENT_STATUS_FLAG,
                                                 AIA.INVOICE_TYPE_LOOKUP_CODE) =
             'APPROVED'
         AND AIA.INVOICE_NUM = NVL(P_INVOICE_NUMBER, AIA.INVOICE_NUM)
         AND TO_CHAR(AIA.GL_DATE, 'yyyy-mm') = P_PERIOD
         AND AIA.ORG_ID = P_ORG_ID;

    TYPE TBL_DATA IS TABLE OF CUR_DATA%ROWTYPE INDEX BY PLS_INTEGER;
    T_DATA            TBL_DATA;
    L_MSG             VARCHAR2(2000);
    L_ERR_COUNT       NUMBER := 0;
    L_ERROR_COUNT     NUMBER := 0;
    L_COUNT           NUMBER := 0;
    L_PROCESS_STATUS  CUX_AP_INVOICE_MAPPING.PROCESS_STATUS%TYPE;
    L_PROCESS_MESSAGE CUX_AP_INVOICE_MAPPING.PROCESS_MESSAGE%TYPE;

    --调用请求变量
    L_URL         VARCHAR2(1000);
    REQ           UTL_HTTP.REQ;
    RESP          UTL_HTTP.RESP;
    VAL           VARCHAR2(4000);
    L_ID_URL      VARCHAR2(2000);
    X_STATUS      VARCHAR2(10);
    X_MSG         VARCHAR2(3000);
    L_INVOICE_MSG VARCHAR2(1000);
  BEGIN
    --初始化处理方法返回状态
    X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;

    --限定数据处理范围
    BEGIN
      UPDATE CUX_AP_INVOICE_MAPPING AIM
         SET AIM.REQUEST_ID = G_REQUEST_ID
       WHERE 1 = 1
         AND EXISTS (SELECT 1
                FROM AP_INVOICES_ALL AIA
               WHERE 1 = 1
                 AND (NVL(AIM.PROCESS_STATUS, 'N') = 'N' OR
                     (NVL(AIM.PROCESS_STATUS, 'N') = 'E' AND
                     NVL(AIM.STATUS_CODE, 'N') = 'PE'))
                 AND (AIM.AP_INVOICE_ID = AIA.INVOICE_ID OR
                     AIM.ATTRIBUTE1 = AIA.INVOICE_ID OR
                     AIM.ATTRIBUTE2 = AIA.INVOICE_ID)
                 AND AP_INVOICES_PKG.GET_POSTING_STATUS(AIA.INVOICE_ID) = 'Y'
                 AND AIA.INVOICE_NUM =
                     NVL(P_INVOICE_NUMBER, AIA.INVOICE_NUM)
                 AND TO_CHAR(AIA.GL_DATE, 'yyyy-mm') = P_PERIOD
                 AND AIA.ORG_ID = P_ORG_ID);
    EXCEPTION
      WHEN OTHERS THEN
        LOG_MSG('更新表CUX_AP_INVOICE_MAPPING 请求号:' || G_REQUEST_ID || ' 失败！');
        RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END;

    COMMIT;

    --获取url并输出
    BEGIN
      SELECT FLV.DESCRIPTION
        INTO L_URL
        FROM FND_LOOKUP_VALUES_VL FLV
       WHERE 1 = 1
         AND FLV.LOOKUP_TYPE = 'CUX_BW_URL'
         AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
         AND TRUNC(SYSDATE) BETWEEN
             NVL(FLV.START_DATE_ACTIVE, TRUNC(SYSDATE - 1)) AND
             NVL(FLV.END_DATE_ACTIVE, TRUNC(SYSDATE + 1))
         AND FLV.MEANING = '认证抵扣申请';

    EXCEPTION
      WHEN OTHERS THEN
        L_MSG := '获取【认证抵扣申请 URL】失败，请检查块码 CUX_BW_URL 信息!';
        LOG_MSG(L_MSG);
        RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END;

    --打开游标，获取游标数据到变量中
    OPEN CUR_DATA;
    FETCH CUR_DATA BULK COLLECT
      INTO T_DATA;

    --对数据进行处理
    FOR IDX IN 1 .. T_DATA.COUNT LOOP
      BEGIN
        SAVEPOINT L_SAVEPOINT_NAME;
        L_COUNT := L_COUNT + 1;
        LOG_MSG('===============================================================================================================');
        L_INVOICE_MSG := 'AP发票编号:' || T_DATA(IDX).INVOICE_NUM ||
                         ' 底账库发票号码:' || T_DATA(IDX).INVOICE_NUMBER ||
                         ' 底账库发票代码:' || T_DATA(IDX).INVOICE_CODE;
        LOG_MSG(L_INVOICE_MSG);
        LOG_MSG('【调用接口开始】');

        L_ID_URL := L_URL || T_DATA(IDX).TEMPLATE_ID;
        --LOG_MSG(L_ID_URL);

        CUX_AP_INVOICE_BW_PKG.SUBMIT_URL_REQUEST(X_RETURN_STATUS => X_STATUS,
                                                 X_RETURN_MSG    => X_MSG,
                                                 P_URL           => L_ID_URL);

        IF X_STATUS = 'E' AND X_MSG NOT LIKE '%传输超时%' THEN
          RAISE FND_API.G_EXC_ERROR;
        END IF;

        BEGIN
          SELECT NVL(AIM.PROCESS_STATUS, 'N'), AIM.PROCESS_MESSAGE
            INTO L_PROCESS_STATUS, L_PROCESS_MESSAGE
            FROM CUX_AP_INVOICE_MAPPING AIM
           WHERE 1 = 1
             AND AIM.TEMPLATE_ID = T_DATA(IDX).TEMPLATE_ID;
        EXCEPTION
          WHEN OTHERS THEN
            RAISE FND_API.G_EXC_ERROR;
        END;

        IF L_PROCESS_STATUS = 'E' THEN
          LOG_MSG('底账库发票号码:' || T_DATA(IDX).INVOICE_NUM ||
                  ' 推送认证失败！具体错误信息:' || L_PROCESS_MESSAGE);
          L_ERR_COUNT := L_ERR_COUNT + 1;
        ELSIF L_PROCESS_STATUS = 'P' THEN
          LOG_MSG('底账库发票号码:' || T_DATA(IDX).INVOICE_NUM || ' 推送认证成功！');

        ELSIF L_PROCESS_STATUS = 'N' THEN
          L_ERR_COUNT := L_ERR_COUNT + 1;
          LOG_MSG('底账库发票号码:' || T_DATA(IDX).INVOICE_NUM ||
                  ' 未处理到！请联系对应的IT同事');
        END IF;

      EXCEPTION
        WHEN FND_API.G_EXC_ERROR THEN
          ROLLBACK TO L_SAVEPOINT_NAME;
          L_MSG := NVL(X_MSG, L_MSG);

          CUX_AP_INVOICE_BW_PKG.PROCESS_ERROR(P_MSG         => L_MSG,
                                              P_COUNT       => L_ERR_COUNT,
                                              P_TEMPLATE_ID => T_DATA(IDX)
                                                               .TEMPLATE_ID);
        WHEN OTHERS THEN
          ROLLBACK TO L_SAVEPOINT_NAME;
          CUX_AP_INVOICE_BW_PKG.PROCESS_ERROR(P_MSG         => L_MSG,
                                              P_COUNT       => L_ERR_COUNT,
                                              P_TEMPLATE_ID => T_DATA(IDX)
                                                               .TEMPLATE_ID);
      END;

      LOG_MSG('【调用接口结束】');
      LOG_MSG('===============================================================================================================');
    END LOOP;

    --关闭游标
    CLOSE CUR_DATA;

    --提交
    COMMIT;

    IF NVL(L_COUNT, 0) = 0 THEN
      LOG_MSG('');
      LOG_MSG('================当前【没有数据】需要处理，请检查请求参数和数据状态================');
      LOG_MSG('');
      RAISE FND_API.G_EXC_ERROR;
    END IF;

    IF NVL(L_ERR_COUNT, 0) <> 0 THEN
      RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END IF;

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
  *    Program Name:   MAIN
  *    Author      :
  *    Date        :   2016-01-25
  *    Purpose     :   获取客户资料
  *    PARAMETER   :   NAME                           DESC
                       P_ORG_ID                       ORG_ID
                       P_DOC_TYPE                     单据类型
  *    Update History
  *    Version    Date         Name            Description
  *    --------  ----------  ---------------  --------------------
  *     V1.0     2016-01-25   niechunjie           Creation
    ===============================================================*/
  PROCEDURE MAIN(ERRBUF           OUT VARCHAR2,
                 RETCODE          OUT VARCHAR2,
                 P_ORG_ID         IN NUMBER,
                 P_PERIOD         IN VARCHAR2,
                 P_INVOICE_NUMBER IN VARCHAR2) IS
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

    L_REQUEST_ID NUMBER; -- FND global settings
    L_USER_ID    NUMBER;
    L_LOGIN_ID   NUMBER;
    L_PGM_APP_ID NUMBER;
    L_PGM_ID     NUMBER;

    PROGRAM_EXCEPTION EXCEPTION;
    ALREADY_RUNNING   EXCEPTION;
    --调试断点
    L_STMT_NUM NUMBER := 0;
  BEGIN
    -- Standard start of API savepoint
    SAVEPOINT MATCH_REVENUECOGS_PVT;

    L_STMT_NUM := 0;

    /*    DEBUG('Match_RevenueCOGS+');
    DEBUG('  p_api_version:' || P_API_VERSION);
    DEBUG('  p_phase     : ' || P_PHASE);
    DEBUG('  p_low_date  : ' || P_LOW_DATE);
    DEBUG('  p_high_date : ' || P_HIGH_DATE);
    DEBUG('  p_ledger_id : ' || P_LEDGER_ID);
    DEBUG('  p_neg_req_id: ' || P_NEG_REQ_ID);*/

    -- concurrent header log（输出请求参数详细信息）
    CUX_CONC_UTL.LOG_HEADER;
    -- conc body

    -- Standard call to check for call compatibility
    IF NOT
        FND_API.COMPATIBLE_API_CALL(L_API_VERSION, 1, L_API_NAME, G_PKG_NAME) THEN
      RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END IF;

    -- Initialize message list if p_init_msg_list is set to TRUE
    FND_MSG_PUB.INITIALIZE;

    -- Initialize API return status to success
    RETCODE := 0;
    ERRBUF  := NULL;

    --校验是否有相同的请求在跑
    -- Avoid multiple submission
    L_PRG_NAME := 'CSTRCMCR1'; --请求的可执行名称

    CHECK_PROGRAM_RUNNING(P_PRG_NAME => L_PRG_NAME,
                          P_APP_ID   => 702, --请求所属的应用
                          X_RUNNING  => X_RUNNING,
                          X_STATUS   => L_RETURN_STATUS,
                          X_OUT_MSG  => L_MSG_DATA);

    DEBUG(' x_running :' || X_RUNNING);

    IF L_RETURN_STATUS <> 'S' THEN
      RAISE PROGRAM_EXCEPTION;
    END IF;

    IF X_RUNNING = 'Y' THEN
      RAISE ALREADY_RUNNING;
    END IF;

    -- API Body

    -- Populate WHO column variables
    L_REQUEST_ID := FND_GLOBAL.CONC_REQUEST_ID;
    L_USER_ID    := FND_GLOBAL.USER_ID;
    L_LOGIN_ID   := FND_GLOBAL.LOGIN_ID;
    L_PGM_APP_ID := FND_GLOBAL.PROG_APPL_ID;
    L_PGM_ID     := FND_GLOBAL.CONC_PROGRAM_ID;

    -- convert parameter data type, such as varchar2 to date
    -- l_date := fnd_conc_date.string_to_date(p_parameter1);

    -- call process request api
    PROCESS_REQUEST(P_INIT_MSG_LIST => FND_API.G_TRUE,
                    P_COMMIT        => FND_API.G_TRUE,
                    X_RETURN_STATUS => L_RETURN_STATUS, --方法返回的状态值
                    X_MSG_COUNT     => L_MSG_COUNT,
                    X_MSG_DATA      => L_MSG_DATA,
                    --上面参数固定，下面为请求的具体参数
                    P_ORG_ID         => P_ORG_ID,
                    P_PERIOD         => P_PERIOD,
                    P_INVOICE_NUMBER => P_INVOICE_NUMBER);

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

END CUX_AP_INVOICE_BW_PKG;
/
