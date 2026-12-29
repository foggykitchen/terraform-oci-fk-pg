# Example 03 — Same-region HA and read replicas

Write to the primary, verify the row through the reader endpoint and measure reconnection after a controlled failover.

This independent **Terraform/OpenTofu** lab belongs to the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Its evidence level is **STATIC**. Deployment, SQL checks, screenshots and drills are pending owner GO.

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

### Manual failover outside Terraform · pending owner GO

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

## 📸 OCI Console Screenshots

Pending owner GO. Capture node placement, endpoints and the new primary after failover. Mask account details, identifiers, private addresses and hostnames. Put sanitized screenshots under `images/` with numbered captions. Record SQL output as sanitized text.

## 🔄 ForceNew and Drift

Subnet, fixed primary address, storage placement, administrator username, major version and per-node detail changes can replace the system. Node count alone cannot perform an in-place scaling operation. See the [replacement table](../../README.md#forcenew-and-replacement). Do not apply a role correction from an old plan.

## 🧹 Cleanup

After confirming roles and reviewing a destroy plan, time one approved `tofu destroy` for the whole lab. Allow about $0.525/h plus extras until deletion completes.

Terminate temporary sessions and remove exported lab keys and CA copies. Preserve operator-owned keys. Keep state until all resources have been accounted for. After approval inventory DB systems, configurations, scheduled and PITR backups, Bastions, clients, boot volumes, VNICs, NSGs, gateways, VCNs and optional IAM grants in every involved region. Record backup source type, size, creation time, retention, estimated expiry, verified deletion and actual charges. Report remaining resources explicitly. Never remove state entries to hide them. The existing compartment, Vault and secret remain.

## 🎓 Learning Outcomes

Distinguish local reader routing from regional disaster recovery, verify TLS and write rejection, and measure client recovery independently of service status.

## 🌐 Learn More

[Training examples](../README.md) · [Verification record](../../docs/validation.md) · [FoggyKitchen.com](https://foggykitchen.com/)

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**. See [LICENSE](../../LICENSE).

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
