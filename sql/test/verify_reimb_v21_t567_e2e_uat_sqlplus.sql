-- ============================================================================
-- 功能：HEC 应付发票负数 PO 匹配 V2.1 第二批回测（T5 / T6 / T7 / T3）
--       补齐第一批（verify_reimb_v21_four_e2e_uat_sqlplus.sql）未覆盖的场景：
--         T5 分票：先正票开票 → 再负票用历史 BILLED 冲减（同时覆盖 T4）
--         T6 AMOUNT 匹配基负匹配 → 1046（UAT/PROD 无 AMOUNT 基数据，只做静态断言）
--         T7 预检过、正行实处理被截断致负向冲不满 → 1047，且无 AP、无残留接口行/预占
--         T3 仅负行、无历史 BILLED → 1045
-- 作者：echizen_hua
-- 日期：2026-07-25
-- 环境：UAT（DB=UAT / SERVICE=ebs_UAT / USER=APPS），禁止在 PROD 执行
-- 样本：OU 152（公司编码 100）/ 供应商 319621 · 地点 16821 / 币种 CNY / 接收日 2026-05-19
--       T5+T7  PO=RE20260519080421 ITEM=583824    RT=25864110 QTY=936  BILLED=0 单价 39.271859
--       T3     PO=RE20260519080449 ITEM=466009-3  RT=25864144 QTY=3363 BILLED=0 单价 7.397523
-- ============================================================================
-- 注意：SIZE 用具体值而非 UNLIMITED，兼容旧版 SQL*Plus 客户端（DevSuiteHome 自带版本
--       不识别 SET SERVEROUTPUT ON SIZE UNLIMITED，会静默丢失全部 DBMS_OUTPUT 断言输出）
SET SERVEROUTPUT ON SIZE 1000000
SET TIMING ON
SET LINESIZE 240
SET PAGESIZE 200
SET FEEDBACK OFF
SET VERIFY OFF
WHENEVER OSERROR EXIT FAILURE
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT V2.1 second batch e2e T5 / T6 / T7 / T3
PROMPT ============================================================

-- 1. 环境确认：必须是 UAT，避免误连 PROD 造单
SELECT SYS_CONTEXT('USERENV','DB_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','SERVICE_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','CURRENT_USER') AS ENV_INFO
  FROM DUAL;

COLUMN OBJECT_TYPE FORMAT A15
COLUMN STATUS FORMAT A10
SELECT OBJECT_TYPE, STATUS, TO_CHAR(LAST_DDL_TIME,'YYYY-MM-DD HH24:MI:SS') LAST_DDL
  FROM USER_OBJECTS
 WHERE OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
 ORDER BY 1;

DECLARE
   -- 2. 公共常量：OU / 供应商 / 币种 / 会计科目段，与第一批脚本口径一致
   C_COMPANY        CONSTANT NUMBER := 100;   -- SHORT_CODE → OU 152
   C_VENDOR_ID      CONSTANT NUMBER := 319621;
   C_VENDOR_SITE_ID CONSTANT NUMBER := 16821;
   C_VENDOR_NUM     CONSTANT VARCHAR2(30) := '104130';
   C_VENDOR_NAME    CONSTANT VARCHAR2(240) := '广东奥飞实业有限公司(制造)';
   C_VENDOR_SITE    CONSTANT VARCHAR2(30) := '国内营销';
   C_CURRENCY       CONSTANT VARCHAR2(10) := 'CNY';
   C_GROUP_ID       CONSTANT VARCHAR2(50) := '10004020';
   C_SEG1           CONSTANT VARCHAR2(25) := '100';
   C_SEG2           CONSTANT VARCHAR2(25) := '0';
   C_SEG3           CONSTANT VARCHAR2(25) := '22210101';
   C_RCV_START      CONSTANT DATE := DATE '2026-05-19';
   C_RCV_END        CONSTANT DATE := DATE '2026-05-19';

   -- 2.1 T5 / T7 样本：单 RT、无历史已开票、无 CUX 预占。
   --     T5-pos 会真实占用 200，反复执行会耗尽额度，届时脚本 SKIP 并提示换样本。
   --     2026-07-25 原样本 RE20260519080421/583824(RT 25864110) 已被多轮占满，改用下列样本。
   C_PO_A           CONSTANT VARCHAR2(30) := 'RE20260519080487';
   C_ITEM_A         CONSTANT VARCHAR2(40) := '466059-12';
   C_RT_A           CONSTANT NUMBER := 25868525;
   C_PRICE_A        CONSTANT NUMBER := 57.276318;

   -- 2.2 T3 样本：仅负行场景，避免与 T5/T7 抢同一 RT 可用量
   C_PO_B           CONSTANT VARCHAR2(30) := 'RE20260519080449';
   C_ITEM_B         CONSTANT VARCHAR2(40) := '466009-3';
   C_RT_B           CONSTANT NUMBER := 25864144;
   C_PRICE_B        CONSTANT NUMBER := 7.397523;

   L_TS             VARCHAR2(20) := TO_CHAR(SYSDATE, 'MMDDHH24MISS');
   L_PASS           NUMBER := 0;
   L_FAIL           NUMBER := 0;
   L_SKIP           NUMBER := 0;

   L_SRC_CNT        NUMBER;
   L_HEAD_ID        NUMBER;
   L_RETCODE        VARCHAR2(50);
   L_ERRBUF         VARCHAR2(4000);
   L_INT_STATUS     VARCHAR2(50);
   L_INT_CODE       VARCHAR2(50);
   L_INT_MES        VARCHAR2(1000);
   L_L1_STATUS      VARCHAR2(50);
   L_L1_MSG         VARCHAR2(1000);
   L_L2_STATUS      VARCHAR2(50);
   L_L2_MSG         VARCHAR2(1000);
   L_AP_CNT         NUMBER;
   L_AP_ID          NUMBER;
   L_AP_TYPE        VARCHAR2(25);
   L_AP_QTY         NUMBER;
   L_NUM            VARCHAR2(50);
   L_NUM_POS        VARCHAR2(50);
   L_NUM_NEG        VARCHAR2(50);

   -- 前置探测：样本 RT 的真实 ERP 数量与 CUX 预占，脚本内断言用
   L_RT_QTY         NUMBER;
   L_RT_BILLED      NUMBER;
   L_CUX_OCC_POS    NUMBER;
   L_CUX_OCC_NEG    NUMBER;
   L_AMOUNT_BASIS_CNT NUMBER;

   -- T7 残留检查
   L_IFACE_LINE_CNT NUMBER;
   L_NEW_RESERVE_CNT NUMBER;

   -- 样本额度是否足够跑 T5（两票会真实占用可开票量）
   L_T5_RUNNABLE    BOOLEAN;

   PROCEDURE LOG(P_MSG VARCHAR2) IS
   BEGIN
      DBMS_OUTPUT.PUT_LINE(P_MSG);
   END;

   PROCEDURE ASSERT_TRUE(P_COND BOOLEAN, P_MSG VARCHAR2) IS
   BEGIN
      IF P_COND THEN
         L_PASS := L_PASS + 1;
         LOG('[PASS] ' || P_MSG);
      ELSE
         L_FAIL := L_FAIL + 1;
         LOG('[FAIL] ' || P_MSG);
      END IF;
   END;

   PROCEDURE ASSERT_SKIP(P_MSG VARCHAR2) IS
   BEGIN
      L_SKIP := L_SKIP + 1;
      LOG('[SKIP] ' || P_MSG);
   END;

   /*===============================================================
     Program Name:   PROBE_RT
     Author      :   echizen_hua
     Created     :   2026-07-25
     Purpose     :   探测样本接收事务的 ERP 数量与 CUX 同向预占，供断言基线
     Parameters  :
                  in     P_RT_ID     -- 接收事务 ID
                  out    X_QTY       -- 接收数量
                  out    X_BILLED    -- ERP 已开票数量
                  out    X_OCC_POS   -- CUX 正向预占（NEW+COMPLETED）
                  out    X_OCC_NEG   -- CUX 负向预占绝对值（NEW+COMPLETED）
     Return      :   无
     Description :   与 RESERVE_PO_RCV_MATCH_QTY 的占用统计同向口径（只按状态过滤，
                     不做 AP 关联有效性判断），用于脚本内粗粒度基线校验。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-25   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE PROBE_RT(P_RT_ID   IN  NUMBER,
                      X_QTY     OUT NUMBER,
                      X_BILLED  OUT NUMBER,
                      X_OCC_POS OUT NUMBER,
                      X_OCC_NEG OUT NUMBER) IS
   BEGIN
      SELECT RT.QUANTITY, NVL(RT.QUANTITY_BILLED, 0)
        INTO X_QTY, X_BILLED
        FROM RCV_TRANSACTIONS RT
       WHERE RT.TRANSACTION_ID = P_RT_ID;

      SELECT NVL(SUM(CASE WHEN NVL(Q.RESERVED_QTY, 0) > 0 THEN Q.RESERVED_QTY ELSE 0 END), 0),
             NVL(SUM(CASE WHEN NVL(Q.RESERVED_QTY, 0) < 0 THEN ABS(Q.RESERVED_QTY) ELSE 0 END), 0)
        INTO X_OCC_POS, X_OCC_NEG
        FROM CUX_HEC_PO_RCV_MATCH_QTY Q
       WHERE Q.RCV_TRANSACTION_ID = P_RT_ID
         AND Q.MATCHING_BASIS = 'QUANTITY'
         AND Q.STATUS IN ('NEW', 'COMPLETED');
   END PROBE_RT;

   /*===============================================================
     Program Name:   SEED_AND_RUN
     Author      :   echizen_hua
     Created     :   2026-07-25
     Purpose     :   造 HEC 应付发票中间表数据并调用正式处理过程，回采处理结果
     Parameters  :
                  in     P_CASE_ID / P_INVOICE_NUM  -- 用例标识与发票号
                  in     P_PO / P_ITEM              -- PO 号与物料编码
                  in     P_LINE1_MATCH / _AMT       -- 行 1 匹配数量与金额（NULL 匹配数量=全量）
                  in     P_LINE2_MATCH / _AMT       -- 行 2 匹配数量与金额（NULL 表示不建行 2）
                  in     P_RCV_START / P_RCV_END    -- 头上接收日期范围
                  out    X_*                        -- 头行状态、错误码、AP 发票与数量汇总
     Return      :   无
     Description :   与第一批脚本同一造单口径（H + L + 付款计划），
                     行金额按 MATCH × 单价给，尽量让头金额与匹配结果一致，
                     避免头行差异导致的 AP 暂挂干扰负匹配断言。
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-07-25   echizen_hua       Creation
   ===============================================================*/
   PROCEDURE SEED_AND_RUN(
      P_CASE_ID      IN VARCHAR2,
      P_INVOICE_NUM  IN VARCHAR2,
      P_PO           IN VARCHAR2,
      P_ITEM         IN VARCHAR2,
      P_LINE1_MATCH  IN NUMBER,
      P_LINE1_AMT    IN NUMBER,
      P_LINE2_MATCH  IN NUMBER,
      P_LINE2_AMT    IN NUMBER,
      P_RCV_START    IN DATE DEFAULT C_RCV_START,
      P_RCV_END      IN DATE DEFAULT C_RCV_END,
      X_HEAD_ID      OUT NUMBER,
      X_RETCODE      OUT VARCHAR2,
      X_ERRBUF       OUT VARCHAR2,
      X_INT_STATUS   OUT VARCHAR2,
      X_INT_CODE     OUT VARCHAR2,
      X_INT_MES      OUT VARCHAR2,
      X_L1_STATUS    OUT VARCHAR2,
      X_L1_MSG       OUT VARCHAR2,
      X_L2_STATUS    OUT VARCHAR2,
      X_L2_MSG       OUT VARCHAR2,
      X_AP_CNT       OUT NUMBER,
      X_AP_ID        OUT NUMBER,
      X_AP_TYPE      OUT VARCHAR2,
      X_AP_QTY_SUM   OUT NUMBER
   ) IS
      L_LINE1_ID NUMBER;
      L_LINE2_ID NUMBER;
      L_PS_ID    NUMBER;
      L_HEAD_AMT NUMBER;
   BEGIN
      -- 1. 初始化 OUT 并取主键
      X_L1_STATUS := NULL; X_L1_MSG := NULL;
      X_L2_STATUS := NULL; X_L2_MSG := NULL;
      X_AP_CNT := 0; X_AP_ID := NULL; X_AP_TYPE := NULL; X_AP_QTY_SUM := NULL;

      SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL INTO X_HEAD_ID FROM DUAL;
      SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE1_ID FROM DUAL;
      IF P_LINE2_MATCH IS NOT NULL OR P_LINE2_AMT IS NOT NULL THEN
         SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL INTO L_LINE2_ID FROM DUAL;
      END IF;
      SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL INTO L_PS_ID FROM DUAL;

      L_HEAD_AMT := NVL(P_LINE1_AMT, 0) + NVL(P_LINE2_AMT, 0);

      -- 2. 写发票头：SOURCE=N_HEC，INT_STATUS=NEW，带接收日期范围走 PO 匹配路径
      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
         (INVOICE_INTERFACE_ID, INVOICE_NUM, INVOICE_TYPE_LOOKUP_CODE, BATCH_NAME,
          ORG_ID, INVOICE_DATE, GL_DATE,
          VENDOR_ID, VENDOR_NUM, VENDOR_NAME, VENDOR_SITE_ID, VENDOR_SITE_CODE,
          ENTERED_AMOUNT, ENTERED_CURRENCY_CODE, DESCRIPTION,
          LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN,
          CREATION_DATE, CREATED_BY, GROUP_ID, EMS_INVOICE_ID, EMS_INVOICE_NUM,
          INT_STATUS, SOURCE, SOURCE_ID, OBJECT_VERSION_NUMBER,
          RECEIVE_START_DATE, RECEIVE_END_DATE, ATTRIBUTE1, PROXY_USER)
      VALUES
         (X_HEAD_ID, P_INVOICE_NUM, 'STANDARD', NULL,
          C_COMPANY, TRUNC(SYSDATE), TRUNC(SYSDATE),
          C_VENDOR_ID, C_VENDOR_NUM, C_VENDOR_NAME, C_VENDOR_SITE_ID, C_VENDOR_SITE,
          L_HEAD_AMT, C_CURRENCY, 'V2.1 b2 ' || P_CASE_ID || ' ' || P_INVOICE_NUM,
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1),
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), C_GROUP_ID, X_HEAD_ID, P_INVOICE_NUM,
          'NEW', 'N_HEC', TO_CHAR(X_HEAD_ID), 1,
          P_RCV_START, P_RCV_END, '对公支付单', 'N_HEC');

      -- 3. 写发票行 1（正向或纯负向，取决于 P_LINE1_MATCH 符号）
      INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
         (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
          LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
          SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
          SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
      VALUES
         (X_HEAD_ID, L_LINE1_ID, 1, P_CASE_ID || ' L1', P_LINE1_AMT,
          SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
          C_SEG1, C_SEG2, C_SEG3, '0', '0', '0', '0',
          P_INVOICE_NUM || '-1', P_PO, P_ITEM, P_LINE1_MATCH, 'NEW');

      -- 4. 可选写发票行 2（同 PO+ITEM，用于同票正负合并场景）
      IF L_LINE2_ID IS NOT NULL THEN
         INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
            (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
             LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
             SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
             SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
         VALUES
            (X_HEAD_ID, L_LINE2_ID, 2, P_CASE_ID || ' L2', P_LINE2_AMT,
             SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
             C_SEG1, C_SEG2, C_SEG3, '0', '0', '0', '0',
             P_INVOICE_NUM || '-2', P_PO, P_ITEM, P_LINE2_MATCH, 'NEW');
      END IF;

      -- 5. 付款计划：处理过程后置创建付款计划需要匹配上单号
      INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
         (INTERFACE_ID, EXPENSE_DOC_NUM, DESCRIPTION, CURRENCY_CODE, DUE_DATE,
          GROSS_AMOUNT, PAYMENT_AMOUNT, FROZEN_FLAG, UPDATE_FLAG, INT_STATUS,
          PAYMENT_PRIORITY, CREATION_DATE, LAST_UPDATE_DATE,
          VENDOR_ID, ORG_ID, VENDOR_SITE_ID, SOURCE_ID, OBJECT_VERSION_NUMBER, SOURCE_CODE)
      VALUES
         (L_PS_ID, P_INVOICE_NUM, 'V2.1 b2 PS ' || P_CASE_ID, C_CURRENCY, TRUNC(SYSDATE),
          L_HEAD_AMT, L_HEAD_AMT, 'N', 'N', 'NEW',
          99, SYSDATE, SYSDATE,
          C_VENDOR_ID, C_COMPANY, C_VENDOR_SITE_ID, TO_CHAR(L_PS_ID), 1, 'N_HEC');

      COMMIT;

      -- 6. 调用正式处理过程（按发票号收敛，避免影响其它待处理单据）
      APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE(
         ERRBUF         => X_ERRBUF,
         RETCODE        => X_RETCODE,
         P_COMPANY_CODE => TO_CHAR(C_COMPANY),
         P_BATCH_NAME   => NULL,
         P_GROUP_ID     => C_GROUP_ID,
         P_INVOICE_NUM  => P_INVOICE_NUM);

      -- 7. 回采头状态与错误码
      SELECT H.INT_STATUS, H.INT_CODE, SUBSTRB(H.INT_MES, 1, 1000)
        INTO X_INT_STATUS, X_INT_CODE, X_INT_MES
        FROM CUX_REIMB_INVOICE_H H
       WHERE H.INVOICE_INTERFACE_ID = X_HEAD_ID;

      SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 500)
        INTO X_L1_STATUS, X_L1_MSG
        FROM CUX_REIMB_INVOICE_L L
       WHERE L.INVOICE_LINE_ID = L_LINE1_ID;

      IF L_LINE2_ID IS NOT NULL THEN
         SELECT L.PROCESS_STATUS, SUBSTRB(L.PROCESS_MSG, 1, 500)
           INTO X_L2_STATUS, X_L2_MSG
           FROM CUX_REIMB_INVOICE_L L
          WHERE L.INVOICE_LINE_ID = L_LINE2_ID;
      END IF;

      -- 8. 回采 AP 发票：兼容改号（原号-N）
      SELECT COUNT(*), MAX(AIA.INVOICE_ID), MAX(AIA.INVOICE_TYPE_LOOKUP_CODE)
        INTO X_AP_CNT, X_AP_ID, X_AP_TYPE
        FROM AP_INVOICES_ALL AIA
       WHERE AIA.INVOICE_NUM = P_INVOICE_NUM
          OR AIA.INVOICE_NUM LIKE P_INVOICE_NUM || '-%';

      IF X_AP_ID IS NOT NULL THEN
         SELECT NVL(SUM(NVL(AIL.QUANTITY_INVOICED, 0)), 0)
           INTO X_AP_QTY_SUM
           FROM AP_INVOICE_LINES_ALL AIL
          WHERE AIL.INVOICE_ID = X_AP_ID
            AND NVL(AIL.CANCELLED_FLAG, 'N') = 'N'
            AND AIL.LINE_TYPE_LOOKUP_CODE = 'ITEM'
            AND AIL.RCV_TRANSACTION_ID IS NOT NULL;
      END IF;

      LOG('--- ' || P_CASE_ID || ' num=' || P_INVOICE_NUM ||
          ' HEAD=' || X_HEAD_ID ||
          ' RET=' || NVL(X_RETCODE, 'NULL') ||
          ' INT=' || NVL(X_INT_STATUS, 'NULL') ||
          '/' || NVL(X_INT_CODE, 'NULL') ||
          ' AP_CNT=' || X_AP_CNT ||
          ' AP_ID=' || NVL(TO_CHAR(X_AP_ID), 'NULL') ||
          ' AP_TYPE=' || NVL(X_AP_TYPE, 'NULL') ||
          ' AP_QTY=' || NVL(TO_CHAR(X_AP_QTY_SUM), 'NULL'));
      LOG('    INT_MES=' || SUBSTRB(NVL(X_INT_MES, 'NULL'), 1, 300));
      LOG('    L1=' || NVL(X_L1_STATUS, 'NULL') || ' ' || SUBSTRB(NVL(X_L1_MSG, ''), 1, 200));
      IF L_LINE2_ID IS NOT NULL THEN
         LOG('    L2=' || NVL(X_L2_STATUS, 'NULL') || ' ' || SUBSTRB(NVL(X_L2_MSG, ''), 1, 200));
      END IF;
   END SEED_AND_RUN;

BEGIN
   LOG('TS=' || L_TS);

   -- ------------------------------------------------------------------
   -- 9. 前置探测：确认样本 RT 状态与脚本假设一致，否则后续断言无意义
   -- ------------------------------------------------------------------
   -- 9.1 T5 需要样本 A 上仍有 >= 300 的净可预占量（T5-pos 占 200，留余量给 T7）。
   --     额度被历轮测试耗尽时降级 SKIP，不报 FAIL，避免掩盖真实回归；
   --     此时换一组未被占用的 PO+ITEM（见文件头样本说明）即可继续回归。
   PROBE_RT(C_RT_A, L_RT_QTY, L_RT_BILLED, L_CUX_OCC_POS, L_CUX_OCC_NEG);
   LOG('PROBE RT_A=' || C_RT_A || ' QTY=' || L_RT_QTY || ' ERP_BILLED=' || L_RT_BILLED ||
       ' CUX_OCC_POS=' || L_CUX_OCC_POS || ' CUX_OCC_NEG=' || L_CUX_OCC_NEG ||
       ' RESERVABLE_POS=' || GREATEST(L_RT_QTY - L_RT_BILLED - L_CUX_OCC_POS, 0));
   IF L_RT_QTY - L_RT_BILLED - L_CUX_OCC_POS >= 300 THEN
      L_T5_RUNNABLE := TRUE;
      LOG('PRE RT_A reservable pos >= 300, T5/T7 runnable');
   ELSE
      L_T5_RUNNABLE := FALSE;
      ASSERT_SKIP('T5/T7 skipped: RT_A ' || C_RT_A || ' has only ' ||
                  GREATEST(L_RT_QTY - L_RT_BILLED - L_CUX_OCC_POS, 0) ||
                  ' reservable qty left (need 300). Pick a fresh PO+ITEM sample.');
   END IF;

   -- ------------------------------------------------------------------
   -- 10. T6：AMOUNT 匹配基负匹配 → 1046
   --     UAT/PROD 的 PO_LINE_LOCATIONS_ALL 无 MATCHING_BASIS='AMOUNT' 数据，
   --     1046 分支在真实数据上不可达，只做源码静态断言 + 数据分布留证。
   -- ------------------------------------------------------------------
   LOG('=== T6 AMOUNT basis negative match ===');
   SELECT COUNT(*)
     INTO L_AMOUNT_BASIS_CNT
     FROM PO_LINE_LOCATIONS_ALL PS
    WHERE PS.MATCHING_BASIS = 'AMOUNT';
   LOG('T6 PO_LINE_LOCATIONS_ALL MATCHING_BASIS=AMOUNT count=' || L_AMOUNT_BASIS_CNT);

   -- 10.1 预检侧 1046：任一 AMOUNT 候选即整单失败
   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%''1046''%';
   ASSERT_TRUE(L_SRC_CNT >= 2,
               'T6 STATIC two 1046 branches (precheck + process), cnt=' || L_SRC_CNT);

   SELECT COUNT(*)
     INTO L_SRC_CNT
     FROM USER_SOURCE
    WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%AMOUNT 匹配基暂不支持负匹配%';
   ASSERT_TRUE(L_SRC_CNT >= 2,
               'T6 STATIC AMOUNT negative reject msg in both paths, cnt=' || L_SRC_CNT);

   IF L_AMOUNT_BASIS_CNT = 0 THEN
      ASSERT_SKIP('T6 e2e skipped: no MATCHING_BASIS=AMOUNT shipment line in this DB, 1046 unreachable by real data');
   ELSE
      ASSERT_SKIP('T6 e2e not implemented: AMOUNT basis data now exists (cnt=' ||
                  L_AMOUNT_BASIS_CNT || '), add a real e2e case');
   END IF;

   -- ------------------------------------------------------------------
   -- 11. T3：仅负行、无历史 BILLED → 1045（POS_EFF=0 且 BILLED=0）
   -- ------------------------------------------------------------------
   LOG('=== T3 negative only, no billed ===');
   PROBE_RT(C_RT_B, L_RT_QTY, L_RT_BILLED, L_CUX_OCC_POS, L_CUX_OCC_NEG);
   LOG('PROBE RT_B=' || C_RT_B || ' QTY=' || L_RT_QTY || ' ERP_BILLED=' || L_RT_BILLED ||
       ' CUX_OCC_POS=' || L_CUX_OCC_POS || ' CUX_OCC_NEG=' || L_CUX_OCC_NEG);
   ASSERT_TRUE(L_RT_BILLED = 0,
               'PRE RT_B ERP billed must be 0 for T3, actual=' || L_RT_BILLED);

   L_NUM := 'UAT_V21B_T3_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T3',
      P_INVOICE_NUM => L_NUM,
      P_PO          => C_PO_B,
      P_ITEM        => C_ITEM_B,
      P_LINE1_MATCH => -100,
      P_LINE1_AMT   => ROUND(-100 * C_PRICE_B, 2),
      P_LINE2_MATCH => NULL,
      P_LINE2_AMT   => NULL,
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR',
               'T3 head ERROR, actual=' || NVL(L_INT_STATUS, 'NULL'));
   ASSERT_TRUE(NVL(L_INT_CODE, '#') = '1045',
               'T3 INT_CODE=1045 (POS_EFF=0 and BILLED=0), actual=' || NVL(L_INT_CODE, 'NULL') ||
               ' mes=' || SUBSTRB(NVL(L_INT_MES, ''), 1, 200));
   ASSERT_TRUE(L_AP_CNT = 0,
               'T3 no AP generated, cnt=' || L_AP_CNT);
   ASSERT_TRUE(NVL(L_L1_STATUS, '#') = 'ERROR',
               'T3 negative line marked ERROR, actual=' || NVL(L_L1_STATUS, 'NULL'));

   -- ------------------------------------------------------------------
   -- 12. T5 / T4：分票。第一票纯正向开票 → 第二票纯负向用历史 BILLED 冲减。
   --     第一票 AP Import 会更新 RCV_TRANSACTIONS.QUANTITY_BILLED，
   --     第二票预检的 ERP_BILLED_SUM 因此足够，属 V1.9 起就支持的主路径。
   -- ------------------------------------------------------------------
   LOG('=== T5 split invoices: positive then negative ===');
  IF L_T5_RUNNABLE THEN
   L_NUM_POS := 'UAT_V21B_T5P_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T5-pos',
      P_INVOICE_NUM => L_NUM_POS,
      P_PO          => C_PO_A,
      P_ITEM        => C_ITEM_A,
      P_LINE1_MATCH => 200,
      P_LINE1_AMT   => ROUND(200 * C_PRICE_A, 2),
      P_LINE2_MATCH => NULL,
      P_LINE2_AMT   => NULL,
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'COMPLETE',
               'T5-pos head COMPLETE, actual=' || NVL(L_INT_STATUS, 'NULL') ||
               ' code=' || NVL(L_INT_CODE, 'NULL'));
   ASSERT_TRUE(L_AP_CNT > 0 AND L_AP_ID IS NOT NULL,
               'T5-pos AP generated, cnt=' || L_AP_CNT);
   ASSERT_TRUE(ABS(NVL(L_AP_QTY, -999) - 200) < 0.0001,
               'T5-pos AP item qty = 200, actual=' || NVL(TO_CHAR(L_AP_QTY), 'NULL'));

   -- 12.1 第一票开票后重新探测：ERP BILLED 应已增加，负票才有可冲减量
   PROBE_RT(C_RT_A, L_RT_QTY, L_RT_BILLED, L_CUX_OCC_POS, L_CUX_OCC_NEG);
   LOG('PROBE after T5-pos: RT_A QTY=' || L_RT_QTY || ' ERP_BILLED=' || L_RT_BILLED ||
       ' CUX_OCC_POS=' || L_CUX_OCC_POS || ' CUX_OCC_NEG=' || L_CUX_OCC_NEG);
   ASSERT_TRUE(L_RT_BILLED >= 100,
               'T5 ERP billed >= 100 after positive invoice (async import must be done), actual=' || L_RT_BILLED);

   -- 12.2 第二票纯负向：只依赖历史 BILLED，不依赖同票正行（覆盖 T4）
   L_NUM_NEG := 'UAT_V21B_T5N_' || L_TS;
   SEED_AND_RUN(
      P_CASE_ID     => 'T5-neg',
      P_INVOICE_NUM => L_NUM_NEG,
      P_PO          => C_PO_A,
      P_ITEM        => C_ITEM_A,
      P_LINE1_MATCH => -100,
      P_LINE1_AMT   => ROUND(-100 * C_PRICE_A, 2),
      P_LINE2_MATCH => NULL,
      P_LINE2_AMT   => NULL,
      X_HEAD_ID     => L_HEAD_ID,
      X_RETCODE     => L_RETCODE,
      X_ERRBUF      => L_ERRBUF,
      X_INT_STATUS  => L_INT_STATUS,
      X_INT_CODE    => L_INT_CODE,
      X_INT_MES     => L_INT_MES,
      X_L1_STATUS   => L_L1_STATUS,
      X_L1_MSG      => L_L1_MSG,
      X_L2_STATUS   => L_L2_STATUS,
      X_L2_MSG      => L_L2_MSG,
      X_AP_CNT      => L_AP_CNT,
      X_AP_ID       => L_AP_ID,
      X_AP_TYPE     => L_AP_TYPE,
      X_AP_QTY_SUM  => L_AP_QTY);

   ASSERT_TRUE(NVL(L_INT_CODE, '#') NOT IN ('1045', '1046', '1047'),
               'T5-neg must not fail 1045/46/47 with sufficient history billed, code=' ||
               NVL(L_INT_CODE, 'NULL') || ' mes=' || SUBSTRB(NVL(L_INT_MES, ''), 1, 200));
   ASSERT_TRUE(NVL(L_L1_STATUS, '#') = 'COMPLETE',
               'T5-neg negative line COMPLETE, actual=' || NVL(L_L1_STATUS, 'NULL') ||
               ' msg=' || SUBSTRB(NVL(L_L1_MSG, ''), 1, 200));
   ASSERT_TRUE(L_AP_CNT > 0 AND L_AP_ID IS NOT NULL,
               'T5-neg AP generated, cnt=' || L_AP_CNT);
   ASSERT_TRUE(ABS(NVL(L_AP_QTY, 999) + 100) < 0.0001,
               'T5-neg AP item qty = -100, actual=' || NVL(TO_CHAR(L_AP_QTY), 'NULL'));
   ASSERT_TRUE(NVL(L_AP_TYPE, '#') = 'MIXED',
               'T5-neg AP type forced MIXED, actual=' || NVL(L_AP_TYPE, 'NULL'));
  END IF;

   -- ------------------------------------------------------------------
   -- 13. T7：申报量超过"扣除在途预占后的真实可用量"时必须整单失败且无半成功。
   --     构造方法：同票 +N / -N，其中 N = ERP 可开票量（未扣 CUX 预占），
   --        而 CUX 侧已被前面用例占用部分额度，故真实可用 < N。
   --     期望错误码随 D1 修复状态变化：
   --        D1 修复前（V2.1）：预检按 ERP 口径通过 → 正行被截断 → 负向冲不满 → 1047
   --        D1 修复后（V2.2）：预检已扣 CUX 预占 → 直接 1045，不再进入行循环
   --     两种情况都必须满足"禁止半成功"：无 AP、无残留接口行、无残留 NEW 预占。
   -- ------------------------------------------------------------------
   LOG('=== T7 declared qty exceeds reservable -> 1045 (V2.2) / 1047 (V2.1) ===');
   PROBE_RT(C_RT_A, L_RT_QTY, L_RT_BILLED, L_CUX_OCC_POS, L_CUX_OCC_NEG);
   LOG('PROBE before T7: RT_A QTY=' || L_RT_QTY || ' ERP_BILLED=' || L_RT_BILLED ||
       ' CUX_OCC_POS=' || L_CUX_OCC_POS || ' CUX_OCC_NEG=' || L_CUX_OCC_NEG ||
       ' ERP_POS_AVAIL=' || (L_RT_QTY - L_RT_BILLED) ||
       ' CUX_POS_RESERVABLE=' || GREATEST(L_RT_QTY - L_RT_BILLED - L_CUX_OCC_POS, 0));

   -- 13.1 取整个 ERP 可开票量作为申报量：预检按 ERP 口径可过，
   --      但 CUX 已占用部分，正行实际拿不满，负行随之冲不满。
   L_NUM := 'UAT_V21B_T7_' || L_TS;
   IF L_CUX_OCC_POS <= 0 THEN
      ASSERT_SKIP('T7 skipped: RT_A has no CUX positive reservation, cannot create precheck-pass/process-fail gap');
   ELSE
      SEED_AND_RUN(
         P_CASE_ID     => 'T7',
         P_INVOICE_NUM => L_NUM,
         P_PO          => C_PO_A,
         P_ITEM        => C_ITEM_A,
         P_LINE1_MATCH => L_RT_QTY - L_RT_BILLED,
         P_LINE1_AMT   => ROUND((L_RT_QTY - L_RT_BILLED) * C_PRICE_A, 2),
         P_LINE2_MATCH => -1 * (L_RT_QTY - L_RT_BILLED),
         P_LINE2_AMT   => ROUND(-1 * (L_RT_QTY - L_RT_BILLED) * C_PRICE_A, 2),
         X_HEAD_ID     => L_HEAD_ID,
         X_RETCODE     => L_RETCODE,
         X_ERRBUF      => L_ERRBUF,
         X_INT_STATUS  => L_INT_STATUS,
         X_INT_CODE    => L_INT_CODE,
         X_INT_MES     => L_INT_MES,
         X_L1_STATUS   => L_L1_STATUS,
         X_L1_MSG      => L_L1_MSG,
         X_L2_STATUS   => L_L2_STATUS,
         X_L2_MSG      => L_L2_MSG,
         X_AP_CNT      => L_AP_CNT,
         X_AP_ID       => L_AP_ID,
         X_AP_TYPE     => L_AP_TYPE,
         X_AP_QTY_SUM  => L_AP_QTY);

      -- 13.2 核心断言：整单必须失败，错误码只允许 1045（V2.2 预检拦截）或 1047（V2.1 实处理拦截）
      ASSERT_TRUE(NVL(L_INT_STATUS, '#') = 'ERROR',
                  'T7 head ERROR, actual=' || NVL(L_INT_STATUS, 'NULL'));
      ASSERT_TRUE(NVL(L_INT_CODE, '#') IN ('1045', '1047'),
                  'T7 INT_CODE 1045(V2.2 precheck) or 1047(V2.1 process), actual=' ||
                  NVL(L_INT_CODE, 'NULL') || ' mes=' || SUBSTRB(NVL(L_INT_MES, ''), 1, 250));

      -- 13.2.1 D1 修复后必须在预检阶段拦下，不应再浪费一轮行循环
      ASSERT_TRUE(NVL(L_INT_CODE, '#') = '1045',
                  'T7 D1 fixed: precheck must deduct in-flight CUX reservation and fail as 1045, actual=' ||
                  NVL(L_INT_CODE, 'NULL'));

      -- 13.3 禁止半成功：AP 发票不得生成，正行接口行必须被回滚
      ASSERT_TRUE(L_AP_CNT = 0,
                  'T7 no AP invoice (no half success), cnt=' || L_AP_CNT);

      SELECT COUNT(*)
        INTO L_IFACE_LINE_CNT
        FROM AP_INVOICE_LINES_INTERFACE ALI
       WHERE ALI.ATTRIBUTE11 = TO_CHAR(L_HEAD_ID);
      ASSERT_TRUE(L_IFACE_LINE_CNT = 0,
                  'T7 no leftover AP_INVOICE_LINES_INTERFACE rows (rollback ok), cnt=' || L_IFACE_LINE_CNT);

      -- 13.4 预占必须被 ERROR_PO_RCV_MATCH_QTY 释放，不能留 NEW
      SELECT COUNT(*)
        INTO L_NEW_RESERVE_CNT
        FROM CUX_HEC_PO_RCV_MATCH_QTY Q
       WHERE Q.INVOICE_INTERFACE_ID = L_HEAD_ID
         AND Q.STATUS = 'NEW';
      ASSERT_TRUE(L_NEW_RESERVE_CNT = 0,
                  'T7 no leftover NEW reservation (released to ERROR), cnt=' || L_NEW_RESERVE_CNT);

      -- 13.5 失败原因必须落到负行，并带"未完整冲减/无法完整冲减"文案
      ASSERT_TRUE(NVL(L_L2_STATUS, '#') = 'ERROR',
                  'T7 negative line marked ERROR, actual=' || NVL(L_L2_STATUS, 'NULL'));
      ASSERT_TRUE(INSTR(NVL(L_L2_MSG, '') || NVL(L_INT_MES, ''), '完整冲减') > 0,
                  'T7 message states negative cannot be fully reversed, L2_MSG=' ||
                  SUBSTRB(NVL(L_L2_MSG, ''), 1, 200));

      -- 13.6 D1 修复后预检消息应体现可用量已扣在途预占，便于业务自查
      IF NVL(L_INT_CODE, '#') = '1045' THEN
         ASSERT_TRUE(INSTR(NVL(L_INT_MES, ''), '在途预占') > 0,
                     'T7 precheck message mentions in-flight reservation deduction, mes=' ||
                     SUBSTRB(NVL(L_INT_MES, ''), 1, 250));
      END IF;
   END IF;

   -- ------------------------------------------------------------------
   -- 14. 汇总
   -- ------------------------------------------------------------------
   LOG('============================================================');
   LOG('SUMMARY PASS=' || L_PASS || ' FAIL=' || L_FAIL || ' SKIP=' || L_SKIP);
   LOG('============================================================');

   IF L_FAIL > 0 THEN
      RAISE_APPLICATION_ERROR(-20992, 'V2.1 second batch e2e FAILED fail_count=' || L_FAIL);
   END IF;
END;
/

EXIT;
