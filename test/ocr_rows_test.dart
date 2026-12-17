import "package:flutter_test/flutter_test.dart";
import 'package:ledga/core/utils/ocr_rows.dart';

void main() {
  test('potongan sejajar digabung kiri ke kanan', () {
    final text = groupOcrRows(const [
      OcrLine('25.000', 300, 102, 380, 122),
      OcrLine('TOTAL', 10, 100, 80, 120),
      OcrLine('TUNAI', 10, 140, 80, 160),
      OcrLine('30.000', 300, 141, 380, 161),
      OcrLine('KOPI KITA', 10, 10, 200, 40),
    ]);
    expect(text, 'KOPI KITA\nTOTAL  25.000\nTUNAI  30.000');
  });

  test('daftar kosong', () {
    expect(groupOcrRows(const []), '');
  });
}
