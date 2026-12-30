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
  description = "List of all DB instance OCIDs, including the primary and local readers."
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

output "system_role" {
  description = "Current OCI database system role, distinct from the role of each node."
  value       = oci_psql_db_system.this.system_role
}

output "reader_endpoint" {
  description = "Reader endpoint with fqdn, ip_address and port, or null when disabled."
  value       = var.reader_endpoint_enabled ? one(data.oci_psql_db_system_connection_detail.this.reader_endpoint) : null
}

output "primary_instance_id" {
  description = "OCID of the primary node in this DB system. A warm standby is still read-only."
  value       = local.primary_instance_id
}

output "replica_instance_ids" {
  description = "Local read replica node OCIDs, excluding the primary node and separate warm standby systems."
  value       = [for node in oci_psql_db_system.this.instances : node.id if node.id != local.primary_instance_id]
}

output "replication_status" {
  description = "Reported RPO policy with rpo_enforced and rpo_seconds, or null if absent. Observe actual lag separately in OCI Monitoring."
  value = one([for policy in oci_psql_db_system.this.replication_config : {
    rpo_enforced = policy.is_rpo_enforced
    rpo_seconds  = tonumber(policy.rpo_in_seconds)
  }])
}
