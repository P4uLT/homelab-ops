# Where workload data lives

A workload replacement takes the volumes and disks declared inside that
workload. Keep data that must survive outside the workload. Changing a qemu
pin doesn't update an existing VM's boot disk. For that case and planned
replacements, see the version-change runbook linked below.

Choose the storage by kind of data:

- A database, SQLite, or application state lives on a second block disk on
  the node. Something other than the workload owns that disk. Don't put this
  data on NFS or SMB.
- Files shared by several machines, media, and large files live on an NFS
  dataset, mounted inside a VM. A host bind mount for a container needs
  `root@pam`, not the API token.
- Files that people open from a computer live on SMB, on the same dataset if
  needed. Don't run a service from SMB.
- An application that speaks S3 uses a RustFS bucket.
- A restic backup is optional. A disk that survives a replacement isn't a
  backup.

## Related

- [Install the Restic backup server](runbooks/truenas-install-restic-rest-server.md)
- [Install the RustFS application](runbooks/truenas-install-rustfs-app.md)
- [Share over NFS](runbooks/truenas-share-nfs.md)
- [Share over SMB](runbooks/truenas-share-smb.md)
- [Change a workload's image version](runbooks/change-workload-image-version.md)
