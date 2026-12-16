import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../providers/data_providers.dart';
import '../../providers/hide_balance_provider.dart';
import '../../widgets/balance_summary_card.dart';
import '../../widgets/quick_templates.dart';
import '../../widgets/transaction_list_item.dart';
import '../cashflow/cash_flow_screen.dart';
import '../exchange_rate/exchange_rate_screen.dart';
import '../net_worth/net_worth_screen.dart';
import '../reports/reports_screen.dart';
import '../transactions/add_transaction_sheet.dart';
import '../transactions/transaction_detail_screen.dart';

/// Layar beranda: menampilkan ringkasan saldo dan transaksi terbaru.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalBalance = ref.watch(totalBalanceProvider);
    final monthlyIncome = ref.watch(monthlyIncomeProvider);
    final monthlyExpense = ref.watch(monthlyExpenseProvider);
    final needsExchangeRate = ref.watch(totalBalanceNeedsExchangeRateProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final details = ref.watch(transactionDetailsMapProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesExpense = ref.watch(expenseCategoriesProvider);
    final categoriesIncome = ref.watch(incomeCategoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text(AppConstants.appName),
        actions: [
          IconButton(
            icon: Icon(ref.watch(hideBalanceProvider)
                ? Icons.visibility_off_outlined
                : Icons.visibility_outlined),
            tooltip: 'Sembunyikan saldo',
            onPressed: () => ref.read(hideBalanceProvider.notifier).toggle(),
          ),
          IconButton(
            icon: const Icon(Icons.credit_card),
            tooltip: 'Tagihan & arus kas',
            onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CashFlowScreen())),
          ),
          IconButton(
            icon: const Icon(Icons.account_balance_wallet_outlined),
            tooltip: 'Kekayaan bersih',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const NetWorthScreen()),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.pie_chart_outline),
            tooltip: 'Laporan',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ReportsScreen()),
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            // Provider sudah reaktif otomatis terhadap perubahan data,
            // jadi pull-to-refresh di sini hanya memastikan stream
            // database di-refresh ulang (berguna jika ada error sebelumnya).
            ref.invalidate(accountsStreamProvider);
            ref.invalidate(transactionsStreamProvider);
          },
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              BalanceSummaryCard(
                totalBalance: totalBalance,
                totalIncome: monthlyIncome,
                totalExpense: monthlyExpense,
              ),
              if (needsExchangeRate) ...[
                const SizedBox(height: 12),
                Card(
                  color: AppColors.expense.withOpacity(0.1),
                  child: ListTile(
                    leading: const Icon(Icons.warning_amber_rounded, color: AppColors.expense),
                    title: const Text('Kurs USD belum diatur'),
                    subtitle: const Text(
                      'Saldo akun USD belum ikut terhitung di total saldo. Atur kursnya.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ExchangeRateScreen(),
                        ),
                      );
                    },
                  ),
                ),
              ],
              const SizedBox(height: 16),
              const QuickTemplates(),
              const SizedBox(height: 24),
              Text(
                'Transaksi terbaru',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 12),
              transactionsAsync.when(
                data: (transactions) {
                  if (transactions.isEmpty) {
                    return const _EmptyTransactionsPlaceholder();
                  }

                  final accounts = accountsAsync.value ?? [];
                  final expenseCats = categoriesExpense.value ?? [];
                  final incomeCats = categoriesIncome.value ?? [];
                  final allCategories = [...expenseCats, ...incomeCats];

                  final recent = transactions.take(10).toList();

                  return Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: recent.map((tx) {
                        final account = accounts
                            .where((a) => a.id == tx.accountId)
                            .firstOrNull;
                        final category = allCategories
                            .where((c) => c.id == tx.categoryId)
                            .firstOrNull;
                        return TransactionListItem(
                          transaction: tx,
                          account: account,
                          category: category,
                          titleOverride: details[tx.id]?.title,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  TransactionDetailScreen(transactionId: tx.id),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, st) => Text('Gagal memuat transaksi: $e'),
              ),
            ],
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => showAddTransactionSheet(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}

extension _FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

class _EmptyTransactionsPlaceholder extends StatelessWidget {
  const _EmptyTransactionsPlaceholder();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          children: [
            Icon(
              Icons.receipt_long_outlined,
              size: 40,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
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
}
