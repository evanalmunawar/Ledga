import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';

/// Satu baris anggaran: nama kategori, progress terpakai vs batas.
/// [limit] null berarti kategori ini tidak punya anggaran.
class BudgetProgressTile extends StatelessWidget {
  final String name;
  final double spent;
  final double? limit;
  final VoidCallback? onTap;

  const BudgetProgressTile({
    super.key,
    required this.name,
    required this.spent,
    this.limit,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final limit = this.limit;
    final ratio = (limit == null || limit <= 0) ? 0.0 : spent / limit;
    final l = context.ledga;
    final color = ratio >= 1
        ? l.expense
        : ratio >= 0.8
            ? l.tangerine
            : Theme.of(context).colorScheme.primary;

    return ListTile(
      onTap: onTap,
      title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: limit == null
          ? Text('Terpakai ${CurrencyFormatter.format(spent)} • belum ada anggaran')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 6),
                LinearProgressIndicator(
                  value: ratio.clamp(0.0, 1.0).toDouble(),
                  color: color,
                  minHeight: 10,
                  borderRadius: BorderRadius.circular(5),
                ),
                const SizedBox(height: 6),
                Text(
                  ratio >= 1
                      ? 'Melebihi ${CurrencyFormatter.format(spent - limit)} '
                          '(${CurrencyFormatter.format(spent)} / ${CurrencyFormatter.format(limit)})'
                      : 'Sisa ${CurrencyFormatter.format(limit - spent)} '
                          '(${CurrencyFormatter.format(spent)} / ${CurrencyFormatter.format(limit)})',
                  style: TextStyle(color: ratio >= 1 ? color : null, fontSize: 12),
                ),
              ],
            ),
    );
  }
}
