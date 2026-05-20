CREATE OR REPLACE PACKAGE CUX_HTML_DEMO_PKG IS

   /*==================================================
   Copyright (C) Alpha Enterprise Solutions Co.,Ltd.
              AllRights Reserved
   ==================================================*/
   /*==================================================
   Program Name:
       CUX_HTML_DEMO_PKG
   Description:
       This program provide concurrent main procedure to perform:
          xxxxxx
   History:
       1.00  2017-12-19  xxxxx  Creation
   ==================================================*/
   G_TITLE_NAME VARCHAR2(250) = 'XXXXXX';

   PROCEDURE MAIN(ERRBUF       OUT VARCHAR2,
                  RETCODE      OUT VARCHAR2,
                  P_REQUEST_ID IN NUMBER);

   G_PRINT_HEADER0 VARCHAR2(300) := '<html>' ||
                                    '<meta http-equiv="Content-Language" content="zh-cn">' ||
                                    '<meta http-equiv="Content-Type" content="text/html; charset=G_CHARSET">';

   G_PRINT_HEADER1 CONSTANT VARCHAR2(5000) := '<title>' || G_TITLE_NAME || '</title>' ||
                                              '<style type="text/css">' ||
                                              '<-- $header: porstyl2.css 115.9 2011/02/21 09:21:42 DFLEE ship ${  }' ||
                                              '<!--' ||
                                              '   body         {background-color: #ffffff;}' ||
                                              '   .subheader1  {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 13pt;' ||
                                              '                 font-weight: bold;' ||
                                              '                 color: #336699;}' ||
                                              '   .subheader2  {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 10pt;' ||
                                              '                 font-weight: bold;' ||
                                              '                 color: #336699;}' ||
                                              '   .tableheader {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 10pt;' ||
                                              '                 font-weight: bold;' ||
                                              '                 background: #E0ECF8;' ||
                                              '                 color: #336699;' ||
                                              '                 text-align: center;}' ||
                                              '   .tableheader1 {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 10pt;' ||
                                              '                 font-weight: bold;' ||
                                              '                 background: #BFBFBF;' ||
                                              '                 color: #336699;' ||
                                              '                 text-align: center;}' ||
                                              '   .tabledata   {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 9pt;' ||
                                              '                 background: #ffffff;' ||
                                              '                 color: #000000;' ||
                                              '                 mso-number-format: "\@"}' ||
                                              '   .tabledata1   {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 9pt;' ||
                                              '                 background: #ffffff;' ||
                                              '                 color: #000000;' ||
                                              '                 mso-number-format: "\@"}' ||
                                              '   .tablenumber {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 9pt;' ||
                                              '                 background: #ffffff;' ||
                                              '                 color: #000000;' ||
                                              '                 text-align: right}' ||
                                              '   .tablenumber1 {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 9pt;' ||
                                              '                 background: #ffffff;' ||
                                              '                 color: #000000;' ||
                                              '                 text-align: right}' ||
                                              '   .tablenum002 {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 9pt;' ||
                                              '                 background: #ffffff;' ||
                                              '                 color: #000000;' ||
                                              '                 text-align: right;' ||
                                              '                 mso-number-format: "0\.0000";}' ||
                                              '    .footer  {font-family: Arial, Helvetica, Geneva, sans-serif;' ||
                                              '                 font-size: 10pt;' ||
                                              '                 font-weight: bold;' ||
                                              '                 color: #336699;}' || '-->' ||
                                              '</style>';

   --报表标题及参数模板
   G_PRINT_HEADER2 VARCHAR2(5000) := '<body>' ||
                                     '<TABLE border=1 cellpadding=0 cellspacing=0 width=2400>' ||
                                     '<TR><th colspan=24 class=subheader1 align=center style="margin-top: 0">' ||
                                     G_TITLE_NAME || '</th></TR>' ||
                                     '<tr><td colspan=12 align=right class="tableheader">Request ID:</td><td colspan=12 align=left class="tabledata">TEXT01</td></tr>' ||
                                     '</TABLE>';

   --报表列标题模板
   G_PRINT_HEADER3 CONSTANT VARCHAR2(5000) := '<TABLE width=2400 border=1 cellpadding=3 cellspacing=1><tr>' ||
                                              '<td class="tableheader" nowrap width="100">Line</td>' ||
                                              '<td class="tableheader" nowrap width="100">Receiver id</td>' ||
                                              '<td class="tableheader" nowrap width="100">Group ctrl number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Order type</td>' ||
                                              '<td class="tableheader" nowrap width="100">Txn ctrl number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Order status</td>' ||
                                              '<td class="tableheader" nowrap width="100">Order number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Cust po number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Customer name</td>' ||
                                              '<td class="tableheader" nowrap width="100">Bill to</td>' ||
                                              '<td class="tableheader" nowrap width="100">Bill to addr</td>' ||
                                              '<td class="tableheader" nowrap width="100">Ship to</td>' ||
                                              '<td class="tableheader" nowrap width="100">Ship to addr</td>' ||
                                              '<td class="tableheader" nowrap width="100">Request ship date</td>' ||
                                              '<td class="tableheader" nowrap width="100">So number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Header process status</td>' ||
                                              '<td class="tableheader" nowrap width="100">Header process message</td>' ||
                                              '<td class="tableheader" nowrap width="100">Line id</td>' ||
                                              '<td class="tableheader" nowrap width="100">Line number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Ordered qty</td>' ||
                                              '<td class="tableheader" nowrap width="100">Uom</td>' ||
                                              '<td class="tableheader" nowrap width="100">Item number</td>' ||
                                              '<td class="tableheader" nowrap width="100">Price</td>' ||
                                              '<td class="tableheader" nowrap width="100">Pack qty</td>' ||
                                              '<td class="tableheader" nowrap width="100">Line item id</td>' ||
                                              '<td class="tableheader" nowrap width="100">Line process status</td>' ||
                                              '<td class="tableheader" nowrap width="100">Line error message</td>' ||
                                              '</tr>';

   --报表数据行模板
   G_PRINT_BODY VARCHAR2(32767) := '<tr>' || '<td class="tabledata">TEXT01</td>' ||
                                   '<td class="tabledata">TEXT02</td>' ||
                                   '<td class="tabledata">TEXT03</td>' ||
                                   '<td class="tabledata">TEXT04</td>' ||
                                   '<td class="tabledata">TEXT05</td>' ||
                                   '<td class="tabledata">TEXT06</td>' ||
                                   '<td class="tabledata">TEXT07</td>' ||
                                   '<td class="tabledata">TEXT08</td>' ||
                                   '<td class="tabledata">TEXT09</td>' ||
                                   '<td class="tabledata">TEXT10</td>' ||
                                   '<td class="tabledata">TEXT11</td>' ||
                                   '<td class="tabledata">TEXT12</td>' ||
                                   '<td class="tabledata">TEXT13</td>' ||
                                   '<td class="tabledata">TEXT14</td>' ||
                                   '<td class="tabledata">TEXT15</td>' ||
                                   '<td class="tabledata">TEXT16</td>' ||
                                   '<td class="tabledata">TEXT17</td>' ||
                                   '<td class="tabledata">TEXT18</td>' ||
                                   '<td class="tabledata">TEXT19</td>' ||
                                   '<td class="tabledata">TEXT20</td>' ||
                                   '<td class="tabledata">TEXT21</td>' ||
                                   '<td class="tabledata">TEXT22</td>' ||
                                   '<td class="tabledata">TEXT23</td>' ||
                                   '<td class="tabledata">TEXT24</td>' ||
                                   '<td class="tabledata">TEXT25</td>' ||
                                   '<td class="tabledata">TEXT26</td>' ||
                                   '<td class="tabledata">TEXT27</td></tr>';

   G_PRINT_FOOTER CONSTANT VARCHAR2(30) := '</body></html>';

END CUX_HTML_DEMO_PKG;
/
CREATE OR REPLACE PACKAGE BODY CUX_HTML_DEMO_PKG IS

   /*==================================================
   Copyright (C) Hand Enterprise Solutions Co.,Ltd.
              AllRights Reserved
   ==================================================*/
   /*==================================================
   Program Name:
       CUX_HTML_DEMO_PKG
   Description:
       This program provide concurrent main procedure to perform:
           销售订单导入报表
   History:
       1.00  2017-12-19  weida  Creation
   ==================================================*/
   -- Global variable
   G_PKG_NAME CONSTANT VARCHAR2(30) := 'CUX_HTML_DEMO_PKG';

   PROCEDURE PROCESS_REQUEST(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                             X_MSG_COUNT     OUT NOCOPY NUMBER,
                             X_MSG_DATA      OUT NOCOPY VARCHAR2,
                             P_REQUEST_ID    IN NUMBER) IS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := 'PROCESS_REQUEST_SP';
      L_PRINT_STRING VARCHAR2(32767);
      L_CELL_NULL CONSTANT VARCHAR2(10) := CHR(38) || 'nbsp;';
      L_CLIENT_CHARSET VARCHAR2(150);
      L_LINE           NUMBER := 0;

      --数据游标
      CURSOR CUR_MAIN IS
         SELECT 'xxx'
           FROM DUAL;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME);
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      --get Character set
      BEGIN
         SELECT V.TAG
           INTO L_CLIENT_CHARSET
           FROM FND_LOOKUP_VALUES_VL V
          WHERE V.LOOKUP_TYPE = 'FND_ISO_CHARACTER_SET_MAP'
            AND V.LOOKUP_CODE = FND_PROFILE.VALUE('FND_NATIVE_CLIENT_ENCODING')
            AND V.ENABLED_FLAG = 'Y'
            AND TRUNC(SYSDATE) BETWEEN NVL(V.START_DATE_ACTIVE, TRUNC(SYSDATE - 1)) AND
                NVL(V.END_DATE_ACTIVE, TRUNC(SYSDATE + 1));
      EXCEPTION
         WHEN OTHERS THEN
            L_CLIENT_CHARSET := 'UTF-8';
      END;

      -- todo
      --print report header
      CUX_CONC_UTL.OUT_MSG(REPLACE(G_PRINT_HEADER0, 'G_CHARSET', L_CLIENT_CHARSET));
      CUX_CONC_UTL.OUT_MSG(G_PRINT_HEADER1);

      --输出报表参数
      L_PRINT_STRING := G_PRINT_HEADER2;
      L_PRINT_STRING := REPLACE(L_PRINT_STRING, 'TEXT01', NVL(TO_CHAR(P_REQUEST_ID), L_CELL_NULL));
      CUX_CONC_UTL.OUT_MSG(L_PRINT_STRING);

      CUX_CONC_UTL.OUT_MSG(G_PRINT_HEADER3);

      --
      -- 打开动态游标
      FOR REC_MAIN IN CUR_MAIN
      LOOP
         L_LINE := L_LINE + 1;

         --print report body
         L_PRINT_STRING := G_PRINT_BODY;

         L_PRINT_STRING := REPLACE(L_PRINT_STRING, 'TEXT01', NVL(TO_CHAR(L_LINE), L_CELL_NULL));

         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT02',
                                   NVL(TO_CHAR(REC_MAIN.RECEIVER_ID), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT03',
                                   NVL(TO_CHAR(REC_MAIN.GROUP_CTRL_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT04',
                                   NVL(TO_CHAR(REC_MAIN.ORDER_TYPE), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT05',
                                   NVL(TO_CHAR(REC_MAIN.TXN_CTRL_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT06',
                                   NVL(TO_CHAR(REC_MAIN.ORDER_STATUS), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT07',
                                   NVL(TO_CHAR(REC_MAIN.ORDER_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT08',
                                   NVL(TO_CHAR(REC_MAIN.CUST_PO_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT09',
                                   NVL(TO_CHAR(REC_MAIN.CUSTOMER_NAME), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT10',
                                   NVL(TO_CHAR(REC_MAIN.BILL_TO), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT11',
                                   NVL(TO_CHAR(REC_MAIN.BILL_TO_ADDR), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT12',
                                   NVL(TO_CHAR(REC_MAIN.SHIP_TO), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT13',
                                   NVL(TO_CHAR(REC_MAIN.SHIP_TO_ADDR), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT14',
                                   NVL(TO_CHAR(REC_MAIN.REQUEST_SHIP_DATE), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT15',
                                   NVL(TO_CHAR(REC_MAIN.SO_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT16',
                                   NVL(TO_CHAR(REC_MAIN.HEADER_PROCESS_STATUS), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT17',
                                   NVL(TO_CHAR(REC_MAIN.HEADER_PROCESS_MESSAGE), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT18',
                                   NVL(TO_CHAR(REC_MAIN.LINE_ID), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT19',
                                   NVL(TO_CHAR(REC_MAIN.LINE_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT20',
                                   NVL(TO_CHAR(REC_MAIN.ORDERED_QTY), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT21',
                                   NVL(TO_CHAR(REC_MAIN.UOM), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT22',
                                   NVL(TO_CHAR(REC_MAIN.ITEM_NUMBER), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT23',
                                   NVL(TO_CHAR(REC_MAIN.PRICE), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT24',
                                   NVL(TO_CHAR(REC_MAIN.PACK_QTY), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT25',
                                   NVL(TO_CHAR(REC_MAIN.LINE_ITEM_ID), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT26',
                                   NVL(TO_CHAR(REC_MAIN.LINE_PROCESS_STATUS), L_CELL_NULL));
         L_PRINT_STRING := REPLACE(L_PRINT_STRING,
                                   'TEXT27',
                                   NVL(TO_CHAR(REC_MAIN.LINE_PROCESS_MESSAGE), L_CELL_NULL));
         CUX_CONC_UTL.OUT_MSG(L_PRINT_STRING);

      END LOOP;

      --print report footer
      CUX_CONC_UTL.OUT_MSG(G_PRINT_FOOTER);

      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME);
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_EXC_NAME       => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME);
   END PROCESS_REQUEST;

   PROCEDURE MAIN(ERRBUF       OUT VARCHAR2,
                  RETCODE      OUT VARCHAR2,
                  P_REQUEST_ID IN NUMBER) IS
      L_RETURN_STATUS VARCHAR2(30);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(2000);
   BEGIN
      RETCODE := '0';
      -- concurrent header log
      CUX_CONC_UTL.LOG_HEADER;
      -- conc body

      -- call process request api
      PROCESS_REQUEST(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA,
                      P_REQUEST_ID    => P_REQUEST_ID);

      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      -- conc end body
      -- concurrent footer log
      CUX_CONC_UTL.LOG_FOOTER;

   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         IF FND_GLOBAL.CONC_REQUEST_ID > 0 THEN
            CUX_CONC_UTL.LOG_MESSAGE_LIST;
         END IF;
         RETCODE := '1';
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

END CUX_HTML_DEMO_PKG;
/
