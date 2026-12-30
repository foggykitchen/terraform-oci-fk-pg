# PostgreSQL module verification record

2026-12-28 · STATIC · OpenTofu 1.11.6 on darwin_arm64. The mocked checks use no OCI profile. Examples 01 and 02 reached DEPLOYED and RUNTIME on 2026-12-29. Terraform CLI was not tested.

## HA and DR verification · 2026-12-29

**STATIC** · OpenTofu 1.11.6. Formatting, isolated initialization without a backend, validation and mocked tests passed with oracle/oci 9.12.1 and 9.16.0. Each version passed 43 root tests and 3, 3, 2 and 2 tests for examples 01 through 04 respectively.

For both a clean v0.1.1 archive and this branch, run `tofu test -verbose -json` with 9.12.1 in the three existing roots. Filter test_plan events from oci9.tftest.hcl. Key by run name and compare arrays containing planned_values.root_module, resource_changes and output_changes restricted to the baseline keys. Direct equality passed. SHA-256 prefixes use compact sorted-key JSON. New outputs, configuration metadata and timestamps are outside this comparison.

| Root | Plans | v0.1.1 | HA/DR |
|---|---:|---|---|
| Module | 21 | 129c84839f1f6d72 | 129c84839f1f6d72 |
| 01 | 3 | 862ce37f576b10c9 | 862ce37f576b10c9 |
| 02 | 3 | 6d8fda511f0148fa | 6d8fda511f0148fa |

### Example 03 · 2026-12-30 · RUNTIME

[Example 03](../examples/03_same_region_ha_replicas/) deployed 18 resources in 7m 55s with OpenTofu 1.11.6 and OCI 9.16.0. The second plan returned 0. TLS checks verified marker visibility and SQLSTATE 25006 on the reader. A controlled AD-2 to AD-1 failover preserved the marker. The first confirmed write arrived about 22.6 seconds after invocation. The reader intermittently refused connections before 12 consecutive successful reads. A plan returned 2 for role outputs. After refresh-only reconciliation, the final plan returned 0. The ACTIVE PITR window spanned the drill. No restore was attempted.

[Cleanup](../examples/03_same_region_ha_replicas/README.md#cleanup-results) took 6m 01s for all 18 resources. State was empty. OCI retained two 1 GB PITR backups with estimated expiry on 2027-01-06. Actual expiry and charges remain unverified.

### Example 04 · 2026-12-30 · RUNTIME

[Example 04](../examples/04_cross_region_warm_standby/README.md#deployment-checks) created 37 resources in 32m 59s. The source took 5m 10s and the standby took 27m 38s. OCI confirmed both ACTIVE with the expected roles and source link. The second plan took 7s and returned 2 for the stale primary role output. All 37 resources had action `no-op`. The approved refresh-only plan took 9.0s, its apply took 1.3s and the control plan returned 0 in 6.7s. The [SQL probes](../examples/04_cross_region_warm_standby/README.md#observed-sql-results) verified replication, SQLSTATE 25006 and pgvector 0.8.0 on both systems. The [A-to-B switchover](../examples/04_cross_region_warm_standby/README.md#observed-switchover) took 4m 48.6s from CLI invocation to OCI completion. All seven original markers survived. Two more replicated back to A, with a continuous timing of 37.429s for the last one.

The [switchback](../examples/04_cross_region_warm_standby/README.md#observed-switchback) completed in 4m 50.2s. All eleven markers matched. The first new marker on A was visible on B after 57.170s. The refresh-only plan returned 2 for both computed update timestamps. The normal plan returned 0 with 37 unchanged resources. Neither plan was applied. Disaster promotion remains untested. See [landing-zone readiness](design/ha-dr-v0.2.0.md#landing-zone-readiness).

[Example 04 cleanup](../examples/04_cross_region_warm_standby/README.md#cleanup-results) took 6m 01s. OpenTofu removed 37 resources in one destroy, deleting the standby before the primary. State was empty. Region A retained two PITR backups totaling 3 GB with estimated expiry on 2027-01-06. Region B retained none. Actual expiry and charges remain unverified.

## Verification results

| Item | Answer | Source | Status |
|---|---|---|---|
| Administrator | OCI fixes the username at creation. PostgreSQL reserves pg_ roles. The module also blocks postgres and common special roles. | [OCI credentials](https://docs.oracle.com/en-us/iaas/Content/postgresql/reset-db-admin-credentials.htm), [PostgreSQL role checks](https://doxygen.postgresql.org/user_8c_source.html) | Complete OCI name rules UNVERIFIED |
| Vault version | Required for VAULT_SECRET despite optional/computed schema. The examples require an existing version. | [Provider docs](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/website/docs/r/psql_db_system.html.markdown), [OCI creation](https://docs.oracle.com/en-us/iaas/Content/postgresql/create-db.htm) | STATIC |
| Vault IAM | Oracle grants the provisioning group read vaults and read secret-family. Implemented as optional IAM in both examples. No separate service principal identified. | [OCI policies](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm) | Group documented, service grant UNVERIFIED |
| Backup and maintenance | HH:MM and SUN 03:00 UTC. Use full weekday names like SUNDAY for weekly backups. | [Provider integration fixtures](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/integrationtest/psql_db_system_test.go) | STATIC |
| PITR alongside backups | Both policies occur together in the provider fixtures. STANDARD retains WAL and periodic backups. Storage and backups are billable. No independent PITR surcharge assumed. | [Fixtures](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/integrationtest/psql_db_system_test.go), [PITR](https://docs.oracle.com/en-us/iaas/Content/postgresql/point-time-recovery.htm), [billing](https://docs.oracle.com/en-us/iaas/Content/postgresql/billing.htm) | STATIC, actual charges UNVERIFIED |
| Extension serialization | Oracle shows a comma list in assignment syntax. The provider separates config_key from overriden_config_value (provider spelling). Send comma-joined names without embedded quotes. | [Configuration API guidance](https://docs.oracle.com/en-us/iaas/Content/postgresql/config-list-create.htm), [provider](https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/website/docs/r/psql_configuration.html.markdown) | DEPLOYED with comma-separated names and no embedded quotes |
| pgvector and statistics | Oracle lists pgvector and pg_stat_statements for PG16, both disabled by default, and specifies preloading pg_stat_statements. SQL uses CREATE EXTENSION vector and vector_cosine_ops. | [OCI matrix](https://docs.oracle.com/en-us/iaas/Content/postgresql/extensions.htm), [pgvector](https://github.com/pgvector/pgvector) | Direct preload override rejected. SQL confirmed pg_stat_statements in shared_preload_libraries. |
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

Each example defines its own network, NSGs, Bastion, client and optional policy. Both examples use the PostgreSQL module from the repository root through a relative source. The external sources pin the catalog tags. Existing compartment and secret inputs avoid creating IAM compartments or handling secret contents. [Vault v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vault/blob/v0.3.0/main.tf) creates a vault unconditionally. BaseDB example 01 uses a public jump VM, so these examples follow the private approach in [BaseDB 04](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/v0.2.1/examples/04_single_primary_with_cmk). Example 01 places the Bastion endpoint in the client subnet. Example 02 uses a dedicated Bastion subnet. No timeouts input in either template.

No public input or output was renamed. The root module reads the primary endpoint and CA directly. The connection test checks the TLS URI with a different administrator. The provider requires override items, so avoid an empty configuration. Flex shape and size combinations, default configuration compatibility and empty overrides require service verification. Retention with NONE is rejected. PITR without an explicit enabled window defaults to seven days. The provider marks password_type sensitive, so tests compare it without displaying credentials.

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
| Example 01 (TLS 4.4.2) | 3 passed, 0 failed | 3 passed, 0 failed |
| Example 02 (TLS 4.4.2) | 3 passed, 0 failed | 3 passed, 0 failed |

Formatting, initialization and validation succeeded at both versions. All tests are mocked plans. Early fixture failures involved incomplete nested mock objects, a deferred connection lookup and a generated subnet ID. The final tests supply typed fixtures and explicit mock connection data. GitHub Actions runs the OCI 9.12.1 checks on pushes and pull requests.

## Example 01 — live plan and deployment

On 2026-12-28, OpenTofu 1.11.6 with OCI 9.16.0 and TLS 4.4.2 successfully planned the private stack in eu-frankfurt-1. The target provider discovered the IAM home region through region subscriptions. A dedicated versioned secret was provisioned separately in an existing Vault. Only its metadata was read. The secret remains outside the example lifecycle.

The plan reported 18 additions, no changes and no removals. The optional IAM grant was disabled. The plan does not establish that the database can use the secret during creation. No plan file was saved.

On 2026-12-29 the initial plan failed before provisioning due to unavailable IPv4 connectivity. After connectivity returned, a fresh plan confirmed the same 18 additions. Applying it with the same tool versions succeeded in approximately 6 min 29 s, excluding the plan. The provider reported ACTIVE for PostgreSQL 16 and returned the endpoint and CA. See the [example timing table](../examples/01_private_postgresql_vault_secret/README.md) for individual durations and cleanup status.

**RUNTIME on 2026-12-29.** A temporary OCI Bastion port forwarding session provided SSH access to the private Oracle Linux 9.8 client. The psql 13.23 client connected to PostgreSQL 16.15 with verify-full. The current backend reported TLS 1.3 and TLS_AES_256_GCM_SHA384. See the [sanitized transcript](../examples/01_private_postgresql_vault_secret/README.md#runtime-verification--2026-12-29). A post-deployment drift check and recovery window verification were not performed.

**Cleanup on 2026-12-29.** The temporary Bastion session was terminated separately. OpenTofu destroyed 18 managed resources in 6 min 00 s, including 5 min 39 s for PostgreSQL. The final state was empty. OCI retained two ACTIVE PITR backups with seven-day retention. Their expiry and final charges have not been verified. See the [cleanup inventory](../examples/01_private_postgresql_vault_secret/README.md#cleanup-results--2026-12-29).

## Example 02 — live plan and deployment

On 2026-12-29, OpenTofu 1.11.6 with OCI 9.16.0 and TLS 4.4.2 planned 20 additions, no changes and no removals in eu-frankfurt-1. The plan includes a managed configuration and a generated SSH key. No plan file was saved. The shape list included E5 Flex. The three matching PostgreSQL 16 default configurations were INACTIVE. This example creates its own configuration. The first apply stopped after 1m 13s with 18 resources created. CreateConfiguration rejected `pgvector` in `oci.admin_enabled_extensions` with HTTP 400. The example now uses `vector`. A second attempt stopped after 8s with no additional resources. CreateConfiguration requires `VM.Standard.E5.Flex`, while the DB system uses `PostgreSQL.VM.Standard.E5.Flex`. The third attempt stopped after 9s because a Flex configuration requires a null or zero OCPU count. The module now sets both configuration sizes to zero for Flex and retains the requested OCPU and memory values on the DB system. The fourth attempt stopped after 5s. OCI rejected a direct override of `shared_preload_libraries`. The example now sets only `oci.admin_enabled_extensions`.

The fifth apply completed in 6m 20s, adding the configuration and DB system. The resulting state confirmed 20 managed resources, an ACTIVE database, the expected configuration assignment, both extension names, a primary endpoint and a CA certificate.

**RUNTIME on 2026-12-29.** The private client ran psql 13.23 against PostgreSQL 16.15 with TLS 1.3 and hostname verification. The [SQL transcript](../examples/02_configuration_and_pgvector/README.md#sql-verification-through-oci-bastion--2026-12-29) records two committed runs. Both returned IDs 1, 2 and 3 with distances 0, 0.29289321881345254 and 1. The HNSW index was valid. The database had vector 0.8.0 installed. The pg_stat_statements library was preloaded, but the extension was absent from the database. The temporary Bastion session was terminated.

**Cleanup on 2026-12-29.** OpenTofu destroyed all 20 managed resources in 3m 48s. The DB system took 3m 24s and its configuration took 3s. The final state was empty. Backup retention after deletion and final billing remain unverified.

## Cost estimate for example 02

**Estimate only, USD public PAYG rates retrieved 2026-12-29** from the [Oracle price list](https://www.oracle.com/cloud/price-list/) via the [public product feed](https://apexapps.oracle.com/pls/apex/cetools/api/v1/products/?currencyCode=USD). Validate regional terms and available shapes with the owner. Assumes one DB and one client for the same number of billable hours.

| Component | Calculation in USD per hour |
|---|---|
| PostgreSQL x86 B99060 | 1 × 0.098 |
| E5 B97384 and B97385 | 0.030 + 16 × 0.002 |
| E4 client B93113 and B93114 | 0.025 + 8 × 0.0015 |
| Illustrative 50 GB optimized storage B99062 | 50 × 0.072 / 730 |
| Illustrative 50 GB boot volume with 10 VPUs/GB B91961 and B91962 | 50 × (0.0255 + 10 × 0.0017) / 730 |

Approximate subtotal **$0.205/hour or $0.20–$0.61 for 1–3 hours** using unrounded rates. Storage figures are assumptions, not configured capacities. Excludes DB performance units, WAL and backup usage or retention, transfer, existing Vault/key costs, taxes, discounts and extra provisioning or cleanup time. This is not a spending cap. [Billing](https://docs.oracle.com/en-us/iaas/Content/postgresql/billing.htm) includes DELETING through completion.

## Live validation checklist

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

For each stage record date, evidence level (STATIC, DEPLOYED or RUNTIME), region, versions, elapsed time, sanitized result, failures and deviations. [Release v0.1.0](https://github.com/foggykitchen/terraform-oci-fk-pg/releases/tag/v0.1.0) was published from commit `42b984b` on `main`. The [tag workflow](https://github.com/foggykitchen/terraform-oci-fk-pg/actions/runs/52510738874) passed.
