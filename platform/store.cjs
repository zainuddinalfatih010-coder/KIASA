'use strict'
// Bounded synthetic workspace. Loopback emulators unless config.cjs names the hosted demo project.
const {createHash,randomBytes,randomUUID}=require('node:crypto')
const config=require('./config.cjs')
const target=config.backend(),space=config.space()
const project=target.project
const base='projects/'+project+'/databases/(default)/documents'
const root=space?base+'/spaces/'+space:base
const accounts=['sari','ratih','mira','dimas']
// A real account from another household. It authenticates but is never a member of this case.
const outsiders=['lina']
const mainCase='cases/P-02'
// Two examples need no password: a mother who starts with nothing, and a private copy of Sari's case.
// Every visitor gets a document of their own, never Sari's, and only the random key in its name opens it again.
const newcomer='baru',sample='contoh'
const guestCase=(key,kind=newcomer)=>[newcomer,sample].includes(kind)&&typeof key==='string'&&/^[a-f0-9]{32}$/.test(key)?'cases/'+kind+'-'+key:null
const isGuest=id=>/^cases\/(baru|contoh)-[a-f0-9]{32}$/.test(id)
const known=id=>id===mainCase||id==='cases/alternate'||isGuest(id)
function requireThat(ok,code=403){if(!ok)throw Object.assign(Error('Refused'),{code})}

async function identity(name,password,create=false){
 requireThat([...accounts,...outsiders].includes(name)&&typeof password==='string'&&password.length>=12,401)
 const endpoint=create?'signUp':'signInWithPassword'
 const res=await fetch(target.identity+endpoint+'?key='+target.key,{
  method:'POST',redirect:'error',signal:AbortSignal.timeout(10000),headers:{'content-type':'application/json'},
  body:JSON.stringify({email:name+'@example.invalid',password,returnSecureToken:true})})
 requireThat(res.ok,401)
 const user=await res.json()
 requireThat(user.idToken&&user.localId,401)
 return user.localId
}
function encode(v){
 if(Array.isArray(v))return {arrayValue:{values:v.map(encode)}}
 if(v===null)return {nullValue:null}
 switch(typeof v){
  case 'number':return Number.isInteger(v)?{integerValue:String(v)}:{doubleValue:v}
  case 'string':return {stringValue:v}
  case 'boolean':return {booleanValue:v}
  case 'object':return {mapValue:{fields:Object.fromEntries(Object.entries(v).map(([k,x])=>[k,encode(x)]))}}
  default:throw Error('Unsupported field')
 }
}
function decode(v){
 if(v.mapValue)return Object.fromEntries(Object.entries(v.mapValue.fields||{}).map(([k,x])=>[k,decode(x)]))
 if(v.arrayValue)return (v.arrayValue.values||[]).map(decode)
 if(v.integerValue!==undefined)return Number(v.integerValue)
 return Object.values(v)[0]
}
async function store(path,body){
 const r=await fetch(target.firestore+(path===':commit'?base:root)+path,{
  method:body?'POST':'GET',redirect:'error',signal:AbortSignal.timeout(10000),
  headers:{'content-type':'application/json',authorization:'Bearer '+await target.token()},body:body&&JSON.stringify(body)})
 if(!body&&r.status===404)return null
 if(!r.ok){
  const status=(await r.json()).error?.status
  requireThat(false,['ALREADY_EXISTS','FAILED_PRECONDITION','ABORTED'].includes(status)?409:503)
 }
 return r.json()
}
async function read(id=mainCase){
 requireThat(known(id))
 const doc=await store('/'+id)
 return doc&&{data:decode({mapValue:doc}),version:doc.updateTime}
}
function write(key,value,version){
 return {update:{name:root+'/'+key,fields:encode(value).mapValue.fields},
  currentDocument:version?{updateTime:version}:{exists:false}}
}
// One atomic compare-and-swap, including append-only evidence and the complete audit event.
async function save(snapshot,actor,kind,extra={},context={},id=mainCase){
 requireThat(known(id))
 const {data,version}=snapshot
 data.rev++
 const event={id:randomUUID(),rev:data.rev,by:actor,kind,at:new Date().toISOString(),
  subject:kind==='privateRecord'?data.records.at(-1).subject:'P-02',site:data.site,grant:data.grant,epoch:data.epoch,orderV:data.order?.version??null,...context}
 data.events.push(event)
 const audit=write(id+'/audit/'+event.id,event)
 audit.updateTransforms=[{fieldPath:'receivedAt',setToServerValue:'REQUEST_TIME'}]
 const writes=[write(id,data,version),audit,...Object.entries(extra).map(([key,value])=>write(id+'/'+key,value))]
 await store(':commit',{writes})
}
// Separate append-only receipts. Unchanged polls never release a projection.
async function access(view,route,subject=null,id=mainCase){
 const item={at:new Date().toISOString(),actor:view.actor,route,subject,rev:view.rev,
  areas:Object.keys(view.permissions||{}).filter(k=>view.permissions[k]),
  anc:view.ancScope===true,records:view.records?.length??0,entries:view.entries?.length??0}
 await store(':commit',{writes:[write(id+'/access/'+randomUUID(),item)]})
}
// Sessions and counters for hosts without shared memory. Only a hash of the token is stored.
const digest=v=>createHash('sha256').update(target.key+'|'+v).digest('hex')
const durable={
 async get(token){
  const doc=await store('/sessions/'+digest(token))
  return doc&&decode({mapValue:doc})
 },
 set:(token,session)=>store(':commit',{writes:[write('sessions/'+digest(token),session)]}),
 // Never revives a session that was signed out meanwhile.
 stamp:(token,stamp)=>store(':commit',{writes:[{update:{name:root+'/sessions/'+digest(token),fields:encode({stamp}).mapValue.fields},
  updateMask:{fieldPaths:['stamp']},currentDocument:{exists:true}}]}),
 delete:token=>store(':commit',{writes:[{delete:root+'/sessions/'+digest(token)}]}),
 count:key=>durable.tally(Math.floor(Date.now()/60000)+'|'+key),
 // Atomic across instances. The key decides how long the count lives.
 async tally(key){
  const r=await store(':commit',{writes:[{transform:{document:root+'/limits/'+digest(key),
   fieldTransforms:[{fieldPath:'n',increment:{integerValue:'1'}}]}}]})
  return Number(r.writeResults[0].transformResults[0].integerValue)
 }
}
// The clinic opens the file that a new mother shared last. Reading it still depends on her permission.
const shared={
 async get(){const doc=await store('/guests/shared');return doc?decode({mapValue:doc}).case:null},
 set:id=>store(':commit',{writes:[{update:{name:root+'/guests/shared',fields:encode({case:id}).mapValue.fields}}]}),
 // A copy has a short code instead. It names the file for the clinic, and opens nothing without a clinic password.
 async issue(id){
  const code=[...randomBytes(8)].map(b=>'23456789ABCDEFGHJKLMNPQRSTUVWXYZ'[b&31]).join('')
  await store(':commit',{writes:[write('guests/'+code,{case:id})]})
  return code
 },
 async find(code){
  if(typeof code!=='string'||!/^[2-9A-HJ-NP-Z]{8}$/.test(code))return null
  const doc=await store('/guests/'+code);return doc?decode({mapValue:doc}).case:null
 }
}
// A separate space starts with the same synthetic people as the demo, so one set of passphrases fits both.
async function seats(){
 if(!space)return null
 const r=await fetch(target.firestore+base+'/'+mainCase,{redirect:'error',signal:AbortSignal.timeout(10000),headers:{authorization:'Bearer '+await target.token()}})
 requireThat(r.ok,503)
 const {members}=decode({mapValue:await r.json()})
 return Object.fromEntries(accounts.map(a=>[a,members[a].uid]))
}
async function recent(id=mainCase){
 const rows=await store('/'+id+':runQuery',{structuredQuery:{from:[{collectionId:'access'}],
  orderBy:[{field:{fieldPath:'at'},direction:'DESCENDING'}],limit:50}})
 return rows.filter(r=>r.document).map(r=>decode({mapValue:r.document}))
}
module.exports={seats,access,recent,durable,identity,read,save,accounts,newcomer,sample,mainCase,guestCase,isGuest,shared,outsiders,hosted:target.hosted,requireThat}
