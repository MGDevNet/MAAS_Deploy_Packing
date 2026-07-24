#!/bin/bash
# =============================================================
# Example Co - Printer Watchdog
# Runs every 30s via cron (as ubuntu). Reconfigures only when
# the connected Zebra's USB serial differs from printers.conf.
#
# NOTE: must use sudo for lpinfo and to read printers.conf. As
# the ubuntu cron user, plain lpinfo returns nothing and
# printers.conf is root-only, so without sudo both serials come
# back empty and a printer swap is never detected.
# =============================================================

CURRENT_SERIAL=$(sudo lpinfo -v 2>/dev/null | grep -i zebra | grep -oP 'serial=\K[^&\s]+')
CONFIGURED_SERIAL=$(sudo grep -i DeviceURI /etc/cups/printers.conf 2>/dev/null | grep -oP 'serial=\K[^&\s]+')

if [ -z "$CURRENT_SERIAL" ]; then
  exit 0
fi

if [ "$CURRENT_SERIAL" != "$CONFIGURED_SERIAL" ]; then
  logger "Printer watchdog: serial changed from '$CONFIGURED_SERIAL' to '$CURRENT_SERIAL' — reconfiguring"
  sudo bash /home/ubuntu/change-printer.sh
fi
