# Example 03 — Same-region HA and read replicas

Write to the primary, verify the row through the reader endpoint and measure reconnection after a controlled failover.

This independent **Terraform/OpenTofu** lab belongs to the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Its evidence level is **RUNTIME** for the [SQL checks](#pre-failover-sql-results) and [controlled failover](#observed-failover). On 2026-12-30, OpenTofu reported three ACTIVE nodes across three availability domains, one primary and two replicas.

---

## 🧭 Architecture Overview

[![Same-region HA and read replicas](images/oci_postgresql_same_region_ha_architecture.png)](images/oci_postgresql_same_region_ha_architecture.svg)

*Figure 1. One private DB system with separate writer and reader endpoints and shared regional storage.*

Three nodes give two readers so one can remain a reader during promotion. In a multi-AD region the service manages placement. Verify the actual distribution. Two nodes save one node's compute cost but leave a single promotion candidate. All database traffic comes from the private client. Bastion provides SSH access only.

## Compared with ADB and BaseDB

| PostgreSQL | ADB training | BaseDB training | Operational distinction |
|---|---|---|---|
| Multi-node HA | [Local Data Guard](https://github.com/foggykitchen/terraform-oci-fk-adb/tree/master/training/lesson5_adb_with_local_data_guard) | [Same-region Data Guard](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/main/examples/02_same_region_data_guard) | One system shares storage. Automatic node failover, published RPO zero. No DR switchover between nodes. |
| Warm standby | [Remote Data Guard](https://github.com/foggykitchen/terraform-oci-fk-adb/tree/master/training/lesson11_adb_with_remote_data_guard) | [Cross-region Data Guard](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/main/examples/03_cross_region_data_guard) | Separate DB systems use asynchronous WAL. Manual promotion or planned switchover. An optional RPO threshold can suspend writes. |

These lessons compare recovery goals. PostgreSQL uses its own [HA and DR mechanisms](../../docs/design/ha-dr-v0.2.0.md).

## 🧩 Module Composition

| Component | Source | Responsibility |
|---|---|---|
| Database | [Local PostgreSQL module](../../README.md) | One PostgreSQL 16 system with regional storage and reader access |
| Network | [VCN v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vcn/tree/v0.3.0) | Private IPv4 subnets, NAT and Service Gateways |
| Access rules | [NSG v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-nsg/tree/v0.2.0) | Client and DB groups |
| Session endpoint | [Bastion v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-bastion-service/tree/v0.2.0) | One per region in the client subnet |
| SQL client | [Compute v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-compute/tree/v0.3.0) | Private Oracle Linux 9 VM |
| Optional IAM | [Policy v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-policy/tree/v0.2.0) | Provisioning group access in the existing compartment |

## 📂 Files by Responsibility

- [postgresql.tf](postgresql.tf) wires the database to [network.tf](network.tf) and [nsgs.tf](nsgs.tf).
- [bastion.tf](bastion.tf) and [compute.tf](compute.tf) provide private operator access.
- [providers.tf](providers.tf) maps regions. [datasources.tf](datasources.tf) discovers the IAM home region.
- [policy.tf](policy.tf) defines optional grants. [tls.tf](tls.tf) handles SSH keys.
- [variables.tf](variables.tf), [locals.tf](locals.tf) and [outputs.tf](outputs.tf) define the lab interface.
- [tests/oci9.tftest.hcl](tests/oci9.tftest.hcl) checks mocked plans. [sql/](sql/) contains operator-run probes.

## 📋 Requirements and Costs

Use Terraform or OpenTofu 1.11+, oracle/oci 9.12.1 through 9.x, hashicorp/tls 4.x, OCI CLI, SSH, jq and psql 13 or later. Use an existing sandbox compartment, a versioned Vault secret and one trusted operator IPv4 /32. Confirm service availability, free private addresses and quotas.

**Estimate only** · Three nodes and one client cost about $0.525/h, or $1.05–1.57 for 2–3 hours. See [rates and assumptions](../../docs/design/ha-dr-v0.2.0.md). Add actual database VPUs, backup retention, WAL, transfer, Vault charges and cleanup time. Each live step below, including each read, session, SQL run, role action and cleanup, needs a fresh cost statement and separate owner GO. Read-only calls have negligible expected incremental cost. Compute and storage continue throughout drills and deletion.

## ✅ Offline Validation

Before adding private inputs, run from this directory. Initialization downloads dependencies. Tests use mock providers.

```sh
tofu fmt -check -recursive
tofu init -backend=false
tofu validate
tofu test
```

## ⚙️ Configuration

Copy [terraform.tfvars.example](terraform.tfvars.example) to ignored `terraform.tfvars`. Replace every placeholder privately. Choose a multi-AD `region`, a private /16 `vcn_cidr` and 2–8 nodes (`instance_count`, default 3). Supply an SSH public key or protect the generated RSA-4096 private key in state. Never commit inputs, plans, credentials, exported keys, endpoint details or unredacted images.

### IAM

Follow [Oracle's policy guide](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm). Grant the operator PostgreSQL, network, compute and Bastion permissions. Leave `provisioning_group_id` null if permissions exist. Otherwise review the optional home-region policy carefully. It grants the group access to vaults and secret contents throughout this compartment. The module passes the secret ID and version without fetching the password. Verify access to read connection details and perform failover before scheduling the drill.

## 🚀 Deployment Steps

1. Refresh pricing and obtain approval. Confirm the eligible shapes, placement and PostgreSQL 16 configuration in each target region with separately approved reads.
2. Run `tofu plan` privately. Review all costs, ACLs and replacement actions. Stop on any unexpected change.
3. With deployment GO, time `tofu apply`. Wait for ACTIVE and record elapsed time. Inspect node placement and reader endpoint availability.
4. With another GO, run `tofu plan -detailed-exitcode`. Record the exit code. Expect 0. Stop on 1 (error) or 2 (changes) and investigate. Check the primary's PITR state and recovery window separately when available.

## 📤 Outputs

Use `bastion_id` and `client_ip` for SSH. `primary_endpoint`, `reader_endpoint`, `connection_hint` and `ca_certificate` support TLS. Compare `db_system_id`, `system_role`, `primary_instance_id` and `replica_instance_ids` with fresh service reads. SSH outputs are shown below.

## ⏱️ Timings

| Measurement | Result |
|---|---|
| `tofu apply 03.tfplan` (OpenTofu 1.11.6, OCI 9.16.0) | 7m 55s total, including 7m 46s for the DB system. 18 added, 0 changed, 0 destroyed. |
| Post-deployment `tofu plan -detailed-exitcode` | 4s, exit 0. No changes detected before failover. |
| Controlled failover from AD-2 to AD-1 | First successful primary read after interruption at approximately 21.5s and confirmed write at 22.6s from CLI invocation |
| Post-failover `tofu plan -detailed-exitcode` | 4s, exit 2. Two output changes, no infrastructure actions. |
| `tofu plan -refresh-only -detailed-exitcode` | 4s, exit 2. Confirmed the two role outputs and the DB system timestamp. |
| `tofu apply` of the saved refresh-only plan | 1.1s, exit 0. Updated state only. |
| Final `tofu plan -detailed-exitcode` | 3.1s, exit 0. All 18 managed resources unchanged, no remaining drift or output changes. |
| Bastion session termination | 8s, confirmed DELETED |
| `tofu plan -destroy -detailed-exitcode` | 4.5s, exit 2. Reviewed 18 deletions with no additions or changes. |
| `tofu destroy` | 6m 01s, exit 0. PostgreSQL took 5m 46s. [Two PITR backups remained](#cleanup-results). |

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
tofu output -raw ca_certificate > "$WORK/ca.pem"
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

```sh
PGHOST='<primary-fqdn>' PGPORT='<port>' psql -X -W -v marker="$MARKER" -f 01_writer.sql
PGHOST='<reader-fqdn>' PGPORT='<port>' psql -X -W -v marker="$MARKER" -f 02_reader.sql
```

Confirm TLS on each connection. Expect one matching marker, recovery true, read-only on and SQLSTATE `25006` on the second connection. The test rolls back the probe even if a write unexpectedly succeeds. A missing marker can mean delayed visibility. Record elapsed time, verify the role and repeat only the reader probe with approval. Do not equate marker age with service RPO.

### Pre-failover SQL results

On 2026-12-30 we used a 60-minute OCI Bastion port forwarding session to reach the private Oracle Linux 9 client over SSH. From there, psql 13.23 connected to each endpoint on TCP 5432 with the system CA and `sslmode=verify-full`. The automated run used a temporary password file in memory-backed storage on the client and removed it on exit. The excerpts below omit network and account identifiers.

**Primary endpoint** · [01_writer.sql](sql/01_writer.sql) created the probe table and committed one marker.

```text
version|pg_is_in_recovery|current_setting
PostgreSQL 16.15 OCI Optimized, 64-bit|f|off
ssl|version|cipher
t|TLSv1.3|TLS_AES_256_GCM_SHA384
marker|written_at
ha03-20261230T085959Z|2026-12-30 08:59:59.935395+00
INSERT 0 1
COMMIT
writer_lsn
0/18C9610
```

**Reader endpoint** · The first [02_reader.sql](sql/02_reader.sql) connection reported recovery mode and read-only access. The newly created table was not yet visible.

```text
psql:02_reader.sql:6: ERROR:  relation "public.fk_pg_03_probe" does not exist
```

We retried only the reader script with the original marker. It returned the committed row, rejected the test insert with SQLSTATE `25006` and exited successfully after rollback. The marker was 8.89 seconds old at the successful read. That interval includes the time before retrying and does not measure replication lag.

```text
ssl|version|cipher
t|TLSv1.3|TLS_AES_256_GCM_SHA384
in_recovery|read_only
t|on
marker|written_at|marker_age
ha03-20261230T085959Z|2026-12-30 08:59:59.935395+00|00:00:08.888565
Verified the committed marker on a read-only replica.
BEGIN
psql:02_reader.sql:20: ERROR:  cannot execute INSERT in a read-only transaction
ROLLBACK
Write SQLSTATE 25006
Read-only write rejection verified.
```

**Final check** · We counted both marker values on each endpoint. Each returned one committed row and zero rows for the rejected insert. The reader endpoint can route connections to different replicas. This check covers endpoint behavior and does not establish visibility on every individual node.

```sql
SELECT pg_is_in_recovery() AS in_recovery,
       current_setting('transaction_read_only') AS read_only,
       count(*) FILTER (WHERE marker = :'marker') AS committed_rows,
       count(*) FILTER (WHERE marker = :'marker' || '-rejected') AS rejected_rows
FROM public.fk_pg_03_probe;
```

```text
primary_endpoint
in_recovery|read_only|committed_rows|rejected_rows
f|off|1|0

reader_endpoint
in_recovery|read_only|committed_rows|rejected_rows
t|on|1|0
```

### Manual failover outside Terraform

Budget another $0.525 per running hour plus extras. Schedule downtime. From the operator workstation set `REGION` and `DB_ID` privately. Record the primary ID, other node IDs, both DNS names and addresses before and after the operation. The replicas API lists remote systems. Identify local readers by excluding the current primary from the instance list.

```sh
oci psql db-system get --region "$REGION" --db-system-id "$DB_ID" --query 'data.instances[].id'
oci psql db-system get-primary-db-instance --region "$REGION" --db-system-id "$DB_ID"
oci psql connection-details get --region "$REGION" --db-system-id "$DB_ID"
```

Choose a healthy reader as `TARGET_READER_ID`. Commit a fresh marker, pause writes, keep a session open and start the clock. Only after explicit failover GO run once.

```sh
oci psql db-system failover --region "$REGION" --db-system-id "$DB_ID" --db-instance-id "$TARGET_READER_ID"
```

Record disconnects, first successful TLS reconnect and first successful write, new primary ID and endpoint changes. Check the original marker on the new writer and repeat both SQL probes. Compare measured recovery with [Oracle's HA objectives](https://docs.oracle.com/en-us/iaas/Content/postgresql/high-availability.htm). A controlled drill cannot establish an availability SLA.

With separate approvals inspect `tofu plan -refresh-only` for output changes and repeat `tofu plan -detailed-exitcode`. Record any drift. Review a refresh-only apply separately if only computed IDs changed. Require a clean normal plan before resuming automation. Never use Terraform to force the original writer back.

### Observed failover

On 2026-12-30 we committed a fresh marker on AD-2, kept a psql session open and requested promotion of the AD-1 replica once. OCI subsequently reported all three nodes ACTIVE. The target node ID matched the new primary. AD-2 and AD-3 were replicas.

Both endpoint FQDNs, ports, the primary endpoint IP and the CA certificate stayed unchanged. OCI did not report an IP for the reader endpoint in either connection-details response.

The client made fresh TLS connections with `verify-full` about once per second, with a two-second connect timeout. The CLI ran on the operator workstation and SQL probes ran on the private client. Times relative to dispatch are approximate because the clocks were separate. These selected UTC events show the interruption and recovery.

```text
09:02:12.320  failover CLI started
09:02:13.104  CLI exited 0
09:02:19.660  last successful read before interruption
09:02:20.661  existing psql session observed closed (exit 2)
09:02:22.670  fresh connection probe failed
09:02:33.808  primary read succeeded, original marker present
09:02:33.818  first write probe failed
09:02:34.884  retry confirmed one inserted row
```

The first successful read came **13.1 seconds** after the client observed the disconnect. The first confirmed write came **14.2 seconds** after that disconnect. The application had to reconnect. The pre-failover marker survived this drill.

We repeated both SQL scripts with a new marker. The reader initially refused the connection. Retrying just the reader succeeded. Both endpoints returned the markers committed immediately before and after the role change.

```text
primary_endpoint
PostgreSQL 16.15 OCI Optimized, 64-bit|f|off
t|TLSv1.3|TLS_AES_256_GCM_SHA384
INSERT 0 1
COMMIT

reader_endpoint
t|TLSv1.3|TLS_AES_256_GCM_SHA384
in_recovery|read_only
t|on
Verified the committed marker on a read-only replica.
Write SQLSTATE 25006
Read-only write rejection verified.

marker
ha03-20261230T090211Z
ha03-20261230T090211Z-after
(2 rows)
```

**Reader availability** · Two of six additional fresh connections returned `Connection refused` even though the system was ACTIVE. A later series of 12 fresh connections succeeded 12 times. Each reported recovery mode, read-only access and one matching marker. We did not isolate the cause of the refusals. Check both endpoints independently and use bounded reconnect retries.

### Post-failover plan

On 2026-12-30 the normal plan returned exit code 2. Inspection of the saved plan with `tofu show -json` confirmed that all 18 managed resources had the action `no-op`. The only observed DB system drift was the computed `time_updated` timestamp. OpenTofu proposed updating two outputs. The table maps the node IDs to availability domains.

| Output | State before refresh | State verified after refresh |
|---|---|---|
| `primary_instance_id` | AD-2 | AD-1 |
| `replica_instance_ids` | AD-1, AD-3 | AD-2, AD-3 |

### Reconciling state after failover

The initial plan left the previous primary ID in state. On 2026-12-30 we saved a separate refresh-only plan and checked it privately. Its two output values matched the normal plan. The only changed resource attribute was `time_updated`. We applied the reviewed refresh-only plan and verified the stored IDs against their availability domains. AD-1 remained primary, with AD-2 and AD-3 as replicas.

The following commands use local filenames for the private plans. Review each plan before proceeding. Exit code 2 indicates a difference to inspect. Stop on errors or unexpected changes. Always check live roles before selecting a new failover target.

```sh
umask 077
mkdir -p .local
tofu plan -refresh-only -detailed-exitcode -out=.local/refresh.tfplan
tofu show .local/refresh.tfplan
# After review and approval, apply only the saved refresh-only plan.
tofu apply .local/refresh.tfplan
tofu plan -detailed-exitcode -out=.local/verify.tfplan
```

The apply and final plan reported the following results.

```text
Apply complete! Resources: 0 added, 0 changed, 0 destroyed.
No changes. Your infrastructure matches the configuration.
```

Inspection of the final plan with `tofu show -json` confirmed 18 managed resources with action `no-op`, zero resource drift entries and zero changed outputs.

## 📸 OCI Console Screenshots

![Database system nodes before failover with the primary in AD-2](images/oci_postgresql_same_region_ha_oci_console1.jpg)

*Figure 2. Before failover, the primary ran in AD-2 and the replicas ran in AD-3 and AD-1. All three nodes were Active.*

![Multi-node PostgreSQL system with reader endpoint enabled](images/oci_postgresql_same_region_ha_oci_console2.jpg)

*Figure 3. PostgreSQL 16.15 exposed separate primary and reader hostnames. Standalone describes the role of the whole DB system. Within that system, three nodes shared regional storage.*

![Database system nodes after promotion of the AD-1 replica](images/oci_postgresql_same_region_ha_oci_console3.jpg)

*Figure 4. After failover, AD-1 served as primary and AD-2 became a replica. AD-3 remained a replica. The three node IDs matched Figure 2 before redaction.*

### Point-in-time recovery before cleanup

On 2026-12-30, the PostgreSQL `GetDbSystemPitrDetails` API reported `ACTIVE` with one recovery window from 08:48:27 to 09:14:37 UTC. The window spanned the failover at 09:02 UTC. The system had a seven-day STANDARD PITR policy. The backup inventory showed one ACTIVE PITR backup with seven-day retention before teardown. We did not perform a restore.

## 🔄 ForceNew and Drift

Subnet, fixed primary address, storage placement, administrator username, major version and per-node detail changes can replace the system. Node count alone cannot perform an in-place scaling operation. See the [replacement table](../../README.md#forcenew-and-replacement). Do not apply a role correction from an old plan.

## 🧹 Cleanup

After confirming roles and reviewing a destroy plan, time one approved `tofu destroy` for the whole lab. Allow about $0.525/h plus extras until deletion completes.

Terminate temporary sessions and remove exported lab keys and CA copies. Preserve operator-owned keys. Keep state until all resources have been accounted for. After approval inventory DB systems, configurations, scheduled and PITR backups, Bastions, clients, boot volumes, VNICs, NSGs, gateways, VCNs and optional IAM grants in every involved region. Record backup source type, size, creation time, retention, estimated expiry, verified deletion and actual charges. Report remaining resources explicitly. Never remove state entries to hide them. The existing compartment, Vault and secret remain.

### Cleanup results

On 2026-12-30 we terminated the port forwarding session, reviewed the destroy plan and ran one full `tofu destroy`. The existing compartment, Vault and secret were outside this stack. The optional IAM policy was disabled.

```text
Plan: 0 to add, 0 to change, 18 to destroy.
module.pg.oci_psql_db_system.this: Destruction complete after 5m46s
Destroy complete! Resources: 18 destroyed.
```

`tofu state list` returned no entries. The state contained zero resources and zero outputs. A separate OCI inventory confirmed the following results for this lab.

| Component | Observed after teardown |
|---|---|
| PostgreSQL | DB system DELETED. No lab-specific configuration found. |
| Access | Bastion and session DELETED. Client VM and boot volume TERMINATED. |
| Client networking | VNIC attachment DETACHED. Direct VNIC lookup returned 404 (NotAuthorizedOrNotFound). |
| Network | No matching VCN, subnets, NSGs, security lists, route table, NAT Gateway or Service Gateway remained in the inventory. |
| Backups | Two ACTIVE PITR backups remained outside OpenTofu state. One existed before teardown and one appeared during deletion. |

| Created (UTC) | Size | Retention | Estimated expiry (UTC) |
|---|---:|---:|---|
| 2026-12-30 08:47:48 | 1 GB | 7 days | 2027-01-06 08:47:48 |
| 2026-12-30 09:16:36 | 1 GB | 7 days | 2027-01-06 09:16:36 |

The estimates add the reported retention period to each creation time. Verify deletion in the backup inventory after those times. Storage charges may continue until expiry. Actual deletion times and final charges remain unverified.

## 🎓 Learning Outcomes

Distinguish local reader routing from regional disaster recovery, verify TLS and write rejection, and measure client recovery independently of service status.

## 🌐 Learn More

[Training examples](../README.md) · [Verification record](../../docs/validation.md) · [FoggyKitchen.com](https://foggykitchen.com/)

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**. See [LICENSE](../../LICENSE).

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
