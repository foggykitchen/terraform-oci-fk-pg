variable "home_region" {
  description = "Optional IAM home region override. By default discover it from region subscriptions."
  type        = string
  default     = null
}
variable "tenancy_ocid" { type = string }
variable "compartment_id" { type = string }
variable "ssh_public_key" {
  description = "Optional OpenSSH public key. Omit to generate a lab key pair stored in state."
  type        = string
  default     = null
  validation {
    condition     = var.ssh_public_key == null ? true : trimspace(var.ssh_public_key) != ""
    error_message = "Provide a nonblank SSH public key or omit ssh_public_key."
  }
}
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
variable "primary_region" { type = string }
variable "dr_region" {
  type = string
  validation {
    condition     = lower(trimspace(var.dr_region)) != lower(trimspace(var.primary_region))
    error_message = "Choose two distinct regions."
  }
}
variable "primary_vcn_cidr" { type = string }
variable "dr_vcn_cidr" { type = string }
variable "primary_ad" { type = string }
variable "dr_ad" { type = string }
variable "rpo_enforced" {
  type    = bool
  default = false
}
variable "rpo_seconds" {
  type    = number
  default = 300
}
