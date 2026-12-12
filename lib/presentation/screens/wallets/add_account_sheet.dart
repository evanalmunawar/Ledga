import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/account_type_helper.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk menambah akun/dompet baru, atau mengedit
/// akun yang sudah ada jika [existing] diisi.
///
/// [forcedParentAccountId] dipakai saat tombol tambah Kantong ditekan dari
/// dalam dompet tertentu: dompet induknya sudah pasti, jadi pemilihan
/// "jadikan Kantong dari dompet mana" di form disembunyikan.
Future<void> showAddAccountSheet(
  BuildContext context, {
  Account? existing,
  String? forcedParentAccountId,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddAccountSheet(
      existing: existing,
      forcedParentAccountId: forcedParentAccountId,
    ),
  );
}

class _AddAccountSheet extends ConsumerStatefulWidget {
  final Account? existing;
  final String? forcedParentAccountId;

  const _AddAccountSheet({this.existing, this.forcedParentAccountId});

  @override
  ConsumerState<_AddAccountSheet> createState() => _AddAccountSheetState();
}

class _AddAccountSheetState extends ConsumerState<_AddAccountSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _balanceController;

  late String _selectedType;
  late String _selectedCurrency;
  String? _selectedParentAccountId;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;

  /// Kantong tidak bisa diubah jadi dompet biasa atau sebaliknya saat
  /// edit -- parentAccountId hanya ditentukan sekali saat akun dibuat,
  /// supaya tidak ada histori transaksi yang jadi rancu induknya berubah.
  bool get _isCreatingPocket =>
      !_isEditing &&
      (widget.forcedParentAccountId != null || _selectedParentAccountId != null);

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
    _selectedParentAccountId = existing?.parentAccountId ?? widget.forcedParentAccountId;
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
        parentAccountId: widget.forcedParentAccountId ?? _selectedParentAccountId,
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Dompet yang boleh jadi induk Kantong: hanya dompet biasa (bukan
    // Kantong lain), sesuai aturan "tidak ada Kantong di dalam Kantong".
    final topLevelAccounts = ref.watch(topLevelAccountsStreamProvider).value ?? [];

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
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
                  _isEditing
                      ? (widget.existing!.parentAccountId != null
                          ? 'Edit Kantong'
                          : 'Edit Dompet / Akun')
                      : (_isCreatingPocket ? 'Tambah Kantong' : 'Tambah Dompet / Akun'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (_isCreatingPocket) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Kantong adalah sub-dompet dengan saldo dan riwayat '
                    'transaksi sendiri, menempel ke satu dompet induk.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ],
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: _isCreatingPocket ? 'Nama Kantong' : 'Nama akun',
                    hintText: _isCreatingPocket
                        ? 'Mis. Kantong Liburan, Kantong Darurat'
                        : 'Mis. Dompet Tunai, BCA, GoPay',
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Nama wajib diisi';
                    }
                    return null;
                  },
                ),

                // Pemilihan dompet induk hanya ditampilkan saat membuat
                // akun baru (bukan edit) DAN tidak sedang dipaksa dari
                // tombol tambah Kantong di dalam dompet tertentu (yang
                // induknya sudah pasti).
                if (!_isEditing && widget.forcedParentAccountId == null) ...[
                  const SizedBox(height: 16),
                  DropdownButtonFormField<String?>(
                    value: _selectedParentAccountId,
                    decoration: const InputDecoration(
                      labelText: 'Jadikan Kantong dari dompet (opsional)',
                      border: OutlineInputBorder(),
                      helperText: 'Kosongkan untuk membuat dompet baru yang berdiri sendiri',
                      helperMaxLines: 2,
                    ),
                    items: [
                      const DropdownMenuItem<String?>(
                        value: null,
                        child: Text('Tidak -- dompet baru'),
                      ),
                      ...topLevelAccounts.map(
                        (acc) => DropdownMenuItem<String?>(
                          value: acc.id,
                          child: Text(acc.name),
                        ),
                      ),
                    ],
                    onChanged: (value) {
                      setState(() => _selectedParentAccountId = value);
                    },
                  ),
                ],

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
      ),
    );
  }
}
