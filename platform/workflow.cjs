'use strict'
const {createHash,randomUUID}=require('node:crypto')
const {isDeepStrictEqual:equal}=require('node:util')
const {identity,read,save,accounts,guestCase,isGuest,newcomer,shared,requireThat:need}=require('./store.cjs')
const rehearsal=require('../kirana/lab.js')
const kirana=require('./kirana.cjs')
const home=require('../fixtures/demo-home.json')
const registerBook=require('./registers.cjs')
const {household,members,partOf}=require('./household.cjs')
const catalog=require('../.local/integrated/catalog.json')
for(const c of catalog){
 if(c.hold)continue
 const subject=({Pregnancy:'P-02',Child:'C-01',Postpartum:'P-01'})[c.subject]
 if(!subject||(/A\d\d/.test(c.gates)&&!['K24-062-03','K24-063-03','K24-052-01','K24-042-01','K24-043-01'].includes(c.id)))continue
 const items=c.kind==='Milestone'?c.items:['Daily','Monitor','Week'].includes(c.kind)?
    c.columns.filter(id=>(id!=='movement'||c.id==='K24-013-01')&&(id!=='temperature'||!['42','43'].includes(c.page))).map(id=>({id})):[]
 if(items?.length)c.entry={subject,subjects:c.kind==='Week'?['P-02','P-01']:[subject],items}
}
const {familyRow,eventChoices,ancFields,states,observations}=require('./recording.cjs')
const source=new Map(catalog.map(c=>[c.id,c]))
const canonical=v=>Array.isArray(v)?v.map(canonical):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,canonical(v[k])])):v
const sha=v=>createHash('sha256').update(JSON.stringify(canonical(v))).digest('hex')
const labels=['Kunjungan','Persiapan','Kendala','Kehadiran']
const party={sari:'Sari',dimas:'Dimas',ratih:'dr. Ratih',mira:'Bidan Mira'}
function requireFields(obj,keys){
 need(obj&&typeof obj==='object'&&!Array.isArray(obj)&&equal(Object.keys(obj).sort(),keys.split(' ').sort()),422)
}
const clinical=a=>['ratih','mira'].includes(a)
function authorization(d,a){
 const m=d.members[a]
 return sha([m.uid,m.role,m.epoch,m.assignment,m.site,m.profession??null,m.registers??null,clinical(a)?d.grant:a==='dimas'?d.familyVersion:0])
}
function scope(d,a){
 need(accounts.includes(a)&&d.members[a].active&&d.members[a].role===(clinical(a)?"clinician":a==="sari"?"owner":"helper"))
 if(clinical(a)){
  const m=d.members[a]
  need(d.consent&&m.role==='clinician'&&m.site===d.site&&m.assignment===d.assignment&&m.epoch===d.epoch)
 }
 if(a==='dimas')need(d.family)
}
function init(users){
 const {gestationalWeeks:week,gestationalDays:days}=home.pregnancy
 const members=Object.fromEntries(accounts.map(a=>[a,{uid:users[a],active:true,role:clinical(a)?'clinician':a==='sari'?'owner':'helper',site:'Melati',assignment:1,epoch:3}]))
 for(const a of ['ratih','mira'])members[a].registers=Object.fromEntries(Object.entries(registerBook.areas).map(([k,[id]])=>[k,id]))
 members.ratih.profession='doctor'
 const order=rehearsal({}).view('sari').order
 const dates=['10 Agu','7 Sep','5 Okt','2 Nov','16 Nov','30 Nov']
 const history=[[110,70],[114,72],[108,68],[116,76],[112,72],[118,76]].map(([systolic,diastolic],i)=>({
  date:dates[i],actual:['2026-08-10','2026-09-07','2026-10-05','2026-11-02','2026-11-16','2026-11-30'][i],w:week-2-[16,12,8,4,2,0][i],kg:[52.4,53.6,55,56.4,57.3,58.1][i],
  source:'synthetic',by:i%2?'ratih':'mira',pressure:{systolic,diastolic,unit:'mmHg'}}))
 return {id:0,name:home.displayName+' Lestari',rm:'RM-10482',age:29,week,days,asOf:'2026-12-14',
  subjects:[{id:'M-01',kind:'mother'},{id:'P-01',kind:'pregnancy',parent:'M-01',state:'birthReported',birth:'B-01',weeks:39},
   {id:'P-02',kind:'pregnancy',parent:'M-01',state:'open',datedAt:'2026-12-14',datedDays:week*7+days},{id:'C-01',kind:'child',parent:'P-01',name:'Aruna',born:'2020-12-01',birth:'B-01'}],
  site:'Melati',rev:0,epoch:3,assignment:1,grant:4,familyVersion:2,consent:true,family:true,members,
  lab:true,child:false,history,order,versions:['Konfirmasi jadwal kunjungan.',order.text],
  records:[],verifications:[],events:[],receipts:[],tasks:[],reminder:null,pending:null,obstacle:null,
  attendance:null,helperReport:null,follow:null}
}
// Judges share one synthetic case. A reset keeps identities, receipts and audit documents in place.
const resettable=process.env.KIASA_DEMO_RESET==='1'
/** The new mother's document: no visit, no history and no permission until she gives it. */
function blank(d){
 return Object.assign(d,{name:'Ibu baru',rm:'Akun contoh',age:null,own:true,start:true,week:null,days:null,subjects:[{id:'M-01',kind:'mother'}],
  order:null,versions:[],history:[],lab:false,consent:false,family:false,ancScope:false,permissions:{}})
}
// A clinic books by date and time. The limits only catch a wrong entry: the reminder needs a day of its own before the visit.
const instructed='Konfirmasi waktu kunjungan dan catat kendala perjalanan.'
/** Names the encounter after the day of the visit, so a record cannot drift to another day. */
const encounter=order=>'ANC'+order.visit.slice(8,10)
function schedule(d,data){
 requireFields(data,'date time')
 const {date,time}=data
 need(typeof date==='string'&&/^20\d\d-\d\d-\d\d$/.test(date)&&Number.isFinite(Date.parse(date))&&new Date(date).toISOString().slice(0,10)===date,422)
 need(typeof time==='string'&&/^([01]\d|2[0-3]):[0-5]\d$/.test(time),422)
 const ahead=Math.round((Date.parse(date)-Date.parse(d.asOf))/86400000)
 need(ahead>=2&&ahead<=90,422)
 const visit=date+'T'+time+':00+07:00'
 need(d.order?.visit!==visit,422)
 d.order={id:'ORD-'+date.slice(8,10),version:(d.order?.version??0)+1,subject:'P-02',site:d.site,author:'ratih',text:instructed,visit}
 d.versions.push('Kontrol '+date.split('-').reverse().join('/')+' pukul '+time.replace(':','.')+' WIB. '+instructed)
}
function restart(d){
 const next=init(Object.fromEntries(accounts.map(a=>[a,d.members[a].uid])))
 Object.assign(next,{rev:d.rev,epoch:d.epoch+1,grant:d.grant+1,familyVersion:d.familyVersion+1,ai:d.ai??null})
 if(d.code)next.code=d.code
 if(d.judge)next.judge=true
 for(const m of Object.values(next.members))m.epoch=next.epoch
 return d.own?blank(next):next
}
async function provision(passwords){
 const prior=await read()
 const ids={}
 for(const name of accounts){
  if(prior){
   const uid=await identity(name,passwords[name])
   need(uid===prior.data.members[name].uid)
  }else{
   ids[name]=await identity(name,passwords[name],true)
  }
 }
 if(!prior)await save({data:init(ids)},'fixture','bootstrap')
}
/** Fills an empty separate space once. Two instances may race, then the loser finds the winner's document. */
async function prepare(){
 const ids=await seats()
 if(!ids||await read())return
 try{await save({data:init(ids)},'fixture','bootstrap')}catch(e){if(e.code!==409)throw e}
}
/** Reopens a visitor's own document, or makes a new one. The key is the only way in, so it is never logged. */
async function visit(kind,key,judge,fresh){
 const old=guestCase(key,kind)
 if(old&&await read(old))return {key,id:old}
 await fresh()
 const main=await read(),next=randomUUID().replaceAll('-',''),id=guestCase(next,kind)
 need(main,503)
 const seats=Object.fromEntries(accounts.map(a=>[a,main.data.members[a].uid]))
 const data=init({...seats,sari:'guest:'+next})
 if(kind===newcomer)blank(data)
 else if(judge)data.judge=true
 data.code=await shared.issue(id)
 await save({data},'fixture','bootstrap',{},{subject:'M-01'},id)
 return {key:next,id}
}
function project(d,a){
 scope(d,a)
 const {members,controls,ai,code,judge,...v}=d
 if(a==='sari'&&code)v.code=code
 if(a==='sari'&&resettable)v.demo=true
 if(a==='sari')v.controls=controls??{}
 if(a==='dimas'){
  const receipt=d.receipts.at(-1)
  const current=receipt&&receipt.plan.familyVersion===d.familyVersion&&!d.obstacle?.pending&&!d.attendance
  return {rev:d.rev,actor:a,task:current?d.tasks.find(t=>t.owner===a)||null:null,reported:!!d.helperReport}
 }
 if(clinical(a)){
  v.records=d.records.filter(r=>!require('./journal.cjs').hidden(d,r.id)&&r.subject==='P-02'&&(r.visibility==='clinical'||(r.visibility==='anc'&&d.ancScope===true)))
  if(d.ancScope===true){v.ancFields=ancFields;v.serviceStates=states}
  else{
   v.verifications=v.verifications.map(({observations,...proof})=>proof)
   if(d.records.some(r=>r.visibility==='anc')&&!d.verifications.length)v.reviewBlocked=true
  }
  delete v.start;delete v.family;delete v.familyVersion;delete v.subjects;delete v.tasks;delete v.reminder;delete v.pending;delete v.helperReport
  v.receipts=d.receipts.map(r=>({id:r.plan.id,approved:r.approved}))
  v.events=v.events.filter(e=>!['privateRecord','household','correct','visibility','archive','helperReport','draft','discard'].includes(e.kind))
 }
 registerBook.projection(d,a,v,sha)
 if(a==='sari')v.eventChoices=eventChoices(d)
 return {...v,actor:a}
}
// Provider budget. The daily count lives in Firestore, the process count covers failed commits.
// Hosted instances share nothing, so there every call is counted in Firestore before it is made.
const {hosted,durable,seats}=require('./store.cjs')
const {daily:budget,total}=require('./config.cjs').ai(hosted)
const {provider}=require('./config.cjs')
provider()
let spent=0
async function generate(d,scenario,id,review){
 // A visitor without a password reaches a model only through the judges' link, and then for a few proposals.
 const guest=isGuest(id),open=!guest||d.judge===true
 const day=new Date().toISOString().slice(0,10)
 if(d.ai?.day!==day)d.ai={day,calls:0}
 const spend=async()=>{
  if(guest&&hosted&&await durable.tally('ai|'+id)>12)return false
  if(hosted)return budget>0&&await durable.tally('ai|'+day)<=budget&&await durable.tally('ai|all')<=total
  if(spent>=budget||d.ai.calls>=budget)return false
  spent++;d.ai.calls++
  return true
 }
 const source=provider(),via=source.account?kirana.cloudflare(source.account):kirana.gemini
 return {model:via.model,...await kirana.draft(d,scenario,{key:budget&&open?source.key:null,spend,via,review})}
}
function policy(d,input,scenario){
 const lab=rehearsal({}, {visit:d.order.visit,family:d.obstacle?d.receipts[0].plan.tasks.length===2:d.family})
 const includeFamily=scenario==='together'
 if(d.obstacle){
  const first=d.receipts[0]?.plan
  need(first&&first.order.version===d.order.version,409)
  // Re-establish the policy state from the prior approved snapshot only.
  const primary=lab.propose('sari',{includeFamily,...(first.provider==='rules'?{failure:first.failure}:{output:first.message})})
  need(equal(primary.tasks,first.tasks)&&equal(primary.schedule,first.schedule),409)
  lab.commit('sari',primary)
  lab.simulate({family:d.family})
  lab.record('sari','obstacle',d.obstacle.reason)
 }
 return lab.propose('sari',{...input,includeFamily})
}
async function propose(d,data,id){
 need(d.order&&d.consent&&!d.attendance&&(!d.receipts.length||d.obstacle?.pending),409)
 // The mother picks one fixed scenario. An obstacle keeps the scenario she already approved.
 let scenario
 if(d.obstacle){need(data===null,422);scenario=d.receipts[0].plan.scenario}
 else{
  requireFields(data,'scenario')
  need(typeof data.scenario==='string'&&Object.hasOwn(kirana.scenarios,data.scenario),422)
  scenario=data.scenario
  need(scenario!=='together'||d.family,409)
 }
 const refusals=['schema','policy','enum','unknown_tool','envelope']
 const review=output=>{try{policy(d,{output},scenario);return null}catch(e){if(refusals.includes(e.message))return e.message;throw e}}
 const run=await generate(d,scenario,id,review)
 let input=run.output?{output:run.output}:{failure:run.failure},check=run.output?'accepted':run.check||null,result
 try{result=policy(d,input,scenario)}
 catch(e){
  if(!refusals.includes(e.message))throw e
  check=e.message;input={failure:'invalid_output'};result=policy(d,input,scenario)
 }
 const live=!input.failure
 const plan={id:randomUUID(),version:d.rev+1,base:d.rev,by:'sari',subject:'P-02',order:d.order,scenario,
  expires:Date.now()+900000,grant:d.grant,assignment:d.assignment,epoch:d.epoch,familyVersion:d.familyVersion,
  provider:live?run.model:'rules',mode:live?'live':'rules',failure:input.failure||null,check,
  calls:run.calls,ms:run.ms,refused:run.refused,stalled:run.stalled,steps:live?run.steps:kirana.trace(d,scenario),message:input.output||null,
  reason:d.obstacle?.reason||null,prior:d.receipts.at(-1)?.plan.id||null,
  tasks:result.tasks,schedule:result.schedule}
 d.pending={plan,digest:sha(plan)}
}
function pressure(payload){
 requireFields(payload,'systolic diastolic unit')
 need(payload.unit==='mmHg'&&[payload.systolic,payload.diastolic].every(v=>Number.isSafeInteger(v)&&v>0),422)
 return payload
}
function validateRecord(data,a,d){
 requireFields(data,'subject component payload')
 const {subject,component,payload}=data,c=source.get(component==='self-pressure'?'K24-096-02':component)
 const role=partOf(d,subject)
 need(c&&role,422)
 need(!c.hold,403)
 let sourceRow=null,details={}
 const clinicalRecord=clinical(a)
 if(clinicalRecord){
  need(d.attendance&&a==='ratih'&&subject==='P-02'&&component==='K24-096-01')
  requireFields(payload,'event slot actual site provider')
  need(d.order&&payload.event===encounter(d.order)&&payload.slot==='synthetic'&&payload.site===d.site&&payload.provider===a&&typeof payload.actual==='string'&&
       payload.actual.slice(0,10)===d.order.visit.slice(0,10)&&/^T([01]\d|2[0-3]):[0-5]\d:00\+07:00$/.test(payload.actual.slice(10)),422)
  need(!d.records.some(r=>r.component===component),409)
 }else{
  need(a==='sari')
  if(component==='self-pressure'){
   need(subject==='P-02')
   pressure(payload)
  }else if(c.form){
   need(c.form.subjects.includes(role))
   details=familyRow(c,subject,payload,d)
  }else{
   need(c.entry?.subjects.includes(role))
   requireFields(payload,'axis item answer')
   need(['yes','no','unknown'].includes(payload.answer)&&c.entry.items.some(i=>i.id===payload.item),422)
   need(c.kind==='Milestone'?payload.axis===0:Number.isInteger(payload.axis)&&payload.axis>=c.first&&payload.axis<=c.last,422)
   const subjectRef=d.subjects.find(s=>s.id===subject)
   const cells=[{key:payload.item,answer:payload.answer}]
   switch(c.kind){
    case 'Week':{
     const known=subjectRef.state==='open'?d.week:subjectRef.weeks
     need(known!=null&&payload.axis<=known,422)
     sourceRow={gestationWeek:payload.axis,panel:component,cells};break}
    case 'Daily':
     need(subjectRef.birth,422)
     sourceRow={birth:subjectRef.birth,dayIndex:payload.axis,panel:component,cells};break
    case 'Monitor':
     sourceRow={indexUnit:c.axis,index:payload.axis,cells};break
    case 'Milestone':{
     const item=c.items.find(i=>i.id===payload.item)
     sourceRow={window:component,ordinal:item.ordinal,printedNumber:item.printed,answer:payload.answer};break
    }
   }
  }
 }
 return {id:randomUUID(),subject,component,sourceRow,label:c.entry?.items.find(i=>i.id===payload.item)?.label||null,contract:component==='self-pressure'?'SelfPressure':c.kind,payload,by:a,at:new Date().toISOString(),
  ...details,origin:clinicalRecord?'clinical_entry':'self_report',visibility:clinicalRecord||component==='self-pressure'?'clinical':'private'}
}
async function change(session,body){
 requireFields(body,'rev action data')
 const {action,data,rev}=body,a=session.actor
 const snapshot=await read(session.case),d=snapshot.data
 need(d.members[a]?.uid===session.uid&&authorization(d,a)===session.stamp,403)
 scope(d,a)
 let audit
 const extra={}
 if(!['approve','record','verify','follow','consent','obstacle','register','review','endorse','permission','correct','archive','visibility','draft','household','schedule'].includes(action))need(data===null,422)
 if(action==='approve'){
  need(a==='sari'&&d.consent)
  const old=d.receipts.find(r=>r.plan.id===data?.plan?.id)
  if(old){
   requireFields(data,'plan digest')
   need(old.digest===data.digest&&equal(old.plan,data.plan)&&old.plan.grant===d.grant&&old.plan.familyVersion===d.familyVersion,409)
   return project(d,a)
  }
 }
 need(Number.isInteger(rev)&&rev===d.rev,409)
 let kind=action
 if(action==='reset'){
  need(resettable&&a==='sari')
  const next=restart(d)
  await save({data:next,version:snapshot.version},a,action,{},{},session.case)
  session.stamp=authorization(next,a)
  return project(next,a)
 }
 need(!d.start||action==='household',409)
 if(action==='household'){
  need(a==='sari'&&d.own)
  household(d,data)
  audit={subject:'M-01'}
 }else if(action==='schedule'){
  // Only in a mother's own file. Once she approved a plan or came, the visit stays as she knows it.
  need(a==='ratih'&&d.own&&members(d,'P-02').length===1)
  need(!d.receipts.length&&!d.attendance,409)
  schedule(d,data)
  audit={subject:'P-02',order:d.order.version}
  extra['orders/'+d.order.version+'-'+randomUUID()]=d.order
 }else if(action==='draft'){
  need(a==='sari'&&!d.pending)
  await propose(d,data,session.case)
 }else if(action==='approve'){
  const p=d.pending?.plan
  need(p&&equal(data,d.pending)&&sha(p)===data.digest&&p.expires>Date.now()&&p.version===rev&&
   p.epoch===d.epoch&&p.assignment===d.assignment&&p.grant===d.grant&&p.familyVersion===d.familyVersion&&
   equal(p.order,d.order)&&p.subject==='P-02',409)
  const policyResult=policy(d,p.provider==='rules'?{failure:p.failure}:{output:p.message},p.scenario)
  need(equal(policyResult.tasks,p.tasks)&&equal(policyResult.schedule,p.schedule),409)
  const receipt={...d.pending,approved:new Date().toISOString(),by:a}
  d.receipts.push(receipt);d.tasks=p.tasks;d.reminder=p.schedule;d.helperReport=null;d.pending=null
  if(d.obstacle)d.obstacle.pending=false
  extra['receipts/'+p.id]=receipt
  p.tasks.forEach(t=>extra['tasks/'+p.id+'_'+t.owner]={...t,receipt:p.id})
  extra['reminders/'+p.id]={...p.schedule,receipt:p.id}
 }else if(action==='discard'){
  need(a==='sari'&&d.pending);d.pending=null
 }else if(action==='obstacle'){
  need(a==='sari'&&d.consent&&d.receipts.length===1&&!d.obstacle&&!d.attendance&&['ride','time'].includes(data))
  d.obstacle={reason:data,pending:true,by:a,at:new Date().toISOString()}
 }else if(action==='helperReport'){
  need(a==='dimas'&&project(d,a).task&&!d.helperReport)
  d.helperReport={by:a,receipt:d.receipts.at(-1).plan.id}
 }else if(action==='attended'){
  need(a==='sari'&&d.consent&&d.receipts.length&&!d.obstacle?.pending&&!d.attendance)
  d.attendance={id:randomUUID(),subject:'P-02',by:a,at:new Date().toISOString(),origin:'self_report'}
  extra['reports/'+d.attendance.id]=d.attendance
 }else if(action==='permission'){
  need(a==='sari'&&d.consent)
  requireFields(data,'key enabled')
  need(typeof data.key==='string'&&Object.hasOwn(registerBook.areas,data.key)&&typeof data.enabled==='boolean',422)
  if(data.enabled)need(members(d,registerBook.areas[data.key][0]).length,409)
  if(data.enabled)need(['ratih','mira'].every(actor=>d.members[actor]?.registers?.[data.key]===registerBook.areas[data.key][0]))
  const grants=d.permissions??={}
  need(!!grants[data.key]!==data.enabled,422)
  grants[data.key]=data.enabled;d.grant++
  audit={area:data.key,subject:registerBook.areas[data.key][0],enabled:data.enabled}
 }else if(action==='register'||action==='review'||action==='endorse'){
  const e=registerBook[action](d,a,data,extra,sha)
  audit={subject:e.subject,area:e.area,entry:e.id}
 }else if(['correct','archive','visibility'].includes(action)){
  need(a==='sari')
  requireFields(data,action==='correct'?'id payload':'id enabled')
  const r=d.records.find(x=>x.id===data.id)
  need(r&&r.origin==='self_report'&&r.by===a)
  need(!d.records.some(x=>x.supersedes===r.id),409)
  const control=((d.controls??={})[r.id]??={})
  const bound=d.entries?.some(e=>e.origin==='cell_review'&&e.rows[0].source.document===r.id)
  const pressure=r.component==='self-pressure'
  audit={subject:r.subject,entry:r.id}
  if(action==='correct'){
   need(!control.archived&&!bound)
   const next=validateRecord({subject:r.subject,component:r.component,payload:data.payload},a,d)
   need(!equal(next.payload,r.payload),422)
   if(['Daily','Week','Monitor','Milestone'].includes(r.contract))
    need(next.payload.item===r.payload.item&&next.payload.axis===r.payload.axis,422)
   next.supersedes=r.id
   next.version=(r.version??1)+1
   d.controls[next.id]={...control}
   d.records.push(next)
   extra['records/'+next.id]=next
   audit.replacement=next.id
  }else{
   need(typeof data.enabled==='boolean',422)
   if(action==='visibility')need(pressure||['Monitor','Daily'].includes(r.contract))
   const key=action==='archive'?'archived':'restricted'
   need(!!control[key]!==data.enabled,422)
   control[key]=data.enabled
   audit.enabled=data.enabled
  }
  if(pressure||['Monitor','Daily'].includes(r.contract))d.grant++
 }else if(action==='record'){
  const encounter=a==='ratih'
  if(encounter)requireFields(data,data?.observations===undefined?'visit pressure':'visit pressure observations')
  const record=validateRecord(encounter?data.visit:data,a,d)
  if(encounter&&data.pressure!==null){
   const vitals={...record,id:randomUUID(),component:'K24-096-02',contract:'Vitals',
    payload:{encounter:record.payload.event,measuredAt:record.payload.actual,pressure:pressure(data.pressure)}}
   d.records.push(vitals)
   extra['records/'+vitals.id]=vitals
  }
  if(encounter&&data.observations!==undefined){
   need(d.ancScope===true)
   for(const detail of observations(data.observations,record,source)){
    d.records.push(detail)
    extra['records/'+detail.id]=detail
   }
  }
  if(record.visibility==='private')kind='privateRecord'
  d.records.push(record)
  extra['records/'+record.id]=record
 }else if(action==='verify'){
  need(a==='mira'&&d.attendance&&!d.verifications.length)
  const details=d.records.filter(x=>x.visibility==='anc')
  if(details.length){
   need(d.ancScope===true)
   requireFields(data,'entry report vitals observations')
   need(equal(data.observations,details.map(x=>x.id)),409)
  }else requireFields(data,'entry report vitals')
  const r=d.records.find(x=>x.id===data.entry)
  need(r&&r.component==='K24-096-01'&&r.subject==='P-02'&&r.origin==='clinical_entry'&&r.by==='ratih'&&
    r.payload.site===d.site&&d.attendance.id===data.report,409)
  const vitals=d.records.find(x=>x.component==='K24-096-02'&&x.payload.encounter===r.payload.event)??null
  need(data.vitals===(vitals?.id??null),409)
  need(details.every(x=>x.by===r.by&&x.subject===r.subject&&x.payload.encounter===r.payload.event&&x.origin==='clinical_entry'),409)
  const proof={id:r.id,vitals:data.vitals,...(details.length?{observations:data.observations}:{}),
    digest:sha({visit:r,vitals,report:d.attendance,order:d.order,...(details.length?{observations:details}:{})}),report:data.report,by:a,at:new Date().toISOString(),
    orderV:d.order.version,grant:d.grant,epoch:d.epoch,site:d.site,assignment:d.assignment,subject:r.subject}
  d.verifications.push(proof);extra['checks/'+r.id]=proof
 }else if(action==='consent'){
  need(a==='sari');requireFields(data,'key enabled')
  need(['family','consent','ancScope'].includes(data.key)&&typeof data.enabled==='boolean'&&!!d[data.key]!==data.enabled,422)
  if(data.key==='ancScope')need(d.consent)
  if(data.key==='consent'&&!data.enabled){d.ancScope=false;d.permissions={}}
  audit={category:data.key,enabled:data.enabled}
  d[data.key]=data.enabled;d[data.key==='family'?'familyVersion':'grant']++
  d.pending=null
  if(!d.family)d.helperReport=null
 }else if(action==='follow'){
  need(a==='ratih'&&d.obstacle?.pending&&['transport','confirm'].includes(data))
  d.follow={by:a,task:data,at:new Date().toISOString()}
 }else need(false,422)
 if(d.pending&&action!=='draft')d.pending=null
 need(session.until>Date.now(),401)
 await save(snapshot,a,kind,extra,audit,session.case)
 if(action==='consent'&&data.enabled&&d.own)await shared.set(session.case)
 return project(d,a)
}
module.exports={prepare,authorization,provision,visit,project,change,catalog,party}
