# SSH key and host-key practices

SSH policy for bare metal, NAS, Raspberry Pi, PVE nodes, and Terraform-created
machines. Follow [Pin a host key](runbooks/pin-host-keys.md) before connecting.

## Keys

- One automation key per person or tool. Ansible uses a dedicated key.
- One personal key per device. Never copy a private key between devices.
- Normalized key comment: `user@device-purpose`.

## Config entry pattern

For manual logins, add the host to `~/.ssh/config`:

```text
Host <alias>
    HostName <ip>
    IdentitiesOnly yes
    IdentityFile ~/.ssh/<key>
    StrictHostKeyChecking accept-new
```

Omit `User` and pass it explicitly: `ssh admin@<alias>`.
Ansible uses `group_vars/all/vars.yml`, with per-machine overrides in group_vars.
Onboarding uses the original account only for that run:
`task ansible:onboard HOST=<node> IDENTITY=<raw>`. It doesn't store that identity.

LXC image provisioning uses paramiko, which ignores `~/.ssh/config` and
password prompts. Supply `pve_ssh_key_path` or a loaded agent. The VM
builders follow the [Packer connection paths](../packer/README.md#image-contract).
Runtime plays use addresses from encrypted inventory, not the alias above.
They connect with the agent or SSH defaults.

## Image-build trust

The LXC Packer connection and the Ansible image connection have different
trust rules. Before an approved build, follow
[Image-build risk](runbooks/pin-host-keys.md#image-build-risk). Manual SSH
access alone doesn't qualify either connection.

## Terraform-created machines

Golden images include the admin account and public keys from builders'
encrypted group secrets. Builds reject an empty account list.
Add a device's public key there and rebuild the image chain.
Previously built archives still trust the old key.

LXC workloads default to DHCP. For stable SSH addressing, set a static address
in git-ignored tfvars. See [Provision an LXC workload](runbooks/provision-pve-ct.md).

## Access inventory

Keep an access inventory (node, account, key fingerprint, device) outside
the repository. It's the revocation list for rotation and device loss.

## Rotation

Rotate keys after device loss, departure, or suspected leaks. For the servers:

1. Add the new key to the inventory, then apply it:
   `task ansible:playbook -- playbooks/servers/system/admin_account.yml`.
2. Log in with the new key.
3. Remove the old key from the inventory, and run the same command again. It
   removes every key the inventory doesn't declare.

Images need a rebuild to pick up the change.

Rotate the PVE operator password outside Ansible: the role creates accounts
without changing existing passwords.

## Related

- [Pin a host key](runbooks/pin-host-keys.md): the pinning procedure, and the
  image-build trust gate.
- [Add a Proxmox VE node](runbooks/onboard-pve.md): SSH access as one step of
  a node onboarding.
- [SOPS and age procedures](sops.md): the secrets that carry the login.
