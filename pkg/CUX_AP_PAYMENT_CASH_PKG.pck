CREATE OR REPLACE PACKAGE "APPS"."CUX_AP_PAYMENT_CASH_PKG" IS
  /*=============================================================================
    Program Name:   CUX_AP_PAYMENT_CASH_PKG
    Author      :   SIE
    Created     :   2016-09-28
    Purpose     :   付款现金流自动填充包
    Parameters  :   无
    Return      :   无
    Description :   根据 AP 付款单关联的发票头、发票行、分配行及费控接口表，
                    自动计算并拆分生成 CUX_CM_CASH 现金流量记录。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   -----------------------------------
    V1.0      2016-09-28   SIE               Creation
    V1.1      2026-08-27   echizen_hua       1. 预付款发票头为空时，从发票行/预付款接口行表 CUX_CHECKS_REQUEST_L
                                                提取真实业务部门 ATTRIBUTE2 与费用编码 ATTRIBUTE1；
                                             2. 4 类采购支付流程应付发票按应付接口行 CUX_REIMB_INVOICE_L
                                                成本中心字段 SEGMENT2 提取现金流事业部。
  =============================================================================*/

  /*=============================================================================
    Program Name:   MAIN
    Author      :   SIE
    Created     :   2016-09-28
    Purpose     :   付款现金流自动填充并发主程序
    Parameters  :
                 out    ERRBUF         -- 并发请求错误信息
                 out    RETCODE        -- 并发请求返回状态 (0成功, 1警告, 2错误)
                 in     P_ORG_ID       -- 业务实体 ID
                 in     P_CHECK_NUMBER -- 付款单号
    Return      :   无
    Description :   扫描未标识现金流的付款单，根据发票头或行级业务维度匹配现金流项目与事业部，
                    分摊金额写入 CUX_CM_CASH。
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   -----------------------------------
    V1.0      2016-09-28   SIE               Creation
    V1.1      2026-08-27   echizen_hua       支持预付款接口行真实部门与4类采购发票成本中心提取
  =============================================================================*/
  PROCEDURE MAIN(ERRBUF         OUT VARCHAR2,
                 RETCODE        OUT VARCHAR2,
                 P_ORG_ID       IN NUMBER,
                 P_CHECK_NUMBER IN VARCHAR2);

END CUX_AP_PAYMENT_CASH_PKG;
/

CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AP_PAYMENT_CASH_PKG" IS

  /*=============================================================================
    Program Name:   LOG
    Author      :   SIE
    Created     :   2016-09-28
    Purpose     :   输出并发请求日志
    Parameters  :
                 in     P_CONTENT      -- 日志内容
    Return      :   无
    Description :   封装 CUX_CONC_UTL.LOG_MSG 输出请求执行过程中的关键信息
    Update History
    Version    Date         Name             Description
    --------  ----------   ---------------   -----------------------------------
    V1.0      2016-09-28   SIE               Creation
  =============================================================================*/
  PROCEDURE LOG(P_CONTENT IN VARCHAR2) AS
  BEGIN
    -- 1. 调用通用并发请求日志工具输出日志信息
    CUX_CONC_UTL.LOG_MSG(P_CONTENT);
  END LOG;

  /*=============================================================================
    Program Name:   MAIN
    Author      :   SIE
    Created     :   2016-09-28
    Purpose     :   付款现金流自动填充并发主程序
    Parameters  :
                 out    ERRBUF         -- 并发请求错误信息
                 out    RETCODE        -- 并发请求返回状态 (0成功, 1警告, 2错误)
                 in     P_ORG_ID       -- 业务实体 ID
                 in     P_CHECK_NUMBER -- 付款单号
    Return      :   无
    Description :   按付款单驱动，逐笔拆分计算发票现金流并写入 CUX_CM_CASH。
  =============================================================================*/
  PROCEDURE MAIN(ERRBUF         OUT VARCHAR2,
                 RETCODE        OUT VARCHAR2,
                 P_ORG_ID       IN NUMBER,
                 P_CHECK_NUMBER IN VARCHAR2) IS

    -- 1. 游标定义：获取待处理的有效 AP 付款单
    CURSOR CUR_CHECK IS
      SELECT ACA.CHECK_ID,
             ACA.CHECK_NUMBER,
             ACA.DOC_SEQUENCE_VALUE,
             TO_CHAR(ACA.CHECK_DATE, 'YYYY-MM-DD') PAYMENT_DATE,
             ASP.VENDOR_NAME,
             ACA.AMOUNT PAYMENT_AMOUNT
        FROM AP_CHECKS_ALL ACA, AP_SUPPLIERS ASP
       WHERE 1 = 1
         AND ACA.STATUS_LOOKUP_CODE <> 'VOIDED' -- 排除已作废付款
         AND ASP.VENDOR_ID(+) = ACA.VENDOR_ID
         AND ACA.ORG_ID = NVL(P_ORG_ID, ACA.ORG_ID)
         AND ACA.CHECK_NUMBER = NVL(P_CHECK_NUMBER, ACA.CHECK_NUMBER)
         AND ACA.CHECK_DATE >= TO_DATE('2016-12-01', 'YYYY-MM-DD')
         AND NOT EXISTS (SELECT 1
                FROM CUX_CM_CASH CCC
               WHERE CCC.CHECK_ID = ACA.CHECK_ID);

    -- 2. 游标定义：获取付款关联发票的现金流基础明细数据
    CURSOR CUR_CASH(L_CHECK_ID IN NUMBER) IS
      SELECT T.ACCOUNTING_SUBJECT,
             T.BUSINESS_SUBJECT,
             T.PAYMENT_AMOUT,
             T.INVOICE_ID,
             T.ATTRIBUTE13,
             T.ATTRIBUTE14,
             T.INVOICE_NUM,
             T.INVOICE_AMOUNT,
             T.TAX_AMT,
             T.DIST_AMOUNT,
             T.HEC_EXPENSE_CODE,
             T.INVOICE_TYPE_LOOKUP_CODE
        FROM (
              -- 2.1 预付款发票分支：发票头为空时，从发票行/预付款接口行表提取真实业务部门与费用编码
              SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
                     NVL(AILA.ATTRIBUTE2, NVL(CRL.ATTRIBUTE2, GCC.SEGMENT2)) BUSINESS_SUBJECT,
                     AIP.AMOUNT PAYMENT_AMOUT,
                     AIA.INVOICE_ID,
                     AIA.INVOICE_NUM,
                     AIA.INVOICE_AMOUNT,
                     AIA.ATTRIBUTE13,
                     AIA.ATTRIBUTE14,
                     NVL(AILA.ATTRIBUTE1, CRL.ATTRIBUTE1) HEC_EXPENSE_CODE,
                     0 TAX_AMT,
                     AILA.AMOUNT DIST_AMOUNT,
                     AIA.INVOICE_TYPE_LOOKUP_CODE
                FROM AP_INVOICE_PAYMENTS_ALL AIP,
                     AP_INVOICES_ALL         AIA,
                     AP_INVOICE_LINES_ALL    AILA,
                     GL_CODE_COMBINATIONS    GCC,
                     CUX_CHECKS_REQUEST_H    CRH,
                     CUX_CHECKS_REQUEST_L    CRL
               WHERE AIP.CHECK_ID = L_CHECK_ID
                 AND AIA.INVOICE_ID = AIP.INVOICE_ID
                 AND AIA.INVOICE_ID = AILA.INVOICE_ID
                 AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX'
                 AND GCC.SEGMENT3 <> '22210101'
                 AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                 AND AILA.DEFAULT_DIST_CCID = GCC.CODE_COMBINATION_ID
                 AND AILA.AMOUNT <> 0
                 -- 关联预付款接口头与明细行
                 AND CRH.EMS_CHECK_NUM(+) = AIA.INVOICE_NUM
                 AND CRH.CHECK_REQUEST_ID = CRL.CHECK_REQUEST_ID(+)
                 AND CRL.AMOUNT(+) = AILA.AMOUNT
                 AND NVL(TRIM(CRL.ATTRIBUTE1(+)), '#') = NVL(TRIM(AILA.ATTRIBUTE1), '#')
              UNION ALL
              -- 2.2 非预付款应付发票分支：4类采购支付流程按应付发票接口行 CUX_REIMB_INVOICE_L 成本中心 SEGMENT2 更新
              SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
                     CASE
                       WHEN CRIH.ATTRIBUTE1 IN (
                         '对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）',
                         '对公支付单-OEM采购流程(包括进口)',
                         '对公支付单-模具采购流程(包括进口)',
                         '对公支付单-推广物料采购流程'
                       ) THEN
                         NVL(CRIL.SEGMENT2, GCC.SEGMENT2) -- 4类采购单据优先取接口行成本中心 SEGMENT2
                       ELSE
                         GCC.SEGMENT2                     -- 其他常规单据保持原分配行部门
                     END BUSINESS_SUBJECT,
                     AIP.AMOUNT PAYMENT_AMOUT,
                     AIA.INVOICE_ID,
                     AIA.INVOICE_NUM,
                     AIA.INVOICE_AMOUNT,
                     AIA.ATTRIBUTE13,
                     AIA.ATTRIBUTE14,
                     CRIL.ATTRIBUTE1 HEC_EXPENSE_CODE,
                     SUM(ZL.TAX_AMT) TAX_AMT,
                     SUM(AIDA.AMOUNT) DIST_AMOUNT,
                     AIA.INVOICE_TYPE_LOOKUP_CODE
                FROM AP_INVOICE_PAYMENTS_ALL      AIP,
                     AP_INVOICES_ALL              AIA,
                     AP_INVOICE_LINES_ALL         AILA,
                     AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
                     GL_CODE_COMBINATIONS         GCC,
                     ZX_LINES                     ZL,
                     CUX_REIMB_INVOICE_H          CRIH,
                     CUX_REIMB_INVOICE_L          CRIL
               WHERE AIP.CHECK_ID = L_CHECK_ID
                 AND AIA.INVOICE_ID = AIP.INVOICE_ID
                 AND AIA.INVOICE_ID = AIDA.INVOICE_ID
                 AND AIA.INVOICE_ID = AILA.INVOICE_ID
                 AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX'
                 AND GCC.SEGMENT3 <> '22210101'
                 AND AIA.INVOICE_TYPE_LOOKUP_CODE <> 'PREPAYMENT'
                 AND AILA.LINE_TYPE_LOOKUP_CODE <> 'PREPAY'
                 AND AIDA.INVOICE_LINE_NUMBER = AILA.LINE_NUMBER
                 AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
                 AND AILA.AMOUNT <> 0
                 AND AILA.INVOICE_ID = ZL.TRX_ID(+)
                 AND AILA.LINE_NUMBER = ZL.TRX_LINE_ID(+)
                 AND NVL(ZL.CANCEL_FLAG(+), 'N') = 'N'
                 -- 关联应付发票接口行与头表
                 AND TO_CHAR(CRIL.INVOICE_INTERFACE_ID(+)) = AILA.ATTRIBUTE11
                 AND TO_CHAR(CRIL.INVOICE_LINE_ID(+)) = AILA.ATTRIBUTE12
                 AND CRIL.INVOICE_INTERFACE_ID = CRIH.INVOICE_INTERFACE_ID(+)
               GROUP BY GCC.SEGMENT3,
                        CASE
                          WHEN CRIH.ATTRIBUTE1 IN (
                            '对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）',
                            '对公支付单-OEM采购流程(包括进口)',
                            '对公支付单-模具采购流程(包括进口)',
                            '对公支付单-推广物料采购流程'
                          ) THEN
                            NVL(CRIL.SEGMENT2, GCC.SEGMENT2)
                          ELSE
                            GCC.SEGMENT2
                        END,
                        AIP.AMOUNT,
                        AIA.INVOICE_ID,
                        AIA.INVOICE_NUM,
                        AIA.INVOICE_AMOUNT,
                        AIA.ATTRIBUTE13,
                        AIA.ATTRIBUTE14,
                        CRIL.ATTRIBUTE1,
                        AIA.INVOICE_TYPE_LOOKUP_CODE) T
       ORDER BY T.INVOICE_ID, T.ACCOUNTING_SUBJECT, T.BUSINESS_SUBJECT;

    -- 3. 游标定义：汇总临时表中计算完成的现金流项目与事业部金额
    CURSOR CUR_INSERT(L_CHECK_ID IN NUMBER) IS
      SELECT CCT.CASH_NUMBER, CCT.BUSINESS_ORG, SUM(CCT.AMOUNT) AMOUNT
        FROM CUX_CASH_TEMP CCT
       WHERE CCT.CHECK_ID = L_CHECK_ID
       GROUP BY CCT.CASH_NUMBER, CCT.BUSINESS_ORG;

    -- 4. 游标定义：输出插入结果用于日志打印
    CURSOR CUR_OUTPUT(L_CHECK_ID IN NUMBER) IS
      SELECT CCT.CASH_NUMBER, CCT.BUSINESS_ORG, SUM(CCT.AMOUNT) AMOUNT
        FROM CUX_CASH_TEMP CCT
       WHERE CCT.CHECK_ID = L_CHECK_ID
       GROUP BY CCT.CASH_NUMBER, CCT.BUSINESS_ORG;

    V_INVOICE_ID     NUMBER := '-9999';
    V_INFO_ID        NUMBER;
    V_CASH_ID        NUMBER;
    V_PAYMENT_AMOUNT NUMBER; -- 付款金额
    V_CASH_AMOUNT    NUMBER; -- 现金流量金额
    V_SUM_AMOUNT     NUMBER := 0;
    V_BUSINESS_CASH  VARCHAR2(100); -- 现金流事业部
    V_CASH_NUMBER    VARCHAR2(100); -- 现金流量项目
    V_ERROR_COUNT    NUMBER;
    V_FLAG           NUMBER := 0;
    V_TAX_AMOUNT     NUMBER;
  BEGIN
    RETCODE := 0;

    -- 5. 循环处理待标识现金流的付款单据
    FOR REC_CHECK IN CUR_CHECK LOOP
      V_ERROR_COUNT := 0;
      V_SUM_AMOUNT  := 0;
      
      -- 5.1 记录当前付款单关键日志信息
      LOG('付款单号:' || REC_CHECK.CHECK_NUMBER || ',凭证编号:' ||
          REC_CHECK.DOC_SEQUENCE_VALUE || ',供应商:' || REC_CHECK.VENDOR_NAME ||
          ',付款日期:' || REC_CHECK.PAYMENT_DATE || ',付款金额:' ||
          REC_CHECK.PAYMENT_AMOUNT);
      LOG('开始----------------');

      -- 5.2 发票头快捷通道：检查发票头是否已有唯一确定的现金流与事业部
      BEGIN
        SELECT AIA.ATTRIBUTE13, AIA.ATTRIBUTE14
          INTO V_BUSINESS_CASH, V_CASH_NUMBER
          FROM AP_INVOICE_PAYMENTS_ALL AIP,
               AP_INVOICES_ALL         AIA,
               AP_CHECKS_ALL           ACA
         WHERE AIP.INVOICE_ID = AIA.INVOICE_ID
           AND AIP.CHECK_ID = ACA.CHECK_ID
           AND ACA.CHECK_ID = REC_CHECK.CHECK_ID;
      EXCEPTION
        WHEN OTHERS THEN
          V_BUSINESS_CASH := NULL;
          V_CASH_NUMBER   := NULL;
      END;

      -- 5.3 发票头部有维护现金流量项和事业部则直接取发票维护的事业部和计划项
      IF V_BUSINESS_CASH IS NOT NULL AND V_CASH_NUMBER IS NOT NULL THEN
        FOR DATA IN (SELECT *
                       FROM AP_INVOICE_PAYMENTS_ALL AIP
                      WHERE AIP.CHECK_ID = REC_CHECK.CHECK_ID) LOOP
          SELECT CUX_CM_CASH_S.NEXTVAL INTO V_CASH_ID FROM SYS.DUAL;
          INSERT INTO CUX_CM_CASH
            (CM_CASH_ID,
             CHECK_ID,
             CASH_NUMBER,
             BUSINESS_ORG,
             AMOUNT,
             CREATION_DATE,
             CREATED_BY,
             LAST_UPDATE_DATE,
             LAST_UPDATED_BY,
             LAST_UPDATE_LOGIN)
          VALUES
            (V_CASH_ID,
             REC_CHECK.CHECK_ID,
             V_CASH_NUMBER,
             V_BUSINESS_CASH,
             DATA.AMOUNT,
             SYSDATE,
             FND_GLOBAL.USER_ID,
             SYSDATE,
             FND_GLOBAL.USER_ID,
             FND_GLOBAL.USER_ID);
          LOG('现金流量:' || V_CASH_NUMBER || ',事业部:' || V_BUSINESS_CASH ||
              ',金额:' || DATA.AMOUNT);
        END LOOP;
        COMMIT;
        CONTINUE; -- 继续下一次付款处理
      END IF;

      -- 5.4 发票头无值或多发票付款：逐行从发票行/接口行计算现金流明细
      FOR REC_CASH IN CUR_CASH(REC_CHECK.CHECK_ID) LOOP
        BEGIN
          -- 5.4.1 发票切换时消除尾差
          IF REC_CASH.INVOICE_ID <> V_INVOICE_ID THEN
            UPDATE CUX_CASH_TEMP
               SET AMOUNT = AMOUNT + (V_PAYMENT_AMOUNT - V_SUM_AMOUNT)
             WHERE INFO_ID = V_INFO_ID;

            COMMIT;
            V_SUM_AMOUNT     := 0;
            V_FLAG           := 0;
            V_TAX_AMOUNT     := 0;
            V_INFO_ID        := NULL;
            V_INVOICE_ID     := NULL;
            V_PAYMENT_AMOUNT := NULL;
          END IF;

          -- 5.4.2 现金流项目匹配：预付款或应付发票按费用编码与科目精准匹配
          IF REC_CASH.ATTRIBUTE14 IS NULL THEN
            BEGIN
              IF REC_CASH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' AND REC_CASH.HEC_EXPENSE_CODE IS NOT NULL THEN
                -- 预付款发票按：科目 + 费用编码 精确匹配
                SELECT CAC.CASH_NUMBER
                  INTO V_CASH_NUMBER
                  FROM CUX_ACCOUNT_CASH_RELATION CAC
                 WHERE CAC.ACCOUNTING_SUBJECT = REC_CASH.ACCOUNTING_SUBJECT
                   AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_CASH.HEC_EXPENSE_CODE);
              ELSIF REC_CASH.HEC_EXPENSE_CODE IS NOT NULL THEN
                -- 应付发票：优先按 科目 + 费用编码 匹配；未匹配时回退到纯科目
                BEGIN
                  SELECT CAC.CASH_NUMBER
                    INTO V_CASH_NUMBER
                    FROM CUX_ACCOUNT_CASH_RELATION CAC
                   WHERE CAC.ACCOUNTING_SUBJECT = REC_CASH.ACCOUNTING_SUBJECT
                     AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_CASH.HEC_EXPENSE_CODE);
                EXCEPTION
                  WHEN NO_DATA_FOUND THEN
                    SELECT CAC.CASH_NUMBER
                      INTO V_CASH_NUMBER
                      FROM CUX_ACCOUNT_CASH_RELATION CAC
                     WHERE CAC.ACCOUNTING_SUBJECT = REC_CASH.ACCOUNTING_SUBJECT
                       AND CAC.ATTRIBUTE1 IS NULL;
                END;
              ELSE
                -- 默认按会计科目匹配
                SELECT CAC.CASH_NUMBER
                  INTO V_CASH_NUMBER
                  FROM CUX_ACCOUNT_CASH_RELATION CAC
                 WHERE CAC.ACCOUNTING_SUBJECT = REC_CASH.ACCOUNTING_SUBJECT;
              END IF;
            EXCEPTION
              WHEN OTHERS THEN
                LOG('对应的发票编号：' || REC_CASH.INVOICE_NUM ||
                    ',ID:' || REC_CASH.INVOICE_ID ||
                    ',会计科目:' || REC_CASH.ACCOUNTING_SUBJECT ||
                    ',费用类型:' || NVL(REC_CASH.HEC_EXPENSE_CODE, '无') ||
                    ' 没有维护对应的现金流项目');
                V_ERROR_COUNT := V_ERROR_COUNT + 1;
                RETCODE       := 1;
                V_FLAG        := 1;
            END;
          ELSE
            V_CASH_NUMBER := REC_CASH.ATTRIBUTE14;
          END IF;

          -- 5.4.3 现金流事业部匹配：根据提取出的真实部门段/成本中心匹配事业部
          IF REC_CASH.ATTRIBUTE13 IS NULL THEN
            BEGIN
              SELECT CBC.BUSINESS_CASH
                INTO V_BUSINESS_CASH
                FROM CUX_BUSINESS_CASH_RELATION CBC
               WHERE CBC.BUSINESS_SUBJECT = REC_CASH.BUSINESS_SUBJECT;
            EXCEPTION
              WHEN OTHERS THEN
                LOG('对应的发票编号：' || REC_CASH.INVOICE_NUM ||
                    ',ID:' || REC_CASH.INVOICE_ID ||
                    ',COA/成本中心事业部:' || REC_CASH.BUSINESS_SUBJECT ||
                    ' 没有维护对应的现金流项事业部');
                V_ERROR_COUNT := V_ERROR_COUNT + 1;
                RETCODE       := 1;
                V_FLAG        := 1;
            END;
          ELSE
            V_BUSINESS_CASH := REC_CASH.ATTRIBUTE13;
          END IF;

          -- 5.4.4 校验通过后计算分摊金额并写入临时表
          IF V_FLAG = 0 THEN
            BEGIN
              -- 计算发票中分配行科目是22210101对应的税额
              SELECT NVL(SUM(AIDA.AMOUNT), 0)
                INTO V_TAX_AMOUNT
                FROM AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
                     GL_CODE_COMBINATIONS         GCC
               WHERE AIDA.LINE_TYPE_LOOKUP_CODE = 'ITEM'
                 AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
                 AND GCC.SEGMENT3 = '22210101'
                 AND AIDA.INVOICE_ID = REC_CASH.INVOICE_ID;
            EXCEPTION
              WHEN OTHERS THEN
                V_TAX_AMOUNT := 0;
            END;

            -- 插入现金流项临时表
            SELECT CUX_CASH_TEMP_S.NEXTVAL INTO V_INFO_ID FROM DUAL;
            -- 现金流量金额S1 = 分配行金额 + 税详细信息税额
            V_CASH_AMOUNT := REC_CASH.DIST_AMOUNT + NVL(REC_CASH.TAX_AMT, 0);
            -- 加上分配行项目的税额V1, 再按比例 * 付款金额
            V_CASH_AMOUNT := ROUND(((V_CASH_AMOUNT +
                                   (V_CASH_AMOUNT / (REC_CASH.INVOICE_AMOUNT - V_TAX_AMOUNT) * V_TAX_AMOUNT)) /
                                   REC_CASH.INVOICE_AMOUNT) * REC_CASH.PAYMENT_AMOUT,
                                   2);
            -- 付款金额
            V_PAYMENT_AMOUNT := REC_CASH.PAYMENT_AMOUT;

            -- 插入临时表
            INSERT INTO CUX_CASH_TEMP
              (INFO_ID,
               CHECK_ID,
               INVOICE_ID,
               CASH_NUMBER,
               BUSINESS_ORG,
               AMOUNT)
            VALUES
              (V_INFO_ID,
               REC_CHECK.CHECK_ID,
               REC_CASH.INVOICE_ID,
               V_CASH_NUMBER,
               V_BUSINESS_CASH,
               V_CASH_AMOUNT);
            V_SUM_AMOUNT := V_SUM_AMOUNT + V_CASH_AMOUNT;
          END IF;

        EXCEPTION
          WHEN OTHERS THEN
            V_ERROR_COUNT := V_ERROR_COUNT + 1;
            LOG(SQLERRM);
            ROLLBACK;
            RETCODE := 1;
        END;
        V_INVOICE_ID := REC_CASH.INVOICE_ID;
      END LOOP;

      -- 5.5 异常与消除尾差处理
      IF V_ERROR_COUNT > 0 THEN
        DELETE FROM CUX_CASH_TEMP WHERE CHECK_ID = REC_CHECK.CHECK_ID;
        COMMIT;
      ELSE
        -- 最后一条记录消除尾差处理
        UPDATE CUX_CASH_TEMP
           SET AMOUNT = AMOUNT + (V_PAYMENT_AMOUNT - V_SUM_AMOUNT)
         WHERE INFO_ID = V_INFO_ID;
        COMMIT;

        -- 5.6 插入正式现金流量表 CUX_CM_CASH
        BEGIN
          FOR REC_INSERT IN CUR_INSERT(REC_CHECK.CHECK_ID) LOOP
            SELECT CUX_CM_CASH_S.NEXTVAL INTO V_CASH_ID FROM SYS.DUAL;

            INSERT INTO CUX_CM_CASH
              (CM_CASH_ID,
               CHECK_ID,
               CASH_NUMBER,
               BUSINESS_ORG,
               AMOUNT,
               CREATION_DATE,
               CREATED_BY,
               LAST_UPDATE_DATE,
               LAST_UPDATED_BY,
               LAST_UPDATE_LOGIN)
            VALUES
              (V_CASH_ID,
               REC_CHECK.CHECK_ID,
               REC_INSERT.CASH_NUMBER,
               REC_INSERT.BUSINESS_ORG,
               REC_INSERT.AMOUNT,
               SYSDATE,
               FND_GLOBAL.USER_ID,
               SYSDATE,
               FND_GLOBAL.USER_ID,
               FND_GLOBAL.USER_ID);
          END LOOP;
          COMMIT;

          -- 5.7 输出插入的现金流量项日志
          FOR REC_OUTPUT IN CUR_OUTPUT(REC_CHECK.CHECK_ID) LOOP
            LOG('现金流量:' || REC_OUTPUT.CASH_NUMBER || ',事业部:' ||
                REC_OUTPUT.BUSINESS_ORG || ',金额:' || REC_OUTPUT.AMOUNT);
          END LOOP;
        EXCEPTION
          WHEN OTHERS THEN
            ROLLBACK;
            RETCODE := 1;
            LOG('插入现金流量项目失败,' || SQLERRM);
            DELETE FROM CUX_CASH_TEMP WHERE CHECK_ID = REC_CHECK.CHECK_ID;
            COMMIT;
        END;
      END IF;
      LOG('结束----------------');
    END LOOP;

  EXCEPTION
    WHEN OTHERS THEN
      RETCODE := 2;
      ERRBUF  := SQLERRM;
      ROLLBACK;
  END MAIN;

END CUX_AP_PAYMENT_CASH_PKG;
/
