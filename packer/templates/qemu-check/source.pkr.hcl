# The two clones differ in machine shape, disk size, seed hostname, and
# instance ID. One source block holds the shape both clones share, and the
# dynamic block in the build sets only the differences. The builder copies
# the checked disk into its own build directory and grows the copy, so the
# IMAGE file is only ever read. The NoCloud seed is a second drive, so it
# never enters the image.
source "qemu" "clone" {
  disk_image   = true
  iso_url      = var.image_path
  iso_checksum = "none"
  format       = "qcow2"
  net_device   = "virtio-net"

  memory      = 2048
  cpus        = 2
  accelerator = ""
  headless    = true

  cd_label = "cidata"

  ssh_username         = var.check_user
  ssh_private_key_file = "${var.work_directory}/check_key"
  ssh_timeout          = "10m"

  # The check account holds sudo, so the shutdown runs through it. A failed
  # shutdown leaves the guest up and the build times out, never passes.
  shutdown_command = "sudo -n poweroff"
  shutdown_timeout = "2m"
}
