CREATE OR REPLACE PACKAGE "APPS"."CUX_AP_PAYMENT_TO_HFM_PKG" IS

  C_USER_ID NUMBER(15) := FND_GLOBAL.USER_ID;

  /*==================================================
  Copyright (C) Hand Enterprise Solutions Co.,Ltd.
             AllRights Reserved
  ==================================================*/
  /*==================================================
  Program Name:
      cux_ap_payment_to_hfm_pkg
  Description:
      ERP付款与资金系统接口包

  History:
      1.00  2016-09-28  SIE  Creation
      1.01  2026-08-12  echizen_hua  抵充货款(DEDPAY)计划付款行维度HFM排除
      1.02  2026-09-09  echizen_hua  修复远端DBLink INSERT调用本地函数引发ORA-00904
      1.03  2026-09-23  echizen_hua  放大 V_PLAN_ITEM_STR 至 VARCHAR2(32767) 防 ORA-06502
      1.04  2026-09-29  liguanhua    恢复费控冻结付款行门禁；新增费控付款计划行级关联门禁 CHECK_HEC_SCHEDULE_LINK
      1.05  2026-12-30  liguanhua    新增费控反冲发票门禁 CHECK_HEC_CREDIT_REVERSAL，推送资金前校验接口表是否存在未取消反冲发票
  ==================================================*/

  /*==================================================
  Procedure Name :
      main
  Description:
      接口主程序
  Argument:
  History:
      1.00  2016-09-28  SIE  Creation
  ==================================================*/
  PROCEDURE MAIN(ERRBUF           OUT VARCHAR2,
                 RETCODE          OUT VARCHAR2,
                 P_ORG_ID         IN NUMBER,
                 P_INVOICE_NUMBER IN VARCHAR2);
  PROCEDURE MAIN_CREATE_PAYMENT(ERRBUF   OUT VARCHAR2,
                                RETCODE  OUT VARCHAR2,
                                P_ORG_ID IN NUMBER);
  PROCEDURE MAIN_INVOICE_HOLD_PROCESS(ERRBUF   OUT VARCHAR2,
                                      RETCODE  OUT VARCHAR2,
                                      P_ORG_ID IN NUMBER,
                                      P_USER   IN VARCHAR2);
  /* ===============================================================
   *    UPDATE HISTORY
  *    VERSION    DATE         NAME            DESCRIPTION
  *    --------  ----------  ---------------  --------------------
  *     V1.2     2018-02-28   YUZIJIA         MODIFIED  JIRA ERPPLAN-202 接口表数据添加创建人字段
  *     V1.3     2026-08-27   ECHIZEN_HUA     优化预付款与4类采购单据提取真实成本中心与费用编码
  *     V1.4     2026-08-31   ECHIZEN_HUA     费控发票门禁：CPS 未全部 COMPLETED/SUCCESS 时禁止推资金，防止默认付款计划被过早支付
  *     V1.5     2026-09-09   ECHIZEN_HUA     银行联行号清洗：游标提取、反查与写入资金接口表处清洗不可见空白字符(Tab/空格/换行)
  *     V1.6     2026-09-29   LIGUANHUA       费控付款计划行级关联门禁：关联缺失即拦截（fail-closed），快码 CUX_AP_SCHE_HFM_NOLINK_EXC 人工放行；
  *                                           恢复 2026-09-16 费控冻结付款行门禁（PROD 2026-09-23 发布时丢失）
  *     V1.7     2026-12-30   LIGUANHUA       费控反冲发票门禁：新增 CHECK_HEC_CREDIT_REVERSAL，推送资金前校验接口表 CUX_REIMB_INVOICE_H(N_HEC/CREDIT)
  *                                           是否存在未取消的对应反冲发票，存在则拦截不推送资金（fail-closed）
  ===============================================================*/

  /*===============================================================
    Program Name:   CLEAN_BANK_NUM
    Author      :   李光华
    Created     :   2026-09-09
    Purpose     :   清洗银行联行号/账号等编码中的空白字符
    Parameters  :
                 in     P_BANK_NUM      -- 原始联行号/银行编号
    Return      :   清洗后的联行号字符串
    Description :   去除制表符(Tab)、换行符、回车符及各种空白字符，防止资金接口匹配失败
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-09-09   李光华            Creation
  ===============================================================*/
  FUNCTION CLEAN_BANK_NUM(P_BANK_NUM IN VARCHAR2) RETURN VARCHAR2;

  /*===============================================================
    Program Name:   CHECK_HEC_SCHEDULE_LINK
    Author      :   liguanhua
    Created     :   2026-09-29
    Purpose     :   费控付款计划行级关联门禁：判断付款计划行能否推送资金系统
    Parameters  :
                 in     P_INVOICE_NUM   -- AP 发票号（= CUX_PAYMENT_SCHEDULES.EXPENSE_DOC_NUM）
                 in     P_PAYMENT_NUM   -- AP 付款计划期号 AP_PAYMENT_SCHEDULES_ALL.PAYMENT_NUM
                 in     P_ATTRIBUTE2    -- AP 付款计划 ATTRIBUTE2（费控计划付款行 SOURCE_ID，多个以 - 拼接）
    Return      :   Y -- 非费控发票，或已关联到非冻结且已完成的费控计划付款行，可推送
                    W -- 关联缺失但命中快码 CUX_AP_SCHE_HFM_NOLINK_EXC 白名单，人工放行
                    N -- 费控发票且关联缺失，禁止推送（fail-closed，异常也返回 N）
    Description :   关联口径与冻结门禁一致：CPS.APS_PAYMENT_NUM 非空时按期号精确关联；
                    为空时按 ATTRIBUTE2 以 - 分段匹配 SOURCE_ID，或等于 PLANNED_PAYMENT_ID。
                    白名单快码 MEANING 维护为「发票号-期号」，如 BG260800886-2。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-09-29   liguanhua         Creation
  ===============================================================*/
  FUNCTION CHECK_HEC_SCHEDULE_LINK(P_INVOICE_NUM IN VARCHAR2,
                                   P_PAYMENT_NUM IN NUMBER,
                                   P_ATTRIBUTE2  IN VARCHAR2) RETURN VARCHAR2;

  /*===============================================================
    Program Name:   CHECK_HEC_CREDIT_REVERSAL
    Author      :   liguanhua
    Created     :   2026-12-30
    Purpose     :   费控反冲发票门禁：校验推送资金前接口表是否存在未取消的反冲发票
    Parameters  :
                 in     P_ORG_ID             -- AP 发票业务实体 ID (AP_INVOICES_ALL.ORG_ID)
                 in     P_INVOICE_NUM        -- AP 原发票编号 (AP_INVOICES_ALL.INVOICE_NUM)
                 out    X_CREDIT_INVOICE_NUM -- 命中的反冲发票编号（未命中返回 NULL）
                 out    X_CREDIT_STATUS      -- 命中的反冲发票接口表状态（未命中返回 NULL）
    Return      :   Y -- 接口表无有效反冲发票，允许推送资金付款
                    N -- 接口表存在有效反冲发票（或校验异常 fail-closed），禁止推送资金付款
    Description :   主查 CUX_REIMB_INVOICE_H 中 SOURCE='N_HEC' 且 INVOICE_TYPE_LOOKUP_CODE='CREDIT'
                    的反冲记录，先按稀疏函数索引 CUX_REIMB_INVOICE_H_N3 精确匹配 ATTRIBUTE3=P_INVOICE_NUM，
                    未命中再按唯一函数索引 CUX_REIMB_INVOICE_H_U1 兜底匹配 INVOICE_NUM=P_INVOICE_NUM||'-1'；
                    自动排除接口表 INT_STATUS='CANCELLED' 或 AP 正式表 CANCELLED_DATE 非空的已取消反冲票。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-12-30   liguanhua         Creation
  ===============================================================*/
  FUNCTION CHECK_HEC_CREDIT_REVERSAL(P_ORG_ID             IN NUMBER,
                                     P_INVOICE_NUM        IN VARCHAR2,
                                     X_CREDIT_INVOICE_NUM OUT VARCHAR2,
                                     X_CREDIT_STATUS      OUT VARCHAR2)
    RETURN VARCHAR2;

  PROCEDURE MAIN_PUSH_SCHEDULE(ERRBUF           OUT VARCHAR2,
                               RETCODE          OUT VARCHAR2,
                               P_ORG_ID         IN NUMBER,
                               P_INVOICE_NUMBER IN VARCHAR2,
                               P_REPORT_FLAG    IN VARCHAR2,
                               P_USER           IN VARCHAR2);
  FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2) RETURN NUMBER;
END CUX_AP_PAYMENT_TO_HFM_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AP_PAYMENT_TO_HFM_PKG" IS
  --g_pkg_name varchar2(100):='cux_payment_schedule_to_funds_pkg';
  G_DEFAULT_HOLD_LOOKUP_CODE VARCHAR2(100) := 'VENDOR';
  TYPE CUX_CASH_REC IS RECORD(
    BUSINESS_CASH VARCHAR2(100),
    CASH_NUMBER   VARCHAR2(100),
    AMOUNT        NUMBER);
  TYPE CUX_CASH_TBL IS TABLE OF CUX_CASH_REC;

  /*===============================================================
    Program Name:   CLEAN_BANK_NUM
    Author      :   李光华
    Created     :   2026-09-09
    Purpose     :   清洗银行联行号/账号等编码中的空白字符
    Parameters  :
                 in     P_BANK_NUM      -- 原始联行号/银行编号
    Return      :   清洗后的联行号字符串
    Description :   去除制表符(Tab)、换行符、回车符及各种空白字符，防止资金接口匹配失败
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-09-09   李光华            Creation
  ===============================================================*/
  FUNCTION CLEAN_BANK_NUM(P_BANK_NUM IN VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    -- 1. 正则匹配并剔除所有空白字符（包括空格、ASCII 9 制表符 Tab、回车、换行等）
    RETURN REGEXP_REPLACE(P_BANK_NUM, '[[:space:]]', '');
  EXCEPTION
    WHEN OTHERS THEN
      -- 1.1 异常兜底返回首尾去空格值，确保不抛出异常阻断业务
      RETURN TRIM(P_BANK_NUM);
  END CLEAN_BANK_NUM;

  /*===============================================================
    Program Name:   CHECK_HEC_SCHEDULE_LINK
    Author      :   liguanhua
    Created     :   2026-09-29
    Purpose     :   费控付款计划行级关联门禁：判断付款计划行能否推送资金系统
    Parameters  :
                 in     P_INVOICE_NUM   -- AP 发票号（= CUX_PAYMENT_SCHEDULES.EXPENSE_DOC_NUM）
                 in     P_PAYMENT_NUM   -- AP 付款计划期号
                 in     P_ATTRIBUTE2    -- AP 付款计划 ATTRIBUTE2
    Return      :   Y 可推送 / W 白名单放行 / N 禁止推送
    Description :   见包头说明；本函数不写日志（推送工作台为表单会话，FND_FILE 不可用），
                    由调用方按返回值记录日志或回写推送失败原因。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-09-29   liguanhua         Creation
  ===============================================================*/
  FUNCTION CHECK_HEC_SCHEDULE_LINK(P_INVOICE_NUM IN VARCHAR2,
                                   P_PAYMENT_NUM IN NUMBER,
                                   P_ATTRIBUTE2  IN VARCHAR2) RETURN VARCHAR2 IS
    L_HEC_CNT  NUMBER := 0;
    L_LINK_CNT NUMBER := 0;
    L_EXC_CNT  NUMBER := 0;
  BEGIN
    -- 1. 非费控发票（费控付款计划接口表无 N_HEC/HEC 行）不在门禁范围，直接放行
    SELECT COUNT(1)
      INTO L_HEC_CNT
      FROM CUX_PAYMENT_SCHEDULES CPS
     WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
       AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM
       AND ROWNUM = 1;
    IF L_HEC_CNT = 0 THEN
      RETURN 'Y';
    END IF;

    -- 2. 行级关联：必须关联到非冻结、INT_STATUS 为 COMPLETED/SUCCESS/S 的费控计划付款行
    -- 2.1 APS_PAYMENT_NUM 非空时按期号精确关联；为空时按 ATTRIBUTE2 分段匹配 SOURCE_ID 或等于 PLANNED_PAYMENT_ID
    SELECT COUNT(1)
      INTO L_LINK_CNT
      FROM CUX_PAYMENT_SCHEDULES CPS
     WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
       AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM
       AND NVL(CPS.FROZEN_FLAG, 'N') <> 'Y'
       AND NVL(CPS.INT_STATUS, '#') IN ('COMPLETED', 'SUCCESS', 'S')
       AND ((CPS.APS_PAYMENT_NUM IS NOT NULL AND
           CPS.APS_PAYMENT_NUM = P_PAYMENT_NUM) OR
           (CPS.APS_PAYMENT_NUM IS NULL AND
           (P_ATTRIBUTE2 = CPS.SOURCE_ID OR
           P_ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%' OR
           P_ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%' OR
           P_ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID OR
           P_ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID))))
       AND ROWNUM = 1;
    IF L_LINK_CNT > 0 THEN
      RETURN 'Y';
    END IF;

    -- 3. 关联缺失时检查人工放行白名单：快码 MEANING = 发票号-期号，启用且在有效期内
    SELECT COUNT(1)
      INTO L_EXC_CNT
      FROM FND_LOOKUP_VALUES_VL FLV
     WHERE FLV.LOOKUP_TYPE = 'CUX_AP_SCHE_HFM_NOLINK_EXC'
       AND NVL(FLV.ENABLED_FLAG, 'N') = 'Y'
       AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
           NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1)
       AND FLV.MEANING = P_INVOICE_NUM || '-' || TO_CHAR(P_PAYMENT_NUM)
       AND ROWNUM = 1;
    IF L_EXC_CNT > 0 THEN
      RETURN 'W';
    END IF;

    -- 4. 费控发票且关联缺失：禁止推送
    RETURN 'N';
  EXCEPTION
    WHEN OTHERS THEN
      -- 5. 异常时封闭失败，宁可不推也不误推
      RETURN 'N';
  END CHECK_HEC_SCHEDULE_LINK;

  /*===============================================================
    Program Name:   CHECK_HEC_CREDIT_REVERSAL
    Author      :   liguanhua
    Created     :   2026-12-30
    Purpose     :   费控反冲发票门禁：校验推送资金前接口表是否存在未取消的反冲发票
    Parameters  :
                 in     P_ORG_ID             -- AP 发票业务实体 ID (AP_INVOICES_ALL.ORG_ID)
                 in     P_INVOICE_NUM        -- AP 原发票编号 (AP_INVOICES_ALL.INVOICE_NUM)
                 out    X_CREDIT_INVOICE_NUM -- 命中的反冲发票编号（未命中返回 NULL）
                 out    X_CREDIT_STATUS      -- 命中的反冲发票接口表状态（未命中返回 NULL）
    Return      :   Y 允许推送 / N 禁止推送（fail-closed）
    Description :   本函数供并发推送(CUX_AP_PAYMENT_TO_HFM_PKG)与工作台刷新/推送
                    (CUX_AP_PUSHSCHE_2_HFM_PKG)共用；正常路径不写 FND_FILE 日志，
                    由调用方按返回值记录日志或回写工作台失败原因；异常时写标准日志并封闭失败。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2026-12-30   liguanhua         Creation
  ===============================================================*/
  FUNCTION CHECK_HEC_CREDIT_REVERSAL(P_ORG_ID             IN NUMBER,
                                     P_INVOICE_NUM        IN VARCHAR2,
                                     X_CREDIT_INVOICE_NUM OUT VARCHAR2,
                                     X_CREDIT_STATUS      OUT VARCHAR2)
    RETURN VARCHAR2 IS
    L_COMPANY_CODE NUMBER;
    L_SHORT_CODE   VARCHAR2(150);
  BEGIN
    -- 1. 初始化输出参数；缺少发票号或组织 ID 时按 fail-closed 拦截
    X_CREDIT_INVOICE_NUM := NULL;
    X_CREDIT_STATUS      := NULL;

    IF P_ORG_ID IS NULL OR TRIM(P_INVOICE_NUM) IS NULL THEN
      X_CREDIT_STATUS := 'PARAM_MISSING';
      RETURN 'N';
    END IF;

    -- 2. 将 AP 业务实体 ORG_ID 映射为费控接口表公司编码(HR_OPERATING_UNITS.SHORT_CODE)
    BEGIN
      SELECT TRIM(HOU.SHORT_CODE)
        INTO L_SHORT_CODE
        FROM HR_OPERATING_UNITS HOU
       WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        -- 2.1 未找到对应 OU 短码时说明非标准费控映射组织，直接放行避免误伤
        RETURN 'Y';
    END;

    IF L_SHORT_CODE IS NULL OR NOT REGEXP_LIKE(L_SHORT_CODE, '^[0-9]+$') THEN
      RETURN 'Y';
    END IF;
    L_COMPANY_CODE := TO_NUMBER(L_SHORT_CODE);

    -- 3. 优先按稀疏函数索引 CUX_REIMB_INVOICE_H_N3 精确匹配 ATTRIBUTE3 = 原发票号
    --    仅限 SOURCE='N_HEC' 且 INVOICE_TYPE_LOOKUP_CODE='CREDIT'，并排除接口表或 AP 已取消的反冲发票
    BEGIN
      SELECT CR.INVOICE_NUM,
             NVL(CR.INT_STATUS, 'NEW')
        INTO X_CREDIT_INVOICE_NUM,
             X_CREDIT_STATUS
        FROM CUX_REIMB_INVOICE_H CR
       WHERE CASE
               WHEN CR.SOURCE = 'N_HEC' AND
                    CR.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT' THEN
                CR.ORG_ID
             END = L_COMPANY_CODE
         AND CASE
               WHEN CR.SOURCE = 'N_HEC' AND
                    CR.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT' THEN
                CR.ATTRIBUTE3
             END = P_INVOICE_NUM
         AND NVL(CR.INT_STATUS, '#') <> 'CANCELLED'
         AND NOT EXISTS (SELECT 1
                           FROM AP_INVOICES_ALL AI_CR
                          WHERE AI_CR.ORG_ID = P_ORG_ID
                            AND AI_CR.INVOICE_NUM = CR.INVOICE_NUM
                            AND AI_CR.CANCELLED_DATE IS NOT NULL)
         AND ROWNUM = 1;

      RETURN 'N';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;
    END;

    -- 4. 兜底：若极端情况下反冲记录漏填 ATTRIBUTE3，走唯一函数索引 CUX_REIMB_INVOICE_H_U1
    --    精确检查 INVOICE_NUM = 原发票号 || '-1' 的有效 N_HEC/CREDIT 反冲记录
    BEGIN
      SELECT CR.INVOICE_NUM,
             NVL(CR.INT_STATUS, 'NEW')
        INTO X_CREDIT_INVOICE_NUM,
             X_CREDIT_STATUS
        FROM CUX_REIMB_INVOICE_H CR
       WHERE CASE CR.SOURCE
               WHEN 'N_HEC' THEN
                CR.SOURCE
             END = 'N_HEC'
         AND CASE CR.SOURCE
               WHEN 'N_HEC' THEN
                CR.ORG_ID
             END = L_COMPANY_CODE
         AND CASE CR.SOURCE
               WHEN 'N_HEC' THEN
                CR.INVOICE_NUM
             END = P_INVOICE_NUM || '-1'
         AND CR.INVOICE_TYPE_LOOKUP_CODE = 'CREDIT'
         AND NVL(CR.INT_STATUS, '#') <> 'CANCELLED'
         AND NOT EXISTS (SELECT 1
                           FROM AP_INVOICES_ALL AI_CR
                          WHERE AI_CR.ORG_ID = P_ORG_ID
                            AND AI_CR.INVOICE_NUM = CR.INVOICE_NUM
                            AND AI_CR.CANCELLED_DATE IS NOT NULL)
         AND ROWNUM = 1;

      RETURN 'N';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        NULL;
    END;

    -- 5. 接口表未发现有效反冲发票，放行推送资金
    RETURN 'Y';
  EXCEPTION
    WHEN OTHERS THEN
      -- 6. 异常时记录日志并封闭失败，宁可不推也不误付已反冲单据
      X_CREDIT_STATUS := 'CHECK_EXCEPTION';
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_CREDIT_REVERSAL 异常，ORG_ID=' ||
                                      P_ORG_ID || '，INVOICE_NUM=' ||
                                      P_INVOICE_NUM || '，SQLERRM=' ||
                                      SUBSTRB(SQLERRM, 1, 500));
      RETURN 'N';
  END CHECK_HEC_CREDIT_REVERSAL;
  PROCEDURE LOG(P_CONTENT IN VARCHAR2) AS
  BEGIN
    CUX_CONC_UTL.LOG_MSG(P_CONTENT);
  END;
  PROCEDURE UPDATE_STATUS(X_RETURN_STATUS OUT VARCHAR2,
                          X_RETURN_MSG    OUT VARCHAR2,
                          P_INTERFACE_ID  IN VARCHAR2,
                          P_ERROR_MSG     IN VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    BEGIN
      X_RETURN_STATUS := 'S';
      UPDATE CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CPII
         SET CPII.ERP_OP_MSG = P_ERROR_MSG
       WHERE 1 = 1
         AND CPII.INTERFACE_ID = P_INTERFACE_ID;
    EXCEPTION
      WHEN OTHERS THEN
        X_RETURN_STATUS := 'E';
        X_RETURN_MSG    := SUBSTR(SQLERRM, 1, 2000);
        UPDATE CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CPII
           SET CPII.ERP_OP_MSG = X_RETURN_MSG
         WHERE 1 = 1
           AND CPII.INTERFACE_ID = P_INTERFACE_ID;
    END;
    COMMIT;
  END;

  /*==================================================
  Procedure Name :
      invoice_hold
  Description:
      发票暂挂
  Argument:
                         p_invoice_id       IN NUMBER       发票ID
                        ,p_hold_lookup_code IN VARCHAR2     暂挂名
                        ,p_hold_reason      IN VARCHAR2     暂挂原因
  History:
      1.00  2016-09-28  SIE  Creation
  ==================================================*/
  PROCEDURE INVOICE_HOLD(P_INVOICE_ID       IN NUMBER,
                         P_HOLD_LOOKUP_CODE IN VARCHAR2,
                         P_HOLD_REASON      IN VARCHAR2,
                         X_RETURN_STATUS    OUT NOCOPY VARCHAR2,
                         X_MSG_COUNT        OUT NOCOPY NUMBER,
                         X_MSG_DATA         OUT NOCOPY VARCHAR2) IS
    L_API_NAME       CONSTANT VARCHAR2(30) := 'invoice_hold';
    L_API_VERSION    CONSTANT NUMBER := 1;
    L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'invoice_hold';

    L_HOLD_COUNT  NUMBER;
    L_ROWID       VARCHAR2(30);
    L_HOLD_ID     NUMBER;
    L_ORG_ID      NUMBER;
    L_INVOICE_NUM VARCHAR2(100);
  BEGIN

    MO_GLOBAL.INIT('ONT');

    SELECT ORG_ID, INVOICE_NUM
      INTO L_ORG_ID, L_INVOICE_NUM
      FROM AP_INVOICES_ALL
     WHERE INVOICE_ID = P_INVOICE_ID;

    SELECT COUNT(1)
      INTO L_HOLD_COUNT
      FROM AP_HOLDS_ALL H
     WHERE H.INVOICE_ID = P_INVOICE_ID
       AND H.RELEASE_LOOKUP_CODE IS NULL;

    IF L_HOLD_COUNT > 0 THEN
      X_MSG_DATA := '发票:' || L_INVOICE_NUM || '已暂挂,不能重复暂挂';
      RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    ELSE
      AP_HOLDS_PKG.INSERT_ROW(X_ROWID               => L_ROWID,
                              X_HOLD_ID             => L_HOLD_ID,
                              X_INVOICE_ID          => P_INVOICE_ID,
                              X_LINE_LOCATION_ID    => NULL,
                              X_HOLD_LOOKUP_CODE    => NVL(P_HOLD_LOOKUP_CODE,
                                                           G_DEFAULT_HOLD_LOOKUP_CODE),
                              X_LAST_UPDATE_DATE    => SYSDATE,
                              X_LAST_UPDATED_BY     => FND_GLOBAL.USER_ID,
                              X_HELD_BY             => FND_GLOBAL.USER_ID,
                              X_HOLD_DATE           => SYSDATE,
                              X_HOLD_REASON         => P_HOLD_REASON,
                              X_RELEASE_LOOKUP_CODE => NULL,
                              X_RELEASE_REASON      => NULL,
                              X_STATUS_FLAG         => NULL,
                              X_LAST_UPDATE_LOGIN   => FND_GLOBAL.USER_ID,
                              X_CREATION_DATE       => SYSDATE,
                              X_CREATED_BY          => FND_GLOBAL.USER_ID,
                              X_RESPONSIBILITY_ID   => '',
                              X_ATTRIBUTE1          => '',
                              X_ATTRIBUTE2          => '',
                              X_ATTRIBUTE3          => '',
                              X_ATTRIBUTE4          => '',
                              X_ATTRIBUTE5          => '',
                              X_ATTRIBUTE6          => '',
                              X_ATTRIBUTE7          => '',
                              X_ATTRIBUTE8          => '',
                              X_ATTRIBUTE9          => '',
                              X_ATTRIBUTE10         => '',
                              X_ATTRIBUTE11         => '',
                              X_ATTRIBUTE12         => '',
                              X_ATTRIBUTE13         => '',
                              X_ATTRIBUTE14         => '',
                              X_ATTRIBUTE15         => '',
                              X_ATTRIBUTE_CATEGORY  => '',
                              X_ORG_ID              => L_ORG_ID,
                              X_CALLING_SEQUENCE    => 'APXINWKB');
      COMMIT;
    END IF;

  EXCEPTION

    WHEN OTHERS THEN
      X_RETURN_STATUS := 'E';
      X_MSG_DATA      := X_MSG_DATA || SQLERRM;
      ROLLBACK;
  END INVOICE_HOLD;

  /*===============================================================
    Program Name:   GET_PLAN_ITEM_STR
    Author      :   ECHIZEN
    Created     :   2022-11-22
    Purpose     :   获取发票现金流计划占用串 (JSON 格式)
    Parameters  :
                 in     P_INVOICE_ID     -- 发票 ID
                 in     P_PAYMENT_AMOUNT -- 付款/计划占用金额
                 out    X_PLAN_ITEM_STR  -- 现金流占用串 JSON
                 out    X_ERR_MSG        -- 错误信息
    Return      :   无
    Description :   按发票分摊明细计算各事业部与现金流项目金额，支持预付款发票
                    与 4 类采购支付流程真实成本中心精准映射。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2022-11-22   ECHIZEN           Creation
    V1.1      2026-08-27   ECHIZEN_HUA       优化预付款与4类采购单据提取真实成本中心与费用编码
    V1.2      2026-08-27   ECHIZEN_HUA       预付款直接取发票行AILA，消除接口表关联笛卡尔积
  ===============================================================*/
  PROCEDURE GET_PLAN_ITEM_STR(P_INVOICE_ID     IN NUMBER,
                              P_PAYMENT_AMOUNT IN NUMBER,
                              X_PLAN_ITEM_STR  OUT VARCHAR2,
                              X_ERR_MSG        OUT VARCHAR2) IS
    V_CASH_TBL      CUX_CASH_TBL;
    V_COUNT         NUMBER := 0;
    V_SUM_AMOUNT    NUMBER := 0;
    V_CASH_NUMBER   VARCHAR2(100);
    V_BUSINESS_CASH VARCHAR2(100);
    V_ERROR_COUNT   NUMBER := 0;
    V_TAX_AMOUNT    NUMBER;

    -- 1. 游标定义：获取发票分摊明细及现金流提取维度
    CURSOR CUR_PLAN_ITEM IS
      -- 1.1 预付款发票分支：直接从发票行 AP_INVOICE_LINES_ALL 提取业务部门与费用编码（消除接口表关联笛卡尔积）
      SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
             NVL(AILA.ATTRIBUTE2, GCC.SEGMENT2) BUSINESS_SUBJECT,
             AIA.INVOICE_NUM,
             AIA.INVOICE_AMOUNT,
             AIA.INVOICE_ID,
             AILA.ATTRIBUTE1 HEC_EXPENSE_CODE,
             AIA.INVOICE_TYPE_LOOKUP_CODE,
             0 TAX_AMT,
             AILA.AMOUNT DIST_AMOUNT
        FROM AP_INVOICES_ALL      AIA,
             AP_INVOICE_LINES_ALL AILA,
             GL_CODE_COMBINATIONS GCC
       WHERE AIA.INVOICE_ID = AILA.INVOICE_ID
         AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX'
         AND GCC.SEGMENT3 <> '22210101'
         AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' -- 预付款发票
         AND AILA.AMOUNT <> 0
         AND AILA.DEFAULT_DIST_CCID = GCC.CODE_COMBINATION_ID
         AND AIA.INVOICE_ID = P_INVOICE_ID
      UNION ALL
      -- 1.2 非预付款应付发票分支：4类采购支付流程按应付发票接口行 CUX_REIMB_INVOICE_L 成本中心 SEGMENT2 更新
      SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
             CASE
               WHEN CRIH.ATTRIBUTE1 IN (
                 '对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）',
                 '对公支付单-OEM采购流程(包括进口)',
                 '对公支付单-模具采购流程(包括进口)',
                 '对公支付单-推广物料采购流程'
               ) THEN
                 NVL(CRIL.SEGMENT2, GCC.SEGMENT2) -- 4类采购单据优先取接口行成本中心
               ELSE
                 GCC.SEGMENT2                     -- 其他常规单据保持原分配行部门
             END BUSINESS_SUBJECT,
             AIA.INVOICE_NUM,
             AIA.INVOICE_AMOUNT,
             AIA.INVOICE_ID,
             CRIL.ATTRIBUTE1 HEC_EXPENSE_CODE,
             AIA.INVOICE_TYPE_LOOKUP_CODE,
             SUM(ZL.TAX_AMT) TAX_AMT,
             SUM(AIDA.AMOUNT) DIST_AMOUNT
        FROM AP_INVOICES_ALL              AIA,
             AP_INVOICE_LINES_ALL         AILA,
             AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
             GL_CODE_COMBINATIONS         GCC,
             ZX_LINES                     ZL,
             CUX_REIMB_INVOICE_H          CRIH,
             CUX_REIMB_INVOICE_L          CRIL
       WHERE AIA.INVOICE_ID = AIDA.INVOICE_ID
         AND AIA.INVOICE_ID = AILA.INVOICE_ID
         AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX'
         AND GCC.SEGMENT3 <> '22210101'
         AND AIA.INVOICE_TYPE_LOOKUP_CODE <> 'PREPAYMENT' -- 非预付款发票
         AND AILA.AMOUNT <> 0
         AND AILA.LINE_TYPE_LOOKUP_CODE <> 'PREPAY'       -- 排除项目是预付款的
         AND AIDA.INVOICE_LINE_NUMBER = AILA.LINE_NUMBER
         AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
         AND AILA.INVOICE_ID = ZL.TRX_ID(+)
         AND AILA.LINE_NUMBER = ZL.TRX_LINE_ID(+)
         AND NVL(ZL.CANCEL_FLAG(+), 'N') = 'N'
         AND AIA.INVOICE_ID = P_INVOICE_ID
         -- 关联应付发票接口行与头表
         AND TO_CHAR(CRIL.INVOICE_INTERFACE_ID(+)) = AILA.ATTRIBUTE11
         AND TO_CHAR(CRIL.INVOICE_LINE_ID(+)) = AILA.ATTRIBUTE12
         AND CRIL.INVOICE_INTERFACE_ID = CRIH.INVOICE_INTERFACE_ID(+)
       GROUP BY GCC.SEGMENT3,
                CASE
                  WHEN CRIH.ATTRIBUTE1 IN (
                    '对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）',
                    '对公支付单-OEM采购流程(包括进口)',
                    '对公支付单-模具采购流程(包括进口)',
                    '对公支付单-推广物料采购流程'
                  ) THEN
                    NVL(CRIL.SEGMENT2, GCC.SEGMENT2)
                  ELSE
                    GCC.SEGMENT2
                END,
                AIA.INVOICE_ID,
                AIA.INVOICE_NUM,
                AIA.INVOICE_AMOUNT,
                CRIL.ATTRIBUTE1,
                AIA.INVOICE_TYPE_LOOKUP_CODE;
  BEGIN
    V_CASH_TBL := CUX_CASH_TBL();

    -- 2. 循环各行进行现金流与事业部映射计算
    FOR REC_PLAN_ITEM IN CUR_PLAN_ITEM LOOP
      -- 2.1 检验会计科目/费用编码现金流项目关系是否有维护
      BEGIN
        IF REC_PLAN_ITEM.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND REC_PLAN_ITEM.HEC_EXPENSE_CODE IS NOT NULL THEN
          -- 预付款发票按 科目 + 费用编码 精确匹配
          SELECT CAC.CASH_NUMBER
            INTO V_CASH_NUMBER
            FROM CUX_ACCOUNT_CASH_RELATION CAC
           WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT
             AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_PLAN_ITEM.HEC_EXPENSE_CODE);
        ELSIF REC_PLAN_ITEM.HEC_EXPENSE_CODE IS NOT NULL THEN
          -- 应付发票优先按 科目 + 费用编码 匹配；未匹配到时回退到纯科目
          BEGIN
            SELECT CAC.CASH_NUMBER
              INTO V_CASH_NUMBER
              FROM CUX_ACCOUNT_CASH_RELATION CAC
             WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT
               AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_PLAN_ITEM.HEC_EXPENSE_CODE);
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              SELECT CAC.CASH_NUMBER
                INTO V_CASH_NUMBER
                FROM CUX_ACCOUNT_CASH_RELATION CAC
               WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT
                 AND CAC.ATTRIBUTE1 IS NULL;
          END;
        ELSE
          -- 默认按会计科目匹配
          SELECT CAC.CASH_NUMBER
            INTO V_CASH_NUMBER
            FROM CUX_ACCOUNT_CASH_RELATION CAC
           WHERE CAC.ACCOUNTING_SUBJECT = REC_PLAN_ITEM.ACCOUNTING_SUBJECT;
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          X_ERR_MSG     := X_ERR_MSG || '会计科目:' || REC_PLAN_ITEM.ACCOUNTING_SUBJECT ||
                           ',费用类型:' || NVL(REC_PLAN_ITEM.HEC_EXPENSE_CODE, '空') ||
                           '没有维护对应的现金流项目; ';
          V_ERROR_COUNT := V_ERROR_COUNT + 1;
      END;

      -- 2.2 检验COA事业部与现金流项事业部关系是否有维护
      BEGIN
        SELECT CBC.BUSINESS_CASH
          INTO V_BUSINESS_CASH
          FROM CUX_BUSINESS_CASH_RELATION CBC
         WHERE CBC.BUSINESS_SUBJECT = REC_PLAN_ITEM.BUSINESS_SUBJECT;
      EXCEPTION
        WHEN OTHERS THEN
          X_ERR_MSG     := X_ERR_MSG || 'COA事业部:' || REC_PLAN_ITEM.BUSINESS_SUBJECT ||
                           '没有维护对应的现金流项事业部; ';
          V_ERROR_COUNT := V_ERROR_COUNT + 1;
      END;

      -- 2.3 计算发票中分配行税额科目 22210101 对应的税额
      BEGIN
        SELECT NVL(SUM(AIDA.AMOUNT), 0)
          INTO V_TAX_AMOUNT
          FROM AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
               GL_CODE_COMBINATIONS         GCC
         WHERE AIDA.LINE_TYPE_LOOKUP_CODE = 'ITEM'
           AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
           AND GCC.SEGMENT3 = '22210101'
           AND AIDA.INVOICE_ID = REC_PLAN_ITEM.INVOICE_ID;
      EXCEPTION
        WHEN OTHERS THEN
          V_TAX_AMOUNT := 0;
      END;

      -- 2.4 按行分摊现金流金额
      V_COUNT := V_COUNT + 1;
      V_CASH_TBL.EXTEND;
      V_CASH_TBL(V_COUNT).BUSINESS_CASH := V_BUSINESS_CASH;
      V_CASH_TBL(V_COUNT).CASH_NUMBER := V_CASH_NUMBER;
      -- 现金流金额 S1 = 分配行金额 + 税行明细信息税额
      V_CASH_TBL(V_COUNT).AMOUNT := REC_PLAN_ITEM.DIST_AMOUNT + NVL(REC_PLAN_ITEM.TAX_AMT, 0);
      -- 加上分配行项目的税额 V1, 再按比例 * 付款金额
      V_CASH_TBL(V_COUNT).AMOUNT := ROUND(((V_CASH_TBL(V_COUNT).AMOUNT +
                                            (V_CASH_TBL(V_COUNT).AMOUNT / (REC_PLAN_ITEM.INVOICE_AMOUNT -
                                             V_TAX_AMOUNT) * V_TAX_AMOUNT)) /
                                           REC_PLAN_ITEM.INVOICE_AMOUNT) * P_PAYMENT_AMOUNT,
                                           2);
      V_SUM_AMOUNT := V_SUM_AMOUNT + V_CASH_TBL(V_COUNT).AMOUNT;
    END LOOP;

    -- 2.5 最后一条消除尾差
    IF V_COUNT > 0 THEN
      V_CASH_TBL(V_COUNT).AMOUNT := V_CASH_TBL(V_COUNT).AMOUNT + (P_PAYMENT_AMOUNT - V_SUM_AMOUNT);
    END IF;

    -- 2.6 有错误时抛出异常
    IF V_ERROR_COUNT > 0 THEN
      RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
    END IF;

    -- 3. 组装 JSON 计划占用串格式
    FOR I IN 1 .. V_CASH_TBL.COUNT LOOP
      IF I = 1 THEN
        X_PLAN_ITEM_STR := '{' || 'U:' || V_CASH_TBL(I).BUSINESS_CASH || ',Y:' || V_CASH_TBL(I)
                          .CASH_NUMBER || ',A:' || V_CASH_TBL(I).AMOUNT || '}';
      ELSE
        X_PLAN_ITEM_STR := X_PLAN_ITEM_STR || ',{' || 'U:' || V_CASH_TBL(I).BUSINESS_CASH ||
                           ',Y:' || V_CASH_TBL(I).CASH_NUMBER || ',A:' || V_CASH_TBL(I).AMOUNT || '}';
      END IF;
    END LOOP;

    IF X_PLAN_ITEM_STR IS NOT NULL THEN
      X_PLAN_ITEM_STR := '[' || X_PLAN_ITEM_STR || ']';
    END IF;

  EXCEPTION
    WHEN OTHERS THEN
      X_PLAN_ITEM_STR := NULL;
      X_ERR_MSG       := X_ERR_MSG || SQLERRM;
  END GET_PLAN_ITEM_STR;

  /*==================================================
  Procedure Name :
      push_schedule
  Description:
      付款计划推送
  Argument:
  History:
      1.00  2016-09-28  SIE          Creation
      1.01  2026-09-23  ECHIZEN_HUA  放大 V_PLAN_ITEM_STR 至 VARCHAR2(32767) 防 ORA-06502
      1.02  2026-09-29  liguanhua    恢复费控冻结付款行门禁；新增费控付款计划行级关联门禁，关联缺失跳过不推并记日志
      1.03  2026-12-30  liguanhua    新增费控反冲发票门禁，接口表存在未取消 N_HEC/CREDIT 反冲发票时拦截不推并记日志
  ==================================================*/
  PROCEDURE PUSH_SCHEDULE(X_RETURN_STATUS OUT VARCHAR2,
                          X_RETURN_MSG    OUT VARCHAR2,
                          P_ORG_ID        IN NUMBER,
                          P_INVOICE_NUM   IN VARCHAR2,
                          P_REPORT_FLAG   IN VARCHAR2 DEFAULT 'N',
                          P_USER          IN VARCHAR2 DEFAULT NULL,
                          X_ERR_COUNT     OUT NUMBER) IS

    V_INTERFACE_ID NUMBER;
    V_ERRCOUNT     NUMBER := 0;
    V_ERROR_MSG    VARCHAR2(1000);
    L_FLAG         NUMBER; --是否是事项申请单 --MOD BY IS_CHENMANQIONG 20190225 TB WT-229

    --付款计划
    CURSOR CUR_SCHEDULE IS
      SELECT 'AP' SYSTEM_SOURCE --来源系统代码
            ,
             AIA.ORG_ID,
             APS.INVOICE_ID || '-' || APS.PAYMENT_NUM BILL_NUMBER --单据编号
            ,
             APS.INVOICE_ID,
             AIA.CREATED_BY,
             APS.PAYMENT_NUM,
             AIA.ATTRIBUTE13, --现金流量事业部
             AIA.ATTRIBUTE14, --现金流量项目
             APS.ATTRIBUTE3 REQUEST_NO, --付款申请单号
             APS.ATTRIBUTE2 PLANNED_PAYMENT_ID, --付款计划行ID
             PV.VENDOR_NAME,
             PV.VENDOR_TYPE_LOOKUP_CODE,
             PV.SEGMENT1 VENDOR_NO,
             AIA.DOC_SEQUENCE_VALUE,
             AIA.INVOICE_NUM TRADE_CODE --来源单据编号
            ,
             NULL BIZ_TYPE --业务类型代码
            ,
             (SELECT XEP.FLEX_SEGMENT_VALUE
                FROM HR_OPERATING_UNITS OOD, GL_LEGAL_ENTITIES_BSVS XEP
               WHERE OOD.ORGANIZATION_ID = AIA.ORG_ID
                 AND OOD.DEFAULT_LEGAL_CONTEXT_ID = XEP.LEGAL_ENTITY_ID
                 AND ROWNUM = 1) COMPANY_CODE --机构代码
            ,
             AIA.ATTRIBUTE9 UNIT_CODE --部门代码
            ,
             AIA.ATTRIBUTE9， --mod by is_chenmanqiong 20190428 tb WT-3112
             NVL(AIA.ATTRIBUTE10, 'INTERFACE') PAYMENT_METHOD --付款方法
            ,
             REPLACE(AIA.ATTRIBUTE4, ' ', '') GATHER_ACCOUNT --收款账号 --modify by is_chenmanqiong 20180822 ERP-5016
            ,
             AIA.ATTRIBUTE1 GATHER_ACCOUNT_NAME --收款户名
            ,
             -- V1.5 2026-09-09 增加联行号清洗函数，消除分行维护误带入的制表符(Tab)与空格
             (SELECT CLEAN_BANK_NUM(EBA.BRANCH_NUMBER)
                FROM CE_BANK_BRANCHES_V EBA
               WHERE EBA.BRANCH_PARTY_ID = AIA.ATTRIBUTE3
                 AND ROWNUM = 1) GATHER_BRANCH_BANK_NUM --收款联行号
            ,
             (SELECT TRIM(REPLACE(EBA.BANK_BRANCH_NAME, CHR(9), ''))
                FROM CE_BANK_BRANCHES_V EBA
               WHERE EBA.BRANCH_PARTY_ID = AIA.ATTRIBUTE3
                 AND ROWNUM = 1) GATHER_BRANCH_BANK_NAME --收款分行名称
            ,
             NULL GATHER_BANK_NUM --收款银行编号
            ,
             (SELECT EBA.BANK_NAME
                FROM CE_BANKS_V EBA
               WHERE EBA.BANK_PARTY_ID = AIA.ATTRIBUTE2
                 AND ROWNUM = 1) GATHER_BANK_NAME --收款银行名称
            ,
             AIA.ATTRIBUTE12 PROP_FLAG --公私标志
            ,
             '00' GATHER_BOOK_CARD --收款卡折标志
            ,
             DECODE(AIA.ATTRIBUTE10, 'CUTPAYMENT', '1', '0') PAYED_FLAG --付款标识
            ,
             AIA.VENDOR_ID,
             DECODE(APS.PAYMENT_STATUS_FLAG,
                    'P',
                    APS.AMOUNT_REMAINING,
                    APS.GROSS_AMOUNT) AMOUNT --金额
            ,
             AIA.INVOICE_CURRENCY_CODE CURRENCY --币种
            ,
             NULL SUMMARY --摘要
             -- APS.REMITTANCE_MESSAGE1 SUMMARY --摘要
            ,
             APS.DUE_DATE PLAN_PAYMEN_DATE --计划付款时间
            ,
             SYSDATE CREATION_DATE --创建日期
            ,
             SYSDATE LAST_UPDATE_DATE --最后更新日期
            ,
             '0' READ_FLAG --资金读取标志

        FROM AP_INVOICES_ALL          AIA,
             AP_PAYMENT_SCHEDULES_ALL APS,
             PO_VENDORS               PV

       WHERE AIA.PAYMENT_STATUS_FLAG <> 'Y'
         AND AIA.INVOICE_ID = APS.INVOICE_ID
         AND AIA.VENDOR_ID = PV.VENDOR_ID(+)
         AND APS.DUE_DATE <= SYSDATE --小于等于系统日期
         AND APS.HOLD_FLAG = 'N' --没暂挂
            --AND aps.payment_status_flag <> 'Y' --未付完
         AND APS.AMOUNT_REMAINING > 0
         AND NVL(AIA.ATTRIBUTE10, '@@') <> 'RXT' --付款方式为融信通的不传
         AND NVL(AIA.ATTRIBUTE10, '@@') <> 'DEDPAY' --抵冲货款付款方式的发票不传资金
         AND NOT EXISTS --抵充货款(DEDPAY)计划付款行维度排除：APS 回链到 DEDPAY 接口计划行的不推资金（V1.2 2026-08-12）
               (SELECT 1
                  FROM CUX_PAYMENT_SCHEDULES CPS,
                       HR_OPERATING_UNITS    HOU
                 WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
                   AND HOU.ORGANIZATION_ID = APS.ORG_ID
                   AND TRIM(HOU.SHORT_CODE) = TO_CHAR(CPS.ORG_ID) --V1.2.1 2026-08-13 加 TRIM 防空格导致排除失效
                   AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID OR
                       APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%' OR
                       APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%' OR
                       APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID OR
                       APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID)))
         AND NOT EXISTS -- 费控发票门禁：若发票在费控付款计划接口表存在，但尚未全部重构成功(COMPLETED/SUCCESS)，则禁止推送到资金系统，防止默认付款计划被过早支付（V1.4 2026-08-31）
               (SELECT 1
                  FROM CUX_PAYMENT_SCHEDULES CPS
                 WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
                   AND CPS.EXPENSE_DOC_NUM = AIA.INVOICE_NUM
                   AND NVL(CPS.INT_STATUS, '#') NOT IN ('COMPLETED', 'SUCCESS', 'S'))
         AND NOT EXISTS -- 费控冻结付款行门禁：若当前付款计划行对应的费控计划付款行为冻结状态(FROZEN_FLAG='Y')，禁止推送到资金系统（V1.6 2026-09-29 恢复 2026-09-16 版本）
               (SELECT 1
                  FROM CUX_PAYMENT_SCHEDULES CPS
                 WHERE CPS.SOURCE_CODE IN ('N_HEC', 'HEC')
                   AND CPS.EXPENSE_DOC_NUM = AIA.INVOICE_NUM
                   AND NVL(CPS.FROZEN_FLAG, 'N') = 'Y'
                   AND ((CPS.APS_PAYMENT_NUM IS NOT NULL
                         AND APS.PAYMENT_NUM = CPS.APS_PAYMENT_NUM)
                     OR (CPS.APS_PAYMENT_NUM IS NULL
                         AND (APS.ATTRIBUTE2 = CPS.SOURCE_ID
                          OR APS.ATTRIBUTE2 LIKE CPS.SOURCE_ID || '-%'
                          OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID || '-%'
                          OR APS.ATTRIBUTE2 LIKE '%-' || CPS.SOURCE_ID
                          OR APS.ATTRIBUTE2 = TO_CHAR(CPS.PLANNED_PAYMENT_ID)))))
         AND NVL(AIA.ATTRIBUTE10, '@@') <> 'NOPAYMENT'
         AND NVL(APS.ATTRIBUTE1, 'N') = 'N' --未传输资金接口
         AND (P_USER IS NULL OR EXISTS
              (SELECT 1
                 FROM PER_ALL_PEOPLE_F PPF, FND_USER FU
                WHERE PPF.PERSON_ID = FU.EMPLOYEE_ID
                  AND FU.USER_ID = AIA.CREATED_BY
                  AND PPF.ATTRIBUTE2 = P_USER))
         AND NOT EXISTS
       (SELECT 1
                FROM AP_HOLDS_ALL AHA
               WHERE AHA.RELEASE_LOOKUP_CODE IS NULL
                 AND AHA.INVOICE_ID = AIA.INVOICE_ID) --发票没被暂挂
         AND AP_INVOICES_PKG.GET_APPROVAL_STATUS(AIA.INVOICE_ID,
                                                 AIA.INVOICE_AMOUNT,
                                                 AIA.PAYMENT_STATUS_FLAG,
                                                 AIA.INVOICE_TYPE_LOOKUP_CODE) IN
             ('APPROVED', 'UNPAID') --已验证、未付
         AND AIA.ORG_ID = NVL(P_ORG_ID, AIA.ORG_ID)
         AND AIA.INVOICE_NUM = NVL(P_INVOICE_NUM, AIA.INVOICE_NUM)
         AND EXISTS
       (SELECT 1
                FROM FND_LOOKUP_VALUES_VL FLV
               WHERE 1 = 1
                 AND FLV.LOOKUP_TYPE = 'CUX_AP_SCHEDULE_2_HFM_EXC'
                 AND NVL(FLV.ENABLED_FLAG, 'N') <> 'N'
                 AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                     NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1)
                 AND FLV.MEANING = AIA.ORG_ID);

    /*AND NOT EXISTS (SELECT 1
     FROM hfmdev.cp_payment_in_interface@to_hfm cpi
    WHERE cpi.system_source = 'AP'
      AND cpi.bill_number = aps.invoice_id || '-' ||
          aps.payment_num
      AND cpi.trade_code = aia.invoice_num
      AND cpi.read_flag = '0'); --已经传输过且资金系统未读*/
    V_VENDOR_NAME   VARCHAR2(400);
    -- 1.0 计划占用串局部变量放大至 32767 字符，防止分摊行过多时拼接溢出报错 ORA-06502
    V_PLAN_ITEM_STR VARCHAR2(32767);
    V_ERR_MSG       VARCHAR2(3000);
    V_SEP           VARCHAR2(20);
    V_LINE_STR      VARCHAR2(20000);
    V_PROP_FLAG     VARCHAR2(10);
    V_DEPART_NO     VARCHAR2(10);
    V_OU_NAME       VARCHAR2(100);
    L_DUMMY         NUMBER;
    --START ADD BY FENGWENXIONG@20210723
    L_COUNTRY            VARCHAR2(32);
    L_SUPPLY_CENTER_NAME VARCHAR2(240);
    L_USER_NAME          VARCHAR2(4000);
    --END ADD BY FENGWENXIONG@20210723
    -- V1.6 2026-09-29 行级关联门禁校验结果（Y/W/N）与拦截计数
    V_LINK_CHECK     VARCHAR2(1);
    V_LINK_BLOCK_CNT NUMBER := 0;
    -- V1.7 2026-12-30 反冲发票门禁校验结果（Y/N）、命中反冲票信息与拦截计数
    V_CREDIT_CHECK       VARCHAR2(1);
    V_CREDIT_INVOICE_NUM VARCHAR2(100);
    V_CREDIT_STATUS      VARCHAR2(50);
    V_CREDIT_BLOCK_CNT   NUMBER := 0;
  BEGIN
    --add by IS_CHENMANQIONG 20180402 begin
    -- 验证参数
    LOOP
      SELECT COUNT(1)
        INTO L_DUMMY
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE = 'R' --modiry by IS_CHENMANQIONG 20180409
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID < FND_GLOBAL.CONC_REQUEST_ID
         AND FCR.ARGUMENT1 = NVL(TO_CHAR(P_ORG_ID), FCR.ARGUMENT1)
         AND FCR.ARGUMENT2 = NVL(P_INVOICE_NUM, FCR.ARGUMENT2)
         AND FCR.ARGUMENT3 = NVL(P_REPORT_FLAG, FCR.ARGUMENT3)
         AND FCR.ARGUMENT4 = NVL(P_USER, FCR.ARGUMENT4);

      DBMS_LOCK.SLEEP(3);

      EXIT WHEN L_DUMMY = 0;
    END LOOP;

    CUX_CONC_UTL.LOG_HEADER;
    BEGIN
      SELECT HOU.NAME
        INTO V_OU_NAME
        FROM HR_OPERATING_UNITS HOU
       WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
    EXCEPTION
      WHEN OTHERS THEN
        V_OU_NAME := NULL;
    END;
    X_RETURN_STATUS                      := 'S';
    HTML_REPORT_PKG.V_REPORT_OUTPUT_MODE := 'F';
    V_SEP                                := '@';
    HTML_REPORT_PKG.HTML_TITLE(P_PROGRAM_TITLE => 'CUX_推送付款计划报表',
                               P_REPORT_TITLE  => 'CUX_推送付款计划报表');

    HTML_REPORT_PKG.OUTPUT_LINE(P_OUTPUT_STR => '报表运行时间：' ||
                                                TO_CHAR(SYSDATE,
                                                        'yyyy-mm-dd hh24:mi:ss') ||
                                                '<br>' || '业务实体:' ||
                                                V_OU_NAME || '<br>');

    HTML_REPORT_PKG.OUTPUT_LINE(P_OUTPUT_STR => '<table  width=100% style="border-collapse:collapse; border:none; font-family: 宋体; font-size: 9pt" border=1 bordercolor=#000000 cellspacing="0">');
    V_LINE_STR := '发票编号,  付款金额,  供应商, 收款户名,  收款账号, 公私标识,摘要,  计划付款时间,凭证编号,成本中心,资金接收人,';
    HTML_REPORT_PKG.LINE_TITLE(P_TITLE_STRING    => V_LINE_STR,
                               P_WITH_OTHER_ATTR => 'Y',
                               P_ATTR_DELIMITER  => '*');

    --抓取收款计划插入资金系统接口表
    FOR REC_SCHEDULE IN CUR_SCHEDULE LOOP
      -- 0. V1.6 2026-09-29 liguanhua 费控付款计划行级关联门禁：
      --    费控发票付款计划行未关联到非冻结已完成的费控计划付款行时跳过不推（不计错误数，避免每轮并发报警告），
      --    日志列出单据与原因，便于财务补关联或维护快码 CUX_AP_SCHE_HFM_NOLINK_EXC 放行。
      V_LINK_CHECK := CHECK_HEC_SCHEDULE_LINK(P_INVOICE_NUM => REC_SCHEDULE.TRADE_CODE,
                                              P_PAYMENT_NUM => REC_SCHEDULE.PAYMENT_NUM,
                                              P_ATTRIBUTE2  => REC_SCHEDULE.PLANNED_PAYMENT_ID);
      IF V_LINK_CHECK = 'N' THEN
        V_LINK_BLOCK_CNT := V_LINK_BLOCK_CNT + 1;
        LOG('付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
            REC_SCHEDULE.TRADE_CODE || ',ATTRIBUTE2=' ||
            NVL(REC_SCHEDULE.PLANNED_PAYMENT_ID, '<空>') ||
            ' 费控付款计划行未关联费控计划付款行(或关联行冻结/未完成)，已拦截不推送资金系统');
        GOTO NEXT_LOOP;
      ELSIF V_LINK_CHECK = 'W' THEN
        LOG('付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
            REC_SCHEDULE.TRADE_CODE ||
            ' 关联缺失但命中快码 CUX_AP_SCHE_HFM_NOLINK_EXC 白名单，人工放行推送');
      END IF;

      -- 0.1 V1.7 2026-12-30 liguanhua 费控反冲发票门禁：
      --     推送资金前校验 CUX_REIMB_INVOICE_H(N_HEC/CREDIT) 是否存在未取消的反冲发票，
      --     存在则跳过不推资金（不计 V_ERRCOUNT 避免定时请求持续报警告），日志输出完整反冲单据信息。
      V_CREDIT_CHECK := CHECK_HEC_CREDIT_REVERSAL(P_ORG_ID             => REC_SCHEDULE.ORG_ID,
                                                  P_INVOICE_NUM        => REC_SCHEDULE.TRADE_CODE,
                                                  X_CREDIT_INVOICE_NUM => V_CREDIT_INVOICE_NUM,
                                                  X_CREDIT_STATUS      => V_CREDIT_STATUS);
      IF V_CREDIT_CHECK = 'N' THEN
        V_CREDIT_BLOCK_CNT := V_CREDIT_BLOCK_CNT + 1;
        LOG('付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
            REC_SCHEDULE.TRADE_CODE || ',ORG_ID=' || REC_SCHEDULE.ORG_ID ||
            ' 在费控接口表存在有效反冲发票(' ||
            NVL(V_CREDIT_INVOICE_NUM, '<未知>') || ',状态=' ||
            NVL(V_CREDIT_STATUS, '<未知>') || ')，已拦截不推送资金系统');
        GOTO NEXT_LOOP;
      END IF;

      --检查部门代码
      /*IF REC_SCHEDULE.UNIT_CODE IS NULL THEN
        LOG('付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
            REC_SCHEDULE.TRADE_CODE || '没有维护部门代码');
        V_ERRCOUNT := V_ERRCOUNT + 1;
        GOTO NEXT_LOOP;
      ELSE*/
      --add by sery 20161212 begin 优先取对应的值集
      BEGIN
        SELECT TRIM(FLV.DESCRIPTION)
          INTO REC_SCHEDULE.UNIT_CODE
          FROM FND_LOOKUP_VALUES_VL FLV
         WHERE FLV.LOOKUP_TYPE = 'CUX_COST_CENTER_UPDATE'
           AND TO_CHAR(FLV.LOOKUP_CODE) = REC_SCHEDULE.CREATED_BY
           AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE - 1) AND
               NVL(FLV.END_DATE_ACTIVE, SYSDATE + 1);
      EXCEPTION
        WHEN OTHERS THEN
          NULL;
      END;
      --add by sery 20161212 begin
      IF REC_SCHEDULE.UNIT_CODE IS NOT NULL THEN
        --不为空,检查部门代码是否有效
        BEGIN
          SELECT FFV.FLEX_VALUE
            INTO V_DEPART_NO
            FROM FND_FLEX_VALUES_VL FFV, FND_FLEX_VALUE_SETS FFVS
           WHERE FFV.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID
             AND FFVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
             AND FFV.STRUCTURED_HIERARCHY_LEVEL = 49 --一级
             AND (SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE - 1) AND
                 NVL(FFV.END_DATE_ACTIVE, SYSDATE + 1))
             AND TRIM(REC_SCHEDULE.UNIT_CODE) LIKE FFV.FLEX_VALUE || '%';
        EXCEPTION
          WHEN OTHERS THEN
            V_ERROR_MSG := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                           REC_SCHEDULE.TRADE_CODE ||
                           '底层部门代码有误,不能获取到一级部门,传过来的部门代码是:' ||
                           REC_SCHEDULE.UNIT_CODE;
            LOG(V_ERROR_MSG);
            V_ERRCOUNT := V_ERRCOUNT + 1;
            GOTO NEXT_LOOP;
        END;
      END IF;
      --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 START
      SELECT COUNT(1)
        INTO L_FLAG
        FROM AP_PAYMENT_SCHEDULES_ALL T
       WHERE T.INVOICE_ID = REC_SCHEDULE.INVOICE_ID
         AND T.PAYMENT_NUM = REC_SCHEDULE.PAYMENT_NUM
         AND EXISTS (SELECT 1
                FROM CUX_PAYMENT_SCHEDULES CPS
               WHERE CPS.INTERFACE_ID = T.ATTRIBUTE4
                 AND CPS.ATTRIBUTE3 LIKE 'X%');

      --当收款户名为空时，相关收款人银行信息取供应商银行
      IF L_FLAG = 0 THEN
        IF REC_SCHEDULE.GATHER_ACCOUNT_NAME IS NULL THEN
          BEGIN
             SELECT REPLACE(IEB.BANK_ACCOUNT_NUM, ' ', ''), --modify by is_chenmanqiong 20180822 ERP-5016
                    IEB.BANK_ACCOUNT_NAME,
                    -- V1.5 2026-09-09 供应商分行联行号清洗
                    CLEAN_BANK_NUM(CBB.BRANCH_NUMBER),
                    TRIM(REPLACE(CBB.BANK_BRANCH_NAME, CHR(9), '')),
                    CLEAN_BANK_NUM(CB.BANK_NUMBER),
                    CB.BANK_NAME,
                    IEB.ATTRIBUTE1

              INTO REC_SCHEDULE.GATHER_ACCOUNT --收款账号
                  ,
                   REC_SCHEDULE.GATHER_ACCOUNT_NAME --收款户名
                  ,
                   REC_SCHEDULE.GATHER_BRANCH_BANK_NUM --收款联行号
                  ,
                   REC_SCHEDULE.GATHER_BRANCH_BANK_NAME --收款分行名称
                  ,
                   REC_SCHEDULE.GATHER_BANK_NUM --收款银行编号
                  ,
                   REC_SCHEDULE.GATHER_BANK_NAME --收款银行名称
                  ,
                   REC_SCHEDULE.PROP_FLAG --公私标志

              FROM AP_SUPPLIERS            ASP,
                   IBY_EXT_BANK_ACCOUNTS   IEB,
                   IBY_EXTERNAL_PAYEES_ALL IEP,
                   IBY_PMT_INSTR_USES_ALL  USES,
                   CE_BANKS_V              CB,
                   CE_BANK_BRANCHES_V      CBB
             WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
               AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
               AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
               AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
               AND IEP.PARTY_SITE_ID IS NULL
               AND IEP.SUPPLIER_SITE_ID IS NULL
               AND IEP.ORG_ID IS NULL
               AND USES.START_DATE <= SYSDATE
               AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
               AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
               AND IEB.BRANCH_ID = CBB.BRANCH_PARTY_ID
               AND IEB.BANK_ID = CB.BANK_PARTY_ID
               AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
          EXCEPTION
            WHEN OTHERS THEN
              --取不到默认供应商名称
              SELECT ASP.VENDOR_NAME
                INTO REC_SCHEDULE.GATHER_ACCOUNT_NAME
                FROM AP_SUPPLIERS ASP
               WHERE ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
              REC_SCHEDULE.GATHER_ACCOUNT := NULL; --收款账号
              --rec_schedule.gather_account_name     := ''; --收款户名
              REC_SCHEDULE.GATHER_BRANCH_BANK_NUM  := NULL; --收款联行号
              REC_SCHEDULE.GATHER_BRANCH_BANK_NAME := NULL; --收款分行名称
              REC_SCHEDULE.GATHER_BANK_NUM         := NULL; --收款银行编号
              REC_SCHEDULE.GATHER_BANK_NAME        := NULL; --收款银行名称
              REC_SCHEDULE.PROP_FLAG               := NULL; --公私标志
          END;
        END IF;
      ELSE
        IF (REC_SCHEDULE.GATHER_ACCOUNT IS NULL) OR
           (REC_SCHEDULE.GATHER_ACCOUNT_NAME IS NULL) OR
           (REC_SCHEDULE.GATHER_BRANCH_BANK_NAME IS NULL) OR
           (REC_SCHEDULE.GATHER_BANK_NAME IS NULL) THEN
          V_ERROR_MSG := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                         REC_SCHEDULE.TRADE_CODE || '银行账户信息为空，推送失败';
          LOG(V_ERROR_MSG);
          V_ERRCOUNT := V_ERRCOUNT + 1;
          GOTO NEXT_LOOP;
        END IF;
      END IF;
      --MOD BY IS_CHENMANQIONG 20190225 TB WT-229 END

      IF REC_SCHEDULE.PROP_FLAG IS NULL THEN
        IF REC_SCHEDULE.VENDOR_TYPE_LOOKUP_CODE = 'EMPLOYEE' THEN
          BEGIN
            SELECT NVL(IEB.ATTRIBUTE1, '0')
              INTO REC_SCHEDULE.PROP_FLAG --公私标志
              FROM AP_SUPPLIERS            ASP,
                   IBY_EXT_BANK_ACCOUNTS   IEB,
                   IBY_EXTERNAL_PAYEES_ALL IEP,
                   IBY_PMT_INSTR_USES_ALL  USES
             WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
               AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
               AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
               AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
               AND IEP.PARTY_SITE_ID IS NULL
               AND IEP.SUPPLIER_SITE_ID IS NULL
               AND IEP.ORG_ID IS NULL
               AND USES.START_DATE <= SYSDATE
               AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
               AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
               AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
          EXCEPTION
            WHEN OTHERS THEN
              REC_SCHEDULE.PROP_FLAG := '0'; --公私标志,0为对私标识
          END;
        ELSE
          BEGIN
            SELECT NVL(IEB.ATTRIBUTE1, '1')
              INTO REC_SCHEDULE.PROP_FLAG --公私标志
              FROM AP_SUPPLIERS            ASP,
                   IBY_EXT_BANK_ACCOUNTS   IEB,
                   IBY_EXTERNAL_PAYEES_ALL IEP,
                   IBY_PMT_INSTR_USES_ALL  USES
             WHERE IEP.EXT_PAYEE_ID = USES.EXT_PMT_PARTY_ID
               AND IEP.PAYMENT_FUNCTION = 'PAYABLES_DISB'
               AND USES.INSTRUMENT_ID = IEB.EXT_BANK_ACCOUNT_ID
               AND IEP.PAYEE_PARTY_ID = ASP.PARTY_ID
               AND IEP.PARTY_SITE_ID IS NULL
               AND IEP.SUPPLIER_SITE_ID IS NULL
               AND IEP.ORG_ID IS NULL
               AND USES.START_DATE <= SYSDATE
               AND NVL(USES.END_DATE, SYSDATE + 1) > SYSDATE
               AND USES.INSTRUMENT_TYPE = 'BANKACCOUNT'
               AND ASP.VENDOR_ID = REC_SCHEDULE.VENDOR_ID;
          EXCEPTION
            WHEN OTHERS THEN
              REC_SCHEDULE.PROP_FLAG := '1'; --公私标志,0为对公标识
          END;
        END IF;
      END IF;
      --收款账号为空传0
      IF REC_SCHEDULE.GATHER_ACCOUNT IS NULL THEN
        REC_SCHEDULE.GATHER_ACCOUNT := '0';
      END IF;
      -- 1.2 收款联行号清洗与为空传12个0兜底（V1.5 2026-09-09）
      IF REC_SCHEDULE.GATHER_BRANCH_BANK_NUM IS NULL THEN
        REC_SCHEDULE.GATHER_BRANCH_BANK_NUM := '000000000000';
      ELSE
        REC_SCHEDULE.GATHER_BRANCH_BANK_NUM := CLEAN_BANK_NUM(REC_SCHEDULE.GATHER_BRANCH_BANK_NUM);
      END IF;
      -- 1.3 收款银行编号本地清洗（V1.6 2026-09-09 避免远端 DBLink INSERT 调用本地函数引发 ORA-00904）
      REC_SCHEDULE.GATHER_BANK_NUM := CLEAN_BANK_NUM(REC_SCHEDULE.GATHER_BANK_NUM);

      BEGIN
        V_INTERFACE_ID := CP_PAYMENT_IN_INTERFACE_S.NEXTVAL;
        --获取计划占用串
        IF (REC_SCHEDULE.ATTRIBUTE13 IS NOT NULL AND
           REC_SCHEDULE.ATTRIBUTE14 IS NOT NULL) THEN
          V_PLAN_ITEM_STR := '[{' || 'U:' || REC_SCHEDULE.ATTRIBUTE13 ||
                             ',Y:' || REC_SCHEDULE.ATTRIBUTE14 || ',A:' ||
                             REC_SCHEDULE.AMOUNT || '}]';
        ELSE
          GET_PLAN_ITEM_STR(REC_SCHEDULE.INVOICE_ID,
                            REC_SCHEDULE.AMOUNT,
                            V_PLAN_ITEM_STR,
                            V_ERR_MSG);
        END IF;

        IF V_PLAN_ITEM_STR IS NULL THEN
          V_ERROR_MSG := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                         REC_SCHEDULE.TRADE_CODE || '计划占用串获取失败,原因：' ||
                         V_ERR_MSG;
          LOG(V_ERROR_MSG);
          V_ERRCOUNT := V_ERRCOUNT + 1;
          GOTO NEXT_LOOP;
        END IF;

        --add by fengwenxiong@20210723 增加资金接收人
        --获取银行所属国家
        BEGIN
          SELECT BN.COUNTRY
            INTO L_COUNTRY
            FROM BCDL_BANK_NUM@TO_HFM.AULDEY.COM BN
           WHERE BN.BANK_NUM = REC_SCHEDULE.GATHER_BRANCH_BANK_NUM;
          --begin:add by cshenyang 20211118 添加报错消息
        EXCEPTION
          WHEN OTHERS THEN
            V_ERROR_MSG := '未在资金找到收款方银行【' ||
                           REC_SCHEDULE.GATHER_BRANCH_BANK_NUM || '】';
            LOG(V_ERROR_MSG);
            V_ERRCOUNT := V_ERRCOUNT + 1;
            GOTO NEXT_LOOP;
        END;
        --end:add by cshenyang

        --获取资金有权限查询对应单据的用户
        BEGIN
          SELECT LISTAGG(TMP.USER_NAME, ',') WITHIN GROUP(ORDER BY TMP.USER_NAME)
            INTO L_USER_NAME
            FROM (SELECT CSV.USER_NAME
                    FROM CUX_HFM_SYS_CODE_V CSV
                   WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_CUTPAYMENT_103'
                     AND REC_SCHEDULE.PAYMENT_METHOD = 'CUTPAYMENT'
                     AND REC_SCHEDULE.COMPANY_CODE = 103
                     AND L_COUNTRY <> 'CHN'
                  UNION
                  SELECT CSV.USER_NAME
                    FROM CUX_HFM_SYS_CODE_V CSV
                   WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_CUTPAYMENT_100'
                     AND REC_SCHEDULE.PAYMENT_METHOD = 'CUTPAYMENT'
                     AND REC_SCHEDULE.COMPANY_CODE = 100
                     AND L_COUNTRY <> 'CHN'
                  UNION
                  SELECT CSV.USER_NAME
                    FROM CUX_HFM_SYS_CODE_V CSV
                   WHERE CSV.CODE = 'BATCH_PAY_OVERSEA_100-103'
                     AND REC_SCHEDULE.PAYMENT_METHOD <> 'CUTPAYMENT'
                     AND REC_SCHEDULE.COMPANY_CODE IN (100, 103)
                     AND L_COUNTRY <> 'CHN'
                  UNION
                  SELECT CSV.USER_NAME
                    FROM CUX_HFM_SYS_CODE_V CSV
                   WHERE CSV.CODE = 'SUPPLY_CHAIN_FRONT'
                     AND REC_SCHEDULE.UNIT_CODE IN
                         (SELECT SCV.CODE_VALUE
                            FROM SYS_CODES@TO_HFM.AULDEY.COM       SC,
                                 SYS_CODE_VALUES@TO_HFM.AULDEY.COM SCV
                           WHERE SC.CODE_ID = SCV.CODE_ID
                             AND SC.CODE = 'SUPPLY_CHAIN_FRONT_CENTER'
                             AND SC.ENABLED_FLAG = 'Y'
                             AND SCV.ENABLED_FLAG = 'Y')
                  UNION
                  SELECT CSV.USER_NAME
                    FROM CUX_HFM_SYS_CODE_V CSV
                   WHERE CSV.CODE = 'SUPPLY_CHAIN_BACKGROUND'
                     AND REC_SCHEDULE.UNIT_CODE IN
                         (SELECT SCV.CODE_VALUE
                            FROM SYS_CODES@TO_HFM.AULDEY.COM       SC,
                                 SYS_CODE_VALUES@TO_HFM.AULDEY.COM SCV
                           WHERE SC.CODE_ID = SCV.CODE_ID
                             AND SC.CODE = 'SUPPLY_CHAIN_BACKGROUND_CENTER'
                             AND SC.ENABLED_FLAG = 'Y'
                             AND SCV.ENABLED_FLAG = 'Y')
                  UNION
                  SELECT SU.DESCRIPTION USER_NAME
                    FROM CP_ACCOUNT_RIGHT_BASE_INFO@TO_HFM.AULDEY.COM ARBI,
                         CP_ACCOUNT_RIGHT_UNIT_INFO@TO_HFM.AULDEY.COM ARUI,
                         SYS_USER@TO_HFM.AULDEY.COM                   SU
                   WHERE ARBI.BASE_ID = ARUI.BASE_ID
                     AND ARBI.USER_ID = SU.USER_ID
                     AND ARUI.UNIT_CODE = V_DEPART_NO
                     AND SU.END_DATE IS NULL
                     AND NOT EXISTS
                   (SELECT 1
                            FROM DUAL
                           WHERE L_COUNTRY <> 'CHN'
                             AND REC_SCHEDULE.COMPANY_CODE IN (100, 103))) TMP;
        EXCEPTION
          WHEN OTHERS THEN
            L_USER_NAME := '资金未配置对应的接收人，请到资金给对应人员分配成本中心权限!';
        END;

        --查询成本中心名称
        BEGIN
          SELECT FFV.DESCRIPTION
            INTO L_SUPPLY_CENTER_NAME
            FROM FND_FLEX_VALUES_VL FFV, FND_FLEX_VALUE_SETS FFVS
           WHERE FFV.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID
             AND FFVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
             AND (SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE - 1) AND
                 NVL(FFV.END_DATE_ACTIVE, SYSDATE + 1))
             AND FFV.FLEX_VALUE = REC_SCHEDULE.UNIT_CODE;
        EXCEPTION
          WHEN OTHERS THEN
            --L_SUPPLY_CENTER_NAME := '未查询到对应的成本中心名称';
            --ADD BY CZR@20220824
            V_ERROR_MSG := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                           REC_SCHEDULE.TRADE_CODE || '未查询到对应的成本中心名称';
            LOG(V_ERROR_MSG);
            V_ERRCOUNT := V_ERRCOUNT + 1;
            ROLLBACK;
            GOTO NEXT_LOOP;
        END;
        --end add by fengwenxiong@20210723

        SELECT DECODE(REC_SCHEDULE.PROP_FLAG, '1', '对公', '对私')
          INTO V_PROP_FLAG
          FROM DUAL;
        V_LINE_STR := REC_SCHEDULE.TRADE_CODE || V_SEP ||
                      REC_SCHEDULE.AMOUNT || V_SEP ||
                      REC_SCHEDULE.VENDOR_NAME || V_SEP ||
                      REC_SCHEDULE.GATHER_ACCOUNT_NAME || V_SEP ||
                      REC_SCHEDULE.GATHER_ACCOUNT || V_SEP || V_PROP_FLAG ||
                      V_SEP || REC_SCHEDULE.SUMMARY || V_SEP ||
                      TO_CHAR(REC_SCHEDULE.PLAN_PAYMEN_DATE, 'yyyy-mm-dd') ||
                      V_SEP || REC_SCHEDULE.DOC_SEQUENCE_VALUE || V_SEP ||
                      L_SUPPLY_CENTER_NAME || V_SEP || L_USER_NAME || V_SEP;
        HTML_REPORT_PKG.LINE_TITLE(P_TITLE_STRING    => V_LINE_STR,
                                   P_DELIMITER       => V_SEP,
                                   P_WITH_OTHER_ATTR => 'Y',
                                   P_ATTR_DELIMITER  => '***');

        IF P_REPORT_FLAG = 'N' THEN
          INSERT INTO CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM
            (INTERFACE_ID,
             SYSTEM_SOURCE,
             BILL_NUMBER,
             TRADE_CODE,
             BIZ_TYPE,
             COMPANY_CODE,
             PAYMENT_METHOD,
             GATHER_ACCOUNT,
             GATHER_ACCOUNT_NAME,
             GATHER_BRANCH_BANK_NUM,
             GATHER_BRANCH_BANK_NAME,
             GATHER_BANK_NUM,
             GATHER_BANK_NAME,
             PROP_FLAG,
             GATHER_BOOK_CARD,
             PAYED_FLAG,
             AMOUNT,
             CURRENCY,
             SUMMARY,
             PLAN_PAYMEN_DATE,
             CREATION_DATE,
             LAST_UPDATE_DATE,
             UNIT_CODE,
             PLAN_ITEM_STR,
             ERP_OP_FLAG,
             ATTRIBUTE1,
             ATTRIBUTE2,
             ATTRIBUTE4,
             ATTRIBUTE5,
             ATTRIBUTE17, --mod by is_chenmanqiong 20190428 tb WT-3112
             /*JIRA ERPPLAN-202 START*/
             /*增加记录创建人字段*/
             ATTRIBUTE14, --名字
             ATTRIBUTE15 --工号
             /*JIRA ERPPLAN-202 END*/)
          VALUES
            (V_INTERFACE_ID,
             REC_SCHEDULE.SYSTEM_SOURCE,
             REC_SCHEDULE.BILL_NUMBER,
             REC_SCHEDULE.TRADE_CODE,
             REC_SCHEDULE.BIZ_TYPE,
             REC_SCHEDULE.COMPANY_CODE,
             REC_SCHEDULE.PAYMENT_METHOD,
             REPLACE(REC_SCHEDULE.GATHER_ACCOUNT, '  ', ''), --mod by is_chenmanqiong 20190404 TB WT-2220
             REC_SCHEDULE.GATHER_ACCOUNT_NAME,
             -- V1.6 2026-09-09 写入资金接口表传纯变量，避免远端 DBLink INSERT VALUES 调用本地函数导致 ORA-00904
             REC_SCHEDULE.GATHER_BRANCH_BANK_NUM,
             TRIM(REPLACE(REC_SCHEDULE.GATHER_BRANCH_BANK_NAME, CHR(9), '')),
             REC_SCHEDULE.GATHER_BANK_NUM,
             REC_SCHEDULE.GATHER_BANK_NAME,
             REC_SCHEDULE.PROP_FLAG,
             REC_SCHEDULE.GATHER_BOOK_CARD,
             REC_SCHEDULE.PAYED_FLAG,
             REC_SCHEDULE.AMOUNT,
             REC_SCHEDULE.CURRENCY,
             REC_SCHEDULE.SUMMARY,
             REC_SCHEDULE.PLAN_PAYMEN_DATE,
             REC_SCHEDULE.CREATION_DATE,
             REC_SCHEDULE.LAST_UPDATE_DATE,
             REC_SCHEDULE.UNIT_CODE,
             V_PLAN_ITEM_STR,
             'N',
             REC_SCHEDULE.PLANNED_PAYMENT_ID,
             REC_SCHEDULE.REQUEST_NO,
             V_DEPART_NO,
             REC_SCHEDULE.VENDOR_NAME,
             REC_SCHEDULE.ATTRIBUTE9, --mod by is_chenmanqiong 20190428 tb WT-3112
             /*JIRA ERPPLAN-202 START*/
             /*增加记录创建人字段*/
             (SELECT PAPF.LAST_NAME
                FROM PER_ALL_PEOPLE_F PAPF, FND_USER FU
               WHERE PAPF.PERSON_ID = FU.EMPLOYEE_ID
                 AND SYSDATE BETWEEN
                     NVL(PAPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                     NVL(PAPF.EFFECTIVE_END_DATE, SYSDATE + 1)
                 AND FU.USER_ID = C_USER_ID),
             (SELECT PAPF.ATTRIBUTE2
                FROM PER_ALL_PEOPLE_F PAPF, FND_USER FU
               WHERE PAPF.PERSON_ID = FU.EMPLOYEE_ID
                 AND SYSDATE BETWEEN
                     NVL(PAPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
                     NVL(PAPF.EFFECTIVE_END_DATE, SYSDATE + 1)
                 AND FU.USER_ID = C_USER_ID)
             /*JIRA ERPPLAN-202 END*/);
          --付款计划已推送标记
          UPDATE AP_PAYMENT_SCHEDULES_ALL APS
             SET APS.ATTRIBUTE1 = 'Y'
           WHERE APS.INVOICE_ID = REC_SCHEDULE.INVOICE_ID
             AND APS.PAYMENT_NUM = REC_SCHEDULE.PAYMENT_NUM;

          COMMIT;
          LOG('付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
              REC_SCHEDULE.TRADE_CODE || '推送成功,资金接口interface_id：' ||
              V_INTERFACE_ID);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          V_ERROR_MSG := '付款计划:' || REC_SCHEDULE.BILL_NUMBER || ',发票编号:' ||
                         REC_SCHEDULE.TRADE_CODE || '推送资金系统失败,' || SQLERRM;
          LOG(V_ERROR_MSG);
          V_ERRCOUNT := V_ERRCOUNT + 1;
          ROLLBACK;
          GOTO NEXT_LOOP;
      END;
      <<NEXT_LOOP>>
      NULL;
    END LOOP;
    -- V1.6 2026-09-29 汇总输出行级关联门禁拦截数量
    LOG('费控付款计划行级关联门禁拦截行数：' || V_LINK_BLOCK_CNT);
    -- V1.7 2026-12-30 汇总输出反冲发票门禁拦截数量
    LOG('费控反冲发票门禁拦截行数：' || V_CREDIT_BLOCK_CNT);
    HTML_REPORT_PKG.OUTPUT_LINE('</table></body></html>');
    X_ERR_COUNT := V_ERRCOUNT;
  EXCEPTION
    WHEN OTHERS THEN
      X_RETURN_STATUS := 'E';
      X_RETURN_MSG    := SQLERRM;
  END PUSH_SCHEDULE;

  PROCEDURE INVOICE_HOLD_PROCESS(X_RETURN_STATUS OUT VARCHAR2,
                                 X_RETURN_MSG    OUT VARCHAR2,
                                 X_ERR_COUNT     OUT NUMBER,
                                 P_ORG_ID        IN NUMBER,
                                 P_USER          IN VARCHAR2 DEFAULT NULL) IS
    L_SAVEPOINT_NAME VARCHAR2(50) := 'INVOICE_HOLD_PROCESS_SP';
    V_RETURN_STATUS  VARCHAR2(100);
    V_RETURN_MSG     VARCHAR2(4000);
    V_ERR_COUNT      NUMBER := 0;
    V_MSG_COUNT      NUMBER;
    L_HOLD_COUNT     NUMBER;
    L_PAYMENT_ID     NUMBER := NULL;
    L_CHECK_DATE     DATE := NULL;
    L_ERROR_MESSAGE  VARCHAR2(20000);
    L_MESSAGE_LIST   VARCHAR2(1000);
    L_MSG_INDEX_OUT  NUMBER;
    L_REASON         AP_HOLDS_ALL.HOLD_REASON%TYPE;
    --退回的付款计划
    CURSOR CUR_RETURN IS
    --资金系统退回
      SELECT 'HEC_REJECT' TYPE,
             SUBSTR(CII.BILL_NUMBER, 1, INSTR(CII.BILL_NUMBER, '-') - 1) INVOICE_ID,
             SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1) PAYMENT_NUM,
             CII.ERROR_MESSAGE,
             CII.BILL_NUMBER,
             CII.TRADE_CODE,
             NULL REFUND_INFO, --退票信息
             NULL REFUND_DATE, --退票日期
             CII.INTERFACE_ID,
             CII.PAYMENT_STATUS,
             CII.ATTRIBUTE10
        FROM CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
       WHERE CII.PAYMENT_STATUS IN ('00', 'PR', '3') --资金系统退回
         AND CII.SYSTEM_SOURCE = 'AP'
            --AND (P_USER IS NULL OR P_USER=CII.attribute9)
         AND CII.ERP_OP_FLAG = 'N' --没处理的
         AND CII.CREATION_DATE =
             (SELECT MAX(CII1.CREATION_DATE)
                FROM CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII1
               WHERE CII.BILL_NUMBER = CII1.BILL_NUMBER
                 AND CII.SYSTEM_SOURCE = CII1.SYSTEM_SOURCE) --取最新的暂挂
         AND EXISTS
      --已推送的付款计划
       (SELECT 1
                FROM AP_PAYMENT_SCHEDULES_ALL PS
               WHERE to_char(PS.INVOICE_ID) =
                     SUBSTR(CII.BILL_NUMBER,
                            1,
                            INSTR(CII.BILL_NUMBER, '-') - 1)
                 AND to_char(PS.PAYMENT_NUM) =
                     SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1)
                 AND PS.ATTRIBUTE1 = 'Y'
                 AND PS.ORG_ID = NVL(P_ORG_ID, PS.ORG_ID))
      --资金系统退票
      UNION ALL
      SELECT 'HEC_RTNINVOICE' TYPE,
             SUBSTR(CII.BILL_NUMBER, 1, INSTR(CII.BILL_NUMBER, '-') - 1) INVOICE_ID,
             SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1) PAYMENT_NUM,
             CII.ERROR_MESSAGE,
             CII.BILL_NUMBER,
             CII.TRADE_CODE,
             CII.REFUND_INFO,
             CII.REFUND_DATE, --退票日期
             CII.INTERFACE_ID,
             CII.PAYMENT_STATUS,
             CII.ATTRIBUTE10
        FROM CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
       WHERE CII.REFUND_STATUS IN ('2') --资金系统退票
         AND CII.SYSTEM_SOURCE = 'AP'
            --AND (P_USER IS NULL OR P_USER=CII.attribute9)
            --AND CII.ERP_OP_FLAG = 'N' --没处理的
         AND CII.ERP_OP_FLAG = 'Y' --MODIFIED BY ECHIZEN 20170802 只有付款返回成功之后在做退票返回
         AND CII.CREATION_DATE =
             (SELECT MAX(CII1.CREATION_DATE)
                FROM CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII1
               WHERE CII.BILL_NUMBER = CII1.BILL_NUMBER
                 AND CII.SYSTEM_SOURCE = CII1.SYSTEM_SOURCE) --取最新的暂挂
         AND EXISTS
      --已推送的付款计划
       (SELECT 1
                FROM AP_PAYMENT_SCHEDULES_ALL PS
               WHERE to_char(PS.INVOICE_ID) =
                     SUBSTR(CII.BILL_NUMBER,
                            1,
                            INSTR(CII.BILL_NUMBER, '-') - 1)
                 AND to_char(PS.PAYMENT_NUM) =
                     SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1)
                 AND PS.ATTRIBUTE1 = 'Y'
                 AND PS.ORG_ID = NVL(P_ORG_ID, PS.ORG_ID));

  BEGIN
    X_RETURN_STATUS := 'S';
    X_ERR_COUNT     := 0;
    --暂挂发票
    FOR REC_RETURN IN CUR_RETURN LOOP
      SAVEPOINT L_SAVEPOINT_NAME;
      IF REC_RETURN.TYPE = 'HEC_RTNINVOICE' THEN
        L_REASON := REC_RETURN.REFUND_INFO;
      ELSE
        L_REASON := substrb(REC_RETURN.ERROR_MESSAGE, 0, 240);--REC_RETURN.ERROR_MESSAGE; --modify by vinsion@2023-09-13截取240长度
      END IF;
      IF REC_RETURN.TYPE = 'HEC_RTNINVOICE' THEN
        L_CHECK_DATE := REC_RETURN.REFUND_DATE;
      END IF;

      --删除已匹配表记录 added by echizen 20230821
      delete from CUX_NO_PUSH_DETAIL cpd
       where 1 = 1
         and cpd.invoice_id = REC_RETURN.INVOICE_ID
         and cpd.payment_num = REC_RETURN.PAYMENT_NUM
         and cpd.org_id = P_ORG_ID;

      BEGIN
        --更新推送标识为'N'
        UPDATE AP_PAYMENT_SCHEDULES_ALL APS
           SET APS.ATTRIBUTE1       = 'N',
               APS.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
               APS.LAST_UPDATE_DATE = SYSDATE,
               APS.ATTRIBUTE15      = 'CUX_AP_PAYMENT_TO_HFM_PKG.INVOICE_HOLD_PROCESS'
         WHERE APS.INVOICE_ID = REC_RETURN.INVOICE_ID
           AND APS.PAYMENT_NUM = REC_RETURN.PAYMENT_NUM;

        --add by sery 20161109 begin
        --判断发票是否有付款，如果有付款,则进行付款撤销
        IF REC_RETURN.TYPE = 'HEC_RTNINVOICE' THEN
          --获取付款单payment_id
          BEGIN
            SELECT ACA.PAYMENT_ID
              INTO L_PAYMENT_ID
              FROM AP_CHECKS_ALL ACA
             WHERE 1 = 1
               AND ACA.STATUS_LOOKUP_CODE <> 'VOIDED'
               AND ACA.ATTRIBUTE5 = TO_CHAR(REC_RETURN.INTERFACE_ID);
          EXCEPTION
            WHEN OTHERS THEN
              L_PAYMENT_ID := NULL;
          END;
          /* BEGIN
             SELECT ACA.PAYMENT_ID
               INTO L_PAYMENT_ID
               FROM AP_CHECKS_ALL ACA
              WHERE 1 = 1
                AND EXISTS (SELECT 1
                       FROM AP_INVOICES_ALL         AIA,
                            AP_INVOICE_PAYMENTS_ALL AIP
                      WHERE ACA.CHECK_ID = AIP.CHECK_ID
                        AND AIP.INVOICE_ID = AIA.INVOICE_ID
                        AND AIA.INVOICE_ID = REC_RETURN.INVOICE_ID
                        AND ACA.STATUS_LOOKUP_CODE <> 'VOIDED'
                        --AND nvl(aca.attribute5,'@@')=REC_RETURN.Interface_Id
                       );

          EXCEPTION
             WHEN too_many_rows THEN
               BEGIN
                  SELECT ACA.PAYMENT_ID
                    INTO L_PAYMENT_ID
                    FROM AP_CHECKS_ALL ACA
                   WHERE 1 = 1
                    AND EXISTS (SELECT 1
                       FROM AP_INVOICES_ALL         AIA,
                            AP_INVOICE_PAYMENTS_ALL AIP
                      WHERE ACA.CHECK_ID = AIP.CHECK_ID
                        AND AIP.INVOICE_ID = AIA.INVOICE_ID
                        AND AIA.INVOICE_ID = REC_RETURN.INVOICE_ID
                        AND ACA.STATUS_LOOKUP_CODE <> 'VOIDED'
                        AND nvl(aca.attribute5,'@@')=REC_RETURN.Interface_Id
                       );
               EXCEPTION WHEN OTHERS THEN
                 L_PAYMENT_ID := NULL;
               END;

          END;*/
          IF L_PAYMENT_ID IS NOT NULL THEN
            --付款撤销
            AP_PMT_CALLOUT_PKG.PAYMENT_VOIDED(P_API_VERSION   => 1.0,
                                              P_INIT_MSG_LIST => FND_API.G_TRUE,
                                              P_COMMIT        => FND_API.G_FALSE,
                                              P_PAYMENT_ID    => L_PAYMENT_ID,
                                              P_VOID_DATE     => L_CHECK_DATE,
                                              X_RETURN_STATUS => V_RETURN_STATUS,
                                              X_MSG_COUNT     => V_MSG_COUNT,
                                              X_MSG_DATA      => V_RETURN_MSG);
            IF V_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
              LOG('付款撤销成功');
            ELSE
              FOR I IN 1 .. FND_MSG_PUB.COUNT_MSG LOOP
                FND_MSG_PUB.GET(P_MSG_INDEX     => I,
                                P_ENCODED       => FND_API.G_FALSE,
                                P_DATA          => L_MESSAGE_LIST,
                                P_MSG_INDEX_OUT => L_MSG_INDEX_OUT);
                L_ERROR_MESSAGE := L_ERROR_MESSAGE || ' ' || L_MESSAGE_LIST;
              END LOOP;
              LOG(L_ERROR_MESSAGE);
              X_ERR_COUNT := X_ERR_COUNT + 1;
              ROLLBACK TO L_SAVEPOINT_NAME;
              CONTINUE;
            END IF;
          END IF;
          --add by sery 20161109 end
          --判断发票是否已被暂挂
        END IF;

        SELECT COUNT(1)
          INTO L_HOLD_COUNT
          FROM AP_HOLDS_ALL H
         WHERE H.INVOICE_ID = REC_RETURN.INVOICE_ID
           AND H.RELEASE_LOOKUP_CODE IS NULL;

        --如果计划行对应的发票没被暂挂，则暂挂发票，否则只更改推送标识
        IF L_HOLD_COUNT = 0 AND NVL(REC_RETURN.ATTRIBUTE10, '0') = '0' THEN
          INVOICE_HOLD(P_INVOICE_ID       => REC_RETURN.INVOICE_ID,
                       P_HOLD_LOOKUP_CODE => NULL,
                       P_HOLD_REASON      => L_REASON,
                       X_RETURN_STATUS    => V_RETURN_STATUS,
                       X_MSG_COUNT        => V_MSG_COUNT,
                       X_MSG_DATA         => V_RETURN_MSG);
          IF V_RETURN_STATUS = 'E' THEN
            X_ERR_COUNT := X_ERR_COUNT + 1;
            LOG(V_RETURN_MSG);
            ROLLBACK TO L_SAVEPOINT_NAME;
            CONTINUE;
          ELSE
            LOG('付款计划:' || REC_RETURN.BILL_NUMBER || ',发票编号:' ||
                REC_RETURN.TRADE_CODE || '已暂挂成功');
            --更新接口表已处理标识
            UPDATE CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
               SET ERP_OP_FLAG = 'Y'
             WHERE CII.INTERFACE_ID = REC_RETURN.INTERFACE_ID;

          END IF;
        ELSIF L_HOLD_COUNT = 0 AND NVL(REC_RETURN.ATTRIBUTE10, '0') = '1' THEN
          LOG('付款计划:' || REC_RETURN.BILL_NUMBER || ',发票编号:' ||
              REC_RETURN.TRADE_CODE || '不需要暂挂');
          --更新ERP处理标识
          UPDATE CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
             SET ERP_OP_FLAG = 'Y'
           WHERE CII.INTERFACE_ID = REC_RETURN.INTERFACE_ID;
        ELSE
          LOG('付款计划:' || REC_RETURN.BILL_NUMBER || ',发票编号:' ||
              REC_RETURN.TRADE_CODE || '已暂挂成功');
          --更新ERP处理标识
          UPDATE CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
             SET ERP_OP_FLAG = 'Y'
           WHERE CII.INTERFACE_ID = REC_RETURN.INTERFACE_ID;
        END IF;

        COMMIT;

      END;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      X_RETURN_STATUS := 'E';
      X_RETURN_MSG    := SQLERRM;

  END;
  PROCEDURE AP_ACCOUNTING(P_CHECK_ID NUMBER) IS
    L_ACCOUNTING_EVENT_ID NUMBER;
  BEGIN

    BEGIN
      SELECT ACCOUNTING_EVENT_ID
        INTO L_ACCOUNTING_EVENT_ID
        FROM AP_PAYMENT_HISTORY_ALL
       WHERE CHECK_ID = P_CHECK_ID
         AND TRANSACTION_TYPE = 'PAYMENT CREATED';
    EXCEPTION
      WHEN OTHERS THEN
        SELECT AP.AP_ACCOUNTING_EVENTS_S.NEXTVAL
          INTO L_ACCOUNTING_EVENT_ID
          FROM DUAL;

        UPDATE AP_PAYMENT_HISTORY_ALL
           SET ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID
         WHERE CHECK_ID = P_CHECK_ID
           AND TRANSACTION_TYPE = 'PAYMENT CREATED';
    END;

    AP_ACCOUNTING_EVENTS_PKG.UPDATE_AWT_INT_DISTS(P_EVENT_TYPE       => 'PAYMENT CREATED', --AP_ACCOUNTING_EVENTS_PKG.PAYMENT_CREATED_TYPE
                                                  P_CHECK_ID         => P_CHECK_ID,
                                                  P_EVENT_ID         => L_ACCOUNTING_EVENT_ID,
                                                  P_CALLING_SEQUENCE => 'Pay Invoice Forms <- Pre_insert trigger');

    UPDATE AP.AP_INVOICE_PAYMENTS_ALL AIP
       SET AIP.ACCOUNTING_EVENT_ID = L_ACCOUNTING_EVENT_ID,
           AIP.ACCRUAL_POSTED_FLAG = 'N',
           AIP.CASH_POSTED_FLAG    = 'N',
           AIP.POSTED_FLAG         = 'N'
     WHERE AIP.CHECK_ID = P_CHECK_ID;

  END AP_ACCOUNTING;
  /*==================================================
  Procedure Name :
      create_payment
  Description:
      创建付款
  Argument:
  History:
      1.00  2016-09-28  SIE  Creation
  ==================================================*/
  PROCEDURE CREATE_PAYMENT(X_RETURN_STATUS OUT VARCHAR2,
                           X_RETURN_MSG    OUT VARCHAR2,
                           X_ERR_COUNT     OUT NUMBER,
                           P_ORG_ID        IN NUMBER) IS

    L_COUNT NUMBER := 0;

    L_CONVERSION_RATE NUMBER;
    L_CONVERSION_TYPE VARCHAR2(50);
    L_CONVERSION_DATE DATE;

    L_SUM_INVOICE_AMOUNT NUMBER;
    L_SUB_INVOICE_AMOUNT NUMBER;

    L_CHECK_ID           NUMBER;
    L_INVOICE_PAYMENT_ID NUMBER;
    L_ERROR_MSG          VARCHAR2(1000);
    L_PERIOD_NAME        VARCHAR2(10);

    L_ROWID VARCHAR2(50);

    L_CHECK_NUMBER NUMBER;

    L_SUCCESS_COUNT NUMBER := 0;
    L_ERROR_COUNT   NUMBER := 0;

    L_ACCOUNTING_EVENT_ID NUMBER;

    L_INVOICE_COUNT NUMBER;

    L_PAYMENT_DOC_CATEGORY VARCHAR2(32);
    L_DOC_SEQUENCE_ID      NUMBER;
    L_DOC_SEQUENCE_VALUE   NUMBER;
    L_DOC_SEQUENCE_NAME    VARCHAR2(30);
    L_SQL                  VARCHAR(4000);
    L_GL_INTERFACE         GL_INTERFACE%ROWTYPE;
    L_GL_INTERFACE_CONTROL GL_INTERFACE_CONTROL%ROWTYPE;
    L_BANK_ACCOUNT_ID      NUMBER;
    L_BANK_ACCT_USE_ID     NUMBER;
    L_BANK_ACCOUNT_NAME    VARCHAR2(400);
    L_BANK_ACCOUNT_TYPE    VARCHAR2(50);
    L_PAYMENT_DOCUMENT_ID  NUMBER;
    L_AMOUNT_REMAINING     NUMBER;
    L_EXCEPTION EXCEPTION;
    L_GL_INTERFACE_ID      NUMBER;
    L_ASSET_CCID           NUMBER;
    L_ASSET_SEGMENT3       GL_CODE_COMBINATIONS.SEGMENT3%TYPE;
    L_GAIN_CCID            NUMBER;
    L_GAIN_SEGMENT3        GL_CODE_COMBINATIONS.SEGMENT3%TYPE;
    L_PAY_CCID             NUMBER;
    L_PAY_SEGMENT3         GL_CODE_COMBINATIONS.SEGMENT3%TYPE;
    L_SOB_ID               NUMBER;
    L_CHART_OF_ACCOUNTS_ID NUMBER;
    L_GROUP_ID             NUMBER;
    L_INTERFACE_RUN_ID     NUMBER;
    L_REQ_ID               NUMBER;
    L_USER_ID              NUMBER;
    L_CURRENCY_CODE        VARCHAR2(20);
    L_RECORD_COUNT         NUMBER; --记录数
    L_PAYMENT_AMOUNT       NUMBER; --处理金额
    L_SUMMARY_AMOUNT       NUMBER; --总金额
    L_BUSINESS_CODE        VARCHAR2(20); --现金流事业部
    L_ACCOUNT_CODE         VARCHAR2(20); --现金流项目
    L_AMOUNT               NUMBER; --现金流金额
    L_PAYMENT_ID           NUMBER; --add by sery 20161112,保存payment_id,主要用来做付款撤销
    L_BANK_ACCOUNT_NUM     VARCHAR2(50); --付款账号
    CURSOR CUR_PLAN_ITEM(P_STR IN VARCHAR2, P_SPLIT IN VARCHAR2) IS
      SELECT COUNT(*) OVER() ROW_COUNT, COLUMN_VALUE
        FROM TABLE(PKG_COMMON.FUNC_SPLIT(P_LIST => P_STR, P_SEP => P_SPLIT));

    CURSOR CUR_PAYMENT IS
      SELECT 'Q' PAYMENT_TYPE_FLAG

            ,
             CII.HFM_PAYMENT_ACCOUNT BANK_ACCOUNT_NUM,
             CII.PAYMENT_DATE PAYMENT_DATE,
             CII.AMOUNT PAYMENT_AMOUNT,
             CII.ATTRIBUTE6 DOC_TYPE,
             CII.ATTRIBUTE7 HFM_CURRENCY_CODE,
             CII.ATTRIBUTE9 EMPLOYEE_NO,
             CII.ATTRIBUTE8 HFM_PAYMENT_AMOUNT,
             CII.ATTRIBUTE2 X_REQUEST_NO, --事项申请单
             CII.ATTRIBUTE11 DETAIL_SEQ,
             CII.ATTRIBUTE12 ACCOUNT_SEQ,
             AIA.INVOICE_ID,
             AIA.SET_OF_BOOKS_ID,
             CII.HFM_PAYMENT_METHOD PAYMENT_METHOD_CODE,
             CII.PLAN_ITEM_STR,
             CII.INTERFACE_ID,
             PV.VENDOR_ID,
             NVL(PV.PARTY_ID, AIA.PARTY_ID) PARTY_ID,
             PV.VENDOR_NAME,
             PVSA.VENDOR_SITE_ID,
             NVL(PVSA.PARTY_SITE_ID, AIA.PARTY_SITE_ID) PARTY_SITE_ID,
             PVSA.VENDOR_SITE_CODE,
             PVSA.COUNTRY,
             PVSA.CITY,
             PVSA.PROVINCE,
             PVSA.STATE,
             PVSA.COUNTY,
             PVSA.ZIP,
             PVSA.ADDRESS_LINE1,
             PVSA.ADDRESS_LINE2,
             PVSA.ADDRESS_LINE3,
             PVSA.ADDRESS_LINE4,
             AIA.ORG_ID,
             AIA.INVOICE_TYPE_LOOKUP_CODE,
             AIA.BASE_AMOUNT,
             AIA.PAYMENT_CURRENCY_CODE CURRENCY_CODE,
             141 PAYMENT_PROFILE_ID --付款配置文件Payment_Profile

            ,
             'Corporate' EXCHANGE_RATE_TYPE,
             CII.HFM_PAYMENT_NUMBER HFM_PAYMENT_NUMBER,
             CII.BILL_NUMBER,
             CII.TRADE_CODE,
             CII.SERIAL_NUMBER,
             SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1) PAYMENT_NUM

        FROM AP_INVOICES_ALL                           AIA,
             PO_VENDORS                                PV,
             PO_VENDOR_SITES_ALL                       PVSA,
             IBY_PAYMENT_PROFILES                      IPP,
             CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII

       WHERE PV.VENDOR_ID(+) = AIA.VENDOR_ID
         AND AIA.VENDOR_ID = PVSA.VENDOR_ID(+)
         AND AIA.VENDOR_SITE_ID = PVSA.VENDOR_SITE_ID(+)
         AND AIA.ORG_ID = PVSA.ORG_ID(+)
         AND IPP.SYSTEM_PROFILE_CODE = 'Payment_Profile'
         AND CII.PAYMENT_STATUS = '0' --付款成功
            --AND cii.interface_id='8600'
         AND CII.SYSTEM_SOURCE = 'AP'
         AND CII.ERP_OP_FLAG = 'N'
         AND AIA.INVOICE_ID =
             SUBSTR(CII.BILL_NUMBER, 1, INSTR(CII.BILL_NUMBER, '-') - 1)

         AND AIA.ORG_ID = NVL(P_ORG_ID, AIA.ORG_ID)
         AND NOT EXISTS (SELECT 1
                FROM AP_HOLDS_ALL AHA
               WHERE AHA.RELEASE_LOOKUP_CODE IS NULL
                 AND AHA.INVOICE_ID = AIA.INVOICE_ID) --发票没被暂挂
         AND NOT EXISTS
       (SELECT 1
                FROM AP_PAYMENT_SCHEDULES_ALL APS
               WHERE APS.INVOICE_ID = AIA.INVOICE_ID
                 AND APS.PAYMENT_NUM =
                     SUBSTR(CII.BILL_NUMBER, INSTR(CII.BILL_NUMBER, '-') + 1)
                 AND APS.ATTRIBUTE1 = 'Y' --已推送资金
                 AND APS.AMOUNT_REMAINING = 0) --未付的付款计划
       ORDER BY CII.SERIAL_NUMBER NULLS LAST, CII.ATTRIBUTE2 NULLS FIRST --add by sery 20170301
      ;

  BEGIN
    X_RETURN_STATUS := 'S';
    MO_GLOBAL.INIT('SQLAP');

    SELECT GL.CURRENCY_CODE
      INTO L_CURRENCY_CODE
      FROM GL_LEDGERS GL
     WHERE 1 = 1
       AND EXISTS (SELECT 1
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.ORGANIZATION_ID = P_ORG_ID
               AND HOU.SET_OF_BOOKS_ID = GL.LEDGER_ID);

    FOR REC_PAYMENT IN CUR_PAYMENT LOOP
      BEGIN
        L_RECORD_COUNT   := 0;
        L_SUMMARY_AMOUNT := 0;

        SELECT AP_CHECKS_S.NEXTVAL INTO L_CHECK_ID FROM DUAL;

        SELECT CUX_AP_CHECK_NUMBER_S.NEXTVAL INTO L_CHECK_NUMBER FROM DUAL;

        SELECT IBY_PAYMENTS_ALL_S.NEXTVAL INTO L_PAYMENT_ID FROM DUAL;

        IF REC_PAYMENT.EMPLOYEE_NO IS NOT NULL THEN
          L_USER_ID := GET_USER_ID(P_USER_CODE => REC_PAYMENT.EMPLOYEE_NO);
        END IF;

        BEGIN
          --获取可付款金额
          SELECT APS.AMOUNT_REMAINING
            INTO L_AMOUNT_REMAINING
            FROM AP_PAYMENT_SCHEDULES_ALL APS
           WHERE APS.INVOICE_ID = REC_PAYMENT.INVOICE_ID
             AND APS.PAYMENT_NUM = REC_PAYMENT.PAYMENT_NUM
             AND APS.ATTRIBUTE1 = 'Y';

          IF L_AMOUNT_REMAINING < REC_PAYMENT.PAYMENT_AMOUNT THEN
            L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER || ',发票编号:' ||
                           REC_PAYMENT.TRADE_CODE || '可支付金额小于资金系统支付的金额';
            LOG(L_ERROR_MSG);

            L_ERROR_COUNT := L_ERROR_COUNT + 1;
            RAISE L_EXCEPTION;
            --GOTO NEXT_LOOP;
          END IF;

        EXCEPTION
          WHEN OTHERS THEN
            L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER || ',发票编号:' ||
                           REC_PAYMENT.TRADE_CODE || '在ERP中不存在或推送资金系统标识为N';
            LOG(L_ERROR_MSG);

            L_ERROR_COUNT := L_ERROR_COUNT + 1;
            RAISE L_EXCEPTION;
            --GOTO NEXT_LOOP;
        END;

        --验证付款银行账户是否存在
        --add by sery 20161122 交叉币种方案
        IF REC_PAYMENT.CURRENCY_CODE <> REC_PAYMENT.HFM_CURRENCY_CODE THEN
          --取应付中转银行信息
          BEGIN
            SELECT CBA.BANK_ACCOUNT_ID,
                   CBAU.BANK_ACCT_USE_ID,
                   CBA.BANK_ACCOUNT_NAME,
                   CBA.BANK_ACCOUNT_NUM,
                   CBA.BANK_ACCOUNT_TYPE,
                   CPD.PAYMENT_DOCUMENT_ID,
                   CBA.ASSET_CODE_COMBINATION_ID
              INTO L_BANK_ACCOUNT_ID,
                   L_BANK_ACCT_USE_ID,
                   L_BANK_ACCOUNT_NAME,
                   L_BANK_ACCOUNT_NUM,
                   L_BANK_ACCOUNT_TYPE,
                   L_PAYMENT_DOCUMENT_ID,
                   L_ASSET_CCID
              FROM CE_BANK_ACCOUNTS      CBA,
                   CE_PAYMENT_DOCUMENTS  CPD,
                   CE_BANK_ACCT_USES_ALL CBAU
             WHERE CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
               AND CBA.BANK_ACCOUNT_NAME_ALT = '应付总账中转'
               AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
               AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
               AND CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
               AND CBAU.ORG_ID = REC_PAYMENT.ORG_ID;
          EXCEPTION
            WHEN OTHERS THEN
              L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER || ',发票编号:' ||
                             REC_PAYMENT.TRADE_CODE ||
                             '付款银行账户(应付总账中转)不存在或无效';
              LOG(L_ERROR_MSG);

              L_ERROR_COUNT := L_ERROR_COUNT + 1;
              RAISE L_EXCEPTION;
              --GOTO NEXT_LOOP;
          END;
          --取实际支付银行的信息
          IF REC_PAYMENT.DETAIL_SEQ IS NULL THEN
            BEGIN
              SELECT CBA.ASSET_CODE_COMBINATION_ID
                INTO L_PAY_CCID
                FROM CE_BANK_ACCOUNTS CBA, CE_BANK_ACCT_USES_ALL CBAU
               WHERE CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
                 AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
                 AND CBA.BANK_ACCOUNT_NUM = REC_PAYMENT.BANK_ACCOUNT_NUM
                 AND CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
                 AND CBAU.ORG_ID = REC_PAYMENT.ORG_ID;
            EXCEPTION
              WHEN OTHERS THEN
                L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER ||
                               ',发票编号:' || REC_PAYMENT.TRADE_CODE ||
                               '付款银行账户(实际支付)不存在或无效';
                LOG(L_ERROR_MSG);
                L_ERROR_COUNT := L_ERROR_COUNT + 1;
                RAISE L_EXCEPTION;
                --GOTO NEXT_LOOP;
            END;
          ELSE
            BEGIN
              SELECT CBA.ASSET_CODE_COMBINATION_ID
                INTO L_PAY_CCID
                FROM CE_BANK_ACCOUNTS      CBA,
                     CE_BANK_ACCT_USES_ALL CBAU,
                     GL_CODE_COMBINATIONS  GCC
               WHERE CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
                 AND GCC.CODE_COMBINATION_ID =
                     CBA.ASSET_CODE_COMBINATION_ID
                 AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
                    --AND CBA.BANK_ACCOUNT_NUM = REC_PAYMENT.BANK_ACCOUNT_NUM
                 AND GCC.SEGMENT4 = REC_PAYMENT.DETAIL_SEQ
                 AND GCC.SEGMENT3 = REC_PAYMENT.ACCOUNT_SEQ
                 AND CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
                 AND CBAU.ORG_ID = REC_PAYMENT.ORG_ID;
            EXCEPTION
              WHEN OTHERS THEN
                L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER ||
                               ',发票编号:' || REC_PAYMENT.TRADE_CODE ||
                               '付款银行账户(实际支付)不存在或无效';
                LOG(L_ERROR_MSG);
                L_ERROR_COUNT := L_ERROR_COUNT + 1;
                RAISE L_EXCEPTION;
                --GOTO NEXT_LOOP;
            END;

          END IF;
          BEGIN
            SELECT ASP.GAIN_CODE_COMBINATION_ID
              INTO L_GAIN_CCID
              FROM AP_SYSTEM_PARAMETERS_ALL ASP
             WHERE ASP.ORG_ID = REC_PAYMENT.ORG_ID;
          END;
          --add by sery 20161122 交叉币种方案
        ELSE
          IF REC_PAYMENT.DOC_TYPE IS NULL THEN
            IF REC_PAYMENT.DETAIL_SEQ IS NULL THEN
              BEGIN
                SELECT CBA.BANK_ACCOUNT_ID,
                       CBAU.BANK_ACCT_USE_ID,
                       CBA.BANK_ACCOUNT_NAME,
                       CBA.BANK_ACCOUNT_NUM,
                       CBA.BANK_ACCOUNT_TYPE,
                       CPD.PAYMENT_DOCUMENT_ID
                  INTO L_BANK_ACCOUNT_ID,
                       L_BANK_ACCT_USE_ID,
                       L_BANK_ACCOUNT_NAME,
                       L_BANK_ACCOUNT_NUM,
                       L_BANK_ACCOUNT_TYPE,
                       L_PAYMENT_DOCUMENT_ID
                  FROM CE_BANK_ACCOUNTS      CBA,
                       CE_PAYMENT_DOCUMENTS  CPD,
                       CE_BANK_ACCT_USES_ALL CBAU
                 WHERE CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
                   AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
                   AND CBA.BANK_ACCOUNT_NUM = REC_PAYMENT.BANK_ACCOUNT_NUM
                   AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
                   AND CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
                   AND CBAU.ORG_ID = REC_PAYMENT.ORG_ID;
              EXCEPTION
                WHEN OTHERS THEN
                  L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER ||
                                 ',发票编号:' || REC_PAYMENT.TRADE_CODE ||
                                 '付款银行账户不存在或无效';
                  LOG(L_ERROR_MSG);

                  L_ERROR_COUNT := L_ERROR_COUNT + 1;
                  RAISE L_EXCEPTION;
                  --GOTO NEXT_LOOP;
              END;
            ELSE
              BEGIN
                SELECT CBA.BANK_ACCOUNT_ID,
                       CBAU.BANK_ACCT_USE_ID,
                       CBA.BANK_ACCOUNT_NAME,
                       CBA.BANK_ACCOUNT_NUM,
                       CBA.BANK_ACCOUNT_TYPE,
                       CPD.PAYMENT_DOCUMENT_ID
                  INTO L_BANK_ACCOUNT_ID,
                       L_BANK_ACCT_USE_ID,
                       L_BANK_ACCOUNT_NAME,
                       L_BANK_ACCOUNT_NUM,
                       L_BANK_ACCOUNT_TYPE,
                       L_PAYMENT_DOCUMENT_ID
                  FROM CE_BANK_ACCOUNTS      CBA,
                       CE_PAYMENT_DOCUMENTS  CPD,
                       CE_BANK_ACCT_USES_ALL CBAU,
                       GL_CODE_COMBINATIONS  GCC
                 WHERE CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
                   AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
                   AND GCC.CODE_COMBINATION_ID =
                       CBA.ASSET_CODE_COMBINATION_ID
                   AND CPD.INACTIVE_DATE IS NULL --MODIFIED BY ECHIZEN 20171207 排除失效的付款凭证
                      --AND CBA.BANK_ACCOUNT_NUM = REC_PAYMENT.BANK_ACCOUNT_NUM
                   AND GCC.SEGMENT4 = REC_PAYMENT.DETAIL_SEQ
                   AND GCC.SEGMENT3 = REC_PAYMENT.ACCOUNT_SEQ
                   AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
                   AND CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
                   AND CBAU.ORG_ID = REC_PAYMENT.ORG_ID;
              EXCEPTION
                WHEN OTHERS THEN
                  L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER ||
                                 ',发票编号:' || REC_PAYMENT.TRADE_CODE ||
                                 '付款银行账户不存在或无效';
                  LOG(L_ERROR_MSG);

                  L_ERROR_COUNT := L_ERROR_COUNT + 1;
                  RAISE L_EXCEPTION;
                  --GOTO NEXT_LOOP;
              END;
            END IF;
          ELSE
            --应付票据类型根据传过来的单据类型取对应的账户
            BEGIN
              SELECT CBA.BANK_ACCOUNT_ID,
                     CBAU.BANK_ACCT_USE_ID,
                     CBA.BANK_ACCOUNT_NAME,
                     CBA.BANK_ACCOUNT_NUM,
                     CBA.BANK_ACCOUNT_TYPE,
                     CPD.PAYMENT_DOCUMENT_ID
                INTO L_BANK_ACCOUNT_ID,
                     L_BANK_ACCT_USE_ID,
                     L_BANK_ACCOUNT_NAME,
                     L_BANK_ACCOUNT_NUM,
                     L_BANK_ACCOUNT_TYPE,
                     L_PAYMENT_DOCUMENT_ID
                FROM CE_BANK_ACCOUNTS      CBA,
                     CE_PAYMENT_DOCUMENTS  CPD,
                     CE_BANK_ACCT_USES_ALL CBAU
               WHERE CBA.BANK_ACCOUNT_NAME NOT LIKE '%失效%'
                 AND NVL(CBA.END_DATE, SYSDATE + 1) > SYSDATE
                 AND CBA.BANK_ACCOUNT_NAME_ALT = REC_PAYMENT.DOC_TYPE
                    --AND cba.bank_account_num=REC_PAYMENT.doc_type
                 AND CPD.INTERNAL_BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID
                 AND CBA.BANK_ACCOUNT_ID = CBAU.BANK_ACCOUNT_ID
                 AND CBAU.ORG_ID = REC_PAYMENT.ORG_ID;
            EXCEPTION
              WHEN OTHERS THEN
                L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER ||
                               ',发票编号:' || REC_PAYMENT.TRADE_CODE ||
                               '付款银行账户不存在或无效';
                LOG(L_ERROR_MSG);

                L_ERROR_COUNT := L_ERROR_COUNT + 1;
                RAISE L_EXCEPTION;
                --GOTO NEXT_LOOP;
            END;

          END IF;
          --不是CNY的获取对应的汇率
        END IF;
        IF REC_PAYMENT.CURRENCY_CODE <> L_CURRENCY_CODE THEN
          BEGIN
            SELECT DR.CONVERSION_RATE
              INTO L_CONVERSION_RATE
              FROM GL_DAILY_RATES_V DR
             WHERE DR.FROM_CURRENCY = REC_PAYMENT.CURRENCY_CODE
                  --AND DR.TO_CURRENCY = 'CNY'
               AND DR.TO_CURRENCY = L_CURRENCY_CODE
               AND DR.USER_CONVERSION_TYPE = REC_PAYMENT.EXCHANGE_RATE_TYPE
               AND DR.CONVERSION_DATE = REC_PAYMENT.PAYMENT_DATE;
          EXCEPTION
            WHEN OTHERS THEN
              L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER || ',发票编号:' ||
                             REC_PAYMENT.TRADE_CODE ||
                             '对应币种、汇率类型、汇率日期的汇率不存在！';
              LOG(L_ERROR_MSG);

              L_ERROR_COUNT := L_ERROR_COUNT + 1;
              RAISE L_EXCEPTION;
              --GOTO NEXT_LOOP;

          END;

          L_CONVERSION_TYPE := REC_PAYMENT.EXCHANGE_RATE_TYPE;
          L_CONVERSION_DATE := REC_PAYMENT.PAYMENT_DATE;
        ELSE
          L_CONVERSION_TYPE := REC_PAYMENT.EXCHANGE_RATE_TYPE;
          L_CONVERSION_DATE := REC_PAYMENT.PAYMENT_DATE;
          L_CONVERSION_RATE := NULL;
        END IF;
        --验证会计期间是否已打开
        BEGIN
          SELECT GPS.PERIOD_NAME
            INTO L_PERIOD_NAME
            FROM GL_PERIOD_STATUSES GPS, FND_APPLICATION FA
           WHERE GPS.SET_OF_BOOKS_ID = REC_PAYMENT.SET_OF_BOOKS_ID
             AND GPS.APPLICATION_ID = FA.APPLICATION_ID
             AND GPS.CLOSING_STATUS = 'O'
             AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
             AND TRUNC(REC_PAYMENT.PAYMENT_DATE) BETWEEN GPS.START_DATE AND
                 GPS.END_DATE;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            L_ERROR_MSG := '付款计划:' || REC_PAYMENT.BILL_NUMBER || ',发票编号:' ||
                           REC_PAYMENT.TRADE_CODE || '付款日期对应的应付会计期间没有打开！';
            LOG(L_ERROR_MSG);
            L_ERROR_COUNT := L_ERROR_COUNT + 1;
            RAISE L_EXCEPTION;
            --GOTO NEXT_LOOP;
        END;
        --获取本次本位币付款金额
        L_SUB_INVOICE_AMOUNT := REC_PAYMENT.PAYMENT_AMOUNT *
                                NVL(L_CONVERSION_RATE, 1);

        SELECT AP_INVOICE_PAYMENTS_S.NEXTVAL
          INTO L_INVOICE_PAYMENT_ID
          FROM DUAL;

        L_SQL                  := NULL;
        L_PAYMENT_DOC_CATEGORY := NULL;
        L_DOC_SEQUENCE_ID      := NULL;
        L_DOC_SEQUENCE_NAME    := NULL;
        L_DOC_SEQUENCE_VALUE   := NULL;
        BEGIN
          SELECT TL.PAYMENT_DOC_CATEGORY
            INTO L_PAYMENT_DOC_CATEGORY
            FROM CE_PAYMENT_DOCUMENTS TL
           WHERE TL.PAYMENT_DOCUMENT_ID = L_PAYMENT_DOCUMENT_ID;
        EXCEPTION
          WHEN OTHERS THEN
            L_PAYMENT_DOC_CATEGORY := NULL;
        END;

        IF L_PAYMENT_DOC_CATEGORY IS NOT NULL THEN
          SELECT MAX(DOC_SEQUENCE_ID)
            INTO L_DOC_SEQUENCE_ID
            FROM FND_DOC_SEQUENCE_ASSIGNMENTS FADS
           WHERE FADS.CATEGORY_CODE = L_PAYMENT_DOC_CATEGORY
             AND NVL(FADS.SET_OF_BOOKS_ID, 2022) =
                 NVL(REC_PAYMENT.SET_OF_BOOKS_ID, 2022) /*2022*/
             AND NVL(FADS.METHOD_CODE, 'M') = 'M'
             AND REC_PAYMENT.PAYMENT_DATE BETWEEN FADS.START_DATE AND
                 NVL(FADS.END_DATE, SYSDATE);
        END IF;

        IF L_DOC_SEQUENCE_ID IS NOT NULL THEN
          BEGIN
            SELECT FDS.DB_SEQUENCE_NAME
              INTO L_DOC_SEQUENCE_NAME
              FROM FND_DOCUMENT_SEQUENCES FDS
             WHERE FDS.DOC_SEQUENCE_ID = L_DOC_SEQUENCE_ID;
          END;
        END IF;

        IF L_DOC_SEQUENCE_NAME IS NOT NULL THEN
          L_SQL := 'select ' || L_DOC_SEQUENCE_NAME || '.nextval' ||
                   ' from dual';
          EXECUTE IMMEDIATE L_SQL
            INTO L_DOC_SEQUENCE_VALUE;

        END IF;
        --插入付款信息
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
           ATTRIBUTE10,
           ATTRIBUTE11,
           ATTRIBUTE12,
           ATTRIBUTE13,
           ATTRIBUTE14,
           ATTRIBUTE15,
           ATTRIBUTE2,
           ATTRIBUTE3, --add by sery 20161110 记录资金系统的serial_number
           ATTRIBUTE4, --add by sery 20170301 事项申请单号
           ATTRIBUTE5, --add by sery 20170424 存储interface_id
           ATTRIBUTE6,
           ATTRIBUTE7,
           ATTRIBUTE8,
           ATTRIBUTE9,
           ATTRIBUTE_CATEGORY,
           FUTURE_PAY_DUE_DATE,
           TREASURY_PAY_DATE,
           TREASURY_PAY_NUMBER,
           WITHHOLDING_STATUS_LOOKUP_CODE,
           RECONCILIATION_BATCH_ID,
           CLEARED_BASE_AMOUNT,
           CLEARED_EXCHANGE_RATE,
           CLEARED_EXCHANGE_DATE,
           CLEARED_EXCHANGE_RATE_TYPE,
           ADDRESS_LINE4,
           COUNTY,
           ADDRESS_STYLE,
           VENDOR_ID,
           VENDOR_SITE_ID,
           EXCHANGE_RATE,
           EXCHANGE_DATE,
           EXCHANGE_RATE_TYPE,
           BASE_AMOUNT,
           CHECKRUN_ID,
           GLOBAL_ATTRIBUTE_CATEGORY,
           GLOBAL_ATTRIBUTE1,
           GLOBAL_ATTRIBUTE2,
           GLOBAL_ATTRIBUTE3,
           GLOBAL_ATTRIBUTE4,
           GLOBAL_ATTRIBUTE5,
           GLOBAL_ATTRIBUTE6,
           GLOBAL_ATTRIBUTE7,
           GLOBAL_ATTRIBUTE8,
           GLOBAL_ATTRIBUTE9,
           GLOBAL_ATTRIBUTE10,
           GLOBAL_ATTRIBUTE11,
           GLOBAL_ATTRIBUTE12,
           GLOBAL_ATTRIBUTE13,
           GLOBAL_ATTRIBUTE14,
           GLOBAL_ATTRIBUTE15,
           GLOBAL_ATTRIBUTE16,
           GLOBAL_ATTRIBUTE17,
           GLOBAL_ATTRIBUTE18,
           GLOBAL_ATTRIBUTE19,
           GLOBAL_ATTRIBUTE20,
           TRANSFER_PRIORITY,
           MATURITY_EXCHANGE_RATE_TYPE,
           MATURITY_EXCHANGE_DATE,
           MATURITY_EXCHANGE_RATE,
           DESCRIPTION,
           ANTICIPATED_VALUE_DATE,
           ACTUAL_VALUE_DATE,
           ORG_ID,
           PAYMENT_METHOD_CODE,
           PAYMENT_PROFILE_ID,
           BANK_CHARGE_BEARER,
           SETTLEMENT_PRIORITY,
           PAYMENT_DOCUMENT_ID,
           PARTY_ID,
           PARTY_SITE_ID,
           LEGAL_ENTITY_ID,
           PAYMENT_ID,
           REMIT_TO_SUPPLIER_NAME,
           REMIT_TO_SUPPLIER_ID,
           REMIT_TO_SUPPLIER_SITE,
           REMIT_TO_SUPPLIER_SITE_ID,
           RELATIONSHIP_ID,
           PAYCARD_AUTHORIZATION_NUMBER,
           PAYCARD_REFERENCE_ID)
        VALUES
          (REC_PAYMENT.PAYMENT_AMOUNT,
           L_BANK_ACCT_USE_ID,
           L_BANK_ACCOUNT_NAME,
           REC_PAYMENT.PAYMENT_DATE,
           L_CHECK_ID,
           L_CHECK_NUMBER,
           REC_PAYMENT.CURRENCY_CODE,
           --FND_GLOBAL.USER_ID,
           NVL(L_USER_ID, FND_GLOBAL.USER_ID),
           SYSDATE,
           'Q',
           REC_PAYMENT.ADDRESS_LINE1,
           REC_PAYMENT.ADDRESS_LINE2,
           REC_PAYMENT.ADDRESS_LINE3,
           REC_PAYMENT.HFM_PAYMENT_NUMBER,
           '',
           '',
           REC_PAYMENT.CITY,
           REC_PAYMENT.COUNTRY,
           NVL(L_USER_ID, FND_GLOBAL.USER_ID),
           -- FND_GLOBAL.USER_ID,
           SYSDATE,
           FND_GLOBAL.USER_ID,
           'NEGOTIABLE',
           REC_PAYMENT.VENDOR_NAME,
           REC_PAYMENT.VENDOR_SITE_CODE,
           '',
           NULL,
           L_BANK_ACCOUNT_NUM,
           --REC_PAYMENT.BANK_ACCOUNT_NUM,
           NULL,
           L_BANK_ACCOUNT_TYPE,
           NULL,
           NULL,
           NULL,
           NULL,
           L_PAYMENT_DOC_CATEGORY, --NULL, --doc_category_code eric.zhu
           L_DOC_SEQUENCE_ID, -- doc_sequence_id, add by eric.zhu@hand 20140324
           L_DOC_SEQUENCE_VALUE, --doc_sequence_value,  add by eric.zhu@hand 20140324
           REC_PAYMENT.PROVINCE,
           NULL,
           NULL,
           REC_PAYMENT.STATE,
           NULL,
           NULL,
           NULL,
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           REC_PAYMENT.SERIAL_NUMBER,
           REC_PAYMENT.X_REQUEST_NO,
           REC_PAYMENT.INTERFACE_ID,
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           REC_PAYMENT.COUNTY,
           DECODE('', 'DEFAULT', NULL, ''),
           REC_PAYMENT.VENDOR_ID,
           REC_PAYMENT.VENDOR_SITE_ID,
           L_CONVERSION_RATE,
           L_CONVERSION_DATE,
           L_CONVERSION_TYPE,
           L_SUB_INVOICE_AMOUNT,
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           '',
           L_CONVERSION_TYPE,
           '',
           '',
           '',
           '',
           '',
           REC_PAYMENT.ORG_ID,
           REC_PAYMENT.PAYMENT_METHOD_CODE,
           REC_PAYMENT.PAYMENT_PROFILE_ID,
           '',
           '',
           L_PAYMENT_DOCUMENT_ID,
           REC_PAYMENT.PARTY_ID,
           REC_PAYMENT.PARTY_SITE_ID,
           '',
           L_PAYMENT_ID,
           REC_PAYMENT.VENDOR_NAME,
           REC_PAYMENT.VENDOR_ID,
           REC_PAYMENT.VENDOR_SITE_CODE,
           REC_PAYMENT.VENDOR_SITE_ID,
           '',
           '',
           '');
        --插入付款历史
        AP_RECONCILIATION_PKG.INSERT_PAYMENT_HISTORY(X_CHECK_ID                    => L_CHECK_ID,
                                                     X_TRANSACTION_TYPE            => 'PAYMENT CREATED',
                                                     X_ACCOUNTING_DATE             => REC_PAYMENT.PAYMENT_DATE,
                                                     X_TRX_BANK_AMOUNT             => NULL,
                                                     X_ERRORS_BANK_AMOUNT          => NULL,
                                                     X_CHARGES_BANK_AMOUNT         => NULL,
                                                     X_BANK_CURRENCY_CODE          => NULL,
                                                     X_BANK_TO_BASE_XRATE_TYPE     => NULL,
                                                     X_BANK_TO_BASE_XRATE_DATE     => NULL,
                                                     X_BANK_TO_BASE_XRATE          => NULL,
                                                     X_TRX_PMT_AMOUNT              => REC_PAYMENT.PAYMENT_AMOUNT,
                                                     X_ERRORS_PMT_AMOUNT           => NULL,
                                                     X_CHARGES_PMT_AMOUNT          => NULL,
                                                     X_PMT_CURRENCY_CODE           => REC_PAYMENT.CURRENCY_CODE,
                                                     X_PMT_TO_BASE_XRATE_TYPE      => NULL,
                                                     X_PMT_TO_BASE_XRATE_DATE      => L_CONVERSION_DATE,
                                                     X_PMT_TO_BASE_XRATE           => L_CONVERSION_RATE, --:pay_sum_folder.exchange_rate,
                                                     X_TRX_BASE_AMOUNT             => NULL, --:pay_sum_folder.base_amount,
                                                     X_ERRORS_BASE_AMOUNT          => NULL,
                                                     X_CHARGES_BASE_AMOUNT         => NULL,
                                                     X_MATCHED_FLAG                => NULL,
                                                     X_REV_PMT_HIST_ID             => NULL,
                                                     X_CREATION_DATE               => SYSDATE, --:pay_sum_folder.creation_date,
                                                     X_CREATED_BY                  => NVL(L_USER_ID,
                                                                                          FND_GLOBAL.USER_ID), --:pay_sum_folder.last_updated_by,
                                                     X_LAST_UPDATE_DATE            => SYSDATE, --:pay_sum_folder.last_update_date,
                                                     X_LAST_UPDATED_BY             => NVL(L_USER_ID,
                                                                                          FND_GLOBAL.USER_ID), --:pay_sum_folder.last_updated_by,
                                                     X_LAST_UPDATE_LOGIN           => FND_GLOBAL.USER_ID, --:pay_sum_folder.last_update_login,
                                                     X_PROGRAM_UPDATE_DATE         => NULL,
                                                     X_PROGRAM_APPLICATION_ID      => NULL,
                                                     X_PROGRAM_ID                  => NULL,
                                                     X_REQUEST_ID                  => NULL,
                                                     X_CALLING_SEQUENCE            => 'APXPAWKB (pay_sum_folder_pkg_i.insert_row)',
                                                     X_ACCOUNTING_EVENT_ID         => NULL,
                                                     X_ORG_ID                      => REC_PAYMENT.ORG_ID, --:pay_sum_folder.org_id,
                                                     X_INVOICE_ADJUSTMENT_EVENT_ID => NULL);
        --插入发票付款信息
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
           PAYMENT_NUM, --111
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
          (REC_PAYMENT.PAYMENT_DATE,
           'N',
           REC_PAYMENT.PAYMENT_AMOUNT,
           'N',
           L_CHECK_ID,
           REC_PAYMENT.INVOICE_ID,
           L_INVOICE_PAYMENT_ID,
           --FND_GLOBAL.USER_ID,
           NVL(L_USER_ID, FND_GLOBAL.USER_ID),
           SYSDATE,
           --1,
           REC_PAYMENT.PAYMENT_NUM, --modified by echizen 20180103 修改为和对应的计划付款行的行号一致
           L_PERIOD_NAME,
           'N',
           REC_PAYMENT.SET_OF_BOOKS_ID,
           -- FND_GLOBAL.USER_ID,
           NVL(L_USER_ID, FND_GLOBAL.USER_ID),
           SYSDATE,
           L_CONVERSION_DATE,
           L_CONVERSION_RATE,
           L_CONVERSION_TYPE,
           NULL,
           NULL,
           L_SUB_INVOICE_AMOUNT,
           L_SUB_INVOICE_AMOUNT,
           NULL,
           'N',
           REC_PAYMENT.ORG_ID);

        --12 更新发票数据状态

        UPDATE AP_PAYMENT_SCHEDULES_ALL
           SET AMOUNT_REMAINING          = AMOUNT_REMAINING -
                                           REC_PAYMENT.PAYMENT_AMOUNT,
               DISCOUNT_AMOUNT_REMAINING = 0,
               PAYMENT_STATUS_FLAG       = DECODE(AMOUNT_REMAINING -
                                                  REC_PAYMENT.PAYMENT_AMOUNT,
                                                  0,
                                                  'Y',
                                                  AMOUNT_REMAINING,
                                                  PAYMENT_STATUS_FLAG,
                                                  'P'),
               LAST_UPDATE_DATE          = SYSDATE,
               LAST_UPDATED_BY           = NVL(L_USER_ID, FND_GLOBAL.USER_ID),
               CHECKRUN_ID               = NULL
         WHERE INVOICE_ID = REC_PAYMENT.INVOICE_ID
           AND PAYMENT_NUM = REC_PAYMENT.PAYMENT_NUM;

        --13 更新发票表已支付金额
        UPDATE AP_INVOICES_ALL
           SET AMOUNT_PAID           = NVL(AMOUNT_PAID, 0) +
                                       REC_PAYMENT.PAYMENT_AMOUNT,
               DISCOUNT_AMOUNT_TAKEN = NVL(DISCOUNT_AMOUNT_TAKEN, 0),
               PAYMENT_STATUS_FLAG   = DECODE(INVOICE_AMOUNT -
                                              NVL(AMOUNT_PAID, 0) -
                                              REC_PAYMENT.PAYMENT_AMOUNT,
                                              0,
                                              'Y',
                                              INVOICE_AMOUNT -
                                              NVL(AMOUNT_PAID, 0),
                                              PAYMENT_STATUS_FLAG,
                                              'P'),
               LAST_UPDATE_DATE      = SYSDATE,
               LAST_UPDATED_BY       = NVL(L_USER_ID, FND_GLOBAL.USER_ID)
         WHERE INVOICE_ID = REC_PAYMENT.INVOICE_ID;
        --创建会计事件
        AP_ACCOUNTING(L_CHECK_ID);

        --add by sery 20161122 交叉币种方案 begin
        IF REC_PAYMENT.CURRENCY_CODE <> REC_PAYMENT.HFM_CURRENCY_CODE THEN
          LOG('交叉币种生成总账凭证开始');
          --生成付款后,总账信息
          SELECT GL_INTERFACE_CONTROL_S.NEXTVAL
            INTO L_INTERFACE_RUN_ID
            FROM DUAL;

          SELECT GL.GL_INTERFACE_CONTROL_S.NEXTVAL
            INTO L_GROUP_ID
            FROM DUAL;

          LOG('group_id:' || L_GROUP_ID);
          --获取帐套,会计科目结构
          SELECT SOB.CHART_OF_ACCOUNTS_ID, SOB.SET_OF_BOOKS_ID
            INTO L_CHART_OF_ACCOUNTS_ID, L_SOB_ID
            FROM HR_OPERATING_UNITS HOU, GL_SETS_OF_BOOKS SOB
           WHERE HOU.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
             AND HOU.ORGANIZATION_ID = REC_PAYMENT.ORG_ID;

          --获取期间
          SELECT GLPS.PERIOD_NAME
            INTO L_GL_INTERFACE.PERIOD_NAME
            FROM APPS.GL_PERIOD_STATUSES GLPS
           WHERE GLPS.APPLICATION_ID = 101
             AND GLPS.SET_OF_BOOKS_ID = L_SOB_ID
             AND TRUNC(REC_PAYMENT.PAYMENT_DATE) BETWEEN START_DATE AND
                 END_DATE
             AND NVL(ADJUSTMENT_PERIOD_FLAG, 'N') = 'N';

          SELECT GCC.SEGMENT3
            INTO L_ASSET_SEGMENT3
            FROM GL_CODE_COMBINATIONS GCC
           WHERE GCC.CODE_COMBINATION_ID = L_ASSET_CCID;

          SELECT GCC.SEGMENT3
            INTO L_PAY_SEGMENT3
            FROM GL_CODE_COMBINATIONS GCC
           WHERE GCC.CODE_COMBINATION_ID = L_PAY_CCID;

          SELECT GCC.SEGMENT3
            INTO L_GAIN_SEGMENT3
            FROM GL_CODE_COMBINATIONS GCC
           WHERE GCC.CODE_COMBINATION_ID = L_GAIN_CCID;

          L_CONVERSION_RATE              := GL_CURRENCY_API.GET_RATE(X_FROM_CURRENCY   => REC_PAYMENT.HFM_CURRENCY_CODE,
                                                                     X_TO_CURRENCY     => L_CURRENCY_CODE,
                                                                     X_CONVERSION_DATE => REC_PAYMENT.PAYMENT_DATE,
                                                                     X_CONVERSION_TYPE => 'Corporate');
          L_GL_INTERFACE.STATUS          := 'NEW';
          L_GL_INTERFACE.GROUP_ID        := L_GROUP_ID;
          L_GL_INTERFACE.SET_OF_BOOKS_ID := L_SOB_ID;
          --modified by echizen 20190113 started
          L_GL_INTERFACE.LEDGER_ID := L_SOB_ID;
          --modified by echizen 20190113 ended
          L_GL_INTERFACE.CHART_OF_ACCOUNTS_ID := L_CHART_OF_ACCOUNTS_ID;
          L_GL_INTERFACE.CURRENCY_CODE        := REC_PAYMENT.HFM_CURRENCY_CODE;
          --L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := 1;
          L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := 'Corporate';
          L_GL_INTERFACE.CURRENCY_CONVERSION_DATE      := REC_PAYMENT.PAYMENT_DATE;
          L_GL_INTERFACE.ACCOUNTING_DATE               := REC_PAYMENT.PAYMENT_DATE;
          --类别
          SELECT DISTINCT USER_JE_CATEGORY_NAME
            INTO L_GL_INTERFACE.USER_JE_CATEGORY_NAME
            FROM GL_JE_CATEGORIES
           WHERE USER_JE_CATEGORY_NAME = '记账凭证'
             AND LANGUAGE = USERENV('LANG');
          L_GL_INTERFACE.USER_JE_SOURCE_NAME := 'EMS导入'; --来源
          --日记帐批和批说明：
          L_GL_INTERFACE.REFERENCE1 := '日记账导入_' || REC_PAYMENT.TRADE_CODE || '_' ||
                                       REC_PAYMENT.PAYMENT_NUM; --批    --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
          L_GL_INTERFACE.REFERENCE2 := '日记账导入'; --批说明                 --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_

          --日记账分录名和说明
          L_GL_INTERFACE.REFERENCE4 := REC_PAYMENT.TRADE_CODE || '_' ||
                                       REC_PAYMENT.PAYMENT_NUM;
          L_GL_INTERFACE.REFERENCE5 := NULL;

          --日记账分录行说明
          L_GL_INTERFACE.REFERENCE10 := NULL;

          --other
          L_GL_INTERFACE.REFERENCE21  := REC_PAYMENT.INTERFACE_ID; --日记账行reference1
          L_GL_INTERFACE.REFERENCE22  := REC_PAYMENT.INTERFACE_ID; --日记账行reference2
          L_GL_INTERFACE.REFERENCE24  := L_GL_INTERFACE.GROUP_ID; --日记账行reference4
          L_GL_INTERFACE.DATE_CREATED := SYSDATE;
          L_GL_INTERFACE.ACTUAL_FLAG  := 'A';
          L_GL_INTERFACE.CREATED_BY   := FND_GLOBAL.USER_ID;
          --借方(DR)--应付总账中转
          L_GL_INTERFACE.ENTERED_DR   := L_SUB_INVOICE_AMOUNT /
                                         L_CONVERSION_RATE; --原币金额
          L_GL_INTERFACE.ACCOUNTED_DR := L_SUB_INVOICE_AMOUNT; --本位币金额
          L_GL_INTERFACE.ENTERED_CR   := NULL;
          L_GL_INTERFACE.ACCOUNTED_CR := NULL;
          --取中转银行的现金科目
          L_GL_INTERFACE.CODE_COMBINATION_ID := L_ASSET_CCID;
          --L_GL_INTERFACE.REFERENCE1          := 'DR';
          L_GL_INTERFACE.CONTEXT3 := L_ASSET_SEGMENT3; --会计科目

          INSERT INTO GL_INTERFACE VALUES L_GL_INTERFACE;

          --借方(DR)--已实现汇兑损益
          L_GL_INTERFACE.ENTERED_DR   := REC_PAYMENT.HFM_PAYMENT_AMOUNT -
                                         L_SUB_INVOICE_AMOUNT /
                                         L_CONVERSION_RATE;
          L_GL_INTERFACE.ACCOUNTED_DR := REC_PAYMENT.HFM_PAYMENT_AMOUNT *
                                         L_CONVERSION_RATE -
                                         L_SUB_INVOICE_AMOUNT; --本位币金额
          L_GL_INTERFACE.ENTERED_CR   := NULL;
          L_GL_INTERFACE.ACCOUNTED_CR := NULL;
          --取付款银行对应的已实现收益科目
          L_GL_INTERFACE.CODE_COMBINATION_ID := L_GAIN_CCID;
          --L_GL_INTERFACE.REFERENCE1          := 'DR';
          L_GL_INTERFACE.CONTEXT3 := L_GAIN_SEGMENT3; --会计科目
          INSERT INTO GL_INTERFACE VALUES L_GL_INTERFACE;
          --贷方(CR)--
          --根据付款计划推送的现金流项目进行拆分
          FOR DATA IN CUR_PLAN_ITEM(SUBSTR(REC_PAYMENT.PLAN_ITEM_STR,
                                           3,
                                           LENGTH(REC_PAYMENT.PLAN_ITEM_STR) - 4),
                                    P_SPLIT => '},{') LOOP
            --l_record_count:=l_record_count+1;
            --字符串进行拆分
            --现金流事业部
            L_BUSINESS_CODE := PKG_COMMON.FUNC_PARSEJSON_BYKEY(P_JSONSTR => DATA.COLUMN_VALUE,
                                                               P_KEY     => 'U');
            --现金流项目
            L_ACCOUNT_CODE := PKG_COMMON.FUNC_PARSEJSON_BYKEY(P_JSONSTR => DATA.COLUMN_VALUE,
                                                              P_KEY     => 'Y');
            --现金流量金额
            L_AMOUNT := PKG_COMMON.FUNC_PARSEJSON_BYKEY(P_JSONSTR => DATA.COLUMN_VALUE,
                                                        P_KEY     => 'A');
            --最后一条记录的时候用总支付金额-前面的金额
            IF DATA.ROW_COUNT = CUR_PLAN_ITEM%ROWCOUNT THEN
              L_PAYMENT_AMOUNT := REC_PAYMENT.HFM_PAYMENT_AMOUNT -
                                  L_SUMMARY_AMOUNT;
            ELSE
              L_PAYMENT_AMOUNT := ROUND(REC_PAYMENT.HFM_PAYMENT_AMOUNT *
                                        L_AMOUNT /
                                        REC_PAYMENT.PAYMENT_AMOUNT,
                                        2);
              L_SUMMARY_AMOUNT := L_SUMMARY_AMOUNT + L_PAYMENT_AMOUNT;
            END IF;
            L_GL_INTERFACE.ENTERED_CR   := L_PAYMENT_AMOUNT;
            L_GL_INTERFACE.ACCOUNTED_CR := L_PAYMENT_AMOUNT *
                                           L_CONVERSION_RATE;
            L_GL_INTERFACE.ENTERED_DR   := NULL;
            L_GL_INTERFACE.ACCOUNTED_DR := NULL;
            --取付款银行对应的现金科目
            L_GL_INTERFACE.CODE_COMBINATION_ID := L_PAY_CCID;
            --L_GL_INTERFACE.REFERENCE1          := 'CR';
            L_GL_INTERFACE.ATTRIBUTE12 := L_BUSINESS_CODE; --事业部代码
            L_GL_INTERFACE.ATTRIBUTE11 := L_ACCOUNT_CODE; --现金流量项代码
            L_GL_INTERFACE.CONTEXT3    := L_PAY_SEGMENT3; --会计科目
            INSERT INTO GL_INTERFACE VALUES L_GL_INTERFACE;
          END LOOP;

          SELECT MAX(JES.JE_SOURCE_NAME)
            INTO L_GL_INTERFACE_CONTROL.JE_SOURCE_NAME
            FROM GL_JE_SOURCES_VL JES
           WHERE JES.USER_JE_SOURCE_NAME =
                 L_GL_INTERFACE.USER_JE_SOURCE_NAME; --来源
          --插入数据:gl_interface_control
          INSERT INTO GL_INTERFACE_CONTROL
            (JE_SOURCE_NAME,
             GROUP_ID,
             INTERFACE_RUN_ID,
             SET_OF_BOOKS_ID,
             STATUS)
          VALUES
            (L_GL_INTERFACE_CONTROL.JE_SOURCE_NAME,
             L_GROUP_ID,
             L_INTERFACE_RUN_ID,
             L_SOB_ID,
             'S');
          L_REQ_ID := FND_REQUEST.SUBMIT_REQUEST('SQLGL',
                                                 'GLLEZL',
                                                 '',
                                                 TO_CHAR(SYSDATE,
                                                         'YYYY/MM/DD HH24:MI:SS'),
                                                 FALSE,
                                                 L_INTERFACE_RUN_ID,
                                                 L_SOB_ID,
                                                 'N',
                                                 NULL,
                                                 NULL,
                                                 'N',
                                                 'O',
                                                 CHR(0));

          COMMIT;
        END IF;
        --add by sery 20161122 交叉币种方案 end
        COMMIT;

        LOG('付款计划:' || REC_PAYMENT.BILL_NUMBER || ',发票编号:' ||
            REC_PAYMENT.TRADE_CODE || '导入付款成功！');
        --更新接口表已处理标识
        UPDATE CP_PAYMENT_IN_INTERFACE@TO_HFM.AULDEY.COM CII
           SET ERP_OP_FLAG = 'Y', ERP_OP_MSG = NULL --mod by is_chenmanqiong 20190618 TB WT-4822
         WHERE CII.INTERFACE_ID = REC_PAYMENT.INTERFACE_ID;
        COMMIT;
      EXCEPTION
        WHEN L_EXCEPTION THEN
          ROLLBACK;
          L_ERROR_COUNT := L_ERROR_COUNT + 1;
          LOG(SUBSTRB(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                      SQLERRM,
                      1,
                      240));
          UPDATE_STATUS(X_RETURN_STATUS => X_RETURN_STATUS,
                        X_RETURN_MSG    => X_RETURN_MSG,
                        P_INTERFACE_ID  => REC_PAYMENT.INTERFACE_ID,
                        P_ERROR_MSG     => L_ERROR_MSG);
        WHEN OTHERS THEN
          ROLLBACK;
          L_ERROR_COUNT := L_ERROR_COUNT + 1;
          LOG(SUBSTRB(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE || '-' ||
                      SQLERRM,
                      1,
                      240));
      END;
    END LOOP;
    X_ERR_COUNT := L_ERROR_COUNT;
  EXCEPTION
    WHEN OTHERS THEN
      X_RETURN_STATUS := 'E';
      X_RETURN_MSG    := SQLERRM;
  END;

  PROCEDURE MAIN(ERRBUF           OUT VARCHAR2,
                 RETCODE          OUT VARCHAR2,
                 P_ORG_ID         IN NUMBER,
                 P_INVOICE_NUMBER IN VARCHAR2) IS
    V_RETURN_STATUS VARCHAR2(100);
    V_RETURN_MSG    VARCHAR2(4000);
    V_ERR_COUNT     NUMBER;
    V_CNT           NUMBER;

  BEGIN
    RETCODE := 0;
    /*SELECT COUNT(1)
     INTO V_CNT
     FROM FND_CONC_REQ_SUMMARY_V T1
    WHERE T1.PROGRAM_SHORT_NAME = 'CUXAPPAYSCHEDULE'
      AND T1.PHASE_CODE IN ('P', 'R');*/
    /*IF v_cnt > 0 THEN
      log('CUX_付款与资金系统接口请求正在执行中,不能运行CUX_付款与资金系统接口');
      retcode := 1;
      RETURN;
    END IF;*/

    LOG('--------------导入付款开始-------------');
    BEGIN
      CREATE_PAYMENT(X_RETURN_STATUS => V_RETURN_STATUS,
                     X_RETURN_MSG    => V_RETURN_MSG,
                     X_ERR_COUNT     => V_ERR_COUNT,
                     P_ORG_ID        => P_ORG_ID);
      IF V_RETURN_STATUS = 'E' THEN
        RETCODE := 1;
        LOG(V_RETURN_MSG);
        ERRBUF := V_RETURN_MSG;
      ELSIF V_ERR_COUNT > 0 THEN
        RETCODE := 1;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := 1;
        ERRBUF  := SQLERRM;
    END;
    LOG('--------------导入付款结束-------------');

    LOG('--------------暂挂发票开始-------------');
    BEGIN
      INVOICE_HOLD_PROCESS(X_RETURN_STATUS => V_RETURN_STATUS,
                           X_RETURN_MSG    => V_RETURN_MSG,
                           X_ERR_COUNT     => V_ERR_COUNT,
                           P_ORG_ID        => P_ORG_ID);

      IF V_RETURN_STATUS = 'E' THEN
        LOG(V_RETURN_MSG);
        RETCODE := 1;
      ELSIF V_ERR_COUNT > 0 THEN
        --暂挂发票过程中有发票暂挂不成功
        RETCODE := 1;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := 1;
        ERRBUF  := SQLERRM;
    END;
    LOG('--------------暂挂发票结束-------------');

    LOG('--------------推送付款计划开始-------------');
    BEGIN
      PUSH_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                    X_RETURN_MSG    => V_RETURN_MSG,
                    P_ORG_ID        => P_ORG_ID,
                    P_INVOICE_NUM   => P_INVOICE_NUMBER,
                    X_ERR_COUNT     => V_ERR_COUNT);
      IF V_RETURN_STATUS = 'E' THEN
        RETCODE := 1;
        LOG(V_RETURN_MSG);
        ERRBUF := V_RETURN_MSG;
      ELSIF V_ERR_COUNT > 0 THEN
        RETCODE := 1;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := 1;
        ERRBUF  := SQLERRM;
    END;

    LOG('--------------推送付款计划结束-------------');

  EXCEPTION
    WHEN OTHERS THEN
      RETCODE := 2;
      ERRBUF  := SQLERRM;
  END;

  PROCEDURE MAIN_CREATE_PAYMENT(ERRBUF   OUT VARCHAR2,
                                RETCODE  OUT VARCHAR2,
                                P_ORG_ID IN NUMBER) IS
    V_RETURN_STATUS VARCHAR2(100);
    V_RETURN_MSG    VARCHAR2(4000);
    V_ERR_COUNT     NUMBER;
    V_CNT           NUMBER;
    L_DUMMY         NUMBER; --add by IS_CHENMANQIONG 20180402
  BEGIN

    --add by IS_CHENMANQIONG 20180402 begin
    -- 验证参数
    LOOP
      SELECT COUNT(1)
        INTO L_DUMMY
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE = 'R' --modiry by IS_CHENMANQIONG 20180409 ERP-3775
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID < FND_GLOBAL.CONC_REQUEST_ID
         AND (FCR.ARGUMENT1 = NVL(TO_CHAR(P_ORG_ID), FCR.ARGUMENT1));

      DBMS_LOCK.SLEEP(3);

      EXIT WHEN L_DUMMY = 0;
    END LOOP;

    --add by IS_CHENMANQIONG 20180402 end

    RETCODE := 0;
    LOG('--------------导入付款开始-------------');
    BEGIN
      CREATE_PAYMENT(X_RETURN_STATUS => V_RETURN_STATUS,
                     X_RETURN_MSG    => V_RETURN_MSG,
                     X_ERR_COUNT     => V_ERR_COUNT,
                     P_ORG_ID        => P_ORG_ID);
      IF V_RETURN_STATUS = 'E' THEN
        RETCODE := 1;
        LOG(V_RETURN_MSG);
        ERRBUF := V_RETURN_MSG;
      ELSIF V_ERR_COUNT > 0 THEN
        RETCODE := 1;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := 1;
        ERRBUF  := SQLERRM;
    END;
    LOG('--------------导入付款结束-------------');
  END MAIN_CREATE_PAYMENT;

  PROCEDURE MAIN_INVOICE_HOLD_PROCESS(ERRBUF   OUT VARCHAR2,
                                      RETCODE  OUT VARCHAR2,
                                      P_ORG_ID IN NUMBER,
                                      P_USER   IN VARCHAR2) IS
    V_RETURN_STATUS VARCHAR2(100);
    V_RETURN_MSG    VARCHAR2(4000);
    V_ERR_COUNT     NUMBER;
    V_CNT           NUMBER;
  BEGIN
    LOG('--------------暂挂发票开始-------------');
    BEGIN
      INVOICE_HOLD_PROCESS(X_RETURN_STATUS => V_RETURN_STATUS,
                           X_RETURN_MSG    => V_RETURN_MSG,
                           X_ERR_COUNT     => V_ERR_COUNT,
                           P_ORG_ID        => P_ORG_ID,
                           P_USER          => P_USER);

      IF V_RETURN_STATUS = 'E' THEN
        LOG(V_RETURN_MSG);
        RETCODE := 1;
      ELSIF V_ERR_COUNT > 0 THEN
        --暂挂发票过程中有发票暂挂不成功
        RETCODE := 1;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := 1;
        ERRBUF  := SQLERRM;
    END;
    LOG('--------------暂挂发票结束-------------');
  END MAIN_INVOICE_HOLD_PROCESS;
  PROCEDURE MAIN_PUSH_SCHEDULE(ERRBUF           OUT VARCHAR2,
                               RETCODE          OUT VARCHAR2,
                               P_ORG_ID         IN NUMBER,
                               P_INVOICE_NUMBER IN VARCHAR2,
                               P_REPORT_FLAG    IN VARCHAR2,
                               P_USER           IN VARCHAR2) IS
    V_RETURN_STATUS VARCHAR2(100);
    V_RETURN_MSG    VARCHAR2(4000);
    V_ERR_COUNT     NUMBER;
    V_CNT           NUMBER;
    L_DUMMY         NUMBER; --add by IS_CHENMANQIONG 20180710 ERP-3775
  BEGIN

    --add by IS_CHENMANQIONG 20200115 WT-11847 begin
    --add by IS_CHENMANQIONG 20180716  ERP-3775 begin
    -- 验证参数
    /*    LOOP
      SELECT COUNT(1)
        INTO L_DUMMY
        FROM FND_CONCURRENT_REQUESTS FCR
       WHERE FCR.PHASE_CODE IN ('R', 'P') --modiry by IS_CHENMANQIONG 20180409 ERP-3775
         AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
         AND FCR.REQUEST_ID < FND_GLOBAL.CONC_REQUEST_ID
         AND FCR.ARGUMENT1 = NVL(TO_CHAR(P_ORG_ID), FCR.ARGUMENT1)
            \*          AND FCR.ARGUMENT2 = nvl(P_INVOICE_NUMBER,FCR.ARGUMENT2)
            AND FCR.ARGUMENT3 = nvl(P_REPORT_FLAG,FCR.ARGUMENT3)*\
         AND FCR.ARGUMENT4 = NVL(P_USER, FCR.ARGUMENT4);

      DBMS_LOCK.SLEEP(30);

      EXIT WHEN L_DUMMY = 0;
    END LOOP;*/
    --add by IS_CHENMANQIONG 20180716  ERP-3775 end
    --add by IS_CHENMANQIONG 20200115 WT-11847 end

    --add by is_chenmanqiong 20200116 tb WT-11847 start
    log('参数: P_ORG_ID=' || P_ORG_ID || ' P_INVOICE_NUMBER=' ||
        P_INVOICE_NUMBER || ' P_REPORT_FLAG=' || ' ');

    SELECT COUNT(1)
      INTO L_DUMMY
      FROM FND_CONCURRENT_REQUESTS FCR
     WHERE FCR.PHASE_CODE IN ('R', 'P') --modiry by IS_CHENMANQIONG 20180409 ERP-3775
       AND FCR.CONCURRENT_PROGRAM_ID = FND_GLOBAL.CONC_PROGRAM_ID
       AND FCR.REQUEST_ID < FND_GLOBAL.CONC_REQUEST_ID
       AND FCR.ARGUMENT1 = NVL(TO_CHAR(P_ORG_ID), FCR.ARGUMENT1)
          /*          AND FCR.ARGUMENT2 = nvl(P_INVOICE_NUMBER,FCR.ARGUMENT2)
          AND FCR.ARGUMENT3 = nvl(P_REPORT_FLAG,FCR.ARGUMENT3)*/
       AND FCR.ARGUMENT4 = NVL(P_USER, FCR.ARGUMENT4);

    IF L_DUMMY > 0 THEN
      log('请求：【CUX_AP_推送待付款记录到资金系统】有相同参数：公司ID:' || P_ORG_ID || ' 用户编号:' ||
          P_USER || ' 正在跑！请勿重新提交，避免重复推送');
      GOTO end_loop;
    END IF;
    --add by is_chenmanqiong 20200116 tb WT-11847 end

    LOG('--------------推送付款计划开始-------------');
    BEGIN
      PUSH_SCHEDULE(X_RETURN_STATUS => V_RETURN_STATUS,
                    X_RETURN_MSG    => V_RETURN_MSG,
                    P_ORG_ID        => P_ORG_ID,
                    P_INVOICE_NUM   => P_INVOICE_NUMBER,
                    P_REPORT_FLAG   => P_REPORT_FLAG,
                    P_USER          => P_USER,
                    X_ERR_COUNT     => V_ERR_COUNT);
      IF V_RETURN_STATUS = 'E' THEN
        RETCODE := 1;
        LOG(V_RETURN_MSG);
        ERRBUF := V_RETURN_MSG;
      ELSIF V_ERR_COUNT > 0 THEN
        RETCODE := 1;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETCODE := 1;
        ERRBUF  := SQLERRM;
    END;

    <<end_loop>> --add by is_chenmanqiong 20200116 tb WT-11847
    LOG('--------------推送付款计划结束-------------');

  END MAIN_PUSH_SCHEDULE;

  FUNCTION GET_USER_ID(P_USER_CODE IN VARCHAR2) RETURN NUMBER IS
    L_EMPLOYEE_ID NUMBER;
    L_USER_ID     NUMBER;
  BEGIN
    BEGIN
      SELECT PPF.PERSON_ID
        INTO L_EMPLOYEE_ID
        FROM PER_ALL_PEOPLE_F PPF
       WHERE PPF.ATTRIBUTE2 = P_USER_CODE
         AND SYSDATE BETWEEN NVL(PPF.EFFECTIVE_START_DATE, SYSDATE - 1) AND
             NVL(PPF.EFFECTIVE_END_DATE, SYSDATE + 1);
    EXCEPTION
      WHEN OTHERS THEN
        RETURN NULL;
    END;

    IF L_EMPLOYEE_ID IS NOT NULL THEN
      SELECT FU.USER_ID
        INTO L_USER_ID
        FROM FND_USER FU
       WHERE FU.EMPLOYEE_ID = L_EMPLOYEE_ID
         AND SYSDATE BETWEEN NVL(TRUNC(FU.START_DATE), SYSDATE) AND
             NVL(TRUNC(FU.END_DATE), SYSDATE + 1);

      RETURN L_USER_ID;
    END IF;
  END GET_USER_ID;
END CUX_AP_PAYMENT_TO_HFM_PKG;
/
