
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
 REM 1.2      2026-08-12   echizen_hua       抵充货款V1.2：CPS驱动源+收款方法/客户编码/金额口径切换+AP发票虚拟支付(直插)+行级COMMIT续做
 REM 1.2.2    2026-08-12   echizen_hua       fail-closed 可读错误入 FND_MSG_PUB，保证并发请求 ERRBUF 可见原因
 REM 1.2.3    2026-08-12   echizen_hua       修复跨公司MO/AR上下文污染；ORA-00054锁竞争按可重试返回；RIH重复行仅处理最小接口行
 REM 1.3      2026-08-12   echizen_hua       抵充货款V1.3：支持部分抵充(本次抵充额≤AP未付，超额fail-closed)+增量幂等(扣已打标虚拟支付额)+收款号递增后缀
 REM 1.3.2    2026-08-13   echizen_hua       已抵充额改SUM(AIP.AMOUNT)+发票过滤；锁后fail-closed回滚保存点；AR职责取FND_GLOBAL并在收款/虚拟支付后恢复
 REM 1.3.3    2026-08-13   echizen_hua       ①GL_PERIOD加ADJUSTMENT_PERIOD_FLAG过滤；②VP锁定加HOLD_FLAG+正向行过滤；③收款号含反冲历史取最大序号；④ATTRIBUTE15限DEDPAY；⑤AP侧前置校验(PREPAY/DUE_DATE/银行账户)；⑥HFM SHORT_CODE加TRIM
 REM 1.5      2026-08-19   echizen_hua       MAIN统一编排应付/预付抵充；业务失败继续下一路径并返回警告1，仅ORA/公共环境异常返回错误2
  REM 1.5.2    2026-09-16   echizen_hua       优化客户 BILL_TO 收单地点获取逻辑：有效状态优先 -> 主地点(PRIMARY_FLAG='Y')优先 -> 最新 SITE_USE_ID 兜底
  REM 1.6.2    2026-09-23   echizen_hua       优化金额一致性闸门错误提示：细化发票付款计划暂挂/冻结(HOLD_FLAG=Y)原因与金额明细，消除模糊的超额报错
  
  REM **************************************************************************/

  /* ===============================================================
  *    PROGRAM NAME:   MAIN
  *    AUTHOR      :   IS_CHENMANQIONG
  *    DATE        :   2018-07-20
  *    PURPOSE     :   统一处理应付及预付抵充货款，生成收款单与虚拟支付
  *    PARAMETER   :
                       OUT     ERRBUF              错误信息
  *                    OUT     RETCODE             返回标识（0正常，1警告，2错误）
                       IN      P_COM               公司编码
                       IN      P_PERIOD            期间
  *    UPDATE HISTORY
  *    VERSION    DATE         NAME            DESCRIPTION
  *    --------  ----------  ---------------  --------------------
  *     V1.0     2018-07-20   IS_CHENMANQIONG CREATION
  *     V1.2     2026-08-12   echizen_hua       抵充货款V1.2：W/E返回状态分支与驱动源/口径切换
  *     V1.2.1   2026-08-12   echizen_hua       修复公司缓存失败残留：OU/收款方法查找失败时清空缓存，防跨公司上下文污染
 *     V1.2.2   2026-08-12   echizen_hua       fail-closed 可读错误入 FND_MSG_PUB，保证并发请求 ERRBUF 可见原因
 *     V1.2.3   2026-08-12   echizen_hua       修复跨公司MO/AR上下文污染；ORA-00054锁竞争按可重试返回；RIH重复行仅处理最小接口行
 *     V1.3     2026-08-12   echizen_hua       抵充货款V1.3：部分抵充+增量处理+收款号递增后缀
 *     V1.3.2   2026-08-13   echizen_hua       已抵充额改SUM(AIP.AMOUNT)+发票过滤；锁后fail-closed回滚保存点；AR职责取FND_GLOBAL并在收款/虚拟支付后恢复
 *     V1.5     2026-08-19   echizen_hua       MAIN统一编排应付/预付路径并汇总返回状态
 *     V1.5.1   2026-08-19   echizen_hua       公司预校验异常消息入FND消息栈，确保ERRBUF保留具体原因
  *     V1.5.2   2026-09-16   echizen_hua       优化客户 BILL_TO 收单地点获取逻辑：优先取有效主地点，无主地点取最新地点兜底
  *     V1.6.2   2026-09-23   echizen_hua       优化金额一致性闸门错误提示：明确体现发票付款计划暂挂/冻结(HOLD_FLAG=Y)原因
  ===============================================================*/

  PROCEDURE MAIN(ERRBUF   OUT VARCHAR2,
                 RETCODE  OUT VARCHAR2,
                 P_COM    IN VARCHAR2,
                 P_PERIOD IN VARCHAR2);

  /* ===============================================================
  *    PROGRAM NAME:   PROCESS_PREPAY_REQUEST
  *    AUTHOR      :   echizen_hua
  *    DATE        :   2026-08-18
  *    PURPOSE     :   预付款申请抵充货款(DEDPAY)生成收款单与虚拟支付（V1.4 新增）。
  *                    与应付路径（PROCESS_REQUEST）并列的独立处理过程：
  *                    驱动源同为 CUX_PAYMENT_SCHEDULES.ATTRIBUTE2='DEDPAY'，
  *                    但经 CUX_CHECKS_REQUEST_H 中转关联 AP 预付发票
  *                    （CPS.EXPENSE_DOC_NUM=CRH.CHECK_REQUEST_NUMBER ->
  *                      CRH.EMS_CHECK_NUM=AIA.INVOICE_NUM, PREPAYMENT）。
  *                    应付路径代码不受影响（两路以内连接 RIH / CRH 天然隔离）。
  *    PARAMETER   :
                       OUT     ERRBUF              错误信息
  *                    OUT     RETCODE             返回标识（0正常，1警告，2错误）
                       IN      P_COM               公司编码（账套，可空=全部）
                       IN      P_PERIOD            期间 YYYY-MM（可空=全部）
  ===============================================================*/
  PROCEDURE PROCESS_PREPAY_REQUEST(ERRBUF   OUT VARCHAR2,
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
  REM 1.2      2026-08-12   echizen_hua       抵充货款V1.2：CPS驱动源+收款方法/客户编码/金额口径切换+AP发票虚拟支付(直插)+行级COMMIT续做
  REM 1.2.3    2026-08-12   echizen_hua       修复跨公司MO/AR上下文污染；ORA-00054锁竞争按可重试返回；RIH重复行仅处理最小接口行
  REM 1.3      2026-08-12   echizen_hua       抵充货款V1.3：支持部分抵充(本次抵充额≤AP未付，超额fail-closed)+增量幂等(扣已打标虚拟支付额)+收款号递增后缀
   REM 1.3.2    2026-08-13   echizen_hua       已抵充额改SUM(AIP.AMOUNT)+发票过滤；锁后fail-closed回滚保存点；AR职责取FND_GLOBAL并在收款/虚拟支付后恢复
  REM 1.3.3    2026-08-13   echizen_hua       ①GL_PERIOD加ADJUSTMENT_PERIOD_FLAG过滤；②VP锁定加HOLD_FLAG+正向行过滤；③收款号含反冲历史取最大序号；④ATTRIBUTE15限DEDPAY；⑤AP侧前置校验(PREPAY/DUE_DATE/银行账户)；⑥HFM SHORT_CODE加TRIM
  REM 1.4      2026-08-18   echizen_hua       预付抵充扩展：新增 PROCESS_PREPAY_REQUEST 独立过程(CPS驱动+CRH中转+只允许全额抵充+按DEDPAY打标判互斥)；PAY_DEDPAY_VIRTUAL_PAYMENT 增加可选参数 P_SCHEDULE_DOC_NUM(默认NULL,应付路径行为不变)；应付主流程代码零改动
  REM 1.5      2026-08-19   echizen_hua       MAIN统一编排应付/预付抵充；业务失败继续下一路径并返回警告1，仅ORA/公共环境异常返回错误2
  REM 1.5.1    2026-08-19   echizen_hua       公司预校验异常消息入FND消息栈，避免HANDLE_EXCEPTIONS覆盖具体原因
  REM 1.6      2026-08-25   echizen_hua       增加从映射表 CUX_VENDOR_CUSTOMER_MAP 按供应商名称兜底获取唯一客户编码逻辑
  REM 1.6.1    2026-08-26   echizen_hua       预付抵充生成收款单备注去掉预付二字，统一为'抵充货款：'
  REM 1.6.2    2026-09-23   echizen_hua       优化金额一致性闸门错误提示：细化发票付款计划暂挂/冻结(HOLD_FLAG=Y)原因与金额明细，消除模糊的超额报错
  REM 1.6.3    2026-09-24   echizen_hua       修复 CPS 计划抵充金额游标重复累加已被解冻更新行替代的历史初始冻结行 Bug，排除接口 ERROR 行
  REM 1.6.4    2026-11-04   echizen_hua       收款日期与发票/记账日期对齐：应付/预付两条路径 P_RECEIPT_DATE 统一改取 GL_DATE（虚拟支付日期仍取 CPS.DUE_DATE）
  REM 1.6.5    2026-12-01   echizen_hua       修复 PAY_DEDPAY_VIRTUAL_PAYMENT 仅按非冻结计划行余额更新发票头 PAYMENT_STATUS_FLAG 导致含冻结行时误置 Y 的 Bug；同步修正无可用行判断与日志剩余未付口径
  REM
  REM **************************************************************************/
  G_PKG_NAME  CONSTANT VARCHAR2(30) := 'CUX_REIMB_PAY_TO_REC_PKG';
  G_MRP_DEBUG CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('MRP_DEBUG'),
                                          'N'); --MRP：调试模型
  G_DEBUG     CONSTANT VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'),
                                          'N'); --FND：启用调试日志
  G_LOG_LEVEL CONSTANT NUMBER := FND_LOG.G_CURRENT_RUNTIME_LEVEL;

  G_USER_ID    NUMBER := FND_GLOBAL.USER_ID;
    -- V1.3.2 2026-08-13 改用会话全局职责，避免 Profile 取值与 APPS_INITIALIZE 不一致
    G_RESP_ID    NUMBER := FND_GLOBAL.RESP_ID;
    G_APPL_ID    NUMBER := FND_GLOBAL.RESP_APPL_ID;
  G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;

  G_LOGIN_ID   NUMBER := FND_GLOBAL.LOGIN_ID;
  L_PGM_APP_ID NUMBER := FND_GLOBAL.PROG_APPL_ID;
  L_PGM_ID     NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;
  -- V1.2 抵充货款虚拟支付相关常量（2026-08-12）
  G_DEDPAY_PAY_OK        CONSTANT VARCHAR2(30) := 'SUCCESS'; -- 虚拟支付成功状态（CUX_REIMB_INVOICE_H.DEDPAY_PAY_STATUS）
  G_DEDPAY_PAY_ERR       CONSTANT VARCHAR2(30) := 'ERROR'; -- 虚拟支付失败状态
  G_DEDPAY_PAY_PENDING   CONSTANT VARCHAR2(30) := 'PENDING'; -- V1.2.3 锁竞争可重试状态
  G_DEDPAY_PAY_MARK      CONSTANT VARCHAR2(40) := 'CUX_HEC_DEDPAY_VIRTUAL_PAYMENT'; -- AP_CHECKS_ALL.ATTRIBUTE_CATEGORY 防重标记
  G_DEDPAY_METHOD_SUFFIX CONSTANT VARCHAR2(30) := '_中台_抵充货款对冲'; -- 收款方法后缀（公司编码_中台_抵充货款对冲）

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

  /*============================================================================
  Procedure :  AP_ACCOUNTING_DEDPAY
  Purpose   :  为抵充货款虚拟支付补充付款会计事件（参照 CUX_PROCESS_DOC_HEC_CREDIT_ZERO_PKG 同类过程）。
               事件创建后付款行过账标志置 N，由标准 AP 过账流程生成总账凭证。
  ==============================================================================*/
  PROCEDURE AP_ACCOUNTING_DEDPAY(P_CHECK_ID IN NUMBER) IS
    L_ACCOUNTING_EVENT_ID NUMBER;
  BEGIN
    -- 1. 获取或创建付款历史上的会计事件 ID，保证付款行和付款历史使用同一事件。
    BEGIN
      SELECT ACCOUNTING_EVENT_ID
        INTO L_ACCOUNTING_EVENT_ID
        FROM AP_PAYMENT_HISTORY_ALL
       WHERE CHECK_ID = P_CHECK_ID
         AND TRANSACTION_TYPE = 'PAYMENT CREATED';
    EXCEPTION
        -- V1.3.2 2026-08-13 仅无事件时新建；其它异常不再吞掉后误插新事件
        WHEN NO_DATA_FOUND THEN
        SELECT AP.AP_ACCOUNTING_EVENTS_S.NEXTVAL
          INTO L_ACCOUNTING_EVENT_ID
          FROM DUAL;

        UPDATE AP_PAYMENT_HISTORY_ALL
           SET ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID
         WHERE CHECK_ID = P_CHECK_ID
           AND TRANSACTION_TYPE = 'PAYMENT CREATED';
    END;

    -- 2. 调用 AP 标准付款会计事件逻辑，并把事件 ID 回写到付款行。
    AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS(P_EVENT_TYPE       => 'PAYMENT CREATED',
                                                  P_CHECK_ID         => P_CHECK_ID,
                                                  P_EVENT_ID         => L_ACCOUNTING_EVENT_ID,
                                                  P_CALLING_SEQUENCE => 'CUX_REIMB_PAY_TO_REC_PKG.PAY_DEDPAY_VIRTUAL_PAYMENT');

    UPDATE AP.AP_INVOICE_PAYMENTS_ALL AIP
       SET AIP.ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID,
           AIP.ACCRUAL_POSTED_FLAG = 'N',
           AIP.CASH_POSTED_FLAG    = 'N',
           AIP.POSTED_FLAG         = 'N'
     WHERE AIP.CHECK_ID = P_CHECK_ID;
  END AP_ACCOUNTING_DEDPAY;

  /*============================================================================
  Procedure :  UPDATE_DEDPAY_STATUS
  Purpose   :  回写抵充货款虚拟支付处理结果到 CUX_REIMB_INVOICE_H 新增字段。
               只更新 DEDPAY_PAY_STATUS/DEDPAY_PAY_MSG，不覆盖收款请求回写的 ATTRIBUTE13~15。
  ==============================================================================*/
  PROCEDURE UPDATE_DEDPAY_STATUS(P_INVOICE_INTERFACE_ID IN NUMBER,
                                 P_STATUS               IN VARCHAR2,
                                   P_MSG                  IN VARCHAR2,
                                   P_ORG_ID               IN NUMBER) IS
  BEGIN
    UPDATE CUX_REIMB_INVOICE_H H
       SET H.DEDPAY_PAY_STATUS = P_STATUS,
           H.DEDPAY_PAY_MSG    = SUBSTRB(P_MSG, 1, 1000),
           H.LAST_UPDATE_DATE  = SYSDATE,
           H.LAST_UPDATED_BY   = G_USER_ID,
           H.LAST_UPDATE_LOGIN = G_LOGIN_ID
      WHERE H.INVOICE_INTERFACE_ID = P_INVOICE_INTERFACE_ID
        -- V1.3.2 2026-08-13 按接口行+公司编码双键回写，避免跨账套误更新
        AND H.ORG_ID = P_ORG_ID;

    LOG_MSG('抵充货款虚拟支付状态回写完成，INVOICE_INTERFACE_ID=' ||
            P_INVOICE_INTERFACE_ID || '，STATUS=' || P_STATUS ||
              '，ORG_ID=' || P_ORG_ID || '，影响行数=' || SQL%ROWCOUNT);
  END UPDATE_DEDPAY_STATUS;

  /*============================================================================
  Program Name:  PAY_DEDPAY_VIRTUAL_PAYMENT
  Author      :  echizen_hua
  Created     :  2026-08-12
  Purpose     :  抵充货款 AP 发票虚拟支付（直插 AP_CHECKS_ALL 与 AP_INVOICE_PAYMENTS_ALL）
  Parameters  :
       in   P_COMPANY_CODE         -- 公司编码（账套代码，用于银行账户名匹配与日志）
       in   P_INVOICE_NUM          -- 发票号（CUX_REIMB_INVOICE_H.INVOICE_NUM）
       in   P_ORG_ID               -- EBS OU（账套→OU 映射后的 ORGANIZATION_ID）
       in   P_CURRENCY_CODE        -- 收款币种，必须与 AP 发票币种一致
       in   P_DUE_DATE             -- 计划付款行日期（多计划行时调用方已取最早到期日）
       in   P_INVOICE_INTERFACE_ID -- 接口头 ID，写 AP_CHECKS_ALL.ATTRIBUTE3 追溯
       in   P_PAY_AMOUNT           -- 本次抵充虚拟支付金额
       out  X_STATUS               -- 处理状态（SUCCESS/PENDING/ERROR）
       out  X_MSG                  -- 处理信息
       in   P_SCHEDULE_DOC_NUM     -- V1.4 计划付款行单号（CPS.EXPENSE_DOC_NUM，默认 NULL 回落到 P_INVOICE_NUM）
  Return      :  无
  Description :  不产生真实资金流，使用账套级「公司编码虚拟银行-应收应付对冲」账户按计划行顺序
                 核销 AP 发票未付余额，更新计划行与发票头付款状态并创建会计事件。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.2      2026-08-12   echizen_hua       Creation：抵充货款 AP 发票虚拟支付
  V1.3      2026-08-12   echizen_hua       支持部分抵充与计划行按 DEDPAY 优先分摊
  V1.3.3    2026-08-13   echizen_hua       锁定计划行增加 AMOUNT_REMAINING > 0 与 HOLD_FLAG = 'N' 过滤
  V1.4      2026-08-18   echizen_hua       新增可选参数 P_SCHEDULE_DOC_NUM 兼容预付路径
  V1.6.5    2026-12-01   echizen_hua       更新头表 PAYMENT_STATUS_FLAG 改为全量重查 AP_PAYMENT_SCHEDULES_ALL（含冻结行/负向行），同步修正无可用行判断与剩余未付日志口径
  ==============================================================================*/
  PROCEDURE PAY_DEDPAY_VIRTUAL_PAYMENT(P_COMPANY_CODE         IN VARCHAR2,
                                       P_INVOICE_NUM          IN VARCHAR2,
                                       P_ORG_ID               IN NUMBER,
                                       P_CURRENCY_CODE        IN VARCHAR2,
                                       P_DUE_DATE             IN DATE,
                                       P_INVOICE_INTERFACE_ID IN NUMBER,
                                       P_PAY_AMOUNT           IN NUMBER,
                                       X_STATUS               OUT NOCOPY VARCHAR2,
                                       X_MSG                  OUT NOCOPY VARCHAR2,
                                       P_SCHEDULE_DOC_NUM     IN VARCHAR2 DEFAULT NULL) IS
    -- V1.4 计划付款行单号：默认回落到发票号，保持应付路径原行为不变
    L_SCHED_DOC_NUM VARCHAR2(240) := NVL(P_SCHEDULE_DOC_NUM, P_INVOICE_NUM);
    L_PAYMENT_DATE        DATE;
    L_INIT_STATUS         VARCHAR2(1);
    L_INIT_MSG            VARCHAR2(4000);
    L_INVOICE_ID          NUMBER;
    L_PREPAY_CNT          NUMBER;
    L_TOTAL_REMAINING     NUMBER;
    L_SET_OF_BOOKS_ID     NUMBER;
    L_BASE_CURRENCY_CODE  VARCHAR2(15);
    L_INVOICE_CURRENCY    VARCHAR2(15);
    L_EXCHANGE_RATE       NUMBER;
    L_EXCHANGE_RATE_TYPE  VARCHAR2(30);
    L_EXCHANGE_DATE       DATE;
    L_VENDOR_ID           NUMBER;
    L_VENDOR_SITE_ID      NUMBER;
    L_PARTY_ID            NUMBER;
    L_PARTY_SITE_ID       NUMBER;
    L_VENDOR_NAME         VARCHAR2(240);
    L_VENDOR_SITE_CODE    VARCHAR2(15);
    L_PAYMENT_METHOD_CODE VARCHAR2(30);
    L_LEGAL_ENTITY_ID     NUMBER;
    L_BANK_ACCOUNT_ID     NUMBER;
    L_BANK_ACCT_USE_ID    NUMBER;
    L_BANK_ACCOUNT_NAME   VARCHAR2(400);
    L_BANK_ACCOUNT_NUM    VARCHAR2(50);
    L_BANK_ACCOUNT_TYPE   VARCHAR2(50);
    L_PAYMENT_DOCUMENT_ID NUMBER;
    L_PAYMENT_DOC_CATEGORY VARCHAR2(32);
    L_PERIOD_NAME         VARCHAR2(30);
    L_CHECK_ID            NUMBER;
    L_CHECK_NUMBER        NUMBER;
    L_PAYMENT_ID          NUMBER;
    L_DOC_SEQUENCE_ID     NUMBER;
    L_DOC_SEQUENCE_NAME   VARCHAR2(30);
    L_DOC_SEQUENCE_VALUE  NUMBER;
    L_SQL                 VARCHAR2(4000);
    L_INVOICE_PAYMENT_ID  NUMBER;
    L_BASE_AMOUNT         NUMBER;
    TYPE TBL_NUM IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    L_PAY_NUMS   TBL_NUM;
    L_REMAININGS TBL_NUM;
    L_LOCK_BUSY  BOOLEAN; -- V1.2.3 付款计划行锁竞争标记（ORA-00054）
    -- V1.3 部分抵充金额变量（2026-08-12）
    L_PAY_AMOUNT   NUMBER; -- 本次抵充金额（计划聚合-已抵充，调用方决定，已通过闸门）
    L_ALLOC_AMOUNT NUMBER; -- 剩余待分摊金额（按计划行序号从小到大分摊）
    L_APPLY_AMOUNT NUMBER; -- 当前计划行实际核销金额
    -- V1.6.5 2026-12-01 整票全量付款计划行统计变量（含 HOLD_FLAG='Y' 冻结行与负向行）
    L_INV_ALL_REMAINING  NUMBER; -- 整票全量未付余额合计
    L_INV_HOLD_REMAINING NUMBER; -- 整票冻结计划行(HOLD_FLAG='Y')未付余额合计
    L_INV_UNPAID_CNT     NUMBER; -- 整票非零未付余额计划行数(ROUND(AMOUNT_REMAINING,2)<>0)
    L_NEW_INV_PAY_STATUS VARCHAR2(1); -- 更新后的发票头付款状态('Y'/'P')
  BEGIN
    -- 0. 过程内保存点：异常时回滚本次付款全部 DML，状态由调用方回写，重跑可续做。
    SAVEPOINT DEDPAY_VP_SP;
    X_STATUS := G_DEDPAY_PAY_ERR;
    X_MSG    := NULL;

    -- 1. 付款日期取计划付款行 DUE_DATE；为空无法确定 AP 期间，直接报可读错误。
    IF P_DUE_DATE IS NULL THEN
      X_MSG := '计划付款行日期(DUE_DATE)为空，无法确定虚拟支付日期，发票号=' || P_INVOICE_NUM;
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;
    L_PAYMENT_DATE := TRUNC(P_DUE_DATE);

    -- 2. 初始化 AP 职责/MO 多组织上下文，保证 AP 低层表写入在正确 OU 下执行。
    CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(P_ORG_ID        => P_ORG_ID,
                                                      X_RETURN_STATUS => L_INIT_STATUS,
                                                      X_MSG_DATA      => L_INIT_MSG);
    IF L_INIT_STATUS <> 'S' THEN
      X_MSG := '初始化 AP 职责失败，ORG_ID=' || P_ORG_ID || '，错误：' || L_INIT_MSG;
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    -- 3. 定位 AP 发票：优先 APS.ATTRIBUTE2 回链接口付款计划（SOURCE_ID 分段匹配、兼容 PLANNED_PAYMENT_ID），
    --    回链失败退回发票号+OU 兜底（方案文档 4.5 口径）。
    BEGIN
      SELECT MIN(APS.INVOICE_ID)
        INTO L_INVOICE_ID
        FROM CUX_PAYMENT_SCHEDULES CPS,
               AP_PAYMENT_SCHEDULES_ALL APS,
               AP_INVOICES_ALL AIA
       WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
           -- V1.4 计划行单号与 AP 发票号解耦：应付两者相同，预付前者为 CHECK_REQUEST_NUMBER
         AND CPS.EXPENSE_DOC_NUM = L_SCHED_DOC_NUM
         AND CPS.ORG_ID = TO_NUMBER(P_COMPANY_CODE)
         AND APS.ORG_ID = P_ORG_ID
           -- V1.3.2 2026-08-13 MIN+LIKE 回链同时约束发票号+OU，避免跨票误取最小 INVOICE_ID
           AND AIA.INVOICE_ID = APS.INVOICE_ID
           AND AIA.INVOICE_NUM = P_INVOICE_NUM
           AND AIA.ORG_ID = P_ORG_ID
           AND AIA.CANCELLED_DATE IS NULL
         AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID OR
              APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%' OR
              APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%' OR
              APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID OR
              APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID));
    EXCEPTION
      WHEN OTHERS THEN
        L_INVOICE_ID := NULL;
    END;

    IF L_INVOICE_ID IS NULL THEN
      BEGIN
        SELECT INVOICE_ID
          INTO L_INVOICE_ID
          FROM (SELECT AIA.INVOICE_ID
                  FROM AP_INVOICES_ALL AIA
                 WHERE AIA.INVOICE_NUM = P_INVOICE_NUM
                   AND AIA.ORG_ID = P_ORG_ID
                   AND AIA.CANCELLED_DATE IS NULL
                 ORDER BY AIA.INVOICE_ID DESC)
         WHERE ROWNUM = 1;
        LOG_MSG('抵充货款虚拟支付按 APS.ATTRIBUTE2 回链失败，退回发票号+OU 定位，发票号=' ||
                P_INVOICE_NUM || '，INVOICE_ID=' || L_INVOICE_ID);
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          X_MSG := '未找到 AP 发票（回链与发票号定位均失败），发票号=' || P_INVOICE_NUM ||
                   '，OU=' || P_ORG_ID;
          LOG_MSG(X_MSG);
            ROLLBACK TO DEDPAY_VP_SP;
          RETURN;
      END;
    END IF;

    -- 4. V1.3 部分抵充：是否已抵充由调用方按「计划聚合-已打标虚拟支付金额」判定，
    --    本次抵充金额非正视为无需支付，按完成处理（幂等跳过）。
    IF NVL(P_PAY_AMOUNT, 0) <= 0 THEN
      X_STATUS := G_DEDPAY_PAY_OK;
      X_MSG    := '本次抵充金额非正，无需虚拟支付，INVOICE_ID=' || L_INVOICE_ID ||
                  '，P_PAY_AMOUNT=' || NVL(TO_CHAR(P_PAY_AMOUNT), 'NULL');
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    -- 5. 锁定未付付款计划行；V1.2.3 锁竞争(ORA-00054)单独归类为可重试返回，
    --    不写 ERROR 状态、不与真实异常混淆；无待付行视为已付清，按完成处理。
    --    V1.3 部分抵充分摊顺序：优先核销 DEDPAY 计划行回链生成的付款计划行
    --    （APS.ATTRIBUTE2 匹配 CPS.SOURCE_ID），其余按 PAYMENT_NUM 升序补齐，
    --    避免部分抵充错抵原始非抵充计划行、打乱正常付款/HFM 的余额归属。
    --    V1.3.3 2026-08-13 过滤条件改为 > 0（排除负数余额贷项行）并加 HOLD_FLAG='N'
    --    排除 HEC 付款计划拆分产生的冻结行，防止误核销冻结行余额。
    L_LOCK_BUSY := FALSE;
    BEGIN
      SELECT APS.PAYMENT_NUM, APS.AMOUNT_REMAINING
        BULK COLLECT INTO L_PAY_NUMS, L_REMAININGS
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = L_INVOICE_ID
         AND NVL(APS.AMOUNT_REMAINING, 0) > 0
         AND NVL(APS.HOLD_FLAG, 'N') = 'N'
       ORDER BY CASE
                  WHEN EXISTS (SELECT 1
                                 FROM CUX_PAYMENT_SCHEDULES CPS
                                WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
                                  AND CPS.EXPENSE_DOC_NUM = L_SCHED_DOC_NUM
                                  AND CPS.ORG_ID = TO_NUMBER(P_COMPANY_CODE)
                                  AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID OR
                                       APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%' OR
                                       APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%' OR
                                       APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID OR
                                       APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID)))
                  THEN 0
                  ELSE 1
                END,
                APS.PAYMENT_NUM
         FOR UPDATE NOWAIT;
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE = -54 THEN
          L_LOCK_BUSY := TRUE;
        ELSE
          RAISE;
        END IF;
    END;

    IF L_LOCK_BUSY THEN
      X_STATUS := G_DEDPAY_PAY_PENDING; -- V1.2.3 锁竞争不计为失败，调用方按待重试处理
      X_MSG := '发票付款计划行正在被其他请求锁定，本次跳过，请稍后重试，发票号=' ||
               P_INVOICE_NUM;
      LOG_MSG(X_MSG);
        -- V1.3.2 2026-08-13 锁后 fail-closed 回滚保存点，释放 NOWAIT 行锁后再交给调用方 COMMIT
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    -- 5.0 V1.6.5 2026-12-01 无正向非冻结待付行时，全量重查整票计划行区分“真已付清”与“仍存在冻结/其他未付余额”
    IF L_PAY_NUMS.COUNT = 0 THEN
      SELECT NVL(SUM(NVL(APS.AMOUNT_REMAINING, 0)), 0),
             NVL(SUM(CASE
                       WHEN NVL(APS.HOLD_FLAG, 'N') = 'Y' THEN
                        NVL(APS.AMOUNT_REMAINING, 0)
                       ELSE
                        0
                     END),
                 0),
             COUNT(CASE
                     WHEN ROUND(NVL(APS.AMOUNT_REMAINING, 0), 2) <> 0 THEN
                      1
                   END)
        INTO L_INV_ALL_REMAINING,
             L_INV_HOLD_REMAINING,
             L_INV_UNPAID_CNT
        FROM AP_PAYMENT_SCHEDULES_ALL APS
       WHERE APS.INVOICE_ID = L_INVOICE_ID;

      IF L_INV_UNPAID_CNT = 0 AND ROUND(L_INV_ALL_REMAINING, 2) = 0 THEN
        X_STATUS := G_DEDPAY_PAY_OK;
        X_MSG    := 'AP 发票已付清，无需虚拟支付，INVOICE_ID=' || L_INVOICE_ID;
      ELSE
        X_STATUS := G_DEDPAY_PAY_ERR;
        X_MSG    := '无可用正向非冻结付款计划行，发票仍存在未付余额（整票未付=' ||
                    ROUND(L_INV_ALL_REMAINING, 2) ||
                    '，其中冻结未付=' || ROUND(L_INV_HOLD_REMAINING, 2) ||
                    '，未清零行数=' || L_INV_UNPAID_CNT ||
                    '），拒绝按已付清跳过，INVOICE_ID=' || L_INVOICE_ID;
      END IF;
      LOG_MSG(X_MSG);
      ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    L_TOTAL_REMAINING := 0;
    FOR I IN 1 .. L_PAY_NUMS.COUNT LOOP
      L_TOTAL_REMAINING := L_TOTAL_REMAINING + NVL(L_REMAININGS(I), 0);
    END LOOP;

    -- 5.1 抵充货款只处理正向待付余额，方向异常直接阻断，避免误清异常数据。
    IF ROUND(L_TOTAL_REMAINING, 2) <= 0 THEN
      X_MSG := '付款计划待付余额合计不为正，不能执行抵充货款虚拟支付，发票号=' ||
               P_INVOICE_NUM || '，合计=' || L_TOTAL_REMAINING;
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    -- 5.2 V1.3 部分抵充金额复核：本次抵充金额不得超过发票未付余额；
    --     超过拒绝支付（fail-closed），防止超额抵充造成单边多付；等于为全额、小于为部分。
    IF ROUND(NVL(P_PAY_AMOUNT, 0), 2) > ROUND(L_TOTAL_REMAINING, 2) THEN
      X_MSG := '虚拟支付金额超过 AP 未付余额，拒绝处理：本次抵充金额=' ||
               P_PAY_AMOUNT || '，AP 未付余额=' || L_TOTAL_REMAINING ||
               '，发票号=' || P_INVOICE_NUM;
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;
    L_PAY_AMOUNT := ROUND(NVL(P_PAY_AMOUNT, 0), 2);

    -- 6. 读取 AP 发票头、供应商与地点信息。
    SELECT AIA.SET_OF_BOOKS_ID,
           AIA.INVOICE_CURRENCY_CODE,
           AIA.EXCHANGE_RATE,
           AIA.EXCHANGE_RATE_TYPE,
           AIA.EXCHANGE_DATE,
           AIA.VENDOR_ID,
           AIA.VENDOR_SITE_ID,
           NVL(PV.PARTY_ID, AIA.PARTY_ID),
           NVL(PVSA.PARTY_SITE_ID, AIA.PARTY_SITE_ID),
           PV.VENDOR_NAME,
           PVSA.VENDOR_SITE_CODE,
           NVL(AIA.PAYMENT_METHOD_CODE, 'CHECK')
      INTO L_SET_OF_BOOKS_ID,
           L_INVOICE_CURRENCY,
           L_EXCHANGE_RATE,
           L_EXCHANGE_RATE_TYPE,
           L_EXCHANGE_DATE,
           L_VENDOR_ID,
           L_VENDOR_SITE_ID,
           L_PARTY_ID,
           L_PARTY_SITE_ID,
           L_VENDOR_NAME,
           L_VENDOR_SITE_CODE,
           L_PAYMENT_METHOD_CODE
      FROM AP_INVOICES_ALL AIA,
           PO_VENDORS PV,
           PO_VENDOR_SITES_ALL PVSA
     WHERE AIA.INVOICE_ID = L_INVOICE_ID
       AND AIA.VENDOR_ID = PV.VENDOR_ID(+)
       AND AIA.VENDOR_ID = PVSA.VENDOR_ID(+)
       AND AIA.VENDOR_SITE_ID = PVSA.VENDOR_SITE_ID(+)
       AND AIA.ORG_ID = PVSA.ORG_ID(+);

    -- 6.1 币种必须与收款一致，首版不支持跨币种虚拟支付。
    IF L_INVOICE_CURRENCY <> P_CURRENCY_CODE THEN
      X_MSG := 'AP 发票币种与收款币种不一致，不支持跨币种虚拟支付，发票币种=' ||
               L_INVOICE_CURRENCY || '，收款币种=' || P_CURRENCY_CODE ||
               '，发票号=' || P_INVOICE_NUM;
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    -- 6.2 存在未冲销预付款应用分配的发票不走抵充虚拟支付（同 CREDIT_ZERO 包口径）。
    SELECT COUNT(1)
      INTO L_PREPAY_CNT
      FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
     WHERE AID.INVOICE_ID = L_INVOICE_ID
       AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
       AND NVL(AID.REVERSAL_FLAG, 'N') = 'N';

    IF L_PREPAY_CNT > 0 THEN
      X_MSG := '发票存在预付款应用分配，禁止创建抵充货款虚拟支付，发票号=' ||
               P_INVOICE_NUM || '，PREPAY分配数=' || L_PREPAY_CNT;
      LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
      RETURN;
    END IF;

    -- 6.3 账套本位币（外币付款行基础金额折算用）。
    SELECT GSOB.CURRENCY_CODE
      INTO L_BASE_CURRENCY_CODE
      FROM GL_SETS_OF_BOOKS GSOB
     WHERE GSOB.SET_OF_BOOKS_ID = L_SET_OF_BOOKS_ID;

    -- 7. 虚拟银行账户三件套：CBA 有效 + CBAU AP 启用 + CE_PAYMENT_DOCUMENTS 类别固定 CHECK PAY；
    --    账户名按公司编码+「虚拟银行应收应付对冲」规范化匹配，币种精确区分（参照 CREDIT_ZERO 包）。
    BEGIN
      SELECT CBA.BANK_ACCOUNT_ID,
             CBAU.BANK_ACCT_USE_ID,
             CBA.BANK_ACCOUNT_NAME,
             CBA.BANK_ACCOUNT_NUM,
             CBA.BANK_ACCOUNT_TYPE,
             CPD.PAYMENT_DOCUMENT_ID,
             CPD.PAYMENT_DOC_CATEGORY
        INTO L_BANK_ACCOUNT_ID,
             L_BANK_ACCT_USE_ID,
             L_BANK_ACCOUNT_NAME,
             L_BANK_ACCOUNT_NUM,
             L_BANK_ACCOUNT_TYPE,
             L_PAYMENT_DOCUMENT_ID,
             L_PAYMENT_DOC_CATEGORY
        FROM CE_BANK_ACCOUNTS CBA,
             CE_BANK_ACCT_USES_ALL CBAU,
             CE_PAYMENT_DOCUMENTS CPD
       WHERE CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
         AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
         AND CBAU.ORG_ID = P_ORG_ID
         AND NVL(CBAU.AP_USE_ENABLE_FLAG, 'N') = 'Y'
         AND CBA.CURRENCY_CODE = L_INVOICE_CURRENCY
         AND REPLACE(TRANSLATE(CBA.BANK_ACCOUNT_NAME, 'X-_', 'X'), '帐', '账') =
             P_COMPANY_CODE || '虚拟银行应收应付对冲'
         AND CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
         AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
         AND CPD.INACTIVE_DATE IS NULL
         AND CPD.PAYMENT_DOC_CATEGORY = 'CHECK PAY';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        X_MSG := '未找到有效虚拟银行账户或付款文档，期望账户=' || P_COMPANY_CODE ||
                 '虚拟银行-应收应付对冲，币种=' || L_INVOICE_CURRENCY ||
                 '，ORG_ID=' || P_ORG_ID ||
                 '（需 CBA 有效+CBAU AP 启用+付款文档类别 CHECK PAY）';
        LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
        RETURN;
      WHEN TOO_MANY_ROWS THEN
        X_MSG := '虚拟银行账户或付款文档存在多条，无法确定唯一账户，期望账户=' || P_COMPANY_CODE ||
                 '虚拟银行-应收应付对冲，币种=' || L_INVOICE_CURRENCY ||
                 '，ORG_ID=' || P_ORG_ID;
        LOG_MSG(X_MSG);
        ROLLBACK TO DEDPAY_VP_SP;
        RETURN;
    END;

    LOG_MSG('抵充货款虚拟支付取用银行账户，BANK_ACCOUNT_ID=' || L_BANK_ACCOUNT_ID ||
            '，账户名=' || L_BANK_ACCOUNT_NAME || '，币种=' || L_INVOICE_CURRENCY);

    -- 8. 校验付款日期对应的 AP 会计期间已打开。
    --    V1.3.3 2026-08-13 加 ADJUSTMENT_PERIOD_FLAG='N' 排除调整期，
    --    避免12月付款日期同时命中正常期和调整期时 TOO_MANY_ROWS 误报"期间未打开"。
    BEGIN
      SELECT GPS.PERIOD_NAME
        INTO L_PERIOD_NAME
        FROM GL_PERIOD_STATUSES GPS,
             FND_APPLICATION FA
       WHERE GPS.SET_OF_BOOKS_ID = L_SET_OF_BOOKS_ID
         AND GPS.APPLICATION_ID = FA.APPLICATION_ID
         AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
         AND GPS.CLOSING_STATUS = 'O'
         AND NVL(GPS.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
         AND L_PAYMENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE;
    EXCEPTION
      WHEN OTHERS THEN
        X_MSG := '付款日期对应的 AP 会计期间未打开，PAYMENT_DATE=' ||
                 TO_CHAR(L_PAYMENT_DATE, 'YYYY-MM-DD') ||
                 '，SET_OF_BOOKS_ID=' || L_SET_OF_BOOKS_ID;
        LOG_MSG(X_MSG);
              ROLLBACK TO DEDPAY_VP_SP;
        RETURN;
    END;

    -- 9. 法人实体（AP_CHECKS_ALL 必填上下文）。
    SELECT HOU.DEFAULT_LEGAL_CONTEXT_ID
      INTO L_LEGAL_ENTITY_ID
      FROM HR_OPERATING_UNITS HOU
     WHERE HOU.ORGANIZATION_ID = P_ORG_ID;

    -- 10. 生成付款号、支票号、付款 ID 与单据序列（同 CREDIT_ZERO/AP_PAYMENT_TO_HFM 口径）。
    SELECT AP_CHECKS_S.NEXTVAL INTO L_CHECK_ID FROM DUAL;
    SELECT CUX_AP_CHECK_NUMBER_S.NEXTVAL INTO L_CHECK_NUMBER FROM DUAL;
    SELECT IBY_PAYMENTS_ALL_S.NEXTVAL INTO L_PAYMENT_ID FROM DUAL;

    IF L_PAYMENT_DOC_CATEGORY IS NOT NULL THEN
      SELECT MAX(DOC_SEQUENCE_ID)
        INTO L_DOC_SEQUENCE_ID
        FROM FND_DOC_SEQUENCE_ASSIGNMENTS FADS
       WHERE FADS.CATEGORY_CODE = L_PAYMENT_DOC_CATEGORY
         AND NVL(FADS.SET_OF_BOOKS_ID, L_SET_OF_BOOKS_ID) = L_SET_OF_BOOKS_ID
         AND NVL(FADS.METHOD_CODE, 'M') = 'M'
         AND L_PAYMENT_DATE BETWEEN FADS.START_DATE AND NVL(FADS.END_DATE, L_PAYMENT_DATE);
    END IF;

    IF L_DOC_SEQUENCE_ID IS NOT NULL THEN
      SELECT FDS.DB_SEQUENCE_NAME
        INTO L_DOC_SEQUENCE_NAME
        FROM FND_DOCUMENT_SEQUENCES FDS
       WHERE FDS.DOC_SEQUENCE_ID = L_DOC_SEQUENCE_ID;
    END IF;

    IF L_DOC_SEQUENCE_NAME IS NOT NULL THEN
      L_SQL := 'SELECT ' || L_DOC_SEQUENCE_NAME || '.NEXTVAL FROM DUAL';
      EXECUTE IMMEDIATE L_SQL INTO L_DOC_SEQUENCE_VALUE;
    END IF;

    -- 11. 插入付款头 AP_CHECKS_ALL；ATTRIBUTE_CATEGORY 打抵充货款标记，用于重复防护与审计。
    INSERT INTO AP_CHECKS_ALL
      (AMOUNT,
       CE_BANK_ACCT_USE_ID,
       BANK_ACCOUNT_NAME,
       CHECK_DATE,
       CHECK_ID,
       CHECK_NUMBER,
       CURRENCY_CODE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       PAYMENT_TYPE_FLAG,
       ADDRESS_LINE1,
       ADDRESS_LINE2,
       ADDRESS_LINE3,
       CHECKRUN_NAME,
       CHECK_FORMAT_ID,
       CHECK_STOCK_ID,
       CITY,
       COUNTRY,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATE_LOGIN,
       STATUS_LOOKUP_CODE,
       VENDOR_NAME,
       VENDOR_SITE_CODE,
       EXTERNAL_BANK_ACCOUNT_ID,
       ZIP,
       BANK_ACCOUNT_NUM,
       IBAN_NUMBER,
       BANK_ACCOUNT_TYPE,
       BANK_NUM,
       EXCHANGE_RATE,
       EXCHANGE_RATE_TYPE,
       EXCHANGE_DATE,
       BASE_AMOUNT,
       CHECK_VOUCHER_NUM,
       CLEARED_AMOUNT,
       CLEARED_DATE,
       DOC_CATEGORY_CODE,
       DOC_SEQUENCE_ID,
       DOC_SEQUENCE_VALUE,
       PROVINCE,
       RELEASED_DATE,
       RELEASED_BY,
       STATE,
       STOPPED_DATE,
       STOPPED_BY,
       VOID_DATE,
       ATTRIBUTE1,
       ATTRIBUTE2,
       ATTRIBUTE3,
       ATTRIBUTE_CATEGORY,
       DESCRIPTION,
       ORG_ID,
       PAYMENT_METHOD_CODE,
       PAYMENT_PROFILE_ID,
       PAYMENT_DOCUMENT_ID,
       PARTY_ID,
       PARTY_SITE_ID,
       VENDOR_ID,
       VENDOR_SITE_ID,
       LEGAL_ENTITY_ID,
       PAYMENT_ID,
       REMIT_TO_SUPPLIER_NAME,
       REMIT_TO_SUPPLIER_ID,
       REMIT_TO_SUPPLIER_SITE,
       REMIT_TO_SUPPLIER_SITE_ID)
    VALUES
      (L_PAY_AMOUNT,
       L_BANK_ACCT_USE_ID,
       L_BANK_ACCOUNT_NAME,
       L_PAYMENT_DATE,
       L_CHECK_ID,
       L_CHECK_NUMBER,
       L_INVOICE_CURRENCY,
       FND_GLOBAL.USER_ID,
       SYSDATE,
       'Q',
       NULL,
       NULL,
       NULL,
       'DEDPAY抵充货款虚拟支付-' || P_INVOICE_NUM,
       NULL,
       NULL,
       NULL,
       NULL,
       FND_GLOBAL.USER_ID,
       SYSDATE,
       FND_GLOBAL.LOGIN_ID,
       'NEGOTIABLE',
       L_VENDOR_NAME,
       L_VENDOR_SITE_CODE,
       NULL,
       NULL,
       L_BANK_ACCOUNT_NUM,
       NULL,
       L_BANK_ACCOUNT_TYPE,
       NULL,
       L_EXCHANGE_RATE,
       L_EXCHANGE_RATE_TYPE,
       L_EXCHANGE_DATE,
       CASE WHEN L_EXCHANGE_RATE IS NULL THEN NULL
            ELSE AP_UTILITIES_PKG.AP_ROUND_CURRENCY(L_PAY_AMOUNT * L_EXCHANGE_RATE,
                                                    L_BASE_CURRENCY_CODE) END,
       NULL,
       NULL,
       NULL,
       L_PAYMENT_DOC_CATEGORY,
       L_DOC_SEQUENCE_ID,
       L_DOC_SEQUENCE_VALUE,
       NULL,
       NULL,
       NULL,
       NULL,
       NULL,
       NULL,
       NULL,
       P_INVOICE_NUM,
       P_COMPANY_CODE,
       TO_CHAR(P_INVOICE_INTERFACE_ID),
       G_DEDPAY_PAY_MARK,
       '抵充货款虚拟支付',
       P_ORG_ID,
       L_PAYMENT_METHOD_CODE,
       141,
       L_PAYMENT_DOCUMENT_ID,
       L_PARTY_ID,
       L_PARTY_SITE_ID,
       L_VENDOR_ID,
       L_VENDOR_SITE_ID,
       L_LEGAL_ENTITY_ID,
       L_PAYMENT_ID,
       L_VENDOR_NAME,
       L_VENDOR_ID,
       L_VENDOR_SITE_CODE,
       L_VENDOR_SITE_ID);

    -- 12. 付款历史（PAYMENT CREATED），金额为本次抵充金额（V1.3 部分抵充）。
    AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY(X_CHECK_ID                    => L_CHECK_ID,
                                                 X_TRANSACTION_TYPE            => 'PAYMENT CREATED',
                                                 X_ACCOUNTING_DATE             => L_PAYMENT_DATE,
                                                 X_TRX_BANK_AMOUNT             => NULL,
                                                 X_ERRORS_BANK_AMOUNT          => NULL,
                                                 X_CHARGES_BANK_AMOUNT         => NULL,
                                                 X_BANK_CURRENCY_CODE          => NULL,
                                                 X_BANK_TO_BASE_XRATE_TYPE     => NULL,
                                                 X_BANK_TO_BASE_XRATE_DATE     => NULL,
                                                 X_BANK_TO_BASE_XRATE          => NULL,
                                                 X_TRX_PMT_AMOUNT              => L_PAY_AMOUNT,
                                                 X_ERRORS_PMT_AMOUNT           => NULL,
                                                 X_CHARGES_PMT_AMOUNT          => NULL,
                                                 X_PMT_CURRENCY_CODE           => L_INVOICE_CURRENCY,
                                                 X_PMT_TO_BASE_XRATE_TYPE      => L_EXCHANGE_RATE_TYPE,
                                                 X_PMT_TO_BASE_XRATE_DATE      => NVL(L_EXCHANGE_DATE, L_PAYMENT_DATE),
                                                 X_PMT_TO_BASE_XRATE           => L_EXCHANGE_RATE,
                                                 X_TRX_BASE_AMOUNT             => CASE WHEN L_EXCHANGE_RATE IS NULL THEN NULL
                                                                                       ELSE AP_UTILITIES_PKG.AP_ROUND_CURRENCY(L_PAY_AMOUNT * L_EXCHANGE_RATE,
                                                                                                                               L_BASE_CURRENCY_CODE) END,
                                                 X_ERRORS_BASE_AMOUNT          => NULL,
                                                 X_CHARGES_BASE_AMOUNT         => NULL,
                                                 X_MATCHED_FLAG                => NULL,
                                                 X_REV_PMT_HIST_ID             => NULL,
                                                 X_CREATION_DATE               => SYSDATE,
                                                 X_CREATED_BY                  => FND_GLOBAL.USER_ID,
                                                 X_LAST_UPDATE_DATE            => SYSDATE,
                                                 X_LAST_UPDATED_BY             => FND_GLOBAL.USER_ID,
                                                 X_LAST_UPDATE_LOGIN           => FND_GLOBAL.LOGIN_ID,
                                                 X_PROGRAM_UPDATE_DATE         => NULL,
                                                 X_PROGRAM_APPLICATION_ID      => NULL,
                                                 X_PROGRAM_ID                  => NULL,
                                                 X_REQUEST_ID                  => FND_GLOBAL.CONC_REQUEST_ID,
                                                 X_CALLING_SEQUENCE            => 'CUX_REIMB_PAY_TO_REC_PKG.PAY_DEDPAY_VIRTUAL_PAYMENT',
                                                 X_ACCOUNTING_EVENT_ID         => NULL,
                                                 X_ORG_ID                      => P_ORG_ID,
                                                 X_INVOICE_ADJUSTMENT_EVENT_ID => NULL);

    -- 13. V1.3 部分抵充：按 PAYMENT_NUM 升序分摊本次抵充金额逐行写付款行；
    --     行核销完毕余额清零置 'Y'，部分核销行保留余额置 'P'（余额仍可继续付款）。
    L_ALLOC_AMOUNT := L_PAY_AMOUNT;
    FOR I IN 1 .. L_PAY_NUMS.COUNT LOOP
      -- 13.1 分摊金额用尽即停止分摊。
      EXIT WHEN ROUND(L_ALLOC_AMOUNT, 2) <= 0;

      -- 13.2 本行核销金额 = MIN(行未付余额, 剩余可分摊金额)。
      L_APPLY_AMOUNT := LEAST(NVL(L_REMAININGS(I), 0), L_ALLOC_AMOUNT);

      SELECT AP_INVOICE_PAYMENTS_S.NEXTVAL
        INTO L_INVOICE_PAYMENT_ID
        FROM DUAL;

      -- 13.3 基础金额按发票汇率折算（本位币时与付款金额一致）。
      IF L_EXCHANGE_RATE IS NULL THEN
        L_BASE_AMOUNT := L_APPLY_AMOUNT;
      ELSE
        L_BASE_AMOUNT := AP_UTILITIES_PKG.AP_ROUND_CURRENCY(L_APPLY_AMOUNT * L_EXCHANGE_RATE,
                                                            L_BASE_CURRENCY_CODE);
      END IF;

      INSERT INTO AP_INVOICE_PAYMENTS_ALL
        (ACCOUNTING_DATE,
         ACCRUAL_POSTED_FLAG,
         AMOUNT,
         CASH_POSTED_FLAG,
         CHECK_ID,
         INVOICE_ID,
         INVOICE_PAYMENT_ID,
         LAST_UPDATED_BY,
         LAST_UPDATE_DATE,
         PAYMENT_NUM,
         PERIOD_NAME,
         POSTED_FLAG,
         SET_OF_BOOKS_ID,
         CREATED_BY,
         CREATION_DATE,
         EXCHANGE_DATE,
         EXCHANGE_RATE,
         EXCHANGE_RATE_TYPE,
         GAIN_CODE_COMBINATION_ID,
         LOSS_CODE_COMBINATION_ID,
         INVOICE_BASE_AMOUNT,
         PAYMENT_BASE_AMOUNT,
         FUTURE_PAY_CODE_COMBINATION_ID,
         REVERSAL_FLAG,
         ORG_ID)
      VALUES
        (L_PAYMENT_DATE,
         'N',
         L_APPLY_AMOUNT,
         'N',
         L_CHECK_ID,
         L_INVOICE_ID,
         L_INVOICE_PAYMENT_ID,
         FND_GLOBAL.USER_ID,
         SYSDATE,
         L_PAY_NUMS(I),
         L_PERIOD_NAME,
         'N',
         L_SET_OF_BOOKS_ID,
         FND_GLOBAL.USER_ID,
         SYSDATE,
         L_EXCHANGE_DATE,
         L_EXCHANGE_RATE,
         L_EXCHANGE_RATE_TYPE,
         NULL,
         NULL,
         L_BASE_AMOUNT,
         L_BASE_AMOUNT,
         NULL,
         'N',
         P_ORG_ID);

      -- 13.4 扣减计划行余额：全额核销置 'Y'，部分核销置 'P' 保留余额。
      UPDATE AP_PAYMENT_SCHEDULES_ALL APS
         SET APS.AMOUNT_REMAINING          = APS.AMOUNT_REMAINING - L_APPLY_AMOUNT,
             APS.DISCOUNT_AMOUNT_REMAINING = CASE
               WHEN ROUND(APS.AMOUNT_REMAINING - L_APPLY_AMOUNT, 2) = 0 THEN 0
               ELSE APS.DISCOUNT_AMOUNT_REMAINING
             END,
             APS.PAYMENT_STATUS_FLAG       = CASE
               WHEN ROUND(APS.AMOUNT_REMAINING - L_APPLY_AMOUNT, 2) = 0 THEN 'Y'
               ELSE 'P'
             END,
             APS.LAST_UPDATE_DATE          = SYSDATE,
             APS.LAST_UPDATED_BY           = FND_GLOBAL.USER_ID,
             APS.CHECKRUN_ID               = NULL
       WHERE APS.INVOICE_ID = L_INVOICE_ID
         AND APS.PAYMENT_NUM = L_PAY_NUMS(I);

      -- 13.5 扣减待分摊金额，继续下一计划行。
      L_ALLOC_AMOUNT := L_ALLOC_AMOUNT - L_APPLY_AMOUNT;
    END LOOP;

    -- 13.6 V1.6.5 2026-12-01 全量重查该发票所有付款计划行余额（含 HOLD_FLAG='Y' 冻结行及负向行），
    --      避免分批解冻抵充时因只按非冻结余额判断而将发票头误置为 'Y'；
    --      按 ROUND(AMOUNT_REMAINING, 2) <> 0 判定未清零行，兼容拆行归零(GROSS=0,REM=0,HOLD=Y,FLAG=N)的历史冻结行。
    SELECT NVL(SUM(NVL(APS.AMOUNT_REMAINING, 0)), 0),
           NVL(SUM(CASE
                     WHEN NVL(APS.HOLD_FLAG, 'N') = 'Y' THEN
                      NVL(APS.AMOUNT_REMAINING, 0)
                     ELSE
                      0
                   END),
               0),
           COUNT(CASE
                   WHEN ROUND(NVL(APS.AMOUNT_REMAINING, 0), 2) <> 0 THEN
                    1
                 END)
      INTO L_INV_ALL_REMAINING,
           L_INV_HOLD_REMAINING,
           L_INV_UNPAID_CNT
      FROM AP_PAYMENT_SCHEDULES_ALL APS
     WHERE APS.INVOICE_ID = L_INVOICE_ID;

    IF L_INV_UNPAID_CNT = 0 AND ROUND(L_INV_ALL_REMAINING, 2) = 0 THEN
      L_NEW_INV_PAY_STATUS := 'Y';
    ELSE
      L_NEW_INV_PAY_STATUS := 'P';
    END IF;

    -- 14. V1.6.5 更新发票已付金额与头表付款状态：
    --     仅当整票所有付款计划行（含冻结行与负向行）均已清零时置 'Y' 关闭发票；
    --     只要整票仍有未付计划行（包括 HOLD_FLAG='Y' 冻结行或非冻结余额行）均置 'P'。
    LOG_MSG('更新 AP 发票头付款状态：INVOICE_ID=' || L_INVOICE_ID ||
            '，本次抵充金额=' || L_PAY_AMOUNT ||
            '，整票剩余未付=' || ROUND(L_INV_ALL_REMAINING, 2) ||
            '，其中冻结未付=' || ROUND(L_INV_HOLD_REMAINING, 2) ||
            '，未清零计划行数=' || L_INV_UNPAID_CNT ||
            '，目标PAYMENT_STATUS_FLAG=' || L_NEW_INV_PAY_STATUS);

    UPDATE AP_INVOICES_ALL AIA
       SET AIA.AMOUNT_PAID         = NVL(AIA.AMOUNT_PAID, 0) + L_PAY_AMOUNT,
           AIA.PAYMENT_STATUS_FLAG = L_NEW_INV_PAY_STATUS,
           AIA.LAST_UPDATE_DATE    = SYSDATE,
           AIA.LAST_UPDATED_BY     = FND_GLOBAL.USER_ID
     WHERE AIA.INVOICE_ID = L_INVOICE_ID;

    -- 15. 创建付款会计事件（过账标志置 N，由标准 AP 过账生成总账凭证）。
    AP_ACCOUNTING_DEDPAY(L_CHECK_ID);

    X_STATUS := G_DEDPAY_PAY_OK;
    X_MSG    := '虚拟支付创建成功，CHECK_ID=' || L_CHECK_ID ||
                '，CHECK_NUMBER=' || L_CHECK_NUMBER ||
                '，抵充金额=' || L_PAY_AMOUNT ||
                '，发票剩余未付=' || ROUND(L_INV_ALL_REMAINING, 2) ||
                CASE
                  WHEN ROUND(L_INV_HOLD_REMAINING, 2) <> 0 THEN
                   '（其中冻结未付=' || ROUND(L_INV_HOLD_REMAINING, 2) || '）'
                  ELSE
                   ''
                END;
    LOG_MSG(X_MSG);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO DEDPAY_VP_SP;
      X_STATUS := G_DEDPAY_PAY_ERR;
      X_MSG    := '虚拟支付处理异常，发票号=' || P_INVOICE_NUM || '，错误：' || SQLERRM;
      LOG_MSG(X_MSG || '，Backtrace=' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
  END PAY_DEDPAY_VIRTUAL_PAYMENT;

  ----------------------------------------------------------------------
  --- Package name      ： PROCESS_REQUEST
  --- Purpose           ： 抵充货款(DEDPAY)报销单生成收款单请求主处理方法（V1.2 重写，2026-08-12；V1.3 部分抵充，2026-08-12）
  ---                    1) 驱动源定死 CUX_PAYMENT_SCHEDULES.ATTRIBUTE2='DEDPAY'，
  ---                       经 EXPENSE_DOC_NUM=INVOICE_NUM AND ORG_ID 关联
  ---                       CUX_REIMB_INVOICE_H 取头信息与状态回写目标行；
  ---                    2) 收款方法为 <公司编码>_中台_抵充货款对冲，客户编码取
  ---                       AP_INVOICES_ALL.ATTRIBUTE15；V1.3 本次收款金额=计划聚合-
  ---                       已收款合计（首次为票号，增量票号加 -序号 后缀）；
  ---                    3) 金额一致性闸门（V1.3 fail-closed）：本次抵充金额（计划聚合-
  ---                       已打标虚拟支付额）≤AP 未付金额，等于全额/小于部分抵充，
  ---                       超额整票拒绝；
  ---                    4) 收款成功后调用 PAY_DEDPAY_VIRTUAL_PAYMENT 按本次抵充金额
  ---                       执行 AP 发票虚拟支付（按计划行分摊部分核销），状态统一
  ---                       回写 CUX_REIMB_INVOICE_H 新增字段；
  ---                    5) 处理起始日期由 Profile CUX_HEC_DEDPAY_START_DATE 闸门控制
  ---                       （fail-closed，不回退全量处理）；
  ---                    6) 行级保存点+行级 COMMIT：失败行不影响成功行，重跑可续做
  ---                       （行为变更：由基线整批末尾统一 COMMIT 改为逐行 COMMIT）。
  --- PARAMETERS:
  --- NAME                   TYPE                               DESC
  --- P_INIT_MSG_LIST        VARCHAR2
  --- P_COMMIT               VARCHAR2
  --- X_RETURN_STATUS        VARCHAR2                           S 全部成功/W 部分失败/E 全部失败/U 环境错误
  --- X_MSG_COUNT            NUMBER
  --- X_MSG_DATA             VARCHAR2
  --- P_COM                  VARCHAR2                           公司编码（账套代码），空=全部
  --- P_PERIOD               VARCHAR2                           期间 YYYY-MM，空=全部
  --- Create by         ：   ECHIZEN
  --- Creation date     ：   20170110
  --- Last Create by    ：   echizen_hua
  --- Last creation date：   2026-08-12
  --- Update History    ：   2026-08-19 V1.5.1 公司预校验异常消息入FND消息栈
  ---                        2026-08-25 V1.6 增加从映射表 CUX_VENDOR_CUSTOMER_MAP 按供应商名称兜底获取唯一客户编码逻辑
  ---                        2026-09-24 V1.6.3 修复 CPS 计划抵充金额游标重复累加已被解冻更新行替代的历史初始冻结行 Bug，排除接口 ERROR 行
  ---                        2026-11-04 V1.6.4 收款日期改取 RIH.GL_DATE，与 P_GL_DATE 对齐
  -----------------------------------------------------------------------
  PROCEDURE PROCESS_REQUEST(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                            P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                            X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                            X_MSG_COUNT     OUT NOCOPY NUMBER,
                            X_MSG_DATA      OUT NOCOPY VARCHAR2,
                            P_COM           IN VARCHAR2,
                            P_PERIOD        IN VARCHAR2) IS
    L_API_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST';

    -- 处理起始日期闸门（Profile CUX_HEC_DEDPAY_START_DATE，游标打开前必须解析成功）
    L_START_DATE DATE;

    -- 1. 驱动源：DEDPAY 计划付款行按发票聚合（金额 SUM、日期取最早）；
    --    RIH 提供头信息与状态回写目标行。V1.3 重跑过滤口径：
    --    a) 收款未成功（ATTRIBUTE13<>'S'），或已进入 DEDPAY 新逻辑
    --       （DEDPAY_PAY_STATUS 非空，含 SUCCESS，供续做与增量）；
    --    b) 存在尚未虚拟支付的计划抵充金额（计划聚合 > 已打标非作废
    --       虚拟支付合计），支持部分抵充与分批增量；
    --    存量 ATTRIBUTE13='S' 且状态为空的旧逻辑数据不纳入。
    CURSOR CUR_DATA IS
      SELECT RIH.INVOICE_INTERFACE_ID,
             RIH.INVOICE_NUM,
             RIH.ORG_ID,
             RIH.ENTERED_CURRENCY_CODE,
             RIH.INVOICE_DATE,
             RIH.GL_DATE,
             RIH.DESCRIPTION,
             RIH.ATTRIBUTE10           RIH_ATTRIBUTE10,
             NVL(RIH.ATTRIBUTE13, '#') REC_STATUS,
             PS.SCHEDULE_PAY_AMOUNT,
             PS.SCHEDULE_DUE_DATE,
             -- V1.3 本发票已完成抵充金额：打标非作废虚拟支付合计（增量判定）
             -- V1.3.2 2026-08-13 改按付款行金额汇总并按发票号过滤，避免一张支票核多张发票时金额翻倍
             NVL((SELECT SUM(AIP.AMOUNT)
                    FROM AP_CHECKS_ALL AC,
                         AP_INVOICE_PAYMENTS_ALL AIP
                   WHERE AC.ATTRIBUTE_CATEGORY = G_DEDPAY_PAY_MARK
                     AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
                     AND AC.ATTRIBUTE1 = RIH.INVOICE_NUM
                     AND AC.ATTRIBUTE2 = TO_CHAR(RIH.ORG_ID)
                    AND AIP.CHECK_ID = AC.CHECK_ID
                    AND EXISTS
                  (SELECT 1
                           FROM AP_INVOICES_ALL AIA
                          WHERE AIA.INVOICE_ID = AIP.INVOICE_ID
                            AND AIA.INVOICE_NUM = RIH.INVOICE_NUM
                            AND AIA.CANCELLED_DATE IS NULL)), 0) PAID_VP_AMOUNT,
             -- V1.2.3 RIH 同发票号+OU 重复行防重：仅 RN=1（最小接口行）参与处理
             ROW_NUMBER() OVER (PARTITION BY RIH.INVOICE_NUM, RIH.ORG_ID
                                ORDER BY RIH.INVOICE_INTERFACE_ID) RN
        FROM (SELECT CPS.EXPENSE_DOC_NUM,
                     CPS.ORG_ID,
                     -- 1.1 V1.6.3 2026-09-24 聚合计划抵充金额：排除接口报错行及已被解冻更新行替代的历史初始冻结行
                     SUM(CPS.PAYMENT_AMOUNT) SCHEDULE_PAY_AMOUNT,
                     MIN(CPS.DUE_DATE)       SCHEDULE_DUE_DATE
                FROM CUX_PAYMENT_SCHEDULES CPS
               WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
                 -- 1.2 排除接口处理失败行，避免重推异常流水影响金额计算
                 AND NVL(CPS.INT_STATUS, 'COMPLETED') <> 'ERROR'
                 -- 1.3 排除已被后续解冻更新行(UPDATE_FLAG=Y)替代的历史初始冻结行(UPDATE_FLAG=N & FROZEN_FLAG=Y)，防止金额成倍累加
                 AND NOT (CPS.UPDATE_FLAG = 'N' AND NVL(CPS.FROZEN_FLAG, 'N') = 'Y'
                          AND EXISTS (SELECT 1
                                        FROM CUX_PAYMENT_SCHEDULES CPS2
                                       WHERE CPS2.EXPENSE_DOC_NUM = CPS.EXPENSE_DOC_NUM
                                         AND CPS2.ORG_ID = CPS.ORG_ID
                                         AND CPS2.ATTRIBUTE2 = 'DEDPAY'
                                         AND CPS2.UPDATE_FLAG = 'Y'
                                         AND NVL(CPS2.INT_STATUS, 'COMPLETED') <> 'ERROR'))
               GROUP BY CPS.EXPENSE_DOC_NUM, CPS.ORG_ID) PS,
             CUX_REIMB_INVOICE_H RIH
       WHERE RIH.INVOICE_NUM = PS.EXPENSE_DOC_NUM
         AND RIH.ORG_ID = PS.ORG_ID
         AND RIH.ORG_ID = NVL(P_COM, RIH.ORG_ID)
         AND TO_CHAR(RIH.GL_DATE, 'YYYY-MM') =
             NVL(P_PERIOD, TO_CHAR(RIH.GL_DATE, 'YYYY-MM'))
         AND RIH.GL_DATE >= L_START_DATE
         AND (NVL(RIH.ATTRIBUTE13, '#') <> 'S'
              OR RIH.DEDPAY_PAY_STATUS IS NOT NULL)
         AND PS.SCHEDULE_PAY_AMOUNT >
             -- V1.3.2 2026-08-13 重跑过滤与游标已抵充额同一口径：付款行金额+本发票过滤
             NVL((SELECT SUM(AIP.AMOUNT)
                    FROM AP_CHECKS_ALL AC,
                         AP_INVOICE_PAYMENTS_ALL AIP
                   WHERE AC.ATTRIBUTE_CATEGORY = G_DEDPAY_PAY_MARK
                     AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
                     AND AC.ATTRIBUTE1 = RIH.INVOICE_NUM
                     AND AC.ATTRIBUTE2 = TO_CHAR(RIH.ORG_ID)
                    AND AIP.CHECK_ID = AC.CHECK_ID
                    AND EXISTS
                  (SELECT 1
                           FROM AP_INVOICES_ALL AIA
                          WHERE AIA.INVOICE_ID = AIP.INVOICE_ID
                            AND AIA.INVOICE_NUM = RIH.INVOICE_NUM
                            AND AIA.CANCELLED_DATE IS NULL)), 0);

    TYPE TBL_DATA IS TABLE OF CUR_DATA%ROWTYPE INDEX BY PLS_INTEGER;

    T_DATA TBL_DATA;

    L_PROFILE_STR VARCHAR2(100); -- Profile 原始字符串

    L_RECEIPT_METHODS_NAME AR_RECEIPT_METHODS.NAME%TYPE; -- 收款方法名（公司编码_中台_抵充货款对冲）
    L_RECEIPT_METHODS_ID   NUMBER; -- 收款方法 ID
    -- 收款信息的弹性域（沿用基线口径）
    L_ATTRIBUTE_REC AR_RECEIPT_API_PUB.ATTRIBUTE_REC_TYPE;

    L_COMPANY_CODE   VARCHAR2(30); -- 按行由 RIH.ORG_ID 转换的公司编码
    L_CACHED_COMPANY VARCHAR2(30); -- 已缓存 OU/收款方法对应的公司编码（防跨公司残留）
    L_OU_ID          NUMBER; -- 账套→OU 映射后的 ORGANIZATION_ID
    L_CUSTOMER_CODE  AR_CUSTOMERS.CUSTOMER_NUMBER%TYPE; -- 客户编码（AP_INVOICES_ALL.ATTRIBUTE15）
    L_VENDOR_NAME    PO_VENDORS.VENDOR_NAME%TYPE; -- AP 发票供应商名称（用于映射表匹配）
    L_AP_INVOICE_ID      NUMBER; -- 定位到的 AP 发票 ID
    L_AP_REMAINING       NUMBER; -- AP 发票非冻结可用未付金额（仅含正向待付+非冻结行，V1.3.3）
    L_AP_HOLD_AMOUNT     NUMBER; -- AP 发票正向暂挂/冻结未付金额（HOLD_FLAG='Y'，V1.6.2）
    L_AP_TOTAL_REMAINING NUMBER; -- AP 发票正向总未付金额（含冻结+非冻结，V1.6.2）
    L_GATE_FAIL_MSG      VARCHAR2(1000); -- 金额一致性闸门失败信息
    -- V1.3.3 AP 侧前置校验变量（PREPAY/DUE_DATE/币种/银行账户，前置到收款创建之前）
    L_PRE_PREPAY_CNT NUMBER;   -- 前置 PREPAY 检查计数
    L_PRE_DUE_DATE   DATE;     -- 前置 DUE_DATE（来自游标 SCHEDULE_DUE_DATE）
    L_PRE_BANK_ID    NUMBER;   -- 前置银行账户 ID 探测（仅存在性校验）
    -- V1.3 部分抵充/增量处理变量（2026-08-12）
    L_PAID_VP_AMOUNT  NUMBER; -- 本发票已完成抵充金额（打标非作废虚拟支付合计）
    L_THIS_VP_AMOUNT  NUMBER; -- 本次抵充金额（计划聚合-已抵充）
    L_RECEIVED_AMOUNT NUMBER; -- 本发票已收款合计（本方法下票号[-后缀]收款）
    L_REC_COUNT       NUMBER; -- 历史收款最大序号（含已反冲，V1.3.3；-1 表示无任何历史收款）
    L_THIS_REC_AMOUNT NUMBER; -- 本次应收款金额（计划聚合-已收款）
    L_RECEIPT_NUMBER  AR_CASH_RECEIPTS_ALL.RECEIPT_NUMBER%TYPE; -- 本次收款单号
    L_REMITTANCE_BANK_ACCOUNT_ID NUMBER; -- AR 收款银行账户
    L_SITE_USE_ID    NUMBER; -- 客户 BILL_TO 地点
    L_CASH_RECEIPT_ID NUMBER; -- CREATE_CASH 创建的收款 ID
    L_API_STATUS     VARCHAR2(30); -- CREATE_CASH 返回状态
    L_API_MSG_COUNT  NUMBER;
    L_API_MSG_DATA   VARCHAR2(32000);
    L_REC_OK         BOOLEAN; -- 本行收款是否就绪（历史已成功或本次创建成功）
    L_ROW_ERR        VARCHAR2(1000); -- 本行收款阶段失败信息
    L_VP_STATUS      VARCHAR2(30); -- 虚拟支付返回状态
    L_VP_MSG         VARCHAR2(4000); -- 虚拟支付返回信息
    L_MSG_DATA       VARCHAR2(32000);

    L_TOTAL_CNT NUMBER := 0; -- 处理总行数
    L_OK_CNT    NUMBER := 0; -- 收款+虚拟支付全部成功
    L_WARN_CNT  NUMBER := 0; -- 收款成功但虚拟支付失败/待补
    L_ERR_CNT   NUMBER := 0; -- 闸门/收款阶段失败
  BEGIN
    -- 初始化处理方法返回状态
    X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;

    -- 收款信息的弹性域
    L_ATTRIBUTE_REC.ATTRIBUTE1 := '0'; -- 现金流量
    L_ATTRIBUTE_REC.ATTRIBUTE2 := '1002'; -- 事业部

    -- 1. 处理起始日期闸门：Profile CUX_HEC_DEDPAY_START_DATE，fail-closed，不回退全量处理。
    L_PROFILE_STR := FND_PROFILE.VALUE('CUX_HEC_DEDPAY_START_DATE');
    IF L_PROFILE_STR IS NULL THEN
      X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
      X_MSG_COUNT     := 1;
      X_MSG_DATA      := 'Profile CUX_HEC_DEDPAY_START_DATE 未设置，无法确定处理起始日期，本请求不做全量处理（fail-closed），请先在 SITE 级设值（格式 YYYY-MM-DD）';
      LOG_MSG(X_MSG_DATA);
      -- V1.2.2 2026-08-12 可读错误入消息列表，保证并发请求 ERRBUF/界面可见原因
      FND_MSG_PUB.ADD_EXC_MSG(P_PKG_NAME       => G_PKG_NAME,
                              P_PROCEDURE_NAME => L_API_NAME,
                              P_ERROR_TEXT     => SUBSTRB(X_MSG_DATA, 1, 240));
      RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END IF;

    -- 1.1 格式非法同样 fail-closed，直接可读报错退出。
    BEGIN
      L_START_DATE := TO_DATE(L_PROFILE_STR, 'YYYY-MM-DD');
    EXCEPTION
      WHEN OTHERS THEN
        X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
        X_MSG_COUNT     := 1;
        X_MSG_DATA      := 'Profile CUX_HEC_DEDPAY_START_DATE 格式非法（应为 YYYY-MM-DD），当前值=' ||
                           L_PROFILE_STR;
        LOG_MSG(X_MSG_DATA);
        -- V1.2.2 2026-08-12 同上：格式非法的可读错误入消息列表
        FND_MSG_PUB.ADD_EXC_MSG(P_PKG_NAME       => G_PKG_NAME,
                                P_PROCEDURE_NAME => L_API_NAME,
                                P_ERROR_TEXT     => SUBSTRB(X_MSG_DATA, 1, 240));
        RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END;
    LOG_MSG('处理起始日期闸门：CUX_HEC_DEDPAY_START_DATE=' ||
            TO_CHAR(L_START_DATE, 'YYYY-MM-DD'));

    -- 2. 指定公司参数时预校验账套→OU 映射（沿用基线“公司找不到”报错口径）。
    IF P_COM IS NOT NULL THEN
      BEGIN
        SELECT HOU.ORGANIZATION_ID
          INTO L_OU_ID
          FROM HR_OPERATING_UNITS HOU
         WHERE HOU.SHORT_CODE = P_COM;
      EXCEPTION
        WHEN OTHERS THEN
          X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
          X_MSG_COUNT     := 1;
          X_MSG_DATA      := P_COM || '公司找不到';
          LOG_MSG(X_MSG_DATA);
          -- 2.1 公共环境错误在抛出前写入消息栈，避免异常处理覆盖具体公司原因。
          FND_MSG_PUB.ADD_EXC_MSG(P_PKG_NAME       => G_PKG_NAME,
                                  P_PROCEDURE_NAME => L_API_NAME,
                                  P_ERROR_TEXT     => SUBSTRB(X_MSG_DATA, 1, 240));
          RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END;
    END IF;

    -- 3. 打开游标，批量获取聚合后的待处理数据。
    OPEN CUR_DATA;
    FETCH CUR_DATA BULK COLLECT
      INTO T_DATA;
    CLOSE CUR_DATA;

    LOG_MSG('抵充货款本次取到待处理发票 ' || T_DATA.COUNT || ' 行（P_COM=' ||
            NVL(P_COM, '全部') || '，P_PERIOD=' || NVL(P_PERIOD, '全部') || '）');

    -- 4. 逐行处理：闸门→收款→虚拟支付，行级保存点与行级 COMMIT。
    FOR IDX IN 1 .. T_DATA.COUNT LOOP
      -- 4.0.1 V1.2.3 重复接口行防重：同发票号+OU 仅处理最小 INVOICE_INTERFACE_ID 行，
      --       其余跳过且不写状态（数据清理后重跑自愈）。
      IF T_DATA(IDX).RN > 1 THEN
        LOG_MSG('跳过重复接口行：INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM ||
                '，ORG_ID=' || T_DATA(IDX).ORG_ID ||
                '，INVOICE_INTERFACE_ID=' || T_DATA(IDX).INVOICE_INTERFACE_ID);
        CONTINUE;
      END IF;

      SAVEPOINT DEDPAY_ROW_SP;

      L_ROW_ERR       := NULL;
      L_GATE_FAIL_MSG := NULL;
      L_REC_OK        := FALSE;
      L_COMPANY_CODE  := TO_CHAR(T_DATA(IDX).ORG_ID);

      -- 4.1 行级变量复位：禁止带上一行残留值继续调用 API（基线缺陷修复）。
      L_CUSTOMER_CODE              := NULL;
      L_VENDOR_NAME                := NULL;
      L_AP_INVOICE_ID              := NULL;
      L_AP_REMAINING               := NULL;
      L_AP_HOLD_AMOUNT             := NULL;
      L_AP_TOTAL_REMAINING         := NULL;
      L_REMITTANCE_BANK_ACCOUNT_ID := NULL;
      L_SITE_USE_ID                := NULL;
      L_CASH_RECEIPT_ID            := NULL;
      -- V1.3 行级复位：部分抵充/增量处理变量
      L_PAID_VP_AMOUNT             := NULL;
      L_THIS_VP_AMOUNT             := NULL;
      L_RECEIVED_AMOUNT            := NULL;
      L_REC_COUNT                  := NULL;
      L_THIS_REC_AMOUNT            := NULL;
      L_RECEIPT_NUMBER             := NULL;
      -- V1.3.3 行级复位：AP 侧前置校验变量
      L_PRE_PREPAY_CNT             := NULL;
      L_PRE_DUE_DATE               := NULL;
      L_PRE_BANK_ID                := NULL;

      LOG_MSG('开始处理抵充货款：INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM ||
              '，公司=' || L_COMPANY_CODE || '，计划行金额=' ||
              T_DATA(IDX).SCHEDULE_PAY_AMOUNT || '，INVOICE_INTERFACE_ID=' ||
              T_DATA(IDX).INVOICE_INTERFACE_ID);

      -- 4.2 驱动源标识不一致日志：CPS 为 DEDPAY 但 RIH.ATTRIBUTE10 不是时，
      --     按 CPS 驱动源照常处理（方案 4.1.1 第 2 条）。
      IF NVL(T_DATA(IDX).RIH_ATTRIBUTE10, '#') <> 'DEDPAY' THEN
        LOG_MSG('标识不一致：CPS.ATTRIBUTE2=DEDPAY 但 RIH.ATTRIBUTE10=' ||
                NVL(T_DATA(IDX).RIH_ATTRIBUTE10, 'NULL') ||
                '，按 CPS 驱动源继续处理，INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM);
      END IF;

      -- 4.3 账套→OU 映射与收款方法（按公司编码缓存，公司变化时重新获取）。
      IF L_ROW_ERR IS NULL AND
         (L_CACHED_COMPANY IS NULL OR L_CACHED_COMPANY <> L_COMPANY_CODE) THEN
        -- 4.3.1 OU 映射
        BEGIN
          SELECT HOU.ORGANIZATION_ID
            INTO L_OU_ID
            FROM HR_OPERATING_UNITS HOU
           WHERE HOU.SHORT_CODE = L_COMPANY_CODE;
        EXCEPTION
          WHEN OTHERS THEN
            L_OU_ID          := NULL;
            -- V1.2.1 2026-08-12 查找失败必须清空公司缓存，防止后续已缓存公司的行
            -- 跳过重查而复用被污染的 OU/收款方法上下文（跨公司错定位防护）。
            L_CACHED_COMPANY := NULL;
            L_ROW_ERR := '公司 ' || L_COMPANY_CODE ||
                         ' 无 OU 映射（HR_OPERATING_UNITS.SHORT_CODE 无此记录），无法定位 AP 发票';
            LOG_MSG(L_ROW_ERR);
        END;

        -- 4.3.2 收款方法（公司编码_中台_抵充货款对冲），找不到按预期报错
        IF L_ROW_ERR IS NULL THEN
          L_RECEIPT_METHODS_NAME := L_COMPANY_CODE || G_DEDPAY_METHOD_SUFFIX;
          BEGIN
            SELECT RMA.RECEIPT_METHOD_ID
              INTO L_RECEIPT_METHODS_ID
              FROM AR_RECEIPT_METHODS RMA
             WHERE RMA.NAME = L_RECEIPT_METHODS_NAME;
          EXCEPTION
            WHEN OTHERS THEN
              L_RECEIPT_METHODS_ID := NULL;
              -- V1.2.1 2026-08-12 同上：失败行清空 OU 与公司缓存，避免失败公司的
              -- OU 残留给后续缓存命中行造成跨公司上下文污染。
              L_OU_ID              := NULL;
              L_CACHED_COMPANY     := NULL;
              L_ROW_ERR            := '收款方法:' || L_RECEIPT_METHODS_NAME || ' 没有找到';
              LOG_MSG(L_ROW_ERR);
          END;
        END IF;

        -- 4.3.3 两者均成功后更新缓存，避免跨公司残留；任一查找失败已在分支内清空缓存
        IF L_ROW_ERR IS NULL THEN
          L_CACHED_COMPANY := L_COMPANY_CODE;
        END IF;
      END IF;

      -- 4.4 定位 AP 发票：优先 APS.ATTRIBUTE2 回链（HEC SOURCE_ID 分段匹配、
      --     兼容 PLANNED_PAYMENT_ID），回链失败退回发票号+OU 兜底（方案 4.5）。
      IF L_ROW_ERR IS NULL THEN
        BEGIN
          SELECT MIN(APS.INVOICE_ID)
            INTO L_AP_INVOICE_ID
            FROM CUX_PAYMENT_SCHEDULES CPS,
                  AP_PAYMENT_SCHEDULES_ALL APS,
                  AP_INVOICES_ALL AIA
           WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
             AND CPS.EXPENSE_DOC_NUM = T_DATA(IDX).INVOICE_NUM
             AND CPS.ORG_ID = T_DATA(IDX).ORG_ID
             AND APS.ORG_ID = L_OU_ID
              -- V1.3.2 2026-08-13 MIN+LIKE 回链同时约束发票号+OU，避免跨票误取最小 INVOICE_ID
              AND AIA.INVOICE_ID = APS.INVOICE_ID
              AND AIA.INVOICE_NUM = T_DATA(IDX).INVOICE_NUM
              AND AIA.ORG_ID = L_OU_ID
              AND AIA.CANCELLED_DATE IS NULL
             AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID OR
                 APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%' OR
                 APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%' OR
                 APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID OR
                 APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID));
        EXCEPTION
          WHEN OTHERS THEN
            L_AP_INVOICE_ID := NULL;
        END;

        -- 4.4.1 发票号+OU 兜底定位
        IF L_AP_INVOICE_ID IS NULL THEN
          BEGIN
            SELECT INVOICE_ID
              INTO L_AP_INVOICE_ID
              FROM (SELECT AIA.INVOICE_ID
                      FROM AP_INVOICES_ALL AIA
                     WHERE AIA.INVOICE_NUM = T_DATA(IDX).INVOICE_NUM
                       AND AIA.ORG_ID = L_OU_ID
                       AND AIA.CANCELLED_DATE IS NULL
                     ORDER BY AIA.INVOICE_ID DESC)
             WHERE ROWNUM = 1;
            LOG_MSG('APS.ATTRIBUTE2 回链失败，按发票号+OU 兜底定位，INVOICE_NUM=' ||
                    T_DATA(IDX).INVOICE_NUM || '，INVOICE_ID=' || L_AP_INVOICE_ID);
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              L_ROW_ERR := '未找到 AP 发票（回链与发票号兜底均失败），INVOICE_NUM=' ||
                           T_DATA(IDX).INVOICE_NUM || '，OU=' || L_OU_ID;
              LOG_MSG(L_ROW_ERR);
          END;
        END IF;
      END IF;

      -- 4.5 客户编码：第一层优先读取 AP_INVOICES_ALL.ATTRIBUTE15；
      --     若获取不到（为空或历史噪声值），进入第二层：按 AP 发票供应商名称在 CUX_VENDOR_CUSTOMER_MAP 查找唯一客户编码。
      --     若获取不到或获取多条，均报错不再往下处理。
      --     V1.3.3 2026-08-13 过滤 ATTRIBUTE15 历史噪声值 '0'（该列自 2014 年起
      --     存在值为 '0' 的 LM/J 系列历史数据，非真实客户编码）。
      --     注意：不能按 ATTRIBUTE10='DEDPAY' 过滤——路径二「前期发票」的
      --     ATTRIBUTE10 是 INTERFACE/NULL 而非 DEDPAY，加该条件会误跳过全部路径二行。
      IF L_ROW_ERR IS NULL THEN
        -- 4.5.1 第一层：读取 AP 发票头 ATTRIBUTE15
        BEGIN
          SELECT AIA.ATTRIBUTE15
            INTO L_CUSTOMER_CODE
            FROM AP_INVOICES_ALL AIA
           WHERE AIA.INVOICE_ID = L_AP_INVOICE_ID;
        EXCEPTION
          WHEN OTHERS THEN
            L_CUSTOMER_CODE := NULL;
        END;

        -- 4.5.2 噪声值归一：'0' 及纯零串不是有效客户编码，按未维护处理
        IF L_CUSTOMER_CODE IS NOT NULL AND
           TRIM(TRANSLATE(L_CUSTOMER_CODE, '0', ' ')) IS NULL THEN
          LOG_MSG('AP 发票 ATTRIBUTE15 为历史噪声值(' || L_CUSTOMER_CODE ||
                  ')，尝试从映射表获取客户编码，INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM);
          L_CUSTOMER_CODE := NULL;
        END IF;

        -- 4.5.3 第二层：发票头 ATTRIBUTE15 获取不到时，从 CUX_VENDOR_CUSTOMER_MAP 按供应商名称查找
        IF L_CUSTOMER_CODE IS NULL THEN
          BEGIN
            SELECT PV.VENDOR_NAME
              INTO L_VENDOR_NAME
              FROM AP_INVOICES_ALL AIA,
                   PO_VENDORS      PV
             WHERE AIA.INVOICE_ID = L_AP_INVOICE_ID
               AND AIA.VENDOR_ID = PV.VENDOR_ID;
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              L_VENDOR_NAME := NULL;
            WHEN OTHERS THEN
              L_VENDOR_NAME := NULL;
          END;

          IF L_VENDOR_NAME IS NULL THEN
            L_ROW_ERR := 'AP 发票客户编码(ATTRIBUTE15)为空，且未找到 AP 发票对应的供应商名称，无法从映射表获取客户编码，INVOICE_NUM=' ||
                         T_DATA(IDX).INVOICE_NUM;
            LOG_MSG(L_ROW_ERR);
          ELSE
            BEGIN
              SELECT MAP.CUSTOMER_NUMBER
                INTO L_CUSTOMER_CODE
                FROM CUX_VENDOR_CUSTOMER_MAP MAP
               WHERE MAP.VENDOR_NAME = L_VENDOR_NAME;
              LOG_MSG('从映射表 CUX_VENDOR_CUSTOMER_MAP 获取到客户编码：' || L_CUSTOMER_CODE ||
                      '（供应商名称=' || L_VENDOR_NAME || '，INVOICE_NUM=' ||
                      T_DATA(IDX).INVOICE_NUM || '）');
            EXCEPTION
              WHEN NO_DATA_FOUND THEN
                L_ROW_ERR := 'AP 发票客户编码(ATTRIBUTE15)为空，且根据供应商名称【' || L_VENDOR_NAME ||
                             '】在映射表 CUX_VENDOR_CUSTOMER_MAP 中未找到对应的客户编码，INVOICE_NUM=' ||
                             T_DATA(IDX).INVOICE_NUM;
                LOG_MSG(L_ROW_ERR);
              WHEN TOO_MANY_ROWS THEN
                L_ROW_ERR := 'AP 发票客户编码(ATTRIBUTE15)为空，且根据供应商名称【' || L_VENDOR_NAME ||
                             '】在映射表 CUX_VENDOR_CUSTOMER_MAP 中找到多条客户编码映射，无法确定唯一客户，INVOICE_NUM=' ||
                             T_DATA(IDX).INVOICE_NUM;
                LOG_MSG(L_ROW_ERR);
              WHEN OTHERS THEN
                L_ROW_ERR := 'AP 发票客户编码(ATTRIBUTE15)为空，从映射表 CUX_VENDOR_CUSTOMER_MAP 获取客户编码异常: ' ||
                             SQLERRM || '，INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM;
                LOG_MSG(L_ROW_ERR);
            END;
          END IF;
        END IF;

        -- 4.5.4 客户主数据有效性校验
        IF L_ROW_ERR IS NULL AND L_CUSTOMER_CODE IS NOT NULL THEN
          BEGIN
            SELECT AC.CUSTOMER_NUMBER
              INTO L_CUSTOMER_CODE
              FROM AR_CUSTOMERS AC
             WHERE AC.CUSTOMER_NUMBER = L_CUSTOMER_CODE;
          EXCEPTION
            WHEN OTHERS THEN
              L_ROW_ERR := '客户编码为:' || L_CUSTOMER_CODE || ' 找不到客户';
              LOG_MSG(L_ROW_ERR);
          END;
        END IF;
      END IF;

      -- 4.6 V1.3 本次抵充金额计算：计划聚合 - 本发票已虚拟支付的抵充金额；
      --     聚合为 NULL 无法确定抵充金额按闸门失败；本次金额非正（并发或付款
      --     作废导致）记日志跳过、不回写状态。
      IF L_ROW_ERR IS NULL AND T_DATA(IDX).SCHEDULE_PAY_AMOUNT IS NULL THEN
        L_GATE_FAIL_MSG := '计划付款行金额聚合为 NULL，无法确定抵充金额，INVOICE_NUM=' ||
                           T_DATA(IDX).INVOICE_NUM;
        LOG_MSG(L_GATE_FAIL_MSG);
      ELSIF L_ROW_ERR IS NULL THEN
        L_PAID_VP_AMOUNT := NVL(T_DATA(IDX).PAID_VP_AMOUNT, 0);
        L_THIS_VP_AMOUNT := ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT -
                                  L_PAID_VP_AMOUNT, 2);
        IF L_THIS_VP_AMOUNT <= 0 THEN
          LOG_MSG('本发票无待处理抵充金额（可能并发处理或付款已作废），跳过：INVOICE_NUM=' ||
                  T_DATA(IDX).INVOICE_NUM || '，计划聚合=' ||
                  T_DATA(IDX).SCHEDULE_PAY_AMOUNT || '，已抵充=' ||
                  L_PAID_VP_AMOUNT);
          CONTINUE;
        END IF;
        LOG_MSG('本次抵充金额计算：INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM ||
                '，计划聚合=' || T_DATA(IDX).SCHEDULE_PAY_AMOUNT ||
                '，已抵充=' || L_PAID_VP_AMOUNT ||
                '，本次抵充金额=' || L_THIS_VP_AMOUNT);
      END IF;

        -- 4.6.1 V1.3.2 2026-08-13 无待处理抵充金额的跳过行不计处理总数
        L_TOTAL_CNT := L_TOTAL_CNT + 1;

      -- 4.7 金额一致性闸门（V1.3 部分抵充，fail-closed）：本次抵充金额不得超过
      --     AP 未付金额（仅计正向待付+非冻结行，与 VP 锁定口径一致）；
      --     相等为全额抵充、小于为部分抵充（允许）、大于整票拒绝。
      --     V1.3.3 2026-08-13 AP_REMAINING 过滤口径与 VP 锁定游标对齐（> 0 且 HOLD_FLAG='N'）。
      --     V1.6.2 2026-09-23 优化错误提示：细化发票付款计划暂挂/冻结(HOLD_FLAG='Y')原因与金额明细。
      IF L_ROW_ERR IS NULL AND L_GATE_FAIL_MSG IS NULL THEN
        BEGIN
          -- 4.7.0 一次性统计正向非冻结、正向暂挂冻结(HOLD_FLAG='Y')及正向总未付金额
          SELECT NVL(SUM(CASE WHEN NVL(APS.HOLD_FLAG, 'N') = 'N' THEN APS.AMOUNT_REMAINING ELSE 0 END), 0),
                 NVL(SUM(CASE WHEN NVL(APS.HOLD_FLAG, 'N') = 'Y' THEN APS.AMOUNT_REMAINING ELSE 0 END), 0),
                 NVL(SUM(APS.AMOUNT_REMAINING), 0)
            INTO L_AP_REMAINING,
                 L_AP_HOLD_AMOUNT,
                 L_AP_TOTAL_REMAINING
            FROM AP_PAYMENT_SCHEDULES_ALL APS
           WHERE APS.INVOICE_ID = L_AP_INVOICE_ID
             AND APS.ORG_ID = L_OU_ID
             AND NVL(APS.AMOUNT_REMAINING, 0) > 0;

          -- 4.7.1 闸门校验：若本次计划抵充金额超出正向非冻结可用余额，按原因细化报错
          IF ROUND(L_THIS_VP_AMOUNT, 2) > ROUND(L_AP_REMAINING, 2) THEN
            -- 4.7.1.1 场景A：总未付金额充足，但因存在暂挂冻结(HOLD_FLAG=Y)导致非冻结可用不足
            IF NVL(L_AP_HOLD_AMOUNT, 0) > 0 AND ROUND(L_THIS_VP_AMOUNT, 2) <= ROUND(L_AP_TOTAL_REMAINING, 2) THEN
              L_GATE_FAIL_MSG := '金额一致性闸门拦截（发票付款计划存在暂挂/冻结），整票拒绝：本次计划抵充金额=' ||
                                 L_THIS_VP_AMOUNT ||
                                 '，AP非冻结可用未付金额=' || L_AP_REMAINING ||
                                 '，AP暂挂冻结未付金额=' || L_AP_HOLD_AMOUNT ||
                                 '（总未付=' || L_AP_TOTAL_REMAINING || '）' ||
                                 '，因发票付款计划处于暂挂/冻结状态(HOLD_FLAG=Y)无法抵充，请检查费控端或EBS付款计划暂挂原因' ||
                                 '，INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM;
            -- 4.7.1.2 场景B：既有暂挂冻结金额，且总未付金额亦不足抵充金额
            ELSIF NVL(L_AP_HOLD_AMOUNT, 0) > 0 THEN
              L_GATE_FAIL_MSG := '金额一致性闸门失败（超额抵充且发票存在暂挂/冻结），整票拒绝：本次计划抵充金额=' ||
                                 L_THIS_VP_AMOUNT ||
                                 '，AP非冻结可用未付金额=' || L_AP_REMAINING ||
                                 '，AP暂挂冻结未付金额=' || L_AP_HOLD_AMOUNT ||
                                 '（总未付=' || L_AP_TOTAL_REMAINING || '）' ||
                                 '，超额=' || ROUND(L_THIS_VP_AMOUNT - L_AP_REMAINING, 2) ||
                                 '，发票存在暂挂/冻结(HOLD_FLAG=Y)且可用金额不足' ||
                                 '，INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM;
            -- 4.7.1.3 场景C：无任何暂挂冻结，纯粹是AP未付金额不足（超额抵充）
            ELSE
              L_GATE_FAIL_MSG := '金额一致性闸门失败（超额抵充），整票拒绝：本次计划抵充金额=' ||
                                 L_THIS_VP_AMOUNT || '，AP 未付金额（正向非冻结）=' ||
                                 L_AP_REMAINING || '，超额=' ||
                                 ROUND(L_THIS_VP_AMOUNT - L_AP_REMAINING, 2) ||
                                 '，INVOICE_NUM=' || T_DATA(IDX).INVOICE_NUM;
            END IF;
            LOG_MSG(L_GATE_FAIL_MSG);
          END IF;
        EXCEPTION
          WHEN OTHERS THEN
            -- 4.7.2 查询异常记录日志并报错阻断
            L_GATE_FAIL_MSG := '金额一致性闸门查询失败：' || SQLERRM || '，INVOICE_NUM=' ||
                               T_DATA(IDX).INVOICE_NUM;
            LOG_MSG(L_GATE_FAIL_MSG);
        END;
      END IF;

      -- 4.7.1 V1.3.3 2026-08-13 AP 侧前置校验（在收款创建之前执行，防止 AR/AP 单边挂账）：
      --   校验 PREPAY 分配、DUE_DATE、AP 银行账户三件套和币种，永久性失败条件提前阻断，
      --   避免收款已 COMMIT 但虚拟支付永久失败导致无法自愈的单边挂账。
      IF L_ROW_ERR IS NULL AND L_GATE_FAIL_MSG IS NULL THEN
        -- a) DUE_DATE 非空（虚拟支付必须，无法确定 AP 期间）
        IF T_DATA(IDX).SCHEDULE_DUE_DATE IS NULL THEN
          L_GATE_FAIL_MSG := 'AP 侧前置校验失败：计划付款行 DUE_DATE 为空，无法确定虚拟支付期间，INVOICE_NUM=' ||
                             T_DATA(IDX).INVOICE_NUM;
          LOG_MSG(L_GATE_FAIL_MSG);
        END IF;
      END IF;

      IF L_ROW_ERR IS NULL AND L_GATE_FAIL_MSG IS NULL THEN
        -- b) PREPAY 分配检查（永久性失败，不应在收款之后才发现）
        BEGIN
          SELECT COUNT(1) INTO L_PRE_PREPAY_CNT
            FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
           WHERE AID.INVOICE_ID = L_AP_INVOICE_ID
             AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
             AND NVL(AID.REVERSAL_FLAG, 'N') = 'N';
        EXCEPTION
          WHEN OTHERS THEN L_PRE_PREPAY_CNT := 0;
        END;
        IF NVL(L_PRE_PREPAY_CNT, 0) > 0 THEN
          L_GATE_FAIL_MSG := 'AP 侧前置校验失败：发票存在预付款应用分配(PREPAY)，禁止创建虚拟支付，INVOICE_NUM=' ||
                             T_DATA(IDX).INVOICE_NUM || '，PREPAY分配数=' || L_PRE_PREPAY_CNT;
          LOG_MSG(L_GATE_FAIL_MSG);
        END IF;
      END IF;

      IF L_ROW_ERR IS NULL AND L_GATE_FAIL_MSG IS NULL THEN
        -- c) AP 虚拟银行账户三件套存在性检查（预检，不取具体字段，失败可读报错）
        BEGIN
          SELECT CBA.BANK_ACCOUNT_ID INTO L_PRE_BANK_ID
            FROM CE_BANK_ACCOUNTS CBA,
                 CE_BANK_ACCT_USES_ALL CBAU,
                 CE_PAYMENT_DOCUMENTS CPD
           WHERE CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
             AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
             AND CBAU.ORG_ID = L_OU_ID
             AND NVL(CBAU.AP_USE_ENABLE_FLAG, 'N') = 'Y'
             AND CBA.CURRENCY_CODE = T_DATA(IDX).ENTERED_CURRENCY_CODE
             AND REPLACE(TRANSLATE(CBA.BANK_ACCOUNT_NAME, 'X-_', 'X'), '帐', '账') =
                 L_COMPANY_CODE || '虚拟银行应收应付对冲'
             AND CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
             AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
             AND CPD.INACTIVE_DATE IS NULL
             AND CPD.PAYMENT_DOC_CATEGORY = 'CHECK PAY'
             AND ROWNUM = 1;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            L_GATE_FAIL_MSG := 'AP 侧前置校验失败：未找到有效虚拟银行账户或付款文档，期望账户=' ||
                               L_COMPANY_CODE || '虚拟银行-应收应付对冲，币种=' ||
                               T_DATA(IDX).ENTERED_CURRENCY_CODE ||
                               '（需 CBA 有效+CBAU AP 启用+付款文档类别 CHECK PAY），INVOICE_NUM=' ||
                               T_DATA(IDX).INVOICE_NUM;
            LOG_MSG(L_GATE_FAIL_MSG);
          WHEN OTHERS THEN NULL; -- 探测异常不阻断，真正执行时再处理
        END;
      END IF;

      -- 4.8 分支处理：闸门失败只回写虚拟支付状态字段（不动收款状态）；
      --     收款准备阶段失败回写收款状态字段；均回滚本行 DML、即时提交、继续下一行。
      IF L_GATE_FAIL_MSG IS NOT NULL THEN
        ROLLBACK TO DEDPAY_ROW_SP;
        UPDATE_DEDPAY_STATUS(P_INVOICE_INTERFACE_ID => T_DATA(IDX).INVOICE_INTERFACE_ID,
                             P_STATUS               => G_DEDPAY_PAY_ERR,
                              P_MSG                  => L_GATE_FAIL_MSG,
                              P_ORG_ID               => T_DATA(IDX).ORG_ID);
        COMMIT;
        L_ERR_CNT := L_ERR_CNT + 1;
      ELSIF L_ROW_ERR IS NOT NULL THEN
        ROLLBACK TO DEDPAY_ROW_SP;
        UPDATE CUX_REIMB_INVOICE_H RIH
           SET RIH.ATTRIBUTE13       = 'E',
               RIH.ATTRIBUTE14       = SUBSTRB(L_ROW_ERR, 1, 150),
               RIH.ATTRIBUTE15       = G_REQUEST_ID,
               RIH.LAST_UPDATE_DATE  = SYSDATE,
               RIH.LAST_UPDATED_BY   = G_USER_ID,
               RIH.LAST_UPDATE_LOGIN = G_LOGIN_ID
         WHERE RIH.INVOICE_INTERFACE_ID = T_DATA(IDX).INVOICE_INTERFACE_ID
           AND RIH.ORG_ID = T_DATA(IDX).ORG_ID;
        COMMIT;
        L_ERR_CNT := L_ERR_CNT + 1;
      ELSE
        -- 4.9 创建收款（V1.3）：本次收款金额 = 计划聚合 - 本发票已收款合计；
        --     首次抵充收款号为发票号，增量抵充用「发票号-序号」后缀防重号混淆。
          -- 4.9.0 V1.3.2 2026-08-13 进入收款阶段前先恢复并发原职责+本行 OU，
          --       避免上一行虚拟支付切走 AP 职责后，本行漏恢复或仅在 THIS_REC>0 时恢复。
          FND_GLOBAL.APPS_INITIALIZE(USER_ID      => G_USER_ID,
                                     RESP_ID      => G_RESP_ID,
                                     RESP_APPL_ID => G_APPL_ID);
          MO_GLOBAL.INIT('M');
          MO_GLOBAL.SET_POLICY_CONTEXT('S', L_OU_ID);

        IF L_ROW_ERR IS NULL THEN
          -- 4.9.0a 统计本发票在本收款方法下的收款情况：
          --   L_RECEIVED_AMOUNT：未冲销收款金额合计（用于计算本次应收款金额）
          --   L_REC_COUNT      ：所有历史收款的最大序号（含已冲销，用于生成不重号的收款号）
          -- V1.3.3 2026-08-13 拆分两个查询：金额只统计有效收款；序号取含反冲的最大值，
          --   防止首次收款被反冲后 COUNT=0 导致重跑生成相同收款号冲突。
          BEGIN
            SELECT NVL(SUM(CASE WHEN CR.REVERSAL_DATE IS NULL
                                 AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                                THEN CR.AMOUNT ELSE 0 END), 0),
                   -- 取所有历史收款号（含已反冲）的最大后缀序号：
                   --   发票号本身对应序号 0，发票号-N 对应序号 N
                   NVL(MAX(
                     CASE WHEN CR.RECEIPT_NUMBER = T_DATA(IDX).INVOICE_NUM
                          THEN 0
                          ELSE TO_NUMBER(REGEXP_SUBSTR(CR.RECEIPT_NUMBER, '[0-9]+$'))
                     END), -1)
              INTO L_RECEIVED_AMOUNT, L_REC_COUNT
              FROM AR_CASH_RECEIPTS_ALL CR
             WHERE CR.ORG_ID = L_OU_ID
               AND CR.RECEIPT_METHOD_ID = L_RECEIPT_METHODS_ID
               AND REGEXP_LIKE(CR.RECEIPT_NUMBER,
                               '^' || T_DATA(IDX).INVOICE_NUM || '(-[0-9]+)?$');
          EXCEPTION
            WHEN OTHERS THEN
              L_RECEIVED_AMOUNT := 0;
              L_REC_COUNT       := -1; -- -1 表示无任何历史收款，首次收款号用发票号
          END;
          L_THIS_REC_AMOUNT := ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT -
                                     L_RECEIVED_AMOUNT, 2);
        END IF;

        IF L_ROW_ERR IS NULL AND L_THIS_REC_AMOUNT > 0 THEN
          -- 4.9.1 获取收款银行账户的 ID（方法+币种）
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
              L_REMITTANCE_BANK_ACCOUNT_ID := NULL;
              L_ROW_ERR := '收款方法为:' || L_RECEIPT_METHODS_NAME || ',且币种为:' ||
                           T_DATA(IDX).ENTERED_CURRENCY_CODE || '的收款银行账户没有找到';
              LOG_MSG(L_ROW_ERR);
          END;

          -- 4.9.2 客户 BILL_TO 收单地点：三级排序（有效状态优先 -> 主收单地点优先 -> 最新 SITE_USE_ID 兜底）
          IF L_ROW_ERR IS NULL THEN
            BEGIN
              -- 4.9.2.1 优先选取有效状态(A)且 PRIMARY_FLAG='Y' 的主收单地点，避免多地点客户误取非主地点
              SELECT SITE_USES.SITE_USE_ID
                INTO L_SITE_USE_ID
                FROM (SELECT SU.SITE_USE_ID
                        FROM HZ_CUST_ACCOUNTS       CA,
                             HZ_CUST_ACCT_SITES_ALL CAS,
                             HZ_CUST_SITE_USES_ALL  SU
                       WHERE CA.ACCOUNT_NUMBER = L_CUSTOMER_CODE
                         AND CAS.CUST_ACCOUNT_ID = CA.CUST_ACCOUNT_ID
                         AND SU.CUST_ACCT_SITE_ID = CAS.CUST_ACCT_SITE_ID
                         AND SU.SITE_USE_CODE = 'BILL_TO'
                         AND SU.ORG_ID = L_OU_ID
                       ORDER BY CASE WHEN SU.STATUS = 'A' AND CAS.STATUS = 'A' THEN 1 ELSE 2 END,
                                CASE WHEN SU.PRIMARY_FLAG = 'Y' THEN 1 ELSE 2 END,
                                SU.SITE_USE_ID DESC) SITE_USES
               WHERE ROWNUM = 1;
            EXCEPTION
              WHEN NO_DATA_FOUND THEN
                -- 4.9.2.2 未找到收单地点时记录可读错误并跳过
                L_SITE_USE_ID := NULL;
                L_ROW_ERR     := '客户编码为:' || L_CUSTOMER_CODE || ' 没有维护 BILL_TO 收单地点';
                LOG_MSG(L_ROW_ERR);
              WHEN OTHERS THEN
                -- 4.9.2.3 异常捕获并记录日志
                L_SITE_USE_ID := NULL;
                L_ROW_ERR     := '客户编码为:' || L_CUSTOMER_CODE || ' 获取 BILL_TO 收单地点异常: ' || SQLERRM;
                LOG_MSG(L_ROW_ERR);
            END;
          END IF;

          -- 4.9.3 V1.3 调用标准 API 创建收款：金额=本次应收金额（计划聚合-已收款）；
          --       V1.3.3 收款号规则：L_REC_COUNT=-1 表示无任何历史收款（含反冲），
          --       用发票号本身；否则用「发票号-（最大序号+1）」，避免首次收款被反冲后重号。
          IF L_ROW_ERR IS NULL THEN
            L_RECEIPT_NUMBER := CASE
                                  WHEN L_REC_COUNT = -1 THEN
                                   T_DATA(IDX).INVOICE_NUM
                                  ELSE
                                   T_DATA(IDX).INVOICE_NUM || '-' ||
                                   TO_CHAR(L_REC_COUNT + 1)
                                END;
            AR_RECEIPT_API_PUB.CREATE_CASH(P_API_VERSION                => 1.0,
                                           P_INIT_MSG_LIST              => FND_API.G_TRUE,
                                           P_RECEIPT_METHOD_ID          => L_RECEIPT_METHODS_ID,
                                           P_REMITTANCE_BANK_ACCOUNT_ID => L_REMITTANCE_BANK_ACCOUNT_ID,
                                           P_RECEIPT_NUMBER             => L_RECEIPT_NUMBER,
                                           P_CURRENCY_CODE              => T_DATA(IDX).ENTERED_CURRENCY_CODE,
                                           P_AMOUNT                     => L_THIS_REC_AMOUNT,
          -- 4.9.3.1 V1.6.4 收款日期与发票/记账日期对齐：P_RECEIPT_DATE 改取 RIH.GL_DATE，
          --         与 P_GL_DATE 同源，避免费控 INVOICE_DATE 跨月导致收款日期晚于记账日期；
          --         虚拟支付日期仍取 CPS.DUE_DATE，三者口径互不替代。
                                           P_RECEIPT_DATE               => T_DATA(IDX).GL_DATE,
                                           P_GL_DATE                    => T_DATA(IDX).GL_DATE,
                                           P_CUSTOMER_NUMBER            => L_CUSTOMER_CODE,
                                           P_CUSTOMER_SITE_USE_ID       => L_SITE_USE_ID,
                                           X_RETURN_STATUS              => L_API_STATUS,
                                           X_MSG_COUNT                  => L_API_MSG_COUNT,
                                           X_MSG_DATA                   => L_API_MSG_DATA,
                                           P_ATTRIBUTE_REC              => L_ATTRIBUTE_REC,
                                           P_CR_ID                      => L_CASH_RECEIPT_ID,
                                           P_COMMENTS                   => T_DATA(IDX).DESCRIPTION);

            -- 输出【调用 API 的结果+信息】到日志中
            LOG_MSG('CREATE_CASH 返回：INVOICE_INTERFACE_ID=' ||
                    T_DATA(IDX).INVOICE_INTERFACE_ID || '，Status=' || L_API_STATUS);

            IF L_API_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
              PRINT_MESSAGESTACK;
              L_ROW_ERR := '收款创建失败: ' || L_API_MSG_DATA;
              LOG_MSG(L_ROW_ERR);
            END IF;
          END IF;

          -- 4.9.4 成功立即回写状态并提交（行级 COMMIT 支持重跑续做）；失败回滚本行并写错误
          IF L_ROW_ERR IS NULL THEN
            UPDATE CUX_REIMB_INVOICE_H RIH
               SET RIH.ATTRIBUTE13       = 'S',
                   RIH.ATTRIBUTE14       = SUBSTRB('收款创建成功，收款号=' ||
                                                   L_RECEIPT_NUMBER ||
                                                   '，CASH_RECEIPT_ID=' ||
                                                   L_CASH_RECEIPT_ID,
                                                   1,
                                                   150),
                   RIH.ATTRIBUTE15       = G_REQUEST_ID,
                   RIH.LAST_UPDATE_DATE  = SYSDATE,
                   RIH.LAST_UPDATED_BY   = G_USER_ID,
                   RIH.LAST_UPDATE_LOGIN = G_LOGIN_ID
             WHERE RIH.INVOICE_INTERFACE_ID = T_DATA(IDX).INVOICE_INTERFACE_ID
               AND RIH.ORG_ID = T_DATA(IDX).ORG_ID;
            COMMIT;
            L_REC_OK := TRUE;
            LOG_MSG('收款创建成功，收款编号为：' || L_RECEIPT_NUMBER ||
                    '，金额=' || L_THIS_REC_AMOUNT ||
                    '，CASH_RECEIPT_ID=' || L_CASH_RECEIPT_ID);
          ELSE
            ROLLBACK TO DEDPAY_ROW_SP;
            UPDATE CUX_REIMB_INVOICE_H RIH
               SET RIH.ATTRIBUTE13       = 'E',
                   RIH.ATTRIBUTE14       = SUBSTRB(L_ROW_ERR, 1, 150),
                   RIH.ATTRIBUTE15       = G_REQUEST_ID,
                   RIH.LAST_UPDATE_DATE  = SYSDATE,
                   RIH.LAST_UPDATED_BY   = G_USER_ID,
                   RIH.LAST_UPDATE_LOGIN = G_LOGIN_ID
             WHERE RIH.INVOICE_INTERFACE_ID = T_DATA(IDX).INVOICE_INTERFACE_ID
               AND RIH.ORG_ID = T_DATA(IDX).ORG_ID;
            COMMIT;
            L_ERR_CNT := L_ERR_CNT + 1;
          END IF;
        ELSE
          -- 4.9.5 V1.3 本发票收款金额已收足（重跑续做或本次无新增应收金额），
          --       跳过收款创建，直接进入虚拟支付。
          --       V1.3.2 2026-08-13 收款与虚拟支付允许半成功：收款已收足仍继续虚拟支付，
          --       不强制本次收款金额等于本次虚拟支付金额（方案 4.9 第 2 条）。
          L_REC_OK := TRUE;
          LOG_MSG('收款金额已收足，跳过收款创建，INVOICE_NUM=' ||
                  T_DATA(IDX).INVOICE_NUM || '，计划聚合=' ||
                  T_DATA(IDX).SCHEDULE_PAY_AMOUNT || '，已收款=' ||
                  NVL(TO_CHAR(L_RECEIVED_AMOUNT), 'NULL'));
        END IF;

        -- 4.10 虚拟支付：仅在收款成功后执行，状态统一回写 RIH（方案 4.2 第 3 条）
        IF L_REC_OK THEN
          PAY_DEDPAY_VIRTUAL_PAYMENT(P_COMPANY_CODE         => L_COMPANY_CODE,
                                     P_INVOICE_NUM          => T_DATA(IDX).INVOICE_NUM,
                                     P_ORG_ID               => L_OU_ID,
                                     P_CURRENCY_CODE        => T_DATA(IDX).ENTERED_CURRENCY_CODE,
                                     P_DUE_DATE             => T_DATA(IDX).SCHEDULE_DUE_DATE,
                                     P_INVOICE_INTERFACE_ID => T_DATA(IDX).INVOICE_INTERFACE_ID,
                                     P_PAY_AMOUNT           => L_THIS_VP_AMOUNT,
                                     X_STATUS               => L_VP_STATUS,
                                     X_MSG                  => L_VP_MSG);

          UPDATE_DEDPAY_STATUS(P_INVOICE_INTERFACE_ID => T_DATA(IDX).INVOICE_INTERFACE_ID,
                               P_STATUS               => L_VP_STATUS,
                                P_MSG                  => L_VP_MSG,
                                P_ORG_ID               => T_DATA(IDX).ORG_ID);
          COMMIT;

          IF L_VP_STATUS = G_DEDPAY_PAY_OK THEN
            L_OK_CNT := L_OK_CNT + 1;
          ELSE
            -- 收款成功但虚拟支付失败/待补，重跑续做
            L_WARN_CNT := L_WARN_CNT + 1;
          END IF;

          -- 4.10.1 V1.3.2 2026-08-13 虚拟支付后恢复并发原职责，避免下一行收款仍落在 AP 上下文
          FND_GLOBAL.APPS_INITIALIZE(USER_ID      => G_USER_ID,
                                     RESP_ID      => G_RESP_ID,
                                     RESP_APPL_ID => G_APPL_ID);
          MO_GLOBAL.INIT('M');
          IF L_OU_ID IS NOT NULL THEN
            MO_GLOBAL.SET_POLICY_CONTEXT('S', L_OU_ID);
          END IF;
        END IF;
      END IF;
    END LOOP;

    -- 5. 汇总处理结果：无错误 S/部分 W/全败 E，供 MAIN 映射 RETCODE。
    X_MSG_COUNT := 1;
    X_MSG_DATA  := '抵充货款处理完成：共 ' || L_TOTAL_CNT || ' 张发票，成功 ' ||
                   L_OK_CNT || '，待补(警告) ' || L_WARN_CNT || '，失败 ' || L_ERR_CNT;
    LOG_MSG(X_MSG_DATA);

    IF L_TOTAL_CNT = 0 OR (L_ERR_CNT = 0 AND L_WARN_CNT = 0) THEN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
    ELSIF L_ERR_CNT >= L_TOTAL_CNT THEN
      X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
    ELSE
      X_RETURN_STATUS := 'W';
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

  /*=============================================================================
  Procedure :  UPDATE_PREPAY_DEDPAY_STATUS
  Purpose   :  预付路径虚拟支付状态回写（V1.4 新增，2026-08-18）。
               只更新 CUX_CHECKS_REQUEST_H.DEDPAY_PAY_STATUS/DEDPAY_PAY_MSG，
               不触碰 INT_STATUS（受 ASSERT_HEC_STATUS 白名单硬校验，写自定义值会
               抛 ORA-20001），也不影响预付主流程的处理状态。
  ==============================================================================*/
  PROCEDURE UPDATE_PREPAY_DEDPAY_STATUS(P_CHECK_REQUEST_ID IN NUMBER,
                                        P_STATUS           IN VARCHAR2,
                                        P_MSG              IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE CUX_CHECKS_REQUEST_H H
       SET H.DEDPAY_PAY_STATUS = P_STATUS,
           H.DEDPAY_PAY_MSG    = SUBSTRB(P_MSG, 1, 1000),
           H.LAST_UPDATE_DATE  = SYSDATE,
           H.LAST_UPDATED_BY   = G_USER_ID
     WHERE H.CHECK_REQUEST_ID = P_CHECK_REQUEST_ID;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      LOG_MSG('回写预付抵充状态失败，CHECK_REQUEST_ID=' || P_CHECK_REQUEST_ID ||
              '，错误：' || SQLERRM);
  END UPDATE_PREPAY_DEDPAY_STATUS;

  /*===============================================================
  Program Name:   PROCESS_PREPAY_REQUEST
  Author      :   echizen_hua
  Created     :   2026-08-18
  Purpose     :   预付款申请抵充货款(DEDPAY)生成收款单与虚拟支付。
  Parameters  :
               out    ERRBUF      -- 处理摘要或异常信息
               out    RETCODE     -- 0正常、1业务警告、2系统错误
               in     P_COM       -- 公司编码，可空表示全部
               in     P_PERIOD    -- 期间YYYY-MM，可空表示全部
  Return      :   无
  Description :   独立处理预付款抵充路径，保留全额抵充、核销互斥、
                  行级提交及幂等重跑规则；业务失败返回警告1。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------  --------------------
  V1.4      2026-08-18   echizen_hua      新增预付款抵充处理过程
  V1.5      2026-08-19   echizen_hua      业务全败由错误2调整为警告1
  V1.6      2026-08-25   echizen_hua      增加从映射表 CUX_VENDOR_CUSTOMER_MAP 按供应商名称兜底获取唯一客户编码逻辑
  V1.6.1    2026-08-26   echizen_hua      预付抵充生成收款单备注去掉预付二字，统一为'抵充货款：'
  V1.6.3    2026-09-24   echizen_hua      修复 CPS 计划抵充金额游标重复累加已被解冻更新行替代的历史初始冻结行 Bug，排除接口 ERROR 行
  V1.6.4    2026-11-04   echizen_hua      收款日期改取 CRH.GL_DATE，与应付路径口径统一
  ---------------------------------------------------------------
  与应付路径的差异（依据方案文档第8章，均经PROD/UAT实测）：
  1) CPS.EXPENSE_DOC_NUM存CHECK_REQUEST_NUMBER，经CRH取EMS_CHECK_NUM定位AP预付发票；
  2) 仅处理CRH.SOURCE='N_HEC'的新费控数据；
  3) 只允许全额抵充，金额不一致整单fail-closed；
  4) 核销互斥按DEDPAY虚拟支付打标判定；
  5) 收款成功即COMMIT，虚拟支付失败回写ERROR后重跑续做。
  ===============================================================*/
  PROCEDURE PROCESS_PREPAY_REQUEST(ERRBUF   OUT VARCHAR2,
                                   RETCODE  OUT VARCHAR2,
                                   P_COM    IN VARCHAR2,
                                   P_PERIOD IN VARCHAR2) IS
    L_API_NAME CONSTANT VARCHAR2(30) := 'PROCESS_PREPAY_REQUEST';

    L_START_DATE  DATE;
    L_PROFILE_STR VARCHAR2(100);

    -- 预付 DEDPAY 驱动游标：CPS 驱动 + CRH 中转 + AP 预付发票定位（方案 8.4）
    CURSOR CUR_PREPAY IS
      SELECT CRH.CHECK_REQUEST_ID,
             CRH.CHECK_REQUEST_NUMBER,
             CRH.ORG_ID,
             CRH.EMS_CHECK_NUM,
             CRH.GL_DATE,
             CRH.CHECK_DATE,
             CRH.AMOUNT           CRH_AMOUNT,
             CRH.CURRENCY_CODE,
             HOU.ORGANIZATION_ID  OU_ID,
             AIA.INVOICE_ID       AP_INVOICE_ID,
             AIA.INVOICE_AMOUNT   AP_INVOICE_AMOUNT,
             AIA.ATTRIBUTE15      CUSTOMER_CODE,
             AIA.INVOICE_CURRENCY_CODE AP_CURRENCY,
             PS.SCHEDULE_PAY_AMOUNT,
             PS.SCHEDULE_DUE_DATE,
             -- 付款余额（正向未付、非冻结行）
             NVL((SELECT SUM(APS.AMOUNT_REMAINING)
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = AIA.INVOICE_ID
                     AND NVL(APS.AMOUNT_REMAINING, 0) > 0
                     AND NVL(APS.HOLD_FLAG, 'N') = 'N'), 0) PAY_REMAINING,
             -- 正向冻结金额（HOLD_FLAG='Y'，V1.6.2）
             NVL((SELECT SUM(APS.AMOUNT_REMAINING)
                    FROM AP_PAYMENT_SCHEDULES_ALL APS
                   WHERE APS.INVOICE_ID = AIA.INVOICE_ID
                     AND NVL(APS.AMOUNT_REMAINING, 0) > 0
                     AND NVL(APS.HOLD_FLAG, 'N') = 'Y'), 0) PAY_HOLD_AMOUNT,
             -- 已核销金额（PREPAY 分配，口径与 GET_PREPAY_REMAIN 对齐）
             NVL((SELECT ABS(SUM(AID.AMOUNT))
                    FROM AP_INVOICE_DISTRIBUTIONS_ALL AID2,
                         AP_INVOICE_DISTRIBUTIONS_ALL AID
                   WHERE AID2.INVOICE_ID = AIA.INVOICE_ID
                     AND AID.PREPAY_DISTRIBUTION_ID = AID2.INVOICE_DISTRIBUTION_ID
                     AND AID.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
                     AND AID.AMOUNT < 0
                     AND NVL(AID.REVERSAL_FLAG, 'N') <> 'Y'), 0) APPLIED_AMOUNT,
             -- 已完成的 DEDPAY 虚拟支付合计（幂等判定，口径同应付 V1.3.2）
             NVL((SELECT SUM(AIP.AMOUNT)
                    FROM AP_CHECKS_ALL AC, AP_INVOICE_PAYMENTS_ALL AIP
                   WHERE AC.ATTRIBUTE_CATEGORY = G_DEDPAY_PAY_MARK
                     AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
                     AND AIP.CHECK_ID = AC.CHECK_ID
                     AND AIP.INVOICE_ID = AIA.INVOICE_ID), 0) PAID_VP_AMOUNT
        FROM (SELECT CPS.EXPENSE_DOC_NUM,
                     CPS.ORG_ID,
                     -- 1.1 V1.6.3 2026-09-24 聚合计划抵充金额：排除接口报错行及已被解冻更新行替代的历史初始冻结行
                     SUM(CPS.PAYMENT_AMOUNT) SCHEDULE_PAY_AMOUNT,
                     MIN(CPS.DUE_DATE)       SCHEDULE_DUE_DATE
                FROM CUX_PAYMENT_SCHEDULES CPS
               WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
                 -- 1.2 排除接口处理失败行，避免重推异常流水影响金额计算
                 AND NVL(CPS.INT_STATUS, 'COMPLETED') <> 'ERROR'
                 -- 1.3 排除已被后续解冻更新行(UPDATE_FLAG=Y)替代的历史初始冻结行(UPDATE_FLAG=N & FROZEN_FLAG=Y)，防止金额成倍累加
                 AND NOT (CPS.UPDATE_FLAG = 'N' AND NVL(CPS.FROZEN_FLAG, 'N') = 'Y'
                          AND EXISTS (SELECT 1
                                        FROM CUX_PAYMENT_SCHEDULES CPS2
                                       WHERE CPS2.EXPENSE_DOC_NUM = CPS.EXPENSE_DOC_NUM
                                         AND CPS2.ORG_ID = CPS.ORG_ID
                                         AND CPS2.ATTRIBUTE2 = 'DEDPAY'
                                         AND CPS2.UPDATE_FLAG = 'Y'
                                         AND NVL(CPS2.INT_STATUS, 'COMPLETED') <> 'ERROR'))
               GROUP BY CPS.EXPENSE_DOC_NUM, CPS.ORG_ID) PS,
             CUX_CHECKS_REQUEST_H CRH,
             HR_OPERATING_UNITS   HOU,
             AP_INVOICES_ALL      AIA
       WHERE CRH.CHECK_REQUEST_NUMBER = PS.EXPENSE_DOC_NUM
         AND CRH.ORG_ID = PS.ORG_ID
         -- 只处理新费控数据（旧 EMS 存量不处理，2026-08-18 决议）
         AND CRH.SOURCE = 'N_HEC'
         AND TRIM(HOU.SHORT_CODE) = TO_CHAR(CRH.ORG_ID)
         AND AIA.INVOICE_NUM = CRH.EMS_CHECK_NUM
         AND AIA.ORG_ID = HOU.ORGANIZATION_ID
         AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
         AND AIA.CANCELLED_DATE IS NULL
         -- 起始日期闸门：与应付共用同一 Profile，预付按 CRH.GL_DATE 判定
         AND CRH.GL_DATE >= L_START_DATE
         AND CRH.ORG_ID = NVL(P_COM, CRH.ORG_ID)
         AND TO_CHAR(CRH.GL_DATE, 'YYYY-MM') =
             NVL(P_PERIOD, TO_CHAR(CRH.GL_DATE, 'YYYY-MM'))
         -- 幂等：已完成 DEDPAY 虚拟支付的不再处理（全额抵充无增量场景）
         AND NOT EXISTS
             (SELECT 1
                FROM AP_CHECKS_ALL AC, AP_INVOICE_PAYMENTS_ALL AIP
               WHERE AC.ATTRIBUTE_CATEGORY = G_DEDPAY_PAY_MARK
                 AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
                 AND AIP.CHECK_ID = AC.CHECK_ID
                 AND AIP.INVOICE_ID = AIA.INVOICE_ID)
       ORDER BY CRH.ORG_ID, CRH.CHECK_REQUEST_NUMBER;

    TYPE TBL_PREPAY IS TABLE OF CUR_PREPAY%ROWTYPE INDEX BY PLS_INTEGER;
    T_DATA TBL_PREPAY;

    L_TOTAL_CNT NUMBER := 0;
    L_OK_CNT    NUMBER := 0;
    L_WARN_CNT  NUMBER := 0;
    L_ERR_CNT   NUMBER := 0;

    L_COMPANY_CODE   VARCHAR2(30);
    L_ROW_ERR        VARCHAR2(2000);
    L_GATE_FAIL_MSG  VARCHAR2(2000);
    L_CUSTOMER_CODE  AR_CUSTOMERS.CUSTOMER_NUMBER%TYPE;
    L_VENDOR_NAME    PO_VENDORS.VENDOR_NAME%TYPE;
    L_MAX_ALLOW      NUMBER; -- 双口径上限 MIN(付款余额, 核销余额)
    L_APPLY_REMAIN   NUMBER; -- 核销余额 = 发票额 - 已核销

    L_RECEIPT_METHODS_NAME AR_RECEIPT_METHODS.NAME%TYPE;
    L_RECEIPT_METHODS_ID   NUMBER;
    L_REMIT_BANK_ACCT_ID   NUMBER;
    L_SITE_USE_ID          NUMBER;
    L_RECEIPT_NUMBER       VARCHAR2(50);
    L_CASH_RECEIPT_ID      NUMBER;
    L_RECEIVED_AMOUNT      NUMBER;
    L_REC_OK               BOOLEAN;

    L_VP_STATUS VARCHAR2(30);
    L_VP_MSG    VARCHAR2(2000);

    L_API_STATUS    VARCHAR2(1);
    L_API_MSG_COUNT NUMBER;
    L_API_MSG_DATA  VARCHAR2(4000);
    L_ATTRIBUTE_REC AR_RECEIPT_API_PUB.ATTRIBUTE_REC_TYPE;

    L_PREPAY_APPLY_CNT NUMBER;
  BEGIN
    RETCODE := '0';
    ERRBUF  := NULL;

    -- 收款信息的弹性域（AR_CASH_RECEIPTS DFF 必填，口径与应付路径一致）
    L_ATTRIBUTE_REC.ATTRIBUTE1 := '0'; -- 现金流量
    L_ATTRIBUTE_REC.ATTRIBUTE2 := '1002'; -- 事业部

    -- 1. 起始日期闸门（与应付共用 Profile，fail-closed 不回退全量）
    L_PROFILE_STR := FND_PROFILE.VALUE('CUX_HEC_DEDPAY_START_DATE');
    IF L_PROFILE_STR IS NULL THEN
      RETCODE := '2';
      ERRBUF  := 'Profile CUX_HEC_DEDPAY_START_DATE 未设置，预付抵充请求不做全量处理' ||
                 '（fail-closed），请先在 SITE 级设值（格式 YYYY-MM-DD）';
      LOG_MSG(ERRBUF);
      FND_MSG_PUB.INITIALIZE;
      RETURN;
    END IF;

    BEGIN
      L_START_DATE := TO_DATE(TRIM(L_PROFILE_STR), 'YYYY-MM-DD');
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := '2';
        ERRBUF  := 'Profile CUX_HEC_DEDPAY_START_DATE 格式非法（应为 YYYY-MM-DD），当前值=' ||
                   L_PROFILE_STR;
        LOG_MSG(ERRBUF);
        RETURN;
    END;

    LOG_MSG('预付抵充货款处理开始：起始日期=' || TO_CHAR(L_START_DATE, 'YYYY-MM-DD') ||
            '，P_COM=' || NVL(P_COM, 'ALL') || '，P_PERIOD=' || NVL(P_PERIOD, 'ALL'));

    -- 2. 一次取数到集合，避免行处理中的 COMMIT 影响游标
    OPEN CUR_PREPAY;
    FETCH CUR_PREPAY BULK COLLECT INTO T_DATA;
    CLOSE CUR_PREPAY;

    L_TOTAL_CNT := T_DATA.COUNT;
    LOG_MSG('本次待处理预付抵充单据数=' || L_TOTAL_CNT);

    -- 3. 逐单处理：闸门 -> 收款 -> 虚拟支付，行级保存点 + 行级 COMMIT
    FOR IDX IN 1 .. L_TOTAL_CNT LOOP
      SAVEPOINT PREPAY_ROW_SP;

      L_ROW_ERR          := NULL;
      L_GATE_FAIL_MSG    := NULL;
      L_CUSTOMER_CODE    := NULL;
      L_VENDOR_NAME      := NULL;
      L_REC_OK           := FALSE;
      L_RECEIPT_NUMBER   := NULL;
      L_CASH_RECEIPT_ID  := NULL;
      L_VP_STATUS        := NULL;
      L_VP_MSG           := NULL;
      L_MAX_ALLOW        := NULL;
      L_APPLY_REMAIN     := NULL;
      L_PREPAY_APPLY_CNT := 0;
      L_RECEIVED_AMOUNT  := 0;
      L_COMPANY_CODE     := TO_CHAR(T_DATA(IDX).ORG_ID);

      LOG_MSG('--- 处理预付抵充：付款申请号=' || T_DATA(IDX).CHECK_REQUEST_NUMBER ||
              '，AP发票号=' || T_DATA(IDX).EMS_CHECK_NUM ||
              '，INVOICE_ID=' || T_DATA(IDX).AP_INVOICE_ID ||
              '，公司=' || L_COMPANY_CODE ||
              '，计划聚合=' || T_DATA(IDX).SCHEDULE_PAY_AMOUNT);

      -- 3.1 币种一致性（虚拟支付不支持跨币种）
      IF T_DATA(IDX).AP_CURRENCY <> T_DATA(IDX).CURRENCY_CODE THEN
        L_GATE_FAIL_MSG := 'AP 预付发票币种与申请币种不一致，不支持跨币种抵充，AP=' ||
                           T_DATA(IDX).AP_CURRENCY || '，申请=' || T_DATA(IDX).CURRENCY_CODE;
        LOG_MSG(L_GATE_FAIL_MSG);
      END IF;

      -- 3.2 核销互斥闸门：按 DEDPAY 打标之外，已存在 apply 核销分配的不做抵充
      --     （全额抵充口径下，已核销即说明该预付额度已被占用）
      IF L_GATE_FAIL_MSG IS NULL AND NVL(T_DATA(IDX).APPLIED_AMOUNT, 0) > 0 THEN
        L_GATE_FAIL_MSG := '该预付发票已存在核销分配（已核销=' ||
                           T_DATA(IDX).APPLIED_AMOUNT ||
                           '），请先取消核销或改走常规付款，AP发票号=' ||
                           T_DATA(IDX).EMS_CHECK_NUM;
        LOG_MSG(L_GATE_FAIL_MSG);
      END IF;

      -- 3.3 真实付款互斥：已被真实付款的预付发票不进入抵充流程
      IF L_GATE_FAIL_MSG IS NULL THEN
        BEGIN
          SELECT COUNT(1)
            INTO L_PREPAY_APPLY_CNT
            FROM AP_INVOICE_PAYMENTS_ALL AIP, AP_CHECKS_ALL AC
           WHERE AIP.INVOICE_ID = T_DATA(IDX).AP_INVOICE_ID
             AND AC.CHECK_ID = AIP.CHECK_ID
             AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
             AND NVL(AC.ATTRIBUTE_CATEGORY, '#') <> G_DEDPAY_PAY_MARK;
        EXCEPTION
          WHEN OTHERS THEN L_PREPAY_APPLY_CNT := 0;
        END;

        IF L_PREPAY_APPLY_CNT > 0 THEN
          L_GATE_FAIL_MSG := '该预付发票已存在真实付款记录（' || L_PREPAY_APPLY_CNT ||
                             ' 笔），不做抵充货款虚拟支付，AP发票号=' ||
                             T_DATA(IDX).EMS_CHECK_NUM;
          LOG_MSG(L_GATE_FAIL_MSG);
        END IF;
      END IF;

      -- 3.4 全额抵充 + 双口径金额闸门（fail-closed）
      IF L_GATE_FAIL_MSG IS NULL THEN
        IF T_DATA(IDX).SCHEDULE_PAY_AMOUNT IS NULL THEN
          L_GATE_FAIL_MSG := '计划付款行金额聚合为 NULL，无法确定抵充金额';
          LOG_MSG(L_GATE_FAIL_MSG);
        ELSE
          L_APPLY_REMAIN := ROUND(NVL(T_DATA(IDX).AP_INVOICE_AMOUNT, 0) -
                                  NVL(T_DATA(IDX).APPLIED_AMOUNT, 0), 2);
          L_MAX_ALLOW    := LEAST(ROUND(NVL(T_DATA(IDX).PAY_REMAINING, 0), 2),
                                  L_APPLY_REMAIN);

          -- 3.4.1 只允许全额抵充：计划聚合 = AP 发票额 = 付款余额（2026-08-18 决议）
          --       V1.6.2 2026-09-23 优化错误提示：细化发票付款计划暂挂/冻结(HOLD_FLAG='Y')原因与金额明细。
          IF ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT, 2) <>
             ROUND(NVL(T_DATA(IDX).AP_INVOICE_AMOUNT, 0), 2)
             OR ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT, 2) <>
                ROUND(NVL(T_DATA(IDX).PAY_REMAINING, 0), 2) THEN
            -- 3.4.1.1 若存在暂挂/冻结金额且加上冻结金额后总额匹配，明确提示暂挂状态
            IF NVL(T_DATA(IDX).PAY_HOLD_AMOUNT, 0) > 0 AND
               ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT, 2) <=
               ROUND(NVL(T_DATA(IDX).PAY_REMAINING, 0) + T_DATA(IDX).PAY_HOLD_AMOUNT, 2) THEN
              L_GATE_FAIL_MSG := '预付抵充仅支持全额抵充，发票付款计划存在暂挂/冻结：计划聚合=' ||
                                 T_DATA(IDX).SCHEDULE_PAY_AMOUNT ||
                                 '，AP发票金额=' || T_DATA(IDX).AP_INVOICE_AMOUNT ||
                                 '，AP非冻结付款余额=' || T_DATA(IDX).PAY_REMAINING ||
                                 '，AP暂挂冻结未付金额=' || T_DATA(IDX).PAY_HOLD_AMOUNT ||
                                 '，因发票付款计划处于暂挂/冻结状态(HOLD_FLAG=Y)无法抵充，请检查费控端或EBS付款计划暂挂原因' ||
                                 '，AP发票号=' || T_DATA(IDX).EMS_CHECK_NUM;
            -- 3.4.1.2 其它金额不一致场景
            ELSE
              L_GATE_FAIL_MSG := '预付抵充仅支持全额抵充，三方金额不一致：计划聚合=' ||
                                 T_DATA(IDX).SCHEDULE_PAY_AMOUNT ||
                                 '，AP发票金额=' || T_DATA(IDX).AP_INVOICE_AMOUNT ||
                                 '，AP付款余额=' || T_DATA(IDX).PAY_REMAINING ||
                                 CASE WHEN NVL(T_DATA(IDX).PAY_HOLD_AMOUNT, 0) > 0
                                      THEN '，AP暂挂冻结金额=' || T_DATA(IDX).PAY_HOLD_AMOUNT ELSE '' END;
            END IF;
            LOG_MSG(L_GATE_FAIL_MSG);
          ELSIF ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT, 2) > L_MAX_ALLOW THEN
            -- 3.4.2 超过双口径上限报错
            L_GATE_FAIL_MSG := '本次抵充金额超过可用上限（双口径），抵充金额=' ||
                               T_DATA(IDX).SCHEDULE_PAY_AMOUNT ||
                               '，付款余额=' || T_DATA(IDX).PAY_REMAINING ||
                               '，核销余额=' || L_APPLY_REMAIN ||
                               CASE WHEN NVL(T_DATA(IDX).PAY_HOLD_AMOUNT, 0) > 0
                                    THEN '，AP暂挂冻结金额=' || T_DATA(IDX).PAY_HOLD_AMOUNT ELSE '' END;
            LOG_MSG(L_GATE_FAIL_MSG);
          END IF;
        END IF;
      END IF;

      -- 3.5 DUE_DATE 非空（虚拟支付必须，否则无法确定 AP 期间）
      IF L_GATE_FAIL_MSG IS NULL AND T_DATA(IDX).SCHEDULE_DUE_DATE IS NULL THEN
        L_GATE_FAIL_MSG := '计划付款行 DUE_DATE 为空，无法确定虚拟支付期间';
        LOG_MSG(L_GATE_FAIL_MSG);
      END IF;

      -- 3.6 客户编码：第一层读取 AP 预付发票 ATTRIBUTE15；
      --     若获取不到（为空或历史噪声值），进入第二层：按 AP 发票供应商名称在 CUX_VENDOR_CUSTOMER_MAP 查找唯一客户编码。
      --     若获取不到或获取多条，均报错不再往下处理。
      IF L_GATE_FAIL_MSG IS NULL THEN
        -- 3.6.1 第一层：读取 AP 预付发票 ATTRIBUTE15
        L_CUSTOMER_CODE := T_DATA(IDX).CUSTOMER_CODE;

        -- 3.6.2 噪声值归一：'0' 及纯零串不是有效客户编码，按未维护处理
        IF L_CUSTOMER_CODE IS NOT NULL AND
           TRIM(TRANSLATE(L_CUSTOMER_CODE, '0', ' ')) IS NULL THEN
          LOG_MSG('AP 预付发票 ATTRIBUTE15 为历史噪声值(' || L_CUSTOMER_CODE ||
                  ')，尝试从映射表获取客户编码，AP发票号=' || T_DATA(IDX).EMS_CHECK_NUM);
          L_CUSTOMER_CODE := NULL;
        END IF;

        -- 3.6.3 第二层：发票头 ATTRIBUTE15 获取不到时，从 CUX_VENDOR_CUSTOMER_MAP 按供应商名称查找
        IF L_CUSTOMER_CODE IS NULL THEN
          BEGIN
            SELECT PV.VENDOR_NAME
              INTO L_VENDOR_NAME
              FROM AP_INVOICES_ALL AIA,
                   PO_VENDORS      PV
             WHERE AIA.INVOICE_ID = T_DATA(IDX).AP_INVOICE_ID
               AND AIA.VENDOR_ID = PV.VENDOR_ID;
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              L_VENDOR_NAME := NULL;
            WHEN OTHERS THEN
              L_VENDOR_NAME := NULL;
          END;

          IF L_VENDOR_NAME IS NULL THEN
            L_ROW_ERR := 'AP 预付发票客户编码(ATTRIBUTE15)为空，且未找到 AP 发票对应的供应商名称，无法从映射表获取客户编码，AP发票号=' ||
                         T_DATA(IDX).EMS_CHECK_NUM;
            LOG_MSG(L_ROW_ERR);
          ELSE
            BEGIN
              SELECT MAP.CUSTOMER_NUMBER
                INTO L_CUSTOMER_CODE
                FROM CUX_VENDOR_CUSTOMER_MAP MAP
               WHERE MAP.VENDOR_NAME = L_VENDOR_NAME;
              LOG_MSG('从映射表 CUX_VENDOR_CUSTOMER_MAP 获取到预付客户编码：' || L_CUSTOMER_CODE ||
                      '（供应商名称=' || L_VENDOR_NAME || '，AP发票号=' ||
                      T_DATA(IDX).EMS_CHECK_NUM || '）');
            EXCEPTION
              WHEN NO_DATA_FOUND THEN
                L_ROW_ERR := 'AP 预付发票客户编码(ATTRIBUTE15)为空，且根据供应商名称【' || L_VENDOR_NAME ||
                             '】在映射表 CUX_VENDOR_CUSTOMER_MAP 中未找到对应的客户编码，AP发票号=' ||
                             T_DATA(IDX).EMS_CHECK_NUM;
                LOG_MSG(L_ROW_ERR);
              WHEN TOO_MANY_ROWS THEN
                L_ROW_ERR := 'AP 预付发票客户编码(ATTRIBUTE15)为空，且根据供应商名称【' || L_VENDOR_NAME ||
                             '】在映射表 CUX_VENDOR_CUSTOMER_MAP 中找到多条客户编码映射，无法确定唯一客户，AP发票号=' ||
                             T_DATA(IDX).EMS_CHECK_NUM;
                LOG_MSG(L_ROW_ERR);
              WHEN OTHERS THEN
                L_ROW_ERR := 'AP 预付发票客户编码(ATTRIBUTE15)为空，从映射表 CUX_VENDOR_CUSTOMER_MAP 获取客户编码异常: ' ||
                             SQLERRM || '，AP发票号=' || T_DATA(IDX).EMS_CHECK_NUM;
                LOG_MSG(L_ROW_ERR);
            END;
          END IF;
        END IF;

        -- 3.6.4 客户主数据有效性校验
        IF L_ROW_ERR IS NULL AND L_CUSTOMER_CODE IS NOT NULL THEN
          BEGIN
            SELECT AC.CUSTOMER_NUMBER
              INTO L_CUSTOMER_CODE
              FROM AR_CUSTOMERS AC
             WHERE AC.CUSTOMER_NUMBER = L_CUSTOMER_CODE;
          EXCEPTION
            WHEN OTHERS THEN
              L_ROW_ERR := '客户编码为:' || L_CUSTOMER_CODE || ' 找不到客户';
              LOG_MSG(L_ROW_ERR);
          END;
        END IF;
      END IF;

      -- 3.7 闸门失败：回滚本行、回写 ERROR、计失败数，进入下一单
      IF L_GATE_FAIL_MSG IS NOT NULL OR L_ROW_ERR IS NOT NULL THEN
        ROLLBACK TO PREPAY_ROW_SP;
        UPDATE_PREPAY_DEDPAY_STATUS(P_CHECK_REQUEST_ID => T_DATA(IDX).CHECK_REQUEST_ID,
                                    P_STATUS           => G_DEDPAY_PAY_ERR,
                                    P_MSG              => NVL(L_GATE_FAIL_MSG, L_ROW_ERR));
        L_ERR_CNT := L_ERR_CNT + 1;
        FND_MSG_PUB.ADD_EXC_MSG(G_PKG_NAME, L_API_NAME,
                                SUBSTRB(NVL(L_GATE_FAIL_MSG, L_ROW_ERR), 1, 200));
        CONTINUE;
      END IF;

      -- 3.8 收款方法：公司编码_中台_抵充货款对冲
      L_RECEIPT_METHODS_NAME := L_COMPANY_CODE || G_DEDPAY_METHOD_SUFFIX;
      BEGIN
        SELECT RM.RECEIPT_METHOD_ID
          INTO L_RECEIPT_METHODS_ID
          FROM AR_RECEIPT_METHODS RM
         WHERE RM.NAME = L_RECEIPT_METHODS_NAME;
      EXCEPTION
        WHEN OTHERS THEN
          L_RECEIPT_METHODS_ID := NULL;
          L_ROW_ERR := '收款方法没有找到：' || L_RECEIPT_METHODS_NAME;
          LOG_MSG(L_ROW_ERR);
      END;

      -- 3.9 AR 上下文（本行 OU）
      IF L_ROW_ERR IS NULL THEN
        FND_GLOBAL.APPS_INITIALIZE(USER_ID      => G_USER_ID,
                                   RESP_ID      => G_RESP_ID,
                                   RESP_APPL_ID => G_APPL_ID);
        MO_GLOBAL.INIT('M');
        MO_GLOBAL.SET_POLICY_CONTEXT('S', T_DATA(IDX).OU_ID);
      END IF;

      -- 3.10 本次应收金额：全额抵充下 = 计划聚合 - 已收款（重跑时避免重复建收款）
      IF L_ROW_ERR IS NULL THEN
        BEGIN
          SELECT NVL(SUM(CASE WHEN CR.REVERSAL_DATE IS NULL
                               AND NVL(CR.STATUS, '#') NOT IN ('REV', 'VOID')
                              THEN CR.AMOUNT ELSE 0 END), 0)
            INTO L_RECEIVED_AMOUNT
            FROM AR_CASH_RECEIPTS_ALL CR
           WHERE CR.ORG_ID = T_DATA(IDX).OU_ID
             AND CR.RECEIPT_METHOD_ID = L_RECEIPT_METHODS_ID
             AND CR.RECEIPT_NUMBER = T_DATA(IDX).EMS_CHECK_NUM;
        EXCEPTION
          WHEN OTHERS THEN L_RECEIVED_AMOUNT := 0;
        END;
      END IF;

      IF L_ROW_ERR IS NULL AND
         ROUND(T_DATA(IDX).SCHEDULE_PAY_AMOUNT - NVL(L_RECEIVED_AMOUNT, 0), 2) > 0 THEN
        -- 3.11 收款银行账户（方法 + 币种）
        BEGIN
          SELECT ARMA.REMIT_BANK_ACCT_USE_ID
            INTO L_REMIT_BANK_ACCT_ID
            FROM AR_RECEIPT_METHOD_ACCOUNTS_ALL ARMA,
                 CE_BANK_ACCT_USES_ALL          CBAU,
                 CE_BANK_ACCOUNTS               CBA
           WHERE ARMA.REMIT_BANK_ACCT_USE_ID = CBAU.BANK_ACCT_USE_ID
             AND CBAU.BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
             AND CBA.CURRENCY_CODE = T_DATA(IDX).CURRENCY_CODE
             AND ARMA.RECEIPT_METHOD_ID = L_RECEIPT_METHODS_ID;
        EXCEPTION
          WHEN OTHERS THEN
            L_REMIT_BANK_ACCT_ID := NULL;
            L_ROW_ERR := '收款方法为:' || L_RECEIPT_METHODS_NAME || ',且币种为:' ||
                         T_DATA(IDX).CURRENCY_CODE || '的收款银行账户没有找到';
            LOG_MSG(L_ROW_ERR);
        END;

        -- 3.12 客户 BILL_TO 收单地点：三级排序（有效状态优先 -> 主收单地点优先 -> 最新 SITE_USE_ID 兜底）
        IF L_ROW_ERR IS NULL THEN
          BEGIN
            -- 3.12.1 优先选取有效状态(A)且 PRIMARY_FLAG='Y' 的主收单地点，避免多地点客户误取非主地点
            SELECT SITE_USES.SITE_USE_ID
              INTO L_SITE_USE_ID
              FROM (SELECT SU.SITE_USE_ID
                      FROM HZ_CUST_ACCOUNTS       CA,
                           HZ_CUST_ACCT_SITES_ALL CAS,
                           HZ_CUST_SITE_USES_ALL  SU
                     WHERE CA.ACCOUNT_NUMBER = L_CUSTOMER_CODE
                       AND CAS.CUST_ACCOUNT_ID = CA.CUST_ACCOUNT_ID
                       AND SU.CUST_ACCT_SITE_ID = CAS.CUST_ACCT_SITE_ID
                       AND SU.SITE_USE_CODE = 'BILL_TO'
                       AND SU.ORG_ID = T_DATA(IDX).OU_ID
                     ORDER BY CASE WHEN SU.STATUS = 'A' AND CAS.STATUS = 'A' THEN 1 ELSE 2 END,
                              CASE WHEN SU.PRIMARY_FLAG = 'Y' THEN 1 ELSE 2 END,
                              SU.SITE_USE_ID DESC) SITE_USES
             WHERE ROWNUM = 1;
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              -- 3.12.2 未找到收单地点时记录可读错误并跳过
              L_SITE_USE_ID := NULL;
              L_ROW_ERR     := '客户编码为:' || L_CUSTOMER_CODE || ' 没有维护 BILL_TO 收单地点';
              LOG_MSG(L_ROW_ERR);
            WHEN OTHERS THEN
              -- 3.12.3 异常捕获并记录日志
              L_SITE_USE_ID := NULL;
              L_ROW_ERR     := '客户编码为:' || L_CUSTOMER_CODE || ' 获取 BILL_TO 收单地点异常: ' || SQLERRM;
              LOG_MSG(L_ROW_ERR);
          END;
        END IF;

        -- 3.13 创建收款（收款号用 AP 预付发票号；全额抵充无增量后缀）
        IF L_ROW_ERR IS NULL THEN
          L_RECEIPT_NUMBER := T_DATA(IDX).EMS_CHECK_NUM;
          AR_RECEIPT_API_PUB.CREATE_CASH(P_API_VERSION                => 1.0,
                                         P_INIT_MSG_LIST              => FND_API.G_TRUE,
                                         P_RECEIPT_METHOD_ID          => L_RECEIPT_METHODS_ID,
                                         P_REMITTANCE_BANK_ACCOUNT_ID => L_REMIT_BANK_ACCT_ID,
                                         P_RECEIPT_NUMBER             => L_RECEIPT_NUMBER,
                                         P_CURRENCY_CODE              => T_DATA(IDX).CURRENCY_CODE,
                                         P_AMOUNT                     => T_DATA(IDX).SCHEDULE_PAY_AMOUNT,
          -- 3.13.1 V1.6.4 收款日期与发票/记账日期对齐：P_RECEIPT_DATE 改取 CRH.GL_DATE，
          --        与 P_GL_DATE 同源（PROD 近 180 天 CHECK_DATE 与 GL_DATE 恒等，行为不变），
          --        与应付路径保持同一口径。
                                         P_RECEIPT_DATE               => T_DATA(IDX).GL_DATE,
                                         P_GL_DATE                    => T_DATA(IDX).GL_DATE,
                                         P_CUSTOMER_NUMBER            => L_CUSTOMER_CODE,
                                         P_CUSTOMER_SITE_USE_ID       => L_SITE_USE_ID,
                                         X_RETURN_STATUS              => L_API_STATUS,
                                         X_MSG_COUNT                  => L_API_MSG_COUNT,
                                         X_MSG_DATA                   => L_API_MSG_DATA,
                                         P_ATTRIBUTE_REC              => L_ATTRIBUTE_REC,
                                         P_CR_ID                      => L_CASH_RECEIPT_ID,
                                         P_COMMENTS                   => '抵充货款：' ||
                                                                         T_DATA(IDX).CHECK_REQUEST_NUMBER);

          IF L_API_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            PRINT_MESSAGESTACK;
            L_ROW_ERR := '收款创建失败: ' || L_API_MSG_DATA;
            LOG_MSG(L_ROW_ERR);
          END IF;
        END IF;

        -- 3.14 收款结果处理（照应付路径：成功即 COMMIT，允许半成功）
        IF L_ROW_ERR IS NULL THEN
          COMMIT;
          L_REC_OK := TRUE;
          LOG_MSG('预付抵充收款创建成功，收款号=' || L_RECEIPT_NUMBER ||
                  '，金额=' || T_DATA(IDX).SCHEDULE_PAY_AMOUNT ||
                  '，CASH_RECEIPT_ID=' || L_CASH_RECEIPT_ID);
        ELSE
          ROLLBACK TO PREPAY_ROW_SP;
          UPDATE_PREPAY_DEDPAY_STATUS(P_CHECK_REQUEST_ID => T_DATA(IDX).CHECK_REQUEST_ID,
                                      P_STATUS           => G_DEDPAY_PAY_ERR,
                                      P_MSG              => L_ROW_ERR);
          L_ERR_CNT := L_ERR_CNT + 1;
          FND_MSG_PUB.ADD_EXC_MSG(G_PKG_NAME, L_API_NAME, SUBSTRB(L_ROW_ERR, 1, 200));
          CONTINUE;
        END IF;
      ELSIF L_ROW_ERR IS NULL THEN
        -- 收款已收足（重跑续做场景），直接进入虚拟支付
        L_REC_OK := TRUE;
        LOG_MSG('收款金额已收足，跳过收款创建，AP发票号=' || T_DATA(IDX).EMS_CHECK_NUM ||
                '，已收款=' || NVL(TO_CHAR(L_RECEIVED_AMOUNT), 'NULL'));
      ELSE
        ROLLBACK TO PREPAY_ROW_SP;
        UPDATE_PREPAY_DEDPAY_STATUS(P_CHECK_REQUEST_ID => T_DATA(IDX).CHECK_REQUEST_ID,
                                    P_STATUS           => G_DEDPAY_PAY_ERR,
                                    P_MSG              => L_ROW_ERR);
        L_ERR_CNT := L_ERR_CNT + 1;
        FND_MSG_PUB.ADD_EXC_MSG(G_PKG_NAME, L_API_NAME, SUBSTRB(L_ROW_ERR, 1, 200));
        CONTINUE;
      END IF;

      -- 3.15 虚拟支付：复用应付路径实现，计划行单号显式传 CHECK_REQUEST_NUMBER
      IF L_REC_OK THEN
        PAY_DEDPAY_VIRTUAL_PAYMENT(P_COMPANY_CODE         => L_COMPANY_CODE,
                                   P_INVOICE_NUM          => T_DATA(IDX).EMS_CHECK_NUM,
                                   P_ORG_ID               => T_DATA(IDX).OU_ID,
                                   P_CURRENCY_CODE        => T_DATA(IDX).CURRENCY_CODE,
                                   P_DUE_DATE             => T_DATA(IDX).SCHEDULE_DUE_DATE,
                                   P_INVOICE_INTERFACE_ID => T_DATA(IDX).CHECK_REQUEST_ID,
                                   P_PAY_AMOUNT           => T_DATA(IDX).SCHEDULE_PAY_AMOUNT,
                                   X_STATUS               => L_VP_STATUS,
                                   X_MSG                  => L_VP_MSG,
                                   P_SCHEDULE_DOC_NUM     => T_DATA(IDX).CHECK_REQUEST_NUMBER);

        UPDATE_PREPAY_DEDPAY_STATUS(P_CHECK_REQUEST_ID => T_DATA(IDX).CHECK_REQUEST_ID,
                                    P_STATUS           => L_VP_STATUS,
                                    P_MSG              => L_VP_MSG);
        COMMIT;

        IF L_VP_STATUS = G_DEDPAY_PAY_OK THEN
          L_OK_CNT := L_OK_CNT + 1;
          LOG_MSG('预付抵充虚拟支付成功：' || L_VP_MSG);
        ELSE
          -- 收款成功但虚拟支付失败/待重试，重跑续做（与应付路径一致）
          L_WARN_CNT := L_WARN_CNT + 1;
          LOG_MSG('预付抵充虚拟支付未完成（待重跑续做）：' || NVL(L_VP_MSG, L_VP_STATUS));
          FND_MSG_PUB.ADD_EXC_MSG(G_PKG_NAME, L_API_NAME,
                                  SUBSTRB('虚拟支付待补：' || L_VP_MSG, 1, 200));
        END IF;

        -- 恢复 AR 上下文，避免下一单收款落在 AP 职责上
        FND_GLOBAL.APPS_INITIALIZE(USER_ID      => G_USER_ID,
                                   RESP_ID      => G_RESP_ID,
                                   RESP_APPL_ID => G_APPL_ID);
        MO_GLOBAL.INIT('M');
        MO_GLOBAL.SET_POLICY_CONTEXT('S', T_DATA(IDX).OU_ID);
      END IF;
    END LOOP;

    -- 4. 汇总
    ERRBUF := '预付抵充货款处理完成：共 ' || L_TOTAL_CNT || ' 单，成功 ' || L_OK_CNT ||
              '，待补(警告) ' || L_WARN_CNT || '，失败 ' || L_ERR_CNT;
    LOG_MSG(ERRBUF);
    OUT_MSG(ERRBUF);

    IF L_TOTAL_CNT = 0 OR (L_ERR_CNT = 0 AND L_WARN_CNT = 0) THEN
      RETCODE := '0';
    ELSIF L_ERR_CNT >= L_TOTAL_CNT THEN
      -- 4.1 全部单据因业务闸门失败仍属可修复业务警告，不升级为系统错误。
      RETCODE := '1';
    ELSE
      RETCODE := '1';
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RETCODE := '2';
      ERRBUF  := '预付抵充货款处理异常：' || SQLERRM;
      LOG_MSG(ERRBUF);
      LOG_MSG('format_error_backtrace:' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
  END PROCESS_PREPAY_REQUEST;

  /*===============================================================
  Program Name:   MAIN
  Author      :   IS_CHENMANQIONG / echizen_hua
  Created     :   2018-07-20
  Purpose     :   统一处理应付及预付抵充货款，生成收款单与虚拟支付。
  Parameters  :
               out    ERRBUF      -- 两条处理路径的汇总信息
               out    RETCODE     -- 0正常、1业务警告、2系统错误
               in     P_COM       -- 公司编码
               in     P_PERIOD    -- 期间YYYY-MM
  Return      :   无
  Description :   先执行应付路径，再执行预付路径；任一路业务失败不阻断
                  另一路，最终状态取两路最严重级别。仅公共环境异常或
                  未捕获ORA异常返回错误2。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------  --------------------
  V1.0      2018-07-20   IS_CHENMANQIONG  Creation
  V1.2      2026-08-12   echizen_hua      增加应付抵充返回状态映射
  V1.5      2026-08-19   echizen_hua      统一编排应付及预付抵充路径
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

    L_RETURN_STATUS   VARCHAR2(30);
    L_MSG_COUNT       NUMBER;
    L_MSG_DATA        VARCHAR2(4000);
    L_REIMB_RETCODE   VARCHAR2(1) := '0';
    L_REIMB_MSG       VARCHAR2(4000);
    L_PREPAY_RETCODE  VARCHAR2(1) := '0';
    L_PREPAY_MSG      VARCHAR2(4000);
    L_FINAL_RETCODE   VARCHAR2(1) := '0';
    L_PRG_NAME      VARCHAR2(30);

    X_RUNNING VARCHAR2(1);

    PROGRAM_EXCEPTION EXCEPTION;
    ALREADY_RUNNING   EXCEPTION;
    --调试断点
    L_STMT_NUM NUMBER := 0;
  BEGIN
    -- Standard start of API savepoint
    -- V1.3.2 2026-08-13 清理遗留保存点名称；不启用 CHECK_PROGRAM_RUNNING 全局互斥
    SAVEPOINT DEDPAY_MAIN_SP;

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

    -- 1. 先执行应付发票抵充路径；保留原过程及其行级提交、幂等逻辑不变。
    PROCESS_REQUEST(P_INIT_MSG_LIST => FND_API.G_TRUE,
                    P_COMMIT        => FND_API.G_TRUE,
                    X_RETURN_STATUS => L_RETURN_STATUS, --方法返回的状态值
                    X_MSG_COUNT     => L_MSG_COUNT,
                    X_MSG_DATA      => L_MSG_DATA,
                    --上面参数固定，下面为请求的具体参数
                    P_COM    => P_COM,
                    P_PERIOD => P_PERIOD);

    L_REIMB_MSG := L_MSG_DATA;

    -- 1.1 应付业务全败/部分失败统一映射警告1；公共环境或未预期异常映射错误2。
    IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
      L_REIMB_RETCODE := '0';
    ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
      L_REIMB_RETCODE := '1';
    ELSIF L_RETURN_STATUS = 'W' THEN
      L_REIMB_RETCODE := '1';
    ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
      L_REIMB_RETCODE := '2';
    ELSE
      L_REIMB_RETCODE := '2';
      L_REIMB_MSG := '应付抵充路径返回未知状态：' || NVL(L_RETURN_STATUS, 'NULL') ||
                     '；原消息=' || NVL(L_MSG_DATA, 'NULL');
    END IF;

    LOG_MSG('[应付路径] RETCODE=' || L_REIMB_RETCODE || '，' ||
            NVL(L_REIMB_MSG, '处理完成，无返回消息'));

    -- 2. 应付业务警告不阻断预付路径；只有公共环境/系统错误2才停止后续处理。
    IF L_REIMB_RETCODE <> '2' THEN
      FND_MSG_PUB.INITIALIZE;
      PROCESS_PREPAY_REQUEST(ERRBUF   => L_PREPAY_MSG,
                             RETCODE  => L_PREPAY_RETCODE,
                             P_COM    => P_COM,
                             P_PERIOD => P_PERIOD);

      -- 2.1 预付过程按契约只允许0/1/2；未知值按系统错误2封闭处理。
      IF NVL(L_PREPAY_RETCODE, '#') NOT IN ('0', '1', '2') THEN
        L_PREPAY_MSG := '预付抵充路径返回未知状态：' ||
                        NVL(L_PREPAY_RETCODE, 'NULL') || '；原消息=' ||
                        NVL(L_PREPAY_MSG, 'NULL');
        L_PREPAY_RETCODE := '2';
      END IF;
    ELSE
      L_PREPAY_RETCODE := '0';
      L_PREPAY_MSG := '因应付路径发生公共环境或系统异常，预付路径未执行';
    END IF;

    LOG_MSG('[预付路径] RETCODE=' || L_PREPAY_RETCODE || '，' ||
            NVL(L_PREPAY_MSG, '处理完成，无返回消息'));

    -- 3. 最终状态取两路最严重级别：0正常、1业务警告、2系统错误。
    L_FINAL_RETCODE := TO_CHAR(GREATEST(TO_NUMBER(L_REIMB_RETCODE),
                                        TO_NUMBER(L_PREPAY_RETCODE)));
    RETCODE := L_FINAL_RETCODE;
    ERRBUF := SUBSTRB('[应付路径][RETCODE=' || L_REIMB_RETCODE || '] ' ||
                      SUBSTRB(NVL(L_REIMB_MSG, '处理完成，无返回消息'), 1, 1800) ||
                      CHR(10) || '[预付路径][RETCODE=' || L_PREPAY_RETCODE || '] ' ||
                      SUBSTRB(NVL(L_PREPAY_MSG, '处理完成，无返回消息'), 1, 1800),
                      1,
                      4000);
    LOG_MSG('统一抵充入口处理完成，最终RETCODE=' || RETCODE);
    OUT_MSG(ERRBUF);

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
