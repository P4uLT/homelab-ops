---
name: guest-ids
description: Picks, checks, or changes the numeric ID (VMID) of a Proxmox VE guest, whether a VM, a container, or a template. Use when adding a VM or container to a tfvars file, when asked "which ID" a new guest takes, or when asked to renumber a guest or change its `id`. Doesn't cover the build guests and test clones that Packer and the release tasks number themselves.
---

# PVE guest IDs

- **In scope:** the numeric ID of a PVE guest in an OpenTofu root, and
  the deletion guards tied to it.
- **Out of scope:** build guests and test clones, which Packer and the
  release tasks number. Also guest names, addresses, and VLANs.

## Read the page first

The ranges live on
[Proxmox VE guest IDs](../../../docs/pve-guest-ids.md), and only there.
Read it before you propose a number. A copy here would drift, so this
skill carries the method alone.

## Pick an ID

1. Decide whether the guest is lasting or throwaway. That picks the
   range. If the request doesn't say, ask.
2. Take the lowest free number of that range. The repository isn't the
   list. OpenTofu doesn't see a guest it didn't create. The real IDs sit
   in a git-ignored `*.local.auto.tfvars` file you must not open. Say
   what you can't see, then ask the owner for the guest list, or for
   approval to read it on the node.
3. Don't invent a purpose for an unassigned range. Ask the owner.
4. Don't reuse the ID of a deleted guest while its backups exist. PVE
   files backups by ID.
5. A clean plan doesn't validate the ID. Most ranges are a convention
   that no check enforces.

## Deletion guards

`prevent_destroy` sits beside `id` in the workload entry. OpenTofu
ignores it inside a nested block such as `ipv4 = { }`, without a
message. A throwaway guest sets it to `false`, and a VM also sets
`protection = false`. A lasting guest keeps the defaults. See
[Workload deletion protection](../../../terraform/README.md#workload-deletion-protection).

## Changing an ID isn't an edit

Changing `id` replaces the guest. OpenTofu destroys the old one with its
disks, then creates a new one. The data is lost.

- Throwaway guest: change `id`, plan, and say what the plan destroys.
  The apply needs owner approval.
- Lasting guest: keep the ID, even outside its range. The default
  `prevent_destroy` refuses the change, on purpose. For a real move,
  follow
  [Change a workload's image version](../../../docs/runbooks/change-workload-image-version.md).

## The answer

State the ID, its range, and why the range fits. State what you checked
and what you couldn't see. For a change, open with what gets destroyed,
before the edit itself.

In a committed example, keep the placeholder style of the `.example`
template. A real address, account, or secret in a public file is a leak.
