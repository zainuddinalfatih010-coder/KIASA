'use strict'
// Owner-run once per project. Creates the synthetic accounts and their document, or checks them.
// Passphrases come from the environment and are never printed. Rerunning never overwrites a case.
const {accounts,read}=require('./store.cjs')
const {provision}=require('./workflow.cjs')
const passwords=Object.fromEntries(accounts.map(a=>[a,process.env['KIASA_'+a.toUpperCase()]]))
const short=accounts.filter(a=>(passwords[a]||'').length<12)
async function run(){
 if(short.length)throw Error('Set 12+ character passphrases for '+short.map(a=>'KIASA_'+a.toUpperCase()).join(', '))
 const existed=!!await read()
 await provision(passwords)
 console.log(existed?'Demo case present, accounts match.':'Demo case and accounts created.','Revision',(await read()).data.rev)
}
run().catch(e=>{console.error('Seed failed ·',e.code||e.message);process.exitCode=1})
