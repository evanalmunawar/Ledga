import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/data/ai/statement_text.dart';

void main() {
  test('nomor panjang disamarkan, nominal beraturan tidak', () {
    final m = maskSensitiveNumbers(
        'Rek 1234567890 sebesar 1.250.000 dan 1250000000.50 telp 081234567890 token 123456789012');
    expect(m.count, 3);
    expect(
      m.text,
      'Rek ****7890 sebesar 1.250.000 dan 1250000000.50 telp ****7890 token ****9012',
    );
    expect(maskSensitiveNumbers('Rp 38000 dan 9999999').count, 0);
  });

  test('decode file teks: BOM, utf-8, dan Latin-1', () {
    expect(
        decodeStatementBytes(Uint8List.fromList([0xEF, 0xBB, 0xBF, 0x41, 0xC3, 0xA9])),
        'A\u00e9');
    expect(decodeStatementBytes(Uint8List.fromList([0x41, 0xE9])), 'A\u00e9');
  });

  test('teks dirapikan', () {
    final a = buildAttachment(
        name: 'x.csv', kind: 'csv', raw: 'a\t b\r\n\r\n\r\n\r\nc   d  \r\n');
    expect(a.text, 'a  b\n\nc  d');
  });

  test('isi panjang dipotong di batas baris', () {
    final long = List.generate(100, (i) => 'baris nomor \$i').join('\n');
    final t = buildAttachment(name: 'big', kind: 'text', raw: long, maxChars: 300);
    expect(t.truncated, isTrue);
    expect(t.text.length, lessThanOrEqualTo(300));
    expect(t.text.endsWith('9'), isTrue);
  });

  test('pesan lampiran dibungkus pembatas dan memuat instruksi', () {
    final a = buildAttachment(name: 'x.csv', kind: 'csv', raw: 'a\nb');
    final c = composeAttachmentMessage(a, 'Catat semua');
    expect(c, contains('<<<LAMPIRAN\na\nb\nLAMPIRAN>>>\nCatat semua'));
    expect(c, contains('x.csv'));
    expect(attachmentStub(a, 'Catat'), contains('x.csv'));
  });
}
