# Outbox: yo'qolgan xat va uning davosi (P12c, Step 1-2)

## Step 1: xat yo'qoladi
`HOTEL_EMAIL_SECONDS=10` bilan P12b ilovasi ishga tushirildi, `docs/requests/maya-r7.json` yuborildi va xat ketayotgan
10 soniya ichida ilova o'ldirildi (`kill -9`).

| Nima | Natija |
|---|---|
| Bron (R101) | ___ (kutilgan: Confirmed, baza commit qilgan) |
| Xat | ___ (kutilgan: hech qachon ketmadi) |
| Ilova qayta ishga tushgach | ___ (kutilgan: xat haqida hech qanday iz yo'q) |

Sabab: "xat qarz" degan fakt faqat jarayon xotirasidagi navbatda edi (P10). Navbat bilan birga o'ldi, bron esa bazada qoldi.

## Step 2: outbox
Fakt endi bronning o'z tranzaksiyasida yoziladi (`outbox` qatori), shuning uchun u bron kabi bardoshli.

```
bron tranzaksiyasi:  reservations (Confirmed) + saga_runs + outbox qatori   -> bitta COMMIT
relay (har 200 ms):  SELECT ... FOR UPDATE SKIP LOCKED -> XADD notes -> [HOTEL_CRASH_BEFORE_MARK] -> sent = true
email xizmati:       XREADGROUP -> emails (INSERT ... ON CONFLICT DO NOTHING) -> xat -> COMMIT -> XACK
```

| Tekshiruv | Kutilgan | Sizda |
|---|---|---|
| `HOTEL_CRASH_BEFORE_MARK=1` bilan bron | 201; relay "published and not yet marked sent" deb to'xtaydi | ___ |
| `SELECT id, sent FROM outbox` | `9001 | f` | ___ |
| Oddiy qayta ishga tushirish | "Email for R101 sent (note 9001)." | ___ |
| Yana bir bor (broker ga qayta uzatilgan xabar) | "Note 9001 again: already handled, no second email." | ___ |
| `SELECT count(*) FROM outbox WHERE NOT sent` | 0 | ___ |
| `SELECT count(*) FROM emails` | 1 (har xabar bir marta) | ___ |

## Nima kafolatlanadi
- Relay avval **publish**, keyin **belgilaydi**: orada o'lsa xabar ikki marta chiqadi, lekin yo'qolmaydi (kamida bir marta).
- Email xizmati xabar id sini `emails` da yozadi: ikki marta kelgan xabar bitta xat beradi.
- Xat ikki marta ketishi mumkin faqat yuborilgach, lekin commit bo'lishidan oldin xizmat o'lsa. Bu qolgan, hisobga olingan xavf (ADR-008).
