# Create the Proxmox VM base template

The VM golden build clones one base template, VM 9000, into a build guest.
This runbook creates that template from the qemu golden disk: bake it, check
it, upload it, register it, pin it, and apply it. Get owner approval before
node contact. The recipe references the template as `source_template_id` in
`packer/images/debian-13/clone/base.pkrvars.hcl`.

The build inherits the template's boot disk and boot order. The PVE source
owns the disk layout, and OpenTofu owns workload sizing. The recipe sets no
disk.

## Why the template carries the guest agent

Packer finds the build guest's IP through the qemu-guest-agent. Terraform's
`wait_for_ip` reads the same agent from the golden template. The qemu bake
installs the agent through the VM builder package list, so the template
carries it into every clone.

## Storage requirements

The upload copies the disk into the upload storage's `import` directory. The
upload storage must allow `import` content. Stock Proxmox VE storage doesn't
enable `import` by default.

The template's boot disk lands on the guest storage, which must allow
`images` content. `local` has no `images` by default. Check the content
types of both storages before you rely on them.

## Bake, check, upload, register, pin, apply

The chain is one build, one upload, one registration, one pin, and one
apply. Record the node, the upload storage, and the guest storage first.
In the commands, replace `NODE`, `BUILD_ID`, `IMPORT_STORAGE`, and the disk
path with your own values.

1. Bake the qemu disk:

   ```sh
   task packer:build RECIPE=debian-13/qemu/base
   ```

   The build writes the disk, its checksum file, and the manifest under
   `packer/builds/qemu/<build-id>/` and `packer/manifests/<build-id>/`.

2. Qualify the disk. The task runs `check-image` locally and writes
   `qualification.json` beside the manifest:

   ```sh
   task packer:qualify MANIFEST=packer/manifests/BUILD_ID/packer.json HOST=NODE
   ```

   Continue only if the task succeeds and the receipt records `pass`.

3. Upload the qualified disk to the node's import storage. The play hashes
   both sides, copies to a temporary name, and renames the file only when
   the digests agree. It doesn't replace an existing file. It writes
   `upload-receipt.json` beside the qualification with the node, storage,
   volume, and digest read on the node after the copy:

   ```sh
   task packer:upload IMAGE=/path/to/disk.qcow2 HOST=NODE STORAGE=IMPORT_STORAGE
   ```

4. Register the build. Register refuses another node, another storage, or a
   digest that differs from the qualified disk. Name the same import
   storage:

   ```sh
   task packer:register MANIFEST=packer/manifests/BUILD_ID/packer.json HOST=NODE STORAGE=IMPORT_STORAGE
   ```

5. Pin the version. The registry entry and the template entry join the
   repository in two pull requests, because `main` squashes each one into
   one commit:

   ```hcl
   image_pins = {
     debian-13-source = {
       image_id = "debian-13-base"
       builder  = "qemu"
       version  = "<version>"
     }
   }
   vm_templates = {
     debian-13-source = { id = 9000, image = "debian-13-source" }
   }
   ```

   The cloud-init account for the template drives lives in the git-ignored
   `jarvis.local.auto.tfvars`, as `vm_template_initialization`. A workload
   clone never uses it: each clone's builder writes its own account into the
   clone before the first boot.

   A changed pin doesn't change the existing template's boot disk: the
   provider reads `import_from` at creation only. The plan guard stays on.
   PVE deletion protection stays off. PVE copies the flag to its clones.
   A protected source blocks the build's failed-guest cleanup and the
   qualify run's throwaway guests. A new source version needs its own
   reviewed replacement procedure, not a routine apply.

6. Review the plan, then apply it. On a new state, the plan shows three
   additions: the source template, `terraform_data.assertions`, and
   `local_file.ansible_inventory`. The two local entries are bookkeeping.
   A state that already holds them can show only the template.
   The assertion resource turns a failed node fact into a plan error. The
   local file writes the generated Ansible inventory fragment. No other
   PVE resource may change. During a reinstall, keep the workload entries
   out of the root's tfvars until the workload plan.
   Their old pins name artifacts the node no longer holds, and the plan
   checks refuse them. [Reinstall a Proxmox VE node](reinstall-pve.md)
   orders this. Get owner approval, then apply. The apply creates
   template 9000 from the imported disk: stopped, with the guest agent
   and a cloud-init drive:

   ```sh
   task tf:jarvis-plan
   task tf:jarvis-apply -- -auto-approve
   ```

## Verify the result

`check-image` proves the disk boots in two local clones before the
upload. After the apply, build the clone: it clones template 9000, the
bake reaches the guest, and the result seals as the golden template.
This build is the clone's first release candidate, not a disposable
check. Qualify and register it, as
[Build and qualify golden images](build-base-image.md) describes. Don't
build it twice: the release gate refuses a version the registry already
holds.

```sh
task packer:build RECIPE=debian-13/clone/base HOST=NODE
```

The source template's boot disk is 32 GiB, the minimum size a workload
clone asks for. The recipe's `guest_disk_gib` must not exceed it: an import
can grow the disk, never shrink it.

## Replace the source template

A changed pin is an in-place change of `import_from`, never a replacement.
The provider reads `import_from` at creation only, and the plan guard
stays on. The clone keeps the old disk until you replace the template
deliberately.

1. Bake, check, upload, and register the new qemu version, as the chain
   above describes. The new disk sits in the import storage. The old
   template keeps its own disk.
2. Pin the new version in `image_pins`, in its own pull request, after
   the registry entry.
3. Lift the guard in a reviewed commit: set `prevent_destroy = false` on
   the `vm_template` module in `templates.tf`. The next plan reads the
   new value. The change needs no apply of its own. While the guard is
   on, OpenTofu refuses a replacement plan.
4. Plan with the replacement requested. The pin move alone plans an
   in-place change of `import_from` and no replacement, so `-replace`
   asks for it:

   ```sh
   task tf:jarvis-plan -- \
     '-replace=module.vm_template["debian-13-source"].proxmox_virtual_environment_vm.this'
   ```

   Keep the single quotes around the whole argument. If your root uses
   another map key, replace `debian-13-source` with that key. The plan must
   show exactly one replacement: the old template destroyed, the new one
   created from the imported disk. Every volume deletion must be the template's own. Stop on any other change.
5. Get owner approval, then apply with the same flag:

   ```sh
   task tf:jarvis-apply -- -auto-approve \
     '-replace=module.vm_template["debian-13-source"].proxmox_virtual_environment_vm.this'
   ```

   Existing clones keep running: the builder clones fully, so a clone
   doesn't depend on the source after creation.
6. Put the guard back in a second reviewed commit. With owner approval,
   plan again and verify there is no change.
7. Rebuild the clone from the new template, as its next release. The
   refresh routine in [Build and qualify golden images](build-base-image.md)
   links here.
