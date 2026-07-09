# Example Co Packing Station Kiosk — Team Demo Guide

## Pre-Demo Checklist

On the MAAS laptop:
```bash
sudo maas status

# nginx must be serving all required files
curl -I http://10.0.50.99/qz-tray.jar
curl -I http://10.0.50.99/change-printer.sh
curl -I http://10.0.50.99/printer-watchdog.sh
curl -I http://10.0.50.99/kiosk-check.sh
```

- MeshCentral reachable at `https://10.0.50.30:4430`
- Zebra ZD421 connected via USB, powered on, labels loaded
- Packing station machines powered off, MACs already added to MAAS

---

## Demo Script (~45 minutes)

### 1. Project overview (5 min)

**Before:** manual Windows setup per station, no remote management,
printer config done by hand and error-prone.

**After:** zero-touch deployment. Machine PXE boots, installs Ubuntu,
self-configures into a locked-down Chrome kiosk with label printing and
remote management. ~20 minutes, no manual steps after clicking Deploy.

### 2. Show MAAS (3 min)

Open `http://10.0.50.99:5240/MAAS` → Machines list.

> "MAAS is our bare-metal provisioning system. It PXE boots machines,
> commissions them, and deploys Ubuntu with everything pre-configured."

### 3. Deploy machine 1 — then explain while it runs

1. Select machine → Release → Quick erase
2. Power on to wipe → wait for **Ready**
3. Deploy → Ubuntu 24.04 LTS
4. Paste `cloud-init/kiosk-cloud-init.yaml` into user data
5. Deploy machine → power on manually

> "cloud-init installs the desktop stack, Chrome kiosk, QZ Tray print
> bridge, MeshCentral agent, and configures the Zebra printer with the
> right label size — all without us touching it."

### 4. Deploy machines 2 and 3 in parallel

> "MAAS handles multiple deployments simultaneously."

### 5. First machine boots (~20 min)

- Chrome opens fullscreen on `packing.example.com`
- No desktop, no taskbar, no address bar
- Fully locked down

### 6. Printer demo

Print a real label from the web app. Then show the swap workflow:

```bash
sudo bash /home/ubuntu/change-printer.sh
```

> "The watchdog runs every 30 seconds. It compares the connected printer's
> USB serial to the configured one. Swap the printer and it reconfigures
> itself automatically — nobody has to log in."

### 7. Health check

```bash
bash /home/ubuntu/kiosk-check.sh
```

Walk through the output — QZ Tray install, ownership, ports, printer
serial match, browser, autostart, watchdog, MeshCentral.

### 8. Remote management

In MeshCentral (`https://10.0.50.30:4430`):
- All machines registered automatically
- Remote desktop into one
- Open a terminal
- Reboot remotely, show it returns to kiosk

### 9. Move to production VLAN

> "After deploy on VLAN 50, we plug the machine into VLAN 70. Netplan is
> set to DHCP on all ethernet, so it picks up a production IP and keeps
> working. MeshCentral reconnects over inter-VLAN routing."

---

## Key Points

| Point | Detail |
|-------|--------|
| Zero touch | No manual config after clicking Deploy |
| Consistent | Every machine identical |
| Scalable | Same process for 3 or 50 machines |
| Recoverable | Redeploy in ~20 min restores a perfect state |
| Remote | MeshCentral for everything |
| Printer swap | Auto-detected within 30 seconds |
| Diagnosable | `kiosk-check.sh` gives a full status in one command |

---

## Hard-Won Lessons (worth mentioning)

- **QZ Tray must use the proper install**, not `java -jar`. The raw jar
  dies unpredictably (2 hours to 3 days).
- **`/opt/qz-tray` must be owned by `ubuntu` with the jar executable.**
  Owned by root, QZ Tray hangs silently — no error, never opens port 8182.
  This cost us three broken stations before we found it.
- **Google Chrome `.deb`, never `chromium-browser`** — the latter is a
  snap wrapper that needs the snap store at install time.
- **`lpadmin` rejects printer names with spaces** — `printers.conf` has to
  be written directly for "Pack Printer".
- **Meraki MX105 won't forward PXE options 66/67 reliably** — MAAS owns
  DHCP for the 10.0.50.50–70 provisioning range.

---

## Q&A

**Machine breaks?** Redeploy from MAAS, ~20 minutes, perfect state.

**Printer breaks?** Plug in a new same-model Zebra. The watchdog detects
the serial change within 30 seconds and reconfigures. Or run
`sudo bash change-printer.sh` manually.

**More machines?** Add the MAC to MAAS, PXE boot, deploy. Same every time.

**Other warehouses?** Replicate the MAAS laptop. cloud-init works anywhere
with internet.

**Ubuntu version?** 20.04, 22.04, and 24.04 all work with the same script.
