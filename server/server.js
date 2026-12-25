// O'z serveringiz uchun: DATABASE_URL=... node server.js  (sayt + baza ulanishi)
const http=require('http'),fs=require('fs'),path=require('path'),crypto=require('crypto'),{Pool}=require('pg');
const pool=new Pool({connectionString:process.env.DATABASE_URL}),page=process.env.PAGE||path.join(__dirname,'../polyglot.html');
// Fayllar shu serverning diskida (Supabase'da buni polyglot-files funksiyasi va Storage qiladi)
const DIR=path.resolve(process.env.FILES_DIR||path.join(__dirname,'files')),SEC=crypto.randomBytes(32);
const sig=o=>{const s=Buffer.from(JSON.stringify(o)).toString('base64url');return s+'.'+crypto.createHmac('sha256',SEC).update(s).digest('base64url')};
const unsig=x=>{const[s,h]=String(x).split('.'),g=crypto.createHmac('sha256',SEC).update(s).digest(),k=Buffer.from(h||'','base64url');if(k.length!==g.length||!crypto.timingSafeEqual(k,g))return null;const o=JSON.parse(Buffer.from(s,'base64url'));return o.exp>Date.now()?o:null};
const full=o=>path.join(DIR,o.bucket,o.path);
async function gc(){try{const l=(await pool.query('select public.polyglot_files_gc() r')).rows[0].r;for(const f of l)await fs.promises.rm(full(f),{force:true});if(l.length)await pool.query('select public.polyglot_files_gc($1) r',[l.map(f=>f.id)])}catch(e){console.error('gc:',e.message)}}
async function files(b){const up=b.op==='up',j=(await pool.query('select public.polyglot_api($1,$2,$3) r',[b.token,up?'newFile':'getFile',JSON.stringify(up?{name:b.name,size:b.size,kind:b.kind}:{id:b.id})])).rows[0].r;if(j.error)return{error:j.error};const f=j.result;
 if(up){gc();return{id:f.id,mime:f.mime,url:'/files/'+sig({up:1,bucket:f.bucket,path:f.path,max:(f.bucket==='level-books'?50:20)*1048576,exp:Date.now()+72e5})}}
 if(!fs.existsSync(full(f)))return{error:'Fayl topilmadi yoki hali yuklanmagan.'};const o={bucket:f.bucket,path:f.path,mime:f.mime,name:f.name,exp:Date.now()+36e5};return{name:f.name,mime:f.mime,url:'/files/'+sig(o),dl:'/files/'+sig({...o,dl:1})}}
function file(q,r){const o=unsig(q.url.slice(7)),no=c=>{r.writeHead(c);r.end()};if(!o||(q.method==='PUT')!==!!o.up)return no(403);const p=full(o);
 if(o.up){if(+q.headers['content-length']>o.max)return no(413);fs.mkdirSync(path.dirname(p),{recursive:true});const w=fs.createWriteStream(p+'.tmp');let n=0;const bad=()=>{w.destroy();fs.rm(p+'.tmp',{force:true},()=>{})};q.on('data',c=>{n+=c.length;if(n>o.max){q.destroy();bad()}});q.on('aborted',bad);w.on('error',()=>no(500));w.on('finish',()=>fs.rename(p+'.tmp',p,e=>no(e?500:200)));return q.pipe(w)}
 fs.stat(p,(e,s)=>{if(e)return no(404);const m=/^bytes=(\d+)-(\d*)$/.exec(q.headers.range||''),a=m?+m[1]:0,z=m&&m[2]?Math.min(+m[2],s.size-1):s.size-1;if(a>z)return no(416);
  r.writeHead(m?206:200,{'content-type':o.mime,'content-length':z-a+1,'accept-ranges':'bytes','x-content-type-options':'nosniff','cache-control':'private, no-store','content-disposition':(o.dl?'attachment':'inline')+"; filename*=UTF-8''"+encodeURIComponent(o.name).replace(/['()*]/g,c=>'%'+c.charCodeAt(0).toString(16)),...(m?{'content-range':`bytes ${a}-${z}/${s.size}`}:{})});fs.createReadStream(p,{start:a,end:z}).pipe(r)})}
const F={polyglot_login:['p_login','p_pass'],polyglot_api:['p_token','p_op','p_data'],polyglot_backup:['p_token','p_op','p_data']};
http.createServer((q,r)=>{const send=(c,o)=>{r.writeHead(c,{'content-type':'application/json','cache-control':'no-store'});r.end(JSON.stringify(o))};
 const m=q.url.match(/^\/rest\/v1\/rpc\/(\w+)$/);
 if(q.method==='GET'&&q.url==='/'){r.writeHead(200,{'content-type':'text/html; charset=utf-8','x-frame-options':'DENY'});return fs.createReadStream(page).pipe(r)}
 if(q.method==='GET'&&/^\/public\/logo(-full)?(-dark)?\.png$/.test(q.url))return fs.createReadStream(path.join(__dirname,'..'+q.url)).on('open',()=>r.writeHead(200,{'content-type':'image/png','cache-control':'max-age=3600'})).on('error',()=>{r.writeHead(404);r.end()}).pipe(r);
 if(/^\/files\/[\w.-]+$/.test(q.url)&&/^(GET|PUT)$/.test(q.method)){try{return file(q,r)}catch(e){r.writeHead(400);return r.end()}}
 const fx=q.url==='/functions/v1/polyglot-files';if(q.method!=='POST'||!fx&&(!m||!F[m[1]]))return send(404,{message:'Topilmadi'});
 let b='';q.on('data',c=>{b+=c;if(b.length>(m&&m[1]==='polyglot_backup'?1e8:1e6))q.destroy()});q.on('end',async()=>{try{const o=JSON.parse(b);if(fx)return send(200,await files(o));const a=F[m[1]].map(k=>k==='p_data'?JSON.stringify(o[k]||{}):o[k]);
  const x=await pool.query(`select public.${m[1]}(${a.map((_,i)=>'$'+(i+1))}) r`,a);send(200,x.rows[0].r)}catch(e){if(e.code!=='P0001')console.error(e.message);send(400,{code:e.code,error:e.code==='P0001'?e.message:'Server xatosi',message:e.code==='P0001'?e.message:'Server xatosi'})}})
}).listen(process.env.PORT||3000,()=>console.log('Smart Step School tayyor'));
