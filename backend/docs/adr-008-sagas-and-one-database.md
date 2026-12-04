# ADR-008: mehmonxonaning qaysi ishlari saga, qaysilari bitta baza ichida

## Holat
Qabul qilingan (P12c). ADR-007 ni almashtiradi.

## Kontekst
P12c dan mehmon puli karta kompaniyasida: boshqa kompaniya tizimi, u har olish va qaytarimni darhol commit qiladi va
mehmonxonaning so'rov id si bilan faqat ikki chaqiruvni taklif qiladi. U mehmonxona uchun tranzaksiya ochiq tutmaydi,
shuning uchun ADR-007 ning ikki fazali commit i unga to'g'ri kelmaydi. Step 1 da yana yo'qolgan tasdiq xati ko'rindi:
bron commit bo'lgach ilova o'ldi, xatni qarz qilgan navbat esa faqat xotirada edi.

## Qaror

| Ish | Qayerda hal qilinadi | Qanday |
|---|---|---|
| Xona ikki marta sotilmaydi | Bitta baza ichida | exclusion constraint. Pending bron ham xonani ushlaydi. |
| Bron va uning depoziti | Saga | Ushlash (Pending), olish `c-R<n>`, tasdiqlash; progress `saga_runs` da. |
| Tasdiq xati | Outbox | Tasdiqning o'z tranzaksiyasida qator; relay, broker, email xizmati. |
| Bekor qilish | Bitta baza ichida | Bitta holat o'zgaradi; depozit qaytarilmaydi (ADR-007 qoidasi saqlandi). |
| Maxsus so'rov | Versiya vektorlari | Har mashina uchun bitta hisoblagich; to'qnashuv saqlanadi, soat hal qilmaydi. |

- Sagani ilova boshqaradi (orkestratsiya). Har qadam o'z tizimida darhol commit qiladi, uning holati esa qadamning o'z o'zgarishi
  bilan bitta hotel tranzaksiyasida yoziladi, birinchi yozuv compare-and-set. So'rov id si qadamda bir marta yasaladi va har
  qayta urinishda o'zgarishsiz yuboriladi: karta kompaniyasi ko'rgan id ga o'z yozuvidan javob beradi.
- Keyingi qadam rad etilsa, "bron qilinmadi" deb hal qiladigan tranzaksiya xonani ham qo'yib yuboradi va Idempotency-Key ni
  bo'shatadi. Faqat pul kutadi: qaytarim `r-R<n>`, run `compensated` yoki karta rad etsa `stuck`.
- Hech kim haydamayotgan run (stuck yoki yarim qolgan) bitta so'rov bilan topiladi (in-tray):
  `SELECT * FROM saga_runs WHERE state NOT IN ('done', 'compensated')`. Uni har kuni odam o'qiydi.
- Ilova ishga tushganda, so'rov qabul qilishdan oldin, tugallanmagan har bir run o'z holatidan davom ettiriladi.
- Relay xabarni avval publish qiladi, keyin belgilaydi; email xizmati ko'rilgan xabar id sini o'tkazib yuboradi.
  Xat ikki marta ketishi mumkin faqat yuborilgach yozuv commit bo'lmasa (xizmat to'xtadi yoki baza yiqildi).

## Oqibatlar
- Saga ishlayotganda bron ko'rinib turadigan yarim holatda: bazada Pending va ushlab turilgan. "Xona bo'shmi?" deb so'raydigan
  har bir so'rov Pending ni sanashi kerak: baza uning ma'nosini bilmaydi.
- Mehmon hisobotida hech qachon tasdiqlanmagan bron uchun olish va qaytarim ko'rinishi mumkin.
- Stuck run odam talab qiladi: pul qarz, avtomatik hech narsa to'lamaydi.
- Tiklanish faqat ilova ishga tushganda: u qancha to'xtagan bo'lmasin, karta kompaniyasiga yetib bo'lmagan qaytarim shunga qadar
  kutadi. Haqiqiy orkestrator taymer bilan ham qayta urinardi.
- `outbox` va `emails` jadvallari har bron bilan o'sadi, hech narsa o'chirmaydi. `emails` qatori o'z xabarining har bir
  takrorini yashab o'tishi kerak: erta o'chirilsa, ikkilangan xatlar qaytadi.
- Broker ikkinchi Redis, har xabarda diskka yoziladi: bronning xati unga bog'liq, bronning o'zi emas.
- HOTEL_QUEUE_CAPACITY va HOTEL_WORKERS endi o'qilmaydi: xotiradagi navbat (`QueuedNotificationSender`) ilovaga ulanmaydi,
  kodi va testlari P10 dalili sifatida qoldi. GET /stats da navbat hisoblagichlari yo'q.
- Shartnoma 1.6.0 mijoz ko'radigan narsani o'zgartiradi: bron hali tugamayotganda yuborilgan takror 409 BookingInProgress
  oladi (P11 da kutib 201 olardi); 402, 409 va 503 Cancelled bron qoldiradi; 409 va 503 olish va qaytarim qoldirishi mumkin;
  Cancelled "hech qachon tasdiqlanmagan" ham demak; notificationFailed doim false.

## Rad etilgan
- Karta kompaniyasi bilan ikki fazali commit: u `PREPARE TRANSACTION` ni bilmaydi va bilsa ham mehmonxona qulflarini ushlab turmaydi.
- Xoreografiya qilingan saga (har modul oldingisining hodisasiga javob beradi): "bu bron tugadimi?" degan savolga hech kim
  egalik qilmasdi, mehmonxonaning broni esa nomi va in-trayi bor jarayon.
- Tasdiqni xotiradagi navbatda saqlash: xat faqat jarayon tirik ekan qarz.
- Maxsus so'rovda last-write-wins: soat bir tahrirni saqlab, ikkinchisini indamay tashlaydi.
