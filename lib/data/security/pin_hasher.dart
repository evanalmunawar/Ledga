import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

/// Hash PIN dengan PBKDF2-HMAC-SHA256 + salt acak. PIN sendiri tidak pernah
/// disimpan. Jumlah iterasi sengaja sedang (PIN hanya 6 digit, jadi
/// perlindungan utama ada pada pembatasan percobaan, bukan pada hash).
class PinHasher {
  static const int _iterations = 10000;

  final _random = Random.secure();
  final _pbkdf2 = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: _iterations,
    bits: 256,
  );

  String newSalt() =>
      base64Encode(List<int>.generate(16, (_) => _random.nextInt(256)));

  Future<String> hash(String pin, String salt) async {
    final key = await _pbkdf2.deriveKeyFromPassword(
      password: pin,
      nonce: base64Decode(salt),
    );
    return base64Encode(await key.extractBytes());
  }

  /// Perbandingan waktu-konstan supaya tidak membocorkan posisi beda.
  bool equals(String a, String b) {
    final x = utf8.encode(a);
    final y = utf8.encode(b);
    var diff = x.length ^ y.length;
    for (var i = 0; i < max(x.length, y.length); i++) {
      final p = i < x.length ? x[i] : 0;
      final q = i < y.length ? y[i] : 0;
      diff |= p ^ q;
    }
    return diff == 0;
  }
}
