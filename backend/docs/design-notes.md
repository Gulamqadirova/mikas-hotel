# P03 design notes

## Why design before code
Low-level design decides qaysi klasslar bor (Guest, Room, Reservation…), har biri qanday ma'lumot saqlaydi va qanday metodlari bor, hamda qaysi klass qaysi birini chaqiradi. Shunda "xona band emasmi?" tekshiruvi bir joyda (`DateRange.overlaps`) yoziladi va sayt ham, qabulxona ham shuni chaqiradi.

## Where the methods live
- `Cancel()` — `Reservation` ichida: bekor qilish bronning o'z holatini o'zgartiradi, holatni faqat bronning o'zi biladi.
- `HasOverlap(room, stay)` — `ReservationStore` ichida: faqat saqlash joyi barcha bronlarni ko'ra oladi.

## Activity traces
**Omar, R7, 13–15 noyabr** (Maya 12–14 bron qilgan): birinchi romb — check-out check-in dan keyinmi? Yes. Ikkinchi romb — Confirmed bron bir tunni baham ko'rdimi? Yes (13-tun). So'rov "Unavailable · save nothing" da tugaydi.

**Nora, R7, 14–16 noyabr:** birinchi romb: Yes. Ikkinchi romb: No (Maya 12–14 da 14-tun yo'q). Saqlanadi Confirmed, email yuboriladi, "Accepted + reservation id" da tugaydi.

**Omar, R8, 15–15 noyabr:** birinchi romb: check-out check-in dan keyin emas → No. So'rov "InvalidDates · save nothing" da tugaydi; ikkinchi rombga yetmaydi.

## Prediction
Nora R7 ni 14–16 noyabrga so'raganda **Accepted R102** kutaman (Maya R101 bilan umumiy tun yo'q).

## The race
Bashorat: Maya va Omar bir vaqtda R7 ni 12–14 ga bron qilsa, R7 da **2 ta Confirmed bron** bo'ladi.
Tushuntirish: ikkala so'rov ham saqlashdan oldin tekshirib, bo'sh deb javob oladi, so'ng har biri o'zining eskirgan javobiga tayanib saqlaydi. Muammo `reserve` ichida `hasOverlap` (tekshirish) va `save` (saqlash) chaqiruvlari orasida paydo bo'ladi; R3 buziladi. Buni P09 da ma'lumotlar bazasi darajasida tuzatamiz.

# P04 design notes

## Refactoring
Refactoring kodning tashkil etilishini o'zgartiradi, lekin u nima qilishini o'zgartirmaydi.
Must stay the same:
- P03 holatini tasvirlaydigan testlar har bir qadamdan keyin o'tadi (6 ta, oxirida 8 ta).
- Demo chiqishi P03 dagi bilan bir xil to'qqiz qator.
- Poyga demosi hali ham "Double booking!" ko'rsatadi (refaktoring xatoni tuzatmaydi, bu P09 da).

## What our code breaks
- `BookingService` aynan `ReservationStore` ni kutadi (D: dependency inversion). P07 da baza uchun `BookingService` ni tahrirlashga to'g'ri kelardi.
- `BookingService` aynan `EmailSender` ni kutadi (D va O). SMS qo'shish uchun `BookingService` ni o'zgartirish kerak bo'lardi; shuningdek, email xatosini testda ko'rsatib bo'lmasdi.
- Barcha klasslar bitta faylda (S): kodni topish qiyin, har bir o'zgarish bitta faylga tegadi.

## Proof
Bu bo'limni o'z kompyuteringizda `dart test`, `dart run bin/main.dart` va `dart run bin/main.dart --race` ni ishga tushirgach to'ldiring:
- tests: ___ ta o'tdi (kutilgan: 8 ta; refaktoring bosqichida 6 ta)
- demo: bir xilmi? (kutilgan: P03 dagi to'qqiz qator)
- race: hali ham double-booking (kutilgan: ha)

> Eslatma: bu kod men tomondan ishga tushirilmagan (sandboxda Dart yo'q), shuning uchun Proof ni o'zingiz haqiqiy natija bilan to'ldiring.

# P05 design notes
Kod o'zgarmadi. Natijalar: `docs/quality-scenarios.md` (S1–S6), `docs/contexts.md` (18 so'z, 4 kontekst, 8 qoida egasi, 3 chegara) va `hotel-booking_diagrams.md` (loyihadan tashqaridagi alohida fayl) dagi #9 "Context map".

# P06 design notes

## Before
- tests: 8 ta o'tadi (P04 holati)
- demo: P03 dagi to'qqiz qator
- race: hali ham "Double booking!"

## Modules
| Module | Public contract (boshqalar ishlatishi mumkin) | Internal code (faqat modul, wiring va testlar) |
|---|---|---|
| Rooms | `Room`, `RoomCatalog` | `InMemoryRoomCatalog` |
| Reservations | `BookingService`, `BookingResult`, `Reservation`, `DateRange`, `Guest`, `ReservationStatus`, `ReservationStore` | `InMemoryReservationStore` |
| Payments | `PaymentStatus`, `PaymentService` | `SimulatedPaymentService` |
| Notifications | `Confirmation`, `NotificationSender` | `EmailNotificationSender`, `SmsNotificationSender` |

Dart da modul: `lib/<modul>/<modul>.dart` — ochiq kontrakt; `lib/<modul>/src/` — qolgani. Ichki sinflar kontrakt faylidan eksport qilinmaydi.

## Architecture rules
1. Reservations boshqa modullarning faqat ochiq kontraktlarini ishlatadi (BookingService email sender'ni hech qachon nomlamaydi).
2. Rooms boshqa hech bir modulga tayanmaydi.
3. Payments va Notifications Reservations ga tayanmaydi; o'qlar faqat Reservations dan tashqariga qarab ketadi.
Tekshiruv: `test/architecture_test.dart` (import satrlarini o'qiydi).

## Broken on purpose
Buni o'zingiz bajaring: `lib/reservations/src/booking.dart` ga
`import 'package:hotel_booking/notifications/src/senders.dart';` qo'shing, `dart test` ni ishga tushiring va 1-qoida yiqilganini ko'ring (xabar `booking.dart` va `notifications/src/senders.dart` ni nomlaydi). So'ng qatorni olib tashlang. Natijani shu yerga bir qator qilib yozing.

## After
Quyidagilarni o'z kompyuteringizda `dart test`, `dart run bin/main.dart`, `dart run bin/main.dart --race` dan keyin to'ldiring:
- tests: ___ (kutilgan: 12 ta — 8 xatti-harakat va 4 arxitektura testi)
- demo: bir xilmi? (kutilgan: ha)
- race: hali ham double-booking (kutilgan: ha)

# P07 design notes

## API decisions
- **Tartib:** bo'sh xonalar xona raqamining *matn* tartibida keladi (R10 R7 dan oldin). `after` ham matn sifatida taqqoslanadi.
- **Kalit:** mijoz xatoni `title` bo'yicha taqqoslaydi; `detail` odamlar uchun jumla va o'zgarishi mumkin.
- **Xona turi:** qat'iy ro'yxat emas — bu `rooms` jadvalidagi katalog ma'lumoti (Standard, Deluxe…); yangi tur API ni o'zgartirmaydi.

## API tests
1. `GET /rooms/availability?checkIn=2026-11-12&checkOut=2026-11-14` → 200 va R7, R8 bilan aniq tana.
2. Maya R7 12–14 ni, so'ng Omar R7 13–15 ni bron qiladi → 201 `{"id":"R101",…}`, so'ng 409 Unavailable.
3. `checkOut` `checkIn` ga teng POST → 400 InvalidDates, `application/problem+json`.
4. Maya bron qiladi, `DELETE /reservations/R101` ikki marta → 204, so'ng 404 NotFound.

## Dart tanlovlari (P07)
- `BookingService` qoidasi o'zgarmadi; PostgreSQL asinxron bo'lgani uchun store metodlari `FutureOr` qaytaradi va servis har bir chaqiruvni `await` qiladi. `RoomCatalog.all()` ham `FutureOr<List<Room>>`.
- API `lib/api/api.dart` da, to'rt modul tashqarisida, faqat modullarning ochiq kontraktlarini ishlatadi.
- Postgres store'lari modullarning ichki kodida (`src/`), faqat wiring ularni nomlaydi; arxitektura testlari o'tadi.
- Har bir so'rov o'z tranzaksiyasida ishlaydi (`pool.runTx`): yangi store, oxirida `saveChanges` va commit.
- Sanalar PostgreSQL ga matn sifatida uzatilib, serverda `to_date` bilan o'giriladi.

## After
O'z kompyuteringizda to'ldiring:
- checks: ___ (kutilgan: 16 ta — 8 xatti-harakat + 4 arxitektura + 4 API)
- seven answers: `docs/api-check.md` dagi yetti so'rov ✓
- restart check: ilovani qayta ishga tushirgach R7 hali band (R101 Cancelled, R102 Confirmed)

# P08 design notes

## Cache rule
Bron qilish va bekor qilish cache'ni hech qachon o'qimaydi: PostgreSQL — haqiqat manbai. Cache faqat qidiruv nusxalarini 30 soniya saqlaydi; har bir muvaffaqiyatli POST/DELETE `availability:version` ni oshiradi.

## Dart tanlovlari (P08)
- `Stats` va `CountingReservationStore` `lib/api/stats.dart` da; Dart bitta isolate'da ishlagani uchun hisoblagichlarga qulf (lock) kerak emas.
- Redis kliyenti — `redis` paketi (`send_object`). Cache `KeyValueStore` interfeysi ortida, testlar uni lug'at bilan almashtiradi (`InMemoryKeyValueStore`), shuning uchun testlarga Redis kerak emas.
- O'lchash vositasi `tool/measure.dart` (Dart da `tool/` papkasi).

## After
O'z kompyuteringizda to'ldiring:
- checks: ___ (kutilgan: 18 ta — 8 xatti-harakat + 4 arxitektura + 6 API)
- two measurements: `docs/cache-experiment.md` dagi ikki qator (2000 → 2 ta so'rov, 0 → 999 hit)
- stale result va fix: 3-javob avval R7 ni (eskirgan), invalidatsiyadan keyin faqat R8 ni ko'rsatadi

# P09 design notes

## Qoida
Xonada bir xil tunni qoplaydigan ikkita Confirmed bron bo'lmaydi. Himoya: `reservations_no_overlap` exclusion constraint (PostgreSQL), oldindan tekshiruv esa faqat tushunarli 409 uchun qoladi.

## Dart tanlovlari (P09)
- `ReservationStore` ga `nextReservationId()` qo'shildi: PostgreSQL da `nextval('reservation_ids')`, ro'yxat store'ida qatorlar soni. `BookingService` endi qatorlarni sanamaydi.
- `OverlapRejected` istisnosi `reservations` modulining ochiq kontraktida (`booking.dart`); `save()` shuni tashlaydi, `reserve()` uni `Unavailable` ga aylantiradi.
- `PostgresReservationStore.save` `SAVEPOINT` ichida ishlaydi: rad etilgan INSERT butun so'rov tranzaksiyasini zaharlamaydi. `ServerException` ning kodi `23P01` va cheklov nomi tekshiriladi, boshqa xatolar qayta tashlanadi.
- Ro'yxat store'ida qulf yo'q: Dart bitta isolate'da ishlaydi va `hasOverlap` bilan `add` orasida `await` yo'q, shuning uchun orasiga hech narsa kira olmaydi (kursning C#/Java/Python/Go uchun `lock` i o'rnida).
- `HOTEL_SLOW_STEP` (soniya) va `HOTEL_PORT` muhit o'zgaruvchilari `bin/main.dart` da; poyga vositasi `tool/race_http.dart`.
- Step 5-6 (guard jadval, versiya) faqat psql tajribasi: `db/practice/p09-step5-6-guard.sql`. Ilova kodiga kirmaydi.

## After
O'z kompyuteringizda to'ldiring:
- checks: ___ (kutilgan: 20 ta; P08 dagi 18 + yangi 2 ta: poyga testi va save() ning o'zi rad etishi)
- `--race`: "Only one guest has R7."
- race tool (bitta nusxa): bitta 201 va bitta 409; ikki nusxada ham xuddi shunday
- psql: `INSERT ... 'R999'` rad etiladi (exclusion constraint)
- `docs/interleaving.md` dagi to'rt qatorli jadval va kutish/qayta urinish o'lchovlari

# P10 design notes

## Konkurrentlik modeli
Tanlangan: **chegaralangan xotiradagi navbat + bitta ishchi, sanalgan rad etishlar bilan.** Bitta bosqichli "yubor va unut" ish uchun chegarasi bor eng oddiy narsa.

Rad etilgan shakllar (sabab ishning xususiyati, kutubxonaniki emas):
- **Actor:** har xona uchun mailbox bronlarni ketma-ket qiladi va bron qoidasini bazadan chiqaradi, ADR-003 buni rad etgan.
- **Reactive pipeline:** ko'p bosqichli oqim uchun, bizda bitta bosqich bor.
- **Fork-join:** ishni bo'laklarga bo'lib hammasini kutadi, email bronning bo'lagi emas va uni hech kim kutmaydi.
- **Structured concurrency:** so'rov egalik qiladigan ish uchun; email so'rovdan uzoqroq yashashi kerak.
- **STM:** birlashtiriladigan umumiy xotira holati yo'q; yagona umumiy narsa navbat va u xavfsiz.

Hali qila olmaydigan narsa: jarayon o'lsa (kill -9) navbatni yo'qotadi va hech narsa yozmaydi. Tuzatish: P17 transactional outbox.

## Dart tanlovlari (P10)
- `NotificationSender.sendConfirmation` endi `FutureOr<void>` qaytaradi va `BookingService.reserve` uni `await` qiladi; usiz sekin sender so'rovni hech qachon kutdirmasdi va xato try/catch dan qochib ketardi.
- Navbat va ishchi bitta isolate'dagi `Future` lar: hisoblagichlarga qulf kerak emas (`offer` ichida `await` yo'q). "Sig'sa ol, kutma" — uzunlikni tekshirib qo'shish.
- `NotificationCounts` Notifications ning ochiq kontraktida, shuning uchun Api ichki kodni import qilmaydi (L03 chegarasi saqlanadi).
- Ctrl+C: `ProcessSignal.sigint` navbatni bo'shatadi (`close(drain: true)`), keyin chiqadi.
- Env: `HOTEL_EMAIL_SECONDS`, `HOTEL_QUEUE_CAPACITY` (10), `HOTEL_WORKERS` (1). Vosita: `tool/burst.dart`.

## After
O'z kompyuteringizda to'ldiring:
- checks: ___ (kutilgan: 23 ta: P09 dagi 20 + yangi 3 ta navbat testi)
- bitta bron `HOTEL_EMAIL_SECONDS=1` bilan: ___ ms (kutilgan: millisekundlar)
- burst: accepted+rejected = ___ (kutilgan 30), queued ___ (<= 10)
- 11 soniyadan keyin accepted = completed: ___
- Ctrl+C: drain xabari: ___

# P11 design notes

## Step 1 testi
`the same key twice makes one booking and returns the same id`: Mayaning R7 (12-14 noyabr) broni `Idempotency-Key: k-7f3a` bilan ikki marta yuboriladi, ikkala javob 201 va bir xil tanali bo'lishi, bitta bron mavjudligi tekshiriladi. P10 ilovasida ikkinchi javob **409** edi (P09 qoidasi R7 ni Mayaning o'ziga band deb ko'radi). Test avval yiqiladi, Step 4 dan keyin o'tadi.

## Duplicate-key xatosi endi nimani anglatadi
SQLSTATE 23505 xato emas, signal: bu so'rov avval ko'rilgan. Bron qilmaymiz, savepointga qaytamiz, kalit ostidagi qatorni o'qiymiz va o'sha bron bilan javob beramiz (hash farq qilsa 422).

## Dart tanlovlari (P11)
- `IdempotencyStore` (claim / complete / release) Reservations ochiq kontraktida; `PostgresIdempotencyStore` bron store'i bilan bir `Session` (bir `pool.runTx`), shuning uchun kalit va bron bir tranzaksiyada yoziladi.
- `UnitOfWork` endi `work(service, keys)` oladi. Commit: ish xatosiz tugasa. Rad etilgan bron o'z kalitini `release` bilan bo'shatadi, 422 va 409 javoblari kalit qoldirmaydi.
- Hash: `md5` (`crypto` paketi) `guestName|guestEmail|room|checkIn|checkOut` bo'yicha. Sarlavhasiz so'rov P10 bilan bir xil ishlaydi.
- Savepoint nomlari: `claim_key` (kalit), `save_reservation` (P09).
- Qayta urinish yordamchisi `lib/api/retry.dart`: 100 ms dan 3200 ms gacha, full jitter, soat bilan o'lchanadigan deadline.
- Kalitlar 24 soat saqlanadi; tozalash so'rovi `db/practice/p11-migrate.sql` da (ish rejalashtirish keyingi dars mavzusi).

## After
O'z kompyuteringizda to'ldiring:
- checks: ___ (kutilgan: 28 ta: P10 dagi 23 + 4 API + 1 retry testi)
- Step 1 testi avval ___ (kutilgan: yiqildi, ikkinchi javob 409), keyin ___
- `curl` bilan bir xil kalit ikki marta: ikkala javob bir xil, bitta bron
- boshqa xona, bir xil kalit: 422

# P12 design notes

## Nega yangilash 404 dedi
Bron primary da commit bo'lgan, yangilash esa replica ga ketdi, u hali o'zgarishni qo'llamagan (replay to'xtatilgan, `pg_wal_replay_pause()`). Bron mavjud edi, lekin o'qigan nusxa unga yetmagan.

## Dart tanlovlari (P12)
- `lib/api/reads.dart`: `ReadFrom`, `ReadAnswer<T>`, `ReadWork` va `ReadYourWrites` (soat va oyna konstruktor orqali, shunda test vaqtni qo'lda suradi).
- `createApp` ga ixtiyoriy `reads` va `ownWrites` parametrlari: berilmasa o'qishlar P11 dagidek bitta bazada ketadi, eski testlar o'zgarmaydi.
- `bin/main.dart` da ikkinchi `Pool` (`HOTEL_REPLICA_PORT`, 5433). Replica ga ulanish yoki oqim xatosi bo'lsa o'qish primary da qayta so'raladi; `ServerException` (so'rovning o'zi xatosi) yashirilmaydi.
- Cookie: `hotel-wrote-at=<ms>; max-age=5; path=/; samesite=lax; httponly`, 201 va 204 dan keyin. O'qib bo'lmaydigan yoki soxta qiymat — cookie yo'q.
- `BookingService.findReservation` mavjud `store.find` ni ishlatadi, yangi SQL yo'q.
- Eslatma: `HOTEL_READ_YOUR_WRITES_SECONDS` oynani o'zgartiradi (standart 5).

## After
O'z kompyuteringizda to'ldiring:
- checks: ___ (kutilgan: 32 ta: P11 dagi 28 + yangi 4 API testi)
- `pg_stat_replication`: `streaming | async` ___; `pg_is_in_recovery()` ___; replica ga INSERT ___
- replay to'xtatilganda: cookie siz GET — ___ (kutilgan: 404, replica), cookie bilan — ___ (200, primary), 6 s dan keyin — ___ (404)
- replica to'xtatilganda: o'qish ___ (primary), bron ___ (201)

# P12b design notes

## Dart tanlovlari (P12b)
- Payments kontrakti: `takeDeposit(reservationId, guestEmail, amount)` `FutureOr<PaymentStatus>` qaytaradi; `PaymentStatus` ga `unavailable` qo'shildi. `InMemoryPaymentService` (testlar, demo) va `PostgresPaymentService` (so'rovning o'z `Connection` i, dangasa ochiladi, 2 s ulanish muddati bilan).
- `BookingService` ga ixtiyoriy `payments:`; berilmasa depozit olinmaydi, shuning uchun `--demo`, `--race` va avvalgi xatti-harakat testlari o'zgarmaydi. Depozit `nextReservationId` dan keyin va `save` dan oldin olinadi, `depositPerNight = 120`.
- `DateRange.nights` UTC kunlaridan hisoblanadi (vaqt zonasi o'zgargan kunlarda adashmaslik uchun).
- `unitOfWork` (bin/main.dart) endi `pool.withConnection` va qo'lda `BEGIN`/`COMMIT`/`ROLLBACK` bilan: `pool.runTx` PREPARE TRANSACTION dan keyin COMMIT yubormoqchi bo'lardi. 2xx bo'lmagan `Response` (402, 409, 503) ikkalasini bekor qiladi; depozit olinmagan 2xx faqat hotelni commit qiladi; depozit olingan bo'lsa koordinatorga beriladi.
- Koordinator va ishtirokchilar interfeys ortida (`Participant`, `DecisionLog`), shuning uchun testlar "yozib boruvchi" soxta bazalar bilan tartibni tekshiradi. COMMIT PREPARED va qaror koordinatorning o'z `Pool` laridan (`hotelCommits`, `paymentsCommits`).
- `HOTEL_CRASH_BETWEEN_PHASES=1`: qaror yozilgach `exit(1)` (Step 5).
- Hotel bazasi tranzaksiyasi PREPARE dan keyin so'rov ulanishida qolmaydi: PREPARE tranzaksiyani mustaqil va'daga aylantiradi.
- `tool/commit_cost.dart` (Step 4) vaqtinchalik `cost_*` jadvallarida ishlaydi.

## After
O'z kompyuteringizda to'ldiring (avval `docker compose down -v`, so'ng `docker compose up -d --wait`):
- `SHOW max_prepared_transactions` uchala bazada: ___ (kutilgan: 10)
- checks: ___ (kutilgan: 36 ta: P12 dagi 32 + 2 deposit testi + 2 koordinator testi)
- Nora R8 (201), Ali R7 (402, Ali da 100.00), payments to'xtatilganda 503 ~2 s ichida: ___
- `SELECT count(*) FROM pg_prepared_xacts` ikkalasida: ___ (kutilgan 0)
- docs/two-databases.md, docs/two-phase-cost.md, docs/adr-007 to'ldirilgan


# P12c design notes

Bitta qator: agar mehmonxona o'z pulini o'zi saqlay olsa, qaysi ishni bitta baza ichiga ko'chirardim: ___

## Dart tanlovlari (P12c)
- Payments kontrakti endi `CardCompany` (`charge`, `refund`, so'rov id lari bilan), `ChargeStatus` va `RefundStatus`. `PaymentService`, `TwoPhaseCommit`, `PostgresPaymentService` va ularning testlari o'chirildi: karta kompaniyasi PREPARE TRANSACTION ni bilmaydi.
- `ReservationStatus.pending` va `holdsTheRoom`: `Reservation.blocks`, `countConfirmed` (nomi saqlandi, ma'nosi: ushlab turuvchi bronlar) va exclusion constraint `status IN ('Pending','Confirmed')` ni sanaydi.
- `BookingService` bo'lindi: `hold`, `canConfirm`, `confirm`, `release`; `reserve` (hold + confirm) faqat `--demo`, `--race` va eski testlar uchun qoldi. `confirm` dagi try/catch olib tashlandi: yozib bo'lmagan outbox qatori qadamni yiqitadi.
- `BookingSaga` Reservations modulida (u CardCompany ning ochiq kontraktini ishlatadi), `Hotel = Future<T> Function<T>(Future<T> Function(HotelWork))`: bitta qadam bitta tranzaksiya. `LostRace` compare-and-set yutqazgan haydovchini to'xtatadi.
- Dart bitta isolate: relay va email xizmati `Timer.periodic` bilan, `_running` bayrog'i ustma-ust tushishni oldini oladi; xato bir marta xabar qilinadi.
- Outbox kodi Notifications da (`OutboxNotificationSender`, `OutboxRelay`, `PostgresOutbox`, `EmailService`, `RedisStreamBroker`), `main.dart` da faqat simlar. `payload` va `version` ustunlari `CAST(CAST(@x AS text) AS jsonb)` bilan yoziladi, `CAST(x AS text)` bilan o'qiladi: drayver jsonb turini o'zi taxmin qilmasin.
- `unitOfWork` 2xx bo'lmagan javobda rollback qiladi, lekin `Response.context['commitAnyway']` bo'lsa (EditClash) commit qiladi: aks holda `clashes` qatori yo'qolardi.
- `GET /stats` dagi to'rt xabar hisoblagichi 0 qaytaradi; `QueuedNotificationSender` kodda va testda qoldi, simga ulanmagan.

## After
O'z kompyuteringizda to'ldiring (avval `docker compose down -v`, so'ng `docker compose up -d --wait`):
- checks: ___ (kutilgan: taxminan 45 ta; Python versiyasida 48 yoki 45 + "Contracts: 3 kept")
- `docker compose ps`: broker (6380) ___ healthy
- `SELECT count(*) FROM outbox WHERE NOT sent` ___ (0); `SELECT count(*) FROM emails` ___
- in-tray so'rovi: faqat ataylab qoldirilgan stuck run lar ___
- balans: har mehmon 500 (Ali 100) minus olishlar plyus qaytarimlar ___
- docs/outbox-trace.md, docs/saga-trace.md, docs/clash-report.md, ADR-008 to'ldirilgan


# P13 design notes

Notification xizmati alohida chiqarilishidan oldin ikki jamoa birinchi navbatda nimaga kelishishi kerak: ___ (taklif: brokerdagi xabarning maydonlari va ularning nomi, ya'ni `note_id`, `event`, `reservation_id` va `payload` ichidagi beshta maydon).

## Eslatmalar (P13)
- P13 da kod, docker-compose.yml va db/ o'zgarmaydi: faqat docs/. Testlar P12c dagidek qoladi.
- draw.io sahifasi "Service boundaries" o'rniga Mermaid diagramma #31 va #32: `hotel-booking_diagrams.md` (loyihadan tashqaridagi alohida fayl).
- Dart da email xizmati va relay `Timer.periodic` bilan API bilan bitta jarayonda: shuning uchun "bitta jarayon" iborasi to'g'ridan-to'g'ri `bin/main.dart` ga to'g'ri keladi.
- P14 da: xabar yozma shartnoma + test, `emails` alohida bazaga, `bin/notifications.dart` alohida dastur sifatida; orqaga yo'l (eski email tsikli) saqlanadi.
