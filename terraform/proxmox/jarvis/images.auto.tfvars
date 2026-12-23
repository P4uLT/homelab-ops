# Committed golden-image version pins for this node. Keep this file
# non-sensitive: connection secrets live in jarvis.local.auto.tfvars.
#
# Add a pin only after its build is qualified and registered: the registry
# in packer/images/registry.json must hold the version for this node, and
# the matching vm_images entry carries capabilities without a direct
# source. An LXC workload references the pin label directly; a VM workload
# references the catalogue label. Example:
# image_pins = {
#   debian-13-source = {
#     image_id = "debian-13-base"
#     builder  = "qemu"
#     version  = "2026.12.23.0"
#   }
# }
image_pins = {}

# The source templates live beside the pins. Each entry names a template ID
# in 9000 to 9099 and a pin label; the pin and its registry entry must both
# exist before the template resolves, so the entry stays empty until the
# first qemu build is registered. Example:
# vm_templates = {
#   debian-13-source = { id = 9000, image = "debian-13-source" }
# }
# The cloud-init account of the template drives lives in the git-ignored
# jarvis.local.auto.tfvars. See vm_template_initialization there.
vm_templates = {}
