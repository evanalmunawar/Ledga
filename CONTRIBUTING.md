# Berkontribusi ke Ledga

Terima kasih sudah tertarik berkontribusi ke Ledga! Proyek ini masih tahap awal, jadi masukan dalam bentuk apa pun sangat dihargai.

## Melaporkan bug atau mengusulkan fitur

Gunakan tab **Issues** di GitHub. Untuk bug, sertakan:
- Langkah untuk mereproduksi
- Perilaku yang diharapkan vs. yang terjadi
- Versi Android/platform yang dipakai

## Mengirim perubahan kode (Pull Request)

1. Fork repo ini, buat branch baru dari `main`
2. Pastikan `flutter analyze` tidak menghasilkan error
3. Pastikan `flutter test` lulus semua
4. Jalankan `dart run build_runner build --delete-conflicting-outputs` jika kamu mengubah skema database di `lib/core/database/tables.dart`
5. Buat Pull Request ke `main` dengan deskripsi yang jelas tentang perubahan yang dibuat

## Setup pengembangan lokal

```bash
git clone https://github.com/evanalmunawar/Ledga.git
cd Ledga
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter run
```

## Gaya kode

- Ikuti `flutter_lints` (sudah dikonfigurasi di `analysis_options.yaml`)
- Nama file `snake_case.dart`, nama kelas `PascalCase`
- Komentar/dokumentasi ditulis dalam Bahasa Indonesia untuk konsistensi dengan proyek ini

## Prioritas pengembangan saat ini

Lihat README.md bagian "Direncanakan" untuk roadmap fitur. Kontribusi untuk fitur dasar (transaksi, dompet) sangat diterima di tahap ini sebelum masuk ke fitur investasi yang lebih kompleks.
