# Ikki baza, bitta bron

## Ketma-ket (Step 2, A qism)

Omar R8 ni 24 dekabr kechasiga bron qiladi: R901 broni va 120 evro depozit.

| Lahza | Hotel bazasi | To'lovlar bazasi |
|-------|--------------|------------------|
| Ikkala ish bajarildi | R901 yozildi, commit qilinmagan | Omardan 120 olindi, to'lov yozildi, commit qilinmagan |
| Hotel bazasi commit qiladi | R901 commit: hamma ko'radi | hali commit qilinmagan |
| Ilova ikkinchi COMMIT dan oldin o'ladi | R901 Confirmed | tranzaksiya bekor: to'lov yo'q, Omarda hali 500.00 |

To'lovsiz bron. Ikkisi bir ishga tegishli ekanini hech qayerda hech narsa yozmagan, shuning uchun ikkinchi yarmini hech kim
tugatmaydi. Yagona tuzatish qo'lda: `DELETE FROM reservations WHERE id = 'R901'`, va faqat kimdir sezsa.

## Avval va'dalar (Step 2, B qism)

Xuddi shu bron, R902, `COMMIT` o'rniga `PREPARE TRANSACTION` bilan.

| Lahza | Hotel bazasi | To'lovlar bazasi |
|-------|--------------|------------------|
| Ikkalasi prepared | booking-R902: hech kim ko'rmaydi | payment-R902: Omarda hali 500.00 |
| Ikkala psql sessiyasi yopildi | hali prepared | hali prepared |
| Qaror yozildi | decisions: R902 commit | - |
| Ikkalasida COMMIT PREPARED | R902 Confirmed | 120.00 olindi, Omarda 380.00 |

Va'dalar ularni bergan sessiyalardan uzoqroq yashadi. Kim qaytsa, siz yoki qayta ishga tushgan koordinator, ishni tugata
oladi, chunki har tomon o'z yarmini ushlab turibdi. (SQL: `db/practice/p12b-step2.sql`.)

## Koordinatorni o'ldirish (Step 5)

Ilovani `HOTEL_CRASH_BETWEEN_PHASES=1 dart run bin/main.dart` bilan ishga tushirib Maya broni yuborganda ilova qaror
yozilgandan keyin, hech kimga aytilmasdan oldin o'ladi. Quyidagini o'zingiz to'ldiring:

- **Nima qoldi:** `pg_prepared_xacts` hotelda ___ (kutilgan: `booking-R<n>`), to'lovlarda ___ (`payment-R<n>`); Maya balansi ___ (260.00).
- **Kim kutdi va nimani:** Omar R7 ni 13-15 noyabrga bron qilmoqchi; uning so'rovi ___ (kutilgan: javobsiz osilib turadi,
  `pg_blocking_pids` = `{0}`: unga hech bir sessiya to'sqinlik qilmayapti, va'da ushlab turibdi).
- **Qulflar:** `SELECT locktype, relation::regclass, mode, pid FROM pg_locks WHERE pid IS NULL` hotelda ___ qator (6), to'lovlarda ___ (4).
- **Qanday tugatdim:** `decisions` jadvali ___ degan edi (commit), shuning uchun ikkalasida `COMMIT PREPARED` (hech qachon aksincha).
  Omar ___ (kutilgan: 409), `pg_prepared_xacts` ikkalasida bo'sh.

Qaror qoidasi: decisions `commit` desa ikkalasida `COMMIT PREPARED`; shu bron uchun qator yo'q yoki `abort` desa ikkalasida
`ROLLBACK PREPARED`. Qaror doim birinchi yoziladi, shuning uchun qator yo'q bo'lsa hech kimga commit buyurilmagan.
