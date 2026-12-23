-- Polyglot: baza. PostgreSQL 14+ (o'z serveringiz yoki Supabase) uchun bir xil.
create schema if not exists extensions;
create extension if not exists pgcrypto with schema extensions;
do $$ begin if not exists(select 1 from pg_roles where rolname='anon') then create role anon nologin; end if; end $$;
create schema polyglot;
revoke all on schema polyglot from public;
set search_path=polyglot,extensions,pg_temp;

create function uid() returns text language sql volatile as $$ select replace(gen_random_uuid()::text,'-','') $$;
create function today() returns date language sql stable as $$ select (now() at time zone 'Asia/Tashkent')::date $$;

create table settings(one bool primary key default true check(one),rules jsonb not null,nop jsonb not null,demo bool not null default false);
insert into settings values(true,'{"p":5,"l":2,"5":10,"4":6,"3":3,"2":0}','{"same":1500,"stair":1000,"half":700,"pair":500,"triple":300,"tail":150,"plain":100}');
create table accounts(login text primary key check(login ~ '^[a-z0-9._-]{3,40}$'),pass text not null,role text not null check(role in('admin','teacher','student')),ref text not null,unique(role,ref));
create table sessions(token bytea primary key,role text not null,ref text not null,expires timestamptz not null);
create table attempts(login text not null,at timestamptz not null default now());
create index on attempts(login,at);
create table branches(id text primary key default uid(),name text not null check(name<>''),address text not null default '',ord serial);
create table teachers(id text primary key default uid(),name text not null check(name<>''),phone text not null default '');
-- Bosh admin: accounts(role='admin',ref='admin'). Uning administratorlari shu jadvalda (ref=admins.id)
create table admins(id text primary key default uid(),name text not null check(name<>''),phone text not null default '',branch_id text not null references branches);
create table groups(id text primary key default uid(),name text not null check(name<>''),course text not null,level text not null,branch_id text not null references branches,teacher_id text references teachers,days text not null check(days in('odd','even')),time text not null check(time ~ '^\d\d:\d\d$'),price int not null check(price>=0));
create index on groups(teacher_id);
create sequence no_seq start 100001;
create table nos(no int primary key check(no between 100000 and 999999));
create table students(id text primary key default uid(),name text not null check(name<>''),phone text not null default '',group_id text references groups,joined date not null,active_from date not null,discount int not null default 0 check(discount between 0 and 100),active bool not null default true,no int not null unique references nos,moved jsonb,parent text not null default '',note text not null default '',trial bool not null default false);
create index on students(group_id);
-- Sinov darslari hisobi: o'quvchi o'chirilsa ham soni qoladi
create table trials(id serial primary key,student_id text references students on delete set null,branch_id text references branches,date date not null,accepted date);
create index on trials(student_id);
create table charges(student_id text references students on delete cascade,month text check(month ~ '^\d{4}-\d\d$'),amount int not null check(amount>=0),primary key(student_id,month));
create table payments(id text primary key default uid(),student_id text references students on delete set null,branch_id text references branches,amount int not null check(amount>0),date date not null,method text not null,at timestamptz not null default now(),by text);
create index on payments(student_id);create index on payments(date);
create table att(group_id text references groups on delete cascade,date date,student_id text references students on delete cascade,v text not null check(v in('p','l','a')),primary key(group_id,date,student_id));
create index on att(student_id);create index on att(date);
create table grades(group_id text references groups on delete cascade,date date,student_id text references students on delete cascade,score int not null check(score between 0 and 100),primary key(group_id,date,student_id));
create index on grades(student_id);create index on grades(date);
create table coins(student_id text references students on delete cascade,key text,amount int not null,reason text not null,date date not null,primary key(student_id,key));
create table items(id text primary key default uid(),emoji text not null default '',name text not null check(name<>''),price int not null check(price>0),stock int not null check(stock>=0));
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
-- Oylik hisob bir marta yoziladi, keyin narx o'zgarsa eski oylar o'zgarmaydi
create function ensure_charges() returns void language sql as $$
 insert into polyglot.charges select s.id,to_char(m,'YYYY-MM'),round(g.price*(100-s.discount)/100.0)
 from polyglot.students s join polyglot.groups g on g.id=s.group_id cross join lateral generate_series(date_trunc('month',s.active_from::timestamp),date_trunc('month',polyglot.today()::timestamp),'1 month') m
 where s.active and not s.trial and not exists(select 1 from polyglot.charges c where c.student_id=s.id and c.month=to_char(m,'YYYY-MM')) on conflict do nothing $$;
create function balance(s text) returns int language sql stable as $$ select (coalesce((select sum(amount) from polyglot.coins where student_id=s),0)-coalesce((select sum(price) from polyglot.orders where student_id=s and status<>'cancelled'),0))::int $$;
create function debt(s text) returns int language sql stable as $$ select (coalesce((select sum(amount) from polyglot.charges where student_id=s),0)-coalesce((select sum(amount) from polyglot.payments where student_id=s),0))::int $$;
create function stat(s text,g text,money bool) returns jsonb language sql stable as $$ select jsonb_build_object(
 'bal',polyglot.balance(s),'avg',(select avg(score)::float8 from polyglot.grades where student_id=s and group_id=g),
 'n',(select count(*) from polyglot.att where student_id=s),'pr',(select count(*) from polyglot.att where student_id=s and v<>'a'),
 'all',coalesce((select sum(amount) from polyglot.coins where student_id=s),0),'m',coalesce((select sum(amount) from polyglot.coins where student_id=s and date>=date_trunc('month',polyglot.today()::timestamp)),0))
 ||case when money then jsonb_build_object('debt',polyglot.debt(s)) else '{}' end $$;
create function days(gs text[],a date,b date) returns jsonb language sql stable as $$ select jsonb_build_object(
 'att',coalesce((select jsonb_object_agg(k,o) from(select group_id||'|'||date k,jsonb_object_agg(student_id,v) o from polyglot.att where group_id=any(gs) and date between a and b group by 1)x),'{}'),
 'grades',coalesce((select jsonb_object_agg(k,o) from(select group_id||'|'||date k,jsonb_object_agg(student_id,score) o from polyglot.grades where group_id=any(gs) and date between a and b group by 1)x),'{}')) $$;

-- Administrator faqat o'z filialini boshqaradi, bosh admin (me='admin') hammasini
create function in_branch(me text,b text) returns bool language sql stable as $$ select me='admin' or exists(select 1 from polyglot.admins where id=me and branch_id=b) $$;
create function own_teacher(me text,t text) returns bool language sql stable as $$ select me='admin' or not exists(select 1 from polyglot.groups where teacher_id=t and not polyglot.in_branch(me,branch_id)) $$;

create function state(r text,me text) returns jsonb language plpgsql as $$
declare o jsonb; st polyglot.settings; adm bool:=r='admin'; chief bool:=r='admin' and me='admin'; gs text[]; t0 date:=date_trunc('month',polyglot.today()::timestamp);
begin
 perform polyglot.ensure_charges(); select * into st from polyglot.settings;
 select coalesce(array_agg(id),'{}') into gs from polyglot.groups where(adm and polyglot.in_branch(me,branch_id)) or(r='teacher' and teacher_id=me);
 o:=jsonb_build_object('me',jsonb_build_object('role',r,'id',me,'chief',adm and me='admin','name',(select name from polyglot.admins where adm and id=me),'branchId',(select branch_id from polyglot.admins where adm and id=me)),'rules',st.rules,'noPrices',st.nop,'demo',st.demo and adm and me='admin',
 'admins',case when adm and me='admin' then(select coalesce(jsonb_agg(jsonb_build_object('id',a.id,'name',a.name,'phone',a.phone,'branchId',a.branch_id,'login',ac.login) order by a.name),'[]') from polyglot.admins a join polyglot.accounts ac on ac.role='admin' and ac.ref=a.id) else '[]' end,
 'branches',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'address',address) order by ord),'[]') from polyglot.branches),
 'groups',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'name',name,'course',course,'level',level,'branchId',branch_id,'teacherId',coalesce(teacher_id,''),'days',days,'time',time)||case when adm and id=any(gs) then jsonb_build_object('price',price) else '{}' end),'[]') from polyglot.groups),
 'teachers',(select coalesce(jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'att',(select round(100.0*count(*) filter(where a.v<>'a')/nullif(count(*),0)) from polyglot.att a join polyglot.groups g on g.id=a.group_id where g.teacher_id=t.id))
   ||case when adm and polyglot.own_teacher(me,t.id) then jsonb_build_object('phone',t.phone,'login',(select login from polyglot.accounts where role='teacher' and ref=t.id)) else '{}' end),'[]') from polyglot.teachers t),
 'students',(select coalesce(jsonb_agg(jsonb_build_object('id',s.id,'name',s.name,'no',s.no,'groupId',coalesce(s.group_id,''),'active',s.active,'trial',s.trial,'st',
   case when chief or s.group_id=any(gs) or(r='student' and s.id=me) then polyglot.stat(s.id,s.group_id,adm or r='student') else jsonb_build_object('all',c.a,'m',c.m) end)
   ||case when chief or s.group_id=any(gs) or(r='student' and s.id=me) then jsonb_build_object('phone',s.phone,'joined',s.joined,'discount',s.discount,'login',ac.login,'moved',case when adm then s.moved end)||case when adm then jsonb_build_object('parent',s.parent,'note',s.note) else '{}' end else '{}' end),'[]')
   from polyglot.students s left join polyglot.accounts ac on ac.role='student' and ac.ref=s.id
   left join lateral(select coalesce(sum(amount),0) a,coalesce(sum(amount) filter(where date>=t0),0) m from polyglot.coins where student_id=s.id) c on true
   where chief or(adm and s.group_id=any(gs)) or(s.active and(s.group_id is not null or r='teacher' or s.id=me))),
 'shop',(select coalesce(jsonb_agg(jsonb_build_object('id',id,'emoji',emoji,'name',name,'price',price,'stock',stock)),'[]') from polyglot.items),
 'usedNos',case when r='teacher' then '[]' else(select coalesce(jsonb_agg(no),'[]') from polyglot.nos) end,
 'orders',case when r='teacher' then '[]' else(select coalesce(jsonb_agg(x),'[]') from(select id,student_id "studentId",name,price,date,status from polyglot.orders where chief or(adm and student_id in(select id from polyglot.students where group_id=any(gs))) or student_id=me order by status='new' desc,at desc limit 200)x) end,
 'coins',case when r='student' then(select coalesce(jsonb_agg(x),'[]') from(select student_id "studentId",reason,amount,date from polyglot.coins where student_id=me order by date desc limit 30)x) else '[]' end,
 'payments',case when r='teacher' then '[]' else(select coalesce(jsonb_agg(x),'[]') from(select id,student_id "studentId",branch_id "branchId",amount,date,method,case when adm then by end "by" from polyglot.payments where(adm and(chief or polyglot.in_branch(me,branch_id)) and date>=t0-interval '2 months') or student_id=me order by date desc,at desc)x) end,
 'trials',case when adm then(select coalesce(jsonb_agg(x),'[]') from(select branch_id "branchId",count(*) n,count(accepted) ok from polyglot.trials where date>=t0 and(chief or polyglot.in_branch(me,branch_id)) group by 1)x) else '[]' end,
 'charges',case when r='student' then jsonb_build_object(me,(select coalesce(jsonb_object_agg(month,amount),'{}') from polyglot.charges where student_id=me)) else '{}' end,
 'deleted',case when adm then(select coalesce(jsonb_agg(x),'[]') from(select no,date,grp "group",by,debt from polyglot.deleted where chief or polyglot.in_branch(me,branch_id) order by id desc limit 200)x) else '[]' end,
 'login',(select login from polyglot.accounts where role=r and ref=me));
 if r='student' then o:=o||jsonb_build_object(
  'att',(select coalesce(jsonb_object_agg(group_id||'|'||date,jsonb_build_object(me,v)),'{}') from(select * from polyglot.att where student_id=me order by date desc limit 20)x),
  'grades',(select coalesce(jsonb_object_agg(group_id||'|'||date,jsonb_build_object(me,score)),'{}') from(select * from polyglot.grades where student_id=me order by date desc limit 20)x));
 else o:=o||polyglot.days(gs,polyglot.today()-14,polyglot.today()); end if;
 return o; end $$;

create function do_op(r text,me text,op text,d jsonb) returns jsonb language plpgsql as $$
declare i text:=nullif(d->>'id',''); g polyglot.groups; s polyglot.students; it polyglot.items; od polyglot.orders; ru jsonb; k text; v text; n int; dt date; x jsonb; key text; t date:=polyglot.today(); adm bool:=r='admin'; tri bool;
begin
 if op='state' then return null; end if;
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
    if not exists(select 1 from polyglot.students where id=k and group_id=g.id) and not exists(select 1 from polyglot.att where group_id=g.id and date=dt and student_id=k) then perform polyglot.err('O‘quvchi bu guruhda emas.'); end if;
    if v is null then delete from polyglot.att where group_id=g.id and date=dt and student_id=k;
    else insert into polyglot.att values(g.id,dt,k,v) on conflict(group_id,date,student_id) do update set v=excluded.v; end if;
    perform polyglot.set_coin(k,'a|'||key,case when v in('p','l') then(ru->>v)::int else 0 end,case v when 'p' then 'Darsga keldi' else 'Darsga kechikib keldi' end,dt);
    if v='a' then delete from polyglot.grades where group_id=g.id and date=dt and student_id=k; perform polyglot.set_coin(k,'b|'||key,0,'',dt); end if;
   end loop;
  else k:=d->>'studentId'; n:=(d->>'score')::int;
   if not exists(select 1 from polyglot.students where id=k and group_id=g.id) and not exists(select 1 from polyglot.grades where group_id=g.id and date=dt and student_id=k) then perform polyglot.err('O‘quvchi bu guruhda emas.'); end if;
   if n is null then delete from polyglot.grades where group_id=g.id and date=dt and student_id=k;
   else if n not between 0 and 100 then perform polyglot.err('Ball 0 dan 100 gacha bo‘lsin.'); end if;
    if exists(select 1 from polyglot.att where group_id=g.id and date=dt and student_id=k and att.v='a') then perform polyglot.err('O‘quvchi bu darsga kelmagan.'); end if;
    insert into polyglot.grades values(g.id,dt,k,n) on conflict(group_id,date,student_id) do update set score=excluded.score; end if;
   perform polyglot.set_coin(k,'b|'||key,case when n is null then 0 else(ru->>polyglot.five(n))::int end,n||' ball ('||polyglot.five(n)||' baho)',dt);
  end if;
  return polyglot.days(array[g.id],dt,dt)||jsonb_build_object('st',(select jsonb_object_agg(z.id,polyglot.stat(z.id,z.group_id,adm)) from polyglot.students z where z.id in(select jsonb_object_keys(d->'marks') union select k)));
 end if;

 if op in('saveStudent','delStudent','resetStudent','takeStudent','moveStudent','acceptStudent') then
  if i is not null then select * into s from polyglot.students where id=i for update;
   if s.id is null then perform polyglot.err('O‘quvchi topilmadi.'); end if;
   if adm and me<>'admin' and not exists(select 1 from polyglot.groups where id=s.group_id and polyglot.in_branch(me,branch_id)) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
   if not adm and not(case when op='takeStudent' then s.active and s.group_id is null else exists(select 1 from polyglot.groups where id=s.group_id and teacher_id=me) end) then perform polyglot.err('Bu o‘quvchi sizning sinfingizda emas.'); end if;
  elsif op<>'saveStudent' then perform polyglot.err('O‘quvchi topilmadi.'); end if;
  if op='resetStudent' then return jsonb_build_object('name',s.name)||polyglot.reset_pass('student',i); end if;
  if op='delStudent' then perform polyglot.ensure_charges();
   insert into polyglot.deleted(branch_id,no,date,grp,by,debt) values((select branch_id from polyglot.groups where id=s.group_id),s.no,t,coalesce((select name from polyglot.groups where id=s.group_id),'Guruhsiz'),case when adm then coalesce((select name from polyglot.admins where id=me),'Admin') else(select name from polyglot.teachers where id=me) end,greatest(0,polyglot.debt(i)));
   update polyglot.items set stock=stock+q.c from(select item_id,count(*) c from polyglot.orders where student_id=i and status='new' group by 1)q where q.item_id=items.id;
   delete from polyglot.accounts where role='student' and ref=i; delete from polyglot.sessions where role='student' and ref=i; delete from polyglot.students where id=i; return null;
  end if;
  v:=nullif(d->>'groupId','');
  if op='moveStudent' then if not adm then perform polyglot.err('Ruxsat yo‘q.'); end if;
   select * into g from polyglot.groups where id=v; if g.id is null or g.id=s.group_id then perform polyglot.err('Boshqa guruhni tanlang.'); end if;
   perform polyglot.ensure_charges();
   update polyglot.students set group_id=v,active_from=case when s.group_id is null then t else active_from end,moved=jsonb_build_object('from',coalesce((select y.name||', '||b.name from polyglot.groups y join polyglot.branches b on b.id=y.branch_id where y.id=s.group_id),'Guruhsiz'),'date',t,'by',coalesce((select name from polyglot.admins where id=me),'Bosh admin')) where id=i; return null;
  end if;
  if not adm and not exists(select 1 from polyglot.groups where id=v and teacher_id=me) then perform polyglot.err('Bu guruh sizniki emas.'); end if;
  if adm and me<>'admin' and not exists(select 1 from polyglot.groups where id=v and polyglot.in_branch(me,branch_id)) then perform polyglot.err('O‘z filialingizdagi guruhni tanlang.'); end if;
  if op='acceptStudent' then if not adm then perform polyglot.err('Ruxsat yo‘q.'); end if;
   if not s.trial then perform polyglot.err('Bu o‘quvchi allaqachon qabul qilingan.'); end if; if v is null then perform polyglot.err('Guruhni tanlang.'); end if;
   update polyglot.students set trial=false,active=true,group_id=v,active_from=t,discount=coalesce((d->>'discount')::int,discount) where id=i;
   if d ? 'first' then insert into polyglot.charges values(i,to_char(t,'YYYY-MM'),(d->>'first')::int) on conflict(student_id,month) do update set amount=excluded.amount; end if;
   update polyglot.trials set accepted=t where student_id=i and accepted is null; return null;
  end if;
  if op='takeStudent' then update polyglot.students set group_id=v,active_from=t where id=i; return jsonb_build_object('name',s.name)||polyglot.reset_pass('student',i); end if;
  if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Ismni yozing.'); end if;
  if i is null then dt:=case when adm then coalesce((d->>'joined')::date,t) else t end; tri:=coalesce((d->>'trial')::bool,false);
   if tri and v is null then perform polyglot.err('Guruhni tanlang.'); end if;
   insert into polyglot.students(trial,parent,note,name,phone,group_id,joined,active_from,discount,no) values(tri,case when adm then coalesce(d->>'parent','') else '' end,case when adm then left(coalesce(trim(d->>'note'),''),300) else '' end,trim(d->>'name'),coalesce(d->>'phone',''),v,dt,dt,case when adm then coalesce((d->>'discount')::int,0) else 0 end,polyglot.new_no()) returning id,name into i,k;
   if tri then insert into polyglot.trials(student_id,branch_id,date) values(i,(select branch_id from polyglot.groups where id=v),t); end if;
   if adm and not tri and v is not null and d ? 'first' and dt<=t then insert into polyglot.charges values(i,to_char(dt,'YYYY-MM'),(d->>'first')::int); end if;
   return polyglot.make_account('student',i,k);
  end if;
  perform polyglot.ensure_charges();
  if d ? 'login' then perform polyglot.set_account('student',i,d->>'login',d->>'pass'); end if;
  update polyglot.students set name=trim(d->>'name'),phone=coalesce(d->>'phone',''),group_id=v,active_from=case when s.group_id is null and v is not null then t else active_from end where id=i;
  if adm then dt:=coalesce((d->>'joined')::date,s.joined);
   update polyglot.students set parent=coalesce(d->>'parent',parent),note=left(coalesce(trim(d->>'note'),note),300),joined=dt,discount=coalesce((d->>'discount')::int,discount),active=coalesce((d->>'active')::bool,active),
    active_from=case when not s.active and(d->>'active')::bool then t when dt<>s.joined then dt else active_from end where id=i;
   if not(select active from polyglot.students where id=i) then delete from polyglot.sessions where role='student' and ref=i; end if;
  end if;
  if coalesce(d->>'pass','')<>'' then return jsonb_build_object('name',trim(d->>'name'),'login',lower(trim(d->>'login')),'pass',d->>'pass'); end if;
  return null;
 end if;

 if not adm then perform polyglot.err('Ruxsat yo‘q.'); end if;
 if me<>'admin' and op in('saveSub','delSub','rules','nop','saveBranch','delPay','clearDemo','saveItem','delItem') then perform polyglot.err('Buni faqat bosh admin qila oladi.'); end if;
 if me<>'admin' then
  if op in('student','setCharges','pay') and not exists(select 1 from polyglot.students z join polyglot.groups y on y.id=z.group_id where z.id=case when op='pay' then d->>'studentId' else i end and polyglot.in_branch(me,y.branch_id)) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
  if op in('saveGroup','delGroup') and((i is not null and not exists(select 1 from polyglot.groups where id=i and polyglot.in_branch(me,branch_id))) or(op='saveGroup' and not polyglot.in_branch(me,d->>'branchId'))) then perform polyglot.err('Bu guruh sizning filialingizda emas.'); end if;
  if op in('saveTeacher','delTeacher') and i is not null and not polyglot.own_teacher(me,i) then perform polyglot.err('Bu o‘qituvchi boshqa filialda ham dars beradi. Bosh adminga ayting.'); end if;
  if op in('give','cancelOrder') and not exists(select 1 from polyglot.orders o join polyglot.students z on z.id=o.student_id join polyglot.groups y on y.id=z.group_id where o.id=i and polyglot.in_branch(me,y.branch_id)) then perform polyglot.err('Bu o‘quvchi sizning filialingizda emas.'); end if;
 end if;
 case op
 when 'saveSub' then if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Ismni yozing.'); end if;
  if not exists(select 1 from polyglot.branches where id=d->>'branchId') then perform polyglot.err('Filialni tanlang.'); end if;
  if i is null then insert into polyglot.admins(name,phone,branch_id) values(trim(d->>'name'),coalesce(d->>'phone',''),d->>'branchId') returning id,name into i,k; return polyglot.make_account('admin',i,k); end if;
  update polyglot.admins set name=trim(d->>'name'),phone=coalesce(d->>'phone',''),branch_id=d->>'branchId' where id=i; if not found then perform polyglot.err('Administrator topilmadi.'); end if;
  perform polyglot.set_account('admin',i,d->>'login',d->>'pass');
  if coalesce(d->>'pass','')<>'' then return jsonb_build_object('name',trim(d->>'name'),'login',lower(trim(d->>'login')),'pass',d->>'pass'); end if;
 when 'delSub' then delete from polyglot.admins where id=i; if not found then perform polyglot.err('Administrator topilmadi.'); end if;
  delete from polyglot.accounts where role='admin' and ref=i; delete from polyglot.sessions where role='admin' and ref=i;
 when 'student' then return jsonb_build_object('charges',(select coalesce(jsonb_object_agg(month,amount),'{}') from polyglot.charges where student_id=i),'payments',(select coalesce(jsonb_agg(q),'[]') from(select id,amount,date,method,by from polyglot.payments where student_id=i order by date desc,at desc)q));
 when 'setCharges' then for k,v in select * from jsonb_each_text(d->'charges') loop update polyglot.charges set amount=v::int where student_id=i and month=k; end loop;
 when 'pay' then select * into s from polyglot.students where id=d->>'studentId'; if s.id is null then perform polyglot.err('O‘quvchini tanlang.'); end if;
  if(d->>'date')::date>t then perform polyglot.err('Sana bugundan keyin bo‘lmasin.'); end if;
  insert into polyglot.payments(by,student_id,branch_id,amount,date,method) values(coalesce((select name from polyglot.admins where id=me),'Bosh admin'),s.id,(select branch_id from polyglot.groups where id=s.group_id),(d->>'amount')::int,(d->>'date')::date,d->>'method');
 when 'delPay' then delete from polyglot.payments where id=i;
 when 'saveGroup' then perform polyglot.ensure_charges();
  if i is null then insert into polyglot.groups(name,course,level,branch_id,teacher_id,days,time,price) values(trim(d->>'name'),d->>'course',d->>'level',d->>'branchId',nullif(d->>'teacherId',''),d->>'days',d->>'time',(d->>'price')::int);
  else update polyglot.groups set name=trim(d->>'name'),course=d->>'course',level=d->>'level',branch_id=d->>'branchId',teacher_id=nullif(d->>'teacherId',''),days=d->>'days',time=d->>'time',price=(d->>'price')::int where id=i; end if;
 when 'delGroup' then if exists(select 1 from polyglot.students where group_id=i) then perform polyglot.err('Guruhda o‘quvchi bor (ketganlar ham). Avval ularni boshqa guruhga o‘tkazing.'); end if; delete from polyglot.groups where id=i;
 when 'saveBranch' then if i is null then insert into polyglot.branches(name,address) values(trim(d->>'name'),d->>'address'); else update polyglot.branches set name=trim(d->>'name'),address=d->>'address' where id=i; end if;
 when 'saveTeacher' then if coalesce(trim(d->>'name'),'')='' then perform polyglot.err('Ismni yozing.'); end if;
  if i is null then insert into polyglot.teachers(name,phone) values(trim(d->>'name'),d->>'phone') returning id,name into i,k; return polyglot.make_account('teacher',i,k); end if;
  perform polyglot.set_account('teacher',i,d->>'login',d->>'pass'); update polyglot.teachers set name=trim(d->>'name'),phone=d->>'phone' where id=i;
  if coalesce(d->>'pass','')<>'' then return jsonb_build_object('name',trim(d->>'name'),'login',lower(trim(d->>'login')),'pass',d->>'pass'); end if;
 when 'delTeacher' then if exists(select 1 from polyglot.groups where teacher_id=i) then perform polyglot.err('Bu o‘qituvchining guruhi bor. Avval guruhga boshqa ustoz tayinlang.'); end if;
  delete from polyglot.accounts where role='teacher' and ref=i; delete from polyglot.sessions where role='teacher' and ref=i; delete from polyglot.teachers where id=i;
 when 'saveItem' then if i is null then insert into polyglot.items(emoji,name,price,stock) values(d->>'emoji',trim(d->>'name'),(d->>'price')::int,(d->>'stock')::int); else update polyglot.items set emoji=d->>'emoji',name=trim(d->>'name'),price=(d->>'price')::int,stock=(d->>'stock')::int where id=i; end if;
 when 'delItem' then delete from polyglot.items where id=i;
 when 'give','cancelOrder' then select * into od from polyglot.orders where id=i for update; if od.status is distinct from 'new' then perform polyglot.err('Bu buyurtma yopilgan.'); end if;
  update polyglot.orders set status=case op when 'give' then 'given' else 'cancelled' end where id=i; if op='cancelOrder' then update polyglot.items set stock=stock+1 where id=od.item_id; end if;
 when 'rules' then select jsonb_object_agg(q,(d->>q)::int) into x from unnest(array['p','l','5','4','3','2'])q; if exists(select 1 from jsonb_each(x) e where e.value='null' or(e.value#>>'{}')::int not between 0 and 1000) then perform polyglot.err('Raqam noto‘g‘ri.'); end if; update polyglot.settings set rules=x where one;
 when 'nop' then select jsonb_object_agg(q,(d->>q)::int) into x from unnest(array['same','stair','half','pair','triple','tail','plain'])q; if exists(select 1 from jsonb_each(x) e where e.value='null' or(e.value#>>'{}')::int<1) then perform polyglot.err('Narx noto‘g‘ri.'); end if; update polyglot.settings set nop=x where one;
 when 'saveAdmin' then perform polyglot.set_account('admin',me,d->>'login',d->>'pass');
 when 'clearDemo' then if not(select demo from polyglot.settings) then perform polyglot.err('Baza allaqachon ishchi holatda.'); end if;
  delete from polyglot.accounts where role<>'admin'; delete from polyglot.sessions where role<>'admin'; delete from polyglot.payments where true; delete from polyglot.students where true; delete from polyglot.groups where true; delete from polyglot.teachers where true; delete from polyglot.items where true; delete from polyglot.deleted where true; delete from polyglot.trials where true; delete from polyglot.nos where true; alter sequence polyglot.no_seq restart; update polyglot.settings set demo=false where one;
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
 return jsonb_build_object('result',x)||case when p_op in('day','setAtt','setGrade','student') then '{}' else jsonb_build_object('state',state(s.role,s.ref)) end;
end $$;
revoke all on all functions in schema polyglot from public;
revoke all on function public.polyglot_login(text,text),public.polyglot_api(text,text,jsonb) from public;
grant execute on function public.polyglot_login(text,text),public.polyglot_api(text,text,jsonb) to anon;
insert into branches(name,address) select i||'-filial',case i when 1 then 'Gagarin 86' else '' end from generate_series(1,11) i;
reset search_path;
