image_id = "debian-13-docker"
builder  = "lxc"
version  = "2026.12.23.0"
# The parent is our own base archive. Its digest doesn't exist until the
# base is registered: the release gate resolves it from the registry and
# refuses the build until then.
source_image    = "homelab-debian-13-base-lxc_2026.12.23.0_amd64.tar.zst"
source_checksum = ""
ansible_limit   = "builder-lxc-docker"
build_vmid      = "9901"
guest_memory    = 4096
guest_cores     = 2
guest_disk_gib  = 16
