locals {
  name     = "fk-pg-02"
  subnets  = { bastion = "10.42.0.0/28", client = "10.42.1.0/24", database = "10.42.2.0/24" }
  ssh      = { destination_port_range = { min = 22, max = 22 } }
  postgres = { destination_port_range = { min = 5432, max = 5432 } }
}
