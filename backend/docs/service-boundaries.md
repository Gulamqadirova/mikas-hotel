# Service boundaries

P13 da kod o'zgarmaydi: ilova, ma'lumotlar bazalari va broker o'qiladi, hujjat yoziladi. Quyidagi jadvallar P12c (Dart) loyihasidan
olingan; "Sizda: ___" joylarni o'z kompyuteringizdagi natija bilan tekshiring (kutilgan natija yonida yozilgan).

## What runs today

Bitta bron (`docs/requests/maya-r7.json`, bo'sh bazalarda R101, xabar 9001) shu do'konlarga yozadi:

| Do'kon | Qayerda ishlaydi | Jadval yoki kalitlar | Kim yozadi |
|---|---|---|---|
| Hotel ilovasi | bitta jarayon, port 5080 (`dart run bin/main.dart`) | o'ziniki yo'q | - |
| db: hotel bazasi | Docker, port 5432 | reservations, saga_runs, idempotency_keys | API va saga |
| | | outbox | saga xabarni yozadi; relay "yuborildi" deb belgilaydi |
| | | emails | email xizmati |
| | | clashes | API, maxsus so'rovning ikki tahriri to'qnashganda |
| | | rooms | db/init.sql; `in_service` ni qabulxona qo'lda o'zgartiradi |
| replica | Docker, port 5433 | db ning nusxasi | PostgreSQL o'zi |
| payments: karta kompaniyasi | Docker, port 5434 | accounts, charges | karta kompaniyasi, saga so'raganda |
| cache | Docker, port 6379 | qidiruv javoblari nusxalari va ularni eskirtiradigan `availability:version` | API: miss da javob, har bron va bekor qilishda versiya |
| broker | Docker, port 6380 | `notes` stream | relay (XADD); email xizmati o'qiydi va XACK qiladi |

Hotel bazasiga to'rt qism yozadi: API, saga, relay va email xizmati. Dart da ular bitta jarayon ichida: API (shelf), saga,
`Timer.periodic` bilan relay va `Timer.periodic` bilan email xizmati. `docker compose ps` beshta xizmat ko'rsatadi
(broker, cache, db, payments, replica) va ilovaning qismlari uchun alohida konteyner yo'q.

Tekshiruvlar (Sizda: ___): `\dt` hotel bazasida 7 jadval (clashes, emails, idempotency_keys, outbox, reservations, rooms, saga_runs),
payments da 2 ta (accounts, charges); `XRANGE notes - +` da bitta yozuv: `note_id 9001`, `event BookingConfirmed`,
`reservation_id R101`, `payload` (reservationId, guestEmail, roomNumber, checkIn, checkOut).

## One change, three ways

### Birinchi o'zgarish: marketing tasdiq xatini qayta yozadi

| Nima bo'ladi | Monolit | Modulli monolit (bugun) | Mikroservislar |
|---|---|---|---|
| Qaysi kod o'zgaradi | Email kodi va unga tegadigan boshqa hamma narsa: hech narsa boshqa kodning chaqirishini to'smaydi | Faqat Notifications moduli; arxitektura testlari uning ichini boshqa hech kim ishlatmasligini isbotlaydi | Faqat notification xizmati |
| Nima chiqariladi (release) | Butun ilova | Butun ilova | Faqat notification xizmati |
| Nima qayta ishga tushadi | API, saga, relay, email tsikli | Xuddi shu: ular bitta jarayon | Notification xizmati; bronlar ishlashda davom etadi |
| Kunga kim rozi bo'lishi kerak | Hamma | Bron jamoasi va marketing | Faqat marketing |
| Xato nimani to'xtatishi mumkin | Hamma narsani | Jarayonni yiqitadigan hamma narsa | Xatlarni, ular esa kuta oladi (Step 4) |

### Ikkinchi o'zgarish: bron jamoasi kesishuvchi turish qoidasini o'zgartiradi

| Nima bo'ladi | Monolit | Modulli monolit (bugun) | Mikroservislar |
|---|---|---|---|
| Qaysi kod o'zgaradi | `DateRange.overlaps`, `reservations_no_overlap` va ularga tegadigan hamma joy | Reservations moduli (`DateRange`, `BookingService.hold`) va `db/init.sql` | Bron xizmati; email xizmatiga tegmaydi |
| Nima chiqariladi | Butun ilova | Butun ilova | Faqat bron xizmati |
| Nima qayta ishga tushadi | API, saga, relay, email tsikli | Xuddi shu | Bron xizmati (API, saga, relay) |
| Kunga kim rozi bo'lishi kerak | Hamma | Bron jamoasi va marketing: marketingning ishi qoida o'zgarishiga bog'liq emas, lekin bir dasturda | Faqat bron jamoasi |
| Xato nimani to'xtatishi mumkin | Hamma narsani | Jarayonni yiqitadigan hamma narsa, xat tsikli ham | Bronlarni; xatlar kutadi |

Mikroservislar birinchi o'zgarish uchun yordam beradi, chunki u haftada bir bo'ladi, bitta jamoaniki (marketing) va bron jamoasi
nima o'zgarganini bilishi shart emas. Ikkinchi o'zgarish oyda bir va bron jamoasining o'zida: u baribir bron xizmatini chiqaradi
va ikkinchi dastur unga hech narsa bermaydi, faqat qo'shimcha xarajat.

## Who owns what

| Imkoniyat | Modul | Egasi | O'ziga tegishli ma'lumot | Boshqalardan nima kerak | Qanday olinadi |
|---|---|---|---|---|---|
| Har xonani bir marta sotish | Rooms, Reservations | bron jamoasi | rooms, reservations, saga_runs, idempotency_keys, clashes | depozit | karta kompaniyasiga chaqiruv (call) |
| Depozitni olish va qaytarish | Payments | bron jamoasi | yo'q: pul karta kompaniyasiniki; saga_runs olish id sini saqlaydi | mehmonning puli | chaqiruv (call) |
| Mehmonga aytish | Notifications | marketing jamoasi | emails | mehmon emaili, xona, sanalar | hodisa (event): brokerdagi xabar |
| "Xat qarz" ekanini eslab turish | outbox va uning relay si | bron jamoasi | outbox | - | bronning o'z tranzaksiyasida yoziladi |

Chiziqning noto'g'ri tomonida: `emails` jadvali. U email xizmatining jadvali, lekin bron jamoasining bazasida turibdi.
Outbox esa bron jamoasiniki, garchi uning kodi Notifications modulida bo'lsa ham: u bron bilan birga commit bo'lishi shart,
aks holda P12c Step 1 dagi yo'qolgan xat qaytadi. Chizma: `hotel-booking_diagrams.md` (loyihadan tashqaridagi alohida fayl), #31 (draw.io sahifasi o'rniga Mermaid).

## What fails with what

Quyidagilarni o'zingiz keltiring va "Sizda: ___" ni to'ldiring (ilova Terminal 1 da ishlab turadi, har gal `docker compose` Terminal 2 da).

- Broker to'xtadi (hodisa): Nora R102 ni bron qildi, javob darhol 201. 9002-xabar outbox da `sent = f` bo'lib turdi va broker qaytgach
  bir necha soniyada yuborildi, `emails` da paydo bo'ldi. Xatning nosozligi o'z tomonida qoldi. Sizda: ___
- Karta kompaniyasi to'xtadi (chaqiruv): ikkinchi bron R103, bir necha soniya urinishdan keyin (ulanish muddati 2 s) 503 DepositUnconfirmed
  bilan javob oldi va darhol Cancelled bo'ldi. `saga_runs`: compensating. Ilova qayta ishga tushganda "Recovery: R103 was compensating, now
  compensated." va `c-R103` void bo'ldi, Nora hech narsa to'lamadi. Bron kutadigan narsa bilan birga yiqiladi, shuning uchun karta kompaniyasi
  bronning nosozlik doirasida. Sarflangan vaqt (`%{time_total}`): ___ soniya.
