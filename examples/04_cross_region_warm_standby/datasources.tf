data "oci_identity_region_subscriptions" "home" {
  count      = var.home_region == null ? 1 : 0
  provider   = oci.primary
  tenancy_id = var.tenancy_ocid

  filter {
    name   = "is_home_region"
    values = [true]
  }
}
