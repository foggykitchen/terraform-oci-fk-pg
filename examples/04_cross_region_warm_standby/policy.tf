module "vault_access" {
  source       = "git::https://github.com/foggykitchen/terraform-oci-fk-policy.git?ref=v0.2.0"
  providers    = { oci = oci.home }
  tenancy_ocid = var.tenancy_ocid
  policies = var.provisioning_group_id == null ? [] : [{
    name        = "${local.name}-vault"
    description = "PostgreSQL provisioning group Vault access"
    statements = [
      "Allow group id ${var.provisioning_group_id} to read vaults in compartment id ${var.compartment_id}",
      "Allow group id ${var.provisioning_group_id} to read secret-family in compartment id ${var.compartment_id}"
    ]
  }]
}
