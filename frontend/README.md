# Mikas Hotel: frontend (Flutter)

Butun O'zbekiston bo'ylab mehmonxona bron qilish ilovasi: qora-qizil gradient (yorug' va tungi), rasmlar, xarita, restoranlar, karta bilan depozit va bronni boshqarish. 4 tilda (o'zbek, ingliz, rus, koreys) va 4 valyutada (so'm, dollar, rubl, von). Backend (`../backend`, `http://localhost:5080`) ga faqat HTTP orqali ulanadi.

## Ishga tushirish
Avval backend: `cd ../backend && docker compose up -d --wait && HOTEL_CORS=1 ./run.sh`

```
cd frontend
flutter create . --platforms=web,macos,android,ios   # bir marta: platforma papkalari
flutter pub get
flutter analyze
flutter test
flutter run -d chrome          # yoki: flutter run -d macos
```

| Qayerda | Qanday |
|---|---|
| Chrome (web) | backend `HOTEL_CORS=1 ./run.sh` bilan ishlashi kerak |
| macOS ilovasi | `macos/Runner/DebugProfile.entitlements` va `Release.entitlements` ga `com.apple.security.network.client` = `true` qo'shing |
| Android emulyator | o'zi `http://10.0.2.2:5080` ga ulanadi |
| Haqiqiy telefon | backend: `HOTEL_HOST=0.0.0.0 ./run.sh`; ilova: `flutter run --dart-define=HOTEL_API=http://<kompyuter-IP>:5080` |

## Til, valyuta va mavzu
- **4 til:** yuqori paneldagi til tugmasidan o'zbek, ingliz, rus, koreys tanlanadi. Butun matn (ekranlar, hudud/shahar/turkum/qulaylik nomlari, xatolar, sanalar) lug'atdan tarjima qilinadi (`lib/l10n/strings.dart` — har kalit 4 tilda).
- **Valyuta tilga bog'liq:** narx backend da EUR da keladi, ilova tanlangan tilning valyutasida ko'rsatadi — o'zbekcha **so'm**, inglizcha **$**, ruscha **₽**, koreyscha **₩**. Kurslar `lib/core/currency.dart` da sozlanadi (taxminiy; to'lov baribir backend da EUR da yechiladi). So'm mingtagacha yaxlitlanadi va probel bilan ajratiladi: `2 145 000 so'm`.
- **Mavzu:** yuqori paneldagi mavzu tugmasidan **tizim / yorug' / tungi** tanlanadi. Ranglar `ThemeExtension` (`AppColors`) orqali berilgani uchun barcha ekranlar bir vaqtda o'zgaradi (`context.colors`).

Tanlovlar `AppSettings` (ChangeNotifier) da turadi va `AppScope` (InheritedNotifier) orqali butun ilovaga tarqaladi.

## Ekranlar
- **Bosh sahifa:** rasmli hero va qidiruv paneli (hudud, sanalar, kattalar va bolalar), turkumlar (shahar, meros, chang'i, plyaj, tabiat), mashhur yo'nalishlar, mehmonxonalar va restoranlar.
- **Natijalar:** tanlangan sanalarda bo'sh va mehmonlar soniga mos mehmonxonalar; saralash (tavsiya, narx, reyting), yulduz va narx filtri, **xaritaga o'tish** tugmasi. Kompyuterda yon panel, telefonda pastki varaq.
- **Xarita (OpenStreetMap):** butun mamlakat bo'ylab mehmonxonalar narx belgisi bilan, restoranlar nuqta bilan; qatlamlarni yoqib-o'chirish, belgini bosib mehmonxonani ochish. Paketga bog'liq emas — plitkalar to'g'ridan-to'g'ri CARTO dan, mavzuga mos (yorug'/tungi).
- **Mehmonxona sahifasi:** galereya, tavsif (tanlangan tilda), qulayliklar, kirish/chiqish vaqti, **ichida xarita** (mehmonxona + yaqin restoranlar), va **band/topshirilgan xonalar** ko'rsatkichlari (bugun band, oxirgi 24 soatdagi bronlar, oxirgi bron vaqti).
- **Xona sahifasi:** galereya, maydon, karavot, sig'im, qulayliklar, qoidalar, narx hisobi (jami, hozir to'lanadigan depozit, mehmonxonada to'lanadigan qism). "Bron qilish" bosilganda mavjudlik yana tekshiriladi.
- **Rasmiylashtirish:** ism, email, telefon, kelish vaqti, maxsus so'rov; karta (Luhn, Visa/Mastercard/Humo/Uzcard), egasi, muddati, CVC; shartlarga rozilik. `Idempotency-Key` bir marta yasaladi: tugma ikki marta bosilsa ham bitta bron bo'ladi.
- **Tasdiq:** bron raqami (nusxalash), to'langan depozit va karta oxirgi 4 raqami, qolgan summa.
- **Restoranlar:** butun mamlakat bo'ylab restoranlar, hudud bo'yicha filtr, oshxona va narx darajasi.
- **Mening bronlarim / Bronni boshqarish:** email bo'yicha hamma bronlar (bosqichi bilan: kutilmoqda, kelgusi, davom etmoqda, tugagan, bekor); boshqarish sahifasida maxsus so'rovni o'zgartirish (versiya vektori bilan, eskirsa qayta yuklaydi) va bekor qilish.

## To'lov haqida
Depozit (tuniga 120 EUR) backend dagi karta kompaniyasi orqali yechiladi: yangi mehmonga birinchi to'lovda limitli hisob ochiladi. Bu **simulyatsiya**: karta raqami faqat ilovada tekshiriladi va serverga yuborilmaydi. Haqiqiy pul olish uchun to'lov provayderi (Payme, Click, Stripe) `CardCompany` kontrakti orqasiga ulanadi.

## Tuzilma
```
lib/
  main.dart                 ilova, yorug'/tungi mavzu, locale, AppScope
  core/api.dart             HTTP klient: katalog, mavjudlik, bron (qayta urinish), bronlar, bekor qilish, maxsus so'rov
  core/models.dart          Hotel (+ band/topshirilgan), Room, Restaurant, Offer, Catalog, Reservation (bosqichlar)
  core/settings.dart        AppLang (uz/en/ru/ko) va ThemeMode — AppSettings (ChangeNotifier)
  core/currency.dart        so'm / $ / ₽ / ₩ — EUR dan o'girish va formatlash
  core/payment_card.dart    karta tekshiruvi (Luhn, brend) va formatlash
  core/search_query.dart    qidiruv va narx hisobi (depozit / mehmonxonada)
  core/theme.dart           Brand ranglari, AppColors ThemeExtension (yorug' + tungi), context.colors
  l10n/strings.dart         4 tildagi lug'at (har kalit [uz, en, ru, ko])
  l10n/l10n.dart            tarjima, sana, valyuta, lug'at yordamchilari (context.t, context.money, ...)
  widgets/                  search_panel, cards, osm_map (OpenStreetMap), page (til/mavzu almashtirgich), common
  screens/                  bosh sahifa, natijalar, mehmonxona, xona, rasmiylashtirish, tasdiq,
                            mening bronlarim, bronni boshqarish, xarita, restoranlar
test/core_test.dart         valyuta, karta, narx, modellar va i18n testlari
```

Rasmlar [Unsplash](https://unsplash.com) dan (bepul foydalanish litsenziyasi) va ilova ishlayotganda internetdan yuklanadi; internet bo'lmasa o'rniga brend fon ko'rsatiladi. Xarita plitkalari [CARTO](https://carto.com/) / OpenStreetMap dan.
