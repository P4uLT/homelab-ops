# Facts of the PVE node jarvis for the VM backend. Everything here is
# public: the address, the API token ID, and the token secret live in
# jarvis-vm.local.pkrvars.hcl, which Git ignores.
#
# The golden template lands on the node SSD. The mono-node defaults
# (local-lvm storage, images content) apply, so this file sets no storage.
pve_node  = "jarvis"
vm_bridge = "vmbr0"
