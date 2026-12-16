import '../../../core/database/app_database.dart';
import '../../../core/utils/currency_converter.dart';
import '../../../core/utils/report_export.dart';

/// Mengubah transaksi mentah menjadi baris laporan untuk diekspor.
///
/// [from] sampai sebelum [to] adalah rentang tanggal; keduanya null berarti
/// semua transaksi. Hasil diurutkan dari yang terlama ke terbaru.
List<ReportRow> buildReportRows({
  required List<LedgerEntry> transactions,
  required List<Account> accounts,
  required List<Category> categories,
  required Map<String, TransactionDetail> details,
  required Set<String> debtTransactionIds,
  required double? usdToIdrRate,
  DateTime? from,
  DateTime? to,
}) {
  final accountById = {for (final a in accounts) a.id: a};
  final categoryById = {for (final c in categories) c.id: c};

  final rows = <ReportRow>[];
  for (final tx in transactions) {
    if (from != null && tx.date.isBefore(from)) continue;
    if (to != null && !tx.date.isBefore(to)) continue;

    final account = accountById[tx.accountId];
    final currency = account?.currency ?? 'IDR';
    final detail = details[tx.id];

    var accountLabel = account?.name ?? '-';
    if (tx.type == 'transfer') {
      final target = accountById[tx.toAccountId]?.name ?? '-';
      accountLabel = '$accountLabel > $target';
    }

    rows.add(ReportRow(
      date: tx.date,
      type: tx.type,
      category: tx.type == 'transfer'
          ? '-'
          : (categoryById[tx.categoryId]?.name ?? 'Tanpa kategori'),
      account: accountLabel,
      amount: tx.amount,
      currency: currency,
      amountIdr: convertToIdr(
        amount: tx.amount,
        currencyCode: currency,
        usdToIdrRate: usdToIdrRate,
      ),
      note: tx.note,
      title: detail?.title ?? '',
      merchant: detail?.merchant ?? '',
      externalId: detail?.externalId ?? '',
      reference: detail?.referenceNumber ?? '',
      excludedFromSummary:
          tx.type == 'transfer' || debtTransactionIds.contains(tx.id),
    ));
  }
  rows.sort((a, b) => a.date.compareTo(b.date));
  return rows;
}
