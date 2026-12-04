# Quality scenarios

## Stakeholders

| Who | What they care about |
|---|---|
| Guest | Bo'sh xonani tez topadi; bronini hech qachon yo'qotmaydi |
| Receptionist | Bitta xonani ikki marta va'da qilmaydi; stolda bekor qila oladi |
| Hotel manager (domain expert) | Qoidalarni biladi; yaqin orada depozit va SMS xohlaydi |
| Development team | Bitta sohani boshqalarini buzmasdan o'zgartira oladi |
| Email/SMS va to'lov provayderlari | Sekin yoki o'chiq bo'lishi mumkin bo'lgan tashqi tizimlar |

## S1 · Performance: bo'sh xonalarni qidirish

| Part | S1 |
|---|---|
| Source | 200 mehmon |
| Stimulus | 12–14 noyabr uchun bo'sh xonalarni qidiradi |
| Environment | Bir daqiqa ichida |
| Artifact | `BookingService.findFreeRooms` (bo'sh xonalar qidiruvi) |
| Response | To'g'ri bo'sh xonalar qaytariladi |
| Measure | p95 javob vaqti ≤ 1 soniya |
| Checked in | P08 (cache), P23 (load test) |

## S2 · Data integrity: bir vaqtda bron

| Part | S2 |
|---|---|
| Source | 100 juft mehmon |
| Stimulus | Bir xil xona va tunlarni bir vaqtda bron qiladi |
| Environment | Bir vaqtda, oddiy ish sharoitida |
| Artifact | `BookingService.reserve` va saqlash (store) |
| Response | Har bir juftlik uchun aynan bitta Confirmed bron |
| Measure | 0 ta double booking |
| Checked in | P09 |

## S3 · Availability: xabar xatosi bronni yo'qotmaydi

| Part | S3 |
|---|---|
| Source | Email provayder |
| Stimulus | Javob berishni to'xtatadi |
| Environment | 10 daqiqa, oddiy bronlar paytida |
| Artifact | `BookingService.reserve` va notification sender |
| Response | Har bir to'g'ri bron Accepted va saqlangan bo'lib qoladi; xato xabar qayd etiladi |
| Measure | 0 ta yo'qolgan bron; har bir xato xabar sanaladi |
| Checked in | P04 (R6 testi, bajarilgan) va P10 |

## S4 · Security: boshqa mehmonning bronini o'qish

| Part | S4 |
|---|---|
| Source | Bitta mehmon |
| Stimulus | Boshqa mehmonning bronini o'qishga 100 marta urinadi |
| Environment | Oddiy ish sharoitida |
| Artifact | Bronni ko'rish (`find`) va kirish nazorati |
| Response | Boshqaning broni ko'rsatilmaydi |
| Measure | Noto'g'ri mehmonga 0 ta bron ko'rsatiladi |
| Checked in | P21 |

## S5 · Modifiability: SMS qo'shish

| Part | S5 |
|---|---|
| Source | Mehmonxona |
| Stimulus | SMS tasdiqlarini qo'shishni xohlaydi |
| Environment | Ishlayotgan ilovada |
| Artifact | `NotificationSender` interfeysi va yangi sender |
| Response | `BookingService` tahrirlanmaydi |
| Measure | Ko'pi bilan 2 ta fayl o'zgaradi |
| Checked in | P04 (SMS sender, bajarilgan) |

## S6 · Sustainability: energiya sarfi

| Part | S6 |
|---|---|
| Source | Jamoa |
| Stimulus | Bir xil 1000 ta qidiruvni o'zgarishdan oldin va keyin ishga tushiradi |
| Environment | Bir xil test muhiti |
| Artifact | Bo'sh xonalar qidiruvi |
| Response | Qidiruvlar to'g'ri yakunlanadi, energiya kamayadi |
| Measure | 1000 ta yakunlangan qidiruvga kamida 20% kam watt-soat |
| Checked in | P08, P24 |

## S7 · Release independence: email o'zgarishi bronlarni qayta ishga tushirmaydi

| Part | S7 |
|---|---|
| Source | Mehmonxonaning marketing jamoasi |
| Stimulus | Tasdiq xatining matnini o'zgartiradi |
| Environment | Har hafta, mehmonlar bron qilib turganda |
| Artifact | Notifications moduli va uni ishlatadigan dastur |
| Response | Yangi xat o'sha kuni ishlaydi; bron API javob berishda davom etadi |
| Measure | Email o'zgarishi uchun bron API ning 0 marta qayta ishga tushishi |
| Checked in | P13 (baholandi), P14 (quriladi) |
