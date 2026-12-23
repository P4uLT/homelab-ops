locals {
  repository_root = abspath("${path.root}/../../..")

  # Node values this template uses. Packer validates a variable only
  # against itself, so the check lives here: regex on a null value fails
  # by name, and a template that doesn't use a value never checks it.
  required_node_values = [
    regex(".*", var.pve_ssh_host),
    regex(".*", var.pve_ssh_user),
    regex(".*", var.guest_storage),
    regex(".*", var.guest_bridge),
    regex(".*", var.archive_storage),
    regex(".*", var.archive_dir),
  ]
  parent_volume = "${var.archive_storage}:vztmpl/${var.source_image}"

  # PVE names container templates name_version_arch, so the version sits
  # between underscores. The build ID stays out of the name: a second
  # build of one version must not write a second archive. The release
  # gate refuses an existing archive on the node instead.
  artifact_name = "homelab-${var.image_id}-lxc_${var.version}_${var.arch}.tar.zst"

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
    artifact        = local.artifact_name
    source_revision = var.source_revision
    plugin_source   = "github.com/leoarry/proxmox-lxc"
    plugin_version  = "0.1.5"
  }
}
