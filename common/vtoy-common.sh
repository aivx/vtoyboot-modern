#!/bin/sh

vtoy_clean_tools() {
    bindir=${1:-/sbin}
    rm -f "$bindir/vtoydump" "$bindir/vtoypartx" "$bindir/vtoytool" "$bindir/vtoydrivers"
}

install_vtoy_tools() {
    bindir=$1
    install -m755 "$vtdumpcmd" "$bindir/vtoydump" &&
    install -m755 "$partxcmd" "$bindir/vtoypartx" &&
    install -m755 "$vtoytool" "$bindir/vtoytool" &&
    install -Dm755 common/map.sh /usr/lib/vtoyboot/map.sh &&
    install -Dm644 common/61-vtoyboot.rules /etc/udev/rules.d/61-vtoyboot.rules
}

install_vtoy_helper() {
    if [ ! -e /usr/local/bin/vtoy-hide-ventoy.sh ]; then
        install -Dm755 ./common/vtoy-hide-ventoy.sh /usr/local/bin/vtoy-hide-ventoy.sh
    fi
}

install_vtoy_udev_hide_rule() {
    if [ -e /usr/local/bin/vtoy-hide-ventoy.sh ]; then
        cat > /etc/udev/rules.d/99-hide-ventoy.rules << 'EOF'
SUBSYSTEM=="block", ENV{DEVTYPE}=="partition", PROGRAM="/usr/local/bin/vtoy-hide-ventoy.sh /dev/%k", RESULT=="hide", ENV{UDISKS_IGNORE}="1"
EOF
        udevadm control --reload-rules
        udevadm trigger --subsystem-match=block
    fi
}

run_vtoy_grub_mkconfig() {
    PROBE_PATH=$(find_grub_probe_path)
    MKCONFIG_PATH=$(find_grub_mkconfig_path)
    EDITENV_PATH=$(find_grub_editenv_path)
    echo "PROBE_PATH=$PROBE_PATH EDITENV_PATH=$EDITENV_PATH MKCONFIG_PATH=$MKCONFIG_PATH"

    if [ -e "$PROBE_PATH" ] && [ -e "$MKCONFIG_PATH" ]; then
        wrapper_grub_probe $PROBE_PATH

        if [ -e "$EDITENV_PATH" ]; then
            wrapper_grub_editenv $EDITENV_PATH
        fi

        GRUB_CFG_PATH=$(find_grub_config_path)
        if [ -f "$GRUB_CFG_PATH" ]; then
            echo "$MKCONFIG_PATH -o $GRUB_CFG_PATH"
            $MKCONFIG_PATH -o "$GRUB_CFG_PATH"
        else
            echo "$MKCONFIG_PATH null"
            $MKCONFIG_PATH > /dev/null 2>&1
        fi
    fi
}

vtoy_check_boot_mounts() {
    for point in /boot /efi /boot/efi; do
        if [ -r /etc/fstab ] && awk -v p="$point" '$1 !~ /^#/ && $2 == p { found=1 } END { exit !found }' /etc/fstab &&
            ! mountpoint -q "$point"; then
            echo "Mount $point from the guest fstab before rebuilding boot images." >&2
            return 1
        fi
    done
}

vtoy_native_efi() {
    for point in /boot /efi /boot/efi; do
        for file in "$point"/EFI/systemd/systemd-boot*.efi "$point"/EFI/Linux/*.efi "$point"/loader/loader.conf; do
            [ ! -f "$file" ] || return 0
        done
    done
    return 1
}

run_vtoy_grub() {
    if vtoy_native_efi; then
        echo "Preserving systemd-boot/UKI configuration."
        return 0
    fi
    disable_grub_os_probe
    echo "grub mkconfig ..."
    run_vtoy_grub_mkconfig
}

vtoy_efi_pre_hook() {
    :
}

vtoy_efi_post_hook() {
    :
}

# Firmware entries stored in VM NVRAM do not travel with a disk image.
# Only fill a missing fallback path beside an installed systemd-boot.
vtoy_efi_fallback() {
    case "$(uname -m)" in
        x86_64|amd64) arch=x64 ;;
        aarch64|arm64) arch=aa64 ;;
        i?86) arch=ia32 ;;
        *) return 0 ;;
    esac
    for point in /boot /efi /boot/efi; do
        loader="$point/EFI/systemd/systemd-boot$arch.efi"
        [ -f "$loader" ] || continue
        fallback="$point/EFI/BOOT/BOOT$(echo "$arch" | tr '[:lower:]' '[:upper:]').EFI"
        if [ ! -e "$fallback" ]; then
            echo "Installing missing EFI fallback $fallback"
            mkdir -p "$point/EFI/BOOT" && cp -n "$loader" "$fallback" || return 1
        fi
    done
}

vtoy_post_efi() {
    if vtoy_native_efi; then
        vtoy_efi_fallback
        return $?
    fi
    if [ -e /sys/firmware/efi ]; then
        if [ -e /dev/mapper/ventoy ]; then
            echo "This is ventoy enviroment"
        else
            vtoy_efi_pre_hook "$@"
            update_grub_config
            install_legacy_bios_grub
        fi

        if [ "$1" = "-s" ]; then
            recover_shim_efi
        else
            replace_shim_efi
        fi

        vtoy_efi_post_hook "$@"
    fi
}
