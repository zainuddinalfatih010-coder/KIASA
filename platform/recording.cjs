'use strict'
const {randomUUID}=require('node:crypto')
const {partOf}=require('./household.cjs')
function valid(condition){
 if(!condition)throw Object.assign(Error('Invalid source row'),{code:422})
}
const isDate=value=>typeof value==='string'&&/^(19|20)\d\d-\d\d-\d\d$/.test(value)&&
 Number.isFinite(Date.parse(value))&&new Date(value).toISOString().slice(0,10)===value
// Only the owner may select a verified encounter. Matching a window never implies attendance.
function eventChoices(d){
 const choices=[]
 const neonatal=['K24-122-01','K24-122-02','K24-122-03','K24-122-04']
 for(const e of d.entries||[]){
  if(!e.proof||e.proof.digest!==e.digest||e.proof.id!==e.id||e.proof.subject!==e.subject||e.proof.by===e.by)continue
  for(const r of e.rows){
   let component,axis
   if(r.component==='K24-116-01'&&e.subject==='P-01'&&e.area==='postpartum'){
    component='K24-026-02';axis=r.source.slot.slice(2)
   }else if(neonatal.includes(r.component)&&partOf(d,e.subject)==='C-01'&&e.area==='newborn'){
    component='K24-040-02';axis=String(neonatal.indexOf(r.component)+1)
   }else if(r.component==='K24-127-03'&&partOf(d,e.subject)==='C-01'&&e.area==='development'){
    component='K24-127-02';axis=String(r.source.ageMonths)
   }else continue
   choices.push({component,subject:e.subject,axis,id:e.id,label:e.actual.slice(0,10)+' · '+e.actual.slice(11,16)+' WIB · '+e.site+' · '+(r.source.instrument||r.source.slot||r.title)})
  }
 }
 return choices
}
function familyRow(c,subject,p,d){
 const fields=c.form.fields
 valid(p&&typeof p==='object'&&!Array.isArray(p)&&Object.keys(p).length>0)
 valid(Object.keys(p).every(k=>fields.some(f=>f.key===k)))
 const items=[],lines=[]
 for(const f of fields){
  const v=p[f.key]
  if(f.when&&p[f.when[0]]!==f.when[1]){valid(v===undefined);continue}
  if(v===undefined&&f.optional)continue
  let text=v
  if(f.kind==='event'){
   valid(c.kind==='Development'||p.visited==='yes')
   const match=eventChoices(d).find(e=>e.component===c.id&&e.subject===subject&&e.axis===p[f.axis]&&e.id===v)
   valid(match);text=match.label
  }
  else if(f.kind==='date')valid(isDate(v)&&(['estimatedDate','validTo'].includes(f.key)||v<=d.asOf))
  else if(f.kind==='text')valid(typeof v==='string'&&/^[\p{L} .'-]{1,64}$/u.test(v)&&v.trim().length>0)
  else{
   const values=f.kind==='many'?v:[v]
   valid(Array.isArray(values)&&values.length>0&&new Set(values).size===values.length&&
     values.every(x=>typeof x==='string'&&Object.hasOwn(f.options,x)))
   text=values.map(x=>f.options[x]).join(', ')
  }
  items.push({key:f.key,answer:v})
  lines.push({label:f.label,value:text})
 }
 const episode=d.subjects.find(x=>x.id===subject)
 let sourceRow
 switch(c.kind){
  case 'Identity':{
   const i=Number(c.id.slice(-1))-1
   sourceRow={person:['M-01','Dimas',subject][i],relationship:['mother','family','child'][i],...p}
   if(p.order)sourceRow.order=Number(p.order)
   break
  }
  case 'Registry':sourceRow={...p};break
  case 'Contacts':sourceRow={...p,slot:Number(p.slot)};break
  case 'BirthPlan':
   sourceRow={mother:'M-01',...p}
   for(const k of ['facilities','transport','attendants','donors'])if(p[k])sourceRow[k]=[p[k]]
   break
  case 'Class':
   sourceRow={session:p.session,group:c.id,block:p.block||'single',row:+p.row};break
  case 'Supplement':
   sourceRow={...p,monthIndex:+p.monthIndex,calendarMonth:p.day.slice(0,7)}
   if(p.gestation){
    const known=episode.state==='open'?d.week:episode.weeks
    valid(known!=null&&+p.gestation<=known)
    sourceRow.gestation={weeks:+p.gestation}
   }
   break
  case 'Stool':sourceRow={...p};break
  case 'Development':sourceRow={ageMonths:+p.ageMonths,completeness:p.completeness,reporter:'family',instrument:'K24-127-02'};break
  case 'Issue':sourceRow={holder:subject,...p};break
  case 'Choice':sourceRow={...p};break
  case 'Household':
   sourceRow={category:c.id,responses:items.map(({key,answer})=>({
    item:key,mode:Array.isArray(answer)?'multiple':'single',answers:[].concat(answer)
   }))};break
  case 'Prep':case 'Checklist':
   sourceRow={items:items.filter(i=>!['window','estimatedDate','contacts','event'].includes(i.key))}
   if(p.window)sourceRow.window=p.window
   if(p.estimatedDate)sourceRow.estimatedDate=p.estimatedDate
   if(c.kind==='Prep')sourceRow.contacts=p.contacts?[p.contacts]:[]
   break
  default:valid(false)
 }
 if(p.event)sourceRow.event=p.event
 return {sourceRow,lines,label:c.form.title}
}

// Only the current synthetic encounter. No interpretation, conversion or copied sign-off.
const ancFields=[
 ['weight','Berat badan','kg'],['height','Tinggi badan','cm'],['arm','Lingkar lengan atas','cm'],['fundus','Tinggi rahim','cm'],
 ['fetus','Nomor janin pada pemeriksaan','index'],['heartRate','Denyut jantung janin','kali/menit'],['presentation','Presentasi janin','text'],
 ['hb','Hemoglobin','g/dL'],['protein','Protein urin · hasil tertulis','text'],
 ...['Timbang dan ukur tinggi','Tekanan darah','LiLA','Tinggi fundus','Presentasi dan denyut jantung','TTD / MMS','Skrining tetanus','Skrining kesehatan jiwa','Penanganan kasus','Konseling'].map((title,i)=>['service'+(i+1),title,'status'])
].map(([key,title,unit])=>({key,title,unit}))
// Optional source details belong to a specific result or service, never the whole visit.
for(const f of [...ancFields]){
 const lab=['hb','protein'].includes(f.key)
 if(!lab&&f.unit!=='status')continue
 const specs=lab?[['specimen','Waktu spesimen','instant'],['batch','Nomor batch','text'],['followUp','Tindak lanjut tertulis','text']]:
  [['administered','Waktu pelaksanaan','instant'],['detail','Keterangan','text']]
 for(const [name,label,unit] of specs)ancFields.push({key:f.key+'_'+name,parent:f.key,name,title:f.title+' · '+label,unit})
}
const states={done:'Dilakukan',notDone:'Tidak dilakukan',unknown:'Tidak diketahui'}
function observations(input,visit,source){
 valid(input&&typeof input==='object'&&!Array.isArray(input)&&Object.keys(input).length)
 const fields=Object.keys(input).map(k=>ancFields.find(f=>f.key===k))
 for(const f of fields){
  valid(f)
  const v=input[f.key]
  if(f.parent)valid(Object.hasOwn(input,f.parent))
  if(f.unit==='instant'){
   valid(typeof v==='string'&&/^\d{4}-\d\d-\d\dT(?:[01]\d|2[0-3]):[0-5]\d$/.test(v)&&isDate(v.slice(0,10))&&v<=visit.payload.actual.slice(0,16))
   if(f.name==='administered')valid(input[f.parent]==='done')
  }
  else if(f.unit==='text')valid(typeof v==='string'&&v.trim()===v&&v.length>0&&v.length<=80&&!/[\p{Cc}<>]/u.test(v))
  else if(f.unit==='status')valid(typeof v==='string'&&Object.hasOwn(states,v))
  else valid(Number.isFinite(v)&&v>0&&v<=Number.MAX_SAFE_INTEGER&&(f.unit!=='index'||Number.isSafeInteger(v)))
 }
 const rows=[],encounter=visit.payload.event
 function append(n,keys,body){
  const component='K24-097-0'+n,c=source.get(component)
  for(const f of fields.filter(f=>f.parent&&keys.includes(f.parent))){
   body[f.name]=input[f.key]+(f.unit==='instant'?':00+07:00':'')
   keys.push(f.key)
  }
  const lines=keys.map(key=>{
   const {title,unit}=ancFields.find(f=>f.key===key),v=input[key]
   return {label:title,value:unit==='status'?states[v]:String(v)+(unit==='instant'?' WIB':['index','text'].includes(unit)?'':' '+unit)}
  })
  rows.push({...visit,id:randomUUID(),component,contract:c.kind,visibility:'anc',label:c.title,
    payload:{encounter,...body},lines})
 }
 const metrics=ancFields.slice(0,4).filter(f=>Object.hasOwn(input,f.key))
 if(metrics.length)append(2,metrics.map(f=>f.key),{measuredAt:visit.payload.actual,
   ...Object.fromEntries(metrics.map(f=>[f.key,{value:input[f.key],unit:f.unit}]))})
 const {fetus,heartRate,presentation,hb,protein}=input
 valid(!!fetus===!!(heartRate||presentation))
 if(fetus)append(3,['fetus','heartRate','presentation'].filter(k=>input[k]),{
   fetus:encounter+'-F'+fetus,...(heartRate?{heartRate:{value:heartRate,unit:'kali/menit'}}:{}),...(presentation?{presentation}:{})})
 if(hb)append(5,['hb'],{test:'hb',result:{numeric:hb},unit:'g/dL'})
 if(protein)append(5,['protein'],{test:'protein',result:{literal:protein}})
 for(const f of fields.filter(f=>f.unit==='status'))append(1,[f.key],{service:f.key,status:input[f.key]})
 return rows
}
module.exports={eventChoices,familyRow,ancFields,states,observations}

