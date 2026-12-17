import 'dart:io';
import 'dart:typed_data';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/utils/ocr_rows.dart';

/// Gambar struk beserta teks hasil OCR dalam dua versi: per baris visual
/// ([rowsText]) dan urutan mentah ML Kit ([rawText]).
class ReceiptScanResult {
  final Uint8List imageBytes;
  final String rowsText;
  final String rawText;

  const ReceiptScanResult({
    required this.imageBytes,
    required this.rowsText,
    required this.rawText,
  });
}

/// Mengambil foto/gambar struk lalu mengenali teksnya di perangkat
/// (Google ML Kit, offline). Hanya tersedia di Android dan iOS.
class ReceiptScanner {
  ReceiptScanner._();

  static bool get isSupported => Platform.isAndroid || Platform.isIOS;

  /// Mengembalikan null bila pengguna membatalkan pemilihan gambar.
  static Future<ReceiptScanResult?> scan(ImageSource source) async {
    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 2200,
      maxHeight: 3200,
      imageQuality: 90,
    );
    if (picked == null) return null;

    final recognizer = TextRecognizer(script: TextRecognitionScript.latin);
    try {
      final recognized = await recognizer.processImage(
        InputImage.fromFilePath(picked.path),
      );
      final lines = <OcrLine>[
        for (final block in recognized.blocks)
          for (final line in block.lines)
            OcrLine(
              line.text,
              line.boundingBox.left,
              line.boundingBox.top,
              line.boundingBox.right,
              line.boundingBox.bottom,
            ),
      ];
      return ReceiptScanResult(
        imageBytes: await picked.readAsBytes(),
        rowsText: groupOcrRows(lines),
        rawText: recognized.text,
      );
    } finally {
      await recognizer.close();
    }
  }
}
