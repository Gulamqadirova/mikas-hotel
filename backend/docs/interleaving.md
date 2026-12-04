# R7 ni ikki marta bron qiladigan interleaving

## Nima ishga tushirdim

`dart run tool/race_http.dart` bir xil xona (R7) va bir xil tunlar (2026-11-12 dan 2026-11-14 gacha) uchun
ikkita `POST /reservations` yuboradi: biri Maya, biri Omar uchun. Ilova `HOTEL_SLOW_STEP=1` bilan ishga tushiriladi.

```
(O'z kompyuteringizda chiqqan natijani shu yerga qo'ying. Kutilgan:)
Maya -> 201 Created {"id":"R101","status":"Confirmed","notificationFailed":false}
Omar -> 201 Created {"id":"R102","status":"Confirmed","notificationFailed":false}

Confirmed reservations for R7 on 12-14 Nov: 2
DOUBLE BOOKED: the room has two confirmed reservations for the same nights.
```

## Interleaving: bayonma-bayon

| # | Mayaning so'rovi | Omarning so'rovi | Bazada nima bor |
|---|---|---|---|
| 1 | `BEGIN` | | R7 uchun Confirmed bron yo'q |
| 2 | `SELECT count(*)` -> 0 | | o'zgarmagan |
| 3 | | `BEGIN` | o'zgarmagan |
| 4 | | `SELECT count(*)` -> 0 | o'zgarmagan: Maya hali hech narsa qo'shmadi |
| 5 | `INSERT R101` | | R101 bor, lekin commit qilinmagan va Omarga ko'rinmaydi |
| 6 | | `INSERT R102` | ikkala qator bor, har biri ikkinchisiga ko'rinmaydi |
| 7 | `COMMIT` | | R101 hammaga ko'rinadi |
| 8 | | `COMMIT` | R101 va R102 bir xil tunlar uchun Confirmed |

Diagramma: `hotel-booking_diagrams.md` (loyihadan tashqaridagi alohida fayl), #13.

Ikkala so'rov ham "to'qnashuv yo'q" deb o'qidi va o'qiganida haqiqatni aytgan edi. 2-qadam bilan 5-qadam
orasidagi oraliq butun xatodir: tekshirish va saqlash ikki alohida bayon, orasiga boshqa tranzaksiya kira oladi.

## Bu qaysi anomaliya

**Write skew.** Har bir tranzaksiya qatorlar to'plamini (xonani kesishuvchi Confirmed bronlar) o'qiydi, uni bo'sh
topadi va keyin **boshqa yangi qator** qo'shadi. Lost update emas, chunki hech biri ikkinchisining qatorini
ustidan yozmadi. Repeatable Read ham to'xtatmaydi: u o'qigan qatoringiz o'zgarmasligini kafolatlaydi,
ikkala so'rov o'qigan qatorlarning birortasi o'zgarmadi. Serializable to'xtatadi (xavfli o'qish-yozish naqshini
topib, bir tranzaksiyani bekor qiladi).

## Buzilgan invariant

> Xonada bir xil tunni qoplaydigan ikkita Confirmed bron hech qachon bo'lmaydi.

## Nega `SELECT ... FOR UPDATE` bronlarda yordam bermaydi

Tekshirish paytida **kesishuvchi bron yo'q**, qulflash uchun qator mavjud emas. `FOR UPDATE` so'rov qaytargan qatorlarni
qulflaydi, bu so'rov esa hech narsa qaytarmaydi. Hali yo'q qatorni qulflab bo'lmaydi. Shuning uchun Step 5 da
qo'riqchi (guard) qatorni qulflaymiz.

## To'rt tuzatish va har birining narxi

| Tuzatish | Double booking to'xtadimi? | Narxi (o'zingiz o'lchab to'ldiring) |
|---|---|---|
| Ilova ichidagi qulf | Bitta nusxada ha, ikkitada yo'q | Hech narsa, lekin ikki jarayon bo'lishi bilan foydasiz. (Dart da bitta isolate ichida `await` bo'lmagan oraliq xuddi shu qulf vazifasini bajaradi.) |
| `SELECT ... FOR UPDATE` guard qatorda | Ha | Omar xonani baribir ololmasligini bilmasdan ___ soniya kutdi (kurs misolida 0.91 s). Har bir xona bronlari navbatga turadi. |
| Optimistik versiya | Ha | Hech kim kutmadi, lekin yutqazgan ishni ikki marta bajardi: `UPDATE ... WHERE version = 0` 0 qatorga tegdi, ROLLBACK va qaytadan. |
| Exclusion constraint | Ha | Faqat bitta jadval ichidagi qoidaga yetadi; buzilish ilovada o'qiladigan 409 ga aylantirilishi kerak; qoidani buzgan eski qatorlarni tozalamasdan yoqib bo'lmaydi. |

Ikki o'rtadagisi bitta savolga pessimistik va optimistik javob: biri yutqazganni **kutdiradi**, ikkinchisi **qayta
bajartiradi**. Qaysi biri yaxshi ekani ikki mehmon bir vaqtda bir xonaga qanchalik tez-tez intilishiga bog'liq.

## Constraint ni yoqish uchun nima kerak bo'ldi

Constraint to'g'ridan-to'g'ri qo'shilmaydi: jadvalda Step 1 yaratgan ikkita Confirmed bron bor edi va PostgreSQL
mavjud qatorlar buzgan cheklovni yaratishni rad etadi:

```
ERROR: could not create exclusion constraint "reservations_no_overlap"
```

Shuning uchun avval bittasini bekor qilish kerak (`UPDATE reservations SET status = 'Cancelled' WHERE id = 'R102';`).
Bu mashq nuqsoni emas, haqiqiy bazaga cheklov qo'shishning odatiy ko'rinishi: qoida himoyasiz turgan butun vaqt buzilgan
bo'lishi mumkin, buzilgan qatorlar esa hali shu yerda. `db/practice/p09-migrate.sql` shu qatorlarni topuvchi so'rovni ham beradi.

## Nimani tanladim

Exclusion constraint, uning oldida oldindan tekshiruv qoldirilgan holda. Constraint — to'rttadan faqat bittasi bo'lib,
uni hech qanday kod yo'li unuta olmaydi: yangi endpoint, fon ishi, migratsiya skripti yoki `psql` ga qo'lda yozilgan
`INSERT`. Oldindan tekshiruv oddiy holatda toza `409 Unavailable` javobi uchun qoladi.

## O'z kompyuteringizda to'ldiring (Proof)
- race tool bitta nusxada: ___ (kutilgan: 2 ta 201, DOUBLE BOOKED)
- ikki nusxada (HOTEL_PORT=5081): ___
- FOR UPDATE kutish vaqti: ___ s
- Versiya tekshiruvi: UPDATE ___ qatorga tegdi (kutilgan 0)
- Constraint dan keyin: ___ (kutilgan: bitta 201, bitta 409)
- To'g'ridan-to'g'ri `INSERT` psql da: ___ (kutilgan: exclusion constraint xatosi)
