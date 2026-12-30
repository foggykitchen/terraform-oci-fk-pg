# Changelog

## v0.2.0 — 2026-12-30

- Added multi-node plans, optional per-node details, reader routing and instance identity outputs.
- Added warm standby creation, primary RPO settings and role and replication outputs. Role changes remain manual.
- Added private [HA](examples/03_same_region_ha_replicas/) and [warm standby](examples/04_cross_region_warm_standby/) labs with diagrams, SQL probes, recovery runbooks and cleanup inventories.
- Extended the OCI compatibility workflow to both examples. [Example 03](examples/03_same_region_ha_replicas/) reached RUNTIME validation with TLS SQL probes, controlled failover and a clean plan after state refresh. Example 04 reached RUNTIME validation for cross-region SQL replication, read-only enforcement and pgvector. The planned A-to-B switchover and reverse SQL replication passed. Switchback restored the original roles and the normal plan returned 0. Disaster promotion remains untested.

## v0.1.1 — 2026-12-29

- Documented all 21 root inputs and 10 outputs, including defaults, units and replacement behavior.
- Added a CI check for missing or blank root input and output descriptions.
- Documentation only, with no resource or plan changes.

## [v0.1.0](https://github.com/foggykitchen/terraform-oci-fk-pg/releases/tag/v0.1.0) — 2026-12-29

- Added one private OCI Database with PostgreSQL system, versioned Vault or sensitive plaintext credentials, storage controls, maintenance, automatic backups and PITR.
- Added optional matching configuration, admin extensions, TLS connection outputs and two private Bastion examples with a manual pgvector test.
- Both examples generate an RSA-4096 SSH key with hashicorp/tls by default and accept an existing public key. Generated private keys persist in state.
- STATIC on 2026-12-28 with OpenTofu 1.11.6 and oracle/oci 9.12.1 and 9.16.0. Each passed formatting, initialization, validation and 25 mocked plans. GitHub Actions runs the OCI 9.12.1 checks on pushes and pull requests.
- DEPLOYED example 01 on 2026-12-29 in eu-frankfurt-1 with a separately provisioned Vault secret. OpenTofu created 18 resources in about 6 min 29 s. PostgreSQL 16 reached ACTIVE. RUNTIME checks passed through Bastion with psql and TLS verify-full. Destroy removed all 18 managed resources in 6 min 00 s. Two PITR backups remained active with seven-day retention. See [verification and open items](docs/validation.md).
- Fixed Flex configuration creation by using the VM shape name and zero configuration sizes. The DB system retains its PostgreSQL shape and requested capacity.
- Verified example 02 in Frankfurt on 2026-12-29. PostgreSQL 16.15 accepted `vector,pg_stat_statements`. Two SQL runs through Bastion confirmed pgvector 0.8.0, a valid HNSW index and reproducible cosine distances. OpenTofu destroyed all 20 managed resources in 3m 48s. See the [screenshots and terminal results](examples/02_configuration_and_pgvector/README.md).
