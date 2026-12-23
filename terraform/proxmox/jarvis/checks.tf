# Plan-time checks of the node facts this root relies on. The data
# sources read the node; the terraform_data resource turns a failed
# assumption into a hard plan error (a check block would only warn).
#
# Required datastores come from the root disk, LXC templates, and managed or
# referenced VM images. No second storage map is needed.

data "proxmox_datastores" "node" {
  node_name = local.node
}

data "proxmox_version" "node" {}

locals {
  # The stores this root addresses: the root disk, each LXC volid, each
  # referenced VM image, and each resolved qemu pin's storage.
  required_datastores = distinct(concat(
    [local.storage],
    [for volid in values(local.lxc_workload_templates) : element(split(":", volid), 0) if volid != null],
    [for image in values(local.referenced_vm_images) : image.storage],
    [for image in values(local.pinned_vm_file_images) : image.storage],
  ))
}

resource "terraform_data" "assertions" {
  lifecycle {
    precondition {
      condition = (
        var.vm_image_downloads == null &&
        var.vm_image_files == null &&
        var.vm_clones == null
      )
      error_message = "Retired VM input maps aren't supported. Migrate image maps to vm_images and vm_clones to vm_workloads before planning."
    }

    precondition {
      condition = alltrue([
        for id in local.required_datastores :
        anytrue([
          for ds in data.proxmox_datastores.node.datastores :
          ds.id == id && ds.active
        ])
      ])
      error_message = "A required datastore is missing or inactive on the node: ${join(", ", local.required_datastores)}."
    }

    precondition {
      condition     = tonumber(element(split(".", data.proxmox_version.node.release), 0)) >= 8
      error_message = "The node runs PVE ${data.proxmox_version.node.release}; this root is validated on PVE 8 or newer."
    }

    precondition {
      condition = alltrue([
        for workload in values(var.vm_workloads) :
        contains(keys(var.vm_images), workload.image)
      ])
      error_message = "Every VM workload must reference an existing vm_images label."
    }

    precondition {
      condition     = length(distinct(local.managed_workload_ids)) == length(local.managed_workload_ids)
      error_message = "LXC and VM workload IDs must be unique across this node."
    }

    precondition {
      condition     = length(setintersection(toset(keys(var.lxc_workloads)), toset(keys(var.vm_workloads)))) == 0
      error_message = "LXC and VM workload names must be unique across this node."
    }

    precondition {
      condition = alltrue([
        for image in values(local.resolved_vm_images) :
        image.template_id == null ? true : !contains(local.managed_workload_ids, image.template_id)
      ])
      error_message = "Clone templates can't reuse a managed workload ID."
    }

    precondition {
      condition     = length(local.unknown_version_pins) == 0
      error_message = "These image pins name versions the registry doesn't hold: ${join(", ", local.unknown_version_pins)}."
    }

    precondition {
      condition     = length(local.missing_node_pins) == 0
      error_message = "These image pins hold no artifact on ${local.node}: ${join(", ", local.missing_node_pins)}."
    }

    precondition {
      condition     = length(local.malformed_pin_artifacts) == 0
      error_message = "These registry artifacts miss the fields their builder produces: ${join(", ", local.malformed_pin_artifacts)}."
    }

    precondition {
      condition = alltrue([
        for workload in values(var.lxc_workloads) :
        workload.image == null || var.image_pins[workload.image].builder == "lxc"
      ])
      error_message = "An LXC workload's image pin must use the lxc builder."
    }

    precondition {
      condition = alltrue([
        for workload in values(var.vm_workloads) :
        !contains(keys(var.image_pins), workload.image) || contains(["clone", "iso", "qemu"], var.image_pins[workload.image].builder)
      ])
      error_message = "A VM workload's image pin must use the clone, iso, or qemu builder."
    }

    precondition {
      condition = alltrue([
        for entry in values(var.vm_templates) :
        contains(keys(var.image_pins), entry.image)
      ])
      error_message = "Every VM template must reference an existing image pin."
    }

    precondition {
      condition = alltrue([
        for label, entry in var.vm_templates :
        !contains(keys(var.image_pins), entry.image) || var.image_pins[entry.image].builder == "qemu"
      ])
      error_message = "A VM template's image pin must use the qemu builder: a template imports a disk file, not a template ID."
    }

    precondition {
      condition = alltrue([
        for label, entry in var.vm_templates :
        local.template_sources[label] == null || var.vm_template_initialization != null
      ])
      error_message = "A resolved VM template needs the cloud-init account for its drive: set vm_template_initialization in the node file."
    }

    precondition {
      condition     = length(distinct([for entry in values(var.vm_templates) : entry.id])) == length(var.vm_templates)
      error_message = "VM template IDs must be unique: two templates can't hold the same ID."
    }

    precondition {
      condition = length(setintersection(
        toset([for entry in values(var.vm_templates) : entry.id]),
        local.claimed_ids
      )) == 0
      error_message = "A VM template ID must not reuse a managed workload ID or a template ID that a clone or iso pin resolves to."
    }

    precondition {
      condition = alltrue([
        for image in values(local.referenced_vm_images) :
        anytrue([
          for ds in data.proxmox_datastores.node.datastores :
          ds.id == image.storage && contains(ds.content_types, image.content_type)
        ])
      ])
      error_message = "Every referenced VM image datastore must allow its declared content type."
    }

    precondition {
      condition     = length(distinct([for image in values(local.referenced_vm_images) : "${image.storage}/${image.content_type}/${image.file_name}"])) == length(local.referenced_vm_images)
      error_message = "Image labels must use distinct datastore filenames."
    }

    precondition {
      condition = alltrue([
        for label, image in local.external_vm_images :
        contains(keys(local.existing_vm_image_file_ids), label)
      ])
      error_message = "An external VM image file is missing from its datastore."
    }
  }
}
