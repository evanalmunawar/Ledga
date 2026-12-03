import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/account_type_helper.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk menambah akun/dompet baru, atau mengedit
/// akun yang sudah ada jika [existing] diisi.
Future<void> showAddAccountSheet(BuildContext context, {Account? existing}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddAccountSheet(existing: existing),
  );
}

class _AddAccountSheet extends ConsumerStatefulWidget {
  final Account? existing;

  const _AddAccountSheet({this.existing});

  @override
  ConsumerState<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends ConsumerState<_AddAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _balanceController;

  late String _selectedType;
  late String _selectedCurrency;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _nameController = TextEditingController(text: existing?.name ?? '');
    // Saldo awal sengaja dikosongkan (bukan diisi "0") saat menambah akun
    // baru, supaya pengguna tidak perlu menghapus angka default terlebih
    // dahulu -- placeholder "0" cukup ditampilkan lewat hintText.
    // Saat mengedit akun yang sudah ada, nilai aslinya tetap ditampilkan.
    _balanceController = TextEditingController(
      text: existing != null ? _formatPlain(existing.initialBalance) : '',
    );
    _selectedType = existing?.type ?? 'cash';
    _selectedCurrency = existing?.currency ?? AppConstants.currencyIdr;
  }

  String _formatPlain(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toString();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _balanceController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    // Kolom dikosongkan dianggap 0, bukan error -- sesuai perilaku
    // placeholder yang hanya menampilkan "0" sebagai contoh, bukan nilai asli.
    final balanceText = _balanceController.text.trim().replaceAll(',', '.');
    final balance = balanceText.isEmpty ? 0.0 : double.tryParse(balanceText) ?? 0.0;

    final repo = ref.read(accountRepositoryProvider);

    if (_isEditing) {
      await repo.updateAccount(
        widget.existing!.copyWith(
          name: _nameController.text.trim(),
          type: _selectedType,
          currency: _selectedCurrency,
          initialBalance: balance,
        ),
      );
    } else {
      await repo.addAccount(
        name: _nameController.text.trim(),
        type: _selectedType,
        currency: _selectedCurrency,
        initialBalance: balance,
        colorValue: AppColors.primary.value,
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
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
              Text(
                _isEditing ? 'Edit Dompet / Akun' : 'Tambah Dompet / Akun',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 20),
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Nama akun',
                  hintText: 'Mis. Dompet Tunai, BCA, GoPay',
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
              Text(
                'Jenis akun',
                style: Theme.of(context).textTheme.labelLarge,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: AccountTypeHelper.labels.entries.map((entry) {
                  final isSelected = _selectedType == entry.key;
                  return ChoiceChip(
                    label: Text(entry.value),
                    avatar: Icon(
                      AccountTypeHelper.iconFor(entry.key),
                      size: 18,
                    ),
                    selected: isSelected,
                    onSelected: (_) {
                      setState(() => _selectedType = entry.key);
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    flex: 2,
                    child: TextFormField(
                      controller: _balanceController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Saldo awal',
                        hintText: '0',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<String>(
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
                      : Text(_isEditing ? 'Simpan Perubahan' : 'Simpan'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
