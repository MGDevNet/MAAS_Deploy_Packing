#!/bin/bash
# =============================================================
# MAAS Commissioning Script: 10-fix-disk-byid
# SSDs with fake/generic serials don't create /dev/disk/by-id/
# entries, causing curtin FileNotFoundError. This forces udev
# symlinks so deployment can proceed.
#
# Upload:
#   maas itadmin node-scripts create name="10-fix-disk-byid" \
#     type=commissioning script@=scripts/fix-byid.sh
# =============================================================
udevadm trigger --action=add --subsystem-match=block
udevadm settle --timeout=30

if [ ! -d /dev/disk/by-id ]; then
  mkdir -p /dev/disk/by-id
  for dev in /dev/sd?; do
    serial=$(udevadm info --query=property "$dev" | grep ID_SERIAL= | cut -d= -f2)
    if [ -n "$serial" ]; then
      ln -sf "$dev" "/dev/disk/by-id/ata-$serial"
    fi
  done
fi

echo "=== /dev/disk/by-id contents ==="
ls /dev/disk/by-id/
