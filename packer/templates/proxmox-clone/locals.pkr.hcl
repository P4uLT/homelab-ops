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
  ]

  # The image id is shared across builders, so the template name carries
  # the builder infix and the version: one version, one name.
  template_name = "homelab-${var.image_id}-${var.builder}-${var.version}"

  manifest_custom_data = {
    image_id = var.image_id
    builder  = var.builder
    os_id    = var.os_id
    os_major = var.os_major
    arch     = var.arch
    version  = var.version
    build_id = var.build_id
    # The clone source is a template ID, not an image file. The parent
    # lands in /etc/image-build-info instead.
    source_image    = ""
    source_checksum = ""
    artifact        = local.template_name
    source_revision = var.source_revision
    plugin_source   = "github.com/hashicorp/proxmox"
    plugin_version  = "1.2.4"
  }
}
