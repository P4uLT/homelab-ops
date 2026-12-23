variable "image_path" {
  type        = string
  description = "Absolute path of the finished qcow2 disk to check."

  validation {
    condition     = startswith(var.image_path, "/")
    error_message = "The image_path must be an absolute path."
  }
}

variable "work_directory" {
  type        = string
  description = "Absolute directory the check owns. Each clone gets its own build directory under it."

  validation {
    condition     = startswith(var.work_directory, "/")
    error_message = "The work_directory must be an absolute path."
  }
}

variable "check_user" {
  type        = string
  description = "Throwaway account the clones log in with. The seed carries its key only."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.check_user)) && !contains(["root", "admin"], var.check_user)
    error_message = "The check_user must be a throwaway name. The root and admin accounts stay untouched."
  }
}

variable "build_account" {
  type        = string
  description = "Name of the account the bake used. The clones must not carry it."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]*$", var.build_account)) && !contains(["root", "admin"], var.build_account)
    error_message = "The build_account must be a safe throwaway name."
  }
}

variable "guest_playbook" {
  type        = string
  description = "Ansible playbook the provisioner runs on each clone. The caller names it. There is no default."
}

variable "ovmf_code_path" {
  type        = string
  description = "OVMF code file for the UEFI clone. The path differs by distribution."
  default     = "/usr/share/OVMF/OVMF_CODE_4M.fd"

  validation {
    condition     = fileexists(var.ovmf_code_path)
    error_message = "The OVMF code file is missing. OVMF paths differ by distribution. Set PKR_VAR_ovmf_code_path."
  }
}

variable "ovmf_vars_path" {
  type        = string
  description = "OVMF variables template for the UEFI clone. The path differs by distribution."
  default     = "/usr/share/OVMF/OVMF_VARS_4M.fd"

  validation {
    condition     = fileexists(var.ovmf_vars_path)
    error_message = "The OVMF variables file is missing. OVMF paths differ by distribution. Set PKR_VAR_ovmf_vars_path."
  }
}
