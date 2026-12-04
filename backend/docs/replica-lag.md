# Replica primary dan qancha orqada

O'z kompyuteringizda o'lchang: PostgreSQL 18 Docker da, bitta replica shu mashinada. Pastdagi qiymatlar kurs noutbukidagi
**misol**, o'zingiznikini yozing (qolgan joylarni `___` bilan to'ldiring).

## Step 2: o'lchov

`docker compose exec db psql -U hotel -d hotel` va `db/practice/p12-lag-test.sql` dagi so'rovlar.

| Lahza | replay_lag | bytes_behind |
| --- | --- | --- |
| Hech narsa bo'lmayotgan paytda | 2 ms (misol) / ___ | 0 / ___ |
| 200 000 qator qo'shilgandan darhol keyin | 3 ms (eski) / ___ | 32 102 352 / ___ |
| Bir soniyadan keyin | 92 ms / ___ | 0 / ___ |

Uch burst replica oxirgi qatorni olgunicha: 96, 52 va 105 ms (misol) / ___, ___, ___.

Burstdan darhol keyin `replay_lag` hali oxirgi tinch o'lchovni ko'rsatdi: u replica tasdiqlagan oxirgi o'zgarishning
kechikishi, hali qo'llayotgan o'zgarishniki emas. O'sha paytda halol son — `bytes_behind`.

Demak katta yozuvdan ~100 ms ichida replica ga yuborilgan o'qish uni o'tkazib yuborishi mumkin, bitta bron uchun esa bir-ikki
millisekund ichida ham.

**Katta yozuvdan keyin qaysi ustunga ishonaman:** `bytes_behind`, chunki u ikki pozitsiya orasidagi masofa va hech qachon aldamaydi.

## Step 5: replica to'xtasa

Tajriba 1 (`docker compose stop replica`, odatiy async): ___ (kutilgan: o'qish `Hotel-Read-From: primary` bilan 200, bron 201, bir necha ms).

Tajriba 2 (`synchronous_commit = remote_apply` + replica to'xtadi): ___ (kutilgan: bron javobsiz osilib qoladi, `SyncRep` kutish;
Ali ning broni primary da saqlanadi lekin mehmonga aytilmaydi; replica qaytgach `count = 1`).

Bitta qatorli commit narxi (kurs noutbuki, bir mashinada): kutmasdan 1.5-2.8 ms; diskka yozishni kutish (`on`) 3.0-5.7 ms;
qo'llanishni kutish (`remote_apply`) 3.0-3.7 ms. Ikki shahar orasida kutish har bronga tarmoq aylanishini qo'shadi.
