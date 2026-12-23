image_id     = "debian-13-base"
builder      = "lxc"
version      = "2026.12.23.0"
source_image = "debian-13-standard_13.6-1_amd64.tar.zst"
# The parent digest is the sha512sum Proxmox publishes beside the archive,
# read on 2026-12-23:
# https://download.proxmox.com/images/system/debian-13-standard_13.6-1_amd64.aplinfo
source_checksum = "sha512:4c0c27ca6ceab5ef0b84db57825a00f26157ef1854bafe97297813e1cbe8ecb8cc9c453cab6b3b0efe1ba193a50c47ece1e41d950e411b8730b835b71e9e754b"
ansible_limit   = "builder-lxc-base"
# Build guests and test clones live in 9900 to 9999, clear of the 9000 to
# 9099 template range.
build_vmid     = "9900"
guest_memory   = 2048
guest_cores    = 2
guest_disk_gib = 8
