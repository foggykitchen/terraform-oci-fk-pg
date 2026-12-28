# 02 · PostgreSQL configuration and pgvector

This standalone stack repeats [example 01](../01_private_postgresql_vault_secret/) using the same private network pattern, existing compartment, IAM options and versioned secret. Deploy only one stack for validation. Follow 01's prerequisites, Bastion tunnel, TLS and cleanup instructions from this directory. Costs are unverified and require owner validation. Follow the [approval checklist](../../docs/validation.md).

## Three steps to vector search

1. **OCI configuration.** The module supplies `pgvector,pg_stat_statements` as the admin list and sets `shared_preload_libraries` to `pg_stat_statements`. [Oracle's extension matrix](https://docs.oracle.com/en-us/iaas/Content/postgresql/extensions.htm) lists both and the preload requirement. Verify accepted identifiers, quoting, preload contents and any restart requirement in the target service. Never overwrite required preload entries on an existing system.
2. **Database installation.** Through the approved Bastion session, check `SHOW oci.admin_enabled_extensions;` and `SHOW shared_preload_libraries;`. Inspect `SELECT name, installed_version FROM pg_available_extensions WHERE name IN ('vector','pg_stat_statements');`. The [smoke file](sql/01_pgvector_smoke.sql) installs the SQL extension named `vector` in the selected database. Statistics installation is optional and separate.
3. **Application use.** The test stores three-dimensional embeddings, builds an HNSW cosine index and orders by cosine distance. Expect IDs 1, 2, 3 with distances about 0, 0.2929 and 1. A tiny table may use a sequential scan.

## Manual smoke test

With the tunnel open, copy the file from this directory:

```sh
scp -P 2222 -i "$SSH_KEY" sql/01_pgvector_smoke.sql opc@127.0.0.1:01_pgvector_smoke.sql
```

On the client, with the CA and PG environment from example 01, run only after SQL approval in a disposable database:

```sh
psql -W "sslmode=verify-full sslrootcert=ca.pem" -v ON_ERROR_STOP=1 -f 01_pgvector_smoke.sql
```

Repeat to verify idempotence. Existing rows with matching IDs remain unchanged. The table and index persist until removed or the test system is destroyed. Configuration edits can replace the configuration and interrupt connections. See the [replacement table](../../README.md#forcenew-and-replacement).
