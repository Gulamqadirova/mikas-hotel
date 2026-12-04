-- P12b Step 2: ikki psql terminali, bittadan baza.
--   Terminal 2: docker compose exec db psql -U hotel -d hotel
--   Terminal 3: docker compose exec payments psql -U hotel -d payments

-- ===== A qism: ketma-ket, ilova ikki commit orasida o'ladi =====
-- Terminal 2 (hotel):
BEGIN;
INSERT INTO reservations VALUES ('R901', 'Omar', 'omar@example.com', 'R8', '2026-12-24', '2026-12-25', 'Confirmed');
-- Terminal 3 (payments):
BEGIN;
UPDATE accounts SET balance = balance - 120 WHERE guest_email = 'omar@example.com' AND balance >= 120;
INSERT INTO charges VALUES ('c-R901', 'R901', 'omar@example.com', 'charge', 120);  -- P12b da: payments jadvali; yakuniy sxemada charges
-- Terminal 2: COMMIT;
-- Terminal 3: \q   (COMMIT dan oldin chiqing: ilova o'ldi)
-- Tekshiruv: R901 hotelda bor, to'lov yo'q, Omarda 500.00. Qo'lda tuzatish: DELETE FROM reservations WHERE id = 'R901';

-- ===== B qism: avval va'dalar =====
-- Terminal 2 (hotel):
BEGIN;
INSERT INTO reservations VALUES ('R902', 'Omar', 'omar@example.com', 'R8', '2026-12-24', '2026-12-25', 'Confirmed');
PREPARE TRANSACTION 'booking-R902';
-- Terminal 3 (payments):
BEGIN;
UPDATE accounts SET balance = balance - 120 WHERE guest_email = 'omar@example.com' AND balance >= 120;
INSERT INTO charges VALUES ('c-R902', 'R902', 'omar@example.com', 'charge', 120);  -- P12b da: payments jadvali; yakuniy sxemada charges
PREPARE TRANSACTION 'payment-R902';
-- Ikkala terminaldan \q, so'ng ikkalasini qayta oching. Va'dalar turibdi:
--   SELECT gid FROM pg_prepared_xacts;
-- Terminal 2: qaror birinchi, keyin buyruq
INSERT INTO decisions (reservation_id, decision) VALUES ('R902', 'commit');
COMMIT PREPARED 'booking-R902';
-- Terminal 3:
COMMIT PREPARED 'payment-R902';
