
  CREATE OR REPLACE PACKAGE "APPS"."CUX_AP_PAYMENT_CASH_PKG" IS
  /*==================================================
  Copyright (C) Hand Enterprise Solutions Co.,Ltd.
             AllRights Reserved
  ==================================================*/
  /*==================================================
  Program Name:
      cux_ap_payment_cash_pkg
  Description:
      付款现金流自动填充

  History:
      1.00  2016-09-28  SIE  Creation
  ==================================================*/

  /*==================================================
  Procedure Name :
      main
  Description:
      主程序
  Argument:
  History:
      1.00  2016-09-28  SIE  Creation
  ==================================================*/
  PROCEDURE main(errbuf         OUT VARCHAR2
                ,retcode        OUT VARCHAR2
                ,p_org_id       IN NUMBER
                ,p_check_number IN VARCHAR2);

END cux_ap_payment_cash_pkg;
/


  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_AP_PAYMENT_CASH_PKG" IS
  PROCEDURE LOG(P_CONTENT IN VARCHAR2) AS
  BEGIN
    CUX_CONC_UTL.LOG_MSG(P_CONTENT);
  END;

  PROCEDURE MAIN(ERRBUF         OUT VARCHAR2,
                 RETCODE        OUT VARCHAR2,
                 P_ORG_ID       IN NUMBER,
                 P_CHECK_NUMBER IN VARCHAR2) IS
    CURSOR CUR_CHECK IS
      SELECT ACA.CHECK_ID,
             ACA.CHECK_NUMBER,
             ACA.DOC_SEQUENCE_VALUE,
             TO_CHAR(ACA.CHECK_DATE, 'YYYY-MM-DD') PAYMENT_DATE,
             ASP.VENDOR_NAME,
             ACA.AMOUNT PAYMENT_AMOUNT
        FROM AP_CHECKS_ALL ACA, AP_SUPPLIERS ASP
       WHERE 1=1
         AND  ACA.STATUS_LOOKUP_CODE <> 'VOIDED' --不是失效
         AND ASP.VENDOR_ID(+) = ACA.VENDOR_ID
         AND ACA.ORG_ID = NVL(P_ORG_ID, ACA.ORG_ID)
         AND ACA.CHECK_NUMBER = NVL(P_CHECK_NUMBER, ACA.CHECK_NUMBER)
         AND ACA.CHECK_DATE >= TO_DATE('2016-12-01', 'yyyy-mm-dd')
         AND NOT EXISTS (SELECT 1
                FROM CUX_CM_CASH CCC
               WHERE CCC.CHECK_ID = ACA.CHECK_ID);

    CURSOR CUR_CASH(L_CHECK_ID IN NUMBER) IS
      SELECT T.ACCOUNTING_SUBJECT,
             T.BUSINESS_SUBJECT,
             T.PAYMENT_AMOUT --付款金额
            ,
             T.INVOICE_ID,
             T.ATTRIBUTE13 --现金流量事业部
            ,
              T.ATTRIBUTE14 --现金流项目
             ,
              T.HEC_EXPENSE_CODE --费控费用类型编码
             ,
               T.INVOICE_NUM,
               T.INVOICE_AMOUNT,
               T.TAX_AMT,
              T.DIST_AMOUNT,
              T.INVOICE_TYPE_LOOKUP_CODE
         FROM (SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
                      AILA.ATTRIBUTE2 BUSINESS_SUBJECT,
                      AIP.AMOUNT PAYMENT_AMOUT --付款金额
                    ,
                     AIA.INVOICE_ID,
                     AIA.INVOICE_NUM,
                      AIA.INVOICE_AMOUNT,
                       AIA.ATTRIBUTE13,
                       AIA.ATTRIBUTE14,
                       AILA.ATTRIBUTE1 HEC_EXPENSE_CODE,
                       0 TAX_AMT,
                       AILA.AMOUNT DIST_AMOUNT,
                       AIA.INVOICE_TYPE_LOOKUP_CODE
                  FROM AP_INVOICE_PAYMENTS_ALL      AIP,
                       AP_INVOICES_ALL              AIA,
                       AP_INVOICE_LINES_ALL         AILA,
                       GL_CODE_COMBINATIONS         GCC
                 WHERE AIP.CHECK_ID = L_CHECK_ID
                  AND AIA.INVOICE_ID = AIP.INVOICE_ID
                  AND AIA.INVOICE_ID = AILA.INVOICE_ID
                  AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX' --排除税项
                  AND GCC.SEGMENT3 <> '22210101' --排除税科目分配行
                  AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' --预付款发票
                   AND AILA.DEFAULT_DIST_CCID = GCC.CODE_COMBINATION_ID
                   AND EXISTS
                 (SELECT 1
                          FROM CUX_CHECKS_REQUEST_H CRH,
                               CUX_CHECKS_REQUEST_L CRL
                         WHERE CRH.CHECK_REQUEST_ID = CRL.CHECK_REQUEST_ID
                           AND CRH.EMS_CHECK_NUM = AIA.INVOICE_NUM
                           AND CRL.AMOUNT = AILA.AMOUNT
                           AND NVL(TRIM(CRL.ATTRIBUTE1), '#') =
                               NVL(TRIM(AILA.ATTRIBUTE1), '#'))
               --    AND AIA.INVOICE_AMOUNT > 0
                   AND aila.amount<>0  --add by sery 20170605 排除汇总项是0的
                UNION ALL
                SELECT GCC.SEGMENT3 ACCOUNTING_SUBJECT,
                      GCC.SEGMENT2 BUSINESS_SUBJECT,
                     AIP.AMOUNT PAYMENT_AMOUT --付款金额
                    ,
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
                      CUX_REIMB_INVOICE_L          CRIL,
                      GL_CODE_COMBINATIONS         GCC,
                      ZX_LINES                     ZL
               WHERE AIP.CHECK_ID = L_CHECK_ID
                 AND AIA.INVOICE_ID = AIP.INVOICE_ID
                 AND AIA.INVOICE_ID = AIDA.INVOICE_ID
                 AND AIA.INVOICE_ID = AILA.INVOICE_ID
                 AND AILA.LINE_TYPE_LOOKUP_CODE <> 'TAX' --排除税项
                 AND GCC.SEGMENT3 <> '22210101' --排除税科目分配行
                 AND AIA.INVOICE_TYPE_LOOKUP_CODE <> 'PREPAYMENT' --非预付款发票
                  AND AILA.LINE_TYPE_LOOKUP_CODE <> 'PREPAY' --排除项目是预付款的
                  AND AIDA.INVOICE_LINE_NUMBER = AILA.LINE_NUMBER
                  AND AIDA.DIST_CODE_COMBINATION_ID = GCC.CODE_COMBINATION_ID
                  AND TO_CHAR(CRIL.INVOICE_INTERFACE_ID(+)) = AILA.ATTRIBUTE11
                  AND TO_CHAR(CRIL.INVOICE_LINE_ID(+)) = AILA.ATTRIBUTE12
               ---   AND AIA.INVOICE_AMOUNT > 0
                  AND aila.amount<>0  --add by sery 20170605 排除汇总项是0的
                 AND AILA.INVOICE_ID = ZL.TRX_ID(+)
                 AND AILA.LINE_NUMBER = ZL.TRX_LINE_ID(+)
                 AND nvl(zl.cancel_flag(+),'N')='N' --add by sery 20170605
               GROUP BY GCC.SEGMENT3,
                        GCC.SEGMENT2,
                        AIP.AMOUNT,
                         AIA.INVOICE_ID,
                         AIA.INVOICE_NUM,
                          AIA.INVOICE_AMOUNT,
                          AIA.ATTRIBUTE13,
                          AIA.ATTRIBUTE14,
                          CRIL.ATTRIBUTE1,
                          AIA.INVOICE_TYPE_LOOKUP_CODE) T
       --WHERE T.DIST_AMOUNT<>0 --add by sery 20170605 排除汇总项是0的
       ORDER BY T.INVOICE_ID, T.ACCOUNTING_SUBJECT, T.BUSINESS_SUBJECT;

    CURSOR CUR_INSERT(L_CHECK_ID IN NUMBER) IS

      SELECT CCT.CASH_NUMBER, CCT.BUSINESS_ORG, SUM(CCT.AMOUNT) AMOUNT
        FROM CUX_CASH_TEMP CCT
       WHERE CCT.CHECK_ID = L_CHECK_ID
       GROUP BY CCT.CASH_NUMBER, CCT.BUSINESS_ORG;

    CURSOR CUR_OUTPUT(L_CHECK_ID IN NUMBER) IS
      SELECT CCT.CASH_NUMBER, CCT.BUSINESS_ORG, SUM(CCT.AMOUNT) AMOUNT
        FROM CUX_CASH_TEMP CCT
       WHERE CCT.CHECK_ID = L_CHECK_ID
       GROUP BY CCT.CASH_NUMBER, CCT.BUSINESS_ORG;

    V_INVOICE_ID     NUMBER := '-9999';
    V_INFO_ID        NUMBER;
    V_CASH_ID        NUMBER;
    V_PAYMENT_AMOUNT NUMBER; --付款金额额
    V_CASH_AMOUNT    NUMBER; --现金流量金额
    V_SUM_AMOUNT     NUMBER := 0;
    V_BUSINESS_CASH  VARCHAR2(100); --现金流事业部
    V_CASH_NUMBER    VARCHAR2(100); --现金流量项目
    V_ERROR_COUNT    NUMBER;
    V_FLAG           NUMBER := 0;
    V_TAX_AMOUNT     NUMBER;
    V_PREPAY_COUNT    NUMBER := 0;
  BEGIN
    RETCODE := 0;
    LOG('付款现金流自动填充开始，OU:' || NVL(TO_CHAR(P_ORG_ID), '全部') ||
        ',付款单号:' || NVL(P_CHECK_NUMBER, '全部'));

    FOR REC_CHECK IN CUR_CHECK LOOP
      V_ERROR_COUNT := 0;
      V_SUM_AMOUNT  := 0;
      --获取所有现金流量项
      LOG('付款单号:' || REC_CHECK.CHECK_NUMBER || ',凭证编号:' ||
          REC_CHECK.DOC_SEQUENCE_VALUE || ',供应商:' || REC_CHECK.VENDOR_NAME ||
          ',付款日期:' || REC_CHECK.PAYMENT_DATE || ',付款金额:' ||
          REC_CHECK.PAYMENT_AMOUNT);
      LOG('开始----------------');
      --add by sery 20170508 begin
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
      SELECT COUNT(1)
        INTO V_PREPAY_COUNT
        FROM AP_INVOICE_PAYMENTS_ALL AIP,
             AP_INVOICES_ALL         AIA
       WHERE AIP.INVOICE_ID = AIA.INVOICE_ID
         AND AIP.CHECK_ID = REC_CHECK.CHECK_ID
         AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT';
      --发票头部有维护现金流量项和事业部则直接取发票维护的事业部和计划项
      IF V_BUSINESS_CASH IS NOT NULL AND V_CASH_NUMBER IS NOT NULL AND
         V_PREPAY_COUNT = 0 THEN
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
          LOG('按发票头现金流直接插入CUX_CM_CASH，现金流量:' || V_CASH_NUMBER ||
              ',事业部:' || V_BUSINESS_CASH || ',金额:' || DATA.AMOUNT ||
              ',CM_CASH_ID:' || V_CASH_ID);
        END LOOP;
        COMMIT;
        CONTINUE; --继续下一次循环
      END IF;
      --add by sery 20170508 begin
      FOR REC_CASH IN CUR_CASH(REC_CHECK.CHECK_ID) LOOP
        BEGIN
          --收款对应发票最后一个现金流项目消除尾差
          IF REC_CASH.INVOICE_ID <> V_INVOICE_ID THEN

            --最后一个消除尾差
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
          IF REC_CASH.ATTRIBUTE14 IS NULL OR
             REC_CASH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' THEN
            --检验现金流项目关系是否有维护；预付款按会计科目+费控费用类型编码匹配，应付发票保留原会计科目匹配逻辑。
            BEGIN
              IF REC_CASH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' THEN
                SELECT CAC.CASH_NUMBER
                  INTO V_CASH_NUMBER
                  FROM CUX_ACCOUNT_CASH_RELATION CAC
                 WHERE CAC.ACCOUNTING_SUBJECT = REC_CASH.ACCOUNTING_SUBJECT
                   AND REC_CASH.HEC_EXPENSE_CODE IS NOT NULL
                   AND TRIM(CAC.ATTRIBUTE1) = TRIM(REC_CASH.HEC_EXPENSE_CODE);
              ELSE
                SELECT CAC.CASH_NUMBER
                  INTO V_CASH_NUMBER
                  FROM CUX_ACCOUNT_CASH_RELATION CAC
                 WHERE CAC.ACCOUNTING_SUBJECT = REC_CASH.ACCOUNTING_SUBJECT;
              END IF;
            EXCEPTION
              WHEN OTHERS THEN
                LOG( /*'付款单号：' || rec_check.check_number || */'对应的发票编号：' ||
                    REC_CASH.INVOICE_NUM ||
                    ',ID:' ||
                    REC_CASH.INVOICE_ID ||
                    '会计科目:' ||
                    REC_CASH.ACCOUNTING_SUBJECT ||
                    ',费控费用类型编码:' ||
                    NVL(REC_CASH.HEC_EXPENSE_CODE, '空') ||
                    '没有维护对应的现金流项目');
                V_ERROR_COUNT := V_ERROR_COUNT + 1;
                RETCODE       := 1;
                V_FLAG        := 1;
            END;
          ELSE
            V_CASH_NUMBER := REC_CASH.ATTRIBUTE14;
          END IF;
          --检验COA事业部段与现金流项事业部关系是否有维护
          IF REC_CASH.ATTRIBUTE13 IS NULL OR
             REC_CASH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' THEN
            BEGIN
              SELECT CBC.BUSINESS_CASH
                INTO V_BUSINESS_CASH
                FROM CUX_BUSINESS_CASH_RELATION CBC
               WHERE CBC.BUSINESS_SUBJECT = REC_CASH.BUSINESS_SUBJECT;
            EXCEPTION
              WHEN OTHERS THEN
                LOG( /*'付款单号：' || rec_check.check_number || */'对应的发票编号：' ||
                    REC_CASH.INVOICE_NUM ||
                    ',ID:' ||
                    REC_CASH.INVOICE_ID ||
                    'COA事业部:' ||
                    REC_CASH.BUSINESS_SUBJECT ||
                    '没有维护对应的现金流项事业部');
                V_ERROR_COUNT := V_ERROR_COUNT + 1;
                RETCODE       := 1;
                V_FLAG        := 1;
            END;
          ELSE
            V_BUSINESS_CASH := REC_CASH.ATTRIBUTE13;
          END IF;
          --校验通过
          IF V_FLAG = 0 THEN

            --预付款发票按映射取得现金流后，回写 AP 发票头现金流事业部和现金流项目，保持与应付发票头字段口径一致。
            IF REC_CASH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' THEN
              UPDATE AP_INVOICES_ALL AIA
                 SET AIA.ATTRIBUTE13       = V_BUSINESS_CASH,
                     AIA.ATTRIBUTE14       = V_CASH_NUMBER,
                     AIA.LAST_UPDATE_DATE  = SYSDATE,
                     AIA.LAST_UPDATED_BY   = FND_GLOBAL.USER_ID,
                     AIA.LAST_UPDATE_LOGIN = FND_GLOBAL.LOGIN_ID
               WHERE AIA.INVOICE_ID = REC_CASH.INVOICE_ID
                 AND AIA.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT'
                 AND (NVL(AIA.ATTRIBUTE13, '#') <> NVL(V_BUSINESS_CASH, '#') OR
                     NVL(AIA.ATTRIBUTE14, '#') <> NVL(V_CASH_NUMBER, '#'));
              LOG('预付款发票头回写现金流，发票编号:' || REC_CASH.INVOICE_NUM ||
                  ',ID:' || REC_CASH.INVOICE_ID || ',现金流量:' ||
                  V_CASH_NUMBER || ',事业部:' || V_BUSINESS_CASH);
            END IF;

            BEGIN
              IF REC_CASH.INVOICE_TYPE_LOOKUP_CODE = 'PREPAYMENT' THEN
                V_TAX_AMOUNT := 0;
              ELSE
                --计算发票中分配行科目是22210101对应的税额
                SELECT NVL(SUM(AIDA.AMOUNT), 0)
                  INTO V_TAX_AMOUNT
                  FROM AP_INVOICE_DISTRIBUTIONS_ALL AIDA,
                       GL_CODE_COMBINATIONS         GCC
                 WHERE AIDA.LINE_TYPE_LOOKUP_CODE = 'ITEM'
                   AND AIDA.DIST_CODE_COMBINATION_ID =
                       GCC.CODE_COMBINATION_ID
                   AND GCC.SEGMENT3 = '22210101'
                   AND AIDA.INVOICE_ID = REC_CASH.INVOICE_ID;
              END IF;
            EXCEPTION
              WHEN OTHERS THEN
                V_TAX_AMOUNT := 0;
            END;

            --插入现金流项临时表
            SELECT CUX_CASH_TEMP_S.NEXTVAL INTO V_INFO_ID FROM DUAL;
            --现金流量金额S1= 分配行金额+税详细信息税额
            V_CASH_AMOUNT := REC_CASH.DIST_AMOUNT +
                             NVL(REC_CASH.TAX_AMT, 0);
            --加上分配行项目的税额V1,在按比例*付款金额
            V_CASH_AMOUNT := ROUND(((V_CASH_AMOUNT +
                                    (V_CASH_AMOUNT / (REC_CASH.INVOICE_AMOUNT -
                                    V_TAX_AMOUNT) * V_TAX_AMOUNT)) /
                                    REC_CASH.INVOICE_AMOUNT) *
                                    REC_CASH.PAYMENT_AMOUT,
                                    2);
            LOG('现金流明细计算，发票编号:' || REC_CASH.INVOICE_NUM || ',ID:' ||
                REC_CASH.INVOICE_ID || ',发票类型:' ||
                REC_CASH.INVOICE_TYPE_LOOKUP_CODE || ',会计科目:' ||
                REC_CASH.ACCOUNTING_SUBJECT || ',费控费用类型编码:' ||
                NVL(REC_CASH.HEC_EXPENSE_CODE, '空') || ',现金流量:' ||
                V_CASH_NUMBER || ',事业部:' || V_BUSINESS_CASH || ',分配金额:' ||
                REC_CASH.DIST_AMOUNT || ',税额:' || NVL(REC_CASH.TAX_AMT, 0) ||
                ',付款金额:' || REC_CASH.PAYMENT_AMOUT || ',计算金额:' ||
                V_CASH_AMOUNT);
            --付款金额
            V_PAYMENT_AMOUNT := REC_CASH.PAYMENT_AMOUT;
            --插入临时表
            INSERT INTO CUX_CASH_TEMP
              (INFO_ID,
               CHECK_ID,
               INVOICE_ID,
               CASH_NUMBER,
               BUSINESS_ORG,
               AMOUNT

               )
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

      --有错误 清楚临时表数据
      IF V_ERROR_COUNT > 0 THEN
        LOG('付款单号:' || REC_CHECK.CHECK_NUMBER || '存在错误，清理临时现金流数据，错误数:' ||
            V_ERROR_COUNT);
        DELETE FROM CUX_CASH_TEMP WHERE CHECK_ID = REC_CHECK.CHECK_ID;
        COMMIT;
      ELSE

        --最后一条记录消除尾差处理
        UPDATE CUX_CASH_TEMP
           SET AMOUNT = AMOUNT + (V_PAYMENT_AMOUNT - (V_SUM_AMOUNT))
         WHERE INFO_ID = V_INFO_ID;
        COMMIT;
        --插入现金流项目信息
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
            LOG('插入CUX_CM_CASH，付款单号:' || REC_CHECK.CHECK_NUMBER ||
                ',CHECK_ID:' || REC_CHECK.CHECK_ID || ',现金流量:' ||
                REC_INSERT.CASH_NUMBER || ',事业部:' || REC_INSERT.BUSINESS_ORG ||
                ',金额:' || REC_INSERT.AMOUNT || ',CM_CASH_ID:' || V_CASH_ID);
          END LOOP;
          COMMIT;
          --输出插入的现金流量项
          FOR REC_OUTPUT IN CUR_OUTPUT(REC_CHECK.CHECK_ID) LOOP
            LOG('现金流量:' || REC_OUTPUT.CASH_NUMBER || ',事业部:' ||
                REC_OUTPUT.BUSINESS_ORG || ',金额:' || REC_OUTPUT.AMOUNT);
          END LOOP;
        EXCEPTION
          WHEN OTHERS THEN
            ROLLBACK;
            RETCODE := 1;
            LOG( /*'付款编号：' || rec_check.check_number || ',ID:' ||

                                                                        rec_check.check_id || */'插入现金流量项目失败,' ||
                SQLERRM);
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

  END;

END CUX_AP_PAYMENT_CASH_PKG;
/

