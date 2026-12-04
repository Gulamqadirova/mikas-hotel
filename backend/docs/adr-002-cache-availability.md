# ADR-002: Cache the free-room search in Redis

Status: Accepted, 2 December 2026

## Context
Har bir qidiruv PostgreSQL'dan har bir xona uchun bir marta so'raydi: ikki xonada 1000 ta qidiruv uchun 2000 ta so'rov, 40 xonada taxminiy cho'qqida soniyasiga 133 ta (docs/capacity.md). Qidiruv javobi faqat kimdir bron qilganda yoki bekor qilganda o'zgaradi. Bron qoidasi (S2) hech qachon eski nusxaga tayanmasligi kerak.

## Decision
Faqat `GET /rooms/availability` uchun Redis'da cache-aside. Kalit `availability:v{version}:{checkIn}:{checkOut}`, qiymat bo'sh xona raqamlari, TTL 30 soniya. Muvaffaqiyatli bron yoki bekor qilish `availability:version` ni oshiradi. POST va DELETE cache'ni hech qachon o'qimaydi: PostgreSQL — haqiqat manbai.

## Alternatives considered
- Cache yo'q: har doim yangi va eng oddiy, lekin har bir qidiruv har bir xona uchun bitta so'rovga tushadi.
- Faqat TTL: oddiy, lekin qidiruv band xonani 30 soniyagacha ko'rsatishi mumkin.
- Faqat invalidatsiya: har bir o'zgarishdan keyin yangi, lekin bitta o'tkazib yuborilgan invalidatsiya noto'g'ri nusxani Redis qayta ishga tushguncha qoldiradi.

## Consequences
+ Bir xil turish uchun 1000 ta qidiruv 2000 emas, 2 ta bazaga so'rov turadi (docs/cache-experiment.md).
+ Invalidatsiya bir marta o'tkazib yuborilsa ham, nusxa ko'pi bilan 30 soniya noto'g'ri bo'ladi.
- Har bir bron barcha keshlangan qidiruvlarni bo'shatadi: band sotuvda hit rate pasayadi.
- Redis — ishga tushirish kerak bo'lgan yana bitta dastur. U o'chiq bo'lsa, qidiruvlar javob bermaydi, bron yoki bekor qilish esa saqlanadi, lekin versiyani oshirib bo'lmagani uchun xato bilan javob beradi. Hozircha PostgreSQL'ga zaxira yo'li yo'q.
- Bir vaqtdagi ikkita miss ikkalasi ham PostgreSQL'dan so'raydi.

## Revisit when
Ilovani qidiruvlar emas, bronlar cheklay boshlasa (P09), yoki yuk ostida o'lchangan hit rate (P23) docs/cache-experiment.md dagidan ancha past bo'lsa.
