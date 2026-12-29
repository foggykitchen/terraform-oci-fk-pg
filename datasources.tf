data "oci_psql_db_system_connection_detail" "this" {
  db_system_id = local.db_system_id
}
