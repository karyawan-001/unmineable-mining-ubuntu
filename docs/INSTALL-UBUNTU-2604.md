# Install di Ubuntu 26.04 (Root) — Panduan Lengkap

## Syarat

- **Ubuntu 26.04 LTS "Resolute Raccoon"**, x86_64.
  Cek versi kamu:
  ```bash
  lsb_release -a
  # atau:
  cat /etc/os-release
  ```
  Harusnya muncul `26.04` dan codename `resolute`. Kalau versimu
  berbeda (misal 24.04), installer tetap jalan tapi memakai binary
  static / compile source, dan memberi peringatan.
- **Akses root**: `sudo -i` atau `sudo bash ...`.
- Koneksi internet, ruang kosong minimal 1 GB.

## Langkah 1 — Masuk root + clone repo

```bash
sudo -i
apt update -y && apt install -y git
git clone https://github.com/karyawan-001/unmineable-mining-ubuntu
cd unmineable-mining-ubuntu
chmod +x install-ubuntu-2604.sh uninstall.sh
```

## Langkah 2 — Cek dulu tanpa install (opsional, disarankan)

```bash
bash install-ubuntu-2604.sh --check
```

Mode `--check` memeriksa: versi OS, koneksi pool
(`rx.unmineable.com` port 3333/13333/80/443), dan download +
verifikasi binary XMRig ke folder sementara. Tidak ada yang
di-install.

## Langkah 3 — Jalankan installer

```bash
bash install-ubuntu-2604.sh
```

Yang dilakukan installer:

1. `apt update` + install alat download (curl, wget, jq, ca-certificates).
2. Ambil XMRig resmi terbaru dari GitHub:
   - Ubuntu 26.04 → binary `resolute-x64` (dibangun khusus untuk 26.04).
   - Ubuntu lain → binary `linux-static-x64`.
   - Verifikasi SHA256 dari `SHA256SUMS` resmi + tes `--version`.
   - Kalau download gagal → compile dari source (butuh git,
     build-essential, cmake, libuv1-dev, libssl-dev, libhwloc-dev).
3. Optimasi RandomX: `vm.nr_hugepages=1280` (persist di
   `/etc/sysctl.d/99-unmineable-hugepages.conf`) + coba `modprobe msr`.
4. Salin binary + config + script jalan ke `/opt/unmineable-miner`.
5. Bertanya `PAYOUT_COIN` + `WALLET` + `WORKER` (boleh dilewati
   dengan Enter, nanti diedit di config).
6. Buat systemd service + watchdog timer, lalu start miner —
   **kecuali wallet masih placeholder**.

## Langkah 4 — Isi wallet (WAJIB sebelum mining)

Kalau belum diisi saat install:

```bash
nano /opt/unmineable-miner/unmineable-config.conf
```

Ganti:

```bash
PAYOUT_COIN="BTC"              # koin yang mau diterima: BTC/ETH/DOGE/SHIB/USDT/dll
WALLET="[ALAMAT_WALLET_SAYA]"  # -> alamat wallet PUBLIK kamu
WORKER="[NAMA_WORKER]"         # -> contoh: vps1
```

Simpan: `Ctrl+O`, `Enter`, `Ctrl+X`. Lalu:

```bash
systemctl enable --now unmineable-miner
```

> Hanya alamat wallet **publik**. Jangan masukkan seed phrase /
> private key ke mana pun.

## Langkah 5 — Cek mining jalan

```bash
systemctl status unmineable-miner
journalctl -u unmineable-miner -f
# atau ringkas:
bash scripts/status.sh
```

Di log harus muncul baris `accepted` (share diterima pool) dalam
beberapa menit pertama. Kalau muncul `HUGE PAGES permission granted`,
optimasi huge pages aktif.

## Perintah sehari-hari

```bash
systemctl status unmineable-miner     # cek status
journalctl -u unmineable-miner -f     # log live
systemctl stop unmineable-miner       # berhenti
systemctl restart unmineable-miner    # restart
systemctl disable unmineable-miner    # matikan auto-start
bash scripts/status.sh                # status + hashrate
```

## Batasi CPU (opsional, disarankan di VPS)

Supaya mesin tidak 100% CPU terus (bisa kena tegur provider):

```bash
nano /etc/systemd/system/unmineable-miner.service
# Uncomment baris ini di [Service]:
# CPUQuota=80%
systemctl daemon-reload
systemctl restart unmineable-miner
```

Atau kurangi thread di config (`THREADS="2"` di
`/opt/unmineable-miner/unmineable-config.conf`).

## Uninstall

```bash
sudo bash uninstall.sh
```

Menanyakan dulu sebelum menghapus folder `/opt/unmineable-miner`
dan config huge pages.

## Cek saldo

```
https://unmineable.com/coins/BTC?address=ALAMAT_WALLET_KAMU
```

Ganti `BTC` dengan koin payout kamu. Saldo baru muncul setelah ada
share yang diterima pool.

## Catatan jujur

- Banyak provider VPS **melarang mining di TOS-nya** — akun bisa
  di-suspend dan saldo hangus. Cek TOS provider kamu SEBELUM mining.
- Mining RandomX di mesin berbayar biasanya **tidak untung** kalau
  mesinnya dibeli khusus untuk mining. Masuk akal kalau mesinnya
  sudah ada / dibayar untuk keperluan lain dan CPU-nya menganggur.
