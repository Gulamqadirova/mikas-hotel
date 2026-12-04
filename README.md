# Hotel booking: ASDA kursi loyihasi (backend: Dart, frontend: Flutter)

ASDA (Advanced Software Design & Architecture) kursining P03 dan P13 gacha bo'lgan barcha practice lari bitta loyihada.
Loyiha ikki alohida qismdan iborat:
- `backend/`: Dart (shelf, PostgreSQL, Redis), Docker xizmatlari, testlar, hujjatlar (`backend/docs/`).
- `frontend/`: Flutter ilova (qizil-qora gradient), backend ga faqat HTTP orqali ulanadi (`frontend/README.md`).
Barcha UML va arxitektura diagrammalari (Mermaid) alohida faylda: `hotel-booking_diagrams.md` (zipdan tashqarida).

## Talablar
Dart SDK 3.4+, Flutter 3.27+, Docker Desktop.

## Ishga tushirish
```
cd backend
# Portlar backend/.env da (5540, 5541, 5542, 6390, 6391): docker compose ham, ./run.sh ham ularni o'qiydi.
docker compose down -v            # bo'sh bazalar (R101, xabar 9001 dan boshlanadi)
docker compose up -d --wait       # portlar .env da: db 5540, replica 5541, karta kompaniyasi 5542, cache 6390, broker 6391
dart pub get
dart test                         # 64 ta test: xatti-harakat, arxitektura, API (hotels/restaurants/activity), saga, outbox, versiya, retry
./run.sh                          # API: http://localhost:5080  (shartnoma: GET /openapi.yaml); web uchun: HOTEL_CORS=1 ./run.sh
dart run bin/main.dart --demo     # P06 demosi, xotirada
dart run bin/main.dart --race     # P09: "Only one guest has R7."

cd ../frontend                    # Flutter UI (alohida terminalda, backend ishlab turganda)
flutter create . --platforms=web,macos,android,ios   # bir marta: platforma papkalari
flutter pub get && flutter test && flutter run -d chrome
```
Qo'shimcha vositalar: `dart run tool/burst.dart` (P10), `dart run tool/commit_cost.dart` (P12b), `dart run tool/measure.dart` (P08: 1000 qidiruv, o'rtacha va p95),
`HOTEL_SLOW_STEP=1 dart run bin/main.dart` + `dart run tool/race_http.dart` (P09: HTTP orqali poyga),
`sh docs/requests/idempotent-maya.sh` (hammasi `backend/` ichida) (P11: bir kalit bilan ikki POST). Muhit o'zgaruvchilari `bin/main.dart` boshida.

## Tuzilma
```
backend/
  bin/main.dart             wiring: modullarning ichki (src/) kodini nomlaydigan yagona fayl
  lib/rooms/                Room, RoomCatalog (xotira va PostgreSQL)
  lib/reservations/         bron qoidasi: BookingService, BookingSaga, store lar, idempotency, front desk, versiya vektori
  lib/payments/             CardCompany kontrakti (charge/refund, so'rov id), xotira va PostgreSQL varianti
  lib/notifications/        Confirmation, sender lar, outbox, relay, Redis Streams broker, email xizmati
  lib/api/                  HTTP API (shelf), cache-aside, read-your-writes, statistika, retry (backoff + jitter)
  test/                     backend testlari (arxitektura testlari modul chegaralarini tekshiradi)
  tool/                     o'lchov va poyga vositalari
  db/                       init.sql (hotel bazasi), payments.sql (karta kompaniyasi), pg_hba.conf (replica)
  db/practice/              P09, P11, P12, P12b ning psql tajribalari (README.md ichida jadval)
  docs/                     talablar, ADR-001...009, trace lar, scorecard, openapi.yaml, so'rov namunalari
  docker-compose.yml        db, replica, karta kompaniyasi, cache, broker
frontend/
  lib/core/                 api (HTTP klient, Idempotency-Key, qayta urinish), models, settings (til + mavzu),
                            currency (so'm/$/₽/₩), payment_card (Luhn, Visa/Mastercard/Humo/Uzcard), search_query, theme (yorug'/tungi)
  lib/l10n/                 strings (4 tilda: uz/en/ru/ko), l10n (tarjima, sana, valyuta, lug'atlar)
  lib/widgets/              search_panel, cards, osm_map (OpenStreetMap, paketdan erkin), page (til/mavzu almashtirgich), common
  lib/screens/              bosh sahifa, natijalar, mehmonxona, xona, rasmiylashtirish, tasdiq,
                            mening bronlarim, bronni boshqarish, xarita, restoranlar
  test/                     core_test.dart (valyuta, karta, narx, modellar, i18n)
```

## Practice lar va ular loyihada qayerda (yo'llar `backend/` ga nisbatan, Flutter dan tashqari)
| Practice | Nima qilindi | Asosiy joy |
|---|---|---|
| P03 Hotel UML | Talablar, use case, class, sequence, activity diagrammalari | `docs/requirements.md`, diagrammalar #1-6 |
| P04 Refactor (SOLID) | Interfeyslar (store, sender), SMS sender, R6 | `lib/reservations`, `lib/notifications`, #7-8 |
| P05 Contexts | Kontekstlar, lug'at, sifat senariylari S1-S6 | `docs/contexts.md`, `docs/quality-scenarios.md`, #9 |
| P06 Modules | Modulli monolit, ochiq kontraktlar, arxitektura testlari, ADR-001 | `lib/*/*.dart`, `test/architecture_test.dart`, #10 |
| P07 HTTP API + PostgreSQL | shelf API, OpenAPI shartnoma, unit of work | `lib/api/api.dart`, `docs/openapi.yaml`, `docs/api-check.md` |
| P08 Cache | Redis cache-aside, versiya bilan eskirtirish, ADR-002 | `lib/api/availability_cache.dart`, `docs/cache-experiment.md` |
| P09 Two guests, one room | Exclusion constraint, ketma-ketlik, SAVEPOINT, ADR-003 | `db/init.sql`, `db/practice/p09-*.sql`, `tool/race_http.dart`, `docs/interleaving.md`, #11-13 |
| P10 Bounded queue | Chegaralangan navbat va ishchilar, ADR-004 (P12c dan ilovaga ulanmaydi) | `lib/notifications/src/queued.dart`, `test/notification_queue_test.dart`, `tool/burst.dart`, `docs/queue-trace.md`, `docs/capacity.md`, #14-16 |
| P11 Safe retry | Idempotency-Key, backoff + jitter, ADR-005 | `lib/reservations/src/*idempotency*`, `lib/api/retry.dart`, `db/practice/p11-migrate.sql`, `docs/requests/idempotent-maya.sh`, #17-19 |
| P12 Read replica | Oqim replikatsiya, read-your-writes cookie, ADR-006 | `lib/api/reads.dart`, `db/practice/p12-*.sql`, `docs/replica-lag.md`, #20-22 |
| P12b Two-phase commit | Ikki baza, 2PC koordinatori, ADR-007 (P12c dan ilovaga ulanmaydi, ADR-008) | `lib/api/commit.dart`, `lib/api/postgres_commit.dart`, `test/commit_test.dart`, `tool/commit_cost.dart`, `db/practice/p12b-step2.sql`, `docs/two-databases.md`, `docs/two-phase-cost.md`, #23-25 |
| P12c Outbox, saga, versiya vektori | Outbox + broker + email xizmati, saga + kompensatsiya + tiklanish, version vector, ADR-008 | `backend/lib/reservations/src/saga.dart`, `lib/notifications`, `docs/*-trace.md`, `docs/clash-report.md`, #26-30 |
| P13 Service boundaries | Inventory, uch yo'l, egalar, call vs event, scorecard, S7, ADR-009 | `docs/service-boundaries.md`, `docs/scorecard.md`, `docs/adr-009-notifications-service.md`, #31-32 |
| Sotuv katalogi va Flutter UI | Mikas Hotel: butun O'zbekiston (14 hudud, 23 mehmonxona, 45 xona, 18 restoran), rasmlar; 4 til (uz/en/ru/ko) va valyuta (so'm/$/₽/₩), yorug'/tungi/tizim mavzusi, OpenStreetMap xaritasi, restoranlar, turkumlar (shahar, meros, chang'i, plyaj, tabiat), mehmonxona ichida band/topshirilgan xonalar, telefon, "Mening bronlarim" | `backend/lib/rooms/src/catalog.dart`, `GET /hotels`, `GET /restaurants`, `frontend/`, #33, #37 |
| Yakuniy arxitektura | Komponentlar, modullar, sinflar, jadvallar | diagrammalar #34-37 |

## Sizning kompyuteringizda qoladigan ishlar
- Kod sandboxda kompilyatsiya qilinmagan (Dart, Flutter, Docker u yerda yo'q): `dart test`, `flutter analyze`, `flutter test` ni ishga tushiring.
- `docs/` dagi `___` joylar o'lchov natijalari: ilovani ishga tushirib, o'zingizning raqamlaringiz bilan to'ldiring.
