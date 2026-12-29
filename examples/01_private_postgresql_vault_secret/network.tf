module "network" {
  source                  = "git::https://github.com/foggykitchen/terraform-oci-fk-vcn.git?ref=v0.3.0"
  providers               = { oci = oci.target }
  compartment_ocid        = var.compartment_id
  name                    = local.name
  dns_label               = "fkpg"
  vcn_cidr_blocks         = ["10.42.0.0/16"]
  create_internet_gateway = false
  create_nat_gateway      = true
  create_service_gateway  = true
  security_lists = {
    nsg_only = { display_name = "NSG only", ingress_rules = [], egress_rules = [] }
    client_ssh = {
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
    security_list_keys            = [name == "client" ? "client_ssh" : "nsg_only"]
    include_default_security_list = false
    prohibit_public_ip_on_vnic    = true
    prohibit_internet_ingress     = true
  } }
}
