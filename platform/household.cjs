'use strict'
// What the mother herself says about her pregnancy and children: a date or an age, and a name.
// Nothing here is a measurement or a diagnosis. The 28 days and the 40 weeks only catch a wrong entry:
// they are not a medical rule and no health worker has reviewed them.
// Kept free of the store, so the form rules can be tested without a database.
function need(ok,code=403){if(!ok)throw Object.assign(Error('Refused'),{code})}
const DAY=86400000,TERM=280,LATE=28,MOST=6
const isDate=v=>typeof v==='string'&&/^20\d\d-\d\d-\d\d$/.test(v)&&Number.isFinite(Date.parse(v))&&new Date(v).toISOString().slice(0,10)===v
const between=(a,b)=>Math.round((Date.parse(b)-Date.parse(a))/DAY)
const exact=(o,keys)=>o&&typeof o==='object'&&!Array.isArray(o)&&Object.keys(o).sort().join()===keys.split(' ').sort().join()
/** The part a subject plays. Forms and permissions name parts, a family can hold several children. */
function part(s){
 return s?.kind==='mother'?'M-01':s?.kind==='child'?'C-01':s?.kind==='pregnancy'?(s.state==='open'?'P-02':'P-01'):null
}
const partOf=(d,id)=>part(d.subjects.find(s=>s.id===id))
/** Subjects one part covers, only where the family link itself is sound. */
function members(d,key){
 return d.subjects.filter(s=>part(s)===key&&(
  s.kind==='mother'||(s.origin==='self_report'?s.by==='sari'&&s.parent==='M-01'&&(s.kind!=='child'||s.birth==='B-'+s.id):
  s.kind==='child'?s.parent==='P-01'&&s.birth==='B-01'&&d.subjects.some(p=>p.id==='P-01'&&p.birth===s.birth):
  s.state==='open'?s.parent==='M-01':s.birth==='B-01'&&s.parent==='M-01')))
}
/** Days pregnant on the case's own day. Null while she does not know. */
function dating(p,today){
 need(p&&typeof p==='object'&&!Array.isArray(p),422)
 if(p.basis==='unknown'){need(exact(p,'basis'),422);return {basis:'unknown',datedAt:null,datedDays:null}}
 if(p.basis==='due'){
  need(exact(p,'basis due')&&isDate(p.due),422)
  const days=TERM-between(today,p.due)
  need(days>=0&&days<=TERM+LATE,422)
  return {basis:'due',due:p.due,datedAt:today,datedDays:days}
 }
 need(p.basis==='age'&&exact(p,'basis weeks days on')&&isDate(p.on),422)
 need(Number.isInteger(p.weeks)&&p.weeks>=0&&p.weeks<=40&&Number.isInteger(p.days)&&p.days>=0&&p.days<=6,422)
 const since=between(p.on,today),days=p.weeks*7+p.days
 need(since>=0&&since<=LATE&&days+since<=TERM,422)
 return {basis:'age',on:p.on,datedAt:p.on,datedDays:days}
}
const used=(d,id)=>d.records.some(r=>r.subject===id)||(d.entries||[]).some(e=>e.subject===id)
/** Replaces everything she entered herself, in one step. Only in a document without facility subjects. */
function household(d,data){
 need(exact(data,'pregnancy children')&&Array.isArray(data.children)&&data.children.length<=MOST,422)
 const mother=d.subjects.filter(s=>s.kind==='mother'),own=d.subjects.filter(s=>s.kind!=='mother')
 need(mother.length===1&&own.every(s=>s.origin==='self_report'))
 const next=[],mark={by:'sari',origin:'self_report'}
 if(data.pregnancy!==null){
  next.push({id:'P-02',kind:'pregnancy',parent:'M-01',state:'open',...mark,...dating(data.pregnancy,d.asOf)})
 }
 const ids=new Set(own.map(s=>s.id)),taken=new Set(),last=new Date(d.asOf).getUTCFullYear()
 for(const c of data.children){
  need(exact(c,c?.id===undefined?'name born':'id name born'),422)
  need(typeof c.name==='string'&&c.name===c.name.trim()&&/^\p{L}[\p{L}\p{M} .'-]{0,19}$/u.test(c.name),422)
  need(isDate(c.born)&&c.born<=d.asOf&&Number(c.born.slice(0,4))>last-18,422)
  let id=c.id
  if(id===undefined){
   let n=1
   while(ids.has(id='C-'+String(n).padStart(2,'0'))||used(d,id))n++
   ids.add(id)
  }else need(own.some(s=>s.id===id&&s.kind==='child'),403)
  need(!taken.has(id),422);taken.add(id)
  // Once a facility has written about this child, a new birth date would change what those records mean.
  const old=own.find(s=>s.id===id)
  need(!old||old.born===c.born||!(d.entries||[]).some(e=>e.subject===id),409)
  next.push({id,kind:'child',parent:'M-01',name:c.name,born:c.born,birth:'B-'+id,...mark})
 }
 for(const s of own)need(next.some(n=>n.id===s.id)||!used(d,s.id),409)
 need(next.length,422)
 // A booked visit belongs to this pregnancy.
 need(!d.order||next.some(n=>n.id==='P-02'),409)
 d.subjects=[...mother,...next]
 const p=next.find(s=>s.id==='P-02'),days=p?.datedAt?p.datedDays+between(p.datedAt,d.asOf):null
 d.week=days===null?null:Math.floor(days/7);d.days=days===null?null:days%7
 delete d.start
}
module.exports={household,members,part,partOf}
