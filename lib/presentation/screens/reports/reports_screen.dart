import 'package:fl_chart/fl_chart.dart';
import '../../widgets/ledga_tile.dart';
import '../../../core/theme/ledga_icons.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_converter.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/data_providers.dart';
import '../../providers/exchange_rate_provider.dart';
import '../../providers/finance_providers.dart';
import '../../widgets/budget_progress_tile.dart';
import '../export/export_report_screen.dart';

class ReportsScreen extends ConsumerStatefulWidget {
  const ReportsScreen({super.key});

  @override
  ConsumerState<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends ConsumerState<ReportsScreen> {
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  Widget build(BuildContext context) {
    final transactions = ref.watch(transactionsStreamProvider).value ?? [];
    final accounts = ref.watch(accountsStreamProvider).value ?? [];
    final categories = [
      ...ref.watch(expenseCategoriesProvider).value ?? [],
      ...ref.watch(incomeCategoriesProvider).value ?? [],
    ];
    final rate = ref.watch(exchangeRateProvider).rate;
    final currencies = {for (final a in accounts) a.id: a.currency};
    final debtTx = ref.watch(debtTransactionIdsProvider);
    final budgets = ref.watch(budgetsStreamProvider).value ?? [];
    final spentByCategory =
        ref.watch(expenseByCategoryProvider(DateTime(_month.year, _month.month)));

    final months = List.generate(
        6, (i) => DateTime(_month.year, _month.month - 5 + i));
    final income = List<double>.filled(6, 0);
    final expense = List<double>.filled(6, 0);
    final byCategory = <String?, double>{};

    for (final tx in transactions) {
      if (tx.type == 'transfer' || debtTx.contains(tx.id)) continue;
      final i = months.indexWhere(
          (m) => m.year == tx.date.year && m.month == tx.date.month);
      if (i < 0) continue;
      final value = convertToIdr(
        amount: tx.amount,
        currencyCode: currencies[tx.accountId] ?? 'IDR',
        usdToIdrRate: rate,
      );
      if (tx.type == 'income') {
        income[i] += value;
      } else {
        expense[i] += value;
        if (i == 5) {
          byCategory[tx.categoryId] = (byCategory[tx.categoryId] ?? 0) + value;
        }
      }
    }

    final slices = byCategory.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = expense[5];
    final previous = expense[4];

    String nameOf(String? id) {
      final match = categories.where((c) => c.id == id);
      return match.isEmpty ? 'Tanpa kategori' : match.first.name;
    }

    Color colorOf(String? id) {
      final match = categories.where((c) => c.id == id);
      return match.isEmpty ? Colors.grey : Color(match.first.colorValue);
    }

    void shift(int delta) => setState(
        () => _month = DateTime(_month.year, _month.month + delta));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.download_outlined),
            tooltip: 'Ekspor laporan',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ExportReportScreen()),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton.filledTonal(
                  style: IconButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).colorScheme.surfaceContainer),
                  onPressed: () => shift(-1),
                  icon: const Icon(Icons.chevron_left_rounded)),
              Text(DateFormat('MMMM yyyy', 'id_ID').format(_month),
                  style: Theme.of(context).textTheme.titleMedium),
              IconButton.filledTonal(
                  style: IconButton.styleFrom(
                      backgroundColor:
                          Theme.of(context).colorScheme.surfaceContainer),
                  onPressed: () => shift(1),
                  icon: const Icon(Icons.chevron_right_rounded)),
            ],
          ),
          Text('Pengeluaran: ${CurrencyFormatter.format(total)}',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall),
          if (previous > 0)
            Text(
              '${total >= previous ? 'Naik' : 'Turun'} '
              '${((total - previous).abs() / previous * 100).toStringAsFixed(0)}% '
              'dari bulan sebelumnya',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: total > previous
                      ? context.ledga.expense
                      : context.ledga.income),
            ),
          const SizedBox(height: 16),
          if (slices.isEmpty)
            const LedgaEmptyState(
              markup: LedgaIcons.pie,
              message: 'Belum ada pengeluaran di bulan ini.',
            )
          else ...[
            SizedBox(
              height: 200,
              child: PieChart(PieChartData(
                centerSpaceRadius: 56,
                sectionsSpace: 2,
                sections: [
                  for (final s in slices)
                    PieChartSectionData(
                      value: s.value,
                      color: colorOf(s.key),
                      radius: 36,
                      showTitle: false,
                    ),
                ],
              )),
            ),
            for (final s in slices)
              ListTile(
                dense: true,
                leading: CircleAvatar(radius: 6, backgroundColor: colorOf(s.key)),
                title: Text(nameOf(s.key)),
                trailing: Text(
                    '${CurrencyFormatter.format(s.value)}  '
                    '(${(s.value / total * 100).toStringAsFixed(0)}%)'),
              ),
          ],
          if (budgets.isNotEmpty) ...[
            const SizedBox(height: 24),
            Text('Anggaran bulan ini',
                style: Theme.of(context).textTheme.titleSmall),
            for (final b in budgets)
              BudgetProgressTile(
                name: nameOf(b.categoryId),
                spent: spentByCategory[b.categoryId] ?? 0,
                limit: b.amount,
              ),
          ],
          const SizedBox(height: 24),
          Text('6 bulan terakhir (teal: masuk, koral: keluar)',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 16),
          SizedBox(
            height: 220,
            child: BarChart(BarChartData(
              gridData: const FlGridData(show: false),
              borderData: FlBorderData(show: false),
              titlesData: FlTitlesData(
                leftTitles: const AxisTitles(),
                rightTitles: const AxisTitles(),
                topTitles: const AxisTitles(),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 28,
                    getTitlesWidget: (value, meta) => Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(DateFormat('MMM', 'id_ID')
                          .format(months[value.toInt()])),
                    ),
                  ),
                ),
              ),
              barGroups: [
                for (var i = 0; i < 6; i++)
                  BarChartGroupData(x: i, barRods: [
                    BarChartRodData(
                        toY: income[i],
                        color: context.ledga.income,
                        width: 12,
                        borderRadius: BorderRadius.circular(6)),
                    BarChartRodData(
                        toY: expense[i],
                        color: context.ledga.expense,
                        width: 12,
                        borderRadius: BorderRadius.circular(6)),
                  ]),
              ],
            )),
          ),
        ],
      ),
    );
  }
}
