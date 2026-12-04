# Cache experiment: the free-room search

PostgreSQL — haqiqat manbai. Redis qidiruv javoblarining nusxalarini 30 soniya saqlaydi.

## Measurements

12–14 noyabr uchun 1000 ta qidiruv, ketma-ket, `dart run tool/measure.dart` bilan.
Vaqtlar sizning kompyuteringizniki; boshqalarniki farq qiladi. **Quyidagi so'rovlar soni deterministik** (2 xona), vaqtlarni (`___`) o'zingiz o'lchab to'ldiring.

| Run | Searches | Database queries | Cache hits | Average | p95 |
|---|---|---|---|---|---|
| No cache | 1,000 | 2,000 | 0 | ___ ms | ___ ms |
| Cache-aside, TTL 30 s | 1,000 | 2 | 999 | ___ ms | ___ ms |

Keshsiz o'lchash uchun `lib/api/api.dart` dagi cache chaqiruvlarini vaqtincha o'chirib qo'ying yoki `docker compose exec cache redis-cli FLUSHALL` ni har qidiruvdan oldin ishlating; keshli o'lchashdan oldin esa bir marta `FLUSHALL` qiling.

S1 p95 ≤ 1 soniyani talab qiladi: ikkala holat ham ikkita xona va bitta foydalanuvchi bilan buni bajarishi kutiladi.
Cache 2000 ta so'rovdan 1998 tasini olib tashlaydi. 40 xona bo'lsa, 40 000 dan 39 960 tasini olib tashlardi.

## Stale result (Step 5, before invalidation)

1. Bo'sh cache. 12–14 noyabr qidiruvi: R7 va R8 (miss: javob 30 s saqlanadi).
2. Maya R7 ni 12–14 noyabrga bron qiladi: 201 R101.
3. 30 s ichida yana qidiradi: R7 va R8. **ESKIRGAN**: R7 band.
4. Omar R7 ni 13–15 noyabrga so'raydi: 409 Unavailable. Bron qilish cache'ni emas, PostgreSQL'ni o'qiydi, shuning uchun bron qoidasi saqlanadi.

## After invalidation (Step 6)

Muvaffaqiyatli POST yoki DELETE `availability:version` ni oshiradi. Keyingi qidiruv yangi kalit yasaydi, miss bo'ladi va PostgreSQL'dan so'raydi. To'rtta so'rovni qayta yuborganda uchinchi javob endi faqat R8 ni ko'rsatadi:

1. Qidiruv: R7, R8 (miss).
2. Maya bron qiladi: 201 R101 (versiya oshdi).
3. Qidiruv: faqat R8 (yangi kalit, miss).
4. Omar R7 ni so'raydi: 409 Unavailable.

`test/api_test.dart` dagi `a booking and a cancel make the next search fresh` testi shuni tekshiradi.

## Hot key and the next bottleneck (Step 7)

- Yangi yil: hamma 31 dek – 2 yan ni qidiradi, shuning uchun bitta kalit deyarli barcha qidiruvlarga javob beradi: `availability:v{version}:2026-12-31:2027-01-02`. Bu hot key.
- Har bir bron versiyani oshiradi, shuning uchun band sotuvda har bir bron bu nusxani tashlab yuboradi va keyingi qidiruv yana PostgreSQL'dan so'raydi.
- Qidiruvlar endi PostgreSQL'ga emas, Redis'ga tushadi. PostgreSQL'da asosan `POST /reservations` qoladi: har bir bronga 3 ta savol, va ular aniq bo'lishi shart.
- Ikkita bir vaqtdagi R7 broni hali ham ikkalasi tekshiruvdan o'tishi mumkin (P03 poygasi). Bu keyingi tor joy: P09.
