import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/reminders/reminder_settings.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';
import 'notification_permission_banner.dart';

/// Pengingat otomatis dari data yang sudah ada: jatuh tempo cicilan/utang/
/// piutang dan peringatan anggaran.
class AutoRemindersScreen extends ConsumerWidget {
  const AutoRemindersScreen({super.key});

  Future<void> _save(
    WidgetRef ref, {
    required bool debtReminders,
    required bool budgetAlerts,
    required TimeOfDay time,
  }) async {
    await ref.read(reminderSettingsProvider).setAuto(
          debtReminders: debtReminders,
          budgetAlerts: budgetAlerts,
          hour: time.hour,
          minute: time.minute,
        );
    ref.invalidate(reminderConfigProvider);
    if (debtReminders || budgetAlerts) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    await ref.read(reminderCoordinatorProvider).reschedule();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(reminderConfigProvider).value ?? const ReminderConfig();
    final time = TimeOfDay(hour: config.autoHour, minute: config.autoMinute);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat Cicilan & Anggaran')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const NotificationPermissionBanner(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cicilan, utang, dan piutang jatuh tempo'),
            subtitle: const Text(
              'Notifikasi sehari sebelum dan pada hari jatuh tempo, lalu harian '
              'selama 5 hari jika belum lunas. Cicilan bank/pinjol memakai '
              'jatuh tempo cicilan berikutnya; utang dan piutang pribadi memakai '
              'batas pelunasan yang kamu isi.',
            ),
            value: config.debtRemindersEnabled,
            onChanged: (v) => _save(ref,
                debtReminders: v, budgetAlerts: config.budgetAlertsEnabled, time: time),
          ),
          if (config.debtRemindersEnabled)
            ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              leading: const Icon(Icons.access_time),
              title: const Text('Jam pengingat'),
              subtitle: Text(time.format(context)),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: time);
                if (picked != null) {
                  await _save(ref,
                      debtReminders: true,
                      budgetAlerts: config.budgetAlertsEnabled,
                      time: picked);
                }
              },
            ),
          const Divider(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Peringatan anggaran'),
            subtitle: const Text(
              'Notifikasi saat pengeluaran sebuah kategori mencapai 80% dan saat '
              'melewati 100% anggarannya. Hanya untuk kategori yang punya '
              'anggaran, dan hanya muncul sekali per ambang tiap bulan.',
            ),
            value: config.budgetAlertsEnabled,
            onChanged: (v) => _save(ref,
                debtReminders: config.debtRemindersEnabled, budgetAlerts: v, time: time),
          ),
        ],
      ),
    );
  }
}
