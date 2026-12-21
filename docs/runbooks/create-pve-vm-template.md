# Create the Proxmox VM base template

The VM golden build clones one base template, VM 9000, into a build guest.
This runbook creates that template once from the Debian 13 cloud qcow2.
Get owner approval before node contact. The recipe references the template as
`clone_vm_id` in `packer/images/debian-13/vm/base.pkrvars.hcl`.

The build inherits the template's boot disk and boot order. The PVE source
owns the disk layout, and OpenTofu owns workload sizing. The recipe sets no
disk.

## Why the template carries the guest agent

Packer finds the build guest's IP through the qemu-guest-agent. Terraform's
`wait_for_ip` reads the same agent from the golden template. The generic
Debian cloud image ships without the agent, so the template must install it
before it becomes a clone source.

## Prepare the image and the node

1. Get owner approval. Record the node, the source datastore, the target
   storage, and the qcow2 path.
2. Confirm the source datastore carries `import` content. The example uses
   `local`. Stock Proxmox VE storage doesn't enable `import` by default.
3. Confirm the target storage carries `images` content. The example uses
   `local-lvm`. `qm disk import` succeeds only on a destination with that
   content.
4. Verify the publisher's checksum before you rely on the qcow2. A checksum
   from an untrusted download alone doesn't establish trust.
5. Confirm `packer/hosts/jarvis-vm.local.pkrvars.hcl` exists, mode 600, with
   the node address and API token facts. The build task refuses to run
   without it.

## Create the template

The exact `qm` syntax varies by Proxmox VE version. Verify each command
against the node before you run it. The template ID matches the recipe's
`clone_vm_id`. The storage names are examples. Choose the ones that match
your node.

1. Create VM 9000. The builder configures the build guest from the recipe, so
   the template's own shape need only cover what the builder doesn't set:

   ```sh
   qm create 9000 --name debian-13-vm-base --memory 2048 --cores 2 \
     --net0 virtio,bridge=vmbr0 --scsihw virtio-scsi-single \
     --agent enabled=1 --ostype l26 --serial0 socket --vga serial0
   ```

2. Import the qcow2 disk into the target storage:

   ```sh
   qm disk import 9000 /var/lib/vz/import/debian-13-generic-amd64.qcow2 local-lvm
   ```

3. Attach the imported disk as scsi0 and set the boot order. `qm disk
   import` prints the new volume as `unused0`:

   ```sh
   qm set 9000 --scsi0 <imported-volume-id> --boot order=scsi0
   ```

   The `<imported-volume-id>` is the complete volume reference, storage
   name included, exactly as `unused0` prints it.

4. Extend the disk if the bake needs more room. Run this step before
   templating. The size is absolute, and a `+` prefix adds to the current
   size:

   ```sh
   qm disk resize 9000 scsi0 <absolute-size>
   ```

   `qm disk resize` works on a non-template disk. It can't shrink a disk.

## Bootstrap the guest agent

The build clone inherits the template's cloud-init drive and needs it for its
first boot. Packer writes its ephemeral bake user and key into the clone's
cloud-init config before that boot. The template installs the guest agent
through a temporary user-data file, then drops the reference.

1. The user-data file needs a storage that carries `snippets` content. Check
   the current content types, then add `snippets` to the list. The option
   replaces the whole list, so keep the existing types:

   ```sh
   pvesm set local --content <existing-types>,snippets
   ```

2. Write the user-data file to `/var/lib/vz/snippets/9000-bootstrap.yaml`.
   The `local` storage maps to `/var/lib/vz`:

   ```yaml
   #cloud-config
   package_update: true
   packages:
     - qemu-guest-agent
   runcmd:
     - systemctl start qemu-guest-agent
   ```

   The unit is static, so the snippet starts the agent explicitly after
   installing it. Subsequent boots need no `systemctl enable`.

3. Attach the cloud-init drive on the images storage, the DHCP network
   config, and the bootstrap user-data:

   ```sh
   qm set 9000 --ide2 local-lvm:cloudinit --ipconfig0 ip=dhcp \
     --cicustom "user=local:snippets/9000-bootstrap.yaml"
   ```

4. Boot the VM once, then probe the agent. The ping proves the agent
   answers, not that every cloud-init stage finished:

   ```sh
   qm start 9000
   qm agent 9000 ping
   ```

   A silent run exits 0. Then verify the cloud-init state through the agent,
   which needs no SSH account:

   ```sh
   qm guest exec 9000 -- cloud-init status --wait
   ```

   Inspect the embedded guest `exitcode: 0` and `status: done`.

5. Shut the VM down gracefully and confirm the guest stopped. Then remove
   the custom data, keeping the cloud-init drive and the DHCP config:

   ```sh
   qm shutdown 9000 && qm wait 9000
   qm set 9000 --delete cicustom
   ```

   Generate the output config drive with `qm cloudinit update 9000` after
   clearing the reference.

6. Turn the VM into a template:

   ```sh
   qm template 9000
   ```

## Verify the result

Boot test a clone of the template, not the template. The template disk is
read-only, so PVE rejects a direct boot. Create a throwaway clone with an
unused ID, start it, and probe its guest agent:

```sh
qm clone 9000 <test-vmid> --name <test-name>
qm start <test-vmid>
qm agent <test-vmid> ping
```

Shut the clone down gracefully. Verify the test ID and name belong to the
disposable clone, then destroy it with `qm destroy <test-vmid>`.
Then build the golden image on the approved node:

```sh
task packer:build RECIPE=debian-13/vm/base HOST=jarvis-vm
```

The first VM build also confirms the relay and inventory handoff that the
offline checks can't prove. [Build and qualify the golden images](build-base-image.md)
covers the LXC flow. VM qualification has no runbook yet.
