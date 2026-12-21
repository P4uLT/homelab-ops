mock_provider "proxmox" {
  mock_data "proxmox_version" {
    defaults = { release = "9.0" }
  }
}
mock_provider "local" {}

variables {
  state_passphrase = "synthetic-test-state-passphrase"
  pve_endpoint     = "https://fixture.invalid:8006/"
  pve_api_token    = "fixture@pve!terraform=synthetic"
  lxc_workloads    = {}
  vm_images = {
    linux = {
      template_id = 950
      bios        = "seabios"
      cloud_init  = true
      ansible     = true
    }
    appliance = { template_id = 951 }
  }
}

run "empty_workloads_preserve_the_root" {
  command = plan
  assert {
    condition     = length(output.vms) == 0 && length(local.download_vm_images) == 0
    error_message = "Unused external templates must create no VMs or image downloads."
  }
}

run "one_workload_map_resolves_both_image_profiles" {
  command = plan
  variables {
    vm_workloads = {
      fixture-linux = {
        id    = 1001
        image = "linux"
        initialization = {
          username = "admin"
          ssh_keys = ["ssh-ed25519 AAAA"]
        }
      }
      fixture-appliance = { id = 1002, image = "appliance" }
    }
  }
  assert {
    condition = (
      length(output.vms) == 2 &&
      module.vm["fixture-linux"].vm_id == 1001 &&
      module.vm["fixture-appliance"].vm_id == 1002 &&
      strcontains(local_file.ansible_inventory.content, "fixture-linux:") &&
      !strcontains(local_file.ansible_inventory.content, "fixture-appliance:")
    )
    error_message = "Image capabilities select initialization and inventory, not separate workload maps."
  }
}

run "ansible_membership_is_explicit_even_without_cloud_init" {
  command = plan
  variables {
    vm_images    = { prepared = { template_id = 950, ansible = true } }
    vm_workloads = { fixture-prepared = { id = 1001, image = "prepared" } }
  }
  assert {
    condition     = strcontains(local_file.ansible_inventory.content, "fixture-prepared:")
    error_message = "A prepared image can carry its account without cloud-init."
  }
}

run "unsafe_ansible_inventory_names_are_rejected" {
  command = plan
  variables {
    vm_images    = { prepared = { template_id = 950, ansible = true } }
    vm_workloads = { "unsafe name" = { id = 1001, image = "prepared" } }
  }
  expect_failures = [var.vm_workloads]
}

run "missing_image_label_is_rejected" {
  command = plan
  variables {
    vm_workloads = { fixture = { id = 1001, image = "missing" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "workload_ids_are_unique_across_lxc_and_vm" {
  command = plan
  variables {
    lxc_workloads = { fixture-container = { id = 1001, template = "NAS:vztmpl/fixture.tar.zst" } }
    vm_workloads  = { fixture = { id = 1001, image = "appliance" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "workload_names_are_unique_across_lxc_and_vm" {
  command = plan
  variables {
    lxc_workloads = { fixture = { id = 1002, template = "NAS:vztmpl/fixture.tar.zst" } }
    vm_workloads  = { fixture = { id = 1001, image = "appliance" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "template_ids_cannot_be_managed_workload_ids" {
  command = plan
  variables {
    lxc_workloads = { fixture-container = { id = 1002, template = "NAS:vztmpl/fixture.tar.zst" } }
    vm_images     = { external = { template_id = 1002 } }
  }
  expect_failures = [terraform_data.assertions]
}

run "image_sources_are_exclusive" {
  command = plan
  variables {
    vm_images = { ambiguous = { template_id = 950, storage = "NAS", file_name = "linux-13.6.qcow2.img" } }
  }
  expect_failures = [var.vm_images]
}

run "download_requires_its_checksum" {
  command = plan
  variables {
    vm_images = { incomplete = { storage = "NAS", file_name = "linux-13.6.qcow2.img", url = "https://fixture.invalid/linux-13.6.qcow2.xz" } }
  }
  expect_failures = [var.vm_images]
}

run "checksum_requires_its_url" {
  command = plan
  variables {
    vm_images = { incomplete = { storage = "NAS", file_name = "linux-13.6.qcow2.img", sha256 = "1111111111111111111111111111111111111111111111111111111111111111" } }
  }
  expect_failures = [var.vm_images]
}

run "download_stays_in_iso_content" {
  command = plan
  variables {
    vm_images = { misplaced = { storage = "NAS", file_name = "linux-13.6.qcow2.img", content_type = "import", url = "https://fixture.invalid/linux-13.6.qcow2.xz", sha256 = "1111111111111111111111111111111111111111111111111111111111111111" } }
  }
  expect_failures = [var.vm_images]
}

run "retired_download_map_is_rejected" {
  command = plan
  variables { vm_image_downloads = {} }
  expect_failures = [terraform_data.assertions]
}

run "retired_external_file_map_is_rejected" {
  command = plan
  variables { vm_image_files = {} }
  expect_failures = [terraform_data.assertions]
}

run "retired_clone_map_is_rejected" {
  command = plan
  variables { vm_clones = {} }
  expect_failures = [terraform_data.assertions]
}

run "an_unreferenced_external_file_stays_unmanaged" {
  command = plan
  variables {
    vm_images = { external = { file_name = "linux-13.6.qcow2.img", storage = "NAS" } }
  }
  assert {
    condition     = length(local.external_vm_images) == 0 && length(local.download_vm_images) == 0
    error_message = "An unused external file must not acquire Terraform ownership."
  }
}

# A successful download plan targets the inventory: the datastore mock can't
# report content types, so the assertions resource stays outside the plan graph.
run "import_download_pin_resolves_to_an_import_file_id" {
  command = plan
  plan_options {
    target = [local_file.ansible_inventory]
  }
  variables {
    # The root validation requires the SSH login for any download image.
    pve_ssh_username = "fixture"
    vm_images = {
      debian = {
        storage      = "local"
        file_name    = "debian-13-generic-amd64.qcow2"
        content_type = "import"
        url          = "https://fixture.invalid/debian-13-generic-amd64.qcow2"
        sha256       = "0000000000000000000000000000000000000000000000000000000000000000"
        cloud_init   = true
        ansible      = true
      }
    }
    vm_workloads = {
      debian-base = {
        id    = 1001
        image = "debian"
        initialization = {
          username = "admin"
          ssh_keys = ["ssh-ed25519 AAAA"]
        }
      }
    }
  }
  assert {
    condition = (
      local.download_vm_image_file_ids["debian"] == "local:import/debian-13-generic-amd64.qcow2" &&
      local.resolved_vm_images["debian"].file_id == "local:import/debian-13-generic-amd64.qcow2" &&
      strcontains(local_file.ansible_inventory.content, "debian-base:")
    )
    error_message = "An import download must resolve to a datastore:import/name.qcow2 file ID and join the inventory."
  }
}

run "import_download_rejects_a_compressed_url" {
  command = plan
  variables {
    vm_images = {
      debian = {
        storage      = "local"
        file_name    = "debian-13-generic-amd64.qcow2"
        content_type = "import"
        url          = "https://fixture.invalid/debian-13-generic-amd64.qcow2.xz"
        sha256       = "0000000000000000000000000000000000000000000000000000000000000000"
      }
    }
  }
  expect_failures = [var.vm_images]
}

run "iso_download_rejects_a_plain_qcow2_url" {
  command = plan
  variables {
    vm_images = {
      haos = {
        storage   = "local"
        file_name = "haos-18.3.qcow2.img"
        url       = "https://fixture.invalid/haos-18.3.qcow2"
        sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
      }
    }
  }
  expect_failures = [var.vm_images]
}
