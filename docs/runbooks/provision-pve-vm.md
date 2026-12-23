# Provision a Proxmox VM from a disk image

OpenTofu creates the VM from a label in `vm_images`: a managed download,
an existing file, an external template, or a registered golden image.
The catalogue and workload maps live in the root's git-ignored tfvars.
Golden image versions live in the committed `images.auto.tfvars`. See
[VM image sources](../../terraform/README.md#vm-image-sources) and the
tfvars example in the workload root.

## Check the workload state

Get owner approval before contacting the node or the backend. Choose the
workload root for the target node and verify its backend key. If the node was
reinstalled, compare the existing state with the resources that survived.
[Reinstall a Proxmox VE node](reinstall-pve.md) orders the state work.
Preserve the old state and get approval before any state switch. See
[Move Terraform code or state](move-tf-state.md).

If OpenTofu already manages the source file, follow
[Keep a Proxmox VM image outside Terraform management](retain-pve-vm-image.md)
before switching the image reference. If the node lacks a workload token,
follow [Bootstrap PVE access](bootstrap-pve-access.md).

## Prepare the image and inputs

1. Confirm the target storage allows the content type the catalogue entry
   declares. Stock Proxmox VE storage doesn't enable `import` content by
   default. Enable it on the node before planning.
2. Add the image to `vm_images` in the git-ignored tfvars.
   - Template form: set `template_id` to an existing external template ID.
     Don't also set a file or download.
   - File form: `file_name`, `storage`, and `content_type`. The `import`
     type accepts generic cloud names such as `debian-13-generic-amd64.qcow2`.
     The `iso` type requires a versioned `<name>-<ver>.qcow2.img` name.
   - Download form: add `url` and `sha256` to the file fields. Set both or
     neither. A plain `.qcow2` URL goes into `import` content. A `.qcow2.xz`
     URL goes into `iso` content, and PVE decompresses it with `zst`.
   - Pinned form: the image comes from a golden build. Add the pin to
     `image_pins` and a `vm_images` entry with the same label. The entry
     carries capabilities only, `bios`, `cloud_init`, and `ansible`. The
     registry resolves the artifact, and a pinned entry refuses
     `file_name`, `url`, and `template_id`. Add the pin only after the
     build is qualified and registered. [Build and qualify golden
     images](build-base-image.md) describes the pin step.
3. Verify the publisher's checksum before you rely on a file-form image. The
   workload root checks the filename, not the file's checksum. A managed
   download verifies its own `sha256` pin when it arrives.
4. Add the workload to `vm_workloads` and reference the catalogue label in
   `image`. Choose an unused ID in the range that fits the guest: see
   [Proxmox VE guest IDs](../pve-guest-ids.md). Keep the workload map key stable after
   creation. Check that the target disk and firmware datastores and network
   bridge exist.
5. Give a cloud-init image an `initialization` block: a username, SSH public
   keys, and DHCP or a static IPv4 address. The username can't be `root`.
   Use the fleet account with key-only sudo access.
6. Set `ansible = true` on the catalogue entry when the guest joins the
   Ansible software layer. The root then writes the workload into the
   generated fleet inventory under `grp_servers_immutable_vm`, in a leaf
   named after the parent with hyphens replaced by underscores. Ansible
   reaches the VM over SSH as the `admin` account with the `fleet_account`
   role. The address is a secret: store it in the leaf's
   `secrets.sops.yaml`. The connection plugin that reaches containers
   through their node can't reach a VM.
7. Set `pve_ssh_username` and load a dedicated key into `ssh-agent` when a
   workload references a managed download or `iso` content. Keep the private
   key out of tfvars.
8. Keep existing workload declarations unchanged when adding a VM to an
   existing state. If you're replacing a service, verify its backup and any
   required recovery key outside the node before erasing its old disks.

Retired inputs fail the plan. The maps `vm_image_downloads`, `vm_image_files`,
and `vm_clones` trigger `Retired VM input maps aren't supported. Migrate image
maps to vm_images and vm_clones to vm_workloads before planning.`

## Review and apply

After approval and initialization, save a full plan from the workload root.
Set `ROOT` to its path, and set `PLAN` to an absolute path in a private
directory. Load the backend credentials as for the node's OpenTofu tasks.

```sh
tofu -chdir="$ROOT" plan -out="$PLAN"
```

The only Proxmox change should be creation of the intended VM. Stop if the plan
changes any other workload or destroys an image. Don't use targeting to hide
unrelated changes. After separate approval, apply that exact plan:

```sh
tofu -chdir="$ROOT" apply "$PLAN"
```

Check that the VM boots and the service is reachable. Keep the plan
outside Git and remove it after use. For an OS you maintain in the guest,
upgrade it there. For a golden-image workload, follow
[Change a workload's image version](change-workload-image-version.md).

A larger disk is an in-place update. The filesystem grows at the next reboot.

## Check the cloud-init result

A PVE template with a native `ciuser` writes the deprecated `user:` string
field into the cloud-init user-data. The guest warns, and `cloud-init status`
exits with code 2. Tolerate exit code 2 only for this exact warning:

`'user' of type string is deprecated in 22.2 and scheduled to be removed in 27.2. Use 'users' list instead.`

Any other warning fails the check. Stop and investigate before you continue.
Cloud-init 27.2 removes the field. When a guest upgrade reaches that release,
the tolerance breaks. Re-run the check after such an upgrade.

If the guest has no network or account and `cloud-init status` reports
`disabled-by-generator`, check whether it read its cloud-init drive.
The VM module uses `scsi30` because a Unified Extensible Firmware
Interface (UEFI) guest can't see the `ide0` drive. An existing guest can
keep the old drive while the plan shows no change. To recreate an affected
workload, first follow the data and approval steps in
[Change a workload's image version](change-workload-image-version.md).
To recreate the source template, follow
[Replace the source template](create-pve-vm-template.md#replace-the-source-template).
