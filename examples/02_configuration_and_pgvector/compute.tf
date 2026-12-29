module "client" {
  source                   = "git::https://github.com/foggykitchen/terraform-oci-fk-compute.git?ref=v0.3.0"
  providers                = { oci = oci.target }
  name                     = "${local.name}-client"
  compartment_ocid         = var.compartment_id
  tenancy_ocid             = var.tenancy_ocid
  shape                    = "VM.Standard.E4.Flex"
  shape_config             = { ocpus = 1, memory_in_gbs = 8 }
  operating_system         = "Oracle Linux"
  operating_system_version = "9"
  subnet_id                = module.network.subnet_ids["client"]
  nsg_ids                  = module.client_nsg.nsg_ids
  assign_public_ip         = false
  ssh_authorized_keys      = [local.ssh_public_key]
}
