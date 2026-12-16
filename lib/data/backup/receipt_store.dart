import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Foto struk disimpan sebagai file bernama id transaksi.
class ReceiptStore {
  static Future<File> file(String txId) async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(base.path, 'receipts'));
    await dir.create(recursive: true);
    return File(p.join(dir.path, txId));
  }

  static Future<Map<String, String>> export(Iterable<String> txIds) async {
    final out = <String, String>{};
    for (final id in txIds) {
      final f = await file(id);
      if (await f.exists()) out[id] = base64Encode(await f.readAsBytes());
    }
    return out;
  }

  static Future<void> restore(Map<String, dynamic> data) async {
    for (final e in data.entries) {
      // Tolak id yang bisa keluar dari folder struk.
      if (p.basename(e.key) != e.key || e.key.startsWith('.')) continue;
      await (await file(e.key)).writeAsBytes(base64Decode(e.value as String));
    }
  }
}
