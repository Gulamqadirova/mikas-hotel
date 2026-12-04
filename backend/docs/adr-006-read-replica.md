# ADR-006: bir lahza eskirgan bo'lishi mumkin o'qishlar replica ga boradi

## Holat
Qabul qilingan (P12)

## Kontekst
Mehmonxona ilovasi har o'qish va yozishni bitta PostgreSQL ga yuboradi. O'qishlar yozuvlardan ancha ko'p: har bronga qidiruvlar
oldin keladi, har bron sahifasi yangilanadi. Birinchisini nusxalaydigan ikkinchi PostgreSQL (replica) o'qishlarni olishi mumkin,
lekin u bir lahzadan keyin nusxalaydi. O'lchov (`docs/replica-lag.md`; kurs noutbukida): hech narsa bo'lmaganda ~2 ms, 200 000
qatorli burstdan keyin ~100 ms gacha. Bron qilib shu lahza ichida yangilagan mehmonga broni yo'q deyiladi.

## Qaror
Yozuvlar va yozuv ichidagi har bir o'qish primary ga boradi: oldindan tekshiruv, idempotency kaliti va INSERT bronning
tranzaksiyasida u yerda ishlaydi.

Bir lahza eskirgan bo'lishi mumkin o'qishlar replica ga:
- `GET /rooms/availability` (cache miss bo'lganda)
- `GET /reservations/{id}`

Hozir yozgan mehmon bundan mustasno. Bron (201) yoki bekor qilish (204) `hotel-wrote-at` cookie sini qo'yadi; undan keyingi
5 soniya shu mijozning o'qishlari primary ga boradi. 5 s o'lchangan eng yomon kechikishdan taxminan ellik baravar katta.

Replica to'xtagan, qayta ishga tushayotgan yoki ulanishni rad etayotgan bo'lsa, o'qish primary da qayta so'raladi. Har bir
o'qish javobi `Hotel-Read-From: primary` yoki `replica` bilan keladi.

Primary bronni tasdiqlashdan oldin replica ni kutmaydi (asinxron replikatsiya).

Dart: `ReadYourWrites` (soat va oyna inyeksiya qilinadi), `ReadWork` (qaysi bazada o'qishni wiring hal qiladi), ikkinchi `Pool`.

## Oqibatlar
Replica 5 soniya ichida yozgan mehmonlardan boshqa hammaning o'qishini oladi. Mehmon o'z bronini va bekor qilishini
yozgan qurilmasida doim ko'radi.

Boshqalar mehmonxonani replica kechikishicha orqada ko'rishi mumkin. Bronlardan keyingi darhol cache miss bo'lgan qidiruv
replica dan, hali bronni olmasdan o'qib, o'sha javobni cache ga qo'yishi mumkin, u yerda 30 soniya turadi. Unga tayanib
bron qilmoqchi bo'lgan mehmonga primary ning exclusion constraint i 409 beradi: xona hech qachon ikki marta sotilmaydi,
unga kech aytiladi. Bu cache dagi javob bron qilgan mehmonga ham yetadi (cookie bilan qidiruv ham avval Redis dan so'raydi).
Bron sahifasi cache lanmaydi, shuning uchun u doim to'g'ri.

Va'da qurilmaga tegishli: noutbukdagi Maya cookie ga ega emas va replica dan o'qiydi, boshqalar kabi.

Besh soniya kelajak haqidagi taxmin: bundan ko'proq orqada qolgan replica (uzoq burst, qayta ishga tushish) va'dani yana buzadi.

Ulanishni qabul qilib hech qachon javob bermaydigan replica (qotib qolgan yoki paketlarni jim tashlaydigan tarmoq orqasida)
aniqlanmaydi. Unga yuborilgan o'qishlar kutadi; P12 timeout qo'shmaydi (L06.1).

Primary yo'qolsa, replica hali olmagan bronlar u bilan birga yo'qoladi: mehmonga ular qilindi deb aytilgan edi. O'qish uchun
replica bronlarni himoya qilmaydi.

## Rad etilgan
Hamma o'qish primary da: to'g'ri, lekin replica hech narsa qilmaydi.

Tasdiqlashdan oldin replica ni kutish (`synchronous_commit = remote_apply`): hech o'qish eskirmaydi, lekin har bron ikkinchi
mashinani kutadi, replica o'chiq paytda esa hech bir bron tasdiqlanmaydi. Step 5 bronning javobsiz osilishini va saqlanib
qolishini, mehmonga aytilmasdan, ko'rsatadi.

Mehmonning oxirgi yozuv pozitsiyasini (LSN) eslab, replica shu pozitsiyagacha yetgandagina undan o'qish: aniq va taxmin
qilinadigan oyna yo'q. Har o'qishda replica ga so'rov va cookie da pozitsiya kerak; besh soniya juda uzun yoki juda qisqa
bo'lsa, shunga arziydi.
