# v0.1.0 verification record

2026-12-28 · STATIC · OpenTofu 1.11.6 on darwin_arm64. No OCI profile calls, secret reads, deployment or SQL. No DEPLOYED or RUNTIME evidence. Terraform CLI was not tested.

## Verification results

| Item | Answer | Source | Status |
|---|---|---|---|
| Administrator | OCI fixes the username at creation. PostgreSQL reserves pg_ roles. The module also blocks postgres and common special roles. | [OCI credentials](https://docs.oracle.com/en-us/iaas/Content/postgresql/reset-db-admin-credentials.htm), [PostgreSQL role checks](https://doxygen.postgresql.org/user_8c_source.html) | Complete OCI name rules UNVERIFIED |
| Vault version | Required for VAULT_SECRET despite optional/computed schema. The examples require an existing version. | [Provider docs](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/website/docs/r/psql_db_system.html.markdown), [OCI creation](https://docs.oracle.com/en-us/iaas/Content/postgresql/create-db.htm) | STATIC |
| Vault IAM | Oracle grants the provisioning group read vaults and read secret-family. Implemented as optional IAM in both examples. No separate service principal identified. | [OCI policies](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm) | Group documented, service grant UNVERIFIED |
| Backup and maintenance | HH:MM and SUN 03:00 UTC. Use full weekday names like SUNDAY for weekly backups. | [Provider integration fixtures](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/integrationtest/psql_db_system_test.go) | STATIC |
| PITR alongside backups | Both policies occur together in the provider fixtures. STANDARD retains WAL and periodic backups. Storage and backups are billable. No independent PITR surcharge assumed. | [Fixtures](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/integrationtest/psql_db_system_test.go), [PITR](https://docs.oracle.com/en-us/iaas/Content/postgresql/point-time-recovery.htm), [billing](https://docs.oracle.com/en-us/iaas/Content/postgresql/billing.htm) | STATIC, actual charges UNVERIFIED |
| Extension serialization | Oracle shows a comma list in assignment syntax. The provider separates config_key from overriden_config_value (provider spelling). Send comma-joined names without embedded quotes. | [Configuration API guidance](https://docs.oracle.com/en-us/iaas/Content/postgresql/config-list-create.htm), [provider](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/website/docs/r/psql_configuration.html.markdown) | Commas documented, literal quoting UNVERIFIED |
| pgvector and statistics | Oracle lists pgvector and pg_stat_statements for PG16, both disabled by default, and specifies preloading pg_stat_statements. SQL uses CREATE EXTENSION vector and vector_cosine_ops. | [OCI matrix](https://docs.oracle.com/en-us/iaas/Content/postgresql/extensions.htm), [pgvector](https://github.com/pgvector/pgvector) | STATIC, exact OCI override tokens and preload acceptance UNVERIFIED |
| Lifecycle | DB replacement fields are listed in the [README](../README.md#forcenew-and-replacement). Version changes use custom diff. Configuration overrides replace the configuration. | [DB source](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_db_system_resource.go), [configuration source](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_configuration_resource.go) | STATIC |
| Private networking | IPv6-enabled subnet creation fails for this service. The examples use IPv4 only. | [OCI creation](https://docs.oracle.com/en-us/iaas/Content/postgresql/create-db.htm) | STATIC |

## Implementation choices

FoggyKitchen MCP returned the OCI database skill v0.1.7. Catalog tags checked on 2026-12-28 for the terraform-oci-fk repositories:

| Version | Modules |
|---|---|
| v0.3.0 | vcn, compute, vault |
| v0.2.0 | nsg, compartment, bastion-service, policy |
| v0.2.1 | basedb |
| v2.0.1 | heatwave |

The example roots use local relative sources for this unpublished module and a shared network. The external sources pin the catalog tags. Existing compartment and secret inputs avoid creating IAM compartments or handling secret contents. [Vault v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vault/blob/v0.3.0/main.tf) creates a vault unconditionally. BaseDB example 01 uses a public jump VM, so these examples follow the private approach in [BaseDB 04](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/v0.2.1/examples/04_single_primary_with_cmk) with a dedicated Bastion subnet. No timeouts input in either template.

No public input or output was renamed. The connection data source lives in a child module to test the lookup separately with a known ID. The default root test also checks all forwarded outputs. The provider requires override items, so avoid an empty configuration. Flex shape and size combinations, default configuration compatibility and empty overrides require service verification. Retention with NONE is rejected. PITR without an explicit enabled window defaults to seven days. The provider marks password_type sensitive, so tests compare it without displaying credentials.

## Reproduce local checks

From the repository root, with access to public Git and provider downloads during init:

```sh
set -e
for d in . examples/0*; do
  tofu -chdir="$d" fmt -check -recursive
  tofu -chdir="$d" init -backend=false
  tofu -chdir="$d" validate
  tofu -chdir="$d" test
  python3 scripts/oci9_check.py --root "$d"
done
```

| Root | Direct 9.16.0 | Isolated 9.12.1 |
|---|---|---|
| Module | 21 passed, 0 failed | 21 passed, 0 failed |
| Example 01 | 1 passed, 0 failed | 1 passed, 0 failed |
| Example 02 | 1 passed, 0 failed | 1 passed, 0 failed |

Formatting, initialization and validation succeeded at both versions. All tests are mocked plans. Early fixture failures involved incomplete nested mock objects, a deferred connection lookup and a generated subnet ID. The final tests supply typed fixtures and explicit mock connection data. GitHub Actions awaits a PR.

## Cost estimate for example 02

**Estimate only, USD public PAYG rates retrieved 2026-12-28** from the [Oracle price list](https://www.oracle.com/cloud/price-list/) via the [public product feed](https://apexapps.oracle.com/pls/apex/cetools/api/v1/products/?currencyCode=USD). Validate regional terms and available shapes with the owner. Assumes one DB and one client for the same number of billable hours.

| Component | Calculation in USD per hour |
|---|---|
| PostgreSQL x86 B99060 | 1 × 0.098 |
| E5 B97384 and B97385 | 0.030 + 16 × 0.002 |
| E4 client B93113 and B93114 | 0.025 + 8 × 0.0015 |
| Illustrative 50 GB optimized storage B99062 | 50 × 0.072 / 730 |
| Illustrative 50 GB boot volume with 10 VPUs/GB B91961 and B91962 | 50 × (0.0255 + 10 × 0.0017) / 730 |

Approximate subtotal **$0.205/hour or $0.20–$0.61 for 1–3 hours** using unrounded rates. Storage figures are assumptions, not configured capacities. Excludes DB performance units, WAL and backup usage or retention, transfer, existing Vault/key costs, taxes, discounts and extra provisioning or cleanup time. This is not a spending cap. [Billing](https://docs.oracle.com/en-us/iaas/Content/postgresql/billing.htm) includes DELETING through completion.

## Live validation plan — pending

Use example 02 in eu-frankfurt-1. Before **each** operation below, including each read and cleanup, state the expected incremental cost and ongoing spend, then obtain a separate owner GO. Never capture credentials, real identifiers, plans or state in the report.

1. Refresh pricing and obtain approval for the 1–3 hour estimate. Confirm an existing secret version, permissions and a disposable target without fetching the secret.
2. Separately approve [shape listing](https://docs.oracle.com/en-us/iaas/tools/oci-cli/latest/oci_cli_docs/cmdref/psql/shape-summary/list-shapes.html) and [default configuration listing](https://docs.oracle.com/en-us/iaas/tools/oci-cli/latest/oci_cli_docs/cmdref/psql/default-configuration-collection/list-default-configurations.html). Use `oci psql shape-summary list-shapes` and `oci psql default-configuration-collection list-default-configurations --db-version 16` with the target region and compartment. Check E5 Flex 1/16, configuration shape semantics and allowed override values.
3. Review the live plan privately. After separate approval, apply and record time to availability. Expect OCI lifecycle ACTIVE (the provider's ready state). Verify Vault access and private endpoints.
4. Run a second plan with `-detailed-exitcode`. Expect 0. Investigate configuration, time or policy drift before proceeding.
5. Follow [Bastion instructions](../examples/01_private_postgresql_vault_secret/). Verify TLS with the CA, then run `SELECT version();`.
6. Follow [extension checks](../examples/02_configuration_and_pgvector/) and confirm exact identifiers, quoting and preload contents. Run the manual SQL twice with approval, recording IDs 1, 2, 3 and distances.
7. Optionally use [oci psql backup-collection list-backups](https://docs.oracle.com/en-us/iaas/tools/oci-cli/latest/oci_cli_docs/cmdref/psql/backup-collection/list-backups.html) if a scheduled backup ran. Avoid extending the run without repricing.
8. Check `oci_psql_db_system_pitr_detail` for `pitr_state` and a populated `recovery_time_windows` using an approved read-only check. Record a pending window if too early.
9. Terminate sessions and obtain destroy approval. Inventory the DB, configuration, client, volumes, gateways, Bastion, policies, NSGs, VNICs and residual backups. Record retention, final billing status and any separate cleanup needed.

For each stage record date, evidence level (STATIC, DEPLOYED or RUNTIME), region, versions, elapsed time, sanitized result, failures and deviations. Release remains subject to review, PR checks, merge and a new v0.1.0 tag on main. Never move an existing tag.
