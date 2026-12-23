# Node facts every builder reads from one pair of node files: the public
# hosts/<node>.pkrvars.hcl and the private hosts/<node>.local.pkrvars.hcl.
# A value a template doesn't use stays null here: Packer validates a
# variable only against itself, so it can't tell which templates need a
# value. Each template checks the values it uses in its own locals, by
# name. Optional values keep the single-node defaults every template
# used before.

variable "pve_ssh_host" {
  type    = string
  default = null
}

variable "pve_ssh_user" {
  type    = string
  default = null
}

variable "pve_ssh_password" {
  type      = string
  default   = ""
  sensitive = true
}

variable "pve_ssh_key_path" {
  type    = string
  default = ""
}

variable "pve_ssh_key_passphrase" {
  type      = string
  default   = ""
  sensitive = true
}

variable "pve_ssh_agent_auth" {
  type    = bool
  default = false
}

variable "pve_host" {
  type    = string
  default = null
}

variable "pve_api_port" {
  type    = number
  default = 8006
}

variable "pve_api_token_id" {
  type    = string
  default = null

  validation {
    condition     = var.pve_api_token_id == null || can(regex("^[^@\\s]+@[^!\\s]+![^@\\s]+$", var.pve_api_token_id))
    error_message = "The pve_api_token_id must be a realm-qualified token ID, like user@pve!tokenid."
  }
}

variable "pve_api_token_secret" {
  type      = string
  default   = null
  sensitive = true
}

variable "pve_node" {
  type    = string
  default = null
}

variable "pve_skip_tls_verify" {
  type    = bool
  default = true
}

variable "pve_task_timeout" {
  type    = string
  default = "10m"
}

variable "guest_storage" {
  type    = string
  default = null
}

variable "guest_bridge" {
  type    = string
  default = null
}

variable "archive_storage" {
  type    = string
  default = null
}

variable "archive_dir" {
  type    = string
  default = null
}

variable "iso_storage" {
  type    = string
  default = null
}
