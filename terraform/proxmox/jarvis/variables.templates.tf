# The source templates this node serves. Each entry is a template ID in the
# 9000 to 9099 range and a pin label: the registry resolves the label to the
# artifact the template imports, a qemu import file on this node.

variable "vm_templates" {
  description = "Source templates keyed by name. Each entry names a template ID in 9000 to 9099 and a pin label whose registry artifact is the template's import disk."
  type = map(object({
    id    = number
    image = string
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for entry in values(var.vm_templates) :
      entry.id == floor(entry.id) && entry.id >= 9000 && entry.id <= 9099 &&
      length(trimspace(entry.image)) > 0
    ])
    error_message = "VM template IDs must be integers from 9000 to 9099, and each entry needs a nonempty pin label."
  }
}

# The cloud-init drive of a source template carries an account placeholder.
# A workload clone never uses it: the builder that clones a template writes
# its own account into the clone before the first boot.
variable "vm_template_initialization" {
  description = "Cloud-init account for the source templates' drives. Source: jarvis.local.auto.tfvars, git-ignored."
  type = object({
    username = string
    ssh_keys = list(string)
  })
  default = null
}
