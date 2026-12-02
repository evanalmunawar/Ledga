# Arsitektur Ledga

Dokumen ini menjelaskan struktur folder dan pola arsitektur yang dipakai di proyek Ledga, supaya kontributor baru (atau Evan sendiri enam bulan dari sekarang) bisa cepat orientasi.

## Struktur folder

```
lib/
├── main.dart                      # Entry point aplikasi
├── core/                          # Hal-hal lintas fitur, tidak spesifik satu layar
│   ├── constants/                 # Konstanta global (nama app, enum tipe transaksi, dll)
│   ├── database/                  # Skema & instance database Drift
│   ├── theme/                     # Definisi warna & tema terang/gelap
│   └── utils/                     # Fungsi utilitas (formatter mata uang, dll)
├── data/
│   ├── models/                    # Model data ringan untuk UI (bukan tabel database)
│   └── repositories/              # Lapisan akses data (query ke database, abstraksi)
└── presentation/
    ├── providers/                 # Riverpod providers (state management)
    ├── screens/                   # Satu folder per fitur/layar utama
    │   ├── home/
    │   ├── transactions/
    │   ├── wallets/
    │   └── settings/
    └── widgets/                   # Widget kecil yang dipakai ulang di beberapa layar
```

## Mengapa Drift (bukan sqflite langsung)?

`drift` dipilih karena:
- Query dicek saat kompilasi (type-safe), mengurangi bug SQL yang baru ketahuan saat runtime
- Migrasi skema database lebih terstruktur saat fitur baru (investasi, dll) ditambahkan nanti
- Tetap berjalan di atas SQLite murni, lewat `sqlite3_flutter_libs` — cocok untuk kebutuhan offline-first

## Alur data

```
UI (screens/widgets)
   ↓ membaca/menulis lewat
Riverpod providers
   ↓ memanggil
Repository (data/repositories)
   ↓ query ke
AppDatabase (Drift, core/database)
   ↓ disimpan di
SQLite lokal di perangkat
```

Repository belum diimplementasikan penuh di versi awal — saat ini provider langsung mengakses `AppDatabase` untuk skeleton awal. Seiring fitur bertambah, logika query sebaiknya dipindah ke kelas repository supaya `screens/` tetap bersih dari detail database.

## Rencana penambahan fitur investasi

Saat fase investasi dikerjakan, rencananya akan ditambahkan:
- Tabel baru: `investments`, `investment_valuations` (riwayat nilai dari waktu ke waktu), `dividends`
- Folder baru: `lib/presentation/screens/investments/`
- Kalkulator investasi sebagai widget terpisah di `lib/presentation/widgets/` atau folder fitur sendiri `lib/presentation/screens/calculator/`

## Konvensi kode

- Jalankan `flutter analyze` sebelum commit — proyek ini pakai `flutter_lints`.
- Nama file: `snake_case.dart`. Nama kelas: `PascalCase`.
- Komentar dan dokumentasi dalam proyek ini ditulis dalam Bahasa Indonesia agar konsisten, namun nama variabel/fungsi tetap dalam Bahasa Inggris mengikuti konvensi umum Dart/Flutter.
