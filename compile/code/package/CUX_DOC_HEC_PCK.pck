
  CREATE OR REPLACE PACKAGE "APPS"."CUX_DOC_HEC_PCK" IS
   /*===============================================================
     Program Name:   CUX_DOC_HEC_PCK
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   接收 HEC 单据并写入 ERP 中间表
     Parameters  :   无
     Return      :   无
     Description :
                  提供应付发票、预付款发票、发票核销和付款计划
                  四类 HEC 单据的接口接收入口。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-06-25   echizen_hua       返回消息按字节截断，避免中文多字节溢出
   ===============================================================*/

   /*===============================================================
     Program Name:   RECEIVE_REIMB_INVOICE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   HEC 应付发票单据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 应付发票 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收应付发票头行单据，写入
                  CUX_REIMB_INVOICE_H、CUX_REIMB_INVOICE_L。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RECEIVE_REIMB_INVOICE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   RECEIVE_PREPAY_INVOICE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   HEC 预付款发票单据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 预付款发票 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收预付款发票头行单据，写入
                  CUX_CHECKS_REQUEST_H、CUX_CHECKS_REQUEST_L。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RECEIVE_PREPAY_INVOICE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   RECEIVE_PREPAY_NUM_APPLY
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   HEC 发票核销信息接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 发票核销信息 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收发票核销信息，写入
                  CUX_ERP_PREPAY_NUM_APPLY；支持 DATA 数组多行接收，
                  并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-06   echizen_hua       Support DATA array batch receive
   ===============================================================*/
   FUNCTION RECEIVE_PREPAY_NUM_APPLY(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   RECEIVE_PAYMENT_SCHEDULES
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   HEC 付款计划信息接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 付款计划信息 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收付款计划信息，写入 CUX_PAYMENT_SCHEDULES；
                  支持 DATA 数组多行接收，并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-06   echizen_hua       Support DATA array batch receive
   ===============================================================*/
   FUNCTION RECEIVE_PAYMENT_SCHEDULES(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;
	
	 /*===============================================================
     Program Name:   RECEIVE_PREPAY_NUM_UPAPPLY
     Author      :   vinsion
     Created     :   2026-05-19
     Purpose     :   HEC 取消核销信息接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 取消核销信息 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收取消核销信息，写入 CUX_ERP_PREPAY_NUM_UPAPPLY；
                  支持 DATA 数组多行接收，并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-19   vinsion           Creation
   ===============================================================*/
   FUNCTION RECEIVE_PREPAY_NUM_UPAPPLY(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   RECEIVE_GL_INTERFACE
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   HEC 总账日记账接口数据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 日记账 JSON 数组请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收总账日记账数据，写入 CUX_HEC_GL_INTERFACE；
                  支持 JSON 数组多行接收，并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
     V1.1      2026-05-22   vinsion           新增 ATTRIBUTE_CATEGORY 和 ATTRIBUTE1-15 弹性域字段
   ===============================================================*/
   FUNCTION RECEIVE_GL_INTERFACE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

   /*===============================================================
     Program Name:   RECEIVE_CANCEL_INVOICE
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   HEC 取消应付发票单据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 取消发票 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  实时接收 HEC 取消发票请求，解析发票列表，完成参数校验与
                  EBS 环境初始化，调用 AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE
                  取消指定发票；支持 DATA 数组批量接收，并兼容单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
   ===============================================================*/
   FUNCTION RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL;

END CUX_DOC_HEC_PCK;
/


  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_DOC_HEC_PCK" IS
   /*===============================================================
     Program Name:   CUX_DOC_HEC_PCK
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   接收 HEC 单据并写入 ERP 中间表
     Parameters  :   无
     Return      :   无
     Description :
                  提供应付发票、预付款发票、发票核销和付款计划
                  四类 HEC 单据的接口接收入口。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-07-16   echizen_hua       预付款 REMARK 去分行并按字节截断
     V1.2      2026-07-17   echizen_hua       付款计划 DESCRIPTION 等字段去分行并按字节截断
     V1.3      2026-08-27   echizen_hua       总账日记账 DESCRIPTION 等字段清洗换行并按字节截断，根治 ORA-06502
   ===============================================================*/

   G_PKG_NAME   CONSTANT VARCHAR2(30) := 'CUX_DOC_HEC_PCK';
   G_SOURCE     CONSTANT VARCHAR2(30) := 'N_HEC';
   G_NEW_STATUS CONSTANT VARCHAR2(50) := 'NEW';
   G_MAX_RETURN_MSG_LEN CONSTANT PLS_INTEGER := 3500;
   -- 2026-07-16 echizen_hua: 预付款备注 REMARK 表字段 VARCHAR2(240 BYTE)，统一按字节清洗截断。
   G_REMARK_MAX_BYTES CONSTANT PLS_INTEGER := 240;
   -- 2026-07-23 echizen_hua: 核销/取消核销 BILL_TYPE 扩到 150 字节，兼容 HEC 单据类型+流程名。
   G_BILL_TYPE_MAX_BYTES CONSTANT PLS_INTEGER := 150;
   -- 2026-07-17 echizen_hua: 付款计划字符串字段按 CUX_PAYMENT_SCHEDULES 列字节上限清洗截断。
   G_PS_SOURCE_CODE_MAX_BYTES    CONSTANT PLS_INTEGER := 30;
   G_PS_SOURCE_ID_MAX_BYTES      CONSTANT PLS_INTEGER := 50;
   G_PS_EXPENSE_DOC_NUM_MAX_BYTES CONSTANT PLS_INTEGER := 200;
   G_PS_DESCRIPTION_MAX_BYTES    CONSTANT PLS_INTEGER := 240;
   G_PS_CURRENCY_CODE_MAX_BYTES  CONSTANT PLS_INTEGER := 15;
   G_PS_FLAG_MAX_BYTES           CONSTANT PLS_INTEGER := 2;
   G_PS_INT_STATUS_MAX_BYTES     CONSTANT PLS_INTEGER := 50;
   G_PS_PAYMENT_METHOD_MAX_BYTES CONSTANT PLS_INTEGER := 25;
   G_PS_ATTRIBUTE_MAX_BYTES      CONSTANT PLS_INTEGER := 150;
   G_PS_INT_MES_MAX_BYTES        CONSTANT PLS_INTEGER := 500;
   -- 2026-08-27 echizen_hua: 总账日记账字符串字段按 CUX_HEC_GL_INTERFACE 列字节上限清洗截断，根治 ORA-06502。
   G_GL_CURRENCY_CODE_MAX_BYTES   CONSTANT PLS_INTEGER := 15;
   G_GL_JE_CAT_NAME_MAX_BYTES     CONSTANT PLS_INTEGER := 25;
   G_GL_JE_SRC_NAME_MAX_BYTES     CONSTANT PLS_INTEGER := 25;
   G_GL_PERIOD_NAME_MAX_BYTES     CONSTANT PLS_INTEGER := 15;
   G_GL_CONCAT_SEGS_MAX_BYTES     CONSTANT PLS_INTEGER := 255;
   G_GL_REFERENCE1_MAX_BYTES      CONSTANT PLS_INTEGER := 100;
   G_GL_REFERENCE2_MAX_BYTES      CONSTANT PLS_INTEGER := 240;
   G_GL_REFERENCE4_MAX_BYTES      CONSTANT PLS_INTEGER := 100;
   G_GL_REFERENCE10_MAX_BYTES     CONSTANT PLS_INTEGER := 240;
   G_GL_USER_CURR_CONV_MAX_BYTES  CONSTANT PLS_INTEGER := 30;
   G_GL_DESCRIPTION_MAX_BYTES     CONSTANT PLS_INTEGER := 240;
   G_GL_SOURCE_CODE_MAX_BYTES     CONSTANT PLS_INTEGER := 30;
   G_GL_SOURCE_REF_MAX_BYTES      CONSTANT PLS_INTEGER := 100;
   G_GL_ATTR_CAT_MAX_BYTES        CONSTANT PLS_INTEGER := 30;
   G_GL_ATTRIBUTE_MAX_BYTES       CONSTANT PLS_INTEGER := 240;
   -- vinsion@2026-05-21 重构：日志记录改为调用 CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG 存表，
   --     移除 G_LOG_ID，接口级别日志统一通过 CUX_ERP_2_HEC_LOG 表记录。
   G_REQUEST_ID CONSTANT NUMBER := FND_GLOBAL.CONC_REQUEST_ID;

   TYPE T_REIMB_INVOICE_LINE_TBL IS TABLE OF CUX_REIMB_INVOICE_L%ROWTYPE INDEX BY PLS_INTEGER;
   TYPE T_PREPAY_INVOICE_LINE_TBL IS TABLE OF CUX_CHECKS_REQUEST_L%ROWTYPE INDEX BY PLS_INTEGER;
   TYPE T_PREPAY_NUM_APPLY_TBL IS TABLE OF CUX_ERP_PREPAY_NUM_APPLY%ROWTYPE INDEX BY PLS_INTEGER;
   TYPE T_PAYMENT_SCHEDULES_TBL IS TABLE OF CUX_PAYMENT_SCHEDULES%ROWTYPE INDEX BY PLS_INTEGER;
	 -- vinsion@2026-05-19 新增：取消核销记录表类型
	 TYPE T_PREPAY_NUM_UPAPPLY_TBL IS TABLE OF CUX_ERP_PREPAY_NUM_UPAPPLY%ROWTYPE INDEX BY PLS_INTEGER;
   -- vinsion@2026-05-22 新增：总账日记账接口记录表类型
   TYPE T_GL_INTERFACE_TBL IS TABLE OF CUX_HEC_GL_INTERFACE%ROWTYPE INDEX BY PLS_INTEGER;
   -- liguanghua@2026-09-01 新增：取消发票请求记录与表类型
   TYPE T_CANCEL_INVOICE_REC IS RECORD(
      COMPANY_CODE    VARCHAR2(100),
      INVOICE_NUMBER  VARCHAR2(100),
      EMPLOYEE_NUMBER VARCHAR2(100),
      CANCEL_DATE     DATE
   );
   TYPE T_CANCEL_INVOICE_TBL IS TABLE OF T_CANCEL_INVOICE_REC INDEX BY PLS_INTEGER;
   TYPE T_INDEX_MAP IS TABLE OF PLS_INTEGER INDEX BY PLS_INTEGER;
   TYPE T_VARCHAR_FLAG_MAP IS TABLE OF VARCHAR2(1) INDEX BY VARCHAR2(500);
   TYPE T_SEGMENT_VALUE_TBL IS TABLE OF VARCHAR2(150) INDEX BY PLS_INTEGER;

   /*===============================================================
     Program Name:   REPLACE_LINE_FEED
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   去掉字符串中的换行符
     Parameters  :
                  in   P_VARCHAR           -- 输入字符串

     Return      :   VARCHAR2              -- 去掉换行符后的字符串
     Description :
                  包体前置声明，供异常收口方法在正式实现前调用。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION REPLACE_LINE_FEED(P_VARCHAR IN VARCHAR2) RETURN VARCHAR2;

   /*===============================================================
     Program Name:   NORMALIZE_VARCHAR2_FIELD
     Author      :   echizen_hua
     Created     :   2026-07-16
     Purpose     :   清洗并按字节上限截断字符串字段
     Parameters  :
                  in   P_VALUE             -- 原始字符串
                  in   P_MAX_BYTES         -- 字段最大字节数
                  in   P_FIELD_NAME        -- 字段名，用于日志
                  in   P_LOG_FUNC          -- 调用来源方法名

     Return      :   VARCHAR2              -- 清洗并截断后的字符串
     Description :
                  包体前置声明，供预付款 REMARK 等字段在解析阶段调用。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-16   echizen_hua       Creation
   ===============================================================*/
   FUNCTION NORMALIZE_VARCHAR2_FIELD(P_VALUE      IN VARCHAR2,
                                     P_MAX_BYTES  IN PLS_INTEGER,
                                     P_FIELD_NAME IN VARCHAR2 DEFAULT NULL,
                                     P_LOG_FUNC   IN VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;

   /*===============================================================
     Program Name:   LOG_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   统一输出接口调试日志
     Parameters  :
                  in   P_MSG               -- 日志内容
                  in   P_FUNCTION_NAME     -- 当前方法名

     Return      :   无
     Description :
                  包体前置声明，供接收收口方法在正式实现前调用。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE LOG_MSG(P_MSG           IN VARCHAR2,
                     P_FUNCTION_NAME IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
     Program Name:   GET_USER_ID
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   获取当前 EBS 用户 ID
     Parameters  :   无
     Return      :   NUMBER                -- 当前用户 ID
     Description :
                  每次调用时动态读取 FND_GLOBAL.USER_ID，避免会话复用时审计用户串单。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_USER_ID RETURN NUMBER IS
   BEGIN
      RETURN FND_GLOBAL.USER_ID;
   END GET_USER_ID;

   /*===============================================================
     Program Name:   GET_LOGIN_ID
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   获取当前 EBS 登录 ID
     Parameters  :   无
     Return      :   NUMBER                -- 当前登录 ID
     Description :
                  每次调用时动态读取 FND_GLOBAL.LOGIN_ID，避免会话复用时审计登录信息串单。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_LOGIN_ID RETURN NUMBER IS
   BEGIN
      RETURN FND_GLOBAL.LOGIN_ID;
   END GET_LOGIN_ID;

   /*===============================================================
     Program Name:   APPEND_RETURN_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   追加返回消息并限制长度
     Parameters  :
                  in     P_MSG              -- 本次追加消息
                  in out X_RETURN_MESG      -- 汇总返回消息

     Return      :   无
     Description :
                  批量行校验可能产生大量错误，统一限制返回消息长度，
                  避免 VARCHAR2 溢出导致原业务错误被 ORA-06502 覆盖。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE APPEND_RETURN_MSG(P_MSG         IN VARCHAR2,
                               X_RETURN_MESG IN OUT VARCHAR2) IS
      -- 1.1 中文提示在字节语义数据库中超过 30 字节，放大缓冲区避免 ORA-06502。
      L_SUFFIX      CONSTANT VARCHAR2(100) := '...(错误信息过长，已截断)';
      L_CURRENT_MSG VARCHAR2(32767);
      L_APPEND_MSG   VARCHAR2(32767);
      L_AVAILABLE   PLS_INTEGER;

      FUNCTION SUBSTR_BY_BYTE_LIMIT(P_TEXT      IN VARCHAR2,
                                    P_MAX_BYTES IN PLS_INTEGER) RETURN VARCHAR2 IS
         L_RESULT VARCHAR2(32767);
      BEGIN
         IF P_TEXT IS NULL OR P_MAX_BYTES <= 0 THEN
            RETURN NULL;
         END IF;

         L_RESULT := SUBSTR(P_TEXT, 1, LEAST(LENGTH(P_TEXT), P_MAX_BYTES));

         WHILE L_RESULT IS NOT NULL
               AND LENGTHB(L_RESULT) > P_MAX_BYTES LOOP
            L_RESULT := SUBSTR(L_RESULT, 1, LENGTH(L_RESULT) - 1);
         END LOOP;

         RETURN L_RESULT;
      END SUBSTR_BY_BYTE_LIMIT;
   BEGIN
      IF P_MSG IS NULL THEN
         RETURN;
      END IF;

      -- 1.2 Oracle 中空字符串等同 NULL；返回消息按字节截断，避免中文多字节撑爆 VARCHAR2。
      L_CURRENT_MSG := X_RETURN_MESG;

      IF NVL(LENGTHB(L_CURRENT_MSG), 0) >= G_MAX_RETURN_MSG_LEN THEN
         RETURN;
      END IF;

      L_AVAILABLE := G_MAX_RETURN_MSG_LEN - NVL(LENGTHB(L_CURRENT_MSG), 0);

      IF LENGTHB(P_MSG) <= L_AVAILABLE THEN
         X_RETURN_MESG := L_CURRENT_MSG || P_MSG;
      ELSIF L_AVAILABLE > LENGTHB(L_SUFFIX) THEN
         L_APPEND_MSG := SUBSTR_BY_BYTE_LIMIT(P_MSG,
                                              L_AVAILABLE - LENGTHB(L_SUFFIX));
         X_RETURN_MESG := L_CURRENT_MSG || L_APPEND_MSG || L_SUFFIX;
      ELSE
         L_APPEND_MSG := SUBSTR_BY_BYTE_LIMIT(L_CURRENT_MSG,
                                              G_MAX_RETURN_MSG_LEN -
                                              LENGTHB(L_SUFFIX));
         X_RETURN_MESG := L_APPEND_MSG || L_SUFFIX;
      END IF;
   END APPEND_RETURN_MSG;

   /*===============================================================
     Program Name:   BUILD_EXCEPTION_RETURN_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   统一异常返回消息
     Parameters  :
                  in   P_API_NAME          -- 当前 API 名称

     Return      :   VARCHAR2              -- 对外返回消息
     Description :
                  对外接口不直接暴露完整 backtrace；业务类 -20xxx 异常保留
                  可读原因，系统异常只返回稳定提示，完整堆栈写日志。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION BUILD_EXCEPTION_RETURN_MSG(P_API_NAME IN VARCHAR2) RETURN VARCHAR2 IS
      L_SQLERRM VARCHAR2(4000) := REPLACE_LINE_FEED(SQLERRM);
   BEGIN
      IF SQLCODE BETWEEN -20999 AND -20000 THEN
         RETURN G_PKG_NAME || '.' || P_API_NAME || ':' ||
                REGEXP_REPLACE(L_SQLERRM, '^ORA-[0-9]+: ', '');
      END IF;

      RETURN G_PKG_NAME || '.' || P_API_NAME || ':系统异常，请联系ERP接口管理员，详细错误已记录日志';
   END BUILD_EXCEPTION_RETURN_MSG;

   /*===============================================================
     Program Name:   FINALIZE_RETURN
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   组装接口标准返回结果
     Parameters  :
                  in     P_RETURN_STATUS   -- 返回状态
                  in     P_RETURN_MESG     -- 返回消息
                  out    X_RESULT_TBL      -- 标准返回集合

     Return      :   无
     Description :
                  将处理状态和消息写入 CUX_REQUEST_RES_TBL 第一行返回给调用方。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE FINALIZE_RETURN(P_RETURN_STATUS IN VARCHAR2,
                             P_RETURN_MESG   IN VARCHAR2,
                             X_RESULT_TBL    OUT CUX_REQUEST_RES_TBL) IS
   BEGIN
      X_RESULT_TBL := CUX_REQUEST_RES_TBL();
      X_RESULT_TBL.EXTEND;
      X_RESULT_TBL(1) := CUX_REQUEST_RES_TYPE(RETURN_STATUS => P_RETURN_STATUS,
                                              RETURN_DATA   => REPLACE_LINE_FEED(P_RETURN_MESG));
   END FINALIZE_RETURN;

   /*===============================================================
     Program Name:   FINISH_RECEIVE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   统一完成接口返回和事务收口
     Parameters  :
                  in     P_API_NAME        -- 当前接口方法名
                  in     P_RETURN_STATUS   -- 返回状态
                  in     P_SOURCE_NUM      -- 来源单号
                  in     P_RETURN_MESG     -- 返回消息
                  out    X_RESULT_TBL      -- 标准返回集合

     Return      :   无
     Description :
                  按处理结果组装返回集合，并统一执行提交或回滚及结束日志记录。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE FINISH_RECEIVE(P_API_NAME      IN VARCHAR2,
                            P_RETURN_STATUS IN VARCHAR2,
                            P_SOURCE_NUM    IN VARCHAR2,
                            P_RETURN_MESG   IN VARCHAR2,
                            X_RESULT_TBL    OUT CUX_REQUEST_RES_TBL) IS
   BEGIN
      FINALIZE_RETURN(P_RETURN_STATUS => P_RETURN_STATUS,
                      P_RETURN_MESG   => P_RETURN_MESG,
                      X_RESULT_TBL    => X_RESULT_TBL);

      IF P_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         COMMIT;
      ELSE
         ROLLBACK;
      END IF;

      LOG_MSG(P_API_NAME || ' 结束处理，状态=' || P_RETURN_STATUS ||
              ', 来源单号=' || P_SOURCE_NUM,
              P_API_NAME);
   END FINISH_RECEIVE;

   /*===============================================================
     Program Name:   LOG_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   统一输出调试日志
     Parameters  :
                  in   P_MSG               -- 日志内容

     Return      :   无
     Description :
                  改为调用 CUX_ERP_2_HEC_PUB.PUT_LOG 输出调试日志，
                  接口级结构化日志由 INIT_LOG_REC / HANDLE_SUCCESS / HANDLE_EXCEPTION 统一闭环。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     -- vinsion@2026-05-21 改为调用 CUX_ERP_2_HEC_PUB.PUT_LOG
     V1.1      2026-05-21   vinsion           改为调用 CUX_ERP_2_HEC_PUB.PUT_LOG
   ===============================================================*/
   PROCEDURE LOG_MSG(P_MSG           IN VARCHAR2,
                     P_FUNCTION_NAME IN VARCHAR2 DEFAULT NULL) IS
   BEGIN
      CUX_ERP_2_HEC_PUB.PUT_LOG(G_PKG_NAME || '.' || NVL(P_FUNCTION_NAME, 'UNKNOWN') || ': ' || P_MSG);
   EXCEPTION
      WHEN OTHERS THEN
         DBMS_OUTPUT.PUT_LINE('LOG_MSG失败: ' || G_PKG_NAME || '.' ||
                              NVL(P_FUNCTION_NAME, 'UNKNOWN') || ' - ' ||
                              P_MSG || ', ERR=' || SQLERRM);
   END LOG_MSG;

   /*===============================================================
     Program Name:   INIT_LOG_REC
     Author      :   vinsion
     Created     :   2026-05-21
     Purpose     :   初始化接口日志
     Parameters  :
                   in   P_API_NAME          -- 接口名称
                   in   P_REQ_MSG           -- 请求报文
                   in   P_SOURCE_CODE       -- 来源编码
                   out  P_LOG_REC           -- 日志记录
     Return      :   无
     Description :
                   参考 CUX_DATABASE_HEC_PKG_V2.INIT_LOG_REC 实现，
                   统一初始化日志记录并插入 CUX_ERP_2_HEC_LOG 表。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-21   vinsion           Creation
   ===============================================================*/
   PROCEDURE INIT_LOG_REC(P_API_NAME    IN VARCHAR2,
                          P_REQ_MSG     IN CLOB,
                          P_SOURCE_CODE IN VARCHAR2,
                          P_LOG_REC     OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE) IS
   BEGIN
      -- 1 填充接口日志字段
      P_LOG_REC.PACKAGE_NAME  := G_PKG_NAME;
      -- 2 填充接口日志字段
      P_LOG_REC.FUNCTION_NAME := P_API_NAME;
      -- 3 填充接口日志字段
      P_LOG_REC.REQ_MSG       := P_REQ_MSG;
      -- 4 填充接口日志字段
      P_LOG_REC.STATUS        := 'R';
      -- 5 填充接口日志字段
      P_LOG_REC.SOURCE_CODE   := P_SOURCE_CODE;
      -- 6 填充接口日志字段
      P_LOG_REC.REQUEST_ID    := G_REQUEST_ID;
      -- 7 写入接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'INSERT');
   END INIT_LOG_REC;

   /*===============================================================
     Program Name:   HANDLE_SUCCESS
     Author      :   vinsion
     Created     :   2026-05-21
     Purpose     :   成功结果统一收口
     Parameters  :
                   in out P_LOG_REC         -- 日志记录
                   in     P_RETURN_DATA     -- 返回数据
     Return      :   无
     Description :
                   统一回写成功日志，更新 CUX_ERP_2_HEC_LOG 表状态为成功。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-21   vinsion           Creation
   ===============================================================*/
   PROCEDURE HANDLE_SUCCESS(P_LOG_REC     IN OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE,
                            P_RETURN_DATA IN VARCHAR2) IS
   BEGIN
      -- 1 填充接口日志字段
      P_LOG_REC.RET_MSG := P_RETURN_DATA;
      -- 2 填充接口日志字段
      P_LOG_REC.STATUS  := FND_API.G_RET_STS_SUCCESS;
      -- 3 填充接口日志字段
      P_LOG_REC.ERR_MSG := NULL;
      -- 4 更新接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');
   END HANDLE_SUCCESS;

   /*===============================================================
     Program Name:   HANDLE_EXCEPTION
     Author      :   vinsion
     Created     :   2026-05-21
     Purpose     :   异常结果统一收口
     Parameters  :
                   in out P_LOG_REC         -- 日志记录
                   in     P_RETURN_STATUS   -- 返回状态
                   in     P_RETURN_MESG     -- 返回消息
     Return      :   无
     Description :
                   统一处理异常日志，更新 CUX_ERP_2_HEC_LOG 表状态和错误信息。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-21   vinsion           Creation
   ===============================================================*/
   PROCEDURE HANDLE_EXCEPTION(P_LOG_REC       IN OUT NOCOPY CUX_ERP_2_HEC_LOG%ROWTYPE,
                              P_RETURN_STATUS IN VARCHAR2,
                              P_RETURN_MESG   IN VARCHAR2) IS
   BEGIN
      -- 1 填充接口日志字段
      P_LOG_REC.RET_MSG := '{"RETURN_STATUS":"' || REPLACE_LINE_FEED(P_RETURN_STATUS) ||
                           '","RETURN_DATA":"' || REPLACE_LINE_FEED(P_RETURN_MESG) || '"}';
      -- 2 填充接口日志字段
      P_LOG_REC.STATUS := P_RETURN_STATUS;
      -- 3 填充接口日志字段
      P_LOG_REC.ERR_MSG := SUBSTR(P_RETURN_MESG, 1, 2000);
      -- 4 更新接口日志
      CUX_ERP_2_HEC_PUB.INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG => P_LOG_REC,
                                          P_OPERATE_CODE      => 'UPDATE');
   END HANDLE_EXCEPTION;

   /*===============================================================
     Program Name:   REPLACE_LINE_FEED
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   去掉换行符
     Parameters  :
                  in   P_VARCHAR           -- 输入字符串

     Return      :   VARCHAR2              -- 去掉换行符后的字符串
     Description :
                  统一清洗返回报文中的回车和换行。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION REPLACE_LINE_FEED(P_VARCHAR IN VARCHAR2) RETURN VARCHAR2 IS
   BEGIN
      RETURN REPLACE(REPLACE(P_VARCHAR, CHR(10), ''), CHR(13), '');
   END REPLACE_LINE_FEED;

   /*===============================================================
     Program Name:   NORMALIZE_VARCHAR2_FIELD
     Author      :   echizen_hua
     Created     :   2026-07-16
     Purpose     :   清洗并按字节上限截断字符串字段
     Parameters  :
                  in   P_VALUE             -- 原始字符串
                  in   P_MAX_BYTES         -- 字段最大字节数
                  in   P_FIELD_NAME        -- 字段名，用于日志
                  in   P_LOG_FUNC          -- 调用来源方法名

     Return      :   VARCHAR2              -- 清洗并截断后的字符串
     Description :
                  先去掉回车/换行，再按表字段字节上限截断，避免中文多字节
                  写入 VARCHAR2(BYTE) 列时触发 ORA-06502/ORA-12899。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-16   echizen_hua       Creation
   ===============================================================*/
   FUNCTION NORMALIZE_VARCHAR2_FIELD(P_VALUE      IN VARCHAR2,
                                     P_MAX_BYTES  IN PLS_INTEGER,
                                     P_FIELD_NAME IN VARCHAR2 DEFAULT NULL,
                                     P_LOG_FUNC   IN VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
      L_VALUE      VARCHAR2(32767);
      L_RESULT     VARCHAR2(32767);
      L_RAW_LENB   PLS_INTEGER;
      L_HAS_BREAK  BOOLEAN := FALSE;
      L_LOG_FUNC   VARCHAR2(100) := NVL(P_LOG_FUNC, 'NORMALIZE_VARCHAR2_FIELD');
      L_FIELD_NAME VARCHAR2(100) := NVL(P_FIELD_NAME, 'VARCHAR2');
   BEGIN
      -- 1.1 空值直接返回，不做额外处理。
      IF P_VALUE IS NULL THEN
         RETURN NULL;
      END IF;

      -- 1.2 先去掉分行字符（回车/换行），再进入长度截断。
      IF INSTR(P_VALUE, CHR(10)) > 0 OR INSTR(P_VALUE, CHR(13)) > 0 THEN
         L_HAS_BREAK := TRUE;
      END IF;
      L_VALUE := REPLACE_LINE_FEED(P_VALUE);

      IF L_HAS_BREAK THEN
         LOG_MSG('字段[' || L_FIELD_NAME || ']已去掉分行字符，清洗前字节=' ||
                 NVL(TO_CHAR(LENGTHB(P_VALUE)), 'NULL') || '，清洗后字节=' ||
                 NVL(TO_CHAR(LENGTHB(L_VALUE)), 'NULL'),
                 L_LOG_FUNC);
      END IF;

      -- 1.3 未配置上限或未超长时原样返回清洗结果。
      IF P_MAX_BYTES IS NULL OR P_MAX_BYTES <= 0 THEN
         RETURN L_VALUE;
      END IF;

      L_RAW_LENB := NVL(LENGTHB(L_VALUE), 0);
      IF L_RAW_LENB <= P_MAX_BYTES THEN
         RETURN L_VALUE;
      END IF;

      -- 1.4 按字符逐步回退，确保最终字节数不超过字段上限，避免半个中文。
      L_RESULT := SUBSTR(L_VALUE, 1, LEAST(LENGTH(L_VALUE), P_MAX_BYTES));
      WHILE L_RESULT IS NOT NULL AND LENGTHB(L_RESULT) > P_MAX_BYTES LOOP
         L_RESULT := SUBSTR(L_RESULT, 1, LENGTH(L_RESULT) - 1);
      END LOOP;

      LOG_MSG('字段[' || L_FIELD_NAME || ']超长已按字节截断，原字节=' || L_RAW_LENB ||
              '，上限=' || P_MAX_BYTES || '，截断后字节=' ||
              NVL(TO_CHAR(LENGTHB(L_RESULT)), 'NULL'),
              L_LOG_FUNC);
      RETURN L_RESULT;
   END NORMALIZE_VARCHAR2_FIELD;


   /*===============================================================
     Program Name:   IS_YT_DOC_NUM
     Author      :   echizen_hua
     Created     :   2026-07-22
     Purpose     :   判断单据号是否为 YT 前缀
     Parameters  :
                  in   P_DOC_NUM           -- 发票号/费用单号

     Return      :   BOOLEAN               -- TRUE=YT 前缀单据
     Description :
                  按 UPPER(TRIM(单号)) LIKE YT% 识别；空值返回 FALSE。
                  仅用于接收层对 YT 发票的局部口径例外，不改变非 YT 逻辑。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-22   echizen_hua       Creation
   ===============================================================*/
   FUNCTION IS_YT_DOC_NUM(P_DOC_NUM IN VARCHAR2) RETURN BOOLEAN IS
   BEGIN
      -- 1. 空单号不视为 YT，避免误跳过必填校验。
      IF P_DOC_NUM IS NULL OR TRIM(P_DOC_NUM) IS NULL THEN
         RETURN FALSE;
      END IF;

      -- 1.1 去空格后按 YT 前缀匹配，大小写不敏感。
      RETURN UPPER(TRIM(P_DOC_NUM)) LIKE 'YT%';
   END IS_YT_DOC_NUM;
   /*===============================================================
     Program Name:   GET_DATE_VALUE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   从 JSON 中读取日期字段
     Parameters  :
                  in   P_JSON_DATA         -- JSON 对象
                  in   P_KEY               -- 字段名

     Return      :   DATE                  -- 解析后的日期
     Description :
                  支持 YYYY-MM-DD HH24:MI:SS 和 YYYY-MM-DD 两种常见入参格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION GET_DATE_VALUE(P_JSON_DATA IN JSON,
                           P_KEY       IN VARCHAR2) RETURN DATE IS
      L_DATE_TEXT     VARCHAR2(50);
      L_DATE_TEXT_RAW VARCHAR2(50);
   BEGIN
      L_DATE_TEXT     := JSON_EXT.GET_STRING(P_JSON_DATA, P_KEY);
      L_DATE_TEXT_RAW := L_DATE_TEXT;

      IF L_DATE_TEXT IS NULL THEN
         RETURN NULL;
      END IF;

      BEGIN
         RETURN TO_DATE(L_DATE_TEXT, 'FXYYYY-MM-DD HH24:MI:SS');
      EXCEPTION
         WHEN OTHERS THEN
            BEGIN
               RETURN TO_DATE(L_DATE_TEXT, 'FXYYYY-MM-DD');
            EXCEPTION
               WHEN OTHERS THEN
                  LOG_MSG('日期格式无法识别: KEY=' || P_KEY || ', 原始值=' || L_DATE_TEXT_RAW, 'GET_DATE_VALUE');
                  RAISE_APPLICATION_ERROR(-20001,
                                          '字段【' || P_KEY || '】日期格式错误，当前值=' ||
                                          L_DATE_TEXT_RAW ||
                                          '，支持 YYYY-MM-DD 或 YYYY-MM-DD HH24:MI:SS');
            END;
      END;
   END GET_DATE_VALUE;

   /*===============================================================
     Program Name:   GET_NUMBER_VALUE
     Author      :   echizen_hua
     Created     :   2026-05-06
     Purpose     :   从 JSON 中读取数字字段
     Parameters  :
                  in   P_JSON_DATA         -- JSON 对象
                  in   P_KEY               -- 字段名

     Return      :   NUMBER                -- 解析后的数字
     Description :
                  接口入参统一按字符串传递，数字字段先读取原始文本并校验格式，
                  再按文本转换为 NUMBER，避免字符串数字被 JSON number 读取为空。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-06   echizen_hua       Creation
     V1.1      2026-06-11   echizen_hua       接口数字字段统一按字符串解析，不再依赖 JSON number 类型
     V1.2      2026-07-31   echizen_hua       字符串形式取不到时回退按 JSON number 解析，兼容上游直传数字
   ===============================================================*/
   FUNCTION GET_NUMBER_VALUE(P_JSON_DATA IN JSON,
                             P_KEY       IN VARCHAR2) RETURN NUMBER IS
      L_NUMBER_TEXT     VARCHAR2(200);
      L_NUMBER_TEXT_RAW VARCHAR2(200);
      L_JSON_NUMBER     NUMBER;
   BEGIN
      L_NUMBER_TEXT     := JSON_EXT.GET_STRING(P_JSON_DATA, P_KEY);
      L_NUMBER_TEXT_RAW := L_NUMBER_TEXT;

      IF L_NUMBER_TEXT IS NULL THEN
         -- 1.1 兼容上游直传 JSON number：GET_STRING 只识别字符串形式，遇到 "OU_CODE":102
         --     这类 number 会返回 NULL，此时按 number 类型再读一次，避免被误判为空值。
         BEGIN
            L_JSON_NUMBER := JSON_EXT.GET_NUMBER(P_JSON_DATA, P_KEY);
         EXCEPTION
            WHEN OTHERS THEN
               L_JSON_NUMBER := NULL;
         END;

         IF L_JSON_NUMBER IS NOT NULL THEN
            RETURN L_JSON_NUMBER;
         END IF;

         -- 1.2 字段缺失、空字符串且非 JSON number 时返回 NULL，由后续必填校验决定是否报错。
         RETURN NULL;
      END IF;

      L_NUMBER_TEXT := TRIM(L_NUMBER_TEXT);

      -- 1.3 校验数字字段文本格式，支持正负号、小数和科学计数法，非法文本返回明确字段错误。
      IF NOT REGEXP_LIKE(L_NUMBER_TEXT,
                         '^[+-]?(([[:digit:]]+(\.[[:digit:]]*)?)|(\.[[:digit:]]+))([eE][+-]?[[:digit:]]+)?$') THEN
         LOG_MSG('数字格式无法识别: KEY=' || P_KEY || ', 原始值=' ||
                 L_NUMBER_TEXT_RAW, 'GET_NUMBER_VALUE');
         RAISE_APPLICATION_ERROR(-20002,
                                 '字段【' || P_KEY || '】数字格式错误，当前值=' ||
                                 L_NUMBER_TEXT_RAW || '，请传入合法数字');
      END IF;

      BEGIN
         -- 1.4 字符串形式校验通过后按文本转换，避免字符串数字被 JSON number 读取为空。
         RETURN TO_NUMBER(L_NUMBER_TEXT);
      EXCEPTION
         WHEN OTHERS THEN
            LOG_MSG('数字解析失败: KEY=' || P_KEY || ', 原始值=' ||
                    L_NUMBER_TEXT_RAW || ', ERR=' || SQLERRM, 'GET_NUMBER_VALUE');
            RAISE_APPLICATION_ERROR(-20002,
                                    '字段【' || P_KEY || '】数字格式错误，当前值=' ||
                                    L_NUMBER_TEXT_RAW || '，请传入合法数字');
      END;
   END GET_NUMBER_VALUE;

   /*===============================================================
     Program Name:   ADD_REQUIRED_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   统一必填校验（合并原 ADD_REQUIRED_TEXT/NUMBER/DATE_MSG）
     Parameters  :
                  in     P_VALUE           -- 待校验值（VARCHAR2/NUMBER/DATE 均可隐式转换）
                  in     P_FIELD_NAME      -- 字段名
                  in out X_RETURN_MESG     -- 返回错误信息

     Return      :   无
     Description :
                  统一拼接必填字段缺失提示，合并原三个类型各异的校验方法。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE ADD_REQUIRED_MSG(P_VALUE       IN VARCHAR2,
                              P_FIELD_NAME  IN VARCHAR2,
                              X_RETURN_MESG IN OUT VARCHAR2) IS
   BEGIN
      IF P_VALUE IS NULL OR TRIM(P_VALUE) IS NULL THEN
         APPEND_RETURN_MSG('字段【' || P_FIELD_NAME || '】不能为空;', X_RETURN_MESG);
      END IF;
   END ADD_REQUIRED_MSG;

   /*===============================================================
     Program Name:   ADD_REQUIRED_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   校验数字类型必填字段
     Parameters  :
                  in     P_VALUE           -- 待校验数字值
                  in     P_FIELD_NAME      -- 字段名
                  in out X_RETURN_MESG     -- 返回错误信息

     Return      :   无
     Description :
                  对 NUMBER 字段进行空值校验，并追加统一必填错误提示。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE ADD_REQUIRED_MSG(P_VALUE       IN NUMBER,
                              P_FIELD_NAME  IN VARCHAR2,
                              X_RETURN_MESG IN OUT VARCHAR2) IS
   BEGIN
      IF P_VALUE IS NULL THEN
         APPEND_RETURN_MSG('字段【' || P_FIELD_NAME || '】不能为空;', X_RETURN_MESG);
      END IF;
   END ADD_REQUIRED_MSG;

   /*===============================================================
     Program Name:   ADD_REQUIRED_MSG
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   校验日期类型必填字段
     Parameters  :
                  in     P_VALUE           -- 待校验日期值
                  in     P_FIELD_NAME      -- 字段名
                  in out X_RETURN_MESG     -- 返回错误信息

     Return      :   无
     Description :
                  对 DATE 字段进行空值校验，并追加统一必填错误提示。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE ADD_REQUIRED_MSG(P_VALUE       IN DATE,
                              P_FIELD_NAME  IN VARCHAR2,
                              X_RETURN_MESG IN OUT VARCHAR2) IS
   BEGIN
      IF P_VALUE IS NULL THEN
         APPEND_RETURN_MSG('字段【' || P_FIELD_NAME || '】不能为空;', X_RETURN_MESG);
      END IF;
   END ADD_REQUIRED_MSG;

   /*===============================================================
     Program Name:   VALIDATE_REIMB_INVOICE_MASTER
     Author      :   echizen_hua
     Created     :   2026-06-12
     Purpose     :   校验应付发票头业务主数据
     Parameters  :
                  in     P_HEADER_REC      -- 应付发票头记录
                  in out X_RETURN_MESG     -- 返回消息
     Return      :   无
     Description :
                  按 HEC 接收要求前置校验供应商、发票类型、公司、
                  供应商地点、收款户名账号和银行分行信息，避免无效
                  主数据进入中间表后才在处理包失败。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-12   echizen_hua       Creation
     V1.1      2026-06-12   echizen_hua       VENDOR_NUM 必填及有效性校验
     V1.2      2026-06-27   echizen_hua       员工场景同步校验员工编号 VENDOR_NUM
     V1.3      2026-07-08   echizen_hua       银行分行按支行编码校验，不依赖银行账号主数据
     V1.4      2026-07-09   echizen_hua       供应商收款方户名必填，支行号不再必填
     V1.5      2026-07-10   echizen_hua       对私发票未回填银行 Party ID 时拒绝接收
     V1.6      2026-07-22   echizen_hua       YT 前缀发票不强制 OPP 收款方字段
   ===============================================================*/
   PROCEDURE VALIDATE_REIMB_INVOICE_MASTER(P_HEADER_REC  IN CUX_REIMB_INVOICE_H%ROWTYPE,
                                           X_RETURN_MESG IN OUT VARCHAR2) IS
      L_VENDOR_ID           PO_VENDORS.VENDOR_ID%TYPE;
      L_VENDOR_TYPE_CODE    PO_VENDORS.VENDOR_TYPE_LOOKUP_CODE%TYPE;
      L_IS_EMPLOYEE_VENDOR  BOOLEAN := FALSE;
      L_VENDOR_COUNT        NUMBER := 0;
      L_ORG_ID              HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
      L_ORG_COUNT           NUMBER := 0;
      L_VENDOR_SITE_COUNT   NUMBER := 0;
      L_BANK_COUNT          NUMBER := 0;
      L_BRANCH_COUNT        NUMBER := 0;
      L_BRANCH_NUMBER_COUNT NUMBER := 0;
      L_BANK_MATCH_COUNT    NUMBER := 0;
   BEGIN
      LOG_MSG('开始校验应付发票头业务主数据，INVOICE_INTERFACE_ID=' ||
              P_HEADER_REC.INVOICE_INTERFACE_ID,
              'VALIDATE_REIMB_INVOICE_MASTER');

      -- 1. ATTRIBUTE12=0 表示员工，ATTRIBUTE12=1 表示供应商；VENDOR_NUM 在员工场景为员工编号，在供应商场景为供应商编码。
      L_IS_EMPLOYEE_VENDOR := NVL(TRIM(P_HEADER_REC.ATTRIBUTE12), '#') = '0';

      -- 1.1 全场景强制校验 HEC 应付发票头业务字段必填，补齐表约束之外的接收要求。
      -- 1.2 员工场景必须传员工编号 VENDOR_NUM，供应商场景必须传供应商编码 VENDOR_NUM。
      IF L_IS_EMPLOYEE_VENDOR THEN
         ADD_REQUIRED_MSG(P_HEADER_REC.VENDOR_NUM, 'VENDOR_NUM(员工编号)', X_RETURN_MESG);
      ELSIF NVL(TRIM(P_HEADER_REC.ATTRIBUTE12), '#') = '1' THEN
         ADD_REQUIRED_MSG(P_HEADER_REC.VENDOR_NUM, 'VENDOR_NUM', X_RETURN_MESG);
      END IF;
      -- 1.3 YT 前缀发票不强制收款方户名/账号，非 YT 保持原必填口径。
      IF IS_YT_DOC_NUM(P_HEADER_REC.INVOICE_NUM) THEN
         LOG_MSG('YT 前缀发票跳过 OPP_NAME/OPP_ACCOUNT_CODE/OPP_ACCOUNT_NAME 必填校验，INVOICE_NUM=' ||
                 P_HEADER_REC.INVOICE_NUM,
                 'VALIDATE_REIMB_INVOICE_MASTER');
      ELSE
         ADD_REQUIRED_MSG(P_HEADER_REC.OPP_NAME, 'OPP_NAME', X_RETURN_MESG);
         IF NOT L_IS_EMPLOYEE_VENDOR THEN
            ADD_REQUIRED_MSG(P_HEADER_REC.OPP_ACCOUNT_CODE, 'OPP_ACCOUNT_CODE', X_RETURN_MESG);
            ADD_REQUIRED_MSG(P_HEADER_REC.OPP_ACCOUNT_NAME, 'OPP_ACCOUNT_NAME', X_RETURN_MESG);
         END IF;
      END IF;

      -- 2. 校验发票类型白名单，口径限定为 HEC 当前允许接收的三类 AP 发票类型。
      IF P_HEADER_REC.INVOICE_TYPE_LOOKUP_CODE IS NOT NULL
         AND UPPER(TRIM(P_HEADER_REC.INVOICE_TYPE_LOOKUP_CODE)) NOT IN
             ('MIXED', 'EXPENSE REPORT', 'CREDIT') THEN
         APPEND_RETURN_MSG('字段【INVOICE_TYPE_LOOKUP_CODE】取值无效，当前值=' ||
                           P_HEADER_REC.INVOICE_TYPE_LOOKUP_CODE ||
                           '，允许值为 MIXED、EXPENSE REPORT、CREDIT;',
                           X_RETURN_MESG);
      END IF;

      -- 3. 校验供应商编码存在且当前有效；如已回填 VENDOR_ID，同时校验编码与 ID 一致。
      -- 3.1 供应商编码有效性校验仅在 ATTRIBUTE12='1'（供应商）时执行，员工场景跳过。
      IF P_HEADER_REC.VENDOR_NUM IS NOT NULL
         AND NVL(TRIM(P_HEADER_REC.ATTRIBUTE12), '#') = '1' THEN
         SELECT COUNT(DISTINCT PV.VENDOR_ID),
                MAX(PV.VENDOR_ID),
                MAX(PV.VENDOR_TYPE_LOOKUP_CODE)
           INTO L_VENDOR_COUNT,
                L_VENDOR_ID,
                L_VENDOR_TYPE_CODE
           FROM PO_VENDORS PV
          WHERE PV.SEGMENT1 = P_HEADER_REC.VENDOR_NUM
            AND NVL(PV.ENABLED_FLAG, 'Y') = 'Y'
            AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(PV.START_DATE_ACTIVE), TRUNC(SYSDATE))
                                   AND NVL(TRUNC(PV.END_DATE_ACTIVE), TRUNC(SYSDATE));

         IF L_VENDOR_COUNT = 0 THEN
            APPEND_RETURN_MSG('供应商编码【VENDOR_NUM=' ||
                              P_HEADER_REC.VENDOR_NUM || '】不存在或已失效;',
                              X_RETURN_MESG);
         ELSIF L_VENDOR_COUNT > 1 THEN
            APPEND_RETURN_MSG('供应商编码【VENDOR_NUM=' ||
                              P_HEADER_REC.VENDOR_NUM || '】匹配到多个有效供应商;',
                              X_RETURN_MESG);
         ELSIF P_HEADER_REC.VENDOR_ID IS NOT NULL
               AND P_HEADER_REC.VENDOR_ID <> L_VENDOR_ID THEN
            APPEND_RETURN_MSG('供应商编码【VENDOR_NUM=' ||
                              P_HEADER_REC.VENDOR_NUM ||
                              '】与 VENDOR_ID=' || P_HEADER_REC.VENDOR_ID ||
                              '不匹配;',
                              X_RETURN_MESG);
         END IF;
      END IF;

      -- 3.1 非员工供应商必须在接收侧提供或回填供应商地点；员工场景由处理包按 OFFICE 补齐地点。
      IF NOT L_IS_EMPLOYEE_VENDOR THEN
         ADD_REQUIRED_MSG(P_HEADER_REC.VENDOR_SITE_ID, 'VENDOR_SITE_ID', X_RETURN_MESG);
      END IF;

      -- 4. 校验公司编码存在且当前有效；ORG_ID 在当前中间表中保存 HR_OPERATING_UNITS.SHORT_CODE。
      IF P_HEADER_REC.ORG_ID IS NOT NULL THEN
         SELECT COUNT(DISTINCT HOU.ORGANIZATION_ID),
                MAX(HOU.ORGANIZATION_ID)
           INTO L_ORG_COUNT,
                L_ORG_ID
           FROM HR_OPERATING_UNITS HOU
          WHERE CASE
                   WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN
                    TO_NUMBER(HOU.SHORT_CODE)
                END = P_HEADER_REC.ORG_ID
            AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(HOU.DATE_FROM), TRUNC(SYSDATE))
                                   AND NVL(TRUNC(HOU.DATE_TO), TRUNC(SYSDATE));

         IF L_ORG_COUNT = 0 THEN
            APPEND_RETURN_MSG('公司编码【ORG_ID=' || P_HEADER_REC.ORG_ID ||
                              '】不存在或已失效;',
                              X_RETURN_MESG);
         ELSIF L_ORG_COUNT > 1 THEN
            APPEND_RETURN_MSG('公司编码【ORG_ID=' || P_HEADER_REC.ORG_ID ||
                              '】匹配到多个有效 OU;',
                              X_RETURN_MESG);
         END IF;
      END IF;

      -- 5. 校验供应商地点 ID 与供应商、公司 OU 匹配，并且地点未失效。
      IF P_HEADER_REC.VENDOR_SITE_ID IS NOT NULL
         AND L_VENDOR_COUNT = 1
         AND L_ORG_COUNT = 1 THEN
         SELECT COUNT(1)
           INTO L_VENDOR_SITE_COUNT
           FROM PO_VENDOR_SITES_ALL PVSA
          WHERE PVSA.VENDOR_SITE_ID = P_HEADER_REC.VENDOR_SITE_ID
            AND PVSA.VENDOR_ID = L_VENDOR_ID
            AND PVSA.ORG_ID = L_ORG_ID
            AND (PVSA.INACTIVE_DATE IS NULL OR
                TRUNC(PVSA.INACTIVE_DATE) > TRUNC(SYSDATE))
            AND (PVSA.END_DATE_ACTIVE IS NULL OR
                TRUNC(PVSA.END_DATE_ACTIVE) > TRUNC(SYSDATE));

         IF L_VENDOR_SITE_COUNT = 0 THEN
            APPEND_RETURN_MSG('供应商地点【VENDOR_SITE_ID=' ||
                              P_HEADER_REC.VENDOR_SITE_ID ||
                              '】不存在、已失效，或与供应商编码/公司编码不匹配;',
                              X_RETURN_MESG);
         END IF;
      END IF;

      -- 6. ERP 银行/分行 Party ID 允许为空；传值时分别校验银行、分行和对方开户行编码存在且有效，再校验三者属于同一有效支行。
      IF NOT L_IS_EMPLOYEE_VENDOR
         AND P_HEADER_REC.ERP_BANK_PARTY_ID IS NOT NULL THEN
         SELECT COUNT(1)
           INTO L_BANK_COUNT
           FROM CE_BANK_BRANCHES_V CBB
          WHERE CBB.BANK_PARTY_ID = P_HEADER_REC.ERP_BANK_PARTY_ID
            AND (CBB.BANK_END_DATE IS NULL OR
                TRUNC(CBB.BANK_END_DATE) > TRUNC(SYSDATE));

         IF L_BANK_COUNT = 0 THEN
            APPEND_RETURN_MSG('收款方开户银行【ERP_BANK_PARTY_ID=' ||
                              P_HEADER_REC.ERP_BANK_PARTY_ID ||
                              '】不存在或已失效;',
                              X_RETURN_MESG);
         END IF;
      END IF;

      IF NOT L_IS_EMPLOYEE_VENDOR
         AND P_HEADER_REC.ERP_BRANCH_PARTY_ID IS NOT NULL THEN
         SELECT COUNT(1)
           INTO L_BRANCH_COUNT
           FROM CE_BANK_BRANCHES_V CBB
          WHERE CBB.BRANCH_PARTY_ID = P_HEADER_REC.ERP_BRANCH_PARTY_ID
            AND (CBB.END_DATE IS NULL OR
                TRUNC(CBB.END_DATE) > TRUNC(SYSDATE));

         IF L_BRANCH_COUNT = 0 THEN
            APPEND_RETURN_MSG('收款方开户分行【ERP_BRANCH_PARTY_ID=' ||
                              P_HEADER_REC.ERP_BRANCH_PARTY_ID ||
                              '】不存在或已失效;',
                              X_RETURN_MESG);
         END IF;
      END IF;

      -- 7. 银行账号在 EBS 银行账户主数据中不一定存在，接收侧仅按支行编码校验有效分行。
      IF NOT L_IS_EMPLOYEE_VENDOR
         AND P_HEADER_REC.OPP_ACCOUNT_BANK IS NOT NULL THEN
         SELECT COUNT(DISTINCT CBB.BANK_PARTY_ID || ':' || CBB.BRANCH_PARTY_ID)
           INTO L_BRANCH_NUMBER_COUNT
           FROM CE_BANK_BRANCHES_V CBB
          WHERE CBB.BRANCH_NUMBER = P_HEADER_REC.OPP_ACCOUNT_BANK
            AND (CBB.BANK_END_DATE IS NULL OR
                TRUNC(CBB.BANK_END_DATE) > TRUNC(SYSDATE))
            AND (CBB.END_DATE IS NULL OR
                TRUNC(CBB.END_DATE) > TRUNC(SYSDATE));

         IF L_BRANCH_NUMBER_COUNT = 0 THEN
            APPEND_RETURN_MSG('对方开户行【OPP_ACCOUNT_BANK=' ||
                              P_HEADER_REC.OPP_ACCOUNT_BANK ||
                              '】不存在或已失效;',
                              X_RETURN_MESG);
         END IF;
      END IF;

      -- 8. 如传入 ERP 银行/分行 Party ID，继续校验其与对方支行编码归属同一 CE 有效支行。
      IF NOT L_IS_EMPLOYEE_VENDOR
         AND P_HEADER_REC.ERP_BANK_PARTY_ID IS NOT NULL
         AND P_HEADER_REC.ERP_BRANCH_PARTY_ID IS NOT NULL
         AND P_HEADER_REC.OPP_ACCOUNT_BANK IS NOT NULL
         AND L_BANK_COUNT > 0
         AND L_BRANCH_COUNT > 0
         AND L_BRANCH_NUMBER_COUNT > 0 THEN
         SELECT COUNT(1)
           INTO L_BANK_MATCH_COUNT
           FROM CE_BANK_BRANCHES_V CBB
          WHERE CBB.BANK_PARTY_ID = P_HEADER_REC.ERP_BANK_PARTY_ID
            AND CBB.BRANCH_PARTY_ID = P_HEADER_REC.ERP_BRANCH_PARTY_ID
            AND CBB.BRANCH_NUMBER = P_HEADER_REC.OPP_ACCOUNT_BANK
            AND (CBB.BANK_END_DATE IS NULL OR
                TRUNC(CBB.BANK_END_DATE) > TRUNC(SYSDATE))
            AND (CBB.END_DATE IS NULL OR
                TRUNC(CBB.END_DATE) > TRUNC(SYSDATE));

         IF L_BANK_MATCH_COUNT = 0 THEN
            APPEND_RETURN_MSG('收款方开户银行、开户分行与对方开户行不匹配，ERP_BANK_PARTY_ID=' ||
                              P_HEADER_REC.ERP_BANK_PARTY_ID ||
                              '，ERP_BRANCH_PARTY_ID=' ||
                              P_HEADER_REC.ERP_BRANCH_PARTY_ID ||
                              '，OPP_ACCOUNT_BANK=' ||
                              P_HEADER_REC.OPP_ACCOUNT_BANK || ';',
                              X_RETURN_MESG);
         END IF;
      END IF;

      -- 9. 对私发票必须完成银行/分行 PARTY_ID 回填，避免后续创建员工供应商银行信息时才出现无 ID 错误。
      IF L_IS_EMPLOYEE_VENDOR
         AND (P_HEADER_REC.ERP_BANK_PARTY_ID IS NULL OR
              P_HEADER_REC.ERP_BRANCH_PARTY_ID IS NULL) THEN
         APPEND_RETURN_MSG('员工供应商银行 Party ID 未匹配，拒绝接收。OPP_ACCOUNT_BANK=' ||
                           NVL(P_HEADER_REC.OPP_ACCOUNT_BANK, '空') ||
                           '，ERP_BANK_PARTY_ID=' ||
                           NVL(TO_CHAR(P_HEADER_REC.ERP_BANK_PARTY_ID), '空') ||
                           '，ERP_BRANCH_PARTY_ID=' ||
                           NVL(TO_CHAR(P_HEADER_REC.ERP_BRANCH_PARTY_ID), '空') || ';',
                           X_RETURN_MESG);
      END IF;

      IF X_RETURN_MESG IS NULL THEN
         LOG_MSG('应付发票头业务主数据校验通过',
                 'VALIDATE_REIMB_INVOICE_MASTER');
      ELSE
         LOG_MSG('应付发票头业务主数据校验失败：' || X_RETURN_MESG,
                 'VALIDATE_REIMB_INVOICE_MASTER');
      END IF;
   END VALIDATE_REIMB_INVOICE_MASTER;

   /*===============================================================
     Program Name:   VALIDATE_GL_PARENT_SEGMENTS
     Author      :   echizen_hua
     Created     :   2026-06-11
     Purpose     :   校验总账科目组合有效性
     Parameters  :
                  in     P_GL_REC        -- 日记账记录
                  in     P_PREFIX        -- 行级错误前缀
                  in out X_RETURN_MESG   -- 返回消息
     Return      :   无
     Description :
                  以标准弹性域 API FND_FLEX_KEYVAL.VALIDATE_SEGS
                  ('CHECK_COMBINATION') 作为权威判定，与导入阶段
                  CUX_EMS_GL_IMPORT.GET_CCID 保持同一口径，可覆盖段值
                  不存在、值已失效、父值汇总、必填段缺失等全部情形。
                  API 判定失败时再逐段扫描 FND_FLEX_VALUES，补一句中文
                  定位说明，指出问题落在第几段、段名和具体段值。

                  接收阶段固定使用 CHECK_COMBINATION，只校验不建组合；
                  新组合仍由导入阶段的 CREATE_COMBINATION 生成。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-11   echizen_hua       Creation
     V1.1      2026-07-31   echizen_hua       改用标准弹性域 API 判定，
                                              保留中文段级定位说明；
                                              移除自维护的段数校验
   ===============================================================*/
   PROCEDURE VALIDATE_GL_PARENT_SEGMENTS(P_GL_REC      IN CUX_HEC_GL_INTERFACE%ROWTYPE,
                                         P_PREFIX      IN VARCHAR2,
                                         X_RETURN_MESG IN OUT VARCHAR2) IS
      L_SET_OF_BOOKS_ID      NUMBER;
      L_CHART_OF_ACCOUNTS_ID NUMBER;
      L_SEGMENT_VALUES       T_SEGMENT_VALUE_TBL;
      L_SEGMENT_COUNT        PLS_INTEGER := 0;
      L_CONCAT_SEGMENTS      VARCHAR2(4000);
      L_START_POS            PLS_INTEGER := 1;
      L_DOT_POS              PLS_INTEGER;
      L_SEGMENT_VALUE        VARCHAR2(150);
      L_API_VALID            BOOLEAN;
      L_API_ERROR            VARCHAR2(2000);
      L_DETAIL_MESG          VARCHAR2(2000);
      L_VALUE_EXISTS         NUMBER;
      L_VALUE_USABLE         NUMBER;
      L_PARENT_COUNT         NUMBER;
   BEGIN
      IF P_GL_REC.OU_CODE IS NULL OR P_GL_REC.CONCATENATED_SEGMENTS IS NULL THEN
         RETURN;
      END IF;

      -- 1. 按 OU_CODE 获取账套和科目结构，接收阶段与导入阶段保持同一口径。
      BEGIN
         SELECT TO_NUMBER(HOU.SET_OF_BOOKS_ID),
                SOB.CHART_OF_ACCOUNTS_ID
           INTO L_SET_OF_BOOKS_ID,
                L_CHART_OF_ACCOUNTS_ID
           FROM HR_OPERATING_UNITS HOU,
                GL_SETS_OF_BOOKS SOB
          WHERE SOB.SET_OF_BOOKS_ID = TO_NUMBER(HOU.SET_OF_BOOKS_ID)
            AND HOU.SHORT_CODE = TO_CHAR(P_GL_REC.OU_CODE);
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            APPEND_RETURN_MSG(P_PREFIX || '.OU_CODE: 未找到对应账套或科目结构，OU_CODE=' ||
                              P_GL_REC.OU_CODE || '; ',
                              X_RETURN_MESG);
            RETURN;
         WHEN TOO_MANY_ROWS THEN
            APPEND_RETURN_MSG(P_PREFIX || '.OU_CODE: 匹配到多个 OU，OU_CODE=' ||
                              P_GL_REC.OU_CODE || '; ',
                              X_RETURN_MESG);
            RETURN;
         WHEN INVALID_NUMBER THEN
            APPEND_RETURN_MSG(P_PREFIX || '.OU_CODE: 对应账套ID不是数字，OU_CODE=' ||
                              P_GL_REC.OU_CODE || '; ',
                              X_RETURN_MESG);
            RETURN;
      END;

      -- 2. 用标准弹性域 API 做权威判定；CHECK_COMBINATION 只校验不新建组合。
      --    该 API 会自行按结构补齐省略的尾部段和空段，因此不再自维护段数校验，
      --    避免把标准口径认可的写法（如 102..224198.0..0）误判为段数不符。
      BEGIN
         L_API_VALID := FND_FLEX_KEYVAL.VALIDATE_SEGS(OPERATION        => 'CHECK_COMBINATION',
                                                      APPL_SHORT_NAME  => 'SQLGL',
                                                      KEY_FLEX_CODE    => 'GL#',
                                                      STRUCTURE_NUMBER => L_CHART_OF_ACCOUNTS_ID,
                                                      CONCAT_SEGMENTS  => P_GL_REC.CONCATENATED_SEGMENTS);

         IF NOT L_API_VALID THEN
            L_API_ERROR := SUBSTRB(FND_FLEX_KEYVAL.ERROR_MESSAGE(), 1, 500);
         END IF;
      EXCEPTION
         WHEN OTHERS THEN
            -- 2.1 API 本身调用异常时按校验失败处理，避免异常科目组合被静默放行。
            L_API_VALID := FALSE;
            L_API_ERROR := '标准弹性域校验异常:' || SUBSTRB(SQLERRM, 1, 300);
            LOG_MSG('日记账科目组合标准校验异常，OU_CODE=' || P_GL_REC.OU_CODE ||
                    '，CONCATENATED_SEGMENTS=' || P_GL_REC.CONCATENATED_SEGMENTS ||
                    '，SQLERRM=' || SQLERRM,
                    'VALIDATE_GL_PARENT_SEGMENTS');
      END;

      IF L_API_VALID THEN
         RETURN;
      END IF;

      -- 3. 判定失败后拆分科目组合，逐段给出中文定位说明，便于费控侧按段修数据。
      --    标准 API 的报错文本可能是英文且不含段序号，这里只做定位补充，不改变判定结论。
      L_CONCAT_SEGMENTS := P_GL_REC.CONCATENATED_SEGMENTS || '.';
      LOOP
         L_DOT_POS := INSTR(L_CONCAT_SEGMENTS, '.', L_START_POS);
         EXIT WHEN L_DOT_POS = 0;

         L_SEGMENT_COUNT := L_SEGMENT_COUNT + 1;
         L_SEGMENT_VALUES(L_SEGMENT_COUNT) := SUBSTR(L_CONCAT_SEGMENTS,
                                                     L_START_POS,
                                                     L_DOT_POS - L_START_POS);
         L_START_POS := L_DOT_POS + 1;
      END LOOP;

      FOR REC_SEG IN (SELECT FIF.SEGMENT_NUM,
                             FIF.SEGMENT_NAME,
                             FIF.REQUIRED_FLAG,
                             FIF.FLEX_VALUE_SET_ID
                        FROM FND_ID_FLEX_SEGMENTS FIF
                       WHERE FIF.APPLICATION_ID = 101
                         AND FIF.ID_FLEX_CODE = 'GL#'
                         AND FIF.ID_FLEX_NUM = L_CHART_OF_ACCOUNTS_ID
                         AND FIF.ENABLED_FLAG = 'Y'
                       ORDER BY FIF.SEGMENT_NUM) LOOP
         -- 3.1 报文段数可能少于结构段数，缺失的尾部段按空值参与定位判断。
         IF L_SEGMENT_VALUES.EXISTS(REC_SEG.SEGMENT_NUM) THEN
            L_SEGMENT_VALUE := L_SEGMENT_VALUES(REC_SEG.SEGMENT_NUM);
         ELSE
            L_SEGMENT_VALUE := NULL;
         END IF;

         IF L_SEGMENT_VALUE IS NULL THEN
            -- 3.2 空段本身不一定是错误，标准 API 会按结构补默认值，
            --     只有必填段在 API 已判失败时才提示，作为定位线索。
            IF NVL(REC_SEG.REQUIRED_FLAG, 'N') = 'Y' THEN
               APPEND_RETURN_MSG('第' || REC_SEG.SEGMENT_NUM || '段【' ||
                                 REC_SEG.SEGMENT_NAME || '】未传值; ',
                                 L_DETAIL_MESG);
            END IF;
         ELSE
            -- 3.3 区分三种失败原因：值不存在、值存在但已停用或过期、值为父值汇总科目。
            SELECT COUNT(1),
                   SUM(CASE
                         WHEN NVL(FFV.ENABLED_FLAG, 'N') = 'Y'
                          AND (FFV.START_DATE_ACTIVE IS NULL OR
                               TRUNC(FFV.START_DATE_ACTIVE) <= TRUNC(SYSDATE))
                          AND (FFV.END_DATE_ACTIVE IS NULL OR
                               TRUNC(FFV.END_DATE_ACTIVE) >= TRUNC(SYSDATE)) THEN
                          1
                         ELSE
                          0
                       END),
                   SUM(CASE
                         WHEN NVL(FFV.SUMMARY_FLAG, 'N') = 'Y' THEN
                          1
                         ELSE
                          0
                       END)
              INTO L_VALUE_EXISTS,
                   L_VALUE_USABLE,
                   L_PARENT_COUNT
              FROM FND_FLEX_VALUES FFV
             WHERE FFV.FLEX_VALUE_SET_ID = REC_SEG.FLEX_VALUE_SET_ID
               AND FFV.FLEX_VALUE = L_SEGMENT_VALUE;

            IF L_VALUE_EXISTS = 0 THEN
               APPEND_RETURN_MSG('第' || REC_SEG.SEGMENT_NUM || '段【' ||
                                 REC_SEG.SEGMENT_NAME || '】值【' || L_SEGMENT_VALUE ||
                                 '】在值集中不存在; ',
                                 L_DETAIL_MESG);
            ELSIF NVL(L_PARENT_COUNT, 0) > 0 THEN
               APPEND_RETURN_MSG('第' || REC_SEG.SEGMENT_NUM || '段【' ||
                                 REC_SEG.SEGMENT_NAME || '】值【' || L_SEGMENT_VALUE ||
                                 '】为父值，不允许接收; ',
                                 L_DETAIL_MESG);
            ELSIF NVL(L_VALUE_USABLE, 0) = 0 THEN
               APPEND_RETURN_MSG('第' || REC_SEG.SEGMENT_NUM || '段【' ||
                                 REC_SEG.SEGMENT_NAME || '】值【' || L_SEGMENT_VALUE ||
                                 '】已停用或不在有效期内; ',
                                 L_DETAIL_MESG);
            END IF;
         END IF;
      END LOOP;

      -- 4. 输出最终错误：以标准 API 结论为准，附中文段级定位说明。
      APPEND_RETURN_MSG(P_PREFIX || '.CONCATENATED_SEGMENTS: 科目组合校验失败，值=' ||
                        P_GL_REC.CONCATENATED_SEGMENTS ||
                        CASE
                          WHEN L_DETAIL_MESG IS NOT NULL THEN
                           '，' || L_DETAIL_MESG
                          ELSE
                           '，'
                        END || 'ERP提示:' || L_API_ERROR || '; ',
                        X_RETURN_MESG);

      LOG_MSG('日记账科目组合校验失败，OU_CODE=' || P_GL_REC.OU_CODE ||
              '，CHART_OF_ACCOUNTS_ID=' || L_CHART_OF_ACCOUNTS_ID ||
              '，CONCATENATED_SEGMENTS=' || P_GL_REC.CONCATENATED_SEGMENTS ||
              '，段级定位=' || NVL(L_DETAIL_MESG, '无') ||
              '，API提示=' || L_API_ERROR,
              'VALIDATE_GL_PARENT_SEGMENTS');
   END VALIDATE_GL_PARENT_SEGMENTS;

   /*===============================================================
     Program Name:   VALIDATE_REIMB_LINE_SEGMENTS
     Author      :   echizen_hua
     Created     :   2026-06-12
     Purpose     :   校验应付发票行科目 7 段是否为有效明细值
     Parameters  :
                  in     P_COMPANY_CODE   -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE
                  in     P_LINE_REC       -- 发票行记录
                  in     P_PREFIX         -- 行级错误前缀
                  in out X_RETURN_MESG    -- 返回消息
     Return      :   无
     Description :
                  按公司编码对应账套的科目结构，校验 SEGMENT1~SEGMENT7
                  在各自值集中必须存在、已启用、当前日期有效，
                  且不能是 SUMMARY_FLAG='Y' 的父值。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-12   echizen_hua       Creation
    ===============================================================*/
   PROCEDURE VALIDATE_REIMB_LINE_SEGMENTS(P_COMPANY_CODE IN NUMBER,
                                          P_LINE_REC      IN CUX_REIMB_INVOICE_L%ROWTYPE,
                                          P_PREFIX        IN VARCHAR2,
                                          X_RETURN_MESG   IN OUT VARCHAR2) IS
      L_CHART_OF_ACCOUNTS_ID NUMBER;
      L_SEGMENT_META_COUNT   NUMBER := 0;
      L_VALUE_COUNT          NUMBER := 0;
      L_PARENT_COUNT         NUMBER := 0;
      L_SEGMENT_INDEX        PLS_INTEGER;
      L_SEGMENT_VALUES       T_SEGMENT_VALUE_TBL;
   BEGIN
      IF P_COMPANY_CODE IS NULL THEN
         RETURN;
      END IF;

      -- 1. 先把接收报文中的 7 段值按字段顺序装入数组，便于后续按段号统一遍历校验。
      L_SEGMENT_VALUES(1) := P_LINE_REC.SEGMENT1;
      L_SEGMENT_VALUES(2) := P_LINE_REC.SEGMENT2;
      L_SEGMENT_VALUES(3) := P_LINE_REC.SEGMENT3;
      L_SEGMENT_VALUES(4) := P_LINE_REC.SEGMENT4;
      L_SEGMENT_VALUES(5) := P_LINE_REC.SEGMENT5;
      L_SEGMENT_VALUES(6) := P_LINE_REC.SEGMENT6;
      L_SEGMENT_VALUES(7) := P_LINE_REC.SEGMENT7;

      -- 2. 按公司编码找到账套科目结构，接收阶段与处理包生成 CCID 使用同一套 COA 口径。
      BEGIN
         SELECT SOB.CHART_OF_ACCOUNTS_ID
           INTO L_CHART_OF_ACCOUNTS_ID
           FROM HR_OPERATING_UNITS HOU,
                GL_SETS_OF_BOOKS SOB
          WHERE SOB.SET_OF_BOOKS_ID = TO_NUMBER(HOU.SET_OF_BOOKS_ID)
            AND HOU.SHORT_CODE = TO_CHAR(P_COMPANY_CODE);
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            APPEND_RETURN_MSG(P_PREFIX || '.SEGMENT1~SEGMENT7: 未找到公司编码【' ||
                              P_COMPANY_CODE || '】对应的账套科目结构; ',
                              X_RETURN_MESG);
            RETURN;
         WHEN TOO_MANY_ROWS THEN
            APPEND_RETURN_MSG(P_PREFIX || '.SEGMENT1~SEGMENT7: 公司编码【' ||
                              P_COMPANY_CODE || '】匹配到多个账套科目结构; ',
                              X_RETURN_MESG);
            RETURN;
         WHEN INVALID_NUMBER THEN
            APPEND_RETURN_MSG(P_PREFIX || '.SEGMENT1~SEGMENT7: 公司编码【' ||
                              P_COMPANY_CODE || '】对应账套ID不是数字; ',
                              X_RETURN_MESG);
            RETURN;
      END;

      -- 3. 确认当前 COA 已定义完整的 7 段字段，避免账套结构异常时误按空值集做校验。
      SELECT COUNT(1)
        INTO L_SEGMENT_META_COUNT
        FROM FND_ID_FLEX_SEGMENTS FIF
       WHERE FIF.APPLICATION_ID = 101
         AND FIF.ID_FLEX_CODE = 'GL#'
         AND FIF.ID_FLEX_NUM = L_CHART_OF_ACCOUNTS_ID
         AND FIF.ENABLED_FLAG = 'Y'
         AND FIF.APPLICATION_COLUMN_NAME IN
             ('SEGMENT1',
              'SEGMENT2',
              'SEGMENT3',
              'SEGMENT4',
              'SEGMENT5',
              'SEGMENT6',
              'SEGMENT7');

      IF L_SEGMENT_META_COUNT <> 7 THEN
         APPEND_RETURN_MSG(P_PREFIX || '.SEGMENT1~SEGMENT7: 账套【' ||
                           L_CHART_OF_ACCOUNTS_ID ||
                           '】未配置完整的 7 段科目结构，当前段定义数=' ||
                           L_SEGMENT_META_COUNT || '; ',
                           X_RETURN_MESG);
         RETURN;
      END IF;

      -- 4. 逐段校验：值必须在对应值集中存在且有效，同时不能是父值。
      FOR REC_SEG IN (SELECT FIF.APPLICATION_COLUMN_NAME,
                             FIF.FLEX_VALUE_SET_ID,
                             FVS.FLEX_VALUE_SET_NAME
                        FROM FND_ID_FLEX_SEGMENTS FIF,
                             FND_FLEX_VALUE_SETS FVS
                       WHERE FVS.FLEX_VALUE_SET_ID = FIF.FLEX_VALUE_SET_ID
                         AND FIF.APPLICATION_ID = 101
                         AND FIF.ID_FLEX_CODE = 'GL#'
                         AND FIF.ID_FLEX_NUM = L_CHART_OF_ACCOUNTS_ID
                         AND FIF.ENABLED_FLAG = 'Y'
                         AND FIF.APPLICATION_COLUMN_NAME IN
                             ('SEGMENT1',
                              'SEGMENT2',
                              'SEGMENT3',
                              'SEGMENT4',
                              'SEGMENT5',
                              'SEGMENT6',
                              'SEGMENT7')
                       ORDER BY TO_NUMBER(REPLACE(FIF.APPLICATION_COLUMN_NAME,
                                                  'SEGMENT',
                                                  ''))) LOOP
         L_SEGMENT_INDEX := TO_NUMBER(REPLACE(REC_SEG.APPLICATION_COLUMN_NAME,
                                              'SEGMENT',
                                              ''));

         SELECT COUNT(1),
                SUM(CASE
                       WHEN NVL(FFV.SUMMARY_FLAG, 'N') = 'Y' THEN
                        1
                       ELSE
                        0
                    END)
           INTO L_VALUE_COUNT,
                L_PARENT_COUNT
           FROM FND_FLEX_VALUES FFV
          WHERE FFV.FLEX_VALUE_SET_ID = REC_SEG.FLEX_VALUE_SET_ID
            AND FFV.FLEX_VALUE = L_SEGMENT_VALUES(L_SEGMENT_INDEX)
            AND NVL(FFV.ENABLED_FLAG, 'Y') = 'Y'
            AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(FFV.START_DATE_ACTIVE),
                                           TRUNC(SYSDATE))
                                   AND NVL(TRUNC(FFV.END_DATE_ACTIVE),
                                           TRUNC(SYSDATE));

         IF L_VALUE_COUNT = 0 THEN
            APPEND_RETURN_MSG(P_PREFIX || '.' || REC_SEG.APPLICATION_COLUMN_NAME ||
                              ': 值集【' || REC_SEG.FLEX_VALUE_SET_NAME ||
                              '】中不存在有效值【' ||
                              L_SEGMENT_VALUES(L_SEGMENT_INDEX) || '】; ',
                              X_RETURN_MESG);
            LOG_MSG('报销发票行科目段值不存在或已失效，COMPANY_CODE=' || P_COMPANY_CODE ||
                    '，CHART_OF_ACCOUNTS_ID=' || L_CHART_OF_ACCOUNTS_ID ||
                    '，' || REC_SEG.APPLICATION_COLUMN_NAME || '=' ||
                    L_SEGMENT_VALUES(L_SEGMENT_INDEX) ||
                    '，VALUE_SET=' || REC_SEG.FLEX_VALUE_SET_NAME,
                    'VALIDATE_REIMB_LINE_SEGMENTS');
         ELSIF NVL(L_PARENT_COUNT, 0) > 0 THEN
            APPEND_RETURN_MSG(P_PREFIX || '.' || REC_SEG.APPLICATION_COLUMN_NAME ||
                              ': 值【' || L_SEGMENT_VALUES(L_SEGMENT_INDEX) ||
                              '】为父值，不允许接收; ',
                              X_RETURN_MESG);
            LOG_MSG('报销发票行科目父值校验失败，COMPANY_CODE=' || P_COMPANY_CODE ||
                    '，CHART_OF_ACCOUNTS_ID=' || L_CHART_OF_ACCOUNTS_ID ||
                    '，' || REC_SEG.APPLICATION_COLUMN_NAME || '=' ||
                    L_SEGMENT_VALUES(L_SEGMENT_INDEX) ||
                    '，VALUE_SET=' || REC_SEG.FLEX_VALUE_SET_NAME,
                    'VALIDATE_REIMB_LINE_SEGMENTS');
         END IF;
      END LOOP;
   END VALIDATE_REIMB_LINE_SEGMENTS;

   /*===============================================================
     Program Name:   VALIDATE_REIMB_LINE_PO
     Author      :   echizen_hua
     Created     :   2026-06-15
     Purpose     :   校验应付发票行 PO 号是否为当前公司有效标准采购订单
     Parameters  :
                  in     P_COMPANY_CODE   -- 公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE
                  in     P_LINE_REC       -- 发票行记录
                  in     P_HEADER_VENDOR_ID      -- 发票头供应商 ID
                  in     P_HEADER_VENDOR_SITE_ID -- 发票头供应商地点 ID
                  in     P_PREFIX         -- 行级错误前缀
                  in out X_RETURN_MESG    -- 返回消息
     Return      :   无
     Description :
                  当行 PO_NUMBER 有值时，按公司编码换算 OU，并校验
                  PO_HEADERS_ALL 中存在未失效、未取消、未关闭的标准采购订单，
                  同时校验 PO 头供应商/地点与发票头供应商/地点一致。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-06-15   echizen_hua       Creation
     V1.1      2026-06-15   echizen_hua       新增 PO 供应商/地点与发票头一致性校验
    ===============================================================*/
   PROCEDURE VALIDATE_REIMB_LINE_PO(P_COMPANY_CODE IN NUMBER,
                                     P_LINE_REC      IN CUX_REIMB_INVOICE_L%ROWTYPE,
                                     P_HEADER_VENDOR_ID IN NUMBER,
                                     P_HEADER_VENDOR_SITE_ID IN NUMBER,
                                     P_PREFIX        IN VARCHAR2,
                                     X_RETURN_MESG   IN OUT VARCHAR2) IS
      L_ORG_ID                 HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
      L_ORG_COUNT              NUMBER := 0;
      L_PO_COUNT               NUMBER := 0;
      L_PO_VENDOR_ID           PO_HEADERS_ALL.VENDOR_ID%TYPE;
      L_PO_VENDOR_SITE_ID      PO_HEADERS_ALL.VENDOR_SITE_ID%TYPE;
   BEGIN
      IF P_LINE_REC.PO_NUMBER IS NULL THEN
         RETURN;
      END IF;

      LOG_MSG('开始校验应付发票行 PO 有效性，COMPANY_CODE=' ||
              P_COMPANY_CODE || '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER,
              'VALIDATE_REIMB_LINE_PO');

      -- 1. ORG_ID 接收的是公司编码，先按 HR_OPERATING_UNITS.SHORT_CODE 换算 OU。
      SELECT COUNT(DISTINCT HOU.ORGANIZATION_ID),
             MAX(HOU.ORGANIZATION_ID)
        INTO L_ORG_COUNT,
             L_ORG_ID
        FROM HR_OPERATING_UNITS HOU
       WHERE CASE
                WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN
                 TO_NUMBER(HOU.SHORT_CODE)
             END = P_COMPANY_CODE
         AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(HOU.DATE_FROM), TRUNC(SYSDATE))
                                AND NVL(TRUNC(HOU.DATE_TO), TRUNC(SYSDATE));

      IF L_ORG_COUNT = 0 THEN
         APPEND_RETURN_MSG(P_PREFIX || '.PO_NUMBER: 公司编码【ORG_ID=' ||
                           P_COMPANY_CODE || '】不存在或已失效，无法校验 PO 归属; ',
                           X_RETURN_MESG);
         LOG_MSG('应付发票行 PO 校验失败：公司编码无有效 OU，COMPANY_CODE=' ||
                 P_COMPANY_CODE || '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER,
                 'VALIDATE_REIMB_LINE_PO');
         RETURN;
      ELSIF L_ORG_COUNT > 1 THEN
         APPEND_RETURN_MSG(P_PREFIX || '.PO_NUMBER: 公司编码【ORG_ID=' ||
                           P_COMPANY_CODE || '】匹配到多个有效 OU，无法校验 PO 归属; ',
                           X_RETURN_MESG);
         LOG_MSG('应付发票行 PO 校验失败：公司编码匹配多个 OU，COMPANY_CODE=' ||
                 P_COMPANY_CODE || '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER,
                 'VALIDATE_REIMB_LINE_PO');
         RETURN;
      END IF;

      -- 2. 校验 PO 头有效性：标准采购订单、当前 OU、未失效、未取消、未关闭，并取 PO 头供应商/地点。
      SELECT COUNT(DISTINCT PH.PO_HEADER_ID),
             MAX(PH.VENDOR_ID),
             MAX(PH.VENDOR_SITE_ID)
        INTO L_PO_COUNT,
             L_PO_VENDOR_ID,
             L_PO_VENDOR_SITE_ID
        FROM PO_HEADERS_ALL PH
       WHERE PH.SEGMENT1 = P_LINE_REC.PO_NUMBER
         AND PH.ORG_ID = L_ORG_ID
         AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
         AND NVL(PH.ENABLED_FLAG, 'Y') = 'Y'
         AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(PH.START_DATE_ACTIVE), TRUNC(SYSDATE))
                                AND NVL(TRUNC(PH.END_DATE_ACTIVE), TRUNC(SYSDATE))
         AND NVL(PH.CANCEL_FLAG, 'N') = 'N'
         AND NVL(PH.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'FINALLY CLOSED');

      IF L_PO_COUNT = 0 THEN
         APPEND_RETURN_MSG(P_PREFIX || '.PO_NUMBER 取值【' ||
                           P_LINE_REC.PO_NUMBER ||
                           '】不存在、已失效、已取消/关闭，或不属于当前公司; ',
                           X_RETURN_MESG);
         LOG_MSG('应付发票行 PO 校验失败，COMPANY_CODE=' || P_COMPANY_CODE ||
                 '，ORG_ID=' || L_ORG_ID ||
                 '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER,
                 'VALIDATE_REIMB_LINE_PO');
      ELSIF L_PO_COUNT > 1 THEN
         APPEND_RETURN_MSG(P_PREFIX || '.PO_NUMBER 取值【' ||
                           P_LINE_REC.PO_NUMBER ||
                           '】在当前公司匹配到多个有效标准采购订单; ',
                           X_RETURN_MESG);
         LOG_MSG('应付发票行 PO 校验失败：匹配到多个有效标准采购订单，COMPANY_CODE=' ||
                 P_COMPANY_CODE || '，ORG_ID=' || L_ORG_ID ||
                 '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER ||
                 '，COUNT=' || L_PO_COUNT,
                 'VALIDATE_REIMB_LINE_PO');
      ELSIF NVL(L_PO_VENDOR_ID, -1) <> NVL(P_HEADER_VENDOR_ID, -1)
            OR NVL(L_PO_VENDOR_SITE_ID, -1) <> NVL(P_HEADER_VENDOR_SITE_ID, -1) THEN
         -- 3. PO 接收匹配处理包会按 RT.VENDOR_ID/RT.VENDOR_SITE_ID 过滤，接收阶段先拦截不一致数据。
         APPEND_RETURN_MSG(P_PREFIX || '.PO_NUMBER 取值【' ||
                           P_LINE_REC.PO_NUMBER ||
                           '】对应采购订单供应商/地点与发票头不一致，PO供应商ID=' ||
                           NVL(TO_CHAR(L_PO_VENDOR_ID), '<空>') ||
                           '，PO供应商地点ID=' ||
                           NVL(TO_CHAR(L_PO_VENDOR_SITE_ID), '<空>') ||
                           '，发票头供应商ID=' ||
                           NVL(TO_CHAR(P_HEADER_VENDOR_ID), '<空>') ||
                           '，发票头供应商地点ID=' ||
                           NVL(TO_CHAR(P_HEADER_VENDOR_SITE_ID), '<空>') || '; ',
                           X_RETURN_MESG);
         LOG_MSG('应付发票行 PO 校验失败：PO供应商/地点与发票头不一致，COMPANY_CODE=' ||
                 P_COMPANY_CODE || '，ORG_ID=' || L_ORG_ID ||
                 '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER ||
                 '，PO_VENDOR_ID=' || NVL(TO_CHAR(L_PO_VENDOR_ID), '<空>') ||
                 '，PO_VENDOR_SITE_ID=' || NVL(TO_CHAR(L_PO_VENDOR_SITE_ID), '<空>') ||
                 '，HEADER_VENDOR_ID=' || NVL(TO_CHAR(P_HEADER_VENDOR_ID), '<空>') ||
                 '，HEADER_VENDOR_SITE_ID=' || NVL(TO_CHAR(P_HEADER_VENDOR_SITE_ID), '<空>'),
                 'VALIDATE_REIMB_LINE_PO');
      ELSE
         LOG_MSG('应付发票行 PO 校验通过，COMPANY_CODE=' || P_COMPANY_CODE ||
                 '，ORG_ID=' || L_ORG_ID ||
                 '，PO_NUMBER=' || P_LINE_REC.PO_NUMBER ||
                 '，VENDOR_ID=' || NVL(TO_CHAR(L_PO_VENDOR_ID), '<空>') ||
                 '，VENDOR_SITE_ID=' || NVL(TO_CHAR(L_PO_VENDOR_SITE_ID), '<空>'),
                 'VALIDATE_REIMB_LINE_PO');
      END IF;
   END VALIDATE_REIMB_LINE_PO;

   /*===============================================================
     Program Name:   RAISE_EXCEPTION
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   根据返回状态抛出业务异常
     Parameters  :
                  in   P_RETURN_STATUS     -- 返回状态

     Return      :   无
     Description :
                  参考中台接收包写法，将错误状态集中转换为异常流程。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE RAISE_EXCEPTION(P_RETURN_STATUS IN VARCHAR2) IS
   BEGIN
      IF P_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF P_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
   END RAISE_EXCEPTION;

   /*===============================================================
     Program Name:   PARSE_REIMB_INVOICE_HEADER
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   解析发票头 JSON 到中间表行记录
     Parameters  :
                  in     P_JSON_DATA       -- 请求 JSON 对象
                  in out X_HEADER_REC      -- 发票头记录

     Return      :   无
     Description :
                  头字段直接按 CUX_REIMB_INVOICE_H 表字段名读取；
                  INVOICE_INTERFACE_ID 强制使用序列生成，不接收外部传入。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-05-12   echizen_hua       增加接收起止日期解析
     V1.2      2026-07-07   echizen_hua       ERP_USER_ID 按字符串用户编码接收
     V1.3      2026-07-08   echizen_hua       ERP 银行/分行 PARTY_ID 改为按支行编码回填
     V1.4      2026-07-09   echizen_hua       支行号为空时按账号银行名称和户名回填 PARTY_ID
     V1.5      2026-07-10   echizen_hua       对私发票支持按分行 Party ID 回填
   ===============================================================*/
   PROCEDURE PARSE_REIMB_INVOICE_HEADER(P_JSON_DATA  IN JSON,
                                         X_HEADER_REC IN OUT CUX_REIMB_INVOICE_H%ROWTYPE) IS
      L_VENDOR_TYPE_CODE PO_VENDORS.VENDOR_TYPE_LOOKUP_CODE%TYPE;
      L_IS_EMPLOYEE_VENDOR BOOLEAN := FALSE;
      L_BANK_NAME          APPS.IBY_EXTERNAL_BANK_ACCOUNTS_V.BANK_NAME%TYPE;
   BEGIN
      LOG_MSG('开始解析发票头数据', 'PARSE_REIMB_INVOICE_HEADER');

      -- 1.1 使用序列生成应付发票头主键，避免外部传入重复值导致唯一索引冲突。
      X_HEADER_REC.INVOICE_INTERFACE_ID := EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL;

      X_HEADER_REC.INVOICE_NUM              := JSON_EXT.GET_STRING(P_JSON_DATA, 'INVOICE_NUM');
      X_HEADER_REC.INVOICE_TYPE_LOOKUP_CODE := JSON_EXT.GET_STRING(P_JSON_DATA, 'INVOICE_TYPE_LOOKUP_CODE');
      X_HEADER_REC.BATCH_NAME               := JSON_EXT.GET_STRING(P_JSON_DATA, 'BATCH_NAME');
      -- 1.2 ORG_ID 接收公司编码，对应 HR_OPERATING_UNITS.SHORT_CODE，不再表示 ORGANIZATION_ID。
      X_HEADER_REC.ORG_ID                   := GET_NUMBER_VALUE(P_JSON_DATA, 'ORG_ID');
      X_HEADER_REC.INVOICE_DATE             := GET_DATE_VALUE(P_JSON_DATA, 'INVOICE_DATE');
      X_HEADER_REC.GL_DATE                  := GET_DATE_VALUE(P_JSON_DATA, 'GL_DATE');
      -- 1.3 解析接收起止日期，作为发票头接收期间信息落入中间表。
      X_HEADER_REC.RECEIVE_START_DATE       := GET_DATE_VALUE(P_JSON_DATA, 'RECEIVE_START_DATE');
      X_HEADER_REC.RECEIVE_END_DATE         := GET_DATE_VALUE(P_JSON_DATA, 'RECEIVE_END_DATE');
      X_HEADER_REC.VENDOR_ID                := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_ID');
      X_HEADER_REC.VENDOR_NUM               := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_NUM');
      X_HEADER_REC.ATTRIBUTE12              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE12');
      L_IS_EMPLOYEE_VENDOR                  := NVL(TRIM(X_HEADER_REC.ATTRIBUTE12), '#') = '0';
      -- 1.4 ATTRIBUTE12=0 表示员工，VENDOR_NUM 保存员工编号；其它场景再按供应商编码判断供应商类型。
      IF X_HEADER_REC.VENDOR_NUM IS NOT NULL
         AND NOT L_IS_EMPLOYEE_VENDOR THEN
         SELECT MAX(PV.VENDOR_TYPE_LOOKUP_CODE)
           INTO L_VENDOR_TYPE_CODE
           FROM PO_VENDORS PV
          WHERE PV.SEGMENT1 = X_HEADER_REC.VENDOR_NUM
            AND NVL(PV.ENABLED_FLAG, 'Y') = 'Y'
            AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(PV.START_DATE_ACTIVE), TRUNC(SYSDATE))
                                   AND NVL(TRUNC(PV.END_DATE_ACTIVE), TRUNC(SYSDATE));
      END IF;

      /**
       * @Description
          v1.2 2026-05-25 echizen_hua 调用方未传 VENDOR_ID 时，根据供应商编码 VENDOR_NUM 回填供应商 ID。
       * @Author echizen_hua
       * @Date 2026-05-25
       **/
      -- 1.5 普通供应商场景允许调用方只传供应商编码；员工场景不回填 VENDOR_ID，保留处理包创建/补齐员工供应商路径。
      IF X_HEADER_REC.VENDOR_ID IS NULL
         AND X_HEADER_REC.VENDOR_NUM IS NOT NULL
         AND NOT L_IS_EMPLOYEE_VENDOR
         AND NVL(L_VENDOR_TYPE_CODE, '#') <> 'EMPLOYEE' THEN
         LOG_MSG('VENDOR_ID 为空，开始按供应商编码回填，VENDOR_NUM=' ||
                 X_HEADER_REC.VENDOR_NUM,
                 'PARSE_REIMB_INVOICE_HEADER');
         BEGIN
            SELECT PV.VENDOR_ID
              INTO X_HEADER_REC.VENDOR_ID
              FROM PO_VENDORS PV
             WHERE PV.SEGMENT1 = X_HEADER_REC.VENDOR_NUM
               AND NVL(PV.END_DATE_ACTIVE, SYSDATE) >= SYSDATE;

            LOG_MSG('按供应商编码回填 VENDOR_ID 成功，VENDOR_NUM=' ||
                    X_HEADER_REC.VENDOR_NUM || ', VENDOR_ID=' ||
                    X_HEADER_REC.VENDOR_ID,
                    'PARSE_REIMB_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('按供应商编码未找到有效供应商，保留 VENDOR_ID 为空，VENDOR_NUM=' ||
                       X_HEADER_REC.VENDOR_NUM,
                       'PARSE_REIMB_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按供应商编码找到多个有效供应商，保留 VENDOR_ID 为空，VENDOR_NUM=' ||
                       X_HEADER_REC.VENDOR_NUM,
                       'PARSE_REIMB_INVOICE_HEADER');
         END;
      END IF;
      X_HEADER_REC.VENDOR_NAME              := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_NAME');
      X_HEADER_REC.VENDOR_SITE_ID           := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_SITE_ID');
      X_HEADER_REC.VENDOR_SITE_CODE         := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_SITE_CODE');
      -- 1.6 员工场景由处理包创建/补齐 OFFICE 地点，接收侧不落 VENDOR_ID 和 VENDOR_SITE_ID。
      IF L_IS_EMPLOYEE_VENDOR OR L_VENDOR_TYPE_CODE = 'EMPLOYEE' THEN
         X_HEADER_REC.VENDOR_ID        := NULL;
         X_HEADER_REC.VENDOR_SITE_ID   := NULL;
         X_HEADER_REC.VENDOR_SITE_CODE := 'OFFICE';
         LOG_MSG('ATTRIBUTE12=0 或供应商类型为员工，接收侧不回填 VENDOR_ID/VENDOR_SITE_ID，并设置 VENDOR_SITE_CODE=OFFICE，VENDOR_NUM=' ||
                 X_HEADER_REC.VENDOR_NUM || ', ATTRIBUTE12=' ||
                 X_HEADER_REC.ATTRIBUTE12,
                 'PARSE_REIMB_INVOICE_HEADER');
      END IF;
      /**
       * @Description
          v1.4 2026-05-26 echizen_hua 调用方未传 VENDOR_SITE_ID 时，
                                       根据供应商、供应商地点编码和公司编码回填供应商地点 ID。
       * @Author echizen_hua
       * @Date 2026-05-26
       **/
      -- 1.7 供应商地点 ID 为空时，按当前公司编码对应 OU 下的有效供应商地点回填；查不到或多条时保留为空，交由处理包既有供应商地点校验返回明确错误。
      IF X_HEADER_REC.VENDOR_SITE_ID IS NULL
         AND X_HEADER_REC.VENDOR_ID IS NOT NULL
         AND X_HEADER_REC.VENDOR_SITE_CODE IS NOT NULL
         AND NOT L_IS_EMPLOYEE_VENDOR
         AND NVL(L_VENDOR_TYPE_CODE, '#') <> 'EMPLOYEE'
         AND X_HEADER_REC.ORG_ID IS NOT NULL THEN
         LOG_MSG('VENDOR_SITE_ID 为空，开始按供应商地点编码回填，VENDOR_ID=' ||
                 X_HEADER_REC.VENDOR_ID || ', VENDOR_SITE_CODE=' ||
                 X_HEADER_REC.VENDOR_SITE_CODE || ', ORG_ID=' ||
                 X_HEADER_REC.ORG_ID,
                 'PARSE_REIMB_INVOICE_HEADER');
         BEGIN
            SELECT PVSA.VENDOR_SITE_ID
              INTO X_HEADER_REC.VENDOR_SITE_ID
              FROM PO_VENDOR_SITES_ALL PVSA,
                   HR_OPERATING_UNITS HOU
             WHERE PVSA.ORG_ID = HOU.ORGANIZATION_ID
               AND PVSA.VENDOR_ID = X_HEADER_REC.VENDOR_ID
               AND PVSA.VENDOR_SITE_CODE = X_HEADER_REC.VENDOR_SITE_CODE
               AND (PVSA.INACTIVE_DATE IS NULL OR
                   TRUNC(PVSA.INACTIVE_DATE) > TRUNC(SYSDATE))
               AND CASE
                      WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN
                       TO_NUMBER(HOU.SHORT_CODE)
                   END = X_HEADER_REC.ORG_ID;

            LOG_MSG('按供应商地点编码回填 VENDOR_SITE_ID 成功，VENDOR_ID=' ||
                    X_HEADER_REC.VENDOR_ID || ', VENDOR_SITE_CODE=' ||
                    X_HEADER_REC.VENDOR_SITE_CODE || ', VENDOR_SITE_ID=' ||
                    X_HEADER_REC.VENDOR_SITE_ID,
                    'PARSE_REIMB_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('按供应商地点编码未找到有效地点，保留 VENDOR_SITE_ID 为空，VENDOR_ID=' ||
                       X_HEADER_REC.VENDOR_ID || ', VENDOR_SITE_CODE=' ||
                       X_HEADER_REC.VENDOR_SITE_CODE || ', ORG_ID=' ||
                       X_HEADER_REC.ORG_ID,
                       'PARSE_REIMB_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按供应商地点编码找到多个有效地点，保留 VENDOR_SITE_ID 为空，VENDOR_ID=' ||
                       X_HEADER_REC.VENDOR_ID || ', VENDOR_SITE_CODE=' ||
                       X_HEADER_REC.VENDOR_SITE_CODE || ', ORG_ID=' ||
                       X_HEADER_REC.ORG_ID,
                       'PARSE_REIMB_INVOICE_HEADER');
         END;
      END IF;
      X_HEADER_REC.ENTERED_AMOUNT           := GET_NUMBER_VALUE(P_JSON_DATA, 'ENTERED_AMOUNT');
      X_HEADER_REC.ENTERED_CURRENCY_CODE    := JSON_EXT.GET_STRING(P_JSON_DATA, 'ENTERED_CURRENCY_CODE');
      X_HEADER_REC.DESCRIPTION              := JSON_EXT.GET_STRING(P_JSON_DATA, 'DESCRIPTION');
      X_HEADER_REC.EXCHANGE_RATE            := GET_NUMBER_VALUE(P_JSON_DATA, 'EXCHANGE_RATE');
      X_HEADER_REC.EXCHANGE_RATE_TYPE       := JSON_EXT.GET_STRING(P_JSON_DATA, 'EXCHANGE_RATE_TYPE');
      X_HEADER_REC.EXCHANGE_DATE            := GET_DATE_VALUE(P_JSON_DATA, 'EXCHANGE_DATE');
      X_HEADER_REC.TERMS_ID                 := GET_NUMBER_VALUE(P_JSON_DATA, 'TERMS_ID');
      X_HEADER_REC.PAYMENT_METHOD_CODE      := JSON_EXT.GET_STRING(P_JSON_DATA, 'PAYMENT_METHOD_CODE');
      X_HEADER_REC.CHARGE_FLAG              := JSON_EXT.GET_STRING(P_JSON_DATA, 'CHARGE_FLAG');
      X_HEADER_REC.LOAD_BATCH               := JSON_EXT.GET_STRING(P_JSON_DATA, 'LOAD_BATCH');
      LOG_MSG('开始解析应付发票来源字段 SOURCE_ID 和 PROXY_USER', 'PARSE_REIMB_INVOICE_HEADER');
      -- 1.1 解析应付发票来源头 ID 和代办人，作为幂等校验和必填校验依据。
      X_HEADER_REC.SOURCE_ID                := JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_ID');
      -- 1.5 未传 PROXY_USER 时默认按 HEC 来源处理，保持员工供应商和付款计划分支与 HEC 报销业务一致。
      X_HEADER_REC.PROXY_USER               := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'PROXY_USER'), 'HEC');
      -- 1.2 内部接口 ID 不接收外部入参，避免调用方覆盖系统内部标识。
      X_HEADER_REC.INTERFACE_ID             := NULL;
      X_HEADER_REC.GROUP_ID                 := JSON_EXT.GET_STRING(P_JSON_DATA, 'GROUP_ID');
      X_HEADER_REC.EMS_INVOICE_ID           := GET_NUMBER_VALUE(P_JSON_DATA, 'EMS_INVOICE_ID');
      X_HEADER_REC.EMS_INVOICE_NUM          := JSON_EXT.GET_STRING(P_JSON_DATA, 'EMS_INVOICE_NUM');
      X_HEADER_REC.INT_STATUS               := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_STATUS'), G_NEW_STATUS);
      X_HEADER_REC.INT_MES                  := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_MES');
      X_HEADER_REC.INT_CODE                 := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_CODE');
      -- 1.6 SOURCE 固定使用内部 HEC 来源编码，避免外部传入值导致处理包按 N_HEC 锁定不到数据。
      X_HEADER_REC.SOURCE                   := G_SOURCE;
      X_HEADER_REC.OPP_NAME                 := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_NAME');
      X_HEADER_REC.OPP_ACCOUNT_CODE         := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_ACCOUNT_CODE');
      X_HEADER_REC.ERP_BANK_PARTY_ID        := GET_NUMBER_VALUE(P_JSON_DATA, 'ERP_BANK_PARTY_ID');
      X_HEADER_REC.ERP_BRANCH_PARTY_ID      := GET_NUMBER_VALUE(P_JSON_DATA, 'ERP_BRANCH_PARTY_ID');
      -- 1.8 ERP_USER_ID 为费控用户编码，允许 AF000855 等字符串。
      X_HEADER_REC.ERP_USER_ID              := TRIM(JSON_EXT.GET_STRING(P_JSON_DATA, 'ERP_USER_ID'));
      X_HEADER_REC.OPP_ACCOUNT_NAME         := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_ACCOUNT_NAME');
      X_HEADER_REC.OPP_ACCOUNT_BANK         := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_ACCOUNT_BANK');
      -- 1.7 银行账号在 EBS 银行账户主数据中不一定存在，仅按支行编码去重后回填 EBS 银行/支行 PARTY_ID。
      IF X_HEADER_REC.OPP_ACCOUNT_BANK IS NOT NULL THEN
         LOG_MSG('开始按支行编码回写 ERP 银行/支行 PARTY_ID，OPP_ACCOUNT_BANK=' ||
                 X_HEADER_REC.OPP_ACCOUNT_BANK,
                 'PARSE_REIMB_INVOICE_HEADER');
         BEGIN
            SELECT CBB.BANK_PARTY_ID,
                   CBB.BRANCH_PARTY_ID
              INTO X_HEADER_REC.ERP_BANK_PARTY_ID,
                   X_HEADER_REC.ERP_BRANCH_PARTY_ID
              FROM (SELECT DISTINCT CBB.BANK_PARTY_ID,
                                    CBB.BRANCH_PARTY_ID
                      FROM APPS.CE_BANK_BRANCHES_V CBB
                     WHERE CBB.BRANCH_NUMBER = X_HEADER_REC.OPP_ACCOUNT_BANK
                       AND (CBB.BANK_END_DATE IS NULL OR
                           TRUNC(CBB.BANK_END_DATE) > TRUNC(SYSDATE))
                       AND (CBB.END_DATE IS NULL OR
                           TRUNC(CBB.END_DATE) > TRUNC(SYSDATE))) CBB;

            LOG_MSG('按支行编码回填 PARTY_ID 成功，OPP_ACCOUNT_BANK=' ||
                    X_HEADER_REC.OPP_ACCOUNT_BANK || ', ERP_BANK_PARTY_ID=' ||
                    X_HEADER_REC.ERP_BANK_PARTY_ID || ', ERP_BRANCH_PARTY_ID=' ||
                    X_HEADER_REC.ERP_BRANCH_PARTY_ID,
                    'PARSE_REIMB_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('按支行编码未找到有效银行/支行，保留 PARTY_ID 原值，OPP_ACCOUNT_BANK=' ||
                       X_HEADER_REC.OPP_ACCOUNT_BANK,
                       'PARSE_REIMB_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按支行编码找到多个有效银行/支行，保留 PARTY_ID 原值，OPP_ACCOUNT_BANK=' ||
                       X_HEADER_REC.OPP_ACCOUNT_BANK,
                       'PARSE_REIMB_INVOICE_HEADER');
         END;
      END IF;
      -- 1.8 对私发票的 OPP_ACCOUNT_BANK 可能传入 EBS 分行 PARTY_ID；支行号未命中时按分行 PARTY_ID 兜底回填。
      IF L_IS_EMPLOYEE_VENDOR
         AND (X_HEADER_REC.ERP_BANK_PARTY_ID IS NULL OR
              X_HEADER_REC.ERP_BRANCH_PARTY_ID IS NULL)
         AND X_HEADER_REC.OPP_ACCOUNT_BANK IS NOT NULL THEN
         LOG_MSG('对私发票支行号未回填完整，开始按分行 PARTY_ID 回填，OPP_ACCOUNT_BANK=' ||
                 X_HEADER_REC.OPP_ACCOUNT_BANK,
                 'PARSE_REIMB_INVOICE_HEADER');
         BEGIN
            SELECT CBB.BANK_PARTY_ID,
                   CBB.BRANCH_PARTY_ID
              INTO X_HEADER_REC.ERP_BANK_PARTY_ID,
                   X_HEADER_REC.ERP_BRANCH_PARTY_ID
              FROM (SELECT DISTINCT CBB.BANK_PARTY_ID,
                                    CBB.BRANCH_PARTY_ID
                      FROM APPS.CE_BANK_BRANCHES_V CBB
                     WHERE TO_CHAR(CBB.BRANCH_PARTY_ID) =
                           TRIM(X_HEADER_REC.OPP_ACCOUNT_BANK)
                       AND (CBB.BANK_END_DATE IS NULL OR
                           TRUNC(CBB.BANK_END_DATE) > TRUNC(SYSDATE))
                       AND (CBB.END_DATE IS NULL OR
                           TRUNC(CBB.END_DATE) > TRUNC(SYSDATE))) CBB;

            LOG_MSG('对私发票按分行 PARTY_ID 回填成功，OPP_ACCOUNT_BANK=' ||
                    X_HEADER_REC.OPP_ACCOUNT_BANK || ', ERP_BANK_PARTY_ID=' ||
                    X_HEADER_REC.ERP_BANK_PARTY_ID || ', ERP_BRANCH_PARTY_ID=' ||
                    X_HEADER_REC.ERP_BRANCH_PARTY_ID,
                    'PARSE_REIMB_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('对私发票按分行 PARTY_ID 未找到有效银行/支行，OPP_ACCOUNT_BANK=' ||
                       X_HEADER_REC.OPP_ACCOUNT_BANK,
                       'PARSE_REIMB_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('对私发票按分行 PARTY_ID 找到多个有效银行/支行，OPP_ACCOUNT_BANK=' ||
                       X_HEADER_REC.OPP_ACCOUNT_BANK,
                       'PARSE_REIMB_INVOICE_HEADER');
         END;
      END IF;
      -- 1.9 支行号为空且 PARTY_ID 未传时，先按银行账号取银行名称，再按银行名称和收款方户名回填银行/分行 PARTY_ID。
      IF (X_HEADER_REC.ERP_BANK_PARTY_ID IS NULL OR X_HEADER_REC.ERP_BRANCH_PARTY_ID IS NULL)
         AND X_HEADER_REC.OPP_ACCOUNT_CODE IS NOT NULL
         AND X_HEADER_REC.OPP_ACCOUNT_NAME IS NOT NULL THEN
         LOG_MSG('ERP_BANK_PARTY_ID/ERP_BRANCH_PARTY_ID 为空，开始按银行账号和收款方户名回填，OPP_ACCOUNT_CODE=' ||
                 X_HEADER_REC.OPP_ACCOUNT_CODE || ', OPP_ACCOUNT_NAME=' ||
                 X_HEADER_REC.OPP_ACCOUNT_NAME,
                 'PARSE_REIMB_INVOICE_HEADER');
         BEGIN
            SELECT DISTINCT IEB.BANK_NAME
              INTO L_BANK_NAME
              FROM IBY.IBY_EXT_BANK_ACCOUNTS IEBA
              LEFT JOIN APPS.IBY_EXTERNAL_BANK_ACCOUNTS_V IEB
                ON IEB.BANK_ACCOUNT_ID = IEBA.EXT_BANK_ACCOUNT_ID
             WHERE IEBA.BANK_ACCOUNT_NUM = X_HEADER_REC.OPP_ACCOUNT_CODE
               AND IEB.BANK_NAME IS NOT NULL;

            SELECT CBB.BANK_PARTY_ID,
                   CBB.BRANCH_PARTY_ID
              INTO X_HEADER_REC.ERP_BANK_PARTY_ID,
                   X_HEADER_REC.ERP_BRANCH_PARTY_ID
              FROM (SELECT DISTINCT CBB.BANK_PARTY_ID,
                                    CBB.BRANCH_PARTY_ID
                      FROM APPS.CE_BANK_BRANCHES_V CBB
                     WHERE CBB.BANK_NAME = L_BANK_NAME
                       AND CBB.BANK_BRANCH_NAME = X_HEADER_REC.OPP_ACCOUNT_NAME
                       AND (CBB.BANK_END_DATE IS NULL OR
                           TRUNC(CBB.BANK_END_DATE) > TRUNC(SYSDATE))
                       AND (CBB.END_DATE IS NULL OR
                           TRUNC(CBB.END_DATE) > TRUNC(SYSDATE))) CBB;

            LOG_MSG('按银行账号和收款方户名回填 PARTY_ID 成功，OPP_ACCOUNT_CODE=' ||
                    X_HEADER_REC.OPP_ACCOUNT_CODE || ', BANK_NAME=' || L_BANK_NAME ||
                    ', OPP_ACCOUNT_NAME=' || X_HEADER_REC.OPP_ACCOUNT_NAME ||
                    ', ERP_BANK_PARTY_ID=' || X_HEADER_REC.ERP_BANK_PARTY_ID ||
                    ', ERP_BRANCH_PARTY_ID=' || X_HEADER_REC.ERP_BRANCH_PARTY_ID,
                    'PARSE_REIMB_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('按银行账号和收款方户名未找到有效银行/分行，保留 PARTY_ID 原值，OPP_ACCOUNT_CODE=' ||
                       X_HEADER_REC.OPP_ACCOUNT_CODE || ', OPP_ACCOUNT_NAME=' ||
                       X_HEADER_REC.OPP_ACCOUNT_NAME,
                       'PARSE_REIMB_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按银行账号和收款方户名找到多个有效银行/分行，保留 PARTY_ID 原值，OPP_ACCOUNT_CODE=' ||
                       X_HEADER_REC.OPP_ACCOUNT_CODE || ', OPP_ACCOUNT_NAME=' ||
                       X_HEADER_REC.OPP_ACCOUNT_NAME,
                       'PARSE_REIMB_INVOICE_HEADER');
         END;
      END IF;
      X_HEADER_REC.OPP_PROVINCE             := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_PROVINCE');
      X_HEADER_REC.OPP_CITY                 := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_CITY');
      X_HEADER_REC.CAPITAL_MODEL            := JSON_EXT.GET_STRING(P_JSON_DATA, 'CAPITAL_MODEL');
      X_HEADER_REC.ATTRIBUTE_CATEGORY       := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE_CATEGORY');
      -- ATTRIBUTE1 ~ ATTRIBUTE19：弹性域字段，按 CUX_REIMB_INVOICE_H 表定义
      X_HEADER_REC.ATTRIBUTE1               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE1');
      X_HEADER_REC.ATTRIBUTE2               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE2');
      X_HEADER_REC.ATTRIBUTE3               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE3');
      X_HEADER_REC.ATTRIBUTE4               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE4');
      X_HEADER_REC.ATTRIBUTE5               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE5');
      X_HEADER_REC.ATTRIBUTE6               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE6');
      X_HEADER_REC.ATTRIBUTE7               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE7');
      X_HEADER_REC.ATTRIBUTE8               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE8');
      X_HEADER_REC.ATTRIBUTE9               := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE9');
      X_HEADER_REC.ATTRIBUTE10              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE10');
      X_HEADER_REC.ATTRIBUTE11              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE11');
      X_HEADER_REC.ATTRIBUTE13              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE13');
      X_HEADER_REC.ATTRIBUTE14              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE14');
      X_HEADER_REC.ATTRIBUTE15              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE15');
      X_HEADER_REC.ATTRIBUTE16              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE16');
      X_HEADER_REC.ATTRIBUTE17              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE17');
      X_HEADER_REC.ATTRIBUTE18              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE18');
      X_HEADER_REC.ATTRIBUTE19              := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE19');

      X_HEADER_REC.CREATION_DATE     := SYSDATE;
      X_HEADER_REC.CREATED_BY        := GET_USER_ID;
      X_HEADER_REC.LAST_UPDATE_DATE  := SYSDATE;
      X_HEADER_REC.LAST_UPDATED_BY   := GET_USER_ID;
      X_HEADER_REC.LAST_UPDATE_LOGIN := GET_LOGIN_ID;

      LOG_MSG('发票头解析完成，INVOICE_INTERFACE_ID=' || X_HEADER_REC.INVOICE_INTERFACE_ID ||
              ', INVOICE_NUM=' || X_HEADER_REC.INVOICE_NUM, 'PARSE_REIMB_INVOICE_HEADER');
   END PARSE_REIMB_INVOICE_HEADER;

   /*===============================================================
     Program Name:   PARSE_REIMB_INVOICE_LINE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   解析发票行 JSON 到中间表行记录
     Parameters  :
                  in     P_LINE_JSON        -- 行 JSON 对象
                  in     P_HEADER_ID        -- 头接口 ID
                  in     P_LINE_INDEX       -- 当前行序号
                  in out X_LINE_REC         -- 发票行记录

     Return      :   无
     Description :
                  行字段直接按 CUX_REIMB_INVOICE_L 表字段名读取；
                  未传 INVOICE_LINE_ID 时使用发票行序列生成。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-05-12   echizen_hua       增加采购订单号和物料编码解析
     V1.2      2026-06-15   echizen_hua       增加 PO 匹配数量解析
   ===============================================================*/
   PROCEDURE PARSE_REIMB_INVOICE_LINE(P_LINE_JSON  IN JSON,
                                      P_HEADER_ID  IN NUMBER,
                                      P_LINE_INDEX IN NUMBER,
                                      X_LINE_REC   IN OUT CUX_REIMB_INVOICE_L%ROWTYPE) IS
   BEGIN
      X_LINE_REC.INVOICE_INTERFACE_ID := P_HEADER_ID;
      -- 1.1 行内部主键统一由序列生成，不接收外部 INVOICE_LINE_ID。
      X_LINE_REC.INVOICE_LINE_ID      := EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL;

      -- 1.2 解析 HEC 来源行 ID，作为行级幂等和重复校验依据。
      X_LINE_REC.SOURCE_LINE_ID      := JSON_EXT.GET_STRING(P_LINE_JSON, 'SOURCE_LINE_ID');
      X_LINE_REC.LINE_NUMBER         := NVL(GET_NUMBER_VALUE(P_LINE_JSON, 'LINE_NUMBER'), P_LINE_INDEX);
      X_LINE_REC.DESCRIPTION         := JSON_EXT.GET_STRING(P_LINE_JSON, 'DESCRIPTION');
      X_LINE_REC.ENTERED_AMOUNT      := GET_NUMBER_VALUE(P_LINE_JSON, 'ENTERED_AMOUNT');
      -- 1.3 解析采购订单号、物料编码和 PO 匹配数量，按发票行原始业务信息落入中间表。
      X_LINE_REC.PO_NUMBER           := JSON_EXT.GET_STRING(P_LINE_JSON, 'PO_NUMBER');
      X_LINE_REC.ITEM_CODE           := JSON_EXT.GET_STRING(P_LINE_JSON, 'ITEM_CODE');
      X_LINE_REC.MATCH_QUANTITY      := GET_NUMBER_VALUE(P_LINE_JSON, 'MATCH_QUANTITY');
      X_LINE_REC.ATTRIBUTE1          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE1');
      X_LINE_REC.ATTRIBUTE2          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE2');
      X_LINE_REC.ATTRIBUTE3          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE3');
      X_LINE_REC.ATTRIBUTE4          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE4');
      X_LINE_REC.ATTRIBUTE5          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE5');
      X_LINE_REC.ATTRIBUTE6          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE6');
      X_LINE_REC.ATTRIBUTE7          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE7');
      X_LINE_REC.ATTRIBUTE8          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE8');
      X_LINE_REC.ATTRIBUTE9          := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE9');
      X_LINE_REC.ATTRIBUTE10         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE10');
      X_LINE_REC.ATTRIBUTE11         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE11');
      X_LINE_REC.ATTRIBUTE12         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE12');
      X_LINE_REC.ATTRIBUTE13         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE13');
      X_LINE_REC.ATTRIBUTE14         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE14');
      X_LINE_REC.ATTRIBUTE15         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE15');
      X_LINE_REC.CODE_COMBINATION_ID := GET_NUMBER_VALUE(P_LINE_JSON, 'CODE_COMBINATION_ID');
      -- SEGMENT1 ~ SEGMENT15：科目段字段，按 CUX_REIMB_INVOICE_L 表定义
      X_LINE_REC.SEGMENT1            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT1');
      X_LINE_REC.SEGMENT2            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT2');
      X_LINE_REC.SEGMENT3            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT3');
      X_LINE_REC.SEGMENT4            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT4');
      X_LINE_REC.SEGMENT5            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT5');
      X_LINE_REC.SEGMENT6            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT6');
      X_LINE_REC.SEGMENT7            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT7');
      X_LINE_REC.SEGMENT8            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT8');
      X_LINE_REC.SEGMENT9            := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT9');
      X_LINE_REC.SEGMENT10           := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT10');
      X_LINE_REC.SEGMENT11           := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT11');
      X_LINE_REC.SEGMENT12           := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT12');
      X_LINE_REC.SEGMENT13           := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT13');
      X_LINE_REC.SEGMENT14           := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT14');
      X_LINE_REC.SEGMENT15           := JSON_EXT.GET_STRING(P_LINE_JSON, 'SEGMENT15');

      -- 1.4 初始化行级处理状态，后续生成 AP 发票时按行回写 COMPLETE/ERROR。
      X_LINE_REC.PROCESS_STATUS   := G_NEW_STATUS;
      X_LINE_REC.PROCESS_MSG      := NULL;

      X_LINE_REC.CREATION_DATE     := SYSDATE;
      X_LINE_REC.CREATED_BY        := GET_USER_ID;
      X_LINE_REC.LAST_UPDATE_DATE  := SYSDATE;
      X_LINE_REC.LAST_UPDATED_BY   := GET_USER_ID;
      X_LINE_REC.LAST_UPDATE_LOGIN := GET_LOGIN_ID;
   END PARSE_REIMB_INVOICE_LINE;

   /*===============================================================
     Program Name:   VALIDATE_REIMB_INVOICE_HEADER
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   校验发票头必填字段
     Parameters  :
                  in     P_HEADER_REC       -- 发票头记录
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  按 CUX_REIMB_INVOICE_H 当前 NOT NULL 字段做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-05-19   echizen_hua       新增接收日期范围合理性校验：START <= END
     V1.2      2026-06-12   echizen_hua       新增应付发票头业务主数据前置校验
   ===============================================================*/
   PROCEDURE VALIDATE_REIMB_INVOICE_HEADER(P_HEADER_REC    IN CUX_REIMB_INVOICE_H%ROWTYPE,
                                           X_RETURN_STATUS OUT VARCHAR2,
                                           X_RETURN_MESG   OUT VARCHAR2) IS
   BEGIN
      LOG_MSG('开始校验发票头，INVOICE_INTERFACE_ID=' || P_HEADER_REC.INVOICE_INTERFACE_ID, 'VALIDATE_REIMB_INVOICE_HEADER');

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      ADD_REQUIRED_MSG(P_HEADER_REC.SOURCE_ID, 'SOURCE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.INVOICE_NUM, 'INVOICE_NUM', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.INVOICE_TYPE_LOOKUP_CODE, 'INVOICE_TYPE_LOOKUP_CODE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.ORG_ID, 'ORG_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.INVOICE_DATE, 'INVOICE_DATE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.GL_DATE, 'GL_DATE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.ENTERED_AMOUNT, 'ENTERED_AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.ENTERED_CURRENCY_CODE, 'ENTERED_CURRENCY_CODE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.DESCRIPTION, 'DESCRIPTION', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.PROXY_USER, 'PROXY_USER', X_RETURN_MESG);
      -- V1.2 2026-05-25 echizen_hua: GROUP_ID 改为可不传；处理包按发票号/公司编码也可选数处理。
      -- V1.3 2026-05-25 echizen_hua: EMS_INVOICE_ID、EMS_INVOICE_NUM 仅作来源追溯字段，生成 AP 发票不依赖，改为可不传。
      ADD_REQUIRED_MSG(P_HEADER_REC.INT_STATUS, 'INT_STATUS', X_RETURN_MESG);

      -- 1.1 按 HEC 接收要求前置校验供应商、公司、供应商地点和收款银行信息。
      VALIDATE_REIMB_INVOICE_MASTER(P_HEADER_REC  => P_HEADER_REC,
                                    X_RETURN_MESG => X_RETURN_MESG);

      -- V1.1 2026-05-19 echizen_hua: PO 接收匹配前置校验
      -- 1.2 接收日期范围合理性：两端都填时必须 START <= END，
      --     否则后续 PO 匹配 SQL 会以空集走错支，最终触发 1042 误导性报错。
      IF P_HEADER_REC.RECEIVE_START_DATE IS NOT NULL
         AND P_HEADER_REC.RECEIVE_END_DATE IS NOT NULL
         AND P_HEADER_REC.RECEIVE_START_DATE > P_HEADER_REC.RECEIVE_END_DATE THEN
         APPEND_RETURN_MSG('接收开始日期不能晚于结束日期，RECEIVE_START_DATE=' ||
                           TO_CHAR(P_HEADER_REC.RECEIVE_START_DATE, 'YYYY-MM-DD') ||
                           '，RECEIVE_END_DATE=' ||
                           TO_CHAR(P_HEADER_REC.RECEIVE_END_DATE, 'YYYY-MM-DD') || ';',
                           X_RETURN_MESG);
      END IF;

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('发票头校验失败：' || X_RETURN_MESG, 'VALIDATE_REIMB_INVOICE_HEADER');
      ELSE
         LOG_MSG('发票头校验通过', 'VALIDATE_REIMB_INVOICE_HEADER');
      END IF;
   END VALIDATE_REIMB_INVOICE_HEADER;

   /*===============================================================
     Program Name:   VALIDATE_REIMB_INVOICE_LINE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   校验发票行必填字段
     Parameters  :
                  in     P_LINE_REC         -- 发票行记录
                  in     P_LINE_INDEX       -- 当前行序号
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  按 CUX_REIMB_INVOICE_L 当前 NOT NULL 字段做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-05-19   echizen_hua       新增 PO_NUMBER/ITEM_CODE 组合校验，用于驱动处理包侧 PO 接收匹配路径
     V1.2      2026-06-12   echizen_hua       新增 SEGMENT1~SEGMENT7 有效值和父值校验
     V1.3      2026-06-15   echizen_hua       新增 PO_NUMBER 有值时采购订单头有效性校验
     V1.4      2026-06-15   echizen_hua       新增 PO 供应商/地点与发票头供应商/地点一致性校验
     V1.5      2026-06-23   echizen_hua       放开 PO_NUMBER 与 ITEM_CODE 同填限制，ITEM_CODE 为空时按 PO 号匹配
    ===============================================================*/
   PROCEDURE VALIDATE_REIMB_INVOICE_LINE(P_LINE_REC      IN CUX_REIMB_INVOICE_L%ROWTYPE,
                                          P_LINE_INDEX    IN NUMBER,
                                          P_COMPANY_CODE  IN NUMBER,
                                          P_HEADER_VENDOR_ID IN NUMBER,
                                          P_HEADER_VENDOR_SITE_ID IN NUMBER,
                                          X_RETURN_STATUS OUT VARCHAR2,
                                          X_RETURN_MESG   OUT VARCHAR2) IS
      L_PREFIX VARCHAR2(100);
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;
      L_PREFIX        := '第' || P_LINE_INDEX || '行';

      ADD_REQUIRED_MSG(P_LINE_REC.SOURCE_LINE_ID, L_PREFIX || '.SOURCE_LINE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.ENTERED_AMOUNT, L_PREFIX || '.ENTERED_AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT1, L_PREFIX || '.SEGMENT1', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT2, L_PREFIX || '.SEGMENT2', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT3, L_PREFIX || '.SEGMENT3', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT4, L_PREFIX || '.SEGMENT4', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT5, L_PREFIX || '.SEGMENT5', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT6, L_PREFIX || '.SEGMENT6', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.SEGMENT7, L_PREFIX || '.SEGMENT7', X_RETURN_MESG);

      -- 1.1 PO_NUMBER 与 ITEM_CODE 不再要求同时填写：
      --     PO_NUMBER 有值时走 PO 接收匹配路径，ITEM_CODE 为空表示不限定物料；
      --     PO_NUMBER 为空时不触发 PO 号前置校验，保持原费用报销接收路径。

      -- 1.2 PO_NUMBER 有值时，接收阶段前置校验 PO 头在当前公司下存在且有效，
      --     避免无效采购订单进入中间表后才在处理包 PO 接收匹配阶段失败。
      IF P_LINE_REC.PO_NUMBER IS NOT NULL THEN
         VALIDATE_REIMB_LINE_PO(P_COMPANY_CODE => P_COMPANY_CODE,
                                 P_LINE_REC      => P_LINE_REC,
                                 P_HEADER_VENDOR_ID => P_HEADER_VENDOR_ID,
                                 P_HEADER_VENDOR_SITE_ID => P_HEADER_VENDOR_SITE_ID,
                                 P_PREFIX        => L_PREFIX,
                                 X_RETURN_MESG   => X_RETURN_MESG);
      END IF;

      -- 1.3 7 段科目字段都已传值时，接收阶段前置校验值集有效性和父值口径，
      --     避免无效科目组合拖到处理包生成 CCID 时才报 1029。
      IF P_LINE_REC.SEGMENT1 IS NOT NULL
         AND P_LINE_REC.SEGMENT2 IS NOT NULL
         AND P_LINE_REC.SEGMENT3 IS NOT NULL
         AND P_LINE_REC.SEGMENT4 IS NOT NULL
         AND P_LINE_REC.SEGMENT5 IS NOT NULL
         AND P_LINE_REC.SEGMENT6 IS NOT NULL
         AND P_LINE_REC.SEGMENT7 IS NOT NULL THEN
         VALIDATE_REIMB_LINE_SEGMENTS(P_COMPANY_CODE => P_COMPANY_CODE,
                                      P_LINE_REC      => P_LINE_REC,
                                      P_PREFIX        => L_PREFIX,
                                      X_RETURN_MESG   => X_RETURN_MESG);
      END IF;

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('发票行校验失败：' || X_RETURN_MESG, 'VALIDATE_REIMB_INVOICE_LINE');
      END IF;
   END VALIDATE_REIMB_INVOICE_LINE;

   /*===============================================================
     Program Name:   PARSE_PREPAY_INVOICE_HEADER
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   解析预付款发票头 JSON 到中间表行记录
     Parameters  :
                  in     P_JSON_DATA       -- 请求 JSON 对象
                  in out X_HEADER_REC      -- 预付款头记录

     Return      :   无
     Description :
                  头字段直接按 CUX_CHECKS_REQUEST_H 表字段名读取；
                  CHECK_REQUEST_ID 使用头表序列生成，不要求外部传入。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-07-07   echizen_hua       ERP_USER_ID 按字符串用户编码接收
     V1.2      2026-07-08   echizen_hua       预付款支行编码回填增加去重
     V1.3      2026-07-15   liguanhua        预付款按 ATTRIBUTE3/ATTRIBUTE4 反查银行
     V1.4      2026-07-16   echizen_hua       REMARK 去分行并按 240 字节截断
   ===============================================================*/
   PROCEDURE PARSE_PREPAY_INVOICE_HEADER(P_JSON_DATA  IN JSON,
                                          X_HEADER_REC IN OUT CUX_CHECKS_REQUEST_H%ROWTYPE) IS
   BEGIN
      LOG_MSG('开始解析预付款发票头数据', 'PARSE_PREPAY_INVOICE_HEADER');

      X_HEADER_REC.CHECK_REQUEST_ID      := EMSTOERP.CUX_CHECKS_REQUEST_H_S.NEXTVAL;
      X_HEADER_REC.CHECK_REQUEST_NUMBER  := JSON_EXT.GET_STRING(P_JSON_DATA, 'CHECK_REQUEST_NUMBER');
      X_HEADER_REC.PAYMENT_TYPE          := JSON_EXT.GET_STRING(P_JSON_DATA, 'PAYMENT_TYPE');
      X_HEADER_REC.PAYMENT_TYPE_DESC     := JSON_EXT.GET_STRING(P_JSON_DATA, 'PAYMENT_TYPE_DESC');
      X_HEADER_REC.CHECK_ID              := GET_NUMBER_VALUE(P_JSON_DATA, 'CHECK_ID');
      X_HEADER_REC.CHECK_NUMBER          := JSON_EXT.GET_STRING(P_JSON_DATA, 'CHECK_NUMBER');
      X_HEADER_REC.EXPORT_FLAG           := JSON_EXT.GET_STRING(P_JSON_DATA, 'EXPORT_FLAG');
      X_HEADER_REC.MODULE_FLAG           := JSON_EXT.GET_STRING(P_JSON_DATA, 'MODULE_FLAG');
      X_HEADER_REC.VENDOR_ID             := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_ID');
      X_HEADER_REC.VENDOR_CODE           := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_CODE');
      /**
       * @Description
          v1.1 2026-05-28 echizen_hua 调用方未传 VENDOR_ID 时，根据供应商编码 VENDOR_CODE 回填供应商 ID，参考报销发票实现。
       * @Author echizen_hua
       * @Date 2026-05-28
       **/
      -- 1.1 普通供应商场景允许调用方只传供应商编码；查不到或查到多条时保留为空，交由处理包既有供应商校验返回明确错误。
      IF X_HEADER_REC.VENDOR_ID IS NULL AND X_HEADER_REC.VENDOR_CODE IS NOT NULL THEN
         LOG_MSG('VENDOR_ID 为空，开始按供应商编码回填，VENDOR_CODE=' ||
                 X_HEADER_REC.VENDOR_CODE,
                 'PARSE_PREPAY_INVOICE_HEADER');
         BEGIN
            SELECT PV.VENDOR_ID
              INTO X_HEADER_REC.VENDOR_ID
              FROM PO_VENDORS PV
             WHERE PV.SEGMENT1 = X_HEADER_REC.VENDOR_CODE
               AND NVL(PV.END_DATE_ACTIVE, SYSDATE) >= SYSDATE;

            LOG_MSG('按供应商编码回填 VENDOR_ID 成功，VENDOR_CODE=' ||
                    X_HEADER_REC.VENDOR_CODE || ', VENDOR_ID=' ||
                    X_HEADER_REC.VENDOR_ID,
                    'PARSE_PREPAY_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('按供应商编码未找到有效供应商，保留 VENDOR_ID 为空，VENDOR_CODE=' ||
                       X_HEADER_REC.VENDOR_CODE,
                       'PARSE_PREPAY_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按供应商编码找到多个有效供应商，保留 VENDOR_ID 为空，VENDOR_CODE=' ||
                       X_HEADER_REC.VENDOR_CODE,
                       'PARSE_PREPAY_INVOICE_HEADER');
         END;
      END IF;
      X_HEADER_REC.VENDOR_NAME           := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_NAME');
      X_HEADER_REC.VENDOR_SITE_ID        := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_SITE_ID');
      X_HEADER_REC.VENDOR_ADDRESS        := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_ADDRESS');
      X_HEADER_REC.AMOUNT                := GET_NUMBER_VALUE(P_JSON_DATA, 'AMOUNT');
      X_HEADER_REC.CURRENCY_CODE         := JSON_EXT.GET_STRING(P_JSON_DATA, 'CURRENCY_CODE');
      X_HEADER_REC.CHECK_DATE            := GET_DATE_VALUE(P_JSON_DATA, 'CHECK_DATE');
      X_HEADER_REC.GL_DATE               := GET_DATE_VALUE(P_JSON_DATA, 'GL_DATE');
      /**
       * @Description
          v1.2 2026-05-28 echizen_hua 调用方未传 CHECK_DATE 时，使用 GL_DATE 兜底，避免 NOT NULL 列写入失败。
       * @Author echizen_hua
       * @Date 2026-05-28
       **/
      -- 1.2 CHECK_DATE 是 CUX_CHECKS_REQUEST_H 的 NOT NULL 列；调用方未传时按 GL_DATE 兜底，保证落表成功。
      IF X_HEADER_REC.CHECK_DATE IS NULL AND X_HEADER_REC.GL_DATE IS NOT NULL THEN
         X_HEADER_REC.CHECK_DATE := X_HEADER_REC.GL_DATE;
         LOG_MSG('CHECK_DATE 为空，按 GL_DATE 回填，GL_DATE=' ||
                 TO_CHAR(X_HEADER_REC.GL_DATE, 'YYYY-MM-DD HH24:MI:SS'),
                 'PARSE_PREPAY_INVOICE_HEADER');
      END IF;
      X_HEADER_REC.INVOICE_NUM           := JSON_EXT.GET_STRING(P_JSON_DATA, 'INVOICE_NUM');
      X_HEADER_REC.DEBIT_ASSET_CODE_ID   := GET_NUMBER_VALUE(P_JSON_DATA, 'DEBIT_ASSET_CODE_ID');
      X_HEADER_REC.DEBIT_ASSET_CODE_CONC := JSON_EXT.GET_STRING(P_JSON_DATA, 'DEBIT_ASSET_CODE_CONC');
      X_HEADER_REC.DEBIT_ASSET_CODE_DESC := JSON_EXT.GET_STRING(P_JSON_DATA, 'DEBIT_ASSET_CODE_DESC');
      -- 1.3 STATUS 为业务状态字段，接收预付款发票时固定置空，不接收外部入参。
      X_HEADER_REC.STATUS                := NULL;
      -- 1.3.1 REMARK 先去分行字符，再按 CUX_CHECKS_REQUEST_H.REMARK 240 字节上限截断。
      X_HEADER_REC.REMARK                := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'REMARK'),
                                                                     G_REMARK_MAX_BYTES,
                                                                     'REMARK',
                                                                     'PARSE_PREPAY_INVOICE_HEADER');
      X_HEADER_REC.ORG_ID                := GET_NUMBER_VALUE(P_JSON_DATA, 'ORG_ID');
      X_HEADER_REC.ATTRIBUTE_CATEGORY    := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE_CATEGORY');
      -- ATTRIBUTE1 ~ ATTRIBUTE18：弹性域字段，按 CUX_CHECKS_REQUEST_H 表定义
      X_HEADER_REC.ATTRIBUTE1            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE1');
      X_HEADER_REC.ATTRIBUTE2            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE2');
      X_HEADER_REC.ATTRIBUTE3            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE3');
      X_HEADER_REC.ATTRIBUTE4            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE4');
      X_HEADER_REC.ATTRIBUTE5            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE5');
      X_HEADER_REC.ATTRIBUTE6            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE6');
      X_HEADER_REC.ATTRIBUTE7            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE7');
      X_HEADER_REC.ATTRIBUTE8            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE8');
      X_HEADER_REC.ATTRIBUTE9            := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE9');
      X_HEADER_REC.ATTRIBUTE10           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE10');
      X_HEADER_REC.ATTRIBUTE11           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE11');
      X_HEADER_REC.ATTRIBUTE12           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE12');
      X_HEADER_REC.ATTRIBUTE13           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE13');
      X_HEADER_REC.ATTRIBUTE14           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE14');
      X_HEADER_REC.ATTRIBUTE15           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE15');
      X_HEADER_REC.ATTRIBUTE16           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE16');
      X_HEADER_REC.ATTRIBUTE17           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE17');
      X_HEADER_REC.ATTRIBUTE18           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE18');
      X_HEADER_REC.OPP_NAME              := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_NAME');
      X_HEADER_REC.OPP_ACCOUNT_CODE      := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_ACCOUNT_CODE');
      X_HEADER_REC.ERP_BANK_PARTY_ID     := GET_NUMBER_VALUE(P_JSON_DATA, 'ERP_BANK_PARTY_ID');
      X_HEADER_REC.ERP_BRANCH_PARTY_ID   := GET_NUMBER_VALUE(P_JSON_DATA, 'ERP_BRANCH_PARTY_ID');
      -- 1.4 ERP_USER_ID 为费控用户编码，允许 AF000855 等字符串。
      X_HEADER_REC.ERP_USER_ID           := TRIM(JSON_EXT.GET_STRING(P_JSON_DATA, 'ERP_USER_ID'));
      X_HEADER_REC.OPP_ACCOUNT_NAME      := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_ACCOUNT_NAME');
      X_HEADER_REC.OPP_ACCOUNT_BANK      := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_ACCOUNT_BANK');
      /**
       * @Description
          v1.3 2026-05-28 echizen_hua 调用方未传 ERP_BANK_PARTY_ID/ERP_BRANCH_PARTY_ID 时，
                                       根据 OPP_ACCOUNT_BANK（支行编码）反查 CE_BANK_BRANCHES_V 一次性回填两个 PARTY_ID。
       * @Author echizen_hua
       * @Date 2026-05-28
       **/
      -- 1.3 ERP_BANK_PARTY_ID/ERP_BRANCH_PARTY_ID 任一为空且支行编码非空时，按 BRANCH_NUMBER 反查 EBS 标准银行视图；
      --     同一支行编码可能存在重复视图行，先按银行/分行 PARTY_ID 去重再回填。
      --     查不到或多条命中时保留原值为空，交由后续业务自行判断处理。
      IF (X_HEADER_REC.ERP_BANK_PARTY_ID IS NULL OR X_HEADER_REC.ERP_BRANCH_PARTY_ID IS NULL)
         AND X_HEADER_REC.OPP_ACCOUNT_BANK IS NOT NULL THEN
         LOG_MSG('ERP_BANK_PARTY_ID/ERP_BRANCH_PARTY_ID 为空，开始按支行编码回填，OPP_ACCOUNT_BANK=' ||
                 X_HEADER_REC.OPP_ACCOUNT_BANK,
                 'PARSE_PREPAY_INVOICE_HEADER');
         BEGIN
            SELECT CBB.BANK_PARTY_ID, CBB.BRANCH_PARTY_ID
              INTO X_HEADER_REC.ERP_BANK_PARTY_ID, X_HEADER_REC.ERP_BRANCH_PARTY_ID
              FROM (SELECT DISTINCT CBB.BANK_PARTY_ID,
                                    CBB.BRANCH_PARTY_ID
                      FROM APPS.CE_BANK_BRANCHES_V CBB
                     WHERE CBB.BRANCH_NUMBER = X_HEADER_REC.OPP_ACCOUNT_BANK
                       AND (CBB.END_DATE IS NULL OR CBB.END_DATE >= TRUNC(SYSDATE))) CBB;

            LOG_MSG('按支行编码回填成功，OPP_ACCOUNT_BANK=' ||
                    X_HEADER_REC.OPP_ACCOUNT_BANK || ', ERP_BANK_PARTY_ID=' ||
                    X_HEADER_REC.ERP_BANK_PARTY_ID || ', ERP_BRANCH_PARTY_ID=' ||
                    X_HEADER_REC.ERP_BRANCH_PARTY_ID,
                    'PARSE_PREPAY_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('按支行编码未找到有效支行，保留 PARTY_ID 为空，OPP_ACCOUNT_BANK=' ||
                       X_HEADER_REC.OPP_ACCOUNT_BANK,
                       'PARSE_PREPAY_INVOICE_HEADER');
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按支行编码找到多个有效支行，保留 PARTY_ID 为空，OPP_ACCOUNT_BANK=' ||
                       X_HEADER_REC.OPP_ACCOUNT_BANK,
                       'PARSE_PREPAY_INVOICE_HEADER');
         END;
      END IF;
      -- 1.4 预付款优先按头 ATTRIBUTE4(银行账号)+ATTRIBUTE3(支行名称) 反查银行/支行 PARTY_ID。
      --     兼容：账号也可来自 OPP_ACCOUNT_CODE；若账号表暂无该账号，则仅按支行名称从 CE_BANK_BRANCHES_V 反查。
      IF (X_HEADER_REC.ERP_BANK_PARTY_ID IS NULL OR X_HEADER_REC.ERP_BRANCH_PARTY_ID IS NULL)
         AND NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4) IS NOT NULL THEN
         LOG_MSG('ERP_BANK_PARTY_ID/ERP_BRANCH_PARTY_ID 为空，开始按 ATTRIBUTE3/ATTRIBUTE4 反查银行信息，BANK_ACCOUNT=' ||
                 NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4) ||
                 ', BRANCH_NAME=' || X_HEADER_REC.ATTRIBUTE3,
                 'PARSE_PREPAY_INVOICE_HEADER');
         BEGIN
            -- 1.4.1 先按银行账号匹配 IBY 账号，再关联支行；ATTRIBUTE3 有值时要求支行名称一致。
            SELECT CBB.BANK_PARTY_ID,
                   CBB.BRANCH_PARTY_ID
              INTO X_HEADER_REC.ERP_BANK_PARTY_ID,
                   X_HEADER_REC.ERP_BRANCH_PARTY_ID
              FROM (SELECT DISTINCT CBB.BANK_PARTY_ID,
                                    CBB.BRANCH_PARTY_ID
                      FROM IBY.IBY_EXT_BANK_ACCOUNTS IEBA
                      JOIN APPS.CE_BANK_BRANCHES_V CBB
                        ON CBB.BRANCH_PARTY_ID = IEBA.BRANCH_ID
                     WHERE NVL(IEBA.BANK_ACCOUNT_NUM_ELECTRONIC, IEBA.BANK_ACCOUNT_NUM) =
                           NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4)
                       AND (X_HEADER_REC.ATTRIBUTE3 IS NULL OR
                           CBB.BANK_BRANCH_NAME = X_HEADER_REC.ATTRIBUTE3)
                       AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(IEBA.START_DATE), TRUNC(SYSDATE))
                                              AND NVL(TRUNC(IEBA.END_DATE), TRUNC(SYSDATE))
                       AND (CBB.END_DATE IS NULL OR CBB.END_DATE >= TRUNC(SYSDATE))) CBB;

            LOG_MSG('按 ATTRIBUTE4 账号反查 PARTY_ID 成功，BANK_ACCOUNT=' ||
                    NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4) ||
                    ', BRANCH_NAME=' || X_HEADER_REC.ATTRIBUTE3 ||
                    ', ERP_BANK_PARTY_ID=' || X_HEADER_REC.ERP_BANK_PARTY_ID ||
                    ', ERP_BRANCH_PARTY_ID=' || X_HEADER_REC.ERP_BRANCH_PARTY_ID,
                    'PARSE_PREPAY_INVOICE_HEADER');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               -- 1.4.2 账号表未命中时，若 ATTRIBUTE3 有支行名称，则按支行名称兜底反查。
               IF X_HEADER_REC.ATTRIBUTE3 IS NOT NULL THEN
                  BEGIN
                     SELECT CBB.BANK_PARTY_ID,
                            CBB.BRANCH_PARTY_ID
                       INTO X_HEADER_REC.ERP_BANK_PARTY_ID,
                            X_HEADER_REC.ERP_BRANCH_PARTY_ID
                       FROM (SELECT DISTINCT CBB.BANK_PARTY_ID,
                                             CBB.BRANCH_PARTY_ID
                               FROM APPS.CE_BANK_BRANCHES_V CBB
                              WHERE CBB.BANK_BRANCH_NAME = X_HEADER_REC.ATTRIBUTE3
                                AND (CBB.END_DATE IS NULL OR CBB.END_DATE >= TRUNC(SYSDATE))) CBB;

                     LOG_MSG('按 ATTRIBUTE3 支行名称兜底反查 PARTY_ID 成功，BRANCH_NAME=' ||
                             X_HEADER_REC.ATTRIBUTE3 ||
                             ', ERP_BANK_PARTY_ID=' || X_HEADER_REC.ERP_BANK_PARTY_ID ||
                             ', ERP_BRANCH_PARTY_ID=' || X_HEADER_REC.ERP_BRANCH_PARTY_ID,
                             'PARSE_PREPAY_INVOICE_HEADER');
                  EXCEPTION
                     WHEN NO_DATA_FOUND THEN
                        LOG_MSG('按 ATTRIBUTE3/ATTRIBUTE4 未找到有效银行/支行，保留 PARTY_ID 为空，BANK_ACCOUNT=' ||
                                NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4) ||
                                ', BRANCH_NAME=' || X_HEADER_REC.ATTRIBUTE3,
                                'PARSE_PREPAY_INVOICE_HEADER');
                     WHEN TOO_MANY_ROWS THEN
                        LOG_MSG('按 ATTRIBUTE3 支行名称找到多个有效银行/支行，保留 PARTY_ID 为空，BRANCH_NAME=' ||
                                X_HEADER_REC.ATTRIBUTE3,
                                'PARSE_PREPAY_INVOICE_HEADER');
                  END;
               ELSE
                  LOG_MSG('按 ATTRIBUTE4 账号未找到有效银行/支行，且 ATTRIBUTE3 为空，保留 PARTY_ID 为空，BANK_ACCOUNT=' ||
                          NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4),
                          'PARSE_PREPAY_INVOICE_HEADER');
               END IF;
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('按 ATTRIBUTE3/ATTRIBUTE4 找到多个有效银行/支行，保留 PARTY_ID 为空，BANK_ACCOUNT=' ||
                       NVL(X_HEADER_REC.OPP_ACCOUNT_CODE, X_HEADER_REC.ATTRIBUTE4) ||
                       ', BRANCH_NAME=' || X_HEADER_REC.ATTRIBUTE3,
                       'PARSE_PREPAY_INVOICE_HEADER');
         END;
      END IF;
      -- 1.5 ATTRIBUTE2 为空时按银行 PARTY_ID 回填；ATTRIBUTE3 保留费控传入支行名称，不覆盖成 BRANCH_PARTY_ID。
      X_HEADER_REC.ATTRIBUTE2 := NVL(X_HEADER_REC.ATTRIBUTE2, TO_CHAR(X_HEADER_REC.ERP_BANK_PARTY_ID));
      X_HEADER_REC.OPP_PROVINCE          := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_PROVINCE');
      X_HEADER_REC.OPP_CITY              := JSON_EXT.GET_STRING(P_JSON_DATA, 'OPP_CITY');
      X_HEADER_REC.ACCOUNT_FLAG          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ACCOUNT_FLAG');
      -- 1.2 内部接口 ID 不接收外部入参，避免调用方覆盖系统内部标识。
      X_HEADER_REC.INTERFACE_ID          := NULL;
      LOG_MSG('开始解析预付款发票来源字段 SOURCE_ID、SOURCE 和 PROXY_USER', 'PARSE_PREPAY_INVOICE_HEADER');
      -- 1.1 解析预付款发票来源头 ID、来源系统和代办人，防重口径使用 SOURCE + SOURCE_ID。
      X_HEADER_REC.SOURCE_ID             := JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_ID');
      -- 1.3 SOURCE 固定使用内部 HEC 来源编码，避免外部传入值导致处理包按 N_HEC 锁定不到数据。
      X_HEADER_REC.SOURCE                := G_SOURCE;
      X_HEADER_REC.PROXY_USER            := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'PROXY_USER'), 'HEC');
      -- 1.2 外部未传 EMS_CHECK_ID 时，回填 SOURCE_ID，沿用来源单号作为校验主键。
      X_HEADER_REC.EMS_CHECK_ID          := NVL(GET_NUMBER_VALUE(P_JSON_DATA, 'EMS_CHECK_ID'),
                                               X_HEADER_REC.SOURCE_ID);
      -- 1.3 外部未传 EMS_CHECK_NUM 时，回填 CHECK_REQUEST_NUMBER，满足下游必填和单号追踪口径。
      X_HEADER_REC.EMS_CHECK_NUM         := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'EMS_CHECK_NUM'),
                                               X_HEADER_REC.CHECK_REQUEST_NUMBER);
      X_HEADER_REC.INT_STATUS            := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_STATUS'), G_NEW_STATUS);
      X_HEADER_REC.INT_MES               := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_MES');
      X_HEADER_REC.INT_CODE              := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_CODE');

      X_HEADER_REC.CREATION_DATE    := SYSDATE;
      X_HEADER_REC.CREATED_BY       := GET_USER_ID;
      X_HEADER_REC.LAST_UPDATE_DATE := SYSDATE;
      X_HEADER_REC.LAST_UPDATED_BY   := GET_USER_ID;
      -- 2026-05-02 echizen_hua: CUX_CHECKS_REQUEST_H 当前表结构无 LAST_UPDATE_LOGIN 字段，避免 %ROWTYPE 编译失败。

      LOG_MSG('预付款发票头解析完成，CHECK_REQUEST_ID=' || X_HEADER_REC.CHECK_REQUEST_ID ||
              ', CHECK_REQUEST_NUMBER=' || X_HEADER_REC.CHECK_REQUEST_NUMBER, 'PARSE_PREPAY_INVOICE_HEADER');
   END PARSE_PREPAY_INVOICE_HEADER;

   /*===============================================================
     Program Name:   PARSE_PREPAY_INVOICE_LINE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   解析预付款发票行 JSON 到中间表行记录
     Parameters  :
                  in     P_LINE_JSON        -- 行 JSON 对象
                  in     P_HEADER_ID        -- 头请求 ID
                  in     P_LINE_INDEX       -- 当前行序号
                  in out X_LINE_REC         -- 预付款行记录

     Return      :   无
     Description :
                  行字段直接按 CUX_CHECKS_REQUEST_L 表字段名读取；
                  CHECK_REQUEST_ID 自动取头表生成的主键。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-07-16   echizen_hua       REMARK 去分行并按 240 字节截断
   ===============================================================*/
   PROCEDURE PARSE_PREPAY_INVOICE_LINE(P_LINE_JSON  IN JSON,
                                       P_HEADER_ID  IN NUMBER,
                                       P_LINE_INDEX IN NUMBER,
                                       X_LINE_REC   IN OUT CUX_CHECKS_REQUEST_L%ROWTYPE) IS
   BEGIN
      X_LINE_REC.CHECK_REQUEST_ID   := P_HEADER_ID;
      -- 1.1 解析预付款发票来源行 ID，防重口径与应付发票行保持一致。
      X_LINE_REC.SOURCE_LINE_ID      := JSON_EXT.GET_STRING(P_LINE_JSON, 'SOURCE_LINE_ID');
      X_LINE_REC.INVOICE_ID         := GET_NUMBER_VALUE(P_LINE_JSON, 'INVOICE_ID');
      /**
       * @Description
          v1.4 2026-05-28 echizen_hua 调用方未传 INVOICE_ID 时，按 SOURCE_LINE_ID 兜底；
                                       仅当 SOURCE_LINE_ID 是纯数字时安全转换，否则保留 INVOICE_ID 为空。
       * @Author echizen_hua
       * @Date 2026-05-28
       **/
      -- 1.2 INVOICE_ID 为空且 SOURCE_LINE_ID 是纯数字时回填，避免非数字字符串触发 ORA-01722。
      IF X_LINE_REC.INVOICE_ID IS NULL
         AND X_LINE_REC.SOURCE_LINE_ID IS NOT NULL
         AND REGEXP_LIKE(X_LINE_REC.SOURCE_LINE_ID, '^\d+$') THEN
         X_LINE_REC.INVOICE_ID := TO_NUMBER(X_LINE_REC.SOURCE_LINE_ID);
         LOG_MSG('INVOICE_ID 为空，按 SOURCE_LINE_ID 回填，SOURCE_LINE_ID=' ||
                 X_LINE_REC.SOURCE_LINE_ID || ', INVOICE_ID=' ||
                 X_LINE_REC.INVOICE_ID,
                 'PARSE_PREPAY_INVOICE_LINE');
      END IF;
      X_LINE_REC.INVOICE_NUM        := JSON_EXT.GET_STRING(P_LINE_JSON, 'INVOICE_NUM');
      X_LINE_REC.PAYMENT_NUM        := GET_NUMBER_VALUE(P_LINE_JSON, 'PAYMENT_NUM');
      X_LINE_REC.AMOUNT             := GET_NUMBER_VALUE(P_LINE_JSON, 'AMOUNT');
      X_LINE_REC.PAYMENT_AMOUNT     := GET_NUMBER_VALUE(P_LINE_JSON, 'PAYMENT_AMOUNT');
      X_LINE_REC.VENDOR_ID          := GET_NUMBER_VALUE(P_LINE_JSON, 'VENDOR_ID');
      -- 1.3 REMARK 先去分行字符，再按 CUX_CHECKS_REQUEST_L.REMARK 240 字节上限截断。
      X_LINE_REC.REMARK             := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_LINE_JSON, 'REMARK'),
                                                                G_REMARK_MAX_BYTES,
                                                                'LINE.REMARK',
                                                                'PARSE_PREPAY_INVOICE_LINE');
      X_LINE_REC.ORG_ID             := GET_NUMBER_VALUE(P_LINE_JSON, 'ORG_ID');
      X_LINE_REC.ATTRIBUTE_CATEGORY := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE_CATEGORY');
      X_LINE_REC.ATTRIBUTE1         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE1');
      X_LINE_REC.ATTRIBUTE2         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE2');
      X_LINE_REC.ATTRIBUTE3         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE3');
      X_LINE_REC.ATTRIBUTE4         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE4');
      X_LINE_REC.ATTRIBUTE5         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE5');
      X_LINE_REC.ATTRIBUTE6         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE6');
      X_LINE_REC.ATTRIBUTE7         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE7');
      X_LINE_REC.ATTRIBUTE8         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE8');
      X_LINE_REC.ATTRIBUTE9         := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE9');
      X_LINE_REC.ATTRIBUTE10        := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE10');
      X_LINE_REC.ATTRIBUTE11        := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE11');
      X_LINE_REC.ATTRIBUTE12        := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE12');
      X_LINE_REC.ATTRIBUTE13        := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE13');
      X_LINE_REC.ATTRIBUTE14        := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE14');
      X_LINE_REC.ATTRIBUTE15        := JSON_EXT.GET_STRING(P_LINE_JSON, 'ATTRIBUTE15');
      X_LINE_REC.VENDOR_SITE_ID     := GET_NUMBER_VALUE(P_LINE_JSON, 'VENDOR_SITE_ID');
      X_LINE_REC.ERP_BATCH_NAME     := JSON_EXT.GET_STRING(P_LINE_JSON, 'ERP_BATCH_NAME');
      X_LINE_REC.DETAIL_BUDGET_ITEM := JSON_EXT.GET_STRING(P_LINE_JSON, 'DETAIL_BUDGET_ITEM');
      X_LINE_REC.PROCESS_STATUS     := NVL(JSON_EXT.GET_STRING(P_LINE_JSON, 'PROCESS_STATUS'), G_NEW_STATUS);
      X_LINE_REC.PROCESS_MSG        := NULL;
      -- 1.2 行内部接口 ID 不接收外部入参，避免调用方覆盖系统内部标识。
      X_LINE_REC.INTERFACE_ID       := NULL;

      X_LINE_REC.CREATION_DATE    := SYSDATE;
      X_LINE_REC.CREATED_BY       := GET_USER_ID;
      X_LINE_REC.LAST_UPDATE_DATE := SYSDATE;
      X_LINE_REC.LAST_UPDATED_BY   := GET_USER_ID;
      -- 2026-05-02 echizen_hua: CUX_CHECKS_REQUEST_L 当前表结构无 LAST_UPDATE_LOGIN 字段，避免 %ROWTYPE 编译失败。
   END PARSE_PREPAY_INVOICE_LINE;

   /*===============================================================
     Program Name:   VALIDATE_PREPAY_INVOICE_HEADER
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   校验预付款发票头必填字段
     Parameters  :
                  in     P_HEADER_REC       -- 预付款头记录
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  按 CUX_CHECKS_REQUEST_H 当前 NOT NULL 字段做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE VALIDATE_PREPAY_INVOICE_HEADER(P_HEADER_REC    IN CUX_CHECKS_REQUEST_H%ROWTYPE,
                                            X_RETURN_STATUS OUT VARCHAR2,
                                            X_RETURN_MESG   OUT VARCHAR2) IS
   BEGIN
      LOG_MSG('开始校验预付款发票头，CHECK_REQUEST_ID=' || P_HEADER_REC.CHECK_REQUEST_ID, 'VALIDATE_PREPAY_INVOICE_HEADER');

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      ADD_REQUIRED_MSG(P_HEADER_REC.SOURCE, 'SOURCE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.SOURCE_ID, 'SOURCE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.CHECK_REQUEST_NUMBER, 'CHECK_REQUEST_NUMBER', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.AMOUNT, 'AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.CURRENCY_CODE, 'CURRENCY_CODE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.CHECK_DATE, 'CHECK_DATE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.ORG_ID, 'ORG_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.PROXY_USER, 'PROXY_USER', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.EMS_CHECK_ID, 'EMS_CHECK_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.EMS_CHECK_NUM, 'EMS_CHECK_NUM', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_HEADER_REC.INT_STATUS, 'INT_STATUS', X_RETURN_MESG);

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('预付款发票头校验失败：' || X_RETURN_MESG, 'VALIDATE_PREPAY_INVOICE_HEADER');
      ELSE
         LOG_MSG('预付款发票头校验通过', 'VALIDATE_PREPAY_INVOICE_HEADER');
      END IF;
   END VALIDATE_PREPAY_INVOICE_HEADER;

   /*===============================================================
     Program Name:   VALIDATE_PREPAY_INVOICE_LINE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   校验预付款发票行必填字段
     Parameters  :
                  in     P_LINE_REC         -- 预付款行记录
                  in     P_LINE_INDEX       -- 当前行序号
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  按 CUX_CHECKS_REQUEST_L 当前 NOT NULL 字段做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE VALIDATE_PREPAY_INVOICE_LINE(P_LINE_REC      IN CUX_CHECKS_REQUEST_L%ROWTYPE,
                                          P_LINE_INDEX    IN NUMBER,
                                          X_RETURN_STATUS OUT VARCHAR2,
                                          X_RETURN_MESG   OUT VARCHAR2) IS
      L_PREFIX VARCHAR2(100);
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;
      L_PREFIX        := '第' || P_LINE_INDEX || '行';

      ADD_REQUIRED_MSG(P_LINE_REC.SOURCE_LINE_ID, L_PREFIX || '.SOURCE_LINE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.INVOICE_NUM, L_PREFIX || '.INVOICE_NUM', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.AMOUNT, L_PREFIX || '.AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.PAYMENT_AMOUNT, L_PREFIX || '.PAYMENT_AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_LINE_REC.ORG_ID, L_PREFIX || '.ORG_ID', X_RETURN_MESG);

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('预付款发票行校验失败：' || X_RETURN_MESG, 'VALIDATE_PREPAY_INVOICE_LINE');
      END IF;
   END VALIDATE_PREPAY_INVOICE_LINE;

   /*===============================================================
     Program Name:   SAVE_REIMB_INVOICE_DOC
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   解析并插入 HEC 报销发票头行数据
     Parameters  :
                  in     P_REQUEST_DATA     -- JSON 请求报文
                  out    X_SOURCE_NUM       -- 来源单号/发票号
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  参考 CUX_OM_ORDER_MIDGRP_PKG 的头行接收流程。
                  先完成头和全部行的解析校验，再统一插入头行，
                  杜绝有头无行或头先落库、行后失败的情况。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
     V1.1      2026-05-12   echizen_hua       增加接收期间、采购订单号和物料编码落库
     V1.2      2026-06-23   echizen_hua       接收期间内新增 PO 匹配行重复与混合行前置校验
     V1.3      2026-06-25   echizen_hua       LINE 改用 JSON_TABLE 一次解析，并批量校验 PO 与科目段
     V1.4      2026-06-25   echizen_hua       PO 前置校验调整为整单至少一行有效 PO 即放行
   ===============================================================*/
   PROCEDURE SAVE_REIMB_INVOICE_DOC(P_REQUEST_DATA  IN CLOB,
                                    X_SOURCE_NUM    OUT VARCHAR2,
                                    X_RETURN_STATUS OUT VARCHAR2,
                                    X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME      VARCHAR2(50) := 'SAVE_REIMB_INVOICE_DOC';
      L_JSON_DATA     JSON;
      L_HEADER_REC    CUX_REIMB_INVOICE_H%ROWTYPE;
      L_LINE_REC      CUX_REIMB_INVOICE_L%ROWTYPE;
      L_LINE_TBL      T_REIMB_INVOICE_LINE_TBL;
      L_LINE_NO_MAP   T_INDEX_MAP;
      L_SEEN_LINE_MAP T_VARCHAR_FLAG_MAP;
      L_SEEN_SRC_MAP  T_VARCHAR_FLAG_MAP;
      TYPE T_MSG_MAP IS TABLE OF VARCHAR2(1000) INDEX BY VARCHAR2(500);
      L_SEGMENT_MSG_MAP       T_MSG_MAP;
      L_DISTINCT_PO_MAP       T_VARCHAR_FLAG_MAP;
      L_SEGMENT_VALUE_MAP     T_VARCHAR_FLAG_MAP;
      L_PO_NUMBER_LIST        SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
      L_SEGMENT_VALUE_LIST    SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
      L_LINE_COUNT    NUMBER := 0;
      L_RAW_LINE_COUNT NUMBER := 0;
      L_LINE_MSG      VARCHAR2(4000);
      L_ALL_LINE_MSG  VARCHAR2(4000);
      L_EXISTS        NUMBER;
      L_LINE_AMOUNT_TOTAL    NUMBER   := 0;
      L_LINE_HAS_NULL_AMOUNT BOOLEAN  := FALSE;
      L_DUP_KEY       VARCHAR2(500);
      L_BULK_IDX      PLS_INTEGER;
      L_BULK_ERR      PLS_INTEGER;
      E_BULK_ERRORS   EXCEPTION;
      PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);

      FUNCTION GET_NUMBER_TEXT_VALUE(P_TEXT IN VARCHAR2,
                                     P_KEY  IN VARCHAR2) RETURN NUMBER IS
         L_NUMBER_TEXT     VARCHAR2(200);
         L_NUMBER_TEXT_RAW VARCHAR2(200);
      BEGIN
         L_NUMBER_TEXT     := P_TEXT;
         L_NUMBER_TEXT_RAW := P_TEXT;

         IF L_NUMBER_TEXT IS NULL THEN
            RETURN NULL;
         END IF;

         L_NUMBER_TEXT := TRIM(L_NUMBER_TEXT);

         IF NOT REGEXP_LIKE(L_NUMBER_TEXT,
                            '^[+-]?(([[:digit:]]+(\.[[:digit:]]*)?)|(\.[[:digit:]]+))([eE][+-]?[[:digit:]]+)?$') THEN
            RAISE_APPLICATION_ERROR(-20002,
                                    '字段【' || P_KEY || '】数字格式错误，当前值=' ||
                                    L_NUMBER_TEXT_RAW || '，请传入合法数字');
         END IF;

         RETURN TO_NUMBER(L_NUMBER_TEXT);
      EXCEPTION
         WHEN OTHERS THEN
            LOG_MSG('数字文本解析失败: KEY=' || P_KEY || ', 原始值=' ||
                    L_NUMBER_TEXT_RAW || ', ERR=' || SQLERRM,
                    L_API_NAME);
         RAISE;
      END GET_NUMBER_TEXT_VALUE;

      PROCEDURE ADD_DISTINCT_PO(P_PO_NUMBER IN VARCHAR2) IS
      BEGIN
         IF P_PO_NUMBER IS NULL THEN
            RETURN;
         END IF;

         IF NOT L_DISTINCT_PO_MAP.EXISTS(P_PO_NUMBER) THEN
            L_DISTINCT_PO_MAP(P_PO_NUMBER) := 'Y';
            L_PO_NUMBER_LIST.EXTEND;
            L_PO_NUMBER_LIST(L_PO_NUMBER_LIST.COUNT) := P_PO_NUMBER;
         END IF;
      END ADD_DISTINCT_PO;

      PROCEDURE ADD_DISTINCT_SEGMENT(P_SEGMENT_NAME  IN VARCHAR2,
                                     P_SEGMENT_VALUE IN VARCHAR2) IS
         L_SEGMENT_KEY VARCHAR2(500);
      BEGIN
         IF P_SEGMENT_VALUE IS NULL THEN
            RETURN;
         END IF;

         L_SEGMENT_KEY := P_SEGMENT_NAME || '|' || P_SEGMENT_VALUE;

         IF NOT L_SEGMENT_VALUE_MAP.EXISTS(L_SEGMENT_KEY) THEN
            L_SEGMENT_VALUE_MAP(L_SEGMENT_KEY) := 'Y';
            L_SEGMENT_VALUE_LIST.EXTEND;
            L_SEGMENT_VALUE_LIST(L_SEGMENT_VALUE_LIST.COUNT) := L_SEGMENT_KEY;
         END IF;
      END ADD_DISTINCT_SEGMENT;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
            LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      PARSE_REIMB_INVOICE_HEADER(P_JSON_DATA  => L_JSON_DATA,
                                 X_HEADER_REC => L_HEADER_REC);

      X_SOURCE_NUM := L_HEADER_REC.INVOICE_NUM;

      VALIDATE_REIMB_INVOICE_HEADER(P_HEADER_REC    => L_HEADER_REC,
                                    X_RETURN_STATUS => X_RETURN_STATUS,
                                    X_RETURN_MESG   => X_RETURN_MESG);
      RAISE_EXCEPTION(X_RETURN_STATUS);

      -- 2.1 使用 JSON_TABLE 一次性展开 LINE 数组，避免大批量行逐行 PLJSON 解析超时。
      L_ALL_LINE_MSG := NULL;
      BEGIN
         FOR REC_LINE IN (SELECT JT.*
                            FROM JSON_TABLE(P_REQUEST_DATA,
                                            '$.LINE[*]'
                                            COLUMNS(RN FOR ORDINALITY,
                                                    SOURCE_LINE_ID VARCHAR2(4000) PATH '$.SOURCE_LINE_ID' NULL ON ERROR,
                                                    LINE_NUMBER_TXT VARCHAR2(4000) PATH '$.LINE_NUMBER' NULL ON ERROR,
                                                    DESCRIPTION VARCHAR2(4000) PATH '$.DESCRIPTION' NULL ON ERROR,
                                                    ENTERED_AMOUNT_TXT VARCHAR2(4000) PATH '$.ENTERED_AMOUNT' NULL ON ERROR,
                                                    PO_NUMBER VARCHAR2(4000) PATH '$.PO_NUMBER' NULL ON ERROR,
                                                    ITEM_CODE VARCHAR2(4000) PATH '$.ITEM_CODE' NULL ON ERROR,
                                                    MATCH_QUANTITY_TXT VARCHAR2(4000) PATH '$.MATCH_QUANTITY' NULL ON ERROR,
                                                    ATTRIBUTE1 VARCHAR2(4000) PATH '$.ATTRIBUTE1' NULL ON ERROR,
                                                    ATTRIBUTE2 VARCHAR2(4000) PATH '$.ATTRIBUTE2' NULL ON ERROR,
                                                    ATTRIBUTE3 VARCHAR2(4000) PATH '$.ATTRIBUTE3' NULL ON ERROR,
                                                    ATTRIBUTE4 VARCHAR2(4000) PATH '$.ATTRIBUTE4' NULL ON ERROR,
                                                    ATTRIBUTE5 VARCHAR2(4000) PATH '$.ATTRIBUTE5' NULL ON ERROR,
                                                    ATTRIBUTE6 VARCHAR2(4000) PATH '$.ATTRIBUTE6' NULL ON ERROR,
                                                    ATTRIBUTE7 VARCHAR2(4000) PATH '$.ATTRIBUTE7' NULL ON ERROR,
                                                    ATTRIBUTE8 VARCHAR2(4000) PATH '$.ATTRIBUTE8' NULL ON ERROR,
                                                    ATTRIBUTE9 VARCHAR2(4000) PATH '$.ATTRIBUTE9' NULL ON ERROR,
                                                    ATTRIBUTE10 VARCHAR2(4000) PATH '$.ATTRIBUTE10' NULL ON ERROR,
                                                    ATTRIBUTE11 VARCHAR2(4000) PATH '$.ATTRIBUTE11' NULL ON ERROR,
                                                    ATTRIBUTE12 VARCHAR2(4000) PATH '$.ATTRIBUTE12' NULL ON ERROR,
                                                    ATTRIBUTE13 VARCHAR2(4000) PATH '$.ATTRIBUTE13' NULL ON ERROR,
                                                    ATTRIBUTE14 VARCHAR2(4000) PATH '$.ATTRIBUTE14' NULL ON ERROR,
                                                    ATTRIBUTE15 VARCHAR2(4000) PATH '$.ATTRIBUTE15' NULL ON ERROR,
                                                    CODE_COMBINATION_ID_TXT VARCHAR2(4000) PATH '$.CODE_COMBINATION_ID' NULL ON ERROR,
                                                    SEGMENT1 VARCHAR2(4000) PATH '$.SEGMENT1' NULL ON ERROR,
                                                    SEGMENT2 VARCHAR2(4000) PATH '$.SEGMENT2' NULL ON ERROR,
                                                    SEGMENT3 VARCHAR2(4000) PATH '$.SEGMENT3' NULL ON ERROR,
                                                    SEGMENT4 VARCHAR2(4000) PATH '$.SEGMENT4' NULL ON ERROR,
                                                    SEGMENT5 VARCHAR2(4000) PATH '$.SEGMENT5' NULL ON ERROR,
                                                    SEGMENT6 VARCHAR2(4000) PATH '$.SEGMENT6' NULL ON ERROR,
                                                    SEGMENT7 VARCHAR2(4000) PATH '$.SEGMENT7' NULL ON ERROR,
                                                    SEGMENT8 VARCHAR2(4000) PATH '$.SEGMENT8' NULL ON ERROR,
                                                    SEGMENT9 VARCHAR2(4000) PATH '$.SEGMENT9' NULL ON ERROR,
                                                    SEGMENT10 VARCHAR2(4000) PATH '$.SEGMENT10' NULL ON ERROR,
                                                    SEGMENT11 VARCHAR2(4000) PATH '$.SEGMENT11' NULL ON ERROR,
                                                    SEGMENT12 VARCHAR2(4000) PATH '$.SEGMENT12' NULL ON ERROR,
                                                    SEGMENT13 VARCHAR2(4000) PATH '$.SEGMENT13' NULL ON ERROR,
                                                    SEGMENT14 VARCHAR2(4000) PATH '$.SEGMENT14' NULL ON ERROR,
                                                    SEGMENT15 VARCHAR2(4000) PATH '$.SEGMENT15' NULL ON ERROR)) JT
                           ORDER BY JT.RN) LOOP
            L_RAW_LINE_COUNT := REC_LINE.RN;
            L_LINE_REC       := NULL;
            L_LINE_MSG       := NULL;

            -- 2.1.1 行字段赋值仍落到表 %ROWTYPE，长度和数字格式错误按原始行号返回。
            BEGIN
               L_LINE_REC.INVOICE_INTERFACE_ID := L_HEADER_REC.INVOICE_INTERFACE_ID;
               L_LINE_REC.INVOICE_LINE_ID      := EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL;
               L_LINE_REC.SOURCE_LINE_ID       := REC_LINE.SOURCE_LINE_ID;
               L_LINE_REC.LINE_NUMBER          := NVL(GET_NUMBER_TEXT_VALUE(REC_LINE.LINE_NUMBER_TXT, 'LINE_NUMBER'),
                                                      REC_LINE.RN);
               L_LINE_REC.DESCRIPTION          := REC_LINE.DESCRIPTION;
               L_LINE_REC.ENTERED_AMOUNT       := GET_NUMBER_TEXT_VALUE(REC_LINE.ENTERED_AMOUNT_TXT, 'ENTERED_AMOUNT');
               L_LINE_REC.PO_NUMBER            := REC_LINE.PO_NUMBER;
               L_LINE_REC.ITEM_CODE            := REC_LINE.ITEM_CODE;
               L_LINE_REC.MATCH_QUANTITY       := GET_NUMBER_TEXT_VALUE(REC_LINE.MATCH_QUANTITY_TXT, 'MATCH_QUANTITY');
               L_LINE_REC.ATTRIBUTE1           := REC_LINE.ATTRIBUTE1;
               L_LINE_REC.ATTRIBUTE2           := REC_LINE.ATTRIBUTE2;
               L_LINE_REC.ATTRIBUTE3           := REC_LINE.ATTRIBUTE3;
               L_LINE_REC.ATTRIBUTE4           := REC_LINE.ATTRIBUTE4;
               L_LINE_REC.ATTRIBUTE5           := REC_LINE.ATTRIBUTE5;
               L_LINE_REC.ATTRIBUTE6           := REC_LINE.ATTRIBUTE6;
               L_LINE_REC.ATTRIBUTE7           := REC_LINE.ATTRIBUTE7;
               L_LINE_REC.ATTRIBUTE8           := REC_LINE.ATTRIBUTE8;
               L_LINE_REC.ATTRIBUTE9           := REC_LINE.ATTRIBUTE9;
               L_LINE_REC.ATTRIBUTE10          := REC_LINE.ATTRIBUTE10;
               L_LINE_REC.ATTRIBUTE11          := REC_LINE.ATTRIBUTE11;
               L_LINE_REC.ATTRIBUTE12          := REC_LINE.ATTRIBUTE12;
               L_LINE_REC.ATTRIBUTE13          := REC_LINE.ATTRIBUTE13;
               L_LINE_REC.ATTRIBUTE14          := REC_LINE.ATTRIBUTE14;
               L_LINE_REC.ATTRIBUTE15          := REC_LINE.ATTRIBUTE15;
               L_LINE_REC.CODE_COMBINATION_ID  := GET_NUMBER_TEXT_VALUE(REC_LINE.CODE_COMBINATION_ID_TXT, 'CODE_COMBINATION_ID');
               L_LINE_REC.SEGMENT1             := REC_LINE.SEGMENT1;
               L_LINE_REC.SEGMENT2             := REC_LINE.SEGMENT2;
               L_LINE_REC.SEGMENT3             := REC_LINE.SEGMENT3;
               L_LINE_REC.SEGMENT4             := REC_LINE.SEGMENT4;
               L_LINE_REC.SEGMENT5             := REC_LINE.SEGMENT5;
               L_LINE_REC.SEGMENT6             := REC_LINE.SEGMENT6;
               L_LINE_REC.SEGMENT7             := REC_LINE.SEGMENT7;
               L_LINE_REC.SEGMENT8             := REC_LINE.SEGMENT8;
               L_LINE_REC.SEGMENT9             := REC_LINE.SEGMENT9;
               L_LINE_REC.SEGMENT10            := REC_LINE.SEGMENT10;
               L_LINE_REC.SEGMENT11            := REC_LINE.SEGMENT11;
               L_LINE_REC.SEGMENT12            := REC_LINE.SEGMENT12;
               L_LINE_REC.SEGMENT13            := REC_LINE.SEGMENT13;
               L_LINE_REC.SEGMENT14            := REC_LINE.SEGMENT14;
               L_LINE_REC.SEGMENT15            := REC_LINE.SEGMENT15;
               L_LINE_REC.PROCESS_STATUS       := G_NEW_STATUS;
               L_LINE_REC.PROCESS_MSG          := NULL;
               L_LINE_REC.CREATION_DATE        := SYSDATE;
               L_LINE_REC.CREATED_BY           := GET_USER_ID;
               L_LINE_REC.LAST_UPDATE_DATE     := SYSDATE;
               L_LINE_REC.LAST_UPDATED_BY      := GET_USER_ID;
               L_LINE_REC.LAST_UPDATE_LOGIN    := GET_LOGIN_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  L_LINE_MSG := '第' || REC_LINE.RN || '行解析失败:' ||
                                REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM),
                                               '^ORA-[0-9]+: ',
                                               '');
                  APPEND_RETURN_MSG(L_LINE_MSG || ';', L_ALL_LINE_MSG);
                  LOG_MSG('发票行解析失败，行序号=' || REC_LINE.RN || '：' || SQLERRM,
                          L_API_NAME);
            END;

            IF L_LINE_MSG IS NULL THEN
               ADD_REQUIRED_MSG(L_LINE_REC.SOURCE_LINE_ID, '第' || REC_LINE.RN || '行.SOURCE_LINE_ID', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.ENTERED_AMOUNT, '第' || REC_LINE.RN || '行.ENTERED_AMOUNT', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT1, '第' || REC_LINE.RN || '行.SEGMENT1', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT2, '第' || REC_LINE.RN || '行.SEGMENT2', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT3, '第' || REC_LINE.RN || '行.SEGMENT3', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT4, '第' || REC_LINE.RN || '行.SEGMENT4', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT5, '第' || REC_LINE.RN || '行.SEGMENT5', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT6, '第' || REC_LINE.RN || '行.SEGMENT6', L_LINE_MSG);
               ADD_REQUIRED_MSG(L_LINE_REC.SEGMENT7, '第' || REC_LINE.RN || '行.SEGMENT7', L_LINE_MSG);

               L_DUP_KEY := TO_CHAR(L_LINE_REC.LINE_NUMBER);
               IF L_SEEN_LINE_MAP.EXISTS(L_DUP_KEY) THEN
                  APPEND_RETURN_MSG('第' || REC_LINE.RN || '行.LINE_NUMBER重复，值=' ||
                                    L_DUP_KEY || ';',
                                    L_LINE_MSG);
               ELSE
                  L_SEEN_LINE_MAP(L_DUP_KEY) := 'Y';
               END IF;

               L_DUP_KEY := NVL(L_LINE_REC.SOURCE_LINE_ID, '#NULL#');
               IF L_SEEN_SRC_MAP.EXISTS(L_DUP_KEY) THEN
                  APPEND_RETURN_MSG('第' || REC_LINE.RN || '行.SOURCE_LINE_ID重复，值=' ||
                                    L_DUP_KEY || ';',
                                    L_LINE_MSG);
               ELSE
                  L_SEEN_SRC_MAP(L_DUP_KEY) := 'Y';
               END IF;

               IF L_LINE_MSG IS NULL THEN
               L_LINE_COUNT := L_LINE_COUNT + 1;
               -- 记录行金额是否存在 NULL，用于头行金额一致性校验前提判断
               IF L_LINE_REC.ENTERED_AMOUNT IS NULL THEN
                  L_LINE_HAS_NULL_AMOUNT := TRUE;
               END IF;
               L_LINE_AMOUNT_TOTAL := L_LINE_AMOUNT_TOTAL + NVL(L_LINE_REC.ENTERED_AMOUNT, 0);
               L_LINE_TBL(L_LINE_COUNT) := L_LINE_REC;
               L_LINE_NO_MAP(L_LINE_COUNT) := REC_LINE.RN;
               -- 2.1.2 解析成功的行同步收集 distinct 校验键，后续批量 SQL 不再重复解析大 JSON。
               ADD_DISTINCT_PO(L_LINE_REC.PO_NUMBER);
               ADD_DISTINCT_SEGMENT('SEGMENT1', L_LINE_REC.SEGMENT1);
               ADD_DISTINCT_SEGMENT('SEGMENT2', L_LINE_REC.SEGMENT2);
               ADD_DISTINCT_SEGMENT('SEGMENT3', L_LINE_REC.SEGMENT3);
               ADD_DISTINCT_SEGMENT('SEGMENT4', L_LINE_REC.SEGMENT4);
               ADD_DISTINCT_SEGMENT('SEGMENT5', L_LINE_REC.SEGMENT5);
               ADD_DISTINCT_SEGMENT('SEGMENT6', L_LINE_REC.SEGMENT6);
               ADD_DISTINCT_SEGMENT('SEGMENT7', L_LINE_REC.SEGMENT7);
               ELSE
                  APPEND_RETURN_MSG(L_LINE_MSG || ';', L_ALL_LINE_MSG);
                  LOG_MSG('发票行基础校验失败，行序号=' || REC_LINE.RN || '：' || L_LINE_MSG,
                          L_API_NAME);
               END IF;
            END IF;
         END LOOP;
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【LINE】解析异常：' || SQLERRM || '，请确保该字段存在且为数组;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      IF L_RAW_LINE_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '字段【LINE】不能为空，至少需要一条发票行;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      LOG_MSG('应付发票LINE数组解析完成，行数=' || L_RAW_LINE_COUNT, L_API_NAME);

      IF L_ALL_LINE_MSG IS NOT NULL THEN
         X_RETURN_MESG := L_ALL_LINE_MSG;
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 2.2 按 DISTINCT PO_NUMBER 批量校验整单是否至少存在一行有效 PO。
      --     业务要求：只要本单任一 PO 在当前公司下有效，即允许整单进入中间表；
      --     不再因其它行 PO 无效、PO+ITEM 重复或供应商地点不一致在接收阶段拦截。
      IF L_PO_NUMBER_LIST.COUNT > 0 THEN
         DECLARE
            L_ORG_ID         HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
            L_ORG_COUNT      NUMBER := 0;
            L_VALID_PO_COUNT NUMBER := 0;
         BEGIN
            SELECT COUNT(DISTINCT HOU.ORGANIZATION_ID),
                   MAX(HOU.ORGANIZATION_ID)
              INTO L_ORG_COUNT,
                   L_ORG_ID
              FROM HR_OPERATING_UNITS HOU
             WHERE CASE
                      WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN
                       TO_NUMBER(HOU.SHORT_CODE)
                   END = L_HEADER_REC.ORG_ID
               AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(HOU.DATE_FROM), TRUNC(SYSDATE))
                                      AND NVL(TRUNC(HOU.DATE_TO), TRUNC(SYSDATE));

            IF L_ORG_COUNT = 1 THEN
               SELECT COUNT(DISTINCT PH.PO_HEADER_ID)
                 INTO L_VALID_PO_COUNT
                 FROM TABLE(CAST(L_PO_NUMBER_LIST AS SYS.ODCIVARCHAR2LIST)) L,
                      PO_HEADERS_ALL PH
                WHERE PH.SEGMENT1 = L.COLUMN_VALUE
                  AND PH.ORG_ID = L_ORG_ID
                  AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
                  AND NVL(PH.ENABLED_FLAG, 'Y') = 'Y'
                  AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(PH.START_DATE_ACTIVE),
                                                 TRUNC(SYSDATE))
                                        AND NVL(TRUNC(PH.END_DATE_ACTIVE),
                                                 TRUNC(SYSDATE))
                  AND NVL(PH.CANCEL_FLAG, 'N') = 'N'
                  AND NVL(PH.CLOSED_CODE, 'OPEN') NOT IN ('CLOSED', 'FINALLY CLOSED');
            END IF;

            IF L_ORG_COUNT = 0 THEN
               APPEND_RETURN_MSG('PO校验失败：公司编码【ORG_ID=' ||
                                 L_HEADER_REC.ORG_ID ||
                                 '】不存在或已失效，无法校验 PO 归属; ',
                                 L_ALL_LINE_MSG);
            ELSIF L_ORG_COUNT > 1 THEN
               APPEND_RETURN_MSG('PO校验失败：公司编码【ORG_ID=' ||
                                 L_HEADER_REC.ORG_ID ||
                                 '】匹配到多个有效 OU，无法校验 PO 归属; ',
                                 L_ALL_LINE_MSG);
            ELSIF L_VALID_PO_COUNT = 0 THEN
               APPEND_RETURN_MSG('PO校验失败：本单所有行未找到当前公司下有效标准采购订单; ',
                                 L_ALL_LINE_MSG);
            ELSE
               LOG_MSG('PO校验通过：本单存在有效 PO 数量=' || L_VALID_PO_COUNT ||
                       '，不再逐行拦截无效 PO 或重复 PO+ITEM',
                       L_API_NAME);
            END IF;
         END;
      END IF;

      -- 2.3 按 DISTINCT 段值批量校验 SEGMENT1~SEGMENT7，避免每行重复访问值集。
      DECLARE
         L_CHART_OF_ACCOUNTS_ID NUMBER;
         L_SEGMENT_META_COUNT   NUMBER := 0;

         PROCEDURE APPEND_SEGMENT_ERROR(P_LINE_INDEX    IN NUMBER,
                                        P_SEGMENT_NAME  IN VARCHAR2,
                                        P_SEGMENT_VALUE IN VARCHAR2) IS
            L_SEGMENT_KEY VARCHAR2(500);
         BEGIN
            IF P_SEGMENT_VALUE IS NULL THEN
               RETURN;
            END IF;

            L_SEGMENT_KEY := P_SEGMENT_NAME || '|' || P_SEGMENT_VALUE;
            IF L_SEGMENT_MSG_MAP.EXISTS(L_SEGMENT_KEY) THEN
               APPEND_RETURN_MSG('第' || P_LINE_INDEX || '行.' ||
                                 L_SEGMENT_MSG_MAP(L_SEGMENT_KEY),
                                 L_ALL_LINE_MSG);
            END IF;
         END APPEND_SEGMENT_ERROR;
      BEGIN
         SELECT SOB.CHART_OF_ACCOUNTS_ID
           INTO L_CHART_OF_ACCOUNTS_ID
           FROM HR_OPERATING_UNITS HOU,
                GL_SETS_OF_BOOKS SOB
          WHERE SOB.SET_OF_BOOKS_ID = TO_NUMBER(HOU.SET_OF_BOOKS_ID)
            AND HOU.SHORT_CODE = TO_CHAR(L_HEADER_REC.ORG_ID);

         SELECT COUNT(1)
           INTO L_SEGMENT_META_COUNT
           FROM FND_ID_FLEX_SEGMENTS FIF
          WHERE FIF.APPLICATION_ID = 101
            AND FIF.ID_FLEX_CODE = 'GL#'
            AND FIF.ID_FLEX_NUM = L_CHART_OF_ACCOUNTS_ID
            AND FIF.ENABLED_FLAG = 'Y'
            AND FIF.APPLICATION_COLUMN_NAME IN
                ('SEGMENT1',
                 'SEGMENT2',
                 'SEGMENT3',
                 'SEGMENT4',
                 'SEGMENT5',
                 'SEGMENT6',
                 'SEGMENT7');

         IF L_SEGMENT_META_COUNT <> 7 THEN
            FOR I IN 1 .. L_LINE_TBL.COUNT LOOP
               APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(I) || '行.SEGMENT1~SEGMENT7: 账套【' ||
                                 L_CHART_OF_ACCOUNTS_ID ||
                                 '】未配置完整的 7 段科目结构，当前段定义数=' ||
                                 L_SEGMENT_META_COUNT || '; ',
                                 L_ALL_LINE_MSG);
            END LOOP;
         ELSE
            FOR REC_SEG IN (WITH DISTINCT_VALUES AS
                                (SELECT SUBSTR(COLUMN_VALUE, 1, 8) SEGMENT_NAME,
                                        SUBSTR(COLUMN_VALUE, 10) SEGMENT_VALUE
                                   FROM TABLE(CAST(L_SEGMENT_VALUE_LIST AS SYS.ODCIVARCHAR2LIST))),
                               SEGMENT_META AS
                                (SELECT FIF.APPLICATION_COLUMN_NAME,
                                        FIF.FLEX_VALUE_SET_ID,
                                        FVS.FLEX_VALUE_SET_NAME
                                   FROM FND_ID_FLEX_SEGMENTS FIF,
                                        FND_FLEX_VALUE_SETS FVS
                                  WHERE FVS.FLEX_VALUE_SET_ID = FIF.FLEX_VALUE_SET_ID
                                    AND FIF.APPLICATION_ID = 101
                                    AND FIF.ID_FLEX_CODE = 'GL#'
                                    AND FIF.ID_FLEX_NUM = L_CHART_OF_ACCOUNTS_ID
                                    AND FIF.ENABLED_FLAG = 'Y'
                                    AND FIF.APPLICATION_COLUMN_NAME IN
                                        ('SEGMENT1',
                                         'SEGMENT2',
                                         'SEGMENT3',
                                         'SEGMENT4',
                                         'SEGMENT5',
                                         'SEGMENT6',
                                         'SEGMENT7'))
                               SELECT DV.SEGMENT_NAME,
                                      DV.SEGMENT_VALUE,
                                      SM.FLEX_VALUE_SET_NAME,
                                      COUNT(FFV.FLEX_VALUE) VALUE_COUNT,
                                      SUM(CASE
                                             WHEN NVL(FFV.SUMMARY_FLAG, 'N') = 'Y' THEN
                                              1
                                             ELSE
                                              0
                                          END) PARENT_COUNT
                                 FROM DISTINCT_VALUES DV
                                 JOIN SEGMENT_META SM
                                   ON SM.APPLICATION_COLUMN_NAME = DV.SEGMENT_NAME
                                 LEFT JOIN FND_FLEX_VALUES FFV
                                   ON FFV.FLEX_VALUE_SET_ID = SM.FLEX_VALUE_SET_ID
                                  AND FFV.FLEX_VALUE = DV.SEGMENT_VALUE
                                  AND NVL(FFV.ENABLED_FLAG, 'Y') = 'Y'
                                  AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(FFV.START_DATE_ACTIVE),
                                                                 TRUNC(SYSDATE))
                                                         AND NVL(TRUNC(FFV.END_DATE_ACTIVE),
                                                                 TRUNC(SYSDATE))
                                GROUP BY DV.SEGMENT_NAME,
                                         DV.SEGMENT_VALUE,
                                         SM.FLEX_VALUE_SET_NAME
                               HAVING COUNT(FFV.FLEX_VALUE) = 0
                                   OR NVL(SUM(CASE
                                                WHEN NVL(FFV.SUMMARY_FLAG, 'N') = 'Y' THEN
                                                 1
                                                ELSE
                                                 0
                                             END), 0) > 0) LOOP
               IF REC_SEG.VALUE_COUNT = 0 THEN
                  L_SEGMENT_MSG_MAP(REC_SEG.SEGMENT_NAME || '|' || REC_SEG.SEGMENT_VALUE) :=
                     REC_SEG.SEGMENT_NAME || ': 值集【' ||
                     REC_SEG.FLEX_VALUE_SET_NAME || '】中不存在有效值【' ||
                     REC_SEG.SEGMENT_VALUE || '】; ';
               ELSE
                  L_SEGMENT_MSG_MAP(REC_SEG.SEGMENT_NAME || '|' || REC_SEG.SEGMENT_VALUE) :=
                     REC_SEG.SEGMENT_NAME || ': 值【' ||
                     REC_SEG.SEGMENT_VALUE || '】为父值，不允许接收; ';
               END IF;
            END LOOP;

            FOR I IN 1 .. L_LINE_TBL.COUNT LOOP
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT1', L_LINE_TBL(I).SEGMENT1);
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT2', L_LINE_TBL(I).SEGMENT2);
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT3', L_LINE_TBL(I).SEGMENT3);
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT4', L_LINE_TBL(I).SEGMENT4);
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT5', L_LINE_TBL(I).SEGMENT5);
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT6', L_LINE_TBL(I).SEGMENT6);
               APPEND_SEGMENT_ERROR(L_LINE_NO_MAP(I), 'SEGMENT7', L_LINE_TBL(I).SEGMENT7);
            END LOOP;
         END IF;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            FOR I IN 1 .. L_LINE_TBL.COUNT LOOP
               APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(I) ||
                                 '行.SEGMENT1~SEGMENT7: 未找到公司编码【' ||
                                 L_HEADER_REC.ORG_ID || '】对应的账套科目结构; ',
                                 L_ALL_LINE_MSG);
            END LOOP;
         WHEN TOO_MANY_ROWS THEN
            FOR I IN 1 .. L_LINE_TBL.COUNT LOOP
               APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(I) ||
                                 '行.SEGMENT1~SEGMENT7: 公司编码【' ||
                                 L_HEADER_REC.ORG_ID || '】匹配到多个账套科目结构; ',
                                 L_ALL_LINE_MSG);
            END LOOP;
         WHEN INVALID_NUMBER THEN
            FOR I IN 1 .. L_LINE_TBL.COUNT LOOP
               APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(I) ||
                                 '行.SEGMENT1~SEGMENT7: 公司编码【' ||
                                 L_HEADER_REC.ORG_ID || '】对应账套ID不是数字; ',
                                 L_ALL_LINE_MSG);
            END LOOP;
      END;

      IF L_ALL_LINE_MSG IS NOT NULL THEN
         X_RETURN_MESG := L_ALL_LINE_MSG;
         LOG_MSG('发票行批量校验失败：' || X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- V1.1 2026-05-19 echizen_hua: PO 接收匹配前置校验
      -- 3.0 行存在 PO 匹配（PO_NUMBER 不为空）时，
      --     头上 RECEIVE_START_DATE 与 RECEIVE_END_DATE 必须同时不为空，
      --     否则处理包侧 PO 接收事务查询无法收敛。
      DECLARE
         L_HAS_PO_LINE BOOLEAN := FALSE;
      BEGIN
         FOR I IN 1 .. L_LINE_TBL.COUNT LOOP
            IF L_LINE_TBL(I).PO_NUMBER IS NOT NULL THEN
               L_HAS_PO_LINE := TRUE;
               EXIT;
            END IF;
         END LOOP;

         IF L_HAS_PO_LINE
            AND (L_HEADER_REC.RECEIVE_START_DATE IS NULL
                 OR L_HEADER_REC.RECEIVE_END_DATE IS NULL) THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '存在 PO 接收匹配行（PO_NUMBER 不为空）时，' ||
                               '头上 RECEIVE_START_DATE 和 RECEIVE_END_DATE 必填；当前 ' ||
                               'RECEIVE_START_DATE=' ||
                               NVL(TO_CHAR(L_HEADER_REC.RECEIVE_START_DATE, 'YYYY-MM-DD'), '<空>') ||
                               '，RECEIVE_END_DATE=' ||
                               NVL(TO_CHAR(L_HEADER_REC.RECEIVE_END_DATE, 'YYYY-MM-DD'), '<空>') || ';';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;
      END;

      -- 3.1 校验应付发票头行金额一致性，避免非接收期间单据金额不一致进入中间表。
      --     前提：接收起止日期均为空，且头金额和所有行金额均不为 NULL；存在接收期间时允许头金额与行合计不一致。
      IF L_HEADER_REC.RECEIVE_START_DATE IS NULL
         AND L_HEADER_REC.RECEIVE_END_DATE IS NULL
         AND L_HEADER_REC.ENTERED_AMOUNT IS NOT NULL
         AND NOT L_LINE_HAS_NULL_AMOUNT THEN
         IF ROUND(L_HEADER_REC.ENTERED_AMOUNT, 2) <> ROUND(L_LINE_AMOUNT_TOTAL, 2) THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '发票头金额与行金额合计不一致，头金额=' ||
                               TO_CHAR(L_HEADER_REC.ENTERED_AMOUNT) || '，行金额合计=' ||
                               TO_CHAR(L_LINE_AMOUNT_TOTAL) || ';';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;
      ELSIF L_HEADER_REC.RECEIVE_START_DATE IS NOT NULL
            OR L_HEADER_REC.RECEIVE_END_DATE IS NOT NULL THEN
         LOG_MSG('存在接收期间，跳过发票头金额与行金额合计一致性校验，RECEIVE_START_DATE=' ||
                 NVL(TO_CHAR(L_HEADER_REC.RECEIVE_START_DATE, 'YYYY-MM-DD'), '<空>') ||
                 '，RECEIVE_END_DATE=' ||
                 NVL(TO_CHAR(L_HEADER_REC.RECEIVE_END_DATE, 'YYYY-MM-DD'), '<空>') ||
                 '，头金额=' || TO_CHAR(L_HEADER_REC.ENTERED_AMOUNT) ||
                 '，行金额合计=' || TO_CHAR(L_LINE_AMOUNT_TOTAL),
                 L_API_NAME);
      END IF;

      -- V1.5 2026-06-18 echizen_hua: 头级防重口径由 SOURCE + SOURCE_ID 调整为
      --      SOURCE + ORG_ID + INVOICE_NUM，与新唯一索引保持一致。
      LOG_MSG('开始校验应付发票头防重，SOURCE=' ||
              L_HEADER_REC.SOURCE || ', ORG_ID=' ||
              L_HEADER_REC.ORG_ID || ', INVOICE_NUM=' ||
              L_HEADER_REC.INVOICE_NUM, L_API_NAME);
      -- 3.1 校验应付发票头防重，口径与唯一索引 SOURCE + ORG_ID + INVOICE_NUM 保持一致：
      --     同一来源、同一公司下发票号不允许重复接收。
      SELECT COUNT(1)
        INTO L_EXISTS
        FROM DUAL
       WHERE EXISTS (SELECT 1
                       FROM CUX_REIMB_INVOICE_H
                      WHERE SOURCE = L_HEADER_REC.SOURCE
                        AND ORG_ID = L_HEADER_REC.ORG_ID
                        AND INVOICE_NUM = L_HEADER_REC.INVOICE_NUM);

      IF L_EXISTS > 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票已存在，SOURCE=' ||
                            L_HEADER_REC.SOURCE || '，ORG_ID=' ||
                            L_HEADER_REC.ORG_ID || '，INVOICE_NUM=' ||
                            L_HEADER_REC.INVOICE_NUM || '，不允许重复接收;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 4.1 使用数据库唯一索引兜底并发场景下的 SOURCE + ORG_ID + INVOICE_NUM 重复写入。
      BEGIN
         INSERT INTO CUX_REIMB_INVOICE_H
            (INVOICE_INTERFACE_ID,
             SOURCE_ID,
             INVOICE_NUM,
             INVOICE_TYPE_LOOKUP_CODE,
             BATCH_NAME,
             ORG_ID,
             INVOICE_DATE,
             GL_DATE,
             RECEIVE_START_DATE,
             RECEIVE_END_DATE,
             VENDOR_ID,
             VENDOR_NUM,
             VENDOR_NAME,
             VENDOR_SITE_ID,
             VENDOR_SITE_CODE,
             ENTERED_AMOUNT,
             ENTERED_CURRENCY_CODE,
             DESCRIPTION,
             EXCHANGE_RATE,
             EXCHANGE_RATE_TYPE,
             EXCHANGE_DATE,
             TERMS_ID,
             PAYMENT_METHOD_CODE,
             CHARGE_FLAG,
             LOAD_BATCH,
             LAST_UPDATE_DATE,
             LAST_UPDATED_BY,
             LAST_UPDATE_LOGIN,
             CREATION_DATE,
             CREATED_BY,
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
             PROXY_USER,
             INTERFACE_ID,
             GROUP_ID,
             EMS_INVOICE_ID,
             EMS_INVOICE_NUM,
             INT_STATUS,
             INT_MES,
             INT_CODE,
             SOURCE,
             OPP_NAME,
             OPP_ACCOUNT_CODE,
             ERP_BANK_PARTY_ID,
             ERP_BRANCH_PARTY_ID,
             ERP_USER_ID,
             OPP_ACCOUNT_NAME,
             OPP_ACCOUNT_BANK,
             OPP_PROVINCE,
             OPP_CITY,
             CAPITAL_MODEL,
             ATTRIBUTE_CATEGORY,
             ATTRIBUTE18,
             ATTRIBUTE19,
             ATTRIBUTE16,
             ATTRIBUTE17)
         VALUES
            (L_HEADER_REC.INVOICE_INTERFACE_ID,
             L_HEADER_REC.SOURCE_ID,
             L_HEADER_REC.INVOICE_NUM,
             L_HEADER_REC.INVOICE_TYPE_LOOKUP_CODE,
             L_HEADER_REC.BATCH_NAME,
             L_HEADER_REC.ORG_ID,
             L_HEADER_REC.INVOICE_DATE,
             L_HEADER_REC.GL_DATE,
             L_HEADER_REC.RECEIVE_START_DATE,
             L_HEADER_REC.RECEIVE_END_DATE,
             L_HEADER_REC.VENDOR_ID,
             L_HEADER_REC.VENDOR_NUM,
             L_HEADER_REC.VENDOR_NAME,
             L_HEADER_REC.VENDOR_SITE_ID,
             L_HEADER_REC.VENDOR_SITE_CODE,
             L_HEADER_REC.ENTERED_AMOUNT,
             L_HEADER_REC.ENTERED_CURRENCY_CODE,
             L_HEADER_REC.DESCRIPTION,
             L_HEADER_REC.EXCHANGE_RATE,
             L_HEADER_REC.EXCHANGE_RATE_TYPE,
             L_HEADER_REC.EXCHANGE_DATE,
             L_HEADER_REC.TERMS_ID,
             L_HEADER_REC.PAYMENT_METHOD_CODE,
             L_HEADER_REC.CHARGE_FLAG,
             L_HEADER_REC.LOAD_BATCH,
             L_HEADER_REC.LAST_UPDATE_DATE,
             L_HEADER_REC.LAST_UPDATED_BY,
             L_HEADER_REC.LAST_UPDATE_LOGIN,
             L_HEADER_REC.CREATION_DATE,
             L_HEADER_REC.CREATED_BY,
             L_HEADER_REC.ATTRIBUTE1,
             L_HEADER_REC.ATTRIBUTE2,
             L_HEADER_REC.ATTRIBUTE3,
             L_HEADER_REC.ATTRIBUTE4,
             L_HEADER_REC.ATTRIBUTE5,
             L_HEADER_REC.ATTRIBUTE6,
             L_HEADER_REC.ATTRIBUTE7,
             L_HEADER_REC.ATTRIBUTE8,
             L_HEADER_REC.ATTRIBUTE9,
             L_HEADER_REC.ATTRIBUTE10,
             L_HEADER_REC.ATTRIBUTE11,
             L_HEADER_REC.ATTRIBUTE12,
             L_HEADER_REC.ATTRIBUTE13,
             L_HEADER_REC.ATTRIBUTE14,
             L_HEADER_REC.ATTRIBUTE15,
             L_HEADER_REC.PROXY_USER,
             L_HEADER_REC.INTERFACE_ID,
             L_HEADER_REC.GROUP_ID,
             L_HEADER_REC.EMS_INVOICE_ID,
             L_HEADER_REC.EMS_INVOICE_NUM,
             L_HEADER_REC.INT_STATUS,
             L_HEADER_REC.INT_MES,
             L_HEADER_REC.INT_CODE,
             L_HEADER_REC.SOURCE,
             L_HEADER_REC.OPP_NAME,
             L_HEADER_REC.OPP_ACCOUNT_CODE,
             L_HEADER_REC.ERP_BANK_PARTY_ID,
             L_HEADER_REC.ERP_BRANCH_PARTY_ID,
             L_HEADER_REC.ERP_USER_ID,
             L_HEADER_REC.OPP_ACCOUNT_NAME,
             L_HEADER_REC.OPP_ACCOUNT_BANK,
             L_HEADER_REC.OPP_PROVINCE,
             L_HEADER_REC.OPP_CITY,
             L_HEADER_REC.CAPITAL_MODEL,
             L_HEADER_REC.ATTRIBUTE_CATEGORY,
             L_HEADER_REC.ATTRIBUTE18,
             L_HEADER_REC.ATTRIBUTE19,
             L_HEADER_REC.ATTRIBUTE16,
             L_HEADER_REC.ATTRIBUTE17);
         LOG_MSG('发票头已写入 CUX_REIMB_INVOICE_H，INVOICE_INTERFACE_ID=' ||
                 L_HEADER_REC.INVOICE_INTERFACE_ID, L_API_NAME);
      EXCEPTION
         WHEN DUP_VAL_ON_INDEX THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '发票已存在，SOURCE=' ||
                               L_HEADER_REC.SOURCE || '，ORG_ID=' ||
                               L_HEADER_REC.ORG_ID || '，INVOICE_NUM=' ||
                               L_HEADER_REC.INVOICE_NUM || '，不允许重复接收;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      -- 5.1 行插入使用 FORALL 批量绑定，减少 PL/SQL 和 SQL 引擎切换次数。
      BEGIN
         FORALL I IN 1 .. L_LINE_COUNT SAVE EXCEPTIONS
            INSERT INTO CUX_REIMB_INVOICE_L
               (INVOICE_INTERFACE_ID,
                INVOICE_LINE_ID,
                SOURCE_LINE_ID,
                LINE_NUMBER,
                DESCRIPTION,
                ENTERED_AMOUNT,
                PO_NUMBER,
                ITEM_CODE,
                MATCH_QUANTITY,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
                CREATION_DATE,
                CREATED_BY,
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
                CODE_COMBINATION_ID,
                SEGMENT1,
                SEGMENT2,
                SEGMENT3,
                SEGMENT4,
                SEGMENT5,
                SEGMENT6,
                SEGMENT7,
                SEGMENT8,
                SEGMENT9,
                SEGMENT10,
                SEGMENT11,
                SEGMENT12,
                SEGMENT13,
                SEGMENT14,
                SEGMENT15,
                PROCESS_STATUS,
                PROCESS_MSG)
            VALUES
               (L_LINE_TBL(I).INVOICE_INTERFACE_ID,
                L_LINE_TBL(I).INVOICE_LINE_ID,
                L_LINE_TBL(I).SOURCE_LINE_ID,
                L_LINE_TBL(I).LINE_NUMBER,
                L_LINE_TBL(I).DESCRIPTION,
                L_LINE_TBL(I).ENTERED_AMOUNT,
                L_LINE_TBL(I).PO_NUMBER,
                L_LINE_TBL(I).ITEM_CODE,
                L_LINE_TBL(I).MATCH_QUANTITY,
                L_LINE_TBL(I).LAST_UPDATE_DATE,
                L_LINE_TBL(I).LAST_UPDATED_BY,
                L_LINE_TBL(I).LAST_UPDATE_LOGIN,
                L_LINE_TBL(I).CREATION_DATE,
                L_LINE_TBL(I).CREATED_BY,
                L_LINE_TBL(I).ATTRIBUTE1,
                L_LINE_TBL(I).ATTRIBUTE2,
                L_LINE_TBL(I).ATTRIBUTE3,
                L_LINE_TBL(I).ATTRIBUTE4,
                L_LINE_TBL(I).ATTRIBUTE5,
                L_LINE_TBL(I).ATTRIBUTE6,
                L_LINE_TBL(I).ATTRIBUTE7,
                L_LINE_TBL(I).ATTRIBUTE8,
                L_LINE_TBL(I).ATTRIBUTE9,
                L_LINE_TBL(I).ATTRIBUTE10,
                L_LINE_TBL(I).ATTRIBUTE11,
                L_LINE_TBL(I).ATTRIBUTE12,
                L_LINE_TBL(I).ATTRIBUTE13,
                L_LINE_TBL(I).ATTRIBUTE14,
                L_LINE_TBL(I).ATTRIBUTE15,
                L_LINE_TBL(I).CODE_COMBINATION_ID,
                L_LINE_TBL(I).SEGMENT1,
                L_LINE_TBL(I).SEGMENT2,
                L_LINE_TBL(I).SEGMENT3,
                L_LINE_TBL(I).SEGMENT4,
                L_LINE_TBL(I).SEGMENT5,
                L_LINE_TBL(I).SEGMENT6,
                L_LINE_TBL(I).SEGMENT7,
                L_LINE_TBL(I).SEGMENT8,
                L_LINE_TBL(I).SEGMENT9,
                L_LINE_TBL(I).SEGMENT10,
                L_LINE_TBL(I).SEGMENT11,
                L_LINE_TBL(I).SEGMENT12,
                L_LINE_TBL(I).SEGMENT13,
                L_LINE_TBL(I).SEGMENT14,
                L_LINE_TBL(I).SEGMENT15,
                L_LINE_TBL(I).PROCESS_STATUS,
                L_LINE_TBL(I).PROCESS_MSG);
      EXCEPTION
         WHEN E_BULK_ERRORS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := NULL;
            FOR J IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
               L_BULK_IDX := SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;
               L_BULK_ERR := ABS(SQL%BULK_EXCEPTIONS(J).ERROR_CODE);

               -- 4.1 组装行批量写入异常，唯一键冲突带出 SOURCE_LINE_ID 便于定位。
               IF L_BULK_ERR = 1 THEN
                  APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(L_BULK_IDX) ||
                                    '行.SOURCE_LINE_ID已存在，值=' ||
                                    L_LINE_TBL(L_BULK_IDX).SOURCE_LINE_ID || ';',
                                    X_RETURN_MESG);
               ELSE
                  APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(L_BULK_IDX) ||
                                    '行写入失败，ORA-' || L_BULK_ERR ||
                                    '，SOURCE_LINE_ID=' ||
                                    L_LINE_TBL(L_BULK_IDX).SOURCE_LINE_ID ||
                                    '，LINE_NUMBER=' ||
                                    TO_CHAR(L_LINE_TBL(L_BULK_IDX).LINE_NUMBER) || ';',
                                    X_RETURN_MESG);
               END IF;
            END LOOP;
            LOG_MSG('发票行批量写入失败：' || X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;
      LOG_MSG('发票行已批量写入 CUX_REIMB_INVOICE_L，行数=' || L_LINE_COUNT, L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := '接收成功，发票编号=' || L_HEADER_REC.INVOICE_NUM ||
                         '，头接口ID=' || L_HEADER_REC.INVOICE_INTERFACE_ID ||
                         '，行数=' || L_LINE_COUNT;

      LOG_MSG(L_API_NAME || ' 处理完成：' || X_RETURN_MESG, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         IF X_RETURN_MESG IS NULL THEN
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':业务校验失败';
         ELSE
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':' || X_RETURN_MESG;
         END IF;
         LOG_MSG('业务异常：' || X_RETURN_MESG, L_API_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' ||
                 SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
   END SAVE_REIMB_INVOICE_DOC;

   /*===============================================================
     Program Name:   SAVE_PREPAY_INVOICE_DOC
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   解析并插入 HEC 预付款发票头行数据
     Parameters  :
                  in     P_REQUEST_DATA     -- JSON 请求报文
                  out    X_SOURCE_NUM       -- 来源单号/付款申请号
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  参考应付发票接收流程，先完成头和全部行的解析校验，
                  再统一插入 CUX_CHECKS_REQUEST_H、CUX_CHECKS_REQUEST_L，
                  杜绝有头无行或头先落库、行后失败的情况。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE SAVE_PREPAY_INVOICE_DOC(P_REQUEST_DATA  IN CLOB,
                                     X_SOURCE_NUM    OUT VARCHAR2,
                                     X_RETURN_STATUS OUT VARCHAR2,
                                     X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME             VARCHAR2(50) := 'SAVE_PREPAY_INVOICE_DOC';
      L_JSON_DATA            JSON;
      L_JSON_LIST            JSON_LIST;
      L_HEADER_REC           CUX_CHECKS_REQUEST_H%ROWTYPE;
      L_LINE_REC             CUX_CHECKS_REQUEST_L%ROWTYPE;
      L_LINE_TBL             T_PREPAY_INVOICE_LINE_TBL;
      L_LINE_NO_MAP          T_INDEX_MAP;
      L_SEEN_SRC_MAP         T_VARCHAR_FLAG_MAP;
      L_LINE_JSON            JSON;
      L_LINE_COUNT           NUMBER := 0;
      L_LINE_MSG             VARCHAR2(4000);
      L_ALL_LINE_MSG         VARCHAR2(4000);
      L_EXISTS               NUMBER;
      -- 1.1 定义预付款头行一致性校验变量，用于记录金额、组织和供应商差异。
      L_PAYMENT_AMOUNT_TOTAL NUMBER := 0;
      L_ORG_MISMATCH_MSG     VARCHAR2(1000);
      L_VENDOR_MISMATCH_MSG  VARCHAR2(1000);
      L_DUP_KEY              VARCHAR2(500);
      L_HAS_LINE_ERROR       BOOLEAN;
      L_BULK_IDX             PLS_INTEGER;
      L_BULK_ERR             PLS_INTEGER;
      E_BULK_ERRORS          EXCEPTION;
      PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
            LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      PARSE_PREPAY_INVOICE_HEADER(P_JSON_DATA  => L_JSON_DATA,
                                  X_HEADER_REC => L_HEADER_REC);

      X_SOURCE_NUM := L_HEADER_REC.CHECK_REQUEST_NUMBER;

      VALIDATE_PREPAY_INVOICE_HEADER(P_HEADER_REC    => L_HEADER_REC,
                                     X_RETURN_STATUS => X_RETURN_STATUS,
                                     X_RETURN_MESG   => X_RETURN_MESG);
      RAISE_EXCEPTION(X_RETURN_STATUS);

      -- 1.2 解析 LINE 数组异常时保留原始 SQLERRM，便于定位报文结构问题。
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'LINE');
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【LINE】解析异常：' || SQLERRM || '，请确保该字段存在且为数组;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      IF L_JSON_LIST IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '字段【LINE】不能为空，且必须是预付款发票行数组;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_JSON_LIST.COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '字段【LINE】不能为空，至少需要一条预付款发票行;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 2.1 行校验收集全部错误后统一返回，不再遇到首个错误即停止。
      L_ALL_LINE_MSG := NULL;
      LOG_MSG('预付款发票LINE数组解析完成，行数=' || L_JSON_LIST.COUNT, L_API_NAME);
      FOR I IN 1 .. L_JSON_LIST.COUNT LOOP
         L_LINE_REC       := NULL;
         L_LINE_MSG       := NULL;
         L_HAS_LINE_ERROR := FALSE;

         -- 2.1 捕获行级解析异常，数字和日期格式错误按原始 LINE 行号汇总返回。
         BEGIN
            L_LINE_JSON := JSON(L_JSON_LIST.GET(I));

            PARSE_PREPAY_INVOICE_LINE(P_LINE_JSON  => L_LINE_JSON,
                                      P_HEADER_ID  => L_HEADER_REC.CHECK_REQUEST_ID,
                                      P_LINE_INDEX => I,
                                      X_LINE_REC   => L_LINE_REC);
         EXCEPTION
            WHEN OTHERS THEN
               L_HAS_LINE_ERROR := TRUE;
               X_RETURN_STATUS  := FND_API.G_RET_STS_ERROR;
               L_LINE_MSG       := '第' || I || '行解析失败:' ||
                                   REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM),
                                                  '^ORA-[0-9]+: ',
                                                  '');
               APPEND_RETURN_MSG(L_LINE_MSG || ';', L_ALL_LINE_MSG);
               LOG_MSG('预付款发票行解析失败，行序号=' || I || '：' || SQLERRM,
                       L_API_NAME);
         END;

         -- 2.1.1 行级字段兜底：调方不传时按头信息或行内字段推导
         IF NOT L_HAS_LINE_ERROR THEN
            -- SOURCE_LINE_ID 为空时，按头 SOURCE_ID + 行号拼接
            IF L_LINE_REC.SOURCE_LINE_ID IS NULL THEN
               L_LINE_REC.SOURCE_LINE_ID := L_HEADER_REC.SOURCE_ID || '-' || I;
               LOG_MSG('行[' || I || '] SOURCE_LINE_ID 为空，按 SOURCE_ID+行号回填=' ||
                       L_LINE_REC.SOURCE_LINE_ID, L_API_NAME);
            END IF;
            -- INVOICE_NUM 为空时，按头 CHECK_REQUEST_NUMBER 回填
            IF L_LINE_REC.INVOICE_NUM IS NULL THEN
               L_LINE_REC.INVOICE_NUM := L_HEADER_REC.CHECK_REQUEST_NUMBER;
               LOG_MSG('行[' || I || '] INVOICE_NUM 为空，按 CHECK_REQUEST_NUMBER 回填=' ||
                       L_LINE_REC.INVOICE_NUM, L_API_NAME);
            END IF;
            -- PAYMENT_AMOUNT 为空时，按行 AMOUNT 回填
            IF L_LINE_REC.PAYMENT_AMOUNT IS NULL AND L_LINE_REC.AMOUNT IS NOT NULL THEN
               L_LINE_REC.PAYMENT_AMOUNT := L_LINE_REC.AMOUNT;
               LOG_MSG('行[' || I || '] PAYMENT_AMOUNT 为空，按 AMOUNT 回填=' ||
                       L_LINE_REC.PAYMENT_AMOUNT, L_API_NAME);
            END IF;
            -- ORG_ID 为空时，按头 ORG_ID 回填，保持与头组织一致。
            IF L_LINE_REC.ORG_ID IS NULL AND L_HEADER_REC.ORG_ID IS NOT NULL THEN
               L_LINE_REC.ORG_ID := L_HEADER_REC.ORG_ID;
               LOG_MSG('行[' || I || '] ORG_ID 为空，按头 ORG_ID 回填=' ||
                       L_LINE_REC.ORG_ID, L_API_NAME);
            END IF;

            VALIDATE_PREPAY_INVOICE_LINE(P_LINE_REC      => L_LINE_REC,
                                         P_LINE_INDEX    => I,
                                         X_RETURN_STATUS => X_RETURN_STATUS,
                                         X_RETURN_MESG   => L_LINE_MSG);

            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               L_HAS_LINE_ERROR := TRUE;
               APPEND_RETURN_MSG(L_LINE_MSG || ';', L_ALL_LINE_MSG);
               LOG_MSG('预付款发票行校验失败，行序号=' || I || '：' || L_LINE_MSG, L_API_NAME);
            ELSE
            L_DUP_KEY := NVL(L_LINE_REC.SOURCE_LINE_ID, '#NULL#');
            IF L_SEEN_SRC_MAP.EXISTS(L_DUP_KEY) THEN
               L_HAS_LINE_ERROR := TRUE;
               APPEND_RETURN_MSG('第' || I || '行.SOURCE_LINE_ID重复，值=' ||
                                 L_DUP_KEY || ';',
                                 L_ALL_LINE_MSG);
            ELSE
               L_SEEN_SRC_MAP(L_DUP_KEY) := 'Y';
            END IF;

            -- 2.2 预付款行重复判断仅保留 SOURCE_LINE_ID 口径，与应付发票行保持一致。
            IF NOT L_HAS_LINE_ERROR THEN
               L_LINE_COUNT := L_LINE_COUNT + 1;
               L_PAYMENT_AMOUNT_TOTAL := L_PAYMENT_AMOUNT_TOTAL + NVL(L_LINE_REC.PAYMENT_AMOUNT, 0);

               IF L_LINE_REC.ORG_ID <> L_HEADER_REC.ORG_ID THEN
                  APPEND_RETURN_MSG('第' || I || '行.ORG_ID与头ORG_ID不一致，头ORG_ID=' ||
                                    TO_CHAR(L_HEADER_REC.ORG_ID) || '，行ORG_ID=' ||
                                    TO_CHAR(L_LINE_REC.ORG_ID) || ';',
                                    L_ORG_MISMATCH_MSG);
               END IF;

               IF L_HEADER_REC.VENDOR_ID IS NOT NULL
                  AND L_LINE_REC.VENDOR_ID IS NOT NULL
                  AND L_LINE_REC.VENDOR_ID <> L_HEADER_REC.VENDOR_ID THEN
                  APPEND_RETURN_MSG('第' || I || '行.VENDOR_ID与头VENDOR_ID不一致，头VENDOR_ID=' ||
                                    TO_CHAR(L_HEADER_REC.VENDOR_ID) || '，行VENDOR_ID=' ||
                                    TO_CHAR(L_LINE_REC.VENDOR_ID) || ';',
                                    L_VENDOR_MISMATCH_MSG);
               END IF;

               L_LINE_TBL(L_LINE_COUNT) := L_LINE_REC;
               L_LINE_NO_MAP(L_LINE_COUNT) := I;
            END IF;
            END IF;
         END IF;
      END LOOP;

      IF L_ALL_LINE_MSG IS NOT NULL THEN
         X_RETURN_MESG := L_ALL_LINE_MSG;
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 3.1 校验预付款头行金额、组织和供应商一致性，避免异常单据进入中间表。
      IF ROUND(NVL(L_HEADER_REC.AMOUNT, 0), 2) <> ROUND(NVL(L_PAYMENT_AMOUNT_TOTAL, 0), 2) THEN
         APPEND_RETURN_MSG('预付款头金额与行付款金额合计不一致，头金额=' ||
                           TO_CHAR(L_HEADER_REC.AMOUNT) || '，行付款金额合计=' ||
                           TO_CHAR(L_PAYMENT_AMOUNT_TOTAL) || ';',
                           X_RETURN_MESG);
      END IF;

      APPEND_RETURN_MSG(L_ORG_MISMATCH_MSG, X_RETURN_MESG);
      APPEND_RETURN_MSG(L_VENDOR_MISMATCH_MSG, X_RETURN_MESG);

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      LOG_MSG('开始校验预付款发票来源头ID幂等性，SOURCE=' ||
              L_HEADER_REC.SOURCE || ', SOURCE_ID=' ||
              L_HEADER_REC.SOURCE_ID, L_API_NAME);
      -- 3.1 校验预付款发票来源头 ID 幂等性，口径与唯一索引 SOURCE + SOURCE_ID 保持一致。
      SELECT COUNT(1)
        INTO L_EXISTS
        FROM DUAL
       WHERE EXISTS (SELECT 1
                       FROM CUX_CHECKS_REQUEST_H
                      WHERE SOURCE = L_HEADER_REC.SOURCE
                        AND SOURCE_ID = L_HEADER_REC.SOURCE_ID);

      IF L_EXISTS > 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '预付款发票来源头ID已存在，SOURCE=' ||
                            L_HEADER_REC.SOURCE || '，SOURCE_ID=' ||
                            L_HEADER_REC.SOURCE_ID || '，不允许重复接收;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 4.1 使用数据库唯一索引兜底并发场景下的 SOURCE + SOURCE_ID 重复写入。
      BEGIN
         INSERT INTO CUX_CHECKS_REQUEST_H
            (CHECK_REQUEST_ID,
             SOURCE_ID,
             CHECK_REQUEST_NUMBER,
             PAYMENT_TYPE,
             PAYMENT_TYPE_DESC,
             CHECK_ID,
             CHECK_NUMBER,
             EXPORT_FLAG,
             MODULE_FLAG,
             VENDOR_ID,
             VENDOR_CODE,
             VENDOR_NAME,
             VENDOR_SITE_ID,
             VENDOR_ADDRESS,
             AMOUNT,
             CURRENCY_CODE,
             CHECK_DATE,
             GL_DATE,
             INVOICE_NUM,
             DEBIT_ASSET_CODE_ID,
             DEBIT_ASSET_CODE_CONC,
             DEBIT_ASSET_CODE_DESC,
             STATUS,
             REMARK,
             ORG_ID,
             CREATED_BY,
             CREATION_DATE,
             LAST_UPDATED_BY,
             LAST_UPDATE_DATE,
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
             OPP_NAME,
             OPP_ACCOUNT_CODE,
             ERP_BANK_PARTY_ID,
             ERP_BRANCH_PARTY_ID,
             ERP_USER_ID,
             OPP_ACCOUNT_NAME,
             OPP_ACCOUNT_BANK,
             OPP_PROVINCE,
             OPP_CITY,
             ACCOUNT_FLAG,
             INTERFACE_ID,
             PROXY_USER,
             EMS_CHECK_ID,
             EMS_CHECK_NUM,
             INT_STATUS,
             INT_MES,
             INT_CODE,
             SOURCE,
             ATTRIBUTE17,
             ATTRIBUTE18,
             ATTRIBUTE16)
         VALUES
            (L_HEADER_REC.CHECK_REQUEST_ID,
             L_HEADER_REC.SOURCE_ID,
             L_HEADER_REC.CHECK_REQUEST_NUMBER,
             L_HEADER_REC.PAYMENT_TYPE,
             L_HEADER_REC.PAYMENT_TYPE_DESC,
             L_HEADER_REC.CHECK_ID,
             L_HEADER_REC.CHECK_NUMBER,
             L_HEADER_REC.EXPORT_FLAG,
             L_HEADER_REC.MODULE_FLAG,
             L_HEADER_REC.VENDOR_ID,
             L_HEADER_REC.VENDOR_CODE,
             L_HEADER_REC.VENDOR_NAME,
             L_HEADER_REC.VENDOR_SITE_ID,
             L_HEADER_REC.VENDOR_ADDRESS,
             L_HEADER_REC.AMOUNT,
             L_HEADER_REC.CURRENCY_CODE,
             L_HEADER_REC.CHECK_DATE,
             L_HEADER_REC.GL_DATE,
             L_HEADER_REC.INVOICE_NUM,
             L_HEADER_REC.DEBIT_ASSET_CODE_ID,
             L_HEADER_REC.DEBIT_ASSET_CODE_CONC,
             L_HEADER_REC.DEBIT_ASSET_CODE_DESC,
             L_HEADER_REC.STATUS,
             L_HEADER_REC.REMARK,
             L_HEADER_REC.ORG_ID,
             L_HEADER_REC.CREATED_BY,
             L_HEADER_REC.CREATION_DATE,
             L_HEADER_REC.LAST_UPDATED_BY,
             L_HEADER_REC.LAST_UPDATE_DATE,
             L_HEADER_REC.ATTRIBUTE_CATEGORY,
             L_HEADER_REC.ATTRIBUTE1,
             L_HEADER_REC.ATTRIBUTE2,
             L_HEADER_REC.ATTRIBUTE3,
             L_HEADER_REC.ATTRIBUTE4,
             L_HEADER_REC.ATTRIBUTE5,
             L_HEADER_REC.ATTRIBUTE6,
             L_HEADER_REC.ATTRIBUTE7,
             L_HEADER_REC.ATTRIBUTE8,
             L_HEADER_REC.ATTRIBUTE9,
             L_HEADER_REC.ATTRIBUTE10,
             L_HEADER_REC.ATTRIBUTE11,
             L_HEADER_REC.ATTRIBUTE12,
             L_HEADER_REC.ATTRIBUTE13,
             L_HEADER_REC.ATTRIBUTE14,
             L_HEADER_REC.ATTRIBUTE15,
             L_HEADER_REC.OPP_NAME,
             L_HEADER_REC.OPP_ACCOUNT_CODE,
             L_HEADER_REC.ERP_BANK_PARTY_ID,
             L_HEADER_REC.ERP_BRANCH_PARTY_ID,
             L_HEADER_REC.ERP_USER_ID,
             L_HEADER_REC.OPP_ACCOUNT_NAME,
             L_HEADER_REC.OPP_ACCOUNT_BANK,
             L_HEADER_REC.OPP_PROVINCE,
             L_HEADER_REC.OPP_CITY,
             L_HEADER_REC.ACCOUNT_FLAG,
             L_HEADER_REC.INTERFACE_ID,
             L_HEADER_REC.PROXY_USER,
             L_HEADER_REC.EMS_CHECK_ID,
             L_HEADER_REC.EMS_CHECK_NUM,
             L_HEADER_REC.INT_STATUS,
             L_HEADER_REC.INT_MES,
             L_HEADER_REC.INT_CODE,
             L_HEADER_REC.SOURCE,
             L_HEADER_REC.ATTRIBUTE17,
             L_HEADER_REC.ATTRIBUTE18,
             L_HEADER_REC.ATTRIBUTE16);
         LOG_MSG('预付款发票头已写入 CUX_CHECKS_REQUEST_H，CHECK_REQUEST_ID=' ||
                 L_HEADER_REC.CHECK_REQUEST_ID, L_API_NAME);
      EXCEPTION
         WHEN DUP_VAL_ON_INDEX THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '预付款发票来源头ID已存在，SOURCE=' ||
                               L_HEADER_REC.SOURCE || '，SOURCE_ID=' ||
                               L_HEADER_REC.SOURCE_ID || '，不允许重复接收;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      -- 5.1 行插入使用 FORALL 批量绑定，减少 PL/SQL 和 SQL 引擎切换次数。
      BEGIN
         FORALL I IN 1 .. L_LINE_COUNT SAVE EXCEPTIONS
             INSERT INTO CUX_CHECKS_REQUEST_L
                (CHECK_REQUEST_ID,
                 SOURCE_LINE_ID,
                 INVOICE_ID,
                INVOICE_NUM,
                PAYMENT_NUM,
                AMOUNT,
                PAYMENT_AMOUNT,
                VENDOR_ID,
                REMARK,
                ORG_ID,
                CREATED_BY,
                CREATION_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_DATE,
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
                VENDOR_SITE_ID,
                ERP_BATCH_NAME,
                DETAIL_BUDGET_ITEM,
                PROCESS_STATUS,
                PROCESS_MSG,
                INTERFACE_ID)
            VALUES
               (L_LINE_TBL(I).CHECK_REQUEST_ID,
                L_LINE_TBL(I).SOURCE_LINE_ID,
                L_LINE_TBL(I).INVOICE_ID,
                L_LINE_TBL(I).INVOICE_NUM,
                L_LINE_TBL(I).PAYMENT_NUM,
                L_LINE_TBL(I).AMOUNT,
                L_LINE_TBL(I).PAYMENT_AMOUNT,
                L_LINE_TBL(I).VENDOR_ID,
                L_LINE_TBL(I).REMARK,
                L_LINE_TBL(I).ORG_ID,
                L_LINE_TBL(I).CREATED_BY,
                L_LINE_TBL(I).CREATION_DATE,
                L_LINE_TBL(I).LAST_UPDATED_BY,
                L_LINE_TBL(I).LAST_UPDATE_DATE,
                L_LINE_TBL(I).ATTRIBUTE_CATEGORY,
                L_LINE_TBL(I).ATTRIBUTE1,
                L_LINE_TBL(I).ATTRIBUTE2,
                L_LINE_TBL(I).ATTRIBUTE3,
                L_LINE_TBL(I).ATTRIBUTE4,
                L_LINE_TBL(I).ATTRIBUTE5,
                L_LINE_TBL(I).ATTRIBUTE6,
                L_LINE_TBL(I).ATTRIBUTE7,
                L_LINE_TBL(I).ATTRIBUTE8,
                L_LINE_TBL(I).ATTRIBUTE9,
                L_LINE_TBL(I).ATTRIBUTE10,
                L_LINE_TBL(I).ATTRIBUTE11,
                L_LINE_TBL(I).ATTRIBUTE12,
                L_LINE_TBL(I).ATTRIBUTE13,
                L_LINE_TBL(I).ATTRIBUTE14,
                L_LINE_TBL(I).ATTRIBUTE15,
                L_LINE_TBL(I).VENDOR_SITE_ID,
                L_LINE_TBL(I).ERP_BATCH_NAME,
                L_LINE_TBL(I).DETAIL_BUDGET_ITEM,
                L_LINE_TBL(I).PROCESS_STATUS,
                L_LINE_TBL(I).PROCESS_MSG,
                L_LINE_TBL(I).INTERFACE_ID);
      EXCEPTION
         WHEN E_BULK_ERRORS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := NULL;
            FOR J IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
               L_BULK_IDX := SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;
               L_BULK_ERR := ABS(SQL%BULK_EXCEPTIONS(J).ERROR_CODE);

               -- 4.1 组装行批量写入异常，唯一键冲突带出 SOURCE_LINE_ID 便于定位。
               IF L_BULK_ERR = 1 THEN
                  APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(L_BULK_IDX) ||
                                    '行.SOURCE_LINE_ID已存在，值=' ||
                                    L_LINE_TBL(L_BULK_IDX).SOURCE_LINE_ID || ';',
                                    X_RETURN_MESG);
               ELSE
                  APPEND_RETURN_MSG('第' || L_LINE_NO_MAP(L_BULK_IDX) ||
                                    '行写入失败，ORA-' || L_BULK_ERR ||
                                    '，SOURCE_LINE_ID=' ||
                                    L_LINE_TBL(L_BULK_IDX).SOURCE_LINE_ID ||
                                    '，INVOICE_NUM=' ||
                                    L_LINE_TBL(L_BULK_IDX).INVOICE_NUM || ';',
                                    X_RETURN_MESG);
               END IF;
            END LOOP;
            LOG_MSG('预付款发票行批量写入失败：' || X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;
      LOG_MSG('预付款发票行已批量写入 CUX_CHECKS_REQUEST_L，行数=' || L_LINE_COUNT, L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := '接收成功，预付款申请编号=' || L_HEADER_REC.CHECK_REQUEST_NUMBER ||
                         '，头请求ID=' || L_HEADER_REC.CHECK_REQUEST_ID ||
                         '，行数=' || L_LINE_COUNT;

      LOG_MSG(L_API_NAME || ' 处理完成：' || X_RETURN_MESG, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         IF X_RETURN_MESG IS NULL THEN
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':业务校验失败';
         ELSE
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':' || X_RETURN_MESG;
         END IF;
         LOG_MSG('业务异常：' || X_RETURN_MESG, L_API_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' ||
                 SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
   END SAVE_PREPAY_INVOICE_DOC;

   /*===============================================================
     Program Name:   PARSE_PREPAY_NUM_APPLY
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   解析发票核销信息 JSON 到接口表行记录
     Parameters  :
                  in     P_JSON_DATA       -- 请求 JSON 对象
                  in out X_APPLY_REC       -- 发票核销记录

     Return      :   无
     Description :
                  字段直接按 CUX_ERP_PREPAY_NUM_APPLY 表字段名读取；
                  INTERFACE_ID 强制使用序列生成，不接收外部传入。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-07-06   echizen_hua       Distinguish private/public BILL_TYPE vendor handling
     V1.2      2026-07-23   echizen_hua       BILL_TYPE 按 150 字节清洗；对公/对私改前缀匹配
   ===============================================================*/
   PROCEDURE PARSE_PREPAY_NUM_APPLY(P_JSON_DATA IN JSON,
                                    X_APPLY_REC IN OUT CUX_ERP_PREPAY_NUM_APPLY%ROWTYPE) IS
      L_VENDOR_CODE VARCHAR2(30);
   BEGIN
      LOG_MSG('开始解析发票核销信息数据', 'PARSE_PREPAY_NUM_APPLY');

      X_APPLY_REC.INTERFACE_ID         := EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY_S.NEXTVAL;
      X_APPLY_REC.SOURCE_ID            := JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_ID');
      X_APPLY_REC.SOURCE               := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE'), 'N_HEC');
      X_APPLY_REC.PROXY_USER           := JSON_EXT.GET_STRING(P_JSON_DATA, 'PROXY_USER');
      X_APPLY_REC.ORG_ID               := GET_NUMBER_VALUE(P_JSON_DATA, 'ORG_ID');
      X_APPLY_REC.APPLY_DATE           := GET_DATE_VALUE(P_JSON_DATA, 'APPLY_DATE');
      -- 1.0 BILL_TYPE 按表字段 150 字节清洗截断，兼容 HEC 单据类型+流程名长描述。
      X_APPLY_REC.BILL_TYPE            := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'BILL_TYPE'),
                                                                   G_BILL_TYPE_MAX_BYTES,
                                                                   'BILL_TYPE',
                                                                   'PARSE_PREPAY_NUM_APPLY');
      L_VENDOR_CODE                    := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_ID');
      -- 1.1 VENDOR_ID 入参按 BILL_TYPE 前缀区分：对私忽略入参置空，对公按供应商编码 vendor_number 反查。
      --     HEC 可能传扩展描述，不能再要求精确等于短码。
      IF X_APPLY_REC.BILL_TYPE LIKE '报销单%'
         OR X_APPLY_REC.BILL_TYPE LIKE '借款单%'
         OR X_APPLY_REC.BILL_TYPE LIKE '还款单%' THEN
         X_APPLY_REC.VENDOR_ID := NULL;
         LOG_MSG('BILL_TYPE=' || X_APPLY_REC.BILL_TYPE ||
                 ' 为对私单据，接收侧忽略 VENDOR_ID 入参并置空',
                 'PARSE_PREPAY_NUM_APPLY');
      ELSIF (X_APPLY_REC.BILL_TYPE LIKE '对公支付单%'
             OR X_APPLY_REC.BILL_TYPE LIKE '对公收款单%'
             OR X_APPLY_REC.BILL_TYPE LIKE '预提单%')
            AND L_VENDOR_CODE IS NOT NULL THEN
         LOG_MSG('VENDOR_ID 入参按供应商编码回填，BILL_TYPE=' || X_APPLY_REC.BILL_TYPE ||
                 ', VENDOR_NUMBER=' || L_VENDOR_CODE,
                 'PARSE_PREPAY_NUM_APPLY');
         BEGIN
            SELECT PV.VENDOR_ID INTO X_APPLY_REC.VENDOR_ID
              FROM PO_VENDORS PV
             WHERE PV.SEGMENT1 = L_VENDOR_CODE
               AND NVL(PV.END_DATE_ACTIVE, SYSDATE) >= SYSDATE;
            LOG_MSG('按供应商编码回填 VENDOR_ID 成功，VENDOR_NUMBER=' || L_VENDOR_CODE ||
                    ', VENDOR_ID=' || X_APPLY_REC.VENDOR_ID,
                    'PARSE_PREPAY_NUM_APPLY');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('VENDOR_ID 供应商编码无效，未找到有效供应商，VENDOR_NUMBER=' || L_VENDOR_CODE,
                       'PARSE_PREPAY_NUM_APPLY');
               RAISE_APPLICATION_ERROR(-20001,
                                       'VENDOR_ID 供应商编码无效，未找到有效供应商，VENDOR_NUMBER=' ||
                                       L_VENDOR_CODE);
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('VENDOR_ID 供应商编码无效，匹配到多个有效供应商，VENDOR_NUMBER=' || L_VENDOR_CODE,
                       'PARSE_PREPAY_NUM_APPLY');
               RAISE_APPLICATION_ERROR(-20002,
                                       'VENDOR_ID 供应商编码无效，匹配到多个有效供应商，VENDOR_NUMBER=' ||
                                       L_VENDOR_CODE);
         END;
      END IF;
      X_APPLY_REC.PREPAY_NUM           := JSON_EXT.GET_STRING(P_JSON_DATA, 'PREPAY_NUM');
      X_APPLY_REC.AMOUNT               := GET_NUMBER_VALUE(P_JSON_DATA, 'AMOUNT');
      X_APPLY_REC.CURRENCY_CODE        := JSON_EXT.GET_STRING(P_JSON_DATA, 'CURRENCY_CODE');
      X_APPLY_REC.APPLY_NUM            := JSON_EXT.GET_STRING(P_JSON_DATA, 'APPLY_NUM');
      X_APPLY_REC.INT_STATUS           := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_STATUS'), G_NEW_STATUS);
      X_APPLY_REC.INT_MES              := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_MES');
      X_APPLY_REC.INT_CODE             := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_CODE');
      X_APPLY_REC.EMS_CHECK_ID         := GET_NUMBER_VALUE(P_JSON_DATA, 'EMS_CHECK_ID');
      X_APPLY_REC.EMS_CHECK_NUM        := JSON_EXT.GET_STRING(P_JSON_DATA, 'EMS_CHECK_NUM');
      -- 1.2 EMS_CHECK_NUM 为空时按 PREPAY_NUM 回填；处理包依赖该字段匹配 AP 预付款发票号。
      IF X_APPLY_REC.EMS_CHECK_NUM IS NULL AND X_APPLY_REC.PREPAY_NUM IS NOT NULL THEN
         X_APPLY_REC.EMS_CHECK_NUM := X_APPLY_REC.PREPAY_NUM;
         LOG_MSG('EMS_CHECK_NUM 为空，按 PREPAY_NUM 回填=' || X_APPLY_REC.EMS_CHECK_NUM,
                 'PARSE_PREPAY_NUM_APPLY');
      END IF;
      X_APPLY_REC.EMS_INVOICE_ID       := GET_NUMBER_VALUE(P_JSON_DATA, 'EMS_INVOICE_ID');
      X_APPLY_REC.EMS_INVOICE_NUM      := JSON_EXT.GET_STRING(P_JSON_DATA, 'EMS_INVOICE_NUM');
      -- 1.3 APPLY_DATE 为空时按 SYSDATE 回填；处理包依赖该字段做 AP 会计期校验。
      IF X_APPLY_REC.APPLY_DATE IS NULL THEN
         X_APPLY_REC.APPLY_DATE := TRUNC(SYSDATE);
         LOG_MSG('APPLY_DATE 为空，按 SYSDATE 回填=' || TO_CHAR(X_APPLY_REC.APPLY_DATE, 'YYYY-MM-DD'),
                 'PARSE_PREPAY_NUM_APPLY');
      END IF;
      -- 1.6 EMS_INVOICE_NUM 为空时按 SOURCE_ID 回填。
      IF X_APPLY_REC.EMS_INVOICE_NUM IS NULL AND X_APPLY_REC.SOURCE_ID IS NOT NULL THEN
         X_APPLY_REC.EMS_INVOICE_NUM := X_APPLY_REC.SOURCE_ID;
         LOG_MSG('EMS_INVOICE_NUM 为空，按 SOURCE_ID 回填=' || X_APPLY_REC.EMS_INVOICE_NUM,
                 'PARSE_PREPAY_NUM_APPLY');
      END IF;
      X_APPLY_REC.ATTRIBUTE1           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE1');
      X_APPLY_REC.ATTRIBUTE2           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE2');
      X_APPLY_REC.ATTRIBUTE3           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE3');
      X_APPLY_REC.ATTRIBUTE4           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE4');
      X_APPLY_REC.ATTRIBUTE5           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE5');
      X_APPLY_REC.ATTRIBUTE6           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE6');
      X_APPLY_REC.ATTRIBUTE7           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE7');
      X_APPLY_REC.ATTRIBUTE8           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE8');
      X_APPLY_REC.ATTRIBUTE9           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE9');
      X_APPLY_REC.ATTRIBUTE10          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE10');
      X_APPLY_REC.ATTRIBUTE11          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE11');
      X_APPLY_REC.ATTRIBUTE12          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE12');
      X_APPLY_REC.ATTRIBUTE13          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE13');
      X_APPLY_REC.ATTRIBUTE14          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE14');
      X_APPLY_REC.ATTRIBUTE15          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE15');
      X_APPLY_REC.ATTRIBUTE_CATEGORY   := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE_CATEGORY');
      X_APPLY_REC.VENDOR_SITE_ID       := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_SITE_ID');
      X_APPLY_REC.CHECK_REQUEST_NUMBER := JSON_EXT.GET_STRING(P_JSON_DATA, 'CHECK_REQUEST_NUMBER');
      -- 1.4 内部关联 ID 不接收外部入参，保留为空由后续内部链路处理。
      X_APPLY_REC.CHECK_REQUEST_ID     := NULL;
      X_APPLY_REC.FEE_LOAN_ID          := NULL;
      X_APPLY_REC.REPAY_INFO_L_ID      := NULL;
      X_APPLY_REC.MES_INTERFACE_ID     := NULL;

      X_APPLY_REC.CREATION_DATE     := SYSDATE;
      X_APPLY_REC.CREATED_BY        := GET_USER_ID;
      X_APPLY_REC.LAST_UPDATE_DATE  := SYSDATE;
      X_APPLY_REC.LAST_UPDATED_BY   := GET_USER_ID;
      X_APPLY_REC.LAST_UPDATE_LOGIN := GET_LOGIN_ID;

      LOG_MSG('发票核销信息解析完成，INTERFACE_ID=' || X_APPLY_REC.INTERFACE_ID ||
              ', SOURCE_ID=' || X_APPLY_REC.SOURCE_ID ||
              ', APPLY_NUM=' || X_APPLY_REC.APPLY_NUM, 'PARSE_PREPAY_NUM_APPLY');
   END PARSE_PREPAY_NUM_APPLY;

   /*===============================================================
     Program Name:   VALIDATE_PREPAY_NUM_APPLY
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   校验发票核销信息必填字段
     Parameters  :
                  in     P_APPLY_REC       -- 发票核销记录
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息

     Return      :   无
     Description :
                  按表约束和 SOURCE_ID 防重口径做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE VALIDATE_PREPAY_NUM_APPLY(P_APPLY_REC     IN CUX_ERP_PREPAY_NUM_APPLY%ROWTYPE,
                                       X_RETURN_STATUS OUT VARCHAR2,
                                       X_RETURN_MESG   OUT VARCHAR2) IS
   BEGIN
      LOG_MSG('开始校验发票核销信息，INTERFACE_ID=' || P_APPLY_REC.INTERFACE_ID, 'VALIDATE_PREPAY_NUM_APPLY');

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      ADD_REQUIRED_MSG(P_APPLY_REC.SOURCE_ID, 'SOURCE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_APPLY_REC.PROXY_USER, 'PROXY_USER', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_APPLY_REC.ORG_ID, 'ORG_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_APPLY_REC.INT_STATUS, 'INT_STATUS', X_RETURN_MESG);

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('发票核销信息校验失败：' || X_RETURN_MESG, 'VALIDATE_PREPAY_NUM_APPLY');
      ELSE
         LOG_MSG('发票核销信息校验通过', 'VALIDATE_PREPAY_NUM_APPLY');
      END IF;
   END VALIDATE_PREPAY_NUM_APPLY;

   /*===============================================================
     Program Name:   SAVE_PREPAY_NUM_APPLY_DOC
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   解析并插入 HEC 发票核销信息
     Parameters  :
                  in     P_REQUEST_DATA    -- JSON 请求报文
                  out    X_SOURCE_NUM      -- 来源单号/来源ID
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息

     Return      :   无
     Description :
                  接收发票核销信息，写入 CUX_ERP_PREPAY_NUM_APPLY；
                  支持 DATA 数组批量接收，兼容原单对象格式；
                  按 SOURCE_ID 做幂等校验，并由唯一索引兜底并发重复写入。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-06   echizen_hua       Support DATA array batch receive
   ===============================================================*/
   PROCEDURE SAVE_PREPAY_NUM_APPLY_DOC(P_REQUEST_DATA  IN CLOB,
                                       X_SOURCE_NUM    OUT VARCHAR2,
                                       X_RETURN_STATUS OUT VARCHAR2,
                                       X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME       VARCHAR2(50) := 'SAVE_PREPAY_NUM_APPLY_DOC';
      L_JSON_DATA      JSON;
      L_JSON_LIST      JSON_LIST;
      L_ROW_JSON       JSON;
      L_APPLY_REC      CUX_ERP_PREPAY_NUM_APPLY%ROWTYPE;
      L_APPLY_TBL      T_PREPAY_NUM_APPLY_TBL;
      L_APPLY_ROW_NO_MAP T_INDEX_MAP;
      L_SEEN_SRC_MAP   T_VARCHAR_FLAG_MAP;
      L_RECORD_COUNT   NUMBER := 0;
      L_APPLY_COUNT    NUMBER := 0;
      L_EXISTS         NUMBER;
      L_ROW_MESG       VARCHAR2(4000);
      L_BATCH_MESG     VARCHAR2(4000);
      L_DUP_KEY        VARCHAR2(500);
      L_HAS_ROW_ERROR  BOOLEAN;
      L_BULK_IDX       PLS_INTEGER;
      L_BULK_ERR       PLS_INTEGER;
      E_BULK_ERRORS    EXCEPTION;
      PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
             LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
             RAISE FND_API.G_EXC_ERROR;
      END;

      -- 1.1 解析 DATA 数组批量接收发票核销记录，未传 DATA 时兼容原单对象格式。
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'DATA');
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】解析异常：' || SQLERRM ||
                               '，请确保该字段为发票核销记录数组;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      IF L_JSON_LIST IS NULL THEN
         L_RECORD_COUNT := 1;
         LOG_MSG('未传 DATA 数组，按兼容单对象格式处理发票核销记录', L_API_NAME);
      ELSE
         IF L_JSON_LIST.COUNT = 0 THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】不能为空，至少需要一条发票核销记录;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;

         L_RECORD_COUNT := L_JSON_LIST.COUNT;
         LOG_MSG('DATA 数组解析完成，发票核销记录数=' || L_RECORD_COUNT, L_API_NAME);
      END IF;

      FOR I IN 1 .. L_RECORD_COUNT LOOP
         L_APPLY_REC  := NULL;
         L_ROW_MESG   := NULL;
         L_HAS_ROW_ERROR := FALSE;

         -- 2.1 捕获 DATA 行级解析异常，数字和日期格式错误按原始行号汇总返回。
         BEGIN
            IF L_JSON_LIST IS NULL THEN
               L_ROW_JSON := L_JSON_DATA;
            ELSE
               L_ROW_JSON := JSON(L_JSON_LIST.GET(I));
            END IF;

            PARSE_PREPAY_NUM_APPLY(P_JSON_DATA => L_ROW_JSON,
                                   X_APPLY_REC => L_APPLY_REC);
         EXCEPTION
            WHEN OTHERS THEN
               L_HAS_ROW_ERROR := TRUE;
               X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
               L_ROW_MESG      := '第' || I || '行解析失败:' ||
                                  REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM),
                                                 '^ORA-[0-9]+: ',
                                                 '');
               APPEND_RETURN_MSG(L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('发票核销第' || I || '行解析失败：' || SQLERRM,
                       L_API_NAME);
         END;

         IF NOT L_HAS_ROW_ERROR THEN
            VALIDATE_PREPAY_NUM_APPLY(P_APPLY_REC     => L_APPLY_REC,
                                      X_RETURN_STATUS => X_RETURN_STATUS,
                                      X_RETURN_MESG   => L_ROW_MESG);

            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               APPEND_RETURN_MSG('第' || I || '行:' || L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('发票核销第' || I || '行校验失败：' || L_ROW_MESG, L_API_NAME);
            ELSE
            L_DUP_KEY := L_APPLY_REC.SOURCE_ID;
            IF L_SEEN_SRC_MAP.EXISTS(L_DUP_KEY) THEN
               APPEND_RETURN_MSG('第' || I || '行.SOURCE_ID重复，值=' ||
                                 L_DUP_KEY || ';',
                                 L_BATCH_MESG);
               LOG_MSG('发票核销第' || I || '行报文内 SOURCE_ID 重复：' ||
                       L_DUP_KEY, L_API_NAME);
            ELSE
               L_SEEN_SRC_MAP(L_DUP_KEY) := 'Y';

               LOG_MSG('开始校验发票核销来源ID幂等性，行序号=' || I ||
                       '，SOURCE_ID=' || L_APPLY_REC.SOURCE_ID, L_API_NAME);
               SELECT COUNT(1)
                 INTO L_EXISTS
                 FROM DUAL
                WHERE EXISTS (SELECT 1
                                FROM CUX_ERP_PREPAY_NUM_APPLY
                               WHERE SOURCE_ID = L_APPLY_REC.SOURCE_ID);

               IF L_EXISTS > 0 THEN
                  APPEND_RETURN_MSG('第' || I || '行发票核销来源ID已存在，SOURCE_ID=' ||
                                    L_APPLY_REC.SOURCE_ID || '，不允许重复接收;',
                                    L_BATCH_MESG);
                  LOG_MSG('发票核销第' || I || '行来源ID已存在：' ||
                          L_APPLY_REC.SOURCE_ID, L_API_NAME);
               ELSE
                  L_APPLY_COUNT := L_APPLY_COUNT + 1;
                  L_APPLY_TBL(L_APPLY_COUNT) := L_APPLY_REC;
                  L_APPLY_ROW_NO_MAP(L_APPLY_COUNT) := I;

                  IF X_SOURCE_NUM IS NULL THEN
                     X_SOURCE_NUM := NVL(L_APPLY_REC.APPLY_NUM, L_APPLY_REC.SOURCE_ID);
                  END IF;
               END IF;
            END IF;
            END IF;
         END IF;
      END LOOP;

      IF L_BATCH_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := L_BATCH_MESG;
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_APPLY_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '未解析到有效的发票核销记录;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_APPLY_COUNT > 1 THEN
         X_SOURCE_NUM := NVL(X_SOURCE_NUM, '发票核销批量') || '等' ||
                         L_APPLY_COUNT || '条';
      END IF;

      -- 3.1 使用 FORALL 批量写入发票核销记录，批量异常按原始 DATA 行号返回。
      LOG_MSG('开始批量写入发票核销记录，记录数=' || L_APPLY_COUNT, L_API_NAME);
      BEGIN
         FORALL I IN 1 .. L_APPLY_COUNT SAVE EXCEPTIONS
            INSERT INTO CUX_ERP_PREPAY_NUM_APPLY
               (INTERFACE_ID,
                SOURCE_ID,
                PROXY_USER,
                ORG_ID,
                APPLY_DATE,
                VENDOR_ID,
                PREPAY_NUM,
                AMOUNT,
                CURRENCY_CODE,
                APPLY_NUM,
                INT_STATUS,
                INT_MES,
                INT_CODE,
                EMS_CHECK_ID,
                EMS_CHECK_NUM,
                EMS_INVOICE_ID,
                EMS_INVOICE_NUM,
                SOURCE,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
                CREATION_DATE,
                CREATED_BY,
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
                ATTRIBUTE_CATEGORY,
                VENDOR_SITE_ID,
                CHECK_REQUEST_ID,
                CHECK_REQUEST_NUMBER,
                FEE_LOAN_ID,
                REPAY_INFO_L_ID,
                BILL_TYPE,
                MES_INTERFACE_ID)
            VALUES
               (L_APPLY_TBL(I).INTERFACE_ID,
                L_APPLY_TBL(I).SOURCE_ID,
                L_APPLY_TBL(I).PROXY_USER,
                L_APPLY_TBL(I).ORG_ID,
                L_APPLY_TBL(I).APPLY_DATE,
                L_APPLY_TBL(I).VENDOR_ID,
                L_APPLY_TBL(I).PREPAY_NUM,
                L_APPLY_TBL(I).AMOUNT,
                L_APPLY_TBL(I).CURRENCY_CODE,
                L_APPLY_TBL(I).APPLY_NUM,
                L_APPLY_TBL(I).INT_STATUS,
                L_APPLY_TBL(I).INT_MES,
                L_APPLY_TBL(I).INT_CODE,
                L_APPLY_TBL(I).EMS_CHECK_ID,
                L_APPLY_TBL(I).EMS_CHECK_NUM,
                L_APPLY_TBL(I).EMS_INVOICE_ID,
                L_APPLY_TBL(I).EMS_INVOICE_NUM,
                L_APPLY_TBL(I).SOURCE,
                L_APPLY_TBL(I).LAST_UPDATE_DATE,
                L_APPLY_TBL(I).LAST_UPDATED_BY,
                L_APPLY_TBL(I).LAST_UPDATE_LOGIN,
                L_APPLY_TBL(I).CREATION_DATE,
                L_APPLY_TBL(I).CREATED_BY,
                L_APPLY_TBL(I).ATTRIBUTE1,
                L_APPLY_TBL(I).ATTRIBUTE2,
                L_APPLY_TBL(I).ATTRIBUTE3,
                L_APPLY_TBL(I).ATTRIBUTE4,
                L_APPLY_TBL(I).ATTRIBUTE5,
                L_APPLY_TBL(I).ATTRIBUTE6,
                L_APPLY_TBL(I).ATTRIBUTE7,
                L_APPLY_TBL(I).ATTRIBUTE8,
                L_APPLY_TBL(I).ATTRIBUTE9,
                L_APPLY_TBL(I).ATTRIBUTE10,
                L_APPLY_TBL(I).ATTRIBUTE11,
                L_APPLY_TBL(I).ATTRIBUTE12,
                L_APPLY_TBL(I).ATTRIBUTE13,
                L_APPLY_TBL(I).ATTRIBUTE14,
                L_APPLY_TBL(I).ATTRIBUTE15,
                L_APPLY_TBL(I).ATTRIBUTE_CATEGORY,
                L_APPLY_TBL(I).VENDOR_SITE_ID,
                L_APPLY_TBL(I).CHECK_REQUEST_ID,
                L_APPLY_TBL(I).CHECK_REQUEST_NUMBER,
                 L_APPLY_TBL(I).FEE_LOAN_ID,
                 L_APPLY_TBL(I).REPAY_INFO_L_ID,
                 L_APPLY_TBL(I).BILL_TYPE,
                 L_APPLY_TBL(I).MES_INTERFACE_ID);
      EXCEPTION
         WHEN E_BULK_ERRORS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := NULL;

            FOR J IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
               L_BULK_IDX := SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;
               L_BULK_ERR := ABS(SQL%BULK_EXCEPTIONS(J).ERROR_CODE);

               IF L_BULK_ERR = 1 THEN
                  APPEND_RETURN_MSG('第' || L_APPLY_ROW_NO_MAP(L_BULK_IDX) ||
                                    '行.SOURCE_ID已存在，值=' ||
                                    L_APPLY_TBL(L_BULK_IDX).SOURCE_ID || ';',
                                    X_RETURN_MESG);
               ELSE
                  APPEND_RETURN_MSG('第' || L_APPLY_ROW_NO_MAP(L_BULK_IDX) ||
                                    '行写入失败，ORA-' || L_BULK_ERR ||
                                    '，SOURCE_ID=' ||
                                    L_APPLY_TBL(L_BULK_IDX).SOURCE_ID || ';',
                                    X_RETURN_MESG);
               END IF;
            END LOOP;

            LOG_MSG('发票核销批量写入失败：' || X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := '接收成功，发票核销记录数=' || L_APPLY_COUNT ||
                         '，首条来源ID=' || L_APPLY_TBL(1).SOURCE_ID;

      LOG_MSG(L_API_NAME || ' 处理完成：' || X_RETURN_MESG, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         IF X_RETURN_MESG IS NULL THEN
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':业务校验失败';
         ELSE
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':' || X_RETURN_MESG;
         END IF;
         LOG_MSG('业务异常：' || X_RETURN_MESG, L_API_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' ||
                 SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
   END SAVE_PREPAY_NUM_APPLY_DOC;

   /*===============================================================
     Program Name:   PARSE_PAYMENT_SCHEDULES
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   解析付款计划信息 JSON 到接口表行记录
     Parameters  :
                  in     P_JSON_DATA       -- 请求 JSON 对象
                  in out X_SCHEDULE_REC    -- 付款计划记录

     Return      :   无
     Description :
                  字段直接按 CUX_PAYMENT_SCHEDULES 表字段名读取；
                  INTERFACE_ID 强制使用序列生成，不接收外部传入。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-21   vinsion           新增 CURRENT_PAY_AMOUNT 字段解析
     V1.2      2026-07-17   echizen_hua       字符串字段去分行并按表字节上限截断
   ===============================================================*/
   PROCEDURE PARSE_PAYMENT_SCHEDULES(P_JSON_DATA    IN JSON,
                                     X_SCHEDULE_REC IN OUT CUX_PAYMENT_SCHEDULES%ROWTYPE) IS
   BEGIN
      LOG_MSG('开始解析付款计划信息数据', 'PARSE_PAYMENT_SCHEDULES');

      X_SCHEDULE_REC.INTERFACE_ID       := EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL;
      -- 1.1 付款计划来源默认按 HEC 接收来源写入，供后续处理包限定来源范围。
      -- 1.2 字符串字段统一去分行并按 CUX_PAYMENT_SCHEDULES 列字节上限截断，
      --     避免超长中文直接赋 %ROWTYPE 触发 ORA-06502 buffer too small。
      X_SCHEDULE_REC.SOURCE_CODE        := NVL(NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_CODE'),
                                                                        G_PS_SOURCE_CODE_MAX_BYTES,
                                                                        'SOURCE_CODE',
                                                                        'PARSE_PAYMENT_SCHEDULES'),
                                               G_SOURCE);
      X_SCHEDULE_REC.SOURCE_ID          := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_ID'),
                                                                    G_PS_SOURCE_ID_MAX_BYTES,
                                                                    'SOURCE_ID',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.EXPENSE_DOC_NUM    := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'EXPENSE_DOC_NUM'),
                                                                    G_PS_EXPENSE_DOC_NUM_MAX_BYTES,
                                                                    'EXPENSE_DOC_NUM',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.PLANNED_PAYMENT_ID := GET_NUMBER_VALUE(P_JSON_DATA, 'PLANNED_PAYMENT_ID');
      X_SCHEDULE_REC.DESCRIPTION        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'DESCRIPTION'),
                                                                    G_PS_DESCRIPTION_MAX_BYTES,
                                                                    'DESCRIPTION',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.CURRENCY_CODE      := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'CURRENCY_CODE'),
                                                                    G_PS_CURRENCY_CODE_MAX_BYTES,
                                                                    'CURRENCY_CODE',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.DUE_DATE           := GET_DATE_VALUE(P_JSON_DATA, 'DUE_DATE');
      X_SCHEDULE_REC.GROSS_AMOUNT       := GET_NUMBER_VALUE(P_JSON_DATA, 'GROSS_AMOUNT');
      X_SCHEDULE_REC.PAYMENT_AMOUNT     := GET_NUMBER_VALUE(P_JSON_DATA, 'PAYMENT_AMOUNT');
      -- vinsion@2026-05-21 新增：解析本次支付金额
      X_SCHEDULE_REC.CURRENT_PAY_AMOUNT := GET_NUMBER_VALUE(P_JSON_DATA, 'CURRENT_PAY_AMOUNT');
      X_SCHEDULE_REC.FROZEN_FLAG        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'FROZEN_FLAG'),
                                                                    G_PS_FLAG_MAX_BYTES,
                                                                    'FROZEN_FLAG',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.UPDATE_FLAG        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'UPDATE_FLAG'),
                                                                    G_PS_FLAG_MAX_BYTES,
                                                                    'UPDATE_FLAG',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.INT_STATUS         := NVL(NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_STATUS'),
                                                                        G_PS_INT_STATUS_MAX_BYTES,
                                                                        'INT_STATUS',
                                                                        'PARSE_PAYMENT_SCHEDULES'),
                                               G_NEW_STATUS);
      X_SCHEDULE_REC.PAYMENT_PRIORITY   := GET_NUMBER_VALUE(P_JSON_DATA, 'PAYMENT_PRIORITY');
      X_SCHEDULE_REC.PAYMENT_METHOD     := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'PAYMENT_METHOD'),
                                                                    G_PS_PAYMENT_METHOD_MAX_BYTES,
                                                                    'PAYMENT_METHOD',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE1         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE1'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE1',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE2         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE2'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE2',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE3         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE3'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE3',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE4         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE4'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE4',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE5         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE5'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE5',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE6         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE6'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE6',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE7         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE7'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE7',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE8         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE8'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE8',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE9         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE9'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE9',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE10        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE10'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE10',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE11        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE11'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE11',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE12        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE12'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE12',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE13        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE13'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE13',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE14        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE14'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE14',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.ATTRIBUTE15        := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE15'),
                                                                    G_PS_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE15',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.VENDOR_ID          := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_ID');
      X_SCHEDULE_REC.ORG_ID             := GET_NUMBER_VALUE(P_JSON_DATA, 'ORG_ID');
      X_SCHEDULE_REC.INT_MES            := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_MES'),
                                                                    G_PS_INT_MES_MAX_BYTES,
                                                                    'INT_MES',
                                                                    'PARSE_PAYMENT_SCHEDULES');
      X_SCHEDULE_REC.VENDOR_SITE_ID     := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_SITE_ID');

      X_SCHEDULE_REC.CREATION_DATE     := SYSDATE;
      X_SCHEDULE_REC.LAST_UPDATE_DATE  := SYSDATE;
      -- 2026-05-02 echizen_hua: CUX_PAYMENT_SCHEDULES 当前仅有 CREATION_DATE、LAST_UPDATE_DATE 审计字段。

      LOG_MSG('付款计划信息解析完成，INTERFACE_ID=' || X_SCHEDULE_REC.INTERFACE_ID ||
              ', SOURCE_ID=' || X_SCHEDULE_REC.SOURCE_ID ||
              ', EXPENSE_DOC_NUM=' || X_SCHEDULE_REC.EXPENSE_DOC_NUM, 'PARSE_PAYMENT_SCHEDULES');
   END PARSE_PAYMENT_SCHEDULES;

   /*===============================================================
     Program Name:   VALIDATE_PAYMENT_SCHEDULES
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   校验付款计划信息必填字段
     Parameters  :
                  in     P_SCHEDULE_REC    -- 付款计划记录
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息

     Return      :   无
     Description :
                  按表约束、付款方式有效性和 SOURCE_ID 防重口径做接收校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-06-12   echizen_hua       增加 PAYMENT_METHOD 有效性校验
     V1.2      2026-07-06   echizen_hua       付款计划接收前校验对应发票接口数据
   ===============================================================*/
   PROCEDURE VALIDATE_PAYMENT_SCHEDULES(P_SCHEDULE_REC  IN CUX_PAYMENT_SCHEDULES%ROWTYPE,
                                        X_RETURN_STATUS OUT VARCHAR2,
                                        X_RETURN_MESG   OUT VARCHAR2) IS
      L_PAYMENT_METHOD_COUNT NUMBER := 0;
      L_INVOICE_COUNT        NUMBER := 0;
   BEGIN
      LOG_MSG('开始校验付款计划信息，INTERFACE_ID=' || P_SCHEDULE_REC.INTERFACE_ID, 'VALIDATE_PAYMENT_SCHEDULES');

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      ADD_REQUIRED_MSG(P_SCHEDULE_REC.SOURCE_ID, 'SOURCE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.EXPENSE_DOC_NUM, 'EXPENSE_DOC_NUM', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.DESCRIPTION, 'DESCRIPTION', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.CURRENCY_CODE, 'CURRENCY_CODE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.DUE_DATE, 'DUE_DATE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.GROSS_AMOUNT, 'GROSS_AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.PAYMENT_AMOUNT, 'PAYMENT_AMOUNT', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.FROZEN_FLAG, 'FROZEN_FLAG', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.UPDATE_FLAG, 'UPDATE_FLAG', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.INT_STATUS, 'INT_STATUS', X_RETURN_MESG);
      -- 1.1 CREATION_DATE 已在解析阶段使用 SYSDATE 赋值，不再做外部入参必填校验。
      ADD_REQUIRED_MSG(P_SCHEDULE_REC.ORG_ID, 'ORG_ID', X_RETURN_MESG);

      -- 1.2 付款方式编码允许为空；非空时按 EBS 有效付款方式编码口径前置校验。
      IF P_SCHEDULE_REC.PAYMENT_METHOD IS NOT NULL THEN
         LOG_MSG('开始校验付款方式编码，INTERFACE_ID=' || P_SCHEDULE_REC.INTERFACE_ID ||
                 '，PAYMENT_METHOD=' || P_SCHEDULE_REC.PAYMENT_METHOD,
                 'VALIDATE_PAYMENT_SCHEDULES');

         SELECT COUNT(1)
           INTO L_PAYMENT_METHOD_COUNT
           FROM IBY_PAYMENT_METHODS_VL PM
          WHERE PM.INACTIVE_DATE IS NULL
            AND PM.PAYMENT_METHOD_CODE = P_SCHEDULE_REC.PAYMENT_METHOD;

         IF L_PAYMENT_METHOD_COUNT = 0 THEN
            APPEND_RETURN_MSG('字段【PAYMENT_METHOD】取值【' ||
                              P_SCHEDULE_REC.PAYMENT_METHOD ||
                              '】不存在或已失效;',
                              X_RETURN_MESG);
          END IF;
       END IF;

      -- 1.3 付款计划必须先有对应应付发票或预付发票接口头，避免孤立付款计划行落表。
      IF P_SCHEDULE_REC.EXPENSE_DOC_NUM IS NOT NULL
         AND P_SCHEDULE_REC.ORG_ID IS NOT NULL THEN
         LOG_MSG('开始校验付款计划对应发票接口数据，EXPENSE_DOC_NUM=' ||
                 P_SCHEDULE_REC.EXPENSE_DOC_NUM || '，ORG_ID=' ||
                 P_SCHEDULE_REC.ORG_ID,
                 'VALIDATE_PAYMENT_SCHEDULES');

         SELECT COUNT(1)
           INTO L_INVOICE_COUNT
           FROM DUAL
          WHERE EXISTS (SELECT 1
                          FROM CUX_REIMB_INVOICE_H CRH
                         WHERE CRH.INVOICE_NUM = P_SCHEDULE_REC.EXPENSE_DOC_NUM
                           AND CRH.ORG_ID = P_SCHEDULE_REC.ORG_ID)
             OR EXISTS (SELECT 1
                          FROM CUX_CHECKS_REQUEST_H CCH
                         WHERE (CCH.CHECK_REQUEST_NUMBER = P_SCHEDULE_REC.EXPENSE_DOC_NUM
                                OR CCH.INVOICE_NUM = P_SCHEDULE_REC.EXPENSE_DOC_NUM)
                           AND CCH.ORG_ID = P_SCHEDULE_REC.ORG_ID);

         IF L_INVOICE_COUNT = 0 THEN
            APPEND_RETURN_MSG('付款计划对应的应付发票或预付发票接口数据不存在，EXPENSE_DOC_NUM=' ||
                              P_SCHEDULE_REC.EXPENSE_DOC_NUM ||
                              '，ORG_ID=' || TO_CHAR(P_SCHEDULE_REC.ORG_ID) || ';',
                              X_RETURN_MESG);
         END IF;
      END IF;

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('付款计划信息校验失败：' || X_RETURN_MESG, 'VALIDATE_PAYMENT_SCHEDULES');
      ELSE
         LOG_MSG('付款计划信息校验通过', 'VALIDATE_PAYMENT_SCHEDULES');
      END IF;
   END VALIDATE_PAYMENT_SCHEDULES;

   /*===============================================================
     Program Name:   PARSE_PREPAY_NUM_UPAPPLY
     Author      :   vinsion
     Created     :   2026-05-19
     Purpose     :   解析取消核销信息 JSON 到接口表行记录
     Parameters  :
                  in     P_JSON_DATA       -- 请求 JSON 对象
                  in out X_UPAPPLY_REC     -- 取消核销记录

     Return      :   无
     Description :
                  字段直接按 CUX_ERP_PREPAY_NUM_UPAPPLY 表字段名读取；
                  VENDOR_ID 入参按供应商编码 vendor_number 接收并转换为真实供应商 ID；
                  INTERFACE_ID 强制使用序列生成，不接收外部传入；
                  OBJECT_VERSION_NUMBER 默认置 1，REQUEST_ID 保留为空。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-19   vinsion           Creation
   ===============================================================*/
   PROCEDURE PARSE_PREPAY_NUM_UPAPPLY(P_JSON_DATA   IN JSON,
                                      X_UPAPPLY_REC IN OUT CUX_ERP_PREPAY_NUM_UPAPPLY%ROWTYPE) IS
      L_VENDOR_CODE VARCHAR2(30);
   BEGIN
      LOG_MSG('开始解析取消核销信息数据', 'PARSE_PREPAY_NUM_UPAPPLY');

      X_UPAPPLY_REC.INTERFACE_ID         := CUX_ERP_PREPAY_NUM_UPAPPLY_S.NEXTVAL;
      X_UPAPPLY_REC.SOURCE_ID            := JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_ID');
      X_UPAPPLY_REC.PROXY_USER           := JSON_EXT.GET_STRING(P_JSON_DATA, 'PROXY_USER');
      X_UPAPPLY_REC.ORG_ID               := GET_NUMBER_VALUE(P_JSON_DATA, 'ORG_ID');
      X_UPAPPLY_REC.APPLY_DATE           := GET_DATE_VALUE(P_JSON_DATA, 'APPLY_DATE');
      L_VENDOR_CODE                      := JSON_EXT.GET_STRING(P_JSON_DATA, 'VENDOR_ID');
      -- 1.1 VENDOR_ID 入参按供应商编码 vendor_number 接收；未传时保持为空，由后续处理链路按既有逻辑判断。
      IF L_VENDOR_CODE IS NOT NULL THEN
         LOG_MSG('VENDOR_ID 入参按供应商编码回填，VENDOR_NUMBER=' || L_VENDOR_CODE,
                 'PARSE_PREPAY_NUM_UPAPPLY');
         BEGIN
            SELECT PV.VENDOR_ID INTO X_UPAPPLY_REC.VENDOR_ID
              FROM PO_VENDORS PV
             WHERE PV.SEGMENT1 = L_VENDOR_CODE
               AND NVL(PV.END_DATE_ACTIVE, SYSDATE) >= SYSDATE;
            LOG_MSG('按供应商编码回填 VENDOR_ID 成功，VENDOR_NUMBER=' || L_VENDOR_CODE ||
                    ', VENDOR_ID=' || X_UPAPPLY_REC.VENDOR_ID,
                    'PARSE_PREPAY_NUM_UPAPPLY');
         EXCEPTION
            WHEN NO_DATA_FOUND THEN
               LOG_MSG('VENDOR_ID 供应商编码无效，未找到有效供应商，VENDOR_NUMBER=' || L_VENDOR_CODE,
                       'PARSE_PREPAY_NUM_UPAPPLY');
               RAISE_APPLICATION_ERROR(-20001,
                                       'VENDOR_ID 供应商编码无效，未找到有效供应商，VENDOR_NUMBER=' ||
                                       L_VENDOR_CODE);
            WHEN TOO_MANY_ROWS THEN
               LOG_MSG('VENDOR_ID 供应商编码无效，匹配到多个有效供应商，VENDOR_NUMBER=' || L_VENDOR_CODE,
                       'PARSE_PREPAY_NUM_UPAPPLY');
               RAISE_APPLICATION_ERROR(-20002,
                                       'VENDOR_ID 供应商编码无效，匹配到多个有效供应商，VENDOR_NUMBER=' ||
                                       L_VENDOR_CODE);
         END;
      END IF;
      X_UPAPPLY_REC.PREPAY_NUM           := JSON_EXT.GET_STRING(P_JSON_DATA, 'PREPAY_NUM');
      X_UPAPPLY_REC.AMOUNT               := GET_NUMBER_VALUE(P_JSON_DATA, 'AMOUNT');
      X_UPAPPLY_REC.CURRENCY_CODE        := JSON_EXT.GET_STRING(P_JSON_DATA, 'CURRENCY_CODE');
      X_UPAPPLY_REC.APPLY_NUM            := JSON_EXT.GET_STRING(P_JSON_DATA, 'APPLY_NUM');
      X_UPAPPLY_REC.INT_STATUS           := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_STATUS'),
                                                G_NEW_STATUS);
      X_UPAPPLY_REC.INT_MES              := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_MES');
      X_UPAPPLY_REC.INT_CODE             := JSON_EXT.GET_STRING(P_JSON_DATA, 'INT_CODE');
      X_UPAPPLY_REC.EMS_CHECK_ID         := GET_NUMBER_VALUE(P_JSON_DATA, 'EMS_CHECK_ID');
      X_UPAPPLY_REC.EMS_CHECK_NUM        := JSON_EXT.GET_STRING(P_JSON_DATA, 'EMS_CHECK_NUM');
      X_UPAPPLY_REC.EMS_INVOICE_ID       := GET_NUMBER_VALUE(P_JSON_DATA, 'EMS_INVOICE_ID');
      X_UPAPPLY_REC.EMS_INVOICE_NUM      := JSON_EXT.GET_STRING(P_JSON_DATA, 'EMS_INVOICE_NUM');
      X_UPAPPLY_REC.ATTRIBUTE1           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE1');
      X_UPAPPLY_REC.ATTRIBUTE2           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE2');
      X_UPAPPLY_REC.ATTRIBUTE3           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE3');
      X_UPAPPLY_REC.ATTRIBUTE4           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE4');
      X_UPAPPLY_REC.ATTRIBUTE5           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE5');
      X_UPAPPLY_REC.ATTRIBUTE6           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE6');
      X_UPAPPLY_REC.ATTRIBUTE7           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE7');
      X_UPAPPLY_REC.ATTRIBUTE8           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE8');
      X_UPAPPLY_REC.ATTRIBUTE9           := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE9');
      X_UPAPPLY_REC.ATTRIBUTE10          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE10');
      X_UPAPPLY_REC.ATTRIBUTE11          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE11');
      X_UPAPPLY_REC.ATTRIBUTE12          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE12');
      X_UPAPPLY_REC.ATTRIBUTE13          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE13');
      X_UPAPPLY_REC.ATTRIBUTE14          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE14');
      X_UPAPPLY_REC.ATTRIBUTE15          := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE15');
      X_UPAPPLY_REC.ATTRIBUTE_CATEGORY   := JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE_CATEGORY');
      X_UPAPPLY_REC.VENDOR_SITE_ID       := GET_NUMBER_VALUE(P_JSON_DATA, 'VENDOR_SITE_ID');
      X_UPAPPLY_REC.CHECK_REQUEST_NUMBER := JSON_EXT.GET_STRING(P_JSON_DATA, 'CHECK_REQUEST_NUMBER');
      -- 1.0 BILL_TYPE 按表字段 150 字节清洗截断，兼容 HEC 单据类型+流程名长描述。
      X_UPAPPLY_REC.BILL_TYPE            := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'BILL_TYPE'),
                                                                    G_BILL_TYPE_MAX_BYTES,
                                                                    'BILL_TYPE',
                                                                    'PARSE_PREPAY_NUM_UPAPPLY');
      -- 1.1 内部关联 ID 不接收外部入参，保留为空由后续内部链路处理。
      X_UPAPPLY_REC.CHECK_REQUEST_ID := NULL;
      X_UPAPPLY_REC.FEE_LOAN_ID      := NULL;
      X_UPAPPLY_REC.REPAY_INFO_L_ID  := NULL;
      X_UPAPPLY_REC.MES_INTERFACE_ID := NULL;
      -- 1.2 取消核销默认未锁定，版本号为 1，请求 ID 由并发程序回填。
      X_UPAPPLY_REC.OBJECT_VERSION_NUMBER := 1;
      X_UPAPPLY_REC.REQUEST_ID            := NULL;

      X_UPAPPLY_REC.CREATION_DATE     := SYSDATE;
      X_UPAPPLY_REC.CREATED_BY        := GET_USER_ID;
      X_UPAPPLY_REC.LAST_UPDATE_DATE  := SYSDATE;
      X_UPAPPLY_REC.LAST_UPDATED_BY   := GET_USER_ID;
      X_UPAPPLY_REC.LAST_UPDATE_LOGIN := GET_LOGIN_ID;

      LOG_MSG('取消核销信息解析完成，INTERFACE_ID=' || X_UPAPPLY_REC.INTERFACE_ID || ', SOURCE_ID=' ||
              X_UPAPPLY_REC.SOURCE_ID || ', APPLY_NUM=' || X_UPAPPLY_REC.APPLY_NUM,
              'PARSE_PREPAY_NUM_UPAPPLY');
   END PARSE_PREPAY_NUM_UPAPPLY;

   /*===============================================================
        Program Name:   VALIDATE_PREPAY_NUM_UPAPPLY
        Author      :   vinsion
        Created     :   2026-05-19
        Purpose     :   校验取消核销信息必填字段
        Parameters  :
                     in     P_UPAPPLY_REC     -- 取消核销记录
                     out    X_RETURN_STATUS   -- 返回状态
                     out    X_RETURN_MESG     -- 返回消息

        Return      :   无
        Description :
                     按表约束和 SOURCE_ID 防重口径做最小必填校验。

        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-05-19   vinsion           Creation
      ===============================================================*/
   PROCEDURE VALIDATE_PREPAY_NUM_UPAPPLY(P_UPAPPLY_REC   IN CUX_ERP_PREPAY_NUM_UPAPPLY%ROWTYPE,
                                         X_RETURN_STATUS OUT VARCHAR2,
                                         X_RETURN_MESG   OUT VARCHAR2) IS
   BEGIN
      LOG_MSG('开始校验取消核销信息，INTERFACE_ID=' || P_UPAPPLY_REC.INTERFACE_ID,
              'VALIDATE_PREPAY_NUM_UPAPPLY');

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      ADD_REQUIRED_MSG(P_UPAPPLY_REC.SOURCE_ID, 'SOURCE_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_UPAPPLY_REC.PROXY_USER, 'PROXY_USER', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_UPAPPLY_REC.ORG_ID, 'ORG_ID', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_UPAPPLY_REC.INT_STATUS, 'INT_STATUS', X_RETURN_MESG);

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('取消核销信息校验失败：' || X_RETURN_MESG, 'VALIDATE_PREPAY_NUM_UPAPPLY');
      ELSE
         LOG_MSG('取消核销信息校验通过', 'VALIDATE_PREPAY_NUM_UPAPPLY');
      END IF;
   END VALIDATE_PREPAY_NUM_UPAPPLY;

   /*===============================================================
        Program Name:   SAVE_PREPAY_NUM_UPAPPLY_DOC
        Author      :   vinsion
        Created     :   2026-05-19
        Purpose     :   解析并插入 HEC 取消核销信息
        Parameters  :
                     in     P_REQUEST_DATA    -- JSON 请求报文
                     out    X_SOURCE_NUM      -- 来源单号/来源ID
                     out    X_RETURN_STATUS   -- 返回状态
                     out    X_RETURN_MESG     -- 返回消息

        Return      :   无
        Description :
                     接收取消核销信息，写入 CUX_ERP_PREPAY_NUM_UPAPPLY；
                     支持 DATA 数组批量接收，兼容原单对象格式；
                     按 SOURCE_ID 做幂等校验，并由唯一索引兜底并发重复写入。

        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-05-19   vinsion           Creation
      ===============================================================*/
   PROCEDURE SAVE_PREPAY_NUM_UPAPPLY_DOC(P_REQUEST_DATA  IN CLOB,
                                         X_SOURCE_NUM    OUT VARCHAR2,
                                         X_RETURN_STATUS OUT VARCHAR2,
                                         X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME           VARCHAR2(50) := 'SAVE_PREPAY_NUM_UPAPPLY_DOC';
      L_JSON_DATA          JSON;
      L_JSON_LIST          JSON_LIST;
      L_ROW_JSON           JSON;
      L_UPAPPLY_REC        CUX_ERP_PREPAY_NUM_UPAPPLY%ROWTYPE;
      L_UPAPPLY_TBL        T_PREPAY_NUM_UPAPPLY_TBL;
      L_UPAPPLY_ROW_NO_MAP T_INDEX_MAP;
      L_SEEN_SRC_MAP       T_VARCHAR_FLAG_MAP;
      L_RECORD_COUNT       NUMBER := 0;
      L_UPAPPLY_COUNT      NUMBER := 0;
      L_EXISTS             NUMBER;
      L_ROW_MESG           VARCHAR2(4000);
      L_BATCH_MESG         VARCHAR2(4000);
      L_DUP_KEY            VARCHAR2(500);
      L_HAS_ROW_ERROR      BOOLEAN;
      L_BULK_IDX           PLS_INTEGER;
      L_BULK_ERR           PLS_INTEGER;
      E_BULK_ERRORS EXCEPTION;
      PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
            LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      -- 1.1 解析 DATA 数组批量接收取消核销记录，未传 DATA 时兼容原单对象格式。
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'DATA');
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】解析异常：' || SQLERRM || '，请确保该字段为取消核销记录数组;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      IF L_JSON_LIST IS NULL THEN
         L_RECORD_COUNT := 1;
         LOG_MSG('未传 DATA 数组，按兼容单对象格式处理取消核销记录', L_API_NAME);
      ELSE
         IF L_JSON_LIST.COUNT = 0 THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】不能为空，至少需要一条取消核销记录;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;

         L_RECORD_COUNT := L_JSON_LIST.COUNT;
         LOG_MSG('DATA 数组解析完成，取消核销记录数=' || L_RECORD_COUNT, L_API_NAME);
      END IF;

      FOR I IN 1 .. L_RECORD_COUNT
      LOOP
         L_UPAPPLY_REC   := NULL;
         L_ROW_MESG      := NULL;
         L_HAS_ROW_ERROR := FALSE;

         -- 2.1 捕获 DATA 行级解析异常，数字和日期格式错误按原始行号汇总返回。
         BEGIN
            IF L_JSON_LIST IS NULL THEN
               L_ROW_JSON := L_JSON_DATA;
            ELSE
               L_ROW_JSON := JSON(L_JSON_LIST.GET(I));
            END IF;

            PARSE_PREPAY_NUM_UPAPPLY(P_JSON_DATA => L_ROW_JSON, X_UPAPPLY_REC => L_UPAPPLY_REC);
         EXCEPTION
            WHEN OTHERS THEN
               L_HAS_ROW_ERROR := TRUE;
               X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
               L_ROW_MESG      := '第' || I || '行解析失败:' ||
                                  REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM), '^ORA-[0-9]+: ', '');
               APPEND_RETURN_MSG(L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('取消核销第' || I || '行解析失败：' || SQLERRM, L_API_NAME);
         END;

         IF NOT L_HAS_ROW_ERROR THEN
            VALIDATE_PREPAY_NUM_UPAPPLY(P_UPAPPLY_REC   => L_UPAPPLY_REC,
                                        X_RETURN_STATUS => X_RETURN_STATUS,
                                        X_RETURN_MESG   => L_ROW_MESG);

            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               APPEND_RETURN_MSG('第' || I || '行:' || L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('取消核销第' || I || '行校验失败：' || L_ROW_MESG, L_API_NAME);
            ELSE
               L_DUP_KEY := L_UPAPPLY_REC.SOURCE_ID;
               IF L_SEEN_SRC_MAP.EXISTS(L_DUP_KEY) THEN
                  APPEND_RETURN_MSG('第' || I || '行.SOURCE_ID重复，值=' || L_DUP_KEY || ';',
                                    L_BATCH_MESG);
                  LOG_MSG('取消核销第' || I || '行报文内 SOURCE_ID 重复：' || L_DUP_KEY,
                          L_API_NAME);
               ELSE
                  L_SEEN_SRC_MAP(L_DUP_KEY) := 'Y';

                  LOG_MSG('开始校验取消核销来源ID幂等性，行序号=' || I || '，SOURCE_ID=' || L_UPAPPLY_REC.SOURCE_ID,
                          L_API_NAME);
                  SELECT COUNT(1)
                    INTO L_EXISTS
                    FROM DUAL
                   WHERE EXISTS (SELECT 1
                            FROM CUX_ERP_PREPAY_NUM_UPAPPLY
                           WHERE SOURCE_ID = L_UPAPPLY_REC.SOURCE_ID);

                  IF L_EXISTS > 0 THEN
                     APPEND_RETURN_MSG('第' || I || '行取消核销来源ID已存在，SOURCE_ID=' ||
                                       L_UPAPPLY_REC.SOURCE_ID || '，不允许重复接收;',
                                       L_BATCH_MESG);
                     LOG_MSG('取消核销第' || I || '行来源ID已存在：' || L_UPAPPLY_REC.SOURCE_ID,
                             L_API_NAME);
                  ELSE
                     L_UPAPPLY_COUNT := L_UPAPPLY_COUNT + 1;
                     L_UPAPPLY_TBL(L_UPAPPLY_COUNT) := L_UPAPPLY_REC;
                     L_UPAPPLY_ROW_NO_MAP(L_UPAPPLY_COUNT) := I;

                     IF X_SOURCE_NUM IS NULL THEN
                        X_SOURCE_NUM := NVL(L_UPAPPLY_REC.APPLY_NUM, L_UPAPPLY_REC.SOURCE_ID);
                     END IF;
                  END IF;
               END IF;
            END IF;
         END IF;
      END LOOP;

      IF L_BATCH_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := L_BATCH_MESG;
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_UPAPPLY_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '未解析到有效的取消核销记录;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_UPAPPLY_COUNT > 1 THEN
         X_SOURCE_NUM := NVL(X_SOURCE_NUM, '取消核销批量') || '等' || L_UPAPPLY_COUNT || '条';
      END IF;

      -- 3.1 使用 FORALL 批量写入取消核销记录，批量异常按原始 DATA 行号返回。
      LOG_MSG('开始批量写入取消核销记录，记录数=' || L_UPAPPLY_COUNT, L_API_NAME);
      BEGIN
         FORALL I IN 1 .. L_UPAPPLY_COUNT SAVE EXCEPTIONS
            INSERT INTO CUX_ERP_PREPAY_NUM_UPAPPLY
               (INTERFACE_ID,
                SOURCE_ID,
                PROXY_USER,
                ORG_ID,
                APPLY_DATE,
                VENDOR_ID,
                PREPAY_NUM,
                AMOUNT,
                CURRENCY_CODE,
                APPLY_NUM,
                INT_STATUS,
                INT_MES,
                INT_CODE,
                EMS_CHECK_ID,
                EMS_CHECK_NUM,
                EMS_INVOICE_ID,
                EMS_INVOICE_NUM,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
                CREATION_DATE,
                CREATED_BY,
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
                ATTRIBUTE_CATEGORY,
                VENDOR_SITE_ID,
                CHECK_REQUEST_ID,
                CHECK_REQUEST_NUMBER,
                FEE_LOAN_ID,
                REPAY_INFO_L_ID,
                BILL_TYPE,
                MES_INTERFACE_ID,
                OBJECT_VERSION_NUMBER,
                REQUEST_ID)
            VALUES
               (L_UPAPPLY_TBL(I).INTERFACE_ID,
                L_UPAPPLY_TBL(I).SOURCE_ID,
                L_UPAPPLY_TBL(I).PROXY_USER,
                L_UPAPPLY_TBL(I).ORG_ID,
                L_UPAPPLY_TBL(I).APPLY_DATE,
                L_UPAPPLY_TBL(I).VENDOR_ID,
                L_UPAPPLY_TBL(I).PREPAY_NUM,
                L_UPAPPLY_TBL(I).AMOUNT,
                L_UPAPPLY_TBL(I).CURRENCY_CODE,
                L_UPAPPLY_TBL(I).APPLY_NUM,
                L_UPAPPLY_TBL(I).INT_STATUS,
                L_UPAPPLY_TBL(I).INT_MES,
                L_UPAPPLY_TBL(I).INT_CODE,
                L_UPAPPLY_TBL(I).EMS_CHECK_ID,
                L_UPAPPLY_TBL(I).EMS_CHECK_NUM,
                L_UPAPPLY_TBL(I).EMS_INVOICE_ID,
                L_UPAPPLY_TBL(I).EMS_INVOICE_NUM,
                L_UPAPPLY_TBL(I).LAST_UPDATE_DATE,
                L_UPAPPLY_TBL(I).LAST_UPDATED_BY,
                L_UPAPPLY_TBL(I).LAST_UPDATE_LOGIN,
                L_UPAPPLY_TBL(I).CREATION_DATE,
                L_UPAPPLY_TBL(I).CREATED_BY,
                L_UPAPPLY_TBL(I).ATTRIBUTE1,
                L_UPAPPLY_TBL(I).ATTRIBUTE2,
                L_UPAPPLY_TBL(I).ATTRIBUTE3,
                L_UPAPPLY_TBL(I).ATTRIBUTE4,
                L_UPAPPLY_TBL(I).ATTRIBUTE5,
                L_UPAPPLY_TBL(I).ATTRIBUTE6,
                L_UPAPPLY_TBL(I).ATTRIBUTE7,
                L_UPAPPLY_TBL(I).ATTRIBUTE8,
                L_UPAPPLY_TBL(I).ATTRIBUTE9,
                L_UPAPPLY_TBL(I).ATTRIBUTE10,
                L_UPAPPLY_TBL(I).ATTRIBUTE11,
                L_UPAPPLY_TBL(I).ATTRIBUTE12,
                L_UPAPPLY_TBL(I).ATTRIBUTE13,
                L_UPAPPLY_TBL(I).ATTRIBUTE14,
                L_UPAPPLY_TBL(I).ATTRIBUTE15,
                L_UPAPPLY_TBL(I).ATTRIBUTE_CATEGORY,
                L_UPAPPLY_TBL(I).VENDOR_SITE_ID,
                L_UPAPPLY_TBL(I).CHECK_REQUEST_ID,
                L_UPAPPLY_TBL(I).CHECK_REQUEST_NUMBER,
                L_UPAPPLY_TBL(I).FEE_LOAN_ID,
                L_UPAPPLY_TBL(I).REPAY_INFO_L_ID,
                L_UPAPPLY_TBL(I).BILL_TYPE,
                L_UPAPPLY_TBL(I).MES_INTERFACE_ID,
                L_UPAPPLY_TBL(I).OBJECT_VERSION_NUMBER,
                L_UPAPPLY_TBL(I).REQUEST_ID);
      EXCEPTION
         WHEN E_BULK_ERRORS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := NULL;

            FOR J IN 1 .. SQL%BULK_EXCEPTIONS.COUNT
            LOOP
               L_BULK_IDX := SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;
               L_BULK_ERR := ABS(SQL%BULK_EXCEPTIONS(J).ERROR_CODE);

               IF L_BULK_ERR = 1 THEN
                  APPEND_RETURN_MSG('第' || L_UPAPPLY_ROW_NO_MAP(L_BULK_IDX) || '行.SOURCE_ID已存在，值=' || L_UPAPPLY_TBL(L_BULK_IDX)
                                    .SOURCE_ID || ';',
                                    X_RETURN_MESG);
               ELSE
                  APPEND_RETURN_MSG('第' || L_UPAPPLY_ROW_NO_MAP(L_BULK_IDX) || '行写入失败，ORA-' ||
                                    L_BULK_ERR || '，SOURCE_ID=' || L_UPAPPLY_TBL(L_BULK_IDX)
                                    .SOURCE_ID || ';',
                                    X_RETURN_MESG);
               END IF;
            END LOOP;

            LOG_MSG('取消核销批量写入失败：' || X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := '接收成功，取消核销记录数=' || L_UPAPPLY_COUNT || '，首条来源ID=' || L_UPAPPLY_TBL(1)
                        .SOURCE_ID;

      LOG_MSG(L_API_NAME || ' 处理完成：' || X_RETURN_MESG, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         IF X_RETURN_MESG IS NULL THEN
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':业务校验失败';
         ELSE
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':' || X_RETURN_MESG;
         END IF;
         LOG_MSG('业务异常：' || X_RETURN_MESG, L_API_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                 DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                 L_API_NAME);
   END SAVE_PREPAY_NUM_UPAPPLY_DOC;

   /*===============================================================
        Program Name:   RECEIVE_PREPAY_NUM_UPAPPLY
        Author      :   vinsion
        Created     :   2026-05-19
        Purpose     :   HEC 取消核销信息接收入口
        Parameters  :
                     in   P_REQUEST_DATA      -- 取消核销信息 JSON 请求报文

        Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
        Description :
                     独立接收取消核销信息，写入 CUX_ERP_PREPAY_NUM_UPAPPLY。

        Update History
        Version    Date         Name             Description
        --------  ----------   ---------------   --------------------
        V1.0      2026-05-19   vinsion           Creation
      ===============================================================*/
   FUNCTION RECEIVE_PREPAY_NUM_UPAPPLY(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_PREPAY_NUM_UPAPPLY';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      L_SOURCE_NUM          VARCHAR2(200);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      -- vinsion@2026-05-21 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_PREPAY_NUM_UPAPPLY_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                                     X_SOURCE_NUM    => L_SOURCE_NUM,
                                     X_RETURN_STATUS => L_RETURN_STATUS,
                                     X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                 DBMS_UTILITY.FORMAT_ERROR_BACKTRACE,
                 L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_PREPAY_NUM_UPAPPLY;

   /*===============================================================
     Program Name:   SAVE_PAYMENT_SCHEDULES_DOC
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   解析并插入 HEC 付款计划信息
     Parameters  :
                  in     P_REQUEST_DATA    -- JSON 请求报文
                  out    X_SOURCE_NUM      -- 来源单号/来源ID
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息

     Return      :   无
     Description :
                  接收付款计划信息，写入 CUX_PAYMENT_SCHEDULES；
                  支持 DATA 数组批量接收，兼容原单对象格式；
                  按 SOURCE_ID 做幂等校验，并由唯一索引兜底并发重复写入。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-06   echizen_hua       Support DATA array batch receive
     V1.2      2026-05-21   vinsion           INSERT 增加 CURRENT_PAY_AMOUNT 字段
   ===============================================================*/
   PROCEDURE SAVE_PAYMENT_SCHEDULES_DOC(P_REQUEST_DATA  IN CLOB,
                                        X_SOURCE_NUM    OUT VARCHAR2,
                                        X_RETURN_STATUS OUT VARCHAR2,
                                        X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME       VARCHAR2(50) := 'SAVE_PAYMENT_SCHEDULES_DOC';
      L_JSON_DATA      JSON;
      L_JSON_LIST      JSON_LIST;
      L_ROW_JSON       JSON;
      L_SCHEDULE_REC   CUX_PAYMENT_SCHEDULES%ROWTYPE;
      L_SCHEDULE_TBL   T_PAYMENT_SCHEDULES_TBL;
      L_SCHEDULE_ROW_NO_MAP T_INDEX_MAP;
      L_SEEN_SRC_MAP   T_VARCHAR_FLAG_MAP;
      L_RECORD_COUNT   NUMBER := 0;
      L_SCHEDULE_COUNT NUMBER := 0;
      L_EXISTS         NUMBER;
      L_ROW_MESG       VARCHAR2(4000);
      L_BATCH_MESG     VARCHAR2(4000);
      L_DUP_KEY        VARCHAR2(500);
      L_AMOUNT_GROUP_KEY     VARCHAR2(500);
      L_COMPARE_GROUP_KEY    VARCHAR2(500);
      L_AMOUNT_GROUP_MAP     T_VARCHAR_FLAG_MAP;
      L_AMOUNT_PAYMENT_TOTAL NUMBER;
      L_AMOUNT_GROUP_GROSS   NUMBER;
      L_HAS_ROW_ERROR  BOOLEAN;
      L_BULK_IDX       PLS_INTEGER;
      L_BULK_ERR       PLS_INTEGER;
      E_BULK_ERRORS    EXCEPTION;
      PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
             LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
             RAISE FND_API.G_EXC_ERROR;
      END;

      -- 1.1 解析 DATA 数组批量接收付款计划记录，未传 DATA 时兼容原单对象格式。
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'DATA');
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】解析异常：' || SQLERRM ||
                               '，请确保该字段为付款计划记录数组;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      IF L_JSON_LIST IS NULL THEN
         L_RECORD_COUNT := 1;
         LOG_MSG('未传 DATA 数组，按兼容单对象格式处理付款计划记录', L_API_NAME);
      ELSE
         IF L_JSON_LIST.COUNT = 0 THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】不能为空，至少需要一条付款计划记录;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;

         L_RECORD_COUNT := L_JSON_LIST.COUNT;
         LOG_MSG('DATA 数组解析完成，付款计划记录数=' || L_RECORD_COUNT, L_API_NAME);
      END IF;

      FOR I IN 1 .. L_RECORD_COUNT LOOP
         L_SCHEDULE_REC := NULL;
         L_ROW_MESG     := NULL;
         L_HAS_ROW_ERROR := FALSE;

         -- 2.1 捕获 DATA 行级解析异常，数字和日期格式错误按原始行号汇总返回。
         BEGIN
            IF L_JSON_LIST IS NULL THEN
               L_ROW_JSON := L_JSON_DATA;
            ELSE
               L_ROW_JSON := JSON(L_JSON_LIST.GET(I));
            END IF;

            PARSE_PAYMENT_SCHEDULES(P_JSON_DATA    => L_ROW_JSON,
                                    X_SCHEDULE_REC => L_SCHEDULE_REC);
         EXCEPTION
            WHEN OTHERS THEN
               L_HAS_ROW_ERROR := TRUE;
               X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
               L_ROW_MESG      := '第' || I || '行解析失败:' ||
                                  REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM),
                                                 '^ORA-[0-9]+: ',
                                                 '');
               APPEND_RETURN_MSG(L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('付款计划第' || I || '行解析失败：' || SQLERRM,
                       L_API_NAME);
         END;

         IF NOT L_HAS_ROW_ERROR THEN
            VALIDATE_PAYMENT_SCHEDULES(P_SCHEDULE_REC  => L_SCHEDULE_REC,
                                       X_RETURN_STATUS => X_RETURN_STATUS,
                                       X_RETURN_MESG   => L_ROW_MESG);

            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               APPEND_RETURN_MSG('第' || I || '行:' || L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('付款计划第' || I || '行校验失败：' || L_ROW_MESG, L_API_NAME);
            ELSE
            L_DUP_KEY := L_SCHEDULE_REC.SOURCE_ID;
            IF L_SEEN_SRC_MAP.EXISTS(L_DUP_KEY) THEN
               APPEND_RETURN_MSG('第' || I || '行.SOURCE_ID重复，值=' ||
                                 L_DUP_KEY || ';',
                                 L_BATCH_MESG);
               LOG_MSG('付款计划第' || I || '行报文内 SOURCE_ID 重复：' ||
                       L_DUP_KEY, L_API_NAME);
            ELSE
               L_SEEN_SRC_MAP(L_DUP_KEY) := 'Y';

               LOG_MSG('开始校验付款计划来源ID幂等性，行序号=' || I ||
                       '，SOURCE_ID=' || L_SCHEDULE_REC.SOURCE_ID, L_API_NAME);
               SELECT COUNT(1)
                 INTO L_EXISTS
                 FROM DUAL
                WHERE EXISTS (SELECT 1
                                FROM CUX_PAYMENT_SCHEDULES
                               WHERE SOURCE_ID = L_SCHEDULE_REC.SOURCE_ID);

               IF L_EXISTS > 0 THEN
                  APPEND_RETURN_MSG('第' || I || '行付款计划来源ID已存在，SOURCE_ID=' ||
                                    L_SCHEDULE_REC.SOURCE_ID || '，不允许重复接收;',
                                    L_BATCH_MESG);
                  LOG_MSG('付款计划第' || I || '行来源ID已存在：' ||
                          L_SCHEDULE_REC.SOURCE_ID, L_API_NAME);
               ELSE
                  L_SCHEDULE_COUNT := L_SCHEDULE_COUNT + 1;
                  L_SCHEDULE_TBL(L_SCHEDULE_COUNT) := L_SCHEDULE_REC;
                  L_SCHEDULE_ROW_NO_MAP(L_SCHEDULE_COUNT) := I;

                  IF X_SOURCE_NUM IS NULL THEN
                     X_SOURCE_NUM := NVL(L_SCHEDULE_REC.EXPENSE_DOC_NUM,
                                          L_SCHEDULE_REC.SOURCE_ID);
                  END IF;
               END IF;
            END IF;
            END IF;
         END IF;
      END LOOP;

      IF L_BATCH_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := L_BATCH_MESG;
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_SCHEDULE_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '未解析到有效的付款计划记录;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      -- 3.1 V1.x 2026-07-16 echizen_hua: 接收阶段不再强制 GROSS_AMOUNT 与 PAYMENT_AMOUNT 符号一致，
      -- 允许同票正负行拆分落表；金额正确性改由分组合计与处理侧合并校验承接。
      -- 3.2 按 EXPENSE_DOC_NUM + ORG_ID + VENDOR_ID + UPDATE_FLAG 分组校验付款金额合计。
      FOR I IN 1 .. L_SCHEDULE_COUNT LOOP
         L_AMOUNT_GROUP_KEY := NVL(L_SCHEDULE_TBL(I).EXPENSE_DOC_NUM, '#NULL#') || '|' ||
                               NVL(TO_CHAR(L_SCHEDULE_TBL(I).ORG_ID), '#NULL#') || '|' ||
                               NVL(TO_CHAR(L_SCHEDULE_TBL(I).VENDOR_ID), '#NULL#') || '|' ||
                               NVL(L_SCHEDULE_TBL(I).UPDATE_FLAG, '#NULL#');

         IF NOT L_AMOUNT_GROUP_MAP.EXISTS(L_AMOUNT_GROUP_KEY) THEN
            L_AMOUNT_GROUP_MAP(L_AMOUNT_GROUP_KEY) := 'Y';
            L_AMOUNT_PAYMENT_TOTAL := 0;
            L_AMOUNT_GROUP_GROSS   := L_SCHEDULE_TBL(I).GROSS_AMOUNT;

            FOR J IN 1 .. L_SCHEDULE_COUNT LOOP
               L_COMPARE_GROUP_KEY := NVL(L_SCHEDULE_TBL(J).EXPENSE_DOC_NUM, '#NULL#') || '|' ||
                                      NVL(TO_CHAR(L_SCHEDULE_TBL(J).ORG_ID), '#NULL#') || '|' ||
                                      NVL(TO_CHAR(L_SCHEDULE_TBL(J).VENDOR_ID), '#NULL#') || '|' ||
                                      NVL(L_SCHEDULE_TBL(J).UPDATE_FLAG, '#NULL#');

               IF L_COMPARE_GROUP_KEY = L_AMOUNT_GROUP_KEY THEN
                  L_AMOUNT_PAYMENT_TOTAL := L_AMOUNT_PAYMENT_TOTAL +
                                            NVL(L_SCHEDULE_TBL(J).PAYMENT_AMOUNT, 0);

                  IF ROUND(NVL(L_SCHEDULE_TBL(J).GROSS_AMOUNT, 0), 2) <>
                     ROUND(NVL(L_AMOUNT_GROUP_GROSS, 0), 2) THEN
                     APPEND_RETURN_MSG('第' || L_SCHEDULE_ROW_NO_MAP(J) ||
                                       '行.GROSS_AMOUNT与同组付款计划总金额不一致，单据号=' ||
                                       L_SCHEDULE_TBL(J).EXPENSE_DOC_NUM ||
                                       '，GROSS_AMOUNT=' ||
                                       TO_CHAR(L_SCHEDULE_TBL(J).GROSS_AMOUNT) ||
                                       '，同组首条GROSS_AMOUNT=' ||
                                       TO_CHAR(L_AMOUNT_GROUP_GROSS) || ';',
                                       L_BATCH_MESG);
                  END IF;
               END IF;
            END LOOP;

            IF ROUND(NVL(L_AMOUNT_PAYMENT_TOTAL, 0), 2) <>
               ROUND(NVL(L_AMOUNT_GROUP_GROSS, 0), 2) THEN
               APPEND_RETURN_MSG('付款计划金额合计与总金额不一致，单据号=' ||
                                 L_SCHEDULE_TBL(I).EXPENSE_DOC_NUM ||
                                 '，GROSS_AMOUNT=' ||
                                 TO_CHAR(L_AMOUNT_GROUP_GROSS) ||
                                 '，PAYMENT_AMOUNT合计=' ||
                                 TO_CHAR(L_AMOUNT_PAYMENT_TOTAL) || ';',
                                 L_BATCH_MESG);
               LOG_MSG('付款计划金额合计校验失败，单据号=' ||
                       L_SCHEDULE_TBL(I).EXPENSE_DOC_NUM ||
                       '，GROSS_AMOUNT=' || L_AMOUNT_GROUP_GROSS ||
                       '，PAYMENT_AMOUNT合计=' || L_AMOUNT_PAYMENT_TOTAL,
                       L_API_NAME);
            END IF;
         END IF;
      END LOOP;

      IF L_BATCH_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := L_BATCH_MESG;
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_SCHEDULE_COUNT > 1 THEN
         X_SOURCE_NUM := NVL(X_SOURCE_NUM, '付款计划批量') || '等' ||
                         L_SCHEDULE_COUNT || '条';
      END IF;

      -- 4.1 ATTRIBUTE 列按 1-15 顺序排列，保持付款计划写入字段顺序清晰。
      -- 4.2 使用 FORALL 批量写入付款计划记录，批量异常按原始 DATA 行号返回。
      LOG_MSG('开始批量写入付款计划记录，记录数=' || L_SCHEDULE_COUNT, L_API_NAME);
      BEGIN
         FORALL I IN 1 .. L_SCHEDULE_COUNT SAVE EXCEPTIONS
            INSERT INTO CUX_PAYMENT_SCHEDULES
               (INTERFACE_ID,
                SOURCE_CODE,
                SOURCE_ID,
                EXPENSE_DOC_NUM,
                PLANNED_PAYMENT_ID,
                DESCRIPTION,
                CURRENCY_CODE,
                DUE_DATE,
                GROSS_AMOUNT,
                PAYMENT_AMOUNT,
                CURRENT_PAY_AMOUNT,
                FROZEN_FLAG,
                UPDATE_FLAG,
                INT_STATUS,
                PAYMENT_PRIORITY,
                PAYMENT_METHOD,
                CREATION_DATE,
                LAST_UPDATE_DATE,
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
                VENDOR_ID,
                ORG_ID,
                INT_MES,
                VENDOR_SITE_ID)
            VALUES
               (L_SCHEDULE_TBL(I).INTERFACE_ID,
                L_SCHEDULE_TBL(I).SOURCE_CODE,
                L_SCHEDULE_TBL(I).SOURCE_ID,
                L_SCHEDULE_TBL(I).EXPENSE_DOC_NUM,
                L_SCHEDULE_TBL(I).PLANNED_PAYMENT_ID,
                L_SCHEDULE_TBL(I).DESCRIPTION,
                L_SCHEDULE_TBL(I).CURRENCY_CODE,
                L_SCHEDULE_TBL(I).DUE_DATE,
                L_SCHEDULE_TBL(I).GROSS_AMOUNT,
                L_SCHEDULE_TBL(I).PAYMENT_AMOUNT,
                L_SCHEDULE_TBL(I).CURRENT_PAY_AMOUNT,
                L_SCHEDULE_TBL(I).FROZEN_FLAG,
                L_SCHEDULE_TBL(I).UPDATE_FLAG,
                L_SCHEDULE_TBL(I).INT_STATUS,
                L_SCHEDULE_TBL(I).PAYMENT_PRIORITY,
                L_SCHEDULE_TBL(I).PAYMENT_METHOD,
                L_SCHEDULE_TBL(I).CREATION_DATE,
                L_SCHEDULE_TBL(I).LAST_UPDATE_DATE,
                L_SCHEDULE_TBL(I).ATTRIBUTE1,
                L_SCHEDULE_TBL(I).ATTRIBUTE2,
                L_SCHEDULE_TBL(I).ATTRIBUTE3,
                L_SCHEDULE_TBL(I).ATTRIBUTE4,
                L_SCHEDULE_TBL(I).ATTRIBUTE5,
                L_SCHEDULE_TBL(I).ATTRIBUTE6,
                L_SCHEDULE_TBL(I).ATTRIBUTE7,
                L_SCHEDULE_TBL(I).ATTRIBUTE8,
                L_SCHEDULE_TBL(I).ATTRIBUTE9,
                L_SCHEDULE_TBL(I).ATTRIBUTE10,
                L_SCHEDULE_TBL(I).ATTRIBUTE11,
                L_SCHEDULE_TBL(I).ATTRIBUTE12,
                L_SCHEDULE_TBL(I).ATTRIBUTE13,
                L_SCHEDULE_TBL(I).ATTRIBUTE14,
                L_SCHEDULE_TBL(I).ATTRIBUTE15,
                 L_SCHEDULE_TBL(I).VENDOR_ID,
                 L_SCHEDULE_TBL(I).ORG_ID,
                 L_SCHEDULE_TBL(I).INT_MES,
                 L_SCHEDULE_TBL(I).VENDOR_SITE_ID);
      EXCEPTION
         WHEN E_BULK_ERRORS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := NULL;

            FOR J IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
               L_BULK_IDX := SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;
               L_BULK_ERR := ABS(SQL%BULK_EXCEPTIONS(J).ERROR_CODE);

               IF L_BULK_ERR = 1 THEN
                  APPEND_RETURN_MSG('第' || L_SCHEDULE_ROW_NO_MAP(L_BULK_IDX) ||
                                    '行.SOURCE_ID已存在，值=' ||
                                    L_SCHEDULE_TBL(L_BULK_IDX).SOURCE_ID || ';',
                                    X_RETURN_MESG);
               ELSE
                  APPEND_RETURN_MSG('第' || L_SCHEDULE_ROW_NO_MAP(L_BULK_IDX) ||
                                    '行写入失败，ORA-' || L_BULK_ERR ||
                                    '，SOURCE_ID=' ||
                                    L_SCHEDULE_TBL(L_BULK_IDX).SOURCE_ID || ';',
                                    X_RETURN_MESG);
               END IF;
            END LOOP;

            LOG_MSG('付款计划批量写入失败：' || X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := '接收成功，付款计划记录数=' || L_SCHEDULE_COUNT ||
                         '，首条来源ID=' || L_SCHEDULE_TBL(1).SOURCE_ID;

      LOG_MSG(L_API_NAME || ' 处理完成：' || X_RETURN_MESG, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         IF X_RETURN_MESG IS NULL THEN
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':业务校验失败';
         ELSE
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':' || X_RETURN_MESG;
         END IF;
         LOG_MSG('业务异常：' || X_RETURN_MESG, L_API_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' ||
                 SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
   END SAVE_PAYMENT_SCHEDULES_DOC;

   /*===============================================================
     Program Name:   PARSE_GL_INTERFACE
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   解析总账日记账 JSON 到接口表行记录
     Parameters  :
                  in     P_JSON_DATA       -- 请求 JSON 对象
                  in out X_GL_REC           -- 日记账记录

     Return      :   无
     Description :
                  字段按 CUX_HEC_GL_INTERFACE 表字段名读取；
                  INTERFACE_ID 强制使用序列生成，不接收外部传入；
                  日期格式兼容 YYYY/MM/DD 和 YYYY-MM-DD；
                  字符串字段统一去分行并按 CUX_HEC_GL_INTERFACE 列字节上限截断，彻底避免 ORA-06502 异常。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
     V1.1      2026-05-22   vinsion           新增 ATTRIBUTE_CATEGORY 和 ATTRIBUTE1-15 弹性域字段解析
     V1.2      2026-08-27   echizen_hua       字符串字段统一接入 NORMALIZE_VARCHAR2_FIELD 清洗与截断，金额字段改用 GET_NUMBER_VALUE
   ===============================================================*/
   PROCEDURE PARSE_GL_INTERFACE(P_JSON_DATA IN JSON,
                                X_GL_REC    IN OUT CUX_HEC_GL_INTERFACE%ROWTYPE) IS
      L_DATE_TEXT VARCHAR2(50);
   BEGIN
      LOG_MSG('开始解析总账日记账数据', 'PARSE_GL_INTERFACE');

      -- 1.1 使用序列生成接口表主键
      X_GL_REC.INTERFACE_ID := CUX.CUX_HEC_GL_INTERFACE_S.NEXTVAL;

      -- 1.2 解析基础业务字段并对字符串字段做安全截断
      X_GL_REC.OU_CODE                  := GET_NUMBER_VALUE(P_JSON_DATA, 'OU_CODE');
      X_GL_REC.CURRENCY_CODE            := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'CURRENCY_CODE'),
                                                                    G_GL_CURRENCY_CODE_MAX_BYTES,
                                                                    'CURRENCY_CODE',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.USER_JE_CATEGORY_NAME    := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'USER_JE_CATEGORY_NAME'),
                                                                    G_GL_JE_CAT_NAME_MAX_BYTES,
                                                                    'USER_JE_CATEGORY_NAME',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.USER_JE_SOURCE_NAME      := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'USER_JE_SOURCE_NAME'),
                                                                    G_GL_JE_SRC_NAME_MAX_BYTES,
                                                                    'USER_JE_SOURCE_NAME',
                                                                    'PARSE_GL_INTERFACE');

      -- 1.3 日期兼容 YYYY/MM/DD 和 YYYY-MM-DD 两种格式
      L_DATE_TEXT := JSON_EXT.GET_STRING(P_JSON_DATA, 'ACCOUNTING_DATE');
      IF L_DATE_TEXT IS NOT NULL THEN
         L_DATE_TEXT := REPLACE(L_DATE_TEXT, '/', '-');
         BEGIN
            X_GL_REC.ACCOUNTING_DATE := TO_DATE(L_DATE_TEXT, 'YYYY-MM-DD');
         EXCEPTION
            WHEN OTHERS THEN
               LOG_MSG('日期格式无法识别: KEY=ACCOUNTING_DATE, 原始值=' ||
                       JSON_EXT.GET_STRING(P_JSON_DATA, 'ACCOUNTING_DATE'), 'PARSE_GL_INTERFACE');
               RAISE_APPLICATION_ERROR(-20001,
                                       '字段【ACCOUNTING_DATE】日期格式错误，当前值=' ||
                                       JSON_EXT.GET_STRING(P_JSON_DATA, 'ACCOUNTING_DATE') ||
                                       '，支持 YYYY/MM/DD 或 YYYY-MM-DD');
         END;
      END IF;

      -- 1.4 会计期间与账户组合字符串清洗截断
      X_GL_REC.PERIOD_NAME              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'PERIOD_NAME'),
                                                                    G_GL_PERIOD_NAME_MAX_BYTES,
                                                                    'PERIOD_NAME',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.CONCATENATED_SEGMENTS    := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'CONCATENATED_SEGMENTS'),
                                                                    G_GL_CONCAT_SEGS_MAX_BYTES,
                                                                    'CONCATENATED_SEGMENTS',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.TRANSACTION_QUANTITY     := GET_NUMBER_VALUE(P_JSON_DATA, 'TRANSACTION_QUANTITY');

      -- 1.5 金额统一按 GET_NUMBER_VALUE 解析，兼容数字与文本形式
      X_GL_REC.ENTERED_DR               := GET_NUMBER_VALUE(P_JSON_DATA, 'ENTERED_DR');
      X_GL_REC.ENTERED_CR               := GET_NUMBER_VALUE(P_JSON_DATA, 'ENTERED_CR');

      -- 1.6 批次、分录名称及说明字段清洗截断
      X_GL_REC.REFERENCE1               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'REFERENCE1'),
                                                                    G_GL_REFERENCE1_MAX_BYTES,
                                                                    'REFERENCE1',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.REFERENCE2               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'REFERENCE2'),
                                                                    G_GL_REFERENCE2_MAX_BYTES,
                                                                    'REFERENCE2',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.REFERENCE4               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'REFERENCE4'),
                                                                    G_GL_REFERENCE4_MAX_BYTES,
                                                                    'REFERENCE4',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.REFERENCE10              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'REFERENCE10'),
                                                                    G_GL_REFERENCE10_MAX_BYTES,
                                                                    'REFERENCE10',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.USER_CURRENCY_CONVERSION := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'USER_CURRENCY_CONVERSION'),
                                                                    G_GL_USER_CURR_CONV_MAX_BYTES,
                                                                    'USER_CURRENCY_CONVERSION',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.CURRENCY_CONVERSION_RATE := GET_NUMBER_VALUE(P_JSON_DATA, 'CURRENCY_CONVERSION_RATE');

      -- 1.7 凭证行摘要说明去分行并按 240 字节上限截断，彻底根治 ORA-06502 错误
      X_GL_REC.DESCRIPTION              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'DESCRIPTION'),
                                                                    G_GL_DESCRIPTION_MAX_BYTES,
                                                                    'DESCRIPTION',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.SOURCE_CODE              := NVL(NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_CODE'),
                                                                        G_GL_SOURCE_CODE_MAX_BYTES,
                                                                        'SOURCE_CODE',
                                                                        'PARSE_GL_INTERFACE'),
                                               G_SOURCE);
      X_GL_REC.SOURCE_LINE_ID           := GET_NUMBER_VALUE(P_JSON_DATA, 'SOURCE_LINE_ID');
      X_GL_REC.SOURCE_REFERENCE         := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'SOURCE_REFERENCE'),
                                                                    G_GL_SOURCE_REF_MAX_BYTES,
                                                                    'SOURCE_REFERENCE',
                                                                    'PARSE_GL_INTERFACE');

      -- 1.8 ATTRIBUTE 弹性域字段解析与字节上限截断
      X_GL_REC.ATTRIBUTE_CATEGORY       := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE_CATEGORY'),
                                                                    G_GL_ATTR_CAT_MAX_BYTES,
                                                                    'ATTRIBUTE_CATEGORY',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE1               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE1'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE1',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE2               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE2'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE2',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE3               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE3'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE3',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE4               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE4'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE4',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE5               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE5'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE5',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE6               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE6'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE6',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE7               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE7'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE7',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE8               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE8'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE8',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE9               := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE9'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE9',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE10              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE10'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE10',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE11              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE11'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE11',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE12              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE12'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE12',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE13              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE13'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE13',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE14              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE14'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE14',
                                                                    'PARSE_GL_INTERFACE');
      X_GL_REC.ATTRIBUTE15              := NORMALIZE_VARCHAR2_FIELD(JSON_EXT.GET_STRING(P_JSON_DATA, 'ATTRIBUTE15'),
                                                                    G_GL_ATTRIBUTE_MAX_BYTES,
                                                                    'ATTRIBUTE15',
                                                                    'PARSE_GL_INTERFACE');

      -- 1.9 接口处理控制字段
      X_GL_REC.PROCESS_STATUS := G_NEW_STATUS;
      X_GL_REC.OBJECT_VERSION_NUMBER := 1;

      -- 1.10 审计字段
      X_GL_REC.CREATION_DATE     := SYSDATE;
      X_GL_REC.CREATED_BY        := GET_USER_ID;
      X_GL_REC.LAST_UPDATE_DATE  := SYSDATE;
      X_GL_REC.LAST_UPDATED_BY   := GET_USER_ID;
      X_GL_REC.LAST_UPDATE_LOGIN := GET_LOGIN_ID;

      LOG_MSG('日记账解析完成，INTERFACE_ID=' || X_GL_REC.INTERFACE_ID ||
              ', OU_CODE=' || X_GL_REC.OU_CODE ||
              ', ENTERED_DR=' || X_GL_REC.ENTERED_DR ||
              ', ENTERED_CR=' || X_GL_REC.ENTERED_CR, 'PARSE_GL_INTERFACE');
   END PARSE_GL_INTERFACE;

   /*===============================================================
     Program Name:   VALIDATE_GL_INTERFACE
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   校验总账日记账必填字段
     Parameters  :
                  in     P_GL_REC           -- 日记账记录
                  in     P_ROW_INDEX        -- 当前行序号
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  按 CUX_HEC_GL_INTERFACE 当前 NOT NULL 字段做最小必填校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
     V1.1      2026-06-11   echizen_hua       新增科目组合父值校验
   ===============================================================*/
   PROCEDURE VALIDATE_GL_INTERFACE(P_GL_REC        IN CUX_HEC_GL_INTERFACE%ROWTYPE,
                                   P_ROW_INDEX     IN NUMBER,
                                   X_RETURN_STATUS OUT VARCHAR2,
                                   X_RETURN_MESG   OUT VARCHAR2) IS
      L_PREFIX VARCHAR2(100);
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;
      L_PREFIX        := '第' || P_ROW_INDEX || '行';

      ADD_REQUIRED_MSG(P_GL_REC.OU_CODE, L_PREFIX || '.OU_CODE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_GL_REC.CURRENCY_CODE, L_PREFIX || '.CURRENCY_CODE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_GL_REC.USER_JE_CATEGORY_NAME, L_PREFIX || '.USER_JE_CATEGORY_NAME', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_GL_REC.USER_JE_SOURCE_NAME, L_PREFIX || '.USER_JE_SOURCE_NAME', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_GL_REC.ACCOUNTING_DATE, L_PREFIX || '.ACCOUNTING_DATE', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_GL_REC.PERIOD_NAME, L_PREFIX || '.PERIOD_NAME', X_RETURN_MESG);
      ADD_REQUIRED_MSG(P_GL_REC.CONCATENATED_SEGMENTS, L_PREFIX || '.CONCATENATED_SEGMENTS', X_RETURN_MESG);

      -- 1.1 校验科目组合各段不能使用父值，避免父级科目进入总账接口。
      VALIDATE_GL_PARENT_SEGMENTS(P_GL_REC      => P_GL_REC,
                                  P_PREFIX      => L_PREFIX,
                                  X_RETURN_MESG => X_RETURN_MESG);

      -- vinsion@2026-05-27 拆分：AMOUNT 校验改为 ENTERED_DR 和 ENTERED_CR，二者至少填一个
      IF P_GL_REC.ENTERED_DR IS NULL AND P_GL_REC.ENTERED_CR IS NULL THEN
         X_RETURN_MESG := X_RETURN_MESG || L_PREFIX || '.ENTERED_DR/ENTERED_CR: 借方金额和贷方金额至少填写一个; ';
      END IF;

      ADD_REQUIRED_MSG(P_GL_REC.SOURCE_CODE, L_PREFIX || '.SOURCE_CODE', X_RETURN_MESG);

      IF X_RETURN_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         LOG_MSG('日记账校验失败：' || X_RETURN_MESG, 'VALIDATE_GL_INTERFACE');
      END IF;
   END VALIDATE_GL_INTERFACE;

   /*===============================================================
     Program Name:   SAVE_GL_INTERFACE_DOC
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   解析并插入 HEC 总账日记账数据
     Parameters  :
                  in     P_REQUEST_DATA     -- JSON 请求报文
                  out    X_SOURCE_NUM       -- 来源单号
                  out    X_RETURN_STATUS    -- 返回状态
                  out    X_RETURN_MESG      -- 返回消息

     Return      :   无
     Description :
                  参考付款计划接收流程，支持 JSON 数组多行接收，
                  按 SOURCE_CODE + SOURCE_LINE_ID 做幂等校验。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
     V1.1      2026-05-22   vinsion           INSERT 增加 ATTRIBUTE_CATEGORY 和 ATTRIBUTE1-15 字段
   ===============================================================*/
   PROCEDURE SAVE_GL_INTERFACE_DOC(P_REQUEST_DATA  IN CLOB,
                                   X_SOURCE_NUM    OUT VARCHAR2,
                                   X_RETURN_STATUS OUT VARCHAR2,
                                   X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME       VARCHAR2(50) := 'SAVE_GL_INTERFACE_DOC';
      L_JSON_DATA      JSON;
      L_JSON_LIST      JSON_LIST;
      L_ROW_JSON       JSON;
      L_GL_REC         CUX_HEC_GL_INTERFACE%ROWTYPE;
      L_GL_TBL         T_GL_INTERFACE_TBL;
      L_GL_ROW_NO_MAP  T_INDEX_MAP;
      L_SEEN_SRC_MAP   T_VARCHAR_FLAG_MAP;
      L_RECORD_COUNT   NUMBER := 0;
      L_GL_COUNT       NUMBER := 0;
      L_EXISTS         NUMBER;
      L_ROW_MESG       VARCHAR2(4000);
      L_BATCH_MESG     VARCHAR2(4000);
      L_DUP_KEY        VARCHAR2(500);
      L_HAS_ROW_ERROR  BOOLEAN;
      L_BULK_IDX       PLS_INTEGER;
      L_BULK_ERR       PLS_INTEGER;
      E_BULK_ERRORS    EXCEPTION;
      PRAGMA EXCEPTION_INIT(E_BULK_ERRORS, -24381);
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
            LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      -- 1.1 解析 JSON 数组批量接收日记账记录，未传数组时兼容单对象格式
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'DATA');
      EXCEPTION
         WHEN OTHERS THEN
            L_JSON_LIST := NULL;
      END;

      IF L_JSON_LIST IS NULL THEN
         L_RECORD_COUNT := 1;
         LOG_MSG('未传 DATA 数组，按兼容单对象格式处理日记账记录', L_API_NAME);
      ELSE
         IF L_JSON_LIST.COUNT = 0 THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】不能为空，至少需要一条日记账记录;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;

         L_RECORD_COUNT := L_JSON_LIST.COUNT;
         LOG_MSG('DATA 数组解析完成，日记账记录数=' || L_RECORD_COUNT, L_API_NAME);
      END IF;

      FOR I IN 1 .. L_RECORD_COUNT LOOP
         L_GL_REC      := NULL;
         L_ROW_MESG    := NULL;
         L_HAS_ROW_ERROR := FALSE;

         -- 2.1 捕获行级解析异常
         BEGIN
            IF L_JSON_LIST IS NULL THEN
               L_ROW_JSON := L_JSON_DATA;
            ELSE
               L_ROW_JSON := JSON(L_JSON_LIST.GET(I));
            END IF;

            PARSE_GL_INTERFACE(P_JSON_DATA => L_ROW_JSON,
                               X_GL_REC    => L_GL_REC);
         EXCEPTION
            WHEN OTHERS THEN
               L_HAS_ROW_ERROR := TRUE;
               X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
               L_ROW_MESG      := '第' || I || '行解析失败:' ||
                                  REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM),
                                                 '^ORA-[0-9]+: ',
                                                 '');
               APPEND_RETURN_MSG(L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('日记账第' || I || '行解析失败：' || SQLERRM, L_API_NAME);
         END;

         IF NOT L_HAS_ROW_ERROR THEN
            VALIDATE_GL_INTERFACE(P_GL_REC        => L_GL_REC,
                                  P_ROW_INDEX     => I,
                                  X_RETURN_STATUS => X_RETURN_STATUS,
                                  X_RETURN_MESG   => L_ROW_MESG);

            IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
               APPEND_RETURN_MSG('第' || I || '行:' || L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('日记账第' || I || '行校验失败：' || L_ROW_MESG, L_API_NAME);
            ELSE
               L_DUP_KEY := NVL(L_GL_REC.SOURCE_CODE, '#NULL#') || '|' ||
                            NVL(TO_CHAR(L_GL_REC.SOURCE_LINE_ID), '#NULL#');
               IF L_SEEN_SRC_MAP.EXISTS(L_DUP_KEY) THEN
                  APPEND_RETURN_MSG('第' || I || '行.SOURCE_CODE+SOURCE_LINE_ID重复，值=' ||
                                    L_DUP_KEY || ';',
                                    L_BATCH_MESG);
                  LOG_MSG('日记账第' || I || '行报文内 SOURCE_CODE+SOURCE_LINE_ID 重复：' ||
                          L_DUP_KEY, L_API_NAME);
               ELSE
                  L_SEEN_SRC_MAP(L_DUP_KEY) := 'Y';

                  -- 2.2 幂等校验：数据库已存在则跳过
                  IF L_GL_REC.SOURCE_LINE_ID IS NOT NULL THEN
                     SELECT COUNT(1)
                       INTO L_EXISTS
                       FROM DUAL
                      WHERE EXISTS (SELECT 1
                                      FROM CUX_HEC_GL_INTERFACE
                                     WHERE SOURCE_CODE = L_GL_REC.SOURCE_CODE
                                       AND SOURCE_LINE_ID = L_GL_REC.SOURCE_LINE_ID);

                     IF L_EXISTS > 0 THEN
                        APPEND_RETURN_MSG('第' || I || '行日记账来源ID已存在，SOURCE_CODE=' ||
                                          L_GL_REC.SOURCE_CODE || '，SOURCE_LINE_ID=' ||
                                          L_GL_REC.SOURCE_LINE_ID || '，不允许重复接收;',
                                          L_BATCH_MESG);
                        LOG_MSG('日记账第' || I || '行来源ID已存在：' ||
                                L_GL_REC.SOURCE_CODE || '|' || L_GL_REC.SOURCE_LINE_ID, L_API_NAME);
                     ELSE
                        L_GL_COUNT := L_GL_COUNT + 1;
                        L_GL_TBL(L_GL_COUNT) := L_GL_REC;
                        L_GL_ROW_NO_MAP(L_GL_COUNT) := I;

                        IF X_SOURCE_NUM IS NULL THEN
                           X_SOURCE_NUM := NVL(L_GL_REC.REFERENCE1, L_GL_REC.INTERFACE_ID);
                        END IF;
                     END IF;
                  ELSE
                     L_GL_COUNT := L_GL_COUNT + 1;
                     L_GL_TBL(L_GL_COUNT) := L_GL_REC;
                     L_GL_ROW_NO_MAP(L_GL_COUNT) := I;

                     IF X_SOURCE_NUM IS NULL THEN
                        X_SOURCE_NUM := NVL(L_GL_REC.REFERENCE1, L_GL_REC.INTERFACE_ID);
                     END IF;
                  END IF;
               END IF;
            END IF;
         END IF;
      END LOOP;

      IF L_BATCH_MESG IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := L_BATCH_MESG;
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_GL_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '未解析到有效的日记账记录;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      IF L_GL_COUNT > 1 THEN
         X_SOURCE_NUM := NVL(X_SOURCE_NUM, '日记账批量') || '等' || L_GL_COUNT || '条';
      END IF;

      -- 3.1 使用 FORALL 批量写入日记账记录
      LOG_MSG('开始批量写入日记账记录，记录数=' || L_GL_COUNT, L_API_NAME);
      BEGIN
         FORALL I IN 1 .. L_GL_COUNT SAVE EXCEPTIONS
            INSERT INTO CUX_HEC_GL_INTERFACE
               (INTERFACE_ID,
                OU_CODE,
                CURRENCY_CODE,
                USER_JE_CATEGORY_NAME,
                USER_JE_SOURCE_NAME,
                ACCOUNTING_DATE,
                PERIOD_NAME,
                CONCATENATED_SEGMENTS,
                TRANSACTION_QUANTITY,
                -- vinsion@2026-05-27 拆分：AMOUNT 改为 ENTERED_DR + ENTERED_CR
                ENTERED_DR,
                ENTERED_CR,
                REFERENCE1,
                REFERENCE2,
                REFERENCE4,
                REFERENCE10,
                USER_CURRENCY_CONVERSION,
                CURRENCY_CONVERSION_RATE,
                DESCRIPTION,
                SOURCE_CODE,
                SOURCE_LINE_ID,
                SOURCE_REFERENCE,
                PROCESS_STATUS,
                PROCESS_MESSAGE,
                PROCESS_DATE,
                PROCESS_GROUP_ID,
                OBJECT_VERSION_NUMBER,
                CREATION_DATE,
                CREATED_BY,
                LAST_UPDATE_DATE,
                LAST_UPDATED_BY,
                LAST_UPDATE_LOGIN,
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
                ATTRIBUTE15)
            VALUES
               (L_GL_TBL(I).INTERFACE_ID,
                L_GL_TBL(I).OU_CODE,
                L_GL_TBL(I).CURRENCY_CODE,
                L_GL_TBL(I).USER_JE_CATEGORY_NAME,
                L_GL_TBL(I).USER_JE_SOURCE_NAME,
                L_GL_TBL(I).ACCOUNTING_DATE,
                L_GL_TBL(I).PERIOD_NAME,
                L_GL_TBL(I).CONCATENATED_SEGMENTS,
                L_GL_TBL(I).TRANSACTION_QUANTITY,
                -- vinsion@2026-05-27 拆分：AMOUNT 改为 ENTERED_DR + ENTERED_CR
                L_GL_TBL(I).ENTERED_DR,
                L_GL_TBL(I).ENTERED_CR,
                L_GL_TBL(I).REFERENCE1,
                L_GL_TBL(I).REFERENCE2,
                L_GL_TBL(I).REFERENCE4,
                L_GL_TBL(I).REFERENCE10,
                L_GL_TBL(I).USER_CURRENCY_CONVERSION,
                L_GL_TBL(I).CURRENCY_CONVERSION_RATE,
                L_GL_TBL(I).DESCRIPTION,
                L_GL_TBL(I).SOURCE_CODE,
                L_GL_TBL(I).SOURCE_LINE_ID,
                L_GL_TBL(I).SOURCE_REFERENCE,
                L_GL_TBL(I).PROCESS_STATUS,
                L_GL_TBL(I).PROCESS_MESSAGE,
                L_GL_TBL(I).PROCESS_DATE,
                L_GL_TBL(I).PROCESS_GROUP_ID,
                L_GL_TBL(I).OBJECT_VERSION_NUMBER,
                L_GL_TBL(I).CREATION_DATE,
                L_GL_TBL(I).CREATED_BY,
                L_GL_TBL(I).LAST_UPDATE_DATE,
                L_GL_TBL(I).LAST_UPDATED_BY,
                L_GL_TBL(I).LAST_UPDATE_LOGIN,
                L_GL_TBL(I).REQUEST_ID,
                L_GL_TBL(I).ATTRIBUTE_CATEGORY,
                L_GL_TBL(I).ATTRIBUTE1,
                L_GL_TBL(I).ATTRIBUTE2,
                L_GL_TBL(I).ATTRIBUTE3,
                L_GL_TBL(I).ATTRIBUTE4,
                L_GL_TBL(I).ATTRIBUTE5,
                L_GL_TBL(I).ATTRIBUTE6,
                L_GL_TBL(I).ATTRIBUTE7,
                L_GL_TBL(I).ATTRIBUTE8,
                L_GL_TBL(I).ATTRIBUTE9,
                L_GL_TBL(I).ATTRIBUTE10,
                L_GL_TBL(I).ATTRIBUTE11,
                L_GL_TBL(I).ATTRIBUTE12,
                L_GL_TBL(I).ATTRIBUTE13,
                L_GL_TBL(I).ATTRIBUTE14,
                L_GL_TBL(I).ATTRIBUTE15);
      EXCEPTION
         WHEN E_BULK_ERRORS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := NULL;

            FOR J IN 1 .. SQL%BULK_EXCEPTIONS.COUNT LOOP
               L_BULK_IDX := SQL%BULK_EXCEPTIONS(J).ERROR_INDEX;
               L_BULK_ERR := ABS(SQL%BULK_EXCEPTIONS(J).ERROR_CODE);

               IF L_BULK_ERR = 1 THEN
                  APPEND_RETURN_MSG('第' || L_GL_ROW_NO_MAP(L_BULK_IDX) ||
                                    '行.SOURCE_CODE+SOURCE_LINE_ID已存在;',
                                    X_RETURN_MESG);
               ELSE
                  APPEND_RETURN_MSG('第' || L_GL_ROW_NO_MAP(L_BULK_IDX) ||
                                    '行写入失败，ORA-' || L_BULK_ERR ||
                                    '，INTERFACE_ID=' ||
                                    TO_CHAR(L_GL_TBL(L_BULK_IDX).INTERFACE_ID) || ';',
                                    X_RETURN_MESG);
               END IF;
            END LOOP;

            LOG_MSG('日记账批量写入失败：' || X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := '接收成功，日记账记录数=' || L_GL_COUNT ||
                         '，首条INTERFACE_ID=' || L_GL_TBL(1).INTERFACE_ID;

      LOG_MSG(L_API_NAME || ' 处理完成：' || X_RETURN_MESG, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         IF X_RETURN_MESG IS NULL THEN
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':业务校验失败';
         ELSE
            X_RETURN_MESG := G_PKG_NAME || '.' || L_API_NAME || ':' || X_RETURN_MESG;
         END IF;
         LOG_MSG('业务异常：' || X_RETURN_MESG, L_API_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME || '-SQLERRM:' ||
                 SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
   END SAVE_GL_INTERFACE_DOC;

   /*===============================================================
     Program Name:   RECEIVE_GL_INTERFACE
     Author      :   vinsion
     Created     :   2026-05-22
     Purpose     :   HEC 总账日记账接口数据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 日记账 JSON 数组请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收总账日记账数据，写入 CUX_HEC_GL_INTERFACE；
                  支持 DATA 数组多行接收，并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-22   vinsion           Creation
     V1.1      2026-05-22   vinsion           新增 ATTRIBUTE_CATEGORY 和 ATTRIBUTE1-15 弹性域字段
   ===============================================================*/
   FUNCTION RECEIVE_GL_INTERFACE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_GL_INTERFACE';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      L_SOURCE_NUM          VARCHAR2(200);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      -- vinsion@2026-05-22 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_GL_INTERFACE_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                               X_SOURCE_NUM    => L_SOURCE_NUM,
                               X_RETURN_STATUS => L_RETURN_STATUS,
                               X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME ||
                 '-SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_GL_INTERFACE;

   /*===============================================================
     Program Name:   RECEIVE_REIMB_INVOICE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   HEC 应付发票单据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 应付发票 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收应付发票头行单据，不再通过 DOC_TYPE 统一分流。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RECEIVE_REIMB_INVOICE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_REIMB_INVOICE';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      L_SOURCE_NUM          VARCHAR2(50);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      -- vinsion@2026-05-21 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_REIMB_INVOICE_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                                X_SOURCE_NUM    => L_SOURCE_NUM,
                                X_RETURN_STATUS => L_RETURN_STATUS,
                                X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 应付发票接口一次只接收一张单，将发票编号写入日志来源引用，便于按单号追踪接口日志。
      L_CUX_ERP_2_HEC_LOG.SOURCE_REFERENCE := L_SOURCE_NUM;

      -- 1.3 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME ||
                 '-SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_REIMB_INVOICE;

   /*===============================================================
     Program Name:   RECEIVE_PREPAY_INVOICE
     Author      :   echizen_hua
     Created     :   2026-04-28
     Purpose     :   HEC 预付款发票单据接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 预付款发票 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收预付款发票头行单据，不再通过 DOC_TYPE 统一分流。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-28   echizen_hua       Creation
   ===============================================================*/
   FUNCTION RECEIVE_PREPAY_INVOICE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_PREPAY_INVOICE';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      L_SOURCE_NUM          VARCHAR2(50);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      -- vinsion@2026-05-21 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_PREPAY_INVOICE_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                                 X_SOURCE_NUM    => L_SOURCE_NUM,
                                 X_RETURN_STATUS => L_RETURN_STATUS,
                                 X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 预付款接口一次只接收一张单，将预付款编号写入日志来源引用，便于按单号追踪接口日志。
      L_CUX_ERP_2_HEC_LOG.SOURCE_REFERENCE := L_SOURCE_NUM;

      -- 1.3 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME ||
                 '-SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_PREPAY_INVOICE;

   /*===============================================================
     Program Name:   RECEIVE_PREPAY_NUM_APPLY
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   HEC 发票核销信息接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 发票核销信息 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收发票核销信息，不再通过 DOC_TYPE 统一分流；
                  支持 DATA 数组多行接收，并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-06   echizen_hua       Support DATA array batch receive
   ===============================================================*/
   FUNCTION RECEIVE_PREPAY_NUM_APPLY(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_PREPAY_NUM_APPLY';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      L_SOURCE_NUM          VARCHAR2(200);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      -- vinsion@2026-05-21 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_PREPAY_NUM_APPLY_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                                   X_SOURCE_NUM    => L_SOURCE_NUM,
                                   X_RETURN_STATUS => L_RETURN_STATUS,
                                   X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME ||
                 '-SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_PREPAY_NUM_APPLY;

   /*===============================================================
     Program Name:   RECEIVE_PAYMENT_SCHEDULES
     Author      :   echizen_hua
     Created     :   2026-05-01
     Purpose     :   HEC 付款计划信息接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 付款计划信息 JSON 请求报文

     Return      :   CUX_REQUEST_RES_TBL   -- 返回处理状态和处理说明
     Description :
                  独立接收付款计划信息，不再通过 DOC_TYPE 统一分流；
                  支持 DATA 数组多行接收，并兼容原单对象格式。

     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-05-01   echizen_hua       Creation
     V1.1      2026-05-06   echizen_hua       Support DATA array batch receive
     V1.2      2026-05-21   vinsion           支持 CURRENT_PAY_AMOUNT 参数存表
   ===============================================================*/
   FUNCTION RECEIVE_PAYMENT_SCHEDULES(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_PAYMENT_SCHEDULES';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      -- 2026-05-02 echizen_hua: 付款计划 EXPENSE_DOC_NUM 为 NVARCHAR2(200)，放大日志来源单号变量避免长单号触发 ORA-06502。
      L_SOURCE_NUM          VARCHAR2(200);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      -- vinsion@2026-05-21 新增：接口级结构化日志记录变量
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_PAYMENT_SCHEDULES_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                                    X_SOURCE_NUM    => L_SOURCE_NUM,
                                    X_RETURN_STATUS => L_RETURN_STATUS,
                                    X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME ||
                 '-SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_PAYMENT_SCHEDULES;

   /*===============================================================
     Program Name:   PARSE_CANCEL_INVOICE_ROW
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   解析单行取消发票 JSON 数据
     Parameters  :
                  in     P_JSON_DATA       -- 单行 JSON 对象
                  out    X_REC             -- 解析后取消发票记录
     Return      :   无
     Description :
                  从单行 JSON 中提取公司编码、发票号、工号和取消日期，
                  支持字段大小写容错及 emploee_number/employee_number 别名兼容。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
   ===============================================================*/
   PROCEDURE PARSE_CANCEL_INVOICE_ROW(P_JSON_DATA IN JSON,
                                      X_REC       OUT T_CANCEL_INVOICE_REC) IS
      L_EMP_NUM     VARCHAR2(100);
      L_CANCEL_DATE DATE;
   BEGIN
      -- 1.1 解析公司编码，兼容大写与小写字段名
      X_REC.COMPANY_CODE := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'COMPANY_CODE'),
                                JSON_EXT.GET_STRING(P_JSON_DATA, 'company_code'));
      -- 1.2 清洗公司编码空白字符
      X_REC.COMPANY_CODE := TRIM(X_REC.COMPANY_CODE);

      -- 2.1 解析发票号，兼容大写与小写字段名
      X_REC.INVOICE_NUMBER := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'INVOICE_NUMBER'),
                                  JSON_EXT.GET_STRING(P_JSON_DATA, 'invoice_number'));
      -- 2.2 清洗发票号空白字符
      X_REC.INVOICE_NUMBER := TRIM(X_REC.INVOICE_NUMBER);

      -- 3.1 解析员工工号，兼容 employee_number 与 emploee_number 拼写及大小写
      L_EMP_NUM := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'EMPLOYEE_NUMBER'),
                       JSON_EXT.GET_STRING(P_JSON_DATA, 'employee_number'));
      IF L_EMP_NUM IS NULL THEN
         L_EMP_NUM := NVL(JSON_EXT.GET_STRING(P_JSON_DATA, 'EMPLOEE_NUMBER'),
                          JSON_EXT.GET_STRING(P_JSON_DATA, 'emploee_number'));
      END IF;
      -- 3.2 清洗员工工号空白字符
      X_REC.EMPLOYEE_NUMBER := TRIM(L_EMP_NUM);

      -- 4.1 解析取消日期，兼容大写与小写字段名
      L_CANCEL_DATE := GET_DATE_VALUE(P_JSON_DATA, 'CANCEL_DATE');
      IF L_CANCEL_DATE IS NULL THEN
         L_CANCEL_DATE := GET_DATE_VALUE(P_JSON_DATA, 'cancel_date');
      END IF;
      -- 4.2 截断时间保留日期部分
      X_REC.CANCEL_DATE := TRUNC(L_CANCEL_DATE);
   END PARSE_CANCEL_INVOICE_ROW;

   /*===============================================================
     Program Name:   LOG_CANCEL_INVOICE_INTERFACE
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   持久化记录费控发票取消请求明细与处理结果到接口表
     Parameters  :
                  in   P_REC             -- 单张发票请求信息
                  in   P_ORG_ID          -- EBS 业务实体 ID
                  in   P_INVOICE_ID      -- EBS AP 发票 ID
                  in   P_USER_ID         -- EBS 用户 ID
                  in   P_STATUS          -- 处理状态 (S/E)
                  in   P_MESG            -- 处理消息 / 失败原因
                  in   P_REQUEST_DATA    -- 原始请求数据
     Return      :   无
     Description :
                  采用独立自治事务将发票取消请求参数及实时处理状态
                  持久化插入 APPS.CUX_CANCEL_INVOICE_INTERFACE 表，
                  不受业务层事务回滚影响，确保全量调用 100% 可追溯。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
   ===============================================================*/
   PROCEDURE LOG_CANCEL_INVOICE_INTERFACE(P_REC          IN T_CANCEL_INVOICE_REC,
                                          P_ORG_ID       IN NUMBER,
                                          P_INVOICE_ID   IN NUMBER,
                                          P_USER_ID      IN NUMBER,
                                          P_STATUS       IN VARCHAR2,
                                          P_MESG         IN VARCHAR2,
                                          P_REQUEST_DATA IN VARCHAR2 DEFAULT NULL) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
      INSERT INTO CUX_CANCEL_INVOICE_INTERFACE
      (
         INTERFACE_ID,
         COMPANY_CODE,
         ORG_ID,
         INVOICE_NUMBER,
         INVOICE_ID,
         EMPLOYEE_NUMBER,
         ERP_USER_ID,
         CANCEL_DATE,
         INT_STATUS,
         INT_MES,
         SOURCE,
         REQUEST_DATA,
         OBJECT_VERSION_NUMBER,
         CREATION_DATE,
         CREATED_BY,
         LAST_UPDATE_DATE,
         LAST_UPDATED_BY,
         LAST_UPDATE_LOGIN
      )
      VALUES
      (
         CUX_CANCEL_INVOICE_INTERFACE_S.NEXTVAL,
         P_REC.COMPANY_CODE,
         P_ORG_ID,
         P_REC.INVOICE_NUMBER,
         P_INVOICE_ID,
         P_REC.EMPLOYEE_NUMBER,
         P_USER_ID,
         P_REC.CANCEL_DATE,
         P_STATUS,
         SUBSTRB(P_MESG, 1, 4000),
         'HEC',
         P_REQUEST_DATA,
         1,
         SYSDATE,
         NVL(P_USER_ID, NVL(FND_GLOBAL.USER_ID, -1)),
         SYSDATE,
         NVL(P_USER_ID, NVL(FND_GLOBAL.USER_ID, -1)),
         FND_GLOBAL.LOGIN_ID
      );
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         ROLLBACK;
         LOG_MSG('写入发票取消接口表异常：' || SQLERRM, 'LOG_CANCEL_INVOICE_INTERFACE');
   END LOG_CANCEL_INVOICE_INTERFACE;

   /*===============================================================
     Program Name:   VALIDATE_AND_CANCEL_SINGLE_INVOICE
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   校验并执行单张发票实时取消
     Parameters  :
                  in     P_REC             -- 单张发票请求信息
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息
     Return      :   无
     Description :
                  校验公司编码、工号、发票状态、付款状态、预付款核销及会计期间，
                  初始化 EBS AP 职责上下文，行级锁定发票并调用标准
                  AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE 取消发票，并
                  持久化记录结果到接口表。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
     V1.1      2026-09-01   liguanghua        增加 CUX_CANCEL_INVOICE_INTERFACE 接口表持久化记录
   ===============================================================*/
   PROCEDURE VALIDATE_AND_CANCEL_SINGLE_INVOICE(P_REC           IN T_CANCEL_INVOICE_REC,
                                                X_RETURN_STATUS OUT VARCHAR2,
                                                X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME                   VARCHAR2(50) := 'VALIDATE_AND_CANCEL_SINGLE_INVOICE';
      L_ORG_COUNT                  PLS_INTEGER := 0;
      L_ORG_ID                     HR_OPERATING_UNITS.ORGANIZATION_ID%TYPE;
      L_USER_ID                    NUMBER;
      L_USER_ERR_MSG               VARCHAR2(4000);
      L_INIT_STATUS                VARCHAR2(30);
      L_INIT_MSG                   VARCHAR2(4000);
      L_INVOICE_ID                 AP_INVOICES_ALL.INVOICE_ID%TYPE;
      L_INVOICE_NUM                AP_INVOICES_ALL.INVOICE_NUM%TYPE;
      L_SOB_ID                     AP_INVOICES_ALL.SET_OF_BOOKS_ID%TYPE;
      L_CANCELLED_DATE             AP_INVOICES_ALL.CANCELLED_DATE%TYPE;
      L_AMOUNT_PAID                NUMBER;
      L_PAY_STATUS_FLAG            AP_INVOICES_ALL.PAYMENT_STATUS_FLAG%TYPE;
      L_PREPAY_APPLY_COUNT         PLS_INTEGER := 0;
      L_PAID_COUNT                 PLS_INTEGER := 0;
      L_PERIOD_OPEN_COUNT          PLS_INTEGER := 0;
      L_LOCKED_ID                  NUMBER;
      -- 标准 API 返回变量
      L_CANCEL_RESULT              BOOLEAN;
      L_MESSAGE_NAME               VARCHAR2(240);
      L_INVOICE_AMOUNT             NUMBER;
      L_BASE_AMOUNT                NUMBER;
      L_TEMP_CANCELLED_AMOUNT      NUMBER;
      L_CANCELLED_BY               NUMBER;
      L_CANCELLED_AMOUNT           NUMBER;
      L_LAST_UPDATE_DATE           DATE;
      L_ORIGINAL_PREPAYMENT_AMOUNT NUMBER;
      L_PAY_CURR_INVOICE_AMOUNT    NUMBER;
      L_TOKEN                      VARCHAR2(240);
      L_ERR_DETAIL                 VARCHAR2(4000);
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;

      -- 1.1 基础字段必填校验：公司编码
      IF P_REC.COMPANY_CODE IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '公司编码【COMPANY_CODE】不能为空;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 1.2 基础字段必填校验：发票号
      IF P_REC.INVOICE_NUMBER IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票号【INVOICE_NUMBER】不能为空;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 1.3 基础字段必填校验：取消日期
      IF P_REC.CANCEL_DATE IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '取消日期【CANCEL_DATE】不能为空;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 1.4 基础字段必填校验：员工工号
      IF P_REC.EMPLOYEE_NUMBER IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '员工工号【EMPLOYEE_NUMBER】不能为空;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 2.1 根据公司编码获取有效业务实体 ORG_ID
      SELECT COUNT(DISTINCT HOU.ORGANIZATION_ID),
             MAX(HOU.ORGANIZATION_ID)
        INTO L_ORG_COUNT,
             L_ORG_ID
        FROM HR_OPERATING_UNITS HOU
       WHERE HOU.SHORT_CODE = P_REC.COMPANY_CODE
         AND TRUNC(SYSDATE) BETWEEN NVL(TRUNC(HOU.DATE_FROM), TRUNC(SYSDATE))
                                AND NVL(TRUNC(HOU.DATE_TO), TRUNC(SYSDATE));

      -- 2.2 业务实体存在性校验
      IF L_ORG_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '公司编码【' || P_REC.COMPANY_CODE || '】不存在或已失效;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      ELSIF L_ORG_COUNT > 1 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '公司编码【' || P_REC.COMPANY_CODE || '】匹配到多个有效业务实体(OU);';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 3.1 解析员工工号对应当前有效 EBS USER_ID
      L_USER_ID := CUX_PROCESS_DOC_HEC_UTIL_PKG.GET_USER_ID(
                      P_USER_CODE => P_REC.EMPLOYEE_NUMBER,
                      X_ERROR_MSG => L_USER_ERR_MSG);

      -- 3.2 未匹配到有效用户时直接报错拦截，禁止使用系统用户兜底
      IF L_USER_ID IS NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '员工工号【' || P_REC.EMPLOYEE_NUMBER || '】无法匹配当前有效 EBS 用户：' ||
                            NVL(L_USER_ERR_MSG, '未找到对应人员或当前有效 FND_USER') || ';';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 3.3 预置当前用户上下文并初始化 AP 职责
      FND_GLOBAL.APPS_INITIALIZE(USER_ID      => L_USER_ID,
                                 RESP_ID      => -1,
                                 RESP_APPL_ID => 200);

      CUX_PROCESS_DOC_HEC_UTIL_PKG.INIT_AP_RESP_CONTEXT(
         P_ORG_ID        => L_ORG_ID,
         X_RETURN_STATUS => L_INIT_STATUS,
         X_MSG_DATA      => L_INIT_MSG);

      -- 3.4 检查 AP 职责初始化结果
      IF L_INIT_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '初始化 AP 职责上下文失败：' || L_INIT_MSG || ';';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 3.5 显式设置 SQLAP 单 OU 策略上下文
      MO_GLOBAL.INIT('SQLAP');
      MO_GLOBAL.SET_POLICY_CONTEXT('S', L_ORG_ID);

      -- 4.1 查询 AP 发票头信息
      BEGIN
         SELECT AI.INVOICE_ID,
                AI.INVOICE_NUM,
                AI.SET_OF_BOOKS_ID,
                AI.CANCELLED_DATE,
                NVL(AI.AMOUNT_PAID, 0),
                AI.PAYMENT_STATUS_FLAG
           INTO L_INVOICE_ID,
                L_INVOICE_NUM,
                L_SOB_ID,
                L_CANCELLED_DATE,
                L_AMOUNT_PAID,
                L_PAY_STATUS_FLAG
           FROM AP_INVOICES_ALL AI
          WHERE AI.ORG_ID = L_ORG_ID
            AND AI.INVOICE_NUM = P_REC.INVOICE_NUMBER;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '发票【' || P_REC.INVOICE_NUMBER || '】在公司【' || P_REC.COMPANY_CODE || '】下不存在;';
            LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
            RETURN;
         WHEN TOO_MANY_ROWS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '发票【' || P_REC.INVOICE_NUMBER || '】在公司【' || P_REC.COMPANY_CODE || '】下匹配到多张发票;';
            LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
            RETURN;
      END;

      -- 5.1 幂等校验：检查发票是否已被取消
      IF L_CANCELLED_DATE IS NOT NULL THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】已处于取消状态，无需重复取消;';
         LOG_MSG(X_RETURN_MESG, L_API_NAME);
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'S', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 5.2 状态校验：检查发票付款状态
      IF L_AMOUNT_PAID <> 0 OR L_PAY_STATUS_FLAG IN ('Y', 'P') THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】已付款(已付金额=' || L_AMOUNT_PAID || ')，禁止直接取消，请先作废付款;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 5.3 深度付款校验：检查 AP_INVOICE_PAYMENTS_ALL 表中是否存在付款记录
      SELECT COUNT(*)
        INTO L_PAID_COUNT
        FROM AP_INVOICE_PAYMENTS_ALL AIP
       WHERE AIP.INVOICE_ID = L_INVOICE_ID
         AND NVL(AIP.REVERSAL_FLAG, 'N') <> 'Y';

      IF L_PAID_COUNT > 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】存在未冲销的付款记录，禁止直接取消;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 5.4 状态校验：检查发票是否存在未解除的预付款核销行
      SELECT COUNT(*)
        INTO L_PREPAY_APPLY_COUNT
        FROM AP_INVOICE_LINES_ALL AIL
       WHERE AIL.INVOICE_ID = L_INVOICE_ID
         AND AIL.LINE_TYPE_LOOKUP_CODE = 'PREPAY'
         AND NVL(AIL.AMOUNT, 0) <> 0
         AND NVL(AIL.CANCELLED_FLAG, 'N') <> 'Y';

      IF L_PREPAY_APPLY_COUNT > 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】存在预付款核销记录，禁止直接取消，请先在费控取消预付款核销;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 5.5 会计期间状态校验：检查取消日期所属期间是否处于 OPEN 状态
      SELECT COUNT(*)
        INTO L_PERIOD_OPEN_COUNT
        FROM GL_PERIOD_STATUSES GPS
       WHERE GPS.APPLICATION_ID = 200
         AND GPS.SET_OF_BOOKS_ID = L_SOB_ID
         AND GPS.CLOSING_STATUS IN ('O', 'F')
         AND TRUNC(P_REC.CANCEL_DATE) BETWEEN GPS.START_DATE AND GPS.END_DATE
         AND GPS.ADJUSTMENT_PERIOD_FLAG = 'N';

      IF L_PERIOD_OPEN_COUNT = 0 THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '取消日期【' || TO_CHAR(P_REC.CANCEL_DATE, 'YYYY-MM-DD') || '】所属会计期间在 AP 账套中未打开或已关闭，无法执行取消;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
         RETURN;
      END IF;

      -- 5.6 获取发票排他行锁，防止并发冲突
      BEGIN
         SELECT AI.INVOICE_ID
           INTO L_LOCKED_ID
           FROM AP_INVOICES_ALL AI
          WHERE AI.INVOICE_ID = L_INVOICE_ID
            FOR UPDATE NOWAIT;
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】正被其他会话处理中，无法获取行锁，请稍后重试;';
            LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
            RETURN;
      END;

      -- 6.1 记录调用标准取消 API 前的日志
      LOG_MSG('开始调用 AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE 取消发票，INVOICE_ID=' ||
              L_INVOICE_ID || '，INVOICE_NUM=' || L_INVOICE_NUM || '，CANCEL_DATE=' ||
              TO_CHAR(P_REC.CANCEL_DATE, 'YYYY-MM-DD') || '，USER_ID=' || L_USER_ID,
              L_API_NAME);

      -- 6.2 调用 Oracle EBS 标准发票取消 API
      L_CANCEL_RESULT := AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE(
                            P_INVOICE_ID                 => L_INVOICE_ID,
                            P_LAST_UPDATED_BY            => L_USER_ID,
                            P_LAST_UPDATE_LOGIN          => NVL(FND_GLOBAL.LOGIN_ID, -1),
                            P_ACCOUNTING_DATE            => P_REC.CANCEL_DATE,
                            P_MESSAGE_NAME               => L_MESSAGE_NAME,
                            P_INVOICE_AMOUNT             => L_INVOICE_AMOUNT,
                            P_BASE_AMOUNT                => L_BASE_AMOUNT,
                            P_TEMP_CANCELLED_AMOUNT      => L_TEMP_CANCELLED_AMOUNT,
                            P_CANCELLED_BY               => L_CANCELLED_BY,
                            P_CANCELLED_AMOUNT           => L_CANCELLED_AMOUNT,
                            P_CANCELLED_DATE             => L_CANCELLED_DATE,
                            P_LAST_UPDATE_DATE           => L_LAST_UPDATE_DATE,
                            P_ORIGINAL_PREPAYMENT_AMOUNT => L_ORIGINAL_PREPAYMENT_AMOUNT,
                            P_PAY_CURR_INVOICE_AMOUNT    => L_PAY_CURR_INVOICE_AMOUNT,
                            P_TOKEN                      => L_TOKEN,
                            P_CALLING_SEQUENCE           => G_PKG_NAME || '.' || L_API_NAME);

      -- 6.3 检查标准取消 API 返回结果
      IF L_CANCEL_RESULT THEN
         -- 7.1 取消成功：同步更新应付发票头中间表状态为 CANCELLED，防止后续并发重跑重新生成发票
         UPDATE EMSTOERP.CUX_REIMB_INVOICE_H CRH
            SET CRH.INT_STATUS       = 'CANCELLED',
                CRH.INT_MES          = '发票已实时取消',
                CRH.LAST_UPDATE_DATE = SYSDATE
          WHERE CRH.ORG_ID = TO_CHAR(P_REC.COMPANY_CODE)
            AND (CRH.INVOICE_NUM = L_INVOICE_NUM OR CRH.EMS_INVOICE_NUM = L_INVOICE_NUM);

         -- 7.2 取消成功：同步更新预付款发票头中间表状态为 CANCELLED，防止后续并发重跑重新生成发票
         UPDATE EMSTOERP.CUX_CHECKS_REQUEST_H CCH
            SET CCH.INT_STATUS       = 'CANCELLED',
                CCH.INT_MES          = '发票已实时取消',
                CCH.LAST_UPDATE_DATE = SYSDATE
          WHERE CCH.ORG_ID = TO_CHAR(P_REC.COMPANY_CODE)
            AND (CCH.INVOICE_NUM = L_INVOICE_NUM
                 OR CCH.EMS_CHECK_NUM = L_INVOICE_NUM
                 OR CCH.CHECK_REQUEST_NUMBER = L_INVOICE_NUM);

         -- 7.3 记录取消成功日志与返回消息
         LOG_MSG('发票取消成功：INVOICE_ID=' || L_INVOICE_ID || '，INVOICE_NUM=' || L_INVOICE_NUM, L_API_NAME);
         X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】取消成功;';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'S', X_RETURN_MESG);
      ELSE
         -- 8.1 取消失败：解析标准错误消息
         IF L_MESSAGE_NAME IS NOT NULL THEN
            L_ERR_DETAIL := FND_MESSAGE.GET_STRING('SQLAP', L_MESSAGE_NAME);
            IF L_ERR_DETAIL IS NULL THEN
               L_ERR_DETAIL := L_MESSAGE_NAME;
            END IF;
         ELSE
            L_ERR_DETAIL := '未知原因取消失败';
         END IF;

         -- 8.2 记录取消失败日志与返回消息
         LOG_MSG('发票取消失败：INVOICE_ID=' || L_INVOICE_ID || '，MESSAGE_NAME=' || L_MESSAGE_NAME || '，DETAIL=' || L_ERR_DETAIL, L_API_NAME);
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票【' || L_INVOICE_NUM || '】调用标准取消失败：' || L_ERR_DETAIL || ';';
         LOG_CANCEL_INVOICE_INTERFACE(P_REC, L_ORG_ID, L_INVOICE_ID, L_USER_ID, 'E', X_RETURN_MESG);
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '发票【' || P_REC.INVOICE_NUMBER || '】处理异常：' || SQLERRM || ';';
         LOG_MSG('发票取消异常：INVOICE_NUM=' || P_REC.INVOICE_NUMBER || '，SQLERRM=' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);

         LOG_CANCEL_INVOICE_INTERFACE(
            P_REC        => P_REC,
            P_ORG_ID     => L_ORG_ID,
            P_INVOICE_ID => L_INVOICE_ID,
            P_USER_ID    => L_USER_ID,
            P_STATUS     => 'E',
            P_MESG       => X_RETURN_MESG);
   END VALIDATE_AND_CANCEL_SINGLE_INVOICE;

   /*===============================================================
     Program Name:   SAVE_CANCEL_INVOICE_DOC
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   解析并执行批量取消应付发票请求
     Parameters  :
                  in     P_REQUEST_DATA    -- JSON 请求报文
                  out    X_SOURCE_NUM      -- 来源发票号汇总
                  out    X_RETURN_STATUS   -- 返回状态
                  out    X_RETURN_MESG     -- 返回消息
     Return      :   无
     Description :
                  解析 JSON 报文中的 DATA 数组或单对象，逐行调用单张发票取消
                  处理过程，支持单行独立保存点与事务隔离，汇总批次执行结果。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
   ===============================================================*/
   PROCEDURE SAVE_CANCEL_INVOICE_DOC(P_REQUEST_DATA  IN CLOB,
                                     X_SOURCE_NUM    OUT VARCHAR2,
                                     X_RETURN_STATUS OUT VARCHAR2,
                                     X_RETURN_MESG   OUT VARCHAR2) IS
      L_API_NAME         VARCHAR2(50) := 'SAVE_CANCEL_INVOICE_DOC';
      L_JSON_DATA        JSON;
      L_JSON_LIST        JSON_LIST;
      L_ROW_JSON         JSON;
      L_CANCEL_REC       T_CANCEL_INVOICE_REC;
      L_RECORD_COUNT     PLS_INTEGER := 0;
      L_SUCCESS_COUNT    PLS_INTEGER := 0;
      L_FAIL_COUNT       PLS_INTEGER := 0;
      L_ROW_STATUS       VARCHAR2(30);
      L_ROW_MESG         VARCHAR2(4000);
      L_BATCH_MESG       VARCHAR2(32767);
      L_FIRST_INV_NUM    VARCHAR2(100);
   BEGIN
      X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
      X_RETURN_MESG   := NULL;
      X_SOURCE_NUM    := NULL;

      -- 1.1 解析根 JSON 对象
      BEGIN
         L_JSON_DATA := JSON(P_REQUEST_DATA);
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '请求报文不是合法的JSON对象，请检查报文格式;';
            LOG_MSG(X_RETURN_MESG || ' SQLERRM=' || SQLERRM, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      -- 1.2 解析 DATA 数组，未传 DATA 数组时兼容单对象模式
      BEGIN
         L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'DATA');
         IF L_JSON_LIST IS NULL THEN
            L_JSON_LIST := JSON_EXT.GET_JSON_LIST(L_JSON_DATA, 'data');
         END IF;
      EXCEPTION
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】解析异常：' || SQLERRM || '，请确保该字段为发票取消记录数组;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
      END;

      -- 1.3 确定记录总数
      IF L_JSON_LIST IS NULL THEN
         L_RECORD_COUNT := 1;
         LOG_MSG('未传 DATA 数组，按兼容单对象格式处理取消发票记录', L_API_NAME);
      ELSE
         IF L_JSON_LIST.COUNT = 0 THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MESG   := '字段【DATA】不能为空，至少需要一条发票取消记录;';
            LOG_MSG(X_RETURN_MESG, L_API_NAME);
            RAISE FND_API.G_EXC_ERROR;
         END IF;
         L_RECORD_COUNT := L_JSON_LIST.COUNT;
         LOG_MSG('DATA 数组解析完成，取消发票记录数=' || L_RECORD_COUNT, L_API_NAME);
      END IF;

      -- 2.1 循环遍历取消发票记录
      FOR I IN 1 .. L_RECORD_COUNT LOOP
         L_CANCEL_REC := NULL;
         L_ROW_STATUS := FND_API.G_RET_STS_SUCCESS;
         L_ROW_MESG   := NULL;

         -- 2.2 设置单行独立保存点
         SAVEPOINT SP_CANCEL_INVOICE_ROW;

         -- 2.3 解析单行 JSON 对象
         BEGIN
            IF L_JSON_LIST IS NULL THEN
               L_ROW_JSON := L_JSON_DATA;
            ELSE
               L_ROW_JSON := JSON(L_JSON_LIST.GET(I));
            END IF;

            PARSE_CANCEL_INVOICE_ROW(P_JSON_DATA => L_ROW_JSON,
                                     X_REC       => L_CANCEL_REC);

            IF I = 1 THEN
               L_FIRST_INV_NUM := L_CANCEL_REC.INVOICE_NUMBER;
            END IF;
         EXCEPTION
            WHEN OTHERS THEN
               L_ROW_STATUS := FND_API.G_RET_STS_ERROR;
               L_ROW_MESG   := '第' || I || '行解析失败:' ||
                               REGEXP_REPLACE(REPLACE_LINE_FEED(SQLERRM), '^ORA-[0-9]+: ', '');
               APPEND_RETURN_MSG(L_ROW_MESG || ';', L_BATCH_MESG);
               LOG_MSG('取消发票第' || I || '行解析失败：' || SQLERRM, L_API_NAME);

               LOG_CANCEL_INVOICE_INTERFACE(
                  P_REC        => L_CANCEL_REC,
                  P_ORG_ID     => NULL,
                  P_INVOICE_ID => NULL,
                  P_USER_ID    => NULL,
                  P_STATUS     => 'E',
                  P_MESG       => L_ROW_MESG);
         END;

         -- 2.4 若解析成功，调用单张发票取消与校验
         IF L_ROW_STATUS = FND_API.G_RET_STS_SUCCESS THEN
            VALIDATE_AND_CANCEL_SINGLE_INVOICE(
               P_REC           => L_CANCEL_REC,
               X_RETURN_STATUS => L_ROW_STATUS,
               X_RETURN_MESG   => L_ROW_MESG);
         END IF;

         -- 2.5 根据单行结果进行事务控制与统计
         IF L_ROW_STATUS = FND_API.G_RET_STS_SUCCESS THEN
            COMMIT;
            L_SUCCESS_COUNT := L_SUCCESS_COUNT + 1;
            APPEND_RETURN_MSG('第' || I || '行:' || L_ROW_MESG, L_BATCH_MESG);
         ELSE
            ROLLBACK TO SP_CANCEL_INVOICE_ROW;
            L_FAIL_COUNT := L_FAIL_COUNT + 1;
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            APPEND_RETURN_MSG('第' || I || '行:' || L_ROW_MESG, L_BATCH_MESG);
         END IF;
      END LOOP;

      -- 3.1 组装来源单号与汇总消息
      IF L_RECORD_COUNT = 1 THEN
         X_SOURCE_NUM := L_FIRST_INV_NUM;
      ELSE
         X_SOURCE_NUM := 'BATCH_TOTAL_' || L_RECORD_COUNT;
      END IF;

      -- 3.2 拼接最终返回消息
      X_RETURN_MESG := '处理完成，成功=' || L_SUCCESS_COUNT || '，失败=' || L_FAIL_COUNT || '；明细：' || L_BATCH_MESG;
      LOG_MSG('批量取消发票完成，总数=' || L_RECORD_COUNT || '，成功=' || L_SUCCESS_COUNT || '，失败=' || L_FAIL_COUNT, L_API_NAME);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         ROLLBACK;
      WHEN OTHERS THEN
         ROLLBACK;
         X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         X_RETURN_MESG   := '批量取消发票系统异常：' || SQLERRM;
         LOG_MSG('SAVE_CANCEL_INVOICE_DOC 异常：' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
   END SAVE_CANCEL_INVOICE_DOC;

   /*===============================================================
     Program Name:   RECEIVE_CANCEL_INVOICE
     Author      :   liguanghua
     Created     :   2026-09-01
     Purpose     :   HEC 取消应付发票接口接收入口
     Parameters  :
                  in   P_REQUEST_DATA      -- 取消发票 JSON 请求报文
     Return      :   CUX_REQUEST_RES_TBL   -- 统一返回处理状态和处理说明
     Description :
                  实时接收 HEC 取消发票请求，解析发票列表，完成参数校验与
                  EBS 环境初始化，调用 AP_CANCEL_PKG.AP_CANCEL_SINGLE_INVOICE
                  取消指定发票；支持 DATA 数组批量接收，并兼容单对象格式。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-01   liguanghua        Creation
   ===============================================================*/
   FUNCTION RECEIVE_CANCEL_INVOICE(P_REQUEST_DATA IN CLOB) RETURN CUX_REQUEST_RES_TBL IS
      PRAGMA AUTONOMOUS_TRANSACTION;
      L_API_NAME            VARCHAR2(50) := 'RECEIVE_CANCEL_INVOICE';
      L_RETURN_STATUS       VARCHAR2(30) := FND_API.G_RET_STS_SUCCESS;
      L_RETURN_MESG         VARCHAR2(4000);
      L_SOURCE_NUM          VARCHAR2(200);
      L_CUX_REQUEST_RES_TBL CUX_REQUEST_RES_TBL := CUX_REQUEST_RES_TBL();
      L_CUX_ERP_2_HEC_LOG   CUX_ERP_2_HEC_LOG%ROWTYPE;
   BEGIN
      LOG_MSG(L_API_NAME || ' 开始处理', L_API_NAME);

      -- 1.1 初始化接口调用日志，记录请求报文和初始状态
      INIT_LOG_REC(P_API_NAME    => L_API_NAME,
                   P_REQ_MSG     => P_REQUEST_DATA,
                   P_SOURCE_CODE => 'DOC_HEC',
                   P_LOG_REC     => L_CUX_ERP_2_HEC_LOG);

      IF P_REQUEST_DATA IS NULL THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := '数据为空!';
      ELSE
         SAVE_CANCEL_INVOICE_DOC(P_REQUEST_DATA  => P_REQUEST_DATA,
                                 X_SOURCE_NUM    => L_SOURCE_NUM,
                                 X_RETURN_STATUS => L_RETURN_STATUS,
                                 X_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      -- 1.2 根据处理结果更新日志状态
      IF L_RETURN_STATUS = FND_API.G_RET_STS_SUCCESS THEN
         HANDLE_SUCCESS(P_LOG_REC     => L_CUX_ERP_2_HEC_LOG,
                        P_RETURN_DATA => L_RETURN_MESG);
      ELSE
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
      END IF;

      FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                     P_RETURN_STATUS => L_RETURN_STATUS,
                     P_SOURCE_NUM    => L_SOURCE_NUM,
                     P_RETURN_MESG   => L_RETURN_MESG,
                     X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
      RETURN L_CUX_REQUEST_RES_TBL;
   EXCEPTION
      WHEN OTHERS THEN
         L_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
         L_RETURN_MESG   := BUILD_EXCEPTION_RETURN_MSG(L_API_NAME);
         LOG_MSG('系统异常：' || L_API_NAME ||
                 '-SQLERRM:' || SQLERRM || '-' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, L_API_NAME);
         -- 1.3 异常时更新日志状态为失败
         HANDLE_EXCEPTION(P_LOG_REC       => L_CUX_ERP_2_HEC_LOG,
                          P_RETURN_STATUS => L_RETURN_STATUS,
                          P_RETURN_MESG   => L_RETURN_MESG);
         FINISH_RECEIVE(P_API_NAME      => L_API_NAME,
                        P_RETURN_STATUS => L_RETURN_STATUS,
                        P_SOURCE_NUM    => L_SOURCE_NUM,
                        P_RETURN_MESG   => L_RETURN_MESG,
                        X_RESULT_TBL    => L_CUX_REQUEST_RES_TBL);
         RETURN L_CUX_REQUEST_RES_TBL;
   END RECEIVE_CANCEL_INVOICE;

END CUX_DOC_HEC_PCK;
/
