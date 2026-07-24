#!/bin/bash
# =============================================================
# Example Co - Kiosk Watchdog
# Keeps QZ Tray and Chrome alive. If either dies (crash or an
# accidental close), it relaunches them in the correct order.
#
# Runs as the ubuntu user inside the openbox session.
# Launch from openbox autostart:  /home/ubuntu/kiosk-watchdog.sh &
# =============================================================

export DISPLAY=:0
export XAUTHORITY=/home/ubuntu/.Xauthority

KIOSK_URL="http://packing.example.com"
CHECK_EVERY=5          # seconds between checks
QZ_PORT=8182

log() { logger -t kiosk-watchdog "$1"; }

start_qz() {
  log "QZ Tray down — starting"
  # trayer must exist for QZ Tray to attach a system tray
  pgrep -f trayer >/dev/null 2>&1 || \
    trayer --edge top --align right --widthtype request --alpha 0 --tint 0x000000 &
  sleep 2
  /opt/qz-tray/qz-tray &
  sleep 5
}

start_chrome() {
  log "Chrome down — starting"
  google-chrome \
    --kiosk \
    --no-sandbox \
    --password-store=basic \
    --disable-infobars \
    --disable-session-crashed-bubble \
    --disable-restore-session-state \
    --noerrdialogs \
    --disable-translate \
    --no-first-run \
    --disable-save-password-bubble \
    --disable-features=TranslateUI,PasswordManager,PasswordLeakDetection,AutofillServerCommunication \
    --disk-cache-dir=/dev/null \
    "$KIOSK_URL" &
  sleep 3
}

qz_up()     { ss -tlnp 2>/dev/null | grep -q ":$QZ_PORT "; }
chrome_up() { pgrep -f "chrome .*--kiosk" >/dev/null 2>&1; }

# Give the desktop session a moment on first launch
sleep 10

while true; do
  # QZ Tray first — Chrome's page depends on it
  if ! qz_up; then
    start_qz
  fi

  if ! chrome_up; then
    start_chrome
  fi

  sleep "$CHECK_EVERY"
done
