# Generate a key only for lab deployments without an operator-supplied key.
resource "tls_private_key" "client" {
  count     = var.ssh_public_key == null ? 1 : 0
  algorithm = "RSA"
  rsa_bits  = 4096
}

locals {
  ssh_public_key = var.ssh_public_key == null ? trimspace(tls_private_key.client[0].public_key_openssh) : trimspace(var.ssh_public_key)
}
