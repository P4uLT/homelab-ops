build {
  # The dynamic block turns the clone map into two sources. Each source gets
  # its own name, machine shape, disk, seed, and build directory. The shared
  # shape stays in the one source block.
  dynamic "source" {
    for_each = local.clones
    labels   = ["qemu.clone"]
    content {
      name             = source.key
      vm_name          = source.key
      output_directory = "${var.work_directory}/${source.key}"
      machine_type     = source.value.machine
      disk_interface   = source.value.disk_interface
      disk_size        = source.value.disk_size
      efi_boot         = source.value.firmware == "uefi"
      # Empty paths keep EFI off on the BIOS clone. The plugin enables EFI
      # when either firmware path is set.
      efi_firmware_code = source.value.firmware == "uefi" ? var.ovmf_code_path : ""
      efi_firmware_vars = source.value.firmware == "uefi" ? var.ovmf_vars_path : ""
      cd_content = {
        "meta-data" = jsonencode({
          instance-id    = source.value.instance_id
          local-hostname = source.value.hostname
        })
        "user-data" = "#cloud-config\n${jsonencode(local.check_user_data)}"
      }
    }
  }

  # The check reaches each clone through the Packer communicator proxy, the
  # way the bake does. The guest_playbook variable names the playbook that
  # reads the clone and writes its facts for the comparison play. One extra
  # variables expression serves both clones: it looks the clone up by name.
  provisioner "ansible" {
    command       = "${local.repository_root}/ansible/.venv/bin/ansible-playbook"
    playbook_file = "${local.repository_root}/ansible/playbooks/oper/${var.guest_playbook}"
    user          = var.check_user
    use_proxy     = true
    groups        = ["grp_image_checks"]
    ansible_env_vars = [
      "ANSIBLE_CONFIG=${local.repository_root}/ansible/ansible.cfg",
      "ANSIBLE_LOCAL_TEMP=${local.repository_root}/ansible/config/tmp",
      "ANSIBLE_LOG_PATH=${local.repository_root}/ansible/config/tmp/ansible.log",
    ]
    extra_arguments = [
      # The limit keeps the comparison play out of the provisioner run: the
      # clone is the only host, and localhost never joins the group.
      "--limit", "grp_image_checks",
      "-e", jsonencode({
        clone_name        = source.name
        check_user        = var.check_user
        build_account     = var.build_account
        work_directory    = var.work_directory
        expected_hostname = local.clones[source.name].hostname
        expected_disk_mb  = local.clones[source.name].disk_size
        expected_firmware = local.clones[source.name].firmware
      }),
    ]
  }
}
