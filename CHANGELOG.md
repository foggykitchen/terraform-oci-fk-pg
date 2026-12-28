# Changelog

## v0.1.0 — Unreleased

- Added one private OCI Database with PostgreSQL system, versioned Vault or sensitive plaintext credentials, storage controls, maintenance, automatic backups and PITR.
- Added optional matching configuration, admin extensions, TLS connection outputs and two private Bastion examples with a manual pgvector test.
- STATIC on 2026-12-28 with OpenTofu 1.11.6 and oracle/oci 9.12.1 and 9.16.0. Each passed formatting, initialization, validation and 23 mocked plans. GitHub Actions awaits a PR.
- No apply/destroy was performed. No tenancy access, secret lookup, live SQL or runtime acceptance. See [verification and open items](docs/validation.md).
