# Both clones run the same playbook. Packer passes each clone's expected facts
# as extra variables, so the check needs no params file on the guest.
locals {
  repository_root = abspath("${path.root}/../../..")

  # One map holds the two clones, and the dynamic block in the build turns it
  # into two sources. Each entry carries a fresh instance ID, so cloud-init
  # re-runs even on a disk that kept instance data.
  clones = {
    clone-a = {
      hostname       = "image-check-a"
      instance_id    = uuidv4()
      machine        = "pc"
      disk_interface = "virtio"
      disk_size      = 12288
      firmware       = "bios"
    }

    # q35 with a virtio-scsi disk and OVMF gives the second clone another
    # machine shape and firmware, so a network, grow, or boot rule pinned to
    # one interface or firmware can't pass.
    clone-b = {
      hostname       = "image-check-b"
      instance_id    = uuidv4()
      machine        = "q35"
      disk_interface = "virtio-scsi"
      disk_size      = 16384
      firmware       = "uefi"
    }
  }

  # The seed lists users explicitly and carries no password, so the check
  # clone logs in by key and never gains a password-login drop-in of its own.
  # The public key is read from the work directory the check owns.
  check_user_data = {
    users = [{
      name                = var.check_user
      ssh_authorized_keys = [file("${var.work_directory}/check_key.pub")]
      shell               = "/bin/bash"
      sudo                = ["ALL=(ALL) NOPASSWD:ALL"]
    }]
  }
}
