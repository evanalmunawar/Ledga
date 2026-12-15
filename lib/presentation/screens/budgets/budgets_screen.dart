import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../providers/data_providers.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';
import '../../widgets/budget_progress_tile.dart';

/// Anggaran bulanan per kategori pengeluaran. Sepenuhnya opsional:
/// kategori yang tidak diisi tidak dibatasi.
class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  Future<void> _edit(BuildContext context, WidgetRef ref, Category category,
      double? current) async {
    final controller = TextEditingController(
        text: current == null ? '' : current.toStringAsFixed(0));
    final action = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Anggaran ${category.name}'),
        content: TextField(
          controller: controller,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            labelText: 'Batas per bulan',
            prefixText: 'Rp ',
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(), child: const Text('Batal')),
          if (current != null)
            TextButton(
                onPressed: () => Navigator.of(ctx).pop('clear'),
                child: const Text('Hapus')),
          FilledButton(
              onPressed: () => Navigator.of(ctx).pop('save'),
              child: const Text('Simpan')),
        ],
      ),
    );
    final repo = ref.read(budgetRepositoryProvider);
    if (action == 'clear') {
      await repo.clearBudget(category.id);
    } else if (action == 'save') {
      final value = double.tryParse(controller.text.replaceAll(',', '.'));
      if (value != null && value > 0) await repo.setBudget(category.id, value);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(expenseCategoriesProvider).value ?? [];
    final limits = {
      for (final b in ref.watch(budgetsStreamProvider).value ?? [])
        b.categoryId: b.amount,
    };
    final now = DateTime.now();
    final spent = ref.watch(expenseByCategoryProvider(DateTime(now.year, now.month)));

    return Scaffold(
      appBar: AppBar(title: const Text('Anggaran')),
      body: ListView(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              'Opsional. Ketuk kategori untuk memasang batas per bulan; '
              'kategori tanpa anggaran tidak dibatasi.',
            ),
          ),
          for (final c in categories)
            BudgetProgressTile(
              name: c.name,
              spent: spent[c.id] ?? 0,
              limit: limits[c.id],
              onTap: () => _edit(context, ref, c, limits[c.id]),
            ),
        ],
      ),
    );
  }
}
