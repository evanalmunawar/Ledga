import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:path_provider/path_provider.dart';

import '../backup/backup_crypto.dart';
import '../backup/backup_repository.dart';

/// Kirim-timpa data antar perangkat di jaringan lokal. Isinya backup
/// terenkripsi, dengan kode sekali pakai dari penerima sebagai password.
class LanSync {
  static const port = 47800;
  static const _maxBytes = 200 * 1024 * 1024;

  static String newCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final r = Random.secure();
    return List.generate(8, (_) => chars[r.nextInt(chars.length)]).join();
  }

  static Future<List<String>> addresses() async {
    final list =
        await NetworkInterface.list(type: InternetAddressType.IPv4);
    return [for (final i in list) for (final a in i.addresses) a.address];
  }

  static Future<void> send(
      BackupRepository repo, String host, String code) async {
    final data = await repo.exportEncrypted(password: code);
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final req = await client.post(host, port, '/sync');
      req.contentLength = data.fileBytes.length;
      req.add(data.fileBytes);
      final res = await req.close().timeout(const Duration(minutes: 5));
      final message = await res.transform(utf8.decoder).join();
      if (res.statusCode != 200) throw Exception(message);
    } finally {
      client.close();
    }
  }

  static Future<File> safetyFile() async {
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/sebelum_sinkron.lda');
  }

  /// Menunggu kiriman. [confirm] dipanggil setelah kode terbukti cocok dan
  /// sebelum data ditimpa. Server berhenti setelah berhasil atau 5 gagal.
  static Future<HttpServer> receive({
    required BackupRepository repo,
    required String code,
    required Future<bool> Function() confirm,
    required void Function(String message) onDone,
  }) async {
    final server = await HttpServer.bind(InternetAddress.anyIPv4, port);
    var failures = 0;
    var busy = false;
    server.listen((req) async {
      Future<void> reply(int status, String text) async {
        req.response.statusCode = status;
        req.response.write(text);
        await req.response.close();
      }

      if (busy || req.method != 'POST' || req.uri.path != '/sync') {
        return reply(409, 'Penerima sedang sibuk.');
      }
      busy = true;
      File? incoming;
      try {
        final bytes = <int>[];
        await for (final chunk in req) {
          bytes.addAll(chunk);
          if (bytes.length > _maxBytes) throw Exception('Data terlalu besar');
        }
        // Verifikasi kode dulu, sebelum menyentuh data apa pun.
        try {
          await BackupCrypto().decryptWithPassword(
              encryptedJson:
                  jsonDecode(utf8.decode(bytes)) as Map<String, dynamic>,
              password: code);
        } catch (_) {
          failures++;
          await reply(403, 'Kode salah.');
          if (failures >= 5) {
            await server.close(force: true);
            onDone('Dihentikan: terlalu banyak percobaan gagal.');
          }
          return;
        }
        if (!await confirm()) return reply(403, 'Ditolak oleh penerima.');
        final safety = await safetyFile();
        await safety.writeAsBytes((await repo.exportPlain()).fileBytes,
            flush: true);
        incoming = File('${safety.path}.masuk');
        await incoming.writeAsBytes(bytes, flush: true);
        await repo.importEncryptedWithPassword(
            sourcePath: incoming.path, password: code);
        await reply(200, 'OK');
        await server.close();
        onDone('Data berhasil diterima.');
      } catch (e) {
        await reply(500, 'Penerima gagal memproses data.');
        onDone('Gagal: $e');
        await server.close(force: true);
      } finally {
        busy = false;
        if (incoming != null && await incoming.exists()) {
          await incoming.delete();
        }
      }
    });
    return server;
  }
}
