# Example 04 — Cross-region warm standby

Follow a committed PostgreSQL row into a second region, verify extension parity and rehearse the decisions involved in changing writers.

This independent **Terraform/OpenTofu** lab belongs to the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Its evidence level is **RUNTIME** for [SQL replication and pgvector](#observed-sql-results), the [planned A-to-B switchover](#observed-switchover) and the [return to A](#observed-switchback). Standalone promotion and replica rebuild remain untested.

---

## 🧭 Architecture Overview

[![Cross-region warm standby](images/oci_postgresql_warm_standby_architecture.png)](images/oci_postgresql_warm_standby_architecture.svg)

*Figure 1. Independent private sites and a logical replication path between two PostgreSQL systems.*

A and B each use a private VCN, client, Bastion, AD-local storage and a regional configuration allowing `vector`. Both have 2 OCPUs and 32 GB so either can act as primary. Users replicate from A. Configuration objects do not replicate. A committed row on A became visible on B without a customer DRG or RPC. Each client used its own regional endpoint. The underlying WAL transport path remains **unverified**. There is no automatic failover between regions.

## Compared with ADB and BaseDB

| PostgreSQL | ADB training | BaseDB training | Operational distinction |
|---|---|---|---|
| Multi-node HA | [Local Data Guard](https://github.com/foggykitchen/terraform-oci-fk-adb/tree/master/training/lesson5_adb_with_local_data_guard) | [Same-region Data Guard](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/main/examples/02_same_region_data_guard) | One system shares storage. Automatic node failover, published RPO zero. No DR switchover between nodes. |
| Warm standby | [Remote Data Guard](https://github.com/foggykitchen/terraform-oci-fk-adb/tree/master/training/lesson11_adb_with_remote_data_guard) | [Cross-region Data Guard](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/main/examples/03_cross_region_data_guard) | Separate DB systems use asynchronous WAL. Manual promotion or planned switchover. An optional RPO threshold can suspend writes. |

These lessons compare recovery goals. PostgreSQL uses its own [HA and DR mechanisms](../../docs/design/ha-dr-v0.2.0.md).

## 🧩 Module Composition

| Component | Source | Responsibility |
|---|---|---|
| Database | [Local PostgreSQL module](../../README.md) | Two separate PostgreSQL 16 module instances. B references A through `replica_of`. |
| Network | [VCN v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vcn/tree/v0.3.0) | Private IPv4 subnets, NAT and Service Gateways |
| Access rules | [NSG v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-nsg/tree/v0.2.0) | Client and DB groups |
| Session endpoint | [Bastion v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-bastion-service/tree/v0.2.0) | One per region in the client subnet |
| SQL client | [Compute v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-compute/tree/v0.3.0) | Private Oracle Linux 9 VM |
| Optional IAM | [Policy v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-policy/tree/v0.2.0) | Provisioning group access in the existing compartment |

## 📂 Files by Responsibility

- [primary.tf](primary.tf) maps A to `oci.primary` and sets replication policy. [standby.tf](standby.tf) maps B to `oci.dr`.
- [modules/site](modules/site/) separates network, NSGs, Bastion and compute for each site.
- [providers.tf](providers.tf) maps regions. [datasources.tf](datasources.tf) discovers the IAM home region.
- [policy.tf](policy.tf) defines optional grants. [tls.tf](tls.tf) handles SSH keys.
- [variables.tf](variables.tf), [locals.tf](locals.tf) and [outputs.tf](outputs.tf) define the lab interface.
- [tests/oci9.tftest.hcl](tests/oci9.tftest.hcl) checks mocked plans. [sql/](sql/) contains operator-run probes.

## 📋 Requirements and Costs

Use Terraform or OpenTofu 1.11+, oracle/oci 9.12.1 through 9.x, hashicorp/tls 4.x, OCI CLI, SSH, jq and psql 13 or later. Use an existing sandbox compartment, a versioned Vault secret and one trusted operator IPv4 /32. Confirm service availability, free private addresses and quotas.

**Estimate only** · Both sites together cost about $0.730/h before transfer, or $0.738/h ($1.48–2.21 over 2–3 hours) assuming 1 GB/h of chargeable transfer at $0.0085/GB. See [rates and assumptions](../../docs/design/ha-dr-v0.2.0.md). Add actual database VPUs, backup retention, WAL, transfer, Vault charges and cleanup time. Each live step below, including each read, session, SQL run, role action and cleanup, needs a fresh cost statement and separate owner GO. Read-only calls have negligible expected incremental cost. Compute and storage continue throughout drills and deletion.

## ✅ Offline Validation

Before adding private inputs, run from this directory. Initialization downloads dependencies. Tests use mock providers.

```sh
tofu fmt -check -recursive
tofu init -backend=false
tofu validate
tofu test
```

## ⚙️ Configuration

Copy [terraform.tfvars.example](terraform.tfvars.example) to ignored `terraform.tfvars`. Replace every placeholder privately. Choose distinct regions, a valid AD in each and non-overlapping private /16 prefixes. Leave `rpo_enforced` false for initial tests. When enabled on A, exceeding `rpo_seconds` (300–10800, default 300) can make A read-only. Supply an SSH public key or protect the generated RSA-4096 private key in state. Never commit inputs, plans, credentials, exported keys, endpoint details or unredacted images.

### IAM

Follow [Oracle's policy guide](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm). Grant the operator PostgreSQL, network, compute and Bastion permissions. Leave `provisioning_group_id` null if permissions exist. Otherwise review the optional home-region policy carefully. It grants the group access to vaults and secret contents throughout this compartment. The module passes the secret ID and version without fetching the password. Confirm `POSTGRES_DB_SYSTEM_REPLICATE` through `manage postgres-db-systems` across both sites. Only A needs the secret. B uses the same administrator name and omits credentials and management policy.

## 🚀 Deployment Steps

1. Refresh pricing and obtain approval. Confirm the eligible shapes, placement and PostgreSQL 16 configuration in each target region with separately approved reads.
2. Run `tofu plan` privately. Review all costs, ACLs and replacement actions. Stop on any unexpected change.
3. With deployment GO, time `tofu apply`. Wait for ACTIVE and record elapsed time. Check roles, replication channel and configurations on both sites.
4. With another GO, run `tofu plan -detailed-exitcode`. Record the exit code. Expect 0. Stop on 1 (error) or 2 (changes) and investigate. Check the primary's PITR state and recovery window separately when available.

## 📤 Outputs

`primary_site` and `dr_site` are fixed geographic labels. Each includes `client_ip`, `bastion_id`, `db_system_id`, `configuration_id`, `primary_endpoint`, `ca_certificate`, `system_role` and `replication_status`. Read current roles before selecting a writer. SSH outputs are shown below.

## ⏱️ Timings

| Measurement | Result |
|---|---|
| Initial `tofu plan -detailed-exitcode` | 2s, exit 2. 37 additions, zero changes and zero deletions. |
| `tofu apply 04.tfplan` | 32m 59s, 09:30:45–10:03:44 UTC. Exit 0. 37 added, 0 changed, 0 destroyed. |
| Post-deployment `tofu plan -detailed-exitcode` | 7s, exit 2. One output changed. All 37 managed resources had action `no-op`. |
| `tofu plan -refresh-only -detailed-exitcode` | 9.0s, exit 2. Only the source role and update timestamp differed. |
| Apply of the reviewed refresh-only plan | 1.3s, exit 0. Saved the primary role in state. |
| Control `tofu plan -detailed-exitcode` | 6.7s, exit 0. All 37 resources unchanged and no drift. |
| Bastion session creation and verification | A 9.0s, B 13.1s, in parallel. Each session had a 60-minute TTL. |
| Private client preparation | A 51.5s, B 8.1s, in parallel. Both reported psql 13.23. |
| Final marker before switchover | 53.297s to verify matching rows on both systems |
| A-to-B switchover | 2m 33.4s to observe B in read/write mode, 4m 48.6s from CLI invocation to OCI completion |
| Final marker before switchback | 52.290s to verify ten matching rows on both systems |
| B-to-A switchback | 2m 58.0s to observe A in read/write mode, 4m 50.2s from CLI invocation to OCI completion |
| First marker after switchback | 0.250s transaction round trip, 57.170s from commit acknowledgement to visibility on B |
| Post-return refresh-only plan | 8.7s, exit 2. Only the two DB system update timestamps changed. |
| Post-return normal plan | 8.5s, exit 0. All 37 managed resources unchanged. |
| Disaster promotion and replica rebuild | Manual runbook only. The lab ended after switchback and verification. |
| Bastion session termination | A 13.1s, B 17.3s, in parallel |
| Destroy plan | 9.1s, exit 2. Reviewed 37 deletions with no additions or changes. |
| `tofu destroy` | 6m 01s, exit 0. [Two retained PITR backups](#cleanup-results) in A. |

### Deployment breakdown · 2026-12-30

OpenTofu 1.11.6 with oracle/oci 9.16.0 and hashicorp/tls 4.4.2 reported the following creation times. Region A hosts the source and region B hosts the standby. Each region uses its own AD-1. Several operations ran in parallel, so the times do not add up to the total. A reported 0s reflects whole-second resolution.

| Resource | Region A | Region B |
|---|---:|---:|
| VCN | 1s | 1s |
| NAT Gateway / Service Gateway | 2s / 1s | 1s / 2s |
| Private route table | 1s | 1s |
| SSH / NSG-only security lists | 1s / 1s | 1s / 1s |
| Client / database subnet | 4s / 3s | 2s / 4s |
| Client / database NSG | 1s / 1s | 1s / 2s |
| Client rules for packages / SSH / PostgreSQL | 0s / 0s / 0s | 0s / 0s / 1s |
| Database ingress rule | 0s | 0s |
| Oracle Linux client | 36s | 26s |
| Bastion | 56s | 1m 19s |
| PostgreSQL configuration | 2s | 5s |
| PostgreSQL DB system | 5m 10s | 27m 38s |

The shared lab SSH key took 0s. The initial plan used separate private networks with no DRG or remote peering connection.

### OCI work request timeline

Times below are UTC, rounded to the nearest second. They come from service events. The OpenTofu durations above include provider polling. The update in A ran inside the standby creation interval.

| Work request | Accepted | Started | Finished | Accepted to finish |
|---|---|---|---|---:|
| A · create source | 09:31:00 | 09:31:13 | 09:35:24 | 4m 24s |
| B · create standby | 09:36:15 | 09:36:20 | 10:02:45 | 26m 30s |
| A · register replica | 09:36:23 | 09:36:49 | 09:38:04 | 1m 41s |

| UTC | Event |
|---|---|
| 09:31:13 | Source preliminary checks completed. |
| 09:31:14–09:34:15 | Source infrastructure provisioned in 3m 00s. |
| 09:35:24 | Source system created. |
| 09:36:21 | Standby preliminary checks completed. |
| 09:36:49 | Source passed replica registration checks. |
| 09:38:04 | Source reported successful registration. |
| 09:38:17 | Standby acknowledged registration on the source. |
| 09:55:13 | Standby infrastructure creation started after a 16m 57s gap in logged events. The cause of the gap is unknown. |
| 10:01:31 | Standby infrastructure creation completed in 6m 17s. |
| 10:02:45 | OCI reported successful standby creation, 1m 14s after infrastructure completion. |
| 10:03:44 | OpenTofu finished approximately 59s after OCI marked the work request successful. |

The initial plan and apply were measured separately. Initialization and validation succeeded, but their durations were not recorded. Durations in the work request tables use the original fractional timestamps before rounding.

### Deployment checks

A fresh OCI read confirmed both nodes and systems were ACTIVE. The standby source ID matched the source system ID. OpenTofu returned a primary endpoint and CA for each system, with a 300-second RPO setting and enforcement disabled. This setting does not measure current replication lag.

| Site | Role in initial OpenTofu output | Role reported by OCI after creation |
|---|---|---|
| A | `STANDALONE_DB_SYSTEM` | `PRIMARY_DB_SYSTEM` |
| B | `WARM_STANDBY_DB_SYSTEM` | `WARM_STANDBY_DB_SYSTEM` |

OpenTofu read A before the replica was registered. The second plan on 2026-12-30 detected changes to A's computed `system_role` and `time_updated`. Inspection with `tofu show -json` confirmed that all 37 managed resources had action `no-op`. Only the role field in the primary site output needed updating.

```text
Changes to Outputs:
  ~ primary_site
      ~ system_role = "STANDALONE_DB_SYSTEM" -> "PRIMARY_DB_SYSTEM"
```

Exit code 2 reflected this output difference. After checking that the refresh-only plan contained just the expected differences, we applied that saved plan. A normal plan then returned 0 with no drift. Do not edit the source or change database roles to correct stale outputs.

## 🖥️ Runtime Verification

### Private client access

Set `SSH_KEY` to your own key path if supplied. For a generated key, use a protected temporary directory. Never print the private key.

```sh
umask 077
WORK=$(mktemp -d)
tofu output -raw ssh_public_key > "$WORK/client.pub"
# Only for the generated lab key
SSH_KEY="$WORK/client.key"
tofu output -raw ssh_private_key_pem > "$SSH_KEY"
# Repeat in a separate workspace and on a different tunnel port for dr_site
SITE=primary_site
tofu output -json "$SITE" | jq -er .ca_certificate > "$WORK/ca.pem"
```

Create an approved OCI Bastion port forwarding session to the local client's private address on TCP 22 using `client.pub`. Follow the console's SSH command with the matching private key and bind the local tunnel to loopback only. Verify each SSH host key independently. Set `TUNNEL_PORT` to the forwarded port. In a separate shell with the same variables, copy the local CA and probes.

```sh
scp -P "$TUNNEL_PORT" -i "$SSH_KEY" "$WORK/ca.pem" sql/*.sql opc@localhost:
ssh -p "$TUNNEL_PORT" -i "$SSH_KEY" opc@localhost
```

On the VM install the client if needed with `sudo dnf install postgresql`. Use the correct private FQDN for each connection. Obtain separate approval for Vault access. Enter the password only at the protected psql prompt. Use the same new non-sensitive marker for both probes and repeat with a fresh marker after a role change. Sanitize all output before sharing it.

```sh
export PGUSER=fkadmin PGDATABASE=postgres PGSSLMODE=verify-full
export PGSSLROOTCERT="$HOME/ca.pem" PGCONNECT_TIMEOUT=12
MARKER='<unique-run-label>'
```

On each VM use that site's own system endpoint and CA. Run the writer on A, then the reader on B. The writer installs vector and commits the marker.

```sh
export PGHOST='<local-system-fqdn>' PGPORT='<port>'
# A only
psql -X -W -v marker="$MARKER" -f 01_writer.sql
# B only
psql -X -W -v marker="$MARKER" -f 02_reader.sql
# Both
psql -X -W -f 03_extensions.sql
```

Compare installed vector versions, allowed extensions and replay position. Record the Console's Current RPO in seconds, configured threshold, transaction mode and channel health with timestamps. An idle database can have an old replay timestamp.

Confirm TLS on each connection. Expect one matching marker, recovery true, read-only on and SQLSTATE `25006` on the second connection. The test rolls back the probe even if a write unexpectedly succeeds. A missing marker can mean delayed visibility. Record elapsed time, verify the role and repeat only the reader probe with approval. Do not equate marker age with service RPO.

### Observed SQL results

On 2026-12-30 we connected through two Bastion SSH tunnels. Each private client used its local CA and FQDN with `sslmode=verify-full`. The automated run used temporary password files in memory-backed storage. The source ran PostgreSQL 16.15. We enabled `vector` in each regional configuration and executed `CREATE EXTENSION IF NOT EXISTS vector` only on A.

| SQL check | A · Primary | B · Warm standby |
|---|---|---|
| TLS protocol and cipher | TLS 1.3, TLS_AES_256_GCM_SHA384 | TLS 1.3, TLS_AES_256_GCM_SHA384 |
| `pg_is_in_recovery()` | false | true |
| `transaction_read_only` | off | on |
| `oci.admin_enabled_extensions` | vector | vector |
| `pg_extension` | plpgsql 1.0, vector 0.8.0 | plpgsql 1.0, vector 0.8.0 |
| Rejected marker count | 0 | 0 |

Both systems returned `2` for the same Euclidean distance query.

```sql
SELECT '[1,2,3]'::vector <-> '[1,2,5]'::vector AS l2_distance;
```

The first marker became visible on B 48.605s after the writer script returned. This initial transaction also created the extension and table. The following excerpts show the same marker and timestamp, followed by the expected write rejection on B.

```text
Primary
dr04-20261230T101912Z|2026-12-30 10:19:15.222535+00

Warm standby
dr04-20261230T101912Z|2026-12-30 10:19:15.222535+00|00:00:48.664154
Verified the committed marker on a read-only replica.
ERROR:  cannot execute INSERT in a read-only transaction
Write SQLSTATE 25006
Read-only write rejection verified.
```

### Time from commit acknowledgement to standby visibility

After the initial transaction, we kept both TLS sessions open and committed five more markers sequentially. For each trial we started a monotonic timer on the operator workstation when psql on A acknowledged the commit. We queried B immediately, waited 0.5s after each negative result and stopped the timer when the first positive result reached the workstation. The next trial started only after the previous row was visible. Each marker used the initial label with a unique suffix from `-1` to `-5`.

```sql
-- A only, with a fresh psql marker variable for each trial
BEGIN;
INSERT INTO public.fk_pg_04_probe (marker) VALUES (:'marker');
COMMIT;

-- B only, in autocommit mode
SELECT count(*) FROM public.fk_pg_04_probe WHERE marker = :'marker';
```

| Trial | Write transaction round trip | Last absent | First visible | Reads on B |
|---|---:|---:|---:|---:|
| 1 | 0.043s | 57.822s | 59.330s | 100 |
| 2 | 0.054s | 59.662s | 60.206s | 100 |
| 3 | 0.052s | 74.238s | 74.784s | 124 |
| 4 | 0.066s | 59.579s | 60.357s | 97 |
| 5 | 0.146s | 59.289s | 60.006s | 93 |

**Median 60.206s, range 59.330–74.784s.** Both systems returned six rows for the run prefix, including the initial marker. The rejected insert left no row. These observations include query, polling and SSH transport delays. They measure application-visible replication in this run. They cannot establish a service RPO guarantee or the exact instant of WAL replay.

### Observed switchover

On 2026-12-30 we paused application writes after committing a seventh marker in A. Both systems were ACTIVE. We compared the marker values and timestamps on both sides, then issued a single switchover request. The names `primary_site` and `dr_site` remain tied to regions A and B even when their database roles change.

| UTC | Event |
|---|---|
| 10:27:36.091 | CLI invocation on A |
| 10:27:40.393 | OCI accepted the request |
| 10:28:02.730 | OCI started the work request |
| 10:28:05.297 | Last probe showing A in read/write mode |
| 10:28:07.400 | A connection probe failed |
| 10:28:09.552 | Both endpoints reported read-only mode |
| 10:29:09.578 | OCI logged a wait for pending WAL replay |
| 10:29:10.593–10:29:46.240 | OCI removed the original replica relationship |
| 10:29:46.661 | A reported recovery mode |
| 10:30:04.731–10:30:07.027 | Two probes to B failed |
| 10:30:09.442 | B reported read/write mode and A remained read-only. All seven markers matched. |
| 10:31:40.400 | OCI finished adding A as B's replica |
| 10:32:24.664 | Work request SUCCEEDED. Both systems subsequently reported ACTIVE. |

We opened fresh TLS connections to both endpoints in parallel and paused two seconds between probe rounds. The gap between the last read/write observation on A and the first on B was **124.145s**. These were role checks. We did not attempt writes during the transition, so the exact write outage is unknown. The service took 4m 44.3s from acceptance to completion, including 22.3s in the queue.

**Reverse replication.** After OCI confirmed the new roles, we committed a marker on B. The local verification script stopped after the commit while processing psql output. We resumed verification without repeating the insert. A first returned seven rows, then all eight matched, including timestamps. We observed the marker 30.396s after the writer script returned. The interruption limits the precision of that observation.

```text
B · PRIMARY_DB_SYSTEM      pg_is_in_recovery=f  transaction_read_only=off
A · WARM_STANDBY_DB_SYSTEM pg_is_in_recovery=t  transaction_read_only=on
dr04-reverse-20261230T103249Z|2026-12-30 10:32:54.508575+00|00:00:30.531125
Verified the committed marker on a read-only replica.
Write SQLSTATE 25006
Read-only write rejection verified.
```

A separate timed trial used the same continuous polling method as the forward tests. The write transaction on B took 0.140s. The marker was absent on A at 36.838s and visible on read 56 at **37.429s** after commit acknowledgement. All nine marker values and timestamps matched across both regions. This was one timed reverse trial.

The rejected row was absent on both systems. Both still used TLS 1.3 and returned distance 2 with vector 0.8.0. Keep applies and destroys paused while B is primary. Do not use the initial Terraform outputs as a live role lookup.

### Observed switchback

On 2026-12-30 we confirmed B was the only writer and committed a tenth marker there. Both systems returned the same ten markers and timestamps after 52.290s. We paused writes and submitted one switchover request from B targeting A.

| UTC | Event |
|---|---|
| 10:36:41.032 | CLI invocation on B |
| 10:36:45.699 | OCI accepted the request |
| 10:37:26.694 | OCI started the work request |
| 10:37:29.433 | Last read/write observation on B |
| 10:37:31.594 | First failed SQL probe on B |
| 10:37:38.511 | Both endpoints reported read-only mode |
| 10:38:40.706 | OCI logged a wait for pending WAL replay |
| 10:38:42.021–10:39:21.758 | OCI removed the previous replica relationship |
| 10:39:10.314 | B reported recovery mode |
| 10:39:22.113–10:40:47.897 | OCI added B as A's replica |
| 10:39:36.839 | A connection probe failed |
| 10:39:39.073 | A reported read/write mode, B remained read-only and all ten records matched |
| 10:41:31.261 | Work request SUCCEEDED. Both systems subsequently reported ACTIVE with the original source link. |

The last read/write observation on B and the first on A were **129.640s apart**. The probes sampled session modes without writing during the transition. The exact write outage is unknown. OCI took 4m 45.6s from acceptance through completion, including 41.0s in the queue.

After completion we verified TLS 1.3, vector 0.8.0 and the distance result of 2 on both systems. We committed an eleventh marker on A. It was still absent on B at 56.542s and visible on poll 86 at **57.170s** after commit acknowledgement. The marker age below uses database clocks. The polling interval uses one monotonic client clock.

```text
A · PRIMARY_DB_SYSTEM      pg_is_in_recovery=f  transaction_read_only=off
B · WARM_STANDBY_DB_SYSTEM pg_is_in_recovery=t  transaction_read_only=on
dr04-restored-20261230T104148Z|2026-12-30 10:41:48.642008+00|00:00:57.42421
Verified the committed marker on a read-only replica.
ERROR:  cannot execute INSERT in a read-only transaction
Write SQLSTATE 25006
Read-only write rejection verified.
```

All eleven marker values and timestamps matched. Neither system contained the rejected row.

**OpenTofu after return.** The refresh-only plan returned 2 for the computed `time_updated` field on each DB system. The normal plan returned 0 with all 37 managed resources reporting `no-op` and no output changes. Roles and source links matched the original configuration. Neither plan was applied. The stored timestamps therefore remain unchanged.

### Manual role operations outside Terraform

Follow [Oracle's DR sequence](https://docs.oracle.com/en-us/iaas/Content/postgresql/cross-region-replication.htm). Each action below needs its own GO. Budget $0.738/h for both sites during either drill plus actual WAL, transfer and recovery costs. Estimate resynchronization volume before rebuilding. Freeze Terraform applies and destroys and discard saved plans. Set `A`, `B`, `DB_A`, `DB_B` privately. Verify `API_A` and `API_B` against the official regional PostgreSQL HTTPS endpoints including the `/20220915` path.

After **each** operation wait for work request completion, read both roles and links, inspect `tofu plan -refresh-only` privately and record differences in IDs, source, policies and outputs. Stop on uncertainty. Do not edit `replica_of` to change roles. An apply can overwrite data. Only resume after restoring A as primary and B as its replica, verifying both SQL paths and obtaining exit 0 from a fresh `tofu plan -detailed-exitcode`. Investigate exit 2 before considering any state reconciliation.

#### Planned switchover and return

Quiesce writes and verify a synchronized healthy pair and a final marker on both sides. Target zero data loss. With switchover GO run on A.

```sh
oci raw-request --region "$A" --http-method POST --target-uri "$API_A/dbSystems/$DB_A/actions/switchover" --request-body "$(jq -nc --arg id "$DB_B" '{replicaDbSystemId:$id}')"
```

Confirm only B accepts writes. Reconnect using B's local endpoint and CA. Repeat probes with reversed roles and record the interruption. Drain writes again, confirm synchronization and obtain separate return GO before switching back from B.

```sh
oci raw-request --region "$B" --http-method POST --target-uri "$API_B/dbSystems/$DB_B/actions/switchover" --request-body "$(jq -nc --arg id "$DB_A" '{replicaDbSystemId:$id}')"
```

#### Disaster drill · MANUAL / not tested

Fence A from all writers first. Record last known lag and markers. Require explicit acceptance of potential data loss. Replay Pending applies available updates but cannot recover undelivered WAL. Immediate promotion can discard even pending updates. With promotion GO run on B.

```sh
oci raw-request --region "$B" --http-method POST --target-uri "$API_B/dbSystems/$DB_B/actions/changeRoleToStandalone" --request-body '{"changeMode":"REPLAY_PENDING_UPDATES"}'
```

Check B is standalone and the sole reachable writer. Measure recovered markers and downtime. Keep A fenced when it recovers. Verify A is standalone, reconcile divergent data and preserve any required recovery copy. Stop if either system's status is inconsistent. **The following action overwrites A.** Require separate destructive rebuild GO after review.

```sh
oci raw-request --region "$A" --http-method POST --target-uri "$API_A/dbSystems/$DB_A/actions/changeRoleToReplica" --request-body "$(jq -nc --arg id "$DB_B" '{primaryDbSystemId:$id}')"
```

Wait for A to synchronize as B's replica. Verify a new B marker on A. Use the separately approved B-to-A return step above. Terraform reconciliation after promotion remains unverified.

## 📸 OCI Console Screenshots

### Before switchover · 2026-12-30

![Details of the original primary in region A](images/oci_postgresql_warm_standby_oci_console0.jpg)

*Figure 2. Region A hosted the original primary. The single PostgreSQL 16.15 node used 2 OCPUs and 32 GB of memory on E5 Flex.*

![Active remote replica listed on the primary](images/oci_postgresql_warm_standby_oci_console1.jpg)

*Figure 3. The Replicas tab in region A showed one active remote DB system, fk-pg-04-dr.*

![Region B database in the Warm Standby role](images/oci_postgresql_warm_standby_oci_console2.jpg)

*Figure 4. Before switchover, the region B system identified fk-pg-04-primary as its primary. Each site used its own configuration.*

![Current RPO, transaction mode and channel health in region A](images/oci_postgresql_warm_standby_oci_console3.jpg)

*Figure 5. The primary reported a Current RPO of 0 seconds, channel health of 1 and zero inactive replication slots during the displayed interval.*

![Channel health and transaction replay metrics in region B](images/oci_postgresql_warm_standby_oci_console4.jpg)

*Figure 6. The standby reported a healthy replication channel. Last transaction replay lag was approximately 15,000–16,000 ms (15–16 seconds).*

Both dashboards used one-minute intervals. Current RPO and Last transaction replay lag show different measurements. The latter compares when the last transaction was committed on A with when it was replayed on B. These approximate chart readings predate the [SQL timing trials](#time-from-commit-acknowledgement-to-standby-visibility) and cover different transactions.

### After switchover · 2026-12-30

![Region B after promotion to primary during the planned switchover](images/oci_postgresql_warm_standby_oci_console5.jpg)

*Figure 7. The same system shown in Figure 4 became the active primary at 10:32 UTC. Its display name retained the -dr suffix. The subsequent switchback restored its standby role.*

## 🔄 ForceNew and Drift

Subnet, fixed primary address, storage placement, administrator username, major version and per-node detail changes can replace the system. Node count alone cannot perform an in-place scaling operation. See the [replacement table](../../README.md#forcenew-and-replacement). Do not apply a role correction from an old plan.

## 🧹 Cleanup

Confirm original roles and review a destroy plan. With cleanup GO time `tofu destroy` for the whole graph. B must be deleted before A through the source dependency. If OCI requires detachment, stop for separate review. Do not force deletion of A. Budget about $0.738/h plus extras during cleanup. Inventory both regions.

Terminate temporary sessions and remove exported lab keys and CA copies. Preserve operator-owned keys. Keep state until all resources have been accounted for. After approval inventory DB systems, configurations, scheduled and PITR backups, Bastions, clients, boot volumes, VNICs, NSGs, gateways, VCNs and optional IAM grants in every involved region. Record backup source type, size, creation time, retention, estimated expiry, verified deletion and actual charges. Report remaining resources explicitly. Never remove state entries to hide them. The existing compartment, Vault and secret remain.

### Cleanup results

On 2026-12-30 we confirmed A was primary and B was its active standby, inventoried backups and closed both Bastion sessions. After reviewing the destroy plan, we ran one full `tofu destroy` from 10:46:11 to 10:52:12 UTC. OpenTofu deleted B before starting deletion of A. OCI required no manual detachment, promotion or state removal in this run.

```text
Plan: 0 to add, 0 to change, 37 to destroy.
module.standby.oci_psql_db_system.this: Destruction complete after 2m29s
module.primary.oci_psql_db_system.this: Destruction complete after 3m4s
Destroy complete! Resources: 37 destroyed.
```

Independent resources were deleted in parallel. The shared TLS key took 0s at the reported resolution.

| Resource | Region A | Region B |
|---|---:|---:|
| PostgreSQL system | 3m 04s | 2m 29s |
| PostgreSQL configuration | 1s | 2s |
| Client VM | 1m 08s | 58s |
| Bastion | 1m 18s | 1m 09s |
| Client / database subnet | 1s / 2s | 1s / 2s |
| Client / database NSG | 1s / 2s | 3s / 2s |
| Client rules for packages / SSH / PostgreSQL | 1s / 1s / 1s | 2s / 1s / 1s |
| Database ingress rule | 1s | 2s |
| SSH / NSG-only security lists | 1s / 0s | 0s / 0s |
| Private route table | 0s | 1s |
| NAT Gateway / Service Gateway | 1s / 16s | 1s / 5s |
| VCN | 1s | 1s |

`tofu state list` returned no entries. State contained zero resources and zero outputs. A separate inventory in both regions confirmed the following results for this lab.

| Component | Region A | Region B |
|---|---|---|
| DB system and configuration in OCI lists | DELETED | DELETED |
| Bastion and session | DELETED | DELETED |
| VM and boot volume | TERMINATED | TERMINATED |
| VNIC attachment | DETACHED | DETACHED |
| Matching VCN, subnets, route tables, security lists, NSGs and gateways | None | None |
| Active PITR backups | 2 totaling 3 GB | None |

Direct VNIC lookups returned 404 (NotAuthorizedOrNotFound). No optional IAM policy was created. The existing compartment, Vault and secret remained outside the stack.

**Retained backups in A.** The first backup existed before teardown. The second appeared during deletion. Both were ACTIVE after the systems were deleted.

| Created (UTC) | Size | Retention | Estimated expiry (UTC) |
|---|---:|---:|---|
| 2026-12-30 09:36:17 | 1 GB | 7 days | 2027-01-06 09:36:17 |
| 2026-12-30 10:49:32 | 2 GB | 7 days | 2027-01-06 10:49:32 |

The estimates add the reported retention to each creation time. Storage charges may continue until expiry. Actual removal times and final charges remain unverified.

## 🎓 Learning Outcomes

Measure standby visibility and write rejection, explain the RPO trade-off and distinguish reversible planned switchover from a destructive replica rebuild.

## 🌐 Learn More

[Training examples](../README.md) · [Verification record](../../docs/validation.md) · [FoggyKitchen.com](https://foggykitchen.com/)

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**. See [LICENSE](../../LICENSE).

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
