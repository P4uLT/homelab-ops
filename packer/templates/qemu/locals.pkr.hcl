# The password lives for one build. The guest only receives its hash.
local "build_password" {
  expression = uuidv4()
  sensitive  = true
}

locals {
  repository_root = abspath("${path.root}/../../..")

  # The version makes the disk name unique, so a node can keep several.
  # The builder infix keeps the disk name apart from the PVE template names.
  disk_name        = "homelab-${var.image_id}-qemu-${var.version}.${var.qemu_format}"
  output_directory = "${var.qemu_output_directory}/${var.build_id}"

  sudoers_file = "/etc/sudoers.d/90-image-build"

  # userdel keeps the previous account files, password hash included.
  account_backups = "/etc/passwd- /etc/shadow- /etc/group- /etc/gshadow- /etc/subuid- /etc/subgid-"
  account_traces  = "/etc /var/log /var/cache/debconf"
  remove_build_account = join(" && ", [
    "rm -f ${local.sudoers_file}",
    "userdel --force --remove ${var.build_user}",
    "rm -f ${local.account_backups}",
    "{ rc=0; grep -rqswF ${var.build_user} ${local.account_traces} || rc=$?; [ \"$rc\" -eq 1 ]; }",
  ])

  seed_user_data = {
    ssh_pwauth = true
    users = [{
      name        = var.build_user
      shell       = "/bin/bash"
      lock_passwd = false
      passwd      = bcrypt(local.build_password, 10)
    }]
    write_files = [{
      path        = local.sudoers_file
      permissions = "0440"
      content     = "${var.build_user} ALL=(ALL) NOPASSWD: ALL\n"
    }]
  }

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
    artifact        = local.disk_name
    source_revision = var.source_revision
    plugin_source   = "github.com/hashicorp/qemu"
    plugin_version  = "1.1.8"
  }
}
