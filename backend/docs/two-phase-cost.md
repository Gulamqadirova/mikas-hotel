# Ikki fazali commit nimaga tushadi

`dart run tool/commit_cost.dart` bilan o'lchang: bir xil ish (har bazaga bir qator), har usulda 200 marta, 20 ta isinishdan keyin,
ikkala baza Docker Desktop da bitta noutbukda. Pastdagi qiymatlar kursning **misoli**, o'zingiznikini ___ ga yozing.

| Ishga tushirish | Ketma-ket (median) | Ikki fazali commit (median) | Ikki faza qo'shadi |
|-----|------------------|--------------------------|----------------|
| 1 | 5.2 ms (misol) / ___ | 12.8 ms / ___ | 7.6 ms / ___ |
| 2 | 5.1 ms / ___ | 12.5 ms / ___ | 7.4 ms / ___ |
| 3 | 5.2 ms / ___ | 12.8 ms / ___ | 7.5 ms / ___ |

Nega taxminan ikki yarim baravar: ketma-ket usul diskka ikki marta yozadi (ikki commit). Ikki fazali commit besh marta yozadi:
ikkita PREPARE, qaror qatori, ikkita COMMIT PREPARED, va har biri o'z diskini kutadi.

Raqam nimani ko'rsatmaydi: butun 12.8 ms davomida xona va mehmonning puli qulflangan, oxirgi lahzada emas. Ikki baza turli
shaharlarda bo'lsa, beshala yozuv tarmoqni ham kutardi.
