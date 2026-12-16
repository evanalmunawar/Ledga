import 'package:flutter_test/flutter_test.dart';
import 'package:ledga/core/utils/reminder_planner.dart';

void main() {
  group('pengingat backup', () {
    test('pertama jatuh setelah interval dari backup terakhir', () {
      final plans = planBackupReminders(
        now: DateTime(2027, 1, 5, 10),
        lastBackup: DateTime(2027, 1, 1, 8),
        enabledAt: DateTime(2026, 12, 1),
        intervalDays: 7,
        hour: 19,
        minute: 0,
      );
      expect(plans.first.when, DateTime(2027, 1, 8, 19));
      expect(plans.length, 7);
      expect(plans.map((p) => p.id).toList(), [1, 2, 3, 4, 5, 6, 7]);
      expect(plans[1].when, DateTime(2027, 1, 9, 19));
    });

    test('jika sudah lewat tempo, diulang harian mulai slot berikutnya', () {
      final plans = planBackupReminders(
        now: DateTime(2027, 1, 20, 10),
        lastBackup: DateTime(2027, 1, 1),
        enabledAt: DateTime(2026, 12, 1),
        intervalDays: 7,
        hour: 19,
        minute: 0,
      );
      expect(plans.first.when, DateTime(2027, 1, 20, 19));
    });

    test('belum pernah backup memakai tanggal aktivasi', () {
      final plans = planBackupReminders(
        now: DateTime(2027, 1, 1, 10),
        lastBackup: null,
        enabledAt: DateTime(2027, 1, 1, 9),
        intervalDays: 14,
        hour: 19,
        minute: 0,
      );
      expect(plans.first.when, DateTime(2027, 1, 15, 19));
      expect(plans.first.body, contains('belum pernah backup'));
    });
  });

  group('pengingat pajak', () {
    List<PlannedNotification> plan(DateTime now, {int daysBefore = 7}) =>
        planTaxReminder(
          now: now,
          reminderId: 'abc',
          notifKey: 10,
          title: 'Pajak kendaraan',
          dueDate: DateTime(2027, 3, 10),
          daysBefore: daysBefore,
          hour: 9,
          minute: 0,
        );

    test('H-n lalu notifikasi tiap 3 jam mulai hari H', () {
      final plans = plan(DateTime(2027, 3, 1, 8));
      expect(plans.first.when, DateTime(2027, 3, 3, 9));
      expect(plans.first.id, 1000);
      expect(plans.first.title, startsWith('Pengingat'));

      final dueDay = plans.where((p) => p.when.day == 10).toList();
      expect(dueDay.map((p) => p.when.hour).toList(), [9, 12, 15, 18, 21]);
      expect(dueDay.first.title, 'Jatuh tempo hari ini');

      final next = plans.firstWhere((p) => p.when.day == 11);
      expect(next.title, 'Terlambat 1 hari');
      expect(next.when.hour, 9);
    });

    test('jumlah dibatasi maxSlots dan ID unik', () {
      final plans = plan(DateTime(2027, 3, 1, 8));
      expect(plans.length, 1 + 24);
      expect(plans.map((p) => p.id).toSet().length, plans.length);
      expect(plans.every((p) => p.canMarkDone), true);
      expect(plans.first.payload, 'tax:abc');
    });

    test('slot yang sudah lewat dilewati', () {
      final plans = plan(DateTime(2027, 3, 10, 13), daysBefore: 0);
      expect(plans.first.when, DateTime(2027, 3, 10, 15));
    });

    test('tanpa H-n bila daysBefore = 0', () {
      final plans = plan(DateTime(2027, 3, 1), daysBefore: 0);
      expect(plans.first.when, DateTime(2027, 3, 10, 9));
    });
  });

  group('pengingat utang', () {
    List<PlannedNotification> plan(DateTime now, {bool owedByMe = true, String kind = 'formal'}) =>
        planDebtReminders(
          now: now,
          baseId: 500000,
          debtId: 'd1',
          name: 'Bank ABC',
          owedByMe: owedByMe,
          kind: kind,
          dueDate: DateTime(2027, 5, 10),
          amount: 1250000,
          hour: 9,
          minute: 0,
        );

    test('H-1, hari H, lalu harian bila terlambat', () {
      final plans = plan(DateTime(2027, 5, 1));
      expect(plans.first.when, DateTime(2027, 5, 9, 9));
      expect(plans[1].when, DateTime(2027, 5, 10, 9));
      expect(plans.length, 7);
      expect(plans.first.title, 'Cicilan jatuh tempo besok');
      expect(plans[1].body, contains('Rp1.250.000'));
      expect(plans.last.title, 'Cicilan terlambat');
      expect(plans.map((p) => p.id).toSet().length, plans.length);
    });

    test('yang sudah lewat dilewati', () {
      final plans = plan(DateTime(2027, 5, 10, 12));
      expect(plans.first.when, DateTime(2027, 5, 11, 9));
    });

    test('piutang memakai kata menagih', () {
      final plans = plan(DateTime(2027, 5, 1), owedByMe: false, kind: 'personal');
      expect(plans.first.title, 'Besok saatnya menagih');
      expect(plans.first.body, contains('berutang'));
    });
  });

  test('format rupiah sederhana', () {
    expect(formatRupiahPlain(1500000), 'Rp1.500.000');
    expect(formatRupiahPlain(999), 'Rp999');
    expect(formatRupiahPlain(0), 'Rp0');
  });

  group('peringatan anggaran', () {
    test('mencapai 80% dan 100% sekali saja', () {
      expect(budgetAlertLevel(limit: 1000, before: 700, after: 800), 80);
      expect(budgetAlertLevel(limit: 1000, before: 800, after: 900), 0);
      expect(budgetAlertLevel(limit: 1000, before: 900, after: 1000), 100);
      expect(budgetAlertLevel(limit: 1000, before: 1000, after: 1200), 0);
    });

    test('lompat langsung melewati 100% melaporkan 100', () {
      expect(budgetAlertLevel(limit: 1000, before: 500, after: 1500), 100);
      expect(budgetAlertLevel(limit: 0, before: 0, after: 10), 0);
    });
  });
}
