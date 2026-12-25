-- Namuna ma'lumot (o'ylab topilgan). Admin "Bo'sh bazadan boshlash" bilan o'chiradi.
do $$ declare b text[]; t text[]; g text[]; x record; i int; s text; j date; td date:=polyglot.today(); k int; q int; v text; n int; ru jsonb; nm text;
 f text[]:='{Aziza,Bekzod,Dilnoza,Jasur,Kamola,Lola,Malika,Nodir,Otabek,Rustam,Sevara,Timur,Umida,Zarina,Sardor}'; l text[]:='{Karimov,Rahimov,Aliyev,Yusupov,Nazarov,Saidov,Ergashev}';
begin
 select array_agg(id order by ord) into b from polyglot.branches; select rules into ru from polyglot.settings;
 for i in 1..4 loop insert into polyglot.teachers(name) values(i||'-ustoz (namuna)') returning id into s; t[i]:=s; perform polyglot.make_account('teacher',s,'ustoz'||i); end loop;
 for x in select * from(values(1,'GE-101','General English','A1',1,'odd','09:00',400000),(2,'GE-204','General English','A2',1,'even','14:00',400000),(3,'GE-310','General English','B1',2,'odd','16:00',450000),(4,'IELTS-12','IELTS','B2',2,'even','18:00',600000),(5,'IELTS-15','IELTS','C1',3,'odd','18:00',600000),(6,'TOEFL-3','TOEFL','B2',4,'even','10:00',600000)) z(i,name,course,level,br,days,tm,price) loop
  insert into polyglot.groups(name,course,level_id,branch_id,teacher_id,days,time,price) values(x.name,x.course,(select id from polyglot.levels where name=x.level),b[x.br],t[(x.i-1)%4+1],x.days,x.tm,x.price) returning id into s; g[x.i]:=s; end loop;
 for i in 0..35 loop j:=(date_trunc('month',td::timestamp)-make_interval(months=>i*7%4))::date+case when i*7%4=0 then 0 else i%20 end;
  nm:=f[i%15+1]||' '||l[(i+i/15)%7+1]||case when f[i%15+1] in('Aziza','Dilnoza','Kamola','Lola','Malika','Sevara','Umida','Zarina') then 'a' else '' end;
  insert into polyglot.students(name,phone,group_id,joined,active_from,discount,no) values(nm,'+998 90 000 00 '||lpad((i+1)::text,2,'0'),g[i%6+1],j,j,case when i%9=4 then 10 else 0 end,polyglot.new_no()) returning id into s; perform polyglot.make_account('student',s,nm); end loop;
 perform polyglot.ensure_charges();
 insert into polyglot.payments(student_id,branch_id,amount,date,method) select c.student_id,gr.branch_id,c.amount,least(td,greatest(st.joined,(c.month||'-05')::date)),(array['Naqd','Karta','Click / Payme'])[st.no%3+1] from polyglot.charges c join polyglot.students st on st.id=c.student_id join polyglot.groups gr on gr.id=st.group_id where not(c.month=to_char(td,'YYYY-MM') and st.no%4=1) and c.amount>0;
 for x in select st.id sid,st.no,gr.id gid,dd::date d from polyglot.students st join polyglot.groups gr on gr.id=st.group_id cross join generate_series(td-20,td-1,'1 day') dd where st.joined<=dd and extract(dow from dd) in(select unnest(case gr.days when 'odd' then array[1,3,5] else array[2,4,6] end)) loop
  q:=(x.no*7+extract(day from x.d)::int*5)%12; v:=case q when 0 then 'a' when 1 then 'l' else 'p' end;
  insert into polyglot.att values(x.gid,x.d,x.sid,v); if v<>'a' then perform polyglot.set_coin(x.sid,'a|'||x.gid||'|'||x.d,(ru->>v)::int,case v when 'p' then 'Darsga keldi' else 'Darsga kechikib keldi' end,x.d);
   n:=case when x.no%7=3 then 40+q*2 else 66+(x.no*11+q*5)%35 end; insert into polyglot.grades values(x.gid,x.d,x.sid,n,x.d+interval '12 hours'); perform polyglot.set_coin(x.sid,'b|'||x.gid||'|'||x.d,(ru->>polyglot.five(n))::int,n||' ball ('||polyglot.five(n)||' baho)',x.d); end if; end loop;
 insert into polyglot.items(emoji,name,price,stock) values('🖊️','Ruchka',20,50),('📓','Daftar',40,30),('📚','Ingliz tilida kitob',150,8),('🥤','Termokrujka',250,5),('👕','Futbolka',400,4),('🎧','Quloqchin',900,1);
 update polyglot.levels l set price=(select max(price) from polyglot.groups where level_id=l.id and price>0) where exists(select 1 from polyglot.groups where level_id=l.id and price>0);
 update polyglot.settings set demo=true,prices=prices||'{"mode":"level"}' where one;
end $$;
