# Node facts live in shared/node.pkr.hcl, guest hardware in
# shared/guest.pkr.hcl, and image identity in shared/image.pkr.hcl, all
# linked into this directory.

# The build guest becomes the golden template, so it takes its ID from the
# 9000 to 9099 template range. Workload VMs stay at or below 8999.
variable "build_vmid" {
  type        = number
  description = "VM ID of the ephemeral builder. The golden template keeps this ID."

  validation {
    condition     = var.build_vmid >= 9000 && var.build_vmid <= 9099
    error_message = "The build_vmid must be a VM ID in the 9000 to 9099 template range."
  }
}

variable "source_image" {
  type        = string
  description = "Debian netinst ISO URL the build boots. The node downloads it into the ISO storage."

  validation {
    condition     = can(regex("^https://.*\\.iso$", var.source_image))
    error_message = "The source_image must be an exact HTTPS ISO URL."
  }
}

variable "source_checksum" {
  type        = string
  description = "Checksum of the boot ISO, in the sha512:digest form."

  validation {
    condition     = can(regex("^sha512:[0-9a-f]{128}$", var.source_checksum))
    error_message = "The source_checksum must be an explicit SHA512 digest."
  }
}

variable "guest_disk_gib" {
  type = number

  validation {
    condition     = var.guest_disk_gib > 0
    error_message = "The guest_disk_gib must be a positive number of GiB."
  }
}

variable "builder" {
  type = string

  validation {
    condition     = var.builder == "iso"
    error_message = "The builder must be iso for this backend."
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

variable "install_disk" {
  type        = string
  default     = "/dev/sda"
  description = "Device the installer partitions and writes the image to."

  validation {
    condition     = can(regex("^/dev/[a-z]+$", var.install_disk))
    error_message = "The install_disk must be a /dev/ device name, like /dev/sda."
  }
}

variable "ansible_limit" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.ansible_limit))
    error_message = "The ansible_limit must be a safe Ansible inventory name."
  }
}

variable "http_interface" {
  type        = string
  default     = ""
  description = "The interface that serves the preseed over HTTP. Left empty, Packer picks the first non-loopback address."
}
