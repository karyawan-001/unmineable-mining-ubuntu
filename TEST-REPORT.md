# Test Report — unmineable-mining-ubuntu

Tanggal: 2026-12-02. Pengujian dilakukan di VM Linux (Ubuntu 24.04.5 LTS,
root) — BUKAN Ubuntu 26.04, jadi bagian khusus 26.04 dicatat apa adanya.

## Fakta yang diverifikasi sebelum membangun

- **Ubuntu 26.04 LTS "Resolute Raccoon"** rilis 23 April 2026, codename
  `resolute`, support sampai Mei 2031 (sumber: pengumuman Canonical +
  daftar rilis ubuntu.com).
- **XMRig v6.27.0** (rilis 23 Nov 2026) menyediakan binary resmi
  `xmrig-6.27.0-resolute-x64.tar.gz` — dibangun khusus untuk Ubuntu 26.04.
- **Huge pages** (dokumen resmi xmrig.com): RandomX butuh 1280 huge
  pages per NUMA node; sejak XMRig 5.2.0, miner yang jalan sebagai root
  mengatur huge pages sendiri tanpa config manual; hashrate bisa naik
  sampai ~50% dengan huge pages.

## Yang sudah dites (lolos)

| Tes | Hasil |
|---|---|
| `bash -n` install-ubuntu-2604.sh | OK |
| `bash -n` uninstall.sh | OK |
| `bash -n` scripts/run-miner.sh | OK |
| `bash -n` scripts/watchdog.sh | OK |
| `bash -n` scripts/check-pool.sh | OK |
| `bash -n` scripts/status.sh | OK |
| `bash -n` unmineable-config.conf (source-able) | OK |
| `systemd-analyze verify` unit miner + watchdog | OK (unit ter-parse; satu-satunya peringatan soal /opt/unmineable-miner/*.sh yang belum ada sebelum install — wajar) |
| Download `xmrig-6.27.0-resolute-x64.tar.gz` + SHA256 | OK |
| `./xmrig --version` (binary resolute) | XMRig 6.27.0, GCC 15.2.0, libuv 1.53.0 |
| `bash install-ubuntu-2604.sh --check` di VM | OK (peringatan OS 24.04, pool OK, binary static OK) |
| TCP connect rx.unmineable.com:3333/13333/80/443 | OK |
| Config masih placeholder (WALLET / WORKER) | Ya — sengaja, wajib diisi pemilik sebelum mining |

## Yang BELUM bisa dites di sini (harus di Ubuntu 26.04 asli)

- Jalankan installer penuh di Ubuntu 26.04 (VM ini 24.04 — installer
  memberi peringatan versi dan memakai binary static).
- `apt install` paket 26.04 + `systemctl enable --now` service
  (systemd bukan PID 1 di VM ini).
- `sysctl vm.nr_hugepages=1280` + `modprobe msr` di mesin 26.04.
- Menjalankan XMRig + menerima share dari pool (butuh wallet asli).

## Catatan

- Installer memilih binary berdasarkan versi OS: 26.04 → `resolute-x64`,
  OS lain → `linux-static-x64`, gagal download → compile dari source.
- Versi XMRig diambil dinamis dari GitHub API (latest release); fallback
  terpaku `v6.27.0` hanya dipakai kalau API tidak bisa dijangkau.
