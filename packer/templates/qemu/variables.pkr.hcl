# Image identity lives in shared/image.pkr.hcl, linked into this directory.
# The local qemu builder uses no node file, so it keeps its own hardware
# declarations. guest_disk_gib stays in GiB here; source.pkr.hcl converts
# it to the megabytes the plugin takes.

variable "source_image" {
  type        = string
  description = "Dated Debian cloud disk the build starts from."

  validation {
    condition     = can(regex("^https://.*/[0-9]{8}-[0-9]+/[^/]+\\.qcow2$", var.source_image))
    error_message = "The source_image must be an HTTPS qcow2 URL in a dated release directory."
  }
}

variable "source_checksum" {
  type        = string
  description = "Published checksum of the cloud disk, in the sha512:digest form."

  validation {
    condition     = can(regex("^sha512:[0-9a-f]{128}$", var.source_checksum))
    error_message = "The source_checksum must be an explicit SHA512 digest."
  }
}

variable "guest_memory" {
  type        = number
  description = "Memory in megabytes for the build guest."
}

variable "guest_cores" {
  type        = number
  description = "Virtual CPU count for the build guest."
}

variable "guest_disk_gib" {
  type = number

  validation {
    condition     = var.guest_disk_gib > 0
    error_message = "The guest_disk_gib must be a positive number of GiB."
  }
}

variable "qemu_format" {
  type        = string
  default     = "qcow2"
  description = "Disk image format the builder emits."
}

variable "qemu_output_directory" {
  type        = string
  description = "Base directory for build output. Each build gets its own build_id subdirectory."
}

variable "qemu_binary" {
  type        = string
  default     = "qemu-system-x86_64"
  description = "The QEMU binary the builder runs."
}

variable "qemu_accelerator" {
  type        = string
  default     = ""
  description = "Accelerator for the build guest. Empty lets QEMU pick KVM when available and TCG otherwise."
}

variable "qemu_ssh_timeout" {
  type        = string
  default     = "10m"
  description = "Timeout for the first guest boot and SSH readiness."
}

variable "qemu_shutdown_timeout" {
  type        = string
  default     = "5m"
  description = "Time the guest gets to remove the build account and power off."
}

variable "builder" {
  type = string

  validation {
    condition     = var.builder == "qemu"
    error_message = "The builder must be qemu for this backend."
  }
}

variable "build_user" {
  type        = string
  description = "Throwaway account for the bake. The build removes it before it publishes the image."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.build_user)) && !contains(["root", "admin"], var.build_user)
    error_message = "The build_user must be a throwaway name. The root and admin accounts stay in the image."
  }
}

variable "ansible_limit" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.ansible_limit))
    error_message = "The ansible_limit must be a safe Ansible inventory name."
  }
}
