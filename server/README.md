# Polyglot: o'z serveringizga o'rnatish (masalan, Toshkentda)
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
- Har kungi nusxa (cron): `pg_dump -Fc polyglot > /backup/polyglot-$(date +%F).dump`
- Bulutdan ko'chirish: `pg_dump --schema=polyglot`, so'ng `psql` bilan tiklash; `public.polyglot_*` funksiyalari schema.sql oxirida.
