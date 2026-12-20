import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../../core/utils/goal_math.dart';
import '../../providers/data_providers.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';
import 'goal_form_screen.dart';

class GoalDetailScreen extends ConsumerWidget {
  final String goalId;
  const GoalDetailScreen({super.key, required this.goalId});

  Future<bool> _confirm(BuildContext context, String title, String body) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal')),
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Hapus')),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _contribute(
      BuildContext context, WidgetRef ref, SavingsGoal goal, bool deposit) async {
    final amount = TextEditingController();
    final note = TextEditingController();
    var date = DateUtils.dateOnly(DateTime.now());
    final formKey = GlobalKey<FormState>();

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.fromLTRB(
              20, 0, 20, 20 + MediaQuery.of(ctx).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(deposit ? 'Tabung' : 'Tarik dana',
                      style: Theme.of(ctx).textTheme.titleMedium),
                  TextFormField(
                    controller: amount,
                    autofocus: true,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                        labelText: 'Jumlah', prefixText: 'Rp '),
                    validator: (v) {
                      final n = double.tryParse((v ?? '').replaceAll(',', '.'));
                      return n == null || n <= 0 ? 'Masukkan jumlah yang valid' : null;
                    },
                  ),
                  ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16),
                    title: Text(DateFormat('d MMMM yyyy', 'id_ID').format(date)),
                    trailing: const Icon(Icons.calendar_today_outlined),
                    onTap: () async {
                      final picked = await showDatePicker(
                        context: ctx,
                        initialDate: date,
                        firstDate: DateTime(2000),
                        lastDate: DateTime(2100),
                      );
                      if (picked != null) setState(() => date = picked);
                    },
                  ),
                  TextFormField(
                    controller: note,
                    decoration:
                        const InputDecoration(labelText: 'Catatan (opsional)'),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () async {
                        if (!formKey.currentState!.validate()) return;
                        final value =
                            double.parse(amount.text.replaceAll(',', '.'));
                        await ref.read(goalRepositoryProvider).addContribution(
                              goalId: goal.id,
                              amount: deposit ? value : -value,
                              date: date,
                              note: note.text.trim(),
                            );
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
                      child: const Text('Simpan'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final matches =
        (ref.watch(goalsStreamProvider).value ?? []).where((g) => g.id == goalId);
    if (matches.isEmpty) {
      return Scaffold(appBar: AppBar(), body: const SizedBox.shrink());
    }
    final goal = matches.first;
    final saved = ref.watch(goalSavedProvider)[goal.id] ?? 0;
    final contributions = ref.watch(goalContributionsProvider(goalId)).value ?? [];
    final allAccounts = ref.watch(accountsStreamProvider).value ?? [];

    Account? linked;
    for (final a in allAccounts) {
      if (a.id == goal.accountId) linked = a;
    }

    final p = GoalProgress(target: goal.targetAmount, saved: saved);
    final now = DateTime.now();
    final deadline = goal.deadline;
    final overdue = !p.reached &&
        deadline != null &&
        deadline.isBefore(DateUtils.dateOnly(now));
    final perMonth =
        monthlyNeeded(remaining: p.remaining, deadline: deadline, now: now);
    final color = p.reached
        ? context.ledga.income
        : Theme.of(context).colorScheme.primary;
    final fmt = DateFormat('d MMM yyyy', 'id_ID');

    Widget row(String label, String value, {Color? valueColor}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label),
              Flexible(
                child: Text(value,
                    textAlign: TextAlign.end,
                    style: TextStyle(color: valueColor, fontWeight: FontWeight.w500)),
              ),
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: Text(goal.name),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_outlined),
            tooltip: 'Edit',
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => GoalFormScreen(goal: goal)),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Hapus',
            onPressed: () async {
              final ok = await _confirm(
                context,
                'Hapus target?',
                'Target dan riwayat setoran manualnya dihapus. Saldo dompet '
                    'tidak berubah.',
              );
              if (!ok) return;
              await ref.read(goalRepositoryProvider).deleteGoal(goal.id);
              if (context.mounted) Navigator.of(context).pop();
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p.reached ? 'Target tercapai' : 'Terkumpul',
                    style: TextStyle(color: color, fontSize: 12)),
                Text(CurrencyFormatter.format(saved),
                    style: TextStyle(
                        color: color, fontSize: 26, fontWeight: FontWeight.w700)),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                    value: p.ratio,
                    color: color,
                    minHeight: 8,
                    borderRadius: BorderRadius.circular(4)),
                const SizedBox(height: 6),
                Text(
                    '${(p.ratio * 100).floor()}% dari ${CurrencyFormatter.format(p.target)}',
                    style: const TextStyle(fontSize: 12)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          row('Target', CurrencyFormatter.format(p.target)),
          if (!p.reached) row('Sisa', CurrencyFormatter.format(p.remaining)),
          if (deadline != null)
            row('Tenggat', '${fmt.format(deadline)}${overdue ? ' (lewat)' : ''}',
                valueColor: overdue ? context.ledga.expense : null),
          if (perMonth != null)
            row('Perlu per bulan', '±${CurrencyFormatter.format(perMonth)}'),
          row(
              'Sumber progres',
              linked == null
                  ? 'Setoran manual'
                  : 'Saldo ${goalAccountLabel(linked, allAccounts)}'),
          if (goal.note.isNotEmpty) row('Catatan', goal.note),
          const SizedBox(height: 16),
          if (linked == null) ...[
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    icon: const Icon(Icons.add),
                    label: const Text('Tabung'),
                    onPressed: () => _contribute(context, ref, goal, true),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.remove),
                    label: const Text('Tarik'),
                    onPressed: () => _contribute(context, ref, goal, false),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('Riwayat setoran', style: Theme.of(context).textTheme.titleSmall),
            if (contributions.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Text('Belum ada setoran.'),
              ),
            for (final c in contributions)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  '${c.amount >= 0 ? '+' : '-'}${CurrencyFormatter.format(c.amount.abs())}',
                  style: TextStyle(
                      color: c.amount >= 0
                          ? context.ledga.income
                          : context.ledga.expense),
                ),
                subtitle: Text(
                    '${fmt.format(c.date)}${c.note.isEmpty ? '' : ' • ${c.note}'}'),
                trailing: IconButton(
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () async {
                    final ok = await _confirm(
                        context, 'Hapus setoran?', 'Setoran ini akan dihapus.');
                    if (ok) {
                      await ref
                          .read(goalRepositoryProvider)
                          .deleteContribution(c.id);
                    }
                  },
                ),
              ),
          ] else
            const Text(
              'Progres mengikuti saldo akun yang ditautkan, jadi menabung '
              'dilakukan lewat transaksi atau transfer ke akun itu.',
            ),
        ],
      ),
    );
  }
}
