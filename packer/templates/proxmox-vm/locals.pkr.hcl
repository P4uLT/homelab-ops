locals {
  repository_root = abspath("${path.root}/../../..")

  # A VM is identified by its ID, so the name carries the identity too.
  # The build_id UUID loses its dashes to stay a safe PVE name.
  template_name = "homelab-${var.image_id}-vm-${substr(var.build_id, 0, 16)}-${substr(var.build_id, 17, 8)}"

  manifest_custom_data = {
    image_id        = var.image_id
    image_kind      = var.image_kind
    os_id           = var.os_id
    os_major        = var.os_major
    arch            = var.arch
    build_id        = var.build_id
    version         = var.version
    template_id     = var.build_vmid
    source_revision = var.source_revision
    plugin_source   = "github.com/hashicorp/proxmox"
    plugin_version  = "1.2.4"
  }
}
