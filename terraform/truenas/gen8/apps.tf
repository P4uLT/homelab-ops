locals {
  rustfs_app_wildcard_hosts = ["0.0.0.0"]
}

resource "truenas_docker_config" "gen8" {
  count = (var.rustfs_app_enabled || var.rest_server_app_enabled) ? 1 : 0
  pool  = "tank"
}

resource "truenas_catalog_config" "gen8" {
  count            = (var.rustfs_app_enabled || var.rest_server_app_enabled) ? 1 : 0
  preferred_trains = ["stable", "community"]

  depends_on = [truenas_docker_config.gen8]
}

resource "truenas_app" "rustfs" {
  count       = var.rustfs_app_enabled ? 1 : 0
  name        = "rustfs"
  catalog_app = "rustfs"
  train       = "community"
  version     = var.rustfs_app_version
  running     = true
  values = jsonencode({
    rustfs = {
      deployment_mode = "snsd"
      access_key      = var.rustfs_app_access_key
      secret_key      = var.rustfs_app_secret_key
    }
    network = {
      certificate_id = var.rustfs_app_certificate_id
      api_port = {
        bind_mode   = "published"
        port_number = var.rustfs_app_api_port
        host_ips    = local.rustfs_app_wildcard_hosts
      }
      web_port = merge(
        {
          bind_mode   = var.rustfs_app_web_published ? "published" : "exposed"
          port_number = var.rustfs_app_web_port
        },
        var.rustfs_app_web_published ? { host_ips = local.rustfs_app_wildcard_hosts } : {},
      )
    }
    run_as = { user = 568, group = 568 }
    storage = {
      data_disks = [{
        type             = "host_path"
        host_path_config = { path = "/mnt/${var.rustfs_app_dataset}" }
      }]
    }
  })

  depends_on = [truenas_catalog_config.gen8, module.dataset]
}

resource "truenas_app" "rest_server" {
  count       = var.rest_server_app_enabled ? 1 : 0
  name        = "restic-rest-server"
  catalog_app = "restic-rest-server"
  train       = "community"
  version     = var.rest_server_app_version
  running     = true
  values = jsonencode({
    rest_server = {
      no_auth       = false
      private_repos = true
      append_only   = var.rest_server_app_append_only
      users = [
        for username, password in var.rest_server_app_users : {
          username = username
          password = password
        }
      ]
    }
    network = {
      certificate_id = var.rest_server_app_certificate_id
      web_port = {
        bind_mode   = "published"
        port_number = var.rest_server_app_port
        host_ips    = ["0.0.0.0"]
      }
    }
    run_as = { user = 568, group = 568 }
    storage = {
      data = {
        type             = "host_path"
        host_path_config = { path = "/mnt/${var.rest_server_app_dataset}" }
      }
    }
  })

  depends_on = [truenas_catalog_config.gen8, module.dataset]
}
