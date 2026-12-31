'use strict'
const render=require('./passport.cjs')
const {requireThat:need}=require('./store.cjs')
const source=new Map(require('../.local/integrated/catalog.json').map(c=>[c.id,c]))
// The book names its tables. A mother reads what happened.
const plain={'K24-096-01':'Kunjungan kontrol','K24-096-02':'Tekanan darah saat kontrol','K24-097-01':'Layanan saat kontrol','K24-097-02':'Pengukuran saat kontrol',
 'K24-097-03':'Pemeriksaan janin','K24-097-05':'Hasil laboratorium','K24-117-01':'Layanan nifas','K24-125-01':'Imunisasi'}
const months=['Januari','Februari','Maret','April','Mei','Juni','Juli','Agustus','September','Oktober','November','Desember']
const moment=at=>{const [y,m,d]=wib(at).split('-').map(Number);return d+' '+months[m-1]+' '+y+', '+new Date(Date.parse(at)+7*3600000).toISOString().slice(11,16).replace(':','.')+' WIB'}
const hidden=(d,id)=>d.controls?.[id]?.restricted||d.controls?.[id]?.archived||d.records.some(x=>x.supersedes===id)
const wib=at=>new Date(Date.parse(at)+7*3600000).toISOString().slice(0,10)
function lines(r){
 if(r.lines?.length)return r.lines
 const p=r.payload.pressure??r.payload
 if(p.systolic!=null)return [{label:'Tekanan darah',value:p.systolic+'/'+p.diastolic+' '+p.unit}]
 if(p.answer)return [{label:r.label||p.item,value:({yes:'Ya',no:'Tidak',unknown:'Belum tahu'})[p.answer]}]
 return [{label:'Fasilitas',value:p.site},{label:'Waktu',value:moment(p.actual)}]
}
function journal(d,subject){
 need(d.subjects.some(s=>s.id===subject))
 const replaced=new Set(d.records.map(r=>r.supersedes))
 const events=[]
 if(subject==='P-02')for(const h of d.history||[]){
  if(!h.actual)continue
  events.push({id:'history-'+h.actual,subject,title:'Pemeriksaan kehamilan',date:h.actual,at:h.actual,
   basis:'Layanan',by:h.by,self:false,proof:null,lines:[...lines({payload:h}),
    {label:'Berat badan',value:h.kg+' kg'},{label:'Usia kehamilan',value:h.w+' minggu'}]})
 }
 for(const r of d.records){
  if(r.subject!==subject)continue
  const self=r.origin==='self_report',pressure=r.component==='self-pressure'
  const verify=d.verifications.find(v=>v.subject===subject&&(v.id===r.id||v.vitals===r.id||v.observations?.includes(r.id)))
  const visit=!self&&r.payload.encounter?d.records.find(x=>x.subject===subject&&x.payload.event===r.payload.encounter):null
  const actual=r.payload.actual||visit?.payload?.actual
  const control=d.controls?.[r.id]||{}
  const linked=d.entries?.some(e=>e.origin==='cell_review'&&e.rows[0].source.document===r.id)
  const prior=replaced.has(r.id)
  const title=pressure?'Tekanan darah':plain[r.component]||source.get(r.component)?.title||r.component
  events.push({id:r.id,component:r.component,title,subject,at:r.at,date:actual?.slice(0,10)||[wib(r.at),d.asOf].sort()[0],
   basis:actual?'Layanan':'Dicatat',site:self?null:r.payload.site||visit?.payload.site||d.site,by:r.by,self,proof:verify?.by||null,lines:lines(r),version:r.version??1,
   archived:!!control.archived,restricted:!!control.restricted,prior,linked:!!linked,
   scope:pressure?'consent':['Daily','Monitor'].includes(r.contract)?(require('./household.cjs').partOf(d,subject)==='P-01'?'maternalReview':'childReview'):null,
   supersedes:r.supersedes??null})
 }
 for(const e of d.entries||[]){
  if(e.subject!==subject)continue
  events.push({id:e.id,title:plain[e.rows[0].component]||e.rows[0].title,subject,date:e.actual.slice(0,10),at:e.at,basis:e.origin==='cell_review'?'Telaah':'Layanan',
   by:e.by,self:false,proof:e.proof?.digest===e.digest?e.proof.by:null,site:e.site,
   // The first row's title already heads the record.
   lines:e.rows.flatMap((r,i)=>[i?{label:'Buku KIA, halaman '+r.page,value:plain[r.component]||r.title}:{label:'Buku KIA',value:'Halaman '+r.page},...r.lines])})
 }
 return events.sort((a,b)=>b.date.localeCompare(a.date)||b.at.localeCompare(a.at))
}
function passport(d,body){
 need(Object.keys(body).sort().join()==='ids,rev,subject'&&Array.isArray(body.ids)&&body.ids.length>0&&body.ids.length<=30,422)
 const ids=new Set(body.ids)
 need(ids.size===body.ids.length,422)
 const events=journal(d,body.subject).filter(e=>ids.has(e.id)&&!e.prior&&!e.archived)
 need(events.length===ids.size)
 const mother=d.own?'Ibu':'Sari',kind=d.subjects.find(s=>s.id===body.subject)
 const name=kind.kind==='child'?kind.name:kind.kind==='mother'?mother:mother+(d.own?', kehamilan ini':kind.state==='open'?', kehamilan kedua':', kehamilan pertama')
 return {subject:body.subject,name,mother,rev:d.rev,events,issued:wib(new Date().toISOString())}
}
const pdf=async input=>(await render(input)).toString('base64')
module.exports={hidden,journal,passport,pdf}
