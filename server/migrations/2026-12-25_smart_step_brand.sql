-- Rebrending: settings jadvaliga brend maydonlari. Oldin bunday maydon yo'q edi. Qayta ishga tushirsa ham xavfsiz.
-- Interfeys matnlari template.html ichida; bu maydonlar hisobot va kelajakdagi xabarlar uchun.
begin;
alter table polyglot.settings add column if not exists school_name text not null default 'Smart Step School',add column if not exists tagline text not null default 'Success Starts From Us',add column if not exists founder text not null default 'Parvina Khursandovna';
update polyglot.settings set school_name='Smart Step School',tagline='Success Starts From Us',founder='Parvina Khursandovna' where one;
commit;
