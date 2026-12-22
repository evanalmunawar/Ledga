# Ledga

**Ledga** adalah aplikasi pencatat keuangan pribadi yang **mengutamakan offline**. Semua data kamu — pemasukan, pengeluaran, dan (segera) investasi — tersimpan sepenuhnya di perangkatmu sendiri. Tidak perlu akun dan tidak ada server Ledga. Beberapa fitur memakai jaringan; rinciannya ada di [PRIVACY.md](PRIVACY.md).

[![Build](https://github.com/evanalmunawar/Ledga/actions/workflows/build.yml/badge.svg)](https://github.com/evanalmunawar/Ledga/actions/workflows/build.yml)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

## Unduh

**[⬇️ Unduh APK rilis terbaru](https://github.com/evanalmunawar/Ledga/releases/latest/download/app-arm64-v8a-release.apk)**

Untuk arsitektur lain (`armeabi-v7a`, `x86_64`), paket desktop, dan catatan
perubahan, buka halaman [Releases](https://github.com/evanalmunawar/Ledga/releases/latest).
Build otomatis dari branch `main` (bisa belum stabil) ada di rilis
[`latest`](https://github.com/evanalmunawar/Ledga/releases/tag/latest).

## Fitur

### Tersedia di versi awal (v0.x)
- Pencatatan pengeluaran dari dompet/rekening bank
- Pencatatan pemasukan dari dompet/rekening bank
- Manajemen banyak dompet/akun (kas, bank, e-wallet)
- Mode terang & gelap (mengikuti tema sistem)
- Dukungan mata uang Rupiah (IDR) dan Dolar AS (USD) dengan kurs manual
- Database lokal SQLite — pencatatan tidak butuh koneksi internet

### Direncanakan (fase berikutnya)
- Tracking investasi: saham, emas, obligasi, reksadana
- Riwayat nilai investasi dari waktu ke waktu (mis. harga emas per bulan/tahun)
- Pencatatan dividen
- Kalkulator investasi
- Opsi pengambilan harga otomatis saat online (tetap opsional, aplikasi tetap bisa 100% offline)
- Dukungan desktop: Windows, Linux, macOS
- Dukungan iOS

## Teknologi

- **[Flutter](https://flutter.dev)** — satu basis kode untuk Android, dan nantinya desktop + iOS
- **[Drift](https://drift.simonbinder.eu/)** (di atas SQLite) — database lokal
- **[Riverpod](https://riverpod.dev/)** — state management
- Build & rilis dilakukan otomatis lewat **GitHub Actions**, bukan secara lokal

## Status proyek

Proyek ini masih dalam pengembangan aktif tahap awal. Kontribusi, saran, dan laporan bug sangat diterima — lihat [CONTRIBUTING.md](CONTRIBUTING.md).

## Struktur proyek

Lihat [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) untuk penjelasan struktur folder dan arsitektur aplikasi.

## Build dari sumber

Build resmi dilakukan lewat GitHub Actions (lihat tab **Actions** di repo ini untuk unduh APK hasil build otomatis). Untuk build lokal (opsional, untuk pengembangan):

```bash
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

Untuk build release APK yang ditandatangani, lihat [docs/RELEASE.md](docs/RELEASE.md).

## Lisensi

Didistribusikan di bawah [Apache License 2.0](LICENSE).
