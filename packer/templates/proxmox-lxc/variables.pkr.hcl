# Node facts live in shared/node.pkr.hcl and image identity in
# shared/image.pkr.hcl, both linked into this directory.

variable "builder" {
  type = string

  validation {
    condition     = var.builder == "lxc"
    error_message = "The builder must be lxc for this backend."
  }
}

variable "ansible_limit" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.ansible_limit))
    error_message = "The ansible_limit must be a safe Ansible inventory name."
  }
}

# The plugin takes the container ID as a string. Build guests and test
# clones live in 9900 to 9999, clear of the 9000 to 9099 template range.
# Four digits compare as strings the same way they compare as numbers.
variable "build_vmid" {
  type = string

  validation {
    condition = (
      can(regex("^[0-9]{4}$", var.build_vmid))
      && can(var.build_vmid >= "9900" && var.build_vmid <= "9999")
    )
    error_message = "The build_vmid must be a four-digit ID in the 9900 to 9999 range."
  }
}

variable "guest_memory" {
  type = number
}

variable "guest_cores" {
  type = number
}

variable "guest_disk_gib" {
  type = number

  validation {
    condition     = var.guest_disk_gib > 0
    error_message = "The guest_disk_gib must be a positive number of GiB."
  }
}

variable "source_image" {
  type = string

  validation {
    condition     = can(regex("^[A-Za-z0-9][A-Za-z0-9._+-]*_amd64\\.tar\\.zst$", var.source_image))
    error_message = "The source_image must be a safe amd64 archive basename."
  }
}

# The parent digest the release gate compares with the file on the node.
# Empty until the gate resolves it for a parent this fleet builds itself,
# like the docker recipe's own base.
variable "source_checksum" {
  type = string

  validation {
    condition = (
      var.source_checksum == ""
      || can(regex("^sha512:[0-9a-f]{128}$", var.source_checksum))
    )
    error_message = "The source_checksum must be an explicit SHA512 digest, or empty for a parent the registry resolves."
  }
}
