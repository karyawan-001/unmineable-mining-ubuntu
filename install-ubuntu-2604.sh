#!/bin/bash
# ============================================================================
# install-ubuntu-2604.sh — Installer mining Unmineable (XMRig RandomX)
# di Ubuntu 26.04 LTS "Resolute Raccoon", terminal dengan akses ROOT.
# ----------------------------------------------------------------------------
# SYARAT:
#   - Ubuntu 26.04 LTS (Resolute), x86_64. Script memberi peringatan kalau
#     versi Ubuntu berbeda, tapi tetap lanjut (binary fallback otomatis).
#   - Dijalankan sebagai ROOT:  sudo -i  lalu  bash install-ubuntu-2604.sh
#     (atau: sudo bash install-ubuntu-2604.sh)
#   - Koneksi internet (download XMRig + apt).
#
# YANG DILAKUKAN (otomatis):
#   1. Cek root + versi Ubuntu (26.04 = Resolute).
#   2. apt update + install alat download (curl, wget, jq, ca-certificates).
#   3. Ambil XMRig resmi TERBARU dari github.com/xmrig/xmrig:
#      - Ubuntu 26.04 -> binary resmi "resolute-x64" (dibangun untuk 26.04)
#      - Ubuntu lain  -> binary "linux-static-x64" (jalan di mana saja)
#      - Verifikasi SHA256 dari SHA256SUMS resmi + tes --version.
#      - Kalau download gagal -> compile dari source (git + cmake + make).
#   4. Optimasi RandomX (root): huge pages 1280 (sesuai dokumen XMRig,
#      bisa naikkan hashrate sampai ~50%) + coba aktifkan modul MSR.
#      Sebagai root, XMRig sebenarnya sudah mengatur huge pages sendiri —
#      langkah ini hanya memastikan cadangannya tersedia sejak boot.
#   5. Salin binary + config + script jalan ke /opt/unmineable-miner.
#   6. Isi config (interaktif, boleh dilewati): PAYOUT_COIN + WALLET + WORKER.
#   7. Buat systemd service + watchdog timer (cek tiap 60 detik).
#   8. Start miner otomatis — KECUALI wallet masih placeholder.
#
# MODE CHECK (tanpa install, tanpa root wajib):
#   bash install-ubuntu-2604.sh --check
#   Hanya memeriksa: versi OS, koneksi pool, dan download+verifikasi
#   binary XMRig ke folder sementara, lalu keluar.
#
# PERINGATAN PENTING — BACA DULU:
#   1. BANYAK provider VPS MELARANG mining di TOS-nya (DigitalOcean,
#      Vultr, Linode, AWS, GCP, dll). Akun bisa di-suspend / dihapus
#      dan saldo hangus. Cek TOS provider kamu SEBELUM mining.
#   2. Mining RandomX di VPS/komputer sewaan BIASANYA TIDAK UNTUNG kalau
#      mesinnya berbayar khusus untuk mining. Masuk akal kalau mesinnya
#      sudah ada / dibayar untuk keperluan lain dan CPU-nya menganggur.
#   3. Jangan pernah masukkan seed phrase / private key. Hanya alamat
#      wallet PUBLIK.
#   4. Miner berjalan sebagai root (sesuai permintaan). Jangan jalankan
#      script dari sumber yang tidak kamu percaya.
# ============================================================================

set -e
trap 'echo "[ERROR] Gagal di baris $LINENO. Cek pesan error di atas."; exit 1' ERR

INSTALL_DIR="/opt/unmineable-miner"
CONFIG_FILE="$INSTALL_DIR/unmineable-config.conf"
SERVICE_FILE="/etc/systemd/system/unmineable-miner.service"
WATCHDOG_SERVICE="/etc/systemd/system/unmineable-watchdog.service"
WATCHDOG_TIMER="/etc/systemd/system/unmineable-watchdog.timer"
# Fallback terpaku kalau API GitHub tidak bisa dijangkau (per 2 Des 2026).
# Kalau versi ini sudah usang, script otomatis lanjut ke compile source.
PINNED_VERSION="v6.27.0"

MODE="install"
if [ "${1:-}" = "--check" ]; then
    MODE="check"
elif [ -n "${1:-}" ]; then
    echo "Penggunaan: bash install-ubuntu-2604.sh [--check]"
    exit 1
fi

# --- 0. Cek root + versi Ubuntu ----------------------------------------------
echo "=== Unmineable Miner — Ubuntu 26.04 (root) — mode: $MODE ==="
if [ "$EUID" -ne 0 ]; then
    if [ "$MODE" = "check" ]; then
        echo "[PERINGATAN] Bukan root — mode --check tetap jalan, tapi cek huge pages dilewati."
    else
        echo "[ERROR] Script ini harus dijalankan sebagai root."
        echo "Caranya:  sudo -i   lalu   bash install-ubuntu-2604.sh"
        echo "Atau:     sudo bash install-ubuntu-2604.sh"
        exit 1
    fi
fi

OS_ID="unknown"
OS_VERSION="unknown"
OS_CODENAME="unknown"
if [ -f /etc/os-release ]; then
    # shellcheck disable=SC1091
    source /etc/os-release
    OS_ID="${ID:-unknown}"
    OS_VERSION="${VERSION_ID:-unknown}"
    OS_CODENAME="${VERSION_CODENAME:-unknown}"
fi
echo "OS terdeteksi: $OS_ID $OS_VERSION ($OS_CODENAME)"
if [ "$OS_ID" != "ubuntu" ]; then
    echo "[PERINGATAN] OS ini bukan Ubuntu — script dibuat untuk Ubuntu 26.04. Lanjut dengan risiko sendiri."
elif [ "$OS_VERSION" != "26.04" ]; then
    echo "[PERINGATAN] Script ini dibuat untuk Ubuntu 26.04 Resolute."
    echo "           OS kamu $OS_VERSION — binary 'resolute' mungkin tidak cocok,"
    echo "           jadi script akan memakai binary static / compile source."
fi

# Pilih pola nama asset XMRig sesuai OS.
if [ "$OS_VERSION" = "26.04" ]; then
    ASSET_PATTERN="resolute-x64.tar.gz"
else
    ASSET_PATTERN="linux-static-x64.tar.gz"
fi
echo "Pola binary XMRig yang dicari: *-$ASSET_PATTERN"

# --- Fungsi: download + verifikasi binary XMRig -------------------------------
# Argumen: $1 = folder tujuan. Mengisi XMRIG_BIN (path binary hasil).
download_xmrig() {
    local target_dir="$1"
    mkdir -p "$target_dir"
    local tmp_dir
    tmp_dir=$(mktemp -d)
    trap 'rm -rf "$tmp_dir"' RETURN

    local asset_url="" asset_name="" version=""
    echo "[download] Cek release terbaru XMRig di GitHub..."
    local api_json
    if api_json=$(curl -fsSL --max-time 20 "https://api.github.com/repos/xmrig/xmrig/releases/latest" 2>/dev/null); then
        version=$(echo "$api_json" | jq -r '.tag_name // empty' 2>/dev/null || true)
        asset_name=$(echo "$api_json" | jq -r --arg pat "$ASSET_PATTERN" '.assets[] | select(.name | endswith($pat)) | .name' 2>/dev/null | head -n 1 || true)
        asset_url=$(echo "$api_json" | jq -r --arg pat "$ASSET_PATTERN" '.assets[] | select(.name | endswith($pat)) | .browser_download_url' 2>/dev/null | head -n 1 || true)
    fi
    if [ -z "$asset_url" ] || [ -z "$asset_name" ]; then
        echo "[download] API GitHub tidak memberi hasil — coba fallback terpaku $PINNED_VERSION..."
        version="$PINNED_VERSION"
        local ver_num="${PINNED_VERSION#v}"
        asset_name="xmrig-${ver_num}-${ASSET_PATTERN%-x64.tar.gz}-x64.tar.gz"
        # Pola nama asset: xmrig-6.27.0-resolute-x64.tar.gz / xmrig-6.27.0-linux-static-x64.tar.gz
        if [ "$ASSET_PATTERN" = "resolute-x64.tar.gz" ]; then
            asset_name="xmrig-${ver_num}-resolute-x64.tar.gz"
        else
            asset_name="xmrig-${ver_num}-linux-static-x64.tar.gz"
        fi
        asset_url="https://github.com/xmrig/xmrig/releases/download/${PINNED_VERSION}/${asset_name}"
    fi
    echo "[download] Release: $version — file: $asset_name"

    local sums_url="https://github.com/xmrig/xmrig/releases/download/${version}/SHA256SUMS"
    if ! curl -fsSL --max-time 60 -o "$tmp_dir/$asset_name" "$asset_url"; then
        echo "[download] GAGAL mengunduh $asset_name"
        return 1
    fi
    if curl -fsSL --max-time 20 -o "$tmp_dir/SHA256SUMS" "$sums_url" 2>/dev/null; then
        (cd "$tmp_dir" && sha256sum -c --ignore-missing SHA256SUMS 2>&1 | grep -q ": OK") \
            && echo "[download] SHA256 terverifikasi: OK" \
            || { echo "[download] SHA256 TIDAK COCOK — batal pakai file ini."; return 1; }
    else
        echo "[download] PERINGATAN: SHA256SUMS tidak bisa diunduh — lanjut tanpa verifikasi checksum."
    fi
    tar xzf "$tmp_dir/$asset_name" -C "$tmp_dir"
    local bin_path
    bin_path=$(find "$tmp_dir" -maxdepth 2 -type f -name xmrig | head -n 1)
    if [ -z "$bin_path" ] || [ ! -x "$bin_path" ]; then
        echo "[download] Binary xmrig tidak ditemukan di dalam arsip."
        return 1
    fi
    cp -f "$bin_path" "$target_dir/xmrig-bin"
    chmod +x "$target_dir/xmrig-bin"
    if ! "$target_dir/xmrig-bin" --version 2>&1 | head -n 2; then
        echo "[download] Binary tidak bisa jalan di OS ini."
        return 1
    fi
    echo "[download] Binary XMRig siap: $target_dir/xmrig-bin"
    XMRIG_BIN="$target_dir/xmrig-bin"
    return 0
}

# --- Fungsi: compile XMRig dari source (fallback) ------------------------------
compile_xmrig() {
    local target_dir="$1"
    echo "[compile] Fallback: compile XMRig dari source (bisa 5-20 menit)..."
    apt-get install -y git build-essential cmake libuv1-dev libssl-dev libhwloc-dev
    local src_dir="$target_dir/xmrig-src"
    if [ -d "$src_dir/.git" ]; then
        (cd "$src_dir" && git pull --ff-only || echo "[compile] git pull gagal — lanjut dengan kode yang ada.")
    else
        git clone https://github.com/xmrig/xmrig.git "$src_dir"
    fi
    mkdir -p "$src_dir/build"
    (cd "$src_dir/build" && cmake .. && make -j"$(nproc)" 2>&1 | tee "$target_dir/logs/build.log")
    if [ ! -x "$src_dir/build/xmrig" ]; then
        echo "[compile] ERROR: binary tidak ditemukan setelah compile."
        return 1
    fi
    cp -f "$src_dir/build/xmrig" "$target_dir/xmrig-bin"
    chmod +x "$target_dir/xmrig-bin"
    "$target_dir/xmrig-bin" --version 2>&1 | head -n 2 || true
    echo "[compile] Binary hasil compile siap: $target_dir/xmrig-bin"
    XMRIG_BIN="$target_dir/xmrig-bin"
    return 0
}

# --- MODE CHECK: hanya verifikasi, tanpa install -------------------------------
if [ "$MODE" = "check" ]; then
    echo ""
    echo "[check] 1/3 — koneksi pool:"
    bash "$(dirname "$0")/scripts/check-pool.sh" 2>/dev/null || bash ./scripts/check-pool.sh 2>/dev/null || echo "(scripts/check-pool.sh tidak ditemukan — lewati)"
    echo ""
    echo "[check] 2/3 — download + verifikasi binary XMRig:"
    CHECK_DIR=$(mktemp -d)
    if download_xmrig "$CHECK_DIR"; then
        echo "[check] Binary OK: $CHECK_DIR/xmrig-bin"
    else
        echo "[check] Download binary gagal — fallback compile akan dipakai saat install."
    fi
    rm -rf "$CHECK_DIR"
    echo ""
    echo "[check] 3/3 — huge pages (butuh root):"
    if [ "$EUID" -eq 0 ]; then
        sysctl vm.nr_hugepages 2>/dev/null || echo "(tidak bisa baca vm.nr_hugepages)"
    else
        echo "(dilewati — bukan root)"
    fi
    echo ""
    echo "=== CHECK SELESAI — tidak ada yang di-install ==="
    exit 0
fi

# --- 1. Dependensi download -----------------------------------------------------
echo ""
echo "[1/6] apt update + install alat download..."
apt-get update -y
apt-get install -y curl wget jq ca-certificates tar

# --- 2. Siapkan folder -----------------------------------------------------------
echo "[2/6] Siapkan folder $INSTALL_DIR..."
mkdir -p "$INSTALL_DIR/logs"

# --- 3. Ambil XMRig (download resmi -> fallback compile) -------------------------
echo "[3/6] Ambil XMRig resmi..."
if ! download_xmrig "$INSTALL_DIR"; then
    echo "[3/6] Download binary gagal — lanjut ke compile dari source."
    if ! compile_xmrig "$INSTALL_DIR"; then
        echo "[ERROR] Semua cara ambil XMRig gagal. Cek internet / ruang kosong."
        exit 1
    fi
fi

# --- 4. Optimasi RandomX: huge pages + MSR ---------------------------------------
echo "[4/6] Optimasi RandomX (huge pages + MSR)..."
# Dokumen XMRig: RandomX butuh 1280 huge pages per NUMA node (2 MB/page).
# Sebagai root, XMRig sudah mengatur ini sendiri sejak v5.2.0 — perintah
# di bawah memastikan cadangannya tersedia sejak boot.
if sysctl -w vm.nr_hugepages=1280 2>/dev/null; then
    echo "vm.nr_hugepages=1280" > /etc/sysctl.d/99-unmineable-hugepages.conf
    echo "Huge pages aktif (1280) + tersimpan di /etc/sysctl.d/99-unmineable-hugepages.conf"
else
    echo "[PERINGATAN] Tidak bisa set vm.nr_hugepages (mungkin di dalam container/VM terbatas)."
    echo "           Sebagai root, XMRig tetap mencoba mengaturnya sendiri saat jalan."
fi
modprobe msr 2>/dev/null && echo "Modul MSR aktif." || echo "(modul MSR tidak tersedia — normal di VPS/VM, miner tetap jalan)"

# --- 5. Config ---------------------------------------------------------------------
echo "[5/6] Siapkan config..."
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
if [ -f "$SCRIPT_DIR/unmineable-config.conf" ]; then
    if [ -f "$CONFIG_FILE" ]; then
        cp -f "$SCRIPT_DIR/unmineable-config.conf" "$CONFIG_FILE.example"
        echo "Config lama dipertahankan. Contoh baru: $CONFIG_FILE.example"
    else
        cp -f "$SCRIPT_DIR/unmineable-config.conf" "$CONFIG_FILE"
    fi
else
    echo "[ERROR] unmineable-config.conf tidak ditemukan di $SCRIPT_DIR"
    echo "Jalankan installer dari folder repo (hasil git clone)."
    exit 1
fi
# Salin script jalan + watchdog dari repo ke folder install.
for f in run-miner.sh watchdog.sh; do
    if [ -f "$SCRIPT_DIR/scripts/$f" ]; then
        cp -f "$SCRIPT_DIR/scripts/$f" "$INSTALL_DIR/$f"
        chmod +x "$INSTALL_DIR/$f"
    else
        echo "[ERROR] scripts/$f tidak ditemukan di $SCRIPT_DIR"
        exit 1
    fi
done

# Isi config (interaktif, boleh dilewati dengan Enter)
# shellcheck disable=SC1090
source "$CONFIG_FILE" || true
echo "Koin payout (BTC/ETH/DOGE/SHIB/USDT/dll) [${PAYOUT_COIN:-BTC}]:"
read -r INPUT_COIN || true
[ -n "$INPUT_COIN" ] && PAYOUT_COIN="$INPUT_COIN"
echo "Alamat wallet $PAYOUT_COIN kamu (alamat PUBLIK saja) [${WALLET:-}]:"
read -r INPUT_WALLET || true
[ -n "$INPUT_WALLET" ] && WALLET="$INPUT_WALLET"
echo "Nama worker (huruf/angka/_ saja, contoh: vps1) [${WORKER:-vps1}]:"
read -r INPUT_WORKER || true
[ -n "$INPUT_WORKER" ] && WORKER="$INPUT_WORKER"

sed -i "s|^PAYOUT_COIN=.*|PAYOUT_COIN=\"${PAYOUT_COIN:-BTC}\"|" "$CONFIG_FILE"
sed -i "s|^WALLET=.*|WALLET=\"${WALLET:-[ALAMAT_WALLET_SAYA]}\"|" "$CONFIG_FILE"
sed -i "s|^WORKER=.*|WORKER=\"${WORKER:-vps1}\"|" "$CONFIG_FILE"

if [ "${WALLET:-}" = "[ALAMAT_WALLET_SAYA]" ] || [ -z "${WALLET:-}" ]; then
    echo ""
    echo "[PENTING] Wallet masih placeholder — service TIDAK akan di-start."
    echo "Edit dulu: nano $CONFIG_FILE, lalu: systemctl enable --now unmineable-miner"
    WALLET_KOSONG=1
else
    WALLET_KOSONG=0
fi

# --- 6. Systemd service + watchdog -------------------------------------------------
echo "[6/6] Buat systemd service + watchdog..."
if [ ! -f "$SCRIPT_DIR/systemd/unmineable-miner.service" ]; then
    echo "[ERROR] systemd/unmineable-miner.service tidak ditemukan di $SCRIPT_DIR"
    exit 1
fi
cp -f "$SCRIPT_DIR/systemd/unmineable-miner.service" "$SERVICE_FILE"
cp -f "$SCRIPT_DIR/systemd/unmineable-watchdog.service" "$WATCHDOG_SERVICE"
cp -f "$SCRIPT_DIR/systemd/unmineable-watchdog.timer" "$WATCHDOG_TIMER"
systemctl daemon-reload
systemctl enable unmineable-watchdog.timer
systemctl start unmineable-watchdog.timer

echo ""
echo "=== INSTALL SELESAI ==="
echo "OS      : $OS_ID $OS_VERSION ($OS_CODENAME)"
echo "Folder  : $INSTALL_DIR"
echo "Binary  : $INSTALL_DIR/xmrig-bin"
echo "Config  : $CONFIG_FILE"
echo "Service : unmineable-miner.service"
echo "Pool    : rx.unmineable.com:3333 (RandomX)"
echo "Payout  : ${PAYOUT_COIN:-BTC} -> ${WALLET:-[ALAMAT_WALLET_SAYA]}"
echo ""
if [ "$WALLET_KOSONG" -eq 1 ]; then
    echo "Isi wallet dulu, lalu:"
    echo "  nano $CONFIG_FILE"
    echo "  systemctl enable --now unmineable-miner"
else
    systemctl enable --now unmineable-miner
    sleep 3
    systemctl status unmineable-miner --no-pager | head -n 12 || true
    echo "Miner sudah di-start otomatis."
fi
echo ""
echo "Perintah penting:"
echo "  systemctl status unmineable-miner    # cek status"
echo "  journalctl -u unmineable-miner -f    # log live"
echo "  systemctl stop unmineable-miner      # berhenti"
echo "  systemctl restart unmineable-miner   # restart"
echo "  bash scripts/status.sh               # status + hashrate (dari folder repo)"
echo ""
echo "Cek saldo: https://unmineable.com/coins/${PAYOUT_COIN:-BTC}?address=${WALLET:-}"
