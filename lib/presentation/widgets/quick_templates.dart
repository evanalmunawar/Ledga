import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/ledga_icons.dart';
import '../../data/backup/quick_template_store.dart';
import '../providers/data_providers.dart';
import '../providers/repository_providers.dart';
import 'ledga_tile.dart';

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
            const SizedBox(height: 12),
            TextField(
              decoration: const InputDecoration(labelText: 'Nominal'),
              keyboardType: TextInputType.number,
              onChanged: (v) => amount = v.replaceAll(RegExp(r'[^0-9]'), ''),
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 12),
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
    final s = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final t in _items)
          GestureDetector(
            onLongPress: () {
              _items.remove(t);
              _save();
              _snack('Template ${t['name']} dihapus');
            },
            child: Material(
              color: s.surfaceContainer,
              borderRadius: BorderRadius.circular(20),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => _use(t),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 14, 8),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      LedgaTile(
                        markup: LedgaIcons.receipt,
                        colors: TileColors.sun(context),
                        size: 32,
                        radius: 12,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${t['name']} · ${(t['amount'] as num).round()}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        Material(
          color: Colors.transparent,
          shape: StadiumBorder(
            side: BorderSide(color: s.outlineVariant, width: 1.5),
          ),
          child: InkWell(
            customBorder: const StadiumBorder(),
            onTap: _add,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 16, 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LedgaIcon(LedgaIcons.plus, size: 18, color: s.onSurface),
                  const SizedBox(width: 6),
                  const Text('Template',
                      style: TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 13)),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
