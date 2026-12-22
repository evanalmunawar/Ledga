import 'dart:io';

import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';

/// Mengunduh paket pembaruan lalu memasangnya dari dalam aplikasi.
/// Didukung: Android (APK) dan Linux yang dipasang dari .deb.
class UpdateInstaller {
  static const _channel = MethodChannel('ledga/update');

  static bool canInstall(Uri url) =>
      (Platform.isAndroid && url.path.endsWith('.apk')) ||
      (Platform.isLinux &&
          url.path.endsWith('.deb') &&
          Platform.resolvedExecutable.startsWith('/opt/ledga/'));

  static Future<File> download(Uri url, void Function(double?) onProgress) async {
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/${url.pathSegments.last}');
    final client = http.Client();
    try {
      final res = await client.send(http.Request('GET', url));
      if (res.statusCode != 200) throw Exception('HTTP ${res.statusCode}');
      final total = res.contentLength;
      var received = 0;
      final sink = file.openWrite();
      try {
        await for (final chunk
            in res.stream.timeout(const Duration(seconds: 30))) {
          sink.add(chunk);
          received += chunk.length;
          onProgress(total == null ? null : received / total);
        }
      } finally {
        await sink.close();
      }
      if (total != null && received != total) {
        throw Exception('Unduhan tidak lengkap');
      }
      return file;
    } finally {
      client.close();
    }
  }

  /// Mengembalikan false bila Android masih menunggu izin pemasangan.
  /// Di Linux aplikasi langsung dibuka ulang setelah berhasil.
  static Future<bool> install(File file) async {
    if (Platform.isAndroid) {
      final status = await _channel
          .invokeMethod<String>('install', {'path': file.path});
      return status != 'permission';
    }
    // pkexec memunculkan dialog kata sandi sistem.
    final res = await Process.run(
        'pkexec', ['apt-get', 'install', '-y', file.path]);
    if (res.exitCode != 0) throw Exception(res.stderr);
    await Process.start('/usr/bin/ledga', [], mode: ProcessStartMode.detached);
    exit(0);
  }
}
