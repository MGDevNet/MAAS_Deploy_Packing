# Example Co Packing Station Kiosk Deployment

Automated bare-metal deployment of Ubuntu kiosk machines for Example Co packing stations using MAAS.

## Overview

This project automates the full lifecycle of a packing station:
- PXE boot and OS installation via MAAS
- Kiosk configuration (Chrome → packing.example.com)
- Zebra ZD421 printer setup
- QZ Tray print bridge
- MeshCentral remote management agent
- Automatic printer swap detection

## Architecture

```
┌─────────────────────────────────────────────────────┐
│                   VLAN 50 (10.0.50.0/24)             │
│                                                     │
│  MAAS Server (10.0.50.99)                           │
│  ├── nginx :80  → serves files to machines          │
│  ├── TFTP  :69  → PXE boot files                   │
│  └── API   :5240 → machine management              │
│                                                     │
│  MeshCentral (10.0.50.30:4430)                      │
│  └── remote management for all kiosks              │
└─────────────────────────────────────────────────────┘
                         │
                    (deploy via MAAS)
                         │
┌─────────────────────────────────────────────────────┐
│              VLAN 70 (10.0.70.0/24)                │
│                                                     │
│  Packing Station                                    │
│  ├── Ubuntu 20.04 / 22.04 / 24.04 LTS             │
│  ├── Chrome kiosk → http://packing.example.com     │
│  ├── QZ Tray (print bridge, port 8181)             │
│  ├── Zebra ZD421 USB → "Pack Printer"              │
│  └── MeshCentral agent → 10.0.50.30               │
└─────────────────────────────────────────────────────┘
```

## Network

| VLAN | Subnet | Purpose |
|------|--------|---------|
| 9 | 10.0.50.0/24 | Lab / Management / Provisioning |
| 20 | 10.0.70.0/24 | Production Packing Stations |

MAAS DHCP range: `10.0.50.50 - 10.0.50.70` (provisioning only)

## Prerequisites

### MAAS Laptop (10.0.50.99)
- Ubuntu 24.04
- MAAS 3.7+ snap installed
- nginx serving `/home/itadmin/` at port 80
- Files required in `/home/itadmin/`:
  - `qz-tray.jar` (custom QZ Tray build)
  - `google-chrome-stable_current_amd64.deb`
  - `change-printer.sh`
  - `printer-watchdog.sh`

### Packing Station Hardware
- x86_64 machine with UEFI
- USB port for Zebra printer
- Network boot capable NIC

## Quick Start

### 1. Setup MAAS Laptop

```bash
# Install nginx
sudo apt-get install -y nginx
sudo cp maas/nginx-scripts.conf /etc/nginx/sites-available/scripts
sudo ln -sf /etc/nginx/sites-available/scripts /etc/nginx/sites-enabled/scripts
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl enable nginx && sudo systemctl restart nginx

# Copy files to nginx root
cp scripts/change-printer.sh /home/itadmin/
cp scripts/printer-watchdog.sh /home/itadmin/
# Copy qz-tray.jar and google-chrome-stable_current_amd64.deb manually

# Install curtin preseed
sudo cp maas/curtin_userdata_custom /var/snap/maas/common/preseeds/curtin_userdata_custom

# Upload commissioning script for generic SSDs
maas itadmin node-scripts create \
  name="10-fix-disk-byid" \
  type=commissioning \
  script@=scripts/fix-byid.sh
```

### 2. Add Machine to MAAS

- MAAS UI → Machines → Add machine
- Enter MAC address
- Power type: Manual
- Commission → wait for Ready

### 3. Deploy

- Select machine → Deploy
- OS: Ubuntu (20.04, 22.04, or 24.04)
- Paste `cloud-init/kiosk-cloud-init.yaml` into user data
- Deploy → power on manually
- Wait ~20 minutes

### 4. Move to Production

After deployment completes:
- Unplug from VLAN 50 switch port
- Plug into VLAN 70 switch port
- Machine gets new IP from Meraki DHCP
- Kiosk continues working on production network

## Printer Management

### Swap a printer
```bash
# SSH into machine or use MeshCentral terminal
sudo bash /home/ubuntu/change-printer.sh
```

### Automatic detection
The `printer-watchdog.sh` runs every 30 seconds via cron.
It detects serial number changes and auto-reconfigures only when printer is swapped.

### Label Settings
| Setting | Value |
|---------|-------|
| Size | 4 x 2 inches |
| Media | Labels with gaps |
| Mode | Thermal Transfer |
| Speed | 4 inch/s |
| Darkness | 15 |
| Offsets | 0, 0 |

## Compatibility

| Ubuntu | Chrome | QZ Tray | Printer | Status |
|--------|--------|---------|---------|--------|
| 20.04 LTS | ✅ | ✅ | ✅ | ✅ Working |
| 22.04 LTS | ✅ | ✅ | ✅ | ✅ Working |
| 24.04 LTS | ✅ | ✅ | ✅ | ✅ Working |

## Known Issues & Fixes

### Generic SSD serial numbers
SSDs with fake serials (e.g. `AA2021111107`) don't create `/dev/disk/by-id/` entries.
**Fix:** `scripts/fix-byid.sh` commissioning script creates symlinks manually.

### CUPS printer name with spaces
`lpadmin` rejects printer names with spaces.
**Fix:** Write `printers.conf` directly and restart CUPS.

### Ubuntu 24.04 chromium-browser
`chromium-browser` and `chromium` on 24.04 are snap wrappers requiring internet.
**Fix:** Use Google Chrome `.deb` from `dl.google.com` directly.

## Project Structure

```
example-kiosk/
├── README.md
├── cloud-init/
│   └── kiosk-cloud-init.yaml      # Main deployment cloud-init script
├── maas/
│   ├── curtin_userdata_custom     # Curtin preseed - removes MAAS apt proxy
│   └── nginx-scripts.conf         # nginx config for file serving
├── scripts/
│   ├── change-printer.sh          # Manual printer swap script
│   ├── printer-watchdog.sh        # Auto printer detection (cron)
│   └── fix-byid.sh                # Commissioning fix for generic SSDs
└── docs/
```

## Remote Management

All machines register with MeshCentral automatically.
- URL: `https://10.0.50.30:4430`
- Capabilities: remote desktop, terminal, reboot, file transfer

## Contributing

1. Clone this repo
2. Create a branch for your changes
3. Test on a machine before merging
4. Update README if adding new features
