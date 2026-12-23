build {
  sources = ["source.proxmox-clone.image"]

  # The bake reaches the build guest through the Packer communicator proxy.
  # The builder inventory carries the connection facts as extra variables,
  # the way the LXC bake does. The relay address and the custom inventory
  # compose only on a live build, so the first VM build confirms the handoff.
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
        proxmox_vmid            = var.build_vmid
        image_finalize_name     = var.image_id
        image_finalize_version  = var.version
        image_finalize_build_id = var.build_id
        # format keeps the VM ID text. HCL unwraps a bare
        # interpolation to a number.
        image_finalize_parent = format("%d", var.source_template_id)
      }),
    ]
  }

  post-processor "manifest" {
    output      = var.manifest_path
    strip_path  = true
    custom_data = local.manifest_custom_data
  }
}
