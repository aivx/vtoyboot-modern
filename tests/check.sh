#!/usr/bin/env bash
# No root, real disk, or Linux initramfs tools required.
set -eu
cd "$(dirname "$0")/.."
for script in vtoyboot.sh tools/vtoygrub common/*.sh distros/*/*.sh scripts/*.sh tools/*.sh; do
    bash -n "$script"
done
if grep -w which vtoyboot.sh tools/vtoygrub tools/*.sh distros/*/*.sh; then exit 1; fi
sha256sum -c docs/vtoydump.sha256
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

HOOKS=(base udev autodetect filesystems fsck ventoy)
. distros/mkinitcpio/99-ventoy.conf
. distros/mkinitcpio/99-ventoy.conf
[[ ${HOOKS[*]} == 'base udev autodetect ventoy filesystems fsck' ]]
HOOKS=(base systemd block sd-encrypt lvm2 btrfs filesystems)
. distros/mkinitcpio/99-ventoy.conf
[[ ${HOOKS[*]} == 'base systemd block ventoy sd-encrypt lvm2 btrfs filesystems' ]]
(
    mkdir -p "$tmp/usr/lib/initcpio/install"
    touch "$tmp/mkinitcpio.conf"
    sed "s|/etc/mkinitcpio.conf|$tmp/mkinitcpio.conf|;s|/usr/lib/initcpio/install|$tmp/usr/lib/initcpio/install|" distros/mkinitcpio/check.sh > "$tmp/check"
    . "$tmp/check"
    mkinitcpio() { :; }
    PATH=/nonexistent
    vtoy_check_mkinitcpio
)
(
    sed "s|/sbin/vtoydrivers|tools/vtoydrivers|" distros/mkinitcpio/ventoy-install.sh > "$tmp/install"
    . "$tmp/install"
    KERNELVERSION=test
    modinfo() { return 1; }
    add_binary() { echo "$1"; }
    add_module() { echo "$1"; }
    add_file() { :; }
    add_udev_rule() { :; }
    add_symlink() { echo "$1"; }
    add_runscript() { echo ash; }
    build > "$tmp/units"
    grep -q sysinit.target.wants/ventoy.service "$tmp/units"
    grep -qx dmsetup "$tmp/units"
    grep -qx dm_mod "$tmp/units"
    HOOKS=(base udev ventoy)
    build > "$tmp/hooks"
    grep -qx ash "$tmp/hooks"
)
(
    sed "s|/boot /efi /boot/efi|$tmp/boot|g;s|/etc/fstab|$tmp/fstab|g" common/vtoy-common.sh > "$tmp/common"
    . "$tmp/common"
    uname() { echo x86_64; }
    mountpoint() { return 1; }
    echo "UUID=123 $tmp/boot vfat defaults 0 2" > "$tmp/fstab"
    if vtoy_check_boot_mounts; then exit 1; fi
    mkdir -p "$tmp/boot/EFI/systemd"
    echo loader > "$tmp/boot/EFI/systemd/systemd-bootx64.efi"
    vtoy_post_efi
    grep -qx loader "$tmp/boot/EFI/BOOT/BOOTX64.EFI"
    echo existing > "$tmp/boot/EFI/BOOT/BOOTX64.EFI"
    vtoy_post_efi
    grep -qx existing "$tmp/boot/EFI/BOOT/BOOTX64.EFI"
)
(
    . distros/dracut/rebuild.sh
    kernel-install() { [[ $1 == add-all ]]; }
    VTOYBOOT_KERNEL_INSTALL=1 vtoy_dracut_rebuild
    dracut-rebuild() { return 1; }
    reinstall-kernels() { return 1; }
    if VTOYBOOT_KERNEL_INSTALL=0 vtoy_dracut_rebuild; then exit 1; fi
)

# Rewrite paths in a private copy. Mock device events with regular files.
sed -e "s|/run/vtoyboot|$tmp/run|g;s|/sys/|$tmp/sys/|g;s|/dev/mapper|$tmp/mapper|g;s|\[ -b |[ -f |g" common/map.sh > "$tmp/map"
mkdir "$tmp/mapper"
modprobe() { :; }
udevadm() { :; }
sleep() { :; }
vtoydump() {
    case ${1:-} in
        -c) [[ $mode != vm ]] ;;
        -L) echo "0 4096 linear /dev/sda1 0" ;;
        *) [[ $mode != timeout ]] ;;
    esac
}
vtoypartx() { printf '1 64 128 abcd-1234\n2 192 1024 1234-abcd\n'; }
dmsetup() {
    [[ $mode != error ]] || return 1
    [[ $mode != missing ]] || return 0
    cp "$4" "$tmp/mapper/$3"
}
mode=vm
( . "$tmp/map" )
[[ ! -e $tmp/run ]]
for mode in timeout error missing; do
    if ( . "$tmp/map" ); then exit 1; fi
    [[ ! -e $tmp/run/complete ]]
done
mode=ok
( . "$tmp/map" )
grep -qx 'ID_PART_ENTRY_UUID=abcd-1234' "$tmp/run/ventoy1.env"
grep -qx "0 1024 linear $tmp/mapper/ventoy 192" "$tmp/mapper/ventoy2"
[[ -f $tmp/run/complete ]]
echo 'All checks passed'
