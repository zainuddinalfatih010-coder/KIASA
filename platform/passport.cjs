'use strict'
// Renders only the server-selected projection, in memory. No URLs or HTML.
const fs=require('node:fs'),path=require('node:path')
const {PDFDocument,rgb}=require('pdf-lib')
const fontkit=require('@pdf-lib/fontkit')
const type=fs.readFileSync(path.join(__dirname,'../app/assets/type/roboto-regular.ttf'))
const ink=rgb(.21,.14,.18),rose=rgb(.56,.16,.31),height=842
module.exports=async data=>{
 const who=id=>({ratih:'dr. Ratih',mira:'Bidan Mira',sari:data.mother,dimas:'Dimas'})[id]||'petugas'
 const doc=await PDFDocument.create()
 doc.registerFontkit(fontkit)
 const font=await doc.embedFont(type,{subset:true})
 const known=new Set(font.getCharacterSet())
 const clean=s=>[...String(s)].map(c=>known.has(c.codePointAt(0))?c:'?').join('')
 let page,y=900
 const put=(text,x,top,size,color)=>page.drawText(clean(text),{x,y:height-top,size,font,color})
 function line(text,size,color){
  if(y>780){
   page=doc.addPage([595,height])
   put(`Kiasa   /   Care Passport      ${data.name}     ·     dibuat ${data.issued} WIB`,50,48,12,rose)
   put(`Data contoh   ·   Ringkasan pilihan pribadi   ·   Bukan dokumen pengesahan       /   ${doc.getPageCount()}`,50,809,10,rose)
   y=86
  }
  put(text,50,y,size,color)
  y+=size+5
 }
 function write(text,size=11,color=ink){
  let row=''
  for(const char of clean(String(text).trim().split(/\s+/).join(' '))){
   if(font.widthOfTextAtSize(row+char,size)>490){line(row,size,color);row=''}
   row+=char
  }
  line(row,size,color)
 }
 for(const e of data.events){
  if(y>698)y=900
  write(e.title,16,rose)
  write(`${e.basis} ${e.date}   ·   ${e.self?'Laporan mandiri':'Fasilitas '+(e.site||'')}, ${who(e.by)}   ·   ${e.proof?'Diverifikasi oleh '+who(e.proof):'Belum diverifikasi'}`,10)
  if(e.version>1)write('Sudah dikoreksi oleh ibu',9)
  for(const item of e.lines)write(item.label+'     '+item.value)
  y+=18
 }
 return Buffer.from(await doc.save())
}
