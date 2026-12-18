import 'package:flutter/material.dart';
import '../../widgets/ledga_tile.dart';
import '../../../core/theme/ledga_icons.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../providers/finance_providers.dart';
import 'debt_detail_screen.dart';
import 'debt_form_screen.dart';

/// Daftar utang (saya berutang) dan piutang (orang berutang ke saya).
class DebtsScreen extends ConsumerWidget {
  const DebtsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Utang & Piutang'),
          bottom: const TabBar(tabs: [
            Tab(text: 'Utang Saya'),
            Tab(text: 'Piutang'),
          ]),
        ),
        body: const TabBarView(children: [
          _DebtList(direction: 'owed_by_me'),
          _DebtList(direction: 'owed_to_me'),
        ]),
        floatingActionButton: Builder(
          builder: (context) => FloatingActionButton(
            onPressed: () {
              final index = DefaultTabController.of(context).index;
              Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => DebtFormScreen(
                  initialDirection: index == 0 ? 'owed_by_me' : 'owed_to_me',
                ),
              ));
            },
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );
  }
}

class _DebtList extends ConsumerWidget {
  final String direction;
  const _DebtList({required this.direction});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mine = direction == 'owed_by_me';
    final debts = (ref.watch(debtsStreamProvider).value ?? [])
        .where((d) => d.direction == direction)
        .toList();
    final payments = ref.watch(allDebtPaymentsProvider).value ?? [];

    final paidByDebt = <String, double>{};
    for (final p in payments) {
      paidByDebt[p.debtId] = (paidByDebt[p.debtId] ?? 0) + p.amount;
    }

    final summaries = {
      for (final d in debts) d.id: summaryForDebt(d, paidByDebt[d.id] ?? 0),
    };
    final active = debts.where((d) => !summaries[d.id]!.isSettled).toList();
    final settled = debts.where((d) => summaries[d.id]!.isSettled).toList();
    final totalRemaining =
        active.fold<double>(0, (sum, d) => sum + summaries[d.id]!.remaining);

    if (debts.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
            mine
                ? 'Belum ada utang. Tekan + untuk mencatat.'
                : 'Belum ada piutang. Tekan + untuk mencatat, misalnya saat menalangi teman.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    final color = mine ? context.ledga.expense : context.ledga.income;
    final today = DateUtils.dateOnly(DateTime.now());

    Widget card(Debt d) {
      final s = summaries[d.id]!;
      final next = d.kind == 'formal' ? s.nextDueDate(d.startDate) : d.dueDate;
      final overdue = !s.isSettled && next != null && next.isBefore(today);
      final subtitle = <String>[
        if (d.kind == 'formal' && s.tenor != null)
          'Cicilan ${CurrencyFormatter.format(s.installment)}/bln • ${s.paidInstallments}/${s.tenor}',
        if (d.kind == 'personal' && d.note.isNotEmpty) d.note,
        if (s.isSettled)
          'Lunas'
        else if (next != null)
          '${d.kind == 'formal' ? 'Jatuh tempo' : 'Batas'} ${DateFormat('d MMM yyyy', 'id_ID').format(next)}',
      ];
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(28),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => DebtDetailScreen(debtId: d.id),
          )),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    LedgaTile(
                      markup: d.kind == 'formal'
                          ? LedgaIcons.bank
                          : LedgaIcons.user,
                      colors: TileColors(color, color.withOpacity(0.15)),
                      size: 40,
                      radius: 14,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(d.name,
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    Text(
                      s.isSettled
                          ? CurrencyFormatter.format(s.totalPayable)
                          : CurrencyFormatter.format(s.remaining),
                      style: TextStyle(
                          color: s.isSettled ? null : color,
                          fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: s.progress,
                  minHeight: 10,
                  color: color,
                  borderRadius: BorderRadius.circular(5),
                ),
                if (subtitle.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    subtitle.join('\n'),
                    style: TextStyle(
                        fontSize: 12,
                        color: overdue ? context.ledga.expense : null),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.only(bottom: 88),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(mine ? 'Total sisa utang' : 'Total belum dibayar ke saya',
                    style: TextStyle(color: color, fontSize: 12)),
                Text(CurrencyFormatter.format(totalRemaining),
                    style: TextStyle(
                        color: color, fontSize: 22, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
        for (final d in active) card(d),
        if (settled.isNotEmpty) ...[
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
            child: Text('Lunas'),
          ),
          for (final d in settled) card(d),
        ],
      ],
    );
  }
}
