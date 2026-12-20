# The jarvis root. One root per PVE server, named after it. It
# provisions LXC workloads, imported appliance VMs, and Linux VM clones.

terraform {
  # Exact pin, in step with the opentofu entry in mise.toml.
  required_version = "1.12.6"

  required_providers {
    # local_file writes the Ansible inventory fragment this root generates.
    local = {
      source  = "hashicorp/local"
      version = "2.9.1"
    }

    proxmox = {
      source  = "bpg/proxmox"
      version = "0.116.0"
    }
  }
}

provider "proxmox" {
  # The endpoint and the token come from the git-ignored
  # jarvis.local.auto.tfvars, which tofu loads itself.
  endpoint  = var.pve_endpoint
  api_token = var.pve_api_token

  # PVE ships a self-signed certificate.
  insecure = true

  dynamic "ssh" {
    for_each = var.pve_ssh_username == null ? [] : [var.pve_ssh_username]
    content {
      username = ssh.value
      agent    = true
    }
  }
}
