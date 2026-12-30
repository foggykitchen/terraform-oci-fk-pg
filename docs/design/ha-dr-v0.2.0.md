# PostgreSQL high availability and warm standby — v0.2.0

Phase 0 · 2026-12-29 · STATIC. VERIFIED means documented or visible in the tagged implementation. UNVERIFIED means a live observation or an undocumented service condition. No deployment, service read, role operation or failover timing is implied.

## Decision

Proceed with offline development. V4 has a documented minimal creation request without credentials or management policies. V6 has no documented customer route requirement. Test isolated regional networks first. Neither finding authorizes deployment. Stop before a live test if OCI requires an undocumented field or customer routing. Do not silently relax an NSG or add peering.

One module instance owns one system in its caller's region. Lab 03 uses one system with three nodes. Lab 04 creates a second system from the first. Creating a replica and changing an existing system's role are different operations.

## Evidence map

Line numbers prefixed R refer to [oracle/oci v9.12.1, psql_db_system_resource.go][R]. D refers to the [resource reference at that tag][D]. The [pinned Go SDK][sdk] is v65.129.0. Compared the resource and three data sources at v9.12.1, v9.14.0 and [v9.16.0][new]. The first two resources match byte for byte. All three data sources match across tags. The newer resource differs, including autoscaling, while retaining the relevant create fields, conflict checks, patch paths and conversion code (lines 169, 233–241, 261–303, 682–700, 788–793, 1362–1369, 1535–1545, 1676–1684, 3784–3897). Treat the versions as distinct.

### V1 · Node count and identity

- VERIFIED · [Nodes][nodes], [warm standby][dr] introduction, D197–203, R261–307, 1048–1077. A system has 1–8 nodes including its writer. Creation accepts a count and optionally exactly one details object per node. The provider sends the list without checking its length. Enforce the length in the module.
- VERIFIED · R276–303. Changes to the list or its display_name, description or private_ip replace the DB system. Omit details by default.
- VERIFIED · R632–674, 1171–1213, 1572–1597, D250–253. Count itself lacks ForceNew. In-place add/remove uses PatchDbSystem with one-time patch_operations and a matching count change. With only a count change the patch path can error. An explicitly empty patch list can return early. Do not promise count-only resizing. Use count at creation, refuse operational resize in the lab and document separate change control.
- VERIFIED · [Primary lookup lines 23–28 and 74–80][primary] returns db_instance_id. [Replica collection lines 25–54 and 119–148][replicas] returns **DB systems** with region and ID. It cannot identify local read nodes. For multi-node HA subtract the primary instance ID from the system's instance IDs.

### V2 · Reader endpoint

- VERIFIED · [Reader endpoint][reader], R71–74, 2597–2598, 2632–2633. With one node the reader routes to the writer. With multiple nodes it distributes connections among available replicas. It is updatable. Keep the default off and never use this endpoint as a write privilege boundary.
- VERIFIED · [Connection details lines 29–117 and 177–188][conn] expose a separate reader_endpoint object with fqdn, ip_address and port alongside the primary and per-instance endpoints. Return null when disabled. UNVERIFIED · distinct address allocation and persistence of the same IP or FQDN through a failover. Re-read both endpoints and reconnect with the CA after the operation. [HA][ha] describes endpoint preservation for single-node recovery, not a guarantee for this experiment.

### V3 · Placement

- VERIFIED · [HA][ha], [Oracle storage architecture][dbos], [creation][create]. Nodes share optimized storage within a system. Only the writer serves writes. Regional placement spreads nodes across ADs in a multi-AD region. AD-specific placement spreads nodes across fault domains in one AD. Single-AD storage protects across fault domains and cannot tolerate losing that AD. Exact per-node assignment in a single-AD region and acceptance of every placement combination are UNVERIFIED.
- Design · 03 uses regional durability in a multi-AD region with two readers for reader availability. For 04 the [standby request][dr] explicitly uses AD-local storage with a chosen AD. Use that documented profile in each region with separate AD inputs. No evidence makes it mandatory, or proves regional parity in this mode. This trades intra-region AD resilience for a reproducible initial test.

### V4 · Standby creation matrix

Sources: [standby prerequisites and CLI example][dr], [SDK CreateDbSystemDetails lines 22–68][createSDK], [primary source lines 20–25][sourceSDK], R48–55, 92–124, 157–201, 395–415, 517–530, 675–724, 1005–1077, 1080–1144 and 2932–2939.

| Field | Evidence and consequence |
|---|---|
| Source | VERIFIED. Use DB_SYSTEM and primary_db_system_id. The latter is mandatory in this source variant. The provider maps db_system_id and time_to_restore to the point-in-time variant. Omit backup_id and restore overrides. |
| Credentials | VERIFIED. The provider conflicts credentials with source.0.primary_db_system_id. Omit the entire block including password_details. Users, roles and administrator identity come from the writer. Keep the same username as module metadata. No standby secret or password. |
| Version and sizing | VERIFIED. Display name, compartment, version, shape, network and storage details are mandatory. Both versions must be at least 14. Use the same major version. Only the primary has a documented floor of 2 OCPUs and 32 GB. Shapes and IOPS may differ. Use equal capacity in 04 for reversal and preserve existing caller defaults. |
| config_id | VERIFIED. Optional on create. Configurations do not replicate. Installed primary extensions must be a subset of those allowed on the standby. Create compatible configurations independently with matching extension lists. |
| Management | VERIFIED. Management, backups and PITR are optional in the schema. Oracle's complete standby request omits management_policy. UNVERIFIED whether explicit standby backup or PITR settings are accepted, rejected or ignored, or what backups OCI may create by default. Omit the block and inventory both regions. Do not infer backup support from schema availability. Restore Database System is unsupported for either linked role. R425 exposes backup copy policy separately, outside this release. |
| Storage | VERIFIED. Supply OCI optimized storage. For AD-local storage supply an AD in that system's region. The documented example uses one node. No cross-region shared volume is assumed. |

### V5 · Replication settings

VERIFIED · [RPO setup, update and metrics][dr], [SDK create][rpoSDK], D233–237, R606–631, 1113–1121, 1511–1519, 1696–1699, 2204–2250. Configure the prospective primary. The setting is effective only in PRIMARY_DB_SYSTEM role. The API supports create and in-place update. Serialize whole seconds to the provider's string field. Default enforcement is off and the threshold defaults to 300 seconds (300–10800). When enforced, excessive lag suspends primary writes until catch-up. Test the effective value when the primary acquires its role. Removing an optional/computed block is not proven to disable enforcement. Set false explicitly. State exposes policy and role. Use monitoring for actual lag and write availability.

### V6 · Network boundary

VERIFIED · [Warm standby][dr] documents asynchronous WAL streaming. Its create request supplies the destination subnet and source system ID. [Client access][access] uses PostgreSQL TCP 5432. UNVERIFIED · transport ownership, WAL ports, inter-VCN route requirements and whether service-only transport works. Neither an API field nor a network diagram proves customer peering unnecessary. Design 04 with separate VCNs and one private client per region, Bastion endpoint to client TCP 22, client to local DB TCP 5432 and outbound HTTPS for packages. No cross-region NSG rule, public host, IGW, DRG or RPC. Verify replication with a committed marker before calling this topology ready.

**Runtime observation · 2026-12-30.** [The marker test](../../examples/04_cross_region_warm_standby/README.md#observed-sql-results) verified A-to-B replication between the two independent VCNs with no customer DRG, RPC or cross-region NSG rules. This resolves the peering question for this deployment. After a [planned switchover](../../examples/04_cross_region_warm_standby/README.md#observed-switchover), reverse SQL replication also worked without adding customer peering. The internal WAL network path remains unverified.

### V7 · Lifecycle and role safety

- VERIFIED · [Terraform dependency semantics][deps], R1600–1610. B consumes A's system ID so destruction orders B before A. The provider issues DeleteDbSystem without a detach sequence. [Deletion docs][delete] cover backup retention. Primary deletion while linked and whether a replica must be detached first are UNVERIFIED. Restore original roles before cleanup. If deletion is blocked, stop, inspect the service error and require a separately approved recovery plan. Do not delete the primary first or erase state.
- VERIFIED · R171–180, 713–716, 1370–1380, 3233–3332. Update checks role conversions before ordinary mutations. A standalone system with a configured primary ID can invoke ChangeRoleToReplica, which can overwrite data. On a warm standby a nonempty apply_change_mode_to_stand_alone or missing source/primary ID selects the conversion path. The helper calls ChangeRoleToStandalone only if GetOkExists finds the mode. It substitutes REPLAY_PENDING_UPDATES for an empty or nil value inside that branch. D254 describes a fallback on removing the source, but an absent mode can skip the call. IMMEDIATELY skips pending WAL. The mode conflicts with the primary ID. Exclude it and never edit source as a role switch.
- VERIFIED · R1696–1724, 1748, 2975–2981. Refresh reads role, replication settings and source. Role alone is computed. A changed source can request reconversion on the next apply. After a [switchover or promotion][dr], freeze applies and destroys, refresh and inspect both systems, compare IDs, links and effective policy with state, restore topology manually and demand a clean normal plan. No ignore_changes. Exact drift, allowed delete sequence and recovery after promotion are UNVERIFIED. A state move would not change the service roles.
- VERIFIED · [DR guide][dr]. Same-region and cross-region standby are supported, up to three DR regions. There is no automatic DR failover. Planned switchover uses the primary's switchover action and replicaDbSystemId. Manual changeRoleToStandalone supports immediate or replay-pending conversion. changeRoleToReplica replaces the destination data. Fence the old writer first. Make each action a separate approval.

### V8 · Local failover

VERIFIED · [HA][ha], [node failover][fail], [CLI options][cli]. At least two nodes enable automatic promotion. Oracle describes promotion in seconds and publishes multi-node 99.99% uptime, RTO under two minutes and zero RPO. These are service figures. Observed downtime is UNVERIFIED. Manual node failover uses CLI or API only. The command is oci psql db-system failover with --db-system-id, optional --db-instance-id for a target and optional --ad preference in three-AD regions. Without a target OCI selects an available node. Record interrupted connections, reconnect time, endpoint identity and primary ID. Expect computed node identity changes. The normal plan exit code and any configuration drift require a live check.

### V9 · IAM and Vault

VERIFIED · [IAM and administrator credentials][dr], [service policy reference][iam], R181–191. Scope POSTGRES_DB_SYSTEM_REPLICATE to the required systems and compartments. Managing postgres-db-systems includes it. Also ensure ordinary create, network, configuration, work-request and client permissions. Use the [versioned secret path](../../examples/01_private_postgresql_vault_secret/README.md) only on the primary. No second database credential is needed in B. A test operator accessing the primary secret still needs appropriate rights in its region. Do not grant the standby VM broad secret access. Actual policy propagation and access are UNVERIFIED.

### V10 · Public PAYG estimate

VERIFIED rates · USD, retrieved 2026-12-29 from the [Oracle product feed][feed], [PostgreSQL pricing][pricing], [billing][billing] and [Bastion pricing][bastion]. Estimated usage and final invoices are UNVERIFIED. A month is modeled as 730 hours.

- Each E5 DB node costs OCPUs × (0.098 PostgreSQL B99060 + 0.030 compute B97384) + GB × 0.002 B97385 per hour. Assume 50 GB used per DB system at 0.072/GB-month B99062. Count shared storage once per system.
- Each private E4 client costs 0.025 B93113 + 8 × 0.0015 B93114 per hour plus an illustrative 50 GB boot disk at (0.0255 B91961 + 10 × 0.0017 B91962)/GB-month. Bastion service costs zero.
- For 04 illustrate 1 GB/h of chargeable transfer at 0.0085/GB using B88327 after the 10240 GB allowance for eligible origins. The WAL meter and actual traffic are UNVERIFIED. The rate is a sensitivity assumption, not a confirmed replication SKU.

| Lab | DB compute/h | DB storage/h | Clients plus disks/h | Transfer/h | USD/h | 2 h | 3 h |
|---|---:|---:|---:|---:|---:|---:|---:|
| 03 · 3 × 1 OCPU / 16 GB | 0.480 | 0.00493 | 0.03991 | 0 | 0.52484 | 1.05 | 1.57 |
| 04 · 2 × 2 OCPU / 32 GB | 0.640 | 0.00986 | 0.07982 | 0.0085 | 0.73818 | 1.48 | 2.21 |

04 without transfer is about 0.730/h. Add actual DB VPUs, WAL, retained backups (standard storage B91628 up to 0.0255/GB-month at the listed paid tier), network usage, existing Vault costs, taxes and cleanup time. These subtotals are not caps. Refresh before every live gate.

## Landing-zone readiness

| Area | 03 · public orchestrator | 04 · private blueprint |
|---|---|---|
| Inputs | Existing subnet, DB NSGs, credentials, version, shape, sizing, storage, node count and reader flag. Optional per-node details lock in replacement-sensitive identity. | Two regional targets, independent networks, sizing, storage and configuration per system. Primary credentials and replication enforcement/seconds. Derive replica_of from A's ID. |
| Composition | Share a single-node and HA pattern because count changes the same DB system at creation. Do not offer count as a day-two resize knob. | Two module instances with caller-owned primary and DR aliases. Existing compartment and private access hosts replace the labs' dedicated networks and clients. Both labs reuse a compartment. |
| Access | Target provider for regional resources. Discover IAM home via region subscriptions or supply it explicitly. | Resolve IAM home once. Provide local access on each side. The tested replication path worked without customer peering. Plan application connectivity separately. |
| Operations | Manual node failover, reconnect and inspect drift. One stack destroy, then backup inventory. | Manual switch, promotion, rejoin and switchback. Confirm roles before B then A cleanup. Inventory both regions. |
| Readiness blockers | Verify application retries and health checks under load. In-place count changes and unplanned faults remain untested. | RPO enforcement, disaster promotion and reconciliation after rebuilding a replica. |

**03 · RUNTIME update, 2026-12-30.** The [controlled drill](../../examples/03_same_region_ha_replicas/README.md#observed-failover) placed one node in each of three ADs. AD-1 took over from AD-2 with unchanged endpoint names. The client confirmed a write about 22.6 seconds after CLI invocation. Reader connections intermittently failed even after ACTIVE. Test both endpoints with bounded retries before resuming traffic. Refresh the two computed role outputs after checking live node IDs. The subsequent normal plan returned 0 with all 18 resources unchanged.

**04 · RUNTIME update, 2026-12-30.** [Provisioning](../../examples/04_cross_region_warm_standby/README.md#deployment-checks) succeeded in 32m 59s without customer peering. OCI accepted a standby with its own configuration and no supplied credentials or management policy. Both systems reached ACTIVE. Verify roles with a fresh read and allow for stale initial outputs. A refresh-only apply reconciled the initial source role. A subsequent plan returned 0. Regional clients confirmed SQL visibility and pgvector parity. A planned switchover and reverse replication succeeded. Separate site identity from the current writer role. Route clients using verified live roles and gate further applies until the original topology is restored. The [switchback](../../examples/04_cross_region_warm_standby/README.md#observed-switchback) restored the original topology. All eleven records matched and the normal plan returned 0. The underlying transport and disaster promotion remain unverified.

**04 · Cleanup update, 2026-12-30.** After switchback, [one destroy](../../examples/04_cross_region_warm_standby/README.md#cleanup-results) deleted B before A without manual detachment. Preserve the source dependency and inventory backups in both regions. A retained 3 GB of PITR backups. B retained none. Deleting the primary first was not tested.

No landing-zone payload or automation is included.

## Source index

The evidence map links to the provider, API and service references. The manual recovery payloads follow the SDK definitions for [promotion](https://github.com/oracle/oci-go-sdk/blob/v65.129.0/psql/change_role_to_standalone_details.go) and [replica rebuild](https://github.com/oracle/oci-go-sdk/blob/v65.129.0/psql/change_role_to_replica_details.go). The [site composition table](../../examples/04_cross_region_warm_standby/README.md#-module-composition) links to the tagged module contracts.

[R]: https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_db_system_resource.go
[D]: https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/website/docs/r/psql_db_system.html.markdown
[new]: https://github.com/oracle/terraform-provider-oci/blob/v9.16.0/internal/service/psql/psql_db_system_resource.go
[primary]: https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_db_system_primary_db_instance_data_source.go
[replicas]: https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_db_system_replicas_data_source.go
[conn]: https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/internal/service/psql/psql_db_system_connection_detail_data_source.go
[sdk]: https://github.com/oracle/terraform-provider-oci/blob/v9.12.1/go.mod
[createSDK]: https://github.com/oracle/oci-go-sdk/blob/v65.129.0/psql/create_db_system_details.go
[sourceSDK]: https://github.com/oracle/oci-go-sdk/blob/v65.129.0/psql/primary_db_system_source_details.go
[rpoSDK]: https://github.com/oracle/oci-go-sdk/blob/v65.129.0/psql/create_replication_config_details.go
[dr]: https://docs.oracle.com/en-us/iaas/Content/postgresql/cross-region-replication.htm
[ha]: https://docs.oracle.com/en-us/iaas/Content/postgresql/high-availability.htm
[dbos]: https://blogs.oracle.com/cloud-infrastructure/first-principles-optimizing-postgresql-for-the-cloud
[reader]: https://docs.oracle.com/en-us/iaas/Content/postgresql/enable-ro-endpoint.htm
[nodes]: https://docs.oracle.com/en-us/iaas/Content/postgresql/manage-nodes.htm
[create]: https://docs.oracle.com/en-us/iaas/Content/postgresql/create-db.htm
[access]: https://docs.oracle.com/en-us/iaas/Content/postgresql/connect-to-db.htm
[delete]: https://docs.oracle.com/en-us/iaas/Content/postgresql/delete-db.htm
[fail]: https://docs.oracle.com/en-us/iaas/Content/postgresql/node-failover.htm
[cli]: https://docs.oracle.com/en-us/iaas/tools/oci-cli/latest/oci_cli_docs/cmdref/psql/db-system/failover.html
[iam]: https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm
[deps]: https://developer.hashicorp.com/terraform/language/meta-arguments/depends_on
[feed]: https://apexapps.oracle.com/pls/apex/cetools/api/v1/products/?currencyCode=USD
[pricing]: https://www.oracle.com/cloud/postgresql/pricing/
[billing]: https://docs.oracle.com/en-us/iaas/Content/postgresql/billing.htm
[bastion]: https://www.oracle.com/security/cloud-security/bastion/
