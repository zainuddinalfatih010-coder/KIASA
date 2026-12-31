// Local visual rehearsal only. All records and staff are fictional. Reload resets the scene.
const $=id=>document.getElementById(id)
const esc=s=>String(s).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;')
const strokes={
 search:'M21 21l-5-5 M18 10a8 8 0 1 1-16 0 8 8 0 0 1 16 0',
 shield:'M12 2l8 3v6q0 7-8 11-8-4-8-11V5z M8 12l3 3 5-6',
 missed:'M4 5h16v15H4z M4 10h16 M8 3v4 M16 3v4 M10 13l4 4 M14 13l-4 4',
 note:'M3 4h18v13H9l-5 4v-4H3z M7 9h10 M7 13h6',
 file:'M6 3h8l5 5v13H6z M14 3v6h5 M10 13h5 M10 17h3',
 check:'M21 12a9 9 0 1 1-9-9q3 0 5 1 M8 11l4 4 9-10',
 next:'M5 12h14 M13 6l6 6-6 6',close:'M6 6l12 12M18 6L6 18',clock:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0 M12 7v5l4 2'
}
const icon=k=>'<svg class="ico" viewBox="0 0 24 24" aria-hidden="true"><path d="'+strokes[k]+'"/></svg>'
const btn=(id,t,c='link')=>'<button data-do="'+id+'" class="'+c+'">'+t+'</button>'
const reasons=['Hambatan dilaporkan','Kunjungan terlewat','Data belum lengkap','Perlu verifikasi','Terjadwal']
const symbols=['note','missed','file','check','clock']
const fixtures=[]
const offsets=[16,12,8,4,2,0]
const tabs=['Ringkasan','Kehamilan','Laboratorium','Instruksi','Anak']
const dialog=document.querySelector('dialog'),aside=document.querySelector('aside'),tools=document.querySelector('.tools')
const main=$('work'),layout=$('layout'),search=$('search'),filter=$('filter')
let rosterReturn=null
let person=fixtures[0],all=false,tab=0,asc=true,sortKey='day',state='ready',reading=false
function observations(p){return p.history.map(o=>({...o,bp:[o.pressure.systolic,o.pressure.diastolic]}))}
const latest=p=>{const bp=vitals(p)?.payload.pressure;return bp?bp.systolic+'/'+bp.diastolic:observations(p).at(-1)?.bp.join('/')??'—'}
// A family that started by itself has no visit yet, and perhaps no known age.
const pregnant=p=>!!p.order||p.people?.some(s=>s.id==='P-02')
const gestation=p=>p.week!=null?p.week+' minggu '+p.days+' hari':pregnant(p)?'Usia hamil belum diisi':'Tanpa kehamilan aktif'
const weeks=(p,unit)=>p.week!=null?p.week+' '+unit:'—'
const reason=p=>!p.order?'Belum ada jadwal':p.plan?'Rencana tindak lanjut':p.done?'Terverifikasi':reasons[p.reason]
const label=p=>'<span class="indicator">'+icon(!p.order?'note':p.plan?'clock':p.done?'check':symbols[p.reason])+esc(reason(p))+'</span>'
// The visit's own day, written by the clinic. Every label reads it from the order.
const monthNames=['Jan','Feb','Mar','Apr','Mei','Jun','Jul','Agu','Sep','Okt','Nov','Des']
const visitOf=p=>{
 const [y,m,d]=p.order.visit.slice(0,10).split('-').map(Number)
 return {day:d,month:monthNames[m-1],year:y,iso:p.order.visit.slice(0,10),time:p.order.visit.slice(11,16).replace(':','.'),event:'ANC'+String(d).padStart(2,'0')}
}
const date=p=>p?.order?visitOf(p).day+' '+visitOf(p).month:'—'
const announce=s=>$('live').textContent=s
function setOptions(){
 filter.innerHTML=['Semua kategori',...reasons,'Sudah ditinjau'].map((s,i)=>'<option value="'+(i-1)+'">'+s+'</option>').join('')
}
function table(title,headers,rows){
 return '<div class="scroll" tabindex="0" role="region" aria-label="'+title+'"><table><caption class="sr">'+title+'</caption><thead><tr>'+headers.map(h=>'<th scope="col">'+h+'</th>').join('')+'</tr></thead><tbody>'+rows.map(row=>'<tr>'+row.map(v=>'<td>'+v+'</td>').join('')+'</tr>').join('')+'</tbody></table></div>'
}
function orderDate(p){return p.due||(p.order?visitOf(p).iso:'9999')}
function people(){
 const s=search.value.trim().toLowerCase(),cat=+filter.value
 return fixtures.filter(p=>
 (cat===-1||(p.done?5:p.reason)===cat)&&(p.name+' '+p.rm).toLowerCase().includes(s))
 .sort((a,b)=>((sortKey==='name'?a.name.localeCompare(b.name):sortKey==='week'?a.week-b.week:
 orderDate(a).localeCompare(orderDate(b)))*(asc?1:-1)))
}
function drawList(reset=false){
 if(state!=='ready'||(rosterReturn&&!all))return
 const rows=people()
 $('count').textContent=rows.length+' pasien'
 $('sort').textContent=(sortKey==='day'?(asc?'Terlama':'Terbaru'):sortKey==='name'?'Nama':'Usia')+(asc?' ↑':' ↓')
 announce(rows.length+' pasien')
 if(!rows.includes(person)) {person=rows[0];tab=0;reading=false;reset=true}
 const empty='<div class="empty">Tidak ada pasien yang cocok.<br>'+btn('clear','Hapus filter')+'</div>'
 if(all){
 $('roster').innerHTML=rows.length?table('Pasien dalam penugasan',[
 btn('sort-name','Pasien '+(sortKey==='name'?(asc?'↑':'↓'):'↕'),''),
 'No. RM',btn('sort-week','Usia kehamilan '+(sortKey==='week'?(asc?'↑':'↓'):'↕'),''),
 'TD terakhir · mmHg','Tindak lanjut','Tanggal','Kunjungan berikutnya'],
 rows.map(p=>[btn('open-'+p.id,p.name),p.rm,weeks(p,'minggu'),latest(p),label(p),date(p),p.order?date(p)+' '+visitOf(p).year:'—'])):empty
 const headers=$('roster').querySelectorAll('th')
 headers[({name:0,week:2,day:5})[sortKey]]?.setAttribute('aria-sort',asc?'ascending':'descending')
 return
 }
 $('list').innerHTML=rows.length?rows.map(p=>'<button class="item" data-do="open-'+p.id+'" '+(p===person?'aria-current="true"':'')+'><span class="row"><b>'+p.name+'</b><small>'+weeks(p,'mgg')+'</small></span><span class="row"><small>'+label(p)+'</small><time>'+date(p)+'</time></span></button>').join(''):empty
 if(reset)detail()
}
function shell(){
 $('queue').setAttribute('aria-pressed',!all&&!rosterReturn)
 $('population').setAttribute('aria-pressed',!!(all||rosterReturn))
 layout.className=all?'full':rosterReturn?'single':''
 aside.prepend(tools)
 main.innerHTML=''
 if(state!=='ready'){
 layout.className='full'
 main.innerHTML='<div class="empty" role="status"><h2>'+({offline:'Koneksi terputus',revoked:'Akses dicabut',error:'Daftar gagal dimuat',loading:'Memuat penugasan…'})[state]+'</h2>Data pasien disembunyikan.<br>'+btn('restore','Mulai ulang simulasi')+'</div>'
 main.focus();return
 }
 $('heading').textContent=all?'Semua pasien':'Tindak lanjut'
 if(all){
 main.append(tools)
 main.insertAdjacentHTML('beforeend','<div id="roster"></div>')
 }else aside.prepend(tools)
 if(rosterReturn&&!all){$('list').replaceChildren();detail()}else drawList(true)
 main.scrollTop=0
}
function changeMode(mode){
 rosterReturn=null;all=mode;reading=false;sortKey='day';asc=true;tab=0;search.value='';setOptions()
 if(!all)person=fixtures[0]
 shell()
}
function plot(){
 const obs=observations(person),x=i=>44+(16-offsets[i])*28,y=v=>165-(v-60)*1.78
 const grid=[60,80,100,120,140].map(v=>'<text x="0" y="'+(y(v)+4)+'">'+v+'</text><path stroke="#f3e2da" d="M34 '+y(v)+'h489"/>').join('')
 const lines=[0,1].map(j=>'<path fill="none" stroke="'+(j?'#c9634f':'#8a1c43')+'" stroke-width="2.6" d="'+obs.map((o,i)=>o.bp?(i&&obs[i-1].bp?'L':'M')+x(i)+' '+y(o.bp[j]):'').join(' ')+'"/>').join('')
 const points=obs.map(({date,bp},i)=>'<g class="point" data-do="visit-'+i+'" tabindex="0" role="button" aria-label="'+date+' '+(bp?bp.join('/')+' mmHg':'belum diisi')+'"><rect class="area" x="'+(x(i)-24)+'" y="8" width="48" height="184" rx="8" fill="transparent" fill-opacity=".55"/>'+
 (bp?bp.map((v,j)=>(j?'<rect x="'+(x(i)-4.5)+'" y="'+(y(v)-4.5)+'" width="9" height="9" rx="2" fill="#c9634f"':'<circle cx="'+x(i)+'" cy="'+y(v)+'" r="5" fill="#8a1c43"')+' stroke="white" stroke-width="1.7"/><text class="value" x="'+x(i)+'" y="'+(y(v)+(j?21:-12))+'" text-anchor="middle">'+v+'</text>').join(''):'<text x="'+x(i)+'" y="108" text-anchor="middle">—</text>')+
 '<text x="'+x(i)+'" y="211" text-anchor="middle">'+date+'</text></g>').join('')
 return '<div class="chart"><div class="row"><h2>Tekanan darah <small>Agu–Nov · mmHg</small></h2><div class="legend"><span>Sistolik</span><span>Diastolik</span></div></div><div class="graph"><svg class="plot" viewBox="0 0 528 222" role="group" aria-label="Tekanan darah per kunjungan, Agustus hingga November 2026">'+grid+lines+points+'</svg></div></div>'
}
function history(){
 return '<div class="lower"><h2>Riwayat pemeriksaan</h2><span class="sub">6 kunjungan · 2026</span></div>'+table('Pemeriksaan ibu tahun 2026',['Tanggal','Usia hamil','TD · mmHg','BB · kg','Pemeriksa','Sumber'],observations(person).map(({date,w,bp,kg},i)=>[btn('visit-'+i,date+' 2026'),w+' mgg',bp?bp.join('/'):'Belum diisi',kg,i%2?'dr. Ratih':'Bidan Mira','Data contoh']).reverse())
}
function agenda(){
 if(person.attendance){
 const bp=vitals(person)?.payload.pressure
 return '<section class="agenda"><h2>Kontrol · '+date(person)+'</h2><p>'+(person.done?'Terverifikasi':entry(person)?'Dicatat dr. Ratih':'Laporan ibu')+'</p>'+(bp?'<h3>'+bp.systolic+'/'+bp.diastolic+' mmHg</h3>':'')+btn('audit','Akses & riwayat')+'</section>'
 }
 return '<section class="agenda"><h2>Jadwal berikutnya</h2>'+[[visitOf(person),'Kontrol kehamilan',visitOf(person).time+' · dr. Ratih']].map(([d,t,s])=>'<div class="schedule"><div class="date"><strong>'+d.day+'</strong>'+d.month+'</div><div><h3>'+t+'</h3><p>'+s+'</p></div></div>').join('')+btn('schedule','Lihat jadwal '+icon('next'))+'</section>'
}

function detail(){
 layout.classList.toggle('reading',reading)
 const p=person
 if(!p){main.innerHTML='';return}
 main.innerHTML='<button id="back" data-do="back">← Daftar pasien</button><div class="row"><div class="identity"><div class="seal"><img src="/mobile/assets/assets/hangat/2.0x/ibu.webp" alt=""></div><div><div class="name"><h1>'+p.name+'</h1><b>'+gestation(p)+'</b></div><p class="sub">'+p.rm+'　·　'+(p.age?p.age+' tahun　·　':'')+(p.own?'Data awal dari ibu':'Kehamilan kedua')+'</p></div></div>'+btn('audit',icon('shield')+' Akses & riwayat')+'</div><div class="tabs" role="group" aria-label="Rekam pasien">'+tabs.map((t,i)=>'<button aria-pressed="'+(tab===i)+'" data-do="tab-'+i+'">'+t+'</button>').join('')+'</div><div id="pane">'+pane()+'</div>'
}

function show(title,content,form=false){
 $('sheet').innerHTML='<div class="row"><h2 id="title">'+title+'</h2><button data-do="close" aria-label="Tutup">'+icon('close')+'</button></div>'+(form?'<p class="sub">'+person.name+' · '+person.rm+' · Simulasi</p><form>'+content+'</form>':'<div class="body">'+content+'</div>')
 if(!dialog.open)dialog.showModal()
 dialog.scrollTop=0
}

function act(a){
 if(a==='close'){dialog.close();return}
 if(!token)return
 const [action,index]=a.split('-'),i=Number(index)
 if(action==='sort'){sortKey=index;asc=true;drawList();document.querySelector('[data-do="'+a+'"]').focus()}
 if(action==='clear'){search.value='';filter.value='-1';drawList(true);search.focus()}
 if(action==='open'){
 person=fixtures[i];reading=true;tab=0
 if(all){const viewport=document.querySelector('#roster .scroll');rosterReturn={top:viewport.scrollTop,left:viewport.scrollLeft,id:i};all=false;shell()}
 else if(rosterReturn&&!all){$('list').replaceChildren();detail()}else drawList(true)
 main.scrollTop=0;main.focus();announce(person.name+' · '+person.rm)
 }
 if(a==='back'&&rosterReturn){
 const {top,left,id}=rosterReturn;rosterReturn=null;all=true;reading=false;shell()
 document.querySelector('#roster .scroll').scrollTo(left,top)
 document.querySelector('[data-do="open-'+id+'"]')?.focus()
 return
 }
 if(a==='back'){reading=false;layout.classList.remove('reading');document.querySelector('.item[aria-current]')?.focus()}
 if(action==='tab'){
 tab=i
 document.querySelectorAll('.tabs button').forEach((b,j)=>b.setAttribute('aria-pressed',i===j))
 $('pane').innerHTML=pane()
 announce(tabs[i]+' · '+person.name)
 }
 if(action==='visit'){
 const o=observations(person)[i]
 show('Pemeriksaan · '+o.date+' 2026','<p>'+o.w+' minggu · '+o.bp.join('/')+' mmHg · '+o.kg+' kg</p><p>Data contoh · '+esc(o.by)+'</p>')
 }
 if(a==='schedule')show('Jadwal · '+person.name,agenda().replace(btn('schedule','Lihat jadwal '+icon('next')),'')+'<p>Puskesmas Melati · '+visitOf(person).month+' '+visitOf(person).year+' · WIB</p>')
 clinicalAction(a)
}
document.addEventListener('click',e=>{const el=e.target.closest('[data-do]');if(el)act(el.dataset.do)})
document.addEventListener('keydown',e=>{
 if(dialog.open||e.ctrlKey||e.metaKey||e.altKey)return
 if(e.key==='/'&&!rosterReturn&&aside.offsetWidth+tools.offsetWidth>0&&e.target!==search&&state==='ready'){e.preventDefault();search.focus()}
 if(e.target.matches('.point')&&['Enter',' '].includes(e.key)){e.preventDefault();act(e.target.dataset.do)}
 if(e.target.matches('.item')&&['ArrowDown','ArrowUp'].includes(e.key)){
 e.preventDefault();(e.key==='ArrowDown'?e.target.nextElementSibling:e.target.previousElementSibling)?.focus()
 }
})
$('queue').onclick=()=>changeMode(false)
$('population').onclick=()=>changeMode(true)
$('glass').innerHTML=icon('search')

search.oninput=()=>drawList(true)
filter.onchange=()=>drawList(true)
$('sort').onclick=()=>{asc=!asc;drawList()}
