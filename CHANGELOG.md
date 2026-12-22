# Changelog

Semua perubahan penting pada proyek ini akan dicatat di file ini.

## [Belum dirilis]

## [1.0.0] - 2026-12-22

### Diubah
- Android: backup otomatis sistem (Google) dimatikan untuk data Ledga. Untuk memindahkan atau menyelamatkan data, pakai Backup atau Sinkron WiFi di aplikasi

### Ditambahkan
- Asisten AI: model dideteksi otomatis dari API key, jadi nama model tidak perlu diketik. Penyedia Gemini, Claude, OpenRouter, dan OpenAI (key `sk-proj-`/`sk-svcacct-`) juga dikenali dari key-nya. Ada tombol "Deteksi model" di Pengaturan > Asisten AI
- Asisten AI: model cadangan. Pilih beberapa model sesuai urutan; kalau model utama gagal (dihapus, kuota habis, atau penyedia bermasalah), otomatis pindah ke berikutnya, dan daftar model diambil ulang bila sudah tidak tersedia
- Asisten AI: buat gambar dari chat. Permintaan otomatis diarahkan ke model gambar bila penyedia punya (misalnya Gemini atau OpenAI; sering butuh akun berbayar). Gambar hanya ada di memori

## [0.3.0] - 2026-12-22

### Ditambahkan
- Pemberitahuan pembaruan: saat aplikasi dibuka, Ledga memeriksa rilis terbaru di GitHub dan menampilkan pop-up berisi catatan perubahan. Di Android dan Linux (.deb) pembaruan diunduh dan dipasang langsung dari aplikasi. Bisa dimatikan atau diperiksa manual di Pengaturan > Pembaruan
- Asisten AI (tahap 1): gelembung chat mengambang yang bisa digeser dan menempel ke tepi layar (menyelip setelah diam, muncul penuh saat diketuk, dan bergeser sendiri bila menutupi tombol Catat). Pengguna memakai API key sendiri dari penyedia pilihan (Gemini, OpenAI, Claude, DeepSeek, OpenRouter, atau alamat kompatibel OpenAI lain) di Pengaturan > Asisten AI. Key disimpan di penyimpanan aman OS, hanya bisa diganti atau dihapus (tidak bisa dilihat lagi), dan tidak ikut ekspor, backup, atau sinkron WiFi. Percakapan hanya di memori
- Asisten AI (tahap 2): asisten bisa membaca data Ledga lewat alat baca-saja untuk menjawab pertanyaan seperti "berapa pengeluaranku bulan ini?": ringkasan keuangan, dompet, kategori, pencarian transaksi (filter periode, jenis, kategori, dompet, catatan, nominal), ringkasan per kategori/bulan/dompet/hari, anggaran bulan ini, target tabungan, dan utang/piutang. Angka memakai perhitungan yang sama dengan layar aplikasi. Tidak ada alat yang menulis, mengubah, atau menghapus data; nomor rekening dan nama pemilik tidak pernah dikirim. Balasan menampilkan data apa yang dibaca. Ada saklar "Izinkan asisten membaca data Ledga" di Pengaturan > Asisten AI. Model yang tidak mendukung pemanggilan alat otomatis dijawab tanpa data
- Asisten AI (tahap 3): asisten bisa menyiapkan draf transaksi (satu atau banyak, termasuk dari teks mutasi bank yang ditempel), anggaran bulanan per kategori, dan target tabungan. Draf muncul sebagai kartu di chat; kamu meninjau, mengubah barisnya (nominal, tanggal, dompet, kategori, catatan), memilih mana yang ikut, lalu menekan Simpan. Asisten tidak pernah menyimpan sendiri dan tidak bisa menghapus atau mengubah data yang sudah ada. Transaksi yang tampak sudah tercatat diberi tanda dan tidak ikut secara bawaan. Penyimpanan batch bersifat semua-atau-tidak-sama-sekali, dan ada tombol Urungkan selama aplikasi masih terbuka
- Asisten AI (tahap 4): lampirkan mutasi bank di chat lewat ikon klip untuk mencatat banyak transaksi sekaligus. Mendukung file CSV, TXT, dan PDF (teks dibaca langsung di perangkat tanpa paket tambahan; PDF berpassword atau hasil pindai diberi petunjuk memakai foto), serta foto atau screenshot (OCR di perangkat, Android dan iOS). Nomor panjang seperti rekening, kartu, dan telepon disamarkan di perangkat sebelum teks dikirim ke penyedia AI. Isi lampiran hanya dikirim penuh sekali; giliran berikutnya memakai ringkasan

## [0.2.0] - 2026-12-20

### Ditambahkan
- Rilis semi-otomatis: workflow "Naikkan Versi" (manual dari tab Actions) menaikkan versi di pubspec.yaml, CHANGELOG.md, dan aplikasi, membuat tag, lalu memanggil workflow Release yang membuat draft, membangun Android, Linux, Windows, dan macOS, dan baru memublikasikan rilis setelah semuanya berhasil; versi aplikasi tampil di layar Pengaturan
- Lebar konten desktop: halaman yang dibuka dari layar lain tidak lagi dibatasi sendiri-sendiri; seluruh area konten memakai satu batas lebar 1200 (hanya terasa di jendela yang sangat lebar), jadi ukuran form dan detail sama dengan layar utama
- Layar detail ikut gaya baru: kartu utama berwarna dengan angka besar dan progres, baris informasi dalam panel membulat (Target, Utang/Piutang, Transaksi, Akun investasi, Kekayaan bersih, Arus kas, Ekspor laporan), kartu anggaran dengan persentase, dan keadaan kosong yang ramah
- Perbaikan: pilihan (dropdown) kini tampil sesuai yang dipilih di semua layar (sebelumnya bergantung pada setState induk) dan menampilkan "Pilih" bila belum ada pilihan; halaman form/detail dibatasi lebarnya di layar lebar; baris pemilih tanggal dan jam kini berkotak seperti kolom isian
- Navigasi: semua layar (Anggaran, Target, Utang, Berulang, Kalkulator, Split bill, Zakat, Pengaturan, dan sub-layar seperti detail) kini terbuka di dalam shell; sidebar desktop dan bar navigasi ponsel tidak lagi tertutup. Tombol kembali Android menutup sub-layar dulu, lalu kembali ke Beranda, lalu keluar. Bar navigasi ponsel disembunyikan saat keyboard terbuka
- Lainnya dan Pengaturan: ubin Utang menampilkan jumlah yang lewat jatuh tempo atau jatuh tempo dalam 7 hari, dan kartu Pengaturan menampilkan waktu backup terakhir (ikut diperbarui oleh backup otomatis)
- Tab "Lainnya" menggantikan tab Pengaturan: ubin Rencana (Anggaran, Target, Utang, Transaksi berulang) dengan info langsung, Alat (Kalkulator, Split bill, Zakat), Analisis, dan pintu ke Pengaturan; Pengaturan didesain ulang (kartu ringkasan, pilihan tema bergambar, kelompok bersudut tidak seragam); sidebar desktop punya bagian Rencana dan Alat; kartu anggaran bulan ini di Beranda saat anggaran sudah diatur
- Animasi dan splash: transisi antar layar yang lembut (memudar dan naik tipis, layar di bawahnya mengecil sedikit), pergantian tab yang memudar halus, splash animasi singkat saat aplikasi dibuka (menghormati pengaturan kurangi animasi), dan splash native Android berwarna teal dengan logo (termasuk Android 12+)
- Redesain tampilan Fase 5: sisa warna lama dipindah ke warna yang ikut tema terang/gelap (investasi, anggaran, utang, target, backup/impor, pengingat pajak, detail transaksi, kalkulator), tombol aksi berisiko/pemasukan dengan teks yang tetap terbaca di tema gelap, daftar kategori dan riwayat investasi dengan ubin ikon, kartu backup, dan sudut atas sheet dibulatkan lebih besar
- Redesain tampilan Fase 4 dan polesan: label kolom isian kini di dalam kotak (tidak menimpa isi), pilihan/dropdown berbentuk pil dengan menu membulat, hover dan tekan yang halus di sidebar, daftar, chip, dan tombol jendela, mengetuk area kosong melepas fokus di semua layar, Laporan/Kekayaan bersih/Kalkulator ikut gaya baru, tab berbentuk pil
- Perbaikan: jarak antar kolom isian yang menempel (mis. Sinkron WiFi), tombol jendela desktop yang berubah jadi kotak abu-abu saat disentuh kursor (Tooltip di luar Navigator), dan bar navigasi ponsel yang terlalu renggang
- Redesain tampilan Fase 3: Pengaturan jadi panel berkelompok dengan ubin ikon berwarna dan pemilih tema berbentuk pil, onboarding dengan ilustrasi dan indikator langkah, layar kunci dengan logo dan tombol PIN membulat, progress anggaran/target/utang lebih tebal, kartu investasi dan target/utang dengan ubin ikon, keadaan kosong yang lebih ramah, serta komponen tema tambahan (menu, tombol segmen, progress)
- Redesain tampilan Fase 1 (fondasi): palet baru (teal laut, kuning mentega, jeruk; ungu hanya secuil) untuk tema terang dan gelap, font Bricolage Grotesque + Plus Jakarta Sans yang dibundel (offline), tema komponen baru (tombol, input, kartu, dialog, sheet), bar navigasi pil melayang di ponsel, sidebar di desktop, ikon launcher baru (struk dengan huruf L dan koin) termasuk ikon tema Android 13, dan di desktop jendela tanpa title bar bawaan dengan tombol minimize/maximize/close bergaya Ledga
- Scan struk (OCR) di form tambah transaksi: foto struk atau pilih gambar dari galeri (termasuk screenshot m-banking/e-wallet), teks dibaca di perangkat dengan Google ML Kit tanpa internet, lalu jumlah, tanggal & jam, merchant, ID transaksi, nomor referensi, ID terminal, nomor kartu, dan biaya admin diisikan otomatis ke form untuk diperiksa sebelum disimpan. Foto otomatis jadi foto struk transaksi. Hanya Android/iOS; satu struk = satu transaksi
- Sesuaikan saldo dompet/Kantong, template transaksi cepat di Beranda, dan shortcut "Tambah pengeluaran" pada ikon aplikasi
- Pengingat cicilan, utang, dan piutang: notifikasi H-1, hari H, dan harian bila terlambat; peringatan saat pengeluaran mencapai 80% dan 100% anggaran kategori (opsional, tiap-tiap bisa dimatikan)
- Kekayaan bersih: total aset (dompet, investasi, piutang) dikurangi utang, dengan grafik tren dari snapshot harian otomatis. Skema database naik ke versi 15
- Ekspor laporan ke PDF (ringkasan, per kategori, daftar transaksi) dan CSV (semua transaksi dengan detail, pemisah koma atau titik koma), per bulan/tahun/semua
- Kunci aplikasi: PIN 6 digit (disimpan sebagai hash PBKDF2 + salt) dengan opsi buka memakai sidik jari/biometrik, kunci otomatis saat di background (langsung/1/5/15 menit), penguncian sementara setelah 5 kali salah PIN, dan penutup tampilan di daftar aplikasi terbaru. Pengaturan kunci tersimpan di perangkat dan tidak ikut backup
- Pengingat backup: notifikasi berkala (7/14/30 hari, jam bisa diatur) yang diulang harian sampai backup dilakukan; backup yang berhasil menggeser jadwal otomatis
- Pengingat pajak: pengingat buatan pengguna (pajak kendaraan, PBB, lapor SPT, dll.) dengan H-n, notifikasi tiap 3 jam mulai hari H sampai ditandai Selesai (juga lewat tombol di notifikasi), opsi ulang tahunan; ikut backup. Skema database naik ke versi 14
- Izin notifikasi Android (POST_NOTIFICATIONS) diminta saat pengingat diaktifkan
- Kalkulator keuangan (Pengaturan dan layar Investasi): proyeksi investasi dengan setoran bulanan, inflasi, dan pajak; simulasi bunga tabungan/deposito (harian/bulanan/tahunan, majemuk atau ditarik, pajak dengan batas bebas pajak); kalkulator pajak final (bunga, jual saham, dividen, obligasi, tarif sendiri)
- Bunga otomatis pada dompet/Kantong selain kas/tunai: bunga per tahun, cair harian/bulanan/tahunan, pajak bunga opsional; dicatat sebagai pemasukan kategori Bunga, tetap bisa dicatat manual. Skema database naik ke versi 12
- Batas saldo bebas pajak bunga per akun/Kantong (pajak hanya dipotong dari bunga hari saat saldo di atas batas). Skema database naik ke versi 13
- Target tabungan: progres dari saldo dompet/Kantong yang ditautkan atau dari setoran manual, tenggat opsional dengan perkiraan setoran per bulan; ikut backup. Skema database naik ke versi 11
- Nama lengkap dan nomor rekening opsional pada dompet dan Kantong (selain kas/tunai), bisa disalin dari layar Dompet; ikut backup. Skema database naik ke versi 10
- Detail transaksi ala struk: layar rincian (ketuk transaksi) dan detail tambahan opsional saat tambah/edit (judul, subjudul, ID transaksi, dari, sumber dana, acquirer, biaya, merchant, PAN, ID terminal, nomor referensi, field bebas); jam transaksi bisa diatur; pencarian ikut mencakup detail; ikut backup
- Skema database naik ke versi 9
- Anggaran bulanan per kategori (opsional; kategori tanpa anggaran tidak dibatasi), progress juga tampil di Laporan
- Cari dan filter transaksi (kata kunci, tipe, akun, kategori)
- Utang & piutang: pribadi (teman, keluarga, talangan) dan formal (bank/pinjol dengan bunga flat/efektif, tenor, cicilan), pembayaran opsional tercatat ke dompet; ikut backup
- Skema database naik ke versi 8
- Edit transaksi (ketuk transaksi di daftar); transfer akun investasi belum bisa diedit
- Transaksi berulang (mingguan/bulanan/tahunan) di Pengaturan, dicatat otomatis saat aplikasi dibuka, termasuk yang terlewat; ikut backup
- Layar Laporan (ikon grafik di Beranda): donat pengeluaran per kategori dan grafik 6 bulan
- Skema database naik ke versi 7
- Kerangka awal aplikasi: navigasi Beranda, Transaksi, Dompet, Pengaturan
- Database lokal dengan Drift (tabel akun, kategori, transaksi)
- Tema terang & gelap mengikuti sistem
- Dukungan mata uang IDR & USD (kurs manual)
- Workflow GitHub Actions untuk build & sign APK otomatis

### Diubah
- Icon aplikasi baru (dompet, gaya minimalis dengan efek 3D tipis) lengkap dengan adaptive icon dan round icon Android; sumber SVG di `assets/icon/`

