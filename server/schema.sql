-- Smart Step School: baza. PostgreSQL 14+ (o'z serveringiz yoki Supabase) uchun bir xil.
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
do $$ begin if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if; end $$;
create schema polyglot;
revoke all on schema polyglot from public;
set search_path=polyglot,extensions,pg_temp;

create function uid() returns text language sql volatile as $$ select replace(gen_random_uuid()::text,'-','') $$;
create function today() returns date language sql stable as $$ select (now() at time zone 'Asia/Tashkent')::date $$;

create table settings(one bool primary key default true check(one),rules jsonb not null,nop jsonb not null,demo bool not null default false,school_name text not null default 'Smart Step School',tagline text not null default 'Success Starts From Us',founder text not null default 'Parvina Khursandovna',prices jsonb not null default '{"mode":"one","one":0,"note":""}',courses jsonb not null default '["General English","IELTS","TOEFL"]');
insert into settings values(true,'{"h5":5,"h4":3,"h3":1,"h2":0,"p":5,"l":2,"5":10,"4":6,"3":3,"2":0}','{"same":1500,"stair":1000,"half":700,"pair":500,"triple":300,"tail":150,"plain":100}');
create table accounts(login text primary key check(login ~ '^[a-z0-9._-]{3,40}$'),pass text not null,role text not null check(role in('admin','teacher','student')),ref text not null,unique(role,ref));
create table sessions(token bytea primary key,role text not null,ref text not null,expires timestamptz not null);
create table attempts(login text not null,at timestamptz not null default now());
create index on attempts(login,at);
create table branches(id text primary key default uid(),name text not null check(name<>''),address text not null default '',ord serial);
create table teachers(id text primary key default uid(),name text not null check(name<>''),phone text not null default '',admin_ref text unique); -- admin_ref: dars beradigan boshqaruvchi ('admin' yoki admins.id), alohida logini yo'q
-- Bosh admin: accounts(role='admin',ref='admin'). Uning administratorlari shu jadvalda (ref=admins.id)
create table admins(id text primary key default uid(),name text not null check(name<>''),phone text not null default '',branch_id text not null references branches);
create table levels(id text primary key default uid(),name text not null check(name<>''),note text not null default '',ord serial,by_role text not null default 'admin',by_ref text not null default 'admin',price int check(price>0));
create unique index on levels(lower(name));
insert into levels(name) values('A1'),('A2'),('B1'),('B2'),('C1');
create table groups(id text primary key default uid(),name text not null check(name<>''),course text not null,level_id text not null references levels,branch_id text not null references branches,teacher_id text references teachers,days text not null check(days in('odd','even') or days ~ '^1?2?3?4?5?6?7?$' and days<>''),time text not null check(time ~ '^\d\d:\d\d$'),price int not null check(price>=0),time_end text check(time_end ~ '^\d\d:\d\d$' and time_end>time)); -- time_end bo'sh bo'lishi mumkin (eski guruhlar). days: odd = Du-Chor-Jum, even = Sesh-Pay-Shan, boshqasi kun raqamlari (1 = Du ... 7 = Yak), masalan 67
create index on groups(teacher_id);create index on groups(level_id);
create sequence no_seq start 100001;
create table nos(no int primary key check(no between 100000 and 999999));
create table students(id text primary key default uid(),name text not null check(name<>''),phone text not null default '',group_id text references groups,joined date not null,active_from date not null,discount int not null default 0 check(discount between 0 and 100),active bool not null default true,no int not null unique references nos,moved jsonb,parent text not null default '',note text not null default '',trial bool not null default false);
create index on students(group_id);
-- Qo'shimcha guruhlar: students.group_id asosiy guruh, qolganlari shu yerda, har birining sanasi va chegirmasi alohida
create table polyglot.enroll(student_id text references polyglot.students on delete cascade,group_id text references polyglot.groups,joined date not null,active_from date not null,discount int not null default 0 check(discount between 0 and 100),primary key(student_id,group_id));
create index on polyglot.enroll(group_id);
-- O'quvchining hamma guruhi bitta ro'yxatda. slot: charges va pay_parts dagi guruh belgisi ('' = asosiy guruh)
create view polyglot.member with(security_invoker=true) as select id student_id,group_id,joined,active_from,discount,'' slot from polyglot.students where group_id is not null union all select student_id,group_id,joined,active_from,discount,group_id from polyglot.enroll;
-- Sinov darslari hisobi: o'quvchi o'chirilsa ham soni qoladi
create table trials(id serial primary key,student_id text references students on delete set null,branch_id text references branches,date date not null,accepted date);
create index on trials(student_id);
create table charges(student_id text references students on delete cascade,month text check(month ~ '^\d{4}-\d\d$'),amount int not null check(amount>=0),full_fee int,slot text not null default '',primary key(student_id,month,slot));
create table payments(id text primary key default uid(),student_id text references students on delete set null,branch_id text references branches,amount int not null check(amount>0),date date not null,method text not null,at timestamptz not null default now(),by text,ref text unique);
create index on payments(student_id);create index on payments(date);
create table att(group_id text references groups on delete cascade,date date,student_id text references students on delete cascade,v text not null check(v in('p','l','a')),primary key(group_id,date,student_id));
create index on att(student_id);create index on att(date);
create table grades(group_id text references groups on delete cascade,date date,student_id text references students on delete cascade,score int not null check(score between 0 and 100),at timestamptz not null default now(),primary key(group_id,date,student_id));
create index on grades(student_id);create index on grades(date);
create table coins(student_id text references students on delete cascade,key text,amount int not null,reason text not null,date date not null,primary key(student_id,key));
create table items(id text primary key default uid(),emoji text not null default '',name text not null check(name<>''),price int not null check(price>0),stock int not null check(stock>=0));
-- Sovg'a rasmi: brauzer kichraytirib yuboradi, zaxira nusxaga ham kiradi
alter table polyglot.items add column img text check(img is null or(length(img)<=80000 and img ~ '^data:image/(jpeg|png|webp);base64,[A-Za-z0-9+/=]+$'));
create table orders(id text primary key default uid(),student_id text not null references students on delete cascade,item_id text references items on delete set null,name text not null,price int not null,date date not null,status text not null check(status in('new','given','cancelled')),at timestamptz not null default now());
create index on orders(student_id);
create table deleted(id serial primary key,no int not null,date date not null,grp text not null,by text not null,debt int not null,branch_id text references branches);

create function err(m text) returns void language plpgsql as $$ begin raise exception '%',m using errcode='P0001'; end $$;
create function five(s int) returns text language sql immutable as $$ select case when s>=90 then '5' when s>=70 then '4' when s>=60 then '3' else '2' end $$;
create function tier(n int) returns text language sql immutable as $$ select case
 when n::text ~ '^(\d)\1{5}$' then 'same' when strpos('0123456789',n::text)>0 or strpos('9876543210',n::text)>0 then 'stair'
 when n::text ~ '^(\d)\1\1(\d)\2\2$' then 'half' when n::text ~ '^(\d\d)\1\1$' then 'pair' when n::text ~ '^(\d{3})\1$' then 'triple'
 when n::text ~ '(\d)\1\1$' then 'tail' else 'plain' end $$;
create function new_no() returns int language plpgsql as $$ declare n int; begin
 loop n:=nextval('polyglot.no_seq'); if polyglot.tier(n)='plain' then insert into polyglot.nos values(n) on conflict do nothing; if found then return n; end if; end if; end loop; end $$;
create function new_pass() returns text language sql volatile as $$ select (10000000+(('x'||encode(extensions.gen_random_bytes(4),'hex'))::bit(32)::bigint % 90000000))::text $$;
create function hash(p text) returns text language sql volatile as $$ select extensions.crypt(p,extensions.gen_salt('bf',10)) $$;
create function make_account(r text,i text,nm text) returns jsonb language plpgsql as $$
declare b text; l text; k int:=1; p text:=polyglot.new_pass(); begin
 b:=left(trim(both '.' from regexp_replace(regexp_replace(lower(nm),'[‘’ʻ`'']','','g'),'[^a-z0-9]+','.','g')),30);
 if length(b)<3 then b:='user'||b; end if; l:=b;
 loop insert into polyglot.accounts values(l,polyglot.hash(p),r,i) on conflict(login) do nothing; exit when found; k:=k+1; l:=b||k; end loop;
 return jsonb_build_object('name',nm,'login',l,'pass',p); end $$;
create function set_account(r text,i text,l text,p text) returns void language plpgsql as $$ begin
 l:=lower(trim(l));
 if l is null or l !~ '^[a-z0-9._-]{3,40}$' then perform polyglot.err('Login kamida 3 ta lotin harfi yoki raqam bo‘lsin.'); end if;
 if exists(select 1 from polyglot.accounts where login=l and not(role=r and ref=i)) then perform polyglot.err('Bu login band.'); end if;
 update polyglot.accounts set login=l where role=r and ref=i;
 if coalesce(p,'')<>'' then
  if p !~ '^\S{6,}$' or length(p)>60 then perform polyglot.err('Parol kamida 6 ta belgi, bo‘sh joysiz bo‘lsin.'); end if;
  update polyglot.accounts set pass=polyglot.hash(p) where role=r and ref=i; delete from polyglot.sessions where role=r and ref=i;
 end if; end $$;
create function reset_pass(r text,i text) returns jsonb language plpgsql as $$ declare p text:=polyglot.new_pass(); l text; begin
 update polyglot.accounts set pass=polyglot.hash(p) where role=r and ref=i returning login into l; delete from polyglot.sessions where role=r and ref=i;
 return jsonb_build_object('login',l,'pass',p); end $$;
create function set_coin(s text,k text,n int,rs text,dt date) returns void language plpgsql as $$ begin
 delete from polyglot.coins where student_id=s and key=k; if n>0 then insert into polyglot.coins values(s,k,n,rs,dt); end if; end $$;
-- Narx bitta joyda: hamma levelga bir xil (settings.prices.one) yoki har levelga alohida (levels.price). groups.price shundan to'ldiriladi
create function polyglot.price_for(l text) returns int language sql stable as $$ select nullif(case when prices->>'mode'='level' then(select price from polyglot.levels where id=l) else(prices->>'one')::int end,0) from polyglot.settings $$;
create function polyglot.fee(s text) returns int language sql stable as $$ select sum(round(g.price*(100-m.discount)/100.0))::int from polyglot.students z join polyglot.member m on m.student_id=z.id join polyglot.groups g on g.id=m.group_id where z.id=s and z.active and not z.trial $$;
-- Pullik birinchi kun: yangi o'quvchining 1-kuni bepul (joined=active_from), sinovdan keyin qabul qilingan yoki qaytgan o'quvchiga o'sha kundan
create function polyglot.paid_from(j date,f date) returns date language sql immutable as $$ select f+case when j=f then 1 else 0 end $$;
-- Birinchi oyda faqat d kunidan oy oxirigacha, 1000 so'mgacha yaxlitlanadi. Dasturdagi part bilan bir xil
create function polyglot.part(a int,d date,m text) returns int language sql stable as $$ select case when to_char(d,'YYYY-MM')>m then 0 when to_char(d,'YYYY-MM')=m and extract(day from d)>1 then(round(a::numeric*(k-extract(day from d)::int+1)/k/1000)*1000)::int else a end from(select extract(day from date_trunc('month',d)+interval '1 month -1 day')::int k)z $$;
-- Oylik hisob bir marta yoziladi, keyin narx o'zgarsa eski oylar o'zgarmaydi
create function ensure_charges() returns void language sql as $$
 insert into polyglot.charges(student_id,month,amount,full_fee,slot) select s.id,to_char(m,'YYYY-MM'),polyglot.part(round(g.price*(100-e.discount)/100.0)::int,polyglot.paid_from(e.joined,e.active_from),to_char(m,'YYYY-MM')),round(g.price*(100-e.discount)/100.0)::int,e.slot
 from polyglot.students s join polyglot.member e on e.student_id=s.id join polyglot.groups g on g.id=e.group_id cross join lateral generate_series(date_trunc('month',e.active_from::timestamp),date_trunc('month',polyglot.today()::timestamp),'1 month') m
 where s.active and not s.trial and not exists(select 1 from polyglot.charges c where c.student_id=s.id and c.month=to_char(m,'YYYY-MM') and split_part(c.slot,'|',1)=e.slot) on conflict do nothing $$;
create function balance(s text) returns int language sql stable as $$ select (coalesce((select sum(amount) from polyglot.coins where student_id=s),0)-coalesce((select sum(price) from polyglot.orders where student_id=s and status<>'cancelled'),0))::int $$;
create function debt(s text) returns int language sql stable as $$ select (coalesce((select sum(amount) from polyglot.charges where student_id=s),0)-coalesce((select sum(amount) from polyglot.payments where student_id=s),0))::int $$;
-- fin pastda yaratiladi
set check_function_bodies=off;
create function stat(s text,money bool) returns jsonb language sql stable as $$ select jsonb_build_object(
 'bal',polyglot.balance(s),'avg',(select avg(score)::float8 from polyglot.grades where student_id=s and group_id in(select group_id from polyglot.member where student_id=s)),
 'avs',(select coalesce(jsonb_object_agg(group_id,v),'{}') from(select group_id,avg(score)::float8 v from polyglot.grades where student_id=s and group_id in(select group_id from polyglot.member where student_id=s) group by 1)x),
 'fin',(select coalesce(jsonb_object_agg(group_id,polyglot.fin(s,group_id)),'{}') from polyglot.member where student_id=s),'n',(select count(*) from polyglot.att where student_id=s),'pr',(select count(*) from polyglot.att where student_id=s and v<>'a'),
 'all',coalesce((select sum(amount) from polyglot.coins where student_id=s),0),'m',coalesce((select sum(amount) from polyglot.coins where student_id=s and date>=date_trunc('month',polyglot.today()::timestamp)),0))
 ||case when money then jsonb_build_object('debt',polyglot.debt(s)) else '{}' end $$;
set check_function_bodies=on;
-- Hisob kaliti: '2026-12' asosiy guruh, '2026-12|<slot>' qo'shimcha guruh
create function polyglot.charges_json(s text) returns jsonb language sql stable as $$ select coalesce(jsonb_object_agg(month||case when slot='' then '' else '|'||slot end,amount),'{}') from polyglot.charges where student_id=s $$;
create function days(gs text[],a date,b date) returns jsonb language sql stable as $$ select jsonb_build_object(
 'att',coalesce((select jsonb_object_agg(k,o) from(select group_id||'|'||date k,jsonb_object_agg(student_id,v) o from polyglot.att where group_id=any(gs) and date between a and b group by 1)x),'{}'),
 'grades',coalesce((select jsonb_object_agg(k,o) from(select group_id||'|'||date k,jsonb_object_agg(student_id,score) o from polyglot.grades where group_id=any(gs) and date between a and b group by 1)x),'{}')) $$;

-- Administrator faqat o'z filialini boshqaradi, bosh admin (me='admin') hammasini
create function in_branch(me text,b text) returns bool language sql stable as $$ select me='admin' or exists(select 1 from polyglot.admins where id=me and branch_id=b) $$;
create function own_teacher(me text,t text) returns bool language sql stable as $$ select me='admin' or not exists(select 1 from polyglot.groups where teacher_id=t and not polyglot.in_branch(me,branch_id)) $$;

create function state(r text,me text) returns jsonb language plpgsql as $$
declare o jsonb; st polyglot.settings; adm bool:=r='admin'; chief bool:=r='admin' and me='admin'; gs text[]; my text[]; t0 date:=date_trunc('month',polyglot.today()::timestamp);
begin
 perform polyglot.ensure_charges(); select * into st from polyglot.settings;
 select coalesce(array_agg(id),'{}') into gs from polyglot.groups where(adm and polyglot.in_branch(me,branch_id)) or(r='teacher' and teacher_id=me);
 select coalesce(array_agg(distinct student_id),'{}') into my from polyglot.member where group_id=any(gs);
 o:=jsonb_build_object('me',jsonb_build_object('role',r,'id',me,'chief',adm and me='admin','name',(select name from polyglot.admins where adm and id=me),'branchId',(select branch_id from polyglot.admins where adm and id=me)),'rules',st.rules,'weights',st.weights,'prices',case when adm then st.prices end,'courses',case when adm then st.courses end,'tg',case when adm then st.tg end,'payset',case when chief then polyglot.pay_state() end,'noPrices',st.nop,'demo',st.demo and adm and me='admin',
 'admins',case when adm and me='admin' then(select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'name',a.name,'phone',a.phone,'branchId',a.branch_id,'login',ac.login) order by a.name),'[]') from polyglot.admins a join polyglot.accounts ac on ac.role='admin' and ac.ref=a.id) else '[]' end,
 'branches',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'address',address) order by ord),'[]') from polyglot.branches),
 'groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'course',course,'level',(select l.name from polyglot.levels l where l.id=level_id),'levelId',level_id,'branchId',branch_id,'teacherId',coalesce(teacher_id,''),'days',days,'time',time,'timeEnd',coalesce(time_end,''))||case when(adm and id=any(gs)) or(r='student' and id in(select z.group_id from polyglot.member z where z.student_id=me)) then jsonb_build_object('price',price) else '{}' end),'[]') from polyglot.groups),
 'teachers',(select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'att',(select round(100.0*count(*) filter(where a.v<>'a')/nullif(count(*),0)) from polyglot.att a join polyglot.groups g on g.id=a.group_id where g.teacher_id=t.id))
   ||case when adm and polyglot.own_teacher(me,t.id) then jsonb_build_object('phone',t.phone,'login',(select login from polyglot.accounts where role='teacher' and ref=t.id),'adm',t.admin_ref is not null) else '{}' end||case when adm and t.admin_ref=me then jsonb_build_object('me',true) else '{}' end),'[]') from polyglot.teachers t),
 'students',(select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'no',s.no,'groupId',coalesce(s.group_id,''),'active',s.active,'trial',s.trial,'more',(select coalesce(jsonb_agg(jsonb_build_object('id',e.group_id)),'[]') from polyglot.enroll e where e.student_id=s.id),'st',
   case when chief or s.id=any(my) or(r='student' and s.id=me) then polyglot.stat(s.id,adm or r='student') else jsonb_build_object('all',c.a,'m',c.m) end)
   ||case when chief or s.id=any(my) or(r='student' and s.id=me) then jsonb_build_object('more',(select coalesce(jsonb_agg(jsonb_build_object('id',e.group_id,'joined',e.joined,'discount',e.discount) order by e.joined,e.group_id),'[]') from polyglot.enroll e where e.student_id=s.id),'phone',s.phone,'joined',s.joined,'discount',s.discount,'login',ac.login,'moved',case when adm then s.moved end)||case when adm then jsonb_build_object('parent',s.parent,'note',s.note) else '{}' end else '{}' end),'[]')
   from polyglot.students s left join polyglot.accounts ac on ac.role='student' and ac.ref=s.id
   left join lateral(select coalesce(sum(amount),0) a,coalesce(sum(amount) filter(where date>=t0),0) m from polyglot.coins where student_id=s.id) c on true
   where chief or(adm and s.id=any(my)) or(s.active and(s.group_id is not null or r='teacher' or s.id=me))),
 'shop',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'emoji',emoji,'name',name,'price',price,'stock',stock,'pic',coalesce(left(md5(img),8),''))),'[]') from polyglot.items),
 'usedNos',case when r='teacher' then '[]' else(select coalesce(jsonb_agg(no),'[]') from polyglot.nos) end,
 'orders',case when r='teacher' then '[]' else(select coalesce(jsonb_agg(x),'[]') from(select id,student_id "studentId",name,price,date,status from polyglot.orders where chief or(adm and student_id=any(my)) or student_id=me order by status='new' desc,at desc limit 200)x) end,
 'coins',case when r='student' then(select coalesce(jsonb_agg(x),'[]') from(select student_id "studentId",reason,amount,date from polyglot.coins where student_id=me order by date desc limit 30)x) else '[]' end,
 'payments',case when r='teacher' then '[]' else(select coalesce(jsonb_agg(x),'[]') from(select id,student_id "studentId",branch_id "branchId",amount,date,method,case when adm then by end "by" from polyglot.payments where(adm and(chief or polyglot.in_branch(me,branch_id)) and date>=t0-interval '2 months') or student_id=me order by date desc,at desc)x) end,
 'trials',case when adm then(select coalesce(jsonb_agg(x),'[]') from(select branch_id "branchId",count(*) n,count(accepted) ok from polyglot.trials where date>=t0 and(chief or polyglot.in_branch(me,branch_id)) group by 1)x) else '[]' end,
 'charges',case when r='student' then jsonb_build_object(me,polyglot.charges_json(me)) else '{}' end,
 'deleted',case when adm then(select coalesce(jsonb_agg(x),'[]') from(select no,date,grp "group",by,debt from polyglot.deleted where chief or polyglot.in_branch(me,branch_id) order by id desc limit 200)x) else '[]' end,
 'login',(select login from polyglot.accounts where role=r and ref=me));
 o:=o||polyglot.lms_state(r,me)||jsonb_build_object('exams',polyglot.exam_state(r,me,gs),'news',polyglot.news_state(r,me));
 if r='student' then o:=o||jsonb_build_object(
  'att',(select coalesce(jsonb_object_agg(group_id||'|'||date,jsonb_build_object(me,v)),'{}') from(select * from polyglot.att where student_id=me order by date desc limit 20)x),
  'grades',(select coalesce(jsonb_object_agg(group_id||'|'||date,jsonb_build_object(me,score)),'{}') from(select * from polyglot.grades where student_id=me order by date desc limit 20)x));
 else o:=o||polyglot.days(gs,polyglot.today()-14,polyglot.today()); end if;
 return o; end $$;

create function do_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$
declare i text:=nullif(d->>'id',''); g polyglot.groups; s polyglot.students; it polyglot.items; od polyglot.orders; ru jsonb; k text; v text; n int; dt date; x jsonb; key text; t date:=polyglot.today(); adm bool:=r='admin'; tri bool;
begin
 if op='state' then return null; end if;
 if op in('tgLink','tgUnlink','tgSet') then return polyglot.tg_op(r,me,op,d); end if;
 if op in('mySalary','teachSelf','myTg','myTgOff') then return polyglot.my_op(r,me,op,d); end if;
 if op in('examMarks','saveExamMarks') then return polyglot.mark_op(r,me,op,d); end if;
 if op in('saveExam','delExam') then return polyglot.exam_op(r,me,op,d); end if;
 if op in('saveNews','delNews') then return polyglot.news_op(r,me,op,d); end if;
 if op in('testList','testGet','testStart','testAns','testEnd','saveTest','delTest') then return polyglot.test_op(r,me,op,d); end if;
 if op='pics' then return(select coalesce(jsonb_object_agg(id,img),'{}') from polyglot.items where img is not null); end if;
 if op in('payKeys','payKeysDel') then return polyglot.pay_op(r,me,op,d); end if;
 if op in('newFile','getFile','hwList','hwGet','submitHw','saveLevel','delLevel','saveMaterial','delMaterial','saveHw','delHw','gradeHw','lesList','saveLesson','delLesson') then return polyglot.lms_op(r,me,op,d); end if;
 if op in('buy','buyNo') then
  if r<>'student' then perform polyglot.err('Ruxsat yo‘q.'); end if;
  select * into s from polyglot.students where id=me for update;
  if op='buy' then select * into it from polyglot.items where id=i for update;
   if it.id is null or it.stock<1 then perform polyglot.err('Bu sovg‘a tugagan.'); end if;
   if polyglot.balance(me)<it.price then perform polyglot.err('Coin yetmaydi.'); end if;
   update polyglot.items set stock=stock-1 where id=i; insert into polyglot.orders(student_id,item_id,name,price,date,status) values(me,i,it.name,it.price,t,'new');
  else n:=(d->>'no')::int; if n is null or n not between 100000 and 999999 then perform polyglot.err('6 ta raqam yozing.'); end if;
   select (nop->>polyglot.tier(n))::int into strict v from polyglot.settings;
   if polyglot.balance(me)<v::int then perform polyglot.err('Coin yetmaydi.'); end if;
   insert into polyglot.nos values(n) on conflict do nothing; if not found then perform polyglot.err('Bu raqam band.'); end if;
   update polyglot.students set no=n where id=me; insert into polyglot.orders(student_id,name,price,date,status) values(me,'ID '||n,v::int,t,'given');
  end if; return null;
 end if;
 if r='student' then perform polyglot.err('Ruxsat yo‘q.'); end if;

 if op in('day','setAtt','setGrade') then
  select * into g from polyglot.groups where id=d->>'groupId'; dt:=(d->>'date')::date;
  if g.id is null or not((adm and polyglot.in_branch(me,g.branch_id)) or(not adm and g.teacher_id=me)) then perform polyglot.err('Bu guruh sizniki emas.'); end if;
  if dt is null or dt>t then perform polyglot.err('Sana bugundan keyin bo‘lmasin.'); end if;
  if op='day' then return polyglot.days(array[g.id],dt,dt); end if;
  select rules into ru from polyglot.settings; key:=g.id||'|'||dt;
  if op='setAtt' then for k,v in select * from jsonb_each_text(d->'marks') loop
    if not exists(select 1 from polyglot.member where student_id=k and group_id=g.id) and not exists(select 1 from polyglot.att where group_id=g.id and date=dt and student_id=k) then perform polyglot.err('O‘quvchi bu guruhda emas.'); end if;
    if v='a' and dt<t and not(adm and me='admin') and exists(select 1 from polyglot.grades where group_id=g.id and date=dt and student_id=k) then perform polyglot.err('O‘tgan kunning bahosini faqat bosh admin o‘zgartira oladi.'); end if;
    if v is null then delete from polyglot.att where group_id=g.id and date=dt and student_id=k;
    else insert into polyglot.att values(g.id,dt,k,v) on conflict(group_id,date,student_id) do update set v=excluded.v; end if;
    perform polyglot.set_coin(k,'a|'||key,case when v in('p','l') then(ru->>v)::int else 0 end,case v when 'p' then 'Darsga keldi' else 'Darsga kechikib keldi' end,dt);
    if v='a' then delete from polyglot.grades where group_id=g.id and date=dt and student_id=k; perform polyglot.set_coin(k,'b|'||key,0,'',dt); end if;
   end loop;
  else k:=d->>'studentId'; n:=(d->>'score')::int;
   if not exists(select 1 from polyglot.member where student_id=k and group_id=g.id) and not exists(select 1 from polyglot.grades where group_id=g.id and date=dt and student_id=k) then perform polyglot.err('O‘quvchi bu guruhda emas.'); end if;
   if dt<t and not(adm and me='admin') and n is distinct from(select score from polyglot.grades where group_id=g.id and date=dt and student_id=k) then perform polyglot.err('O‘tgan kunga bahoni faqat bosh admin qo‘ya oladi.'); end if;
   if n is null then delete from polyglot.grades where group_id=g.id and date=dt and student_id=k;
   else if n not between 0 and 100 then perform polyglot.err('Ball 0 dan 100 gacha bo‘lsin.'); end if;
    if exists(select 1 from polyglot.att where group_id=g.id and date=dt and student_id=k and att.v='a') then perform polyglot.err('O‘quvchi bu darsga kelmagan.'); end if;
    insert into polyglot.grades values(g.id,dt,k,n) on conflict(group_id,date,student_id) do update set score=excluded.score; end if;
   perform polyglot.set_coin(k,'b|'||key,case when n is null then 0 else(ru->>polyglot.five(n))::int end,n||' ball ('||polyglot.five(n)||' baho)',dt);
  end if;
  return polyglot.days(array[g.id],dt,dt)||jsonb_build_object('st',(select jsonb_object_agg(z.id,polyglot.stat(z.id,adm)) from polyglot.students z where z.id in(select jsonb_object_keys(d->'marks') union select k)));
 end if;

 if op in('saveStudent','delStudent','resetStudent','takeStudent','moveStudent','acceptStudent','saveEnroll','leaveGroup') then
  if i is not null then select * into s from polyglot.students where id=i for update;
   if s.id is null then perform polyglot.err('O‘quvchi topilmadi.'); end if;
   if adm and me<>'admin' and not polyglot.runs_student(r,me,i) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
   if not adm and not(case when op='takeStudent' then s.active and s.group_id is null else polyglot.runs_student(r,me,i) end) then perform polyglot.err('Bu o‘quvchi sizning sinfingizda emas.'); end if;
  elsif op<>'saveStudent' then perform polyglot.err('O‘quvchi topilmadi.'); end if;
  if op='resetStudent' then return jsonb_build_object('name',s.name)||polyglot.reset_pass('student',i); end if;
  if op='delStudent' then perform polyglot.ensure_charges();
   if exists(select 1 from polyglot.member where student_id=i and not polyglot.runs_group(r,me,group_id)) then perform polyglot.err('Bu o‘quvchi boshqa guruhda ham o‘qiydi. Adminga ayting.'); end if;
   insert into polyglot.deleted(branch_id,no,date,grp,by,debt) values((select branch_id from polyglot.groups where id=s.group_id),s.no,t,coalesce((select name from polyglot.groups where id=s.group_id),'Guruhsiz'),case when adm then coalesce((select name from polyglot.admins where id=me),'Admin') else(select name from polyglot.teachers where id=me) end,greatest(0,polyglot.debt(i)));
   update polyglot.items set stock=stock+q.c from(select item_id,count(*) c from polyglot.orders where student_id=i and status='new' group by 1)q where q.item_id=items.id;
   delete from polyglot.accounts where role='student' and ref=i; delete from polyglot.sessions where role='student' and ref=i; delete from polyglot.students where id=i; return null;
  end if;
  v:=nullif(d->>'groupId','');
  if op='saveEnroll' then return polyglot.enroll_op(r,me,op,d); end if; if op='leaveGroup' then return polyglot.enroll_op(r,me,op,d); end if;
  if v is distinct from s.group_id and i is not null then
   perform polyglot.level_ok(i,v);
   if s.group_id is not null and not polyglot.runs_group(r,me,s.group_id) then perform polyglot.err('Asosiy guruhini faqat o‘sha guruh admini o‘zgartira oladi.'); end if;
   if exists(select 1 from polyglot.enroll where student_id=i and group_id=v) then perform polyglot.err('O‘quvchi bu guruhda allaqachon bor.'); end if;
   if v is null and exists(select 1 from polyglot.enroll where student_id=i) then perform polyglot.err('O‘quvchining boshqa guruhi ham bor. Kartasida “Chiqarish” tugmasini bosing.'); end if;
  end if;
  if op='moveStudent' then if not adm then perform polyglot.err('Ruxsat yo‘q.'); end if;
   select * into g from polyglot.groups where id=v; if g.id is null or g.id=s.group_id then perform polyglot.err('Boshqa guruhni tanlang.'); end if;
   perform polyglot.ensure_charges();
   update polyglot.students set group_id=v,active_from=case when s.group_id is null then t else active_from end,moved=jsonb_build_object('from',coalesce((select y.name||', '||b.name from polyglot.groups y join polyglot.branches b on b.id=y.branch_id where y.id=s.group_id),'Guruhsiz'),'date',t,'by',coalesce((select name from polyglot.admins where id=me),'Bosh admin')) where id=i; return null;
  end if;
  if not adm and not(op='saveStudent' and i is not null and v is not distinct from s.group_id) and not exists(select 1 from polyglot.groups where id=v and teacher_id=me) then perform polyglot.err('Bu guruh sizniki emas.'); end if;
  if adm and me<>'admin' and not(op='saveStudent' and i is not null and v is not distinct from s.group_id) and not exists(select 1 from polyglot.groups where id=v and polyglot.in_branch(me,branch_id)) then perform polyglot.err('O‘z filialingizdagi guruhni tanlang.'); end if;
  if op='acceptStudent' then if not adm then perform polyglot.err('Ruxsat yo‘q.'); end if;
   if not s.trial then perform polyglot.err('Bu o‘quvchi allaqachon qabul qilingan.'); end if; if v is null then perform polyglot.err('Guruhni tanlang.'); end if;
   update polyglot.students set trial=false,active=true,group_id=v,active_from=t,discount=coalesce((d->>'discount')::int,discount) where id=i;
   update polyglot.trials set accepted=t where student_id=i and accepted is null; return null;
  end if;
  if op='takeStudent' then update polyglot.students set group_id=v,active_from=t where id=i; return jsonb_build_object('name',s.name)||polyglot.reset_pass('student',i); end if;
  if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Ismni yozing.'); end if;
  if i is null then dt:=case when adm then coalesce((d->>'joined')::date,t) else t end; tri:=coalesce((d->>'trial')::bool,false);
   if tri and v is null then perform polyglot.err('Guruhni tanlang.'); end if;
   insert into polyglot.students(trial,parent,note,name,phone,group_id,joined,active_from,discount,no) values(tri,case when adm then coalesce(d->>'parent','') else '' end,case when adm then left(coalesce(trim(d->>'note'),''),300) else '' end,trim(d->>'name'),coalesce(d->>'phone',''),v,dt,dt,case when adm then coalesce((d->>'discount')::int,0) else 0 end,polyglot.new_no()) returning id,name into i,k;
   if tri then insert into polyglot.trials(student_id,branch_id,date) values(i,(select branch_id from polyglot.groups where id=v),t); end if;
   return polyglot.make_account('student',i,k);
  end if;
  perform polyglot.ensure_charges();
  if d ? 'login' then perform polyglot.set_account('student',i,d->>'login',d->>'pass'); end if;
  update polyglot.students set name=trim(d->>'name'),phone=coalesce(d->>'phone',''),group_id=v,active_from=case when s.group_id is null and v is not null then t else active_from end where id=i;
  if adm then dt:=coalesce((d->>'joined')::date,s.joined);
   update polyglot.students set parent=coalesce(d->>'parent',parent),note=left(coalesce(trim(d->>'note'),note),300),joined=dt,discount=coalesce((d->>'discount')::int,discount),active=coalesce((d->>'active')::bool,active),
    active_from=case when not s.active and(d->>'active')::bool then t when dt<>s.joined then dt else active_from end where id=i;
   if not s.active and(d->>'active')::bool then update polyglot.enroll set active_from=t where student_id=i; end if;
   if dt<>s.joined and s.active then update polyglot.charges c set amount=polyglot.part(f,dt+1,c.month) from(select round(price*(100-s.discount)/100.0)::int f from polyglot.groups where id=s.group_id)z where c.student_id=i and c.slot='' and c.month=to_char(s.active_from,'YYYY-MM') and c.amount=polyglot.part(f,polyglot.paid_from(s.joined,s.active_from),c.month); end if;
   if not(select active from polyglot.students where id=i) then delete from polyglot.sessions where role='student' and ref=i; end if;
  end if;
  if coalesce(d->>'pass','')<>'' then return jsonb_build_object('name',trim(d->>'name'),'login',lower(trim(d->>'login')),'pass',d->>'pass'); end if;
  return null;
 end if;

 if not adm then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if me<>'admin' and op in('saveSub','delSub','payroll','saveRate','paySalary','delSalary','finance','saveExpense','delExpense','saveCourses','savePrices','weights','rules','nop','saveBranch','delPay','clearDemo','saveItem','delItem') then perform polyglot.err('Buni faqat bosh admin qila oladi.'); end if;
 if me<>'admin' then
  if op in('student','setCharges','pay') and not polyglot.runs_student(r,me,case when op='pay' then d->>'studentId' else i end) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
  if op in('saveGroup','delGroup') and((i is not null and not exists(select 1 from polyglot.groups where id=i and polyglot.in_branch(me,branch_id))) or(op='saveGroup' and not polyglot.in_branch(me,d->>'branchId'))) then perform polyglot.err('Bu guruh sizning filialingizda emas.'); end if;
  if op in('saveTeacher','delTeacher') and i is not null and not polyglot.own_teacher(me,i) then perform polyglot.err('Bu o‘qituvchi boshqa filialda ham dars beradi. Bosh adminga ayting.'); end if;
  if op in('give','cancelOrder') and not exists(select 1 from polyglot.orders o where o.id=i and polyglot.runs_student(r,me,o.student_id)) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
 end if;
 case op
 when 'saveSub' then if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Ismni yozing.'); end if;
  if not exists(select 1 from polyglot.branches where id=d->>'branchId') then perform polyglot.err('Filialni tanlang.'); end if;
  if i is null then insert into polyglot.admins(name,phone,branch_id) values(trim(d->>'name'),coalesce(d->>'phone',''),d->>'branchId') returning id,name into i,k; return polyglot.make_account('admin',i,k); end if;
  update polyglot.admins set name=trim(d->>'name'),phone=coalesce(d->>'phone',''),branch_id=d->>'branchId' where id=i; if not found then perform polyglot.err('Administrator topilmadi.'); end if;
  update polyglot.teachers set name=trim(d->>'name') where admin_ref=i;
  perform polyglot.set_account('admin',i,d->>'login',d->>'pass');
  if coalesce(d->>'pass','')<>'' then return jsonb_build_object('name',trim(d->>'name'),'login',lower(trim(d->>'login')),'pass',d->>'pass'); end if;
 when 'delSub' then if exists(select 1 from polyglot.groups gg join polyglot.teachers tt on tt.id=gg.teacher_id where tt.admin_ref=i) then perform polyglot.err('Bu administrator dars beradi. Avval guruhlariga boshqa ustoz tayinlang.'); end if;
  delete from polyglot.teachers where admin_ref=i; delete from polyglot.admins where id=i; if not found then perform polyglot.err('Administrator topilmadi.'); end if;
  delete from polyglot.accounts where role='admin' and ref=i; delete from polyglot.sessions where role='admin' and ref=i;
 when 'student' then return jsonb_build_object('tg',(select count(*) from polyglot.tg_chats where student_id=i),'charges',polyglot.charges_json(i),'grades',(select coalesce(jsonb_agg(jsonb_build_object('g',group_id,'d',date,'s',score) order by date desc),'[]') from polyglot.grades where student_id=i and(me='admin' or polyglot.runs_group(r,me,group_id))),'payments',(select coalesce(jsonb_agg(q),'[]') from(select id,amount,date,method,by from polyglot.payments where student_id=i order by date desc,at desc)q));
 when 'setCharges' then for k,v in select * from jsonb_each_text(d->'charges') loop update polyglot.charges set amount=v::int where student_id=i and month=left(k,7) and slot=substr(k,9); end loop;
 when 'pay' then select * into s from polyglot.students where id=d->>'studentId' for update; if s.id is null then perform polyglot.err('O‘quvchini tanlang.'); end if;
  if(d->>'date')::date>t then perform polyglot.err('Sana bugundan keyin bo‘lmasin.'); end if;
  -- Bitta to'lov ikki marta yozilmaydi: ref = shu oynaning kaliti; boshqa oynadan aynan shu summa kelsa, avval so'raladi
  k:=nullif(left(d->>'ref',60),''); if k is not null and exists(select 1 from polyglot.payments where ref=k) then return null; end if;
  if coalesce((d->>'amount')::numeric,0) not between 1 and 100000000 or(d->>'amount')::numeric%1<>0 or d->>'date' is null then perform polyglot.err('Summa 1 so‘mdan 100 000 000 so‘mgacha bo‘lsin.'); end if;
  if not coalesce((d->>'again')::bool,false) and exists(select 1 from polyglot.payments where student_id=s.id and amount=(d->>'amount')::int and date=(d->>'date')::date) then
   return(select jsonb_build_object('dup',true,'at',to_char(at at time zone 'Asia/Tashkent','HH24:MI'),'by',coalesce(by,''),'method',method) from polyglot.payments where student_id=s.id and amount=(d->>'amount')::int and date=(d->>'date')::date order by at desc limit 1); end if;
  insert into polyglot.payments(ref,by,student_id,branch_id,amount,date,method) values(k,coalesce((select name from polyglot.admins where id=me),'Bosh admin'),s.id,coalesce((select branch_id from polyglot.admins where id=me),(select branch_id from polyglot.groups where id=s.group_id)),(d->>'amount')::int,(d->>'date')::date,d->>'method');
 when 'delPay' then delete from polyglot.payments where id=i;
 when 'saveGroup' then perform polyglot.ensure_charges(); d:=d||jsonb_build_object('days',case d->>'days' when '135' then 'odd' when '246' then 'even' else d->>'days' end); if not coalesce(d->>'days' in('odd','even') or d->>'days' ~ '^1?2?3?4?5?6?7?$' and d->>'days'<>'',false) then perform polyglot.err('Dars kunlarini tanlang.'); end if; if d->>'timeEnd'<>'' and not coalesce(d->>'timeEnd' ~ '^([01]\d|2[0-3]):[0-5]\d$' and d->>'timeEnd'>d->>'time',false) then perform polyglot.err('Tugash vaqti boshlanishidan keyin bo‘lsin.'); end if; if not exists(select 1 from polyglot.levels where id=d->>'levelId') then perform polyglot.err('Levelni tanlang.'); end if;
  if polyglot.price_for(d->>'levelId') is null then perform polyglot.err('Bu levelning narxi kiritilmagan. Bosh admin uni “Narxlar” bo‘limida kiritadi.'); end if;
  if i is not null then perform polyglot.group_up(i,d->>'levelId'); end if;
  if i is null then insert into polyglot.groups(name,course,level_id,branch_id,teacher_id,days,time,time_end,price) values(trim(d->>'name'),d->>'course',d->>'levelId',d->>'branchId',nullif(d->>'teacherId',''),d->>'days',d->>'time',nullif(d->>'timeEnd',''),polyglot.price_for(d->>'levelId'));
  else update polyglot.groups set name=trim(d->>'name'),course=d->>'course',level_id=d->>'levelId',branch_id=d->>'branchId',teacher_id=nullif(d->>'teacherId',''),days=d->>'days',time=d->>'time',time_end=case when d ? 'timeEnd' then nullif(d->>'timeEnd','') when time_end>d->>'time' then time_end end,price=polyglot.price_for(d->>'levelId') where id=i; end if;
 when 'delGroup' then if exists(select 1 from polyglot.member where group_id=i) then perform polyglot.err('Guruhda o‘quvchi bor (ketganlar ham). Avval ularni boshqa guruhga o‘tkazing.'); end if; delete from polyglot.groups where id=i;
 when 'saveBranch' then if i is null then insert into polyglot.branches(name,address) values(trim(d->>'name'),d->>'address'); else update polyglot.branches set name=trim(d->>'name'),address=d->>'address' where id=i; end if;
 when 'saveTeacher' then if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Ismni yozing.'); end if;
  if i is null then insert into polyglot.teachers(name,phone) values(trim(d->>'name'),d->>'phone') returning id,name into i,k; return polyglot.make_account('teacher',i,k); end if;
  if exists(select 1 from polyglot.teachers where id=i and admin_ref is not null) then update polyglot.teachers set name=trim(d->>'name'),phone=d->>'phone' where id=i; return null; end if;
  perform polyglot.set_account('teacher',i,d->>'login',d->>'pass'); update polyglot.teachers set name=trim(d->>'name'),phone=d->>'phone' where id=i;
  if coalesce(d->>'pass','')<>'' then return jsonb_build_object('name',trim(d->>'name'),'login',lower(trim(d->>'login')),'pass',d->>'pass'); end if;
 when 'delTeacher' then if exists(select 1 from polyglot.groups where teacher_id=i) then perform polyglot.err('Bu o‘qituvchining guruhi bor. Avval guruhga boshqa ustoz tayinlang.'); end if;
  delete from polyglot.accounts where role='teacher' and ref=i; delete from polyglot.sessions where role='teacher' and ref=i; delete from polyglot.teachers where id=i;
 when 'saveItem' then if i is null then insert into polyglot.items(emoji,name,price,stock,img) values(d->>'emoji',trim(d->>'name'),(d->>'price')::int,(d->>'stock')::int,nullif(d->>'img','')); else update polyglot.items set emoji=d->>'emoji',name=trim(d->>'name'),price=(d->>'price')::int,stock=(d->>'stock')::int,img=case when d ? 'img' then nullif(d->>'img','') else img end where id=i; end if;
 when 'delItem' then delete from polyglot.items where id=i;
 when 'give','cancelOrder' then select * into od from polyglot.orders where id=i for update; if od.status is distinct from 'new' then perform polyglot.err('Bu buyurtma yopilgan.'); end if;
  update polyglot.orders set status=case op when 'give' then 'given' else 'cancelled' end where id=i; if op='cancelOrder' then update polyglot.items set stock=stock+1 where id=od.item_id; end if;
 when 'payroll','saveRate','paySalary','delSalary' then return polyglot.salary_op(op,d);
 when 'finance','saveExpense','delExpense' then return polyglot.expense_op(op,d);
 when 'saveCourses' then perform polyglot.save_courses(d);
 when 'savePrices' then perform polyglot.price_op(d);
 when 'weights' then select jsonb_object_agg(q,(d->>q)::int) into x from unnest(array['g','h','e'])q; if(select sum((e.value#>>'{}')::int)<>100 or bool_or((e.value#>>'{}')::int not between 0 and 100) or count(e.value#>>'{}')<3 from jsonb_each(x) e) then perform polyglot.err('Foizlar yig‘indisi 100 bo‘lsin.'); end if; update polyglot.settings set weights=x where one;
 when 'rules' then select jsonb_object_agg(q,coalesce(d->>q,(select rules->>q from polyglot.settings))::int) into x from unnest(array['p','l','5','4','3','2','h5','h4','h3','h2'])q; if exists(select 1 from jsonb_each(x) e where e.value='null' or(e.value#>>'{}')::int not between 0 and 1000) then perform polyglot.err('Raqam noto‘g‘ri.'); end if; update polyglot.settings set rules=x where one;
 when 'nop' then select jsonb_object_agg(q,(d->>q)::int) into x from unnest(array['same','stair','half','pair','triple','tail','plain'])q; if exists(select 1 from jsonb_each(x) e where e.value='null' or(e.value#>>'{}')::int<1) then perform polyglot.err('Narx noto‘g‘ri.'); end if; update polyglot.settings set nop=x where one;
 when 'saveAdmin' then perform polyglot.set_account('admin',me,d->>'login',d->>'pass');
 when 'clearDemo' then if not(select demo from polyglot.settings) then perform polyglot.err('Baza allaqachon ishchi holatda.'); end if;
  delete from polyglot.accounts where role<>'admin'; delete from polyglot.sessions where role<>'admin'; delete from polyglot.payments where true; delete from polyglot.salaries where true; delete from polyglot.expenses where true; delete from polyglot.students where true; delete from polyglot.groups where true; delete from polyglot.teachers where true; delete from polyglot.items where true; delete from polyglot.deleted where true; delete from polyglot.trials where true; delete from polyglot.news where true; delete from polyglot.nos where true; alter sequence polyglot.no_seq restart; update polyglot.settings set demo=false where one;
 else perform polyglot.err('Noma’lum amal.'); end case;
 return null; end $$;

create function public.polyglot_login(p_login text,p_pass text) returns jsonb language plpgsql security definer set search_path=polyglot,extensions,pg_temp as $$
declare a accounts; l text:=left(lower(trim(p_login)),60); tk text; begin
 delete from attempts where at<now()-interval '1 hour'; delete from sessions where expires<now();
 if(select count(*) from attempts where login=l and at>now()-interval '5 minutes')>=8 then return jsonb_build_object('error','Juda ko‘p xato urinish. 5 daqiqadan keyin qayta kiring.'); end if;
 select * into a from accounts where login=l;
 if crypt(left(p_pass,60),coalesce(a.pass,'$2a$10$abcdefghijklmnopqrstuuJ8Xh0mV7lq0xqv0b8nq8nq8nq8nq8nq')) is distinct from a.pass or a.pass is null then insert into attempts values(l); return jsonb_build_object('error','Login yoki parol noto‘g‘ri.'); end if;
 if a.role='student' and not(select active from students where id=a.ref) then return jsonb_build_object('error','Bu o‘quvchi hozir o‘qimayapti. Adminga murojaat qiling.'); end if;
 delete from attempts where login=l; tk:=encode(gen_random_bytes(32),'hex');
 insert into sessions values(digest(tk,'sha256'),a.role,a.ref,now()+interval '30 days');
 return jsonb_build_object('token',tk,'state',state(a.role,a.ref)); end $$;
create function public.polyglot_api(p_token text,p_op text,p_data jsonb default '{}') returns jsonb language plpgsql security definer set search_path=polyglot,extensions,pg_temp as $$
declare s sessions; x jsonb; begin
 select * into s from sessions where token=digest(coalesce(p_token,''),'sha256') and expires>now();
 if s.role is null then return jsonb_build_object('error','SESSION'); end if;
 if p_op='logout' then delete from sessions where token=s.token; return '{}'; end if;
 x:=do_op(s.role,s.ref,p_op,coalesce(p_data,'{}'));
 return jsonb_build_object('result',x)||case when p_op in('day','setAtt','setGrade','student','mySalary','payroll','saveRate','paySalary','delSalary','finance','saveExpense','delExpense','newFile','getFile','hwList','hwGet','testList','testGet','testStart','testAns','pics','examMarks') then '{}' else jsonb_build_object('state',state(s.role,s.ref)) end;
end $$;
revoke all on all functions in schema polyglot from public;
revoke all on function public.polyglot_login(text,text),public.polyglot_api(text,text,jsonb) from public;
grant execute on function public.polyglot_login(text,text),public.polyglot_api(text,text,jsonb) to anon;
-- ===== Level kitoblari va uy vazifasi =====
-- Fayl o'zi Storage'da turadi (level-books, homework-files bucketlari, ikkalasi yopiq). Bu yerda uning egasi va yo'li.
create table polyglot.files(id text primary key default polyglot.uid(),bucket text not null,path text not null unique,name text not null,mime text not null,size bigint not null check(size>0),kind text not null check(kind in('book','task','answer')),by_role text not null,by_ref text not null,created timestamptz not null default now());
create index on polyglot.files(by_role,by_ref,created);
create table polyglot.level_materials(id text primary key default polyglot.uid(),level_id text not null references polyglot.levels on delete cascade,title text not null check(title<>''),file_id text not null references polyglot.files,by_role text not null,by_ref text not null,by_name text not null,created timestamptz not null default now());
create index on polyglot.level_materials(level_id);create index on polyglot.level_materials(file_id);
create table polyglot.homework_assignments(id text primary key default polyglot.uid(),group_id text not null references polyglot.groups on delete cascade,level_id text references polyglot.levels on delete set null,title text not null check(title<>''),body text not null default '',pages text not null default '',material_id text references polyglot.level_materials on delete set null,file_id text references polyglot.files,day date not null,due timestamptz not null,by_role text not null,by_ref text not null,by_name text not null,created timestamptz not null default now());
create index on polyglot.homework_assignments(group_id,day);create index on polyglot.homework_assignments(level_id);create index on polyglot.homework_assignments(material_id);create index on polyglot.homework_assignments(file_id);
create table polyglot.homework_submissions(id text primary key default polyglot.uid(),assignment_id text not null references polyglot.homework_assignments on delete cascade,student_id text not null references polyglot.students on delete cascade,body text not null default '',file_id text references polyglot.files,at timestamptz not null default now(),late bool not null,score int check(score between 0 and 100),comment text not null default '',returned bool not null default false,graded_at timestamptz,unique(assignment_id,student_id));
create index on polyglot.homework_submissions(student_id);create index on polyglot.homework_submissions(file_id);

-- Testlar: savollar [{q,o:[variantlar],a:to'g'ri variant raqami}]. n3,n4,n5: shu bahoga kamida nechta to'g'ri javob kerak
create table polyglot.tests(id text primary key default polyglot.uid(),group_id text not null references polyglot.groups on delete cascade,title text not null check(title<>''),body text not null default '',minutes int not null check(minutes between 1 and 300),due timestamptz not null,n3 int not null check(n3>0),n4 int not null check(n4>=n3),n5 int not null check(n5>=n4),questions jsonb not null check(jsonb_typeof(questions)='array'),by_role text not null,by_ref text not null,by_name text not null,created timestamptz not null default now());
create index on polyglot.tests(group_id,created);
-- Har o'quvchiga bitta urinish (unique). Vaqtni server hisoblaydi: ends o'tgach javob qabul qilinmaydi
create table polyglot.test_tries(id text primary key default polyglot.uid(),test_id text not null references polyglot.tests on delete cascade,student_id text not null references polyglot.students on delete cascade,started timestamptz not null default now(),ends timestamptz not null,answers jsonb not null default '{}',done timestamptz,score int,mark int,unique(test_id,student_id));
create index on polyglot.test_tries(student_id);create index on polyglot.test_tries(ends) where done is null;

-- Dars jurnali: har guruhda qaysi kuni qaysi mavzu o'tilgani (kelajak sanadagi mavzu o'quvchiga kuni kelganda ko'rinadi)
create table polyglot.lessons(id text primary key default polyglot.uid(),group_id text not null references polyglot.groups on delete cascade,title text not null check(title<>''),body text not null default '',pages text not null default '',material_id text references polyglot.level_materials on delete set null,file_id text references polyglot.files,day date not null,by_role text not null,by_ref text not null,by_name text not null,created timestamptz not null default now());
create index on polyglot.lessons(group_id,day);create index on polyglot.lessons(material_id);create index on polyglot.lessons(file_id);
-- Qator darajasidagi ruxsatlar (state va lms_op shularni ishlatadi)
create function polyglot.runs_group(r text,me text,g text) returns bool language sql stable as $$ select exists(select 1 from polyglot.groups x where x.id=g and((r='admin' and polyglot.in_branch(me,x.branch_id)) or(r='teacher' and x.teacher_id=me))) $$;
create function polyglot.runs_student(r text,me text,s text) returns bool language sql stable as $$ select exists(select 1 from polyglot.member m where m.student_id=s and polyglot.runs_group(r,me,m.group_id)) $$;
-- s faol o'quvchi va g guruhida o'qiydi
create function polyglot.in_group(s text,g text) returns bool language sql stable as $$ select exists(select 1 from polyglot.member m join polyglot.students z on z.id=m.student_id where z.id=s and z.active and m.group_id=g) $$;
create function polyglot.sees_level(r text,me text,l text) returns bool language sql stable as $$ select case r when 'admin' then true
 when 'teacher' then exists(select 1 from polyglot.groups where teacher_id=me and level_id=l) or exists(select 1 from polyglot.levels where id=l and by_role='teacher' and by_ref=me)
 else exists(select 1 from polyglot.groups g where g.level_id=l and polyglot.in_group(me,g.id)) end $$;
create function polyglot.sees_hw(r text,me text,a text) returns bool language sql stable as $$ select exists(select 1 from polyglot.homework_assignments h where h.id=a and case when r='student' then polyglot.in_group(me,h.group_id) or exists(select 1 from polyglot.homework_submissions where assignment_id=a and student_id=me) else polyglot.runs_group(r,me,h.group_id) end) $$;
create function polyglot.owns(r text,me text,br text,bf text) returns bool language sql immutable as $$ select(r='admin' and me='admin') or(r=br and me=bf) $$;
create function polyglot.sees_file(r text,me text,f text) returns bool language sql stable as $$ select exists(select 1 from polyglot.level_materials where file_id=f and polyglot.sees_level(r,me,level_id))
 or exists(select 1 from polyglot.homework_assignments where file_id=f and polyglot.sees_hw(r,me,id))
 or exists(select 1 from polyglot.lessons l where l.file_id=f and case when r='student' then l.day<=polyglot.today() and polyglot.in_group(me,l.group_id) else polyglot.runs_group(r,me,l.group_id) end)
 or exists(select 1 from polyglot.homework_submissions u join polyglot.homework_assignments h on h.id=u.assignment_id where u.file_id=f and case when r='student' then u.student_id=me else polyglot.runs_group(r,me,h.group_id) end) $$;
create function polyglot.my_name(r text,me text) returns text language sql stable as $$ select coalesce(case r when 'teacher' then(select name from polyglot.teachers where id=me) when 'admin' then(select name from polyglot.admins where id=me) end,'Bosh admin') $$;
-- Yangi yuklangan fayl faqat egasiga va 2 soat ichida biriktiriladi (3 soatdan keyin egasiz fayl o'chiriladi)
create function polyglot.new_file_ok(r text,me text,f text,k text) returns bool language sql stable as $$ select exists(select 1 from polyglot.files where id=f and kind=k and by_role=r and by_ref=me and created>now()-interval '2 hours') $$;
create function polyglot.lms_state(r text,me text) returns jsonb language sql stable as $$ select jsonb_build_object(
 'levels',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'note',note,'price',case when r='admin' then price end,'open',polyglot.sees_level(r,me,id),'mine',r<>'student' and polyglot.owns(r,me,by_role,by_ref)) order by ord),'[]') from polyglot.levels where r<>'student' or polyglot.sees_level(r,me,id)),
 'materials',(select coalesce(jsonb_agg(jsonb_build_object('id',m.id,'levelId',m.level_id,'title',m.title,'fileId',m.file_id,'mime',f.mime,'size',f.size,'by',m.by_name,'mine',r<>'student' and polyglot.owns(r,me,m.by_role,m.by_ref)) order by m.title),'[]') from polyglot.level_materials m join polyglot.files f on f.id=m.file_id where polyglot.sees_level(r,me,m.level_id)),
 'hwN',case when r='student' then(select count(*) from polyglot.homework_assignments h left join polyglot.homework_submissions u on u.assignment_id=h.id and u.student_id=me where polyglot.in_group(me,h.group_id) and h.due>now() and(u.id is null or u.returned))+(select count(*) from polyglot.tests t left join polyglot.test_tries y on y.test_id=t.id and y.student_id=me where polyglot.in_group(me,t.group_id) and case when y.id is null then t.due>now() else y.done is null and y.ends>now() end)
  else(select count(*) from polyglot.homework_submissions u join polyglot.homework_assignments h on h.id=u.assignment_id where u.score is null and not u.returned and polyglot.runs_group(r,me,h.group_id)) end) $$;
create function polyglot.hw_json(h polyglot.homework_assignments) returns jsonb language sql stable as $$ select jsonb_build_object('id',h.id,'groupId',h.group_id,'levelId',coalesce(h.level_id,''),'title',h.title,'body',h.body,'pages',h.pages,'materialId',coalesce(h.material_id,''),'day',h.day,'due',to_char(h.due at time zone 'Asia/Tashkent','YYYY-MM-DD"T"HH24:MI'),'over',h.due<now(),'by',h.by_name,
 'book',(select jsonb_build_object('title',m.title,'fileId',m.file_id,'mime',f.mime) from polyglot.level_materials m join polyglot.files f on f.id=m.file_id where m.id=h.material_id),'file',(select jsonb_build_object('id',id,'name',name,'mime',mime,'size',size) from polyglot.files where id=h.file_id)) $$;
create function polyglot.sub_json(u polyglot.homework_submissions) returns jsonb language sql stable as $$ select case when u.id is null then null else jsonb_build_object('id',u.id,'body',u.body,'at',to_char(u.at at time zone 'Asia/Tashkent','YYYY-MM-DD"T"HH24:MI'),'late',u.late,'score',u.score,'comment',u.comment,'returned',u.returned,'file',(select jsonb_build_object('id',id,'name',name,'mime',mime,'size',size) from polyglot.files where id=u.file_id)) end $$;

create function polyglot.les_json(h polyglot.lessons) returns jsonb language sql stable as $$ select jsonb_build_object('id',h.id,'groupId',h.group_id,'title',h.title,'body',h.body,'pages',h.pages,'materialId',coalesce(h.material_id,''),'day',h.day,'by',h.by_name,
 'book',(select jsonb_build_object('title',m.title,'fileId',m.file_id,'mime',f.mime) from polyglot.level_materials m join polyglot.files f on f.id=m.file_id where m.id=h.material_id),'file',(select jsonb_build_object('id',id,'name',name,'mime',mime,'size',size) from polyglot.files where id=h.file_id)) $$;
create function polyglot.lms_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$
declare i text:=nullif(d->>'id',''); f polyglot.files; h polyglot.homework_assignments; u polyglot.homework_submissions; st polyglot.students; lv text:=nullif(d->>'levelId',''); gr text:=nullif(d->>'groupId',''); fl text:=nullif(d->>'fileId',''); mt text:=nullif(d->>'materialId',''); tt text:=left(trim(coalesce(d->>'title','')),200); du timestamptz; dy date; n int; gs text[]; k text; ex text; mm text; mx bigint; x jsonb;
begin
 if op='newFile' then k:=d->>'kind'; ex:=lower(substring(coalesce(d->>'name','') from '\.([A-Za-z0-9]{2,5})$'));
  if k is null or k not in('book','task','answer') or(k='answer')<>(r='student') then perform polyglot.err('Ruxsat yo‘q.'); end if;
  mm:=case ex when 'pdf' then 'application/pdf' when 'epub' then 'application/epub+zip' when 'doc' then 'application/msword' when 'docx' then 'application/vnd.openxmlformats-officedocument.wordprocessingml.document' when 'ppt' then 'application/vnd.ms-powerpoint' when 'pptx' then 'application/vnd.openxmlformats-officedocument.presentationml.presentation'
   when 'mp3' then 'audio/mpeg' when 'm4a' then 'audio/mp4' when 'wav' then 'audio/wav' when 'ogg' then 'audio/ogg' when 'jpg' then 'image/jpeg' when 'jpeg' then 'image/jpeg' when 'png' then 'image/png' when 'webp' then 'image/webp' end;
  if mm is null then perform polyglot.err('Bu turdagi faylni yuklab bo‘lmaydi. PDF, Word, PowerPoint, EPUB, rasm yoki audio tanlang.'); end if;
  mx:=case k when 'book' then 50 else 20 end;
  if coalesce((d->>'size')::bigint,0)<1 or(d->>'size')::bigint>mx*1048576 then perform polyglot.err('Fayl '||mx||' MB dan oshmasin.'); end if;
  if(select count(*) from polyglot.files where by_role=r and by_ref=me and created>now()-interval '1 day')>=(case r when 'student' then 30 else 200 end) then perform polyglot.err('Bugun juda ko‘p fayl yuklandi. Ertaga urinib ko‘ring.'); end if;
  insert into polyglot.files(bucket,path,name,mime,size,kind,by_role,by_ref) values(case k when 'book' then 'level-books' else 'homework-files' end,k||'/'||polyglot.uid()||'.'||ex,left(regexp_replace(d->>'name','[[:cntrl:]"\\/]','_','g'),200),mm,(d->>'size')::bigint,k,r,me) returning * into f;
  return jsonb_build_object('id',f.id,'bucket',f.bucket,'path',f.path,'mime',f.mime);
 elsif op='getFile' then select * into f from polyglot.files where id=i; if f.id is null or not polyglot.sees_file(r,me,i) then perform polyglot.err('Fayl topilmadi.'); end if;
  return jsonb_build_object('bucket',f.bucket,'path',f.path,'name',f.name,'mime',f.mime);
 elsif op='hwList' then return(select coalesce(jsonb_agg(z.j order by z.day desc,z.created desc),'[]') from(select a.day,a.created,polyglot.hw_json(a)||case when r='student' then jsonb_build_object('my',(select polyglot.sub_json(q) from polyglot.homework_submissions q where q.assignment_id=a.id and q.student_id=me))
   else(select jsonb_build_object('sub',count(*),'todo',count(*) filter(where q.score is null and not q.returned),'n',(select count(*) from polyglot.member m join polyglot.students z on z.id=m.student_id where z.active and m.group_id=a.group_id)) from polyglot.homework_submissions q where q.assignment_id=a.id) end j
   from polyglot.homework_assignments a where(gr is null or a.group_id=gr) and(lv is null or a.level_id=lv) and a.day>polyglot.today()-60 and polyglot.sees_hw(r,me,a.id) order by a.day desc,a.created desc limit 200)z);
 elsif op='lesList' then if r='student' then gr:=coalesce(gr,(select group_id from polyglot.students where id=me)); if not polyglot.in_group(me,gr) then gr:=null; end if; elsif not polyglot.runs_group(r,me,gr) then perform polyglot.err('Bu guruh sizniki emas.'); end if;
  return(select coalesce(jsonb_agg(z.j order by z.day desc,z.created),'[]') from(select l.day,l.created,polyglot.les_json(l) j from polyglot.lessons l where l.group_id=gr and(r<>'student' or l.day<=polyglot.today()) order by l.day desc,l.created desc limit 300)z);
 elsif op='submitHw' then if r<>'student' then perform polyglot.err('Ruxsat yo‘q.'); end if;
  select * into st from polyglot.students where id=me; select * into h from polyglot.homework_assignments where id=i;
  if h.id is null or not polyglot.in_group(me,h.group_id) then perform polyglot.err('Vazifa topilmadi.'); end if;
  if coalesce(trim(d->>'body'),'')='' and fl is null then perform polyglot.err('Javob yozing yoki fayl qo‘shing.'); end if;
  insert into polyglot.homework_submissions(assignment_id,student_id,late) values(i,me,now()>h.due) on conflict(assignment_id,student_id) do nothing;
  select * into u from polyglot.homework_submissions where assignment_id=i and student_id=me for update;
  if u.score is not null then perform polyglot.err('Vazifa baholangan, endi o‘zgartirib bo‘lmaydi.'); end if;
  if fl is not null and fl is distinct from u.file_id and not polyglot.new_file_ok(r,me,fl,'answer') then perform polyglot.err('Faylni qaytadan yuklang.'); end if;
  update polyglot.homework_submissions set body=left(trim(coalesce(d->>'body','')),5000),file_id=fl,at=now(),late=now()>h.due,returned=false where id=u.id; return null;
 end if;
 if r='student' then perform polyglot.err('Ruxsat yo‘q.'); end if;
 case op
 when 'saveLevel' then if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Level nomini yozing.'); end if;
  if exists(select 1 from polyglot.levels where lower(name)=lower(trim(d->>'name')) and id is distinct from i) then perform polyglot.err('Bunday level bor.'); end if;
  if i is null then insert into polyglot.levels(name,note,by_role,by_ref) values(left(trim(d->>'name'),40),left(trim(coalesce(d->>'note','')),300),r,me);
  else update polyglot.levels set name=left(trim(d->>'name'),40),note=left(trim(coalesce(d->>'note','')),300) where id=i and polyglot.owns(r,me,by_role,by_ref); if not found then perform polyglot.err('Buni faqat qo‘shgan odam yoki bosh admin o‘zgartira oladi.'); end if; end if;
 when 'delLevel' then if exists(select 1 from polyglot.groups where level_id=i) then perform polyglot.err('Bu levelda guruh bor. Avval guruhlarga boshqa level tanlang.'); end if;
  if exists(select 1 from polyglot.level_materials where level_id=i and not polyglot.owns(r,me,by_role,by_ref)) then perform polyglot.err('Bu levelda boshqalar yuklagan kitob bor.'); end if;
  delete from polyglot.levels where id=i and polyglot.owns(r,me,by_role,by_ref); if not found then perform polyglot.err('Buni faqat qo‘shgan odam yoki bosh admin o‘zgartira oladi.'); end if;
 when 'saveMaterial' then if tt='' then perform polyglot.err('Nomini yozing.'); end if;
  if lv is null or not exists(select 1 from polyglot.levels where id=lv) or not polyglot.sees_level(r,me,lv) then perform polyglot.err('Levelni tanlang.'); end if;
  if i is null then if not polyglot.new_file_ok(r,me,fl,'book') then perform polyglot.err('Faylni qaytadan yuklang.'); end if;
   insert into polyglot.level_materials(level_id,title,file_id,by_role,by_ref,by_name) values(lv,tt,fl,r,me,polyglot.my_name(r,me));
  else update polyglot.level_materials set title=tt,level_id=lv where id=i and polyglot.owns(r,me,by_role,by_ref); if not found then perform polyglot.err('Buni faqat qo‘shgan odam yoki bosh admin o‘zgartira oladi.'); end if; end if;
 when 'delMaterial' then delete from polyglot.level_materials where id=i and polyglot.owns(r,me,by_role,by_ref); if not found then perform polyglot.err('Buni faqat qo‘shgan odam yoki bosh admin o‘zgartira oladi.'); end if;
 when 'saveLesson','delLesson' then
  if i is not null then select group_id,material_id,file_id into h.group_id,h.material_id,h.file_id from polyglot.lessons where id=i for update; gr:=h.group_id; end if;
  if(i is null and op='delLesson') or(i is not null and gr is null) then perform polyglot.err('Mavzu topilmadi.'); end if;
  if not polyglot.runs_group(r,me,gr) then perform polyglot.err('Bu guruh sizniki emas.'); end if;
  if op='delLesson' then delete from polyglot.lessons where id=i; return null; end if;
  if tt='' then perform polyglot.err('Mavzu nomini yozing.'); end if;
  dy:=coalesce((d->>'day')::date,polyglot.today());
  if mt is not null and mt is distinct from h.material_id and not exists(select 1 from polyglot.level_materials m join polyglot.groups g on g.level_id=m.level_id where m.id=mt and g.id=gr) then perform polyglot.err('Kitob shu guruh levelidan bo‘lsin.'); end if;
  if fl is not null and fl is distinct from h.file_id and not polyglot.new_file_ok(r,me,fl,'task') then perform polyglot.err('Faylni qaytadan yuklang.'); end if;
  if i is null then insert into polyglot.lessons(group_id,title,body,pages,material_id,file_id,day,by_role,by_ref,by_name) values(gr,tt,left(trim(coalesce(d->>'body','')),5000),left(trim(coalesce(d->>'pages','')),100),mt,fl,dy,r,me,polyglot.my_name(r,me));
  else update polyglot.lessons set title=tt,body=left(trim(coalesce(d->>'body','')),5000),pages=left(trim(coalesce(d->>'pages','')),100),material_id=mt,file_id=fl,day=dy where id=i; end if;
 when 'saveHw' then if tt='' then perform polyglot.err('Vazifa nomini yozing.'); end if;
  du:=(d->>'due')::timestamp at time zone 'Asia/Tashkent'; dy:=coalesce((d->>'day')::date,polyglot.today()); if du is null then perform polyglot.err('Muddatni tanlang.'); end if;
  if i is not null then select * into h from polyglot.homework_assignments where id=i for update; if h.id is null or not polyglot.runs_group(r,me,h.group_id) then perform polyglot.err('Vazifa topilmadi.'); end if; gs:=array[h.group_id];
  else if du<=now() then perform polyglot.err('Muddat hozirdan keyin bo‘lsin.'); end if;
   select array_agg(id) into gs from polyglot.groups where(case when gr is not null then id=gr else level_id=lv end) and polyglot.runs_group(r,me,id);
   if gs is null then perform polyglot.err(case when gr is null then 'Bu levelda sizning guruhingiz yo‘q.' else 'Bu guruh sizniki emas.' end); end if; end if;
  if mt is not null and mt is distinct from h.material_id and exists(select 1 from polyglot.groups g where g.id=any(gs) and not exists(select 1 from polyglot.level_materials m where m.id=mt and m.level_id=g.level_id)) then perform polyglot.err('Kitob shu guruh levelidan bo‘lsin.'); end if;
  if fl is not null and fl is distinct from h.file_id and not polyglot.new_file_ok(r,me,fl,'task') then perform polyglot.err('Faylni qaytadan yuklang.'); end if;
  if i is null then insert into polyglot.homework_assignments(group_id,level_id,title,body,pages,material_id,file_id,day,due,by_role,by_ref,by_name) select id,level_id,tt,left(trim(coalesce(d->>'body','')),5000),left(trim(coalesce(d->>'pages','')),100),mt,fl,dy,du,r,me,polyglot.my_name(r,me) from polyglot.groups where id=any(gs); return jsonb_build_object('count',cardinality(gs));
  else update polyglot.homework_assignments set title=tt,body=left(trim(coalesce(d->>'body','')),5000),pages=left(trim(coalesce(d->>'pages','')),100),material_id=mt,file_id=fl,day=dy,due=du where id=i; end if;
 when 'hwGet','delHw' then select * into h from polyglot.homework_assignments where id=i; if h.id is null or not polyglot.runs_group(r,me,h.group_id) then perform polyglot.err('Vazifa topilmadi.'); end if;
  if op='delHw' then delete from polyglot.homework_assignments where id=i; return null; end if;
  return polyglot.hw_json(h)||jsonb_build_object('students',(select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'sub',polyglot.sub_json(q)) order by s.name),'[]') from polyglot.students s left join polyglot.homework_submissions q on q.assignment_id=i and q.student_id=s.id where polyglot.in_group(s.id,h.group_id) or q.id is not null));
 when 'gradeHw' then select q.* into u from polyglot.homework_submissions q join polyglot.homework_assignments a on a.id=q.assignment_id where q.id=i and polyglot.runs_group(r,me,a.group_id) for update of q; if u.id is null then perform polyglot.err('Javob topilmadi.'); end if;
  n:=(d->>'score')::int; if n not between 0 and 100 then perform polyglot.err('Ball 0 dan 100 gacha bo‘lsin.'); end if;
  if n is null and coalesce(trim(d->>'comment'),'')='' then perform polyglot.err('Qaytarish uchun izoh yozing.'); end if;
  if u.score is distinct from n and u.score is not null then perform polyglot.old_mark(r,me,u.graded_at); end if;
  update polyglot.homework_submissions set score=n,comment=left(trim(coalesce(d->>'comment','')),1000),returned=n is null,graded_at=case when u.score is not distinct from n then graded_at else now() end where id=i;
  perform polyglot.set_coin(u.student_id,'h|'||u.assignment_id,case when n is null then 0 else(select(rules->>('h'||polyglot.five(n)))::int from polyglot.settings) end,'Uy vazifasi: '||n||' ball',coalesce((select date from polyglot.coins where student_id=u.student_id and key='h|'||u.assignment_id),polyglot.today()));
 else perform polyglot.err('Noma’lum amal.'); end case;
 return null; end $$;

-- Hech qayerga biriktirilmagan fayllar: fayl xizmati Storage'dan o'chirib, keyin p_done bilan tasdiqlaydi
create function public.polyglot_files_gc(p_done text[] default '{}') returns jsonb language plpgsql security definer set search_path=polyglot,extensions,pg_temp as $$ begin
 delete from files f where id=any(p_done) and created<now()-interval '3 hours' and not exists(select 1 from level_materials where file_id=f.id) and not exists(select 1 from homework_assignments where file_id=f.id) and not exists(select 1 from homework_submissions where file_id=f.id) and not exists(select 1 from lessons where file_id=f.id);
 return(select coalesce(jsonb_agg(jsonb_build_object('id',id,'bucket',bucket,'path',path)),'[]') from(select * from files f where created<now()-interval '3 hours' and not exists(select 1 from level_materials where file_id=f.id) and not exists(select 1 from homework_assignments where file_id=f.id) and not exists(select 1 from homework_submissions where file_id=f.id) and not exists(select 1 from lessons where file_id=f.id) limit 50)z); end $$;

-- RLS: jadvallarga to'g'ridan-to'g'ri kirish yopiq (siyosat yo'q = hech kimga ruxsat yo'q). Yagona yo'l: polyglot_login / polyglot_api.
do $$ declare t text; begin for t in select tablename from pg_tables where schemaname='polyglot' loop execute format('alter table polyglot.%I enable row level security',t); end loop;
 if not exists(select 1 from pg_roles where rolname='service_role') then create role service_role nologin; end if;
 revoke all on all functions in schema polyglot from public; revoke all on function public.polyglot_files_gc(text[]) from public,anon;
 if exists(select 1 from pg_roles where rolname='authenticated') then revoke all on function public.polyglot_files_gc(text[]) from authenticated; end if;
 grant execute on function public.polyglot_files_gc(text[]),public.polyglot_api(text,text,jsonb) to service_role;
 -- Supabase Storage: yopiq bucketlar. storage.objects uchun siyosat yo'q, faylga faqat polyglot-files funksiyasi havola beradi.
 if to_regclass('storage.buckets') is not null then
  insert into storage.buckets(id,name,public,file_size_limit,allowed_mime_types) select b,b,false,m*1048576,array['application/pdf','application/epub+zip','application/msword','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.ms-powerpoint','application/vnd.openxmlformats-officedocument.presentationml.presentation','audio/mpeg','audio/mp4','audio/wav','audio/ogg','image/jpeg','image/png','image/webp'] from(values('level-books',50),('homework-files',20))z(b,m) on conflict(id) do update set public=false,file_size_limit=excluded.file_size_limit,allowed_mime_types=excluded.allowed_mime_types;
 end if; end $$;

-- ===== Telegram xabarlari (ota-onalarga) =====
-- att va grades triggerlari navbatga yozadi, polyglot-telegram funksiyasi yuboradi. Xabar 10 daqiqa kutadi: xato belgi shu orada tuzatilsa, ketmaydi.
alter table polyglot.settings add column tg jsonb not null default '{"bot":"","absent":true,"grade":true,"debt":true,"task":true,"pay":true,"days":[5,20]}';
create table polyglot.tg_links(code text primary key,student_id text not null references polyglot.students on delete cascade,expires timestamptz not null);
create index on polyglot.tg_links(student_id);
create table polyglot.tg_chats(chat bigint,student_id text references polyglot.students on delete cascade,at timestamptz not null default now(),primary key(chat,student_id));
create index on polyglot.tg_chats(student_id);
create table polyglot.tg_queue(id bigserial primary key,chat bigint not null,student_id text not null references polyglot.students on delete cascade,kind text not null check(kind in('absent','fix','grade','hw','task','debt','pay','payfix','fee','price','exam','examr','examx','testn','test','mark')),key text not null,send_at timestamptz not null,sent_at timestamptz,tries int not null default 0,unique(chat,student_id,kind,key));
create index on polyglot.tg_queue(student_id);create index on polyglot.tg_queue(send_at) where sent_at is null;
alter table polyglot.tg_links enable row level security;alter table polyglot.tg_chats enable row level security;alter table polyglot.tg_queue enable row level security;

create function polyglot.tg_push(s text,kd text,k text) returns void language sql as $$
 insert into polyglot.tg_queue(chat,student_id,kind,key,send_at) select chat,s,kd,k,now()+interval '10 minutes' from polyglot.tg_chats where student_id=s
 on conflict(chat,student_id,kind,key) do update set send_at=excluded.send_at,sent_at=null,tries=0 where excluded.kind in('grade','hw','fee','exam','test','mark') $$;
create function polyglot.tg_att() returns trigger language plpgsql as $$ declare k text; begin
 if tg_op='DELETE' then delete from polyglot.tg_queue where student_id=old.student_id and kind='absent' and key=old.group_id||'|'||old.date and sent_at is null; return null; end if;
 if new.date<polyglot.today()-1 then return null; end if; k:=new.group_id||'|'||new.date;
 if new.v='a' then delete from polyglot.tg_queue where student_id=new.student_id and kind='fix' and key=k and sent_at is null;
  if(select (tg->>'absent')::bool from polyglot.settings) then perform polyglot.tg_push(new.student_id,'absent',k); end if;
 else delete from polyglot.tg_queue where student_id=new.student_id and kind='absent' and key=k and sent_at is null;
  if exists(select 1 from polyglot.tg_queue where student_id=new.student_id and kind='absent' and key=k) then perform polyglot.tg_push(new.student_id,'fix',k); end if;
 end if; return null; end $$;
create trigger tg_att after insert or delete or update of v on polyglot.att for each row execute function polyglot.tg_att();
create function polyglot.tg_grade() returns trigger language plpgsql as $$ begin
 if tg_op='DELETE' then delete from polyglot.tg_queue where student_id=old.student_id and kind='grade' and key=old.group_id||'|'||old.date and sent_at is null; return null; end if;
 if new.date<polyglot.today()-1 or(tg_op='UPDATE' and new.score=old.score) then return null; end if;
 if(select (tg->>'grade')::bool from polyglot.settings) then perform polyglot.tg_push(new.student_id,'grade',new.group_id||'|'||new.date); end if; return null; end $$;
create trigger tg_grade after insert or delete or update of score on polyglot.grades for each row execute function polyglot.tg_grade();

create function polyglot.tg_hw() returns trigger language plpgsql as $$ begin
 if new.score is null then delete from polyglot.tg_queue where student_id=new.student_id and kind='hw' and key=new.id and sent_at is null;
 elsif new.score is distinct from old.score and(select (tg->>'grade')::bool from polyglot.settings) then perform polyglot.tg_push(new.student_id,'hw',new.id); end if; return null; end $$;
create trigger tg_hw after update of score on polyglot.homework_submissions for each row execute function polyglot.tg_hw();
create function polyglot.uz_day(d date) returns text language sql immutable as $$ select extract(day from d)||'-'||(array['yanvar','fevral','mart','aprel','may','iyun','iyul','avgust','sentabr','oktabr','noyabr','dekabr'])[extract(month from d)::int] $$;
create function polyglot.tg_task() returns trigger language plpgsql as $$ begin
 if(select (tg->>'task')::bool from polyglot.settings) then perform polyglot.tg_push(id,'task',new.id) from polyglot.students where polyglot.in_group(id,new.group_id); end if; return null; end $$;
create trigger tg_task after insert on polyglot.homework_assignments for each row execute function polyglot.tg_task();
create function polyglot.uz_sum(n int) returns text language sql immutable as $$ select replace(to_char(n,'FM999,999,999,999'),',',' ')||' so‘m' $$;
create function polyglot.uz_mon(d date) returns text language sql immutable as $$ select (array['yanvar','fevral','mart','aprel','may','iyun','iyul','avgust','sentabr','oktabr','noyabr','dekabr'])[extract(month from d)::int]||' '||extract(year from d) $$;
-- To'lov holati matni: qancha qoldi yoki oldindan to'lov qaysi oygacha yetadi (dasturdagi cover bilan bir xil hisob)
create function polyglot.pay_status(s text) returns text language plpgsql stable as $$ declare x int:=polyglot.debt(s); c date:=date_trunc('month',polyglot.today())::date; f int; b date; n int; h int; r int; begin
 if x>0 then return 'To‘lash kerak: yana '||polyglot.uz_sum(x)||'.'; elsif x=0 then return 'Qarz yo‘q, hammasi to‘langan.'; end if; x:=-x;
 select polyglot.fee(s),case when exists(select 1 from polyglot.charges where student_id=s and month=to_char(c,'YYYY-MM')) then c else(greatest(c,date_trunc('month',z.joined)::date)-interval '1 month')::date end,case when to_char(z.joined,'YYYY-MM')>to_char(c,'YYYY-MM') then polyglot.part(round(g.price*(100-z.discount)/100.0)::int,z.joined+1,to_char(z.joined,'YYYY-MM')) end into f,b,h from polyglot.students z join polyglot.groups g on g.id=z.group_id where z.id=s and z.active and not z.trial;
 if coalesce(f,0)=0 then return 'Oldindan to‘langan: '||polyglot.uz_sum(x)||'.'; end if; h:=f-coalesce(h,f); n:=(x+h)/f; r:=case when n>0 then(x+h)%f else x end;
 return 'Oldindan to‘langan: '||polyglot.uz_sum(x)||'.'||case when n>0 then E'\n'||polyglot.uz_mon((b+n*interval '1 month')::date)||' oxirigacha yopilgan.' else '' end||case when r>0 then E'\n'||polyglot.uz_mon((b+(n+1)*interval '1 month')::date)||' uchun '||polyglot.uz_sum(r)||' bor.' else '' end; end $$;
create function polyglot.tg_pay() returns trigger language plpgsql as $$ begin
 if tg_op='DELETE' then if old.student_id is null then return null; end if;
  delete from polyglot.tg_queue where student_id=old.student_id and kind='pay' and key=old.id and sent_at is null;
  if exists(select 1 from polyglot.tg_queue where student_id=old.student_id and kind='pay' and key=old.id) then perform polyglot.tg_push(old.student_id,'payfix',old.id||'|'||old.amount); end if; return null; end if;
 if new.date>=polyglot.today()-1 and(select (tg->>'pay')::bool from polyglot.settings) then perform polyglot.tg_push(new.student_id,'pay',new.id); end if; return null; end $$;
create trigger tg_pay after insert or delete on polyglot.payments for each row execute function polyglot.tg_pay();
-- Oylik to'lov xabari: ota-ona ulanganda, chegirma yoki guruh o'zgarib summa boshqa bo'lganda. Markaz narxi o'zgarsa 'price' xabari ketadi
create function polyglot.tg_fee() returns trigger language plpgsql as $$ declare a int; b int; i text; begin
 if tg_table_name='tg_chats' then insert into polyglot.tg_queue(chat,student_id,kind,key,send_at) values(new.chat,new.student_id,'fee','fee',now()) on conflict(chat,student_id,kind,key) do update set send_at=now(),sent_at=null,tries=0; return null; end if;
 if not(select (tg->>'pay')::bool from polyglot.settings) then return null; end if;
 if tg_table_name='groups' then if coalesce(current_setting('polyglot.bulk',true),'')<>'1' and new.price<>old.price then perform polyglot.tg_push(id,'fee','fee') from polyglot.students where polyglot.in_group(id,new.id); end if; return null; end if;
 if tg_table_name='enroll' then if tg_op='DELETE' then i:=old.student_id; else i:=new.student_id; end if;
  if polyglot.fee(i) is not null and(tg_op<>'UPDATE' or new.discount<>old.discount) then perform polyglot.tg_push(i,'fee','fee'); end if; return null; end if;
 if polyglot.fee(new.id) is null then return null; end if;
 select round(price*(100-new.discount)/100.0)::int into b from polyglot.groups where id=new.group_id; select round(price*(100-old.discount)/100.0)::int into a from polyglot.groups where id=old.group_id and old.active and not old.trial;
 if b is distinct from a then perform polyglot.tg_push(new.id,'fee','fee'); end if; return null; end $$;
create trigger tg_fee after insert on polyglot.tg_chats for each row execute function polyglot.tg_fee();
create trigger tg_fee after update of discount,group_id,active,trial on polyglot.students for each row execute function polyglot.tg_fee();
create trigger tg_fee after insert or delete or update of discount on polyglot.enroll for each row execute function polyglot.tg_fee();
create trigger tg_fee after update of price on polyglot.groups for each row execute function polyglot.tg_fee();
create function polyglot.price_op(d jsonb) returns void language plpgsql as $$ declare k text; v text; bad text:='Narxni raqam bilan yozing.'; begin
 perform polyglot.ensure_charges();
 if d->>'mode'='one' then if coalesce(d->>'one','') !~ '^\d{1,9}$' or(d->>'one')::int not between 1 and 100000000 then perform polyglot.err(bad); end if;
  update polyglot.settings set prices=prices||jsonb_build_object('mode','one','one',(d->>'one')::int) where one;
 elsif d->>'mode'='level' then for k,v in select * from jsonb_each_text(d->'levels') loop
   if coalesce(v,'')<>'' and(v !~ '^\d{1,9}$' or v::int not between 1 and 100000000) then perform polyglot.err(bad); end if; update polyglot.levels set price=nullif(v,'')::int where id=k; end loop;
  if exists(select 1 from polyglot.groups g join polyglot.levels l on l.id=g.level_id where l.price is null) then perform polyglot.err('Guruhi bor hamma levelga narx yozing.'); end if;
  update polyglot.settings set prices=prices||'{"mode":"level"}' where one;
 else perform polyglot.err('Noma’lum amal.'); end if;
 perform set_config('polyglot.bulk','1',true); update polyglot.groups set price=polyglot.price_for(level_id) where price<>polyglot.price_for(level_id); perform set_config('polyglot.bulk','0',true);
 delete from polyglot.tg_queue where kind='price' and sent_at is null;
 if coalesce((d->>'notify')::bool,false) then if coalesce(trim(d->>'note'),'')='' then perform polyglot.err('Xabar matnini yozing.'); end if;
  update polyglot.settings set prices=prices||jsonb_build_object('note',left(trim(d->>'note'),600)) where one;
  insert into polyglot.tg_queue(chat,student_id,kind,key,send_at) select c.chat,c.student_id,'price',extract(epoch from clock_timestamp())::text,now()+interval '10 minutes' from polyglot.tg_chats c join polyglot.students s on s.id=c.student_id where s.active and not s.trial; end if; end $$;
-- Matn yuborish paytida, bazaning hozirgi holatidan tuziladi. Xabar kerak bo'lmay qolgan bo'lsa, null
create function polyglot.tg_text(s text,kd text,k text) returns text language plpgsql stable as $$ declare nm text; gr text; dt date; w text; n int; begin
 select name into nm from polyglot.students where id=s;
 if kd='mark' then return polyglot.mark_text(s,k); end if;
 if kd in('testn','test') then return polyglot.test_text(s,kd,k); end if;
 if kd in('exam','examr','examx') then return polyglot.exam_text(s,kd,k); end if;
 if kd='hw' then select q.score,a.title into n,gr from polyglot.homework_submissions q join polyglot.homework_assignments a on a.id=q.assignment_id where q.id=k; if n is null then return null; end if;
  return '📗 '||nm||E'\n'||'Uy vazifasi, '||gr||': '||n||' ball ('||polyglot.five(n)||' baho)'; end if;
 if kd='task' then return(select '📝 '||nm||E'\n'||'Yangi uy vazifasi, '||g.name||': '||a.title||case when a.pages<>'' then ' ('||a.pages||'-bet)' else '' end||E'\n'||'Muddat: '||polyglot.uz_day((a.due at time zone 'Asia/Tashkent')::date)||', '||to_char(a.due at time zone 'Asia/Tashkent','HH24:MI')
  from polyglot.homework_assignments a join polyglot.groups g on g.id=a.group_id where a.id=k and polyglot.in_group(s,g.id) and a.due>now()); end if;
 if kd in('fee','price') then n:=polyglot.fee(s); if n is null then return null; end if;
  if exists(select 1 from polyglot.enroll where student_id=s) then w:=(select string_agg('• '||g.name||': '||polyglot.uz_sum(round(g.price*(100-m.discount)/100.0)::int)||case when m.discount>0 then ' ('||m.discount||'% chegirma bilan)' else '' end,E'\n' order by m.slot<>'',m.joined,g.name) from polyglot.member m join polyglot.groups g on g.id=m.group_id where m.student_id=s);
   if kd='fee' then return '📌 '||nm||E'\n'||'Oylik to‘lovingiz, hamma guruhlar uchun: '||polyglot.uz_sum(n)||E'.\n'||w||coalesce((select case when sum(amount)=n then '' else E'\n'||polyglot.uz_mon(polyglot.today())||' uchun: '||polyglot.uz_sum(sum(amount)::int)||'.' end from polyglot.charges where student_id=s and month=to_char(polyglot.today(),'YYYY-MM')),''); end if; end if;
  if kd='fee' then return(select '📌 '||nm||' ('||g.name||')'||E'\n'||'Oylik to‘lovingiz: '||polyglot.uz_sum(n)||'.'||case when z.discount>0 then E'\n'||'Kurs narxi '||polyglot.uz_sum(g.price)||', sizga '||z.discount||'% chegirma berilgan.' else '' end||coalesce((select case when amount=n then '' when amount=polyglot.part(n,polyglot.paid_from(z.joined,z.active_from),month) then E'\n'||polyglot.uz_mon(z.active_from)||' uchun: '||polyglot.uz_sum(amount)||case when amount=0 then ' (birinchi kun bepul).' else ' ('||polyglot.uz_day(polyglot.paid_from(z.joined,z.active_from))||'dan, faqat qolgan kunlar'||case when z.joined=z.active_from then ', birinchi kun bepul' else '' end||').' end else E'\n'||'Bu summa keyingi oydan hisoblanadi.' end from polyglot.charges where student_id=s and slot='' and month=to_char(polyglot.today(),'YYYY-MM')),'') from polyglot.students z join polyglot.groups g on g.id=z.group_id where z.id=s); end if;
  return(select '📢 '||(prices->>'note')||E'\n\n'||case when prices->>'mode'='level' then 'Oylik narxlar:'||E'\n'||(select string_agg('• '||l.name||': '||polyglot.uz_sum(l.price),E'\n' order by l.ord) from polyglot.levels l where l.price is not null) else 'Oylik narx, barcha levellar uchun: '||polyglot.uz_sum((prices->>'one')::int) end
   ||E'\n\n'||nm||' uchun oylik to‘lov: '||polyglot.uz_sum(n)||case when w is not null then E':\n'||w||E'\n\n' else(select case when discount>0 then ' ('||discount||'% chegirma bilan)' else '' end from polyglot.students where id=s)||E'.\n\n' end||'Savolingiz bo‘lsa, markazga murojaat qiling.'||E'\n'||'Hurmat bilan, '||'Smart Step School' from polyglot.settings); end if;
 if kd='pay' then return(select '💰 '||nm||E'\n'||'To‘lov qabul qilindi: '||polyglot.uz_sum(amount)||', '||polyglot.uz_day(date)||' ('||method||').'||E'\n'||polyglot.pay_status(s) from polyglot.payments where id=k and student_id=s); end if;
 if kd='payfix' then return '✅ Tuzatish: '||nm||E'\n'||polyglot.uz_sum(split_part(k,'|',2)::int)||' to‘lov xato yozilgan edi, bekor qilindi. Uzr so‘raymiz.'||E'\n'||polyglot.pay_status(s); end if;
 if kd='debt' then n:=polyglot.debt(s); if n<=0 then return null; end if;
  return '💳 '||nm||': to‘lov qarzi '||replace(to_char(n,'FM999,999,999,999'),',',' ')||' so‘m.'||E'\n'||'To‘lab bo‘lgan bo‘lsangiz, markazga xabar bering.'; end if;
 dt:=split_part(k,'|',2)::date; select name into gr from polyglot.groups where id=split_part(k,'|',1); if gr is null then return null; end if;
 w:=polyglot.uz_day(dt)||', '||gr;
 if kd='grade' then select score into n from polyglot.grades where student_id=s and date=dt and group_id=split_part(k,'|',1);
  return '📘 '||nm||E'\n'||w||': '||n||' ball ('||polyglot.five(n)||' baho)'; end if;
 if kd='absent' then return case when exists(select 1 from polyglot.att where student_id=s and date=dt and group_id=split_part(k,'|',1) and v='a') then '❗️ '||nm||' darsga kelmadi.'||E'\n'||w||E'\n'||'Sababini markazga xabar bering.' end; end if;
 return '✅ Tuzatish: '||nm||' darsga kelgan.'||E'\n'||w||E'\n'||'Oldingi xabar xato yuborilgan, uzr so‘raymiz.'; end $$;
-- Har daqiqada chaqiriladi: qarz kunlari navbatga yozadi, yuboradigan xabar bo'lsa true. Kechasi (21:00-8:00) yuborilmaydi
create function polyglot.tg_tick() returns bool language plpgsql as $$ declare c jsonb; l timestamp:=now() at time zone 'Asia/Tashkent'; begin
 perform polyglot.test_close(); select tg into c from polyglot.settings; if c->>'bot'='' or extract(hour from l) not between 8 and 20 then return false; end if;
 if(c->>'debt')::bool and extract(hour from l)>=10 and c->'days' @> to_jsonb(extract(day from l)::int) then perform polyglot.ensure_charges();
  insert into polyglot.tg_queue(chat,student_id,kind,key,send_at) select t.chat,s.id,'debt',l::date::text,now() from polyglot.tg_chats t join polyglot.students s on s.id=t.student_id where s.active and not s.trial and polyglot.debt(s.id)>0 on conflict do nothing; end if;
 if extract(hour from l)>=10 and coalesce((c->>'exam')::bool,true) then insert into polyglot.tg_queue(chat,student_id,kind,key,send_at) select t.chat,t.student_id,'examr',e.id||'|'||e.day,now() from polyglot.exams e join polyglot.tg_chats t on polyglot.in_group(t.student_id,e.group_id) where e.day=l::date+1 and(e.changed at time zone 'Asia/Tashkent')::date<l::date on conflict do nothing; end if;
 perform polyglot.tt_tick();
 delete from polyglot.tg_links where expires<now(); delete from polyglot.tg_queue where send_at<now()-interval '40 days';
 return exists(select 1 from polyglot.tg_queue where sent_at is null and tries<5 and send_at between now()-interval '3 days' and now()) or exists(select 1 from polyglot.tt_queue where sent_at is null and tries<5 and send_at between now()-interval '3 days' and now()) or exists(select 1 from polyglot.tg_owner where chat is not null and next<=now()); end $$;

create function polyglot.tg_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare i text:=d->>'id'; c text; a int; b int; begin
 if r<>'admin' then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if op='tgSet' then if me<>'admin' then perform polyglot.err('Buni faqat bosh admin qila oladi.'); end if;
  a:=(d->>'day1')::int; b:=(d->>'day2')::int; if a is null or b is null or a not between 1 and 28 or b not between 1 and 28 then perform polyglot.err('Kun 1 dan 28 gacha bo‘lsin.'); end if;
  update polyglot.settings set tg=tg||jsonb_build_object('absent',coalesce((d->>'absent')::bool,true),'grade',coalesce((d->>'grade')::bool,true),'debt',coalesce((d->>'debt')::bool,true),'task',coalesce((d->>'task')::bool,true),'pay',coalesce((d->>'pay')::bool,true),'exam',coalesce((d->>'exam')::bool,true),'days',jsonb_build_array(a,b)) where one; return null; end if;
 if not exists(select 1 from polyglot.students where id=i) then perform polyglot.err('O‘quvchi topilmadi.'); end if;
 if me<>'admin' and not polyglot.runs_student(r,me,i) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
 if op='tgUnlink' then delete from polyglot.tg_links where student_id=i; delete from polyglot.tg_chats where student_id=i; delete from polyglot.tg_queue where student_id=i and sent_at is null; return null; end if;
 if(select tg->>'bot' from polyglot.settings)='' then perform polyglot.err('Telegram bot hali ulanmagan. Bosh admin Sozlamalarda ulaydi.'); end if;
 c:=encode(extensions.gen_random_bytes(12),'hex'); insert into polyglot.tg_links values(c,i,now()+interval '7 days');
 return jsonb_build_object('url','https://t.me/'||(select tg->>'bot' from polyglot.settings)||'?start='||c); end $$;

-- ===== Imtihonlar: admin belgilaydi, ustoz va o'quvchi ko'radi =====
create table polyglot.exams(id text primary key default polyglot.uid(),group_id text not null references polyglot.groups on delete cascade,title text not null check(title<>''),day date not null,time text not null check(time ~ '^\d\d:\d\d$'),time_end text check(time_end ~ '^\d\d:\d\d$' and time_end>time),place text not null default '',changed timestamptz not null default now());
create index on polyglot.exams(group_id,day);create index on polyglot.exams(day);
alter table polyglot.exams enable row level security;
create table polyglot.exam_marks(exam_id text references polyglot.exams on delete cascade,student_id text references polyglot.students on delete cascade,score int not null check(score between 0 and 100),at timestamptz not null default now(),primary key(exam_id,student_id));
create index on polyglot.exam_marks(student_id);
alter table polyglot.exam_marks enable row level security;
create function polyglot.exam_state(r text,me text,gs text[]) returns jsonb language sql stable as $$ select coalesce(jsonb_agg(jsonb_build_object('id',id,'groupId',group_id,'title',title,'day',day,'time',time,'timeEnd',coalesce(time_end,''),'place',place)||case when r='student' then jsonb_build_object('my',(select score from polyglot.exam_marks where exam_id=x.id and student_id=me)) else jsonb_build_object('marked',(select count(*) from polyglot.exam_marks where exam_id=x.id)) end order by day,time,title),'[]') from polyglot.exams x
 where day>=polyglot.today()-90 and case when r='student' then polyglot.in_group(me,group_id) else group_id=any(gs) end $$;
create function polyglot.exam_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare i text:=nullif(d->>'id',''); e polyglot.exams; gr text:=d->>'groupId'; tt text:=left(trim(coalesce(d->>'title','')),120); dy date; a text:=coalesce(d->>'time',''); b text:=coalesce(d->>'timeEnd',''); re text:='^([01]\d|2[0-3]):[0-5]\d$'; begin
 if r<>'admin' then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if i is not null then select * into e from polyglot.exams where id=i for update; if e.id is null then perform polyglot.err('Imtihon topilmadi.'); end if; gr:=e.group_id; end if;
 if gr is null or not polyglot.runs_group(r,me,gr) then perform polyglot.err('Bu guruh sizning filialingizda emas.'); end if;
 if op='delExam' then delete from polyglot.exams where id=i; return null; end if;
 if tt='' then perform polyglot.err('Imtihon nomini yozing.'); end if;
 if coalesce(d->>'day','') !~ '^\d{4}-\d\d-\d\d$' then perform polyglot.err('Sanani tanlang.'); end if; dy:=(d->>'day')::date;
 if dy<polyglot.today() and dy is distinct from e.day then perform polyglot.err('Imtihon sanasi o‘tib ketgan kun bo‘lmasin.'); end if;
 if a !~ re then perform polyglot.err('Vaqtni tanlang.'); end if;
 if b<>'' and(b !~ re or b<=a) then perform polyglot.err('Tugash vaqti boshlanishidan keyin bo‘lsin.'); end if;
 if i is null then insert into polyglot.exams(group_id,title,day,time,time_end,place) values(gr,tt,dy,a,nullif(b,''),left(trim(coalesce(d->>'place','')),80));
 else update polyglot.exams set title=tt,day=dy,time=a,time_end=nullif(b,''),place=left(trim(coalesce(d->>'place','')),80),changed=now() where id=i; end if; return null; end $$;
-- Belgilansa yoki o'zgarsa 'exam', bekor bo'lsa 'examx' (faqat oldin xabar olganlarga), bir kun oldin eslatma 'examr' (tg_tick)
create function polyglot.tg_exam() returns trigger language plpgsql as $$ begin
 if tg_op='DELETE' then
  if old.day>=polyglot.today() then insert into polyglot.tg_queue(chat,student_id,kind,key,send_at) select chat,student_id,'examx',old.id||'|'||old.day||'|'||old.title,now()+interval '10 minutes' from polyglot.tg_queue where kind='exam' and key=old.id and sent_at is not null and polyglot.in_group(student_id,old.group_id) on conflict do nothing; end if;
  delete from polyglot.tg_queue where kind in('exam','examr') and split_part(key,'|',1)=old.id; return null; end if;
 if tg_op='UPDATE' then if(old.title,old.day,old.time,old.time_end,old.place) is not distinct from(new.title,new.day,new.time,new.time_end,new.place) then return null; end if; end if;
 if new.day>=polyglot.today() and(select coalesce((tg->>'exam')::bool,true) from polyglot.settings) then perform polyglot.tg_push(id,'exam',new.id) from polyglot.students where polyglot.in_group(id,new.group_id); end if; return null; end $$;
create trigger tg_exam after insert or delete or update on polyglot.exams for each row execute function polyglot.tg_exam();
create function polyglot.exam_text(s text,kd text,k text) returns text language sql stable as $$ select case when kd='examx' then(select '❌ '||z.name||E'\n'||'Imtihon bekor qilindi: '||split_part(k,'|',3)||', '||polyglot.uz_day(split_part(k,'|',2)::date) from polyglot.students z where z.id=s)
 else(select case when kd='examr' then '⏰ '||z.name||E'\n'||'Ertaga imtihon: ' else '🎓 '||z.name||E'\n'||'Imtihon: ' end||e.title||' ('||g.name||')'||E'\n'||polyglot.uz_day(e.day)||', '||e.time||coalesce('–'||e.time_end,'')||case when e.place<>'' then ', '||e.place else '' end
  ||coalesce((select E'\n'||'Hozirgi o‘rtacha bali: '||round(avg(score))||case when avg(score)>=60 then ', imtihonga kiradi.' else '. Imtihonga kirish uchun kamida 60 ball kerak.' end from polyglot.grades where student_id=s and group_id=g.id having count(*)>0),'')
  from polyglot.exams e join polyglot.groups g on g.id=e.group_id join polyglot.students z on z.id=s where e.id=split_part(k,'|',1) and polyglot.in_group(s,g.id)
   and case when kd='examr' then e.day::text=split_part(k,'|',2) and e.day=polyglot.today()+1 else e.day+e.time::time>now() at time zone 'Asia/Tashkent' end) end $$;

-- ===== Yangiliklar. group_id bor: shu guruhga; yo'q: bosh adminniki hammaga, administratorniki filialiga, ustozniki hamma guruhlariga =====
create table polyglot.news(id text primary key default polyglot.uid(),group_id text references polyglot.groups on delete cascade,branch_id text references polyglot.branches on delete cascade,title text not null check(title<>''),body text not null default '',by_role text not null check(by_role in('admin','teacher')),by_ref text not null,by_name text not null,at timestamptz not null default now());
create index on polyglot.news(at);create index on polyglot.news(group_id);create index on polyglot.news(branch_id);
alter table polyglot.news enable row level security;
create function polyglot.sees_news(r text,me text,w polyglot.news) returns bool language sql stable as $$ select (r='admin' and me='admin') or(r=w.by_role and me=w.by_ref) or case
 when w.group_id is not null then case when r='student' then polyglot.in_group(me,w.group_id) else polyglot.runs_group(r,me,w.group_id) end
 when w.by_role='teacher' then exists(select 1 from polyglot.groups g where g.teacher_id=w.by_ref and case r when 'student' then polyglot.in_group(me,g.id) when 'admin' then polyglot.in_branch(me,g.branch_id) else false end)
 when w.branch_id is null then true
 else exists(select 1 from polyglot.groups g where g.branch_id=w.branch_id and case when r='student' then polyglot.in_group(me,g.id) else polyglot.runs_group(r,me,g.id) end) end $$;
create function polyglot.news_state(r text,me text) returns jsonb language sql stable as $$ select coalesce(jsonb_agg(jsonb_build_object('id',id,'groupId',coalesce(group_id,''),'title',title,'body',body,'by',by_name,'role',by_role,'at',at,'date',(at at time zone 'Asia/Tashkent')::date,'mine',polyglot.owns(r,me,by_role,by_ref)) order by at desc),'[]') from(select * from polyglot.news w where polyglot.sees_news(r,me,w) order by at desc limit 50)x $$;
create function polyglot.news_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare i text:=nullif(d->>'id',''); gr text:=nullif(d->>'groupId',''); tt text:=left(trim(coalesce(d->>'title','')),120); bd text:=left(trim(coalesce(d->>'body','')),3000); begin
 if r not in('admin','teacher') then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if i is not null and not exists(select 1 from polyglot.news where id=i and polyglot.owns(r,me,by_role,by_ref)) then perform polyglot.err('Buni faqat qo‘shgan odam yoki bosh admin o‘zgartira oladi.'); end if;
 if op='delNews' then if i is null then perform polyglot.err('Yangilik topilmadi.'); end if; delete from polyglot.news where id=i; return null; end if;
 if tt='' then perform polyglot.err('Sarlavhani yozing.'); end if;
 if i is not null then update polyglot.news set title=tt,body=bd where id=i; return null; end if;
 if gr is not null and not polyglot.runs_group(r,me,gr) then perform polyglot.err('Bu guruh sizniki emas.'); end if;
 if r='teacher' and not exists(select 1 from polyglot.groups where teacher_id=me) then perform polyglot.err('Sizga hali guruh biriktirilmagan.'); end if;
 insert into polyglot.news(group_id,branch_id,title,body,by_role,by_ref,by_name) values(gr,case when gr is null and r='admin' and me<>'admin' then(select branch_id from polyglot.admins where id=me) end,tt,bd,r,me,polyglot.my_name(r,me)); return null; end $$;

-- ===== Testlar =====
create function polyglot.test_text(s text,kd text,k text) returns text language sql stable as $$ select case kd
 when 'testn' then(select '🧪 '||z.name||E'\n'||'Yangi test: '||t.title||' ('||g.name||')'||E'\n'||jsonb_array_length(t.questions)||' ta savol, '||t.minutes||' daqiqa'||E'\n'||'Muddat: '||polyglot.uz_day((t.due at time zone 'Asia/Tashkent')::date)||', '||to_char(t.due at time zone 'Asia/Tashkent','HH24:MI')
  from polyglot.tests t join polyglot.groups g on g.id=t.group_id join polyglot.students z on z.id=s where t.id=k and t.due>now() and not exists(select 1 from polyglot.test_tries where test_id=k and student_id=s))
 else(select '📝 '||z.name||E'\n'||'Test natijasi: '||t.title||' ('||g.name||')'||E'\n'||jsonb_array_length(t.questions)||' ta savoldan '||y.score||' tasi to‘g‘ri'||E'\n'||'Baho: '||y.mark
  from polyglot.test_tries y join polyglot.tests t on t.id=y.test_id join polyglot.groups g on g.id=t.group_id join polyglot.students z on z.id=s where y.test_id=k and y.student_id=s and y.done is not null) end $$;
create function polyglot.tg_test() returns trigger language plpgsql as $$ begin
 if(select (tg->>'task')::bool from polyglot.settings) then perform polyglot.tg_push(id,'testn',new.id) from polyglot.students where polyglot.in_group(id,new.group_id); end if; return null; end $$;
create trigger tg_test after insert on polyglot.tests for each row execute function polyglot.tg_test();
-- Natija, baho va coin. Ustoz to'g'ri javobni tuzatsa, qayta chaqiriladi
create function polyglot.test_grade(i text) returns void language plpgsql as $$ declare y polyglot.test_tries; w polyglot.tests; c int; m int; begin
 select * into y from polyglot.test_tries where id=i for update; select * into w from polyglot.tests where id=y.test_id;
 select count(*) into c from jsonb_array_elements(w.questions) with ordinality q(v,o) where y.answers->>((q.o-1)::text)=q.v->>'a';
 m:=case when c>=w.n5 then 5 when c>=w.n4 then 4 when c>=w.n3 then 3 else 2 end;
 if y.done is not null and y.score=c and y.mark=m then return; end if;
 update polyglot.test_tries set done=coalesce(done,least(now(),ends)),score=c,mark=m where id=i;
 perform polyglot.set_coin(y.student_id,'t|'||y.test_id,(select(rules->>('h'||m))::int from polyglot.settings),'Test: '||m||' baho',coalesce((select date from polyglot.coins where student_id=y.student_id and key='t|'||y.test_id),polyglot.today()));
 if(select (tg->>'grade')::bool from polyglot.settings) then perform polyglot.tg_push(y.student_id,'test',y.test_id); end if; end $$;
-- Vaqti tugab, yakunlanmay qolgan urinishlar: saqlangan javoblar bilan yopiladi
create function polyglot.test_close() returns void language plpgsql as $$ declare i text; begin
 for i in select id from polyglot.test_tries where done is null and ends<now()-interval '5 seconds' for update skip locked loop perform polyglot.test_grade(i); end loop; end $$;
-- Faqat mavjud savol va variant raqamlari qoladi
create function polyglot.test_ans(q jsonb,a jsonb) returns jsonb language sql immutable as $$ select coalesce(jsonb_object_agg(k,v::int),'{}') from(select key k,value v from jsonb_each_text(case when jsonb_typeof(a)='object' then a else '{}' end))z where case when k ~ '^(0|[1-9]\d?)$' and v ~ '^\d$' then v::int<jsonb_array_length(q->k::int->'o') else false end $$;
create function polyglot.test_json(w polyglot.tests) returns jsonb language sql stable as $$ select jsonb_build_object('id',w.id,'groupId',w.group_id,'title',w.title,'body',w.body,'minutes',w.minutes,'due',to_char(w.due at time zone 'Asia/Tashkent','YYYY-MM-DD"T"HH24:MI'),'over',w.due<now(),'n',jsonb_array_length(w.questions),'n3',w.n3,'n4',w.n4,'n5',w.n5,'by',w.by_name) $$;
create function polyglot.try_json(y polyglot.test_tries) returns jsonb language sql stable as $$ select case when y.id is null then null else jsonb_build_object('done',y.done is not null,'score',y.score,'mark',y.mark,'at',to_char(coalesce(y.done,y.started) at time zone 'Asia/Tashkent','YYYY-MM-DD"T"HH24:MI'),'min',ceil(extract(epoch from y.done-y.started)/60)::int) end $$;
create function polyglot.test_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$
declare i text:=nullif(d->>'id',''); gr text:=nullif(d->>'groupId',''); lv text:=nullif(d->>'levelId',''); w polyglot.tests; y polyglot.test_tries; q jsonb; tt text:=left(trim(coalesce(d->>'title','')),200); du timestamptz; m int; a int; b int; c int; gs text[]; begin
 perform polyglot.test_close();
 if op='testList' then return(select coalesce(jsonb_agg(z.j order by z.created desc),'[]') from(select t.created,polyglot.test_json(t)||case when r='student' then jsonb_build_object('my',(select polyglot.try_json(x) from polyglot.test_tries x where x.test_id=t.id and x.student_id=me))
   else(select jsonb_build_object('sub',count(*) filter(where x.done is not null),'all',(select count(*) from polyglot.member k join polyglot.students s on s.id=k.student_id where s.active and k.group_id=t.group_id)) from polyglot.test_tries x where x.test_id=t.id) end j
   from polyglot.tests t where(gr is null or t.group_id=gr) and(lv is null or exists(select 1 from polyglot.groups g where g.id=t.group_id and g.level_id=lv)) and case when r='student' then polyglot.in_group(me,t.group_id) or exists(select 1 from polyglot.test_tries where test_id=t.id and student_id=me) else polyglot.runs_group(r,me,t.group_id) end order by t.created desc limit 200)z); end if;
 if i is not null then select * into w from polyglot.tests where id=i; end if;
 if r='student' then
  if op not in('testGet','testStart','testAns','testEnd') then perform polyglot.err('Ruxsat yo‘q.'); end if;
  select * into y from polyglot.test_tries where test_id=i and student_id=me for update;
  if w.id is null or(y.id is null and not polyglot.in_group(me,w.group_id)) then perform polyglot.err('Test topilmadi.'); end if;
  if op='testStart' then
   if y.done is not null then perform polyglot.err('Siz bu testni topshirgansiz. Ikkinchi imkon yo‘q.'); end if;
   if y.id is null then if w.due<=now() then perform polyglot.err('Test muddati tugagan.'); end if;
    insert into polyglot.test_tries(test_id,student_id,ends) values(i,me,now()+w.minutes*interval '1 minute') on conflict(test_id,student_id) do nothing;
    select * into y from polyglot.test_tries where test_id=i and student_id=me for update; end if;
   return jsonb_build_object('id',i,'title',w.title,'left',greatest(0,round(extract(epoch from y.ends-now())*1000)),'answers',y.answers,
    'questions',(select jsonb_agg(jsonb_build_object('i',z.o-1,'q',z.v->>'q','o',z.v->'o') order by md5(y.id||z.o)) from jsonb_array_elements(w.questions) with ordinality z(v,o)));
  elsif op in('testAns','testEnd') then
   if y.id is null then perform polyglot.err('Test topilmadi.'); end if;
   if y.done is null and now()<=y.ends+interval '5 seconds' then update polyglot.test_tries set answers=answers||polyglot.test_ans(w.questions,d->'answers') where id=y.id;
   elsif op='testAns' then perform polyglot.err('Vaqt tugadi.'); end if;
   if op='testAns' then return null; end if;
   if y.done is null then perform polyglot.test_grade(y.id); end if; select * into y from polyglot.test_tries where id=y.id; end if;
  -- Savollar bo'yicha tahlil muddat tugagach ochiladi: javoblar guruhdoshlarga tarqalmasin
  return polyglot.test_json(w)||jsonb_build_object('my',polyglot.try_json(y))||case when y.done is not null and now()>w.due+w.minutes*interval '1 minute' then jsonb_build_object('questions',w.questions,'answers',y.answers) else '{}' end;
 end if;
 if op in('testGet','delTest') or(op='saveTest' and i is not null) then if w.id is null or not polyglot.runs_group(r,me,w.group_id) then perform polyglot.err('Test topilmadi.'); end if; end if;
 if op='delTest' then delete from polyglot.tests where id=i; return null; end if;
 if op='testGet' then return polyglot.test_json(w)||jsonb_build_object('questions',w.questions,'students',(select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'try',polyglot.try_json(x),'answers',x.answers) order by x.score desc nulls last,s.name),'[]') from polyglot.students s left join polyglot.test_tries x on x.test_id=i and x.student_id=s.id where polyglot.in_group(s.id,w.group_id) or x.id is not null)); end if;
 if op<>'saveTest' then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if tt='' then perform polyglot.err('Test nomini yozing.'); end if;
 m:=(d->>'minutes')::int; if m is null or m not between 1 and 300 then perform polyglot.err('Vaqt 1 dan 300 daqiqagacha bo‘lsin.'); end if;
 du:=(d->>'due')::timestamp at time zone 'Asia/Tashkent'; if du is null then perform polyglot.err('Muddatni tanlang.'); end if;
 q:=d->'questions'; if jsonb_typeof(q) is distinct from 'array' or jsonb_array_length(q) not between 1 and 100 then perform polyglot.err('Savollar soni 1 dan 100 gacha bo‘lsin.'); end if;
 if exists(select 1 from jsonb_array_elements(q) v where case when jsonb_typeof(v->'o')='array' and coalesce(trim(v->>'q'),'')<>'' and jsonb_array_length(v->'o') between 2 and 6 and v->>'a' ~ '^\d$' then(v->>'a')::int>=jsonb_array_length(v->'o') or exists(select 1 from jsonb_array_elements_text(v->'o') e where trim(e)='') else true end) then perform polyglot.err('Har bir savolda matn, kamida 2 ta variant va to‘g‘ri javob bo‘lsin.'); end if;
 select jsonb_agg(jsonb_build_object('q',left(trim(v->>'q'),2000),'o',(select jsonb_agg(left(trim(e),500) order by n) from jsonb_array_elements_text(v->'o') with ordinality u(e,n)),'a',(v->>'a')::int) order by o) into q from jsonb_array_elements(q) with ordinality z(v,o);
 a:=(d->>'n3')::int;b:=(d->>'n4')::int;c:=(d->>'n5')::int; if a is null or b is null or c is null or a<1 or b<a or c<b or c>jsonb_array_length(q) then perform polyglot.err('Baholar chegarasini to‘g‘ri yozing: 3 dan 5 gacha o‘sib borsin va savollar sonidan oshmasin.'); end if;
 if i is null then if du<=now() then perform polyglot.err('Muddat hozirdan keyin bo‘lsin.'); end if;
  select array_agg(id) into gs from polyglot.groups where(case when gr is not null then id=gr else level_id=lv end) and polyglot.runs_group(r,me,id);
  if gs is null then perform polyglot.err(case when gr is null then 'Bu levelda sizning guruhingiz yo‘q.' else 'Bu guruh sizniki emas.' end); end if;
  insert into polyglot.tests(group_id,title,body,minutes,due,n3,n4,n5,questions,by_role,by_ref,by_name) select id,tt,left(trim(coalesce(d->>'body','')),2000),m,du,a,b,c,q,r,me,polyglot.my_name(r,me) from polyglot.groups where id=any(gs); return null; end if;
 -- Boshlangan testda savol va variantlar soni o'zgarmaydi (javoblar raqam bilan saqlangan), matn va to'g'ri javobni tuzatsa bo'ladi
 lock table polyglot.test_tries in share row exclusive mode;
 if exists(select 1 from polyglot.test_tries where test_id=i) and(select jsonb_agg(jsonb_array_length(v->'o') order by o) from jsonb_array_elements(q) with ordinality z(v,o)) is distinct from(select jsonb_agg(jsonb_array_length(v->'o') order by o) from jsonb_array_elements(w.questions) with ordinality z(v,o)) then perform polyglot.err('Testni boshlagan o‘quvchi bor: savol va variantlar sonini o‘zgartirib bo‘lmaydi.'); end if;
 update polyglot.tests set title=tt,body=left(trim(coalesce(d->>'body','')),2000),minutes=m,due=du,n3=a,n4=b,n5=c,questions=q where id=i;
 perform polyglot.test_grade(id) from polyglot.test_tries where test_id=i and done is not null; return null; end $$;

alter table polyglot.settings add column weights jsonb not null default '{"g":40,"h":30,"e":30}';

-- ===== Yakuniy ball: dars bahosi (g), vazifa va test (h), imtihon (e), har biri 100 ballik. Foizlar settings.weights da.
-- Muddati o'tib topshirilmagan vazifa va test 0 ball. Hali balli yo'q qism hisobga olinmaydi, unda full=false (hozircha)
create function polyglot.fin(s text,g text) returns jsonb language sql stable as $$
 with j as(select joined from polyglot.member where student_id=s and group_id=g),
 h as(select case when u.score is not null then u.score::numeric when(u.id is null or u.returned) and a.due<now() then 0 end v,u.score is null miss from polyglot.homework_assignments a join j on a.day>=j.joined or exists(select 1 from polyglot.homework_submissions where assignment_id=a.id and student_id=s) left join polyglot.homework_submissions u on u.assignment_id=a.id and u.student_id=s where a.group_id=g
  union all select case when y.done is not null then y.score*100.0/jsonb_array_length(t.questions) when y.id is null and t.due<now() then 0 end,y.id is null from polyglot.tests t join j on(t.created at time zone 'Asia/Tashkent')::date>=j.joined or exists(select 1 from polyglot.test_tries where test_id=t.id and student_id=s) left join polyglot.test_tries y on y.test_id=t.id and y.student_id=s where t.group_id=g),
 p as(select (select avg(score) from polyglot.grades where student_id=s and group_id=g) g,(select avg(v) from h) h,(select avg(k.score) from polyglot.exam_marks k join polyglot.exams x on x.id=k.exam_id where k.student_id=s and x.group_id=g) e),
 w as(select z.k,z.v from p,polyglot.settings c,lateral(values((c.weights->>'g')::int,p.g),((c.weights->>'h')::int,p.h),((c.weights->>'e')::int,p.e))z(k,v) where z.k>0)
 select jsonb_build_object('g',p.g::float8,'h',p.h::float8,'e',p.e::float8,'miss',(select count(*) from h where miss and v is not null),'f',(select (sum(k*v)/sum(k) filter(where v is not null))::float8 from w),'full',(select bool_and(v is not null) from w)) from p $$;
create function polyglot.mark_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare e polyglot.exams; k text; v text; begin
 select * into e from polyglot.exams where id=d->>'id' for update;
 if r not in('admin','teacher') then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if e.id is null or not polyglot.runs_group(r,me,e.group_id) then perform polyglot.err('Imtihon topilmadi.'); end if;
 if e.day>polyglot.today() then perform polyglot.err('Imtihon hali bo‘lmagan.'); end if;
 if op='examMarks' then return(select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'score',m.score,'avg',(select avg(score)::float8 from polyglot.grades where student_id=s.id and group_id=e.group_id)) order by s.name),'[]') from polyglot.students s left join polyglot.exam_marks m on m.exam_id=e.id and m.student_id=s.id where polyglot.in_group(s.id,e.group_id) or m.score is not null); end if;
 if jsonb_typeof(d->'marks') is distinct from 'object' then perform polyglot.err('Raqam noto‘g‘ri.'); end if;
 for k,v in select * from jsonb_each_text(d->'marks') loop
  if not polyglot.in_group(k,e.group_id) and not exists(select 1 from polyglot.exam_marks where exam_id=e.id and student_id=k) then perform polyglot.err('Bu o‘quvchi guruhda emas.'); end if;
  perform polyglot.old_mark(r,me,at) from polyglot.exam_marks where exam_id=e.id and student_id=k and score::text is distinct from v;
  if v is null then delete from polyglot.exam_marks where exam_id=e.id and student_id=k; continue; end if;
  if v !~ '^\d{1,3}$' or v::int>100 then perform polyglot.err('Ball 0 dan 100 gacha bo‘lsin.'); end if;
  insert into polyglot.exam_marks values(e.id,k,v::int) on conflict(exam_id,student_id) do update set score=excluded.score where exam_marks.score<>excluded.score; end loop; return null; end $$;
create function polyglot.tg_mark() returns trigger language plpgsql as $$ begin
 if tg_op='DELETE' then delete from polyglot.tg_queue where student_id=old.student_id and kind='mark' and key=old.exam_id and sent_at is null; return null; end if;
 if(select (tg->>'grade')::bool from polyglot.settings) then perform polyglot.tg_push(new.student_id,'mark',new.exam_id); end if; return null; end $$;
create trigger tg_mark after insert or delete or update of score on polyglot.exam_marks for each row execute function polyglot.tg_mark();
create function polyglot.mark_text(s text,k text) returns text language sql stable as $$ select '🎓 '||z.name||E'\n'||'Imtihon natijasi: '||e.title||' ('||g.name||')'||E'\n'||'Ball: '||m.score||' ('||polyglot.five(m.score)||' baho)'
 ||case when(f->>'full')::bool then E'\n'||'Yakuniy ball: '||floor((f->>'f')::numeric)||' ('||polyglot.five(floor((f->>'f')::numeric)::int)||' baho)' else '' end
 from polyglot.exam_marks m join polyglot.exams e on e.id=m.exam_id join polyglot.groups g on g.id=e.group_id join polyglot.students z on z.id=m.student_id cross join lateral polyglot.fin(s,g.id) f where m.exam_id=k and m.student_id=s $$;

-- ===== Eski baholar va keyingi daraja =====
-- Baho qo'yilgan kuni tuzatiladi, keyin uni faqat bosh admin o'zgartiradi
create function polyglot.old_mark(r text,me text,a timestamptz) returns void language plpgsql as $$ begin
 if not(r='admin' and me='admin') and(a at time zone 'Asia/Tashkent')::date<polyglot.today() then perform polyglot.err('Eski bahoni faqat bosh admin o‘zgartira oladi.'); end if; end $$;
-- a levelidan b leveli yuqorimi: A1, B2 kabi nomlar o'zaro nomi bilan, qolgani ro'yxatdagi tartib bilan
create function polyglot.level_up(a text,b text) returns bool language sql stable as $$ select case when x.name ~* '^[ABC][0-2]' and y.name ~* '^[ABC][0-2]' then upper(left(x.name,2))<upper(left(y.name,2)) or(upper(left(x.name,2))=upper(left(y.name,2)) and x.ord<y.ord) else x.ord<y.ord end from polyglot.levels x,polyglot.levels y where x.id=a and y.id=b $$;
-- Shu kursning pastroq levelidagi oxirgi guruhida o'rtachasi 60 dan past bo'lsa, yuqori levelga o'tolmaydi
create function polyglot.level_ok(s text,g text) returns void language plpgsql as $$ declare t polyglot.groups; v numeric; begin
 select * into t from polyglot.groups where id=g; if t.id is null then return; end if;
 if exists(select 1 from polyglot.member m join polyglot.groups x on x.id=m.group_id where m.student_id=s and x.course=t.course and(x.level_id=t.level_id or polyglot.level_up(t.level_id,x.level_id))) then return; end if;
 select avg(k.score) into v from polyglot.grades k join polyglot.groups x on x.id=k.group_id where k.student_id=s and x.course=t.course and polyglot.level_up(x.level_id,t.level_id) group by x.id order by max(k.date) desc,x.id limit 1;
 if v<60 then perform polyglot.err('Darsdagi o‘rtacha bali '||floor(v)||'. Keyingi darajaga o‘tish uchun kamida 60 ball kerak.'); end if; end $$;
create function polyglot.group_up(g text,l text) returns void language plpgsql as $$ declare n text; begin
 if not coalesce((select polyglot.level_up(level_id,l) from polyglot.groups where id=g),false) then return; end if;
 select string_agg(z.name,', ' order by z.name) into n from(select z.name from polyglot.students z join polyglot.member m on m.student_id=z.id and m.group_id=g join polyglot.grades k on k.student_id=z.id and k.group_id=g where z.active group by z.id,z.name having avg(k.score)<60)z;
 if n is not null then perform polyglot.err('O‘rtachasi 60 dan past, keyingi darajaga o‘tolmaydi: '||n||'. Avval ularni boshqa guruhga o‘tkazing.'); end if; end $$;

-- ===== Click va Payme kalitlari =====
-- Maxfiy kalit bazadan tashqariga chiqmaydi: bosh adminga faqat "saqlangan" belgisi ko'rinadi. To'lov xizmati (callback) hali yozilmagan.
create table polyglot.pay_keys(provider text primary key check(provider in('click','payme')),data jsonb not null,updated timestamptz not null default now());
alter table polyglot.pay_keys enable row level security;
create function polyglot.pay_state() returns jsonb language sql stable as $$ select coalesce(jsonb_object_agg(provider,(data-'secret')||'{"secret":true}'),'{}') from polyglot.pay_keys $$;
create function polyglot.pay_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare p text:=d->>'provider'; o jsonb; x jsonb:='{}'; k text; v text; begin
 if r<>'admin' or me<>'admin' then perform polyglot.err('Buni faqat bosh admin qila oladi.'); end if;
 if p is null or p not in('click','payme') then perform polyglot.err('Noma’lum amal.'); end if;
 if op='payKeysDel' then delete from polyglot.pay_keys where provider=p; return null; end if;
 select data into o from polyglot.pay_keys where provider=p;
 foreach k in array case p when 'click' then array['merchant_id','service_id','merchant_user_id','secret'] else array['merchant_id','secret'] end loop
  v:=trim(coalesce(d->>k,'')); if v='' and k='secret' then v:=coalesce(o->>k,''); end if;
  if v='' then perform polyglot.err('Hamma katakni to‘ldiring.'); end if;
  if v !~ '^\S{1,200}$' or(k<>'secret' and v !~ '^[A-Za-z0-9_-]+$') or(p='click' and k<>'secret' and v !~ '^\d+$') then perform polyglot.err('Kalit yoki ID noto‘g‘ri yozilgan.'); end if;
  x:=x||jsonb_build_object(k,v); end loop;
 insert into polyglot.pay_keys values(p,x) on conflict(provider) do update set data=excluded.data,updated=now(); return null; end $$;

-- Ustozlar oyligi: belgilangan summa, shu oy tushumidan foiz va/yoki har bir boladan summa (to'langan oyliklar soniga qarab). To'lov tushgan paytdagi guruh ustoziga yoziladi, guruh keyin almashsa ham o'zgarmaydi
create table polyglot.pay_parts(payment_id text references polyglot.payments on delete cascade,slot text,teacher_id text references polyglot.teachers on delete set null,amount int not null,months numeric not null default 0,group_id text references polyglot.groups on delete set null,primary key(payment_id,slot));
create index on polyglot.pay_parts(group_id);
create index on polyglot.pay_parts(teacher_id);
-- Yana bir guruhga qo'shish, sanasi va chegirmasini o'zgartirish, guruhdan chiqarish
create function polyglot.enroll_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare i text:=d->>'id'; v text:=nullif(d->>'groupId',''); s polyglot.students; e polyglot.enroll; g polyglot.groups; dt date; n int; k text; f int; begin
 if r<>'admin' then perform polyglot.err('Ruxsat yo‘q.'); end if;
 select * into s from polyglot.students where id=i for update; select * into g from polyglot.groups where id=v; if g.id is null then perform polyglot.err('Guruhni tanlang.'); end if;
 if not polyglot.runs_group(r,me,v) then perform polyglot.err('O‘z filialingizdagi guruhni tanlang.'); end if;
 perform polyglot.ensure_charges(); select * into e from polyglot.enroll where student_id=i and group_id=v;
 if op='leaveGroup' then
  if e.student_id is not null then delete from polyglot.enroll where student_id=i and group_id=v; return null; end if;
  if s.group_id is distinct from v then perform polyglot.err('O‘quvchi bu guruhda emas.'); end if;
  select * into e from polyglot.enroll where student_id=i order by joined,group_id limit 1; if e.student_id is null then perform polyglot.err('Bu o‘quvchining yagona guruhi.'); end if;
  -- Asosiy guruhdan chiqsa, keyingi guruh asosiy bo'ladi; hisoblar o'z guruhi nomida qoladi
  k:=v||'|'||polyglot.uid();
  update polyglot.charges set slot=k where student_id=i and slot=''; update polyglot.charges set slot='' where student_id=i and slot=e.group_id;
  update polyglot.pay_parts p set slot=k from polyglot.payments y where y.id=p.payment_id and y.student_id=i and p.slot='';
  update polyglot.pay_parts p set slot='' from polyglot.payments y where y.id=p.payment_id and y.student_id=i and p.slot=e.group_id;
  delete from polyglot.enroll where student_id=i and group_id=e.group_id;
  update polyglot.students set group_id=e.group_id,joined=e.joined,active_from=e.active_from,discount=e.discount where id=i; return null; end if;
 if not s.active or s.trial or s.group_id is null then perform polyglot.err('Avval o‘quvchini o‘qishga qabul qiling.'); end if;
 if s.group_id=v then perform polyglot.err('O‘quvchi bu guruhda allaqachon bor.'); end if;
 dt:=coalesce((d->>'joined')::date,e.joined,polyglot.today()); n:=coalesce((d->>'discount')::int,e.discount,0);
 if dt>polyglot.today() then perform polyglot.err('Sana bugundan keyin bo‘lmasin.'); end if; if n not between 0 and 100 then perform polyglot.err('Chegirma 0 dan 100 gacha bo‘lsin.'); end if;
 if e.student_id is null then if not coalesce((d->>'add')::bool,false) then perform polyglot.err('O‘quvchi bu guruhda emas.'); end if; perform polyglot.level_ok(i,v); insert into polyglot.enroll values(i,v,dt,dt,n); return null; end if;
 if coalesce((d->>'add')::bool,false) then perform polyglot.err('O‘quvchi bu guruhda allaqachon bor.'); end if;
 update polyglot.enroll set discount=n,joined=dt,active_from=case when dt<>e.joined then dt else active_from end where student_id=i and group_id=v;
 if dt<>e.joined then f:=round(g.price*(100-e.discount)/100.0)::int; update polyglot.charges c set amount=polyglot.part(f,dt+1,c.month) where c.student_id=i and c.slot=v and c.month=to_char(e.active_from,'YYYY-MM') and c.amount=polyglot.part(f,polyglot.paid_from(e.joined,e.active_from),c.month); end if;
 return null; end $$;
create table polyglot.teacher_pay(teacher_id text references polyglot.teachers on delete cascade,month text check(month ~ '^\d{4}-\d\d$'),fixed int not null default 0 check(fixed>=0),pct int not null default 0 check(pct between 0 and 100),per int not null default 0 check(per>=0),gpct jsonb not null default '{}',primary key(teacher_id,month)); -- gpct: {guruh id: foiz}, yo'q guruhga pct
create table polyglot.salaries(id text primary key default polyglot.uid(),teacher_id text references polyglot.teachers on delete set null,name text not null,month text not null check(month ~ '^\d{4}-\d\d$'),amount int not null check(amount>0),date date not null,by text not null,at timestamptz not null default now(),ref text unique);
create index on polyglot.salaries(teacher_id,month);
alter table polyglot.teacher_pay enable row level security;alter table polyglot.pay_parts enable row level security;alter table polyglot.salaries enable row level security;
create function polyglot.pay_teacher() returns trigger language plpgsql as $$ begin
 -- To'lov guruhlarga bo'linadi: avval eng eski oy qarzi, bir oy ichida har guruhning qoldig'iga mutanosib, ortgani oylik narxlarga mutanosib.
 -- months: nechta to'liq oylik yopildi (yarmi 0.5, uch oylik 3). Eski qarz o'sha oyning narxida hisoblanadi
 insert into polyglot.pay_parts(payment_id,slot,teacher_id,amount,months,group_id)
 with mem as(select m.slot,round(g.price*(100-m.discount)/100.0) f from polyglot.member m join polyglot.groups g on g.id=m.group_id where m.student_id=new.student_id),
 got as(select p.slot,sum(p.amount) a from polyglot.pay_parts p join polyglot.payments y on y.id=p.payment_id where y.student_id=new.student_id group by 1),
 c as(select c.slot,c.month,coalesce(nullif(c.full_fee,0),nullif(mem.f,0)) k,least(c.amount,greatest(0,sum(c.amount) over(partition by c.slot order by c.month)-coalesce(got.a,0)))::numeric o from polyglot.charges c left join got using(slot) left join mem using(slot) where c.student_id=new.student_id),
 mo as(select month,sum(o) t,sum(sum(o)) over(order by month)-sum(o) pre from c group by month),
 x as(select c.slot,c.k,c.o*greatest(0,least(new.amount-mo.pre,mo.t))/mo.t v from c join mo using(month) where c.o>0
  union all select slot,f,(new.amount-r)*f/sum(f) over() from mem,(select least(new.amount,coalesce(sum(t),0)) r from mo)q where f>0 and new.amount>r),
 y as(select slot,sum(v) v,coalesce(sum(v/k),0) m from x where v>0 group by slot),
 z as(select slot,m,round(sum(v) over(order by slot))-round(sum(v) over(order by slot)-v) n from y)
 select new.id,q.slot,g.teacher_id,q.n,q.m,g.id from(select slot,n,m from z union all select '',new.amount,0 where not exists(select 1 from z))q left join polyglot.groups g on g.id=case when q.slot='' then(select group_id from polyglot.students where id=new.student_id) else split_part(q.slot,'|',1) end;
 return null; end $$;
create trigger pay_teacher after insert on polyglot.payments for each row execute function polyglot.pay_teacher();
-- group_id yo'q eski yozuvlarga guruhni topadi (ustozi mos kelsagina)
create function polyglot.fix_parts() returns void language sql as $$ update polyglot.pay_parts p set group_id=g.id from polyglot.payments y join polyglot.students s on s.id=y.student_id,polyglot.groups g where p.group_id is null and y.id=p.payment_id and g.id=case when p.slot='' then s.group_id else split_part(p.slot,'|',1) end and g.teacher_id is not distinct from p.teacher_id $$;
create function polyglot.payroll(m text) returns jsonb language sql stable as $$ select jsonb_build_object('month',m,
 'rows',(select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'adm',t.admin_ref is not null,'fixed',r.fixed,'pct',r.pct,'per',r.per,'months',round(p.mon,2),'pctSum',p.ps,'perSum',p.rs,'groups',p.gs,'n',(select count(distinct s.id) from polyglot.students s join polyglot.member e on e.student_id=s.id join polyglot.groups g on g.id=e.group_id where g.teacher_id=t.id and s.active and not s.trial),'got',p.got,'sum',coalesce(r.fixed,0)+p.ps+p.rs,'paid',(select coalesce(sum(amount),0) from polyglot.salaries where teacher_id=t.id and month=m)) order by t.name),'[]')
  from polyglot.teachers t left join lateral(select fixed,pct,per,gpct from polyglot.teacher_pay where teacher_id=t.id and month<=m order by month desc limit 1)r on true
  -- Har guruh alohida hisoblanadi, umumiysi ularning yig'indisi
  cross join lateral(select coalesce(sum(a),0) got,coalesce(sum(mon),0) mon,coalesce(sum(a_s),0) ps,coalesce(sum(r_s),0) rs,coalesce(jsonb_agg(jsonb_build_object('id',gid,'name',nm,'pct',gp,'own',own,'got',a,'payers',k,'months',round(mon,2),'sum',a_s+r_s) order by nm nulls last),'[]') gs from(
   select z.*,g.name nm,o.own,o.gp,round(z.a*o.gp/100.0) a_s,round(z.mon*coalesce(r.per,0)) r_s from(
    select gid,sum(a) a,sum(mon) mon,count(distinct st) k from(select q.group_id gid,q.amount::numeric a,q.months mon,y.student_id st from polyglot.pay_parts q join polyglot.payments y on y.id=q.payment_id where q.teacher_id=t.id and y.date>=(m||'-01')::date and y.date<(m||'-01')::date+interval '1 month'
     union all select id,0,0,null from polyglot.groups where teacher_id=t.id)u group by gid)z left join polyglot.groups g on g.id=z.gid cross join lateral(select(r.gpct->>z.gid)::int own,coalesce((r.gpct->>z.gid)::int,r.pct,0) gp)o)w)p),
 'pays',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'amount',amount,'date',date,'by',by) order by date desc,at desc),'[]') from polyglot.salaries where month=m)) $$;
-- O'z oyligi: ustoz yoki dars beradigan boshqaruvchi faqat o'zinikini ko'radi
create function polyglot.my_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$ declare t text; m text:=d->>'month'; nm text; ph text:=''; begin
 if r not in('teacher','admin') then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if op='teachSelf' then if r<>'admin' then perform polyglot.err('Ruxsat yo‘q.'); end if;
  if me='admin' then nm:=nullif(left(trim(coalesce(d->>'name','')),100),''); if nm is null then perform polyglot.err('Ismni yozing.'); end if; else select name,phone into nm,ph from polyglot.admins where id=me; end if;
  insert into polyglot.teachers(name,phone,admin_ref) values(nm,ph,me) on conflict(admin_ref) do nothing; return null; end if;
 if op in('myTg','myTgOff') then return polyglot.tt_op(r,me,op); end if;
 if coalesce(m,'') !~ '^\d{4}-(0[1-9]|1[0-2])$' or m>to_char(polyglot.today(),'YYYY-MM') then perform polyglot.err('Oyni tanlang.'); end if;
 if r='teacher' then t:=me; else select id into t from polyglot.teachers where admin_ref=me; end if; if t is null then perform polyglot.err('O‘qituvchi topilmadi.'); end if;
 return jsonb_build_object('month',m,'bot',(select tg->>'bot'<>'' from polyglot.settings),'tg',exists(select 1 from polyglot.tt_chats where teacher_id=t),'row',(select x from jsonb_array_elements(polyglot.payroll(m)->'rows') x where x->>'id'=t),'pays',(select coalesce(jsonb_agg(jsonb_build_object('amount',amount,'date',date) order by date desc,at desc),'[]') from polyglot.salaries where month=m and teacher_id=t)); end $$;
create function polyglot.salary_op(op text,d jsonb) returns jsonb language plpgsql as $$ declare i text:=d->>'id'; m text:=d->>'month'; k text:=nullif(left(d->>'ref',60),''); nm text; dt date; gp jsonb; begin
 if coalesce(m,'') !~ '^\d{4}-(0[1-9]|1[0-2])$' or m>to_char(polyglot.today(),'YYYY-MM') then perform polyglot.err('Oyni tanlang.'); end if;
 if op in('saveRate','paySalary') then select name into nm from polyglot.teachers where id=i for update; if nm is null then perform polyglot.err('O‘qituvchi topilmadi.'); end if; end if;
 if op='saveRate' then
  if coalesce(d->>'pct','') !~ '^\d{1,3}$' or(d->>'pct')::int>100 then perform polyglot.err('Foiz 0 dan 100 gacha bo‘lsin.'); end if;
  if coalesce(d->>'fixed','') !~ '^\d{1,9}$' or(d->>'fixed')::int>100000000 or coalesce(d->>'per','0') !~ '^\d{1,9}$' or coalesce(d->>'per','0')::int>100000000 then perform polyglot.err('Summani faqat raqam bilan yozing.'); end if;
  -- Guruhning o'z foizi: null yuborilsa umumiy foizga qaytadi, yuborilmagan guruhniki o'zgarmaydi
  if jsonb_typeof(coalesce(d->'gpct','{}'))<>'object' then perform polyglot.err('Foiz 0 dan 100 gacha bo‘lsin.'); end if;
  if exists(select 1 from jsonb_each_text(coalesce(d->'gpct','{}')) e where e.value is not null and case when e.value ~ '^\d{1,3}$' then e.value::int>100 else true end) then perform polyglot.err('Foiz 0 dan 100 gacha bo‘lsin.'); end if;
  if exists(select 1 from jsonb_object_keys(coalesce(d->'gpct','{}')) e where not exists(select 1 from polyglot.groups where id=e)) then perform polyglot.err('Guruhni tanlang.'); end if;
  gp:=jsonb_strip_nulls(coalesce((select gpct from polyglot.teacher_pay where teacher_id=i and month<=m order by month desc limit 1),'{}')||coalesce(d->'gpct','{}'));
  delete from polyglot.teacher_pay where teacher_id=i and month>=m; insert into polyglot.teacher_pay(teacher_id,month,fixed,pct,per,gpct) values(i,m,(d->>'fixed')::int,(d->>'pct')::int,coalesce(d->>'per','0')::int,gp);
 elsif op='paySalary' then
  if k is null or not exists(select 1 from polyglot.salaries where ref=k) then dt:=coalesce((d->>'date')::date,polyglot.today());
   if dt>polyglot.today() then perform polyglot.err('Sana bugundan keyin bo‘lmasin.'); end if;
   if coalesce(d->>'amount','') !~ '^\d{1,9}$' or(d->>'amount')::int not between 1 and 100000000 then perform polyglot.err('Summa 1 so‘mdan 100 000 000 so‘mgacha bo‘lsin.'); end if;
   insert into polyglot.salaries(teacher_id,name,month,amount,date,by,ref) values(i,nm,m,(d->>'amount')::int,dt,'Bosh admin',k); end if;
 elsif op='delSalary' then delete from polyglot.salaries where id=i; end if;
 return polyglot.payroll(m); end $$;

-- ===== Ustozlarga Telegram =====
-- Havolani faqat ustozning o'zi oladi: xabarda oyligi bor. Bitta ustozga bitta chat. Navbat raqami tg_queue bilan umumiy, 'retry' adashmasin
create table polyglot.tt_links(code text primary key,teacher_id text not null references polyglot.teachers on delete cascade,expires timestamptz not null);
create index on polyglot.tt_links(teacher_id);
create table polyglot.tt_chats(teacher_id text primary key references polyglot.teachers on delete cascade,chat bigint not null,at timestamptz not null default now());
create index on polyglot.tt_chats(chat);
create table polyglot.tt_queue(id bigint primary key default nextval('polyglot.tg_queue_id_seq'),teacher_id text not null references polyglot.teachers on delete cascade,kind text not null check(kind in('day','sub','examr','sal','salx')),key text not null,send_at timestamptz not null,sent_at timestamptz,tries int not null default 0,unique(teacher_id,kind,key));
create index on polyglot.tt_queue(send_at) where sent_at is null;
alter table polyglot.tt_links enable row level security;alter table polyglot.tt_chats enable row level security;alter table polyglot.tt_queue enable row level security;
-- Topshirilgan vazifalar 30 daqiqada bitta xabarga yig'iladi: kutayotgan xabar bo'lsa, vaqti surilmaydi
create function polyglot.tt_push(t text,kd text,k text,w interval) returns void language sql as $$
 insert into polyglot.tt_queue(teacher_id,kind,key,send_at) select teacher_id,kd,k,now()+w from polyglot.tt_chats where teacher_id=t
 on conflict(teacher_id,kind,key) do update set send_at=excluded.send_at,sent_at=null,tries=0 where excluded.kind='sub' and tt_queue.sent_at is not null $$;
create function polyglot.tt_sub() returns trigger language plpgsql as $$ begin
 if new.score is null and not new.returned then perform polyglot.tt_push(g.teacher_id,'sub',new.assignment_id,interval '30 minutes') from polyglot.homework_assignments a join polyglot.groups g on g.id=a.group_id where a.id=new.assignment_id; end if; return null; end $$;
create trigger tt_sub after update of at on polyglot.homework_submissions for each row execute function polyglot.tt_sub();
create function polyglot.tt_sal() returns trigger language plpgsql as $$ begin
 if tg_op='DELETE' then if old.teacher_id is null then return null; end if;
  if exists(select 1 from polyglot.tt_queue where teacher_id=old.teacher_id and kind='sal' and key=old.id and sent_at is not null) then perform polyglot.tt_push(old.teacher_id,'salx',old.id||'|'||old.amount||'|'||old.month,interval '10 minutes'); end if;
  delete from polyglot.tt_queue where teacher_id=old.teacher_id and kind='sal' and key=old.id; return null; end if;
 if new.date>=polyglot.today()-7 then perform polyglot.tt_push(new.teacher_id,'sal',new.id,interval '10 minutes'); end if; return null; end $$;
create trigger tt_sal after insert or delete on polyglot.salaries for each row execute function polyglot.tt_sal();
create function polyglot.on_day(ds text,d date) returns bool language sql immutable as $$ select strpos(case ds when 'odd' then '135' when 'even' then '246' else ds end,extract(isodow from d)::text)>0 $$;
create function polyglot.tt_left(t text,m text) returns text language sql stable as $$ select E'\n'||'Shu oy jami berilgan: '||polyglot.uz_sum((x->>'paid')::int)||case when x->>'pct' is null then '' else E'\n'||'Hisoblangan: '||polyglot.uz_sum((x->>'sum')::numeric::int)||E'\n'||case when v<0 then 'Ortiqcha berilgan: ' else 'Qolgani: ' end||polyglot.uz_sum(abs(v)) end
 from jsonb_array_elements(polyglot.payroll(m)->'rows') x cross join lateral(select((x->>'sum')::numeric-(x->>'paid')::numeric)::int v)z where x->>'id'=t $$;
-- Matn yuborish paytida tuziladi, kerak bo'lmay qolgan bo'lsa null
create function polyglot.tt_text(t text,kd text,k text) returns text language sql stable as $$ select case kd
 when 'day' then(select '📅 Bugungi darslaringiz, '||polyglot.uz_day(k::date)||':'||string_agg(E'\n'||'• '||g.time||coalesce('–'||g.time_end,'')||' '||g.name||', '||(select count(*) from polyglot.students s where s.active and polyglot.in_group(s.id,g.id))||' o‘quvchi','' order by g.time,g.name) from polyglot.groups g where g.teacher_id=t and k::date=polyglot.today() and polyglot.on_day(g.days,k::date) having count(*)>0)
 when 'sub' then(select '📝 Uy vazifasi topshirildi: '||a.title||' ('||g.name||')'||E'\n'||'Tekshirish kerak: '||count(*)||' ta'||E'\n'||string_agg('• '||s.name||case when u.late then ' (kechikib)' else '' end,E'\n' order by s.name) from polyglot.homework_assignments a join polyglot.groups g on g.id=a.group_id join polyglot.homework_submissions u on u.assignment_id=a.id join polyglot.students s on s.id=u.student_id where a.id=k and g.teacher_id=t and u.score is null and not u.returned group by a.title,g.name)
 when 'examr' then(select '⏰ Ertaga imtihon: '||e.title||' ('||g.name||')'||E'\n'||polyglot.uz_day(e.day)||', '||e.time||coalesce('–'||e.time_end,'')||case when e.place<>'' then ', '||e.place else '' end from polyglot.exams e join polyglot.groups g on g.id=e.group_id where g.teacher_id=t and e.id||'|'||e.day||'|'||e.time=k and e.day=polyglot.today()+1)
 when 'sal' then(select '💰 Oylik berildi: '||polyglot.uz_sum(y.amount)||E'\n'||polyglot.uz_mon((y.month||'-01')::date)||' uchun, '||polyglot.uz_day(y.date)||polyglot.tt_left(t,y.month) from polyglot.salaries y where y.id=k and y.teacher_id=t)
 else '✅ Tuzatish: '||polyglot.uz_sum(split_part(k,'|',2)::int)||' oylik xato yozilgan edi, bekor qilindi.'||E'\n'||polyglot.uz_mon((split_part(k,'|',3)||'-01')::date)||polyglot.tt_left(t,split_part(k,'|',3)) end $$;
-- Ertalab bugungi darslar (hali boshlanmagani bo'lsa), 10:00 dan keyin ertangi imtihon
create function polyglot.tt_tick() returns void language plpgsql as $$ declare l timestamp:=now() at time zone 'Asia/Tashkent'; begin
 insert into polyglot.tt_queue(teacher_id,kind,key,send_at) select c.teacher_id,'day',l::date::text,now() from polyglot.tt_chats c where exists(select 1 from polyglot.groups g where g.teacher_id=c.teacher_id and polyglot.on_day(g.days,l::date) and g.time>to_char(l,'HH24:MI')) on conflict do nothing;
 if extract(hour from l)>=10 then insert into polyglot.tt_queue(teacher_id,kind,key,send_at) select c.teacher_id,'examr',e.id||'|'||e.day||'|'||e.time,now()+interval '10 minutes' from polyglot.tt_chats c join polyglot.groups g on g.teacher_id=c.teacher_id join polyglot.exams e on e.group_id=g.id where e.day=l::date+1 on conflict do nothing; end if;
 delete from polyglot.tt_links where expires<now(); delete from polyglot.tt_queue where send_at<now()-interval '40 days'; end $$;
create function polyglot.tt_op(r text,me text,op text) returns jsonb language plpgsql as $$ declare t text; b text; c text; begin
 if r='teacher' then t:=me; elsif r='admin' then select id into t from polyglot.teachers where admin_ref=me; end if; if t is null then perform polyglot.err('O‘qituvchi topilmadi.'); end if;
 delete from polyglot.tt_links where teacher_id=t;
 if op='myTgOff' then delete from polyglot.tt_chats where teacher_id=t; delete from polyglot.tt_queue where teacher_id=t and sent_at is null; return null; end if;
 select tg->>'bot' into b from polyglot.settings; if coalesce(b,'')='' then perform polyglot.err('Telegram bot hali ulanmagan. Bosh adminga ayting.'); end if;
 c:=encode(extensions.gen_random_bytes(12),'hex'); insert into polyglot.tt_links values(c,t,now()+interval '1 day'); return jsonb_build_object('url','https://t.me/'||b||'?start='||c); end $$;

-- Xarajat va sof foyda. Ustozlar oyligi payroll'dan o'zi olinadi (hisoblangani, ortiqcha berilgan bo'lsa berilgani), xarajatga qo'lda yozilmaydi
create table polyglot.expenses(id text primary key default polyglot.uid(),category text not null check(category in('Ijara','Reklama','Kommunal','Xodimlar','Jihoz va kitoblar','Soliq','Boshqa')),note text not null default '',amount int not null check(amount>0),date date not null,by text not null,at timestamptz not null default now(),ref text unique);
create index on polyglot.expenses(date);
alter table polyglot.expenses enable row level security;
create function polyglot.month_sum(m text) returns jsonb language sql stable as $$ select jsonb_build_object('month',m,'inc',i,'sal',s,'exp',e,'net',i-s-e) from(select
 (select coalesce(sum(amount),0) from polyglot.payments where date>=(m||'-01')::date and date<(m||'-01')::date+interval '1 month') i,
 (select coalesce(sum(greatest((r->>'sum')::bigint,(r->>'paid')::bigint)),0) from jsonb_array_elements(polyglot.payroll(m)->'rows') r)+(select coalesce(sum(amount),0) from polyglot.salaries where month=m and teacher_id is null) s,
 (select coalesce(sum(amount),0) from polyglot.expenses where date>=(m||'-01')::date and date<(m||'-01')::date+interval '1 month') e)z $$;
create function polyglot.finance(m text) returns jsonb language sql stable as $$ select polyglot.month_sum(m)||jsonb_build_object(
 'salPaid',(select coalesce(sum(amount),0) from polyglot.salaries where month=m),
 'noRate',(select count(*) from jsonb_array_elements(polyglot.payroll(m)->'rows') r where r->>'pct' is null and(r->>'n')::int>0),
 'debt',(select coalesce(sum(greatest(0,polyglot.debt(id))),0) from polyglot.students),
 'methods',(select coalesce(jsonb_agg(jsonb_build_object('name',method,'sum',a) order by a desc,method),'[]') from(select method,sum(amount) a from polyglot.payments where date>=(m||'-01')::date and date<(m||'-01')::date+interval '1 month' group by 1)x),
 'items',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'category',category,'note',note,'amount',amount,'date',date) order by date desc,at desc),'[]') from polyglot.expenses where date>=(m||'-01')::date and date<(m||'-01')::date+interval '1 month'),
 'trend',(select jsonb_agg(polyglot.month_sum(to_char((m||'-01')::date-k*interval '1 month','YYYY-MM')) order by k) from generate_series(0,5) k)) $$;
create function polyglot.expense_op(op text,d jsonb) returns jsonb language plpgsql as $$ declare i text:=nullif(d->>'id',''); m text:=d->>'month'; k text:=nullif(left(d->>'ref',60),''); c text:=d->>'category'; dt date; begin
 if coalesce(m,'') !~ '^\d{4}-(0[1-9]|1[0-2])$' or m>to_char(polyglot.today(),'YYYY-MM') then perform polyglot.err('Oyni tanlang.'); end if;
 if op='delExpense' then delete from polyglot.expenses where id=i;
 elsif op='saveExpense' then dt:=(d->>'date')::date;
  if c is null or c not in('Ijara','Reklama','Kommunal','Xodimlar','Jihoz va kitoblar','Soliq','Boshqa') then perform polyglot.err('Xarajat turini tanlang.'); end if;
  if coalesce(d->>'amount','') !~ '^\d{1,10}$' or(d->>'amount')::bigint not between 1 and 1000000000 then perform polyglot.err('Summa 1 so‘mdan 1 000 000 000 so‘mgacha bo‘lsin.'); end if;
  if dt is null or dt>polyglot.today() then perform polyglot.err('Sana bugundan keyin bo‘lmasin.'); end if;
  if i is not null then update polyglot.expenses set category=c,note=left(trim(coalesce(d->>'note','')),200),amount=(d->>'amount')::int,date=dt where id=i; if not found then perform polyglot.err('Xarajat topilmadi.'); end if;
  else insert into polyglot.expenses(category,note,amount,date,by,ref) values(c,left(trim(coalesce(d->>'note','')),200),(d->>'amount')::int,dt,'Bosh admin',k) on conflict(ref) do nothing; end if; end if;
 return polyglot.finance(m); end $$;
create function polyglot.save_courses(d jsonb) returns void language plpgsql as $$ declare x jsonb; begin
 select jsonb_agg(c order by o) into x from(select trim(v) c,min(o) o from jsonb_array_elements_text(d->'list') with ordinality q(v,o) where trim(v)<>'' group by 1)z;
 if x is null then perform polyglot.err('Kamida bitta fan yozing.'); end if;
 if jsonb_array_length(x)>50 or exists(select 1 from jsonb_array_elements_text(x) c where length(c)>60) then perform polyglot.err('50 tagacha fan yozing, har biri 60 belgidan oshmasin.'); end if;
 update polyglot.settings set courses=x where one; end $$;

-- Faqat polyglot-telegram funksiyasi (service_role) chaqiradi
create function public.polyglot_tg(p_op text,p_data jsonb default '{}') returns jsonb language plpgsql security definer set search_path=polyglot,extensions,pg_temp set statement_timeout='60s' as $$ declare c bigint:=(p_data->>'chat')::bigint; s text; x jsonb; y jsonb; begin
 case p_op
 when 'start' then update tg_owner set chat=c,name=left(coalesce(p_data->>'from',''),60),code=null,expires=null,next=now(),sent=null,tries=0 where code=p_data->>'code' and expires>now(); if found then return '{"owner":true}'; end if;
  delete from tt_links where code=p_data->>'code' and expires>now() returning teacher_id into s;
  if s is not null then insert into tt_chats(teacher_id,chat) values(s,c) on conflict(teacher_id) do update set chat=excluded.chat,at=now(); return jsonb_build_object('teacher',(select name from teachers where id=s)); end if;
  delete from tg_links where code=p_data->>'code' and expires>now() returning student_id into s; if s is null then return '{}'; end if;
  insert into tg_chats(chat,student_id) values(c,s) on conflict do nothing; return jsonb_build_object('name',(select name from students where id=s));
 when 'info' then return(select coalesce(jsonb_agg(z.name order by z.name),'[]') from tg_chats t join students z on z.id=t.student_id where t.chat=c)||(select coalesce(jsonb_agg(z.name||' (ustoz)' order by z.name),'[]') from tt_chats t join teachers z on z.id=t.teacher_id where t.chat=c)||case when exists(select 1 from tg_owner where chat=c) then '["haftalik zaxira nusxa"]' else '[]' end::jsonb;
 when 'stop' then update tg_owner set chat=null,name='',next=null where chat=c; delete from tg_chats where chat=c; delete from tt_queue q using tt_chats t where t.chat=c and q.teacher_id=t.teacher_id and q.sent_at is null; delete from tt_chats where chat=c; delete from tg_queue where chat=c and sent_at is null; return null;
 when 'take' then perform ensure_charges();
  with q as(update tg_queue set sent_at=now(),tries=tries+1 where id in(select id from tg_queue where sent_at is null and tries<5 and send_at between now()-interval '3 days' and now() order by send_at,id limit 25 for update skip locked) returning id,chat,student_id,kind,key)
  select coalesce(jsonb_agg(jsonb_build_object('id',id,'chat',chat,'text',tg_text(student_id,kind,key)) order by id),'[]') into x from q;
  with q as(update tt_queue set sent_at=now(),tries=tries+1 where id in(select id from tt_queue where sent_at is null and tries<5 and send_at between now()-interval '3 days' and now() order by send_at,id limit 25 for update skip locked) returning id,teacher_id,kind,key)
  select coalesce(jsonb_agg(jsonb_build_object('id',q.id,'chat',t.chat,'text',tt_text(q.teacher_id,q.kind,q.key)) order by q.id),'[]') into y from q join tt_chats t using(teacher_id); return x||y;
 -- Navbatdagi urinish vaqti oldindan yoziladi: yuborilmasa, 15 daqiqadan keyin, 4 martadan keyin ertasiga qayta uriniladi
 when 'bakTake' then update tg_owner set tries=tries+1,next=now()+case when tries<3 then interval '15 minutes' else interval '1 day' end where chat is not null and next<=now() returning chat into c; if c is null then return null; end if;
  return jsonb_build_object('chat',c,'date',today(),'students',(select count(*) from students),'payments',(select count(*) from payments),'data',backup_dump());
 when 'bakDone' then update tg_owner set sent=now(),tries=0,next=now()+interval '7 days' where chat=c; return null;
 when 'retry' then update tg_queue set sent_at=null,send_at=now()+interval '2 minutes' where id=(p_data->>'id')::bigint; update tt_queue set sent_at=null,send_at=now()+interval '2 minutes' where id=(p_data->>'id')::bigint; return null;
 when 'setup' then if p_data->>'bot' !~ '^\w{5,32}$' then perform err('Bot nomi noto‘g‘ri.'); end if; update settings set tg=tg||jsonb_build_object('bot',p_data->>'bot') where one; return null;
 else perform err('Noma’lum amal.'); end case; end $$;
do $$ declare x text; begin
 revoke all on all functions in schema polyglot from public;
 foreach x in array array['public','anon','authenticated'] loop if x='public' or exists(select 1 from pg_roles where rolname=x) then execute 'revoke all on function public.polyglot_tg(text,jsonb) from '||x; end if; end loop;
 grant execute on function public.polyglot_tg(text,jsonb) to service_role; end $$;

insert into branches(name,address) select i||'-filial',case i when 1 then 'Gagarin 86' else '' end from generate_series(1,11) i;
reset search_path;

-- ===== Zaxira nusxa =====
-- Haftalik nusxani oladigan yagona Telegram (bosh adminniki). Nusxaga kirmaydi.
create table polyglot.tg_owner(one bool primary key default true check(one),chat bigint,name text not null default '',code text,expires timestamptz,next timestamptz,sent timestamptz,tries int not null default 0);
insert into polyglot.tg_owner default values;
alter table polyglot.tg_owner enable row level security;
-- Hamma jadval bitta JSON'da, bazaning yopiq jadvalida. Kirmaydi: Click/Payme kalitlari, sessiyalar, bosh admin paroli, fayllarning o'zi (PDF, audio).
create table polyglot.backups(id text primary key default polyglot.uid(),at timestamptz not null default now(),kind text not null check(kind in('auto','manual','before')),n jsonb not null,size int not null,saved timestamptz,data jsonb not null);
create index on polyglot.backups(kind,at);
alter table polyglot.backups enable row level security;
-- Tartib muhim: avval bog'langan jadvallar. Yangi jadval qo'shilsa, shu ro'yxatga ham yozing.
create function polyglot.backup_tables() returns text[] language sql immutable as $$ select array['branches','teachers','levels','admins','accounts','groups','nos','students','enroll','trials','charges','payments','pay_parts','att','grades','coins','items','orders','deleted','files','level_materials','lessons','exams','exam_marks','news','homework_assignments','homework_submissions','tests','test_tries','teacher_pay','salaries','expenses','tg_chats','tt_chats'] $$;
create function polyglot.backup_dump() returns jsonb language plpgsql stable set search_path=polyglot,extensions,pg_temp as $$ declare t text; r jsonb; o jsonb:='{}'; begin
 foreach t in array backup_tables() loop execute format('select coalesce(jsonb_agg(to_jsonb(x)),''[]'') from polyglot.%I x%s',t,case t when 'accounts' then ' where ref<>''admin''' else '' end) into r; o:=o||jsonb_build_object(t,r); end loop;
 return jsonb_build_object('app','smart-step','v',1,'at',now(),'no',(select last_value from no_seq),'settings',(select to_jsonb(s) from settings s),'tables',o); end $$;
create function polyglot.backup_make(k text) returns text language plpgsql set search_path=polyglot,extensions,pg_temp as $$ declare d jsonb; i text; begin
 if k='auto' and exists(select 1 from backups where kind='auto' and(at at time zone 'Asia/Tashkent')::date=today()) then return null; end if;
 d:=backup_dump();
 insert into backups(kind,n,size,data,at) values(k,jsonb_build_object('students',jsonb_array_length(d->'tables'->'students'),'payments',jsonb_array_length(d->'tables'->'payments')),octet_length(d::text),d,clock_timestamp()) returning id into i;
 -- Saqlash muddati: har kungi 14 kun, oyning 1-kunidagisi yarim yil, qo'lda olingan oxirgi 10 ta, tiklashdan oldingi oxirgi 5 ta
 delete from backups b where kind='auto' and at<now()-(case when extract(day from at at time zone 'Asia/Tashkent')=1 then 190 else 14 end)*interval '1 day';
 delete from backups b where kind<>'auto' and(select count(*) from backups c where c.kind=b.kind and c.at>b.at)>=case b.kind when 'manual' then 10 else 5 end;
 return i; end $$;
create function polyglot.backup_restore(d jsonb) returns void language plpgsql set search_path=polyglot,extensions,pg_temp as $$ declare t text; c text; q jsonb; w jsonb; k int; begin
 if d->>'app' is distinct from 'smart-step' or d->>'v' is distinct from '1' or jsonb_typeof(d->'tables'->'students') is distinct from 'array' or jsonb_typeof(d->'tables'->'branches') is distinct from 'array' or jsonb_typeof(d->'settings') is distinct from 'object' then perform err('Bu fayl zaxira nusxa emas yoki buzilgan.'); end if;
 perform backup_make('before');
 select coalesce(jsonb_agg(to_jsonb(x)),'[]') into q from tg_queue x where sent_at is not null; select coalesce(jsonb_agg(to_jsonb(x)),'[]') into w from tt_queue x where sent_at is not null;
 foreach t in array backup_tables() loop execute format('alter table polyglot.%I disable trigger user',t); end loop;
 execute 'truncate polyglot.tg_queue,polyglot.tg_links,polyglot.tt_queue,polyglot.tt_links,polyglot.'||(select string_agg(quote_ident(x),',polyglot.') from unnest(backup_tables()) x where x not in('accounts','files'));
 delete from accounts where ref<>'admin';
 foreach t in array backup_tables() loop
  if jsonb_typeof(d->'tables'->t)='array' and jsonb_array_length(d->'tables'->t)>0 then
   -- Faqat ikkalasida bor ustunlar: eski nusxa yangi ustun qo'shilgandan keyin ham tiklanadi
   select string_agg(quote_ident(attname),',') into c from pg_attribute where attrelid=('polyglot.'||quote_ident(t))::regclass and attnum>0 and not attisdropped and d->'tables'->t->0 ? attname;
   execute format('insert into polyglot.%1$I(%2$s) select %2$s from jsonb_populate_recordset(null::polyglot.%1$I,$1)%3$s',t,c,case when t in('files','accounts') then ' on conflict do nothing' else '' end) using d->'tables'->t;
   get diagnostics k=row_count; if t not in('files','accounts') and k<>jsonb_array_length(d->'tables'->t) then raise exception 'backup % %',t,k; end if;
  end if;
  execute format('alter table polyglot.%I enable trigger user',t); end loop;
 select string_agg(quote_ident(attname),',') into c from pg_attribute where attrelid='polyglot.settings'::regclass and attnum>0 and not attisdropped and attname not in('one','tg') and d->'settings' ? attname;
 execute format('update polyglot.settings set (%1$s)=(select %1$s from jsonb_populate_record(null::polyglot.settings,$1)) where one',c) using d->'settings';
 update settings set tg=tg||coalesce(d->'settings'->'tg','{}')||jsonb_build_object('bot',tg->>'bot') where one;
 perform fix_parts();
 -- Yuborilgan xabarlar qayta ketmasligi uchun
 insert into tg_queue select x.* from jsonb_populate_recordset(null::tg_queue,q) x where exists(select 1 from students where id=x.student_id);
 insert into tt_queue select x.* from jsonb_populate_recordset(null::tt_queue,w) x where exists(select 1 from teachers where id=x.teacher_id);
 perform setval('no_seq',greatest((select last_value from no_seq),coalesce((d->>'no')::bigint,1)));
 perform setval('branches_ord_seq',coalesce((select max(ord) from branches),0)+1,false),setval('levels_ord_seq',coalesce((select max(ord) from levels),0)+1,false),setval('trials_id_seq',coalesce((select max(id) from trials),0)+1,false),setval('deleted_id_seq',coalesce((select max(id) from deleted),0)+1,false);
end $$;
create function public.polyglot_backup(p_token text,p_op text,p_data jsonb default '{}') returns jsonb language plpgsql security definer set search_path=polyglot,extensions,pg_temp set statement_timeout='60s' as $$ declare s sessions; d jsonb; i text:=p_data->>'id'; begin
 select * into s from sessions where token=digest(coalesce(p_token,''),'sha256') and expires>now();
 if s.role is null then return jsonb_build_object('error','SESSION'); end if;
 if s.role<>'admin' or s.ref<>'admin' then perform err('Buni faqat bosh admin qila oladi.'); end if;
 if p_op='make' then perform backup_make('manual');
 elsif p_op='get' then update backups set saved=now() where id=i returning data into d; if d is null then perform err('Nusxa topilmadi.'); end if; return jsonb_build_object('result',d);
 elsif p_op='restore' then
  if i is not null then select data into d from backups where id=i; if d is null then perform err('Nusxa topilmadi.'); end if; else d:=p_data->'file'; end if;
  begin perform backup_restore(d); exception when raise_exception then if sqlerrm like 'backup %' then raise log '%',sqlerrm; perform err('Nusxani tiklab bo‘lmadi. Hech narsa o‘zgarmadi.'); end if; raise;
   when others then raise log 'backup_restore: %',sqlerrm; perform err('Nusxani tiklab bo‘lmadi. Hech narsa o‘zgarmadi.'); end;
  delete from sessions where token<>s.token; perform ensure_charges();
 elsif p_op='tgLink' then if(select tg->>'bot' from settings)='' then perform err('Telegram bot hali ulanmagan. Bosh admin Sozlamalarda ulaydi.'); end if;
  update tg_owner set code=encode(gen_random_bytes(12),'hex'),expires=now()+interval '1 day' where one returning code into i; return jsonb_build_object('result',jsonb_build_object('url','https://t.me/'||(select tg->>'bot' from settings)||'?start='||i));
 elsif p_op='tgOff' then update tg_owner set chat=null,name='',code=null,next=null where one;
 elsif p_op<>'list' then perform err('Noma’lum amal.'); end if;
 return jsonb_build_object('result',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'at',at,'date',(at at time zone 'Asia/Tashkent')::date,'time',to_char(at at time zone 'Asia/Tashkent','HH24:MI'),'kind',kind,'n',n,'size',size,'saved',saved) order by at desc),'[]') from backups),'tg',(select jsonb_build_object('on',chat is not null,'name',name,'sent',(sent at time zone 'Asia/Tashkent')::date,'at',sent) from tg_owner))||case when p_op='restore' then jsonb_build_object('state',state(s.role,s.ref)) else '{}' end; end $$;
do $$ declare x text; begin
 revoke all on all functions in schema polyglot from public;
 foreach x in array array['public','authenticated','service_role'] loop if x='public' or exists(select 1 from pg_roles where rolname=x) then execute 'revoke all on function public.polyglot_backup(text,text,jsonb) from '||x; end if; end loop;
 grant execute on function public.polyglot_backup(text,text,jsonb) to anon; end $$;
