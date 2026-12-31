'use strict'
// Kirana drafting loop. The model may read three narrow projections and then propose logistics.
// It holds no credentials, no session and no write path. The caller validates every proposal.
const normalize=require('../evidence/m5-1/normalize.cjs')
const model='gemini-3.5-flash-lite'
// Each transport takes the same conversation and answers in one shape, so every check below applies to both.
const gemini={model,
 url:'https://generativelanguage.googleapis.com/v1beta/models/'+model+':generateContent',
 headers:key=>({'x-goog-api-key':key}),
 body:contents=>({systemInstruction:{parts:[{text:instruction}]},contents,
  tools:[{functionDeclarations:declarations}],
  toolConfig:{functionCallingConfig:{mode:'ANY'}},
  generationConfig:{temperature:0.1,maxOutputTokens:512}}),
 read:body=>body}
/** Workers AI speaks the OpenAI chat shape. The account only fills the address. */
const cloudflare=account=>({model:'gemma-4-26b-a4b-it',
 url:'https://api.cloudflare.com/client/v4/accounts/'+account+'/ai/v1/chat/completions',
 headers:key=>({authorization:'Bearer '+key}),
 body:contents=>({model:'@cf/google/gemma-4-26b-a4b-it',temperature:0.1,max_completion_tokens:1024,stream:false,
  chat_template_kwargs:{enable_thinking:false},tool_choice:'required',
  tools:declarations.map(({name,description,parametersJsonSchema})=>({type:'function',function:{name,description,
   parameters:parametersJsonSchema||{type:'object',additionalProperties:false,properties:{}}}})),
  messages:[{role:'system',content:instruction},...contents.flatMap(c=>c.parts[0].functionResponse
   ?c.parts.map(({functionResponse:f})=>({role:'tool',tool_call_id:f.id,content:JSON.stringify(f.response.result)}))
   :c.role==='model'?[{role:'assistant',content:null,tool_calls:c.parts.map(({functionCall:f})=>({id:f.id,type:'function',function:{name:f.name,arguments:JSON.stringify(f.args)}}))}]
   :[{role:'user',content:c.parts[0].text}])]}),
 read(body){
  const choice=body?.choices?.length===1?body.choices[0]:null,m=choice?.message
  if(!m||!['tool_calls','stop'].includes(choice.finish_reason))return null
  const parts=typeof m.content==='string'&&m.content.trim()?[{text:m.content}]:[]
  for(const t of m.tool_calls||[]){
   if(typeof t?.id!=='string'||!t.id)return null
   let args
   try{args=JSON.parse(t.function.arguments||'{}')}catch{return null}
   if(!args||typeof args!=='object'||Array.isArray(args))return null
   parts.push({functionCall:{id:t.id,name:t.function.name,args}})
  }
  return parts.length?{candidates:[{finishReason:'STOP',content:{role:'model',parts}}]}:null
 }})
const scenarios={
 together:'Siapkan kontrol yang sudah terjadwal bersama pendamping.',
 alone:'Siapkan kontrol yang sudah terjadwal tanpa pendamping.'
}
const readers={
 read_appointment:d=>({waktu:d.order.visit,fasilitas:d.order.site,versiInstruksi:d.order.version,bisaDiubah:false}),
 read_permissions:(d,scenario)=>({pendampingDipilih:scenario==='together',izinPendamping:scenario==='together'&&d.family===true}),
 read_preparation:d=>({
  rencanaDisetujui:d.receipts.length?{tugas:d.tasks.map(t=>({pemilik:t.owner==='sari'?'ibu':'pendamping',tindakan:t.action})),pengingat:d.reminder?.at??null}:null,
  kendala:d.obstacle?.pending?({ride:'kendaraan_batal_tanpa_pengganti',time:'pengingat_malam_bentrok'})[d.obstacle.reason]:null})
}
const names=Object.keys(readers)
const descriptions={
 read_appointment:'Baca waktu, tempat dan versi instruksi kontrol yang sudah ada. Hanya baca.',
 read_permissions:'Baca pilihan ibu dan izin efektif pendamping. Hanya baca.',
 read_preparation:'Baca rencana yang sudah disetujui dan kendala terbaru. Hanya baca.'
}
const declarations=[
 ...names.map(name=>({name,description:descriptions[name]})),
 {name:'propose_logistics',description:'Usulkan persiapan untuk ditinjau ibu. Tidak menjalankan apa pun.',parametersJsonSchema:{
  type:'object',additionalProperties:false,required:['mother','family','reminder'],properties:{
   mother:{type:'string',enum:['confirm_time','confirm_and_ask_transport']},
   family:{type:'string',enum:['check_ride','check_alternative','none']},
   reminder:{type:'string',enum:['evening','early']}}}}
]
const instruction=`Kamu Kirana, penyusun persiapan administratif untuk satu kontrol yang sudah terjadwal.
Pecah tujuan menjadi tiga bagian: perjalanan, pendamping dan pengingat.
Langkah 1: panggil read_appointment, read_permissions dan read_preparation bersamaan dalam satu giliran.
Langkah 2: setelah ketiga hasil diterima, panggil propose_logistics tepat satu kali. Jangan menulis narasi.
Kebijakan:
- Tanpa kendala: mother confirm_time, family check_ride, reminder evening.
- kendaraan_batal_tanpa_pengganti: mother confirm_and_ask_transport, family check_alternative, reminder early.
- pengingat_malam_bentrok: mother confirm_time, family check_ride, reminder early.
- Bila izinPendamping false, family selalu none.
Jangan mengubah instruksi, janji atau layanan. Jangan memberi saran klinis. Kamu hanya mengusulkan.`
// Three turns of conversation. One stalled call may be asked again, so a draft never makes more than four calls.
const limits={rounds:3,callMs:9000,totalMs:20000}
const options=declarations.at(-1).parametersJsonSchema.properties
// Only the fixed choices are kept from a refused proposal. Anything else a model wrote is not stored.
const redact=args=>Object.fromEntries(Object.keys(options).map(k=>[k,options[k].enum.includes(args[k])?args[k]:'di_luar_pilihan']))
const correction='Usulan ditolak karena tidak sesuai kebijakan. Tidak ada yang dijalankan. Periksa lagi kendala dan izinPendamping dari hasil baca, lalu panggil propose_logistics satu kali lagi.'
// Rule-based fallback performs the same reads so both paths show the same permitted inputs.
const trace=(d,scenario)=>names.map(tool=>({tool,result:readers[tool](d,scenario)}))

function reads(parts,seen){
 const calls=parts.map(p=>p.functionCall)
 if(!calls.length||calls.some(f=>!f||!names.includes(f.name)))return null
 if(calls.some(f=>f.args&&Object.keys(f.args).length))return null
 const asked=calls.map(f=>f.name)
 return new Set(asked).size===asked.length&&!asked.some(n=>seen.has(n))?calls:null
}
/** The caller's review names the reason a proposal is refused, or null. The model may correct itself once and is reviewed again.
 * @returns {{failure:string}|{output:object}} plus calls, ms, steps, refused proposals and stalled calls for the review record. */
async function draft(d,scenario,{key,spend,via=gemini,review=()=>null,fetcher=fetch}){
 const started=Date.now(),steps=[],seen=new Set()
 const refused=[]
 let calls=0,rounds=0,stalled=0
 const done=o=>({...o,calls,ms:Date.now()-started,steps,refused,stalled})
 if(!key)return done({failure:'unavailable'})
 const contents=[{role:'user',parts:[{text:scenarios[scenario]}]}]
 while(rounds<limits.rounds){
  const left=limits.totalMs-(Date.now()-started)
  if(left<=0)return done({failure:'timeout'})
  if(!await spend())return done({failure:'429'})
  calls++
  let body
  try{
   const r=await fetcher(via.url,{
    method:'POST',redirect:'error',signal:AbortSignal.timeout(Math.min(limits.callMs,left)),
    headers:{'content-type':'application/json',...via.headers(key)},
    body:JSON.stringify(via.body(contents))})
   if(!r.ok)return done({failure:r.status===429?'429':'503'})
   body=via.read(await r.json())
  }catch(e){
   if(e?.name!=='TimeoutError'&&e?.name!=='AbortError')return done({failure:'503'})
   if(stalled++)return done({failure:'timeout'})
   continue
  }
  rounds++
  const candidate=body?.candidates?.length===1?body.candidates[0]:null
  const parts=candidate?.content?.parts
  if(!Array.isArray(parts))return done({failure:'invalid_output',check:'envelope'})
  const asked=reads(parts,seen)
  if(asked){
   contents.push({role:'model',parts})
   contents.push({role:'user',parts:asked.map(f=>{
    const result=readers[f.name](d,scenario)
    seen.add(f.name);steps.push({tool:f.name,result})
    return {functionResponse:{name:f.name,...(f.id?{id:f.id}:{}),response:{result}}}
   })})
   continue
  }
  const {message}=normalize(body)
  if(!message)return done({failure:'invalid_output',check:'unknown_tool'})
  // A proposal made before reading every permitted record is a guess.
  if(seen.size!==names.length)return done({failure:'invalid_output',check:'unread'})
  const reason=review(message)
  if(!reason)return done({output:message})
  const args=message.tool_calls[0].function.arguments,asking=parts[0].functionCall
  refused.push({reason,proposal:redact(args)})
  if(refused.length>1||rounds>=limits.rounds)return done({failure:'invalid_output',check:reason})
  contents.push({role:'model',parts})
  contents.push({role:'user',parts:[{functionResponse:{name:asking.name,...(asking.id?{id:asking.id}:{}),response:{result:{ditolak:correction}}}}]})
 }
 return done({failure:'invalid_output',check:'rounds'})
}
module.exports={model,gemini,cloudflare,scenarios,draft,trace,limits,names}
