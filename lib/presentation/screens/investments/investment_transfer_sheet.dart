import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Arah transfer: masuk ke akun investasi (top-up dari dompet) atau keluar
/// dari akun investasi (tarik dana ke dompet).
enum TransferDirection { toInvestment, toWallet }

/// Menampilkan bottom sheet untuk transfer dana antara akun dompet biasa
/// dan sebuah akun investasi (RDN).
Future<void> showInvestmentTransferSheet(
  BuildContext context, {
  required InvestmentAccount investmentAccount,
  required TransferDirection direction,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _InvestmentTransferSheet(
      investmentAccount: investmentAccount,
      direction: direction,
    ),
  );
}

class _InvestmentTransferSheet extends ConsumerStatefulWidget {
  final InvestmentAccount investmentAccount;
  final TransferDirection direction;

  const _InvestmentTransferSheet({
    required this.investmentAccount,
    required this.direction,
  });

  @override
  ConsumerState<_InvestmentTransferSheet> createState() =>
      _InvestmentTransferSheetState();
}

class _InvestmentTransferSheetState extends ConsumerState<_InvestmentTransferSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();
  String? _selectedWalletAccountId;
  DateTime? _selectedDate;
  bool _isSaving = false;

  bool get _isToInvestment => widget.direction == TransferDirection.toInvestment;

  @override
  void dispose() {
    _amountController.dispose();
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
    if (_selectedWalletAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih akun dompet terlebih dahulu')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final amount = double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;
    final service = ref.read(investmentTransferServiceProvider);

    if (_isToInvestment) {
      await service.transferFromWalletToInvestment(
        fromAccountId: _selectedWalletAccountId!,
        investmentAccountId: widget.investmentAccount.id,
        amount: amount,
        date: _selectedDate,
        note: _noteController.text.trim(),
      );
    } else {
      await service.transferFromInvestmentToWallet(
        investmentAccountId: widget.investmentAccount.id,
        toAccountId: _selectedWalletAccountId!,
        amount: amount,
        date: _selectedDate,
        note: _noteController.text.trim(),
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final accountsAsync = ref.watch(accountsStreamProvider);

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
                  _isToInvestment
                      ? 'Top-up ke ${widget.investmentAccount.name}'
                      : 'Tarik dana dari ${widget.investmentAccount.name}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  _isToInvestment
                      ? 'Dana dari dompet akan masuk sebagai saldo kas di akun investasi ini.'
                      : 'Dana dari saldo kas akun investasi ini akan masuk ke dompet pilihanmu.',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 20),

                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Jumlah',
                    hintText: '0',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final parsed = double.tryParse((value ?? '').replaceAll(',', '.'));
                    if (parsed == null || parsed <= 0) {
                      return 'Masukkan jumlah yang valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                Text(
                  _isToInvestment ? 'Dari akun dompet' : 'Ke akun dompet',
                  style: Theme.of(context).textTheme.labelLarge,
                ),
                const SizedBox(height: 8),
                accountsAsync.when(
                  data: (accounts) {
                    if (accounts.isEmpty) {
                      return Text(
                        'Belum ada akun dompet. Tambahkan dulu di tab Dompet.',
                        style: TextStyle(color: Theme.of(context).colorScheme.error),
                      );
                    }
                    _selectedWalletAccountId ??= accounts.first.id;
                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: accounts.map((acc) {
                        final isSelected = _selectedWalletAccountId == acc.id;
                        return ChoiceChip(
                          label: Text(acc.name),
                          selected: isSelected,
                          onSelected: (_) {
                            setState(() => _selectedWalletAccountId = acc.id);
                          },
                        );
                      }).toList(),
                    );
                  },
                  loading: () => const LinearProgressIndicator(),
                  error: (e, st) => Text('Gagal memuat akun dompet: $e'),
                ),
                const SizedBox(height: 16),

                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(
                    _selectedDate != null
                        ? DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate!)
                        : 'Hari ini (default)',
                  ),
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
                    style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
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
      ),
    );
  }
}
