variable "vm_images" {
  description = "VM image catalogue. File sources carry a filename, storage, and content type: ISO imports use a versioned QCOW2.IMG name, import content accepts versioned or generic cloud QCOW2 names. Downloads may pin an HTTPS URL and SHA256. Template IDs stay externally owned. Capabilities ride the catalogue entry, not the workload."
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
          # Import names stay as generic as the modules/vm file_id contract:
          # cloud vendors publish rolling names like debian-13-generic-amd64.qcow2.
          (image.content_type == "import"
            ? can(regex("^[A-Za-z0-9_.-]+[.]qcow2$", image.file_name))
          : can(regex("^[A-Za-z0-9_-]+-[0-9]+[.][0-9]+([.][0-9]+)?[.]qcow2[.]img$", image.file_name))) &&
          (image.storage == null ? false : length(trimspace(image.storage)) > 0) &&
          ((image.url == null) == (image.sha256 == null)) &&
          (image.url == null ? true : (
            can(regex("^[0-9a-fA-F]{64}$", image.sha256)) &&
            (
              # PVE decompresses ISO archives only, so the compressed shape
              # stays in ISO content; a plain QCOW2 download imports as-is.
              (image.content_type == "iso" && can(regex("^https://[^[:space:]]+[.]qcow2[.]xz$", image.url))) ||
              (image.content_type == "import" && can(regex("^https://[^[:space:]]+[.]qcow2$", image.url)))
            )
          ))
        )
      ) &&
      contains(["ovmf", "seabios"], image.bios)
    ])
    error_message = "Each image needs an external template ID or a QCOW2 filename/storage pair. ISO content stores versioned QCOW2.IMG names and downloads an HTTPS QCOW2.XZ URL. Import content stores versioned or generic cloud QCOW2 names and downloads a plain HTTPS QCOW2 URL. Downloads need both URL and SHA256. Firmware must be supported."
  }
}
