resource "oci_psql_configuration" "this" {
  count = var.configuration == null ? 0 : 1

  compartment_id = var.compartment_id
  display_name   = coalesce(var.configuration.display_name, substr("${var.display_name}-config", 0, 255))
  description    = var.configuration.description
  db_version     = var.db_version
  # CreateConfiguration uses the VM shape name without the DB system prefix.
  shape       = trimprefix(var.shape, "PostgreSQL.")
  is_flexible = local.flexible
  # A Flex configuration is reusable across DB sizes. OCI represents unset sizes as zero.
  instance_ocpu_count         = local.flexible ? 0 : var.instance_ocpu_count
  instance_memory_size_in_gbs = local.flexible ? 0 : var.instance_memory_size_in_gbs
  freeform_tags               = var.freeform_tags
  defined_tags                = var.defined_tags

  db_configuration_overrides {
    dynamic "items" {
      for_each = local.overrides
      content {
        config_key             = items.key
        overriden_config_value = items.value
      }
    }
  }

  lifecycle {
    create_before_destroy = true
  }
}

resource "oci_psql_db_system" "this" {
  compartment_id              = var.compartment_id
  display_name                = var.display_name
  description                 = var.description
  db_version                  = var.db_version
  instance_count              = var.instance_count
  shape                       = var.shape
  instance_ocpu_count         = var.instance_ocpu_count
  instance_memory_size_in_gbs = var.instance_memory_size_in_gbs
  config_id                   = local.configuration_id
  apply_config                = var.apply_config
  freeform_tags               = var.freeform_tags
  defined_tags                = var.defined_tags

  dynamic "instances_details" {
    for_each = var.instances_details
    content {
      display_name = instances_details.value.display_name
      description  = instances_details.value.description
      private_ip   = instances_details.value.private_ip
    }
  }

  dynamic "source" {
    for_each = var.replica_of[*]
    content {
      source_type          = "DB_SYSTEM"
      primary_db_system_id = source.value.primary_db_system_id
    }
  }

  dynamic "replication_config" {
    for_each = var.replication[*]
    content {
      is_rpo_enforced = replication_config.value.rpo_enforced
      rpo_in_seconds  = tostring(replication_config.value.rpo_seconds)
    }
  }

  network_details {
    is_reader_endpoint_enabled     = var.reader_endpoint_enabled ? true : null
    subnet_id                      = var.subnet_id
    nsg_ids                        = var.nsg_ids
    primary_db_endpoint_private_ip = var.primary_db_endpoint_private_ip
  }

  storage_details {
    system_type           = "OCI_OPTIMIZED_STORAGE"
    is_regionally_durable = var.storage.is_regionally_durable
    availability_domain   = var.storage.availability_domain
    iops                  = tostring(var.storage.iops)
  }

  dynamic "credentials" {
    for_each = local.standby ? [] : [1]
    content {
      username = var.admin_credentials.username
      password_details {
        password_type  = local.vault ? "VAULT_SECRET" : "PLAIN_TEXT"
        secret_id      = var.admin_credentials.password_secret_id
        secret_version = var.admin_credentials.password_secret_version
        password       = var.admin_password
      }
    }
  }

  dynamic "management_policy" {
    for_each = local.standby ? [] : [1]
    content {
      maintenance_window_start = var.maintenance_window_start
      backup_policy {
        kind              = var.backup_policy.kind
        backup_start      = var.backup_policy.backup_start
        retention_days    = var.backup_policy.retention_days
        days_of_the_week  = var.backup_policy.days_of_the_week
        days_of_the_month = var.backup_policy.days_of_the_month
      }
      pitr_policy {
        kind         = var.pitr_policy.enabled ? "STANDARD" : "NONE"
        restore_days = var.pitr_policy.enabled ? coalesce(var.pitr_policy.restore_days, 7) : null
      }
    }
  }

  lifecycle {
    precondition {
      condition     = length(var.instances_details) == 0 || length(var.instances_details) == var.instance_count
      error_message = "Leave instances_details empty or supply one object per node."
    }
    precondition {
      condition     = !local.standby || (!local.vault && var.admin_password == null)
      error_message = "A warm standby inherits users. Supply only the matching administrator username."
    }
    precondition {
      condition     = !local.standby || (var.backup_policy.kind == "NONE" && !var.pitr_policy.enabled && var.maintenance_window_start == null)
      error_message = "Standby creation omits management policies. Set backup kind NONE, disable PITR and omit maintenance_window_start."
    }
    precondition {
      condition     = var.replication == null || (!local.standby && var.instance_ocpu_count >= 2 && var.instance_memory_size_in_gbs >= 32)
      error_message = "Configure replication on the primary only, with at least 2 OCPUs and 32 GB."
    }
    precondition {
      condition     = local.standby || (local.vault != (var.admin_password != null))
      error_message = "Supply exactly one of password_secret_id or admin_password."
    }
    precondition {
      condition     = var.configuration == null || var.config_id == null
      error_message = "Choose either configuration or config_id."
    }
    precondition {
      condition = !local.flexible || (
        var.instance_memory_size_in_gbs >= max(16, var.instance_ocpu_count) &&
        var.instance_memory_size_in_gbs <= 64 * var.instance_ocpu_count &&
        floor(var.instance_memory_size_in_gbs) == var.instance_memory_size_in_gbs
      )
      error_message = "Flex requires whole GB, at least 16 total and 1–64 per OCPU. Fixed shapes skip this check."
    }
    precondition {
      condition     = var.storage.is_regionally_durable ? var.storage.availability_domain == null : try(trimspace(var.storage.availability_domain) != "", false)
      error_message = "Supply availability_domain only and always for nonregional storage."
    }
  }
}
