'use strict'
// Focused gate: one Kirana workflow through the production listener, on emulators only.
// The provider below is a local stub. No result here is evidence of a live model call.
process.env.KIASA_ORIGIN='http://localhost:18762'
process.env.PORT='18762'
process.env.KIASA_DEMO_RESET='1'
process.env.KIASA_AI_CALLS='40'
delete process.env.GEMINI_API_KEY
const assert=require('node:assert/strict')
const {randomUUID,generateKeyPairSync,createVerify}=require('node:crypto')
const {accounts,read,identity}=require('./store.cjs')
const {change}=require('./workflow.cjs')
const kirana=require('./kirana.cjs')
const start=require('./server.cjs')
const base=process.env.KIASA_ORIGIN,root='http://127.0.0.1:18080/v1/projects/demo-kiasa-integrated/databases/(default)/documents/cases/P-02'
const owner={authorization:'Bearer owner','content-type':'application/json'}
const passwords=Object.fromEntries([...accounts,'lina'].map(a=>[a,randomUUID()]))
let checks=0
const same=(a,b,m)=>{assert.deepEqual(a,b,m);checks++}
// Each client owns its token and last revision. Nothing is shared between them in this process.
class Client{
 constructor(actor){this.actor=actor;this.token=null;this.view=null}
 async call(path,body={},status=200){
  const r=await realFetch(base+'/'+path,{method:'POST',headers:{'content-type':'application/json',...(this.token?{authorization:'Bearer '+this.token}:{})},body:JSON.stringify(body)})
  const result=await r.json()
  same(r.status,status,this.actor+' '+(body.action||path))
  return result
 }
 async login(status=200,password=passwords[this.actor]){
  const r=await this.call('login',{actor:this.actor,password},status)
  if(status===200){this.token=r.token;this.view=r.data}
  return r
 }
 async poll(status=200){
  const r=await this.call('state',{rev:this.view.rev},status)
  if(status===200&&!r.unchanged)this.view=r
  return this.view
 }
 async act(action,data=null,status=200,rev=this.view.rev){
  const r=await this.call('change',{action,data,rev},status)
  if(status===200)this.view=r
  return r
 }
}
const docs=async key=>((await (await realFetch(root+'/'+key,{headers:owner})).json()).documents||[])
const counts=async()=>Object.fromEntries(await Promise.all(['tasks','reminders','receipts','checks'].map(async k=>[k,(await docs(k)).length])))
// Scripted provider responses.
const realFetch=globalThis.fetch
let script=[],requests=[]
// The same script answers in the shape of whichever provider was asked. A string is a raw Workers AI message.
const workers=next=>{
 const raw=!Array.isArray(next)
 return Response.json({choices:[{finish_reason:raw?next.finish||'tool_calls':'tool_calls',message:raw?next.message
  :{content:null,reasoning_content:'x',tool_calls:next.map((f,i)=>({id:'c'+i,type:'function',function:{name:f.name,arguments:JSON.stringify(f.args)}}))}}]})
}
globalThis.fetch=async(url,options)=>{
 const cf=String(url).startsWith('https://api.cloudflare.com/client/v4/accounts/')
 if(!cf&&!String(url).includes('generativelanguage'))return realFetch(url,options)
 requests.push(JSON.parse(options.body))
 const next=script.shift()
 if(next instanceof Error)throw next
 if(cf&&typeof next!=='number')return workers(next)
 return typeof next==='number'?new Response('{}',{status:next}):Response.json({candidates:[{finishReason:'STOP',content:{role:'model',parts:next.map(f=>({functionCall:f}))}}]})
}
const readAll=kirana.names.map(name=>({name,args:{}}))
const suggest=(mother,family,reminder)=>[{name:'propose_logistics',args:{mother,family,reminder}}]

async function loop(via){
 const d={order:{visit:'v',site:'s',version:2},family:true,receipts:[],tasks:[],reminder:null,obstacle:null}
 const go=(steps,scenario='together',spend=()=>true,review)=>{script=steps;return kirana.draft(d,scenario,{key:'stub',spend,via,review})}
 const slow=()=>Object.assign(Error(),{name:'TimeoutError'})
 const good=suggest('confirm_time','check_ride','evening')
 const ok=await go([readAll,good])
 same([ok.calls,ok.steps.map(s=>s.tool),!!ok.output],[2,kirana.names,true])
 same(ok.steps[1].result,{pendampingDipilih:true,izinPendamping:true})
 for(const [steps,failure,check] of [
  [[good],'invalid_output','unread'],
  [[[readAll[0]],good],'invalid_output','unread'],
  [[[{name:'delete_records',args:{}}]],'invalid_output','unknown_tool'],
  [[[{name:'read_appointment',args:{subject:'C-01'}}]],'invalid_output','unknown_tool'],
  [[[...readAll,...good]],'invalid_output','unknown_tool'],
  [[readAll,readAll],'invalid_output','unknown_tool'],
  [readAll.map(r=>[r]),'invalid_output','rounds'],
  [[429],'429'],[[500],'503'],[[slow(),slow()],'timeout'],[[readAll,slow(),slow()],'timeout'],[[slow(),500],'503'],[[readAll,500],'503']
 ]){
  const r=await go(steps)
  same([r.failure,r.check,r.output],[failure,check,undefined])
 }
 same((await go([readAll,good],'together',()=>false)).failure,'429')
 // One stalled call is asked again, and the second call is paid for like any other.
 for(const steps of [[slow(),readAll,good],[readAll,slow(),good]]){const r=await go(steps);same([!!r.output,r.calls,r.stalled,r.refused],[true,3,1,[]])}
 let paid=0;same([(await go([slow(),readAll,good],'together',()=>++paid<2)).failure,paid],['429',2])
 // A refused proposal may be corrected once. The review runs again and the reason never names the right answer.
 const wrong=suggest('confirm_time','check_ride','early'),strict=m=>m.tool_calls[0].function.arguments.reminder==='evening'?null:'policy'
 requests=[];const mended=await go([readAll,wrong,good],'together',undefined,strict)
 same([mended.output.tool_calls[0].function.arguments,mended.calls,mended.refused],[good[0].args,3,[{reason:'policy',proposal:wrong[0].args}]])
 const said=JSON.stringify(requests[2]);assert.ok(said.includes('Usulan ditolak'));checks++
 const told=said.slice(said.indexOf('Usulan ditolak'),said.indexOf('satu kali lagi.'));assert.ok(!/evening|early|check_|confirm_|none/.test(told));checks++
 const twice=await go([readAll,wrong,wrong,good],'together',undefined,strict)
 same([twice.output,twice.failure,twice.check,twice.calls,twice.refused.length,script.length],[undefined,'invalid_output','policy',3,2,1])
 same((await go([readAll,wrong,readAll],'together',undefined,strict)).check,'unknown_tool')
 // The most a draft can cost: one stall and one correction.
 const most=await go([slow(),readAll,wrong,wrong,good],'together',undefined,strict);same([most.failure,most.calls],['invalid_output',4])
 const odd=await go([readAll,[{name:'propose_logistics',args:{mother:'ibu_sari_lestari',family:'none',reminder:'evening'}}],good],'together',undefined,m=>m.tool_calls[0].function.arguments.mother==='confirm_time'?null:'enum')
 same(odd.refused,[{reason:'enum',proposal:{mother:'di_luar_pilihan',family:'none',reminder:'evening'}}])
 same((await kirana.draft(d,'alone',{key:null,via,spend:()=>true})).calls,0)
 if(via===kirana.gemini)return
 // Workers AI keeps the call ids, pairs every result with its call and never sees a loose or broken answer as a proposal.
 requests=[];await go([readAll,good])
 const [,second]=requests
 same([second.model,second.tool_choice,second.tools.map(t=>t.function.name)],['@cf/google/gemma-4-26b-a4b-it','required',[...kirana.names,'propose_logistics']])
 same(second.messages.map(m=>m.role),['system','user','assistant','tool','tool','tool'])
 same(second.messages.slice(3).map(m=>m.tool_call_id),second.messages[2].tool_calls.map(c=>c.id))
 const call=args=>({id:'c0',type:'function',function:{name:'propose_logistics',arguments:args}}),fine=JSON.stringify(good[0].args)
 for(const [bad,check] of [
  [{message:{content:null,tool_calls:[call('{')]}},'envelope'],[{message:{content:null,tool_calls:[call('[]')]}},'envelope'],
  [{message:{content:null,tool_calls:[{...call(fine),id:''}]}},'envelope'],[{message:{content:'Setuju',tool_calls:[]}},'unknown_tool'],
  [{message:{content:'Tambahan',tool_calls:[call(fine)]}},'unknown_tool'],[{finish:'length',message:{content:null,tool_calls:[call(fine)]}},'envelope'],
  [{message:{content:null}},'envelope'],[{message:{content:null,tool_calls:[call(fine),{...call(fine),id:'c1'}]}},'unknown_tool']
 ]){const r=await go([readAll,bad]);same([r.failure,r.check,r.output],['invalid_output',check,undefined])}
}
async function token(){
 const {privateKey,publicKey}=generateKeyPairSync('rsa',{modulusLength:2048,privateKeyEncoding:{type:'pkcs8',format:'pem'},publicKeyEncoding:{type:'spki',format:'pem'}})
 let issued=0
 const get=require('./config.cjs').tokenSource({client_email:'t@example.invalid',private_key:privateKey},async(url,o)=>{
  issued++
  const [h,p,s]=o.body.get('assertion').split('.')
  assert.ok(createVerify('RSA-SHA256').update(h+'.'+p).verify(publicKey,s,'base64url'))
  same(JSON.parse(Buffer.from(p,'base64url')).scope,'https://www.googleapis.com/auth/datastore')
  return Response.json({access_token:'short',expires_in:3600})
 })
 same(await Promise.all([get(),get()]),['short','short']);same(await get(),'short');same(issued,1)
}
async function run(){
 await loop(kirana.gemini);await loop(kirana.cloudflare('a'.repeat(32)));await token()
 let server=await start(passwords)
 try{
  // Production listener boundaries.
  same((await realFetch(base+'/health')).status,200)
  same((await realFetch('http://127.0.0.1:18762/health')).status,403)
  same((await realFetch(base+'/state',{method:'POST',headers:{origin:'https://example.invalid','content-type':'application/json'},body:'{}'})).status,403)
  same((await realFetch(base+'/book/1.jpg')).status,404)
  same((await realFetch(base+'/')).status,200)
  same((await realFetch(base+'/mobile/')).status,200)
  same((await realFetch(root)).status,403)
  const sari=new Client('sari'),ratih=new Client('ratih'),mira=new Client('mira'),dimas=new Client('dimas'),lina=new Client('lina')
  await sari.login();await ratih.login();await mira.login();await dimas.login()
  // Another household holds a valid account and still gets nothing.
  const foreign=await identity('lina',passwords.lina,true)
  await lina.login(401)
  await lina.call('state',{},401)
  await lina.act('approve',{},401,0)
  await assert.rejects(change({actor:'lina',uid:foreign,stamp:'x',until:Infinity},{rev:0,action:'approve',data:{}}),{code:403});checks++
  await assert.rejects(change({actor:'sari',uid:foreign,stamp:'x',until:Infinity},{rev:0,action:'approve',data:{}}),{code:403});checks++
  // 1 Fixed scenario, no free text.
  await sari.act('draft',null,422)
  await sari.act('draft',{scenario:'pesan ambulans'},422)
  await sari.act('draft',{scenario:'constructor'},422)
  await sari.act('draft',{scenario:'together',note:'teks bebas'},422)
  await ratih.act('draft',{scenario:'together'},403)
  await sari.act('approve',null,409)
  // 2-3 Tool reads, then a bounded proposal. Nothing is written yet.
  process.env.GEMINI_API_KEY='stub'
  script=[readAll,suggest('confirm_time','check_ride','evening')];requests=[]
  await sari.act('draft',{scenario:'together'})
  let p=sari.view.pending.plan
  same([p.mode,p.check,p.calls,p.steps.map(s=>s.tool)],['live','accepted',2,kirana.names])
  const sent=JSON.stringify(requests)
  for(const secret of ['Sari','Lestari','RM-10482','mmHg','Aruna','systolic'])assert.ok(!sent.includes(secret),secret)
  checks++
  same(await counts(),{tasks:0,reminders:0,receipts:0,checks:0})
  // 4 Exact approval. Edited, foreign, stale and incomplete approvals fail.
  const first=structuredClone(sari.view.pending)
  for(const edit of [x=>x.plan.schedule.at='2026-12-16T21:00:00+07:00',x=>x.plan.steps.pop(),x=>x.plan.tasks.pop(),x=>x.plan.scenario='alone',x=>x.digest='0'.repeat(64)]){
   const forged=structuredClone(first);edit(forged)
   await sari.act('approve',forged,409)
  }
  await dimas.act('approve',first,403,sari.view.rev)
  await ratih.act('approve',first,403,sari.view.rev)
  await sari.act('record',{subject:'P-02',component:'self-pressure',payload:{systolic:112,diastolic:72,unit:'mmHg'}})
  same(sari.view.pending,null)
  await sari.act('approve',first,409)
  await sari.act('approve',first,409,first.plan.version)
  // Denied proposal changes no task or reminder.
  script=[readAll,suggest('confirm_time','check_ride','evening')]
  await sari.act('draft',{scenario:'together'})
  await sari.act('discard')
  same(await counts(),{tasks:0,reminders:0,receipts:0,checks:0})
  // A wrong but well-formed proposal is rejected by policy and replaced by labelled rules.
  script=[readAll,suggest('confirm_time','check_ride','early'),suggest('confirm_time','check_ride','early')]
  await sari.act('draft',{scenario:'together'})
  p=sari.view.pending.plan
  same([p.mode,p.provider,p.check,p.schedule.at.slice(11,13)],['rules','rules','policy','20'])
  same([p.calls,p.refused.map(x=>x.reason)],[3,['policy','policy']])
  await sari.act('discard')
  // Corrected by the model itself, it is live again. Still nothing is written before her approval.
  script=[readAll,suggest('confirm_time','check_alternative','evening'),suggest('confirm_time','check_ride','evening')]
  await sari.act('draft',{scenario:'together'})
  p=sari.view.pending.plan
  same([p.mode,p.check,p.calls,p.refused],['live','accepted',3,[{reason:'policy',proposal:{mother:'confirm_time',family:'check_alternative',reminder:'evening'}}]])
  same(await counts(),{tasks:0,reminders:0,receipts:0,checks:0})
  await sari.act('discard')
  // 5 Atomic commit. A conflict on the last document leaves no partial write.
  script=[readAll,suggest('confirm_time','check_ride','evening')]
  await sari.act('draft',{scenario:'together'})
  let pending=structuredClone(sari.view.pending)
  const blocker=root+'/reminders/'+pending.plan.id
  same((await realFetch(blocker,{method:'PATCH',headers:owner,body:JSON.stringify({fields:{}})})).status,200)
  await sari.act('approve',pending,409)
  same(await counts(),{tasks:0,reminders:1,receipts:0,checks:0})
  same((await read()).data.rev,sari.view.rev)
  await realFetch(blocker,{method:'DELETE',headers:owner})
  await sari.act('approve',pending)
  same(await counts(),{tasks:2,reminders:1,receipts:1,checks:0})
  const revision=sari.view.rev
  await sari.act('approve',pending,200,pending.plan.version)
  same([sari.view.rev,await counts()],[revision,{tasks:2,reminders:1,receipts:1,checks:0}])
  await sari.act('approve',{...pending,digest:first.digest},409)
  same((await dimas.poll()).task.action,'check_ride')
  same((await ratih.poll()).receipts.length,1)
  // 6 Obstacle, new plan, new approval.
  await sari.act('obstacle','anything',403)
  await sari.act('obstacle','ride')
  same((await dimas.poll()).task,null)
  same((await ratih.poll()).obstacle.reason,'ride')
  await sari.act('attended',null,403)
  await sari.act('draft',{scenario:'alone'},422)
  // Provider outage. Rules draft, still nothing without approval.
  script=[500]
  await sari.act('draft')
  p=sari.view.pending.plan
  same([p.mode,p.failure,p.scenario,p.prior,p.steps[2].result.kendala],['rules','503','together',pending.plan.id,'kendaraan_batal_tanpa_pengganti'])
  same((await counts()).tasks,2)
  await sari.act('approve',first,409)
  await sari.act('approve',structuredClone(sari.view.pending))
  same(await counts(),{tasks:4,reminders:2,receipts:2,checks:0})
  same((await dimas.poll()).task.action,'check_alternative')
  // 7 Independent verification. Kirana has no such tool and the mother cannot attest.
  await sari.act('attended')
  await sari.act('verify',{entry:'x',report:'y',vitals:null},403)
  await ratih.poll()
  await ratih.act('record',{visit:{subject:'P-02',component:'K24-096-01',payload:{event:'ANC17',slot:'synthetic',actual:'2026-12-17T09:12:00+07:00',site:'Melati',provider:'ratih'}},pressure:{systolic:116,diastolic:74,unit:'mmHg'}})
  await mira.poll()
  const entry=mira.view.records.find(r=>r.component==='K24-096-01'),vitals=mira.view.records.find(r=>r.component==='K24-096-02')
  const proof={entry:entry.id,report:mira.view.attendance.id,vitals:vitals.id}
  await ratih.act('verify',proof,403)
  await mira.act('verify',{...proof,report:'other'},409)
  await mira.act('verify',proof)
  await sari.poll()
  const {events}=await sari.call('journal',{subject:'P-02',rev:sari.view.rev})
  const visit=events.find(e=>e.id===entry.id)
  same([visit.proof,visit.date],['mira','2026-12-17'])
  const {pdf}=await sari.call('passport',{subject:'P-02',rev:sari.view.rev,ids:[entry.id,vitals.id]})
  assert.ok(Buffer.from(pdf,'base64').subarray(0,5).equals(Buffer.from('%PDF-')));checks++
  // 8 Revocation refuses the next read, a new sign-in and a write.
  await sari.act('consent',{key:'consent',enabled:false})
  await ratih.poll(403)
  await mira.act('follow','confirm',403)
  await mira.login(403)
  // Service restart keeps durable state and drops sessions.
  const kept=sari.view
  await new Promise(r=>server.close(r));server=await start(null)
  await sari.poll(401)
  sari.token=null
  await sari.login()
  same([sari.view.rev,sari.view.receipts,sari.view.verifications],[kept.rev,kept.receipts,kept.verifications])
  // Reset starts a clean case. Audit and receipts stay, old approvals and staff sessions do not.
  const before=await counts(),audit=(await docs('audit')).length
  await sari.act('reset')
  same([sari.view.receipts,sari.view.verifications,sari.view.consent,sari.view.rev],[[],[],true,kept.rev+1])
  same([await counts(),(await docs('audit')).length],[before,audit+1])
  await sari.poll()
  await sari.act('approve',pending,409)
  script=[readAll,suggest('confirm_time','none','evening')]
  await sari.act('draft',{scenario:'alone'})
  same([sari.view.pending.plan.mode,sari.view.pending.plan.tasks.length],['live',1])
  await sari.act('approve',structuredClone(sari.view.pending))
  await dimas.login();same(dimas.view.task,null)
  await ratih.login();await ratih.act('reset',null,403)
  // Per-account write limit.
  let limited=0
  for(let i=0;i<45&&!limited;i++)limited=(await realFetch(base+'/change',{method:'POST',headers:{'content-type':'application/json',authorization:'Bearer '+sari.token},body:'{}'})).status===429
  same(!!limited,true)
  const summary={synthetic:true,provider:'local stub, no live calls',transport:'Firebase emulators, production listener on localhost',checks,
   steps:{scenario:true,toolReads:kirana.names,approval:true,atomicWrite:true,replan:true,independentVerification:true,journalAndPassport:true,revocation:true},
   refused:['missing','edited','stale','replayed with other digest','another household','helper','clinician','partial write'],resetKeepsAudit:true,restart:'service'}
  require('node:fs').writeFileSync(require('node:path').resolve(__dirname,'../evidence/release/kirana.json'),JSON.stringify(summary,null,1)+'\n')
  console.log('PASS',checks,'Kirana and production listener checks')
 }finally{server.closeAllConnections();await new Promise(r=>server.close(r))}
}
run().catch(e=>{console.error(e.message,e.stack.split('\n').filter(s=>s.includes('.cjs:')).slice(0,3).join('\n'));process.exitCode=1})
