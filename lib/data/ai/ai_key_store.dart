import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Penyimpanan API key AI di penyimpanan aman OS (Android Keystore, iOS
/// Keychain, Windows Credential, libsecret di Linux).
///
/// Dari sisi pengguna key hanya bisa disimpan/diganti dan dihapus, tidak
/// pernah ditampilkan lagi. [read] hanya untuk dipakai [AiService] saat
/// memanggil penyedia AI. Key tidak ikut ekspor, backup, atau sinkron LAN
/// karena semua itu tidak menyentuh penyimpanan ini.
class AiKeyStore {
  AiKeyStore._();

  static const _storage = FlutterSecureStorage();
  static const _keyName = 'ai_api_key';

  static Future<bool> exists() => _storage.containsKey(key: _keyName);

  static Future<void> save(String key) =>
      _storage.write(key: _keyName, value: key.trim());

  static Future<void> delete() => _storage.delete(key: _keyName);

  static Future<String?> read() => _storage.read(key: _keyName);
}
