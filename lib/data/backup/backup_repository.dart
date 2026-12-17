import 'dart:convert';
import 'dart:isolate';
import 'dart:io';
import 'dart:typed_data';

import '../../core/database/app_database.dart';
import 'backup_crypto.dart';
import 'backup_serializer.dart';

/// Ekstensi file untuk backup Ledga, terenkripsi maupun tidak.
const String backupFileExtension = 'lda';

/// Hasil dari proses persiapan export: nama file yang disarankan dan isi
/// file dalam bytes, siap diserahkan ke file picker untuk disimpan. Juga
/// membawa recovery code (jika dienkripsi) yang WAJIB ditunjukkan ke
/// pengguna sekali saat itu juga -- karena tidak disimpan di mana pun
/// setelahnya.
///
/// Dipisah dari proses penulisan file fisik karena cara menyimpan file
/// dari bytes berbeda antar platform: di Android, file_picker menulis
/// langsung dari bytes yang diberikan; di desktop, file_picker hanya
/// mengembalikan path lalu aplikasi yang menulisnya sendiri.
class BackupExportResult {
  final Uint8List fileBytes;
  final String? recoveryCode;

  BackupExportResult({required this.fileBytes, this.recoveryCode});

  bool get isEncrypted => recoveryCode != null;
}

/// Mengoordinasikan proses export (serialize -> enkripsi opsional ->
/// siapkan bytes) dan import (baca file -> dekripsi jika perlu -> validasi
/// format -> replace seluruh data) backup Ledga.
class BackupRepository {
  final AppDatabase _db;
  final BackupSerializer _serializer = BackupSerializer();
  final BackupCrypto _crypto = BackupCrypto();

  BackupRepository(this._db);

  /// Menyiapkan seluruh data sebagai bytes JSON TANPA enkripsi -- file apa
  /// adanya bisa dibuka/dibaca oleh siapa pun yang memilikinya. Bytes ini
  /// yang kemudian diserahkan ke file picker untuk disimpan pengguna.
  Future<BackupExportResult> exportPlain({bool includeMedia = true}) async {
    final json = await _serializer.exportToJson(_db, includeMedia: includeMedia);
    final wrapped = {
      ...json,
      'encrypted': false,
    };
    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(wrapped)));
    return BackupExportResult(fileBytes: bytes);
  }

  /// Menyiapkan seluruh data sebagai bytes JSON terenkripsi AES-256-GCM,
  /// dikunci oleh [password]. Recovery code baru akan di-generate otomatis
  /// dan dikembalikan lewat [BackupExportResult.recoveryCode] -- UI WAJIB
  /// menampilkan ini ke pengguna sekali saat itu juga dan mengingatkan
  /// untuk disimpan baik-baik, karena tidak bisa ditampilkan ulang setelahnya.
  Future<BackupExportResult> exportEncrypted(
      {required String password, bool includeMedia = true}) async {
    final json = await _serializer.exportToJson(_db, includeMedia: includeMedia);
    final plainBytes = utf8.encode(jsonEncode(json));

    final recoveryCode = _crypto.generateRecoveryCode();
    final encryptedJson = await _encryptInBackground(
      plainJsonBytes: plainBytes,
      password: password,
      recoveryCode: recoveryCode,
    );

    final wrapped = {
      'appName': 'Ledga',
      'formatVersion': backupFormatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      ...encryptedJson,
    };

    final bytes = Uint8List.fromList(utf8.encode(jsonEncode(wrapped)));

    return BackupExportResult(fileBytes: bytes, recoveryCode: recoveryCode);
  }

  /// Membaca file backup di [sourcePath] dan mengembalikan true jika
  /// file tersebut terenkripsi (perlu password/recovery code untuk dibuka).
  /// Melempar [BackupFormatException] jika file bukan backup Ledga sama sekali.
  Future<bool> isEncryptedBackup(String sourcePath) async {
    final json = await _readJsonFile(sourcePath);
    if (json['appName'] != 'Ledga') {
      throw BackupFormatException('File ini bukan file backup Ledga.');
    }
    return json['encrypted'] == true;
  }

  /// Mengimpor file backup TIDAK terenkripsi dari [sourcePath]. Akan
  /// MENGHAPUS SELURUH data yang ada saat ini dan menggantinya dengan isi
  /// file ini -- pastikan UI sudah meminta konfirmasi sebelum memanggil ini.
  Future<void> importPlain(String sourcePath) async {
    final json = await _readJsonFile(sourcePath);
    if (json['encrypted'] == true) {
      throw BackupFormatException('File ini terenkripsi, gunakan opsi import dengan password.');
    }
    await _serializer.importFromJson(_db, json);
  }

  /// Mengimpor file backup TERENKRIPSI dari [sourcePath] memakai [password].
  /// Lihat [importPlain] soal perilaku replace total.
  Future<void> importEncryptedWithPassword({
    required String sourcePath,
    required String password,
  }) async {
    final json = await _readJsonFile(sourcePath);
    final plainBytes = await _crypto.decryptWithPassword(
      encryptedJson: json,
      password: password,
    );
    final decoded = jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
    await _serializer.importFromJson(_db, decoded);
  }

  /// Sama seperti [importEncryptedWithPassword], tapi memakai recovery
  /// code sebagai pengganti password yang lupa.
  Future<void> importEncryptedWithRecoveryCode({
    required String sourcePath,
    required String recoveryCode,
  }) async {
    final json = await _readJsonFile(sourcePath);
    final plainBytes = await _crypto.decryptWithRecoveryCode(
      encryptedJson: json,
      recoveryCode: recoveryCode,
    );
    final decoded = jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
    await _serializer.importFromJson(_db, decoded);
  }

  Future<Map<String, dynamic>> _readJsonFile(String path) async {
    final file = File(path);
    if (!await file.exists()) {
      throw BackupFormatException('File tidak ditemukan.');
    }
    final content = await file.readAsString();
    try {
      return jsonDecode(content) as Map<String, dynamic>;
    } catch (_) {
      throw BackupFormatException('File ini bukan file backup Ledga yang valid.');
    }
  }
}

/// PBKDF2 berat, jadi dijalankan di isolate supaya tampilan tidak membeku.
/// Fungsi top-level agar closure tidak ikut membawa database.
Future<Map<String, dynamic>> _encryptInBackground({
  required List<int> plainJsonBytes,
  required String password,
  required String recoveryCode,
}) =>
    Isolate.run(() => BackupCrypto().encrypt(
          plainJsonBytes: plainJsonBytes,
          password: password,
          recoveryCode: recoveryCode,
        ));
