image_id = "debian-13-base"
builder  = "iso"
version  = "2026.12.23.0"
# VM ids 9001-9005 are spent: 9000 is the clone parent and 9005 the clone
# build slot. The ISO golden template keeps 9006.
build_vmid = 9006
# The versioned path holds one release. When 13.9 ships, this file moves
# unchanged to cdimage/archive/13.8.0/: then update the address or take
# 13.9. The sum comes from the SHA512SUMS of the release, verified with
# the Debian CD signing key on 2026-12-23.
source_image    = "https://cdimage.debian.org/debian-cd/13.8.0/amd64/iso-cd/debian-13.8.0-amd64-netinst.iso"
source_checksum = "sha512:825d85a068532854f81c2d99a1890d8dfa969beeafd2ace976d86fb22ca5a3b0e4012f8b681682e668db3b883bd5f4e3dcdbdb2685f945a27aef0230558eaadb"
guest_memory    = 2048
guest_cores     = 2
guest_disk_gib  = 8
ansible_limit   = "builder-iso-base"
build_user      = "image-build"
