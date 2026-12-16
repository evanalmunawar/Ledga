import 'dart:math';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../core/database/app_database.dart';
import '../../core/utils/debt_math.dart' show addMonthsClamped;

class TaxReminderRepository {
  final AppDatabase _db;
  final _uuid = const Uuid();

  TaxReminderRepository(this._db);

  /// Yang belum selesai di atas (urut jatuh tempo), lalu yang selesai.
  Stream<List<TaxReminder>> watchAll() => (_db.select(_db.taxReminders)
        ..orderBy([
          (r) => OrderingTerm.asc(r.isDone),
          (r) => OrderingTerm.asc(r.dueDate),
        ]))
      .watch();

  Future<List<TaxReminder>> getActive() => (_db.select(_db.taxReminders)
        ..where((r) => r.isDone.equals(false)))
      .get();

  /// Membuat pengingat baru ([id] null) atau memperbarui yang sudah ada.
  Future<void> save({
    String? id,
    required String title,
    String note = '',
    required DateTime dueDate,
    required int remindDaysBefore,
    required bool repeatYearly,
  }) async {
    final date = DateTime(dueDate.year, dueDate.month, dueDate.day);
    if (id == null) {
      final all = await _db.select(_db.taxReminders).get();
      final nextKey = all.fold<int>(9, (m, r) => max(m, r.notifKey)) + 1;
      await _db.into(_db.taxReminders).insert(TaxRemindersCompanion.insert(
            id: _uuid.v4(),
            title: title,
            note: Value(note),
            dueDate: date,
            remindDaysBefore: Value(remindDaysBefore),
            repeatYearly: Value(repeatYearly),
            notifKey: nextKey,
          ));
    } else {
      await (_db.update(_db.taxReminders)..where((r) => r.id.equals(id))).write(
        TaxRemindersCompanion(
          title: Value(title),
          note: Value(note),
          dueDate: Value(date),
          remindDaysBefore: Value(remindDaysBefore),
          repeatYearly: Value(repeatYearly),
          // Jatuh tempo diubah: anggap urusan ini aktif lagi.
          isDone: const Value(false),
          doneAt: const Value(null),
        ),
      );
    }
  }

  /// Menandai selesai. Pengingat tahunan tidak diarsipkan: jatuh temponya
  /// dimajukan ke tahun berikutnya (minimal hari ini) dan tetap aktif.
  Future<void> markDone(String id) async {
    final reminder = await (_db.select(_db.taxReminders)
          ..where((r) => r.id.equals(id)))
        .getSingleOrNull();
    if (reminder == null || reminder.isDone) return;

    final now = DateTime.now();
    if (reminder.repeatYearly) {
      final today = DateTime(now.year, now.month, now.day);
      var next = addMonthsClamped(reminder.dueDate, 12);
      while (next.isBefore(today)) {
        next = addMonthsClamped(next, 12);
      }
      await (_db.update(_db.taxReminders)..where((r) => r.id.equals(id))).write(
        TaxRemindersCompanion(dueDate: Value(next), doneAt: Value(now)),
      );
    } else {
      await (_db.update(_db.taxReminders)..where((r) => r.id.equals(id))).write(
        TaxRemindersCompanion(isDone: const Value(true), doneAt: Value(now)),
      );
    }
  }

  Future<void> undoDone(String id) =>
      (_db.update(_db.taxReminders)..where((r) => r.id.equals(id))).write(
        const TaxRemindersCompanion(isDone: Value(false), doneAt: Value(null)),
      );

  Future<void> delete(String id) =>
      (_db.delete(_db.taxReminders)..where((r) => r.id.equals(id))).go();
}
