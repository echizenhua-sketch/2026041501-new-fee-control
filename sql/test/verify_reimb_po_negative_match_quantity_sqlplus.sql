-- ============================================================================
-- 功能：验证 HEC 应付发票 PO 匹配支持 MATCH_QUANTITY 负数冲减已开票接收
-- 作者：echizen_hua
-- 日期：2026-07-23
-- 覆盖：
--   1. RESERVE_PO_RCV_MATCH_QTY 正数量预占仍可用
--   2. RESERVE_PO_RCV_MATCH_QTY 负数量预占写入负数 RESERVED_QTY
--   3. 同 RT 下正/负预占互不占用对方额度
--   4. 负数量预占不可超过已开票可用量
--   5. 重复负数量预占后额度扣减
--   6. ERROR 释放后可再次负数量预占
--   7. 源码静态检查：MATCH_QUANTITY=0 拦截，负数不再 <=0 直接跳过
-- ============================================================================

SET SERVEROUTPUT ON SIZE 1000000
SET LINESIZE 220
SET PAGESIZE 1000
SET VERIFY OFF
WHENEVER OSERROR EXIT FAILURE
WHENEVER SQLERROR EXIT SQL.SQLCODE

PROMPT ============================================================
PROMPT HEC PO 负数量匹配验证
PROMPT DB=
SELECT SYS_CONTEXT('USERENV','DB_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','SERVICE_NAME') || ' / ' ||
       SYS_CONTEXT('USERENV','CURRENT_USER') AS ENV_INFO
  FROM DUAL;
PROMPT ============================================================

COLUMN STATUS FORMAT A12
COLUMN ERROR_MSG FORMAT A80
COLUMN SEARCH_CONDITION_VC FORMAT A80

PROMPT
PROMPT 0. 约束前置检查：RESERVED_QTY 必须允许负数
DECLARE
   L_COND VARCHAR2(4000);
BEGIN
   SELECT SEARCH_CONDITION_VC
     INTO L_COND
     FROM USER_CONSTRAINTS
    WHERE TABLE_NAME = 'CUX_HEC_PO_RCV_MATCH_QTY'
      AND CONSTRAINT_NAME = 'CUX_HEC_PO_RCV_MATCH_QTY_C3';

   IF INSTR(UPPER(REPLACE(NVL(L_COND, 'X'), ' ', '')), 'RESERVED_QTY<>0') = 0 THEN
      RAISE_APPLICATION_ERROR(-20989,
         '前置失败：请先执行 sql/release/alter_cux_hec_po_rcv_match_qty_reserved_qty_sign_sqlplus.sql，当前约束=' ||
         L_COND);
   END IF;

   DBMS_OUTPUT.PUT_LINE('[PASS] 约束前置检查：' || L_COND);
END;
/

PROMPT
PROMPT 1. 清理本脚本历史测试数据
DELETE FROM CUX_HEC_PO_RCV_MATCH_QTY
 WHERE RCV_TRANSACTION_ID IN (-991001, -991002)
    OR REQUEST_ID BETWEEN -991099 AND -991001
    OR INVOICE_INTERFACE_ID BETWEEN -991099 AND -991001;
COMMIT;

PROMPT
PROMPT 2. 方法级造数验证
DECLARE
   L_MATCH_QTY_ID  NUMBER;
   L_AVAILABLE_QTY NUMBER;
   L_RESERVED_QTY  NUMBER;
   L_STATUS        VARCHAR2(1);
   L_MSG           VARCHAR2(2000);
   L_COUNT         NUMBER;
   L_PASS          NUMBER := 0;
   L_FAIL          NUMBER := 0;

   PROCEDURE ASSERT_TRUE(P_CONDITION IN BOOLEAN,
                         P_MESSAGE   IN VARCHAR2) IS
   BEGIN
      IF NOT P_CONDITION THEN
         L_FAIL := L_FAIL + 1;
         DBMS_OUTPUT.PUT_LINE('[FAIL] ' || P_MESSAGE);
         RAISE_APPLICATION_ERROR(-20990, P_MESSAGE);
      ELSE
         L_PASS := L_PASS + 1;
         DBMS_OUTPUT.PUT_LINE('[PASS] ' || P_MESSAGE);
      END IF;
   END ASSERT_TRUE;

   PROCEDURE RESERVE_QTY(P_REQUEST_ID IN NUMBER,
                         P_INVOICE_ID IN NUMBER,
                         P_LINE_ID    IN NUMBER,
                         P_RCV_ID     IN NUMBER,
                         P_ERP_QTY    IN NUMBER,
                         P_EXPECT_QTY IN NUMBER,
                         X_MATCH_ID   OUT NUMBER,
                         X_AVAILABLE  OUT NUMBER,
                         X_RESERVED   OUT NUMBER) IS
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY(
         P_REQUEST_ID           => P_REQUEST_ID,
         P_INVOICE_INTERFACE_ID => P_INVOICE_ID,
         P_INVOICE_LINE_ID      => P_LINE_ID,
         P_INVOICE_NUM          => 'VERIFY_NEG_' || ABS(P_INVOICE_ID),
         P_SOURCE_ID            => 'VERIFY_NEG_SRC_' || ABS(P_INVOICE_ID),
         P_SOURCE_LINE_ID       => 'VERIFY_NEG_LINE_' || ABS(P_LINE_ID),
         P_RCV_TRANSACTION_ID   => P_RCV_ID,
         P_PO_HEADER_ID         => -1,
         P_PO_LINE_ID           => -1,
         P_PO_LINE_LOCATION_ID  => -1,
         P_PO_DISTRIBUTION_ID   => NULL,
         P_ORG_ID               => -1,
         P_VENDOR_ID            => -1,
         P_MATCHING_BASIS       => 'QUANTITY',
         P_ERP_AVAILABLE_QTY    => P_ERP_QTY,
         P_EXPECT_MATCH_QTY     => P_EXPECT_QTY,
         P_UNIT_PRICE           => 2,
         X_MATCH_QTY_ID         => X_MATCH_ID,
         X_AVAILABLE_QTY        => X_AVAILABLE,
         X_RESERVED_QTY         => X_RESERVED,
         X_RETURN_STATUS        => L_STATUS,
         X_RETURN_MSG           => L_MSG);

      ASSERT_TRUE(L_STATUS = FND_API.G_RET_STS_SUCCESS,
                  'RESERVE 返回成功：' || L_MSG);
   END RESERVE_QTY;
BEGIN
   -- 1) 正数量预占：ERP 可开票 1000，期望 400
   RESERVE_QTY(P_REQUEST_ID => -991001,
               P_INVOICE_ID => -991001,
               P_LINE_ID    => -991011,
               P_RCV_ID     => -991001,
               P_ERP_QTY    => 1000,
               P_EXPECT_QTY => 400,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_RESERVED_QTY = 400 AND L_AVAILABLE_QTY = 1000,
               '正数量预占 RESERVED=400 AVAILABLE=1000，实际 RESERVED=' ||
               L_RESERVED_QTY || ' AVAILABLE=' || L_AVAILABLE_QTY);

   -- 2) 负数量预占：ERP 已开票可用 -800，期望 -300
   RESERVE_QTY(P_REQUEST_ID => -991002,
               P_INVOICE_ID => -991002,
               P_LINE_ID    => -991012,
               P_RCV_ID     => -991001,
               P_ERP_QTY    => -800,
               P_EXPECT_QTY => -300,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_RESERVED_QTY = -300 AND L_AVAILABLE_QTY = -800,
               '负数量预占 RESERVED=-300 AVAILABLE=-800，实际 RESERVED=' ||
               L_RESERVED_QTY || ' AVAILABLE=' || L_AVAILABLE_QTY);

   SELECT COUNT(*)
     INTO L_COUNT
     FROM CUX_HEC_PO_RCV_MATCH_QTY Q
    WHERE Q.RCV_TRANSACTION_ID = -991001
      AND Q.RESERVED_QTY < 0
      AND Q.STATUS = 'NEW';
   ASSERT_TRUE(L_COUNT = 1, '负数量 NEW 记录数=1，实际=' || L_COUNT);

   -- 3) 同 RT 正负互不影响：正侧再预占 500，仍应成功（ERP 1000-已占400）
   RESERVE_QTY(P_REQUEST_ID => -991003,
               P_INVOICE_ID => -991003,
               P_LINE_ID    => -991013,
               P_RCV_ID     => -991001,
               P_ERP_QTY    => 1000,
               P_EXPECT_QTY => 500,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_RESERVED_QTY = 500 AND L_AVAILABLE_QTY = 600,
               '正负互不影响后正预占 RESERVED=500 AVAILABLE=600，实际 RESERVED=' ||
               L_RESERVED_QTY || ' AVAILABLE=' || L_AVAILABLE_QTY);

   -- 4) 负数量超额截断：剩余可冲减 500，期望 -600，按可用量截断预占 -500
   RESERVE_QTY(P_REQUEST_ID => -991004,
               P_INVOICE_ID => -991004,
               P_LINE_ID    => -991014,
               P_RCV_ID     => -991001,
               P_ERP_QTY    => -800,
               P_EXPECT_QTY => -600,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_RESERVED_QTY = -500 AND L_AVAILABLE_QTY = -500,
               '负数量超额截断 RESERVED=-500 AVAILABLE=-500，实际 RESERVED=' ||
               L_RESERVED_QTY || ' AVAILABLE=' || L_AVAILABLE_QTY);

   -- 5) 负数量额度用尽：再期望 -100，应 RESERVED=0
   CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY(
      P_REQUEST_ID           => -991005,
      P_INVOICE_INTERFACE_ID => -991005,
      P_INVOICE_LINE_ID      => -991015,
      P_INVOICE_NUM          => 'VERIFY_NEG_EXHAUST',
      P_SOURCE_ID            => 'VERIFY_NEG_EXHAUST',
      P_SOURCE_LINE_ID       => 'VERIFY_NEG_EXHAUST_L',
      P_RCV_TRANSACTION_ID   => -991001,
      P_PO_HEADER_ID         => -1,
      P_PO_LINE_ID           => -1,
      P_PO_LINE_LOCATION_ID  => -1,
      P_PO_DISTRIBUTION_ID   => NULL,
      P_ORG_ID               => -1,
      P_VENDOR_ID            => -1,
      P_MATCHING_BASIS       => 'QUANTITY',
      P_ERP_AVAILABLE_QTY    => -800,
      P_EXPECT_MATCH_QTY     => -100,
      P_UNIT_PRICE           => 2,
      X_MATCH_QTY_ID         => L_MATCH_QTY_ID,
      X_AVAILABLE_QTY        => L_AVAILABLE_QTY,
      X_RESERVED_QTY         => L_RESERVED_QTY,
      X_RETURN_STATUS        => L_STATUS,
      X_RETURN_MSG           => L_MSG);
   ASSERT_TRUE(L_STATUS = FND_API.G_RET_STS_SUCCESS AND NVL(L_RESERVED_QTY, 0) = 0,
               '负数量额度用尽时 RESERVED=0，实际 STATUS=' || L_STATUS ||
               ' RESERVED=' || L_RESERVED_QTY || ' MSG=' || L_MSG);

   -- 6) ERROR 释放后可再负预占
   UPDATE CUX_HEC_PO_RCV_MATCH_QTY Q
      SET Q.STATUS = 'ERROR',
          Q.ERROR_MSG = 'verify release',
          Q.LAST_UPDATE_DATE = SYSDATE
    WHERE Q.INVOICE_INTERFACE_ID = -991002
      AND Q.RCV_TRANSACTION_ID = -991001;
   COMMIT;

   RESERVE_QTY(P_REQUEST_ID => -991006,
               P_INVOICE_ID => -991006,
               P_LINE_ID    => -991016,
               P_RCV_ID     => -991001,
               P_ERP_QTY    => -800,
               P_EXPECT_QTY => -200,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_RESERVED_QTY = -200,
               'ERROR 释放后负数量再预占 RESERVED=-200，实际=' || L_RESERVED_QTY);

   -- 7) 方向不一致应报错
   CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY(
      P_REQUEST_ID           => -991007,
      P_INVOICE_INTERFACE_ID => -991007,
      P_INVOICE_LINE_ID      => -991017,
      P_INVOICE_NUM          => 'VERIFY_NEG_DIR',
      P_SOURCE_ID            => 'VERIFY_NEG_DIR',
      P_SOURCE_LINE_ID       => 'VERIFY_NEG_DIR_L',
      P_RCV_TRANSACTION_ID   => -991002,
      P_PO_HEADER_ID         => -1,
      P_PO_LINE_ID           => -1,
      P_PO_LINE_LOCATION_ID  => -1,
      P_PO_DISTRIBUTION_ID   => NULL,
      P_ORG_ID               => -1,
      P_VENDOR_ID            => -1,
      P_MATCHING_BASIS       => 'QUANTITY',
      P_ERP_AVAILABLE_QTY    => 100,
      P_EXPECT_MATCH_QTY     => -10,
      P_UNIT_PRICE           => 2,
      X_MATCH_QTY_ID         => L_MATCH_QTY_ID,
      X_AVAILABLE_QTY        => L_AVAILABLE_QTY,
      X_RESERVED_QTY         => L_RESERVED_QTY,
      X_RETURN_STATUS        => L_STATUS,
      X_RETURN_MSG           => L_MSG);
   ASSERT_TRUE(L_STATUS = FND_API.G_RET_STS_ERROR AND
               INSTR(L_MSG, '方向不一致') > 0,
               '方向不一致应 ERROR，实际 STATUS=' || L_STATUS || ' MSG=' || L_MSG);

   DBMS_OUTPUT.PUT_LINE('方法级验证 PASS=' || L_PASS || ' FAIL=' || L_FAIL);
END;
/

PROMPT
PROMPT 3. 源码静态检查（UAT ALL_SOURCE）
DECLARE
   L_CNT_LE0   NUMBER;
   L_CNT_EQ0   NUMBER;
   L_CNT_NEG   NUMBER;
   L_CNT_UTIL  NUMBER;
BEGIN
   SELECT COUNT(*)
     INTO L_CNT_LE0
     FROM ALL_SOURCE
    WHERE OWNER = 'APPS'
      AND NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND UPPER(TEXT) LIKE '%MATCH_QUANTITY <= 0%';

   SELECT COUNT(*)
     INTO L_CNT_EQ0
     FROM ALL_SOURCE
    WHERE OWNER = 'APPS'
      AND NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND TEXT LIKE '%MATCH_QUANTITY = 0%';

   SELECT COUNT(*)
     INTO L_CNT_NEG
     FROM ALL_SOURCE
    WHERE OWNER = 'APPS'
      AND NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND (TEXT LIKE '%冲减已开票%' OR TEXT LIKE '%L_IS_NEGATIVE_MATCH%');

   SELECT COUNT(*)
     INTO L_CNT_UTIL
     FROM ALL_SOURCE
    WHERE OWNER = 'APPS'
      AND NAME = 'CUX_PROCESS_DOC_HEC_UTIL_PKG'
      AND TYPE = 'PACKAGE BODY'
      AND (TEXT LIKE '%方向=冲减已开票%' OR TEXT LIKE '%L_DIRECTION_FLAG%');

   IF L_CNT_LE0 > 0 THEN
      RAISE_APPLICATION_ERROR(-20991,
         '源码仍存在 MATCH_QUANTITY <= 0 拦截，COUNT=' || L_CNT_LE0);
   END IF;
   IF L_CNT_EQ0 = 0 THEN
      RAISE_APPLICATION_ERROR(-20992, '源码未找到 MATCH_QUANTITY = 0 新拦截');
   END IF;
   IF L_CNT_NEG = 0 THEN
      RAISE_APPLICATION_ERROR(-20993, '源码未找到负数量冲减逻辑');
   END IF;
   IF L_CNT_UTIL = 0 THEN
      RAISE_APPLICATION_ERROR(-20994, 'UTIL 源码未找到负数量预占逻辑');
   END IF;

   DBMS_OUTPUT.PUT_LINE('[PASS] 源码静态检查：EQ0=' || L_CNT_EQ0 ||
                        ' NEG=' || L_CNT_NEG || ' UTIL=' || L_CNT_UTIL ||
                        ' LE0=' || L_CNT_LE0);
END;
/

PROMPT
PROMPT 4. 清理验证数据
DELETE FROM CUX_HEC_PO_RCV_MATCH_QTY
 WHERE RCV_TRANSACTION_ID IN (-991001, -991002)
    OR REQUEST_ID BETWEEN -991099 AND -991001
    OR INVOICE_INTERFACE_ID BETWEEN -991099 AND -991001;
COMMIT;

PROMPT
PROMPT 5. 对象状态
SELECT OBJECT_NAME, OBJECT_TYPE, STATUS, TO_CHAR(LAST_DDL_TIME, 'YYYY-MM-DD HH24:MI:SS') LAST_DDL
  FROM USER_OBJECTS
 WHERE OBJECT_NAME IN ('CUX_PROCESS_DOC_HEC_UTIL_PKG',
                       'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG')
 ORDER BY OBJECT_NAME, OBJECT_TYPE;

PROMPT
PROMPT ALL_ERRORS
SELECT NAME, TYPE, SEQUENCE, LINE, POSITION, TEXT
  FROM USER_ERRORS
 WHERE NAME IN ('CUX_PROCESS_DOC_HEC_UTIL_PKG',
                'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG')
 ORDER BY NAME, TYPE, SEQUENCE;

PROMPT ============================================================
PROMPT 验证完成
PROMPT ============================================================

EXIT;
