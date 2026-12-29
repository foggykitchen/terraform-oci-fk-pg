locals {
  name     = "fk-pg-03"
  subnets  = { client = cidrsubnet(var.vcn_cidr, 8, 1), database = cidrsubnet(var.vcn_cidr, 8, 2) }
  ssh      = { destination_port_range = { min = 22, max = 22 } }
  postgres = { destination_port_range = { min = 5432, max = 5432 } }
}
