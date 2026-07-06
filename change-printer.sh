#!/bin/bash
# =============================================================
# Example Co - Change Zebra Printer Script
# Usage: sudo bash change-printer.sh
# Run after physically swapping the Zebra printer
# =============================================================

set -e
echo "=== Zebra Printer Swap Script ==="

# Find connected Zebra printer URI
echo "Detecting Zebra printer..."
ZEBRA_URI=$(sudo lpinfo -v | grep -i zebra | awk '{print $2}')

if [ -z "$ZEBRA_URI" ]; then
  echo "ERROR: No Zebra printer detected. Check USB connection and power."
  exit 1
fi

echo "Found: $ZEBRA_URI"

# Update CUPS printers.conf directly (lpadmin rejects names with spaces)
echo "Updating CUPS config..."
sudo systemctl stop cups

sudo tee /etc/cups/printers.conf << PRINTERS
<DefaultPrinter Pack Printer>
Info Pack Printer
DeviceURI $ZEBRA_URI
State Idle
StateTime 0
Type 8
Accepting Yes
Shared No
JobSheets none none
QuotaPeriod 0
PageLimit 0
KLimit 0
OpPolicy default
ErrorPolicy stop-printer
</DefaultPrinter>
PRINTERS

sudo systemctl start cups
sleep 3

# Send ZPL label configuration
# 4x2 inch labels, thermal transfer, speed 4, darkness 15
echo "Configuring label settings..."
printf '^XA\n^PW812\n^LL406\n^MNY\n^MTT\n^PR4\n^MD15\n^LH0,0\n^PON\n^XZ' \
  | lp -d "Pack Printer" -o raw
sleep 2

# Print test label
echo "Printing test label..."
printf '^XA^FO50,50^ADN,36,20^FDPack Printer OK^FS^XZ' \
  | lp -d "Pack Printer" -o raw

echo "=== Done! Printer is ready. ==="
