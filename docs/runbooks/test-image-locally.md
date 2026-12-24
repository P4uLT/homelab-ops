# Test an image locally

Prove a golden image before it reaches a PVE node. A local check contacts
no managed host, so it needs no owner approval. It does use the network.
`check-preseed` pulls `debian:trixie` on the first run. The qemu bake
downloads its pinned cloud disk, and the guest installs packages from the
Debian mirrors. The image plays carry the admin account from the
builders' encrypted secrets, so the local age key must exist. A defect
found here is cheap to fix: before an approved build, before an upload,
before a pin.

The local chain can't prove node-side behavior. The LXC, clone, and ISO
builders run on the node. Only the node shows the real `pvesh`, `pct`, and
`qm` output, the guest network on the node bridge, and the registration of
an artifact. A qemu disk qualifies locally: the qualification play runs
`check-image` on it. The other builders qualify on the node. Each image
is proven before you pin it:
[Build and qualify the golden images](build-base-image.md).

## Run the chain

Install the [pinned toolchain](../../README.md#install). Install Quick Emulator (QEMU)
and Open Virtual Machine Firmware (OVMF) on the build workstation.
Verify that your user can access Kernel-based Virtual Machine (KVM).
Check the [firmware paths and disk-space requirements](../../packer/README.md#image-check)
before validation. Docker is needed for the preseed check. If the official
LXC plugin is installed, see [Current plugin limits](../../packer/README.md#current-plugin-limits)
before running the all-builder validation.

Run the checks in order. Don't continue past a failed check.

1. Check the configuration. `validate` calls the project's Ansible
   environment, so sync it first:

   ```sh
   task ansible:deps
   task packer:fmt-check
   task packer:validate
   ```

   `validate` also reads the LXC template, which a fresh clone can't
   load without the unpublished replacement:
   [the override runbook](override-packer-plugin.md) installs it.

2. Check the installer preseed. The task needs Docker, and network the
   first time:

   ```sh
   task packer:check-preseed
   ```

3. Bake the qemu disk. The build is local and takes no `HOST`:

   ```sh
   task packer:build RECIPE=debian-13/qemu/base
   ```

   The build writes a versioned qcow2 disk and its `.sha256` into
   `packer/builds/qemu/<build-id>/`.

4. Check the finished disk. Replace `/absolute/path/to/image.qcow2` with
   the path reported in step 3. Expect exit status `0`:

   ```sh
   task packer:check-image IMAGE=/absolute/path/to/image.qcow2
   ```

   One local copy boots in Basic Input/Output System (BIOS) mode.
   The other boots in Unified Extensible Firmware Interface (UEFI) mode. See
   [Image check](../../packer/README.md#image-check) for the assertions.

5. When a change must preserve the machine, replace both paths with finished
   disks. Expect exit status `0` if they match:

   ```sh
   task packer:compare-images A=/absolute/path/to/before.qcow2 B=/absolute/path/to/after.qcow2
   ```

   [Image compare](../../packer/README.md#image-compare) explains what
   differs by design and how the task reports other differences.

6. Finish with the full local proof:

   ```sh
   task verify
   ```

## Debug a stalled install

Don't wait for a timeout without looking at the guest. "Waiting for SSH"
in the Packer log means nothing by itself. An install that works and an
install stuck on a question print the same line. Don't estimate the time.
Look at the guest. It takes about a minute.

1. Is the disk growing? Run this twice, 30 s apart:

   ```sh
   find <output dir> -type f -printf '%TH:%TM %s %p\n'
   ```

   An install that passed partitioning writes hundreds of megabytes. An
   empty disk that doesn't change means the install is stuck before
   partitioning.

2. Look at the screen. Packer holds the guest's control socket. Give the
   build its own monitor socket in the source block:

   ```hcl
   qemuargs = [["-monitor", "unix:<socket>,server,nowait"]]
   ```

   Send the monitor's `screendump` command over that socket. Convert the
   picture file to a format you can read, with `magick x.ppm x.png` or
   `ffmpeg -i x.ppm x.png`, then read it. The question is written on it.
   Take the first dump one minute after the start, then every 30 s. Two
   identical screens with a question: it's stuck.

3. For an installer bake, find the question in the installer rather than
   guessing its key. The question's title identifies the component:
   "Partition disks" means partman. With `xorriso`, `ar`, and `tar`
   installed, change to an empty scratch directory. Replace `ISO_PATH`
   with the ISO's absolute path. Replace `UDEB_PATH` with the matching
   path from the first command:

   ```sh
   xorriso -indev ISO_PATH -find / -name 'partman*'
   xorriso -osirrox on -indev ISO_PATH -extract UDEB_PATH x.udeb
   ar x x.udeb && tar -xf control.tar.* && tar -xf data.tar.*
   grep -B2 -A8 'WORDS_FROM_SCREEN' templates
   grep -rn -A6 'QUESTION_KEY' lib usr bin
   ```

   Replace `WORDS_FROM_SCREEN` with the question's wording and
   `QUESTION_KEY` with the key shown in `templates`.

   The `templates` file gives the key, its type, and its default. The
   scripts give what each answer does.

Rules that save time:

- Prove the good build first, alone. Start the variants after it passes.
  Two builds from the same broken file fail twice.
- Stop a build once it has given you the proof you wanted. One SIGINT to
  the `packer build` process stops a local build, and Packer deletes its
  guest.
- Don't sleep blindly. Poll the disk size and the screen, and act on what
  you see.
- Fix the defect, stop every build that carries it, and restart one.
