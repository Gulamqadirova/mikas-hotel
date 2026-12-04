# ADR-001: Start the hotel booking app as a modular monolith

Status: Accepted, 2 December 2026

## Context
Bitta kichik jamoa butun ilovani quradi va chiqaradi. Mehmonxonada to'rtta biznes sohasi bor: Rooms, Reservations, Payments va Notifications. Eng muhim ssenariylar: S2 (double booking yo'q) va S3 (xabar xatosi bronni saqlab qoladi). Hozircha hech narsani alohida chiqarish yoki masshtablash kerak emas.

## Decision
To'rtta modulli bitta ilova. Har bir modulda ochiq kontrakt va ichki kod bor. Bron qoidasi Reservations ga tegishli. Arxitektura testlari modullarning bir-birining ichki kodini ishlatishiga yo'l qo'ymaydi.

## Alternatives considered
Payments va Notifications uchun alohida servislar: mustaqil release va masshtablash, lekin tarmoq xatolari, qayta urinishlar, ko'proq deployment va monitoring.

## Consequences
+ Bitta build, bitta deployment, lokal metod chaqiruvlari; S2 bitta joyda tekshiriladi.
- Barcha modullar birga chiqariladi.
- Chegaralar faqat arxitektura testlari ishlayotganda saqlanadi (P06, va CI da P25 dan).

## Revisit when
Modulga o'z release jadvali yoki o'z masshtablash kerak bo'lsa — taxmin bilan emas, o'lchov bilan (L07/P13 bu qarorni haqiqiy sabablar bilan qabul qiladi).
