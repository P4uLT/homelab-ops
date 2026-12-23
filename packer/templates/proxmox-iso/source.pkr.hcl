source "proxmox-iso" "image" {
  proxmox_url              = "https://${var.pve_host}:${var.pve_api_port}/api2/json"
  username                 = var.pve_api_token_id
  token                    = var.pve_api_token_secret
  node                     = var.pve_node
  insecure_skip_tls_verify = var.pve_skip_tls_verify
  task_timeout             = var.pve_task_timeout

  vm_id                = var.build_vmid
  vm_name              = local.template_name
  template_name        = local.template_name
  template_description = "Image ${var.image_id}, version ${var.version}, build ${var.build_id}, source ${var.source_revision}"

  memory          = var.guest_memory
  cores           = var.guest_cores
  cpu_type        = var.guest_cpu_type
  os              = var.guest_os
  bios            = var.guest_bios
  boot            = "order=scsi0;ide2"
  scsi_controller = var.guest_scsi_controller
  qemu_agent      = var.guest_qemu_agent

  # The installer creates the boot disk. The clone source's disk stays
  # behind: this build owns its own layout.
  disks {
    type         = "scsi"
    disk_size    = "${var.guest_disk_gib}G"
    storage_pool = var.guest_storage
    format       = "raw"
    io_thread    = true
  }

  network_adapters {
    model  = var.guest_nic_model
    bridge = var.guest_bridge
  }

  # The netinst ISO downloads into the pool once, then boots as ide2. The
  # unmount drops it from the template at finalization.
  boot_iso {
    type             = "ide"
    index            = "2"
    iso_url          = var.source_image
    iso_checksum     = var.source_checksum
    iso_storage_pool = var.iso_storage
    iso_download_pve = true
    unmount          = true
  }

  # The installer fetches the preseed over plain HTTP, so the template
  # carries only the password hash, never the password itself.
  http_content = {
    "/preseed.cfg" = templatefile("../../images/debian-13/iso/netinst.pkrtpl", {
      build_user          = var.build_user
      install_disk        = var.install_disk
      build_password_hash = bcrypt(local.build_password, 10)
    })
  }

  http_interface = var.http_interface

  boot_wait = "5s"
  boot_command = [
    "<esc><wait>",
    "install auto=true priority=critical ",
    "url=http://{{ .HTTPIP }}:{{ .HTTPPort }}/preseed.cfg ",
    "locale=en_US.UTF-8 keyboard-configuration/xkb-keymap=us ",
    "netcfg/choose_interface=auto netcfg/get_hostname=debian-build netcfg/get_domain=local ",
    "<enter>"
  ]

  # The finalize step adds a fresh Cloud-Init drive so workload clones can
  # be initialized, like the clone bake.
  cloud_init              = var.guest_cloud_init
  cloud_init_storage_pool = var.guest_storage

  # The build account has only a password: the preseed carries its hash,
  # and Packer logs in with the password it generated.
  ssh_username = var.build_user
  ssh_password = local.build_password
  ssh_timeout  = var.guest_ssh_timeout
}
