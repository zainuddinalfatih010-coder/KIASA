'use strict'
const assert=require('node:assert/strict')
const {observations,familyRow}=require('./recording.cjs')
const catalog=require('../.local/integrated/catalog.json')
const source=new Map(catalog.map(g=>[g.id,g]))
const visit={subject:'P-02',payload:{event:'ANC17',actual:'2026-12-17T09:12:00+07:00'}}
for(const bad of [{},{heartRate:1},{fetus:1},{fetus:1.4,presentation:'x'},{weight:-1},{height:'1'},{arm:null},{hb:{unit:'x'}},{protein:' '},{service1:'verified'},{service11:'done'},{diagnosis:'x'},{provider:'mira'},{encounter:'X'}]){
 assert.throws(()=>observations(bad,visit,source),{code:422})
}
const context={asOf:'2026-12-14',subjects:[{id:'M-01'}]}
const group=source.get('K24-091-01')
assert.deepEqual(familyRow(group,'M-01',{place:'1'},context).sourceRow.responses,[{item:'place',mode:'single',answers:['1']}])
for(const bad of [{place:'2'},{place:'1',closet:'no'},{place:['1']},{place:'toString'}]){
 assert.throws(()=>familyRow(group,'M-01',bad,context),{code:422})
}
for(const g of catalog.filter(g=>g.form)){
 assert.ok(g.gates==='-'||['Identity','Registry','BirthPlan','Contacts'].includes(g.kind)||['K24-127-02','K24-040-02','K24-046-01','K24-047-02'].includes(g.id))
 assert.equal(new Set(g.form.fields.map(f=>f.key)).size,g.form.fields.length)
 assert.throws(()=>familyRow(g,g.form.subjects[0],{},context),{code:422})
}
for(const bad of [{hb_batch:'B'},{hb:1,hb_specimen:'2026-02-29T07:00'},{hb:1,hb_specimen:'2026-12-17T09:13'},
 {service1:'unknown',service1_administered:'2026-12-17T09:00'},{protein:'A',hb_followUp:'B'}]){
 assert.throws(()=>observations(bad,visit,source),{code:422})
}
const labs=observations({hb:12.1,hb_batch:'TEST',protein:'A',protein_specimen:'2026-12-17T09:00'},visit,source)
assert.equal(labs[0].payload.specimen,undefined)
assert.equal(labs[1].payload.batch,undefined)
assert.equal(labs[1].payload.specimen,'2026-12-17T09:00:00+07:00')
console.log('PASS 19 malformed ANC inputs, sanitation branches and all family schemas')
