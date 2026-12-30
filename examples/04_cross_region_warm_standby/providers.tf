terraform {
  required_version = ">= 1.11.0"
  required_providers {
    tls = {
      source  = "hashicorp/tls"
      version = "~> 4.0"
    }
    oci = {
      source  = "oracle/oci"
      version = ">= 9.12.1, < 10.0.0"
    }
  }
}

provider "oci" {
  alias  = "primary"
  region = var.primary_region
}

provider "oci" {
  alias  = "home"
  region = var.home_region != null ? var.home_region : one(data.oci_identity_region_subscriptions.home[0].region_subscriptions).region_name
}

provider "oci" {
  alias  = "dr"
  region = var.dr_region
}
