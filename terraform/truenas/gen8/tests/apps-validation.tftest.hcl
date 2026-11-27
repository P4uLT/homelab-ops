mock_provider "truenas" {
  mock_data "truenas_service" {
    defaults = { running = true, enabled = true }
  }

  mock_resource "truenas_dataset" {
    defaults = { mountpoint = "/mnt/tank/rustfs" }
  }
}

variables {
  truenas_host     = "nas.example.invalid"
  truenas_api_key  = "mock-only"
  state_passphrase = "mock-only-passphrase"
  datasets = {
    rustfs = { name = "tank/rustfs", share_type = "APPS" }
    restic = { name = "tank/restic", share_type = "APPS" }
  }

  rustfs_app_enabled        = true
  rustfs_app_version        = "1.1.47"
  rustfs_app_certificate_id = 1
  rustfs_app_access_key     = "mockadmin"
  rustfs_app_secret_key     = "mocksecret"

  rest_server_app_enabled        = true
  rest_server_app_version        = "1.1.17"
  rest_server_app_dataset        = "tank/restic"
  rest_server_app_port           = 30248
  rest_server_app_certificate_id = 303
  rest_server_app_append_only    = false
  rest_server_app_users          = { mockuser = "mockpassword" }
}

run "rejects_an_enabled_app_without_its_dataset" {
  command = plan

  variables {
    datasets = {
      iso = { name = "tank/iso" }
    }
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_an_enabled_app_on_a_misnamed_dataset" {
  command = plan

  variables {
    datasets = {
      rustfs = { name = "tank/object-store" }
    }
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_a_missing_version" {
  command = plan

  variables {
    rustfs_app_version = null
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_a_floating_version_tag" {
  command = plan

  variables {
    rustfs_app_version = "1.x"
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_a_missing_access_key" {
  command = plan

  variables {
    rustfs_app_access_key = null
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_a_short_secret_key" {
  command = plan

  variables {
    rustfs_app_secret_key = "short"
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_a_missing_certificate" {
  command = plan

  variables {
    rustfs_app_certificate_id = null
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_equal_app_ports" {
  command = plan

  variables {
    rustfs_app_web_port = 30292
  }

  expect_failures = [var.rustfs_app_api_port]
}

run "rejects_an_out_of_range_api_port" {
  command = plan

  variables {
    rustfs_app_api_port = 70000
  }

  expect_failures = [var.rustfs_app_api_port]
}

run "rejects_a_dataset_without_the_apps_preset" {
  command = plan

  variables {
    datasets = {
      rustfs = { name = "tank/rustfs" }
    }
  }

  expect_failures = [var.rustfs_app_enabled]
}

run "rejects_a_missing_restic_dataset" {
  command = plan

  variables {
    datasets = {
      rustfs = { name = "tank/rustfs", share_type = "APPS" }
    }
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_mismatched_restic_dataset" {
  command = plan

  variables {
    datasets = {
      rustfs = { name = "tank/rustfs", share_type = "APPS" }
      restic = { name = "tank/wrong", share_type = "APPS" }
    }
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_restic_dataset_without_the_apps_preset" {
  command = plan

  variables {
    datasets = {
      rustfs = { name = "tank/rustfs", share_type = "APPS" }
      restic = { name = "tank/restic" }
    }
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_missing_restic_version" {
  command = plan

  variables {
    rest_server_app_version = null
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_floating_restic_version" {
  command = plan

  variables {
    rest_server_app_version = "1.x"
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_missing_restic_certificate" {
  command = plan

  variables {
    rest_server_app_certificate_id = null
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_empty_restic_users" {
  command = plan

  variables {
    rest_server_app_users = {}
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_short_restic_password" {
  command = plan

  variables {
    rest_server_app_users = { mockuser = "short" }
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_null_restic_password" {
  command = plan

  variables {
    rest_server_app_users = { mockuser = null }
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_an_invalid_restic_username" {
  command = plan

  variables {
    rest_server_app_users = { "MockUser!" = "mockpassword" }
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_restic_api_port_collision" {
  command = plan

  variables {
    rustfs_app_api_port = 30300
    rest_server_app_port = 30300
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "rejects_a_published_restic_console_port_collision" {
  command = plan

  variables {
    rustfs_app_web_port       = 30301
    rustfs_app_web_published  = true
    rest_server_app_port      = 30301
  }

  expect_failures = [var.rest_server_app_enabled]
}

run "allows_a_restic_console_port_collision_when_unpublished" {
  command = plan

  variables {
    rustfs_app_web_port      = 30301
    rustfs_app_web_published = false
    rest_server_app_port     = 30301
  }
}

run "rejects_an_out_of_range_restic_port" {
  command = plan

  variables {
    rest_server_app_port = 70000
  }

  expect_failures = [var.rest_server_app_port]
}
