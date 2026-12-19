import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/ledga_icons.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';
import '../../widgets/ledga_controls.dart';
import '../../widgets/ledga_tile.dart';
import '../budgets/budgets_screen.dart';
import '../calculator/calculator_screen.dart';
import '../cashflow/cash_flow_screen.dart';
import '../debts/debts_screen.dart';
import '../goals/goals_screen.dart';
import '../net_worth/net_worth_screen.dart';
import '../recurring/recurring_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';
import '../tools/split_bill_screen.dart';
import '../tools/zakat_screen.dart';

final _moreRulesProvider = StreamProvider<List<RecurringRule>>(
  (ref) => ref.watch(recurringRepositoryProvider).watchAll(),
);

/// Tab "Lainnya": pintu ke rencana (anggaran, target, utang, berulang), alat
/// (kalkulator, split bill, zakat), analisis, dan Pengaturan.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  void _open(BuildContext context, Widget screen) => Navigator.of(context)
      .push(MaterialPageRoute<void>(builder: (_) => screen));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = Theme.of(context).colorScheme;
    final l = context.ledga;
    final overview = ref.watch(budgetOverviewProvider);
    final goals = ref.watch(goalsStreamProvider).value ?? [];
    final due = ref.watch(debtDueOverviewProvider);
    final rules = ref.watch(_moreRulesProvider).value ?? [];
    final activeRules = rules.where((r) => r.isActive).length;

    final ratio = overview.ratio;
    final budgetColor = ratio >= 1
        ? l.expense
        : ratio >= 0.8
            ? l.tangerine
            : s.primary;

    Widget label(String text) => Padding(
          padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
          child: Text(
            text,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: s.onSurfaceVariant,
            ),
          ),
        );

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 96),
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr('Rencana, alat, dan pengaturan',
                        'Plans, tools, and settings'),
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: s.onSurfaceVariant,
                    ),
                  ),
                  Text(
                    tr('Lainnya', 'More'),
                    style: Theme.of(context)
                        .textTheme
                        .headlineMedium
                        ?.copyWith(fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ),
            label(tr('Rencana', 'Plans')),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _PlanTile(
                      markup: LedgaIcons.coins,
                      colors: TileColors.primary(context),
                      title: tr('Anggaran', 'Budgets'),
                      subtitle: overview.hasBudget
                          ? tr('${(ratio * 100).round()}% terpakai',
                              '${(ratio * 100).round()}% used')
                          : tr('Belum diatur', 'Not set'),
                      progress: overview.hasBudget ? ratio.clamp(0.0, 1.0) : null,
                      progressColor: budgetColor,
                      radius: const BorderRadius.only(
                        topLeft: Radius.circular(32),
                        topRight: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                        bottomLeft: Radius.circular(12),
                      ),
                      onTap: () => _open(context, const BudgetsScreen()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PlanTile(
                      markup: LedgaIcons.flag,
                      colors: TileColors.sun(context),
                      title: tr('Target tabungan', 'Savings goals'),
                      subtitle: goals.isEmpty
                          ? tr('Belum ada', 'None yet')
                          : tr('${goals.length} target', '${goals.length} goals'),
                      radius: const BorderRadius.only(
                        topLeft: Radius.circular(32),
                        topRight: Radius.circular(32),
                        bottomRight: Radius.circular(12),
                        bottomLeft: Radius.circular(32),
                      ),
                      onTap: () => _open(context, const GoalsScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _PlanTile(
                      markup: LedgaIcons.bank,
                      colors: TileColors(l.expense, l.expenseSoft),
                      title: tr('Utang & piutang', 'Debts & receivables'),
                      subtitle: due.overdue > 0
                          ? tr('${due.overdue} lewat jatuh tempo',
                              '${due.overdue} overdue')
                          : due.dueSoon > 0
                              ? tr('${due.dueSoon} jatuh tempo ≤ 7 hari',
                                  '${due.dueSoon} due within 7 days')
                              : due.active > 0
                                  ? tr('${due.active} aktif',
                                      '${due.active} active')
                                  : tr('Belum ada', 'None yet'),
                      radius: const BorderRadius.only(
                        topLeft: Radius.circular(32),
                        topRight: Radius.circular(12),
                        bottomRight: Radius.circular(32),
                        bottomLeft: Radius.circular(32),
                      ),
                      onTap: () => _open(context, const DebtsScreen()),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _PlanTile(
                      markup: LedgaIcons.repeat,
                      colors: TileColors.lilac(context),
                      title: tr('Transaksi berulang', 'Recurring'),
                      subtitle: activeRules == 0
                          ? tr('Belum ada', 'None yet')
                          : tr('$activeRules aktif', '$activeRules active'),
                      radius: const BorderRadius.only(
                        topLeft: Radius.circular(12),
                        topRight: Radius.circular(32),
                        bottomRight: Radius.circular(32),
                        bottomLeft: Radius.circular(32),
                      ),
                      onTap: () => _open(context, const RecurringScreen()),
                    ),
                  ),
                ],
              ),
            ),
            label(tr('Alat', 'Tools')),
            Row(
              children: [
                Expanded(
                  child: _ToolTile(
                    markup: LedgaIcons.calculator,
                    colors: TileColors.sun(context),
                    title: tr('Kalkulator', 'Calculator'),
                    onTap: () => _open(context, const CalculatorScreen()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ToolTile(
                    markup: LedgaIcons.receipt,
                    colors: TileColors.primary(context),
                    title: tr('Split bill', 'Split bill'),
                    onTap: () => _open(context, const SplitBillScreen()),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _ToolTile(
                    markup: LedgaIcons.heart,
                    colors: TileColors.lilac(context),
                    title: tr('Zakat', 'Zakat'),
                    onTap: () => _open(context, const ZakatScreen()),
                  ),
                ),
              ],
            ),
            label(tr('Analisis', 'Insights')),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  LedgaPill(
                    markup: LedgaIcons.pie,
                    label: tr('Laporan', 'Reports'),
                    onTap: () => _open(context, const ReportsScreen()),
                  ),
                  const SizedBox(width: 8),
                  LedgaPill(
                    markup: LedgaIcons.card,
                    label: tr('Tagihan & arus kas', 'Bills & cash flow'),
                    onTap: () => _open(context, const CashFlowScreen()),
                  ),
                  const SizedBox(width: 8),
                  LedgaPill(
                    markup: LedgaIcons.wallet,
                    label: tr('Kekayaan bersih', 'Net worth'),
                    onTap: () => _open(context, const NetWorthScreen()),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            HoverSurface(
              color: l.nav,
              hoverColor: Color.alphaBlend(Colors.white.withOpacity(0.08), l.nav),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(32),
                topRight: Radius.circular(32),
                bottomRight: Radius.circular(32),
                bottomLeft: Radius.circular(12),
              ),
              onTap: () => _open(context, const SettingsScreen()),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 18, 14),
                child: Row(
                  children: [
                    const LedgaTile(
                      markup: LedgaIcons.settings,
                      colors: TileColors(AppColors.ink, AppColors.sun),
                      size: 48,
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            tr('Pengaturan', 'Settings'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            tr('Tampilan, keamanan, backup, pengingat',
                                'Appearance, security, backup, reminders'),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    LedgaIcon(LedgaIcons.chevronRight, color: l.navMuted),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PlanTile extends StatelessWidget {
  final String markup;
  final TileColors colors;
  final String title;
  final String subtitle;
  final double? progress;
  final Color? progressColor;
  final BorderRadius radius;
  final VoidCallback onTap;

  const _PlanTile({
    required this.markup,
    required this.colors,
    required this.title,
    required this.subtitle,
    required this.radius,
    required this.onTap,
    this.progress,
    this.progressColor,
  });

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return HoverSurface(
      color: s.surfaceContainer,
      borderRadius: radius,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LedgaTile(markup: markup, colors: colors),
            const SizedBox(height: 14),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: s.onSurfaceVariant),
            ),
            if (progress != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: LinearProgressIndicator(
                  value: progress,
                  minHeight: 8,
                  color: progressColor,
                  backgroundColor: s.surfaceContainerHighest,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ToolTile extends StatelessWidget {
  final String markup;
  final TileColors colors;
  final String title;
  final VoidCallback onTap;

  const _ToolTile({
    required this.markup,
    required this.colors,
    required this.title,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return HoverSurface(
      color: Theme.of(context).colorScheme.surfaceContainer,
      radius: 24,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
        child: Column(
          children: [
            LedgaTile(markup: markup, colors: colors),
            const SizedBox(height: 10),
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
