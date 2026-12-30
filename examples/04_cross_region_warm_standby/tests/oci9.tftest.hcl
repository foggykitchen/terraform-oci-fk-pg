mock_provider "tls" {
  mock_resource "tls_private_key" {
    defaults = { public_key_openssh = "mock-public-key" }
  }
}

mock_provider "oci" {
  alias = "primary"
  mock_data "oci_psql_db_system_connection_detail" {
    defaults = {
      ca_certificate      = "mock-ca"
      primary_db_endpoint = [{ fqdn = "db.example", ip_address = null, port = 5432 }]
    }
  }
  mock_data "oci_psql_db_system_primary_db_instance" {
    defaults = { db_instance_id = "node-a" }
  }
  mock_resource "oci_psql_db_system" {
    defaults = {
      id        = "ocid1.postgresqldbsystem.oc1..primary"
      instances = [{ id = "node-a", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }]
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
  alias = "dr"
  mock_data "oci_psql_db_system_connection_detail" {
    defaults = {
      ca_certificate      = "mock-ca"
      primary_db_endpoint = [{ fqdn = "dr.example", ip_address = null, port = 5432 }]
    }
  }
  mock_data "oci_psql_db_system_primary_db_instance" {
    defaults = { db_instance_id = "node-a" }
  }
  mock_resource "oci_psql_db_system" {
    defaults = {
      id        = "ocid1.postgresqldbsystem.oc1..dr"
      instances = [{ id = "node-a", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }]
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
  primary_region          = "region-a"
  dr_region               = "region-b"
  primary_ad              = "ad-a"
  dr_ad                   = "ad-b"
  primary_vcn_cidr        = "10.0.0.0/16"
  dr_vcn_cidr             = "10.1.0.0/16"
  home_region             = "region-a"
  tenancy_ocid            = "ocid1.tenancy.oc1..example"
  compartment_id          = "ocid1.compartment.oc1..example"
  admin_cidr              = "192.0.2.1/32"
  password_secret_id      = "ocid1.vaultsecret.oc1..example"
  password_secret_version = "1"
}

run "two_regions" {
  command = plan
  assert {
    condition = (output.primary_site.primary_endpoint.fqdn == "db.example" &&
      output.dr_site.primary_endpoint.fqdn == "dr.example" &&
      output.primary_site.db_system_id != output.dr_site.db_system_id &&
      output.primary_site.configuration_id != null && output.dr_site.configuration_id != null &&
      !output.primary_site.replication_status.rpo_enforced && output.primary_site.replication_status.rpo_seconds == 300 &&
    module.primary.admin_username == module.standby.admin_username)
    error_message = "Expected independent regional systems and configurations, matching users and default RPO."
  }
}
run "same_region" {
  command = plan
  variables { dr_region = "region-a" }
  expect_failures = [var.dr_region]
}
