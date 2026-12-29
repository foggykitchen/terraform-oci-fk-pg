\set ON_ERROR_STOP on
\conninfo
SELECT version(), pg_is_in_recovery(), current_setting('transaction_read_only');
SELECT ssl, version, cipher FROM pg_stat_ssl WHERE pid = pg_backend_pid();

BEGIN;
SET LOCAL statement_timeout = '15s';
CREATE EXTENSION IF NOT EXISTS vector;
CREATE TABLE IF NOT EXISTS public.fk_pg_04_probe (
  marker text PRIMARY KEY,
  written_at timestamptz NOT NULL DEFAULT clock_timestamp()
);
INSERT INTO public.fk_pg_04_probe (marker) VALUES (:'marker') RETURNING marker, written_at;
COMMIT;
SELECT pg_current_wal_lsn() AS writer_lsn;
