# Troubleshooting (Ubuntu 26.04, root)

## `Harus dijalankan sebagai root`

Jalankan dengan:

```bash
sudo -i
bash install-ubuntu-2604.sh
# atau:
sudo bash install-ubuntu-2604.sh
```

## `OS ini bukan Ubuntu` / versi bukan 26.04

Installer memberi peringatan tapi tetap lanjut. Yang berubah:

- Ubuntu 26.04 → binary `resolute-x64` (dibangun untuk 26.04).
- Ubuntu lain → binary `linux-static-x64` (jalan di mana saja).
- Bukan Ubuntu (misal Debian) → pola asset static dipakai; kalau
  binary tidak jalan, installer otomatis compile dari source.
  Package yang dipakai (`apt`, `libuv1-dev`, dll) khusus Debian/Ubuntu.

## Download binary XMRig gagal

- Cek internet: `bash scripts/check-pool.sh` (cek pool) dan
  `curl -sI https://github.com` (cek GitHub bisa dijangkau?).
- Kalau GitHub diblokir provider/VPN, installer otomatis lanjut ke
  **compile dari source** — butuh waktu 5–20 menit, pastikan
  `git build-essential cmake libuv1-dev libssl-dev libhwloc-dev`
  berhasil di-install.
- Kalau compile juga gagal, lihat log:
  `/opt/unmineable-miner/logs/build.log`.

## SHA256 TIDAK COCOK

Installer membatalkan binary itu dan lanjut ke compile source.
Jangan pakai binary yang checksum-nya tidak cocok — bisa jadi
download corrupt atau dimodifikasi.

## `WALLET di config masih placeholder` / service tidak start

Edit config:

```bash
nano /opt/unmineable-miner/unmineable-config.conf
```

Ganti `WALLET="[ALAMAT_WALLET_SAYA]"` dengan alamat wallet
**publik** kamu, dan `WORKER="[NAMA_WORKER]"` dengan nama worker
(contoh: `vps1`). Lalu:

```bash
systemctl enable --now unmineable-miner
```

## Service `failed` / restart terus

```bash
systemctl status unmineable-miner --no-pager
journalctl -u unmineable-miner -n 100 --no-pager
```

Penyebab umum: wallet masih placeholder, binary tidak ditemukan,
atau pool tidak bisa dijangkau.

## Miner jalan tapi tidak ada share `accepted`

- Tunggu 2–5 menit dulu — share pertama butuh waktu.
- Cek pool: `bash scripts/check-pool.sh`.
- Cek log: `journalctl -u unmineable-miner -f` — cari `accepted`
  atau pesan error (`connection refused`, `invalid user`).
- `invalid user` biasanya berarti format `KOIN:WALLET.WORKER`
  salah — cek `PAYOUT_COIN` dan `WALLET` di config.

## `HUGE PAGES permission granted` tidak muncul

- Sebagai root, XMRig mengatur huge pages sendiri. Kalau tidak
  muncul, cek cadangan: `sysctl vm.nr_hugepages` — harusnya 1280.
- Di dalam container / VPS yang membatasi, sysctl bisa ditolak —
  miner tetap jalan, hanya hashrate lebih rendah (~20–50%).
- Cek juga: `grep Huge /proc/meminfo`.

## `modprobe msr` gagal / modul MSR tidak tersedia

Normal di VPS/VM — miner tetap jalan tanpa MSR. Abaikan saja.

## CPU 100% terus / VPS kena tegur

Batasi CPU di service file:

```bash
nano /etc/systemd/system/unmineable-miner.service
# Uncomment: CPUQuota=80%
systemctl daemon-reload
systemctl restart unmineable-miner
```

Atau kurangi `THREADS` di `/opt/unmineable-miner/unmineable-config.conf`.

## VPS di-suspend provider

Hentikan mining segera dan baca TOS provider. Banyak provider
melarang mining — jangan ulangi di provider yang sama.

## Saldo tidak muncul di unmineable.com

- Saldo baru muncul setelah ada share yang diterima pool.
- Pastikan alamat wallet + koin di URL benar:
  `https://unmineable.com/coins/BTC?address=ALAMAT_KAMU`
- Minimum payout tergantung koin — saldo kecil belum tentu bisa
  di-withdraw.

## Lupa koin payout / wallet yang dipakai

```bash
cat /opt/unmineable-miner/unmineable-config.conf
```
