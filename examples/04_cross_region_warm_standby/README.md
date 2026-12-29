# Example 04 — Cross-region warm standby

Follow a committed PostgreSQL row into a second region, verify extension parity and rehearse the decisions involved in changing writers.

This independent **Terraform/OpenTofu** lab belongs to the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Its evidence level is **STATIC**. Deployment, SQL checks, screenshots and drills are pending owner GO.

---

## 🧭 Architecture Overview

[![Cross-region warm standby](images/oci_postgresql_warm_standby_architecture.png)](images/oci_postgresql_warm_standby_architecture.svg)

*Figure 1. Independent private sites and a logical replication path between two PostgreSQL systems.*

A and B each use a private VCN, client, Bastion, AD-local storage and a regional configuration allowing `vector`. Both have 2 OCPUs and 32 GB so either can act as primary. Users replicate from A. Configuration objects do not replicate. No DRG or RPC is provisioned. The service network path is **unverified**. Stop if peering is required. There is no automatic failover between regions.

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
| Apply to ACTIVE and second plan exit code | Pending owner GO |
| Recovery drill and post-drill plan | Pending owner GO |
| Destroy and residual inventory | Pending owner GO |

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

### Manual role operations outside Terraform · pending owner GO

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

Pending owner GO. Capture both roles, RPO and channel health, extension settings and any approved role changes. Mask account details, identifiers, private addresses and hostnames. Put sanitized screenshots under `images/` with numbered captions. Record SQL output as sanitized text.

## 🔄 ForceNew and Drift

Subnet, fixed primary address, storage placement, administrator username, major version and per-node detail changes can replace the system. Node count alone cannot perform an in-place scaling operation. See the [replacement table](../../README.md#forcenew-and-replacement). Do not apply a role correction from an old plan.

## 🧹 Cleanup

Confirm original roles and review a destroy plan. With cleanup GO time `tofu destroy` for the whole graph. B must be deleted before A through the source dependency. If OCI requires detachment, stop for separate review. Do not force deletion of A. Budget about $0.738/h plus extras during cleanup. Inventory both regions.

Terminate temporary sessions and remove exported lab keys and CA copies. Preserve operator-owned keys. Keep state until all resources have been accounted for. After approval inventory DB systems, configurations, scheduled and PITR backups, Bastions, clients, boot volumes, VNICs, NSGs, gateways, VCNs and optional IAM grants in every involved region. Record backup source type, size, creation time, retention, estimated expiry, verified deletion and actual charges. Report remaining resources explicitly. Never remove state entries to hide them. The existing compartment, Vault and secret remain.

## 🎓 Learning Outcomes

Measure standby visibility and write rejection, explain the RPO trade-off and distinguish reversible planned switchover from a destructive replica rebuild.

## 🌐 Learn More

[Training examples](../README.md) · [Verification record](../../docs/validation.md) · [FoggyKitchen.com](https://foggykitchen.com/)

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**. See [LICENSE](../../LICENSE).

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
