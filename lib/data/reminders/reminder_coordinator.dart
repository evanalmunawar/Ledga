
import '../backup/card_info_store.dart';
import '../../core/database/app_database.dart';
import '../../core/utils/debt_math.dart';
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
  final AppDatabase _db;

  Future<void> _queue = Future.value();

  ReminderCoordinator(this._service, this._settings, this._taxes, this._db);

  Future<void> init() => _service.init(onTaxDone: (id) async {
        await _taxes.markDone(id);
        await reschedule();
      });

  Future<void> reschedule() {
    _queue = _queue.then((_) => _run()).catchError((_) {});
    return _queue;
  }

  /// Pengingat jatuh tempo untuk utang/piutang yang belum lunas.
  /// Cicilan formal memakai jatuh tempo cicilan berikutnya; utang/piutang
  /// pribadi memakai batas pelunasan (jika diisi).
  Future<List<PlannedNotification>> _planDebts(
      DateTime now, int hour, int minute) async {
    final debts = await _db.select(_db.debts).get();
    final payments = await _db.select(_db.debtPayments).get();
    final paid = <String, double>{};
    for (final p in payments) {
      paid[p.debtId] = (paid[p.debtId] ?? 0) + p.amount;
    }

    final out = <PlannedNotification>[];
    var index = 0;
    for (final d in debts) {
      final summary = DebtSummary.compute(
        principal: d.principal,
        method: d.interestMethod,
        rate: d.interestRate,
        tenor: d.tenorMonths,
        paid: paid[d.id] ?? 0,
      );
      if (summary.isSettled) continue;

      final formal = d.kind == 'formal';
      final due = formal ? summary.nextDueDate(d.startDate) : d.dueDate;
      if (due == null) continue;

      final amount = formal
          ? (summary.installment < summary.remaining
              ? summary.installment
              : summary.remaining)
          : summary.remaining;

      out.addAll(planDebtReminders(
        now: now,
        baseId: 500000 + index * 10,
        debtId: d.id,
        name: d.name,
        owedByMe: d.direction == 'owed_by_me',
        kind: d.kind,
        dueDate: due,
        amount: amount,
        hour: hour,
        minute: minute,
      ));
      index++;
    }
    return out;
  }

  /// Jatuh tempo kartu kredit/paylater yang saldonya masih minus.
  Future<List<PlannedNotification>> _planCards(
      DateTime now, int hour, int minute) async {
    final info = await CardInfoStore.load();
    final accounts = await _db.select(_db.accounts).get();
    final txs = await _db.select(_db.transactions).get();
    final out = <PlannedNotification>[];
    var index = 0;
    for (final a in accounts) {
      final day = info[a.id]?['due'] as int?;
      if (day == null) continue;
      var balance = a.initialBalance;
      for (final t in txs) {
        if (t.accountId == a.id) {
          balance += t.type == 'income' ? t.amount : -t.amount;
        }
        if (t.toAccountId == a.id) balance += t.amount;
      }
      if (balance >= 0) continue;
      DateTime inMonth(int month) {
        final last = DateTime(now.year, month + 1, 0).day;
        return DateTime(now.year, month, day > last ? last : day);
      }

      var due = inMonth(now.month);
      if (due.isBefore(DateTime(now.year, now.month, now.day))) {
        due = inMonth(now.month + 1);
      }
      out.addAll(planDebtReminders(
        now: now,
        baseId: 600000 + index * 10,
        debtId: a.id,
        name: a.name,
        owedByMe: true,
        kind: 'formal',
        dueDate: due,
        amount: -balance,
        hour: hour,
        minute: minute,
      ));
      index++;
    }
    return out;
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

    if (config.debtRemindersEnabled) {
      plans.addAll(await _planDebts(now, config.autoHour, config.autoMinute));
    }

    if (config.debtRemindersEnabled) {
      plans.addAll(await _planCards(now, config.autoHour, config.autoMinute));
    }

    plans.sort((a, b) => a.when.compareTo(b.when));
    await _service.replaceAll(plans.take(_maxPending).toList());
  }
}
