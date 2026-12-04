# ADR-005: Bronni xavfsiz qayta yuborish mumkin

## Holat
Qabul qilingan (P11)

## Kontekst
Javob olmagan mijoz bronining bajarilgan-bajarilmaganini bilolmaydi. L06 uch holatni ajratib bo'lmasligini ko'rsatdi:
so'rov yo'qoldi, server COMMIT dan oldin qulab tushdi yoki bron commit bo'ldi va javob yo'qoldi. Faqat uchinchisi bron
qoldiradi, mijozda esa qaysi biri bo'lganini aytadigan hech narsa yo'q. Ko'r-ko'rona qayta urinish ikki holatda to'g'ri,
bir holatda noto'g'ri: uchinchisida P09 ning exclusion constraint i qayta urinishni 409 bilan rad etadi, chunki xona
allaqachon band, o'sha mehmon tomonidan. Unga xona band deyiladi, mehmonxona esa uni unga ushlab turibdi.

## Qaror
Mijoz `POST /reservations` ga `Idempotency-Key` sarlavhasini yuborishi mumkin. Kalit mehmonning bron qilish niyatini
belgilaydi, mijoz uni "Book" bosilganda bir marta yaratadi va shu bronning har bir urinishida o'zgarishsiz yuboradi.

Server kalitni egallaydi va bronni BITTA tranzaksiyada qiladi. Kalit `idempotency_keys` ning primary key i, shuning uchun
takror shu yerda to'qnashadi (SQLSTATE 23505, faqat shu ushlanadi).

To'qnashuvda server so'rovning saqlangan hashini solishtiradi:
- hash mos keladi: allaqachon yaratilgan bron bilan 201 javob beradi
- hash farq qiladi: 422 `IdempotencyKeyReused`, kalit boshqa so'rov uchun qayta ishlatilgan

Bir xil kalit bilan bir vaqtdagi ikki so'rov ikkalasi bron qila olmaydi: ikkinchi INSERT birinchi tranzaksiyani kutadi,
keyin kalit bandligini topadi va oddiy qayta urinishdek javob beradi. Rad etilgan bron (409) o'z kalitini bo'shatadi.

Qayta urinish javobi kalit ostida saqlangan reservation id va muvaffaqiyatli bron holati bilan beriladi. Birinchi javobni
baytma-bayt saqlashdan takrorlamaydi: agar bron orada bekor qilingan bo'lsa, takror baribir Confirmed deydi, joriy holatni
mijoz GET yoki DELETE orqali bilib oladi.

Mijozlar 100 ms dan boshlab ikki barobar oshib 3200 ms shiftgacha, to'liq jitter bilan qayta uriniladi va chaqiruvchining
deadline ida to'xtaydi (`lib/api/retry.dart`).

## Oqibatlar
Javob yo'qolgandan keyingi qayta urinishga birinchi urinish qilgan bron bilan javob beriladi: mehmonga o'z xonasi band
deyilmaydi va mijoz nima bo'lganini aniqlashi shart emas.

Narxi: bitta jadval, har bron urinishiga bitta qator va tozalash ishi (`db/practice/p11-migrate.sql`). Kalitlar 24 soatdan keyin
o'chiriladi, bu mijoz qayta urinadigan vaqtdan ancha uzoq tanlangan. Juda erta o'chirilgan kalit qayta urinishni yangi
bronga aylantiradi.

Kafolat faqat bitta baza ichida ishlaydi. Agar keyingi qadam to'lov provayderini chaqirsa, ikkalasini qamrab oladigan
tranzaksiya yo'q va urinish chaqiruvdan oldin yozilib, keyin tugallangan deb belgilanishi kerak bo'ladi.

U P09 dagi exclusion constraint ni almashtirmaydi. U bir xonani bir xil tunlarga ikki marta bron qilishni to'xtatadi; bu
esa takror so'rovga birinchisi olgan javobni beradi. Ikkalasi ham kerak, hech biri boshqasining ishini qilmaydi.

Dart: kalit ombori `IdempotencyStore` Reservations ochiq kontraktida, PostgreSQL varianti `PostgresIdempotencyStore`
bron store'i bilan bir sessiyada (bir `runTx`); testlarda xotiradagi xarita.

## Rad etilgan
"Mos bron bor-yo'qligini tekshirish": tekshiruv hozir uzilgan o'sha tarmoq orqali boradi va mehmon haqiqatan ikki bron
xohlashi mumkin bo'lganda "shunday bron" aniq belgilanmagan.

"Mijoz qayta urinishdan oldin so'rasin": uning so'raydigan hech kimi yo'q, aynan shu holat muammoni boshlagan.
