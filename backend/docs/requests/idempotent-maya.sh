#!/bin/bash
# P11: bir xil kalit ikki marta. Ikkala javob bir xil bo'lishi, bitta bron yaratilishi kerak.
BODY='{"guestName":"Maya","guestEmail":"maya@example.com","room":"R7","checkIn":"2026-11-12","checkOut":"2026-11-14"}'
for i in 1 2; do
  curl -s -i -X POST http://localhost:5080/reservations -H 'Content-Type: application/json' -H 'Idempotency-Key: k-7f3a' -d "$BODY"; echo
done
# Bir xil kalit, boshqa xona: 422 IdempotencyKeyReused
curl -s -i -X POST http://localhost:5080/reservations -H 'Content-Type: application/json' -H 'Idempotency-Key: k-7f3a' -d "${BODY/R7/R8}"
