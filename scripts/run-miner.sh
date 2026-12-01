#!/bin/bash
# run-miner.sh — Dijalankan oleh systemd (unmineable-miner.service).
# Baca config, bangun user pool, jalankan xmrig (foreground).
# Jangan jalankan manual kecuali untuk tes — pakai systemctl.
set -e
DIR="/opt/unmineable-miner"
# shellcheck disable=SC1090
source "$DIR/unmineable-config.conf"

THREADS="${THREADS:-auto}"
if [ "$THREADS" = "auto" ]; then
    TOTAL=$(nproc 2>/dev/null || echo 2)
    if [ "$TOTAL" -ge 6 ]; then THREADS=$((TOTAL - 2));
    elif [ "$TOTAL" -ge 3 ]; then THREADS=$((TOTAL - 1));
    else THREADS=1; fi
fi
USER_POOL="${PAYOUT_COIN}:${WALLET}.${WORKER}"
[ -n "${REFERRAL_CODE:-}" ] && USER_POOL="$USER_POOL #${REFERRAL_CODE}"

exec "$DIR/xmrig-bin" -o "${POOL:-rx.unmineable.com:3333}" -a "${ALGO:-rx/0}" \
  -u "$USER_POOL" -p "${POOL_PASSWORD:-x}" -k -t "$THREADS" --cpu-no-yield
