import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/currency_formatter.dart';
import 'ledga_controls.dart';

/// Satu kartu anggaran: nama kategori, persentase, dan progress terpakai vs
/// batas. [limit] null berarti kategori ini tidak punya anggaran.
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
    final s = Theme.of(context).colorScheme;
    final ratio = (limit == null || limit <= 0) ? 0.0 : spent / limit;
    final l = context.ledga;
    final color = ratio >= 1
        ? l.expense
        : ratio >= 0.8
            ? l.tangerine
            : s.primary;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: HoverSurface(
        color: s.surfaceContainer,
        radius: 24,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 15),
                    ),
                  ),
                  if (limit != null)
                    Text(
                      '${(ratio * 100).round()}%',
                      style: TextStyle(
                        fontFamily: 'BricolageGrotesque',
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                        color: color,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              if (limit == null)
                Text(
                  'Terpakai ${CurrencyFormatter.format(spent)} • belum ada anggaran',
                  style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
                )
              else ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(5),
                  child: LinearProgressIndicator(
                    value: ratio.clamp(0.0, 1.0).toDouble(),
                    color: color,
                    minHeight: 10,
                    backgroundColor: s.surfaceContainerHighest,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  ratio >= 1
                      ? 'Melebihi ${CurrencyFormatter.format(spent - limit)} '
                          '(${CurrencyFormatter.format(spent)} / ${CurrencyFormatter.format(limit)})'
                      : 'Sisa ${CurrencyFormatter.format(limit - spent)} '
                          '(${CurrencyFormatter.format(spent)} / ${CurrencyFormatter.format(limit)})',
                  style: TextStyle(
                    color: ratio >= 1 ? color : s.onSurfaceVariant,
                    fontSize: 12,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
