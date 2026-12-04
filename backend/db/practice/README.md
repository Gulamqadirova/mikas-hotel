# Practice tajribalari (psql da qo'lda)

Ilova bu skriptlarni ishlatmaydi: ular practice qadamlarida qo'lda bajariladigan tajribalar. Bazaning yakuniy sxemasi `../init.sql` va `../payments.sql` da.

| Fayl | Practice | Nima qiladi | Qanday ishga tushiriladi |
|---|---|---|---|
| p09-migrate.sql | P09 Step 1, 7 | `reservation_ids` ketma-ketligi, buzilgan qatorlarni topish, exclusion constraint | `docker compose exec -T db psql -U hotel -d hotel < db/practice/p09-migrate.sql` |
| p09-step5-6-guard.sql | P09 Step 5-6 | guard jadval va versiya bilan qulflash tajribasi | psql da qadam-baqadam |
| p11-migrate.sql | P11 | `idempotency_keys` jadvali va 24 soatlik tozalash | `docker compose exec -T db psql -U hotel -d hotel < db/practice/p11-migrate.sql` |
| p12-lag-test.sql | P12 Step 2 | replica kechikishini o'lchash (200 000 qatorlik burst) | primary da psql, keyin replica da |
| p12-sync-experiment.sql | P12 Step 5 | sinxron replikatsiya tajribasi va qaytarish | primary da psql |
| p12b-step2.sql | P12b Step 2 | ikki bazada ketma-ket commit va o'rtada o'lish | ikki psql terminali (db va payments) |
