import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/l10n/l10n.dart';
import '../ocr/receipt_scanner.dart';
import 'pdf_text.dart';
import 'statement_text.dart';

/// Memilih lampiran mutasi (file atau foto) dan mengubahnya jadi teks di
/// perangkat. Isi lampiran tidak dikirim ke mana pun dari sini; pengiriman
/// ke penyedia AI baru terjadi saat pengguna menekan kirim di chat.
class StatementPicker {
  StatementPicker._();

  static const _maxBytes = 15 * 1024 * 1024;

  /// Foto dibaca dengan OCR ML Kit, yang hanya ada di Android dan iOS.
  static bool get imagesSupported => ReceiptScanner.isSupported;

  /// Pilih file CSV, TXT, atau PDF. Null bila dibatalkan.
  static Future<AiAttachment?> pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      dialogTitle: tr('Pilih file mutasi', 'Pick a statement file'),
      type: FileType.custom,
      allowedExtensions: const ['csv', 'tsv', 'txt', 'pdf'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return null;
    final f = result.files.first;
    if (f.size > _maxBytes) {
      throw AttachmentException(tr('File terlalu besar (maksimal 15 MB).',
          'The file is too large (15 MB max).'));
    }
    Uint8List? bytes = f.bytes;
    final path = f.path;
    if (bytes == null && path != null) bytes = await File(path).readAsBytes();
    if (bytes == null) {
      throw AttachmentException(
          tr('File tidak bisa dibaca.', 'The file could not be read.'));
    }
    final ext = (f.extension ?? '').toLowerCase();

    if (ext == 'pdf') {
      final r = await compute(extractPdfText, bytes);
      if (r.encrypted) {
        throw AttachmentException(tr(
            'PDF ini dikunci dengan password sehingga isinya tidak bisa dibaca. Buka di aplikasi PDF lalu salin teksnya atau simpan sebagai CSV, atau kirim foto atau screenshot halamannya.',
            'This PDF is password-protected, so its content cannot be read. Open it in a PDF app and copy the text or save it as CSV, or send a photo or screenshot of the pages.'));
      }
      if (r.text.trim().length < 40) {
        throw AttachmentException(imagesSupported
            ? tr(
                'Tidak ada teks yang bisa dibaca di PDF ini (mungkin hasil pindai). Coba kirim foto atau screenshot halamannya.',
                'No readable text in this PDF (it may be a scan). Try sending a photo or screenshot of the pages.')
            : tr(
                'Tidak ada teks yang bisa dibaca di PDF ini (mungkin hasil pindai). Coba salin teksnya atau ekspor sebagai CSV.',
                'No readable text in this PDF (it may be a scan). Try copying the text or exporting as CSV.'));
      }
      return buildAttachment(
          name: f.name, kind: 'pdf', raw: r.text, pages: r.pages);
    }

    final text = decodeStatementBytes(bytes);
    if (text.trim().isEmpty) {
      throw AttachmentException(tr('File ini kosong.', 'This file is empty.'));
    }
    final kind = (ext == 'csv' || ext == 'tsv') ? 'csv' : 'text';
    return buildAttachment(name: f.name, kind: kind, raw: text);
  }

  /// Baca teks dari foto atau screenshot mutasi. Null bila dibatalkan.
  static Future<AiAttachment?> pickImage(ImageSource source) async {
    final r = await ReceiptScanner.scan(source);
    if (r == null) return null;
    final text = r.rowsText.trim().isNotEmpty ? r.rowsText : r.rawText;
    if (text.trim().length < 20) {
      throw AttachmentException(tr(
          'Tidak ada teks yang terbaca di gambar. Coba foto yang lebih jelas dan terang.',
          'No text could be read in the image. Try a clearer, brighter photo.'));
    }
    return buildAttachment(
      name: tr('Foto mutasi', 'Statement photo'),
      kind: 'image',
      raw: text,
    );
  }
}
