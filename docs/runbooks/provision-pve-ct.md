# Provision an LXC workload with Terraform

`terraform/proxmox/jarvis/` creates LXC containers from Packer images on jarvis,
using the shared `terraform/proxmox/modules/lxc/` module.
Define workloads in the git-ignored tfvars `lxc_workloads` map.
`locals.tf` defines the node, storages, and bridge.
Each PVE server has a separate root and encrypted OVH S3 state.
See [Terraform state design](../../terraform/BACKEND.md).

Prerequisites:

- The golden images are in the node template storage. Build them first:
  [Build the golden images](build-base-image.md).
- `.env.tf` holds `TF_VAR_state_passphrase`, the `AWS_*` state backend keys,
  and `TF_VAR_bucket_name`.
- Owner approval before each plan or apply. Plans read the node, and applies change it.

## PVE API access

Create the role, group, `terraform-prov@pve` user, ACL, and API token through
`terraform/bootstrap/pve/jarvis/`. Follow [Bootstrap PVE access](bootstrap-pve-access.md).
Copy its `token_value` output. The provider uses the HTTPS API.

Then create `terraform/proxmox/jarvis/jarvis.local.auto.tfvars` from
`jarvis.local.auto.tfvars.example`, mode 600:

- `pve_endpoint`: the node address on your LAN, port 8006.
- `pve_api_token`: the full token value, `terraform-prov@pve!tf=<secret>`.

The example starts with empty maps. Copy one of its LXC cases over
`lxc_workloads`, then set the ID and the archive.

The root sets `insecure = true` for PVE's self-signed certificate.

## Apply the first container

Get owner approval before planning:

```sh
task tf:proxmox-jarvis-plan
```

Expect one container to add and no unrelated infrastructure change. After separate approval, apply:

```sh
task tf:proxmox-jarvis-apply -- -auto-approve
```

The apply clones the configured image, starts the container, and saves
state to the bucket. Check locking and image initialization:

- The apply takes the state lock with `use_lockfile`. OVH S3 supports conditional writes.
  If lock acquisition stalls, check for an active writer or a stale lock.
  Don't disable locking to bypass the failure. Get owner approval before clearing a confirmed stale lock.
- `image_finalize` requires an empty `/etc/machine-id` and no SSH host keys or
  apt lists in the sealed archive. At first boot, verify fresh machine IDs
  and host keys through [image qualification](build-base-image.md#the-lxc-checks).

## Check the container

Read `lxcs` in a private terminal. It contains sensitive addresses.
Plan and apply mask this output, as does unnamed output after sensitivity
metadata is saved. Network attributes in resource diffs aren't masked.
Named output, `-json`, and `-raw` can print plaintext. Keep them out of shared
logs and tracked files.

```sh
task tf:proxmox-jarvis-output -- -json lxcs
```

Each workload entry provides `ct_id` and `ct_ipv4`.
On the node, check Docker and image metadata. Pulling `hello-world` requires
outbound HTTPS from the container:

```sh
pct exec <ct_id> -- docker run --rm hello-world
pct exec <ct_id> -- cat /etc/image-build-info
```

The marker records the image name, version, and parent.
Review it explicitly because Ansible's preflight checks only file type, without
checking contents or provenance.

## The container joins the fleet

The image includes the admin account for SSH access.
Add new device keys to both inventories with `task sops:edit`, then rebuild
the image chain. Builders supply image keys, while servers supply manually
provisioned hosts. Previously built archives still trust their original keys.

The root generates `ansible/inventory/servers/iac.tf.<node>.yml` with the group,
hostname, container ID, and node, without an address. Git ignores this fragment,
since it lists your own guests. Ansible reads it from the disk.
For `tf-test`, the leaf is `grp_servers_immutable_lxc_tf_test` under
`grp_servers_immutable_lxc`: repeat the parent name and replace hyphens with
underscores.

The container needs no address of its own.
`community.proxmox.proxmox_pct_remote` opens SSH to the node and runs
`pct exec` there with root rights. The account on the node needs `sudo`
without a password. The connection is set once, in
`ansible/inventory/servers/group_vars/grp_servers_immutable_lxc/vars.yml`,
with the address and the account of the node. The plugin can't reach a VM.

`ansible/playbooks/servers/system/workload_preflight.yml` requires the node
and the container ID before connecting and a regular image marker before
system configuration. Apply the root: it writes the fragment, and the plan
shows the file before the apply. No secrets file carries a container address.

The admin account name comes from
`ansible/inventory/servers/group_vars/all/vars.yml`. A rename means editing that
file and the account in both inventories' secrets.

**Node console access.** Images don't include a shared password.
PVE shell mode doesn't require one. From the node:

```sh
pct enter <ct_id>
pct console --cmode shell <ct_id>
```

Run these from the PVE node's `Shell` tab.
Follow logs with `pct exec <ct_id> -- journalctl -u <unit> -f`.
A real login prompt requires a per-clone password, set with `pct set <ct_id> --password`.

Whether the container's Console tab honours the shell mode is untested here.

**Set a static address when the workload needs one.** Ansible reaches the
container through the node, so DHCP leases don't affect the connection.
Set an address in the workload's git-ignored tfvars when the workload itself
must keep one:

```hcl
lxc_workloads = {
  tf-test = {
    id       = 1000
    template = "NAS:vztmpl/<artifact>"
    ipv4     = { address = "<address>/<prefix>", gateway = "<gateway>" }
  }
}
```

Replace the address, prefix, and gateway placeholders with your network values.
Omit `ipv4`, or set it to `null`, to use DHCP.

A static address also makes `ct_ipv4` available at apply time.
With DHCP, it can remain null until the lease is reported, while the Docker
bridge can satisfy the provider's wait first.

**Review DHCP drift.** Refresh can show `dhcp` changing to the leased address.
Applying that diff pins the address. Declare a static address explicitly when intended.

Then converge the one host, with owner approval:

```sh
task ansible:site -- -l <host>
```

Clones join `grp_servers_immutable_lxc` under `grp_servers_immutable`. Containers
maintained in place use `grp_servers_mutable_lxc` instead. See
[Ansible populations](../../ansible/README.md#populations).
Mutable system plays don't target clones. Service groups remain independent.
The required marker path is `/etc/image-build-info`.

**Without SSH.** Use the node console commands above to enter the
container or read its service logs.

See [the Ansible shell](../../ansible/README.md) for workload policy and
[Add a Proxmox VE node](onboard-pve.md) for PVE inventory.

## Add a storage mount point

Use a storage-backed volume with this root's API token.
Host bind mounts need `root@pam` authentication without an API token.
Edit the workload entry in the git-ignored tfvars:

```hcl
mountpoints = [{
  volume = "local-lvm"
  path   = "/srv/data"
  size   = "10G"
  backup = true
}]
```

Sizes require a `K`, `M`, `G`, or `T` suffix. `disk` remains numeric, in gibibytes.
Replace existing unitless sizes with values that match the volume size.
Don't append `G` to a byte count.
Review the plan for replacement before applying a size change, with owner approval.
`backup = true` includes the volume in PVE backups. It doesn't create a backup.
The volume belongs to the container. A plan that replaces the container takes
the volume with it. [Change a workload's image version](change-workload-image-version.md)
covers the data steps.

## Destroy

Get owner approval before changing protection or deleting the workload.

Removing a guarded container follows the same procedure as a VM. See
[Workload deletion protection](../../terraform/README.md#workload-deletion-protection)
and target `module.workload["<entry>"]`. Keep the entry until the approved
destroy succeeds, then remove it from `lxc_workloads`.

The state defines resource ownership. A `terraform` tag alone doesn't import or delete a container.

Don't use a root-wide destroy to remove one container.
The root also manages optional VM workloads and downloaded VM images.
VM deletion guards block a root-wide destroy by default.
Removing a workload leaves its source image in place.
Removing a `vm_images` entry that pins a download URL deletes that downloaded image from Proxmox.

## Select a newer image

A workload sets either `template`, a full volume ID, or `image`, a pin
label that `image_pins` resolves on this node. To publish a new image,
follow [Build and qualify the golden images](build-base-image.md) through
registration. Before updating the workload or its pin, follow
[Change a workload's image version](change-workload-image-version.md)
for the backup, guards, plan, and apply. Submit the pin in a pull request
separate from the registry entry.

## A second PVE server

Create a root named after the server with a separate state key, access root
under `terraform/bootstrap/pve/`, and git-ignored tfvars.
Reuse `proxmox/modules/lxc/` and declare the new node's facts in `locals.tf`.

## Next steps

- [Add a Proxmox VE node](onboard-pve.md): the node this root targets.
- [Bootstrap the PVE access of the Terraform roots](bootstrap-pve-access.md):
  the token this root authenticates with.
- [Terraform state design](../../terraform/BACKEND.md): the bucket this root
  writes to.
