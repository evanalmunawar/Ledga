# Proses Release Ledga

Build dan penandatanganan (signing) APK dilakukan **sepenuhnya lewat GitHub Actions**, bukan secara lokal. Dokumen ini menjelaskan cara kerjanya dan cara memicu rilis baru.

## Secrets yang dibutuhkan

Workflow `.github/workflows/build-android.yml` membutuhkan 4 repository secrets berikut (Settings → Secrets and variables → Actions):

| Nama Secret | Isi |
|---|---|
| `ANDROID_KEYSTORE_BASE64` | Isi file keystore `.jks` yang sudah di-encode base64 |
| `ANDROID_KEYSTORE_PASSWORD` | Password keystore |
| `ANDROID_KEY_ALIAS` | Alias key di dalam keystore (mis. `ledga`) |
| `ANDROID_KEY_PASSWORD` | Password key/alias (untuk keystore format PKCS12, ini sama dengan password keystore) |

Lihat riwayat percakapan/catatan pribadi untuk panduan lengkap cara generate keystore — intinya:

```bash
keytool -genkeypair -v -keystore ledga-release.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias ledga

base64 -w 0 ledga-release.jks > ledga-release-base64.txt
# isi ledga-release-base64.txt dipaste ke secret ANDROID_KEYSTORE_BASE64
```

**Jangan pernah** commit file `.jks` atau password ke repository.

## Kapan build berjalan

Workflow `build-android.yml` berjalan otomatis saat:
- Push ke branch `main` → build APK debug-signed-as-release untuk testing, diunggah sebagai artifact
- Push tag berawalan `v` (mis. `v0.1.0`) → build APK **dan** App Bundle (`.aab`), lalu otomatis membuat GitHub Release dengan file-file tersebut terlampir
- Pull request ke `main` → build untuk validasi (tanpa release)
- Manual lewat tab **Actions** → **Build Android** → **Run workflow**

## Cara membuat rilis baru

1. Pastikan `pubspec.yaml` versi sudah dinaikkan (mis. `version: 0.2.0+2`)
2. Commit dan push ke `main`
3. Buat tag dan push:
   ```bash
   git tag v0.2.0
   git push origin v0.2.0
   ```
4. Buka tab **Actions** di GitHub, tunggu workflow selesai
5. APK dan App Bundle akan otomatis muncul di halaman **Releases** repo ini

## Mengunduh APK hasil build tanpa membuat release

Setiap kali workflow berjalan (termasuk dari push biasa ke `main`), APK hasil build tersedia sebagai **artifact** di halaman run workflow tersebut (tab Actions → pilih run → bagian Artifacts), berlaku 30 hari.

## Rencana ke Play Store

File `.aab` (Android App Bundle) yang dihasilkan saat push tag adalah format yang dibutuhkan untuk upload ke Google Play Console. Proses upload ke Play Console sendiri masih manual (belum diotomatisasi lewat `fastlane` atau Play Developer API) — ini bisa jadi peningkatan di masa depan.
