vtoy_dracut_rebuild() {
    if [ "$VTOYBOOT_KERNEL_INSTALL" = 1 ]; then
        kernel-install add-all
    elif command -v reinstall-kernels >/dev/null 2>&1; then
        reinstall-kernels
    elif command -v dracut-rebuild >/dev/null 2>&1; then
        dracut-rebuild
    elif [ -f /etc/arch-release ]; then
        for uki in /boot/EFI/Linux/*.efi /efi/EFI/Linux/*.efi /boot/efi/EFI/Linux/*.efi; do
            if [ -f "$uki" ]; then
                echo "Custom UKI layout. Use VTOYBOOT_KERNEL_INSTALL=1 if kernel-install manages these images, or rebuild with your UKI tooling." >&2
                return 1
            fi
        done
        rebuilt=0
        for dir in /usr/lib/modules/*; do
            [ -s "$dir/pkgbase" ] && [ -f "$dir/vmlinuz" ] || continue
            base=$(cat "$dir/pkgbase")
            for image in "/boot/initramfs-$base.img" "/boot/initramfs-$base-fallback.img"; do
                [ -f "$image" ] || continue
                dracut --force --no-hostonly "$image" "${dir##*/}" || return 1
                rebuilt=1
            done
        done
        [ "$rebuilt" = 1 ] || { echo "No Arch dracut images found in /boot" >&2; return 1; }
    else
        dracut --force --regenerate-all --no-hostonly
    fi
}
