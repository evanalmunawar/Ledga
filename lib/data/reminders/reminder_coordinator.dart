import '../../core/utils/reminder_planner.dart';
import '../repositories/tax_reminder_repository.dart';
import 'notification_service.dart';
import 'reminder_settings.dart';

/// Menyusun ulang seluruh jadwal notifikasi dari data terbaru. Aman
/// dipanggil berkali-kali (dijalankan berurutan, ID notifikasi stabil).
class ReminderCoordinator {
  /// Batas aman jumlah alarm terjadwal di satu aplikasi.
  static const _maxPending = 450;

  final NotificationService _service;
  final ReminderSettings _settings;
  final TaxReminderRepository _taxes;

  Future<void> _queue = Future.value();

  ReminderCoordinator(this._service, this._settings, this._taxes);

  Future<void> init() => _service.init(onTaxDone: (id) async {
        await _taxes.markDone(id);
        await reschedule();
      });

  Future<void> reschedule() {
    _queue = _queue.then((_) => _run()).catchError((_) {});
    return _queue;
  }

  Future<void> _run() async {
    final now = DateTime.now();
    final config = await _settings.load();
    final plans = <PlannedNotification>[];

    if (config.backupEnabled) {
      plans.addAll(planBackupReminders(
        now: now,
        lastBackup: config.lastBackupAt,
        enabledAt: config.backupEnabledAt ?? now,
        intervalDays: config.backupIntervalDays,
        hour: config.backupHour,
        minute: config.backupMinute,
      ));
    }

    for (final r in await _taxes.getActive()) {
      plans.addAll(planTaxReminder(
        now: now,
        reminderId: r.id,
        notifKey: r.notifKey,
        title: r.title,
        dueDate: r.dueDate,
        daysBefore: r.remindDaysBefore,
        hour: config.taxHour,
        minute: config.taxMinute,
      ));
    }

    plans.sort((a, b) => a.when.compareTo(b.when));
    await _service.replaceAll(plans.take(_maxPending).toList());
  }
}
