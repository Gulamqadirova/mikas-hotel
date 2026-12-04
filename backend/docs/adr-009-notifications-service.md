# ADR-009: Notifications alohida xizmatga aylanadi; qolgan hamma narsa bitta ilovada qoladi

## Holat
Qabul qilingan (P13). ADR-008 ga tayanadi.

## Kontekst
- Marketing jamoasi tasdiq xatini har hafta o'zgartirmoqchi; bron qoidalari oyda bir o'zgaradi. Bu mehmonxona rejasi, o'lchov emas.
- Email xizmati kerakli hamma narsani bitta hodisadan, brokerdagi xabardan oladi (P12c). U bronning boshqa hech narsasini o'qimaydi
  va bitta jadvalga, `emails` ga yozadi, u esa bron jamoasining bazasida turibdi.
- Bugun har email o'zgarishi butun ilovaning release i: oyiga bron API ning 5 ta qayta ishga tushishi, 4 tasi xat uchun
  (Dart da email tsikli bilan API bitta jarayon).
- Payments bron kutadigan chaqiruv: karta kompaniyasi to'xtasa bron 503 DepositUnconfirmed bilan yiqiladi (Step 4). Uning qoidalari kam o'zgaradi.

## Qaror
Notifications ni ilovadan alohida dastur, notification xizmati qilib chiqaramiz, `emails` uchun o'z bazasi bilan. U xabarni
brokerdan o'qishda davom etadi. Outbox va relay bron bilan qoladi: ular rezervatsiya bilan birga commit bo'lishi kerak.

Rooms, Reservations va Payments bitta ilovada qoladi.

## Oqibatlar
- Email o'zgarishi bron API ni qayta ishga tushirmasdan chiqariladi: oyiga 5 o'rniga 1 ta restart (rejadan sanalgan).
- Email kodidagi nosozlik endi bronlarni to'xtatmaydi (S3); SMS faqat notification xizmatining ichida qo'shiladi (S5).
- **Yomonlashadi:** ishga tushirish, yangilash, zaxiralash va kuzatish uchun yana bitta dastur va yana bitta baza (S6 va S4 yomonlashadi).
- Xabarning maydonlari (reservationId, guestEmail, roomNumber, checkIn, checkOut) ikki jamoa orasidagi shartnomaga aylanadi.
  Birini qayta nomlash ikkalasini talab qiladi; har releasda shartnoma testi xabarni tekshiradi.
- Notification xizmati `emails` ni `reservations` bilan join qila olmaydi: bron haqida unga kerak hamma narsa xabar bilan kelishi kerak.
- `emails` jadvali hotel bazasidan chiqadi: P12c ning "xabar id si bir marta yozilsin" kafolati endi xizmatning o'z bazasida bo'lishi kerak.

## Rad etilgan
- Payments ni chiqarish: bron kutadigan yo'lda yana bitta dastur (S3 yomonlashadi), release foydasi yo'q, chunki uning qoidalari kam o'zgaradi.
- Har modul alohida xizmat: to'rtta dastur va to'rtta baza hech kim so'ramagan mustaqil release lar uchun; xonaning ishlashini bron bilan
  bir tranzaksiyada tekshiradigan `confirm` qadami chaqiruvga aylanardi.
- Bitta ilovada qolish: har besh bron-ilova release idan to'rttasi xat uchun va har biri ikkala jamoaning kelishuvini talab qiladi.

## What would change our mind
- Email o'zgarishlari oyiga 1 taga tushsa: scorecard da Notifications ni chiqarish 4 o'rniga atigi 1 ta restart tejaydi, bitta ilova qoladi.
- Hammasini bitta dasturchi yuritsa: ikkinchi dastur tejaganidan ko'proq turadi.
- Karta kompaniyasi yoki depozit qoidasi har hafta o'zgara boshlasa: Payments ni yangidan baholaymiz.
