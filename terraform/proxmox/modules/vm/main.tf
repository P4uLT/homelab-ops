resource "proxmox_virtual_environment_vm" "this" {
  node_name   = var.node
  vm_id       = var.id
  name        = var.name
  description = var.description
  tags        = var.tags

  bios          = var.image.bios
  boot_order    = ["scsi0"]
  scsi_hardware = "virtio-scsi-single"
  protection    = var.protection
  started       = var.started
  on_boot       = var.start_on_boot

  dynamic "clone" {
    for_each = var.image.template_id == null ? [] : [var.image.template_id]
    content {
      node_name    = var.node
      vm_id        = clone.value
      datastore_id = var.storage
      full         = true
    }
  }

  agent {
    enabled = true
    dynamic "wait_for_ip" {
      for_each = var.image.cloud_init ? [true] : []
      content {
        ipv4 = true
      }
    }
  }

  cpu {
    cores = var.cpu
    type  = var.cpu_type
  }

  memory {
    dedicated = var.ram
  }

  disk {
    datastore_id = var.storage
    file_id      = var.image.file_id
    interface    = "scsi0"
    size         = var.disk
    iothread     = var.disk_iothread
  }

  dynamic "disk" {
    for_each = var.additional_disks
    content {
      datastore_id = coalesce(disk.value.datastore_id, var.storage)
      file_id      = disk.value.file_id
      import_from  = disk.value.import_from
      interface    = disk.value.interface
      size         = disk.value.size
      backup       = disk.value.backup
      discard      = disk.value.discard
      iothread     = disk.value.iothread
      queues       = disk.value.queues
    }
  }

  dynamic "efi_disk" {
    for_each = var.image.bios == "ovmf" ? [true] : []
    content {
      datastore_id      = var.storage
      type              = "4m"
      pre_enrolled_keys = false
    }
  }

  dynamic "initialization" {
    for_each = var.initialization == null ? [] : [var.initialization]
    content {
      datastore_id = var.storage
      interface    = "ide0"

      ip_config {
        ipv4 {
          address = initialization.value.ipv4.address
          gateway = initialization.value.ipv4.gateway
        }
      }

      user_account {
        username = initialization.value.username
        keys     = sensitive(initialization.value.ssh_keys)
      }
    }
  }

  network_device {
    bridge      = var.bridge
    model       = "virtio"
    vlan_id     = var.vlan_id
    mac_address = var.mac_address
  }

  operating_system {
    type = "l26"
  }

  dynamic "startup" {
    for_each = var.startup != null ? [var.startup] : []
    content {
      order      = startup.value.order
      up_delay   = startup.value.up_delay
      down_delay = startup.value.down_delay
    }
  }

  lifecycle {
    # Replacing the source image must not discard appliance data.
    prevent_destroy = var.prevent_destroy
  }
}
