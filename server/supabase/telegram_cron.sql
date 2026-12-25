-- Faqat Supabase uchun: har daqiqada navbatni tekshiradi, yuboradigan xabar bo'lsagina funksiyani chaqiradi.
-- Boshqa loyihada URL'dagi loyiha kodini almashtiring.
create extension if not exists pg_cron;
create extension if not exists pg_net;
select cron.schedule('polyglot-telegram','* * * * *',$$select net.http_post(url:='https://xdmfcibzkynpwtdfrdvu.supabase.co/functions/v1/polyglot-telegram',body:='{"op":"flush"}'::jsonb,timeout_milliseconds:=50000) where polyglot.tg_tick()$$);
select cron.schedule('polyglot-cron-log','17 22 * * *',$$delete from cron.job_run_details where end_time<now()-interval '3 days'$$);
