'use strict'
let token='',busy=false
const vitals=p=>p.records.find(r=>r.component==='K24-096-02')
const entry=p=>p.records.find(r=>r.component==='K24-096-01')
const names={ratih:'dr. Ratih',mira:'Bidan Mira',sari:'Sari',fixture:'Sistem'}
const by=(p,id)=>id==='sari'&&p.own?'Ibu':names[id]
const events={schedule:'Jadwal kontrol',endorse:'Telaah satu jawaban',register:'Catatan Buku KIA',review:'Verifikasi Buku KIA',permission:'Izin Buku KIA',bootstrap:'Data awal',reset:'Demo dimulai ulang',approve:'Persetujuan rencana',attended:'Laporan kehadiran',record:'Catatan baru',follow:'Tindak lanjut',verify:'Verifikasi',obstacle:'Kendala',consent:'Perubahan izin'}
const detailsFor=p=>p.records.filter(r=>r.visibility==='anc')
function detailTable(p,lab){
 const rows=detailsFor(p).filter(r=>lab===undefined||(r.contract==='Labs')===lab)
 if(!rows.length)return ''
 return table('Rincian pemeriksaan '+date(p),['Pemeriksaan','Hasil','Hlm.'],rows.flatMap(r=>r.lines.map(l=>[esc(l.label),esc(l.value),'97'])))
}
function examInputs(p){
 if(!p.ancFields)return ''
 return ['Pengukuran','Janin','Laboratorium','Layanan'].map((title,n)=>{
  const fields=p.ancFields.filter(f=>!f.parent&&(f.unit==='status'?3:['protein','hb'].includes(f.key)?2:['fetus','presentation','heartRate'].includes(f.key)?1:0)===n)
  return '<details class="anc"><summary>'+title+'</summary>'+fields.map(f=>{
   const id='anc-'+f.key,unit=f.unit
   const input=unit==='status'?'<select id="'+id+'"><option value="">Belum dicatat</option>'+Object.entries(p.serviceStates).map(([k,v])=>'<option value="'+k+'">'+esc(v)+'</option>').join('')+'</select>':
   '<input id="'+id+'" '+(unit==='text'?'maxlength="80"':'type="number" min="0" step="'+(unit==='index'?'1':'any')+'"')+'>'
   const extras=p.ancFields.filter(x=>x.parent===f.key)
   const detail=extras.length?'<details hidden id="extra-'+f.key+'"><summary>Rincian · '+esc(f.title)+'</summary>'+extras.map(x=>'<label>'+esc(x.title.split(' · ').at(-1))+(x.unit==='instant'?' · WIB':'')+'<input autocomplete="off" id="anc-'+x.key+'" '+(x.unit==='instant'?'type="datetime-local"':'maxlength="80"')+'></label>').join('')+'</details>':''
   return '<label>'+esc(f.title)+(['text','status','index'].includes(unit)?'':' · '+esc(unit))+input+'</label>'+detail
  }).join('')+'</details>'
 }).join('')
}
function notice(){
 const p=person,record=entry(p)
 let text=p.receipts.length?'Persiapan disetujui ibu':'Menunggu rencana ibu',action='schedule',label='Lihat jadwal'
 if(p.done){text='Kunjungan diverifikasi Bidan Mira';action='audit';label='Lihat bukti'}
 else if(p.attendance){
  text='Ibu melaporkan kehadiran · '+(record?'Tercatat di fasilitas':'Belum ada catatan fasilitas')
  if(p.reviewBlocked){text='Verifikasi menunggu izin rincian pemeriksaan';action='audit';label='Lihat riwayat'}
  else if(record&&p.actor==='mira'){action='verify';label='Tinjau bukti'}
  else if(!record&&p.actor==='ratih'){action='record';label='Catat kunjungan'}
  else{action='audit';label='Lihat riwayat'}
 }else if(p.obstacle?.pending){
  text=p.obstacle.reason==='ride'?'Kendaraan tidak tersedia':'Pengingat malam bentrok'
  if(p.actor==='ratih'){action='follow';label='Tindak lanjut'}
 }
 if(p.follow)text+=' · '+(p.follow.task==='transport'?'Koordinasi perjalanan':'Konfirmasi waktu')
 return '<div class="action">'+icon(p.done?'check':symbols[p.reason])+'<div><h3>'+reason(p)+' · '+date(p)+'</h3><p>'+text+'</p></div>'+btn(action,label+' '+icon('next'),'primary')+'</div>'
}
// What the family entered itself. Shown as their words, never as an examination.
function family(p){
 const rows=(p.people||[]).filter(s=>s.origin==='self_report').map(s=>s.kind==='child'?[esc(s.name),'Lahir '+esc(s.born)]:
  ['Kehamilan',s.due?'Perkiraan lahir '+esc(s.due):s.datedAt?gestation(p):'Umur belum diketahui'])
 return rows.length?table('Data awal dari ibu',['Siapa','Isian','Sumber'],rows.map(r=>[...r,'Ibu · belum diperiksa'])):''
}
// The doctor books, and may correct it until the mother has approved a plan for it.
const bookable=p=>p.own&&p.actor==='ratih'&&p.people?.some(s=>s.id==='P-02')&&!p.receipts.length&&!p.attendance
const nobody=p=>p.people?.some(s=>s.id==='P-02')?(p.actor==='ratih'?'':'<p>Jadwal kontrol dicatat oleh dr. Ratih.</p>'):'<p>Ibu tidak mencatat kehamilan aktif, jadi belum ada yang bisa dijadwalkan.</p>'
function pane(){
 const p=person
 if(!p.order&&tab===0)return '<div class="stack"><h2>Data awal</h2><p>Belum ada jadwal kontrol atau pemeriksaan.</p>'+nobody(p)+(bookable(p)?btn('book','Catat jadwal kontrol '+icon('next'),'primary'):'')+family(p)+btn('audit','Akses & riwayat')+'</div>'
 if(!p.order&&tab===3)return '<div class="stack"><h2>Instruksi</h2><p>Belum ada instruksi.</p></div>'
 if(tab===0&&!p.history.length)return notice()+'<div class="stack">'+agenda()+(bookable(p)?btn('book','Ubah jadwal '+icon('next')):'')+family(p)+'</div>'
 if(tab===0)return notice()+'<div class="split">'+plot()+agenda()+'</div>'+history()
 if(tab===2&&detailTable(p,true))return '<div class="stack"><h2>Laboratorium</h2><p>'+date(p)+' · dr. Ratih · '+(p.done?'Diverifikasi Bidan Mira':'Belum diverifikasi')+'</p>'+detailTable(p,true)+'</div>'
 if(tab===4&&bookLedger.pane(p,true))return bookLedger.pane(p,true)
 if(tab===1){
  const rows=p.records.filter(r=>r.origin==='self_report').reverse()
  return bookLedger.pane(p,false)+'<div class="stack"><h2>Laporan mandiri</h2>'+(rows.length?table('Laporan ibu',['Waktu WIB','TD · mmHg','Sumber'],rows.map(r=>[dateTime(r.at),r.payload.systolic+'/'+r.payload.diastolic,'Ibu · belum diverifikasi'])):'<p>Belum ada laporan ibu.</p>')+detailTable(p,false)+(p.history.length?history():'')+'</div>'
 }
 if(tab===3)return '<div class="stack"><h2>Instruksi dr. Ratih</h2>'+p.versions.map((v,i,all)=>'<p>'+(i===all.length-1?'<strong>Terbaru</strong> · ':'Sebelumnya · ')+esc(v)+'</p>').reverse().join('')+notice()+'</div>'
 return '<div class="stack"><h2>'+tabs[tab]+'</h2><p>'+(tab===4?'Di luar izin yang diberikan ibu.':'Belum ada hasil.')+'</p></div>'
}
// The sample calendar stands still, so what is written now belongs to that day. A visit keeps its own date.
const dateTime=(iso,own=false)=>{
 const at=new Date(iso),day=at.toLocaleDateString('sv-SE',{timeZone:'Asia/Jakarta'}),shown=!own&&person?.asOf&&day>person.asOf?person.asOf:day
 return shown.split('-').reverse().map(Number).join('/')+', '+at.toLocaleTimeString('id-ID',{timeZone:'Asia/Jakarta',hour:'2-digit',minute:'2-digit'})
}
function clinicalAction(action){
 const p=person
 if(!p)return
 if(action.startsWith('cell:')||action.startsWith('book:')||action.startsWith('proof:'))return bookLedger.act(action,p)
 const e=entry(p),v=p.verifications[0]
 const bp=vitals(p)?.payload.pressure
 const proof=e?'<p>Kunjungan · '+dateTime(e.payload.actual,true)+' WIB<br>Melati · dr. Ratih'+(bp?'<br>Tekanan darah '+bp.systolic+'/'+bp.diastolic+' mmHg':'')+'</p>'+detailTable(p):''
 if(action==='audit'){
  show('Akses & riwayat','<p>Puskesmas Melati · '+esc(p.name)+'</p>'+proof+(v?'<p>Diverifikasi Bidan Mira · '+dateTime(v.at)+' WIB</p>':'')+p.events.slice().reverse().map(r=>'<p>'+dateTime(r.at)+' · '+by(p,r.by)+'<br>'+events[r.kind]+'</p>').join(''))
  return
 }
 const day=n=>new Date(Date.parse(p.asOf)+n*86400000).toISOString().slice(0,10)
 const forms={
 book:[p.order?'Ubah jadwal kontrol':'Catat jadwal kontrol','<p>Puskesmas Melati · dr. Ratih · Kehamilan ini</p><label>Tanggal kontrol<input type="date" required id="bookdate" min="'+day(2)+'" max="'+day(90)+'"'+(p.order?' value="'+visitOf(p).iso+'"':'')+'></label><label>Jam WIB<input type="time" required id="booktime"'+(p.order?' value="'+p.order.visit.slice(11,16)+'"':'')+'></label><p>Hari ini di demo '+day(0).split('-').reverse().join('/')+'. Pilih paling cepat lusa, supaya pengingat sehari sebelumnya masih sempat. Ibu langsung melihat jadwal ini, lalu Kirana menyusun persiapannya.</p>','Simpan jadwal'],
 record:['Catat kunjungan','<p>'+(p.order?date(p)+' '+visitOf(p).year+' · ':'')+'Puskesmas Melati</p><label>Waktu aktual WIB<input type="time" required id="actual"></label><fieldset><legend>Tekanan darah saat kunjungan · opsional</legend><label>Sistolik · mmHg<input id="sys" min="1" type="number"></label><label>Diastolik · mmHg<input id="dia" min="1" type="number"></label></fieldset>'+examInputs(p),'Simpan catatan'],
 verify:['Periksa bukti',proof+'<p>Laporan ibu · Sudah hadir'+(p.attendance?.at?' · '+dateTime(p.attendance.at)+' WIB':'')+'</p><label><input type="checkbox" required> Saya telah mencocokkan kedua bukti.</label>','Verifikasi kunjungan'],
 follow:['Tindak lanjut','<label>Koordinasi<select id="task"><option value="transport">Koordinasi perjalanan</option><option value="confirm">Konfirmasi waktu</option></select></label>','Bagikan ke ibu']}
 if(!Object.hasOwn(forms,action)||action==='book'&&!bookable(p))return
 const [title,body,label]=forms[action]
 show(title,body+'<div class="actions"><button type="button" data-do="close">Batal</button><button class="primary">'+label+'</button></div>',true)
 if(action==='record'&&p.ancFields){
  for(const f of p.ancFields.filter(f=>!f.parent)){
   const details=$('extra-'+f.key)
   if(!details)continue
   const input=$('anc-'+f.key)
   input.addEventListener('input',()=>{
    const hasDetails=Array.from(details.querySelectorAll('input')).some(el=>el.value)
    details.hidden=!input.value&&!hasDetails
   })
  }
 }
 dialog.onsubmit=async ev=>{
  ev.preventDefault()
  if(busy)return
  if(action==='record'&&!!$('sys').value!==!!$('dia').value){
   const field=$('sys').value?$('dia'):$('sys')
   field.setCustomValidity('Lengkapi kedua nilai tekanan darah.')
   field.reportValidity();field.setCustomValidity('');return
  }
  const data=action==='book'?{date:$('bookdate').value,time:$('booktime').value}:action==='verify'?{entry:e.id,report:p.attendance.id,vitals:vitals(p)?.id??null}:action==='follow'?$('task').value:
   {pressure:$('sys').value?{unit:'mmHg',systolic:+$('sys').value,diastolic:+$('dia').value}:null,visit:{subject:'P-02',component:'K24-096-01',payload:{event:visitOf(p).event,slot:'synthetic',actual:visitOf(p).iso+'T'+$('actual').value+':00+07:00',site:p.site,provider:p.actor}}}
  if(action==='record'&&p.ancFields){
   const values={}
   for(const f of p.ancFields){
    const el=$('anc-'+f.key)
    if(el.value!=='')values[f.key]=el.type==='number'?el.valueAsNumber:el.value.trim()
   }
   for(const f of p.ancFields.filter(f=>f.parent&&values[f.key]!==undefined)){
    if(values[f.parent]===undefined||(f.name==='administered'&&values[f.parent]!=='done')){
     const el=$('anc-'+f.parent)
     el.closest('details').open=true
     el.setCustomValidity(f.name==='administered'?'Pilih layanan yang dilakukan.':'Lengkapi hasil atau status untuk rincian ini.')
     el.reportValidity();el.setCustomValidity('');return
    }
   }
   if(!!values.fetus!==!!(values.presentation||values.heartRate)){
    const field=$(values.fetus?'anc-presentation':'anc-fetus')
    field.closest('details').open=true
    field.setCustomValidity('Lengkapi nomor janin dan setidaknya satu hasil.')
    field.reportValidity();field.setCustomValidity('');return
   }
   if(Object.keys(values).length)data.observations=values
  }
  if(action==='verify'&&detailsFor(p).length)data.observations=detailsFor(p).map(r=>r.id)
  busy=true
  try{await request('change',{rev:p.rev,action:action==='book'?'schedule':action,data});dialog.close();main.focus()}
  finally{busy=false}
 }
}
function lock(msg){
 // Only a refused sign-in marks the password, not a lost connection.
 $('pass').setAttribute('aria-invalid',!token&&msg.startsWith('Periksa'))
 token='';fixtures.length=0;person=null
 dialog.close();aside.prepend(tools)
 for(const el of [main,$('list'),$('sheet'),$('live')])el.replaceChildren()
 document.body.classList.add('locked')
 $('error').textContent=msg;search.value='';$('pass').value=''
}
async function request(path,body={}){
 const start=token
 try{
  const res=await fetch('/'+path,{method:'POST',signal:AbortSignal.timeout(path==='login'?60000:path==='change'?20000:8000),headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify(body)})
  if(start!==token)return
  if(res.status===409||res.status===422){dialog.close();await request('state');if(token)show('Periksa kembali','Data berubah atau isian belum sesuai.');return}
  if(!res.ok)throw Error()
  const reply=await res.json()
  if(start!==token)return
  if(reply.unchanged)return
  const p=reply.data||reply
  if(!['ratih','mira'].includes(p.actor))throw Error()
  if(fixtures[0]?.rev>=p.rev)return
  token=reply.token||token
  p.reason=p.attendance?3:p.obstacle?.pending?0:4;p.done=!!p.verifications.length
  fixtures[0]=person=p
  if(path==='login'){
   document.querySelector('.profile').textContent=names[p.actor]
   document.body.classList.remove('locked');changeMode(false)
  }else{
   const review=dialog.open&&path==='state'
   dialog.close()
   if(rosterReturn)detail();else drawList(true)
   if(review)show('Data berubah','Tinjau kembali data terbaru.')
  }
 }catch{if(start===token)lock(coded()?'Periksa kode, sandi, izin, dan koneksi.':'Periksa akun, izin, dan koneksi.')}
}
// A visitor's own copy of the example opens with the code in her app. The password is still needed.
const coded=()=>$('family').value==='kode'
$('family').onchange=()=>{$('codebox').hidden=!coded();$('code').required=coded();if(coded())$('code').focus()}
$('auth').onsubmit=async e=>{
 e.preventDefault()
 if(busy)return
 busy=true
 const body={actor:$('actor').value,password:$('pass').value,...(coded()?{code:$('code').value.toUpperCase().replace(/[^A-Z0-9]/g,'')}:$('family').value?{case:$('family').value}:{})}
 $('pass').value=''
 $('error').textContent='Menghubungkan. Layanan demo bisa perlu sekitar satu menit.'
 const enter=$('auth').querySelector('button')
 $('pass').removeAttribute('aria-invalid');enter.disabled=true
 await request('login',body);busy=false;enter.disabled=false
 if(token)$('error').textContent='';else $('pass').focus()
}
$('demo').onclick=()=>{request('logout');lock('')}
window.addEventListener('offline',()=>lock('Koneksi terputus.'))
setInterval(()=>{if(token&&!busy&&person)request('state',{rev:person.rev})},3000)
