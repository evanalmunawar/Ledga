import 'package:flutter/material.dart';
import '../../widgets/ledga_controls.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../data/reminders/reminder_settings.dart';
import '../../providers/finance_providers.dart';
import '../../providers/repository_providers.dart';
import '../backup/backup_screen.dart';
import 'notification_permission_banner.dart';

class BackupReminderScreen extends ConsumerWidget {
  const BackupReminderScreen({super.key});

  Future<void> _save(
    BuildContext context,
    WidgetRef ref, {
    required bool enabled,
    required int intervalDays,
    required TimeOfDay time,
  }) async {
    await ref.read(reminderSettingsProvider).setBackup(
          enabled: enabled,
          intervalDays: intervalDays,
          hour: time.hour,
          minute: time.minute,
        );
    ref.invalidate(reminderConfigProvider);
    if (enabled) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    await ref.read(reminderCoordinatorProvider).reschedule();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(reminderConfigProvider).value ?? const ReminderConfig();
    final time = TimeOfDay(hour: config.backupHour, minute: config.backupMinute);
    final last = config.lastBackupAt;

    return Scaffold(
      appBar: AppBar(title: const Text('Pengingat Backup')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const NotificationPermissionBanner(),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Ingatkan saya untuk backup'),
            subtitle: const Text(
              'Hanya notifikasi. Backup tetap kamu jalankan sendiri dari menu '
              'Export & Import Data.',
            ),
            value: config.backupEnabled,
            onChanged: (v) => _save(context, ref,
                enabled: v, intervalDays: config.backupIntervalDays, time: time),
          ),
          if (config.backupEnabled) ...[
            const SizedBox(height: 8),
            LedgaSelect<int>(
              value: const [7, 14, 30].contains(config.backupIntervalDays)
                  ? config.backupIntervalDays
                  : 7,
              decoration: const InputDecoration(
                labelText: 'Ingatkan setiap',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 7, child: Text('7 hari (mingguan)')),
                DropdownMenuItem(value: 14, child: Text('14 hari')),
                DropdownMenuItem(value: 30, child: Text('30 hari (bulanan)')),
              ],
              onChanged: (v) {
                if (v == null) return;
                _save(context, ref, enabled: true, intervalDays: v, time: time);
              },
            ),
            ListTile(
                tileColor: Theme.of(context).colorScheme.surfaceContainerHighest,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: const Text('Jam pengingat'),
              subtitle: Text(time.format(context)),
              trailing: const Icon(Icons.access_time),
              onTap: () async {
                final picked = await showTimePicker(context: context, initialTime: time);
                if (picked != null && context.mounted) {
                  await _save(context, ref,
                      enabled: true,
                      intervalDays: config.backupIntervalDays,
                      time: picked);
                }
              },
            ),
          ],
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.history),
            title: const Text('Backup terakhir'),
            subtitle: Text(last == null
                ? 'Belum tercatat'
                : DateFormat('d MMMM yyyy, HH:mm', 'id_ID').format(last)),
          ),
          const SizedBox(height: 8),
          Text(
            'Pengingat pertama muncul setelah jarak hari yang kamu pilih sejak '
            'backup terakhir. Jika belum backup juga, notifikasi diulang '
            'setiap hari pada jam yang sama sampai kamu backup. Backup yang '
            'berhasil disimpan lewat aplikasi ini otomatis menggeser jadwal.',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 16),
          OutlinedButton.icon(
            icon: const Icon(Icons.backup_outlined),
            label: const Text('Backup sekarang'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const BackupScreen()),
            ),
          ),
        ],
      ),
    );
  }
}
