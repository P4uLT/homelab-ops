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

run "unknown_pinned_version_is_rejected" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.24.0" }
    }
    vm_images = { debian-13-base = { bios = "seabios", cloud_init = true, ansible = true } }
  }
  expect_failures = [terraform_data.assertions]
}

run "pinned_image_rejects_a_direct_template" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    vm_images = { debian-13-base = { template_id = 950 } }
  }
  expect_failures = [var.vm_images]
}

run "pinned_image_rejects_a_direct_file" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    vm_images = {
      debian-13-base = {
        storage   = "local"
        file_name = "debian-13-generic-amd64.qcow2"
      }
    }
  }
  expect_failures = [var.vm_images]
}

run "pinned_image_rejects_a_direct_download" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    vm_images = {
      debian-13-base = {
        storage      = "local"
        file_name    = "debian-13-generic-amd64.qcow2"
        content_type = "import"
        url          = "https://fixture.invalid/debian-13-generic-amd64.qcow2"
        sha256       = "0000000000000000000000000000000000000000000000000000000000000000"
      }
    }
  }
  expect_failures = [var.vm_images]
}

run "source_less_image_without_a_pin_is_rejected" {
  command = plan
  variables {
    vm_images = { debian-13-base = { bios = "seabios" } }
  }
  expect_failures = [var.vm_images]
}

# A pin label needs no catalogue entry for an LXC workload, but a VM
# workload can only reference a catalogue label: the check lives here, not
# in the self-contained pin validation.
run "pin_without_catalogue_label_is_rejected" {
  command = plan
  variables {
    image_pins = {
      missing = { image_id = "missing", builder = "lxc", version = "2026.12.23.0" }
    }
    image_registry = {
      missing = {
        lxc = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "NAS"
                file_name = "homelab-missing-lxc_2026.12.23.0_amd64.tar.zst"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    vm_workloads = { fixture = { id = 1001, image = "missing" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "pin_must_use_calver" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.21" }
    }
    vm_images = { debian-13-base = { bios = "seabios" } }
  }
  expect_failures = [var.image_pins]
}

# The refuse list of the version pattern, the same text Packer and the
# image check use: month 99 and day 99, a leading zero in the build, and a
# two-digit year.
run "pin_version_refuses_2026_99_99_0" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.99.99.0" }
    }
    vm_images = { debian-13-base = { bios = "seabios" } }
  }
  expect_failures = [var.image_pins]
}

run "pin_version_refuses_2026_12_23_03" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.03" }
    }
    vm_images = { debian-13-base = { bios = "seabios" } }
  }
  expect_failures = [var.image_pins]
}

run "pin_version_refuses_26_1_1_0" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "26.1.1.0" }
    }
    vm_images = { debian-13-base = { bios = "seabios" } }
  }
  expect_failures = [var.image_pins]
}

run "pin_builder_must_be_known" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "vm", version = "2026.12.23.0" }
    }
    vm_images = { debian-13-base = { bios = "seabios" } }
  }
  expect_failures = [var.image_pins]
}

# The registry gives the pin template 1001, and an LXC workload holds ID
# 1001. The ranges keep a real template ID clear of a workload ID, so the
# test registry carries the impossible value to prove the safety net still
# refuses a reused ID.
run "pinned_template_cannot_be_a_managed_workload_id" {
  command = plan
  variables {
    image_registry = {
      vmimg = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = { template_id = 1001 }
            }
          }
        }
      }
    }
    image_pins = {
      vmimg = { image_id = "vmimg", builder = "clone", version = "2026.12.23.0" }
    }
    vm_images     = { vmimg = { bios = "seabios", cloud_init = true } }
    lxc_workloads = { fixture = { id = 1001, template = "NAS:vztmpl/fixture.tar.zst" } }
  }
  expect_failures = [terraform_data.assertions]
}

# ---------------------------------------------------------------------
# The registry resolution: a pin names image, builder, and version, and
# the registry turns it into the artifact this node holds.
# ---------------------------------------------------------------------

run "clone_pin_resolves_its_template_id" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = { template_id = 9001 }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    vm_images = { debian-13-base = { bios = "seabios", cloud_init = true, ansible = true } }
    vm_workloads = {
      fixture-base = {
        id    = 1001
        image = "debian-13-base"
        initialization = {
          username = "admin"
          ssh_keys = ["ssh-ed25519 AAAA"]
        }
      }
    }
  }
  assert {
    condition = (
      local.resolved_vm_images["debian-13-base"].template_id == 9001 &&
      module.vm["fixture-base"].vm_id == 1001
    )
    error_message = "A clone pin must resolve to the template ID its registry entry holds on this node."
  }
}

run "qemu_pin_resolves_an_import_file_id" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        qemu = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "local-lvm"
                file_name = "homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "qemu", version = "2026.12.23.0" }
    }
    vm_images    = { debian-13-base = {} }
    vm_workloads = { fixture-qemu = { id = 1001, image = "debian-13-base" } }
  }
  assert {
    condition     = local.resolved_vm_images["debian-13-base"].file_id == "local-lvm:import/homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
    error_message = "A qemu pin must resolve to a datastore:import/name.qcow2 file ID."
  }
}

run "lxc_pin_resolves_its_archive_volid" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        lxc = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "NAS"
                file_name = "homelab-debian-13-base-lxc_2026.12.23.0_amd64.tar.zst"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "lxc", version = "2026.12.23.0" }
    }
    lxc_workloads = { fixture-container = { id = 1001, image = "debian-13-base" } }
  }
  assert {
    condition     = local.lxc_workload_templates["fixture-container"] == "NAS:vztmpl/homelab-debian-13-base-lxc_2026.12.23.0_amd64.tar.zst"
    error_message = "An lxc pin must resolve to the archive's volume ID on this node."
  }
}

# The rollback shape: the registry grows, so a pin can move back to the
# previous version and still resolve to its own archive.
run "lxc_pin_resolves_the_previous_version" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        lxc = {
          "2026.12.22.0" = {
            build_id        = "20261222T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "NAS"
                file_name = "homelab-debian-13-base-lxc_2026.12.22.0_amd64.tar.zst"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          },
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "NAS"
                file_name = "homelab-debian-13-base-lxc_2026.12.23.0_amd64.tar.zst"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "lxc", version = "2026.12.22.0" }
    }
    lxc_workloads = { fixture-container = { id = 1001, image = "debian-13-base" } }
  }
  assert {
    condition     = local.lxc_workload_templates["fixture-container"] == "NAS:vztmpl/homelab-debian-13-base-lxc_2026.12.22.0_amd64.tar.zst"
    error_message = "A pin on the previous version must resolve to that version's archive."
  }
}

run "pinned_image_missing_on_the_node_is_rejected" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              other-node = { template_id = 9001 }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    vm_images    = { debian-13-base = { bios = "seabios", cloud_init = true } }
    vm_workloads = { fixture = { id = 1001, image = "debian-13-base" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "lxc_workload_refuses_a_pin_of_another_builder" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = { template_id = 9001 }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    lxc_workloads = { fixture-container = { id = 1001, image = "debian-13-base" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "vm_workload_refuses_a_pin_of_another_builder" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        lxc = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "NAS"
                file_name = "homelab-debian-13-base-lxc_2026.12.23.0_amd64.tar.zst"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "lxc", version = "2026.12.23.0" }
    }
    vm_images    = { debian-13-base = { bios = "seabios" } }
    vm_workloads = { fixture = { id = 1001, image = "debian-13-base" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "lxc_workload_refuses_template_and_image_together" {
  command = plan
  variables {
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "lxc", version = "2026.12.23.0" }
    }
    lxc_workloads = {
      fixture = { id = 1001, template = "NAS:vztmpl/fixture.tar.zst", image = "debian-13-base" }
    }
  }
  expect_failures = [var.lxc_workloads]
}

run "lxc_workload_image_must_name_a_pin" {
  command = plan
  variables {
    lxc_workloads = { fixture = { id = 1001, image = "missing-pin" } }
  }
  expect_failures = [var.lxc_workloads]
}

run "lxc_workload_id_above_8999_is_rejected" {
  command = plan
  variables {
    lxc_workloads = { fixture = { id = 9000, template = "NAS:vztmpl/fixture.tar.zst" } }
  }
  expect_failures = [var.lxc_workloads]
}

run "vm_workload_id_above_8999_is_rejected" {
  command = plan
  variables {
    vm_workloads = { fixture = { id = 9000, image = "appliance" } }
  }
  expect_failures = [var.vm_workloads]
}

# ---------------------------------------------------------------------
# The source templates: a pin's import file becomes the template's disk,
# and the template ID lives in its own range.
# ---------------------------------------------------------------------

run "a_qemu_pin_builds_the_source_template" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        qemu = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "local-lvm"
                file_name = "homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-source = { image_id = "debian-13-base", builder = "qemu", version = "2026.12.23.0" }
    }
    vm_templates = {
      debian-13-source = { id = 9000, image = "debian-13-source" }
    }
    vm_template_initialization = {
      username = "admin"
      ssh_keys = ["ssh-ed25519 AAAA"]
    }
  }
  assert {
    condition = (
      local.template_sources["debian-13-source"] == "local-lvm:import/homelab-debian-13-base-qemu-2026.12.23.0.qcow2" &&
      module.vm_template["debian-13-source"].vm_id == 9000 &&
      !module.vm_template["debian-13-source"].protection
    )
    error_message = "The source template builds from its pin's import file at its template ID, without PVE protection."
  }
}

# The sizing contract: the source template and a minimum workload clone
# plan together. The mock can't prove the apply branch: the provider clones
# the template disk, then refuses a workload size below it. The source
# takes the workload minimum, so a clone never asks for less.
run "source_and_minimum_workload_size_plan_together" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = { template_id = 9005 }
            }
          }
        },
        qemu = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "local-lvm"
                file_name = "homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base   = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
      debian-13-source = { image_id = "debian-13-base", builder = "qemu", version = "2026.12.23.0" }
    }
    vm_templates = {
      debian-13-source = { id = 9000, image = "debian-13-source" }
    }
    vm_template_initialization = {
      username = "admin"
      ssh_keys = ["ssh-ed25519 AAAA"]
    }
    vm_images = { debian-13-base = { bios = "seabios", cloud_init = true } }
    vm_workloads = {
      fixture = {
        id    = 1001
        image = "debian-13-base"
        disk  = { size = 32 }
        initialization = {
          username = "admin"
          ssh_keys = ["ssh-ed25519 AAAA"]
        }
      }
    }
  }
  assert {
    condition = (
      module.vm_template["debian-13-source"].vm_id == 9000 &&
      module.vm_template["debian-13-source"].disk_size_gib == 32 &&
      module.vm["fixture"].vm_id == 1001
    )
    error_message = "The source template builds at its template ID and takes the workload minimum disk size."
  }
}

run "template_id_outside_the_range_is_rejected" {
  command = plan
  variables {
    vm_templates = { debian-13-source = { id = 8999, image = "debian-13-source" } }
  }
  expect_failures = [var.vm_templates]
}

run "template_without_a_pin_label_is_rejected" {
  command = plan
  variables {
    vm_templates = { debian-13-source = { id = 9000, image = "missing" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "template_refuses_a_pin_of_another_builder" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = { template_id = 9001 }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-base = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
    }
    vm_templates = { debian-13-source = { id = 9000, image = "debian-13-base" } }
  }
  expect_failures = [terraform_data.assertions]
}

run "template_id_cannot_be_a_clone_pin_template_id" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        clone = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = { template_id = 9000 }
            }
          }
        },
        qemu = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "local-lvm"
                file_name = "homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      clonebase        = { image_id = "debian-13-base", builder = "clone", version = "2026.12.23.0" }
      debian-13-source = { image_id = "debian-13-base", builder = "qemu", version = "2026.12.23.0" }
    }
    vm_templates = {
      debian-13-source = { id = 9000, image = "debian-13-source" }
    }
    vm_template_initialization = {
      username = "admin"
      ssh_keys = ["ssh-ed25519 AAAA"]
    }
  }
  expect_failures = [terraform_data.assertions]
}

run "template_ids_must_be_unique" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        qemu = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "local-lvm"
                file_name = "homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-source = { image_id = "debian-13-base", builder = "qemu", version = "2026.12.23.0" }
    }
    vm_templates = {
      source-a = { id = 9000, image = "debian-13-source" }
      source-b = { id = 9000, image = "debian-13-source" }
    }
    vm_template_initialization = {
      username = "admin"
      ssh_keys = ["ssh-ed25519 AAAA"]
    }
  }
  expect_failures = [terraform_data.assertions]
}

run "a_resolved_template_needs_its_cloud_init_account" {
  command = plan
  variables {
    image_registry = {
      debian-13-base = {
        qemu = {
          "2026.12.23.0" = {
            build_id        = "20261223T000000Z-11111111-1111-4111-8111-111111111111"
            source_revision = "556d114223c949e0bbd55f48c6e106d1bcd7c3b4"
            artifacts = {
              jarvis = {
                storage   = "local-lvm"
                file_name = "homelab-debian-13-base-qemu-2026.12.23.0.qcow2"
                sha256    = "0000000000000000000000000000000000000000000000000000000000000000"
              }
            }
          }
        }
      }
    }
    image_pins = {
      debian-13-source = { image_id = "debian-13-base", builder = "qemu", version = "2026.12.23.0" }
    }
    vm_templates = {
      debian-13-source = { id = 9000, image = "debian-13-source" }
    }
  }
  expect_failures = [terraform_data.assertions]
}
