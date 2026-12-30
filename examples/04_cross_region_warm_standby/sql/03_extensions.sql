\set ON_ERROR_STOP on
SELECT current_setting('oci.admin_enabled_extensions', true) AS enabled;
SELECT extname, extversion FROM pg_extension ORDER BY extname;
SELECT pg_is_in_recovery(), pg_last_wal_replay_lsn(), pg_last_xact_replay_timestamp();
