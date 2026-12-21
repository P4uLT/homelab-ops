# Create the Proxmox VM base template

The VM golden build clones one base template, VM 9000, into a build guest.
This runbook creates that template once from the Debian 13 cloud qcow2.
Get owner approval before node contact. The recipe references the template as
`clone_vm_id` in `packer/images/debian-13/vm/base.pkrvars.hcl`.

## Why the template carries the guest agent

Packer finds the build guest's IP through the qemu-guest-agent. Terraform's
`wait_for_ip` reads the same agent from the golden template. The generic
Debian cloud image ships without the agent, so the template must install it
before it becomes a clone source.

## Prepare the image and the node

1. Get owner approval. Record the node, the target storage, and the qcow2
   source path.
2. Confirm the qcow2 sits on `local` storage with `import` content enabled.
   Stock Proxmox VE storage doesn't enable `import` by default.
3. Verify the publisher's checksum before you rely on the qcow2. A checksum
   from an untrusted download alone doesn't establish trust.
4. Confirm `packer/hosts/jarvis-vm.local.pkrvars.hcl` exists, mode 600, with
   the node address and API token facts. The build task refuses to run
   without it.

## Create the template

The exact `qm` syntax varies by Proxmox VE version. Verify each command
against the node before you run it.

1. Create VM 9000. The builder configures the build guest from the recipe, so
   the template's own shape need only cover what the builder doesn't set:

   ```sh
   qm create 9000 --name debian-13-vm-base --memory 2048 --cores 2 \
     --net0 virtio,bridge=vmbr0 --scsihw virtio-scsi-single \
     --agent enabled=1 --ostype l26 --serial0 socket --vga serial0
   ```

2. Import the qcow2 disk into the node's storage:

   ```sh
   qm importdisk 9000 /var/lib/vz/import/debian-13-generic-amd64.qcow2 local
   ```

3. Attach the imported disk. Use the volume that
   `qm importdisk` prints as `unused0`:

   ```sh
   qm set 9000 --scsi0 <storage>:<volume>
   ```

4. Install the guest agent before templating. Boot the VM once, install
   `qemu-guest-agent`, and confirm its udev rule is present. Verify the
   install method against the node's PVE version.

5. Convert the VM into a template:

   ```sh
   qm template 9000
   ```

## Verify the result

Confirm template 9000 exists and carries `qemu-guest-agent`. Then build the
golden image on the approved node:

```sh
task packer:build RECIPE=debian-13/vm/base HOST=jarvis-vm
```

The first VM build also confirms the relay and inventory handoff that the
offline checks can't prove. [Build and qualify the golden images](build-base-image.md)
covers the LXC flow. VM qualification has no runbook yet.
