# To'qnashuv hisoboti (P12c, Step 5)

| Tahrir | Asoslangan | Saqlangan | Javob |
|---|---|---|---|
| Mayaning telefoni: late checkout | {} | {} | 200, version {"A":1} |
| Mayaning telefoni: early check-in | {} | {"A":1} | 409 VersionStale: eskirgan |
| Planshet: extra bed | {"B":1} | {"A":1} | 409 EditClash: ikkalasi saqlandi |

R101 hali ham "late checkout" deydi; `clashes` jadvalida ikkala so'rov qabulxona uchun turibdi.

Sizning curl natijangiz: 200 ___ / 409 VersionStale ___ / 409 EditClash ___; `clashes` qatorlari soni ___ (kutilgan 1).

## Soat o'rniga vaqt tamg'asi bo'lsa (hisoblangan, kuzatilmagan)
Planshet soati 200 ms oldinda bo'lsa, "last write wins" `extra bed` ni saqlardi va `late checkout` hech qanday xato yoki logsiz yo'qolardi.

| Tahrir | Tamg'a | Saqlanadi |
|---|---|---|
| Mayaning late checkout, A mashina | 10:00:00.04 (soat to'g'ri) | late checkout |
| Planshetning extra bed, B mashina | 10:00:00.20 (soat 200 ms oldinda) | extra bed |
| Last write wins katta tamg'ani saqlaydi | .20 | "extra bed"; "late checkout" yo'qoladi |

## Dart da qanday ishlaydi
`compare(basedOn, stored)` hisoblagichma-hisoblagich: teng, hammasi kichik yoki teng (older), hammasi katta yoki teng (newer),
aks holda clash. Bir tomonda yo'q mashina 0. `advance` ikki tomon ko'rgan har bir hisoblagichdan kattasini oladi va A ga 1 qo'shadi.
`FOR UPDATE` ikki bir vaqtdagi tahrirni ketma-ket solishtiradi. 409 EditClash javobi tranzaksiyani bekor qilmaydi
(`commitAnyway`), aks holda `clashes` qatori yo'qolardi.
