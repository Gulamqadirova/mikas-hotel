-- P12 Step 5, Tajriba 2: primary da. Har bron replica qo'llaguncha kutadi.
ALTER SYSTEM SET synchronous_standby_names = '*';
ALTER SYSTEM SET synchronous_commit = 'remote_apply';
SELECT pg_reload_conf();
SELECT state, sync_state FROM pg_stat_replication;   -- kutilgan: streaming | sync

-- Qaytarish (P12 shunday qoldiradi): primary kutmaydi.
-- ALTER SYSTEM RESET synchronous_standby_names;
-- ALTER SYSTEM RESET synchronous_commit;
-- SELECT pg_reload_conf();
-- SELECT sync_state FROM pg_stat_replication;       -- kutilgan: async
