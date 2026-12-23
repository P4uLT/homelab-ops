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
  vm_images        = { fixture = { template_id = 950 } }
  vm_workloads = {
    fixture = {
      id              = 1001
      image           = "fixture"
      protection      = false
      prevent_destroy = false
    }
  }
}

run "create_explicitly_disposable_vm" {
  command = apply
  assert {
    condition     = module.vm["fixture"].vm_id == 1001
    error_message = "The disposable VM must exist before its replacement plan."
  }
}

run "allow_explicit_replacement_while_the_entry_exists" {
  command = plan
  plan_options {
    replace = [module.vm["fixture"].proxmox_virtual_environment_vm.this]
  }
}

run "create_a_disposable_container" {
  command = apply
  assert {
    condition     = module.workload["fixture-container"].ct_id == 1002
    error_message = "The disposable container must exist before its replacement plan."
  }
  variables {
    lxc_workloads = {
      fixture-container = {
        id              = 1002
        template        = "NAS:vztmpl/fixture.tar.zst"
        prevent_destroy = false
      }
    }
  }
}

run "allow_an_explicit_container_replacement" {
  command = plan
  plan_options {
    replace = [module.workload["fixture-container"].proxmox_virtual_environment_container.this]
  }
  variables {
    lxc_workloads = {
      fixture-container = {
        id              = 1002
        template        = "NAS:vztmpl/fixture-new.tar.zst"
        prevent_destroy = false
      }
    }
  }
}
