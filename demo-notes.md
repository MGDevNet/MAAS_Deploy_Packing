# Example Co Packing Station Kiosk — Team Demo Guide

## Pre-Demo Checklist

```bash
# Verify MAAS is running
sudo maas status

# Verify nginx is serving files
curl -I http://10.0.50.99/qz-tray.jar
curl -I http://10.0.50.99/change-printer.sh
curl -I http://10.0.50.99/printer-watchdog.sh
curl -I http://10.0.50.99/google-chrome-stable_current_amd64.deb

# Verify MeshCentral is up
# Open https://10.0.50.30:4430
```

- Zebra ZD421 printer connected via USB and powered on
- Labels loaded in printer
- Packing station machines powered off and ready

---

## Demo Script (~45 minutes)

### 1. Project Overview (5 min)

**Problem solved:**
- Packing stations previously required manual Windows setup
- No remote management
- Printer configuration was manual and error-prone

**Solution:**
- Fully automated bare-metal deployment via MAAS
- Ubuntu kiosk → Chrome → packing.example.com
- Zebra printer auto-configured
- MeshCentral for remote management
- Entire setup: ~20 minutes, zero manual steps

---

### 2. Show MAAS UI (3 min)

- Open `http://10.0.50.99:5240/MAAS`
- Show machines list
- Explain: *"MAAS is our bare-metal provisioning system. It PXE boots machines, commissions them, and deploys Ubuntu automatically with all software pre-configured."*

---

### 3. Deploy Machine 1 (start, then explain while running)

**Steps:**
1. Select machine → Take action → **Release** → Quick erase → Release
2. Power on to wipe → wait for **Ready**
3. Select → **Deploy**
4. OS: Ubuntu 22.04 LTS
5. Paste `cloud-init/kiosk-cloud-init.yaml` into user data
6. Click **Deploy machine**
7. Power on manually

**Say while deploying:**
> *"The machine is now PXE booting from MAAS. It will install Ubuntu, then our cloud-init script automatically installs Chrome kiosk, QZ Tray for label printing, MeshCentral agent, and configures the Zebra printer. No manual steps needed."*

---

### 4. Deploy Machines 2 and 3 (parallel)

Start deploy on machines 2 and 3 while machine 1 is deploying.

> *"We can deploy multiple machines simultaneously. MAAS handles them all in parallel."*

---

### 5. First Machine Boots (~20 min after deploy)

Show:
- Chrome opens fullscreen → packing.example.com
- No desktop, no taskbar, completely locked down
- Machine is fully operational

---

### 6. Printer Demo

**Print a label from the web app:**
- Show packing.example.com
- Trigger a label print
- Zebra prints 4x2 label

**Printer swap demo:**
```bash
# SSH in or use MeshCentral terminal
sudo bash /home/ubuntu/change-printer.sh
```
- Show it auto-detects serial, updates config, prints test label
- Explain watchdog: *"The printer watchdog runs every 30 seconds. If someone swaps the printer, it detects the serial number change and auto-reconfigures — no manual intervention needed."*

---

### 7. Remote Management Demo

**In MeshCentral (https://10.0.50.30:4430):**
1. Show all 3 machines registered automatically
2. Remote desktop into a machine
3. Open terminal remotely
4. Reboot machine remotely
5. Show it comes back up in kiosk mode

> *"All machines register with MeshCentral automatically. We can remotely access, reboot, or troubleshoot any packing station without physically touching it."*

---

### 8. Move to Production VLAN

> *"After deployment on VLAN 50, we just plug the machine into VLAN 70 — the production packing network. It gets a new IP from Meraki DHCP automatically and keeps working."*

- Unplug from VLAN 50 port
- Plug into VLAN 70 port
- Machine gets 10.0.70.x IP
- Chrome kiosk still works
- MeshCentral reconnects via inter-VLAN routing

---

## Key Points

| Point | Detail |
|-------|--------|
| Zero touch | No manual config after deploy trigger |
| Consistent | Every machine identical |
| Scalable | Same process for 10, 20, 50 machines |
| Recoverable | Redeploy in 20 min if machine breaks |
| Remote | MeshCentral for all management |
| Printer swap | One command, auto-detected |

---

## Q&A Answers

**Q: Machine breaks?**
> Redeploy from MAAS in ~20 minutes, perfect state restored.

**Q: Printer breaks?**
> Plug in new same-model Zebra. Watchdog auto-detects in 30 seconds, or run `sudo bash change-printer.sh` manually.

**Q: More machines?**
> Add MAC to MAAS, PXE boot, deploy. Same every time.

**Q: Other locations?**
> Yes — MAAS can be replicated at any warehouse. Cloud-init works anywhere with internet.

**Q: Ubuntu version?**
> Ubuntu 20.04, 22.04, and 24.04 all work with the same script.
