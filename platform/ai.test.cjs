'use strict'
// The hosted model path on emulators: two instances that share nothing, a separate space and a stubbed model.
const assert=require('node:assert/strict')
const http=require('node:http'),{spawn}=require('node:child_process'),{randomUUID,generateKeyPairSync}=require('node:crypto')
const project='kiasa-ai-check',port=18780
if(process.env.KIASA_RIG){
 const real=globalThis.fetch
 globalThis.fetch=async(u,o)=>{
  u=String(u)
  if(u.startsWith('https://oauth2.googleapis.com/'))return Response.json({access_token:'owner',expires_in:3600})
  if(u.startsWith('https://firestore.googleapis.com/')){
   const r=await real(u.replace('https://firestore.googleapis.com','http://127.0.0.1:18080'),o)
   // Map keys have no promised order in Firestore, but the emulator keeps ours. Return them in another order.
   const mix=v=>Array.isArray(v)?v.map(mix):v&&typeof v==='object'?Object.fromEntries(Object.keys(v).sort().map(k=>[k,mix(v[k])])):v
   return Response.json(mix(await r.json()),{status:r.status})
  }
  if(u.startsWith('https://identitytoolkit.googleapis.com/'))return real(u.replace('https://','http://127.0.0.1:19099/'),o)
  const cf=u==='https://api.cloudflare.com/client/v4/accounts/'+process.env.KIASA_CF_ACCOUNT+'/ai/v1/chat/completions'
  if(!cf&&!u.startsWith('https://generativelanguage.googleapis.com/'))throw Error('Unexpected outbound call')
  if(cf&&o.headers.authorization!=='Bearer '+process.env.KIASA_CF_TOKEN)throw Error('Wrong key')
  const {contents,messages}=JSON.parse(o.body)
  const read=cf?messages.filter(m=>m.role==='tool').map(m=>({name:messages[2].tool_calls.find(c=>c.id===m.tool_call_id).function.name,response:{result:JSON.parse(m.content)}}))
   :contents.at(-1).parts.filter(p=>p.functionResponse).map(p=>p.functionResponse)
  process.send('model')
  const of=n=>read.find(r=>r.name===n)?.response.result
  const parts=!read.length?['read_appointment','read_permissions','read_preparation'].map(name=>({functionCall:{name,args:{}}}))
   :[{functionCall:{name:'propose_logistics',args:(k=>({
     mother:k==='kendaraan_batal_tanpa_pengganti'?'confirm_and_ask_transport':'confirm_time',
     family:!of('read_permissions').izinPendamping?'none':k==='kendaraan_batal_tanpa_pengganti'?'check_alternative':'check_ride',
     reminder:k?'early':'evening'}))(of('read_preparation').kendala)}}]
  if(cf)return Response.json({choices:[{finish_reason:'tool_calls',message:{content:null,tool_calls:parts.map(({functionCall:f},i)=>({id:'c'+i,type:'function',function:{name:f.name,arguments:JSON.stringify(f.args)}}))}}]})
  return Response.json({candidates:[{finishReason:'STOP',content:{role:'model',parts}}]})
 }
 if(process.env.KIASA_RIG==='seed')require('./seed.cjs')
 else http.createServer(require('./server.cjs').handler()).listen(Number(process.env.KIASA_RIG),'127.0.0.1')
 return
}
const {privateKey}=generateKeyPairSync('rsa',{modulusLength:2048,privateKeyEncoding:{type:'pkcs8',format:'pem'},publicKeyEncoding:{type:'spki',format:'pem'}})
const passwords=Object.fromEntries(['SARI','RATIH','MIRA','DIMAS'].map(a=>['KIASA_'+a,randomUUID()])),origin='http://localhost:'+port
const env={PATH:process.env.PATH,SystemRoot:process.env.SystemRoot,TEMP:process.env.TEMP,VERCEL:'1',KIASA_STORE:'hosted',KIASA_PROJECT:project,KIASA_WEB_API_KEY:'x',KIASA_ORIGIN:origin,
 KIASA_SERVICE_ACCOUNT:JSON.stringify({project_id:project,client_email:'t@example.invalid',private_key:privateKey}),KIASA_DEMO_RESET:'1',GEMINI_API_KEY:'stub',KIASA_AI_CALLS:'200'}
let asked=0,kids=[],turn=0
const child=(extra,file=__filename)=>{const c=spawn(process.execPath,[file],{env:{...env,...extra},stdio:['ignore','inherit','inherit','ipc']});c.on('message',()=>asked++);return c}
const done=c=>new Promise(r=>c.on('exit',r))
async function serve(extra){
 kids.forEach(k=>k.kill());kids=[18781,18782].map(p=>child({...extra,KIASA_RIG:String(p)}))
 for(const p of [18781,18782])for(let i=0;;i++){try{await fetch('http://127.0.0.1:'+p+'/health');break}catch(e){if(i>60)throw e;await new Promise(r=>setTimeout(r,250))}}
}
const proxy=http.createServer((q,s)=>{
 const p=http.request({port:18781+turn++%2,path:q.url,method:q.method,headers:q.headers},r=>{s.writeHead(r.statusCode,r.headers);r.pipe(s)})
 p.on('error',()=>{s.statusCode=502;s.end('{}')});q.pipe(p)
})
const doc=async path=>(await fetch('http://127.0.0.1:18080/v1/projects/'+project+'/databases/(default)/documents/'+path,{headers:{authorization:'Bearer owner'}})).json()
async function client(actor,judge){
 let token
 const post=async(route,body)=>{const r=await fetch(origin+'/'+route,{method:'POST',headers:{'content-type':'application/json',...(token?{authorization:'Bearer '+token}:{})},body:JSON.stringify(body)});assert.equal(r.status,200,route+' '+(body.action||''));return r.json()}
 const r=await post('login',{actor,password:passwords['KIASA_'+actor.toUpperCase()],judge});token=r.token
 let view=r.data
 return async(action,data=null)=>view=await post('change',{action,data,rev:view.rev})
}
async function run(){
 await new Promise(r=>proxy.listen(port,r))
 assert.equal(await done(child({...passwords,KIASA_RIG:'seed'})),0)
 const demo=await doc('cases/P-02')
 // The demo has a key and a daily number but no lifetime ceiling, so it must never ask a model.
 await serve({})
 let sari=await client('sari');await sari('reset');let v=await sari('draft',{scenario:'together'})
 assert.deepEqual([v.pending.plan.mode,v.pending.plan.calls,asked],['rules',0,0]);await sari('reset')
 const before=await doc('cases/P-02');assert.notEqual(before.updateTime,demo.updateTime)
 // The separate space fills itself, runs the full check, and leaves the demo untouched.
 await serve({KIASA_SPACE:'uji',KIASA_AI_TOTAL:'14'})
 assert.equal(await done(child({KIASA_SARI:passwords.KIASA_SARI},require.resolve('./hosted.live.cjs'))),0)
 assert.equal(asked,10)
 assert.equal((await doc('cases/P-02')).updateTime,before.updateTime)
 assert.ok((await doc('spaces/uji/cases/P-02')).fields)
 // Four calls are left for both instances together, then the labelled rules take over.
 sari=await client('sari');const modes=[]
 for(let i=0;i<4;i++){await sari('reset');v=await sari('draft',{scenario:'together'});modes.push(v.pending.plan.mode+' '+v.pending.plan.failure)}
 await sari('reset')
 assert.deepEqual([modes,asked],[['live null','live null','rules 429','rules 429'],14])
 // Visitors without a password never reach the model, whatever they send. The judges' link does, for twelve calls a copy.
 // This half runs on Workers AI, with no Gemini key at all.
 const cf={GEMINI_API_KEY:'',KIASA_CF_TOKEN:'stub',KIASA_CF_ACCOUNT:'a'.repeat(32)}
 const judge='Juri'+randomUUID().replaceAll('-','')
 await serve({...cf,KIASA_SPACE:'tamu',KIASA_AI_TOTAL:'100'});await (await client('contoh',judge))('draft',{scenario:'alone'});assert.equal(asked,14)
 await serve({...cf,KIASA_SPACE:'tamu',KIASA_AI_TOTAL:'100',KIASA_JUDGE_CODE:judge})
 const minute=()=>new Promise(r=>setTimeout(r,60050-Date.now()%60000)) // Six new copies a minute is the real limit.
 await minute()
 for(const wrong of [undefined,'',judge.slice(1),judge+'x',[judge],{length:36}]){
  const open=await client('contoh',wrong);v=await open('draft',{scenario:'alone'});assert.deepEqual([v.pending.plan.mode,asked],['rules',14])
 }
 await minute()
 const invited=await client('contoh',judge);modes.length=0
 for(let i=0;i<7;i++){v=await invited('draft',{scenario:'together'});assert.equal(v.judge,undefined);if(i<6)assert.equal(v.pending.plan.provider,'gemma-4-26b-a4b-it');modes.push(v.pending.plan.mode);await invited('reset')}
 assert.deepEqual([modes,asked],[['live','live','live','live','live','live','rules'],26])
 console.log('PASS · demo stays off, separate space, shared ceiling across two instances, visitors only through the judges link')
}
run().then(()=>0,e=>{console.error('FAILED ·',e.message);return 1}).then(c=>{kids.forEach(k=>k.kill());process.exit(c)})
