// Telegram bot: ota-onani o'quvchiga ulaydi va navbatdagi xabarlarni yuboradi. Token faqat TELEGRAM_BOT_TOKEN maxfiy sozlamasida.
import './xlsx.js';
const XL=(globalThis as any).XL;
const U=Deno.env.get('SUPABASE_URL')!,K=Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,T=(Deno.env.get('TELEGRAM_BOT_TOKEN')||'').trim();
const SITE=Deno.env.get('SITE_URL')||'https://furqatovm2007-boop.github.io/polyglot/';
const C={'access-control-allow-origin':'*','access-control-allow-headers':'content-type,apikey,authorization','access-control-allow-methods':'POST','cache-control':'no-store'};
const out=(o:unknown,s=200)=>new Response(JSON.stringify(o),{status:s,headers:{...C,'content-type':'application/json'}});
async function db(op:string,d:unknown={}){const r=await fetch(U+'/rest/v1/rpc/polyglot_tg',{method:'POST',headers:{apikey:K,authorization:'Bearer '+K,'content-type':'application/json'},body:JSON.stringify({p_op:op,p_data:d})});const x=await r.text();if(!r.ok)throw new Error('db '+op+' '+r.status);return x?JSON.parse(x):null}
async function tg(m:string,b:unknown={}):Promise<any>{try{const r=await fetch(`https://api.telegram.org/bot${T}/${m}`,{method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(b)});return await r.json()}catch(_){return{ok:false,error_code:0}}}
// Telegram so'rovini tasdiqlash kaliti tokenning o'zidan olinadi, alohida saqlanmaydi
const key=async()=>[...new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(T+':webhook')))].map(x=>x.toString(16).padStart(2,'0')).join('');
const say=(chat:number,text:string)=>tg('sendMessage',{chat_id:chat,text,reply_markup:{inline_keyboard:[[{text:'Dasturni ochish',web_app:{url:SITE}}]]}});
// Haftalik zaxira nusxa: faqat bosh admin ulagan bitta chatga fayl bo'lib boradi
async function backup(){const b=await db('bakTake');if(!b)return;const f=new FormData();f.append('chat_id',String(b.chat));f.append('caption',`🗄 Zaxira nusxa, ${b.date}\nO‘quvchilar: ${b.students}, to‘lovlar: ${b.payments}\n\nExcel’da oching: o‘quvchilar, to‘lovlar, qarzdorlar, davomat va baholar alohida varaqlarda. Faylni hech kimga yubormang.\nBazani tiklash: Sozlamalar → Zaxira nusxa → Fayldan tiklash.`);f.append('document',new Blob([await XL.make(XL.book(b.data),b.data)],{type:XL.mime}),`smart-step-${b.date}.xlsx`);
 let r:any;try{r=await(await fetch(`https://api.telegram.org/bot${T}/sendDocument`,{method:'POST',body:f})).json()}catch(_){r={ok:false,error_code:0}}
 if(r.ok)await db('bakDone',{chat:b.chat});else{console.error('backup',r.error_code);if(r.error_code===403)await db('stop',{chat:b.chat})}}
async function flush(){for(let n=0;n<8;n++){const l=await db('take');for(const m of l){if(!m.text)continue;const r=await tg('sendMessage',{chat_id:m.chat,text:m.text});if(r.ok)continue;
   if(r.error_code===403||r.error_code===400&&/chat not found/.test(r.description||''))await db('stop',{chat:m.chat});else{console.error('telegram',r.error_code);await db('retry',{id:m.id})}}
  if(l.length<25)break}}
async function update(u:any){const m=u?.message;if(!m?.chat||m.chat.type!=='private')return;const c=m.chat.id,t=String(m.text||'').trim(),s=/^\/start(?:\s+([0-9a-f]{24}))?$/.exec(t);
 if(t==='/stop'){await db('stop',{chat:c});await say(c,'Xabarlar to‘xtatildi. Qayta ulash uchun markazdan yangi havola oling.');return}
 if(s?.[1]){const r=await db('start',{chat:c,code:s[1],from:[m.from?.first_name,m.from?.last_name].filter(Boolean).join(' ')});if(r.owner){await say(c,'✅ Ulandi: haftalik zaxira nusxa.\n\nHozir birinchi fayl keladi, keyin har hafta bittadan.\nTo‘xtatish: /stop');await backup();return}await say(c,r.name?`✅ Ulandi: ${r.name}\n\nDarsga kelmasa, baho olsa yoki to‘lov qarzi bo‘lsa, shu yerga xabar keladi.\nTo‘xtatish: /stop`:'Bu havola eskirgan yoki ishlatilgan. Markazdan yangi havola so‘rang.');return}
 const l=await db('info',{chat:c});await say(c,l.length?`Siz ulangansiz: ${l.join(', ')}\nTo‘xtatish: /stop`:'Assalomu alaykum! Bu Smart Step School boti.\n\nFarzandingiz haqida xabar olish uchun markaz administratoridan ulanish havolasini so‘rang.')}
async function setup(){const m=await tg('getMe');if(!m.ok)return{error:'Telegram tokenni qabul qilmadi. Tokenni tekshiring.'};
 const w=await tg('setWebhook',{url:U.replace(/^http:/,'https:')+'/functions/v1/polyglot-telegram',secret_token:await key(),allowed_updates:['message']});if(!w.ok)return{error:'Bot ulanmadi. Qayta urinib ko‘ring.'};
 await tg('setChatMenuButton',{menu_button:{type:'web_app',text:'Dastur',web_app:{url:SITE}}});await tg('setMyCommands',{commands:[{command:'start',description:'Holatni ko‘rish'},{command:'stop',description:'Xabarlarni to‘xtatish'}]});
 await db('setup',{bot:m.result.username});return{bot:m.result.username}}
Deno.serve(async(q:Request)=>{if(q.method==='OPTIONS')return new Response(null,{headers:C});if(q.method!=='POST')return out({error:'Topilmadi'},404);
 if(!T)return out({error:'Bot tokeni hali qo‘yilmagan.'});
 try{const b=await q.json(),h=q.headers.get('x-telegram-bot-api-secret-token');
  if(h!==null){if(h!==await key())return out({error:'Ruxsat yo‘q.'},403);await update(b);return out({ok:true})}
  if(b.op==='flush'){await flush();await backup();return out({ok:true})}
  if(b.op==='setup')return out(await setup());return out({error:'Topilmadi'},404)
 }catch(e){console.error((e as Error).message);return out({error:'Serverda xatolik. Qayta urinib ko‘ring.'},500)}});
