import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/investment_providers.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk mencatat penjualan sebagian/seluruh
/// kuantitas yang dipegang pada sebuah holding.
Future<void> showSellHoldingSheet(BuildContext context, {required Holding holding}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _SellHoldingSheet(holding: holding),
  );
}

class _SellHoldingSheet extends ConsumerStatefulWidget {
  final Holding holding;

  const _SellHoldingSheet({required this.holding});

  @override
  ConsumerState<_SellHoldingSheet> createState() => _SellHoldingSheetState();
}

class _SellHoldingSheetState extends ConsumerState<_SellHoldingSheet> {
  final _formKey = GlobalKey<FormState>();
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  final _feeController = TextEditingController();
  DateTime? _selectedDate;
  bool _isSaving = false;

  /// Saham Indonesia (IDR) dicatat dalam satuan Lot (1 lot = 100 lembar).
  bool get _usesLotUnit =>
      widget.holding.assetType == 'stock' && widget.holding.currency == 'IDR';

  @override
  void dispose() {
    _quantityController.dispose();
    _priceController.dispose();
    _feeController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save(double currentQuantityInShares) async {
    if (!_formKey.currentState!.validate()) return;

    final inputQuantity =
        double.tryParse(_quantityController.text.replaceAll(',', '.')) ?? 0;
    final quantityInShares = _usesLotUnit ? inputQuantity * sharesPerLot : inputQuantity;

    if (quantityInShares > currentQuantityInShares) {
      final maxDisplay = _usesLotUnit
          ? _formatQty(currentQuantityInShares / sharesPerLot)
          : _formatQty(currentQuantityInShares);
      final unitLabel = _usesLotUnit ? 'lot' : widget.holding.unit;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Jumlah jual melebihi kuantitas yang dipegang ($maxDisplay $unitLabel).'),
        ),
      );
      return;
    }

    setState(() => _isSaving = true);

    final price = double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0;
    final fee = double.tryParse(_feeController.text.replaceAll(',', '.')) ?? 0;

    await ref.read(holdingRepositoryProvider).addLot(
          holdingId: widget.holding.id,
          lotType: 'sell',
          quantity: quantityInShares,
          pricePerUnit: price,
          fee: fee,
          date: _selectedDate,
        );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String _formatQty(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(4);
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(holdingSummaryProvider(widget.holding));
    final currentQuantityInShares = summaryAsync.value?.currentQuantity ?? 0;
    final displayQuantity =
        _usesLotUnit ? currentQuantityInShares / sharesPerLot : currentQuantityInShares;
    final unitLabel = _usesLotUnit ? 'lot' : widget.holding.unit;

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.outlineVariant,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('Catat Penjualan', style: Theme.of(context).textTheme.titleLarge),
                const SizedBox(height: 4),
                Text(
                  'Dipegang saat ini: ${_formatQty(displayQuantity)} $unitLabel',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _quantityController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Jumlah jual ($unitLabel)',
                          hintText: '0',
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(
                            (value ?? '').replaceAll(',', '.'),
                          );
                          if (parsed == null || parsed <= 0) {
                            return 'Wajib diisi';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _priceController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Harga jual per unit',
                          hintText: '0',
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(
                            (value ?? '').replaceAll(',', '.'),
                          );
                          if (parsed == null || parsed <= 0) {
                            return 'Wajib diisi';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                if (_usesLotUnit)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      '1 lot = $sharesPerLot lembar. Harga jual diisi per lembar.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                    ),
                  ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _feeController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Biaya (opsional)',
                    hintText: '0',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(
                    _selectedDate != null
                        ? DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate!)
                        : 'Hari ini (default)',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: context.dangerButtonStyle,
                    onPressed: _isSaving ? null : () => _save(currentQuantityInShares),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan Penjualan'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
