image_id = "debian-13-base"
builder  = "qemu"
version  = "2026.12.23.0"
# A dated release never changes, unlike the undated Debian path. The digest
# comes from the SHA512SUMS file beside the disk, read on 2026-12-22.
source_image    = "https://cloud.debian.org/images/cloud/trixie/20261217-2695/debian-13-generic-amd64-20261217-2695.qcow2"
source_checksum = "sha512:9f1a8c1fbca490070086a4c815400a9e6da6815aabe14cc855f295177feb51b4d24eb88beeafcd8979231f7b0571b03cea264aa4a1c4eb8e18fcbcf8fb953c96"
guest_memory    = 2048
guest_cores     = 2
guest_disk_gib  = 8
qemu_format     = "qcow2"
# Relative to the packer/ working directory. Each build gets a fresh
# builds/qemu/<build-id> directory under it, because the builder refuses a
# directory that exists and isn't empty.
qemu_output_directory = "builds/qemu"
ansible_limit         = "builder-qemu-base"
build_user            = "image-build"
