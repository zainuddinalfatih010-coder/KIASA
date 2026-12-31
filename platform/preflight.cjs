'use strict'
// Owner-run. Proves that the hosted service account can make every Firestore call the runtime makes,
// and that it cannot administer accounts. Uses one throwaway document and removes it. Prints no secrets.
const assert=require('node:assert/strict')
const {createSign,randomUUID}=require('node:crypto')
if(process.env.KIASA_STORE!=='hosted')throw Error('Set KIASA_STORE=hosted')
const target=require('./config.cjs').backend()
const root='projects/'+target.project+'/databases/(default)/documents',name=root+'/preflight/'+randomUUID()
async function fire(path,body){
 const r=await fetch(target.firestore+path,{method:body?'POST':'GET',redirect:'error',signal:AbortSignal.timeout(15000),
  headers:{'content-type':'application/json',authorization:'Bearer '+await target.token()},body:body&&JSON.stringify(body)})
 const data=await r.json()
 return {status:r.status,code:data.error?.status,data}
}
const fields=n=>({n:{integerValue:String(n)},at:{stringValue:'x'}})
const commit=writes=>fire(root+':commit',{writes})
async function step(label,call,want){
 const r=await call()
 if(r.status!==want[0]||want[1]&&r.code!==want[1])throw Error(label+' · HTTP '+r.status+' '+(r.code||''))
 console.log('ok  ',label)
 return r
}
async function admin(){
 const a=JSON.parse(process.env.KIASA_SERVICE_ACCOUNT),now=Math.floor(Date.now()/1000)
 const b64=v=>Buffer.from(JSON.stringify(v)).toString('base64url')
 const head=b64({alg:'RS256',typ:'JWT'})+'.'+b64({iss:a.client_email,scope:'https://www.googleapis.com/auth/cloud-platform',aud:'https://oauth2.googleapis.com/token',iat:now,exp:now+600})
 const assertion=head+'.'+createSign('RSA-SHA256').update(head).sign(a.private_key,'base64url')
 const {access_token}=await (await fetch('https://oauth2.googleapis.com/token',{method:'POST',body:new URLSearchParams({grant_type:'urn:ietf:params:oauth:grant-type:jwt-bearer',assertion})})).json()
 if(!access_token)throw Error('account check · no access token')
 const r=await fetch('https://identitytoolkit.googleapis.com/v1/projects/'+target.project+'/accounts:batchGet?maxResults=1',{redirect:'error',
  signal:AbortSignal.timeout(15000),headers:{authorization:'Bearer '+access_token}})
 const {error}=await r.json(),reason=/^[A-Z_]+/.exec(error?.message||'')?.[0]||''
 // Identity Toolkit reports a missing permission as 400 INSUFFICIENT_PERMISSION or 403 PERMISSION_DENIED.
 // The reason must say so. A bare 400 could be a malformed request and proves nothing.
 const denied=r.status===400&&reason==='INSUFFICIENT_PERMISSION'||r.status===403&&(reason==='INSUFFICIENT_PERMISSION'||error?.status==='PERMISSION_DENIED'&&!JSON.stringify(error).includes('SERVICE_DISABLED'))
 if(!denied)throw Error('cannot list accounts · HTTP '+r.status+' '+(error?.status||'')+' '+reason)
 console.log('ok   cannot list accounts ·',r.status,reason||error.status)
}
async function run(){
 let made=false
 try{
  await step('read a missing document',()=>fire(name),[404])
  const first=await step('create with precondition',()=>commit([{update:{name,fields:fields(1)},currentDocument:{exists:false},
   updateTransforms:[{fieldPath:'received',setToServerValue:'REQUEST_TIME'}]}]),[200]);made=true
  const version=first.data.writeResults[0].updateTime
  await step('read it back',()=>fire(name),[200])
  await step('update with matching version',()=>commit([{update:{name,fields:fields(2)},currentDocument:{updateTime:version}}]),[200])
  await step('refuse a stale version',()=>commit([{update:{name,fields:fields(3)},currentDocument:{updateTime:version}}]),[400,'FAILED_PRECONDITION'])
  await step('query',()=>fire(root+':runQuery',{structuredQuery:{from:[{collectionId:'preflight'}],orderBy:[{field:{fieldPath:'at'},direction:'DESCENDING'}],limit:1}}),[200])
  await admin()
 }finally{if(made)assert.equal((await commit([{delete:name}])).status,200,'Remove the preflight document by hand')}
 const open=await fetch(target.firestore+root+'/cases/P-02',{signal:AbortSignal.timeout(15000)})
 assert.equal(open.status,403,'Direct public database reads must be refused · HTTP '+open.status)
 console.log('ok   direct public read refused\nPASS service account is sufficient and limited')
}
run().catch(e=>{console.error('STOP ·',e.message);process.exitCode=1})
