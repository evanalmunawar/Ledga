import 'package:flutter/material.dart';
import 'ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/data_providers.dart';
import '../providers/transaction_filter_provider.dart';

/// Kolom pencarian + tombol filter (tipe, akun, kategori) untuk layar Transaksi.
class TransactionFilterBar extends ConsumerStatefulWidget {
  const TransactionFilterBar({super.key});

  @override
  ConsumerState<TransactionFilterBar> createState() =>
      _TransactionFilterBarState();
}

class _TransactionFilterBarState extends ConsumerState<TransactionFilterBar> {
  late final TextEditingController _controller =
      TextEditingController(text: ref.read(txSearchQueryProvider));

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _openFilters() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _FilterSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeCount = [
      ref.watch(txTypeFilterProvider),
      ref.watch(txAccountFilterProvider),
      ref.watch(txCategoryFilterProvider),
    ].where((v) => v != null).length;
    final query = ref.watch(txSearchQueryProvider);

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _controller,
            // Ketuk di luar kolom: lepas fokus dan tutup keyboard.
            onTapOutside: (_) => FocusManager.instance.primaryFocus?.unfocus(),
            onChanged: (v) => ref.read(txSearchQueryProvider.notifier).state = v,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Cari catatan, kategori, akun, jumlah',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: query.isEmpty
                  ? null
                  : IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () {
                        _controller.clear();
                        ref.read(txSearchQueryProvider.notifier).state = '';
                      },
                    ),
              isDense: true,
              border: const OutlineInputBorder(),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.filledTonal(
          tooltip: 'Filter',
          onPressed: _openFilters,
          icon: Badge(
            isLabelVisible: activeCount > 0,
            label: Text('$activeCount'),
            child: const Icon(Icons.filter_list),
          ),
        ),
      ],
    );
  }
}

class _FilterSheet extends ConsumerWidget {
  const _FilterSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final type = ref.watch(txTypeFilterProvider);
    final accountId = ref.watch(txAccountFilterProvider);
    final categoryId = ref.watch(txCategoryFilterProvider);
    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    final categories = [
      ...ref.watch(expenseCategoriesProvider).value ?? [],
      ...ref.watch(incomeCategoriesProvider).value ?? [],
    ];

    const types = {
      null: 'Semua',
      'income': 'Pemasukan',
      'expense': 'Pengeluaran',
      'transfer': 'Transfer',
    };

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Filter transaksi',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  for (final e in types.entries)
                    ChoiceChip(
                      label: Text(e.value),
                      selected: type == e.key,
                      onSelected: (_) =>
                          ref.read(txTypeFilterProvider.notifier).state = e.key,
                    ),
                ],
              ),
              const SizedBox(height: 16),
              LedgaSelect<String?>(
                value: accounts.any((a) => a.id == accountId) ? accountId : null,
                decoration: const InputDecoration(
                    labelText: 'Akun', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('Semua akun')),
                  for (final a in accounts)
                    DropdownMenuItem<String?>(value: a.id, child: Text(a.name)),
                ],
                onChanged: (v) =>
                    ref.read(txAccountFilterProvider.notifier).state = v,
              ),
              const SizedBox(height: 12),
              LedgaSelect<String?>(
                value: categories.any((c) => c.id == categoryId) ? categoryId : null,
                decoration: const InputDecoration(
                    labelText: 'Kategori', border: OutlineInputBorder()),
                items: [
                  const DropdownMenuItem<String?>(
                      value: null, child: Text('Semua kategori')),
                  for (final c in categories)
                    DropdownMenuItem<String?>(value: c.id, child: Text(c.name)),
                ],
                onChanged: (v) =>
                    ref.read(txCategoryFilterProvider.notifier).state = v,
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton(
                    onPressed: () {
                      ref.read(txTypeFilterProvider.notifier).state = null;
                      ref.read(txAccountFilterProvider.notifier).state = null;
                      ref.read(txCategoryFilterProvider.notifier).state = null;
                    },
                    child: const Text('Reset'),
                  ),
                  const Spacer(),
                  FilledButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Selesai'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
