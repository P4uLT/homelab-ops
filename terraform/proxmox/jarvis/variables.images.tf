variable "vm_images" {
  description = "VM image catalogue. File sources carry a versioned filename, storage, and content type; downloads may pin an HTTPS URL and SHA256. Template IDs stay externally owned. Capabilities ride the catalogue entry, not the workload."
  type = map(object({
    file_name    = optional(string)
    storage      = optional(string)
    content_type = optional(string, "iso")
    url          = optional(string)
    sha256       = optional(string)
    template_id  = optional(number)
    bios         = optional(string, "ovmf")
    cloud_init   = optional(bool, false)
    ansible      = optional(bool, false)
  }))
  default  = {}
  nullable = false

  validation {
    condition = alltrue([
      for image in values(var.vm_images) : (
        image.template_id != null ? (
          image.template_id == floor(image.template_id) &&
          image.template_id >= 100 && image.template_id <= 999999999 &&
          image.file_name == null && image.storage == null &&
          image.url == null && image.sha256 == null
          ) : (
          contains(["iso", "import"], image.content_type) &&
          (image.content_type == "import"
            ? can(regex("^[A-Za-z0-9_-]+-[0-9]+[.][0-9]+([.][0-9]+)?[.]qcow2$", image.file_name))
          : can(regex("^[A-Za-z0-9_-]+-[0-9]+[.][0-9]+([.][0-9]+)?[.]qcow2[.]img$", image.file_name))) &&
          (image.storage == null ? false : length(trimspace(image.storage)) > 0) &&
          ((image.url == null) == (image.sha256 == null)) &&
          (image.url == null ? true : (
            image.content_type == "iso" &&
            can(regex("^https://[^[:space:]]+[.]qcow2[.]xz$", image.url)) &&
            can(regex("^[0-9a-fA-F]{64}$", image.sha256))
          ))
        )
      ) &&
      contains(["ovmf", "seabios"], image.bios)
    ])
    error_message = "Each image needs an external template ID or a versioned QCOW2 filename/storage pair. ISO imports use QCOW2.IMG, Import content uses QCOW2. Downloads need both an HTTPS QCOW2.XZ URL and SHA256 and stay in ISO content. Firmware must be supported."
  }
}
