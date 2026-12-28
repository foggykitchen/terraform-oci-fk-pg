locals {
  name = "fk-pg-02"
}

module "access" {
  source         = "../shared"
  tenancy_ocid   = var.tenancy_ocid
  compartment_id = var.compartment_id
  ssh_public_key = var.ssh_public_key
  admin_cidr     = var.admin_cidr
  name           = local.name
}

module "vault_access" {
  source       = "git::https://github.com/foggykitchen/terraform-oci-fk-policy.git?ref=v0.2.0"
  providers    = { oci = oci.home }
  tenancy_ocid = var.tenancy_ocid
  policies = var.provisioning_group_id == null ? [] : [{
    name        = "${local.name}-vault"
    description = "PostgreSQL provisioning group Vault access"
    statements = [
      "Allow group id ${var.provisioning_group_id} to read vaults in compartment id ${var.compartment_id}",
      "Allow group id ${var.provisioning_group_id} to read secret-family in compartment id ${var.compartment_id}"
    ]
  }]
}

module "pg" {
  source         = "../.."
  depends_on     = [module.vault_access]
  display_name   = local.name
  compartment_id = var.compartment_id
  subnet_id      = module.access.subnet_id
  nsg_ids        = module.access.nsg_ids
  db_version     = "16"
  admin_credentials = {
    username                = "fkadmin"
    password_secret_id      = var.password_secret_id
    password_secret_version = var.password_secret_version
  }
  configuration = {
    overrides                = { shared_preload_libraries = "pg_stat_statements" }
    admin_enabled_extensions = ["pgvector", "pg_stat_statements"]
  }
}
