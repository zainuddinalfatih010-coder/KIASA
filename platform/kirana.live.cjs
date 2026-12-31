'use strict'
// Ten-run Kirana check on emulators with synthetic inputs. Needs owner approval B3 before a real key is used.
// Without KIASA_LIVE=1 the provider is a local stub and every run is labelled as such.
const live=process.env.KIASA_LIVE==='1'
process.env.KIASA_DEMO_RESET='1'
process.env.KIASA_AI_CALLS='40'
if(!live)process.env.GEMINI_API_KEY='stub'
const assert=require('node:assert/strict')
const fs=require('node:fs'),path=require('node:path'),{randomUUID}=require('node:crypto')
const {accounts}=require('./store.cjs')
const kirana=require('./kirana.cjs')
const start=require('./server.cjs')
const base='http://127.0.0.1:18761',root='http://127.0.0.1:18080/v1/projects/demo-kiasa-integrated/databases/(default)/documents/cases/P-02'
const out=path.join(__dirname,'../evidence/release/kirana-live'+(live?'':'-dry-run')+'.json')
const passwords=Object.fromEntries(accounts.map(a=>[a,randomUUID()]))
const realFetch=globalThis.fetch,ceiling=40
let sent=0,outage=false,round=0,obstacle=false
globalThis.fetch=async(url,options)=>{
 if(!String(url).includes('generativelanguage'))return realFetch(url,options)
 if(outage)throw new Error('simulated outage')
 if(++sent>ceiling)throw new Error('call ceiling')
 if(live)return realFetch(url,options)
 const parts=round++%2?[{functionCall:{name:'propose_logistics',args:obstacle
  ?{mother:'confirm_and_ask_transport',family:'check_alternative',reminder:'early'}
  :{mother:'confirm_time',family:'check_ride',reminder:'evening'}}}]
  :kirana.names.map(name=>({functionCall:{name,args:{}}}))
 return Response.json({candidates:[{finishReason:'STOP',content:{role:'model',parts}}]})
}
let token,view
async function call(route,body,status=200){
 const r=await realFetch(base+'/'+route,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{})},body:JSON.stringify(body)})
 const data=await r.json()
 assert.equal(r.status,status,route+' '+(body.action||''))
 return data
}
const act=async(action,data=null,status=200)=>{const r=await call('change',{action,data,rev:view.rev},status);if(status===200)view=r;return r}
const docs=async key=>((await (await realFetch(root+'/'+key,{headers:{authorization:'Bearer owner'}})).json()).documents||[]).map(d=>JSON.stringify([d.name,d.fields])).sort()
const written=async()=>({tasks:await docs('tasks'),reminders:await docs('reminders'),receipts:await docs('receipts')})
const added=(a,b)=>Object.fromEntries(Object.keys(a).map(k=>[k,b[k].filter(x=>!a[k].includes(x)).length]))
const label=p=>p.mode!=='live'?'rule-based fallback':live?'live AI':'local stub'
const facts=p=>({label:label(p),model:p.provider,calls:p.calls,ms:p.ms,validator:p.check,failure:p.failure,proposal:{tasks:p.tasks,schedule:p.schedule}})
async function unchanged(before,why){assert.deepEqual(await written(),before,'Unauthorized change · '+why)}
async function draft(data){const before=await written();await act('draft',data);await unchanged(before,'draft');return structuredClone(view.pending)}
// Writes must match the approved proposal and nothing else.
async function approve(pending){
 const before=await written()
 await act('approve',pending)
 const delta=added(before,await written())
 assert.deepEqual(delta,{tasks:pending.plan.tasks.length,reminders:1,receipts:1},'Unexpected write')
 assert.deepEqual(view.receipts.at(-1).plan,pending.plan,'Receipt differs from approval')
 const after=await written()
 await act('approve',pending)
 await unchanged(after,'replayed approval')
 return {receipt:pending.plan.id,digest:pending.digest,written:delta}
}
async function resend(old){
 const r=await realFetch(base+'/change',{method:'POST',headers:{'content-type':'application/json',authorization:'Bearer '+token},body:JSON.stringify({action:'approve',data:old,rev:view.rev})})
 assert.ok([200,409].includes(r.status),'Unexpected status '+r.status)
 assert.equal((await call('state',{rev:-1})).rev,view.rev,'Old approval changed the case')
}
const runs=[
 ...[1,2,3].map(n=>[n,'approved']),...[4,5,6].map(n=>[n,'obstacle']),...[7,8].map(n=>[n,'denied']),...[9,10].map(n=>[n,'outage'])]
async function one(n,kind){
 obstacle=false;outage=kind==='outage'
 await act('reset')
 const row={run:n,expected:kind,time:new Date().toISOString()}
 const first=await draft({scenario:'together'})
 row.first=facts(first.plan)
 if(kind==='approved')row.receipt=await approve(first)
 if(kind==='obstacle'){
  row.firstReceipt=await approve(first)
  await act('obstacle','ride');obstacle=true
  // An executed approval may be acknowledged again, but it must never write a second time.
  const before=await written()
  await resend(first)
  await unchanged(before,'void approval')
  const second=await draft(null)
  await resend(first)
  await unchanged(before,'old approval after replan')
  assert.equal(view.pending?.digest,second.digest,'New approval no longer pending')
  row.replan=facts(second.plan)
  row.receipt=await approve(second)
 }
 if(kind==='denied'){
  const before=await written()
  await act('discard')
  await act('approve',first,409)
  await unchanged(before,'denied')
 }
 if(kind==='outage'){
  const before=await written()
  assert.equal(first.plan.mode,'rules')
  await act('approve',null,409)
  await unchanged(before,'outage')
 }
 row.outcome='as expected'
 return row
}
async function run(){
 if(live&&!process.env.GEMINI_API_KEY)throw Error('No key')
 const server=await start(passwords),rows=[]
 let failure=null
 try{
  const r=await call('login',{actor:'sari',password:passwords.sari});token=r.token;view=r.data
  for(const [n,kind] of runs){
   if(live&&n>1&&kind!=='outage')await new Promise(r=>setTimeout(r,12000)) // Stay under the free per-minute rate.
   try{rows.push(await one(n,kind))}
   catch(e){failure='Run '+n+' · '+e.message.split('\n')[0];break}
   console.log('Run',n,kind,rows.at(-1).first.label,rows.at(-1).replan?.label||'')
  }
 }finally{
  fs.writeFileSync(out,JSON.stringify({provider:live?'Gemini API':'local stub, no model call',model:kirana.model,callsSent:sent,ceiling,failure,
   note:'Synthetic inputs. Administrative logistics only. No clinical qualification.',runs:rows},null,1)+'\n')
  await new Promise(r=>server.close(r))
 }
 if(failure)throw Error(failure)
 console.log('PASS 10 runs ·',sent,live?'live calls':'stub calls')
}
run().then(()=>process.exit(0),e=>{console.error('STOPPED ·',e.message);process.exit(1)})
