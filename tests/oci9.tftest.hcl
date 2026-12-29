mock_provider "oci" {
  mock_resource "oci_psql_db_system" {
    defaults = {
      id        = "ocid1.postgresqldbsystem.oc1..example"
      state     = "ACTIVE"
      instances = [{ id = "instance", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }]
    }
  }
  mock_resource "oci_psql_configuration" {
    defaults = { id = "ocid1.postgresqlconfiguration.oc1..example" }
  }
  mock_data "oci_psql_db_system_connection_detail" {
    defaults = {
      ca_certificate      = "mock-ca"
      primary_db_endpoint = [{ fqdn = "db.example", ip_address = "10.0.0.5", port = 5432 }]
    }
  }
}

variables {
  compartment_id = "ocid1.compartment.oc1..example"
  subnet_id      = "ocid1.subnet.oc1..example"
  display_name   = "example"
  db_version     = "16"
  admin_credentials = {
    username                = "fkadmin"
    password_secret_id      = "ocid1.vaultsecret.oc1..example"
    password_secret_version = "1"
  }
}

run "defaults" {
  command = plan
  assert {
    condition = (
      oci_psql_db_system.this.credentials[0].password_details[0].password_type == "VAULT_SECRET" &&
      length(oci_psql_configuration.this) == 0 && output.configuration_id == null &&
      oci_psql_db_system.this.storage_details[0].is_regionally_durable &&
      oci_psql_db_system.this.management_policy[0].backup_policy[0].kind == "DAILY" &&
      oci_psql_db_system.this.management_policy[0].backup_policy[0].retention_days == 7 &&
      oci_psql_db_system.this.management_policy[0].pitr_policy[0].kind == "STANDARD" &&
      oci_psql_db_system.this.management_policy[0].pitr_policy[0].restore_days == 7
    )
    error_message = "Expected Vault, regional storage and both seven-day policies."
  }
  assert {
    condition = (
      output.db_system_id == "ocid1.postgresqldbsystem.oc1..example" && output.display_name == "example" &&
      output.db_version == "16" && output.state == "ACTIVE" && output.admin_username == "fkadmin" &&
      output.instance_ids[0] == "instance" &&
      output.ca_certificate == "mock-ca" && output.primary_endpoint.port == 5432 &&
      output.connection_hint == "postgresql://fkadmin@db.example:5432/postgres?sslmode=verify-full"
    )
    error_message = "Unexpected DB outputs."
  }
}

run "connection" {
  command = plan
  variables {
    admin_credentials = {
      username                = "otheradmin"
      password_secret_id      = "ocid1.vaultsecret.oc1..example"
      password_secret_version = "2"
    }
  }
  assert {
    condition = (
      output.ca_certificate == "mock-ca" &&
      output.primary_endpoint.ip_address == "10.0.0.5" && output.primary_endpoint.port == 5432 &&
      output.primary_endpoint.fqdn == "db.example" &&
      output.connection_hint == "postgresql://otheradmin@db.example:5432/postgres?sslmode=verify-full"
    )
    error_message = "Unexpected connection or identity outputs."
  }
}

run "plaintext" {
  command = plan
  variables {
    admin_credentials = { username = "fkadmin" }
    admin_password    = base64encode("mock-only")
  }
  assert {
    condition     = oci_psql_db_system.this.credentials[0].password_details[0].password_type == "PLAIN_TEXT"
    error_message = "Expected plaintext mode."
  }
}

run "managed" {
  command = plan
  variables {
    configuration = { admin_enabled_extensions = ["vector", "hstore"], overrides = { work_mem = "4096" } }
  }
  assert {
    condition = (
      length(oci_psql_configuration.this) == 1 &&
      oci_psql_configuration.this[0].shape == "VM.Standard.E5.Flex" &&
      oci_psql_configuration.this[0].instance_ocpu_count == 0 &&
      oci_psql_configuration.this[0].instance_memory_size_in_gbs == 0 &&
      oci_psql_db_system.this.shape == "PostgreSQL.VM.Standard.E5.Flex" &&
      oci_psql_db_system.this.instance_ocpu_count == 1 &&
      oci_psql_db_system.this.instance_memory_size_in_gbs == 16 &&
      oci_psql_db_system.this.config_id == oci_psql_configuration.this[0].id &&
      output.configuration_id == "ocid1.postgresqlconfiguration.oc1..example" &&
      anytrue([for item in oci_psql_configuration.this[0].db_configuration_overrides[0].items : item.config_key == "oci.admin_enabled_extensions" && item.overriden_config_value == "vector,hstore"])
    )
    error_message = "Expected the DB to use the generated configuration with comma-separated extensions."
  }
}

run "both" {
  command = plan
  variables {
    admin_password = base64encode("mock-only")
  }
  expect_failures = [oci_psql_db_system.this]
}

run "neither" {
  command = plan
  variables {
    admin_credentials = { username = "fkadmin" }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "conflict" {
  command = plan
  variables {
    config_id     = "existing"
    configuration = { overrides = { work_mem = "4096" } }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "small" {
  command = plan
  variables {
    instance_memory_size_in_gbs = 8
  }
  expect_failures = [oci_psql_db_system.this]
}

run "large" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 200
  }
  expect_failures = [oci_psql_db_system.this]
}

run "missing_ad" {
  command = plan
  variables {
    storage = { is_regionally_durable = false }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "extra_ad" {
  command = plan
  variables {
    storage = { availability_domain = "AD-1" }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "version" {
  command = plan
  variables {
    db_version = "13"
  }
  expect_failures = [var.db_version]
}

run "retention_without_backups" {
  command = plan
  variables {
    backup_policy = { kind = "NONE", retention_days = 7 }
  }
  expect_failures = [var.backup_policy]
}

run "bad_days" {
  command = plan
  variables {
    backup_policy = { kind = "DAILY", backup_start = "02:00", days_of_the_week = ["SUNDAY"] }
  }
  expect_failures = [var.backup_policy]
}

run "bad_window" {
  command = plan
  variables {
    pitr_policy = { enabled = true, restore_days = 36 }
  }
  expect_failures = [var.pitr_policy]
}

run "duplicate" {
  command = plan
  variables {
    configuration = { overrides = { "oci.admin_enabled_extensions" = "hstore" }, admin_enabled_extensions = ["vector"] }
  }
  expect_failures = [var.configuration]
}

run "reserved" {
  command = plan
  variables {
    admin_credentials = { username = "postgres" }
  }
  expect_failures = [var.admin_credentials]
}

run "no_version" {
  command = plan
  variables {
    admin_credentials = { username = "fkadmin", password_secret_id = "ocid1.vaultsecret.oc1..example" }
  }
  expect_failures = [var.admin_credentials]
}

run "existing_configuration" {
  command = plan
  variables {
    config_id     = "ocid1.postgresqlconfiguration.oc1..example"
    storage       = { is_regionally_durable = false, availability_domain = "AD-1", iops = 75000 }
    backup_policy = { kind = "NONE" }
    pitr_policy   = { enabled = false }
  }
  assert {
    condition = (
      output.configuration_id == var.config_id &&
      oci_psql_db_system.this.config_id == var.config_id &&
      length(oci_psql_configuration.this) == 0 &&
      oci_psql_db_system.this.management_policy[0].backup_policy[0].kind == "NONE" &&
      oci_psql_db_system.this.management_policy[0].pitr_policy[0].kind == "NONE"
    )
    error_message = "Expected an existing configuration and both policies disabled."
  }
}

run "fixed_weekly" {
  command = plan
  variables {
    shape                       = "PostgreSQL.VM.Standard.E4.1.8GB"
    instance_memory_size_in_gbs = 8
    maintenance_window_start    = "SUN 03:00"
    backup_policy               = { kind = "WEEKLY", days_of_the_week = ["SUNDAY"], backup_start = "02:00" }
  }
}

run "monthly" {
  command = plan
  variables {
    backup_policy = { kind = "MONTHLY", days_of_the_month = [1, 15], backup_start = "02:00", retention_days = 35 }
  }
}
