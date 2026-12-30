# OCI Database with PostgreSQL - Terraform/OpenTofu - Training Examples

These examples belong to the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Each directory is an independent deployment of **terraform-oci-fk-pg** with its own VCN, security rules, Bastion, private client and PostgreSQL system.

---

## Training examples

| Example | Title | Key Topics |
|:-------:|:------|:-----------|
| 01 | [**Private PostgreSQL with Vault**](01_private_postgresql_vault_secret/README.md) | Versioned credentials, private networking, Bastion access and TLS |
| 02 | [**Configuration and pgvector**](02_configuration_and_pgvector/README.md) | Managed configuration, extension enablement, HNSW and cosine distance |
| 03 | [**Same-region HA**](03_same_region_ha_replicas/) | Shared storage, reader endpoint and manual node failover drill |
| 04 | [**Cross-region warm standby**](04_cross_region_warm_standby/) | Asynchronous WAL, RPO, planned switchover and manual DR |

Example 03 includes [measured failover and SQL results](03_same_region_ha_replicas/README.md#observed-failover) and a [state refresh walkthrough](03_same_region_ha_replicas/README.md#reconciling-state-after-failover). Example 04 deployed in 32m 59s and verified [cross-region replication and pgvector](04_cross_region_warm_standby/README.md#observed-sql-results). The [planned switchover](04_cross_region_warm_standby/README.md#observed-switchover) succeeded. The [switchback](04_cross_region_warm_standby/README.md#observed-switchback) restored the original roles. Standalone promotion and replica rebuild are documented but untested.

## Before You Start

Use OpenTofu 1.11 or later and OCI provider 9.12.1 or later within major version 9. For live use, prepare an existing compartment, a versioned Vault secret and a trusted public IPv4 /32. All examples generate an SSH key pair with the TLS provider by default. Generated private keys persist in state. Set `ssh_public_key` to use your own key pair. Review the [cost estimate and approvals](../docs/validation.md). Run one lab at a time. Review the [HA and DR estimates](../docs/design/ha-dr-v0.2.0.md) before provisioning.

## How to Use

Choose one example. Start at the repository root and change into its directory.

```sh
cd examples/01_private_postgresql_vault_secret
```

## Offline Validation

Initialization downloads the pinned modules and provider. The tests use mocked plans without an OCI profile.

```sh
tofu init -backend=false
tofu validate
tofu test
```

## Design Principles

Each directory declares the network, NSGs, Bastion, Compute, IAM and PostgreSQL modules. Example 04 reuses its own regional site module twice. External sources use exact tags. The PostgreSQL source points to the repository root. Example 02 includes its own connection instructions and manual SQL exercise.

## Cleanup

Follow the selected example's cleanup steps in its own directory. Verify residual backups and charges. The existing compartment and Vault secret remain under their original ownership.

## Related Resources

- [FoggyKitchen OCI PostgreSQL module](../README.md)
- [FoggyKitchen OCI Vault module](https://github.com/foggykitchen/terraform-oci-fk-vault)
- [FoggyKitchen OCI Bastion Service module](https://github.com/foggykitchen/terraform-oci-fk-bastion-service)
- [Support policy](../SUPPORT.md)

---

## License

Licensed under the **Universal Permissive License (UPL), Version 1.0**.
See [LICENSE](../LICENSE) for details.

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
