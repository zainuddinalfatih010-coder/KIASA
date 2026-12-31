import sys,json,time,pathlib
import subprocess,base64,websocket,urllib.request,tempfile
profile=tempfile.TemporaryDirectory(dir='.local/integrated',ignore_cleanup_errors=True)
chrome=subprocess.Popen([r'C:\Program Files\Google\Chrome\Application\chrome.exe','--headless','--no-first-run','--disable-background-networking','--remote-debugging-port=0','--user-data-dir='+str(pathlib.Path(profile.name).resolve()),'about:blank'],stderr=subprocess.DEVNULL)
port=pathlib.Path(profile.name)/'DevToolsActivePort'
for _ in range(300):
 try:
  number=int(port.read_text().splitlines()[0])
  with urllib.request.urlopen(f'http://127.0.0.1:{number}/json/list',timeout=2) as response:
   page=next(tab for tab in json.load(response) if tab['type']=='page')
  w=websocket.create_connection(page['webSocketDebuggerUrl'],suppress_origin=True,timeout=35)
  break
 except (OSError,ValueError,IndexError,StopIteration):
  time.sleep(.1)
else:
 chrome.terminate()
 raise TimeoutError('Local Chrome did not expose its test page')
def call(method,**params):
 w.send(json.dumps(dict(id=1,method=method,params=params)))
 while True:
  r=json.loads(w.recv())
  if r.get('id'):return r['result']
def js(s):return call('Runtime.evaluate',expression=s,returnByValue=True)['result'].get('value')
def shot(path):pathlib.Path(path).write_bytes(base64.b64decode(call('Page.captureScreenshot')['data']))
def size(x,y):call('Emulation.setDeviceMetricsOverride',width=x,height=y,deviceScaleFactor=2 if x<500 else 1,mobile=False)
users=json.load(sys.stdin)
base='http://127.0.0.1:18761'
out=pathlib.Path('evidence/release/local')
out.mkdir(parents=True,exist_ok=True)
def snap(name):
 time.sleep(.6)
 shot(str(out/(name+'.png')))
def tap(x,y):
 for k in ['mousePressed','mouseReleased']:
  call('Input.dispatchMouseEvent',type=k,x=x,y=y,button='left',clickCount=1)
 time.sleep(.7)
def mobile():
 size(390,844)
 call('Page.navigate',url=base+'/mobile/')
 wait("!!document.querySelector('flutter-view')")
 press('Nama akun',limit=844)
 call('Input.insertText',text='sari')
 time.sleep(.3)
 press('Kata sandi',limit=844)
 call('Input.insertText',text=users['sari'])
 time.sleep(.3)
 press('Masuk',limit=844)
 wait("performance.getEntriesByType('resource').some(r=>r.name.endsWith('/login'))")
 time.sleep(1.25)
 dock('Kirana')
FIND='''(label=>{const all=[],walk=n=>{for(const e of n.querySelectorAll('*')){if(['FLT-SEMANTICS','INPUT','TEXTAREA'].includes(e.tagName))all.push(e);if(e.shadowRoot)walk(e.shadowRoot)}};walk(document)
const hit=all.filter(e=>(e.getAttribute('aria-label')||e.textContent||'').trim().startsWith(label)).map(e=>e.getBoundingClientRect()).filter(r=>r.width>0&&r.height>0).sort((a,b)=>a.width*a.height-b.width*b.height)[0]
return hit?[hit.left+hit.width/2,hit.top+hit.height/2]:null})'''
def press(label,x=None,limit=730):
 # Find a control by the name a screen reader hears, then use a real pointer.
 if not js("!!window.namesOn"):
  js("window.namesOn=true;(document.querySelector('flt-semantics-placeholder')||document.querySelector('flutter-view').shadowRoot?.querySelector('flt-semantics-placeholder')).click()")
  time.sleep(.5)
 for turn in range(40):
  spot=js(FIND+'('+json.dumps(label)+')')
  if spot and 0<spot[1]<limit:
   time.sleep(.35)
   spot=js(FIND+'('+json.dumps(label)+')') or spot
   return tap(x or spot[0],spot[1])
  if spot or turn>12:
   down=not spot or spot[1]>0
   call('Input.dispatchMouseEvent',type='mouseWheel',x=190,y=420,deltaX=0,deltaY=180 if down else -180)
  time.sleep(.25)
 snap('missing-control')
 raise AssertionError('No control named '+label)
DOCK={'Beranda':61,'Kalender':128,'Kirana':195,'Kesehatan':262,'Profil':329}
def dock(name):tap(DOCK[name],800)
def book(topic,title):
 # Search the book by its catalog number, then open the topic by name.
 press('Panduan Buku KIA')
 press('Cari topik',limit=844)
 call('Input.insertText',text=topic)
 time.sleep(.6)
 press(title,limit=844)
def wait(condition):
 for _ in range(250):
  if js(condition):return
  time.sleep(.1)
 raise AssertionError(condition)
def care(actor):
 size(1370,930)
 js("window.leavingCarePage=true")
 call('Page.navigate',url=base+'/')
 wait("!window.leavingCarePage && document.readyState==='complete' && typeof document.getElementById('auth')?.onsubmit==='function'")
 js("$('actor').value='"+actor+"';$('pass').focus()")
 call('Input.insertText',text=users[actor])
 js("$('auth').requestSubmit()")
 wait("document.querySelector('.action')!==null && person.actor==='"+actor+"'")
def question(text,name):
 press('Tanya',limit=844)
 time.sleep(.4)
 call('Input.insertText',text=text)
 time.sleep(.3)
 press('Kirim',limit=844)
 time.sleep(.7)
 snap(name)
def bottom():
 # Bring the end of the current page into view with a real wheel event.
 call('Input.dispatchMouseEvent',type='mouseWheel',x=190,y=420,deltaX=0,deltaY=3000)
 time.sleep(.7)
def click(key):
 query="document.querySelector('[data-do="+key+"]')"
 wait("!!"+query)
 js(query+".click()")
def reject_evidence():
 # Current clinician session, deliberately mismatched synthetic evidence.
 for entry,expected in [('person.records[0].id',409),('entry(person).id',403)]:
  if expected==403 and js("person.actor")!='ratih':continue
  if expected==409 and js("person.actor")!='mira':continue
  js("""window.statusCode=0; fetch('/change',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify({action:'verify',rev:person.rev,data:{entry:"""+entry+""",vitals:vitals(person)?.id??null,report:person.attendance.id,observations:detailsFor(person).map(r=>r.id)}})}).then(r=>window.statusCode=r.status)""")
  wait('window.statusCode==='+str(expected))
def register_flow():
 care('ratih')
 click('tab-4')
 js("""document.querySelector('[data-do="book:vaccines"]').click()""")
 wait("!!$('occurred')")
 js("""$('occurred').value='2021-01-06T10:12';const dose=$('K24-125-01-dose');dose.value='Polio tetes · 1';dose.dispatchEvent(new Event('change'));$('K24-125-01-sourceSlot').value='1';$('K24-125-01-batch').value='DEMO-ORAL'""")
 snap('vaccine-entry')
 js("dialog.querySelector('form').requestSubmit()")
 wait("person.entries.some(e=>e.area==='vaccines'&&!e.proof)")
 snap('child-log')
 wait("person.reviewCells.length===1")
 js("document.querySelector('[data-do^=cell]').click()")
 wait("!!dialog.querySelector('form input[type=checkbox]')")
 js("dialog.querySelector('input').click()")
 snap('cell-review')
 js("dialog.querySelector('form').requestSubmit()")
 wait("person.reviewCells.length===0")
 js("$('demo').click()")
 care('mira')
 click('tab-4')
 js("""document.querySelector('[data-do="proof:'+person.entries.find(e=>e.area==='vaccines'&&!e.proof).id+'"]').click()""")
 wait("!!dialog.querySelector('form input[type=checkbox]')")
 js("dialog.querySelector('form input[type=checkbox]').click()")
 snap('vaccine-review')
 js("dialog.querySelector('form').requestSubmit()")
 wait("person.entries.filter(e=>e.area==='vaccines').every(e=>e.proof)")
 js("document.querySelector('[data-do=\"proof:'+person.entries.find(e=>e.origin==='cell_review'&&!e.proof).id+'\"]').click()")
 wait("!!dialog.querySelector('form input[type=checkbox]')")
 js("dialog.querySelector('input').click();dialog.querySelector('form').requestSubmit()")
 wait("person.entries.filter(e=>e.origin==='cell_review').every(e=>e.proof)")
 mobile()
 dock('Kesehatan')
 press('Pilih profil',limit=844)
 press("Aruna",limit=844)
 snap('child-growth')
 press('Berat badan ·',x=100)
 snap('child-point')
 press('Care Passport')
 wait("performance.getEntriesByType('resource').some(r=>r.name.endsWith('/journal') && r.responseStatus===200)")
 snap('journal')
 press('Care Passport')
 press('Pantau bayi hari')
 press('Tinjau pilihan',limit=844)
 snap('passport')
 for _ in range(3):press('Kembali',limit=844)
 dock('Profil')
 book('K24-133-01','BB/U 0–2 tahun')
 snap('book-chart')
 print('Vaccine recorded and independently verified in Care Monitor',flush=True)
try:
 if '--registers' in sys.argv:
  register_flow()
  sys.exit(0)
 mobile()
 # Flutter release, 390 × 844. Exercise real controls with a pointer.
 # Kirana drafts by herself after sign-in. Nothing is approved without a press.
 time.sleep(2.2)
 snap('proposal')
 question('Berapa tekanan darah terakhirku?','answer')
 question('Aku pusing dan pandangan kabur','danger')
 press('Telepon ambulans 119')
 time.sleep(.6)
 snap('dialer')
 press('Kembali ke Kirana',limit=844)
 time.sleep(.5)
 press('Tutup jawaban')
 press('Tinjau & setujui')
 press('Saya sudah meninjau',x=37)
 snap('approval')
 press('Setujui ',limit=844)
 time.sleep(1.8)
 snap('active')
 press('Ada kendala')
 press('Kendaraan tidak tersedia',limit=844)
 time.sleep(.6)
 # The replacement plan appears without a press, once its steps have opened.
 time.sleep(2.2)
 snap('replan')
 press('Tinjau perubahan')
 press('Saya sudah meninjau',x=37)
 snap('comparison')
 press('Setujui ',limit=844)
 time.sleep(1.8)
 snap('adapted')
 press('Laporkan kehadiran')
 press('Saya sudah hadir',limit=844)
 time.sleep(.7)
 snap('reported')
 dock('Kesehatan')
 snap('health')
 press('Tekanan darah')
 snap('pressure')
 dock('Profil')
 snap('profile')
 press('Panduan Buku KIA')
 snap('book')
 press('Kembali',limit=844)
 book('K24-053-04','Perkembangan 2')
 snap('source')
 care('ratih')
 snap('monitor')
 click('record')
 js("$('anc-height').value='158';$('anc-fundus').value='23';$('anc-presentation').value='Simulasi';$('anc-weight').value='58.9';$('anc-arm').value='25';$('anc-fetus').value='1';$('anc-heartRate').value='140';$('anc-hb').value='12.1';$('anc-protein').value='Negatif';$('anc-service10').value='done';$('anc-service10_administered').value='2026-12-17T09:10';$('anc-service10_detail').value='Simulasi';$('anc-hb_specimen').value='2026-12-17T08:35';$('anc-hb_batch').value='DEMO-HB';$('anc-hb_followUp').value='Simulasi';for(const name of ['hb','protein','service10'])$('anc-'+name).dispatchEvent(new Event('input'));$('anc-hb').closest('details').open=true;$('extra-hb').open=true")
 snap('anc-entry')
 js("$('actual').value='09:12';$('sys').value='116';$('dia').value='74';dialog.querySelector('form').requestSubmit()")
 wait('!!entry(person)')
 reject_evidence()
 js("$('demo').click()")
 care('mira')
 reject_evidence()
 js("""window.statusCode=0; fetch('/change',{method:'POST',headers:{'Content-Type':'application/json',Authorization:'Bearer '+token},body:JSON.stringify({action:'verify',rev:person.rev,data:{entry:entry(person).id,vitals:vitals(person).id,report:person.attendance.id,observations:detailsFor(person).slice(1).map(r=>r.id)}})}).then(r=>window.statusCode=r.status)""")
 wait('window.statusCode===409')
 click('verify')
 # The visit keeps its own date, past the sample day.
 wait("dialog.innerText.includes('17/12/2026, 09.12')")
 js("dialog.querySelector('input').click()")
 snap('evidence')
 js("dialog.querySelector('form').requestSubmit()")
 wait('person.done===true')
 snap('verified')
 mobile()
 snap('complete')
 dock('Kesehatan')
 snap('vitals')
 press('Hemoglobin')
 snap('labs')
 dock('Profil')
 book('K24-033-03','Pernyataan ren')
 snap('family-form')
 press('Bersedia menggunakan KB')
 press('Belum tahu',limit=844)
 snap('family-choice')
 press('Simpan laporan')
 time.sleep(.7)
 snap('family-saved')
 print('Two Flutter approvals, report, Care Monitor entry, three evidence denials and independent verification',flush=True)
except Exception:
 shot('.local/integrated/failure.png')
 raise
finally:
 call('Browser.close')
 chrome.wait(timeout=10)
 profile.cleanup()
