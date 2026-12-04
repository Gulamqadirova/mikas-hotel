# Hotel contexts

## Words

| Word | Meaning here | Name in our code |
|---|---|---|
| Guest | Bron qilayotgan odam: ism va email | `Guest` |
| Room | Mehmonxona sotadigan xona: raqam va tur (R8: Deluxe) | `Room` |
| Room type | Standard yoki Deluxe | `Room.type` |
| Nightly price | Bir tun uchun narx; Deluxe Standard dan qimmat | not in code yet |
| Out of service | Ta'mirlash uchun vaqtincha sotuvdan olingan xona | not in code yet |
| Stay | Check-in dan check-out gacha, half-open: 12–14 noyabr = 12 va 13 tunlar | `DateRange` |
| Reservation | Mehmon + xona + stay + holat, id bilan (R101) | `Reservation` |
| Confirmed | Xona shu mehmonga shu tunlarga va'da qilingan | `ReservationStatus.confirmed` |
| Cancelled | Va'da qaytarib olingan; tunlar yana bo'sh | `ReservationStatus.cancelled` |
| Book | Mehmon yoki xodim xonani bron qiladi | `BookingService.reserve` |
| Cancel | Bronni bekor qilish | `BookingService.cancel` |
| Free rooms | Berilgan tunlarda hech kim band qilmagan xonalar | `BookingService.findFreeRooms` |
| Deposit | Stay narxining 30%, bron paytida olinadi | not in code yet |
| Paid | Depozit olingan | not in code yet |
| Declined | Depozit olinmadi (to'lov rad etildi) | not in code yet |
| Confirmation message | Mehmonga bron haqida xabar | `NotificationSender.sendConfirmation` |
| Sent | Xabar yetkazildi | not in code yet |
| Failed | Xabar yetkazilmadi | not in code yet |

## Rooms

Job: mehmonxona qaysi xonalarni sotishini biladi.

| Word | Meaning here |
|---|---|
| Room | Xona raqami, turi, tunlik narxi; xizmatda yoki xizmatdan tashqarida |
| Room type | Standard yoki Deluxe |
| Nightly price | Bir tun narxi, tur bo'yicha |
| Out of service | Xona vaqtincha sotilmaydi |

Rules this context owns:
- Xizmatdan tashqaridagi xona mehmonlarga taklif qilinmaydi.
- Tunlik narx xona turiga bog'liq (Deluxe Standard dan qimmat).

Needs from other contexts: nothing.
Tells other contexts: xonalar ro'yxati (Reservations so'raganda).

## Reservations

Job: mehmon bir necha tunga xona oladimi-yo'qmi, shuni hal qiladi va har bir bronni saqlaydi.

| Word | Meaning here |
|---|---|
| Stay | Check-in dan check-out gacha, half-open: 12–14 noyabr = 12 va 13 tunlar |
| Reservation | Mehmon + xona raqami + stay + holat, id bilan (R101) |
| Confirmed | Xona shu mehmonga shu tunlarga va'da qilingan |
| Cancelled | Va'da qaytarib olingan; tunlar yana bo'sh |
| Guest | Bron egasi: ism va email |
| Book | Xonani bron qilish (`reserve`) |
| Cancel | Bronni bekor qilish: holat Cancelled bo'ladi, hech narsa o'chirilmaydi |
| Free rooms | Rooms dan olingan xonalar orasidan bo'sh bo'lganlari |

Rules this context owns:
- Xonada bir tunni baham ko'radigan ikkita Confirmed bron bo'lmaydi.
- Check-out check-in dan keyin bo'lishi kerak.
- Bekor qilish bronning tunlarini yangi bronlar uchun bo'shatadi.

Needs from other contexts: xonalar ro'yxati (Rooms); depozit olish (Payments, P17 dan).
Tells other contexts: ReservationConfirmed (Notifications).

## Payments

Job: depozitlarni oladi va ular to'langanmi-yo'qmi yozib boradi.

| Word | Meaning here |
|---|---|
| Deposit | Stay narxining 30%, bron paytida olinadi |
| Paid | Depozit olingan |
| Declined | To'lov rad etilgan |

Rules this context owns:
- Depozit stay narxining 30% ni tashkil qiladi.
- Faqat Paid depozitni qaytarish mumkin.

Needs from other contexts: tunlik narx (Rooms orqali, Reservations vositasida).
Tells other contexts: Paid yoki Declined javobi (Reservations so'raganda).

## Notifications

Job: mehmonlarga nima bo'lganini email yoki SMS orqali aytadi.

| Word | Meaning here |
|---|---|
| Confirmation message | Mehmonga bron haqida xabar |
| Sent | Xabar yetkazildi |
| Failed | Xabar yetkazilmadi |

Rules this context owns:
- Xato xabar Failed deb yoziladi va bronni hech qachon o'zgartirmaydi.

Needs from other contexts: ReservationConfirmed hodisasi (Reservations dan).
Tells other contexts: nothing.

## Same word, different meaning

| Word | Rooms | Reservations | Payments | Notifications |
|---|---|---|---|---|
| Room | R8: Deluxe, tunlik narx, xizmatdan tashqari | Bronda faqat R8 raqami | Ishlatilmaydi | Xabar matnida: "Room R8" |
| Status | In service / out of service | Confirmed / Cancelled | Paid / Declined | Sent / Failed |
| Cancel | Xonani sotuvdan olish | Bronni qaytarib olish | Depozitni qaytarish | Ishlatilmaydi |

Agar Notifications bronning holatini Failed ga o'zgartira olsa, muvaffaqiyatsiz SMS Maya ning R7 xonasini Confirmed dan Failed ga aylantirib, uni xonasidan mahrum qilgan bo'lardi. Bu R6 qoidasini buzadi: xabar xatosi saqlangan bronni hech qachon o'zgartirmasligi kerak.

## Rule owners

| Card | Rule | Owner | Why this owner |
|---|---|---|---|
| 1 | Xonada bir tunni baham ko'radigan ikkita Confirmed bron bo'lmaydi. | Reservations | Xonaning barcha bronlarini saqlaydi, shuning uchun hammasini birga tekshira oladi. |
| 2 | Check-out check-in dan keyin bo'lishi kerak. | Reservations | Bu bron sanalarining qoidasi; sanalar bronning o'zida saqlanadi. |
| 3 | Bekor qilish bronning tunlarini yangi bronlar uchun bo'shatadi. | Reservations | Holat va tunlar Reservations da, bekor qilish shu holatni o'zgartiradi. |
| 4 | Xizmatdan tashqaridagi xona mehmonlarga taklif qilinmaydi. | Rooms | Xona xizmatdami-yo'qmi, shuni faqat Rooms biladi. |
| 5 | Tunlik narx xona turiga bog'liq (Deluxe qimmatroq). | Rooms | Tur va narx xonaning ma'lumoti; Rooms ularni saqlaydi. |
| 6 | Depozit stay narxining 30% ini tashkil qiladi. | Payments | Pul qoidalari Payments ga tegishli; u Rooms dan tunlik narxni so'raydi. |
| 7 | Faqat Paid depozitni qaytarish mumkin. | Payments | Depozit holati (Paid/Declined) faqat Payments da saqlanadi. |
| 8 | Xato xabar Failed deb yoziladi va bronni hech qachon o'zgartirmaydi. | Notifications | Xabar holati Notifications ga tegishli; bron holatiga tegmaydi. |

## Between contexts

### Reservations → Notifications: ReservationConfirmed (event)

Sent when: bron Confirmed sifatida saqlanganda.

Fields:
- reservationId: R101
- guestEmail: maya@example.com
- roomNumber: R7
- checkIn: 2026-11-12
- checkOut: 2026-11-14

Reservations javob kutmaydi. Xato xabar R101 ni hech qachon o'zgartirmaydi (R6).

Never crosses: Reservations ning bronlar ro'yxati. Notifications uni hech qachon o'qimaydi.

### Reservations → Rooms: which rooms exist? (question)

Sent when: bo'sh xonalarni qidirishda va bron qilishda.

What Reservations sends: savol, parametrlarsiz ("qaysi xonalar bor?").

The answer and its fields: har bir xonaning raqami va turi (R7 Standard, R8 Deluxe).

Never crosses: bronlar va ularning holati. Rooms ularni ko'rmaydi.

### Reservations → Payments: take a deposit (question, from P17)

Sent when: bron saqlanayotganda, depozit olish kerak bo'lsa (P17 dan).

What Reservations sends: reservationId va amount (summa).

The answer and its fields: Paid yoki Declined.

Never crosses: xona bo'shligi qarori. Payments xona bo'shmi-yo'qmi hech qachon hal qilmaydi.
