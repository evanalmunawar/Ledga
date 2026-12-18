import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/currency_formatter.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';

/// Bagi rata tagihan yang kamu talangi: bagianmu jadi pengeluaran,
/// bagian teman jadi piutang.
class SplitBillScreen extends ConsumerStatefulWidget {
  const SplitBillScreen({super.key});

  @override
  ConsumerState<SplitBillScreen> createState() => _SplitBillScreenState();
}

class _SplitBillScreenState extends ConsumerState<SplitBillScreen> {
  final _title = TextEditingController();
  final _total = TextEditingController();
  final _friends = TextEditingController();
  String? _accountId;
  String? _categoryId;
  bool _saving = false;

  @override
  void dispose() {
    _title.dispose();
    _total.dispose();
    _friends.dispose();
    super.dispose();
  }

  int get _amount =>
      int.tryParse(_total.text.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  List<String> get _names => _friends.text
      .split(',')
      .map((e) => e.trim())
      .where((e) => e.isNotEmpty)
      .toList();

  Future<void> _save() async {
    final names = _names;
    final share = _amount ~/ (names.length + 1);
    final accountId = _accountId;
    if (share <= 0 || names.isEmpty || accountId == null) return;
    setState(() => _saving = true);
    final title = _title.text.trim().isEmpty ? 'Split bill' : _title.text.trim();
    final now = DateTime.now();
    // Sisa pembulatan jadi bagianmu.
    await ref.read(transactionRepositoryProvider).addTransaction(
          type: 'expense',
          amount: (_amount - share * names.length).toDouble(),
          accountId: accountId,
          categoryId: _categoryId,
          note: title,
          date: now,
        );
    for (final name in names) {
      await ref.read(debtRepositoryProvider).addDebt(
            direction: 'owed_to_me',
            kind: 'personal',
            name: name,
            note: title,
            principal: share.toDouble(),
            startDate: now,
            accountId: accountId,
          );
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    // Hanya akun rupiah, supaya nominal tidak tercampur mata uang.
    final accounts = (ref.watch(accountsStreamProvider).value ?? [])
        .where((a) => !a.usesPockets && a.currency == 'IDR');
    final categories = ref.watch(expenseCategoriesProvider).value ?? [];
    final share = _amount ~/ (_names.length + 1);
    return Scaffold(
      appBar: AppBar(title: const Text('Split bill')),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: 'Keterangan')),
        const SizedBox(height: 12),
        TextField(
            controller: _total,
            keyboardType: TextInputType.number,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(labelText: 'Total tagihan')),
        const SizedBox(height: 12),
        TextField(
            controller: _friends,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
                labelText: 'Nama teman (pisahkan dengan koma)')),
        const SizedBox(height: 12),
        LedgaSelect<String>(
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Dibayar dari'),
          items: [
            for (final a in accounts)
              DropdownMenuItem(value: a.id, child: Text(a.name)),
          ],
          onChanged: (v) => _accountId = v,
        ),
        const SizedBox(height: 12),
        LedgaSelect<String>(
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Kategori (opsional)'),
          items: [
            for (final c in categories)
              DropdownMenuItem(value: c.id, child: Text(c.name)),
          ],
          onChanged: (v) => _categoryId = v,
        ),
        const SizedBox(height: 16),
        Text(
            'Per teman: ${CurrencyFormatter.format(share.toDouble(), currencyCode: 'IDR')}'),
        const SizedBox(height: 16),
        FilledButton(
            onPressed: _saving ? null : _save, child: const Text('Simpan')),
      ]),
    );
  }
}
