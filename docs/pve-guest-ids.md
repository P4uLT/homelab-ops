# Proxmox VE guest IDs

Every VM, container, and template on a node has one numeric ID. The first
digit says what the guest is for: 1 is kept, 8 can be broken, 9 is an image.

## Ranges

| Range | Holds | Enforced by |
| --- | --- | --- |
| 100 to 999 | Guests created by hand, outside this repository | VM workloads refuse it. Don't use it for a container either. |
| 1000 to 1999 | Lasting workloads of the first PVE server | Convention |
| 2000 to 2999 | Lasting workloads of a second PVE server, if one comes | Convention |
| 3000 to 7999 | Not assigned. Decide a purpose here before the first use. | Convention |
| 8000 to 8999 | Throwaway guests: sandboxes, trials, Talos discovery VMs | Convention |
| 9000 to 9099 | VM templates: the clone source and the golden templates | OpenTofu, Packer, and the release tasks |
| 9100 to 9899 | Nothing. It keeps templates away from build guests. | Workloads and templates refuse it |
| 9900 to 9999 | LXC build guests and the clones that qualify an image | Packer and the release tasks |

OpenTofu accepts any workload ID up to 8999. The split between lasting and
throwaway guests is a rule for people: no check refuses an ID in the wrong
range.

## Pick an ID

1. Decide whether you'd restore the guest after losing it. If you would, it's
   a lasting guest. If not, it's a throwaway one.
2. Take the lowest free number of the range. Check the node, not only the
   tfvars: OpenTofu doesn't see a guest it didn't create. The apply fails on a
   taken ID.
3. Don't reuse the ID of a deleted guest while its backups exist. Proxmox VE
   files backups by ID, so two guests would share one history.

A throwaway guest sets `prevent_destroy = false`, and a VM also sets
`protection = false`. A lasting guest keeps the defaults. See
[Workload deletion protection](../terraform/README.md#workload-deletion-protection).

## What the ID doesn't say

- **VM or container:** Proxmox VE shows the type beside the ID.
- **Address or VLAN:** both can change while the guest stays the same.
- **Service:** the name carries it.

## Change an ID

A guest keeps its ID for life. Treat a new ID as a new guest: expect the plan
to destroy the old one with its disks, then create an empty one.

- For a throwaway guest, change `id`, read the plan, and apply it.
- For a lasting guest, leave the ID alone, even in the wrong range. If you
  must move it, follow
  [Change a workload's image version](runbooks/change-workload-image-version.md)
  for the backup, the guards, and the restore.

## Add a PVE server

Give each server its own thousand for lasting workloads. Backups from two
servers can then share one datastore without mixing their guests. Templates and
build guests keep the 9000 ranges on every server, since they're rebuilt rather
than backed up.

## Optional: guide the web interface

Proxmox VE proposes the lowest free ID from 100 when you create a guest by
hand. To propose a throwaway ID instead, set the range on the node. This
changes the node, so get owner approval first:

```sh
pvesh set /cluster/options --next-id lower=8000,upper=9000
```

The upper bound is exclusive. The setting changes what the interface proposes.
It doesn't refuse another number unless `enforce=1` is added. Don't add it:
OpenTofu and Packer need IDs outside this range.

## Sources

- [Proxmox VE `datacenter.cfg`](https://pve.proxmox.com/pve-docs/datacenter.cfg.5.html): the `next-id` option.
- [Choosing an ID range](https://provibr.com/blog/choosing-a-vmid-range-on-proxmox): templates outside the workload range, no reuse of an ID.
- [One homelab's numbering scheme](https://github.com/dryvist/tofu-proxmox/blob/develop/docs/INFRASTRUCTURE_NUMBERING.md): the same template range, and a denser code this repository doesn't need.
