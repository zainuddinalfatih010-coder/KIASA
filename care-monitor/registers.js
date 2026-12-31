'use strict'
// Scoped ledger. Application state, authentication and polling stay in connected.js.
const bookLedger=(()=>{
 let schema
 const time=e=>esc(e.actual.slice(0,10))+' · '+esc(e.actual.slice(11,16))+' WIB'
 // Two printed pages share one sheet of the ministry's own file. The book is not copied here.
 const sheet=p=>({FRONT:1,KDT:2,BACK:80})[p]??Math.floor(p/2)+2
 const whose=(p,id)=>{const s=(p.people||[]).find(s=>s.id===id);return s?.kind==='child'?s.name:s?.kind==='mother'?'Ibu':s?.state==='open'?'Kehamilan ini':'Kehamilan sebelumnya'}
 const source=r=>'<a href="https://kesprimkom.kemkes.go.id/assets/uploads/contents/others/Buku_KIA_2024.pdf#page='+sheet(r.page)+'" target="_blank" rel="noopener" title="PDF resmi Kemenkes, lembar '+sheet(r.page)+'">Hlm. '+r.page+'</a>'
 function pane(p,child){
  const keys=Object.keys(p.registerAreas).filter(k=>(p.registerAreas[k][0]==='C-01')===child)
  if(!keys.length)return ''
  const kids=(p.people||[]).filter(s=>s.kind==='child'),named=id=>kids.length>1?'<br>'+esc(kids.find(s=>s.id===id)?.name??id):''
  const rows=p.entries.filter(e=>keys.includes(e.area)).sort((a,b)=>Number(!!a.proof)-Number(!!b.proof)||b.actual.localeCompare(a.actual))
  const cells=(p.reviewCells||[]).filter(c=>keys.includes(c.area))
  const actions=keys.filter(k=>!k.endsWith('Review')).map(k=>btn('book:'+k,p.registerAreas[k][1],'link')).join('')
  const pending=rows.filter(e=>!e.proof).length
  return '<section class="ledger"><div class="row"><h2>'+(child?kids.map(s=>esc(s.name)+' · '+s.id).join(', '):'Catatan ibu')+'</h2><span class="sub">'+pending+' menunggu verifikasi</span></div>'+
   (p.actor==='ratih'?'<div class="bookTools"><span>Catat</span>'+actions+'</div>':'')+
   (cells.length?'<details><summary>Jawaban keluarga · '+cells.length+' belum ditinjau</summary>'+cells.map(c=>btn('cell:'+c.id,'Hlm. '+c.page+' · '+c.lines[0].label+' '+c.lines[0].value+' · '+c.lines[1].label,'link')).join(' ')+'</details>':'')+
   (rows.length?table('Riwayat Buku KIA',['Tanggal kejadian','Layanan','Isi catatan','Status'],rows.map(e=>[
    time(e)+(child?named(e.subject):''),e.rows.map(r=>esc(r.title)).join('<br>'),
    e.rows.map(r=>r.lines.slice(0,3).map(l=>'<span class="reading">'+esc(l.label)+' <strong>'+esc(l.value)+'</strong></span>').join('')+(r.lines.length>3?'<small>+'+(r.lines.length-3)+' rincian</small>':'')).join('<br>'),
    btn('proof:'+e.id,e.proof?'Terverifikasi':p.actor==='mira'?'Tinjau bukti':'Menunggu','link')
   ])):'<p class="sub">Belum ada catatan dalam izin ini.</p>')+'</section>'
 }
 function control(f,r){
  const id=r.component+'-'+f.key
  const unit=f.unit?' · '+esc(f.unit):''
  const label=esc(f.label)+unit+(f.optional?' <small>opsional</small>':'')
  const options=(f.options||[]).map(esc)
  if(f.type==='many')return '<fieldset class="checklist"><legend>'+label+'</legend>'+options.map(o=>'<label><input type="checkbox" name="'+id+'" value="'+o+'">'+o+'</label>').join('')+'</fieldset>'
  const attrs=' id="'+id+'" name="'+id+'" '+(f.optional?'':'required')
  let el
  if(f.type==='one')el='<select'+attrs+'><option value="">Pilih…</option>'+options.map(s=>'<option>'+s+'</option>').join('')+'</select>'
  else if(f.type==='text')el='<input'+attrs+' maxlength="240" autocomplete="off">'
  else if(f.type==='instant')el='<input type="datetime-local"'+attrs+'>'
  else if(f.type==='date')el='<input type="date"'+attrs+'>'
  else el='<input type="number" '+attrs+' min="'+(f.min??0)+'" max="'+(f.max??Number.MAX_SAFE_INTEGER)+'" step="'+(f.type==='integer'?'1':'any')+'">'
  return '<label>'+label+'<span id="unit-'+id+'"></span>'+el+'</label>'
 }
 function editor(p,k){
  const [role,title,note]=p.registerAreas[k],subtitle=esc(note)
  const kids=role==='C-01'?(p.people||[]).filter(s=>s.kind==='child'):[],single=kids.length<2,subject=kids[0]?.id??role
  const options=Object.values(schema).filter(r=>r.area===k)
  const description=k==='vaccines'?'Salin dosis dan kolom cetak. Periksa catatan wilayah, RV, JE dan IPV di buku. Tanpa anjuran jadwal.':subtitle
  show(title,'<div class="bookEdit"><p>'+description+(single?' · '+esc(whose(p,subject))+'</p>':'</p><label>Anak<select id="who" required><option value="">Pilih anak…</option>'+kids.map(s=>'<option value="'+s.id+'">'+esc(s.name)+' · lahir '+esc(s.born)+'</option>').join('')+'</select></label>')+'<label>Waktu kejadian · WIB<input type="datetime-local" id="occurred" required max="'+p.asOf+'T23:59"></label>'+
   '<div id="sections"></div><label id="addLabel">Tambahkan bagian<select id="addSection"><option value="">Pilih bagian buku…</option>'+options.map(r=>'<option value="'+r.component+'">'+r.page+' · '+esc(r.title)+'</option>').join('')+'</select></label></div>'+
   '<p id="formError" role="alert"></p><div class="actions"><button type="button" data-do="close">Batal</button><button class="primary" id="saveBook" disabled>Simpan untuk ditinjau</button></div>',true)
  const form=dialog.querySelector('form'),active=new Set()
  const chooser=$('addSection')
  function update(){
   for(const option of chooser.options)option.disabled=active.has(option.value)
   chooser.value=''
   $('addLabel').hidden=options.length===active.size
   $('saveBook').disabled=!active.size
  }
  function add(r){
   active.add(r.component)
   const section=document.createElement('section')
   section.innerHTML='<div class="row"><h3>'+esc(r.title)+'</h3>'+source(r)+(options.length>1?'<button type="button" aria-label="Hapus bagian">×</button>':'')+'</div>'+
    (r.contract==='Biometry'?'<p>Tambahkan USG trimester III dengan nomor janin yang sama.</p>':'')+
    (r.contract==='Interpret'?'<p>Hanya untuk grafik dengan pengukuran terverifikasi hingga tanggal ini.</p>':'')+
    (r.gates==='-'?'':'<p class="sub">Telaah sumber tertunda · '+esc(r.gates)+'</p>')+
    '<div class="bookFields">'+r.fields.map(f=>control(f,r)).join('')+'</div>'
   $('sections').append(section)
   section.querySelector('button')?.addEventListener('click',()=>{active.delete(r.component);section.remove();update();chooser.focus()})
   for(const f of r.fields.filter(f=>f.depend)){
    const key=r.component+'-'+f.key,dep=$(r.component+'-'+f.depend),el=$(key)
    function sync(){
     el.value=''
     if(f.allowed)for(const opt of el.options)opt.disabled=!!opt.value&&!f.allowed[dep.value]?.includes(opt.value)
     if(f.units)$('unit-'+key).textContent=f.units[dep.value]?' · '+f.units[dep.value]:''
    }
    dep.onchange=sync;sync()
   }
   update()
  }
  chooser.onchange=()=>{if(chooser.value){add(schema[chooser.value]);$('sections').lastChild.querySelector('input,select').focus()}}
  if(options.length===1)add(options[0])
  form.onsubmit=async ev=>{
   ev.preventDefault()
   if(busy||person!==p||!active.size)return
   const inputs=new FormData(form),rows=[]
   for(const component of active){
    const values={}
    for(const f of schema[component].fields){
     const name=component+'-'+f.key,raw=inputs.getAll(name).map(x=>x.trim()).filter(Boolean)
     if(!raw.length){
      if(!f.optional){$('formError').textContent='Lengkapi '+f.label;return}
      continue
     }
     values[f.key]=f.type==='many'?raw:['quantity','integer'].includes(f.type)?Number(raw[0]):raw[0]
    }
    if(!Object.keys(values).length){$('formError').textContent='Isi setidaknya satu butir pada tiap bagian.';return}
    rows.push({component,values})
   }
   await send(p,'register',{subject:single?subject:$('who').value,area:k,rows,actual:$('occurred').value+':00+07:00'})
  }
 }
 async function send(p,action,data){
  busy=true
  try{await request('change',{action,data,rev:p.rev})}finally{busy=false}
 }
 async function act(a,p){
  const [what,key]=a.split(':')
  if(what==='book'&&p.actor==='ratih'&&Object.hasOwn(p.registerAreas,key)){
   try{schema??=await (await fetch('/registers')).json()}
   catch{if(person===p)show('Buku KIA','Gagal memuat formulir. Coba kembali.');return}
   if(person===p)editor(p,key)
  }
  if(what==='cell'){
   const c=p.reviewCells?.find(c=>c.id===key)
   if(!c)return
   show('Tinjau satu jawaban','<p>'+esc(c.title)+' · '+source(c)+'</p><p>'+esc(whose(p,c.subject))+' · Laporan mandiri · '+dateTime(c.at)+'</p>'+
    table('Jawaban',['Butir','Nilai'],c.lines.map(l=>[esc(l.label),esc(l.value)]))+
    '<label><input type="checkbox" required> Saya meninjau satu jawaban ini. Tidak mengesahkan halaman atau layanan.</label><button class="primary">Kirim untuk verifikasi kedua</button>',true)
   dialog.querySelector('form').onsubmit=async ev=>{ev.preventDefault();if(!busy&&person===p)await send(p,'endorse',{id:c.id,digest:c.digest})}
   return
  }
  if(what!=='proof')return
  const e=p.entries.find(e=>e.id===key)
  if(!e)return
  const can=!e.proof&&p.actor==='mira'
  show(p.registerAreas[e.area][1],'<p>'+time(e)+' · '+e.site+' · '+esc(whose(p,e.subject))+' · dr. Ratih</p>'+
   e.rows.map(r=>'<section><h3>'+esc(r.title)+' · '+source(r)+'</h3>'+table('Catatan',['Butir','Nilai'],r.lines.map(l=>[esc(l.label),esc(l.value)]))+'</section>').join('')+
   (e.origin==='cell_review'?'<p>Satu jawaban keluarga · tanpa pengesahan halaman atau layanan.</p>':'')+
   (can?'<label><input type="checkbox" required> Sudah mencocokkan seluruh butir dengan bukti sumber.</label><button class="primary">Verifikasi catatan</button>':e.proof?'<p>Diverifikasi Bidan Mira · '+dateTime(e.proof.at)+'</p>':'<p>Menunggu verifikasi independen.</p>'),can)
  if(can)dialog.querySelector('form').onsubmit=async ev=>{
    ev.preventDefault()
    if(!busy&&person===p)await send(p,'review',{id:e.id,digest:e.digest})
  }
 }
 return {pane,act}
})()

