import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/ledga_icons.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/icon_mapper.dart';
import 'ledga_tile.dart';

/// Satu baris item transaksi, menampilkan kategori, catatan, tanggal, dan jumlah.
class TransactionListItem extends StatelessWidget {
  final LedgerEntry transaction;
  final Category? category;
  final Account? account;
  final VoidCallback? onTap;

  /// Judul dari detail transaksi (jika diisi); menggantikan nama kategori.
  final String? titleOverride;

  const TransactionListItem({
    super.key,
    required this.transaction,
    this.category,
    this.account,
    this.onTap,
    this.titleOverride,
  });

  @override
  Widget build(BuildContext context) {
    final isExpense = transaction.type == 'expense';
    final isIncome = transaction.type == 'income';
    final colors = TileColors.forTransaction(context, transaction.type);
    final s = Theme.of(context).colorScheme;

    final title = titleOverride ??
        category?.name ??
        (transaction.type == 'transfer' ? 'Transfer' : 'Tanpa kategori');

    final subtitleParts = <String>[
      DateFormat('d MMM yyyy', 'id_ID').format(transaction.date),
      if (account != null) account!.name,
      if (transaction.note.isNotEmpty) transaction.note,
    ];

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 7),
        child: Row(
          children: [
            LedgaTile(
              markup: category != null
                  ? IconMapper.markup(category!.iconName)
                  : LedgaIcons.swap,
              colors: colors,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join(' • '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(
              '${isExpense ? '-' : isIncome ? '+' : ''}${CurrencyFormatter.format(transaction.amount, currencyCode: account?.currency ?? 'IDR')}',
              style: TextStyle(
                color: colors.fg,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
