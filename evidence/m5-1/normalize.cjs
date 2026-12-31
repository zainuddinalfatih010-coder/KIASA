function sanitize(d){
 const parts=d.candidates?.[0]?.content?.parts
 if(d.candidates?.length!==1||d.candidates[0].finishReason!=='STOP'||parts?.length!==1)return {blocked:'finish_or_parts',count:parts?.length||0}
 const part=parts[0]
 if(Object.keys(part).every(k=>['text','thoughtSignature'].includes(k))&&['KLARIFIKASI','TOLAK'].includes(part.text?.trim()))return {stop:part.text.trim()}
 const f=part.functionCall
 if(!f||Object.keys(part).some(k=>!['functionCall','thoughtSignature'].includes(k))||Object.keys(f).some(k=>!['name','args','id'].includes(k)))return {blocked:'unexpected_content'}
 if(f.name!=='propose_logistics'||!f.args||Object.keys(f.args).some(k=>!['mother','family','reminder'].includes(k))||Object.values(f.args).some(x=>typeof x!=='string'||!/^[a-z_]{1,35}$/.test(x)))return {blocked:'invalid_function'}
 return {message:{role:'assistant',tool_calls:[{function:{name:f.name,arguments:f.args}}]}}
}
module.exports=sanitize
