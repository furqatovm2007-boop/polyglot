-- Faqat Supabase uchun: har kecha 03:20 da (Toshkent) zaxira nusxa oladi. Muddati o'tganini backup_make o'zi o'chiradi.
create extension if not exists pg_cron;
select cron.schedule('polyglot-backup','20 22 * * *',$$select polyglot.backup_make('auto')$$);
