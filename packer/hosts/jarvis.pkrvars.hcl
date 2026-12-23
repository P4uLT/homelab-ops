# Facts of the PVE node jarvis. Everything here is public: the addresses,
# the logins, and the API token live in jarvis.local.pkrvars.hcl, which Git
# ignores.
#
# One pair of node files serves every builder on this node. The LXC
# archives live on the NAS; the clone and iso build guests and their
# Cloud-Init drives land on local-lvm, and the netinst ISO downloads
# into local.

pve_node        = "jarvis"
guest_storage   = "local-lvm"
guest_bridge    = "vmbr0"
archive_storage = "NAS"
archive_dir     = "/mnt/pve/NAS/template/cache"
iso_storage     = "local"
