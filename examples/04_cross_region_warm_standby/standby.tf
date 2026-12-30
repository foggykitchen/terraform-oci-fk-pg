module "dr_site" {
  source         = "./modules/site"
  providers      = { oci = oci.dr }
  name           = "${local.name}-dr"
  compartment_id = var.compartment_id
  tenancy_ocid   = var.tenancy_ocid
  admin_cidr     = var.admin_cidr
  ssh_public_key = local.ssh_public_key
  vcn_cidr       = var.dr_vcn_cidr
}

module "standby" {
  source                      = "../.."
  providers                   = { oci = oci.dr }
  display_name                = "${local.name}-dr"
  compartment_id              = var.compartment_id
  subnet_id                   = module.dr_site.database_subnet_id
  nsg_ids                     = module.dr_site.database_nsg_ids
  db_version                  = "16"
  instance_ocpu_count         = 2
  instance_memory_size_in_gbs = 32
  storage                     = { is_regionally_durable = false, availability_domain = var.dr_ad }
  configuration               = { admin_enabled_extensions = local.extensions }
  # Creation only. Never change this link to switch roles.
  replica_of        = { primary_db_system_id = module.primary.db_system_id }
  admin_credentials = { username = local.username }
  backup_policy     = { kind = "NONE" }
  pitr_policy       = { enabled = false }
}
