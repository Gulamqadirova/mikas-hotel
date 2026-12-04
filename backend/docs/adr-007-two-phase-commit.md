# ADR-007: bron va uning depoziti ikki fazali commit bilan birga commit qilinadi

## Holat
Almashtirilgan: ADR-008 (P12c). Qabul qilingan edi (P12b).

## Kontekst
P12b dan bron mehmon hisobidan bir tun uchun 120 evro depozit oladi. Hisoblar ikkinchi PostgreSQL da, to'lovlar bazasida,
u o'zi commit qiladi. Ikkalasini ketma-ket commit qilish ishning yarmi bajarilgan lahzani qoldiradi: Step 2 da shu lahzadagi
qulash R901 bronini to'lovsiz qoldirdi, ikkisi bir ishga tegishli ekanini esa hech qayerda hech narsa yozmagan edi.

## Qaror
- Ilova koordinator. Depozit olgan bron ikki fazali commit bilan commit qilinadi: hotel bazasida
  `PREPARE TRANSACTION 'booking-R<n>'`, to'lovlarda `'payment-R<n>'`; keyin qaror o'z tranzaksiyasida decisions jadvaliga
  yoziladi; keyin ikkalasida `COMMIT PREPARED`.
- Ikkala tomondan "yo'q" (rad etilgan depozit, javob bermagan baza, bajarilmagan PREPARE) abort degani: so'ralgan hamma narsa
  bekor qilinadi, hech narsa bron qilinmaydi, mehmon 402 (DepositDeclined) yoki 503 (NotBooked) oladi.
- Qaror yozilgach hech narsa bekor qilinmaydi. Bajarilmagan `COMMIT PREPARED` keyin tugatiladi, hech qachon bekor qilinmaydi,
  mehmonga baribir 201 aytiladi.
- Depozit olmagan so'rov (bekor qilish, Idempotency-Key dan javob berilgan takror) faqat hotel bazasida commit qilinadi.
- `max_prepared_transactions` hotel bazasida, uning replikasida va to'lovlar bazasida 10.
- Mehmon bekor qilsa depozit qaytarilmaydi.
- Dart: `TwoPhaseCommit` (`lib/api/commit.dart`) `Participant` va `DecisionLog` interfeyslari ustida; PostgreSQL varianti
  `lib/api/postgres_commit.dart`; koordinatorning o'z `Pool` lari COMMIT PREPARED uchun.

## Oqibatlar
- Bronsiz to'lov ham, to'lovsiz bron ham yo'q, qulashda ham (Step 5).
- Har bron diskka ikki o'rniga besh marta yozadi: bir noutbukda medianga ___ ms ko'proq (`docs/two-phase-cost.md`; kursda 7.5 ms),
  baza alohida bo'lsa har yozuvga tarmoq aylanishi qo'shiladi.
- Qulflar butun almashinuv davomida ushlab turiladi: bron prepared ekan, hech kim shu xonani shu kechalarga bron qila olmaydi va
  hech kim shu mehmonning pulini sarflay olmaydi.
- Ilova fazalar orasida o'lsa, o'sha qatorlar xatosiz va timeoutsiz qulflangan qoladi, kimdir decisions jadvalidan tugatguncha.
  Avtomatik tiklanish yo'q: kimdir ikkala bazada `pg_prepared_xacts` ni kuzatib, decisions hal qilgan har bir va'dani tugatishi kerak.
- Tasdiq emaili commitdan oldin navbatga qo'yiladi, shuning uchun oxirgi qadamda abort bo'lgan bron ham email yuborgan bo'lishi
  mumkin. P12c dagi outbox buni tuzatadi.
- Bu faqat ikkala baza bizniki bo'lgani uchun ishlaydi. Karta kompaniyasi tizimi `PREPARE TRANSACTION` ni bilmaydi; unga
  javob saga (L06.4, P12c).

## Rad etilgan
- Ketma-ket: Step 2 dagi yarim tugagan bron.
- Ikkalasi uchun bitta baza: eng arzon to'g'ri javob, va pulni mehmonxonaning o'z bazasida saqlash mumkin bo'lsa to'g'ri tanlov.
  Bu yerda to'lovlar bazasi alohida tizimni ifodalaydi.
- Saga, ya'ni har qadamni commit qilib, keyingisi muvaffaqiyatsiz bo'lsa kompensatsiya bilan bekor qilish: ikki tizim bo'ylab
  qulflar yo'q, lekin yarim holatlar boshqalarga ko'rinadi va bekor qilishning o'zi ham muvaffaqiyatsiz bo'lishi mumkin. L06.4.
