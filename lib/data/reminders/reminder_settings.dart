import 'package:shared_preferences/shared_preferences.dart';

/// Pengaturan pengingat (disimpan di perangkat, tidak ikut backup).
class ReminderConfig {
  final bool backupEnabled;
  final int backupIntervalDays;
  final int backupHour;
  final int backupMinute;
  final DateTime? backupEnabledAt;
  final DateTime? lastBackupAt;
  final int taxHour;
  final int taxMinute;

  /// Pengingat cicilan/utang/piutang jatuh tempo.
  final bool debtRemindersEnabled;

  /// Peringatan saat pengeluaran mencapai 80% / 100% anggaran kategori.
  final bool budgetAlertsEnabled;
  final int autoHour;
  final int autoMinute;

  const ReminderConfig({
    this.backupEnabled = false,
    this.backupIntervalDays = 7,
    this.backupHour = 19,
    this.backupMinute = 0,
    this.backupEnabledAt,
    this.lastBackupAt,
    this.taxHour = 9,
    this.taxMinute = 0,
    this.debtRemindersEnabled = false,
    this.budgetAlertsEnabled = false,
    this.autoHour = 9,
    this.autoMinute = 0,
  });
}

class ReminderSettings {
  static const _kBackupEnabled = 'reminder_backup_enabled';
  static const _kBackupInterval = 'reminder_backup_interval_days';
  static const _kBackupHour = 'reminder_backup_hour';
  static const _kBackupMinute = 'reminder_backup_minute';
  static const _kBackupEnabledAt = 'reminder_backup_enabled_at';
  static const _kLastBackupAt = 'reminder_last_backup_at';
  static const _kTaxHour = 'reminder_tax_hour';
  static const _kTaxMinute = 'reminder_tax_minute';
  static const _kDebtEnabled = 'reminder_debt_enabled';
  static const _kBudgetEnabled = 'reminder_budget_enabled';
  static const _kAutoHour = 'reminder_auto_hour';
  static const _kAutoMinute = 'reminder_auto_minute';

  DateTime? _date(String? s) => s == null ? null : DateTime.tryParse(s);

  Future<ReminderConfig> load() async {
    final p = await SharedPreferences.getInstance();
    return ReminderConfig(
      backupEnabled: p.getBool(_kBackupEnabled) ?? false,
      backupIntervalDays: p.getInt(_kBackupInterval) ?? 7,
      backupHour: p.getInt(_kBackupHour) ?? 19,
      backupMinute: p.getInt(_kBackupMinute) ?? 0,
      backupEnabledAt: _date(p.getString(_kBackupEnabledAt)),
      lastBackupAt: _date(p.getString(_kLastBackupAt)),
      taxHour: p.getInt(_kTaxHour) ?? 9,
      taxMinute: p.getInt(_kTaxMinute) ?? 0,
      debtRemindersEnabled: p.getBool(_kDebtEnabled) ?? false,
      budgetAlertsEnabled: p.getBool(_kBudgetEnabled) ?? false,
      autoHour: p.getInt(_kAutoHour) ?? 9,
      autoMinute: p.getInt(_kAutoMinute) ?? 0,
    );
  }

  Future<void> setBackup({
    required bool enabled,
    required int intervalDays,
    required int hour,
    required int minute,
  }) async {
    final p = await SharedPreferences.getInstance();
    final wasEnabled = p.getBool(_kBackupEnabled) ?? false;
    await p.setBool(_kBackupEnabled, enabled);
    await p.setInt(_kBackupInterval, intervalDays);
    await p.setInt(_kBackupHour, hour);
    await p.setInt(_kBackupMinute, minute);
    // Dihitung dari saat pengingat dinyalakan jika belum pernah backup.
    if (enabled && !wasEnabled) {
      await p.setString(_kBackupEnabledAt, DateTime.now().toIso8601String());
    }
  }

  Future<void> setTaxTime({required int hour, required int minute}) async {
    final p = await SharedPreferences.getInstance();
    await p.setInt(_kTaxHour, hour);
    await p.setInt(_kTaxMinute, minute);
  }

  Future<void> setAuto({
    required bool debtReminders,
    required bool budgetAlerts,
    required int hour,
    required int minute,
  }) async {
    final p = await SharedPreferences.getInstance();
    await p.setBool(_kDebtEnabled, debtReminders);
    await p.setBool(_kBudgetEnabled, budgetAlerts);
    await p.setInt(_kAutoHour, hour);
    await p.setInt(_kAutoMinute, minute);
  }

  /// Dicatat setiap backup berhasil disimpan.
  Future<void> markBackupDone() async {
    final p = await SharedPreferences.getInstance();
    await p.setString(_kLastBackupAt, DateTime.now().toIso8601String());
  }
}
