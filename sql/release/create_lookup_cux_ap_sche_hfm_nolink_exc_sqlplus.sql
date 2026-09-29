--===============================================================================
-- Program Name:   create_lookup_cux_ap_sche_hfm_nolink_exc_sqlplus.sql
-- Author      :   liguanhua
-- Created     :   2026-09-29
-- Purpose     :   注册快码类型 CUX_AP_SCHE_HFM_NOLINK_EXC（费控付款计划行关联缺失推资金白名单）
-- Parameters  :   无
-- Return      :   无
-- Description :
--   供 CUX_AP_PAYMENT_TO_HFM_PKG.CHECK_HEC_SCHEDULE_LINK 使用：费控发票付款计划行关联缺失时，
--   若快码值 MEANING = 「发票号-期号」（如 BG260800886-2）且启用、在有效期内，则人工放行推送资金。
--   只注册类型，不预置任何快码值；已存在时跳过（幂等）。
--   在本地库直接执行（UAT）；PROD 需按 ebs-prod-compile 流程经 @TO_EBS_PROD_APPS 执行。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-29   liguanhua         Creation
--===============================================================================

SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

DECLARE
   L_ROWID ROWID;
   L_CNT   NUMBER;
BEGIN
   -- 1. 幂等检查：类型已存在则跳过
   SELECT COUNT(1)
     INTO L_CNT
     FROM FND_LOOKUP_TYPES FLT
    WHERE FLT.LOOKUP_TYPE = 'CUX_AP_SCHE_HFM_NOLINK_EXC'
      AND FLT.SECURITY_GROUP_ID = 0
      AND FLT.VIEW_APPLICATION_ID = 3;
   IF L_CNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('CUX_AP_SCHE_HFM_NOLINK_EXC already exists, skip.');
      RETURN;
   END IF;

   -- 2. 按 CUX_AP_SCHEDULE_2_HFM_EXC 同口径注册（APPLICATION_ID=20003 CUX，VIEW_APPLICATION_ID=3，用户级）
   FND_LOOKUP_TYPES_PKG.INSERT_ROW(X_ROWID               => L_ROWID,
                                   X_LOOKUP_TYPE         => 'CUX_AP_SCHE_HFM_NOLINK_EXC',
                                   X_SECURITY_GROUP_ID   => 0,
                                   X_VIEW_APPLICATION_ID => 3,
                                   X_APPLICATION_ID      => 20003,
                                   X_CUSTOMIZATION_LEVEL => 'U',
                                   X_MEANING             => 'CUX_AP_SCHE_HFM_NOLINK_EXC',
                                   X_DESCRIPTION         => '费控付款计划行关联缺失推资金白名单，含义填写：发票号-期号',
                                   X_CREATION_DATE       => SYSDATE,
                                   X_CREATED_BY          => 0,
                                   X_LAST_UPDATE_DATE    => SYSDATE,
                                   X_LAST_UPDATED_BY     => 0,
                                   X_LAST_UPDATE_LOGIN   => 0);

   -- 3. 提交
   COMMIT;
   DBMS_OUTPUT.PUT_LINE('CUX_AP_SCHE_HFM_NOLINK_EXC created.');
END;
/

SELECT LOOKUP_TYPE, VIEW_APPLICATION_ID, APPLICATION_ID, CUSTOMIZATION_LEVEL
  FROM FND_LOOKUP_TYPES
 WHERE LOOKUP_TYPE = 'CUX_AP_SCHE_HFM_NOLINK_EXC';

EXIT;
