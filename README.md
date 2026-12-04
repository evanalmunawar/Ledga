# Ledga

**Ledga** adalah aplikasi pencatat keuangan pribadi yang **100% offline**. Semua data kamu — pemasukan, pengeluaran, dan (segera) investasi — tersimpan sepenuhnya di perangkatmu sendiri. Tidak ada akun, tidak ada server, tidak ada data yang dikirim ke mana pun.

[![Build Android](https://github.com/evanalmunawar/Ledga/actions/workflows/build-android.yml/badge.svg)](https://github.com/evanalmunawar/Ledga/actions/workflows/build-android.yml)
[![License: Apache 2.0](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)

## Unduh

**[⬇️ Unduh APK terbaru](https://github.com/evanalmunawar/Ledga/releases/download/latest/app-arm64-v8a-release.apk)**

Link di atas selalu mengarah ke build paling baru dari branch `main` — otomatis
ter-update setiap kali ada perubahan kode, tanpa perlu membuka tab Actions.
APK ini belum ditandatangani untuk Play Store (tanda tangan debug-ke-release
dari CI), cocok untuk testing harian.

Untuk melihat semua versi beserta catatan perubahannya, kunjungi halaman
[Releases](https://github.com/evanalmunawar/Ledga/releases).

> Perangkat kebanyakan memakai arsitektur `arm64-v8a`. Jika APK di atas tidak
> terpasang, cek halaman [Releases](https://github.com/evanalmunawar/Ledga/releases/tag/latest)
> untuk varian `armeabi-v7a` atau `x86_64`.

## Fitur

### Tersedia di versi awal (v0.x)
- Pencatatan pengeluaran dari dompet/rekening bank
- Pencatatan pemasukan dari dompet/rekening bank
- Manajemen banyak dompet/akun (kas, bank, e-wallet)
- Mode terang & gelap (mengikuti tema sistem)
- Dukungan mata uang Rupiah (IDR) dan Dolar AS (USD) dengan kurs manual
- Database lokal SQLite — tidak butuh koneksi internet sama sekali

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
