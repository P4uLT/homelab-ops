# packer/

Packer templates and recipes for Debian 13 golden images. Three builders
run on a Proxmox VE node, and the `qemu` builder runs locally.

## Builders

| Builder | Starts from | Produces | Runs | Use when |
| --- | --- | --- | --- | --- |
| `lxc` | A parent container template | A container archive on the NAS | A PVE node | Building an LXC golden |
| `clone` | The base VM template, ID 9000 | A golden VM template | A PVE node | Building a VM golden by clone |
| `iso` | The pinned netinst ISO | A golden VM template | A PVE node | Building a VM golden by install |
| `qemu` | The dated Debian cloud disk | A versioned qcow2 disk and its `.sha256` | Locally | Building a disk without a PVE node |

## Layout

| Path | Content |
| --- | --- |
| `templates/proxmox-lxc/` | Plugin pin, source, typed inputs, provisioner, and native manifest |
| `templates/proxmox-clone/` | Same shape for the clone backend |
| `templates/proxmox-iso/` | Same shape for the ISO-boot VM template backend |
| `templates/qemu/` | Same shape for the local qemu backend |
| `templates/qemu-check/` | Plugin pin, two clone sources, and the Ansible provisioner for the named guest playbook |
| `images/<os>/distro.pkrvars.hcl` | Distro facts shared by every recipe |
| `images/<os>/iso/<product>.pkrvars.hcl` | Product identity, ISO source, boot resources, and Ansible target |
| `images/<os>/lxc/<product>.pkrvars.hcl` | Product identity, exact parent, resources, and Ansible target |
| `images/<os>/clone/<product>.pkrvars.hcl` | Product identity, clone source, resources, and Ansible target |
| `images/<os>/qemu/<product>.pkrvars.hcl` | Product identity, qemu resources, and Ansible target |
| `images/registry.json` | The build registry: released versions and their artifacts |
| `templates/shared/node.pkr.hcl` | Node variables, linked into each PVE template |
| `templates/shared/guest.pkr.hcl` | Build-guest hardware shared by the clone and ISO builders, linked into each |
| `templates/shared/image.pkr.hcl` | Image identity variables, linked into each build template |
| `hosts/<node>.pkrvars.hcl` | Public node facts: node, guest storage and bridge, archive storage and path, and ISO storage |
| `hosts/<node>.local.pkrvars.hcl` | Ignored SSH and API inputs, mode 600 |
| `manifests/<build-id>/packer.json` | Ignored native build manifest |
| `builds/qemu/<build-id>/` | Ignored local qemu build output |
| `builds/check/<uuid>/` | Ignored image-check and image-compare work directory: throwaway key, image hashes, and the two clone copies |

Packer loads one backend directory with explicit recipe and node variable files.
Recipe selectors omit `images/` and `.pkrvars.hcl`: `debian-13/lxc/base` selects
the base recipe.

The `proxmox-clone` backend builds the VM golden template: it clones a base
template, bakes it with Ansible, and seals the result as a template. A
workload VM starts from the pinned golden image. The VM golden flow below
walks the chain.
[VM image sources](../terraform/README.md#vm-image-sources) resolves the pin
and the other image forms.

## VM golden flow

| Step | Result |
| --- | --- |
| [Create the source template](../docs/runbooks/create-pve-vm-template.md) | Template 9000 imports the qualified qemu disk |
| [Build, qualify, and register the clone](../docs/runbooks/build-base-image.md) | Packer seals a versioned golden template. Two throwaway clones qualify it before its registry entry |
| [Pin the registered version](../docs/runbooks/build-base-image.md#7-register-pin-and-retain-releases) | The workload root resolves the version to the node's template ID |
| [Provision a VM workload](../docs/runbooks/provision-pve-vm.md) | OpenTofu clones that template |

The manifest records the release version and build ID. The registry maps
that version to its node artifact. The same qualification and registry
procedure also covers LXC archives and ISO-built VM templates.

## ISO and qemu bakes

The `iso` builder installs a PVE VM template from the Debian netinst ISO.
The image boots with both firmware types: Basic Input/Output System (BIOS)
and Unified Extensible Firmware Interface (UEFI). A preseed creates the two
boot partitions, then an ext4 root, with no swap. Root is physically last,
so a clone can grow it. The boot loader packages and the network setup,
netplan and systemd-networkd, are those of the Debian cloud image. The
installer uses HTTPS for the main Debian mirror.

The `qemu` builder starts from the dated, checksummed Debian cloud disk.
A temporary NoCloud seed creates the bake account. The seed drive never
enters the image. The build is local: no `HOST`, no node file, no API
token. Run it with `task packer:build RECIPE=debian-13/qemu/base`. It
writes a versioned qcow2 disk and its `.sha256` into
`builds/qemu/<build-id>/`.

Both bakes create the throwaway account `image-build` with a random
password. The guest receives only its hash. The build removes the account
before it publishes the image, and a failed removal fails the build. The
`version` value is a CalVer string recorded in the manifest.

The `iso` build has been proven with a local Quick Emulator (QEMU) guest
and on a PVE node. [When a build stalls](../docs/runbooks/build-base-image.md#when-a-build-stalls)
covers a stalled run.

## Image check

`task packer:check-image IMAGE=<absolute qcow2 path>` checks a finished
local disk. It copies the disk into two throwaway clones. One boots on a
`pc` machine with virtio in BIOS. The other boots on `q35` with virtio-scsi
in UEFI through Open Virtual Machine Firmware (OVMF). The check only reads
the `IMAGE` file and proves its checksum didn't change.

The OVMF paths differ by distribution. When a file is missing, `check-image`,
`compare-images`, and `task verify` fail, and name the `PKR_VAR_` environment
variable to set.

The assertions prove:

- The image carries a complete build record and its own account with sudo
- That account logs in over SSH, through a throwaway key added on the clone
- Each clone booted the firmware its template asked for, one BIOS and one UEFI
- cloud-init finishes cleanly and the root fills the resized disk
- The network comes up by DHCP and name resolution works
- No unit fails, and the bake account, its home, and its sudoers file are gone
- SSH refuses passwords, and `root` needs a key
- The clones get different machine IDs and SSH host keys

A clone can't show every leftover: its first boot rewrites the account
backups. So the `iso` and `qemu` bakes search `/etc`, `/var/log`, and
`/var/cache/debconf` for the bake account's name. A bake fails when a file
there still has it, or when the search can't read a file.

Known limit: the search reads files, not raw blocks. A deleted file leaves
its bytes in the free space of the disk, so traces of the bake account can
still be read there. The account no longer exists, and its password was random.

The run needs Kernel-based Virtual Machine (KVM) and about twice the
image size free under `packer/builds/check/`. The builder writes the
two clone copies into `clone-a/` and `clone-b/` under the run's work
directory. Task removes that directory after the run, on success or
on failure. It covers local disks: a PVE template still needs its own
qualification.

## Image compare

`task packer:compare-images A=<absolute qcow2> B=<absolute qcow2>` compares two
finished disks. It exits 0 only when both give the same machine. The owner
accepts no drift beyond the approved exception list in the playbook.
The list covers account and group numbers, certificate order,
`/etc/ld.so.cache`, the comments in `/etc/locale.gen`, and five inert
leftovers. Names, homes, shells, group members, password state, and sorted
active certificates still compare. So do the types, modes, and owners of
every entry under `/etc`, and whether an ID is root, system, or an exact
number from 1000 up. Each reason sits in a comment beside its rule. A new
exception needs owner approval.

Two build traces aren't compared: `/etc/.updated`, and the date, version,
build ID, and parent in `/etc/image-build-info`.

Each disk boots as `clone-a` with the same machine shape and seed settings.
The sides use separate work directories and throwaway keys. The guest
playbook reads thirteen sections, from packages to the `etc` tree. The
comparison play lists what only one side carries before it fails.

The run refuses before any boot when a disk is missing, relative, or not a
regular file. It also refuses when `A` and `B` are the same file. It needs
Kernel-based Virtual Machine (KVM) and about twice the image size free
under `packer/builds/check/`. Task removes that directory after the run,
on success or on failure.

## Image contract

| Recipe | Cores | Memory | Root filesystem | Compatibility container ID |
| --- | ---: | ---: | ---: | ---: |
| Base | 2 | 2048 MiB | 8 GiB | 9900 |
| Docker | 2 | 4096 MiB | 16 GiB | 9901 |

Both use unprivileged containers with nesting and keyctl.
The compatibility IDs don't establish container ownership.
Task combines a Coordinated Universal Time (UTC) timestamp with a version-4
Universally Unique Identifier (UUID) for each build ID. The build ID stays
out of the artifact name, so one version keeps one name:

```text
homelab-<image-id>-lxc_<version>_<arch>.tar.zst
```

PVE names container templates name_version_arch, so the version sits
between underscores. The release gate refuses an archive the node already
holds, and a failed candidate gets a new version, never the same one.

Recipes pin exact parent basenames and their digests. The base digest is
the sha512sum Proxmox publishes beside the archive. The docker digest
comes from the registry. Storage comes from the public
`hosts/<node>.pkrvars.hcl` file.
Changing a parent doesn't change the child product identity.

[Proxmox VE guest IDs](../docs/pve-guest-ids.md) lists every range. The
clone and ISO builds take their IDs from the template range, 9000 to 9099:
the build guest becomes the template. LXC build guests and test clones take
9900 to 9999.
The ISO recipe keeps VM id 9006: 9000 is the clone parent, 9001-9005 are
spent, and 9005 is the clone build slot. The ISO build disk and its
Cloud-Init drive land on the node's `local-lvm` storage, the template
default. The `qemu` recipe writes an 8 GiB qcow2 disk into its own
`builds/qemu/<build-id>` directory.
The native manifest carries thirteen keys, the same for every builder.
Seven describe the image: image ID, builder, OS ID, OS major, arch,
version, and build ID. Six describe the build: source image, source
checksum, artifact name, source revision, plugin source, and plugin
version. A value a builder doesn't have is an empty string.
The source image is the parent: the LXC parent archive, the ISO file, or
the cloud disk. The clone's parent is a template ID, not a file, so its
source image stays empty. Every build records its parent in the guest's
build record, `/etc/image-build-info`, beside the image, the version,
the build ID, and the date. The qualification checks that record: a
clone's parent must name a template ID.
The manifest doesn't verify checksums. The release gate checks the parent
digest against the file on the node before an LXC build.

The registry at `images/registry.json` records each released version with
its build ID, source revision, and artifacts. It starts empty. The release
gate reads it before every build.

The native Ansible provisioner uses the same builders inventory as
`task ansible:image`. It disables Packer's SSH proxy and uses
`community.proxmox.proxmox_pct_remote` through Paramiko and PVE `pct exec`.
Packer supplies the address, SSH user, key path, container ID, and image facts.
Each recipe selects an inventory host alias. Ansible defines group membership,
while Packer defines Docker's parent artifact.

The clone, ISO, and `qemu` bakes reach the guest over SSH through the Packer
relay. Their inventory hosts opt back in to privilege escalation, because the
SSH login lands as the bake account rather than root.

A new LXC product needs one recipe and one Ansible target. The shared HCL and
Taskfile don't enumerate products.

## Tasks

Local checks don't contact managed hosts:

```sh
task packer:fmt
task packer:fmt-check
task packer:init
task packer:validate
task packer:check-preseed
```

The first `task packer:init` needs network access to download pinned plugins.
Don't force a reinstall if you need to keep the working LXC replacement.
`task packer:init -- -force` replaces it with the official release, which
rejects `ssh_agent_auth`. See
[Override the installed plugin](../docs/runbooks/override-packer-plugin.md)
for the replacement and restore procedures.

`task packer:validate` needs the project's Ansible environment: every
template calls `ansible-playbook --version` from `ansible/.venv`. Run
`task ansible:deps` first. The build tasks install the environment and
the vendor roles themselves.

`check-preseed` finds malformed lines in the installer preseeds and names the
line, or the last line of a continued entry. It doesn't find a missing answer
or a wrong value, such as `boolean maybe`. It needs Docker, and network the
first time to pull `debian:trixie`, so `validate` and `task verify` don't run it.

The full proof order, including the finished-disk checks, is
[Test an image locally](../docs/runbooks/test-image-locally.md).

Builds require owner approval before contacting the selected PVE node:

```sh
task packer:build RECIPE=debian-13/lxc/base HOST=jarvis
task packer:build RECIPE=debian-13/clone/base HOST=jarvis
task packer:build RECIPE=debian-13/iso/base HOST=jarvis
task packer:build RECIPE=debian-13/qemu/base
task packer:build-all HOST=jarvis
```

For PVE builders, `HOST` selects the public and private node file pair.
The local `qemu` build takes no `HOST`. The release gate refuses an
already registered version or a `build_vmid` assigned to a different
release. For LXC, it also checks the parent digest and refuses an occupied
archive path. See
[Run an approved build](../docs/runbooks/build-base-image.md#5-run-an-approved-build)
for batch order, skip conditions, and how to select a newer Docker parent.

Arguments after `--` pass to `packer build` and require the same approval.
The public tasks run Ansible dependency setup before Packer.

## Current plugin limits

The required LXC plugin hasn't passed release-safety qualification. Before
any approved LXC build, review the
[plugin safety limits](../docs/runbooks/build-base-image.md#1-review-the-plugin-limits).

An LXC build also needs the replacement binary. The template sets
`ssh_agent_auth`, which the official `0.1.5` and `0.1.6` releases don't
carry, so the official release refuses the configuration.
[Override the installed plugin](../docs/runbooks/override-packer-plugin.md)
installs the replacement under the pinned version and restores the release.
The replacement isn't published yet: a fresh clone can't build LXC images
today. Clone, ISO, and qemu builds need no replacement.

Get approval for each build after reviewing these risks and existing container
identifiers and destination archives. Maintain hardening controls and Go tests
in the plugin project. Don't add a repository-specific Python or shell release framework.

Follow [Build and qualify the golden images](../docs/runbooks/build-base-image.md)
for the operating procedure and qualification requirements.
