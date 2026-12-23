mock_provider "proxmox" {}

variables {
  node     = "fixture"
  id       = 1000
  hostname = "fixture"
  template = "fixture-store:vztmpl/fixture.tar.zst"
  storage  = "fixture-data"
  bridge   = "fixture-bridge"
}

# The VM module guards its resource the same way. The container keeps the
# same input name, default, and behaviour.

run "the_container_guard_defaults_on" {
  command = plan
  assert {
    condition     = var.prevent_destroy == true
    error_message = "The container guard must default to on, like the VM module."
  }
}

run "create_a_fixture_container_with_the_guard_off" {
  command = apply
  variables {
    prevent_destroy = false
  }
}

# The mock provider doesn't decide that a new template forces replacement.
# plan_options models that outcome, the way the VM module tests do.

run "a_new_template_replaces_the_container_with_the_guard_off" {
  command = plan
  plan_options {
    replace = [proxmox_virtual_environment_container.this]
  }
  variables {
    prevent_destroy = false
    template        = "fixture-store:vztmpl/fixture-new.tar.zst"
  }
  assert {
    condition     = proxmox_virtual_environment_container.this.operating_system[0].template_file_id == "fixture-store:vztmpl/fixture-new.tar.zst"
    error_message = "With the guard off, a new template must plan a replacement."
  }
}
