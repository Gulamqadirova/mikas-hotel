# Requirements: hotel booking app, version 1

Sana qoidasi: tunlar sanaladi, kunlar emas. 12–14 noyabr bron qilingan xona 12 va 13 tunlarida band; 14 kuni mehmon chiqib ketadi, shuning uchun yangi mehmon o'sha kuni kira oladi (half-open: check-in kuni kiradi, check-out kuni kirmaydi).

## R1 · Search
Mehmon yoki qabulxona xodimi berilgan sanalarda bo'sh xonalar ro'yxatini ko'ra oladi.
Check: bo'sh mehmonxona, 12–14 noyabr → R7, R8.
Proof: Free rooms 12-14 Nov: R7, R8

## R2 · Book
Mehmon yoki xodim bo'sh xonani bron qila oladi. Ilova bron raqami (id) bilan javob beradi.
Check: Maya R7 ni 12–14 noyabrga bron qiladi → Accepted R101.
Proof: Maya books R7 12-14 Nov: Accepted R101

## R3 · No clash
Bitta xonada bir xil tunda ikkita Confirmed bron bo'lmaydi. Check-out check-in dan keyin bo'lishi kerak.
Check: Omar R7 ni 13–15 ga so'raydi → Unavailable. 15–15 → InvalidDates.
Proof: Omar books R7 13-15 Nov: Unavailable

More examples:
- Maya R7 12–14 (allaqachon band) → Confirmed
- Omar R7 13–15 → Unavailable (13-tun baham ko'rilgan)
- Nora R7 14–16 → Accepted (umumiy tun yo'q)
- R8 (20–22 noyabr band): Nora R8 22–24 → **Accepted** (22 kuni chiqish kuni, umumiy tun yo'q)
- R8 (20–22 noyabr band): Omar R8 21–23 → **Unavailable** (21-tun baham ko'rilgan)

## R4 · Cancel
Bronni bekor qilish mumkin. U Cancelled sifatida saqlanadi va xonani endi to'smaydi.
Check: Maya R101 ni bekor qiladi → R7 12–14 uchun yana bo'sh.
Proof: Maya cancels R101: True, keyin Free rooms 12-14 Nov: R7, R8

## R5 · View
Bronni id bo'yicha topish mumkin.
Check: R101 → Maya, R7, 12–14 noyabr, Confirmed.
Proof: `service.store.find('R101')` — Maya, R7, 12–14 noyabr, Confirmed (bekor qilishdan oldin). Demo chiqishida R101 ning Cancelled bo'lgani "Maya cancels R101: True" va keyingi bo'sh xonalar qatori bilan ko'rinadi.

## R6 · Failed message (P04 da qo'shildi)
Agar tasdiq xabarini yuborib bo'lmasa, bron saqlangan va Accepted bo'lib qoladi, xato esa xabar qilinadi.
Check: email serveri ishlamayotganda Maya R7 ni 12–14 ga bron qiladi → Accepted R101, `notificationFailed = true`, saqlangan bronlar soni 1.
Proof: test `a failed confirmation keeps the booking`

Version 1 da yo'q: narxlar, to'lovlar, hisob-fakturalar, loginlar, uy xizmati.
