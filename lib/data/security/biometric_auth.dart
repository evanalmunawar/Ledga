import 'package:local_auth/local_auth.dart';

/// Pembungkus local_auth. Semua kegagalan dianggap "tidak tersedia/gagal"
/// supaya PIN selalu menjadi jalan keluar yang pasti bisa dipakai.
class BiometricAuth {
  final LocalAuthentication _auth = LocalAuthentication();

  /// True jika perangkat punya sensor dan sudah ada sidik jari/wajah yang
  /// terdaftar.
  Future<bool> isAvailable() async {
    try {
      if (!await _auth.isDeviceSupported()) return false;
      if (!await _auth.canCheckBiometrics) return false;
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: true,
          stickyAuth: true,
        ),
      );
    } catch (_) {
      return false;
    }
  }
}
