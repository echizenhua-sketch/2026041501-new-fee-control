--===============================================================================
-- Program Name:   fix_bg260800790_bg260800228_aps_attr2_link_prod_sqlplus.sql
-- Author      :   liguanhua
-- Created     :   2026-09-29
-- Purpose     :   修复 PROD N_HEC 付款确认回传断链（单据 BG260800790 / BG260800228）
--                 还原 AP_PAYMENT_SCHEDULES_ALL.ATTRIBUTE2 为 CREATE_PAY_SCHEDULE 当初写入的原值，
--                 恢复付款确认游标与 CUX_PAYMENT_SCHEDULES.SOURCE_ID 的关联
-- Parameters  :   无
-- Return      :   无
-- Description :
--   范围：
--     BG260800790  INVOICE_ID=2422444  ORG 567(SHORT_CODE 109)  P1  CPS 270809  GROSS=129775.14  原值 215822
--     BG260800228  INVOICE_ID=2417676  ORG 301(SHORT_CODE 123)  P1  CPS 269573  GROSS=142.1      原值 178491
--   根因：CREATE_PAY_SCHEDULE 创建付款计划时已正确写入 ATTRIBUTE2（CUX_AP_PAY_SCHED_BAK
--   INSERT_CREATE_MERGED 备份 12722 / 10581 为证），付款后 ATTRIBUTE2 被清空；
--   CPS.APS_PAYMENT_NUM 同为空，CUX_PROCESS_DOC_HEC_PAY_CONFIRM_PKG.SYNC_PAYMENT_CONFIRM
--   游标无法关联，付款确认一直未回传费控。
--   安全措施：
--     1) 目标门 GLOBAL_NAME LIKE 'PROD%' 且 V$DATABASE.NAME='PRODCDB'；
--     2) 证据门：备份表必须存在同票同期号 INSERT_CREATE_MERGED 且 ATTRIBUTE2=原值；
--     3) 每单守卫：APS 恰 1 行、ATTRIBUTE2 为空、GROSS 精确匹配；CPS 恰 1 行、SOURCE_ID=原值、
--        APS_PAYMENT_NUM 为空、未回传成功、非冻结；
--     4) 只改 ATTRIBUTE2；不动金额；不改 CPS 任何字段；任一单失败则整体回滚。
--   回滚脚本：sql/rollback/rollback_bg260800790_bg260800228_aps_attr2_link_prod_sqlplus.sql
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-29   liguanhua         Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET LINESIZE 300
SET PAGESIZE 200
SET FEEDBACK ON
SET VERIFY OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT ============================================================
PROMPT FIX PROD: N_HEC APS.ATTRIBUTE2 link restore
PROMPT   BG260800790 / INVOICE_ID=2422444 / P1 <- 215822
PROMPT   BG260800228 / INVOICE_ID=2417676 / P1 <- 178491
PROMPT Rules: ONLY update APS.ATTRIBUTE2; no amount change; no CPS change
PROMPT Rollback: sql/rollback/rollback_bg260800790_bg260800228_aps_attr2_link_prod_sqlplus.sql
PROMPT ============================================================

DECLARE
   L_GLOBAL_NAME VARCHAR2(4000);
   L_DB_NAME     VARCHAR2(100);

   /*===============================================================
     Program Name:   LOG_LINE
     Author      :   liguanhua
     Created     :   2026-09-29
     Purpose     :   输出执行日志到 SQLPlus 控制台（远程 DML 脚本，日志随 spool 留档）
     Parameters  :   in P_MSG -- 日志内容
     Return      :   无
     Description :   统一日志出口
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-29   liguanhua         Creation
   ===============================================================*/
   PROCEDURE LOG_LINE(P_MSG IN VARCHAR2) IS
   BEGIN
      -- 1. 带时间戳输出日志
      DBMS_OUTPUT.PUT_LINE(TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') || ' ' || P_MSG);
   END LOG_LINE;

   /*===============================================================
     Program Name:   ASSERT_TRUE
     Author      :   liguanhua
     Created     :   2026-09-29
     Purpose     :   守卫断言，条件不满足时抛错中止并整体回滚
     Parameters  :   in P_COND -- 断言条件
                     in P_MSG  -- 失败消息
     Return      :   无
     Description :   无
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-29   liguanhua         Creation
   ===============================================================*/
   PROCEDURE ASSERT_TRUE(P_COND IN BOOLEAN, P_MSG IN VARCHAR2) IS
   BEGIN
      -- 1. 条件为假或为空均视为失败
      IF NOT NVL(P_COND, FALSE) THEN
         RAISE_APPLICATION_ERROR(-20099, P_MSG);
      END IF;
   END ASSERT_TRUE;

   /*===============================================================
     Program Name:   FIX_ONE
     Author      :   liguanhua
     Created     :   2026-09-29
     Purpose     :   单张发票付款计划 ATTRIBUTE2 守卫式还原
     Parameters  :   in P_INVOICE_NUM  -- 发票号/费控单号
                     in P_INVOICE_ID   -- AP 发票 ID
                     in P_PAYMENT_NUM  -- 付款计划期号
                     in P_INTERFACE_ID -- CUX_PAYMENT_SCHEDULES 接口行 ID
                     in P_LINK         -- 待还原的 ATTRIBUTE2（=CPS.SOURCE_ID）
                     in P_GROSS        -- 付款计划金额（精确比对）
     Return      :   无
     Description :   证据门 + APS 守卫 + CPS 守卫全部通过才更新，且更新行数必须为 1
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------   --------------------
     V1.0      2026-09-29   liguanhua         Creation
   ===============================================================*/
   PROCEDURE FIX_ONE(P_INVOICE_NUM  IN VARCHAR2,
                     P_INVOICE_ID   IN NUMBER,
                     P_PAYMENT_NUM  IN NUMBER,
                     P_INTERFACE_ID IN NUMBER,
                     P_LINK         IN VARCHAR2,
                     P_GROSS        IN NUMBER) IS
      L_CNT       NUMBER;
      L_APS_CNT   NUMBER;
      L_ATTR2     VARCHAR2(150);
      L_GROSS     NUMBER;
      L_SOURCE_ID VARCHAR2(240);
      L_APS_PNUM  NUMBER;
      L_PAY_RES   VARCHAR2(50);
      L_FROZEN    VARCHAR2(10);
   BEGIN
      LOG_LINE(P_INVOICE_NUM || ' 开始处理，INVOICE_ID=' || P_INVOICE_ID ||
               '，PAYMENT_NUM=' || P_PAYMENT_NUM || '，LINK=' || P_LINK);

      -- 1. 证据门：备份表必须有 CREATE_PAY_SCHEDULE 插入时写入同一原值的记录
      SELECT COUNT(*)
        INTO L_CNT
        FROM CUX_AP_PAY_SCHED_BAK@TO_EBS_PROD_APPS B
       WHERE B.INVOICE_ID = P_INVOICE_ID
         AND B.PAYMENT_NUM = P_PAYMENT_NUM
         AND B.ACTION_CODE = 'INSERT_CREATE_MERGED'
         AND B.ATTRIBUTE2 = P_LINK;
      ASSERT_TRUE(L_CNT >= 1, P_INVOICE_NUM || ' 备份表无原值证据，BAK_CNT=' || L_CNT);
      LOG_LINE(P_INVOICE_NUM || ' 1.证据门通过，BAK_CNT=' || L_CNT);

      -- 2. APS 守卫：整票仅 1 行付款计划，目标期号 ATTRIBUTE2 为空且金额精确一致
      SELECT COUNT(*)
        INTO L_APS_CNT
        FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID;
      ASSERT_TRUE(L_APS_CNT = 1, P_INVOICE_NUM || ' APS 行数异常：' || L_APS_CNT);

      SELECT MAX(APS.ATTRIBUTE2), MAX(APS.GROSS_AMOUNT)
        INTO L_ATTR2, L_GROSS
        FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM;
      ASSERT_TRUE(L_ATTR2 IS NULL, P_INVOICE_NUM || ' ATTRIBUTE2 已有值：' || L_ATTR2);
      ASSERT_TRUE(L_GROSS = P_GROSS, P_INVOICE_NUM || ' GROSS 不一致：' || L_GROSS);
      LOG_LINE(P_INVOICE_NUM || ' 2.APS 守卫通过，GROSS=' || L_GROSS);

      -- 3. CPS 守卫：同票仅 1 行接口，SOURCE_ID 等于原值，新字段为空、未回传成功、非冻结
      SELECT COUNT(*)
        INTO L_CNT
        FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM;
      ASSERT_TRUE(L_CNT = 1, P_INVOICE_NUM || ' CPS 行数异常：' || L_CNT);

      SELECT CPS.SOURCE_ID,
             CPS.APS_PAYMENT_NUM,
             CPS.PAYMENT_RESULT_STATUS,
             NVL(CPS.FROZEN_FLAG, 'N')
        INTO L_SOURCE_ID, L_APS_PNUM, L_PAY_RES, L_FROZEN
        FROM CUX_PAYMENT_SCHEDULES@TO_EBS_PROD_APPS CPS
       WHERE CPS.INTERFACE_ID = P_INTERFACE_ID
         AND CPS.SOURCE_CODE = 'N_HEC'
         AND CPS.EXPENSE_DOC_NUM = P_INVOICE_NUM;
      ASSERT_TRUE(L_SOURCE_ID = P_LINK, P_INVOICE_NUM || ' CPS.SOURCE_ID 不一致：' || L_SOURCE_ID);
      ASSERT_TRUE(L_APS_PNUM IS NULL, P_INVOICE_NUM || ' CPS.APS_PAYMENT_NUM 已有值：' || L_APS_PNUM);
      ASSERT_TRUE(NVL(L_PAY_RES, 'ERROR') <> 'SUCCESS', P_INVOICE_NUM || ' 已回传成功，无需修复');
      ASSERT_TRUE(L_FROZEN <> 'Y', P_INVOICE_NUM || ' CPS 为冻结行');
      LOG_LINE(P_INVOICE_NUM || ' 3.CPS 守卫通过，INTERFACE_ID=' || P_INTERFACE_ID);

      -- 4. 还原 ATTRIBUTE2：只改该字段，WHERE 再次限定为空，影响行数必须为 1
      UPDATE AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
         SET APS.ATTRIBUTE2 = P_LINK
       WHERE APS.INVOICE_ID = P_INVOICE_ID
         AND APS.PAYMENT_NUM = P_PAYMENT_NUM
         AND APS.ATTRIBUTE2 IS NULL;
      L_CNT := SQL%ROWCOUNT;
      ASSERT_TRUE(L_CNT = 1, P_INVOICE_NUM || ' UPDATE 行数异常：' || L_CNT);
      LOG_LINE(P_INVOICE_NUM || ' 4.已还原 ATTRIBUTE2=' || P_LINK || '，更新行数=' || L_CNT);
   END FIX_ONE;
BEGIN
   -- 1. 目标闸门：必须落在 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL_NAME FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB_NAME FROM V$DATABASE@TO_EBS_PROD_APPS;
   LOG_LINE('TARGET=' || L_GLOBAL_NAME || ' / ' || L_DB_NAME);
   ASSERT_TRUE(L_GLOBAL_NAME LIKE 'PROD%', 'Target gate failed: GLOBAL_NAME=' || L_GLOBAL_NAME);
   ASSERT_TRUE(L_DB_NAME = 'PRODCDB', 'Target gate failed: DB_NAME=' || L_DB_NAME);

   -- 2. 逐单守卫式修复
   -- 2.1 BG260800790：预付款对公，2026-09-17 资金付款
   FIX_ONE(P_INVOICE_NUM  => 'BG260800790',
           P_INVOICE_ID   => 2422444,
           P_PAYMENT_NUM  => 1,
           P_INTERFACE_ID => 270809,
           P_LINK         => '215822',
           P_GROSS        => 129775.14);
   -- 2.2 BG260800228：报销单，2026-08-11/12 两笔付款
   FIX_ONE(P_INVOICE_NUM  => 'BG260800228',
           P_INVOICE_ID   => 2417676,
           P_PAYMENT_NUM  => 1,
           P_INTERFACE_ID => 269573,
           P_LINK         => '178491',
           P_GROSS        => 142.1);

   -- 3. 全部守卫通过后统一提交
   COMMIT;
   LOG_LINE('ALL FIXES COMMITTED');
EXCEPTION
   WHEN OTHERS THEN
      -- 4. 任一单失败整体回滚
      ROLLBACK;
      LOG_LINE('ABORTED: ' || SQLERRM);
      RAISE;
END;
/

PROMPT ===== POSTCHECK APS =====
SELECT APS.INVOICE_ID, APS.PAYMENT_NUM, NVL(APS.ATTRIBUTE2, '<NULL>') ATTRIBUTE2, APS.GROSS_AMOUNT, APS.AMOUNT_REMAINING
  FROM AP_PAYMENT_SCHEDULES_ALL@TO_EBS_PROD_APPS APS
 WHERE APS.INVOICE_ID IN (2422444, 2417676)
 ORDER BY APS.INVOICE_ID;

EXIT;
