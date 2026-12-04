# Tasdiq emaili so'rovdan chiqarildi

## Email mehmonga nimaga tushayotgan edi

`HOTEL_EMAIL_SECONDS=1 dart run bin/main.dart` va `dart run tool/burst.dart`. (P12c dan beri ilova navbatni ulamaydi, ADR-008; navbatning o'zi `lib/notifications/src/queued.dart` da va `test/notification_queue_test.dart` bilan tekshiriladi.) Email so'rov ichida yuborilganda
(navbatdan oldin) bitta bron ~1.02 s, o'ttiztasi ~30 s oldi, chunki mehmon allaqachon o'ziniki bo'lgan xona haqidagi
emailni kutdi.

```
(O'z natijangizni shu yerga qo'ying. Kutilgan:)
Accepted: 30
Rejected: 0
Slowest booking: 1.02 s
Total: 30.3 s
```

Bron o'zi bir millisekunddan kam ish qildi. Qolgan vaqt — pochta serverini kutish. 4-qadamdan boshlab xona mehmonniki,
5-qadam hech narsani o'zgartirmaydi, lekin so'rov unda to'xtab turadi.

## Navbat oldida (Step 2)

`QueuedNotificationSender` `NotificationSender` va'dasini saqlaydi, shuning uchun `BookingService` farqni sezmaydi
(faqat `await` qo'shildi). Bitta bron: millisekundlarda qabul qilinadi, `completed=0 queued=1`.

Diagramma: `hotel-booking_diagrams.md` (loyihadan tashqaridagi alohida fayl), #16.

## Nega chegarasiz navbat javob emas (Step 3)

`HOTEL_QUEUE_CAPACITY=10000` bilan o'ttizta bron: hammasi darhol javob oldi, lekin 29 ta email xotirada yotibdi va
ularni sekundiga bittadan yuboradigan ishchi kutyapti.

```
(O'z natijangiz. Kutilgan:)
Accepted: 30   Rejected: 0   Slowest booking: ~31 ms   Total: ~0.1 s
{"notificationsAccepted":30,"notificationsRejected":0,"notificationsCompleted":0,"notificationsQueued":29}
```

Hech kim ularni rad etmadi va o'ttiz mingtasini ham rad etmasdi. Chegarasiz navbat sekin iste'molchi muammosini
yo'qotmaydi, yashiradi: xotira jarayon o'lguncha o'sadi va jarayon bilan birga bronlar ham o'ladi, ya'ni pochta serveri
muammosi bron uzilishiga aylanadi. **O'ttiz ming bronli burstda:** ~30 000 ta ish xotirada, ishchi bir soatda atigi 3600
tasini yuboradi, jarayon xotirasi tugaguncha o'sadi.

## Chegara va sanalgan rad etishlar bilan (Step 4-5)

Navbat sig'imi 10, ish "taklif" qilinadi va hech qachon kutmaydi. To'rt hisoblagich `GET /stats` da:
`notificationsAccepted`, `notificationsRejected`, `notificationsCompleted`, `notificationsQueued`.

```
(O'z ikki o'qishingiz. Dart da burst await siz ichkarida bo'lgani uchun odatda 10 va 20, HTTP orqali ~11 va 19.)
Accepted: 30   Rejected: 0   (hamma bron muvaffaqiyatli)
{"notificationsAccepted":11,"notificationsRejected":19,"notificationsCompleted":0,"notificationsQueued":10}
~11 soniyadan keyin:
{"notificationsAccepted":11,"notificationsRejected":19,"notificationsCompleted":11,"notificationsQueued":0}
```

Har doim to'g'ri uch narsa: (1) `queued` chegaradan oshmaydi; (2) hamma bron muvaffaqiyatli, rad etilgan email rad
etilgan xona emas; (3) `accepted = completed + queued + havodagi ish` (har ishchida ko'pi bilan bittasi havoda).

Rad etilgan tasdiq muvaffaqiyatsiz bron emas (P04 dagi R6 qoidasi), lekin bepul ham emas: o'n to'qqiz mehmonda hech kim
haqida aytmagan bron bor. Qabul qilinarli, chunki sanaladi va ko'rinadi. **Oddiy ishlashda `rejected` nol bo'lishi kerak;**
nol bo'lmasa, chegara, ishchi soni yoki sender noto'g'ri, `queued` esa qaysi ekanini aytadi.

## To'xtatishda nima bo'ladi (Step 6)

Ctrl+C da `close(drain: true)` avval navbatni bo'shatadi:

```
Stopping the app with accepted=10 rejected=0 completed=3 queued=7...
Draining the notification queue: 7 to go
Notification worker stopped.
accepted=10 rejected=0 completed=10 queued=0
```

`drain: false` bo'lsa `accepted=10 completed=4 queued=6`: `accepted == completed + queued` hali ham to'g'ri, hech narsa
yo'qolmagandek ko'rinadi. Olti tasdiq bir soniyadan keyin jarayon chiqqanda yo'qoladi va o'sha paytda hech bir hisoblagich
o'zgarmaydi, log yozilmaydi, hech kim olti mehmonga email qarz ekanini eslamaydi. Shuning uchun drain bor, va shuning
uchun u yetarli emas.

## Bu dizayn hali ham nimani yo'qotadi

| Holat | Nima bo'ladi |
|---|---|
| Ctrl+C yoki oddiy deploy | Navbat bo'shatiladi, hech kimga email qarz emas |
| `kill -9`, qulagan konteyner, elektr uzilishi | Navbatdagi hammasi yo'qoladi, hisoblagich o'zgarmaydi, hech narsa yozilmaydi |
| Haqiqiy tuzatish | Ishni bron bilan bir tranzaksiyada bazaga yozish: **transactional outbox** (P17) |
