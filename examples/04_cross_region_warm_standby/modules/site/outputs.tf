output "database_subnet_id" { value = module.network.subnet_ids["database"] }
output "database_nsg_ids" { value = module.database_nsg.nsg_ids }
output "client_ip" { value = module.client.instance_private_ip }
output "bastion_id" { value = module.bastion.bastion_id }
