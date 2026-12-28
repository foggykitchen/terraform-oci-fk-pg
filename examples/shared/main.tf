variable "tenancy_ocid" { type = string }
variable "compartment_id" { type = string }
variable "ssh_public_key" { type = string }
variable "admin_cidr" { type = string }
variable "name" { type = string }

locals {
  subnets  = { bastion = "10.42.0.0/28", client = "10.42.1.0/24", database = "10.42.2.0/24" }
  ssh      = { destination_port_range = { min = 22, max = 22 } }
  postgres = { destination_port_range = { min = 5432, max = 5432 } }
}

module "network" {
  source                  = "git::https://github.com/foggykitchen/terraform-oci-fk-vcn.git?ref=v0.3.0"
  compartment_ocid        = var.compartment_id
  name                    = var.name
  dns_label               = "fkpg"
  vcn_cidr_blocks         = ["10.42.0.0/16"]
  create_internet_gateway = false
  create_nat_gateway      = true
  create_service_gateway  = true
  security_lists = {
    nsg_only = { display_name = "NSG only", ingress_rules = [], egress_rules = [] }
    bastion = {
      display_name  = "Bastion to private SSH"
      ingress_rules = []
      egress_rules  = [{ protocol = "6", destination = local.subnets.client, tcp_options = { min = 22, max = 22 } }]
    }
  }
  route_tables = {
    private = {
      route_rules = [
        { destination = "0.0.0.0/0", network_entity_key = "nat_gateway" },
        { destination = "all-services", destination_type = "SERVICE_CIDR_BLOCK", network_entity_key = "service_gateway" }
      ]
    }
  }
  subnets = { for name, cidr in local.subnets : name => {
    cidr_block                    = cidr
    display_name                  = name
    dns_label                     = name
    route_table_key               = "private"
    security_list_keys            = [name == "bastion" ? "bastion" : "nsg_only"]
    include_default_security_list = false
    prohibit_public_ip_on_vnic    = true
    prohibit_internet_ingress     = true
  } }
}

module "bastion" {
  source                       = "git::https://github.com/foggykitchen/terraform-oci-fk-bastion-service.git?ref=v0.2.0"
  name                         = "${var.name}-bastion"
  compartment_ocid             = var.compartment_id
  target_subnet_id             = module.network.subnet_ids["bastion"]
  client_cidr_block_allow_list = [var.admin_cidr]
}

module "client_nsg" {
  source           = "git::https://github.com/foggykitchen/terraform-oci-fk-nsg.git?ref=v0.2.0"
  name             = "${var.name}-client"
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
  name             = "${var.name}-database"
  compartment_ocid = var.compartment_id
  vcn_id           = module.network.vcn_id
  security_rules = [
    { name = "postgres", direction = "INGRESS", protocol = "6", source = module.client_nsg.nsg_id, source_type = "NETWORK_SECURITY_GROUP", tcp_options = local.postgres }
  ]
}

module "client" {
  source                   = "git::https://github.com/foggykitchen/terraform-oci-fk-compute.git?ref=v0.3.0"
  name                     = "${var.name}-client"
  compartment_ocid         = var.compartment_id
  tenancy_ocid             = var.tenancy_ocid
  shape                    = "VM.Standard.E4.Flex"
  shape_config             = { ocpus = 1, memory_in_gbs = 8 }
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  subnet_id                = module.network.subnet_ids["client"]
  nsg_ids                  = module.client_nsg.nsg_ids
  assign_public_ip         = false
  ssh_authorized_keys      = [var.ssh_public_key]
}

output "subnet_id" { value = module.network.subnet_ids["database"] }
output "nsg_ids" { value = module.database_nsg.nsg_ids }
output "client_ip" { value = module.client.instance_private_ip }
output "bastion_id" { value = module.bastion.bastion_id }
