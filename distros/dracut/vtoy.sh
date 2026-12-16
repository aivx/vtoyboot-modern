#!/bin/sh
#************************************************************************************
# Copyright (c) 2020, longpanda <admin@ventoy.net>
# 
# This program is free software; you can redistribute it and/or
# modify it under the terms of the GNU General Public License as
# published by the Free Software Foundation; either version 3 of the
# License, or (at your option) any later version.
# 
# This program is distributed in the hope that it will be useful, but
# WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the GNU
# General Public License for more details.
# 
# You should have received a copy of the GNU General Public License
# along with this program; if not, see <http://www.gnu.org/licenses/>.
# 
#************************************************************************************

. ./tools/efi_legacy_grub.sh
. ./common/vtoy-common.sh

# Dracut module location varies by distro packaging. Ubuntu 25.10 uses the
# standard dracut layout, so pick the writable module tree dynamically.
if [ -e /lib/dracut/dracut-install ]; then
    vtmodpath=/lib/dracut/modules.d/99ventoy
else
    vtmodpath=/usr/lib/dracut/modules.d/99ventoy
fi

mkdir -p "$vtmodpath" /etc/dracut.conf.d || return 1
install_vtoy_tools /bin || return 1
install_vtoy_helper || return 1
install -m755 distros/dracut/module-setup.sh distros/dracut/ventoy-settled.sh "$vtmodpath/" &&
install -m644 tools/vtoydrivers "$vtmodpath/" || return 1
echo 'force_add_dracutmodules+=" ventoy "' >/etc/dracut.conf.d/ventoy.conf || return 1

# Use the distribution's update path where possible. Arch's stock split
# images use pkgbase rather than uname -r in their filenames.
. ./distros/dracut/rebuild.sh
vtoy_dracut_rebuild || return 1
run_vtoy_grub
if ! vtoy_native_efi && [ -d /boot/EFI/EFI/mageia ]; then
    if [ ! -d /boot/EFI/EFI/boot ] && [ -f /boot/EFI/EFI/mageia/grubx64.efi ]; then
        mkdir -p /boot/EFI/EFI/boot &&
        cp -a /boot/EFI/EFI/mageia/grubx64.efi /boot/EFI/EFI/boot/bootx64.efi || return 1
    fi
fi

vtoy_post_efi "$@" || return 1
install_vtoy_udev_hide_rule
