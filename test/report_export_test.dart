import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/report_export.dart';

ReportRow row({
  String type = 'expense',
  String category = 'Makan',
  double amount = 15000,
  String note = '',
  bool excluded = false,
  String currency = 'IDR',
  double? idr,
}) =>
    ReportRow(
      date: DateTime(2027, 1, 5, 13, 30),
      type: type,
      category: category,
      account: 'Jago',
      amount: amount,
      currency: currency,
      amountIdr: idr ?? amount,
      note: note,
      excludedFromSummary: excluded,
    );

void main() {
  group('csvEscape', () {
    test('sel biasa tidak diubah', () {
      expect(csvEscape('Makan siang', ','), 'Makan siang');
    });

    test('pemisah, kutip, dan baris baru dibungkus kutip', () {
      expect(csvEscape('a,b', ','), '"a,b"');
      expect(csvEscape('a;b', ';'), '"a;b"');
      expect(csvEscape('a;b', ','), 'a;b');
      expect(csvEscape('dia bilang "ok"', ','), '"dia bilang ""ok"""');
      expect(csvEscape('baris1\nbaris2', ','), '"baris1\nbaris2"');
    });

    test('teks berawalan rumus diberi tanda petik', () {
      expect(csvEscape('=SUM(A1)', ','), "'=SUM(A1)");
      expect(csvEscape('+62812', ','), "'+62812");
      expect(csvEscape('-diskon', ','), '-diskon');
    });
  });

  group('buildCsv', () {
    test('header dan baris data', () {
      final csv = buildCsv([row(note: 'kopi, susu')]);
      final lines = csv.trimRight().split('\r\n');
      expect(lines.first, startsWith('Tanggal,Jam,Tipe,Kategori,Akun,Jumlah'));
      expect(lines[1],
          '2027-01-05,13:30,Pengeluaran,Makan,Jago,15000,IDR,15000,"kopi, susu",,,,');
      expect(lines.length, 2);
    });

    test('titik koma sebagai pemisah dan desimal', () {
      final csv = buildCsv([row(amount: 12.5, currency: 'USD', idr: 200000)],
          separator: ';');
      expect(csv.split('\r\n')[1], contains(';12.50;USD;200000;'));
    });
  });

  group('summarizeRows', () {
    test('transfer dan transaksi utang tidak dihitung', () {
      final s = summarizeRows([
        row(type: 'income', category: 'Gaji', amount: 5000000),
        row(type: 'expense', category: 'Makan', amount: 20000),
        row(type: 'expense', category: 'Makan', amount: 30000),
        row(type: 'expense', category: 'Transport', amount: 10000),
        row(type: 'transfer', amount: 999999),
        row(type: 'expense', amount: 500000, excluded: true),
      ]);
      expect(s.income, 5000000);
      expect(s.expense, 60000);
      expect(s.net, 4940000);
      expect(s.expenseByCategory['Makan'], 50000);
      expect(s.transactionCount, 6);
    });
  });
}
