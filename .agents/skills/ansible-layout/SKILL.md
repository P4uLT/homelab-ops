---
name: ansible-layout
description: Decides where an Ansible play, inventory group, or file belongs, what to call it, and how to prove a move offline. Use when adding a host or a machine type (a VPS, a container, a Raspberry Pi), when adding, moving, or renaming a play or an inventory group, or when choosing which hosts receive a service, an account, or a package policy.
---

# Ansible layout

- **In scope:** the playbook tree and the inventory groups. Where content
  belongs, who receives it, and what it's called.
- **Out of scope:** role internals. That's `ansible-roles`.

Read [Populations](../../../ansible/README.md#populations) and
[Layers](../../../ansible/README.md#layers) first. They describe the current
groups. This skill says how to change them.

## Place the change

Ask who receives it.

| Who receives it | Layer | The play targets |
| --- | --- | --- |
| Every host of one population or machine type | `servers/system/` | That group |
| Several machine types, but not a whole population | `servers/system/` | `grp_system_<topic>`, with each type as a child |
| Each host that opts in | `servers/services/` | `grp_services_<name>` |
| Every clone of an image | `image/` | The builder groups |

- **A service group takes hosts from both populations.** An immutable container
  or VM can join one, and the play then configures the running system. In
  `groups.yml`, add its generated leaf group as a child. The OpenTofu template
  needs no change. Put the service in the image only when every clone needs it.
- **A service group lists the hosts that opt in.** When only some containers
  need the service, add those hosts, not their machine type group.
- **A new group needs its own host list.** If an existing group holds the same
  hosts, target that one.
- **Variables follow the group the play targets.** When a second machine type
  receives a component, move its `group_vars` to the shared group. Otherwise
  the play reaches the new hosts without its values.
- **A whole application** belongs to the build track only, because it changes
  the artifact.

## Name it

- `grp_servers_*` says what a machine is. `grp_system_*` and `grp_services_*`
  say what it receives.
- A machine type takes the short name, as in `grp_servers_proxmox`. Add the
  population only when the type exists in both, as in
  `grp_servers_mutable_lxc`.
- Name a playbook for its topic, like the role it calls:
  `system/admin_account.yml`.
- Create a `grp_system_<topic>` group only when a second machine type needs the
  topic, and give it the word of the playbook. With one type, target that type:
  `system/apt.yml` targets `grp_servers_mutable_lxc_debian`.
- Start a play name with a verb: `Apply the Debian LXC package policy`.

Example: a Raspberry Pi, maintained in place, is the second machine type to need
the apt policy. Create `grp_system_apt`, target it in `system/apt.yml`, and move
the policy's `group_vars` to it.

```yaml
all:
  children:
    grp_servers:
      children:
        grp_servers_mutable:
          children:
            grp_servers_rpi:       # one population, so the short name
    grp_system_apt:                # new: the apt play now targets it
      children:
        grp_servers_mutable_lxc_debian:
        grp_servers_rpi:
```

## Accounts

- The admin account is for logins, by people and by Ansible. It belongs to
  `system/admin_account.yml`, and `admin_users` declares it.
- A service account runs one service. The package or the vendor role creates it,
  so the play adds no `user` task. Write one only when neither creates the
  account, in the play that installs the service. Keep it out of `admin_users`.

## Two tracks, for one hard reason

The build track and the server track each have an entry point and an inventory.
The build seals an artifact, and that step wipes the machine identity. If the
server entry point could reach it, one mistaken host limit would destroy a live
machine. Neither a tag nor a filter gives that protection.

A role serves both tracks, so a clone and a host run the same code. The values
live in the inventory of each track. Call the vendor directly.

## A layer is a directory behind a router

A layer holds one file per topic, and an `all.yml` router imports them in order.
Each file is a play, or a sub-router when the topic has steps. Split a file when
a topic is run and changed on its own. Keep a check as one file, because it runs
as one command.

## The inventory is the exclusion

A play names one group. A host that must not receive it stays out of that group.
Don't subtract hosts in the pattern, and don't skip a family of hosts in the
code. A skip is silent, and an empty group is visible.

A host in no population, or in two, fails `task ansible:run`.

## Traps that cost a fix

- **`ansible_host` is defined in every play.** Ansible fills it with the host
  name, so a missing address passes a check. Read the inventory value:
  `hostvars[inventory_hostname].get('ansible_host', '') | length > 0`.
- **A file or directory name that matches a public schema.** A file named
  `inventory.yml` is read as an inventory, and a directory named `profiles`
  collects editor errors. Rename it, or keep the path out of the scans.
- **`when: x is defined`.** A typo disables the work in silence. Let the
  inventory declare a value, and let the role carry a default.
- **An assert written as a list.** `x is defined` followed by
  `x | length > 0` raises a template error on the first, so the failure
  message never shows. Write one condition with a default filter.
- **`no`, `yes`, `on`, and `off` unquoted are booleans**, in a flow list too.
- **A comment is prose.** The prose gate lints comments in YAML like anywhere
  else.

## Prove a move offline

The real inventory can hold one host, so most plays match nobody. Prove the
change with a fake inventory, kept outside the repository.

1. Write one fake host per population and machine type, with `192.0.2.0/24`
   addresses.
2. Run these before the change, and keep the output. `FAKE` is the path of the
   fake inventory:

   ```sh
   cd ansible
   export ANSIBLE_VARS_ENABLED=host_group_vars   # skips the SOPS decryption
   uv run ansible-playbook -i inventory/servers -i "$FAKE" playbooks/site.yml --list-hosts
   uv run ansible-inventory -i inventory/servers -i "$FAKE" --host NAME
   ```

3. Check that baseline: exit code 0, and a play count above zero. A missing
   vendor role fails both sides the same way, which looks like a match.
4. Make the change, and run the same commands. Each play keeps its hosts, and
   each host keeps its variables. Repeat for every entry point you touched.
5. Search for the old names, `group_vars` directories and the OpenTofu inventory
   template included.
6. Run `task ansible:syntax`, `task ansible:lint`, and `task docs:check`. Update
   `ansible/README.md`, then run `task verify`.

This proves targeting and variables, not the effect on a machine. Check mode
contacts the host and can change it, so get owner approval first.
