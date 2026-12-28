terraform {
  required_version = ">= 1.11.0"
  required_providers {
    oci = {
      source  = "oracle/oci"
      version = ">= 9.12.1, < 10.0.0"
    }
  }
}

provider "oci" {
  region = var.region
}
provider "oci" {
  alias  = "home"
  region = var.home_region
}
