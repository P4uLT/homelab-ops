mock_provider "proxmox" {}

variables {
  node    = "fixture"
  storage = "local-lvm"
  bridge  = "vmbr0"
  id      = 1001
  name    = "fixture-linux"
  disk    = 8
  image = {
    template_id   = 950
    bios          = "seabios"
    min_disk_size = 8
    cloud_init    = true
  }
  initialization = {
    username = "admin"
    ssh_keys = ["ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAAA"]
  }
}

run "template_uses_the_same_vm_resource" {
  command = plan
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.vm_id == 1001 &&
      proxmox_virtual_environment_vm.this.clone[0].vm_id == 950 &&
      proxmox_virtual_environment_vm.this.clone[0].full &&
      proxmox_virtual_environment_vm.this.clone[0].datastore_id == var.storage &&
      proxmox_virtual_environment_vm.this.disk[0].file_id == null &&
      proxmox_virtual_environment_vm.this.bios == "seabios" &&
      length(proxmox_virtual_environment_vm.this.efi_disk) == 0 &&
      proxmox_virtual_environment_vm.this.boot_order == tolist(["scsi0"]) &&
      proxmox_virtual_environment_vm.this.disk[0].size == 8 &&
      proxmox_virtual_environment_vm.this.protection
    )
    error_message = "A template is an image source for the same protected VM resource."
  }
  assert {
    condition = (
      proxmox_virtual_environment_vm.this.initialization[0].user_account[0].username == "admin" &&
      nonsensitive(proxmox_virtual_environment_vm.this.initialization[0].user_account[0].keys) == tolist(var.initialization.ssh_keys) &&
      try(length(nonsensitive(proxmox_virtual_environment_vm.this.initialization[0].user_account[0].password)), 0) == 0 &&
      proxmox_virtual_environment_vm.this.initialization[0].ip_config[0].ipv4[0].address == "dhcp"
    )
    error_message = "Cloud-init uses an explicit nonroot key-only account and network settings."
  }
}

run "a_file_image_can_also_use_cloud_init_and_seabios" {
  command = plan
  variables {
    image = {
      file_id       = "local:iso/linux-13.6.qcow2.img"
      bios          = "seabios"
      min_disk_size = 8
      cloud_init    = true
    }
  }
  assert {
    condition = (
      length(proxmox_virtual_environment_vm.this.clone) == 0 &&
      proxmox_virtual_environment_vm.this.disk[0].file_id == "local:iso/linux-13.6.qcow2.img" &&
      length(proxmox_virtual_environment_vm.this.initialization) == 1 &&
      length(proxmox_virtual_environment_vm.this.efi_disk) == 0
    )
    error_message = "Initialization and firmware are image capabilities, not clone-specific behavior."
  }
}

run "a_template_can_use_uefi_without_cloud_init" {
  command = plan
  variables {
    image          = { template_id = 950 }
    disk           = 64
    initialization = null
  }
  assert {
    condition = (
      length(proxmox_virtual_environment_vm.this.clone) == 1 &&
      length(proxmox_virtual_environment_vm.this.initialization) == 0 &&
      proxmox_virtual_environment_vm.this.bios == "ovmf" &&
      proxmox_virtual_environment_vm.this.efi_disk[0].type == "4m" &&
      !proxmox_virtual_environment_vm.this.efi_disk[0].pre_enrolled_keys
    )
    error_message = "A template doesn't imply SeaBIOS or cloud-init."
  }
}

run "static_network_settings_are_preserved" {
  command = plan
  variables {
    initialization = {
      username = "admin"
      ssh_keys = ["ssh-ed25519 AAAA"]
      ipv4 = {
        address = "${join(".", [192, 0, 2, 10])}/24"
        gateway = join(".", [192, 0, 2, 1])
      }
    }
    protection    = false
    cpu_type      = "x86-64-v2-AES"
    disk_iothread = true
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
  variables { image = { template_id = 950, bios = "invalid" } }
  expect_failures = [var.image]
}

run "cloud_init_account_is_required_when_enabled" {
  command = plan
  variables { initialization = null }
  expect_failures = [var.initialization]
}

run "cloud_init_is_rejected_when_not_supported" {
  command = plan
  variables { image = { template_id = 950, min_disk_size = 8 } }
  expect_failures = [var.initialization]
}

run "root_account_is_rejected" {
  command = plan
  variables { initialization = { username = "root", ssh_keys = ["ssh-ed25519 AAAA"] } }
  expect_failures = [var.initialization]
}

run "empty_keys_are_rejected" {
  command = plan
  variables { initialization = { username = "admin", ssh_keys = [] } }
  expect_failures = [var.initialization]
}

run "malformed_key_is_rejected" {
  command = plan
  variables { initialization = { username = "admin", ssh_keys = ["not-a-key"] } }
  expect_failures = [var.initialization]
}

run "multiline_key_is_rejected" {
  command = plan
  variables { initialization = { username = "admin", ssh_keys = ["ssh-ed25519 AAAA\nssh-ed25519 AAAA"] } }
  expect_failures = [var.initialization]
}

run "dhcp_gateway_is_rejected" {
  command = plan
  variables {
    initialization = {
      username = "admin"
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
      username = "admin"
      ssh_keys = ["ssh-ed25519 AAAA"]
      ipv4     = { address = "not-a-network" }
    }
  }
  expect_failures = [var.initialization]
}

run "disk_cannot_shrink_the_declared_image" {
  command = plan
  variables { disk = 7 }
  expect_failures = [var.disk]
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
      template_id   = 951
      bios          = "seabios"
      min_disk_size = 8
      cloud_init    = true
    }
  }
  assert {
    condition     = proxmox_virtual_environment_vm.this.clone[0].vm_id == 951
    error_message = "An explicitly disposable VM must allow a new template selection."
  }
}
