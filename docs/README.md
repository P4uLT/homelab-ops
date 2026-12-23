# Documentation

## Reference

- [Writing rules](writing.md): prose policy, checks, and sources.
- [SOPS and age procedures](sops.md): encryption, editing, and key recovery.
- [SSH key and host-key practices](ssh.md): key allocation and rotation.
- [OVH object storage conventions](object-storage.md): bucket classes and access boundaries.
- [OVH least privilege](ovh-least-privilege.md): bootstrap credentials and scoped alternatives.
- [Proxmox VE guest IDs](pve-guest-ids.md): what each ID range holds and how to pick one.
- [Where workload data lives](workload-data.md): choose storage by kind of data so a replacement keeps it.

## Runbooks

[Operational procedures](runbooks/README.md) cover servers, images, workloads,
and credentials, including [local Packer plugin overrides](runbooks/override-packer-plugin.md)
and [installing the Restic backup server](runbooks/truenas-install-restic-rest-server.md).

## Design

- [TLS for TrueNAS administration and applications](truenas-tls.md): understand DNS validation, private access, and certificate ownership.
- [TrueNAS dataset and share access](truenas-access.md): choose datasets,
  identities, and permissions before creating shares.

## Other documentation

- [Terraform state design](../terraform/BACKEND.md)
- [Repository layout and commands](../README.md)
- [Agent instructions](../AGENTS.md)
