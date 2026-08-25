/*===============================================================
  Program Name:   20260825_alter_cux_bw_open_invoice_state_param_sqlplus.sql
  Author      :   echizen_hua
  Created     :   2026-08-25
  Purpose     :   更新并发程序 CUX_BW_OPEN_INVOICE_STATE 参数定义（期间 P_PERIOD 改为天数 P_DAYS）
  Parameters  :   无
  Return      :   无
  Description :   将并发程序「CUX_BW_销项发票开票状态回写」的参数 P_PERIOD 改为 P_DAYS，
                  界面提示修改为“天数”，默认值设为 60。
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------  --------------------
  V1.0      2026-08-25   echizen_hua      Creation
===============================================================*/

-- 1. 更新 FND_DESCR_FLEX_COLUMN_USAGES 参数列名与默认值
UPDATE APPLSYS.FND_DESCR_FLEX_COLUMN_USAGES
   SET END_USER_COLUMN_NAME = 'P_DAYS',
       DEFAULT_TYPE         = 'C',
       DEFAULT_VALUE        = '60',
       LAST_UPDATE_DATE     = SYSDATE,
       LAST_UPDATED_BY      = 0
 WHERE DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.CUX_BW_OPEN_INVOICE_STATE'
   AND DESCRIPTIVE_FLEX_CONTEXT_CODE = 'Global Data Elements'
   AND APPLICATION_COLUMN_NAME = 'ATTRIBUTE2';

-- 2. 更新 FND_DESCR_FLEX_COL_USAGE_TL 提示与说明（所有已安装语言）
UPDATE APPLSYS.FND_DESCR_FLEX_COL_USAGE_TL
   SET FORM_LEFT_PROMPT     = '天数',
       FORM_ABOVE_PROMPT    = '天数',
       DESCRIPTION          = '回溯天数（跑最近 N 天内创建的数据）',
       LAST_UPDATE_DATE     = SYSDATE,
       LAST_UPDATED_BY      = 0
 WHERE DESCRIPTIVE_FLEXFIELD_NAME = '$SRS$.CUX_BW_OPEN_INVOICE_STATE'
   AND DESCRIPTIVE_FLEX_CONTEXT_CODE = 'Global Data Elements'
   AND APPLICATION_COLUMN_NAME = 'ATTRIBUTE2';

COMMIT;

EXIT;
