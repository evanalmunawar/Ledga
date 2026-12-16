import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/report_export.dart';
import 'package:ledga/data/export/report_pdf.dart';

void main() {
  test('PDF laporan berhasil dibuat dan diawali header PDF', () async {
    final rows = [
      ReportRow(
        date: DateTime(2027, 1, 5, 13, 30),
        type: 'expense',
        category: 'Makan',
        account: 'Jago',
        amount: 15000,
        currency: 'IDR',
        amountIdr: 15000,
        note: 'kopi ☕',
      ),
      ReportRow(
        date: DateTime(2027, 1, 6),
        type: 'income',
        category: 'Gaji',
        account: 'Jago',
        amount: 5000000,
        currency: 'IDR',
        amountIdr: 5000000,
      ),
    ];
    final bytes = await buildReportPdf(
      periodLabel: 'Januari 2027',
      rows: rows,
      summary: summarizeRows(rows),
    );
    expect(bytes.length, greaterThan(500));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
