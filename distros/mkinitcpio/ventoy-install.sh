#!/bin/bash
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

build() {
    local md rule binary
    for binary in dmsetup blkid vtoydump vtoypartx grep mount mkdir sleep modprobe udevadm; do
        add_binary "$binary" || return 1
    done
    add_file /usr/lib/vtoyboot/map.sh
    for rule in 10-dm.rules 13-dm-disk.rules 95-dm-notify.rules; do
        add_udev_rule "/usr/lib/udev/rules.d/$rule" || return 1
    done
    add_file /etc/udev/rules.d/61-vtoyboot.rules
    add_module dm_mod || return 1
    while read -r md; do
        [[ $md && $md != dm_mod ]] || continue
        add_module "$md?"
    done </sbin/vtoydrivers

    local active="${_hooks[*]:-${HOOKS[*]}}"
    if [[ " $active " == *" systemd "* ]]; then
        add_binary /usr/bin/bash
        add_file /usr/lib/vtoyboot/ventoy.service /usr/lib/systemd/system/ventoy.service
        add_symlink /etc/systemd/system/sysinit.target.wants/ventoy.service /usr/lib/systemd/system/ventoy.service
    else
        add_runscript
    fi
}

help() {
    echo "Map Ventoy image partitions before root discovery."
}
