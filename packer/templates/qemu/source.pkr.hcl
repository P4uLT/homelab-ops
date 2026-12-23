source "qemu" "image" {
  # The builder copies the vendor cloud disk, then grows the copy.
  disk_image   = true
  iso_url      = var.source_image
  iso_checksum = var.source_checksum

  # Each build writes into its own build_id directory. The builder creates
  # the directory tree and refuses to reuse a directory that already holds a
  # build, so the build_id keeps runs disjoint.
  output_directory = local.output_directory
  vm_name          = local.disk_name
  format           = var.qemu_format
  disk_size        = var.guest_disk_gib * 1024
  disk_compression = true
  memory           = var.guest_memory
  cpus             = var.guest_cores
  accelerator      = var.qemu_accelerator
  qemu_binary      = var.qemu_binary
  headless         = true

  # User-mode networking gives the guest NAT access, and Packer forwards the
  # SSH port back to the host.
  disk_interface = "virtio"
  net_device     = "virtio-net"

  # The NoCloud seed is a second drive, so it never enters the image.
  cd_label = "cidata"
  cd_content = {
    "meta-data" = jsonencode({
      instance-id    = var.build_id
      local-hostname = "image-build"
    })
    "user-data" = "#cloud-config\n${jsonencode(local.seed_user_data)}"
  }

  # One root shell removes the build account and powers off, because the
  # account loses sudo on the way. If the removal fails, the guest stays up
  # and the build times out instead of publishing the disk.
  shutdown_command = "sudo sh -c '${local.remove_build_account} && systemctl poweroff'"
  shutdown_timeout = var.qemu_shutdown_timeout

  ssh_username = var.build_user
  ssh_password = local.build_password
  ssh_timeout  = var.qemu_ssh_timeout
}
