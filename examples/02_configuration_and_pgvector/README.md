# Example 02: Configuration and pgvector

Create a managed PostgreSQL configuration and test cosine similarity with pgvector through a private connection.

This independent **Terraform/OpenTofu** example is part of the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Run it directly from this directory in the repository checkout.

---

## 🧭 Architecture Overview

[![Private access through OCI Bastion and an Oracle Linux client to PostgreSQL 16 configured for pgvector and pg_stat_statements](images/oci_postgresql_pgvector_architecture.png)](images/oci_postgresql_pgvector_architecture.svg)

*Figure 1. Private PostgreSQL access in the default Frankfurt region. The Bastion endpoint uses a dedicated subnet. The managed configuration enables pgvector and pg_stat_statements. The dashed arrow represents the Vault secret reference.*

The [network module](network.tf) creates a VCN with three private IPv4 subnets, NAT and Service Gateways and no Internet Gateway. OCI Bastion accepts one operator /32. Its private endpoint can reach the Oracle Linux client on TCP 22. The client can reach HTTPS repositories and the DB subnet on TCP 5432. The database NSG accepts 5432 only from the client NSG. Neither the VM nor the database has a public IP.

PostgreSQL 16 runs on one E5 Flex OCPU with 16 GB memory, regional storage, seven-day PITR and daily backups retained for seven days. This example also creates a configuration for pgvector and pg_stat_statements. The root module receives the secret OCID and version. [Vault v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vault/tree/v0.3.0) creates a vault, so this existing-secret path consumes its outputs from a separate stack or equivalent existing resources.

## 🧩 Module Composition

| File | Module | Responsibility |
|---|---|---|
| [network.tf](network.tf) | [terraform-oci-fk-vcn v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vcn/tree/v0.3.0) | VCN, private subnets, gateways, routing and security lists |
| [nsgs.tf](nsgs.tf) | [terraform-oci-fk-nsg v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-nsg/tree/v0.2.0) | Client and database network security groups |
| [bastion.tf](bastion.tf) | [terraform-oci-fk-bastion-service v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-bastion-service/tree/v0.2.0) | OCI Bastion and operator allow list |
| [compute.tf](compute.tf) | [terraform-oci-fk-compute v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-compute/tree/v0.3.0) | Private Oracle Linux 9 client |
| [policy.tf](policy.tf) | [terraform-oci-fk-policy v0.2.0](https://github.com/foggykitchen/terraform-oci-fk-policy/tree/v0.2.0) | Optional provisioning group access to Vault |
| [postgresql.tf](postgresql.tf) | [terraform-oci-fk-pg](../../README.md) | PostgreSQL 16 system and managed configuration |

## 📂 Files by Responsibility

- [tls.tf](tls.tf) generates an RSA-4096 key pair unless you supply a public key.
- [providers.tf](providers.tf) configures the deployment and home regions.
- [locals.tf](locals.tf) defines names, subnet ranges and port settings.
- [variables.tf](variables.tf) and [terraform.tfvars.example](terraform.tfvars.example) describe the required inputs.
- [outputs.tf](outputs.tf) exposes connection and resource details.
- [tests/oci9.tftest.hcl](tests/oci9.tftest.hcl) checks the managed configuration, dedicated Bastion subnet and both SSH key options.
- [sql/01_pgvector_smoke.sql](sql/01_pgvector_smoke.sql) contains the manual database exercise.

## 📋 Requirements and Costs

Use OpenTofu or Terraform 1.11 or later with OCI provider 9.12.1 or later within major version 9 and `hashicorp/tls ~> 4.0`. The mocked tests use OpenTofu.

**Costs are unverified.** The owner must validate the [estimate and staged approvals](../../docs/validation.md) before live work. Each tenancy read, deployment, session, SQL step and cleanup requires separate approval and a cost statement.

## ⚙️ Configuration

Use a dedicated existing compartment and a versioned password secret there. By default the TLS provider generates an SSH key pair during deployment. **The private key is stored in state.** Protect state and saved plans. To keep the private key outside state, set `ssh_public_key` to an existing OpenSSH public key before deployment.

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

## ⏱️ Deployment Timings

| Operation | Elapsed | Result |
|---|---:|---|
| Initial `tofu apply` | 1m 13s | 18 resources created. OCI rejected `pgvector` in the configuration before database creation. |
| Second `tofu apply` | 8s | No additions. OCI required the VM shape name without the `PostgreSQL.` prefix for the configuration. |
| Third `tofu apply` | 9s | No additions. OCI rejected a nonzero OCPU count in the Flex configuration. |
| Fourth `tofu apply` | 5s | No additions. OCI rejected the `shared_preload_libraries` override. |
| Fifth `tofu apply` | 6m 20s | Added the configuration (4s) and DB system (6m 11s). No changes or removals. |
| `tofu destroy` | 3m 48s | Removed all 20 managed resources, including the DB system (3m 24s) and its configuration (3s). |

The five apply commands took 7m 55s in total, excluding troubleshooting between attempts. The final run reused the 18 resources from the first attempt.

## 📤 Outputs

| Output | Use |
|---|---|
| `ssh_public_key` | Public key for the Bastion session and VM |
| `ssh_private_key_pem` | Sensitive generated key, null with an external public key |
| `bastion_id`, `client_ip` | Select the Bastion and private SSH target |
| `db_system_id`, `configuration_id` | Identify the system and optional configuration |
| `primary_endpoint`, `connection_hint` | Find the private hostname, port and password-free URI |
| `ca_certificate` | Verify the server certificate |

## 🖥️ OCI Console and Runtime Verification

**Deployed on 2026-12-29 in eu-frankfurt-1.** OpenTofu recorded 20 managed resources. The PostgreSQL 16 system reached `ACTIVE` with the custom configuration assigned. The configuration lists `vector` and `pg_stat_statements`.

### 📸 OCI Console Screenshots

These screenshots show the system and its assigned configuration on 2026-12-29. The account details, compartment, system identifier and endpoint address are masked.

![Active PostgreSQL 16.15 system with fk-pg-02-config assigned](images/oci_postgresql_pgvector_oci_console1.jpg)

*Figure 2. PostgreSQL DB system. Under Hardware configuration, the active system lists `fk-pg-02-config` as its configuration.*

![User variables showing vector and pg_stat_statements in oci.admin_enabled_extensions](images/oci_postgresql_pgvector_oci_console2.jpg)

*Figure 3. Administrator-enabled extensions. In Configurations → fk-pg-02-config → User variables (Read/Write), filtering by `oci` shows `vector,pg_stat_statements` in `oci.admin_enabled_extensions`.*

### SQL verification through OCI Bastion — 2026-12-29

Both runs of [01_pgvector_smoke.sql](sql/01_pgvector_smoke.sql) returned IDs **1, 2, 3** in the same order. The first run inserted three rows. The second inserted zero and left the row count at three.

We reached the private Oracle Linux client using SSH `-W` through an OCI Bastion port forwarding session. OpenSSL verified the database hostname and CA. On the client, `psql` connected with `sslmode=verify-full`. The excerpts below use unaligned, tuples-only output. SQL prompts have been added for readability.

```text
$ psql --version
psql (PostgreSQL) 13.23

postgres=> SELECT version();
PostgreSQL 16.15 OCI Optimized, 64-bit
postgres=> SELECT current_database(), current_user;
postgres|fkadmin
postgres=> SELECT ssl, version, cipher, bits FROM pg_stat_ssl WHERE pid = pg_backend_pid();
t|TLSv1.3|TLS_AES_256_GCM_SHA384|256
```

#### Extension settings before the first run

```text
postgres=> SELECT current_setting('oci.admin_enabled_extensions',true);
vector,pg_stat_statements
postgres=> SHOW shared_preload_libraries;
pg_stat_statements
postgres=> SELECT name, default_version, coalesce(installed_version,'not installed')
           FROM pg_available_extensions
           WHERE name IN ('vector','pg_stat_statements') ORDER BY name;
pg_stat_statements|1.10|not installed
vector|0.8.0|not installed
```

OCI allowed both extensions. PostgreSQL already loaded the `pg_stat_statements` library without an explicit preload override. The test installed only `vector` in the `postgres` database.

#### Cosine search and repeatability

The script creates a three-dimensional vector column and an HNSW index, then runs this query.

```sql
SELECT id, embedding <=> '[1,0,0]'::vector AS cosine_distance
FROM fk_vector_smoke
ORDER BY embedding <=> '[1,0,0]'::vector
LIMIT 3;
```

```text
RUN1
BEGIN
CREATE EXTENSION
CREATE TABLE
INSERT 0 3
CREATE INDEX
1|0
2|0.29289321881345254
3|1
COMMIT
RUN2
BEGIN
CREATE EXTENSION
CREATE TABLE
INSERT 0 0
CREATE INDEX
1|0
2|0.29289321881345254
3|1
COMMIT
```

The closest vector matched the query exactly. The second vector was at 45 degrees and the third was orthogonal. The script uses `IF NOT EXISTS` and `ON CONFLICT DO NOTHING`, so the second run reused the existing objects and rows.

#### Checks after both commits

```text
postgres=> SELECT count(*) FROM fk_vector_smoke;
3
postgres=> SELECT extname, extversion FROM pg_extension
           WHERE extname IN ('vector','pg_stat_statements') ORDER BY extname;
vector|0.8.0
postgres=> SELECT c.relname, am.amname, i.indisvalid, opc.opcname
           FROM pg_index i JOIN pg_class c ON c.oid = i.indexrelid
           JOIN pg_am am ON am.oid = c.relam
           JOIN pg_opclass opc ON opc.oid = i.indclass[0]
           WHERE c.oid = 'fk_vector_smoke_cosine'::regclass;
fk_vector_smoke_cosine|hnsw|t|vector_cosine_ops
```

The catalog confirms a valid HNSW index with the cosine operator class. We did not inspect the query plan, so index use remains unverified. We terminated the Bastion session after the checks. Both runs committed their changes to the example database.

### Reproduce the connection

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

Check TLS with `\conninfo` and run `SELECT version();`. Always use the DB FQDN for certificate verification.

## 🧩 Three steps to vector search

1. **OCI configuration.** Use `vector` for pgvector. OCI rejected the project name `pgvector` with `400 InvalidParameter`. The module sets `oci.admin_enabled_extensions` to `vector,pg_stat_statements`. OCI rejected a direct override of `shared_preload_libraries`. Check the effective setting in PostgreSQL before using statistics. See [Oracle’s extension matrix](https://docs.oracle.com/en-us/iaas/Content/postgresql/extensions.htm).
2. **Database installation.** Through the approved Bastion session, check `SHOW oci.admin_enabled_extensions;` and `SHOW shared_preload_libraries;`. Inspect `SELECT name, installed_version FROM pg_available_extensions WHERE name IN ('vector','pg_stat_statements');`. The [smoke file](sql/01_pgvector_smoke.sql) installs the SQL extension named `vector` in the selected database. Statistics installation is optional and separate.
3. **Application use.** The test stores three-dimensional embeddings, builds an HNSW cosine index and orders by cosine distance. Expect IDs 1, 2, 3 with distances about 0, 0.2929 and 1. A tiny table may use a sequential scan.

## 🧪 Manual smoke test

Exit the interactive psql session and keep the tunnel open. In a local terminal, copy the file from this directory:

```sh
scp -P 2222 -i "$SSH_KEY" sql/01_pgvector_smoke.sql opc@127.0.0.1:01_pgvector_smoke.sql
```

On the client, with the CA and PG environment from the connection procedure above, run only after SQL approval in a disposable database:

```sh
psql -W "sslmode=verify-full sslrootcert=ca.pem" -v ON_ERROR_STOP=1 -f 01_pgvector_smoke.sql
```

Repeat to verify idempotence. Existing rows with matching IDs remain unchanged. The table and index persist until removed or the test system is destroyed. Configuration edits can replace the configuration and interrupt connections. See the [replacement table](../../README.md#forcenew-and-replacement).

## 🔄 ForceNew

| Changed input | Impact |
|---|---|
| Subnet or selected endpoint address | System replacement |
| Storage durability or availability domain | System replacement |
| Administrator username or major version | System replacement |

## 🧹 Cleanup

Close psql, SSH and the forwarding session. Terminate any remaining Bastion sessions. After separate approval, destroy only the example stack and inspect retained backups, boot volumes, VNICs, NSGs, gateways and any optional IAM grant. The existing compartment, vault and secret remain. Remove temporary CA copies and exported lab keys and protect state until cleanup is verified.

### Cleanup results — 2026-12-29

OpenTofu removed all 20 managed resources in 3m 48s. The state contained no resources after cleanup. The Bastion session had already been terminated. The existing Vault and secret were outside this stack. Retained backups and final charges were not checked.

## 🎓 Learning Outcomes

Distinguish OCI extension enablement from SQL installation, then verify the cosine ordering and HNSW index.

## 🌐 Learn More

Visit [FoggyKitchen.com](https://foggykitchen.com/) for OCI, multicloud and Terraform/OpenTofu learning resources.

[Previous: Private PostgreSQL with Vault](../01_private_postgresql_vault_secret/README.md)

[All PostgreSQL examples](../README.md) · [Module reference](../../README.md) · [Support](../../SUPPORT.md)

---

## 🪪 License

Licensed under the **Universal Permissive License (UPL), Version 1.0**.
See [LICENSE](../../LICENSE) for details.

---

© 2026 [FoggyKitchen.com](https://foggykitchen.com) - Cloud. Code. Clarity.
