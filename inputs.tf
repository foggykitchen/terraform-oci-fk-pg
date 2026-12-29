variable "compartment_id" {
  description = "Compartment for the DB system and any managed configuration."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^ocid1[.](compartment|tenancy)[.][a-z0-9]+[.][^.]*[.][^[:space:]]+$", var.compartment_id))
    error_message = "Supply a compartment or root tenancy OCID."
  }
}

variable "display_name" {
  description = "Nonblank DB system display name, 1–255 characters."
  type        = string
  nullable    = false
  validation {
    condition     = length(trimspace(var.display_name)) > 0 && length(var.display_name) <= 255
    error_message = "Supply a nonblank name of up to 255 characters."
  }
}

variable "db_version" {
  description = "Required PostgreSQL major version (14, 15, 16 or 17) with no default. Changing it replaces the DB system because in-place major upgrades are disabled."
  type        = string
  nullable    = false
  validation {
    condition     = contains(["14", "15", "16", "17"], var.db_version)
    error_message = "Select PostgreSQL major version 14, 15, 16 or 17."
  }
}

variable "description" {
  description = "Optional description of the DB system."
  type        = string
  default     = null
}

variable "subnet_id" {
  description = "Existing private IPv4-only subnet OCID. Changing it replaces the DB system."
  type        = string
  nullable    = false
  validation {
    condition     = can(regex("^ocid1[.]subnet[.][a-z0-9]+[.][^.]*[.][^[:space:]]+$", var.subnet_id))
    error_message = "Supply a subnet OCID."
  }
}

variable "nsg_ids" {
  description = "OCIDs of existing network security groups for the DB endpoint. The default empty list attaches none."
  type        = list(string)
  default     = []
}

variable "primary_db_endpoint_private_ip" {
  description = "Optional fixed private IP in subnet_id (null lets OCI choose). Changing it replaces the DB system."
  type        = string
  default     = null
}

variable "shape" {
  description = "PostgreSQL shape name, default PostgreSQL.VM.Standard.E5.Flex (verify regional availability). Fixed shapes with a suffix such as .2.32GB skip the Flex sizing check."
  type        = string
  default     = "PostgreSQL.VM.Standard.E5.Flex"
  nullable    = false
}

variable "instance_ocpu_count" {
  description = "Whole number of OCPUs per DB instance, with a minimum and default of 1."
  type        = number
  default     = 1
  nullable    = false
  validation {
    condition     = var.instance_ocpu_count >= 1 && floor(var.instance_ocpu_count) == var.instance_ocpu_count
    error_message = "Supply a positive whole number of OCPUs."
  }
}

variable "instance_memory_size_in_gbs" {
  description = "Memory per DB instance in GB, default 16. Flex shapes require whole GB, at least 16 GB total and 1–64 GB per OCPU."
  type        = number
  default     = 16
  nullable    = false
}

variable "storage" {
  description = "Storage uses is_regionally_durable (default true), availability_domain (required exactly when false) and optional iops. Changing durability or availability domain replaces the DB system."
  type = object({
    is_regionally_durable = optional(bool, true)
    availability_domain   = optional(string)
    iops                  = optional(number)
  })
  default  = {}
  nullable = false
}

variable "admin_credentials" {
  description = "Administrator username and, for Vault, the existing secret OCID (password_secret_id) and positive version number (password_secret_version). Changing the username replaces the DB system."
  type = object({
    username                = string
    password_secret_id      = optional(string)
    password_secret_version = optional(string)
  })
  nullable = false
  validation {
    condition     = can(regex("^[A-Za-z_][A-Za-z0-9_]{0,62}$", var.admin_credentials.username)) && try(!contains(["postgres", "public", "current_user", "session_user", "current_role", "user"], lower(var.admin_credentials.username)) && !startswith(lower(var.admin_credentials.username), "pg_"), false)
    error_message = "Choose a non-reserved administrator identifier (1–63 ASCII letters, digits or underscores, no leading digit, postgres or pg_ prefix)."
  }
  validation {
    condition = var.admin_credentials.password_secret_id == null ? var.admin_credentials.password_secret_version == null : (
      can(regex("^ocid1[.]vaultsecret[.][a-z0-9]+[.][^.]*[.][^[:space:]]+$", var.admin_credentials.password_secret_id)) &&
      can(regex("^[1-9][0-9]*$", var.admin_credentials.password_secret_version))
    )
    error_message = "Vault requires a vaultsecret OCID and positive numeric version together."
  }
}

variable "admin_password" {
  description = "Plaintext administrator password, mutually exclusive with admin_credentials.password_secret_id. This sensitive value persists in state."
  type        = string
  default     = null
  sensitive   = true
}

variable "config_id" {
  description = "Existing compatible configuration OCID, mutually exclusive with configuration. OCI uses service defaults when both are null."
  type        = string
  default     = null
}

variable "configuration" {
  description = "Create a configuration instead of using config_id, with optional display_name and description. Supply at least one entry in the overrides map or admin_enabled_extensions list."
  type = object({
    display_name             = optional(string)
    description              = optional(string)
    overrides                = optional(map(string), {})
    admin_enabled_extensions = optional(list(string), [])
  })
  default = null
  validation {
    condition = var.configuration == null ? true : (
      length(var.configuration.admin_enabled_extensions) == 0 || !contains(keys(var.configuration.overrides), "oci.admin_enabled_extensions")
    )
    error_message = "Specify the extension list only once."
  }
}

variable "apply_config" {
  description = "RELOAD or RESTART on a configuration change or resize. Null uses the provider default of RELOAD."
  type        = string
  default     = null
  validation {
    condition     = var.apply_config == null ? true : contains(["RESTART", "RELOAD"], var.apply_config)
    error_message = "Choose RESTART or RELOAD."
  }
}

variable "backup_policy" {
  description = "Use kind DAILY, WEEKLY (days_of_the_week) or MONTHLY (days_of_the_month) with backup_start (HH:MM UTC) and optional retention_days (1–35), or NONE alone. Default is DAILY at 02:00 UTC for 7 days."
  type = object({
    kind              = string
    backup_start      = optional(string)
    retention_days    = optional(number)
    days_of_the_week  = optional(list(string))
    days_of_the_month = optional(list(number))
  })
  default  = { kind = "DAILY", backup_start = "02:00", retention_days = 7 }
  nullable = false
  validation {
    condition = contains(["DAILY", "WEEKLY", "MONTHLY", "NONE"], var.backup_policy.kind) && (
      var.backup_policy.kind == "NONE" ?
      var.backup_policy.backup_start == null && var.backup_policy.retention_days == null :
      can(regex("^([01][0-9]|2[0-3]):[0-5][0-9]$", var.backup_policy.backup_start))
    )
    error_message = "Use DAILY, WEEKLY or MONTHLY with HH:MM UTC, or NONE without start or retention."
  }
  validation {
    condition     = var.backup_policy.retention_days == null ? true : contains(range(1, 36), var.backup_policy.retention_days)
    error_message = "Retention must be 1–35 days."
  }
  validation {
    condition     = var.backup_policy.kind == "WEEKLY" ? try(length(var.backup_policy.days_of_the_week) > 0 && alltrue([for day in var.backup_policy.days_of_the_week : contains(["MONDAY", "TUESDAY", "WEDNESDAY", "THURSDAY", "FRIDAY", "SATURDAY", "SUNDAY"], day)]), false) : var.backup_policy.days_of_the_week == null
    error_message = "Only WEEKLY requires days_of_the_week such as SUNDAY."
  }
  validation {
    condition     = var.backup_policy.kind == "MONTHLY" ? try(length(var.backup_policy.days_of_the_month) > 0 && alltrue([for day in var.backup_policy.days_of_the_month : contains(range(1, 32), day)]), false) : var.backup_policy.days_of_the_month == null
    error_message = "Only MONTHLY requires days_of_the_month from 1 to 31."
  }
}

variable "pitr_policy" {
  description = "Set enabled to control point-in-time recovery and restore_days to a window of 1–35 days. Recovery is enabled by default with a 7-day window."
  type = object({
    enabled      = bool
    restore_days = optional(number)
  })
  default  = { enabled = true, restore_days = 7 }
  nullable = false
  validation {
    condition     = var.pitr_policy.restore_days == null ? true : contains(range(1, 36), var.pitr_policy.restore_days)
    error_message = "The recovery window must be 1–35 days."
  }
}

variable "maintenance_window_start" {
  description = "UTC weekday and time for maintenance, such as SUN 03:00. Null keeps the service default."
  type        = string
  default     = null
  validation {
    condition     = var.maintenance_window_start == null ? true : can(regex("(?i)^(mon|tue|wed|thu|fri|sat|sun) ([01][0-9]|2[0-3]):[0-5][0-9]$", var.maintenance_window_start))
    error_message = "Use a UTC maintenance start such as SUN 03:00."
  }
}

variable "defined_tags" {
  description = "String map of defined tags applied to the DB system and any configuration created by this module."
  type        = map(string)
  default     = {}
}

variable "freeform_tags" {
  description = "String map of freeform tags applied to the DB system and any configuration created by this module."
  type        = map(string)
  default     = {}
}

variable "instance_count" {
  description = "Total nodes at creation, including the primary, from 1 to 8. Defaults to 1. In-place node changes require separate patch operations."
  type        = number
  default     = 1
  nullable    = false
  validation {
    condition     = contains(range(1, 9), var.instance_count)
    error_message = "Choose a whole number of nodes from 1 to 8."
  }
}

variable "instances_details" {
  description = "Optional per-node display_name, description and private_ip. Supply one entry per node or leave empty. Changing this list replaces the DB system."
  type = list(object({
    display_name = optional(string)
    description  = optional(string)
    private_ip   = optional(string)
  }))
  default  = []
  nullable = false
}

variable "reader_endpoint_enabled" {
  description = "Enable the reader endpoint. With only one node it routes to the writer. Defaults to false."
  type        = bool
  default     = false
  nullable    = false
}

variable "replica_of" {
  description = "Create a warm standby from primary_db_system_id. Use only on a new DB system. Changing a live relationship can overwrite data."
  type        = object({ primary_db_system_id = string })
  default     = null
  validation {
    condition     = var.replica_of == null ? true : can(regex("^ocid1[.]postgresqldbsystem[.][a-z0-9]+[.][^.]*[.][^[:space:]]+$", var.replica_of.primary_db_system_id))
    error_message = "Supply the source PostgreSQL DB system OCID."
  }
}

variable "replication" {
  description = "Primary RPO policy. Set rpo_enforced and optionally rpo_seconds (300–10800, default 300). Enforcement can suspend writes when replication lags."
  type = object({
    rpo_enforced = bool
    rpo_seconds  = optional(number, 300)
  })
  default = null
  validation {
    condition     = var.replication == null ? true : (var.replication.rpo_enforced != null && var.replication.rpo_seconds >= 300 && var.replication.rpo_seconds <= 10800 && floor(var.replication.rpo_seconds) == var.replication.rpo_seconds)
    error_message = "Specify rpo_enforced and a whole number of seconds from 300 through 10800."
  }
}
