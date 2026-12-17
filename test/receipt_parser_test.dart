import "package:flutter_test/flutter_test.dart";
import 'package:ledga/core/utils/receipt_parser.dart';

void main() {
  final now = DateTime(2026, 12, 18);

  group('parseAmount', () {
    test('format Indonesia dan Inggris', () {
      expect(ReceiptParser.parseAmount('1.234.567'), 1234567);
      expect(ReceiptParser.parseAmount('1.234.567,00'), 1234567);
      expect(ReceiptParser.parseAmount('1,234,567.50'), 1234567.5);
      expect(ReceiptParser.parseAmount('Rp 25.000,-'), 25000);
      expect(ReceiptParser.parseAmount('2.500'), 2500);
      expect(ReceiptParser.parseAmount('25000'), 25000);
      expect(ReceiptParser.parseAmount('12,50'), 12.5);
    });

    test('tidak valid', () {
      expect(ReceiptParser.parseAmount('abc'), isNull);
      expect(ReceiptParser.parseAmount('0'), isNull);
    });
  });

  group('minimarket', () {
    const text = '''
INDOMARET CIKINI
PT INDOMARCO PRISMATAMA
JL. CIKINI RAYA NO 10 JAKARTA
NPWP: 01.234.567.8-901.000
17/12/2026 14:35 KSR:01 STR:1234
AQUA 600ML          2  7.000
ROTI TAWAR          1 16.500
Subtotal                23.500
Diskon                   1.500
Total Belanja           22.000
Tunai                   50.000
Kembali                 28.000
Terima kasih
''';
    test('jumlah, tanggal, merchant', () {
      final p = ReceiptParser.parse(text, now: now);
      expect(p.amount, 22000);
      expect(p.amountGuessed, isFalse);
      expect(p.date, DateTime(2026, 12, 17));
      expect(p.hour, 14);
      expect(p.minute, 35);
      expect(p.merchant, 'INDOMARET CIKINI');
    });
  });

  group('restoran', () {
    const text = '''
Warung Sate Pak Haji
Tgl: 5 Des 2026 19.20
Sate Ayam 2x   50.000
Service Charge 5%   2.500
PPN 10%   5.250
Grand Total   57.750
''';
    test('grand total, tanggal teks', () {
      final p = ReceiptParser.parse(text, now: now);
      expect(p.amount, 57750);
      expect(p.date, DateTime(2026, 12, 5));
      expect(p.merchant, 'Warung Sate Pak Haji');
    });
  });

  group('slip EDC', () {
    const text = '''
BANK MANDIRI
MERCHANT: TOKO MAJU JAYA
TID: 12345678
MID: 000071234567890
NO KARTU: 4567********1234
17-12-26 10:05:33
REF NO: 123456789012
SALE
AMOUNT   Rp 1.250.000,00
''';
    test('detail kartu dan terminal', () {
      final p = ReceiptParser.parse(text, now: now);
      expect(p.amount, 1250000);
      expect(p.date, DateTime(2026, 12, 17));
      expect(p.hour, 10);
      expect(p.minute, 5);
      expect(p.merchant, 'TOKO MAJU JAYA');
      expect(p.terminalId, '12345678');
      expect(p.referenceNumber, '123456789012');
      expect(p.customerPan, '4567********1234');
      expect(p.extra.single.key, 'MID');
    });
  });

  group('screenshot m-banking', () {
    const text = '''
Transaksi Berhasil
17 Desember 2026 • 08:12 WIB
Nominal Transfer
Rp 150.000
Biaya Admin: Rp 2.500
Nama Penerima: BUDI SANTOSO
ID Transaksi: TRX98765432
Sumber Dana: Tabungan BCA
Saldo: Rp 5.000.000
''';
    test('transfer', () {
      final p = ReceiptParser.parse(text, now: now);
      expect(p.amount, 150000);
      expect(p.date, DateTime(2026, 12, 17));
      expect(p.hour, 8);
      expect(p.minute, 12);
      expect(p.merchant, 'BUDI SANTOSO');
      expect(p.externalId, 'TRX98765432');
      expect(p.fee, 2500);
      expect(p.fundSource, 'Tabungan BCA');
    });
  });

  group('kolom label dan nilai terpisah', () {
    const text = '''
ALFAMART
TOTAL
TUNAI
KEMBALI
45.000
50.000
5.000
''';
    test('label dipasangkan dengan angka urutan sama', () {
      final p = ReceiptParser.parse(text, now: now);
      expect(p.amount, 45000);
    });
  });

  group('tebakan dan kosong', () {
    test('tanpa kata kunci: angka terbesar ditandai tebakan', () {
      final p = ReceiptParser.parse('Kopi\nRp 18.000\nRp 2.000', now: now);
      expect(p.amount, 18000);
      expect(p.amountGuessed, isTrue);
    });

    test('teks kosong', () {
      expect(ReceiptParser.parse('', now: now).isEmpty, isTrue);
      expect(ReceiptParser.parse('   \n \n', now: now).isEmpty, isTrue);
    });

    test('tanggal tidak valid ditolak', () {
      final p = ReceiptParser.parse('Total 10.000\n31/02/2026', now: now);
      expect(p.date, isNull);
    });
  });

  test('parseBest memilih hasil dengan field terbanyak', () {
    final best = ReceiptParser.parseBest([
      'asal-asalan',
      'KOPI KITA\n17/12/2026\nTotal 18.000',
    ], now: now);
    expect(best.amount, 18000);
  });
}
