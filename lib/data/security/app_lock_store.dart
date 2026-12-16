import 'package:shared_preferences/shared_preferences.dart';

class AppLockData {
  final String? hash;
  final String? salt;
  final bool biometric;
  final int graceSeconds;
  final int failedAttempts;
  final DateTime? lockedUntil;

  const AppLockData({
    this.hash,
    this.salt,
    this.biometric = false,
    this.graceSeconds = 60,
    this.failedAttempts = 0,
    this.lockedUntil,
  });
}

/// Penyimpanan pengaturan kunci aplikasi di perangkat (SharedPreferences).
/// Sengaja TIDAK ikut backup: kunci adalah pengaman perangkat ini saja.
class AppLockStore {
  static const _kHash = 'app_lock_hash';
  static const _kSalt = 'app_lock_salt';
  static const _kBiometric = 'app_lock_biometric';
  static const _kGrace = 'app_lock_grace_seconds';
  static const _kFailed = 'app_lock_failed_attempts';
  static const _kLockedUntil = 'app_lock_locked_until_ms';

  Future<AppLockData> load() async {
    final p = await SharedPreferences.getInstance();
    final until = p.getInt(_kLockedUntil);
    return AppLockData(
      hash: p.getString(_kHash),
      salt: p.getString(_kSalt),
      biometric: p.getBool(_kBiometric) ?? false,
      graceSeconds: p.getInt(_kGrace) ?? 60,
      failedAttempts: p.getInt(_kFailed) ?? 0,
      lockedUntil: until == null ? null : DateTime.fromMillisecondsSinceEpoch(until),
    );
  }

  Future<void> savePin(String hash, String salt) async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kHash, hash);
    await p.setString(_kSalt, salt);
  }

  Future<void> saveBiometric(bool value) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kBiometric, value);
  }

  Future<void> saveGrace(int seconds) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kGrace, seconds);
  }

  Future<void> saveAttempts(int failed, DateTime? lockedUntil) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kFailed, failed);
    if (lockedUntil == null) {
      await p.remove(_kLockedUntil);
    } else {
      await p.setInt(_kLockedUntil, lockedUntil.millisecondsSinceEpoch);
    }
  }

  Future<void> clear() async {
    final p = await SharedPreferences.getInstance();
    for (final k in [_kHash, _kSalt, _kBiometric, _kFailed, _kLockedUntil]) {
      await p.remove(k);
    }
  }
}
