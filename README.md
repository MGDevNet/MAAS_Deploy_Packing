# Example Co Packing Station Kiosk

Automated bare-metal deployment of Ubuntu kiosk machines for Example Co packing stations using MAAS.

## Overview

Zero-touch deployment of a packing station:
- PXE boot + OS install via MAAS
- Chrome kiosk → `http://packing.example.com`
- Zebra ZD421 label printer, auto-configured (4×2 in labels)
- QZ Tray print bridge (custom jar)
- MeshCentral remote management agent
- Automatic printer-swap detection

## Architecture

```
┌─────────────────────────────────────────────────────┐
│                 VLAN 50 (10.0.50.0/24)               │
│                                                     │
│  MAAS Server (10.0.50.99)                           │
│  ├── nginx :80   → serves files to machines         │
│  ├── TFTP  :69   → PXE boot files                   │
│  ├── DHCP        → 10.0.50.50–70 (provisioning)     │
│  └── API   :5240 → machine management               │
│                                                     │
│  MeshCentral (10.0.50.30:4430)                      │
└─────────────────────────────────────────────────────┘
                         │  deploy
                         ▼
┌─────────────────────────────────────────────────────┐
│              VLAN 70 (10.0.70.0/24)                │
│                                                     │
│  Packing Station (moved here after deploy)          │
│  ├── Ubuntu 20.04 / 22.04 / 24.04 LTS               │
│  ├── openbox + lightdm (gdm3 masked)                │
│  ├── Chrome kiosk → packing.example.com             │
│  ├── QZ Tray at /opt/qz-tray (port 8182)            │
│  ├── Zebra ZD421 USB → "Pack Printer"               │
│  └── MeshCentral agent → 10.0.50.30                 │
└─────────────────────────────────────────────────────┘
```

Netplan is set to DHCP on all `en*` interfaces, so a machine gets a
correct IP on whichever VLAN it is plugged into after deployment.

## ⚠️ QZ Tray — Critical Notes

The custom QZ Tray jar (Spring Boot 1.5.7) is fragile. Two rules:

**1. Never run the raw jar.**
`java -jar /home/ubuntu/qz-tray.jar` is unstable — observed dying
anywhere from 2 hours to 3 days with no error. Always install the
proper QZ Tray package first (bundled JRE, launcher, correct JVM
flags), then swap in the custom jar.

```bash
wget -O - qz.sh | sudo bash          # installs stock 2.2.6 to /opt/qz-tray
sudo cp /opt/qz-tray/qz-tray.jar /opt/qz-tray/qz-tray.jar.stock
sudo wget http://10.0.50.99/qz-tray.jar -O /opt/qz-tray/qz-tray.jar
```

**2. Ownership and permissions are mandatory.**
If `/opt/qz-tray` is owned by `root`, or the jar is not executable,
QZ Tray **hangs silently at startup** — no crash, no error, never
binds port 8182. This is the single most common failure.

```bash
sudo chown -R ubuntu:ubuntu /opt/qz-tray
sudo chown -R ubuntu:ubuntu /srv/qz
sudo chmod 755 /opt/qz-tray/qz-tray.jar
```

Other requirements:
- `trayer` must be running before QZ Tray (it needs a system tray)
- `/usr/local/bin/gconftool-2` stub is needed (gconf2 removed in 24.04)
- Launch via `/opt/qz-tray/qz-tray`, never `java -jar`

Run `scripts/kiosk-check.sh` to verify all of the above at a glance.

## Prerequisites

### MAAS Laptop (10.0.50.99)
- MAAS 3.7+ (snap)
- nginx serving `/home/itadmin/` on port 80
- Files present in `/home/itadmin/`:

| File | Source |
|------|--------|
| `qz-tray.jar` | Custom build from dev team (17 MB) |
| `qz-tray-arm64.tar.gz` | `cd /opt && tar -czf qz-tray-arm64.tar.gz qz-tray/` from a working Pi |
| `change-printer.sh` | This repo |
| `printer-watchdog.sh` | This repo |
| `kiosk-check.sh` | This repo |

### Packing Station
- x86_64 UEFI machine (or Raspberry Pi 5 for arm64)
- USB port for Zebra ZD421
- Network-boot capable NIC
- Internet access during cloud-init (Chrome + QZ Tray downloads)

## Quick Start

### 1. Set up the MAAS laptop

```bash
sudo apt-get install -y nginx
sudo cp maas/nginx-scripts.conf /etc/nginx/sites-available/scripts
sudo ln -sf /etc/nginx/sites-available/scripts /etc/nginx/sites-enabled/scripts
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl enable nginx && sudo systemctl restart nginx
chmod o+x /home/itadmin

cp scripts/change-printer.sh scripts/printer-watchdog.sh scripts/kiosk-check.sh /home/itadmin/

sudo cp maas/curtin_userdata_custom /var/snap/maas/common/preseeds/curtin_userdata_custom

maas itadmin node-scripts create \
  name="10-fix-disk-byid" \
  type=commissioning \
  script@=scripts/fix-byid.sh
```

### 2. Add machine to MAAS
MAAS UI → Machines → Add machine → enter MAC, power type **Manual** → Commission.

### 3. Deploy
Select Ubuntu 20.04 / 22.04 / 24.04, paste `cloud-init/kiosk-cloud-init.yaml`
into the user-data field, deploy, power on. Takes ~20 minutes.

### 4. Move to production
Unplug from VLAN 50, plug into VLAN 70. DHCP gives it a new IP; the kiosk
keeps working and MeshCentral reconnects via inter-VLAN routing.

## Printer Management

**Swap a printer** (same model, different serial):
```bash
sudo bash /home/ubuntu/change-printer.sh
```

**Automatic detection**: `printer-watchdog.sh` runs every 30 s via cron.
It compares the connected Zebra's USB serial against `printers.conf` and
only reconfigures when they differ — so CUPS is never restarted needlessly.

**Label settings** (applied via ZPL, stored in printer memory):

| Setting | Value | ZPL |
|---------|-------|-----|
| Width | 4 in | `^PW812` |
| Height | 2 in | `^LL406` |
| Media | Labels with gaps | `^MNY` |
| Mode | Thermal transfer | `^MTT` |
| Speed | 4 in/s | `^PR4` |
| Darkness | 15 | `^MD15` |
| Offsets | 0,0 | `^LH0,0` |

## Health Check

```bash
wget http://10.0.50.99/kiosk-check.sh -O ~/kiosk-check.sh && bash ~/kiosk-check.sh
```

Verifies QZ Tray install/ownership/permissions/runtime, printer serial match,
kiosk browser, display manager, autostart ordering, watchdog cron, MeshCentral.

## Compatibility

| Ubuntu | Chrome | QZ Tray | Printer | Status |
|--------|--------|---------|---------|--------|
| 20.04 LTS | ✅ | ✅ | ✅ | Working |
| 22.04 LTS | ✅ | ✅ | ✅ | Working |
| 24.04 LTS | ✅ | ✅ | ✅ | Working |

Raspberry Pi 5 (arm64) uses `cloud-init/kiosk-cloud-init-arm64.yaml`
flashed to the SD card at `/boot/firmware/user-data` (no MAAS — Pi 5
network boot via MAAS requires community UEFI firmware and is fragile).

## Known Issues & Fixes

| Issue | Fix |
|-------|-----|
| QZ Tray hangs, never binds 8182 | `/opt/qz-tray` owned by root or jar not executable → `chown -R ubuntu:ubuntu` + `chmod 755` |
| QZ Tray dies after hours | Raw `java -jar` method → use proper install + launcher |
| `gconftool-2: not found` | gconf2 removed in 24.04 → install the stub (in cloud-init) |
| `chromium-browser` needs snap store | Snap wrapper → use Google Chrome `.deb` from `dl.google.com` |
| `lpadmin` rejects "Pack Printer" | Names with spaces → edit `printers.conf` directly |
| `FileNotFoundError: /dev/disk/by-id/` | SSD with fake serial (e.g. `AA2021111107`) → run `10-fix-disk-byid` commissioning script |
| Machine keeps VLAN 50 IP after move | Static netplan from curtin → cloud-init rewrites netplan to DHCP on `en*` |
| Meraki won't PXE boot machines | Meraki MX105 does not reliably forward options 66/67 → MAAS owns DHCP for 10.0.50.50–70 |
| `Error determining BMC task queue` (UnroutablePowerWorkflowException) on deploy | MAAS Temporal power-routing lost the BMC→rack association (common after a restart/fresh install, even for manual power). Fix: `maas itadmin machine update <system_id> power_type=manual power_parameters='{}'` to rebuild the routing |

## Project Structure

```
example-kiosk/
├── README.md
├── .gitignore
├── .gitlab-ci.yml
├── cloud-init/
│   ├── kiosk-cloud-init.yaml         # x86_64 (MAAS user-data)
│   └── kiosk-cloud-init-arm64.yaml   # Raspberry Pi 5 (SD /boot/firmware/user-data)
├── maas/
│   ├── curtin_userdata_custom        # curtin preseed
│   └── nginx-scripts.conf            # nginx file server config
├── scripts/
│   ├── change-printer.sh             # manual printer swap
│   ├── printer-watchdog.sh           # auto printer detection (cron, 30 s)
│   ├── kiosk-check.sh                # health check / diagnostics
│   └── fix-byid.sh                   # MAAS commissioning fix for generic SSDs
└── docs/
    ├── architecture.html             # standalone visual architecture page (open in any browser)
    └── maas-setup.md                 # MAAS install & config guide
```

## Architecture Diagram

`docs/architecture.html` is a self-contained page (no dependencies, works
offline) showing the system layout, deployment pipeline, runtime stack, and
the known-issues table. Open it directly in a browser or host it anywhere.

## Remote Management

MeshCentral at `https://10.0.50.30:4430` — remote desktop, terminal,
reboot, file transfer. All machines register automatically at deploy.
