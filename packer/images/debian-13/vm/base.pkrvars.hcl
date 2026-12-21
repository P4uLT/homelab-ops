# The OS-only base template is the chain root: every build clones it.
# The one-time import and conversion own its ID. Bump build_vmid with the
# version for each new golden template: a build leaves its template behind.
image_id      = "debian-13-base"
image_kind    = "vm"
arch          = "amd64"
version       = "2026.12.21.0"
clone_vm_id   = 9000
build_vmid    = 9001
vm_memory     = 2048
vm_cores      = 2
vm_disk_size  = "8G"
vm_cpu_type   = "x86-64-v2-AES"
ansible_limit = "builder-vm-base"
