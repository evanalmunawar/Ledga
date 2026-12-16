import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../core/utils/reminder_planner.dart' show formatRupiahPlain;
import '../../core/utils/report_export.dart';

/// Font bawaan PDF hanya mendukung aksara Latin; karakter lain diganti '?'
/// supaya tidak muncul kotak kosong atau peringatan font.
String _latin(String s) =>
    String.fromCharCodes(s.runes.map((r) => r <= 255 ? r : 63));

String _money(double v, String currency) {
  if (currency == 'IDR') return formatRupiahPlain(v);
  return 'US\$${v.toStringAsFixed(2)}';
}

String _dmy(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

pw.Widget _cell(String text, {bool bold = false, bool right = false}) {
  return pw.Padding(
    padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 3),
    child: pw.Text(
      _latin(text),
      textAlign: right ? pw.TextAlign.right : pw.TextAlign.left,
      style: pw.TextStyle(
        fontSize: 9,
        fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      ),
    ),
  );
}

pw.Widget _table({
  required List<String> headers,
  required List<List<String>> data,
  required Map<int, pw.TableColumnWidth> widths,
  Set<int> rightAligned = const {},
}) {
  return pw.Table(
    border: pw.TableBorder.all(color: PdfColors.grey400, width: 0.5),
    columnWidths: widths,
    children: [
      pw.TableRow(
        repeat: true,
        decoration: const pw.BoxDecoration(color: PdfColors.grey200),
        children: [
          for (var i = 0; i < headers.length; i++)
            _cell(headers[i], bold: true, right: rightAligned.contains(i)),
        ],
      ),
      for (final row in data)
        pw.TableRow(
          children: [
            for (var i = 0; i < row.length; i++)
              _cell(row[i], right: rightAligned.contains(i)),
          ],
        ),
    ],
  );
}

/// Membuat PDF laporan: ringkasan, pengeluaran/pemasukan per kategori, dan
/// (opsional) daftar transaksi.
Future<Uint8List> buildReportPdf({
  required String periodLabel,
  required List<ReportRow> rows,
  required ReportSummary summary,
  bool includeTransactions = true,
}) async {
  final doc = pw.Document(title: 'Laporan Keuangan Ledga - ${_latin(periodLabel)}');

  List<List<String>> categoryRows(Map<String, double> map, double total) {
    final entries = map.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return [
      for (final e in entries)
        [
          e.key,
          formatRupiahPlain(e.value),
          total <= 0 ? '-' : '${(e.value / total * 100).toStringAsFixed(1)}%',
        ],
    ];
  }

  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4,
      margin: const pw.EdgeInsets.all(32),
      footer: (ctx) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text(
          'Halaman ${ctx.pageNumber} dari ${ctx.pagesCount}',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ),
      build: (ctx) => [
        pw.Text('Laporan Keuangan',
            style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
        pw.Text(_latin(periodLabel), style: const pw.TextStyle(fontSize: 12)),
        pw.SizedBox(height: 16),
        _table(
          headers: const ['Ringkasan', 'Jumlah'],
          data: [
            ['Total pemasukan', formatRupiahPlain(summary.income)],
            ['Total pengeluaran', formatRupiahPlain(summary.expense)],
            ['Selisih (pemasukan - pengeluaran)', formatRupiahPlain(summary.net)],
            ['Jumlah transaksi', '${summary.transactionCount}'],
          ],
          widths: {0: const pw.FlexColumnWidth(3), 1: const pw.FlexColumnWidth(2)},
          rightAligned: {1},
        ),
        if (summary.expenseByCategory.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text('Pengeluaran per kategori',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          _table(
            headers: const ['Kategori', 'Jumlah', '%'],
            data: categoryRows(summary.expenseByCategory, summary.expense),
            widths: {
              0: const pw.FlexColumnWidth(3),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(1),
            },
            rightAligned: {1, 2},
          ),
        ],
        if (summary.incomeByCategory.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text('Pemasukan per kategori',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          _table(
            headers: const ['Kategori', 'Jumlah', '%'],
            data: categoryRows(summary.incomeByCategory, summary.income),
            widths: {
              0: const pw.FlexColumnWidth(3),
              1: const pw.FlexColumnWidth(2),
              2: const pw.FlexColumnWidth(1),
            },
            rightAligned: {1, 2},
          ),
        ],
        if (includeTransactions && rows.isNotEmpty) ...[
          pw.SizedBox(height: 16),
          pw.Text('Daftar transaksi',
              style: pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 6),
          _table(
            headers: const ['Tanggal', 'Tipe', 'Kategori', 'Akun', 'Jumlah', 'Keterangan'],
            data: [
              for (final r in rows)
                [
                  _dmy(r.date),
                  reportTypeLabel(r.type),
                  r.category,
                  r.account,
                  _money(r.amount, r.currency),
                  r.title.isNotEmpty ? r.title : r.note,
                ],
            ],
            widths: {
              0: const pw.FlexColumnWidth(1.4),
              1: const pw.FlexColumnWidth(1.4),
              2: const pw.FlexColumnWidth(1.6),
              3: const pw.FlexColumnWidth(1.6),
              4: const pw.FlexColumnWidth(1.8),
              5: const pw.FlexColumnWidth(2.4),
            },
            rightAligned: {4},
          ),
        ],
        pw.SizedBox(height: 12),
        pw.Text(
          'Ringkasan tidak menghitung transfer antar akun dan transaksi dari '
          'utang/piutang. Nilai mata uang asing dikonversi ke rupiah memakai '
          'kurs yang aktif di aplikasi.',
          style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey700),
        ),
      ],
    ),
  );

  return doc.save();
}
