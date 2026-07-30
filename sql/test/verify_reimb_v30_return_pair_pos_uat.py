# -*- coding: utf-8 -*-
"""UAT V3.0：同票全收全退对组，正数也必须匹配源 RECEIVE 毛开。

场景：
1) 找到 RETURN TO RECEIVING，其源 RECEIVE 数量 >= 退货数量
2) 同票写入 +Q / -Q
3) 期望：
   - 负行 COMPLETE，预占在 RETURN RT
   - 正行 COMPLETE，接口 RCV 在源 RECEIVE
   - 正/负接口数量绝对值相等
"""
import oracledb
from datetime import datetime

oracledb.init_oracle_client(lib_dir=r"E:\soft\instantclient_23_9")
conn = oracledb.connect(user="apps", password="apps", dsn="172.30.65.109:1552/ebs_UAT")
cur = conn.cursor()


def q(sql, b=None):
    cur.execute(sql, b or {})
    return cur.fetchall()


def q1(sql, b=None):
    r = q(sql, b)
    return r[0] if r else None


print("ENV", q1("SELECT SYS_CONTEXT('USERENV','DB_NAME'), USER FROM DUAL"))
print(
    "PKG",
    q1(
        """
        SELECT STATUS, TO_CHAR(LAST_DDL_TIME,'YYYY-MM-DD HH24:MI:SS')
          FROM USER_OBJECTS
         WHERE OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
           AND OBJECT_TYPE = 'PACKAGE BODY'
        """
    ),
)
print(
    "V30_MARKER",
    q1(
        """
        SELECT COUNT(*)
          FROM USER_SOURCE
         WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
           AND TYPE = 'PACKAGE BODY'
           AND (TEXT LIKE '%V3.0%' OR TEXT LIKE '%同票退货对组%')
        """
    ),
)

sample = q1(
    """
    SELECT *
      FROM (
            SELECT PH.SEGMENT1 PO_NUMBER,
                   MSI.SEGMENT1 ITEM_CODE,
                   RT.TRANSACTION_ID RETURN_RT,
                   ABS(NVL(RT.QUANTITY, 0)) RETURN_QTY,
                   SRC.TRANSACTION_ID SOURCE_RT,
                   ABS(NVL(SRC.QUANTITY, 0)) SOURCE_QTY,
                   RT.VENDOR_ID,
                   RT.VENDOR_SITE_ID,
                   PV.SEGMENT1 VENDOR_NUM,
                   PV.VENDOR_NAME,
                   PVS.VENDOR_SITE_CODE,
                   TO_NUMBER(HOU.SHORT_CODE) COMPANY_CODE,
                   PH.ORG_ID,
                   RT.CURRENCY_CODE,
                   NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) UNIT_PRICE,
                   TRUNC(LEAST(RT.TRANSACTION_DATE, SRC.TRANSACTION_DATE)) RCV_START,
                   TRUNC(GREATEST(RT.TRANSACTION_DATE, SRC.TRANSACTION_DATE)) RCV_END,
                   NVL(PS.CLOSED_CODE, 'OPEN') PLL_CLOSED,
                   NVL((
                         SELECT NVL(SUM(ABS(Q.RESERVED_QTY)), 0)
                           FROM CUX_HEC_PO_RCV_MATCH_QTY Q
                          WHERE Q.RCV_TRANSACTION_ID = RT.TRANSACTION_ID
                            AND Q.STATUS IN ('NEW', 'COMPLETED')
                            AND Q.RESERVED_QTY < 0
                       ), 0) OCC_NEG,
                   NVL((
                         SELECT NVL(SUM(ABS(Q.RESERVED_QTY)), 0)
                           FROM CUX_HEC_PO_RCV_MATCH_QTY Q
                          WHERE Q.RCV_TRANSACTION_ID = SRC.TRANSACTION_ID
                            AND Q.STATUS IN ('NEW', 'COMPLETED')
                            AND Q.RESERVED_QTY > 0
                       ), 0) OCC_POS
              FROM RCV_TRANSACTIONS RT
              JOIN RCV_SHIPMENT_HEADERS SH
                ON SH.SHIPMENT_HEADER_ID = RT.SHIPMENT_HEADER_ID
              JOIN PO_HEADERS_ALL PH
                ON PH.PO_HEADER_ID = RT.PO_HEADER_ID
              JOIN PO.PO_LINES_ALL PL
                ON PL.PO_LINE_ID = RT.PO_LINE_ID
              JOIN PO_LINE_LOCATIONS_ALL PS
                ON PS.LINE_LOCATION_ID = RT.PO_LINE_LOCATION_ID
              JOIN MTL_PARAMETERS MP
                ON MP.ORGANIZATION_ID = PS.SHIP_TO_ORGANIZATION_ID
              JOIN MTL_SYSTEM_ITEMS_B MSI
                ON MSI.INVENTORY_ITEM_ID = PL.ITEM_ID
               AND MSI.ORGANIZATION_ID = MP.MASTER_ORGANIZATION_ID
              JOIN HR_OPERATING_UNITS HOU
                ON HOU.ORGANIZATION_ID = PH.ORG_ID
              JOIN PO_VENDORS PV
                ON PV.VENDOR_ID = RT.VENDOR_ID
              JOIN PO_VENDOR_SITES_ALL PVS
                ON PVS.VENDOR_SITE_ID = RT.VENDOR_SITE_ID
              JOIN RCV_TRANSACTIONS SRC
                ON SRC.TRANSACTION_ID = (
                      SELECT MAX(TRANSACTION_ID) KEEP (DENSE_RANK LAST ORDER BY LVL)
                        FROM (
                              SELECT UP.TRANSACTION_ID,
                                     UP.TRANSACTION_TYPE,
                                     LEVEL LVL
                                FROM RCV_TRANSACTIONS UP
                               START WITH UP.TRANSACTION_ID = RT.TRANSACTION_ID
                             CONNECT BY NOCYCLE
                                     PRIOR UP.PARENT_TRANSACTION_ID = UP.TRANSACTION_ID
                             )
                       WHERE TRANSACTION_TYPE IN ('RECEIVE', 'MATCH')
                   )
             WHERE RT.TRANSACTION_TYPE = 'RETURN TO RECEIVING'
               AND SH.RECEIPT_SOURCE_CODE = 'VENDOR'
               AND PH.TYPE_LOOKUP_CODE = 'STANDARD'
               AND PS.APPROVED_FLAG = 'Y'
               AND NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE) > 0
               AND ABS(NVL(RT.QUANTITY, 0)) >= 1
               AND ABS(NVL(SRC.QUANTITY, 0)) >= ABS(NVL(RT.QUANTITY, 0))
               AND REGEXP_LIKE(HOU.SHORT_CODE, '^[0-9]+$')
               AND HOU.ORGANIZATION_ID = 124
             ORDER BY CASE
                        WHEN NVL(PS.CLOSED_CODE, 'OPEN') = 'CLOSED FOR RECEIVING' THEN 0
                        ELSE 1
                      END,
                      ABS(NVL(RT.QUANTITY, 0)),
                      RT.TRANSACTION_ID DESC
           )
     WHERE ROWNUM = 1
    """
)
print("SAMPLE", sample)
if not sample:
    raise SystemExit("no return pair sample")

(
    po,
    item,
    return_rt,
    return_qty,
    source_rt,
    source_qty,
    vid,
    vsid,
    vnum,
    vname,
    vsc,
    cc,
    org,
    ccy,
    price,
    rstart,
    rend,
    pll_closed,
    occ_neg,
    occ_pos,
) = sample

avail_return = int(return_qty) - int(occ_neg or 0)
avail_source = int(source_qty) - int(occ_pos or 0)
if avail_return <= 0 or avail_source <= 0:
    raise SystemExit(f"no free qty return={avail_return} source={avail_source}")

mq_abs = min(avail_return, avail_source, 2)
pos_qty = mq_abs
neg_qty = -mq_abs
pos_amt = round(pos_qty * float(price), 2)
neg_amt = round(neg_qty * float(price), 2)
head_amt = round(pos_amt + neg_amt, 2)  # 0 for pure pair; AP may still accept MIXED/CREDIT

ts = datetime.now().strftime("%m%d%H%M%S")
inv = f"UAT_V30_PAIR_{ts}"
gid = "10004020"
hid = q1("SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL FROM DUAL")[0]
pos_lid = q1("SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL FROM DUAL")[0]
neg_lid = q1("SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL FROM DUAL")[0]
psid = q1("SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL FROM DUAL")[0]

# 头金额取正负绝对值之和，避免 0 金额头在部分校验上被卡；行上正负对开。
entered_amount = round(abs(pos_amt) + abs(neg_amt), 2)

cur.execute(
    """
    INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
    (INVOICE_INTERFACE_ID, INVOICE_NUM, INVOICE_TYPE_LOOKUP_CODE, ORG_ID, INVOICE_DATE, GL_DATE,
     VENDOR_ID, VENDOR_NUM, VENDOR_NAME, VENDOR_SITE_ID, VENDOR_SITE_CODE,
     ENTERED_AMOUNT, ENTERED_CURRENCY_CODE, DESCRIPTION,
     LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
     GROUP_ID, EMS_INVOICE_ID, EMS_INVOICE_NUM, INT_STATUS, SOURCE, SOURCE_ID,
     OBJECT_VERSION_NUMBER, RECEIVE_START_DATE, RECEIVE_END_DATE, ATTRIBUTE1, PROXY_USER, ATTRIBUTE12,
     OPP_NAME, OPP_ACCOUNT_CODE, ERP_BANK_PARTY_ID, ERP_BRANCH_PARTY_ID)
    VALUES
    (:h, :n, 'MIXED', :cc, TRUNC(SYSDATE), TRUNC(SYSDATE),
     :vid, :vnum, :vname, :vsid, :vsc,
     :amt, :ccy, 'V3.0 return pair pos+neg',
     SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
     :gid, :h, :n, 'NEW', 'N_HEC', TO_CHAR(:h),
     1, :rs, :re, 'Y', 'N_HEC', '1',
     :vname, '2003024209200114680', 4103, 1098145)
    """,
    {
        "h": hid,
        "n": inv,
        "cc": cc,
        "vid": vid,
        "vnum": vnum,
        "vname": vname,
        "vsid": vsid,
        "vsc": vsc,
        "amt": entered_amount,
        "ccy": ccy,
        "gid": gid,
        "rs": rstart,
        "re": rend,
    },
)

# 先写正行再写负行；处理序仍由包内 C_INVOICES_L 先正后负、负行 ABS 升序控制。
cur.execute(
    """
    INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
    (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
     LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
     SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
     SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
    VALUES
    (:h, :l, 1, 'V3.0 pos', :a,
     SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
     TO_CHAR(:cc), '0', '66020108', '0', '0', '0', '0',
     :sid, :po, :item, :mq, 'NEW')
    """,
    {
        "h": hid,
        "l": pos_lid,
        "a": pos_amt,
        "cc": cc,
        "sid": inv + "-1",
        "po": po,
        "item": item,
        "mq": pos_qty,
    },
)
cur.execute(
    """
    INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
    (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
     LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
     SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
     SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
    VALUES
    (:h, :l, 2, 'V3.0 neg', :a,
     SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
     TO_CHAR(:cc), '0', '66020108', '0', '0', '0', '0',
     :sid, :po, :item, :mq, 'NEW')
    """,
    {
        "h": hid,
        "l": neg_lid,
        "a": neg_amt,
        "cc": cc,
        "sid": inv + "-2",
        "po": po,
        "item": item,
        "mq": neg_qty,
    },
)
cur.execute(
    """
    INSERT INTO EMSTOERP.CUX_PAYMENT_SCHEDULES
    (INTERFACE_ID, EXPENSE_DOC_NUM, DESCRIPTION, CURRENCY_CODE, DUE_DATE,
     GROSS_AMOUNT, PAYMENT_AMOUNT, FROZEN_FLAG, UPDATE_FLAG, INT_STATUS, PAYMENT_PRIORITY,
     CREATION_DATE, LAST_UPDATE_DATE, VENDOR_ID, ORG_ID, VENDOR_SITE_ID, SOURCE_ID,
     OBJECT_VERSION_NUMBER, SOURCE_CODE)
    VALUES
    (:ps, :n, 'pay', :ccy, TRUNC(SYSDATE),
     :amt, :amt, 'N', 'N', 'NEW', 99,
     SYSDATE, SYSDATE, :vid, :cc, :vsid, TO_CHAR(:ps),
     1, 'N_HEC')
    """,
    {
        "ps": psid,
        "n": inv,
        "ccy": ccy,
        "amt": entered_amount,
        "vid": vid,
        "cc": cc,
        "vsid": vsid,
    },
)
conn.commit()
print(
    "SEEDED",
    inv,
    hid,
    "po",
    po,
    item,
    "return",
    return_rt,
    "source",
    source_rt,
    "qty",
    pos_qty,
    "pll",
    pll_closed,
)

err = cur.var(str)
ret = cur.var(str)
cur.callproc(
    "APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE",
    [err, ret, str(cc), None, gid, inv],
)
print("RET", ret.getvalue(), (err.getvalue() or "")[:220])

head = q1(
    """
    SELECT INT_STATUS, INT_CODE, SUBSTR(INT_MES, 1, 240)
      FROM CUX_REIMB_INVOICE_H
     WHERE INVOICE_INTERFACE_ID = :h
    """,
    {"h": hid},
)
print("HEAD", head)

lines = q(
    """
    SELECT LINE_NUMBER, MATCH_QUANTITY, PROCESS_STATUS, SUBSTR(PROCESS_MSG, 1, 120)
      FROM CUX_REIMB_INVOICE_L
     WHERE INVOICE_INTERFACE_ID = :h
     ORDER BY LINE_NUMBER
    """,
    {"h": hid},
)
print("LINES", lines)

iface = q(
    """
    SELECT AIL.QUANTITY_INVOICED,
           AIL.RCV_TRANSACTION_ID,
           AIL.PO_DISTRIBUTION_ID,
           AIL.UNIT_OF_MEAS_LOOKUP_CODE,
           RT.TRANSACTION_TYPE,
           AIL.ATTRIBUTE12
      FROM AP_INVOICE_LINES_INTERFACE AIL
      JOIN AP_INVOICES_INTERFACE AIH
        ON AIH.INVOICE_ID = AIL.INVOICE_ID
      LEFT JOIN RCV_TRANSACTIONS RT
        ON RT.TRANSACTION_ID = AIL.RCV_TRANSACTION_ID
     WHERE AIH.GROUP_ID = TO_CHAR(:h)
        OR AIH.INVOICE_NUM = :n
     ORDER BY AIL.QUANTITY_INVOICED DESC, AIL.INVOICE_LINE_ID
    """,
    {"h": hid, "n": inv},
)
print("IFACE", iface)

reserve = q(
    """
    SELECT INVOICE_LINE_ID, RCV_TRANSACTION_ID, RESERVED_QTY, STATUS
      FROM CUX_HEC_PO_RCV_MATCH_QTY
     WHERE INVOICE_INTERFACE_ID = :h
     ORDER BY INVOICE_LINE_ID, MATCH_QTY_ID
    """,
    {"h": hid},
)
print("RESERVE", reserve)

ap = q1(
    """
    SELECT COUNT(*), MAX(INVOICE_ID)
      FROM AP_INVOICES_ALL
     WHERE INVOICE_NUM = :n
       AND CANCELLED_DATE IS NULL
    """,
    {"n": inv},
)
print("ACTIVE_AP", ap)

formal = q(
    """
    SELECT AIL.QUANTITY_INVOICED, AIL.RCV_TRANSACTION_ID, RT.TRANSACTION_TYPE, AIL.ATTRIBUTE12
      FROM AP_INVOICE_LINES_ALL AIL
      JOIN AP_INVOICES_ALL AI
        ON AI.INVOICE_ID = AIL.INVOICE_ID
      LEFT JOIN RCV_TRANSACTIONS RT
        ON RT.TRANSACTION_ID = AIL.RCV_TRANSACTION_ID
     WHERE AI.INVOICE_NUM = :n
       AND AI.CANCELLED_DATE IS NULL
       AND AIL.LINE_TYPE_LOOKUP_CODE = 'ITEM'
     ORDER BY AIL.QUANTITY_INVOICED DESC, AIL.LINE_NUMBER
    """,
    {"n": inv},
)
print("FORMAL", formal)

fail = []
pos_line = next((x for x in lines if x[0] == 1), None)
neg_line = next((x for x in lines if x[0] == 2), None)
if not pos_line or pos_line[2] != "COMPLETE":
    fail.append(f"pos line not COMPLETE: {pos_line}")
if not neg_line or neg_line[2] != "COMPLETE":
    fail.append(f"neg line not COMPLETE: {neg_line}")

pos_iface = [x for x in iface if x[0] is not None and x[0] > 0]
neg_iface = [x for x in iface if x[0] is not None and x[0] < 0]
if not pos_iface:
    fail.append("missing positive iface line")
else:
    qty, rt, pod, uom, tt, attr12 = pos_iface[0]
    if qty != pos_qty:
        fail.append(f"pos qty {qty} != {pos_qty}")
    if rt != source_rt:
        fail.append(f"pos iface rt {rt} != source {source_rt}")
    if tt not in ("RECEIVE", "MATCH"):
        fail.append(f"pos type {tt}")
    if pod is None or uom is None:
        fail.append(f"pos pod/uom missing {pod}/{uom}")

if not neg_iface:
    fail.append("missing negative iface line")
else:
    qty, rt, pod, uom, tt, attr12 = neg_iface[0]
    if qty != neg_qty:
        fail.append(f"neg qty {qty} != {neg_qty}")
    if rt != source_rt:
        fail.append(f"neg iface should map source receive {source_rt}, got {rt}")
    if tt not in ("RECEIVE", "MATCH"):
        fail.append(f"neg type {tt}")

neg_res = [x for x in reserve if x[2] is not None and x[2] < 0 and x[3] == "COMPLETED"]
if not any(x[1] == return_rt for x in neg_res):
    fail.append(f"neg reserve not on return rt {return_rt}: {reserve}")

if head and str(head[1]) in ("1045", "1046", "1047"):
    fail.append(f"match fail head={head}")

if fail:
    print("RESULT FAIL")
    for f in fail:
        print(" -", f)
    raise SystemExit(1)

print("RESULT PASS")
print(
    f"DETAIL pair_pos={pos_qty}, pair_neg={neg_qty}, return_rt={return_rt}, "
    f"source_rt={source_rt}, pll_closed={pll_closed}, head={head}, ap={ap}"
)
cur.close()
conn.close()
