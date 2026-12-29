output "client_ip" { value = module.client.instance_private_ip }
output "bastion_id" { value = module.bastion.bastion_id }
output "primary_endpoint" { value = module.pg.primary_endpoint }
output "connection_hint" { value = module.pg.connection_hint }
output "ca_certificate" { value = module.pg.ca_certificate }
output "configuration_id" { value = module.pg.configuration_id }
output "db_system_id" { value = module.pg.db_system_id }

output "ssh_public_key" {
  description = "OpenSSH public key for the Bastion session and Oracle Linux client."
  value       = local.ssh_public_key
}

output "ssh_private_key_pem" {
  description = "Generated lab private key stored in state. Null when using an existing key."
  value       = one(tls_private_key.client[*].private_key_pem)
  sensitive   = true
}
