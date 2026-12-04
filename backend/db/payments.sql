-- Karta kompaniyasining bazasi (P12b da qo'shilgan, P12c dan karta kompaniyasi): boshqa kompaniyaning tizimi.
-- PostgreSQL bu faylni baza birinchi yaratilganda bir marta ishga tushiradi.

-- Har bir mehmonda nima bor. Hech kim o'zida yo'q pulni sarflay olmaydi.
CREATE TABLE accounts (
    guest_email text PRIMARY KEY,
    balance     numeric(10,2) NOT NULL CHECK (balance >= 0),
    -- P12c: yopilgan karta pul olmaydi ham, qaytarmaydi ham.
    closed      boolean NOT NULL DEFAULT false
);

-- P12c: karta kompaniyasining daftari. Har bir chaqiruv mehmonxona yasagan so'rov id si bilan keladi va
-- request_id PRIMARY KEY: ko'rilgan id ikkinchi marta pul olmaydi. kind: charge, declined, refund, void.
CREATE TABLE charges (
    request_id     text PRIMARY KEY,
    reservation_id text NOT NULL,
    guest_email    text NOT NULL,
    kind           text NOT NULL CHECK (kind IN ('charge', 'declined', 'refund', 'void')),
    amount         numeric(10,2) NOT NULL CHECK (amount >= 0)
);

INSERT INTO accounts (guest_email, balance) VALUES
    ('maya@example.com', 500),
    ('omar@example.com', 500),
    ('nora@example.com', 500),
    ('ali@example.com',  100);

-- P10: tool/burst.dart guest1R7@example.com ... guest15R8@example.com sifatida bron qiladi.
-- Ularga ham hisob ochiladi, shunda depozit olinadi va burst bronlari o'tadi.
INSERT INTO accounts (guest_email, balance)
SELECT format('guest%s%s@example.com', night, room), 500
FROM generate_series(1, 15) AS night, unnest(ARRAY['R7', 'R8']) AS room;
