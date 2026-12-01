#!/bin/bash
# status.sh — Cek status mining Unmineable di Ubuntu (butuh root untuk journalctl).
# Pakai: sudo bash scripts/status.sh   (dari folder repo)
#        atau: bash /opt/unmineable-miner/status.sh (kalau sudah disalin)
set -uo pipefail
DIR="/opt/unmineable-miner"
CONFIG="$DIR/unmineable-config.conf"

echo "=== Status Unmineable Miner (Ubuntu) ==="
if [ -f "$CONFIG" ]; then
    # shellcheck disable=SC1090
    source "$CONFIG"
    echo "Pool   : ${POOL:-rx.unmineable.com:3333} (${ALGO:-rx/0})"
    echo "Payout : ${PAYOUT_COIN:-BTC} -> ${WALLET:-[belum diisi]}"
    echo "Worker : ${WORKER:-[belum diisi]}"
    echo "Thread : ${THREADS:-auto} (auto = total core - 2)"
else
    echo "Config tidak ditemukan: $CONFIG (miner belum ter-install?)"
fi
echo ""
if systemctl is-active --quiet unmineable-miner.service 2>/dev/null; then
    echo "Service : JALAN"
else
    echo "Service : BERHENTI / tidak ada"
fi
if systemctl is-active --quiet unmineable-watchdog.timer 2>/dev/null; then
    echo "Watchdog: JALAN (timer tiap 60 detik)"
else
    echo "Watchdog: BERHENTI / tidak ada"
fi
echo ""
echo "--- Huge pages ---"
sysctl vm.nr_hugepages 2>/dev/null || echo "(tidak bisa dibaca)"
echo ""
echo "--- Hashrate terakhir (dari journal) ---"
journalctl -u unmineable-miner.service --since "30 minutes ago" 2>/dev/null \
    | grep -i -h "H/s" | tail -n 3 \
    || echo "(belum ada data hashrate — miner belum jalan / belum ada share)"
echo ""
echo "--- 10 baris log terakhir ---"
journalctl -u unmineable-miner.service -n 10 --no-pager 2>/dev/null \
    || echo "(log tidak bisa dibaca — jalankan sebagai root: sudo bash $0)"
