// Fayl xizmati: ruxsatni baza (polyglot_api) tekshiradi, bu yer faqat qisqa muddatli havola beradi. Bucketlar yopiq.
const U=Deno.env.get('SUPABASE_URL')!,K=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;
const C={'access-control-allow-origin':'*','access-control-allow-headers':'content-type,apikey,authorization','access-control-allow-methods':'POST','cache-control':'no-store'};
const out=(o:unknown,s=200)=>new Response(JSON.stringify(o),{status:s,headers:{...C,'content-type':'application/json'}});
const call=(p:string,b:unknown,method='POST')=>fetch(U+p,{method,headers:{apikey:K,authorization:'Bearer '+K,'content-type':'application/json'},body:JSON.stringify(b)});
async function store(p:string,b:unknown){const r=await call('/storage/v1'+p,b);const j=await r.json();if(!r.ok){console.error('storage',r.status,j.message);throw new Error('storage')}return j}
async function gc(){try{const l=await(await call('/rest/v1/rpc/polyglot_files_gc',{})).json();if(!Array.isArray(l)||!l.length)return;const done:string[]=[];
 for(const b of new Set<string>(l.map((f:any)=>f.bucket))){const a=l.filter((f:any)=>f.bucket===b);if((await call('/storage/v1/object/'+b,{prefixes:a.map((f:any)=>f.path)},'DELETE')).ok)done.push(...a.map((f:any)=>f.id))}
 if(done.length)await call('/rest/v1/rpc/polyglot_files_gc',{p_done:done})}catch(e){console.error('gc',e)}}
Deno.serve(async q=>{if(q.method==='OPTIONS')return new Response(null,{headers:C});if(q.method!=='POST')return out({error:'Topilmadi'},404);
 try{const b=await q.json(),up=b.op==='up';
  const r=await call('/rest/v1/rpc/polyglot_api',{p_token:String(b.token||''),p_op:up?'newFile':'getFile',p_data:up?{name:b.name,size:b.size,kind:b.kind}:{id:b.id}}),j=await r.json();
  if(!r.ok)return out({error:j.code==='P0001'?j.message:'Serverda xatolik. Qayta urinib ko‘ring.'},400);if(j.error)return out({error:j.error});
  const f=j.result,p=f.bucket+'/'+f.path;
  if(up){const s=await store('/object/upload/sign/'+p,{});(globalThis as any).EdgeRuntime?.waitUntil(gc());return out({id:f.id,mime:f.mime,url:U+'/storage/v1'+s.url})}
  const s=await store('/object/sign/'+p,{expiresIn:3600}),url=U+'/storage/v1'+s.signedURL;return out({name:f.name,mime:f.mime,url,dl:url+'&download='+encodeURIComponent(f.name)})
 }catch(e){return out({error:(e as Error).message==='storage'?'Fayl topilmadi yoki hali yuklanmagan.':'Serverda xatolik. Qayta urinib ko‘ring.'},400)}});
