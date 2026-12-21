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

  # The disks block replaces the cloned template disk. The golden template
  # disk lands on the artifact storage, at the recipe size.
  disks {
    type         = var.vm_disk_type
    disk_size    = var.vm_disk_size
    storage_pool = var.artifact_storage
  }

  network_adapters {
    model  = var.vm_nic_model
    bridge = var.vm_bridge
  }

  # The golden template keeps a Cloud-Init drive so workload clones can be
  # initialized. Packer generates the build guest key and feeds it through
  # Cloud-Init, so the bake needs no streamed secret.
  cloud_init              = var.vm_cloud_init
  cloud_init_storage_pool = var.artifact_storage

  ssh_username = var.cloud_init_user
  ssh_timeout  = var.vm_ssh_timeout
}
