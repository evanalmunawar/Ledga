import 'package:drift/drift.dart' show Value;
import '../../widgets/ledga_controls.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/account_type_helper.dart';
import '../../../core/utils/interest_math.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk menambah dompet/Kantong baru, atau
/// mengedit akun yang sudah ada jika [existing] diisi.
///
/// [forcedParentAccountId] dipakai saat tombol tambah Kantong ditekan dari
/// dalam dompet tertentu yang sudah memakai sistem Kantong: dompet
/// induknya sudah pasti, form langsung ke Kantong baru tanpa menanyakan
/// "Pakai Kantong?" lagi (pertanyaan itu hanya relevan saat membuat
/// DOMPET baru, bukan saat menambah Kantong ke dompet yang sudah ada).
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
  late final TextEditingController _holderController;
  late final TextEditingController _numberController;
  late final TextEditingController _rateController;
  late final TextEditingController _taxController;
  late final TextEditingController _taxFreeController;
  String _interestFrequency = 'monthly';

  late String _selectedType;
  late String _selectedCurrency;
  bool _usesPockets = false;
  bool _isSaving = false;

  bool get _isEditing => widget.existing != null;
  bool get _isAddingPocketToExisting => widget.forcedParentAccountId != null;
  bool get _isEditingMainPocket => _isEditing && widget.existing!.isMainPocket;
  bool get _isEditingPocket => _isEditing && widget.existing!.parentAccountId != null;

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
    _holderController = TextEditingController(text: existing?.accountHolderName ?? '');
    _numberController = TextEditingController(text: existing?.accountNumber ?? '');
    _rateController = TextEditingController(text: _formatOptional(existing?.interestRate));
    _taxController =
        TextEditingController(text: _formatOptional(existing?.interestTaxPercent));
    _taxFreeController =
        TextEditingController(text: _formatOptional(existing?.interestTaxFreeUpTo));
    _interestFrequency = existing?.interestFrequency ?? 'monthly';
    _selectedType = existing?.type ?? 'cash';
    _selectedCurrency = existing?.currency ?? AppConstants.currencyIdr;
    _usesPockets = existing?.usesPockets ?? false;
  }

  String _formatOptional(double? value) =>
      value == null ? '' : _formatPlain(value);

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
    _holderController.dispose();
    _numberController.dispose();
    _rateController.dispose();
    _taxController.dispose();
    _taxFreeController.dispose();
    super.dispose();
  }

  /// Jenis akun yang menentukan apakah field nama lengkap + nomor rekening
  /// muncul. Kantong mengikuti jenis dompet induknya; dompet/akun lain
  /// mengikuti jenis yang sedang dipilih. Kas/tunai tidak punya field ini.
  String _effectiveType(List<Account> accounts) {
    final parentId =
        widget.forcedParentAccountId ?? widget.existing?.parentAccountId;
    if (parentId != null) {
      for (final a in accounts) {
        if (a.id == parentId) return a.type;
      }
    }
    return _selectedType;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final identityVisible =
        _effectiveType(ref.read(accountsStreamProvider).value ?? []) != 'cash';
    final holder = identityVisible ? _holderController.text.trim() : '';
    final number = identityVisible ? _numberController.text.trim() : '';
    final String? holderOrNull = holder.isEmpty ? null : holder;
    final String? numberOrNull = number.isEmpty ? null : number;

    // Bunga otomatis: hanya untuk akun yang menyimpan saldo (bukan dompet
    // induk Kantong) dan bukan kas/tunai. Kosong atau 0 = nonaktif.
    final isPocketContainer =
        !_isEditingPocket && !_isAddingPocketToExisting && _usesPockets;
    final interestAllowed = identityVisible && !isPocketContainer;
    final parsedRate = interestAllowed
        ? double.tryParse(_rateController.text.trim().replaceAll(',', '.'))
        : null;
    final double? interestRate =
        (parsedRate != null && parsedRate > 0) ? parsedRate : null;
    final parsedTax = double.tryParse(_taxController.text.trim().replaceAll(',', '.'));
    final double? interestTax =
        (interestRate != null && parsedTax != null && parsedTax > 0)
            ? parsedTax
            : null;
    final parsedTaxFree =
        double.tryParse(_taxFreeController.text.trim().replaceAll(',', '.'));
    final double? interestTaxFree =
        (interestTax != null && parsedTaxFree != null && parsedTaxFree > 0)
            ? parsedTaxFree
            : null;
    final String? interestFrequency = interestRate == null ? null : _interestFrequency;
    // Dihitung mulai hari ini saat bunga pertama kali diaktifkan.
    final DateTime? interestSettledUntil = interestRate == null
        ? null
        : (widget.existing?.interestSettledUntil ?? dateOnly(DateTime.now()));

    setState(() => _isSaving = true);

    // Kolom dikosongkan dianggap 0, bukan error -- sesuai perilaku
    // placeholder yang hanya menampilkan "0" sebagai contoh, bukan nilai asli.
    final balanceText = _balanceController.text.trim().replaceAll(',', '.');
    final balance = balanceText.isEmpty ? 0.0 : double.tryParse(balanceText) ?? 0.0;

    final repo = ref.read(accountRepositoryProvider);

    if (_isEditing) {
      // usesPockets, parentAccountId, dan isMainPocket SENGAJA tidak
      // disentuh di sini -- field itu permanen sejak akun dibuat (lihat
      // dokumentasi di tabel Accounts), hanya atribut tampilan/nilai yang
      // boleh diedit.
      await repo.updateAccount(
        widget.existing!.copyWith(
          name: _nameController.text.trim(),
          type: _selectedType,
          currency: _selectedCurrency,
          // Dompet yang memakai sistem Kantong selalu bersaldo nol --
          // kolom saldo awal disembunyikan untuknya di form (lihat di
          // bawah), jadi balance di sini tidak relevan untuknya.
          initialBalance: widget.existing!.usesPockets ? 0 : balance,
          accountHolderName: Value(holderOrNull),
          accountNumber: Value(numberOrNull),
          interestRate: Value(interestRate),
          interestFrequency: Value(interestFrequency),
          interestTaxPercent: Value(interestTax),
          interestTaxFreeUpTo: Value(interestTaxFree),
          interestSettledUntil: Value(interestSettledUntil),
        ),
      );
    } else if (_isAddingPocketToExisting) {
      await repo.addPocket(
        name: _nameController.text.trim(),
        parentAccountId: widget.forcedParentAccountId!,
        type: _selectedType,
        currency: _selectedCurrency,
        initialBalance: balance,
        colorValue: AppColors.primary.value,
        accountHolderName: holderOrNull,
        accountNumber: numberOrNull,
        interestRate: interestRate,
        interestFrequency: interestFrequency,
        interestTaxPercent: interestTax,
        interestTaxFreeUpTo: interestTaxFree,
        interestSettledUntil: interestSettledUntil,
      );
    } else {
      await repo.addWallet(
        name: _nameController.text.trim(),
        type: _selectedType,
        currency: _selectedCurrency,
        initialBalance: balance,
        colorValue: AppColors.primary.value,
        usesPockets: _usesPockets,
        accountHolderName: holderOrNull,
        accountNumber: numberOrNull,
        interestRate: interestRate,
        interestFrequency: interestFrequency,
        interestTaxPercent: interestTax,
        interestTaxFreeUpTo: interestTaxFree,
        interestSettledUntil: interestSettledUntil,
      );
    }

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  String get _title {
    if (_isEditingMainPocket) return 'Edit Kantong Utama';
    if (_isEditingPocket) return 'Edit Kantong';
    if (_isEditing) return 'Edit Dompet';
    if (_isAddingPocketToExisting) return 'Tambah Kantong';
    return 'Tambah Dompet';
  }

  @override
  Widget build(BuildContext context) {
    // Kolom saldo awal disembunyikan untuk dompet yang memakai sistem
    // Kantong -- dompet semacam itu selalu bersaldo nol, saldo
    // sesungguhnya ada di Kantong-kantongnya.
    final effectiveType =
        _effectiveType(ref.watch(accountsStreamProvider).value ?? []);
    final showIdentity = effectiveType != 'cash';
    // Dompet induk Kantong tidak menyimpan saldo, jadi tidak berbunga sendiri.
    final showInterest = showIdentity &&
        (_isEditingPocket || _isAddingPocketToExisting || !_usesPockets);
    final rateEntered = (double.tryParse(
                _rateController.text.trim().replaceAll(',', '.')) ??
            0) >
        0;
    final hideBalanceField = _isAddingPocketToExisting
        ? false
        : (_usesPockets && !_isEditingPocket);

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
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
                Text(_title, style: Theme.of(context).textTheme.titleLarge),
                if (_isEditingMainPocket) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Kantong Utama tidak bisa dihapus, tapi namanya boleh diganti.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ],
                if (_isAddingPocketToExisting) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Kantong adalah sub-dompet dengan saldo dan riwayat '
                    'transaksi sendiri.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                ],
                const SizedBox(height: 20),
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: (_isAddingPocketToExisting || _isEditingPocket)
                        ? 'Nama Kantong'
                        : 'Nama dompet',
                    hintText: (_isAddingPocketToExisting || _isEditingPocket)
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

                // Pertanyaan "Pakai Kantong?" HANYA muncul saat membuat
                // DOMPET baru (bukan edit, bukan sedang menambah Kantong
                // ke dompet yang sudah ada) -- pilihan ini permanen sejak
                // dompet dibuat.
                if (!_isEditing && !_isAddingPocketToExisting) ...[
                  const SizedBox(height: 20),
                  Text('Pakai Kantong?', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Kantong cocok untuk bank yang punya beberapa "pos" '
                    'saldo terpisah di dalam satu rekening (mis. Bank '
                    'Jago). Pilihan ini tidak bisa diubah lagi setelah '
                    'dompet dibuat.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Tanpa Kantong')),
                      ButtonSegment(value: true, label: Text('Pakai Kantong')),
                    ],
                    selected: {_usesPockets},
                    onSelectionChanged: (selection) {
                      setState(() => _usesPockets = selection.first);
                    },
                  ),
                  if (_usesPockets) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Kantong Utama akan dibuat otomatis sebagai pos '
                      'default (bisa diganti nama nanti).',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: Theme.of(context).colorScheme.primary,
                          ),
                    ),
                  ],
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

                if (!hideBalanceField)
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
                  )
                else
                  LedgaSelect<String>(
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
                if (showIdentity) ...[
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _holderController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Nama lengkap (opsional)',
                      hintText: 'Sesuai nama di rekening',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _numberController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: effectiveType == 'eWallet'
                          ? 'Nomor akun / HP (opsional)'
                          : 'Nomor rekening (opsional)',
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
                if (showInterest) ...[
                  const SizedBox(height: 20),
                  Text('Bunga (opsional)',
                      style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    'Jika diisi, bunga dicatat otomatis sebagai pemasukan '
                    'kategori Bunga. Kosongkan jika kamu mau mencatat bunga '
                    'manual.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.outline,
                        ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _rateController,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Bunga per tahun',
                      suffixText: '%',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      final n = double.tryParse(v.trim().replaceAll(',', '.'));
                      return n == null || n < 0 || n > 100
                          ? 'Masukkan angka 0-100'
                          : null;
                    },
                  ),
                  if (rateEntered) ...[
                    const SizedBox(height: 12),
                    Text('Bunga cair', style: Theme.of(context).textTheme.labelMedium),
                    const SizedBox(height: 8),
                    SegmentedButton<String>(
                      segments: [
                        for (final e in interestFrequencyLabels.entries)
                          ButtonSegment(value: e.key, label: Text(e.value)),
                      ],
                      selected: {_interestFrequency},
                      onSelectionChanged: (s) =>
                          setState(() => _interestFrequency = s.first),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _taxController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Pajak bunga (opsional)',
                        helperText: 'Mis. 20 untuk pajak final bunga bank',
                        suffixText: '%',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final n = double.tryParse(v.trim().replaceAll(',', '.'));
                        return n == null || n < 0 || n > 100
                            ? 'Masukkan angka 0-100'
                            : null;
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _taxFreeController,
                      keyboardType:
                          const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Bebas pajak jika saldo ≤ (opsional)',
                        helperText: 'Mis. 7500000. Kosongkan jika pajak '
                            'berlaku untuk semua saldo.',
                        helperMaxLines: 2,
                        prefixText: 'Rp ',
                        border: OutlineInputBorder(),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) return null;
                        final n = double.tryParse(v.trim().replaceAll(',', '.'));
                        return n == null || n < 0 ? 'Angka tidak valid' : null;
                      },
                    ),
                  ],
                ],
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
