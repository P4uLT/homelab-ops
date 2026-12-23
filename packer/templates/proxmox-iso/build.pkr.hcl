build {
  sources = ["source.proxmox-iso.image"]

  # The bake reaches the build guest through the Packer communicator proxy,
  # the way the clone bake does. The installer created the bake account
  # with its password, so the handoff needs no cloud-init drive.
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
        image_finalize_parent   = var.source_image
      }),
    ]
  }

  # One root shell removes the install leftovers the published image must
  # not carry. It deletes itself: Packer can't clean a remote script once
  # the account that ran it no longer exists, so skip_clean leaves nothing behind.
  provisioner "shell" {
    inline = [
      "set -e",
      "rm -rf /var/log/installer",
      "rm -f ${local.sudoers_file}",
      "userdel --force --remove ${var.build_user}",
      "if id ${var.build_user} >/dev/null 2>&1; then",
      "    echo 'the build account survived removal' >&2",
      "    exit 1",
      "fi",
      "if [ -e /home/${var.build_user} ]; then",
      "    echo 'the build account home survived removal' >&2",
      "    exit 1",
      "fi",
      "rm -f ${local.account_backups}",
      "rc=0; grep -rqswF ${var.build_user} ${local.account_traces} || rc=$?",
      "if [ \"$rc\" -eq 0 ]; then",
      "    echo 'a file still names the build account' >&2",
      "    exit 1",
      "fi",
      "if [ \"$rc\" -ne 1 ]; then",
      "    echo 'the account scan stopped on a read error' >&2",
      "    exit 1",
      "fi",
      "rm -f \"$0\"",
    ]
    execute_command = "sudo -n {{ .Path }}"
    skip_clean      = true
  }

  post-processor "manifest" {
    output      = var.manifest_path
    strip_path  = true
    custom_data = local.manifest_custom_data
  }
}
