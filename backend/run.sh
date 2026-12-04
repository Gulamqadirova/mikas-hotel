#!/bin/sh
# Ilovani .env dagi portlar bilan ishga tushiradi: ./run.sh  (Flutter web uchun: HOTEL_CORS=1 ./run.sh)
set -a
[ -f .env ] && . ./.env
set +a
exec dart run bin/main.dart "$@"
