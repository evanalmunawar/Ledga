import 'dart:convert';
import 'dart:ffi' show Abi;
import 'dart:io' show Platform;

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_version.dart';

/// Rilis yang lebih baru daripada versi yang terpasang.
class AppUpdate {
  final String version;
  final String notes;
  final Uri downloadUrl;

  const AppUpdate(this.version, this.notes, this.downloadUrl);
}

/// Memeriksa rilis resmi terbaru di GitHub. Draft dan prerelease (termasuk
/// tag "latest" dari build main) tidak ikut dikembalikan endpoint ini.
class UpdateChecker {
  static const _url =
      'https://api.github.com/repos/evanalmunawar/Ledga/releases/latest';
  static const _autoKey = 'update_auto_check';
  static const _skipKey = 'update_skipped_version';

  /// Build Play Store diperbarui oleh Play Store sendiri, jadi dimatikan.
  static const enabled = !bool.fromEnvironment('PLAY_STORE');

  static Future<bool> autoCheck() async =>
      (await SharedPreferences.getInstance()).getBool(_autoKey) ?? true;

  static Future<void> setAutoCheck(bool value) async =>
      (await SharedPreferences.getInstance()).setBool(_autoKey, value);

  static Future<void> skip(String version) async =>
      (await SharedPreferences.getInstance()).setString(_skipKey, version);

  static Future<bool> isSkipped(String version) async =>
      (await SharedPreferences.getInstance()).getString(_skipKey) == version;

  /// null berarti sudah versi terbaru. Melempar bila gagal memeriksa.
  static Future<AppUpdate?> check() async {
    final res = await http.get(Uri.parse(_url), headers: const {
      'Accept': 'application/vnd.github+json',
    }).timeout(const Duration(seconds: 10));
    if (res.statusCode == 404) return null; // belum ada rilis
    if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');

    final json = jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>;
    final version = (json['tag_name'] as String).replaceFirst('v', '');
    if (!isNewer(version, appVersion)) return null;

    final suffix = _assetSuffix();
    var url = json['html_url'] as String;
    for (final asset in json['assets'] as List<dynamic>) {
      if (suffix != null && (asset['name'] as String).endsWith(suffix)) {
        url = asset['browser_download_url'] as String;
        break;
      }
    }
    return AppUpdate(version, (json['body'] as String?) ?? '', Uri.parse(url));
  }

  /// Membandingkan "X.Y.Z" per angka (0.10.0 lebih baru daripada 0.9.0).
  static bool isNewer(String remote, String current) {
    List<int> parts(String v) =>
        v.split('.').map((p) => int.tryParse(p) ?? 0).toList();
    final a = parts(remote), b = parts(current);
    for (var i = 0; i < 3; i++) {
      final x = i < a.length ? a[i] : 0;
      final y = i < b.length ? b[i] : 0;
      if (x != y) return x > y;
    }
    return false;
  }

  static String? _assetSuffix() {
    if (Platform.isAndroid) {
      final abi = Abi.current();
      if (abi == Abi.androidArm64) return 'arm64-v8a-release.apk';
      if (abi == Abi.androidArm) return 'armeabi-v7a-release.apk';
      if (abi == Abi.androidX64) return 'x86_64-release.apk';
      return null;
    }
    if (Platform.isLinux) return '.deb';
    if (Platform.isWindows) return 'windows-x64.zip';
    if (Platform.isMacOS) return 'macos.zip';
    return null;
  }
}
