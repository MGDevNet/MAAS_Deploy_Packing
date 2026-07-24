# MAAS Setup Guide

## Files that must be served from the MAAS laptop (/home/itadmin/)

nginx serves /home/itadmin/ at http://10.0.50.99/. These must be present:

| File | Notes |
|------|-------|
| qz-tray.jar | custom 17MB jar (from dev team) |
| change-printer.sh | this repo |
| printer-watchdog.sh | this repo (must have the sudo fix) |
| kiosk-check.sh | this repo |
| kiosk-watchdog.sh | this repo (self-healing Chrome + QZ Tray) |
| install-chinese-fonts.sh | edit this copy; served via nginx so edits take effect |

Font files (Msung.FNT, Msung24BitMapGB2312.FNT, GB.ZSU, Test-UTF8.txt) are
served via the MAAS Files API (they don't change).

## nginx setup

```bash
sudo apt-get install -y nginx
sudo cp maas/nginx-scripts.conf /etc/nginx/sites-available/scripts
sudo ln -sf /etc/nginx/sites-available/scripts /etc/nginx/sites-enabled/scripts
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl enable nginx && sudo systemctl restart nginx
chmod o+x /home/itadmin
```

## Curtin preseed

```bash
sudo cp maas/curtin_userdata_custom /var/snap/maas/common/preseeds/curtin_userdata_custom
```

## Commissioning script for generic SSDs

```bash
maas itadmin node-scripts create name="10-fix-disk-byid" \
  type=commissioning script@=scripts/fix-byid.sh
```

## Deploy

1. MAAS UI -> Machines -> Add machine (MAC, power type Manual) -> Commission
2. Deploy -> Ubuntu 20.04/22.04/24.04
3. Paste cloud-init/kiosk-cloud-init.yaml into the cloud-init user-data field
4. Power on -> ~20 min -> boots into kiosk
5. Move machine to VLAN 70 (production); DHCP gives it a new IP

## Known MAAS issue: BMC task queue

`Error determining BMC task queue for machine <id>` blocks deploy even for
manual-power machines (Temporal routing lost the BMC->rack link). Fix:

```bash
maas itadmin machine update <system_id> power_type=manual power_parameters='{}'
```

If that alone doesn't clear it, restart MAAS and wait 90s before deploying,
or release/re-commission, or delete + re-add the machine by MAC (fresh BMC record).
