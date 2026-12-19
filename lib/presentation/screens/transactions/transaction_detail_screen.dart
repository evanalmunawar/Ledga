import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/icon_mapper.dart';
import '../../../data/repositories/transaction_detail_repository.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../widgets/receipt_section.dart';
import 'add_transaction_sheet.dart';

/// Rincian satu transaksi, mirip struk. Hanya field yang terisi yang tampil.
class TransactionDetailScreen extends ConsumerWidget {
  final String transactionId;
  const TransactionDetailScreen({super.key, required this.transactionId});

  Future<void> _edit(BuildContext context, WidgetRef ref, LedgerEntry tx) async {
    final linked =
        await ref.read(transactionRepositoryProvider).isInvestmentTransfer(tx);
    if (!context.mounted) return;
    if (linked) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Transfer akun investasi belum bisa diedit.')),
      );
      return;
    }
    showAddTransactionSheet(context, existing: tx);
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, LedgerEntry tx) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: const Text(
            'Transaksi ini akan dihapus permanen dan tidak bisa dikembalikan.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Hapus')),
        ],
      ),
    );
    if (ok != true) return;
    await ref.read(transactionRepositoryProvider).deleteTransaction(tx.id);
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches = (ref.watch(transactionsStreamProvider).value ?? [])
        .where((t) => t.id == transactionId);
    if (matches.isEmpty) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final tx = matches.first;
    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    final categories = [
      ...ref.watch(expenseCategoriesProvider).value ?? [],
      ...ref.watch(incomeCategoriesProvider).value ?? [],
    ];
    final detail = ref.watch(transactionDetailsMapProvider)[tx.id];

    Account? accountOf(String? id) {
      for (final a in accounts) {
        if (a.id == id) return a;
      }
      return null;
    }

    Category? category;
    for (final c in categories) {
      if (c.id == tx.categoryId) category = c;
    }

    final account = accountOf(tx.accountId);
    final currency = account?.currency ?? 'IDR';
    final isExpense = tx.type == 'expense';
    final isIncome = tx.type == 'income';
    final color = isExpense
        ? context.ledga.expense
        : isIncome
            ? context.ledga.income
            : context.ledga.lilac;
    final title = detail?.title ??
        category?.name ??
        (tx.type == 'transfer' ? 'Transfer' : 'Transaksi');
    final subtitle = detail?.subtitle;

    // Transaksi lama hanya punya tanggal (jam 00:00), jadi jamnya disembunyikan.
    final hasTime = tx.date.hour != 0 || tx.date.minute != 0;
    final dateText = DateFormat(hasTime ? 'd MMMM yyyy, HH:mm' : 'd MMMM yyyy', 'id_ID')
        .format(tx.date);
    final fee = detail?.fee;

    final rows = <MapEntry<String, String?>>[
      MapEntry(
          'Tipe',
          isIncome
              ? 'Pemasukan'
              : isExpense
                  ? 'Pengeluaran'
                  : 'Transfer'),
      MapEntry(tx.type == 'transfer' ? 'Dari akun' : 'Akun', account?.name),
      if (tx.type == 'transfer') MapEntry('Ke akun', accountOf(tx.toAccountId)?.name),
      MapEntry('Kategori', category?.name),
      MapEntry('Tanggal & waktu', dateText),
      MapEntry('Catatan', tx.note),
      MapEntry('ID Transaksi', detail?.externalId),
      MapEntry('Dari', detail?.fromName),
      MapEntry('Sumber dana', detail?.fundSource),
      MapEntry('Nama acquirer', detail?.acquirer),
      MapEntry('Biaya',
          fee == null ? null : CurrencyFormatter.format(fee, currencyCode: currency)),
      MapEntry('Merchant', detail?.merchant),
      MapEntry('PAN merchant', detail?.merchantPan),
      MapEntry('PAN pelanggan', detail?.customerPan),
      MapEntry('ID terminal', detail?.terminalId),
      MapEntry('Nomor referensi', detail?.referenceNumber),
      for (final e in TransactionDetailRepository.decodeExtra(detail?.extra))
        MapEntry(e.key, e.value),
    ];
    final visible = rows.where((r) => (r.value ?? '').isNotEmpty).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Transaksi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
            onPressed: () => _edit(context, ref, tx),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Hapus',
            onPressed: () => _delete(context, ref, tx),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ReceiptSection(txId: tx.id),
          Center(
            child: CircleAvatar(
              radius: 28,
              backgroundColor: color.withOpacity(0.15),
              child: Icon(
                category != null
                    ? IconMapper.fromName(category.iconName)
                    : Icons.swap_horiz,
                color: color,
                size: 28,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge),
          if (subtitle != null && subtitle.isNotEmpty)
            Text(subtitle,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 8),
          Text(
            '${isExpense ? '-' : isIncome ? '+' : ''}${CurrencyFormatter.format(tx.amount, currencyCode: currency)}',
            textAlign: TextAlign.center,
            style: TextStyle(color: color, fontSize: 28, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 16),
          const Divider(),
          for (final r in visible)
            InkWell(
              onLongPress: () {
                Clipboard.setData(ClipboardData(text: r.value!));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('${r.key} disalin')),
                );
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 4,
                      child: Text(r.key,
                          style: TextStyle(
                              color: Theme.of(context).colorScheme.outline)),
                    ),
                    Expanded(
                      flex: 6,
                      child: Text(r.value!,
                          textAlign: TextAlign.end,
                          style: const TextStyle(fontWeight: FontWeight.w500)),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Tekan lama pada baris untuk menyalin nilainya.',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
