'use strict'
const http=require('node:http'),fs=require('node:fs/promises'),path=require('node:path')
const {randomBytes,createHash,timingSafeEqual}=require('node:crypto')
const config=require('./config.cjs'),net=config.listener(),judge=config.judge()
const {access,recent,durable,identity,read,accounts,newcomer,sample,mainCase,shared,requireThat:need}=require('./store.cjs')
const {prepare,authorization,provision,visit,project,change,catalog}=require('./workflow.cjs')
const root=path.resolve(__dirname,'..'),{host,limits}=net
const hash=v=>createHash('sha256').update(v).digest()
const invited=code=>!!judge&&typeof code==='string'&&timingSafeEqual(hash(code),hash(judge))
const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript','.mjs':'text/javascript','.css':'text/css','.json':'application/json','.wasm':'application/wasm','.webp':'image/webp','.ttf':'font/ttf','.otf':'font/otf'}
async function asset(url,res){
 const mobile=url.startsWith('/mobile/')
 const page=url.match(/^\/book\/(FRONT|KDT|BACK|\d{1,3})\.jpg$/)
 need(!page||net.book,404)
 let file
 const reader=url.match(/^\/book\/(FRONT|\d{1,3})\.json$/)
 if(reader&&net.book&&catalog.some(g=>g.page===reader[1]&&g.reader))file=path.join(root,'.local/integrated',reader[1]+'.json')
 else if(page)file=path.join(root,'.local/m3/panels',page[1]+'.jpg')
 else if(mobile){
  const name=url.slice(8)||'index.html'
  need(/^[a-zA-Z0-9_./-]+$/.test(name)&&!name.includes('..')&&!name.endsWith('.map'),404)
  file=path.join(root,'app/build/web',name)
 }else{
  need(['/','/monitor.css','/monitor.js','/connected.js','/registers.js'].includes(url),404)
  file=path.join(root,'care-monitor',url==='/'?'index.html':url.slice(1))
 }
 const data=await fs.readFile(file).catch(()=>null)
 need(data,404)
 res.setHeader('Content-Type',page?'image/jpeg':mime[path.extname(file)]||'application/octet-stream')
 res.end(data)
}
// Fixed one-minute windows, kept in memory. On a persistent host a restart also drops every session.
function limiter(){
 const seen=new Map()
 return (key,max)=>{
  const minute=Math.floor(Date.now()/60000),id=minute+'|'+key
  if(seen.size>5000)for(const k of seen.keys())if(!k.startsWith(minute+'|'))seen.delete(k)
  const n=(seen.get(id)||0)+1
  seen.set(id,n)
  need(n<=max,429)
 }
}
function memory(){
 const all=new Map()
 return {async get(k){return all.get(k)},async set(k,s){const now=Date.now();for(const [x,v] of all)if(v.until<=now)all.delete(x);all.set(k,s)},
  async stamp(){},async delete(k){const s=all.get(k);if(s)s.until=0;all.delete(k)}}
}
function handler(){
 let ready=null
 const sessions=net.serverless?durable:memory(),local=limiter()
 // Costly actions are also counted across instances.
 const allow=async(key,max,shared)=>{local(key,max);if(shared&&net.serverless)need(await durable.count(key)<=max,429)}
 return async(req,res)=>{
  res.setHeader('Cache-Control','no-store')
  res.setHeader('X-Frame-Options','DENY')
  res.setHeader('X-Content-Type-Options','nosniff')
  res.setHeader('Referrer-Policy','no-referrer')
  if(net.origin.startsWith('https:'))res.setHeader('Strict-Transport-Security','max-age=31536000')
  const respond=(o,status=200)=>{res.statusCode=status;res.setHeader('Content-Type','application/json');res.end(JSON.stringify(o))}
  try{
   need(req.headers.host===host&&(!req.headers.origin||req.headers.origin===net.origin))
   const target=new URL(req.url,net.origin)
   const url=net.serverless&&target.pathname.startsWith('/api/')?'/'+target.searchParams.get('route'):target.pathname
   // Liveness only. Probes must not spend the Firestore quota.
   if(req.method==='GET'&&url==='/health')return respond({ok:true})
   if(req.method==='GET'&&url==='/registers')return respond(require('./registers.cjs').forms)
   if(req.method==='GET'&&url==='/catalog')return respond(catalog)
   if(req.method==='GET'){need(!net.serverless,404);return await asset(url,res)}
   need(req.method==='POST'&&req.headers['content-type']?.startsWith('application/json'),400)
   let text=''
   for await(const chunk of req){text+=chunk;need(text.length<16384,413)}
   // Some hosts read the stream first and hand over the parsed body.
   if(!text&&req.body!=null){text=typeof req.body==='string'?req.body:JSON.stringify(req.body);need(text.length<16384,413)}
   const body=JSON.parse(text)
   if(url==='/login'){
    if(net.open)await (ready??=prepare().catch(e=>{ready=null;throw e}))
    const from=net.open?String(req.headers['x-forwarded-for']||req.socket.remoteAddress).split(',')[0].trim():'local'
    await allow('login:'+from+':'+String(body.actor).slice(0,20),limits.login,true);await allow('logins',limits.logins)
    // The two examples are open to anyone. Every other account still needs its password.
    const guest=[newcomer,sample].includes(body.actor)?await visit(body.actor,body.key,invited(body.judge),()=>allow('guest:'+from,limits.guest,true)):null
    // Whoever holds the key of a copy may look at it as Sari or as Dimas. No other role, and no other document.
    const own=guest?null:await identity(body.actor,body.password),actor=guest?(body.actor===sample&&body.as==='dimas'?'dimas':'sari'):body.actor
    // Each session is bound to one document for its whole life.
    // Only the clinic may name another one, after its password, and the family's permission still decides.
    const clinic=['ratih','mira'].includes(actor)
    const id=guest?.id??(clinic&&body.code!==undefined?await shared.find(body.code):actor!=='sari'&&body.case===newcomer?await shared.get():mainCase)
    need(id!==null)
    const snapshot=await read(id)
    need(snapshot?.data.members.sari&&(!guest||snapshot.data.members.sari.uid==='guest:'+guest.key),401)
    const uid=guest?snapshot.data.members[actor].uid:own
    need(snapshot.data.members[actor]?.uid===uid,401)
    const data=project(snapshot.data,actor)
    await access(data,'login',null,id)
    const token=randomBytes(32).toString('hex')
    await sessions.set(token,{actor,uid,case:id,stamp:authorization(snapshot.data,actor),until:Date.now()+1800000})
    return respond({token,data,...(guest?{key:guest.key}:{})})
   }
   const key=req.headers.authorization?.match(/^Bearer ([a-f0-9]{64})$/)?.[1]
   const session=key&&await sessions.get(key)
   need(session&&session.until>Date.now(),401)
   await allow(url==='/change'?'change:'+session.case+session.actor:url==='/passport'?'pdf:'+session.case+session.actor:'read:'+key,url==='/change'?limits.change:url==='/passport'?limits.pdf:limits.read,['/change','/passport'].includes(url))
   if(url==='/logout'){await sessions.delete(key);return respond({})}
   if(url==='/change'){
    const stamp=session.stamp,view=await change(session,body)
    if(session.stamp!==stamp)await sessions.stamp(key,session.stamp)
    await access(view,'change',null,session.case)
    return respond(view)
   }
   need(['/state','/journal','/passport','/privacy'].includes(url),404)
   const snapshot=await read(session.case)
   need(snapshot.data.members[session.actor]?.uid===session.uid,401)
   need(session.stamp===authorization(snapshot.data,session.actor),403)
   const view=project(snapshot.data,session.actor)
   if(url==='/state'){
    if(body?.rev===view.rev)return respond({unchanged:true,rev:view.rev})
    await access(view,'state',null,session.case)
    return respond(view)
   }
   need(session.actor==='sari')
   need(body?.rev===view.rev,409)
   const {journal,passport,pdf}=require('./journal.cjs')
   const result=url==='/journal'?{events:journal(view,body.subject)}:url==='/privacy'?{access:await recent(session.case)}:{pdf:await pdf(passport(view,body))}
   need((await sessions.get(key))?.until>Date.now(),401)
   need((await read(session.case)).version===snapshot.version,409)
   await access(view,url.slice(1),url==='/privacy'?null:body.subject,session.case)
   return respond(result)
  }catch(e){respond({error:'rejected'},Number.isInteger(e.code)?e.code:e instanceof SyntaxError?400:503)}
 }
}
async function start(passwords){
 // Hosted accounts are seeded once by seed.cjs. The service never holds demo passwords.
 if(passwords)await provision(passwords)
 else if(!await read())throw Error('Seed the demo case first')
 const server=http.createServer(handler())
 await new Promise((resolve,reject)=>server.once('error',reject).listen(net.port,net.bind,resolve))
 return server
}
module.exports=start
module.exports.handler=handler
if(require.main===module){
 const hosted=require('./store.cjs').hosted
 const passwords=hosted?null:Object.fromEntries(accounts.map(a=>[a,process.env['KIASA_'+a.toUpperCase()]]))
 start(passwords).then(()=>{
  console.log('Kiasa synthetic · '+net.origin+'/mobile/ · '+net.origin+'/')
  if(hosted)return
  console.log('Press Enter to shut down cleanly.')
  process.stdin.once('data',()=>process.exit(0))
 }).catch(e=>{console.error('Startup failed',e.message.startsWith('Configuration')||e.message.startsWith('Seed')?e.message:e.code||'check emulator and local account configuration');process.exitCode=1})
}
