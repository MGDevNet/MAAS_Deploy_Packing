#!/bin/bash
# =============================================================
# Example Co Kiosk - Health Check Script
# Usage: bash kiosk-check.sh
#
# Verifies QZ Tray install/runtime, printer, kiosk browser,
# display manager, autostart, watchdog, and MeshCentral.
#
# Flags the two known silent-failure root causes:
#   1. /opt/qz-tray owned by root  -> QZ Tray hangs, never binds 8182
#   2. qz-tray.jar not executable  -> same silent hang
# =============================================================

PASS="✅"
FAIL="❌"
WARN="⚠️ "

echo "════════════════════════════════════════════════"
echo "  KIOSK HEALTH CHECK — $(hostname)"
echo "  $(date)"
echo "════════════════════════════════════════════════"
echo ""

# ── System ───────────────────────────────────────────────────
echo "── SYSTEM ──"
echo "OS:      $(lsb_release -ds 2>/dev/null || grep PRETTY_NAME /etc/os-release | cut -d'"' -f2)"
echo "Arch:    $(uname -m)"
echo "Uptime:  $(uptime -p)"
echo "IP:      $(hostname -I | awk '{print $1}')"
echo ""

# ── QZ Tray install ──────────────────────────────────────────
echo "── QZ TRAY INSTALL ──"
if [ -d /opt/qz-tray ]; then
  echo "$PASS Proper install at /opt/qz-tray"

  OWNER=$(stat -c '%U' /opt/qz-tray)
  if [ "$OWNER" = "root" ]; then
    echo "$FAIL Owned by root — WILL HANG SILENTLY"
    echo "     Fix: sudo chown -R \$USER:\$USER /opt/qz-tray"
  else
    echo "$PASS Owned by: $OWNER"
  fi

  if [ -x /opt/qz-tray/qz-tray.jar ]; then
    echo "$PASS Jar is executable"
  else
    echo "$FAIL Jar NOT executable — WILL HANG SILENTLY"
    echo "     Fix: sudo chmod 755 /opt/qz-tray/qz-tray.jar"
  fi

  JARSIZE=$(stat -c '%s' /opt/qz-tray/qz-tray.jar 2>/dev/null)
  if [ "$JARSIZE" = "17080250" ]; then
    echo "$PASS Custom jar in place (17MB)"
  elif [ "${JARSIZE:-0}" -gt 40000000 ] 2>/dev/null; then
    echo "$WARN Stock jar in place (42MB) — web app may not connect"
  else
    echo "$WARN Unexpected jar size: ${JARSIZE:-none}"
  fi

  [ -d /opt/qz-tray/runtime ] && echo "$PASS Bundled Java runtime present" \
                              || echo "$FAIL No bundled runtime"
else
  echo "$FAIL NO /opt/qz-tray — raw jar method (UNSTABLE)"
  ls -la /home/*/qz-tray.jar 2>/dev/null | sed 's/^/     /'
fi
echo ""

# ── QZ Tray runtime ──────────────────────────────────────────
echo "── QZ TRAY RUNTIME ──"
if pgrep -f "qz-tray.jar" > /dev/null; then
  echo "$PASS QZ Tray process running"
  ps aux | grep "qz-tray" | grep -v grep | grep java | sed 's/^/     /'
else
  echo "$FAIL QZ Tray NOT running"
fi

if ss -tlnp 2>/dev/null | grep -qE ":8181|:8182"; then
  echo "$PASS Listening on WebSocket port:"
  ss -tlnp 2>/dev/null | grep -E ":8181|:8182" | sed 's/^/     /'
else
  echo "$FAIL NOT listening on 8181/8182 — web app cannot connect"
fi
echo ""

# ── QZ Tray dependencies ─────────────────────────────────────
echo "── QZ TRAY DEPENDENCIES ──"
[ -x /usr/local/bin/gconftool-2 ] && echo "$PASS gconftool-2 stub present" \
                                  || echo "$WARN gconftool-2 stub missing"
pgrep trayer > /dev/null && echo "$PASS trayer running (system tray)" \
                         || echo "$WARN trayer NOT running"
[ -d /srv/qz/ssl ] && echo "$PASS SSL certs at /srv/qz/ssl" \
                   || echo "$WARN No /srv/qz/ssl (may be OK)"
echo ""

# ── Printer ──────────────────────────────────────────────────
echo "── PRINTER ──"
if lsusb 2>/dev/null | grep -qi zebra; then
  echo "$PASS Zebra detected on USB:"
  lsusb | grep -i zebra | sed 's/^/     /'
else
  echo "$FAIL No Zebra printer on USB"
fi

if lpstat -p 2>/dev/null | grep -q "Pack Printer"; then
  STATUS=$(lpstat -p "Pack Printer" 2>/dev/null)
  if echo "$STATUS" | grep -qi "disabled"; then
    echo "$FAIL Pack Printer DISABLED"
    echo "     Fix: sudo cupsenable \"Pack Printer\""
    echo "$STATUS" | sed 's/^/     /'
  else
    echo "$PASS Pack Printer enabled"
    echo "$STATUS" | sed 's/^/     /'
  fi
else
  echo "$FAIL Pack Printer not configured in CUPS"
fi

CONF_SERIAL=$(grep -i DeviceURI /etc/cups/printers.conf 2>/dev/null | grep -oP 'serial=\K[^&\s]+')
LIVE_SERIAL=$(lpinfo -v 2>/dev/null | grep -i zebra | grep -oP 'serial=\K[^&\s]+')
if [ -n "$CONF_SERIAL" ] && [ -n "$LIVE_SERIAL" ]; then
  if [ "$CONF_SERIAL" = "$LIVE_SERIAL" ]; then
    echo "$PASS Serial matches: $LIVE_SERIAL"
  else
    echo "$FAIL Serial MISMATCH — configured:$CONF_SERIAL actual:$LIVE_SERIAL"
    echo "     Fix: sudo bash change-printer.sh"
  fi
fi
echo ""

# ── Kiosk browser ────────────────────────────────────────────
echo "── KIOSK BROWSER ──"
if pgrep -f "chrome.*kiosk" > /dev/null || pgrep -f "chromium.*kiosk" > /dev/null \
   || pgrep -f "chromium.*--app" > /dev/null; then
  echo "$PASS Kiosk browser running"
  pgrep -a chrome 2>/dev/null | head -1 | cut -c1-100 | sed 's/^/     /'
  pgrep -a chromium 2>/dev/null | head -1 | cut -c1-100 | sed 's/^/     /'
else
  echo "$FAIL No kiosk browser running"
fi
echo ""

# ── Display manager ──────────────────────────────────────────
echo "── DISPLAY MANAGER ──"
DM=$(cat /etc/X11/default-display-manager 2>/dev/null)
echo "Default DM: ${DM:-unknown}"
systemctl is-active lightdm &>/dev/null && echo "$PASS lightdm active" \
                                        || echo "$WARN lightdm not active"
systemctl is-enabled gdm3 &>/dev/null && echo "$WARN gdm3 still enabled" \
                                      || echo "$PASS gdm3 masked/disabled"
echo ""

# ── Autostart ────────────────────────────────────────────────
echo "── AUTOSTART ──"
AS="$HOME/.config/openbox/autostart"
if [ -f "$AS" ]; then
  echo "$PASS openbox autostart exists"
  if grep -q "java -jar" "$AS"; then
    echo "$FAIL Uses raw 'java -jar' — UNSTABLE"
    echo "     Should launch: /opt/qz-tray/qz-tray"
  fi
  DUPES=$(grep -c "/opt/qz-tray/qz-tray" "$AS")
  if [ "$DUPES" -gt 1 ]; then
    echo "$FAIL QZ Tray listed $DUPES times — duplicate launches"
  elif [ "$DUPES" = "1" ]; then
    echo "$PASS QZ Tray launched via proper launcher (once)"
  fi
  grep -q "trayer" "$AS" && echo "$PASS trayer in autostart" \
                         || echo "$WARN trayer not in autostart"
else
  echo "$WARN No openbox autostart (may use .desktop entries)"
  ls "$HOME"/.config/autostart/*.desktop 2>/dev/null | sed 's/^/     /'
fi
echo ""

# ── Printer watchdog ─────────────────────────────────────────
echo "── PRINTER WATCHDOG ──"
if crontab -l 2>/dev/null | grep -q printer-watchdog; then
  echo "$PASS Watchdog cron installed"
  crontab -l 2>/dev/null | grep printer-watchdog | sed 's/^/     /'
else
  echo "$WARN No printer watchdog cron"
fi
echo ""

# ── Remote management ────────────────────────────────────────
echo "── REMOTE MGMT ──"
if systemctl is-active meshagent &>/dev/null; then
  echo "$PASS MeshCentral agent active"
elif pgrep -f meshagent > /dev/null; then
  echo "$PASS MeshCentral agent running"
else
  echo "$WARN MeshCentral agent not running"
fi
echo ""

echo "════════════════════════════════════════════════"
echo "  Check complete"
echo "════════════════════════════════════════════════"
