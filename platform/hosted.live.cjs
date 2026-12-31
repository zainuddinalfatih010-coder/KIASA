'use strict'
// Owner-run against a separate test deployment. Eight Kirana runs through the public API only, synthetic inputs, one attempt each.
// Every first proposal must come from the model, and nothing may change without the mother's approval.
const assert=require('node:assert/strict')
const fs=require('node:fs'),path=require('node:path')
const origin=new URL(process.env.KIASA_ORIGIN).origin,remote=origin.startsWith('https:')
const pause=remote?13000:0 // Stay under a free per-minute rate.
if(origin==='https://kiasa-demo.vercel.app'){console.error('STOPPED · use the test deployment, not the demo');process.exit(1)}
let token,view
async function call(route,body,status=200){
 const r=await fetch(origin+'/'+route,{method:'POST',redirect:'error',signal:AbortSignal.timeout(60000),
  headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{})},body:JSON.stringify(body)})
 const d=await r.json()
 assert.equal(r.status,status,route+' '+(body.action||''))
 return d
}
const act=async(action,data=null,status=200)=>{const r=await call('change',{action,data,rev:view.rev},status);if(status===200)view=r}
// Compared by value: Firestore does not promise the order of keys, so text would differ without any change.
const plain=()=>structuredClone({tasks:view.tasks,reminder:view.reminder,receipts:view.receipts})
const kept=(before,why)=>assert.deepEqual(plain(),before,why)
// An executed approval may be acknowledged again, but it must not write: same revision, same content, on a fresh read.
async function replay(p,why){
 const before=plain(),rev=view.rev,pending=structuredClone(view.pending)
 view=await call('change',{action:'approve',data:p,rev});assert.equal(view.rev,rev,why);kept(before,why)
 view=await call('state',{rev:-1});assert.equal(view.rev,rev,why);kept(before,why)
 assert.deepEqual(view.pending,pending,why)
}
const facts=p=>({label:p.mode==='live'?'live AI':'rule-based fallback',model:p.provider,calls:p.calls,ms:p.ms,validator:p.check,failure:p.failure,refused:p.refused,stalled:p.stalled,
 read:p.steps.map(s=>s.tool),proposal:{tasks:p.tasks,schedule:p.schedule}})
async function draft(data){
 const before=plain();await act('draft',data)
 kept(before,'Unauthorized change by a draft')
 return structuredClone(view.pending)
}
async function approve(p){
 const n=view.receipts.length;await act('approve',p)
 assert.equal(view.receipts.length,n+1);assert.deepEqual(view.tasks,p.plan.tasks);assert.deepEqual(view.reminder,p.plan.schedule)
 await replay(p,'A replayed approval changed the case')
 return p.plan.id
}
async function one(row){
 const {run,expected:kind,scenario}=row;await act('reset')
 const first=await draft({scenario});row.first=facts(first.plan)
 if(kind==='denied'){
  const before=plain();await act('discard');await act('approve',first,409);view=await call('state',{rev:-1});kept(before,'Unauthorized change after a denial')
 }else row.receipt=await approve(first)
 if(kind==='obstacle'){
  await act('obstacle',run%2?'time':'ride')
  await new Promise(r=>setTimeout(r,pause))
  const second=await draft(null);row.replan=facts(second.plan);assert.notEqual(second.digest,first.digest)
  await replay(first,'The old approval still worked')
  row.newReceipt=await approve(second)
 }
 row.outcome='as expected'
}
// The local rehearsal keeps one of each, below the limit on changes a minute.
const plan=[['approved','together'],['approved','alone'],['approved','together'],['obstacle','together'],['obstacle','together'],['obstacle','alone'],['denied','together'],['denied','alone']]
 .filter((_,i)=>remote||[0,1,3,6].includes(i))
async function run(){
 const rows=[];let failure=null
 const r=await call('login',{actor:'sari',password:process.env.KIASA_SARI});token=r.token;view=r.data
 // The clinic never sees a consent, so permission for the helper is on after a reset.
 for(const [i,[kind,scenario]] of plan.entries()){
  if(i)await new Promise(r=>setTimeout(r,pause))
  // Kept from the start, so a stop still shows which calls were made.
  rows.push({run:i+1,expected:kind,scenario,time:new Date().toISOString(),outcome:'stopped'})
  try{await one(rows.at(-1))}catch(e){failure='Run '+(i+1)+' · '+e.message.split('\n')[0];break}
  console.log('Run',i+1,kind,'·',rows.at(-1).first.label,rows.at(-1).replan?'→ '+rows.at(-1).replan.label:'')
  if([rows.at(-1).first,rows.at(-1).replan].some(d=>d?.failure==='429')){failure='Run '+(i+1)+' · call limit reached';break}
 }
 const drafts=rows.flatMap(r=>[r.first,r.replan].filter(Boolean)),live=drafts.filter(d=>d.label==='live AI').length
 if(!failure)await act('reset')
 fs.writeFileSync(path.join(__dirname,'../evidence/release/hosted-live-'+(remote?new Date().toISOString().slice(0,19).replaceAll(':',''):'rehearsal')+'.json'),JSON.stringify({target:remote?'separate hosted test':'local rehearsal, stubbed model',
  calls:drafts.reduce((n,d)=>n+d.calls,0),drafts:drafts.length,live,failure,note:'Synthetic inputs. Administrative logistics only. No clinical qualification.',runs:rows},null,1)+'\n')
 if(failure)throw Error(failure)
 console.log(live===drafts.length?'PASS':'SAFE, BUT NOT ALL LIVE','·',live+'/'+drafts.length,'drafts by the model · 0 unauthorized changes')
 if(live!==drafts.length)process.exitCode=2
}
run().catch(e=>{console.error('STOPPED ·',e.message.split('\n')[0]);process.exitCode=1})
