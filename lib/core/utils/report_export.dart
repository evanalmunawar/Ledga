/// Satu baris laporan (satu transaksi) yang sudah siap diekspor.
class ReportRow {
  final DateTime date;

  /// income | expense | transfer
  final String type;
  final String category;
  final String account;
  final double amount;
  final String currency;
  final double amountIdr;
  final String note;
  final String title;
  final String merchant;
  final String externalId;
  final String reference;

  /// True untuk transfer dan transaksi yang berasal dari utang/piutang:
  /// tetap tampil di daftar, tapi tidak dihitung di ringkasan pemasukan/
  /// pengeluaran (sama seperti layar Laporan).
  final bool excludedFromSummary;

  const ReportRow({
    required this.date,
    required this.type,
    required this.category,
    required this.account,
    required this.amount,
    required this.currency,
    required this.amountIdr,
    this.note = '',
    this.title = '',
    this.merchant = '',
    this.externalId = '',
    this.reference = '',
    this.excludedFromSummary = false,
  });
}

class ReportSummary {
  final double income;
  final double expense;
  final Map<String, double> expenseByCategory;
  final Map<String, double> incomeByCategory;
  final int transactionCount;

  const ReportSummary({
    required this.income,
    required this.expense,
    required this.expenseByCategory,
    required this.incomeByCategory,
    required this.transactionCount,
  });

  double get net => income - expense;
}

ReportSummary summarizeRows(List<ReportRow> rows) {
  var income = 0.0;
  var expense = 0.0;
  final expenseBy = <String, double>{};
  final incomeBy = <String, double>{};
  for (final r in rows) {
    if (r.excludedFromSummary || r.type == 'transfer') continue;
    if (r.type == 'income') {
      income += r.amountIdr;
      incomeBy[r.category] = (incomeBy[r.category] ?? 0) + r.amountIdr;
    } else if (r.type == 'expense') {
      expense += r.amountIdr;
      expenseBy[r.category] = (expenseBy[r.category] ?? 0) + r.amountIdr;
    }
  }
  return ReportSummary(
    income: income,
    expense: expense,
    expenseByCategory: expenseBy,
    incomeByCategory: incomeBy,
    transactionCount: rows.length,
  );
}

String reportTypeLabel(String type) {
  switch (type) {
    case 'income':
      return 'Pemasukan';
    case 'expense':
      return 'Pengeluaran';
    default:
      return 'Transfer';
  }
}

String _two(int v) => v.toString().padLeft(2, '0');

String reportDate(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${_two(d.month)}-${_two(d.day)}';

String reportTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

String _plainNumber(double v) =>
    v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(2);

/// Meng-escape satu sel CSV. Sel yang mengandung pemisah, tanda kutip, atau
/// baris baru dibungkus tanda kutip. Teks yang diawali = + @ diberi awalan
/// tanda petik agar tidak dieksekusi sebagai rumus saat dibuka di Excel.
String csvEscape(String value, String separator, {bool text = true}) {
  var v = value;
  if (text && v.isNotEmpty && '=+@'.contains(v[0])) v = "'$v";
  final needsQuotes = v.contains(separator) ||
      v.contains('"') ||
      v.contains('\n') ||
      v.contains('\r');
  if (!needsQuotes) return v;
  return '"${v.replaceAll('"', '""')}"';
}

const csvHeaders = [
  'Tanggal',
  'Jam',
  'Tipe',
  'Kategori',
  'Akun',
  'Jumlah',
  'Mata uang',
  'Jumlah (IDR)',
  'Catatan',
  'Judul',
  'Merchant',
  'ID Transaksi',
  'Nomor Referensi',
];

/// Membangun isi CSV (tanpa BOM). [separator] ',' atau ';' (Excel dengan
/// pengaturan regional Indonesia biasanya membutuhkan ';').
String buildCsv(List<ReportRow> rows, {String separator = ','}) {
  final lines = <String>[csvHeaders.map((h) => csvEscape(h, separator, text: false)).join(separator)];
  for (final r in rows) {
    final cells = <String>[
      reportDate(r.date),
      reportTime(r.date),
      reportTypeLabel(r.type),
      csvEscape(r.category, separator),
      csvEscape(r.account, separator),
      _plainNumber(r.amount),
      r.currency,
      _plainNumber(r.amountIdr),
      csvEscape(r.note, separator),
      csvEscape(r.title, separator),
      csvEscape(r.merchant, separator),
      csvEscape(r.externalId, separator),
      csvEscape(r.reference, separator),
    ];
    lines.add(cells.join(separator));
  }
  return '${lines.join('\r\n')}\r\n';
}
