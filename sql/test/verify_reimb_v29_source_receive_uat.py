# -*- coding: utf-8 -*-
import oracledb
from datetime import datetime
oracledb.init_oracle_client(lib_dir=r"E:\soft\instantclient_23_9")
conn=oracledb.connect(user='apps',password='apps',dsn='172.30.65.109:1552/ebs_UAT'); cur=conn.cursor()

def q(sql,b=None):
    cur.execute(sql,b or {}); return cur.fetchall()
def q1(sql,b=None):
    r=q(sql,b); return r[0] if r else None

print('ENV', q1("select sys_context('userenv','db_name'),user from dual"))
print('PKG', q1("select status,to_char(last_ddl_time,'yyyy-mm-dd hh24:mi:ss') from user_objects where object_name='CUX_PROCESS_DOC_HEC_REIMB_INVOICE_PKG' and object_type='PACKAGE BODY'"))
sample=q1("""
select ph.segment1,msi.segment1,rt.transaction_id,abs(nvl(rt.quantity,0)),
 rt.vendor_id,rt.vendor_site_id,pv.segment1,pv.vendor_name,pvs.vendor_site_code,
 to_number(hou.short_code),ph.org_id,rt.currency_code,nvl(ps.price_override,pl.unit_price),trunc(rt.transaction_date),
 nvl(rt.po_distribution_id,(select min(pd.po_distribution_id) from po_distributions_all pd where pd.line_location_id=rt.po_line_location_id)),
 rt.unit_of_measure, src.transaction_id, abs(nvl(src.quantity,0)), sh.receipt_num, src_sh.receipt_num
 from rcv_transactions rt
 join rcv_shipment_headers sh on sh.shipment_header_id=rt.shipment_header_id
 join po_headers_all ph on ph.po_header_id=rt.po_header_id
 join po.po_lines_all pl on pl.po_line_id=rt.po_line_id
 join po_line_locations_all ps on ps.line_location_id=rt.po_line_location_id
 join mtl_parameters mp on mp.organization_id=ps.ship_to_organization_id
 join mtl_system_items_b msi on msi.inventory_item_id=pl.item_id and msi.organization_id=mp.master_organization_id
 join hr_operating_units hou on hou.organization_id=ph.org_id
 join po_vendors pv on pv.vendor_id=rt.vendor_id
 join po_vendor_sites_all pvs on pvs.vendor_site_id=rt.vendor_site_id
 join rcv_transactions src on src.transaction_id=(
   select max(transaction_id) keep (dense_rank last order by lvl)
     from (select up.transaction_id, up.transaction_type, level lvl from rcv_transactions up
            start with up.transaction_id=rt.transaction_id
          connect by nocycle prior up.parent_transaction_id=up.transaction_id)
    where transaction_type in ('RECEIVE','MATCH'))
 join rcv_shipment_headers src_sh on src_sh.shipment_header_id=src.shipment_header_id
 where rt.transaction_id=25864542
""")
print('SAMPLE', sample)
(po,item,rt_id,rt_qty,vid,vsid,vnum,vname,vsc,cc,org,ccy,price,rdt,pod,uom,src_rt,src_qty,rrn,srn)=sample
occ=q1("select nvl(sum(abs(reserved_qty)),0) from cux_hec_po_rcv_match_qty where rcv_transaction_id=:rt and status in ('NEW','COMPLETED') and reserved_qty<0",{'rt':rt_id})[0]
print('OCC',occ)
if occ: raise SystemExit('occupied')
ts=datetime.now().strftime('%m%d%H%M%S'); inv=f'UAT_V29_SRC_RCV_{ts}'; gid='10004020'
mq=-min(int(rt_qty),2); amt=round(abs(mq)*float(price),2)
hid=q1('select emstoerp.cux_reimb_invoice_h_s.nextval from dual')[0]
lid=q1('select emstoerp.cux_reimb_invoice_l_s.nextval from dual')[0]
psid=q1('select emstoerp.cux_payment_schedules_s.nextval from dual')[0]
cur.execute("""
insert into emstoerp.cux_reimb_invoice_h
(invoice_interface_id,invoice_num,invoice_type_lookup_code,org_id,invoice_date,gl_date,
 vendor_id,vendor_num,vendor_name,vendor_site_id,vendor_site_code,entered_amount,entered_currency_code,description,
 last_update_date,last_updated_by,last_update_login,creation_date,created_by,group_id,ems_invoice_id,ems_invoice_num,
 int_status,source,source_id,object_version_number,receive_start_date,receive_end_date,attribute1,proxy_user,attribute12,
 opp_name,opp_account_code,erp_bank_party_id,erp_branch_party_id)
values(:h,:n,'CREDIT',:cc,trunc(sysdate),trunc(sysdate),:vid,:vnum,:vname,:vsid,:vsc,:amt,:ccy,'V2.9 source receive map',
 sysdate,nvl(fnd_global.user_id,-1),nvl(fnd_global.login_id,-1),sysdate,nvl(fnd_global.user_id,-1),:gid,:h,:n,
 'NEW','N_HEC',to_char(:h),1,:rdt,:rdt,'Y','N_HEC','1',:vname,'2003024209200114680',4103,1098145)
""",{'h':hid,'n':inv,'cc':cc,'vid':vid,'vnum':vnum,'vname':vname,'vsid':vsid,'vsc':vsc,'amt':-amt,'ccy':ccy,'gid':gid,'rdt':rdt})
cur.execute("""
insert into emstoerp.cux_reimb_invoice_l
(invoice_interface_id,invoice_line_id,line_number,description,entered_amount,last_update_date,last_updated_by,last_update_login,creation_date,created_by,
 segment1,segment2,segment3,segment4,segment5,segment6,segment7,source_line_id,po_number,item_code,match_quantity,process_status)
values(:h,:l,1,'V2.9 neg',:a,sysdate,nvl(fnd_global.user_id,-1),nvl(fnd_global.login_id,-1),sysdate,nvl(fnd_global.user_id,-1),
 to_char(:cc),'0','66020108','0','0','0','0',:sid,:po,:item,:mq,'NEW')
""",{'h':hid,'l':lid,'a':round(mq*float(price),2),'cc':cc,'sid':inv+'-1','po':po,'item':item,'mq':mq})
cur.execute("""
insert into emstoerp.cux_payment_schedules
(interface_id,expense_doc_num,description,currency_code,due_date,gross_amount,payment_amount,frozen_flag,update_flag,int_status,payment_priority,creation_date,last_update_date,vendor_id,org_id,vendor_site_id,source_id,object_version_number,source_code)
values(:ps,:n,'pay',:ccy,trunc(sysdate),:amt,:amt,'N','N','NEW',99,sysdate,sysdate,:vid,:cc,:vsid,to_char(:ps),1,'N_HEC')
""",{'ps':psid,'n':inv,'ccy':ccy,'amt':amt,'vid':vid,'cc':cc,'vsid':vsid})
conn.commit(); print('SEEDED',inv,hid)
err=cur.var(str); ret=cur.var(str)
cur.callproc('APPS.CUX_PROCESS_DOC_HEC_PCK.PROCESS_REIMB_INVOICE',[err,ret,str(cc),None,gid,inv])
print('RET',ret.getvalue(), (err.getvalue() or '')[:180])
print('HEAD', q1('select int_status,int_code,substr(int_mes,1,200) from cux_reimb_invoice_h where invoice_interface_id=:h',{'h':hid}))
print('LINE', q1('select process_status,match_quantity,substr(process_msg,1,80) from cux_reimb_invoice_l where invoice_line_id=:l',{'l':lid}))
iface=q('''select ail.quantity_invoiced,ail.rcv_transaction_id,ail.po_distribution_id,ail.unit_of_meas_lookup_code,rt.transaction_type
 from ap_invoice_lines_interface ail join ap_invoices_interface aih on aih.invoice_id=ail.invoice_id
 left join rcv_transactions rt on rt.transaction_id=ail.rcv_transaction_id
 where aih.group_id=to_char(:h)''',{'h':hid})
print('IFACE', iface)
res=q('''select rcv_transaction_id,reserved_qty,status from cux_hec_po_rcv_match_qty where invoice_interface_id=:h and reserved_qty<0 order by match_qty_id''',{'h':hid})
print('RESERVE', res)
rej=q('''select r.reject_lookup_code,count(*) from ap_interface_rejections r
 where r.parent_id in (select ail.invoice_line_id from ap_invoice_lines_interface ail join ap_invoices_interface aih on aih.invoice_id=ail.invoice_id where aih.group_id=to_char(:h))
    or r.parent_id in (select aih.invoice_id from ap_invoices_interface aih where aih.group_id=to_char(:h))
 group by r.reject_lookup_code order by 1''',{'h':hid})
print('REJECTS', rej)
ap=q1('select count(*),max(invoice_id) from ap_invoices_all where invoice_num=:n and cancelled_date is null',{'n':inv})
print('ACTIVE_AP', ap)
fail=[]
if not iface: fail.append('no iface')
else:
  qty,rt,pod,uom,tt=iface[0]
  if qty!=mq: fail.append(f'qty {qty}!={mq}')
  if rt!=src_rt: fail.append(f'iface rt {rt} != source {src_rt}')
  if tt!='RECEIVE': fail.append(f'type {tt}')
  if pod is None or uom is None: fail.append(f'pod/uom missing {pod}/{uom}')
if not res or res[0][0]!=rt_id: fail.append(f'reserve not on return rt: {res}')
if any(x[0] in ('INCONSISTENT RECEIPT INFO','INVALID RECEIPT INFO','UOM DOES NOT MATCH RECPT') for x in rej):
  fail.append(f'receipt rejects remain: {rej}')
head=q1('select int_status,int_code from cux_reimb_invoice_h where invoice_interface_id=:h',{'h':hid})
if head and head[1] in ('1045','1046','1047'): fail.append(f'match fail {head}')
if fail:
  print('RESULT FAIL');
  [print(' -',f) for f in fail]; raise SystemExit(1)
print('RESULT PASS')
print(f'DETAIL reserve_on_return={rt_id}, iface_on_source={src_rt}, rejects={rej}, head={head}, ap={ap}')
cur.close();conn.close()
