# Bron saga sifatida (P12c, Step 3-4)

## Step 3: ushlash, olish, tasdiqlash

| Bron | Nima bo'ldi | saga_runs | Karta kompaniyasi |
|---|---|---|---|
| R101, Maya, R7 | 201 | done, Booked | c-R101 charge 240.00 |
| R102, Ali, R7 | 402: kartasida 100 | compensated, DepositDeclined | c-R102 declined 0.00 |

Sizning natijangiz: R101 ___ / R102 ___; Ali da qolgan pul ___ (kutilgan 100.00).

Alining broni "bekor" deb yozilgan, xuddi qaror bilan bir tranzaksiyada: xona kutmadi.

## Step 4: keyingi qadam rad etildi (to'liq tajriba)

1. `HOTEL_CRASH_AFTER_CHARGE=1` bilan ilova ishga tushirildi, `docs/requests/nora-r8.json` yuborildi: javob yo'q, ilova to'xtadi.
   Karta kompaniyasida `c-R103` bor, `saga_runs` hali `room_reserved` deydi, R103 `Pending`. Sizda: ___
2. Ilova to'xtagan paytda R103 R8 ni ushlab turadi: psql da kesishuvchi INSERT `reservations_no_overlap` bilan rad etildi. Sizda: ___
3. R8 ishdan chiqarildi (`UPDATE rooms SET in_service = false`), Nora kartasi yopildi (`UPDATE accounts SET closed = true`).
4. Ilova oddiy ishga tushirildi, birinchi qator: `Recovery: R103 was room_reserved, now stuck.` Sizda: ___
   - Olish `c-R103` bilan yana so'raldi va karta kompaniyasi o'z yozuvidan javob berdi: baribir bitta olish.
   - Qabulxona xonani rad etdi, R103 Cancelled; qaytarim `r-R103` yopiq karta sababli rad etildi.
5. In-tray (har kuni odam o'qiydi):
   ```sql
   SELECT reservation_id, state, outcome, note FROM saga_runs WHERE state NOT IN ('done', 'compensated') ORDER BY reservation_id;
   ```
   Kutilgan: `R103 | stuck | RoomWithdrawn | refund r-R103 refused: the card is closed`. Sizda: ___
6. Nora ga 240 qarz, uni odam boshqa yo'l bilan to'lashi kerak (avtomatik hech narsa to'lamaydi). Nora da hozir ___ (kutilgan 260.00).
7. Ochiq kartali Maya bilan xuddi shu qulash (R104): `Recovery: R104 was room_reserved, now compensated.`; `c-R104 charge` va `r-R104 refund`, Maya da 260.00 qoladi (500 - R101 ning 240 i; R104 ning olishi va qaytarimi bir-birini yo'qotadi). Sizda: ___

## Har bir javob nima qoldiradi

| Javob | Hotel bazasi | Karta kompaniyasi |
|---|---|---|
| 201 Confirmed | run done; tasdiq outbox qatori | bitta olish |
| 402 DepositDeclined | Cancelled; run compensated | declined yozuvi, pul olinmagan |
| 409 Unavailable | hech narsa yozilmagan | hech narsa |
| 409 RoomWithdrawn | Cancelled; run compensating, keyin compensated (yoki stuck) | olish, keyin qaytarim |
| 503 DepositUnconfirmed | Cancelled; run compensating, ilova keyingi startda karta kompaniyasidan so'raydi | hech narsa, yoki void/qaytarim bilan tuzatiladigan olish |
| 409 BookingInProgress | tugamagan bronning takrori: birozdan keyin qayta yuboring | - |

## Nega ikkita yangi nom
P12b ilovasi 409 Unavailable va 503 NotBooked ni "hech narsa olinmadi" deb o'qiydi. Olish va qaytarim boshqa javob, shuning uchun
`RoomWithdrawn` va `DepositUnconfirmed`: eski nomlar eski ma'nosini saqlaydi.
