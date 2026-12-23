mock_provider "proxmox" {}

variables {
  node    = "fixture"
  storage = "local-lvm"
  bridge  = "vmbr0"
  id      = 1001
  name    = "fixture-linux"
  image = {
    file_id    = "local:iso/linux-13.6.qcow2.img"
    cloud_init = true
  }
  initialization = {
    username = "mockadmin"
    ssh_keys = ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"]
  }
}

run "template_uses_the_same_vm_resource" {
  command = plan
  variables {
    bios = "seabios"
    image = {
      template_id = 950
      cloud_init  = true
    }
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.vm_id == 1001 &&
      proxmox_virtual_environment_vm.this.clone[0].vm_id == 950 &&
      proxmox_virtual_environment_vm.this.clone[0].full &&
      proxmox_virtual_environment_vm.this.clone[0].datastore_id == var.storage &&
      proxmox_virtual_environment_vm.this.disk[0].file_id == null &&
      proxmox_virtual_environment_vm.this.disk[0].import_from == null &&
      proxmox_virtual_environment_vm.this.bios == "seabios" &&
      length(proxmox_virtual_environment_vm.this.efi_disk) == 0 &&
      proxmox_virtual_environment_vm.this.boot_order == tolist(["scsi0"]) &&
      proxmox_virtual_environment_vm.this.protection
    )
    error_message = "A template is an image source for the same protected VM resource."
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.initialization[0].user_account[0].username == "mockadmin" &&
      nonsensitive(proxmox_virtual_environment_vm.this.initialization[0].user_account[0].keys) == tolist(var.initialization.ssh_keys) &&
      try(length(nonsensitive(proxmox_virtual_environment_vm.this.initialization[0].user_account[0].password)), 0) == 0 &&
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].address == "dhcp" &&
      proxmox_virtual_environment_vm.this.agent[0].wait_for_ip[0].ipv4
    )
    error_message = "Cloud-init uses an explicit nonroot key-only account and network settings."
  }
}

run "a_file_image_can_also_use_cloud_init_and_seabios" {
  command = plan
  variables { bios = "seabios" }
  assert {
    condition = (
      length(proxmox_virtual_environment_vm.this.clone) == 0 &&
      proxmox_virtual_environment_vm.this.disk[0].file_id == var.image.file_id &&
      length(proxmox_virtual_environment_vm.this.initialization) == 1 &&
      length(proxmox_virtual_environment_vm.this.efi_disk) == 0 &&
      proxmox_virtual_environment_vm.this.agent[0].wait_for_ip[0].ipv4
    )
    error_message = "Initialization and firmware are image capabilities, not clone-specific behavior."
  }
}

run "a_template_can_use_uefi_without_cloud_init" {
  command = plan
  variables {
    image          = { template_id = 950 }
    initialization = null
  }
  assert {
    condition = (
      length(proxmox_virtual_environment_vm.this.clone) == 1 &&
      length(proxmox_virtual_environment_vm.this.initialization) == 0 &&
      proxmox_virtual_environment_vm.this.bios == "ovmf" &&
      proxmox_virtual_environment_vm.this.efi_disk[0].type == "4m" &&
      !proxmox_virtual_environment_vm.this.efi_disk[0].pre_enrolled_keys &&
      length(proxmox_virtual_environment_vm.this.agent[0].wait_for_ip) == 0
    )
    error_message = "A template doesn't imply SeaBIOS or cloud-init."
  }
}

run "static_network_settings_are_preserved" {
  command = plan
  variables {
    initialization = {
      username = "mockadmin"
      ssh_keys = ["ssh-ed25519 AAAA"]
      ipv4 = {
        address = "${join(".", [192, 0, 2, 10])}/24"
        gateway = join(".", [192, 0, 2, 1])
      }
    }
    protection = false
    cpu        = { type = "x86-64-v2-AES" }
    disk       = { iothread = true }
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].address == var.initialization.ipv4.address &&
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].gateway == var.initialization.ipv4.gateway &&
      !proxmox_virtual_environment_vm.this.protection &&
      proxmox_virtual_environment_vm.this.cpu[0].type == "x86-64-v2-AES" &&
      proxmox_virtual_environment_vm.this.disk[0].iothread
    )
    error_message = "Preserve explicit network configuration and workload protection policy."
  }
}

run "missing_source_is_rejected" {
  command = plan
  variables { image = {} }
  expect_failures = [var.image]
}

run "two_sources_are_rejected" {
  command = plan
  variables { image = { template_id = 950, file_id = "local:iso/linux-13.6.qcow2.img" } }
  expect_failures = [var.image]
}

run "invalid_template_id_is_rejected" {
  command = plan
  variables { image = { template_id = 99 } }
  expect_failures = [var.image]
}

run "template_id_cannot_be_the_workload_id" {
  command = plan
  variables { image = { template_id = 1001 } }
  expect_failures = [var.image]
}

run "unsupported_firmware_is_rejected" {
  command = plan
  variables { bios = "invalid" }
  expect_failures = [var.bios]
}

run "cloud_init_account_is_required_when_enabled" {
  command = plan
  variables { initialization = null }
  expect_failures = [var.initialization]
}

run "cloud_init_is_rejected_when_not_supported" {
  command = plan
  variables { image = { template_id = 950 } }
  expect_failures = [var.initialization]
}

run "root_account_is_rejected" {
  command = plan
  variables { initialization = { username = "root", ssh_keys = ["ssh-ed25519 AAAA"] } }
  expect_failures = [var.initialization]
}

run "empty_keys_are_rejected" {
  command = plan
  variables { initialization = { username = "mockadmin", ssh_keys = [] } }
  expect_failures = [var.initialization]
}

run "malformed_key_is_rejected" {
  command = plan
  variables { initialization = { username = "mockadmin", ssh_keys = ["not-a-key"] } }
  expect_failures = [var.initialization]
}

run "multiline_key_is_rejected" {
  command = plan
  variables { initialization = { username = "mockadmin", ssh_keys = ["ssh-ed25519 AAAA\nssh-ed25519 AAAA"] } }
  expect_failures = [var.initialization]
}

run "dhcp_gateway_is_rejected" {
  command = plan
  variables {
    initialization = {
      username = "mockadmin"
      ssh_keys = ["ssh-ed25519 AAAA"]
      ipv4     = { address = "dhcp", gateway = "invalid" }
    }
  }
  expect_failures = [var.initialization]
}

run "invalid_static_network_is_rejected" {
  command = plan
  variables {
    initialization = {
      username = "mockadmin"
      ssh_keys = ["ssh-ed25519 AAAA"]
      ipv4     = { address = "not-a-network" }
    }
  }
  expect_failures = [var.initialization]
}

run "a_source_template_is_stopped_with_agent_and_cloud_init" {
  command = plan
  variables {
    template = true
    id       = 9000
    name     = "debian-13-source"
    image = {
      file_id    = "local:import/fixture-qemu-2026.12.23.0.qcow2"
      cloud_init = true
    }
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.template &&
      !proxmox_virtual_environment_vm.this.started &&
      proxmox_virtual_environment_vm.this.agent[0].enabled &&
      length(proxmox_virtual_environment_vm.this.initialization) == 1 &&
      proxmox_virtual_environment_vm.this.initialization[0].interface == "scsi30" &&
      length(proxmox_virtual_environment_vm.this.clone) == 0 &&
      proxmox_virtual_environment_vm.this.disk[0].import_from == var.image.file_id &&
      proxmox_virtual_environment_vm.this.disk[0].interface == "scsi0"
    )
    error_message = "A source template is stopped, carries the guest agent, keeps its cloud-init drive on scsi30, and imports its disk on scsi0."
  }
}

run "a_source_template_disk_takes_the_workload_minimum" {
  command = plan
  variables {
    template = true
    id       = 9000
    image = {
      file_id    = "local:import/fixture-qemu-2026.12.23.0.qcow2"
      cloud_init = true
    }
    disk = { size = 32 }
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.disk[0].size == 32 &&
      proxmox_virtual_environment_vm.this.disk[0].interface == "scsi0" &&
      proxmox_virtual_environment_vm.this.disk[0].import_from == var.image.file_id
    )
    error_message = "The source template keeps the imported disk on scsi0 at the workload minimum size."
  }
}

run "create_a_disposable_workload" {
  command = apply
  variables {
    prevent_destroy = false
    protection      = false
  }
}

run "a_disposable_workload_can_select_another_image" {
  command = plan
  variables {
    prevent_destroy = false
    protection      = false
    image = {
      template_id = 951
      cloud_init  = true
    }
  }
  assert {
    condition     = proxmox_virtual_environment_vm.this.clone[0].vm_id == 951
    error_message = "An explicitly disposable VM must allow a new template selection."
  }
}
