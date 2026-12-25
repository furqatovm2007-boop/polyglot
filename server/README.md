# Smart Step School: o'z serveringizga o'rnatish (masalan, Toshkentda)
Kerak: Linux server, PostgreSQL 14+, Node.js 18+, HTTPS uchun domen.

    createdb polyglot
    psql -d polyglot -f server/schema.sql
    # admin (parolni o'zingiz qo'ying)
    psql -d polyglot -c "insert into polyglot.accounts values('admin',polyglot.hash('PAROL'),'admin','admin')"
    psql -d polyglot -c "alter role anon login password 'BAZA_PAROLI'"
    python3 build.py                      # polyglot.html
    cd server && npm install
    DATABASE_URL=postgres://anon:BAZA_PAROLI@127.0.0.1/polyglot node server.js

- `demo.sql` ixtiyoriy: o'ylab topilgan namuna ma'lumotlar.
- Oldiga nginx yoki Caddy qo'yib HTTPS yoqing. HTTPS'siz ishlatmang.
- Har kungi nusxa (cron): `pg_dump -Fc polyglot > /backup/polyglot-$(date +%F).dump` va `psql -d polyglot -c "select polyglot.backup_make('auto')"` (dasturdagi Sozlamalar > Zaxira nusxa uchun; Supabase'da `supabase/backup_cron.sql`).
- Haftalik nusxa faylini bot bosh adminning Telegramiga yuboradi (`tg_owner`, Sozlamalar > Zaxira nusxa > Ulash).
- Dasturdan yuklab olingan nusxa faylini yangi bazada ham tiklasa bo'ladi: bosh admin bo'lib kiring, Sozlamalar > Zaxira nusxa > Fayldan tiklash. Kitob va vazifa fayllari (PDF, audio) nusxaga kirmaydi.
- Yangi jadval qo'shsangiz, uni `polyglot.backup_tables()` ga ham yozing.
- Bulutdan ko'chirish: `pg_dump --schema=polyglot`, so'ng `psql` bilan tiklash; `public.polyglot_*` funksiyalari schema.sql oxirida.

## Kitoblar va uy vazifasi fayllari
- Jadvallar: `levels`, `level_materials`, `homework_assignments`, `homework_submissions`, `files`; `groups.level_id` levelga ulangan. Narxlar: `settings.prices` (hammaga bir xil yoki level bo'yicha) va `levels.price`; `groups.price` shundan to'ldiriladi. Oy o'rtasida boshlagan o'quvchiga birinchi oy qolgan kunlar bo'yicha yoziladi, yangi o'quvchining 1-kuni bepul (`polyglot.paid_from`, `polyglot.part`). Ustozlar oyligi: `teacher_pay` (shart, oy bo'yicha), `salaries` (berilgan), `pay_parts` (har to'lovning guruh va ustozlar orasidagi bo'laklari); faqat bosh admin ko'radi. Bir o'quvchi bir nechta guruhda: `students.group_id` asosiy guruh, qo'shimchalari `enroll`, hammasi birga `member` ko'rinishida; `charges.slot` bo'sh bo'lsa asosiy guruh hisobi. Fanlar: `settings.courses`. Xarajatlar: `expenses`; sof foyda = tushum - ustozlar oyligi - xarajat (`polyglot.finance`), faqat bosh admin ko'radi. Dars beradigan boshqaruvchi: `teachers.admin_ref`; ustoz o'z oyligini `mySalary` orqali ko'radi, guruhlar kesimi `pay_parts.group_id`. Dars jurnali: `lessons` (guruh, sana, mavzu, kitob beti, fayl).
- Ruxsat: hamma jadvalda RLS yoqilgan va siyosat yo'q, ya'ni to'g'ridan-to'g'ri kirish yopiq. Dastur Supabase Auth emas, o'z login-tokeni bilan ishlaydi, shuning uchun qatorlar `sees_level`, `sees_hw`, `sees_file`, `runs_group` funksiyalarida tekshiriladi.
- O'z serveringizda fayllar `FILES_DIR` papkasida turadi (standart: `server/files`), uni ham zaxiralang. Egasiz fayllar o'chishi uchun: `grant execute on function public.polyglot_files_gc(text[]) to anon` (`anon` ga faqat server.js ulansin).
- nginx'da `client_max_body_size 50m;` qo'ying.
- Supabase'da fayllar yopiq `level-books` va `homework-files` bucketlarida, havolani `supabase/functions/polyglot-files` beradi (`verify_jwt` o'chiq, chunki tokenni baza tekshiradi).

## Telegram xabarlari
- `att` va `grades` triggerlari `tg_queue` ga yozadi, `supabase/functions/polyglot-telegram` yuboradi. Har daqiqada `supabase/telegram_cron.sql` dagi vazifa tekshiradi.
- Ustozlar `tt_links`, `tt_chats`, `tt_queue` orqali: ustoz “Oyligim” sahifasidan o'zi ulanadi, unga bugungi darslar, topshirilgan vazifalar, ertangi imtihon va oylik xabari boradi. Raqamlash `tg_queue` bilan umumiy.
- Token faqat Edge Function'ning `TELEGRAM_BOT_TOKEN` maxfiy sozlamasida turadi. Token almashsa: sozlamani yangilang va dasturda Sozlamalar > Telegram xabarlari > "Qayta ulash" ni bosing.
- Bu qism hozircha faqat Supabase'da ishlaydi, `server.js` da yo'q.
