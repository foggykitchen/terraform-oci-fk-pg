output "client_ip" { value = module.access.client_ip }
output "bastion_id" { value = module.access.bastion_id }
output "primary_endpoint" { value = module.pg.primary_endpoint }
output "connection_hint" { value = module.pg.connection_hint }
output "ca_certificate" { value = module.pg.ca_certificate }
output "configuration_id" { value = module.pg.configuration_id }
output "db_system_id" { value = module.pg.db_system_id }
