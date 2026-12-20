// ignore: unnecessary_import
import 'dart:typed_data';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart' show ImageSource;
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../../core/utils/icon_mapper.dart';
import '../../../core/utils/receipt_parser.dart';
import '../../../data/backup/receipt_store.dart';
import '../../../data/ocr/receipt_scanner.dart';
import '../../../data/repositories/transaction_detail_repository.dart';
import '../../providers/budget_alert.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Menampilkan bottom sheet untuk menambah transaksi baru.
///
/// [initialType] menentukan tab yang terbuka pertama kali: 'expense' atau 'income'.
Future<void> showAddTransactionSheet(
  BuildContext context, {
  String initialType = 'expense',
  LedgerEntry? existing,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => _AddTransactionSheet(
      initialType: existing?.type ?? initialType,
      existing: existing,
    ),
  );
}

class _AddTransactionSheet extends ConsumerStatefulWidget {
  final String initialType;

  final LedgerEntry? existing;

  const _AddTransactionSheet({required this.initialType, this.existing});

  @override
  ConsumerState<_AddTransactionSheet> createState() =>
      _AddTransactionSheetState();
}

class _AddTransactionSheetState extends ConsumerState<_AddTransactionSheet> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _noteController = TextEditingController();

  late String _type;
  String? _selectedAccountId;
  String? _selectedCategoryId;
  DateTime _selectedDate = DateTime.now();
  bool _isSaving = false;

  static const _detailLabels = <String, String>{
    'title': 'Judul',
    'subtitle': 'Subjudul',
    'externalId': 'ID transaksi',
    'fromName': 'Dari',
    'fundSource': 'Sumber dana',
    'acquirer': 'Nama acquirer',
    'fee': 'Biaya',
    'merchant': 'Merchant',
    'merchantPan': 'PAN merchant',
    'customerPan': 'PAN pelanggan',
    'terminalId': 'ID terminal',
    'referenceNumber': 'Nomor referensi',
  };
  final Map<String, TextEditingController> _dc = {
    for (final k in _detailLabels.keys) k: TextEditingController(),
  };
  // Field bebas: tiap item = [controller label, controller nilai].
  final List<List<TextEditingController>> _extra = [];
  bool _hasDetail = false;
  final _detailCtl = ExpansionTileController();

  // Scan struk (OCR di perangkat). Hanya untuk transaksi baru.
  Uint8List? _receiptBytes;
  ParsedReceipt? _scanned;
  bool _isScanning = false;
  String? _scanError;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType;
    final tx = widget.existing;
    if (tx != null) {
      _amountController.text = tx.amount == tx.amount.roundToDouble()
          ? tx.amount.toStringAsFixed(0)
          : tx.amount.toString();
      _noteController.text = tx.note;
      _selectedAccountId = tx.accountId;
      _selectedCategoryId = tx.categoryId;
      _selectedDate = tx.date;

      final d = ref.read(transactionDetailsMapProvider)[tx.id];
      if (d != null) {
        _hasDetail = true;
        void fill(String key, String? value) => _dc[key]!.text = value ?? '';
        fill('title', d.title);
        fill('subtitle', d.subtitle);
        fill('externalId', d.externalId);
        fill('fromName', d.fromName);
        fill('fundSource', d.fundSource);
        fill('acquirer', d.acquirer);
        final fee = d.fee;
        fill(
          'fee',
          fee == null
              ? null
              : (fee == fee.roundToDouble()
                    ? fee.toStringAsFixed(0)
                    : fee.toString()),
        );
        fill('merchant', d.merchant);
        fill('merchantPan', d.merchantPan);
        fill('customerPan', d.customerPan);
        fill('terminalId', d.terminalId);
        fill('referenceNumber', d.referenceNumber);
        for (final e in TransactionDetailRepository.decodeExtra(d.extra)) {
          _extra.add([
            TextEditingController(text: e.key),
            TextEditingController(text: e.value),
          ]);
        }
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _noteController.dispose();
    for (final c in _dc.values) {
      c.dispose();
    }
    for (final pair in _extra) {
      pair[0].dispose();
      pair[1].dispose();
    }
    super.dispose();
  }

  Future<void> _runScan(ImageSource source) async {
    setState(() {
      _isScanning = true;
      _scanError = null;
    });
    try {
      final r = await ReceiptScanner.scan(source);
      if (!mounted) return;
      if (r == null) {
        setState(() => _isScanning = false);
        return;
      }
      final parsed = ReceiptParser.parseBest([r.rowsText, r.rawText]);
      setState(() {
        _isScanning = false;
        _receiptBytes = r.imageBytes;
        _scanned = parsed;
        _applyScan(parsed);
      });
      if (parsed.hasDetail) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          try {
            _detailCtl.expand();
          } catch (_) {}
        });
      }
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isScanning = false;
        _scanError = 'Gagal memproses gambar. Coba foto yang lebih jelas.';
      });
    }
  }

  /// Mengisi form dari hasil OCR. Hanya field yang terbaca yang diisi.
  void _applyScan(ParsedReceipt p) {
    String num(double v) =>
        v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toString();
    final amount = p.amount;
    if (amount != null) _amountController.text = num(amount);
    final d = p.date;
    if (d != null) {
      _selectedDate = DateTime(
        d.year,
        d.month,
        d.day,
        p.hour ?? _selectedDate.hour,
        p.minute ?? _selectedDate.minute,
      );
    }
    void fill(String key, String? v) {
      if (v != null) _dc[key]!.text = v;
    }

    fill('merchant', p.merchant);
    fill('externalId', p.externalId);
    fill('referenceNumber', p.referenceNumber);
    fill('terminalId', p.terminalId);
    fill('acquirer', p.acquirer);
    fill('fromName', p.fromName);
    fill('fundSource', p.fundSource);
    fill('merchantPan', p.merchantPan);
    fill('customerPan', p.customerPan);
    final fee = p.fee;
    if (fee != null) _dc['fee']!.text = num(fee);
    final merchant = p.merchant;
    if (merchant != null && _noteController.text.trim().isEmpty) {
      _noteController.text = merchant;
    }
    for (final e in p.extra) {
      final exists = _extra.any((pair) => pair[0].text.trim() == e.key);
      if (!exists) {
        _extra.add([
          TextEditingController(text: e.key),
          TextEditingController(text: e.value),
        ]);
      }
    }
  }

  String _scanSummary(ParsedReceipt p) {
    if (p.isEmpty) {
      return 'Teks struk tidak terbaca. Coba foto lebih dekat, terang, dan '
          'tidak miring, atau isi manual.';
    }
    final filled = <String>[
      if (p.amount != null) 'jumlah',
      if (p.date != null) p.hour != null ? 'tanggal & jam' : 'tanggal',
      if (p.merchant != null) 'merchant',
      if (p.hasDetail) 'detail',
    ];
    final b = StringBuffer(
      'Terisi: ${filled.isEmpty ? '-' : filled.join(', ')}. '
      'Periksa dulu sebelum menyimpan.',
    );
    if (p.amount == null) {
      b.write(' Jumlah tidak ditemukan, isi manual.');
    } else if (p.amountGuessed) {
      b.write(' Jumlah hanya ditebak dari angka terbesar, pastikan benar.');
    }
    return b.toString();
  }

  Widget _scanSection(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final p = _scanned;
    final bytes = _receiptBytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () => _runScan(ImageSource.camera),
                icon: const Icon(Icons.document_scanner_outlined),
                label: const Text('Scan struk'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _isScanning
                    ? null
                    : () => _runScan(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Dari galeri'),
              ),
            ),
          ],
        ),
        if (_isScanning)
          const Padding(
            padding: EdgeInsets.only(top: 12),
            child: LinearProgressIndicator(),
          ),
        if (_scanError != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(_scanError!, style: TextStyle(color: scheme.error)),
          ),
        if (bytes != null && p != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.memory(
                      bytes,
                      width: 56,
                      height: 56,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _scanSummary(p),
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Lepas foto struk',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close, size: 18),
                    onPressed: () => setState(() {
                      _receiptBytes = null;
                      _scanned = null;
                    }),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 16),
      ],
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      // Jam dan menit yang sudah ada dipertahankan.
      setState(
        () => _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedDate.hour,
          _selectedDate.minute,
        ),
      );
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDate),
    );
    if (picked != null) {
      setState(
        () => _selectedDate = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
          picked.hour,
          picked.minute,
        ),
      );
    }
  }

  TransactionDetailInput _buildDetail() {
    String? text(String key) {
      final v = _dc[key]!.text.trim();
      return v.isEmpty ? null : v;
    }

    return TransactionDetailInput(
      title: text('title'),
      subtitle: text('subtitle'),
      externalId: text('externalId'),
      fromName: text('fromName'),
      fundSource: text('fundSource'),
      acquirer: text('acquirer'),
      fee: double.tryParse(_dc['fee']!.text.replaceAll(',', '.')),
      merchant: text('merchant'),
      merchantPan: text('merchantPan'),
      customerPan: text('customerPan'),
      terminalId: text('terminalId'),
      referenceNumber: text('referenceNumber'),
      extra: [
        for (final pair in _extra)
          if (pair[0].text.trim().isNotEmpty && pair[1].text.trim().isNotEmpty)
            MapEntry(pair[0].text.trim(), pair[1].text.trim()),
      ],
    );
  }

  Widget _detailSection() {
    return ExpansionTile(
      controller: _detailCtl,
      tilePadding: EdgeInsets.zero,
      initiallyExpanded: _hasDetail,
      maintainState: true,
      shape: const Border(),
      collapsedShape: const Border(),
      title: const Text('Detail tambahan (opsional)'),
      subtitle: const Text(
        'Judul, merchant, ID transaksi, nomor referensi, dll.',
      ),
      childrenPadding: const EdgeInsets.only(top: 8, bottom: 8),
      children: [
        for (final e in _detailLabels.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              controller: _dc[e.key],
              keyboardType: e.key == 'fee'
                  ? const TextInputType.numberWithOptions(decimal: true)
                  : TextInputType.text,
              decoration: InputDecoration(
                labelText: e.value,
                prefixText: e.key == 'fee' ? 'Rp ' : null,
                border: const OutlineInputBorder(),
              ),
              validator: e.key == 'fee'
                  ? (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      return double.tryParse(v.replaceAll(',', '.')) == null
                          ? 'Angka tidak valid'
                          : null;
                    }
                  : null,
            ),
          ),
        for (var i = 0; i < _extra.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _extra[i][0],
                    decoration: const InputDecoration(
                      labelText: 'Nama field',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextFormField(
                    controller: _extra[i][1],
                    decoration: const InputDecoration(
                      labelText: 'Isi',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() {
                    final pair = _extra.removeAt(i);
                    pair[0].dispose();
                    pair[1].dispose();
                  }),
                ),
              ],
            ),
          ),
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            onPressed: () => setState(
              () => _extra.add([
                TextEditingController(),
                TextEditingController(),
              ]),
            ),
            icon: const Icon(Icons.add),
            label: const Text('Tambah field lain'),
          ),
        ),
      ],
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih akun terlebih dahulu')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final amount =
        double.tryParse(_amountController.text.replaceAll(',', '.')) ?? 0;

    final detailRepo = ref.read(transactionDetailRepositoryProvider);
    final existing = widget.existing;
    if (existing != null) {
      final isTransfer = _type == 'transfer';
      await ref
          .read(transactionRepositoryProvider)
          .updateTransaction(
            existing.copyWith(
              type: _type,
              amount: amount,
              accountId: _selectedAccountId!,
              categoryId: Value(isTransfer ? null : _selectedCategoryId),
              note: _noteController.text.trim(),
              date: _selectedDate,
            ),
          );
      await detailRepo.save(existing.id, _buildDetail());
      if (mounted) Navigator.of(context).pop();
      return;
    }

    // Anggaran bersifat opsional; dicek sebelum simpan, dinotifikasi sesudahnya.
    final budgetCheck = _type == 'expense'
        ? captureBudgetCheck(
            ref,
            categoryId: _selectedCategoryId,
            accountId: _selectedAccountId!,
            amount: amount,
            date: _selectedDate,
          )
        : null;
    final newId = const Uuid().v4();
    await ref
        .read(transactionRepositoryProvider)
        .addTransaction(
          id: newId,
          type: _type,
          amount: amount,
          accountId: _selectedAccountId!,
          categoryId: _selectedCategoryId,
          note: _noteController.text.trim(),
          date: _selectedDate,
        );
    await detailRepo.save(newId, _buildDetail());
    final receipt = _receiptBytes;
    if (receipt != null) {
      // Foto struk dari scan disimpan sebagai foto struk transaksi ini.
      try {
        await (await ReceiptStore.file(newId)).writeAsBytes(receipt);
      } catch (_) {}
    }
    if (budgetCheck != null) await notifyBudgetAlert(ref, budgetCheck);

    if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Hanya akun yang BOLEH dipakai transaksi langsung: dompet biasa dan
    // Kantong, TAPI BUKAN dompet yang memakai sistem Kantong (saldonya
    // selalu nol, tidak pernah jadi sumber/tujuan transaksi langsung --
    // lihat dokumentasi di tabel Accounts).
    final transactableAccounts = ref.watch(transactableAccountsProvider);
    final allAccounts = ref.watch(accountsStreamProvider).value ?? [];
    final categoriesAsync = ref.watch(
      _type == 'expense' ? expenseCategoriesProvider : incomeCategoriesProvider,
    );

    if (transactableAccounts.isNotEmpty) {
      _selectedAccountId ??= transactableAccounts.first.id;
    }

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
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

                // Pilihan tipe: pengeluaran / pemasukan
                if (_type == 'transfer')
                  Text(
                    'Edit transfer',
                    style: Theme.of(context).textTheme.titleMedium,
                  )
                else
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(
                        value: 'expense',
                        label: Text('Pengeluaran'),
                        icon: Icon(Icons.arrow_upward_rounded),
                      ),
                      ButtonSegment(
                        value: 'income',
                        label: Text('Pemasukan'),
                        icon: Icon(Icons.arrow_downward_rounded),
                      ),
                    ],
                    selected: {_type},
                    onSelectionChanged: (selection) {
                      setState(() {
                        _type = selection.first;
                        _selectedCategoryId = null;
                      });
                    },
                  ),
                const SizedBox(height: 20),

                if (widget.existing == null && ReceiptScanner.isSupported)
                  _scanSection(context),

                TextFormField(
                  controller: _amountController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  style: Theme.of(context).textTheme.headlineSmall,
                  decoration: InputDecoration(
                    labelText: 'Jumlah',
                    prefixText:
                        allAccounts.any(
                          (a) =>
                              a.id == _selectedAccountId && a.currency == 'USD',
                        )
                        ? 'US\$ '
                        : 'Rp ',
                    border: const OutlineInputBorder(),
                  ),
                  validator: (value) {
                    final parsed = double.tryParse(
                      (value ?? '').replaceAll(',', '.'),
                    );
                    if (parsed == null || parsed <= 0) {
                      return 'Masukkan jumlah yang valid';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 16),

                if (_type != 'transfer') ...[
                  Text('Akun', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 8),
                  if (transactableAccounts.isEmpty)
                    Text(
                      'Belum ada akun. Tambahkan akun terlebih dahulu di tab Dompet.',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: transactableAccounts.map((account) {
                        final isSelected = _selectedAccountId == account.id;
                        // Kantong ditampilkan dengan nama dompet induknya
                        // supaya tidak membingungkan kalau ada beberapa
                        // Kantong bernama mirip di dompet berbeda (mis. dua
                        // "Kantong Utama" di dua dompet yang berbeda).
                        final parentId = account.parentAccountId;
                        final label = parentId != null
                            ? '${account.name} • ${allAccounts.firstWhere((a) => a.id == parentId, orElse: () => account).name}'
                            : account.name;
                        return ChoiceChip(
                          avatar: parentId != null
                              ? const Icon(Icons.savings_outlined, size: 16)
                              : null,
                          label: Text(label),
                          selected: isSelected,
                          onSelected: (_) {
                            setState(() => _selectedAccountId = account.id);
                          },
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 16),

                  Text(
                    'Kategori',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                  const SizedBox(height: 8),
                  categoriesAsync.when(
                    data: (categories) {
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: categories.map((cat) {
                          final isSelected = _selectedCategoryId == cat.id;
                          return ChoiceChip(
                            avatar: LedgaIcon(
                              IconMapper.markup(cat.iconName),
                              size: 18,
                              color:
                                  Theme.of(context).colorScheme.onSurfaceVariant,
                            ),
                            label: Text(cat.name),
                            selected: isSelected,
                            onSelected: (_) {
                              setState(() => _selectedCategoryId = cat.id);
                            },
                          );
                        }).toList(),
                      );
                    },
                    loading: () => const LinearProgressIndicator(),
                    error: (e, st) => Text('Gagal memuat kategori: $e'),
                  ),
                  const SizedBox(height: 16),
                ],

                ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(
                    DateFormat('d MMMM yyyy', 'id_ID').format(_selectedDate),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickDate,
                ),
                ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                  leading: const Icon(Icons.access_time),
                  title: Text(
                    DateFormat('HH:mm', 'id_ID').format(_selectedDate),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _pickTime,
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
                const SizedBox(height: 8),
                _detailSection(),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: _type == 'expense'
                          ? context.ledga.expense
                          : _type == 'income'
                          ? context.ledga.income
                          : null,
                      // Warna koral/teal versi gelap lebih terang, jadi teks
                      // tombolnya memakai tinta supaya tetap terbaca.
                      foregroundColor: _type == 'transfer'
                          ? null
                          : (Theme.of(context).brightness == Brightness.dark
                              ? AppColors.ink
                              : Colors.white),
                    ),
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
