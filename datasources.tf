data "oci_psql_db_system_connection_detail" "this" {
  db_system_id = local.db_system_id
}

# A single node is already identified by the DB system. Avoid an extra API read.
data "oci_psql_db_system_primary_db_instance" "this" {
  count        = var.instance_count > 1 ? 1 : 0
  db_system_id = local.db_system_id
}
