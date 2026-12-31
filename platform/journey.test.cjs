'use strict'
const assert=require('node:assert/strict')
const {PDFDocument,PDFName,PDFArray,decodePDFRawStream}=require('pdf-lib')
// Text of a PDF whose fonts carry a ToUnicode map, which is how passport.cjs writes them.
async function read(bytes){
 const pdf=await PDFDocument.load(bytes),raw=s=>Buffer.from(decodePDFRawStream(s).decode()).toString('latin1')
 let out=''
 for(const page of pdf.getPages()){
  const maps={},contents=page.node.Contents()
  for(const [key,ref] of page.node.Resources().lookup(PDFName.of('Font')).entries()){
   const map=maps[key.toString()]={},cmap=raw(pdf.context.lookup(ref).lookup(PDFName.of('ToUnicode')))
   for(const [,from,to] of cmap.matchAll(/^<([0-9a-f]{4})> <([0-9a-f]+)>$/gim))map[from.toUpperCase()]=Buffer.from(to,'hex').swap16().toString('utf16le')
  }
  const streams=contents instanceof PDFArray?contents.asArray().map(r=>pdf.context.lookup(r)):[contents]
  let map={}
  for(const [,font,hex] of streams.map(raw).join('\n').matchAll(/(\/\S+) [\d.]+ Tf|<([0-9a-f]+)> Tj/gi)){
   if(font)map=maps[font]
   else out+=hex.toUpperCase().match(/.{4}/g).map(c=>map[c]??'\ufffd').join('')+' '
  }
 }
 return out
}
module.exports=async({api,write,login,d})=>{
 const list=async subject=>(await api('sari','journal',{subject,rev:d.rev})).events
 const events=await list('C-01'),entry=events.find(e=>e.proof)
 assert.ok(entry&&events.every(e=>e.subject==='C-01'))
 assert.ok(events.every((e,i)=>!i||events[i-1].date>=e.date))
 const body={subject:'C-01',rev:d.rev,ids:[entry.id]}
 await api('sari','passport',{...body,subject:'P-01'},403)
 await api('sari','passport',{...body,ids:[]},422)
 await api('sari','passport',{...body,rev:d.rev-1},409)
 await api('sari','passport',{...body,proof:true},422)
 await write('sari',d.rev,'archive',{id:entry.id,enabled:true},403)
 const start=Date.now()
 const bytes=Buffer.from((await api('sari','passport',body)).pdf,'base64')
 const pdfMs=Date.now()-start
 const text=await read(bytes)
 // Every line of the one chosen entry, its reviewer and the child. No other entry, person or internal code.
 const flat=v=>String(v).replace(/\s+/g,''),page=flat(text)
 for(const l of entry.lines)assert.ok(page.includes(flat(l.label+l.value)),l.label)
 assert.ok(page.includes(flat(entry.title))&&page.includes('DiverifikasiolehBidanMira')&&page.includes(d.subjects.find(s=>s.id==='C-01').name))
 assert.equal(page.match(/iverifikasi/g).length,1)
 assert.ok(!page.includes('kehamilan')&&!page.includes(entry.id)&&!/[MPC]-0\d|[0-9a-f]{8}-[0-9a-f]{4}-|K24-/.test(page))
 const r=d.records.find(r=>r.component==='self-pressure')
 const id=r.id
 await login('ratih')
 for(const path of ['journal','privacy','passport'])await api('ratih',path,body,403)
 await write('ratih',d.rev,'archive',{id,enabled:true},403)
 d=await write('sari',d.rev,'visibility',{id,enabled:true})
 await api('ratih','state',{},403)
 const staff=await login('ratih')
 assert.ok(!staff.records.some(x=>x.id===id)&&!staff.controls)
 d=await write('sari',d.rev,'correct',{id,payload:{...r.payload,systolic:r.payload.systolic+1}})
 const replacement=d.records.at(-1)
 assert.equal(replacement.supersedes,id)
 assert.ok(d.controls[replacement.id].restricted)
 await write('sari',d.rev,'correct',{id,payload:r.payload},409)
 d=await write('sari',d.rev,'archive',{id:replacement.id,enabled:true})
 const history=await list('P-02')
 assert.ok(history.some(e=>e.id===replacement.id&&e.archived&&e.version===2))
 assert.ok(history.some(e=>e.id===id&&e.prior))
 assert.ok(history.some(e=>e.component==='K24-096-02'&&e.proof&&e.lines[0].value.includes('mmHg')))
 for(const x of [id,replacement.id])await api('sari','passport',{rev:d.rev,ids:[x],subject:'P-02'},403)
 const {access}=await api('sari','privacy',{rev:d.rev})
 assert.ok(access.some(e=>e.actor==='ratih')&&access.some(e=>e.route==='passport'&&e.subject==='C-01'))
 return {childEvents:events.length,pdfMs,pdfBytes:bytes.length,rev:d.rev}
}
