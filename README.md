# Ledga

**Ledga** adalah aplikasi pencatat keuangan pribadi yang **mengutamakan offline**. Semua data kamu — pemasukan, pengeluaran, dan investasi — tersimpan sepenuhnya di perangkatmu sendiri. Tidak perlu akun dan tidak ada server Ledga. Beberapa fitur memakai jaringan; rinciannya ada di [PRIVACY.md](PRIVACY.md).

[![Build](https://github.com/evanalmunawar/Ledga/actions/workflows/build.yml/badge.svg)](https://github.com/evanalmunawar/Ledga/actions/workflows/build.yml)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

## Unduh

[![Unduh untuk Android](https://img.shields.io/badge/Unduh_untuk_Android-APK-0A7F78?style=for-the-badge&logo=android&logoColor=white)](https://github.com/evanalmunawar/Ledga/releases/latest/download/app-arm64-v8a-release.apk)

1. Ketuk tombol **Unduh untuk Android** di atas.
2. Buka file yang terunduh.
3. Kalau HP meminta izin **instal dari sumber tidak dikenal**, izinkan untuk browser yang kamu pakai.

HP lama (32-bit), Windows, Linux, atau macOS? Pilih filenya di [halaman rilis](https://github.com/evanalmunawar/Ledga/releases/latest).

## Fitur

- Catat pemasukan dan pengeluaran dari dompet, rekening bank, atau e-wallet
- Scan struk untuk mengisi form otomatis (Android dan iOS)
- Anggaran bulanan, target tabungan, utang piutang, dan transaksi berulang
- Laporan, arus kas, dan kekayaan bersih
- Investasi, kalkulator, split bill, dan zakat
- Asisten AI opsional dengan API key sendiri
- Backup dan sinkron WiFi
- Mode terang dan gelap

## Teknologi

- **[Flutter](https://flutter.dev)** — satu basis kode untuk Android dan desktop
- **[Drift](https://drift.simonbinder.eu/)** (di atas SQLite) — database lokal
- **[Riverpod](https://riverpod.dev/)** — state management
- Build & rilis dilakukan otomatis lewat **GitHub Actions**, bukan secara lokal

## Status proyek

Proyek ini masih dalam pengembangan aktif. Kontribusi, saran, dan laporan bug sangat diterima — lihat [CONTRIBUTING.md](CONTRIBUTING.md).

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
