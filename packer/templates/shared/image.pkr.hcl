# Image identity shared by every builder. Each build template links this
# file. The builder variable stays in each template: it names that
# template's backend. Source and checksum variables stay in each template
# too: every builder pins a different kind of source.

variable "image_id" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*$", var.image_id))
    error_message = "The image_id must be a lowercase name containing letters, numbers, and hyphens."
  }
}

variable "os_id" {
  type = string
}

variable "os_major" {
  type = string
}

variable "arch" {
  type = string

  validation {
    condition     = var.arch == "amd64"
    error_message = "The arch must be amd64 for the supported recipes."
  }
}

# One CalVer pattern for every builder: year.month.day.bump. The date is
# the UTC day of the bump, the month and day carry a leading zero, and the
# bump starts at 0 without one.
variable "version" {
  type = string

  validation {
    condition     = can(regex("^20[0-9]{2}[.](0[1-9]|1[0-2])[.](0[1-9]|[12][0-9]|3[01])[.](0|[1-9][0-9]*)$", var.version))
    error_message = "The version must be a CalVer string like 2026.12.23.0: year.month.day.bump, with a leading zero on month and day, none on the bump."
  }
}

variable "build_id" {
  type = string

  validation {
    condition     = can(regex("^[0-9]{8}T[0-9]{6}Z-[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$", var.build_id))
    error_message = "The build_id must contain a UTC timestamp and canonical lowercase UUIDv4."
  }
}

variable "source_revision" {
  type = string

  validation {
    condition     = can(regex("^[0-9a-f]{40}$", var.source_revision))
    error_message = "The source_revision must be a full lowercase Git commit ID."
  }
}

variable "manifest_path" {
  type = string

  validation {
    condition     = startswith(var.manifest_path, "/") && endswith(var.manifest_path, "/packer.json")
    error_message = "The manifest_path must be an absolute per-build packer.json path."
  }
}
