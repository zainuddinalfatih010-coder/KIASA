'use strict'
// Owner-run against a deployed origin. Four separate clients and one full workflow, the new mother alone, then a reset.
const assert=require('node:assert/strict')
const fs=require('node:fs'),path=require('node:path')
const origin=new URL(process.env.KIASA_ORIGIN).origin,remote=origin.startsWith('https:')
const passwords=Object.fromEntries(['sari','ratih','mira','dimas'].map(a=>[a,process.env['KIASA_'+a.toUpperCase()]]))
let checks=0
const same=(a,b,m)=>{assert.deepEqual(a,b,m);checks++}
const post=(route,body,token,headers={})=>fetch(origin+'/'+route,{method:'POST',redirect:'error',signal:AbortSignal.timeout(60000),
 headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{}),...headers},body:JSON.stringify(body)})
class Client{
 constructor(actor){this.actor=actor}
 async call(route,body,status=200){const r=await post(route,body,this.token),d=await r.json();same(r.status,status,this.actor+' '+(body.action||route));return d}
 async login(status=200){const r=await this.call('login',{actor:this.actor,password:passwords[this.actor],...(this.key?{key:this.key}:{})},status);if(status===200){this.token=r.token;this.key=r.key;this.view=r.data}}
 async poll(status=200){const r=await this.call('state',{rev:this.view.rev},status);if(status===200&&!r.unchanged)this.view=r;return this.view}
 async act(action,data=null,status=200){const r=await this.call('change',{action,data,rev:this.view.rev},status);if(status===200)this.view=r;return r}
}
async function wake(){
 const began=Date.now()
 while(Date.now()-began<150000){
  try{if((await fetch(origin+'/health',{signal:AbortSignal.timeout(20000)})).ok)return Date.now()-began}catch{}
  await new Promise(r=>setTimeout(r,2000))
 }
 throw Error('Service did not wake')
}
async function run(){
 const wakeMs=await wake(),began=Date.now()
 console.log('Awake after',wakeMs,'ms')
 const page=await fetch(origin+'/');same(page.status,200)
 if(remote)assert.match(page.headers.get('strict-transport-security')||'',/max-age/)
 same((await fetch(origin+'/mobile/')).status,200)
 for(const p of ['/book/1.jpg','/platform/store.cjs','/SOURCE','/vercel.json','/package.json','/app/assets/type/roboto-regular.ttf','/.git/config','/fixtures/demo-home.json'])same((await fetch(origin+p)).status,404,p)
 same((await post('state',{},null)).status,401)
 same((await post('state',{},null,{origin:'https://example.invalid'})).status,403)
 const sari=new Client('sari'),ratih=new Client('ratih'),mira=new Client('mira'),dimas=new Client('dimas')
 await sari.login();await sari.act('reset')
 await ratih.login();await mira.login();await dimas.login()
 await sari.act('approve',null,409)
 await sari.act('draft',{scenario:'together'})
 let pending=structuredClone(sari.view.pending)
 same([pending.plan.mode,pending.plan.calls],['rules',0],'Hosted service must not call a model')
 const forged=structuredClone(pending);forged.plan.tasks.pop()
 await sari.act('approve',forged,409)
 await dimas.act('approve',pending,403)
 await sari.act('approve',pending)
 same((await ratih.poll()).receipts.length,1);same((await dimas.poll()).task.action,'check_ride')
 await sari.act('obstacle','ride');await sari.act('draft')
 pending=structuredClone(sari.view.pending);await sari.act('approve',pending)
 same((await dimas.poll()).task.action,'check_alternative')
 await sari.act('attended');await ratih.poll()
 await ratih.act('record',{visit:{subject:'P-02',component:'K24-096-01',payload:{event:'ANC17',slot:'synthetic',actual:'2026-12-17T09:12:00+07:00',site:'Melati',provider:'ratih'}},pressure:{systolic:116,diastolic:74,unit:'mmHg'}})
 await mira.poll()
 const by=c=>mira.view.records.find(r=>r.component===c).id
 const proof={entry:by('K24-096-01'),report:mira.view.attendance.id,vitals:by('K24-096-02')}
 await ratih.act('verify',proof,403);await mira.act('verify',proof)
 await sari.poll();same(sari.view.verifications.length>0,true)
 const {pdf}=await sari.call('passport',{subject:'P-02',rev:sari.view.rev,ids:[proof.entry,proof.vitals]})
 same(Buffer.from(pdf,'base64').subarray(0,5).toString(),'%PDF-')
 await sari.act('consent',{key:'consent',enabled:false})
 await ratih.poll(403);await mira.act('follow','confirm',403)
 await sari.act('reset')
 // The new mother starts empty, and nobody at the clinic reads her file before she allows it.
 const baru=new Client('baru'),next=new Client('baru');await baru.login();await next.login()
 same([baru.view.start,baru.view.records.length,baru.view.week],[true,0,null])
 await baru.act('household',{pregnancy:{basis:'unknown'},children:[]});same(baru.view.start,undefined)
 // Another visitor stays on an empty file, and the same visitor finds hers again.
 await next.poll();same(next.view.start,true)
 await baru.call('logout',{});await baru.login();same(baru.view.start,undefined)
 await baru.act('reset');same(baru.view.start,true)
 // A sign-out must hold wherever the next request lands.
 await dimas.login();await dimas.call('logout',{});for(let i=0;i<4;i++)await dimas.poll(401)
 const result={target:remote?'hosted':'local rehearsal',time:new Date().toISOString(),wakeMs,workflowMs:Date.now()-began,checks,
  steps:'draft, approve, replan, approve, attend, record, verify, passport, revoke, reset',drafting:'rule-based, no model call'}
 fs.writeFileSync(path.join(__dirname,'../evidence/release/hosted'+(remote?'':'-rehearsal')+'.json'),JSON.stringify(result,null,1)+'\n')
 console.log('PASS',checks,'checks ·',result.target)
}
run().catch(e=>{console.error('FAILED ·',e.message.split('\n')[0]);process.exitCode=1})
