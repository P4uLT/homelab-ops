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
    # Unidirectional on purpose: this validation reads image_pins, so
    # image_pins validation must stay self-contained. A bidirectional
    # reference fails the graph as a cycle.
    condition = alltrue([
      for label, image in var.vm_images : (
        # A version pin owns the source: the registry resolves its artifact.
        contains(keys(var.image_pins), label) ? (
          image.template_id == null && image.file_name == null && image.url == null
          ) : (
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
        )
      ) &&
      contains(["ovmf", "seabios"], image.bios)
    ])
    error_message = "Each image needs an external template ID or a QCOW2 filename/storage pair. ISO content stores versioned QCOW2.IMG names and downloads an HTTPS QCOW2.XZ URL. Import content stores versioned or generic cloud QCOW2 names and downloads a plain HTTPS QCOW2 URL. Downloads need both URL and SHA256. A version-pinned image carries capabilities only: the registry resolves its artifact. Firmware must be supported."
  }
}

variable "image_pins" {
  description = "Committed golden-image pins, keyed by pin label. Each pin names the image it came from, the builder that produced it, and its version; the registry resolves the pin to the artifact this node holds."
  type = map(object({
    image_id = string
    builder  = string
    version  = string
  }))
  default  = {}
  nullable = false

  # Self-contained: referencing vm_images or the workloads here would close
  # a validation cycle.
  validation {
    condition = alltrue([
      for pin in values(var.image_pins) : (
        length(trimspace(pin.image_id)) > 0 &&
        contains(["lxc", "clone", "iso", "qemu"], pin.builder) &&
        can(regex("^20[0-9]{2}[.](0[1-9]|1[0-2])[.](0[1-9]|[12][0-9]|3[01])[.](0|[1-9][0-9]*)$", pin.version))
      )
    ])
    error_message = "An image pin needs a nonempty image_id, one builder of lxc, clone, iso, or qemu, and a CalVer version: year, month, day, and build, each within its range."
  }
}

variable "image_registry" {
  description = "The build registry as data, the shape of packer/images/registry.json. Null reads the committed file. Tests pass a registry here; production leaves it null."
  type        = any
  default     = null
}
