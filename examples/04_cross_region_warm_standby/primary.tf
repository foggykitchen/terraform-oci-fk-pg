module "primary_site" {
  source         = "./modules/site"
  providers      = { oci = oci.primary }
  name           = "${local.name}-primary"
  compartment_id = var.compartment_id
  tenancy_ocid   = var.tenancy_ocid
  admin_cidr     = var.admin_cidr
  ssh_public_key = local.ssh_public_key
  vcn_cidr       = var.primary_vcn_cidr
}

module "primary" {
  source                      = "../.."
  providers                   = { oci = oci.primary }
  display_name                = "${local.name}-primary"
  compartment_id              = var.compartment_id
  subnet_id                   = module.primary_site.database_subnet_id
  nsg_ids                     = module.primary_site.database_nsg_ids
  db_version                  = "16"
  instance_ocpu_count         = 2
  instance_memory_size_in_gbs = 32
  storage                     = { is_regionally_durable = false, availability_domain = var.primary_ad }
  configuration               = { admin_enabled_extensions = local.extensions }
  depends_on                  = [module.vault_access]
  admin_credentials = {
    username                = local.username
    password_secret_id      = var.password_secret_id
    password_secret_version = var.password_secret_version
  }
  replication = { rpo_enforced = var.rpo_enforced, rpo_seconds = var.rpo_seconds }
}
