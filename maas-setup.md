# MAAS Setup Guide

## Fresh MAAS Installation

```bash
# Install PostgreSQL
sudo apt-get update
sudo apt-get install -y postgresql

# Create MAAS database
sudo -u postgres createuser -P maas
# Enter password: PUTPASSWD_HERE
sudo -u postgres createdb -O maas maas

# Install MAAS snap
sudo snap install maas

# Initialize MAAS
sudo maas init region+rack \
  --database-uri "postgres://maas:PUTPASSWD_HERE@/maas" \
  --maas-url http://10.0.50.99:5240/MAAS

# Create admin user
sudo maas createadmin \
  --username admin \
  --password admin123 \
  --email admin@example.org
```

## Login to MAAS CLI

```bash
# Get API key
sudo maas apikey --username admin

# Login
maas login itadmin http://10.0.50.99:5240/MAAS <API_KEY>
```

## Configure DHCP

```bash
# Get rack controller ID
RACK=$(maas itadmin rack-controllers read | python3 -m json.tool | grep '"system_id"' | head -1 | cut -d'"' -f4)

# Enable DHCP on VLAN 50
maas itadmin vlan update 0 5001 dhcp_on=true primary_rack=$RACK

# Create provisioning IP range
maas itadmin ipranges create \
  type=dynamic \
  start_ip=10.0.50.50 \
  end_ip=10.0.50.70 \
  subnet=1
```

## Setup nginx File Server

```bash
sudo apt-get install -y nginx
sudo cp maas/nginx-scripts.conf /etc/nginx/sites-available/scripts
sudo ln -sf /etc/nginx/sites-available/scripts /etc/nginx/sites-enabled/scripts
sudo rm -f /etc/nginx/sites-enabled/default
sudo systemctl enable nginx
sudo systemctl restart nginx

# Set permissions
chmod o+x /home/itadmin
```

## Install Curtin Preseed

```bash
sudo cp maas/curtin_userdata_custom \
  /var/snap/maas/common/preseeds/curtin_userdata_custom
```

## Upload Commissioning Script

```bash
maas itadmin node-scripts create \
  name="10-fix-disk-byid" \
  type=commissioning \
  script@=scripts/fix-byid.sh
```

## Required Files in /home/itadmin/

| File | Source |
|------|--------|
| `qz-tray.jar` | From dev team |
| `google-chrome-stable_current_amd64.deb` | `wget https://dl.google.com/linux/direct/google-chrome-stable_current_amd64.deb` |
| `change-printer.sh` | From this repo |
| `printer-watchdog.sh` | From this repo |

## Deploy a Machine

1. Add machine by MAC address in MAAS UI
2. Commission (PXE boot machine)
3. Deploy with Ubuntu 20.04/22.04/24.04
4. Paste `cloud-init/kiosk-cloud-init.yaml` in user data
5. Power on machine
6. Wait ~20 minutes
7. Machine boots into kiosk

## Move to Production

After deployment:
1. Unplug from VLAN 50 switch port
2. Plug into VLAN 70 switch port
3. Machine gets 10.0.70.x IP automatically
4. Kiosk continues working
