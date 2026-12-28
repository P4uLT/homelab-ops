# ansible/

Ansible configuration with separate entry points and inventories for server
maintenance, image builds, and machine onboarding.

## Layout

| Path | Purpose |
| --- | --- |
| `config/` | `ansible.cfg`, symlinked at `ansible/` for auto-discovery, plus logs and retry files |
| `requirements.yml` | Role and collection pins for Galaxy |
| `inventory/servers/` | Managed machines. `groups.yml` defines the tree and `hosts.yml` defines membership. Workload roots generate inventory fragments for Terraform-created LXC containers and VM workloads with the `ansible` capability |
| `inventory/builders/` | Packer build targets, one inventory alias per image |
| `inventory/controller.yml` | The machine that runs Ansible, without secrets. The image tasks use it with the project's Python |
| `inventory/*/group_vars/` | Variables beside each inventory. Each group directory contains `vars.yml`, `secrets.sops.yaml`, or both |
| `playbooks/site.yml` | Server [layers](#layers), in order: `servers/system/`, then `servers/services/` |
| `playbooks/image.yml` | Image build chain: `image/base.yml`, `image/services/<name>.yml`, and `image/stacks/<name>.yml` |
| `playbooks/onboard.yml` | Removal of the enterprise repositories of a Proxmox node, one-time account creation, access verification, and password-login closure |
| `playbooks/verify.yml` | Local checks: the shell directories, and one [population](#populations) per host |
| `playbooks/oper/image_check.yml` | Image check plays: assert one clone per Packer call, compare the two clones after the run |
| `playbooks/oper/image_compare.yml` | Image compare plays: read one side per Packer call, compare the two sides after the run |
| `roles/`, `collections/` | Tracked `local/` content and pinned, ignored `vendors/` content. Collection vendor markers remain tracked |
| `plugins/` | Local filters, lookups, callbacks, and modules |
| `vars/` | Explicitly loaded variable files, empty |

Group names use `grp_<scope>_<specifics>`: `grp_servers_*` for maintenance
populations, `grp_image_builders_*` for builders, and `grp_services_*` for services.
The fleet is every machine Ansible manages, containers and VMs included.
Keep the entry points separate. Image builds seal containers, and onboarding
sets `ansible_user` for a temporary connection identity.

## Roles and parameters

Playbooks select and order roles. Reuse a suitable role before adding a
parallel task or an installation-specific wrapper.

| Role | Contract |
| --- | --- |
| [apt](roles/local/apt/README.md) | Local adoption of WeAreInteractive's Advanced Package Tool (APT) role. Inventory selects packages and upgrades. The base image play refreshes the index before it calls the role |
| [admin_account](roles/local/admin_account/README.md) | Install `sudo` with upgrades off, then pass a nonempty `admin_account_users` list to `robertdebock.users`. Callers bind their inventory's `admin_users` |
| [image_bootstrap](roles/local/image_bootstrap/README.md) | Install the module interpreter and verify the build-container identity |
| [image_finalize](roles/local/image_finalize/README.md) | Seal the image after provisioning |
| [sshd](roles/local/sshd/tasks/main.yml) | Write the SSH login policy that servers and images share, and assert what `sshd` resolves. It never reloads the service: the onboarding play does. Image builds set `sshd_restore_package_config: true` |
| [systemd](roles/local/systemd/README.md) | Manage existing services from `systemd_services`, without creating units or installing dependencies. Privilege escalation belongs to the caller |

The [provenance record](roles/local/apt/UPSTREAM.md) specifies its source
and local changes. Server calls use the default cache lifetime.
Population packages belong in inventory `group_vars`. The base-image group
selects `curl`, `ca-certificates`, and `unattended-upgrades`. Debian LXC
hosts select `curl` and `ca-certificates`.

The base image play installs certificate roots before it switches APT to
HTTPS. It sets Debian sources and `C.UTF-8` for LXC and VM images. Server
package policy stays separate.

Docker and Proxmox use their vendor role interfaces and repository setup.

The static `container_service_units` lists in `grp_servers_mutable_lxc` and
`grp_image_builders_base` bind to `systemd_services` at the call site.
They stop and disable `systemd-networkd-wait-online.service` when present,
without masking it. Omitted actions leave existing settings unchanged.

## Populations

A population says how a machine changes. Each host belongs to exactly one.

| Population | How it changes | Machine types |
| --- | --- | --- |
| `grp_servers_mutable` | Maintained in place. Ansible changes the running system | `grp_servers_mutable_lxc`, `grp_servers_proxmox` |
| `grp_servers_immutable` | Rebuilt from an image. Change the image, then replace the machine | `grp_servers_immutable_lxc`, `grp_servers_immutable_vm` |

Two changes still reach a running immutable workload: automatic Debian security
updates, and the services it opts into.

When a machine type exists in both populations, its group name says which one.
`grp_servers_mutable_lxc` and `grp_servers_immutable_lxc` both hold containers.
A type with one population keeps the short name, as in `grp_servers_proxmox`.

`task ansible:run` fails when a host is in neither population, or in both.
Without this check, system plays would skip a host in neither population, and
nothing would report it. To fix the failure:

- For a machine set up by hand, put its leaf group under one population in
  `inventory/servers/groups.yml`.
- For a Terraform workload, apply its root again, with owner approval, to write
  the inventory fragment.

The machine types differ in how Ansible reaches and configures them:

- **Image-derived workloads:** Terraform clones a Packer image and generates
  one leaf per workload under its system type group. Containers sit in
  `grp_servers_immutable_lxc`, VMs in `grp_servers_immutable_vm`. A container
  joins through its node. `community.proxmox.proxmox_pct_remote` reaches the
  node over SSH with root rights through sudo and runs `pct exec` inside the
  container, so the container needs no address of its own. The plugin can't
  reach a VM. A VM keeps SSH and stores its address in the leaf's encrypted
  variables. The image defines the OS baseline. Rebuild to change it instead
  of upgrading the OS in place. Follow [Provision an LXC workload](../docs/runbooks/provision-pve-ct.md).
- **Mutable servers:** Debian LXC hosts use `grp_servers_mutable_lxc_debian` for
  package policy. Proxmox nodes don't join that group.
- **Manual Debian LXC:** use a leaf such as `grp_servers_mutable_lxc_<host>`
  under `grp_servers_mutable_lxc_debian`.

Running workloads from these images install Debian security updates
automatically. For other updates, including ordinary Debian fixes and
Docker, rebuild the image. Each build installs all available updates before
sealing. Don't perform major upgrades in place.

The image disables cloud-init package installation and upgrades on first
boot. The `packages:` and `package_upgrade` user-data settings don't run.

Debian doesn't reboot a VM automatically after a security update. A new
kernel takes effect at reboot. Compare the running kernel (`uname -r`)
with the installed kernel packages (`dpkg -l 'linux-image-*'`). Containers
use the Proxmox node's kernel and don't need a separate reboot to load it.

Group names must be unique within an inventory. Packer defines artifact
inheritance across separate builder and server inventories, without Ansible
group inheritance.

Before system configuration, `playbooks/servers/system/workload_preflight.yml`
checks each workload. A VM needs an explicit, nonblank address, stored in the
leaf's encrypted variables. A container needs a `proxmox_node` that exists in
the inventory and a `proxmox_vmid`. The generated fragment carries both. Both
need a regular image marker file. Preflight validates file type only, without
marker contents or image provenance.

Onboard a raw machine with `task ansible:onboard HOST=<node> IDENTITY=<raw>`.
Convergence requires `HOST`, as in `task ansible:converge HOST=jarvis` or
`task ansible:converge-check HOST=jarvis`.
Use `HOST=grp_servers_proxmox` only for an intended group-wide run.

## Layers

`playbooks/site.yml` runs the layers in order. Each layer has an `all.yml` router
and one file per topic. Keep a single-command check in one file.

A host that fails in one play takes no part in the next ones. When every host of
a play fails, the whole run stops, and the later plays reach no host. To run one
topic alone, pass its file to `task ansible:playbook`.

| Layer | Content | Target |
| --- | --- | --- |
| `system` | The platform of the host | A population or machine type group |
| `services` | A capability the host adds | An opt-in `grp_services_*` group |

To place a play, ask who receives it:

- Every host of a population or machine type needs it: use `system`, and target
  that group.
- Each host chooses it: use `services`, and target a `grp_services_*` group.

The Proxmox convergence sits in `servers/system/`, because every node receives
it. `site.yml` doesn't run it: a node converges only when you name it, with
`task ansible:converge HOST=<node>`. A failed convergence can't stop the other
plays of `site.yml`. The nodes still receive the admin account from `site.yml`.

Accounts follow the same split:

- `servers/system/admin_account.yml` manages the admin account, which people and
  Ansible log in with, on mutable hosts. `admin_users` declares it, with `sudo`
  rights and a key. Immutable workloads get the account from their image.
- A service account belongs to the play that installs the service. Use the one
  its package or role creates before you add another. Keep it out of
  `admin_users`.

## Services

Service membership is opt-in and independent of maintenance populations.
`grp_services_docker` selects runtime Docker recipients. The runtime play is
`servers/services/docker.yml`, and the image play is `image/services/docker.yml`.
Both use the same vendor role, and one policy file serves both sides: the
builders `grp_services_docker` group directory is a relative link to
`servers/group_vars/grp_services_docker`. Adding a service means one role, one
play per side, and one linked policy. A linked group never holds a SOPS file:
the link would load it in every build.

In builders, every VM builder joins `grp_image_builders_vm` next to its image
group. Its `ansible_group_priority` makes it win over the image group.

The VM baseline sets the Debian cloud runtime packages, serial console,
and root mount options. It boots the required kernel before
it purges old kernels. The seal resets cloud-init state and leaves no build
hostname on disk. LXC images don't run these VM plays.

In builders, `builder-lxc-docker` joins `grp_services_docker` for policy.
`grp_image_builders_docker` and Packer's host limit select its recipe.
The Docker call refreshes the apt index from the sealed parent before
installing Debian dependencies. Packer selects its parent artifact.

Talos nodes don't use Ansible or SSH.

## Verify

```console
task ansible:verify
```

This runs `uv sync`, Galaxy installation, syntax checks, `ansible-lint`, the
SOPS canary, and `verify.yml`. Syntax checks cover every entry point,
the image one with its builders inventory. The verification playbook uses
`inventory/servers` on localhost without connection credentials.
The canary requires the age key. Without it, inventory loading fails. The same
playbook fails when a Proxmox VE node has no address, login, or storages.

After an inventory change, `task ansible:run` runs `verify.yml` alone. It checks
that each host has one [population](#populations).

`task verify` also checks docs, Terraform, and Packer without managed-host contact.

Local checks don't apply packages or services to managed machines.
Get approval before verifying live behavior and idempotence. Apply the role
on its target, then repeat it and expect `changed=0`.
