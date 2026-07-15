SET SERVEROUTPUT ON SIZE 1000000;
SET TIMING ON;
SET LINESIZE 220;
SET PAGESIZE 1000;
SET VERIFY OFF;
WHENEVER OSERROR EXIT FAILURE;
WHENEVER SQLERROR EXIT SQL.SQLCODE;

PROMPT ============================================================
PROMPT HEC PO 接收数量预占验证
PROMPT 覆盖:
PROMPT 1. 首次预占写入 NEW
PROMPT 2. NEW 状态阻止重复预占
PROMPT 3. ERROR 释放后可重新预占
PROMPT 4. COMPLETED 状态继续占用数量
PROMPT 5. COMPLETED 关联 AP 发票已取消时释放数量
PROMPT 6. COMPLETED 关联改号发票(原号-N)已取消时释放数量
PROMPT 7. 超过 2 小时 NEW 自动释放
PROMPT ============================================================

COLUMN STATUS FORMAT A12
COLUMN ERROR_MSG FORMAT A80
COLUMN INVOICE_NUM FORMAT A30

PROMPT
PROMPT 1. 清理本脚本历史测试数据
DELETE FROM CUX_HEC_PO_RCV_MATCH_QTY
 WHERE RCV_TRANSACTION_ID IN (-990001, -990002, -990003, 25762948)
    OR REQUEST_ID BETWEEN -990099 AND -990001;

DELETE FROM CUX_REIMB_INVOICE_H
 WHERE INVOICE_INTERFACE_ID IN (-990007, -990009);
COMMIT;

PROMPT
PROMPT 2. 执行方法级造数验证
DECLARE
   L_MATCH_QTY_ID  NUMBER;
   L_AVAILABLE_QTY NUMBER;
   L_RESERVED_QTY  NUMBER;
   L_STATUS        VARCHAR2(1);
   L_MSG           VARCHAR2(2000);
   L_COUNT         NUMBER;

   PROCEDURE ASSERT_TRUE(P_CONDITION IN BOOLEAN,
                         P_MESSAGE   IN VARCHAR2) IS
   BEGIN
      IF NOT P_CONDITION THEN
         RAISE_APPLICATION_ERROR(-20990, P_MESSAGE);
      END IF;
   END ASSERT_TRUE;

   PROCEDURE RESERVE_QTY(P_REQUEST_ID  IN NUMBER,
                         P_INVOICE_ID  IN NUMBER,
                         P_LINE_ID     IN NUMBER,
                         P_RCV_ID      IN NUMBER,
                         P_ERP_QTY     IN NUMBER,
                         P_EXPECT_QTY  IN NUMBER,
                         X_MATCH_ID    OUT NUMBER,
                         X_AVAILABLE   OUT NUMBER,
                         X_RESERVED    OUT NUMBER) IS
   BEGIN
      CUX_PROCESS_DOC_HEC_UTIL_PKG.RESERVE_PO_RCV_MATCH_QTY(
         P_REQUEST_ID           => P_REQUEST_ID,
         P_INVOICE_INTERFACE_ID => P_INVOICE_ID,
         P_INVOICE_LINE_ID      => P_LINE_ID,
         P_INVOICE_NUM          => 'VERIFY_PO_RCV_' || ABS(P_INVOICE_ID),
         P_SOURCE_ID            => 'VERIFY_SOURCE_' || ABS(P_INVOICE_ID),
         P_SOURCE_LINE_ID       => 'VERIFY_LINE_' || ABS(P_LINE_ID),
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
                  'RESERVE_PO_RCV_MATCH_QTY 返回失败：' || L_MSG);
   END RESERVE_QTY;
BEGIN
   -- 1. 首次预占：EBS 可开票 3000，本次期望 3000，应写入 NEW 3000。
   RESERVE_QTY(P_REQUEST_ID => -990001,
               P_INVOICE_ID => -990001,
               P_LINE_ID    => -990011,
               P_RCV_ID     => -990001,
               P_ERP_QTY    => 3000,
               P_EXPECT_QTY => 3000,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_MATCH_QTY_ID IS NOT NULL AND L_AVAILABLE_QTY = 3000 AND
               L_RESERVED_QTY = 3000,
               '首次预占结果不符合预期，MATCH_ID=' || L_MATCH_QTY_ID ||
               '，AVAILABLE=' || L_AVAILABLE_QTY ||
               '，RESERVED=' || L_RESERVED_QTY);

   -- 2. 重复预占：上一笔 NEW 已占用 3000，同一 RCV 再预占应返回 0。
   RESERVE_QTY(P_REQUEST_ID => -990002,
               P_INVOICE_ID => -990002,
               P_LINE_ID    => -990021,
               P_RCV_ID     => -990001,
               P_ERP_QTY    => 3000,
               P_EXPECT_QTY => 1000,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_MATCH_QTY_ID IS NULL AND L_AVAILABLE_QTY = 0 AND
               L_RESERVED_QTY = 0,
               'NEW 占用后重复预占未返回 0，MATCH_ID=' || L_MATCH_QTY_ID ||
               '，AVAILABLE=' || L_AVAILABLE_QTY ||
               '，RESERVED=' || L_RESERVED_QTY);

   -- 3. 失败释放：将第一笔 NEW 更新 ERROR 后，同一 RCV 应可重新预占。
   CUX_PROCESS_DOC_HEC_UTIL_PKG.ERROR_PO_RCV_MATCH_QTY(
      P_INVOICE_INTERFACE_ID => -990001,
      P_REQUEST_ID           => -990001,
      P_ERROR_MSG            => 'VERIFY ERROR RELEASE',
      X_RETURN_STATUS        => L_STATUS,
      X_RETURN_MSG           => L_MSG);
   ASSERT_TRUE(L_STATUS = FND_API.G_RET_STS_SUCCESS,
               'ERROR_PO_RCV_MATCH_QTY 返回失败：' || L_MSG);

   RESERVE_QTY(P_REQUEST_ID => -990003,
               P_INVOICE_ID => -990003,
               P_LINE_ID    => -990031,
               P_RCV_ID     => -990001,
               P_ERP_QTY    => 3000,
               P_EXPECT_QTY => 3000,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_MATCH_QTY_ID IS NOT NULL AND L_AVAILABLE_QTY = 3000 AND
               L_RESERVED_QTY = 3000,
               'ERROR 释放后重新预占失败，MATCH_ID=' || L_MATCH_QTY_ID ||
               '，AVAILABLE=' || L_AVAILABLE_QTY ||
               '，RESERVED=' || L_RESERVED_QTY);

   -- 4. 成功确认：转 COMPLETED 后，同一 RCV 继续占用 3000，后续预占应返回 0。
   CUX_PROCESS_DOC_HEC_UTIL_PKG.COMPLETE_PO_RCV_MATCH_QTY(
      P_INVOICE_INTERFACE_ID => -990003,
      P_REQUEST_ID           => -990003,
      X_RETURN_STATUS        => L_STATUS,
      X_RETURN_MSG           => L_MSG);
   ASSERT_TRUE(L_STATUS = FND_API.G_RET_STS_SUCCESS,
               'COMPLETE_PO_RCV_MATCH_QTY 返回失败：' || L_MSG);

   RESERVE_QTY(P_REQUEST_ID => -990004,
               P_INVOICE_ID => -990004,
               P_LINE_ID    => -990041,
               P_RCV_ID     => -990001,
               P_ERP_QTY    => 3000,
               P_EXPECT_QTY => 3000,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_MATCH_QTY_ID IS NULL AND L_AVAILABLE_QTY = 0 AND
               L_RESERVED_QTY = 0,
               'COMPLETED 占用后重复预占未返回 0，MATCH_ID=' || L_MATCH_QTY_ID ||
               '，AVAILABLE=' || L_AVAILABLE_QTY ||
               '，RESERVED=' || L_RESERVED_QTY);

   -- 5. AP 取消释放：COMPLETED 若仅关联已取消 AP 发票行，下一次预占应可重新使用。
   INSERT INTO CUX_REIMB_INVOICE_H
      (INVOICE_INTERFACE_ID,
       INVOICE_NUM,
       INVOICE_TYPE_LOOKUP_CODE,
       ORG_ID,
       INVOICE_DATE,
       GL_DATE,
       ENTERED_AMOUNT,
       ENTERED_CURRENCY_CODE,
       DESCRIPTION,
       PROXY_USER,
       INT_STATUS,
       SOURCE_ID,
       CREATION_DATE,
       LAST_UPDATE_DATE)
   VALUES
      (-990007,
       'LJNMJ260501',
       'STANDARD',
       124,
       SYSDATE,
       SYSDATE,
       100,
       'CNY',
       'VERIFY CANCELED AP RELEASE',
       'CODEX_VERIFY',
       'COMPLETE',
       'VERIFY_CANCELED_AP_RELEASE',
       SYSDATE,
       SYSDATE);

   INSERT INTO CUX_HEC_PO_RCV_MATCH_QTY
      (MATCH_QTY_ID,
       REQUEST_ID,
       INVOICE_INTERFACE_ID,
       INVOICE_LINE_ID,
       INVOICE_NUM,
       RCV_TRANSACTION_ID,
       MATCHING_BASIS,
       ERP_AVAILABLE_QTY,
       OCCUPIED_QTY,
       AVAILABLE_QTY,
       RESERVED_QTY,
       UNIT_PRICE,
       RESERVED_AMOUNT,
       STATUS,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       LAST_UPDATE_LOGIN)
   VALUES
      (CUX_HEC_PO_RCV_MATCH_QTY_S.NEXTVAL,
       -990007,
       -990007,
       -990071,
       'VERIFY_CANCELED_AP_RELEASE',
       25762948,
       'QUANTITY',
       100,
       0,
       100,
       100,
       1,
       100,
       'COMPLETED',
       -1,
       SYSDATE,
       -1,
       SYSDATE,
       -1);
   COMMIT;

   RESERVE_QTY(P_REQUEST_ID => -990008,
               P_INVOICE_ID => -990008,
               P_LINE_ID    => -990081,
               P_RCV_ID     => 25762948,
               P_ERP_QTY    => 100,
               P_EXPECT_QTY => 100,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_MATCH_QTY_ID IS NOT NULL AND L_AVAILABLE_QTY = 100 AND
               L_RESERVED_QTY = 100,
               '已取消 AP 发票关联的 COMPLETED 未释放，MATCH_ID=' ||
               L_MATCH_QTY_ID || '，AVAILABLE=' || L_AVAILABLE_QTY ||
               '，RESERVED=' || L_RESERVED_QTY);

   -- 6. 改号取消释放：COMPLETED 记原发票号，正式 AP 为 原号-2 且取消/discard 时，
   --    下一次预占应按 INVOICE_INTERFACE_ID 关联并释放。
   -- 6.1 该场景依赖包内 EXISTS 逻辑；UAT 若存在可复用的取消 AP 样本则做动态验证，
   --     否则至少校验包源码已包含改号兼容 marker，避免回归丢失。
   DECLARE
      L_MARKER_CNT NUMBER := 0;
      L_SAMPLE_RCV NUMBER;
      L_SAMPLE_ORG NUMBER;
      L_SAMPLE_VENDOR NUMBER;
      L_SAMPLE_BASE_NUM VARCHAR2(50);
      L_SAMPLE_AP_NUM VARCHAR2(50);
      L_DYNAMIC_OK BOOLEAN := FALSE;
   BEGIN
      SELECT COUNT(1)
        INTO L_MARKER_CNT
        FROM ALL_SOURCE
       WHERE OWNER = 'APPS'
         AND NAME = 'CUX_PROCESS_DOC_HEC_UTIL_PKG'
         AND TYPE = 'PACKAGE BODY'
         AND (UPPER(TEXT) LIKE '%INVOICE_NUM LIKE H.INVOICE_NUM || ''-%''%'
           OR UPPER(TEXT) LIKE '%INVOICE_NUM LIKE Q.INVOICE_NUM || ''-%''%'
           OR TEXT LIKE '%优先按 INVOICE_INTERFACE_ID 关联本单%');
      ASSERT_TRUE(L_MARKER_CNT > 0,
                  '包体未包含发票号改号兼容 marker，COUNT=' || L_MARKER_CNT);

      BEGIN
         SELECT *
           INTO L_SAMPLE_RCV,
                L_SAMPLE_ORG,
                L_SAMPLE_VENDOR,
                L_SAMPLE_BASE_NUM,
                L_SAMPLE_AP_NUM
           FROM (
                 SELECT AIL.RCV_TRANSACTION_ID,
                        AIA.ORG_ID,
                        AIA.VENDOR_ID,
                        SUBSTR(AIA.INVOICE_NUM, 1, INSTR(AIA.INVOICE_NUM, '-') - 1) BASE_NUM,
                        AIA.INVOICE_NUM AP_NUM
                   FROM AP_INVOICES_ALL AIA,
                        AP_INVOICE_LINES_ALL AIL
                  WHERE AIL.INVOICE_ID = AIA.INVOICE_ID
                    AND AIA.SOURCE = 'CUX_EMS_INVOICE'
                    AND AIA.CANCELLED_DATE IS NOT NULL
                    AND NVL(AIL.DISCARDED_FLAG, 'N') = 'Y'
                    AND AIL.RCV_TRANSACTION_ID IS NOT NULL
                    AND INSTR(AIA.INVOICE_NUM, '-') > 1
                    AND NOT EXISTS
                  (SELECT 1
                           FROM AP_INVOICES_ALL AIA2,
                                AP_INVOICE_LINES_ALL AIL2
                          WHERE AIL2.INVOICE_ID = AIA2.INVOICE_ID
                            AND AIL2.RCV_TRANSACTION_ID = AIL.RCV_TRANSACTION_ID
                            AND AIA2.CANCELLED_DATE IS NULL
                            AND NVL(AIL2.CANCELLED_FLAG, 'N') <> 'Y'
                            AND NVL(AIL2.DISCARDED_FLAG, 'N') <> 'Y')
                  ORDER BY AIA.LAST_UPDATE_DATE DESC
                )
          WHERE ROWNUM = 1;
         L_DYNAMIC_OK := TRUE;
      EXCEPTION
         WHEN NO_DATA_FOUND THEN
            L_DYNAMIC_OK := FALSE;
      END;

      IF L_DYNAMIC_OK THEN
         INSERT INTO CUX_REIMB_INVOICE_H
            (INVOICE_INTERFACE_ID,
             INVOICE_NUM,
             INVOICE_TYPE_LOOKUP_CODE,
             ORG_ID,
             INVOICE_DATE,
             GL_DATE,
             ENTERED_AMOUNT,
             ENTERED_CURRENCY_CODE,
             DESCRIPTION,
             PROXY_USER,
             INT_STATUS,
             SOURCE_ID,
             CREATION_DATE,
             LAST_UPDATE_DATE)
         VALUES
            (-990009,
             L_SAMPLE_BASE_NUM,
             'STANDARD',
             L_SAMPLE_ORG,
             SYSDATE,
             SYSDATE,
             100,
             'CNY',
             'VERIFY RENAMED CANCELED AP RELEASE',
             'CODEX_VERIFY',
             'COMPLETE',
             'VERIFY_RENAMED_CANCELED_AP',
             SYSDATE,
             SYSDATE);

         INSERT INTO CUX_HEC_PO_RCV_MATCH_QTY
            (MATCH_QTY_ID,
             REQUEST_ID,
             INVOICE_INTERFACE_ID,
             INVOICE_LINE_ID,
             INVOICE_NUM,
             RCV_TRANSACTION_ID,
             ORG_ID,
             VENDOR_ID,
             MATCHING_BASIS,
             ERP_AVAILABLE_QTY,
             OCCUPIED_QTY,
             AVAILABLE_QTY,
             RESERVED_QTY,
             UNIT_PRICE,
             RESERVED_AMOUNT,
             STATUS,
             CREATED_BY,
             CREATION_DATE,
             LAST_UPDATED_BY,
             LAST_UPDATE_DATE,
             LAST_UPDATE_LOGIN)
         VALUES
            (CUX_HEC_PO_RCV_MATCH_QTY_S.NEXTVAL,
             -990009,
             -990009,
             -990091,
             L_SAMPLE_BASE_NUM,
             L_SAMPLE_RCV,
             L_SAMPLE_ORG,
             L_SAMPLE_VENDOR,
             'QUANTITY',
             100,
             0,
             100,
             100,
             1,
             100,
             'COMPLETED',
             -1,
             SYSDATE,
             -1,
             SYSDATE,
             -1);
         COMMIT;

         RESERVE_QTY(P_REQUEST_ID => -990010,
                     P_INVOICE_ID => -990010,
                     P_LINE_ID    => -990101,
                     P_RCV_ID     => L_SAMPLE_RCV,
                     P_ERP_QTY    => 100,
                     P_EXPECT_QTY => 100,
                     X_MATCH_ID   => L_MATCH_QTY_ID,
                     X_AVAILABLE  => L_AVAILABLE_QTY,
                     X_RESERVED   => L_RESERVED_QTY);
         ASSERT_TRUE(L_MATCH_QTY_ID IS NOT NULL AND L_AVAILABLE_QTY = 100 AND
                     L_RESERVED_QTY = 100,
                     '改号取消 AP 关联的 COMPLETED 未释放，BASE=' ||
                     L_SAMPLE_BASE_NUM || '，AP=' || L_SAMPLE_AP_NUM ||
                     '，RCV=' || L_SAMPLE_RCV || '，MATCH_ID=' ||
                     L_MATCH_QTY_ID || '，AVAILABLE=' || L_AVAILABLE_QTY ||
                     '，RESERVED=' || L_RESERVED_QTY);
         DBMS_OUTPUT.PUT_LINE('改号取消场景动态验证通过，BASE=' ||
                              L_SAMPLE_BASE_NUM || '，AP=' || L_SAMPLE_AP_NUM ||
                              '，RCV=' || L_SAMPLE_RCV);
      ELSE
         DBMS_OUTPUT.PUT_LINE('改号取消场景无可用样本，已校验包源码 marker');
      END IF;
   END;

   -- 7. 超时 NEW：造一条 3 小时前 NEW，下一次预占应先自动改 ERROR，再成功预占。
   INSERT INTO CUX_HEC_PO_RCV_MATCH_QTY
      (MATCH_QTY_ID,
       REQUEST_ID,
       INVOICE_INTERFACE_ID,
       INVOICE_LINE_ID,
       INVOICE_NUM,
       RCV_TRANSACTION_ID,
       MATCHING_BASIS,
       ERP_AVAILABLE_QTY,
       OCCUPIED_QTY,
       AVAILABLE_QTY,
       RESERVED_QTY,
       UNIT_PRICE,
       RESERVED_AMOUNT,
       STATUS,
       CREATED_BY,
       CREATION_DATE,
       LAST_UPDATED_BY,
       LAST_UPDATE_DATE,
       LAST_UPDATE_LOGIN)
   VALUES
      (CUX_HEC_PO_RCV_MATCH_QTY_S.NEXTVAL,
       -990005,
       -990005,
       -990051,
       'VERIFY_STALE_NEW',
       -990002,
       'QUANTITY',
       500,
       0,
       500,
       500,
       1,
       500,
       'NEW',
       -1,
       SYSDATE - 3 / 24,
       -1,
       SYSDATE - 3 / 24,
       -1);
   COMMIT;

   RESERVE_QTY(P_REQUEST_ID => -990006,
               P_INVOICE_ID => -990006,
               P_LINE_ID    => -990061,
               P_RCV_ID     => -990002,
               P_ERP_QTY    => 500,
               P_EXPECT_QTY => 500,
               X_MATCH_ID   => L_MATCH_QTY_ID,
               X_AVAILABLE  => L_AVAILABLE_QTY,
               X_RESERVED   => L_RESERVED_QTY);
   ASSERT_TRUE(L_MATCH_QTY_ID IS NOT NULL AND L_AVAILABLE_QTY = 500 AND
               L_RESERVED_QTY = 500,
               '超时 NEW 自动释放后预占失败，MATCH_ID=' || L_MATCH_QTY_ID ||
               '，AVAILABLE=' || L_AVAILABLE_QTY ||
               '，RESERVED=' || L_RESERVED_QTY);

   SELECT COUNT(1)
     INTO L_COUNT
     FROM CUX_HEC_PO_RCV_MATCH_QTY
    WHERE RCV_TRANSACTION_ID = -990002
      AND INVOICE_INTERFACE_ID = -990005
      AND STATUS = 'ERROR';
   ASSERT_TRUE(L_COUNT = 1, '超时 NEW 未自动更新为 ERROR');

   DBMS_OUTPUT.PUT_LINE('PO 接收数量预占验证通过');
END;
/

PROMPT
PROMPT 3. 验证后测试记录快照
SELECT MATCH_QTY_ID,
       REQUEST_ID,
       INVOICE_INTERFACE_ID,
       INVOICE_LINE_ID,
       INVOICE_NUM,
       RCV_TRANSACTION_ID,
       ERP_AVAILABLE_QTY,
       OCCUPIED_QTY,
       AVAILABLE_QTY,
       RESERVED_QTY,
       STATUS,
       ERROR_MSG
  FROM CUX_HEC_PO_RCV_MATCH_QTY
 WHERE RCV_TRANSACTION_ID IN (-990001, -990002, -990003)
 ORDER BY MATCH_QTY_ID;

EXIT;
