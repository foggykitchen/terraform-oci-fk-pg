\set ON_ERROR_STOP on
\conninfo
SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid = pg_backend_pid();
SELECT pg_is_in_recovery() AS in_recovery, current_setting('transaction_read_only') AS read_only;
SELECT marker, written_at, clock_timestamp() - written_at AS marker_age
FROM public.fk_pg_03_probe WHERE marker = :'marker';

-- Abort if the selected endpoint is writable or replication has not caught up.
SELECT pg_is_in_recovery() AND current_setting('transaction_read_only') = 'on'
  AND EXISTS (SELECT 1 FROM public.fk_pg_03_probe WHERE marker = :'marker') AS verified \gset
\if :verified
  \echo Verified the committed marker on a read-only replica.
\else
  DO $$ BEGIN RAISE EXCEPTION 'Wrong role or marker absent'; END $$;
\endif

-- Never commit a probe, even if a concurrent role change allows the write.
BEGIN;
\set ON_ERROR_STOP off
INSERT INTO public.fk_pg_03_probe (marker) VALUES (:'marker' || '-rejected');
\set write_state :SQLSTATE
\set ON_ERROR_STOP on
ROLLBACK;
SELECT :'write_state' AS write_sqlstate, :'write_state' = '25006' AS rejected \gset
\echo Write SQLSTATE :write_sqlstate
\if :rejected
  \echo Read-only write rejection verified.
\else
  DO $$ BEGIN RAISE EXCEPTION 'Expected read-only SQLSTATE 25006'; END $$;
\endif
