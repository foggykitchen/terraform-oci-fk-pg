module "pg" {
  source         = "../.."
  depends_on     = [module.vault_access]
  display_name   = local.name
  compartment_id = var.compartment_id
  subnet_id      = module.network.subnet_ids["database"]
  nsg_ids        = module.database_nsg.nsg_ids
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
