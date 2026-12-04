# Capacity estimate: hotel booking app

These are estimates from assumptions, not measurements. P08 measures the real app.

## Assumptions
| Assumption | Value | Reason |
|---|---|---|
| Visitors per day | 1,440 | bron sahifasi hozir: taxminan daqiqasiga bitta tashrif |
| Searches per visitor | 20 | mehmonlar bir necha sanani sinab ko'radi |
| Bookings per day | 20 | 40 xona, ko'p turishlar ikki tunlik |
| Peak factor | 10 | juma kechqurunlari va bayram sotuvlari |
| Queries per search | 40 | FindFreeRooms har bir xona uchun bir marta so'raydi |

## Results
| Number | Calculation | Result |
|---|---|---|
| Searches, average | 1,440 × 20 = 28,800 kuniga; 28,800 ÷ 86,400 s | 0.33 soniyasiga |
| Searches, peak | 0.33 × 10 | 3.33 soniyasiga = daqiqasiga 200 (S1) |
| Database queries, peak | 3.33 × 40 xona | 133 soniyasiga |
| Storage | 20 × 365 × 600 bayt | 4.38 MB yiliga |
| Bandwidth, peak | 3.33 × 2 KB qidiruv javobi; 0.17 × 2 MB rasmlar | qidiruv 6.67 KB/s, rasmlar 333 KB/s |

## To measure later
- 12–14 noyabr uchun 1000 ta qidiruvning p95 qiymati, maqsad ≤ 1 s (S1): P08.
- Har bir qidiruvga bazaga so'rovlar soni (GET /stats): P08.
