/*===============================================================
  Program Name:   20261223_FIX_BS261200647_578_PREPAY_APPLY_VENDOR_PROD
  Author      :   echizenhua
  Created     :   2026-12-23
  Purpose     :   补齐 BS261200647 / BS261200578 预付款核销接口的供应商与地点
  Parameters  :   无
  Return      :   无
  Description :   背景：两张报销发票的 AP 供应商已于 2026-12-23 14:23:44 更正为
                  房托(1985696/1908014)、宋汉文(711696/2415018)，但核销接口
                  EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY(123741/123742) 的 VENDOR_ID、
                  VENDOR_SITE_ID 为空，核销包 CUX_PROCESS_DOC_HEC_PREPAY_APPLY_PKG
                  会按 CUX_REIMB_INVOICE_H.VENDOR_NUM(AF001304 杜继平) 反查供应商，
                  导致预付款 J260100040/J260100041 查不到，报 1004。
                  本脚本只补两行接口的 VENDOR_ID、VENDOR_SITE_ID，INT_STATUS 保持
                  ERROR，由核销请求按原业务逻辑重新处理；不改核销包、不改 AP 数据。
                  执行通道：Oracle MCP 直连 PROD execute_sql(sql_type=plsql)。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------   --------------------
  V1.0      2026-12-23   echizenhua        Creation
===============================================================*/
DECLARE
   L_DB_NAME   VARCHAR2(30) := SYS_CONTEXT('USERENV', 'DB_NAME');
   L_CNT       NUMBER;
   L_BAK_TABLE CONSTANT VARCHAR2(30) := 'CUX_PNA_123741_123742_BAK';
BEGIN
   -- 1 目标库门禁：只允许在 PROD / APPS 执行
   IF L_DB_NAME <> 'PROD' OR USER <> 'APPS' THEN
      RAISE_APPLICATION_ERROR(-20101, 'WRONG TARGET: DB=' || L_DB_NAME || ', USER=' || USER);
   END IF;
   CUX_COMMON_UTL.LOG_MSG(P_MSG => 'FIX_BS2612_PREPAY_APPLY_VENDOR 开始，DB=' || L_DB_NAME);

   -- 2 数据门禁：两行必须仍为 1004 失败、供应商为空、未被运行中请求锁定(OVN<>2)
   SELECT COUNT(*)
     INTO L_CNT
     FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY A
    WHERE ((A.INTERFACE_ID = 123741 AND A.APPLY_NUM = 'BS261200647' AND A.EMS_CHECK_NUM = 'J260100040') OR
           (A.INTERFACE_ID = 123742 AND A.APPLY_NUM = 'BS261200578' AND A.EMS_CHECK_NUM = 'J260100041'))
      AND A.ORG_ID = 100
      AND A.PROXY_USER = 'N_HEC'
      AND A.INT_STATUS = 'ERROR'
      AND A.INT_CODE = '1004'
      AND A.VENDOR_ID IS NULL
      AND A.VENDOR_SITE_ID IS NULL
      AND NVL(A.OBJECT_VERSION_NUMBER, 1) <> 2;
   IF L_CNT <> 2 THEN
      RAISE_APPLICATION_ERROR(-20102, 'PRECHECK INTERFACE ROWS=' || L_CNT || '，期望 2，停止执行');
   END IF;

   -- 2.1 预付款与报销发票必须同属目标供应商/地点（ORG 152），保证补录值与 AP 现状一致
   SELECT COUNT(*)
     INTO L_CNT
     FROM APPS.AP_INVOICES_ALL AI
    WHERE AI.ORG_ID = 152
      AND ((AI.INVOICE_NUM IN ('J260100040', 'BS261200647') AND AI.VENDOR_ID = 1985696 AND AI.VENDOR_SITE_ID = 1908014) OR
           (AI.INVOICE_NUM IN ('J260100041', 'BS261200578') AND AI.VENDOR_ID = 711696 AND AI.VENDOR_SITE_ID = 2415018));
   IF L_CNT <> 4 THEN
      RAISE_APPLICATION_ERROR(-20103, 'PRECHECK AP INVOICES=' || L_CNT || '，期望 4，停止执行');
   END IF;

   -- 3 备份两行接口原值（备份表已存在则停止，避免覆盖已有备份）
   SELECT COUNT(*) INTO L_CNT FROM ALL_OBJECTS WHERE OWNER = 'APPS' AND OBJECT_NAME = L_BAK_TABLE;
   IF L_CNT > 0 THEN
      RAISE_APPLICATION_ERROR(-20104, '备份表 APPS.' || L_BAK_TABLE || ' 已存在，停止执行');
   END IF;
   EXECUTE IMMEDIATE 'CREATE TABLE APPS.' || L_BAK_TABLE ||
                     ' AS SELECT A.* FROM EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY A WHERE A.INTERFACE_ID IN (123741, 123742)';
   EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM APPS.' || L_BAK_TABLE INTO L_CNT;
   IF L_CNT <> 2 THEN
      RAISE_APPLICATION_ERROR(-20105, '备份行数=' || L_CNT || '，期望 2，停止执行');
   END IF;
   CUX_COMMON_UTL.LOG_MSG(P_MSG => 'FIX_BS2612_PREPAY_APPLY_VENDOR 备份完成，APPS.' || L_BAK_TABLE || ' 行数=' || L_CNT);

   -- 4 补录供应商与地点：123741 -> 房托(1985696/1908014)，123742 -> 宋汉文(711696/2415018)
   UPDATE EMSTOERP.CUX_ERP_PREPAY_NUM_APPLY A
      SET A.VENDOR_ID        = CASE A.INTERFACE_ID WHEN 123741 THEN 1985696 WHEN 123742 THEN 711696 END,
          A.VENDOR_SITE_ID   = CASE A.INTERFACE_ID WHEN 123741 THEN 1908014 WHEN 123742 THEN 2415018 END,
          A.LAST_UPDATE_DATE = SYSDATE
    WHERE A.INTERFACE_ID IN (123741, 123742)
      AND A.INT_STATUS = 'ERROR'
      AND A.VENDOR_ID IS NULL
      AND NVL(A.OBJECT_VERSION_NUMBER, 1) <> 2;

   -- 4.1 更新行数必须为 2，否则回滚
   L_CNT := SQL%ROWCOUNT;
   IF L_CNT <> 2 THEN
      ROLLBACK;
      RAISE_APPLICATION_ERROR(-20106, 'UPDATE ROWS=' || L_CNT || '，期望 2，已回滚');
   END IF;
   COMMIT;
   CUX_COMMON_UTL.LOG_MSG(P_MSG => 'FIX_BS2612_PREPAY_APPLY_VENDOR 完成，更新 2 行');
END;
/
