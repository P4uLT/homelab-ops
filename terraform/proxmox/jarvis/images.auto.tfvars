# Committed golden-image version pins for this node. Keep this file
# non-sensitive: connection secrets live in jarvis.local.auto.tfvars.
#
# Add a pin only after its build is qualified and registered: the registry
# in packer/images/registry.json must hold the version for this node, and
# the matching vm_images entry carries capabilities without a direct
# source. An LXC workload references the pin label directly; a VM workload
# references the catalogue label. Example:
# image_pins = {
#   debian-13-base = {
#     image_id = "debian-13-base"
#     builder  = "clone"
#     version  = "2026.12.23.0"
#   }
# }
image_pins = {}
