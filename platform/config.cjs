'use strict'
// Two explicit targets. Loopback emulators by default, one hosted demo project only when named.
const {createSign}=require('node:crypto')
const env=process.env
const fail=m=>{throw Error('Configuration: '+m)}
const local={project:'demo-kiasa-integrated',auth:'127.0.0.1:19099',fire:'127.0.0.1:18080'}

/** Exchanges a service account key for a short-lived Firestore token. No SDK and no logging. */
function tokenSource(account,fetcher=fetch){
 let current=null,pending=null
 const b64=v=>Buffer.from(typeof v==='string'?v:JSON.stringify(v)).toString('base64url')
 async function issue(){
  const now=Math.floor(Date.now()/1000)
  const head=b64({alg:'RS256',typ:'JWT'})+'.'+b64({iss:account.client_email,scope:'https://www.googleapis.com/auth/datastore',
   aud:'https://oauth2.googleapis.com/token',iat:now,exp:now+3600})
  const signature=createSign('RSA-SHA256').update(head).sign(account.private_key,'base64url')
  const r=await fetcher('https://oauth2.googleapis.com/token',{method:'POST',redirect:'error',signal:AbortSignal.timeout(10000),
   headers:{'content-type':'application/x-www-form-urlencoded'},
   body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion:head+'.'+signature})})
  if(!r.ok)throw Object.assign(Error('Token'),{code:503})
  const {access_token,expires_in}=await r.json()
  current={value:access_token,until:Date.now()+(expires_in-120)*1000}
  return access_token
 }
 return async()=>{
  if(current&&current.until>Date.now())return current.value
  pending??=issue().finally(()=>{pending=null})
  return pending
 }
}
// A named space keeps a second deployment on its own documents inside the same project.
function space(){
 const name=env.KIASA_SPACE||''
 if(name&&!/^[a-z]{2,12}$/.test(name))fail('KIASA_SPACE')
 return name
}
/** One provider at a time. Cloudflare needs both its token and its account, and then takes the place of Gemini. */
function provider(){
 const key=env.KIASA_CF_TOKEN||'',account=env.KIASA_CF_ACCOUNT||''
 if(!key&&!account)return {name:'gemini',key:env.GEMINI_API_KEY||null}
 if(!key||!/^[0-9a-f]{32}$/.test(account))fail('KIASA_CF_TOKEN and KIASA_CF_ACCOUNT')
 return {name:'cloudflare',key,account}
}
// Provider calls. A hosted service needs both a daily and a lifetime ceiling, so the public demo stays off by default.
function ai(hosted){
 const whole=v=>/^\d{1,4}$/.test(v||'')?Number(v):0
 const daily=whole(env.KIASA_AI_CALLS),total=whole(env.KIASA_AI_TOTAL)
 if(!hosted)return {daily:Math.min(40,daily),total:Infinity}
 return daily&&total&&provider().key?{daily:Math.min(200,daily),total}:{daily:0,total:0}
}
/** Turns on the model for visitors who bring this code. Without it a visitor without a password never reaches a model. */
function judge(){
 const code=env.KIASA_JUDGE_CODE||''
 if(code&&!/^[A-Za-z0-9]{16,64}$/.test(code))fail('KIASA_JUDGE_CODE')
 return code
}
function backend(){
 if(env.KIASA_STORE!=='hosted'){
  for(const [key,value] of Object.entries({GCLOUD_PROJECT:local.project,FIRESTORE_EMULATOR_HOST:local.fire,FIREBASE_AUTH_EMULATOR_HOST:local.auth}))
   if(env[key]!==value)fail(key+' must name the local emulator')
  return {project:local.project,hosted:false,
   identity:'http://'+local.auth+'/identitytoolkit.googleapis.com/v1/accounts:',key:local.project,
   firestore:'http://'+local.fire+'/v1/',token:async()=>'owner'}
 }
 if(env.FIRESTORE_EMULATOR_HOST||env.FIREBASE_AUTH_EMULATOR_HOST)fail('hosted store cannot run with emulator variables')
 const project=env.KIASA_PROJECT
 if(!/^[a-z][a-z0-9-]{4,28}[a-z0-9]$/.test(project||'')||project.startsWith('demo-'))fail('KIASA_PROJECT')
 if(!env.KIASA_WEB_API_KEY)fail('KIASA_WEB_API_KEY')
 let account
 try{account=JSON.parse(env.KIASA_SERVICE_ACCOUNT)}catch{fail('KIASA_SERVICE_ACCOUNT is not JSON')}
 if(account.project_id!==project||!account.client_email||!account.private_key)fail('KIASA_SERVICE_ACCOUNT does not match KIASA_PROJECT')
 return {project,hosted:true,identity:'https://identitytoolkit.googleapis.com/v1/accounts:',key:env.KIASA_WEB_API_KEY,
  firestore:'https://firestore.googleapis.com/v1/',token:tokenSource(account)}
}
/** Public listener settings. The loopback defaults match the local integrated gate. */
function listener(){
 // Serverless instances share nothing, so sessions and limits must live in Firestore there.
 const serverless=env.VERCEL==='1'
 const origin=env.KIASA_ORIGIN||(serverless&&env.VERCEL_PROJECT_PRODUCTION_URL?'https://'+env.VERCEL_PROJECT_PRODUCTION_URL:env.RENDER_EXTERNAL_URL)
 if(!origin)return {origin:'http://127.0.0.1:18761',host:'127.0.0.1:18761',port:18761,bind:'127.0.0.1',open:false,book:true,
  limits:{login:15,logins:15,guest:15,change:Infinity,read:Infinity,pdf:Infinity}}
 const url=new URL(origin)
 if(url.origin!==origin||(url.protocol!=='https:'&&!['localhost','127.0.0.1'].includes(url.hostname)))fail('KIASA_ORIGIN must be an https origin')
 const port=Number(env.PORT)
 if(!serverless&&(!Number.isInteger(port)||port<1||port>65535))fail('PORT')
 return {origin,host:url.host,port,serverless,bind:url.protocol==='https:'?'0.0.0.0':'127.0.0.1',open:true,
  // Source page scans have no cleared publication rights.
  book:false,limits:{login:10,logins:60,guest:6,change:40,read:60,pdf:6}}
}
module.exports={ai,provider,judge,space,backend,listener,tokenSource}
