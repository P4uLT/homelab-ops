# Reinstall a Proxmox VE node

A reinstall erases the node's disks. Guests, templates, ISOs, local
archives, the host key, and the access objects are gone. The repository
keeps the configuration, the bucket keeps both states, and the private
files stay on the workstation. This runbook restores the node from them.
It links to the existing runbooks instead of repeating them.

Get owner approval before every step that contacts the node. Check mode
can change the node. Don't start the installer until you have the written
approval in item 7 and have verified both state copies in item 8.

## Before the reinstall

Record what the node holds while it's still readable:

1. Disks by serial number. `lsblk -o NAME,SERIAL,MODEL,SIZE` shows the
   disks and their serials. `pvs`, `vgs`, and `lvs` show the volume
   mapping. Record the mapping beside the storage roles. The installer
   writes to the disks this record names.
2. Storage roles. `pvesm status` and the PVE interface show each storage's
   content types. The golden chain needs `images` on the guest storage and
   `import` on the upload storage. See
   [Create the Proxmox VM base template](create-pve-vm-template.md).
3. Bridges. `cat /etc/network/interfaces` names the bridges and their
   VLANs. The installer writes its own network config, so the record is
   what you restore from.
4. Console access. The console or the management card must be reachable
   and tested: onboarding ends by closing password login. See
   [Add a Proxmox VE node](onboard-pve.md).
5. What lives only on the node: guests whose data has no backup elsewhere,
   templates, ISOs, and archives on local storage. Data on the NAS
   survives the reinstall.

Then make the node erasable:

6. Back up off-node every guest or file you keep, and restore one of them
   once, off-node. A backup nobody restored isn't evidence of a backup.
   [Where workload data lives](../workload-data.md) names where each kind
   of data lives.
7. Get the owner's written yes. It covers the exact list of losses: every
   guest and file the erase takes without a backup. It also covers the
   installer's target disks, by the serial numbers of item 1.
8. Both PVE states. Copy the encrypted access state,
   `bootstrap/pve/jarvis`, and workload state, `proxmox/jarvis`, from the
   bucket. The reinstall erases node resources, not their state records.
   Verify both copies before wiping the node. See the [bucket retention
   and recovery kit](../../terraform/BACKEND.md). The separate OVH
   bootstrap state isn't affected by a PVE reinstall.

## After the reinstall

1. Reinstall Proxmox VE on the approved disks, then reach the console.
2. Restore the bridges as recorded: compare `/etc/network/interfaces`
   with item 3 above, and restore every bridge and VLAN the record names.
   The image builds and the workloads need them.
3. Pin the new host key. The reinstall replaces the old key. Follow
   [Pin a host key](pin-host-keys.md), and add the node to `~/.ssh/config`
   as [SSH key and host-key practices](../ssh.md) describes.
4. Restore the node's logins: [Add a Proxmox VE node](onboard-pve.md)
   holds the steps. Follow its "Inventory and secrets", "SSH access",
   "Onboard the machine", and "Converge the node" sections, in that order.
   Convergence reaches the node as the admin account. On an erased node
   the admin login doesn't exist until onboarding creates it. Skip one
   step for now: "Prove the Terraform token" waits for the access
   bootstrap below. The token doesn't exist until then.
5. Recreate the storages, with the roles you recorded in item 2. Ansible
   declares only the storages that `pve_storages` lists. Set up the others
   by hand first, in the PVE interface:

   1. If the installer didn't create the guest storage, such as
      `local-lvm`, create it.
   2. Enable the `import` content type on the upload storage. Stock
      Proxmox VE doesn't enable it.
   3. Follow [Storages](onboard-pve.md#storages) for the storages that
      `pve_storages` lists.

   The golden chain needs `images` on the guest storage, `import` on the
   upload storage, `iso` where the ISO build downloads, and `vztmpl` on
   the archive storage.
6. Mint the access chain: [Bootstrap PVE access](bootstrap-pve-access.md).
   The node is clean, but the old access state still enumerates the
   erased access objects. Remove the erased addresses from the access
   root's state before its first plan, as
   [The states after the reinstall](#the-states-after-the-reinstall)
   describes. Then set `adopt_existing_access = false`, so the root
   creates the access objects instead of importing them. The runbook's
   token proof waits: the workload plan comes after the image rebuild.
7. Refill the private files that name the node's credentials.
   `terraform/proxmox/jarvis/jarvis.local.auto.tfvars` takes the minted
   token, as that runbook describes. Packer's access section below names
   the rest.
8. Stage the image sources. The release gate stats the LXC parent on the
   node. It doesn't download it. Copy the exact vendor parent basename
   from the recipe to the archive storage's `vztmpl` directory. Check its
   published digest first, as
   [Select inputs](build-base-image.md#3-select-inputs) describes. The
   ISO and the qemu cloud disk download at build time.
9. Rebuild the image chain. The node lost its templates and archives.
   Bump the qemu recipe version first. The registry still holds the
   pre-reinstall version, and the release gate refuses it. Follow
   [Create the Proxmox VM base template](create-pve-vm-template.md) in
   order. Bake, check, upload, and register the qemu disk. Commit its
   registry entry and pin it. Then review the plan and apply the source
   template alone, with owner approval, as its step 6 describes. The
   template plan is the workload root's first plan: remove the erased addresses from its state first, as
   [The states after the reinstall](#the-states-after-the-reinstall)
   describes. Keep the workload entries out of the root's tfvars until
   step 12. Do the same with each `vm_images` entry whose `url` download was
   erased: it would plan its own download. An entry whose file survived
   stays.
10. Build the clone from template 9000. It's the clone's first release
    candidate, not a disposable check: qualify and register it, as
    [Build and qualify golden images](build-base-image.md) describes.
    Don't build it twice. Then build the ISO the same way. The registry
    still holds the pre-reinstall versions, and the release gate refuses
    them. Each image takes its next version. A clone or ISO build also
    takes a `build_vmid` the registry doesn't give to another recipe.
    Build the LXC base, qualify it, and register it. Docker needs that
    registered digest. Then update the Docker recipe's parent to the
    qualified base archive, as
    [Build and qualify golden images](build-base-image.md) describes.
    Then build the docker image on that base, and qualify and register
    it.
11. Commit the registry. Every qualified build joins
    `packer/images/registry.json` in its own pull request, before the
    pull request that pins it. The registry only grows.
12. Pin the workload versions and plan the workloads. Move `image_pins`
    to the new versions in their own pull requests. The source template
    pin already landed at step 9. Move the workload entries and the
    `vm_images` entries of step 9 back into the root's tfvars. The state already holds template 9000 from step
    9's apply: keep that pin and state entry. For jarvis,
    `task tf:proxmox-jarvis-plan`. A second node has its own root and
    tasks. Read the plan before the apply: every workload and every
    erased download must reappear as a creation, and no other PVE resource
    may change. With separate
    approval, apply with `task tf:proxmox-jarvis-apply`. The root may
    also rewrite its generated Ansible inventory fragment.
13. Restore the guest data: the backups you took before the wipe go into
    the recreated workloads, and you compare them with the original.
    Check that each service works.

## Packer's access

Packer reaches the node with credentials from the private node file,
`packer/hosts/<node>.local.pkrvars.hcl`.
[Build and qualify golden images](build-base-image.md) describes its
inputs. A reinstall erases them on the node:

- The clone and ISO builders use the PVE API. The file carries the token
  in `pve_api_token_id` and `pve_api_token_secret`. The token ID takes
  the realm-qualified form `user@realm!tokenid`.
- The LXC builder and the Ansible runs of the release gate, `register`,
  and `qualify` use SSH. The file carries `pve_ssh_host` and
  `pve_ssh_user`. The login takes a key or an agent: set
  `pve_ssh_key_path` to an absolute path of a readable private key, or
  set `pve_ssh_agent_auth = true` for a loaded agent. The gate refuses a
  file that sets neither.
  [Select inputs](build-base-image.md#3-select-inputs) names the key's
  requirements.

Mint the token again with [Bootstrap PVE access](bootstrap-pve-access.md),
then refill the node file with that token and the SSH facts. OpenTofu and
Packer share it.

The builders call the PVE API to create or clone a VM and power it. They
read and write its configuration, convert it to a template, download the
ISO to storage, and type the boot command. The `Terraform_Provisioning`
role carries every privilege those calls need, `VM.Console` for the boot
command included. Read the token's effective rights on the node with
`pveum user token permissions <user> <token>`.

## The states after the reinstall

The reinstall doesn't touch the bucket: both states survive, and they
still enumerate the resources the wipe erased from the node. The state
isn't emptied: the erased addresses leave it, each one by its exact
address. A survivor keeps its state entry and its configuration. A plan
can't create a surviving resource twice, and staging away its
configuration would turn it into a destroy.

Resources stored off the node, such as a file on the NAS, can survive
the wipe. The local bookkeeping entries, `terraform_data.assertions` and
`local_file.ansible_inventory`, aren't PVE resources: they stay whatever
the node holds.

For each root, remove the erased addresses before its first rebuild
plan. The access root follows step 6 above. The workload root follows
step 9.

1. Pause every other plan and apply for the root.
2. Check the copy you took before the wipe. Copy the encrypted object from
   the bucket: `tofu state pull` prints the state in clear text, the token
   included. The bucket also keeps the old version for 90 days.
3. List what the state holds. The state commands read the initialized
   backend: run `task tf:init` for the root first. From the repository
   root, use Bash and a trusted `.env.tf`. The subshell keeps the
   credentials out of the parent shell. For the access root, use
   `terraform/bootstrap/pve/jarvis`.

   ```bash
   (
     set -a
     . ./.env.tf || exit 1
     set +a
     tofu -chdir=terraform/proxmox/jarvis state list
   )
   ```

4. Compare the list with the node and shared storage. Every PVE entry
   whose resource is gone is erased: step 5 removes it. An entry that
   survived, such as a file on the NAS, stays in the state and keeps its
   configuration. Stop if you can't explain an entry.
5. Get the owner's approval, then remove the erased entries by address.
   This writes the state and contacts no node. `prevent_destroy` doesn't
   block it. Preview with `-dry-run` first, then repeat without it:

   ```bash
   (
     set -a
     . ./.env.tf || exit 1
     set +a
     tofu -chdir=terraform/proxmox/jarvis state rm -dry-run \
       '<address>' '<address>'
   )
   ```

The next plan creates the removed entries from the configuration. Read
it before the apply. The copies you took before the wipe join the
recovery kit.
