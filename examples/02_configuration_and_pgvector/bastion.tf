module "bastion" {
  source                       = "git::https://github.com/foggykitchen/terraform-oci-fk-bastion-service.git?ref=v0.2.0"
  providers                    = { oci = oci.target }
  name                         = "${local.name}-bastion"
  compartment_ocid             = var.compartment_id
  target_subnet_id             = module.network.subnet_ids["bastion"]
  client_cidr_block_allow_list = [var.admin_cidr]
}
