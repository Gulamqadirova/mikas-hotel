# Scorecard: ilovadan nimani chiqarib olish kerak

Kelasi oy rejasi (taxmin, o'lchov emas): 4 ta email o'zgarishi, 1 ta bron qoidasi o'zgarishi.

Belgi: `+` tanlov senariyga yordam beradi, `0` hech narsa o'zgartirmaydi, `-` yomonlashtiradi: bugungi ilovaga nisbatan.
"Bitta ilova" ustuni bugungi holat, shuning uchun u hech narsani yaxshilamaydi; uning S3 va S7 dagi kamchiligi izohda.

| Senariy | Bitta ilova | Payments ni chiqarish | Notifications ni chiqarish |
|---|---|---|---|
| S1 · Performance | 0 Qidiruv o'zgarmaydi. | 0 Qidiruv to'lovga ham, xatga ham tegmaydi. | 0 Qidiruv xatga tegmaydi. |
| S2 · Data integrity | 0 Exclusion constraint hotel bazasida. | 0 Exclusion constraint hotel bazasida qoladi. | 0 Constraint va saga hotel bazasida qoladi; `emails` boshqa bazaga o'tadi, lekin bron butunligi unga bog'liq emas. |
| S3 · Availability | 0 (kamchilik saqlanadi) Email tsikli bilan API bir jarayon: tsiklni yiqitadigan xato APIni ham yiqitadi. Karta to'xtasa bron 503 (Step 4). | - Bron yana bir dasturni kutadi: payments xizmati, undan keyin karta kompaniyasi. | + Email kodi yiqilsa API ishlayveradi; xatlar outbox va brokerda kutadi (Step 4: broker to'xtaganda ham 201). |
| S4 · Security | 0 Bitta dastur himoyalanadi. | - Tarmoqda yana bitta dastur, u esa pul bilan ishlaydi. | - Tarmoqda yana bitta dastur va ikkinchi baza; mehmon emaili va sanalari ilovalar orasida yuradi. |
| S5 · Modifiability | 0 SMS `NotificationSender` orqali 2 fayl bilan qo'shiladi (P04). | 0 SMS to'lovga tegmaydi. | + SMS faqat notification xizmatining ichida qo'shiladi, bron kodi tegmaydi. |
| S6 · Sustainability | 0 Bitta dastur. | - Bron boshiga bitta chaqiruv uchun kun bo'yi ishlaydigan yana bir dastur. | - Kun bo'yi ishlaydigan yana bir dastur va baza; zo'r kelmaydi, faqat ish soni ortadi. |
| S7 · Release | 0 (kamchilik saqlanadi) Har email o'zgarishi bron API ni qayta ishga tushiradi: oyiga 5 marta, maqsad 0. | - Email o'zgarishlari baribir bron ilovasini qayta ishga tushiradi: Payments har hafta o'zgarmaydi. | + Email o'zgarishi bron API ni qayta ishga tushirmaydi: oyiga 1 marta (faqat bron qoidasi o'zgarganda). |

| Narx (rejadan sanalgan) | Bitta ilova | Payments ni chiqarish | Notifications ni chiqarish |
|---|---|---|---|
| Bron ilovasining oyiga qayta ishga tushishi | 5 | 5 | 1 |
| Ishga tushirish, yangilash va kuzatish kerak bo'lgan dasturlar | 1 | 2 | 2 |
| Ishlatiladigan va zaxiralanadigan hotel bazalari | 1 | 1 yoki 2 | 2 |
| Bron kutadigan dasturlar | 2: hotel bazasi, karta kompaniyasi | 3: + payments xizmati | 2: o'zgarmaydi |
| Hotelning o'z dasturlari orasidagi yangi shartnomalar, har birining testlari bilan | 0 | 1: olish va qaytarim | 1: xabar (note) |

Hisob: Bitta ilovada 4 email + 1 bron = 5 restart. Notifications chiqarilsa, faqat bron qoidasi restart beradi: 1. Payments chiqarilsa
restartlar o'zgarmaydi, chunki to'lov qoidalari oyda o'zgarmaydi deb olingan.

Winner: Notifications ni chiqarish. U S3, S5 va S7 da yutadi; S4 va S6 da yo'qotadi (yana bir dastur va baza). Payments ni chiqarish
hech bir senariyda yutmaydi, faqat S3 ni yomonlashtiradi.
