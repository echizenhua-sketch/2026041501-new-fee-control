
  CREATE OR REPLACE PACKAGE "APPS"."CUX_EMS_GL_IMPORT" IS

   -- Author  : lijiahong@chinasie.com
   -- Created : 2011-8-10 13:55:44
   -- Purpose : 导入EMS总账日记账

   --全局变量
   V_SOB_ID           NUMBER;
   V_INTERFACE_RUN_ID NUMBER;
   V_GROUP_ID         NUMBER;
   V_CROWCOUNT        NUMBER := 0;

   --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 start
   FUNCTION GET_BASE_CURRENCY_CODE(P_ORG_ID IN NUMBER) RETURN VARCHAR2;

   FUNCTION GET_PERIOD_END_DATE(P_ORG_ID      IN NUMBER,
                                P_PERIOD_NAME IN VARCHAR2) RETURN DATE;
   --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 end

   --主程序
   --p_org_id:从系统配置文件中获取ORG_ID
   --p_invoice_num：发票编号，为空时则批量导入，不为空时则选择导入
   --p_imp_erp_by:导入人员，为空时则批量导入
   --p_source :来源
   PROCEDURE MAIN_P(ERRBUF        OUT VARCHAR2,
                    RETCODE       OUT VARCHAR2,
                    P_EMS_GL_NUM  IN VARCHAR2,
                    P_ORG_ID      IN NUMBER,
                    P_IMP_ERP_BY  IN VARCHAR2,
                    P_SOURCE      IN VARCHAR2,
                    P_PERIOD_NAME IN VARCHAR2);

	 PROCEDURE IMPORT_MIDGRP_GL_INTERFACE(RETCODE                 OUT NUMBER,
                                        ERRBUF                  OUT VARCHAR2,
                                        P_ORG_ID                IN NUMBER,
                                        P_PERIOD_NAME           IN VARCHAR2,
                                        P_USER_JE_CATEGORY_NAME IN VARCHAR2,
                                        P_CURRENCY_CODE         IN VARCHAR2,
                                        P_SOURCE                IN VARCHAR2);
   --导入EMS日记账到ERP接口表
   --p_org_id:从系统配置文件中获取ORG_ID
   --p_invoice_num：发票编号
   --p_imp_erp_by:导入人员，为空时则批量导入
   --p_source :来源
   PROCEDURE IMPORT_TO_GL_INTERFACE(RETCODE OUT NUMBER,
                                    ERRBUF  OUT VARCHAR2
                                    --,p_ems_gl_num in varchar2
                                   ,
                                    P_ORG_ID                IN NUMBER,
                                    P_PERIOD_NAME           IN VARCHAR2,
                                    P_USER_JE_CATEGORY_NAME IN VARCHAR2,
                                    P_CURRENCY_CODE         IN VARCHAR2,
                                    P_IMP_ERP_BY            IN VARCHAR2,
                                    P_SOURCE                IN VARCHAR2);

   --回写erp自定义接口表状态
   --p_org_id:从系统配置文件中获取ORG_ID
   --p_invoice_num：发票编号
   PROCEDURE UPDATE_CUX_INTERFACE_STATUS(P_ERROR_MSG  IN VARCHAR2,
                                         P_ERROR_CODE IN VARCHAR2,
                                         P_STATUS     IN VARCHAR2
                                         --,p_ems_gl_num in varchar2
                                        ,
                                         P_ORG_ID                IN NUMBER,
                                         P_PERIOD_NAME           IN VARCHAR2 DEFAULT NULL,
                                         P_USER_JE_CATEGORY_NAME IN VARCHAR2 DEFAULT NULL,
                                         P_CURRENCY_CODE         IN VARCHAR2 DEFAULT NULL,
                                         P_IMP_ERP_BY            IN VARCHAR2,
                                         P_SOURCE                IN VARCHAR2);
   --判断是否导入日记账成功
   --每隔几分钟运行的请求
   PROCEDURE CHECK_CUX_INTERFACE_STATUS(RETCODE OUT NUMBER,
                                        ERRBUF  OUT VARCHAR2);
   --日记账冲销    add by sie_suwenlong  2011-12-12
   --p_ems_gl_num    EMS单据号
   --org_id          组织ID
   PROCEDURE CUX_GLPREV_P(RETCODE         OUT NUMBER,
                          ERRBUF          OUT VARCHAR2,
                          P_ORG_ID        IN NUMBER,
                          P_EMS_GL_NUM    IN VARCHAR2,
                          P_DATE          IN DATE,
                          P_REV_SIGN_FLAG IN VARCHAR2);
   --判断日记账是否冲销    add by sie_suwenlong  2011-12-16
   --p_ems_gl_num    EMS单据号
   --org_id          组织ID
   PROCEDURE CUX_GET_GLPREV_STATUS_P(RETCODE      OUT NUMBER,
                                     ERRBUF       OUT VARCHAR2,
                                     P_ORG_ID     IN NUMBER,
                                     P_EMS_GL_NUM IN VARCHAR2);

   /*===============================================================
     Program Name:   IMPORT_HEC_GL_INTERFACE
     Author      :   vinsion
     Created     :   2026-05-26
     Purpose     :   HEC 总账日记账数据导入 ERP GL_INTERFACE
     Parameters  :
                  out  RETCODE                 -- 并发请求返回码：0成功，1警告，2错误
                  out  ERRBUF                  -- 并发请求错误信息
                  in   P_ORG_ID                -- OU_CODE(ORGANIZATION_ID)
                  in   P_PERIOD_NAME           -- 会计期间
                  in   P_USER_JE_CATEGORY_NAME -- 日记账类别
                  in   P_CURRENCY_CODE         -- 币种代码
                  in   P_SOURCE                -- 日记账来源

     Return      :   无
     Description :
                  将 CUX_HEC_GL_INTERFACE 中状态为 PENDING/NEW/ERROR 的数据，
                  校验 OU、期间、币种、科目后写入 GL_INTERFACE，
                  提交 GLLEZL 请求导入日记账，并更新处理状态。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-26   vinsion           Creation
     V1.1      2026-08-14   codex             MAIN_P 参数顺序修正为 ERRBUF/RETCODE 标准位序;
                                             业务校验失败默认返回 RETCODE=1(警告)并打印错误日志
     V1.2      2026-08-27   echizen_hua       日记账行说明修改为 REFERENCE10-DESCRIPTION 拼接并按 240 字节上限截断
   ===============================================================*/
   PROCEDURE IMPORT_HEC_GL_INTERFACE(RETCODE                 OUT VARCHAR2,
                                     ERRBUF                  OUT VARCHAR2,
                                     P_ORG_ID                IN NUMBER,
                                     P_PERIOD_NAME           IN VARCHAR2,
                                     P_USER_JE_CATEGORY_NAME IN VARCHAR2,
                                     P_CURRENCY_CODE         IN VARCHAR2,
                                     P_SOURCE                IN VARCHAR2);
END CUX_EMS_GL_IMPORT;
/


  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_EMS_GL_IMPORT" IS

	 PROCEDURE LOG(P_MSG IN VARCHAR2) IS
	 BEGIN
     FND_FILE.PUT_LINE(FND_FILE.OUTPUT, P_MSG);
		 DBMS_OUTPUT.put_line(P_MSG);
	 END;

   /*===============================================================
     Program Name:   NORMALIZE_VARCHAR2_FIELD
     Author      :   echizen_hua
     Created     :   2026-08-27
     Purpose     :   清洗分行符并按字节上限安全截断字符串
     Parameters  :
                  in   P_VALUE       -- 原始字符串
                  in   P_MAX_BYTES   -- 最大允许字节数
     Return      :   VARCHAR2      -- 清洗并截断后的字符串
     Description :
                  先将回车/换行符清洗为空格或去除，再按字符回退截断，
                  确保 UTF-8 多字节环境下不超过字段上限且不破坏中文字符。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-08-27   echizen_hua       Creation
   ===============================================================*/
   FUNCTION NORMALIZE_VARCHAR2_FIELD(P_VALUE     IN VARCHAR2,
                                     P_MAX_BYTES IN PLS_INTEGER) RETURN VARCHAR2 IS
      L_VALUE  VARCHAR2(32767);
      L_RESULT VARCHAR2(32767);
   BEGIN
      IF P_VALUE IS NULL THEN
         RETURN NULL;
      END IF;

      -- 1.1 清洗回车换行符
      L_VALUE := REPLACE(REPLACE(P_VALUE, CHR(13), ''), CHR(10), '');

      -- 1.2 未超长直接返回
      IF P_MAX_BYTES IS NULL OR P_MAX_BYTES <= 0 OR NVL(LENGTHB(L_VALUE), 0) <= P_MAX_BYTES THEN
         RETURN L_VALUE;
      END IF;

      -- 1.3 按字符逐步回退，确保字节数不超过上限且不截断半个中文字符
      L_RESULT := SUBSTR(L_VALUE, 1, LEAST(LENGTH(L_VALUE), P_MAX_BYTES));
      WHILE L_RESULT IS NOT NULL AND LENGTHB(L_RESULT) > P_MAX_BYTES LOOP
         L_RESULT := SUBSTR(L_RESULT, 1, LENGTH(L_RESULT) - 1);
      END LOOP;

      RETURN L_RESULT;
   END NORMALIZE_VARCHAR2_FIELD;
   --主程序
   --p_invoice_id
   --p_invoice_num：发票编号，为空时则批量导入，不为空时则选择导入
   PROCEDURE MAIN_P(ERRBUF        OUT VARCHAR2,
                    RETCODE       OUT VARCHAR2,
                    P_EMS_GL_NUM  IN VARCHAR2,
                    P_ORG_ID      IN NUMBER,
                    P_IMP_ERP_BY  IN VARCHAR2,
                    P_SOURCE      IN VARCHAR2,
                    P_PERIOD_NAME IN VARCHAR2) AS
      CURSOR CUX_EMS_GL_IF IS
      --通过公司,期间,类别代码,币别来进行区分
         SELECT DISTINCT P_ORG_ID ORG_ID,
                         CGL.PERIOD_NAME,
                         CGL.USER_JE_CATEGORY_NAME,
                         CGL.CURRENCY_CODE --cgl.ems_gl_num
           FROM CUX_EMS_GL_IMPORT_INTERFACE CGL
          WHERE 1 = 1
               --AND CGL.EMS_GL_NUM = NVL(P_EMS_GL_NUM, CGL.EMS_GL_NUM)
            AND CGL.USER_JE_SOURCE_NAME = P_SOURCE
               --AND cgl.ems_gl_num IN('ZJDB201611290440','ZJDB201611290439')
            AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CGL.OU_ID, CGL.PROXY_USER) = NVL(P_ORG_ID, -1) --modify by niechunjie 20161111 原程序： cgl.ou_id = nvl(p_org_id ,-1)
               --AND CGL.IMP_ERP_BY = NVL(P_IMP_ERP_BY, CGL.IMP_ERP_BY)
            AND (CGL.IMP_ERP_BY = P_IMP_ERP_BY OR P_IMP_ERP_BY IS NULL)
            AND CGL.PERIOD_NAME = P_PERIOD_NAME
            AND CGL.INT_STATUS IN ('UNPROCESS', 'FAILED', 'ERROR');

      --start add by vinsion@2024-09-12 增加中台导入数据
      CURSOR CUR_MIDGRP_GL_IF IS
         SELECT DISTINCT MG.ORG_ID,
                         MG.PERIOD_NAME,
                         MG.USER_JE_CATEGORY_NAME,
                         MG.CURRENCY_CODE
           FROM CUX_MIDGRP_GL_INTERFACE MG
          WHERE 1 = 1
            AND MG.USER_JE_SOURCE_NAME = P_SOURCE
            AND MG.ORG_ID = P_ORG_ID
            AND MG.PERIOD_NAME = P_PERIOD_NAME
            AND NVL(MG.PROCESS_STATUS, 'NEW') <> 'COMPLETED';
      --end add by vinsion@2024-09-12
      V_REQ_ID NUMBER;
      L_LEGACY_RETCODE NUMBER;
   BEGIN
      -- Initialize API return status to success
      RETCODE := '0';
      ERRBUF  := NULL;
      --全局变量赋值：v_group_id
      SELECT GL_INTERFACE_CONTROL_S.NEXTVAL
        INTO V_GROUP_ID
        FROM DUAL;
      --全局变量赋值：v_interface_run_id
      SELECT GL_INTERFACE_CONTROL_S.NEXTVAL
        INTO V_INTERFACE_RUN_ID
        FROM DUAL;

      --start add by vinsion@2024-09-13 中台杂项数据导入
      IF P_SOURCE = '中台导入' THEN
         FOR CC IN CUR_MIDGRP_GL_IF
         LOOP
            --调用导入到ERP标准接口表程序
            IMPORT_MIDGRP_GL_INTERFACE(L_LEGACY_RETCODE,
                                       ERRBUF,
                                       P_ORG_ID,
                                       CC.PERIOD_NAME,
                                       CC.USER_JE_CATEGORY_NAME,
                                       CC.CURRENCY_CODE,
                                       P_SOURCE);
            -- 1.1 旧过程使用 NUMBER 返回码，主并发入口统一转换为 EBS 标准字符返回码
            RETCODE := CASE
                          WHEN L_LEGACY_RETCODE IN (0, 1, 2) THEN TO_CHAR(L_LEGACY_RETCODE)
                          WHEN L_LEGACY_RETCODE = 3 THEN '2'
                          ELSE '0'
                       END;
         END LOOP;
      -- vinsion@2026-05-26 新增：费控导入分支，调用 IMPORT_HEC_GL_INTERFACE
      -- 该方法内部已包含 GL_INTERFACE_CONTROL 插入和 GLLEZL 请求提交，无需走 MAIN_P 底部公共提交
      ELSIF P_SOURCE = '费控导入' THEN
         IMPORT_HEC_GL_INTERFACE(RETCODE,
                                 ERRBUF,
                                 P_ORG_ID,
                                 P_PERIOD_NAME,
                                 NULL,  -- P_USER_JE_CATEGORY_NAME: 不按类别过滤
                                 NULL,  -- P_CURRENCY_CODE: 不按币种过滤
                                 P_SOURCE);
         RETURN;
      ELSE
         --end add by vinsion@2024-09-13
         FOR CC IN CUX_EMS_GL_IF
         LOOP
            --调用导入到ERP标准接口表程序
            IMPORT_TO_GL_INTERFACE(L_LEGACY_RETCODE,
                                   ERRBUF
                                   --,cc.ems_gl_num
                                  ,
                                   P_ORG_ID,
                                   CC.PERIOD_NAME,
                                   CC.USER_JE_CATEGORY_NAME,
                                   CC.CURRENCY_CODE,
                                   P_IMP_ERP_BY,
                                   P_SOURCE);
            -- 1.2 旧过程历史上存在 3 表示异常，主入口按 2=错误返回给并发管理器
            RETCODE := CASE
                          WHEN L_LEGACY_RETCODE IN (0, 1, 2) THEN TO_CHAR(L_LEGACY_RETCODE)
                          WHEN L_LEGACY_RETCODE = 3 THEN '2'
                          ELSE '0'
                       END;
         END LOOP;
      END IF;

      --提交请求，导入日记账
      IF V_CROWCOUNT >= 1 THEN
         V_REQ_ID := FND_REQUEST.SUBMIT_REQUEST('SQLGL',
                                                'GLLEZL',
                                                '',
                                                TO_CHAR(SYSDATE, 'YYYY/MM/DD HH24:MI:SS'),
                                                FALSE,
                                                V_INTERFACE_RUN_ID,
                                                V_SOB_ID,
                                                'N',
                                                NULL,
                                                NULL,
                                                'N',
                                                'O',
                                                CHR(0));

         COMMIT;
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, '请求ID：' || V_REQ_ID || '...<BR/>');
      ELSE

         FND_FILE.PUT_LINE(FND_FILE.OUTPUT,
                           '<br/>---------------------------<br/>没有要处理的数据');
      END IF;

   EXCEPTION
      WHEN OTHERS THEN
         --回写EMS自定义接口表处理状态
         UPDATE_CUX_INTERFACE_STATUS(P_ERROR_MSG  => '导入日记账失败',
                                     P_ERROR_CODE => '3001',
                                     P_STATUS     => 'FAILED',
                                     P_ORG_ID     => P_ORG_ID,
                                     P_IMP_ERP_BY => P_IMP_ERP_BY,
                                     P_SOURCE     => P_SOURCE);
         --程序异常
         RETCODE := '2';
         ERRBUF  := '失败';
   END MAIN_P;

   /*============================================================================
   Procedure :  GET_CCID
   Purpose   :  获取CCID
   ==============================================================================*/
   FUNCTION GET_CCID(P_SOB_ID          IN NUMBER,
                     P_CONCAT_SEGMENTS IN VARCHAR2,
                     X_RETURN_STATUS   OUT VARCHAR2,
                     X_RETURN_MSG      OUT VARCHAR2) RETURN NUMBER IS
      V_CHART_OF_ACCOUNTS_ID NUMBER;
      V_CODE_COMBINATION_ID  NUMBER;
   BEGIN
      X_RETURN_STATUS := 'S';
      X_RETURN_MSG    := NULL;

      SELECT SOB.CHART_OF_ACCOUNTS_ID
        INTO V_CHART_OF_ACCOUNTS_ID
        FROM GL_SETS_OF_BOOKS SOB
       WHERE SOB.SET_OF_BOOKS_ID = P_SOB_ID;

      --判断帐户是否存在,帐户不存在，则系统自动生成
      --验证科目组合，如果不存在，则建立
      IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                       APPL_SHORT_NAME  => 'SQLGL',
                                       KEY_FLEX_CODE    => 'GL#',
                                       STRUCTURE_NUMBER => V_CHART_OF_ACCOUNTS_ID,
                                       CONCAT_SEGMENTS  => P_CONCAT_SEGMENTS) THEN
         --获取validate_segs处理过的科目组合的ID
         V_CODE_COMBINATION_ID := FND_FLEX_KEYVAL.COMBINATION_ID();
      ELSE
         -- x_errmsg := fnd_flex_keyval.error_message();
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := '生成帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE();
      END IF;

      RETURN V_CODE_COMBINATION_ID;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_RETURN_MSG    := '生成帐户组合错误:' || SUBSTRB(SQLERRM || '-' || DBMS_UTILITY.FORMAT_CALL_STACK ||
                                                   DBMS_UTILITY.FORMAT_ERROR_STACK,
                                                   1,
                                                   2000);
   END GET_CCID;

   --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 START
   FUNCTION GET_BASE_CURRENCY_CODE(P_ORG_ID IN NUMBER) RETURN VARCHAR2 IS
      L_BASE_CURRENCY_CODE VARCHAR2(500);
   BEGIN
      SELECT SOB.CURRENCY_CODE
        INTO L_BASE_CURRENCY_CODE
        FROM HR_OPERATING_UNITS HOU,
             GL_SETS_OF_BOOKS   SOB
       WHERE HOU.ORGANIZATION_ID = P_ORG_ID
         AND HOU.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID;

      RETURN L_BASE_CURRENCY_CODE;
   END GET_BASE_CURRENCY_CODE;

   FUNCTION GET_PERIOD_END_DATE(P_ORG_ID      IN NUMBER,
                                P_PERIOD_NAME IN VARCHAR2) RETURN DATE IS
      L_END_DATE        DATE;
      L_PERIOD_SET_NAME VARCHAR(500);
   BEGIN
      SELECT MAX(LED.PERIOD_SET_NAME)
        INTO L_PERIOD_SET_NAME
        FROM HR_OPERATING_UNITS HOU,
             GL_LEDGERS         LED
       WHERE HOU.SET_OF_BOOKS_ID = LED.LEDGER_ID
         AND HOU.ORGANIZATION_ID = P_ORG_ID;

      SELECT GP.END_DATE
        INTO L_END_DATE
        FROM GL_PERIODS GP
       WHERE GP.PERIOD_NAME = P_PERIOD_NAME
         AND GP.ADJUSTMENT_PERIOD_FLAG = 'N'
         AND GP.PERIOD_SET_NAME = L_PERIOD_SET_NAME;

      RETURN L_END_DATE;
   END GET_PERIOD_END_DATE;

   PROCEDURE SUM_GL_INTERFACE_TEMP(RETCODE         OUT NUMBER,
                                   ERRBUF          OUT VARCHAR2,
                                   P_ORG_ID        IN NUMBER,
                                   P_PERIOD_NAME   IN VARCHAR2,
                                   P_CURRENCY_CODE IN VARCHAR2,
                                   P_SOURCE        IN VARCHAR2) AS
      CURSOR CUR_DATA IS
         SELECT STATUS,
                LEDGER_ID,
                MAX(ACCOUNTING_DATE) ACCOUNTING_DATE,
                CURRENCY_CODE,
                MAX(DATE_CREATED) DATE_CREATED,
                MAX(CREATED_BY) CREATED_BY,
                MAX(ACTUAL_FLAG) ACTUAL_FLAG,
                USER_JE_CATEGORY_NAME,
                USER_JE_SOURCE_NAME,
                DECODE(GET_BASE_CURRENCY_CODE(P_ORG_ID),
                       CURRENCY_CODE,
                       NULL,
                       GET_PERIOD_END_DATE(P_ORG_ID, P_PERIOD_NAME)) CURRENCY_CONVERSION_DATE,
                MAX(ENCUMBRANCE_TYPE_ID) ENCUMBRANCE_TYPE_ID,
                MAX(BUDGET_VERSION_ID) BUDGET_VERSION_ID,
                USER_CURRENCY_CONVERSION_TYPE,
                CURRENCY_CONVERSION_RATE,
                MAX(AVERAGE_JOURNAL_FLAG) AVERAGE_JOURNAL_FLAG,
                MAX(ORIGINATING_BAL_SEG_VALUE) ORIGINATING_BAL_SEG_VALUE,
                MAX(SEGMENT1) SEGMENT1,
                MAX(SEGMENT2) SEGMENT2,
                MAX(SEGMENT3) SEGMENT3,
                MAX(SEGMENT4) SEGMENT4,
                MAX(SEGMENT5) SEGMENT5,
                MAX(SEGMENT6) SEGMENT6,
                MAX(SEGMENT7) SEGMENT7,
                MAX(SEGMENT8) SEGMENT8,
                MAX(SEGMENT9) SEGMENT9,
                MAX(SEGMENT10) SEGMENT10,
                MAX(SEGMENT11) SEGMENT11,
                MAX(SEGMENT12) SEGMENT12,
                MAX(SEGMENT13) SEGMENT13,
                MAX(SEGMENT14) SEGMENT14,
                MAX(SEGMENT15) SEGMENT15,
                MAX(SEGMENT16) SEGMENT16,
                MAX(SEGMENT17) SEGMENT17,
                MAX(SEGMENT18) SEGMENT18,
                MAX(SEGMENT19) SEGMENT19,
                MAX(SEGMENT20) SEGMENT20,
                MAX(SEGMENT21) SEGMENT21,
                MAX(SEGMENT22) SEGMENT22,
                MAX(SEGMENT23) SEGMENT23,
                MAX(SEGMENT24) SEGMENT24,
                MAX(SEGMENT25) SEGMENT25,
                MAX(SEGMENT26) SEGMENT26,
                MAX(SEGMENT27) SEGMENT27,
                MAX(SEGMENT28) SEGMENT28,
                MAX(SEGMENT29) SEGMENT29,
                MAX(SEGMENT30) SEGMENT30,
                SUM(NVL(ENTERED_DR, 0)) ENTERED_DR,
                SUM(NVL(ENTERED_CR, 0)) ENTERED_CR,
                SUM(NVL(ACCOUNTED_DR, 0)) ACCOUNTED_DR,
                SUM(NVL(ACCOUNTED_CR, 0)) ACCOUNTED_CR,
                MAX(TRANSACTION_DATE) TRANSACTION_DATE,
                REFERENCE1,
                REFERENCE2,
                MAX(REFERENCE3) REFERENCE3,
                REFERENCE4,
                NULL REFERENCE5,
                NULL REFERENCE6,
                NULL REFERENCE7,
                NULL REFERENCE8,
                NULL REFERENCE9,
                '退货成本结转' REFERENCE10,
                NULL REFERENCE11,
                NULL REFERENCE12,
                NULL REFERENCE13,
                NULL REFERENCE14,
                NULL REFERENCE15,
                NULL REFERENCE16,
                NULL REFERENCE17,
                NULL REFERENCE18,
                NULL REFERENCE19,
                NULL REFERENCE20,
                NULL REFERENCE21,
                NULL REFERENCE22,
                NULL REFERENCE23,
                NULL REFERENCE24,
                NULL REFERENCE25,
                NULL REFERENCE26,
                NULL REFERENCE27,
                NULL REFERENCE28,
                NULL REFERENCE29,
                NULL REFERENCE30,
                JE_BATCH_ID,
                PERIOD_NAME,
                JE_HEADER_ID,
                NULL JE_LINE_NUM,
                CHART_OF_ACCOUNTS_ID,
                MAX(FUNCTIONAL_CURRENCY_CODE) FUNCTIONAL_CURRENCY_CODE,
                CODE_COMBINATION_ID,
                MAX(DATE_CREATED_IN_GL) DATE_CREATED_IN_GL,
                MAX(WARNING_CODE),
                MAX(STATUS_DESCRIPTION),
                MAX(STAT_AMOUNT),
                GROUP_ID,
                REQUEST_ID,
                MAX(SUBLEDGER_DOC_SEQUENCE_ID),
                MAX(SUBLEDGER_DOC_SEQUENCE_VALUE),
                NULL ATTRIBUTE1,
                NULL ATTRIBUTE2,
                NULL GL_SL_LINK_ID,
                NULL GL_SL_LINK_TABLE,
                NULL ATTRIBUTE3,
                NULL ATTRIBUTE4,
                NULL ATTRIBUTE5,
                NULL ATTRIBUTE6,
                NULL ATTRIBUTE7,
                NULL ATTRIBUTE8,
                NULL ATTRIBUTE9,
                NULL ATTRIBUTE10,
                NULL ATTRIBUTE11,
                NULL ATTRIBUTE12,
                NULL ATTRIBUTE13,
                NULL ATTRIBUTE14,
                NULL ATTRIBUTE15,
                NULL ATTRIBUTE16,
                NULL ATTRIBUTE17,
                NULL ATTRIBUTE18,
                NULL ATTRIBUTE19,
                NULL ATTRIBUTE20,
                NULL CONTEXT,
                NULL CONTEXT2,
                MAX(INVOICE_DATE),
                MAX(TAX_CODE),
                MAX(INVOICE_IDENTIFIER),
                MAX(INVOICE_AMOUNT),
                CONTEXT3,
                MAX(USSGL_TRANSACTION_CODE),
                MAX(DESCR_FLEX_ERROR_MESSAGE),
                MAX(JGZZ_RECON_REF),
                MAX(REFERENCE_DATE),
                SET_OF_BOOKS_ID,
                MAX(BALANCING_SEGMENT_VALUE),
                MAX(MANAGEMENT_SEGMENT_VALUE),
                MAX(FUNDS_RESERVED_FLAG),
                MAX(CODE_COMBINATION_ID_INTERIM)
           FROM GL_INTERFACE_TEMP
          WHERE 1 = 1
            AND GROUP_ID = V_GROUP_ID
            AND LEDGER_ID = (SELECT NVL(T.SET_OF_BOOKS_ID, LEDGER_ID)
                               FROM HR_OPERATING_UNITS T
                              WHERE T.ORGANIZATION_ID = NVL(P_ORG_ID, -1))
            AND PERIOD_NAME = NVL(P_PERIOD_NAME, PERIOD_NAME)
            AND CURRENCY_CODE = NVL(P_CURRENCY_CODE, CURRENCY_CODE)
            AND USER_JE_SOURCE_NAME = P_SOURCE
          GROUP BY STATUS,
                   LEDGER_ID,
                   CURRENCY_CODE,
                   USER_JE_CATEGORY_NAME,
                   USER_JE_SOURCE_NAME,
                   USER_CURRENCY_CONVERSION_TYPE,
                   CURRENCY_CONVERSION_RATE,
                   REFERENCE1,
                   REFERENCE2,
                   REFERENCE4,
                   REFERENCE24,
                   PERIOD_NAME,
                   JE_HEADER_ID,
                   CHART_OF_ACCOUNTS_ID,
                   CODE_COMBINATION_ID,
                   GROUP_ID,
                   REQUEST_ID,
                   CONTEXT3,
                   SET_OF_BOOKS_ID,
                   JE_BATCH_ID;

      TYPE TBL_DATA IS TABLE OF GL_INTERFACE%ROWTYPE INDEX BY PLS_INTEGER;
      T_DATA TBL_DATA;
   BEGIN
      --初始化处理方法返回状态
      RETCODE := 0;
      ERRBUF  := NULL;

      --打开游标，获取游标数据到变量中
      OPEN CUR_DATA;
      FETCH CUR_DATA BULK COLLECT
         INTO T_DATA;

      --对数据进行处理
      FOR IDX IN 1 .. T_DATA.COUNT
      LOOP
         INSERT INTO GL_INTERFACE
         VALUES T_DATA
            (IDX);
      END LOOP;

      --关闭游标
      CLOSE CUR_DATA;
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := 3;
         ERRBUF  := '汇总gl_interface_temp明细数据插入gl_interface失败！GROUP_ID=' || V_GROUP_ID;
   END SUM_GL_INTERFACE_TEMP;
   --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 START
	 /*===============================================================
    Program Name:   IMPORT_MIDGRP_GL_INTERFACE
    Author      :   vinsion
    Created     :   2024-09-13
    Purpose     :  中台杂项数据导入总账接口表
    Parameters  :

    Return     :   返回值说明
    Description:

    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   --------------------
    V1.0      2024-09-13    vinsion        Creation
  ===============================================================*/
   PROCEDURE IMPORT_MIDGRP_GL_INTERFACE(RETCODE                 OUT NUMBER,
                                        ERRBUF                  OUT VARCHAR2,
                                        P_ORG_ID                IN NUMBER,
                                        P_PERIOD_NAME           IN VARCHAR2,
                                        P_USER_JE_CATEGORY_NAME IN VARCHAR2,
                                        P_CURRENCY_CODE         IN VARCHAR2,
                                        P_SOURCE                IN VARCHAR2) AS
      CURSOR CUR_DATA IS
         SELECT --INTERFACE_ID,
                ORG_ID,
                STATUS,
                CURRENCY_CODE,
                ACTUAL_FLAG,
                USER_JE_CATEGORY_NAME,
                USER_JE_SOURCE_NAME,
                USER_CURRENCY_CONVERSION,
                CURRENCY_CONVERSION_RATE,
                REFERENCE1,
                REFERENCE2,
                REFERENCE4,
                REFERENCE10,
                SET_OF_BOOKS_ID,
                LAST_DAY(ACCOUNTING_DATE) ACCOUNTING_DATE,
                PERIOD_NAME,
                CHART_OF_ACCOUNTS_ID,
                CENTER_CODE,
                USE_SCENE,
                --SUM(TRANSACTION_QUANTITY) TRANSACTION_QUANTITY,
                --SALES_PRICE,
								SUM(TRANSACTION_QUANTITY * SALES_PRICE) TRANSACTION_AMOUNT,
                ORGANIZATION_ID
           FROM CUX_MIDGRP_GL_INTERFACE MG
          WHERE 1 = 1
            AND NVL(MG.PROCESS_STATUS, 'NEW') <> 'COMPLETED'
            AND MG.ORG_ID = NVL(P_ORG_ID, MG.ORG_ID)
            AND MG.PERIOD_NAME = P_PERIOD_NAME
            AND MG.USER_JE_CATEGORY_NAME = P_USER_JE_CATEGORY_NAME
            AND MG.CURRENCY_CODE = P_CURRENCY_CODE
            AND MG.USER_JE_SOURCE_NAME = P_SOURCE
					GROUP BY ORG_ID,
										STATUS,
										CURRENCY_CODE,
										ACTUAL_FLAG,
										USER_JE_CATEGORY_NAME,
										USER_JE_SOURCE_NAME,
										USER_CURRENCY_CONVERSION,
										CURRENCY_CONVERSION_RATE,
										REFERENCE1,
										REFERENCE2,
										REFERENCE4,
										REFERENCE10,
										SET_OF_BOOKS_ID,
										LAST_DAY(ACCOUNTING_DATE),
										PERIOD_NAME,
										CHART_OF_ACCOUNTS_ID,
										CENTER_CODE,
										USE_SCENE,
										--SALES_PRICE,
										ORGANIZATION_ID;
      L_GL_INTERFACE         GL_INTERFACE%ROWTYPE;
      L_GL_INTERFACE_CONTROL GL_INTERFACE_CONTROL%ROWTYPE;
      V_INT_STATUS           VARCHAR2(50);
      V_INT_MES              VARCHAR2(1000);
      V_INT_CODE             VARCHAR2(50);
      V_ERP_CURRENCY_CODE    VARCHAR2(50);
      V_SEP                  VARCHAR2(100);
      V_OU_CODE              VARCHAR2(100);
      V_OU_ID                NUMBER;
      V_COUNT                NUMBER;
      CHECK_ERROR EXCEPTION;
      L_FEE_ATTRIBUTE       VARCHAR2(100);
      L_LEDGER_ACCOUNT      VARCHAR2(100);
			L_LEDGER_ACCOUNT1     VARCHAR2(100);
      L_TAX_RATE            NUMBER;
      L_TAX_AMOUNT          NUMBER;
      L_DETAIL_ACCOUNT      VARCHAR2(100);
      L_DEBIT_ACCOUNT       VARCHAR2(240);
      L_CREDIT_ACCOUNT      VARCHAR2(240);
      V_CODE_COMBINATION_ID NUMBER;
      L_CURRENCY_RATE       NUMBER;
   BEGIN
      --验证接口表数据过程
      RETCODE := 0;
      LOG('开始执行中台数据导入总账接口表');
      FOR REC_DATA IN CUR_DATA
      LOOP
         LOG('**********导入单据【' || REC_DATA.REFERENCE10 || '】开始**********');
         BEGIN
            SELECT HOU.SHORT_CODE,
                   HOU.ORGANIZATION_ID,
                   HOU.SET_OF_BOOKS_ID
              INTO V_OU_CODE,
                   V_OU_ID,
                   V_SOB_ID
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.ORGANIZATION_ID = REC_DATA.ORG_ID;

         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               V_INT_STATUS := 'ERROR';
               V_INT_MES    := 'OU验证失败';
               V_INT_CODE   := '3002';
               RAISE CHECK_ERROR;
         END;
         --验证总账日期是否打开
         V_SEP   := '总帐日期不在开启的会计周期内';
         V_COUNT := 0;
         SELECT COUNT(1)
           INTO V_COUNT
           FROM APPS.GL_PERIOD_STATUSES GLPS
          WHERE GLPS.APPLICATION_ID = 101
            AND GLPS.SET_OF_BOOKS_ID = V_SOB_ID
            AND TRUNC(REC_DATA.ACCOUNTING_DATE) BETWEEN GLPS.START_DATE AND GLPS.END_DATE
            AND GLPS.CLOSING_STATUS = 'O'
            AND NVL(GLPS.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N';
         IF V_COUNT = 0 THEN
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := '总帐日期不在开启的会计周期内';
            V_INT_CODE   := '3003';
            RAISE CHECK_ERROR;
         END IF;

         --验证币种在ERP是否存在
         V_SEP   := '币种不存在ERP';
         V_COUNT := 0;
         SELECT COUNT(1)
           INTO V_COUNT
           FROM FND_CURRENCIES_VL
          WHERE NVL(START_DATE_ACTIVE, SYSDATE) <= SYSDATE
            AND SYSDATE <= NVL(END_DATE_ACTIVE, SYSDATE)
            AND CURRENCY_CODE = REC_DATA.CURRENCY_CODE;
         IF V_COUNT = 0 THEN
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := '币种不存在于ERP';
            V_INT_CODE   := '3005';
            RAISE CHECK_ERROR;
         END IF;

         IF REC_DATA.CURRENCY_CODE <> 'CNY' THEN
           BEGIN
             SELECT T.conversion_rate
                INTO L_CURRENCY_RATE
                FROM APPS.GL_DAILY_RATES_V T
               WHERE T.USER_CONVERSION_TYPE ='Corporate'
                 AND T.from_currency = REC_DATA.CURRENCY_CODE--'CNY'--modifide by xxr 20250404
                 AND T.to_currency = 'CNY'--REC_DATA.CURRENCY_CODE
                 AND T.CONVERSION_DATE = REC_DATA.ACCOUNTING_DATE;
           EXCEPTION
             WHEN OTHERS THEN
               L_CURRENCY_RATE := 1;
           END;
         ELSE
           L_CURRENCY_RATE := 1;
         END IF;
         --验证科目组合
         V_SEP := '验证科目组合失败';
         --获取费用属性
         BEGIN
            SELECT FFV.ATTRIBUTE3
              INTO L_FEE_ATTRIBUTE
              FROM APPS.FND_FLEX_VALUES_VL  FFV,
                   APPS.FND_FLEX_VALUE_SETS FVS
             WHERE FFV.FLEX_VALUE_SET_ID = FVS.FLEX_VALUE_SET_ID
               AND FVS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_DIV'
               AND SYSDATE BETWEEN NVL(FFV.START_DATE_ACTIVE, SYSDATE) AND
                   NVL(FFV.END_DATE_ACTIVE, SYSDATE)
               AND FFV.FLEX_VALUE = REC_DATA.CENTER_CODE;
         EXCEPTION
            WHEN OTHERS THEN
               L_FEE_ATTRIBUTE := NULL;
         END;
         LOG('成本中心：' || REC_DATA.CENTER_CODE || ',费用属性：' || L_FEE_ATTRIBUTE ||',领用场景：' || REC_DATA.USE_SCENE);

         --获取会计科目段
         BEGIN
            SELECT FLV.ATTRIBUTE4, --FLV.LOOKUP_CODE,
                   TO_NUMBER(FLV.ATTRIBUTE1) / 100,
                   FLV.ATTRIBUTE2,
                   FLV.ATTRIBUTE5
              INTO L_LEDGER_ACCOUNT,
                   L_TAX_RATE,
                   L_DETAIL_ACCOUNT,
                   L_LEDGER_ACCOUNT1 --借方会计科目、税率、明细科目、贷方会计科目
              FROM FND_LOOKUP_VALUES FLV
             WHERE FLV.LOOKUP_TYPE = 'CUX_ITEM_RECEIVED_ACCOUNT'
               AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                   NVL(FLV.END_DATE_ACTIVE, SYSDATE)
               AND FLV.LANGUAGE = 'ZHS'
               AND NVL(FLV.TAG, NVL(L_FEE_ATTRIBUTE, '999')) = NVL(L_FEE_ATTRIBUTE, '999')
               --AND FLV.DESCRIPTION LIKE '%' || REC_DATA.USE_SCENE || '%';
               AND FLV.DESCRIPTION = REC_DATA.USE_SCENE;
              IF L_DETAIL_ACCOUNT IS NULL THEN
               LOG('未配置明细科目');
               RAISE CHECK_ERROR;
             END IF;
         EXCEPTION
            WHEN OTHERS THEN
               V_INT_STATUS := 'ERROR';
               V_INT_MES    := '获取科目段异常，请检查块码【CUX_ITEM_RECEIVED_ACCOUNT】配置！';
               V_INT_CODE   := '3004';
               RAISE CHECK_ERROR;
         END;

         --接口表字段赋值
         L_GL_INTERFACE.GROUP_ID                      := V_GROUP_ID;
         L_GL_INTERFACE.STATUS                        := 'NEW';
         L_GL_INTERFACE.CURRENCY_CODE                 := REC_DATA.CURRENCY_CODE;
         L_GL_INTERFACE.ACTUAL_FLAG                   := REC_DATA.ACTUAL_FLAG;
         L_GL_INTERFACE.USER_JE_CATEGORY_NAME         := REC_DATA.USER_JE_CATEGORY_NAME;
         L_GL_INTERFACE.USER_JE_SOURCE_NAME           := REC_DATA.USER_JE_SOURCE_NAME;
         L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := REC_DATA.USER_CURRENCY_CONVERSION;
         L_GL_INTERFACE.CURRENCY_CONVERSION_DATE      := REC_DATA.ACCOUNTING_DATE;
         L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := L_CURRENCY_RATE;--REC_DATA.CURRENCY_CONVERSION_RATE;
         L_GL_INTERFACE.REFERENCE1                    := REC_DATA.REFERENCE1;
         L_GL_INTERFACE.REFERENCE2                    := REC_DATA.REFERENCE2;
         L_GL_INTERFACE.REFERENCE4                    := REC_DATA.REFERENCE4;
         L_GL_INTERFACE.REFERENCE10                   := REC_DATA.REFERENCE10;
         L_GL_INTERFACE.ACCOUNTING_DATE               := REC_DATA.ACCOUNTING_DATE;
         L_GL_INTERFACE.PERIOD_NAME                   := REC_DATA.PERIOD_NAME;
         L_GL_INTERFACE.CHART_OF_ACCOUNTS_ID          := REC_DATA.CHART_OF_ACCOUNTS_ID;
         L_GL_INTERFACE.SET_OF_BOOKS_ID               := V_SOB_ID;
         L_GL_INTERFACE.LEDGER_ID                     := V_SOB_ID;
         L_GL_INTERFACE.DATE_CREATED                  := SYSDATE;
         L_GL_INTERFACE.CREATED_BY                    := FND_GLOBAL.USER_ID;
         L_GL_INTERFACE.CONTEXT3                      := L_LEDGER_ACCOUNT;

         --税额计算：经销价*数量/(1 + 税率) * 税率
         L_TAX_AMOUNT := ROUND(REC_DATA.TRANSACTION_AMOUNT /--(REC_DATA.TRANSACTION_QUANTITY * REC_DATA.SALES_PRICE) /
                               (1 + L_TAX_RATE) * L_TAX_RATE,
                               2);
         -----------------------借项----------------------
         L_GL_INTERFACE.ENTERED_DR   := L_TAX_AMOUNT; --原币借项金额
         L_GL_INTERFACE.ACCOUNTED_DR := ROUND(L_TAX_AMOUNT * L_CURRENCY_RATE, 2); --本位币借项金额
         L_GL_INTERFACE.ENTERED_CR   := 0; --原币贷项金额
         L_GL_INTERFACE.ACCOUNTED_CR := 0; --本位币贷项金额
         --借方科目组合
         L_DEBIT_ACCOUNT := V_OU_CODE || '.' || REC_DATA.CENTER_CODE || '.' || L_LEDGER_ACCOUNT ||
                            '.0.0.0.0';

         --判断帐户是否存在,帐户不存在，则系统自动生成
         --验证科目组合，如果不存在，则建立
         IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                          APPL_SHORT_NAME  => 'SQLGL',
                                          KEY_FLEX_CODE    => 'GL#',
                                          STRUCTURE_NUMBER => REC_DATA.CHART_OF_ACCOUNTS_ID,
                                          CONCAT_SEGMENTS  => L_DEBIT_ACCOUNT) THEN
            --获取validate_segs处理过的科目组合的ID
            L_GL_INTERFACE.CODE_COMBINATION_ID := FND_FLEX_KEYVAL.COMBINATION_ID();
         ELSE
            -- x_errmsg := fnd_flex_keyval.error_message();
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := '生成借方帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE();
            V_INT_CODE   := '3004';
            RAISE CHECK_ERROR;
         END IF;
         LOG('插入借方数据到接口表');
         INSERT INTO GL_INTERFACE
         VALUES L_GL_INTERFACE;

         ------------------------贷项--------------------
         L_GL_INTERFACE.CODE_COMBINATION_ID := NULL;
         L_GL_INTERFACE.ENTERED_DR          := 0; --原币借项金额
         L_GL_INTERFACE.ACCOUNTED_DR        := 0; --本位币借项金额
         L_GL_INTERFACE.ENTERED_CR          := L_TAX_AMOUNT; --原币贷项金额
         L_GL_INTERFACE.ACCOUNTED_CR        := ROUND(L_TAX_AMOUNT * L_CURRENCY_RATE, 6); --本位币贷项金额
         --贷方七个段
         L_CREDIT_ACCOUNT := V_OU_CODE || '.0.' || L_LEDGER_ACCOUNT1 || '.' || L_DETAIL_ACCOUNT || '.0.0.0';
         --判断帐户是否存在,帐户不存在，则系统自动生成
         --验证科目组合，如果不存在，则建立
         IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                          APPL_SHORT_NAME  => 'SQLGL',
                                          KEY_FLEX_CODE    => 'GL#',
                                          STRUCTURE_NUMBER => REC_DATA.CHART_OF_ACCOUNTS_ID,
                                          CONCAT_SEGMENTS  => L_CREDIT_ACCOUNT) THEN
            --获取validate_segs处理过的科目组合的ID
            L_GL_INTERFACE.CODE_COMBINATION_ID := FND_FLEX_KEYVAL.COMBINATION_ID();
         ELSE
            -- x_errmsg := fnd_flex_keyval.error_message();
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := '生成贷方帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE();
            V_INT_CODE   := '3004';
            RAISE CHECK_ERROR;
         END IF;
         INSERT INTO GL_INTERFACE
         VALUES L_GL_INTERFACE;

         V_CROWCOUNT := V_CROWCOUNT + 1;
         LOG('**********导入单据【' || REC_DATA.REFERENCE10 || '】结束**********');
      END LOOP;
      V_SEP := '获取来源失败';
      SELECT MAX(JES.JE_SOURCE_NAME)
        INTO L_GL_INTERFACE_CONTROL.JE_SOURCE_NAME
        FROM GL_JE_SOURCES_VL JES
       WHERE JES.USER_JE_SOURCE_NAME = P_SOURCE; --来源

      V_SEP := '插入到GL_INTERFACE接口表失败';
      --插入数据:gl_interface_control
      IF V_CROWCOUNT >= 1 --如果有数据插入到GL_INTERFACE接口表
       THEN
         INSERT INTO GL_INTERFACE_CONTROL
            (JE_SOURCE_NAME,
             GROUP_ID,
             INTERFACE_RUN_ID,
             SET_OF_BOOKS_ID,
             STATUS)
         VALUES
            (L_GL_INTERFACE_CONTROL.JE_SOURCE_NAME,
             V_GROUP_ID,
             V_INTERFACE_RUN_ID,
             V_SOB_ID,
             'S');
      END IF;
      COMMIT;
      --更新erp接口表处理状态
      UPDATE_CUX_INTERFACE_STATUS('导入成功',
                                  '4004',
                                  'COMPLETED',
                                  P_ORG_ID,
                                  P_PERIOD_NAME,
                                  P_USER_JE_CATEGORY_NAME,
                                  P_CURRENCY_CODE,
                                  NULL,
                                  P_SOURCE);
      COMMIT;
      LOG('结束执行中台数据导入总账接口表');
   EXCEPTION
      WHEN CHECK_ERROR THEN
         V_CROWCOUNT := 0;
         ROLLBACK;
         RETCODE := 3;
         ERRBUF  := V_INT_MES;
         LOG(ERRBUF);
         --更新接口表处理状态
         UPDATE_CUX_INTERFACE_STATUS(V_INT_MES,
                                     V_INT_CODE,
                                     V_INT_STATUS,
                                     P_ORG_ID,
                                     P_PERIOD_NAME,
                                     P_USER_JE_CATEGORY_NAME,
                                     P_CURRENCY_CODE,
                                     NULL,
                                     P_SOURCE);
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
      WHEN OTHERS THEN
         ROLLBACK;
         V_CROWCOUNT  := 0;
         RETCODE      := 2;
         ERRBUF       := '导入erp接口表错误:' || V_SEP;
         V_INT_STATUS := 'ERROR';
         V_INT_MES    := '导入erp接口表错误:' || V_SEP || '-SQLERRM:' || SQLERRM;
         V_INT_CODE   := '3007';
         LOG('导入erp接口表错误,错误在:' || V_SEP || '<br/>' || SQLERRM);
         UPDATE_CUX_INTERFACE_STATUS(V_INT_MES,
                                     V_INT_CODE,
                                     V_INT_STATUS,
                                     P_ORG_ID,
                                     P_PERIOD_NAME,
                                     P_USER_JE_CATEGORY_NAME,
                                     P_CURRENCY_CODE,
                                     NULL,
                                     P_SOURCE);
   END;

   --导入EMS日记账到ERP接口表
   PROCEDURE IMPORT_TO_GL_INTERFACE(RETCODE OUT NUMBER,
                                    ERRBUF  OUT VARCHAR2
                                    -- ,p_ems_gl_num in varchar2
                                   ,
                                    P_ORG_ID                IN NUMBER,
                                    P_PERIOD_NAME           IN VARCHAR2,
                                    P_USER_JE_CATEGORY_NAME IN VARCHAR2,
                                    P_CURRENCY_CODE         IN VARCHAR2,
                                    P_IMP_ERP_BY            IN VARCHAR2,
                                    P_SOURCE                IN VARCHAR2) AS
      CURSOR CUX_EMS_GL_IMPORT_INTERFACE IS
         SELECT F.EMS_GL_NUM --发票编号
               ,
                F.EMS_GL_ID,
                F.EMS_GL_L_ID --ems发票行ID
               ,
                F.CURRENCY_CODE --币种
               ,
                F.USER_JE_CATEGORY_NAME,
                F.PERIOD_NAME,
                F.SEGMENT1,
                F.SEGMENT2,
                F.SEGMENT3,
                F.SEGMENT4,
                F.SEGMENT5,
                F.SEGMENT6,
                F.SEGMENT7,
                F.SEGMENT1 || '.' || F.SEGMENT2 || '.' || F.SEGMENT3 || '.' || F.SEGMENT4 || '.' ||
                F.SEGMENT5 || '.' || F.SEGMENT6 || '.' || F.SEGMENT7 ACCOUNT_SEGMENT --科目组合
               ,
                F.ACCOUNTING_DATE --发票日期
               ,
                F.INTERFACE_ID --接口表ID
               ,
                F.ENTERED_DR,
                F.ENTERED_CR,
                F.REFERENCE1 --DR OR CR
               ,
                F.ACCOUNTED_DR,
                F.ACCOUNTED_CR,
                F.OU_ID,
                F.USER_JE_SOURCE_NAME --来源
               ,
                F.SEGMENT29 --头说明
               ,
                F.SEGMENT30 --行说明
               ,
                F.SEGMENT27 --ADD BY NIECHUNJIE 20161111
               ,
                F.SEGMENT28 --ADD BY NIECHUNJIE 20161111
               ,
                F.PROXY_USER --ADD BY NIECHUNJIE 20161111
               ,
                F.CURRENCY_CONVERSION_DATE --ADD BY NIECHUNJIE 20161116
               ,
                F.CURRENCY_CONVERSION_RATE --ADD BY NIECHUNJIE 20161116
               ,
                F.USER_CURRENCY_CONVERSION_TYPE --ADD BY NIECHUNJIE 20161116
               ,
                F.ATTRIBUTE1
           FROM CUX_EMS_GL_IMPORT_INTERFACE F
          WHERE 1 = 1
               --AND f.ems_gl_num = nvl(p_ems_gl_num,f.ems_gl_num)
            AND (P_IMP_ERP_BY IS NULL OR F.IMP_ERP_BY = P_IMP_ERP_BY) /*F.IMP_ERP_BY = NVL(P_IMP_ERP_BY, F.IMP_ERP_BY)*/ --mod by is_chenmanqiong 20191223 tb WT-11121
            AND F.USER_JE_SOURCE_NAME = P_SOURCE
            AND F.PERIOD_NAME = P_PERIOD_NAME
            AND F.CURRENCY_CODE = P_CURRENCY_CODE
            AND F.USER_JE_CATEGORY_NAME = P_USER_JE_CATEGORY_NAME
            AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(F.OU_ID, F.PROXY_USER) = NVL(P_ORG_ID, -1) --modify by niechunjie 20161111 原程序： f.ou_id = nvl(p_org_id  ,-1)
            AND F.INT_STATUS IN ('UNPROCESS', 'FAILED', 'ERROR')
          ORDER BY F.REFERENCE1,
                   F.EMS_GL_NUM; --0为未处理的数据

      TYPE L_SEGMENG_TAB IS TABLE OF VARCHAR2(250) INDEX BY BINARY_INTEGER;
      L_SEGMENG L_SEGMENG_TAB;

      CHECK_ERROR EXCEPTION;
      L_GL_INTERFACE         GL_INTERFACE%ROWTYPE;
      L_GL_INTERFACE_CONTROL GL_INTERFACE_CONTROL%ROWTYPE;
      V_INT_STATUS           VARCHAR2(50);
      V_INT_MES              VARCHAR2(1000);
      V_INT_CODE             VARCHAR2(50);
      V_ERP_CURRENCY_CODE    VARCHAR2(50);
      V_SEP                  VARCHAR2(100);
      L_INTERFACE_ID         NUMBER;
      L_INTERFACE_ID1        NUMBER;
      L_PERIOD_NAME          VARCHAR2(10);
      L_PERIOD_NET_CR        NUMBER;
      L_PERIOD               NUMBER := 0;
      L_SUM_ENTERED_DR       NUMBER := 0;
      L_SUM_ACCOUNTED_DR     NUMBER := 0;

      ---验证程序使用的
      V_COUNT                NUMBER;
      V_OU_ID                NUMBER;
      V_CHART_OF_ACCOUNTS_ID NUMBER;
      V_CODE_COMBINATION_ID  NUMBER;
      V_ACCOUNT_TYPE         VARCHAR2(2);

   BEGIN
      BEGIN

         --验证接口表数据过程
         RETCODE := 0;
         ERRBUF  := '<br/>---------------------------<br/>发票编号：' || NULL ||
                    '<br/>接口表数据验证过程开始...<BR/>';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);

         FOR CCC IN CUX_EMS_GL_IMPORT_INTERFACE
         LOOP

            --验证OU
            V_SEP := 'OU验证失败';
            BEGIN
               SELECT HOU.ORGANIZATION_ID,
                      HOU.SET_OF_BOOKS_ID
                 INTO V_OU_ID,
                      V_SOB_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.ORGANIZATION_ID =
                      CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(NVL(CCC.OU_ID, -1), CCC.PROXY_USER); --modify by niechunjie 20161111 原程序： hou.organization_id = ccc.ou_id

            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_INT_STATUS := 'FAILED';
                  V_INT_MES    := 'OU验证失败';
                  V_INT_CODE   := '3002';
                  RETCODE      := 3;
                  ERRBUF       := 'OU验证失败';
                  RAISE CHECK_ERROR;
            END;
            --验证总账日期是否打开
            V_SEP := '总帐日期不在开启的会计周期内';
            BEGIN
               V_COUNT := 0;
               SELECT 1
                 INTO V_COUNT
                 FROM APPS.GL_PERIOD_STATUSES GLPS
                WHERE GLPS.APPLICATION_ID = 101
                  AND GLPS.SET_OF_BOOKS_ID = V_SOB_ID
                  AND TRUNC(CCC.ACCOUNTING_DATE) BETWEEN GLPS.START_DATE AND GLPS.END_DATE
                  AND GLPS.CLOSING_STATUS = 'O'
                  AND NVL(GLPS.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N';
               IF V_COUNT = 0 THEN
                  V_INT_STATUS := 'FAILED';
                  V_INT_MES    := '总帐日期不在开启的会计周期内';
                  V_INT_CODE   := '3003';
                  RETCODE      := 3;
                  ERRBUF       := '总帐日期不在开启的会计周期内';
                  RAISE CHECK_ERROR;
               END IF;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_INT_STATUS := 'FAILED';
                  V_INT_MES    := '总帐日期不在开启的会计周期内';
                  V_INT_CODE   := '';
                  RETCODE      := 3;
                  ERRBUF       := '总帐日期不在开启的会计周期内';
                  RAISE CHECK_ERROR;
            END;
            --验证科目组合
            V_SEP := '验证科目组合失败';
            BEGIN
               SELECT SOB.CHART_OF_ACCOUNTS_ID
                 INTO V_CHART_OF_ACCOUNTS_ID
                 FROM GL_SETS_OF_BOOKS SOB
                WHERE SOB.SET_OF_BOOKS_ID = V_SOB_ID;

               --判断帐户是否存在,帐户不存在，则系统自动生成
               --验证科目组合，如果不存在，则建立
               IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                                APPL_SHORT_NAME  => 'SQLGL',
                                                KEY_FLEX_CODE    => 'GL#',
                                                STRUCTURE_NUMBER => V_CHART_OF_ACCOUNTS_ID,
                                                CONCAT_SEGMENTS  => CCC.SEGMENT1 || '.' ||
                                                                    CCC.SEGMENT2 || '.' ||
                                                                    CCC.SEGMENT3 || '.' ||
                                                                    CCC.SEGMENT4 || '.' ||
                                                                    CCC.SEGMENT5 || '.' ||
                                                                    CCC.SEGMENT6 || '.' ||
                                                                    CCC.SEGMENT7) THEN
                  --获取validate_segs处理过的科目组合的ID
                  V_CODE_COMBINATION_ID := FND_FLEX_KEYVAL.COMBINATION_ID();
               ELSE
                  -- x_errmsg := fnd_flex_keyval.error_message();
                  V_INT_STATUS := 'FAILED';
                  V_INT_MES    := '生成帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE();
                  V_INT_CODE   := '3004';
                  RETCODE      := 3;
                  ERRBUF       := '生成帐户组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE();
                  RAISE CHECK_ERROR;
               END IF;

               /* v_code_combination_id := fnd_flex_ext.get_ccid(application_short_name => 'SQLGL'
                                                             ,key_flex_code          => 'GL#'
                                                             ,structure_number       => v_chart_of_accounts_id
                                                             ,validation_date        => null
                                                             ,concatenated_segments  => ccc.segment1 || '.' ||
                                                                                        ccc.segment2 || '.' ||
                                                                                        ccc.segment3 || '.' ||
                                                                                        ccc.segment4 || '.' ||
                                                                                        ccc.segment5 || '.' ||
                                                                                        ccc.segment6 || '.' ||
                                                                                        ccc.segment7);

               if v_code_combination_id = 0
               then
                 --返回异常
                 v_int_status := 'FAILED';
                 v_int_mes    := '生成帐户组合错误';
                 v_int_code   := '3004';
                 retcode      := 3;
                 errbuf       := '生成帐户组合错误';
                 raise check_error;
               end if;*/
            END;
            --验证EMS币种在ERP是否存在
            V_SEP := 'EMS币种不存在ERP';
            BEGIN
               V_COUNT := 0;
               SELECT 1
                 INTO V_COUNT
                 FROM FND_CURRENCIES_VL
                WHERE NVL(START_DATE_ACTIVE, SYSDATE) <= SYSDATE
                  AND SYSDATE <= NVL(END_DATE_ACTIVE, SYSDATE)
                  AND CURRENCY_CODE = CCC.CURRENCY_CODE;
               IF V_COUNT = 0 THEN
                  V_INT_STATUS := 'FAILED';
                  V_INT_MES    := 'EMS币种不存在于ERP';
                  V_INT_CODE   := '3005';
                  RETCODE      := 3;
                  ERRBUF       := 'EMS接口表币种不存在于ERP';
                  RAISE CHECK_ERROR;
               END IF;
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_INT_STATUS := 'FAILED';
                  V_INT_MES    := 'EMS接口表币种不存在于ERP';
                  V_INT_CODE   := '';
                  RETCODE      := 3;
                  ERRBUF       := 'EMS接口表币种不存在于ERP';
                  RAISE CHECK_ERROR;
            END;
         END LOOP;
         RETCODE := 1;
         ERRBUF  := '接口表数据验证成功 ...<br/>';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
      EXCEPTION
         WHEN CHECK_ERROR THEN
            --更新EMS接口表处理状态
            UPDATE_CUX_INTERFACE_STATUS(V_INT_MES,
                                        V_INT_CODE,
                                        V_INT_STATUS
                                        --,p_ems_gl_num
                                       ,
                                        P_ORG_ID,
                                        P_PERIOD_NAME,
                                        P_USER_JE_CATEGORY_NAME,
                                        P_CURRENCY_CODE,
                                        P_IMP_ERP_BY,
                                        P_SOURCE);
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         WHEN OTHERS THEN
            RETCODE      := 3;
            ERRBUF       := '接口表数据验证失败<BR/>';
            V_INT_STATUS := 'FAILED';
            V_INT_MES    := '接口表数据验证失败';
            V_INT_CODE   := '3006';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            UPDATE_CUX_INTERFACE_STATUS(V_INT_MES,
                                        V_INT_CODE,
                                        V_INT_STATUS
                                        -- ,p_ems_gl_num
                                       ,
                                        P_ORG_ID,
                                        P_PERIOD_NAME,
                                        P_USER_JE_CATEGORY_NAME,
                                        P_CURRENCY_CODE,
                                        P_IMP_ERP_BY,
                                        P_SOURCE);
      END;
      --验证接口表数据结束
      IF RETCODE = 1 THEN
         ----导入过程
         V_SEP := '导入过程开始';
         BEGIN
            RETCODE := 0;
            ERRBUF  := '导入过程开始...<BR/>';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            FOR C IN CUX_EMS_GL_IMPORT_INTERFACE
            LOOP

               --获取SOB
               L_GL_INTERFACE.SET_OF_BOOKS_ID := V_SOB_ID;
               L_GL_INTERFACE.LEDGER_ID       := V_SOB_ID;
               --获取SOB币种
               V_SEP := '获取SOB币种失败';
               SELECT SOB.CURRENCY_CODE
                 INTO V_ERP_CURRENCY_CODE
                 FROM GL_SETS_OF_BOOKS SOB
                WHERE SOB.SET_OF_BOOKS_ID = V_SOB_ID;

               --获取用户汇率类型
               V_SEP := '获取用户汇率类型失败';
               SELECT USER_CONVERSION_TYPE
                 INTO L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE
                 FROM GL_DAILY_CONVERSION_TYPES
                WHERE CONVERSION_TYPE = NVL(C.USER_CURRENCY_CONVERSION_TYPE, 'Corporate') --MODIFY BY NIECHUNJIE 20161116 原程序： 'Corporate'
                  AND ROWNUM = 1;

               --get period_name
               V_SEP := '获取期间失败';
               SELECT GLPS.PERIOD_NAME
                 INTO L_GL_INTERFACE.PERIOD_NAME
                 FROM APPS.GL_PERIOD_STATUSES GLPS
                WHERE GLPS.APPLICATION_ID = 101
                  AND GLPS.SET_OF_BOOKS_ID = L_GL_INTERFACE.SET_OF_BOOKS_ID
                  AND TRUNC(C.ACCOUNTING_DATE) BETWEEN START_DATE AND END_DATE
                  AND NVL(ADJUSTMENT_PERIOD_FLAG, 'N') = 'N';
               --判断帐户是否存在,帐户不存在，则系统自动生成
               V_CODE_COMBINATION_ID := FND_FLEX_EXT.GET_CCID(APPLICATION_SHORT_NAME => 'SQLGL',
                                                              KEY_FLEX_CODE          => 'GL#',
                                                              STRUCTURE_NUMBER       => V_CHART_OF_ACCOUNTS_ID,
                                                              VALIDATION_DATE        => NULL,
                                                              CONCATENATED_SEGMENTS  => C.SEGMENT1 || '.' ||
                                                                                        C.SEGMENT2 || '.' ||
                                                                                        C.SEGMENT3 || '.' ||
                                                                                        C.SEGMENT4 || '.' ||
                                                                                        C.SEGMENT5 || '.' ||
                                                                                        C.SEGMENT6 || '.' ||
                                                                                        C.SEGMENT7);
               --获取本位币和chart_of_accounts_id和汇率
               L_GL_INTERFACE.CHART_OF_ACCOUNTS_ID := V_CHART_OF_ACCOUNTS_ID;
               L_GL_INTERFACE.CURRENCY_CODE        := C.CURRENCY_CODE;
               --货币转换日期不考虑
               --L_GL_INTERFACE.CURRENCY_CONVERSION_DATE := C.CURRENCY_CONVERSION_DATE; --MODIFY BY NIECHUNJIE 20161116 原程序：c.accounting_date;

               --获取科目对应的账户类型
               BEGIN
                  SELECT SUBSTR(FFV.COMPILED_VALUE_ATTRIBUTES, 5, 1)
                    INTO V_ACCOUNT_TYPE
                    FROM FND_FLEX_VALUE_SETS FFS,
                         FND_FLEX_VALUES_VL  FFV
                   WHERE FFS.FLEX_VALUE_SET_ID = FFV.FLEX_VALUE_SET_ID
                     AND FFV.FLEX_VALUE = C.SEGMENT3
                     AND FFS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_ACC'; --会计科目
               EXCEPTION
                  WHEN OTHERS THEN
                     V_ACCOUNT_TYPE := NULL;
               END;

               IF V_ERP_CURRENCY_CODE = L_GL_INTERFACE.CURRENCY_CODE THEN
                  L_GL_INTERFACE.CURRENCY_CONVERSION_RATE := 1; --币种等于本位币时汇率等于1
                  IF V_ACCOUNT_TYPE <> 'E' THEN
                     IF C.REFERENCE1 = 'DR' THEN
                        --借向
                        L_GL_INTERFACE.ENTERED_DR   := C.ENTERED_DR;
                        L_GL_INTERFACE.ACCOUNTED_DR := C.ENTERED_DR;
                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;
                     ELSE
                        --贷向
                        L_GL_INTERFACE.ENTERED_CR   := C.ENTERED_CR;
                        L_GL_INTERFACE.ACCOUNTED_CR := C.ENTERED_CR;
                        L_GL_INTERFACE.ENTERED_DR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_DR := NULL;
                     END IF;
                  ELSE
                     IF C.REFERENCE1 = 'DR' THEN
                        --借向
                        L_GL_INTERFACE.ENTERED_DR   := C.ENTERED_DR;
                        L_GL_INTERFACE.ACCOUNTED_DR := C.ENTERED_DR;
                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;
                     ELSE
                        --贷向
                        --费用类型科目金额放在借方，以负数显示
                        L_GL_INTERFACE.ENTERED_DR   := -NVL(C.ENTERED_DR, C.ENTERED_CR);
                        L_GL_INTERFACE.ACCOUNTED_DR := -NVL(C.ENTERED_DR, C.ENTERED_CR);
                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;
                     END IF;
                  END IF;
               ELSE
                  V_SEP := '获取当前币种到本位币的汇率失败';

                  /* CANCEL BY NIECHUNJIE 20161116
                  --通过API函数获取当前币种到本位币的汇率
                  l_gl_interface.currency_conversion_rate := gl_currency_api.get_rate(l_gl_interface.currency_code --p_from_currency
                                                                                     ,v_erp_currency_code --p_to_currency
                                                                                     ,c.accounting_date
                                                                                     ,'Corporate');
                  */
                  ------汇率----ADD BY NIECHUNJIE 20161116 START ---
                  IF C.CURRENCY_CODE <> V_ERP_CURRENCY_CODE THEN
                     IF UPPER(C.USER_CURRENCY_CONVERSION_TYPE) IN ('USER') THEN
                        --L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := C.CURRENCY_CONVERSION_RATE;
                        --added by echizen 20171010 统一在生成总账凭证时汇率重算 started
                        --通过API函数获取当前币种到本位币的汇率
                        IF NVL(C.ATTRIBUTE1, 'N') = '购结汇' THEN
                           L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := ROUND(NVL(C.ACCOUNTED_DR,
                                                                                     C.ACCOUNTED_CR) /
                                                                                 NVL(C.ENTERED_DR,
                                                                                     C.ENTERED_CR),
                                                                                 2);
                           L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := C.USER_CURRENCY_CONVERSION_TYPE;
                        ELSE
                           L_GL_INTERFACE.CURRENCY_CONVERSION_RATE := GL_CURRENCY_API.GET_RATE(L_GL_INTERFACE.CURRENCY_CODE --p_from_currency
                                                                                              ,
                                                                                               V_ERP_CURRENCY_CODE --p_to_currency
                                                                                              ,
                                                                                               C.ACCOUNTING_DATE,
                                                                                               'Corporate');
                           --added by echizen 20171010 统一在生成总账凭证时汇率重算 ended
                           L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := C.USER_CURRENCY_CONVERSION_TYPE;
                        END IF;
                     ELSIF C.USER_CURRENCY_CONVERSION_TYPE = 'Corporate' THEN
                        L_GL_INTERFACE.CURRENCY_CONVERSION_RATE := GL_CURRENCY_API.GET_RATE(L_GL_INTERFACE.CURRENCY_CODE --p_from_currency
                                                                                           ,
                                                                                            V_ERP_CURRENCY_CODE --p_to_currency
                                                                                           ,
                                                                                            C.ACCOUNTING_DATE,
                                                                                            'Corporate');
                        --added by echizen 20171010 统一在生成总账凭证时汇率重算 ended
                        L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := C.USER_CURRENCY_CONVERSION_TYPE;
                     ELSE
                        L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := NULL;
                        L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := C.USER_CURRENCY_CONVERSION_TYPE;
                     END IF;
                  ELSE
                     --通过API函数获取当前币种到本位币的汇率
                     IF NVL(C.ATTRIBUTE1, 'N') = '购结汇' THEN
                        L_GL_INTERFACE.CURRENCY_CONVERSION_RATE := ROUND(NVL(C.ACCOUNTED_DR,
                                                                             C.ACCOUNTED_CR) /
                                                                         NVL(C.ENTERED_DR,
                                                                             C.ENTERED_CR),
                                                                         2);
                     ELSE
                        L_GL_INTERFACE.CURRENCY_CONVERSION_RATE := GL_CURRENCY_API.GET_RATE(L_GL_INTERFACE.CURRENCY_CODE --p_from_currency
                                                                                           ,
                                                                                            V_ERP_CURRENCY_CODE --p_to_currency
                                                                                           ,
                                                                                            C.ACCOUNTING_DATE,
                                                                                            'Corporate');
                     END IF;
                  END IF;
                  ----汇率----ADD BY NIECHUNJIE 20161116 END-------

                  IF V_ACCOUNT_TYPE <> 'E' THEN
                     IF C.REFERENCE1 = 'DR' THEN
                        --借向
                        L_GL_INTERFACE.ENTERED_DR := C.ENTERED_DR;
                        /* L_GL_INTERFACE.ACCOUNTED_DR := DECODE(C.ATTRIBUTE1,
                        '购结汇',
                        C.ACCOUNTED_DR,
                        ROUND(C.ENTERED_DR *
                              L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                              2)); */ --CENCEL BY NIECHUNIE 20161116 原程序： c.entered_dr * l_gl_interface.currency_conversion_rate;
                        SELECT DECODE(C.ATTRIBUTE1,
                                      '购结汇',
                                      C.ACCOUNTED_DR,
                                      ROUND(C.ENTERED_DR * L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                            2))
                          INTO L_GL_INTERFACE.ACCOUNTED_DR
                          FROM DUAL;

                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;

                     ELSE
                        --贷向
                        L_GL_INTERFACE.ENTERED_CR := C.ENTERED_CR;
                        /* L_GL_INTERFACE.ACCOUNTED_CR := DECODE(C.ATTRIBUTE1,
                        '购结汇',
                        C.ACCOUNTED_CR,
                        ROUND(C.ENTERED_CR *
                              L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                              2));*/ --CENCEL BY NIECHUNIE 20161116 原程序： c.entered_cr * l_gl_interface.currency_conversion_rate;
                        SELECT DECODE(C.ATTRIBUTE1,
                                      '购结汇',
                                      C.ACCOUNTED_CR,
                                      ROUND(C.ENTERED_CR * L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                            2))
                          INTO L_GL_INTERFACE.ACCOUNTED_CR
                          FROM DUAL;
                        L_GL_INTERFACE.ENTERED_DR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_DR := NULL;
                     END IF;
                  ELSE
                     IF C.REFERENCE1 = 'DR' THEN
                        --借向
                        L_GL_INTERFACE.ENTERED_DR := C.ENTERED_DR;
                        /*L_GL_INTERFACE.ACCOUNTED_DR := DECODE(C.ATTRIBUTE1,
                        '购结汇',
                        C.ACCOUNTED_DR,
                        ROUND(C.ENTERED_DR *
                              L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                              2));*/ --CENCEL BY NIECHUNIE 20161116 原程序： c.entered_dr * l_gl_interface.currency_conversion_rate;
                        SELECT DECODE(C.ATTRIBUTE1,
                                      '购结汇',
                                      C.ACCOUNTED_DR,
                                      ROUND(C.ENTERED_DR * L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                            2))
                          INTO L_GL_INTERFACE.ACCOUNTED_DR
                          FROM DUAL;

                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;

                     ELSE
                        --贷向
                        --费用类型科目金额放在借方，以负数显示
                        L_GL_INTERFACE.ENTERED_DR := -NVL(C.ENTERED_DR, C.ENTERED_CR);
                        /*L_GL_INTERFACE.ACCOUNTED_DR := DECODE(C.ATTRIBUTE1,
                        '购结汇',
                        -NVL(C.ACCOUNTED_DR, C.ACCOUNTED_CR),
                        -NVL(ROUND(C.ENTERED_DR *
                                   L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                   2),
                             ROUND(C.ENTERED_CR *
                                   L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                   2)));*/ --   -NVL(C.ENTERED_DR, C.ENTERED_CR)
                        SELECT DECODE(C.ATTRIBUTE1,
                                      '购结汇',
                                      -NVL(C.ACCOUNTED_DR, C.ACCOUNTED_CR),
                                      -NVL(ROUND(C.ENTERED_DR *
                                                 L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                                 2),
                                           ROUND(C.ENTERED_CR *
                                                 L_GL_INTERFACE.CURRENCY_CONVERSION_RATE,
                                                 2)))
                          INTO L_GL_INTERFACE.ACCOUNTED_DR
                          FROM DUAL;
                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;
                     END IF;
                  END IF;

               END IF;
               V_SEP := '101';
               --获取科目组合ID：code_combination_id
               L_GL_INTERFACE.CODE_COMBINATION_ID := V_CODE_COMBINATION_ID;

               --其他信息
               L_GL_INTERFACE.STATUS          := 'NEW';
               L_GL_INTERFACE.ACTUAL_FLAG     := 'A';
               L_GL_INTERFACE.ACCOUNTING_DATE := C.ACCOUNTING_DATE;
               L_GL_INTERFACE.DATE_CREATED    := SYSDATE;
               L_GL_INTERFACE.GROUP_ID        := V_GROUP_ID;
               V_SEP                          := '102';
               --日记帐批和批说明：EMS.发票编号
               IF P_SOURCE = 'EMS导入' THEN
                  L_GL_INTERFACE.REFERENCE1 := 'HFM_日记账导入_' || C.USER_JE_CATEGORY_NAME || '_' ||
                                               C.PERIOD_NAME; --批    --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
                  L_GL_INTERFACE.REFERENCE2 := 'HFM_日记账导入'; --批说明                 --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
               ELSIF P_SOURCE = 'PS导入' THEN
                  L_GL_INTERFACE.REFERENCE1 := 'PS_日记账导入_' || C.USER_JE_CATEGORY_NAME || '_' ||
                                               C.PERIOD_NAME; --批    --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
                  L_GL_INTERFACE.REFERENCE2 := 'PS_日记账导入'; --批说明                 --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
               ELSIF P_SOURCE = 'RMA导入' THEN
                  L_GL_INTERFACE.REFERENCE1 := 'RMA_日记账导入_' || C.USER_JE_CATEGORY_NAME || '_' ||
                                               C.PERIOD_NAME; --批    --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
                  L_GL_INTERFACE.REFERENCE2 := 'RMA_日记账导入'; --批说明                 --MODIFY BY NIECHUNJIE 20161116 原程序：EMS_日记账导入_
               END IF;
               --日记账分录名和说明
               -- L_GL_INTERFACE.REFERENCE4 := C.USER_JE_CATEGORY_NAME || '_' || C.PERIOD_NAME;

               --当类别不为NULL时取对应的描述
               SELECT DECODE(C.PROXY_USER,
                             'PS',
                             C.EMS_GL_NUM || '-' || C.ATTRIBUTE1,
                             --C.EMS_GL_NUM,
                             DECODE(C.USER_JE_CATEGORY_NAME, NULL, NULL, C.ATTRIBUTE1)) || '_' ||
                      C.PERIOD_NAME
                 INTO L_GL_INTERFACE.REFERENCE4
                 FROM DUAL;

               L_GL_INTERFACE.REFERENCE5 := C.SEGMENT29;

               --日记账分录行说明
               --l_gl_interface.reference10 := c.segment30;
               IF C.USER_JE_SOURCE_NAME = 'RMA导入' THEN
                  L_GL_INTERFACE.REFERENCE10 := C.ATTRIBUTE1 || '-' || C.EMS_GL_NUM || '-' ||
                                                C.EMS_GL_ID;
               ELSE
                  L_GL_INTERFACE.REFERENCE10 := C.ATTRIBUTE1;
               END IF;
               --other
               L_GL_INTERFACE.REFERENCE21 := C.EMS_GL_L_ID; --日记账行reference1
               L_GL_INTERFACE.REFERENCE22 := C.EMS_GL_ID; --日记账行reference2
               L_GL_INTERFACE.REFERENCE23 := C.EMS_GL_NUM; --日记账行reference3
               L_GL_INTERFACE.REFERENCE24 := L_GL_INTERFACE.GROUP_ID; --日记账行reference4

               --类别
               V_SEP := '获取类别';
               SELECT DISTINCT USER_JE_CATEGORY_NAME
                 INTO L_GL_INTERFACE.USER_JE_CATEGORY_NAME
                 FROM GL_JE_CATEGORIES
                WHERE USER_JE_CATEGORY_NAME = '记账凭证'
                  AND LANGUAGE = USERENV('LANG');

               --来源
               V_SEP                              := '12';
               L_GL_INTERFACE.USER_JE_SOURCE_NAME := C.USER_JE_SOURCE_NAME; --来源
               L_GL_INTERFACE.CREATED_BY          := FND_GLOBAL.USER_ID;

               --add by niechunjie 20161111 start
               L_GL_INTERFACE.ATTRIBUTE12 := C.SEGMENT27; --事业部代码
               L_GL_INTERFACE.ATTRIBUTE11 := C.SEGMENT28; --现金流量项代码

               L_GL_INTERFACE.CONTEXT3 := C.SEGMENT3; --会计科目
               --add by niechunjie 20161111 end

               --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 START
               --插入到ERP接口表
               /*               INSERT INTO GL_INTERFACE
               VALUES L_GL_INTERFACE;*/
               IF P_SOURCE = 'RMA导入' THEN
                  INSERT INTO GL_INTERFACE_TEMP
                  VALUES L_GL_INTERFACE;
               ELSE
                  INSERT INTO GL_INTERFACE
                  VALUES L_GL_INTERFACE;
               END IF;
               --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 END

               ---JIRA ERP-4499 增加公积金和社保分录，生成的分录放到类别为‘’计提发放上月工资’，其中attribute 1 为‘ACCRUAL’
               --获取是否符合条件的最后一行
               SELECT NVL(MAX(T.INTERFACE_ID), 0)
                 INTO L_INTERFACE_ID
                 FROM CUX_EMS_GL_IMPORT_INTERFACE T
                WHERE T.USER_JE_SOURCE_NAME = 'PS导入'
                  AND T.SEGMENT1 = C.SEGMENT1
                  AND T.PERIOD_NAME = C.PERIOD_NAME
                  AND T.ATTRIBUTE1 = 'ACCRUAL'
                  AND T.USER_JE_CATEGORY_NAME = '计提发放上月工资';

               IF L_INTERFACE_ID = C.INTERFACE_ID THEN
                  L_SEGMENG.DELETE;
                  L_SEGMENG(1) := '22419701';
                  L_SEGMENG(2) := '22419702';
                  L_SEGMENG(3) := '22111101';

                  FOR I IN 1 .. L_SEGMENG.COUNT
                  LOOP
                     --获取CCID
                     V_CODE_COMBINATION_ID := FND_FLEX_EXT.GET_CCID(APPLICATION_SHORT_NAME => 'SQLGL',
                                                                    KEY_FLEX_CODE          => 'GL#',
                                                                    STRUCTURE_NUMBER       => V_CHART_OF_ACCOUNTS_ID,
                                                                    VALIDATION_DATE        => NULL,
                                                                    CONCATENATED_SEGMENTS  => C.SEGMENT1 || '.' || '0' || '.' ||
                                                                                              L_SEGMENG(I) || '.' || '0' || '.' || '0' || '.' || '0' || '.' || '0');

                     L_GL_INTERFACE.CODE_COMBINATION_ID := V_CODE_COMBINATION_ID;

                     --获取识别当前的期间，取到期间减1，即4月的22419701 和22419702的累计贷方发生数
                     SELECT TO_CHAR(ADD_MONTHS(TRUNC(C.ACCOUNTING_DATE), -1), 'YYYY-MM')
                       INTO L_PERIOD_NAME
                       FROM DUAL;

                     IF L_SEGMENG(I) <> '22111101' THEN
                        SELECT SUM(B.PERIOD_NET_CR)
                          INTO L_PERIOD_NET_CR
                          FROM CUX_GLBAL_V B
                         WHERE BKWGZ = 0
                           AND CHART_OF_ACCOUNTS_ID = V_CHART_OF_ACCOUNTS_ID
                           AND LEDGER_ID = V_SOB_ID
                           AND SUMMARY_FLAG = 'N'
                           AND B.PERIOD_NAME = L_PERIOD_NAME
                           AND B.SEGMENT3 = L_SEGMENG(I)
                              /*  AND B.PERIOD_YEAR = 2018
                              AND B.PERIOD_NUM = 4*/
                           AND B.CURRENCY_CODE = V_ERP_CURRENCY_CODE;

                        L_GL_INTERFACE.ENTERED_DR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_DR := NULL;
                        L_GL_INTERFACE.ENTERED_CR   := L_PERIOD_NET_CR;
                        L_GL_INTERFACE.ACCOUNTED_CR := L_PERIOD_NET_CR;

                        L_PERIOD := L_PERIOD + L_PERIOD_NET_CR;
                     ELSE
                        L_GL_INTERFACE.ENTERED_DR   := L_PERIOD;
                        L_GL_INTERFACE.ACCOUNTED_DR := L_PERIOD;
                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;
                     END IF;

                     --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 START
                     --插入到ERP接口表
                     /*                     INSERT INTO GL_INTERFACE
                     VALUES L_GL_INTERFACE;*/
                     IF P_SOURCE = 'RMA导入' THEN
                        INSERT INTO GL_INTERFACE_TEMP
                        VALUES L_GL_INTERFACE;
                     ELSE
                        INSERT INTO GL_INTERFACE
                        VALUES L_GL_INTERFACE;
                     END IF;
                     --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 END
                  END LOOP;
               END IF;
               ---JIRA ERP-4499 增加公积金和社保分录，生成的分录放到类别为‘’计提发放上月工资’，其中attribute 1 为‘ACCRUAL’

               --JIRA ERP-4569 增加计提本月工资分录，生成的分录放到类别为‘’计提本月工资’，其中attribute 1 为‘ACCRUAL’
               --获取是否符合条件的最后一行
               SELECT NVL(MAX(T.INTERFACE_ID), 0)
                 INTO L_INTERFACE_ID1
                 FROM CUX_EMS_GL_IMPORT_INTERFACE T
                WHERE T.USER_JE_SOURCE_NAME = 'PS导入'
                  AND T.SEGMENT1 = C.SEGMENT1
                  AND T.PERIOD_NAME = C.PERIOD_NAME
                  AND T.ATTRIBUTE1 = 'ACCRUAL'
                  AND T.USER_JE_CATEGORY_NAME = '计提本月工资';

               IF L_INTERFACE_ID1 = C.INTERFACE_ID THEN
                  L_SEGMENG.DELETE;
                  L_SEGMENG(1) := '22419701';
                  L_SEGMENG(2) := '22419702';
                  L_SEGMENG(3) := '22111101';

                  FOR I IN 1 .. L_SEGMENG.COUNT
                  LOOP
                     --获取CCID
                     V_CODE_COMBINATION_ID := FND_FLEX_EXT.GET_CCID(APPLICATION_SHORT_NAME => 'SQLGL',
                                                                    KEY_FLEX_CODE          => 'GL#',
                                                                    STRUCTURE_NUMBER       => V_CHART_OF_ACCOUNTS_ID,
                                                                    VALIDATION_DATE        => NULL,
                                                                    CONCATENATED_SEGMENTS  => C.SEGMENT1 || '.' || '0' || '.' ||
                                                                                              L_SEGMENG(I) || '.' || '0' || '.' || '0' || '.' || '0' || '.' || '0');

                     L_GL_INTERFACE.CODE_COMBINATION_ID := V_CODE_COMBINATION_ID;

                     IF L_SEGMENG(I) <> '22111101' THEN
                        BEGIN
                           SELECT GLA.ENTERED_DR,
                                  GLA.ENTERED_DR * L_GL_INTERFACE.CURRENCY_CONVERSION_RATE
                             INTO L_GL_INTERFACE.ENTERED_CR,
                                  L_GL_INTERFACE.ACCOUNTED_CR
                             FROM APPS.CUX_EMS_GL_IMPORT_INTERFACE GLA
                            WHERE GLA.USER_JE_SOURCE_NAME = 'PS导入'
                                 --AND GLA.PERIOD_NAME = '2018-05'
                              AND GLA.PERIOD_NAME = P_PERIOD_NAME
                              AND GLA.SEGMENT1 = C.SEGMENT1
                              AND GLA.USER_JE_CATEGORY_NAME = '发放本月社保'
                              AND GLA.SEGMENT3 = L_SEGMENG(I);
                        EXCEPTION
                           WHEN NO_DATA_FOUND THEN
                              V_INT_STATUS := 'FAILED';
                              V_INT_MES    := '因发放本月社保还没推送，无法生成计提本月工资的分录，请联系HR将社保发放过账';
                              V_INT_CODE   := '3010';
                              RETCODE      := 3;
                              ERRBUF       := '因发放本月社保还没推送，无法生成计提本月工资的分录，请联系HR将社保发放过账';
                              RAISE CHECK_ERROR;
                        END;

                        L_GL_INTERFACE.ENTERED_DR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_DR := NULL;

                        L_SUM_ENTERED_DR   := L_SUM_ENTERED_DR + L_GL_INTERFACE.ENTERED_CR;
                        L_SUM_ACCOUNTED_DR := L_SUM_ACCOUNTED_DR + L_GL_INTERFACE.ACCOUNTED_CR;
                     ELSE
                        L_GL_INTERFACE.ENTERED_DR   := L_SUM_ENTERED_DR;
                        L_GL_INTERFACE.ACCOUNTED_DR := L_SUM_ACCOUNTED_DR;
                        L_GL_INTERFACE.ENTERED_CR   := NULL;
                        L_GL_INTERFACE.ACCOUNTED_CR := NULL;
                     END IF;

                     --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 START
                     --插入到ERP接口表
                     /*                     INSERT INTO GL_INTERFACE
                     VALUES L_GL_INTERFACE;*/
                     IF P_SOURCE = 'RMA导入' THEN
                        INSERT INTO GL_INTERFACE_TEMP
                        VALUES L_GL_INTERFACE;
                     ELSE
                        INSERT INTO GL_INTERFACE
                        VALUES L_GL_INTERFACE;
                     END IF;
                     --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 END
                  END LOOP;
               END IF;

               --JIRA ERP-4569 增加计提本月工资分录，生成的分录放到类别为‘’计提本月工资’，其中attribute 1 为‘ACCRUAL’

               V_CROWCOUNT := V_CROWCOUNT + 1;
            END LOOP;

            --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 START
            --汇总临时表的数据，插入标准接口表
            IF P_SOURCE = 'RMA导入' THEN
               SUM_GL_INTERFACE_TEMP(RETCODE,
                                     ERRBUF,
                                     P_ORG_ID,
                                     P_PERIOD_NAME,
                                     P_CURRENCY_CODE,
                                     P_SOURCE);
               IF RETCODE <> 0 THEN
                  RAISE FND_API.G_EXC_ERROR;
               END IF;
            END IF;
            --MOD BY IS_CHENMANQIONG 20199121 TB ERP-675 END

            --注意注意
            V_SEP := '获取来源失败';
            SELECT MAX(JES.JE_SOURCE_NAME)
              INTO L_GL_INTERFACE_CONTROL.JE_SOURCE_NAME
              FROM GL_JE_SOURCES_VL JES
             WHERE JES.USER_JE_SOURCE_NAME = L_GL_INTERFACE.USER_JE_SOURCE_NAME; --来源

            V_SEP := '插入到GL_INTERFACE接口表失败';
            --插入数据:gl_interface_control
            IF V_CROWCOUNT > 1 --如果有数据插入到GL_INTERFACE接口表
             THEN
               INSERT INTO GL_INTERFACE_CONTROL
                  (JE_SOURCE_NAME,
                   GROUP_ID,
                   INTERFACE_RUN_ID,
                   SET_OF_BOOKS_ID,
                   STATUS)
               VALUES
                  (L_GL_INTERFACE_CONTROL.JE_SOURCE_NAME,
                   V_GROUP_ID,
                   V_INTERFACE_RUN_ID,
                   V_SOB_ID,
                   'S');
            END IF;

            COMMIT;

            RETCODE := 1;
            ERRBUF  := '导入成功...<BR/>';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            --更新erp接口表处理状态
            UPDATE_CUX_INTERFACE_STATUS('处理中',
                                        '4004',
                                        'PROCESSING'
                                        --,p_ems_gl_num
                                       ,
                                        P_ORG_ID,
                                        P_PERIOD_NAME,
                                        P_USER_JE_CATEGORY_NAME,
                                        P_CURRENCY_CODE,
                                        P_IMP_ERP_BY,
                                        P_SOURCE);

         EXCEPTION
            WHEN CHECK_ERROR THEN
               ROLLBACK;
               --更新EMS接口表处理状态
               UPDATE_CUX_INTERFACE_STATUS(V_INT_MES,
                                           V_INT_CODE,
                                           V_INT_STATUS
                                           --,p_ems_gl_num
                                          ,
                                           P_ORG_ID,
                                           P_PERIOD_NAME,
                                           P_USER_JE_CATEGORY_NAME,
                                           P_CURRENCY_CODE,
                                           P_IMP_ERP_BY,
                                           P_SOURCE);
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            WHEN OTHERS THEN
               ROLLBACK;
               RETCODE      := 2;
               ERRBUF       := '导入erp接口表错误:' || V_SEP;
               V_INT_STATUS := 'FAILED';
               V_INT_MES    := '导入erp接口表错误:' || V_SEP;
               V_INT_CODE   := '3007';
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT,
                                 '导入erp接口表错误,错误在:' || V_SEP || '<br/>' || SQLERRM);
               UPDATE_CUX_INTERFACE_STATUS(V_INT_MES,
                                           V_INT_CODE,
                                           V_INT_STATUS
                                           --,p_ems_gl_num
                                          ,
                                           P_ORG_ID,
                                           P_PERIOD_NAME,
                                           P_USER_JE_CATEGORY_NAME,
                                           P_CURRENCY_CODE,
                                           P_IMP_ERP_BY,
                                           P_SOURCE);
         END;
      END IF;
   END IMPORT_TO_GL_INTERFACE;

   --更新erp接口表状态
   PROCEDURE UPDATE_CUX_INTERFACE_STATUS(P_ERROR_MSG  IN VARCHAR2,
                                         P_ERROR_CODE IN VARCHAR2,
                                         P_STATUS     IN VARCHAR2
                                         --,p_ems_gl_num in varchar2
                                        ,
                                         P_ORG_ID                IN NUMBER,
                                         P_PERIOD_NAME           IN VARCHAR2 DEFAULT NULL,
                                         P_USER_JE_CATEGORY_NAME IN VARCHAR2 DEFAULT NULL,
                                         P_CURRENCY_CODE         IN VARCHAR2 DEFAULT NULL,
                                         P_IMP_ERP_BY            IN VARCHAR2,
                                         P_SOURCE                IN VARCHAR2) AS
   BEGIN

      IF P_SOURCE = '中台导入' THEN
        UPDATE CUX_MIDGRP_GL_INTERFACE MG
           SET MG.PROCESS_STATUS = P_STATUS,
               MG.PROCESS_DATE = SYSDATE,
               MG.PROCESS_MESSAGE = P_ERROR_MSG,
               MG.LAST_UPDATED_BY = FND_GLOBAL.USER_ID
          WHERE 1 = 1
            AND NVL(MG.PROCESS_STATUS, 'NEW') <> 'COMPLETED'
            AND MG.ORG_ID = NVL(P_ORG_ID, MG.ORG_ID)
            AND MG.PERIOD_NAME = P_PERIOD_NAME
            AND MG.USER_JE_CATEGORY_NAME = P_USER_JE_CATEGORY_NAME
            AND MG.CURRENCY_CODE = P_CURRENCY_CODE
            AND MG.USER_JE_SOURCE_NAME = P_SOURCE;
      ELSE
        --状态：0 未处理
        --状态：1 处理中
        --状态：2 处理成功
        --状态：3 处理失败
        UPDATE CUX_EMS_GL_IMPORT_INTERFACE G
           SET G.INT_MES    = P_ERROR_MSG,
               G.INT_CODE   = P_ERROR_CODE,
               G.INT_STATUS = P_STATUS
         WHERE 1 = 1
              --AND g.ems_gl_num = p_ems_gl_num
              --AND G.IMP_ERP_BY = NVL(P_IMP_ERP_BY, G.IMP_ERP_BY)
           AND (G.IMP_ERP_BY = P_IMP_ERP_BY OR P_IMP_ERP_BY IS NULL)
           AND G.USER_JE_SOURCE_NAME = P_SOURCE
           AND (G.PERIOD_NAME = P_PERIOD_NAME OR P_PERIOD_NAME IS NULL)
           AND (G.CURRENCY_CODE = P_CURRENCY_CODE OR P_CURRENCY_CODE IS NULL)
           AND (G.USER_JE_CATEGORY_NAME = P_USER_JE_CATEGORY_NAME OR P_USER_JE_CATEGORY_NAME IS NULL)
           AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(G.OU_ID, G.PROXY_USER) = NVL(P_ORG_ID, -1) --modify by niechunjie 20161111 原程序： g.ou_id = nvl(p_org_id ,-1)
           AND G.INT_STATUS IN ('UNPROCESS', 'FAILED', 'ERROR');
      END IF;
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
   END UPDATE_CUX_INTERFACE_STATUS;

   --判断是否导入日记账成功
   --每隔几分钟运行的请求
   PROCEDURE CHECK_CUX_INTERFACE_STATUS(RETCODE OUT NUMBER,
                                        ERRBUF  OUT VARCHAR2) AS
      CURSOR EMS_GL_ID IS
         SELECT GL.EMS_GL_ID,
                GL.EMS_GL_NUM
           FROM CUX_EMS_GL_IMPORT_INTERFACE GL
          WHERE GL.INT_STATUS = 'PROCESSING' --状态为处理中
          GROUP BY GL.EMS_GL_ID,
                   GL.EMS_GL_NUM;
      V_COUNT               NUMBER;
      V_EMS_GL_ID           VARCHAR2(50);
      V_JE_HEADER_ID        NUMBER;
      V_NAME                VARCHAR(1000);
      V_JE_BATCH_ID         NUMBER;
      V_USER_JE_SOURCE_NAME VARCHAR(50);
   BEGIN
      FOR C IN EMS_GL_ID
      LOOP
         BEGIN
            --获取来源
            SELECT GL.USER_JE_SOURCE_NAME
              INTO V_USER_JE_SOURCE_NAME
              FROM CUX_EMS_GL_IMPORT_INTERFACE GL
             WHERE GL.EMS_GL_ID = C.EMS_GL_ID
               AND ROWNUM = 1;

            --判断是否存在
            V_EMS_GL_ID := TO_CHAR(C.EMS_GL_ID);

            SELECT COUNT(*)
              INTO V_COUNT
              FROM GL_INTERFACE GF
             WHERE 1 = 1
               AND GF.STATUS <> 'NEW'
               AND GF.REFERENCE22 = V_EMS_GL_ID
               AND GF.USER_JE_SOURCE_NAME = V_USER_JE_SOURCE_NAME;

            --如果返回行数为0，则代表已经成功导入ERP

            IF V_COUNT = 0 THEN

               --获取日记账头表ID，NAME,BATCH_ID
               SELECT H.JE_BATCH_ID,
                      H.JE_HEADER_ID,
                      H.NAME
                 INTO V_JE_BATCH_ID,
                      V_JE_HEADER_ID,
                      V_NAME
                 FROM GL_JE_LINES      L,
                      GL_JE_HEADERS    H,
                      GL_JE_SOURCES_VL S
                WHERE 1 = 1
                  AND L.REFERENCE_2 = V_EMS_GL_ID
                  AND L.JE_HEADER_ID = H.JE_HEADER_ID
                  AND H.JE_SOURCE = S.JE_SOURCE_NAME
                  AND S.USER_JE_SOURCE_NAME = V_USER_JE_SOURCE_NAME
                  AND ROWNUM = 1;
               --回写CUX_ERP接口表
               UPDATE CUX_EMS_GL_IMPORT_INTERFACE G
                  SET G.INT_MES        = '处理成功',
                      G.INT_CODE       = '4007',
                      G.INT_STATUS     = 'SUCCESS',
                      G.JE_BATCH_ID    = V_JE_BATCH_ID,
                      G.JE_HEADER_ID   = V_JE_HEADER_ID,
                      G.JE_HEADER_NAME = V_NAME
                WHERE G.EMS_GL_ID = C.EMS_GL_ID
                  AND G.INT_STATUS = 'PROCESSING';
               --如果返回行数不为0，则代表已经导入ERP失败

            ELSIF V_COUNT > 0 THEN
               UPDATE CUX_EMS_GL_IMPORT_INTERFACE G
                  SET G.INT_MES    = '处理失败,请查看ERP请求错误信息',
                      G.INT_CODE   = '4006',
                      G.INT_STATUS = 'FAILED'
                WHERE G.EMS_GL_ID = C.EMS_GL_ID
                  AND G.INT_STATUS = 'PROCESSING';
            END IF;
            COMMIT;
            RETCODE := 1;
            ERRBUF  := '发票号：' || C.EMS_GL_NUM || ' 回写成功';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         EXCEPTION
            WHEN OTHERS THEN
               ROLLBACK;
               RETCODE := 3;
               ERRBUF  := '发票号：' || C.EMS_GL_NUM || ' 回写失败' || SQLERRM;
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         END;
      END LOOP;
   END CHECK_CUX_INTERFACE_STATUS;

   ---------------输入EMS单据号，调用过程进行冲销
   ------create by sie_suwenlong 2011-12-12
   ------参数:  p_org_id             组织ID
   -----        p_ems_gl_num         EMS单据号
   -----        p_date               冲销日期
   -----        p_rev_sign_flag      冲销类型  Y（红字冲销） OR N（切换借贷）
   PROCEDURE CUX_GLPREV_P(RETCODE         OUT NUMBER,
                          ERRBUF          OUT VARCHAR2,
                          P_ORG_ID        IN NUMBER,
                          P_EMS_GL_NUM    IN VARCHAR2,
                          P_DATE          IN DATE,
                          P_REV_SIGN_FLAG IN VARCHAR2) AS
      P_JE_HEADER_ID NUMBER;
      V_REQ_ID       NUMBER;
      V_NUM          NUMBER;
      E_SUBMIT_FAILED EXCEPTION;
      L_PHASE              VARCHAR2(200);
      L_STATUS             VARCHAR2(200);
      L_DEV_PHASE          VARCHAR2(200);
      L_DEV_STATUS         VARCHAR2(200);
      L_MESSAGE            VARCHAR2(200);
      L_REQUEST_FLAG       BOOLEAN;
      V_ACCRUAL_REV_STATUS VARCHAR2(50);
      V_NUM1               NUMBER;
      ----------add by suwenlong 调用标准请求进行初始化
      V_USER_NAME    VARCHAR2(100) := 'EMS_ERP';
      V_USER_ID      NUMBER;
      V_RESP_ID      NUMBER;
      V_RESP_APPL_ID NUMBER;
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN

      ----------------------进行初始化------------------------
      --------------获取用户ID-----------
      SELECT COUNT(FU.USER_ID)
        INTO V_NUM
        FROM FND_USER FU
       WHERE FU.USER_NAME = V_USER_NAME;
      IF V_NUM > 0 THEN
         SELECT FU.USER_ID
           INTO V_USER_ID
           FROM FND_USER FU
          WHERE FU.USER_NAME = V_USER_NAME;
      ELSE
         V_USER_ID := 0;
      END IF;
      -------------------获取职责ID和应用ID-----
      SELECT COUNT(1)
        INTO V_NUM
        FROM FND_RESPONSIBILITY RE
       WHERE RESPONSIBILITY_KEY LIKE '%_GL_USER%'
         AND RE.RESPONSIBILITY_ID IN
             (SELECT VA.LEVEL_VALUE
                FROM APPS.FND_PROFILE_OPTION_VALUES VA,
                     FND_PROFILE_OPTIONS            OP
               WHERE OP.PROFILE_OPTION_NAME = 'ORG_ID'
                 AND VA.PROFILE_OPTION_ID = OP.PROFILE_OPTION_ID
                 AND VA.PROFILE_OPTION_VALUE = TO_CHAR(P_ORG_ID))
         AND APPLICATION_ID = 101;

      IF V_NUM > 0 THEN
         -------存在则获取
         SELECT RESPONSIBILITY_ID,
                APPLICATION_ID
           INTO V_RESP_ID,
                V_RESP_APPL_ID
           FROM FND_RESPONSIBILITY RE
          WHERE RESPONSIBILITY_KEY LIKE '%_GL_USER%'
            AND RE.RESPONSIBILITY_ID IN
                (SELECT VA.LEVEL_VALUE
                   FROM APPS.FND_PROFILE_OPTION_VALUES VA,
                        FND_PROFILE_OPTIONS            OP
                  WHERE OP.PROFILE_OPTION_NAME = 'ORG_ID'
                    AND VA.PROFILE_OPTION_ID = OP.PROFILE_OPTION_ID
                    AND VA.PROFILE_OPTION_VALUE = TO_CHAR(P_ORG_ID))
            AND APPLICATION_ID = 101
            AND ROWNUM < 2;
      ELSE
         --------不存在%GL_USER%则根据应用ID获取
         ---------取应用ID为101（总账）的职责ID

         SELECT COUNT(1)
           INTO V_NUM
           FROM APPS.FND_PROFILE_OPTION_VALUES VA,
                FND_PROFILE_OPTIONS            OP
          WHERE OP.PROFILE_OPTION_NAME = 'ORG_ID'
            AND VA.PROFILE_OPTION_ID = OP.PROFILE_OPTION_ID
            AND VA.PROFILE_OPTION_VALUE = TO_CHAR(P_ORG_ID);

         IF V_NUM > 0 THEN
            SELECT RESPONSIBILITY_ID,
                   APPLICATION_ID
              INTO V_RESP_ID,
                   V_RESP_APPL_ID
              FROM FND_RESPONSIBILITY RE
             WHERE APPLICATION_ID = 101
               AND RE.RESPONSIBILITY_ID IN
                   (SELECT VA.LEVEL_VALUE
                      FROM APPS.FND_PROFILE_OPTION_VALUES VA,
                           FND_PROFILE_OPTIONS            OP
                     WHERE OP.PROFILE_OPTION_NAME = 'ORG_ID'
                       AND VA.PROFILE_OPTION_ID = OP.PROFILE_OPTION_ID
                       AND VA.PROFILE_OPTION_VALUE = TO_CHAR(P_ORG_ID))
               AND ROWNUM < 2;
         ELSE
            RETCODE := 0;
            ERRBUF  := '组织ID存在异常！';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            ROLLBACK;
            RETURN;
         END IF;
      END IF;

      FND_GLOBAL.APPS_INITIALIZE(V_USER_ID, V_RESP_ID, V_RESP_APPL_ID); -------初始化-----

      ---------------判断参数是否已经输入------------------
      IF P_ORG_ID IS NULL OR P_EMS_GL_NUM IS NULL THEN
         RETCODE := 0;
         ERRBUF  := '组织ID或EMS单据号为空！';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         ROLLBACK;
         RETURN;
      END IF;

      IF P_DATE IS NULL THEN
         RETCODE := 0;
         ERRBUF  := '请输入冲销期间！';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         ROLLBACK;
         RETURN;
      END IF;
      -----------------判断接口表中是否存在EMS号
      SELECT COUNT(1)
        INTO V_NUM
        FROM CUX_EMS_GL_IMPORT_INTERFACE CEG
       WHERE CEG.EMS_GL_NUM = P_EMS_GL_NUM
         AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CEG.OU_ID, CEG.PROXY_USER) = P_ORG_ID; --modify by niechunjie 20161111 原程序： ceg.ou_id = p_org_id
      IF V_NUM > 0 THEN
         ----存在该EMS单据--下面判断是否导入总账成功

         SELECT COUNT(DISTINCT CEG.JE_HEADER_ID)
           INTO V_NUM
           FROM CUX_EMS_GL_IMPORT_INTERFACE CEG
          WHERE CEG.EMS_GL_NUM = P_EMS_GL_NUM
            AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CEG.OU_ID, CEG.PROXY_USER) = P_ORG_ID; --modify by niechunjie 20161111 原程序： ceg.ou_id = p_org_id

         IF V_NUM > 0 -----已经导入总账成功，产生了日记账头ID，获取je_header_id出来
          THEN
            SELECT DISTINCT CEG.JE_HEADER_ID
              INTO P_JE_HEADER_ID
              FROM CUX_EMS_GL_IMPORT_INTERFACE CEG
             WHERE CEG.EMS_GL_NUM = P_EMS_GL_NUM
               AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CEG.OU_ID, CEG.PROXY_USER) = P_ORG_ID; --modify by niechunjie 20161111 原程序： ceg.ou_id = p_org_id

            --------------判断是否已经冲销了---------------
            --  v_ACCRUAL_REV_STATUS := null;
            /*        select count(ACCRUAL_REV_JE_HEADER_ID)
             into v_num1
             from gl_je_headers gl
            where gl.je_header_id = P_JE_HEADER_ID;*/
            SELECT COUNT(ACCRUAL_REV_STATUS)
              INTO V_NUM1
              FROM GL_JE_HEADERS GL
             WHERE GL.JE_HEADER_ID = P_JE_HEADER_ID
               AND ACCRUAL_REV_STATUS = 'R'; ----为R则已经冲销
            IF V_NUM1 > 0 THEN
               ----已经冲销
               RETCODE := 0;
               ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '已经冲销！';
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
               ROLLBACK;
               RETURN;
            ELSE
               -----可以进行冲销处理期间和冲销方式

               UPDATE GL_JE_HEADERS GJ
                  SET ACCRUAL_REV_PERIOD_NAME      = TO_CHAR(P_DATE, 'MM-YYYY') -- 冲销的日期，格式要变为一样,
                     ,
                      ACCRUAL_REV_FLAG             = 'Y' ---手工在界面上会触发使其改变为可冲销，在这里要模拟一下
                     ,
                      ACCRUAL_REV_CHANGE_SIGN_FLAG = P_REV_SIGN_FLAG ------冲销的方法----Y代表红字冲销，N是切换借贷
                WHERE GJ.JE_HEADER_ID = P_JE_HEADER_ID;
               COMMIT;
            END IF;
            ----------------------------------------------
         ELSE
            RETCODE := 0;
            ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '未成功导入总账！';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            ROLLBACK;
            RETURN;
         END IF;

      ELSE
         -------接口表汇总没有此单号，返回错误信息
         RETCODE := 0;
         ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '不存在！';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         ROLLBACK;
         RETURN;
      END IF;

      V_REQ_ID := FND_REQUEST.SUBMIT_REQUEST('SQLGL',
                                             'GLPREV',
                                             '',
                                             TO_CHAR(SYSDATE, 'YYYY/MM/DD HH24:MI:SS'),
                                             FALSE,
                                             P_JE_HEADER_ID,
                                             CHR(0));
      IF (V_REQ_ID = 0) THEN
         RAISE E_SUBMIT_FAILED;
         RETURN;
      ELSE
         COMMIT;

         --retcode        := v_req_id; ----返回请求号
         L_REQUEST_FLAG := FND_CONCURRENT.WAIT_FOR_REQUEST(REQUEST_ID => V_REQ_ID,
                                                           INTERVAL   => 5,
                                                           MAX_WAIT   => 0,
                                                           PHASE      => L_PHASE,
                                                           STATUS     => L_STATUS,
                                                           DEV_PHASE  => L_DEV_PHASE,
                                                           DEV_STATUS => L_DEV_STATUS,
                                                           MESSAGE    => L_MESSAGE);
         IF L_REQUEST_FLAG THEN
            IF L_DEV_STATUS = 'NORMAL' THEN
               RETCODE := 1;
               ERRBUF  := '请求运行成功,请求号为' || V_REQ_ID;
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            ELSIF L_DEV_STATUS = 'ERROR' THEN
               RETCODE := 0;
               ERRBUF  := '请求运行不成功：' || L_DEV_STATUS || ',' || L_MESSAGE;
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
               ROLLBACK;
               RETURN;
            END IF;
         ELSE
            RETCODE := 0;
            ERRBUF  := '请求未完成,无法查看报表内容!';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            ROLLBACK;
            RETURN;
         END IF;

      END IF;
      COMMIT;
   EXCEPTION
      WHEN E_SUBMIT_FAILED THEN
         RETCODE := 0;
         ERRBUF  := '提交冲销日记账请求失败！' || SUBSTR(SQLERRM, 1, 100);
         FND_FILE.PUT_LINE(FND_FILE.LOG, ERRBUF);
         ROLLBACK;
         RETURN;
   END CUX_GLPREV_P;

   /*
   create by sie_suwenlong 2011-12-16  判断EMS单号是否已经冲销
   参数 ：p_org_id          组织ID
          p_ems_gl_num      EMS单据号
   */

   PROCEDURE CUX_GET_GLPREV_STATUS_P(RETCODE      OUT NUMBER,
                                     ERRBUF       OUT VARCHAR2,
                                     P_ORG_ID     IN NUMBER,
                                     P_EMS_GL_NUM IN VARCHAR2) AS
      P_JE_HEADER_ID NUMBER;
      V_REQ_ID       NUMBER;
      V_NUM          NUMBER;
      E_SUBMIT_FAILED EXCEPTION;
      L_PHASE              VARCHAR2(200);
      L_STATUS             VARCHAR2(200);
      L_DEV_PHASE          VARCHAR2(200);
      L_DEV_STATUS         VARCHAR2(200);
      L_MESSAGE            VARCHAR2(200);
      L_REQUEST_FLAG       BOOLEAN;
      V_ACCRUAL_REV_STATUS VARCHAR2(50);
      V_NUM1               NUMBER;
   BEGIN
      ---------------判断参数是否已经输入------
      IF P_ORG_ID IS NULL OR P_EMS_GL_NUM IS NULL THEN
         RETCODE := 0;
         ERRBUF  := '组织ID或EMS单据号为空！';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         RETURN;
      END IF;
      -----------判断接口中是否存在该单号-----
      SELECT COUNT(1)
        INTO V_NUM
        FROM CUX_EMS_GL_IMPORT_INTERFACE CEG
       WHERE CEG.EMS_GL_NUM = P_EMS_GL_NUM
         AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CEG.OU_ID, CEG.PROXY_USER) = P_ORG_ID; --modify by niechunjie 20161111 原程序： ceg.ou_id = p_org_id
      IF V_NUM > 0 THEN
         ----存在该EMS单据--下面判断是否导入总账成功

         SELECT COUNT(DISTINCT CEG.JE_HEADER_ID)
           INTO V_NUM
           FROM CUX_EMS_GL_IMPORT_INTERFACE CEG
          WHERE CEG.EMS_GL_NUM = P_EMS_GL_NUM
            AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CEG.OU_ID, CEG.PROXY_USER) = P_ORG_ID; --modify by niechunjie 20161111 原程序： ceg.ou_id = p_org_id

         IF V_NUM > 0 -----已经导入总账成功，产生了日记账头ID，获取je_header_id出来
          THEN
            SELECT DISTINCT CEG.JE_HEADER_ID
              INTO P_JE_HEADER_ID
              FROM CUX_EMS_GL_IMPORT_INTERFACE CEG
             WHERE CEG.EMS_GL_NUM = P_EMS_GL_NUM
               AND CUX_EMS_AP_INTERFACE_PKG.GET_ORG_ID(CEG.OU_ID, CEG.PROXY_USER) = P_ORG_ID; --modify by niechunjie 20161111 原程序： ceg.ou_id = p_org_id

            --------------判断是否已经冲销了---------------
            SELECT COUNT(ACCRUAL_REV_JE_HEADER_ID)
              INTO V_NUM1
              FROM GL_JE_HEADERS GL
             WHERE GL.JE_HEADER_ID = P_JE_HEADER_ID;
            IF V_NUM1 > 0 THEN
               ----已经冲销
               RETCODE := 1;
               ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '已经冲销！';
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
               RETURN;
            ELSE
               -----可以进行冲销处理期间和冲销方式
               RETCODE := 0;
               ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '未冲销！';
               FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            END IF;
            ----------------------------------------------
         ELSE
            RETCODE := 1;
            ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '未成功导入总账！';
            FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
            RETURN;
         END IF;

      ELSE
         -------接口表汇总没有此单号，返回错误信息
         RETCODE := 0;
         ERRBUF  := 'EMS号:' || P_EMS_GL_NUM || '不存在！';
         FND_FILE.PUT_LINE(FND_FILE.OUTPUT, ERRBUF);
         RETURN;
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         RETCODE := 0;
         ERRBUF  := '获取单号状态失败！' || SUBSTR(SQLERRM, 1, 100);
         FND_FILE.PUT_LINE(FND_FILE.LOG, ERRBUF);
         RETURN;
   END CUX_GET_GLPREV_STATUS_P;

   /*===============================================================
     Program Name:   IMPORT_HEC_GL_INTERFACE
     Author      :   vinsion
     Created     :   2026-05-26
     Purpose     :   HEC 总账日记账数据导入 ERP GL_INTERFACE
     Parameters  :
                  out  RETCODE                 -- 并发请求返回码：0成功，1警告，2错误
                  out  ERRBUF                  -- 并发请求错误信息
                  in   P_ORG_ID                -- OU_CODE(ORGANIZATION_ID)
                  in   P_PERIOD_NAME           -- 会计期间
                  in   P_USER_JE_CATEGORY_NAME -- 日记账类别
                  in   P_CURRENCY_CODE         -- 币种代码
                  in   P_SOURCE                -- 日记账来源

     Return      :   无
     Description :
                  将 CUX_HEC_GL_INTERFACE 中状态为 PENDING/NEW/ERROR 的数据，
                  校验 OU、期间、币种、科目后写入 GL_INTERFACE，
                  提交 GLLEZL 请求导入日记账，并更新处理状态。
                  参考 IMPORT_MIDGRP_GL_INTERFACE 业务逻辑，
                  简化为单行映射（AMOUNT 正负直接决定借/贷），
                  使用 CONCATENATED_SEGMENTS 直接生成 CCID。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-26   vinsion           Creation
     V1.1      2026-08-14   codex             MAIN_P 参数顺序修正为 ERRBUF/RETCODE 标准位序;
                                             业务校验失败默认返回 RETCODE=1(警告)并打印错误日志
     V1.2      2026-08-27   echizen_hua       日记账行说明修改为 REFERENCE10-DESCRIPTION 拼接并按 240 字节上限截断
   ===============================================================*/
   PROCEDURE IMPORT_HEC_GL_INTERFACE(RETCODE                 OUT VARCHAR2,
                                     ERRBUF                  OUT VARCHAR2,
                                     P_ORG_ID                IN NUMBER,
                                     P_PERIOD_NAME           IN VARCHAR2,
                                     P_USER_JE_CATEGORY_NAME IN VARCHAR2,
                                     P_CURRENCY_CODE         IN VARCHAR2,
                                     P_SOURCE                IN VARCHAR2) AS
      V_OU_SHORT_CODE        HR_OPERATING_UNITS.SHORT_CODE%TYPE;
      -- vinsion@2026-05-26 游标：从 CUX_HEC_GL_INTERFACE 读取待处理数据
      CURSOR CUR_DATA IS
         SELECT GL.INTERFACE_ID,
                GL.OU_CODE,
                GL.CURRENCY_CODE,
                GL.USER_JE_CATEGORY_NAME,
                GL.USER_JE_SOURCE_NAME,
                GL.ACCOUNTING_DATE,
                GL.PERIOD_NAME,
                GL.CONCATENATED_SEGMENTS,
                -- vinsion@2026-05-27 拆分：AMOUNT 改为 ENTERED_DR + ENTERED_CR
                GL.ENTERED_DR,
                GL.ENTERED_CR,
                GL.REFERENCE1,
                GL.REFERENCE2,
                GL.REFERENCE4,
                GL.REFERENCE10,
                GL.USER_CURRENCY_CONVERSION,
                GL.CURRENCY_CONVERSION_RATE,
                GL.DESCRIPTION
           FROM CUX_HEC_GL_INTERFACE GL
          WHERE GL.PROCESS_STATUS IN ('PENDING', 'NEW', 'ERROR')
            AND (GL.OU_CODE = V_OU_SHORT_CODE OR P_ORG_ID IS NULL)
            AND GL.PERIOD_NAME = P_PERIOD_NAME
            AND (GL.USER_JE_CATEGORY_NAME = P_USER_JE_CATEGORY_NAME OR P_USER_JE_CATEGORY_NAME IS NULL)
            AND (GL.CURRENCY_CODE = P_CURRENCY_CODE OR P_CURRENCY_CODE IS NULL)
            AND GL.USER_JE_SOURCE_NAME = P_SOURCE;

      L_GL_INTERFACE         GL_INTERFACE%ROWTYPE;
      V_GROUP_ID             NUMBER;
      V_INTERFACE_RUN_ID     NUMBER;
      V_SOB_ID               NUMBER;
      V_CHART_OF_ACCOUNTS_ID NUMBER;
      V_OU_ID                NUMBER;
      V_COUNT                NUMBER;
      V_CROWCOUNT            NUMBER := 0;
      V_INT_STATUS           VARCHAR2(50);
      V_INT_MES              VARCHAR2(4000);
      V_INT_CODE             VARCHAR2(50);
      V_SEP                  VARCHAR2(200);
      V_REQ_ID               NUMBER;
      V_BASE_CURRENCY_CODE   VARCHAR2(15);
      V_CODE_COMBINATION_ID  NUMBER;
      V_CURRENCY_RATE        NUMBER;
      V_JE_SOURCE_NAME       VARCHAR2(25);
      V_REQUEST_FLAG         BOOLEAN;
      V_PHASE                VARCHAR2(30);
      V_STATUS               VARCHAR2(30);
      V_DEV_PHASE            VARCHAR2(30);
      V_DEV_STATUS           VARCHAR2(30);
      V_REQUEST_MESSAGE      VARCHAR2(2000);
      V_GL_STATUS_SUMMARY    VARCHAR2(1000);
      V_RETURN_CODE          VARCHAR2(1);
      CHECK_ERROR            EXCEPTION;
   BEGIN
      RETCODE := '0';
      -- 2026-08-14 codex: 业务校验/数据处理失败默认返回 1=警告，让并发请求显示警告而非正常完成；
      -- 系统级异常(WHEN OTHERS)仍返回 2=错误
      V_RETURN_CODE := '1';
      LOG('开始执行HEC总账日记账导入');

      -- 0.1 并发参数 P_ORG_ID 为组织 ID，接口表 OU_CODE 存公司短代码，先统一转换后再过滤
      IF P_ORG_ID IS NOT NULL THEN
         BEGIN
            SELECT HOU.SHORT_CODE
              INTO V_OU_SHORT_CODE
              FROM HR_OPERATING_UNITS HOU
             WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               V_INT_STATUS := 'ERROR';
               V_INT_MES    := '组织ID对应公司代码不存在，P_ORG_ID=' || P_ORG_ID;
               V_INT_CODE   := '3002';
               RAISE CHECK_ERROR;
         END;
      END IF;

      -- 1 初始化 GROUP_ID 和 INTERFACE_RUN_ID
      SELECT GL_INTERFACE_CONTROL_S.NEXTVAL INTO V_GROUP_ID FROM DUAL;
      SELECT GL_INTERFACE_CONTROL_S.NEXTVAL INTO V_INTERFACE_RUN_ID FROM DUAL;

      -- 2 标记本次处理的 PROCESS_GROUP_ID，便于后续精准更新状态
      UPDATE CUX_HEC_GL_INTERFACE GL
         SET GL.PROCESS_GROUP_ID  = V_GROUP_ID,
             GL.LAST_UPDATE_DATE  = SYSDATE,
             GL.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID
       WHERE GL.PROCESS_STATUS IN ('PENDING', 'NEW', 'ERROR')
         AND (GL.OU_CODE = V_OU_SHORT_CODE OR P_ORG_ID IS NULL)
         AND GL.PERIOD_NAME = P_PERIOD_NAME
         AND (GL.USER_JE_CATEGORY_NAME = P_USER_JE_CATEGORY_NAME OR P_USER_JE_CATEGORY_NAME IS NULL)
         AND (GL.CURRENCY_CODE = P_CURRENCY_CODE OR P_CURRENCY_CODE IS NULL)
         AND GL.USER_JE_SOURCE_NAME = P_SOURCE;
      COMMIT;

      FOR REC_DATA IN CUR_DATA
      LOOP
         LOG('----------导入单据【' || REC_DATA.REFERENCE10 || '】开始----------');
         BEGIN
            -- 3.1 验证 OU，获取 SOB_ID
            V_SEP := 'OU验证失败';
            BEGIN
               SELECT HOU.ORGANIZATION_ID,
                      HOU.SET_OF_BOOKS_ID
                 INTO V_OU_ID,
                      V_SOB_ID
                 FROM HR_OPERATING_UNITS HOU
                WHERE HOU.SHORT_CODE = TO_CHAR(REC_DATA.OU_CODE);
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  V_INT_STATUS := 'ERROR';
                  V_INT_MES    := 'OU_CODE验证失败，OU_CODE=' || REC_DATA.OU_CODE;
                  V_INT_CODE   := '3002';
                  RAISE CHECK_ERROR;
            END;

            -- 3.2 获取科目表 ID
            V_SEP := '获取科目表ID失败';
            SELECT SOB.CHART_OF_ACCOUNTS_ID
              INTO V_CHART_OF_ACCOUNTS_ID
              FROM GL_SETS_OF_BOOKS SOB
             WHERE SOB.SET_OF_BOOKS_ID = V_SOB_ID;

            -- 3.3 验证总账期间是否打开
            V_SEP   := '总帐日期不在开启的会计周期内';
            V_COUNT := 0;
            SELECT COUNT(1)
              INTO V_COUNT
              FROM APPS.GL_PERIOD_STATUSES GLPS
             WHERE GLPS.APPLICATION_ID = 101
               AND GLPS.SET_OF_BOOKS_ID = V_SOB_ID
               AND TRUNC(REC_DATA.ACCOUNTING_DATE) BETWEEN GLPS.START_DATE AND GLPS.END_DATE
               AND GLPS.CLOSING_STATUS = 'O'
               AND NVL(GLPS.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N';
            IF V_COUNT = 0 THEN
               V_INT_STATUS := 'ERROR';
               V_INT_MES    := '总帐日期不在开启的会计周期内，ACCOUNTING_DATE=' || REC_DATA.ACCOUNTING_DATE;
               V_INT_CODE   := '3003';
               RAISE CHECK_ERROR;
            END IF;

            -- 3.4 验证币种在 ERP 是否存在
            V_SEP   := '币种不存在ERP';
            V_COUNT := 0;
            SELECT COUNT(1)
              INTO V_COUNT
              FROM FND_CURRENCIES_VL
             WHERE NVL(START_DATE_ACTIVE, SYSDATE) <= SYSDATE
               AND SYSDATE <= NVL(END_DATE_ACTIVE, SYSDATE)
               AND CURRENCY_CODE = REC_DATA.CURRENCY_CODE;
            IF V_COUNT = 0 THEN
               V_INT_STATUS := 'ERROR';
               V_INT_MES    := '币种不存在于ERP，CURRENCY_CODE=' || REC_DATA.CURRENCY_CODE;
               V_INT_CODE   := '3005';
               RAISE CHECK_ERROR;
            END IF;

            -- 4 获取本位币并计算汇率
            V_SEP := '获取本位币或汇率失败';
            BEGIN
               SELECT SOB.CURRENCY_CODE
                 INTO V_BASE_CURRENCY_CODE
                 FROM GL_SETS_OF_BOOKS SOB
                WHERE SOB.SET_OF_BOOKS_ID = V_SOB_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_INT_STATUS := 'ERROR';
                  V_INT_MES    := '获取本位币失败，SOB_ID=' || V_SOB_ID;
                  V_INT_CODE   := '3006';
                  RAISE CHECK_ERROR;
            END;

            IF REC_DATA.CURRENCY_CODE = V_BASE_CURRENCY_CODE THEN
               -- 4.1 本位币，无需汇率转换
               V_CURRENCY_RATE := 1;
            ELSE
               -- 4.2 外币：优先使用来源提供的汇率
               IF REC_DATA.CURRENCY_CONVERSION_RATE IS NOT NULL
                  AND REC_DATA.CURRENCY_CONVERSION_RATE > 0 THEN
                  V_CURRENCY_RATE := REC_DATA.CURRENCY_CONVERSION_RATE;
               ELSE
                  -- 4.3 按汇率类型查找日汇率
                  BEGIN
                     SELECT T.CONVERSION_RATE
                       INTO V_CURRENCY_RATE
                       FROM APPS.GL_DAILY_RATES_V T
                      WHERE T.USER_CONVERSION_TYPE = NVL(REC_DATA.USER_CURRENCY_CONVERSION, 'Corporate')
                        AND T.FROM_CURRENCY = REC_DATA.CURRENCY_CODE
                        AND T.TO_CURRENCY = V_BASE_CURRENCY_CODE
                        AND T.CONVERSION_DATE = REC_DATA.ACCOUNTING_DATE;
                  EXCEPTION
                     WHEN OTHERS THEN
                        V_INT_STATUS := 'ERROR';
                        V_INT_MES    := '汇率查找失败，CURRENCY_CODE=' || REC_DATA.CURRENCY_CODE ||
                                       '，CONVERSION_TYPE=' || NVL(REC_DATA.USER_CURRENCY_CONVERSION, 'Corporate');
                        V_INT_CODE   := '3006';
                        RAISE CHECK_ERROR;
                  END;
               END IF;
            END IF;

            -- 5 验证科目组合，生成 CCID
            V_SEP := '验证科目组合失败';
            IF FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CREATE_COMBINATION',
                                             APPL_SHORT_NAME  => 'SQLGL',
                                             KEY_FLEX_CODE    => 'GL#',
                                             STRUCTURE_NUMBER => V_CHART_OF_ACCOUNTS_ID,
                                             CONCAT_SEGMENTS  => REC_DATA.CONCATENATED_SEGMENTS) THEN
               V_CODE_COMBINATION_ID := FND_FLEX_KEYVAL.COMBINATION_ID();
            ELSE
               V_INT_STATUS := 'ERROR';
               V_INT_MES    := '生成科目组合错误:' || FND_FLEX_KEYVAL.ERROR_MESSAGE() ||
                              '，CONCATENATED_SEGMENTS=' || REC_DATA.CONCATENATED_SEGMENTS;
               V_INT_CODE   := '3004';
               RAISE CHECK_ERROR;
            END IF;

            -- 6 组装 GL_INTERFACE 记录
            L_GL_INTERFACE := NULL;
            L_GL_INTERFACE.GROUP_ID                      := V_GROUP_ID;
            L_GL_INTERFACE.STATUS                        := 'NEW';
            L_GL_INTERFACE.SET_OF_BOOKS_ID               := V_SOB_ID;
            L_GL_INTERFACE.LEDGER_ID                     := V_SOB_ID;
            L_GL_INTERFACE.ACCOUNTING_DATE               := REC_DATA.ACCOUNTING_DATE;
            L_GL_INTERFACE.CURRENCY_CODE                 := REC_DATA.CURRENCY_CODE;
            L_GL_INTERFACE.ACTUAL_FLAG                   := 'A';
            L_GL_INTERFACE.USER_JE_CATEGORY_NAME         := REC_DATA.USER_JE_CATEGORY_NAME;
            L_GL_INTERFACE.USER_JE_SOURCE_NAME           := REC_DATA.USER_JE_SOURCE_NAME;
            L_GL_INTERFACE.PERIOD_NAME                   := REC_DATA.PERIOD_NAME;
            L_GL_INTERFACE.CHART_OF_ACCOUNTS_ID          := V_CHART_OF_ACCOUNTS_ID;
            L_GL_INTERFACE.CODE_COMBINATION_ID           := V_CODE_COMBINATION_ID;
            L_GL_INTERFACE.DATE_CREATED                  := SYSDATE;
            L_GL_INTERFACE.CREATED_BY                    := FND_GLOBAL.USER_ID;
            L_GL_INTERFACE.REFERENCE1                    := REC_DATA.REFERENCE1;
            L_GL_INTERFACE.REFERENCE2                    := REC_DATA.REFERENCE2;
            L_GL_INTERFACE.REFERENCE4                    := REC_DATA.REFERENCE4;
            -- 6.0 2026-08-27 echizen_hua: 日记账行说明修改为 REFERENCE10-DESCRIPTION 拼接并按 240 字节上限截断
            IF REC_DATA.REFERENCE10 IS NOT NULL AND REC_DATA.DESCRIPTION IS NOT NULL THEN
               L_GL_INTERFACE.REFERENCE10 := NORMALIZE_VARCHAR2_FIELD(REC_DATA.REFERENCE10 || '-' || REC_DATA.DESCRIPTION, 240);
            ELSE
               L_GL_INTERFACE.REFERENCE10 := NORMALIZE_VARCHAR2_FIELD(NVL(REC_DATA.REFERENCE10, REC_DATA.DESCRIPTION), 240);
            END IF;

            -- 6.1 汇率相关字段
            IF REC_DATA.CURRENCY_CODE = V_BASE_CURRENCY_CODE THEN
               L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := NULL;
               L_GL_INTERFACE.CURRENCY_CONVERSION_DATE      := NULL;
               L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := NULL;
            ELSE
               L_GL_INTERFACE.USER_CURRENCY_CONVERSION_TYPE := NVL(REC_DATA.USER_CURRENCY_CONVERSION, 'Corporate');
               L_GL_INTERFACE.CURRENCY_CONVERSION_DATE      := REC_DATA.ACCOUNTING_DATE;
               L_GL_INTERFACE.CURRENCY_CONVERSION_RATE      := V_CURRENCY_RATE;
            END IF;

            -- 7 根据 ENTERED_DR / ENTERED_CR 填充借方/贷方
            -- vinsion@2026-05-27 拆分：原 AMOUNT 正负判断逻辑改为直接使用 ENTERED_DR / ENTERED_CR
            IF REC_DATA.ENTERED_DR IS NOT NULL AND REC_DATA.ENTERED_DR > 0 THEN
               -- 7.1 借方行
               L_GL_INTERFACE.ENTERED_DR   := REC_DATA.ENTERED_DR;
               L_GL_INTERFACE.ACCOUNTED_DR := ROUND(REC_DATA.ENTERED_DR * V_CURRENCY_RATE, 2);
               L_GL_INTERFACE.ENTERED_CR   := 0;
               L_GL_INTERFACE.ACCOUNTED_CR := 0;
            ELSIF REC_DATA.ENTERED_CR IS NOT NULL AND REC_DATA.ENTERED_CR > 0 THEN
               -- 7.2 贷方行
               L_GL_INTERFACE.ENTERED_DR   := 0;
               L_GL_INTERFACE.ACCOUNTED_DR := 0;
               L_GL_INTERFACE.ENTERED_CR   := REC_DATA.ENTERED_CR;
               L_GL_INTERFACE.ACCOUNTED_CR := ROUND(REC_DATA.ENTERED_CR * V_CURRENCY_RATE, 2);
            ELSE
               -- 7.3 借方和贷方金额均为空或为0，跳过不插入 GL_INTERFACE
               LOG('ENTERED_DR和ENTERED_CR均为空或为0，跳过该行，INTERFACE_ID=' || REC_DATA.INTERFACE_ID);
               GOTO NEXT_ROW;
            END IF;

            LOG('插入数据到GL_INTERFACE，ENTERED_DR=' || REC_DATA.ENTERED_DR ||
                '，ENTERED_CR=' || REC_DATA.ENTERED_CR ||
                '，CCID=' || V_CODE_COMBINATION_ID);
            INSERT INTO GL_INTERFACE VALUES L_GL_INTERFACE;

            V_CROWCOUNT := V_CROWCOUNT + 1;
            LOG('----------导入单据【' || REC_DATA.REFERENCE10 || '】结束----------');
         END;

         <<NEXT_ROW>>
         NULL;
      END LOOP;

      -- 8 获取来源名称
      V_SEP := '获取来源失败';
      SELECT MAX(JES.JE_SOURCE_NAME)
        INTO V_JE_SOURCE_NAME
        FROM GL_JE_SOURCES_VL JES
       WHERE JES.USER_JE_SOURCE_NAME = P_SOURCE;

      -- vinsion@2026-05-26 新增：校验来源名称在 GL_JE_SOURCES 中是否存在
      IF V_JE_SOURCE_NAME IS NULL THEN
         V_INT_STATUS := 'ERROR';
         V_INT_MES    := '日记账来源在ERP中不存在，USER_JE_SOURCE_NAME=' || P_SOURCE;
         V_INT_CODE   := '3008';
         RAISE CHECK_ERROR;
      END IF;

      -- 9 插入 GL_INTERFACE_CONTROL 并提交 GLLEZL 请求
      IF V_CROWCOUNT >= 1 THEN
         V_SEP := '插入到GL_INTERFACE_CONTROL失败';
         INSERT INTO GL_INTERFACE_CONTROL
            (JE_SOURCE_NAME,
             GROUP_ID,
             INTERFACE_RUN_ID,
             SET_OF_BOOKS_ID,
             STATUS)
         VALUES
            (V_JE_SOURCE_NAME,
             V_GROUP_ID,
             V_INTERFACE_RUN_ID,
             V_SOB_ID,
             'S');
         COMMIT;

         -- 9.1 提交 GLLEZL 请求
         V_SEP := '提交GLLEZL请求失败';
         V_REQ_ID := FND_REQUEST.SUBMIT_REQUEST('SQLGL',
                                                  'GLLEZL',
                                                  '',
                                                  TO_CHAR(SYSDATE, 'YYYY/MM/DD HH24:MI:SS'),
                                                  FALSE,
                                                  V_INTERFACE_RUN_ID,
                                                  V_SOB_ID,
                                                  'N',
                                                  NULL,
                                                  NULL,
                                                  'N',
                                                  'O',
                                                  CHR(0));
         IF V_REQ_ID = 0 THEN
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := '提交GLLEZL请求失败，REQUEST_ID=0';
            V_INT_CODE   := '3009';
            RAISE CHECK_ERROR;
         END IF;
         COMMIT;
         LOG('提交GLLEZL请求成功，REQUEST_ID=' || V_REQ_ID);

         -- 9.2 等待 GLLEZL 子请求完成，避免未确认标准导入结果就回写 COMPLETE
         V_SEP := '等待GLLEZL请求完成失败';
         V_REQUEST_FLAG := FND_CONCURRENT.WAIT_FOR_REQUEST(REQUEST_ID => V_REQ_ID,
                                                           INTERVAL   => 5,
                                                           MAX_WAIT   => 0,
                                                           PHASE      => V_PHASE,
                                                           STATUS     => V_STATUS,
                                                           DEV_PHASE  => V_DEV_PHASE,
                                                           DEV_STATUS => V_DEV_STATUS,
                                                           MESSAGE    => V_REQUEST_MESSAGE);
         IF NOT V_REQUEST_FLAG THEN
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := 'GLLEZL请求未完成，REQUEST_ID=' || V_REQ_ID;
            V_INT_CODE   := '3010';
            V_RETURN_CODE := '2';
            RAISE CHECK_ERROR;
         END IF;

         -- 9.3 标准日记账导入必须正常完成；警告回写接口表 ERROR，同时并发返回 1=警告
         IF NVL(V_DEV_STATUS, 'ERROR') <> 'NORMAL' THEN
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := 'GLLEZL请求未正常完成，REQUEST_ID=' || V_REQ_ID ||
                            '，PHASE=' || V_DEV_PHASE ||
                            '，STATUS=' || V_DEV_STATUS ||
                            '，MESSAGE=' || SUBSTR(V_REQUEST_MESSAGE, 1, 1800);
            V_INT_CODE   := '3011';
            V_RETURN_CODE := CASE
                                WHEN V_DEV_STATUS = 'WARNING' THEN '1'
                                ELSE '2'
                             END;
            RAISE CHECK_ERROR;
         END IF;

         -- 9.4 再检查 GL_INTERFACE 是否仍存在本批残留记录；有残留通常表示标准导入失败或警告
         V_GL_STATUS_SUMMARY := NULL;
         SELECT LISTAGG(STATUS || '=' || CNT, '; ') WITHIN GROUP(ORDER BY STATUS)
           INTO V_GL_STATUS_SUMMARY
           FROM (SELECT GI.STATUS,
                        COUNT(*) CNT
                   FROM GL_INTERFACE GI
                  WHERE GI.GROUP_ID = V_GROUP_ID
                  GROUP BY GI.STATUS);

         IF V_GL_STATUS_SUMMARY IS NOT NULL THEN
            V_INT_STATUS := 'ERROR';
            V_INT_MES    := 'GLLEZL导入后GL_INTERFACE仍有残留，REQUEST_ID=' || V_REQ_ID ||
                            '，GL_INTERFACE_STATUS=' || V_GL_STATUS_SUMMARY;
            V_INT_CODE   := '3012';
            V_RETURN_CODE := '1';
            RAISE CHECK_ERROR;
         END IF;
      ELSE
         LOG('没有需要处理的数据');
      END IF;

      -- 10 更新 CUX_HEC_GL_INTERFACE 处理状态为 COMPLETE
      UPDATE CUX_HEC_GL_INTERFACE GL
         SET GL.PROCESS_STATUS   = 'COMPLETE',
             GL.PROCESS_DATE     = SYSDATE,
             GL.PROCESS_MESSAGE  = '导入成功，GLLEZL_REQUEST_ID=' || V_REQ_ID,
             GL.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
             GL.LAST_UPDATE_DATE = SYSDATE
       WHERE GL.PROCESS_GROUP_ID = V_GROUP_ID
         AND GL.PROCESS_STATUS IN ('PENDING', 'NEW', 'ERROR');
      COMMIT;

      LOG('结束执行HEC总账日记账导入，处理行数=' || V_CROWCOUNT);

   EXCEPTION
      WHEN CHECK_ERROR THEN
         V_CROWCOUNT := 0;
         ROLLBACK;
         -- 2026-08-14 codex: 返回警告状态并把具体业务错误写入并发请求错误缓冲
         RETCODE := NVL(V_RETURN_CODE, '1');
         ERRBUF  := V_INT_MES;
         LOG(ERRBUF);

         -- 更新接口表处理状态为 ERROR
         UPDATE CUX_HEC_GL_INTERFACE GL
            SET GL.PROCESS_STATUS   = 'ERROR',
                GL.PROCESS_DATE     = SYSDATE,
                GL.PROCESS_MESSAGE  = V_INT_MES,
                GL.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
                GL.LAST_UPDATE_DATE = SYSDATE
          WHERE GL.PROCESS_GROUP_ID = V_GROUP_ID
            AND GL.PROCESS_STATUS IN ('PENDING', 'NEW', 'ERROR');
         COMMIT;

      WHEN OTHERS THEN
         ROLLBACK;
         V_CROWCOUNT  := 0;
         RETCODE      := '2';
         ERRBUF       := '导入ERP接口表错误:' || V_SEP;
         V_INT_STATUS := 'ERROR';
         V_INT_MES    := '导入ERP接口表错误:' || V_SEP || '-SQLERRM:' || SQLERRM;
         LOG('导入ERP接口表错误,错误在:' || V_SEP || ', SQLERRM=' || SQLERRM);

         -- 更新接口表处理状态为 ERROR
         UPDATE CUX_HEC_GL_INTERFACE GL
            SET GL.PROCESS_STATUS   = 'ERROR',
                GL.PROCESS_DATE     = SYSDATE,
                GL.PROCESS_MESSAGE  = V_INT_MES,
                GL.LAST_UPDATED_BY  = FND_GLOBAL.USER_ID,
                GL.LAST_UPDATE_DATE = SYSDATE
          WHERE GL.PROCESS_GROUP_ID = V_GROUP_ID
            AND GL.PROCESS_STATUS IN ('PENDING', 'NEW', 'ERROR');
         COMMIT;
   END IMPORT_HEC_GL_INTERFACE;

END CUX_EMS_GL_IMPORT;
/
