'use strict'
// First data: what the mother enters herself, who may read it, and what stays with the facility.
delete process.env.GEMINI_API_KEY
process.env.KIASA_DEMO_RESET='1'
const assert=require('node:assert/strict')
const {randomUUID}=require('node:crypto')
const {accounts,guestCase,read}=require('./store.cjs')
const start=require('./server.cjs')
const passwords=Object.fromEntries(accounts.map(a=>[a,randomUUID()]))
const base='http://127.0.0.1:18761'
let checks=0
const same=(a,b,m)=>{assert.deepEqual(a,b,m);checks++}
class Client{
 constructor(actor,into){this.actor=actor;this.into=into}
 async call(route,body,status=200){
  const r=await fetch(base+'/'+route,{method:'POST',headers:{'content-type':'application/json',authorization:'Bearer '+this.token},body:JSON.stringify(body)})
  same(r.status,status,this.actor+' '+(body.action||route));return r.json()
 }
 async login(status=200){const r=await this.call('login',{actor:this.actor,password:passwords[this.actor],...(this.into?{case:this.into}:{}),...(this.key?{key:this.key}:{}),...this.extra},status);if(status===200){this.token=r.token;this.key=r.key;this.view=r.data}}
 async poll(status=200){const r=await this.call('state',{},status);if(status===200)this.view=r;return r}
 async act(action,data=null,status=200){const r=await this.call('change',{action,data,rev:this.view.rev},status);if(status===200)this.view=r;return r}
}
const at='2026-12-14T09:30:00+07:00'
async function run(){
 const server=await start(passwords)
 try{
  const sari=new Client('sari'),other=new Client('ratih'),baru=new Client('baru')
  const ratih=new Client('ratih','baru'),mira=new Client('mira','baru'),dimas=new Client('dimas','baru')
  const own=id=>baru.view.subjects.find(s=>s.id===id)
  // Sari's case has facility data. Nothing in it is hers to rewrite here.
  await sari.login();await other.login()
  const before=(await read()).data
  await sari.act('household',{pregnancy:null,children:[{name:'Bima',born:'2024-11-02'}]},403)
  await other.act('household',{pregnancy:null,children:[]},403)
  // Asking for the other document does not open it.
  const nosy=new Client('sari','baru');await nosy.login();same(nosy.view.own,undefined)
  // The new mother starts empty. Nothing is shared and nothing can be written before the first data.
  await baru.login()
  same([baru.view.start,baru.view.own,baru.view.order,baru.view.week,baru.view.consent,baru.view.family,baru.view.name],[true,true,null,null,false,false,'Ibu baru'])
  same([baru.view.records.length,baru.view.history.length,baru.view.entries.length,baru.view.subjects.length],[0,0,0,1])
  await ratih.login(403);await dimas.login(403)
  await baru.act('draft',{scenario:'alone'},409);await baru.act('consent',{key:'consent',enabled:true},409)
  const due=d=>({pregnancy:{basis:'due',due:d},children:[]}),age=(weeks,days,on)=>({pregnancy:{basis:'age',weeks,days,on},children:[]})
  const child=(name,born)=>({pregnancy:null,children:[{name,born}]})
  for(const bad of [{pregnancy:null,children:[]},due('2027-09-21'),due('2026-11-15'),due('2027-02-30'),due(5),age(41,0,'2026-12-14'),age(40,0,'2026-12-13'),
   age(12,7,'2026-12-14'),age(12,0,'2026-12-15'),age(12,0,'2026-11-15'),{pregnancy:{basis:'unknown',weeks:3},children:[]},
   child('','2024-01-01'),child(' Bima','2024-01-01'),child('<b>','2024-01-01'),child('Bima','2026-12-15'),child('Bima','2005-01-01'),
   {pregnancy:null,children:Array.from({length:7},()=>({name:'Bima',born:'2024-01-01'}))},{...child('Bima','2024-01-01'),verified:true}])
   await baru.act('household',bad,422)
  const ownCase=guestCase(baru.key);same((await read(ownCase)).data.start,true)
  await baru.act('household',{pregnancy:{basis:'unknown'},children:[]})
  same([baru.view.start,baru.view.week,own('P-02').datedDays],[undefined,null,null])
  // A week cannot be claimed while the age is unknown.
  const week={subject:'P-02',component:'K24-013-01',payload:{axis:10,item:'movement',answer:'yes'}}
  const form=(await (await fetch(base+'/catalog')).json()).find(c=>c.kind==='Week'&&c.entry&&c.first<=10&&c.last>=10)
  Object.assign(week,{component:form.id});week.payload.item=form.entry.items[0].id
  await baru.act('record',week,422)
  await baru.act('household',age(12,2,'2026-12-10'));same([baru.view.week,baru.view.days],[12,6])
  await baru.act('household',due('2026-12-09'));same([baru.view.week,baru.view.days],[40,5])
  await baru.act('household',{...due('2027-04-02'),children:[{name:'Aruna',born:'2020-12-01'},{name:'Raka',born:'2026-12-02'}]})
  same([baru.view.week,baru.view.days,own('C-01').name,own('C-02').name],[24,3,'Aruna','Raka'])
  // Pressed twice: the second request carries an old revision and adds nothing.
  const rev=baru.view.rev;baru.view.rev--
  await baru.act('household',{...due('2027-04-02'),children:[{name:'Aruna',born:'2020-12-01'},{name:'Raka',born:'2026-12-02'}]},409)
  baru.view.rev=rev;same((await read(ownCase)).data.subjects.length,4)
  const mark=(await read(ownCase)).data.events.filter(e=>e.kind==='household').at(-1)
  same([mark.by,mark.subject,typeof mark.at],['sari','M-01','string'])
  await baru.act('record',week)
  // Areas that need a first pregnancy do not exist here.
  same([baru.view.registerAreas.birth,baru.view.registerAreas.growth[2].startsWith('Aruna, Raka')],[undefined,true])
  await baru.act('draft',{scenario:'alone'},409)
  await baru.act('permission',{key:'birth',enabled:true},403)
  // Permissions decide who reads the new data.
  await baru.act('consent',{key:'consent',enabled:true})
  await ratih.login();await dimas.login(403)
  same([ratih.view.order,ratih.view.history.length,ratih.view.start,ratih.view.subjects],[null,0,undefined,undefined])
  same(ratih.view.people.map(p=>[p.id,p.due,p.name]),[['P-02','2027-04-02',undefined]])
  same(ratih.view.events.some(e=>e.kind==='household'),false)
  await ratih.act('household',due('2027-04-03'),403);await ratih.act('follow','confirm',403)
  await baru.act('consent',{key:'family',enabled:true})
  await dimas.login();same(dimas.view,{rev:dimas.view.rev,actor:'dimas',task:null,reported:false})
  await baru.act('permission',{key:'growth',enabled:true});await ratih.login()
  same(ratih.view.people.map(p=>p.name),[undefined,'Aruna','Raka'])
  // One permission about children covers each child, with records kept apart.
  await mira.login()
  const weigh=(subject,ageMonths,measure)=>({area:'growth',subject,actual:at,rows:[{component:'K24-127-01',values:{ageMonths,metric:'BB/U',recordedCategory:'Simulasi',measure}}]})
  await ratih.act('register',weigh('C-03','24',11),403);await ratih.act('register',weigh('P-02','24',11),403)
  await ratih.act('register',weigh('C-01','60',19.4));await mira.poll()
  await mira.act('review',(({id,digest})=>({id,digest}))(mira.view.entries[0]))
  await baru.poll()
  const pair=[{id:'C-01',name:'Aruna',born:'2020-12-01'},{id:'C-02',name:'Raka',born:'2026-12-02'}]
  await baru.act('household',{...due('2027-04-02'),children:[{...pair[0],born:'2020-12-02'},pair[1]]},409)
  await baru.act('household',{...due('2027-04-02'),children:[pair[1]]},409)
  await baru.act('household',{...due('2027-04-02'),children:[{...pair[0],name:'Aruna Putri'},pair[1]]})
  // Written on the sample day, whatever the real date is.
  same((await baru.call('journal',{subject:'C-01',rev:baru.view.rev})).events.map(e=>e.date),[baru.view.asOf])
  same((await baru.call('privacy',{rev:baru.view.rev})).access.length>0,true)
  await baru.act('consent',{key:'consent',enabled:false});await ratih.poll(403)
  // The sign-in limit counts per minute.
  await new Promise(r=>setTimeout(r,60050-Date.now()%60000))
  // Visitors at the same time never meet, and only the key opens a file again.
  const guest=new Client('baru');await guest.login()
  same([guest.view.start,guest.key===baru.key,/^[a-f0-9]{32}$/.test(guest.key)],[true,false,true])
  await guest.act('household',child('Bima','2024-01-01'));await baru.poll()
  same(baru.view.subjects.some(p=>p.name==='Bima'),false)
  const again=new Client('baru');again.key=baru.key;await again.login();same(again.view.subjects,baru.view.subjects)
  for(const key of ['0'.repeat(32),'../P-02','P-02',5,null,[baru.key]])same(guestCase(key)===null||(await read(guestCase(key)))===null,true)
  const odd=new Client('baru');odd.key='../P-02';await odd.login();same([odd.view.own,odd.view.start],[true,true])
  // No password is asked here, so none may be skipped anywhere else, and a key opens nothing but its own file.
  for(const [actor,extra] of [['sari',{}],['sari',{key:baru.key,password:''}],['ratih',{case:'baru'}],['mira',{key:baru.key}],['dimas',{case:'baru',key:baru.key}],['lina',{password:null}]])
   same((await fetch(base+'/login',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({actor,...extra})})).status,401,actor)
  // The clinic opens the file that was shared last, and closes with its permission.
  await ratih.login(403);await guest.act('consent',{key:'consent',enabled:true});await ratih.login();same(ratih.view.people.map(p=>p.id).includes('C-01'),false)
  await guest.act('consent',{key:'consent',enabled:false});await ratih.poll(403)
  // Emptying it for the next visitor leaves Sari's document exactly as it was.
  await baru.act('reset')
  same([baru.view.start,baru.view.subjects.length,baru.view.records.length,baru.view.entries.length],[true,1,0,0])
  same((await read()).data,before)
  await sari.act('draft',{scenario:'together'});same(!!sari.view.pending,true)
  // A private copy of Sari's case. Two visitors run it side by side, and the real one never moves.
  await new Promise(r=>setTimeout(r,60050-Date.now()%60000))
  const main=(await read()).data
  const one=new Client('contoh'),two=new Client('contoh');await one.login();await two.login()
  same([one.view.name,one.view.week,one.view.own,one.view.start,one.view.pending,one.view.receipts.length],['Sari Lestari',24,undefined,undefined,null,0])
  same([/^[2-9A-HJ-NP-Z]{8}$/.test(one.view.code),one.view.code===two.view.code,one.key===two.key],[true,false,false])
  same(guestCase(one.key,'contoh')!==guestCase(one.key),true);same(guestCase(one.key,'sari'),null)
  await one.act('draft',{scenario:'alone'});same([one.view.pending.plan.mode,one.view.pending.plan.calls],['rules',0])
  const plan=one.view.pending;await two.act('approve',plan,409)
  await one.act('approve',plan);await one.act('attended');await two.poll();same([two.view.receipts.length,two.view.attendance],[0,null])
  // The clinic needs its password and the code. The code alone, a wrong one or another role opens nothing.
  const doctor=new Client('ratih'),nurse=new Client('mira'),helper=new Client('dimas'),lost=new Client('mira')
  doctor.extra=nurse.extra=helper.extra={code:one.view.code};lost.extra={code:'22222222'}
  for(const extra of [{},{password:''},{password:randomUUID()}])
   same((await fetch(base+'/login',{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify({actor:'ratih',code:one.view.code,...extra})})).status,401)
  await lost.login(403);lost.extra={code:'../P-02'};await lost.login(403);lost.extra={code:null};await lost.login(403)
  await doctor.login();await nurse.login();same([doctor.view.receipts.length,doctor.view.code,nurse.view.code],[1,undefined,undefined])
  // A helper keeps his own shared case, whatever code he names.
  await helper.login();same(helper.view.task,null)
  // Without a password, only the key of a copy shows it as Dimas, and only his own task.
  const mate=new Client('contoh');mate.key=one.key;mate.extra={as:'dimas'};await mate.login()
  same([mate.key===one.key,mate.view.actor,Object.keys(mate.view).sort().join()],[true,'dimas','actor,reported,rev,task'])
  await mate.act('consent',{key:'consent',enabled:false},403);await mate.act('approve',plan,403)
  for(const route of ['journal','passport','privacy'])await mate.call(route,{rev:mate.view.rev,subject:'P-02'},403)
  for(const as of ['ratih','mira','lina']){const no=new Client('contoh');no.key=one.key;no.extra={as};await no.login();same(no.view.actor,'sari')}
  await doctor.act('record',{visit:{subject:'P-02',component:'K24-096-01',payload:{event:'ANC17',slot:'synthetic',actual:'2026-12-17T09:12:00+07:00',site:'Melati',provider:'ratih'}},pressure:null})
  await nurse.poll();const proof={entry:nurse.view.records.find(r=>r.component==='K24-096-01').id,report:nurse.view.attendance.id,vitals:null}
  await doctor.act('verify',proof,403);await nurse.act('verify',proof);await one.poll();same(one.view.verifications.length,1)
  await one.act('consent',{key:'consent',enabled:false});await doctor.poll(403);await nurse.poll(403)
  // The code survives a reset, and the slot of the new mother is not taken by a copy.
  const code=one.view.code;await one.act('reset');same([one.view.code,one.view.receipts.length,one.view.consent],[code,0,true])
  await one.act('consent',{key:'consent',enabled:false});await one.act('consent',{key:'consent',enabled:true})
  same(await require('./store.cjs').shared.get(),guestCase(guest.key))
  await two.poll();same([two.view.receipts.length,two.view.records.length],[0,0])
  same((await read()).data,main)
  // A clinic books the first visit of a new mother, and the same plan, approval and verification follow.
  await new Promise(r=>setTimeout(r,60050-Date.now()%60000))
  const ibu=new Client('baru'),dr=new Client('ratih'),bidan=new Client('mira')
  await ibu.login();same(/^[2-9A-HJ-NP-Z]{8}$/.test(ibu.view.code),true)
  await ibu.act('household',child('Bima','2024-01-01'));await ibu.act('consent',{key:'consent',enabled:true})
  dr.extra=bidan.extra={code:ibu.view.code};await dr.login();await bidan.login()
  const when=(date='2027-01-05',time='10:30')=>({date,time})
  // Without a pregnancy there is nothing to book.
  await dr.act('schedule',when(),403)
  await ibu.act('household',{pregnancy:{basis:'unknown'},children:[{id:'C-01',name:'Bima',born:'2024-01-01'}]});await dr.poll();await bidan.poll()
  await ibu.act('draft',{scenario:'alone'},409)
  await ibu.act('schedule',when(),403);await bidan.act('schedule',when(),403);await doctor.login();await doctor.act('schedule',when(),403)
  for(const bad of [null,{},{date:'2027-01-05'},{...when(),site:'Lain'},when('2026-12-14'),when('2026-12-15'),when('2027-03-15'),when('2027-02-30'),when('5 Jan'),when(5),
   when('2027-01-05','24:00'),when('2027-01-05','9:00'),when('2027-01-05',null)])await dr.act('schedule',bad,422)
  same((await read(guestCase(ibu.key))).data.order,null)
  await dr.act('schedule',when())
  same([dr.view.order.visit,dr.view.order.version,dr.view.order.author,dr.view.versions.length],['2027-01-05T10:30:00+07:00',1,'ratih',1])
  await dr.act('schedule',when(),422)
  // A correction before approval voids the draft that named the old time.
  await ibu.poll();await ibu.act('draft',{scenario:'alone'});const early=ibu.view.pending
  same([early.plan.order.visit,early.plan.schedule.at,early.plan.mode,early.plan.steps[0].result.waktu],
   ['2027-01-05T10:30:00+07:00','2027-01-04T20:00:00+07:00','rules','2027-01-05T10:30:00+07:00'])
  await dr.poll();await dr.act('schedule',when('2027-01-01','08:15'));await ibu.poll()
  same([ibu.view.pending,ibu.view.order.version,ibu.view.versions.length],[null,2,2]);await ibu.act('approve',early,409)
  await ibu.act('household',{pregnancy:null,children:[{id:'C-01',name:'Bima',born:'2024-01-01'}]},409)
  await ibu.act('draft',{scenario:'together'},409);await ibu.act('draft',{scenario:'alone'})
  same([ibu.view.tasks.length,ibu.view.reminder],[0,null])
  await ibu.act('approve',ibu.view.pending);same([ibu.view.tasks.length,ibu.view.reminder.at],[1,'2026-12-31T20:00:00+07:00'])
  await dr.poll();await dr.act('schedule',when('2027-01-08'),409)
  await ibu.act('obstacle','time');await ibu.act('draft');same(ibu.view.pending.plan.schedule.at,'2026-12-31T08:00:00+07:00')
  await ibu.act('approve',ibu.view.pending);await ibu.act('attended');await dr.poll()
  const seen=(event,actual)=>({visit:{subject:'P-02',component:'K24-096-01',payload:{event,slot:'synthetic',actual,site:'Melati',provider:'ratih'}},pressure:{systolic:112,diastolic:72,unit:'mmHg'}})
  await dr.act('record',seen('ANC17','2026-12-17T09:12:00+07:00'),422);await dr.act('record',seen('ANC01','2027-01-02T08:20:00+07:00'),422)
  await dr.act('record',seen('ANC01','2027-01-01T08:20:00+07:00'));await bidan.poll()
  const row=c=>bidan.view.records.find(r=>r.component===c).id
  await bidan.act('verify',{entry:row('K24-096-01'),report:bidan.view.attendance.id,vitals:row('K24-096-02')});await ibu.poll()
  same([ibu.view.verifications.length,(await ibu.call('journal',{subject:'P-02',rev:ibu.view.rev})).events.filter(e=>e.date==='2027-01-01'&&e.proof==='mira').length],[1,2])
  await ibu.act('consent',{key:'consent',enabled:false});await dr.poll(403)
  await ibu.act('reset');same([ibu.view.order,ibu.view.start,ibu.view.versions.length],[null,true,0])
  same((await read()).data,main)
  console.log('PASS',checks,'household checks')
 }finally{server.closeAllConnections();await new Promise(r=>server.close(r))}
}
run().catch(e=>{console.error(e.message,e.stack.split('\n').filter(s=>s.includes('.cjs:')).slice(0,3).join('\n'));process.exitCode=1})
