# Node facts of this root. The shared lxc module owns none of them: a second
# PVE node can differ on every line here.
#
# LXC and VM workloads and pinned image downloads live in the git-ignored
# tfvars. They're node-specific inputs, not tracked node facts.

locals {
  node    = "jarvis"
  storage = "local-lvm"
  bridge  = "vmbr0"

  # Only external, datasource-only lookups are scoped to workload references.
  # An unreferenced external file stays unmanaged.
  referenced_vm_image_labels = toset([
    for workload in values(var.vm_workloads) : workload.image
  ])

  # A download pin owns its lifecycle independently from its consumers.
  # Removing a workload must not delete its reusable pinned image.
  download_vm_images = {
    for label, image in var.vm_images : label => image if image.url != null
  }

  # The committed build registry maps each pinned image version to its
  # artifact on a node. It sits at the Packer images root, three directories
  # above this root. The image_registry variable overrides it for tests.
  image_registry = var.image_registry != null ? var.image_registry : jsondecode(file("${path.root}/../../../packer/images/registry.json"))

  # Each pin's registry entry, keyed by pin label. A missing image_id,
  # builder, or version level makes the entry null: try() catches the index
  # error, and the checks turn it into a named error.
  pin_entries = {
    for label, pin in var.image_pins : label => try(
      local.image_registry[pin.image_id][pin.builder][pin.version],
      null
    )
  }

  # The artifact each pin resolves to on this node, null when the entry is
  # missing or holds no artifact for this node.
  pin_node_artifacts = {
    for label, entry in local.pin_entries : label => entry == null ? null : try(entry.artifacts[local.node], null)
  }

  # The sources a resolved pin offers, by the builder that produced it: a
  # template ID for clone and iso, an import file ID for qemu, an archive
  # volid for lxc. A malformed artifact stays null; a check names it.
  pinned_template_sources = {
    for label, artifact in local.pin_node_artifacts : label => try(artifact.template_id, null)
    if local.pin_node_artifacts[label] != null && contains(["clone", "iso"], var.image_pins[label].builder)
  }
  pinned_file_sources = {
    for label, artifact in local.pin_node_artifacts : label => try("${artifact.storage}:import/${artifact.file_name}", null)
    if local.pin_node_artifacts[label] != null && var.image_pins[label].builder == "qemu"
  }
  pinned_archive_sources = {
    for label, artifact in local.pin_node_artifacts : label => try("${artifact.storage}:vztmpl/${artifact.file_name}", null)
    if local.pin_node_artifacts[label] != null && var.image_pins[label].builder == "lxc"
  }

  # The volid each LXC workload clones: its own template, or its pin's
  # archive on this node. Null means the pin didn't resolve; a check names
  # the reason, and the workload stays out of the module plan.
  lxc_workload_templates = {
    for name, workload in var.lxc_workloads : name =>
    workload.template != null ? workload.template : try(local.pinned_archive_sources[workload.image], null)
  }

  # The import file each VM template's pin resolves to on this node. Null
  # means the pin didn't resolve; a check names the reason, and the
  # template stays out of the module plan.
  template_sources = {
    for label, entry in var.vm_templates : label => try(local.pinned_file_sources[entry.image], null)
  }

  # The templates this root can build: the pin resolves to an import file,
  # and the node carries the cloud-init account every template drive needs.
  buildable_vm_templates = {
    for label, entry in var.vm_templates : label => entry
    if local.template_sources[label] != null && var.vm_template_initialization != null
  }

  external_vm_images = {
    for label, image in var.vm_images : label => image
    if image.file_name != null && image.url == null &&
    contains(local.referenced_vm_image_labels, label)
  }
  referenced_vm_images = merge(local.download_vm_images, local.external_vm_images)

  # A managed download's file ID is deterministic. Its resource ID is unknown
  # while recreating the source, which would otherwise force VM replacement.
  download_vm_image_file_ids = {
    for label, image in local.download_vm_images :
    label => "${image.storage}:${image.content_type}/${image.file_name}"
  }
  # A version pin replaces the catalogue's direct source with the registry
  # artifact: a template ID for clone and iso, an import file for qemu.
  resolved_vm_images = {
    for label, image in var.vm_images : label => merge(image, {
      template_id = image.template_id != null ? image.template_id : lookup(local.pinned_template_sources, label, null),
      version     = contains(keys(var.image_pins), label) ? var.image_pins[label].version : null,
      file_id     = lookup(local.pinned_file_sources, label, lookup(local.download_vm_image_file_ids, label, lookup(local.existing_vm_image_file_ids, label, null)))
    })
    if image.template_id != null ||
    lookup(local.pinned_template_sources, label, null) != null ||
    lookup(local.pinned_file_sources, label, null) != null ||
    contains(keys(local.download_vm_images), label) ||
    contains(keys(local.existing_vm_image_file_ids), label)
  }
  valid_vm_workloads = {
    for name, workload in var.vm_workloads : name => workload
    if contains(keys(local.resolved_vm_images), workload.image)
  }
  ansible_vm_workloads = {
    for name, workload in local.valid_vm_workloads : name => workload
    if var.vm_images[workload.image].ansible
  }

  managed_workload_ids = concat(
    [for workload in values(var.lxc_workloads) : workload.id],
    [for workload in values(var.vm_workloads) : workload.id],
  )

  # Every ID this node gives to a workload or to a template a clone or iso
  # pin resolves to. A source template ID must not reuse any of them.
  claimed_ids = toset(concat(
    local.managed_workload_ids,
    [for source in values(local.pinned_template_sources) : source if source != null],
  ))

  # The pins whose registry entry is missing: an unknown image, builder, or
  # version. The checks name each one.
  unknown_version_pins = [
    for label, pin in var.image_pins : "${pin.image_id} ${pin.builder} ${pin.version}"
    if local.pin_entries[label] == null
  ]

  # The pins whose entry exists but holds no artifact for this node.
  missing_node_pins = [
    for label, pin in var.image_pins : "${pin.image_id} ${pin.version}"
    if local.pin_entries[label] != null && local.pin_node_artifacts[label] == null
  ]

  # The artifacts that miss the fields their builder produces.
  malformed_pin_artifacts = [
    for label, artifact in local.pin_node_artifacts : label
    if artifact != null && (
      contains(["clone", "iso"], var.image_pins[label].builder) ?
      try(artifact.template_id, null) == null :
      try("${artifact.storage}:${artifact.file_name}", null) == null
    )
  ]

  # The datastores a resolved qemu pin needs: its artifact's storage holds
  # the import file.
  pinned_vm_file_images = {
    for label, artifact in local.pin_node_artifacts : label => {
      storage      = try(artifact.storage, null)
      content_type = "import"
    }
    if local.pin_node_artifacts[label] != null && var.image_pins[label].builder == "qemu"
  }
}
