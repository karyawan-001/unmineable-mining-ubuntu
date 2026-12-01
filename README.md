# Unmineable Mining — Ubuntu 26.04 LTS (Root)

Mining RandomX (XMR) di CPU, dibayar Unmineable dalam koin pilihan kamu
(BTC / ETH / DOGE / SHIB / USDT / dll) — otomatis, dengan systemd service,
watchdog, dan optimasi huge pages.

Pool resmi Unmineable RandomX: `rx.unmineable.com:3333`, password `x`,
user pool: `KOIN:ALAMAT_WALLET.NAMA_WORKER`

> **Baca dulu — jujur:** mining di mesin sewaan / VPS berbayar biasanya
> **rugi** kalau mesinnya dibeli khusus untuk mining (hasil RandomX
> ~$1–3/bulan per 4 vCPU vs sewa puluhan ribu per bulan). Masuk akal
> kalau mesinnya sudah ada / dibayar untuk keperluan lain dan CPU-nya
> menganggur. Banyak provider VPS juga **melarang mining di TOS-nya**
> — cek TOS dulu sebelum mining. Jangan pernah masukkan seed phrase /
> private key — yang dibutuhkan hanya alamat wallet **publik**.

## Syarat

- **Ubuntu 26.04 LTS "Resolute Raccoon"**, x86_64 (rilis 23 April 2026,
  support sampai Mei 2031). Script memberi peringatan kalau versi
  Ubuntu berbeda, lalu memakai binary static / compile source.
- **Akses root** di terminal (VPS, server, atau PC sendiri).
- Koneksi internet.

## File

| File | Fungsi |
|---|---|
| `install-ubuntu-2604.sh` | Installer utama (root): download binary XMRig resmi / compile fallback, huge pages, config, systemd |
| `uninstall.sh` | Hapus miner + service + (opsional) folder & config huge pages |
| `unmineable-config.conf` | Config: `PAYOUT_COIN` + `WALLET` + `WORKER` (masih placeholder — **wajib diisi**) |
| `scripts/run-miner.sh` | Dijalankan systemd: baca config, jalankan xmrig |
| `scripts/watchdog.sh` | Watchdog: restart service kalau 10 menit tidak ada share `accepted` |
| `scripts/check-pool.sh` | Cek DNS + koneksi TCP ke pool (tanpa mining) |
| `scripts/status.sh` | Status service + huge pages + hashrate + log terakhir |
| `systemd/unmineable-miner.service` | Unit systemd miner (auto-start, auto-restart) |
| `systemd/unmineable-watchdog.service` | Unit oneshot watchdog |
| `systemd/unmineable-watchdog.timer` | Timer watchdog tiap 60 detik |
| `config/unmineable-config.conf.example` | Config contoh (aman untuk dibaca) |
| `docs/INSTALL-UBUNTU-2604.md` | Panduan lengkap |
| `docs/TROUBLESHOOTING.md` | Masalah umum + cara mengatasi |

## Quick start

```bash
# 1. Masuk sebagai root
sudo -i

# 2. Clone repo ini
apt update -y && apt install -y git
git clone https://github.com/karyawan-001/unmineable-mining-ubuntu
cd unmineable-mining-ubuntu
chmod +x install-ubuntu-2604.sh uninstall.sh

# 3. (Opsional) Cek dulu tanpa install
bash install-ubuntu-2604.sh --check

# 4. Jalankan installer
bash install-ubuntu-2604.sh
# Isi saat ditanya:
#   PAYOUT_COIN="BTC"
#   WALLET="[ALAMAT_WALLET_SAYA]"  -> alamat wallet PUBLIK kamu
#   WORKER="[NAMA_WORKER]"         -> contoh: vps1

# 5. Cek status
systemctl status unmineable-miner
journalctl -u unmineable-miner -f
```

## Kenapa tidak compile dari source?

Installer memakai **binary resmi XMRig** dari GitHub release — untuk
Ubuntu 26.04 ada build khusus `resolute-x64` (v6.27.0, terverifikasi
SHA256), jadi install hanya butuh hitungan detik, bukan compile 5–20
menit. Kalau download gagal, installer otomatis compile dari source.

## Optimasi RandomX (otomatis)

- **Huge pages**: XMRig sebagai root sudah mengatur huge pages sendiri
  (sejak v5.2.0, tanpa config manual). Installer tetap mencadangkan
  `vm.nr_hugepages=1280` per rekomendasi dokumen XMRig — bisa
  menaikkan hashrate sampai ~50% dibanding tanpa huge pages.
- **MSR**: installer mencoba `modprobe msr` (di VPS/VM biasanya tidak
  tersedia — normal, miner tetap jalan).
- **Thread otomatis**: total core - 2 (di `run-miner.sh`).

## Perintah sehari-hari

```bash
systemctl status unmineable-miner     # cek status
journalctl -u unmineable-miner -f     # log live (Ctrl+C untuk keluar)
systemctl stop unmineable-miner       # berhenti
systemctl restart unmineable-miner    # restart
systemctl disable unmineable-miner    # matikan auto-start
bash scripts/status.sh                # status + hashrate (dari folder repo)
sudo bash uninstall.sh                # hapus semuanya
```

## Cek saldo

```
https://unmineable.com/coins/BTC?address=ALAMAT_WALLET_KAMU
```

Ganti `BTC` dengan koin payout kamu. Saldo baru muncul setelah ada share
yang diterima pool.

## Keamanan

- Yang dibutuhkan hanya alamat wallet **publik**. Jangan pernah memasukkan
  seed phrase / private key ke mana pun, termasuk ke config.
- Miner berjalan sebagai **root** (sesuai permintaan). Jangan jalankan
  script mining dari sumber yang tidak kamu percaya.
- Jangan commit config yang sudah berisi wallet asli kamu.

## Lisensi

MIT — lihat `LICENSE`.
