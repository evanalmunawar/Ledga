import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/investment_providers.dart';
import '../../providers/repository_providers.dart';
import '../../widgets/holding_summary_card.dart';
import 'add_lot_to_holding_sheet.dart';
import 'add_valuation_sheet.dart';
import 'sell_holding_sheet.dart';

/// Layar detail satu holding: ringkasan, riwayat lot beli/jual, riwayat
/// valuasi, dan riwayat dividen.
class HoldingDetailScreen extends ConsumerWidget {
  final Holding holding;

  const HoldingDetailScreen({super.key, required this.holding});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summaryAsync = ref.watch(holdingSummaryProvider(holding));
    final lotsAsync = ref.watch(lotsForHoldingProvider(holding.id));
    final valuationsAsync = ref.watch(valuationHistoryProvider(holding.id));
    final dividendsAsync = ref.watch(dividendsForHoldingProvider(holding.id));

    return Scaffold(
      appBar: AppBar(
        title: Text(holding.assetName),
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'delete') {
                _confirmDelete(context, ref);
              }
            },
            itemBuilder: (context) => [
              const PopupMenuItem(value: 'delete', child: Text('Hapus holding')),
            ],
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            summaryAsync.when(
              data: (summary) => HoldingSummaryCard(summary: summary),
              loading: () => const Card(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ),
              error: (e, st) => Text('Gagal memuat ringkasan: $e'),
            ),
            const SizedBox(height: 16),

            // Tombol aksi utama
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showAddLotToHoldingSheet(context, holding: holding),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Beli'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showSellHoldingSheet(context, holding: holding),
                    icon: const Icon(Icons.remove, size: 18),
                    label: const Text('Jual'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        showAddValuationSheet(context, holdingId: holding.id),
                    icon: const Icon(Icons.price_change_outlined, size: 18),
                    label: const Text('Catat Harga'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => showAddDividendSheet(context, holding: holding),
                    icon: const Icon(Icons.savings_outlined, size: 18),
                    label: const Text('Dividen'),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 24),
            Text('Riwayat Transaksi', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            lotsAsync.when(
              data: (lots) {
                if (lots.isEmpty) {
                  return const _EmptyHint(text: 'Belum ada transaksi beli/jual.');
                }
                final usesLotUnit =
                    holding.assetType == 'stock' && holding.currency == 'IDR';
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: lots.reversed.map((lot) {
                      final isBuy = lot.lotType == 'buy';
                      final displayQty =
                          usesLotUnit ? lot.quantity / sharesPerLot : lot.quantity;
                      final unitLabel = usesLotUnit ? 'lot' : holding.unit;
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundColor:
                              (isBuy ? AppColors.income : AppColors.expense)
                                  .withOpacity(0.15),
                          child: Icon(
                            isBuy ? Icons.add : Icons.remove,
                            color: isBuy ? AppColors.income : AppColors.expense,
                            size: 18,
                          ),
                        ),
                        title: Text(
                          '${isBuy ? 'Beli' : 'Jual'} ${_formatQty(displayQty)} $unitLabel',
                        ),
                        subtitle: Text(
                          '${DateFormat('d MMM yyyy', 'id_ID').format(lot.date)} • '
                          '@ ${CurrencyFormatter.format(lot.pricePerUnit, currencyCode: holding.currency)}',
                        ),
                        trailing: IconButton(
                          icon: const Icon(Icons.delete_outline, size: 20),
                          onPressed: () => _confirmDeleteLot(context, ref, lot.id),
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Text('Gagal memuat riwayat: $e'),
            ),

            const SizedBox(height: 24),
            Text('Riwayat Valuasi', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            valuationsAsync.when(
              data: (valuations) {
                if (valuations.isEmpty) {
                  return const _EmptyHint(text: 'Belum ada riwayat harga tercatat.');
                }
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: valuations.map((v) {
                      return ListTile(
                        leading: const Icon(Icons.show_chart),
                        title: Text(
                          CurrencyFormatter.format(v.pricePerUnit,
                              currencyCode: holding.currency),
                        ),
                        subtitle: Text(DateFormat('d MMM yyyy', 'id_ID').format(v.date)),
                      );
                    }).toList(),
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Text('Gagal memuat valuasi: $e'),
            ),

            const SizedBox(height: 24),
            Text('Riwayat Dividen', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            dividendsAsync.when(
              data: (dividends) {
                if (dividends.isEmpty) {
                  return const _EmptyHint(text: 'Belum ada dividen tercatat.');
                }
                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    children: dividends.map((d) {
                      final total = d.amountPerShare * d.quantityAtRecord;
                      return ListTile(
                        leading: Icon(
                          Icons.savings_outlined,
                          color: d.isPaid ? null : Theme.of(context).colorScheme.outline,
                        ),
                        title: Text(
                          CurrencyFormatter.format(total, currencyCode: holding.currency),
                        ),
                        subtitle: Text(
                          '${DateFormat('d MMM yyyy', 'id_ID').format(d.date)} • '
                          '${CurrencyFormatter.format(d.amountPerShare, currencyCode: holding.currency)}/${holding.unit}',
                        ),
                        trailing: d.isPaid
                            ? null
                            : Chip(
                                label: const Text('Akan datang', style: TextStyle(fontSize: 11)),
                                visualDensity: VisualDensity.compact,
                                backgroundColor: AppColors.primary.withOpacity(0.1),
                              ),
                      );
                    }).toList(),
                  ),
                );
              },
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, st) => Text('Gagal memuat dividen: $e'),
            ),
          ],
        ),
      ),
    );
  }

  String _formatQty(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(4);
  }

  Future<void> _confirmDeleteLot(BuildContext context, WidgetRef ref, String lotId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus transaksi ini?'),
        content: const Text('Average cost akan dihitung ulang tanpa transaksi ini.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(holdingRepositoryProvider).deleteLot(lotId);
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus holding ini?'),
        content: Text(
          'Seluruh riwayat transaksi, valuasi, dan dividen untuk "${holding.assetName}" '
          'akan ikut terhapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await ref.read(holdingRepositoryProvider).deleteHoldingPermanently(holding.id);
      if (context.mounted) {
        Navigator.of(context).pop();
      }
    }
  }
}

class _EmptyHint extends StatelessWidget {
  final String text;

  const _EmptyHint({required this.text});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.outline,
              ),
        ),
      ),
    );
  }
}
