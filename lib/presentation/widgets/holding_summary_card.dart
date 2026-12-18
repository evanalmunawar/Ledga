import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/asset_type_helper.dart';
import '../../core/utils/currency_formatter.dart';
import '../../data/models/holding_summary.dart';

/// Kartu ringkasan satu holding: nama aset, kuantitas, average cost,
/// dan untung/rugi (jika sudah ada valuasi tercatat).
class HoldingSummaryCard extends StatelessWidget {
  final HoldingSummary summary;
  final VoidCallback? onTap;

  const HoldingSummaryCard({super.key, required this.summary, this.onTap});

  @override
  Widget build(BuildContext context) {
    final gain = summary.unrealizedGain;
    final gainPercent = summary.unrealizedGainPercent;
    final gainColor = gain == null
        ? null
        : gain >= 0
            ? context.ledga.income
            : context.ledga.expense;

    // Saham Indonesia ditampilkan dalam satuan Lot (1 lot = 100 lembar),
    // walau disimpan sebagai lembar di database.
    final usesLotUnit = summary.assetType == 'stock' && summary.currency == 'IDR';
    final displayQuantity =
        usesLotUnit ? summary.currentQuantity / sharesPerLot : summary.currentQuantity;
    final displayUnit = usesLotUnit ? 'lot' : summary.unit;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      AssetTypeHelper.iconFor(summary.assetType),
                      color: Theme.of(context).colorScheme.onPrimaryContainer,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          summary.assetName,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${_formatQuantity(displayQuantity)} $displayUnit',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.outline,
                              ),
                        ),
                      ],
                    ),
                  ),
                  if (gain != null && gainPercent != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${gain >= 0 ? '+' : ''}${CurrencyFormatter.format(gain, currencyCode: summary.currency)}',
                          style: TextStyle(color: gainColor, fontWeight: FontWeight.w600),
                        ),
                        Text(
                          '${gainPercent >= 0 ? '+' : ''}${gainPercent.toStringAsFixed(1)}%',
                          style: TextStyle(color: gainColor, fontSize: 12),
                        ),
                      ],
                    ),
                ],
              ),
              const Divider(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _InfoColumn(
                    label: 'Avg. harga beli',
                    value: CurrencyFormatter.format(
                      summary.averageCost,
                      currencyCode: summary.currency,
                    ),
                  ),
                  _InfoColumn(
                    label: 'Total modal',
                    value: CurrencyFormatter.format(
                      summary.totalCost,
                      currencyCode: summary.currency,
                    ),
                  ),
                  _InfoColumn(
                    label: 'Nilai pasar',
                    value: summary.currentMarketValue != null
                        ? CurrencyFormatter.format(
                            summary.currentMarketValue!,
                            currencyCode: summary.currency,
                          )
                        : 'Belum ada',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatQuantity(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(4);
  }
}

class _InfoColumn extends StatelessWidget {
  final String label;
  final String value;

  const _InfoColumn({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
      ],
    );
  }
}
