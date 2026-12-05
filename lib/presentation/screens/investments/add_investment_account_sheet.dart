import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk menambah akun investasi baru, atau
/// mengedit akun yang sudah ada jika [existing] diisi.
Future<void> showAddInvestmentAccountSheet(
  BuildContext context, {
  InvestmentAccount? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddInvestmentAccountSheet(existing: existing),
  );
}

class _AddInvestmentAccountSheet extends ConsumerStatefulWidget {
  final InvestmentAccount? existing;

  const _AddInvestmentAccountSheet({this.existing});

  @override
  ConsumerState<_AddInvestmentAccountSheet> createState() =>
      _AddInvestmentAccountSheetState();
}

class _AddInvestmentAccountSheetState
    extends ConsumerState<_AddInvestmentAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _holderNameController;
  late final TextEditingController _providerController;
  late final TextEditingController _bankController;
  late final TextEditingController _accountNumberController;

  bool _isSaving = false;
  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    _holderNameController =
        TextEditingController(text: existing?.accountHolderName ?? '');
    _providerController = TextEditingController(text: existing?.providerName ?? '');
    _bankController = TextEditingController(text: existing?.rdnBankName ?? '');
    _accountNumberController =
        TextEditingController(text: existing?.rdnAccountNumber ?? '');
  }

  @override
  void dispose() {
    _nameController.dispose();
    _holderNameController.dispose();
    _providerController.dispose();
    _bankController.dispose();
    _accountNumberController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _isSaving = true);

    final repo = ref.read(investmentAccountRepositoryProvider);

    if (_isEditing) {
      await repo.updateAccount(
        widget.existing!.copyWith(
          name: _nameController.text.trim(),
          accountHolderName: _holderNameController.text.trim(),
          providerName: _providerController.text.trim(),
          rdnBankName: _bankController.text.trim(),
          rdnAccountNumber: _accountNumberController.text.trim(),
        ),
      );
    } else {
      await repo.addAccount(
        name: _nameController.text.trim(),
        accountHolderName: _holderNameController.text.trim(),
        providerName: _providerController.text.trim(),
        rdnBankName: _bankController.text.trim(),
        rdnAccountNumber: _accountNumberController.text.trim(),
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: Container(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.9),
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
                  _isEditing ? 'Edit Akun Investasi' : 'Tambah Akun Investasi',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 4),
                Text(
                  'Akun ini bisa menampung berbagai jenis aset sekaligus '
                  '(saham, emas, reksadana, dll).',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.outline,
                      ),
                ),
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama akun',
                    hintText: 'Mis. Ajaib, Stockbit, Bibit',
                    border: OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama akun wajib diisi';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _holderNameController,
                  decoration: const InputDecoration(
                    labelText: 'Nama pemilik rekening (opsional)',
                    hintText: 'Nama sesuai identitas/KTP',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _providerController,
                  decoration: const InputDecoration(
                    labelText: 'Penyedia/sekuritas (opsional)',
                    hintText: 'Mis. Stockbit Sekuritas',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _bankController,
                  decoration: const InputDecoration(
                    labelText: 'Bank RDN (opsional)',
                    hintText: 'Mis. Bank Jago',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),
                TextFormField(
                  controller: _accountNumberController,
                  decoration: const InputDecoration(
                    labelText: 'Nomor rekening RDN (opsional)',
                    hintText: 'Mis. 000000000',
                    border: OutlineInputBorder(),
                  ),
                  keyboardType: TextInputType.number,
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
                        : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan'),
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
