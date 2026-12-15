import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/data_providers.dart';
import '../../providers/repository_providers.dart';
import '../../widgets/period_filter_bar.dart';
import '../../widgets/transaction_filter_bar.dart';
import '../../widgets/transaction_list_item.dart';
import 'add_transaction_sheet.dart';
import 'transfer_sheet.dart';

/// Layar daftar seluruh transaksi (pemasukan, pengeluaran, transfer),
/// dengan filter periode (hari/minggu/bulan/tahun/semua).
class TransactionsScreen extends ConsumerWidget {
  const TransactionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final transactions = ref.watch(filteredTransactionsProvider);
    final totalIncome = ref.watch(filteredIncomeProvider);
    final totalExpense = ref.watch(filteredExpenseProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final expenseCats = ref.watch(expenseCategoriesProvider);
    final incomeCats = ref.watch(incomeCategoriesProvider);

    final accounts = accountsAsync.value ?? [];
    final allCategories = [
      ...expenseCats.value ?? [],
      ...incomeCats.value ?? [],
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: PeriodFilterBar(),
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TransactionFilterBar(),
            ),
            if (transactions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: _MiniSummary(
                        label: 'Pemasukan',
                        amount: totalIncome,
                        color: AppColors.income,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _MiniSummary(
                        label: 'Pengeluaran',
                        amount: totalExpense,
                        color: AppColors.expense,
                      ),
                    ),
                  ],
                ),
              ),
            const Divider(height: 24),
            Expanded(
              child: transactions.isEmpty
                  ? Center(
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
                              'Tidak ada transaksi yang cocok di periode ini.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    color: Theme.of(context).colorScheme.outline,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    )
                  : ListView.separated(
                      itemCount: transactions.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final tx = transactions[index];
                        final account =
                            accounts.where((a) => a.id == tx.accountId);
                        final category =
                            allCategories.where((c) => c.id == tx.categoryId);

                        return Dismissible(
                          key: ValueKey(tx.id),
                          direction: DismissDirection.endToStart,
                          background: Container(
                            color: AppColors.expense,
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.symmetric(horizontal: 20),
                            child: const Icon(Icons.delete_outline, color: Colors.white),
                          ),
                          confirmDismiss: (_) => _confirmDelete(context),
                          onDismissed: (_) {
                            ref
                                .read(transactionRepositoryProvider)
                                .deleteTransaction(tx.id);
                          },
                          child: TransactionListItem(
                            transaction: tx,
                            onTap: () async {
                              final linked = await ref
                                  .read(transactionRepositoryProvider)
                                  .isInvestmentTransfer(tx);
                              if (!context.mounted) return;
                              if (linked) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Transfer akun investasi belum bisa diedit.'),
                                  ),
                                );
                                return;
                              }
                              showAddTransactionSheet(context, existing: tx);
                            },
                            account: account.isEmpty ? null : account.first,
                            category: category.isEmpty ? null : category.first,
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showQuickAddMenu(context),
        child: const Icon(Icons.add),
      ),
    );
  }

  void _showQuickAddMenu(BuildContext context) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        margin: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(16),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.swap_horiz),
                title: const Text('Tambah Transaksi'),
                subtitle: const Text('Pengeluaran atau pemasukan'),
                onTap: () {
                  Navigator.of(context).pop();
                  showAddTransactionSheet(context);
                },
              ),
              ListTile(
                leading: const Icon(Icons.sync_alt),
                title: const Text('Transfer'),
                subtitle: const Text('Antar dompet, Kantong, atau akun investasi'),
                onTap: () {
                  Navigator.of(context).pop();
                  showTransferSheet(context);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus transaksi?'),
        content: const Text('Transaksi ini akan dihapus permanen dan tidak bisa dikembalikan.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    return result ?? false;
  }
}

class _MiniSummary extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;

  const _MiniSummary({
    required this.label,
    required this.amount,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: color, fontSize: 12),
          ),
          Text(
            CurrencyFormatter.format(amount),
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
              fontSize: 14,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
