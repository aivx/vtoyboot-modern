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

# Explicit config paths bypass mkinitcpio.conf.d, including on kernel upgrades.
for preset in /etc/mkinitcpio.d/*.preset; do
    [ -f "$preset" ] || continue
    if grep -Eq '^[[:space:]]*[[:alnum:]_]+_config=.+|^[[:space:]]*[[:alnum:]_]+_options=.*(-c |--config[= ])' "$preset"; then
        echo "$preset overrides mkinitcpio config. Remove the explicit config option to enable drop-ins." >&2
        return 1
    fi
done

install_vtoy_tools /sbin || return 1
install_vtoy_helper || return 1
install -m644 tools/vtoydrivers /sbin/vtoydrivers &&
install -m755 distros/mkinitcpio/ventoy-install.sh /usr/lib/initcpio/install/ventoy &&
install -m755 distros/mkinitcpio/ventoy-hook.sh /usr/lib/initcpio/hooks/ventoy &&
install -m644 distros/mkinitcpio/ventoy.service /usr/lib/vtoyboot/ventoy.service &&
install -Dm644 distros/mkinitcpio/99-ventoy.conf /etc/mkinitcpio.conf.d/99-ventoy.conf || return 1

echo "Rebuilding initramfs and UKI presets ..."
mkinitcpio -P || return 1
run_vtoy_grub
vtoy_post_efi "$@" || return 1
install_vtoy_udev_hide_rule
