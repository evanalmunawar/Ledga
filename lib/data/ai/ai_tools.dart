import '../../core/l10n/l10n.dart';

/// Deskripsi satu alat yang boleh dipanggil asisten (skema JSON parameter).
class AiToolSpec {
  final String name;
  final String description;
  final Map<String, Object?> parameters;

  const AiToolSpec({
    required this.name,
    required this.description,
    required this.parameters,
  });
}

/// Kumpulan alat yang bisa dipakai asisten. Hasil [call] selalu string JSON
/// (galat pun dikembalikan sebagai JSON `{"error": ...}`), tidak melempar.
abstract class AiToolbox {
  List<AiToolSpec> get specs;

  Future<String> call(String name, Map<String, dynamic> args);
}

/// Nama alat dalam bahasa yang ramah, untuk status "Membaca ...".
String aiToolLabel(String name) {
  switch (name) {
    case 'get_overview':
      return tr('ringkasan keuangan', 'financial overview');
    case 'list_accounts':
      return tr('dompet', 'wallets');
    case 'list_categories':
      return tr('kategori', 'categories');
    case 'search_transactions':
      return tr('transaksi', 'transactions');
    case 'summarize_transactions':
      return tr('ringkasan transaksi', 'transaction summary');
    case 'get_budgets':
      return tr('anggaran', 'budgets');
    case 'get_goals':
      return tr('target tabungan', 'savings goals');
    case 'get_debts':
      return tr('utang dan piutang', 'debts and receivables');
    case 'propose_transactions':
    case 'propose_budget':
    case 'propose_goal':
      return tr('draf perubahan', 'draft changes');
    default:
      return name;
  }
}

/// Rentang tanggal [start, endExclusive).
class AiDateRange {
  final DateTime start;
  final DateTime endExclusive;

  const AiDateRange(this.start, this.endExclusive);

  bool contains(DateTime d) => !d.isBefore(start) && d.isBefore(endExclusive);

  String get startIso => _iso(start);

  String get endIso =>
      _iso(DateTime(endExclusive.year, endExclusive.month, endExclusive.day - 1));
}

String _iso(DateTime d) {
  final m = d.month.toString().padLeft(2, '0');
  final day = d.day.toString().padLeft(2, '0');
  return '${d.year.toString().padLeft(4, '0')}-$m-$day';
}

/// Ubah argumen periode dari AI menjadi rentang tanggal.
///
/// Urutan: [startDate]/[endDate] (YYYY-MM-DD, akhir inklusif), lalu
/// [period] (today, yesterday, this_week, last_week, this_month, last_month,
/// last_30_days, this_year, last_year, all), lalu [fallback]. Mengembalikan
/// null bila tidak ada batas (semua waktu). Melempar [FormatException] bila
/// isinya tidak valid; pesannya ditampilkan ke AI supaya ia bisa memperbaiki.
AiDateRange? resolveAiRange({
  String? period,
  String? startDate,
  String? endDate,
  String? fallback,
  DateTime? now,
}) {
  final n = now ?? DateTime.now();
  final today = DateTime(n.year, n.month, n.day);

  DateTime? parse(String? s) {
    final t = s?.trim() ?? '';
    if (t.isEmpty) return null;
    final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(t);
    if (m == null) {
      throw FormatException('Tanggal harus berformat YYYY-MM-DD: $t');
    }
    return DateTime(
        int.parse(m.group(1)!), int.parse(m.group(2)!), int.parse(m.group(3)!));
  }

  final s = parse(startDate);
  final e = parse(endDate);
  if (s != null || e != null) {
    final last = e ?? today;
    return AiDateRange(
        s ?? DateTime(2000), DateTime(last.year, last.month, last.day + 1));
  }

  final p = (period ?? fallback ?? '').trim();
  switch (p) {
    case '':
    case 'all':
      return null;
    case 'today':
      return AiDateRange(today, DateTime(today.year, today.month, today.day + 1));
    case 'yesterday':
      return AiDateRange(
          DateTime(today.year, today.month, today.day - 1), today);
    case 'this_week':
      final start = DateTime(today.year, today.month, today.day - (today.weekday - 1));
      return AiDateRange(start, DateTime(start.year, start.month, start.day + 7));
    case 'last_week':
      final thisWeek =
          DateTime(today.year, today.month, today.day - (today.weekday - 1));
      return AiDateRange(
          DateTime(thisWeek.year, thisWeek.month, thisWeek.day - 7), thisWeek);
    case 'this_month':
      return AiDateRange(
          DateTime(today.year, today.month, 1), DateTime(today.year, today.month + 1, 1));
    case 'last_month':
      return AiDateRange(
          DateTime(today.year, today.month - 1, 1), DateTime(today.year, today.month, 1));
    case 'last_30_days':
      return AiDateRange(DateTime(today.year, today.month, today.day - 29),
          DateTime(today.year, today.month, today.day + 1));
    case 'this_year':
      return AiDateRange(DateTime(today.year, 1, 1), DateTime(today.year + 1, 1, 1));
    case 'last_year':
      return AiDateRange(DateTime(today.year - 1, 1, 1), DateTime(today.year, 1, 1));
  }
  throw FormatException('Periode tidak dikenal: $p');
}
