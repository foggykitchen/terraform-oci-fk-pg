locals {
  flexible = !can(regex("[.][0-9]+[.][0-9]+GB$", var.shape))
  vault    = var.admin_credentials.password_secret_id != null
  overrides = var.configuration == null ? {} : merge(
    var.configuration.overrides,
    length(var.configuration.admin_enabled_extensions) == 0 ? {} : {
      "oci.admin_enabled_extensions" = join(",", var.configuration.admin_enabled_extensions)
    }
  )
  configuration_id = var.configuration == null ? var.config_id : oci_psql_configuration.this[0].id
}

resource "oci_psql_configuration" "this" {
  count = var.configuration == null ? 0 : 1

  compartment_id              = var.compartment_id
  display_name                = coalesce(var.configuration.display_name, substr("${var.display_name}-config", 0, 255))
  description                 = var.configuration.description
  db_version                  = var.db_version
  shape                       = var.shape
  is_flexible                 = local.flexible
  instance_ocpu_count         = var.instance_ocpu_count
  instance_memory_size_in_gbs = var.instance_memory_size_in_gbs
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
  instance_count              = 1
  shape                       = var.shape
  instance_ocpu_count         = var.instance_ocpu_count
  instance_memory_size_in_gbs = var.instance_memory_size_in_gbs
  config_id                   = local.configuration_id
  apply_config                = var.apply_config
  freeform_tags               = var.freeform_tags
  defined_tags                = var.defined_tags

  network_details {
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

  credentials {
    username = var.admin_credentials.username
    password_details {
      password_type  = local.vault ? "VAULT_SECRET" : "PLAIN_TEXT"
      secret_id      = var.admin_credentials.password_secret_id
      secret_version = var.admin_credentials.password_secret_version
      password       = var.admin_password
    }
  }

  management_policy {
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

  lifecycle {
    precondition {
      condition     = local.vault != (var.admin_password != null)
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

module "connection" {
  source         = "./modules/connection"
  db_system_id   = oci_psql_db_system.this.id
  admin_username = var.admin_credentials.username
}
