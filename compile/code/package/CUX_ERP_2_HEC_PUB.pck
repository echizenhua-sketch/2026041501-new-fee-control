  CREATE OR REPLACE PACKAGE "APPS"."CUX_ERP_2_HEC_PUB" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *===============================================================
   *    Program Name:   CUX_ERP_2_HEC_PUB
   *    Author      :   --
   *    Date        :   2026-04-15
   *    Purpose     :   CUX_ERP对接费控系统工具包
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-04-15    echizen           created
   *===============================================================*/

   /*===============================================================
     Program Name:   put_log
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :  输出日志
     Parameters  :
                   in   p_group_id           --批次id
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    2026-04-15        Creation
   ===============================================================*/
   PROCEDURE PUT_LOG(P_LOG IN VARCHAR2);

   /*===============================================================
     Program Name:   INT_UPD_BH_LOG
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :  插入/更新日志表
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG IN OUT CUX_ERP_2_HEC_LOG%ROWTYPE,
                               P_OPERATE_CODE      IN VARCHAR2);

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE SEND_HTTP_POST(P_REQURL        IN VARCHAR2,
                            P_JSON_PARAMS   IN CLOB,
                            X_RETURN_STATUS OUT VARCHAR2,
                            X_RETURN_MSG    OUT VARCHAR2);

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE SEND_HTTP_POST1(P_REQURL          IN VARCHAR2,
                             P_VARCHAR2_PARAMS IN VARCHAR2,
                             X_RETURN_STATUS   OUT VARCHAR2,
                             X_RETURN_MSG      OUT VARCHAR2);
   PROCEDURE SEND_HTTP_POST3(P_REQURL        IN VARCHAR2,
                             P_JSON_PARAMS   IN CLOB,
                             X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2);
    PROCEDURE SEND_HTTP_POST4(P_REQURL        IN VARCHAR2,
                              P_JSON_PARAMS   IN CLOB,
                              X_RETURN_STATUS OUT VARCHAR2,
                              X_RETURN_MSG    OUT CLOB);

   PROCEDURE SEND_HTTP_POST2(P_REQURL        IN VARCHAR2,
                             P_JSON_PARAMS   IN CLOB,
                             X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2);

   /*===============================================================
     Program Name:   VALIDATE_DATE
     Author      :   echizen
     Created     :   2024-05-01
     Purpose     :   检验字符串类型
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2024-05-01    echizen        Creation
   ===============================================================*/
   FUNCTION VALIDATE_VAR(P_VAR      VARCHAR2,
                         P_VAR_TYPE VARCHAR2) RETURN VARCHAR2;

   /*===============================================================
    Program Name:   GET_HTTP_URL
     Author      :   vinsion
     Created     :   2024-05-01
     Purpose     :   获取中台回调接口
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2024-05-01    vinsion        Creation
   ===============================================================*/
   FUNCTION GET_HTTP_URL(P_FUNC_NAME VARCHAR2) RETURN VARCHAR2;
END CUX_ERP_2_HEC_PUB;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_ERP_2_HEC_PUB" IS
   /*===============================================================
             Copyright (C) Alpha Technology Co., Ltd.
                            AllRights Reserved
   *===============================================================
   *===============================================================
   *    Program Name:   CUX_ERP_2_HEC_PUB
   *    Author      :   --
   *    Date        :   2026-04-15
   *    Purpose     :   CUX_ERP对接费控系统工具包
   *
   *    Update History
   *    Version     Date          Name            Description
   *    --------  ----------  ---------------  --------------------
   *     V1.0     2026-04-15    echizen           created
   *===============================================================*/

   G_PKG_NAME CONSTANT VARCHAR2(30) := 'CUX_ERP_2_HEC_PUB';

   G_USER_ID    NUMBER := FND_GLOBAL.USER_ID;
   G_RESP_ID    NUMBER := FND_PROFILE.VALUE('RESP_ID');
   G_APPL_ID    NUMBER := FND_PROFILE.VALUE('RESP_APPL_ID');
   G_REQUEST_ID NUMBER := FND_GLOBAL.CONC_REQUEST_ID;

   G_LOGIN_ID   NUMBER := FND_GLOBAL.LOGIN_ID;
   G_PGM_APP_ID NUMBER := FND_GLOBAL.PROG_APPL_ID;
   G_PGM_ID     NUMBER := FND_GLOBAL.CONC_PROGRAM_ID;

   /*===============================================================
     Program Name:   put_log
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :  输出日志
     Parameters  :
                   in   p_group_id           --批次id
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    2026-04-15        Creation
   ===============================================================*/
   PROCEDURE PUT_LOG(P_LOG IN VARCHAR2) AS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(P_LOG);
      FND_FILE.PUT_LINE(FND_FILE.LOG, P_LOG);
   EXCEPTION
      WHEN OTHERS THEN
         NULL;
   END PUT_LOG;

   /*===============================================================
     Program Name:   INSERT_UPDATE_LOG
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :  插入/更新日志表
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE INSERT_UPDATE_LOG(P_CUX_ERP_2_HEC_LOG IN OUT CUX_ERP_2_HEC_LOG%ROWTYPE,
                               P_OPERATE_CODE      IN VARCHAR2) IS
      PRAGMA AUTONOMOUS_TRANSACTION;
   BEGIN
   
      IF P_OPERATE_CODE = 'INSERT' THEN
         SELECT CUX_ERP_2_HEC_LOG_S.NEXTVAL
           INTO P_CUX_ERP_2_HEC_LOG.LOG_ID
           FROM DUAL;
      
         P_CUX_ERP_2_HEC_LOG.CREATION_DATE     := SYSDATE;
         P_CUX_ERP_2_HEC_LOG.CREATED_BY        := G_USER_ID;
         P_CUX_ERP_2_HEC_LOG.LAST_UPDATED_BY   := G_USER_ID;
         P_CUX_ERP_2_HEC_LOG.LAST_UPDATE_DATE  := SYSDATE;
         P_CUX_ERP_2_HEC_LOG.LAST_UPDATE_LOGIN := G_LOGIN_ID;
      
         INSERT INTO CUX_ERP_2_HEC_LOG
         VALUES P_CUX_ERP_2_HEC_LOG;
      ELSIF P_OPERATE_CODE = 'UPDATE' THEN
         UPDATE CUX_ERP_2_HEC_LOG CBL
            SET CBL.SOURCE_REFERENCE = P_CUX_ERP_2_HEC_LOG.SOURCE_REFERENCE,
                CBL.RET_MSG          = P_CUX_ERP_2_HEC_LOG.RET_MSG,
                CBL.STATUS           = P_CUX_ERP_2_HEC_LOG.STATUS,
                CBL.ERR_MSG          = P_CUX_ERP_2_HEC_LOG.ERR_MSG,
                CBL.LAST_UPDATE_DATE = SYSDATE
          WHERE CBL.LOG_ID = P_CUX_ERP_2_HEC_LOG.LOG_ID;
      END IF;
   
      COMMIT;
   EXCEPTION
      WHEN OTHERS THEN
         PUT_LOG(SQLCODE || '-' || SQLERRM);
   END INSERT_UPDATE_LOG;

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE SEND_HTTP_POST(P_REQURL        IN VARCHAR2,
                            P_JSON_PARAMS   IN CLOB,
                            X_RETURN_STATUS OUT VARCHAR2,
                            X_RETURN_MSG    OUT VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'SEND_HTTP_POST';
      REQ       UTL_HTTP.REQ;
      RESP      UTL_HTTP.RESP;
      V_RETURN  VARCHAR2(8000); -- 存放返回值
      V_ERR_MSG VARCHAR2(2048); -- 存放异常信息
      L_LENGTH  NUMBER;
   BEGIN
      BEGIN
         X_RETURN_STATUS := 'S';
         -- 创建请求
         REQ := UTL_HTTP.BEGIN_REQUEST(P_REQURL, 'POST', UTL_HTTP.HTTP_VERSION_1_1);
         UTL_HTTP.SET_BODY_CHARSET('utf-8'); -- utf-8 返回中文会乱码
      
         UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'application/json;charset=utf-8');
         UTL_HTTP.SET_HEADER(REQ, 'Content-Length', LENGTH(P_JSON_PARAMS));
         ---UTL_HTTP.SET_HEADER(REQ, 'Content-Length', DBMS_LOB.GETLENGTH(UTL_RAW.CAST_TO_RAW(P_JSON_PARAMS)));
      
         L_LENGTH := DBMS_LOB.GETLENGTH(P_JSON_PARAMS);
      
         --UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'text/html; charset=utf-8'); --add this
      
         --UTL_HTTP.WRITE_RAW(REQ, UTL_RAW.CAST_TO_RAW(P_JSON_PARAMS));
         --UTL_HTTP.write_line(REQ,P_JSON_PARAMS);
         UTL_HTTP.WRITE_TEXT(REQ, P_JSON_PARAMS);
      
         -- 发送请求并获取响应
         RESP := UTL_HTTP.GET_RESPONSE(REQ);
      
         -- 检查响应状态码
         IF RESP.STATUS_CODE = 200 THEN
            -- 读取响应文本
            --UTL_HTTP.READ_TEXT(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
            UTL_HTTP.READ_RAW(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
         
            X_RETURN_MSG := UTL_RAW.CAST_TO_VARCHAR2(X_RETURN_MSG);
         
            -- 关闭响应
            UTL_HTTP.END_RESPONSE(RESP);
         ELSE
            -- 错误处理
            X_RETURN_STATUS := 'E';
            UTL_HTTP.READ_TEXT(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
            X_RETURN_MSG := '网络访问错误,错误：' || X_RETURN_MSG;
            UTL_HTTP.END_RESPONSE(RESP);
         END IF;
      
         --打印响应文本
         PUT_LOG(X_RETURN_MSG);
      EXCEPTION
         -- 异常处理
         WHEN UTL_HTTP.REQUEST_FAILED THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
            UTL_HTTP.END_RESPONSE(RESP);
      END;
   END SEND_HTTP_POST;

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE SEND_HTTP_POST1(P_REQURL          IN VARCHAR2,
                             P_VARCHAR2_PARAMS IN VARCHAR2,
                             X_RETURN_STATUS   OUT VARCHAR2,
                             X_RETURN_MSG      OUT VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'SEND_HTTP_POST';
      REQ       UTL_HTTP.REQ;
      RESP      UTL_HTTP.RESP;
      V_RETURN  VARCHAR2(8000); -- 存放返回值
      V_ERR_MSG VARCHAR2(2048); -- 存放异常信息
      L_LENGTH  NUMBER;
   BEGIN
      BEGIN
         X_RETURN_STATUS := 'S';
         -- 创建请求
         REQ := UTL_HTTP.BEGIN_REQUEST(P_REQURL, 'POST', UTL_HTTP.HTTP_VERSION_1_1);
      
         --UTL_HTTP.SET_BODY_CHARSET('utf-8'); -- utf-8 返回中文会乱码
      
         UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'application/json');
         UTL_HTTP.SET_HEADER(REQ,
                             'Content-Length',
                             LENGTHB(UTL_RAW.CAST_TO_RAW(P_VARCHAR2_PARAMS)));
         ---UTL_HTTP.SET_HEADER(REQ, 'Content-Length', DBMS_LOB.GETLENGTH(UTL_RAW.CAST_TO_RAW(P_JSON_PARAMS)));
      
         --UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'text/html; charset=utf-8'); --add this
      
         --UTL_HTTP.WRITE_RAW(REQ, UTL_RAW.CAST_TO_RAW(P_VARCHAR2_PARAMS));
         --UTL_HTTP.write_line(REQ,P_JSON_PARAMS);
         UTL_HTTP.WRITE_TEXT(REQ, UTL_RAW.CAST_TO_RAW(P_VARCHAR2_PARAMS));
      
         --UTL_HTTP.SET_BODY_CHARSET('utf-8'); -- utf-8 返回中文会乱码
         -- 发送请求并获取响应
         RESP := UTL_HTTP.GET_RESPONSE(REQ);
      
         -- 检查响应状态码
         IF RESP.STATUS_CODE = 200 THEN
            -- 读取响应文本
            --UTL_HTTP.READ_TEXT(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
            UTL_HTTP.READ_RAW(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
         
            X_RETURN_MSG := UTL_RAW.CAST_TO_VARCHAR2(X_RETURN_MSG);
         
            -- 关闭响应
            UTL_HTTP.END_RESPONSE(RESP);
         ELSE
            -- 错误处理
            X_RETURN_STATUS := 'E';
            UTL_HTTP.READ_TEXT(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
            X_RETURN_MSG := '网络访问错误,错误：' || X_RETURN_MSG;
            UTL_HTTP.END_RESPONSE(RESP);
         END IF;
      
         --打印响应文本
         PUT_LOG(X_RETURN_MSG);
      EXCEPTION
         -- 异常处理
         WHEN UTL_HTTP.REQUEST_FAILED THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
            UTL_HTTP.END_RESPONSE(RESP);
      END;
   END SEND_HTTP_POST1;

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE SEND_HTTP_POST2(P_REQURL        IN VARCHAR2,
                             P_JSON_PARAMS   IN CLOB,
                             X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'SEND_HTTP_POST';
      REQ       UTL_HTTP.REQ;
      RESP      UTL_HTTP.RESP;
      V_RETURN  VARCHAR2(8000); -- 存放返回值
      V_ERR_MSG VARCHAR2(2048); -- 存放异常信息
      L_LENGTH  NUMBER;
   BEGIN
      BEGIN
         X_RETURN_STATUS := 'S';
         -- 创建请求
         REQ := UTL_HTTP.BEGIN_REQUEST(P_REQURL, 'POST', UTL_HTTP.HTTP_VERSION_1_1);
         --UTL_HTTP.SET_BODY_CHARSET('utf-8'); -- utf-8 返回中文会乱码
      
         UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'application/json;charset=utf-8');
         --UTL_HTTP.SET_HEADER(REQ, 'Content-Length', LENGTHB(UTL_RAW.CAST_TO_RAW(P_JSON_PARAMS)));
         UTL_HTTP.SET_HEADER(REQ, 'Content-Length', DBMS_LOB.GETLENGTH(P_JSON_PARAMS));
      
         L_LENGTH := DBMS_LOB.GETLENGTH(P_JSON_PARAMS);
      
         --UTL_HTTP.SET_HEADER(REQ, 'Content-Type', 'text/html; charset=utf-8'); --add this
      
         --UTL_HTTP.WRITE_RAW(REQ, UTL_RAW.CAST_TO_RAW(P_JSON_PARAMS));
         --UTL_HTTP.write_line(REQ,P_JSON_PARAMS);
         --UTL_HTTP.WRITE_TEXT(REQ, UTL_RAW.CAST_TO_RAW(P_JSON_PARAMS));
         UTL_HTTP.WRITE_TEXT(REQ, P_JSON_PARAMS);
      
         -- 发送请求并获取响应
         RESP := UTL_HTTP.GET_RESPONSE(REQ);
      
         -- 检查响应状态码
         IF RESP.STATUS_CODE = 200 THEN
            -- 读取响应文本
            --UTL_HTTP.READ_TEXT(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
            UTL_HTTP.READ_RAW(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
         
            X_RETURN_MSG := UTL_RAW.CAST_TO_VARCHAR2(X_RETURN_MSG);
         
            -- 关闭响应
            UTL_HTTP.END_RESPONSE(RESP);
         ELSE
            -- 错误处理
            X_RETURN_STATUS := 'E';
            UTL_HTTP.READ_TEXT(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
            X_RETURN_MSG := '网络访问错误,错误：' || X_RETURN_MSG;
            UTL_HTTP.END_RESPONSE(RESP);
         END IF;
      
         --打印响应文本
         --PUT_LOG(X_RETURN_MSG);
      EXCEPTION
         -- 异常处理
         WHEN UTL_HTTP.REQUEST_FAILED THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
            UTL_HTTP.END_RESPONSE(RESP);
      END;
   END SEND_HTTP_POST2;

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
   ===============================================================*/
   PROCEDURE SEND_HTTP_POST3(P_REQURL        IN VARCHAR2,
                             P_JSON_PARAMS   IN CLOB,
                             X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT VARCHAR2) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'SEND_HTTP_POST';
      L_BLOB         BLOB;
      L_DEST_OFFSET  NUMBER := 1;
      L_SRC_OFFSET   NUMBER := 1;
      L_LANG_CONTEXT NUMBER := 0;
      L_CSID         NUMBER := 0;
      L_WARNING      NUMBER;
      REQ            UTL_HTTP.REQ;
      RESP           UTL_HTTP.RESP;
      L_LENGTH       NUMBER;
      V_RESP_LINE    VARCHAR2(4000);
      AMT_TO_READ    INTEGER := 1;
      OFFSET         INTEGER := 1;
      L_RAW_DATA     RAW(512);
      V_RETURN       VARCHAR2(8000); -- 存放返回值
      V_ERR_MSG      VARCHAR2(2048); -- 存放异常信息
      L_JSON_PARAMS  CLOB;
   BEGIN
      BEGIN
         X_RETURN_STATUS := 'S';
         L_JSON_PARAMS   := P_JSON_PARAMS;
         --PUT_LOG(L_JSON_PARAMS);
         -- 创建请求
         REQ := UTL_HTTP.BEGIN_REQUEST(P_REQURL, 'POST');
      
         UTL_HTTP.SET_HEADER(REQ, 'content-type', 'application/json;charset=utf-8');
      
         DBMS_LOB.CREATETEMPORARY(L_BLOB, FALSE);
         --dbms_lob.createtemporary(lob_loc => l_blob, cache => false);
         DBMS_LOB.CONVERTTOBLOB(DEST_LOB     => L_BLOB,
                                SRC_CLOB     => L_JSON_PARAMS,
                                AMOUNT       => DBMS_LOB.LOBMAXSIZE,
                                DEST_OFFSET  => L_DEST_OFFSET,
                                SRC_OFFSET   => L_SRC_OFFSET,
                                BLOB_CSID    => L_CSID,
                                LANG_CONTEXT => L_LANG_CONTEXT,
                                WARNING      => L_WARNING);
      
         L_LENGTH := LENGTHB(L_BLOB);
         --DBMS_OUTPUT.PUT_LINE('byte length:' || L_LENGTH);
      
         UTL_HTTP.SET_HEADER(REQ, 'Content-Length', L_LENGTH);
      
         FOR I IN 0 .. CEIL(L_LENGTH / 512) - 1
         LOOP
            BEGIN
               AMT_TO_READ := 512; -- Set it all the time. DBMS_LOB.read() may overwrite.
               OFFSET      := I * 512 + 1;
               -- Read bytes into the raw buffer
               DBMS_LOB.READ(L_BLOB, AMT_TO_READ, OFFSET, L_RAW_DATA);
            
               UTL_HTTP.WRITE_RAW(R => REQ, DATA => L_RAW_DATA);
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  EXIT;
            END;
         END LOOP;
      
         --DBMS_OUTPUT.PUT_LINE(P_JSON_PARAMS);
      
         -- 发送请求并获取响应
         RESP := UTL_HTTP.GET_RESPONSE(REQ);
      
         UTL_HTTP.READ_RAW(RESP, X_RETURN_MSG, LENGTH(X_RETURN_MSG));
         X_RETURN_MSG := UTL_RAW.CAST_TO_VARCHAR2(X_RETURN_MSG);
         DBMS_OUTPUT.PUT_LINE(X_RETURN_MSG);
         UTL_HTTP.END_RESPONSE(RESP);
      EXCEPTION
         -- 异常处理
         WHEN UTL_HTTP.REQUEST_FAILED THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            X_RETURN_MSG    := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                               DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
            UTL_HTTP.END_RESPONSE(RESP);
      END;
   END SEND_HTTP_POST3;

   /*===============================================================
     Program Name:   SEND_HTTP_POST
     Author      :   echizen
     Created     :   2026-04-15
     Purpose     :   使用http发送post请求
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-04-15    echizen        Creation
     V1.1      2026-08-20    codex          响应按原始字节分块转换到 CLOB，避免缓冲区溢出及中文乱码
    ===============================================================*/
   PROCEDURE SEND_HTTP_POST4(P_REQURL        IN VARCHAR2,
                             P_JSON_PARAMS   IN CLOB,
                             X_RETURN_STATUS OUT VARCHAR2,
                             X_RETURN_MSG    OUT CLOB) IS
      L_API_NAME CONSTANT VARCHAR2(30) := 'SEND_HTTP_POST';
      REQ       UTL_HTTP.REQ;
      RESP      UTL_HTTP.RESP;
      L_LENGTH  NUMBER;

      L_BLOB          BLOB;
      L_BLOB_TEMP     BOOLEAN := FALSE;
      L_DEST_OFFSET   NUMBER := 1;
      L_SRC_OFFSET    NUMBER := 1;
      L_LANG_CONTEXT  NUMBER := 0;
      L_CSID          NUMBER := 0;
      L_WARNING       NUMBER;
      L_AMOUNT        INTEGER := 1;
      L_OFFSET        INTEGER := 1;
      L_RAW_DATA      RAW(512);

      L_RETURN_JSON     JSON;
      L_RESP_CODE       VARCHAR2(100);
      L_RESPONSE_BLOB   BLOB;
      L_RESPONSE_BLOB_TEMP BOOLEAN := FALSE;
      L_RESPONSE_CLOB   CLOB;
      L_RESPONSE_ERROR  CLOB;
      L_RESPONSE_RAW    RAW(32767);
      L_RESPONSE_AMOUNT INTEGER;
      L_RESPONSE_DEST_OFFSET NUMBER := 1;
      L_RESPONSE_SRC_OFFSET  NUMBER := 1;
      L_RESPONSE_LANG_CONTEXT NUMBER := 0;
      L_RESPONSE_CSID    NUMBER;
      L_RESPONSE_WARNING NUMBER;
      L_RESPONSE_TEXT   VARCHAR2(32767);
      L_RESPONSE_PREFIX VARCHAR2(100);
      L_RESPONSE_OPEN   BOOLEAN := FALSE;
   BEGIN
      BEGIN
         -- 1. 初始化返回值并创建 HTTP 请求
         X_RETURN_STATUS := 'S';
         X_RETURN_MSG    := NULL;
         REQ := UTL_HTTP.BEGIN_REQUEST(P_REQURL, 'POST');
         UTL_HTTP.SET_HEADER(REQ, 'content-type', 'application/json;charset=UTF8');

         -- 2. 将 CLOB 请求体转换为 BLOB，并按 512 字节分块发送
         DBMS_LOB.CREATETEMPORARY(L_BLOB, FALSE);
         L_BLOB_TEMP := TRUE;
         DBMS_LOB.CONVERTTOBLOB(DEST_LOB     => L_BLOB,
                                SRC_CLOB     => P_JSON_PARAMS,
                                AMOUNT       => DBMS_LOB.LOBMAXSIZE,
                                DEST_OFFSET  => L_DEST_OFFSET,
                                SRC_OFFSET   => L_SRC_OFFSET,
                                BLOB_CSID    => L_CSID,
                                LANG_CONTEXT => L_LANG_CONTEXT,
                                WARNING      => L_WARNING);
         L_LENGTH := DBMS_LOB.GETLENGTH(L_BLOB);
         UTL_HTTP.SET_HEADER(REQ, 'Content-Length', L_LENGTH);

         FOR I IN 0 .. CEIL(L_LENGTH / 512) - 1 LOOP
            BEGIN
               L_AMOUNT := 512;
               L_OFFSET := I * 512 + 1;
               DBMS_LOB.READ(L_BLOB, L_AMOUNT, L_OFFSET, L_RAW_DATA);
               UTL_HTTP.WRITE_RAW(R => REQ, DATA => L_RAW_DATA);
            EXCEPTION
               WHEN NO_DATA_FOUND THEN
                  EXIT;
            END;
         END LOOP;

         -- 3. 获取响应，并释放已经发送完毕的请求体临时 BLOB
         RESP := UTL_HTTP.GET_RESPONSE(REQ);
         L_RESPONSE_OPEN := TRUE;
         IF L_BLOB_TEMP THEN
            DBMS_LOB.FREETEMPORARY(L_BLOB);
            L_BLOB_TEMP := FALSE;
         END IF;

         -- 4. 按原始字节分块读取响应，避免 READ_TEXT 按错误默认字符集解码中文
         DBMS_LOB.CREATETEMPORARY(L_RESPONSE_BLOB, FALSE);
         L_RESPONSE_BLOB_TEMP := TRUE;
         BEGIN
            LOOP
               L_RESPONSE_RAW := NULL;
               UTL_HTTP.READ_RAW(RESP, L_RESPONSE_RAW, 32767);
               IF L_RESPONSE_RAW IS NOT NULL THEN
                  DBMS_LOB.WRITEAPPEND(L_RESPONSE_BLOB,
                                       UTL_RAW.LENGTH(L_RESPONSE_RAW),
                                       L_RESPONSE_RAW);
               END IF;
            END LOOP;
         EXCEPTION
            WHEN UTL_HTTP.END_OF_BODY THEN
               NULL;
         END;

         -- 4.1 按 HEC 接口 UTF-8 字节流转换为数据库 CLOB，保留中文错误信息
         DBMS_LOB.CREATETEMPORARY(L_RESPONSE_CLOB, TRUE);
         L_RESPONSE_AMOUNT := DBMS_LOB.LOBMAXSIZE;
         L_RESPONSE_CSID := NLS_CHARSET_ID('AL32UTF8');
         DBMS_LOB.CONVERTTOCLOB(DEST_LOB     => L_RESPONSE_CLOB,
                                SRC_BLOB     => L_RESPONSE_BLOB,
                                AMOUNT       => L_RESPONSE_AMOUNT,
                                DEST_OFFSET  => L_RESPONSE_DEST_OFFSET,
                                SRC_OFFSET   => L_RESPONSE_SRC_OFFSET,
                                BLOB_CSID    => L_RESPONSE_CSID,
                                LANG_CONTEXT => L_RESPONSE_LANG_CONTEXT,
                                WARNING      => L_RESPONSE_WARNING);
         IF L_RESPONSE_BLOB_TEMP THEN
            DBMS_LOB.FREETEMPORARY(L_RESPONSE_BLOB);
            L_RESPONSE_BLOB_TEMP := FALSE;
         END IF;

         -- 5. HTTP 200 时只校验中台外层 code，完整正文交由调用方解析 data
         IF RESP.STATUS_CODE = 200 THEN
            L_RESPONSE_TEXT := DBMS_LOB.SUBSTR(L_RESPONSE_CLOB, 32767, 1);
            L_RETURN_JSON  := JSON(L_RESPONSE_TEXT);
            L_RESP_CODE    := JSON_EXT.GET_STRING(L_RETURN_JSON, 'code');
            IF NVL(L_RESP_CODE, '#') <> '200' THEN
               X_RETURN_STATUS := 'E';
            END IF;
         ELSE
            -- 6. 非 HTTP 200 返回技术错误，保留完整响应正文供调用方记录
            X_RETURN_STATUS   := 'E';
            L_RESPONSE_PREFIX := '网络访问错误,错误：';
            DBMS_LOB.CREATETEMPORARY(L_RESPONSE_ERROR, TRUE);
            DBMS_LOB.WRITEAPPEND(L_RESPONSE_ERROR,
                                 LENGTH(L_RESPONSE_PREFIX),
                                 L_RESPONSE_PREFIX);
            DBMS_LOB.APPEND(L_RESPONSE_ERROR, L_RESPONSE_CLOB);
         END IF;

         -- 7. 关闭 HTTP 响应后，将响应 CLOB 的所有权交给调用方
         UTL_HTTP.END_RESPONSE(RESP);
         L_RESPONSE_OPEN := FALSE;
         IF RESP.STATUS_CODE = 200 THEN
            X_RETURN_MSG := L_RESPONSE_CLOB;
            L_RESPONSE_CLOB := NULL;
         ELSE
            X_RETURN_MSG := L_RESPONSE_ERROR;
            L_RESPONSE_ERROR := NULL;
         END IF;

         -- 8. 释放本地仍持有的临时 LOB
         IF L_RESPONSE_CLOB IS NOT NULL AND
            DBMS_LOB.ISTEMPORARY(L_RESPONSE_CLOB) = 1 THEN
            DBMS_LOB.FREETEMPORARY(L_RESPONSE_CLOB);
         END IF;
         IF L_RESPONSE_ERROR IS NOT NULL AND
            DBMS_LOB.ISTEMPORARY(L_RESPONSE_ERROR) = 1 THEN
            DBMS_LOB.FREETEMPORARY(L_RESPONSE_ERROR);
         END IF;
      EXCEPTION
         WHEN UTL_HTTP.REQUEST_FAILED THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            IF L_RESPONSE_OPEN THEN
               UTL_HTTP.END_RESPONSE(RESP);
               L_RESPONSE_OPEN := FALSE;
            END IF;
            IF L_BLOB_TEMP THEN
               DBMS_LOB.FREETEMPORARY(L_BLOB);
               L_BLOB_TEMP := FALSE;
            END IF;
            IF L_RESPONSE_BLOB_TEMP THEN
               DBMS_LOB.FREETEMPORARY(L_RESPONSE_BLOB);
               L_RESPONSE_BLOB_TEMP := FALSE;
            END IF;
            IF L_RESPONSE_CLOB IS NOT NULL AND
               DBMS_LOB.ISTEMPORARY(L_RESPONSE_CLOB) = 1 THEN
               DBMS_LOB.FREETEMPORARY(L_RESPONSE_CLOB);
            END IF;
            IF L_RESPONSE_ERROR IS NOT NULL AND
               DBMS_LOB.ISTEMPORARY(L_RESPONSE_ERROR) = 1 THEN
               DBMS_LOB.FREETEMPORARY(L_RESPONSE_ERROR);
            END IF;
            IF X_RETURN_MSG IS NOT NULL AND
               DBMS_LOB.ISTEMPORARY(X_RETURN_MSG) = 1 THEN
               DBMS_LOB.FREETEMPORARY(X_RETURN_MSG);
            END IF;
            X_RETURN_MSG := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                            DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
         WHEN OTHERS THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            IF L_RESPONSE_OPEN THEN
               UTL_HTTP.END_RESPONSE(RESP);
               L_RESPONSE_OPEN := FALSE;
            END IF;
            IF L_BLOB_TEMP THEN
               DBMS_LOB.FREETEMPORARY(L_BLOB);
               L_BLOB_TEMP := FALSE;
            END IF;
            IF L_RESPONSE_BLOB_TEMP THEN
               DBMS_LOB.FREETEMPORARY(L_RESPONSE_BLOB);
               L_RESPONSE_BLOB_TEMP := FALSE;
            END IF;
            IF L_RESPONSE_CLOB IS NOT NULL AND
               DBMS_LOB.ISTEMPORARY(L_RESPONSE_CLOB) = 1 THEN
               DBMS_LOB.FREETEMPORARY(L_RESPONSE_CLOB);
            END IF;
            IF L_RESPONSE_ERROR IS NOT NULL AND
               DBMS_LOB.ISTEMPORARY(L_RESPONSE_ERROR) = 1 THEN
               DBMS_LOB.FREETEMPORARY(L_RESPONSE_ERROR);
            END IF;
            IF X_RETURN_MSG IS NOT NULL AND
               DBMS_LOB.ISTEMPORARY(X_RETURN_MSG) = 1 THEN
               DBMS_LOB.FREETEMPORARY(X_RETURN_MSG);
            END IF;
            X_RETURN_MSG := L_API_NAME || '-SQLERRM:' || SQLERRM || '-' ||
                            DBMS_UTILITY.FORMAT_ERROR_BACKTRACE;
      END;
   END SEND_HTTP_POST4;

   /*===============================================================
    Program Name:   VALIDATE_DATE
     Author      :   echizen
     Created     :   2024-05-01
     Purpose     :   检验字符串类型
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2024-05-01    echizen        Creation
   ===============================================================*/
   FUNCTION VALIDATE_VAR(P_VAR      VARCHAR2,
                         P_VAR_TYPE VARCHAR2) RETURN VARCHAR2 IS
      L_DATE   DATE;
      L_NUMBER NUMBER;
   BEGIN
      IF P_VAR_TYPE = 'NUMBER' THEN
         BEGIN
            L_NUMBER := TO_NUMBER(P_VAR);
            RETURN 'Y';
         EXCEPTION
            WHEN OTHERS THEN
               RETURN 'N';
         END;
      ELSIF P_VAR_TYPE = 'DATE' THEN
         BEGIN
            L_DATE := TO_DATE(P_VAR, 'YYYY-MM-DD');
            RETURN 'Y';
         EXCEPTION
            WHEN OTHERS THEN
               RETURN 'N';
         END;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN 'N';
   END VALIDATE_VAR;

   /*===============================================================
    Program Name:   GET_HTTP_URL
     Author      :   vinsion
     Created     :   2024-05-01
     Purpose     :   获取中台回调接口
     Parameters  :
   
     Return     :   返回值说明
     Description:
   
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2024-05-01    vinsion        Creation
   ===============================================================*/
   FUNCTION GET_HTTP_URL(P_FUNC_NAME VARCHAR2) RETURN VARCHAR2 IS
      L_URL  VARCHAR2(100);
      L_FUNC VARCHAR2(240);
   BEGIN
      --获取URL
      BEGIN
         SELECT FLV.MEANING
           INTO L_URL
           FROM FND_LOOKUP_VALUES FLV
          WHERE FLV.LOOKUP_TYPE = 'CUX_MIDGRP_INTERFACE_URL'
            AND FLV.LANGUAGE = 'ZHS'
            AND FLV.ENABLED_FLAG = 'Y'
            AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                NVL(FLV.END_DATE_ACTIVE, SYSDATE)
            AND FLV.LOOKUP_CODE = 'HTTP_URL';
      EXCEPTION
         WHEN OTHERS THEN
            RETURN NULL;
      END;
   
      --获取方法名
      BEGIN
         SELECT FLV.MEANING
           INTO L_FUNC
           FROM FND_LOOKUP_VALUES FLV
          WHERE FLV.LOOKUP_TYPE = 'CUX_MIDGRP_INTERFACE_URL'
            AND FLV.LANGUAGE = 'ZHS'
            AND FLV.ENABLED_FLAG = 'Y'
            AND SYSDATE BETWEEN NVL(FLV.START_DATE_ACTIVE, SYSDATE) AND
                NVL(FLV.END_DATE_ACTIVE, SYSDATE)
            AND FLV.LOOKUP_CODE = P_FUNC_NAME;
      EXCEPTION
         WHEN OTHERS THEN
            RETURN NULL;
      END;
      RETURN L_URL || L_FUNC;
   END GET_HTTP_URL;

END CUX_ERP_2_HEC_PUB;
 
/
