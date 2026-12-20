import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/asset_type_helper.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk mencatat pembelian aset investasi baru
/// pada sebuah akun investasi.
///
/// Jika holding dengan jenis aset + nama yang sama sudah ada di akun ini,
/// pembelian ini ditambahkan sebagai lot baru ke holding tersebut (average
/// cost otomatis terupdate). Jika belum ada, holding baru akan dibuat.
Future<void> showAddHoldingSheet(
  BuildContext context, {
  required String investmentAccountId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddHoldingSheet(investmentAccountId: investmentAccountId),
  );
}

class _AddHoldingSheet extends ConsumerStatefulWidget {
  final String investmentAccountId;

  const _AddHoldingSheet({required this.investmentAccountId});

  @override
  ConsumerState<_AddHoldingSheet> createState() => _AddHoldingSheetState();
}

class _AddHoldingSheetState extends ConsumerState<_AddHoldingSheet> {
  final _formKey = GlobalKey<FormState>();
  final _assetNameController = TextEditingController();
  final _quantityController = TextEditingController();
  final _priceController = TextEditingController();
  final _feeController = TextEditingController();
  final _noteController = TextEditingController();

  String _selectedAssetType = 'stock';
  String _selectedCurrency = AppConstants.currencyIdr;
  DateTime? _selectedDate;
  bool _isSaving = false;

  @override
  void dispose() {
    _assetNameController.dispose();
    _quantityController.dispose();
    _priceController.dispose();
    _feeController.dispose();
    _noteController.dispose();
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

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final holdingRepo = ref.read(holdingRepositoryProvider);

    final inputQuantity =
        double.tryParse(_quantityController.text.replaceAll(',', '.')) ?? 0;
    // Saham Indonesia (IDR) diinput dalam satuan Lot, tapi disimpan sebagai
    // lembar di database (satuan dasar) -- 1 lot = 100 lembar.
    final usesLotUnit = _selectedAssetType == 'stock' && _selectedCurrency == 'IDR';
    final quantity = usesLotUnit ? inputQuantity * sharesPerLot : inputQuantity;

    final price = double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0;
    final fee = double.tryParse(_feeController.text.replaceAll(',', '.')) ?? 0;

    var holding = await holdingRepo.findExistingHolding(
      investmentAccountId: widget.investmentAccountId,
      assetType: _selectedAssetType,
      assetName: _assetNameController.text.trim(),
    );

    holding ??= await holdingRepo.createHolding(
      investmentAccountId: widget.investmentAccountId,
      assetType: _selectedAssetType,
      assetName: _assetNameController.text.trim(),
      unit: AssetTypeHelper.defaultUnitFor(_selectedAssetType),
      currency: _selectedCurrency,
    );

    // _selectedDate sengaja boleh null di sini: addLot akan memakai
    // DateTime.now() sebagai default jika pengguna tidak memilih tanggal,
    // sesuai keputusan bahwa tanggal pembelian bersifat opsional.
    await holdingRepo.addLot(
      holdingId: holding.id,
      lotType: 'buy',
      quantity: quantity,
      pricePerUnit: price,
      fee: fee,
      date: _selectedDate,
      note: _noteController.text.trim(),
    );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  bool get _usesLotUnit => _selectedAssetType == 'stock' && _selectedCurrency == 'IDR';

  @override
  Widget build(BuildContext context) {
    final unit =
        _usesLotUnit ? 'lot' : AssetTypeHelper.defaultUnitFor(_selectedAssetType);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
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
                Text(
                  'Catat Pembelian Investasi',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 20),

                Text('Jenis aset', style: Theme.of(context).textTheme.labelLarge),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: AssetTypeHelper.labels.entries.map((entry) {
                    final isSelected = _selectedAssetType == entry.key;
                    return ChoiceChip(
                      label: Text(entry.value),
                      avatar: Icon(AssetTypeHelper.iconFor(entry.key), size: 18),
                      selected: isSelected,
                      onSelected: (_) {
                        setState(() => _selectedAssetType = entry.key);
                      },
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                TextFormField(
                  controller: _assetNameController,
                  decoration: InputDecoration(
                    labelText: 'Nama/kode aset',
                    hintText: _hintForAssetName(_selectedAssetType),
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama aset wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _quantityController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: InputDecoration(
                          labelText: 'Jumlah ($unit)',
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
                          labelText: 'Harga per unit',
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
                      '1 lot = $sharesPerLot lembar. Harga per unit diisi per lembar.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.outline,
                          ),
                    ),
                  ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _feeController,
                        keyboardType:
                            const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Biaya (opsional)',
                          hintText: '0',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: LedgaSelect<String>(
                        value: _selectedCurrency,
                        decoration: const InputDecoration(
                          labelText: 'Mata uang',
                          border: OutlineInputBorder(),
                        ),
                        items: AppConstants.supportedCurrencies
                            .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                            .toList(),
                        onChanged: (value) {
                          if (value != null) {
                            setState(() => _selectedCurrency = value);
                          }
                        },
                      ),
                    ),
                  ],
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
                  subtitle: const Text('Tanggal pembelian (opsional)'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
                const SizedBox(height: 8),

                TextFormField(
                  controller: _noteController,
                  decoration: const InputDecoration(
                    labelText: 'Catatan (opsional)',
                    border: OutlineInputBorder(),
                  ),
                  maxLines: 2,
                ),
                const SizedBox(height: 24),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: context.positiveButtonStyle,
                    onPressed: _isSaving ? null : _save,
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Simpan Pembelian'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _hintForAssetName(String assetType) {
    switch (assetType) {
      case 'stock':
        return 'Mis. BBCA, AAPL';
      case 'gold':
        return 'Mis. Emas Antam, Emas UBS';
      case 'bond':
        return 'Mis. ORI024, SBR012';
      case 'mutualFund':
        return 'Mis. Reksadana Pasar Uang XYZ';
      default:
        return '';
    }
  }
}
