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
  rustfs_app_api_port       = 30292
  rustfs_app_web_port       = 30293
  rustfs_app_certificate_id = 202
  rustfs_app_access_key     = "mockadmin"
  rustfs_app_secret_key     = "mocksecret"
}

run "plans_the_gated_application" {
  command = plan

  variables {
    # An operator can leave the console enabled in local tfvars.
    rustfs_app_web_published = false
  }

  assert {
    condition = (
      truenas_docker_config.gen8[0].pool == "tank" &&
      toset(truenas_catalog_config.gen8[0].preferred_trains) == toset(["stable", "community"]) &&
      length(truenas_app.rustfs) == 1 &&
      truenas_app.rustfs[0].name == "rustfs" &&
      truenas_app.rustfs[0].catalog_app == "rustfs" &&
      truenas_app.rustfs[0].train == "community" &&
      truenas_app.rustfs[0].version == "1.1.47" &&
      issensitive(truenas_app.rustfs[0].values) &&
      truenas_app.rustfs[0].running
    )
    error_message = "The gate must install the pinned RustFS app with its Docker and catalog settings."
  }

  assert {
    condition = (
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).rustfs.deployment_mode == "snsd" &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).storage.data_disks[0].host_path_config.path == "/mnt/tank/rustfs" &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.api_port.port_number == 30292 &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.web_port.port_number == 30293 &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.certificate_id == 202 &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.api_port.bind_mode == "published" &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.api_port.host_ips[0] == "0.0.0.0" &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.web_port.bind_mode == "exposed" &&
      !can(jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.web_port.host_ips) &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).run_as.user == 568
    )
    error_message = "The app values must follow the chart contract: one host-path disk, a published API port, and an exposed WebUI."
  }
}

run "publishes_the_console_port_when_asked" {
  command = plan

  variables {
    rustfs_app_web_published = true
    rustfs_app_web_port      = 30294
  }

  assert {
    condition = (
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.web_port.bind_mode == "published" &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.web_port.port_number == 30294 &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.api_port.bind_mode == "published" &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.api_port.port_number == 30292 &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.api_port.host_ips == ["0.0.0.0"] &&
      jsondecode(nonsensitive(truenas_app.rustfs[0].values)).network.web_port.host_ips == ["0.0.0.0"]
    )
    error_message = "The publish flag must map the console port to a published bind with the wildcard host."
  }
}

run "plans_the_rest_server_application" {
  command = plan

  variables {
    datasets = {
      rustfs = { name = "tank/rustfs", share_type = "APPS" }
      restic = { name = "tank/mock-backups", share_type = "APPS" }
    }
    rest_server_app_enabled        = true
    rest_server_app_version        = "1.1.17"
    rest_server_app_dataset        = "tank/mock-backups"
    rest_server_app_port           = 30248
    rest_server_app_certificate_id = 303
    rest_server_app_append_only    = true
    rest_server_app_users          = { mockuser = "mockpassword" }
  }

  assert {
    condition = (
      length(truenas_app.rest_server) == 1 &&
      truenas_app.rest_server[0].name == "restic-rest-server" &&
      truenas_app.rest_server[0].catalog_app == "restic-rest-server" &&
      truenas_app.rest_server[0].train == "community" &&
      truenas_app.rest_server[0].version == "1.1.17" &&
      truenas_app.rest_server[0].running &&
      issensitive(truenas_app.rest_server[0].values)
    )
    error_message = "The Restic REST server must use the pinned community chart and keep its values sensitive."
  }

  assert {
    condition = (
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).rest_server.no_auth == false &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).rest_server.private_repos == true &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).rest_server.append_only == true &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).rest_server.users == [
        { username = "mockuser", password = "mockpassword" }
      ] &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).network.certificate_id == 303 &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).network.web_port.bind_mode == "published" &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).network.web_port.port_number == 30248 &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).network.web_port.host_ips == ["0.0.0.0"] &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).run_as.user == 568 &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).run_as.group == 568 &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).storage.data.type == "host_path" &&
      jsondecode(nonsensitive(truenas_app.rest_server[0].values)).storage.data.host_path_config.path == "/mnt/tank/mock-backups"
    )
    error_message = "The Restic chart values must enforce private Basic auth, use the selected certificate and port, and mount the selected dataset."
  }
}

run "enables_the_rest_server_alone" {
  command = plan

  variables {
    rustfs_app_enabled             = false
    rest_server_app_enabled        = true
    rest_server_app_version        = "1.1.17"
    rest_server_app_certificate_id = 303
    rest_server_app_users          = { mockuser = "mockpassword" }
  }

  assert {
    condition = (
      length(truenas_docker_config.gen8) == 1 &&
      truenas_docker_config.gen8[0].pool == "tank" &&
      length(truenas_catalog_config.gen8) == 1 &&
      toset(truenas_catalog_config.gen8[0].preferred_trains) == toset(["stable", "community"]) &&
      length(truenas_app.rustfs) == 0 &&
      length(truenas_app.rest_server) == 1
    )
    error_message = "The Restic gate alone must plan the shared Docker and catalog configuration and only the Restic app."
  }
}

run "disables_both_apps" {
  command = plan

  variables {
    rustfs_app_enabled      = false
    rest_server_app_enabled = false
  }

  assert {
    condition = (
      length(truenas_app.rustfs) == 0 &&
      length(truenas_app.rest_server) == 0 &&
      length(truenas_docker_config.gen8) == 0 &&
      length(truenas_catalog_config.gen8) == 0 &&
      module.dataset["rustfs"].name == "tank/rustfs" &&
      module.dataset["restic"].name == "tank/restic"
    )
    error_message = "Disabling both apps must remove their shared gates while preserving independent dataset management."
  }
}
