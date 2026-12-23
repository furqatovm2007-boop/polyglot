// O'z serveringiz uchun: DATABASE_URL=... node server.js  (sayt + baza ulanishi)
const http=require('http'),fs=require('fs'),path=require('path'),{Pool}=require('pg');
const pool=new Pool({connectionString:process.env.DATABASE_URL}),page=process.env.PAGE||path.join(__dirname,'../polyglot.html');
const F={polyglot_login:['p_login','p_pass'],polyglot_api:['p_token','p_op','p_data']};
http.createServer((q,r)=>{const send=(c,o)=>{r.writeHead(c,{'content-type':'application/json','cache-control':'no-store'});r.end(JSON.stringify(o))};
 const m=q.url.match(/^\/rest\/v1\/rpc\/(\w+)$/);
 if(q.method==='GET'&&q.url==='/'){r.writeHead(200,{'content-type':'text/html; charset=utf-8','x-frame-options':'DENY'});return fs.createReadStream(page).pipe(r)}
 if(q.method!=='POST'||!m||!F[m[1]])return send(404,{message:'Topilmadi'});
 let b='';q.on('data',c=>{b+=c;if(b.length>1e6)q.destroy()});q.on('end',async()=>{try{const o=JSON.parse(b),a=F[m[1]].map(k=>k==='p_data'?JSON.stringify(o[k]||{}):o[k]);
  const x=await pool.query(`select public.${m[1]}(${a.map((_,i)=>'$'+(i+1))}) r`,a);send(200,x.rows[0].r)}catch(e){if(e.code!=='P0001')console.error(e.message);send(400,{code:e.code,message:e.code==='P0001'?e.message:'Server xatosi'})}})
}).listen(process.env.PORT||3000,()=>console.log('Polyglot tayyor'));
