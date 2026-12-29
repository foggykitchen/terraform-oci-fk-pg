# terraform-oci-fk-pg

Reusable **Terraform/OpenTofu module** for **OCI Database with PostgreSQL**. Part of the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/).

---

## 🎯 Purpose

Create one private OCI Database with PostgreSQL system in an existing subnet. The module sets credentials, optimized storage, backups, point-in-time recovery (PITR) and maintenance. It can also create a PostgreSQL configuration. SQL remains an operator task.

## ✨ Features and Scope

- Attach the private endpoint to an existing subnet and network security groups.
- Reference an existing Vault secret by version or supply a sensitive password.
- Select an existing configuration or manage overrides and administrative extensions.
- Schedule automatic backups, PITR and maintenance independently.
- Export the primary endpoint, CA certificate and a password-free connection URI.

## 📂 Repository Structure

```text
terraform-oci-fk-pg/
├── inputs.tf
├── main.tf
├── outputs.tf
├── versions.tf
├── datasources.tf
├── locals.tf
├── examples/
│   ├── 01_private_postgresql_vault_secret/
│   └── 02_configuration_and_pgvector/
├── tests/oci9.tftest.hcl
├── scripts/oci9_check.py
└── docs/validation.md
```

## 📋 Requirements

OpenTofu or Terraform >= 1.11.0 and `oracle/oci >= 9.12.1, < 10.0.0`. Configure OCI in the calling stack. Local tests use OpenTofu.

## 🚀 Usage

Pin the module to [v0.1.1](https://github.com/foggykitchen/terraform-oci-fk-pg/releases/tag/v0.1.1) and reference an existing versioned Vault secret. The examples in this repository use a relative source so you can test the checked-out code.

```hcl
module "pg" {
  source         = "git::https://github.com/foggykitchen/terraform-oci-fk-pg.git?ref=v0.1.1"
  compartment_id = var.compartment_id
  subnet_id      = var.subnet_id
  nsg_ids        = var.database_nsg_ids
  display_name   = "orders"
  db_version     = "16"
  admin_credentials = {
    username                = "fkadmin"
    password_secret_id      = var.password_secret_id
    password_secret_version = var.password_secret_version
  }
}
```

## 🧩 Examples

See [private access and Vault](examples/01_private_postgresql_vault_secret/) and [configuration and pgvector](examples/02_configuration_and_pgvector/). The [training guide](examples/README.md) compares their goals. Both examples build their own network and use this checkout. External modules use exact tags.

## 📥 Inputs

| Input | Default | Meaning |
|---|---|---|
| `compartment_id` | required | Compartment OCID, including root tenancy |
| `display_name` | required | Nonblank, 1–255 characters |
| `db_version` | required | Major version string 14, 15, 16 or 17 |
| `subnet_id` | required | Existing private IPv4-only subnet OCID |
| `admin_credentials` | required | Username and optional Vault fields below |
| `admin_password` | null | Sensitive plaintext alternative |
| `description` | null | DB system description |
| `nsg_ids` | [] | Existing NSG OCIDs |
| `primary_db_endpoint_private_ip` | null | Optional private address in the subnet |
| `shape` | PostgreSQL.VM.Standard.E5.Flex | Verify regional availability |
| `instance_ocpu_count` | 1 | Whole OCPUs, minimum 1 |
| `instance_memory_size_in_gbs` | 16 | Flex requires whole GB, at least 16 total and 1–64 per OCPU |
| `storage` | {} | Regional by default, optional AD and numeric IOPS |
| `config_id` | null | Existing compatible configuration OCID |
| `configuration` | null | Optional managed configuration |
| `apply_config` | null | RELOAD or RESTART during configuration updates |
| `backup_policy` | DAILY, 02:00 UTC, 7 days | Schedule and retention |
| `pitr_policy` | enabled, 7 days | Recovery window |
| `maintenance_window_start` | null | UTC weekday and time, e.g. SUN 03:00 |
| `freeform_tags`, `defined_tags` | {} each | String maps applied to both managed resources |

See [inputs.tf](inputs.tf) for object types. A shape ending in a numeric OCPU and memory suffix such as `.2.32GB` skips the Flex memory check. Supply matching sizes for fixed shapes. Storage always uses `OCI_OPTIMIZED_STORAGE`. Supply `storage.availability_domain` exactly when `is_regionally_durable = false`. Future cross-region backup copy requires nonregional storage. Optional `iops` is converted to the provider's integer string.

## Credential modes

Choose exactly one mode. Vault mode passes `password_secret_id` and a positive numeric string `password_secret_version` together. The module never fetches secret contents. Change the version explicitly after rotation. See [Oracle IAM policies](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm) and the [example grant](examples/01_private_postgresql_vault_secret/).

For PLAIN_TEXT, supply only `username` in the object and set `admin_password` through a protected channel. **Plaintext persists in state and may appear in saved plans.** Encrypt and restrict access to both. Never commit credentials or local runtime artifacts.

Use a simple ASCII role name, 1–63 letters, digits or underscores, starting with a letter or underscore. The module rejects postgres, pg_ prefixes, public, user, current_user, session_user and current_role case-insensitively. These are conservative local checks. The complete OCI reserved list is UNVERIFIED.

## Configuration and extensions

Omit both configuration inputs for service defaults. Use either `config_id` or `configuration`. The latter accepts optional `display_name`, `description`, string-map `overrides` and list `admin_enabled_extensions`. The managed configuration matches the version, shape, Flex flag, OCPUs and memory. Include at least one override or extension because the provider requires override items.

The list becomes a single comma-joined `oci.admin_enabled_extensions` value. Avoid setting the same key in overrides. OCI accepted `vector,pg_stat_statements` in example 02. Use `vector` for pgvector. Check the [verification table](docs/validation.md) before deployment. An operator must still install each extension in each target database. Review existing preload libraries before changing them.

## Backups, PITR and maintenance

Set `backup_policy.kind` to DAILY, WEEKLY or MONTHLY with `backup_start` in HH:MM UTC. Optional `retention_days` is 1–35. WEEKLY requires only `days_of_the_week` (e.g. ["SUNDAY"]) as its day selector. MONTHLY uses `days_of_the_month` (1–31). Use `{ kind = "NONE" }` alone to disable scheduled backups. Retention and schedule fields then fail validation.

PITR is independent. With `enabled = true`, STANDARD uses `restore_days` (1–35, default 7). With false, NONE omits the window. [PITR](https://docs.oracle.com/en-us/iaas/Content/postgresql/point-time-recovery.htm) retains write-ahead logs and takes periodic backups. Both policies can be specified together. Allow time for the recovery window to appear.

## Networking

Use a private subnet with IPv6 disabled. [Creation fails on IPv6-enabled subnets](https://docs.oracle.com/en-us/iaas/Content/postgresql/create-db.htm). The caller verifies subnet properties. Permit stateful TCP 5432 to the DB NSG from the client NSG, allow matching client egress and check for broader security-list permissions. Use the private DNS name with the service CA and TLS verify-full.

## ForceNew and replacement

Review the plan and prepare recovery before any replacement. This module does not migrate data.

| Change | Effect in [OCI 9.12.1](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_db_system_resource.go) |
|---|---|
| `subnet_id` | Replaces DB system |
| `primary_db_endpoint_private_ip` | Replaces DB system on address change |
| `storage.is_regionally_durable` or `storage.availability_domain` | Replaces DB system |
| `admin_credentials.username` | Replaces DB system |
| `db_version` | Replaces DB system because in-place major upgrades are disabled |
| Override items or configuration sizing | [Configuration replacement](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_configuration_resource.go), created before the old one is removed |

The provider has update paths for credentials, NSGs, sizing, IOPS, policies and configuration association. Changes may interrupt service. It sends `apply_config` on configuration changes or resize, defaulting to RELOAD. Changing that flag alone does not request a restart. Instance count is fixed at 1.

## 📤 Outputs

| Name | Value |
|---|---|
| `db_system_id`, `display_name`, `db_version`, `state` | System identity, major version and lifecycle |
| `admin_username` | Requested administrator |
| `configuration_id` | Managed or passed ID, null for service defaults |
| `primary_endpoint` | Object with fqdn, ip_address and numeric port |
| `ca_certificate` | Service CA from connection details |
| `instance_ids` | List of instance IDs |
| `connection_hint` | Password-free PostgreSQL URI for the postgres database with verify-full |

## ✅ Validation and Costs

**DEPLOYED** for [example 01](examples/01_private_postgresql_vault_secret/README.md) in Frankfurt on 2026-12-29. OpenTofu created 18 resources in about 6 min 29 s. **RUNTIME** checks confirmed PostgreSQL 16.15 over TLS 1.3 with hostname verification from the private client through OCI Bastion. Cleanup removed all 18 managed resources in 6 minutes. OCI retained two PITR backups with seven-day retention.

**RUNTIME** for [example 02](examples/02_configuration_and_pgvector/README.md#sql-verification-through-oci-bastion--2026-12-29) in Frankfurt on 2026-12-29. Both pgvector 0.8.0 smoke tests returned identical cosine distances over TLS 1.3. The second run inserted zero rows. See [verification, costs and live checklist](docs/validation.md). [OCI pricing](https://www.oracle.com/cloud/price-list/) includes service fees, compute, storage, performance units and backups. Retained backups may continue to cost money after deletion. Validate the estimate with the owner before any live work.

## Not in this release

- Read replicas, reader endpoint and autoscaling
- Restore from backup, PITR restore, clones or other source options
- Manual backups and cross-region backup copy
- Customer-managed keys (service applicability UNVERIFIED), Kerberos, ODSP insights, replication configuration and automated major upgrades
- VCN, subnet, NSG or IAM creation in the root module
- SQL execution, extension installation or PostgreSQL provider

## 🆘 Support

See [SUPPORT.md](SUPPORT.md) and the [changelog](CHANGELOG.md). Include sanitized reproduction steps and validation results when reporting an issue.

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**.
See [LICENSE](LICENSE) for details.

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
