# Change a workload's image version

A workload runs a golden image through its `image` pin or its `template`.
Moving it to a new version replaces the workload. Mount point volumes and
extra disks declared in the same workload go with it. They belong to the
workload, not to a durable store. Follow this runbook so the data survives
the replacement.

These steps cover LXC and VM workloads. The commands use the Jarvis root.
Use the target node's own root for another PVE server. Get owner approval
before each plan and apply. Plans read the node, and applies change it.

A VM workload pinned to a qemu image is the exception: the provider reads
`import_from` at creation only. Moving the pin may show an in-place change,
but the VM retains its old boot disk. For that VM, follow the backup and
guard steps below before the targeted destroy in
[Workload deletion protection](../../terraform/README.md#workload-deletion-protection).
After the destroy succeeds, keep or re-add the workload entry on the new
version. Get approval for a plan and apply that recreate only that guest.
Restore the data and re-enable the guards as described below.

## Check where the data lives

Read what the workload stores before you move it. Choose the storage by kind
of data first: [Where workload data lives](../workload-data.md).

A workload that follows that rule keeps its data outside the replacement. A
workload that doesn't needs the full procedure below.

## Back up the data

Back up the data you want to keep before you change the pin, with the tool
you choose. Restic is one option. The backup server runs on the NAS:
[Install the Restic backup server](truenas-install-restic-rest-server.md).

Keep the backup outside the workload. A disk that survives a replacement
isn't a backup.

## Lift the guards

OpenTofu rejects a replacement plan while `prevent_destroy` is on. Set it to
`false` in the workload entry, in the git-ignored tfvars:

```hcl
lxc_workloads = {
  tf-test = {
    id              = 1000
    template        = "NAS:vztmpl/<artifact>"
    prevent_destroy = false
  }
}
```

The next plan reads the new value. The guard change needs no apply of its
own.

An entry that enabled `protection` needs more: PVE blocks the deletion of a
protected workload. Disable it and apply before the replacement plan, as
[Workload deletion protection](../../terraform/README.md#workload-deletion-protection)
describes.

## Change the version and read the plan

Move the version in `image_pins`, or set a new `template`, in the same
entry. Then plan:

```sh
task tf:proxmox-jarvis-plan
```

Read the plan closely:

- The workload must be replaced, not changed in place.
- A qemu-pinned VM workload may show an in-place import change but no
  replacement: the pin move isn't an upgrade. Stop and follow the
  replacement procedure above.
- Every disk deletion must be one you expected. The plan names each volume.
- Stop if the plan shows any other change.

## Apply

Get owner approval, then apply:

```sh
task tf:proxmox-jarvis-apply
```

The apply recreates the workload from the new image.

## Restore and verify

Check that `/etc/image-build-info` reports the pinned version. For a VM,
read the file from its console or an approved SSH session. For an LXC
container, run this from the Proxmox node:

```sh
pct exec <ct_id> -- cat /etc/image-build-info
```

Restore the data you backed up, and compare it with the original.

## Put the guards back

Set `prevent_destroy = true` in the entry, and `protection = true` for a VM
workload. Plan and apply the change, with owner approval:

```sh
task tf:proxmox-jarvis-plan
task tf:proxmox-jarvis-apply
```

## Rollback

A rollback reverts the pin alone, then follows these steps. A qemu-pinned
VM workload is the exception: reverting its pin alone doesn't change the
boot image, so follow the replacement procedure. The node must still hold
the previous artifact: retain N and N-1, as
[Build and qualify the golden images](build-base-image.md) requires.
