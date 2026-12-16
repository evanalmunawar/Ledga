import 'dart:io';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'backup_repository.dart';

/// Backup terenkripsi ke folder pilihan, maksimal sekali per 24 jam,
/// dijalankan saat aplikasi dibuka. Menyimpan 5 file terbaru.
class AutoBackup {
  static const dirKey = 'auto_backup_dir';
  static const lastKey = 'auto_backup_last';
  static const mediaKey = 'auto_backup_media';
  static const passKey = 'auto_backup_password';
  static const secure = FlutterSecureStorage();
  static bool _running = false;

  /// True jika file baru benar-benar ditulis. Melempar jika gagal menulis.
  static Future<bool> run(BackupRepository repo, {bool force = false}) async {
    if (_running) return false;
    _running = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      final dir = prefs.getString(dirKey);
      final password = await secure.read(key: passKey);
      if (dir == null || password == null) return false;
      final now = DateTime.now();
      final last = DateTime.tryParse(prefs.getString(lastKey) ?? '');
      if (!force && last != null && now.difference(last).inHours < 24) {
        return false;
      }
      final result = await repo.exportEncrypted(
          password: password,
          includeMedia: prefs.getBool(mediaKey) ?? true);
      final name = 'ledga_auto_${now.millisecondsSinceEpoch}.$backupFileExtension';
      await File('$dir/$name').writeAsBytes(result.fileBytes, flush: true);
      await prefs.setString(lastKey, now.toIso8601String());
      final old = Directory(dir)
          .listSync()
          .whereType<File>()
          .where((f) => f.uri.pathSegments.last.startsWith('ledga_auto_'))
          .toList()
        ..sort((a, b) => b.path.compareTo(a.path));
      for (final f in old.skip(5)) {
        await f.delete();
      }
      return true;
    } finally {
      _running = false;
    }
  }
}
