# Runbooks

Get owner approval before host contact or changes to cloud resources.
Check mode can change a node.

## Servers

- [Add a Proxmox VE node](onboard-pve.md): inventory, access, storage, and images.
- [Reinstall a Proxmox VE node](reinstall-pve.md): restore a node from the repository after its disks are erased.
- [Pin a host key](pin-host-keys.md): verify the fingerprint before connecting.

## Terraform access and state

- [Bootstrap PVE access](bootstrap-pve-access.md): create the workload API token.
- [Bootstrap TrueNAS](bootstrap-truenas.md): create the pool and provisioning access.
- [Issue TrueNAS certificates with OVH DNS](truenas-acme-ovh.md): issue and renew certificates for administration and apps.
- [Share over NFS](truenas-share-nfs.md): serve a dataset to NFS clients.
- [Share over SMB](truenas-share-smb.md): serve a dataset to Windows clients.
- [Share over SMB and NFS](truenas-share-multiprotocol.md): serve one dataset to both.
- [Install the RustFS application](truenas-install-rustfs-app.md): run the NAS application and create its buckets.
- [Install the Restic backup server](truenas-install-restic-rest-server.md): install the backup endpoint and verify a restore.
- [Set dataset permissions](truenas-dataset-permissions.md): grant access through OpenTofu.
- [Diagnose TrueNAS share access](diagnose-truenas-share-access.md): check the identity, export, and ACL.
- [Serve an ISO library to Proxmox](truenas-proxmox-iso-library.md): read-only CIFS storage for VM images.
- [Store Home Assistant backups](truenas-home-assistant-backups.md): send backups over SMB.
- [Recover TrueNAS storage](recover-truenas-storage.md): adopt a pool or recreate a dataset.
- [Bootstrap the state backend](bootstrap-tf-backend.md): create the OVH S3 bucket and credentials.
- [Rotate the S3 credential](rotate-s3-credential.md): replace the backend key pair.
- [Move Terraform code or state](move-tf-state.md)
- [Recover Terraform state](recover-tf-state.md)

## Images and workloads

- [Test an image locally](test-image-locally.md): check a golden disk before node-side qualification.
- [Build and qualify golden images](build-base-image.md)
- [Create the Proxmox VM base template](create-pve-vm-template.md): prepare the clone builder's source template.
- [Provision an LXC workload](provision-pve-ct.md)
- [Provision a Proxmox VM from a disk image](provision-pve-vm.md)
- [Change a workload's image version](change-workload-image-version.md): protect data before replacing a workload.
- [Keep a Proxmox VM image outside Terraform management](retain-pve-vm-image.md)
- [Override the Packer plugin locally](override-packer-plugin.md): install a development binary and restore the pinned release, without node contact.

## Design

- [TrueNAS dataset and share access](../truenas-access.md)
- [Terraform state design](../../terraform/BACKEND.md)
- [OVH object storage conventions](../object-storage.md)
- [OVH least privilege](../ovh-least-privilege.md)
- [Where workload data lives](../workload-data.md)
