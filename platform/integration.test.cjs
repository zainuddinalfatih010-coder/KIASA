'use strict'
delete process.env.GEMINI_API_KEY
const assert=require('node:assert/strict')
const {randomUUID}=require('node:crypto')
const {spawn}=require('node:child_process')
const {accounts,read,save}=require('./store.cjs')
const start=require('./server.cjs')
const passwords=Object.fromEntries(accounts.map(a=>[a,randomUUID()]))
const tokens={}
const base='http://127.0.0.1:18761'
let checks=0
async function api(a,path,body={},status=200){
 const r=await fetch(base+'/'+path,{method:'POST',headers:{'content-type':'application/json',authorization:'Bearer '+tokens[a]},body:JSON.stringify(body)})
 const result=await r.json()
 if(status){assert.equal(r.status,status,a+' '+(body.action||path)+' returned '+r.status);checks++}
 return status?result:r.status
}
const login=async a=>{const r=await api(a,'login',{actor:a,password:passwords[a]});tokens[a]=r.token;return r.data}
const write=(a,rev,action,data=null,status=200)=>api(a,'change',{rev,action,data},status)
const state=a=>api(a,'state')
const close=s=>new Promise(resolve=>s.close(resolve))
async function browser(registers=false){
 const proc=spawn('python',['-X','utf8','platform/clients.py',...(registers?['--registers']:[])],{cwd:require('node:path').resolve(__dirname,'..'),stdio:['pipe','inherit','inherit']})
 proc.stdin.end(JSON.stringify(passwords))
 await new Promise((resolve,reject)=>proc.on('exit',n=>n?reject(Error('UI check failed')):resolve()))
}
async function run(){
 let server=await start(passwords)
 try{
 const raw=await fetch('http://127.0.0.1:18080/v1/projects/demo-kiasa-integrated/databases/(default)/documents/cases/P-02')
 assert.equal(raw.status,403)
 const catalog=await (await fetch(base+'/catalog')).json()
 assert.equal(catalog.length,397)
 const pages=new Set(catalog.map(c=>c.page))
 const readers=new Set(catalog.filter(g=>g.reader).map(g=>g.page))
 // A public copy leaves the book out. Then every one of its pages must be refused instead.
 const book=require('node:fs').existsSync(require('node:path').resolve(__dirname,'../sources/Buku_KIA_2024.pdf'))
 if(!book){
  for(const n of pages)assert.equal((await fetch(base+'/book/'+n+'.jpg')).status,404)
  for(const n of readers)assert.equal((await fetch(base+'/book/'+n+'.json')).status,404)
  console.log('SKIPPED book page content, sources/Buku_KIA_2024.pdf is not here')
 }else for(const n of pages)assert.ok((await (await fetch(base+'/book/'+n+'.jpg')).arrayBuffer()).byteLength>1000)
 if(book)for(const page of readers){
  const blocks=await (await fetch(base+'/book/'+page+'.json')).json()
  assert.ok(blocks.length&&blocks.every(s=>typeof s==='string'&&s.trim()))
 }
 console.log('Catalog',catalog.length,'pages',pages.size,'family entry groups',catalog.filter(c=>c.entry).length)
 await api('sari','state',{},401)
 await api('sari','login',{actor:'sari',password:randomUUID()},401)
 for(const a of accounts)await login(a)
 let d=await state('sari')
 assert.equal(d.week*7+d.days,171)
 assert.deepEqual(Object.keys(await state('dimas')).sort(),['actor','reported','rev','task'])
 const self={subject:'P-02',component:'self-pressure',payload:{systolic:112,diastolic:72,unit:'mmHg'}}
 await write('sari',d.rev,'record',{...self,subject:'C-01'},403)
 await write('sari',d.rev,'record',{...self,payload:{...self.payload,verified:true}},422)
 await write('ratih',d.rev,'draft',{scenario:'together'},403)
 await write('sari',d.rev,'draft',null,422)
 d=await write('sari',d.rev,'draft',{scenario:'together'})
 const stale=d.pending
 const forged=structuredClone(stale);forged.plan.tasks[0].owner='mira'
 await write('sari',d.rev,'approve',forged,409)
 await write('dimas',d.rev,'approve',stale,403)
 d=await write('sari',d.rev,'record',self)
 await write('sari',d.rev,'approve',stale,409)
 assert.equal(d.tasks.length,0)
 const g=catalog.find(c=>c.kind==='Milestone'&&c.entry)
 const privateData={subject:g.entry.subject,component:g.id,payload:{axis:0,item:g.items[0].id,answer:'unknown'}}
 d=await write('sari',d.rev,'record',privateData)
 assert.equal((await state('mira')).records.length,1)
 d=await write('sari',d.rev,'consent',{key:'consent',enabled:false})
 await api('mira','state',{},403)
 await write('ratih',d.rev,'follow','confirm',403)
 d=await write('sari',d.rev,'consent',{key:'consent',enabled:true})
 await api('ratih','state',{},403)
 await login('ratih');await login('mira')
 const future={visit:{subject:'P-02',component:'K24-096-01',payload:{event:'ANC17',slot:'synthetic',actual:'2026-12-17T09:12:00+07:00',site:'Melati',provider:'ratih'}},pressure:null}
 await write('ratih',d.rev,'record',future,403)
 await write('sari',d.rev,'record',future.visit,403)
 await write('sari',d.rev,'record',{...self,component:'K24-096-02'},403)
 await write('sari',d.rev,'record',{...privateData,subject:'P-02'},403)
 await write('sari',d.rev,'record',{...privateData,payload:{...privateData.payload,axis:1}},422)
 await write('dimas',d.rev,'consent',{key:'ancScope',enabled:true},403)
 d=await write('sari',d.rev,'consent',{key:'ancScope',enabled:true})
 await api('ratih','state',{},403)
 await login('ratih');await login('mira')
 console.log('Before UI checks',checks)
 await browser()
 d=await state('sari')
 assert.equal(d.verifications.length,1)
 const choice=d.records.find(r=>r.component==='K24-033-03')
 assert.equal(choice?.sourceRow.decision,'unknown')
 assert.equal(choice.subject,'P-01')
 assert.equal(choice.visibility,'private')
 assert.equal(d.receipts.length,2)
 assert.equal(d.tasks.length,2)
 assert.equal(d.tasks[1].action,'check_alternative')
 assert.equal(d.reminder.at,'2026-12-16T08:00:00+07:00')
 assert.equal(d.receipts[0].plan.schedule.at,'2026-12-16T20:00:00+07:00')
 assert.equal(d.receipts[1].plan.prior,d.receipts[0].plan.id)
 assert.ok(d.receipts.every(r=>r.plan.provider==='rules'))
 const rawRoot='http://127.0.0.1:18080/v1/projects/demo-kiasa-integrated/databases/(default)/documents/cases/P-02/'
 async function docs(key){
  const res=await fetch(rawRoot+key,{headers:{authorization:'Bearer owner'}})
  assert.equal(res.status,200)
  return (await res.json()).documents||[]
 }
 for(const [k,n] of Object.entries({receipts:2,tasks:4,reminders:2,reports:1,records:10,checks:1,audit:d.rev}))assert.equal((await docs(k)).length,n,k)
 // Force the last append-only write to conflict and observe atomic rollback.
 const snapshot=await read()
 await assert.rejects(save(snapshot,'sari','rollback',{'tasks/orphan':{owner:'sari'},['checks/'+d.verifications[0].id]:{invalid:true}}),{code:409})
 assert.equal((await docs('tasks')).length,4)
 assert.equal((await docs('audit')).length,d.rev)
 assert.equal((await read()).data.rev,d.rev)
 const approval=d.receipts[1]
 const replay=await write('sari',approval.plan.version,'approve',{plan:approval.plan,digest:approval.digest})
 assert.equal(replay.rev,d.rev)
 assert.ok(d.verifications[0].vitals)
 assert.equal(d.records.find(r=>r.id===d.verifications[0].vitals).payload.pressure.systolic,116)
 const details=d.records.filter(r=>r.visibility==='anc')
 assert.equal(details.length,5)
 assert.equal(details.find(r=>r.contract==='Services').payload.administered,'2026-12-17T09:10:00+07:00')
 assert.equal(details.find(r=>r.payload.test==='hb').payload.batch,'DEMO-HB')
 assert.equal(details.find(r=>r.payload.test==='protein').payload.batch,undefined)
 assert.deepEqual(d.verifications[0].observations,details.map(r=>r.id))
 assert.equal(details.find(r=>r.contract==='Vitals').payload.weight.value,58.9)
 assert.equal(details.find(r=>r.contract==='Fetal').payload.fetus,'ANC17-F1')
 assert.equal(details.find(r=>r.contract==='Labs').payload.result.numeric,12.1)
 assert.equal((await state('dimas')).records,undefined)
 d=await write('sari',d.rev,'consent',{key:'ancScope',enabled:false})
 await api('mira','state',{},403)
 const restricted=await login('mira')
 assert.equal(restricted.records.length,3)
 assert.equal(restricted.verifications[0].observations,undefined)
 assert.ok(!JSON.stringify(restricted).includes('Negatif'))
 const proof={vitals:d.verifications[0].vitals,entry:d.verifications[0].id,report:d.attendance.id}
 await write('mira',d.rev,'verify',proof,403)
 d=await write('sari',d.rev,'consent',{key:'family',enabled:false})
 await api('dimas','state',{},403)
 const weeks=catalog.find(c=>c.kind==='Week'&&c.first===25)
 await write('sari',d.rev,'record',{subject:'P-02',component:weeks.id,payload:{axis:25,item:weeks.entry.items[0].id,answer:'yes'}},422)
 for(const c of catalog.filter(c=>c.entry)){
  const subject=c.kind==='Week'&&c.first>24?'P-01':c.entry.subject
  const payload={axis:c.first||0,item:c.entry.items[0].id,answer:'unknown'}
  d=await write('sari',d.rev,'record',{component:c.id,subject,payload})
  const record=d.records.at(-1)
  assert.ok(record.sourceRow)
  assert.equal(d.events.at(-1).subject,subject)
  assert.deepEqual(record.payload,payload)
 }
 assert.equal((await state('mira')).records.length,3)
 const samples={
  '040-02':{window:'1',visited:'unknown'},'047-02':{window:'2',observed:'2021-01-01',printedSwatch:'5'},
  '127-02':{ageMonths:'4',completeness:'L'},
  'FRONT-01':{issued:'2026-01-01',facility:'Melati',province:'Sintetis',district:'Contoh'},
  '007-02':{monthIndex:'2',day:'2026-02-28',taken:'yes',gestation:'8',companion:'dimas',relation:'2'},
  '015-02':{session:'2026-11-30',row:'9'},'050-02':{block:'right',row:'30',session:'2026-01-02'},
  '018-01':{estimatedDate:'2027-02-01',q1:'unknown',contacts:'Dimas'},'018-02':{q4:'unknown',contacts:'DONOR-DEMO'},'026-02':{window:'4',visited:'yes'},
  '033-03':{decision:'yes',method:'IUD',counseling:'yes'},'091-01':{place:'2',tank:'1',closet:'yes'},
  '091-02':{facilities:['1','3'],soap:'yes',times:['2']},
  '091-03':{water:['1','10'],treatment:['3'],food:['1','2']}
 }
 for(const [page,ord] of [['062',10],['062',11],['063',12]]){
  const id='K24-'+page+'-03'
  const group=catalog.find(g=>g.id===id)
  const item=group.items.find(r=>r.ordinal===ord)
  d=await write('sari',d.rev,'record',{component:id,subject:'C-01',payload:{axis:0,item:item.id,answer:ord===10?'yes':'no'}})
  const row=d.records.at(-1).sourceRow
  assert.equal(row.ordinal,ord)
  if(ord===12)assert.equal(String(row.printedNumber),'13')
 }
 await write('sari',d.rev,'record',{component:'K24-042-01',subject:'C-01',payload:{axis:1,item:'temperature',answer:'yes'}},422)
 await write('sari',d.rev,'record',{component:'K24-052-01',subject:'C-01',payload:{axis:10,item:'breath',answer:'yes'}},422)
 const forms=catalog.filter(g=>g.form)
 assert.equal(forms.length,30)
 const supplement={subject:'P-02',component:'K24-007-02',payload:samples['007-02']}
 for(const change of [{day:'2026-02-29'},{day:'2026-12-15'},{monthIndex:'11'},{gestation:'25'},{verified:true},{companion:'mira'},{taken:null}]){
  await write('sari',d.rev,'record',{...supplement,payload:{...supplement.payload,...change}},422)
 }
 await write('sari',d.rev,'record',{...supplement,subject:'C-01'},403)
 await write('sari',d.rev,'record',{subject:'M-01',component:'K24-091-01',payload:{place:'1',tank:'2'}},422)
 await write('sari',d.rev,'record',{subject:'M-01',component:'K24-091-02',payload:{...samples['091-02'],times:['1','1']}},422)
 await write('sari',d.rev,'record',{subject:'P-02',component:'K24-011-01',payload:{axis:24,item:'movement',answer:'yes'}},422)
 for(const g of forms){
  const subject=g.form.subjects[0]
  const payload=g.gates.includes('PRIVATE')?Object.fromEntries(g.form.fields.map(f=>[f.key,f.kind==='date'?(f.key==='validTo'?'2027-01-01':({'001-01':'1997-01-01','001-02':'1996-01-01','001-03':'2020-12-01'})[g.id.slice(4)]):Object.keys(f.options)[0]])):samples[g.id.slice(4)]||{q1:'unknown'}
  for(const f of g.form.fields)if(/^q\d+$/.test(f.key))payload[f.key]??='unknown'
  if(g.id==='K24-018-02')payload.method='Implan'
  d=await write('sari',d.rev,'record',{component:g.id,subject,payload})
  const r=d.records.at(-1)
  assert.deepEqual(r.payload,payload)
  assert.ok(r.lines.length&&r.sourceRow&&r.origin==='self_report'&&r.visibility==='private')
  if(g.kind==='Supplement')assert.equal(r.sourceRow.calendarMonth,'2026-02')
 }
 assert.equal((await state('mira')).records.length,3)
 const race=await Promise.all([1,2].map(()=>write('sari',d.rev,'record',self,0)))
 assert.deepEqual(race.sort(),[200,409])
 await close(server);server=await start(passwords)
 await api('sari','state',{},401)
 const restored=await login('sari')
 assert.equal(restored.rev,d.rev+1)
 assert.deepEqual(restored.verifications,d.verifications)
 assert.deepEqual(restored.records.slice(0,-1),d.records)
 assert.equal((await read()).data.events.length,restored.rev)
 const {exercise,report,alternateCase}=require('./registers.test.cjs')
 await exercise({login,api,write,state,browser})
 // Cover every exposed item, never substitute a printed gap or infer a negative answer.
 d=await state('sari')
 d=await write('sari',d.rev,'permission',{key:'maternalReview',enabled:false})
 for(const c of catalog.filter(g=>g.entry)){
  const subject=c.kind==='Week'&&c.first>24?'P-01':c.entry.subject
  const seen=new Set(d.records.filter(r=>r.component===c.id).map(r=>r.payload.item))
  for(const {id:item} of c.entry.items)if(!seen.has(item)){
   const payload={axis:c.first||0,item,answer:'unknown'}
   d=await write('sari',d.rev,'record',{subject,component:c.id,payload})
   assert.deepEqual(d.records.at(-1).payload,payload)
  }
 }
 for(const component of ['061-03','092-03','110-03','112-01','112-02','113-01','114-01','114-02','115-03']){
  await write('sari',d.rev,'record',{component:'K24-'+component,subject:'C-01',payload:{signed:true}},403)
 }
 const alternate=await alternateCase()
 const final=await state('sari')
 await close(server);server=await start(passwords)
 const persisted=await login('sari')
 assert.deepEqual(persisted.entries,final.entries)
 assert.deepEqual(persisted.records,final.records)
 assert.deepEqual((await read('cases/alternate')).data.entries,alternate)
 const fieldEvidence=report(persisted,catalog,alternate)
 assert.equal(fieldEvidence.sampled+fieldEvidence.referenceCharts+fieldEvidence.authorityHolds,208)
 assert.equal(fieldEvidence.linkedCharts,27)
 assert.equal(fieldEvidence.authorityHolds,9)
 assert.equal(fieldEvidence.open.unreconciled,undefined)
 assert.ok(persisted.entries.filter(e=>e.rows.some(r=>r.component==='K24-116-03')).some(e=>
  e.subject==='C-01'&&e.proof&&e.rows.some(r=>r.source.infantStates&&!r.source.motherState)))
 for(const record of persisted.records.filter(r=>r.visibility==='private'&&r.sourceRow?.event)){
  assert.ok(persisted.entries.some(e=>e.id===record.sourceRow.event&&e.proof&&e.subject===record.subject))
 }
 assert.equal(fieldEvidence.observedFields+fieldEvidence.nestedFields+fieldEvidence.derivedFields+fieldEvidence.linkedFields+fieldEvidence.unprovenFields,1309)
 const journey=await require('./journey.test.cjs')({api,write,login,state,d:persisted})
 const summary={journey,fieldEvidence,synthetic:true,transport:'Firebase emulators on loopback',drafts:'deterministic fallback',providerCalls:0,
 httpAssertions:checks,uiEvidenceDenials:3,sourceGroups:catalog.length,sourcePages:pages.size,readerPages:readers.size,
 familyCapture:catalog.filter(g=>g.entry||g.form).map(g=>g.id),clinicalCapture:[...new Set(['K24-096-01','K24-096-02',...details.map(r=>r.component),...persisted.entries.flatMap(e=>e.rows.map(r=>r.component))])],
 receipts:2,taskWrites:4,reminderWrites:2,reports:1,independentChecks:1,rollback:true,restart:'service',concurrentWrites:race}
 require('node:fs').writeFileSync(require('node:path').resolve(__dirname,'../evidence/release/local/results.json'),JSON.stringify(summary,null,2)+'\n')
 console.log('PASS',checks,'HTTP checks · CAS race · restart · final revision',journey.rev)
 }finally{await close(server)}
}
run().catch(e=>{console.error(e.message,e.stack.split('\n').find(s=>s.includes('test.cjs:')));process.exitCode=1})
