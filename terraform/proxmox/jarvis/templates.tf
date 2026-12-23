# The source templates workloads clone from. Each entry names a template ID
# in 9000 to 9099 and a pin label; the registry resolves the label to the
# qemu import file the template boots from on this node.
#
# A template whose pin didn't resolve, or a node without the cloud-init
# account, stays out of the plan: the checks name the reason.
#
# The build clone inherits the template's cloud-init drive. The account on
# the drive is a placeholder: each clone's builder writes its own account
# into the clone before the first boot.

module "vm_template" {
  source   = "../modules/vm"
  for_each = local.buildable_vm_templates

  id   = each.value.id
  name = each.key
  image = {
    file_id    = local.template_sources[each.key]
    cloud_init = true
  }

  template       = true
  initialization = var.vm_template_initialization
  start_on_boot  = false

  # The source disk grows to the workload minimum, not the module default:
  # a clone can grow the inherited disk, never shrink it, so the source
  # must not exceed the sizes a workload asks for.
  disk = { size = 32 }

  # The node facts stay here: every template shares them.
  node    = local.node
  storage = local.storage
  bridge  = local.bridge

  # PVE copies protection to its clones. A flagged source blocks the
  # build's failed-guest cleanup and the qualify run's throwaway guests.
  # The plan guard stays on.
  protection      = false
  prevent_destroy = true

  depends_on = [terraform_data.assertions]
}
