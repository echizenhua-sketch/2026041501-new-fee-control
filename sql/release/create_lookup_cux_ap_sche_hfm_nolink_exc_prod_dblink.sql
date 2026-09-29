--===============================================================================
-- Program Name:   create_lookup_cux_ap_sche_hfm_nolink_exc_prod_dblink.sql
-- Author      :   liguanhua
-- Created     :   2026-09-29
-- Purpose     :   PROD 注册快码类型 CUX_AP_SCHE_HFM_NOLINK_EXC（经 UAT 桥 @TO_EBS_PROD_APPS 直写 FND 表）
-- Parameters  :   无
-- Return      :   无
-- Description :
--   FND_LOOKUP_TYPES_PKG.INSERT_ROW 带 ROWID 出参且依赖 FND 会话上下文，跨 DBLink 不可用
--   （ORA-02074），按 ebs-prod-deploy 口径直写 FND_LOOKUP_TYPES + FND_LOOKUP_TYPES_TL（ZHS/US）。
--   口径与 CUX_AP_SCHEDULE_2_HFM_EXC 一致：APPLICATION_ID=20003，VIEW_APPLICATION_ID=3，
--   SECURITY_GROUP_ID=0，CUSTOMIZATION_LEVEL='U'。只注册类型不预置值；已存在则跳过（幂等）。
--   UAT 版本见 create_lookup_cux_ap_sche_hfm_nolink_exc_sqlplus.sql。
-- Update History
-- Version    Date         Name             Description
-- --------  ----------   ---------------   ---------------------------------
-- V1.0      2026-09-29   liguanhua         Creation
--===============================================================================
DECLARE
   L_GLOBAL VARCHAR2(100);
   L_DB     VARCHAR2(100);
   L_CNT    NUMBER;
BEGIN
   -- 1. 目标闸门：必须为 PROD.AULDEY.COM / PRODCDB
   SELECT GLOBAL_NAME INTO L_GLOBAL FROM GLOBAL_NAME@TO_EBS_PROD_APPS;
   SELECT NAME INTO L_DB FROM V$DATABASE@TO_EBS_PROD_APPS;
   IF L_GLOBAL <> 'PROD.AULDEY.COM' OR L_DB <> 'PRODCDB' THEN
      RAISE_APPLICATION_ERROR(-20001, 'Target gate failed: ' || L_GLOBAL || '/' || L_DB);
   END IF;

   -- 2. 幂等检查：类型已存在则跳过
   SELECT COUNT(1)
     INTO L_CNT
     FROM FND_LOOKUP_TYPES@TO_EBS_PROD_APPS FLT
    WHERE FLT.LOOKUP_TYPE = 'CUX_AP_SCHE_HFM_NOLINK_EXC'
      AND FLT.SECURITY_GROUP_ID = 0
      AND FLT.VIEW_APPLICATION_ID = 3;
   IF L_CNT > 0 THEN
      RETURN;
   END IF;

   -- 3. 写类型主表
   INSERT INTO FND_LOOKUP_TYPES@TO_EBS_PROD_APPS
      (LOOKUP_TYPE, SECURITY_GROUP_ID, VIEW_APPLICATION_ID, APPLICATION_ID, CUSTOMIZATION_LEVEL,
       CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, LAST_UPDATE_LOGIN)
   VALUES
      ('CUX_AP_SCHE_HFM_NOLINK_EXC', 0, 3, 20003, 'U', 0, SYSDATE, 0, SYSDATE, 0);

   -- 4. 写多语言表：ZHS（基础语言）与 US（已安装语言），SOURCE_LANG 均为 ZHS
   INSERT INTO FND_LOOKUP_TYPES_TL@TO_EBS_PROD_APPS
      (LOOKUP_TYPE, SECURITY_GROUP_ID, VIEW_APPLICATION_ID, LANGUAGE, SOURCE_LANG, MEANING, DESCRIPTION,
       CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, LAST_UPDATE_LOGIN)
   VALUES
      ('CUX_AP_SCHE_HFM_NOLINK_EXC', 0, 3, 'ZHS', 'ZHS', 'CUX_AP_SCHE_HFM_NOLINK_EXC',
       '费控付款计划行关联缺失推资金白名单，含义填写：发票号-期号', 0, SYSDATE, 0, SYSDATE, 0);
   INSERT INTO FND_LOOKUP_TYPES_TL@TO_EBS_PROD_APPS
      (LOOKUP_TYPE, SECURITY_GROUP_ID, VIEW_APPLICATION_ID, LANGUAGE, SOURCE_LANG, MEANING, DESCRIPTION,
       CREATED_BY, CREATION_DATE, LAST_UPDATED_BY, LAST_UPDATE_DATE, LAST_UPDATE_LOGIN)
   VALUES
      ('CUX_AP_SCHE_HFM_NOLINK_EXC', 0, 3, 'US', 'ZHS', 'CUX_AP_SCHE_HFM_NOLINK_EXC',
       '费控付款计划行关联缺失推资金白名单，含义填写：发票号-期号', 0, SYSDATE, 0, SYSDATE, 0);

   -- 5. 提交
   COMMIT;
END;
/
