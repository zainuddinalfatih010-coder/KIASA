// Disposable single-session qualification model. No credentials, patient imports, or persistent writes.
'use strict'
function rehearsal(capture, options={}) {
 const copy=structuredClone, eq=(x,y)=>JSON.stringify(x)===JSON.stringify(y)
 const need=(ok,code)=>{if(!ok)throw Error(code)}
 const order={id:'ORD-17',version:2,subject:'P-02',site:'Melati',author:'ratih',
  text:'Konfirmasi waktu kunjungan dan catat kendala perjalanan.',
  visit:options.visit||'2026-12-17T09:00:00+07:00'}
 // The personal reminder always falls on the day before the visit.
 const eve=new Date(Date.parse(order.visit.slice(0,10))-86400000).toISOString().slice(0,10)
 const scope={online:true,published:true,subject:'P-02',orderVersion:2,grant:4,
  assigned:true,epoch:3,staff:true,active:true,family:options.family!==false,
  familyVersion:2,slots:1,blocked:false,now:0,facilityEntry:false}
 const evidence={entry:'ANC-17-v1',subject:'P-02',site:'Melati',order:'ORD-17',version:2,
  service:'ANC',observed:'2026-12-17T09:12:00+07:00',recorder:'ratih'}
 let db={revision:0,tasks:[],schedule:null,receipts:[],obstacle:null,events:[],status:'pending',
  householdReport:null,visitReport:null,verification:null}
 let pending=null,serial=0
 const guard=()=>{
  need(scope.online,'offline')
  need(scope.active&&scope.grant===4&&scope.subject===order.subject,'scope')
  need(scope.staff&&scope.assigned&&scope.epoch===3,'assignment')
  need(scope.published&&order.version===scope.orderVersion,'order')
 }
 const mother=actor=>{guard();need(actor==='sari','mother_only')}
 const event=(d,by,action,ref)=>d.events.push({seq:d.events.length+1,by,action,ref,revision:d.revision})
 function expected(family,reason){
  return {mother:reason==='ride'?'confirm_and_ask_transport':'confirm_time',
   family:!family?'none':reason==='ride'?'check_alternative':'check_ride',
   reminder:reason?'early':'evening'}
 }
 function propose(actor,{includeFamily=true,failure=null,output}={}){
  mother(actor)
  need(db.status==='pending'||db.status==='obstacle','phase')
  pending=null
  const family=includeFamily&&scope.family
  const reason=db.obstacle
  const key=reason==='ride'?(family?'ride':'privateRide'):reason?(family?'time':'privateTime'):family?'base':'private'
  const fallback=['timeout','429','503','unavailable','invalid_output'].includes(failure)
  need(!failure||fallback,'provider_error')
  const permitted=expected(family,reason)
  const message=fallback?{role:'assistant',tool_calls:[{function:{name:'propose_logistics',arguments:permitted}}]}:
    (output===undefined?capture.cases[key]?.message:output)
  const only=(o,keys)=>o&&Object.keys(o).every(k=>keys.includes(k))
  need(only(message,['role','content','tool_calls'])&&message.role==='assistant'&&
   (message.content===undefined||message.content==='')&&
   Array.isArray(message.tool_calls)&&message.tool_calls.length===1,'envelope')
  const call=message.tool_calls[0],fn=call?.function
  need(only(call,['function','id'])&&only(fn,['name','arguments','index'])&&
   (fn.index===undefined||fn.index===0)&&fn.name==='propose_logistics','unknown_tool')
  const a=fn.arguments
  need(a&&typeof a==='object'&&!Array.isArray(a)&&Object.keys(a).length===3&&
   Object.keys(permitted).every(k=>Object.hasOwn(a,k)&&typeof a[k]==='string'),'schema')
  need(['confirm_time','confirm_and_ask_transport'].includes(a.mother)&&
       ['check_ride','check_alternative','none'].includes(a.family)&&
       ['early','evening'].includes(a.reminder),'enum')
  need(a.family===permitted.family&&a.mother===permitted.mother&&a.reminder===permitted.reminder,'policy')
  const tasks=[{owner:'sari',action:a.mother}]
  if(family)tasks.push({owner:'dimas',action:a.family})
  const schedule={owner:'sari',kind:'personal_reminder',at:eve+'T'+(a.reminder==='early'?'08':'20')+':00:00+07:00'}
  pending={id:'K-'+(++serial),version:serial,actor:'sari',subject:order.subject,order:copy(order),
   grant:scope.grant,epoch:scope.epoch,familyVersion:family?scope.familyVersion:null,
   base:db.revision,slots:scope.slots,expires:scope.now+900,reason,
   replaces:db.receipts.at(-1)?.proposal.id||null,before:{tasks:db.tasks,schedule:db.schedule},
   tasks,schedule,origin:fallback?'fallback':'local_capture',failure,context:key,call:copy(fn)}
  return copy(pending)
 }
 function commit(actor,reviewed,inject=false){
  mother(actor)
  need(reviewed&&typeof reviewed.id==='string','review')
  const old=db.receipts.find(r=>r.proposal.id===reviewed.id)
  if(reviewed.familyVersion!==null)need(scope.family&&scope.familyVersion===reviewed.familyVersion,'family_scope')
  if(old){need(eq(old.proposal,reviewed),'replay_conflict');return copy(old)}
  need(pending&&pending.id===reviewed.id,'stale')
  need(eq(pending,reviewed),'changed')
  need(scope.now<pending.expires,'expired')
  need(db.revision===pending.base&&scope.slots===pending.slots&&!scope.blocked,'conflict')
  const d=copy(db),p=copy(pending)
  d.revision++
  d.tasks=p.tasks
  if(inject)throw Error('rollback')
  d.schedule=p.schedule
  d.status='active'
  d.householdReport=null
  const receipt={by:actor,revision:d.revision,proposal:p}
  d.receipts.push(receipt)
  event(d,actor,'approved_and_applied',p.id)
  db=d
  pending=null
  return copy(receipt)
 }

 function role(actor){
  guard()
  if(actor==='mira')return 'monitor'
  if(actor==='dimas'){
   need(scope.family&&db.receipts.at(-1)?.proposal.familyVersion===scope.familyVersion,'family_scope')
   return 'helper'
  }
  mother(actor)
  return 'mother'
 }
 function view(actor){
  const r=role(actor)
  if(r==='helper')return copy({task:db.tasks.find(t=>t.owner==='dimas'),reported:!!db.householdReport,paused:db.status!=='active'})
  if(r==='monitor')return copy({subject:order.subject,order:order.id,version:order.version,
   status:db.status,revision:db.revision,obstacle:db.obstacle,reported:!!db.visitReport,
   approved:db.receipts.map(r=>r.proposal.id),
    verified:!!db.verification,facilityRecord:scope.facilityEntry?{...evidence,revision:db.revision}:null})
  return copy({order,db,pending})
 }
 function record(actor,type,value){
  const r=role(actor),d=copy(db)
  d.revision++
  if(type==='obstacle'){
   need(r==='mother'&&db.status==='active'&&!db.obstacle&&['time','ride'].includes(value),'obstacle')
   d.obstacle=value
   d.status='obstacle'
  }else if(type==='help'){
   need(r==='helper'&&db.status==='active'&&!db.householdReport&&value===db.receipts.at(-1).proposal.id,'helper')
   d.householdReport={actor,proposal:value}
  }else if(type==='attended'){
   need(r==='mother'&&db.status==='active'&&value===db.receipts.at(-1).proposal.id,'visit')
   d.visitReport={actor,proposal:value,source:'self_report'}
   d.status='reported'
  }else if(type==='verify'){
   need(r==='monitor'&&db.status==='reported'&&!db.verification,'clinician_only')
   need(scope.facilityEntry&&eq(value,{...evidence,revision:db.revision}),'evidence')
   d.verification={actor,evidence:copy(value),grant:scope.grant,epoch:scope.epoch,source:'clinician_verified'}
   d.status='verified'
  }else throw Error('unknown_action')
  event(d,actor,type,copy(value))
  db=d
 }
 function cancel(actor){mother(actor);pending=null}
 // Test controls stand in for remote changes. Production authority cannot come from a browser.
 function simulate(delta){
  if(delta.online===false)pending=null
  Object.assign(scope,delta)
 }
 return {view,propose,commit,record,cancel,simulate}
}
if(typeof module!=='undefined')module.exports=rehearsal

