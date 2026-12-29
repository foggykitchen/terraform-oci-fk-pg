# Example 01: Private PostgreSQL with a Vault Secret

Create a private PostgreSQL database with a versioned Vault secret and verify TLS from an Oracle Linux client.

This independent **Terraform/OpenTofu** example is part of the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Run it directly from this directory in the repository checkout.

---

## 🧭 Architecture Overview

[![Private access to PostgreSQL 16 through OCI Bastion and an Oracle Linux client, with an existing OCI Vault secret](images/oci_postgresql_private_access_architecture.png)](images/oci_postgresql_private_access_architecture.svg)

*Figure 1. Private PostgreSQL access in the default Frankfurt region. The Bastion endpoint shares the client subnet. The dashed arrow represents the Vault secret reference.*

The [network module](network.tf) creates a VCN with two private IPv4 subnets, NAT and Service Gateways and no Internet Gateway. OCI Bastion accepts one operator /32. The [Bastion endpoint](https://docs.oracle.com/en/solutions/use-bastion-service/index.html) and the Oracle Linux VM share the client subnet. Its security list permits TCP 22 egress within that subnet. The client NSG permits SSH ingress only from the endpoint’s private `/32`. The client can reach HTTPS repositories and the DB subnet on TCP 5432. The database NSG accepts 5432 only from the client NSG. Neither the VM nor the database has a public IP.

PostgreSQL 16 runs on one E5 Flex OCPU with 16 GB memory, regional storage, seven-day PITR and daily backups retained for seven days. The root module receives the secret OCID and version. [Vault v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vault/tree/v0.3.0) creates a vault, so this existing-secret path consumes its outputs from a separate stack or equivalent existing resources.

## 🧩 Module Composition

| File | Module | Responsibility |
|---|---|---|
| [network.tf](network.tf) | [terraform-oci-fk-vcn v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vcn/tree/v0.3.0) | VCN, private subnets, gateways, routing and security lists |
| [nsgs.tf](nsgs.tf) | [terraform-oci-fk-nsg v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-nsg/tree/v0.2.0) | Client and database network security groups |
| [bastion.tf](bastion.tf) | [terraform-oci-fk-bastion-service v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-bastion-service/tree/v0.2.0) | OCI Bastion and operator allow list |
| [compute.tf](compute.tf) | [terraform-oci-fk-compute v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-compute/tree/v0.3.0) | Private Oracle Linux 9 client |
| [policy.tf](policy.tf) | [terraform-oci-fk-policy v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-policy/tree/v0.2.0) | Optional provisioning group access to Vault |
| [postgresql.tf](postgresql.tf) | [terraform-oci-fk-pg](../../README.md) | PostgreSQL 16 system |

## 📂 Files by Responsibility

- [tls.tf](tls.tf) generates an RSA-4096 key pair when no SSH public key is supplied.
- [providers.tf](providers.tf) configures the deployment and home regions.
- [locals.tf](locals.tf) defines names, subnet ranges and port settings.
- [variables.tf](variables.tf) and [terraform.tfvars.example](terraform.tfvars.example) describe the required inputs.
- [outputs.tf](outputs.tf) exposes connection and resource details.
- [tests/oci9.tftest.hcl](tests/oci9.tftest.hcl) checks a mocked plan.

## 📋 Requirements and Costs

Use OpenTofu or Terraform 1.11 or later with OCI provider 9.12.1 or later within major version 9 and `hashicorp/tls ~> 4.0`. The mocked tests use OpenTofu.

**Costs are unverified.** The owner must validate the [estimate and staged approvals](../../docs/validation.md) before live work. Each tenancy read, deployment, session, SQL step and cleanup requires separate approval and a cost statement.

## ⚙️ Configuration

Use a dedicated existing compartment and a versioned password secret there. Supply the secret OCID and version. The Vault OCID and master encryption key OCID used in [ADB lesson 7](https://github.com/foggykitchen/terraform-oci-fk-adb/tree/v2.0.0/training/lesson7_adb_with_oci_vault) and [BaseDB example 04](https://github.com/foggykitchen/terraform-oci-fk-basedb/tree/v0.2.1/examples/04_single_primary_with_cmk) serve a different purpose and cannot replace these inputs.

By default the TLS provider generates an SSH key pair during deployment. **The private key is stored in state.** Protect state and saved plans. To keep the private key outside state, set `ssh_public_key` to an existing OpenSSH public key before deployment.

Set `region` for the network, Bastion, client and PostgreSQL modules (`oci.target`). The optional IAM policy uses `oci.home`. [Region subscriptions](datasources.tf) supply the tenancy home region unless you set `home_region` explicitly. Copy `terraform.tfvars.example` to an ignored `terraform.tfvars` and replace placeholders privately. Do not store the database password here.

### IAM

Arrange [PostgreSQL provisioning permissions](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm), network, compute and Bastion access first. Leave `provisioning_group_id` null when grants already exist. Otherwise the optional policy module uses the tenancy home region and grants that group read access to vaults and secret-family **throughout the chosen compartment**, including secret contents. Review scope and IAM propagation before use. The operator needs rights to manage that policy. No separate PostgreSQL service grant was verified. The stack never reads secret values.

## ✅ Offline Validation

Run these checks before adding live inputs. Initialization downloads dependencies. The mocked plan requires no tenancy access.

```sh
tofu init -backend=false
tofu validate
tofu test
```

## 🚀 Deployment Steps

1. Confirm the region, supported shape and permissions using the [live validation checklist](../../docs/validation.md).
2. After approval, review `tofu plan` privately. Check the operator CIDR, absence of public IPs, optional policy scope and estimated charges.
3. With separate deployment approval, run `tofu apply` in this directory. Wait for ACTIVE and confirm a second approved plan reports no changes.

## 📤 Outputs

| Output | Use |
|---|---|
| `ssh_public_key` | Public key for the Bastion session and VM |
| `ssh_private_key_pem` | Sensitive generated key, null with an external public key |
| `bastion_id`, `client_ip` | Select the Bastion and private SSH target |
| `db_system_id`, `configuration_id` | Identify the system and optional configuration |
| `primary_endpoint`, `connection_hint` | Find the private hostname, port and password-free URI |
| `ca_certificate` | Verify the server certificate |

## ⏱️ Deployment Timings

Example 01 in `eu-frankfurt-1` on 2026-12-29 with OpenTofu 1.11.6, OCI 9.16.0 and TLS 4.4.2. The initial attempt stopped during planning because the workstation lost IPv4 connectivity. The apply time covers the successful retry. The destroy time includes its internal plan. Both exclude separate preflight plans.

| Component | `tofu apply` | `tofu destroy` |
|---|---:|---:|
| Entire example | ~6 min 29 s | 6 min 00 s |
| Oracle Linux client | 37 s | 57 s |
| OCI Bastion | 1 min 19 s | 1 min 56 s |
| PostgreSQL DB system | 6 min 22 s | 5 min 39 s |

OpenTofu processes independent resources in parallel. Individual durations do not add up to the total. Measurements are rounded to the nearest second.

## 🖥️ OCI Console and Runtime Verification

**DEPLOYED on 2026-12-29.** OpenTofu added 18 resources, changed 0 and destroyed 0. The provider reported one ACTIVE PostgreSQL 16 system with a primary endpoint on port 5432, a CA certificate, DAILY backups and STANDARD PITR. The OCI Console also showed an active 1 GB automatic backup. A restore and the available recovery window remain unverified.

### RUNTIME verification — 2026-12-29

A one-hour OCI Bastion port forwarding session reached the private Oracle Linux 9.8 VM over SSH. The test used the SSH client’s `-W` forwarding option through Bastion. The local port forwarding procedure below is an interactive alternative.

On the VM, we installed the PostgreSQL 13.23 client and verified the database hostname and service CA with OpenSSL. We then connected as `fkadmin` with `sslmode=verify-full` and ran read-only checks. The following transcript uses placeholders for the private hostname and address. The command shows the CA as `ca.pem` for readability.

```text
$ psql --version
psql (PostgreSQL) 13.23

$ psql -X -w -v ON_ERROR_STOP=1 -P pager=off -a "host=<private-fqdn> port=5432 dbname=postgres user=fkadmin sslmode=verify-full sslrootcert=ca.pem connect_timeout=12"
\conninfo
You are connected to database "postgres" as user "fkadmin" on host "<private-fqdn>" (address "<private-ip>") at port "5432".
SSL connection (protocol: TLSv1.3, cipher: TLS_AES_256_GCM_SHA384, bits: 256, compression: off)
SELECT version();
                version
----------------------------------------
 PostgreSQL 16.15 OCI Optimized, 64-bit
(1 row)

SELECT current_database(), current_user;
 current_database | current_user
------------------+--------------
 postgres         | fkadmin
(1 row)

SHOW ssl;
 ssl
-----
 on
(1 row)

SHOW server_version;
 server_version
----------------
 16.15
(1 row)

SELECT ssl, version, cipher, bits FROM pg_stat_ssl WHERE pid = pg_backend_pid();
 ssl | version |         cipher         | bits
-----+---------+------------------------+------
 t   | TLSv1.3 | TLS_AES_256_GCM_SHA384 |  256
(1 row)
```

`SHOW ssl` reports the server setting. The row from `pg_stat_ssl` confirms that this connection used TLS 1.3 with a 256-bit cipher. The test did not perform a restore or verify the earliest available recovery time.

### Reproduce the connection

After deployment, export only the public key for the Bastion session. For a generated key, save the private key directly to a protected file in this directory.

```sh
umask 077
tofu output -raw ssh_public_key > client-ssh.pub
# Skip the next two lines for an external key and set SSH_KEY to its private key path.
export SSH_KEY="$(mktemp ./client-ssh.XXXXXX)"
tofu output -raw ssh_private_key_pem > "$SSH_KEY"
```

1. Create an OCI Bastion **port forwarding** session to the private client IP on port 22 using `client-ssh.pub`. Copy the console SSH command, bind the local tunnel to 127.0.0.1 port 2222, and use `"$SSH_KEY"` as the identity file. Set the same path in the second terminal. Keep that session open. Verify the client host key independently.
2. In the example directory, transfer the CA over that tunnel. Never commit the PEM file.

```sh
umask 077
tofu output -raw ca_certificate > ca.pem
scp -P 2222 -i "$SSH_KEY" ca.pem opc@127.0.0.1:ca.pem
ssh -p 2222 -i "$SSH_KEY" opc@127.0.0.1
```

3. On the client, install a PostgreSQL client if needed (`sudo dnf install postgresql`). Set PGHOST to the FQDN from primary_endpoint. Use a secure interactive password prompt and the authorized credential process. Never put a password on a command line.

```sh
export PGHOST='<primary FQDN>' PGPORT=5432 PGUSER=fkadmin PGDATABASE=postgres
psql -W "sslmode=verify-full sslrootcert=ca.pem"
```

Run the commands shown in the transcript. Always use the database FQDN for certificate verification.

## 📸 OCI Console Screenshots

These screenshots document the 2026-12-29 deployment. Resource identifiers, individual IP addresses, hostnames and account details are masked. The subnet ranges match the example configuration.

<details>
<summary><strong>Network and access controls · 01–05</strong></summary>

**01 · Private regional subnets**

The client and database subnets are both private. The Bastion endpoint shares the client subnet.

![Private regional subnets](images/oci_postgresql_private_access_oci_console1.jpg)

**02 · Private route table**

The default route uses the NAT Gateway. Traffic to Oracle services in Frankfurt uses the Service Gateway.

![Private route table](images/oci_postgresql_private_access_oci_console2.jpg)

**03 · Database NSG ingress**

The stateful rule accepts TCP 5432 from the client NSG.

![Database NSG ingress](images/oci_postgresql_private_access_oci_console3.jpg)

**04 · Bastion endpoint**

The active Bastion targets the client subnet and allows a maximum session duration of three hours.

![Bastion endpoint](images/oci_postgresql_private_access_oci_console4.jpg)

**05 · Private client**

The running E4 Flex instance has one OCPU, 8 GB of memory and no public IP.

![Private client](images/oci_postgresql_private_access_oci_console5.jpg)

</details>

<details>
<summary><strong>Credentials and database · 06–09</strong></summary>

**06 · Vault secret versions**

Version 1 was current during the test. The secret was managed separately from the example.

![Vault secret versions](images/oci_postgresql_private_access_oci_console6.jpg)

**07 · PostgreSQL DB system**

The single-node system ran PostgreSQL 16.15 on E5 Flex with one OCPU, 16 GB of memory and the 75K IOPS tier.

![PostgreSQL DB system](images/oci_postgresql_private_access_oci_console7.jpg)

**08 · Connection details**

Use the primary endpoint FQDN and the downloadable CA certificate for hostname verification. The reader endpoint is disabled.

![Connection details](images/oci_postgresql_private_access_oci_console8.jpg)

**09 · Database system nodes**

The only node was active and served as the primary.

![Database system nodes](images/oci_postgresql_private_access_oci_console9.jpg)

</details>

<details>
<summary><strong>Recovery settings and runtime access · 10–12</strong></summary>

**10 · Automatic backup**

OCI listed an active 1 GB automatic backup. This confirms backup creation only.

![Automatic backup](images/oci_postgresql_private_access_oci_console10.jpg)

**11 · Management policy**

Daily backups and point-in-time recovery each had seven days of retention. The maintenance window started on Wednesday at 10:00 UTC.

![Management policy](images/oci_postgresql_private_access_oci_console11.jpg)

**12 · Bastion session**

The one-hour port forwarding session targeted TCP 22 on the private client. The client opened the database connection on TCP 5432.

![Bastion session](images/oci_postgresql_private_access_oci_console12.jpg)

</details>

## 🔄 ForceNew

| Changed input | Impact |
|---|---|
| Subnet or selected endpoint address | System replacement |
| Storage durability or availability domain | System replacement |
| Administrator username or major version | System replacement |

## 🧹 Cleanup

Close psql, SSH and the forwarding session. Terminate any remaining Bastion sessions. After separate approval, destroy only the example stack and inspect retained backups, boot volumes, VNICs, NSGs, gateways and any optional IAM grant. The existing compartment, vault and secret remain. Remove the exported public key, any generated private key copy and temporary CA copies and protect state until cleanup is verified.

### Cleanup results — 2026-12-29

The temporary Bastion session was terminated before `tofu destroy`. The command completed in 6 min 00 s and removed all 18 managed resources. The resulting state contained no resources. OCI reported the DB system and Bastion as DELETED, the VM and boot volume as TERMINATED and the client VNIC attachment as DETACHED. The VCN, subnets, NSGs and both gateways were absent from the inventory.

**Retained backups.** Immediately after cleanup, OCI listed two ACTIVE backups for this DB system, both with source type PITR and a seven-day retention period. They were outside the OpenTofu state and may incur storage charges. Check their expiry separately. The existing Vault, AES key and separately provisioned administrator secret were left intact.

## 🎓 Learning Outcomes

Trace private access from the Bastion endpoint to the client and database, then verify the server identity with the service CA.

## 🌐 Learn More

Visit [FoggyKitchen.com](https://foggykitchen.com/) for OCI, multicloud and Terraform/OpenTofu learning resources.

[Next: Configuration and pgvector](../02_configuration_and_pgvector/README.md)

[All PostgreSQL examples](../README.md) · [Module reference](../../README.md) · [Support](../../SUPPORT.md)

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**.
See [LICENSE](../../LICENSE) for details.

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
