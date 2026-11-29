variable "rustfs_app_enabled" {
  description = "Install the RustFS catalog application. Turning it off after install plans removal."
  type        = bool
  default     = false
  nullable    = false

  validation {
    condition = !var.rustfs_app_enabled || try(
      contains(keys(var.datasets), "rustfs") &&
      var.datasets["rustfs"].name == var.rustfs_app_dataset &&
      var.datasets["rustfs"].share_type == "APPS" &&
      length(trimspace(var.rustfs_app_dataset)) > 0,
      false
    )
    error_message = "Enable the app only with a \"rustfs\" datasets entry named by rustfs_app_dataset with share_type = \"APPS\"."
  }

  validation {
    condition = !var.rustfs_app_enabled || try(
      var.rustfs_app_version != null &&
      length(var.rustfs_app_version) > 0 &&
      trimspace(var.rustfs_app_version) == var.rustfs_app_version &&
      can(regex("^[0-9]+(\\.[0-9]+)+$", var.rustfs_app_version)),
      false
    )
    error_message = "Set rustfs_app_version to a pinned catalog version such as 1.1.47."
  }

  validation {
    condition = !var.rustfs_app_enabled || try(
      length(var.rustfs_app_access_key) >= 3 &&
      length(var.rustfs_app_access_key) <= 20 &&
      length(var.rustfs_app_secret_key) >= 8 &&
      length(var.rustfs_app_secret_key) <= 40,
      false
    )
    error_message = "Set rustfs_app_access_key (3 to 20 characters) and rustfs_app_secret_key (8 to 40 characters)."
  }

  validation {
    condition = !var.rustfs_app_enabled || try(
      var.rustfs_app_certificate_id > 0 &&
      floor(var.rustfs_app_certificate_id) == var.rustfs_app_certificate_id,
      false
    )
    error_message = "Set rustfs_app_certificate_id to the positive ID of an existing TrueNAS certificate."
  }
}

variable "rustfs_app_version" {
  description = "Catalog chart version to install. Read the offered version from the TrueNAS catalog."
  type        = string
  default     = null
}

variable "rustfs_app_dataset" {
  description = "Dataset holding the RustFS data, as a dataset name under tank/."
  type        = string
  default     = "tank/rustfs"
  nullable    = false
}

variable "rustfs_app_api_port" {
  description = "Published HTTPS API port of the RustFS application."
  type        = number
  default     = 30292
  nullable    = false

  validation {
    condition = (
      var.rustfs_app_api_port >= 1 &&
      var.rustfs_app_api_port <= 65535 &&
      floor(var.rustfs_app_api_port) == var.rustfs_app_api_port
    )
    error_message = "rustfs_app_api_port must be a whole number from 1 to 65535."
  }

  validation {
    condition     = var.rustfs_app_api_port != var.rustfs_app_web_port
    error_message = "rustfs_app_api_port and rustfs_app_web_port must differ."
  }
}

variable "rustfs_app_web_port" {
  description = "Console port of the RustFS application."
  type        = number
  default     = 30293
  nullable    = false

  validation {
    condition = (
      var.rustfs_app_web_port >= 1 &&
      var.rustfs_app_web_port <= 65535 &&
      floor(var.rustfs_app_web_port) == var.rustfs_app_web_port
    )
    error_message = "rustfs_app_web_port must be a whole number from 1 to 65535."
  }
}

variable "rustfs_app_web_published" {
  description = "Publish the RustFS Console port for operator testing. Off leaves it exposed to the container only. The NAS firewall must still restrict it."
  type        = bool
  default     = false
  nullable    = false
}

variable "rustfs_app_certificate_id" {
  description = "TrueNAS certificate ID for the RustFS API. Without it the chart serves HTTP."
  type        = number
  default     = null
}

variable "rustfs_app_access_key" {
  description = "RustFS admin access key, minted outside Terraform."
  type        = string
  default     = null
  sensitive   = true
}

variable "rustfs_app_secret_key" {
  description = "RustFS admin secret key, minted outside Terraform."
  type        = string
  default     = null
  sensitive   = true
}

variable "rest_server_app_enabled" {
  description = "Install the Restic REST server catalog application. Turning it off after install plans removal."
  type        = bool
  default     = false
  nullable    = false

  validation {
    condition = !var.rest_server_app_enabled || try(
      contains(keys(var.datasets), "restic") &&
      var.datasets["restic"].name == var.rest_server_app_dataset &&
      var.datasets["restic"].share_type == "APPS" &&
      length(trimspace(var.rest_server_app_dataset)) > 0,
      false
    )
    error_message = "Enable the app only with a \"restic\" datasets entry named by rest_server_app_dataset with share_type = \"APPS\"."
  }

  validation {
    condition = !var.rest_server_app_enabled || try(
      var.rest_server_app_version != null &&
      length(var.rest_server_app_version) > 0 &&
      trimspace(var.rest_server_app_version) == var.rest_server_app_version &&
      can(regex("^[0-9]+(\\.[0-9]+)+$", var.rest_server_app_version)),
      false
    )
    error_message = "Set rest_server_app_version to a pinned catalog version such as 1.1.17."
  }

  validation {
    condition = !var.rest_server_app_enabled || try(
      var.rest_server_app_certificate_id > 0 &&
      floor(var.rest_server_app_certificate_id) == var.rest_server_app_certificate_id,
      false
    )
    error_message = "Set rest_server_app_certificate_id to the positive ID of an existing TrueNAS certificate."
  }

  validation {
    condition = !var.rest_server_app_enabled || try(
      length(var.rest_server_app_users) > 0 && alltrue([
        for username, password in var.rest_server_app_users :
        can(regex("^[a-z0-9][a-z0-9_-]*$", username)) && try(length(password) >= 8, false)
      ]),
      false
    )
    error_message = "Set at least one lowercase rest_server_app_users entry with a password of at least eight characters."
  }

  validation {
    condition = !var.rest_server_app_enabled || !var.rustfs_app_enabled || (
      var.rest_server_app_port != var.rustfs_app_api_port &&
      (!var.rustfs_app_web_published || var.rest_server_app_port != var.rustfs_app_web_port)
    )
    error_message = "When both apps are enabled, rest_server_app_port must not collide with a published RustFS port."
  }
}

variable "rest_server_app_version" {
  description = "Pinned community catalog chart version."
  type        = string
  default     = null
}

variable "rest_server_app_dataset" {
  description = "Dataset holding Restic repositories, as a dataset name under tank/."
  type        = string
  default     = "tank/restic"
  nullable    = false
}

variable "rest_server_app_port" {
  description = "Published HTTPS port of the Restic REST server."
  type        = number
  default     = 30248
  nullable    = false

  validation {
    condition = (
      var.rest_server_app_port >= 1 &&
      var.rest_server_app_port <= 65535 &&
      floor(var.rest_server_app_port) == var.rest_server_app_port
    )
    error_message = "rest_server_app_port must be a whole number from 1 to 65535."
  }
}

variable "rest_server_app_certificate_id" {
  description = "TrueNAS certificate ID for the Restic REST server."
  type        = number
  default     = null
}

variable "rest_server_app_append_only" {
  description = "Prevent clients from deleting repository data. This disables restic prune."
  type        = bool
  default     = false
  nullable    = false
}

variable "rest_server_app_users" {
  description = "Basic-auth users for private repositories. Mint passwords outside Terraform."
  type        = map(string)
  default     = {}
  nullable    = false
  sensitive   = true
}
