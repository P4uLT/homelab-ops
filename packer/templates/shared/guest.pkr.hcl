# Build-guest hardware shared by the clone and iso builders. Each template
# links this file. The bridge lives in node.pkr.hcl: it names a network
# device on the node, not a guest shape. The disk size isn't here: each
# recipe sets guest_disk_gib, and each template converts it to the unit
# its plugin takes.

variable "guest_memory" {
  type    = number
  default = null

  validation {
    condition     = var.guest_memory != null
    error_message = "The guest_memory must be set by the recipe."
  }
}

variable "guest_cores" {
  type    = number
  default = null

  validation {
    condition     = var.guest_cores != null
    error_message = "The guest_cores must be set by the recipe."
  }
}

variable "guest_cpu_type" {
  type    = string
  default = "x86-64-v2-AES"
}

variable "guest_nic_model" {
  type    = string
  default = "virtio"
}

variable "guest_os" {
  type    = string
  default = "l26"
}

variable "guest_bios" {
  type    = string
  default = "seabios"
}

variable "guest_scsi_controller" {
  type    = string
  default = "virtio-scsi-single"
}

variable "guest_qemu_agent" {
  type    = bool
  default = true
}

variable "guest_cloud_init" {
  type    = bool
  default = true
}

variable "guest_ssh_timeout" {
  type    = string
  default = "30m"
}
