import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/backup/quick_template_store.dart';
import '../providers/data_providers.dart';
import '../providers/repository_providers.dart';

/// Template pengeluaran sekali ketuk. Ikut tersimpan di backup.
class QuickTemplates extends ConsumerStatefulWidget {
  const QuickTemplates({super.key});

  @override
  ConsumerState<QuickTemplates> createState() => _QuickTemplatesState();
}

class _QuickTemplatesState extends ConsumerState<QuickTemplates> {
  List<Map<String, dynamic>> _items = [];

  @override
  void initState() {
    super.initState();
    QuickTemplateStore.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    QuickTemplateStore.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final items = await QuickTemplateStore.load();
    if (mounted) setState(() => _items = items);
  }

  Future<void> _save() => QuickTemplateStore.save(_items);

  void _snack(String text, [SnackBarAction? action]) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text), action: action));
  }

  Future<void> _use(Map<String, dynamic> t) async {
    final accounts = ref.read(accountsStreamProvider).value ?? [];
    if (!accounts.any((a) => a.id == t['accountId'])) {
      _snack('Dompet template ini sudah dihapus. Tekan lama untuk menghapus.');
      return;
    }
    final repo = ref.read(transactionRepositoryProvider);
    final id = 'tpl-${DateTime.now().microsecondsSinceEpoch}';
    await repo.addTransaction(
      id: id,
      type: 'expense',
      amount: (t['amount'] as num).toDouble(),
      accountId: t['accountId'] as String,
      // Kategori yang sudah dihapus diabaikan.
      categoryId: (ref.read(expenseCategoriesProvider).value ?? [])
              .any((c) => c.id == t['categoryId'])
          ? t['categoryId'] as String
          : null,
      note: t['name'] as String,
      date: DateTime.now(),
    );
    if (!mounted) return;
    _snack(
      '${t['name']} tercatat',
      SnackBarAction(
          label: 'Batalkan', onPressed: () => repo.deleteTransaction(id)),
    );
  }

  Future<void> _add() async {
    final accounts = (ref.read(accountsStreamProvider).value ?? [])
        .where((a) => !a.usesPockets)
        .toList();
    if (accounts.isEmpty) return _snack('Buat dompet dulu.');
    final categories = ref.read(expenseCategoriesProvider).value ?? [];
    String? categoryId;
    var name = '';
    var amount = '';
    var accountId = accounts.first.id;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Template baru'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              decoration: const InputDecoration(labelText: 'Nama'),
              onChanged: (v) => name = v.trim(),
            ),
            TextField(
              decoration: const InputDecoration(labelText: 'Nominal'),
              keyboardType: TextInputType.number,
              onChanged: (v) => amount = v.replaceAll(RegExp(r'[^0-9]'), ''),
            ),
            DropdownButtonFormField<String>(
              value: accountId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Dari dompet'),
              items: [
                for (final a in accounts)
                  DropdownMenuItem(value: a.id, child: Text(a.name)),
              ],
              onChanged: (v) => accountId = v ?? accountId,
            ),
            DropdownButtonFormField<String>(
              isExpanded: true,
              decoration:
                  const InputDecoration(labelText: 'Kategori (opsional)'),
              items: [
                for (final c in categories)
                  DropdownMenuItem(value: c.id, child: Text(c.name)),
              ],
              onChanged: (v) => categoryId = v,
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Simpan')),
        ],
      ),
    );
    final value = double.tryParse(amount) ?? 0;
    if (ok != true || name.isEmpty || value <= 0 || !mounted) return;
    _items.add({
      'name': name,
      'amount': value,
      'accountId': accountId,
      'categoryId': categoryId,
    });
    await _save();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(accountsStreamProvider);
    ref.watch(expenseCategoriesProvider);
    return Wrap(
      spacing: 8,
      children: [
        for (final t in _items)
          GestureDetector(
            onLongPress: () {
              _items.remove(t);
              _save();
              _snack('Template ${t['name']} dihapus');
            },
            child: ActionChip(
              label: Text('${t['name']} · ${(t['amount'] as num).round()}'),
              onPressed: () => _use(t),
            ),
          ),
        ActionChip(
          avatar: const Icon(Icons.add, size: 18),
          label: const Text('Template'),
          onPressed: _add,
        ),
      ],
    );
  }
}
