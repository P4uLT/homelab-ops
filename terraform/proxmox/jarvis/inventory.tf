# The Ansible side of this root. An apply writes the inventory fragment that
# makes each workload a fleet host: its group, its name, and its VM or
# container ID. A container also carries its node, which Ansible enters it
# through. No address enters the file: a VM's address is a secret and lives in
# its group's secrets.sops.yaml.
#
# One file per node: a shared file would be rewritten by whichever root
# applied last, and the other node's workloads would disappear from it.
# Procedures: docs/runbooks/provision-pve-ct.md and provision-pve-vm.md.

resource "local_file" "ansible_inventory" {
  filename = abspath("${path.root}/../../../ansible/inventory/servers/iac.tf.${local.node}.yml")

  file_permission = "0644"

  content = templatefile("${path.module}/templates/ansible-inventory.yml.tftpl", {
    node          = local.node
    lxc_workloads = var.lxc_workloads
    vm_workloads  = local.ansible_vm_workloads
  })
}
