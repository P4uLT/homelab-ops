---
name: guest-ids
description: Picks, checks, or changes the numeric ID (VMID) of a Proxmox VE guest, whether a VM, a container, or a template. Use when adding a VM or container to a tfvars file, when asked "which ID" a new guest takes, or when asked to renumber a guest or change its `id`. Doesn't cover the build guests and test clones that Packer and the release tasks number themselves.
---

# PVE guest IDs

Read [Proxmox VE guest IDs](../../../docs/pve-guest-ids.md) before you
propose a number. It holds the ranges. This skill holds the method, and
doesn't repeat them.

Then follow one path:

- **New guest:** [Pick an ID](#pick-an-id).
- **Existing guest:** [Change an ID](#change-an-id). It destroys the guest.

## Pick an ID

1. Pick the range from the guest's purpose: lasting, throwaway, or
   template. If the request doesn't say, ask. If the range is unassigned,
   ask the owner for its purpose.
2. Get the list of used IDs from the owner, or ask for approval to read it
   on the node. The repository can't give it: OpenTofu doesn't see guests
   created by hand, and the real IDs sit in a git-ignored
   `*.local.auto.tfvars` file. Don't open that file.
3. For a template, also read the spent IDs in
   [the Packer README](../../../packer/README.md).
4. Take the lowest free number. Skip the ID of a deleted guest while its
   backups exist.
5. Set the deletion guards beside `id`, at the top level of the workload
   entry. Inside a nested block such as `ipv4 = { }`, OpenTofu ignores them
   without a message.
   - Lasting guest: keep the defaults.
   - Throwaway container: `prevent_destroy = false`.
   - Throwaway VM: `prevent_destroy = false` and `protection = false`.

If step 2 gives no list, propose the number as unconfirmed. A clean plan
doesn't confirm it: most ranges are a convention that no check enforces.

## Change an ID

A new `id` replaces the guest. OpenTofu destroys the old one with its disks,
and the data is lost. Get owner approval before the plan, which reads the
node, and again before the apply.

- **Lasting guest:** keep the ID, even outside its range. Leave
  `prevent_destroy` on: it refuses the change on purpose. If the owner
  insists on a move, follow
  [Change a workload's image version](../../../docs/runbooks/change-workload-image-version.md).
- **Throwaway guest:**
  1. Pick the new ID with the steps above.
  2. Check the guards. If `protection` is on, follow
     [Workload deletion protection](../../../terraform/README.md#workload-deletion-protection)
     first.
  3. Change `id`, then plan.
  4. Compare the plan with the request. Stop if it destroys anything other
     than this guest and its disks.
  5. Report what the plan destroys, then ask for approval to apply.

## Answer format

For a change, open with what gets destroyed. Then give these four lines:

```text
ID: 8003
Range: throwaway guests. You plan to delete this VM after the trial.
Checked: the guest list you pasted. 8000 to 8002 are taken.
Not checked: backups of a deleted guest 8003.
```

In a committed file, use the placeholders of the `.example` template. A real
address, account, or secret there is a leak.
