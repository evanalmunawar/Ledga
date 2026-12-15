import 'package:drift/drift.dart';

import '../../core/database/app_database.dart';
import 'transaction_repository.dart';

/// Jadwal berikutnya setelah [from] untuk [frequency].
DateTime nextOccurrence(DateTime from, String frequency, int anchorDay) {
  if (frequency == 'weekly') {
    return DateTime(from.year, from.month, from.day + 7);
  }
  final year = frequency == 'yearly' ? from.year + 1 : from.year;
  final month = frequency == 'yearly' ? from.month : from.month + 1;
  final lastDay = DateTime(year, month + 1, 0).day;
  return DateTime(year, month, anchorDay > lastDay ? lastDay : anchorDay);
}

class RecurringRepository {
  final AppDatabase _db;
  final TransactionRepository _transactions;

  RecurringRepository(this._db, this._transactions);

  Stream<List<RecurringRule>> watchAll() => (_db.select(_db.recurringRules)
        ..orderBy([(r) => OrderingTerm.asc(r.nextDate)]))
      .watch();

  Future<void> save(RecurringRule rule) =>
      _db.into(_db.recurringRules).insertOnConflictUpdate(rule);

  Future<void> delete(String id) =>
      (_db.delete(_db.recurringRules)..where((r) => r.id.equals(id))).go();

  /// Mencatat semua jadwal yang sudah jatuh tempo, termasuk yang terlewat
  /// selama aplikasi tidak dibuka. Atomik supaya tidak tercatat dobel.
  Future<void> runDue() => _db.transaction(() async {
        final now = DateTime.now();
        final rules = await (_db.select(_db.recurringRules)
              ..where((r) => r.isActive.equals(true)))
            .get();
        for (final rule in rules) {
          final account = await (_db.select(_db.accounts)
                ..where((a) => a.id.equals(rule.accountId)))
              .getSingleOrNull();
          if (account == null || account.isArchived) continue;

          var date = rule.nextDate;
          while (!date.isAfter(now)) {
            await _transactions.addTransaction(
              type: rule.type,
              amount: rule.amount,
              accountId: rule.accountId,
              categoryId: rule.categoryId,
              note: rule.note,
              date: date,
            );
            date = nextOccurrence(date, rule.frequency, rule.anchorDay);
          }
          if (date != rule.nextDate) {
            await save(rule.copyWith(nextDate: date));
          }
        }
      });
}
