import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/database/app_database.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/icon_mapper.dart';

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
    final color = isExpense
        ? AppColors.expense
        : isIncome
            ? AppColors.income
            : AppColors.primary;

    final title = titleOverride ??
        category?.name ??
        (transaction.type == 'transfer' ? 'Transfer' : 'Tanpa kategori');

    final subtitleParts = <String>[
      DateFormat('d MMM yyyy', 'id_ID').format(transaction.date),
      if (account != null) account!.name,
      if (transaction.note.isNotEmpty) transaction.note,
    ];

    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: color.withOpacity(0.15),
        child: Icon(
          category != null
              ? IconMapper.fromName(category!.iconName)
              : Icons.swap_horiz,
          color: color,
        ),
      ),
      title: Text(title),
      subtitle: Text(
        subtitleParts.join(' • '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        '${isExpense ? '-' : isIncome ? '+' : ''}${CurrencyFormatter.format(transaction.amount, currencyCode: account?.currency ?? 'IDR')}',
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}
