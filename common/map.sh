#!/bin/sh
# Runs in a separate process or subshell, never in the init shell itself.
fail() {
    echo "vtoyboot: $*" >&2
    exit 1
}

efivars=/sys/firmware/efi/efivars
if [ -d /sys/firmware/efi ] && ! grep -qs " $efivars efivarfs " /proc/mounts; then
    modprobe efivarfs 2>/dev/null || :
    mount -t efivarfs efivarfs "$efivars" || fail "cannot read EFI variables"
fi

# A normal VM boot has no Ventoy metadata. Do not wait or touch any disks.
if ! vtoydump -c >/dev/null 2>&1; then
    echo "vtoyboot: no Ventoy metadata detected, continuing normal boot"
    exit 0
fi
[ ! -e /run/vtoyboot/complete ] || exit 0
mkdir -p /run/vtoyboot || fail "cannot create runtime directory"
cd /run/vtoyboot || exit 1
modprobe dm_mod 2>/dev/null || :
remaining=30
until vtoydump >/dev/null 2>&1; do
    [ "$remaining" -gt 0 ] || fail "Ventoy backing device did not appear in 30 seconds"
    remaining=$((remaining - 1))
    sleep 1
done

# Wait for udev with a deadline. Never adopt an unrelated existing mapping.
create_map() {
    dmsetup --noudevsync create "$1" "$2" || return 1
    remaining=5
    until [ -b "/dev/mapper/$1" ]; do
        [ "$remaining" -gt 0 ] || return 1
        remaining=$((remaining - 1))
        sleep 1
    done
}

vtoydump -L >disk.table && [ -s disk.table ] || fail "no linear disk table"
create_map ventoy disk.table || fail "cannot map image"
# Retain upstream's optional alias for remounting the backing partition.
read -r start length target backing offset <disk.table
name=${backing#/dev/}
if [ -r "/sys/class/block/$name/size" ]; then
    read -r size <"/sys/class/block/$name/size"
    echo "0 $size linear $backing 0" >raw.table
    create_map "$name" raw.table || echo "vtoyboot: backing alias unavailable" >&2
fi

# A linear DM slice has no partition table of its own. Read PARTUUID from
# the parent before creating the slice so udev can advertise the correct link.
vtoypartx /dev/mapper/ventoy -g -r -o NR,START,SECTORS,UUID >partitions &&
    [ -s partitions ] || fail "cannot enumerate image partitions"
while read -r id start length uuid; do
    case "$id:$start:$length" in
        *[!0-9:]*|:*|*::*|*:) fail "invalid partition record" ;;
    esac
    part=ventoy$id
    case "$uuid" in
        ''|*[!0-9a-fA-F-]*) ;;
        *) echo "ID_PART_ENTRY_UUID=$uuid" >"$part.env" ;;
    esac
    echo "0 $length linear /dev/mapper/ventoy $start" >part.table
    create_map "$part" part.table || fail "cannot map $part"
done <partitions
udevadm settle --timeout=10 || echo "vtoyboot: udev is still processing disk events" >&2
: >complete
echo "vtoyboot: image partitions mapped"
