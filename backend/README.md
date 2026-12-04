# Hotel booking: backend (Dart)

API, saga, outbox, relay va email xizmati bitta Dart jarayonda; ma'lumotlar Docker dagi PostgreSQL va Redis da.
Umumiy tavsif va practice lar jadvali: `../README.md`. Frontend: `../frontend`.

```
docker compose down -v && docker compose up -d --wait
dart pub get
dart analyze
dart test
./run.sh                          # .env dagi portlar bilan; http://localhost:5080, shartnoma: GET /openapi.yaml
```
Portlar `.env` faylida (docker compose ham, `run.sh` ham shu faylni o'qiydi). Flutter web uchun `HOTEL_CORS=1 ./run.sh`, haqiqiy telefon uchun `HOTEL_HOST=0.0.0.0` bilan ishga tushiring. Barcha muhit o'zgaruvchilari `bin/main.dart` boshida.

Katalog endpointlari (to'liq shartnoma `docs/openapi.yaml`, versiya 1.7.0): `GET /hotels` (hudud/turkum filtri + band/topshirilgan xonalar statistikasi), `GET /hotels/<id>`, `GET /restaurants?region=`, `GET /reservations?email=`. Katalog `db/init.sql` dagi `hotels`, `rooms`, `restaurants` jadvallarida (14 hudud, 23 mehmonxona, 45 xona, 18 restoran; tavsiflar jsonb da 4 tilda). Band/topshirilgan statistikasi `reservations` ustidan `created_at` bilan hisoblanadi (`lib/reservations/src/postgres_booking_activity.dart`).
