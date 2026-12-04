# ADR-004: Tasdiq emaillarini chegaralangan navbatdan yuborish

- Holat: almashtirilgan: ADR-008 (P12c, xotiradagi navbat o'rniga outbox). Qabul qilingan edi (P10).
- Sana: 2026-12-02
- Almashtiradi: hech narsani. ADR-003 (bron qoidasi bazada) ni kengaytiradi.

## Kontekst

Tasdiq emailini bron so'rovi ichida yuborish 4 ms lik bronni bir soniyaga aylantirdi (`docs/queue-trace.md`). Mehmon
pochta serverini bekorga kutadi: reservation commit bo'lgan zahoti xona uniki, email esa 201 javobi allaqachon aytgan
narsani takrorlaydi.

Uni so'rovdan chiqarish uchun joy kerak, birinchi javob esa chegarasiz navbat, u sekin so'rovni cheksiz xotira oqishiga
almashtiradi. O'ttizta bronlik burst xotirada 29 ta ish qoldirdi; o'ttiz mingtalik burst o'ttiz mingtasini qoldirardi
va jarayon bronlarni ham o'zi bilan olib o'lardi.

## Qaror

Tasdiqlarni **chegaralangan xotiradagi navbat** orqali, fon ishchisi bilan yuboramiz.

- Navbat 10 ta ishni sig'diradi, ishchi 1 ta (`HOTEL_QUEUE_CAPACITY`, `HOTEL_WORKERS`).
- Navbat to'lganda ish kutilmaydi, **rad etiladi va sanaladi**. Bron baribir muvaffaqiyatli: tasdiq bron emas.
- To'rt hisoblagich `GET /stats` da: accepted, rejected, completed, queued. Havoda ish bo'lmaganda `accepted = completed + queued`.
- Ilova to'xtatilganda ishchi to'xtashdan oldin navbat bo'shatiladi (drain).

Konkurrentlik modeli: **bitta chegaralangan navbat va ishchi**, chegarasi bor eng oddiy narsa. Quyidagi muqobillar
hammasi o'rinli va hammasi kattaroq. Dart da navbat va ishchi bitta isolate'ning `Future` lari, shuning uchun
hisoblagichlarga qulf kerak emas.

## Ko'rib chiqilgan muqobillar

**Navbatsiz, so'rov ichida yuborish.** Eng oddiy, va o'lchov allaqachon rad etdi: har mehmon bir soniya kutadi va pochta
serveri uzilishi bron uzilishiga aylanadi.

**Chegarasiz navbat.** Chegaralidan bir satr qisqa va "iste'molchi ishlab chiqaruvchidan yetarlicha uzoq sekin bo'lsa nima
bo'ladi" ga javobi yo'q. Javob doim bir xil: jarayon o'lguncha xotira o'sadi. Rad etildi: chegarasiz navbatda chegara mashina
bo'lib qoladi, uni tasodifan tanlaymiz.

**Har xona uchun aktor.** Har xonaga bitta mailbox, xabarlar birma-bir. Bu bron qoidasini ham bepul bergan bo'lardi.
Rad etildi: u bron qoidasini bazadan chiqaradi (ADR-003 aynan shuni rad etgan) va email yuborish uchun juda katta o'zgarish.

**Reaktiv pipeline.** Back-pressure protokolga o'rnatilgan va ko'p bosqichda yaxshi tuzilgan. Hozircha rad etildi: bizda bitta
bosqich, kutubxona va operatorlar bitta email uchun juda og'ir.

**Fork-join / parallel streamlar.** Noto'g'ri shakl. Fork-join bitta ishni mustaqil bo'laklarga bo'lib hammasini kutadi;
email yuborish bronning bo'lagi emas va uni hech kim kutmaydi.

**Structured concurrency.** So'rov egalik qiladigan ish uchun to'g'ri standart, chunki vazifa uni boshlagan doiradan uzoqroq
yashay olmaydi. Aynan shu sababli mos kelmaydi: email so'rovdan uzoqroq yashashi kerak.

**Software transactional memory.** Boshqa muammoni hal qiladi: xotiradagi o'zgarishlarni qulfsiz birlashtirish. Bu yerda
birlashtiriladigan umumiy holat yo'q, navbat yagona umumiy narsa va u allaqachon xavfsiz.

## Oqibatlar

- Bron endi millisekundlarda javob beradi va pochta serveri ishlashiga bog'liq emas.
- Burstda ba'zi mehmonlar xona oladi, email olmaydi. Bu endi sanalgan, ko'rinadigan son (`notificationsRejected`), jim kechikish emas.
- Hisoblagichlar monitoring: oddiy ishlashda nol bo'lmagan `rejected` chegara yoki ishchi soni noto'g'riligini bildiradi.
- Navbat xotirada. Odobli to'xtatish uni bo'shatadi; `kill -9` yo'qotadi va nima yo'qolgani hech qayerda yozilmaydi.
- Bron va tasdiq endi alohida muvaffaqiyat/muvaffaqiyatsizlikka ega: birinchi oqibat shunga tayanadi va to'rtinchisini ko'tarib bo'ladigan qiladi.

## Qachon qayta ko'rish kerak

- Yo'qolgan tasdiq endi qabul qilinmasa: transactional outbox, P17.
- `notificationsRejected` muntazam nol dan yuqori bo'lsa: chegara, ishchi soni yoki sender noto'g'ri va hisoblagich qaysi ekanini aytadi.
- Ikkinchi turdagi fon ishi paydo bo'lsa: qo'lda yozilgan ishchili ikki navbat haqiqiy job runner o'z yechimimizni
  saqlashdan arzonroq bo'ladigan nuqta.
