import 'dart:io';
import 'dart:typed_data';

/// file_picker di desktop hanya mengembalikan path; isinya ditulis di sini.
/// Di Android/iOS file sudah ditulis oleh file_picker.
Future<void> writeIfDesktop(String? path, Uint8List bytes) async {
  if (path == null || Platform.isAndroid || Platform.isIOS) return;
  await File(path).writeAsBytes(bytes, flush: true);
}
