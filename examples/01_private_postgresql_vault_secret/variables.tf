variable "region" {
  type    = string
  default = "eu-frankfurt-1"
}
variable "home_region" { type = string }
variable "tenancy_ocid" { type = string }
variable "compartment_id" { type = string }
variable "ssh_public_key" { type = string }
variable "admin_cidr" {
  type = string
  validation {
    condition     = can(cidrnetmask(var.admin_cidr)) && endswith(var.admin_cidr, "/32")
    error_message = "Use the operator's public IPv4 address with a /32 mask."
  }
}
variable "password_secret_id" { type = string }
variable "password_secret_version" { type = string }
variable "provisioning_group_id" {
  description = "Optional existing IAM group to grant read access in this dedicated compartment."
  type        = string
  default     = null
}
