module "pg" {
  source         = "../.."
  providers      = { oci = oci.target }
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
    # OCI expects the PostgreSQL extension name, not the project name pgvector.
    admin_enabled_extensions = ["vector", "pg_stat_statements"]
  }
}
