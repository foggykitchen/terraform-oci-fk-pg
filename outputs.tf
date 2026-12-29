output "db_system_id" {
  description = "OCID of the PostgreSQL DB system."
  value       = local.db_system_id
}

output "display_name" {
  description = "Display name of the DB system."
  value       = oci_psql_db_system.this.display_name
}

output "db_version" {
  description = "PostgreSQL major version of the DB system."
  value       = oci_psql_db_system.this.db_version
}

output "state" {
  description = "Current lifecycle state of the DB system."
  value       = oci_psql_db_system.this.state
}

output "admin_username" {
  description = "Requested administrator username. The module never outputs the password."
  value       = var.admin_credentials.username
}

output "configuration_id" {
  description = "OCID of the managed or supplied configuration. Null means the DB system uses service defaults."
  value       = local.configuration_id
}

output "instance_ids" {
  description = "List of DB instance OCIDs, with one instance in this release."
  value       = tolist(oci_psql_db_system.this.instances[*].id)
}

output "primary_endpoint" {
  description = "Private primary endpoint object with the fully qualified domain name (fqdn), private IP (ip_address) and numeric port."
  value       = local.endpoint
}

output "ca_certificate" {
  description = "Public service CA certificate in PEM format for TLS verification with sslmode=verify-full. The certificate is not a secret."
  value       = data.oci_psql_db_system_connection_detail.this.ca_certificate
}

output "connection_hint" {
  description = "Password-free postgresql:// URI for the postgres database with sslmode=verify-full."
  value       = local.connection_hint
}
