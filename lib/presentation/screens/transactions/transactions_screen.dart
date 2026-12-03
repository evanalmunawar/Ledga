import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/data_providers.dart';
import '../../widgets/transaction_list_item.dart';
import 'add_transaction_sheet.dart';

/// Layar daftar seluruh transaksi (pemasukan, pengeluaran, transfer).
class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final expenseCats = ref.watch(expenseCategoriesProvider);
    final incomeCats = ref.watch(incomeCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi'),
      ),
      body: SafeArea(
        child: transactionsAsync.when(
          data: (transactions) {
            if (transactions.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(32),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.swap_horiz_outlined,
                        size: 48,
                        color: Theme.of(context).colorScheme.outline,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Belum ada transaksi.\nTekan tombol + untuk mulai mencatat.',
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: Theme.of(context).colorScheme.outline,
                            ),
                      ),
                    ],
                  ),
                ),
              );
            }

            final accounts = accountsAsync.value ?? [];
            final allCategories = [
              ...expenseCats.value ?? [],
              ...incomeCats.value ?? [],
            ];

            return ListView.separated(
              itemCount: transactions.length,
              separatorBuilder: (_, __) => const Divider(height: 1),
              itemBuilder: (context, index) {
                final tx = transactions[index];
                final account = accounts.where((a) => a.id == tx.accountId);
                final category = allCategories.where((c) => c.id == tx.categoryId);
                return TransactionListItem(
                  transaction: tx,
                  account: account.isEmpty ? null : account.first,
                  category: category.isEmpty ? null : category.first,
                );
              },
            );
          },
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, st) => Center(child: Text('Gagal memuat transaksi: $e')),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddTransactionSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}
