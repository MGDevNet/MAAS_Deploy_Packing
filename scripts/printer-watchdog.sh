#!/bin/bash
# =============================================================
# Example Co - Printer Watchdog Script
# Runs every 30 seconds via cron (as the ubuntu user).
# Only reconfigures when the connected Zebra's USB serial
# differs from the one in printers.conf.
#
# NOTE: must use sudo for lpinfo and to read printers.conf —
# run as the ubuntu cron user, plain lpinfo returns nothing and
# printers.conf is root-only, so without sudo both serials come
# back empty and the swap is never detected.
# =============================================================

CURRENT_SERIAL=$(sudo lpinfo -v 2>/dev/null | grep -i zebra | grep -oP 'serial=\K[^&\s]+')
CONFIGURED_SERIAL=$(sudo grep -i DeviceURI /etc/cups/printers.conf 2>/dev/null | grep -oP 'serial=\K[^&\s]+')

# No Zebra connected - nothing to do
if [ -z "$CURRENT_SERIAL" ]; then
  exit 0
fi

# Serial changed (or printer not yet configured) - reconfigure
if [ "$CURRENT_SERIAL" != "$CONFIGURED_SERIAL" ]; then
  logger "Printer watchdog: serial changed from '$CONFIGURED_SERIAL' to '$CURRENT_SERIAL' — reconfiguring"
  sudo bash /home/ubuntu/change-printer.sh
fi
