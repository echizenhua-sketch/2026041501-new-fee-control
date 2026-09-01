REM **************************************************************************
REM Program Name : check_concurrent_CUXPROCESSDOCHECCANCELINVOICE_sqlplus.sql
REM Author       : liguanghua
REM Created      : 2026-09-01
REM Purpose      : 核查发票取消并发程序定义、参数及请求组挂载状态
REM **************************************************************************

SET SERVEROUTPUT ON
SET FEEDBACK OFF
SET TIMING ON

DECLARE
   L_EXEC_COUNT     NUMBER := 0;
   L_PROG_COUNT     NUMBER := 0;
   L_PARAM_COUNT    NUMBER := 0;
   L_GRP_COUNT      NUMBER := 0;
   L_EXEC_FILE      VARCHAR2(240);
   L_PROG_USER_NAME VARCHAR2(240);
BEGIN
   DBMS_OUTPUT.ENABLE(1000000);
   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('1. 核查可执行 (EXECUTABLE) 定义');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   SELECT COUNT(1), MAX(FE.EXECUTION_FILE_NAME)
     INTO L_EXEC_COUNT, L_EXEC_FILE
     FROM FND_EXECUTABLES FE,
          FND_APPLICATION FA
    WHERE FE.APPLICATION_ID = FA.APPLICATION_ID
      AND FA.APPLICATION_SHORT_NAME = 'CUX'
      AND FE.EXECUTABLE_NAME = 'CUXPROCESSDOCHECCANCELINVOICE'
      AND FE.EXECUTION_METHOD_CODE = 'I';

   IF L_EXEC_COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20001, '可执行 CUXPROCESSDOCHECCANCELINVOICE 不存在或执行方法不正确！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 可执行定义正常，执行文件=' || L_EXEC_FILE);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('2. 核查并发程序 (CONCURRENT PROGRAM) 定义');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   SELECT COUNT(1), MAX(FCPT.USER_CONCURRENT_PROGRAM_NAME)
     INTO L_PROG_COUNT, L_PROG_USER_NAME
     FROM FND_CONCURRENT_PROGRAMS FCP,
          FND_CONCURRENT_PROGRAMS_TL FCPT,
          FND_APPLICATION FA
    WHERE FCP.CONCURRENT_PROGRAM_ID = FCPT.CONCURRENT_PROGRAM_ID
      AND FCP.APPLICATION_ID = FA.APPLICATION_ID
      AND FA.APPLICATION_SHORT_NAME = 'CUX'
      AND FCP.CONCURRENT_PROGRAM_NAME = 'CUXPROCESSDOCHECCANCELINVOICE'
      AND FCPT.LANGUAGE = 'ZHS'
      AND FCP.ENABLED_FLAG = 'Y';

   IF L_PROG_COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20002, '并发程序 CUXPROCESSDOCHECCANCELINVOICE 不存在或未启用！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 并发程序定义正常，用户名称=' || L_PROG_USER_NAME);
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('3. 核查并发程序参数定义 (PARAMETERS)');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   FOR REC_P IN (
      SELECT FDFCU.COLUMN_SEQ_NUM,
             FDFCU.END_USER_COLUMN_NAME,
             FDFCU.FORM_LEFT_PROMPT,
             FFVS.FLEX_VALUE_SET_NAME,
             FDFCU.REQUIRED_FLAG,
             FDFCU.ENABLED_FLAG
        FROM FND_CONCURRENT_PROGRAMS FCP,
             FND_DESCR_FLEX_COL_USAGE_VL FDFCU,
             FND_FLEX_VALUE_SETS FFVS
       WHERE FDFCU.DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.' || FCP.CONCURRENT_PROGRAM_NAME
         AND FDFCU.FLEX_VALUE_SET_ID = FFVS.FLEX_VALUE_SET_ID(+)
         AND FCP.CONCURRENT_PROGRAM_NAME = 'CUXPROCESSDOCHECCANCELINVOICE'
       ORDER BY FDFCU.COLUMN_SEQ_NUM
   ) LOOP
      L_PARAM_COUNT := L_PARAM_COUNT + 1;
      DBMS_OUTPUT.PUT_LINE('参数序号=' || REC_P.COLUMN_SEQ_NUM ||
                           '，列名=' || REC_P.END_USER_COLUMN_NAME ||
                           '，提示=' || REC_P.FORM_LEFT_PROMPT ||
                           '，值集=' || REC_P.FLEX_VALUE_SET_NAME ||
                           '，必填=' || REC_P.REQUIRED_FLAG);
   END LOOP;

   IF L_PARAM_COUNT < 2 THEN
      RAISE_APPLICATION_ERROR(-20003, '并发程序参数数量不符合预期(应为2个参数)，实际=' || L_PARAM_COUNT);
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 并发程序参数配置正常 (共 ' || L_PARAM_COUNT || ' 个参数)');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('4. 核查请求组挂载 (REQUEST GROUPS)');
   DBMS_OUTPUT.PUT_LINE('========================================================');
   FOR REC_G IN (
      SELECT FRG.REQUEST_GROUP_NAME,
             FA.APPLICATION_SHORT_NAME
        FROM FND_CONCURRENT_PROGRAMS FCP,
             FND_REQUEST_GROUP_UNITS FRGU,
             FND_REQUEST_GROUPS FRG,
             FND_APPLICATION FA
       WHERE FCP.CONCURRENT_PROGRAM_ID = FRGU.REQUEST_UNIT_ID
         AND FRGU.UNIT_APPLICATION_ID = FCP.APPLICATION_ID
         AND FRGU.REQUEST_GROUP_ID = FRG.REQUEST_GROUP_ID
         AND FRG.APPLICATION_ID = FA.APPLICATION_ID
         AND FCP.CONCURRENT_PROGRAM_NAME = 'CUXPROCESSDOCHECCANCELINVOICE'
       ORDER BY FA.APPLICATION_SHORT_NAME, FRG.REQUEST_GROUP_NAME
   ) LOOP
      L_GRP_COUNT := L_GRP_COUNT + 1;
      DBMS_OUTPUT.PUT_LINE('已挂载请求组: ' || REC_G.REQUEST_GROUP_NAME || ' (' || REC_G.APPLICATION_SHORT_NAME || ')');
   END LOOP;

   IF L_GRP_COUNT = 0 THEN
      RAISE_APPLICATION_ERROR(-20004, '未检测到任何请求组挂载！');
   ELSE
      DBMS_OUTPUT.PUT_LINE('PASS: 请求组挂载正常 (共挂载 ' || L_GRP_COUNT || ' 个请求组)');
   END IF;

   DBMS_OUTPUT.PUT_LINE('========================================================');
   DBMS_OUTPUT.PUT_LINE('5. 全部并发程序配置核查通过！');
   DBMS_OUTPUT.PUT_LINE('========================================================');
END;
/
EXIT;
