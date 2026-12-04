# ADR-003: Bron qoidasini bazada himoyalash

- Holat: qabul qilingan
- Sana: 2026-12-02
- Almashtiradi: hech narsani. ADR-001 (modulli monolit) va ADR-002 (cache) ni kengaytiradi.

## Kontekst

Bron qoidasi: xonada bir xil tunni qoplaydigan ikkita Confirmed bron bo'lmaydi. Hozirgacha bu qoida faqat
`BookingService.reserve` ichida yashadi: u kesishuvni tekshiradi, keyin saqlaydi. So'rovlar birma-bir kelsa, qoida
ishlaydi. Ikki so'rov bir vaqtda kelsa, ikkalasi ham "to'qnashuv yo'q" deb o'qiydi, ikkalasi ham qo'shadi va
xona ikki marta bron qilinadi. `tool/race_http.dart` buni har safar takrorlaydi, `docs/interleaving.md` esa
bayonma-bayon izni beradi.

Anomaliya write skew: Repeatable Read to'xtatmaydi, bronlarda `SELECT ... FOR UPDATE` ham to'xtatmaydi,
chunki tekshirish paytida qulflanadigan kesishuvchi qator yo'q.

## Qaror

Qoidani PostgreSQL ning o'zida exclusion constraint bilan ta'minlaymiz:

```sql
CREATE EXTENSION IF NOT EXISTS btree_gist;

ALTER TABLE reservations
  ADD CONSTRAINT reservations_no_overlap
  EXCLUDE USING gist (
    room WITH =,
    daterange(check_in, check_out, '[)') WITH &&
  ) WHERE (status = 'Confirmed');
```

`BookingService.reserve` dagi oldindan tekshiruv qoladi. U oddiy holatda o'qiladigan `409 Unavailable` beradi,
qoidani esa constraint haqiqatga aylantiradi. Constraint ishga tushganda `PostgresReservationStore` SQLSTATE `23P01`
va `reservations_no_overlap` nomini taniydi, `OverlapRejected` tashlaydi, servis esa `Unavailable` qaytaradi:
mehmon hech qachon baza xatosini ko'rmaydi. Reservation id lari endi `reservation_ids` ketma-ketligidan olinadi.

## Ko'rib chiqilgan muqobillar

**Ilova ichidagi qulf.** Tekshirish-saqlashni mutex atrofiga o'rash. Bitta nusxada to'g'ri, ikkitada foydasiz: ikkinchi
jarayonning o'z mutex'i bor va ular bir-birini kutmaydi. Step 4 da ikkinchi nusxani ishga tushirib, double booking
qaytganini ko'rdik. Rad etildi: `docs/capacity.md` allaqachon nusxa qo'shish mumkinligini nazarda tutadi.

**Guard qatorda `SELECT ... FOR UPDATE`.** Har bir xonaga `room_booking_guard` jadvalida bitta qator, har bron
boshida qulflanadi. To'g'ri, va qoida constraint uchun juda murakkab bo'lsa shu yo'l kerak. Bu yerda rad etildi: xona
bronlarini ketma-ket qiladi, qulfni commit gacha ushlaydi (o'lchov: yutqazgan ___ soniya kutdi) va har bir xona uchun
(keyin qo'shiladiganlar uchun ham) guard qatori doim mavjud bo'lishi kerak.

**Optimistik versiya tekshiruvi.** O'sha guard qator `version` ustuni bilan; `UPDATE ... WHERE version = eskisi`,
mos kelmasa kimdir oldinroq bron qilgan, qayta urinamiz. To'g'ri va to'qnashuvlar kam bo'lsa qulfdan yaxshi (o'lchov:
hech kim kutmadi, yutqazgan ishni ikki marta bajardi). Bu yerda rad etildi: har bir yozish yo'liga ko'proq kod va baribir
qoida faqat uni eslab qolgan kod uchun ishlaydi.

**Serializable izolyatsiya.** To'g'ri va sxemani o'zgartirmaydi. Hozircha rad etildi: ilovadagi har bir tranzaksiya
serialization xatosini ushlab qayta urinishi kerak, bu bitta qoida uchun juda katta o'zgarish. Ikkinchi write-skew
qoidasi topilsa, qayta ko'rib chiqishga arziydi.

## Oqibatlar

- Qoida endi reservation yozgan har qanday kod yo'li uchun to'g'ri: `psql` seansi, kelajakdagi endpoint va fon ishi ham.
- Bron endi constraint buzilishi bilan tugashi mumkin; ilova uni ushlab `409` ga aylantiradi. Bu testlar bilan qoplangan
  (`OverlapRejected`).
- Constraint faqat `reservations` jadvali ichidagi qoidani qoplaydi. Ikki jadvalga yoyilgan qoida rad etilgan
  muqobillardan birini talab qiladi.
- Reservation yozish endi GiST indeksni ham yangilaydi, yozish biroz qimmatroq. `docs/capacity.md` dagi yuklamada
  (soniyasiga 3.33 qidiruv, bir necha soniyada bitta bron) bu sezilmaydi.
- `db/init.sql` ham, ishlayotgan baza ham o'zgartirilishi kerak (`db/practice/p09-migrate.sql`), chunki init.sql faqat baza
  yaratilganda ishlaydi.
- Constraint xonada kesishuvchi ikkita Confirmed bron bor ekan, qo'shilmaydi. Yoqish buzilgan qatorlarni topib
  tuzatishni talab qiladi: R102 ni `ALTER TABLE` dan oldin bekor qilishimiz kerak bo'ldi.

## Qachon qayta ko'rish kerak

- Bitta jadvalga sig'maydigan ikkinchi qoidani himoyalash kerak bo'lganda.
- Bronlar shunchalik tez-tez bo'lsaki, GiST indeks yozuvlari o'lchovda ko'rinsa.
- Ilova bronlarni bir nechta xizmatdan yoza boshlaganda: shunda constraint optimallashtirish emas, qoidani ushlab
  turuvchi yagona narsa bo'ladi.
