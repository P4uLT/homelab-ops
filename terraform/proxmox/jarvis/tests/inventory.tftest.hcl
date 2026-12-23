# The generated Ansible fragment: one leaf per workload under its system
# type group. Containers carry the node the connection plugin reaches them
# through; VMs carry only what SSH needs. No address enters the file.
# The local provider is mocked, so the file is never written.
mock_provider "proxmox" {}
mock_provider "local" {}

variables {
  state_passphrase = "fixture-passphrase-only"
  pve_endpoint     = "https://fixture.invalid:8006/"
  pve_api_token    = "fixture@pve!test=fixture"
  lxc_workloads    = {}
  vm_images        = {}
  vm_workloads     = {}
}

run "the_empty_case_keeps_both_type_groups" {
  command = plan
  plan_options {
    target = [local_file.ansible_inventory]
  }
  assert {
    condition = (
      strcontains(local_file.ansible_inventory.content, "grp_servers_immutable_lxc:") &&
      strcontains(local_file.ansible_inventory.content, "grp_servers_immutable_vm:") &&
      !strcontains(local_file.ansible_inventory.content, "hosts:")
    )
    error_message = "With no workloads the fragment must still render both type groups and no hosts."
  }
}

run "one_container_joins_the_lxc_group_through_its_node" {
  command = plan
  plan_options {
    target = [local_file.ansible_inventory]
  }
  variables {
    lxc_workloads = { "tf-test" = { id = 101, template = "NAS:vztmpl/fixture.tar.zst" } }
  }
  assert {
    condition = (
      strcontains(local_file.ansible_inventory.content, "grp_servers_immutable_lxc_tf_test:") &&
      strcontains(local_file.ansible_inventory.content, "tf-test:") &&
      strcontains(local_file.ansible_inventory.content, "proxmox_vmid: 101") &&
      strcontains(local_file.ansible_inventory.content, "proxmox_node: jarvis")
    )
    error_message = "A container host must sit in its lxc leaf and carry the ID and the node."
  }
}

run "one_vm_joins_the_vm_group_without_a_node" {
  command = plan
  plan_options {
    target = [local_file.ansible_inventory]
  }
  variables {
    vm_images    = { fixture = { template_id = 950, ansible = true } }
    vm_workloads = { "home-assistant" = { id = 1001, image = "fixture" } }
  }
  assert {
    condition = (
      strcontains(local_file.ansible_inventory.content, "grp_servers_immutable_vm_home_assistant:") &&
      strcontains(local_file.ansible_inventory.content, "home-assistant:") &&
      strcontains(local_file.ansible_inventory.content, "proxmox_vmid: 1001") &&
      # The header names proxmox_node too, so scope the check to the VM section.
      !strcontains(split("grp_servers_immutable_vm:", local_file.ansible_inventory.content)[1], "proxmox_node")
    )
    error_message = "A VM host must sit in its vm leaf, keep the ID, and carry no node."
  }
}

run "both_types_join_their_own_groups" {
  command = plan
  plan_options {
    target = [local_file.ansible_inventory]
  }
  variables {
    lxc_workloads = { "tf-test" = { id = 101, template = "NAS:vztmpl/fixture.tar.zst" } }
    vm_images     = { fixture = { template_id = 950, ansible = true } }
    vm_workloads  = { "home-assistant" = { id = 1001, image = "fixture" } }
  }
  assert {
    condition = (
      strcontains(local_file.ansible_inventory.content, "grp_servers_immutable_lxc_tf_test:") &&
      strcontains(local_file.ansible_inventory.content, "grp_servers_immutable_vm_home_assistant:") &&
      strcontains(local_file.ansible_inventory.content, "proxmox_node: jarvis")
    )
    error_message = "Each workload must join its own type leaf, and only the container carries the node."
  }
}

run "no_address_enters_the_fragment" {
  command = plan
  plan_options {
    target = [local_file.ansible_inventory]
  }
  variables {
    lxc_workloads = { "tf-test" = { id = 101, template = "NAS:vztmpl/fixture.tar.zst" } }
    vm_images     = { fixture = { template_id = 950, ansible = true } }
    vm_workloads  = { "home-assistant" = { id = 1001, image = "fixture" } }
  }
  assert {
    condition = (
      !strcontains(local_file.ansible_inventory.content, "ansible_host") &&
      !can(regex("[0-9]+\\.[0-9]+\\.[0-9]+\\.[0-9]+", local_file.ansible_inventory.content))
    )
    error_message = "The fragment carries groups and IDs only. An address is a secret and never enters it."
  }
}
