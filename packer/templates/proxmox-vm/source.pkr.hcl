source "proxmox-clone" "image" {
  proxmox_url              = "https://${var.pve_host}:${var.pve_api_port}/api2/json"
  username                 = var.pve_api_token_id
  token                    = var.pve_api_token_secret
  node                     = var.pve_node
  insecure_skip_tls_verify = var.pve_skip_tls_verify
  task_timeout             = var.pve_task_timeout

  clone_vm_id = var.clone_vm_id
  full_clone  = var.vm_full_clone

  vm_id                = var.build_vmid
  vm_name              = local.template_name
  template_name        = local.template_name
  template_description = "Image ${var.image_id}, build ${var.build_id}, source ${var.source_revision}"

  memory          = var.vm_memory
  cores           = var.vm_cores
  cpu_type        = var.vm_cpu_type
  os              = var.vm_os
  bios            = var.vm_bios
  scsi_controller = var.vm_scsi_controller
  qemu_agent      = var.vm_qemu_agent

  # No disks block: the build inherits the base template's boot disk as-is.
  # A configured disks block appends a disk instead of replacing the
  # inherited one, and the recipe must not resize it. The PVE source owns
  # the boot disk layout, and OpenTofu owns workload sizing.

  network_adapters {
    model  = var.vm_nic_model
    bridge = var.vm_bridge
  }

  # The clone's first boot needs the source template's Cloud-Init drive.
  # Packer writes its ephemeral bake user and key into the clone. At
  # finalization, Packer removes that drive and config. When enabled, it
  # adds a fresh drive to the golden template so workload clones can be
  # initialized.
  # The bake needs no streamed secret.
  cloud_init              = var.vm_cloud_init
  cloud_init_storage_pool = var.artifact_storage

  ssh_username = var.cloud_init_user
  ssh_timeout  = var.vm_ssh_timeout
}
