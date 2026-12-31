'use strict'
const assert=require('node:assert/strict')
const fs=require('node:fs'),path=require('node:path')
const {forms,areas,register,review,projection,readings}=require('./registers.cjs')
const {createHash}=require('node:crypto')
const sha=x=>createHash('sha256').update(JSON.stringify(x)).digest('hex')
const output=path.resolve(__dirname,'../evidence/m6-live')
const time=date=>date+'T09:30:00+07:00'
// Synthetic input data only. The entries exercise storage, never clinical recommendations.
function sample(form){
 const values={}
 for(const f of form.fields){
  const k=f.key
  if(f.type==='text')values[k]='Simulasi'
  if(f.type==='one')values[k]=(f.allowed?.[values[f.depend]]||f.options)[0]
  if(f.type==='many')values[k]=[f.options[0]]
  if(f.type==='instant')values[k]='2020-01-01T08:00'
  if(f.type==='date')values[k]=k==='hpht'?'2026-06-26':'2026-12-30'
  if(f.type==='integer')values[k]=Math.max(f.min,1)
  if(f.type==='quantity')values[k]=1
 }
 if(values.deferred)values.deferred=[form.fields.find(f=>f.key==='deferred').options[1]]
 if(form.contract==='ChildVisit'){
  const n=Number(form.component.slice(-1))
  values.ageMonths=n===1?0:(n-2)*12+1
  if(n<4)delete values.height
  else delete values.length
 }
 const overrides={
 '108-03':{weight:52},
 '107-03':{item:'DJJ',result:'140',age:10},
 '096-02':{systolic:116,diastolic:74,weight:56,height:158},
 '115-02':{estimated:'2020-12-01'},
 '001-06':{ageAtVisit:29,gravida:2,liveChildren:1,losses:0},
 '098-02':{height:158,weight:52.4,arm:25,bmi:21},
 '098-08':{year:2020,birthWeight:3100},'096-03':{heartRate:140},
 '099-02':{age:10},'104-02':{heartRate:140},'104-04':{age:33},
 '111-01':{age:39},'111-02':{weight:3100,length:48,head:34},
 '117-02':{systolic:116,diastolic:74,resp:18,pulse:76,temperature:36.7,fundus:12},
 '122-01':{weight:3100,length:48,head:34},'122-02':{weight:3090,length:48,head:34},
 '125-01':{dose:'Polio suntik (IPV) · 1',sourceSlot:'4',batch:'DEMO-IPV'},
 '127-01':{measure:6.1},'127-03':{clinicianCode:'Ds'},'127-04':{ageMonths:'6'},
 '128-01':{measure:12},'128-02':{measure:13},'130-03':{measure:4.3},
 '131-02':{weight:5.1,ageMonth:2},'132-02':{weight:11.4},
 '143-02':{weight:5.1,ageMonth:2},'144-02':{weight:11.4}
 }
 return {component:form.component,values:{...values,...overrides[form.component.slice(4)]}}
}
const request=(area,rows,date)=>({area,subject:areas[area][0],actual:time(date),rows})
function batches(){
 const dates={labs:'2026-09-01',priorLabs:'2020-10-22',infantLabs:'2020-12-01',observations:'2026-09-01',priorPrenatal:'2020-10-22',screening:'2026-09-01',priorScreening:'2020-10-22',history:'2026-09-01',prenatal:'2026-10-01',birth:'2020-12-01',postpartum:'2020-12-02',newborn:'2020-12-01',vaccines:'2021-04-01',childCare:'2021-06-01',development:'2021-06-01',growth:'2021-01-01'}
 const result=[]
 for(const area of Object.keys(areas)){
  const all=Object.values(forms).filter(f=>f.area===area)
  // Different printed blocks may describe different dates. Keep their evidence independent.
  for(const f of all){
   const key=f.component.slice(4)
   const date=({'116-03.child':'2021-01-10','118-02':'2026-10-10','122-02':'2020-12-02','122-03':'2020-12-05','122-04':'2020-12-12',
    '128-02':'2021-06-01','131-02':'2021-02-01','132-02':'2022-12-01','143-02':'2021-02-02','144-02':'2022-12-02'})[key]||dates[area]
   const payload=sample(f)
   if(key==='108-03')delete payload.values.age
   if(key==='104-04'){payload.values.hpht='2020-03-01';payload.values.hpl='2020-12-01'}
   if(key==='127-03')payload.values.ageMonths='6'
   if(key==='106-01')payload.values.returnDate='2020-11-12'
   const scheduled={'121-02':'2021-02-01','121-03':'2022-01-01','121-04':'2023-01-01','121-05':'2024-01-01','121-06':'2025-01-01','121-07':'2026-01-01',
    '126-01':'2021-01-01','126-02':'2021-01-01','123-04':'2022-01-01','127-01':'2021-03-01','123-01':'2020-12-04','123-02':'2020-12-04'}
   if(key==='104-02'||key==='122-08')continue
   const rows=[payload]
   if(key==='104-03')rows.push(sample(forms['K24-104-02']))
   if(/^122-0[1-4]$/.test(key)){
    const referral=sample(forms['K24-122-08'])
    referral.values.window=['0–6 jam','KN1','KN2','KN3'][Number(key.at(-1))-1]
    rows.push(referral)
   }
   if(['122-02','122-03','122-04'].includes(key)){
    const screen=sample(forms['K24-122-06'])
    screen.values.printedColumn='KN'+(Number(key.at(-1))-1)
    screen.values.observed=date+'T08:00'
    rows.push(screen)
   }
   result.push(request(area,rows,scheduled[key]||date))
  }
 }
 return result
}
function local(){
 const d={week:24,site:'Melati',epoch:3,assignment:1,consent:true,asOf:'2026-12-14',permissions:{},members:{ratih:{profession:'doctor',role:'clinician',active:true,assignment:1,site:'Melati',epoch:3,uid:'test',registers:{}}},subjects:[{id:'M-01',kind:'mother'},{id:'P-01',parent:'M-01',birth:'B-01',state:'birthReported'},{id:'P-02',parent:'M-01',state:'open'},{id:'C-01',parent:'P-01',birth:'B-01'}]}
 d.members.mira={...d.members.ratih,uid:'second'}
 const list=batches()
 for(const data of list){
  if(['K24-143-02','K24-144-02'].includes(data.rows[0].component)){
   d.entries=d.entries.filter(e=>e.rows[0].contract!=='Kms'||Number(e.rows[0].page)>140)
   d.entries=d.entries.filter(e=>e.rows[0].contract!=='Birth'&&e.rows[0].component!=='K24-130-03')
  }
  d.permissions[data.area]=true
  d.members.ratih.registers[data.area]=data.subject
  try{
   const e=register(d,'ratih',data,{},sha)
   if(e.area==='observations')review(d,'mira',{id:e.id,digest:e.digest},{},sha)
  }catch(e){console.log(data.rows[0].component);throw e}
 }
 // A restricted row must remain unverifiable even if imported into a synthetic snapshot.
 const forged=structuredClone(d.entries.find(e=>e.area==='birth'))
 forged.rows[0].component='K24-115-03'
 delete forged.digest
 forged.digest=sha(forged)
 const snapshot={...d,entries:[forged]}
 assert.throws(()=>review(snapshot,'mira',{id:forged.id,digest:forged.digest},{},sha),{code:403})
 assert.ok(!forged.proof)
 delete d.members.ratih.profession
 assert.throws(()=>register(d,'ratih',list.find(x=>x.rows[0].component==='K24-100-02'),{},sha),{code:403})
 for(const k of Object.keys(areas)){
  delete d.members.ratih.registers[k]
  const v={events:[]};projection(d,'ratih',v)
  assert.ok(!v.entries.some(e=>e.area===k))
 }
 assert.equal(d.entries.length,list.length-4)
 console.log('Validated',list.length,'register variants and assignment isolation')
}
async function exercise({login,api,write,state,browser}){
 let d=await state('sari')
 const list=batches()
 await login('ratih')
 await write('ratih',d.rev,'register',list[0],403)
 await write('ratih',d.rev,'permission',{key:'growth',enabled:true},403)
 for(const key of Object.keys(areas))d=await write('sari',d.rev,'permission',{key,enabled:true})
 await api('ratih','state',{},403)
 await login('ratih');await login('mira')
 const blocked=require('../.local/integrated/catalog.json').filter(g=>g.hold)
 assert.equal(blocked.length,9)
 for(const g of blocked){
  assert.ok(!forms[g.id]&&!g.form&&!g.entry)
  const area=g.page==='110'?'prenatal':g.page==='61'||g.page==='92'?'childCare':'birth'
  await write('ratih',d.rev,'register',request(area,[{component:g.id,values:{signed:true}}],'2020-12-01'),403)
  await write('mira',d.rev,'review',{id:g.id,digest:'unsigned'},403)
 }
 assert.equal((await state('sari')).rev,d.rev)
 const cells=(await state('ratih')).reviewCells
 assert.equal(cells.length,16)
 assert.ok(!cells.some(c=>c.page==='61'))
 const testCell={id:cells[0].id,digest:cells[0].digest}
 await write('mira',d.rev,'endorse',testCell,403)
 await write('ratih',d.rev,'endorse',{...testCell,digest:'altered'},409)
 await write('ratih',d.rev,'endorse',{...testCell,signer:'sari'},422)
 const vaccine=list.find(x=>x.area==='vaccines')
 await write('sari',d.rev,'register',vaccine,403)
 await write('mira',d.rev,'register',vaccine,403)
 await write('ratih',d.rev,'register',{...vaccine,subject:'P-02'},403)
 await write('ratih',d.rev,'register',{...vaccine,area:'growth'},403)
 for(const [id,patch] of [['100-01',{present:'Tidak'}],['130-03',{table:'X'}],['116-03',{infantState:['Sehat']}],['116-03.child',{motherState:'Sehat'}],['128-01',{measure:undefined,recordedCategory:undefined}],['122-01',{deferred:['IMD']}],['121-07',{provided:['Vitamin A']}],['121-03',{height:60}],['122-06',{observed:'2030-04-01T12:00'}],['125-01',{sourceSlot:'0'}],['125-01',{signed:true}],['117-02',{diastolic:null}],['128-02',{ageMonths:'15'}],['127-03',{clinicianCode:'R'}],['127-04',{ageMonths:'3'}],['096-04',{slot:'4',service:'USG'}],['126-01',{teeth:1,cavities:3}],['130-03',{measure:{value:1,unit:'lb'}}]]){
  const attempt=structuredClone(list.find(b=>b.rows[0].component==='K24-'+id))
  Object.assign(attempt.rows[0].values,patch)
  await write('ratih',d.rev,'register',attempt,422)
 }
 const badPair=structuredClone(list.find(b=>b.rows[0].component==='K24-122-02'))
 badPair.rows.find(r=>r.component==='K24-122-08').values.window='KN2'
 await write('ratih',d.rev,'register',badPair,422)
 const multi=structuredClone(list[0])
 multi.rows.push({component:'K24-098-03',values:{unknown:true}})
 await write('ratih',d.rev,'register',multi,422)
 assert.equal((await state('sari')).entries.length,0)
 // A fixture can exercise mutually exclusive chart columns in isolation only.
 for(const req of list.filter(x=>!['K24-143-02','K24-144-02'].includes(x.rows[0].component))){
   d=await write('ratih',d.rev,'register',req)
   const e=d.entries.at(-1)
   assert.equal(e.rows[0].lines.length,Object.keys(req.rows[0].values).length+(e.rows[0].source.points?.length||0))
   const proof={id:e.id,digest:e.digest}
   if(d.entries.length===1){
    await write('ratih',d.rev,'review',proof,403)
    await write('mira',d.rev,'review',{...proof,digest:'wrong'},409)
   }
   d=await write('mira',d.rev,'review',proof)
   assert.equal(d.entries.at(-1).proof.digest,e.digest)
   if(d.entries.length===1)await write('mira',d.rev,'review',proof,409)
 }
 await write('ratih',d.rev,'register',vaccine,409)
 await write('ratih',d.rev,'register',list.find(x=>x.rows[0].component==='K24-143-02'),409)
 for(const [month,value] of [[4,6.4],[6,7.2]]){
  const observation=request('growth',[{component:'K24-130-03',values:{ageMonths:month,metric:'Berat badan',measure:value}}],'2021-0'+month+'-01')
  d=await write('ratih',d.rev,'register',observation)
  const {id,digest}=d.entries.at(-1)
  d=await write('mira',d.rev,'review',{id,digest})
 }
 const visits=await state('sari')
 assert.equal((await state('ratih')).eventChoices,undefined)
 for(const component of ['K24-026-02','K24-040-02','K24-127-02']){
  const choice=visits.eventChoices.find(e=>e.component===component)
  const payload=component==='K24-127-02'?{ageMonths:choice.axis,completeness:'TL'}:{visited:'yes',window:choice.axis}
  const req={subject:choice.subject,component}
  for(const event of ['forged',visits.eventChoices.find(e=>e.component!==component).id]){
   await write('sari',d.rev,'record',{...req,payload:{...payload,event}},422)
  }
  if(payload.window)await write('sari',d.rev,'record',{...req,payload:{...payload,visited:'no',event:choice.id}},422)
  d=await write('sari',d.rev,'record',{...req,payload:{...payload,event:choice.id}})
  assert.equal(d.records.at(-1).sourceRow.event,choice.id)
 }
 const pair=request('postpartum',[sample(forms['K24-116-01']),sample(forms['K24-116-02'])],'2020-12-05')
 for(const r of pair.rows)r.values.slot='KF2'
 d=await write('ratih',d.rev,'register',pair)
 const joint=d.entries.at(-1)
 assert.equal(joint.rows.length,2)
 d=await write('mira',d.rev,'review',{id:joint.id,digest:joint.digest})
 assert.equal((await api('mira','state',{rev:d.rev})).unchanged,true)
 const uiCell=cells.find(c=>c.page==='42')
 for(const c of cells.filter(c=>c!==uiCell)){
  d=await write('ratih',d.rev,'endorse',{id:c.id,digest:c.digest})
  const {id,digest}=d.entries.at(-1)
  d=await write('mira',d.rev,'review',{id,digest})
 }
 await write('ratih',d.rev,'endorse',testCell,403)
 assert.deepEqual((await state('ratih')).reviewCells.map(c=>c.id),[uiCell.id])
 for(const values of [{item:'Nadi',result:'78',age:14},{phase:'Saat hamil',weight:53,age:14}]){
  const component=values.item?'K24-107-03':'K24-108-03'
  d=await write('ratih',d.rev,'register',request('observations',[{component,values}],'2026-10-01'))
  const {id,digest}=d.entries.at(-1)
  assert.equal(d.chartReadings,undefined)
  assert.ok(!(await state('sari')).chartReadings.some(p=>p.observation.startsWith(id)))
  d=await write('mira',d.rev,'review',{id,digest})
  assert.equal(d.chartReadings,undefined)
  d=await state('sari')
  assert.ok(d.chartReadings.some(p=>p.observation.startsWith(id)))
 }
 assert.ok(!d.chartReadings.some(p=>p.chart==='K24-145-01'))
 await browser(true)
 d=await state('sari')
 assert.ok(d.entries.some(e=>e.proof&&e.rows.some(r=>r.source.document===uiCell.id)))
 assert.ok(d.entries.some(e=>e.proof&&e.rows.some(r=>r.source.batch==='DEMO-ORAL')))
 d=await write('sari',d.rev,'permission',{key:'newborn',enabled:false})
 d=await write('sari',d.rev,'permission',{key:'childReview',enabled:false})
 d=await write('sari',d.rev,'permission',{key:'vaccines',enabled:false})
 await api('ratih','state',{rev:d.rev},403)
 const limited=await login('ratih')
 assert.ok(!limited.entries.some(r=>r.area==='childReview'||r.area==='newborn'))
 const summary=limited.entries.flatMap(e=>e.rows).filter(r=>r.component==='K24-116-03')
 assert.equal(summary.length,1)
 assert.ok(summary[0].source.motherState&&!summary[0].source.infantStates)
 assert.ok(!JSON.stringify(limited).includes('DEMO-ORAL'))
 assert.equal(limited.events.some(e=>e.area==='vaccines'),false)
 assert.ok(limited.entries.some(e=>e.area==='growth'))
 await write('ratih',d.rev,'register',vaccine,403)
}
// Isolated alternate fixture. No changes to the primary child, accounts, or application routes.
async function alternateCase(){
 const {read,save}=require('./store.cjs')
 const {data:primary}=await read()
 const key='cases/alternate'
 const d={...primary,entries:[],records:[],events:[],rev:0,permissions:{growth:true,newborn:true,childCare:true}}
 for(const k of Object.keys(d))if(!['id','site','order','asOf','epoch','assignment','grant','rev','subjects','members','permissions','records','events','entries','consent'].includes(k))delete d[k]
 d.subjects.find(s=>s.id==='C-01').name='Anak simulasi B'
 await save({data:d},'fixture','bootstrap',{}, {},key)
 const entries=batches().filter(b=>/^(K24-111-02|K24-14[34]-02|K24-121-0[1-7])$/.test(b.rows[0].component))
 entries[0].rows[0].values.sexAsRecorded='Perempuan'
 for(const input of entries){
  const snapshot=await read(key),extra={}
  const e=register(snapshot.data,'ratih',input,extra,sha)
  const audit={area:e.area,subject:e.subject,entry:e.id}
  await save(snapshot,'ratih','register',extra,audit,key)
  const next=await read(key),checks={}
  review(next.data,'mira',{id:e.id,digest:e.digest},checks,sha)
  await save(next,'mira','review',checks,audit,key)
 }
 const persisted=(await read(key)).data
 assert.equal(persisted.entries.length,10)
 assert.ok(persisted.entries.every(e=>e.proof&&e.proof.digest===e.digest))
 assert.ok(!readings(persisted.entries).some(p=>p.chart==='K24-133-01'))
 return persisted.entries
}
const {disposition}=require('./field-scope.cjs')
function report(d,catalog,alternate=[]){
 const allPoints=[...d.chartReadings,...readings(alternate)]
 const data=catalog.filter(g=>g.actor!=='source').map(g=>{
  const fixture=['K24-143-02','K24-144-02'].includes(g.id)?'alternate':'primary'
  const entries=(fixture==='alternate'?alternate:d.entries).filter(e=>e.rows.some(r=>r.component===g.id))
  const registerRows=entries.flatMap(e=>e.rows.filter(r=>r.component===g.id))
  const rows=registerRows.map(r=>r.source)
  const records=d.records.filter(r=>r.component===g.id)
  const sources=rows.concat(records.map(r=>r.sourceRow??r.payload))
  const keys=[...new Set(sources.flatMap(r=>Object.keys(r).filter(k=>r[k]!=null&&(!Array.isArray(r[k])||r[k].length))))]
  const fields=g.fields.split(' ').filter(Boolean).map(f=>f.split(':')[0])
  const persisted=fields.filter(f=>keys.includes(f))
  const plot=g.kind==='Plot'
  const points=plot?allPoints.filter(p=>p.chart===g.id):[]
  const held=!!g.hold
  const derived=plot?fields.filter(k=>points.some(p=>p[k]!=null)):[]
  const linkedReview=d.entries.filter(e=>e.origin==='cell_review'&&e.proof&&records.some(r=>r.id===e.rows[0].source.document))
  const nested=fields.filter(k=>sources.some(s=>s.responses?.some(v=>v[k]!=null)))
  const pairedPressure=g.id==='K24-097-02'&&records.some(r=>d.verifications.some(proof=>
   proof.observations?.includes(r.id)&&proof.subject===r.subject&&d.records.some(v=>
    v.id===proof.vitals&&v.subject===r.subject&&v.payload.encounter===r.payload.encounter&&
    v.payload.pressure?.unit==='mmHg'&&v.payload.pressure.systolic&&v.payload.pressure.diastolic)))
  const linked=fields.filter(k=>(pairedPressure&&k==='pressure')||(linkedReview.length&&['review','reviewed'].includes(k))||
   (k==='interpretation'&&points.some(p=>d.entries.some(e=>e.proof&&e.rows.some(r=>r.contract==='Interpret'&&r.source.chart===g.id&&r.source.points.includes(p.observation))))))
  const missing=fields.filter(k=>!persisted.includes(k)&&!derived.includes(k)&&!nested.includes(k)&&!linked.includes(k))
  const gapReasons=Object.fromEntries(missing.map(k=>[k,disposition(g,k)]))
  for(const [k,why] of Object.entries(gapReasons)){
   assert.notEqual(why,'unreconciled',g.id+'.'+k)
   if(why.startsWith('other_section:')){
    const sibling=catalog.find(c=>c.id===why.split(':')[1])
    assert.ok(sibling?.fields.split(' ').some(f=>f.startsWith(k+':')),why+' '+k)
   }
  }
  return {component:g.id,fixture:plot?'reference':fixture,contract:g.kind,nested,linked,gapReasons,independentlyReviewedCells:linkedReview.length,area:forms[g.id]?.area??g.subject,actor:g.actor,flags:g.gates,
   authority:g.hold?.capability??null,state:plot?'reference':held?'authority_hold':sources.length?'sample':'source_only',derived,linkedObservations:points.length,clinicalReview:'pending',persisted,unproven:missing,
   inputKeys:[...new Set([...registerRows.flatMap(r=>r.inputKeys??[]),...records.flatMap(r=>Object.keys(r.payload))])],items:[...new Set(records.map(r=>r.payload.item).filter(Boolean))],
   samples:sources.length,verified:entries.filter(e=>e.proof).length}
 })
 // Field names exercised via HTTP and recovered after restart, separate from semantic completeness.
 const inputs={}
 for(const [family,specs] of Object.entries({
  clinical:Object.values(forms).map(f=>[f.component.split('.')[0],f.fields.map(x=>x.key)]),
  private:catalog.filter(g=>g.form).map(g=>[g.id,g.form.fields.map(x=>x.key)]),
  monitoring:catalog.filter(g=>g.entry).map(g=>[g.id,g.entry.items.map(x=>x.id)])
 })){
  let exposed=0,recovered=0
  for(const [id,keys] of specs){
   const row=data.find(r=>r.component===id)
   const actual=family==='monitoring'?row.items:row.inputKeys
   exposed+=keys.length
   const missing=keys.filter(k=>!actual.includes(k))
   row.untestedInputs=[...(row.untestedInputs||[]),...missing]
   recovered+=keys.length-missing.length
  }
  inputs[family]={exposed,recovered}
  assert.equal(recovered,exposed,family+' inputs')
 }
 const open={}
 for(const r of data)for(const reason of Object.values(r.gapReasons)){
  const type=reason.split(':')[0]
  open[type]=(open[type]||0)+1
 }
 const summary={inputs,open,groups:data.length,sampled:data.filter(x=>x.samples).length,verifiedEncounters:d.entries.filter(e=>e.proof).length,
  linkedFields:data.reduce((n,x)=>n+x.linked.length,0),
  nestedFields:data.reduce((n,x)=>n+x.nested.length,0),
  alternateReviewed:alternate.filter(e=>e.proof).length,
  referenceCharts:data.filter(x=>x.state==='reference').length,
  linkedCharts:data.filter(x=>x.linkedObservations>0).length,
  derivedFields:data.reduce((n,x)=>n+x.derived.length,0),
  authorityHolds:data.filter(x=>x.state==='authority_hold').length,
  observedFields:data.reduce((n,x)=>n+x.persisted.length,0),unprovenFields:data.reduce((n,x)=>n+x.unproven.length,0)}
 fs.mkdirSync(output,{recursive:true})
 fs.writeFileSync(path.join(output,'field-evidence.json'),JSON.stringify({summary,data},null,2)+'\n')
 fs.writeFileSync(path.join(output,'recording.csv'),'component_id,page,contract,actor,evidence,clinical_review,gates,observed_keys,unproven_keys,derived_keys,nested_keys,linked_keys,linked_observations,fixture\n'+data.map(r=>[r.component,catalog.find(c=>c.id===r.component).page,r.contract,r.actor,r.state,r.clinicalReview,r.flags,r.persisted.join(' '),r.unproven.join(' '),r.derived.join(' '),r.nested.join(' '),r.linked.join(' '),r.linkedObservations,r.fixture].join(',')).join('\n')+'\n')
 return summary
}
if(require.main===module)local()
module.exports={exercise,report,alternateCase}

