import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/reminder_planner.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';
import 'notification_permission_banner.dart';
import 'tax_reminder_form_screen.dart';

class TaxRemindersScreen extends ConsumerWidget {
  const TaxRemindersScreen({super.key});

  void _open(BuildContext context, [TaxReminder? reminder]) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => TaxReminderFormScreen(reminder: reminder)),
    );
  }

  Future<void> _afterChange(WidgetRef ref) =>
      ref.read(reminderCoordinatorProvider).reschedule();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(taxRemindersStreamProvider).value ?? [];
    final config = ref.watch(reminderConfigProvider).value;
    final today = DateUtils.dateOnly(DateTime.now());
    final active = all.where((r) => !r.isDone).toList();
    final done = all.where((r) => r.isDone).toList();
    final time = TimeOfDay(hour: config?.taxHour ?? 9, minute: config?.taxMinute ?? 0);

    Widget card(TaxReminder r) {
      final due = DateUtils.dateOnly(r.dueDate);
      final diff = due.difference(today).inDays;
      final overdue = !r.isDone && diff < 0;
      final String status;
      if (r.isDone) {
        status = 'Selesai';
      } else if (diff < 0) {
        status = 'Terlambat ${-diff} hari';
      } else if (diff == 0) {
        status = 'Jatuh tempo hari ini';
      } else {
        status = '$diff hari lagi';
      }
      final color = r.isDone
          ? null
          : (diff <= 0
              ? context.ledga.expense
              : (diff <= 7 ? context.ledga.tangerine : null));

      return Card(
        margin: const EdgeInsets.symmetric(vertical: 6),
        child: ListTile(
          onTap: () => _open(context, r),
          title: Text(r.title,
              style: TextStyle(
                  decoration: r.isDone ? TextDecoration.lineThrough : null)),
          subtitle: Text(
            '${formatReminderDate(due)} • $status'
            '${r.remindDaysBefore > 0 ? '\nIngatkan H-${r.remindDaysBefore}' : ''}'
            '${r.repeatYearly ? '\nBerulang tiap tahun' : ''}',
            style: TextStyle(color: color),
          ),
          isThreeLine: r.remindDaysBefore > 0 || r.repeatYearly,
          trailing: r.isDone
              ? TextButton(
                  onPressed: () async {
                    await ref.read(taxReminderRepositoryProvider).undoDone(r.id);
                    await _afterChange(ref);
                  },
                  child: const Text('Batalkan'),
                )
              : FilledButton.tonal(
                  style: overdue
                      ? FilledButton.styleFrom(
                          backgroundColor: context.ledga.expenseSoft)
                      : null,
                  onPressed: () async {
                    await ref.read(taxReminderRepositoryProvider).markDone(r.id);
                    await _afterChange(ref);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(r.repeatYearly
                              ? '${r.title} selesai. Pengingat dimajukan ke tahun depan.'
                              : '${r.title} ditandai selesai.'),
                        ),
                      );
                    }
                  },
                  child: const Text('Selesai'),
                ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat Pajak')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
        children: [
          const NotificationPermissionBanner(),
          ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16),
            leading: const Icon(Icons.access_time),
            title: const Text('Jam pengingat'),
            subtitle: Text(
              '${time.format(context)} • setelah hari H, notifikasi diulang '
              'tiap $nagIntervalHours jam (sampai pukul $nagWindowEndHour:00) '
              'hingga ditandai selesai',
            ),
            onTap: () async {
              final picked = await showTimePicker(context: context, initialTime: time);
              if (picked == null) return;
              await ref
                  .read(reminderSettingsProvider)
                  .setTaxTime(hour: picked.hour, minute: picked.minute);
              ref.invalidate(reminderConfigProvider);
              await _afterChange(ref);
            },
          ),
          const Divider(),
          if (all.isEmpty)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Text(
                'Belum ada pengingat. Tekan + untuk menambah, mis. pajak '
                'kendaraan, PBB tanah, atau lapor SPT.',
                textAlign: TextAlign.center,
              ),
            ),
          for (final r in active) card(r),
          if (done.isNotEmpty) ...[
            const Padding(
              padding: EdgeInsets.fromLTRB(0, 16, 0, 4),
              child: Text('Selesai'),
            ),
            for (final r in done) card(r),
          ],
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _open(context),
        child: const Icon(Icons.add),
      ),
    );
  }
}
