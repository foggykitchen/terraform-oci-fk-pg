# 01 · Private PostgreSQL with an existing Vault secret

Use a dedicated existing compartment, a versioned password secret there and an operator SSH key pair. Keep the private key local. Set the home region for IAM and the deployment region for infrastructure. Copy `terraform.tfvars.example` to an ignored `terraform.tfvars` and replace placeholders privately. Do not store the database password here.

**Costs are unverified.** The owner must validate the [estimate and staged approvals](../../docs/validation.md) before live work. Each tenancy read, deployment, session, SQL step and cleanup requires separate approval and a cost statement.

## Architecture

The [shared stack](../shared/main.tf) creates a VCN with three private IPv4 subnets, NAT and Service Gateways and no Internet Gateway. OCI Bastion accepts one operator /32. Its private endpoint can reach the Oracle Linux client on TCP 22. The client can reach HTTPS repositories and the DB subnet on TCP 5432. The database NSG accepts 5432 only from the client NSG. Neither the VM nor the database has a public IP.

PostgreSQL 16 runs on one E5 Flex OCPU with 16 GB memory, regional storage, seven-day PITR and daily backups retained for seven days. The root module receives the secret OCID and version. [Vault v0.3.0](https://github.com/foggykitchen/terraform-oci-fk-vault/tree/v0.3.0) creates a vault, so this existing-secret path consumes its outputs from a separate stack or equivalent existing resources.

## IAM

Arrange [PostgreSQL provisioning permissions](https://docs.oracle.com/en-us/iaas/Content/postgresql/policies.htm), network, compute and Bastion access first. Leave `provisioning_group_id` null when grants already exist. Otherwise the optional policy module uses the tenancy home region and grants that group read access to vaults and secret-family **throughout the chosen compartment**, including secret contents. Review scope and IAM propagation before use. The operator needs rights to manage that policy. No separate PostgreSQL service grant was verified. The stack never reads secret values.

## Approved connection procedure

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

## ForceNew

| Changed input | Impact |
|---|---|
| Subnet or selected endpoint address | System replacement |
| Storage durability or availability domain | System replacement |
| Administrator username or major version | System replacement |

## Cleanup

Close psql, SSH and the forwarding session. Terminate any remaining Bastion sessions. After separate approval, destroy only the example stack and inspect retained backups, boot volumes, VNICs, NSGs, gateways and any optional IAM grant. The existing compartment, vault and secret remain. Remove local temporary CA copies and protect state until cleanup is verified.
