#!/bin/bash
# ============================================================================
# uninstall.sh — Hapus Unmineable Miner dari Ubuntu (butuh root).
# ----------------------------------------------------------------------------
# Yang dilakukan:
#   1. Stop + disable service unmineable-miner dan watchdog timer.
#   2. Hapus file systemd service.
#   3. (Opsional, ditanya dulu) Hapus folder /opt/unmineable-miner
#      (binary, config, log, source hasil compile).
#   4. (Opsional, ditanya dulu) Hapus config huge pages
#      /etc/sysctl.d/99-unmineable-hugepages.conf.
#
# Pakai: sudo bash uninstall.sh
# ============================================================================

set -e
trap 'echo "[ERROR] Gagal di baris $LINENO."; exit 1' ERR

INSTALL_DIR="/opt/unmineable-miner"

if [ "$EUID" -ne 0 ]; then
    echo "[ERROR] Harus dijalankan sebagai root: sudo bash uninstall.sh"
    exit 1
fi

echo "=== Uninstall Unmineable Miner ==="
echo "Ini akan menghentikan miner dan menghapus service-nya."
read -r -p "Lanjut uninstall? [y/N] " jawab
case "$jawab" in
    y|Y|ya|YA) ;;
    *)
        echo "Dibatalkan — tidak ada yang diubah."
        exit 0
        ;;
esac

echo "[1/4] Stop + disable service..."
systemctl stop unmineable-miner.service 2>/dev/null || true
systemctl disable unmineable-miner.service 2>/dev/null || true
systemctl stop unmineable-watchdog.timer 2>/dev/null || true
systemctl disable unmineable-watchdog.timer 2>/dev/null || true

echo "[2/4] Hapus file systemd..."
rm -f /etc/systemd/system/unmineable-miner.service
rm -f /etc/systemd/system/unmineable-watchdog.service
rm -f /etc/systemd/system/unmineable-watchdog.timer
systemctl daemon-reload

echo "[3/4] Folder install $INSTALL_DIR ..."
read -r -p "Hapus folder $INSTALL_DIR (binary + config + log)? [y/N] " jawab2
case "$jawab2" in
    y|Y|ya|YA)
        rm -rf "$INSTALL_DIR"
        echo "Folder dihapus."
        ;;
    *)
        echo "Folder dipertahankan: $INSTALL_DIR"
        ;;
esac

echo "[4/4] Config huge pages /etc/sysctl.d/99-unmineable-hugepages.conf ..."
if [ -f /etc/sysctl.d/99-unmineable-hugepages.conf ]; then
    read -r -p "Hapus config huge pages? [y/N] " jawab3
    case "$jawab3" in
        y|Y|ya|YA)
            rm -f /etc/sysctl.d/99-unmineable-hugepages.conf
            sysctl -w vm.nr_hugepages=0 2>/dev/null || true
            echo "Config huge pages dihapus."
            ;;
        *)
            echo "Config huge pages dipertahankan."
            ;;
    esac
else
    echo "(tidak ada config huge pages)"
fi

echo ""
echo "=== UNINSTALL SELESAI ==="
echo "Wallet / saldo kamu tetap aman — saldo ada di pool Unmineable,"
echo "bukan di mesin ini. Cek di https://unmineable.com/ (pakai alamat wallet kamu)."
