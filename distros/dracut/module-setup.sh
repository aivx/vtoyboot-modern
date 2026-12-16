#!/bin/bash
# -*- mode: shell-script; indent-tabs-mode: nil; sh-basic-offset: 4; -*-
# ex: ts=8 sw=4 sts=4 et filetype=sh

check() {
    require_binaries dmsetup vtoydump vtoypartx || return 1
    return 255
}

depends() {
    # Ventoy builds its synthetic disk view on top of device-mapper.
    echo dm
    return 0
}


installkernel() {
    local md
    while read -r md; do
        if modinfo -k "$kernel" -n "$md" >/dev/null 2>&1; then
            hostonly='' instmods "$md" || return 1
        fi
    done < "$moddir/vtoydrivers"
}

install() {
    # Bundle the userspace helpers that the runtime hook calls to discover the
    # Ventoy image layout and recreate the mapped block devices in initramfs.
    inst_multiple grep mount mkdir sleep modprobe udevadm dmsetup vtoydump vtoypartx || return 1
    inst_simple /usr/lib/vtoyboot/map.sh || return 1
    inst_simple /etc/udev/rules.d/61-vtoyboot.rules || return 1
    inst_hook initqueue/settled 99 "$moddir/ventoy-settled.sh"
    dracut_need_initqueue
}
