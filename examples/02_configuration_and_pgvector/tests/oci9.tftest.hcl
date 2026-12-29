mock_provider "tls" {
  mock_resource "tls_private_key" {
    defaults = { public_key_openssh = "mock-public-key" }
  }
}

mock_provider "oci" {
  alias = "target"
  mock_data "oci_psql_db_system_connection_detail" {
    defaults = {
      ca_certificate      = "mock-ca"
      primary_db_endpoint = [{ fqdn = "db.example", ip_address = "10.42.2.5", port = 5432 }]
    }
  }
  mock_resource "oci_core_subnet" {
    defaults = { id = "ocid1.subnet.oc1..example" }
  }
  mock_data "oci_core_services" {
    defaults = { services = [{
      cidr_block  = "all-fra-services-in-oracle-services-network"
      description = null
      id          = "ocid1.service.oc1..example"
      name        = "example"
    }] }
  }
  mock_data "oci_identity_availability_domains" {
    defaults = { availability_domains = [{
      compartment_id = null
      id             = "ocid1.ity_availability_domain.oc1..example"
      name           = "example"
    }] }
  }
  mock_data "oci_core_images" {
    defaults = { images = [{
      agent_features           = null
      base_image_id            = null
      billable_size_in_gbs     = null
      compartment_id           = null
      create_image_allowed     = null
      defined_tags             = null
      display_name             = null
      freeform_tags            = null
      id                       = "ocid1.image.oc1..example"
      image_source_details     = null
      instance_id              = null
      launch_mode              = null
      launch_options           = null
      listing_type             = null
      operating_system         = null
      operating_system_version = null
      size_in_mbs              = null
      state                    = null
      time_created             = null
    }] }
  }
  mock_resource "oci_psql_configuration" {
    defaults = { id = "ocid1.postgresqlconfiguration.oc1..example" }
  }
}
mock_provider "oci" {
  alias = "home"
}

variables {
  home_region             = "eu-frankfurt-1"
  tenancy_ocid            = "ocid1.tenancy.oc1..example"
  compartment_id          = "ocid1.compartment.oc1..example"
  admin_cidr              = "192.0.2.1/32"
  password_secret_id      = "ocid1.vaultsecret.oc1..example"
  password_secret_version = "1"
}

run "private_stack" {
  command = plan
  assert {
    condition = (
      length(tls_private_key.client) == 1 &&
      tls_private_key.client[0].algorithm == "RSA" &&
      tls_private_key.client[0].rsa_bits == 4096 &&
      output.ssh_public_key == "mock-public-key"
    )
    error_message = "Expected a generated RSA-4096 client key."
  }
  assert {
    condition     = module.pg.db_version == "16" && module.pg.admin_username == "fkadmin" && module.pg.configuration_id == "ocid1.postgresqlconfiguration.oc1..example"
    error_message = "Unexpected PostgreSQL version, administrator or configuration."
  }
}

run "dedicated_bastion_subnet" {
  command = plan
  assert {
    condition = (
      length(module.network.subnet_ids) == 3 &&
      module.bastion.bastion_target_subnet_id == module.network.subnet_ids["bastion"] &&
      contains(keys(module.network.subnet_ids), "database")
    )
    error_message = "Expected three subnets, with Bastion targeting its dedicated subnet."
  }
}

run "existing_ssh_key" {
  command = plan
  variables {
    ssh_public_key = "external-public-key"
  }
  assert {
    condition     = length(tls_private_key.client) == 0 && output.ssh_public_key == var.ssh_public_key && output.ssh_private_key_pem == null
    error_message = "An external SSH key must disable key generation."
  }
}
