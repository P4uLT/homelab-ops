build {
  sources = ["source.qemu.image"]

  # The bake reaches the build guest through the Packer communicator proxy,
  # the way the PVE bakes do. The qemu guest has no PVE VM ID, so the build
  # passes proxmox_vmid 0 and the inventory relaxes the hostname gate.
  provisioner "ansible" {
    command             = "${local.repository_root}/ansible/.venv/bin/ansible-playbook"
    playbook_file       = "${local.repository_root}/ansible/playbooks/image.yml"
    inventory_directory = "${local.repository_root}/ansible/inventory/builders"
    host_alias          = var.ansible_limit
    user                = var.build_user
    use_proxy           = true
    ansible_env_vars = [
      "ANSIBLE_CONFIG=${local.repository_root}/ansible/ansible.cfg",
      "ANSIBLE_LOCAL_TEMP=${local.repository_root}/ansible/config/tmp",
      "ANSIBLE_LOG_PATH=${local.repository_root}/ansible/config/tmp/ansible.log",
    ]
    extra_arguments = [
      "-i", "${local.repository_root}/ansible/inventory/builders",
      "--limit", var.ansible_limit,
      "--extra-vars", jsonencode({
        ansible_user            = var.build_user
        proxmox_vmid            = 0
        image_finalize_name     = var.image_id
        image_finalize_version  = var.version
        image_finalize_build_id = var.build_id
        image_finalize_parent   = var.source_image
      }),
    ]
  }

  # The digest file travels with the disk, so a node can check its copy.
  post-processors {
    post-processor "checksum" {
      checksum_types = ["sha256"]
      output         = "${local.output_directory}/${local.disk_name}.sha256"
    }

    post-processor "manifest" {
      output      = var.manifest_path
      strip_path  = true
      custom_data = local.manifest_custom_data
    }
  }
}
