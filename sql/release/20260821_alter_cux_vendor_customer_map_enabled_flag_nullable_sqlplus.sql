/*===============================================================
  Program Name:   ALTER_CUX_VENDOR_CUSTOMER_MAP_ENABLED_FLAG_NULLABLE
  Author      :   echizen_hua
  Created     :   2026-08-21
  Purpose     :   Allow NULL values in CUX_VENDOR_CUSTOMER_MAP.ENABLED_FLAG.
  Parameters  :   None
  Return      :   None
  Description :   Align the deployed table constraint with the Form Table
                  Handler input contract. The existing DEFAULT 'Y' remains.
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------  --------------------
  V1.0      2026-08-21   echizen_hua      Creation
===============================================================*/

ALTER TABLE CUX.CUX_VENDOR_CUSTOMER_MAP
  MODIFY (ENABLED_FLAG NULL);

EXIT;
