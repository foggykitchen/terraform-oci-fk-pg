variable "db_system_id" { type = string }
variable "admin_username" { type = string }

data "oci_psql_db_system_connection_detail" "this" {
  db_system_id = var.db_system_id
}

locals {
  endpoint = one(data.oci_psql_db_system_connection_detail.this.primary_db_endpoint)
}

output "primary_endpoint" { value = local.endpoint }
output "ca_certificate" { value = data.oci_psql_db_system_connection_detail.this.ca_certificate }
output "connection_hint" {
  value = "postgresql://${var.admin_username}@${local.endpoint.fqdn}:${local.endpoint.port}/postgres?sslmode=verify-full"
}
