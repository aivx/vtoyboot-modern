# Testing an Arch guest with Ventoy

Work on a snapshot of the installed guest with only its virtual disk attached.
Boot that copy in its VM first. Keep a working copy of the EFI system partition
(ESP) too, since an ordinary Btrfs root snapshot may exclude it.

## Before installing

Run these in the guest.

```sh
findmnt -no SOURCE,FSTYPE,OPTIONS /
lsblk -o NAME,FSTYPE,UUID,PARTUUID,MOUNTPOINTS
bootctl status
bootctl list
cat /etc/fstab
cat /proc/cmdline
```

* Mount the guest ESP at its usual location, commonly /boot, /efi or /boot/efi.
  Check the device against the guest's fstab. The installer checks mount points
  listed there. It cannot verify the identity of the disk or infer an unmounted
  ESP absent from fstab.
* Use stable filesystem UUIDs or PARTUUIDs for root and the ESP. A VM device
  such as /dev/vda2 can become /dev/mapper/ventoy2. For a plain Btrfs root
  mounted from @, a typical command line includes
  `root=UUID=<guest-filesystem-uuid> rootflags=subvol=@ rw`.
  Preserve the actual subvolume, encryption options and existing kernel flags.
  Do not point root at the filesystem holding the .vtoy file.
* Check the command line source used by your preset, commonly /etc/kernel/cmdline
  or /etc/cmdline.d/*.conf for a UKI. For split images check the options line in
  loader/entries/*.conf. Explicitly configure root if the VM relies on automatic
  GPT root discovery. The installer does not rewrite these files or fstab.
* Run `command -v dmsetup`. If missing, install `sudo pacman -S --needed device-mapper`.
  Neither which nor lvm2 is required by vtoyboot. Retain lvm2 for an actual LVM
  guest. If migrating from the previous fork, check /etc/mkinitcpio.conf for
  its appended `lvm2 ventoy`. Remove the obsolete ventoy token and remove lvm2
  only if the guest does not use it. The drop-in deduplicates ventoy automatically.

## Install and rebuild

From the extracted directory run

```sh
sha256sum -c docs/vtoydump.sha256
sudo bash ./vtoyboot.sh
```

When multiple generators coexist, select the one used by kernel updates with
`sudo env VTOYBOOT_BACKEND=mkinitcpio bash ./vtoyboot.sh` or
`sudo env VTOYBOOT_BACKEND=dracut bash ./vtoyboot.sh`.

* mkinitcpio rebuilds all presets with -P. The persistent 99-ventoy.conf
  drop-in registers the hook before storage consumers. A preset forcing its own
  config bypasses drop-ins. Migrate custom settings before removing such an
  override. Keep the ESP mounted during pacman updates. Check that the build
  prints the ventoy hook for each preset and writes the expected .efi or .img.
* dracut installs 99ventoy and /etc/dracut.conf.d/ventoy.conf. It tries
  reinstall-kernels or dracut-rebuild, then existing Arch pkgbase images or
  generic dracut regeneration. If kernel-install is configured to build the
  dracut images, explicitly use
  `sudo env VTOYBOOT_BACKEND=dracut VTOYBOOT_KERNEL_INSTALL=1 bash ./vtoyboot.sh`.
  For custom Arch UKIs without these tools, the installer stops after installing
  the module. Run the same UKI builder used by your kernel update hooks.
* Native systemd-boot and UKI layouts skip GRUB/shim changes. If systemd-boot
  is present and the architecture's removable-media loader is missing, the
  installer copies systemd-boot there. It preserves an existing fallback.
  Check that an existing EFI/BOOT/BOOTX64.EFI actually starts the intended
  loader on x86-64. A VM firmware boot entry alone is insufficient.
  Use your normal signing process if Secure Boot is active.

## Verify the generated image and boot

For the example linux-lts UKI, extract its embedded initramfs with binutils.

```sh
work=$(mktemp -d)
sudo objcopy --dump-section .initrd="$work/initrd" /boot/EFI/Linux/arch-linux-lts.efi "$work/copy.efi"
sudo lsinitcpio "$work/initrd" | grep -E 'ventoy|vtoyboot|vtoydump|vtoypartx|dmsetup'
```

For a split image, run lsinitcpio directly on the .img. Use lsinitrd for dracut.
Expect map.sh, both helpers, dmsetup and either hooks/ventoy, the enabled
ventoy.service or the dracut settled script. Recheck after a kernel upgrade.

Test normal VM boot, then fully shut down before copying the disk for a UEFI
Ventoy test. Never run both copies against the same backing file. Check
`findmnt /`, the ESP mount, and `dmsetup ls` after boot. In an initramfs
shell inspect /run/vtoyboot, /dev/mapper, /dev/disk/by-uuid and
/dev/disk/by-partuuid. With a systemd initramfs inspect
`journalctl -b -u ventoy.service`. A reset before the kernel starts needs
loader and firmware investigation. A missing root after mapping needs a
comparison of the embedded command line with the mapped devices.
Restore the snapshot and ESP backup if the test fails.

References include [Arch UKI setup](https://wiki.archlinux.org/title/Unified_kernel_image),
[mkinitcpio presets](https://man.archlinux.org/man/mkinitcpio.8.en),
[Arch dracut](https://wiki.archlinux.org/title/Dracut) and
[device-mapper files](https://archlinux.org/packages/core/x86_64/device-mapper/files/).
