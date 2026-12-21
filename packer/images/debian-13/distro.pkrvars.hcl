# Distro facts shared by the recipes under this directory. The VM recipe
# loads this file; the LXC recipes keep their own copies for now.
os_id           = "debian"
os_major        = "13"
cloud_init_user = "admin"
# Debian ships point releases, so a build refreshes the point version.
cadence = "point-release"
# The vendor cloud image arrives as a plain QCOW2 file.
image_extension = "qcow2"
