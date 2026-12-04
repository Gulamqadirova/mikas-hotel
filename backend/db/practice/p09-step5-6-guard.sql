-- P09 Step 5-6 tajribalari uchun (psql da qo'lda). Step 7 da DROP qilinadi.
CREATE TABLE room_booking_guard (
    room    text PRIMARY KEY,
    version integer NOT NULL DEFAULT 0
);
INSERT INTO room_booking_guard (room) VALUES ('R7'), ('R8');
-- Step 7 oxirida: DROP TABLE room_booking_guard;
