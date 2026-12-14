CREATE OR REPLACE PACKAGE "APPS"."HSS_MONTH_END_CHK_PKG" AS
   --add by is_chenmanqiong 20190729 TB WT-6015 start
   G_SOB_ID            NUMBER := FND_PROFILE.VALUE('GL_SET_OF_BKS_ID');
   G_ORG_ID            NUMBER := FND_PROFILE.VALUE('ORG_ID');
   
   G_PERIOD_FROM       VARCHAR2(20);
   G_PERIOD_TO         VARCHAR2(20);
   G_REPORT_TYPE VARCHAR2(10);
   
   PROCEDURE CHECK_AP1(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2);

   PROCEDURE CHECK_AR1(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2);

   PROCEDURE CHECK_FA1(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2); 
                      
   PROCEDURE CHECK_INIT(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                        P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                        X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                        X_MSG_COUNT     OUT NOCOPY NUMBER,
                        X_MSG_DATA      OUT NOCOPY VARCHAR2);                                                                    
   --add by is_chenmanqiong 20190729 TB WT-6015 end
   /*==================================================
   Copyright (C) Hand Enterprise Solutions Co.,Ltd.
              AllRights Reserved
   ==================================================*/
   /*==================================================
   Program Name:
       HSS_MONTH_END_CHK_PKG
   Description:
       This program provide concurrent main procedure to perform:
   
   History:
       1.00  2008-12-05  hand  Creation
   ==================================================*/

   FUNCTION GET_INVOICE_STATUS(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2;

   /*==================================================
   Program Name:
       get_trx_inv_value
   Description:
       Get transaction account value,
       only get account_line_type =1
   
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION GET_TRX_INV_VALUE(P_TRANSACTION_ID IN NUMBER) RETURN NUMBER;
   /*==================================================
   Procedure Name :
       conc_main
   Description:
       This procedure is concurrent entry, perform:
   
   Argument:
       errbuf          : concurrent return message buffer
       retcode         : concurrent return status code
                           0 success / 1 warning / 2 error
       p_report_id    :
   History:
       1.00  2008-12-05  hand  Creation
   ==================================================*/
   PROCEDURE CONC_MAIN(ERRBUF        OUT VARCHAR2,
                       RETCODE       OUT VARCHAR2,
                       P_PERIOD_FROM IN VARCHAR2 DEFAULT 'SEP-08',
                       P_PERIOD_TO   IN VARCHAR2 DEFAULT NULL,
                       P_REPORT_TYPE IN VARCHAR2 DEFAULT 'ALL');
   /*==================================================
   Procedure Name :
       conc_main
   Description:
       This procedure is concurrent entry, perform:
   
   Argument:
       errbuf          : concurrent return message buffer
       retcode         : concurrent return status code
                           0 success / 1 warning / 2 error
       p_report_id    :
   History:
       1.00  2008-12-05  hand  Creation
   ==================================================*/
   PROCEDURE CONC_MAIN_OLD(ERRBUF        OUT VARCHAR2,
                           RETCODE       OUT VARCHAR2,
                           P_PERIOD_FROM IN VARCHAR2 DEFAULT 'SEP-08',
                           P_PERIOD_TO   IN VARCHAR2 DEFAULT NULL,
                           P_REPORT_TYPE IN VARCHAR2 DEFAULT 'SUM');

   /*==================================================
   Procedure Name :
       get_Period_ststus
   Description:
       获取资产管理系统 期间状态
   
   Argument:
           :
   History:
       1.00  2016-01-14  hunagyixian  Creation
   ==================================================*/
   FUNCTION GET_PERIOD_STSTUS(P_PERIOD_NAME   IN VARCHAR2,
                              P_CATEGORY_NAME IN VARCHAR2) RETURN VARCHAR2;

END HSS_MONTH_END_CHK_PKG;
/
CREATE OR REPLACE PACKAGE BODY "APPS"."HSS_MONTH_END_CHK_PKG" AS
   /*==================================================
   Copyright (C) Hand Enterprise Solutions Co.,Ltd.
              AllRights Reserved
   ==================================================*/
   /*==================================================
   Program Name:
       HSS_MONTH_END_CHK_PKG
   Description:
       This program provide concurrent main procedure to perform:
   
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/

   -- Global variable
   G_PKG_NAME CONSTANT VARCHAR2(30) := 'HSS_MONTH_END_CHK_PKG';

   -- Debug Enabled
   L_DEBUG VARCHAR2(1) := NVL(FND_PROFILE.VALUE('AFLOG_ENABLED'), 'N');
   --CUX:汇总关帐检查
   G_CHECK_ALL_SOB VARCHAR2(3) := NVL(FND_PROFILE.VALUE('HSS_ME_CHECK_SUM_FLAG'), 'N');
   --报表类型
   --add by is_chenmanqiong 20190729 TB WT-6015 start
   /*G_REPORT_TYPE VARCHAR2(10);*/
   
   /*G_SOB_ID            NUMBER := FND_PROFILE.VALUE('GL_SET_OF_BKS_ID');
   G_ORG_ID            NUMBER := FND_PROFILE.VALUE('ORG_ID');*/
   G_BUSINESS_GROUP_ID NUMBER := FND_PROFILE.VALUE('PER_BUSINESS_GROUP_ID');
   
   
   /*G_PERIOD_FROM       VARCHAR2(20);
   G_PERIOD_TO         VARCHAR2(20);*/
   --add by is_chenmanqiong 20190729 TB WT-6015 end

   TYPE ORG_TAB IS RECORD(
      ORG_ID   NUMBER,
      ORG_NAME VARCHAR2(240));
   TYPE BG_TAB IS RECORD(
      BUSINESS_GROUP_ID NUMBER,
      BUSINESS_NAME     VARCHAR2(240));
   TYPE ORGANIZATION_TAB IS RECORD(
      ORGANIZATION_ID   NUMBER,
      OPERATING_UNIT    NUMBER,
      ORGANIZATION_NAME VARCHAR2(240));
   TYPE FA_BOOK_TYPE_TAB IS RECORD(
      BOOK_TYPE_CODE VARCHAR2(15),
      OPERATING_UNIT NUMBER);

   TYPE TD_RECORD IS RECORD(
      TD1 VARCHAR2(2000),
      TD2 VARCHAR2(2000),
      TD3 VARCHAR2(2000),
      TD4 VARCHAR2(2000));

   TYPE TD_RECORD2 IS RECORD(
      TD1 VARCHAR2(2000),
      TD2 VARCHAR2(2000),
      TD3 VARCHAR2(2000),
      TD4 VARCHAR2(2000),
      TD5 VARCHAR2(2000),
      TD6 VARCHAR2(2000),
      TD7 VARCHAR2(2000));
   TYPE TD_RECORD3 IS RECORD(
      TD1 VARCHAR2(2000),
      TD2 VARCHAR2(2000),
      TD3 VARCHAR2(2000),
      TD4 VARCHAR2(2000),
      TD5 VARCHAR2(2000),
      TD6 VARCHAR2(2000),
      TD7 VARCHAR2(2000),
      TD8 VARCHAR2(2000),
      TD9 VARCHAR2(2000));

   TYPE TD_RECORD4 IS RECORD(
      TD1 VARCHAR2(2000),
      TD2 VARCHAR2(2000),
      TD3 VARCHAR2(2000),
      TD4 VARCHAR2(2000),
      TD5 VARCHAR2(2000));

   TYPE ORG_TAB_TYPE IS TABLE OF ORG_TAB INDEX BY BINARY_INTEGER;
   --added by sxy@2009-6-9 begin
   TYPE BG_TAB_TYPE IS TABLE OF BG_TAB INDEX BY BINARY_INTEGER;
   --added by sxy@2009-6-9 end
   TYPE ORGANIZATION_TAB_TYPE IS TABLE OF ORGANIZATION_TAB INDEX BY BINARY_INTEGER;
   TYPE FA_BOOK_TYPE_TAB_TYPE IS TABLE OF FA_BOOK_TYPE_TAB INDEX BY BINARY_INTEGER;
   TYPE TD_REC_TAB_TYPE IS TABLE OF TD_RECORD INDEX BY BINARY_INTEGER;
   TYPE TD_REC_TAB_TYPE2 IS TABLE OF TD_RECORD2 INDEX BY BINARY_INTEGER;
   TYPE TD_REC_TAB_TYPE4 IS TABLE OF TD_RECORD4 INDEX BY BINARY_INTEGER;
   --TYPE td_rec_tab_type3 IS TABLE OF Td_Record3 INDEX BY BINARY_INTEGER;

   --added by Yao.Rong 2009-02-01 begin
   TYPE TXT_TBL IS TABLE OF VARCHAR2(80) INDEX BY VARCHAR2(30);
   --added by Yao.rong 2009-02-01 end

   G_ORG_DATA            ORG_TAB_TYPE;
   G_BUSINESS_GROUP_DATA BG_TAB_TYPE;
   G_INV_ORG_DATA        ORGANIZATION_TAB_TYPE;
   G_FA_BOOK_TYPE_DATA   FA_BOOK_TYPE_TAB_TYPE;
   G_TD_REC_DATA         TD_REC_TAB_TYPE;
   G_TD_REC_DATA2        TD_REC_TAB_TYPE2;
   G_TD_REC_DATA4        TD_REC_TAB_TYPE4;
   --g_td_rec_data3      td_rec_tab_type3;

   --added by Yao.Rong 2009-02-01 begin
   G_TXT_CODE TXT_TBL;
   --added by Yao.rong 2009-02-01 end

   -- ADD BY ABBY.TAO 2015-12-15 BEGIN
   TYPE DOC_SEQUENCE_TYPE IS RECORD(
      DOC_SEQUENCE_VALUE VARCHAR2(100));

   /*==================================================
   Procedure Name :
       Report_Header_Html
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE REPORT_HEADER_HTML(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                X_MSG_COUNT     OUT NOCOPY NUMBER,
                                X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Report_Header_Html';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_REPROT_NAME VARCHAR2(240);
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      CUX_CONC_UTL.LOG_MSG('g_report_type=' || G_REPORT_TYPE);
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
      L_REPROT_NAME := '月末关帐检查表'; -- ABBY.TAO  2015-12-15
      CUX_CONC_UTL.LOG_MSG('l_reprot_name1=' || L_REPROT_NAME);
      /* IF g_report_type = 'POINV' THEN
        l_reprot_name := g_txt_code('POINV_HDR_TXT'); --'库存、采购关帐检查报表';
      ELSIF g_report_type = 'FINHR' THEN
        l_reprot_name := g_txt_code('FINHR_HDR_TXT'); --'应付、应收、资产、薪资和总帐关帐检查报表';
      ELSIF g_report_type = 'SUM' THEN
      
        l_reprot_name := g_txt_code('SUM_HDR_TXT'); --'月末关帐检查总表';
        cux_conc_utl.log_msg('l_reprot_name3=' || l_reprot_name);
      END IF;*/ -- ABBY.TAO  2015-12-15
      HSS_CONC_UTL.OUT_MSG(P_MSG => '<head><title>' || L_REPROT_NAME || '</title>');
      HSS_CONC_UTL.OUT_MSG(P_MSG => '<style> < ! --table .x4 { font-size :10.0pt; text-align :center;white-space :normal;mso-number-format:"\@" }');
      /* Added by Liyuan.Lv start */
      HSS_CONC_UTL.OUT_MSG(P_MSG => ' .x5 { font-size :10.0pt;text-align :center; background :silver; mso-number-format:"\@"}');
      /* Added by Liyuan.Lv end */
      HSS_CONC_UTL.OUT_MSG(P_MSG => ' .x3 { font-size :10.0pt;text-align :center; background :silver;mso-number-format:"\@"}');
      HSS_CONC_UTL.OUT_MSG(P_MSG => ' .x2 { font-size :10.0pt;text-align :center; background :#CCFFCC; mso-number-format:"\@"} ');
      HSS_CONC_UTL.OUT_MSG(P_MSG => ' .default_text {mso-number-format:"\@";} ');
      HSS_CONC_UTL.OUT_MSG(P_MSG => ' .x1 { font-size :10.0pt; text-align :center; background :#FFCC99;mso-number-format:"\@" } --></style></head>');
      HSS_CONC_UTL.OUT_MSG(P_MSG => '<body><table width="800"><tr><td align=center colspan=2 class=x4>' ||
                                    L_REPROT_NAME || '</td></tr>');
      HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr><td class=x4 colspan=2 align="center">===============================================</td></tr>');
      HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr><td class=x4 align="left">' || G_TXT_CODE('PERIOD_FROM') || ': ' ||
                                    G_PERIOD_FROM || '</td><td align="right"> ' ||
                                    G_TXT_CODE('PERIOD_TO') || ': ' || G_PERIOD_TO ||
                                    '  </td></tr>');
      HSS_CONC_UTL.OUT_MSG(P_MSG => '</table>');
   
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END REPORT_HEADER_HTML;

   /*==================================================
   Procedure Name :
       Report_End_Html
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE REPORT_END_HTML(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                             X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                             X_MSG_COUNT     OUT NOCOPY NUMBER,
                             X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Report_Header_Html';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
      HSS_CONC_UTL.OUT_MSG(P_MSG => '</body>');
   
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END REPORT_END_HTML;
   /*==================================================
   Procedure Name :
       Report_Tr_Html
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE REPORT_TR_HTML(P_TR_TYPE IN VARCHAR2,
                            P_TR_REC  IN TD_RECORD) IS
   
   BEGIN
   
      IF P_TR_TYPE = 1 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<table border=1 cellspacing=0 cellpadding=0  width=800 style="BORDER-COLLAPSE: collapse"><tr align="center" bgcolor="#FFCC99" height=25><td nowrap colspan=4 class=x1>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      ELSIF P_TR_TYPE = 2 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x2 height=25><td nowrap>' || P_TR_REC.TD1 ||
                                       '</td><td nowrap>' || P_TR_REC.TD2 ||
                                       '</td><td nowrap colspan=2>' || P_TR_REC.TD3 || '</td></tr>');
      ELSIF P_TR_TYPE = -2 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td >' || P_TR_REC.TD1 ||
                                       '</td><td >' || P_TR_REC.TD2 || '</td><td colspan=2>' ||
                                       P_TR_REC.TD3 || '</td></tr>');
      ELSIF P_TR_TYPE = 3 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td>' || P_TR_REC.TD1 || '</td><td>' ||
                                       P_TR_REC.TD2 || '</td><td class=x5>' || P_TR_REC.TD3 ||
                                       '</td><td>' || P_TR_REC.TD4 || '</td></tr>');
      ELSIF P_TR_TYPE = -3 THEN
         /*hss_conc_utl.out_msg(p_msg => '<tr  class=x4 height=25><td nowrap class=default_text>' || p_tr_rec.td1 || '</td><td nowrap class=default_text>' ||
         p_tr_rec.td2 || '</td><td nowrap class=default_text>' || p_tr_rec.td3 || '</td><td nowrap class=default_text>' ||
         p_tr_rec.td4 || '</td></tr>');*/
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td nowrap style=mso-number-format:"\@">' ||
                                       P_TR_REC.TD1 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD2 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD3 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD4 || '</td></tr>');
      ELSIF P_TR_TYPE = 9 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td width=200 >' || CHR(38) ||
                                       'nbsp;</td><td width=200></td><td width=200></td><td width=200></td></tr>');
      ELSIF P_TR_TYPE = 10 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '</table><br>');
      ELSIF P_TR_TYPE = 11 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25 align="center"><td colspan=4>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      END IF;
   
   END REPORT_TR_HTML;

   /*==================================================
   Procedure Name :
       Report_Tr_Html
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE REPORT_TR_HTML2(P_TR_TYPE IN VARCHAR2,
                             P_TR_REC  IN TD_RECORD2) IS
   
   BEGIN
      IF P_TR_TYPE = 1 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<table border=1 cellspacing=0 cellpadding=0  width=1300 style="BORDER-COLLAPSE: collapse"><tr align="center" bgcolor="#FFCC99" ><td colspan=7 class=x1>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      ELSIF P_TR_TYPE = 2 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x2 height=25><td nowrap>' || P_TR_REC.TD1 ||
                                       '</td><td nowrap>' || P_TR_REC.TD2 ||
                                       '</td><td nowrap colspan=5>' || P_TR_REC.TD3 || '</td></tr>');
      ELSIF P_TR_TYPE = -2 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td >' || P_TR_REC.TD1 ||
                                       '</td><td >' || P_TR_REC.TD2 || '</td><td colspan=5>' ||
                                       P_TR_REC.TD3 || '</td></tr>');
      ELSIF P_TR_TYPE = 3 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td  width=120>' || P_TR_REC.TD1 ||
                                       '</td><td width=260>' || P_TR_REC.TD2 ||
                                       '</td><td width=120 class=x5>' || P_TR_REC.TD3 ||
                                       '</td><td width=30>' || P_TR_REC.TD4 ||
                                       '</td><td width=100>' || P_TR_REC.TD5 ||
                                       '</td><td width=100>' || P_TR_REC.TD6 || '</td><td >' ||
                                       P_TR_REC.TD7 || '</td></tr>');
      ELSIF P_TR_TYPE = -3 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td>' || P_TR_REC.TD1 || '</td><td >' ||
                                       P_TR_REC.TD2 || '</td><td >' || P_TR_REC.TD3 || '</td><td >' ||
                                       P_TR_REC.TD4 || '</td><td >' || P_TR_REC.TD5 ||
                                       '</td><td align="right" >' || P_TR_REC.TD6 || '</td><td >' ||
                                       P_TR_REC.TD7 || '</td></tr>');
      
      ELSIF P_TR_TYPE = 4 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<table border=1 cellspacing=0 cellpadding=0  width=800 style="BORDER-COLLAPSE: collapse"><tr align="center" bgcolor="#FFCC99" ><td colspan=6 class=x1>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      ELSIF P_TR_TYPE = 5 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td rowspan=2>' || P_TR_REC.TD1 ||
                                       '</td><td rowspan=2>' || P_TR_REC.TD2 ||
                                       '</td><td  rowspan=2>' || P_TR_REC.TD3 ||
                                       '</td><td rowspan=2>' || P_TR_REC.TD4 ||
                                       '</td><td  colspan=2>' || P_TR_REC.TD5 || '</td></tr>');
      ELSIF P_TR_TYPE = 6 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td >' || P_TR_REC.TD1 ||
                                       '</td><td >' || P_TR_REC.TD2 || '</td></tr>');
      ELSIF P_TR_TYPE = 7 THEN
         IF P_TR_REC.TD4 = 'ALL' THEN
            HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td>' || P_TR_REC.TD1 || '</td><td >' ||
                                          P_TR_REC.TD2 || '</td><td>' || P_TR_REC.TD3 ||
                                          '</td><td >' || P_TR_REC.TD4 || '</td><td  class=x3>' ||
                                          P_TR_REC.TD5 || '</td><td >' || P_TR_REC.TD6 ||
                                          '</td></tr>');
         ELSE
            HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td>' || P_TR_REC.TD1 || '</td><td >' ||
                                          P_TR_REC.TD2 || '</td><td >' || P_TR_REC.TD3 ||
                                          '</td><td >' || P_TR_REC.TD4 || '</td><td >' ||
                                          P_TR_REC.TD5 || '</td><td >' || P_TR_REC.TD6 ||
                                          '</td></tr>');
         END IF;
      ELSIF P_TR_TYPE = 8 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x2 height=25><td  colspan=2>' || P_TR_REC.TD1 ||
                                       '</td><td colspan=4>' || P_TR_REC.TD2 || '</td></tr>');
      
      ELSIF P_TR_TYPE = 9 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr align="center" height=25><td colspan=6>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      
         /*ELSIF p_tr_type = 11 THEN
         hss_conc_utl.out_msg(p_msg => '<tr height=25 align="center"><td colspan=4>' || p_tr_rec.td1 || '</td></tr>');*/
      END IF;
   
   END REPORT_TR_HTML2;

   /*==================================================
   Procedure Name :
       Report_Tr_Html3
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE REPORT_TR_HTML3(P_TR_TYPE   IN VARCHAR2,
                             P_TR_REC    IN TD_RECORD3,
                             P_REC_COUNT IN NUMBER DEFAULT NULL) IS
   
   BEGIN
   
      IF P_TR_TYPE = 11 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<table border=1 cellspacing=0 cellpadding=0  width=800 style="BORDER-COLLAPSE: collapse"><tr align="center" bgcolor="#FFCC99" height=25><td colspan=9 class=x1>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      ELSIF P_TR_TYPE = 12 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25 class=x2><td class=x2 >' || P_TR_REC.TD1 ||
                                       '</td><td class=x2 colspan=5>' || P_TR_REC.TD2 ||
                                       '</td><td class=x2 colspan=2>' || P_TR_REC.TD3 ||
                                       '</td><td class=x2 >' || P_TR_REC.TD4 || '</td></tr>');
      ELSIF P_TR_TYPE = 13 THEN
      
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td rowspan=2 class=x3>' || P_TR_REC.TD1 ||
                                       '</td><td rowspan=2 class=x3>' || P_TR_REC.TD2 ||
                                       '</td><td rowspan=2 class=x3>' || P_TR_REC.TD3 ||
                                       '</td><td colspan=2 class=x3>' || P_TR_REC.TD4 ||
                                       '</td><td colspan=2 class=x3>' || P_TR_REC.TD5 ||
                                       '</td><td colspan=2 class=x3>' || P_TR_REC.TD6 ||
                                       '</td></tr>');
      ELSIF P_TR_TYPE = 14 THEN
      
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td rowspan=' || P_REC_COUNT || ' class=x4>' ||
                                       P_TR_REC.TD1 || '</td><td class=x4>' || P_TR_REC.TD2 ||
                                       '</td><td class=x4>' || P_TR_REC.TD3 || '</td><td class=x4>' ||
                                       P_TR_REC.TD4 || '</td><td class=x4>' || P_TR_REC.TD5 ||
                                       '</td><td class=x4>' || P_TR_REC.TD6 || '</td><td class=x4>' ||
                                       P_TR_REC.TD7 || '</td><td class=x4>' || P_TR_REC.TD8 ||
                                       '</td><td class=x4>' || P_TR_REC.TD9 || '</td></tr>');
      ELSIF P_TR_TYPE = 15 THEN
      
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td class=x4>' || P_TR_REC.TD2 ||
                                       '</td><td class=x4>' || P_TR_REC.TD3 || '</td><td class=x4>' ||
                                       P_TR_REC.TD4 || '</td><td class=x4>' || P_TR_REC.TD5 ||
                                       '</td><td class=x4>' || P_TR_REC.TD6 || '</td><td class=x4>' ||
                                       P_TR_REC.TD7 || '</td><td class=x4>' || P_TR_REC.TD8 ||
                                       '</td><td class=x4>' || P_TR_REC.TD9 || '</td></tr>');
      ELSIF P_TR_TYPE = 16 THEN
      
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td  class=x3>' || P_TR_REC.TD1 ||
                                       '</td><td  class=x3>' || P_TR_REC.TD2 ||
                                       '</td><td  class=x3>' || P_TR_REC.TD3 ||
                                       '</td><td  class=x3>' || P_TR_REC.TD4 ||
                                       '</td><td  class=x3>' || P_TR_REC.TD5 ||
                                       '</td><td  class=x3>' || P_TR_REC.TD6 || '</td></tr>');
      ELSIF P_TR_TYPE = 17 THEN
      
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25 align="center"><td>' || P_TR_REC.TD1 ||
                                       '</td><td colspan=8>' || P_TR_REC.TD2 || '</td></tr>');
      END IF;
   
   END REPORT_TR_HTML3;

   /*==================================================
   Procedure Name :
       Report_Tr_Html
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE REPORT_TR_HTML4(P_TR_TYPE IN VARCHAR2,
                             P_TR_REC  IN TD_RECORD4) IS
   
   BEGIN
   
      IF P_TR_TYPE = 1 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<table border=1 cellspacing=0 cellpadding=0  width=800 style="BORDER-COLLAPSE: collapse"><tr align="center" bgcolor="#FFCC99" height=25><td nowrap colspan=5 class=x1>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      ELSIF P_TR_TYPE = 2 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x2 height=25><td nowrap>' || P_TR_REC.TD1 ||
                                       '</td><td nowrap>' || P_TR_REC.TD2 ||
                                       '</td><td nowrap colspan=2>' || P_TR_REC.TD3 || '</td></tr>');
      ELSIF P_TR_TYPE = -2 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td >' || P_TR_REC.TD1 ||
                                       '</td><td >' || P_TR_REC.TD2 || '</td><td colspan=2>' ||
                                       P_TR_REC.TD3 || '</td></tr>');
      ELSIF P_TR_TYPE = 3 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td>' || P_TR_REC.TD1 || '</td><td>' ||
                                       P_TR_REC.TD2 || '</td><td class=x5>' || P_TR_REC.TD3 ||
                                       '</td><td>' || P_TR_REC.TD4 || '</td></tr>');
      ELSIF P_TR_TYPE = 4 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td>' || P_TR_REC.TD1 || '</td><td>' ||
                                       P_TR_REC.TD2 || '</td><td class=x5>' || P_TR_REC.TD3 ||
                                       '</td><td>' || P_TR_REC.TD4 || '</td><td>' || P_TR_REC.TD5 ||
                                       '</td></tr>');
      ELSIF P_TR_TYPE = -3 THEN
         /*hss_conc_utl.out_msg(p_msg => '<tr  class=x4 height=25><td nowrap class=default_text>' || p_tr_rec.td1 || '</td><td nowrap class=default_text>' ||
         p_tr_rec.td2 || '</td><td nowrap class=default_text>' || p_tr_rec.td3 || '</td><td nowrap class=default_text>' ||
         p_tr_rec.td4 || '</td></tr>');*/
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td nowrap style=mso-number-format:"\@">' ||
                                       P_TR_REC.TD1 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD2 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD3 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD4 || '</td></tr>');
      ELSIF P_TR_TYPE = -4 THEN
         /*hss_conc_utl.out_msg(p_msg => '<tr  class=x4 height=25><td nowrap class=default_text>' || p_tr_rec.td1 || '</td><td nowrap class=default_text>' ||
         p_tr_rec.td2 || '</td><td nowrap class=default_text>' || p_tr_rec.td3 || '</td><td nowrap class=default_text>' ||
         p_tr_rec.td4 || '</td></tr>');*/
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td nowrap style=mso-number-format:"\@">' ||
                                       P_TR_REC.TD1 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD2 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD3 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD4 || '</td><td nowrap class=default_text>' ||
                                       P_TR_REC.TD5 || '</td></tr>');
      ELSIF P_TR_TYPE = 9 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25><td width=200 >' || CHR(38) ||
                                       'nbsp;</td><td width=200></td><td width=200></td><td width=200></td></tr>');
      ELSIF P_TR_TYPE = 10 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '</table><br>');
      ELSIF P_TR_TYPE = 11 THEN
         HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr height=25 align="center"><td colspan=4>' ||
                                       P_TR_REC.TD1 || '</td></tr>');
      END IF;
   
   END REPORT_TR_HTML4;
   ---------------------------------------------------
   -- Log Msg
   ---------------------------------------------------
   PROCEDURE LOG_MSG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.LOG, P_MSG);
   END LOG_MSG;
   /*==================================================
   Function Name :
       Get_Ou_Name
   Description:
       This procedure is get po name for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION GET_OU_NAME(P_ORG_ID IN NUMBER) RETURN VARCHAR2 IS
      L_NAME VARCHAR2(240);
   BEGIN
      SELECT HOU.NAME
        INTO L_NAME
        FROM HR_ORGANIZATION_UNITS HOU
       WHERE HOU.ORGANIZATION_ID = P_ORG_ID;
      RETURN L_NAME;
   EXCEPTION
      WHEN OTHERS THEN
         RETURN NULL;
      
   END GET_OU_NAME;

   FUNCTION GET_AR_INTERFACE_ERR(P_INTERFACE_ID IN NUMBER) RETURN VARCHAR2 IS
      L_RETVAL VARCHAR2(2000);
   BEGIN
      FOR REC_I IN (SELECT R.MESSAGE_TEXT
                      FROM RA_INTERFACE_ERRORS_ALL R
                     WHERE R.INTERFACE_LINE_ID = P_INTERFACE_ID)
      LOOP
         L_RETVAL := L_RETVAL || ' ' || REC_I.MESSAGE_TEXT;
      END LOOP;
      RETURN L_RETVAL;
   END;

   /*==================================================
   Function Name :
       Get_Ou_Name
   Description:
       This procedure is get po name for check:
   
   Argument:
         p_org_id
   History:
       1.00  2009-06-09  hand  Creation
   ==================================================*/
   FUNCTION GET_BG_NAME(P_BG_ID IN NUMBER) RETURN VARCHAR2 IS
      L_NAME VARCHAR2(240);
   BEGIN
      SELECT BG.NAME
        INTO L_NAME
        FROM PER_BUSINESS_GROUPS BG
       WHERE BG.BUSINESS_GROUP_ID = P_BG_ID;
      RETURN L_NAME;
   EXCEPTION
      WHEN OTHERS THEN
         RETURN NULL;
   END GET_BG_NAME;

   /*==================================================
   Function Name :
       Get_GL_Remain
   Description:
       This procedure is get gl account remain for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE GET_GL_REMAIN(P_INIT_MSG_LIST  IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                           P_COMMIT         IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                           X_RETURN_STATUS  OUT NOCOPY VARCHAR2,
                           X_MSG_COUNT      OUT NOCOPY NUMBER,
                           X_MSG_DATA       OUT NOCOPY VARCHAR2,
                           P_SEGMENT3       IN VARCHAR2,
                           P_CURRENCY_CODE  IN VARCHAR2,
                           P_PERIOD_NAME    IN VARCHAR2,
                           P_SET_OF_BOOK_ID IN NUMBER,
                           X_GL_BAL         OUT NOCOPY NUMBER,
                           X_GL_BAL_ORIG    OUT NOCOPY NUMBER) IS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Get_GL_Remain';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '获取帐户余额开始');
      END IF;
   
      SELECT SUM((NVL(GB.BEGIN_BALANCE_DR, 0) - NVL(GB.BEGIN_BALANCE_CR, 0)) +
                 (NVL(GB.PERIOD_NET_DR, 0) - NVL(GB.PERIOD_NET_CR, 0))) YTD,
             SUM(DECODE(GB.CURRENCY_CODE,
                        P_CURRENCY_CODE,
                        (NVL(GB.BEGIN_BALANCE_DR, 0) - NVL(GB.BEGIN_BALANCE_CR, 0)) +
                        (NVL(GB.PERIOD_NET_DR, 0) - NVL(GB.PERIOD_NET_CR, 0)),
                        (NVL(GB.BEGIN_BALANCE_DR_BEQ, 0) - NVL(GB.BEGIN_BALANCE_CR_BEQ, 0)) +
                        (NVL(GB.PERIOD_NET_DR_BEQ, 0) - NVL(GB.PERIOD_NET_CR_BEQ, 0)))) YTD_BEQ
        INTO X_GL_BAL,
             X_GL_BAL_ORIG
        FROM GL_BALANCES          GB,
             GL_CODE_COMBINATIONS GCC
       WHERE GB.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
            --AND GB.SET_OF_BOOKS_ID = P_SET_OF_BOOK_ID         --delete by Chen.nan 2011.03.14
         AND GB.LEDGER_ID = P_SET_OF_BOOK_ID --add by Chen.nan 2011.03.14
         AND GCC.SEGMENT3 = P_SEGMENT3
         AND GB.CURRENCY_CODE = P_CURRENCY_CODE
         AND GB.TEMPLATE_ID IS NULL
         AND GB.PERIOD_NAME = P_PERIOD_NAME;
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '获取帐户余额结束');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      
   END GET_GL_REMAIN;

   /*==================================================
   Program Name:
       get_trx_inv_value
   Description:
       Get transaction account value,
       only get account_line_type =1
   
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION GET_TRX_INV_VALUE(P_TRANSACTION_ID IN NUMBER) RETURN NUMBER AS
      L_INV_VALUATION       NUMBER;
      L_TRANSACTION_VALUE_1 NUMBER;
      L_TRANSACTION_VALUE_2 NUMBER;
   BEGIN
      --Get 'transfer out' transaction value
      SELECT SUM(NVL(MTA.BASE_TRANSACTION_VALUE, 0))
        INTO L_TRANSACTION_VALUE_1
        FROM MTL_TRANSACTION_ACCOUNTS  MTA,
             MTL_MATERIAL_TRANSACTIONS MMT
       WHERE MTA.ACCOUNTING_LINE_TYPE = 1 -- inventory
         AND (MTA.PRIMARY_QUANTITY = MMT.PRIMARY_QUANTITY OR MMT.TRANSACTION_ACTION_ID = 24)
         AND MTA.TRANSACTION_ID = MMT.TRANSACTION_ID
         AND MMT.TRANSACTION_ID = P_TRANSACTION_ID
         AND MMT.TRANSACTION_TYPE_ID <> 25;
   
      --Get 'transfer in' transaction value
      SELECT SUM(NVL(MTA.BASE_TRANSACTION_VALUE, 0))
        INTO L_TRANSACTION_VALUE_2
        FROM MTL_MATERIAL_TRANSACTIONS MMT,
             MTL_TRANSACTION_ACCOUNTS  MTA
       WHERE MTA.ACCOUNTING_LINE_TYPE = 1 -- inventory
         AND MTA.PRIMARY_QUANTITY <> MMT.PRIMARY_QUANTITY
         AND MTA.TRANSACTION_ID = MMT.TRANSACTION_ID
         AND MMT.TRANSFER_TRANSACTION_ID = P_TRANSACTION_ID
         AND MMT.TRANSACTION_ACTION_ID IN (1, 2, 3, 5, 28, 55);
   
      L_INV_VALUATION := NVL(L_TRANSACTION_VALUE_1, 0) + NVL(L_TRANSACTION_VALUE_2, 0);
   
      RETURN L_INV_VALUATION;
   
   END GET_TRX_INV_VALUE;
   /*==================================================
   Function Name :
       Check_Po_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_PO_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.PO
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.PO
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_PO_FLAG;

   /*==================================================
   Function Name :
       Check_Pa_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_PA_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.PA
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.PA
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_PA_FLAG;
   /*==================================================
   Function Name :
       Check_Inv_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_INV_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.INV
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.INV
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_INV_FLAG;

   -- 库存组织 传送总账参数检查
   FUNCTION CHECK_INV_TRANSFER_GL_FLAG(P_ORGANIZATION_ID IN NUMBER) RETURN BOOLEAN IS
      L_NUM NUMBER;
   BEGIN
      -- 库存组织 传送总账 这个参数标记为 是 时，返回 TRUE;
      SELECT COUNT(*)
        INTO L_NUM
        FROM DUAL
       WHERE EXISTS (SELECT 1
                FROM MTL_PARAMETERS MP
               WHERE MP.GENERAL_LEDGER_UPDATE_CODE = 1
                 AND MP.ORGANIZATION_ID = P_ORGANIZATION_ID);
      IF L_NUM = 1 THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   END;

   /*==================================================
   Function Name :
       Check_Ap_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_AP_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.AP
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.AP
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_AP_FLAG;

   /*==================================================
   Function Name :
       Check_Ar_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_AR_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.AR
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.AR
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_AR_FLAG;

   /*==================================================
   Function Name :
       Check_Fa_Flag
   Description:
       This procedure is check fa flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_FA_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.FA
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.FA
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_FA_FLAG;

   /*==================================================
   Function Name :
       Get_Fa_Ou
   Description:
       This procedure is get fa ou for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION GET_FA_OU(P_BOOK_TYPE_CODE IN VARCHAR2) RETURN NUMBER IS
      L_ORG_ID NUMBER;
   BEGIN
      RETURN G_ORG_ID;
      /*   SELECT
      FROM fa_book_controls fbc
      WHERE fbc.book_type_code=p_book_type_code;*/
   
      RETURN L_ORG_ID;
   EXCEPTION
      WHEN OTHERS THEN
         RETURN NULL;
      
   END GET_FA_OU;

   /*==================================================
   Function Name :
       Check_Gl_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_GL_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.GL
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.GL
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_GL_FLAG;

   /*==================================================
   Function Name :
       Check_Hr_Flag
   Description:
       This procedure is check hr flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_HR_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.HR
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.HR
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_HR_FLAG;

   /*==================================================
   Function Name :
       Check_Wip_Flag
   Description:
       This procedure is check po flag for check:
   
   Argument:
         p_org_id
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION CHECK_WIP_FLAG(P_ORG_ID IN NUMBER) RETURN BOOLEAN IS
      L_FLAG VARCHAR2(3);
   BEGIN
      IF G_CHECK_ALL_SOB = 'Y' THEN
         SELECT HMP.WIP
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID IS NULL;
      ELSE
         SELECT HMP.WIP
           INTO L_FLAG
           FROM HSS_MONTH_END_PARAMS_ALL HMP
          WHERE HMP.ORG_ID = P_ORG_ID;
      END IF;
      IF NVL(L_FLAG, 'N') = 'Y' THEN
         RETURN TRUE;
      ELSE
         RETURN FALSE;
      END IF;
   
   EXCEPTION
      WHEN OTHERS THEN
         RETURN FALSE;
      
   END CHECK_WIP_FLAG;
   /*==================================================
   Procedure Name :
       Get_Period_Date
   Description:
       This procedure is get period date:
   
   Argument:
       P_appl_short_name    :
       P_organization_id    :
       P_period_name        :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE GET_PERIOD_DATE(P_APPL_SHORT_NAME IN VARCHAR2,
                             P_ORGANIZATION_ID IN NUMBER DEFAULT NULL,
                             P_BOOK_TYPE_CODE  IN VARCHAR2 DEFAULT NULL,
                             X_START_DATE      OUT DATE,
                             X_END_DATE        OUT DATE) AS
   BEGIN
   
      IF P_APPL_SHORT_NAME IN ('AR', 'SQLAP', 'SQLGL', 'PO') THEN
      
         SELECT MIN(P.START_DATE),
                MAX(P.END_DATE)
           INTO X_START_DATE,
                X_END_DATE
           FROM GL_PERIOD_STATUSES P,
                FND_APPLICATION    FA
          WHERE P.APPLICATION_ID = FA.APPLICATION_ID
            AND FA.APPLICATION_SHORT_NAME = P_APPL_SHORT_NAME
            AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
               /* Begin: Edit by Liqiang.Wan @2012/09/21 To fix */
            AND UPPER(P.PERIOD_NAME) IN (UPPER(G_PERIOD_FROM), UPPER(G_PERIOD_TO));
         /* End: Edit by Liqiang.Wan @2012/09/21 */
      ELSIF P_APPL_SHORT_NAME = 'INV' THEN
         SELECT MIN(T.PERIOD_START_DATE),
                MAX(T.SCHEDULE_CLOSE_DATE)
           INTO X_START_DATE,
                X_END_DATE
           FROM INV.ORG_ACCT_PERIODS T
         /* Begin: Edit by Liqiang.Wan @2012/09/21 To fix */
          WHERE UPPER(T.PERIOD_NAME) IN (UPPER(G_PERIOD_FROM), UPPER(G_PERIOD_TO))
               /* End: Edit by Liqiang.Wan @2012/09/21 */
            AND T.ORGANIZATION_ID = P_ORGANIZATION_ID;
      ELSIF P_APPL_SHORT_NAME = 'OFA' THEN
         SELECT MIN(T.CALENDAR_PERIOD_OPEN_DATE),
                MAX(T.CALENDAR_PERIOD_CLOSE_DATE)
           INTO X_START_DATE,
                X_END_DATE
           FROM FA_DEPRN_PERIODS T
         /* Begin: Edit by Liqiang.Wan @2012/09/21 To fix */
          WHERE UPPER(T.PERIOD_NAME) IN (UPPER(G_PERIOD_FROM), UPPER(G_PERIOD_TO))
               /* End: Edit by Liqiang.Wan @2012/09/21 */
            AND T.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE;
      
      END IF;
   EXCEPTION
      WHEN OTHERS THEN
         X_START_DATE := SYSDATE;
         X_END_DATE   := SYSDATE;
   END GET_PERIOD_DATE;
   /*==================================================
   Procedure Name :
       Check_Init
   Description:
       This procedure is create temp data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
       2.00  2017-07-03  paolo.he  jira-ERP-395
   ==================================================*/
   PROCEDURE CHECK_INIT(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                        P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                        X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                        X_MSG_COUNT     OUT NOCOPY NUMBER,
                        X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
   
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Init';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
   
      --added by Yao.Rong 2009-02-01 begin
      CURSOR L_C_TXT IS
         SELECT LOOKUP_CODE,
                MEANING
           FROM FND_LOOKUP_VALUES_VL
          WHERE LOOKUP_TYPE = 'HSS_ME_CHK_CODE';
      --added by Yao.Rong 2009-02-31 end
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始关帐检查初始化');
      END IF;
   
      --added by Yao.Rong 2009-02-01 begin
      --load the text which to be printed
      FOR REC IN L_C_TXT
      LOOP
         G_TXT_CODE(REC.LOOKUP_CODE) := REC.MEANING;
      END LOOP;
      --added by Yao.Rong 2009-02-31 end
   
      IF (G_REPORT_TYPE = 'CST') THEN
         /***********************************
          库存、采购关帐检查报表
          检查所属的ORG_ID
          检查职责分配的库存组织
          《库存、采购关帐检查报表》分配给库存职责，库存模块显示职责分配的库存组织关帐检查情况
         ************************************/
         G_ORG_DATA(1).ORG_ID := G_ORG_ID;
         G_ORG_DATA(1).ORG_NAME := GET_OU_NAME(G_ORG_ID);
      
         I := 1;
         FOR REC_INV_ORG IN (SELECT OA.ORGANIZATION_ID,
                                    OOD.ORGANIZATION_NAME,
                                    G_ORG_ID OPERATING_UNIT
                               FROM ORG_ACCESS                   OA,
                                    ORG_ORGANIZATION_DEFINITIONS OOD
                              WHERE OA.RESPONSIBILITY_ID = FND_GLOBAL.RESP_ID
                                AND OA.RESP_APPLICATION_ID = FND_GLOBAL.RESP_APPL_ID
                                AND NVL(OA.DISABLE_DATE, SYSDATE) >= SYSDATE
                                AND OA.ORGANIZATION_ID = OOD.ORGANIZATION_ID)
         LOOP
            G_INV_ORG_DATA(I).ORGANIZATION_ID := REC_INV_ORG.ORGANIZATION_ID;
            G_INV_ORG_DATA(I).OPERATING_UNIT := REC_INV_ORG.OPERATING_UNIT;
            G_INV_ORG_DATA(I).ORGANIZATION_NAME := REC_INV_ORG.ORGANIZATION_NAME;
            I := I + 1;
         END LOOP;
      ELSIF (G_REPORT_TYPE = 'FINHR') THEN
         /***********************************
         应付、应收、资产、薪资和总帐关帐检查报表
         应付模块、应收模块、薪资模块和总帐模块显示该职责关联的经营单位关帐检查情况
         资产模块显示该职责分配的Profile“安全配置文件”控制的资产帐簿关帐检查情况
         ************************************/
         G_ORG_DATA(1).ORG_ID := G_ORG_ID;
         G_ORG_DATA(1).ORG_NAME := GET_OU_NAME(G_ORG_ID);
         --added by sxy@2009-6-9 begin
         G_BUSINESS_GROUP_DATA(1).BUSINESS_GROUP_ID := G_BUSINESS_GROUP_ID;
         G_BUSINESS_GROUP_DATA(1).BUSINESS_NAME := GET_BG_NAME(G_BUSINESS_GROUP_ID);
         --added by sxy@2009-6-9 end
         I := 1;
         /***********************************
         Profile“安全配置文件   fnd_profile.get('FA_SECURITY_PROFILE_ID', l_security_profile_id);
         系统VPD限制 fa_Book_Controls表
         所有数据 fa.fa_Book_Controls
         ************************************/
         FOR REC_FA_BOOK_TYPE IN (SELECT FBC.BOOK_TYPE_CODE
                                    FROM FA_BOOK_CONTROLS      FBC,
                                         PER_SECURITY_PROFILES PSP
                                   WHERE (FBC.SET_OF_BOOKS_ID = G_SOB_ID)
                                     AND FBC.INITIAL_DATE < SYSDATE
                                     AND FBC.ORG_ID = PSP.ORGANIZATION_ID
                                     AND PSP.SECURITY_PROFILE_ID =
                                         FND_PROFILE.VALUE('FA_SECURITY_PROFILE_ID')
                                        /* jira-ERP-395 s */
                                     AND NVL(FBC.DATE_INEFFECTIVE, SYSDATE + 1) > SYSDATE)
         /* jira-ERP-395 e */
         LOOP
            G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE := REC_FA_BOOK_TYPE.BOOK_TYPE_CODE;
            G_FA_BOOK_TYPE_DATA(I).OPERATING_UNIT := GET_FA_OU(REC_FA_BOOK_TYPE.BOOK_TYPE_CODE);
            I := I + 1;
         END LOOP;
      ELSIF (G_REPORT_TYPE = 'SUM') THEN
      
         /*********************************
         汇总关帐检查，检查所有帐簿
         **********************************/
         IF G_CHECK_ALL_SOB = 'Y' THEN
            G_SOB_ID := NULL;
         END IF;
         /*********************************
         采购模块显示该职责分配帐簿所属的所有经营单位关帐检查情况
         应付模块、应收、薪资模块和总帐模块显示该职责分配帐簿所属的经营单位关帐检查情况
         资产模块显示该职责分配帐簿关联的所有资产帐簿关帐检查情况
         库存模块查显示该职责分配帐簿关联的所有库存组织关帐检查情况
         **********************************/
         I := 1;
         FOR REC_ORG IN (SELECT HOU.ORGANIZATION_ID ORG_ID,
                                HOU.NAME            ORG_NAME
                           FROM HR_OPERATING_UNITS HOU
                          WHERE (HOU.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                            AND HOU.DATE_FROM < SYSDATE
                            AND (HOU.DATE_TO IS NULL OR HOU.DATE_TO >= TRUNC(SYSDATE)))
         LOOP
            G_ORG_DATA(I).ORG_ID := REC_ORG.ORG_ID;
            G_ORG_DATA(I).ORG_NAME := REC_ORG.ORG_NAME;
            I := I + 1;
            LOG_MSG('org_id:' || REC_ORG.ORG_ID);
         END LOOP;
      
         -- begin of modification by jasper.tian @ 2012-01-16
         --added by sxy@2009-6-9 begin
         /*
         i := 1;
         FOR rec_bg IN (SELECT bg.business_group_id
                              ,bg.name
                        FROM   per_business_groups bg
                        WHERE  EXISTS (SELECT 1
                                FROM   hr_operating_units ou
                                WHERE  ou.business_group_id = bg.business_group_id)) LOOP
             g_business_group_data(i).business_group_id := rec_bg.business_group_id;
             g_business_group_data(i).business_name := rec_bg.name;
             i := i + 1;
         END LOOP;
         */
         --added by sxy@2009-6-9 end
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            SELECT PBG.BUSINESS_GROUP_ID,
                   PBG.NAME
              INTO G_BUSINESS_GROUP_DATA(I).BUSINESS_GROUP_ID,
                   G_BUSINESS_GROUP_DATA(I).BUSINESS_NAME
              FROM HR_OPERATING_UNITS  HOU,
                   PER_BUSINESS_GROUPS PBG
             WHERE HOU.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID
               AND PBG.BUSINESS_GROUP_ID = HOU.BUSINESS_GROUP_ID;
         END LOOP;
         -- end of modification by jasper.tian @ 2012-01-16
      
         I := 1;
         FOR REC_FA_BOOK_TYPE IN (SELECT FBC.BOOK_TYPE_CODE
                                    FROM FA.FA_BOOK_CONTROLS FBC
                                   WHERE (FBC.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                     AND FBC.INITIAL_DATE < SYSDATE
                                        /* jira-ERP-395 s */
                                     AND NVL(FBC.DATE_INEFFECTIVE, SYSDATE + 1) > SYSDATE)
         /* jira-ERP-395 e */
         LOOP
            G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE := REC_FA_BOOK_TYPE.BOOK_TYPE_CODE;
            G_FA_BOOK_TYPE_DATA(I).OPERATING_UNIT := GET_FA_OU(REC_FA_BOOK_TYPE.BOOK_TYPE_CODE);
            I := I + 1;
         END LOOP;
      
         I := 1;
         FOR REC_INV_ORG IN (SELECT OOD.ORGANIZATION_ID,
                                    OOD.ORGANIZATION_NAME,
                                    OOD.OPERATING_UNIT
                               FROM ORG_ORGANIZATION_DEFINITIONS OOD
                              WHERE (OOD.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                AND NVL(OOD.DISABLE_DATE, SYSDATE) >= SYSDATE)
         LOOP
            G_INV_ORG_DATA(I).ORGANIZATION_ID := REC_INV_ORG.ORGANIZATION_ID;
            G_INV_ORG_DATA(I).ORGANIZATION_NAME := REC_INV_ORG.ORGANIZATION_NAME;
            G_INV_ORG_DATA(I).OPERATING_UNIT := REC_INV_ORG.OPERATING_UNIT;
            I := I + 1;
         END LOOP;
      
         /* fnd_file.put_line(fnd_file.log,'|||||||||||||||||||||||||||||||||||||||||||');
         fnd_file.put_line(fnd_file.log,'g_check_all_sob = ' || g_check_all_sob);
         fnd_file.put_line(fnd_file.log,'g_sob_id = ' || g_sob_id);
         fnd_file.put_line(fnd_file.log,'g_inv_org_data.count = ' || g_inv_org_data.count);
         fnd_file.put_line(fnd_file.log,'|||||||||||||||||||||||||||||||||||||||||||');*/
      
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_INIT;
   /*==================================================
   Procedure Name :
       Check_Po_Rcv
   Description:
       This procedure is check po pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_PO_RCV(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT     OUT NOCOPY NUMBER,
                          X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
   
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      CURSOR RCV_PENDING(P_ORG_ID NUMBER) IS
         SELECT PHA.SEGMENT1 PO_NO,
                PHL.LINE_NUM,
                HE.FULL_NAME,
                TO_CHAR(RTI.TRANSACTION_DATE, 'YYYY-MM-DD')
           FROM RCV_TRANSACTIONS_INTERFACE   RTI,
                PO_HEADERS_ALL               PHA,
                PO_LINES_ALL                 PHL,
                HR_EMPLOYEES                 HE,
                ORG_ORGANIZATION_DEFINITIONS OOD
          WHERE RTI.PO_HEADER_ID = PHA.PO_HEADER_ID
            AND RTI.PO_LINE_ID = PHL.PO_LINE_ID
            AND PHA.AGENT_ID = HE.EMPLOYEE_ID(+)
            AND RTI.TO_ORGANIZATION_ID = OOD.ORGANIZATION_ID
            AND OOD.OPERATING_UNIT = P_ORG_ID
            AND TRUNC(RTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE;
   
      CURSOR GL_TRANSFER(P_ORGANIZATION_ID NUMBER) IS
         SELECT G_TXT_CODE('RCV_TRANSACTION') SOURCE_NAME,
                FLV.MEANING TRANSACTION_TYPE,
                RT.TRANSACTION_ID,
                TO_CHAR(RT.TRANSACTION_DATE, 'YYYY-MM-DD')
           FROM XLA.XLA_TRANSACTION_ENTITIES XTE,
                XLA.XLA_EVENTS               XE,
                XLA.XLA_AE_HEADERS           XAE,
                RCV_TRANSACTIONS             RT,
                FND_LOOKUP_VALUES_VL         FLV
          WHERE XE.ENTITY_ID = XTE.ENTITY_ID
            AND XE.APPLICATION_ID = XTE.APPLICATION_ID
            AND XAE.ENTITY_ID(+) = XTE.ENTITY_ID
            AND XAE.APPLICATION_ID(+) = XTE.APPLICATION_ID
            AND XTE.ENTITY_CODE = 'RCV_ACCOUNTING_EVENTS'
            AND NVL(XTE.SOURCE_ID_INT_1, -99) = RT.TRANSACTION_ID
            AND RT.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND FLV.LOOKUP_TYPE = 'RCV TRANSACTION TYPE'
            AND FLV.LOOKUP_CODE = RT.TRANSACTION_TYPE
            AND NVL(XAE.GL_TRANSFER_STATUS_CODE, 'N') <> 'Y'
            AND TRUNC(RT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
          ORDER BY XTE.CREATION_DATE DESC;
   
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Po_Rcv';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
   
      L_FIRST_HTML_FLAG VARCHAR2(1) := 'Y';
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始采购关帐检查');
      END IF;
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'PO',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('PO_PENDING_TRX'); --'采购接收待定检查报表';
      -- report_tr_html(1, l_record);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         IF L_FIRST_HTML_FLAG = 'Y' THEN
            REPORT_TR_HTML(1, L_RECORD);
            L_FIRST_HTML_FLAG := 'N';
         END IF;
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_PO_PERIOD_FAILURE'); --'获取采购会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_PO_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               IF L_FIRST_HTML_FLAG = 'Y' THEN
                  REPORT_TR_HTML(1, L_RECORD);
                  L_FIRST_HTML_FLAG := 'N';
               END IF;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('PO_PENDING_TRX_COUNT'); --'待定采购接收行数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               OPEN RCV_PENDING(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH RCV_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE RCV_PENDING;
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PO_PENDING_TRX_REMARK_CONTEXT'); --'请在接收事务处理状态汇总界面删除待定记录,并重新采购接收';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('PO_NUM'); --'采购订单编号';
                  L_RECORD.TD2 := G_TXT_CODE('PO_LINE_NUM'); --'采购订单行号';
                  L_RECORD.TD3 := G_TXT_CODE('BUYER'); --'采购员';
                  L_RECORD.TD4 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      -----------------------------------------------------------------------------
      ----接收事务处理未过账检查报表  add by ye.liu
      -----------------------------------------------------------------------------
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('PO_PENDING_GL_TRANSFER'); --'接收事务处理未过账检查报表';
      --report_tr_html(1, l_record);
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_INV_TRANSFER_GL_FLAG(G_INV_ORG_DATA(I).ORGANIZATION_ID) THEN
            -- abby.tao 2015-12-28
            IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
               IF L_FIRST_HTML_FLAG = 'Y' THEN
                  REPORT_TR_HTML(1, L_RECORD);
                  L_FIRST_HTML_FLAG := 'N';
               END IF;
               GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                               P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                               X_START_DATE      => L_START_DATE,
                               X_END_DATE        => L_END_DATE);
            
               IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
                  L_RECORD.TD2 := G_TXT_CODE('UNTRANSFERED_TRX_COUNT'); --'未过帐库存事务数';
                  L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
                  REPORT_TR_HTML(2, L_RECORD);
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
                  L_RECORD.TD2 := 'X';
                  L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
                  REPORT_TR_HTML(-2, L_RECORD);
               ELSE
                  G_TD_REC_DATA.DELETE;
                  OPEN GL_TRANSFER(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
                  FETCH GL_TRANSFER BULK COLLECT
                     INTO G_TD_REC_DATA;
                  CLOSE GL_TRANSFER;
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
                  L_RECORD.TD2 := G_TXT_CODE('UNTRANSFERED_TRX_COUNT'); --'未过帐库存事务数';
                  L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
                  REPORT_TR_HTML(2, L_RECORD);
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
                  L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
                  L_RECORD.TD3 := G_TXT_CODE('PENDING_GT_REMARK_CONTEXT1') ||
                                  G_TXT_CODE('PENDING_GT_REMARK_CONTEXT2'); --'可运行 创建会计科目-成本管理和将日记帐分录传送至 GL-成本管理 请求，创建并将接收事务处理会计分录传送至总帐';
                  REPORT_TR_HTML(-2, L_RECORD);
               
                  IF G_TD_REC_DATA.COUNT > 0 THEN
                     L_RECORD.TD1 := G_TXT_CODE('TRX_SOURCE'); --'事务处理来源';
                     L_RECORD.TD2 := G_TXT_CODE('TRX_TYPE'); --'事务处理类型';
                     L_RECORD.TD3 := G_TXT_CODE('TRX_ID'); --'事务处理标识';
                     L_RECORD.TD4 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                     REPORT_TR_HTML(3, L_RECORD);
                  
                     FOR J IN 1 .. G_TD_REC_DATA.COUNT
                     LOOP
                        L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                        L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                        L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                        L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                        REPORT_TR_HTML(-3, L_RECORD);
                     END LOOP;
                  END IF;
               END IF;
            END IF;
         END IF; --if check_inv_transfer_gl_flag(g_inv_org_data(i).organization_id) then  -- abby.tao 2015-12-28
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
      -----------------------------------------------------------------------------
      ----接收事务处理未过账检查报表  add by ye.liu
      -----------------------------------------------------------------------------
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      
   END CHECK_PO_RCV;

   /*==================================================
   Procedure Name :
       Check_inv_quantity
   Description:
       库存组织下特定子库存对应“期末的现有量检查报表”
   
   Argument:
           :
   History:
       1.00  2016-01-11  huangyixian  Creation
   ==================================================*/
   PROCEDURE CHECK_INV_QUANTITY(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                X_MSG_COUNT     OUT NOCOPY NUMBER,
                                X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
   
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
   
      L_RETURN_STATUS VARCHAR2(30);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(2000);
   
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_inv_quantity';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
   
      CURSOR INV_QUANTITY(P_ORGANIZATION_ID IN NUMBER,
                          P_END_DATE        IN DATE) IS
         SELECT MMT.SUBINVENTORY_CODE,
                MIS.SEGMENT1,
                MIS.DESCRIPTION,
                TO_CHAR(SUM(MMT.TRANSACTION_QUANTITY))
           FROM MTL_MATERIAL_TRANSACTIONS MMT,
                MTL_SYSTEM_ITEMS_B        MIS,
                MTL_SECONDARY_INVENTORIES MSI
          WHERE 1 = 1
            AND MMT.INVENTORY_ITEM_ID = MIS.INVENTORY_ITEM_ID
            AND MMT.ORGANIZATION_ID = MIS.ORGANIZATION_ID
               --AND  mmt.SUBINVENTORY_CODE ='M04'
            AND MMT.TRANSACTION_DATE <= P_END_DATE
            AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND MMT.SUBINVENTORY_CODE IS NOT NULL
            AND MSI.ORGANIZATION_ID = MMT.ORGANIZATION_ID
            AND MSI.SECONDARY_INVENTORY_NAME = MMT.SUBINVENTORY_CODE
               -- AND msi.ATTRIBUTE3 = 'INTERIM'
            AND EXISTS (SELECT 1
                   FROM FND_FLEX_VALUES_VL           F,
                        FND_FLEX_VALUE_SETS          S,
                        FND_FLEX_VALUES_VL           F2,
                        FND_FLEX_VALUE_SETS          S2,
                        ORG_ORGANIZATION_DEFINITIONS OOD
                  WHERE F.FLEX_VALUE_SET_ID = S.FLEX_VALUE_SET_ID
                    AND S.FLEX_VALUE_SET_NAME = 'CUX_CST_PCC_INV_LIST'
                    AND F.ENABLED_FLAG = 'Y'
                    AND F2.FLEX_VALUE_SET_ID = S2.FLEX_VALUE_SET_ID
                    AND S2.FLEX_VALUE_SET_NAME = 'CUX_CST_PCC_SUBINV_LIST'
                    AND F2.ENABLED_FLAG = 'Y'
                    AND F.FLEX_VALUE = F2.PARENT_FLEX_VALUE_LOW
                    AND F.FLEX_VALUE = OOD.ORGANIZATION_CODE
                    AND OOD.ORGANIZATION_ID = P_ORGANIZATION_ID
                    AND F2.FLEX_VALUE = MMT.SUBINVENTORY_CODE)
          GROUP BY MMT.INVENTORY_ITEM_ID,
                   MIS.SEGMENT1,
                   MIS.DESCRIPTION,
                   MMT.SUBINVENTORY_CODE
         HAVING NVL(SUM(MMT.TRANSACTION_QUANTITY), 0) <> 0;
   
      L_FIRST_HTML_FLAG VARCHAR2(1) := 'Y';
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '期末的现有量检查');
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := '期末的现有量检查报表';
      --  report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            IF L_FIRST_HTML_FLAG = 'Y' THEN
               REPORT_TR_HTML(1, L_RECORD);
               L_FIRST_HTML_FLAG := 'N';
            END IF;
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := '期末的现有量检查数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               G_TD_REC_DATA.DELETE;
               OPEN INV_QUANTITY(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                                 P_END_DATE        => L_END_DATE + 0.99999);
               FETCH INV_QUANTITY BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE INV_QUANTITY;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := '期末的现有量检查数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := '子库存';
                  L_RECORD.TD2 := '物料编码';
                  L_RECORD.TD3 := '物料描述';
                  L_RECORD.TD4 := '数量';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      
   END CHECK_INV_QUANTITY;

   /*==================================================
   Procedure Name :
       Check_int_AWAITING_receipt
   Description:
       检查在途发运
   
   Argument:
           :
   History:
       1.00  2016-01-11  huangyixian  Creation
   ==================================================*/
   PROCEDURE CHECK_INT_AWAITING_RECEIPT(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                        P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                        X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                        X_MSG_COUNT     OUT NOCOPY NUMBER,
                                        X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
   
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      L_SHIP_DATE  DATE;
      V_AMOUNT     NUMBER;
   
      TYPE TD_RECORD_R IS RECORD(
         SHIPMENT_NUM               VARCHAR2(2000),
         FROM_ORGANIZATION_CODE     VARCHAR2(2000),
         TO_ORGANIZATION_CODE       VARCHAR2(2000),
         REQ_NUMBER                 VARCHAR2(2000),
         SEGMENT1                   VARCHAR2(2000),
         INVENTORY_ITEM_STATUS_CODE VARCHAR2(2000),
         DESCRIPTION                VARCHAR2(2000),
         PRIMARY_UNIT_OF_MEASURE    VARCHAR2(2000),
         TO_ORG_PRIMARY_QUANTITY    NUMBER,
         USER_NAME                  VARCHAR2(2000),
         CREATION_DATE              VARCHAR2(2000),
         FROM_ORGANIZATION_ID       NUMBER,
         ITEM_ID                    NUMBER);
   
      TYPE TD_REC_TAB_TYPE_R IS TABLE OF TD_RECORD_R INDEX BY BINARY_INTEGER;
      L_TD_REC_DATA_R TD_REC_TAB_TYPE_R;
   
      CURSOR INTERORG_AWAITING_RECEIPT(P_RECEIVE_ORG_ID IN NUMBER,
                                       P_SHIP_DATE      IN DATE) IS
         SELECT TO_CHAR(RSH.SHIPMENT_NUM),
                -- ms.from_organization_id,
                FORG.ORGANIZATION_CODE AS FROM_ORGANIZATION_CODE,
                TORG.ORGANIZATION_CODE AS TO_ORGANIZATION_CODE,
                PRH.SEGMENT1 REQ_NUMBER,
                MSI.SEGMENT1,
                MSI.INVENTORY_ITEM_STATUS_CODE,
                MSI.DESCRIPTION,
                MSI.PRIMARY_UNIT_OF_MEASURE,
                MS.TO_ORG_PRIMARY_QUANTITY,
                FU.USER_NAME,
                TO_CHAR(RSH.CREATION_DATE, 'yyyy-mm-dd hh24:mi'),
                MS.FROM_ORGANIZATION_ID,
                MS.ITEM_ID
           FROM MTL_SUPPLY                 MS,
                RCV_SHIPMENT_HEADERS       RSH,
                PO_REQUISITION_HEADERS_ALL PRH,
                MTL_SYSTEM_ITEMS_B         MSI,
                MTL_PARAMETERS             TORG,
                MTL_PARAMETERS             FORG,
                FND_USER                   FU
          WHERE MS.SUPPLY_TYPE_CODE = 'SHIPMENT'
            AND MS.SHIPMENT_HEADER_ID = RSH.SHIPMENT_HEADER_ID
            AND MS.TO_ORGANIZATION_ID = MSI.ORGANIZATION_ID
            AND MS.ITEM_ID = MSI.INVENTORY_ITEM_ID
               /* and (P_SHIP_FROM_ORG_ID is null or
               P_SHIP_FROM_ORG_ID = ms.from_organization_id)*/
            AND (P_RECEIVE_ORG_ID IS NULL OR P_RECEIVE_ORG_ID = MS.TO_ORGANIZATION_ID)
            AND MS.FROM_ORGANIZATION_ID = FORG.ORGANIZATION_ID
            AND MS.TO_ORGANIZATION_ID = TORG.ORGANIZATION_ID
            AND PRH.REQUISITION_HEADER_ID(+) = MS.REQ_HEADER_ID
            AND RSH.CREATED_BY = FU.USER_ID(+)
               --  and (p_create_by is null or p_create_by = rsh.created_by)
            AND RSH.CREATION_DATE < P_SHIP_DATE
          ORDER BY FROM_ORGANIZATION_CODE,
                   TO_ORGANIZATION_CODE,
                   RSH.SHIPMENT_NUM,
                   RSH.CREATION_DATE,
                   FU.USER_NAME,
                   MS.ITEM_ID;
   
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_int_AWAITING_receipt';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
   
      L_FIRST_HTML_FLAG VARCHAR2(1) := 'Y';
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始在途发运检查');
      END IF;
   
      -- l_ship_date  :=  fnd_conc_date.string_to_date(p_ship_date);
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := '未接收组织间在途发运明细表';
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            IF L_FIRST_HTML_FLAG = 'Y' THEN
               REPORT_TR_HTML(1, L_RECORD);
               L_FIRST_HTML_FLAG := 'N';
            END IF;
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := '在途发运未接收';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               L_TD_REC_DATA_R.DELETE;
            
               OPEN INTERORG_AWAITING_RECEIPT(P_RECEIVE_ORG_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                                              P_SHIP_DATE      => L_END_DATE + 0.99999);
               FETCH INTERORG_AWAITING_RECEIPT BULK COLLECT
                  INTO L_TD_REC_DATA_R;
               CLOSE INTERORG_AWAITING_RECEIPT;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := '在途发运未接收';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := L_TD_REC_DATA_R.COUNT;
               L_RECORD.TD3 := '';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF L_TD_REC_DATA_R.COUNT > 0 THEN
                  --title
                  HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr class=x3 height=25><td nowrap> 发运号 </td>
                                         <td nowrap> 发出组织 </td>

                                         <td nowrap colspan=1>申请号</td>
                                         <td nowrap colspan=1>物料编码</td>
                                         <td nowrap colspan=1>物料状态</td>
                                         <td nowrap colspan=1>物料描述</td>
                                         <td nowrap colspan=1>单位</td>
                                         <td nowrap colspan=1>数量</td>
                                         <td nowrap colspan=1>金额</td>
                                         <td nowrap colspan=1>发货人</td>
                                         <td nowrap colspan=1>发货日期</td>
                                         </tr>');
               
                  FOR J IN 1 .. L_TD_REC_DATA_R.COUNT
                  LOOP
                     BEGIN
                        SELECT SUM(MTA.BASE_TRANSACTION_VALUE)
                          INTO V_AMOUNT
                          FROM MTL_MATERIAL_TRANSACTIONS MMT,
                               MTL_TRANSACTION_ACCOUNTS  MTA
                         WHERE MMT.ORGANIZATION_ID = L_TD_REC_DATA_R(J).FROM_ORGANIZATION_ID
                           AND MMT.INVENTORY_ITEM_ID = L_TD_REC_DATA_R(J).ITEM_ID
                           AND MMT.TRANSACTION_ID = MTA.TRANSACTION_ID
                           AND MMT.TRANSACTION_SOURCE_TYPE_ID = 8
                           AND MMT.SHIPMENT_NUMBER = L_TD_REC_DATA_R(J).SHIPMENT_NUM
                           AND MTA.ACCOUNTING_LINE_TYPE = 14;
                     EXCEPTION
                        WHEN OTHERS THEN
                           V_AMOUNT := 0;
                     END;
                  
                     HSS_CONC_UTL.OUT_MSG(P_MSG => '<tr  class=x4 height=25><td nowrap style=mso-number-format:"\@">' || L_TD_REC_DATA_R(J)
                                                  .SHIPMENT_NUM ||
                                                  --  '</td><td nowrap class=default_text>' ||l_td_rec_data_r(j).shipment_num ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .FROM_ORGANIZATION_CODE ||
                                                  -- '</td><td nowrap class=default_text>' ||l_td_rec_data_r(j).to_organization_code ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .REQ_NUMBER ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .SEGMENT1 ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .INVENTORY_ITEM_STATUS_CODE ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .DESCRIPTION ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .PRIMARY_UNIT_OF_MEASURE ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .TO_ORG_PRIMARY_QUANTITY ||
                                                   '</td><td nowrap class=default_text>' ||
                                                   TO_CHAR(V_AMOUNT) ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .USER_NAME ||
                                                   '</td><td nowrap class=default_text>' || L_TD_REC_DATA_R(J)
                                                  .CREATION_DATE || '</td></tr>');
                  
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      
   END CHECK_INT_AWAITING_RECEIPT;

   /*==================================================
   Procedure Name :
       Check_Inv_Rcv
   Description:
       This procedure is check inv pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_INV(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                       P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                       X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                       X_MSG_COUNT     OUT NOCOPY NUMBER,
                       X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
   
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
   
      L_RETURN_STATUS VARCHAR2(30);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(2000);
      --temp
      CURSOR INV_TEMP_PENDING(P_ORGANIZATION_ID NUMBER) IS(
         SELECT DECODE(MMTT.TRANSACTION_SOURCE_TYPE_ID,
                       4,
                       TO_CHAR(MMTT.TRANSACTION_SOURCE_TYPE_ID),
                       MMTT.TRANSACTION_SOURCE_NAME) SOURCE_NAME,
                MTT.TRANSACTION_TYPE_NAME,
                MMTT.TRANSACTION_TEMP_ID,
                TO_CHAR(MMTT.TRANSACTION_DATE, 'YYYY-MM-DD')
           FROM MTL_MATERIAL_TRANSACTIONS_TEMP MMTT,
                MTL_TRANSACTION_TYPES          MTT
          WHERE MMTT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
            AND NVL(MMTT.TRANSACTION_STATUS, 1) = 1
            AND TRUNC(MMTT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND MMTT.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND (MMTT.TRANSACTION_SOURCE_TYPE_ID NOT IN (2, 3, 4, 5, 6, 8) OR
                MMTT.TRANSACTION_SOURCE_TYPE_ID = 4))
         UNION ALL (SELECT GCC.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMTT.TRANSACTION_TEMP_ID,
                           TO_CHAR(MMTT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS_TEMP MMTT,
                           MTL_TRANSACTION_TYPES          MTT,
                           GL_CODE_COMBINATIONS_KFV       GCC
                     WHERE MMTT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND NVL(MMTT.TRANSACTION_STATUS, 1) = 1
                       AND TRUNC(MMTT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMTT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND MMTT.TRANSACTION_SOURCE_TYPE_ID = 3
                       AND MMTT.TRANSACTION_SOURCE_ID = GCC.CODE_COMBINATION_ID(+))
         UNION ALL (SELECT WE.WIP_ENTITY_NAME SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMTT.TRANSACTION_TEMP_ID,
                           TO_CHAR(MMTT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS_TEMP MMTT,
                           MTL_TRANSACTION_TYPES          MTT,
                           WIP_ENTITIES                   WE
                     WHERE MMTT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND NVL(MMTT.TRANSACTION_STATUS, 1) = 1
                       AND TRUNC(MMTT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMTT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND MMTT.TRANSACTION_SOURCE_TYPE_ID = 5
                       AND MMTT.TRANSACTION_SOURCE_ID = WE.WIP_ENTITY_ID(+))
         UNION ALL (SELECT MSO.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMTT.TRANSACTION_TEMP_ID,
                           TO_CHAR(MMTT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS_TEMP MMTT,
                           MTL_TRANSACTION_TYPES          MTT,
                           MTL_SALES_ORDERS_KFV           MSO
                     WHERE MMTT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND NVL(MMTT.TRANSACTION_STATUS, 1) = 1
                       AND TRUNC(MMTT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMTT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND MMTT.TRANSACTION_SOURCE_TYPE_ID IN (2, 8)
                       AND MMTT.TRANSACTION_SOURCE_ID = MSO.SALES_ORDER_ID(+))
         UNION ALL (SELECT MCD.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMTT.TRANSACTION_TEMP_ID,
                           TO_CHAR(MMTT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS_TEMP MMTT,
                           MTL_TRANSACTION_TYPES          MTT,
                           MTL_GENERIC_DISPOSITIONS_KFV   MCD
                     WHERE MMTT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND NVL(MMTT.TRANSACTION_STATUS, 1) = 1
                       AND TRUNC(MMTT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMTT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND MMTT.TRANSACTION_SOURCE_TYPE_ID = 6
                       AND MMTT.TRANSACTION_SOURCE_ID = MCD.DISPOSITION_ID(+));
      --iface
      CURSOR INV_IFACE_PENDING(P_ORGANIZATION_ID NUMBER) IS(
         SELECT DECODE(MTI.TRANSACTION_SOURCE_TYPE_ID,
                       4,
                       TO_CHAR(MTI.TRANSACTION_SOURCE_TYPE_ID),
                       MTI.TRANSACTION_SOURCE_NAME) SOURCE_NAME,
                MTT.TRANSACTION_TYPE_NAME,
                MTI.TRANSACTION_INTERFACE_ID,
                TO_CHAR(MTI.TRANSACTION_DATE, 'YYYY-MM-DD')
           FROM MTL_TRANSACTIONS_INTERFACE MTI,
                MTL_TRANSACTION_TYPES      MTT
          WHERE MTI.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
            AND MTI.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND TRUNC(MTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND (MTI.TRANSACTION_SOURCE_TYPE_ID NOT IN (2, 3, 4, 5, 6, 8) OR
                MTI.TRANSACTION_SOURCE_TYPE_ID = 4))
         UNION ALL (SELECT GCC.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MTI.TRANSACTION_INTERFACE_ID,
                           TO_CHAR(MTI.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_TRANSACTIONS_INTERFACE MTI,
                           MTL_TRANSACTION_TYPES      MTT,
                           GL_CODE_COMBINATIONS_KFV   GCC
                     WHERE MTI.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MTI.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MTI.TRANSACTION_SOURCE_TYPE_ID = 3
                       AND MTI.TRANSACTION_SOURCE_ID = GCC.CODE_COMBINATION_ID(+))
         UNION ALL (SELECT WE.WIP_ENTITY_NAME SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MTI.TRANSACTION_INTERFACE_ID,
                           TO_CHAR(MTI.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_TRANSACTIONS_INTERFACE MTI,
                           MTL_TRANSACTION_TYPES      MTT,
                           WIP_ENTITIES               WE
                     WHERE MTI.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MTI.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MTI.TRANSACTION_SOURCE_TYPE_ID = 5
                       AND MTI.TRANSACTION_SOURCE_ID = WE.WIP_ENTITY_ID(+))
         UNION ALL (SELECT MSO.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MTI.TRANSACTION_INTERFACE_ID,
                           TO_CHAR(MTI.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_TRANSACTIONS_INTERFACE MTI,
                           MTL_TRANSACTION_TYPES      MTT,
                           MTL_SALES_ORDERS_KFV       MSO
                     WHERE MTI.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MTI.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MTI.TRANSACTION_SOURCE_TYPE_ID IN (2, 8)
                       AND MTI.TRANSACTION_SOURCE_ID = MSO.SALES_ORDER_ID(+))
         UNION ALL (SELECT MCD.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MTI.TRANSACTION_INTERFACE_ID,
                           TO_CHAR(MTI.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_TRANSACTIONS_INTERFACE   MTI,
                           MTL_TRANSACTION_TYPES        MTT,
                           MTL_GENERIC_DISPOSITIONS_KFV MCD
                     WHERE MTI.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MTI.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MTI.TRANSACTION_SOURCE_TYPE_ID = 6
                       AND MTI.TRANSACTION_SOURCE_ID = MCD.DISPOSITION_ID(+));
      --cost
      CURSOR INV_COST_PENDING(P_ORGANIZATION_ID NUMBER) IS(
         SELECT DECODE(MMT.TRANSACTION_SOURCE_TYPE_ID,
                       4,
                       TO_CHAR(MMT.TRANSACTION_SOURCE_TYPE_ID),
                       MMT.TRANSACTION_SOURCE_NAME) SOURCE_NAME,
                MTT.TRANSACTION_TYPE_NAME,
                MMT.TRANSACTION_ID,
                TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
           FROM MTL_MATERIAL_TRANSACTIONS MMT,
                MTL_TRANSACTION_TYPES     MTT
          WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
            AND MMT.COSTED_FLAG IN ('N', 'E')
            AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND (MMT.TRANSACTION_SOURCE_TYPE_ID NOT IN (2, 3, 4, 5, 6, 8) OR
                MMT.TRANSACTION_SOURCE_TYPE_ID = 4))
         UNION ALL (SELECT GCC.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS MMT,
                           MTL_TRANSACTION_TYPES     MTT,
                           GL_CODE_COMBINATIONS_KFV  GCC
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.COSTED_FLAG IN ('N', 'E')
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID = 3
                       AND MMT.TRANSACTION_SOURCE_ID = GCC.CODE_COMBINATION_ID(+))
         UNION ALL (SELECT WE.WIP_ENTITY_NAME SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS MMT,
                           MTL_TRANSACTION_TYPES     MTT,
                           WIP_ENTITIES              WE
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.COSTED_FLAG IN ('N', 'E')
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID = 5
                       AND MMT.TRANSACTION_SOURCE_ID = WE.WIP_ENTITY_ID(+))
         UNION ALL (SELECT MSO.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS MMT,
                           MTL_TRANSACTION_TYPES     MTT,
                           MTL_SALES_ORDERS_KFV      MSO
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.COSTED_FLAG IN ('N', 'E')
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID IN (2, 8)
                       AND MMT.TRANSACTION_SOURCE_ID = MSO.SALES_ORDER_ID(+))
         UNION ALL (SELECT MCD.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS    MMT,
                           MTL_TRANSACTION_TYPES        MTT,
                           MTL_GENERIC_DISPOSITIONS_KFV MCD
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.COSTED_FLAG IN ('N', 'E')
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID = 6
                       AND MMT.TRANSACTION_SOURCE_ID = MCD.DISPOSITION_ID(+));
      --transfer GL
      CURSOR INV_GL_PENDING(P_ORGANIZATION_ID NUMBER) IS(
         SELECT DECODE(MMT.TRANSACTION_SOURCE_TYPE_ID,
                       4,
                       TO_CHAR(MMT.TRANSACTION_SOURCE_TYPE_ID),
                       MMT.TRANSACTION_SOURCE_NAME) SOURCE_NAME,
                MTT.TRANSACTION_TYPE_NAME,
                MMT.TRANSACTION_ID,
                TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
           FROM MTL_MATERIAL_TRANSACTIONS MMT,
                MTL_TRANSACTION_TYPES     MTT,
                MTL_TRANSACTION_ACCOUNTS  MTA
          WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
            AND MMT.TRANSACTION_ID = MTA.TRANSACTION_ID(+)
               --AND    mta.gl_batch_id = -1 --2014-04-30 delete
            AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND (MMT.TRANSACTION_SOURCE_TYPE_ID NOT IN (2, 3, 4, 5, 6, 8) OR
                MMT.TRANSACTION_SOURCE_TYPE_ID = 4)
               --2014-04-30 add begin
            AND EXISTS (SELECT 1
                   FROM XLA_EVENTS                   XLE,
                        XLA_TRANSACTION_ENTITIES_UPG ENT
                  WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.SOURCE_ID_INT_1 = MTA.TRANSACTION_ID
                    AND MTA.ORGANIZATION_ID = ENT.SOURCE_ID_INT_2)
         --2014-04-30 add end
          GROUP BY DECODE(MMT.TRANSACTION_SOURCE_TYPE_ID,
                          4,
                          TO_CHAR(MMT.TRANSACTION_SOURCE_TYPE_ID),
                          MMT.TRANSACTION_SOURCE_NAME),
                   MTT.TRANSACTION_TYPE_NAME,
                   MMT.TRANSACTION_ID,
                   TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
         UNION ALL (SELECT GCC.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS MMT,
                           MTL_TRANSACTION_TYPES     MTT,
                           MTL_TRANSACTION_ACCOUNTS  MTA,
                           GL_CODE_COMBINATIONS_KFV  GCC
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.TRANSACTION_ID = MTA.TRANSACTION_ID(+)
                          --AND    mta.gl_batch_id = -1 --2014-04-30 delete
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID = 3
                       AND MMT.TRANSACTION_SOURCE_ID = GCC.CODE_COMBINATION_ID(+)
                          --2014-04-30 add begin
                       AND EXISTS (SELECT 1
                              FROM XLA_EVENTS                   XLE,
                                   XLA_TRANSACTION_ENTITIES_UPG ENT
                             WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                               AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                               AND XLE.ENTITY_ID = ENT.ENTITY_ID
                               AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                               AND ENT.SOURCE_ID_INT_1 = MTA.TRANSACTION_ID
                               AND MTA.ORGANIZATION_ID = ENT.SOURCE_ID_INT_2)
                    --2014-04-30 add end
                     GROUP BY GCC.CONCATENATED_SEGMENTS,
                              MTT.TRANSACTION_TYPE_NAME,
                              MMT.TRANSACTION_ID,
                              MMT.TRANSACTION_DATE)
         UNION ALL (SELECT WE.WIP_ENTITY_NAME SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS MMT,
                           MTL_TRANSACTION_TYPES     MTT,
                           MTL_TRANSACTION_ACCOUNTS  MTA,
                           WIP_ENTITIES              WE
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.TRANSACTION_ID = MTA.TRANSACTION_ID(+)
                          --AND    mta.gl_batch_id = -1  --2014-04-30 delete
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID = 5
                       AND MMT.TRANSACTION_SOURCE_ID = WE.WIP_ENTITY_ID(+)
                          --2014-04-30 add begin
                       AND EXISTS (SELECT 1
                              FROM XLA_EVENTS                   XLE,
                                   XLA_TRANSACTION_ENTITIES_UPG ENT
                             WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                               AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                               AND XLE.ENTITY_ID = ENT.ENTITY_ID
                               AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                               AND ENT.SOURCE_ID_INT_1 = MTA.TRANSACTION_ID
                               AND MTA.ORGANIZATION_ID = ENT.SOURCE_ID_INT_2)
                    --2014-04-30 add end
                     GROUP BY WE.WIP_ENTITY_NAME,
                              MTT.TRANSACTION_TYPE_NAME,
                              MMT.TRANSACTION_ID,
                              MMT.TRANSACTION_DATE)
         UNION ALL (SELECT MSO.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS MMT,
                           MTL_TRANSACTION_TYPES     MTT,
                           MTL_TRANSACTION_ACCOUNTS  MTA,
                           MTL_SALES_ORDERS_KFV      MSO
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.TRANSACTION_ID = MTA.TRANSACTION_ID(+)
                          --AND    mta.gl_batch_id = -1  --2014-04-30 delete
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID IN (2, 8)
                       AND MMT.TRANSACTION_SOURCE_ID = MSO.SALES_ORDER_ID(+)
                          --2014-04-30 add begin
                       AND EXISTS (SELECT 1
                              FROM XLA_EVENTS                   XLE,
                                   XLA_TRANSACTION_ENTITIES_UPG ENT
                             WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                               AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                               AND XLE.ENTITY_ID = ENT.ENTITY_ID
                               AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                               AND ENT.SOURCE_ID_INT_1 = MTA.TRANSACTION_ID
                               AND MTA.ORGANIZATION_ID = ENT.SOURCE_ID_INT_2)
                    --2014-04-30 add end
                     GROUP BY MSO.CONCATENATED_SEGMENTS,
                              MTT.TRANSACTION_TYPE_NAME,
                              MMT.TRANSACTION_ID,
                              MMT.TRANSACTION_DATE)
         UNION ALL (SELECT MCD.CONCATENATED_SEGMENTS SOURCE_NAME,
                           MTT.TRANSACTION_TYPE_NAME,
                           MMT.TRANSACTION_ID,
                           TO_CHAR(MMT.TRANSACTION_DATE, 'YYYY-MM-DD')
                      FROM MTL_MATERIAL_TRANSACTIONS    MMT,
                           MTL_TRANSACTION_TYPES        MTT,
                           MTL_TRANSACTION_ACCOUNTS     MTA,
                           MTL_GENERIC_DISPOSITIONS_KFV MCD
                     WHERE MMT.TRANSACTION_TYPE_ID = MTT.TRANSACTION_TYPE_ID
                       AND MMT.TRANSACTION_ID = MTA.TRANSACTION_ID(+)
                          --AND    mta.gl_batch_id = -1 --2014-04-30 delete
                       AND MMT.ORGANIZATION_ID = P_ORGANIZATION_ID
                       AND TRUNC(MMT.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE
                       AND MMT.TRANSACTION_SOURCE_TYPE_ID = 6
                       AND MMT.TRANSACTION_SOURCE_ID = MCD.DISPOSITION_ID(+)
                          --2014-04-30 add begin
                       AND EXISTS (SELECT 1
                              FROM XLA_EVENTS                   XLE,
                                   XLA_TRANSACTION_ENTITIES_UPG ENT
                             WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                               AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                               AND XLE.ENTITY_ID = ENT.ENTITY_ID
                               AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                               AND ENT.SOURCE_ID_INT_1 = MTA.TRANSACTION_ID
                               AND MTA.ORGANIZATION_ID = ENT.SOURCE_ID_INT_2)
                    --2014-04-30 add end
                     GROUP BY MCD.CONCATENATED_SEGMENTS,
                              MTT.TRANSACTION_TYPE_NAME,
                              MMT.TRANSACTION_ID,
                              MMT.TRANSACTION_DATE));
   
      --待定移动车间事务检查报表
      CURSOR INV_WMV_PENDING(P_ORGANIZATION_ID NUMBER) IS
         SELECT WMTI.TRANSACTION_DATE,
                WE.WIP_ENTITY_NAME,
                WL.LINE_CODE,
                WMTI.TRANSACTION_ID
           FROM WIP_MOVE_TXN_INTERFACE WMTI,
                WIP_ENTITIES           WE,
                WIP_LINES              WL
          WHERE WMTI.WIP_ENTITY_ID = WE.WIP_ENTITY_ID(+)
            AND WMTI.LINE_ID = WL.LINE_ID(+)
            AND WMTI.ORGANIZATION_ID = WL.ORGANIZATION_ID(+)
            AND WMTI.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND TRUNC(WMTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE;
      --待定资源车间事务检查报表
      CURSOR INV_WMC_PENDING(P_ORGANIZATION_ID NUMBER) IS
         SELECT TO_CHAR(WMTI.TRANSACTION_DATE, 'YYYY-MM-DD'),
                WE.WIP_ENTITY_NAME,
                WL.LINE_CODE,
                WMTI.TRANSACTION_ID
           FROM WIP_COST_TXN_INTERFACE WMTI,
                WIP_ENTITIES           WE,
                WIP_LINES              WL
          WHERE WMTI.WIP_ENTITY_ID = WE.WIP_ENTITY_ID(+)
            AND WMTI.LINE_ID = WL.LINE_ID(+)
            AND WMTI.ORGANIZATION_ID = WL.ORGANIZATION_ID(+)
            AND WMTI.ORGANIZATION_ID = P_ORGANIZATION_ID
            AND TRUNC(WMTI.TRANSACTION_DATE) BETWEEN L_START_DATE AND L_END_DATE;
   
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Inv';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
   
      L_FIRST_HTML_FLAG VARCHAR2(1) := 'Y';
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始库存关帐检查');
      END IF;
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('PENDING_TRX'); --'未处理库存事务检查报表';
      -- report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF L_FIRST_HTML_FLAG = 'Y' THEN
            REPORT_TR_HTML(1, L_RECORD);
            L_FIRST_HTML_FLAG := 'N';
         END IF;
         IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('PENDING_TRX_COUNT'); --'未处理库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               G_TD_REC_DATA.DELETE;
               OPEN INV_TEMP_PENDING(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
               FETCH INV_TEMP_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE INV_TEMP_PENDING;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('PENDING_TRX_COUNT'); --'未处理库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PENDING_TRX_REMARK_CONTEXT'); --'需要技术更新事物处理标志,重新运行接口管理器';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('TRX_SOURCE'); --'事务处理来源';
                  L_RECORD.TD2 := G_TXT_CODE('TRX_TYPE'); --'事务处理类型';
                  L_RECORD.TD3 := G_TXT_CODE('TRX_ID'); --'事务处理标识';
                  L_RECORD.TD4 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('UNDECIDED_TRX'); --'待定库存事务检查报表';
      --  report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            IF L_FIRST_HTML_FLAG = 'Y' THEN
               REPORT_TR_HTML(1, L_RECORD);
               L_FIRST_HTML_FLAG := 'N';
            END IF;
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('UNDECIDED_TRX_COUNT'); --'待定库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               G_TD_REC_DATA.DELETE;
               OPEN INV_IFACE_PENDING(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
               FETCH INV_IFACE_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE INV_IFACE_PENDING;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('UNDECIDED_TRX_COUNT'); --'待定库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PENDING_TRX_REMARK_CONTEXT'); --'需要技术更新事物处理标志，重新运行接口管理器';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('TRX_SOURCE'); --'事务处理来源';
                  L_RECORD.TD2 := G_TXT_CODE('TRX_TYPE'); --'事务处理类型';
                  L_RECORD.TD3 := G_TXT_CODE('TRX_ID'); --'事务处理标识';
                  L_RECORD.TD4 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('UNCOSTED_TRX'); --'未分配成本事务检查报表';
      -- report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            IF L_FIRST_HTML_FLAG = 'Y' THEN
               REPORT_TR_HTML(1, L_RECORD);
               L_FIRST_HTML_FLAG := 'N';
            END IF;
         
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('UNCOSTED_TRX_COUNT'); --'未分配成本库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               G_TD_REC_DATA.DELETE;
               OPEN INV_COST_PENDING(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
               FETCH INV_COST_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE INV_COST_PENDING;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('UNCOSTED_TRX_COUNT'); --'未分配成本库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PENDING_TRX_REMARK_CONTEXT'); --'需要技术更新事物处理标志，重新运行接口管理器';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('TRX_SOURCE'); --'事务处理来源';
                  L_RECORD.TD2 := G_TXT_CODE('TRX_TYPE'); --'事务处理类型';
                  L_RECORD.TD3 := G_TXT_CODE('TRX_ID'); --'事务处理标识';
                  L_RECORD.TD4 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('UNTRANSFERED_TRX'); --'库存事务未过账检查报表';
      --report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_INV_TRANSFER_GL_FLAG(G_INV_ORG_DATA(I).ORGANIZATION_ID) THEN
            -- abby.tao 2015-12-28
            IF CHECK_INV_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
               IF L_FIRST_HTML_FLAG = 'Y' THEN
                  REPORT_TR_HTML(1, L_RECORD);
                  L_FIRST_HTML_FLAG := 'N';
               END IF;
               GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                               P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                               X_START_DATE      => L_START_DATE,
                               X_END_DATE        => L_END_DATE);
            
               IF L_DEBUG = 'Y' THEN
                  HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
                  HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
                  HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
               END IF;
            
               IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
                  L_RECORD.TD2 := G_TXT_CODE('UNTRANSFERED_TRX_COUNT'); --'未过帐库存事务数';
                  L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
                  REPORT_TR_HTML(2, L_RECORD);
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
                  L_RECORD.TD2 := 'X';
                  L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
                  REPORT_TR_HTML(-2, L_RECORD);
               ELSE
               
                  G_TD_REC_DATA.DELETE;
                  OPEN INV_GL_PENDING(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
                  FETCH INV_GL_PENDING BULK COLLECT
                     INTO G_TD_REC_DATA;
                  CLOSE INV_GL_PENDING;
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
                  L_RECORD.TD2 := G_TXT_CODE('UNTRANSFERED_TRX_COUNT'); --'未过帐库存事务数';
                  L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
                  REPORT_TR_HTML(2, L_RECORD);
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
                  L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
                  L_RECORD.TD3 := G_TXT_CODE('UNTRSFER_TRX_REMARK_CONTEXT') ||
                                  G_TXT_CODE('UNTRSFER_TRX_REMARK_CONTEXT2'); --'可运行 创建会计科目-成本管理和将日记帐分录传送至 GL-成本管理 请求，创建并将库存事务处理会计分录传送至总帐';
                  REPORT_TR_HTML(-2, L_RECORD);
               
                  IF G_TD_REC_DATA.COUNT > 0 THEN
                     L_RECORD.TD1 := G_TXT_CODE('TRX_SOURCE'); --'事务处理来源';
                     L_RECORD.TD2 := G_TXT_CODE('TRX_TYPE'); --'事务处理类型';
                     L_RECORD.TD3 := G_TXT_CODE('TRX_ID'); --'事务处理标识';
                     L_RECORD.TD4 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                     REPORT_TR_HTML(3, L_RECORD);
                  
                     FOR J IN 1 .. G_TD_REC_DATA.COUNT
                     LOOP
                        L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                        L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                        L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                        L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                        REPORT_TR_HTML(-3, L_RECORD);
                     END LOOP;
                  END IF;
               END IF;
            END IF;
         END IF; -- check_inv_transfer_gl_flag
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('WIP_PENDING_TRX'); --'待定移动车间事务检查报表';
      --report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_WIP_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            IF L_FIRST_HTML_FLAG = 'Y' THEN
               REPORT_TR_HTML(1, L_RECORD);
               L_FIRST_HTML_FLAG := 'N';
            END IF;
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('WIP_PENDING_TRX_COUNT'); --'待定移动库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --;'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               G_TD_REC_DATA.DELETE;
               OPEN INV_WMV_PENDING(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
               FETCH INV_WMV_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE INV_WMV_PENDING;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('WIP_PENDING_TRX_COUNT'); --'待定移动库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PENDING_TRX_REMARK_CONTEXT'); --'需要技术更新事务处理标志,重新运行接口管理器';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                  L_RECORD.TD2 := G_TXT_CODE('JOB_NAME'); --'任务或计划名称';
                  L_RECORD.TD3 := G_TXT_CODE('WIP_LINE'); --'生产线';
                  L_RECORD.TD4 := G_TXT_CODE('TRX_ID'); --'事务处理表识';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      L_FIRST_HTML_FLAG := 'Y';
      L_RECORD          := NULL;
      L_RECORD.TD1      := G_TXT_CODE('WIP_UNCOSTED_TRX'); --'待定资源车间事务检查报表';
      --report_tr_html(1, l_record);
   
      FOR I IN 1 .. G_INV_ORG_DATA.COUNT
      LOOP
         IF CHECK_WIP_FLAG(G_INV_ORG_DATA(I).OPERATING_UNIT) THEN
            IF L_FIRST_HTML_FLAG = 'Y' THEN
               REPORT_TR_HTML(1, L_RECORD);
               L_FIRST_HTML_FLAG := 'N';
            END IF;
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'INV',
                            P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => G_INV_ORG_DATA(I).ORGANIZATION_ID);
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('WIP_UNCOSTED_TRX_COUNT'); --'待定资源库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_INV_PERIOD_FAILURE'); --'获取库存会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               G_TD_REC_DATA.DELETE;
               OPEN INV_WMC_PENDING(P_ORGANIZATION_ID => G_INV_ORG_DATA(I).ORGANIZATION_ID);
               FETCH INV_WMC_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE INV_WMC_PENDING;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('INV_ORG'); --'库存组织';
               L_RECORD.TD2 := G_TXT_CODE('WIP_UNCOSTED_TRX_COUNT'); --'待定资源库存事务数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_INV_ORG_DATA(I).ORGANIZATION_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PENDING_TRX_REMARK_CONTEXT'); --'需要技术更新事务处理标志,重新运行接口管理器';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('TRX_DATE'); --'事务处理日期';
                  L_RECORD.TD2 := G_TXT_CODE('JOB_NAME'); --'任务或计划名称';
                  L_RECORD.TD3 := G_TXT_CODE('WIP_LINE'); --'生产线';
                  L_RECORD.TD4 := G_TXT_CODE('TRX_ID'); --'事务处理表识';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      
   END CHECK_INV;

   /*==================================================
   Function Name :
       get_invoice_status
   Description:
       This procedure is to get ap invoice status
   
   Argument:
       p_invoice_id    :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   FUNCTION GET_INVOICE_STATUS(P_INVOICE_ID IN NUMBER) RETURN VARCHAR2 IS
      INVOICE_STATUS             VARCHAR2(80);
      INVOICE_APPROVAL_STATUS    VARCHAR2(25);
      INVOICE_APPROVAL_FLAG      VARCHAR2(1);
      DISTRIBUTION_APPROVAL_FLAG VARCHAR2(1);
      ENCUMBRANCE_FLAG           VARCHAR2(1);
      INVOICE_HOLDS              NUMBER;
      L_ORG_ID                   NUMBER;
   
      ---------------------------------------------------------------------
      -- Declare cursor to establish the invoice-level approval flag
      --
      -- The first select simply looks at the match status flag for the
      -- distributions.  The rest is to cover one specific case when some
      -- of the distributions are tested (T or A) and some are untested
      -- (NULL).  The status should be needs reapproval (N).
      --
      CURSOR APPROVAL_CURSOR IS
         SELECT MATCH_STATUS_FLAG
           FROM AP_INVOICE_DISTRIBUTIONS_ALL
          WHERE INVOICE_ID = P_INVOICE_ID
         UNION
         SELECT 'N'
           FROM AP_INVOICE_DISTRIBUTIONS_ALL
          WHERE INVOICE_ID = P_INVOICE_ID
            AND MATCH_STATUS_FLAG IS NULL
            AND EXISTS (SELECT 'There are both untested and tested lines'
                   FROM AP_INVOICE_DISTRIBUTIONS_ALL
                  WHERE INVOICE_ID = P_INVOICE_ID
                    AND MATCH_STATUS_FLAG IN ('T', 'A'));
   
   BEGIN
      ---------------------------------------------------------------------
      -- Get the org_id
      --
      SELECT ORG_ID
        INTO L_ORG_ID
        FROM AP_INVOICES_ALL
       WHERE INVOICE_ID = P_INVOICE_ID;
   
      ---------------------------------------------------------------------
   
      -- Get the encumbrance flag
      --
      -- Fix for 1407074. Substituting the org_id with -99 if it's null
   
      SELECT NVL(PURCH_ENCUMBRANCE_FLAG, 'N')
        INTO ENCUMBRANCE_FLAG
        FROM FINANCIALS_SYSTEM_PARAMS_ALL
       WHERE NVL(ORG_ID, -99) = NVL(L_ORG_ID, -99);
   
      ---------------------------------------------------------------------
   
      -- Get the number of holds for the invoice
      --
      SELECT COUNT(*)
        INTO INVOICE_HOLDS
        FROM AP_HOLDS_ALL
       WHERE INVOICE_ID = P_INVOICE_ID
         AND RELEASE_LOOKUP_CODE IS NULL;
   
      ---------------------------------------------------------------------
   
      -- Establish the invoice-level approval flag
      --
      -- Use the following ordering sequence to determine the
      -- invoice-level approval flag:
      --
      --                     'N' - Needs Reapproval
      --                     'T' - Tested
      --                     'A' - Approved
      --                     ''  - Never Approved
      --
      -- Initialize invoice-level approval flag
      --
      INVOICE_APPROVAL_FLAG := '';
   
      OPEN APPROVAL_CURSOR;
   
      LOOP
      
         FETCH APPROVAL_CURSOR
            INTO DISTRIBUTION_APPROVAL_FLAG;
         EXIT WHEN APPROVAL_CURSOR%NOTFOUND;
      
         IF (DISTRIBUTION_APPROVAL_FLAG = 'N') THEN
            INVOICE_APPROVAL_FLAG := 'N';
         ELSIF (DISTRIBUTION_APPROVAL_FLAG = 'T' AND
               (INVOICE_APPROVAL_FLAG <> 'N' OR INVOICE_APPROVAL_FLAG IS NULL)) THEN
            INVOICE_APPROVAL_FLAG := 'T';
         ELSIF (DISTRIBUTION_APPROVAL_FLAG = 'A' AND
               (INVOICE_APPROVAL_FLAG NOT IN ('N', 'T') OR INVOICE_APPROVAL_FLAG IS NULL)) THEN
            INVOICE_APPROVAL_FLAG := 'A';
         END IF;
      
      END LOOP;
   
      CLOSE APPROVAL_CURSOR;
   
      IF (INVOICE_APPROVAL_FLAG = 'A') THEN
         INVOICE_APPROVAL_STATUS := 'APPROVED';
      ELSIF (INVOICE_APPROVAL_FLAG IS NULL) THEN
         INVOICE_APPROVAL_STATUS := 'NEVER APPROVED';
      ELSIF (INVOICE_APPROVAL_FLAG = 'N') THEN
         INVOICE_APPROVAL_STATUS := 'NEEDS REAPPROVAL';
      ELSIF (INVOICE_APPROVAL_FLAG = 'T') THEN
         IF (ENCUMBRANCE_FLAG = 'Y') THEN
            INVOICE_APPROVAL_STATUS := 'NEEDS REAPPROVAL';
         ELSE
            INVOICE_APPROVAL_STATUS := 'APPROVED';
         END IF;
      END IF; -- invoice_approval_flag
   
      IF (INVOICE_APPROVAL_STATUS = 'APPROVED') THEN
         INVOICE_STATUS := 'UNACCOUNTED';
      ELSE
         INVOICE_STATUS := INVOICE_APPROVAL_STATUS; --'UNAPPROVED';
      END IF;
   
      RETURN(INVOICE_STATUS);
   END GET_INVOICE_STATUS;

   --add by is_chenmanqiong 20190729 TB WT-6015 start
   PROCEDURE CHECK_AP1(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Ap';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I            NUMBER;
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      --暂挂发票检查报表
      CURSOR CUR_AP_HOLD(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD'),
                ALC1.DESCRIPTION
           FROM AP_INVOICES_ALL AIA,
                AP_HOLDS_ALL    AHA,
                AP_LOOKUP_CODES ALC1
          WHERE AIA.INVOICE_ID = AHA.INVOICE_ID
            AND AHA.RELEASE_LOOKUP_CODE IS NULL
            AND ALC1.LOOKUP_TYPE(+) = 'HOLD CODE'
            AND ALC1.LOOKUP_CODE(+) = AHA.HOLD_LOOKUP_CODE
            AND AIA.ORG_ID = P_ORG_ID
            AND AIA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE;
      --需验证发票检查报表 ---------------------严重需要改进
      CURSOR CUR_AP_REVALID(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(AI.DOC_SEQUENCE_ID, NULL, AI.VOUCHER_NUM, AI.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AI.INVOICE_NUM,
                TO_CHAR(AI.INVOICE_DATE, 'YYYY-MM-DD'),
                FLV.MEANING --,get_invoice_status(ai.invoice_id) approval_status
           FROM AP_INVOICES_ALL      AI,
                PO_VENDORS           PV,
                FND_LOOKUP_VALUES_VL FLV
         --2014-04-28 modify begin
         /* WHERE  ai.invoice_id IN (SELECT aid.invoice_id
                                  FROM   ap_invoice_distributions_all aid
                                        ,ap_system_parameters_all     asp
                                  WHERE  aid.accrual_posted_flag = 'N'
                                  AND    nvl(asp.org_id
                                            ,-99) = nvl(aid.org_id
                                                        ,-99)
                                  AND    asp.accounting_method_option = 'Accrual'
                                  AND    (NOT EXISTS (SELECT 'a'
                                                      FROM   ap_holds_all  ah1
                                                            ,ap_hold_codes ahc1
                                                      WHERE  ah1.release_lookup_code IS NULL
                                                      AND    ahc1.postable_flag = 'N'
                                                      AND    ahc1.hold_lookup_code = ah1.hold_lookup_code
                                                      AND    ah1.invoice_id = aid.invoice_id))
                                  AND    aid.accounting_date BETWEEN l_start_date AND l_end_date
                                  AND    aid.org_id = p_org_id)
         AND    get_invoice_status(ai.invoice_id) != 'UNACCOUNTED';*/
          WHERE /* JIRA ERP-1250 Start */
         --  ai.gl_date BETWEEN l_start_date AND l_end_date
          AI.GL_DATE <= L_END_DATE
         /* JIRA ERP-1250 End */
          AND PV.VENDOR_ID = AI.VENDOR_ID
          AND AI.ORG_ID = P_ORG_ID
          AND FLV.LOOKUP_TYPE = 'NLS TRANSLATION'
          AND FLV.LOOKUP_CODE =
          AP_INVOICES_PKG.GET_APPROVAL_STATUS(AI.INVOICE_ID,
                                              AI.INVOICE_AMOUNT,
                                              AI.PAYMENT_STATUS_FLAG,
                                              AI.INVOICE_TYPE_LOOKUP_CODE)
          AND FLV.LOOKUP_CODE IN ('NEVER APPROVED', 'NEEDS REAPPROVAL', 'UNAPPROVED');
   
      -- 新增 未付预付款发票检查报表 --abby.tao@hand 2015-12-16 for 奥飞动漫
      CURSOR CUR_AP_UNP_PREPAY(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(APH.DOC_SEQUENCE_ID, NULL, APH.VOUCHER_NUM, APH.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                APH.INVOICE_NUM,
                TO_CHAR(APH.INVOICE_DATE, 'YYYY-MM-DD'),
                FLV.MEANING
           FROM AP_INVOICES_ALL      APH,
                FND_LOOKUP_VALUES_VL FLV
          WHERE 3 = 3 --aph.invoice_num = 'Y345602'
            AND APH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND APH.ORG_ID = P_ORG_ID
            AND APH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
            AND FLV.LOOKUP_TYPE = 'PREPAY STATUS'
            AND FLV.LOOKUP_CODE =
                AP_INVOICES_PKG.GET_APPROVAL_STATUS(APH.INVOICE_ID,
                                                    APH.INVOICE_AMOUNT,
                                                    APH.PAYMENT_STATUS_FLAG,
                                                    APH.INVOICE_TYPE_LOOKUP_CODE)
            AND FLV.LOOKUP_CODE = 'UNPAID';
      --到期远期票据检查报表
      CURSOR CUR_AP_FUTURE(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(AC.DOC_CATEGORY_CODE, NULL, AC.CHECK_VOUCHER_NUM, AC.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AC.CHECK_NUMBER,
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD'),
                TO_CHAR(AC.FUTURE_PAY_DUE_DATE, 'YYYY-MM-DD')
           FROM AP_CHECKS_ALL AC
          WHERE AC.STATUS_LOOKUP_CODE = 'ISSUED'
            AND AC.ORG_ID = P_ORG_ID
            AND TRUNC(AC.FUTURE_PAY_DUE_DATE) BETWEEN L_START_DATE AND L_END_DATE;
   
      --未确认批付款检查报表
      CURSOR CUR_AP_PAYBATCH(P_ORG_ID IN NUMBER) IS
         SELECT AISC.CHECKRUN_NAME
                --,aisc.bank_account_name
               ,
                CBA.BANK_ACCOUNT_NAME,
                TO_CHAR(AISC.CHECK_DATE, 'YYYY-MM-DD'),
                FLV.MEANING
           FROM AP_INV_SELECTION_CRITERIA_ALL AISC,
                FND_LOOKUP_VALUES_VL          FLV,
                --2014-05-07-8 add
                CE_BANK_ACCOUNTS CBA
          WHERE AISC.STATUS = FLV.LOOKUP_CODE
            AND FLV.LOOKUP_TYPE = 'CHECK BATCH STATUS'
            AND AISC.STATUS NOT IN ('CONFIRMED', 'CANCELED', 'QUICKCHECK')
            AND AISC.BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID(+)
               --AND    aisc.org_id = p_org_id
            AND TRUNC(AISC.CHECK_DATE) BETWEEN L_START_DATE AND L_END_DATE;
   
      --应付未入帐检查报表
      CURSOR CUR_AP_NOACCOUTED(P_ORG_ID IN NUMBER) IS
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM AP_INVOICES_ALL AIA,
                AP_LOOKUP_CODES ALC1
          WHERE ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
            AND AIA.ORG_ID = P_ORG_ID
            AND AP_INVOICES_PKG.GET_POSTING_STATUS(AIA.INVOICE_ID) = 'N'
            AND TRUNC(AIA.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
         /*AND EXISTS
         (SELECT 1
                  FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
                 WHERE AID.INVOICE_ID = AIA.INVOICE_ID
                   AND AID.POSTED_FLAG = 'N'
                   AND TRUNC(AID.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE)*/
         UNION ALL
         SELECT ALC1.DISPLAYED_FIELD,
                NVL(TO_CHAR(AC.DOC_SEQUENCE_VALUE), AC.CHECK_VOUCHER_NUM) CHECK_VOUCHER_NUM,
                TO_CHAR(AC.CHECK_NUMBER),
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD')
           FROM AP_PAYMENT_HISTORY_ALL   APH,
                AP_CHECKS_ALL            AC,
                AP_SYSTEM_PARAMETERS_ALL ASP,
                AP_LOOKUP_CODES          ALC1
          WHERE ALC1.LOOKUP_TYPE = 'PAYMENT TYPE'
            AND ALC1.LOOKUP_CODE = AC.PAYMENT_TYPE_FLAG
            AND APH.POSTED_FLAG IN ('N', 'S')
            AND APH.CHECK_ID = AC.CHECK_ID
            AND AC.ORG_ID = ASP.ORG_ID ---modify by ye.liu
            AND AC.ORG_ID = P_ORG_ID
            AND TRUNC(APH.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND (NVL(ASP.WHEN_TO_ACCOUNT_PMT, 'ALWAYS') = 'ALWAYS' OR
                (NVL(ASP.WHEN_TO_ACCOUNT_PMT, 'ALWAYS') = 'CLEARING ONLY' AND
                APH.TRANSACTION_TYPE IN ('PAYMENT CLEARING', 'PAYMENT UNCLEARING')))
         /*  UNION ALL
         SELECT alc1.displayed_field
               ,decode(aia.doc_sequence_id
                      ,NULL
                      ,aia.voucher_num
                      ,aia.doc_sequence_value) voucher_num
               ,aia.invoice_num
               ,to_char(aia.invoice_date
                       ,'YYYY-MM-DD')
         FROM   ap_invoice_payments_all  aip
               ,ap_invoices_all          aia
               ,ap_checks_all            ac
               ,ap_system_parameters_all asp
               ,ap_lookup_codes          alc1
         WHERE  alc1.lookup_type(+) = 'INVOICE TYPE'
         AND    alc1.lookup_code(+) = aia.invoice_type_lookup_code
         AND    ac.check_id = aip.check_id
         AND    ac.org_id = asp.org_id
         AND    ac.org_id = p_org_id
         AND    aia.invoice_id = aip.invoice_id
         AND    trunc(aip.accounting_date) BETWEEN l_start_date AND l_end_date
         AND    aip.posted_flag IN ('N'
                                   ,'S')
         AND    nvl(asp.when_to_account_pmt
                   ,'ALWAYS') = 'ALWAYS'*/ --modify by ye.liu
         ;
      --应付未过帐检查报表
   
      CURSOR CUR_AP_NOGLED(P_ORG_ID IN NUMBER) IS
         SELECT ALC1.DISPLAYED_FIELD,
                NVL(TO_CHAR(AC.DOC_SEQUENCE_VALUE), AC.CHECK_VOUCHER_NUM) CHECK_VOUCHER_NUM,
                TO_CHAR(AC.CHECK_NUMBER),
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD')
           FROM AP_CHECKS_ALL   AC,
                AP_LOOKUP_CODES ALC1
          WHERE ALC1.LOOKUP_TYPE = 'PAYMENT TYPE'
            AND ALC1.LOOKUP_CODE = AC.PAYMENT_TYPE_FLAG
            AND AC.ORG_ID = P_ORG_ID
               --2014-04-28 modify begin
               /* AND    EXISTS (SELECT 1
               FROM   ap_ae_headers_all        aha
                     ,ap_accounting_events_all aea
               WHERE  aha.accounting_event_id = aea.accounting_event_id
               AND    aha.gl_transfer_flag IN ('N')
               AND    aea.source_id = ac.check_id
               AND    aha.accounting_date BETWEEN l_start_date AND l_end_date
               AND    aea.source_table = 'AP_CHECKS')*/
            AND EXISTS
          (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES XTE,
                        XLA_EVENTS               XE,
                        XLA_AE_HEADERS           XAH
                  WHERE AC.CHECK_ID = XTE.SOURCE_ID_INT_1
                    AND XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND TRUNC(XAH.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE)
         --2014-04-28 modify end
         
         UNION ALL
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM AP_INVOICES_ALL AIA,
                AP_LOOKUP_CODES ALC1
          WHERE ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND AIA.ORG_ID = P_ORG_ID
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
               --2014-04-28 modify begin
               /* AND    EXISTS (SELECT 1
               FROM   ap_ae_headers_all        aha
                     ,ap_accounting_events_all aea
               WHERE  aha.accounting_event_id = aea.accounting_event_id
               AND    aha.accounting_date BETWEEN l_start_date AND l_end_date
               AND    aha.gl_transfer_flag IN ('N')
               AND    aea.source_id = aia.invoice_id
               AND    aea.source_table = 'AP_INVOICES');*/
            AND EXISTS
          (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES XTE,
                        XLA_EVENTS               XE,
                        XLA_AE_HEADERS           XAH
                  WHERE AIA.SET_OF_BOOKS_ID = XTE.LEDGER_ID
                    AND AIA.INVOICE_ID = XTE.SOURCE_ID_INT_1
                    AND XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND TRUNC(XAH.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE);
      --2014-04-28 modify end
   
      --应付传送错误检查报表
   
      CURSOR CUR_AP_GLERROR(P_ORG_ID IN NUMBER) IS
         SELECT ALC1.DISPLAYED_FIELD,
                NVL(TO_CHAR(AC.DOC_SEQUENCE_VALUE), AC.CHECK_VOUCHER_NUM) CHECK_VOUCHER_NUM,
                ALC2.DISPLAYED_FIELD,
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD')
           FROM AP_CHECKS_ALL            AC,
                AP_LOOKUP_CODES          ALC1,
                AP_AE_HEADERS_ALL        AHA,
                AP_ACCOUNTING_EVENTS_ALL AEA,
                AP_LOOKUP_CODES          ALC2
          WHERE ALC1.LOOKUP_TYPE = 'PAYMENT TYPE'
            AND ALC1.LOOKUP_CODE = AC.PAYMENT_TYPE_FLAG
            AND ALC2.LOOKUP_TYPE = 'POSTING EXCEPTIONS'
            AND ALC2.LOOKUP_CODE = AHA.GL_TRANSFER_ERROR_CODE
            AND AC.ORG_ID = P_ORG_ID
            AND TRUNC(AHA.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND AHA.ACCOUNTING_EVENT_ID = AEA.ACCOUNTING_EVENT_ID
            AND AHA.GL_TRANSFER_FLAG IN ('E')
            AND AEA.SOURCE_ID = AC.CHECK_ID
            AND AEA.SOURCE_TABLE = 'AP_CHECKS'
         UNION ALL
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                ALC2.DISPLAYED_FIELD,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM AP_INVOICES_ALL          AIA,
                AP_LOOKUP_CODES          ALC1,
                AP_AE_HEADERS_ALL        AHA,
                AP_ACCOUNTING_EVENTS_ALL AEA,
                AP_LOOKUP_CODES          ALC2
          WHERE ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
            AND ALC2.LOOKUP_TYPE = 'POSTING EXCEPTIONS'
            AND ALC2.LOOKUP_CODE = AHA.GL_TRANSFER_ERROR_CODE
            AND AHA.ACCOUNTING_EVENT_ID = AEA.ACCOUNTING_EVENT_ID
            AND AIA.ORG_ID = P_ORG_ID
            AND TRUNC(AHA.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND AHA.GL_TRANSFER_FLAG IN ('E')
            AND AEA.SOURCE_ID = AIA.INVOICE_ID
            AND AEA.SOURCE_TABLE = 'AP_INVOICES';
   
      V_SET_OF_BOOKS_ID NUMBER;
      V_DOC_ID          NUMBER;
   
      TYPE T_CUR IS REF CURSOR;
      CUR_DOC               T_CUR;
      V_SQL_STR             VARCHAR2(4000) := NULL;
      V_DOC_SEQUENCE_RECORD DOC_SEQUENCE_TYPE;
   
      V_DOC_SEQUENCE_VALUE_TEMP NUMBER := 0;
      V_COUNT                   NUMBER := 0;
      --  l_org_name              varchar2(100);
      -- v_line_str              varchar2(4000);
      --  v_sep       varchar2(20);
      --  V_LOOP_FLAG             BOOLEAN := TRUE;
      I_LOOP NUMBER := 1;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始应付关帐检查');
      END IF;
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'SQLAP',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      L_START_DATE := TO_DATE(TO_CHAR(L_START_DATE, 'YYYY-MM-DD'), 'YYYY-MM-DD');
      L_END_DATE   := TO_DATE(TO_CHAR(L_END_DATE, 'YYYY-MM-DD'), 'YYYY-MM-DD');
      LOG_MSG('l_start_date = ' || L_START_DATE);
      LOG_MSG('l_end_date = ' || L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_PENDING_INVOICE'); --'暂挂发票检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_HOLD(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_HOLD BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_HOLD;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_PENDING_INVOICE_COUNT'); --'暂挂发票数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: (应付发票付款管理职责) >> 发票 >> 录入 >> 发票'; -- g_txt_code('AP_PENDING_IVS_REMARK_CONT'); --'路径: (应付财务会计职责) >> 发票 >> 录入 >> 发票';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                   --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-007',
                                                                P_CHECK_ITEM      => '暂挂发票检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                 
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD2 := G_TXT_CODE('INVOICE_NUM'); --'发票编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE_DATE'); --'发票日期';
                  L_RECORD.TD4 := G_TXT_CODE('PENDING_REASON'); --'暂挂原因';
                  --REPORT_TR_HTML(3, L_RECORD);
               
                  /*FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := '需验证发票检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := '获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_REVALID(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_REVALID BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_REVALID;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := '组织';
               L_RECORD.TD2 := '需验证发票数';
               L_RECORD.TD3 := '备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '可运行''发票验证''请求成批验证发票';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-008',
                                                                P_CHECK_ITEM      => '需验证发票检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                 
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := '凭证编号';
                  L_RECORD.TD2 := '发票编号';
                  L_RECORD.TD3 := '发票日期';
                  L_RECORD.TD4 := '发票状态';
                  --REPORT_TR_HTML(3, L_RECORD);
               
                  /*FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --REPORT_TR_HTML(10, NULL);
   
      -- added  begin --未付预付款发票检查报表-- abby.tao@hand 2015-12-16---------------------------------------
      L_RECORD     := NULL;
      L_RECORD.TD1 := '未付预付款发票检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := '获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_UNP_PREPAY(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_UNP_PREPAY BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_UNP_PREPAY;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := '组织';
               L_RECORD.TD2 := '需完全支付预付款发票数';
               L_RECORD.TD3 := '备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: (应付发票付款管理职责) >> 发票 >> 录入 >> 发票';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-009',
                                                                P_CHECK_ITEM      => '未付预付款发票检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                 
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := '凭证编号';
                  L_RECORD.TD2 := '发票编号';
                  L_RECORD.TD3 := '发票日期';
                  L_RECORD.TD4 := '发票状态';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
      --REPORT_TR_HTML(10, NULL);
      ---add end---abby.tao@hand 2015-12-16----------------------------------------------------------------------------------------------
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_FUTURE_CHECK'); --'到期远期票据检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_FUTURE(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_FUTURE BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_FUTURE;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_FUTURE_CHECK_COUNT'); --'到期远期票据数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '可运行''更新到期应付票据状态'',以更新到期远期付款状态'; -- g_txt_code('AP_FUTURE_CHECK_REMARK_CONTEXT'); --'可运行''更新到期的远期付款状态'',以更新到期原期付款状态';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-010',
                                                                P_CHECK_ITEM      => '到期远期票据检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                     
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD2 := G_TXT_CODE('AP_NUM'); --'付款编号';
                  L_RECORD.TD3 := G_TXT_CODE('AP_DATE'); --'付款日期';
                  L_RECORD.TD4 := G_TXT_CODE('DUE_DATE'); --'到期日';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_BATCH'); --'未确认批付款检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_PAYBATCH(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_PAYBATCH BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_PAYBATCH;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_BATCH_COUNT'); --'未确认批付款数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: (应付发票付款管理职责) >> 付款 >> 录入 >> 付款管理器'; --g_txt_code('AP_BATCH_REMARK_CONTEXT'); --'路径: (应付财务会计职责) >> 付款 >> 录入 >> 付款批';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-011',
                                                                P_CHECK_ITEM      => '未确认批付款检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                     
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('AP_BATCH_NAME'); --'付款批名';
                  L_RECORD.TD2 := G_TXT_CODE('BANK_ACCOUNT'); --'银行帐户';
                  L_RECORD.TD3 := G_TXT_CODE('AP_DATE'); --'付款日期';
                  L_RECORD.TD4 := G_TXT_CODE('STATUS'); --'状态';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_UNPOSTED'); --'应付未入帐检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_NOACCOUTED(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_NOACCOUTED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_NOACCOUTED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_UNPOSTED_COUNT'); --'未入帐应付数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AP_UNPOSTED_REMARK_CONTEXT'); --'可运行''应付帐款管理系统会计核算流程''请求成批创建会计科目';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-012',
                                                                P_CHECK_ITEM      => '应付未入帐检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                     
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/CHECK_NUM'); --'发票/付款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/CHECK_DATE'); --'发票/付款日期';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_UNGLED'); --'应付未过帐检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_NOGLED(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_NOGLED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_NOGLED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_UNGLED_COUNT'); --'未过帐应付数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AP_UNGLED_REMARK_CONTEXT'); --'可运行''将应付帐款传送至总帐''请求,将应付会计分录传送至总帐';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-013',
                                                                P_CHECK_ITEM      => '应付未过帐检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                     
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/CHECK_NUM'); --'发票/付款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/CHECK_DATE'); --'发票/付款日期';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
      
      --add by is_chenmanqiong 20190729 TB WT-6015 start
      IF L_START_DATE IS NOT NULL AND L_END_DATE IS NOT NULL THEN
        FOR I IN 1 .. G_ORG_DATA.COUNT
           LOOP
           IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
                 G_TD_REC_DATA.DELETE;
                 OPEN CUR_AP_GLERROR(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
                 FETCH CUR_AP_GLERROR BULK COLLECT
                    INTO G_TD_REC_DATA;
                 CLOSE CUR_AP_GLERROR;
                 
                 L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
                 IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AP-014',
                                                                P_CHECK_ITEM      => '应付传送错误检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                    
                 END IF;
           END IF;  
        END LOOP;         
      END IF;
      --add by is_chenmanqiong 20190729 TB WT-6015 end  
   

      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_AP1;   
   PROCEDURE CHECK_AR1(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Ar';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      I            NUMBER;
      L_RECORD2    TD_RECORD2;
   
      L_RECORD TD_RECORD;
      --应收自动开票接口行检查报表
      CURSOR CUR_AR_INTERFACE(P_ORG_ID IN NUMBER) IS
         SELECT --batch_source_name,
          H.ACCOUNT_NUMBER,
          HP.PARTY_NAME,
          SALES_ORDER,
          SALES_ORDER_LINE,
          TO_CHAR(SALES_ORDER_DATE, 'YYYY-MM-DD'),
          RLA.AMOUNT,
          TO_CHAR(RLA.INTERFACE_LINE_ID) -- abby.tao 2015-12-28
           FROM AR.RA_INTERFACE_LINES_ALL RLA,
                HZ_CUST_ACCOUNTS          H,
                HZ_PARTIES                HP
          WHERE 3 = 3
            AND RLA.ORIG_SYSTEM_BILL_CUSTOMER_ID = H.CUST_ACCOUNT_ID
            AND H.PARTY_ID = HP.PARTY_ID
            AND RLA.INTERFACE_STATUS IS NULL
            AND RLA.LINK_TO_LINE_ID IS NULL
            AND RLA.ORG_ID = P_ORG_ID
						AND RLA.INTERFACE_LINE_CONTEXT <> 'OA_IMPORTED' --add by vinsion@2025-08-07
            AND ((RLA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE) OR RLA.GL_DATE IS NULL)
            AND EXISTS (SELECT 1
                   FROM RA_INTERFACE_ERRORS_ALL R
                  WHERE R.INTERFACE_LINE_ID = RLA.INTERFACE_LINE_ID)
          ORDER BY SALES_ORDER,
                   SALES_ORDER_LINE;
   
      --未完成事务处理检查报表
      CURSOR CUR_AR_NOCOMPLETE(P_ORG_ID IN NUMBER) IS
         SELECT RTT.NAME,
                TRX.DOC_SEQUENCE_VALUE,
                TRX.TRX_NUMBER,
                TO_CHAR(TRX.TRX_DATE, 'YYYY-MM-DD')
           FROM RA_CUSTOMER_TRX_ALL          TRX,
                RA_CUST_TRX_TYPES_ALL        RTT,
                RA_CUST_TRX_LINE_GL_DIST_ALL DIST
          WHERE TRX.CUST_TRX_TYPE_ID = RTT.CUST_TRX_TYPE_ID
            AND TRX.COMPLETE_FLAG = 'N'
            AND TRX.ORG_ID = P_ORG_ID
            AND RTT.ORG_ID = P_ORG_ID
            AND DIST.LATEST_REC_FLAG(+) = 'Y'
            AND DIST.CUSTOMER_TRX_ID(+) = TRX.CUSTOMER_TRX_ID
            AND NVL(DIST.ACCOUNT_CLASS, 'REC') = 'REC'
            AND DIST.GL_DATE BETWEEN L_START_DATE AND L_END_DATE;
   
      --
      --应收未入账检查报表 2014-05-07 add
      CURSOR CUR_AR_NOACCOUTED(P_ORG_ID IN NUMBER) IS
         SELECT CTT.NAME
                --,ct.attribute1
               ,
                AC.CUSTOMER_NAME,
                CT.TRX_NUMBER,
                TO_CHAR(GD.GL_DATE, 'yyyy-mm-dd')
           FROM RA_CUST_TRX_LINE_GL_DIST_ALL GD,
                RA_CUSTOMER_TRX              CT,
                RA_CUST_TRX_TYPES_ALL        CTT,
                AR_LOOKUPS                   L1,
                AR_CUSTOMERS                 AC
          WHERE CT.CUSTOMER_TRX_ID = GD.CUSTOMER_TRX_ID
            AND 'REC' = GD.ACCOUNT_CLASS
            AND 'Y' = GD.LATEST_REC_FLAG
            AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
            AND GD.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND CTT.ORG_ID = CT.ORG_ID
            AND CT.ORG_ID = P_ORG_ID
            AND L1.LOOKUP_TYPE = 'ARRGTA_CATEGORIES'
            AND L1.LOOKUP_CODE = DECODE(CTT.TYPE, 'CB', 'CB', 'CM', 'CM', 'DM', 'DM', 'INV')
            AND ARPT_SQL_FUNC_UTIL.GET_POSTED_FLAG(CT.CUSTOMER_TRX_ID,
                                                   CTT.POST_TO_GL,
                                                   CT.COMPLETE_FLAG) = 'N'
            AND AC.CUSTOMER_ID = CT.BILL_TO_CUSTOMER_ID
            AND EXISTS (SELECT 1
                   FROM XLA_EVENTS XLE,
                        --xla_transaction_entities_upg ent
                        XLA.XLA_TRANSACTION_ENTITIES ENT
                  WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
                    AND ENT.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO  2015-12-17
                    AND XLE.APPLICATION_ID = 222 --ABBY.TAO  2015-12-17
                 )
         UNION ALL
         SELECT DECODE(AL.MEANING, '现金', '标准', AL.MEANING)
                --,ac.attribute1
               ,
                HP.PARTY_NAME,
                AC.RECEIPT_NUMBER,
                TO_CHAR(CRH.GL_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL        AC,
                AR_LOOKUPS                  AL,
                AR_CASH_RECEIPT_HISTORY_ALL CRH,
                HZ_CUST_SITE_USES_ALL       SITE_USES,
                HZ_CUST_ACCT_SITES_ALL      HCAS,
                HZ_CUST_ACCOUNTS            HCA,
                HZ_PARTIES                  HP
          WHERE CRH.POSTABLE_FLAG = 'Y'
            AND AC.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND AL.LOOKUP_TYPE = 'PAYMENT_CATEGORY_TYPE'
            AND AL.LOOKUP_CODE = AC.TYPE
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
               -- AND (crh.posting_control_id = -3 OR crh.posting_control_id is NULL)
            AND CRH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND AC.ORG_ID = P_ORG_ID
            AND AC.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_EVENTS XLE,
                        --xla_transaction_entities_upg ent
                        XLA.XLA_TRANSACTION_ENTITIES ENT
                  WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.SOURCE_ID_INT_1 = AC.CASH_RECEIPT_ID
                    AND ENT.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XLE.APPLICATION_ID = 222);
   
      --应收未传送总账检查报表
      CURSOR CUR_AR_NOGLED(P_ORG_ID IN NUMBER) IS
      --2014-04-29 add end
         SELECT --al.meaning line_type
         --,adj.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          ADJ.ADJUSTMENT_NUMBER,
          TO_CHAR(ADJ.GL_DATE, 'yyyy-mm-dd')
           FROM AR_ADJUSTMENTS_ALL ADJ
                -- ,ar_lookups          al
               ,
                RA_CUSTOMER_TRX_ALL   CT,
                AR_CUSTOMERS          AC,
                RA_CUST_TRX_TYPES_ALL CTT
          WHERE /*adj.posting_control_id = -3
                                                                  AND*/
         -- al.lookup_type = 'ARRGTA_CATEGORIES'
         --   AND    al.lookup_code = 'ADJ'
         --AND
          NVL(ADJ.POSTABLE, 'Y') = 'Y'
          AND ADJ.CUSTOMER_TRX_ID = CT.CUSTOMER_TRX_ID(+)
          AND ADJ.ORG_ID = P_ORG_ID
          AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
          AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
          AND ADJ.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
          AND EXISTS (SELECT 1
             FROM --xla_transaction_entities_upg xte,
                  XLA.XLA_TRANSACTION_ENTITIES XTE,
                  XLA_EVENTS                   XE,
                  XLA_AE_HEADERS               XAH
            WHERE XTE.ENTITY_ID = XE.ENTITY_ID
              AND XE.EVENT_ID = XAH.EVENT_ID
              AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
              AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
              AND XTE.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO 2015-12-17
              AND XTE.APPLICATION_ID = 222)
         UNION ALL
         --
         SELECT /*nvl(l1.meaning
                                                               ,'Credit Memos') line_type*/
         --,ct.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          CT.TRX_NUMBER,
          TO_CHAR(CT.TRX_DATE, 'yyyy-mm-dd')
           FROM AR_RECEIVABLE_APPLICATIONS_ALL RA,
                RA_CUSTOMER_TRX_ALL            CT
                --,ar_lookups                     l1
               ,
                AR_CUSTOMERS          AC,
                RA_CUST_TRX_TYPES_ALL CTT
          WHERE RA.CUSTOMER_TRX_ID = CT.CUSTOMER_TRX_ID
               --AND    ra.posting_control_id = -3
            AND NVL(RA.POSTABLE, 'Y') = 'Y'
            AND NVL(RA.CONFIRMED_FLAG, 'Y') = 'Y'
            AND RA.APPLICATION_TYPE || '' = 'CM'
            AND RA.STATUS || '' = 'APP'
            AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
               -- AND    l1.lookup_type = 'ARRGTA_CATEGORIES'
               --  AND    l1.lookup_code = 'CMAPP'
            AND RA.ORG_ID = P_ORG_ID
            AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
            AND RA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
                    AND XTE.APPLICATION_ID = 222)
         UNION ALL
         
         SELECT --l1.meaning line_type
         -- ,ct.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          CT.TRX_NUMBER, --发票编号
          TO_CHAR(CT.TRX_DATE, 'yyyy-mm-dd')
           FROM RA_CUSTOMER_TRX_ALL          CT,
                RA_CUST_TRX_TYPES_ALL        CTT,
                RA_CUST_TRX_LINE_GL_DIST_ALL CTLGD
                -- ,ar_lookups                   l1
               ,
                AR_CUSTOMERS AC
          WHERE CT.COMPLETE_FLAG = 'Y'
            AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
            AND CT.CUSTOMER_TRX_ID = CTLGD.CUSTOMER_TRX_ID
            AND (CTLGD.ACCOUNT_SET_FLAG = 'N' OR
                (CTLGD.LATEST_REC_FLAG = 'Y' AND CTLGD.ACCOUNT_CLASS = 'REC' AND
                CTLGD.ACCOUNT_SET_FLAG = 'Y'))
               --AND    ctlgd.posting_control_id = -3
            AND CTT.ORG_ID = P_ORG_ID
            AND CT.ORG_ID = P_ORG_ID
            AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
            AND CTLGD.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
               /*AND    l1.lookup_type = 'ARRGTA_CATEGORIES'
               AND    l1.lookup_code = decode(ctt.type
                                             ,'CB'
                                             ,'CB'
                                             ,'CM'
                                             ,'CM'
                                             ,'DM'
                                             ,'DM'
                                             ,'INV')*/
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
                    AND XTE.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         UNION ALL
         --
         SELECT --'Bills Receivables' line_type
         --,ct.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          CT.TRX_NUMBER,
          TO_CHAR(CT.TRX_DATE, 'yyyy-mm-dd')
           FROM RA_CUSTOMER_TRX_ALL        CT,
                RA_CUST_TRX_TYPES_ALL      CTT,
                AR_TRANSACTION_HISTORY_ALL TH,
                AR_CUSTOMERS               AC
          WHERE /*th.posting_control_id = -3
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               AND*/
          TH.POSTABLE_FLAG = 'Y'
          AND TH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
          AND CT.CUSTOMER_TRX_ID = TH.CUSTOMER_TRX_ID
          AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
          AND CTT.TYPE = 'BR'
          AND TH.ORG_ID = P_ORG_ID
          AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
          AND EXISTS (SELECT 1
             FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                  XLA_EVENTS                   XE,
                  XLA_AE_HEADERS               XAH
            WHERE XTE.ENTITY_ID = XE.ENTITY_ID
              AND XE.EVENT_ID = XAH.EVENT_ID
              AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
              AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
              AND XTE.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO 2015-12-17
              AND XTE.APPLICATION_ID = 222)
         
         UNION ALL
         SELECT L4.MEANING LINE_TYPE
                --,cr.doc_sequence_value
               ,
                HP.PARTY_NAME,
                CR.RECEIPT_NUMBER,
                TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL        CR,
                AR_CASH_RECEIPT_HISTORY_ALL CRH,
                AR_LOOKUPS                  L4,
                HZ_CUST_SITE_USES_ALL       SITE_USES,
                HZ_CUST_ACCT_SITES_ALL      HCAS,
                HZ_CUST_ACCOUNTS            HCA,
                HZ_PARTIES                  HP
          WHERE CR.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND CRH.POSTABLE_FLAG = 'Y'
            AND CR.TYPE = 'MISC'
               --AND    crh.posting_control_id = -3
            AND L4.LOOKUP_CODE = 'MISC'
            AND L4.LOOKUP_TYPE = 'TRANSACTION TYPE'
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
            AND CRH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND CR.ORG_ID = P_ORG_ID
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         UNION ALL
         SELECT L4.MEANING LINE_TYPE
                --,cr.doc_sequence_value
               ,
                HP.PARTY_NAME,
                CR.RECEIPT_NUMBER,
                TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL           CR,
                AR_MISC_CASH_DISTRIBUTIONS_ALL MCD,
                AR_CASH_RECEIPT_HISTORY        CRH,
                AR_LOOKUPS                     L4,
                HZ_CUST_SITE_USES_ALL          SITE_USES,
                HZ_CUST_ACCT_SITES_ALL         HCAS,
                HZ_CUST_ACCOUNTS               HCA,
                HZ_PARTIES                     HP
          WHERE CR.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
               --AND    mcd.posting_control_id = -3
            AND MCD.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND MCD.CASH_RECEIPT_ID = CR.CASH_RECEIPT_ID(+)
            AND L4.LOOKUP_TYPE = 'TRANSACTION TYPE'
            AND L4.LOOKUP_CODE = 'MISC'
            AND MCD.ORG_ID = P_ORG_ID
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         
         UNION ALL
         --
         SELECT --l5.meaning line_type
         --,cr.doc_sequence_value
          DECODE(CR.TYPE, 'CASH', '标准', '杂项'),
          HP.PARTY_NAME,
          CR.RECEIPT_NUMBER,
          TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL           CR,
                AR_RECEIVABLE_APPLICATIONS_ALL RA,
                AR_CASH_RECEIPT_HISTORY_ALL    CRH
                --,ar_lookups                     l5
               ,
                HZ_CUST_SITE_USES_ALL  SITE_USES,
                HZ_CUST_ACCT_SITES_ALL HCAS,
                HZ_CUST_ACCOUNTS       HCA,
                HZ_PARTIES             HP
          WHERE CR.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
               --AND    ra.posting_control_id = -3
            AND NVL(RA.POSTABLE, 'Y') = 'Y'
            AND NVL(RA.CONFIRMED_FLAG, 'Y') = 'Y'
               --AND    l5.lookup_type = 'ARRGTA_CATEGORIES'
               -- AND    l5.lookup_code = 'CCURR'
            AND RA.APPLICATION_TYPE = 'CASH'
            AND RA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND RA.CASH_RECEIPT_ID = CR.CASH_RECEIPT_ID(+)
            AND RA.AMOUNT_APPLIED_FROM IS NULL
            AND RA.ORG_ID = P_ORG_ID
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         
         UNION
         
         SELECT --l.meaning line_type
         -- ,cr.doc_sequence_value
          DECODE(CR.TYPE, 'CASH', '标准', '杂项'),
          HP.PARTY_NAME,
          CR.RECEIPT_NUMBER,
          TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL        CR,
                AR_CASH_RECEIPT_HISTORY_ALL CRH
                -- ,ar_lookups                  l
               ,
                HZ_CUST_SITE_USES_ALL  SITE_USES,
                HZ_CUST_ACCT_SITES_ALL HCAS,
                HZ_CUST_ACCOUNTS       HCA,
                HZ_PARTIES             HP
          WHERE CRH.CASH_RECEIPT_ID = CR.CASH_RECEIPT_ID
            AND CR.TYPE != 'MISC'
            AND CRH.POSTABLE_FLAG = 'Y'
            AND CR.SET_OF_BOOKS_ID = 1
               --AND    crh.posting_control_id = -3
            AND CRH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND CR.ORG_ID = P_ORG_ID
               --AND    l.lookup_type = 'ARRGTA_CATEGORIES'
               --AND    l.lookup_code = 'TRADE'
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222);
   
      V_SET_OF_BOOKS_ID NUMBER;
      V_DOC_ID          NUMBER;
   
      TYPE T_CUR IS REF CURSOR;
      CUR_DOC                   T_CUR;
      V_SQL_STR                 VARCHAR2(4000) := NULL;
      V_DOC_SEQUENCE_RECORD     DOC_SEQUENCE_TYPE;
      V_DOC_SEQUENCE_VALUE_TEMP NUMBER := 0;
      V_COUNT                   NUMBER := 0;
      I_LOOP                    NUMBER := 1;
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始应收关帐检查');
      END IF;
   
      LOG_MSG('  开始应收自动开票接口行检查报表 :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      --应收自动开票接口行检查报表
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'AR',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      L_RECORD2.TD1 := G_TXT_CODE('AR_AUIVS'); --'应收自动开票接口行检查报表';
      --report_tr_html(1, l_record);
      --REPORT_TR_HTML2(1, L_RECORD2);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD2     := NULL;
         L_RECORD2.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         -- report_tr_html(11, l_record);
         --REPORT_TR_HTML2(9, L_RECORD2);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA2.DELETE;
               OPEN CUR_AR_INTERFACE(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_INTERFACE BULK COLLECT
                  INTO G_TD_REC_DATA2;
               CLOSE CUR_AR_INTERFACE;
            
               L_RECORD2     := NULL;
               L_RECORD2.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD2.TD2 := '接口错误数'; --g_txt_code('UNFINISHED_TRX_COUNT'); --'未完成事务处理数';
               L_RECORD2.TD3 := G_TXT_CODE('REMARK'); --'备注';
               -- report_tr_html(2, l_record);
               --REPORT_TR_HTML2(2, L_RECORD2);
            
               L_RECORD2.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD2.TD2 := G_TD_REC_DATA2.COUNT;
               L_RECORD2.TD3 := G_TXT_CODE('AR_AUIVS_REMARK_CONTEXT'); --'根据错误信息调整具体的事务处理';
               --REPORT_TR_HTML2(-2, L_RECORD2);
            
               IF G_TD_REC_DATA2.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AR-002',
                                                                P_CHECK_ITEM      => '应收自动开票接口行检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end
                  
                  L_RECORD2     := NULL;
                  L_RECORD2.TD1 := '客户编号'; -- g_txt_code('SALES_ORGER'); --'销售订单';
                  L_RECORD2.TD2 := '客户名称'; -- g_txt_code('SALES_ORDER_LINE'); --'销售订单行';
                  L_RECORD2.TD3 := '销售订单号'; --g_txt_code('SALES_ORDER_DATE'); --'销售订单日期';
                  L_RECORD2.TD4 := '行号'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  L_RECORD2.TD5 := '销售订单日期'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  L_RECORD2.TD6 := '金额'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  L_RECORD2.TD7 := '错误消息'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  -- report_tr_html(3, l_record);
                  /*REPORT_TR_HTML2(3, L_RECORD2);
               
                  FOR J IN 1 .. G_TD_REC_DATA2.COUNT
                  LOOP
                     L_RECORD2.TD1 := G_TD_REC_DATA2(J).TD1;
                     L_RECORD2.TD2 := G_TD_REC_DATA2(J).TD2;
                     L_RECORD2.TD3 := G_TD_REC_DATA2(J).TD3;
                     L_RECORD2.TD4 := G_TD_REC_DATA2(J).TD4;
                     L_RECORD2.TD5 := G_TD_REC_DATA2(J).TD5;
                     L_RECORD2.TD6 := G_TD_REC_DATA2(J).TD6;
                     L_RECORD2.TD7 := GET_AR_INTERFACE_ERR(TO_NUMBER(G_TD_REC_DATA2(J).TD7)); -- abby.tao 2015-12-28
                     -- report_tr_html(-3, l_record);
                     REPORT_TR_HTML2(-3, L_RECORD2);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --REPORT_TR_HTML(10, NULL);
   
      LOG_MSG(' 开始未完成事务处理检查报表    :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      L_RECORD.TD1 := G_TXT_CODE('AR_UNFINISHED'); --'未完成事务处理检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AR_NOCOMPLETE(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_NOCOMPLETE BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AR_NOCOMPLETE;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('UNFINISHED_TRX_COUNT'); --'未完成事务处理数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: 事务处理 >> 事务处理'; --g_txt_code('AR_UNFINISHED_REMARK_CONTEXT'); --'路径: 事务处理 >> 事务处理';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AR-003',
                                                                P_CHECK_ITEM      => '未完成事务处理检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end                 
               
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类型';
                  L_RECORD.TD2 := G_TXT_CODE('DOCUMENT_NUM'); --'单据编号';
                  L_RECORD.TD3 := G_TXT_CODE('TRX_NUM'); --'事务处理编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE_DATE'); --'发票日期';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --2014-05-07 add begin
      --REPORT_TR_HTML(10, NULL);
      LOG_MSG(' 开始应收未入帐检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
   
      L_RECORD.TD1 := G_TXT_CODE('AR_UNPOSTED'); --'应收未入帐检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AR_NOACCOUTED(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_NOACCOUTED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AR_NOACCOUTED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AR_UNPOSTED_COUNT'); --'未入帐应收数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AP_UNPOSTED_REMARK_CONTEXT'); --'可运行''总帐管理系统传送程序''将未过帐应收发票、收款传送至总帐';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AR-004',
                                                                P_CHECK_ITEM      => '应收未入账检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end
                 
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('CUSTOMER'); --'客户';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/AR_NUM'); --'发票/收款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/AR_DATE'); --'发票/收款日期';
               
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
      --2014-05-7 add end
   
      --REPORT_TR_HTML(10, NULL);
      LOG_MSG(' 开始应收未传送总账检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      L_RECORD.TD1 := G_TXT_CODE('AR_UNGLED'); --'应收未传送总账检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         --REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AR_NOGLED /*cur_ar_noaccouted*/
               (P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_NOGLED /*cur_ar_noaccouted*/
               BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AR_NOGLED /*cur_ar_noaccouted*/
               ;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AR_UNGLED_COUNT'); --'未过帐应收数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AR_UNGLED_REMARK_CONTEXT'); --'可运行''总帐管理系统传送程序''将未过帐应收发票、收款传送至总帐';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_ORG_DATA(I).ORG_ID,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'AR-005',
                                                                P_CHECK_ITEM      => '应收未传送总账检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end
                 
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); -- g_txt_code('REMARK'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('CUSTOMER'); --g_txt_code('DOCUMENT_NUM'); --'单据编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/AR_NUM'); --'发票/收款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/AR_DATE'); --'发票/收款日期';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      LOG_MSG(' 开始应收事务处理凭证断号检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      -- add  begin 应收事务处理断号检查报表abby.tao@2015-12-16 -------------------------------------------------------------------
      --REPORT_TR_HTML(10, NULL);
      L_RECORD                  := NULL;
      L_RECORD.TD1              := '应收事务处理凭证断号检查报表';
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
      --REPORT_TR_HTML(1, L_RECORD);
   
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            --REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            --REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            --REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'AR'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'RA_CUSTOMER_TRX_ALL';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
               
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM RA_CUSTOMER_TRX_ALL  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               ' AND A.ORG_ID = ' || G_ORG_DATA(I).ORG_ID ||
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        --REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 应收事务处理断号检查报表abby.tao
   
      LOG_MSG(' 开始应收收款凭证断号检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      -- add  begin 应收收款凭证断号检查报表abby.tao@2015-12-16 -------------------------------------------------------------------
      --REPORT_TR_HTML(10, NULL);
      L_RECORD     := NULL;
      L_RECORD.TD1 := '应收收款凭证断号检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            --REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            --REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            --REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'AR'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'AR_CASH_RECEIPTS_ALL';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
               
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM AR_CASH_RECEIPTS_ALL  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               ' AND A.ORG_ID = ' || G_ORG_DATA(I).ORG_ID ||
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        --REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 应收收款凭证断号检查报表abby.tao
      --REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成应收关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_AR1;   
   
   PROCEDURE CHECK_FA1(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Fa';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
   
      --2014-05-07 add
      CURSOR FA_UNGLED(P_BOOK_TYPE_CODE IN VARCHAR2,
                       P_START_DATE     IN DATE,
                       P_END_DATE       IN DATE) IS
         SELECT EVENT_TYPE_NAME,
                PRINT_STATUS,
                EVENT_DATE,
                ASSET_NUM
           FROM (SELECT XTT.NAME EVENT_TYPE_NAME,
                        TO_CHAR(XLE.EVENT_DATE, 'yyyy-mm-dd') EVENT_DATE,
                        XLO1.MEANING PRINT_STATUS,
                        CASE
                           WHEN XET.EVENT_CLASS_CODE = 'DEPRECIATION' THEN
                            (SELECT FADEV.ASSET_NUMBER
                               FROM FA_DEPRN_EVENTS_V FADEV
                              WHERE FADEV.EVENT_ID = XLE.EVENT_ID
                                AND FADEV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                           ELSE
                            (SELECT FATV.ASSET_NUMBER
                               FROM FA_TRANSACTIONS_V FATV
                              WHERE TO_CHAR(FATV.TRANSACTION_HEADER_ID) =
                                    TO_CHAR(ENT.TRANSACTION_NUMBER)
                                AND FATV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                        END ASSET_NUM,
                        ENT.TRANSACTION_NUMBER
                   FROM XLA_EVENTS               XLE,
                        XLA_TRANSACTION_ENTITIES ENT,
                        XLA_SUBLEDGERS           XLS,
                        GL_PERIOD_STATUSES       GPS,
                        GL_LEDGERS               GLD,
                        XLA_EVENT_TYPES_B        XET,
                        XLA_LOOKUPS              XLO1,
                        XLA_LEDGER_OPTIONS       XLP,
                        XLA_EVENT_TYPES_TL       XTT
                  WHERE XLS.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.LEDGER_ID = GPS.LEDGER_ID
                    AND GPS.APPLICATION_ID = 101
                    AND XLE.EVENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE
                    AND GPS.ADJUSTMENT_PERIOD_FLAG <> 'Y'
                    AND GLD.LEDGER_ID = ENT.LEDGER_ID
                    AND XTT.APPLICATION_ID = XET.APPLICATION_ID
                    AND XTT.EVENT_TYPE_CODE = XET.EVENT_TYPE_CODE
                    AND XTT.EVENT_CLASS_CODE = XET.EVENT_CLASS_CODE
                    AND XTT.ENTITY_CODE = XET.ENTITY_CODE
                    AND XTT.LANGUAGE = USERENV('LANG')
                    AND XET.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XET.EVENT_TYPE_CODE = XLE.EVENT_TYPE_CODE
                    AND XLO1.LOOKUP_TYPE = 'XLA_EVENT_STATUS'
                    AND XLO1.LOOKUP_CODE = XLE.EVENT_STATUS_CODE
                    AND ENT.LEDGER_ID = XLP.LEDGER_ID
                    AND ENT.APPLICATION_ID = XLP.APPLICATION_ID
                    AND XLP.CAPTURE_EVENT_FLAG = 'Y'
                    AND XLE.EVENT_DATE BETWEEN P_START_DATE AND P_END_DATE
                    AND NOT EXISTS (SELECT AEH.EVENT_ID
                           FROM XLA_AE_HEADERS AEH
                          WHERE AEH.APPLICATION_ID = XLE.APPLICATION_ID
                            AND AEH.EVENT_ID = XLE.EVENT_ID)
                 UNION
                 SELECT XTT.NAME EVENT_TYPE_NAME,
                        TO_CHAR(AEH.ACCOUNTING_DATE, 'YYYY-MM-DD') EVENT_DATE,
                        XLO4.MEANING PRINT_STATUS,
                        CASE
                           WHEN XET.EVENT_CLASS_CODE = 'DEPRECIATION' THEN
                            (SELECT FADEV.ASSET_NUMBER
                               FROM FA_DEPRN_EVENTS_V FADEV
                              WHERE FADEV.EVENT_ID = XLE.EVENT_ID
                                AND FADEV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                           ELSE
                            (SELECT FATV.ASSET_NUMBER
                               FROM FA_TRANSACTIONS_V FATV
                              WHERE TO_CHAR(FATV.TRANSACTION_HEADER_ID) =
                                    TO_CHAR(ENT.TRANSACTION_NUMBER)
                                AND FATV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                        END ASSET_NUM
                        
                       ,
                        ENT.TRANSACTION_NUMBER
                   FROM XLA_AE_HEADERS           AEH,
                        XLA_EVENTS               XLE,
                        XLA_TRANSACTION_ENTITIES ENT,
                        XLA_SUBLEDGERS           XLS,
                        GL_PERIOD_STATUSES       GPS,
                        GL_LEDGERS               GLD,
                        XLA_EVENT_TYPES_B        XET,
                        XLA_LOOKUPS              XLO4,
                        XLA_EVENT_TYPES_TL       XTT
                  WHERE XLS.APPLICATION_ID = AEH.APPLICATION_ID
                    AND AEH.EVENT_ID = XLE.EVENT_ID
                    AND AEH.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND XLE.APPLICATION_ID = ENT.APPLICATION_ID
                    AND AEH.PERIOD_NAME = GPS.PERIOD_NAME
                    AND AEH.LEDGER_ID = GPS.LEDGER_ID
                    AND GPS.APPLICATION_ID = 101
                    AND GLD.LEDGER_ID = AEH.LEDGER_ID
                    AND XTT.EVENT_TYPE_CODE = XET.EVENT_TYPE_CODE
                    AND XTT.EVENT_CLASS_CODE = XET.EVENT_CLASS_CODE
                    AND XTT.ENTITY_CODE = XET.ENTITY_CODE
                    AND XTT.LANGUAGE = USERENV('LANG')
                    AND XET.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XET.EVENT_TYPE_CODE = AEH.EVENT_TYPE_CODE
                    AND AEH.GL_TRANSFER_STATUS_CODE IN ('N', 'E')
                    AND XLO4.LOOKUP_TYPE = 'XLA_ACCOUNTING_ENTRY_STATUS'
                    AND XLO4.LOOKUP_CODE = AEH.ACCOUNTING_ENTRY_STATUS_CODE
                    AND AEH.ACCOUNTING_DATE BETWEEN P_START_DATE AND P_END_DATE)
          WHERE ASSET_NUM IS NOT NULL
          ORDER BY EVENT_TYPE_NAME,
                   ASSET_NUM;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);   
   
      --2014-05-07 add begin
      L_RECORD.TD1 := G_TXT_CODE('FA_UNGLED'); --'资产未入账及未传送总账检查报表';
      --REPORT_TR_HTML(1, L_RECORD);
   
      IF G_FA_BOOK_TYPE_DATA.COUNT = 0 THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('FA_UNSET_SECURITY'); --'尚未设置安全性配置文件';
         --REPORT_TR_HTML(11, L_RECORD);
      END IF;
   
      FOR I IN 1 .. G_FA_BOOK_TYPE_DATA.COUNT
      LOOP
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => 'Check_Fa_Flag');
         END IF;
      
         IF CHECK_FA_FLAG(G_FA_BOOK_TYPE_DATA(I).OPERATING_UNIT) THEN
            --------------------------------------------------
            FND_FILE.PUT_LINE(FND_FILE.LOG,
                              'G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE:' || I || ':' || G_FA_BOOK_TYPE_DATA(I)
                              .BOOK_TYPE_CODE);
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'OFA',
                            P_BOOK_TYPE_CODE  => G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('FA_BOOK'); --'资产帐簿';
               L_RECORD.TD2 := G_TXT_CODE('QUANTITY'); --'数量';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_FA_PERIOD_FAILURE'); --'获取资产会计期间失败';
               --REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               OPEN FA_UNGLED(G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE, L_START_DATE, L_END_DATE);
               FETCH FA_UNGLED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE FA_UNGLED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('FA_BOOK'); --'资产帐簿';
               L_RECORD.TD2 := G_TXT_CODE('QUANTITY'); --'数量';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               --REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('FA_UNGLED_REMARK_CONTEXT1') ||
                               G_TXT_CODE('FA_UNGLED_REMARK_CONTEXT2'); --'可运行 创建会计科目 - 资产 请求创建会计科目，并运行 将日记帐分录传送至 GL - 资产 请求将分录传送总账';
               --REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                 
                  --mod by is_chenmanqiong 20190729 TB WT-6015 start
                  CUX_SYS_CHECK_REPORT_PKG.INSERT_DATA_TO_TEMP(P_ORGANIZATION_ID => G_FA_BOOK_TYPE_DATA(I).OPERATING_UNIT,
                                                                P_MONTH           => G_PERIOD_FROM,
                                                                P_CHECK_CODE      => 'FA-005',
                                                                P_CHECK_ITEM      => '资产未入账及未传送总帐检查',
                                                                P_CHECK_RESULT    => 'T');
                  --mod by is_chenmanqiong 20190729 TB WT-6015 end  
                                  
                  L_RECORD.TD1 := G_TXT_CODE('EVENT_CLASS'); --'事件分类';
                  L_RECORD.TD2 := G_TXT_CODE('STATUS'); --'状态';
                  L_RECORD.TD3 := G_TXT_CODE('EVENT_DATE'); --'事件日期';
                  L_RECORD.TD4 := G_TXT_CODE('FA_ASSET_NUMBER'); --'资产编号';
                  /*REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;*/
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      --REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '资产未入账及未传送总账检查报表');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_FA1;   
   --add by is_chenmanqiong 20190729 TB WT-6015 end

   /*==================================================
   Procedure Name :
       Check_Ap
   Description:
       This procedure is check ap pending data:
   
   Argument:
       p_report_id    :
   History:
       1.00  2008-03-18  hand  Creation
       2.00  2017-9-11   paolo JIRA ERP-1250  月末关账检查报表取数逻辑修改
       3.00  2026-09-15  echizen_hua          新增抵充货款检查报表
       3.01  2026-09-16  echizen_hua          优化抵充货款检查报表取数口径，剔除非新费控手工NOPAYMENT发票
       3.02  2026-10-30  echizen_hua          修复抵充货款检查组织口径错配：通过HR_OPERATING_UNITS将ORG_ID转换为SHORT_CODE
       3.03  2026-12-14  echizen_hua          修复抵充货款检查误报：报销单改按有效DEDPAY计划金额对齐CUX_REIMB_PAY_TO_REC_PKG口径，排除错误行与已解冻替代的初始冻结行
   ==================================================*/
   PROCEDURE CHECK_AP(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Ap';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I            NUMBER;
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      L_COMPANY_CODE NUMBER; -- 3.02 当前业务实体对应的公司编码 SHORT_CODE
      --新增：抵充货款检查报表游标
      -- 3.02 2026-10-30 echizen_hua 修复组织口径错配：CUX中间表ORG_ID存SHORT_CODE，通过HR_OPERATING_UNITS转换
      -- 3.03 2026-12-14 echizen_hua 修复部分抵充+冻结拆分单据误报：报销单改按有效DEDPAY计划总额与非作废虚拟支付总额比较，单次扫描CPS提升查询性能
      CURSOR CUR_AP_DEDPAY(P_ORG_ID IN NUMBER, P_COMPANY_CODE IN NUMBER) IS
         -- 3.1 外层仅对最终命中单据转换中文审批状态，避免对期间内全量发票重复调用 GET_APPROVAL_STATUS
         SELECT DECODE(AI.DOC_SEQUENCE_ID, NULL, AI.VOUCHER_NUM, AI.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AI.INVOICE_NUM,
                TO_CHAR(AI.INVOICE_DATE, 'YYYY/FMMM/FMDD') INVOICE_DATE,
                NVL(FLV.MEANING, AI.APPROVAL_READY_FLAG) INVOICE_STATUS
           FROM (
                 -- 1. 新费控报销单抵充货款未完成
                 -- 1.1 3.03 以有效 DEDPAY 计划行聚合驱动，避免按整票 AI.PAYMENT_STATUS_FLAG 误判仅剩非抵充尾款的发票
                 SELECT AI.INVOICE_ID,
                        AI.DOC_SEQUENCE_ID,
                        AI.VOUCHER_NUM,
                        AI.DOC_SEQUENCE_VALUE,
                        AI.INVOICE_NUM,
                        AI.INVOICE_DATE,
                        AI.INVOICE_AMOUNT,
                        AI.PAYMENT_STATUS_FLAG,
                        AI.INVOICE_TYPE_LOOKUP_CODE,
                        AI.APPROVAL_READY_FLAG
                   FROM AP_INVOICES_ALL     AI,
                        CUX_REIMB_INVOICE_H RIH,
                        (SELECT T.EXPENSE_DOC_NUM,
                                T.ORG_ID,
                                SUM(T.PAYMENT_AMOUNT) SCHEDULE_PAY_AMOUNT
                           FROM (SELECT CPS.EXPENSE_DOC_NUM,
                                        CPS.ORG_ID,
                                        CPS.PAYMENT_AMOUNT,
                                        CPS.UPDATE_FLAG,
                                        NVL(CPS.FROZEN_FLAG, 'N') FROZEN_FLAG,
                                        -- 1.2 单次扫描标记是否存在有效解冻更新行(UPDATE_FLAG='Y')，对齐 CUX_REIMB_PAY_TO_REC_PKG V1.6.3
                                        MAX(CASE WHEN CPS.UPDATE_FLAG = 'Y' THEN 1 ELSE 0 END)
                                          OVER (PARTITION BY CPS.EXPENSE_DOC_NUM, CPS.ORG_ID) HAS_UNFROZEN_UPD
                                   FROM CUX_PAYMENT_SCHEDULES CPS
                                  WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
                                    AND CPS.ORG_ID = P_COMPANY_CODE
                                    AND NVL(CPS.INT_STATUS, 'COMPLETED') <> 'ERROR') T
                          -- 1.3 排除已被后续解冻更新行替代的历史初始冻结行，防止抵充总额重复累加
                          WHERE NOT (T.UPDATE_FLAG = 'N'
                                     AND T.FROZEN_FLAG = 'Y'
                                     AND T.HAS_UNFROZEN_UPD = 1)
                          GROUP BY T.EXPENSE_DOC_NUM, T.ORG_ID) PS
                  WHERE AI.ORG_ID = P_ORG_ID
                    AND AI.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                    AND AI.CANCELLED_DATE IS NULL
                    AND RIH.INVOICE_NUM = AI.INVOICE_NUM
                    AND RIH.ORG_ID = P_COMPANY_CODE
                    AND PS.EXPENSE_DOC_NUM = RIH.INVOICE_NUM
                    AND PS.ORG_ID = RIH.ORG_ID
                    -- 1.4 收款未成功、虚拟支付未成功，或存在未虚拟支付的增量抵充计划金额
                    AND (NVL(RIH.ATTRIBUTE13, '#') <> 'S'
                         OR NVL(RIH.DEDPAY_PAY_STATUS, '#') <> 'SUCCESS'
                         OR PS.SCHEDULE_PAY_AMOUNT >
                            NVL((SELECT SUM(AIP.AMOUNT)
                                   FROM AP_CHECKS_ALL           AC,
                                        AP_INVOICE_PAYMENTS_ALL AIP
                                  WHERE AC.ATTRIBUTE_CATEGORY = 'CUX_HEC_DEDPAY_VIRTUAL_PAYMENT'
                                    AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
                                    AND AC.ATTRIBUTE1 = RIH.INVOICE_NUM
                                    AND AC.ATTRIBUTE2 = TO_CHAR(RIH.ORG_ID)
                                    AND AIP.CHECK_ID = AC.CHECK_ID
                                    AND AIP.INVOICE_ID = AI.INVOICE_ID), 0))
                 UNION
                 -- 2. 新费控预付款申请抵充货款未完成
                 -- 2.1 3.03 同步排除接口报错行及已被解冻替代的初始冻结行，并校验尚无有效 DEDPAY 虚拟支付
                 SELECT AI.INVOICE_ID,
                        AI.DOC_SEQUENCE_ID,
                        AI.VOUCHER_NUM,
                        AI.DOC_SEQUENCE_VALUE,
                        AI.INVOICE_NUM,
                        AI.INVOICE_DATE,
                        AI.INVOICE_AMOUNT,
                        AI.PAYMENT_STATUS_FLAG,
                        AI.INVOICE_TYPE_LOOKUP_CODE,
                        AI.APPROVAL_READY_FLAG
                   FROM AP_INVOICES_ALL      AI,
                        CUX_CHECKS_REQUEST_H CRH,
                        (SELECT DISTINCT T.EXPENSE_DOC_NUM,
                                         T.ORG_ID
                           FROM (SELECT CPS.EXPENSE_DOC_NUM,
                                        CPS.ORG_ID,
                                        CPS.UPDATE_FLAG,
                                        NVL(CPS.FROZEN_FLAG, 'N') FROZEN_FLAG,
                                        -- 2.2 单次扫描标记是否存在有效解冻更新行(UPDATE_FLAG='Y')
                                        MAX(CASE WHEN CPS.UPDATE_FLAG = 'Y' THEN 1 ELSE 0 END)
                                          OVER (PARTITION BY CPS.EXPENSE_DOC_NUM, CPS.ORG_ID) HAS_UNFROZEN_UPD
                                   FROM CUX_PAYMENT_SCHEDULES CPS
                                  WHERE CPS.ATTRIBUTE2 = 'DEDPAY'
                                    AND CPS.ORG_ID = P_COMPANY_CODE
                                    AND NVL(CPS.INT_STATUS, 'COMPLETED') <> 'ERROR') T
                          WHERE NOT (T.UPDATE_FLAG = 'N'
                                     AND T.FROZEN_FLAG = 'Y'
                                     AND T.HAS_UNFROZEN_UPD = 1)) PS
                  WHERE AI.ORG_ID = P_ORG_ID
                    AND AI.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
                    AND AI.CANCELLED_DATE IS NULL
                    AND AI.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                    AND CRH.EMS_CHECK_NUM = AI.INVOICE_NUM
                    AND CRH.SOURCE = 'N_HEC'
                    AND CRH.ORG_ID = P_COMPANY_CODE
                    AND PS.EXPENSE_DOC_NUM = CRH.CHECK_REQUEST_NUMBER
                    AND PS.ORG_ID = CRH.ORG_ID
                    -- 2.3 预付单整票未付清且尚无有效 DEDPAY 虚拟支付记录
                    AND AI.PAYMENT_STATUS_FLAG <> 'Y'
                    AND NOT EXISTS (SELECT 1
                                      FROM AP_CHECKS_ALL           AC,
                                           AP_INVOICE_PAYMENTS_ALL AIP
                                     WHERE AC.ATTRIBUTE_CATEGORY = 'CUX_HEC_DEDPAY_VIRTUAL_PAYMENT'
                                       AND NVL(AC.STATUS_LOOKUP_CODE, '#') <> 'VOIDED'
                                       AND AIP.CHECK_ID = AC.CHECK_ID
                                       AND AIP.INVOICE_ID = AI.INVOICE_ID)
                ) AI,
                FND_LOOKUP_VALUES_VL FLV
          WHERE FLV.LOOKUP_TYPE(+) = 'NLS TRANSLATION'
            AND FLV.LOOKUP_CODE(+) = AP_INVOICES_PKG.GET_APPROVAL_STATUS(
                                        AI.INVOICE_ID,
                                        AI.INVOICE_AMOUNT,
                                        AI.PAYMENT_STATUS_FLAG,
                                        AI.INVOICE_TYPE_LOOKUP_CODE)
          ORDER BY AI.INVOICE_NUM;
      --暂挂发票检查报表
      CURSOR CUR_AP_HOLD(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD'),
                ALC1.DESCRIPTION
           FROM AP_INVOICES_ALL AIA,
                AP_HOLDS_ALL    AHA,
                AP_LOOKUP_CODES ALC1
          WHERE AIA.INVOICE_ID = AHA.INVOICE_ID
            AND AHA.RELEASE_LOOKUP_CODE IS NULL
            AND ALC1.LOOKUP_TYPE(+) = 'HOLD CODE'
            AND ALC1.LOOKUP_CODE(+) = AHA.HOLD_LOOKUP_CODE
            AND AIA.ORG_ID = P_ORG_ID
            AND AIA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE;
      --需验证发票检查报表 ---------------------严重需要改进
      CURSOR CUR_AP_REVALID(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(AI.DOC_SEQUENCE_ID, NULL, AI.VOUCHER_NUM, AI.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AI.INVOICE_NUM,
                TO_CHAR(AI.INVOICE_DATE, 'YYYY-MM-DD'),
                FLV.MEANING --,get_invoice_status(ai.invoice_id) approval_status
           FROM AP_INVOICES_ALL      AI,
                PO_VENDORS           PV,
                FND_LOOKUP_VALUES_VL FLV
         --2014-04-28 modify begin
         /* WHERE  ai.invoice_id IN (SELECT aid.invoice_id
                                  FROM   ap_invoice_distributions_all aid
                                        ,ap_system_parameters_all     asp
                                  WHERE  aid.accrual_posted_flag = 'N'
                                  AND    nvl(asp.org_id
                                            ,-99) = nvl(aid.org_id
                                                        ,-99)
                                  AND    asp.accounting_method_option = 'Accrual'
                                  AND    (NOT EXISTS (SELECT 'a'
                                                      FROM   ap_holds_all  ah1
                                                            ,ap_hold_codes ahc1
                                                      WHERE  ah1.release_lookup_code IS NULL
                                                      AND    ahc1.postable_flag = 'N'
                                                      AND    ahc1.hold_lookup_code = ah1.hold_lookup_code
                                                      AND    ah1.invoice_id = aid.invoice_id))
                                  AND    aid.accounting_date BETWEEN l_start_date AND l_end_date
                                  AND    aid.org_id = p_org_id)
         AND    get_invoice_status(ai.invoice_id) != 'UNACCOUNTED';*/
          WHERE /* JIRA ERP-1250 Start */
         --  ai.gl_date BETWEEN l_start_date AND l_end_date
          AI.GL_DATE <= L_END_DATE
         /* JIRA ERP-1250 End */
          AND PV.VENDOR_ID = AI.VENDOR_ID
          AND AI.ORG_ID = P_ORG_ID
          AND FLV.LOOKUP_TYPE = 'NLS TRANSLATION'
          AND FLV.LOOKUP_CODE =
          AP_INVOICES_PKG.GET_APPROVAL_STATUS(AI.INVOICE_ID,
                                              AI.INVOICE_AMOUNT,
                                              AI.PAYMENT_STATUS_FLAG,
                                              AI.INVOICE_TYPE_LOOKUP_CODE)
          AND FLV.LOOKUP_CODE IN ('NEVER APPROVED', 'NEEDS REAPPROVAL', 'UNAPPROVED');
   
      -- 新增 未付预付款发票检查报表 --abby.tao@hand 2015-12-16 for 奥飞动漫
      CURSOR CUR_AP_UNP_PREPAY(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(APH.DOC_SEQUENCE_ID, NULL, APH.VOUCHER_NUM, APH.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                APH.INVOICE_NUM,
                TO_CHAR(APH.INVOICE_DATE, 'YYYY-MM-DD'),
                FLV.MEANING
           FROM AP_INVOICES_ALL      APH,
                FND_LOOKUP_VALUES_VL FLV
          WHERE 3 = 3 --aph.invoice_num = 'Y345602'
            AND APH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND APH.ORG_ID = P_ORG_ID
            AND APH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
            AND FLV.LOOKUP_TYPE = 'PREPAY STATUS'
            AND FLV.LOOKUP_CODE =
                AP_INVOICES_PKG.GET_APPROVAL_STATUS(APH.INVOICE_ID,
                                                    APH.INVOICE_AMOUNT,
                                                    APH.PAYMENT_STATUS_FLAG,
                                                    APH.INVOICE_TYPE_LOOKUP_CODE)
            AND FLV.LOOKUP_CODE = 'UNPAID';
      --到期远期票据检查报表
      CURSOR CUR_AP_FUTURE(P_ORG_ID IN NUMBER) IS
         SELECT DECODE(AC.DOC_CATEGORY_CODE, NULL, AC.CHECK_VOUCHER_NUM, AC.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AC.CHECK_NUMBER,
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD'),
                TO_CHAR(AC.FUTURE_PAY_DUE_DATE, 'YYYY-MM-DD')
           FROM AP_CHECKS_ALL AC
          WHERE AC.STATUS_LOOKUP_CODE = 'ISSUED'
            AND AC.ORG_ID = P_ORG_ID
            AND TRUNC(AC.FUTURE_PAY_DUE_DATE) BETWEEN L_START_DATE AND L_END_DATE;
   
      --未确认批付款检查报表
      CURSOR CUR_AP_PAYBATCH(P_ORG_ID IN NUMBER) IS
         SELECT AISC.CHECKRUN_NAME
                --,aisc.bank_account_name
               ,
                CBA.BANK_ACCOUNT_NAME,
                TO_CHAR(AISC.CHECK_DATE, 'YYYY-MM-DD'),
                FLV.MEANING
           FROM AP_INV_SELECTION_CRITERIA_ALL AISC,
                FND_LOOKUP_VALUES_VL          FLV,
                --2014-05-07-8 add
                CE_BANK_ACCOUNTS CBA
          WHERE AISC.STATUS = FLV.LOOKUP_CODE
            AND FLV.LOOKUP_TYPE = 'CHECK BATCH STATUS'
            AND AISC.STATUS NOT IN ('CONFIRMED', 'CANCELED', 'QUICKCHECK')
            AND AISC.BANK_ACCOUNT_ID = CBA.BANK_ACCOUNT_ID(+)
               --AND    aisc.org_id = p_org_id
            AND TRUNC(AISC.CHECK_DATE) BETWEEN L_START_DATE AND L_END_DATE;
   
      --应付未入帐检查报表
      CURSOR CUR_AP_NOACCOUTED(P_ORG_ID IN NUMBER) IS
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM AP_INVOICES_ALL AIA,
                AP_LOOKUP_CODES ALC1
          WHERE ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
            AND AIA.ORG_ID = P_ORG_ID
            AND AP_INVOICES_PKG.GET_POSTING_STATUS(AIA.INVOICE_ID) = 'N'
            AND TRUNC(AIA.GL_DATE) BETWEEN L_START_DATE AND L_END_DATE
         /*AND EXISTS
         (SELECT 1
                  FROM AP_INVOICE_DISTRIBUTIONS_ALL AID
                 WHERE AID.INVOICE_ID = AIA.INVOICE_ID
                   AND AID.POSTED_FLAG = 'N'
                   AND TRUNC(AID.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE)*/
         UNION ALL
         SELECT ALC1.DISPLAYED_FIELD,
                NVL(TO_CHAR(AC.DOC_SEQUENCE_VALUE), AC.CHECK_VOUCHER_NUM) CHECK_VOUCHER_NUM,
                TO_CHAR(AC.CHECK_NUMBER),
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD')
           FROM AP_PAYMENT_HISTORY_ALL   APH,
                AP_CHECKS_ALL            AC,
                AP_SYSTEM_PARAMETERS_ALL ASP,
                AP_LOOKUP_CODES          ALC1
          WHERE ALC1.LOOKUP_TYPE = 'PAYMENT TYPE'
            AND ALC1.LOOKUP_CODE = AC.PAYMENT_TYPE_FLAG
            AND APH.POSTED_FLAG IN ('N', 'S')
            AND APH.CHECK_ID = AC.CHECK_ID
            AND AC.ORG_ID = ASP.ORG_ID ---modify by ye.liu
            AND AC.ORG_ID = P_ORG_ID
            AND TRUNC(APH.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND (NVL(ASP.WHEN_TO_ACCOUNT_PMT, 'ALWAYS') = 'ALWAYS' OR
                (NVL(ASP.WHEN_TO_ACCOUNT_PMT, 'ALWAYS') = 'CLEARING ONLY' AND
                APH.TRANSACTION_TYPE IN ('PAYMENT CLEARING', 'PAYMENT UNCLEARING')))
         /*  UNION ALL
         SELECT alc1.displayed_field
               ,decode(aia.doc_sequence_id
                      ,NULL
                      ,aia.voucher_num
                      ,aia.doc_sequence_value) voucher_num
               ,aia.invoice_num
               ,to_char(aia.invoice_date
                       ,'YYYY-MM-DD')
         FROM   ap_invoice_payments_all  aip
               ,ap_invoices_all          aia
               ,ap_checks_all            ac
               ,ap_system_parameters_all asp
               ,ap_lookup_codes          alc1
         WHERE  alc1.lookup_type(+) = 'INVOICE TYPE'
         AND    alc1.lookup_code(+) = aia.invoice_type_lookup_code
         AND    ac.check_id = aip.check_id
         AND    ac.org_id = asp.org_id
         AND    ac.org_id = p_org_id
         AND    aia.invoice_id = aip.invoice_id
         AND    trunc(aip.accounting_date) BETWEEN l_start_date AND l_end_date
         AND    aip.posted_flag IN ('N'
                                   ,'S')
         AND    nvl(asp.when_to_account_pmt
                   ,'ALWAYS') = 'ALWAYS'*/ --modify by ye.liu
         ;
      --应付未过帐检查报表
   
      CURSOR CUR_AP_NOGLED(P_ORG_ID IN NUMBER) IS
         SELECT ALC1.DISPLAYED_FIELD,
                NVL(TO_CHAR(AC.DOC_SEQUENCE_VALUE), AC.CHECK_VOUCHER_NUM) CHECK_VOUCHER_NUM,
                TO_CHAR(AC.CHECK_NUMBER),
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD')
           FROM AP_CHECKS_ALL   AC,
                AP_LOOKUP_CODES ALC1
          WHERE ALC1.LOOKUP_TYPE = 'PAYMENT TYPE'
            AND ALC1.LOOKUP_CODE = AC.PAYMENT_TYPE_FLAG
            AND AC.ORG_ID = P_ORG_ID
               --2014-04-28 modify begin
               /* AND    EXISTS (SELECT 1
               FROM   ap_ae_headers_all        aha
                     ,ap_accounting_events_all aea
               WHERE  aha.accounting_event_id = aea.accounting_event_id
               AND    aha.gl_transfer_flag IN ('N')
               AND    aea.source_id = ac.check_id
               AND    aha.accounting_date BETWEEN l_start_date AND l_end_date
               AND    aea.source_table = 'AP_CHECKS')*/
            AND EXISTS
          (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES XTE,
                        XLA_EVENTS               XE,
                        XLA_AE_HEADERS           XAH
                  WHERE AC.CHECK_ID = XTE.SOURCE_ID_INT_1
                    AND XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND TRUNC(XAH.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE)
         --2014-04-28 modify end
         
         UNION ALL
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM AP_INVOICES_ALL AIA,
                AP_LOOKUP_CODES ALC1
          WHERE ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND AIA.ORG_ID = P_ORG_ID
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
               --2014-04-28 modify begin
               /* AND    EXISTS (SELECT 1
               FROM   ap_ae_headers_all        aha
                     ,ap_accounting_events_all aea
               WHERE  aha.accounting_event_id = aea.accounting_event_id
               AND    aha.accounting_date BETWEEN l_start_date AND l_end_date
               AND    aha.gl_transfer_flag IN ('N')
               AND    aea.source_id = aia.invoice_id
               AND    aea.source_table = 'AP_INVOICES');*/
            AND EXISTS
          (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES XTE,
                        XLA_EVENTS               XE,
                        XLA_AE_HEADERS           XAH
                  WHERE AIA.SET_OF_BOOKS_ID = XTE.LEDGER_ID
                    AND AIA.INVOICE_ID = XTE.SOURCE_ID_INT_1
                    AND XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND TRUNC(XAH.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE);
      --2014-04-28 modify end
   
      --应付传送错误检查报表
   
      CURSOR CUR_AP_GLERROR(P_ORG_ID IN NUMBER) IS
         SELECT ALC1.DISPLAYED_FIELD,
                NVL(TO_CHAR(AC.DOC_SEQUENCE_VALUE), AC.CHECK_VOUCHER_NUM) CHECK_VOUCHER_NUM,
                ALC2.DISPLAYED_FIELD,
                TO_CHAR(AC.CHECK_DATE, 'YYYY-MM-DD')
           FROM AP_CHECKS_ALL            AC,
                AP_LOOKUP_CODES          ALC1,
                AP_AE_HEADERS_ALL        AHA,
                AP_ACCOUNTING_EVENTS_ALL AEA,
                AP_LOOKUP_CODES          ALC2
          WHERE ALC1.LOOKUP_TYPE = 'PAYMENT TYPE'
            AND ALC1.LOOKUP_CODE = AC.PAYMENT_TYPE_FLAG
            AND ALC2.LOOKUP_TYPE = 'POSTING EXCEPTIONS'
            AND ALC2.LOOKUP_CODE = AHA.GL_TRANSFER_ERROR_CODE
            AND AC.ORG_ID = P_ORG_ID
            AND TRUNC(AHA.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND AHA.ACCOUNTING_EVENT_ID = AEA.ACCOUNTING_EVENT_ID
            AND AHA.GL_TRANSFER_FLAG IN ('E')
            AND AEA.SOURCE_ID = AC.CHECK_ID
            AND AEA.SOURCE_TABLE = 'AP_CHECKS'
         UNION ALL
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                ALC2.DISPLAYED_FIELD,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM AP_INVOICES_ALL          AIA,
                AP_LOOKUP_CODES          ALC1,
                AP_AE_HEADERS_ALL        AHA,
                AP_ACCOUNTING_EVENTS_ALL AEA,
                AP_LOOKUP_CODES          ALC2
          WHERE ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
            AND ALC2.LOOKUP_TYPE = 'POSTING EXCEPTIONS'
            AND ALC2.LOOKUP_CODE = AHA.GL_TRANSFER_ERROR_CODE
            AND AHA.ACCOUNTING_EVENT_ID = AEA.ACCOUNTING_EVENT_ID
            AND AIA.ORG_ID = P_ORG_ID
            AND TRUNC(AHA.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND AHA.GL_TRANSFER_FLAG IN ('E')
            AND AEA.SOURCE_ID = AIA.INVOICE_ID
            AND AEA.SOURCE_TABLE = 'AP_INVOICES';
   
      V_SET_OF_BOOKS_ID NUMBER;
      V_DOC_ID          NUMBER;
   
      TYPE T_CUR IS REF CURSOR;
      CUR_DOC               T_CUR;
      V_SQL_STR             VARCHAR2(4000) := NULL;
      V_DOC_SEQUENCE_RECORD DOC_SEQUENCE_TYPE;
   
      V_DOC_SEQUENCE_VALUE_TEMP NUMBER := 0;
      V_COUNT                   NUMBER := 0;
      --  l_org_name              varchar2(100);
      -- v_line_str              varchar2(4000);
      --  v_sep       varchar2(20);
      --  V_LOOP_FLAG             BOOLEAN := TRUE;
      I_LOOP NUMBER := 1;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始应付关帐检查');
      END IF;
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'SQLAP',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      L_START_DATE := TO_DATE(TO_CHAR(L_START_DATE, 'YYYY-MM-DD'), 'YYYY-MM-DD');
      L_END_DATE   := TO_DATE(TO_CHAR(L_END_DATE, 'YYYY-MM-DD'), 'YYYY-MM-DD');
      LOG_MSG('l_start_date = ' || L_START_DATE);
      LOG_MSG('l_end_date = ' || L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_PENDING_INVOICE'); --'暂挂发票检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_HOLD(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_HOLD BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_HOLD;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_PENDING_INVOICE_COUNT'); --'暂挂发票数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: (应付发票付款管理职责) >> 发票 >> 录入 >> 发票'; -- g_txt_code('AP_PENDING_IVS_REMARK_CONT'); --'路径: (应付财务会计职责) >> 发票 >> 录入 >> 发票';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD2 := G_TXT_CODE('INVOICE_NUM'); --'发票编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE_DATE'); --'发票日期';
                  L_RECORD.TD4 := G_TXT_CODE('PENDING_REASON'); --'暂挂原因';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := '需验证发票检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := '获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_REVALID(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_REVALID BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_REVALID;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := '组织';
               L_RECORD.TD2 := '需验证发票数';
               L_RECORD.TD3 := '备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '可运行''发票验证''请求成批验证发票';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := '凭证编号';
                  L_RECORD.TD2 := '发票编号';
                  L_RECORD.TD3 := '发票日期';
                  L_RECORD.TD4 := '发票状态';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      -- added  begin --未付预付款发票检查报表-- abby.tao@hand 2015-12-16---------------------------------------
      L_RECORD     := NULL;
      L_RECORD.TD1 := '未付预付款发票检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := '获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_UNP_PREPAY(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_UNP_PREPAY BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_UNP_PREPAY;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := '组织';
               L_RECORD.TD2 := '需完全支付预付款发票数';
               L_RECORD.TD3 := '备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: (应付发票付款管理职责) >> 发票 >> 录入 >> 发票';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := '凭证编号';
                  L_RECORD.TD2 := '发票编号';
                  L_RECORD.TD3 := '发票日期';
                  L_RECORD.TD4 := '发票状态';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
      REPORT_TR_HTML(10, NULL);
      ---add end---abby.tao@hand 2015-12-16----------------------------------------------------------------------------------------------
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_FUTURE_CHECK'); --'到期远期票据检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_FUTURE(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_FUTURE BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_FUTURE;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_FUTURE_CHECK_COUNT'); --'到期远期票据数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '可运行''更新到期应付票据状态'',以更新到期远期付款状态'; -- g_txt_code('AP_FUTURE_CHECK_REMARK_CONTEXT'); --'可运行''更新到期的远期付款状态'',以更新到期原期付款状态';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD2 := G_TXT_CODE('AP_NUM'); --'付款编号';
                  L_RECORD.TD3 := G_TXT_CODE('AP_DATE'); --'付款日期';
                  L_RECORD.TD4 := G_TXT_CODE('DUE_DATE'); --'到期日';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_BATCH'); --'未确认批付款检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_PAYBATCH(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_PAYBATCH BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_PAYBATCH;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_BATCH_COUNT'); --'未确认批付款数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: (应付发票付款管理职责) >> 付款 >> 录入 >> 付款管理器'; --g_txt_code('AP_BATCH_REMARK_CONTEXT'); --'路径: (应付财务会计职责) >> 付款 >> 录入 >> 付款批';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('AP_BATCH_NAME'); --'付款批名';
                  L_RECORD.TD2 := G_TXT_CODE('BANK_ACCOUNT'); --'银行帐户';
                  L_RECORD.TD3 := G_TXT_CODE('AP_DATE'); --'付款日期';
                  L_RECORD.TD4 := G_TXT_CODE('STATUS'); --'状态';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_UNPOSTED'); --'应付未入帐检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_NOACCOUTED(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_NOACCOUTED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_NOACCOUTED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_UNPOSTED_COUNT'); --'未入帐应付数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AP_UNPOSTED_REMARK_CONTEXT'); --'可运行''应付帐款管理系统会计核算流程''请求成批创建会计科目';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/CHECK_NUM'); --'发票/付款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/CHECK_DATE'); --'发票/付款日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('AP_UNGLED'); --'应付未过帐检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AP_NOGLED(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AP_NOGLED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AP_NOGLED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AP_UNGLED_COUNT'); --'未过帐应付数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AP_UNGLED_REMARK_CONTEXT'); --'可运行''将应付帐款传送至总帐''请求,将应付会计分录传送至总帐';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/CHECK_NUM'); --'发票/付款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/CHECK_DATE'); --'发票/付款日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      -- add  begin 应付发票凭证断号检查报表 abby.tao@2015-12-15 -------------------------------------------------------------------
      REPORT_TR_HTML(10, NULL);
      L_RECORD     := NULL;
      L_RECORD.TD1 := '应付发票凭证断号检查报表';
      REPORT_TR_HTML(1, L_RECORD);
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
   
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'AP_INVOICES_ALL';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM AP_INVOICES_ALL  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               ' AND A.ORG_ID = ' || G_ORG_DATA(I).ORG_ID ||
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               ELSE
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 应付发票凭证断号检查报表abby.tao
   
      -- add  begin 应付付款凭证断号检查报表 abby.tao@2015-12-16 -------------------------------------------------------------------
      REPORT_TR_HTML(10, NULL);
      L_RECORD     := NULL;
      L_RECORD.TD1 := '应付付款凭证断号检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'SQLAP'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'AP_CHECKS_ALL';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
               
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM AP_CHECKS_ALL  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               ' AND A.ORG_ID = ' || G_ORG_DATA(I).ORG_ID ||
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 应付付款凭证断号检查报表abby.tao
   
      -- add  begin 抵充货款检查报表 -------------------------------------------------------------------
      -- 1. 关闭前序表格并初始化抵充货款检查报表大标题
      REPORT_TR_HTML(10, NULL);
      L_RECORD     := NULL;
      L_RECORD.TD1 := '抵充货款检查报表';
      REPORT_TR_HTML(1, L_RECORD);

      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         -- 1.1 期间异常提示
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         -- 1.2 循环业务实体输出抵充货款检查结果
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AP_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               -- 1.2.1 获取当前业务实体对应的公司编码 (SHORT_CODE)
               BEGIN
                  SELECT CASE WHEN REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$') THEN TO_NUMBER(HOU.SHORT_CODE) END
                    INTO L_COMPANY_CODE
                    FROM HR_OPERATING_UNITS HOU
                   WHERE HOU.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
               EXCEPTION
                  WHEN OTHERS THEN
                     L_COMPANY_CODE := NULL;
               END;

               G_TD_REC_DATA.DELETE;
               IF L_COMPANY_CODE IS NOT NULL THEN
                  OPEN CUR_AP_DEDPAY(P_ORG_ID       => G_ORG_DATA(I).ORG_ID,
                                     P_COMPANY_CODE => L_COMPANY_CODE);
                  FETCH CUR_AP_DEDPAY BULK COLLECT
                     INTO G_TD_REC_DATA;
                  CLOSE CUR_AP_DEDPAY;
               END IF;

               -- 1.3 汇总表头
               L_RECORD     := NULL;
               L_RECORD.TD1 := '组织';
               L_RECORD.TD2 := '需验证发票数';
               L_RECORD.TD3 := '备注';
               REPORT_TR_HTML(2, L_RECORD);

               -- 1.4 汇总数据行
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '需要在应收相关职责执行请求《抵充货款报销单生成收款单》生成收款单';
               REPORT_TR_HTML(-2, L_RECORD);

               -- 1.5 明细表头与数据行
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := '凭证编号';
                  L_RECORD.TD2 := '应付发票编号';
                  L_RECORD.TD3 := '发票日期';
                  L_RECORD.TD4 := '发票状态';
                  REPORT_TR_HTML(3, L_RECORD);

                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD     := NULL;
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
      -- add  end 抵充货款检查报表 ---------------------------------------------------------------------
   
      /*report_tr_html(10
                    ,NULL);
      
      l_record     := NULL;
      l_record.td1 := g_txt_code('AP_GL_ERROR'); --'应付传送错误检查报表';
      report_tr_html(1
                    ,l_record);
      
      IF l_start_date IS NULL
         OR l_end_date IS NULL THEN
          l_record     := NULL;
          l_record.td1 := g_txt_code('GET_AP_PERIOD_FAILURE'); --'获取应付会计期间失败';
          report_tr_html(11
                        ,l_record);
      ELSE
          FOR i IN 1 .. g_org_data.count LOOP
              IF check_ap_flag(g_org_data(i).org_id) THEN
                  g_td_rec_data.delete;
                  OPEN cur_ap_glerror(p_org_id => g_org_data(i).org_id);
                  FETCH cur_ap_glerror BULK COLLECT
                      INTO g_td_rec_data;
                  CLOSE cur_ap_glerror;
      
                  l_record     := NULL;
                  l_record.td1 := g_txt_code('ORG'); --'组织';
                  l_record.td2 := g_txt_code('AP_GL_ERROR_COUNT'); --'传送错误应付数';
                  l_record.td3 := g_txt_code('REMARK'); --'备注';
                  report_tr_html(2
                                ,l_record);
      
                  l_record     := NULL;
                  l_record.td1 := g_org_data(i).org_name;
                  l_record.td2 := g_td_rec_data.count;
                  l_record.td3 := g_txt_code('AP_GL_ERROR_REMARK_CONTEXT'); --'根据错误信息调整具体的应付发票、付款';
                  report_tr_html(-2
                                ,l_record);
      
                  IF g_td_rec_data.count > 0 THEN
                      l_record     := NULL;
                      l_record.td1 := g_txt_code('CLASS'); --'类别';
                      l_record.td2 := g_txt_code('TRX_VOUCHER_NUM'); --'事务凭证编号';
                      l_record.td3 := g_txt_code('ERROR_TYPE'); --'错误类型';
                      l_record.td4 := g_txt_code('INVOICE/CHECK_DATE'); --'发票/付款日期';
                      report_tr_html(3,l_record);
                      FOR j IN 1 .. g_td_rec_data.count LOOP
                          l_record     := NULL;
                          l_record.td1 := g_td_rec_data(j).td1;
                          l_record.td2 := g_td_rec_data(j).td2;
                          l_record.td3 := g_td_rec_data(j).td3;
                          l_record.td4 := g_td_rec_data(j).td4;
                          report_tr_html(-3
                                        ,l_record);
                      END LOOP;
                  END IF;
              END IF;
          END LOOP;
      END IF;*/
   
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成应付关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_AP;
   /*==================================================
   Procedure Name :
       Check_Ap
   Description:
       This procedure is check ar pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_AR(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Ar';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      I            NUMBER;
      L_RECORD2    TD_RECORD2;
   
      L_RECORD TD_RECORD;
      --应收自动开票接口行检查报表
      CURSOR CUR_AR_INTERFACE(P_ORG_ID IN NUMBER) IS
         SELECT --batch_source_name,
          H.ACCOUNT_NUMBER,
          HP.PARTY_NAME,
          SALES_ORDER,
          SALES_ORDER_LINE,
          TO_CHAR(SALES_ORDER_DATE, 'YYYY-MM-DD'),
          RLA.AMOUNT,
          TO_CHAR(RLA.INTERFACE_LINE_ID) -- abby.tao 2015-12-28
           FROM AR.RA_INTERFACE_LINES_ALL RLA,
                HZ_CUST_ACCOUNTS          H,
                HZ_PARTIES                HP
          WHERE 3 = 3
            AND RLA.ORIG_SYSTEM_BILL_CUSTOMER_ID = H.CUST_ACCOUNT_ID
            AND H.PARTY_ID = HP.PARTY_ID
            AND RLA.INTERFACE_STATUS IS NULL
            AND RLA.LINK_TO_LINE_ID IS NULL
            AND RLA.ORG_ID = P_ORG_ID
						AND RLA.INTERFACE_LINE_CONTEXT <> 'OA_IMPORTED' --add by vinsion@2025-08-07
            AND ((RLA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE) OR RLA.GL_DATE IS NULL)
            AND EXISTS (SELECT 1
                   FROM RA_INTERFACE_ERRORS_ALL R
                  WHERE R.INTERFACE_LINE_ID = RLA.INTERFACE_LINE_ID)
          ORDER BY SALES_ORDER,
                   SALES_ORDER_LINE;
   
      --未完成事务处理检查报表
      CURSOR CUR_AR_NOCOMPLETE(P_ORG_ID IN NUMBER) IS
         SELECT RTT.NAME,
                TRX.DOC_SEQUENCE_VALUE,
                TRX.TRX_NUMBER,
                TO_CHAR(TRX.TRX_DATE, 'YYYY-MM-DD')
           FROM RA_CUSTOMER_TRX_ALL          TRX,
                RA_CUST_TRX_TYPES_ALL        RTT,
                RA_CUST_TRX_LINE_GL_DIST_ALL DIST
          WHERE TRX.CUST_TRX_TYPE_ID = RTT.CUST_TRX_TYPE_ID
            AND TRX.COMPLETE_FLAG = 'N'
            AND TRX.ORG_ID = P_ORG_ID
            AND RTT.ORG_ID = P_ORG_ID
            AND DIST.LATEST_REC_FLAG(+) = 'Y'
            AND DIST.CUSTOMER_TRX_ID(+) = TRX.CUSTOMER_TRX_ID
            AND NVL(DIST.ACCOUNT_CLASS, 'REC') = 'REC'
            AND DIST.GL_DATE BETWEEN L_START_DATE AND L_END_DATE;
   
      --
      --应收未入账检查报表 2014-05-07 add
      CURSOR CUR_AR_NOACCOUTED(P_ORG_ID IN NUMBER) IS
         SELECT CTT.NAME
                --,ct.attribute1
               ,
                AC.CUSTOMER_NAME,
                CT.TRX_NUMBER,
                TO_CHAR(GD.GL_DATE, 'yyyy-mm-dd')
           FROM RA_CUST_TRX_LINE_GL_DIST_ALL GD,
                RA_CUSTOMER_TRX              CT,
                RA_CUST_TRX_TYPES_ALL        CTT,
                AR_LOOKUPS                   L1,
                AR_CUSTOMERS                 AC
          WHERE CT.CUSTOMER_TRX_ID = GD.CUSTOMER_TRX_ID
            AND 'REC' = GD.ACCOUNT_CLASS
            AND 'Y' = GD.LATEST_REC_FLAG
            AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
            AND GD.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND CTT.ORG_ID = CT.ORG_ID
            AND CT.ORG_ID = P_ORG_ID
            AND L1.LOOKUP_TYPE = 'ARRGTA_CATEGORIES'
            AND L1.LOOKUP_CODE = DECODE(CTT.TYPE, 'CB', 'CB', 'CM', 'CM', 'DM', 'DM', 'INV')
            AND ARPT_SQL_FUNC_UTIL.GET_POSTED_FLAG(CT.CUSTOMER_TRX_ID,
                                                   CTT.POST_TO_GL,
                                                   CT.COMPLETE_FLAG) = 'N'
            AND AC.CUSTOMER_ID = CT.BILL_TO_CUSTOMER_ID
            AND EXISTS (SELECT 1
                   FROM XLA_EVENTS XLE,
                        --xla_transaction_entities_upg ent
                        XLA.XLA_TRANSACTION_ENTITIES ENT
                  WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
                    AND ENT.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO  2015-12-17
                    AND XLE.APPLICATION_ID = 222 --ABBY.TAO  2015-12-17
                 )
         UNION ALL
         SELECT DECODE(AL.MEANING, '现金', '标准', AL.MEANING)
                --,ac.attribute1
               ,
                HP.PARTY_NAME,
                AC.RECEIPT_NUMBER,
                TO_CHAR(CRH.GL_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL        AC,
                AR_LOOKUPS                  AL,
                AR_CASH_RECEIPT_HISTORY_ALL CRH,
                HZ_CUST_SITE_USES_ALL       SITE_USES,
                HZ_CUST_ACCT_SITES_ALL      HCAS,
                HZ_CUST_ACCOUNTS            HCA,
                HZ_PARTIES                  HP
          WHERE CRH.POSTABLE_FLAG = 'Y'
            AND AC.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND AL.LOOKUP_TYPE = 'PAYMENT_CATEGORY_TYPE'
            AND AL.LOOKUP_CODE = AC.TYPE
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
               -- AND (crh.posting_control_id = -3 OR crh.posting_control_id is NULL)
            AND CRH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND AC.ORG_ID = P_ORG_ID
            AND AC.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_EVENTS XLE,
                        --xla_transaction_entities_upg ent
                        XLA.XLA_TRANSACTION_ENTITIES ENT
                  WHERE XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.SOURCE_ID_INT_1 = AC.CASH_RECEIPT_ID
                    AND ENT.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XLE.APPLICATION_ID = 222);
   
      --应收未传送总账检查报表
      CURSOR CUR_AR_NOGLED(P_ORG_ID IN NUMBER) IS
      /* SELECT al.meaning line_type
                                            ,adj.doc_sequence_value
                                            ,adj.adjustment_number
                                            ,to_char(adj.gl_date,'YYYY-MM-DD')
                                      FROM   ar_adjustments_all  adj
                                            ,ar_lookups          al
                                            ,ra_customer_trx_all ct
                                      WHERE  \*adj.posting_control_id = -3
                                      AND*\    al.lookup_type = 'ARRGTA_CATEGORIES'
                                      AND    al.lookup_code = 'ADJ'
                                      AND    nvl(adj.postable
                                                ,'Y') = 'Y'
                                      AND    adj.customer_trx_id = ct.customer_trx_id(+)
                                      AND    adj.org_id = p_org_id
                                      AND    adj.gl_date BETWEEN l_start_date AND l_end_date
                                      --2014-04-29 add
                                      AND EXISTS (SELECT 1
                                           FROM XLA_TRANSACTION_ENTITIES xte,
                                                  xla_events               xe,
                                                  XLA_AE_HEADERS           xah
                                             WHERE xte.entity_id = xe.entity_id
                                             AND xe.event_id = xah.event_id
                                             AND xah.gl_transfer_status_code = 'N'
                                             AND xte.source_id_int_1 = ct.customer_trx_id)
                                        --2014-04-29 add end
                                        UNION ALL
                                        --
                                        SELECT nvl(l1.meaning
                                                  ,'Credit Memos') line_type
                                              ,ct.doc_sequence_value
                                              ,ct.trx_number
                                              ,to_char(ct.trx_date,'YYYY-MM-DD')
                                        FROM   ar_receivable_applications_all ra
                                              ,ra_customer_trx_all            ct
                                              ,ar_lookups                     l1
                                        WHERE  ra.customer_trx_id = ct.customer_trx_id
                                        --AND    ra.posting_control_id = -3
                                        AND    nvl(ra.postable
                                                  ,'Y') = 'Y'
                                        AND    nvl(ra.confirmed_flag
                                                  ,'Y') = 'Y'
                                        AND    ra.application_type || '' = 'CM'
                                        AND    ra.status || '' = 'APP'
                                        AND    l1.lookup_type = 'ARRGTA_CATEGORIES'
                                        AND    l1.lookup_code = 'CMAPP'
                                        AND    ra.org_id = p_org_id
                                        AND    ra.gl_date BETWEEN l_start_date AND l_end_date
                                        --2014-04-29 add begin
                                        AND EXISTS (SELECT 1
                                             FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                               AND xte.source_id_int_1 = ct.customer_trx_id)
                                          --2014-04-29 add end
                                          UNION ALL
                  
                                          SELECT l1.meaning line_type
                                                ,ct.doc_sequence_value
                                                ,ct.trx_number
                                                , --发票编号
                                                 to_char(ct.trx_date,'YYYY-MM-DD')
                                          FROM   ra_customer_trx_all          ct
                                                ,ra_cust_trx_types_all        ctt
                                                ,ra_cust_trx_line_gl_dist_all ctlgd
                                                ,ar_lookups                   l1
                                          WHERE  ct.complete_flag = 'Y'
                                          AND    ct.cust_trx_type_id = ctt.cust_trx_type_id
                                          AND    ct.customer_trx_id = ctlgd.customer_trx_id
                                          AND    (ctlgd.account_set_flag = 'N' OR (ctlgd.latest_rec_flag = 'Y' AND ctlgd.account_class = 'REC' AND ctlgd.account_set_flag = 'Y'))
                                          --AND    ctlgd.posting_control_id = -3
                                          AND    ctt.org_id = p_org_id
                                          AND    ct.org_id = p_org_id
                                          AND    ctlgd.gl_date BETWEEN l_start_date AND l_end_date
                                          AND    l1.lookup_type = 'ARRGTA_CATEGORIES'
                                          AND    l1.lookup_code = decode(ctt.type
                                                                        ,'CB'
                                                                        ,'CB'
                                                                        ,'CM'
                                                                        ,'CM'
                                                                        ,'DM'
                                                                        ,'DM'
                                                                        ,'INV')
                                          --2014-04-29 add begin
                                          AND EXISTS (SELECT 1
                                               FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                               AND xte.source_id_int_1 = ct.customer_trx_id)
                                          --2014-04-29 add end
                                          UNION ALL
                                          --
                                          SELECT 'Bills Receivables' line_type
                                                ,
                  
                                                 ct.doc_sequence_value
                                                ,ct.trx_number
                                                ,to_char(ct.trx_date,'YYYY-MM-DD')
                                          FROM   ra_customer_trx_all        ct
                                                ,ra_cust_trx_types_all      ctt
                                                ,ar_transaction_history_all th
                                          WHERE  \*th.posting_control_id = -3
                                          AND*\    th.postable_flag = 'Y'
                                          AND    th.gl_date BETWEEN l_start_date AND l_end_date
                                          AND    ct.customer_trx_id = th.customer_trx_id
                                          AND    ct.cust_trx_type_id = ctt.cust_trx_type_id
                                          AND    ctt.type = 'BR'
                                          AND    th.org_id = p_org_id
                                          --2014-04-29 add begin
                                          AND EXISTS (SELECT 1
                                               FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                               AND xte.source_id_int_1 = ct.customer_trx_id)
                                          --2014-04-29 add end
                                          UNION ALL
                                          SELECT l4.meaning line_type
                                                ,
                  
                                                 cr.doc_sequence_value
                                                ,cr.receipt_number
                                                ,to_char(cr.receipt_date,'YYYY-MM-DD')
                                          FROM   ar_cash_receipts_all        cr
                                                ,ar_cash_receipt_history_all crh
                                                ,ar_lookups                  l4
                                          WHERE  cr.cash_receipt_id = crh.cash_receipt_id
                                          AND    crh.postable_flag = 'Y'
                                          AND    cr.type = 'MISC'
                                         -- AND    crh.posting_control_id = -3
                                          AND    l4.lookup_code = 'MISC'
                                          AND    l4.lookup_type = 'ARRGTA_CATEGORIES'
                                          AND    crh.gl_date BETWEEN l_start_date AND l_end_date
                                          AND    cr.org_id = p_org_id
                                          --2014-04-29 add begin
                                          AND EXISTS (SELECT 1
                                               FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                               AND xte.source_id_int_1 = cr.cash_receipt_id)
                                          --2014-04-29 add end
                                          UNION ALL
                                          SELECT l4.meaning line_type
                                                ,
                  
                                                 cr.doc_sequence_value
                                                ,cr.receipt_number
                                                ,to_char(cr.receipt_date,'YYYY-MM-DD')
                                          FROM   ar_cash_receipts_all           cr
                                                ,ar_misc_cash_distributions_all mcd
                                                ,ar_cash_receipt_history        crh
                                                ,ar_lookups                     l4
                                          WHERE  cr.cash_receipt_id = crh.cash_receipt_id
                                          AND    nvl(crh.first_posted_record_flag
                                                    ,'N') = 'Y'
                                          --AND    mcd.posting_control_id = -3
                                          AND    mcd.gl_date BETWEEN l_start_date AND l_end_date
                                          AND    mcd.cash_receipt_id = cr.cash_receipt_id(+)
                                          AND    l4.lookup_type = 'ARRGTA_CATEGORIES'
                                          AND    l4.lookup_code = 'MISC'
                                          AND    mcd.org_id = p_org_id
                                          --2014-04-29 add begin
                                          AND EXISTS (SELECT 1
                                               FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                               AND xte.source_id_int_1 = cr.cash_receipt_id)
                                          --2014-04-29 add end
                                          UNION ALL
                                          --
                                          SELECT l5.meaning line_type
                                                ,cr.doc_sequence_value
                                                ,cr.receipt_number
                                                ,to_char(cr.receipt_date,'YYYY-MM-DD')
                                          FROM   ar_cash_receipts_all           cr
                                                ,ar_receivable_applications_all ra
                                                ,ar_cash_receipt_history_all    crh
                                                ,ar_lookups                     l5
                                          WHERE  cr.cash_receipt_id = crh.cash_receipt_id
                                          AND    nvl(crh.first_posted_record_flag
                                                    ,'N') = 'Y'
                                          --AND    ra.posting_control_id = -3
                                          AND    nvl(ra.postable
                                                    ,'Y') = 'Y'
                                          AND    nvl(ra.confirmed_flag
                                                    ,'Y') = 'Y'
                                          AND    l5.lookup_type = 'ARRGTA_CATEGORIES'
                                          AND    l5.lookup_code = 'CCURR'
                                          AND    ra.application_type = 'CASH'
                                          AND    ra.gl_date BETWEEN l_start_date AND l_end_date
                                          AND    ra.cash_receipt_id = cr.cash_receipt_id(+)
                                          AND    ra.amount_applied_from IS NULL
                                          AND    ra.org_id = p_org_id
                                          --2014-04-29 add begin
                                          AND EXISTS (SELECT 1
                                               FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                               AND xte.source_id_int_1 = cr.cash_receipt_id)
                                          --2014-04-29 add end
                                          UNION
                  
                                          SELECT l.meaning line_type
                                                ,cr.doc_sequence_value
                                                ,cr.receipt_number
                                                ,to_char(cr.receipt_date,'YYYY-MM-DD')
                                          FROM   ar_cash_receipts_all        cr
                                                ,ar_cash_receipt_history_all crh
                                                ,ar_lookups                  l
                                          WHERE  crh.cash_receipt_id = cr.cash_receipt_id
                                          AND    cr.type != 'MISC'
                                          AND    crh.postable_flag = 'Y'
                                          AND    cr.set_of_books_id = 1
                                          --AND    crh.posting_control_id = -3
                                          AND    crh.gl_date BETWEEN l_start_date AND l_end_date
                                          AND    cr.org_id = p_org_id
                                          AND    l.lookup_type = 'ARRGTA_CATEGORIES'
                                          AND    l.lookup_code = 'TRADE'
                                          --2014-04-29 add begin
                                          AND EXISTS (SELECT 1
                                               FROM XLA_TRANSACTION_ENTITIES xte,
                                                    xla_events               xe,
                                                    XLA_AE_HEADERS           xah
                                               WHERE xte.entity_id = xe.entity_id
                                               AND xe.event_id = xah.event_id
                                               AND xah.gl_transfer_status_code = 'N'
                                       AND xte.source_id_int_1 = cr.cash_receipt_id);*/
      --2014-04-29 add end
         SELECT --al.meaning line_type
         --,adj.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          ADJ.ADJUSTMENT_NUMBER,
          TO_CHAR(ADJ.GL_DATE, 'yyyy-mm-dd')
           FROM AR_ADJUSTMENTS_ALL ADJ
                -- ,ar_lookups          al
               ,
                RA_CUSTOMER_TRX_ALL   CT,
                AR_CUSTOMERS          AC,
                RA_CUST_TRX_TYPES_ALL CTT
          WHERE /*adj.posting_control_id = -3
                                                                  AND*/
         -- al.lookup_type = 'ARRGTA_CATEGORIES'
         --   AND    al.lookup_code = 'ADJ'
         --AND
          NVL(ADJ.POSTABLE, 'Y') = 'Y'
          AND ADJ.CUSTOMER_TRX_ID = CT.CUSTOMER_TRX_ID(+)
          AND ADJ.ORG_ID = P_ORG_ID
          AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
          AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
          AND ADJ.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
          AND EXISTS (SELECT 1
             FROM --xla_transaction_entities_upg xte,
                  XLA.XLA_TRANSACTION_ENTITIES XTE,
                  XLA_EVENTS                   XE,
                  XLA_AE_HEADERS               XAH
            WHERE XTE.ENTITY_ID = XE.ENTITY_ID
              AND XE.EVENT_ID = XAH.EVENT_ID
              AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
              AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
              AND XTE.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO 2015-12-17
              AND XTE.APPLICATION_ID = 222)
         UNION ALL
         --
         SELECT /*nvl(l1.meaning
                                                               ,'Credit Memos') line_type*/
         --,ct.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          CT.TRX_NUMBER,
          TO_CHAR(CT.TRX_DATE, 'yyyy-mm-dd')
           FROM AR_RECEIVABLE_APPLICATIONS_ALL RA,
                RA_CUSTOMER_TRX_ALL            CT
                --,ar_lookups                     l1
               ,
                AR_CUSTOMERS          AC,
                RA_CUST_TRX_TYPES_ALL CTT
          WHERE RA.CUSTOMER_TRX_ID = CT.CUSTOMER_TRX_ID
               --AND    ra.posting_control_id = -3
            AND NVL(RA.POSTABLE, 'Y') = 'Y'
            AND NVL(RA.CONFIRMED_FLAG, 'Y') = 'Y'
            AND RA.APPLICATION_TYPE || '' = 'CM'
            AND RA.STATUS || '' = 'APP'
            AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
               -- AND    l1.lookup_type = 'ARRGTA_CATEGORIES'
               --  AND    l1.lookup_code = 'CMAPP'
            AND RA.ORG_ID = P_ORG_ID
            AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
            AND RA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
                    AND XTE.APPLICATION_ID = 222)
         UNION ALL
         
         SELECT --l1.meaning line_type
         -- ,ct.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          CT.TRX_NUMBER, --发票编号
          TO_CHAR(CT.TRX_DATE, 'yyyy-mm-dd')
           FROM RA_CUSTOMER_TRX_ALL          CT,
                RA_CUST_TRX_TYPES_ALL        CTT,
                RA_CUST_TRX_LINE_GL_DIST_ALL CTLGD
                -- ,ar_lookups                   l1
               ,
                AR_CUSTOMERS AC
          WHERE CT.COMPLETE_FLAG = 'Y'
            AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
            AND CT.CUSTOMER_TRX_ID = CTLGD.CUSTOMER_TRX_ID
            AND (CTLGD.ACCOUNT_SET_FLAG = 'N' OR
                (CTLGD.LATEST_REC_FLAG = 'Y' AND CTLGD.ACCOUNT_CLASS = 'REC' AND
                CTLGD.ACCOUNT_SET_FLAG = 'Y'))
               --AND    ctlgd.posting_control_id = -3
            AND CTT.ORG_ID = P_ORG_ID
            AND CT.ORG_ID = P_ORG_ID
            AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
            AND CTLGD.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
               /*AND    l1.lookup_type = 'ARRGTA_CATEGORIES'
               AND    l1.lookup_code = decode(ctt.type
                                             ,'CB'
                                             ,'CB'
                                             ,'CM'
                                             ,'CM'
                                             ,'DM'
                                             ,'DM'
                                             ,'INV')*/
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
                    AND XTE.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         UNION ALL
         --
         SELECT --'Bills Receivables' line_type
         --,ct.doc_sequence_value
          CTT.NAME,
          AC.CUSTOMER_NAME,
          CT.TRX_NUMBER,
          TO_CHAR(CT.TRX_DATE, 'yyyy-mm-dd')
           FROM RA_CUSTOMER_TRX_ALL        CT,
                RA_CUST_TRX_TYPES_ALL      CTT,
                AR_TRANSACTION_HISTORY_ALL TH,
                AR_CUSTOMERS               AC
          WHERE /*th.posting_control_id = -3
                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                               AND*/
          TH.POSTABLE_FLAG = 'Y'
          AND TH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
          AND CT.CUSTOMER_TRX_ID = TH.CUSTOMER_TRX_ID
          AND CT.CUST_TRX_TYPE_ID = CTT.CUST_TRX_TYPE_ID
          AND CTT.TYPE = 'BR'
          AND TH.ORG_ID = P_ORG_ID
          AND CT.BILL_TO_CUSTOMER_ID = AC.CUSTOMER_ID
          AND EXISTS (SELECT 1
             FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                  XLA_EVENTS                   XE,
                  XLA_AE_HEADERS               XAH
            WHERE XTE.ENTITY_ID = XE.ENTITY_ID
              AND XE.EVENT_ID = XAH.EVENT_ID
              AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
              AND XTE.SOURCE_ID_INT_1 = CT.CUSTOMER_TRX_ID
              AND XTE.ENTITY_CODE IN ('ADJUSTMENTS', 'TRANSACTIONS') --ABBY.TAO 2015-12-17
              AND XTE.APPLICATION_ID = 222)
         
         UNION ALL
         SELECT L4.MEANING LINE_TYPE
                --,cr.doc_sequence_value
               ,
                HP.PARTY_NAME,
                CR.RECEIPT_NUMBER,
                TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL        CR,
                AR_CASH_RECEIPT_HISTORY_ALL CRH,
                AR_LOOKUPS                  L4,
                HZ_CUST_SITE_USES_ALL       SITE_USES,
                HZ_CUST_ACCT_SITES_ALL      HCAS,
                HZ_CUST_ACCOUNTS            HCA,
                HZ_PARTIES                  HP
          WHERE CR.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND CRH.POSTABLE_FLAG = 'Y'
            AND CR.TYPE = 'MISC'
               --AND    crh.posting_control_id = -3
            AND L4.LOOKUP_CODE = 'MISC'
            AND L4.LOOKUP_TYPE = 'TRANSACTION TYPE'
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
            AND CRH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND CR.ORG_ID = P_ORG_ID
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         UNION ALL
         SELECT L4.MEANING LINE_TYPE
                --,cr.doc_sequence_value
               ,
                HP.PARTY_NAME,
                CR.RECEIPT_NUMBER,
                TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL           CR,
                AR_MISC_CASH_DISTRIBUTIONS_ALL MCD,
                AR_CASH_RECEIPT_HISTORY        CRH,
                AR_LOOKUPS                     L4,
                HZ_CUST_SITE_USES_ALL          SITE_USES,
                HZ_CUST_ACCT_SITES_ALL         HCAS,
                HZ_CUST_ACCOUNTS               HCA,
                HZ_PARTIES                     HP
          WHERE CR.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
               --AND    mcd.posting_control_id = -3
            AND MCD.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND MCD.CASH_RECEIPT_ID = CR.CASH_RECEIPT_ID(+)
            AND L4.LOOKUP_TYPE = 'TRANSACTION TYPE'
            AND L4.LOOKUP_CODE = 'MISC'
            AND MCD.ORG_ID = P_ORG_ID
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         
         UNION ALL
         --
         SELECT --l5.meaning line_type
         --,cr.doc_sequence_value
          DECODE(CR.TYPE, 'CASH', '标准', '杂项'),
          HP.PARTY_NAME,
          CR.RECEIPT_NUMBER,
          TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL           CR,
                AR_RECEIVABLE_APPLICATIONS_ALL RA,
                AR_CASH_RECEIPT_HISTORY_ALL    CRH
                --,ar_lookups                     l5
               ,
                HZ_CUST_SITE_USES_ALL  SITE_USES,
                HZ_CUST_ACCT_SITES_ALL HCAS,
                HZ_CUST_ACCOUNTS       HCA,
                HZ_PARTIES             HP
          WHERE CR.CASH_RECEIPT_ID = CRH.CASH_RECEIPT_ID
            AND NVL(CRH.FIRST_POSTED_RECORD_FLAG, 'N') = 'Y'
               --AND    ra.posting_control_id = -3
            AND NVL(RA.POSTABLE, 'Y') = 'Y'
            AND NVL(RA.CONFIRMED_FLAG, 'Y') = 'Y'
               --AND    l5.lookup_type = 'ARRGTA_CATEGORIES'
               -- AND    l5.lookup_code = 'CCURR'
            AND RA.APPLICATION_TYPE = 'CASH'
            AND RA.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND RA.CASH_RECEIPT_ID = CR.CASH_RECEIPT_ID(+)
            AND RA.AMOUNT_APPLIED_FROM IS NULL
            AND RA.ORG_ID = P_ORG_ID
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222)
         
         UNION
         
         SELECT --l.meaning line_type
         -- ,cr.doc_sequence_value
          DECODE(CR.TYPE, 'CASH', '标准', '杂项'),
          HP.PARTY_NAME,
          CR.RECEIPT_NUMBER,
          TO_CHAR(CR.RECEIPT_DATE, 'yyyy-mm-dd')
           FROM AR_CASH_RECEIPTS_ALL        CR,
                AR_CASH_RECEIPT_HISTORY_ALL CRH
                -- ,ar_lookups                  l
               ,
                HZ_CUST_SITE_USES_ALL  SITE_USES,
                HZ_CUST_ACCT_SITES_ALL HCAS,
                HZ_CUST_ACCOUNTS       HCA,
                HZ_PARTIES             HP
          WHERE CRH.CASH_RECEIPT_ID = CR.CASH_RECEIPT_ID
            AND CR.TYPE != 'MISC'
            AND CRH.POSTABLE_FLAG = 'Y'
            AND CR.SET_OF_BOOKS_ID = 1
               --AND    crh.posting_control_id = -3
            AND CRH.GL_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND CR.ORG_ID = P_ORG_ID
               --AND    l.lookup_type = 'ARRGTA_CATEGORIES'
               --AND    l.lookup_code = 'TRADE'
            AND CR.CUSTOMER_SITE_USE_ID = SITE_USES.SITE_USE_ID(+)
            AND SITE_USES.SITE_USE_CODE(+) = 'BILL_TO'
            AND SITE_USES.STATUS(+) = 'A'
            AND SITE_USES.CUST_ACCT_SITE_ID = HCAS.CUST_ACCT_SITE_ID(+)
            AND HCAS.CUST_ACCOUNT_ID = HCA.CUST_ACCOUNT_ID(+)
            AND HCA.PARTY_ID = HP.PARTY_ID(+)
            AND EXISTS (SELECT 1
                   FROM XLA_TRANSACTION_ENTITIES_UPG XTE,
                        XLA_EVENTS                   XE,
                        XLA_AE_HEADERS               XAH
                  WHERE XTE.ENTITY_ID = XE.ENTITY_ID
                    AND XE.EVENT_ID = XAH.EVENT_ID
                    AND XAH.GL_TRANSFER_STATUS_CODE = 'N'
                    AND XTE.SOURCE_ID_INT_1 = CR.CASH_RECEIPT_ID
                    AND XTE.ENTITY_CODE IN ('RECEIPTS') --ABBY.TAO 2015-12-17
                    AND XTE.APPLICATION_ID = 222);
   
      V_SET_OF_BOOKS_ID NUMBER;
      V_DOC_ID          NUMBER;
   
      TYPE T_CUR IS REF CURSOR;
      CUR_DOC                   T_CUR;
      V_SQL_STR                 VARCHAR2(4000) := NULL;
      V_DOC_SEQUENCE_RECORD     DOC_SEQUENCE_TYPE;
      V_DOC_SEQUENCE_VALUE_TEMP NUMBER := 0;
      V_COUNT                   NUMBER := 0;
      I_LOOP                    NUMBER := 1;
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始应收关帐检查');
      END IF;
   
      LOG_MSG('  开始应收自动开票接口行检查报表 :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      --应收自动开票接口行检查报表
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'AR',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      L_RECORD2.TD1 := G_TXT_CODE('AR_AUIVS'); --'应收自动开票接口行检查报表';
      --report_tr_html(1, l_record);
      REPORT_TR_HTML2(1, L_RECORD2);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD2     := NULL;
         L_RECORD2.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         -- report_tr_html(11, l_record);
         REPORT_TR_HTML2(9, L_RECORD2);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA2.DELETE;
               OPEN CUR_AR_INTERFACE(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_INTERFACE BULK COLLECT
                  INTO G_TD_REC_DATA2;
               CLOSE CUR_AR_INTERFACE;
            
               L_RECORD2     := NULL;
               L_RECORD2.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD2.TD2 := '接口错误数'; --g_txt_code('UNFINISHED_TRX_COUNT'); --'未完成事务处理数';
               L_RECORD2.TD3 := G_TXT_CODE('REMARK'); --'备注';
               -- report_tr_html(2, l_record);
               REPORT_TR_HTML2(2, L_RECORD2);
            
               L_RECORD2.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD2.TD2 := G_TD_REC_DATA2.COUNT;
               L_RECORD2.TD3 := G_TXT_CODE('AR_AUIVS_REMARK_CONTEXT'); --'根据错误信息调整具体的事务处理';
               REPORT_TR_HTML2(-2, L_RECORD2);
            
               IF G_TD_REC_DATA2.COUNT > 0 THEN
                  L_RECORD2     := NULL;
                  L_RECORD2.TD1 := '客户编号'; -- g_txt_code('SALES_ORGER'); --'销售订单';
                  L_RECORD2.TD2 := '客户名称'; -- g_txt_code('SALES_ORDER_LINE'); --'销售订单行';
                  L_RECORD2.TD3 := '销售订单号'; --g_txt_code('SALES_ORDER_DATE'); --'销售订单日期';
                  L_RECORD2.TD4 := '行号'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  L_RECORD2.TD5 := '销售订单日期'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  L_RECORD2.TD6 := '金额'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  L_RECORD2.TD7 := '错误消息'; --g_txt_code('BATCH_SOURCE_NAME'); --'批来源名';
                  -- report_tr_html(3, l_record);
                  REPORT_TR_HTML2(3, L_RECORD2);
               
                  FOR J IN 1 .. G_TD_REC_DATA2.COUNT
                  LOOP
                     L_RECORD2.TD1 := G_TD_REC_DATA2(J).TD1;
                     L_RECORD2.TD2 := G_TD_REC_DATA2(J).TD2;
                     L_RECORD2.TD3 := G_TD_REC_DATA2(J).TD3;
                     L_RECORD2.TD4 := G_TD_REC_DATA2(J).TD4;
                     L_RECORD2.TD5 := G_TD_REC_DATA2(J).TD5;
                     L_RECORD2.TD6 := G_TD_REC_DATA2(J).TD6;
                     L_RECORD2.TD7 := GET_AR_INTERFACE_ERR(TO_NUMBER(G_TD_REC_DATA2(J).TD7)); -- abby.tao 2015-12-28
                     -- report_tr_html(-3, l_record);
                     REPORT_TR_HTML2(-3, L_RECORD2);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      LOG_MSG(' 开始未完成事务处理检查报表    :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      L_RECORD.TD1 := G_TXT_CODE('AR_UNFINISHED'); --'未完成事务处理检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AR_NOCOMPLETE(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_NOCOMPLETE BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AR_NOCOMPLETE;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('UNFINISHED_TRX_COUNT'); --'未完成事务处理数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := '路径: 事务处理 >> 事务处理'; --g_txt_code('AR_UNFINISHED_REMARK_CONTEXT'); --'路径: 事务处理 >> 事务处理';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类型';
                  L_RECORD.TD2 := G_TXT_CODE('DOCUMENT_NUM'); --'单据编号';
                  L_RECORD.TD3 := G_TXT_CODE('TRX_NUM'); --'事务处理编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE_DATE'); --'发票日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      --2014-05-07 add begin
      REPORT_TR_HTML(10, NULL);
      LOG_MSG(' 开始应收未入帐检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
   
      L_RECORD.TD1 := G_TXT_CODE('AR_UNPOSTED'); --'应收未入帐检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AR_NOACCOUTED(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_NOACCOUTED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AR_NOACCOUTED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AR_UNPOSTED_COUNT'); --'未入帐应收数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AP_UNPOSTED_REMARK_CONTEXT'); --'可运行''总帐管理系统传送程序''将未过帐应收发票、收款传送至总帐';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('CUSTOMER'); --'客户';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/AR_NUM'); --'发票/收款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/AR_DATE'); --'发票/收款日期';
               
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
      --2014-05-7 add end
   
      REPORT_TR_HTML(10, NULL);
      LOG_MSG(' 开始应收未传送总账检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      L_RECORD.TD1 := G_TXT_CODE('AR_UNGLED'); --'应收未传送总账检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_AR_PERIOD_FAILURE'); --'获取应收会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_AR_NOGLED /*cur_ar_noaccouted*/
               (P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_AR_NOGLED /*cur_ar_noaccouted*/
               BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_AR_NOGLED /*cur_ar_noaccouted*/
               ;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AR_UNGLED_COUNT'); --'未过帐应收数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('AR_UNGLED_REMARK_CONTEXT'); --'可运行''总帐管理系统传送程序''将未过帐应收发票、收款传送至总帐';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); -- g_txt_code('REMARK'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('CUSTOMER'); --g_txt_code('DOCUMENT_NUM'); --'单据编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE/AR_NUM'); --'发票/收款编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE/AR_DATE'); --'发票/收款日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      LOG_MSG(' 开始应收事务处理凭证断号检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      -- add  begin 应收事务处理断号检查报表abby.tao@2015-12-16 -------------------------------------------------------------------
      REPORT_TR_HTML(10, NULL);
      L_RECORD                  := NULL;
      L_RECORD.TD1              := '应收事务处理凭证断号检查报表';
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
      REPORT_TR_HTML(1, L_RECORD);
   
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'AR'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'RA_CUSTOMER_TRX_ALL';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
               
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM RA_CUSTOMER_TRX_ALL  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               ' AND A.ORG_ID = ' || G_ORG_DATA(I).ORG_ID ||
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 应收事务处理断号检查报表abby.tao
   
      LOG_MSG(' 开始应收收款凭证断号检查报表      :' || TO_CHAR(SYSTIMESTAMP, 'YYYY-MM-DD HH24:MI:SSXFF5'));
      -- add  begin 应收收款凭证断号检查报表abby.tao@2015-12-16 -------------------------------------------------------------------
      REPORT_TR_HTML(10, NULL);
      L_RECORD     := NULL;
      L_RECORD.TD1 := '应收收款凭证断号检查报表';
      REPORT_TR_HTML(1, L_RECORD);
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_AR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'AR'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'AR_CASH_RECEIPTS_ALL';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
               
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM AR_CASH_RECEIPTS_ALL  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               ' AND A.ORG_ID = ' || G_ORG_DATA(I).ORG_ID ||
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 应收收款凭证断号检查报表abby.tao
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成应收关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_AR;
   /*==================================================
   Procedure Name :
       Check_Fa
   Description:
       This procedure is check fa pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_FA(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_RECORD     TD_RECORD;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Fa';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      I NUMBER;
      CURSOR FA_ADDITION_PENDING(P_BOOK_TYPE_CODE VARCHAR2) IS
         SELECT ALC1.DISPLAYED_FIELD,
                DECODE(AIA.DOC_SEQUENCE_ID, NULL, AIA.VOUCHER_NUM, AIA.DOC_SEQUENCE_VALUE) VOUCHER_NUM,
                AIA.INVOICE_NUM,
                TO_CHAR(AIA.INVOICE_DATE, 'YYYY-MM-DD')
           FROM FA_MASS_ADDITIONS FA,
                FA_LOOKUPS_VL     F,
                AP_INVOICES_ALL   AIA,
                AP_LOOKUP_CODES   ALC1
          WHERE FA.POSTING_STATUS NOT IN ('POSTED', 'SPLIT', 'DELETE')
            AND F.LOOKUP_TYPE = 'QUEUE NAME'
            AND ALC1.LOOKUP_TYPE(+) = 'INVOICE TYPE'
            AND ALC1.LOOKUP_CODE(+) = AIA.INVOICE_TYPE_LOOKUP_CODE
            AND F.LOOKUP_CODE = FA.POSTING_STATUS
            AND TRUNC(FA.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
            AND FA.TRANSACTION_TYPE_CODE IS NULL
            AND FA.INVOICE_ID = AIA.INVOICE_ID(+)
            AND FA.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE;
   
      --2014-05-07 add
      CURSOR FA_UNGLED(P_BOOK_TYPE_CODE IN VARCHAR2,
                       P_START_DATE     IN DATE,
                       P_END_DATE       IN DATE) IS
         SELECT EVENT_TYPE_NAME,
                PRINT_STATUS,
                EVENT_DATE,
                ASSET_NUM
           FROM (SELECT XTT.NAME EVENT_TYPE_NAME,
                        TO_CHAR(XLE.EVENT_DATE, 'yyyy-mm-dd') EVENT_DATE,
                        XLO1.MEANING PRINT_STATUS,
                        CASE
                           WHEN XET.EVENT_CLASS_CODE = 'DEPRECIATION' THEN
                            (SELECT FADEV.ASSET_NUMBER
                               FROM FA_DEPRN_EVENTS_V FADEV
                              WHERE FADEV.EVENT_ID = XLE.EVENT_ID
                                AND FADEV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                           ELSE
                            (SELECT FATV.ASSET_NUMBER
                               FROM FA_TRANSACTIONS_V FATV
                              WHERE TO_CHAR(FATV.TRANSACTION_HEADER_ID) =
                                    TO_CHAR(ENT.TRANSACTION_NUMBER)
                                AND FATV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                        END ASSET_NUM,
                        ENT.TRANSACTION_NUMBER
                   FROM XLA_EVENTS               XLE,
                        XLA_TRANSACTION_ENTITIES ENT,
                        XLA_SUBLEDGERS           XLS,
                        GL_PERIOD_STATUSES       GPS,
                        GL_LEDGERS               GLD,
                        XLA_EVENT_TYPES_B        XET,
                        XLA_LOOKUPS              XLO1,
                        XLA_LEDGER_OPTIONS       XLP,
                        XLA_EVENT_TYPES_TL       XTT
                  WHERE XLS.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XLE.EVENT_STATUS_CODE IN ('I', 'U')
                    AND XLE.PROCESS_STATUS_CODE IN ('U', 'D', 'E', 'R', 'I')
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND ENT.APPLICATION_ID = XLE.APPLICATION_ID
                    AND ENT.Application_Id = 140 --mod by is_chenmanqiong 20190418 tb wt-2408
                    AND ENT.LEDGER_ID = GPS.LEDGER_ID
                    AND GPS.APPLICATION_ID = 101
                    AND XLE.EVENT_DATE BETWEEN GPS.START_DATE AND GPS.END_DATE
                    AND GPS.ADJUSTMENT_PERIOD_FLAG <> 'Y'
                    AND GLD.LEDGER_ID = ENT.LEDGER_ID
                    AND XTT.APPLICATION_ID = XET.APPLICATION_ID
                    AND XTT.EVENT_TYPE_CODE = XET.EVENT_TYPE_CODE
                    AND XTT.EVENT_CLASS_CODE = XET.EVENT_CLASS_CODE
                    AND XTT.ENTITY_CODE = XET.ENTITY_CODE
                    AND XTT.LANGUAGE = USERENV('LANG')
                    AND XET.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XET.EVENT_TYPE_CODE = XLE.EVENT_TYPE_CODE
                    AND XLO1.LOOKUP_TYPE = 'XLA_EVENT_STATUS'
                    AND XLO1.LOOKUP_CODE = XLE.EVENT_STATUS_CODE
                    AND ENT.LEDGER_ID = XLP.LEDGER_ID
                    AND ENT.APPLICATION_ID = XLP.APPLICATION_ID
                    AND XLP.CAPTURE_EVENT_FLAG = 'Y'
                    AND XLE.EVENT_DATE BETWEEN P_START_DATE AND P_END_DATE
                    AND NOT EXISTS (SELECT AEH.EVENT_ID
                           FROM XLA_AE_HEADERS AEH
                          WHERE AEH.APPLICATION_ID = XLE.APPLICATION_ID
                            AND AEH.EVENT_ID = XLE.EVENT_ID)
                 UNION
                 SELECT XTT.NAME EVENT_TYPE_NAME,
                        TO_CHAR(AEH.ACCOUNTING_DATE, 'YYYY-MM-DD') EVENT_DATE,
                        XLO4.MEANING PRINT_STATUS,
                        CASE
                           WHEN XET.EVENT_CLASS_CODE = 'DEPRECIATION' THEN
                            (SELECT FADEV.ASSET_NUMBER
                               FROM FA_DEPRN_EVENTS_V FADEV
                              WHERE FADEV.EVENT_ID = XLE.EVENT_ID
                                AND FADEV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                           ELSE
                            (SELECT FATV.ASSET_NUMBER
                               FROM FA_TRANSACTIONS_V FATV
                              WHERE TO_CHAR(FATV.TRANSACTION_HEADER_ID) =
                                    TO_CHAR(ENT.TRANSACTION_NUMBER)
                                AND FATV.BOOK_TYPE_CODE = P_BOOK_TYPE_CODE)
                        END ASSET_NUM
                        
                       ,
                        ENT.TRANSACTION_NUMBER
                   FROM XLA_AE_HEADERS           AEH,
                        XLA_EVENTS               XLE,
                        XLA_TRANSACTION_ENTITIES ENT,
                        XLA_SUBLEDGERS           XLS,
                        GL_PERIOD_STATUSES       GPS,
                        GL_LEDGERS               GLD,
                        XLA_EVENT_TYPES_B        XET,
                        XLA_LOOKUPS              XLO4,
                        XLA_EVENT_TYPES_TL       XTT
                  WHERE XLS.APPLICATION_ID = AEH.APPLICATION_ID
                    AND AEH.EVENT_ID = XLE.EVENT_ID
                    AND AEH.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XLE.ENTITY_ID = ENT.ENTITY_ID
                    AND XLE.APPLICATION_ID = ENT.APPLICATION_ID
                    AND ENT.Application_Id = 140 --mod by is_chenmanqiong 20190418 tb wt-2408
                    AND AEH.PERIOD_NAME = GPS.PERIOD_NAME
                    AND AEH.LEDGER_ID = GPS.LEDGER_ID
                    AND GPS.APPLICATION_ID = 101
                    AND GLD.LEDGER_ID = AEH.LEDGER_ID
                    AND XTT.EVENT_TYPE_CODE = XET.EVENT_TYPE_CODE
                    AND XTT.EVENT_CLASS_CODE = XET.EVENT_CLASS_CODE
                    AND XTT.ENTITY_CODE = XET.ENTITY_CODE
                    AND XTT.LANGUAGE = USERENV('LANG')
                    AND XET.APPLICATION_ID = XLE.APPLICATION_ID
                    AND XET.EVENT_TYPE_CODE = AEH.EVENT_TYPE_CODE
                    AND AEH.GL_TRANSFER_STATUS_CODE IN ('N', 'E')
                    AND XLO4.LOOKUP_TYPE = 'XLA_ACCOUNTING_ENTRY_STATUS'
                    AND XLO4.LOOKUP_CODE = AEH.ACCOUNTING_ENTRY_STATUS_CODE
                    AND AEH.ACCOUNTING_DATE BETWEEN P_START_DATE AND P_END_DATE)
          WHERE ASSET_NUM IS NOT NULL
          ORDER BY EVENT_TYPE_NAME,
                   ASSET_NUM;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始资产关帐检查');
      END IF;
   
      L_RECORD.TD1 := G_TXT_CODE('FA_BATCH'); --'资产成批增加接口检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF G_FA_BOOK_TYPE_DATA.COUNT = 0 THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('FA_UNSET_SECURITY'); --'尚未设置安全性配置文件';
         REPORT_TR_HTML(11, L_RECORD);
      END IF;
   
      FOR I IN 1 .. G_FA_BOOK_TYPE_DATA.COUNT
      LOOP
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => 'Check_Fa_Flag');
         END IF;
      
         IF CHECK_FA_FLAG(G_FA_BOOK_TYPE_DATA(I).OPERATING_UNIT) THEN
            --------------------------------------------------
            FND_FILE.PUT_LINE(FND_FILE.LOG,
                              'G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE:' || I || ':' || G_FA_BOOK_TYPE_DATA(I)
                              .BOOK_TYPE_CODE);
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'OFA',
                            P_BOOK_TYPE_CODE  => G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('FA_BOOK'); --'资产帐簿';
               L_RECORD.TD2 := G_TXT_CODE('FA_ITFS_COUNT'); --'资产成批增加接口表数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_FA_PERIOD_FAILURE'); --'获取资产会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               OPEN FA_ADDITION_PENDING(P_BOOK_TYPE_CODE => G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE);
               FETCH FA_ADDITION_PENDING BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE FA_ADDITION_PENDING;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('FA_BOOK'); --'资产帐簿';
               L_RECORD.TD2 := G_TXT_CODE('FA_ITFS_COUNT'); --'资产成批增加接口表数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('FA_BATCH_REMARK_COUNT'); --'可运行''创建成批增加''程序,将接口数据导入资产模块';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('VOUCHER_NUM'); --'凭证编号';
                  L_RECORD.TD3 := G_TXT_CODE('INVOICE_NUM'); --'发票编号';
                  L_RECORD.TD4 := G_TXT_CODE('INVOICE_DATE'); --'发票日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成资产关帐检查');
      END IF;
   
      --2014-05-07 add begin
      L_RECORD.TD1 := G_TXT_CODE('FA_UNGLED'); --'资产未入账及未传送总账检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF G_FA_BOOK_TYPE_DATA.COUNT = 0 THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('FA_UNSET_SECURITY'); --'尚未设置安全性配置文件';
         REPORT_TR_HTML(11, L_RECORD);
      END IF;
   
      FOR I IN 1 .. G_FA_BOOK_TYPE_DATA.COUNT
      LOOP
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => 'Check_Fa_Flag');
         END IF;
      
         IF CHECK_FA_FLAG(G_FA_BOOK_TYPE_DATA(I).OPERATING_UNIT) THEN
            --------------------------------------------------
            FND_FILE.PUT_LINE(FND_FILE.LOG,
                              'G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE:' || I || ':' || G_FA_BOOK_TYPE_DATA(I)
                              .BOOK_TYPE_CODE);
            GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'OFA',
                            P_BOOK_TYPE_CODE  => G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE,
                            X_START_DATE      => L_START_DATE,
                            X_END_DATE        => L_END_DATE);
         
            IF L_DEBUG = 'Y' THEN
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
               HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
            END IF;
         
            IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('FA_BOOK'); --'资产帐簿';
               L_RECORD.TD2 := G_TXT_CODE('QUANTITY'); --'数量';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE;
               L_RECORD.TD2 := 'X';
               L_RECORD.TD3 := G_TXT_CODE('GET_FA_PERIOD_FAILURE'); --'获取资产会计期间失败';
               REPORT_TR_HTML(-2, L_RECORD);
            ELSE
               OPEN FA_UNGLED(G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE, L_START_DATE, L_END_DATE);
               FETCH FA_UNGLED BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE FA_UNGLED;
            
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('FA_BOOK'); --'资产帐簿';
               L_RECORD.TD2 := G_TXT_CODE('QUANTITY'); --'数量';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_FA_BOOK_TYPE_DATA(I).BOOK_TYPE_CODE;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('FA_UNGLED_REMARK_CONTEXT1') ||
                               G_TXT_CODE('FA_UNGLED_REMARK_CONTEXT2'); --'可运行 创建会计科目 - 资产 请求创建会计科目，并运行 将日记帐分录传送至 GL - 资产 请求将分录传送总账';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD.TD1 := G_TXT_CODE('EVENT_CLASS'); --'事件分类';
                  L_RECORD.TD2 := G_TXT_CODE('STATUS'); --'状态';
                  L_RECORD.TD3 := G_TXT_CODE('EVENT_DATE'); --'事件日期';
                  L_RECORD.TD4 := G_TXT_CODE('FA_ASSET_NUMBER'); --'资产编号';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '资产未入账及未传送总账检查报表');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_FA;
   /*==================================================
   Procedure Name :
       Check_Hr
   Description:
       This procedure is check hr pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_HR(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Hr';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_RECORD     TD_RECORD;
      J            NUMBER := 0;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      --changed by sxy@2009-6-9 begin
      --old script
      /*CURSOR CUR_HR_CHECK(P_ORG_ID NUMBER) IS*/
      --new script begin
      CURSOR CUR_HR_CHECK(P_BUSINESS_GROUP_ID NUMBER) IS
      --new script end
         SELECT PPR.PAYROLL_NAME,
                PPR.PAYROLL_ID,
                'Y' COST_FLAG,
                'Y' GL_FLAG
         --old script
         /*FROM PAY_PAYROLLS PPR*/
         --new script begin
           FROM PAY_ALL_PAYROLLS_F PPR
         --new script end
         --changed by sxy@2009-6-9 end
          WHERE (NOT EXISTS (SELECT 1
                               FROM PAY_PAYROLL_ACTIONS PPA
                              WHERE PPA.PAYROLL_ID = PPR.PAYROLL_ID
                                AND TRUNC(PPA.EFFECTIVE_DATE) BETWEEN L_START_DATE AND L_END_DATE
                                AND PPA.ACTION_TYPE = 'T') OR NOT EXISTS
                 (SELECT 1
                    FROM PAY_PAYROLL_ACTIONS PPA
                   WHERE PPA.PAYROLL_ID = PPR.PAYROLL_ID
                     AND PPA.EFFECTIVE_DATE BETWEEN L_START_DATE AND L_END_DATE
                     AND PPA.ACTION_TYPE = 'C') OR NOT EXISTS
                 (SELECT 1
                    FROM PAY_PAYROLL_ACTIONS PPA
                   WHERE PPA.PAYROLL_ID = PPR.PAYROLL_ID
                     AND TRUNC(PPA.EFFECTIVE_DATE) BETWEEN L_START_DATE AND L_END_DATE
                     AND PPA.ACTION_TYPE = 'R'))
               --added by sxy@2009-6-9 begin
               --old script
               /*AND PPR.ORGANIZATION_ID = P_ORG_ID;*/
               --new script
            AND PPR.BUSINESS_GROUP_ID = P_BUSINESS_GROUP_ID;
      --added by sxy@2009-6-9 end
   
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始薪资关帐检查');
      END IF;
   
      L_RECORD.TD1 := G_TXT_CODE('HR_PENDING'); --'薪资待定检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'SQLGL',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_HR_PERIOD_FAILURE'); --'获取HR会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         L_RECORD.TD1 := G_TXT_CODE('GR_SALARY_NAME'); --'工资单名称';
         L_RECORD.TD2 := G_TXT_CODE('IF_FINISH_RUN'); --'是否完成运行';
         L_RECORD.TD3 := G_TXT_CODE('FI_FINISH_COST'); --'是否完成成本计算';
         L_RECORD.TD4 := G_TXT_CODE('IF_POST_GL'); --'是否完成传送至GL';
         REPORT_TR_HTML(3, L_RECORD);
      
         --changed by sxy@2009-6-9 begin
         --old script
         --FOR I IN 1 .. G_ORG_DATA.COUNT LOOP
         --  IF CHECK_HR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
         --    J := 0;
         --    FOR REC IN CUR_HR_CHECK(G_ORG_DATA(I).ORG_ID) LOOP
         /*   IF j = 0 THEN
           l_record.td1 := '工资单名称';
           l_record.td2 := '是否完成运行';
           l_record.td3 := '是否完成成本计算';
           l_record.td3 := '是否完成传送至GL';
           report_tr_html(3,
                          l_record);
           j := 1;
         END IF;*/
         --new script begin
         FOR I IN 1 .. G_BUSINESS_GROUP_DATA.COUNT
         LOOP
            IF CHECK_HR_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               J := 0;
               FOR REC IN CUR_HR_CHECK(G_BUSINESS_GROUP_DATA(I).BUSINESS_GROUP_ID)
               LOOP
                  --new script end
                  --changed by sxy@2009-6-9 end
                  L_RECORD.TD1 := REC.PAYROLL_NAME;
                  BEGIN
                     SELECT 'Y'
                       INTO L_RECORD.TD2
                       FROM PAY_PAYROLL_ACTIONS PPA
                      WHERE PPA.PAYROLL_ID = REC.PAYROLL_ID
                        AND PPA.EFFECTIVE_DATE BETWEEN L_START_DATE AND L_END_DATE
                        AND PPA.ACTION_TYPE = 'R';
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_RECORD.TD2 := 'N';
                  END;
                  BEGIN
                     SELECT 'Y'
                       INTO L_RECORD.TD3
                       FROM PAY_PAYROLL_ACTIONS PPA
                      WHERE PPA.PAYROLL_ID = REC.PAYROLL_ID
                        AND PPA.EFFECTIVE_DATE BETWEEN L_START_DATE AND L_END_DATE
                        AND PPA.ACTION_TYPE = 'C';
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_RECORD.TD3 := 'N';
                  END;
                  BEGIN
                     SELECT 'Y'
                       INTO L_RECORD.TD4
                       FROM PAY_PAYROLL_ACTIONS PPA
                      WHERE PPA.PAYROLL_ID = REC.PAYROLL_ID
                        AND PPA.EFFECTIVE_DATE BETWEEN L_START_DATE AND L_END_DATE
                        AND PPA.ACTION_TYPE = 'T';
                  EXCEPTION
                     WHEN OTHERS THEN
                        L_RECORD.TD4 := 'N';
                  END;
               
                  REPORT_TR_HTML(-3, L_RECORD);
               END LOOP;
            END IF;
         END LOOP;
      
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成薪资关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_HR;
   /*==================================================
   Procedure Name :
       Check_GL
   Description:
       This procedure is check gl pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_GL(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_RECORD TD_RECORD;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Period';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_START_DATE DATE;
      L_END_DATE   DATE;
   
      V_SET_OF_BOOKS_ID NUMBER;
      V_DOC_ID          NUMBER;
   
      TYPE T_CUR IS REF CURSOR;
      CUR_DOC                   T_CUR;
      V_SQL_STR                 VARCHAR2(4000) := NULL;
      V_DOC_SEQUENCE_RECORD     DOC_SEQUENCE_TYPE;
      V_DOC_SEQUENCE_VALUE_TEMP NUMBER := 0;
      V_COUNT                   NUMBER := 0;
      I_LOOP                    NUMBER := 1;
   
      --总账接口表检查报表
      CURSOR CUR_GL_INTERFACE(P_C_SOB_ID NUMBER) IS
         SELECT GI.USER_JE_SOURCE_NAME SOURCE,
                GI.STATUS,
                GI.PERIOD_NAME,
                COUNT(GI.STATUS) RECORDS
           FROM GL.GL_INTERFACE GI
          WHERE (GI.SET_OF_BOOKS_ID = P_C_SOB_ID /* OR g_sob_id IS NULL*/
                OR GI.LEDGER_ID = P_C_SOB_ID)
            AND GI.STATUS <> 'PROCESSED'
            AND TRUNC(GI.ACCOUNTING_DATE) BETWEEN L_START_DATE AND L_END_DATE
          GROUP BY GI.USER_JE_SOURCE_NAME,
                   GI.STATUS,
                   GI.PERIOD_NAME;
      --
      CURSOR CUR_GL_NOPOST(P_C_SOB_ID NUMBER) IS
         SELECT JS.USER_JE_SOURCE_NAME,
                JC.USER_JE_CATEGORY_NAME,
                H.PERIOD_NAME,
                B.NAME
           FROM GL_JE_BATCHES       B,
                GL_JE_HEADERS       H,
                GL_JE_SOURCES_VL    JS,
                GL_JE_CATEGORIES_VL JC,
                GL_PERIODS          GP
         
          WHERE H.JE_BATCH_ID + 0 = B.JE_BATCH_ID + 0
            AND H.JE_SOURCE = JS.JE_SOURCE_NAME
            AND H.JE_CATEGORY = JC.JE_CATEGORY_NAME
            AND H.PERIOD_NAME = GP.PERIOD_NAME
            AND GP.START_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND GP.END_DATE BETWEEN L_START_DATE AND L_END_DATE
            AND B.STATUS <> 'P'
            AND H.LEDGER_ID = P_C_SOB_ID /* OR g_sob_id IS NULL*/
         --modify by Chen.nan 2011.03.14
         ;
   
      CURSOR L_C_SOB(P_C_SOB_ID NUMBER) IS
         SELECT SET_OF_BOOKS_ID,
                NAME
           FROM GL_SETS_OF_BOOKS
          WHERE (SET_OF_BOOKS_ID = P_C_SOB_ID OR P_C_SOB_ID IS NULL);
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始总帐关帐检查');
      END IF;
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'SQLGL',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      --总帐接口
      L_RECORD.TD1 := G_TXT_CODE('GL_ITFS'); --'总账接口表检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_GL_PERIOD_FAILURE'); --'获取总帐会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR REC IN L_C_SOB(G_SOB_ID)
         LOOP
            G_TD_REC_DATA.DELETE;
            OPEN CUR_GL_INTERFACE(REC.SET_OF_BOOKS_ID);
            FETCH CUR_GL_INTERFACE BULK COLLECT
               INTO G_TD_REC_DATA;
            CLOSE CUR_GL_INTERFACE;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('BOOK'); --'帐簿';
            L_RECORD.TD2 := G_TXT_CODE('GL_ITFS_COUNT'); --'总帐接口表数';
            L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := REC.NAME;
            L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
            L_RECORD.TD3 := '路径: (总账日记账管理职责) >> 日记账 >> 日记账导入 >> 运行'; --g_txt_code('GL_ITFS_REMARK_CONTEXT'); --'路径: (总帐财务会计职责) >> 日记帐 >> 导入 >> 运行';
            REPORT_TR_HTML(-2, L_RECORD);
         
            IF G_TD_REC_DATA.COUNT > 0 THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('VOUCHER_SOURCE'); --'凭证来源';
               L_RECORD.TD2 := G_TXT_CODE('STATUS'); --'状态';
               L_RECORD.TD3 := G_TXT_CODE('PERIOD'); --'会计期间';
               L_RECORD.TD4 := G_TXT_CODE('RECORD_COUNT'); --'记录数';
               REPORT_TR_HTML(3, L_RECORD);
            
               FOR J IN 1 .. G_TD_REC_DATA.COUNT
               LOOP
                  L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                  L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                  L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                  L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                  REPORT_TR_HTML(-3, L_RECORD);
               END LOOP;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      --总帐日记帐没有POST
      L_RECORD.TD1 := G_TXT_CODE('GL_UNGLED'); --'未过帐日记帐检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_GL_PERIOD_FAILURE'); --'获取总帐会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR REC IN L_C_SOB(G_SOB_ID)
         LOOP
            G_TD_REC_DATA.DELETE;
            OPEN CUR_GL_NOPOST(REC.SET_OF_BOOKS_ID);
            FETCH CUR_GL_NOPOST BULK COLLECT
               INTO G_TD_REC_DATA;
            CLOSE CUR_GL_NOPOST;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('BOOK'); --'帐簿';
            L_RECORD.TD2 := G_TXT_CODE('GL_UNGLED_COUNT'); --'未过帐日记帐数';
            L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := REC.NAME;
            L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
            L_RECORD.TD3 := '路径: (总账日记账管理职责) >> 日记账 >> 日记账过账'; --g_txt_code('GL_UNGLED_REMARK_CONTEXT'); --'路径: (总帐财务主管职责) >> 过帐';
            REPORT_TR_HTML(-2, L_RECORD);
         
            IF G_TD_REC_DATA.COUNT > 0 THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('VOUCHER_SOURCE'); --'凭证来源';
               L_RECORD.TD2 := G_TXT_CODE('STATUS'); --'状态';
               L_RECORD.TD3 := G_TXT_CODE('PERIOD'); --'会计期间';
               L_RECORD.TD4 := G_TXT_CODE('BATCH_NAME'); --'批名';
               REPORT_TR_HTML(3, L_RECORD);
            
               FOR J IN 1 .. G_TD_REC_DATA.COUNT
               LOOP
                  L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                  L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                  L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                  L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                  REPORT_TR_HTML(-3, L_RECORD);
               END LOOP;
            END IF;
         END LOOP;
      END IF;
   
      -- log_msg(' 开始总账凭证断号检查报表abby      :'||to_char(systimestamp,'YYYY-MM-DD HH24:MI:SSXFF5'));
      -- add  begin 总账凭证断号检查报表abby.tao@2015-12-16 -------------------------------------------------------------------
      REPORT_TR_HTML(10, NULL);
      L_RECORD     := NULL;
      L_RECORD.TD1 := '总账凭证断号检查报表';
      REPORT_TR_HTML(1, L_RECORD);
      V_DOC_SEQUENCE_VALUE_TEMP := 0;
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         IF CHECK_GL_FLAG(G_ORG_DATA(I).ORG_ID) THEN
            G_TD_REC_DATA.DELETE;
            BEGIN
               SELECT H.SET_OF_BOOKS_ID
                 INTO V_SET_OF_BOOKS_ID
                 FROM HR_OPERATING_UNITS H
                WHERE H.ORGANIZATION_ID = G_ORG_DATA(I).ORG_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  V_SET_OF_BOOKS_ID := 0;
            END;
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '组织';
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '备注';
            REPORT_TR_HTML(2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
            L_RECORD.TD2 := '';
            L_RECORD.TD3 := '需要技术更新凭证编号';
            REPORT_TR_HTML(-2, L_RECORD);
         
            L_RECORD     := NULL;
            L_RECORD.TD1 := '会计期间';
            L_RECORD.TD2 := '前一凭证编号';
            L_RECORD.TD3 := '后一凭证编号';
            L_RECORD.TD4 := '缺失数量';
            REPORT_TR_HTML(3, L_RECORD);
         
            FOR REC_PERIOD IN (SELECT DISTINCT P.PERIOD_NAME
                                 FROM GL_PERIOD_STATUSES P,
                                      FND_APPLICATION    FA
                                WHERE P.APPLICATION_ID = FA.APPLICATION_ID
                                  AND FA.APPLICATION_SHORT_NAME = 'SQLGL'
                                  AND (P.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
                                  AND P.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
                                ORDER BY P.PERIOD_NAME)
            LOOP
               BEGIN
                  SELECT DISTINCT DS.DOC_SEQUENCE_ID
                    INTO V_DOC_ID
                    FROM FND_DOCUMENT_SEQUENCES       DS,
                         FND_DOC_SEQUENCE_ASSIGNMENTS DSA
                   WHERE DS.DOC_SEQUENCE_ID = DSA.DOC_SEQUENCE_ID
                     AND DSA.SET_OF_BOOKS_ID = V_SET_OF_BOOKS_ID
                     AND TO_CHAR(DS.START_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND TO_CHAR(DS.END_DATE, 'YYYY-MM') = REC_PERIOD.PERIOD_NAME
                     AND DS.TABLE_NAME = 'GL_JE_HEADERS';
               EXCEPTION
                  WHEN OTHERS THEN
                     V_DOC_ID := 0;
               END;
               IF V_DOC_ID > 0 THEN
               
                  V_SQL_STR := 'SELECT A.DOC_SEQUENCE_VALUE FROM GL_JE_HEADERS  A WHERE A.DOC_SEQUENCE_ID = ' ||
                               V_DOC_ID || --
                               'order by A.doc_sequence_value';
               
                  OPEN CUR_DOC FOR V_SQL_STR;
                  LOOP
                     FETCH CUR_DOC
                        INTO V_DOC_SEQUENCE_RECORD;
                     V_COUNT := 0;
                     IF V_DOC_SEQUENCE_VALUE_TEMP = 0 THEN
                        V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                     ELSE
                        V_COUNT := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE -
                                   (V_DOC_SEQUENCE_VALUE_TEMP + 1);
                     END IF;
                  
                     IF V_COUNT >= 1 THEN
                        L_RECORD     := NULL;
                        L_RECORD.TD1 := REC_PERIOD.PERIOD_NAME;
                        L_RECORD.TD2 := V_DOC_SEQUENCE_VALUE_TEMP; -- 前一编号
                        L_RECORD.TD3 := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE; -- 后一编号
                        L_RECORD.TD4 := V_COUNT; --缺省数量：
                        REPORT_TR_HTML(-3, L_RECORD);
                     END IF;
                     V_DOC_SEQUENCE_VALUE_TEMP := V_DOC_SEQUENCE_RECORD.DOC_SEQUENCE_VALUE;
                  
                     EXIT WHEN CUR_DOC%NOTFOUND;
                  END LOOP;
                  CLOSE CUR_DOC;
                  NULL;
               END IF;
            END LOOP;
         END IF;
      END LOOP;
      -- add  end 总账凭证断号检查报表abby.tao
      REPORT_TR_HTML(10, NULL);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成总帐关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_GL;
   /*==================================================
   Procedure Name :
       Check_Pa
   Description:
       This procedure is check pa pending data:
   
   Argument:
           :
   History:
       1.00  2014-06-12  ye.liu  Creation
   ==================================================*/
   PROCEDURE CHECK_PA(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                      X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                      X_MSG_COUNT     OUT NOCOPY NUMBER,
                      X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Pa';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_RECORD     TD_RECORD;
      J            NUMBER := 0;
      L_START_DATE DATE;
      L_END_DATE   DATE;
      --new script begin
      CURSOR CUR_PA_CHECK(P_ORG_ID IN NUMBER) IS
         SELECT /*jc.user_je_category_name*/
          XET.NAME JOURNAL_CATEGORY,
          PC.CUSTOMER_NAME,
          PP.SEGMENT1 || '-' || PDR.DRAFT_REVENUE_NUM REVENUE_NUMBER,
          TO_CHAR(PDR.GL_DATE, 'YYYY-MM-DD') GL_DATE
           FROM XLA.XLA_TRANSACTION_ENTITIES XTE,
                XLA.XLA_EVENTS               XE,
                XLA.XLA_AE_HEADERS           XAE,
                PA.PA_DRAFT_REVENUES_ALL     PDR
                --,gl_je_categories             jc
               ,
                PA_AGREEMENTS_ALL      PA,
                PA_CUSTOMERS_V         PC,
                PA_PROJECTS            PP,
                XLA.XLA_EVENT_TYPES_TL XET
          WHERE XE.ENTITY_ID = XTE.ENTITY_ID
            AND XE.APPLICATION_ID = XTE.APPLICATION_ID
            AND XAE.ENTITY_ID(+) = XTE.ENTITY_ID
            AND XAE.APPLICATION_ID(+) = XTE.APPLICATION_ID
            AND XTE.ENTITY_CODE = 'REVENUE'
            AND NVL(XTE.SOURCE_ID_INT_1, -99) = PDR.PROJECT_ID
            AND NVL(XTE.SOURCE_ID_INT_2, -99) = PDR.DRAFT_REVENUE_NUM
               -- AND    xae.je_category_name = jc.je_category_name
            AND PP.PROJECT_ID = PDR.PROJECT_ID
            AND PDR.AGREEMENT_ID = PA.AGREEMENT_ID
            AND PC.CUSTOMER_ID = PA.CUSTOMER_ID
            AND XET.ENTITY_CODE = XTE.ENTITY_CODE
            AND XET.ENTITY_CODE = XTE.ENTITY_CODE
            AND XET.EVENT_TYPE_CODE = XE.EVENT_TYPE_CODE
            AND XET.LANGUAGE = USERENV('LANG')
            AND NVL(XAE.GL_TRANSFER_STATUS_CODE, 'N') <> 'Y'
            AND PP.ORG_ID = P_ORG_ID
            AND PDR.GL_DATE BETWEEN L_START_DATE AND L_END_DATE;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始项目未入账及未传送总账检查');
      END IF;
   
      L_RECORD.TD1 := G_TXT_CODE('PA_PENDING'); --'项目未入账及未传送总账检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'SQLGL',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      IF L_START_DATE IS NULL OR L_END_DATE IS NULL THEN
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('GET_PA_PERIOD_FAILURE'); --'获取PA会计期间失败';
         REPORT_TR_HTML(11, L_RECORD);
      ELSE
         FOR I IN 1 .. G_ORG_DATA.COUNT
         LOOP
            IF CHECK_PA_FLAG(G_ORG_DATA(I).ORG_ID) THEN
               G_TD_REC_DATA.DELETE;
               OPEN CUR_PA_CHECK(P_ORG_ID => G_ORG_DATA(I).ORG_ID);
               FETCH CUR_PA_CHECK BULK COLLECT
                  INTO G_TD_REC_DATA;
               CLOSE CUR_PA_CHECK;
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
               L_RECORD.TD2 := G_TXT_CODE('AR_UNGLED_COUNT'); --'未过帐应收数';
               L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
               REPORT_TR_HTML(2, L_RECORD);
            
               L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
               L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
               L_RECORD.TD3 := G_TXT_CODE('PA_REMARK_CONTEXT1') || G_TXT_CODE('PA_REMARK_CONTEXT2'); --'运行 PRC：创建会计科目 请求创建会计科目，并运行将日记帐分录传送至 GL 请求将分录传送总账';
               REPORT_TR_HTML(-2, L_RECORD);
            
               IF G_TD_REC_DATA.COUNT > 0 THEN
                  L_RECORD     := NULL;
                  L_RECORD.TD1 := G_TXT_CODE('CLASS'); --'类别';
                  L_RECORD.TD2 := G_TXT_CODE('CUSTOMER'); --'客户';
                  L_RECORD.TD3 := G_TXT_CODE('PA_INCOME_NUM'); --'收入编号';
                  L_RECORD.TD4 := G_TXT_CODE('PA_INCOME_DATE'); --'收入日期';
                  REPORT_TR_HTML(3, L_RECORD);
               
                  FOR J IN 1 .. G_TD_REC_DATA.COUNT
                  LOOP
                     L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
                     L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
                     L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
                     L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
                     REPORT_TR_HTML(-3, L_RECORD);
                  END LOOP;
               END IF;
            END IF;
         END LOOP;
      END IF;
   
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成项目未入账及未传送总账检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_PA;

   /*==================================================
   Procedure Name :
       get_Period_ststus
   Description:
       获取资产管理系统 期间状态
   
   Argument:
           :
   History:
       1.00  2016-01-14  hunagyixian  Creation
   ==================================================*/
   FUNCTION GET_PERIOD_STSTUS(P_PERIOD_NAME   IN VARCHAR2,
                              P_CATEGORY_NAME IN VARCHAR2) RETURN VARCHAR2 IS
      L_PERIOD_STATUS     VARCHAR2(10);
      L_PERIOD_CLOSE_DATE DATE;
   BEGIN
      BEGIN
         SELECT FDP.PERIOD_CLOSE_DATE
           INTO L_PERIOD_CLOSE_DATE
           FROM FA_DEPRN_PERIODS FDP
          WHERE FDP.PERIOD_NAME = P_PERIOD_NAME
            AND FDP.BOOK_TYPE_CODE = P_CATEGORY_NAME;
      EXCEPTION
         WHEN OTHERS THEN
            L_PERIOD_STATUS := '从未打开';
      END;
   
      IF L_PERIOD_STATUS IS NULL AND L_PERIOD_CLOSE_DATE IS NULL THEN
         L_PERIOD_STATUS := '打开';
      ELSIF L_PERIOD_CLOSE_DATE IS NOT NULL AND L_PERIOD_STATUS IS NULL THEN
         L_PERIOD_STATUS := '关闭';
      END IF;
      RETURN L_PERIOD_STATUS;
   END;

   /*==================================================
   Procedure Name :
       Check_Period
   Description:
       This procedure is check period pending data:
   
   Argument:
           :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_PERIOD(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT     OUT NOCOPY NUMBER,
                          X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_RECORD TD_RECORD;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Period';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
   
      CURSOR CUR_PERIOD_CHK(P_C_ORG_ID NUMBER) IS
      --added by sxy@2009-6-9 begin
         SELECT APP.APPLICATION_NAME APP,
                PERIOD.PERIOD_NAME,
                LOOKUP.SHOW_STATUS   SHOW_STATUS,
                SOB.NAME
           FROM HR_OPERATING_UNITS           HOU,
                GL_PERIOD_STATUSES           PERIOD,
                GL_PERIOD_STATUSES           PERIOD_START,
                GL_PERIOD_STATUSES           PERIOD_END,
                FND_APPLICATION_VL           APP,
                GL_LOOKUPS_PERIOD_STATUSES_V LOOKUP,
                GL_SETS_OF_BOOKS             SOB
          WHERE HOU.ORGANIZATION_ID = P_C_ORG_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD.SET_OF_BOOKS_ID
            AND PERIOD.APPLICATION_ID = 101 --总帐
            AND NVL(PERIOD.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
            AND HOU.SET_OF_BOOKS_ID = PERIOD_START.SET_OF_BOOKS_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD_END.SET_OF_BOOKS_ID
            AND PERIOD_START.APPLICATION_ID = 101
            AND PERIOD_END.APPLICATION_ID = 101
            AND PERIOD_START.PERIOD_NAME = G_PERIOD_FROM
            AND PERIOD_END.PERIOD_NAME = G_PERIOD_TO
            AND PERIOD.START_DATE BETWEEN PERIOD_START.START_DATE AND PERIOD_END.START_DATE
            AND PERIOD.END_DATE BETWEEN PERIOD_START.END_DATE AND PERIOD_END.END_DATE
            AND PERIOD.APPLICATION_ID = APP.APPLICATION_ID
            AND LOOKUP.STATUS_FLAG = PERIOD.CLOSING_STATUS
            AND HOU.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
         
         UNION ALL
         --added by sxy@2009-6-9 end
         SELECT APP.APPLICATION_NAME   APP,
                PERIOD.PERIOD_NAME,
                LOOKUP.DISPLAYED_FIELD SHOW_STATUS,
                SOB.NAME
           FROM HR_OPERATING_UNITS HOU,
                GL_PERIOD_STATUSES PERIOD,
                GL_PERIOD_STATUSES PERIOD_START,
                GL_PERIOD_STATUSES PERIOD_END,
                FND_APPLICATION_VL APP,
                AP_LOOKUP_CODES    LOOKUP,
                GL_SETS_OF_BOOKS   SOB
          WHERE HOU.ORGANIZATION_ID = P_C_ORG_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD.SET_OF_BOOKS_ID
            AND PERIOD.APPLICATION_ID = 200 --应付
            AND NVL(PERIOD.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
            AND HOU.SET_OF_BOOKS_ID = PERIOD_START.SET_OF_BOOKS_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD_END.SET_OF_BOOKS_ID
            AND PERIOD_START.APPLICATION_ID = 200
            AND PERIOD_END.APPLICATION_ID = 200
            AND PERIOD_START.PERIOD_NAME = G_PERIOD_FROM
            AND PERIOD_END.PERIOD_NAME = G_PERIOD_TO
            AND PERIOD.START_DATE BETWEEN PERIOD_START.START_DATE AND PERIOD_END.START_DATE
            AND PERIOD.END_DATE BETWEEN PERIOD_START.END_DATE AND PERIOD_END.END_DATE
            AND PERIOD.APPLICATION_ID = APP.APPLICATION_ID
            AND LOOKUP.LOOKUP_TYPE = 'CLOSING STATUS'
            AND LOOKUP.LOOKUP_CODE = PERIOD.CLOSING_STATUS
            AND HOU.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
         
         UNION ALL
         
         SELECT APP.APPLICATION_NAME   APP,
                PERIOD.PERIOD_NAME,
                LOOKUP.DISPLAYED_FIELD SHOW_STATUS,
                SOB.NAME
           FROM HR_OPERATING_UNITS HOU,
                GL_PERIOD_STATUSES PERIOD,
                GL_PERIOD_STATUSES PERIOD_START,
                GL_PERIOD_STATUSES PERIOD_END,
                FND_APPLICATION_VL APP,
                AP_LOOKUP_CODES    LOOKUP,
                GL_SETS_OF_BOOKS   SOB
          WHERE HOU.ORGANIZATION_ID = P_C_ORG_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD.SET_OF_BOOKS_ID
            AND PERIOD.APPLICATION_ID = 222 --应收
            AND NVL(PERIOD.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
            AND HOU.SET_OF_BOOKS_ID = PERIOD_START.SET_OF_BOOKS_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD_END.SET_OF_BOOKS_ID
            AND PERIOD_START.APPLICATION_ID = 200
            AND PERIOD_END.APPLICATION_ID = 200
            AND PERIOD_START.PERIOD_NAME = G_PERIOD_FROM
            AND PERIOD_END.PERIOD_NAME = G_PERIOD_TO
            AND PERIOD.START_DATE BETWEEN PERIOD_START.START_DATE AND PERIOD_END.START_DATE
            AND PERIOD.END_DATE BETWEEN PERIOD_START.END_DATE AND PERIOD_END.END_DATE
            AND PERIOD.APPLICATION_ID = APP.APPLICATION_ID
            AND LOOKUP.LOOKUP_TYPE = 'CLOSING STATUS'
            AND LOOKUP.LOOKUP_CODE = PERIOD.CLOSING_STATUS
            AND HOU.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
         
         UNION ALL
         
         SELECT APP.APPLICATION_NAME   APP,
                PERIOD.PERIOD_NAME,
                LOOKUP.DISPLAYED_FIELD SHOW_STATUS,
                SOB.NAME
           FROM HR_OPERATING_UNITS HOU,
                GL_PERIOD_STATUSES PERIOD,
                GL_PERIOD_STATUSES PERIOD_START,
                GL_PERIOD_STATUSES PERIOD_END,
                FND_APPLICATION_VL APP,
                AP_LOOKUP_CODES    LOOKUP,
                GL_SETS_OF_BOOKS   SOB
          WHERE HOU.ORGANIZATION_ID = P_C_ORG_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD.SET_OF_BOOKS_ID
            AND PERIOD.APPLICATION_ID = 201 --采购
            AND NVL(PERIOD.ADJUSTMENT_PERIOD_FLAG, 'N') = 'N'
            AND HOU.SET_OF_BOOKS_ID = PERIOD_START.SET_OF_BOOKS_ID
            AND HOU.SET_OF_BOOKS_ID = PERIOD_END.SET_OF_BOOKS_ID
            AND PERIOD_START.APPLICATION_ID = 200
            AND PERIOD_END.APPLICATION_ID = 200
            AND PERIOD_START.PERIOD_NAME = G_PERIOD_FROM
            AND PERIOD_END.PERIOD_NAME = G_PERIOD_TO
            AND PERIOD.START_DATE BETWEEN PERIOD_START.START_DATE AND PERIOD_END.START_DATE
            AND PERIOD.END_DATE BETWEEN PERIOD_START.END_DATE AND PERIOD_END.END_DATE
            AND PERIOD.APPLICATION_ID = APP.APPLICATION_ID
            AND LOOKUP.LOOKUP_TYPE = 'CLOSING STATUS'
            AND LOOKUP.LOOKUP_CODE = PERIOD.CLOSING_STATUS
            AND HOU.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
         
         UNION ALL
         
         SELECT LOOKUP.MEANING APP,
                PERIOD.PERIOD_NAME,
                -- decode(period.period_close_date, NULL, lookup1.meaning, lookup2.meaning) show_status,
                HSS_MONTH_END_CHK_PKG.GET_PERIOD_STSTUS(P_PERIOD_NAME   => PERIOD.PERIOD_NAME,
                                                        P_CATEGORY_NAME => BOOK.BOOK_TYPE_CODE) SHOW_STATUS,
                BOOK.BOOK_TYPE_CODE CATEGORY_NAME
           FROM HR_OPERATING_UNITS   HOU,
                FA_BOOK_CONTROLS     BOOK,
                FA_DEPRN_PERIODS     PERIOD,
                FA_DEPRN_PERIODS     PERIOD_START,
                FA_DEPRN_PERIODS     PERIOD_END,
                FND_LOOKUP_VALUES_VL LOOKUP,
                FND_LOOKUP_VALUES_VL LOOKUP1,
                FND_LOOKUP_VALUES_VL LOOKUP2
          WHERE HOU.ORGANIZATION_ID = P_C_ORG_ID
            AND HOU.SET_OF_BOOKS_ID = BOOK.SET_OF_BOOKS_ID
            AND BOOK.BOOK_TYPE_CODE = PERIOD.BOOK_TYPE_CODE
            AND BOOK.BOOK_TYPE_CODE = PERIOD_START.BOOK_TYPE_CODE
            AND BOOK.BOOK_TYPE_CODE = PERIOD_END.BOOK_TYPE_CODE(+)
            AND G_PERIOD_FROM = PERIOD_START.PERIOD_NAME
            AND G_PERIOD_TO = PERIOD_END.PERIOD_NAME(+)
            AND PERIOD.PERIOD_OPEN_DATE BETWEEN PERIOD_START.PERIOD_OPEN_DATE AND
                NVL(PERIOD_END.PERIOD_OPEN_DATE, PERIOD.PERIOD_OPEN_DATE)
               /* AND nvl(period.period_close_date, period_start.period_close_date) BETWEEN period_start.period_close_date AND
               nvl(period_end.period_close_date, period.period_close_date)*/
            AND NVL(NVL(PERIOD.PERIOD_CLOSE_DATE, PERIOD_START.PERIOD_CLOSE_DATE), SYSDATE) BETWEEN
                NVL(PERIOD_START.PERIOD_CLOSE_DATE, SYSDATE) AND
                NVL(NVL(PERIOD_END.PERIOD_CLOSE_DATE, PERIOD.PERIOD_CLOSE_DATE), SYSDATE) --modified by  huangyixian 20160114
            AND LOOKUP.LOOKUP_TYPE = 'HSS_ME_CHK_CODE'
            AND LOOKUP.LOOKUP_CODE = 'FA_SYS'
            AND LOOKUP1.LOOKUP_TYPE = 'HSS_ME_CHK_CODE'
            AND LOOKUP1.LOOKUP_CODE = 'OPEN'
            AND LOOKUP2.LOOKUP_TYPE = 'HSS_ME_CHK_CODE'
            AND LOOKUP2.LOOKUP_CODE = 'CLOSE'
         
         UNION ALL
         
         SELECT LOOKUP.MEANING        APP,
                PERIOD.PERIOD_NAME,
                LOOKUP1.MEANING       SHOW_STATUS,
                OOD.ORGANIZATION_NAME CATEGORY_NAME
           FROM ORG_ACCT_PERIODS             PERIOD,
                ORG_ACCT_PERIODS             PERIOD_START,
                ORG_ACCT_PERIODS             PERIOD_END,
                FND_LOOKUP_VALUES_VL         LOOKUP,
                FND_LOOKUP_VALUES_VL         LOOKUP1,
                ORG_ORGANIZATION_DEFINITIONS OOD
          WHERE OOD.OPERATING_UNIT = P_C_ORG_ID
            AND PERIOD.ORGANIZATION_ID = PERIOD_START.ORGANIZATION_ID
            AND PERIOD_START.PERIOD_NAME = G_PERIOD_FROM
            AND PERIOD.ORGANIZATION_ID = PERIOD_END.ORGANIZATION_ID(+)
            AND PERIOD_END.PERIOD_NAME(+) = G_PERIOD_TO
            AND PERIOD.PERIOD_START_DATE BETWEEN PERIOD_START.PERIOD_START_DATE AND
                NVL(PERIOD_END.PERIOD_START_DATE, PERIOD.PERIOD_START_DATE)
            AND PERIOD.SCHEDULE_CLOSE_DATE BETWEEN PERIOD_START.SCHEDULE_CLOSE_DATE AND
                NVL(PERIOD_END.SCHEDULE_CLOSE_DATE, PERIOD.SCHEDULE_CLOSE_DATE)
            AND LOOKUP.LOOKUP_TYPE = 'HSS_ME_CHK_CODE'
            AND LOOKUP.LOOKUP_CODE = 'INV_SYS'
            AND LOOKUP1.LOOKUP_TYPE = 'MTL_ACCT_PERIOD_STATUS'
            AND DECODE(NVL(PERIOD.PERIOD_CLOSE_DATE, SYSDATE),
                       PERIOD.PERIOD_CLOSE_DATE,
                       DECODE(PERIOD.OPEN_FLAG,
                              'N',
                              DECODE(PERIOD.SUMMARIZED_FLAG, 'N', 65, 66),
                              'Y',
                              4,
                              'P',
                              2,
                              4),
                       3) = LOOKUP1.LOOKUP_CODE(+)
            AND PERIOD.ORGANIZATION_ID = OOD.ORGANIZATION_ID
         /*      UNION ALL
         SELECT lookup.meaning  app,
                pap.period_name,
                pal.meaning     show_status,
                sob.name
           FROM pa_periods_all       pap,
                pa_periods_all       pap_start,
                pa_periods_all       pap_end,
                gl_periods           glp,
                gl_ledgers           gll,
                pa_lookups           pal,
                gl_sets_of_books     sob,
                fnd_lookup_values_vl lookup
          WHERE pap.gl_period_name = glp.period_name
            AND glp.period_set_name = gll.period_set_name
            AND glp.adjustment_period_flag = 'N'
            AND pal.lookup_type = 'CLOSING STATUS'
            AND pal.lookup_code = pap.status
            AND pap.org_id = pap_start.org_id
            AND pap.org_id = pap_end.org_id
            AND pap_start.period_name = g_period_from
            AND pap_end.period_name = g_period_to
            AND pap.start_date BETWEEN pap_start.start_date AND pap_end.start_date
            AND pap.end_date BETWEEN pap_start.end_date AND pap_end.end_date
            AND gll.ledger_id = sob.set_of_books_id
            AND lookup.lookup_type = 'HSS_ME_CHK_CODE'
            AND lookup.lookup_code = 'PA_SYS' --项目PA 期间
            AND pap.org_id = p_c_org_id*/
         /*  UNION ALL
         SELECT lookup_app.meaning     app,
                period.period_name,
                lookup.displayed_field show_status,
                sob.name
           FROM hr_operating_units   hou,
                gl_period_statuses   period,
                gl_period_statuses   period_start,
                gl_period_statuses   period_end,
                ap_lookup_codes      lookup,
                gl_sets_of_books     sob,
                fnd_lookup_values_vl lookup_app
          WHERE hou.organization_id = p_c_org_id
            AND hou.set_of_books_id = period.set_of_books_id
            AND period.application_id = 8721 --项目GL 期间
            AND nvl(period.adjustment_period_flag, 'N') = 'N'
            AND hou.set_of_books_id = period_start.set_of_books_id
            AND hou.set_of_books_id = period_end.set_of_books_id
            AND period_start.application_id = 200
            AND period_end.application_id = 200
            AND period_start.period_name = g_period_from
            AND period_end.period_name = g_period_to
            AND period.start_date BETWEEN period_start.start_date AND period_end.start_date
            AND period.end_date BETWEEN period_start.end_date AND period_end.end_date
            AND lookup.lookup_type = 'CLOSING STATUS'
            AND lookup.lookup_code = period.closing_status
            AND hou.set_of_books_id = sob.set_of_books_id
            AND lookup_app.lookup_type = 'HSS_ME_CHK_CODE'
            AND lookup_app.lookup_code = 'PA_SYS_GL' --项目GL 期间*/
         ;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始期间状态关帐检查');
      END IF;
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('ALL_MODEL_PERIOD'); --'各模块会计期检查报表';
      REPORT_TR_HTML(1, L_RECORD);
   
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         G_TD_REC_DATA.DELETE;
         OPEN CUR_PERIOD_CHK(G_ORG_DATA(I).ORG_ID);
         FETCH CUR_PERIOD_CHK BULK COLLECT
            INTO G_TD_REC_DATA;
         CLOSE CUR_PERIOD_CHK;
      
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织';
         L_RECORD.TD2 := G_TXT_CODE('OPEN_PERIOD_COUNT'); --'打开会计期数';
         L_RECORD.TD3 := G_TXT_CODE('REMARK'); --'备注';
         REPORT_TR_HTML(2, L_RECORD);
      
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
         L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
         L_RECORD.TD3 := G_TXT_CODE('ALL_MD_PERIOD_REMARK_CONTEX'); --'根据‘各模块会计期检查报表’明细信息关闭相关会计期';
         REPORT_TR_HTML(-2, L_RECORD);
      
         IF G_TD_REC_DATA.COUNT > 0 THEN
            L_RECORD.TD1 := G_TXT_CODE('MODEL'); --'模块';
            L_RECORD.TD2 := G_TXT_CODE('PERIOD'); --'期间';
            L_RECORD.TD3 := G_TXT_CODE('STATUS'); --'状态';
            L_RECORD.TD4 := G_TXT_CODE('GL/FA/INV'); --'总帐帐簿/资产帐簿/库存组织';
            REPORT_TR_HTML(3, L_RECORD);
         
            FOR J IN 1 .. G_TD_REC_DATA.COUNT
            LOOP
               L_RECORD.TD1 := G_TD_REC_DATA(J).TD1;
               L_RECORD.TD2 := G_TD_REC_DATA(J).TD2;
               L_RECORD.TD3 := G_TD_REC_DATA(J).TD3;
               L_RECORD.TD4 := G_TD_REC_DATA(J).TD4;
               REPORT_TR_HTML(-3, L_RECORD);
            END LOOP;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成期间状态关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_PERIOD;

   /*==================================================
   Procedure Name :
       Check_Account_Remain
   Description:
       This procedure is check account remain amount pending data:
   
   Argument:
   
   History:
       1.00  2008-03-18  hand  Creation
       1.01  2009-01-12  Yao.Rong Modify
   ==================================================*/
   PROCEDURE CHECK_ACCOUNT_REMAIN(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                  P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                  X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                  X_MSG_COUNT     OUT NOCOPY NUMBER,
                                  X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_Account_Remain';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_RECORD          TD_RECORD2;
      L_START_DATE      DATE;
      L_END_DATE        DATE;
      L_CURR_COUNT      NUMBER;
      L_CURR_SUM_AMOUNT NUMBER;
      L_PRE_ACCOUNT     VARCHAR2(25);
   
      --added by Yao.Rong 2008-01-12 bgn
      L_COMPANY_COL_NM VARCHAR2(100);
      L_ACCOUNT_COL_NM VARCHAR2(100);
   
      L_SGMT_NM         VARCHAR2(100);
      L_COMPANY_SGMT_NM VARCHAR2(100);
      L_ACCOUNT_SGMT_NM VARCHAR2(100);
   
      TYPE L_CURSOR IS REF CURSOR;
      CUR_CHECK_ACC_REM L_CURSOR;
   
      L_SQL   VARCHAR2(9999);
      L_DUMMY VARCHAR2(100);
   
      L_APPL_ID NUMBER;
   
      CURSOR L_C_SOB(P_C_SOB_ID NUMBER) IS
         SELECT SET_OF_BOOKS_ID,
                NAME
           FROM GL_SETS_OF_BOOKS
          WHERE (SET_OF_BOOKS_ID = P_C_SOB_ID OR P_C_SOB_ID IS NULL);
   
      L_GET_PARM_FLAG BOOLEAN := TRUE;
      --added by Yao.Rong 2008-01-12 end
   
      L_REC_TAB2 TD_REC_TAB_TYPE2;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始中转科目关帐检查');
      END IF;
   
      GET_PERIOD_DATE(P_APPL_SHORT_NAME => 'SQLGL',
                      X_START_DATE      => L_START_DATE,
                      X_END_DATE        => L_END_DATE);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_START_DATE, 'yyyy-mm-dd'));
         HSS_CONC_UTL.LOG_MSG(P_MSG => TO_CHAR(L_END_DATE, 'yyyy-mm-dd'));
      END IF;
   
      L_RECORD.TD1 := G_TXT_CODE('ACCOUNT_REMAIN'); --'余额不为零中转科目关帐检查';
      REPORT_TR_HTML2(4, L_RECORD);
   
      FOR REC IN L_C_SOB(G_SOB_ID)
      LOOP
         L_GET_PARM_FLAG := TRUE;
         BEGIN
         
            SELECT SEG_ATT_VAL.APPLICATION_COLUMN_NAME
              INTO L_COMPANY_SGMT_NM
              FROM GL_SETS_OF_BOOKS             SOB,
                   FND_APPLICATION              APP,
                   FND_SEGMENT_ATTRIBUTE_VALUES SEG_ATT_VAL
             WHERE REC.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
               AND 'SQLGL' = APP.APPLICATION_SHORT_NAME
               AND APP.APPLICATION_ID = SEG_ATT_VAL.APPLICATION_ID
               AND 'GL#' = SEG_ATT_VAL.ID_FLEX_CODE
               AND SOB.CHART_OF_ACCOUNTS_ID = SEG_ATT_VAL.ID_FLEX_NUM
                  --added by sxy@2009-6-9 begin
                  --old script
                  /*and seg_att_val.segment_attribute_type = 'GL_INTERCOMPANY'*/
                  --new script
               AND SEG_ATT_VAL.SEGMENT_ATTRIBUTE_TYPE = 'GL_BALANCING'
                  --added by sxy@2009-6-9 end
               AND SEG_ATT_VAL.ATTRIBUTE_VALUE = 'Y';
         
            SELECT SEG_ATT_VAL.APPLICATION_COLUMN_NAME
              INTO L_ACCOUNT_SGMT_NM
              FROM GL_SETS_OF_BOOKS             SOB,
                   FND_APPLICATION              APP,
                   FND_SEGMENT_ATTRIBUTE_VALUES SEG_ATT_VAL
             WHERE REC.SET_OF_BOOKS_ID = SOB.SET_OF_BOOKS_ID
               AND 'SQLGL' = APP.APPLICATION_SHORT_NAME
               AND APP.APPLICATION_ID = SEG_ATT_VAL.APPLICATION_ID
               AND 'GL#' = SEG_ATT_VAL.ID_FLEX_CODE
               AND SOB.CHART_OF_ACCOUNTS_ID = SEG_ATT_VAL.ID_FLEX_NUM
               AND SEG_ATT_VAL.SEGMENT_ATTRIBUTE_TYPE = 'GL_ACCOUNT'
               AND SEG_ATT_VAL.ATTRIBUTE_VALUE = 'Y';
         
            L_SGMT_NM := L_COMPANY_SGMT_NM; --FORM参数表中指定
            SELECT FLEX_SGMT.APPLICATION_COLUMN_NAME
              INTO L_COMPANY_COL_NM
              FROM FND_APPLICATION      APPL,
                   GL_SETS_OF_BOOKS     SOB,
                   FND_ID_FLEX_SEGMENTS FLEX_SGMT
             WHERE APPL.APPLICATION_SHORT_NAME = 'SQLGL'
               AND SOB.SET_OF_BOOKS_ID = REC.SET_OF_BOOKS_ID
               AND FLEX_SGMT.APPLICATION_ID = APPL.APPLICATION_ID
               AND FLEX_SGMT.ID_FLEX_CODE = 'GL#'
               AND FLEX_SGMT.ID_FLEX_NUM = SOB.CHART_OF_ACCOUNTS_ID
                  --added by sxy@2009-6-9 begin
                  --old script
                  /*AND FLEX_SGMT.SEGMENT_NAME = L_SGMT_NM*/
                  --new script
               AND FLEX_SGMT.APPLICATION_COLUMN_NAME = L_SGMT_NM
                  --added by sxy@2009-6-9 end
               AND FLEX_SGMT.ENABLED_FLAG = 'Y';
         
            L_SGMT_NM := L_ACCOUNT_SGMT_NM; --FORM参数表中指定
            SELECT FLEX_SGMT.APPLICATION_COLUMN_NAME,
                   FLEX_SGMT.SEGMENT_NAME
              INTO L_ACCOUNT_COL_NM,
                   L_DUMMY
              FROM FND_APPLICATION      APPL,
                   GL_SETS_OF_BOOKS     SOB,
                   FND_ID_FLEX_SEGMENTS FLEX_SGMT
             WHERE APPL.APPLICATION_SHORT_NAME = 'SQLGL'
               AND SOB.SET_OF_BOOKS_ID = REC.SET_OF_BOOKS_ID
               AND FLEX_SGMT.APPLICATION_ID = APPL.APPLICATION_ID
               AND FLEX_SGMT.ID_FLEX_CODE = 'GL#'
               AND FLEX_SGMT.ID_FLEX_NUM = SOB.CHART_OF_ACCOUNTS_ID
                  --added by sxy@2009-6-9 begin
                  --old script
                  /*AND FLEX_SGMT.SEGMENT_NAME = L_SGMT_NM*/
                  --new script
               AND FLEX_SGMT.APPLICATION_COLUMN_NAME = L_SGMT_NM
                  --added by sxy@2009-6-9 end
               AND FLEX_SGMT.ENABLED_FLAG = 'Y';
         EXCEPTION
            WHEN OTHERS THEN
               L_GET_PARM_FLAG := FALSE;
            
               IF L_DEBUG = 'Y' THEN
                  HSS_CONC_UTL.LOG_MSG(P_MSG => '获取帐簿(' || REC.NAME ||
                                                ')帐户结构中company或account段的位置失败');
                  HSS_CONC_UTL.LOG_MSG(P_MSG => SQLERRM);
               END IF;
         END;
      
         L_SGMT_NM    := L_DUMMY;
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('BOOK'); --'帐簿:';
         L_RECORD.TD2 := REC.NAME;
         REPORT_TR_HTML2(8, L_RECORD);
      
         IF L_GET_PARM_FLAG THEN
            SELECT APPLICATION_ID
              INTO L_APPL_ID
              FROM FND_APPLICATION
             WHERE APPLICATION_SHORT_NAME = 'SQLGL';
            LOG_MSG(G_SOB_ID ||
                    '------------------------------------------------------------------------');
            LOG_MSG('   g_check_all_sob:' || G_CHECK_ALL_SOB);
            IF G_CHECK_ALL_SOB = 'Y' THEN
               L_SQL := 'SELECT gcc.' || L_COMPANY_COL_NM || ',
                           gcc.' || L_ACCOUNT_COL_NM || ',
                           VLU.DESCRIPTION ACCOUNT_DESC,
                           GB.CURRENCY_CODE,
                           GSB.CURRENCY_CODE BASE_CURRENCY_CODE,
                           SUM(decode(gb.currency_code,
                                      gsb.currency_code,
                                      (nvl(gb.begin_balance_dr_beq, 0) - nvl(gb.begin_balance_cr_beq, 0)) + (nvl(gb.period_net_dr_beq, 0) - nvl(gb.period_net_cr_beq, 0)),
                                      (nvl(gb.begin_balance_dr, 0) - nvl(gb.begin_balance_cr, 0)) + (nvl(gb.period_net_dr, 0) - nvl(gb.period_net_cr, 0)))) ytd,
                           SUM( (nvl(gb.begin_balance_dr_beq, 0) - nvl(gb.begin_balance_cr_beq, 0)) + (nvl(gb.period_net_dr_beq, 0) - nvl(gb.period_net_cr_beq, 0))  ) ytd_beq
                    FROM GL_BALANCES          GB,
                         GL_CODE_COMBINATIONS GCC,
                         GL_SETS_OF_BOOKS     GSB,
                         GL_PERIOD_STATUSES   GPS,
                         FND_ID_FLEX_SEGMENTS FLX,
                         FND_FLEX_VALUES_VL   VLU
                    WHERE GB.TEMPLATE_ID IS NULL
                          AND (GB.LEDGER_ID = ' || REC.SET_OF_BOOKS_ID ||
                        ' OR ' || REC.SET_OF_BOOKS_ID || ' IS NULL)
                          ------------------------------------------------
                          AND ' || L_APPL_ID ||
                        ' = GPS.APPLICATION_ID
                          AND ' || REC.SET_OF_BOOKS_ID ||
                        ' = GPS.SET_OF_BOOKS_ID
                          AND GB.PERIOD_NAME = GPS.PERIOD_NAME
                          AND GB.LEDGER_ID = GPS.SET_OF_BOOKS_ID
                          /*AND GPS.START_DATE BETWEEN to_date(''' ||
                        TO_CHAR(L_START_DATE, 'yyyy-mm-dd') || ''',''yyyy-mm-dd'') AND to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') ||
                        ''',''yyyy-mm-dd'')
                          AND GPS.END_DATE BETWEEN to_date(''' ||
                        TO_CHAR(L_START_DATE, 'yyyy-mm-dd') || ''',''yyyy-mm-dd'') AND to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') ||
                        ''',''yyyy-mm-dd'')*/
                          AND GPS.END_DATE = to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') ||
                        ''',''yyyy-mm-dd'')
                          AND gb.PERIOD_NAME  = to_char(to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') || ''',''yyyy-mm-dd''),''FMYYYY-MM'')

                    ------------------------------------------------
                          AND GB.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
                          AND GB.LEDGER_ID = GSB.SET_OF_BOOKS_ID
                          AND ' || L_APPL_ID ||
                        ' = FLX.APPLICATION_ID
                          AND ''GL#'' = FLX.ID_FLEX_CODE
                          AND GSB.CHART_OF_ACCOUNTS_ID = FLX.ID_FLEX_NUM
                          AND ''' || L_SGMT_NM ||
                        ''' = FLX.SEGMENT_NAME
                          AND FLX.FLEX_VALUE_SET_ID = VLU.FLEX_VALUE_SET_ID
                          AND GCC.' || L_ACCOUNT_COL_NM ||
                        ' = VLU.FLEX_VALUE
                    GROUP BY GCC.' || L_COMPANY_COL_NM || ',
                          GCC.' || L_ACCOUNT_COL_NM || ',
                          VLU.DESCRIPTION,
                          GB.CURRENCY_CODE,
                          GSB.CURRENCY_CODE
                    order by gcc.segment1,
                          gcc.segment3,
                          gb.currency_code';
            ELSE
               L_SQL := 'SELECT gcc.' || L_COMPANY_COL_NM || ',
                           gcc.' || L_ACCOUNT_COL_NM || ',
                           VLU.DESCRIPTION ACCOUNT_DESC,
                           GB.CURRENCY_CODE,
                           GSB.CURRENCY_CODE BASE_CURRENCY_CODE,
                           SUM(decode(gb.currency_code,
                                      gsb.currency_code,
                                      (nvl(gb.begin_balance_dr_beq, 0) - nvl(gb.begin_balance_cr_beq, 0)) + (nvl(gb.period_net_dr_beq, 0) - nvl(gb.period_net_cr_beq, 0)),
                                      (nvl(gb.begin_balance_dr, 0) - nvl(gb.begin_balance_cr, 0)) + (nvl(gb.period_net_dr, 0) - nvl(gb.period_net_cr, 0)))) ytd,
                           SUM( (nvl(gb.begin_balance_dr_beq, 0) - nvl(gb.begin_balance_cr_beq, 0)) + (nvl(gb.period_net_dr_beq, 0) - nvl(gb.period_net_cr_beq, 0))  ) ytd_beq
                    FROM GL_BALANCES          GB,
                         GL_CODE_COMBINATIONS GCC,
                         GL_SETS_OF_BOOKS     GSB,
                         GL_PERIOD_STATUSES   GPS,
                         FND_ID_FLEX_SEGMENTS FLX,
                         FND_FLEX_VALUES_VL   VLU,
                         --HSS_MONTH_END_COMPANYS_ALL ME_COM,
                         HSS_MONTH_END_ACCOUNTS_ALL ME_ACT
                    WHERE GB.TEMPLATE_ID IS NULL
                          AND (GB.LEDGER_ID = ' || REC.SET_OF_BOOKS_ID ||
                        ' OR ' || REC.SET_OF_BOOKS_ID || ' IS NULL)
                          ------------------------------------------------
                          AND ' || L_APPL_ID ||
                        ' = GPS.APPLICATION_ID
                          AND ' || REC.SET_OF_BOOKS_ID ||
                        ' = GPS.SET_OF_BOOKS_ID
                          AND GB.PERIOD_NAME = GPS.PERIOD_NAME
                          AND GB.LEDGER_ID = GPS.SET_OF_BOOKS_ID
                          /*AND GPS.START_DATE BETWEEN to_date(''' ||
                        TO_CHAR(L_START_DATE, 'yyyy-mm-dd') || ''',''yyyy-mm-dd'') AND to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') ||
                        ''',''yyyy-mm-dd'')
                          AND GPS.END_DATE BETWEEN to_date(''' ||
                        TO_CHAR(L_START_DATE, 'yyyy-mm-dd') || ''',''yyyy-mm-dd'') AND to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') ||
                        ''',''yyyy-mm-dd'')*/
                          AND GPS.END_DATE = to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') ||
                        ''',''yyyy-mm-dd'')
                           AND gb.PERIOD_NAME  = to_char(to_date(''' ||
                        TO_CHAR(L_END_DATE, 'yyyy-mm-dd') || ''',''yyyy-mm-dd''),''FMYYYY-MM'')

                          ------------------------------------------------
                          AND GB.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
                          AND GB.LEDGER_ID = GSB.SET_OF_BOOKS_ID
                          AND ' || L_APPL_ID ||
                        ' = FLX.APPLICATION_ID
                          AND ''GL#'' = FLX.ID_FLEX_CODE
                          AND GSB.CHART_OF_ACCOUNTS_ID = FLX.ID_FLEX_NUM
                          AND ''' || L_SGMT_NM ||
                        ''' = FLX.SEGMENT_NAME
                          AND FLX.FLEX_VALUE_SET_ID = VLU.FLEX_VALUE_SET_ID
                          AND GCC.' || L_ACCOUNT_COL_NM ||
                        ' = VLU.FLEX_VALUE
                          -----------------------------------------------------
                          AND ' || REC.SET_OF_BOOKS_ID ||
                        ' = ME_ACT.SET_OF_BOOKS_ID
                          AND GCC.' || L_COMPANY_COL_NM ||
                        ' = ME_ACT.COMPANY_SEGMENT
                          -----------------------------------------------------
                          AND ME_ACT.ME_COMPANY_ID = ME_ACT.ME_COMPANY_ID
                          AND GCC.' || L_ACCOUNT_COL_NM ||
                        ' = ME_ACT.ACCOUNT_SEGMENT
                    GROUP BY GCC.' || L_COMPANY_COL_NM || ',
                          GCC.' || L_ACCOUNT_COL_NM || ',
                          VLU.DESCRIPTION,
                          GB.CURRENCY_CODE,
                          GSB.CURRENCY_CODE
                    order by gcc.segment1,
                          gcc.segment3,
                          gb.currency_code';
            END IF; --modify by Chen.nan 2011.03.14
            --(replace all 'GB.SET_OF_BOOKS_ID' with 'GB.LEDGER_ID')
            FND_FILE.PUT_LINE(FND_FILE.LOG, 'l_sql:   ' || L_SQL);
            OPEN CUR_CHECK_ACC_REM FOR L_SQL;
            FETCH CUR_CHECK_ACC_REM BULK COLLECT
               INTO G_TD_REC_DATA2;
            CLOSE CUR_CHECK_ACC_REM;
         
            IF G_TD_REC_DATA2.COUNT > 0 THEN
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('COM'); --'公司段';
               L_RECORD.TD2 := G_TXT_CODE('ACCOUNT_CODE'); --'科目代码';
               L_RECORD.TD3 := G_TXT_CODE('ACCOUNT_DSP'); --'科目说明';
               L_RECORD.TD4 := G_TXT_CODE('CURRENCY'); --'币种';
               L_RECORD.TD5 := G_TXT_CODE('ACCOUNT_REMAIN1'); --'科目余额';
               REPORT_TR_HTML2(5, L_RECORD);
               L_RECORD.TD1 := G_TXT_CODE('CRC_REMAIN'); --'原币余额';
               L_RECORD.TD2 := G_TXT_CODE('CCRC_REMAIN'); --'本币余额';
               REPORT_TR_HTML2(6, L_RECORD);
            
               L_PRE_ACCOUNT     := '#';
               L_CURR_COUNT      := 0;
               L_CURR_SUM_AMOUNT := 0;
            
               FOR J IN 1 .. G_TD_REC_DATA2.COUNT
               LOOP
                  IF TO_NUMBER(G_TD_REC_DATA2(J).TD6) <> 0 AND
                     TO_NUMBER(G_TD_REC_DATA2(J).TD7) <> 0 THEN
                     IF G_TD_REC_DATA2(J).TD1 || '.' || G_TD_REC_DATA2(J).TD2 <> L_PRE_ACCOUNT THEN
                        IF L_CURR_COUNT = 0 THEN
                           -- 程序首次进入，数据插入 临时记录表
                           L_REC_TAB2(1).TD1 := G_TD_REC_DATA2(J).TD1;
                           L_REC_TAB2(1).TD2 := G_TD_REC_DATA2(J).TD2;
                           L_REC_TAB2(1).TD3 := G_TD_REC_DATA2(J).TD3;
                           L_REC_TAB2(1).TD4 := G_TD_REC_DATA2(J).TD4;
                           L_REC_TAB2(1).TD5 := G_TD_REC_DATA2(J).TD6;
                           L_REC_TAB2(1).TD6 := G_TD_REC_DATA2(J).TD7;
                        ELSIF L_CURR_COUNT = 1 THEN
                           -- 说明上一组只有 一行记录，输出临时记录表,并清空 。再将本次记录插入临时记录表
                           L_RECORD.TD1 := L_REC_TAB2(1).TD1;
                           L_RECORD.TD2 := L_REC_TAB2(1).TD2;
                           L_RECORD.TD3 := L_REC_TAB2(1).TD3;
                           L_RECORD.TD4 := L_REC_TAB2(1).TD4;
                           L_RECORD.TD5 := L_REC_TAB2(1).TD5;
                           L_RECORD.TD6 := L_REC_TAB2(1).TD6;
                           REPORT_TR_HTML2(7, L_RECORD);
                        
                           --
                           L_REC_TAB2.DELETE;
                           L_REC_TAB2(1).TD1 := G_TD_REC_DATA2(J).TD1;
                           L_REC_TAB2(1).TD2 := G_TD_REC_DATA2(J).TD2;
                           L_REC_TAB2(1).TD3 := G_TD_REC_DATA2(J).TD3;
                           L_REC_TAB2(1).TD4 := G_TD_REC_DATA2(J).TD4;
                           L_REC_TAB2(1).TD5 := G_TD_REC_DATA2(J).TD6;
                           L_REC_TAB2(1).TD6 := G_TD_REC_DATA2(J).TD7;
                        
                        ELSIF L_CURR_COUNT > 1 THEN
                           IF L_CURR_SUM_AMOUNT <> 0 THEN
                              FOR K IN 1 .. L_REC_TAB2.COUNT
                              LOOP
                                 L_RECORD.TD1 := L_REC_TAB2(K).TD1;
                                 L_RECORD.TD2 := L_REC_TAB2(K).TD2;
                                 L_RECORD.TD3 := L_REC_TAB2(K).TD3;
                                 L_RECORD.TD4 := L_REC_TAB2(K).TD4;
                                 L_RECORD.TD5 := L_REC_TAB2(K).TD5;
                                 L_RECORD.TD6 := L_REC_TAB2(K).TD6;
                                 REPORT_TR_HTML2(7, L_RECORD);
                              END LOOP;
                              L_RECORD.TD1 := NULL;
                              L_RECORD.TD2 := NULL;
                              L_RECORD.TD3 := NULL;
                              L_RECORD.TD4 := 'ALL';
                              L_RECORD.TD5 := NULL;
                              L_RECORD.TD6 := L_CURR_SUM_AMOUNT;
                              REPORT_TR_HTML2(7, L_RECORD);
                           END IF;
                        
                           L_REC_TAB2.DELETE;
                           L_REC_TAB2(1).TD1 := G_TD_REC_DATA2(J).TD1;
                           L_REC_TAB2(1).TD2 := G_TD_REC_DATA2(J).TD2;
                           L_REC_TAB2(1).TD3 := G_TD_REC_DATA2(J).TD3;
                           L_REC_TAB2(1).TD4 := G_TD_REC_DATA2(J).TD4;
                           L_REC_TAB2(1).TD5 := G_TD_REC_DATA2(J).TD6;
                           L_REC_TAB2(1).TD6 := G_TD_REC_DATA2(J).TD7;
                        END IF;
                        L_PRE_ACCOUNT     := G_TD_REC_DATA2(J).TD1 || '.' || G_TD_REC_DATA2(J).TD2;
                        L_CURR_COUNT      := 1;
                        L_CURR_SUM_AMOUNT := G_TD_REC_DATA2(J).TD7;
                     ELSE
                        DECLARE
                           L_TEMP_I NUMBER;
                        BEGIN
                           L_TEMP_I := L_REC_TAB2.COUNT;
                           L_TEMP_I := L_TEMP_I + 1;
                        
                           L_REC_TAB2(L_TEMP_I).TD1 := G_TD_REC_DATA2(J).TD1;
                           L_REC_TAB2(L_TEMP_I).TD2 := G_TD_REC_DATA2(J).TD2;
                           L_REC_TAB2(L_TEMP_I).TD3 := G_TD_REC_DATA2(J).TD3;
                           L_REC_TAB2(L_TEMP_I).TD4 := G_TD_REC_DATA2(J).TD4;
                           L_REC_TAB2(L_TEMP_I).TD5 := G_TD_REC_DATA2(J).TD6;
                           L_REC_TAB2(L_TEMP_I).TD6 := G_TD_REC_DATA2(J).TD7;
                           L_CURR_COUNT := L_CURR_COUNT + 1;
                           L_CURR_SUM_AMOUNT := L_CURR_SUM_AMOUNT +
                                                TO_NUMBER(G_TD_REC_DATA2(J).TD7);
                        END;
                     END IF;
                  END IF;
               END LOOP;
               IF L_CURR_SUM_AMOUNT <> 0 THEN
                  FOR K IN 1 .. L_REC_TAB2.COUNT
                  LOOP
                     L_RECORD.TD1 := L_REC_TAB2(K).TD1;
                     L_RECORD.TD2 := L_REC_TAB2(K).TD2;
                     L_RECORD.TD3 := L_REC_TAB2(K).TD3;
                     L_RECORD.TD4 := L_REC_TAB2(K).TD4;
                     L_RECORD.TD5 := L_REC_TAB2(K).TD5;
                     L_RECORD.TD6 := L_REC_TAB2(K).TD6;
                     REPORT_TR_HTML2(7, L_RECORD);
                  END LOOP;
                  L_RECORD.TD1 := NULL;
                  L_RECORD.TD2 := NULL;
                  L_RECORD.TD3 := NULL;
                  L_RECORD.TD4 := 'ALL';
                  L_RECORD.TD5 := NULL;
                  L_RECORD.TD6 := L_CURR_SUM_AMOUNT;
                  REPORT_TR_HTML2(7, L_RECORD);
               END IF;
            
            ELSE
               L_RECORD     := NULL;
               L_RECORD.TD1 := G_TXT_CODE('NO_DATA'); --'无数据';
               REPORT_TR_HTML2(9, L_RECORD);
            END IF;
         ELSE
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('LOCATION_FAIL'); --'定位帐户结构中company或account段失败';
            REPORT_TR_HTML2(9, L_RECORD);
         END IF;
      
      END LOOP;
   
      REPORT_TR_HTML(10, NULL);
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成中转科目关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_ACCOUNT_REMAIN;

   /*==================================================
   Procedure Name :
       CHECK_ACCOUNT_NO_RESP
   Description:
       This procedure is check ACCOUNT NO RESP data:
   Argument:
           :
   History:
       1.00  2018-03-30  ECHIZEN  Creation
   ==================================================*/
   PROCEDURE CHECK_ACCOUNT_NO_RESP(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                   P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                   X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                                   X_MSG_COUNT     OUT NOCOPY NUMBER,
                                   X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_RECORD TD_RECORD4;
      L_API_NAME       CONSTANT VARCHAR2(30) := 'CHECK_ACCOUNT_NO_RESP';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
   
      CURSOR CUR_PERIOD_CHK(P_C_ORG_ID NUMBER) IS
         SELECT /*+ parallel(GB 8) */
          GB.PERIOD_NAME,
          HOU.NAME,
          GB.ACCOUNTING_FLEXFIELD,
          XLA_OA_FUNCTIONS_PKG.GET_CCID_DESCRIPTION(GB.CHART_OF_ACCOUNTS_ID, GB.CODE_COMBINATION_ID) ACCOUNT_DESC,
          GB.PTD_BAL
           FROM CUX_GLBAL_V        GB,
                HR_OPERATING_UNITS HOU
          WHERE GB.LEDGER_ID = HOU.SET_OF_BOOKS_ID
            AND GB.SEGMENT1 = HOU.SHORT_CODE
            AND HOU.ORGANIZATION_ID = P_C_ORG_ID
            AND GB.PERIOD_NAME BETWEEN G_PERIOD_FROM AND G_PERIOD_TO
            AND GB.SEGMENT2 = '0'
            AND GB.PTD_BAL <> 0
            AND NVL(GB.SUMMARY_FLAG, 'N') = 'N'
            AND GB.BKWGZ = 0
            AND EXISTS
          (SELECT 1
                   FROM FND_FLEX_VALUE_SETS FFS,
                        FND_FLEX_VALUES_VL  FFV
                  WHERE FFS.FLEX_VALUE_SET_ID = FFV.FLEX_VALUE_SET_ID
                    AND FFV.FLEX_VALUE = GB.SEGMENT3
                    AND FFS.FLEX_VALUE_SET_NAME = 'ALPHA_GL_ACC'
                    AND SUBSTR(FFV.COMPILED_VALUE_ATTRIBUTES, 5, 1) IN ('E', 'R'));
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始损益类科目没带成本中心的检查');
      END IF;
   
      L_RECORD     := NULL;
      L_RECORD.TD1 := G_TXT_CODE('ACCOUNT_NO_RESP'); --'损益类科目没带成本中心的检查';
      REPORT_TR_HTML4(1, L_RECORD);
   
      FOR I IN 1 .. G_ORG_DATA.COUNT
      LOOP
         G_TD_REC_DATA4.DELETE;
      
         OPEN CUR_PERIOD_CHK(G_ORG_DATA(I).ORG_ID);
         FETCH CUR_PERIOD_CHK BULK COLLECT
            INTO G_TD_REC_DATA4;
         CLOSE CUR_PERIOD_CHK;
      
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('PERIOD'); --'期间';
         L_RECORD.TD2 := G_TXT_CODE('BOOK'); --'账簿';
         L_RECORD.TD3 := G_TXT_CODE('ACCOUNT_CODE'); --'科目组合';
         L_RECORD.TD4 := G_TXT_CODE('ACCOUNT_DSP'); --'科目说明';
         L_RECORD.TD5 := G_TXT_CODE('ACCOUNT_REMAIN1'); --'科目余额';
         REPORT_TR_HTML4(4, L_RECORD);
      
         /*L_RECORD     := NULL;
         L_RECORD.TD1 := G_ORG_DATA(I).ORG_NAME;
         L_RECORD.TD2 := G_TD_REC_DATA.COUNT;
         L_RECORD.TD3 := G_TXT_CODE('ALL_MD_PERIOD_REMARK_CONTEX'); --'根据‘各模块会计期检查报表’明细信息关闭相关会计期';
         REPORT_TR_HTML(-2, L_RECORD);*/
      
         IF G_TD_REC_DATA4.COUNT > 0 THEN
            /* L_RECORD.TD1 := G_TXT_CODE('MODEL'); --'模块';
            L_RECORD.TD2 := G_TXT_CODE('PERIOD'); --'期间';
            L_RECORD.TD3 := G_TXT_CODE('STATUS'); --'状态';
            L_RECORD.TD4 := G_TXT_CODE('GL/FA/INV'); --'总帐帐簿/资产帐簿/库存组织';
            REPORT_TR_HTML(3, L_RECORD);*/
         
            FOR J IN 1 .. G_TD_REC_DATA4.COUNT
            LOOP
               L_RECORD.TD1 := G_TD_REC_DATA4(J).TD1;
               L_RECORD.TD2 := G_TD_REC_DATA4(J).TD2;
               L_RECORD.TD3 := G_TD_REC_DATA4(J).TD3;
               L_RECORD.TD4 := G_TD_REC_DATA4(J).TD4;
               L_RECORD.TD5 := G_TD_REC_DATA4(J).TD5;
               REPORT_TR_HTML4(-4, L_RECORD);
            END LOOP;
         END IF;
      END LOOP;
   
      REPORT_TR_HTML4(10, NULL);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成损益类科目没带成本中心的检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_ACCOUNT_NO_RESP;

   /*==================================================
   Procedure Name :
       Check_GL_Sub
   Description:
       This procedure is check gl and sub account data:
   
   Argument:
       p_report_id    :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CHECK_GL_SUB(P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          P_COMMIT        IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT     OUT NOCOPY NUMBER,
                          X_MSG_DATA      OUT NOCOPY VARCHAR2) AS
      L_API_NAME       CONSTANT VARCHAR2(30) := 'Check_GL_Sub';
      L_SAVEPOINT_NAME CONSTANT VARCHAR2(30) := NULL;
      L_RECORD           TD_RECORD3;
      L_CURR_COUNT       NUMBER;
      L_CURR_SUM_AMOUNT1 NUMBER;
      L_CURR_SUM_AMOUNT2 NUMBER;
      L_CURR_SUM_AMOUNT3 NUMBER;
      L_GL_BAL_ORIG      NUMBER;
      L_GL_BAL           NUMBER;
      L_PRE_ACCOUNT      VARCHAR2(25);
      /**********************
      检查帐簿
      **********************/
      CURSOR CUR_ALL_GL_SET_BOOK IS
         SELECT GSB.NAME,
                GSB.SHORT_NAME,
                GSB.SET_OF_BOOKS_ID,
                GSB.CURRENCY_CODE,
                GPS.PERIOD_NAME,
                GPS.START_DATE,
                GPS.END_DATE
           FROM GL_SETS_OF_BOOKS   GSB,
                GL_PERIOD_STATUSES GPS,
                GL_PERIOD_STATUSES GPS2,
                GL_PERIOD_STATUSES GPS3
          WHERE (GSB.SET_OF_BOOKS_ID = G_SOB_ID OR G_SOB_ID IS NULL)
            AND GSB.SET_OF_BOOKS_ID = GPS.SET_OF_BOOKS_ID
            AND GSB.SET_OF_BOOKS_ID = GPS2.SET_OF_BOOKS_ID
            AND GSB.SET_OF_BOOKS_ID = GPS3.SET_OF_BOOKS_ID
            AND GPS.START_DATE BETWEEN GPS2.START_DATE AND GPS3.END_DATE
            AND GPS.END_DATE BETWEEN GPS2.START_DATE AND GPS3.END_DATE
            AND GPS2.PERIOD_NAME = G_PERIOD_FROM
            AND GPS3.PERIOD_NAME = G_PERIOD_TO
            AND GPS.APPLICATION_ID = 200
            AND GPS2.APPLICATION_ID = 200
            AND GPS3.APPLICATION_ID = 200;
      /**********************
      应付子模块
      **********************/
      CURSOR CUR_CHECK_AP_SUB(P_SET_OF_BOOKS_ID IN NUMBER,
                              P_PERIOD_NAME     IN VARCHAR2) IS
         SELECT 'AP',
                NULL,
                GCC.SEGMENT3,
                GB.CURRENCY_CODE,
                NULL,
                SUM((NVL(GB.BEGIN_BAL_ENTERED_DR, 0) - NVL(GB.BEGIN_BAL_ENTERED_CR, 0))) ACCOUNT_ORG,
                SUM((NVL(GB.BEGIN_BAL_ACCOUNTED_DR, 0) - NVL(GB.BEGIN_BAL_ACCOUNTED_CR, 0))) ACCOUNTED
           FROM (SELECT *
                   FROM JG_ZZ_AP_TMP_BAL
                 UNION ALL
                 SELECT *
                   FROM JG_ZZ_AP_BALANCES) GB,
                GL_CODE_COMBINATIONS GCC
          WHERE GB.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
            AND GB.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID
            AND GB.PERIOD_NAME = P_PERIOD_NAME
          GROUP BY GCC.SEGMENT3,
                   GB.CURRENCY_CODE;
   
      /**********************
      应收子模块
      **********************/
      CURSOR CUR_CHECK_AR_SUB(P_SET_OF_BOOKS_ID IN NUMBER,
                              P_PERIOD_NAME     IN VARCHAR2) IS
         SELECT 'AR',
                NULL,
                GCC.SEGMENT3,
                GB.CURRENCY_CODE,
                NULL,
                SUM((NVL(GB.BEGIN_BAL_ENTERED_DR, 0) - NVL(GB.BEGIN_BAL_ENTERED_CR, 0))) ACCOUNT_ORG,
                SUM((NVL(GB.BEGIN_BAL_ACCOUNTED_DR, 0) - NVL(GB.BEGIN_BAL_ACCOUNTED_CR, 0))) ACCOUNTED
           FROM JG_ZZ_AR_BALANCES_V  GB,
                GL_CODE_COMBINATIONS GCC
          WHERE GB.CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
            AND GB.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID
            AND GB.PERIOD_NAME = P_PERIOD_NAME
          GROUP BY GCC.SEGMENT3,
                   GB.CURRENCY_CODE;
      /************************************
      资产子模块
      成本汇总报表 准备金汇总报表
      *************************************/
      CURSOR CUR_CHECK_FA_SUB(P_SET_OF_BOOKS_ID IN VARCHAR2,
                              P_PERIOD_NAME     IN VARCHAR2) IS
         SELECT 'FA',
                TO_CHAR(NULL) ACC_DESC,
                SEGMENT3,
                TO_CHAR(NULL) CUR,
                TO_CHAR(NULL) BASE_CUR,
                SUM(COST) COST,
                SUM(COST) BASE_COST
           FROM (SELECT /*+ index(dd FA_DEPRN_DETAIL_U1) */
                  GCC.SEGMENT3,
                  DD.COST COST
                   FROM FA_DISTRIBUTION_HISTORY  DH,
                        FA_DEPRN_DETAIL          DD,
                        FA_ASSET_HISTORY         AH,
                        FA_CATEGORY_BOOKS        CB,
                        FA_BOOKS                 BK,
                        GL_CODE_COMBINATIONS_KFV GCC,
                        FA_DEPRN_PERIODS         P2,
                        FA_BOOK_CONTROLS         BC
                  WHERE P2.BOOK_TYPE_CODE = BC.BOOK_TYPE_CODE
                    AND P2.PERIOD_NAME = P_PERIOD_NAME
                    AND BC.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID
                    AND DH.BOOK_TYPE_CODE = BC.DISTRIBUTION_SOURCE_BOOK
                    AND NVL(P2.PERIOD_CLOSE_DATE, SYSDATE) BETWEEN DH.DATE_EFFECTIVE AND
                        NVL(DH.DATE_INEFFECTIVE, SYSDATE)
                    AND DD.ASSET_ID = DH.ASSET_ID
                    AND DD.BOOK_TYPE_CODE = BC.BOOK_TYPE_CODE
                    AND DD.DISTRIBUTION_ID = DH.DISTRIBUTION_ID
                    AND DD.PERIOD_COUNTER <= P2.PERIOD_COUNTER
                    AND DD.DEPRN_SOURCE_CODE = 'D'
                    AND DD.PERIOD_COUNTER =
                        (SELECT MAX(SUB_DD.PERIOD_COUNTER)
                           FROM FA_DEPRN_DETAIL SUB_DD
                          WHERE SUB_DD.BOOK_TYPE_CODE = BC.BOOK_TYPE_CODE
                            AND SUB_DD.DISTRIBUTION_ID = DH.DISTRIBUTION_ID
                            AND DH.DISTRIBUTION_ID = DD.DISTRIBUTION_ID
                            AND SUB_DD.PERIOD_COUNTER <= P2.PERIOD_COUNTER)
                    AND AH.ASSET_ID = DH.ASSET_ID
                    AND AH.ASSET_TYPE != 'EXPENSED'
                    AND NVL(P2.PERIOD_CLOSE_DATE, SYSDATE) BETWEEN AH.DATE_EFFECTIVE AND
                        NVL(AH.DATE_INEFFECTIVE, SYSDATE)
                    AND CB.CATEGORY_ID = AH.CATEGORY_ID
                    AND CB.BOOK_TYPE_CODE = DD.BOOK_TYPE_CODE -- changed from book var to column
                    AND BK.BOOK_TYPE_CODE = CB.BOOK_TYPE_CODE
                    AND BK.ASSET_ID = DD.ASSET_ID
                       -- AND dh.code_combination_id = gcc.code_combination_id
                    AND CB.ASSET_COST_ACCOUNT_CCID = GCC.CODE_COMBINATION_ID
                    AND NVL(P2.PERIOD_CLOSE_DATE, SYSDATE) BETWEEN BK.DATE_EFFECTIVE AND
                        NVL(BK.DATE_INEFFECTIVE, SYSDATE)
                    AND NVL(BK.PERIOD_COUNTER_FULLY_RETIRED, P2.PERIOD_COUNTER + 1) >
                        P2.PERIOD_COUNTER - 1
                    AND DECODE(AH.ASSET_TYPE, 'CAPITALIZED', CB.ASSET_COST_ACCT, NULL) IS NOT NULL
                 UNION ALL
                 SELECT /*+ index(dd FA_DEPRN_DETAIL_U1) */
                  GCC.SEGMENT3,
                  --dd.cost cost
                  DD.DEPRN_RESERVE * -1
                   FROM FA_DISTRIBUTION_HISTORY  DH,
                        FA_DEPRN_DETAIL          DD,
                        FA_ASSET_HISTORY         AH,
                        FA_CATEGORY_BOOKS        CB,
                        FA_BOOKS                 BK,
                        GL_CODE_COMBINATIONS_KFV GCC,
                        FA_DEPRN_PERIODS         P2,
                        FA_BOOK_CONTROLS         BC
                  WHERE P2.BOOK_TYPE_CODE = BC.BOOK_TYPE_CODE
                    AND P2.PERIOD_NAME = P_PERIOD_NAME
                    AND BC.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID
                    AND DH.BOOK_TYPE_CODE = BC.DISTRIBUTION_SOURCE_BOOK
                    AND NVL(P2.PERIOD_CLOSE_DATE, SYSDATE) BETWEEN DH.DATE_EFFECTIVE AND
                        NVL(DH.DATE_INEFFECTIVE, SYSDATE)
                    AND DD.ASSET_ID = DH.ASSET_ID
                    AND DD.BOOK_TYPE_CODE = BC.BOOK_TYPE_CODE
                    AND DD.DISTRIBUTION_ID = DH.DISTRIBUTION_ID
                    AND DD.PERIOD_COUNTER <= P2.PERIOD_COUNTER
                    AND DD.DEPRN_SOURCE_CODE = 'D'
                    AND DD.PERIOD_COUNTER =
                        (SELECT MAX(SUB_DD.PERIOD_COUNTER)
                           FROM FA_DEPRN_DETAIL SUB_DD
                          WHERE SUB_DD.BOOK_TYPE_CODE = BC.BOOK_TYPE_CODE
                            AND SUB_DD.DISTRIBUTION_ID = DH.DISTRIBUTION_ID
                            AND DH.DISTRIBUTION_ID = DD.DISTRIBUTION_ID
                            AND SUB_DD.PERIOD_COUNTER <= P2.PERIOD_COUNTER)
                    AND AH.ASSET_ID = DH.ASSET_ID
                    AND AH.ASSET_TYPE = 'CAPITALIZED'
                    AND NVL(P2.PERIOD_CLOSE_DATE, SYSDATE) BETWEEN AH.DATE_EFFECTIVE AND
                        NVL(AH.DATE_INEFFECTIVE, SYSDATE)
                    AND CB.CATEGORY_ID = AH.CATEGORY_ID
                    AND CB.BOOK_TYPE_CODE = DD.BOOK_TYPE_CODE
                    AND BK.BOOK_TYPE_CODE = CB.BOOK_TYPE_CODE
                       -- AND dh.code_combination_id = gcc.code_combination_id
                    AND CB.RESERVE_ACCOUNT_CCID = GCC.CODE_COMBINATION_ID
                    AND BK.ASSET_ID = DD.ASSET_ID
                    AND NVL(P2.PERIOD_CLOSE_DATE, SYSDATE) BETWEEN BK.DATE_EFFECTIVE AND
                        NVL(BK.DATE_INEFFECTIVE, SYSDATE)
                    AND NVL(BK.PERIOD_COUNTER_FULLY_RETIRED, P2.PERIOD_COUNTER + 1) >
                        P2.PERIOD_COUNTER - 1
                    AND DEPRN_RESERVE_ACCT IS NOT NULL)
          GROUP BY SEGMENT3;
   
      /**********************
      库存子模块
      参考标准化库存收发存
         期间成本  定期库存值报表
      **********************/
      CURSOR CUR_CHECK_INV_SUB(P_SET_OF_BOOKS_ID IN NUMBER,
                               P_PERIOD_NAME     IN VARCHAR2,
                               P_END_DATE        IN DATE) IS
         SELECT 'INV',
                NULL,
                GCC.SEGMENT3,
                NULL,
                NULL,
                ROUND(SUM(CPIC.ITEM_COST * CPIC.TOTAL_LAYER_QUANTITY), 2) AMOUNT,
                ROUND(SUM(CPIC.ITEM_COST * CPIC.TOTAL_LAYER_QUANTITY), 2) AMOUNT1
           FROM CST_PAC_ITEM_COSTS           CPIC,
                CST_COST_GROUPS              CCG,
                GL_CODE_COMBINATIONS         GCC,
                CST_PAC_PERIODS              CPP,
                MTL_PARAMETERS               MP,
                ORG_ORGANIZATION_DEFINITIONS OOD
          WHERE CPIC.COST_GROUP_ID = CCG.COST_GROUP_ID
            AND CCG.ORGANIZATION_ID = MP.ORGANIZATION_ID
            AND MP.MATERIAL_ACCOUNT = GCC.CODE_COMBINATION_ID
            AND CPIC.PAC_PERIOD_ID = CPP.PAC_PERIOD_ID
            AND MP.ORGANIZATION_ID = OOD.ORGANIZATION_ID
            AND OOD.LEGAL_ENTITY = P_SET_OF_BOOKS_ID
            AND CPP.PERIOD_NAME = P_PERIOD_NAME
          GROUP BY GCC.SEGMENT3
         UNION ALL
         SELECT 'INV',
                NULL,
                SEGMENT3,
                NULL,
                NULL,
                ROUND(SUM(AMOUNT), 2) AMOUNT,
                ROUND(SUM(AMOUNT), 2) AMOUNT2
           FROM (SELECT (MOQD.PRIMARY_TRANSACTION_QUANTITY * CIC.ITEM_COST) AMOUNT,
                        GCC.SEGMENT3
                   FROM MTL_ONHAND_QUANTITIES_DETAIL MOQD,
                        MTL_SECONDARY_INVENTORIES    MSINV,
                        CST_ITEM_COSTS               CIC,
                        GL_CODE_COMBINATIONS         GCC,
                        MTL_PARAMETERS               MP,
                        ORG_ORGANIZATION_DEFINITIONS OOD
                  WHERE MOQD.ORGANIZATION_ID = MSINV.ORGANIZATION_ID(+)
                    AND MOQD.SUBINVENTORY_CODE = MSINV.SECONDARY_INVENTORY_NAME(+)
                    AND NVL(MSINV.ASSET_INVENTORY, 1) = 1
                    AND MOQD.INVENTORY_ITEM_ID = CIC.INVENTORY_ITEM_ID
                    AND MOQD.ORGANIZATION_ID = CIC.ORGANIZATION_ID
                    AND CIC.ORGANIZATION_ID = MP.ORGANIZATION_ID
                    AND CIC.COST_TYPE_ID = MP.PRIMARY_COST_METHOD
                    AND MP.MATERIAL_ACCOUNT = GCC.CODE_COMBINATION_ID
                    AND MP.ORGANIZATION_ID = OOD.ORGANIZATION_ID
                    AND OOD.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID
                 UNION ALL
                 SELECT - (NVL(GET_TRX_INV_VALUE(MMT.TRANSACTION_ID), 0)),
                        GCC.SEGMENT3
                   FROM MTL_MATERIAL_TRANSACTIONS    MMT,
                        MTL_SECONDARY_INVENTORIES    MSINV,
                        CST_ITEM_COSTS               CIC,
                        GL_CODE_COMBINATIONS         GCC,
                        MTL_PARAMETERS               MP,
                        ORG_ORGANIZATION_DEFINITIONS OOD
                  WHERE MMT.ORGANIZATION_ID = MSINV.ORGANIZATION_ID(+)
                    AND MMT.SUBINVENTORY_CODE = MSINV.SECONDARY_INVENTORY_NAME(+)
                    AND NVL(MSINV.ASSET_INVENTORY, 1) = 1
                    AND MMT.TRANSACTION_ACTION_ID <> 24
                    AND MMT.INVENTORY_ITEM_ID = CIC.INVENTORY_ITEM_ID
                    AND MMT.ORGANIZATION_ID = CIC.ORGANIZATION_ID
                    AND CIC.ORGANIZATION_ID = MP.ORGANIZATION_ID
                    AND CIC.COST_TYPE_ID = MP.PRIMARY_COST_METHOD
                    AND MP.MATERIAL_ACCOUNT = GCC.CODE_COMBINATION_ID
                    AND MP.ORGANIZATION_ID = OOD.ORGANIZATION_ID
                    AND MMT.TRANSACTION_DATE >= P_END_DATE + 1
                    AND OOD.SET_OF_BOOKS_ID = P_SET_OF_BOOKS_ID)
          GROUP BY SEGMENT3;
   BEGIN
      -- start activity to create savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := HSS_API.START_ACTIVITY(P_PKG_NAME       => G_PKG_NAME,
                                                P_API_NAME       => L_API_NAME,
                                                P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                P_INIT_MSG_LIST  => P_INIT_MSG_LIST);
   
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '开始子模块总帐关帐检查');
      END IF;
   
      L_RECORD.TD1 := G_TXT_CODE('SUB_GL'); --'子模块与总帐对帐';
      REPORT_TR_HTML3(11, L_RECORD);
      FOR REC IN CUR_ALL_GL_SET_BOOK
      LOOP
         L_RECORD     := NULL;
         L_RECORD.TD1 := G_TXT_CODE('ORG'); --'组织: ';
         L_RECORD.TD2 := REC.NAME;
         L_RECORD.TD3 := G_TXT_CODE('PERIOD'); --'期间: ';
         L_RECORD.TD4 := REC.PERIOD_NAME;
         REPORT_TR_HTML3(12, L_RECORD);
         L_RECORD.TD1 := G_TXT_CODE('SUB_MODEL'); --'子模块名称: ';
         L_RECORD.TD2 := G_TXT_CODE('ACCOUNT'); --'科目';
         L_RECORD.TD3 := G_TXT_CODE('CURRENCY'); --'币种';
         L_RECORD.TD4 := G_TXT_CODE('SUB_REMAIN'); --'子模块余额';
         L_RECORD.TD5 := G_TXT_CODE('GL_REMAIN'); --'总帐余额';
         L_RECORD.TD6 := G_TXT_CODE('DIFFERENCE'); --'差异';
         REPORT_TR_HTML3(13, L_RECORD);
         L_RECORD.TD1 := G_TXT_CODE('CRC_AMOUNT'); --'原币金额：';
         L_RECORD.TD2 := G_TXT_CODE('CCRC_AMOUNT'); --'本位币金额';
         L_RECORD.TD3 := G_TXT_CODE('CRC_AMOUNT'); --'原币金额';
         L_RECORD.TD4 := G_TXT_CODE('CCRC_AMOUNT'); --'本位币金额';
         L_RECORD.TD5 := G_TXT_CODE('CRC_AMOUNT'); --'原币金额';
         L_RECORD.TD6 := G_TXT_CODE('CCRC_AMOUNT'); --'本位币金额';
         REPORT_TR_HTML3(16, L_RECORD);
      
         /****************************
         检查应付子模块
         *****************************/
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => '开始应付子子模块总帐关帐检查');
         END IF;
         OPEN CUR_CHECK_AP_SUB(REC.SET_OF_BOOKS_ID, REC.PERIOD_NAME);
         FETCH CUR_CHECK_AP_SUB BULK COLLECT
            INTO G_TD_REC_DATA2;
         CLOSE CUR_CHECK_AP_SUB;
      
         IF G_TD_REC_DATA2.COUNT > 0 THEN
         
            L_PRE_ACCOUNT      := '#';
            L_CURR_COUNT       := 0;
            L_CURR_SUM_AMOUNT1 := 0;
            L_CURR_SUM_AMOUNT2 := 0;
            L_CURR_SUM_AMOUNT3 := 0;
         
            FOR J IN 1 .. G_TD_REC_DATA2.COUNT
            LOOP
            
               GET_GL_REMAIN(P_INIT_MSG_LIST  => FND_API.G_TRUE,
                             P_COMMIT         => FND_API.G_TRUE,
                             X_RETURN_STATUS  => X_RETURN_STATUS,
                             X_MSG_COUNT      => X_MSG_COUNT,
                             X_MSG_DATA       => X_MSG_DATA,
                             P_SEGMENT3       => G_TD_REC_DATA2(J).TD3,
                             P_CURRENCY_CODE  => REC.CURRENCY_CODE,
                             P_PERIOD_NAME    => REC.PERIOD_NAME,
                             P_SET_OF_BOOK_ID => REC.SET_OF_BOOKS_ID,
                             X_GL_BAL         => L_GL_BAL,
                             X_GL_BAL_ORIG    => L_GL_BAL_ORIG);
               IF X_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
                  RAISE FND_API.G_EXC_ERROR;
               ELSIF X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
                  RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
               END IF;
            
               IF G_TD_REC_DATA2(J).TD1 <> L_PRE_ACCOUNT AND L_CURR_COUNT > 1 THEN
                  L_RECORD.TD1 := NULL;
                  L_RECORD.TD2 := NULL;
                  L_RECORD.TD3 := 'ALL';
                  L_RECORD.TD4 := NULL;
                  L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
                  L_RECORD.TD6 := NULL;
                  L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
                  L_RECORD.TD8 := NULL;
                  L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
                  REPORT_TR_HTML3(15, L_RECORD);
                  L_CURR_COUNT       := 0;
                  L_CURR_SUM_AMOUNT1 := 0;
                  L_CURR_SUM_AMOUNT2 := 0;
                  L_CURR_SUM_AMOUNT3 := 0;
               END IF;
            
               IF L_PRE_ACCOUNT = G_TD_REC_DATA2(J).TD3 THEN
                  L_RECORD.TD2 := NULL;
               ELSE
                  L_RECORD.TD2 := G_TD_REC_DATA2(J).TD3;
               
               END IF;
               IF L_PRE_ACCOUNT = '#' THEN
                  L_RECORD.TD1 := G_TXT_CODE('AP'); --'应付';
               ELSE
                  L_RECORD.TD1 := NULL;
               END IF;
            
               L_RECORD.TD3 := G_TD_REC_DATA2(J).TD4;
               L_RECORD.TD4 := G_TD_REC_DATA2(J).TD6;
               L_RECORD.TD5 := G_TD_REC_DATA2(J).TD7;
               L_RECORD.TD6 := L_GL_BAL_ORIG;
               L_RECORD.TD7 := L_GL_BAL;
               L_RECORD.TD8 := G_TD_REC_DATA2(J).TD6 - L_GL_BAL_ORIG;
               L_RECORD.TD9 := G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
               IF L_PRE_ACCOUNT = '#' THEN
                  REPORT_TR_HTML3(14, L_RECORD, G_TD_REC_DATA2.COUNT);
               ELSE
                  REPORT_TR_HTML3(15, L_RECORD);
               END IF;
               L_PRE_ACCOUNT := G_TD_REC_DATA2(J).TD2;
               IF G_TD_REC_DATA2(J).TD4 <> REC.CURRENCY_CODE THEN
                  L_CURR_SUM_AMOUNT1 := L_CURR_SUM_AMOUNT1 + G_TD_REC_DATA2(J).TD7;
                  L_CURR_SUM_AMOUNT2 := L_CURR_SUM_AMOUNT2 + L_GL_BAL;
                  L_CURR_SUM_AMOUNT3 := L_CURR_SUM_AMOUNT3 + G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
                  L_CURR_COUNT       := L_CURR_COUNT + 1;
               END IF;
            
            END LOOP;
         
            IF L_CURR_COUNT > 1 THEN
               L_RECORD.TD1 := NULL;
               L_RECORD.TD2 := NULL;
               L_RECORD.TD3 := 'ALL';
               L_RECORD.TD4 := NULL;
               L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
               L_RECORD.TD6 := NULL;
               L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
               L_RECORD.TD8 := NULL;
               L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
               REPORT_TR_HTML3(15, L_RECORD);
            END IF;
         ELSE
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('AP'); --'应付';
            L_RECORD.TD2 := G_TXT_CODE('NO_DATA'); --'无数据';
            REPORT_TR_HTML3(17, L_RECORD);
         END IF;
      
         /****************************
         检查应收子模块
         *****************************/
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => '开始应收子子模块总帐关帐检查');
         END IF;
         OPEN CUR_CHECK_AR_SUB(REC.SET_OF_BOOKS_ID, REC.PERIOD_NAME);
         FETCH CUR_CHECK_AR_SUB BULK COLLECT
            INTO G_TD_REC_DATA2;
         CLOSE CUR_CHECK_AR_SUB;
      
         IF G_TD_REC_DATA2.COUNT > 0 THEN
         
            L_PRE_ACCOUNT      := '#';
            L_CURR_COUNT       := 0;
            L_CURR_SUM_AMOUNT1 := 0;
            L_CURR_SUM_AMOUNT2 := 0;
            L_CURR_SUM_AMOUNT3 := 0;
         
            FOR J IN 1 .. G_TD_REC_DATA2.COUNT
            LOOP
               GET_GL_REMAIN(P_INIT_MSG_LIST  => FND_API.G_TRUE,
                             P_COMMIT         => FND_API.G_TRUE,
                             X_RETURN_STATUS  => X_RETURN_STATUS,
                             X_MSG_COUNT      => X_MSG_COUNT,
                             X_MSG_DATA       => X_MSG_DATA,
                             P_SEGMENT3       => G_TD_REC_DATA2(J).TD3,
                             P_CURRENCY_CODE  => REC.CURRENCY_CODE,
                             P_PERIOD_NAME    => REC.PERIOD_NAME,
                             P_SET_OF_BOOK_ID => REC.SET_OF_BOOKS_ID,
                             X_GL_BAL         => L_GL_BAL,
                             X_GL_BAL_ORIG    => L_GL_BAL_ORIG);
               IF X_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
                  RAISE FND_API.G_EXC_ERROR;
               ELSIF X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
                  RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
               END IF;
            
               IF G_TD_REC_DATA2(J).TD1 <> L_PRE_ACCOUNT AND L_CURR_COUNT > 1 THEN
                  L_RECORD.TD1 := NULL;
                  L_RECORD.TD2 := NULL;
                  L_RECORD.TD3 := 'ALL';
                  L_RECORD.TD4 := NULL;
                  L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
                  L_RECORD.TD6 := NULL;
                  L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
                  L_RECORD.TD8 := NULL;
                  L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
                  REPORT_TR_HTML3(15, L_RECORD);
                  L_CURR_COUNT       := 0;
                  L_CURR_SUM_AMOUNT1 := 0;
                  L_CURR_SUM_AMOUNT2 := 0;
                  L_CURR_SUM_AMOUNT3 := 0;
               END IF;
            
               IF L_PRE_ACCOUNT = G_TD_REC_DATA2(J).TD3 THEN
                  L_RECORD.TD2 := NULL;
               ELSE
                  L_RECORD.TD2 := G_TD_REC_DATA2(J).TD3;
               
               END IF;
               IF L_PRE_ACCOUNT = '#' THEN
                  L_RECORD.TD1 := G_TXT_CODE('AR'); --'应收';
               ELSE
                  L_RECORD.TD1 := NULL;
               END IF;
            
               L_RECORD.TD3 := G_TD_REC_DATA2(J).TD4;
               L_RECORD.TD4 := G_TD_REC_DATA2(J).TD6;
               L_RECORD.TD5 := G_TD_REC_DATA2(J).TD7;
               L_RECORD.TD6 := L_GL_BAL_ORIG;
               L_RECORD.TD7 := L_GL_BAL;
               L_RECORD.TD8 := G_TD_REC_DATA2(J).TD6 - L_GL_BAL_ORIG;
               L_RECORD.TD9 := G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
               IF L_PRE_ACCOUNT = '#' THEN
                  REPORT_TR_HTML3(14, L_RECORD, G_TD_REC_DATA2.COUNT);
               ELSE
                  REPORT_TR_HTML3(15, L_RECORD);
               END IF;
               L_PRE_ACCOUNT := G_TD_REC_DATA2(J).TD2;
               IF G_TD_REC_DATA2(J).TD4 <> REC.CURRENCY_CODE THEN
                  L_CURR_SUM_AMOUNT1 := L_CURR_SUM_AMOUNT1 + G_TD_REC_DATA2(J).TD7;
                  L_CURR_SUM_AMOUNT2 := L_CURR_SUM_AMOUNT2 + L_GL_BAL;
                  L_CURR_SUM_AMOUNT3 := L_CURR_SUM_AMOUNT3 + G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
                  L_CURR_COUNT       := L_CURR_COUNT + 1;
               END IF;
            
            END LOOP;
         
            IF L_CURR_COUNT > 1 THEN
               L_RECORD.TD1 := NULL;
               L_RECORD.TD2 := NULL;
               L_RECORD.TD3 := 'ALL';
               L_RECORD.TD4 := NULL;
               L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
               L_RECORD.TD6 := NULL;
               L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
               L_RECORD.TD8 := NULL;
               L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
               REPORT_TR_HTML3(15, L_RECORD);
            END IF;
         ELSE
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('AR'); --'应收';
            L_RECORD.TD2 := G_TXT_CODE('NO_DATA'); --'无数据';
            REPORT_TR_HTML3(17, L_RECORD);
         END IF;
      
         /****************************
         检查资产子模块
         *****************************/
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => '开始资产子模块总帐关帐检查');
         END IF;
      
         OPEN CUR_CHECK_FA_SUB(REC.SET_OF_BOOKS_ID, REC.PERIOD_NAME);
      
         FETCH CUR_CHECK_FA_SUB BULK COLLECT
            INTO G_TD_REC_DATA2;
         CLOSE CUR_CHECK_FA_SUB;
      
         IF G_TD_REC_DATA2.COUNT > 0 THEN
         
            L_PRE_ACCOUNT      := '#';
            L_CURR_COUNT       := 0;
            L_CURR_SUM_AMOUNT1 := 0;
            L_CURR_SUM_AMOUNT2 := 0;
            L_CURR_SUM_AMOUNT3 := 0;
         
            FOR J IN 1 .. G_TD_REC_DATA2.COUNT
            LOOP
               GET_GL_REMAIN(P_INIT_MSG_LIST  => FND_API.G_TRUE,
                             P_COMMIT         => FND_API.G_TRUE,
                             X_RETURN_STATUS  => X_RETURN_STATUS,
                             X_MSG_COUNT      => X_MSG_COUNT,
                             X_MSG_DATA       => X_MSG_DATA,
                             P_SEGMENT3       => G_TD_REC_DATA2(J).TD3,
                             P_CURRENCY_CODE  => REC.CURRENCY_CODE,
                             P_PERIOD_NAME    => REC.PERIOD_NAME,
                             P_SET_OF_BOOK_ID => REC.SET_OF_BOOKS_ID,
                             X_GL_BAL         => L_GL_BAL,
                             X_GL_BAL_ORIG    => L_GL_BAL_ORIG);
               IF X_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
                  RAISE FND_API.G_EXC_ERROR;
               ELSIF X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
                  RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
               END IF;
               IF G_TD_REC_DATA2(J).TD1 <> L_PRE_ACCOUNT AND L_CURR_COUNT > 1 THEN
                  L_RECORD.TD1 := NULL;
                  L_RECORD.TD2 := NULL;
                  L_RECORD.TD3 := 'ALL';
                  L_RECORD.TD4 := NULL;
                  L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
                  L_RECORD.TD6 := NULL;
                  L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
                  L_RECORD.TD8 := NULL;
                  L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
                  REPORT_TR_HTML3(15, L_RECORD);
                  L_CURR_COUNT       := 0;
                  L_CURR_SUM_AMOUNT1 := 0;
                  L_CURR_SUM_AMOUNT2 := 0;
                  L_CURR_SUM_AMOUNT3 := 0;
               END IF;
            
               IF L_PRE_ACCOUNT = G_TD_REC_DATA2(J).TD3 THEN
                  L_RECORD.TD2 := NULL;
               ELSE
                  L_RECORD.TD2 := G_TD_REC_DATA2(J).TD3;
               
               END IF;
               IF L_PRE_ACCOUNT = '#' THEN
                  L_RECORD.TD1 := G_TXT_CODE('FA'); --'资产';
               ELSE
                  L_RECORD.TD1 := NULL;
               END IF;
            
               L_RECORD.TD3 := REC.CURRENCY_CODE;
               L_RECORD.TD4 := G_TD_REC_DATA2(J).TD6;
               L_RECORD.TD5 := G_TD_REC_DATA2(J).TD7;
               L_RECORD.TD6 := L_GL_BAL_ORIG;
               L_RECORD.TD7 := L_GL_BAL;
               L_RECORD.TD8 := G_TD_REC_DATA2(J).TD6 - L_GL_BAL_ORIG;
               L_RECORD.TD9 := G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
               IF L_PRE_ACCOUNT = '#' THEN
                  REPORT_TR_HTML3(14, L_RECORD, G_TD_REC_DATA2.COUNT);
               ELSE
                  REPORT_TR_HTML3(15, L_RECORD);
               END IF;
               L_PRE_ACCOUNT := G_TD_REC_DATA2(J).TD2;
               IF G_TD_REC_DATA2(J).TD4 <> REC.CURRENCY_CODE THEN
                  L_CURR_SUM_AMOUNT1 := L_CURR_SUM_AMOUNT1 + G_TD_REC_DATA2(J).TD7;
                  L_CURR_SUM_AMOUNT2 := L_CURR_SUM_AMOUNT2 + L_GL_BAL;
                  L_CURR_SUM_AMOUNT3 := L_CURR_SUM_AMOUNT3 + G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
                  L_CURR_COUNT       := L_CURR_COUNT + 1;
               END IF;
            
            END LOOP;
         
            IF L_CURR_COUNT > 1 THEN
               L_RECORD.TD1 := NULL;
               L_RECORD.TD2 := NULL;
               L_RECORD.TD3 := 'ALL';
               L_RECORD.TD4 := NULL;
               L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
               L_RECORD.TD6 := NULL;
               L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
               L_RECORD.TD8 := NULL;
               L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
               REPORT_TR_HTML3(15, L_RECORD);
            END IF;
         ELSE
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('FA'); --'资产';
            L_RECORD.TD2 := G_TXT_CODE('NO_DATA'); --'无数据';
            REPORT_TR_HTML3(17, L_RECORD);
         END IF;
         /****************************
         检查库存子模块
         *****************************/
         IF L_DEBUG = 'Y' THEN
            HSS_CONC_UTL.LOG_MSG(P_MSG => '开始库存子模块总帐关帐检查');
         END IF;
         OPEN CUR_CHECK_INV_SUB(REC.SET_OF_BOOKS_ID, REC.PERIOD_NAME, REC.END_DATE);
         FETCH CUR_CHECK_INV_SUB BULK COLLECT
            INTO G_TD_REC_DATA2;
         CLOSE CUR_CHECK_INV_SUB;
      
         IF G_TD_REC_DATA2.COUNT > 0 THEN
            L_PRE_ACCOUNT      := '#';
            L_CURR_COUNT       := 0;
            L_CURR_SUM_AMOUNT1 := 0;
            L_CURR_SUM_AMOUNT2 := 0;
            L_CURR_SUM_AMOUNT3 := 0;
         
            FOR J IN 1 .. G_TD_REC_DATA2.COUNT
            LOOP
               GET_GL_REMAIN(P_INIT_MSG_LIST  => FND_API.G_TRUE,
                             P_COMMIT         => FND_API.G_TRUE,
                             X_RETURN_STATUS  => X_RETURN_STATUS,
                             X_MSG_COUNT      => X_MSG_COUNT,
                             X_MSG_DATA       => X_MSG_DATA,
                             P_SEGMENT3       => G_TD_REC_DATA2(J).TD3,
                             P_CURRENCY_CODE  => REC.CURRENCY_CODE,
                             P_PERIOD_NAME    => REC.PERIOD_NAME,
                             P_SET_OF_BOOK_ID => REC.SET_OF_BOOKS_ID,
                             X_GL_BAL         => L_GL_BAL,
                             X_GL_BAL_ORIG    => L_GL_BAL_ORIG);
               IF X_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
                  RAISE FND_API.G_EXC_ERROR;
               ELSIF X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
                  RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
               END IF;
            
               IF G_TD_REC_DATA2(J).TD1 <> L_PRE_ACCOUNT AND L_CURR_COUNT > 1 THEN
                  L_RECORD.TD1 := NULL;
                  L_RECORD.TD2 := NULL;
                  L_RECORD.TD3 := 'ALL';
                  L_RECORD.TD4 := NULL;
                  L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
                  L_RECORD.TD6 := NULL;
                  L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
                  L_RECORD.TD8 := NULL;
                  L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
                  REPORT_TR_HTML3(15, L_RECORD);
                  L_CURR_COUNT       := 0;
                  L_CURR_SUM_AMOUNT1 := 0;
                  L_CURR_SUM_AMOUNT2 := 0;
                  L_CURR_SUM_AMOUNT3 := 0;
               END IF;
            
               IF L_PRE_ACCOUNT = G_TD_REC_DATA2(J).TD3 THEN
                  L_RECORD.TD2 := NULL;
               ELSE
                  L_RECORD.TD2 := G_TD_REC_DATA2(J).TD3;
               
               END IF;
               IF L_PRE_ACCOUNT = '#' THEN
                  L_RECORD.TD1 := G_TXT_CODE('INV'); --'库存';
               ELSE
                  L_RECORD.TD1 := NULL;
               END IF;
            
               L_RECORD.TD3 := REC.CURRENCY_CODE;
               L_RECORD.TD4 := G_TD_REC_DATA2(J).TD6;
               L_RECORD.TD5 := G_TD_REC_DATA2(J).TD7;
               L_RECORD.TD6 := L_GL_BAL_ORIG;
               L_RECORD.TD7 := L_GL_BAL;
               L_RECORD.TD8 := G_TD_REC_DATA2(J).TD6 - L_GL_BAL_ORIG;
               L_RECORD.TD9 := G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
               IF L_PRE_ACCOUNT = '#' THEN
                  REPORT_TR_HTML3(14, L_RECORD, G_TD_REC_DATA2.COUNT);
               ELSE
                  REPORT_TR_HTML3(15, L_RECORD);
               END IF;
               L_PRE_ACCOUNT := G_TD_REC_DATA2(J).TD2;
               IF G_TD_REC_DATA2(J).TD4 <> G_TD_REC_DATA2(J).TD5 THEN
                  L_CURR_SUM_AMOUNT1 := L_CURR_SUM_AMOUNT1 + G_TD_REC_DATA2(J).TD7;
                  L_CURR_SUM_AMOUNT2 := L_CURR_SUM_AMOUNT2 + L_GL_BAL;
                  L_CURR_SUM_AMOUNT3 := L_CURR_SUM_AMOUNT3 + G_TD_REC_DATA2(J).TD7 - L_GL_BAL;
                  L_CURR_COUNT       := L_CURR_COUNT + 1;
               END IF;
            
            END LOOP;
         
            IF L_CURR_COUNT > 1 THEN
               L_RECORD.TD1 := NULL;
               L_RECORD.TD2 := NULL;
               L_RECORD.TD3 := 'ALL';
               L_RECORD.TD4 := NULL;
               L_RECORD.TD5 := L_CURR_SUM_AMOUNT1;
               L_RECORD.TD6 := NULL;
               L_RECORD.TD7 := L_CURR_SUM_AMOUNT2;
               L_RECORD.TD8 := NULL;
               L_RECORD.TD9 := L_CURR_SUM_AMOUNT3;
               REPORT_TR_HTML3(15, L_RECORD);
            END IF;
         ELSE
            L_RECORD     := NULL;
            L_RECORD.TD1 := G_TXT_CODE('INV'); --'库存';
            L_RECORD.TD2 := G_TXT_CODE('NO_DATA'); --'无数据';
            REPORT_TR_HTML3(17, L_RECORD);
         END IF;
      END LOOP;
      IF L_DEBUG = 'Y' THEN
         HSS_CONC_UTL.LOG_MSG(P_MSG => '完成子模块总帐关帐检查');
      END IF;
      -- end activity, include debug message hint to exit api
      X_RETURN_STATUS := HSS_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              P_COMMIT    => P_COMMIT,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
      WHEN OTHERS THEN
         X_RETURN_STATUS := HSS_API.HANDLE_EXCEPTIONS(P_PKG_NAME       => G_PKG_NAME,
                                                      P_API_NAME       => L_API_NAME,
                                                      P_SAVEPOINT_NAME => L_SAVEPOINT_NAME,
                                                      P_EXC_NAME       => HSS_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT      => X_MSG_COUNT,
                                                      X_MSG_DATA       => X_MSG_DATA);
   END CHECK_GL_SUB;

   /*==================================================
   Procedure Name :
       conc_main
   Description:
       This procedure is concurrent entry, perform:
   
   Argument:
       errbuf          : concurrent return message buffer
       retcode         : concurrent return status code
                           0 success / 1 warning / 2 error
       p_report_id    :
   History:
       1.00  2008-03-18  hand  Creation
       2.00  2015-12-15  ABBY.TAO  MODIFY  根据传入参数输出报表 FOR 奥飞动漫
   ==================================================*/
   PROCEDURE CONC_MAIN(ERRBUF        OUT VARCHAR2,
                       RETCODE       OUT VARCHAR2,
                       P_PERIOD_FROM IN VARCHAR2 DEFAULT 'SEP-08',
                       P_PERIOD_TO   IN VARCHAR2 DEFAULT NULL,
                       P_REPORT_TYPE IN VARCHAR2 DEFAULT 'ALL') IS
      L_RETURN_STATUS    VARCHAR2(30);
      L_MSG_COUNT        NUMBER;
      L_MSG_DATA         VARCHAR2(2000);
      L_REPORT_TYPE_CASE VARCHAR2(10);
   BEGIN
      --------------------------------------------------------
      -- 1.0 >> Concurrent init
      --------------------------------------------------------
      RETCODE            := '0';
      G_REPORT_TYPE      := 'SUM'; --p_report_type;  --abby.tao @2015-12-15
      L_REPORT_TYPE_CASE := P_REPORT_TYPE;
      -- concurrent header log
      HSS_CONC_UTL.LOG_HEADER;
      G_PERIOD_FROM := P_PERIOD_FROM;
      G_PERIOD_TO   := NVL(P_PERIOD_TO, G_PERIOD_FROM);
   
      /*****************************
      初始化检查范围
      ******************************/
      CHECK_INIT(P_INIT_MSG_LIST => FND_API.G_TRUE,
                 P_COMMIT        => FND_API.G_TRUE,
                 X_RETURN_STATUS => L_RETURN_STATUS,
                 X_MSG_COUNT     => L_MSG_COUNT,
                 X_MSG_DATA      => L_MSG_DATA);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      /*****************************
      输出报表头
      ******************************/
      REPORT_HEADER_HTML(P_INIT_MSG_LIST => FND_API.G_TRUE,
                         P_COMMIT        => FND_API.G_TRUE,
                         X_RETURN_STATUS => L_RETURN_STATUS,
                         X_MSG_COUNT     => L_MSG_COUNT,
                         X_MSG_DATA      => L_MSG_DATA);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
   
      IF L_REPORT_TYPE_CASE = 'AP' THEN
         BEGIN
            /*****************************
            Ap
            ******************************/
            CHECK_AP(P_INIT_MSG_LIST => FND_API.G_TRUE,
                     P_COMMIT        => FND_API.G_TRUE,
                     X_RETURN_STATUS => L_RETURN_STATUS,
                     X_MSG_COUNT     => L_MSG_COUNT,
                     X_MSG_DATA      => L_MSG_DATA);
            IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
               RAISE FND_API.G_EXC_ERROR;
            ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
               RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
            END IF;
         END;
      ELSIF L_REPORT_TYPE_CASE = 'AR' THEN
         /*****************************
         Ar
         ******************************/
         CHECK_AR(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      ELSIF L_REPORT_TYPE_CASE = 'FA' THEN
         /*****************************
         Fa
         ******************************/
         CHECK_FA(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      ELSIF L_REPORT_TYPE_CASE = 'GL' THEN
         /*****************************
         GL
         ******************************/
         CHECK_GL(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Period
         ******************************/
         CHECK_PERIOD(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Account Remain
         *****************************/
         CHECK_ACCOUNT_REMAIN(P_INIT_MSG_LIST => FND_API.G_TRUE,
                              P_COMMIT        => FND_API.G_TRUE,
                              X_RETURN_STATUS => L_RETURN_STATUS,
                              X_MSG_COUNT     => L_MSG_COUNT,
                              X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         /*****************************
         CHECK_ACCOUNT_NO_RESP
         ******************************/
         CHECK_ACCOUNT_NO_RESP(P_INIT_MSG_LIST => FND_API.G_TRUE,
                               P_COMMIT        => FND_API.G_TRUE,
                               X_RETURN_STATUS => L_RETURN_STATUS,
                               X_MSG_COUNT     => L_MSG_COUNT,
                               X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Gl Sub
         ******************************/
         /*     check_gl_sub(p_init_msg_list => fnd_api.g_true,
                      p_commit        => fnd_api.g_true,
                      x_return_status => l_return_status,
                      x_msg_count     => l_msg_count,
                      x_msg_data      => l_msg_data);
         IF l_return_status = fnd_api.g_ret_sts_error THEN
           RAISE fnd_api.g_exc_error;
         ELSIF l_return_status = fnd_api.g_ret_sts_unexp_error THEN
           RAISE fnd_api.g_exc_unexpected_error;
         END IF;*/
      ELSIF L_REPORT_TYPE_CASE = 'PO' THEN
         /*****************************
         PO
         ******************************/
         CHECK_PO_RCV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      ELSIF L_REPORT_TYPE_CASE = 'INV' THEN
         /*****************************
         INV
         ******************************/
         CHECK_INV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                   P_COMMIT        => FND_API.G_TRUE,
                   X_RETURN_STATUS => L_RETURN_STATUS,
                   X_MSG_COUNT     => L_MSG_COUNT,
                   X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         --add by huangyixian 20160111 start --检查在途发运
         /*****************************
         检查在途发运
         ******************************/
         CHECK_INT_AWAITING_RECEIPT(P_INIT_MSG_LIST => FND_API.G_TRUE,
                                    P_COMMIT        => FND_API.G_TRUE,
                                    X_RETURN_STATUS => L_RETURN_STATUS,
                                    X_MSG_COUNT     => L_MSG_COUNT,
                                    X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         检查期末子库存数量
         ******************************/
         CHECK_INV_QUANTITY(P_INIT_MSG_LIST => FND_API.G_TRUE,
                            P_COMMIT        => FND_API.G_TRUE,
                            X_RETURN_STATUS => L_RETURN_STATUS,
                            X_MSG_COUNT     => L_MSG_COUNT,
                            X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         --add by huangyixian 20160111 end
      
      ELSIF L_REPORT_TYPE_CASE = 'FIN' THEN
         /*****************************
         GL
         ******************************/
         CHECK_GL(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Ap
         ******************************/
         CHECK_AP(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Ar
         ******************************/
         CHECK_AR(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Fa
         ******************************/
         CHECK_FA(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Period
         ******************************/
         CHECK_PERIOD(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Account Remain
         *****************************/
         CHECK_ACCOUNT_REMAIN(P_INIT_MSG_LIST => FND_API.G_TRUE,
                              P_COMMIT        => FND_API.G_TRUE,
                              X_RETURN_STATUS => L_RETURN_STATUS,
                              X_MSG_COUNT     => L_MSG_COUNT,
                              X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Gl Sub
         ******************************/
         /*    check_gl_sub(p_init_msg_list => fnd_api.g_true,
                      p_commit        => fnd_api.g_true,
                      x_return_status => l_return_status,
                      x_msg_count     => l_msg_count,
                      x_msg_data      => l_msg_data);
         IF l_return_status = fnd_api.g_ret_sts_error THEN
           RAISE fnd_api.g_exc_error;
         ELSIF l_return_status = fnd_api.g_ret_sts_unexp_error THEN
           RAISE fnd_api.g_exc_unexpected_error;
         END IF;*/
      ELSIF L_REPORT_TYPE_CASE = 'CST' THEN
         --PO INV
         /*****************************
         INV
         ******************************/
         CHECK_INV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                   P_COMMIT        => FND_API.G_TRUE,
                   X_RETURN_STATUS => L_RETURN_STATUS,
                   X_MSG_COUNT     => L_MSG_COUNT,
                   X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         --add by huangyixian 20160111 start --检查在途发运
         /*****************************
         检查在途发运
         ******************************/
         CHECK_INT_AWAITING_RECEIPT(P_INIT_MSG_LIST => FND_API.G_TRUE,
                                    P_COMMIT        => FND_API.G_TRUE,
                                    X_RETURN_STATUS => L_RETURN_STATUS,
                                    X_MSG_COUNT     => L_MSG_COUNT,
                                    X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         检查期末子库存数量
         ******************************/
         CHECK_INV_QUANTITY(P_INIT_MSG_LIST => FND_API.G_TRUE,
                            P_COMMIT        => FND_API.G_TRUE,
                            X_RETURN_STATUS => L_RETURN_STATUS,
                            X_MSG_COUNT     => L_MSG_COUNT,
                            X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         --add by huangyixian 20160111 end
      
         /*****************************
         PO
         ******************************/
         CHECK_PO_RCV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
      ELSIF L_REPORT_TYPE_CASE = 'ALL' THEN
         /*****************************
         GL
         ******************************/
         CHECK_GL(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Ap
         ******************************/
         CHECK_AP(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         /*****************************
         Ar
         ******************************/
         CHECK_AR(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         /*****************************
         Fa
         ******************************/
         CHECK_FA(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         /*****************************
         INV
         ******************************/
         CHECK_INV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                   P_COMMIT        => FND_API.G_TRUE,
                   X_RETURN_STATUS => L_RETURN_STATUS,
                   X_MSG_COUNT     => L_MSG_COUNT,
                   X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         --add by huangyixian 20160111 start --检查在途发运
         /*****************************
         检查在途发运
         ******************************/
         CHECK_INT_AWAITING_RECEIPT(P_INIT_MSG_LIST => FND_API.G_TRUE,
                                    P_COMMIT        => FND_API.G_TRUE,
                                    X_RETURN_STATUS => L_RETURN_STATUS,
                                    X_MSG_COUNT     => L_MSG_COUNT,
                                    X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         检查期末子库存数量
         ******************************/
         CHECK_INV_QUANTITY(P_INIT_MSG_LIST => FND_API.G_TRUE,
                            P_COMMIT        => FND_API.G_TRUE,
                            X_RETURN_STATUS => L_RETURN_STATUS,
                            X_MSG_COUNT     => L_MSG_COUNT,
                            X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         --add by huangyixian 20160111 end
      
         /*****************************
         PO
         ******************************/
         CHECK_PO_RCV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Period
         ******************************/
         CHECK_PERIOD(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Account Remain
         *****************************/
         CHECK_ACCOUNT_REMAIN(P_INIT_MSG_LIST => FND_API.G_TRUE,
                              P_COMMIT        => FND_API.G_TRUE,
                              X_RETURN_STATUS => L_RETURN_STATUS,
                              X_MSG_COUNT     => L_MSG_COUNT,
                              X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Gl Sub
         ******************************/
         /*  check_gl_sub(p_init_msg_list => fnd_api.g_true,
                      p_commit        => fnd_api.g_true,
                      x_return_status => l_return_status,
                      x_msg_count     => l_msg_count,
                      x_msg_data      => l_msg_data);
         IF l_return_status = fnd_api.g_ret_sts_error THEN
           RAISE fnd_api.g_exc_error;
         ELSIF l_return_status = fnd_api.g_ret_sts_unexp_error THEN
           RAISE fnd_api.g_exc_unexpected_error;
         END IF;*/
      ELSE
         HSS_CONC_UTL.LOG_MSG(P_MSG => '请输入有效参数！');
      END IF;
   
      --------------------------------------------------------------------------------------
   
      /*****************************
      输出报表尾
      ******************************/
      REPORT_END_HTML(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
   
      -- concurrent footer log
      HSS_CONC_UTL.LOG_FOOTER;
   
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         HSS_CONC_UTL.LOG_MESSAGE_LIST;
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
         HSS_CONC_UTL.LOG_MESSAGE_LIST;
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
                                 P_PROCEDURE_NAME => 'Conc_Main',
                                 P_ERROR_TEXT     => SUBSTRB(SQLERRM, 1, 240));
         HSS_CONC_UTL.LOG_MESSAGE_LIST;
         RETCODE := '2';
         ERRBUF  := SQLERRM;
   END CONC_MAIN;

   /*==================================================
   Procedure Name :
       conc_main
   Description:
       This procedure is concurrent entry, perform:
   
   Argument:
       errbuf          : concurrent return message buffer
       retcode         : concurrent return status code
                           0 success / 1 warning / 2 error
       p_report_id    :
   History:
       1.00  2008-03-18  hand  Creation
   ==================================================*/
   PROCEDURE CONC_MAIN_OLD(ERRBUF        OUT VARCHAR2,
                           RETCODE       OUT VARCHAR2,
                           P_PERIOD_FROM IN VARCHAR2 DEFAULT 'SEP-08',
                           P_PERIOD_TO   IN VARCHAR2 DEFAULT NULL,
                           P_REPORT_TYPE IN VARCHAR2 DEFAULT 'SUM') IS
      L_RETURN_STATUS    VARCHAR2(30);
      L_MSG_COUNT        NUMBER;
      L_MSG_DATA         VARCHAR2(2000);
      L_REPORT_TYPE_CASE VARCHAR2(10);
   BEGIN
      --------------------------------------------------------
      -- 1.0 >> Concurrent init
      --------------------------------------------------------
      RETCODE       := '0';
      G_REPORT_TYPE := P_REPORT_TYPE;
   
      -- concurrent header log
      HSS_CONC_UTL.LOG_HEADER;
      G_PERIOD_FROM := P_PERIOD_FROM;
      G_PERIOD_TO   := NVL(P_PERIOD_TO, G_PERIOD_FROM);
   
      /*****************************
      初始化检查范围
      ******************************/
      CHECK_INIT(P_INIT_MSG_LIST => FND_API.G_TRUE,
                 P_COMMIT        => FND_API.G_TRUE,
                 X_RETURN_STATUS => L_RETURN_STATUS,
                 X_MSG_COUNT     => L_MSG_COUNT,
                 X_MSG_DATA      => L_MSG_DATA);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      /*****************************
      输出报表头
      ******************************/
      REPORT_HEADER_HTML(P_INIT_MSG_LIST => FND_API.G_TRUE,
                         P_COMMIT        => FND_API.G_TRUE,
                         X_RETURN_STATUS => L_RETURN_STATUS,
                         X_MSG_COUNT     => L_MSG_COUNT,
                         X_MSG_DATA      => L_MSG_DATA);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
   
      IF G_REPORT_TYPE IN ('POINV', 'SUM') THEN
         /*****************************
         INV
         ******************************/
         CHECK_INV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                   P_COMMIT        => FND_API.G_TRUE,
                   X_RETURN_STATUS => L_RETURN_STATUS,
                   X_MSG_COUNT     => L_MSG_COUNT,
                   X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      
         /*****************************
         PO
         ******************************/
         CHECK_PO_RCV(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      END IF;
      IF G_REPORT_TYPE IN ('FINHR', 'SUM') THEN
         /*****************************
         Ap
         ******************************/
         CHECK_AP(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Ar
         ******************************/
         CHECK_AR(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Fa
         ******************************/
         CHECK_FA(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         HR
         ******************************/
         /*    check_hr(p_init_msg_list => fnd_api.g_true,
                  p_commit        => fnd_api.g_true,
                  x_return_status => l_return_status,
                  x_msg_count     => l_msg_count,
                  x_msg_data      => l_msg_data);
         IF l_return_status = fnd_api.g_ret_sts_error THEN
           RAISE fnd_api.g_exc_error;
         ELSIF l_return_status = fnd_api.g_ret_sts_unexp_error THEN
           RAISE fnd_api.g_exc_unexpected_error;
         END IF;*/
         /*****************************
         GL
         ******************************/
         CHECK_GL(P_INIT_MSG_LIST => FND_API.G_TRUE,
                  P_COMMIT        => FND_API.G_TRUE,
                  X_RETURN_STATUS => L_RETURN_STATUS,
                  X_MSG_COUNT     => L_MSG_COUNT,
                  X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         PA
         ******************************/
         /* check_pa(p_init_msg_list => fnd_api.g_true,
                  p_commit        => fnd_api.g_true,
                  x_return_status => l_return_status,
                  x_msg_count     => l_msg_count,
                  x_msg_data      => l_msg_data);
         IF l_return_status = fnd_api.g_ret_sts_error THEN
           RAISE fnd_api.g_exc_error;
         ELSIF l_return_status = fnd_api.g_ret_sts_unexp_error THEN
           RAISE fnd_api.g_exc_unexpected_error;
         END IF;*/
      
      END IF;
      IF G_REPORT_TYPE IN ('SUM') THEN
      
         /*****************************
         Period
         ******************************/
         CHECK_PERIOD(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Account Remain
         *****************************/
         CHECK_ACCOUNT_REMAIN(P_INIT_MSG_LIST => FND_API.G_TRUE,
                              P_COMMIT        => FND_API.G_TRUE,
                              X_RETURN_STATUS => L_RETURN_STATUS,
                              X_MSG_COUNT     => L_MSG_COUNT,
                              X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
         /*****************************
         Gl Sub
         ******************************/
         CHECK_GL_SUB(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
         IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
            RAISE FND_API.G_EXC_ERROR;
         ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      END IF;
   
      /*****************************
      输出报表尾
      ******************************/
      REPORT_END_HTML(P_INIT_MSG_LIST => FND_API.G_TRUE,
                      P_COMMIT        => FND_API.G_TRUE,
                      X_RETURN_STATUS => L_RETURN_STATUS,
                      X_MSG_COUNT     => L_MSG_COUNT,
                      X_MSG_DATA      => L_MSG_DATA);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
   
      -- concurrent footer log
      HSS_CONC_UTL.LOG_FOOTER;
   
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         HSS_CONC_UTL.LOG_MESSAGE_LIST;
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
         HSS_CONC_UTL.LOG_MESSAGE_LIST;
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
                                 P_PROCEDURE_NAME => 'Conc_Main',
                                 P_ERROR_TEXT     => SUBSTRB(SQLERRM, 1, 240));
         HSS_CONC_UTL.LOG_MESSAGE_LIST;
         RETCODE := '2';
         ERRBUF  := SQLERRM;
   END CONC_MAIN_OLD;

END HSS_MONTH_END_CHK_PKG;
/
