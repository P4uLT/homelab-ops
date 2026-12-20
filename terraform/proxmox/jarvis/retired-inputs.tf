# Reject old maps rather than plan deletion of their managed image pins.
variable "vm_image_downloads" {
  type      = any
  default   = null
  sensitive = true
}

variable "vm_image_files" {
  type      = any
  default   = null
  sensitive = true
}

variable "vm_clones" {
  type      = any
  default   = null
  sensitive = true
}
