variable "lxc_workloads" {
  description = "One LXC workload per entry, keyed by hostname. Each entry sets either template, a full volume ID, or image, a pin label that image_pins resolves to the archive on this node. The type mirrors modules/lxc, node, storage, and bridge excepted: they're node facts. The defaults are the module's own, so an entry names only what it changes. Source: jarvis.local.auto.tfvars, git-ignored."
  type = map(object({
    id              = number
    template        = optional(string)
    image           = optional(string)
    description     = optional(string, "Managed by Terraform (homelab-ops)")
    tags            = optional(list(string), ["terraform"])
    protection      = optional(bool, false)
    prevent_destroy = optional(bool, true)
    os_type         = optional(string, "debian")
    disk            = optional(number, 8)
    mountpoints = optional(list(object({
      volume    = string
      path      = string
      size      = optional(string)
      backup    = optional(bool, false)
      read_only = optional(bool, false)
    })))
    cpu            = optional(number, 1)
    ram            = optional(number, 1024)
    swap           = optional(number, 512)
    interface_name = optional(string, "eth0")
    vlan_id        = optional(number)
    mac_address    = optional(string)
    ipv4 = optional(object({
      address = optional(string, "dhcp")
      gateway = optional(string)
    }))
    started       = optional(bool, true)
    start_on_boot = optional(bool, true)
    console_type  = optional(string, "shell")
    startup = optional(object({
      order      = number
      up_delay   = optional(number)
      down_delay = optional(number)
    }))
    unprivileged = optional(bool, true)
    # Nesting is the one feature flag an API token may set; keyctl is
    # root@pam-only in PVE. The golden images carry Docker, so nesting is the
    # one default this type changes.
    nesting       = optional(bool, true)
    keyctl        = optional(bool, false)
    wait_for_ipv4 = optional(bool, true)
  }))

  validation {
    condition = alltrue([
      for workload in values(var.lxc_workloads) :
      (workload.template != null) != (workload.image != null)
    ])
    error_message = "An LXC workload sets either template, a full volume ID, or image, a pin label, never both."
  }

  # Self-contained direction: this validation reads image_pins, whose
  # validation never reads lxc_workloads.
  validation {
    condition = alltrue([
      for workload in values(var.lxc_workloads) :
      workload.image == null || contains(keys(var.image_pins), workload.image)
    ])
    error_message = "An LXC workload's image must name a label in image_pins."
  }

  validation {
    condition = alltrue([
      for workload in values(var.lxc_workloads) :
      workload.id >= 100 && workload.id <= 8999
    ])
    error_message = "LXC workload IDs must sit in 100 to 8999: published templates take 9000 to 9099, build guests and test clones 9900 to 9999."
  }
}
