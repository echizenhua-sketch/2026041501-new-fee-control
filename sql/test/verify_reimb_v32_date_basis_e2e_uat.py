# -*- coding: utf-8 -*-
"""UAT V3.2：应付发票 PO 匹配按订单类型(ATTRIBUTE1)切换接收日期口径 e2e。

口径映射（前缀 LIKE）：
  对公支付单-采购支付流程（开发采购部、ODM管理部、制造部） -> DELIVER 库存接收日期
  对公支付单-OEM采购流程(包括进口)                         -> DELIVER 库存接收日期
  对公支付单-模具采购流程(包括进口)                        -> DELIVER 库存接收日期
  对公支付单-推广物料采购流程及其余类型（含空）            -> RECEIVE 暂收接收日期（现状默认）

DELIVER 口径规则（V3.2）：
  - 按 RECEIVE 子树上的 DELIVER 入库日期匹配；已暂收未入库（无 DELIVER）严格排除、不兜底暂收日期；
  - 跨期分批发货只匹配期内入库数量（DELIVERED_QTY_IN_RANGE 封顶），不做任一入库即整笔候选。
  - 退货候选日期口径保持现状（GET_PO_RETURN_LINES 不改）。

场景（全部纯正向行，避免负向闭环干扰）：
  S1 DELIVER 口径(采购支付流程)，期间只覆盖暂收日期（入库日期在期外）       -> 期望 1042 无匹配
  S2 DELIVER 口径(采购支付流程)，期间只覆盖首次入库日期，需求=全部未开票量   -> 期望完成，接口数量=首次入库量(封顶)；暂收日期在期外仍匹配
  S3 RECEIVE 口径(推广物料)，期间只覆盖暂收日期（样本有 DELIVER）            -> 期望照常匹配（回归现状）
  S4 DELIVER 口径(OEM 前缀)，样本纯暂收无 DELIVER，期间覆盖暂收日期          -> 期望 1042 无匹配（严格排除、不兜底）
  S5 RECEIVE 口径(推广物料)，同 S4 纯暂收样本与期间                          -> 期望照常匹配（A/B 对照）

样本（UAT 真实数据，脚本动态取证；未开票/预留不为 0 时终止并输出证据）：
  A: RT 25677900 PO 26032700033 ORG 124 item XCD720360M20
     RECEIVE 2026-05-05 qty 4377；DELIVER 2026-05-07 qty 3334、2026-05-08 qty 1043
  B: RT 25865907 PO 26040900125 ORG 220 item VFE021250004
     RECEIVE 2026-05-19 qty 64；无 DELIVER
"""
import sys
from datetime import datetime

import oracledb

oracledb.init_oracle_client(lib_dir=r"E:\soft\instantclient_23_9")
conn = oracledb.connect(user="apps", password="apps", dsn="172.30.65.109:1552/ebs_UAT")
conn.autocommit = False
cur = conn.cursor()

SAMPLE_A_RT = 25677900
SAMPLE_B_RT = 25865907

TYPE_PROCURE = "对公支付单-采购支付流程（开发采购部、ODM管理部、制造部）"
TYPE_OEM = "对公支付单-OEM采购流程(包括进口)"
TYPE_PROMO = "对公支付单-推广物料采购流程"


def q(sql, b=None):
    cur.execute(sql, b or {})
    return cur.fetchall()


def q1(sql, b=None):
    r = q(sql, b)
    return r[0] if r else None


fail = []


def note(tag, val):
    print(tag, val)


print("ENV", q1("SELECT SYS_CONTEXT('USERENV','DB_NAME'), USER FROM DUAL"))
pkg = q1(
    """
    SELECT STATUS, TO_CHAR(LAST_DDL_TIME,'YYYY-MM-DD HH24:MI:SS')
      FROM USER_OBJECTS
     WHERE OBJECT_NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
       AND OBJECT_TYPE = 'PACKAGE BODY'
    """
)
print("PKG_BODY", pkg)
marker = q1(
    """
    SELECT COUNT(*)
      FROM USER_SOURCE
     WHERE NAME = 'CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG'
       AND TYPE = 'PACKAGE BODY'
       AND (TEXT LIKE '%GET_RECEIPT_DATE_BASIS%' OR TEXT LIKE '%DELIVERED_QTY_IN_RANGE%')
    """
)
print("V32_MARKER_LINES", marker)
if not marker or marker[0] < 2:
    print("RESULT FAIL: UAT 包体不含 V3.2 标记，先编译 V3.2 再跑 e2e")
    sys.exit(1)

SAMPLE_SQL = """
SELECT RT.TRANSACTION_ID, RT.TRANSACTION_DATE, ABS(NVL(RT.QUANTITY,0)),
       PH.SEGMENT1, PH.ORG_ID, MSI.SEGMENT1,
       RT.VENDOR_ID, PV.SEGMENT1, PV.VENDOR_NAME,
       RT.VENDOR_SITE_ID, PVS.VENDOR_SITE_CODE,
       RT.CURRENCY_CODE, TO_NUMBER(HOU.SHORT_CODE),
       NVL(PS.PRICE_OVERRIDE, PL.UNIT_PRICE),
       (SELECT COUNT(*) FROM AP_INVOICE_LINES_ALL AIL
         WHERE AIL.RCV_TRANSACTION_ID = RT.TRANSACTION_ID
           AND AIL.LINE_TYPE_LOOKUP_CODE = 'ITEM'
           AND NVL(AIL.DISCARDED_FLAG,'N') = 'N'
           AND (SELECT CANCELLED_DATE FROM AP_INVOICES_ALL AI
                 WHERE AI.INVOICE_ID = AIL.INVOICE_ID) IS NULL),
       (SELECT NVL(SUM(ABS(Q.RESERVED_QTY)),0) FROM CUX_HEC_PO_RCV_MATCH_QTY Q
         WHERE Q.RCV_TRANSACTION_ID = RT.TRANSACTION_ID
           AND Q.STATUS IN ('NEW','COMPLETED'))
  FROM RCV_TRANSACTIONS RT
  JOIN PO_HEADERS_ALL PH ON PH.PO_HEADER_ID = RT.PO_HEADER_ID
  JOIN PO.PO_LINES_ALL PL ON PL.PO_LINE_ID = RT.PO_LINE_ID
  JOIN PO_LINE_LOCATIONS_ALL PS ON PS.LINE_LOCATION_ID = RT.PO_LINE_LOCATION_ID
  JOIN MTL_PARAMETERS MP ON MP.ORGANIZATION_ID = PS.SHIP_TO_ORGANIZATION_ID
  JOIN MTL_SYSTEM_ITEMS_B MSI ON MSI.INVENTORY_ITEM_ID = PL.ITEM_ID
   AND MSI.ORGANIZATION_ID = MP.MASTER_ORGANIZATION_ID
  JOIN PO_VENDORS PV ON PV.VENDOR_ID = RT.VENDOR_ID
  JOIN PO_VENDOR_SITES_ALL PVS ON PVS.VENDOR_SITE_ID = RT.VENDOR_SITE_ID
  JOIN HR_OPERATING_UNITS HOU ON HOU.ORGANIZATION_ID = PH.ORG_ID
 WHERE RT.TRANSACTION_ID = :rt
"""


def load_sample(rt, label):
    row = q1(SAMPLE_SQL, {"rt": rt})
    if not row:
        print("RESULT FAIL: sample " + label + " RT " + str(rt) + " not found")
        sys.exit(1)
    (rcv_rt, rcv_dt, rcv_qty, po, org, item, vid, vnum, vname, vsid, vsc,
     ccy, company, price, billed, reserved) = row
    note(label + "_SAMPLE", (rcv_rt, str(rcv_dt), rcv_qty, po, org, item,
                             vnum, vsc, ccy, company, price,
                             "billed_lines=" + str(billed), "reserved=" + str(reserved)))
    if (billed or 0) + (reserved or 0) >= rcv_qty:
        print("RESULT FAIL: sample " + label + " 无剩余未开票量，不能做 e2e 样本")
        sys.exit(1)
    return dict(rcv_rt=rcv_rt, rcv_dt=rcv_dt, rcv_qty=rcv_qty, po=po, org=org,
                item=item, vid=vid, vnum=vnum, vname=vname, vsid=vsid, vsc=vsc,
                ccy=ccy, company=company, price=float(price),
                billed=billed, reserved=reserved)


sample_a = load_sample(SAMPLE_A_RT, "A_SPLIT")
sample_b = load_sample(SAMPLE_B_RT, "B_NODELIVER")

# 样本 A 的 DELIVER 分段取证：必须恰好两段且跨天，否则封顶断言无效。
legs = q(
    """
    SELECT TRUNC(D.TRANSACTION_DATE), SUM(ABS(NVL(D.QUANTITY,0))), COUNT(*)
      FROM RCV_TRANSACTIONS A2
      JOIN RCV_TRANSACTIONS D
        ON D.PARENT_TRANSACTION_ID = A2.TRANSACTION_ID
       AND D.TRANSACTION_TYPE = 'DELIVER'
     WHERE A2.PARENT_TRANSACTION_ID = :rt AND A2.TRANSACTION_TYPE = 'ACCEPT'
     GROUP BY TRUNC(D.TRANSACTION_DATE)
    UNION ALL
    SELECT TRUNC(D.TRANSACTION_DATE), SUM(ABS(NVL(D.QUANTITY,0))), COUNT(*)
      FROM RCV_TRANSACTIONS D
     WHERE D.PARENT_TRANSACTION_ID = :rt AND D.TRANSACTION_TYPE = 'DELIVER'
     GROUP BY TRUNC(D.TRANSACTION_DATE)
     ORDER BY 1
    """,
    {"rt": SAMPLE_A_RT},
)
note("A_DELIVER_LEGS", legs)
if len(legs) != 2:
    print("RESULT FAIL: 样本 A 的 DELIVER 分段不是两段，封顶场景证据不足")
    sys.exit(1)
leg1_day, leg1_qty = legs[0][0], int(legs[0][1])
leg2_day, leg2_qty = legs[1][0], int(legs[1][1])
rcv_day = sample_a["rcv_dt"].date() if hasattr(sample_a["rcv_dt"], "date") else sample_a["rcv_dt"]
if not (rcv_day != leg1_day and leg1_day != leg2_day):
    print("RESULT FAIL: 样本 A 的暂收/两段入库日期不满足跨天要求")
    sys.exit(1)

ts = datetime.now().strftime("%m%d%H%M%S")
GL_A = datetime(2026, 7, 15)  # OU124 帐套奥飞制造 SQLAP 最新打开期间 2026-07
GL_B = datetime(2026, 6, 15)  # OU220 帐套奥飞金旺 SQLAP 最新打开期间 2026-06

H_INSERT = """
    INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_H
    (INVOICE_INTERFACE_ID, INVOICE_NUM, INVOICE_TYPE_LOOKUP_CODE, ORG_ID, INVOICE_DATE, GL_DATE,
     VENDOR_ID, VENDOR_NUM, VENDOR_NAME, VENDOR_SITE_ID, VENDOR_SITE_CODE,
     ENTERED_AMOUNT, ENTERED_CURRENCY_CODE, DESCRIPTION,
     LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
     GROUP_ID, EMS_INVOICE_ID, EMS_INVOICE_NUM, INT_STATUS, SOURCE, SOURCE_ID,
     OBJECT_VERSION_NUMBER, RECEIVE_START_DATE, RECEIVE_END_DATE, ATTRIBUTE1, PROXY_USER, ATTRIBUTE12,
     OPP_NAME, OPP_ACCOUNT_CODE, ERP_BANK_PARTY_ID, ERP_BRANCH_PARTY_ID)
    VALUES
    (:h, :n, 'MIXED', :cc, :invd, :gld,
     :vid, :vnum, :vname, :vsid, :vsc,
     :amt, :ccy, :desc1,
     SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
     :gid, :h, :n, 'NEW', 'N_HEC', TO_CHAR(:h),
     1, :rs, :re, :attr1, 'N_HEC', '1',
     :vname, '2003024209200114680', 4103, 1098145)
"""

L_INSERT = """
    INSERT INTO EMSTOERP.CUX_REIMB_INVOICE_L
    (INVOICE_INTERFACE_ID, INVOICE_LINE_ID, LINE_NUMBER, DESCRIPTION, ENTERED_AMOUNT,
     LAST_UPDATE_DATE, LAST_UPDATED_BY, LAST_UPDATE_LOGIN, CREATION_DATE, CREATED_BY,
     SEGMENT1, SEGMENT2, SEGMENT3, SEGMENT4, SEGMENT5, SEGMENT6, SEGMENT7,
     SOURCE_LINE_ID, PO_NUMBER, ITEM_CODE, MATCH_QUANTITY, PROCESS_STATUS)
    VALUES
    (:h, :l, 1, :desc1, :a,
     SYSDATE, NVL(FND_GLOBAL.USER_ID, -1), NVL(FND_GLOBAL.LOGIN_ID, -1), SYSDATE, NVL(FND_GLOBAL.USER_ID, -1),
     TO_CHAR(:cc), '0', '66020108', '0', '0', '0', '0',
     :sid, :po, :item, :mq, 'NEW')
"""

PS_INSERT = """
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
"""


def seed(sc, smp, attr1, start, end, mq, amount, desc1, gl):
    hid = q1("SELECT EMSTOERP.CUX_REIMB_INVOICE_H_S.NEXTVAL FROM DUAL")[0]
    lid = q1("SELECT EMSTOERP.CUX_REIMB_INVOICE_L_S.NEXTVAL FROM DUAL")[0]
    psid = q1("SELECT EMSTOERP.CUX_PAYMENT_SCHEDULES_S.NEXTVAL FROM DUAL")[0]
    inv = "UAT_V32_" + sc + "_" + ts
    gid = "10004020"
    cur.execute(H_INSERT, {
        "h": hid, "n": inv, "cc": smp["company"], "vid": smp["vid"], "vnum": smp["vnum"],
        "vname": smp["vname"], "vsid": smp["vsid"], "vsc": smp["vsc"],
        "amt": amount, "ccy": smp["ccy"], "desc1": desc1, "gid": gid,
        "invd": gl, "gld": gl,
        "rs": start, "re": end, "attr1": attr1,
    })
    cur.execute(L_INSERT, {
        "h": hid, "l": lid, "a": amount, "desc1": desc1, "cc": smp["company"],
        "sid": inv + "-1", "po": smp["po"], "item": smp["item"], "mq": mq,
    })
    cur.execute(PS_INSERT, {
        "ps": psid, "n": inv, "ccy": smp["ccy"], "amt": amount,
        "vid": smp["vid"], "cc": smp["company"], "vsid": smp["vsid"],
    })
    conn.commit()
    return hid, inv, gid


def process(smp, gid, inv):
    err = cur.var(str)
    ret = cur.var(str)
    cur.callproc(
        "APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE",
        [err, ret, str(smp["company"]), None, gid, inv],
    )
    return ret.getvalue(), (err.getvalue() or "")[:200]


def results(hid, inv, gid):
    head = q1(
        """
        SELECT INT_STATUS, INT_CODE, SUBSTR(INT_MES, 1, 240)
          FROM EMSTOERP.CUX_REIMB_INVOICE_H
         WHERE INVOICE_INTERFACE_ID = :h
        """,
        {"h": hid},
    )
    lines = q(
        """
        SELECT LINE_NUMBER, MATCH_QUANTITY, PROCESS_STATUS, SUBSTR(PROCESS_MSG, 1, 120)
          FROM EMSTOERP.CUX_REIMB_INVOICE_L
         WHERE INVOICE_INTERFACE_ID = :h
         ORDER BY LINE_NUMBER
        """,
        {"h": hid},
    )
    iface = q(
        """
        SELECT AIL.QUANTITY_INVOICED, AIL.RCV_TRANSACTION_ID, RT.TRANSACTION_TYPE
          FROM AP_INVOICE_LINES_INTERFACE AIL
          JOIN AP_INVOICES_INTERFACE AIH ON AIH.INVOICE_ID = AIL.INVOICE_ID
          LEFT JOIN RCV_TRANSACTIONS RT ON RT.TRANSACTION_ID = AIL.RCV_TRANSACTION_ID
         WHERE (AIH.GROUP_ID = TO_CHAR(:h) OR AIH.INVOICE_NUM = :n OR AIH.GROUP_ID = :g)
           AND AIL.RCV_TRANSACTION_ID IS NOT NULL
         ORDER BY AIL.INVOICE_LINE_ID
        """,
        {"h": hid, "n": inv, "g": gid},
    )
    reserve = q(
        """
        SELECT RCV_TRANSACTION_ID, RESERVED_QTY, STATUS
          FROM CUX_HEC_PO_RCV_MATCH_QTY
         WHERE INVOICE_INTERFACE_ID = :h
         ORDER BY MATCH_QTY_ID
        """,
        {"h": hid},
    )
    return head, lines, iface, reserve


def run_scenario(sc, smp, attr1, start, end, mq, desc1, gl):
    amount = round(mq * smp["price"], 2)
    hid, inv, gid = seed(sc, smp, attr1, start, end, mq, amount, desc1, gl)
    ret, err = process(smp, gid, inv)
    head, lines, iface, reserve = results(hid, inv, gid)
    note(sc + "_SEEDED", (inv, hid, gid, str(start), str(end), mq, amount, attr1))
    note(sc + "_RET", (ret, err))
    note(sc + "_HEAD", head)
    note(sc + "_LINES", lines)
    note(sc + "_IFACE", iface)
    note(sc + "_RESERVE", reserve)
    return head, lines, iface, reserve


ERR_CODES = ("1042", "1045", "1046", "1047")


def head_code(head):
    return str(head[1]) if head and head[1] is not None else None


# ---------------- S1 DELIVER 口径：期间只覆盖暂收日期（入库在期外） -> 1042 ----------------
head, lines, iface, reserve = run_scenario(
    "S1", sample_a, TYPE_PROCURE, rcv_day, rcv_day, 1,
    "V3.2 S1 deliver basis receive-only window", GL_A)
if head_code(head) != "1042":
    fail.append("S1 expect 1042 no-match, got head=" + repr(head))
if iface:
    fail.append("S1 expect 0 iface lines, got " + repr(iface))

# ---------------- S3 RECEIVE 口径（推广物料）：期间只覆盖暂收日期 -> 照常匹配 ----------------
head, lines, iface, reserve = run_scenario(
    "S3", sample_a, TYPE_PROMO, rcv_day, rcv_day, 1,
    "V3.2 S3 receive basis regression", GL_A)
if head_code(head) in ERR_CODES:
    fail.append("S3 expect success, got head=" + repr(head))
iface_pos = [x for x in iface if x[0] is not None and x[0] > 0]
if sum(int(x[0]) for x in iface_pos) != 1:
    fail.append("S3 expect iface qty 1, got " + repr(iface))
if any(x[1] != sample_a["rcv_rt"] for x in iface_pos):
    fail.append("S3 iface must reference RECEIVE " + str(sample_a["rcv_rt"])
                + ", got " + repr(iface_pos))
if not lines or lines[0][2] != "COMPLETE":
    fail.append("S3 line expect COMPLETE, got " + repr(lines))

# ---------------- S2 DELIVER 口径：期间只覆盖首次入库日期，需求=全部未开票 -> 封顶 leg1 ----------------
free_a = int(sample_a["rcv_qty"]) - int(sample_a["billed"] or 0) - int(sample_a["reserved"] or 0)
demand = free_a - 1  # S3 先跑消耗 1，S2 需求=剩余全部，保证需求>leg1 可观察封顶
head, lines, iface, reserve = run_scenario(
    "S2", sample_a, TYPE_PROCURE, leg1_day, leg1_day, demand,
    "V3.2 S2 deliver basis cap by leg1", GL_A)
if head_code(head) in ERR_CODES:
    fail.append("S2 expect success, got head=" + repr(head))
iface_pos = [x for x in iface if x[0] is not None and x[0] > 0]
total = sum(int(x[0]) for x in iface_pos)
expect_s2 = leg1_qty - 1  # leg1 封顶 - 同会话 S3 已对同 RT 预占 1（V2.0 预占账本原有行为，非 V3.2 变化）
if total != expect_s2:
    fail.append("S2 expect iface total " + str(expect_s2) + " (leg1 cap minus S3 reserve), got "
                + str(total) + "; iface=" + repr(iface))
if total > leg1_qty:
    fail.append("S2 cap violated: iface total " + str(total) + " > leg1 " + str(leg1_qty))
if any(x[1] != sample_a["rcv_rt"] for x in iface_pos):
    fail.append("S2 iface must reference RECEIVE " + str(sample_a["rcv_rt"])
                + ", got " + repr(iface_pos))
if not lines or lines[0][2] != "COMPLETE":
    fail.append("S2 line expect COMPLETE, got " + repr(lines))
res_qty = sum(int(r[1]) for r in reserve if r[1] is not None and r[1] > 0)
if res_qty != expect_s2:
    fail.append("S2 expect reserve " + str(expect_s2) + ", got " + repr(reserve))

# ---------------- S4 DELIVER 口径（OEM 前缀）：纯暂收无 DELIVER -> 严格排除 1042 ----------------
b_day = sample_b["rcv_dt"].date() if hasattr(sample_b["rcv_dt"], "date") else sample_b["rcv_dt"]
head, lines, iface, reserve = run_scenario(
    "S4", sample_b, TYPE_OEM, b_day, b_day, 1,
    "V3.2 S4 deliver basis no-deliver receipt", GL_B)
if head_code(head) != "1042":
    fail.append("S4 expect 1042 strict-exclude, got head=" + repr(head))
if iface:
    fail.append("S4 expect 0 iface lines (no fallback to receive date), got " + repr(iface))

# ---------------- S5 RECEIVE 口径（推广物料）：同纯暂收样本 -> 照常匹配 ----------------
head, lines, iface, reserve = run_scenario(
    "S5", sample_b, TYPE_PROMO, b_day, b_day, 1,
    "V3.2 S5 receive basis no-deliver receipt", GL_B)
if head_code(head) in ERR_CODES:
    fail.append("S5 expect success, got head=" + repr(head))
iface_pos = [x for x in iface if x[0] is not None and x[0] > 0]
if sum(int(x[0]) for x in iface_pos) != 1:
    fail.append("S5 expect iface qty 1, got " + repr(iface))
if any(x[1] != sample_b["rcv_rt"] for x in iface_pos):
    fail.append("S5 iface must reference RECEIVE " + str(sample_b["rcv_rt"])
                + ", got " + repr(iface_pos))
if not lines or lines[0][2] != "COMPLETE":
    fail.append("S5 line expect COMPLETE, got " + repr(lines))

print()
if fail:
    print("RESULT FAIL")
    for f in fail:
        print(" -", f)
    sys.exit(1)
print("RESULT PASS")
print("DETAIL leg1=" + str(leg1_qty) + "@" + str(leg1_day)
      + ", leg2=" + str(leg2_qty) + "@" + str(leg2_day)
      + ", rcv=" + str(sample_a["rcv_qty"]) + "@" + str(rcv_day)
      + ", nodeliver_rt=" + str(sample_b["rcv_rt"]))

