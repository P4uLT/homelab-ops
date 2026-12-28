# Build and qualify the golden images

Get owner approval before node contact. Before building or validating LXC
recipes, check the [required plugin replacement](../../packer/README.md#current-plugin-limits).
The [Packer reference](../../packer/README.md) also covers layout and local checks.

## 1. Review the plugin limits

The release gate checks the LXC parent digest and destination before the
build. The plugin hasn't passed release-safety qualification. It doesn't
enforce all these controls:

- Verify the parent digest and protect those bytes until the builder consumes them.
- Refuse existing unowned containers, including concurrent claims.
  Restrict cleanup to resources created by this invocation.
- Select only the dump produced by this invocation.
- Reject unknown or changed SSH host keys on both connection paths.
- Publish a complete archive atomically on the actual NAS storage.
  Reject destination collisions without changing existing bytes.

Proceed only within the approved scope. Record the selected binary's path,
digest, and version with qualification evidence. A local binary reporting an
upstream version label isn't evidence of an upstream release.

The current Ansible image connection enables host-key auto-add for paramiko.
Preverify its key as described in [Pin a host key](pin-host-keys.md).
Plugin hardening and its Go tests remain separate work.

## 2. Approve the live scope

Get owner approval for each build and qualification scope.
Record the PVE node, scratch identifiers, storage, test network,
failure injection, and cleanup limits.
Exclude production workloads and retained archives.

The compatibility build identifiers are `9900` for base and `9901` for
Docker. They don't authorize container reuse.
On failure, stop and prove resource ownership before approved cleanup.
Don't resume an unowned container.

Before node contact, check the local play targets:

```sh
task ansible:playbook -- -i inventory/builders playbooks/image.yml --list-hosts --limit builder-lxc-base
task ansible:playbook -- -i inventory/builders playbooks/image.yml --list-hosts --limit builder-lxc-docker
```

Expect only `builder-lxc-base` or `builder-lxc-docker`, respectively.
The inventory needs the local age key. Don't log decrypted variables.
Use a pseudo-terminal if Ansible requires one.

## 3. Select inputs

1. Use the public `packer/hosts/<node>.pkrvars.hcl` for storage and bridge facts.
2. Create `packer/hosts/<node>.local.pkrvars.hcl`, mode 600.
   Keep its connection values private. Local qemu builds need neither node file.
3. For clone and ISO, set the API endpoint and token in the private node file.
   See [Packer's access](reinstall-pve.md#packers-access).
4. For LXC, supply `pve_ssh_host` and `pve_ssh_user`. Set an absolute
   `pve_ssh_key_path` to a readable private key, or load a key into the agent
   and set `pve_ssh_agent_auth = true`. The gate refuses a file that sets
   neither. A protected key or loaded agent must work on both qualified
   connection paths. A password-only plugin connection doesn't establish
   Ansible access.
5. For LXC base, stage the exact Debian 13 vendor parent basename from the
   recipe in the configured archive storage's `vztmpl` directory. Check it
   against the published vendor digest. The gate checks the staged file but
   doesn't download it. A checksum computed from an untrusted download alone
   doesn't establish trust.
6. For Docker, select an already qualified base archive and its retained
   digest. Keep the full parent basename, including its version.
7. For ISO, set `http_interface` if the build machine has more than one
   network. By default, the preseed URL names the first non-loopback address.
   That address can be unreachable from the node.

Keep LXC parents and outputs on the configured archive storage. Don't infer
a child product ID from its parent filename.

## 4. Check the local configuration

Choose the recipe version and ID as described in
[Run an approved build](#5-run-an-approved-build). Run `task verify`.
Review `git status --short` before building. Check the exact parent basename
in the recipe. A build can run from a dirty tree.

Don't add automatic `.auto.pkrvars.hcl` or `.auto.pkrvars.json` files to the
loaded Packer directories. Clear unintended `PKR_VAR_*` overrides.
Extra arguments after `--` reach `packer build`, so review them before use.

## 5. Run an approved build

Bump the recipe `version` first. The release gate refuses a version the
registry already holds, so a released version isn't rebuilt. A clone or
ISO release also needs a `build_vmid` the registry doesn't give to
another recipe. A rebuild after a wipe can't reuse the slot the old
release holds. Pick a free ID in 9000 to 9099 before
`task packer:validate`: the ID check runs there too.

Build one selected recipe:

```sh
task packer:build RECIPE=debian-13/lxc/base HOST=jarvis
```

During development, build every discovered recipe on one node:

```sh
task packer:build-all HOST=jarvis
```

`build-all` keeps the order LXC, then clone, then ISO. It skips a recipe
whose version the registry holds, and it says so. A released base would
otherwise block a new docker build. It also skips a docker recipe whose
parent digest it can't resolve: a base built in the same batch isn't
registered yet. Run `build-all` again once the base is registered. The
batch stops on the first failure.

Each recipe gets a new immutable build ID and private native manifest.
Extra arguments after `--` reach each `packer build` invocation. The release
gate refuses `-force` and any `-var-file`. An inline `-var` can only set the
guest hardware, `source_template_id`, `http_interface`, and the timeouts and
`qemu_*` settings the gate lists. To change anything else, such as `version`,
`build_vmid`, or the node's address, edit the recipe or the node file.

The parent comes from each selected recipe file. The batch command doesn't
change a later recipe's committed parent. Update `docker.pkrvars.hcl`
deliberately before Docker consumes a newer base. After an approved build,
retain `packer/manifests/<build-id>/packer.json`.

## When a build stalls

Don't wait for the SSH timeout. One minute after `Waiting for SSH`, look
at the guest. An install that works and an install stuck on a question
print the same line.

- Screen: open the guest's Console in the PVE interface. The question is
  written on it. Two identical screens over a minute: it's stuck.
- Disk growth: an install writes to the guest's disk within two minutes.
  On thin-provisioned storage, `lvs` reports a rising data percentage for
  the guest's volume. An unchanged volume twice, a minute apart: the
  install is stuck before partitioning.
- Traffic on the tap: the guest's frames cross its `tap<vmid>i0` device.
  Run `tcpdump -eni tap<vmid>i0` on the node and watch who talks. No
  frames from the guest: the problem is in the guest, a driver, a link,
  or an installer that gave up. DHCP requests without a reply: the bridge
  or the DHCP server. Replies, then nothing: check the address the
  preseed was served from. The node must reach it, as
  [Select inputs](#3-select-inputs) describes.

The ISO build hung once with no carrier on the guest's network card, and
passed when rerun. The cause isn't known. Before you rerun, look at the
node. An occupied guest ID takes the approved cleanup first. A finished
bake is a candidate to qualify, not a build to repeat. A free ID with no
artifact is a clean retry. Rerun before you debug deeper, and record
what you saw, with the time.

A local build stalls the same way.
[Test an image locally](test-image-locally.md) covers the guest's screen
and the disk there.

## 6. Qualify the candidate

Adopt the candidate only after all checks pass. Your SSH agent must hold a
key of the admin account. Run the qualification:

```sh
task packer:qualify MANIFEST=packer/manifests/BUILD_ID/packer.json HOST=jarvis
```

The play writes `qualification.json` beside the manifest. The result is
`fail` until the last check ends, and only then `pass`. It also records the
build ID, the digest or the template ID, and the installed Docker version.
The LXC, clone, and ISO receipts also name their node. Register refuses a
receipt from another node.

For qemu, the play runs `check-image` on this machine and compares the two
local clones' build records with the manifest before it passes. Qualifying
any other builder contacts the node and needs owner approval.

### The guest checks

For LXC, clone, and ISO, the play boots two throwaway guests from the
candidate. It logs in to each one over SSH with the admin key. The node
gives the host key, so the login trusts nothing else. The play requires:

- the image, version, build ID, and parent in `/etc/image-build-info`
- the distribution, its major version, and the architecture
- sudo without a password, and a locked root password
- one global IPv4 address with the dynamic flag, and name resolution
- a different machine ID and host key on each guest.

A clone has no source image in its manifest. The play only requires that its
parent is a template ID.

### The LXC checks

Before it boots a container, the play inspects the sealed archive. The
machine ID must be empty. The archive must hold no host key, private key,
root SSH file, package list, or Ansible or Packer leftover.

For the docker image, the play checks the server, `buildx`, `compose`, and
the `journald` logging driver. It doesn't start a container. Do that by hand
on a throwaway guest, with an owner-approved, preloaded image:

```sh
docker run --rm --pull=never --network none --memory 64m --cpus 0.25 "$TEST_IMAGE"
```

### The VM template checks

The template must be sealed, with the exact artifact name and an ID from
9000 to 9099. Each clone gets the admin account, a throwaway key, and DHCP
through cloud-init. The play logs in with that key too.

cloud-init must finish without an error. The play tolerates one warning,
which PVE causes.
[Check the cloud-init result](provision-pve-vm.md#check-the-cloud-init-result)
names the warning, the tolerance, and its limit.

### The cleanup

The play picks free IDs from 9902 to 9999 and prints them with a marker. It
removes a guest only when its own create succeeded and the description still
holds the marker. A guest that it can't remove fails the run and is named.

An interrupted run removes nothing. Compare the description with the printed
marker before you remove a guest by hand.

## 7. Register, pin, and retain releases

For qemu, follow
[Upload and register the disk](create-pve-vm-template.md#bake-check-upload-register-pin-apply).
Use the same node and import storage for both tasks. Registration requires
the upload receipt beside the qualification.

For LXC, clone, or ISO, register the qualified candidate on its recorded node:

```sh
task packer:register MANIFEST=packer/manifests/BUILD_ID/packer.json HOST=jarvis
```

Replace `BUILD_ID` with the build ID. The task reads the manifest and
qualification, then adds the artifact to `packer/images/registry.json`.

The registry only grows. Don't register a released version again. Submit
the registry entry and the pin in separate pull requests: `main` squashes
each pull request into one commit. Pin in `image_pins` in the committed
`images.auto.tfvars`. An LXC workload sets `image` to the pin label. A VM
workload references its catalogue label.

Before changing an existing workload's pin, follow
[Change a workload's image version](change-workload-image-version.md).
It covers backups, guards, replacement, rollback, and the qemu exception.

Retain N and N-1 for every builder. N-1 is the previous qualified release.
A rollback needs the previous artifact on the node. Failed builds and
failed qualifications don't change the pair. This procedure doesn't prune
archives. Copy evidence and archives to approved private durable storage.
An ignored workstation directory isn't a recovery copy.

Don't change or apply production pins during image qualification.

Image selection doesn't restore application data. Check application schema
compatibility separately.

## Refresh a source

No dependency bot watches the image sources: Dependabot covers the Python
packages in `ansible/` only. Refresh a pin when a new Debian point release
ships, or when a serious security fix changes the source.

The pins and their evidence:

| Pin | File | Evidence |
| --- | --- | --- |
| qemu cloud disk | `packer/images/debian-13/qemu/base.pkrvars.hcl` | The dated release on cloud.debian.org, and the SHA512SUMS file beside the disk |
| ISO | `packer/images/debian-13/iso/base.pkrvars.hcl` | The archive path on cdimage.debian.org, and the archive's SHA512SUMS |
| LXC parent | `packer/images/debian-13/lxc/base.pkrvars.hcl` | The vendor archive, and the sha512sum Proxmox publishes beside it |
| Packer plugins | `packer/templates/*/plugins.pkr.hcl` | The plugin releases |

The ISO pin takes the current point release at its versioned address,
`debian-cd/<version>/`. When the next release ships, that address answers
404: the same file sits under `cdimage/archive/<version>/`. A failed ISO
download is the sign to refresh. The build takes every update before it
seals the image, so a source one release behind changes the installer,
not the finished image.

The Docker recipe pins the base archive by basename. The release gate
looks up that archive's digest in the registry. See
[Current plugin limits](../../packer/README.md#current-plugin-limits) for the
LXC replacement binary.

Checks, in order:

1. `task packer:fmt-check` and `task packer:validate`.
2. Rebuild every image whose source changed, and the images that consume
   it. The qemu disk feeds template 9000. A new qemu version doesn't
   update an existing template. Replace it, as
   [Replace the source template](create-pve-vm-template.md#replace-the-source-template)
   describes, before the clone build consumes the new disk. The LXC base
   feeds the docker build. Qualify each rebuilt image. The node runs
   need owner approval.
3. `check-image` on the new qemu disk, and `task verify`.

Each rebuilt image takes its next version: the release gate refuses a
version the registry already holds. A clone or ISO rebuild also takes a
`build_vmid` the registry doesn't give to another recipe.

## Next steps

- [Provision an LXC workload](provision-pve-ct.md): explicit Terraform selection.
- [Add a Proxmox VE node](onboard-pve.md): node onboarding.
- [Override the installed plugin](override-packer-plugin.md): development validation only.
