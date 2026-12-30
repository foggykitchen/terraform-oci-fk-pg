locals {
  flexible = !can(regex("[.][0-9]+[.][0-9]+GB$", var.shape))
  vault    = var.admin_credentials.password_secret_id != null
  overrides = var.configuration == null ? {} : merge(
    var.configuration.overrides,
    length(var.configuration.admin_enabled_extensions) == 0 ? {} : {
      "oci.admin_enabled_extensions" = join(",", var.configuration.admin_enabled_extensions)
    }
  )
  configuration_id = var.configuration == null ? var.config_id : oci_psql_configuration.this[0].id

  db_system_id    = oci_psql_db_system.this.id
  endpoint        = one(data.oci_psql_db_system_connection_detail.this.primary_db_endpoint)
  connection_hint = "postgresql://${var.admin_credentials.username}@${local.endpoint.fqdn}:${local.endpoint.port}/postgres?sslmode=verify-full"
}

locals {
  standby             = var.replica_of != null
  primary_instance_id = var.instance_count == 1 ? one(oci_psql_db_system.this.instances[*].id) : one(data.oci_psql_db_system_primary_db_instance.this[*].db_instance_id)
}
