import 'package:flutter/material.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/finance_providers.dart';
import '../budgets/budgets_screen.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../providers/data_providers.dart';
import '../../providers/hide_balance_provider.dart';
import '../../widgets/balance_summary_card.dart';
import '../../widgets/ledga_tile.dart';
import '../../widgets/quick_templates.dart';
import '../../widgets/transaction_list_item.dart';
import '../cashflow/cash_flow_screen.dart';
import '../exchange_rate/exchange_rate_screen.dart';
import '../net_worth/net_worth_screen.dart';
import '../reports/reports_screen.dart';
import '../transactions/add_transaction_sheet.dart';
import '../transactions/transaction_detail_screen.dart';
import '../../../core/l10n/l10n.dart';

/// Layar beranda: menampilkan ringkasan saldo dan transaksi terbaru.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  /// Sapaan menurut jam (Indonesia, Inggris).
  (String, String) _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return ('Pagi', 'Morning');
    if (h < 15) return ('Siang', 'Afternoon');
    if (h < 18) return ('Sore', 'Evening');
    return ('Malam', 'Night');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final totalBalance = ref.watch(totalBalanceProvider);
    final monthlyIncome = ref.watch(monthlyIncomeProvider);
    final monthlyExpense = ref.watch(monthlyExpenseProvider);
    final weekExpense = ref.watch(weeklyExpenseProvider);
    final needsExchangeRate = ref.watch(totalBalanceNeedsExchangeRateProvider);
    final budget = ref.watch(budgetOverviewProvider);
    final transactionsAsync = ref.watch(transactionsStreamProvider);
    final details = ref.watch(transactionDetailsMapProvider);
    final accountsAsync = ref.watch(accountsStreamProvider);
    final categoriesExpense = ref.watch(expenseCategoriesProvider);
    final categoriesIncome = ref.watch(incomeCategoriesProvider);
    final hidden = ref.watch(hideBalanceProvider);
    final scheme = Theme.of(context).colorScheme;
    final l = context.ledga;
    final greet = _greeting();
    final wide = MediaQuery.sizeOf(context).width >= 800;

    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    return Scaffold(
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
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('${greet.$1}, ini ringkasan uangmu',
                                '${greet.$2}, here is your summary'),
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                          Text(
                            'Ledga',
                            style: Theme.of(context)
                                .textTheme
                                .headlineMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                    Material(
                      color: scheme.surfaceContainer,
                      borderRadius: BorderRadius.circular(16),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () =>
                            ref.read(hideBalanceProvider.notifier).toggle(),
                        child: Tooltip(
                          message: tr('Sembunyikan saldo', 'Hide balance'),
                          child: SizedBox(
                            width: 44,
                            height: 44,
                            child: Center(
                              child: LedgaIcon(
                                hidden ? LedgaIcons.eyeOff : LedgaIcons.eye,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              BalanceSummaryCard(
                totalBalance: totalBalance,
                totalIncome: monthlyIncome,
                totalExpense: monthlyExpense,
                weekExpense: weekExpense,
              ),
              if (needsExchangeRate) ...[
                const SizedBox(height: 12),
                Card(
                  color: l.expenseSoft,
                  child: ListTile(
                    leading: LedgaTile(
                      markup: LedgaIcons.bell,
                      colors: TileColors(l.expense, l.expenseSoft),
                      size: 40,
                    ),
                    title: Text(tr('Kurs USD belum diatur', 'USD rate not set')),
                    subtitle: Text(
                      tr('Saldo akun USD belum ikut terhitung di total saldo. Atur kursnya.', 'USD balances are not included in the total yet. Set the rate.'),
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => open(const ExchangeRateScreen()),
                  ),
                ),
              ],
              const SizedBox(height: 18),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _ShortcutChip(
                      markup: LedgaIcons.card,
                      label: tr('Tagihan & arus kas', 'Bills & cash flow'),
                      onTap: () => open(const CashFlowScreen()),
                    ),
                    const SizedBox(width: 8),
                    _ShortcutChip(
                      markup: LedgaIcons.wallet,
                      label: tr('Kekayaan bersih', 'Net worth'),
                      onTap: () => open(const NetWorthScreen()),
                    ),
                    const SizedBox(width: 8),
                    _ShortcutChip(
                      markup: LedgaIcons.pie,
                      label: tr('Laporan', 'Reports'),
                      onTap: () => open(const ReportsScreen()),
                    ),
                  ],
                ),
              ),
              if (budget.hasBudget) ...[
                const SizedBox(height: 16),
                _BudgetCard(
                  overview: budget,
                  onTap: () => open(const BudgetsScreen()),
                ),
              ],
              const SizedBox(height: 16),
              const QuickTemplates(),
              const SizedBox(height: 24),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: Text(
                  tr('Transaksi terbaru', 'Recent transactions'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: 8),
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

                  return Column(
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
                        onTap: () => open(
                            TransactionDetailScreen(transactionId: tx.id)),
                      );
                    }).toList(),
                  );
                },
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (e, st) => Text(tr('Gagal memuat transaksi: $e', 'Failed to load transactions: $e')),
              ),
            ],
          ),
        ),
      ),
      // Di desktop tombol Catat sudah ada di sidebar.
      floatingActionButton: wide
          ? null
          : FloatingActionButton.extended(
              onPressed: () => showAddTransactionSheet(context),
              icon: const LedgaIcon(LedgaIcons.plus, color: AppColors.ink),
              label: Text(
                tr('Catat', 'Add'),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
    );
  }
}

extension _FirstOrNullExtension<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

class _ShortcutChip extends StatelessWidget {
  final String markup;
  final String label;
  final VoidCallback onTap;

  const _ShortcutChip({
    required this.markup,
    required this.label,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return HoverSurface(
      radius: 20,
      color: s.surfaceContainer,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 16, 8),
        child: Row(
          children: [
            LedgaTile(
              markup: markup,
              colors: TileColors.primary(context),
              size: 32,
              radius: 12,
            ),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ringkasan anggaran bulan ini di beranda; hanya muncul bila sudah ada
/// anggaran. Warna bergeser dari teal ke jeruk lalu koral saat mendekati batas.
class _BudgetCard extends StatelessWidget {
  final BudgetOverview overview;
  final VoidCallback onTap;

  const _BudgetCard({required this.overview, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final l = context.ledga;
    final ratio = overview.ratio;
    final color = ratio >= 1
        ? l.expense
        : ratio >= 0.8
            ? l.tangerine
            : s.primary;
    return HoverSurface(
      color: s.surfaceContainer,
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(28),
        topRight: Radius.circular(28),
        bottomRight: Radius.circular(28),
        bottomLeft: Radius.circular(12),
      ),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            LedgaTile(
              markup: LedgaIcons.coins,
              colors: TileColors(color, color.withOpacity(0.15)),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Anggaran bulan ini', 'This month’s budget'),
                    style: const TextStyle(
                        fontWeight: FontWeight.w700, fontSize: 15),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${CurrencyFormatter.format(overview.spent)} / ${CurrencyFormatter.format(overview.limit)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: ratio.clamp(0.0, 1.0),
                      minHeight: 8,
                      color: color,
                      backgroundColor: s.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Text(
              '${(ratio * 100).round()}%',
              style: TextStyle(
                fontFamily: 'BricolageGrotesque',
                fontWeight: FontWeight.w800,
                fontSize: 20,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _EmptyTransactionsPlaceholder extends StatelessWidget {
  const _EmptyTransactionsPlaceholder();

  @override
  Widget build(BuildContext context) {
    return LedgaEmptyState(
      markup: LedgaIcons.receipt,
      message: tr(
          'Belum ada transaksi.\nTekan tombol Catat untuk mulai mencatat.',
          'No transactions yet.\nTap Add to start recording.'),
    );
  }
}
