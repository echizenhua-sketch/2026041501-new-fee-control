/*===============================================================
  Program Name:   CUX_VENDOR_CUSTOMER_MAP_PKG
  Author      :   echizen_hua
  Created     :   2026-08-21
  Purpose     :   Maintain vendor-to-customer mapping records for the form.
  Parameters  :   None
  Return      :   None
  Description :   Provides Form Table Handler operations for inserting,
                  locking, updating, and deleting vendor-to-customer
                  mapping records in CUX_VENDOR_CUSTOMER_MAP.
  Update History
  Version    Date         Name             Description
  --------  ----------   ---------------  --------------------
  V1.0      2026-08-21   echizen_hua      Creation
  V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
===============================================================*/
CREATE OR REPLACE PACKAGE "APPS"."CUX_VENDOR_CUSTOMER_MAP_PKG" AS

   /*===============================================================
     Program Name:   INSERT_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Insert one vendor-to-customer mapping record.
     Parameters  :
                  in out X_ROW_ID                 -- Inserted row ROWID.
                  in out X_MAP_ID                 -- Mapping ID; generated when NULL.
                  in     P_VENDOR_NUMBER          -- Vendor number.
                  in     P_VENDOR_NAME            -- Vendor name.
                  in     P_CUSTOMER_NUMBER        -- Customer number.
                  in     P_CUSTOMER_NAME          -- Customer name.
                  in     P_START_DATE_ACTIVE      -- Mapping effective start date.
                  in     P_END_DATE_ACTIVE        -- Mapping effective end date.
                  in     P_VENDOR_ID              -- Vendor identifier.
                  in     P_CUST_ACCOUNT_ID        -- Customer account identifier.
                  in     P_ORG_ID                 -- Operating unit identifier.
                  in     P_ORGANIZATION_ID        -- Inventory organization identifier.
                  in     P_ENABLED_FLAG           -- Mapping enabled flag.
                  in     P_DESCRIPTION            -- Mapping description.
                  in     P_SOURCE_CODE            -- Source code.
                  in     P_SOURCE_LINE_ID         -- Source line identifier.
                  in     P_SOURCE_REFERENCE       -- Source reference.
                  in     P_PROCESS_GROUP_ID       -- Process group identifier.
                  in     P_PROCESS_STATUS         -- Process status.
                  in     P_PROCESS_DATE           -- Process date.
                  in     P_PROCESS_MESSAGE        -- Process message.
                  in     P_OBJECT_VERSION_NUMBER  -- Object version number.
                  in     P_CREATION_DATE          -- Creation date.
                  in     P_CREATED_BY             -- Creator user ID.
                  in     P_LAST_UPDATED_BY        -- Last updater user ID.
                  in     P_LAST_UPDATE_DATE       -- Last update date.
                  in     P_LAST_UPDATE_LOGIN      -- Last update login ID.
                  in     P_PROGRAM_APPLICATION_ID -- Concurrent program application ID.
                  in     P_PROGRAM_ID             -- Concurrent program ID.
                  in     P_PROGRAM_UPDATE_DATE    -- Concurrent program update date.
                  in     P_REQUEST_ID             -- Concurrent request ID.
                  in     P_ATTRIBUTE_CATEGORY     -- Descriptive flexfield context.
                  in     P_ATTRIBUTE1..P_ATTRIBUTE15 -- Descriptive flexfield values.
     Return      :   None.
     Description :   Generates MAP_ID when necessary, inserts the supplied
                     mapping and audit data, and returns the inserted ROWID.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE INSERT_ROW(X_ROW_ID                 IN OUT VARCHAR2,
                        X_MAP_ID                 IN OUT NUMBER,
                        P_VENDOR_NUMBER          IN VARCHAR2,
                        P_VENDOR_NAME            IN VARCHAR2,
                        P_CUSTOMER_NUMBER        IN VARCHAR2,
                        P_CUSTOMER_NAME          IN VARCHAR2,
                        P_START_DATE_ACTIVE      IN DATE,
                        P_END_DATE_ACTIVE        IN DATE DEFAULT NULL,
                        P_VENDOR_ID              IN NUMBER DEFAULT NULL,
                        P_CUST_ACCOUNT_ID        IN NUMBER DEFAULT NULL,
                        P_ORG_ID                 IN NUMBER DEFAULT NULL,
                        P_ORGANIZATION_ID        IN NUMBER DEFAULT NULL,
                        P_ENABLED_FLAG           IN VARCHAR2,
                        P_DESCRIPTION            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_CODE            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_LINE_ID         IN NUMBER DEFAULT NULL,
                        P_SOURCE_REFERENCE       IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_GROUP_ID       IN NUMBER DEFAULT NULL,
                        P_PROCESS_STATUS         IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_DATE           IN DATE DEFAULT NULL,
                        P_PROCESS_MESSAGE        IN VARCHAR2 DEFAULT NULL,
                        P_OBJECT_VERSION_NUMBER  IN NUMBER DEFAULT NULL,
                        P_CREATION_DATE          IN DATE,
                        P_CREATED_BY             IN NUMBER,
                        P_LAST_UPDATED_BY        IN NUMBER,
                        P_LAST_UPDATE_DATE       IN DATE,
                        P_LAST_UPDATE_LOGIN      IN NUMBER DEFAULT NULL,
                        P_PROGRAM_APPLICATION_ID IN NUMBER DEFAULT NULL,
                        P_PROGRAM_ID             IN NUMBER DEFAULT NULL,
                        P_PROGRAM_UPDATE_DATE    IN DATE DEFAULT NULL,
                        P_REQUEST_ID             IN NUMBER DEFAULT NULL,
                        P_ATTRIBUTE_CATEGORY     IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE1             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE2             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE3             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE4             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE5             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE6             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE7             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE8             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE9             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE10            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE11            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE12            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE13            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE14            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE15            IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
     Program Name:   LOCK_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Lock one mapping record and validate its version.
     Parameters  :
                  in P_MAP_ID                 -- Mapping ID to lock.
                  in P_OBJECT_VERSION_NUMBER  -- Version read by the caller.
     Return      :   None.
     Description :   Locks the target row with NOWAIT and raises the standard
                     Forms exception when the row is missing or changed.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE LOCK_ROW(P_MAP_ID                IN NUMBER,
                      P_OBJECT_VERSION_NUMBER IN NUMBER);

   /*===============================================================
     Program Name:   UPDATE_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Update one vendor-to-customer mapping record.
     Parameters  :
                  in P_MAP_ID                 -- Mapping ID to update.
                  in P_VENDOR_NUMBER          -- Vendor number.
                  in P_VENDOR_NAME            -- Vendor name.
                  in P_CUSTOMER_NUMBER        -- Customer number.
                  in P_CUSTOMER_NAME          -- Customer name.
                  in P_START_DATE_ACTIVE      -- Mapping effective start date.
                  in P_END_DATE_ACTIVE        -- Mapping effective end date.
                  in P_VENDOR_ID              -- Vendor identifier.
                  in P_CUST_ACCOUNT_ID        -- Customer account identifier.
                  in P_ORG_ID                 -- Operating unit identifier.
                  in P_ORGANIZATION_ID        -- Inventory organization identifier.
                  in P_ENABLED_FLAG           -- Mapping enabled flag.
                  in P_DESCRIPTION            -- Mapping description.
                  in P_SOURCE_CODE            -- Source code.
                  in P_SOURCE_LINE_ID         -- Source line identifier.
                  in P_SOURCE_REFERENCE       -- Source reference.
                  in P_PROCESS_GROUP_ID       -- Process group identifier.
                  in P_PROCESS_STATUS         -- Process status.
                  in P_PROCESS_DATE           -- Process date.
                  in P_PROCESS_MESSAGE        -- Process message.
                  in P_OBJECT_VERSION_NUMBER  -- Object version number.
                  in P_LAST_UPDATED_BY        -- Last updater user ID.
                  in P_LAST_UPDATE_DATE       -- Last update date.
                  in P_LAST_UPDATE_LOGIN      -- Last update login ID.
                  in P_PROGRAM_APPLICATION_ID -- Concurrent program application ID.
                  in P_PROGRAM_ID             -- Concurrent program ID.
                  in P_PROGRAM_UPDATE_DATE    -- Concurrent program update date.
                  in P_REQUEST_ID             -- Concurrent request ID.
                  in P_ATTRIBUTE_CATEGORY     -- Descriptive flexfield context.
                  in P_ATTRIBUTE1..P_ATTRIBUTE15 -- Descriptive flexfield values.
     Return      :   None.
     Description :   Updates the mapping, process, audit, and descriptive
                     flexfield columns for the specified MAP_ID.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE UPDATE_ROW(P_MAP_ID                 IN NUMBER,
                        P_VENDOR_NUMBER          IN VARCHAR2,
                        P_VENDOR_NAME            IN VARCHAR2,
                        P_CUSTOMER_NUMBER        IN VARCHAR2,
                        P_CUSTOMER_NAME          IN VARCHAR2,
                        P_START_DATE_ACTIVE      IN DATE,
                        P_END_DATE_ACTIVE        IN DATE DEFAULT NULL,
                        P_VENDOR_ID              IN NUMBER DEFAULT NULL,
                        P_CUST_ACCOUNT_ID        IN NUMBER DEFAULT NULL,
                        P_ORG_ID                 IN NUMBER DEFAULT NULL,
                        P_ORGANIZATION_ID        IN NUMBER DEFAULT NULL,
                        P_ENABLED_FLAG           IN VARCHAR2,
                        P_DESCRIPTION            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_CODE            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_LINE_ID         IN NUMBER DEFAULT NULL,
                        P_SOURCE_REFERENCE       IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_GROUP_ID       IN NUMBER DEFAULT NULL,
                        P_PROCESS_STATUS         IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_DATE           IN DATE DEFAULT NULL,
                        P_PROCESS_MESSAGE        IN VARCHAR2 DEFAULT NULL,
                        P_OBJECT_VERSION_NUMBER  IN NUMBER DEFAULT NULL,
                        P_LAST_UPDATED_BY        IN NUMBER,
                        P_LAST_UPDATE_DATE       IN DATE,
                        P_LAST_UPDATE_LOGIN      IN NUMBER DEFAULT NULL,
                        P_PROGRAM_APPLICATION_ID IN NUMBER DEFAULT NULL,
                        P_PROGRAM_ID             IN NUMBER DEFAULT NULL,
                        P_PROGRAM_UPDATE_DATE    IN DATE DEFAULT NULL,
                        P_REQUEST_ID             IN NUMBER DEFAULT NULL,
                        P_ATTRIBUTE_CATEGORY     IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE1             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE2             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE3             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE4             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE5             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE6             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE7             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE8             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE9             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE10            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE11            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE12            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE13            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE14            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE15            IN VARCHAR2 DEFAULT NULL);

   /*===============================================================
     Program Name:   DELETE_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Delete one vendor-to-customer mapping record.
     Parameters  :
                  in P_MAP_ID -- Mapping ID to delete.
     Return      :   None.
     Description :   Deletes the row identified by MAP_ID and raises
                     NO_DATA_FOUND when no matching row exists.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE DELETE_ROW(P_MAP_ID IN NUMBER);

 END CUX_VENDOR_CUSTOMER_MAP_PKG;
 /


  CREATE OR REPLACE PACKAGE BODY "APPS"."CUX_VENDOR_CUSTOMER_MAP_PKG" AS

   /*===============================================================
     Program Name:   INSERT_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Insert one vendor-to-customer mapping record.
     Parameters  :
                  in out X_ROW_ID                 -- Inserted row ROWID.
                  in out X_MAP_ID                 -- Mapping ID; generated when NULL.
                  in     P_VENDOR_NUMBER          -- Vendor number.
                  in     P_VENDOR_NAME            -- Vendor name.
                  in     P_CUSTOMER_NUMBER        -- Customer number.
                  in     P_CUSTOMER_NAME          -- Customer name.
                  in     P_START_DATE_ACTIVE      -- Mapping effective start date.
                  in     P_END_DATE_ACTIVE        -- Mapping effective end date.
                  in     P_VENDOR_ID              -- Vendor identifier.
                  in     P_CUST_ACCOUNT_ID        -- Customer account identifier.
                  in     P_ORG_ID                 -- Operating unit identifier.
                  in     P_ORGANIZATION_ID        -- Inventory organization identifier.
                  in     P_ENABLED_FLAG           -- Mapping enabled flag.
                  in     P_DESCRIPTION            -- Mapping description.
                  in     P_SOURCE_CODE            -- Source code.
                  in     P_SOURCE_LINE_ID         -- Source line identifier.
                  in     P_SOURCE_REFERENCE       -- Source reference.
                  in     P_PROCESS_GROUP_ID       -- Process group identifier.
                  in     P_PROCESS_STATUS         -- Process status.
                  in     P_PROCESS_DATE           -- Process date.
                  in     P_PROCESS_MESSAGE        -- Process message.
                  in     P_OBJECT_VERSION_NUMBER  -- Object version number.
                  in     P_CREATION_DATE          -- Creation date.
                  in     P_CREATED_BY             -- Creator user ID.
                  in     P_LAST_UPDATED_BY        -- Last updater user ID.
                  in     P_LAST_UPDATE_DATE       -- Last update date.
                  in     P_LAST_UPDATE_LOGIN      -- Last update login ID.
                  in     P_PROGRAM_APPLICATION_ID -- Concurrent program application ID.
                  in     P_PROGRAM_ID             -- Concurrent program ID.
                  in     P_PROGRAM_UPDATE_DATE    -- Concurrent program update date.
                  in     P_REQUEST_ID             -- Concurrent request ID.
                  in     P_ATTRIBUTE_CATEGORY     -- Descriptive flexfield context.
                  in     P_ATTRIBUTE1..P_ATTRIBUTE15 -- Descriptive flexfield values.
     Return      :   None.
     Description :   Generates MAP_ID when necessary, inserts the supplied
                     mapping and audit data, and returns the inserted ROWID.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE INSERT_ROW(X_ROW_ID                 IN OUT VARCHAR2,
                        X_MAP_ID                 IN OUT NUMBER,
                        P_VENDOR_NUMBER          IN VARCHAR2,
                        P_VENDOR_NAME            IN VARCHAR2,
                        P_CUSTOMER_NUMBER        IN VARCHAR2,
                        P_CUSTOMER_NAME          IN VARCHAR2,
                        P_START_DATE_ACTIVE      IN DATE,
                        P_END_DATE_ACTIVE        IN DATE DEFAULT NULL,
                        P_VENDOR_ID              IN NUMBER DEFAULT NULL,
                        P_CUST_ACCOUNT_ID        IN NUMBER DEFAULT NULL,
                        P_ORG_ID                 IN NUMBER DEFAULT NULL,
                        P_ORGANIZATION_ID        IN NUMBER DEFAULT NULL,
                        P_ENABLED_FLAG           IN VARCHAR2,
                        P_DESCRIPTION            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_CODE            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_LINE_ID         IN NUMBER DEFAULT NULL,
                        P_SOURCE_REFERENCE       IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_GROUP_ID       IN NUMBER DEFAULT NULL,
                        P_PROCESS_STATUS         IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_DATE           IN DATE DEFAULT NULL,
                        P_PROCESS_MESSAGE        IN VARCHAR2 DEFAULT NULL,
                        P_OBJECT_VERSION_NUMBER  IN NUMBER DEFAULT NULL,
                        P_CREATION_DATE          IN DATE,
                        P_CREATED_BY             IN NUMBER,
                        P_LAST_UPDATED_BY        IN NUMBER,
                        P_LAST_UPDATE_DATE       IN DATE,
                        P_LAST_UPDATE_LOGIN      IN NUMBER DEFAULT NULL,
                        P_PROGRAM_APPLICATION_ID IN NUMBER DEFAULT NULL,
                        P_PROGRAM_ID             IN NUMBER DEFAULT NULL,
                        P_PROGRAM_UPDATE_DATE    IN DATE DEFAULT NULL,
                        P_REQUEST_ID             IN NUMBER DEFAULT NULL,
                        P_ATTRIBUTE_CATEGORY     IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE1             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE2             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE3             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE4             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE5             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE6             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE7             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE8             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE9             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE10            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE11            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE12            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE13            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE14            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE15            IN VARCHAR2 DEFAULT NULL)

    IS
      CURSOR C IS
         SELECT ROWID
           FROM CUX_VENDOR_CUSTOMER_MAP
          WHERE MAP_ID = X_MAP_ID;

   BEGIN

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW START, X_MAP_ID=' ||
                                      NVL(TO_CHAR(X_MAP_ID), 'NULL') ||
                                      ', VENDOR_NUMBER=' || NVL(P_VENDOR_NUMBER, 'NULL') ||
                                      ', CUSTOMER_NUMBER=' || NVL(P_CUSTOMER_NUMBER, 'NULL'));

      -- 1. Generate the primary key when the caller does not provide MAP_ID.
      IF X_MAP_ID IS NULL THEN
         SELECT CUX_VENDOR_CUSTOMER_MAP_S.NEXTVAL
            INTO X_MAP_ID
            FROM DUAL;
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW generated MAP_ID=' ||
                                         TO_CHAR(X_MAP_ID));
      END IF;

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW before INSERT, MAP_ID=' ||
                                      TO_CHAR(X_MAP_ID));

      -- 2. Insert mapping, process, audit, and descriptive flexfield data.
      INSERT INTO CUX_VENDOR_CUSTOMER_MAP
         (MAP_ID,
          VENDOR_NUMBER,
          VENDOR_NAME,
          CUSTOMER_NUMBER,
          CUSTOMER_NAME,
          START_DATE_ACTIVE,
          END_DATE_ACTIVE,
          VENDOR_ID,
          CUST_ACCOUNT_ID,
          ORG_ID,
          ORGANIZATION_ID,
          ENABLED_FLAG,
          DESCRIPTION,
          SOURCE_CODE,
          SOURCE_LINE_ID,
          SOURCE_REFERENCE,
          PROCESS_GROUP_ID,
          PROCESS_STATUS,
          PROCESS_DATE,
          PROCESS_MESSAGE,
          OBJECT_VERSION_NUMBER,
          CREATION_DATE,
          CREATED_BY,
          LAST_UPDATED_BY,
          LAST_UPDATE_DATE,
          LAST_UPDATE_LOGIN,
          PROGRAM_APPLICATION_ID,
          PROGRAM_ID,
          PROGRAM_UPDATE_DATE,
          REQUEST_ID,
          ATTRIBUTE_CATEGORY,
          ATTRIBUTE1,
          ATTRIBUTE2,
          ATTRIBUTE3,
          ATTRIBUTE4,
          ATTRIBUTE5,
          ATTRIBUTE6,
          ATTRIBUTE7,
          ATTRIBUTE8,
          ATTRIBUTE9,
          ATTRIBUTE10,
          ATTRIBUTE11,
          ATTRIBUTE12,
          ATTRIBUTE13,
          ATTRIBUTE14,
          ATTRIBUTE15)
      VALUES
         (X_MAP_ID,
          P_VENDOR_NUMBER,
          P_VENDOR_NAME,
          P_CUSTOMER_NUMBER,
          P_CUSTOMER_NAME,
          P_START_DATE_ACTIVE,
          P_END_DATE_ACTIVE,
          P_VENDOR_ID,
          P_CUST_ACCOUNT_ID,
          P_ORG_ID,
          P_ORGANIZATION_ID,
          P_ENABLED_FLAG,
          P_DESCRIPTION,
          P_SOURCE_CODE,
          P_SOURCE_LINE_ID,
          P_SOURCE_REFERENCE,
          P_PROCESS_GROUP_ID,
          P_PROCESS_STATUS,
          P_PROCESS_DATE,
          P_PROCESS_MESSAGE,
          P_OBJECT_VERSION_NUMBER,
          P_CREATION_DATE,
          P_CREATED_BY,
          P_LAST_UPDATED_BY,
          P_LAST_UPDATE_DATE,
          P_LAST_UPDATE_LOGIN,
          P_PROGRAM_APPLICATION_ID,
          P_PROGRAM_ID,
          P_PROGRAM_UPDATE_DATE,
          P_REQUEST_ID,
          P_ATTRIBUTE_CATEGORY,
          P_ATTRIBUTE1,
          P_ATTRIBUTE2,
          P_ATTRIBUTE3,
          P_ATTRIBUTE4,
          P_ATTRIBUTE5,
          P_ATTRIBUTE6,
          P_ATTRIBUTE7,
          P_ATTRIBUTE8,
          P_ATTRIBUTE9,
          P_ATTRIBUTE10,
          P_ATTRIBUTE11,
          P_ATTRIBUTE12,
          P_ATTRIBUTE13,
           P_ATTRIBUTE14,
           P_ATTRIBUTE15);

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW after INSERT, MAP_ID=' ||
                                      TO_CHAR(X_MAP_ID));

      -- 3. Retrieve the ROWID of the inserted record for the caller.
      OPEN C;
      FETCH C
         INTO X_ROW_ID;
      -- 3.1 Treat failure to retrieve the inserted row as an unexpected data error.
      IF (C%NOTFOUND) THEN
         CLOSE C;
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW ROWID lookup failed, MAP_ID=' ||
                                         TO_CHAR(X_MAP_ID));
         RAISE NO_DATA_FOUND;
      END IF;
      CLOSE C;

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW END, MAP_ID=' ||
                                      TO_CHAR(X_MAP_ID) || ', ROW_ID=' || NVL(X_ROW_ID, 'NULL'));

   EXCEPTION
      WHEN OTHERS THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.INSERT_ROW EXCEPTION: ' ||
                                         SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END INSERT_ROW;

   /*===============================================================
     Program Name:   LOCK_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Lock one mapping record and validate its version.
     Parameters  :
                  in P_MAP_ID                 -- Mapping ID to lock.
                  in P_OBJECT_VERSION_NUMBER  -- Version read by the caller.
     Return      :   None.
     Description :   Locks the target row with NOWAIT and raises the standard
                     Forms exception when the row is missing or changed.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE LOCK_ROW(P_MAP_ID                IN NUMBER,
                      P_OBJECT_VERSION_NUMBER IN NUMBER)

    IS
      CURSOR C IS
         SELECT OBJECT_VERSION_NUMBER
           FROM CUX_VENDOR_CUSTOMER_MAP
          WHERE MAP_ID = P_MAP_ID
            FOR UPDATE OF MAP_ID NOWAIT;

      REC C%ROWTYPE;
   BEGIN

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW START, MAP_ID=' ||
                                      NVL(TO_CHAR(P_MAP_ID), 'NULL') ||
                                      ', EXPECTED_VERSION=' ||
                                      NVL(TO_CHAR(P_OBJECT_VERSION_NUMBER), 'NULL'));

      -- 1. Lock the target row without waiting and read its current version.
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW before FOR UPDATE, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));
      OPEN C;
      FETCH C
         INTO REC;
      -- 1.1 Raise the Forms standard error when the target row no longer exists.
      IF (C%NOTFOUND) THEN
         CLOSE C;
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW record not found, MAP_ID=' ||
                                         TO_CHAR(P_MAP_ID));
         FND_MESSAGE.SET_NAME('FND', 'FORM_RECORD_DELETED');
         APP_EXCEPTION.RAISE_EXCEPTION;
      END IF;
      CLOSE C;

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW fetched version=' ||
                                      NVL(TO_CHAR(REC.OBJECT_VERSION_NUMBER), 'NULL') ||
                                      ', MAP_ID=' || TO_CHAR(P_MAP_ID));

      -- 2. Enforce optimistic locking by comparing the database version to the caller version.
      IF ((REC.OBJECT_VERSION_NUMBER = P_OBJECT_VERSION_NUMBER)) THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW version check passed, MAP_ID=' ||
                                         TO_CHAR(P_MAP_ID));
         NULL;
      ELSE
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW version mismatch, MAP_ID=' ||
                                         TO_CHAR(P_MAP_ID) ||
                                         ', DB_VERSION=' || TO_CHAR(REC.OBJECT_VERSION_NUMBER) ||
                                         ', EXPECTED_VERSION=' || TO_CHAR(P_OBJECT_VERSION_NUMBER));
         FND_MESSAGE.SET_NAME('FND', 'FORM_RECORD_CHANGED');
         APP_EXCEPTION.RAISE_EXCEPTION;
      END IF;

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW END, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));

   EXCEPTION
      WHEN OTHERS THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.LOCK_ROW EXCEPTION: ' ||
                                         SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END LOCK_ROW;

   /*===============================================================
     Program Name:   UPDATE_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Update one vendor-to-customer mapping record.
     Parameters  :
                  in P_MAP_ID                 -- Mapping ID to update.
                  in P_VENDOR_NUMBER          -- Vendor number.
                  in P_VENDOR_NAME            -- Vendor name.
                  in P_CUSTOMER_NUMBER        -- Customer number.
                  in P_CUSTOMER_NAME          -- Customer name.
                  in P_START_DATE_ACTIVE      -- Mapping effective start date.
                  in P_END_DATE_ACTIVE        -- Mapping effective end date.
                  in P_VENDOR_ID              -- Vendor identifier.
                  in P_CUST_ACCOUNT_ID        -- Customer account identifier.
                  in P_ORG_ID                 -- Operating unit identifier.
                  in P_ORGANIZATION_ID        -- Inventory organization identifier.
                  in P_ENABLED_FLAG           -- Mapping enabled flag.
                  in P_DESCRIPTION            -- Mapping description.
                  in P_SOURCE_CODE            -- Source code.
                  in P_SOURCE_LINE_ID         -- Source line identifier.
                  in P_SOURCE_REFERENCE       -- Source reference.
                  in P_PROCESS_GROUP_ID       -- Process group identifier.
                  in P_PROCESS_STATUS         -- Process status.
                  in P_PROCESS_DATE           -- Process date.
                  in P_PROCESS_MESSAGE        -- Process message.
                  in P_OBJECT_VERSION_NUMBER  -- Object version number.
                  in P_LAST_UPDATED_BY        -- Last updater user ID.
                  in P_LAST_UPDATE_DATE       -- Last update date.
                  in P_LAST_UPDATE_LOGIN      -- Last update login ID.
                  in P_PROGRAM_APPLICATION_ID -- Concurrent program application ID.
                  in P_PROGRAM_ID             -- Concurrent program ID.
                  in P_PROGRAM_UPDATE_DATE    -- Concurrent program update date.
                  in P_REQUEST_ID             -- Concurrent request ID.
                  in P_ATTRIBUTE_CATEGORY     -- Descriptive flexfield context.
                  in P_ATTRIBUTE1..P_ATTRIBUTE15 -- Descriptive flexfield values.
     Return      :   None.
     Description :   Updates the mapping, process, audit, and descriptive
                     flexfield columns for the specified MAP_ID.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE UPDATE_ROW(P_MAP_ID                 IN NUMBER,
                        P_VENDOR_NUMBER          IN VARCHAR2,
                        P_VENDOR_NAME            IN VARCHAR2,
                        P_CUSTOMER_NUMBER        IN VARCHAR2,
                        P_CUSTOMER_NAME          IN VARCHAR2,
                        P_START_DATE_ACTIVE      IN DATE,
                        P_END_DATE_ACTIVE        IN DATE DEFAULT NULL,
                        P_VENDOR_ID              IN NUMBER DEFAULT NULL,
                        P_CUST_ACCOUNT_ID        IN NUMBER DEFAULT NULL,
                        P_ORG_ID                 IN NUMBER DEFAULT NULL,
                        P_ORGANIZATION_ID        IN NUMBER DEFAULT NULL,
                        P_ENABLED_FLAG           IN VARCHAR2,
                        P_DESCRIPTION            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_CODE            IN VARCHAR2 DEFAULT NULL,
                        P_SOURCE_LINE_ID         IN NUMBER DEFAULT NULL,
                        P_SOURCE_REFERENCE       IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_GROUP_ID       IN NUMBER DEFAULT NULL,
                        P_PROCESS_STATUS         IN VARCHAR2 DEFAULT NULL,
                        P_PROCESS_DATE           IN DATE DEFAULT NULL,
                        P_PROCESS_MESSAGE        IN VARCHAR2 DEFAULT NULL,
                        P_OBJECT_VERSION_NUMBER  IN NUMBER DEFAULT NULL,
                        P_LAST_UPDATED_BY        IN NUMBER,
                        P_LAST_UPDATE_DATE       IN DATE,
                        P_LAST_UPDATE_LOGIN      IN NUMBER DEFAULT NULL,
                        P_PROGRAM_APPLICATION_ID IN NUMBER DEFAULT NULL,
                        P_PROGRAM_ID             IN NUMBER DEFAULT NULL,
                        P_PROGRAM_UPDATE_DATE    IN DATE DEFAULT NULL,
                        P_REQUEST_ID             IN NUMBER DEFAULT NULL,
                        P_ATTRIBUTE_CATEGORY     IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE1             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE2             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE3             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE4             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE5             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE6             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE7             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE8             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE9             IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE10            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE11            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE12            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE13            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE14            IN VARCHAR2 DEFAULT NULL,
                        P_ATTRIBUTE15            IN VARCHAR2 DEFAULT NULL)

    IS
   BEGIN

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.UPDATE_ROW START, MAP_ID=' ||
                                      NVL(TO_CHAR(P_MAP_ID), 'NULL') ||
                                      ', VENDOR_NUMBER=' || NVL(P_VENDOR_NUMBER, 'NULL') ||
                                      ', CUSTOMER_NUMBER=' || NVL(P_CUSTOMER_NUMBER, 'NULL'));

      -- 1. Update the mapping row identified by MAP_ID.
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.UPDATE_ROW before UPDATE, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));
      UPDATE CUX_VENDOR_CUSTOMER_MAP
         SET MAP_ID                 = P_MAP_ID,
             VENDOR_NUMBER          = P_VENDOR_NUMBER,
             VENDOR_NAME            = P_VENDOR_NAME,
             CUSTOMER_NUMBER        = P_CUSTOMER_NUMBER,
             CUSTOMER_NAME          = P_CUSTOMER_NAME,
             START_DATE_ACTIVE      = P_START_DATE_ACTIVE,
             END_DATE_ACTIVE        = P_END_DATE_ACTIVE,
             VENDOR_ID              = P_VENDOR_ID,
             CUST_ACCOUNT_ID        = P_CUST_ACCOUNT_ID,
             ORG_ID                 = P_ORG_ID,
             ORGANIZATION_ID        = P_ORGANIZATION_ID,
             ENABLED_FLAG           = P_ENABLED_FLAG,
             DESCRIPTION            = P_DESCRIPTION,
             SOURCE_CODE            = P_SOURCE_CODE,
             SOURCE_LINE_ID         = P_SOURCE_LINE_ID,
             SOURCE_REFERENCE       = P_SOURCE_REFERENCE,
             PROCESS_GROUP_ID       = P_PROCESS_GROUP_ID,
             PROCESS_STATUS         = P_PROCESS_STATUS,
             PROCESS_DATE           = P_PROCESS_DATE,
             PROCESS_MESSAGE        = P_PROCESS_MESSAGE,
             OBJECT_VERSION_NUMBER  = P_OBJECT_VERSION_NUMBER,
             LAST_UPDATED_BY        = P_LAST_UPDATED_BY,
             LAST_UPDATE_DATE       = P_LAST_UPDATE_DATE,
             LAST_UPDATE_LOGIN      = P_LAST_UPDATE_LOGIN,
             PROGRAM_APPLICATION_ID = P_PROGRAM_APPLICATION_ID,
             PROGRAM_ID             = P_PROGRAM_ID,
             PROGRAM_UPDATE_DATE    = P_PROGRAM_UPDATE_DATE,
             REQUEST_ID             = P_REQUEST_ID,
             ATTRIBUTE_CATEGORY     = P_ATTRIBUTE_CATEGORY,
             ATTRIBUTE1             = P_ATTRIBUTE1,
             ATTRIBUTE2             = P_ATTRIBUTE2,
             ATTRIBUTE3             = P_ATTRIBUTE3,
             ATTRIBUTE4             = P_ATTRIBUTE4,
             ATTRIBUTE5             = P_ATTRIBUTE5,
             ATTRIBUTE6             = P_ATTRIBUTE6,
             ATTRIBUTE7             = P_ATTRIBUTE7,
             ATTRIBUTE8             = P_ATTRIBUTE8,
             ATTRIBUTE9             = P_ATTRIBUTE9,
             ATTRIBUTE10            = P_ATTRIBUTE10,
             ATTRIBUTE11            = P_ATTRIBUTE11,
             ATTRIBUTE12            = P_ATTRIBUTE12,
             ATTRIBUTE13            = P_ATTRIBUTE13,
              ATTRIBUTE14            = P_ATTRIBUTE14,
              ATTRIBUTE15            = P_ATTRIBUTE15
        WHERE MAP_ID = P_MAP_ID;

      -- 2. Raise NO_DATA_FOUND when the requested mapping row does not exist.
      IF (SQL%NOTFOUND) THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.UPDATE_ROW record not found, MAP_ID=' ||
                                         TO_CHAR(P_MAP_ID));
         RAISE NO_DATA_FOUND;
      END IF;

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.UPDATE_ROW after UPDATE, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.UPDATE_ROW END, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));

   EXCEPTION
      WHEN OTHERS THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.UPDATE_ROW EXCEPTION: ' ||
                                         SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END UPDATE_ROW;

   /*===============================================================
     Program Name:   DELETE_ROW
     Author      :   echizen_hua
     Created     :   2026-08-21
     Purpose     :   Delete one vendor-to-customer mapping record.
     Parameters  :
                  in P_MAP_ID -- Mapping ID to delete.
     Return      :   None.
     Description :   Deletes the row identified by MAP_ID and raises
                     NO_DATA_FOUND when no matching row exists.
     Update History
     Version    Date         Name             Description
     --------  ----------   ---------------  --------------------
     V1.0      2026-08-21   echizen_hua      Creation
     V1.1      2026-08-21   echizen_hua      Add key operation and exception logs
   ===============================================================*/
   PROCEDURE DELETE_ROW(P_MAP_ID IN NUMBER)

    IS
   BEGIN

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.DELETE_ROW START, MAP_ID=' ||
                                      NVL(TO_CHAR(P_MAP_ID), 'NULL'));

      -- 1. Delete the mapping row identified by MAP_ID.
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.DELETE_ROW before DELETE, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));
      DELETE FROM CUX_VENDOR_CUSTOMER_MAP
       WHERE MAP_ID = P_MAP_ID;

      -- 2. Raise NO_DATA_FOUND when the requested mapping row does not exist.
      IF (SQL%NOTFOUND) THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.DELETE_ROW record not found, MAP_ID=' ||
                                         TO_CHAR(P_MAP_ID));
         RAISE NO_DATA_FOUND;
      END IF;

      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.DELETE_ROW after DELETE, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));
      CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.DELETE_ROW END, MAP_ID=' ||
                                      TO_CHAR(P_MAP_ID));

   EXCEPTION
      WHEN OTHERS THEN
         CUX_COMMON_UTL.LOG_MSG(P_MSG => 'CUX_VENDOR_CUSTOMER_MAP_PKG.DELETE_ROW EXCEPTION: ' ||
                                         SQLERRM || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE);
         RAISE;
   END DELETE_ROW;

END CUX_VENDOR_CUSTOMER_MAP_PKG;
/
