image_id      = "debian-13-base"
builder       = "lxc"
version       = "2026.12.23.0"
source_image  = "debian-13-standard_13.6-1_amd64.tar.zst"
ansible_limit = "builder-lxc-base"
# Build guests and test clones live in 9900 to 9999, clear of the 9000 to
# 9099 template range.
build_vmid     = "9900"
guest_memory   = 2048
guest_cores    = 2
guest_disk_gib = 8
