# MAAS_Deploy_Packing

Zero-touch deployment of Ubuntu kiosk machines for Example Co packing stations
using MAAS. MAAS provisions the OS; cloud-init builds a locked-down Chrome
kiosk with Zebra label printing, QZ Tray, self-healing watchdog, and remote
management — no manual steps after clicking Deploy.

## Architecture

- **MAAS server**: 10.0.50.99 (DHCP, TFTP, nginx file server, API)
- **MeshCentral**: 10.0.50.30 (remote desktop/terminal/reboot)
- **Kiosk URL**: http://packing.example.com
- **Printer**: Zebra ZD421 USB, "Pack Printer", 4x2 ZPL labels
- **OS**: Ubuntu 20.04 / 22.04 / 24.04 LTS (same cloud-init)
- **VLAN 50** (10.0.50.0/24): provisioning + management (MAAS owns DHCP .50-.70)
- **VLAN 70** (10.0.70.0/24): production; machines move here after deploy

Netplan is set to DHCP on all `en*` so a machine works on whatever VLAN it's
plugged into.

## Runtime self-healing

`kiosk-watchdog.sh` runs from openbox autostart. It performs the initial
launch (trayer -> QZ Tray -> Chrome) and then loops every ~5s: if QZ Tray
(port 8182) or the Chrome kiosk process is down, it restarts it. Chrome is
launched with the password manager and autofill disabled (flags + a managed
policy file at /etc/opt/chrome/policies/managed/kiosk.json).

## QZ Tray — critical notes

The custom QZ Tray jar (Spring Boot 1.5.7) is fragile:

1. **Never run the raw jar.** `java -jar qz-tray.jar` dies unpredictably
   (2 hours to 3 days). Install stock QZ Tray 2.2.6 first (`qz.sh`), then swap
   in the custom jar.
2. **Ownership + perms are mandatory.** If `/opt/qz-tray` is owned by root, or
   the jar isn't executable, QZ Tray hangs silently at startup — no crash, no
   error, never binds 8182.
   ```bash
   sudo chown -R ubuntu:ubuntu /opt/qz-tray
   sudo chmod 755 /opt/qz-tray/qz-tray.jar
   ```
3. `trayer` must run before QZ Tray; the `/usr/local/bin/gconftool-2` stub is
   needed (gconf2 removed in 24.04). Launch via `/opt/qz-tray/qz-tray`.

Run `scripts/kiosk-check.sh` to verify all of the above at a glance.

## Printer

Swap: `sudo bash /home/ubuntu/change-printer.sh`. The watchdog cron
(`printer-watchdog.sh`, every 30s, as ubuntu) auto-detects a serial change and
reconfigures. Label config via ZPL: `^PW812^LL406^MNY^MTT^PR4^MD15^LH0,0^PON`
(4x2 in, thermal transfer, speed 4, darkness 15). Chinese fonts + a faster SGD
speed are loaded by `install-chinese-fonts.sh`.

## Project structure

```
MAAS_Deploy_Packing/
├── README.md
├── .gitignore
├── .gitlab-ci.yml                 # runs on company GitLab; GitHub ignores it
├── cloud-init/
│   └── kiosk-cloud-init.yaml      # paste into MAAS cloud-init user data
├── maas/
│   ├── curtin_userdata_custom     # curtin preseed
│   └── nginx-scripts.conf         # nginx file-server config
├── scripts/
│   ├── change-printer.sh          # manual printer swap
│   ├── printer-watchdog.sh        # auto printer detection (cron, 30s, uses sudo)
│   ├── kiosk-watchdog.sh          # self-healing Chrome + QZ Tray
│   ├── kiosk-check.sh             # health check / diagnostics
│   └── fix-byid.sh                # MAAS commissioning fix for generic SSDs
└── docs/
    └── maas-setup.md              # MAAS install & file-serving guide
```

## Known issues & fixes

| Symptom | Fix |
|---------|-----|
| QZ Tray hangs, never binds 8182 | /opt/qz-tray owned by root or jar not executable -> chown ubuntu + chmod 755 |
| QZ Tray dies after hours | raw java -jar -> proper install + launcher |
| gconftool-2 not found | gconf2 removed in 24.04 -> install the stub (in cloud-init) |
| chromium needs snap store | use Google Chrome .deb from dl.google.com |
| lpadmin rejects "Pack Printer" | names with spaces -> edit printers.conf directly |
| FileNotFoundError /dev/disk/by-id/ | fake SSD serial -> 10-fix-disk-byid commissioning script |
| Machine keeps VLAN 50 IP after move | static netplan -> cloud-init rewrites to DHCP on en* |
| Printer swap not detected | watchdog needs sudo for lpinfo & printers.conf |
| Edited fonts script not reaching machines | was served via stale Files API -> now served via nginx |
| Error determining BMC task queue | machine update <id> power_type=manual power_parameters='{}' |
| Meraki won't PXE boot | MX105 won't forward options 66/67 -> MAAS owns DHCP for .50-.70 |

## Deploy checklist (MAAS laptop)

Before deploying, confirm nginx serves everything:

```bash
for f in qz-tray.jar change-printer.sh printer-watchdog.sh kiosk-check.sh \
         kiosk-watchdog.sh install-chinese-fonts.sh; do
  curl -fsI "http://10.0.50.99/$f" >/dev/null && echo "OK   $f" || echo "MISS $f"
done
```
