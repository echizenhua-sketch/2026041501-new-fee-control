CREATE OR REPLACE PACKAGE CUX_OM_DELIVERY_CONC_PVT AS

   /*===============================================================
   Program Name:
       cux_om_delivery_conc_pvt
   Description:
       销售订单发运API.

   History:
       1.00  2017-12-18  庄祥鹏  Creation
   ===============================================================*/
   /*==================================================
   Procedure Name :
       process_interface
   Description:
   发运OM行全流程自动化处理,流程处理为全部挑库，不能处理部分挑库。如果有部分挑库，请先分解
   *       SO行或者WDD行。这样做是为了促进业务上原始SO行未全部发运完成前保持等待发运状态，
   *       避免oracle自动部分挑库导致的so行递归层级问题。
   *
   *       【特殊说明】：请求运行当天的库存会计期必须打开，否则即使是输入的日期是过往的打开的期间内
   *                     的日期，也不能生产物料搬运单。

   Argument:

   History:
       1.00  2017-12-18  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE PROCESS_INTERFACE(X_RETURN_STATUS OUT VARCHAR2,
                               X_MSG_COUNT     OUT NUMBER,
                               X_MSG_DATA      OUT VARCHAR2,
                               X_DELIVERY_ID   OUT NUMBER,
                               P_HEADER_ID     IN NUMBER);

   /*==================================================
   Procedure Name :
       process_line_issue
   Description:
       杂项事务处理
   Argument:

   History:
       1.00  2018-03-04  罗威达  Creation
   ==================================================*/
   PROCEDURE PROCESS_LINE_ISSUE(X_RETURN_STATUS             OUT VARCHAR2,
                                X_MSG_COUNT                 OUT NUMBER,
                                X_MSG_DATA                  OUT VARCHAR2,
                                P_INF_ORDER_HEADER_ID       IN NUMBER,
                                P_CONVERT_ORGANIZATION_ID   IN NUMBER,
                                P_CONVERT_SUBINVENTORY_CODE IN VARCHAR2, --add by Tonny.Chen 2018/3/9
                                P_CONVERT_SHIP_DATE         IN DATE,
                                P_ORDER_NUMBER              IN VARCHAR2,
                                P_HEADER_ID                 IN NUMBER);
END;
/
CREATE OR REPLACE PACKAGE BODY CUX_OM_DELIVERY_CONC_PVT AS
   /*===============================================================
   Program Name:
       cux_om_delivery_conc_pvt
   Description:
       销售订单发运API.

   History:
       1.00  2017-12-18  庄祥鹏  Creation
   ===============================================================*/

   G_PKG_NAME CONSTANT VARCHAR2(30) := 'cux_om_delivery_conc_pvt';

   /*==================================================
   Procedure Name :
       log
   Description:
        打印日志

   Argument:

   History:
       1.00  2017-09-01  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE LOG(P_MSG IN VARCHAR2) IS
   BEGIN
      FND_FILE.PUT_LINE(FND_FILE.LOG, P_MSG);
   END;

   /*==================================================
   Procedure Name :
       create_delivery_id
   Description:
        创建交货号

   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE CREATE_DELIVERY_ID(P_WDD_LINE_ID_ROWS IN WSH_UTIL_CORE.ID_TAB_TYPE,
                                P_INIT_MSG_LIST    IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                                X_DELIVERY_ID      OUT NUMBER,
                                P_WAYBILL          IN VARCHAR2,
                                P_DOCK_CODE        IN VARCHAR2,
                                P_SHIP_DATE        IN DATE, --added by zhenjin.Wu@2018-02-02
                                X_RETURN_STATUS    OUT NOCOPY VARCHAR2,
                                X_MSG_COUNT        OUT NOCOPY NUMBER,
                                X_MSG_DATA         OUT NOCOPY VARCHAR2) IS
      L_DELIVERY_ID   NUMBER;
      X_DEL_ROWS      WSH_UTIL_CORE.ID_TAB_TYPE;
      L_RETURN_STATUS VARCHAR2(100);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(2000);
      L_API_NAME      VARCHAR2(240) := 'create_delivery_id';
      L_COUNT         NUMBER;
      L_NAME          VARCHAR2(240);
      L_DELIVERY_INFO WSH_DELIVERIES_PUB.DELIVERY_PUB_REC_TYPE;
      LV_MSG_DATA     VARCHAR2(2000);
      LN_MSG_INDEX    NUMBER;
   BEGIN
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      L_MSG_DATA      := NULL;
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      L_DELIVERY_ID := NULL;
      X_DEL_ROWS.DELETE;
      IF L_DELIVERY_ID IS NULL THEN
         WSH_DELIVERY_DETAILS_PUB.AUTOCREATE_DELIVERIES(P_API_VERSION_NUMBER => 1.0,
                                                        P_INIT_MSG_LIST      => APPS.FND_API.G_TRUE,
                                                        P_COMMIT             => APPS.FND_API.G_FALSE,
                                                        X_RETURN_STATUS      => L_RETURN_STATUS,
                                                        X_MSG_COUNT          => L_MSG_COUNT,
                                                        X_MSG_DATA           => L_MSG_DATA,
                                                        P_LINE_ROWS          => P_WDD_LINE_ID_ROWS,
                                                        X_DEL_ROWS           => X_DEL_ROWS);
         IF (L_RETURN_STATUS NOT IN ('S', 'W')) THEN
            FOR I IN 1 .. L_MSG_COUNT
            LOOP
               FND_MSG_PUB.GET(P_MSG_INDEX     => I,
                               P_ENCODED       => FND_API.G_FALSE,
                               P_DATA          => LV_MSG_DATA,
                               P_MSG_INDEX_OUT => LN_MSG_INDEX);
               L_MSG_DATA := SUBSTRB(L_MSG_DATA || LV_MSG_DATA, 1, 2000);
            END LOOP;
            L_MSG_DATA      := SUBSTRB('CREATE DELIVERY ID ERROR:' || L_MSG_DATA, 1, 2000);
            L_DELIVERY_ID   := NULL;
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         ELSE
            L_DELIVERY_ID := X_DEL_ROWS(1); --新的交货号
         END IF;
      END IF;

      X_DELIVERY_ID := L_DELIVERY_ID;
      --更新waybill
      FOR REC IN (SELECT WND.DELIVERY_ID,
                         WND.NAME
                    FROM WSH_NEW_DELIVERIES WND
                   WHERE WND.DELIVERY_ID = L_DELIVERY_ID)
      LOOP
         L_DELIVERY_INFO.DELIVERY_ID := REC.DELIVERY_ID;
         L_DELIVERY_INFO.NAME        := REC.NAME;
         L_DELIVERY_INFO.WAYBILL     := P_WAYBILL;
         L_DELIVERY_INFO.DOCK_CODE   := P_DOCK_CODE;
         --added by zhenjin.Wu@2018-02-02 增加初始化挑库日期
         /*l_delivery_info.initial_pickup_date := nvl(p_ship_date,
         trunc(SYSDATE) - 1) + 1;*/ --remared by weida@20180205
         --end added by zhenjin.Wu@2018-02-02 增加初始化挑库日期

         WSH_DELIVERIES_PUB.CREATE_UPDATE_DELIVERY(P_API_VERSION_NUMBER => 1.0,
                                                   P_INIT_MSG_LIST      => FND_API.G_FALSE,
                                                   X_RETURN_STATUS      => X_RETURN_STATUS,
                                                   X_MSG_COUNT          => X_MSG_COUNT,
                                                   X_MSG_DATA           => X_MSG_DATA,
                                                   P_ACTION_CODE        => 'UPDATE',
                                                   P_DELIVERY_INFO      => L_DELIVERY_INFO,
                                                   P_DELIVERY_NAME      => L_DELIVERY_INFO.NAME,
                                                   X_DELIVERY_ID        => L_DELIVERY_ID,
                                                   X_NAME               => L_NAME);
         IF X_RETURN_STATUS <> FND_API.G_RET_STS_SUCCESS THEN
            FOR I IN 1 .. OE_MSG_PUB.COUNT_MSG
            LOOP
               OE_MSG_PUB.GET(P_MSG_INDEX     => I,
                              P_ENCODED       => FND_API.G_FALSE,
                              P_DATA          => LV_MSG_DATA,
                              P_MSG_INDEX_OUT => LN_MSG_INDEX);
               IF LV_MSG_DATA IS NOT NULL THEN
                  L_MSG_DATA := SUBSTRB(L_MSG_DATA || LV_MSG_DATA, 1, 2000);
               END IF;
            END LOOP;
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         END IF;
      END LOOP;
      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');

      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
   END;

   /*==================================================
   Procedure Name :
       release_line
   Description:
        发放SO行,创建物料搬运单

   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE RELEASE_LINE(P_DELIVERY_ID       IN NUMBER,
                          P_SUBINVENTORY_CODE IN VARCHAR2,
                          P_LOCATOR_ID        IN NUMBER,
                          P_INIT_MSG_LIST     IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS     OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT         OUT NOCOPY NUMBER,
                          X_MSG_DATA          OUT NOCOPY VARCHAR2) IS
      L_RETURN_STATUS   VARCHAR2(1);
      L_MSG_COUNT       NUMBER;
      L_MSG_DATA        VARCHAR2(2000);
      L_API_NAME        VARCHAR2(240) := 'release_line';
      LR_BATCH_INFO_REC WSH_PICKING_BATCHES_PUB.BATCH_INFO_REC;
      LV_ERROR_MESSAGE  VARCHAR2(2000);
      LV_MSG_DATA       VARCHAR2(2000);
      LN_MSG_INDEX      NUMBER;
      L_BATCH_ID        NUMBER;
      LN_REQUEST_ID     NUMBER;
      CURSOR CUR_BATCH(C_DELIVERY_ID NUMBER) IS
         SELECT DISTINCT OOH.ORG_ID                     AS ORG_ID,
                         OOH.SOLD_TO_ORG_ID             AS CUSTOMER_ID,
                         OOH.ORDER_TYPE_ID              AS ORDER_TYPE_ID,
                         OOL.SHIP_FROM_ORG_ID           AS ORGANIZATION_ID,
                         WSP.DEFAULT_STAGE_SUBINVENTORY,
                         WSP.DEFAULT_STAGE_LOCATOR_ID,
                         OOH.HEADER_ID                  OE_HEADER_ID,
                         WDA.DELIVERY_ID
           FROM OE_ORDER_HEADERS_ALL     OOH,
                OE_ORDER_LINES_ALL       OOL,
                WSH_SHIPPING_PARAMETERS  WSP,
                WSH_DELIVERY_DETAILS     WDD,
                WSH_DELIVERY_ASSIGNMENTS WDA,
                WSH_NEW_DELIVERIES       WND
          WHERE OOH.HEADER_ID = OOL.HEADER_ID
            AND OOL.SHIP_FROM_ORG_ID = WSP.ORGANIZATION_ID
            AND OOL.LINE_ID = WDD.SOURCE_LINE_ID
            AND WDD.DELIVERY_DETAIL_ID = WDA.DELIVERY_DETAIL_ID
            AND WDA.DELIVERY_ID = WND.DELIVERY_ID
            AND WND.STATUS_CODE = 'OP'
            AND WDD.RELEASED_STATUS IN ('R', 'B', 'X') -- R:等待发放  B:Backordered 延期交货, X:不需要挑库
            AND WND.DELIVERY_ID = C_DELIVERY_ID;
   BEGIN
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      --发放SO，创建MO
      FOR REC_BATCH IN CUR_BATCH(P_DELIVERY_ID)
      LOOP
         LR_BATCH_INFO_REC                          := NULL;
         LR_BATCH_INFO_REC.EXISTING_RSVS_ONLY_FLAG  := 'N';
         LR_BATCH_INFO_REC.AUTO_PICK_CONFIRM_FLAG   := 'N'; --Y 直接创建发放，并且处理物料搬运单
         LR_BATCH_INFO_REC.AUTOCREATE_DELIVERY_FLAG := 'N';
         LR_BATCH_INFO_REC.AUTODETAIL_PR_FLAG       := 'Y'; -- auto allocate (自动创建 MO 分配行)
         LR_BATCH_INFO_REC.BACKORDERS_ONLY_FLAG     := 'I'; -- I : All; E : Not Released; O: Backordered
         LR_BATCH_INFO_REC.AUTOPACK_FLAG            := 'N';
         LR_BATCH_INFO_REC.APPEND_FLAG              := 'N';
         LR_BATCH_INFO_REC.INCLUDE_PLANNED_LINES    := 'N';
         LR_BATCH_INFO_REC.TASK_PLANNING_FLAG       := 'N';

         LR_BATCH_INFO_REC.ORDER_HEADER_ID            := REC_BATCH.OE_HEADER_ID;
         LR_BATCH_INFO_REC.CUSTOMER_ID                := REC_BATCH.CUSTOMER_ID;
         LR_BATCH_INFO_REC.ORGANIZATION_ID            := REC_BATCH.ORGANIZATION_ID;
         LR_BATCH_INFO_REC.ORDER_TYPE_ID              := REC_BATCH.ORDER_TYPE_ID;
         LR_BATCH_INFO_REC.DEFAULT_STAGE_SUBINVENTORY := REC_BATCH.DEFAULT_STAGE_SUBINVENTORY;
         LR_BATCH_INFO_REC.DEFAULT_STAGE_LOCATOR_ID   := REC_BATCH.DEFAULT_STAGE_LOCATOR_ID; -- 是否受货位控制?
         LR_BATCH_INFO_REC.DELIVERY_ID                := REC_BATCH.DELIVERY_ID;

         LR_BATCH_INFO_REC.PICK_FROM_SUBINVENTORY := P_SUBINVENTORY_CODE; --挑库来源
         LR_BATCH_INFO_REC.PICK_FROM_LOCATOR_ID   := P_LOCATOR_ID; --货位

         LR_BATCH_INFO_REC.DEFAULT_STAGE_SUBINVENTORY := P_SUBINVENTORY_CODE; --挑库来源
         LR_BATCH_INFO_REC.DEFAULT_STAGE_LOCATOR_ID   := P_LOCATOR_ID; --货位

         -- 创建批
         WSH_PICKING_BATCHES_PUB.CREATE_BATCH(P_API_VERSION   => 1.0,
                                              P_INIT_MSG_LIST => APPS.FND_API.G_TRUE,
                                              P_COMMIT        => APPS.FND_API.G_FALSE,
                                              X_RETURN_STATUS => L_RETURN_STATUS,
                                              X_MSG_COUNT     => L_MSG_COUNT,
                                              X_MSG_DATA      => L_MSG_DATA,
                                              P_BATCH_REC     => LR_BATCH_INFO_REC,
                                              X_BATCH_ID      => L_BATCH_ID);

         IF L_RETURN_STATUS IN (FND_API.G_RET_STS_ERROR, FND_API.G_RET_STS_UNEXP_ERROR) THEN
            FOR I IN 1 .. OE_MSG_PUB.COUNT_MSG
            LOOP
               OE_MSG_PUB.GET(P_MSG_INDEX     => I,
                              P_ENCODED       => FND_API.G_FALSE,
                              P_DATA          => LV_MSG_DATA,
                              P_MSG_INDEX_OUT => LN_MSG_INDEX);
               IF LV_MSG_DATA IS NOT NULL THEN
                  LV_ERROR_MESSAGE := LV_ERROR_MESSAGE || CHR(13) || LV_MSG_DATA;
               END IF;
            END LOOP;
            L_MSG_DATA      := NVL(L_MSG_DATA, '#') || LV_ERROR_MESSAGE;
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            EXIT;
         END IF;

         --发放批
         WSH_PICKING_BATCHES_PUB.RELEASE_BATCH(P_API_VERSION   => 1.0,
                                               P_INIT_MSG_LIST => APPS.FND_API.G_TRUE,
                                               P_COMMIT        => APPS.FND_API.G_FALSE,
                                               X_MSG_COUNT     => L_MSG_COUNT,
                                               X_RETURN_STATUS => L_RETURN_STATUS,
                                               X_MSG_DATA      => L_MSG_DATA,
                                               P_BATCH_ID      => L_BATCH_ID,
                                               P_RELEASE_MODE  => 'ONLINE',
                                               X_REQUEST_ID    => LN_REQUEST_ID);
         IF L_RETURN_STATUS NOT IN ('S', 'W') THEN
            FOR I IN 1 .. OE_MSG_PUB.COUNT_MSG
            LOOP
               OE_MSG_PUB.GET(P_MSG_INDEX     => I,
                              P_ENCODED       => FND_API.G_FALSE,
                              P_DATA          => LV_MSG_DATA,
                              P_MSG_INDEX_OUT => LN_MSG_INDEX);
               IF LV_MSG_DATA IS NOT NULL THEN
                  LV_ERROR_MESSAGE := LV_ERROR_MESSAGE || CHR(13) || LV_MSG_DATA;
               END IF;
            END LOOP;
            L_MSG_DATA      := NVL(L_MSG_DATA, '#') || LV_ERROR_MESSAGE;
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            EXIT;
         END IF;
      END LOOP;

      IF X_RETURN_STATUS IN ('S', 'W') THEN
         NULL;
      ELSE
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
   END;

   /*==================================================
   Procedure Name :
       pick_confirm
   Description:
        挑库确认

   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE PICK_CONFIRM(P_DELIVERY_ID      IN NUMBER,
                          P_TRANSACTION_DATE IN DATE,
                          P_INIT_MSG_LIST    IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS    OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT        OUT NOCOPY NUMBER,
                          X_MSG_DATA         OUT NOCOPY VARCHAR2) IS
      L_RETURN_STATUS    VARCHAR2(100);
      L_MSG_COUNT        NUMBER;
      L_MSG_DATA         VARCHAR2(2000);
      L_API_NAME         VARCHAR2(240) := 'pick_confirm';
      LV_ERROR_MESSAGE   VARCHAR2(2000);
      LV_MSG_DATA        VARCHAR2(2000);
      LN_MSG_INDEX       NUMBER;
      LT_TROLIN_TBL      INV_MOVE_ORDER_PUB.TROLIN_TBL_TYPE;
      LN_MO_LINE_ID      NUMBER;
      LT_MMTT_TBL        INV_MO_LINE_DETAIL_UTIL.G_MMTT_TBL_TYPE;
      LT_MOLD_TBL        INV_MO_LINE_DETAIL_UTIL.G_MMTT_TBL_TYPE;
      LT_OUT_TROLIN_TBL  INV_MOVE_ORDER_PUB.TROLIN_TBL_TYPE;
      LN_ACCT_PERIOD_ID  NUMBER;
      L_TRANSACTION_DATE DATE;

      CURSOR CUR_MO_LINE(C_DELIVERY_ID IN NUMBER) IS
         SELECT WDD.MOVE_ORDER_LINE_ID,
                OOL.SHIP_FROM_ORG_ID ORGANIZATION_ID
           FROM OE_ORDER_LINES_ALL       OOL,
                WSH_DELIVERY_DETAILS     WDD,
                WSH_DELIVERY_ASSIGNMENTS WDA,
                WSH_NEW_DELIVERIES       WND,
                MTL_TXN_REQUEST_LINES    RL,
                MTL_TXN_REQUEST_HEADERS  RH
          WHERE OOL.LINE_ID = WDD.SOURCE_LINE_ID
            AND WDD.MOVE_ORDER_LINE_ID = RL.LINE_ID
            AND RL.HEADER_ID = RH.HEADER_ID
            AND WDD.DELIVERY_DETAIL_ID = WDA.DELIVERY_DETAIL_ID
            AND WDA.DELIVERY_ID = WND.DELIVERY_ID
            AND WND.STATUS_CODE = 'OP'
            AND WDD.RELEASED_STATUS = 'S' -- S:Submitted?to?Warehouse
            AND WND.DELIVERY_ID = C_DELIVERY_ID;
   BEGIN
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      /*******************************************************************************
      *  如果需要修改物料搬运单信息，或者指定批次序列，则在此处添加
      ********************************************************************************/

      FOR REC_MO_LINE IN CUR_MO_LINE(P_DELIVERY_ID)
      LOOP
         LN_MO_LINE_ID := REC_MO_LINE.MOVE_ORDER_LINE_ID;
         LT_TROLIN_TBL.DELETE;
         LT_TROLIN_TBL := INV_TROLIN_UTIL.QUERY_ROWS(P_LINE_ID => LN_MO_LINE_ID); --Move Order Line ID
         LT_MOLD_TBL   := INV_MO_LINE_DETAIL_UTIL.QUERY_ROWS(P_LINE_ID => LN_MO_LINE_ID);

         --会计期
         BEGIN
            L_TRANSACTION_DATE := TRUNC(P_TRANSACTION_DATE);
            SELECT P.ACCT_PERIOD_ID
              INTO LN_ACCT_PERIOD_ID
              FROM ORG_ACCT_PERIODS P
             WHERE ORGANIZATION_ID = REC_MO_LINE.ORGANIZATION_ID
               AND L_TRANSACTION_DATE BETWEEN P.PERIOD_START_DATE AND P.SCHEDULE_CLOSE_DATE
               AND P.OPEN_FLAG = 'Y';
         EXCEPTION
            WHEN OTHERS THEN
               BEGIN
                  L_TRANSACTION_DATE := TRUNC(SYSDATE);
                  SELECT P.ACCT_PERIOD_ID
                    INTO LN_ACCT_PERIOD_ID
                    FROM ORG_ACCT_PERIODS P
                   WHERE ORGANIZATION_ID = REC_MO_LINE.ORGANIZATION_ID
                     AND L_TRANSACTION_DATE BETWEEN P.PERIOD_START_DATE AND P.SCHEDULE_CLOSE_DATE
                     AND P.OPEN_FLAG = 'Y';
               EXCEPTION
                  WHEN OTHERS THEN
                     LN_ACCT_PERIOD_ID := -1;
                     L_MSG_DATA        := 'THE INV PERIOD OF THE ORGANIZATION：' ||
                                          REC_MO_LINE.ORGANIZATION_ID || 'TRANSACTION DATE：' ||
                                          P_TRANSACTION_DATE || 'DID NOT OPEN.';
                     X_RETURN_STATUS   := FND_API.G_RET_STS_UNEXP_ERROR;
                     EXIT;
               END;
         END;

         FOR J IN 1 .. LT_MOLD_TBL.COUNT
         LOOP
            LT_MOLD_TBL(J).TRANSACTION_DATE := P_TRANSACTION_DATE; --事务处理时间
            IF LN_ACCT_PERIOD_ID > 0 THEN
               LT_MOLD_TBL(J).ACCT_PERIOD_ID := LN_ACCT_PERIOD_ID;
            END IF;
         END LOOP;

         INV_PICK_WAVE_PICK_CONFIRM_PUB.PICK_CONFIRM(P_API_VERSION_NUMBER => 1.0,
                                                     P_INIT_MSG_LIST      => FND_API.G_TRUE,
                                                     P_COMMIT             => FND_API.G_FALSE,
                                                     X_RETURN_STATUS      => L_RETURN_STATUS,
                                                     X_MSG_COUNT          => L_MSG_COUNT,
                                                     X_MSG_DATA           => L_MSG_DATA,
                                                     P_MOVE_ORDER_TYPE    => NULL,
                                                     P_TRANSACTION_MODE   => 1,
                                                     P_TROLIN_TBL         => LT_TROLIN_TBL,
                                                     P_MOLD_TBL           => LT_MOLD_TBL,
                                                     X_MMTT_TBL           => LT_MMTT_TBL,
                                                     X_TROLIN_TBL         => LT_OUT_TROLIN_TBL,
                                                     P_TRANSACTION_DATE   => P_TRANSACTION_DATE);
         IF L_RETURN_STATUS NOT IN ('S', 'W') THEN
            FOR I IN 1 .. OE_MSG_PUB.COUNT_MSG
            LOOP
               OE_MSG_PUB.GET(P_MSG_INDEX     => I,
                              P_ENCODED       => FND_API.G_FALSE,
                              P_DATA          => LV_MSG_DATA,
                              P_MSG_INDEX_OUT => LN_MSG_INDEX);
               IF LV_MSG_DATA IS NOT NULL THEN
                  LV_ERROR_MESSAGE := LV_ERROR_MESSAGE || CHR(13) || LV_MSG_DATA;
               END IF;
            END LOOP;
            L_MSG_DATA      := 'SALES ORDER PICK CONFIRM ERROR,DELIVERY ID：' || P_DELIVERY_ID || '.' ||
                               NVL(L_MSG_DATA, '#') || LV_ERROR_MESSAGE;
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            EXIT;
         END IF;
      END LOOP;

      IF X_RETURN_STATUS IN ('S', 'W') THEN
         NULL;
      ELSE
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
   END;

   /*==================================================
   Procedure Name :
       ship_confirm
   Description:
        发运确认

   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE SHIP_CONFIRM(P_DELIVERY_ID      IN NUMBER,
                          P_TRANSACTION_DATE IN DATE,
                          P_INIT_MSG_LIST    IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS    OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT        OUT NOCOPY NUMBER,
                          X_MSG_DATA         OUT NOCOPY VARCHAR2) IS
      L_API_NAME      VARCHAR2(240) := 'ship_confirm';
      L_RETURN_STATUS VARCHAR2(100);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(2000);

      LV_DELIVERY_NAME           VARCHAR2(30);
      X_TRIP_ID                  VARCHAR2(30);
      X_TRIP_NAME                VARCHAR2(30);
      LV_SC_ACTION_FLAG          VARCHAR2(10);
      LV_SC_INTRANSIT_FLAG       VARCHAR2(10);
      LV_SC_CLOSE_TRIP_FLAG      VARCHAR2(10);
      LV_SC_CREATE_BOL_FLAG      VARCHAR2(10);
      LV_SC_STAGE_DEL_FLAG       VARCHAR2(10);
      LV_SC_TRIP_SHIP_METHOD     VARCHAR2(30);
      LD_SC_ACTUAL_DEP_DATE      DATE;
      LN_SC_REPORT_SET_ID        NUMBER;
      LV_SC_DEFER_INTERFACE_FLAG VARCHAR2(1);
      LV_SC_SEND_945_FLAG        VARCHAR2(10);

      LV_ERROR_MESSAGE VARCHAR2(2000);
      LV_MSG_DATA      VARCHAR2(2000);
      LN_MSG_INDEX     NUMBER;

   BEGIN
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      BEGIN
         SELECT WND.NAME,
                CR.ACTION_FLAG,
                CR.AC_INTRANSIT_FLAG,
                CR.AC_CLOSE_TRIP_FLAG,
                CR.MC_BOL_FLAG,
                CR.STAGE_DEL_FLAG,
                CR.SHIP_METHOD_CODE,
                P_TRANSACTION_DATE,
                CR.REPORT_SET_ID,
                CR.AC_DEFER_INTERFACE_FLAG,
                CR.SEND_945_FLAG
           INTO LV_DELIVERY_NAME,
                LV_SC_ACTION_FLAG, -- S:Ship entered quantity. B:Backorder
                LV_SC_INTRANSIT_FLAG,
                LV_SC_CLOSE_TRIP_FLAG, -- Close the trip after ship confirm
                LV_SC_CREATE_BOL_FLAG,
                LV_SC_STAGE_DEL_FLAG,
                LV_SC_TRIP_SHIP_METHOD,
                LD_SC_ACTUAL_DEP_DATE, --实际发运日期
                LN_SC_REPORT_SET_ID,
                LV_SC_DEFER_INTERFACE_FLAG, -- 延迟连接 Y/N
                LV_SC_SEND_945_FLAG
           FROM WSH.WSH_SHIPPING_PARAMETERS WSP,
                WSH.WSH_SHIP_CONFIRM_RULES  CR,
                WSH.WSH_NEW_DELIVERIES      WND
          WHERE WND.DELIVERY_ID = P_DELIVERY_ID
            AND WND.STATUS_CODE = 'OP'
            AND WSP.ORGANIZATION_ID = WND.ORGANIZATION_ID
            AND WSP.SHIP_CONFIRM_RULE_ID = CR.SHIP_CONFIRM_RULE_ID;
      EXCEPTION
         WHEN OTHERS THEN
            L_MSG_DATA      := 'GETTING THE INV ORGANIZATION SHIPPING PARAMETERS FOR DELIVERY ID：' ||
                               P_DELIVERY_ID || ' ERROR.';
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END;
      WSH_DELIVERIES_PUB.DELIVERY_ACTION(P_API_VERSION_NUMBER      => 1,
                                         P_INIT_MSG_LIST           => FND_API.G_TRUE,
                                         X_RETURN_STATUS           => L_RETURN_STATUS,
                                         X_MSG_COUNT               => L_MSG_COUNT,
                                         X_MSG_DATA                => L_MSG_DATA,
                                         P_ACTION_CODE             => 'CONFIRM',
                                         P_DELIVERY_ID             => P_DELIVERY_ID,
                                         P_DELIVERY_NAME           => LV_DELIVERY_NAME,
                                         P_SC_ACTION_FLAG          => LV_SC_ACTION_FLAG, -- S -- Ship entered quantity      A all quantity
                                         P_SC_INTRANSIT_FLAG       => LV_SC_INTRANSIT_FLAG, --'N',
                                         P_SC_CLOSE_TRIP_FLAG      => LV_SC_CLOSE_TRIP_FLAG,
                                         P_SC_CREATE_BOL_FLAG      => LV_SC_CREATE_BOL_FLAG, --'N',
                                         P_SC_STAGE_DEL_FLAG       => LV_SC_STAGE_DEL_FLAG, --'Y',
                                         P_SC_TRIP_SHIP_METHOD     => LV_SC_TRIP_SHIP_METHOD, -- CP,GROUD
                                         P_SC_ACTUAL_DEP_DATE      => LD_SC_ACTUAL_DEP_DATE,
                                         P_SC_REPORT_SET_ID        => LN_SC_REPORT_SET_ID,
                                         P_SC_REPORT_SET_NAME      => NULL,
                                         P_SC_DEFER_INTERFACE_FLAG => LV_SC_DEFER_INTERFACE_FLAG,
                                         P_SC_SEND_945_FLAG        => LV_SC_SEND_945_FLAG,
                                         P_SC_RULE_ID              => NULL,
                                         P_SC_RULE_NAME            => NULL,
                                         P_WV_OVERRIDE_FLAG        => NULL, --'N',
                                         X_TRIP_ID                 => X_TRIP_ID,
                                         X_TRIP_NAME               => X_TRIP_NAME);
      IF L_RETURN_STATUS NOT IN ('S', 'W') THEN
         FOR I IN 1 .. L_MSG_COUNT /*x_msg_count*/
         LOOP
            FND_MSG_PUB.GET(P_MSG_INDEX     => I,
                            P_ENCODED       => FND_API.G_FALSE,
                            P_DATA          => LV_MSG_DATA,
                            P_MSG_INDEX_OUT => LN_MSG_INDEX);
            IF LV_MSG_DATA IS NOT NULL THEN
               LV_ERROR_MESSAGE := LV_ERROR_MESSAGE || CHR(13) || LV_MSG_DATA;
            END IF;
         END LOOP;
         L_MSG_DATA      := NVL(L_MSG_DATA, '#') || LV_ERROR_MESSAGE;
         X_MSG_COUNT     := L_MSG_COUNT;
         X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || NVL(L_MSG_DATA, '#');
   END;

   /*==================================================
   Procedure Name :

   Description:


   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE CONNTECT_WRP(P_DELIVERY_ID   IN NUMBER,
                          P_INIT_MSG_LIST IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_RETURN_STATUS OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT     OUT NOCOPY NUMBER,
                          X_MSG_DATA      OUT NOCOPY VARCHAR2) IS
      L_API_NAME      VARCHAR2(240) := 'CONNTECT_WRP';
      L_RETURN_STATUS VARCHAR2(100);
      L_MSG_DATA      VARCHAR2(2000);
   BEGIN
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;

      FOR REC_DELIVERY IN (SELECT WND.DELIVERY_ID
                             FROM WSH_DELIVERY_DETAILS     WDD,
                                  WSH_DELIVERY_ASSIGNMENTS WDA,
                                  WSH_NEW_DELIVERIES       WND
                            WHERE WDD.DELIVERY_DETAIL_ID = WDA.DELIVERY_DETAIL_ID
                              AND WDA.DELIVERY_ID = WND.DELIVERY_ID
                              AND WDD.RELEASED_STATUS IN ('C')
                              AND WND.DELIVERY_ID = P_DELIVERY_ID)
      LOOP
         -- 提交连接行程停靠站
         WSH_SHIP_CONFIRM_ACTIONS.INTERFACE_ALL_WRP(ERRBUF        => L_MSG_DATA,
                                                    RETCODE       => L_RETURN_STATUS,
                                                    P_MODE        => 'ALL',
                                                    P_DELIVERY_ID => REC_DELIVERY.DELIVERY_ID,
                                                    P_LOG_LEVEL   => 0);
         IF (L_RETURN_STATUS <> '0') THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_UNEXP_ERROR;
            RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
         ELSE
            X_RETURN_STATUS := FND_API.G_RET_STS_SUCCESS;
            L_MSG_DATA      := NULL;
         END IF;
      END LOOP;
      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA;
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA;
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA;
   END;
   /*==================================================
   Procedure Name :
       split_line
   Description:
        分解发运事务处理行

   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE SPLIT_LINE(P_FROM_DETAIL_ID  IN NUMBER,
                        P_INIT_MSG_LIST   IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                        X_RETURN_STATUS   OUT NOCOPY VARCHAR2,
                        X_MSG_COUNT       OUT NOCOPY NUMBER,
                        X_MSG_DATA        OUT NOCOPY VARCHAR2,
                        X_NEW_DETAIL_ID   OUT NUMBER,
                        X_SPLIT_QUANTITY  IN OUT NUMBER,
                        X_SPLIT_QUANTITY2 IN OUT NUMBER) IS
      L_API_NAME VARCHAR2(240) := 'split_line';
      L_MSG_DATA VARCHAR2(2000);
   BEGIN
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
      WSH_DELIVERY_DETAILS_PUB.SPLIT_LINE(P_API_VERSION      => 1.0,
                                          P_INIT_MSG_LIST    => P_INIT_MSG_LIST,
                                          P_COMMIT           => FND_API.G_FALSE,
                                          P_VALIDATION_LEVEL => NULL,
                                          X_RETURN_STATUS    => X_RETURN_STATUS,
                                          X_MSG_COUNT        => X_MSG_COUNT,
                                          X_MSG_DATA         => X_MSG_DATA,
                                          P_FROM_DETAIL_ID   => P_FROM_DETAIL_ID,
                                          X_NEW_DETAIL_ID    => X_NEW_DETAIL_ID,
                                          X_SPLIT_QUANTITY   => X_SPLIT_QUANTITY,
                                          X_SPLIT_QUANTITY2  => X_SPLIT_QUANTITY2);
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA;
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA;
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA;
   END;
   /*==================================================
   Procedure Name :
       process_line
   Description:
       根据WDD主键进行发运明细行处理

   Argument:

   History:
       1.00  2017-12-19  庄祥鹏  Creation
   ==================================================*/

   PROCEDURE PROCESS_LINE(P_WDD_LINE_ID_ROWS  IN WSH_UTIL_CORE.ID_TAB_TYPE,
                          P_WAYBILL           IN VARCHAR2,
                          P_DOCK_CODE         IN VARCHAR2,
                          P_TRANSACTION_DATE  IN DATE, --事务处理时间
                          P_SUBINVENTORY_CODE IN VARCHAR2, --挑库来源子库
                          P_SHIP_DATE         IN DATE, --added by zhenjin.Wu@2018-02-02
                          P_LOCATOR_ID        IN NUMBER,
                          P_INIT_MSG_LIST     IN VARCHAR2 DEFAULT FND_API.G_FALSE,
                          X_DELIVERY_ID       OUT NUMBER,
                          X_RETURN_STATUS     OUT NOCOPY VARCHAR2,
                          X_MSG_COUNT         OUT NOCOPY NUMBER,
                          X_MSG_DATA          OUT NOCOPY VARCHAR2) IS
      L_API_NAME      VARCHAR2(240) := 'process_line';
      L_RETURN_STATUS VARCHAR2(1);
      L_MSG_COUNT     NUMBER;
      L_MSG_DATA      VARCHAR2(2000);
   BEGIN
      SAVEPOINT PROCESS_LINE; --added by weida@20180326
      -- start activity to HAND-CHINA savepoint, check compatibility
      -- and initialize message list, include debug message hint to enter api
      X_RETURN_STATUS := CUX_API.START_ACTIVITY(P_PKG_NAME      => G_PKG_NAME,
                                                P_API_NAME      => L_API_NAME,
                                                P_INIT_MSG_LIST => P_INIT_MSG_LIST);
      -- check if activity started successfully
      IF (X_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR) THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      ELSIF (X_RETURN_STATUS = FND_API.G_RET_STS_ERROR) THEN
         RAISE FND_API.G_EXC_ERROR;
      END IF;
      --01 创建SO发放批，交货号
      LOG('3.1-Start to create_delivery_id');
      CREATE_DELIVERY_ID(P_WDD_LINE_ID_ROWS => P_WDD_LINE_ID_ROWS,
                         P_INIT_MSG_LIST    => P_INIT_MSG_LIST,
                         X_DELIVERY_ID      => X_DELIVERY_ID,
                         P_WAYBILL          => P_WAYBILL,
                         P_DOCK_CODE        => P_DOCK_CODE,
                         P_SHIP_DATE        => P_SHIP_DATE, --added by zhenjin.Wu@2018-02-02
                         X_RETURN_STATUS    => L_RETURN_STATUS,
                         X_MSG_COUNT        => L_MSG_COUNT,
                         X_MSG_DATA         => L_MSG_DATA);
      LOG('3.1-End to create_delivery_id:' || L_RETURN_STATUS);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      --02 发放SO行
      LOG('3.2-Start to release_line');
      RELEASE_LINE(P_DELIVERY_ID       => X_DELIVERY_ID,
                   P_SUBINVENTORY_CODE => P_SUBINVENTORY_CODE,
                   P_LOCATOR_ID        => P_LOCATOR_ID,
                   P_INIT_MSG_LIST     => P_INIT_MSG_LIST,
                   X_RETURN_STATUS     => L_RETURN_STATUS,
                   X_MSG_COUNT         => L_MSG_COUNT,
                   X_MSG_DATA          => L_MSG_DATA);
      LOG('3.2-End to release_line:' || L_RETURN_STATUS);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      --03 处理物料搬运单，挑库确认
      LOG('3.3-Start to pick_confirm');
      PICK_CONFIRM(P_DELIVERY_ID      => X_DELIVERY_ID,
                   P_TRANSACTION_DATE => P_TRANSACTION_DATE,
                   P_INIT_MSG_LIST    => P_INIT_MSG_LIST,
                   X_RETURN_STATUS    => L_RETURN_STATUS,
                   X_MSG_COUNT        => L_MSG_COUNT,
                   X_MSG_DATA         => L_MSG_DATA);
      LOG('3.3-End to pick_confirm:' || L_RETURN_STATUS);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      --04 发运确认,连接停靠站
      LOG('3.4-Start to ship_confirm');
      SHIP_CONFIRM(P_DELIVERY_ID      => X_DELIVERY_ID,
                   P_TRANSACTION_DATE => P_TRANSACTION_DATE,
                   P_INIT_MSG_LIST    => P_INIT_MSG_LIST,
                   X_RETURN_STATUS    => L_RETURN_STATUS,
                   X_MSG_COUNT        => L_MSG_COUNT,
                   X_MSG_DATA         => L_MSG_DATA);
      LOG('3.4-End to ship_confirm:' || L_RETURN_STATUS);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;
      --05 连接行程停靠站
      LOG('3.5-Start to conntect_wrp');
      CONNTECT_WRP(P_DELIVERY_ID   => X_DELIVERY_ID,
                   P_INIT_MSG_LIST => P_INIT_MSG_LIST,
                   X_RETURN_STATUS => L_RETURN_STATUS,
                   X_MSG_COUNT     => L_MSG_COUNT,
                   X_MSG_DATA      => L_MSG_DATA);
      LOG('3.5-End to conntect_wrp:' || L_RETURN_STATUS);
      IF L_RETURN_STATUS = FND_API.G_RET_STS_ERROR THEN
         RAISE FND_API.G_EXC_ERROR;
      ELSIF L_RETURN_STATUS = FND_API.G_RET_STS_UNEXP_ERROR THEN
         RAISE FND_API.G_EXC_UNEXPECTED_ERROR;
      END IF;

      X_RETURN_STATUS := CUX_API.END_ACTIVITY(P_PKG_NAME  => G_PKG_NAME,
                                              P_API_NAME  => L_API_NAME,
                                              X_MSG_COUNT => X_MSG_COUNT,
                                              X_MSG_DATA  => X_MSG_DATA);
   EXCEPTION
      WHEN FND_API.G_EXC_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_ERROR,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA || SQLERRM;
         ROLLBACK TO PROCESS_LINE; --added by weida@20180326
      WHEN FND_API.G_EXC_UNEXPECTED_ERROR THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_UNEXP,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA || SQLERRM;
         ROLLBACK TO PROCESS_LINE; --added by weida@20180326
      WHEN OTHERS THEN
         X_RETURN_STATUS := CUX_API.HANDLE_EXCEPTIONS(P_PKG_NAME  => G_PKG_NAME,
                                                      P_API_NAME  => L_API_NAME,
                                                      P_EXC_NAME  => CUX_API.G_EXC_NAME_OTHERS,
                                                      X_MSG_COUNT => X_MSG_COUNT,
                                                      X_MSG_DATA  => X_MSG_DATA);
         X_MSG_DATA      := X_MSG_DATA || '#' || L_MSG_DATA || SQLERRM;
         ROLLBACK TO PROCESS_LINE; --added by weida@20180326
   END;
   /*==================================================
   Procedure Name :
       process_interface
   Description:
   发运OM行全流程自动化处理,流程处理为全部挑库，不能处理部分挑库。如果有部分挑库，请先分解
   *       SO行或者WDD行。这样做是为了促进业务上原始SO行未全部发运完成前保持等待发运状态，
   *       避免oracle自动部分挑库导致的so行递归层级问题。
   *
   *       【特殊说明】：请求运行当天的库存会计期必须打开，否则即使是输入的日期是过往的打开的期间内
   *                     的日期，也不能生产物料搬运单。

   Argument:

   History:
       1.00  2017-12-18  庄祥鹏  Creation
   ==================================================*/
   PROCEDURE PROCESS_INTERFACE(X_RETURN_STATUS OUT VARCHAR2,
                               X_MSG_COUNT     OUT NUMBER,
                               X_MSG_DATA      OUT VARCHAR2,
                               X_DELIVERY_ID   OUT NUMBER,
                               P_HEADER_ID     IN NUMBER) IS
      L_LINE_ROWS          WSH_UTIL_CORE.ID_TAB_TYPE;
      L_DELIVERY_DETAIL_ID NUMBER;
      L_DELIVERY_QUANTITY  NUMBER;
      L_SPLIT_QUANTITY2    NUMBER;
      L_INDEX              NUMBER;
      L_LOCATOR_ID         NUMBER;
      X_NEW_DETAIL_ID      NUMBER;

      L_WAYBILL           VARCHAR2(240);
      L_DOCK_CODE         VARCHAR2(240);
      L_TRANSACTION_DATE  DATE;
      L_SUBINVENTORY_CODE VARCHAR2(240);
      L_SHIP_DATE         DATE; --added by zhenjin.Wu@2018-02-02
      L_EDI_FLAG          VARCHAR2(240); --added by weida@20180326
      L_COUNT             NUMBER; --added by weida@20180412

      CURSOR CUR_INF IS
         SELECT T.DETAIL_ID,
                T.ORDER_HEADER_ID   ORDER_HEADER_ID,
                T.ORDER_LINE_ID     ORDER_LINE_ID,
                T.QUANTITY          QUANTITY,
                T.TRANSACTION_DATE  TRANSACTION_DATE,
                T.SUBINVENTORY_CODE SUBINVENTORY_CODE,
                H.INVOICE_NUMBER    WAYBILL,
                H.ORDER_NUMBER, --added by weida@20180326
                H.CUST_PO_NUMBER, --added by weida@20180412
                H.BILL_TO, --added by weida@20180412
                H.SHIP_TO, --added by weida@20180412
                H.SCAC_CODE,
                H.SHIP_DATE --added by zhenjin.Wu@2018-02-02
           FROM CUX.CUX_OM_DELIVERY_DETAIL_INF T,
                CUX.CUX_OM_DELIVERY_HEADER_INF H
          WHERE T.RUN_BATCH_ID = FND_GLOBAL.CONC_REQUEST_ID
            AND T.HEADER_ID = P_HEADER_ID
            AND T.HEADER_ID = H.HEADER_ID
            AND T.PROCESS_STATUS = 'ENTER';

      CURSOR CUR_WDD(P_ORDER_HEADER_ID IN NUMBER,
                     P_ORDER_LINE_ID   IN NUMBER) IS
         SELECT T.DELIVERY_DETAIL_ID,
                T.REQUESTED_QUANTITY
           FROM WSH_DELIVERY_DETAILS     T,
                WSH_DELIVERY_ASSIGNMENTS WDA
          WHERE T.SOURCE_HEADER_ID = P_ORDER_HEADER_ID
            AND T.SOURCE_LINE_ID = P_ORDER_LINE_ID
            AND WDA.DELIVERY_DETAIL_ID = T.DELIVERY_DETAIL_ID
            AND WDA.DELIVERY_ID IS NULL
            AND T.SHIPPED_QUANTITY IS NULL
          ORDER BY T.REQUESTED_QUANTITY;
      L_PROCESS_STATUS    VARCHAR2(40);
      L_ERROR_MESSAGE     VARCHAR2(2000);
      L_DETAIL_INF_STATUS VARCHAR2(40);
   BEGIN
      --to do
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;
      L_INDEX         := 0;
      IF FND_GLOBAL.CONC_REQUEST_ID = '-1' THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := SUBSTRB(X_MSG_DATA || 'conc_request_id can not be -1.', 1, 2000);
         RETURN;
      END IF;
      LOG('0.0-Start for header id[' || P_HEADER_ID || '].');
      L_LINE_ROWS.DELETE;
      FOR REC_INF IN CUR_INF
      LOOP
         BEGIN
            SELECT T.DELIVERY_DETAIL_ID
              INTO L_DELIVERY_DETAIL_ID
              FROM WSH_DELIVERY_DETAILS T
             WHERE T.SOURCE_HEADER_ID = REC_INF.ORDER_HEADER_ID
               AND T.SOURCE_LINE_ID = REC_INF.ORDER_LINE_ID
               AND T.SHIPPED_QUANTITY IS NULL
               AND T.REQUESTED_QUANTITY = REC_INF.QUANTITY
               AND ROWNUM = 1;
         EXCEPTION
            WHEN OTHERS THEN
               L_DELIVERY_DETAIL_ID := NULL;
         END;
         IF L_DELIVERY_DETAIL_ID IS NOT NULL THEN
            L_INDEX := L_INDEX + 1;
            L_LINE_ROWS(L_INDEX) := L_DELIVERY_DETAIL_ID;
            LOG('1.0-Start to ready the data with l_index[' || L_INDEX ||
                '],l_delivery_detail_id[' || L_DELIVERY_DETAIL_ID || '].');
         ELSE
            --拼接多行发运行的数量，让它们的总和刚好等于我们需要发运的数量
            L_DELIVERY_QUANTITY := REC_INF.QUANTITY;
            FOR REC_WDD IN CUR_WDD(REC_INF.ORDER_HEADER_ID, REC_INF.ORDER_LINE_ID)
            LOOP
               IF REC_WDD.REQUESTED_QUANTITY > L_DELIVERY_QUANTITY THEN
                  SPLIT_LINE(P_FROM_DETAIL_ID  => REC_WDD.DELIVERY_DETAIL_ID,
                             P_INIT_MSG_LIST   => FND_API.G_TRUE,
                             X_RETURN_STATUS   => X_RETURN_STATUS,
                             X_MSG_COUNT       => X_MSG_COUNT,
                             X_MSG_DATA        => X_MSG_DATA,
                             X_NEW_DETAIL_ID   => X_NEW_DETAIL_ID,
                             X_SPLIT_QUANTITY  => L_DELIVERY_QUANTITY,
                             X_SPLIT_QUANTITY2 => L_SPLIT_QUANTITY2);
                  IF X_RETURN_STATUS <> 'S' THEN
                     L_DETAIL_INF_STATUS := 'ERROR';
                     RETURN;
                  ELSE
                     L_DETAIL_INF_STATUS := 'COMPLETE';
                  END IF;
                  L_INDEX := L_INDEX + 1;
                  L_LINE_ROWS(L_INDEX) := X_NEW_DETAIL_ID;
                  LOG('1.0-Start to ready the data with l_index[' || L_INDEX ||
                      '],l_delivery_detail_id[' || X_NEW_DETAIL_ID || '].');
                  EXIT;
               ELSIF REC_WDD.REQUESTED_QUANTITY = L_DELIVERY_QUANTITY THEN
                  L_INDEX := L_INDEX + 1;
                  L_LINE_ROWS(L_INDEX) := REC_WDD.DELIVERY_DETAIL_ID;
                  LOG('1.0-Start to ready the data with l_index[' || L_INDEX ||
                      '],l_delivery_detail_id[' || X_NEW_DETAIL_ID || '].');
                  EXIT;
               ELSIF REC_WDD.REQUESTED_QUANTITY < L_DELIVERY_QUANTITY THEN
                  L_INDEX := L_INDEX + 1;
                  L_LINE_ROWS(L_INDEX) := REC_WDD.DELIVERY_DETAIL_ID;
                  L_DELIVERY_QUANTITY := L_DELIVERY_QUANTITY - REC_WDD.REQUESTED_QUANTITY;
                  LOG('1.0-Start to ready the data with l_index[' || L_INDEX ||
                      '],l_delivery_detail_id[' || X_NEW_DETAIL_ID || '].');
               END IF;
            END LOOP;
         END IF;
         CUX_OM_DELIVERY_INF_PVT.UPDATE_DETAIL(P_DETAIL_ID       => REC_INF.DETAIL_ID,
                                               P_PROCESS_STATUS  => NVL(L_DETAIL_INF_STATUS,
                                                                        'COMPLETE'),
                                               P_PROCESS_MESSAGE => X_MSG_DATA,
                                               X_PROCESS_STATUS  => L_PROCESS_STATUS,
                                               X_ERROR_MESSAGE   => L_ERROR_MESSAGE);
         IF L_PROCESS_STATUS <> 'S' THEN
            X_RETURN_STATUS := 'E';
            X_MSG_DATA      := SUBSTRB(X_MSG_DATA || L_ERROR_MESSAGE, 1, 2000);
         END IF;
         IF X_RETURN_STATUS <> 'S' THEN
            RETURN;
         END IF;

         --非EDI客户的waybill要加后缀M modified by weida@20180326 begin
         --added by weida@20180412 begin
         SELECT COUNT(1)
           INTO L_COUNT
           FROM CUX.CUX_OM_ORDER_HEADER_INF T
          WHERE T.CUST_PO_NUMBER = REC_INF.CUST_PO_NUMBER
            AND T.BILL_TO = REC_INF.BILL_TO
            AND T.PROCESS_STATUS = 'COMPLETE';

         IF L_COUNT = 0 THEN
            X_RETURN_STATUS := 'E';
            X_MSG_DATA      := SUBSTRB(X_MSG_DATA ||
                                       'No data found when querying the 940 edi flag by Cust po number[' ||
                                       REC_INF.CUST_PO_NUMBER || '], bill to[' || REC_INF.BILL_TO || '].',
                                       1,
                                       2000);
            RETURN;
         ELSIF L_COUNT = 1 THEN
            SELECT T.EDI_FLAG
              INTO L_EDI_FLAG
              FROM CUX_OM_ORDER_HEADER_INF T
             WHERE T.CUST_PO_NUMBER = REC_INF.CUST_PO_NUMBER
               AND T.BILL_TO = REC_INF.BILL_TO
               AND T.PROCESS_STATUS = 'COMPLETE';

         ELSIF L_COUNT > 1 THEN
            SELECT COUNT(1)
              INTO L_COUNT
              FROM CUX.CUX_OM_ORDER_HEADER_INF T
             WHERE T.CUST_PO_NUMBER = REC_INF.CUST_PO_NUMBER
               AND T.SHIP_TO = REC_INF.SHIP_TO
               AND T.PROCESS_STATUS = 'COMPLETE';

            IF L_COUNT = 0 THEN
               X_RETURN_STATUS := 'E';
               X_MSG_DATA      := SUBSTRB(X_MSG_DATA ||
                                          'No data found when querying the 940 edi flag by Cust po number[' ||
                                          REC_INF.CUST_PO_NUMBER || '], ship to[' ||
                                          REC_INF.SHIP_TO || '].',
                                          1,
                                          2000);
               RETURN;
            ELSIF L_COUNT = 1 THEN
               SELECT T.EDI_FLAG
                 INTO L_EDI_FLAG
                 FROM CUX_OM_ORDER_HEADER_INF T
                WHERE T.CUST_PO_NUMBER = REC_INF.CUST_PO_NUMBER
                  AND T.SHIP_TO = REC_INF.SHIP_TO
                  AND T.PROCESS_STATUS = 'COMPLETE';
            ELSIF L_COUNT > 1 THEN
               X_RETURN_STATUS := 'E';
               X_MSG_DATA      := SUBSTRB(X_MSG_DATA ||
                                          'Too many rows when querying the 940 edi flag by Cust po number[' ||
                                          REC_INF.CUST_PO_NUMBER || '], ship to[' ||
                                          REC_INF.SHIP_TO || '].',
                                          1,
                                          2000);
               RETURN;
            END IF;
         END IF;

         /*BEGIN
           SELECT t.edi_flag
             INTO l_edi_flag
             FROM cux_om_order_header_inf t
            WHERE t.order_number = rec_inf.order_number
              AND t.process_status = 'COMPLETE';
         EXCEPTION
           WHEN NO_DATA_FOUND THEN
             x_return_status := 'E';
             x_msg_data      := substrb(x_msg_data || 'No data found when querying the 940 edi flag by order number[' || rec_inf.order_number || '].' ,
                                        1,
                                        2000);
             RETURN;
           WHEN TOO_MANY_ROWS THEN
             x_return_status := 'E';
             x_msg_data      := substrb(x_msg_data || 'Too many rows when querying the 940 edi flag by order number[' || rec_inf.order_number || '].',
                                        1,
                                        2000);
             RETURN;
           WHEN OTHERS THEN
             x_return_status := 'E';
             x_msg_data      := substrb(x_msg_data || 'Error occurs when querying the 940 edi flag by order number[' || rec_inf.order_number || '].',
                                        1,
                                        2000);
             RETURN;
         END;*/ --remarked by weida@20180412

         IF L_EDI_FLAG = 'Y' THEN
            L_WAYBILL := REC_INF.WAYBILL;
         ELSIF L_EDI_FLAG = 'N' THEN
            L_WAYBILL := REC_INF.WAYBILL || 'M';
         END IF;
         --l_waybill           := rec_inf.waybill;
         --非EDI客户的waybill要加后缀M modified by weida@20180326 end

         L_DOCK_CODE         := REC_INF.SCAC_CODE;
         L_TRANSACTION_DATE  := REC_INF.TRANSACTION_DATE;
         L_SUBINVENTORY_CODE := REC_INF.SUBINVENTORY_CODE;
         L_SHIP_DATE         := FND_CONC_DATE.STRING_TO_DATE(REC_INF.SHIP_DATE); --added by zhenjin.Wu@2018-02-02
      END LOOP;
      LOG('2.0-Start to process line.');
      PROCESS_LINE(P_WDD_LINE_ID_ROWS  => L_LINE_ROWS,
                   P_WAYBILL           => L_WAYBILL, --发票编号
                   P_DOCK_CODE         => L_DOCK_CODE, --saca code
                   P_TRANSACTION_DATE  => L_TRANSACTION_DATE, --事务处理时间
                   P_SUBINVENTORY_CODE => L_SUBINVENTORY_CODE, --挑库来源子库
                   P_SHIP_DATE         => L_SHIP_DATE, --added by zhenjin.Wu@2018-02-02
                   P_LOCATOR_ID        => L_LOCATOR_ID,
                   P_INIT_MSG_LIST     => FND_API.G_FALSE,
                   X_DELIVERY_ID       => X_DELIVERY_ID,
                   X_RETURN_STATUS     => X_RETURN_STATUS,
                   X_MSG_COUNT         => X_MSG_COUNT,
                   X_MSG_DATA          => X_MSG_DATA);
      LOG('2.0-End to process line with delivery id[' || X_DELIVERY_ID || '].' || X_RETURN_STATUS);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := SUBSTRB(X_MSG_DATA || 'SHIPPING WDD LINE ERROR.' || SQLCODE || ':' ||
                                    SQLERRM,
                                    1,
                                    2000);
   END;

   /*==================================================
   Procedure Name :
       process_line_issue
   Description:
       杂项事务处理
   Argument:

   History:
       1.00  2018-03-04  罗威达  Creation
   ==================================================*/
   PROCEDURE PROCESS_LINE_ISSUE(X_RETURN_STATUS             OUT VARCHAR2,
                                X_MSG_COUNT                 OUT NUMBER,
                                X_MSG_DATA                  OUT VARCHAR2,
                                P_INF_ORDER_HEADER_ID       IN NUMBER,
                                P_CONVERT_ORGANIZATION_ID   IN NUMBER,
                                P_CONVERT_SUBINVENTORY_CODE IN VARCHAR2, --add by Tonny.Chen 2018/3/9
                                P_CONVERT_SHIP_DATE         IN DATE,
                                P_ORDER_NUMBER              IN VARCHAR2,
                                P_HEADER_ID                 IN NUMBER) IS
      L_PROCESS_STATUS        VARCHAR2(40);
      L_ERROR_MESSAGE         VARCHAR2(2000);
      L_PARENT_ITEM_ID        NUMBER;
      L_TRANSACTION_HEADER_ID NUMBER;
      L_RETVAL                NUMBER;
      L_MSG_COUNT             NUMBER;
      L_MSG_DATA              VARCHAR2(2000);
      L_TRX_COUNT             NUMBER;
      L_MTL_TRX_IFACE_REC     MTL_TRANSACTIONS_INTERFACE%ROWTYPE;

      CURSOR CUR_LINE IS
         SELECT L.*
           FROM CUX_OM_DELIVERY_LINE_INF L
          WHERE L.HEADER_ID = P_HEADER_ID;

   BEGIN
      --to do
      X_RETURN_STATUS := 'S';
      X_MSG_DATA      := NULL;

      --debug 先注释 2018/3/8 change by Tonny.Chen
      /*IF fnd_global.conc_request_id = '-1' THEN
        x_return_status := 'E';
        x_msg_data      := substrb(x_msg_data || 'conc_request_id can not be -1.',
                                   1,
                                   2000);
        RETURN;
      END IF;*/

      LOG('0.0-Start issue with header id[' || P_HEADER_ID || '].');

      FOR REC_LINE IN CUR_LINE
      LOOP
         LOG('process issue-validate regal item');
         /*cux_om_discount_inf_pvt.validate_regal_item(p_regal_item_number   => rec_line.item_number,
         p_inf_order_header_id => p_inf_order_header_id,
         p_pack_qty            => rec_line.pack_qty,
         p_line_item_id        => rec_line.line_item_id, --added by weida@20180404
         x_parent_item_id      => l_parent_item_id,
         x_process_status      => l_process_status,
         x_error_message       => l_error_message);*/ --remarked by weida@20180417

         --added by weida@02810417 begin
         BEGIN
            SELECT T.PARENT_ITEM_ID
              INTO L_PARENT_ITEM_ID
              FROM CUX_INV_PARENT_ITEM T
             WHERE T.PARENT_ITEM = UPPER(REC_LINE.ITEM_NUMBER)
               AND T.STATUS_CODE = 'APPROVED'
               AND NVL(T.ACTIVE, 'N') = 'Y' --ADDED BY ECHIZEN 20180529
            ;
         EXCEPTION
            WHEN OTHERS THEN
               X_RETURN_STATUS := 'E';
               X_MSG_DATA      := SUBSTRB(X_MSG_DATA || 'Error when querying the parent item[' ||
                                          REC_LINE.ITEM_NUMBER || '].' || SQLERRM,
                                          1,
                                          2000);
               RETURN;
         END;
         --added by weida@02810417 end

         SELECT MTL_MATERIAL_TRANSACTIONS_S.NEXTVAL
           INTO L_TRANSACTION_HEADER_ID
           FROM DUAL;
         FOR REC_ITEM IN (SELECT *
                            FROM CUX_INV_CHILD_ITEM T
                           WHERE T.PARENT_ITEM_ID = L_PARENT_ITEM_ID)
         LOOP
            LOG('process insert l_mtl_trx_iface_rec');
            L_MTL_TRX_IFACE_REC := NULL;

            /* SELECT mtl_material_transactions_s.nextval
            INTO l_transaction_header_id
            FROM dual;*/

            L_MTL_TRX_IFACE_REC.TRANSACTION_HEADER_ID    := L_TRANSACTION_HEADER_ID;
            L_MTL_TRX_IFACE_REC.TRANSACTION_INTERFACE_ID := MTL_MATERIAL_TRANSACTIONS_S.NEXTVAL;
            L_MTL_TRX_IFACE_REC.TRANSACTION_TYPE_ID      := 2198; --'Account Alias Issue' --8020:2177 8031:31;
            L_MTL_TRX_IFACE_REC.PROCESS_FLAG             := 1; --Yes
            L_MTL_TRX_IFACE_REC.LOCK_FLAG                := 1;
            L_MTL_TRX_IFACE_REC.TRANSACTION_MODE         := 3; --Background
            L_MTL_TRX_IFACE_REC.TRANSACTION_DATE         := P_CONVERT_SHIP_DATE;
            L_MTL_TRX_IFACE_REC.TRANSACTION_QUANTITY     := NVL(REC_LINE.QUANTITY_SHIPPED, 0) *
                                                            NVL(REC_ITEM.PACK, 0) * -1;
            L_MTL_TRX_IFACE_REC.INVENTORY_ITEM_ID        := REC_ITEM.ITEM_ID; --change by Tonny.Chen 2018/3/8 rec_item.child_item_id;
            L_MTL_TRX_IFACE_REC.ORGANIZATION_ID          := P_CONVERT_ORGANIZATION_ID;
            BEGIN
               SELECT MSI.PRIMARY_UOM_CODE
                 INTO L_MTL_TRX_IFACE_REC.TRANSACTION_UOM
                 FROM MTL_SYSTEM_ITEMS_B MSI
                WHERE MSI.ORGANIZATION_ID = L_MTL_TRX_IFACE_REC.ORGANIZATION_ID
                  AND MSI.INVENTORY_ITEM_ID = L_MTL_TRX_IFACE_REC.INVENTORY_ITEM_ID;
            EXCEPTION
               WHEN OTHERS THEN
                  X_RETURN_STATUS := 'E';
                  X_MSG_DATA      := SUBSTRB(X_MSG_DATA ||
                                             'SHIPPING WDD LINE ERROR.l_mtl_trx_iface_rec.organization_id[' ||
                                             L_MTL_TRX_IFACE_REC.ORGANIZATION_ID ||
                                             '],l_mtl_trx_iface_rec.inventory_item_id[' ||
                                             L_MTL_TRX_IFACE_REC.INVENTORY_ITEM_ID || '] ' ||
                                             SQLCODE || ':' || SQLERRM,
                                             1,
                                             2000);
            END;

            L_MTL_TRX_IFACE_REC.SUBINVENTORY_CODE     := P_CONVERT_SUBINVENTORY_CODE; --change by Tonny.Chen 2018/3/9 'FG';
            L_MTL_TRX_IFACE_REC.TRANSACTION_REFERENCE := P_ORDER_NUMBER;
            -- l_mtl_trx_iface_rec.transaction_source_name := 'Test'; --change by Tonny.Chen 2018/3/9
            L_MTL_TRX_IFACE_REC.TRANSACTION_SOURCE_ID := 4724; --8020:4684  8031:4664;  add by Tonny.Chen 2018/3/9

            L_MTL_TRX_IFACE_REC.SOURCE_CODE      := 'cux_om_delivery_conc_pvt';
            L_MTL_TRX_IFACE_REC.SOURCE_HEADER_ID := -1;
            L_MTL_TRX_IFACE_REC.SOURCE_LINE_ID   := -1;

            L_MTL_TRX_IFACE_REC.CREATION_DATE     := SYSDATE;
            L_MTL_TRX_IFACE_REC.CREATED_BY        := FND_GLOBAL.USER_ID;
            L_MTL_TRX_IFACE_REC.LAST_UPDATE_DATE  := SYSDATE;
            L_MTL_TRX_IFACE_REC.LAST_UPDATED_BY   := FND_GLOBAL.USER_ID;
            L_MTL_TRX_IFACE_REC.LAST_UPDATE_LOGIN := FND_GLOBAL.LOGIN_ID;

            INSERT INTO MTL_TRANSACTIONS_INTERFACE
            VALUES L_MTL_TRX_IFACE_REC;
         END LOOP;

         LOG('process issue-process transactions');
         L_RETVAL := INV_TXN_MANAGER_PUB.PROCESS_TRANSACTIONS(P_API_VERSION      => 1.0,
                                                              P_INIT_MSG_LIST    => FND_API.G_TRUE,
                                                              P_COMMIT           => FND_API.G_FALSE,
                                                              P_VALIDATION_LEVEL => FND_API.G_VALID_LEVEL_FULL,
                                                              X_RETURN_STATUS    => X_RETURN_STATUS,
                                                              X_MSG_COUNT        => L_MSG_COUNT,
                                                              X_MSG_DATA         => L_MSG_DATA,
                                                              X_TRANS_COUNT      => L_TRX_COUNT,
                                                              P_TABLE            => 1,
                                                              P_HEADER_ID        => L_TRANSACTION_HEADER_ID);
         LOG('l_msg_data:' || L_MSG_DATA);
         LOG('l_retval:' || L_RETVAL);
         LOG('SQLERRM:' || SQLERRM);
         LOG('l_transaction_header_id:' || L_TRANSACTION_HEADER_ID);

         IF L_RETVAL = -1 THEN
            X_RETURN_STATUS := FND_API.G_RET_STS_ERROR;
            BEGIN
               SELECT ERROR_CODE || ' ' || ERROR_EXPLANATION
                 INTO X_MSG_DATA
                 FROM MTL_TRANSACTIONS_INTERFACE
                WHERE TRANSACTION_HEADER_ID = L_TRANSACTION_HEADER_ID
                  AND ROWNUM = 1;
            EXCEPTION
               WHEN OTHERS THEN
                  X_MSG_DATA := NULL;
            END;
            IF X_MSG_DATA IS NULL THEN
               X_MSG_DATA := L_MSG_DATA;
            ELSE
               X_MSG_DATA := SUBSTRB(X_MSG_DATA || 'l_parent_item_id[' || L_PARENT_ITEM_ID ||
                                     '] ,l_parent_item_id[' || L_PARENT_ITEM_ID || '];' ||
                                     L_MSG_DATA,
                                     1,
                                     2000);
            END IF;
            ROLLBACK; -- add by Tonny.Chen 2018/3/12
         END IF;

         IF L_PROCESS_STATUS <> 'S' THEN
            X_RETURN_STATUS := 'E';
            X_MSG_DATA      := SUBSTRB(X_MSG_DATA || ';' || L_ERROR_MESSAGE, 1, 2000);
         END IF;
         IF X_RETURN_STATUS <> 'S' THEN
            RETURN;
         END IF;
      END LOOP;

      LOG('2.0-End to process line with header id[' || P_HEADER_ID || '].' || X_RETURN_STATUS);
   EXCEPTION
      WHEN OTHERS THEN
         X_RETURN_STATUS := 'E';
         X_MSG_DATA      := SUBSTRB(X_MSG_DATA || 'SHIPPING WDD LINE ERROR.' || SQLCODE || ':' ||
                                    SQLERRM,
                                    1,
                                    2000);
   END;

END;
/
