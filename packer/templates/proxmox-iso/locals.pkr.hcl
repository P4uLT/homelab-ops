# The password lives for one build. The guest only receives its hash.
local "build_password" {
  expression = uuidv4()
  sensitive  = true
}

locals {
  repository_root = abspath("${path.root}/../../..")

  # Node values this template uses. Packer validates a variable only
  # against itself, so the check lives here: regex on a null value fails
  # by name, and a template that doesn't use a value never checks it.
  required_node_values = [
    regex(".*", var.pve_host),
    regex(".*", var.pve_api_token_id),
    regex(".*", var.pve_api_token_secret),
    regex(".*", var.pve_node),
    regex(".*", var.guest_storage),
    regex(".*", var.guest_bridge),
    regex(".*", var.iso_storage),
  ]

  # The image id is shared across builders, so the template name carries
  # the builder infix and the version: one version, one name.
  template_name = "homelab-${var.image_id}-${var.builder}-${var.version}"

  sudoers_file = "/etc/sudoers.d/90-image-build"

  # userdel keeps the previous account files, password hash included.
  account_backups = "/etc/passwd- /etc/shadow- /etc/group- /etc/gshadow- /etc/subuid- /etc/subgid-"
  account_traces  = "/etc /var/log /var/cache/debconf"

  manifest_custom_data = {
    image_id        = var.image_id
    builder         = var.builder
    os_id           = var.os_id
    os_major        = var.os_major
    arch            = var.arch
    version         = var.version
    build_id        = var.build_id
    source_image    = var.source_image
    source_checksum = var.source_checksum
    artifact        = local.template_name
    source_revision = var.source_revision
    plugin_source   = "github.com/hashicorp/proxmox"
    plugin_version  = "1.2.4"
  }
}
