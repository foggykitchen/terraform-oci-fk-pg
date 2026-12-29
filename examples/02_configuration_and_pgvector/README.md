# Example 02: Configuration and pgvector

Create a managed PostgreSQL configuration and test cosine similarity with pgvector through a private connection.

This independent **Terraform/OpenTofu** example is part of the [FoggyKitchen.com training ecosystem](https://foggykitchen.com/). Run it directly from this directory in the repository checkout.

---

## 🧭 Architecture Overview

```mermaid
flowchart LR
  Operator["Operator /32"] -->|SSH tunnel| Bastion["OCI Bastion"]
  Bastion -->|TCP 22| Client["Private Oracle Linux client"]
  Client -->|TLS 5432| DB["PostgreSQL 16"]
```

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

- [providers.tf](providers.tf) configures the deployment and home regions.
- [locals.tf](locals.tf) defines names, subnet ranges and port settings.
- [variables.tf](variables.tf) and [terraform.tfvars.example](terraform.tfvars.example) describe the required inputs.
- [outputs.tf](outputs.tf) exposes connection and resource details.
- [tests/oci9.tftest.hcl](tests/oci9.tftest.hcl) checks a mocked plan.
- [sql/01_pgvector_smoke.sql](sql/01_pgvector_smoke.sql) contains the manual database exercise.

## 📋 Requirements and Costs

Use OpenTofu or Terraform 1.11 or later with OCI provider 9.12.1 or later within major version 9. The mocked tests use OpenTofu.

**Costs are unverified.** The owner must validate the [estimate and staged approvals](../../docs/validation.md) before live work. Each tenancy read, deployment, session, SQL step and cleanup requires separate approval and a cost statement.

## ⚙️ Configuration

Use a dedicated existing compartment, a versioned password secret there and an operator SSH key pair. Keep the private key local. Set the home region for IAM and the deployment region for infrastructure. Copy `terraform.tfvars.example` to an ignored `terraform.tfvars` and replace placeholders privately. Do not store the database password here.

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
| `bastion_id`, `client_ip` | Select the Bastion and private SSH target |
| `db_system_id`, `configuration_id` | Identify the system and optional configuration |
| `primary_endpoint`, `connection_hint` | Find the private hostname, port and password-free URI |
| `ca_certificate` | Verify the server certificate |

## 🖥️ OCI Console and Runtime Verification

**STATIC only.** The following procedure is pending live validation. In the console, check the system lifecycle, private endpoint, NSGs and backup policies.

1. After deployment, create an OCI Bastion **port forwarding** session to the private client IP on port 22, using the operator's public key. Copy the console SSH command, bind the local tunnel to 127.0.0.1 port 2222, and use your local identity file. Keep that session open. Verify the client host key independently.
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

1. **OCI configuration.** The module supplies `pgvector,pg_stat_statements` as the admin list and sets `shared_preload_libraries` to `pg_stat_statements`. [Oracle's extension matrix](https://docs.oracle.com/en-us/iaas/Content/postgresql/extensions.htm) lists both and the preload requirement. Verify accepted identifiers, quoting, preload contents and any restart requirement in the target service. Never overwrite required preload entries on an existing system.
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

Close psql, SSH and the forwarding session. Terminate any remaining Bastion sessions. After separate approval, destroy only the example stack and inspect retained backups, boot volumes, VNICs, NSGs, gateways and any optional IAM grant. The existing compartment, vault and secret remain. Remove local temporary CA copies and protect state until cleanup is verified.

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
