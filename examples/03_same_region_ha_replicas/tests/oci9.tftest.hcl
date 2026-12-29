mock_provider "tls" {
  mock_resource "tls_private_key" {
    defaults = { public_key_openssh = "mock-public-key" }
  }
}

mock_provider "oci" {
  alias = "target"
  mock_data "oci_psql_db_system_connection_detail" {
    defaults = {
      reader_endpoint     = [{ fqdn = "reader.example", ip_address = null, port = 5432 }]
      ca_certificate      = "mock-ca"
      primary_db_endpoint = [{ fqdn = "db.example", ip_address = null, port = 5432 }]
    }
  }
  mock_data "oci_psql_db_system_primary_db_instance" {
    defaults = { db_instance_id = "node-a" }
  }
  mock_resource "oci_psql_db_system" {
    defaults = {
      id = "ocid1.postgresqldbsystem.oc1..example"
      instances = [{ id = "node-a", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null },
        { id = "node-b", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null },
      { id = "node-c", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }]
    }
  }
  mock_resource "oci_core_subnet" {
    defaults = { id = "ocid1.subnet.oc1..example" }
  }
  mock_data "oci_core_services" {
    defaults = { services = [{
      cidr_block  = "all-example-services-in-oracle-services-network"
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
  region                  = "region-a"
  vcn_cidr                = "10.0.0.0/16"
  home_region             = "region-a"
  tenancy_ocid            = "ocid1.tenancy.oc1..example"
  compartment_id          = "ocid1.compartment.oc1..example"
  admin_cidr              = "192.0.2.1/32"
  password_secret_id      = "ocid1.vaultsecret.oc1..example"
  password_secret_version = "1"
}

run "ha" {
  command = plan
  assert {
    condition = (output.reader_endpoint.fqdn == "reader.example" &&
      output.primary_instance_id == "node-a" &&
      length(output.replica_instance_ids) == 2 &&
      length(module.network.subnet_ids) == 2 &&
    module.bastion.bastion_target_subnet_id == module.network.subnet_ids["client"])
    error_message = "Expected a writer, two readers and a Bastion endpoint in the client subnet."
  }
}

run "single_node_is_not_ha" {
  command = plan
  variables { instance_count = 1 }
  expect_failures = [var.instance_count]
}
