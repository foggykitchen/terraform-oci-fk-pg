module "client_nsg" {
  source           = "git::https://github.com/foggykitchen/terraform-oci-fk-nsg.git?ref=v0.2.0"
  providers        = { oci = oci.target }
  name             = "${local.name}-client"
  compartment_ocid = var.compartment_id
  vcn_id           = module.network.vcn_id
  security_rules = [
    { name = "ssh", direction = "INGRESS", protocol = "6", source = "${module.bastion.bastion_private_endpoint_ip_address}/32", source_type = "CIDR_BLOCK", tcp_options = local.ssh },
    { name = "postgres", direction = "EGRESS", protocol = "6", destination = local.subnets.database, destination_type = "CIDR_BLOCK", tcp_options = local.postgres },
    { name = "packages", direction = "EGRESS", protocol = "6", destination = "0.0.0.0/0", destination_type = "CIDR_BLOCK", tcp_options = { destination_port_range = { min = 443, max = 443 } } }
  ]
}

module "database_nsg" {
  source           = "git::https://github.com/foggykitchen/terraform-oci-fk-nsg.git?ref=v0.2.0"
  providers        = { oci = oci.target }
  name             = "${local.name}-database"
  compartment_ocid = var.compartment_id
  vcn_id           = module.network.vcn_id
  security_rules = [
    { name = "postgres", direction = "INGRESS", protocol = "6", source = module.client_nsg.nsg_id, source_type = "NETWORK_SECURITY_GROUP", tcp_options = local.postgres }
  ]
}
