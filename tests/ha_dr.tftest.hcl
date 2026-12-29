mock_provider "oci" {
  mock_resource "oci_psql_db_system" {
    defaults = {
      id        = "ocid1.postgresqldbsystem.oc1..target"
      instances = [{ id = "only", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }]
    }
  }
  mock_data "oci_psql_db_system_primary_db_instance" {
    defaults = { db_instance_id = "writer" }
  }
  mock_data "oci_psql_db_system_connection_detail" {
    defaults = {
      primary_db_endpoint = [{ fqdn = "writer.example", ip_address = null, port = 5432 }]
      reader_endpoint     = [{ fqdn = "reader.example", ip_address = null, port = 5432 }]
    }
  }
}

variables {
  compartment_id    = "ocid1.compartment.oc1..example"
  subnet_id         = "ocid1.subnet.oc1..example"
  display_name      = "test"
  db_version        = "16"
  admin_credentials = { username = "labadmin", password_secret_id = "ocid1.vaultsecret.oc1..example", password_secret_version = "1" }
}

run "three_nodes" {
  override_resource {
    target = oci_psql_db_system.this
    values = { instances = [{ id = "reader-a", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }, { id = "writer", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }, { id = "reader-b", availability_domain = null, description = null, display_name = null, lifecycle_details = null, state = null, time_created = null, time_updated = null }] }
  }
  command = plan
  variables {
    instance_count          = 3
    reader_endpoint_enabled = true
    instances_details       = [{ display_name = "a" }, { description = "b" }, { display_name = "c" }]
  }
  assert {
    condition = (oci_psql_db_system.this.instance_count == 3 &&
      oci_psql_db_system.this.instances_details[1].description == "b" &&
      oci_psql_db_system.this.network_details[0].is_reader_endpoint_enabled &&
      output.reader_endpoint.fqdn == "reader.example" &&
      output.primary_instance_id == "writer" &&
    toset(output.replica_instance_ids) == toset(["reader-a", "reader-b"]))
    error_message = "Expected two local readers and an independent writer lookup."
  }
}

run "warm_standby" {
  command = plan
  variables {
    replica_of        = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    admin_credentials = { username = "labadmin" }
    backup_policy     = { kind = "NONE" }
    pitr_policy       = { enabled = false }
  }
  assert {
    condition = (oci_psql_db_system.this.source[0].source_type == "DB_SYSTEM" &&
      oci_psql_db_system.this.source[0].primary_db_system_id == var.replica_of.primary_db_system_id &&
      length(oci_psql_db_system.this.credentials) == 0 &&
      length(oci_psql_db_system.this.management_policy) == 0 &&
    output.reader_endpoint == null && output.primary_instance_id == "only" && length(output.replica_instance_ids) == 0)
    error_message = "Unexpected warm_standby configuration."
  }
}

run "primary_defaults" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = false }
  }
  assert {
    condition     = output.replication_status.rpo_seconds == 300 && !output.replication_status.rpo_enforced
    error_message = "Unexpected primary_defaults configuration."
  }
}

run "primary_max" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = true, rpo_seconds = 10800 }
  }
  assert {
    condition     = output.replication_status.rpo_seconds == 10800 && output.replication_status.rpo_enforced
    error_message = "Unexpected primary_max configuration."
  }
}

run "reader_single" {
  command = plan
  variables {
    reader_endpoint_enabled = true
  }
  assert {
    condition     = output.reader_endpoint.port == 5432
    error_message = "Unexpected reader_single configuration."
  }
}

run "reject_zero" {
  command = plan
  variables {
    instance_count = 0
  }
  expect_failures = [var.instance_count]
}

run "reject_nine" {
  command = plan
  variables {
    instance_count = 9
  }
  expect_failures = [var.instance_count]
}

run "reject_fraction" {
  command = plan
  variables {
    instance_count = 1.5
  }
  expect_failures = [var.instance_count]
}

run "reject_details" {
  command = plan
  variables {
    instances_details = [{}, {}]
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_source" {
  command = plan
  variables {
    replica_of        = { primary_db_system_id = "invalid" }
    admin_credentials = { username = "labadmin" }
    backup_policy     = { kind = "NONE" }
    pitr_policy       = { enabled = false }
  }
  expect_failures = [var.replica_of]
}

run "reject_vault" {
  command = plan
  variables {
    replica_of    = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    backup_policy = { kind = "NONE" }
    pitr_policy   = { enabled = false }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_plaintext" {
  command = plan
  variables {
    replica_of        = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    admin_credentials = { username = "labadmin" }
    backup_policy     = { kind = "NONE" }
    pitr_policy       = { enabled = false }
    admin_password    = base64encode("mock-only")
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_backup" {
  command = plan
  variables {
    replica_of        = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    admin_credentials = { username = "labadmin" }
    backup_policy     = { kind = "DAILY", backup_start = "01:00" }
    pitr_policy       = { enabled = false }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_pitr" {
  command = plan
  variables {
    replica_of        = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    admin_credentials = { username = "labadmin" }
    backup_policy     = { kind = "NONE" }
    pitr_policy       = { enabled = true }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_maintenance" {
  command = plan
  variables {
    replica_of               = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    admin_credentials        = { username = "labadmin" }
    backup_policy            = { kind = "NONE" }
    pitr_policy              = { enabled = false }
    maintenance_window_start = "SUN 03:00"
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_standby_rpo" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = false }
    replica_of                  = { primary_db_system_id = "ocid1.postgresqldbsystem.oc1..origin" }
    admin_credentials           = { username = "labadmin" }
    backup_policy               = { kind = "NONE" }
    pitr_policy                 = { enabled = false }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_small_cpu" {
  command = plan
  variables {
    instance_ocpu_count         = 1
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = false }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_small_memory" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 16
    replication                 = { rpo_enforced = false }
  }
  expect_failures = [oci_psql_db_system.this]
}

run "reject_seconds_299" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = true, rpo_seconds = 299 }
  }
  expect_failures = [var.replication]
}

run "reject_seconds_10801" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = true, rpo_seconds = 10801 }
  }
  expect_failures = [var.replication]
}

run "reject_seconds_300_5" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = true, rpo_seconds = 300.5 }
  }
  expect_failures = [var.replication]
}

run "reject_null_flag" {
  command = plan
  variables {
    instance_ocpu_count         = 2
    instance_memory_size_in_gbs = 32
    replication                 = { rpo_enforced = null }
  }
  expect_failures = [var.replication]
}
