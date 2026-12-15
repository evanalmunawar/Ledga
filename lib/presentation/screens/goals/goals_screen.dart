import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/goal_math.dart';
import '../../providers/finance_providers.dart';
import 'goal_detail_screen.dart';
import 'goal_form_screen.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsStreamProvider).value ?? [];
    final saved = ref.watch(goalSavedProvider);
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);

    final active = <SavingsGoal>[];
    final reached = <SavingsGoal>[];
    for (final g in goals) {
      final p = GoalProgress(target: g.targetAmount, saved: saved[g.id] ?? 0);
      (p.reached ? reached : active).add(g);
    }

    Widget card(SavingsGoal g) {
      final p = GoalProgress(target: g.targetAmount, saved: saved[g.id] ?? 0);
      final deadline = g.deadline;
      final overdue = !p.reached && deadline != null && deadline.isBefore(today);
      final perMonth =
          monthlyNeeded(remaining: p.remaining, deadline: deadline, now: now);
      final lines = <String>[
        if (p.reached)
          'Target tercapai'
        else ...[
          'Sisa ${CurrencyFormatter.format(p.remaining)}',
          if (deadline != null)
            '${overdue ? 'Lewat tenggat' : 'Tenggat'} ${DateFormat('d MMM yyyy', 'id_ID').format(deadline)}',
          if (perMonth != null) 'Perlu ±${CurrencyFormatter.format(perMonth)}/bulan',
        ],
      ];
      final color = p.reached ? AppColors.income : AppColors.primary;
      return Card(
        margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => GoalDetailScreen(goalId: g.id),
          )),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(p.reached ? Icons.check_circle : Icons.flag_outlined,
                        color: color),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(g.name,
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    Text('${(p.ratio * 100).floor()}%',
                        style: TextStyle(color: color, fontWeight: FontWeight.w600)),
                  ],
                ),
                const SizedBox(height: 10),
                LinearProgressIndicator(
                  value: p.ratio,
                  minHeight: 8,
                  color: color,
                  borderRadius: BorderRadius.circular(4),
                ),
                const SizedBox(height: 8),
                Text(
                  '${CurrencyFormatter.format(p.saved)} dari ${CurrencyFormatter.format(p.target)}',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                ),
                const SizedBox(height: 4),
                Text(
                  lines.join('\n'),
                  style: TextStyle(
                      fontSize: 12, color: overdue ? AppColors.expense : null),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Target Tabungan')),
      body: goals.isEmpty
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text(
                  'Belum ada target. Tekan + untuk membuat, '
                  'mis. dana darurat atau liburan.',
                  textAlign: TextAlign.center,
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.only(top: 8, bottom: 88),
              children: [
                for (final g in active) card(g),
                if (reached.isNotEmpty) ...[
                  const Padding(
                    padding: EdgeInsets.fromLTRB(16, 16, 16, 4),
                    child: Text('Tercapai'),
                  ),
                  for (final g in reached) card(g),
                ],
              ],
            ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const GoalFormScreen()),
        ),
        child: const Icon(Icons.add),
      ),
    );
  }
}
