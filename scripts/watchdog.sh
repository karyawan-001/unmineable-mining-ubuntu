#!/bin/bash
# watchdog.sh — Watchdog Unmineable Ubuntu, dijalankan systemd timer tiap 60 detik.
# Restart service kalau 10 menit terakhir tidak ada share "accepted".
LOG="/opt/unmineable-miner/logs/watchdog.log"
mkdir -p "$(dirname "$LOG")"

if ! systemctl is-active --quiet unmineable-miner.service; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Service tidak jalan — lewati (mungkin sengaja di-stop)." >> "$LOG"
    exit 0
fi

if journalctl -u unmineable-miner.service --since "10 minutes ago" 2>/dev/null | grep -qi "accepted"; then
    exit 0
fi

# Cek 2x berturut-turut sebelum restart (file flag).
if [ -f /tmp/unmineable-no-share-flag ]; then
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Tidak ada accepted 2x cek — restart service." >> "$LOG"
    rm -f /tmp/unmineable-no-share-flag
    systemctl restart unmineable-miner.service
else
    touch /tmp/unmineable-no-share-flag
    echo "[$(date '+%Y-%m-%d %H:%M:%S')] Belum ada accepted — pantau 1x lagi." >> "$LOG"
fi
