output "ssh_public_key" {
  description = "OpenSSH public key for the Bastion session and Oracle Linux client."
  value       = local.ssh_public_key
}

output "ssh_private_key_pem" {
  description = "Generated lab private key stored in state. Null when using an existing key."
  value       = one(tls_private_key.client[*].private_key_pem)
  sensitive   = true
}

output "primary_site" {
  value = {
    client_ip          = module.primary_site.client_ip
    bastion_id         = module.primary_site.bastion_id
    db_system_id       = module.primary.db_system_id
    configuration_id   = module.primary.configuration_id
    primary_endpoint   = module.primary.primary_endpoint
    ca_certificate     = module.primary.ca_certificate
    system_role        = module.primary.system_role
    replication_status = module.primary.replication_status
  }
}

output "dr_site" {
  value = {
    client_ip          = module.dr_site.client_ip
    bastion_id         = module.dr_site.bastion_id
    db_system_id       = module.standby.db_system_id
    configuration_id   = module.standby.configuration_id
    primary_endpoint   = module.standby.primary_endpoint
    ca_certificate     = module.standby.ca_certificate
    system_role        = module.standby.system_role
    replication_status = module.standby.replication_status
  }
}
