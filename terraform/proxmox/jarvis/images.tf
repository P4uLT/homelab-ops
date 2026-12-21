# Discover existing files for managed downloads and external image references.
data "proxmox_files" "vm_images" {
  for_each = toset([for image in values(local.referenced_vm_images) : "${image.content_type}/${image.storage}"])

  node_name    = local.node
  datastore_id = split("/", each.key)[1]
  content_type = split("/", each.key)[0]
}

locals {
  existing_vm_image_file_ids = {
    for label, image in local.referenced_vm_images :
    label => one([
      for file in data.proxmox_files.vm_images["${image.content_type}/${image.storage}"].files : file.id
      if file.file_name == image.file_name
    ])
    if anytrue([
      for file in data.proxmox_files.vm_images["${image.content_type}/${image.storage}"].files :
      file.file_name == image.file_name
    ])
  }

  existing_vm_images = {
    for label, file_id in local.existing_vm_image_file_ids :
    label => "${local.node}/${file_id}"
    if contains(keys(local.download_vm_images), label)
  }
}

import {
  for_each = local.existing_vm_images
  to       = proxmox_download_file.vm_image[each.key]
  id       = each.value
}

resource "proxmox_download_file" "vm_image" {
  for_each = local.download_vm_images

  node_name               = local.node
  datastore_id            = each.value.storage
  content_type            = each.value.content_type
  url                     = each.value.url
  file_name               = each.value.file_name
  checksum                = each.value.sha256
  checksum_algorithm      = "sha256"
  decompression_algorithm = endswith(each.value.url, ".xz") ? "zst" : null
  overwrite               = false
  overwrite_unmanaged     = false

  lifecycle {
    # Imports can't recover download metadata. Ignore pin changes so Terraform
    # doesn't replace existing image bytes.
    ignore_changes = [url, checksum, checksum_algorithm, decompression_algorithm]
  }

  depends_on = [terraform_data.assertions]
}
