variable "pve_host" {
  type        = string
  description = "Bare address of the PVE node, from the node local var file."
}

variable "pve_api_port" {
  type        = number
  default     = 8006
  description = "Port of the Proxmox API endpoint on the node."
}

variable "pve_api_token_id" {
  type        = string
  description = "PVE API token ID, from the node local var file."

  validation {
    condition     = can(regex("^[^@\\s]+@[^!\\s]+![^@\\s]+$", var.pve_api_token_id))
    error_message = "The pve_api_token_id must be a realm-qualified token ID, like user@pve!tokenid."
  }
}

variable "pve_api_token_secret" {
  type        = string
  sensitive   = true
  description = "PVE API token secret, from the node local var file."
}

variable "pve_node" {
  type        = string
  description = "PVE node name the API targets."
}

variable "pve_skip_tls_verify" {
  type        = bool
  default     = true
  description = "Skip the node certificate check. PVE ships a self-signed certificate."
}

variable "pve_task_timeout" {
  type        = string
  default     = "10m"
  description = "Timeout for Proxmox API operations, such as the base-template clone."
}

variable "artifact_storage" {
  type        = string
  default     = "local-lvm"
  description = "Storage that holds the golden template disk."
}

variable "artifact_content" {
  type        = string
  default     = "images"
  description = "Content type the golden template storage must carry. PVE enforces it on the storage, not in Packer."
}

variable "clone_vm_id" {
  type        = number
  description = "VM ID of the OS-only base template that every build clones."

  validation {
    condition     = var.clone_vm_id >= 100 && var.clone_vm_id <= 999999999
    error_message = "The clone_vm_id must be a Proxmox VM ID within the 100-999999999 range."
  }
}

variable "build_vmid" {
  type        = number
  description = "VM ID of the ephemeral builder. The golden template keeps this ID."

  validation {
    condition     = var.build_vmid >= 100 && var.build_vmid <= 999999999
    error_message = "The build_vmid must be a Proxmox VM ID within the 100-999999999 range."
  }
}

variable "vm_full_clone" {
  type        = bool
  default     = true
  description = "Clone the base template fully instead of as a linked clone."
}

variable "vm_memory" {
  type        = number
  description = "Memory in megabytes for the build guest."
}

variable "vm_cores" {
  type        = number
  description = "CPU cores for the build guest."
}

variable "vm_cpu_type" {
  type        = string
  description = "CPU type the builder emulates."
}

variable "vm_disk_type" {
  type        = string
  default     = "scsi"
  description = "Disk bus type for the golden template disk."
}

variable "vm_disk_size" {
  type        = string
  description = "Disk size with a unit suffix, such as 8G."

  validation {
    condition     = can(regex("^[0-9]+[KkMmGgTt]$", var.vm_disk_size))
    error_message = "The vm_disk_size must be a number with a K, M, G, or T suffix."
  }
}

variable "vm_bridge" {
  type        = string
  description = "Node network bridge for the build guest."
}

variable "vm_nic_model" {
  type        = string
  default     = "virtio"
  description = "Network adapter model for the build guest."
}

variable "vm_os" {
  type        = string
  default     = "l26"
  description = "Guest operating system type for the PVE configuration."
}

variable "vm_bios" {
  type        = string
  default     = "seabios"
  description = "Firmware the builder boots."
}

variable "vm_scsi_controller" {
  type        = string
  default     = "virtio-scsi-single"
  description = "SCSI controller model for the build guest."
}

variable "vm_qemu_agent" {
  type        = bool
  default     = true
  description = "Enable the QEMU guest agent on the build guest."
}

variable "vm_cloud_init" {
  type        = bool
  default     = true
  description = "Attach a Cloud-Init drive to the golden template."
}

variable "vm_ssh_timeout" {
  type        = string
  default     = "30m"
  description = "Timeout for the first guest boot and SSH readiness."
}

variable "image_id" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9-]*$", var.image_id))
    error_message = "The image_id must be a lowercase name containing letters, numbers, and hyphens."
  }
}

variable "image_kind" {
  type = string

  validation {
    condition     = var.image_kind == "vm"
    error_message = "The image_kind must be vm for this backend."
  }
}

variable "os_id" {
  type = string
}

variable "os_major" {
  type = string
}

variable "cloud_init_user" {
  type        = string
  description = "Cloud-Init user of the base template. Never root."

  validation {
    condition     = var.cloud_init_user != "root"
    error_message = "The cloud_init_user must not be root. Use the fleet account."
  }
}

variable "cadence" {
  type        = string
  description = "How the distro ships its releases, such as point-release."
}

variable "image_extension" {
  type        = string
  description = "File extension of the vendor cloud image, such as qcow2."
}

variable "arch" {
  type = string

  validation {
    condition     = var.arch == "amd64"
    error_message = "The arch must be amd64 for the supported recipes."
  }
}

variable "version" {
  type = string

  validation {
    condition     = can(regex("^[0-9]{4}\\.[0-9]{2}\\.[0-9]{2}\\.[0-9]+$", var.version))
    error_message = "The version must be a CalVer string, like 2026.12.21.0."
  }
}

variable "ansible_limit" {
  type = string

  validation {
    condition     = can(regex("^[a-z0-9][a-z0-9_-]*$", var.ansible_limit))
    error_message = "The ansible_limit must be a safe Ansible inventory name."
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
