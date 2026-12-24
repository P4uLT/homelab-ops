# Node facts live in shared/node.pkr.hcl, guest hardware in
# shared/guest.pkr.hcl, and image identity in shared/image.pkr.hcl, all
# linked into this directory.

variable "source_template_id" {
  type        = number
  description = "VM ID of the OS-only base template that every build clones."

  validation {
    condition     = var.source_template_id >= 100 && var.source_template_id <= 999999999
    error_message = "The source_template_id must be a Proxmox VM ID within the 100-999999999 range."
  }
}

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

variable "vm_full_clone" {
  type        = bool
  default     = true
  description = "Clone the base template fully instead of as a linked clone."
}

variable "builder" {
  type = string

  validation {
    condition     = var.builder == "clone"
    error_message = "The builder must be clone for this backend."
  }
}

variable "build_user" {
  type        = string
  description = "Cloud-Init user of the base template. Never root."

  validation {
    condition     = var.build_user != "root"
    error_message = "The build_user must not be root. Use the admin account."
  }
}

variable "ansible_limit" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.ansible_limit))
    error_message = "The ansible_limit must be a safe Ansible inventory name."
  }
}
