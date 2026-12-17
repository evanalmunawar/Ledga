import 'dart:convert';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Menangani enkripsi dan dekripsi data backup Ledga.
///
/// Desain mengikuti prinsip yang sama seperti backup terenkripsi WhatsApp:
/// satu kunci enkripsi acak ("data key") adalah SATU-SATUNYA kunci yang
/// benar-benar mengenkripsi data sesungguhnya. Data key itu sendiri lalu
/// "dibungkus" (dikunci) dua kali secara independen di dalam file:
/// - sekali dikunci oleh kunci turunan dari password pengguna (PBKDF2)
/// - sekali lagi dikunci oleh kunci turunan dari recovery code (PBKDF2)
///
/// Recovery code di sini berperan sebagai "kunci cadangan" untuk data key
/// yang sama -- bukan password itu sendiri yang diturunkan darinya, dan
/// bukan pula recovery code yang diturunkan dari password. Keduanya adalah
/// dua gembok terpisah pada kunci rumah yang sama: dibuka salah satu saja
/// sudah cukup untuk mendapatkan data key, lalu data key itulah yang
/// membuka data sesungguhnya. Ini sengaja dibuat independen (bukan satu
/// diturunkan dari yang lain) supaya mengganti password nanti tidak perlu
/// mengubah recovery code, dan sebaliknya.
///
/// Password TIDAK PERNAH disimpan di mana pun (termasuk di dalam file
/// backup) -- hanya dipakai sesaat untuk menurunkan kunci lewat PBKDF2.
/// Ini berarti jika password dan recovery code sama-sama hilang, data di
/// dalam file backup tidak bisa dipulihkan oleh siapa pun, termasuk oleh
/// pembuat aplikasi ini sendiri (zero-knowledge).
class BackupCrypto {
  static const int _saltLength = 16;
  static const int _pbkdf2Iterations = 210000;
  static const int _keyLengthBits = 256;

  final _random = Random.secure();
  final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _pbkdf2Iterations,
    bits: _keyLengthBits,
  );
  final _aesGcm = AesGcm.with256bits();

  /// Men-generate recovery code baru: 32 byte acak, ditampilkan ke
  /// pengguna sebagai teks heksadesimal yang dikelompokkan per 4 karakter
  /// supaya mudah dibaca dan disalin, mis. "A1B2-C3D4-...".
  String generateRecoveryCode() {
    final bytes = List<int>.generate(32, (_) => _random.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join().toUpperCase();
    final groups = <String>[];
    for (var i = 0; i < hex.length; i += 4) {
      groups.add(hex.substring(i, min(i + 4, hex.length)));
    }
    return groups.join('-');
  }

  String _normalizeRecoveryCode(String code) {
    return code.replaceAll('-', '').replaceAll(' ', '').toUpperCase();
  }

  /// Mengenkripsi [plainJsonBytes] (hasil utf8.encode dari JSON backup)
  /// dengan [password] dan [recoveryCode], menghasilkan Map siap di-encode
  /// sebagai JSON yang akan ditulis ke file `.lda`.
  Future<Map<String, dynamic>> encrypt({
    required List<int> plainJsonBytes,
    required String password,
    required String recoveryCode,
  }) async {
    // Data key: kunci acak sungguhan yang dipakai mengenkripsi data asli.
    final dataKey = await _aesGcm.newSecretKey();
    final dataKeyBytes = await dataKey.extractBytes();

    // Enkripsi data sesungguhnya memakai data key.
    final dataNonce = _aesGcm.newNonce();
    final encryptedData = await _aesGcm.encrypt(
      plainJsonBytes,
      secretKey: dataKey,
      nonce: dataNonce,
    );

    // Kunci data key dengan password (lewat kunci turunan PBKDF2).
    final passwordSalt = _randomBytes(_saltLength);
    final passwordDerivedKey = await _pbkdf2.deriveKeyFromPassword(
      password: password,
      nonce: passwordSalt,
    );
    final passwordNonce = _aesGcm.newNonce();
    final dataKeyLockedByPassword = await _aesGcm.encrypt(
      dataKeyBytes,
      secretKey: passwordDerivedKey,
      nonce: passwordNonce,
    );

    // Kunci data key (lagi) dengan recovery code, secara independen.
    final recoverySalt = _randomBytes(_saltLength);
    final recoveryDerivedKey = await _pbkdf2.deriveKeyFromPassword(
      password: _normalizeRecoveryCode(recoveryCode),
      nonce: recoverySalt,
    );
    final recoveryNonce = _aesGcm.newNonce();
    final dataKeyLockedByRecovery = await _aesGcm.encrypt(
      dataKeyBytes,
      secretKey: recoveryDerivedKey,
      nonce: recoveryNonce,
    );

    return {
      'encrypted': true,
      'algorithm': 'AES-256-GCM',
      'kdf': 'PBKDF2-HMAC-SHA256',
      'kdfIterations': _pbkdf2Iterations,
      'data': {
        'ciphertext': base64Encode(encryptedData.cipherText),
        'nonce': base64Encode(dataNonce),
        'mac': base64Encode(encryptedData.mac.bytes),
      },
      'passwordLock': {
        'salt': base64Encode(passwordSalt),
        'ciphertext': base64Encode(dataKeyLockedByPassword.cipherText),
        'nonce': base64Encode(passwordNonce),
        'mac': base64Encode(dataKeyLockedByPassword.mac.bytes),
      },
      'recoveryLock': {
        'salt': base64Encode(recoverySalt),
        'ciphertext': base64Encode(dataKeyLockedByRecovery.cipherText),
        'nonce': base64Encode(recoveryNonce),
        'mac': base64Encode(dataKeyLockedByRecovery.mac.bytes),
      },
    };
  }

  /// Mendekripsi file backup terenkripsi memakai [password]. Melempar
  /// [BackupDecryptException] jika password salah atau file rusak.
  Future<List<int>> decryptWithPassword({
    required Map<String, dynamic> encryptedJson,
    required String password,
  }) =>
      _decryptInBackground(encryptedJson, password);

  Future<List<int>> _decryptWithPasswordHere({
    required Map<String, dynamic> encryptedJson,
    required String password,
  }) {
    return _decrypt(
      encryptedJson: encryptedJson,
      lockFieldName: 'passwordLock',
      secret: password,
    );
  }

  /// Mendekripsi file backup terenkripsi memakai [recoveryCode]. Melempar
  /// [BackupDecryptException] jika recovery code salah atau file rusak.
  Future<List<int>> decryptWithRecoveryCode({
    required Map<String, dynamic> encryptedJson,
    required String recoveryCode,
  }) {
    return _decrypt(
      encryptedJson: encryptedJson,
      lockFieldName: 'recoveryLock',
      secret: _normalizeRecoveryCode(recoveryCode),
    );
  }

  Future<List<int>> _decrypt({
    required Map<String, dynamic> encryptedJson,
    required String lockFieldName,
    required String secret,
  }) async {
    try {
      final lock = encryptedJson[lockFieldName] as Map<String, dynamic>;
      final salt = base64Decode(lock['salt'] as String);

      final derivedKey = await _pbkdf2.deriveKeyFromPassword(
        password: secret,
        nonce: salt,
      );

      final lockNonce = base64Decode(lock['nonce'] as String);
      final lockCiphertext = base64Decode(lock['ciphertext'] as String);
      final lockMac = Mac(base64Decode(lock['mac'] as String));

      final dataKeyBytes = await _aesGcm.decrypt(
        SecretBox(lockCiphertext, nonce: lockNonce, mac: lockMac),
        secretKey: derivedKey,
      );
      final dataKey = SecretKey(dataKeyBytes);

      final dataSection = encryptedJson['data'] as Map<String, dynamic>;
      final dataNonce = base64Decode(dataSection['nonce'] as String);
      final dataCiphertext = base64Decode(dataSection['ciphertext'] as String);
      final dataMac = Mac(base64Decode(dataSection['mac'] as String));

      return await _aesGcm.decrypt(
        SecretBox(dataCiphertext, nonce: dataNonce, mac: dataMac),
        secretKey: dataKey,
      );
    } catch (e) {
      // Kegagalan decrypt AES-GCM (MAC tidak cocok) atau parsing yang
      // gagal keduanya berarti: password/recovery code salah, atau file
      // rusak/bukan file backup Ledga. Pesan disamarkan sengaja supaya
      // tidak membocorkan detail teknis ke pengguna maupun penyerang.
      throw BackupDecryptException(
        'Password/kode pemulihan salah, atau file ini rusak/bukan backup Ledga.',
      );
    }
  }

  Uint8List _randomBytes(int length) {
    return Uint8List.fromList(List<int>.generate(length, (_) => _random.nextInt(256)));
  }
}

/// Dilempar saat dekripsi gagal: password/recovery code salah, atau file
/// rusak/bukan format backup Ledga. Pesan di dalamnya aman ditampilkan
/// langsung ke pengguna.
class BackupDecryptException implements Exception {
  final String message;
  BackupDecryptException(this.message);

  @override
  String toString() => message;
}

Future<List<int>> _decryptInBackground(
        Map<String, dynamic> encryptedJson, String password) =>
    Isolate.run(() => BackupCrypto()._decryptWithPasswordHere(
        encryptedJson: encryptedJson, password: password));
