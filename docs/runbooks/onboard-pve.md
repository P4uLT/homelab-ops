# Add a Proxmox VE node

Keep addresses and credentials in SOPS-encrypted group variables. See
[SOPS and age procedures](../sops.md) for the encryption itself.

Get owner approval before host contact, including SSH scans, convergence,
onboarding, storage changes, and builds. Check mode can also change the node.

## Inventory and secrets

1. Add `grp_servers_proxmox_<node>` under `grp_servers_proxmox` in
   `ansible/inventory/servers/groups.yml`, then add the hostname to
   `hosts.yml`.
2. Store `ansible_host` in the node group's `secrets.sops.yaml` file.
   The account comes from `group_vars/all`, and its `sudo` takes no
   password.
3. Store the shared PVE host-plane variables (the storages) in
   `ansible/inventory/servers/group_vars/grp_servers_proxmox/secrets.sops.yaml`.
4. Run `task ansible:run`. It contacts no managed host, and fails when a host
   isn't in exactly one [population](../../ansible/README.md#populations).
5. Run `task ansible:canary`. It contacts no managed host, and fails when a PVE
   node has no address, login, or storages.

## SSH access

1. Add the node to `~/.ssh/config`. Use `StrictHostKeyChecking accept-new` and
   the automation key. The block pattern is in
   [SSH key and host-key practices](../ssh.md). The key must be reachable by
   SSH: loaded in the agent, or named by an `IdentityFile` for the node's
   address.
2. Follow [Pin a host key](pin-host-keys.md) for the console comparison
   and pin. If this node was reinstalled, use its replacement-key
   procedure.
3. Give the initial account your public key. A fresh Proxmox VE accepts the
   root password chosen at install:

   ```sh
   ssh-copy-id root@NODE
   ssh -o PasswordAuthentication=no root@NODE true
   ```

   The second command must succeed without a password. Onboarding needs that
   key, and closes password login at its end.

In the commands of this page, replace `NODE` with the inventory name.

## Onboard the machine

Onboarding creates the admin account using the node's initial login identity.
It verifies access and privilege escalation before disabling password login.
This requires owner approval.

1. Check the console. A node needs the PVE console or a management card,
   reachable and tested: the run ends by closing password login.
2. Configure image-build access before disabling password login. The
   login takes a key or a loaded agent:
   [Select inputs](build-base-image.md#3-select-inputs) names the
   prerequisite for `packer/hosts/<node>.local.pkrvars.hcl`.
3. Onboard with the initial login identity:

   ```sh
   task ansible:onboard HOST=NODE IDENTITY=root
   ```

   The run disables password login only after the account and escalation checks pass.
   Onboarding removes the enterprise repositories. A node with a
   subscription isn't supported.
4. Check the admin account:

   ```sh
   task ansible:playbook -- playbooks/servers/system/admin_account.yml -l NODE
   ```

   Expect `changed=0`, which says the account was already complete.

Onboarding doesn't store the initial identity.
`ansible_user` in `ansible/inventory/servers/group_vars/all/vars.yml` remains
the admin account. Root key access remains available for cluster operations.

## Converge the node

Convergence reaches the node as the admin account. On a raw or erased
node, run "Onboard the machine" above first. The admin login doesn't exist
until onboarding creates it. On a node that already holds the admin account,
the order doesn't matter.

The first convergence upgrades the whole node, because it adds a
repository.

1. Run the local checks: `task verify`.
2. Skip the preview on a new node: check mode can't install
   `python3-debian`, and the next task needs it. On a node that has
   already converged, preview the changes with
   `task ansible:converge-check HOST=NODE`. Set
   `HOST=grp_servers_proxmox` only when you intend to target every PVE
   node.
3. Converge without storages:

   ```sh
   echo 'pve_storages: []' > /tmp/skip-storages.yml
   task ansible:converge HOST=NODE -- -e @/tmp/skip-storages.yml
   ```

   Use the file form. The shell layers turn inline `-e "pve_storages=[]"` into
   the string `[]`, which breaks the role.

   The Terraform access chain isn't part of this run. It comes from the
   node's own frozen root under `terraform/bootstrap/pve/`, created by copying
   `terraform/bootstrap/pve/jarvis/`. See
   [Bootstrap the PVE access of the Terraform roots](bootstrap-pve-access.md).

4. Reboot if the running kernel isn't the newest one. Compare
   `uname -r` with the newest kernel in `/boot`, and reboot if they
   differ.

5. Prove the Terraform token by planning the node's workload root. Jarvis uses
   `task tf:proxmox-jarvis-plan`. Add a matching task for each new root.

Later, upgrade on request only:

```sh
task ansible:converge HOST=NODE -- -e pve_run_system_upgrades=true
```

`pve_run_proxmox_upgrades` alone upgrades four packages, not the node.

## Storages

1. Create the NAS NFS export `/export/Proxmox` and allow the node IP.
2. Check `pve_storages` in the shared group secrets (`task sops:decrypt -- ...`).
3. With owner approval, apply `task ansible:converge HOST=NODE`.

   Expect `failed=0`. If `Configure Proxmox Storage` fails, read its
   message. The vendor role treats any `pvesh` error output as a failure,
   even a notice. If the message is only a notice, the storage exists, but
   the run stopped before its last tasks. In that case, run the same
   command once more. If it fails again, stop.

4. Check Datacenter → Storage in the PVE UI.

## Golden images

Jarvis is the only configured Packer node.
Adding another node needs approved public and private node files.

1. Keep public storage and bridge facts in `packer/hosts/<node>.pkrvars.hcl`.
2. Keep private connection inputs in `packer/hosts/<node>.local.pkrvars.hcl`,
   mode 600.
3. Follow [Build and qualify the golden images](build-base-image.md) to
   select sources, get approval for the build scope, qualify, register,
   and retain the release. Use `task packer:build-all HOST=NODE` only
   for the approved development scope.

## Remove reviewed logs

Review `ansible/config/tmp/ansible.log`. Delete the reviewed log.

## Next steps

- [Provision an LXC workload with Terraform](provision-pve-ct.md): the first
  container on the new node.
- [Bootstrap the PVE access of the Terraform roots](bootstrap-pve-access.md):
  the access root you copied for this node.
- [SSH key and host-key practices](../ssh.md): the key and inventory rules
  the node now follows.
