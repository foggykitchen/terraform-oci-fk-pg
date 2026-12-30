module "pg" {
  source                  = "../.."
  providers               = { oci = oci.target }
  depends_on              = [module.vault_access]
  display_name            = local.name
  compartment_id          = var.compartment_id
  subnet_id               = module.network.subnet_ids["database"]
  nsg_ids                 = module.database_nsg.nsg_ids
  db_version              = "16"
  instance_count          = var.instance_count
  reader_endpoint_enabled = true
  storage                 = { is_regionally_durable = true }
  admin_credentials = {
    username                = "fkadmin"
    password_secret_id      = var.password_secret_id
    password_secret_version = var.password_secret_version
  }
}
