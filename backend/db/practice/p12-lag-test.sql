-- P12 Step 2: docker compose exec db psql -U hotel -d hotel
-- 1. Hech narsa bo'lmayotgan paytda.
SELECT replay_lag, pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS bytes_behind FROM pg_stat_replication;
-- 2. Burst: bitta bayonda ikki yuz ming qator.
CREATE TABLE lag_test (id int, note text);
INSERT INTO lag_test SELECT g, repeat('x', 100) FROM generate_series(1, 200000) g;
-- 3. Darhol, keyin bir soniyadan keyin.
SELECT replay_lag, pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS bytes_behind FROM pg_stat_replication;
SELECT pg_sleep(1);
SELECT replay_lag, pg_wal_lsn_diff(pg_current_wal_lsn(), replay_lsn) AS bytes_behind FROM pg_stat_replication;
DROP TABLE lag_test;
