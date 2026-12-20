import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/investment_providers.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk mencatat harga pasar terbaru sebuah holding.
Future<void> showAddValuationSheet(BuildContext context, {required String holdingId}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddValuationSheet(holdingId: holdingId),
  );
}

class _AddValuationSheet extends ConsumerStatefulWidget {
  final String holdingId;

  const _AddValuationSheet({required this.holdingId});

  @override
  ConsumerState<_AddValuationSheet> createState() => _AddValuationSheetState();
}

class _AddValuationSheetState extends ConsumerState<_AddValuationSheet> {
  final _formKey = GlobalKey<FormState>();
  final _priceController = TextEditingController();
  DateTime? _selectedDate;
  bool _isSaving = false;

  @override
  void dispose() {
    _priceController.dispose();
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

    final price = double.tryParse(_priceController.text.replaceAll(',', '.')) ?? 0;

    await ref.read(holdingRepositoryProvider).addValuationSnapshot(
          holdingId: widget.holdingId,
          pricePerUnit: price,
          date: _selectedDate,
        );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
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
              Text('Catat Harga Terbaru', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Untuk melacak kenaikan/penurunan nilai investasi dari waktu ke waktu.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _priceController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  labelText: 'Harga per unit saat ini',
                  hintText: '0',
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                  if (parsed == null || parsed <= 0) {
                    return 'Masukkan harga yang valid';
                  }
                  return null;
                },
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
                  onPressed: _isSaving ? null : _save,
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Menampilkan bottom sheet untuk mencatat dividen/bunga yang diterima,
/// dihitung otomatis dari dividen per lembar dikali kuantitas yang dipegang.
///
/// Tanggal boleh diisi ke masa depan (dividen terjadwal/akan datang) --
/// jika begitu, dividen ini belum masuk ke saldo kas akun investasi
/// sampai tanggalnya tiba dan dicek ulang otomatis saat aplikasi dibuka.
Future<void> showAddDividendSheet(BuildContext context, {required Holding holding}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddDividendSheet(holding: holding),
  );
}

class _AddDividendSheet extends ConsumerStatefulWidget {
  final Holding holding;

  const _AddDividendSheet({required this.holding});

  @override
  ConsumerState<_AddDividendSheet> createState() => _AddDividendSheetState();
}

class _AddDividendSheetState extends ConsumerState<_AddDividendSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountPerShareController = TextEditingController();
  final _noteController = TextEditingController();
  DateTime? _selectedDate;
  bool _isSaving = false;

  @override
  void dispose() {
    _amountPerShareController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    // Dividen boleh dijadwalkan ke masa depan, jadi batas atas tanggal
    // sengaja dilonggarkan (berbeda dari form beli/jual/valuasi yang
    // mencatat kejadian yang sudah lewat).
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(1990),
      lastDate: DateTime.now().add(const Duration(days: 365 * 2)),
    );
    if (picked != null) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _save(double currentQuantity) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final amountPerShare =
        double.tryParse(_amountPerShareController.text.replaceAll(',', '.')) ?? 0;

    await ref.read(holdingRepositoryProvider).addDividend(
          holdingId: widget.holding.id,
          amountPerShare: amountPerShare,
          quantityAtRecord: currentQuantity,
          date: _selectedDate,
          note: _noteController.text.trim(),
        );

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final summaryAsync = ref.watch(holdingSummaryProvider(widget.holding));
    final currentQuantity = summaryAsync.value?.currentQuantity ?? 0;
    final amountPerShare =
        double.tryParse(_amountPerShareController.text.replaceAll(',', '.')) ?? 0;
    final totalDividend = amountPerShare * currentQuantity;
    final isScheduled = _selectedDate != null && _selectedDate!.isAfter(DateTime.now());

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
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
              Text('Catat Dividen', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'Dipegang saat ini: ${_formatQty(currentQuantity)} ${widget.holding.unit}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.outline,
                    ),
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _amountPerShareController,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: InputDecoration(
                  labelText: 'Dividen per ${_singularUnit(widget.holding.unit)}',
                  hintText: '0',
                  border: const OutlineInputBorder(),
                ),
                onChanged: (_) => setState(() {}),
                validator: (value) {
                  final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                  if (parsed == null || parsed <= 0) {
                    return 'Masukkan jumlah yang valid';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 8),
              Text(
                'Total diterima: ${CurrencyFormatter.format(totalDividend, currencyCode: widget.holding.currency)}',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: context.ledga.income,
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
                subtitle: isScheduled
                    ? Text(
                        'Akan datang -- dicairkan otomatis saat tanggalnya tiba',
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.primary),
                      )
                    : null,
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
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  style: context.positiveButtonStyle,
                  onPressed: _isSaving ? null : () => _save(currentQuantity),
                  child: _isSaving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _formatQty(double value) {
    if (value == value.roundToDouble()) return value.toInt().toString();
    return value.toStringAsFixed(4);
  }

  String _singularUnit(String unit) {
    // "lembar" sudah tunggal; dipisah agar mudah diperluas jika ada satuan lain.
    return unit;
  }
}
