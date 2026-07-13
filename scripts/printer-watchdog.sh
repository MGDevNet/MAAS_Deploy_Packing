#!/bin/bash
# =============================================================
# Example Co - Printer Watchdog Script
# Runs every 30 seconds via cron
# Only reconfigures when printer serial number changes
# =============================================================

CURRENT_SERIAL=$(lpinfo -v 2>/dev/null | grep -i zebra | grep -oP 'serial=\K[^&\s]+')
CONFIGURED_SERIAL=$(grep -i DeviceURI /etc/cups/printers.conf 2>/dev/null | grep -oP 'serial=\K[^&\s]+')

# No Zebra printer connected - do nothing
if [ -z "$CURRENT_SERIAL" ]; then
  exit 0
fi

# Serial changed - printer was swapped - reconfigure
if [ "$CURRENT_SERIAL" != "$CONFIGURED_SERIAL" ]; then
  logger "Printer watchdog: serial changed from $CONFIGURED_SERIAL to $CURRENT_SERIAL — reconfiguring"
  bash /home/ubuntu/change-printer.sh
fi
